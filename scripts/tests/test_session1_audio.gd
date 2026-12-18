extends Node
## Session 1 audio and answer-feedback test.
##
## TEST-ONLY. The 2026-10-30 pass added real recordings to Word Corner, so the defects it
## has to kill are the ones that made audio decorative:
##
##   * a LISTEN button with nothing behind it,
##   * a prompt that printed the answer ("LISTEN: THE" above a THE/A choice set),
##   * stacked copies of a voice when the same button is pressed repeatedly,
##   * a feedback sound firing twice for one answer,
##   * "full marks" reported next to a list of words still needing practice,
##   * a CONTINUE button that went to the hub instead of Step 2.
##
## Every assertion below is about something a child would actually notice.
##
## Run:
##   Godot --headless --path C:\Maglambing-Word-Quest --quit-after 2400 \
##       scenes/ui/test_session1_audio_harness.tscn

const SCREEN: String = "res://scenes/ui/HomeWordCorner.tscn"

## Everything the brief says must ship, both voice and SFX.
const REQUIRED_VOICE: Array = [
	"word_the", "word_a", "word_to", "word_is", "word_it",
	"sentence_it_is_a_bag", "sentence_the_bag_is_here", "sentence_i_go_to_the_room",
	"sentence_it_is_a_toy", "sentence_it_is_a_book",
]
const REQUIRED_SFX: Array = [
	"ui_click", "answer_correct", "answer_incorrect", "star_reward", "activity_complete",
]
const TARGET_WORDS: Array = ["the", "a", "to", "is", "it"]

## Captions that are never an answer choice.
const NAV_CAPTIONS: Array = [
	"NEXT", "TRY AGAIN", "BACK", "BACK TO VILLAGE", "CONTINUE TO STEP 2",
	"VIEW MY PROGRESS", "VILLAGE",
]

var _failures: int = 0
var _screen: Control = null
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("test_session1_audio")
	get_tree().current_scene = null

	GameState.reset_progress()
	GameState.set_profile("Ana", "ana")
	await get_tree().process_frame

	print("== Audio assets ==")
	await _check_assets()
	print("")
	print("== Audio playback ==")
	await _check_playback()
	print("")
	print("== Narration loudness standard ==")
	await _check_narration_loudness()
	print("")
	print("== Screen: Daily Word Warm-Up ==")
	await _check_daily()
	print("")
	print("== Screen: Step 1 Learn ==")
	await _check_step1()
	print("")
	print("== Screen: Step 3 practise ==")
	await _check_step3()
	print("")
	print("== Screen: Step 4 parts and destinations ==")
	await _check_step4()
	print("")
	print("== Hub audio switches ==")
	await _check_audio_switches()
	print("")
	print("== Back navigation ==")
	await _check_back_buttons()

	if not _save.finish():
		_failures += 1
	if _failures == 0:
		print("RESULT: PASS - Session 1 audio plays, mutes and is wired to real feedback.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d assertion(s)." % _failures)
	get_tree().quit(1)


# ---------- checks ----------
func _check_assets() -> void:
	for key: String in REQUIRED_VOICE:
		var path: String = "res://assets/audio/session1/voice/%s.mp3" % key
		_check(ResourceLoader.exists(path), "voice asset exists: %s.mp3" % key)
		if ResourceLoader.exists(path):
			_check(load(path) is AudioStream, "voice asset loads as audio: %s.mp3" % key)
	for key: String in REQUIRED_SFX:
		var path: String = "res://assets/audio/session1/sfx/%s.ogg" % key
		_check(ResourceLoader.exists(path), "sfx asset exists: %s.ogg" % key)
		if ResourceLoader.exists(path):
			_check(load(path) is AudioStream, "sfx asset loads as audio: %s.ogg" % key)
	for word: String in TARGET_WORDS:
		_check(Session1Audio.has_word(word), "the registry knows the recording for '%s'" % word)
		var sentence: String = str(Session1Audio.SENTENCE_BY_WORD.get(word, ""))
		_check(not sentence.is_empty(), "there is an example sentence for '%s'" % word)
		if sentence.is_empty():
			continue
		_check(sentence.to_lower().contains(word),
			"the example for '%s' really contains it (\"%s\")" % [word, sentence])
		_check(Session1Audio.has_sentence(sentence),
			"the sentence recording exists for '%s'" % word)
	_check(FileAccess.file_exists("res://assets/audio/session1/LICENSE.txt"),
		"the licence note ships with the assets")


