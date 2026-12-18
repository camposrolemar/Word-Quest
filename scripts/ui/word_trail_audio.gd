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

## Known female / male voice-name tokens for find_female_voice_id (Godot 4.7
## voice dicts carry no gender key, so selection is by name token + language).
## One TTS gain standard for every utterance. The platform volume argument is
## 0-100 and is the only control available (TTS renders outside Godot's audio
## graph). 80 is calibrated on Windows Zira to ~-22.5 dBFS active RMS, matching
## the recorded narration bank; it must be re-checked by listening on Android.
const TTS_VOLUME: int = 80
const TTS_PITCH: float = 1.0
const TTS_RATE: float = 0.88

const _FEMALE_NAMES: Array[String] = [
	"zira", "aria", "jenny", "sara", "samantha", "catherine", "hazel", "susan",
	"karen", "fiona", "moira", "joanna", "hattie", "allison", "ava", "tessa",
	"serena", "michelle", "amber", "elizabeth", "nancy", "ana", "ivy", "luna",
	"stella", "libby", "sonia", "neerja", "priya",
]
const _MALE_NAMES: Array[String] = [
	"david", "mark", "guy", "christopher", "eric", "jacob", "jason", "ryan",
	"tony", "wayne", "william", "davis", "brandon", "george", "daniel", "thomas",
	"arthur", "oliver", "brian",
]

## True when some spoken source exists: a Session 1 recording or platform TTS.
static func is_available() -> bool:
	return Session1Audio.has_word("the") or _tts_available()


## `tts_volume` (0-100) and `extra_gain_db` let one activity ask for a louder
## rendition of a word without changing any other caller's level: the defaults
## are exactly the previous behaviour.
static func speak_word(word: String, tts_volume: int = TTS_VOLUME, extra_gain_db: float = 0.0) -> bool:
	if word.strip_edges().is_empty() or not AudioManager.is_voice_enabled():
		return false
	# Stop BEFORE speaking on both backends: sequential mixed-backend passes
	# (recorded target words interleaved with TTS content words) otherwise
	# overlap the previous token's tail, and rapid Android TTS stop/speak
	# churn is contained behind one guarded entry point.
	stop()
	if Session1Audio.has_word(word):
		return Session1Audio.play_word(word, extra_gain_db)
	return _speak(word, tts_volume)


## Speaks a complete sentence. The blank marker used by fill-in-the-blank items is read as
## "blank" so the learner hears the shape of the sentence rather than an underscore.
static func speak_sentence(sentence: String) -> bool:
	var text: String = sentence.replace("_____", "blank").replace("___", "blank").strip_edges()
	if text.is_empty() or not AudioManager.is_voice_enabled():
		return false
	stop()
	if Session1Audio.has_sentence(text):
		return Session1Audio.play_sentence(text)
	return _speak(text)


## True when platform TTS can actually speak right now (same criteria _speak
## uses). Public so screens never touch DisplayServer.tts_* directly.
static func tts_available() -> bool:
	return _tts_available()


## Guarded TTS playback probe: the raw DisplayServer call is only ever made
## when TTS is available, so headless/no-engine platforms answer false safely.
static func is_tts_speaking() -> bool:
	return _tts_available() and DisplayServer.tts_is_speaking()


## Per-token honesty predicate: this exact word can sound right now (recording
## exists, or TTS is available) and the shared voice switch is on.
static func can_speak_word(word: String) -> bool:
	if word.strip_edges().is_empty() or not AudioManager.is_voice_enabled():
		return false
	return Session1Audio.has_word(word) or _tts_available()


## Cached TTS resolution: voice lists are re-scanned per utterance otherwise
## (platform IPC on every speaker tap). -1 = unknown, 0 = none, 1 = present.
static var _tts_voices_present_cached: int = -1
static var _cached_female_voice_id: String = ""
static var _cached_generic_voice_id: String = ""


## Stops both the recorded voice player and any TTS utterance, so leaving a screen or moving
## to the next item never leaves the previous prompt talking over the new one.
static func stop() -> void:
	AudioManager.stop_voice()
	if _tts_available():
		DisplayServer.tts_stop()


## Speaks one word with an explicitly FEMALE voice (opt-in; default speak_word
## behaviour for other screens is unchanged). Returns false -- never a male or
## arbitrary voice -- when no female voice can be identified, so callers can
## fall back to a silent timer instead of mixing voices mid-sentence.
static func speak_female_word(text: String) -> bool:
	return _speak_female_text(text)


## Sentence-level female TTS (one continuous utterance). Same selection and
## honest-false semantics as speak_female_word; no recorded-clip shortcut, so
## callers decide precedence explicitly (SIMULATE prefers its sentence bank).
static func speak_female_sentence(sentence: String) -> bool:
	return _speak_female_text(sentence)


static func _speak_female_text(text: String) -> bool:
	if text.strip_edges().is_empty() or not AudioManager.is_voice_enabled():
		return false
	if not _tts_available():
		return false
	stop()
	var voice_id: String = _cached_female_voice_id
	if voice_id.is_empty():
		voice_id = find_female_voice_id(DisplayServer.tts_get_voices())
		_cached_female_voice_id = voice_id
	if voice_id.is_empty():
		return false
	DisplayServer.tts_speak(text, voice_id, TTS_VOLUME, TTS_PITCH, TTS_RATE)
	return true


