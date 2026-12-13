extends TestCase
## Hero camera: the boom only collides with level geometry, never with things that move.


func _cam(target: Node3D) -> HeroCamera:
	var cam := HeroCamera.new()
	root.add_child(cam)
	cam.target = target
	cam.pitch = 0.0
	cam.yaw = 0.0
	return cam


func test_moving_bodies_do_not_push_the_camera_in() -> void:
	TestHelpers.floor_box(root)
	var f := TestHelpers.fuzzy(root, Vector3(0, 0.1, 0))
	var crate := RigidBody3D.new()
	crate.freeze = true
	var col := CollisionShape3D.new()
	col.shape = BoxShape3D.new()
	crate.add_child(col)
	crate.position = Vector3(0, 1.1, 2.0)  # right behind the Fuzzy, on the boom
	root.add_child(crate)
	var cam := _cam(f)
	await physics_frames(5)
	await tree.process_frame
	check_near(cam.boom, cam.distance, 0.01, "crate behind the player is ignored")


func test_walls_pull_in_at_once_and_ease_back_out() -> void:
	TestHelpers.floor_box(root)
	var f := TestHelpers.fuzzy(root, Vector3(0, 0.1, 0))
	var wall := GrayBox.box(root, "Wall", Vector3(4, 4, 0.5), Vector3(0, 2, 2.0))
	var cam := _cam(f)
	await physics_frames(5)
	await tree.process_frame
	check(cam.boom < 2.0, "wall behind pulls the camera in (got %.2f)" % cam.boom)
	wall.queue_free()
	await tree.process_frame
	await tree.process_frame
	check(cam.boom < cam.distance - 0.5, "eases out instead of popping (got %.2f)" % cam.boom)
	for i in 120:
		await tree.process_frame
	check_near(cam.boom, cam.distance, 0.05, "back to full length")
