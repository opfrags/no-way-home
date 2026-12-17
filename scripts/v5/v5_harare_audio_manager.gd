class_name V5HarareAudioManager
extends Node
## =============================================================================
## No Way Home (V5) — Harare Soundscape & Audio Manager (Wave 2 Agent F)
## -----------------------------------------------------------------------------
## Drives ambient environmental audio, concrete footsteps, and UI chimes across
## Harare CBD:
##   - Runtime-safe WAV loader (ResourceLoader + raw PCM RIFF fallback so audio
##     plays cleanly even before Godot .import files are generated).
##   - Smooth position-based crossfading between:
##       1. Harare CBD Street Ambience (default outdoor bed)
##       2. Joina City Indoor Mall Concourse (-519.2, 0.0, 289.0)
##       3. Harare CBD Construction / Roadworks Zone (-497.0, 0.0, -122.0)
##   - Pitch-varied sneaker-on-pavement footsteps synced to player ground motion.
##   - UI helpers: play_ui_dialogue(), play_mission_complete(), and [M] mute.
## =============================================================================

signal mute_toggled(is_muted: bool)
signal active_zone_changed(zone_name: String)

const AUDIO_DIR: String = "res://assets/audio/"

const PATH_CBD_AMBIENCE: String = AUDIO_DIR + "harare_cbd_ambience.wav"
const PATH_JOINA_AMBIENCE: String = AUDIO_DIR + "joina_mall_ambience.wav"
const PATH_CONSTRUCTION_AMBIENCE: String = AUDIO_DIR + "construction_ambience.wav"
const PATH_FOOTSTEP_CONCRETE: String = AUDIO_DIR + "footstep_concrete.wav"
const PATH_UI_DIALOGUE: String = AUDIO_DIR + "ui_dialogue_open.wav"
const PATH_UI_MISSION_COMPLETE: String = AUDIO_DIR + "ui_mission_complete.wav"

const SILENT_DB: float = -80.0

## Zone world anchors (aligned with V5 CBD Showcase & V10 World Props)
@export_group("Ambience Zones")
@export var joina_center: Vector3 = Vector3(-519.2, 0.0, 289.0)
@export var joina_inner_radius: float = 20.0
@export var joina_outer_radius: float = 38.0

@export var construction_center: Vector3 = Vector3(-497.0, 0.0, -122.0)
@export var construction_inner_radius: float = 18.0
@export var construction_outer_radius: float = 48.0

@export var crossfade_speed: float = 2.6

@export_group("Mix Levels (dB)")
@export var cbd_max_db: float = -10.0
@export var joina_max_db: float = -9.0
@export var construction_max_db: float = -10.5
@export var footstep_base_db: float = -11.0
@export var ui_dialogue_db: float = -6.0
@export var ui_mission_db: float = -4.5

@export_group("Footsteps")
@export var footsteps_enabled: bool = true
@export var footstep_min_speed: float = 0.65
@export var footstep_walk_interval: float = 0.46
@export var footstep_run_interval: float = 0.29
@export var footstep_run_speed: float = 5.2
@export var footstep_pitch_min: float = 0.90
@export var footstep_pitch_max: float = 1.12

@export_group("Controls")
@export var enable_mute_hotkey: bool = true
@export var start_muted: bool = false

## Internal stream references
var _stream_cbd: AudioStream = null
var _stream_joina: AudioStream = null
var _stream_construction: AudioStream = null
var _stream_footstep: AudioStream = null
var _stream_ui_dialogue: AudioStream = null
var _stream_ui_mission: AudioStream = null

## AudioStreamPlayer nodes
var _cbd_player: AudioStreamPlayer = null
var _joina_player: AudioStreamPlayer = null
var _construction_player: AudioStreamPlayer = null
var _footstep_players: Array[AudioStreamPlayer] = []
var _footstep_pool_idx: int = 0
var _ui_player: AudioStreamPlayer = null

## Runtime state
var _player_ref: Node3D = null
var _player_lookup_cooldown: float = 0.0
var _last_player_pos: Vector3 = Vector3.ZERO
var _has_last_player_pos: bool = false

var _weight_cbd: float = 1.0
var _weight_joina: float = 0.0
var _weight_construction: float = 0.0
var _active_zone: String = "cbd"

