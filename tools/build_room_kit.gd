extends SceneTree
## Builds every room in RoomKit.SPECS into scenes/dungeon/rooms/<id>.tscn and
## data/rooms/<id>.tres. Re-run after changing a spec:
##   godot --headless --path . -s res://tools/build_room_kit.gd

func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://scenes/dungeon/rooms")
	DirAccess.make_dir_recursive_absolute("res://data/rooms")
	for s in RoomKit.SPECS:
		var room := RoomKit.build(s)
		var packed := PackedScene.new()
		var err := packed.pack(room)
		if err == OK:
			err = ResourceSaver.save(packed, "res://scenes/dungeon/rooms/%s.tscn" % s.id)
		if err != OK:
			push_error("room %s: %s" % [s.id, error_string(err)])
			quit(1)
			return
		var def := RoomKit.make_def(s)
		def.scene = load("res://scenes/dungeon/rooms/%s.tscn" % s.id)
		err = ResourceSaver.save(def, "res://data/rooms/%s.tres" % s.id)
		if err != OK:
			push_error("def %s: %s" % [s.id, error_string(err)])
			quit(1)
			return
		room.free()
		print("built ", s.id)
	quit(0)
