extends Node

## Pengelola BGM & SFX cozy fantasy dengan tombol mute (Tiket T-022).

signal mute_changed(is_muted: bool)

var is_muted: bool = false
var _bgm_player: AudioStreamPlayer = null
var _sfx_player: AudioStreamPlayer = null


func _ready() -> void:
	_bgm_player = AudioStreamPlayer.new()
	_sfx_player = AudioStreamPlayer.new()
	add_child(_bgm_player)
	add_child(_sfx_player)


func play_bgm(stream: AudioStream) -> void:
	if stream == null:
		return
	if _bgm_player.stream == stream and _bgm_player.playing:
		return
	_bgm_player.stream = stream
	if not is_muted:
		_bgm_player.play()


func play_sfx(stream: AudioStream) -> void:
	if stream == null or is_muted:
		return
	_sfx_player.stream = stream
	_sfx_player.play()


func toggle_mute() -> bool:
	is_muted = not is_muted
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, is_muted)
	mute_changed.emit(is_muted)
	return is_muted