var _footstep_timer: float = 0.0
var _was_moving_on_ground: bool = false
var _is_muted: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_is_muted = start_muted
	_load_all_streams()
	_build_audio_players()
	_find_player_if_needed(true)
	_start_ambient_loops()
	_apply_ambient_volumes()


func _process(delta: float) -> void:
	if delta <= 0.0:
		return

	_find_player_if_needed(false, delta)
	_update_ambient_crossfade(delta)
	_update_footsteps(delta)


func _unhandled_key_input(event: InputEvent) -> void:
	if not enable_mute_hotkey:
		return
	if event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and not key_ev.echo and key_ev.keycode == KEY_M:
			# Do not intercept [M] if the user is typing in a text input control.
			var viewport: Viewport = get_viewport()
			if viewport != null:
				var focus_owner: Control = viewport.gui_get_focus_owner()
				if focus_owner is LineEdit or focus_owner is TextEdit:
					return
			toggle_mute()
			if viewport != null:
				viewport.set_input_as_handled()


# =============================================================================
# PUBLIC API
# =============================================================================

## Explicitly bind the player node used for zone crossfades and footsteps.
func set_player(player_node: Node3D) -> void:
	_player_ref = player_node
	_has_last_player_pos = false
	if is_instance_valid(_player_ref):
		_last_player_pos = _player_ref.global_position
		_has_last_player_pos = true


## Returns the currently tracked player node (if any).
func get_player() -> Node3D:
	return _player_ref if is_instance_valid(_player_ref) else null


## Plays the warm two-tone marimba/synth chime when opening NPC dialogue.
func play_ui_dialogue() -> void:
	if _is_muted or _ui_player == null or _stream_ui_dialogue == null:
		return
	_ui_player.stop()
	_ui_player.stream = _stream_ui_dialogue
	_ui_player.volume_db = ui_dialogue_db
	_ui_player.pitch_scale = _rng.randf_range(0.98, 1.03)
	_ui_player.play()


## Plays the uplifting 3-note Afro-marimba chord chime on mission completion.
func play_mission_complete() -> void:
	if _is_muted or _ui_player == null or _stream_ui_mission == null:
		return
	_ui_player.stop()
	_ui_player.stream = _stream_ui_mission
	_ui_player.volume_db = ui_mission_db
	_ui_player.pitch_scale = 1.0
	_ui_player.play()


## Triggers a single pitch-varied concrete footstep one-shot.
func play_footstep(volume_offset_db: float = 0.0) -> void:
	if _is_muted or _stream_footstep == null or _footstep_players.is_empty():
		return
	var p: AudioStreamPlayer = _footstep_players[_footstep_pool_idx]
	_footstep_pool_idx = (_footstep_pool_idx + 1) % _footstep_players.size()
	p.stop()
	p.stream = _stream_footstep
	p.pitch_scale = _rng.randf_range(footstep_pitch_min, footstep_pitch_max)
	p.volume_db = footstep_base_db + volume_offset_db + _rng.randf_range(-1.4, 0.8)
	p.play()


## Toggles global soundscape & SFX mute state ([M] hotkey).
func toggle_mute() -> bool:
	set_muted(not _is_muted)
	return _is_muted


## Sets mute state directly and updates all active audio players immediately.
func set_muted(muted: bool) -> void:
	if _is_muted == muted:
		return
	_is_muted = muted
	if _is_muted:
		if _ui_player != null:
			_ui_player.stop()
		for p in _footstep_players:
			if p != null:
				p.stop()
	_apply_ambient_volumes()
	mute_toggled.emit(_is_muted)


## Returns true when audio is currently muted.
func is_muted() -> bool:
	return _is_muted


## Updates zone coordinates/radii at runtime ("joina" or "construction").
func configure_zone(zone_id: String, center: Vector3, inner_radius: float, outer_radius: float) -> void:
	var key: String = zone_id.to_lower()
	var safe_inner: float = maxf(0.5, inner_radius)
	var safe_outer: float = maxf(safe_inner + 1.0, outer_radius)
	if key == "joina" or key == "joina_city" or key == "joina_mall":
		joina_center = center
		joina_inner_radius = safe_inner
		joina_outer_radius = safe_outer
	elif key == "construction" or key == "construction_zone":
		construction_center = center
		construction_inner_radius = safe_inner
		construction_outer_radius = safe_outer


