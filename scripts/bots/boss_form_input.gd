class_name BossFormInput
extends Node
## The Boss in person, on top of the normal Fuzzy controls (PlayerInput):
##   Grab (right mouse / E) = Crown Toss, F = Royal Stomp, Q = Decree,
##   1-6 = throw a saved egg, hold Tab = radial trap menu, Z X C R G H = emotes.

var main: Node


func _ready() -> void:
	main = GameMain.find(get_tree())


func _process(_delta: float) -> void:
	var f := get_parent() as Fuzzy
	if f == null or main == null or not f.is_multiplayer_authority() or Game.state != &"THRONE":
		return
	if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
		return
	var ab: BossAbilities = main.boss_abilities
	if Input.is_action_just_pressed("grab"):
		ab.request(BossAbilities.Ability.CROWN_TOSS)
	if Input.is_action_just_pressed("use_gizmo"):
		ab.request(BossAbilities.Ability.ROYAL_STOMP)
	if Input.is_action_just_pressed("ping"):
		ab.request(BossAbilities.Ability.DECREE)
	var ids: Array = main.boss_eggs.ids()
	for i in mini(ids.size(), 6):
		if Input.is_action_just_pressed("egg_slot_%d" % (i + 1)):
			throw_egg(f, ids[i])
	for i in Game.BOSS_EMOTES.size():
		if Input.is_action_just_pressed("boss_emote_%d" % (i + 1)):
			Game.send_boss_emote(i)


## Also used by the bot.
func throw_egg(f: Fuzzy, egg_id: String) -> void:
	main.boss_eggs.request_drop(egg_id, f.global_position + f.forward() * Game.rules.throne_egg_throw + Vector3.UP * 0.2)
