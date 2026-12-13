extends Node
## Headless test runner:
##   godot --headless --path . res://tests/test_runner.tscn [-- --filter=name]
## Runs every test_* method in tests/test_*.gd and exits non-zero on failure.

func _ready() -> void:
	var filter := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--filter="):
			filter = arg.substr(9)
	var total := 0
	var failed := 0
	var files := DirAccess.get_files_at("res://tests")
	files.sort()
	for f in files:
		if not (f.begins_with("test_") and f.ends_with(".gd")) or f == "test_runner.gd" or f == "test_case.gd":
			continue
		var script: GDScript = load("res://tests/" + f)
		var methods: Array = []
		for m in script.get_script_method_list():
			if String(m.name).begins_with("test_") and not methods.has(m.name):
				methods.append(m.name)
		for m in methods:
			if filter != "" and not (f + "::" + m).contains(filter):
				continue
			total += 1
			var t: TestCase = script.new()
			t.tree = get_tree()
			t.root = Node3D.new()
			t.root.name = "TestRoot"
			add_child(t.root)
			await t.call(m)
			if is_instance_valid(t.root):
				t.root.queue_free()
			await get_tree().process_frame
			if t.failures.is_empty():
				print("  ok    %s::%s" % [f, m])
			else:
				failed += 1
				print("  FAIL  %s::%s" % [f, m])
				for msg in t.failures:
					print("        - " + msg)
	print("\n%d tests, %d failed" % [total, failed])
	get_tree().quit(1 if failed > 0 or total == 0 else 0)
