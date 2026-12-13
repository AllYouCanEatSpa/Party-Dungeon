extends Node
## Placeholder sound effects (plan Phase 10), synthesized at startup by Synth. Systems
## call Sfx.play(id, pos) on whichever peers should hear it; most hooks live on code
## paths that already run on every peer (state setters, call_local RPCs, Fx puffs).

const BUS := "SFX"
const MAX_3D := 24

## id -> segments for Synth.render
const RECIPES := {
	"jump": [{"wave": Synth.Wave.SQUARE, "f0": 300.0, "f1": 620.0, "dur": 0.12, "vol": 0.25}],
	"land": [{"wave": Synth.Wave.NOISE, "f0": 900.0, "f1": 300.0, "dur": 0.08, "vol": 0.3}],
	"bonk": [{"wave": Synth.Wave.SINE, "f0": 260.0, "f1": 120.0, "dur": 0.14, "vol": 0.6}, {"wave": Synth.Wave.NOISE, "f0": 3000.0, "f1": 800.0, "dur": 0.05, "vol": 0.25}],
	"hurt": [{"wave": Synth.Wave.SQUARE, "f0": 520.0, "f1": 180.0, "dur": 0.22, "vol": 0.3}],
	"poof": [{"wave": Synth.Wave.NOISE, "f0": 2400.0, "f1": 600.0, "dur": 0.25, "vol": 0.25, "attack": 0.02}],
	"coin": [{"wave": Synth.Wave.SQUARE, "f0": 988.0, "dur": 0.06, "vol": 0.2}, {"wave": Synth.Wave.SQUARE, "f0": 1319.0, "dur": 0.16, "vol": 0.2, "at": 0.06}],
	"egg_crack": [{"wave": Synth.Wave.NOISE, "f0": 5000.0, "f1": 1500.0, "dur": 0.12, "vol": 0.4}, {"wave": Synth.Wave.TRIANGLE, "f0": 700.0, "f1": 400.0, "dur": 0.1, "vol": 0.3, "at": 0.05}],
	"hatch": [{"wave": Synth.Wave.TRIANGLE, "f0": 200.0, "f1": 500.0, "dur": 0.3, "vol": 0.4}, {"wave": Synth.Wave.NOISE, "f0": 1500.0, "dur": 0.15, "vol": 0.2, "at": 0.25}],
	"pop": [{"wave": Synth.Wave.SINE, "f0": 900.0, "f1": 1400.0, "dur": 0.08, "vol": 0.4}],
	"shoot": [{"wave": Synth.Wave.NOISE, "f0": 4000.0, "f1": 1200.0, "dur": 0.08, "vol": 0.3}, {"wave": Synth.Wave.SQUARE, "f0": 400.0, "f1": 150.0, "dur": 0.06, "vol": 0.15}],
	"twang": [{"wave": Synth.Wave.TRIANGLE, "f0": 330.0, "f1": 300.0, "dur": 0.25, "vol": 0.4, "vibrato": 18.0}],
	"rocket": [{"wave": Synth.Wave.NOISE, "f0": 800.0, "f1": 2500.0, "dur": 0.35, "vol": 0.3, "attack": 0.05}],
	"boom": [{"wave": Synth.Wave.NOISE, "f0": 1200.0, "f1": 80.0, "dur": 0.6, "vol": 0.6}, {"wave": Synth.Wave.SINE, "f0": 90.0, "f1": 40.0, "dur": 0.5, "vol": 0.5}],
	"spit": [{"wave": Synth.Wave.NOISE, "f0": 600.0, "f1": 1800.0, "dur": 0.15, "vol": 0.3}],
	"downed": [{"wave": Synth.Wave.TRIANGLE, "f0": 440.0, "f1": 110.0, "dur": 0.6, "vol": 0.4}],
	"revive": [{"wave": Synth.Wave.TRIANGLE, "f0": 330.0, "dur": 0.1, "vol": 0.3}, {"wave": Synth.Wave.TRIANGLE, "f0": 440.0, "dur": 0.1, "vol": 0.3, "at": 0.1}, {"wave": Synth.Wave.TRIANGLE, "f0": 660.0, "dur": 0.25, "vol": 0.3, "at": 0.2}],
	"ghost": [{"wave": Synth.Wave.SINE, "f0": 600.0, "f1": 300.0, "dur": 0.9, "vol": 0.3, "vibrato": 6.0, "attack": 0.2}],
	"heal": [{"wave": Synth.Wave.SINE, "f0": 784.0, "f1": 1175.0, "dur": 0.4, "vol": 0.3, "vibrato": 8.0}],
	"gate": [{"wave": Synth.Wave.SAW, "f0": 60.0, "f1": 90.0, "dur": 1.2, "vol": 0.3, "attack": 0.3}, {"wave": Synth.Wave.NOISE, "f0": 200.0, "dur": 1.0, "vol": 0.15, "attack": 0.2}],
	"fanfare": [{"wave": Synth.Wave.SQUARE, "f0": 523.0, "dur": 0.12, "vol": 0.18}, {"wave": Synth.Wave.SQUARE, "f0": 659.0, "dur": 0.12, "vol": 0.18, "at": 0.12}, {"wave": Synth.Wave.SQUARE, "f0": 784.0, "dur": 0.12, "vol": 0.18, "at": 0.24}, {"wave": Synth.Wave.SQUARE, "f0": 1047.0, "dur": 0.4, "vol": 0.2, "at": 0.36}],
	"crown": [{"wave": Synth.Wave.TRIANGLE, "f0": 1568.0, "dur": 0.5, "vol": 0.25}, {"wave": Synth.Wave.TRIANGLE, "f0": 2093.0, "dur": 0.6, "vol": 0.2, "at": 0.08}, {"wave": Synth.Wave.TRIANGLE, "f0": 2637.0, "dur": 0.7, "vol": 0.15, "at": 0.16}],
	"snap": [{"wave": Synth.Wave.NOISE, "f0": 3500.0, "f1": 500.0, "dur": 0.18, "vol": 0.45}, {"wave": Synth.Wave.SQUARE, "f0": 180.0, "f1": 90.0, "dur": 0.12, "vol": 0.25}],
	"tick": [{"wave": Synth.Wave.SQUARE, "f0": 1800.0, "dur": 0.03, "vol": 0.15}],
	"click": [{"wave": Synth.Wave.SINE, "f0": 1200.0, "f1": 900.0, "dur": 0.04, "vol": 0.25}],
	"ping": [{"wave": Synth.Wave.SINE, "f0": 1320.0, "dur": 0.3, "vol": 0.3}],
	"solve": [{"wave": Synth.Wave.TRIANGLE, "f0": 523.0, "dur": 0.15, "vol": 0.3}, {"wave": Synth.Wave.TRIANGLE, "f0": 784.0, "dur": 0.15, "vol": 0.3, "at": 0.15}, {"wave": Synth.Wave.TRIANGLE, "f0": 1047.0, "dur": 0.4, "vol": 0.3, "at": 0.3}],
	"laugh": [{"wave": Synth.Wave.SQUARE, "f0": 700.0, "f1": 500.0, "dur": 0.08, "vol": 0.15}, {"wave": Synth.Wave.SQUARE, "f0": 700.0, "f1": 500.0, "dur": 0.08, "vol": 0.15, "at": 0.12}, {"wave": Synth.Wave.SQUARE, "f0": 650.0, "f1": 450.0, "dur": 0.1, "vol": 0.15, "at": 0.24}],
	"emote": [{"wave": Synth.Wave.SINE, "f0": 660.0, "f1": 880.0, "dur": 0.15, "vol": 0.25}],
	"stomp": [{"wave": Synth.Wave.SINE, "f0": 70.0, "f1": 35.0, "dur": 0.5, "vol": 0.7}, {"wave": Synth.Wave.NOISE, "f0": 600.0, "f1": 100.0, "dur": 0.4, "vol": 0.3}],
}

