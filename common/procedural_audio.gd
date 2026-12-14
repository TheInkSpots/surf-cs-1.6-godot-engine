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
			stream = _synth_gunshot(0.19, 155.0, 0.85, 1.0, 0.55)
		&"shot_ak":
			stream = _synth_gunshot(0.22, 130.0, 0.92, 1.15, 0.45)
		&"shot_m4":
			stream = _synth_gunshot(0.16, 195.0, 0.78, 0.9, 0.65)
		&"shot_smg":
			stream = _synth_gunshot(0.11, 280.0, 0.65, 0.7, 0.72)
		&"shot_deagle":
			stream = _synth_gunshot(0.26, 115.0, 0.96, 1.25, 0.48)
		&"shot_awp":
			stream = _synth_gunshot(0.38, 88.0, 1.0, 1.45, 0.38)
		&"shot_pistol":
			stream = _synth_gunshot(0.13, 250.0, 0.70, 0.82, 0.68)
		&"shot_silenced":
			stream = _synth_gunshot(0.085, 560.0, 0.32, 0.42, 0.80)
		&"shot_shotgun":
			stream = _synth_gunshot(0.30, 102.0, 0.98, 1.30, 0.40)
		&"knife_swing":
			stream = _synth_tone(0.10, 520.0, 210.0, 0.28, true)
		&"knife_stab":
			stream = _synth_tone(0.14, 340.0, 130.0, 0.42, true)
		&"knife_hit_flesh":
			stream = _synth_gunshot(0.09, 140.0, 0.55, 0.55, 0.35)
		&"knife_hit_wall":
			stream = _synth_tone(0.08, 1400.0, 620.0, 0.40, true)
		&"hitmarker":
			stream = _synth_tone(0.055, 1650.0, 950.0, 0.45, false)
		&"headshot":
			stream = _synth_tone(0.09, 2200.0, 1200.0, 0.65, false)
		&"c4_beep":
			stream = _synth_tone(0.08, 3100.0, 3100.0, 0.4, false)
		&"explosion":
			stream = _synth_gunshot(0.75, 48.0, 1.0, 1.85, 0.25)
		&"prop_break":
			stream = _synth_gunshot(0.20, 180.0, 0.75, 0.85, 0.60)
		&"water_splash":
			stream = _synth_splash(0.12, 91)
		&"weapon_pickup":
			stream = _synth_tone(0.08, 620.0, 980.0, 0.25, false)
		&"reload_click":
			stream = _synth_tone(0.06, 980.0, 520.0, 0.24, true)
		&"bow_release":
			stream = _synth_tone(0.14, 380.0, 140.0, 0.42, true)
		&"arrow_hit":
			stream = _synth_tone(0.07, 520.0, 190.0, 0.45, true)
		&"sword_swing":
			stream = _synth_tone(0.16, 460.0, 160.0, 0.36, true)
		&"shield_charge":
			stream = _synth_tone(0.35, 180.0, 320.0, 0.48, true)
		&"war_horn":
			stream = _synth_tone(0.55, 220.0, 293.0, 0.46, false)
		&"cash":
			stream = _synth_tone(0.14, 1320.0, 1760.0, 0.35, false)
		&"checkpoint":
			stream = _synth_tone(0.12, 880.0, 1320.0, 0.35, false)
		&"step_concrete":
			stream = _synth_footstep(0.052, 210.0, 0.30, 11, false)
		&"step_concrete_2":
			stream = _synth_footstep(0.048, 235.0, 0.28, 19, false)
		&"step_sand":
			stream = _synth_footstep(0.072, 160.0, 0.36, 29, true)
		&"step_sand_2":
			stream = _synth_footstep(0.068, 175.0, 0.34, 37, true)
		&"step_ladder":
			stream = _synth_tone(0.055, 720.0, 420.0, 0.20, true)
		&"jump_land":
			stream = _synth_footstep(0.085, 120.0, 0.42, 47, false)
		&"gravgun_grab":
			stream = _synth_tone(0.14, 260.0, 520.0, 0.32, false)
		&"boost_whoosh":
			stream = _synth_tone(0.22, 220.0, 740.0, 0.35, true)
		_:
			stream = _synth_tone(0.06, 600.0, 400.0, 0.25, false)

	_cache[sfx_id] = stream
	return stream

static func _synth_gunshot(duration: float, punch_hz: float, noise_amp: float, decay_scale: float, brightness: float = 0.5) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(punch_hz * 100.0) + int(brightness * 997.0)
	var lp: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var crack_env: float = exp(-t * 75.0)
		var env: float = exp(-t * 14.0 / decay_scale)
		var punch: float = sin(TAU * punch_hz * t * exp(-t * 6.5)) * 0.72
		var raw: float = rng.randf_range(-1.0, 1.0)
		lp = lp * (1.0 - brightness * 0.55) + raw * (brightness * 0.55)
		var crack: float = raw * crack_env * 0.85
		var body_noise: float = lp * noise_amp * env * 1.1
		var sample: float = tanh((punch * env + body_noise + crack) * 1.35)
		data.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))
	return _wrap_wav(data)

static func _synth_footstep(duration: float, tap_hz: float, grit_amp: float, seed_val: int, sandy: bool) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var lp: float = 0.0
	var prev_lp: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var attack: float = minf(t / 0.004, 1.0)
		var decay: float = exp(-t * (42.0 if sandy else 62.0))
		var env: float = attack * decay
		var tap: float = sin(TAU * tap_hz * t * exp(-t * 18.0)) * (0.18 if sandy else 0.24)
		var raw_noise: float = rng.randf_range(-1.0, 1.0)
		lp = lp * 0.55 + raw_noise * 0.45
		var hp_grit: float = lp - prev_lp * 0.65
		prev_lp = lp
		var grit: float = (lp * 0.5 + hp_grit * 0.5) if sandy else hp_grit
		var sample: float = clampf((tap + grit * grit_amp) * env * 0.58, -1.0, 1.0)
		data.encode_s16(i * 2, int(sample * 32767.0))
	return _wrap_wav(data)

static func _synth_splash(duration: float, seed_val: int) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var lp: float = 0.0
	var prev_lp: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = minf(t / 0.008, 1.0) * exp(-t * 24.0)
		var raw: float = rng.randf_range(-1.0, 1.0)
		lp = lp * 0.45 + raw * 0.55
		var airy: float = lp - prev_lp * 0.70
		prev_lp = lp
		var sample: float = clampf(airy * 0.36 * env, -1.0, 1.0)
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