## Returns the dominant ambient zone name: "cbd", "joina", or "construction".
func get_active_zone() -> String:
	return _active_zone


## Returns current smoothed blend weights for all 3 ambient beds.
func get_zone_weights() -> Dictionary:
	return {
		"cbd": _weight_cbd,
		"joina": _weight_joina,
		"construction": _weight_construction,
		"active_zone": _active_zone,
	}


## Returns a diagnostic summary of loaded streams and audio state.
func get_status_summary() -> Dictionary:
	return {
		"muted": _is_muted,
		"active_zone": _active_zone,
		"weights": get_zone_weights(),
		"player_bound": is_instance_valid(_player_ref),
		"streams_loaded": {
			"cbd": _stream_cbd != null,
			"joina": _stream_joina != null,
			"construction": _stream_construction != null,
			"footstep": _stream_footstep != null,
			"ui_dialogue": _stream_ui_dialogue != null,
			"ui_mission": _stream_ui_mission != null,
		},
	}


## Loads a WAV safely at runtime: uses ResourceLoader when imported, and falls
## back to raw RIFF PCM AudioStreamWAV decoding when .import files are absent.
static func load_wav_safe(res_path: String, loop_enabled: bool = false) -> AudioStream:
	if ResourceLoader.exists(res_path):
		var loaded: Resource = ResourceLoader.load(res_path)
		if loaded is AudioStreamWAV:
			var wav: AudioStreamWAV = (loaded as AudioStreamWAV).duplicate() as AudioStreamWAV
			_apply_wav_loop_settings(wav, loop_enabled)
			return wav
		if loaded is AudioStream:
			return loaded as AudioStream

	return _load_raw_wav_pcm(res_path, loop_enabled)


# =============================================================================
# INTERNAL LOADING & WAV PCM DECODER
# =============================================================================

func _load_all_streams() -> void:
	_stream_cbd = load_wav_safe(PATH_CBD_AMBIENCE, true)
	_stream_joina = load_wav_safe(PATH_JOINA_AMBIENCE, true)
	_stream_construction = load_wav_safe(PATH_CONSTRUCTION_AMBIENCE, true)
	_stream_footstep = load_wav_safe(PATH_FOOTSTEP_CONCRETE, false)
	_stream_ui_dialogue = load_wav_safe(PATH_UI_DIALOGUE, false)
	_stream_ui_mission = load_wav_safe(PATH_UI_MISSION_COMPLETE, false)


static func _apply_wav_loop_settings(wav: AudioStreamWAV, loop_enabled: bool) -> void:
	if wav == null:
		return
	if not loop_enabled:
		wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
		return
	var bytes_per_sample: int = 2 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 1
	var channels: int = 2 if wav.stereo else 1
	var frame_bytes: int = maxi(1, bytes_per_sample * channels)
	var total_frames: int = wav.data.size() / frame_bytes
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = total_frames