var streams: Dictionary = {}
var enabled := true
var _2d: Array[AudioStreamPlayer] = []
var _3d: Array[AudioStreamPlayer3D] = []
var _last_play: Dictionary = {}


func _ready() -> void:
	if AudioServer.get_bus_index(BUS) == -1:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, BUS)
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.bus = BUS
		add_child(p)
		_2d.append(p)
	_hook_events()


## Each trap gets its own telegraph: a warble whose pitch, wave and rhythm come from
## its id, so players learn traps by ear.
func telegraph_stream(trap_id: String) -> AudioStreamWAV:
	var key := "tele_" + trap_id
	if not streams.has(key):
		var h := hash(trap_id)
		var base := Synth.note_hz(float(h % 12) - 5.0)
		var wave: int = [Synth.Wave.SQUARE, Synth.Wave.TRIANGLE, Synth.Wave.SAW][(h >> 4) % 3]
		var beeps := 2 + (h >> 8) % 3
		var segs: Array = []
		for b in beeps:
			segs.append({"wave": wave, "f0": base * (1.0 + 0.25 * b), "dur": 0.09, "vol": 0.22, "at": b * 0.13})
		streams[key] = Synth.to_stream(Synth.render(segs))
	return streams[key]


func has_sound(id: String) -> bool:
	return RECIPES.has(id) or id.begins_with("tele_")


