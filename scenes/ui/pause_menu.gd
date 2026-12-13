class_name PauseMenu
extends Control
## In-match menu on Esc / Start. The match keeps running (it's online): this only frees
## the mouse and offers Resume, Settings and Leave.

var _settings: SettingsMenu


func _ready() -> void:
	UiTheme.fill(self)
	visible = false
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.02, 0.06, 0.6)
	UiTheme.fill(bg)
	add_child(bg)
	var center := CenterContainer.new()
	UiTheme.fill(center)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(380, 0)
	panel.add_theme_stylebox_override("panel", UiTheme.frame(30))
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	var title := UiTheme.title("Paused", 40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var sub := Label.new()
	sub.text = "The match keeps going!"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	col.add_child(sub)
	col.add_child(HSeparator.new())
	for b in [["Resume", close], ["Settings", open_settings], ["Leave match", leave]]:
		var btn := Button.new()
		btn.name = str(b[0]).replace(" ", "")
		btn.text = b[0]
		btn.custom_minimum_size.y = 52
		btn.pressed.connect(b[1])
		if b[0] == "Resume":
			UiTheme.emphasize(btn)
		elif b[0] == "Leave match":
			UiTheme.emphasize(btn, "red")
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
	(find_child("Resume", true, false) as Button).grab_focus.call_deferred()


func close() -> void:
	var was_open := visible
	visible = false
	if _settings:
		_settings.close()
	# back to playing: grab the mouse again so the camera turns without an extra click
	if was_open and Game.in_session() and not Game.local_is_boss():
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func open_settings() -> void:
	_settings = SettingsMenu.new()
	_settings.closed.connect(func(): _settings = null)
	add_child(_settings)


func leave() -> void:
	close()
	Game.leave_match()
