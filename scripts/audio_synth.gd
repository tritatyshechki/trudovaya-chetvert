class_name AudioSynth
extends Node

const SAMPLE_RATE: int = 22050

var scrape_dry: Array[AudioStreamWAV] = []
var scrape_echo: Array[AudioStreamWAV] = []
var sfx_accept: AudioStreamWAV = null
var sfx_reject: AudioStreamWAV = null
var sfx_buy: AudioStreamWAV = null
var sfx_bell: AudioStreamWAV = null
var sfx_crane: AudioStreamWAV = null
var music_radio: AudioStreamWAV = null

var _sfx_player: AudioStreamPlayer = null
var _radio_player: AudioStreamPlayer = null
var _unlocked: bool = false
var sfx_volume: float = 0.8
var music_volume: float = 0.45

func _ready() -> void:
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.playback_type = AudioServer.PLAYBACK_TYPE_SAMPLE
	add_child(_sfx_player)

	_radio_player = AudioStreamPlayer.new()
	# Continuous lo-fi stream must use STREAM playback for Web compatibility
	_radio_player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	add_child(_radio_player)

	_generate_all_streams()
	apply_volumes(sfx_volume, music_volume)

func unlock_audio() -> void:
	_unlocked = true
	if sfx_bell != null and _sfx_player != null:
		_sfx_player.stream = sfx_bell
		_sfx_player.volume_db = linear_to_db(maxf(0.001, sfx_volume * 0.45))
		_sfx_player.play()

func apply_volumes(p_sfx: float, p_music: float) -> void:
	sfx_volume = clampf(p_sfx, 0.0, 1.0)
	music_volume = clampf(p_music, 0.0, 1.0)
	if _sfx_player != null:
		_sfx_player.volume_db = linear_to_db(maxf(0.001, sfx_volume))
	if _radio_player != null:
		_radio_player.volume_db = linear_to_db(maxf(0.001, music_volume * 0.35))

func get_scrape_streams(with_echo: bool) -> Array[AudioStreamWAV]:
	return scrape_echo if with_echo else scrape_dry

func play_accept() -> void:
	_play_one(sfx_accept, 1.0)

func play_reject() -> void:
	_play_one(sfx_reject, 1.0)

func play_buy() -> void:
	_play_one(sfx_buy, 1.0)

func play_crane() -> void:
	_play_one(sfx_crane, randf_range(0.95, 1.06))

func set_radio_playing(enabled: bool) -> void:
	if _radio_player == null or music_radio == null:
		return
	if enabled and _unlocked and music_volume > 0.01:
		if not _radio_player.playing:
			_radio_player.stream = music_radio
			_radio_player.play()
	else:
		_radio_player.stop()

func _play_one(stream: AudioStreamWAV, pitch: float) -> void:
	if not _unlocked or _sfx_player == null or stream == null or sfx_volume <= 0.01:
		return
	_sfx_player.stream = stream
	_sfx_player.pitch_scale = pitch
	_sfx_player.play()

func _generate_all_streams() -> void:
	scrape_dry.clear()
	scrape_echo.clear()
	for i: int in range(3):
		var dry_pcm: PackedFloat32Array = _synth_scrape(0.14, 110 + i * 37)
		var dry_wav: AudioStreamWAV = _pack_wav(dry_pcm, false)
		var echo_wav: AudioStreamWAV = _pack_wav(_bake_short_echo(dry_pcm, 0.085, 0.30), false)
		AudioServer.register_stream_as_sample(dry_wav)
		AudioServer.register_stream_as_sample(echo_wav)
		scrape_dry.append(dry_wav)
		scrape_echo.append(echo_wav)

	sfx_accept = _pack_wav(_synth_chime(523.25, 659.25, 0.24), false)
	sfx_reject = _pack_wav(_synth_buzz(165.0, 0.28), false)
	sfx_buy = _pack_wav(_synth_chime(440.0, 880.0, 0.20), false)
	sfx_bell = _pack_wav(_bake_short_echo(_synth_school_bell(0.55), 0.12, 0.34), false)
	sfx_crane = _pack_wav(_synth_crane_clank(0.28), false)

	for s: AudioStreamWAV in [sfx_accept, sfx_reject, sfx_buy, sfx_bell, sfx_crane]:
		if s != null:
			AudioServer.register_stream_as_sample(s)

	music_radio = _pack_wav(_synth_lofi_loop(4.0), true)