static func _load_raw_wav_pcm(res_path: String, loop_enabled: bool) -> AudioStreamWAV:
	if not FileAccess.file_exists(res_path):
		push_warning("V5HarareAudioManager: Missing audio file: %s" % res_path)
		return null

	var file: FileAccess = FileAccess.open(res_path, FileAccess.READ)
	if file == null:
		push_warning("V5HarareAudioManager: Failed to open audio file: %s" % res_path)
		return null

	var bytes: PackedByteArray = file.get_buffer(file.get_length())
	file.close()
	if bytes.size() < 44:
		push_warning("V5HarareAudioManager: WAV too small (%d bytes): %s" % [bytes.size(), res_path])
		return null

	# Verify RIFF / WAVE header
	var riff_id: String = bytes.slice(0, 4).get_string_from_ascii()
	var wave_id: String = bytes.slice(8, 12).get_string_from_ascii()
	if riff_id != "RIFF" or wave_id != "WAVE":
		push_warning("V5HarareAudioManager: Invalid RIFF/WAVE header: %s" % res_path)
		return null

	var audio_format: int = 1
	var num_channels: int = 1
	var sample_rate: int = 22050
	var bits_per_sample: int = 16
	var pcm_data: PackedByteArray = PackedByteArray()

	var offset: int = 12
	while offset + 8 <= bytes.size():
		var chunk_id: String = bytes.slice(offset, offset + 4).get_string_from_ascii()
		var chunk_size: int = bytes.decode_u32(offset + 4)
		var chunk_start: int = offset + 8
		var chunk_end: int = mini(bytes.size(), chunk_start + chunk_size)

		if chunk_id == "fmt " and chunk_end - chunk_start >= 16:
			audio_format = bytes.decode_u16(chunk_start)
			num_channels = bytes.decode_u16(chunk_start + 2)
			sample_rate = bytes.decode_u32(chunk_start + 4)
			bits_per_sample = bytes.decode_u16(chunk_start + 14)
		elif chunk_id == "data":
			pcm_data = bytes.slice(chunk_start, chunk_end)
			break

		# RIFF chunks are word-aligned (pad odd chunk sizes by 1 byte)
		offset = chunk_start + chunk_size + (chunk_size & 1)

	if audio_format != 1 or pcm_data.is_empty():
		push_warning("V5HarareAudioManager: Unsupported WAV format (%d) or empty data: %s" % [audio_format, res_path])
		return null

	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.mix_rate = sample_rate
	wav.stereo = (num_channels >= 2)
	if bits_per_sample == 8:
		wav.format = AudioStreamWAV.FORMAT_8_BITS
	else:
		wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.data = pcm_data
	_apply_wav_loop_settings(wav, loop_enabled)
	return wav


# =============================================================================
# INTERNAL NODE SETUP & MIXING
# =============================================================================

func _build_audio_players() -> void:
	_cbd_player = _create_player("CBDAmbiencePlayer", _stream_cbd)
	_joina_player = _create_player("JoinaAmbiencePlayer", _stream_joina)
	_construction_player = _create_player("ConstructionAmbiencePlayer", _stream_construction)

	_footstep_players.clear()
	for i in range(2):
		var fp: AudioStreamPlayer = _create_player("FootstepPlayer_%d" % i, _stream_footstep)
		_footstep_players.append(fp)

	_ui_player = _create_player("UIChimePlayer", null)


func _create_player(node_name: String, stream: AudioStream) -> AudioStreamPlayer:
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	p.name = node_name
	p.stream = stream
	p.volume_db = SILENT_DB
	add_child(p)
	return p


func _start_ambient_loops() -> void:
	if _cbd_player != null and _stream_cbd != null and not _cbd_player.playing:
		_cbd_player.play()
	if _joina_player != null and _stream_joina != null and not _joina_player.playing:
		_joina_player.play()
	if _construction_player != null and _stream_construction != null and not _construction_player.playing:
		_construction_player.play()


func _find_player_if_needed(force: bool, delta: float = 0.0) -> void:
	if is_instance_valid(_player_ref):
		return
	_player_lookup_cooldown -= delta
	if not force and _player_lookup_cooldown > 0.0:
		return
	_player_lookup_cooldown = 0.5

	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var grouped: Node = tree.get_first_node_in_group("players")
	if grouped is Node3D:
		set_player(grouped as Node3D)
		return
	var root: Node = tree.current_scene
	if root != null:
		var candidate: Node = root.find_child("Player", true, false)
		if candidate is Node3D:
			set_player(candidate as Node3D)


func _update_ambient_crossfade(delta: float) -> void:
	var target_joina: float = 0.0
	var target_construction: float = 0.0
	var target_cbd: float = 1.0

	if is_instance_valid(_player_ref):
		var p: Vector3 = _player_ref.global_position
		var p2: Vector2 = Vector2(p.x, p.z)

		var joina_dist: float = p2.distance_to(Vector2(joina_center.x, joina_center.z))
		target_joina = _radial_blend_weight(joina_dist, joina_inner_radius, joina_outer_radius)

		var constr_dist: float = p2.distance_to(Vector2(construction_center.x, construction_center.z))
		target_construction = _radial_blend_weight(constr_dist, construction_inner_radius, construction_outer_radius)

		# Indoor Joina City attenuates outdoor street bed almost completely;
		# outdoor Construction Zone blends over a softened CBD street bed.
		target_cbd = clampf((1.0 - target_joina * 0.92) * (1.0 - target_construction * 0.55), 0.06, 1.0)

	var t: float = clampf(delta * crossfade_speed, 0.0, 1.0)
	_weight_cbd = lerpf(_weight_cbd, target_cbd, t)
	_weight_joina = lerpf(_weight_joina, target_joina, t)
	_weight_construction = lerpf(_weight_construction, target_construction, t)

	var new_zone: String = "cbd"
	if _weight_joina >= 0.45 and _weight_joina >= _weight_construction:
		new_zone = "joina"
	elif _weight_construction >= 0.45:
		new_zone = "construction"

	if new_zone != _active_zone:
		_active_zone = new_zone
		active_zone_changed.emit(_active_zone)

	_apply_ambient_volumes()


