class_name LobbyUI
extends Control
## Main menu + lobby: name, fur color, pattern / eyes / hat, mic mode, host / join by
## IP or through Steam, player list with Party Points, ready-up, Start.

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
var _voice_reveals: CheckBox
var _steam_host: Button
var _steam_invite: Button


func _ready() -> void:
	UiTheme.fill(self)
	var bg := TextureRect.new()
	bg.name = "Background"
	var grad := Gradient.new()
	grad.set_color(0, Color(0.2, 0.13, 0.3))
	grad.set_color(1, Color(0.06, 0.04, 0.1))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.0)
	gt.fill_to = Vector2(1.1, 1.1)
	bg.texture = gt
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	UiTheme.fill(bg)
	add_child(bg)
	var margin := MarginContainer.new()
	UiTheme.fill(margin)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 40)
	add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 28)
	page.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(page)

	var head := VBoxContainer.new()
	head.add_theme_constant_override("separation", 2)
	page.add_child(head)
	var title := UiTheme.title("PARTY DUNGEON", 72)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_constant_override("outline_size", 14)
	head.add_child(title)
	var tagline := Label.new()
	tagline.text = "One friend is crowned Boss. Everyone else runs the dungeon."
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tagline.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	head.add_child(tagline)

	var cards := HBoxContainer.new()
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	cards.add_theme_constant_override("separation", 24)
	page.add_child(cards)

	# --- Your Fuzzy ---------------------------------------------------------------
	var you := _card(cards, "Your Fuzzy")
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "Your name"
	_name_edit.max_length = 16
	var profile := Cosmetics.load_profile()
	if profile.get("name", "") != "":
		Net.set_local_name(profile.name)
	elif Net.steam and Net.steam.my_name() != "":
		Net.set_local_name(Net.steam.my_name())
	if profile.has("color"):
		Net.set_local_color(profile.color)
	if not profile.is_empty():
		Net.set_local_cosmetics(profile)
	_name_edit.text = Net.local_info.name
	_name_edit.text_changed.connect(func(t): Net.set_local_name(t); _save_profile())
	_field(you, "Name", _name_edit)

	_swatches = HBoxContainer.new()
	_swatches.add_theme_constant_override("separation", 8)
	for c in Net.FUR_COLORS:
		var b := Button.new()
		b.custom_minimum_size = Vector2(36, 36)
		b.tooltip_text = "Fur color"
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func(): Net.set_local_color(c); _save_profile(); _refresh())
		_swatches.add_child(b)
	_field(you, "Fur", _swatches)
	_paint_swatches()
	var looks := GridContainer.new()
	looks.columns = 3
	looks.add_theme_constant_override("h_separation", 8)
	for k in [["pattern", Cosmetics.PATTERNS], ["eyes", Cosmetics.EYES], ["hat", Cosmetics.HATS]]:
		var cap := Label.new()
		cap.text = str(k[0]).capitalize()
		cap.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
		cap.add_theme_font_size_override("font_size", 16)
		looks.add_child(cap)
	for k in [["pattern", Cosmetics.PATTERNS], ["eyes", Cosmetics.EYES], ["hat", Cosmetics.HATS]]:
		var pick := OptionButton.new()
		pick.name = "Pick_" + k[0]
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick.custom_minimum_size.x = 130
		for item in k[1]:
			pick.add_item(item)
		pick.selected = int(Net.local_info.get(k[0], 0))
		var key: String = k[0]
		pick.item_selected.connect(func(i): Net.set_local_cosmetics({"pattern": Net.local_info.pattern, "eyes": Net.local_info.eyes, "hat": Net.local_info.hat}.merged({key: i}, true)); _save_profile())
		looks.add_child(pick)
	you.add_child(looks)
	var mic := OptionButton.new()
	mic.name = "MicMode"
	for m in ["Off", "Push to talk (B)", "Open mic"]:
		mic.add_item(m)
	mic.selected = Voice.mic_mode
	mic.item_selected.connect(func(i): Voice.set_mic_mode(i))
	_field(you, "Microphone", mic)

	# --- Play ---------------------------------------------------------------------
	var play := _card(cards, "Play")
	_menu = VBoxContainer.new()
	_menu.add_theme_constant_override("separation", 10)
	play.add_child(_menu)
	var host_btn := _big_button(_menu, "Host game", _on_host, true)
	host_btn.name = "HostButton"
	var join_row := HBoxContainer.new()
	join_row.add_theme_constant_override("separation", 8)
	_addr_edit = LineEdit.new()
	_addr_edit.text = "127.0.0.1"
	_addr_edit.placeholder_text = "Host address"
	_addr_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	join_row.add_child(_addr_edit)
	var join_btn := Button.new()
	join_btn.text = "Join"
	join_btn.custom_minimum_size.x = 96
	join_btn.pressed.connect(_on_join)
	join_row.add_child(join_btn)
	_menu.add_child(join_row)
	_steam_host = _big_button(_menu, "Host on Steam (friends can join)", func(): Net.steam.host_lobby())
	_steam_host.visible = Net.steam != null and Net.steam.available()
	if Net.steam:
		Net.steam.lobby_ready.connect(func(_id): _show_lobby())
		Net.steam.lobby_failed.connect(_show_menu)
	_menu.add_child(HSeparator.new())
	_big_button(_menu, "Playground (solo)", func(): Game.start_session("playground"))
	_big_button(_menu, "Explore a dungeon (solo)", func(): Game.start_session("dungeon"))
	_menu.add_child(HSeparator.new())
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 8)
	_menu.add_child(bottom)
	var settings_btn := Button.new()
	settings_btn.name = "SettingsButton"
	settings_btn.text = "Settings"
	settings_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings_btn.pressed.connect(func(): add_child(SettingsMenu.new()))
	bottom.add_child(settings_btn)
	var quit := Button.new()
	quit.name = "QuitButton"
	quit.text = "Quit"
	quit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quit.pressed.connect(func(): get_tree().quit())
	bottom.add_child(quit)

	_lobby = VBoxContainer.new()
	_lobby.add_theme_constant_override("separation", 10)
	_lobby.visible = false
	play.add_child(_lobby)
	var players_cap := Label.new()
	players_cap.text = "Players"
	players_cap.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	_lobby.add_child(players_cap)
	var list_panel := PanelContainer.new()
	list_panel.add_theme_stylebox_override("panel", UiTheme.box(Color(0, 0, 0, 0.25), 12, Color.TRANSPARENT, 10))
	list_panel.custom_minimum_size.y = 96
	_lobby.add_child(list_panel)
	_list = VBoxContainer.new()
	list_panel.add_child(_list)
	_ready_btn = Button.new()
	_ready_btn.toggle_mode = true
	_ready_btn.text = "Ready"
	_ready_btn.custom_minimum_size.y = 52
	_ready_btn.toggled.connect(func(on): Net.set_ready(on); _ready_btn.text = "Ready ✓" if on else "Ready")
	_level_pick = OptionButton.new()
	_level_pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_level_pick.add_item("Match")
	_level_pick.add_item("Dungeon sandbox")
	_level_pick.add_item("Playground")
	_level_pick.selected = 0
	var picks := HBoxContainer.new()
	picks.add_theme_constant_override("separation", 8)
	_lobby.add_child(picks)
	picks.add_child(_level_pick)
	_crown_pick = OptionButton.new()
	_crown_pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for m in ["Crown: rotate", "Crown: random", "Crown: volunteers", "Crown: underdog"]:
		_crown_pick.add_item(m)
	_crown_pick.selected = Game.rules.crown_mode
	_crown_pick.item_selected.connect(func(i): Game.rules.crown_mode = i)
	picks.add_child(_crown_pick)
	_voice_reveals = CheckBox.new()
	_voice_reveals.text = "Voice gives away your position"
	_voice_reveals.button_pressed = Game.rules.voice_reveals
	_voice_reveals.toggled.connect(func(on): Game.rules.voice_reveals = on)
	_lobby.add_child(_voice_reveals)
	_volunteer = CheckBox.new()
	_volunteer.text = "I want to be Boss"
	_volunteer.toggled.connect(Game.set_volunteer)
	_lobby.add_child(_volunteer)
	_steam_invite = _big_button(_lobby, "Invite Steam friends", func(): Net.steam.invite_friends())
	var go := HBoxContainer.new()
	go.add_theme_constant_override("separation", 8)
	_lobby.add_child(go)
	go.add_child(_ready_btn)
	_ready_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start_btn = _big_button(go, "Start", _on_start, true)
	_start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var leave := _big_button(go, "Leave", func(): Net.leave(); _show_menu(""))
	leave.custom_minimum_size.x = 110

	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD
	_status.custom_minimum_size.x = 360
	_status.add_theme_color_override("font_color", UiTheme.ACCENT_2)
	play.add_child(_status)

	var version := Label.new()
	version.name = "Version"
	version.text = "v%s" % ProjectSettings.get_setting("application/config/version", "dev")
	version.modulate = Color(1, 1, 1, 0.45)
	version.add_theme_font_size_override("font_size", 15)
	version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	version.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	version.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(version)

	Net.players_changed.connect(_refresh)
	Net.connection_succeeded.connect(func(): _show_lobby())
	Net.connection_failed.connect(_show_menu)
	Net.server_closed.connect(_show_menu)


