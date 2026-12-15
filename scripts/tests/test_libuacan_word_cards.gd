extends Node
## Headless regression checks for SESSION 7 LIBUACAN / Activity 1 - LEARN:
## Cold Spring Word Cards (Phase 2 simplified interaction).
##
## Verifies: the exact 20 learn_card items; ONE tap target per word card (the
## whole card button, with a mouse-ignore speaker chip drawn inside it — no
## separate speaker buttons anywhere); tap-to-hear in ONE consistent female
## voice (Zira simulate-bank recordings for all five words — stream identity
## is asserted against the simulate bank and against NOT-Joanna for "the");
## preview-on-tap without moving the item counter; NEXT-only counter
## progression; no tutorial visual of any kind on any card; the
## audio-free recognition round (chips hidden, every target occurrence a
## plain black blank, wrong tap preserves the blank and retries, correct tap
## fills the blank green with praise, holds a moment, then advances by
## itself); HEAR THE WORDS AGAIN playing audio only in place (no navigation,
## no state/counter/feedback changes, blank untouched); completion; PRACTICE AGAIN
## reset; and that the learning record lands on libuacan_cold_spring step1
## through GameState without stars, without completing the mission (School
## stays locked) and without touching other locations' records.

const SCREEN_SCENE: String = "res://scenes/ui/LibuacanWordCards.tscn"
const TOTAL: int = 20

## Display order of the five cards, matching the reference (three over two).
const TARGET_WORDS: Array[String] = ["the", "and", "was", "said", "we"]

## The exact supplied learning sequence: word and example sentence, in order.
const EXPECTED: Array = [
	{"word": "the", "sentence": "The spring is beautiful."},
	{"word": "we", "sentence": "We visit the spring."},
	{"word": "was", "sentence": "The water was clear."},
	{"word": "and", "sentence": "We walked and looked around."},
	{"word": "said", "sentence": "Mother said, Be careful."},
	{"word": "we", "sentence": "We enjoy the view."},
	{"word": "the", "sentence": "The water looks blue."},
	{"word": "and", "sentence": "Trees and flowers grow nearby."},
	{"word": "said", "sentence": "The visitor said hello."},
	{"word": "was", "sentence": "The path was clean."},
	{"word": "the", "sentence": "The cottages are beautiful."},
	{"word": "we", "sentence": "We walk on the path."},
	{"word": "said", "sentence": "The guide said, Follow me."},
	{"word": "and", "sentence": "We saw trees and flowers."},
	{"word": "was", "sentence": "The spring was peaceful."},
	{"word": "we", "sentence": "We keep the place clean."},
	{"word": "the", "sentence": "The rocks are near the water."},
	{"word": "and", "sentence": "We read and learn."},
	{"word": "was", "sentence": "The day was sunny."},
	{"word": "said", "sentence": "The guide said, Welcome!"},
]

var _errors: Array[String] = []


func _ready() -> void:
	# Exercise the shipping sequential unlock rule, not the dev review bypass.
	ActivityReviewMode.set_test_override(false)
	LibuacanWordCards.suppress_navigation = true
	GameState.reset_progress()
	GameState.set_profile("Tester", "boy")
	await get_tree().process_frame

	_test_route_wiring()
	await _test_content_and_header()
	await _test_learning_audio_flow()
	await _test_recognition_and_completion()
	await _test_replay_reset()
	await _test_responsive()

	LibuacanWordCards.suppress_navigation = false
	ActivityReviewMode.clear_test_override()
	if _errors.is_empty():
		print("RESULT: PASS - Libuacan Word Cards deliver the exact 20 items, one female voice, whole-card taps and audio-free recognition.")
		get_tree().quit(0)
	else:
		for err: String in _errors:
			print("   FAIL %s" % err)
		print("RESULT: FAIL - %d Libuacan Word Cards error(s)." % _errors.size())
		get_tree().quit(1)


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_errors.append(msg)


func _text_of(screen: Node, node_name: String) -> String:
	var n: Node = screen.find_child(node_name, true, false)
	if n is Label:
		return (n as Label).text
	if n is Button:
		return (n as Button).text
	return ""


func _test_route_wiring() -> void:
	_check(ActivityOverlay3D.HOSTED_SCREENS.has(SCREEN_SCENE), "Libuacan Word Cards registered in HOSTED_SCREENS")
	_check(ActivityOverlay3D.SELF_NAVIGATING_SCREENS.has(SCREEN_SCENE), "Libuacan Word Cards registered in SELF_NAVIGATING_SCREENS")
	var session: Node = load("res://scenes/ui/WordTrailSession.tscn").instantiate()
	_check(session.has_method("_open_libuacan_word_cards"), "WordTrailSession has libuacan step1 route method")
	_check(str(session.get("LIBUACAN_WORD_CARDS_SCENE")) == SCREEN_SCENE, "WordTrailSession LIBUACAN_WORD_CARDS_SCENE points at the new screen")
	session.free()


