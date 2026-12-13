extends Node
## Voice chat (plan §2.6): capture, send, playback, audio buses, loudness.
## Godot's own mic capture over the game's peer connection (ENet now; the same RPCs
## run over Steam's relay when the Steam peer is used). 16 kHz mono, µ-law, 20 ms frames.
##
## Routing (decided by each listener):
##   Hero      -> 3D on the speaker's Fuzzy (Proximity bus), muffled through walls.
##                The Boss in the Overseer only hears Heroes it can currently see.
##   Ghost     -> whisper (Ghost bus), heard by the living as a faint 2D voice.
##   Boss      -> Dungeon PA (BossPA bus, 2D, reverb and a deeper pitch) while overseeing;
##                3D like anyone else in the Throne Room.
## The speaker also tells the host how loud they are; with "Voice gives away your
## position" on, loud Heroes count as noise for Boss Sight.

enum MicMode { OFF, PUSH_TO_TALK, OPEN }

const RATE := 16000
const FRAME := 320  ## 20 ms
const BUSES := ["Mic", "Proximity", "BossPA", "Ghost"]
const OPEN_MIC_GATE := 0.02
const LOUD_SEND_INTERVAL := 0.1

var mic_mode: MicMode = MicMode.PUSH_TO_TALK
## Smoothed RMS of what this client is sending (0..1)
var loudness := 0.0
## For tests and the debug overlay
var packets_sent := 0
var packets_received := 0
## peer -> last route that played
var last_route: Dictionary = {}

var _capture: AudioEffectCapture
var _mic_player: AudioStreamPlayer
var _speakers: Dictionary = {}  # peer -> {route, player, playback}
var _pending := PackedFloat32Array()
var _loud_t := 0.0
var _muffle_t := 0.0
var _resample_pos := 0.0
var _since_submit := 99.0


func _ready() -> void:
	_setup_buses()
	var cfg := ConfigFile.new()
	if cfg.load(Cosmetics.PROFILE) == OK:
		mic_mode = cfg.get_value("voice", "mic_mode", MicMode.PUSH_TO_TALK)
	if LaunchArgs.has("nomic") or DisplayServer.get_name() == "headless":
		mic_mode = MicMode.OFF
	_apply_mic_mode()


func set_mic_mode(m: MicMode) -> void:
	mic_mode = m
	var cfg := ConfigFile.new()
	cfg.load(Cosmetics.PROFILE)
	cfg.set_value("voice", "mic_mode", int(m))
	cfg.save(Cosmetics.PROFILE)
	_apply_mic_mode()


func _apply_mic_mode() -> void:
	var want := mic_mode != MicMode.OFF
	if want and _mic_player == null:
		_mic_player = AudioStreamPlayer.new()
		_mic_player.stream = AudioStreamMicrophone.new()
		_mic_player.bus = "Mic"
		add_child(_mic_player)
		_mic_player.play()
	elif not want and _mic_player:
		_mic_player.queue_free()
		_mic_player = null


func _setup_buses() -> void:
	for b in BUSES:
		if AudioServer.get_bus_index(b) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	var mic := AudioServer.get_bus_index("Mic")
	AudioServer.set_bus_mute(mic, true)  # never hear yourself
	if AudioServer.get_bus_effect_count(mic) == 0:
		AudioServer.add_bus_effect(mic, AudioEffectCapture.new())
	_capture = AudioServer.get_bus_effect(mic, 0) as AudioEffectCapture
	var pa := AudioServer.get_bus_index("BossPA")
	if AudioServer.get_bus_effect_count(pa) == 0:
		var shift := AudioEffectPitchShift.new()
		shift.pitch_scale = 0.85
		AudioServer.add_bus_effect(pa, shift)
		var verb := AudioEffectReverb.new()
		verb.room_size = 0.85
		verb.wet = 0.35
		AudioServer.add_bus_effect(pa, verb)
	var ghost := AudioServer.get_bus_index("Ghost")
	if AudioServer.get_bus_effect_count(ghost) == 0:
		var hp := AudioEffectHighPassFilter.new()
		hp.cutoff_hz = 900
		AudioServer.add_bus_effect(ghost, hp)
		var verb := AudioEffectReverb.new()
		verb.wet = 0.5
		AudioServer.add_bus_effect(ghost, verb)
		AudioServer.set_bus_volume_db(ghost, -9.0)


