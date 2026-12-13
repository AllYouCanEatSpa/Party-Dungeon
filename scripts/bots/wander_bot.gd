class_name WanderBot
extends Node
## Very simple bot input for multiplayer smoke tests: wander, hop, bonk now and then.
## Real Hero and Boss bots arrive in Phase 5.

var _t := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_physics_priority = -10
	_rng.seed = hash(str(get_parent().name))


func _physics_process(delta: float) -> void:
	var f := get_parent() as Fuzzy
	if f == null or not f.is_multiplayer_authority():
		return
	_t -= delta
	if _t <= 0.0:
		_t = _rng.randf_range(0.6, 2.0)
		f.input.move = Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.3, 1.0)
		f.input.aim_yaw = 0.0
		f.input.jump = _rng.randf() < 0.3
		f.input.bonk = _rng.randf() < 0.3
	if f.global_position.length() > 9.0:
		var home := -Vector2(f.global_position.x, -f.global_position.z).normalized()
		f.input.move = home