func _make_screen() -> Control:
	var screen: Control = load(SCREEN_SCENE).instantiate() as Control
	add_child(screen)
	for _i: int in 5:
		await get_tree().process_frame
	return screen


func _free_screen(screen: Control) -> void:
	if screen != null and is_instance_valid(screen):
		screen.queue_free()
		for _i: int in 3:
			await get_tree().process_frame


func _click_named(screen: Node, node_name: String) -> bool:
	var button: Button = screen.find_child(node_name, true, false) as Button
	if button == null:
		return false
	button.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	return true


func _card(screen: Node, word: String) -> Button:
	return screen.find_child("WordCard_%s" % word, true, false) as Button


func _chip(screen: Node, word: String) -> Control:
	return screen.find_child("SpeakerChip_%s" % word, true, false) as Control


func _heard_star(screen: Node, word: String) -> Control:
	return screen.find_child("HeardStar_%s" % word, true, false) as Control


func _card_texts(screen: Node) -> Array[String]:
	var out: Array[String] = []
	for word: String in TARGET_WORDS:
		var card: Button = _card(screen, word)
		out.append(card.text.strip_edges().to_lower() if card != null else "<missing>")
	return out


func _sentence_text(screen: Node) -> String:
	var tokens: Node = screen.find_child("SentenceTokens", true, false)
	if tokens == null:
		return ""
	var out: String = ""
	for child: Node in tokens.get_children():
		if child is Label:
			out += (child as Label).text
	return out.strip_edges()


func _target_token_texts(screen: Node) -> Array[String]:
	var out: Array[String] = []
	var tokens: Node = screen.find_child("SentenceTokens", true, false)
	if tokens == null:
		return out
	for child: Node in tokens.get_children():
		if child is Label and str(child.name).begins_with("TargetToken"):
			var core: String = (child as Label).text.strip_edges().to_lower()
			while not core.is_empty() and not _is_letter(core.substr(0, 1)):
				core = core.substr(1)
			while not core.is_empty() and not _is_letter(core.substr(core.length() - 1, 1)):
				core = core.substr(0, core.length() - 1)
			out.append(core)
	return out


func _is_letter(character: String) -> bool:
	if character.is_empty():
		return false
	return (character >= "a" and character <= "z") or (character >= "A" and character <= "Z")


func _voice_stream() -> AudioStream:
	var am: Node = get_node_or_null("/root/AudioManager")
	if am == null:
		return null
	var player: Node = am.get_node_or_null("VoicePlayer")
	if player is AudioStreamPlayer:
		return (player as AudioStreamPlayer).stream
	return null


func _reset_player() -> void:
	GameState.reset_progress()
	GameState.set_profile("Tester", "boy")


## The 3D presentation contract: the production cold spring (pool, shader water,
## sign) and the learner's Player3D rig inside its own-world SubViewport.
func _check_spring_backdrop(screen: Node, label: String) -> void:
	var backdrop: Node = screen.find_child("LibuacanBackdrop", true, false)
	_check(backdrop is SubViewportContainer, "%s LibuacanBackdrop is a SubViewportContainer" % label)
	if backdrop is Control:
		_check((backdrop as Control).mouse_filter == Control.MOUSE_FILTER_IGNORE,
			"%s LibuacanBackdrop ignores mouse input" % label)
		_check((backdrop as Control).anchor_right == 1.0 and (backdrop as Control).anchor_bottom == 1.0,
			"%s LibuacanBackdrop is full-rect" % label)
	var viewport: SubViewport = screen.find_child("LibuacanBackdropViewport", true, false) as SubViewport
	_check(viewport != null, "%s spring viewport exists" % label)
	if viewport != null:
		_check(viewport.own_world_3d, "%s spring viewport owns its world" % label)
		_check(viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS,
			"%s spring viewport updates always (idle animation)" % label)
		_check(viewport.size.x > 0 and viewport.size.y > 0, "%s spring viewport has a render size" % label)
	_check(screen.find_child("ColdSpring", true, false) != null, "%s ColdSpring root was built" % label)
	_check(screen.find_child("SpringPool", true, false) != null, "%s spring pool exists" % label)
	_check(screen.find_child("SpringWater", true, false) != null, "%s spring water (production shader) exists" % label)
	_check(screen.find_child("LibuacanSign", true, false) != null, "%s wooden LIBUACAN sign exists" % label)
	var avatar: Node = screen.find_child("GuideAvatar", true, false)
	_check(avatar != null, "%s GuideAvatar exists" % label)
	if avatar != null:
		_check(avatar is Player3D, "%s GuideAvatar is a Player3D" % label)
		_check(str(avatar.get("skin_key")).to_lower().contains("boy"),
			"%s GuideAvatar wears the chosen (boy) skin" % label)
		_check(bool(avatar.get("control_enabled")) == false, "%s GuideAvatar has control disabled" % label)
		_check(bool(avatar.get("face_movement")) == false, "%s GuideAvatar has face_movement disabled" % label)
		_check(bool(avatar.get("simulate_physics")) == false, "%s GuideAvatar has physics simulated off" % label)
		if viewport != null:
			_check(avatar.get_viewport() == viewport, "%s GuideAvatar lives inside the spring viewport" % label)
	_check(screen.find_child("GuideFlank", true, false) != null, "%s GuideFlank reserve exists" % label)