func talking() -> bool:
	match mic_mode:
		MicMode.PUSH_TO_TALK:
			return Input.is_action_pressed("push_to_talk") or (Game.local_is_boss() and Input.is_action_pressed("boss_pa"))
		MicMode.OPEN:
			return true
	return false


func _process(delta: float) -> void:
	if _capture and _mic_player:
		var n := _capture.get_frames_available()
		if n > 0:
			var frames := _capture.get_buffer(n)
			if talking():
				submit_frames(frames, AudioServer.get_mix_rate())
	_since_submit += delta
	if _since_submit > 0.1:
		loudness = move_toward(loudness, 0.0, delta * 3.0)
	_loud_t -= delta
	if _loud_t <= 0.0 and Net.is_online():
		_loud_t = LOUD_SEND_INTERVAL
		Net.send(1, self, &"_srv_loudness", [loudness])
	_muffle_t -= delta
	if _muffle_t <= 0.0:
		_muffle_t = 0.2
		_update_muffling()


## Feed captured (or synthetic, for tests and bots) stereo frames at `rate` Hz.
func submit_frames(frames: PackedVector2Array, rate: float) -> void:
	var mono := resample(frames, rate)
	if mono.is_empty():
		return
	var level := rms(mono)
	loudness = lerpf(loudness, level, 0.5)
	_since_submit = 0.0
	if mic_mode == MicMode.OPEN and level < OPEN_MIC_GATE:
		return
	_pending.append_array(mono)
	while _pending.size() >= FRAME:
		var chunk := _pending.slice(0, FRAME)
		_pending = _pending.slice(FRAME)
		if Net.is_online():
			packets_sent += 1
			_cl_voice.rpc(encode(chunk))