## Rendered on first use and cached.
func stream(id: String) -> AudioStreamWAV:
	if not streams.has(id):
		if id.begins_with("tele_"):
			return telegraph_stream(id.substr(5))
		if not RECIPES.has(id):
			return null
		streams[id] = Synth.to_stream(Synth.render(RECIPES[id]))
	return streams[id]


## Plays a sound. With a position it's 3D, otherwise 2D (UI, banners).
func play(id: String, pos: Variant = null, pitch_jitter: float = 0.08) -> void:
	if not enabled:
		return
	var stream := stream(id)
	if stream == null:
		return
	# the same sound many times in one frame is just noise
	var now := Engine.get_physics_frames()
	if _last_play.get(id, -10) >= now - 1 and pos == null:
		return
	_last_play[id] = now
	var pitch := 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	if pos is Vector3:
		var main := GameMain.find(get_tree())
		var scene: Node = main.get_node_or_null(^"World/Fx") if main else get_tree().current_scene
		if scene == null:
			return
		var p := _free_3d(scene)
		p.stream = stream
		p.global_position = pos
		p.pitch_scale = pitch
		p.play()
	else:
		for p in _2d:
			if not p.playing:
				p.stream = stream
				p.pitch_scale = pitch
				p.play()
				return


func _free_3d(scene: Node) -> AudioStreamPlayer3D:
	for p in _3d:
		if is_instance_valid(p) and not p.playing and p.is_inside_tree():
			return p
	_3d = _3d.filter(func(p): return is_instance_valid(p))
	if _3d.size() >= MAX_3D:
		return _3d[0]
	var np := AudioStreamPlayer3D.new()
	np.bus = BUS
	np.unit_size = 6.0
	np.max_distance = 45.0
	scene.add_child(np)
	_3d.append(np)
	return np


func _hook_events() -> void:
	Events.egg_smashed.connect(func(e: Node): play("egg_crack", (e as Node3D).global_position))
	Events.egg_hatched.connect(func(_e: Node, _id: String, pos: Vector3): play("hatch", pos))
	Events.monster_killed.connect(func(m: Node, _p: int): play("pop", (m as Node3D).global_position))
	Events.coins_changed.connect(_on_coins)
	Events.hero_downed.connect(func(f: Node, _c: String): play("downed", (f as Node3D).global_position))
	Events.hero_ghosted.connect(func(f: Node): play("ghost", (f as Node3D).global_position))
	Events.hero_revived.connect(func(f: Node, _p: int): play("revive", (f as Node3D).global_position))
	Events.ghost_healed.connect(func(_g: Node, t: Node): play("heal", (t as Node3D).global_position))
	Events.gate_opened.connect(func(): play("gate"))
	Events.banner.connect(func(_t: String, _c: Color, _time: float): play("fanfare"))
	Events.ping.connect(func(pos: Vector3, _p: int): play("ping", pos))
	Events.puzzle_solved.connect(func(p: Node): play("solve", (p as Node3D).global_position))
	Events.emote.connect(func(f: Node, i: int): play("laugh" if i == 1 else "emote", (f as Node3D).global_position))
	Events.boss_perk_chosen.connect(func(_id: String): play("crown"))


var _coins_seen: Dictionary = {}


func _on_coins(peer: int, coins: int) -> void:
	if peer == multiplayer.get_unique_id() and coins > _coins_seen.get(peer, 0):
		play("coin")
	_coins_seen[peer] = coins