func _test_content_and_header() -> void:
	_reset_player()
	var screen: Control = await _make_screen()

	# Header: session ribbon, step, title, prefixed progress with bar.
	_check(_text_of(screen, "SessionLabel") == "SESSION 7: LIBUACAN", "header shows SESSION 7: LIBUACAN")
	_check(_text_of(screen, "StepLabel").find("STEP 1") != -1, "header shows STEP 1")
	_check(_text_of(screen, "TitleLabel") == "Cold Spring Word Cards", "header shows Cold Spring Word Cards")
	_check(_text_of(screen, "ProgressLabel") == "LEARN 1 / 20", "progress starts at LEARN 1 / 20")
	_check(screen.find_child("ProgressBar", true, false) is ProgressBar, "progress bar exists")

	# Guidance lines: exact simplified wording in all three places.
	_check(_text_of(screen, "BoardPrompt") == "Tap a word card to hear it.", "prompt says Tap a word card to hear it.")
	_check(_text_of(screen, "SentenceCaption") == "READ THE EXAMPLE SENTENCE", "caption heading is READ THE EXAMPLE SENTENCE")
	_check(_text_of(screen, "FooterGuidance") == "Press NEXT when you are ready.", "footer guidance says Press NEXT when you are ready.")

	# All seven short instructions + the exact challenge text, fully on screen.
	for i: int in 7:
		_check(screen.find_child("InstructionText%d" % (i + 1), true, false) != null,
			"instruction %d is shown" % (i + 1))
	_check(_text_of(screen, "InstructionText6").find("no sound") != -1,
		"instruction 6 promises the silent round")
	_check(_text_of(screen, "ChallengeText") == "Can you recognize the five words without audio help?",
		"challenge text is shown exactly")

	# Five reference cards in order; ONE control each: the card button itself,
	# with a mouse-ignore speaker chip drawn inside — no speaker buttons.
	_check(_card_texts(screen) == TARGET_WORDS, "five cards are the/and/was/said/we in order")
	for word: String in TARGET_WORDS:
		_check(screen.find_child("SpeakerButton_%s" % word, true, false) == null,
			"no separate speaker button for '%s'" % word)
		var chip: Control = _chip(screen, word)
		_check(chip != null, "speaker chip for '%s' exists" % word)
		if chip != null:
			_check(not (chip is Button), "speaker chip for '%s' is not a button" % word)
			_check(chip.mouse_filter == Control.MOUSE_FILTER_IGNORE,
				"speaker chip for '%s' ignores mouse (card tap owns the area)" % word)
			_check(chip.visible, "speaker chip for '%s' is visible while learning" % word)
			_check(chip.get_parent() == _card(screen, word),
				"speaker chip for '%s' lives inside its card" % word)
		var star: Control = _heard_star(screen, word)
		_check(star != null and not star.visible, "heard star for '%s' starts hidden" % word)

	# No tutorial visual anywhere: THE looks exactly like the other cards.
	_check(screen.find_child("TutorialDemo", true, false) == null, "no tutorial demo on fresh open")
	_check(screen.find_child("TutorialGlow", true, false) == null, "no tutorial glow on fresh open")
	_check(screen.find_child("TutorialTapDot", true, false) == null, "no white tutorial circle on THE")

	# One consistent female voice: every word has a Zira simulate-bank clip.
	for word: String in TARGET_WORDS:
		_check(Session1Audio.has_simulate_word(word), "female (Zira) recording exists for '%s'" % word)
		var stream: AudioStream = Session1Audio.simulate_word_stream(word)
		_check(stream != null and stream.get_length() > 0.0, "female recording for '%s' loads with audio" % word)

	# Exact content loaded from the session data.
	var loaded: Array = screen.get("items") as Array
	_check(loaded.size() == TOTAL, "exactly 20 items loaded (got %d)" % loaded.size())
	for i: int in mini(loaded.size(), TOTAL):
		var item: Dictionary = loaded[i] as Dictionary
		var exp: Dictionary = EXPECTED[i] as Dictionary
		_check(str(item.get("word", "")) == str(exp.get("word", "")), "item %d word" % (i + 1))
		_check(str(item.get("sentence", "")) == str(exp.get("sentence", "")), "item %d sentence preserved" % (i + 1))
		_check(TARGET_WORDS.has(str(item.get("word", ""))), "item %d word is one of the five" % (i + 1))
		_check(str(item.get("sentence", "")).to_lower().contains(str(exp.get("word", ""))),
			"item %d sentence contains its word" % (i + 1))

	# Sentence prominence locks: large sentence type + substantial panel.
	var token0: Label = screen.find_child("TargetToken0", true, false) as Label
	if token0 == null:
		token0 = screen.find_child("Token0", true, false) as Label
	_check(token0 != null and token0.get_theme_font_size("font_size") >= 38,
		"sentence tokens are large (38px desktop)")
	var sentence_panel: Control = screen.find_child("SentencePanel", true, false) as Control
	_check(sentence_panel != null and sentence_panel.custom_minimum_size.y >= 104.0,
		"sentence panel has substantial minimum height")

	# Item 1 on screen silently; layout fits the design size without scrolling.
	_check(str(screen.get("phase")) == "learn", "starts in the learning phase")
	_check(int(screen.get("item_index")) == 0, "starts at item 1")
	_check(str(screen.get("last_audio_request")) == "", "no auto-audio on load")
	_check(_sentence_text(screen) == "The spring is beautiful.", "item 1 sentence displayed")
	_check(_target_token_texts(screen) == ["the"], "item 1 highlights exactly 'the'")
	_check(_text_of(screen, "NextButton") == "NEXT", "NEXT is offered first")
	_check(bool((screen.get("layout_metrics") as Dictionary).get("fits", false)),
		"learning screen fits 1280x720 without scrolling")
	_check_spring_backdrop(screen, "learn:")
	await _free_screen(screen)


