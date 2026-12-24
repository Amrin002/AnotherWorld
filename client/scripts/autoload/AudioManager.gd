extends Node

## Pengelola BGM & SFX cozy fantasy dengan tombol mute & efek suara retro prosedural (Tiket T-022 + Q-009).
## Tidak membutuhkan file .wav eksternal agar selalu siap bunyi di PC, Web, Android, & iOS.

signal mute_changed(is_muted: bool)

const SAMPLE_RATE: int = 22050
const SFX_POOL_SIZE: int = 3

var is_muted: bool = false
var _bgm_player: AudioStreamPlayer = null
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0
var _named_sfx: Dictionary = {}


func _ready() -> void:
	_bgm_player = AudioStreamPlayer.new()
	add_child(_bgm_player)

	for i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "SfxPlayer_%d" % i
		p.volume_db = -8.0
		add_child(p)
		_sfx_pool.append(p)

	_bake_procedural_sfx()


func play_bgm(stream: AudioStream) -> void:
	if stream == null:
		return
	if _bgm_player.stream == stream and _bgm_player.playing:
		return
	_bgm_player.stream = stream
	if not is_muted:
		_bgm_player.play()


func play_sfx(stream: AudioStream) -> void:
	if stream == null or is_muted or _sfx_pool.is_empty():
		return
	var player := _sfx_pool[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_pool.size()
	player.stream = stream
	player.play()


func play_named_sfx(sfx_name: String) -> void:
	if is_muted:
		return
	if _named_sfx.has(sfx_name):
		play_sfx(_named_sfx[sfx_name])


func toggle_mute() -> bool:
	is_muted = not is_muted
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, is_muted)
	mute_changed.emit(is_muted)
	return is_muted


func create_mute_button() -> Button:
	var btn := Button.new()
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 7)
	btn.text = "SFX: OFF" if is_muted else "SFX: ON"
	btn.pressed.connect(func():
		toggle_mute()
		if not is_muted:
			play_named_sfx("ui_click")
	)
	mute_changed.connect(func(muted: bool):
		if is_instance_valid(btn):
			btn.text = "SFX: OFF" if muted else "SFX: ON"
	)
	return btn


func _bake_procedural_sfx() -> void:
	_named_sfx["ui_click"] = _make_sweep_wav(640.0, 880.0, 0.055, 0.28, "sine")
	_named_sfx["interact"] = _make_notes_wav([523.25, 783.99], 0.065, 0.30, "triangle")
	_named_sfx["water"] = _make_sweep_wav(310.0, 590.0, 0.13, 0.30, "sine")
	_named_sfx["harvest"] = _make_notes_wav([523.25, 659.25, 783.99, 1046.5], 0.055, 0.30, "triangle")
	_named_sfx["portal"] = _make_sweep_wav(320.0, 680.0, 0.20, 0.26, "sine")
	_named_sfx["slash"] = _make_sweep_wav(860.0, 240.0, 0.075, 0.24, "triangle")
	_named_sfx["claw"] = _make_sweep_wav(1120.0, 320.0, 0.095, 0.28, "square")
	_named_sfx["slime_bounce"] = _make_sweep_wav(190.0, 460.0, 0.12, 0.26, "sine")
	_named_sfx["heavy_slam"] = _make_sweep_wav(150.0, 42.0, 0.18, 0.40, "square")
	_named_sfx["magic_cast"] = _make_notes_wav([587.33, 880.0, 1174.66], 0.045, 0.24, "sine")
	_named_sfx["whirlwind"] = _make_sweep_wav(940.0, 190.0, 0.16, 0.30, "triangle")
	_named_sfx["fireball"] = _make_sweep_wav(420.0, 140.0, 0.17, 0.34, "square")
	_named_sfx["magic_locked"] = _make_notes_wav([220.0, 185.0], 0.06, 0.24, "square")
	_named_sfx["hurt"] = _make_sweep_wav(180.0, 56.0, 0.14, 0.36, "square")
	_named_sfx["hit"] = _make_sweep_wav(220.0, 72.0, 0.11, 0.36, "square")
	_named_sfx["crit"] = _make_notes_wav([440.0, 180.0, 587.33], 0.055, 0.36, "square")
	_named_sfx["heal"] = _make_notes_wav([440.0, 554.37, 659.25, 880.0], 0.055, 0.26, "sine")
	_named_sfx["fountain_splash"] = _make_notes_wav([523.25, 659.25, 783.99, 1046.5, 1318.5], 0.048, 0.24, "sine")
	_named_sfx["cozy_rest"] = _make_notes_wav([392.0, 493.88, 587.33, 783.99], 0.068, 0.22, "triangle")
	_named_sfx["victory"] = _make_notes_wav([523.25, 659.25, 783.99, 1046.5, 1046.5], 0.085, 0.30, "triangle")


func _make_sweep_wav(freq_start: float, freq_end: float, duration: float, amp: float, wave: String) -> AudioStreamWAV:
	var total := maxi(1, int(SAMPLE_RATE * duration))
	var pcm := PackedByteArray()
	pcm.resize(total * 2)
	var phase := 0.0
	for i in range(total):
		var t := float(i) / float(total)
		var freq := lerpf(freq_start, freq_end, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := (1.0 - t) * minf(1.0, t * 18.0)
		var sample := _sample_wave(phase, wave) * amp * env
		var val := clampi(int(sample * 32767.0), -32768, 32767)
		pcm.encode_s16(i * 2, val)
	return _build_wav(pcm)


func _make_notes_wav(freqs: Array, note_duration: float, amp: float, wave: String) -> AudioStreamWAV:
	var per_note := maxi(1, int(SAMPLE_RATE * note_duration))
	var total := per_note * freqs.size()
	var pcm := PackedByteArray()
	pcm.resize(total * 2)
	var idx := 0
	for f_val in freqs:
		var freq := float(f_val)
		var phase := 0.0
		for j in range(per_note):
			var t := float(j) / float(per_note)
			phase += TAU * freq / float(SAMPLE_RATE)
			var env := (1.0 - t * 0.85) * minf(1.0, t * 20.0)
			var sample := _sample_wave(phase, wave) * amp * env
			var val := clampi(int(sample * 32767.0), -32768, 32767)
			pcm.encode_s16(idx * 2, val)
			idx += 1
	return _build_wav(pcm)


func _sample_wave(phase: float, wave: String) -> float:
	if wave == "square":
		return 0.65 if sin(phase) >= 0.0 else -0.65
	if wave == "triangle":
		return (2.0 / PI) * asin(sin(phase))
	return sin(phase)


func _build_wav(pcm: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = pcm
	return wav
