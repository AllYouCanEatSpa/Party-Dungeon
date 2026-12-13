extends SceneTree
## Rewrites the [input] section of project.godot. Run:
##   godot --headless --path . -s res://tools/setup_input_map.gd
## Keeping the map here (instead of hand-editing project.godot) makes it reviewable.

const K := "key"
const M := "mouse"
const JB := "joy_button"
const JA := "joy_axis"

var ACTIONS := {
	# Hero
	"move_forward": [[K, KEY_W], [K, KEY_UP], [JA, JOY_AXIS_LEFT_Y, -1.0]],
	"move_back": [[K, KEY_S], [K, KEY_DOWN], [JA, JOY_AXIS_LEFT_Y, 1.0]],
	"move_left": [[K, KEY_A], [K, KEY_LEFT], [JA, JOY_AXIS_LEFT_X, -1.0]],
	"move_right": [[K, KEY_D], [K, KEY_RIGHT], [JA, JOY_AXIS_LEFT_X, 1.0]],
	"look_left": [[JA, JOY_AXIS_RIGHT_X, -1.0]],
	"look_right": [[JA, JOY_AXIS_RIGHT_X, 1.0]],
	"look_up": [[JA, JOY_AXIS_RIGHT_Y, -1.0]],
	"look_down": [[JA, JOY_AXIS_RIGHT_Y, 1.0]],
	"jump": [[K, KEY_SPACE], [JB, JOY_BUTTON_A]],
	"sprint": [[K, KEY_SHIFT], [JB, JOY_BUTTON_LEFT_STICK]],
	"bonk": [[M, MOUSE_BUTTON_LEFT], [JB, JOY_BUTTON_X]],
	"grab": [[M, MOUSE_BUTTON_RIGHT], [K, KEY_E], [JB, JOY_BUTTON_B]],
	"use_gizmo": [[K, KEY_F], [JB, JOY_BUTTON_Y]],
	"ping": [[M, MOUSE_BUTTON_MIDDLE], [K, KEY_Q], [JB, JOY_BUTTON_RIGHT_SHOULDER]],
	"emote": [[K, KEY_T], [JB, JOY_BUTTON_DPAD_UP]],
	# Boss (Overseer)
	"boss_zoom_in": [[M, MOUSE_BUTTON_WHEEL_UP], [JB, JOY_BUTTON_DPAD_UP]],
	"boss_zoom_out": [[M, MOUSE_BUTTON_WHEEL_DOWN], [JB, JOY_BUTTON_DPAD_DOWN]],
	"boss_fire": [[M, MOUSE_BUTTON_LEFT], [JB, JOY_BUTTON_A]],
	"boss_gaze": [[M, MOUSE_BUTTON_RIGHT], [JB, JOY_BUTTON_LEFT_SHOULDER]],
	"boss_overview": [[K, KEY_TAB], [JB, JOY_BUTTON_BACK]],
	"boss_pa": [[K, KEY_V], [JB, JOY_BUTTON_RIGHT_SHOULDER]],
	"boss_emote_1": [[K, KEY_Z]],
	"boss_emote_2": [[K, KEY_X]],
	"boss_emote_3": [[K, KEY_C]],
	"boss_emote_4": [[K, KEY_R]],
	"boss_emote_5": [[K, KEY_G]],
	"boss_emote_6": [[K, KEY_H]],
	"egg_slot_1": [[K, KEY_1]],
	"egg_slot_2": [[K, KEY_2]],
	"egg_slot_3": [[K, KEY_3]],
	"egg_slot_4": [[K, KEY_4]],
	"egg_slot_5": [[K, KEY_5]],
	"egg_slot_6": [[K, KEY_6]],
	# Shared
	"push_to_talk": [[K, KEY_B]],
	"pause": [[K, KEY_ESCAPE], [JB, JOY_BUTTON_START]],
	"toggle_debug": [[K, KEY_F3]],
	"toggle_console": [[K, KEY_QUOTELEFT]],
	"debug_regenerate": [[K, KEY_F5]],
}


func _init() -> void:
	for setting in ProjectSettings.get_property_list():
		var n: String = setting.name
		if n.begins_with("input/") and not n.begins_with("input/ui_"):
			ProjectSettings.set_setting(n, null)
	for action in ACTIONS:
		var events: Array = []
		for spec in ACTIONS[action]:
			events.append(_make_event(spec))
		ProjectSettings.set_setting("input/" + action, {"deadzone": 0.2, "events": events})
	var err := ProjectSettings.save()
	print("input map saved: ", error_string(err), " (", ACTIONS.size(), " actions)")
	quit(0 if err == OK else 1)


func _make_event(spec: Array) -> InputEvent:
	var e := _new_event(spec)
	e.device = -1  # all devices
	return e


func _new_event(spec: Array) -> InputEvent:
	match spec[0]:
		K:
			var e := InputEventKey.new()
			e.physical_keycode = spec[1]
			return e
		M:
			var e := InputEventMouseButton.new()
			e.button_index = spec[1]
			return e
		JB:
			var e := InputEventJoypadButton.new()
			e.button_index = spec[1]
			return e
		JA:
			var e := InputEventJoypadMotion.new()
			e.axis = spec[1]
			e.axis_value = spec[2]
			return e
	return null