func _test_learning_audio_flow() -> void:
	_reset_player()
	var screen: Control = await _make_screen()

	# Tapping the current card speaks it in the Zira voice (same speaker as
	# every other word); no tutorial visual exists before or after.
	await _click_named(screen, "WordCard_the")
	_check(screen.find_child("TutorialDemo", true, false) == null, "no tutorial demo after tap")
	_check(screen.find_child("TutorialTapDot", true, false) == null, "no white circle after tap")
	_check(int(screen.get("word_card_press_count")) == 1, "card tap counted")
	_check(str(screen.get("last_audio_request")) == "the", "card tap speaks 'the'")
	_check(bool(screen.get("last_audio_ok")), "'the' plays (Zira recording)")
	_check(_voice_stream() == Session1Audio.simulate_word_stream("the"),
		"'the' voice stream is the Zira simulate clip")
	_check(_voice_stream() != Session1Audio.word_stream("the"),
		"'the' does NOT use the Joanna recording")
	_check(int(screen.get("item_index")) == 0, "card tap does not advance the item")
	_check(_heard_star(screen, "the").visible, "heard star appears on 'the' after speaking")
	_check(_sentence_text(screen) == "The spring is beautiful.", "card tap keeps item 1 sentence")

	# Every other card speaks its own word in the SAME voice (stream identity),
	# previews one of its sentences, and never moves the counter.
	for word: String in ["we", "was", "and", "said"]:
		await _click_named(screen, "WordCard_%s" % word)
		_check(str(screen.get("last_audio_request")) == word, "card tap speaks '%s'" % word)
		_check(bool(screen.get("last_audio_ok")), "'%s' plays (Zira recording)" % word)
		_check(_voice_stream() == Session1Audio.simulate_word_stream(word),
			"'%s' voice stream is its Zira simulate clip" % word)
		_check(int(screen.get("item_index")) == 0, "'%s' tap does not advance the item" % word)
	_check(_text_of(screen, "ProgressLabel") == "LEARN 1 / 20", "previews never move progress")
	_check(_sentence_text(screen) == "Mother said, Be careful.", "said card previews a said sentence")
	_check(_heard_star(screen, "said").visible, "heard star appears on 'said'")

	# Rapid repeated taps restart the same single voice player, never overlap:
	# the Voice bus still holds exactly the last word's Zira stream.
	await _click_named(screen, "WordCard_we")
	await _click_named(screen, "WordCard_the")
	_check(_voice_stream() == Session1Audio.simulate_word_stream("the"),
		"rapid taps leave one voice: the last tapped word")

	# NEXT clears the preview, stops audio, advances exactly one item, and the
	# tutorial never comes back.
	await _click_named(screen, "NextButton")
	_check(int(screen.get("next_press_count")) == 1, "NEXT counted once")
	_check(int(screen.get("item_index")) == 1, "NEXT advances to item 2")
	_check(int(screen.get("preview_index")) == -1, "NEXT clears the preview")
	_check(str(screen.get("last_audio_request")) == "", "NEXT stops audio and does not auto-speak")
	_check(screen.find_child("TutorialDemo", true, false) == null, "tutorial never repeats after NEXT")
	_check(_sentence_text(screen) == "We visit the spring.", "item 2 sentence displayed")
	# (tutorial absence after NEXT is covered by the demo-null checks above)
	_check(_target_token_texts(screen) == ["we"], "item 2 highlights 'we'")
	_check(_text_of(screen, "ProgressLabel") == "LEARN 2 / 20", "progress reads LEARN 2 / 20")
	_check((screen.find_child("PreviousButton", true, false) as Button).visible,
		"PREVIOUS appears once past item 1")

	# PREVIOUS returns to item 1 and then hides (no dead button at the start).
	await _click_named(screen, "PreviousButton")
	_check(int(screen.get("item_index")) == 0, "PREVIOUS returns to item 1")
	_check(not (screen.find_child("PreviousButton", true, false) as Button).visible,
		"PREVIOUS hides at item 1")

	# Walk the whole learning sequence: every word/sentence/highlight matches.
	for expected_index: int in range(1, TOTAL):
		await _click_named(screen, "NextButton")
		var exp: Dictionary = EXPECTED[expected_index] as Dictionary
		_check(int(screen.get("item_index")) == expected_index, "advanced to item %d" % (expected_index + 1))
		_check(str(screen.call("current_target_word")) == str(exp.get("word", "")),
			"item %d target word" % (expected_index + 1))
		_check(_sentence_text(screen) == str(exp.get("sentence", "")), "item %d sentence" % (expected_index + 1))
		# Every highlighted token is the target (item 17's sentence uses "the" twice).
		var highlights: Array[String] = _target_token_texts(screen)
		var highlight_ok: bool = not highlights.is_empty()
		for token_word: String in highlights:
			highlight_ok = highlight_ok and token_word == str(exp.get("word", ""))
		_check(highlight_ok, "item %d highlight" % (expected_index + 1))
		_check(_text_of(screen, "ProgressLabel") == "LEARN %d / 20" % (expected_index + 1),
			"item %d progress" % (expected_index + 1))
	_check(_text_of(screen, "NextButton") == "FIND THE WORDS", "item 20 NEXT offers the finding round")
	_check(bool(screen.get("completed")) == false, "not complete before the recognition round")
	await _free_screen(screen)


