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
		if m == null or done.has(m):
			continue
		done[m] = true
		m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
		m.distance_fade_min_distance = 1.0
		m.distance_fade_max_distance = 2.6


func _build_body() -> void:
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.42, 0.45, 0.5)
	metal.metallic = 0.8
	metal.roughness = 0.35
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.3, 1.0, 0.8)
	glow.emission_enabled = true
	glow.emission = Color(0.2, 0.9, 0.7)
	var hide := StandardMaterial3D.new()
	hide.albedo_color = Color(0.45, 0.3, 0.35)
	# body: fleshy core with metal plating and glowing tubes
	var body := _mesh(BoxMesh.new(), hide, Vector3(0, 1.6, 0))
	(body.mesh as BoxMesh).size = Vector3(1.6, 1.1, 2.4)
	var plate := _mesh(BoxMesh.new(), metal, Vector3(0, 2.2, 0))
	(plate.mesh as BoxMesh).size = Vector3(1.7, 0.2, 2.0)
	for side in [-1.0, 1.0]:
		var tube := _mesh(CylinderMesh.new(), glow, Vector3(side * 0.85, 1.6, 0))
		(tube.mesh as CylinderMesh).top_radius = 0.08
		(tube.mesh as CylinderMesh).bottom_radius = 0.08
		(tube.mesh as CylinderMesh).height = 2.2
		tube.rotation_degrees.x = 90
	var head := _mesh(BoxMesh.new(), metal, Vector3(0, 1.9, -1.5))
	(head.mesh as BoxMesh).size = Vector3(0.9, 0.7, 0.8)
	for side in [-1.0, 1.0]:
		var eye := _mesh(SphereMesh.new(), glow, Vector3(side * 0.25, 2.0, -1.92))
		(eye.mesh as SphereMesh).radius = 0.1
		(eye.mesh as SphereMesh).height = 0.2
	for x in [-0.65, 0.65]:
		for z in [-0.9, 0.9]:
			var leg := Node3D.new()
			leg.position = Vector3(x, 1.2, z)
			add_child(leg)
			var lm := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.16
			cm.bottom_radius = 0.1
			cm.height = 1.2
			lm.mesh = cm
			lm.material_override = metal
			lm.position.y = -0.6
			leg.add_child(lm)
			_legs.append(leg)
	# the shopkeeper: a witch in a purple robe and pointy hat, riding on top
	_rider = Node3D.new()
	_rider.position = Vector3(0, 2.3, 0.2)
	add_child(_rider)
	var robe_mat := StandardMaterial3D.new()
	robe_mat.albedo_color = Color(0.45, 0.2, 0.6)
	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.95, 0.8, 0.7)
	var robe := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.18
	rm.bottom_radius = 0.38
	rm.height = 0.8
	robe.mesh = rm
	robe.material_override = robe_mat
	robe.position.y = 0.4
	_rider.add_child(robe)
	var face := MeshInstance3D.new()
	var fm := SphereMesh.new()
	fm.radius = 0.2
	fm.height = 0.4
	face.mesh = fm
	face.material_override = skin_mat
	face.position.y = 0.98
	_rider.add_child(face)
	var hat := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.0
	hm.bottom_radius = 0.24
	hm.height = 0.55
	hat.mesh = hm
	hat.material_override = robe_mat
	hat.position.y = 1.35
	hat.rotation_degrees.x = -12
	_rider.add_child(hat)
	var brim := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.42
	bm.bottom_radius = 0.42
	bm.height = 0.03
	brim.mesh = bm
	brim.material_override = robe_mat
	brim.position.y = 1.1
	_rider.add_child(brim)
	var sign := Label3D.new()
	sign.text = "%s\n%s" % [def.display_name, "press grab to shop"]
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.font_size = 36
	sign.pixel_size = 0.006
	sign.outline_size = 10
	sign.position.y = 4.2
	add_child(sign)


func _mesh(m: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi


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
	for i in _legs.size():
		_legs[i].rotation.x = sin(_t * 6.0 + (PI if i % 3 == 0 else 0.0)) * 0.5 * k
	_rider.position.y = 2.3 + absf(sin(_t * 6.0)) * def.stride_bob * k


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
