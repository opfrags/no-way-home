# LOC-04: Bheki's Foundry & Lathe Shop — WPN-04 Suppressor Crafting Bench & Forge Glow Controller
# Handles M04 / S05 suppressor crafting (Mk.I Oil-Filter 4-shot, Mk.II Machined Monocore 10-shot)
# and drives the coal forge light & ember particles (coal forge stays lit during ZESA load-shedding).
extends Node3D
class_name BhekiFoundryBench

enum CraftState {
	IDLE,
	CRAFTING_MK1,
	MK1_READY,
	CRAFTING_MK2,
	MK2_READY,
}

enum SuppressorTier {
	NONE,
	MK1_OIL_FILTER,
	MK2_MACHINED_MONOCORE,
}

signal craft_started(tier: int)
signal craft_completed(tier: int, durability_shots: int)
signal suppressor_claimed(tier: int, durability_shots: int)
signal bench_state_changed(new_state: int)

const MK1_DURABILITY_SHOTS: int = 4
const MK2_DURABILITY_SHOTS: int = 10

@export var forge_light_path: NodePath = NodePath("ForgeGlowLight")
@export var embers_particles_path: NodePath = NodePath("ForgeEmbersParticles")
@export var suppressor_socket_path: NodePath = NodePath("Wpn04SuppressorSocket")
@export var lathe_audio_path: NodePath = NodePath("LatheAudio")

@export var mk1_craft_duration_s: float = 4.0
@export var mk2_craft_duration_s: float = 8.0
@export var idle_forge_energy: float = 2.2
@export var active_forge_energy: float = 4.6
@export var flicker_amplitude: float = 0.35
@export var flicker_hz: float = 7.5

var state: CraftState = CraftState.IDLE
var active_tier: SuppressorTier = SuppressorTier.NONE
var craft_elapsed_s: float = 0.0
var zesa_powered: bool = true
var forge_lit: bool = true

var _flicker_phase: float = 0.0


func _ready() -> void:
	add_to_group(&"bheki_foundry_bench")
	add_to_group(&"loc04_interactable")
	add_to_group(&"wpn04_craft_station")
	_apply_forge_visuals()


func _process(delta: float) -> void:
	_flicker_phase += delta * flicker_hz * TAU
	if state == CraftState.CRAFTING_MK1 or state == CraftState.CRAFTING_MK2:
		advance_craft(delta)
	_apply_forge_visuals()


func set_zesa_powered(powered: bool) -> void:
	zesa_powered = powered
	# Coal forge stays lit regardless of ZESA state; electric lathe audio pauses on blackout.
	var audio := get_node_or_null(lathe_audio_path)
	if audio is AudioStreamPlayer3D and not powered and state == CraftState.CRAFTING_MK2:
		(audio as AudioStreamPlayer3D).stop()
	_apply_forge_visuals()


func can_craft_tier(tier: SuppressorTier) -> bool:
	if state != CraftState.IDLE:
		return false
	if tier == SuppressorTier.MK1_OIL_FILTER:
		return true
	if tier == SuppressorTier.MK2_MACHINED_MONOCORE:
		# Precision monocore lathe turning requires ZESA power.
		return zesa_powered
	return false


func start_craft(tier: SuppressorTier) -> bool:
	if not can_craft_tier(tier):
		return false
	active_tier = tier
	craft_elapsed_s = 0.0
	if tier == SuppressorTier.MK1_OIL_FILTER:
		_set_state(CraftState.CRAFTING_MK1)
	elif tier == SuppressorTier.MK2_MACHINED_MONOCORE:
		_set_state(CraftState.CRAFTING_MK2)
	craft_started.emit(int(tier))
	_apply_forge_visuals()
	return true


func advance_craft(delta: float) -> bool:
	if delta <= 0.0:
		return false
	if state != CraftState.CRAFTING_MK1 and state != CraftState.CRAFTING_MK2:
		return false
	if state == CraftState.CRAFTING_MK2 and not zesa_powered:
		return false
	craft_elapsed_s += delta
	var required_s: float = get_active_craft_duration()
	if craft_elapsed_s >= required_s:
		complete_craft()
		return true
	return false


