class_name LobbyUI
extends Control
## Main menu + lobby: name, fur color, host / join by IP, player list, ready-up, Start.

var _menu: VBoxContainer
var _lobby: VBoxContainer
var _name_edit: LineEdit
var _addr_edit: LineEdit
var _status: Label
var _list: VBoxContainer
var _ready_btn: Button
var _start_btn: Button
var _swatches: HBoxContainer
var _level_pick: OptionButton
var _crown_pick: OptionButton
var _volunteer: CheckBox


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.1, 0.16, 0.92)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(420, 0)
	col.add_theme_constant_override("separation", 10)
	center.add_child(col)

	var title := Label.new()
	title.text = "PARTY DUNGEON"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 44)
	col.add_child(title)

	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "Your name"
	_name_edit.max_length = 16
	_name_edit.text = Net.local_info.name
	_name_edit.text_changed.connect(Net.set_local_name)
	col.add_child(_name_edit)

	_swatches = HBoxContainer.new()
	_swatches.alignment = BoxContainer.ALIGNMENT_CENTER
	for c in Net.FUR_COLORS:
		var b := Button.new()
		b.custom_minimum_size = Vector2(40, 40)
		var sb := StyleBoxFlat.new()
		sb.bg_color = c
		sb.set_corner_radius_all(20)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sb)
		b.add_theme_stylebox_override("pressed", sb)
		b.tooltip_text = "Fur color"
		b.pressed.connect(func(): Net.set_local_color(c); _refresh())
		_swatches.add_child(b)
	col.add_child(_swatches)

	_menu = VBoxContainer.new()
	col.add_child(_menu)
	var host_btn := Button.new()
	host_btn.name = "HostButton"
	host_btn.text = "Host game"
	host_btn.pressed.connect(_on_host)
	_menu.add_child(host_btn)
	var join_row := HBoxContainer.new()
	_addr_edit = LineEdit.new()
	_addr_edit.text = "127.0.0.1"
	_addr_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	join_row.add_child(_addr_edit)
	var join_btn := Button.new()
	join_btn.text = "Join"
	join_btn.pressed.connect(_on_join)
	join_row.add_child(join_btn)
	_menu.add_child(join_row)
	var solo := Button.new()
	solo.text = "Playground (solo)"
	solo.pressed.connect(func(): Game.start_session("playground"))
	_menu.add_child(solo)
	var solo_dungeon := Button.new()
	solo_dungeon.text = "Explore a dungeon (solo)"
	solo_dungeon.pressed.connect(func(): Game.start_session("dungeon"))
	_menu.add_child(solo_dungeon)

	_lobby = VBoxContainer.new()
	_lobby.visible = false
	col.add_child(_lobby)
	_list = VBoxContainer.new()
	_lobby.add_child(_list)
	_ready_btn = Button.new()
	_ready_btn.toggle_mode = true
	_ready_btn.text = "Ready"
	_ready_btn.toggled.connect(func(on): Net.set_ready(on))
	_lobby.add_child(_ready_btn)
	_level_pick = OptionButton.new()
	_level_pick.add_item("Match")
	_level_pick.add_item("Dungeon sandbox")
	_level_pick.add_item("Playground")
	_level_pick.selected = 0
	_lobby.add_child(_level_pick)
	_crown_pick = OptionButton.new()
	for m in ["Crown: rotate", "Crown: random", "Crown: volunteers", "Crown: underdog"]:
		_crown_pick.add_item(m)
	_crown_pick.selected = Game.rules.crown_mode
	_crown_pick.item_selected.connect(func(i): Game.rules.crown_mode = i)
	_lobby.add_child(_crown_pick)
	_volunteer = CheckBox.new()
	_volunteer.text = "I want to be Boss"
	_volunteer.toggled.connect(Game.set_volunteer)
	_lobby.add_child(_volunteer)
	_start_btn = Button.new()
	_start_btn.text = "Start"
	_start_btn.pressed.connect(_on_start)
	_lobby.add_child(_start_btn)
	var leave := Button.new()
	leave.text = "Leave"
	leave.pressed.connect(func(): Net.leave(); _show_menu(""))
	_lobby.add_child(leave)

	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD
	col.add_child(_status)

	Net.players_changed.connect(_refresh)
	Net.connection_succeeded.connect(func(): _show_lobby())
	Net.connection_failed.connect(_show_menu)
	Net.server_closed.connect(_show_menu)


func _on_start() -> void:
	match _level_pick.selected:
		0: Game.start_match()
		1: Game.start_session("dungeon")
		_: Game.start_session("playground")


func _on_host() -> void:
	var err := Net.host(LaunchArgs.get_int("port", Net.DEFAULT_PORT))
	if err != OK:
		_status.text = "Could not host: %s" % error_string(err)
		return
	_show_lobby()


func _on_join() -> void:
	var err := Net.join(_addr_edit.text.strip_edges(), LaunchArgs.get_int("port", Net.DEFAULT_PORT))
	_status.text = "Connecting..." if err == OK else "Could not join: %s" % error_string(err)


func _show_lobby() -> void:
	_menu.visible = false
	_lobby.visible = true
	_status.text = ""
	_refresh()


func _show_menu(message: String) -> void:
	_menu.visible = true
	_lobby.visible = false
	_ready_btn.button_pressed = false
	_status.text = message
	visible = true


func _refresh() -> void:
	if _list == null:
		return
	for c in _list.get_children():
		c.queue_free()
	var ids := Net.players.keys()
	ids.sort()
	for id in ids:
		var p: Dictionary = Net.players[id]
		var row := Label.new()
		var tag := " (host)" if id == 1 else (" ✓ ready" if p.get("ready", false) else "")
		row.text = "● %s%s" % [p.get("name", "?"), tag]
		row.add_theme_color_override("font_color", p.get("color", Color.WHITE))
		_list.add_child(row)
	_ready_btn.visible = not Net.is_host()
	_start_btn.visible = Net.is_host()
	_level_pick.visible = Net.is_host()
	_crown_pick.visible = Net.is_host()
	_start_btn.disabled = not Net.all_ready()
	var n := Net.players.size()
	_start_btn.text = "Start (%d players)" % n
	if Net.is_host() and n < 3:
		_status.text = "Party Dungeon is made for 3–6 players. You can still start to test."
	elif Net.is_host():
		_status.text = ""
