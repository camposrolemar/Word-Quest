extends Node
## Central audio playback for WORD QUEST.
## Guarantees the Music, SFX and Voice buses exist, owns one looping-capable music
## player, one dedicated narration player and a small pool of sound-effect voices.
## Knows nothing about game state or navigation.
##
## The Voice player is separate from the SFX pool on purpose (Session 1 review rule):
## short feedback sounds must never interrupt spoken narration, and a second narration
## request must cleanly replace the first instead of stacking a second copy.

const MASTER_BUS: StringName = &"Master"
const MUSIC_BUS: StringName = &"Music"
const SFX_BUS: StringName = &"SFX"
const VOICE_BUS: StringName = &"Voice"
const SFX_VOICE_COUNT: int = 6
## Narration sits at unity gain so a spoken word is never quieter than its feedback
## sounds; SFX starts a few dB below so correct/incorrect ticks cannot shout over it.
const DEFAULT_SFX_DB: float = -4.0
const DEFAULT_VOICE_DB: float = 0.0

var _music_player: AudioStreamPlayer
var _voice_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _next_voice: int = 0
var _sfx_volume_db: float = DEFAULT_SFX_DB
var _voice_volume_db: float = DEFAULT_VOICE_DB
## Session-level toggles. Persisting these would mean a new field in the player save, so
## they deliberately live here with the rest of the presentation state.
var _sfx_enabled: bool = true
var _voice_enabled: bool = true


func _ready() -> void:
	_ensure_buses()
	_create_players()


## Android backgrounds the app without running every screen's `_exit_tree`, so
## narration cleanup lives here, once, for every screen. Recorded voice and OS
## TTS are both stopped.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		stop_voice()


func _ensure_buses() -> void:
	for bus_name: StringName in [MUSIC_BUS, SFX_BUS, VOICE_BUS]:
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

	_voice_player = AudioStreamPlayer.new()
	_voice_player.name = "VoicePlayer"
	_voice_player.bus = VOICE_BUS
	_voice_player.volume_db = DEFAULT_VOICE_DB
	add_child(_voice_player)

	for index: int in SFX_VOICE_COUNT:
		var voice: AudioStreamPlayer = AudioStreamPlayer.new()
		voice.name = "SfxVoice%d" % index
		voice.bus = SFX_BUS
		voice.volume_db = DEFAULT_SFX_DB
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


## Plays narration. Replacing the stream mid-play is a clean restart: a repeated press
## on the same word restarts it rather than leaving two copies audible.
##
## Platform TTS is stopped through the same path: it renders outside Godot's mixer,
## so without this a recorded line could start while the OS was still speaking.
func play_voice(stream: AudioStream, volume_db: float = DEFAULT_VOICE_DB) -> bool:
	if stream == null:
		push_warning("[AudioManager] play_voice called with a null stream.")
		return false
	if not _voice_enabled or is_muted():
		# Mute must mean "nothing is heard", for OS TTS and recorded voice alike.
		return false
	stop_voice()
	_voice_player.stream = stream
	_voice_player.volume_db = volume_db
	_voice_player.play()
	return true


func is_voice_playing() -> bool:
	return _voice_player != null and _voice_player.playing


## Stops every narration backend. Recorded narration lives on the Voice player;
## platform TTS lives outside AudioServer and must be stopped explicitly.
func stop_voice() -> void:
	if _voice_player != null:
		_voice_player.stop()
	_stop_platform_tts()


func _stop_platform_tts() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		DisplayServer.tts_stop()


func set_voice_enabled(enabled: bool) -> void:
	_voice_enabled = enabled
	# "Disabling sound must actually stop playback", not merely suppress the next request.
	if not enabled:
		stop_voice()


func is_voice_enabled() -> bool:
	return _voice_enabled


func play_sfx(stream: AudioStream, volume_db: float = DEFAULT_SFX_DB) -> bool:
	if stream == null:
		push_warning("[AudioManager] play_sfx called with a null stream.")
		return false
	if not _sfx_enabled:
		return false
	# The same effect requested again restarts its own voice instead of claiming a second
	# one, so a button spammed six times still sounds like one click.
	for existing: AudioStreamPlayer in _sfx_players:
		if existing.stream == stream and existing.playing:
			existing.stop()
			existing.volume_db = volume_db
			existing.play()
			return true
	var voice: AudioStreamPlayer = _claim_voice()
	if voice == null:
		return false
	voice.stream = stream
	voice.volume_db = volume_db
	voice.play()
	return true


func set_sfx_enabled(enabled: bool) -> void:
	_sfx_enabled = enabled
	if not enabled:
		stop_all_sfx()


func is_sfx_enabled() -> bool:
	return _sfx_enabled


func stop_all_sfx() -> void:
	for voice: AudioStreamPlayer in _sfx_players:
		voice.stop()


func set_voice_volume_db(volume_db: float) -> void:
	_voice_volume_db = volume_db
	if _voice_player != null:
		_voice_player.volume_db = volume_db


func get_voice_volume_db() -> float:
	return _voice_volume_db


func stop_everything() -> void:
	stop_music()
	stop_all_sfx()
	stop_voice()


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


func get_music_volume_db() -> float:
	if _music_player != null:
		return _music_player.volume_db
	return 0.0
func set_music_volume_db(volume_db: float) -> void:
	_music_player.volume_db = volume_db


func set_sfx_volume_db(volume_db: float) -> void:
	_sfx_volume_db = volume_db
	for voice: AudioStreamPlayer in _sfx_players:
		voice.volume_db = volume_db


func get_sfx_volume_db() -> float:
	return _sfx_volume_db


func is_muted() -> bool:
	return AudioServer.is_bus_mute(AudioServer.get_bus_index(MASTER_BUS))


func set_muted(muted: bool) -> void:
	var master_index: int = AudioServer.get_bus_index(MASTER_BUS)
	if master_index >= 0:
		AudioServer.set_bus_mute(master_index, muted)
	# Master mute cannot silence OS TTS, so muting also stops the utterance and
	# WordTrailAudio refuses to start another while muted.
	if muted:
		_stop_platform_tts()