func _wrong_word_for(target: String) -> String:
	for word: String in TARGET_WORDS:
		if word != target:
			return word
	return ""


func _enter_recognition_now(screen: Control) -> void:
	for step_index: int in TOTAL:
		await _click_named(screen, "NextButton")


## Waits (by frames, not wall-clock) until the praise hold has cleared.
func _await_hold_clear(screen: Control) -> void:
	var guard: int = 0
	while bool(screen.get("_correct_hold_pending")) and guard < 20000:
		guard += 1
		await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame


## Taps the correct recognition card and waits out the praise hold.
func _tap_correct_and_settle(screen: Control) -> void:
	await _click_named(screen, "WordCard_%s" % str(screen.call("current_target_word")))
	await _await_hold_clear(screen)


func _test_recognition_and_completion() -> void:
	_reset_player()
	# Earlier locations must survive a Libuacan LEARN run untouched.
	GameState.record_word_trail_step("farm", "step1", 20, 20, [])
	GameState.record_word_trail_step("gymnasium", "step1", 20, 20, [])
	var stars_before: int = GameState.stars

	var screen: Control = await _make_screen()
	screen.set("correct_hold_seconds", 0.05)
	await _enter_recognition_now(screen)

	# Entering recognition: phase flips, chips vanish, every target is blanked,
	# prompt/guidance swap to the finding rules, and the learning record is
	# already preserved.
	_check(str(screen.get("phase")) == "recognize", "item 20 NEXT enters the recognition round")
	_check(bool(screen.call("is_recognition_phase")), "is_recognition_phase() reports the round")
	_check(int(screen.get("recognition_index")) == 0, "recognition starts at its item 1")
	_check(str(screen.get("last_audio_request")) == "", "no audio is requested in recognition")
	for word: String in TARGET_WORDS:
		_check(screen.find_child("SpeakerButton_%s" % word, true, false) == null,
			"no speaker button for '%s' in recognition" % word)
		var chip: Control = _chip(screen, word)
		_check(chip != null and not chip.visible, "speaker chip for '%s' is hidden in recognition" % word)
	_check(_text_of(screen, "BoardPrompt") == "Find the missing word! Read the sentence and tap the correct word.",
		"recognition prompt is exact")
	_check(_text_of(screen, "FooterGuidance") == "Read the sentence. Tap the missing word!",
		"recognition guidance is exact")
	_check(not (screen.find_child("SentenceCaption", true, false) as Label).visible,
		"sentence caption hides in recognition")
	_check(screen.find_child("BlankToken0", true, false) != null, "first recognition sentence blanks its target")
	_check(_sentence_text(screen) == "_____ spring is beautiful.", "plain blank replaces the target word")
	var blank0: Label = screen.find_child("BlankToken0", true, false) as Label
	_check(blank0 != null and not blank0.has_theme_stylebox_override("normal"),
		"plain blank has no decorative stylebox container")
	_check(blank0 != null and blank0.custom_minimum_size == Vector2.ZERO,
		"plain blank has no artificial minimum size")
	_check(_text_of(screen, "ProgressLabel") == "FIND 1 / 20", "recognition progress reads FIND 1 / 20")
	_check(not (screen.find_child("NextButton", true, false) as Button).visible,
		"no NEXT button in recognition (correct taps advance)")
	_check((screen.find_child("ListenAgainButton", true, false) as Button).visible,
		"HEAR THE WORDS AGAIN is offered in recognition")
	_check(_text_of(screen, "ListenAgainButton") == "HEAR THE WORDS AGAIN",
		"listen-again button promises hearing the words again")
	_check(_text_of(screen, "TitleLabel") == "Find the Missing Word!",
		"header subtitle switches to the finding round")
	_check(_text_of(screen, "InstructionText1") == "Read the sentence.", "recognition instructions swap in")
	_check(GameState.word_trail_step_completed("libuacan_cold_spring", "step1"),
		"learning record is preserved the moment recognition begins")
	_check_spring_backdrop(screen, "recognize:")

	# Even a programmatic speak attempt cannot make sound in this round.
	screen.call("_speak_word", "the")
	_check(str(screen.get("last_audio_request")) == "", "speak guard blocks audio in recognition")
	_check(str(screen.get("feedback_kind")) == "", "speak guard alone sets no feedback")

	# Wrong answer: the plain blank is preserved, exact retry text shows, the
	# item stays, no audio is requested.
	var first_target: String = str(screen.call("current_target_word"))
	var wrong: String = _wrong_word_for(first_target)
	await _click_named(screen, "WordCard_%s" % wrong)
	_check(int(screen.get("recognition_press_count")) == 1, "recognition tap counted")
	_check(bool(screen.get("last_answer_correct")) == false, "wrong tap is reported wrong")
	_check(str(screen.get("last_answer_word")) == wrong, "wrong tap records the tapped word")
	_check(int(screen.get("recognition_index")) == 0, "wrong tap stays on the item")
	_check(int(screen.get("recognition_mistakes")) == 1, "wrong tap counts one mistake")
	_check(_text_of(screen, "RecognitionFeedback") == "Try again! You can do it!", "wrong feedback text is exact")
	_check(_sentence_text(screen) == "_____ spring is beautiful.",
		"wrong tap preserves the plain blank (got '%s')" % _sentence_text(screen))
	_check(str(screen.get("last_audio_request")) == "", "wrong tap requests no audio")

	# Correct answer: blank fills with the real word, exact praise shows, the
	# round holds a moment (further taps ignored), then advances by itself.
	await _click_named(screen, "WordCard_%s" % first_target)
	_check(bool(screen.get("last_answer_correct")), "correct tap is reported correct")
	_check(bool(screen.get("_correct_hold_pending")), "correct tap starts the praise hold")
	_check(int(screen.get("recognition_index")) == 0, "hold keeps the completed item on screen")
	_check(_text_of(screen, "RecognitionFeedback") == "Great job! That's correct!", "correct feedback text is exact")
	_check(_sentence_text(screen) == "The spring is beautiful.", "blank is filled with the real word during the hold")
	_check(str(screen.get("last_audio_request")) == "", "correct tap requests no audio")
	var presses_before_hold_tap: int = int(screen.get("recognition_press_count"))
	await _click_named(screen, "WordCard_%s" % wrong)
	_check(int(screen.get("recognition_press_count")) == presses_before_hold_tap,
		"taps during the praise hold are ignored")
	await _await_hold_clear(screen)
	_check(int(screen.get("recognition_index")) == 1, "hold ends and advances by itself")
	_check(bool(screen.get("_correct_hold_pending")) == false, "hold flag clears after advancing")
	_check(_text_of(screen, "RecognitionFeedback") == "", "no stale praise on the next blank")

	# HEAR THE WORDS AGAIN: audio ONLY, in place. Phase, index, blank, feedback,
	# counters and save are all untouched; only the target word is spoken.
	var attempts_before_hear: int = int((GameState.word_trail_step("libuacan_cold_spring", "step1") as Dictionary).get("attempts", 0))
	await _click_named(screen, "ListenAgainButton")
	_check(str(screen.get("phase")) == "recognize", "HEAR stays in recognition (no navigation)")
	_check(int(screen.get("recognition_index")) == 1, "HEAR does not move the recognition index")
	_check(str(screen.get("last_audio_request")) == "we", "HEAR speaks the sought word")
	_check(bool(screen.get("last_audio_ok")) == true, "HEAR uses the female recording")
	_check(_voice_stream() == Session1Audio.simulate_word_stream("we"),
		"HEAR stream is the Zira simulate clip for the target word")
	_check(_sentence_text(screen) == "_____ visit the spring.", "HEAR leaves the blank plain and empty")
	_check(_text_of(screen, "RecognitionFeedback") == "", "HEAR sets no feedback")
	_check(int(screen.get("recognition_correct")) == 1 and int(screen.get("recognition_mistakes")) == 1,
		"HEAR does not change answer counters")
	await _click_named(screen, "ListenAgainButton")
	_check(int(screen.get("listen_again_press_count")) == 2, "HEAR is repeatable")
	_check(int(screen.get("recognition_index")) == 1, "repeated HEAR still does not move the question")
	# After a wrong tap, HEAR preserves the wrong feedback/card state too.
	await _click_named(screen, "WordCard_and")
	_check(_text_of(screen, "RecognitionFeedback") == "Try again! You can do it!", "wrong feedback before HEAR")
	await _click_named(screen, "ListenAgainButton")
	_check(_text_of(screen, "RecognitionFeedback") == "Try again! You can do it!",
		"HEAR preserves wrong-answer feedback")
	_check(_sentence_text(screen) == "_____ visit the spring.", "HEAR preserves the plain blank after a wrong tap")
	_check(int(screen.get("recognition_mistakes")) == 2, "HEAR does not change the mistake count")
	var attempts_after_hear: int = int((GameState.word_trail_step("libuacan_cold_spring", "step1") as Dictionary).get("attempts", 0))
	_check(attempts_after_hear == attempts_before_hear, "HEAR records no attempt")

	# Item 17 blanks BOTH occurrences of "the" (no leaked answer).
	while int(screen.get("recognition_index")) < 16:
		await _tap_correct_and_settle(screen)
	_check(_sentence_text(screen) == "_____ rocks are near _____ water.",
		"item 17 blanks every occurrence of the target (got '%s')" % _sentence_text(screen))

	# Finish the remaining blanks correctly; each must be its item's word.
	while int(screen.get("recognition_index")) < TOTAL - 1:
		await _tap_correct_and_settle(screen)
	_check(bool(screen.get("completed")) == false, "not complete before the last correct tap")
	await _tap_correct_and_settle(screen)

	# Completion screen and save integrity.
	_check(bool(screen.get("completed")), "last correct tap completes the activity")
	_check(screen.find_child("CompletionPanel", true, false) != null, "completion panel is shown")
	_check(_text_of(screen, "CompletionTitle").find("Great Job") != -1, "completion title")
	_check(_text_of(screen, "CompletionScore") == "20 / 20 ITEMS", "completion shows 20 / 20 ITEMS")
	for word: String in TARGET_WORDS:
		_check(screen.find_child("CompletionChip_%s" % word, true, false) != null,
			"completion chip '%s' exists" % word)
	_check(screen.find_child("PracticeAgainButton", true, false) != null, "PRACTICE AGAIN exists")
	_check(screen.find_child("BackToLibuacanButton", true, false) != null, "BACK TO LIBUACAN exists")

	_check(GameState.word_trail_step_completed("libuacan_cold_spring", "step1"), "libuacan step1 recorded")
	var rec: Dictionary = GameState.word_trail_step("libuacan_cold_spring", "step1")
	_check(int(rec.get("correct", 0)) == 20, "libuacan step1 stored correct is 20")
	_check(int(rec.get("total", 0)) == 20, "libuacan step1 stored total is 20")
	_check(int(rec.get("attempts", 0)) >= 1, "libuacan step1 attempts recorded")
	_check((rec.get("missed", []) as Array).is_empty(), "LEARN records no missed words")
	_check(GameState.stars == stars_before, "LEARN awards no stars")
	_check(not GameState.is_mission_completed("libuacan_cold_spring"), "LEARN does not complete Libuacan")
	_check(not GameState.is_location_unlocked("school"), "LEARN does not unlock School")
	var farm1: Dictionary = GameState.word_trail_step("farm", "step1")
	_check(int(farm1.get("correct", 0)) == 20 and int(farm1.get("total", 0)) == 20, "Farm LEARN record untouched")
	var gym1: Dictionary = GameState.word_trail_step("gymnasium", "step1")
	_check(int(gym1.get("correct", 0)) == 20 and int(gym1.get("total", 0)) == 20, "Gym LEARN record untouched")

	# Back navigation is suppressed in tests: counters move, the screen survives.
	var home_before: int = int(screen.get("home_press_count"))
	await _click_named(screen, "BackToLibuacanButton")
	_check(int(screen.get("home_press_count")) == home_before + 1, "BACK TO LIBUACAN counted under suppression")
	_check(is_instance_valid(screen) and screen.find_child("CompletionPanel", true, false) != null,
		"suppressed navigation keeps the screen in the tree")
	await _free_screen(screen)


