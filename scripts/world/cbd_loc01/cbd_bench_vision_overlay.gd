extends Node3D
## =============================================================================
## No Way Home — CbdBenchVisionOverlay (LOC-01 / Sub-Agent LOC01-A09)
## Tendai's Bench Vision tactical electronics overlay for Harare CBD (LOC-01).
## =============================================================================
class_name CbdBenchVisionOverlay

enum VisionCategory {
	WIRING,
	RF_SIGNAL,
	CCTV_CONE,
	ZESA_RELAY,
	DIESEL_ATS,
	HACKABLE_RELAY,
}

enum ZesaGridState {
	GRID_LIVE,
	BLACKOUT_12S_BLIND_SPOT,
	GENSET_ATS_ACTIVE,
	SABOTAGED_EXTENDED_BLACKOUT,
}

class BenchVisionNode extends RefCounted:
	var node_id: String = ""
	var target_path: NodePath = NodePath("")
	var category: VisionCategory = VisionCategory.WIRING
	var display_label: String = ""
	var landmark_id: String = ""
	var is_hackable: bool = false
	var is_shortable: bool = false
	var requires_zesa_live: bool = true
	var active_during_genset: bool = false
	var world_position: Vector3 = Vector3.ZERO
	var revealed_by_pulse: bool = false
	var target_node: Node3D = null
	var cached_meshes: Array[MeshInstance3D] = []
	var original_materials: Array[Material] = []

	func is_energized(grid_state: ZesaGridState) -> bool:
		match category:
			VisionCategory.DIESEL_ATS:
				return grid_state != ZesaGridState.SABOTAGED_EXTENDED_BLACKOUT
			VisionCategory.RF_SIGNAL:
				return true
			VisionCategory.ZESA_RELAY:
				return grid_state == ZesaGridState.GRID_LIVE
			VisionCategory.CCTV_CONE:
				return grid_state == ZesaGridState.GRID_LIVE or (grid_state == ZesaGridState.GENSET_ATS_ACTIVE and active_during_genset)
			_:
				if not requires_zesa_live:
					return true
				return grid_state == ZesaGridState.GRID_LIVE or (grid_state == ZesaGridState.GENSET_ATS_ACTIVE and active_during_genset)

signal bench_vision_toggled(active: bool)
signal scan_pulse_started(origin: Vector3, max_radius_m: float)
signal scan_pulse_completed(revealed_count: int)
signal target_registered(node_id: String, category: int)
signal target_unregistered(node_id: String)
signal target_revealed(node_id: String, category: int, distance_m: float)
signal zesa_state_changed(new_state: int)

@export var zone_root_path: NodePath = NodePath("..")
@export var player_node_path: NodePath = NodePath("")
@export var zesa_controller_path: NodePath = NodePath("")
@export var overlay_container_path: NodePath = NodePath("")
@export var toggle_action: StringName = &"bench_vision_toggle"
@export var pulse_action: StringName = &"bench_vision_pulse"
@export var max_pulse_radius_m: float = 85.0
@export var pulse_speed_mps: float = 52.0
@export var pulse_ring_width_m: float = 6.5
@export var pulse_cooldown_sec: float = 1.75
@export var auto_scan_zone_on_ready: bool = true

@export var color_wiring: Color = Color(1.0, 0.62, 0.17, 0.90)
@export var color_rf_signal: Color = Color(0.15, 0.90, 1.0, 0.90)
@export var color_cctv_cone: Color = Color(1.0, 0.22, 0.33, 0.85)
@export var color_zesa_relay: Color = Color(1.0, 0.88, 0.20, 0.95)
@export var color_diesel_ats: Color = Color(0.55, 1.0, 0.29, 0.92)
@export var color_hackable_relay: Color = Color(0.17, 1.0, 0.60, 0.95)
@export var color_deenergized: Color = Color(0.31, 0.37, 0.43, 0.55)
@export var overlay_emission_energy: float = 2.4

