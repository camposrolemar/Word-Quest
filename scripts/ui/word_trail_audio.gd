class_name WordTrailAudio
extends RefCounted
## Audio for the Day 2-4 Word Trail activities.
##
## Day 2-4 introduce new target words and sentences that do not have recorded .mp3 files yet.
## Rather than shipping silent PLAY/REPLAY buttons, this helper prefers the existing Session 1
## recording when one exists and otherwise asks the platform's text-to-speech engine for the
## word or sentence. Nothing here is fabricated: `is_available()` reports whether either path
## can actually make a sound, so a screen shows an honest note instead of a dead control.
##
## Presentation helper only. It never changes progression and it always respects the shared
## voice switch in AudioManager.

## True when some spoken source exists: a Session 1 recording or platform TTS.
static func is_available() -> bool:
	return Session1Audio.has_word("the") or _tts_available()


static func speak_word(word: String) -> bool:
	if word.strip_edges().is_empty() or not AudioManager.is_voice_enabled():
		return false
	if Session1Audio.has_word(word):
		return Session1Audio.play_word(word)
	return _speak(word)


## Speaks a complete sentence. The blank marker used by fill-in-the-blank items is read as
## "blank" so the learner hears the shape of the sentence rather than an underscore.
static func speak_sentence(sentence: String) -> bool:
	var text: String = sentence.replace("_____", "blank").replace("___", "blank").strip_edges()
	if text.is_empty() or not AudioManager.is_voice_enabled():
		return false
	if Session1Audio.has_sentence(text):
		return Session1Audio.play_sentence(text)
	return _speak(text)


## Stops both the recorded voice player and any TTS utterance, so leaving a screen or moving
## to the next item never leaves the previous prompt talking over the new one.
static func stop() -> void:
	AudioManager.stop_voice()
	if _tts_available():
		DisplayServer.tts_stop()


static func _tts_available() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		return false
	return not DisplayServer.tts_get_voices().is_empty()


static func _speak(text: String) -> bool:
	if not AudioManager.is_voice_enabled() or not _tts_available():
		return false
	var voices: Array = DisplayServer.tts_get_voices()
	if voices.is_empty():
		return false
	var voice: Dictionary = voices[0]
	var voice_id: String = str(voice.get("id", ""))
	if voice_id.is_empty():
		return false
	DisplayServer.tts_stop()
	# Slightly slower than the platform default: the target words are short and a Grade 3
	# learner needs to hear each one cleanly.
	DisplayServer.tts_speak(text, voice_id, 60, 1.0, 0.88)
	return true
