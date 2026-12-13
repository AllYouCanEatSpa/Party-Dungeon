class_name ShopBeast
extends CharacterBody3D
## The Wandering Shop: an invincible biomechanical beast that plods after the Hero
## group, with the witch shopkeeper riding on top. Heroes press grab next to it to
## buy tier 1 and tier 2 weapons with coins. Host simulates; clients interpolate.
## It never blocks a corridor: it only collides with the floor.

const INTERACT_GROUP := &"interactables"

var def: ShopDef
var interact_range := 3.2
var net_pos := Vector3.ZERO
var net_rot_y := 0.0
var _legs: Array[Node3D] = []
var _rider: Node3D
var look: ShopLook
var _t := 0.0
var _repath := 0.0
var agent: NavigationAgent3D


func _ready() -> void:
	def = Tuning.shop
	interact_range = def.interact_range
	add_to_group(INTERACT_GROUP)
	collision_layer = 0
	collision_mask = 1
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.6, 1.2, 2.4)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = 0.6
	add_child(col)
	_build_body()
	_fade_near_camera()
	agent = NavigationAgent3D.new()
	agent.radius = 0.9
	agent.path_desired_distance = 1.0
	add_child(agent)
	net_pos = position
	NetUtil.add_host_sync(self, [":net_pos", ":net_rot_y"], 0.1)


## The beast trails right behind the Heroes and the camera doesn't collide with it (it
## would bob in and out), so it dither-fades away when the camera gets close instead
## of filling the screen.
func _fade_near_camera() -> void:
	var done := {}
	for mi in find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).material_override as BaseMaterial3D
		if m == null:
			continue
		# materials come from Art's shared cache, so fade private copies
		if not done.has(m):
			var copy := m.duplicate() as BaseMaterial3D
			copy.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
			copy.distance_fade_min_distance = 1.0
			copy.distance_fade_max_distance = 2.6
			done[m] = copy
		(mi as MeshInstance3D).material_override = done[m]


func _build_body() -> void:
	look = ShopLook.new()
	look.build(self)
	_legs = look.legs
	_rider = look.rider
	var sign := Label3D.new()
	sign.text = "%s\n%s" % [def.display_name, "press grab to shop"]
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.font_size = 36
	sign.pixel_size = 0.006
	sign.outline_size = 10
	sign.position.y = 5.0
	add_child(sign)


func _physics_process(delta: float) -> void:
	_t += delta
	if not multiplayer.is_server():
		global_position = global_position.lerp(net_pos, 1.0 - exp(-8.0 * delta))
		rotation.y = lerp_angle(rotation.y, net_rot_y, 1.0 - exp(-8.0 * delta))
		_animate(Vector2(net_pos.x - global_position.x, net_pos.z - global_position.z).length() / maxf(delta, 0.001))
		return
	var goal := _group_center()
	var to_goal := goal - global_position
	to_goal.y = 0
	var dist := to_goal.length()
	if dist > def.catch_up_distance and goal != Vector3.INF:
		global_position = goal - to_goal.normalized() * def.follow_distance  # shortcut through the walls
	var want := Vector3.ZERO
	if goal != Vector3.INF and dist > def.follow_distance:
		_repath -= delta
		if _repath <= 0.0:
			_repath = 0.5
			agent.target_position = goal
		var next := agent.get_next_path_position() - global_position
		next.y = 0
		if next.length() < 0.1:
			next = to_goal
		want = next.normalized() * def.speed
		rotation.y = lerp_angle(rotation.y, atan2(-want.x, -want.z), 1.0 - exp(-4.0 * delta))
	velocity.x = move_toward(velocity.x, want.x, 10.0 * delta)
	velocity.z = move_toward(velocity.z, want.z, 10.0 * delta)
	velocity.y = 0.0 if is_on_floor() else velocity.y - 22.0 * delta
	move_and_slide()
	net_pos = global_position
	net_rot_y = rotation.y
	_animate(Vector2(velocity.x, velocity.z).length())


func _animate(speed: float) -> void:
	var k := clampf(speed / maxf(def.speed, 0.1), 0.0, 1.0)
	look.animate(_t, k, def.stride_bob)


## Middle of the living Heroes, or INF if there are none.
func _group_center() -> Vector3:
	var sum := Vector3.ZERO
	var n := 0
	for node in get_tree().get_nodes_in_group(Fuzzy.GROUP):
		var f := node as Fuzzy
		if f.owner_peer == Game.boss_id or f.state == Fuzzy.State.GHOST:
			continue
		sum += f.global_position
		n += 1
	return sum / n if n > 0 else Vector3.INF


## Host: a Hero pressed grab next to the beast. Their machine opens the shop.
func interact(f: Fuzzy) -> void:
	Net.send(f.owner_peer, self, &"_own_open_shop", [])


@rpc("any_peer", "call_remote", "reliable")
func _own_open_shop() -> void:
	if multiplayer.get_remote_sender_id() in [0, 1]:
		Events.shop_opened.emit(self)


func stock() -> Array[WeaponDef]:
	var out: Array[WeaponDef] = []
	for w in Tuning.weapon_defs:
		if def.sells_tiers.has(w.tier):
			out.append(w)
	return out


## Client: buy a weapon (the host checks coins, tier and distance).
func buy(weapon_id: String) -> void:
	Net.send(1, self, &"_srv_buy", [weapon_id])


@rpc("any_peer", "reliable")
func _srv_buy(weapon_id: String) -> void:
	if not multiplayer.is_server():
		return
	var peer := multiplayer.get_remote_sender_id()
	if peer == 0:
		peer = Net.my_id()
	var result := server_buy(peer, weapon_id)
	Net.send(peer, self, &"_own_buy_result", [weapon_id, result])


## Host: returns "" on success or a reason.
func server_buy(peer: int, weapon_id: String) -> String:
	var w := Tuning.weapon_def(weapon_id)
	if w == null or not def.sells_tiers.has(w.tier):
		return "not for sale"
	var f: Fuzzy = null
	for n in get_tree().get_nodes_in_group(Fuzzy.GROUP):
		if (n as Fuzzy).owner_peer == peer:
			f = n
	if f == null or f.global_position.distance_to(global_position) > interact_range + 3.0:
		return "too far"
	if not Game.spend_coins(peer, w.price):
		return "not enough coins"
	f.equip_weapon(weapon_id)
	return ""


@rpc("any_peer", "call_remote", "reliable")
func _own_buy_result(weapon_id: String, result: String) -> void:
	if multiplayer.get_remote_sender_id() in [0, 1]:
		Events.shop_result.emit(weapon_id, result)
