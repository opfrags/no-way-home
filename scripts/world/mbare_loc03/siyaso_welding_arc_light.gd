# LOC-03: Siyaso Welding Arc Flicker Light
# Simulates intermittent high-intensity arc-welding flashes in Magaba/Siyaso metalworks bays.
extends OmniLight3D
class_name SiyasoWeldingArcLight

@export var base_energy: float = 0.35
@export var peak_energy: float = 4.2
@export var flicker_hz: float = 18.0
@export var duty_cycle: float = 0.42

var _clock: float = 0.0


func _process(delta: float) -> void:
	if not visible:
		return
	_clock += delta
	var wave: float = 0.5 + 0.5 * sin(_clock * flicker_hz * TAU)
	var burst: float = 0.5 + 0.5 * sin(_clock * 1.7)
	if burst > (1.0 - duty_cycle) and wave > 0.35:
		light_energy = lerpf(base_energy, peak_energy, wave)
	else:
		light_energy = base_energy * 0.25