## A titled panel in the menu's row of cards. Returns the column to fill.
func _card(parent: Control, heading: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(420, 0)
	panel.add_theme_stylebox_override("panel", UiTheme.shadowed(UiTheme.box(UiTheme.PANEL, 20, Color(1, 1, 1, 0.08), 22), 16))
	parent.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	panel.add_child(col)
	var h := UiTheme.title(heading, 26, UiTheme.TEXT)
	h.add_theme_constant_override("outline_size", 0)
	col.add_child(h)
	return col


## A caption above a control.
func _field(parent: Control, caption: String, control: Control) -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	var l := Label.new()
	l.text = caption
	l.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	l.add_theme_font_size_override("font_size", 16)
	v.add_child(l)
	v.add_child(control)
	parent.add_child(v)


func _big_button(parent: Control, label: String, fn: Callable, primary: bool = false) -> Button:
	var b := Button.new()
	b.text = label
	b.custom_minimum_size.y = 52
	b.pressed.connect(fn)
	if primary:
		b.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.ACCENT.darkened(0.1), 12, Color(1, 1, 1, 0.2), 9))
		b.add_theme_stylebox_override("hover", UiTheme.box(UiTheme.ACCENT.lightened(0.15), 12, Color.WHITE, 9))
		b.add_theme_color_override("font_color", UiTheme.INK)
		b.add_theme_color_override("font_hover_color", UiTheme.INK)
		b.add_theme_color_override("font_focus_color", UiTheme.INK)
	parent.add_child(b)
	return b