func _apply_ambient_volumes() -> void:
	if _is_muted:
		if _cbd_player != null:
			_cbd_player.volume_db = SILENT_DB
		if _joina_player != null:
			_joina_player.volume_db = SILENT_DB
		if _construction_player != null:
			_construction_player.volume_db = SILENT_DB
		return

	if _cbd_player != null:
		_cbd_player.volume_db = _weight_to_db(_weight_cbd, cbd_max_db)
	if _joina_player != null:
		_joina_player.volume_db = _weight_to_db(_weight_joina, joina_max_db)
	if _construction_player != null:
		_construction_player.volume_db = _weight_to_db(_weight_construction, construction_max_db)


func _update_footsteps(delta: float) -> void:
	if not footsteps_enabled or _is_muted or not is_instance_valid(_player_ref):
		_was_moving_on_ground = false
		return

	# Suppress footsteps while driving or sliding
	if _player_ref.has_method("is_driving") and bool(_player_ref.call("is_driving")):
		_was_moving_on_ground = false
		return
	if _player_ref.has_method("is_sliding") and bool(_player_ref.call("is_sliding")):
		_was_moving_on_ground = false
		return

	var on_ground: bool = true
	var planar_speed: float = 0.0

	if _player_ref is CharacterBody3D:
		var body: CharacterBody3D = _player_ref as CharacterBody3D
		on_ground = body.is_on_floor()
		planar_speed = Vector2(body.velocity.x, body.velocity.z).length()
	else:
		var cur_pos: Vector3 = _player_ref.global_position
		if _has_last_player_pos:
			var disp: Vector2 = Vector2(cur_pos.x - _last_player_pos.x, cur_pos.z - _last_player_pos.z)
			planar_speed = disp.length() / maxf(delta, 0.0001)
		_last_player_pos = cur_pos
		_has_last_player_pos = true

	var moving_on_ground: bool = on_ground and planar_speed >= footstep_min_speed
	if not moving_on_ground:
		_was_moving_on_ground = false
		_footstep_timer = 0.0
		return

	var speed_ratio: float = clampf((planar_speed - footstep_min_speed) / maxf(0.1, footstep_run_speed - footstep_min_speed), 0.0, 1.0)
	var step_interval: float = lerpf(footstep_walk_interval, footstep_run_interval, speed_ratio)

	if not _was_moving_on_ground:
		# Soft prompt first step shortly after starting to walk
		_footstep_timer = step_interval * 0.65
		_was_moving_on_ground = true

	_footstep_timer += delta
	if _footstep_timer >= step_interval:
		_footstep_timer -= step_interval
		var vol_offset: float = 0.0
		if _player_ref.has_method("is_crouching") and bool(_player_ref.call("is_crouching")):
			vol_offset = -5.5
		elif speed_ratio > 0.65:
			vol_offset = 1.5
		play_footstep(vol_offset)


static func _radial_blend_weight(dist: float, inner_radius: float, outer_radius: float) -> float:
	if dist <= inner_radius:
		return 1.0
	if dist >= outer_radius:
		return 0.0
	var u: float = 1.0 - ((dist - inner_radius) / maxf(0.001, outer_radius - inner_radius))
	# Smoothstep for natural acoustic transition
	return u * u * (3.0 - 2.0 * u)


static func _weight_to_db(weight: float, max_db: float) -> float:
	if weight <= 0.001:
		return SILENT_DB
	return clampf(max_db + linear_to_db(weight), SILENT_DB, max_db)
