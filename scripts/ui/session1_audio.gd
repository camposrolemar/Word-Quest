class_name Session1Audio
extends RefCounted
## Session 1 audio registry: the one place that knows which recordings and sound effects
## exist and how to reach them.
##
## Presentation helper only. It loads resources and forwards them to the AudioManager
## autoload; it knows nothing about progression, and nothing here can fail the game:
## a missing file is a WARNING plus a `false` return, never a crash, because the caller
## then simply does not show the control that would have needed it (AGENTS.md section 8).
##
## Assets and their licences live in `assets/audio/session1/LICENSE.txt`.

const VOICE_DIR: String = "res://assets/audio/session1/voice/"
const SFX_DIR: String = "res://assets/audio/session1/sfx/"

const KEY_CLICK: String = "ui_click"
const KEY_CORRECT: String = "answer_correct"
const KEY_INCORRECT: String = "answer_incorrect"
const KEY_STAR: String = "star_reward"
const KEY_COMPLETE: String = "activity_complete"

## Every sound effect the Session 1 screens may ask for.
const SFX_KEYS: Array = [
	KEY_CLICK, KEY_CORRECT, KEY_INCORRECT, KEY_STAR, KEY_COMPLETE,
]

## Key -> example sentence. The sentence always contains its target word, which is what
## Step 1 highlights (approved learning content; do not add new sentences here).
const SENTENCE_BY_WORD: Dictionary = {
	"the": "The bag is here.",
	"a": "It is a bag.",
	"to": "I go to the room.",
	"is": "It is a toy.",
	"it": "It is a book.",
}

static var _cache: Dictionary = {}


# ---------- voice ----------
## `word_the.mp3`, `word_a.mp3`, ... Returns null (with a warning) if it is not on disk.
static func word_stream(word: String) -> AudioStream:
	return _load("%sword_%s.mp3" % [VOICE_DIR, word.to_lower()], "voice for word '%s'" % word)


## `sentence_it_is_a_bag.mp3`, ... built from the sentence text itself.
static func sentence_stream(sentence: String) -> AudioStream:
	return _load(VOICE_DIR + sentence_file_name(sentence), "sentence '%s'" % sentence)


static func sentence_file_name(sentence: String) -> String:
	var slug: String = sentence.strip_edges().to_lower()
	slug = slug.replace(".", "").replace(",", "").replace(" ", "_")
	return "sentence_%s.mp3" % slug


## True only when the recording exists, so callers can decide not to build the control at
## all rather than shipping a button that can never sound.
static func has_word(word: String) -> bool:
	return ResourceLoader.exists("%sword_%s.mp3" % [VOICE_DIR, word.to_lower()])


static func has_sentence(sentence: String) -> bool:
	return ResourceLoader.exists(VOICE_DIR + sentence_file_name(sentence))


## Plays a word recording. Returns false when the file is missing or voice is muted off.
static func play_word(word: String) -> bool:
	var stream: AudioStream = word_stream(word)
	if stream == null:
		return false
	return AudioManager.play_voice(stream)


static func play_sentence(sentence: String) -> bool:
	var stream: AudioStream = sentence_stream(sentence)
	if stream == null:
		return false
	return AudioManager.play_voice(stream)


static func stop_voice() -> void:
	AudioManager.stop_voice()


# ---------- sound effects ----------
static func sfx_stream(key: String) -> AudioStream:
	return _load("%s%s.ogg" % [SFX_DIR, key], "sfx '%s'" % key)


## Plays a one-shot feedback sound. Returns false if the asset is missing or SFX are off.
static func play_sfx(key: String) -> bool:
	var stream: AudioStream = sfx_stream(key)
	if stream == null:
		return false
	return AudioManager.play_sfx(stream)


# ---------- loading ----------
static func _load(path: String, what: String) -> AudioStream:
	if _cache.has(path):
		return _cache[path] as AudioStream
	if not ResourceLoader.exists(path):
		push_warning("[Session1Audio] Missing %s: %s" % [what, path])
		_cache[path] = null
		return null
	var stream: AudioStream = load(path) as AudioStream
	if stream == null:
		push_warning("[Session1Audio] %s failed to load as an AudioStream: %s" % [what, path])
		_cache[path] = null
		return null
	_cache[path] = stream
	return stream


## Test hook: drops the cache so a test can re-check missing-file handling.
static func clear_cache() -> void:
	_cache.clear()
