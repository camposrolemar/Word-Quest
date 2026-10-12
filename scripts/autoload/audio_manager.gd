extends Node
## Central audio playback for WORD QUEST.
## Guarantees the Music and SFX buses exist, owns one looping-capable music
## player and a small pool of sound-effect voices. Knows nothing about game
## state or navigation.

const MASTER_BUS: StringName = &"Master"
const MUSIC_BUS: StringName = &"Music"
const SFX_BUS: StringName = &"SFX"
const SFX_VOICE_COUNT: int = 6

var _music_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _next_voice: int = 0


func _ready() -> void:
	_ensure_buses()
	_create_players()


func _ensure_buses() -> void:
	for bus_name: StringName in [MUSIC_BUS, SFX_BUS]:
		if AudioServer.get_bus_index(bus_name) != -1:
			continue
		AudioServer.add_bus()
		var new_index: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(new_index, bus_name)
		AudioServer.set_bus_send(new_index, MASTER_BUS)


func _create_players() -> void:
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "MusicPlayer"
	_music_player.bus = MUSIC_BUS
	add_child(_music_player)

	for index: int in SFX_VOICE_COUNT:
		var voice: AudioStreamPlayer = AudioStreamPlayer.new()
		voice.name = "SfxVoice%d" % index
		voice.bus = SFX_BUS
		add_child(voice)
		_sfx_players.append(voice)


func play_music(stream: AudioStream, volume_db: float = 0.0) -> bool:
	if stream == null:
		push_error("[AudioManager] play_music called with a null stream.")
		return false
	_music_player.stream = stream
	_music_player.volume_db = volume_db
	_music_player.play()
	return true


func stop_music() -> void:
	_music_player.stop()


func is_music_playing() -> bool:
	return _music_player.playing


func play_sfx(stream: AudioStream, volume_db: float = 0.0) -> bool:
	if stream == null:
		push_error("[AudioManager] play_sfx called with a null stream.")
		return false
	var voice: AudioStreamPlayer = _claim_voice()
	voice.stream = stream
	voice.volume_db = volume_db
	voice.play()
	return true


func stop_all_sfx() -> void:
	for voice: AudioStreamPlayer in _sfx_players:
		voice.stop()


func stop_everything() -> void:
	stop_music()
	stop_all_sfx()


func _claim_voice() -> AudioStreamPlayer:
	for voice: AudioStreamPlayer in _sfx_players:
		if not voice.playing:
			return voice
	var fallback: AudioStreamPlayer = _sfx_voices_circular()
	_next_voice = (_next_voice + 1) % _sfx_players.size()
	return fallback


func _sfx_voices_circular() -> AudioStreamPlayer:
	if _sfx_players.is_empty():
		push_error("[AudioManager] No SFX voices available.")
		return null
	return _sfx_players[_next_voice]


func set_music_volume_db(volume_db: float) -> void:
	_music_player.volume_db = volume_db


func set_sfx_volume_db(volume_db: float) -> void:
	for voice: AudioStreamPlayer in _sfx_players:
		voice.volume_db = volume_db


func is_muted() -> bool:
	return AudioServer.is_bus_mute(AudioServer.get_bus_index(MASTER_BUS))


func set_muted(muted: bool) -> void:
	var master_index: int = AudioServer.get_bus_index(MASTER_BUS)
	if master_index >= 0:
		AudioServer.set_bus_mute(master_index, muted)