func _test_replay_reset() -> void:
	_reset_player()
	var screen: Control = await _make_screen()
	screen.set("correct_hold_seconds", 0.05)
	await _enter_recognition_now(screen)
	while int(screen.get("recognition_index")) < TOTAL - 1:
		await _tap_correct_and_settle(screen)
	await _tap_correct_and_settle(screen)
	_check(bool(screen.get("completed")), "first run completes")
	var rec1: Dictionary = GameState.word_trail_step("libuacan_cold_spring", "step1")
	var attempts1: int = int(rec1.get("attempts", 0))

	await _click_named(screen, "PracticeAgainButton")
	_check(bool(screen.get("completed")) == false, "replay clears completion")
	_check(str(screen.get("phase")) == "learn", "replay returns to the learning phase")
	_check(int(screen.get("item_index")) == 0, "replay resets to item 1")
	_check(int(screen.get("recognition_mistakes")) == 0, "replay resets recognition mistakes")
	_check(_sentence_text(screen) == "The spring is beautiful.", "replay shows item 1 sentence")
	_check(screen.find_child("TutorialDemo", true, false) == null, "no tutorial visual on replay")
	_check(screen.find_child("TutorialTapDot", true, false) == null, "no white circle on replay")
	_check(not _heard_star(screen, "the").visible, "heard stars reset on replay")

	await _enter_recognition_now(screen)
	while int(screen.get("recognition_index")) < TOTAL - 1:
		await _tap_correct_and_settle(screen)
	await _tap_correct_and_settle(screen)
	_check(bool(screen.get("completed")), "replay run completes again")
	var rec2: Dictionary = GameState.word_trail_step("libuacan_cold_spring", "step1")
	_check(int(rec2.get("correct", 0)) == 20, "best stored score stays 20 after replay")
	_check(int(rec2.get("attempts", 0)) >= attempts1 + 1, "replay increments stored attempts")
	await _free_screen(screen)