## Round colour swatches, with a ring around the one you're wearing.
func _paint_swatches() -> void:
	if _swatches == null:
		return
	var mine: Color = Net.local_info.get("color", Color.WHITE)
	for i in _swatches.get_child_count():
		var b := _swatches.get_child(i) as Button
		var c: Color = Net.FUR_COLORS[i]
		var picked := c.is_equal_approx(mine)
		var sb := UiTheme.box(c, 18, Color.WHITE if picked else Color(0, 0, 0, 0.3), 0, 3 if picked else 2)
		var hover := UiTheme.box(c.lightened(0.15), 18, UiTheme.ACCENT, 0, 3)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", hover)
		b.add_theme_stylebox_override("pressed", sb)
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _save_profile() -> void:
	Cosmetics.save_profile(Net.local_info)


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
	_paint_swatches()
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
		var pts: int = Game.party_points.get(id, 0)
		row.text = "● %s%s%s" % [p.get("name", "?"), tag, "  ★%d" % pts if pts > 0 else ""]
		row.add_theme_color_override("font_color", p.get("color", Color.WHITE))
		_list.add_child(row)
	_ready_btn.visible = not Net.is_host()
	_start_btn.visible = Net.is_host()
	_level_pick.visible = Net.is_host()
	_crown_pick.visible = Net.is_host()
	_voice_reveals.visible = Net.is_host()
	_steam_invite.visible = Net.steam != null and Net.steam.lobby_id != 0
	_start_btn.disabled = not Net.all_ready()
	var n := Net.players.size()
	_start_btn.text = "Start (%d)" % n
	if Net.is_host() and n < 3:
		_status.text = "Party Dungeon is made for 3–6 players. You can still start to test."
	elif Net.is_host():
		_status.text = ""
