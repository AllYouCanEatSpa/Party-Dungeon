class_name TestCase
extends RefCounted
## Base class for tests. Methods named test_* are run by tests/test_runner.gd.
## A test may `await`; `tree` gives access to the running SceneTree.

var failures: PackedStringArray = []
var tree: SceneTree
var root: Node  ## Per-test scratch node; freed after each test.


func check(cond: bool, msg: String = "check failed") -> void:
	if not cond:
		failures.append(msg)


func check_eq(actual: Variant, expected: Variant, msg: String = "") -> void:
	if typeof(actual) != typeof(expected) or actual != expected:
		failures.append("%s expected %s, got %s" % [msg, str(expected), str(actual)])


func check_near(actual: float, expected: float, eps: float = 0.001, msg: String = "") -> void:
	if absf(actual - expected) > eps:
		failures.append("%s expected ~%s, got %s" % [msg, expected, actual])


func physics_frames(n: int) -> void:
	for i in n:
		await tree.physics_frame
