class_name Music
extends Node
## Placeholder procedural music (plan Phase 10). Four looping layers of the same length
## (bass, arpeggio, drums, lead) fade in as the Doom Clock runs down. In the Throne Room
## the lead layer swaps for the Boss Anthem, a melody seeded from the Boss's id.
## Purely local: no networking. Skipped in headless runs (nothing to hear).

const BUS := "Music"
const RATE := 11025
const BPM := 112.0
const BARS := 4
## A minor-ish progression, semitones from A4 for each bar's root.
const ROOTS := [-12, -16, -19, -14]
const SCALE := [0, 2, 3, 5, 7, 8, 10]

var players: Dictionary = {}
var intensity := 0.0
var anthem_for := 0
var _ready_done := false


static func beat_len() -> float:
	return 60.0 / BPM


static func loop_len() -> float:
	return beat_len() * 4.0 * BARS


## Pure: which layers should be audible at a given state and intensity (0..1).
static func layer_targets(state: StringName, level: float) -> Dictionary:
	match state:
		&"LOBBY", &"SANDBOX", &"RESULTS":
			return {"bass": 0.7, "arp": 0.4, "drums": 0.0, "lead": 0.0, "anthem": 0.0}
		&"CROWNING", &"BOSS_PREP":
			return {"bass": 0.8, "arp": 0.6, "drums": 0.3, "lead": 0.0, "anthem": 0.0}
		&"THRONE":
			return {"bass": 1.0, "arp": 0.7, "drums": 1.0, "lead": 0.0, "anthem": 1.0}
	return {
		"bass": 0.8,
		"arp": 0.4 + 0.6 * clampf(level * 2.0, 0.0, 1.0),
		"drums": clampf((level - 0.3) * 2.5, 0.0, 1.0),
		"lead": clampf((level - 0.65) * 3.0, 0.0, 1.0),
		"anthem": 0.0,
	}


static func render_layer(layer: String, seed_value: int = 0) -> PackedFloat32Array:
	var b := beat_len()
	var segs: Array = []
	match layer:
		"bass":
			for bar in BARS:
				for beat in 4:
					segs.append({"wave": Synth.Wave.TRIANGLE, "f0": Synth.note_hz(ROOTS[bar] - 12 + (7 if beat == 2 else 0)), "dur": b * 0.9, "vol": 0.45, "at": (bar * 4 + beat) * b})
		"arp":
			for bar in BARS:
				for step in 8:
					var deg: int = [0, 2, 4, 2, 0, 4, 2, 4][step]
					var semi: int = ROOTS[bar] + SCALE[deg]
					segs.append({"wave": Synth.Wave.SQUARE, "f0": Synth.note_hz(semi + 12), "dur": b * 0.4, "vol": 0.1, "at": (bar * 8 + step) * b * 0.5})
		"drums":
			for beat in BARS * 4:
				segs.append({"wave": Synth.Wave.SINE, "f0": 120.0, "f1": 45.0, "dur": 0.18, "vol": 0.7, "at": beat * b})
				segs.append({"wave": Synth.Wave.NOISE, "f0": 6000.0, "dur": 0.04, "vol": 0.18, "at": beat * b + b * 0.5})
				if beat % 2 == 1:
					segs.append({"wave": Synth.Wave.NOISE, "f0": 2500.0, "f1": 1200.0, "dur": 0.14, "vol": 0.35, "at": beat * b})
		"lead", "anthem":
			var rng := RandomNumberGenerator.new()
			rng.seed = hash("%s:%d" % [layer, seed_value])
			var t := 0.0
			var deg := 0
			while t < loop_len() - 0.01:
				var bar := int(t / (b * 4.0))
				var dur: float = b * [0.5, 1.0, 1.0, 1.5, 2.0][rng.randi_range(0, 4)]
				dur = minf(dur, loop_len() - t)
				deg = clampi(deg + rng.randi_range(-2, 2), -3, 9)
				var semi: int = ROOTS[bar] + 12 + SCALE[posmod(deg, 7)] + 12 * floori(deg / 7.0)
				var wave := Synth.Wave.SAW if layer == "anthem" else Synth.Wave.TRIANGLE
				segs.append({"wave": wave, "f0": Synth.note_hz(semi), "dur": dur * 0.95, "vol": 0.16 if layer == "anthem" else 0.18, "vibrato": 5.0, "attack": 0.02, "at": t})
				t += dur
	var out := Synth.render(segs, RATE)
	# trim or pad to the exact loop length so layers stay in step
	out.resize(int(loop_len() * RATE))
	return out


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if AudioServer.get_bus_index(BUS) == -1:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, BUS)
	for layer in ["bass", "arp", "drums", "lead"]:
		_add_player(layer, Synth.to_stream(render_layer(layer), RATE, true))
	for p: AudioStreamPlayer in players.values():
		p.play()
	_ready_done = true


func _add_player(layer: String, stream: AudioStream) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = layer.capitalize()
	p.bus = BUS
	p.stream = stream
	p.volume_db = -80.0
	add_child(p)
	players[layer] = p
	return p


func _process(delta: float) -> void:
	if not _ready_done:
		return
	if Game.state == &"RUN" or Game.state == &"THRONE":
		var total := maxf(Game.doom_seconds(), 1.0)
		intensity = 1.0 - Game.doom_left / total
	else:
		intensity = 0.0
	if Game.state == &"THRONE" and anthem_for != Game.boss_id:
		_start_anthem(Game.boss_id)
	var targets := layer_targets(Game.state, intensity)
	for layer in players:
		var p: AudioStreamPlayer = players[layer]
		var lin: float = targets.get(layer, 0.0)
		var want := linear_to_db(maxf(lin, 0.0001))
		p.volume_db = lerpf(p.volume_db, want, 1.0 - exp(-2.5 * delta))


## The Boss Anthem joins in step with the other layers.
func _start_anthem(boss: int) -> void:
	anthem_for = boss
	if players.has("anthem"):
		players["anthem"].queue_free()
		players.erase("anthem")
	var p := _add_player("anthem", Synth.to_stream(render_layer("anthem", boss), RATE, true))
	var bass: AudioStreamPlayer = players["bass"]
	p.play(bass.get_playback_position())