func _check_playback() -> void:
	await _open_view("step1")
	var word: Button = _find_button_text(_screen, "THE")
	_check(word != null, "Step 1 shows a THE word card")
	if word != null:
		word.pressed.emit()
		await _frames(4)
		_check(AudioManager.is_voice_playing(), "tapping a word card starts the recording")
		for attempt: int in 6:
			word = _find_button_text(_screen, "THE")
			if word != null:
				word.pressed.emit()
		await _frames(4)
		var voice_players: int = 0
		for child: Node in AudioManager.get_children():
			if child is AudioStreamPlayer and (child as AudioStreamPlayer).playing \
				and (child as AudioStreamPlayer).bus == &"Voice":
				voice_players += 1
		_check(voice_players == 1,
			"six presses still leave exactly one narration playing (%d)" % voice_players)

	# A short SFX must not cut narration off.
	Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
	await _frames(2)
	_check(AudioManager.is_voice_playing(), "a feedback sound does not interrupt narration")

	AudioManager.set_voice_enabled(false)
	await _frames(2)
	_check(not AudioManager.is_voice_playing(), "switching voice off stops the narration")
	_check(not Session1Audio.play_word("the"), "voice off refuses the next request")
	AudioManager.set_voice_enabled(true)

	AudioManager.set_sfx_enabled(false)
	_check(not Session1Audio.play_sfx(Session1Audio.KEY_CORRECT), "sound effects off refuses a request")
	AudioManager.set_sfx_enabled(true)
	_check(Session1Audio.play_sfx(Session1Audio.KEY_CORRECT), "sound effects back on play again")

	var missing: AudioStream = Session1Audio.word_stream("definitely_not_a_word")
	_check(missing == null, "a missing recording reports null instead of crashing")

	AudioManager.stop_voice()
	await _frames(2)


## The narration bank must share one loudness standard: a measured trim for the
## Joanna MP3s and one calibrated TTS volume, applied exactly once.
func _check_narration_loudness() -> void:
	_check(is_zero_approx(Session1Audio.narration_gain_db("not_a_file.mp3")),
		"an unknown narration file gets no trim")
	_check(Session1Audio.narration_gain_db("word_is.mp3") > 1.0,
		"the quiet 'is' recording is boosted")
	_check(Session1Audio.narration_gain_db("word_a.mp3") < 0.0,
		"the loud 'a' recording is attenuated")
	_check(WordTrailAudio.TTS_VOLUME == 80, "TTS uses the calibrated shared volume")
	_check(is_equal_approx(WordTrailAudio.TTS_PITCH, 1.0)
		and is_equal_approx(WordTrailAudio.TTS_RATE, 0.88),
		"TTS keeps its pitch and rate")
	var mixed_voices: Array = [
		{"id": "david", "name": "Microsoft David", "language": "en_US"},
		{"id": "zira", "name": "Microsoft Zira", "language": "en_US"},
	]
	_check(WordTrailAudio.preferred_voice_id(mixed_voices) == "zira",
		"TTS prefers the female voice over the first listed male voice")
	_check(WordTrailAudio.preferred_voice_id([{"id": "david", "name": "Microsoft David"}]) == "david",
		"TTS falls back to the only available voice")
	_check(WordTrailAudio.preferred_voice_id([]) == "", "no voices yields no id")

	var voice: AudioStreamPlayer = _voice_player()
	_check(voice != null, "the shared Voice player exists")
	if voice == null:
		return
	Session1Audio.play_word("is")
	await _frames(2)
	_check(is_equal_approx(voice.volume_db, Session1Audio.narration_gain_db("word_is.mp3")),
		"play_word applies its measured trim exactly once")
	Session1Audio.play_sentence("The bag is here.")
	await _frames(2)
	_check(is_equal_approx(voice.volume_db,
		Session1Audio.narration_gain_db("sentence_the_bag_is_here.mp3")),
		"play_sentence applies its measured trim")
	Session1Audio.play_simulate_word("was")
	await _frames(2)
	_check(is_equal_approx(voice.volume_db, Session1Audio.narration_gain_db("word_was.wav")),
		"the shared SIMULATE helper applies the same standard")
	AudioManager.stop_voice()
	await _frames(2)


func _voice_player() -> AudioStreamPlayer:
	for child: Node in AudioManager.get_children():
		var player: AudioStreamPlayer = child as AudioStreamPlayer
		if player != null and player.bus == &"Voice":
			return player
	return null