func _synth_scrape(duration: float, seed_val: int) -> PackedFloat32Array:
	var n: int = int(duration * float(SAMPLE_RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val
	var prev: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / float(n)
		var env: float = sin(t * PI) * (1.0 - t * 0.35)
		var white: float = rng.randf_range(-1.0, 1.0)
		var hp: float = (white - prev) * 0.7
		prev = white * 0.55 + prev * 0.45
		out[i] = clampf(hp * env * 0.48, -1.0, 1.0)
	return out

func _synth_chime(freq_a: float, freq_b: float, duration: float) -> PackedFloat32Array:
	var n: int = int(duration * float(SAMPLE_RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	var half: int = int(float(n) * 0.42)
	for i: int in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var f: float = freq_a if i < half else freq_b
		var local_t: float = float(i if i < half else i - half) / float(SAMPLE_RATE)
		var env: float = exp(-local_t * 14.0)
		out[i] = clampf((sin(TAU * f * t) + 0.35 * sin(TAU * f * 2.0 * t)) * env * 0.35, -1.0, 1.0)
	return out

func _synth_buzz(freq: float, duration: float) -> PackedFloat32Array:
	var n: int = int(duration * float(SAMPLE_RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	for i: int in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = maxf(0.0, 1.0 - float(i) / float(n))
		var sq: float = 1.0 if sin(TAU * freq * t) >= 0.0 else -1.0
		out[i] = clampf((sq * 0.4 + sin(TAU * freq * 0.5 * t) * 0.5) * env * 0.28, -1.0, 1.0)
	return out

func _synth_school_bell(duration: float) -> PackedFloat32Array:
	var n: int = int(duration * float(SAMPLE_RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	for i: int in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var pulse: float = 0.65 + 0.35 * sin(TAU * 18.0 * t)
		var env: float = exp(-t * 3.8)
		var tone: float = sin(TAU * 1046.0 * t) * 0.5 + sin(TAU * 1568.0 * t) * 0.3 + sin(TAU * 2093.0 * t) * 0.2
		out[i] = clampf(tone * pulse * env * 0.32, -1.0, 1.0)
	return out

func _synth_crane_clank(duration: float) -> PackedFloat32Array:
	var n: int = int(duration * float(SAMPLE_RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 777
	for i: int in range(n):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 11.0)
		var metal: float = sin(TAU * 210.0 * t) * 0.5 + sin(TAU * 432.0 * t) * 0.3 + rng.randf_range(-0.2, 0.2)
		out[i] = clampf(metal * env * 0.35, -1.0, 1.0)
	return out

func _synth_lofi_loop(duration: float) -> PackedFloat32Array:
	var n: int = int(duration * float(SAMPLE_RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	# Gentle warm 4-chord lo-fi electric piano progression
	var chords: Array = [
		[220.0, 261.63, 329.63],
		[196.0, 246.94, 293.66],
		[174.61, 220.0, 261.63],
		[164.81, 196.0, 246.94],
	]
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 42
	var beat_len: int = int(float(n) / 4.0)
	for i: int in range(n):
		var ci: int = mini(3, int(float(i) / float(beat_len)))
		var local_i: int = i - ci * beat_len
		var local_t: float = float(local_i) / float(beat_len)
		var env: float = smoothstep(0.0, 0.08, local_t) * (1.0 - local_t * 0.45)
		var t: float = float(i) / float(SAMPLE_RATE)
		var ch: Array = chords[ci] as Array
		var s: float = 0.0
		for fv: Variant in ch:
			var f: float = float(fv)
			s += sin(TAU * f * t) * 0.22 + sin(TAU * f * 0.5 * t) * 0.08
		var crackle: float = rng.randf_range(-0.012, 0.012)
		out[i] = clampf(s * env * 0.45 + crackle, -1.0, 1.0)
	return out

func _bake_short_echo(src: PackedFloat32Array, delay_sec: float, feedback: float) -> PackedFloat32Array:
	var delay_samples: int = int(delay_sec * float(SAMPLE_RATE))
	var out: PackedFloat32Array = src.duplicate()
	var n: int = out.size()
	for i: int in range(delay_samples, n):
		out[i] = clampf(out[i] + out[i - delay_samples] * feedback, -1.0, 1.0)
	return out

func _pack_wav(pcm: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var n: int = pcm.size()
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(n * 2)
	for i: int in range(n):
		var s: int = clampi(int(pcm[i] * 32767.0), -32768, 32767)
		bytes.encode_s16(i * 2, s)
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = n
	else:
		wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	return wav