func _test_responsive() -> void:
	var resolutions: Array[Vector2] = [Vector2(1280, 720), Vector2(1024, 600), Vector2(960, 540), Vector2(854, 480), Vector2(800, 600), Vector2(720, 1280)]
	for res: Vector2 in resolutions:
		get_viewport().content_scale_size = Vector2i(int(res.x), int(res.y))
		await get_tree().process_frame
		await get_tree().process_frame
		_reset_player()
		var screen: Control = await _make_screen()
		for node_name: String in ["StepLabel", "TitleLabel", "ProgressLabel", "ProgressBar", "HomeButton",
				"InstructionText1", "ChallengeText", "WordCard_the", "SpeakerChip_the", "SpeakerIcon_the",
				"SentenceTokens", "NextButton", "PreviousButton", "FooterGuidance", "GuideFlank",
				"LibuacanBackdrop", "GuideAvatar", "ColdSpring", "SpringWater"]:
			_check(screen.find_child(node_name, true, false) != null,
				"%dx%d: %s exists while learning" % [int(res.x), int(res.y), node_name])
		_check(_card_texts(screen) == TARGET_WORDS,
			"%dx%d: all five reference cards are shown" % [int(res.x), int(res.y)])
		# One build-once 3D backdrop: rebuilds must never duplicate the spring.
		var spring_count: int = 0
		for node: Node in screen.find_children("*", "Node3D", true, false):
			if str(node.name) == "ColdSpring":
				spring_count += 1
		_check(spring_count == 1,
			"%dx%d: exactly one ColdSpring presentation is built" % [int(res.x), int(res.y)])
		_check(screen.find_children("*", "SubViewportContainer", true, false).size() == 1,
			"%dx%d: exactly one presentation SubViewportContainer" % [int(res.x), int(res.y)])
		var card: Button = _card(screen, "the")
		if card != null:
			_check(card.custom_minimum_size.y >= 88.0,
				"%dx%d: word card itself meets the 88px touch target" % [int(res.x), int(res.y)])
			_check(card.custom_minimum_size.x >= 88.0,
				"%dx%d: word card width meets the 88px touch target" % [int(res.x), int(res.y)])
		var chip: Control = _chip(screen, "the")
		if chip != null:
			_check(chip.mouse_filter == Control.MOUSE_FILTER_IGNORE,
				"%dx%d: speaker chip never steals the card tap" % [int(res.x), int(res.y)])
		var next_button: Button = screen.find_child("NextButton", true, false) as Button
		if next_button != null:
			_check(next_button.custom_minimum_size.y >= 88.0,
				"%dx%d: NEXT meets the 88px touch target" % [int(res.x), int(res.y)])
		if res == Vector2(1280, 720):
			_check(bool((screen.get("layout_metrics") as Dictionary).get("fits", false)),
				"1280x720: learning screen fits without scrolling")
		await _free_screen(screen)
	get_viewport().content_scale_size = Vector2i(1280, 720)
