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
	if v == "ui":
		_cam.current = false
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


func _vec(s: String) -> Vector3:
	var p := s.split_floats(",")
	return Vector3(p[0], p[1], p[2]) if p.size() >= 3 else Vector3.ZERO
