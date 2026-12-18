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
## Shared narration loudness reference, measured as active-speech RMS
## (samples above -45 dBFS, the bank generator's own gate). The Joanna MP3
## bank and the calibrated TTS volume sit at roughly -22.2 dBFS and are
## trimmed to that reference here. The Zira WAV bank is deliberately louder:
## since Session 8 EXPLORE Phase 4 every Zira word clip is mastered in-file
## to -17 dBFS active RMS with a -3 dBFS ceiling (see
## scripts/tools/process_simulate_word_clips.py), because -22 dBFS words were
## too quiet on ordinary speakers. Zira clips therefore carry NO runtime
## trim: file level == played level on every path.
const NARRATION_TARGET_RMS_DB: float = -22.2
## Measured trims for the Joanna MP3 bank only (file name -> dB). Gains are
## gain-only: durations, words and speaker identity are untouched, and every
## resulting peak stays below -7 dBFS. (Historical Zira .wav trims were
## zeroed in Phase 4 when the bank itself was renormalized; do not re-add.)
const NARRATION_GAIN_DB: Dictionary = {
	"word_a.mp3": -1.6,
	"word_is.mp3": 1.8,
	"word_it.mp3": 0.5,
	"word_the.mp3": 1.7,
	"word_to.mp3": -0.1,
	"sentence_it_is_a_bag.mp3": -1.0,
	"sentence_it_is_a_book.mp3": -0.4,
	"sentence_it_is_a_toy.mp3": 0.0,
	"sentence_i_go_to_the_room.mp3": 0.6,
	"sentence_the_bag_is_here.mp3": 1.3,
	"instruction_tap_the_word_the.mp3": 0.1,
	"instruction_tap_the_word_a.mp3": 0.3,
	"instruction_tap_the_word_to.mp3": 0.6,
	"instruction_tap_the_word_is.mp3": 0.4,
	"instruction_tap_the_word_it.mp3": 0.2,
	"instruction_find_the_word_the.mp3": -0.4,
	"instruction_find_the_word_a.mp3": -0.3,
	"instruction_find_the_word_to.mp3": 0.2,
	"instruction_find_the_word_is.mp3": -0.2,
	"instruction_find_the_word_it.mp3": -0.1,
	"intro_welcome.mp3": 0.8,
	"instruction_find_the_word_prefix.mp3": 1.1,
	"instruction_tap_the_word_prefix.mp3": 2.0,
	"instruction_find_the_word_in_sentence_the.mp3": -1.4,
	"instruction_find_the_word_in_sentence_a.mp3": -0.5,
	"instruction_find_the_word_in_sentence_to.mp3": -0.4,
	"instruction_find_the_word_in_sentence_is.mp3": -1.2,
	"instruction_find_the_word_in_sentence_it.mp3": -1.6,
}
## SIMULATE-only female voice bank (all 14 words, one voice -- see LICENSE.txt
## provenance). Additive: has_word/play_word below keep their Joanna semantics
## for LEARN/EXPLORE/PLAY and every other screen; only SIMULATE reads this dir.
const SIMULATE_VOICE_DIR: String = "res://assets/audio/session1/voice_simulate/"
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
## Sentence queued by play_instruction_then_sentence; cleared by any newer
## play/stop through this registry so a stale chain can never fire.
static var _pending_sentence: String = ""
## "Find the word" <pause> "<word>" [sentence] sequence state (Part 2). Stage:
## 0 idle, 1 prefix playing, 2 pausing, 3 word playing. The generation counter
## invalidates stale pause timers whenever a sequence is restarted or stopped.
const FIND_PREFIX_FILE: String = "instruction_find_the_word_prefix.mp3"
const FIND_PAUSE_SECONDS: float = 0.7
const TAP_PREFIX_FILE: String = "instruction_tap_the_word_prefix.mp3"
const TAP_PAUSE_SECONDS: float = 0.4
static var _seq_stage: int = 0
static var _seq_generation: int = 0
static var _seq_word: String = ""
static var _seq_sentence: String = ""
static var _seq_pause: float = FIND_PAUSE_SECONDS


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


## SIMULATE voice-bank path for one word (single place that knows the bank's
## directory + extension; the bank is WAV because the offline female-voice
## generator on the dev machine has no MP3 encoder -- see LICENSE.txt).
static func simulate_word_path(word: String) -> String:
	return "%sword_%s.wav" % [SIMULATE_VOICE_DIR, word.to_lower()]


