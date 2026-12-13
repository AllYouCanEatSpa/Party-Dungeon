class_name PlayerInput
extends Node
## Reads the local keyboard/mouse/gamepad into the parent Fuzzy's FuzzyInput.

var camera: HeroCamera
var _sprint_toggled := false


func _ready() -> void:
	process_physics_priority = -10  # run before the Fuzzy simulates


func _physics_process(_delta: float) -> void:
	var fuzzy := get_parent() as Fuzzy
	if fuzzy == null or not fuzzy.is_multiplayer_authority():
		return
	var i := fuzzy.input
	i.move = Input.get_vector("move_left", "move_right", "move_back", "move_forward")
	if Settings.value("access", "hold_to_sprint"):
		i.sprint = Input.is_action_pressed("sprint")
	else:
		if Input.is_action_just_pressed("sprint"):
			_sprint_toggled = not _sprint_toggled
		if i.move.length() < 0.1:
			_sprint_toggled = false
		i.sprint = _sprint_toggled
	if Input.is_action_just_pressed("jump"):
		i.jump = true
	if Input.is_action_just_pressed("bonk") and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		i.bonk = true
	if Input.is_action_just_pressed("grab") and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		i.grab = true
	i.grab_held = Input.is_action_pressed("grab")
	i.bonk_held = Input.is_action_pressed("bonk") and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED
	if Input.is_action_just_pressed("use_gizmo"):
		i.use_gizmo = true
	if Input.is_action_just_pressed("ping"):
		i.ping = true
	_emotes(fuzzy)
	if camera:
		i.aim_yaw = camera.yaw


var _emote_picked := false


## Hold T and press 1-6 to emote; a quick tap of T waves.
func _emotes(fuzzy: Fuzzy) -> void:
	if fuzzy.is_boss_form:
		return
	if Input.is_action_just_pressed("emote"):
		_emote_picked = false
	if Input.is_action_pressed("emote"):
		for k in Fuzzy.EMOTES.size():
			if Input.is_action_just_pressed("egg_slot_%d" % (k + 1)):
				fuzzy.emote(k)
				_emote_picked = true
	if Input.is_action_just_released("emote") and not _emote_picked:
		fuzzy.emote(0)
