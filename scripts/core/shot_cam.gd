class_name ShotCam
extends Node
## Dev tool: saves screenshots and quits. Used to review art without a person at the
## keyboard. Run under a display (e.g. xvfb-run) with:
##   godot --path . -- --solo --level=dungeon --shots=/tmp/shots --shot-views="0,6,8>0,1,0;p:3,2,4"
## Each view is "camera>target" in world space. "p:x,y,z" is an offset from the local
## player looking at them, "n:Path/To/Node:x,y,z" an offset from any node under Main,
## "r:tag:x,y,z" an offset from the first room with that id, and "ui" keeps the game
## camera (for HUD and menu shots). --shot-wait=N frames before the first shot.

var main: GameMain
var out_dir := ""
var _cam: Camera3D


func _ready() -> void:
	out_dir = LaunchArgs.get_str("shots", "/tmp/shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	for i in LaunchArgs.get_int("shot-wait", 90):
		await get_tree().process_frame
	if LaunchArgs.has("gallery"):
		_gallery(LaunchArgs.get_str("gallery"))
		for i in 20:
			await get_tree().process_frame
	_cam = Camera3D.new()
	_cam.fov = 65.0
	add_child(_cam)
	var views := LaunchArgs.get_str("shot-views", "ui").split(";", false)
	var k := 0
	for v in views:
		var ok := _apply(v)
		for i in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		if ok:
			var img := get_viewport().get_texture().get_image()
			img.save_png("%s/%s_%02d.png" % [out_dir, LaunchArgs.get_str("shot-name", "shot"), k])
		k += 1
	get_tree().quit()


func _apply(v: String) -> bool:
	if v.begins_with("ui"):
		_cam.current = false
		# "ui:pause", "ui:settings", "ui:shop", "ui:results" open that screen first
		match v.trim_prefix("ui").trim_prefix(":"):
			"pause":
				main.pause_menu.open()
			"settings":
				main.pause_menu.close()
				main.get_node("UI").add_child(SettingsMenu.new())
			"shop":
				for c in main.get_node("UI").get_children():
					if c is SettingsMenu:
						c.queue_free()
				var beast := main.monsters.get_node_or_null("ShopBeast")
				if beast:
					main.shop_ui.show_shop(beast)
			"results":
				main.shop_ui.hide_shop()
				main.results_ui.visible = true
				main.results_ui._title.text = "HEROES WIN!"
				main.results_ui._title.add_theme_color_override("font_color", Color(0.5, 1, 0.6))
				main.results_ui._reason.text = ResultsUI.REASONS.boss_bonked
				main.results_ui._points.text = "Party Points: Fuzzy 3, Biscuit 2, Momo 1"
		return true
	var base := Vector3.ZERO
	var basis := Basis.IDENTITY
	var target: Variant = null
	if v.begins_with("p:"):
		var f: Node3D = main.local_fuzzy()
		if f == null:
			f = main.players.get_child(0) if main.players.get_child_count() > 0 else null
		if f == null:
			return false
		base = f.global_position
		target = base + Vector3.UP * 0.6
		v = v.substr(2)
	elif v.begins_with("g:"):
		base = GALLERY_AT
		target = base + Vector3.UP * 0.6
		v = v.substr(2)
	elif v.begins_with("n:"):
		var parts := v.split(":")
		var n := main.get_node_or_null(parts[1]) as Node3D
		if n == null:
			n = main.find_child(parts[1], true, false) as Node3D
		if n == null:
			return false
		base = n.global_position
		target = base + Vector3.UP * 0.8
		v = parts[2]
	elif v.begins_with("r:"):
		var parts := v.split(":")
		var dl := main.level as DungeonLevel
		if dl == null:
			return false
		var room: DungeonRoom = null
		for r in dl.rooms:
			if r.room_id == parts[1]:
				room = r
				break
		if room == null:
			return false
		base = room.global_position
		basis = room.global_transform.basis
		target = base + Vector3.UP * 1.0
		v = parts[2]
	var halves := v.split(">")
	var pos := base + basis * _vec(halves[0])
	if halves.size() > 1:
		target = base + basis * _vec(halves[1])
	if target == null:
		target = Vector3.ZERO
	_cam.global_position = pos
	_cam.look_at(target, Vector3.UP)
	_cam.current = true
	return true


const GALLERY_AT := Vector3(0, 0.02, 60)


## Lines up game objects on a stone stage far from the level, for art review.
## kinds (comma separated): props, traps, monsters, weapons, eggs
func _gallery(kinds: String) -> void:
	var stage := Node3D.new()
	stage.name = "Gallery"
	stage.position = GALLERY_AT
	main.world.add_child(stage)
	GrayBox.box(stage, "Floor", Vector3(40, 0.5, 14), Vector3(0, -0.27, 0), GrayBox.FLOOR)
	GrayBox.box(stage, "Wall", Vector3(40, 4, 0.5), Vector3(0, 2, -4), GrayBox.WALL)
	Art.flicker_light(stage, Vector3(0, 3, 2), Color(1, 0.8, 0.6), 2.0, 14.0)
	var items: Array[Node3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for kind in kinds.split(","):
		match kind:
			"eggs":
				for d in Tuning.egg_defs:
					var e := Egg.new()
					e.def = d
					e.freeze = true
					e.set_physics_process(false)
					items.append(e)
			"heroes":
				var cols := [Color(1.0, 0.55, 0.75), Color(0.4, 0.75, 1.0), Color(1.0, 0.8, 0.3), Color(0.55, 0.9, 0.5), Color(0.7, 0.5, 1.0), Color(0.95, 0.95, 0.95), Color(0.25, 0.25, 0.3)]
				for k in 7:
					var f: Fuzzy = GameMain.FUZZY_SCENE.instantiate()
					f.owner_peer = 9000 + k
					f.fur_color = cols[k]
					f.cosmetics = {"pattern": k % 4, "eyes": k % 4, "hat": k}
					f.display_name = ""
					f.set_physics_process(false)
					f.name = "Hero%d" % k
					items.append(f)
			"monsters":
				for d in Tuning.monster_defs:
					var m := Monster.new()
					m.def = d
					m.set_physics_process(false)
					items.append(m)
			"shop":
				var b := ShopBeast.new()
				b.set_physics_process(false)
				items.append(b)
			"weapons":
				for d in Tuning.weapon_defs:
					var holder := Node3D.new()
					var w := WeaponVisual.build(d)
					w.position.y = 0.8
					w.rotation.y = -PI / 2  # side on to the camera
					holder.add_child(w)
					items.append(holder)
			"traps":
				for d in Tuning.trap_defs:
					var t := Trap.create(d)
					t.set_physics_process(false)
					items.append(t)
			"props":
				var chest := WeaponChest.new()
				items.append(chest)
				var crate := Crate.new()
				crate.freeze = true
				crate.set_physics_process(false)
				crate.position.y = 0.3
				items.append(crate)
				for data in [{"kind": "coin"}, {"kind": "orb"}, {"kind": "gizmo", "gizmo": "lantern"}, {"kind": "gizmo", "gizmo": "cork"}, {"kind": "gizmo", "gizmo": "brolly"}, {"kind": "gizmo", "gizmo": "pogo"}, {"kind": "gizmo", "gizmo": "hush_hat"}, {"kind": "gizmo", "gizmo": "smoke_puff"}]:
					data["pos"] = Vector3.ZERO
					var p := Pickup.from_data(data, "P")
					p.set_meta("gallery", true)
					items.append(p)
				for prop: Node3D in [Props.brazier(), Props.crystals(rng), Props.mushrooms(rng), Props.bones(rng), Props.rubble(rng), Props.gold_pile(rng), Props.barrel(), Props.campfire()]:
					items.append(prop)
				var tw := Node3D.new()
				var torch := Props.torch()
				torch.position = Vector3(0, 2, -3.7)
				tw.add_child(torch)
				var flag := Props.banner(Color(0.6, 0.1, 0.2))
				flag.position = Vector3(1.2, 3.2, -3.7)
				tw.add_child(flag)
				items.append(tw)
	var spacing := LaunchArgs.get_str("gallery-gap", "2.6").to_float()
	var x := -(items.size() - 1) * spacing / 2.0
	for it in items:
		stage.add_child(it)
		it.position += Vector3(x, 0, 0)
		if it is Monster or it is ShopBeast or it is Egg or it is Fuzzy:
			it.rotation.y = PI  # face the camera (+Z)
			it.set_physics_process(false)
		if it is Pickup:
			it.set_process(false)
			it.visible = true
			it.position.y += 0.5
		x += spacing


func _vec(s: String) -> Vector3:
	var p := s.split_floats(",")
	return Vector3(p[0], p[1], p[2]) if p.size() >= 3 else Vector3.ZERO