static func has_simulate_word(word: String) -> bool:
	return ResourceLoader.exists(simulate_word_path(word))


static func simulate_word_stream(word: String) -> AudioStream:
	return _load(simulate_word_path(word), "SIMULATE voice for word '%s'" % word)


## SIMULATE sentence-bank file name: same slug as sentence_file_name, .wav ext.
static func simulate_sentence_file_name(sentence: String) -> String:
	return sentence_file_name(sentence).trim_suffix(".mp3") + ".wav"


static func simulate_sentence_path(sentence: String) -> String:
	return SIMULATE_VOICE_DIR + simulate_sentence_file_name(sentence)


static func has_simulate_sentence(sentence: String) -> bool:
	return ResourceLoader.exists(simulate_sentence_path(sentence))


static func simulate_sentence_stream(sentence: String) -> AudioStream:
	return _load(simulate_sentence_path(sentence), "SIMULATE voice for sentence '%s'" % sentence)


## The measured loudness trim for one narration file, or 0 dB when it is
## already on target. One lookup keeps every caller on the same standard.
static func narration_gain_db(file_name: String) -> float:
	return float(NARRATION_GAIN_DB.get(file_name, 0.0))


## Plays a word recording. Returns false when the file is missing or voice is muted off.
## `extra_gain_db` is additive and defaults to 0, so every existing caller keeps its level.
static func play_word(word: String, extra_gain_db: float = 0.0) -> bool:
	_pending_sentence = ""
	var stream: AudioStream = word_stream(word)
	if stream == null:
		return false
	return AudioManager.play_voice(stream,
		narration_gain_db("word_%s.mp3" % word.to_lower()) + extra_gain_db)


static func play_sentence(sentence: String) -> bool:
	_pending_sentence = ""
	var stream: AudioStream = sentence_stream(sentence)
	if stream == null:
		return false
	return AudioManager.play_voice(stream,
		narration_gain_db(sentence_file_name(sentence)))


# ---------- spoken instruction clips (PLAY, same Joanna bank) ----------
## Instruction files live beside the word clips and are named by kind + word, e.g.
## instruction_tap_the_word_the.mp3 speaks "Tap the word the." No such recordings
## exist yet: has_instruction() is false and PLAY falls back to the isolated word
## clip. When clips are recorded into this same bank they play with no code change
## (their loudness trim is added to NARRATION_GAIN_DB once measured, like the rest).
static func instruction_file_name(kind: String, word: String) -> String:
	return "instruction_%s_%s.mp3" % [kind, word.to_lower()]


static func has_instruction(kind: String, word: String) -> bool:
	return ResourceLoader.exists(VOICE_DIR + instruction_file_name(kind, word))


static func _play_named_clip(file_name: String) -> bool:
	if not ResourceLoader.exists(VOICE_DIR + file_name):
		return false
	var stream: AudioStream = _load(VOICE_DIR + file_name, "clip '%s'" % file_name)
	if stream == null:
		return false
	return AudioManager.play_voice(stream, narration_gain_db(file_name))


static func play_instruction(kind: String, word: String) -> bool:
	_pending_sentence = ""
	return _play_named_clip(instruction_file_name(kind, word))


## Plays an instruction clip, then the sentence when it finishes naturally on the
## shared Voice player. Any newer play/stop through this registry clears the
## queue first (stop() never emits finished), so chains cannot overlap or go stale.
static func play_instruction_then_sentence(kind: String, word: String, sentence: String) -> bool:
	_clear_sequence()
	if not play_instruction(kind, word):
		return false
	_pending_sentence = sentence
	var player: AudioStreamPlayer = AudioManager._voice_player as AudioStreamPlayer
	if player != null and not player.finished.is_connected(_play_pending_sentence):
		player.finished.connect(_play_pending_sentence)
	return true


static func _play_pending_sentence() -> void:
	if _pending_sentence.is_empty():
		return
	var sentence: String = _pending_sentence
	_pending_sentence = ""
	play_sentence(sentence)


static func clear_pending_sentence() -> void:
	_pending_sentence = ""


static func has_find_prefix() -> bool:
	return ResourceLoader.exists(VOICE_DIR + FIND_PREFIX_FILE)


static func _clear_sequence() -> void:
	_seq_stage = 0
	_seq_generation += 1
	_seq_word = ""
	_seq_sentence = ""