## Downmix to mono and resample (linear) to RATE.
func resample(frames: PackedVector2Array, rate: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if frames.is_empty():
		return out
	var step := rate / RATE
	while _resample_pos < frames.size() - 1:
		var i := int(_resample_pos)
		var t := _resample_pos - i
		var a := (frames[i].x + frames[i].y) * 0.5
		var b := (frames[i + 1].x + frames[i + 1].y) * 0.5
		out.append(lerpf(a, b, t))
		_resample_pos += step
	_resample_pos -= frames.size() - 1
	return out


static func rms(samples: PackedFloat32Array) -> float:
	if samples.is_empty():
		return 0.0
	var sum := 0.0
	for s in samples:
		sum += s * s
	return sqrt(sum / samples.size())


## µ-law: 8 bits per sample.
static func encode(samples: PackedFloat32Array) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(samples.size())
	for i in samples.size():
		var x := clampf(samples[i], -1.0, 1.0)
		var y := signf(x) * log(1.0 + 255.0 * absf(x)) / log(256.0)
		out[i] = int(roundf((y + 1.0) * 127.5))
	return out


static func decode(data: PackedByteArray) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(data.size())
	for i in data.size():
		var y := data[i] / 127.5 - 1.0
		out[i] = signf(y) * (pow(256.0, absf(y)) - 1.0) / 255.0
	return out


# --- receiving ------------------------------------------------------------------------

@rpc("any_peer", "call_remote", "unreliable_ordered")
func _cl_voice(data: PackedByteArray) -> void:
	var speaker := multiplayer.get_remote_sender_id()
	if data.size() > FRAME * 2:
		return
	packets_received += 1
	var route := route_for(speaker)
	last_route[speaker] = route
	if route == "":
		return
	var s := _speaker(speaker, route)
	if s.is_empty():
		return
	var pb: AudioStreamGeneratorPlayback = s.playback
	if pb == null:
		return
	var samples := decode(data)
	if pb.get_frames_available() < samples.size():
		return  # we're behind: drop rather than lag
	for v in samples:
		pb.push_frame(Vector2(v, v))


## Where this listener plays `speaker`'s voice: "proximity", "overseer", "pa",
## "ghost", "lobby", or "" (not heard).
func route_for(speaker: int) -> String:
	var main := GameMain.find(get_tree())
	var f: Fuzzy = main.players.get_node_or_null(str(speaker)) as Fuzzy if main else null
	return decide_route(speaker, f, Game.state, Game.boss_id, multiplayer.get_unique_id(), main.boss_sight.visible_heroes if main else {})


static func decide_route(speaker: int, f: Fuzzy, state: StringName, boss: int, me: int, boss_sees: Dictionary) -> String:
	var in_match := state in [&"BOSS_PREP", &"RUN", &"THRONE"]
	if not in_match:
		return "proximity" if f else "lobby"
	if speaker == boss:
		return "proximity" if state == &"THRONE" and f else "pa"
	if f == null:
		return ""
	if f.state == Fuzzy.State.GHOST:
		return "" if me == boss and state != &"THRONE" else "ghost"
	if me == boss and state != &"THRONE":
		return "overseer" if boss_sees.has(speaker) else ""
	return "proximity"


func _speaker(peer: int, route: String) -> Dictionary:
	var s: Dictionary = _speakers.get(peer, {})
	var main := GameMain.find(get_tree())
	if not s.is_empty() and s.route == route and is_instance_valid(s.player):
		return s
	if not s.is_empty() and is_instance_valid(s.player):
		(s.player as Node).queue_free()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = RATE
	gen.buffer_length = 0.4
	var player: Node
	if route == "proximity":
		var f: Fuzzy = main.players.get_node_or_null(str(peer)) as Fuzzy if main else null
		if f == null:
			return {}
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = "Proximity"
		p3.unit_size = 4.0
		p3.max_distance = 30.0
		p3.position.y = f.stats.height * 0.8
		p3.stream = gen
		f.add_child(p3)
		player = p3
	else:
		var p2 := AudioStreamPlayer.new()
		p2.bus = {"pa": "BossPA", "ghost": "Ghost"}.get(route, "Master")
		p2.volume_db = -6.0 if route == "overseer" else 0.0
		p2.stream = gen
		add_child(p2)
		player = p2
	player.call("play")
	s = {"route": route, "player": player, "playback": player.call("get_stream_playback")}
	_speakers[peer] = s
	return s


## Walls between the listener's camera and a speaker muffle them.
func _update_muffling() -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return
	var space := cam.get_world_3d().direct_space_state
	for peer in _speakers:
		var s: Dictionary = _speakers[peer]
		if s.route != "proximity" or not is_instance_valid(s.player):
			continue
		var p3 := s.player as AudioStreamPlayer3D
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, p3.global_position, 1)
		var parent := p3.get_parent() as CollisionObject3D
		if parent:
			q.exclude = [parent.get_rid()]
		var blocked := not space.intersect_ray(q).is_empty()
		p3.attenuation_filter_cutoff_hz = 1200.0 if blocked else 20500.0
		p3.volume_db = -6.0 if blocked else 0.0


func forget(peer: int) -> void:
	if _speakers.has(peer) and is_instance_valid(_speakers[peer].player):
		(_speakers[peer].player as Node).queue_free()
	_speakers.erase(peer)


# --- host: loudness → Boss Sight ------------------------------------------------------

@rpc("any_peer", "call_remote", "unreliable")
func _srv_loudness(level: float) -> void:
	if not multiplayer.is_server():
		return
	host_loudness(multiplayer.get_remote_sender_id(), level)


func host_loudness(peer: int, level: float) -> void:
	level = clampf(level, 0.0, 1.0)
	Events.voice_loudness.emit(peer, level)
	if level < Game.rules.voice_noise_threshold or not Game.rules.voice_reveals:
		return
	var main := GameMain.find(get_tree())
	var f: Fuzzy = main.players.get_node_or_null(str(peer)) as Fuzzy if main else null
	if f and not Game.is_boss(peer) and f.hush_t <= 0.0:
		Events.fuzzy_noise.emit(f, clampf(level * Game.rules.voice_noise_scale, 0.0, 1.0))
