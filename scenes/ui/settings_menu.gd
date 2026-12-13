class_name SettingsMenu
extends Control
## Settings screen (plan Phase 11): Graphics, Audio, Voice, Controls, Accessibility tabs.
## Everything applies immediately and is saved by the Settings autoload.

signal closed

var _waiting_for: String = ""
var _bind_buttons: Dictionary = {}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.03, 0.08, 0.75)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(620, 480)
	center.add_child(panel)
	var col := VBoxContainer.new()
	panel.add_child(col)
	var title := Label.new()
	title.text = "Settings"
	title.add_theme_font_size_override("font_size", 30)
	col.add_child(title)
	var tabs := TabContainer.new()
	tabs.name = "Tabs"
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(tabs)
	tabs.add_child(_graphics())
	tabs.add_child(_audio())
	tabs.add_child(_voice())
	tabs.add_child(_controls())
	tabs.add_child(_access())
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	col.add_child(row)
	var reset := Button.new()
	reset.text = "Reset to defaults"
	reset.pressed.connect(func(): Settings.reset_all(); _rebuild())
	row.add_child(reset)
	var done := Button.new()
	done.name = "Done"
	done.text = "Done"
	done.pressed.connect(close)
	row.add_child(done)


func close() -> void:
	_waiting_for = ""
	closed.emit()
	queue_free()


func _rebuild() -> void:
	var parent := get_parent()
	var again := SettingsMenu.new()
	again.closed.connect(func(): closed.emit())
	parent.add_child(again)
	queue_free()


func _page(page_name: String) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.name = page_name
	v.add_theme_constant_override("separation", 8)
	return v


func _row(page: Control, label: String, control: Control) -> void:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(240, 0)
	h.add_child(l)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(control)
	page.add_child(h)


func _check(page: Control, label: String, section: String, key: String) -> CheckBox:
	var c := CheckBox.new()
	c.name = key
	c.button_pressed = bool(Settings.value(section, key))
	c.toggled.connect(func(on): Settings.set_value(section, key, on))
	_row(page, label, c)
	return c


func _slider(page: Control, label: String, section: String, key: String, lo: float, hi: float, step: float) -> HSlider:
	var s := HSlider.new()
	s.name = key
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = float(Settings.value(section, key))
	s.custom_minimum_size = Vector2(200, 24)
	s.value_changed.connect(func(v): Settings.set_value(section, key, v))
	_row(page, label, s)
	return s


func _graphics() -> Control:
	var p := _page("Graphics")
	_check(p, "Fullscreen", "graphics", "fullscreen")
	_check(p, "V-Sync", "graphics", "vsync")
	_check(p, "Fur (turn off on slow PCs)", "graphics", "fur")
	_check(p, "Shadows", "graphics", "shadows")
	_slider(p, "3D resolution", "graphics", "render_scale", 0.5, 1.0, 0.05)
	var fps := OptionButton.new()
	fps.name = "max_fps"
	var caps := [0, 30, 60, 120, 144]
	for c in caps:
		fps.add_item("Unlimited" if c == 0 else "%d" % c)
	fps.selected = maxi(caps.find(int(Settings.value("graphics", "max_fps"))), 0)
	fps.item_selected.connect(func(i): Settings.set_value("graphics", "max_fps", caps[i]))
	_row(p, "Frame cap", fps)
	return p


func _audio() -> Control:
	var p := _page("Audio")
	_slider(p, "Master", "audio", "master", 0.0, 1.0, 0.05)
	_slider(p, "Sound effects", "audio", "sfx", 0.0, 1.0, 0.05)
	_slider(p, "Music", "audio", "music", 0.0, 1.0, 0.05)
	_slider(p, "Voice chat", "audio", "voice", 0.0, 1.0, 0.05)
	return p


func _voice() -> Control:
	var p := _page("Voice")
	var mic := OptionButton.new()
	mic.name = "MicMode"
	for m in ["Off", "Push to talk", "Open mic"]:
		mic.add_item(m)
	mic.selected = Voice.mic_mode
	mic.item_selected.connect(func(i): Voice.set_mic_mode(i))
	_row(p, "Microphone", mic)
	var devices := OptionButton.new()
	devices.name = "MicDevice"
	var list := AudioServer.get_input_device_list()
	for d in list:
		devices.add_item(d)
	devices.selected = maxi(list.find(AudioServer.input_device), 0)
	devices.item_selected.connect(func(i): AudioServer.input_device = list[i])
	_row(p, "Input device", devices)
	var note := Label.new()
	note.text = "Push to talk is B by default (Controls tab). The Boss's PA is V."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD
	p.add_child(note)
	return p


func _controls() -> Control:
	var scroll := ScrollContainer.new()
	scroll.name = "Controls"
	var p := _page("List")
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(p)
	_slider(p, "Mouse sensitivity", "controls", "mouse_sensitivity", 0.2, 3.0, 0.05)
	_check(p, "Invert camera Y", "controls", "invert_y")
	for action in Settings.REBINDABLE:
		if not InputMap.has_action(action):
			continue
		var b := Button.new()
		b.name = action
		_bind_buttons[action] = b
		_label_bind(action)
		b.pressed.connect(func(): _wait_for(action))
		_row(p, action.capitalize(), b)
	return scroll


func _label_bind(action: String) -> void:
	var e := Settings.primary_event(action)
	(_bind_buttons[action] as Button).text = Settings.event_label(e) if e else "(none)"


func _wait_for(action: String) -> void:
	_waiting_for = action
	(_bind_buttons[action] as Button).text = "Press a key or mouse button..."


func _input(event: InputEvent) -> void:
	if _waiting_for == "":
		return
	var ok: bool = (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventMouseButton and event.pressed)
	if not ok:
		return
	get_viewport().set_input_as_handled()
	var action := _waiting_for
	_waiting_for = ""
	if not (event is InputEventKey and (event as InputEventKey).keycode == KEY_ESCAPE):
		Settings.rebind(action, event)
	_label_bind(action)


func _access() -> Control:
	var p := _page("Accessibility")
	_slider(p, "Screen shake", "access", "screen_shake", 0.0, 1.5, 0.1)
	_check(p, "Flashing effects", "access", "flashing")
	_slider(p, "Text size", "access", "text_scale", 0.75, 1.75, 0.05)
	_check(p, "Hold to sprint (off = toggle)", "access", "hold_to_sprint")
	return p
