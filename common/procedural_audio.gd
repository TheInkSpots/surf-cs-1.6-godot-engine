class_name ProceduralAudio
extends RefCounted

## Synthesizes lightweight 16-bit mono AudioStreamWAV sound effects on demand
## (gunshots, silencers, knife, footsteps, ladder rungs, explosions, C4, cash)
## with cached O(1) StringName lookup and zero external audio file requirements.

const SAMPLE_RATE: int = 22050
static var _cache: Dictionary = {}

static func get_sfx(sfx_id: StringName) -> AudioStreamWAV:
	if _cache.has(sfx_id):
		return _cache[sfx_id] as AudioStreamWAV

	var stream: AudioStreamWAV
	match sfx_id:
		&"shot_rifle":
			stream = _synth_gunshot(0.18, 160.0, 0.85, 1.0)
		&"shot_awp":
			stream = _synth_gunshot(0.36, 95.0, 1.0, 1.4)
		&"shot_pistol":
			stream = _synth_gunshot(0.13, 240.0, 0.7, 0.85)
		&"shot_silenced":
			stream = _synth_gunshot(0.09, 520.0, 0.35, 0.45)
		&"shot_shotgun":
			stream = _synth_gunshot(0.28, 110.0, 0.95, 1.25)
		&"knife_swing":
			stream = _synth_tone(0.11, 420.0, 180.0, 0.35, true)
		&"hitmarker":
			stream = _synth_tone(0.055, 1650.0, 950.0, 0.45, false)
		&"headshot":
			stream = _synth_tone(0.09, 2200.0, 1200.0, 0.65, false)
		&"c4_beep":
			stream = _synth_tone(0.08, 3100.0, 3100.0, 0.4, false)
		&"explosion":
			stream = _synth_gunshot(0.75, 48.0, 1.0, 1.85)
		&"cash":
			stream = _synth_tone(0.14, 1320.0, 1760.0, 0.35, false)
		&"checkpoint":
			stream = _synth_tone(0.12, 880.0, 1320.0, 0.35, false)
		&"step_concrete":
			stream = _synth_footstep(0.075, 145.0, 0.38, 11)
		&"step_sand":
			stream = _synth_footstep(0.09, 115.0, 0.55, 29)
		&"step_ladder":
			stream = _synth_tone(0.065, 680.0, 390.0, 0.28, true)
		&"jump_land":
			stream = _synth_footstep(0.11, 88.0, 0.62, 47)
		&"gravgun_grab":
			stream = _synth_tone(0.14, 260.0, 520.0, 0.32, false)
		&"boost_whoosh":
			stream = _synth_tone(0.22, 220.0, 740.0, 0.35, true)
		_:
			stream = _synth_tone(0.06, 600.0, 400.0, 0.25, false)

	_cache[sfx_id] = stream
	return stream

static func _synth_gunshot(duration: float, punch_hz: float, noise_amp: float, decay_scale: float) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(punch_hz * 100.0)
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 18.0 / decay_scale)
		var punch: float = sin(TAU * punch_hz * t * exp(-t * 6.0)) * 0.65
		var noise: float = rng.randf_range(-1.0, 1.0) * noise_amp
		var sample: float = clampf((punch + noise) * env, -1.0, 1.0)
		data.encode_s16(i * 2, int(sample * 32767.0))
	return _wrap_wav(data)

static func _synth_footstep(duration: float, thump_hz: float, grit_amp: float, seed_val: int) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var lp: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 36.0)
		var thump: float = sin(TAU * thump_hz * t * exp(-t * 12.0)) * 0.45
		var raw_noise: float = rng.randf_range(-1.0, 1.0)
		lp = lp * 0.72 + raw_noise * 0.28
		var sample: float = clampf((thump + lp * grit_amp) * env * 0.75, -1.0, 1.0)
		data.encode_s16(i * 2, int(sample * 32767.0))
	return _wrap_wav(data)

static func _synth_tone(duration: float, f0: float, f1: float, amp: float, add_noise: bool) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(f0)
	var phase: float = 0.0
	for i: int in range(count):
		var frac: float = float(i) / float(maxi(count, 1))
		var freq: float = lerpf(f0, f1, frac)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env: float = (1.0 - frac) * amp
		var s: float = sin(phase) * env
		if add_noise:
			s += rng.randf_range(-0.3, 0.3) * env
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	return _wrap_wav(data)

static func _wrap_wav(data: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav
