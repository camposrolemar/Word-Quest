extends Node
## Headless regression checks for GYM / Activity 3 - SIMULATE: Kind Words Challenge.
##
## Verifies the exact client 20 fill_blank items (sentences, choice order, answer key
## and the girl's clue lines), the conversation bubbles, one-tap answering with locked
## choices, one star per correct item only, the disabled NEXT gate (NEXT -> FINISH on
## item 20), autoplay + speaker replay + completed-sentence audio requests, completion
## recording gymnasium step3 ONLY (no session attempt, no stars, no unlocks), replay
## reset, the real 3D gym presentation, and responsive layout at four sizes. Headless
## TTS is unavailable, so speech is asserted via last_audio_request.

const SCREEN_SCENE: String = "res://scenes/ui/GymKindWords.tscn"
const TOTAL: int = 20

const TARGET_WORDS: Array[String] = ["her", "she", "said", "thank", "you"]

## The exact supplied sequence: sentence, choices in order, answer, girl clue, and the
## completed sentence shown/spoken after answering (sentence-initial answers capitalized).
const EXPECTED: Array = [
	{"sentence": "Give the basketball to ___.", "choices": ["she", "her", "you"], "answer": "her", "girl_line": "Mia is waving for the ball.", "completed": "Give the basketball to her."},
	{"sentence": "___ is my teammate.", "choices": ["said", "she", "thank"], "answer": "she", "girl_line": "Who is your partner today?", "completed": "She is my teammate."},
	{"sentence": "He ___, \"Good job!\"", "choices": ["you", "her", "said"], "answer": "said", "girl_line": "Coach saw your shot.", "completed": "He said, \"Good job!\""},
	{"sentence": "I want to ___ you for helping.", "choices": ["thank", "she", "her"], "answer": "thank", "girl_line": "I can carry the balls.", "completed": "I want to thank you for helping."},
	{"sentence": "Can ___ pass the ball?", "choices": ["said", "you", "thank"], "answer": "you", "girl_line": "Let us start the game.", "completed": "Can you pass the ball?"},
	{"sentence": "___ is running fast.", "choices": ["her", "you", "she"], "answer": "she", "girl_line": "Joy is ahead of everyone!", "completed": "She is running fast."},
	{"sentence": "The coach gave ___ a medal.", "choices": ["thank", "her", "said"], "answer": "her", "girl_line": "Joy ran the fastest today.", "completed": "The coach gave her a medal."},
	{"sentence": "Are ___ ready to play?", "choices": ["you", "she", "her"], "answer": "you", "girl_line": "The game starts in a minute.", "completed": "Are you ready to play?"},
	{"sentence": "Mia ___, \"Let's practice!\"", "choices": ["she", "thank", "said"], "answer": "said", "girl_line": "Mia is calling everyone over.", "completed": "Mia said, \"Let's practice!\""},
	{"sentence": "I ___ you for sharing.", "choices": ["her", "thank", "you"], "answer": "thank", "girl_line": "Here is an extra ball.", "completed": "I thank you for sharing."},
	{"sentence": "Please give the ball to ___.", "choices": ["said", "she", "her"], "answer": "her", "girl_line": "Ana is waiting by the hoop.", "completed": "Please give the ball to her."},
	{"sentence": "___ is kind to her friends.", "choices": ["she", "thank", "you"], "answer": "she", "girl_line": "Our captain shares snacks with us.", "completed": "She is kind to her friends."},
	{"sentence": "May ___ join our team?", "choices": ["her", "said", "you"], "answer": "you", "girl_line": "I want to join a team.", "completed": "May you join our team?"},
	{"sentence": "We should ___ the coach.", "choices": ["you", "she", "thank"], "answer": "thank", "girl_line": "Coach taught us all day.", "completed": "We should thank the coach."},
	{"sentence": "Ana ___, \"I can do it!\"", "choices": ["said", "her", "thank"], "answer": "said", "girl_line": "Ana looks ready for the jump.", "completed": "Ana said, \"I can do it!\""},
	{"sentence": "___ is helping her friend.", "choices": ["you", "she", "said"], "answer": "she", "girl_line": "Liza is tying a shoelace for Ben.", "completed": "She is helping her friend."},
	{"sentence": "The teacher called ___.", "choices": ["her", "thank", "she"], "answer": "her", "girl_line": "Mia is standing by the door.", "completed": "The teacher called her."},
	{"sentence": "Did ___ hear the whistle?", "choices": ["said", "you", "her"], "answer": "you", "girl_line": "The whistle was very loud.", "completed": "Did you hear the whistle?"},
	{"sentence": "I want to ___ my teammate.", "choices": ["thank", "said", "she"], "answer": "thank", "girl_line": "Ben passed the ball to me.", "completed": "I want to thank my teammate."},
	{"sentence": "Ben ___, \"We won!\"", "choices": ["her", "said", "you"], "answer": "said", "girl_line": "The game is over now!", "completed": "Ben said, \"We won!\""},
]

var _errors: Array[String] = []


func _ready() -> void:
	ActivityReviewMode.set_test_override(false)
	GymKindWords.suppress_navigation = true
	GameState.reset_progress()
	GameState.set_profile("Tester", "boy")
	await get_tree().process_frame

	_test_route_wiring()
	await _test_content_and_play()
	await _test_replay_reset()
	await _test_responsive()

	GymKindWords.suppress_navigation = false
	ActivityReviewMode.clear_test_override()
	if _errors.is_empty():
		print("RESULT: PASS - Gym Kind Words Challenge delivers the exact 20 items with locked one-tap scoring.")
		get_tree().quit(0)
	else:
		for err: String in _errors:
			print("   FAIL %s" % err)
		print("RESULT: FAIL - %d Gym Kind Words Challenge error(s)." % _errors.size())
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
	_check(ActivityOverlay3D.HOSTED_SCREENS.has(SCREEN_SCENE), "Kind Words Challenge registered in HOSTED_SCREENS")
	_check(ActivityOverlay3D.SELF_NAVIGATING_SCREENS.has(SCREEN_SCENE), "Kind Words Challenge registered in SELF_NAVIGATING_SCREENS")
	var session: Node = load("res://scenes/ui/WordTrailSession.tscn").instantiate()
	_check(session.has_method("_open_gym_kind_words"), "WordTrailSession has gymnasium step3 route method")
	_check(str(session.get("GYM_KIND_WORDS_SCENE")) == SCREEN_SCENE, "WordTrailSession GYM_KIND_WORDS_SCENE points at the new screen")
	session.free()


func _make_screen() -> Control:
	var screen: Control = load(SCREEN_SCENE).instantiate() as Control
	add_child(screen)
	for _i: int in 8:
		await get_tree().process_frame
	return screen


func _free_screen(screen: Control) -> void:
	if screen != null and is_instance_valid(screen):
		screen.queue_free()
		for _i: int in 3:
			await get_tree().process_frame


func _settle(frames: int = 2) -> void:
	for _i: int in frames:
		await get_tree().process_frame


func _click_named(screen: Node, node_name: String) -> bool:
	var button: Button = screen.find_child(node_name, true, false) as Button
	if button == null:
		return false
	button.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	return true


func _click_choice(screen: Node, word: String) -> bool:
	var button: Button = screen.find_child("Choice_%s" % word.strip_edges().to_lower(), true, false) as Button
	if button == null:
		return false
	button.pressed.emit()
	await get_tree().process_frame
	return true


func _choice_texts(screen: Node) -> Array[String]:
	var out: Array[String] = []
	var words: Array = screen.get("_choice_words") as Array
	for entry: Variant in words:
		out.append(str(entry))
	return out


func _boy_sentence_text(screen: Node) -> String:
	var tokens: Node = screen.find_child("BoySentenceTokens", true, false)
	if tokens == null:
		return ""
	var parts: Array[String] = []
	for child: Node in tokens.get_children():
		if child is Label:
			parts.append((child as Label).text)
	return " ".join(parts)


func _reset_player() -> void:
	GameState.reset_progress()
	GameState.set_profile("Tester", "boy")


func _check_gym_avatar(screen: Node, node_name: String, skin_fragment: String, expect_visible: bool) -> void:
	var avatar: Node = screen.find_child(node_name, true, false)
	_check(avatar != null, "%s exists" % node_name)
	if avatar == null:
		return
	_check(avatar is Player3D, "%s is a Player3D" % node_name)
	_check(str(avatar.get("skin_key")).to_lower().contains(skin_fragment),
		"%s wears the %s skin" % [node_name, skin_fragment])
	_check(bool(avatar.get("control_enabled")) == false, "%s has control disabled" % node_name)
	_check(bool(avatar.get("face_movement")) == false, "%s has face_movement disabled" % node_name)
	_check(bool(avatar.get("simulate_physics")) == false, "%s has physics simulated off" % node_name)
	_check(bool(avatar.get("analyze_gait")) == false, "%s has gait analysis off" % node_name)
	_check((avatar as Node3D).visible == expect_visible, "%s visibility is %s" % [node_name, str(expect_visible)])
	var gym_viewport: SubViewport = screen.find_child("GymBackdropViewport", true, false) as SubViewport
	_check(gym_viewport != null and avatar.get_viewport() == gym_viewport,
		"%s lives inside the gym presentation viewport" % node_name)


func _check_gym_backdrop(screen: Node, label: String) -> void:
	var backdrop: Node = screen.find_child("GymBackdrop", true, false)
	_check(backdrop is SubViewportContainer, "%s GymBackdrop is a SubViewportContainer" % label)
	if backdrop is Control:
		_check((backdrop as Control).mouse_filter == Control.MOUSE_FILTER_IGNORE,
			"%s GymBackdrop ignores mouse input" % label)
		_check((backdrop as Control).anchor_right == 1.0 and (backdrop as Control).anchor_bottom == 1.0,
			"%s GymBackdrop is full-rect" % label)
	var viewport: SubViewport = screen.find_child("GymBackdropViewport", true, false) as SubViewport
	_check(viewport != null, "%s gym viewport exists" % label)
	if viewport != null:
		_check(viewport.own_world_3d, "%s gym viewport owns its world" % label)
		_check(viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS,
			"%s gym viewport updates always (idle animation)" % label)
		_check(viewport.size.x > 0 and viewport.size.y > 0, "%s gym viewport has a render size" % label)
	_check(screen.find_child("GymInterior", true, false) != null, "%s real GymInterior was built" % label)
	_check(screen.find_child("BasketballGoalEast", true, false) != null, "%s east goal exists" % label)
	_check(screen.find_child("BasketballGoalWest", true, false) != null, "%s west goal exists" % label)


func _test_content_and_play() -> void:
	_reset_player()
	# Earlier records must survive a step3 run untouched; step3 alone awards nothing.
	GameState.record_word_trail_step("farm", "step1", 20, 20, [])
	GameState.record_word_trail_step("farm", "step2", 19, 20, ["we"])
	GameState.record_word_trail_step("gymnasium", "step1", 20, 20, [])
	var stars_before: int = GameState.stars

	var screen: Control = await _make_screen()

	# Header + instructions + bubbles are live immediately (no intro gate).
	_check(_text_of(screen, "SessionLabel") == "SESSION 5: GYM", "session ribbon shows SESSION 5: GYM")
	_check(_text_of(screen, "StepLabel").find("STEP 3") != -1, "header shows STEP 3")
	_check(_text_of(screen, "TitleLabel") == "Kind Words Challenge", "header shows the activity title")
	_check(_text_of(screen, "ScoreLabel") == "0 / 20", "score starts 0 / 20")
	_check(_text_of(screen, "ItemLabel") == "ITEM 1 OF 20", "item indicator starts ITEM 1 OF 20")
	_check(screen.find_child("InstructionsPanel", true, false) != null, "instructions panel exists")
	_check(_text_of(screen, "InstructionText1").find("Listen to the short conversation") != -1, "instruction 1 shown")
	_check(_text_of(screen, "InstructionText6").find("20 items") != -1, "instruction 6 shown")
	_check(screen.find_child("GirlSpeechBubble", true, false) != null, "girl bubble exists")
	_check(screen.find_child("BoySpeechBubble", true, false) != null, "boy bubble exists")
	_check(screen.find_child("GirlFlank", true, false) != null, "girl flank exists")
	_check(screen.find_child("BoyFlank", true, false) != null, "boy flank exists")
	_check_gym_backdrop(screen, "play:")
	_check_gym_avatar(screen, "GymGirlAvatar", "girl", true)
	_check_gym_avatar(screen, "GymBoyAvatar", "boy", true)
	_check(screen.find_child("HeldBasketball", true, false) != null, "girl holds the basketball prop")

	# Exact content loaded from the session data.
	var loaded: Array = screen.get("items") as Array
	_check(loaded.size() == TOTAL, "exactly 20 items loaded (got %d)" % loaded.size())
	for i: int in mini(loaded.size(), TOTAL):
		var item: Dictionary = loaded[i] as Dictionary
		var exp: Dictionary = EXPECTED[i] as Dictionary
		var choices: Array = item.get("choices", []) as Array
		_check(str(item.get("kind", "")) == "fill_blank", "item %d kind is fill_blank" % (i + 1))
		_check(str(item.get("sentence", "")) == str(exp.get("sentence", "")), "item %d sentence preserved" % (i + 1))
		_check(str(item.get("answer", "")) == str(exp.get("answer", "")), "item %d answer key (case-exact)" % (i + 1))
		_check(choices.size() == 3, "item %d has exactly three choices" % (i + 1))
		_check(str(choices) == str(exp.get("choices", [])), "item %d choices keep the exact order and case" % (i + 1))
		_check(str(item.get("girl_line", "")) == str(exp.get("girl_line", "")), "item %d girl clue preserved" % (i + 1))
		var clue: String = str(item.get("girl_line", "")).to_lower()
		_check(not clue.contains(str(item.get("answer", "")).to_lower()), "item %d girl clue never reveals the answer" % (i + 1))

	# Item 1: autoplay prompt, blank shown, NEXT visible but disabled.
	_check(int(screen.get("item_index")) == 0, "starts at item 1")
	_check(bool(screen.get("answered")) == false, "item 1 starts unanswered")
	_check(str(screen.get("last_audio_request")) == "Give the basketball to ___.", "item 1 prompt auto-spoken")
	_check(bool(screen.get("last_audio_ok")) == false, "headless TTS reports unavailable honestly")
	_check(screen.find_child("BlankToken", true, false) != null, "item 1 shows its blank token")
	_check(_text_of(screen, "GirlLineLabel") == "Mia is waving for the ball.", "item 1 girl clue shown")
	_check(_choice_texts(screen) == ["she", "her", "you"], "item 1 choices in order")
	var next_b: Button = screen.find_child("NextButton", true, false) as Button
	_check(next_b != null and next_b.visible, "NEXT is visible before answering")
	_check(next_b != null and next_b.disabled, "NEXT is disabled before answering")
	_check(next_b != null and next_b.text == "NEXT", "item 1 button reads NEXT")

	# Gated NEXT cannot advance.
	await _click_named(screen, "NextButton")
	_check(int(screen.get("item_index")) == 0, "disabled NEXT cannot skip item 1")
	_check(int(screen.get("next_press_count")) == 0, "disabled NEXT does not count")

	# Speaker replay re-reads the incomplete sentence.
	await _click_named(screen, "SpeakerButton")
	_check(int(screen.get("speaker_press_count")) == 1, "speaker tap counted")
	_check(str(screen.get("last_audio_request")) == "Give the basketball to ___.", "speaker replays the incomplete sentence")

	# Item 1 correct: one star, locked choices, completed sentence shown + spoken, NEXT on.
	await _click_choice(screen, "her")
	_check(int(screen.get("score")) == 1, "correct tap earns exactly one star")
	_check(_text_of(screen, "ScoreLabel") == "1 / 20", "score updates to 1 / 20")
	_check(bool(screen.get("answered")), "correct tap resolves the item")
	_check(str(screen.get("displayed_sentence")) == "Give the basketball to her.", "completed sentence stored")
	_check(_boy_sentence_text(screen) == "Give the basketball to her.", "boy bubble shows the completed sentence")
	_check(screen.find_child("AnswerToken", true, false) != null, "inserted word is highlighted")
	_check(str(screen.get("last_audio_request")) == "Give the basketball to her.", "completed sentence spoken on answer")
	_check(int(screen.get("submission_count")) == 1, "one submission recorded")
	for word: String in ["she", "her", "you"]:
		var locked: Button = screen.find_child("Choice_%s" % word, true, false) as Button
		_check(locked != null and locked.disabled, "choice '%s' locks after answering" % word)
	next_b = screen.find_child("NextButton", true, false) as Button
	_check(next_b != null and not next_b.disabled, "NEXT enables after answering")

	# Repeat taps cannot re-score or resubmit.
	await _click_choice(screen, "her")
	await _click_choice(screen, "she")
	_check(int(screen.get("score")) == 1, "repeat taps cannot add stars")
	_check(int(screen.get("submission_count")) == 1, "repeat taps cannot resubmit")

	# Speaker after answering replays the completed sentence.
	await _click_named(screen, "SpeakerButton")
	_check(str(screen.get("last_audio_request")) == "Give the basketball to her.", "speaker replays the completed sentence")

	# Item 2 wrong: no star, correct sentence still shown + spoken, NEXT on, missed 'she'.
	await _click_named(screen, "NextButton")
	await _settle(3)
	_check(int(screen.get("item_index")) == 1, "NEXT advances to item 2")
	_check(bool(screen.get("answered")) == false, "item 2 starts unanswered")
	_check(str(screen.get("last_audio_request")) == "___ is my teammate.", "item 2 prompt auto-spoken")
	next_b = screen.find_child("NextButton", true, false) as Button
	_check(next_b != null and next_b.disabled, "NEXT disabled again on item 2")
	await _click_choice(screen, "said")
	_check(int(screen.get("score")) == 1, "wrong tap earns no star")
	_check(int(screen.get("incorrect")) == 1, "wrong tap counted once")
	_check(bool(screen.get("answered")), "wrong tap still resolves the item")
	_check(str(screen.get("displayed_sentence")) == "She is my teammate.", "wrong tap shows the correct completed sentence")
	_check(_boy_sentence_text(screen) == "She is my teammate.", "boy bubble shows capitalized completed sentence")
	_check(str(screen.get("last_audio_request")) == "She is my teammate.", "completed sentence spoken after wrong tap")
	_check((screen.get("missed") as Array).has("she"), "missed word 'she' recorded")
	next_b = screen.find_child("NextButton", true, false) as Button
	_check(next_b != null and not next_b.disabled, "NEXT enables after a wrong answer")

	# Items 3-20 correct, verifying sequence, clues, choices, score and the FINISH gate.
	for idx: int in range(2, TOTAL):
		var exp: Dictionary = EXPECTED[idx] as Dictionary
		await _click_named(screen, "NextButton")
		await _settle(3)
		_check(int(screen.get("item_index")) == idx, "advanced to item %d" % (idx + 1))
		_check(int(screen.get("score")) == idx - 1, "score still %d before item %d answer" % [idx - 1, idx + 1])
		_check(_text_of(screen, "ItemLabel") == "ITEM %d OF 20" % (idx + 1), "item %d indicator" % (idx + 1))
		_check(_text_of(screen, "GirlLineLabel") == str(exp.get("girl_line", "")), "item %d girl clue" % (idx + 1))
		var exp_choices: Array = exp.get("choices", []) as Array
		var want: Array[String] = []
		for c: Variant in exp_choices:
			want.append(str(c))
		_check(_choice_texts(screen) == want, "item %d choices in order" % (idx + 1))
		_check(screen.find_child("BlankToken", true, false) != null, "item %d shows its blank" % (idx + 1))
		_check(str(screen.get("last_audio_request")) == str(exp.get("sentence", "")), "item %d prompt auto-spoken" % (idx + 1))
		var nb: Button = screen.find_child("NextButton", true, false) as Button
		_check(nb != null and nb.disabled, "item %d NEXT disabled before answering" % (idx + 1))
		var ok: bool = await _click_choice(screen, str(exp.get("answer", "")))
		_check(ok, "item %d correct choice tapped" % (idx + 1))
		_check(str(screen.get("displayed_sentence")) == str(exp.get("completed", "")), "item %d completed sentence" % (idx + 1))
	_check(int(screen.get("score")) == 19, "19 stars before FINISH")
	_check(_text_of(screen, "ScoreLabel") == "19 / 20", "score shows 19 / 20")
	next_b = screen.find_child("NextButton", true, false) as Button
	_check(next_b != null and next_b.text == "FINISH", "item 20 button reads FINISH")
	_check(bool(screen.get("completed")) == false, "not completed before FINISH")
	_check(not GameState.word_trail_step_completed("gymnasium", "step3"), "step3 unrecorded before FINISH")

	# FINISH completes and records step3 only.
	await _click_named(screen, "NextButton")
	await _settle(3)
	_check(bool(screen.get("completed")), "FINISH completes the challenge")
	_check(screen.find_child("CompletionPanel", true, false) != null, "completion panel shown")
	_check(_text_of(screen, "CompletionTitle").find("CHALLENGE COMPLETE!") != -1, "completion title")
	_check(_text_of(screen, "CompletionScore") == "19 / 20", "completion score 19 / 20")
	_check(_text_of(screen, "CompletionCorrect").find("19") != -1, "completion correct count")
	_check(_text_of(screen, "CompletionIncorrect").find("1") != -1, "completion incorrect count")
	_check(_text_of(screen, "CompletionPractice").find("she") != -1, "completion lists she to practice")
	_check(screen.find_child("PracticeAgainButton", true, false) != null, "PRACTICE AGAIN exists")
	_check(screen.find_child("BackToGymButton", true, false) != null, "BACK TO GYM exists")
	_check_gym_avatar(screen, "GymGirlAvatar", "girl", false)
	_check_gym_avatar(screen, "GymBoyAvatar", "boy", false)

	# Save/progression: canonical step3 record, nothing else changed.
	_check(GameState.word_trail_step_completed("gymnasium", "step3"), "gym step3 recorded as completed")
	var rec: Dictionary = GameState.word_trail_step("gymnasium", "step3")
	_check(int(rec.get("correct", 0)) == 19, "step3 stored correct is 19")
	_check(int(rec.get("total", 0)) == 20, "step3 stored total is 20")
	_check(int(rec.get("attempts", 0)) == 1, "step3 attempts recorded once")
	_check((rec.get("missed", []) as Array).has("she"), "step3 missed names she")
	_check(GameState.attempts_for("gymnasium") == 0, "SIMULATE records no session attempt")
	_check(GameState.stars == stars_before, "SIMULATE awards no location stars")
	_check(not GameState.is_mission_completed("gymnasium"), "SIMULATE does not complete the Gymnasium")
	_check(not GameState.is_location_unlocked("libuacan_cold_spring"), "SIMULATE does not unlock Libuacan")
	var gym1: Dictionary = GameState.word_trail_step("gymnasium", "step1")
	_check(int(gym1.get("correct", 0)) == 20, "gym LEARN record untouched")
	var farm2: Dictionary = GameState.word_trail_step("farm", "step2")
	_check(int(farm2.get("correct", 0)) == 19, "farm EXPLORE record untouched")

	# A second finish call cannot double-record (guard), and BACK is suppressed.
	screen.call("_finish_challenge")
	_check(int((GameState.word_trail_step("gymnasium", "step3") as Dictionary).get("attempts", 0)) == 1,
		"second finish call does not re-record")
	var home_before: int = int(screen.get("home_press_count"))
	await _click_named(screen, "BackToGymButton")
	_check(int(screen.get("home_press_count")) == home_before + 1, "BACK TO GYM counted under suppression")
	_check(screen.find_child("CompletionPanel", true, false) != null, "suppressed back keeps the completion screen")
	await _free_screen(screen)


func _test_replay_reset() -> void:
	_reset_player()
	var screen: Control = await _make_screen()
	for idx: int in TOTAL:
		var exp: Dictionary = EXPECTED[idx] as Dictionary
		await _click_choice(screen, str(exp.get("answer", "")))
		await _click_named(screen, "NextButton")
		await _settle(1)
	_check(bool(screen.get("completed")), "first run completes")
	_check(int(screen.get("score")) == 20, "perfect first run scores 20")
	var attempts1: int = int((GameState.word_trail_step("gymnasium", "step3") as Dictionary).get("attempts", 0))

	await _click_named(screen, "PracticeAgainButton")
	await _settle(3)
	_check(bool(screen.get("completed")) == false, "replay clears completion")
	_check(int(screen.get("item_index")) == 0, "replay resets to item 1")
	_check(int(screen.get("score")) == 0, "replay resets score")
	_check(_text_of(screen, "ScoreLabel") == "0 / 20", "replay score counter resets")
	_check(bool(screen.get("answered")) == false, "replay unanswered")
	_check(str(screen.get("last_audio_request")) == "Give the basketball to ___.", "replay auto-speaks item 1")
	_check((screen.get("missed") as Array).is_empty(), "replay clears missed words")

	for idx: int in TOTAL:
		var exp: Dictionary = EXPECTED[idx] as Dictionary
		await _click_choice(screen, str(exp.get("answer", "")))
		await _click_named(screen, "NextButton")
		await _settle(1)
	_check(bool(screen.get("completed")), "replay run completes again")
	_check(int(screen.get("score")) == 20, "perfect replay scores 20")
	var rec2: Dictionary = GameState.word_trail_step("gymnasium", "step3")
	_check(int(rec2.get("correct", 0)) == 20, "best stored step3 correct stays 20 after replay")
	_check(int(rec2.get("attempts", 0)) >= attempts1 + 1, "replay increments stored attempts")
	await _free_screen(screen)


func _test_responsive() -> void:
	var resolutions: Array[Vector2] = [Vector2(1280, 720), Vector2(1024, 600), Vector2(854, 480), Vector2(800, 600)]
	for res: Vector2 in resolutions:
		get_viewport().content_scale_size = Vector2i(int(res.x), int(res.y))
		await get_tree().process_frame
		await get_tree().process_frame
		_reset_player()
		var screen: Control = await _make_screen()
		for node_name: String in ["SessionLabel", "StepLabel", "TitleLabel", "ScoreLabel",
				"ItemLabel", "HomeButton", "InstructionsPanel", "GirlSpeechBubble",
				"BoySpeechBubble", "GirlLineLabel", "BoySentenceTokens", "BlankToken",
				"SpeakerButton", "ChoiceTray", "NextButton", "GirlFlank", "BoyFlank",
				"GymBackdrop", "GymGirlAvatar", "GymBoyAvatar", "GymInterior"]:
			_check(screen.find_child(node_name, true, false) != null,
				"%dx%d: %s exists in play" % [int(res.x), int(res.y), node_name])
		_check(_choice_texts(screen).size() == 3,
			"%dx%d: three choices are shown" % [int(res.x), int(res.y)])
		var gym_count: int = 0
		for node: Node in screen.find_children("*", "Node3D", true, false):
			if str(node.name) == "GymInterior":
				gym_count += 1
		_check(gym_count == 1, "%dx%d: exactly one GymInterior" % [int(res.x), int(res.y)])
		_check(screen.find_children("*", "SubViewportContainer", true, false).size() == 1,
			"%dx%d: exactly one presentation SubViewportContainer" % [int(res.x), int(res.y)])
		var speaker: Button = screen.find_child("SpeakerButton", true, false) as Button
		if speaker != null:
			_check(minf(speaker.size.x, speaker.size.y) >= 88.0,
				"%dx%d: speaker meets the 88px touch target" % [int(res.x), int(res.y)])
		var choice: Button = screen.find_child("Choice_her", true, false) as Button
		if choice != null:
			_check(choice.custom_minimum_size.x >= 88.0 and choice.custom_minimum_size.y >= 88.0,
				"%dx%d: choice pills meet the 88px touch target" % [int(res.x), int(res.y)])
		var next_b: Button = screen.find_child("NextButton", true, false) as Button
		if next_b != null:
			_check(next_b.custom_minimum_size.x >= 88.0 and next_b.custom_minimum_size.y >= 88.0,
				"%dx%d: NEXT meets the 88px touch target" % [int(res.x), int(res.y)])
		var metrics: Dictionary = screen.get("layout_metrics") as Dictionary
		if not metrics.is_empty():
			_check(bool(metrics.get("fits", false)), "%dx%d: layout fits the viewport" % [int(res.x), int(res.y)])
		await _free_screen(screen)
	get_viewport().content_scale_size = Vector2i(1280, 720)