func _check_daily() -> void:
	await _open_view("daily")
	var all_text: String = _collect_text(_screen)
	_check(all_text.contains("MY DAILY WORD WARM-UP"), "the activity title is shown")
	_check(all_text.contains("Tap the word you hear"), "the instruction does not name the answer")
	_check(not all_text.contains("LISTEN:"), "no prompt prints the answer")
	_check(_find_by_name(_screen, "PlayWord") != null, "there is a working PLAY THE WORD control")
	_check(_find_by_name(_screen, "ReplayWord") != null, "there is a REPLAY control")

	# The recording must actually start from the control.
	var play: Button = _find_by_name(_screen, "PlayWord") as Button
	if play != null:
		AudioManager.stop_voice()
		play.pressed.emit()
		await _frames(3)
		_check(AudioManager.is_voice_playing(), "PLAY THE WORD really plays the recording")

	# Wrong answer first: red card, correct card revealed, one word to practise, no point.
	var choices: Array[Button] = _answer_buttons()
	_check(choices.size() == 2, "the listening item offers two choices")
	var answer: String = _daily_answer(0)
	var wrong: Button = null
	for button: Button in choices:
		if button.text.strip_edges().to_lower() != answer:
			wrong = button
	_check(wrong != null, "there is a wrong choice to press")
	if wrong != null:
		wrong.pressed.emit()
		await _frames(3)
		var fb: Label = _find_by_name(_screen, "Feedback") as Label
		# Approved fairness fix: wrong feedback must NOT name/reveal the answer.
		_check(fb != null and fb.text == "Not quite. Listen again, then tap the word you hear.",
			"wrong feedback prompts a retry without naming the answer (\"%s\")" % (fb.text if fb != null else ""))
		_check(wrong.disabled, "the chosen wrong card is disabled after the result")
		for button: Button in _answer_buttons():
			if button != wrong:
				_check(not button.disabled, "the other card stays tappable for a genuine retry")
		_check(_find_button_text(_screen, "NEXT") == null, "a wrong answer offers no NEXT")
		_check(_find_button_text(_screen, "TRY AGAIN") != null, "a wrong answer offers TRY AGAIN")
		var stars: Array = _daily_missed()
		_check(stars.size() == 1, "the missed word is recorded once")

		# Retry and answer correctly: the word stops needing practice and gains no point.
		var retry: Button = _find_button_text(_screen, "TRY AGAIN")
		if retry != null:
			retry.pressed.emit()
			await _frames(3)
			for button: Button in _answer_buttons():
				if button.text.strip_edges().to_lower() == answer:
					button.pressed.emit()
					break
			await _frames(3)
			# Approved D7: missed is ever-missed; recovering the word completes the
			# item but keeps it on the practice list (best-correct semantics).
			_check(_daily_missed().has(answer),
				"a word answered correctly later stays on the practice list")
			_check(_daily_correct() == 0, "the retry adds no duplicate point")
			var correct_fb: Label = _find_by_name(_screen, "Feedback") as Label
			_check(correct_fb != null and correct_fb.text.contains("Great job"),
				"correct feedback is shown")
			var next: Button = _find_button_text(_screen, "NEXT")
			_check(next != null, "a correct answer offers NEXT")
			if next != null:
				next.pressed.emit()
				await _frames(3)
				_check(_collect_text(_screen).contains("Item 2 of 10"), "NEXT advances the item")

	# Score/list consistency after a full run.
	await _run_daily_to_end()
	_check(_daily_correct() < 10, "items answered wrongly on the first try cost a point")
	_check(_collect_text(_screen).contains("Daily Task Complete!"), "the results screen appears")
	_check(_page_overflow() <= 1.0, "the Daily results fit the design size without scrolling (%.0fpx over)" % _page_overflow())


