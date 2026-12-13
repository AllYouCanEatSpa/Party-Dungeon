class_name ShopUI
extends PanelContainer
## The Wandering Shop's menu: tier 1 and 2 weapons for coins.

var shop: ShopBeast
var _list: VBoxContainer
var _title: Label
var _status: Label
var _keeper: Label
var _purse: Label


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_CENTER)
	custom_minimum_size = Vector2(460, 0)
	add_theme_stylebox_override("panel", UiTheme.frame(26))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	_title = UiTheme.title("", 32)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_title)
	_keeper = Label.new()
	_keeper.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_keeper.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	v.add_child(_keeper)
	var purse := HBoxContainer.new()
	purse.alignment = BoxContainer.ALIGNMENT_CENTER
	purse.add_theme_constant_override("separation", 6)
	v.add_child(purse)
	purse.add_child(UiTheme.icon_rect("coin", 26))
	_purse = Label.new()
	_purse.add_theme_font_override("font", UiTheme.heading_font())
	_purse.add_theme_font_size_override("font_size", 24)
	_purse.add_theme_color_override("font_color", UiTheme.ACCENT)
	purse.add_child(_purse)
	v.add_child(HSeparator.new())
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	v.add_child(_list)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_color_override("font_color", UiTheme.ACCENT_2)
	v.add_child(_status)
	var close := Button.new()
	close.text = "Leave"
	close.pressed.connect(hide_shop)
	v.add_child(close)
	Events.shop_opened.connect(show_shop)
	Events.shop_result.connect(_on_result)
	Events.coins_changed.connect(func(_p, _c): if visible: _refresh())


func show_shop(s: Node) -> void:
	shop = s as ShopBeast
	_status.text = ""
	_refresh()
	visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func hide_shop() -> void:
	visible = false
	if Game.in_session() and not Game.local_is_boss():
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _refresh() -> void:
	for c in _list.get_children():
		c.queue_free()
	var mine := Game.coins_of(Net.my_id())
	_title.text = shop.def.display_name
	_keeper.text = "%s, shopkeeper" % shop.def.keeper_name
	_purse.text = "%d coins" % mine
	for w in shop.stock():
		var b := Button.new()
		b.custom_minimum_size.y = 50
		b.disabled = mine < w.price
		b.pressed.connect(func(): shop.buy(w.id))
		_list.add_child(b)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 10)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE)
		row.offset_left = 16
		row.offset_right = -16
		row.offset_bottom = -6
		b.add_child(row)
		var tier := Label.new()
		tier.text = "T%d" % w.tier
		tier.add_theme_font_override("font", UiTheme.heading_font())
		tier.add_theme_color_override("font_color", UiTheme.ACCENT_2 if w.tier == 1 else UiTheme.ACCENT)
		row.add_child(tier)
		var item := Label.new()
		item.text = w.display_name
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item.clip_text = true
		row.add_child(item)
		var dmg := Label.new()
		dmg.text = "dmg %d" % w.damage
		dmg.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
		dmg.add_theme_font_size_override("font_size", 16)
		row.add_child(dmg)
		row.add_child(UiTheme.icon_rect("coin", 22))
		var price := Label.new()
		price.text = str(w.price)
		price.custom_minimum_size.x = 30
		price.add_theme_font_override("font", UiTheme.heading_font())
		price.add_theme_color_override("font_color", UiTheme.ACCENT if mine >= w.price else UiTheme.DANGER)
		row.add_child(price)
		if b.disabled:
			row.modulate.a = 0.6


func _on_result(weapon_id: String, result: String) -> void:
	var w := Tuning.weapon_def(weapon_id)
	_status.text = ("Bought the %s!" % w.display_name) if result == "" else ("Can't buy: " + result)
	if result == "":
		hide_shop()


func _process(_delta: float) -> void:
	position = (get_viewport_rect().size - size) / 2
	if visible and shop and is_instance_valid(shop):
		var me := GameMain.find(get_tree())
		var f: Fuzzy = me.local_fuzzy() if me else null
		if f == null or f.global_position.distance_to(shop.global_position) > shop.interact_range + 3.0:
			hide_shop()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		hide_shop()
		get_viewport().set_input_as_handled()
