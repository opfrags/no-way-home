extends RefCounted
## Preview-only bridge for an imported character's existing animation library.
## Does not add, alter, or redistribute any clips and never moves the character root.
var _player: AnimationPlayer
var _idle: StringName
var _walk: StringName
var _stride_speed: float

func configure(player: AnimationPlayer, idle: StringName, walk: StringName, stride_speed: float) -> bool:
	_player = null
	if not is_instance_valid(player) or idle == walk or not is_finite(stride_speed) or stride_speed <= 0.0:
		return false
	for name in [idle, walk]:
		if not player.has_animation(name):
			return false
		var clip: Animation = player.get_animation(name)
		if clip == null or clip.length <= 0.0 or clip.loop_mode == Animation.LOOP_NONE:
			return false
	_player = player
	_idle = idle
	_walk = walk
	_stride_speed = stride_speed
	return true

func apply_ground_speed(metres_per_second: float) -> bool:
	if not is_instance_valid(_player) or not is_finite(metres_per_second) or metres_per_second < 0.0:
		return false
	var moving: bool = metres_per_second >= 0.12
	var clip: StringName = _walk if moving else _idle
	if _player.current_animation != clip or not _player.is_playing():
		_player.play(clip, 0.15)
	_player.speed_scale = clampf(metres_per_second / _stride_speed, 0.55, 1.65) if moving else 1.0
	return true
