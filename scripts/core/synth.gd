class_name Synth
## Tiny procedural synthesizer for placeholder sound effects and music. Everything is
## generated at runtime into AudioStreamWAV, so the repo ships no audio files yet.

enum Wave { SINE, SQUARE, TRIANGLE, SAW, NOISE }

const RATE := 22050


## One voice: a tone sweeping f0 -> f1 over `dur` seconds with an attack/decay envelope.
## seg keys: wave, f0, f1, dur, vol, attack, vibrato (Hz), at (start time).
static func render(segments: Array, rate: int = RATE) -> PackedFloat32Array:
	var length := 0.0
	for s: Dictionary in segments:
		length = maxf(length, float(s.get("at", 0.0)) + float(s.dur))
	var n := int(length * rate) + 1
	var out := PackedFloat32Array()
	out.resize(n)
	var noise_state := 12345
	for s: Dictionary in segments:
		var wave: int = s.get("wave", Wave.SINE)
		var f0: float = s.get("f0", 440.0)
		var f1: float = s.get("f1", f0)
		var dur: float = s.dur
		var vol: float = s.get("vol", 0.5)
		var attack: float = s.get("attack", 0.005)
		var vib: float = s.get("vibrato", 0.0)
		var start := int(float(s.get("at", 0.0)) * rate)
		var count := int(dur * rate)
		var phase := 0.0
		var held := 0.0
		for i in count:
			var t := float(i) / rate
			var k := t / dur
			var f := lerpf(f0, f1, k) * (1.0 + (0.03 * sin(TAU * vib * t) if vib > 0.0 else 0.0))
			phase = fmod(phase + f / rate, 1.0)
			var v := 0.0
			match wave:
				Wave.SINE:
					v = sin(TAU * phase)
				Wave.SQUARE:
					v = 1.0 if phase < 0.5 else -1.0
				Wave.TRIANGLE:
					v = 4.0 * absf(phase - 0.5) - 1.0
				Wave.SAW:
					v = 2.0 * phase - 1.0
				Wave.NOISE:
					# sample-and-hold noise, pitch sets how often it changes
					if phase < f / rate or i == 0:
						noise_state = (noise_state * 1103515245 + 12345) & 0x7fffffff
						held = float(noise_state) / 0x3fffffff - 1.0
					v = held
			var env := minf(t / maxf(attack, 0.0001), 1.0) * pow(1.0 - k, 1.6)
			var j := start + i
			if j < n:
				out[j] += v * vol * env
	return out


static func to_stream(samples: PackedFloat32Array, rate: int = RATE, loop: bool = false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w


static func note_hz(semitones_from_a4: float) -> float:
	return 440.0 * pow(2.0, semitones_from_a4 / 12.0)