## True when a full sentence can sound in a female TTS voice right now.
## Deliberately does NOT consult the shared Joanna recordings: this predicate
## describes speak_female_sentence's actual source.
static func can_speak_female_sentence(sentence: String) -> bool:
	if sentence.strip_edges().is_empty() or not AudioManager.is_voice_enabled():
		return false
	if not _tts_available():
		return false
	return not find_female_voice_id(DisplayServer.tts_get_voices()).is_empty()


## True when this word can sound in a female voice right now: a Session 1
## recording exists, or a female-identifiable TTS voice is available.
static func can_speak_female_word(word: String) -> bool:
	if word.strip_edges().is_empty() or not AudioManager.is_voice_enabled():
		return false
	if Session1Audio.has_word(word):
		return true
	if not _tts_available():
		return false
	return not find_female_voice_id(DisplayServer.tts_get_voices()).is_empty()


## Pure female-voice picker over a tts_get_voices() list (Godot 4.7 exposes no
## gender metadata -- only id/name/language -- so this is a name-token scorer).
## Returns "" when no English voice is female or unknown-gender. Headless-safe:
## never calls DisplayServer itself, so tests can pass synthetic voice dicts.
static func find_female_voice_id(voices: Array) -> String:
	var best_id: String = ""
	var best_female: int = -1
	var best_lang: int = -1
	for raw: Variant in voices:
		if not (raw is Dictionary):
			continue
		var voice: Dictionary = raw as Dictionary
		var voice_id: String = str(voice.get("id", "")).strip_edges()
		if voice_id.is_empty():
			continue
		var lang_tier: int = _voice_lang_tier(voice)
		if lang_tier < 1:
			continue
		var female_tier: int = _voice_female_tier(voice)
		if female_tier < 2:
			continue
		if female_tier > best_female or (female_tier == best_female and lang_tier > best_lang):
			best_id = voice_id
			best_female = female_tier
			best_lang = lang_tier
	return best_id


static func _voice_tokens(voice: Dictionary) -> Array[String]:
	var tokens: Array[String] = []
	var haystack: String = (
		str(voice.get("name", "")) + " " + str(voice.get("id", ""))).to_lower()
	var current: String = ""
	for ch: String in haystack:
		var code: int = ch.unicode_at(0)
		if (code >= 97 and code <= 122) or (code >= 48 and code <= 57):
			current += ch
		else:
			if not current.is_empty():
				tokens.append(_normalise_name_token(current))
				current = ""
	if not current.is_empty():
		tokens.append(_normalise_name_token(current))
	return tokens


static func _normalise_name_token(token: String) -> String:
	# OneCore ids glue the gender suffix onto the name ("ziram", "davidm").
	if token.length() > 2 and (token.ends_with("m") or token.ends_with("f")):
		var stem: String = token.substr(0, token.length() - 1)
		if _FEMALE_NAMES.has(stem) or _MALE_NAMES.has(stem):
			return stem
	return token


static func _voice_female_tier(voice: Dictionary) -> int:
	var gender: String = str(voice.get("gender", "")).strip_edges().to_lower()
	if gender in ["female", "woman", "f"]:
		return 4
	if gender in ["male", "man", "m"]:
		return 0
	var tokens: Array[String] = _voice_tokens(voice)
	if tokens.has("female") or tokens.has("woman"):
		return 4
	if tokens.has("male") or tokens.has("man"):
		return 0
	for token: String in tokens:
		if _FEMALE_NAMES.has(token):
			return 3
	for token: String in tokens:
		if _MALE_NAMES.has(token):
			return 1
	return 2


static func _voice_lang_tier(voice: Dictionary) -> int:
	var lang: String = str(voice.get("language", "")).strip_edges().to_lower().replace("-", "_")
	var id_l: String = str(voice.get("id", "")).to_lower()
	if lang == "en_us" or id_l.contains("enus"):
		return 3
	if lang == "en" or lang.begins_with("en_"):
		return 2
	if _voice_tokens(voice).has("en") or id_l.contains("english"):
		return 1
	return 0


static func _tts_available() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		return false
	# OS TTS bypasses the Master bus, so mute must be enforced here as well.
	if AudioManager.is_muted():
		return false
	if _tts_voices_present_cached < 0:
		_tts_voices_present_cached = 1 if not DisplayServer.tts_get_voices().is_empty() else 0
	return _tts_voices_present_cached == 1


## The voice a generic utterance should use. The first installed voice is not
## assumed to be appropriate (on Windows it is David, a male voice); a
## female-identifiable English voice is preferred so TTS matches the recorded
## narration bank. Falls back to the first real voice id.
static func preferred_voice_id(voices: Array) -> String:
	var female: String = find_female_voice_id(voices)
	if not female.is_empty():
		return female
	for raw: Variant in voices:
		if raw is Dictionary:
			var voice_id: String = str((raw as Dictionary).get("id", "")).strip_edges()
			if not voice_id.is_empty():
				return voice_id
	return ""


static func _speak(text: String, tts_volume: int = TTS_VOLUME) -> bool:
	if not AudioManager.is_voice_enabled() or not _tts_available():
		return false
	var voice_id: String = _cached_generic_voice_id
	if voice_id.is_empty():
		var voices: Array = DisplayServer.tts_get_voices()
		if voices.is_empty():
			return false
		voice_id = preferred_voice_id(voices)
		if voice_id.is_empty():
			return false
		_cached_generic_voice_id = voice_id
	DisplayServer.tts_stop()
	# Slightly slower than the platform default: the target words are short and a Grade 3
	# learner needs to hear each one cleanly.
	DisplayServer.tts_speak(text, voice_id, clampi(tts_volume, 0, 100), TTS_PITCH, TTS_RATE)
	return true
