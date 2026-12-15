extends Node3D
## =============================================================================
## No Way Home — PlayerCameraRig
## -----------------------------------------------------------------------------
## Third-person orbit camera. Owns YAW and PITCH; the player body reads `yaw`
## to decide which way "forward" is, so movement is always camera-relative.
##
## Required node hierarchy (see scenes/player/player.tscn):
##   Player (CharacterBody3D, player_controller.gd)
##   └── CameraRig (Node3D, THIS SCRIPT)
##       └── SpringArm (SpringArm3D)      # wall-collision pull-in
##           └── Camera (Camera3D)
##
## Exported parameters:
##   mouse_sensitivity / gamepad_look_speed / pitch limits / spring length
##
## Extension notes for other agents:
##   - Aiming down sights: lerp spring_arm.spring_length toward a shorter value
##     and read `yaw`/`pitch` for the weapon's aim basis.
##   - Split-screen co-op: give each rig its own SubViewport and set
##     camera.custom_viewport; nothing else in this script assumes one screen.
## =============================================================================

class_name PlayerCameraRig

@export var mouse_sensitivity: float = 0.0022
@export var gamepad_look_speed: float = 2.6      # radians/sec at full stick
@export var min_pitch_deg: float = -55.0
@export var max_pitch_deg: float = 65.0
@export var spring_length: float = 4.5
@export var camera_height: float = 1.55          # eye height on a 1.8 m pawn

@onready var spring_arm: SpringArm3D = $SpringArm
@onready var camera: Camera3D = $SpringArm/Camera

var yaw: float = 0.0          # radians, world-space heading
var pitch: float = -0.12      # radians, negative looks slightly down
var controlled: bool = true

var _slot: int = 0


func _ready() -> void:
	# Top-level so the rig never inherits the body's roll/lean; we copy the
	# pawn's world position every frame instead.
	set_as_top_level(true)
	var parent := get_parent()
	if parent and "player_slot" in parent:
		_slot = parent.player_slot
	if spring_arm:
		spring_arm.spring_length = spring_length
		spring_arm.add_excluded_object(parent.get_rid() if parent is CollisionObject3D else RID())


func _input(event: InputEvent) -> void:
	# Mouse look belongs to P1 only — P2 uses the right stick, so a shared
	# mouse can never yank the second player's camera in local co-op.
	if not controlled or _slot != 0:
		return
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * mouse_sensitivity
		pitch = clampf(pitch - event.relative.y * mouse_sensitivity,
			deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))


func _process(delta: float) -> void:
	var parent := get_parent()
	if parent == null:
		return
	global_position = parent.global_position + Vector3(0.0, camera_height, 0.0)

	if controlled:
		# Gamepad / keyboard look fallback (also the only look input P2 has).
		var look := Input.get_vector(_act("look_left"), _act("look_right"),
			_act("look_up"), _act("look_down"))
		if look != Vector2.ZERO:
			yaw -= look.x * gamepad_look_speed * delta
			pitch = clampf(pitch - look.y * gamepad_look_speed * delta,
				deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))

	rotation = Vector3(pitch, yaw, 0.0)


## Heading basis the player controller uses to turn stick input into world dir.
func get_yaw_basis() -> Basis:
	return Basis(Vector3.UP, yaw)


func set_controlled(value: bool) -> void:
	controlled = value
	if camera:
		camera.current = value


func _act(action: String) -> String:
	return "p%d_%s" % [_slot + 1, action]