const BENCH_VISION_SHADER_CODE: String = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, blend_mix;
uniform vec4 tint_color : source_color = vec4(0.15, 0.90, 1.0, 0.85);
uniform float emission_energy : hint_range(0.0, 8.0) = 2.4;
uniform float pulse_speed : hint_range(0.0, 10.0) = 3.0;
uniform float is_energized : hint_range(0.0, 1.0) = 1.0;
void fragment() {
	float fresnel = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 1.8);
	float scanline = 0.78 + 0.22 * sin(TIME * pulse_speed + VERTEX.y * 6.0);
	float energy = mix(0.45, emission_energy * scanline, is_energized);
	ALBEDO = tint_color.rgb * energy;
	ALPHA = clamp(tint_color.a * (0.35 + 0.65 * fresnel), 0.18, 0.95);
}
"""

var is_active: bool = false
var current_zesa_state: ZesaGridState = ZesaGridState.GRID_LIVE
var _targets: Dictionary = {}
var _category_materials_live: Dictionary = {}
var _category_material_dead: ShaderMaterial = null
var _pulse_active: bool = false
var _pulse_origin: Vector3 = Vector3.ZERO
var _pulse_radius: float = 0.0
var _pulse_cooldown_remaining: float = 0.0
var _pulse_revealed_count: int = 0


func _ready() -> void:
	_build_overlay_materials()
	if auto_scan_zone_on_ready:
		scan_zone_for_targets()


func _process(delta: float) -> void:
	if _pulse_cooldown_remaining > 0.0:
		_pulse_cooldown_remaining = maxf(0.0, _pulse_cooldown_remaining - delta)
	if not _pulse_active:
		return
	_pulse_radius += pulse_speed_mps * delta
	for key: Variant in _targets.keys():
		var entry: BenchVisionNode = _targets[str(key)] as BenchVisionNode
		if entry != null and not entry.revealed_by_pulse:
			var d: float = _pulse_origin.distance_to(entry.world_position)
			if d <= _pulse_radius:
				entry.revealed_by_pulse = true
				_pulse_revealed_count += 1
				_apply_overlay_to_entry(entry)
				target_revealed.emit(entry.node_id, int(entry.category), d)
	if _pulse_radius >= max_pulse_radius_m:
		_pulse_active = false
		scan_pulse_completed.emit(_pulse_revealed_count)


func toggle_bench_vision() -> bool:
	set_bench_vision_active(not is_active)
	return is_active


func set_bench_vision_active(active: bool) -> void:
	if is_active == active:
		return
	is_active = active
	if is_active:
		trigger_scan_pulse()
	else:
		_pulse_active = false
		for key: Variant in _targets.keys():
			var entry: BenchVisionNode = _targets[str(key)] as BenchVisionNode
			if entry != null:
				entry.revealed_by_pulse = false
				for i: int in range(entry.cached_meshes.size()):
					if is_instance_valid(entry.cached_meshes[i]):
						entry.cached_meshes[i].material_override = entry.original_materials[i] if i < entry.original_materials.size() else null
	bench_vision_toggled.emit(is_active)


func trigger_scan_pulse(origin_override: Vector3 = Vector3.INF) -> bool:
	if _pulse_active or _pulse_cooldown_remaining > 0.0:
		return false
	_pulse_origin = origin_override if origin_override.is_finite() else global_position
	_pulse_radius = 0.0
	_pulse_revealed_count = 0
	_pulse_active = true
	_pulse_cooldown_remaining = pulse_cooldown_sec
	for key: Variant in _targets.keys():
		var entry: BenchVisionNode = _targets[str(key)] as BenchVisionNode
		if entry != null:
			entry.revealed_by_pulse = false
			if entry.target_node != null and is_instance_valid(entry.target_node):
				entry.world_position = entry.target_node.global_position
	scan_pulse_started.emit(_pulse_origin, max_pulse_radius_m)
	return true


func set_zesa_grid_state(new_state: ZesaGridState) -> void:
	if current_zesa_state == new_state:
		return
	current_zesa_state = new_state
	if is_active:
		for key: Variant in _targets.keys():
			var entry: BenchVisionNode = _targets[str(key)] as BenchVisionNode
			if entry != null and entry.revealed_by_pulse:
				_apply_overlay_to_entry(entry)
	zesa_state_changed.emit(int(current_zesa_state))


func register_target_node(node_id: String, target: Node3D, category: VisionCategory, display_label: String = "", landmark_id: String = "") -> BenchVisionNode:
	var entry: BenchVisionNode = BenchVisionNode.new()
	entry.node_id = node_id
	entry.target_node = target
	entry.category = category
	entry.display_label = display_label if not display_label.is_empty() else node_id
	entry.landmark_id = landmark_id
	if target != null:
		entry.world_position = target.global_position
		_cache_entry_meshes(entry)
	_targets[node_id] = entry
	target_registered.emit(node_id, int(category))
	return entry


func scan_zone_for_targets() -> int:
	var root_node: Node = get_node_or_null(zone_root_path)
	if root_node == null:
		return 0
	var added: int = 0
	var stack: Array[Node] = [root_node]
	while not stack.is_empty():
		var current: Node = stack.pop_back() as Node
		if current == null or current == self:
			continue
		if current is Node3D:
			var cat: int = _infer_category(current)
			if cat >= 0:
				var nid: String = "%s_%d" % [current.name, current.get_instance_id()]
				if not _targets.has(nid):
					register_target_node(nid, current as Node3D, cat as VisionCategory, String(current.name))
					added += 1
		for child: Node in current.get_children():
			stack.append(child)
	return added


static func parse_category_tag(tag: String) -> VisionCategory:
	match tag.strip_edges().to_upper():
		"RF_SIGNAL":
			return VisionCategory.RF_SIGNAL
		"CCTV_CONE":
			return VisionCategory.CCTV_CONE
		"ZESA_RELAY":
			return VisionCategory.ZESA_RELAY
		"DIESEL_ATS":
			return VisionCategory.DIESEL_ATS
		"HACKABLE_RELAY":
			return VisionCategory.HACKABLE_RELAY
		_:
			return VisionCategory.WIRING


func _build_overlay_materials() -> void:
	var shader: Shader = Shader.new()
	shader.code = BENCH_VISION_SHADER_CODE
	var palette: Dictionary = {
		int(VisionCategory.WIRING): color_wiring,
		int(VisionCategory.RF_SIGNAL): color_rf_signal,
		int(VisionCategory.CCTV_CONE): color_cctv_cone,
		int(VisionCategory.ZESA_RELAY): color_zesa_relay,
		int(VisionCategory.DIESEL_ATS): color_diesel_ats,
		int(VisionCategory.HACKABLE_RELAY): color_hackable_relay,
	}
	for k: Variant in palette.keys():
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter(&"tint_color", palette[int(k)])
		mat.set_shader_parameter(&"emission_energy", overlay_emission_energy)
		_category_materials_live[int(k)] = mat
	_category_material_dead = ShaderMaterial.new()
	_category_material_dead.shader = shader
	_category_material_dead.set_shader_parameter(&"tint_color", color_deenergized)
	_category_material_dead.set_shader_parameter(&"is_energized", 0.0)


func _apply_overlay_to_entry(entry: BenchVisionNode) -> void:
	var energized: bool = entry.is_energized(current_zesa_state)
	var mat: Material = _category_material_dead
	if energized and _category_materials_live.has(int(entry.category)):
		mat = _category_materials_live[int(entry.category)] as Material
	for mi: MeshInstance3D in entry.cached_meshes:
		if is_instance_valid(mi):
			mi.material_override = mat


func _cache_entry_meshes(entry: BenchVisionNode) -> void:
	entry.cached_meshes.clear()
	entry.original_materials.clear()
	var stack: Array[Node] = [entry.target_node]
	while not stack.is_empty():
		var n: Node = stack.pop_back() as Node
		if n is MeshInstance3D:
			var mi: MeshInstance3D = n as MeshInstance3D
			entry.cached_meshes.append(mi)
			entry.original_materials.append(mi.material_override)
		for c: Node in n.get_children():
			stack.append(c)


func _infer_category(node: Node) -> int:
	if node.is_in_group(&"bench_vision_cctv"):
		return int(VisionCategory.CCTV_CONE)
	if node.is_in_group(&"bench_vision_zesa"):
		return int(VisionCategory.ZESA_RELAY)
	if node.is_in_group(&"bench_vision_ats"):
		return int(VisionCategory.DIESEL_ATS)
	if node.is_in_group(&"bench_vision_rf"):
		return int(VisionCategory.RF_SIGNAL)
	if node.is_in_group(&"bench_vision_hackable"):
		return int(VisionCategory.HACKABLE_RELAY)
	if node.is_in_group(&"bench_vision_wiring"):
		return int(VisionCategory.WIRING)
	return -1