## Prefix <pause> "<word>" [sentence] sequences (Part 1 tap / Part 2 find).
## Restarting or any stop through this registry invalidates the pending pause
## via the generation counter, so timers can never fire into a stopped sequence.
static func has_tap_prefix() -> bool:
	return ResourceLoader.exists(VOICE_DIR + TAP_PREFIX_FILE)


static func find_in_sentence_file_name(word: String) -> String:
	return "instruction_find_the_word_in_sentence_%s.mp3" % word.to_lower()


static func has_find_in_sentence(word: String) -> bool:
	return ResourceLoader.exists(VOICE_DIR + find_in_sentence_file_name(word))


## Complete Part 2 instruction in one recording ("Find 'the' in 'It is a bag.'"
## with natural phrase pauses). Preferred over the prefix sequence when present.
static func play_find_in_sentence(word: String) -> bool:
	clear_pending_sentence()
	_clear_sequence()
	return _play_named_clip(find_in_sentence_file_name(word))


## Part 2 cue: "Find the word" <700 ms pause> "<word>" [sentence].
static func play_find_sequence(word: String, sentence: String) -> bool:
	return _play_prefix_sequence(FIND_PREFIX_FILE, FIND_PAUSE_SECONDS, word, sentence)


## Part 1 cue: "Tap the word" <400 ms pause> "<word>", then wait for the learner.
static func play_tap_sequence(word: String) -> bool:
	return _play_prefix_sequence(TAP_PREFIX_FILE, TAP_PAUSE_SECONDS, word, "")


static func _play_prefix_sequence(prefix_file: String, pause: float, word: String,
		sentence: String) -> bool:
	clear_pending_sentence()
	_clear_sequence()
	if not ResourceLoader.exists(VOICE_DIR + prefix_file) or not has_word(word):
		return false
	_seq_word = word
	_seq_sentence = sentence
	_seq_pause = pause
	_seq_stage = 1
	if not _play_named_clip(prefix_file):
		_clear_sequence()
		return false
	var player: AudioStreamPlayer = AudioManager._voice_player as AudioStreamPlayer
	if player != null and not player.finished.is_connected(_on_sequence_finished):
		player.finished.connect(_on_sequence_finished)
	return true


static func _on_sequence_finished() -> void:
	if _seq_stage == 1:
		_seq_stage = 2
		var generation: int = _seq_generation
		var tree: SceneTree = Engine.get_main_loop() as SceneTree
		if tree == null:
			_clear_sequence()
			return
		tree.create_timer(_seq_pause).timeout.connect(
			func() -> void: _on_find_pause_elapsed(generation))
	elif _seq_stage == 3:
		var sentence: String = _seq_sentence
		_clear_sequence()
		if not sentence.is_empty():
			play_sentence(sentence)


static func _on_find_pause_elapsed(generation: int) -> void:
	if generation != _seq_generation or _seq_stage != 2:
		return
	_seq_stage = 3
	if not play_word(_seq_word):
		_clear_sequence()


## PLAY intro narration ("Welcome to Home Word Hunt! Listen carefully. ..."),
## recorded into this same Joanna bank as intro_welcome.mp3. Absent until recorded;
## the intro screen then simply shows no LISTEN button and no autoplay.
const INTRO_WELCOME_FILE: String = "intro_welcome.mp3"


static func has_intro_welcome() -> bool:
	return ResourceLoader.exists(VOICE_DIR + INTRO_WELCOME_FILE)


static func play_intro_welcome() -> bool:
	if not has_intro_welcome():
		return false
	var stream: AudioStream = _load(VOICE_DIR + INTRO_WELCOME_FILE, "intro welcome narration")
	if stream == null:
		return false
	return AudioManager.play_voice(stream, narration_gain_db(INTRO_WELCOME_FILE))


## Shared playback for the Zira SIMULATE bank. Screens that used to call
## AudioManager.play_voice() directly can use this so the same narration
## standard covers them instead of silently bypassing it.
static func play_simulate_word(word: String) -> bool:
	var stream: AudioStream = simulate_word_stream(word)
	if stream == null:
		return false
	return AudioManager.play_voice(stream,
		narration_gain_db("word_%s.wav" % word.to_lower()))


static func play_simulate_sentence(sentence: String) -> bool:
	var stream: AudioStream = simulate_sentence_stream(sentence)
	if stream == null:
		return false
	return AudioManager.play_voice(stream,
		narration_gain_db(simulate_sentence_file_name(sentence)))


static func stop_voice() -> void:
	_pending_sentence = ""
	_clear_sequence()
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