func complete_craft() -> Dictionary:
	if state == CraftState.CRAFTING_MK1:
		craft_elapsed_s = mk1_craft_duration_s
		_set_state(CraftState.MK1_READY)
		craft_completed.emit(int(SuppressorTier.MK1_OIL_FILTER), MK1_DURABILITY_SHOTS)
		_apply_forge_visuals()
		return _build_suppressor_payload(SuppressorTier.MK1_OIL_FILTER)
	if state == CraftState.CRAFTING_MK2:
		craft_elapsed_s = mk2_craft_duration_s
		_set_state(CraftState.MK2_READY)
		craft_completed.emit(int(SuppressorTier.MK2_MACHINED_MONOCORE), MK2_DURABILITY_SHOTS)
		_apply_forge_visuals()
		return _build_suppressor_payload(SuppressorTier.MK2_MACHINED_MONOCORE)
	return {}


func claim_suppressor() -> Dictionary:
	if state != CraftState.MK1_READY and state != CraftState.MK2_READY:
		return {}
	var payload := _build_suppressor_payload(active_tier)
	var claimed_tier: int = int(active_tier)
	var shots: int = int(payload.get("durability_shots", 0))
	active_tier = SuppressorTier.NONE
	craft_elapsed_s = 0.0
	_set_state(CraftState.IDLE)
	suppressor_claimed.emit(claimed_tier, shots)
	_apply_forge_visuals()
	return payload


func reset_bench() -> void:
	active_tier = SuppressorTier.NONE
	craft_elapsed_s = 0.0
	_set_state(CraftState.IDLE)
	_apply_forge_visuals()


func get_active_craft_duration() -> float:
	if state == CraftState.CRAFTING_MK1:
		return mk1_craft_duration_s
	if state == CraftState.CRAFTING_MK2:
		return mk2_craft_duration_s
	return 0.0


func get_craft_progress() -> float:
	if state == CraftState.MK1_READY or state == CraftState.MK2_READY:
		return 1.0
	var dur := get_active_craft_duration()
	if dur <= 0.0:
		return 0.0
	return clampf(craft_elapsed_s / dur, 0.0, 1.0)


func get_suppressor_socket() -> Marker3D:
	var node := get_node_or_null(suppressor_socket_path)
	return node as Marker3D if node is Marker3D else null


func get_current_forge_energy() -> float:
	if not forge_lit:
		return 0.0
	var base: float = active_forge_energy if (state == CraftState.CRAFTING_MK1 or state == CraftState.CRAFTING_MK2) else idle_forge_energy
	return maxf(0.2, base + sin(_flicker_phase) * flicker_amplitude)


func _set_state(new_state: CraftState) -> void:
	if state == new_state:
		return
	state = new_state
	bench_state_changed.emit(int(new_state))


func _build_suppressor_payload(tier: SuppressorTier) -> Dictionary:
	if tier == SuppressorTier.MK1_OIL_FILTER:
		return {
			"weapon_id": "WPN-04",
			"tier": "mk1_oil_filter",
			"display_name": "Bheki Mk. I Oil-Filter Suppressor",
			"durability_shots": MK1_DURABILITY_SHOTS,
		}
	if tier == SuppressorTier.MK2_MACHINED_MONOCORE:
		return {
			"weapon_id": "WPN-04",
			"tier": "mk2_machined_monocore",
			"display_name": "Bheki Mk. II Machined Monocore Suppressor",
			"durability_shots": MK2_DURABILITY_SHOTS,
		}
	return {}


func _apply_forge_visuals() -> void:
	var light := get_node_or_null(forge_light_path)
	if light is OmniLight3D:
		var omni := light as OmniLight3D
		omni.visible = forge_lit
		omni.light_energy = get_current_forge_energy()
	var embers := get_node_or_null(embers_particles_path)
	if embers is GPUParticles3D:
		(embers as GPUParticles3D).emitting = forge_lit
