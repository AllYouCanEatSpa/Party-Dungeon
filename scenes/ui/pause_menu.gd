class_name PauseMenu
extends Control
## In-match menu on Esc / Start. The match keeps running (it's online): this only frees
## the mouse and offers Resume, Settings and Leave.

var _settings: SettingsMenu


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.45)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(300, 0)
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)
	var title := Label.new()
	title.text = "Paused (the match keeps going!)"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	for b in [["Resume", close], ["Settings", open_settings], ["Leave match", leave]]:
		var btn := Button.new()
		btn.name = str(b[0]).replace(" ", "")
		btn.text = b[0]
		btn.pressed.connect(b[1])
		col.add_child(btn)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and Game.in_session() and _settings == null:
		if visible:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()


func open() -> void:
	visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func close() -> void:
	visible = false
	if _settings:
		_settings.close()


func open_settings() -> void:
	_settings = SettingsMenu.new()
	_settings.closed.connect(func(): _settings = null)
	add_child(_settings)


func leave() -> void:
	close()
	Game.leave_match()
