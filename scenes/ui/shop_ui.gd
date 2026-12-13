class_name ShopUI
extends PanelContainer
## The Wandering Shop's menu: tier 1 and 2 weapons for coins.

var shop: ShopBeast
var _list: VBoxContainer
var _title: Label
var _status: Label


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_CENTER)
	custom_minimum_size = Vector2(380, 0)
	var v := VBoxContainer.new()
	add_child(v)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 24)
	v.add_child(_title)
	_list = VBoxContainer.new()
	v.add_child(_list)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD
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
	_title.text = "%s · %s  —  you have %d coins" % [shop.def.display_name, shop.def.keeper_name, mine]
	for w in shop.stock():
		var b := Button.new()
		b.text = "Tier %d  %s  ·  dmg %d  ·  %d coins" % [w.tier, w.display_name, w.damage, w.price]
		b.disabled = mine < w.price
		b.pressed.connect(func(): shop.buy(w.id))
		_list.add_child(b)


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
