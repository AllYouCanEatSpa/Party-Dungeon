class_name FuzzyInput
extends RefCounted
## What a Fuzzy wants to do this frame. Filled by PlayerInput (local human) or a bot.
## One-shot presses stay true until the Fuzzy consumes them.

var move := Vector2.ZERO   ## x = right, y = forward, length <= 1
var aim_yaw := 0.0         ## camera yaw; movement is relative to it
var sprint := false
var jump := false
var bonk := false
var grab := false
var bonk_held := false  ## held down: automatic weapons keep firing
var grab_held := false  ## held down: reviving a downed teammate
var use_gizmo := false
var ping := false


func consume_jump() -> bool:
	var j := jump
	jump = false
	return j


func consume_bonk() -> bool:
	var b := bonk
	bonk = false
	return b


func consume_grab() -> bool:
	var g := grab
	grab = false
	return g


func consume_gizmo() -> bool:
	var g := use_gizmo
	use_gizmo = false
	return g


func consume_ping() -> bool:
	var p := ping
	ping = false
	return p