func _check_step1() -> void:
	await _open_view("step1")
	for word: String in TARGET_WORDS:
		_check(_find_button_text(_screen, word.to_upper()) != null,
			"Step 1 shows a word card for %s" % word.to_upper())
	var first: Button = _find_button_text(_screen, "THE")
	if first != null:
		first.pressed.emit()
		await _frames(3)
	var detail: Control = _find_by_name(_screen, "WordDetail") as Control
	_check(detail != null, "selecting a word opens its learning card")
	var row: Control = _find_by_name(_screen, "SentenceRow") as Control
	_check(row != null, "the example sentence is shown")
	var words_on_line: Array[String] = []
	if row != null:
		for label: Label in _labels_of(row):
			words_on_line.append(label.text.strip_edges().trim_suffix("."))
	_check("bag" in words_on_line and "here" in words_on_line,
		"the example really reads \"The bag is here.\" (%s)" % str(words_on_line))
	var target_chips: int = 0
	var highlighted_chips: int = 0
	if row != null:
		for chip: Node in row.get_children():
			if not chip is PanelContainer:
				continue
			var label: Label = (chip.get_child(0) as Label) if chip.get_child_count() > 0 else null
			if label == null:
				continue
			var box: StyleBoxFlat = (chip as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat
			var bordered: bool = box != null and box.border_width_top > 0
			if bordered:
				highlighted_chips += 1
			if label.text.to_lower() == "the":
				target_chips += 1
				_check(bordered, "the target word carries a visible highlight")
	_check(target_chips == 1, "the target word appears once in its example (%d)" % target_chips)
	_check(highlighted_chips == 1,
		"exactly one word on the line is highlighted (%d)" % highlighted_chips)
	_check(_find_by_name(_screen, "PlaySentence") != null, "there is a control for the sentence audio")

	# Explore all five, then follow CONTINUE TO STEP 2.
	for word: String in ["A", "TO", "IS", "IT"]:
		var button: Button = _find_button_text(_screen, word)
		if button != null:
			button.pressed.emit()
			await _frames(3)
	var cont: Button = _find_by_name(_screen, "ContinueToStep2") as Button
	_check(cont != null, "after five words the step offers CONTINUE TO STEP 2")
	_check(_page_overflow() <= 1.0,
		"the busiest Step 1 state still fits the design size (%.0fpx over)" % _page_overflow())
	if cont != null:
		cont.pressed.emit()
		await _frames(3)
		_check(_collect_text(_screen).contains("WORD CORNER - EXPLORE"),
			"CONTINUE TO STEP 2 really opens Step 2")
	_check(_step1_completed(), "Step 1 records itself as completed only when finished")


func _check_step3() -> void:
	await _open_view("step3")
	var all_text: String = _collect_text(_screen)
	_check(all_text.contains("WORD CORNER - PRACTISE"), "Step 3 heading renamed")
	_check(not all_text.contains("JELIAN"), "the stray name is gone")

	# The research activity reads the whole sentence aloud before asking for a word inside
	# it (2026-10-30 fix). The control must belong to the sentence, and the audio it starts
	# must be the sentence recording -- never the single-word recording, which would turn
	# this into the word-matching task it exists to replace.
	var sentence: String = "It is a bag."
	var sentence_stream: AudioStream = Session1Audio.sentence_stream(sentence)
	var word_stream: AudioStream = Session1Audio.word_stream("it")
	_check(sentence_stream != null, "the sentence recording loads")
	_check(all_text.contains(sentence), "the on-screen sentence matches the approved item")
	_check(all_text.contains("Tap 'it'."), "the instruction names the requested word")
	var hear: Button = _find_by_name(_screen, "PlaySentence") as Button
	_check(hear != null, "Step 3 offers a HEAR THE SENTENCE control")
	if hear != null:
		_check(hear.text == "HEAR THE SENTENCE",
			"the control is labelled for the sentence, not the word (%s)" % hear.text)
		_check(AudioManager.is_voice_playing(), "the sentence is read aloud when the item appears")
		_check(_voice_stream() == sentence_stream,
			"the automatic playback is the sentence recording")
		_check(_voice_stream() != word_stream,
			"the automatic playback is not the single-word recording")

		# Replay must work on demand and must still be the full sentence.
		AudioManager.stop_voice()
		await _frames(2)
		hear.pressed.emit()
		await _frames(3)
		_check(AudioManager.is_voice_playing(), "HEAR THE SENTENCE restarts the recording")
		_check(_voice_stream() == sentence_stream, "the replay control plays the full sentence")

	# Re-rendering the same item (the TRY AGAIN path, a voice toggle) must not restart it.
	AudioManager.stop_voice()
	_screen.call("_render")
	await _frames(3)
	_check(not AudioManager.is_voice_playing(),
		"re-rendering the same Step 3 item does not restart the sentence")

	# Voice off: nothing is pretended, and the screen offers the way back in.
	AudioManager.set_voice_enabled(false)
	_screen.call("_open_view", "step3")
	await _frames(4)
	_check(not AudioManager.is_voice_playing(), "voice off keeps the Step 3 sentence silent")
	_check(_find_by_name(_screen, "VoiceOffNotice") != null,
		"a muted child is told the sentence cannot be heard")
	_check(_find_by_name(_screen, "PlaySentence") != null,
		"the sentence control stays on screen with voice off")
	AudioManager.set_voice_enabled(true)
	_screen.call("_open_view", "step3")
	await _frames(4)

	# A sentence with no recording must say so instead of shipping a dead play button.
	AudioManager.stop_voice()
	await _frames(2)
	_screen.set("_step3_index", 8)
	_screen.call("_render")
	await _frames(3)
	_check(_find_by_name(_screen, "NoSentenceAudio") != null,
		"a Step 3 sentence without a recording shows an honest note")
	_check(_find_by_name(_screen, "PlaySentence") == null,
		"a Step 3 sentence without a recording shows no play control")
	_check(not AudioManager.is_voice_playing(),
		"a Step 3 sentence without a recording plays nothing")

	_screen.set("_step3_index", 0)
	_screen.call("_render")
	await _frames(3)

	# Approved answer key, unchanged: item 1 of "It is a bag." asks for "it".
	var choices: Array[Button] = _answer_buttons()
	_check(choices.size() == 4, "the sentence offers four word cards")
	for button: Button in choices:
		_check(not button.text.ends_with("."),
			"a tap target carries no trailing punctuation ('%s')" % button.text)
		_check(not button.text.ends_with(","),
			"a tap target carries no trailing comma ('%s')" % button.text)
	for button: Button in choices:
		if button.text.strip_edges().to_lower() == "it":
			button.pressed.emit()
			break
	await _frames(3)
	_check(_find_button_text(_screen, "NEXT") != null, "a correct answer offers NEXT")
	# The added listening row must not push the sentence task under the fold at 1280x720.
	_check(_page_overflow() <= 1.0,
		"the Step 3 question with its audio control fits the design size (%.0fpx over)" % _page_overflow())


func _check_step4() -> void:
	# --- Step 4 retry must not add a duplicate point ---------------------------------
	await _open_view("step4")
	_check(_collect_text(_screen).contains("PART 1 OF 2"), "Step 4 announces part 1")
	_check(_collect_text(_screen).contains("HOME WORD HUNT"), "the Step 4 title is shown")
	var wrong: Button = null
	for button: Button in _answer_buttons():
		if button.text.strip_edges().to_lower() == "a":
			wrong = button
	_check(wrong != null, "Step 4 item 1 offers a wrong choice to press")
	if wrong != null:
		wrong.pressed.emit()
		await _frames(2)
		_check(int(_screen.get("_step4_correct")) == 0, "a wrong first answer scores nothing")
		_check((_screen.get("_step4_missed") as Array).has("the"),
			"the missed word is recorded once")
		var retry: Button = _find_button_text(_screen, "TRY AGAIN")
		_check(retry != null, "a wrong answer offers TRY AGAIN")
		if retry != null:
			retry.pressed.emit()
			await _frames(2)
			for button: Button in _answer_buttons():
				if button.text.strip_edges().to_lower() == "the":
					button.pressed.emit()
					break
			await _frames(2)
			_check(int(_screen.get("_step4_correct")) == 0,
				"getting it right on retry adds no duplicate point")
			_check((_screen.get("_step4_missed") as Array).has("the"),
				"the retried word stays on the words-to-practise list (ever-missed)")

	# --- direct entry: a clean 20/20 must save as 20/20, not 20/50 --------------------
	# Stale Step 2/3 counters are set on purpose. The old code summed them into the Home
	# journey record; this asserts they no longer leak in.
	await _open_view("step4")
	_screen.set("_step2_correct", 9)
	_screen.set("_step3_correct", 17)
	for attempt: int in 10:
		var answer: String = _step4_target()
		for button: Button in _answer_buttons():
			if button.text.strip_edges().to_lower().replace(".", "") == answer:
				button.pressed.emit()
				break
		await _frames(2)
		var next: Button = _find_button_text(_screen, "NEXT")
		if next != null:
			next.pressed.emit()
			await _frames(2)
	_check(_collect_text(_screen).contains("PART 2 OF 2"), "Step 4 announces part 2")
	var badge: Control = _find_by_name(_screen, "PartBadge") as Control
	_check(badge != null, "the part badge is a real control on screen")

	for attempt: int in 10:
		var answer: String = _step4_target()
		for button: Button in _answer_buttons():
			if button.text.strip_edges().to_lower().replace(".", "") == answer:
				button.pressed.emit()
				break
		await _frames(2)
		var next: Button = _find_button_text(_screen, "NEXT")
		if next != null:
			next.pressed.emit()
			await _frames(2)
	_check(_collect_text(_screen).contains("Home Word Hunt Complete!"), "the results screen appears")
	_check(_find_by_name(_screen, "ResultPanel") != null, "results use a flat result card")
	_check(_page_overflow() <= 1.0, "the Step 4 results fit the design size (%.0fpx over)" % _page_overflow())
	_check(_collect_text(_screen).contains("Score: 20 / 20"),
		"the panel shows Step 4's own 20/20")

	# The Home journey record must match the panel: Step 4 alone, out of 20.
	_check(GameState.best_correct("home") == 20, "the Home record saves Step 4's 20 correct")
	_check(GameState.best_total("home") == 20, "the Home record uses Step 4's 20 items, not 50")
	_check(GameState.best_percent("home") == 100, "a perfect Step 4 run records 100%")
	_check(GameState.best_stars("home") == 3, "a perfect Step 4 run records 3 stars")
	_check(GameState.attempts_for("home") == 1, "one finished Step 4 run records one attempt")
	_check(GameState.competency_percent("EN3VWK-I-1") == 100,
		"competency comes from Step 4's own 20 items")
	var saved_home: Dictionary = GameState.home_word_corner
	_check(saved_home.has("step4")
		and int((saved_home["step4"] as Dictionary).get("correct", -1)) == 20
		and int((saved_home["step4"] as Dictionary).get("total", 0)) == 20,
		"the per-step Step 4 record is still written as 20/20")

	# --- a weaker replay must not lower the recorded best -----------------------------
	# A genuine replay re-enters via _reset_view_state (which re-arms the once-guard),
	# so simulate that entry path, then force the weak counters + finished index.
	_screen.call("_reset_view_state", "step4")
	_screen.set("_step4_index", 20)
	_screen.set("_step4_correct", 5)
	_screen.set("_step4_missed", ["the", "is"])
	_screen.call("_render")
	await _frames(3)
	_check(GameState.best_correct("home") == 20, "a weaker replay keeps the best correct count")
	_check(GameState.best_total("home") == 20, "a weaker replay keeps the best total")
	_check(GameState.best_percent("home") == 100, "a weaker replay keeps the best percentage")
	_check(GameState.best_stars("home") == 3, "a weaker replay keeps the best stars")
	_check(GameState.attempts_for("home") == 2, "the weaker replay counts one more attempt")
	_check(GameState.competency_percent("EN3VWK-I-1") == 100,
		"a weaker replay cannot lower competency")

	var view_progress: Button = _find_button_text(_screen, "VIEW MY PROGRESS")
	_check(view_progress != null, "the completion action is labelled VIEW MY PROGRESS")
	if view_progress != null:
		view_progress.pressed.emit()
		await _frames(3)
		_check(_collect_text(_screen).contains("MY PROGRESS"), "VIEW MY PROGRESS opens My Progress")


func _check_audio_switches() -> void:
	await _open_view("hub")
	var voice: Button = _find_by_name(_screen, "VoiceToggle") as Button
	var sound: Button = _find_by_name(_screen, "SoundToggle") as Button
	_check(voice != null and sound != null, "the hub carries VOICE and SOUND switches")
	if voice == null or sound == null:
		return
	_check(voice.text == "VOICE: ON", "the voice switch spells out its state (%s)" % voice.text)
	voice.pressed.emit()
	await _frames(2)
	_check(voice.text == "VOICE: OFF" and not AudioManager.is_voice_enabled(),
		"switching voice off really mutes it")
	voice.pressed.emit()
	await _frames(2)
	_check(voice.text == "VOICE: ON" and AudioManager.is_voice_enabled(),
		"switching voice back on works")
	sound.pressed.emit()
	await _frames(2)
	_check(sound.text == "SOUND: OFF" and not AudioManager.is_sfx_enabled(),
		"switching sound effects off really mutes them")
	sound.pressed.emit()
	await _frames(2)
	_check(AudioManager.is_sfx_enabled(), "switching sound effects back on works")

	var back: Button = _find_by_name(_screen, "BackToVillageButton") as Button
	_check(back != null, "BACK TO VILLAGE is still on the hub")

	# With voice off, a listening activity must offer its own way back in, because the
	# switches only exist here on the hub.
	AudioManager.set_voice_enabled(false)
	await _open_view("daily")
	var notice: Control = _find_by_name(_screen, "VoiceOffNotice") as Control
	var restore: Button = _find_by_name(_screen, "TurnVoiceOn") as Button
	_check(notice != null, "a muted child is told the word cannot be heard yet")
	_check(restore != null, "the listening activity offers TURN VOICE ON")
	if restore != null:
		restore.pressed.emit()
		await _frames(3)
		_check(AudioManager.is_voice_enabled(), "TURN VOICE ON restores the audio")
		_check(_find_by_name(_screen, "TurnVoiceOn") == null,
			"the recovery control disappears once voice is back on")
	AudioManager.set_voice_enabled(true)


## Every Phase 1 activity screen, including its in-place results state, must expose exactly
## one BACK control, and pressing it must return to the Word Corner hub without recording a
## score, attempt or competency. `progress` is the one view whose Back sits in its own panel
## (it is a destination opened from the Step 4 result, not an activity shell), so it is
## checked with the same assertion.
func _check_back_buttons() -> void:
	for view: String in ["daily", "step1", "step2", "step3", "step4", "progress"]:
		await _open_view(view)
		var backs: Array[Button] = _buttons_text(_screen, "BACK")
		_check(backs.size() == 1,
			"'%s' has exactly one BACK (%d)" % [view, backs.size()])
		if backs.size() != 1:
			continue
		_check(backs[0].size.y >= 56.0,
			"'%s' BACK is a full-size touch target (%.0fpx)" % [view, backs[0].size.y])
		var before: String = JSON.stringify(GameState.to_dictionary())
		if view == "daily":
			# Approved navigation: the Daily Warm-Up is launched from the Player Hub, so
			# its Back returns there instead of opening the Word Corner hub.
			var target: String = _capture_navigation(backs[0])
			_check(target == "res://scenes/ui/PlayerHub.tscn",
				"'daily' Back requests the Player Hub (got '%s')" % target)
			_check(JSON.stringify(GameState.to_dictionary()) == before,
				"'daily' Back records no score or competency")
			continue
		backs[0].pressed.emit()
		await _frames(3)
		_check(_find_by_name(_screen, "ActivityGrid") != null,
			"'%s' Back opens the Word Corner hub" % view)
		_check(JSON.stringify(GameState.to_dictionary()) == before,
			"'%s' Back records no score or competency" % view)

	# Results are rendered inside the same view, so they must reuse that one control instead
	# of growing a second one lower down the page.
	for spec: Array in [["daily", 10], ["step2", 10], ["step3", 20], ["step4", 20]]:
		var view: String = str(spec[0])
		await _open_view(view)
		_screen.set("_%s_index" % view, int(spec[1]))
		_screen.call("_render")
		await _frames(4)
		var backs: Array[Button] = _buttons_text(_screen, "BACK")
		_check(backs.size() == 1,
			"'%s' results have exactly one BACK (%d)" % [view, backs.size()])
		if backs.size() != 1:
			continue
		var before: String = JSON.stringify(GameState.to_dictionary())
		if view == "daily":
			var target: String = _capture_navigation(backs[0])
			_check(target == "res://scenes/ui/PlayerHub.tscn",
				"'daily' results Back requests the Player Hub (got '%s')" % target)
			_check(JSON.stringify(GameState.to_dictionary()) == before,
				"'daily' results Back records no extra attempt or score")
			continue
		backs[0].pressed.emit()
		await _frames(3)
		_check(_find_by_name(_screen, "ActivityGrid") != null,
			"'%s' results Back returns to the Word Corner hub" % view)
		_check(JSON.stringify(GameState.to_dictionary()) == before,
			"'%s' results Back records no extra attempt or score" % view)


# ---------- helpers ----------
func _open_view(view: String) -> void:
	if _screen == null:
		UIKit.forced_viewport_size = Vector2(1280, 720)
		UIKit.begin(Vector2(1280, 720))
		var viewport: SubViewport = SubViewport.new()
		viewport.size = Vector2i(1280, 720)
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(viewport)
		_screen = (load(SCREEN) as PackedScene).instantiate() as Control
		viewport.add_child(_screen)
		await _frames(3)
	_screen.set("_view", "hub")
	_screen.call("_render")
	await _frames(2)
	if view != "hub":
		_screen.call("_open_view", view)
		await _frames(4)
	if view == "daily":
		# The Daily Task opens on its official-instructions intro now; the item checks
		# below need START pressed exactly as a learner would.
		var start: Button = _find_by_name(_screen, "StartDaily") as Button
		if start != null:
			start.pressed.emit()
			await _frames(3)


## How far the page content runs past the visible area. 0 (or a hair over) means nothing
## is hidden behind a scroll at this window size.
func _page_overflow() -> float:
	var scroll: ScrollContainer = _find_by_name(_screen, "PageScroll") as ScrollContainer
	if scroll == null:
		return 9999.0
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	return maxf(0.0, (bar.max_value - bar.page) - bar.value)


func _frames(count: int) -> void:
	for index: int in count:
		await get_tree().process_frame


func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ok   %s" % message)
		return
	_failures += 1
	print("   FAIL %s" % message)


func _collect_text(node: Node) -> String:
	var out: String = ""
	for child: Node in node.get_children():
		if child is Label:
			out += str((child as Label).text) + "\n"
		elif child is BaseButton:
			out += str((child as BaseButton).text) + "\n"
		out += _collect_text(child)
	return out


func _find_button_text(node: Node, text: String) -> Button:
	for child: Node in node.get_children():
		if child is Button and (child as Button).text == text:
			return child as Button
		var found: Button = _find_button_text(child, text)
		if found != null:
			return found
	return null


## All buttons carrying an exact caption, so a screen can be proved to have exactly one
## Back control rather than merely "at least one".
func _buttons_text(node: Node, text: String) -> Array[Button]:
	var out: Array[Button] = []
	for child: Node in node.get_children():
		if child is Button and (child as Button).text == text:
			out.append(child as Button)
		out.append_array(_buttons_text(child, text))
	return out


## The stream currently loaded on the dedicated narration player. Lets a test prove WHICH
## recording was requested instead of only that something was audible.
func _voice_stream() -> AudioStream:
	for child: Node in AudioManager.get_children():
		if child is AudioStreamPlayer and (child as AudioStreamPlayer).bus == &"Voice":
			return (child as AudioStreamPlayer).stream
	return null


func _find_by_name(node: Node, needle: String) -> Node:
	for child: Node in node.get_children():
		if String(child.name) == needle:
			return child
		var found: Node = _find_by_name(child, needle)
		if found != null:
			return found
	return null


func _labels_of(node: Node) -> Array[Label]:
	var out: Array[Label] = []
	for child: Node in node.get_children():
		if child is Label:
			out.append(child as Label)
		out.append_array(_labels_of(child))
	return out


func _answer_buttons() -> Array[Button]:
	var out: Array[Button] = []
	for child: Node in _screen.get_children():
		_collect_answers(child, out)
	return out


func _collect_answers(node: Node, out: Array[Button]) -> void:
	for child: Node in node.get_children():
		if child is Button:
			var text: String = (child as Button).text
			var keep: bool = not text.is_empty() and not NAV_CAPTIONS.has(text)
			for prefix: String in ["PLAY", "REPLAY", "HEAR"]:
				if text.begins_with(prefix):
					keep = false
			if keep:
				out.append(child as Button)
		_collect_answers(child, out)


## The Daily item table, read from the screen so the test checks the shipped answer key.
func _daily_answer(index: int) -> String:
	var table: Array = _screen.get_script().get_script_constant_map().get("DAILY") as Array
	return str((table[index] as Dictionary).get("answer"))


func _daily_correct() -> int:
	return int(_screen.get("_daily_correct"))


func _daily_missed() -> Array:
	return _screen.get("_daily_missed") as Array


func _step1_completed() -> bool:
	var saved: Dictionary = GameState.home_word_corner
	if not saved.has("step1"):
		return false
	return bool((saved["step1"] as Dictionary).get("completed", false))


## Step 4's prompts print the target word, which is how the test can answer them the way a
## child would: read the instruction, tap the matching card.
func _step4_target() -> String:
	var text: String = _collect_text(_screen)
	# Both parts print "... the word 'x' ..." in their instruction line.
	var marker: String = "word '"
	var at: int = text.find(marker)
	if at < 0:
		return ""
	var start: int = at + marker.length()
	var end: int = text.find("'", start)
	if end > start:
		return text.substr(start, end - start).to_lower()
	return ""


## Presses a navigation control while a return host intercepts the router, so the real
## request is recorded without replacing this harness scene. Returns the requested path.
func _capture_navigation(button: Button) -> String:
	var captured: Array[String] = []
	SceneRouter.set_return_host(self, func(path: String) -> void: captured.append(path))
	button.pressed.emit()
	SceneRouter.clear_return_host(self)
	return captured[0] if not captured.is_empty() else ""


## Answers the rest of the Daily table correctly, exactly as a child would: read the
## instruction, tap the matching card, press NEXT.
func _run_daily_to_end() -> void:
	for attempt: int in 40:
		if _collect_text(_screen).contains("Daily Task Complete!"):
			return
		var start: Button = _find_button_text(_screen, "START")
		if start != null:
			start.pressed.emit()
			await _frames(3)
			continue
		var next: Button = _find_button_text(_screen, "NEXT")
		if next != null:
			next.pressed.emit()
			await _frames(3)
			continue
		var index: int = int(_screen.get("_daily_index"))
		var answer: String = _daily_answer(index)
		var pressed: bool = false
		for button: Button in _answer_buttons():
			if button.text.strip_edges().to_lower().replace(".", "") == answer:
				button.pressed.emit()
				pressed = true
				break
		if not pressed:
			push_warning("test: no answer card could satisfy Daily item %d" % index)
			return
		await _frames(3)
	push_warning("test: the Daily table did not finish within 40 steps")
