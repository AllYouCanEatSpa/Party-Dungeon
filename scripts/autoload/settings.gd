extends Node
## Player settings (plan Phase 11, GDD §18): graphics, audio, voice, controls and
## accessibility. Saved to user://settings.cfg and applied at startup. Local only.

const PATH := "user://settings.cfg"

const DEFAULTS := {
	"graphics": {"fullscreen": false, "vsync": true, "fur": true, "shadows": true, "render_scale": 1.0, "max_fps": 0},
	"audio": {"master": 1.0, "sfx": 0.8, "music": 0.6, "voice": 1.0},
	"controls": {"mouse_sensitivity": 1.0, "invert_y": false, "binds": {}},
	"access": {"screen_shake": 1.0, "flashing": true, "text_scale": 1.0, "hold_to_sprint": true},
}

## Actions players can rebind (primary keyboard or mouse binding).
const REBINDABLE := [
	"move_forward", "move_back", "move_left", "move_right", "jump", "sprint", "bonk", "grab",
	"use_gizmo", "ping", "emote", "push_to_talk", "boss_overview", "boss_pa",
]

signal changed(section: String, key: String)

var _cfg := ConfigFile.new()
var _default_events: Dictionary = {}


func _ready() -> void:
	for action in REBINDABLE:
		if InputMap.has_action(action):
			_default_events[action] = InputMap.action_get_events(action).duplicate()
	if not LaunchArgs.has("default_settings"):
		_cfg.load(PATH)
	apply_all()


func value(section: String, key: String) -> Variant:
	return _cfg.get_value(section, key, DEFAULTS[section][key])


func set_value(section: String, key: String, v: Variant, save_now: bool = true) -> void:
	_cfg.set_value(section, key, v)
	_apply(section, key)
	if save_now:
		save()
	changed.emit(section, key)


## Throw away unsaved changes: reload from disk and apply.
func reload() -> void:
	_cfg = ConfigFile.new()
	if not LaunchArgs.has("default_settings"):
		_cfg.load(PATH)
	apply_all()


func save() -> void:
	_cfg.save(PATH)


func reset_all() -> void:
	_cfg = ConfigFile.new()
	for action in _default_events:
		_restore_default(action)
	apply_all()
	save()


func apply_all() -> void:
	for section in DEFAULTS:
		for key in DEFAULTS[section]:
			_apply(section, key)


func _apply(section: String, key: String) -> void:
	var v: Variant = value(section, key)
	match [section, key]:
		["graphics", "fullscreen"]:
			if DisplayServer.get_name() != "headless":
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if v else DisplayServer.WINDOW_MODE_WINDOWED)
		["graphics", "vsync"]:
			if DisplayServer.get_name() != "headless":
				DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if v else DisplayServer.VSYNC_DISABLED)
		["graphics", "fur"]:
			Fuzzy.fur_enabled = bool(v)
			for f in get_tree().get_nodes_in_group(Fuzzy.GROUP):
				for s in (f as Fuzzy).fur_shells:
					s.visible = bool(v) and (f as Fuzzy).state != Fuzzy.State.GHOST
		["graphics", "shadows"]:
			for l in get_tree().get_nodes_in_group(&"shadow_lights"):
				(l as Light3D).shadow_enabled = bool(v)
		["graphics", "render_scale"]:
			get_viewport().scaling_3d_scale = clampf(float(v), 0.5, 1.0)
		["graphics", "max_fps"]:
			Engine.max_fps = int(v)
		["audio", "master"]:
			_bus_volume("Master", float(v))
		["audio", "sfx"]:
			_bus_volume(Sfx.BUS, float(v))
		["audio", "music"]:
			_bus_volume(Music.BUS, float(v))
		["audio", "voice"]:
			for b in ["Proximity", "BossPA", "Ghost"]:
				_bus_volume(b, float(v))
		["controls", "binds"]:
			var binds: Dictionary = v
			for action in _default_events:
				if binds.has(action):
					_apply_bind(action, binds[action])
				else:
					_restore_default(action)
		["access", "text_scale"]:
			# scales the whole UI (titles and HUD too, not just default-sized text)
			get_tree().root.content_scale_factor = clampf(float(v), 0.75, 1.75)


func _bus_volume(bus: String, linear: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i == -1:
		AudioServer.add_bus()
		i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, bus)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(linear, 0.0001)))
	AudioServer.set_bus_mute(i, linear <= 0.001)


# --- helpers other systems read --------------------------------------------------------

func mouse_mult() -> float:
	return clampf(float(value("controls", "mouse_sensitivity")), 0.1, 4.0)


func invert_y() -> bool:
	return bool(value("controls", "invert_y"))


func shake_mult() -> float:
	return clampf(float(value("access", "screen_shake")), 0.0, 1.5)


func flashing() -> bool:
	return bool(value("access", "flashing"))


# --- keybinds ------------------------------------------------------------------------

## Serialised form of a key or mouse button event.
static func event_to_dict(e: InputEvent) -> Dictionary:
	if e is InputEventKey:
		var k := e as InputEventKey
		return {"type": "key", "code": int(k.physical_keycode if k.physical_keycode != 0 else k.keycode)}
	if e is InputEventMouseButton:
		return {"type": "mouse", "button": int((e as InputEventMouseButton).button_index)}
	return {}


static func dict_to_event(d: Dictionary) -> InputEvent:
	match str(d.get("type", "")):
		"key":
			var k := InputEventKey.new()
			k.physical_keycode = int(d.code) as Key
			return k
		"mouse":
			var m := InputEventMouseButton.new()
			m.button_index = int(d.button) as MouseButton
			return m
	return null


static func event_label(e: InputEvent) -> String:
	if e is InputEventKey:
		var k := e as InputEventKey
		var code := k.physical_keycode if k.physical_keycode != 0 else k.keycode
		return OS.get_keycode_string(code)
	if e is InputEventMouseButton:
		return ["?", "Left Mouse", "Right Mouse", "Middle Mouse", "Wheel Up", "Wheel Down"][clampi((e as InputEventMouseButton).button_index, 0, 5)]
	return "?"


## The binding shown in the menu: the first keyboard or mouse event.
func primary_event(action: String) -> InputEvent:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey or e is InputEventMouseButton:
			return e
	return null


func rebind(action: String, e: InputEvent) -> void:
	var d := event_to_dict(e)
	if d.is_empty() or not _default_events.has(action):
		return
	var binds: Dictionary = (value("controls", "binds") as Dictionary).duplicate()
	binds[action] = d
	set_value("controls", "binds", binds)


func _apply_bind(action: String, d: Dictionary) -> void:
	var e := dict_to_event(d)
	if e == null:
		return
	_restore_default(action)
	var old := primary_event(action)
	if old:
		InputMap.action_erase_event(action, old)
	InputMap.action_add_event(action, e)


func _restore_default(action: String) -> void:
	InputMap.action_erase_events(action)
	for e in _default_events.get(action, []):
		InputMap.action_add_event(action, e)
