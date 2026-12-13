class_name SwingingLogTrap
extends Trap
## A log on ropes that hangs still until the Boss springs it. Telegraph: it creaks
## back. Active: one full swing through the corridor.

var log: SwingingLog
var _amp := 0.0


func _build() -> void:
	log = SwingingLog.new()
	log.name = "Log"
	log.rope_length = 3.1
	log.log_length = 2.8
	log.position.y = 3.8
	log.swinging = false
	log.armed = false
	log.knockback = def.knockback
	log.lift = def.lift
	log.damage = def.damage
	log.period = def.active_time
	add_child(log)
	_amp = deg_to_rad(log.amplitude_deg)


func pick_size() -> Vector3:
	return Vector3(3.0, 3.8, 1.5)


func _telegraph_tick(p: float) -> void:
	log.angle = lerpf(0.0, -_amp, ease(p, 0.6))


func _on_active() -> void:
	# start the swing from the pulled-back position: angle = amp * sin(2πt/T) = -amp at t = 3T/4
	log.set_phase_time(log.period * 0.75)
	log.swinging = true
	log.armed = true


func _on_cooldown() -> void:
	log.swinging = false
	log.armed = false


func _process(delta: float) -> void:
	if phase == Phase.COOLDOWN or phase == Phase.READY:
		log.angle = lerpf(log.angle, 0.0, 1.0 - exp(-3.0 * delta))
