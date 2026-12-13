class_name FlickerLight
extends OmniLight3D
## An OmniLight3D whose energy wobbles like a flame. Cheap: a couple of sines.

var base_energy := 1.6
var amount := 0.18
var _phase := 0.0


func _ready() -> void:
	_phase = float(hash(get_path()) % 1000) * 0.01


func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001 + _phase
	light_energy = base_energy * (1.0 + amount * (sin(t * 9.0) * 0.5 + sin(t * 23.0 + 1.3) * 0.3 + sin(t * 3.1) * 0.2))
