extends Node
## Headless regression checks for GYM / Activity 4 - PLAY: Gym Sentence Builder.
##
## Verifies the exact client 20 fill_blank items (sentences, choices, answers,
## curly-quote items 18/20), first-try star scoring with retry-to-mastery, the
## missed-item review round, audio requests (auto-speak on load, speaker replay,
## completed sentence on correct, wrong taps unchanged), the mandated step4 save
## sequence (word-trail record + session attempt + competency), best-result
## preservation on replay, and the shared 3D gym presentation contract.

const SCREEN_SCENE: String = "res://scenes/ui/GymSentenceBuilder.tscn"
const TOTAL: int = 20

const TARGET_WORDS: Array[String] = ["her", "she", "said", "thank", "you"]

## The exact supplied assessment: sentence (with _____), choices in order, answer,
## and the completed sentence.
const EXPECTED: Array = [
	{"sentence": "_____ helped her friend.", "choices": ["She", "Thank", "You"], "answer": "She", "completed": "She helped her friend."},
	{"sentence": "She _____ hello.", "choices": ["her", "said", "you"], "answer": "said", "completed": "She said hello."},
	{"sentence": "_____ you for helping me!", "choices": ["Her", "She", "Thank"], "answer": "Thank", "completed": "Thank you for helping me!"},
	{"sentence": "I gave the ball to _____.", "choices": ["her", "said", "thank"], "answer": "her", "completed": "I gave the ball to her."},
	{"sentence": "Can _____ help me?", "choices": ["she", "you", "said"], "answer": "you", "completed": "Can you help me?"},
	{"sentence": "_____ is playing at the gym.", "choices": ["Thank", "She", "Her"], "answer": "She", "completed": "She is playing at the gym."},
	{"sentence": "He _____ thank you.", "choices": ["said", "her", "you"], "answer": "said", "completed": "He said thank you."},
	{"sentence": "Please thank _____ for me.", "choices": ["she", "her", "said"], "answer": "her", "completed": "Please thank her for me."},
	{"sentence": "_____ are very kind.", "choices": ["You", "Her", "Said"], "answer": "You", "completed": "You are very kind."},
	{"sentence": "_____ helped the child.", "choices": ["Thank", "She", "You"], "answer": "She", "completed": "She helped the child."},
	{"sentence": "She _____ yes.", "choices": ["you", "said", "her"], "answer": "said", "completed": "She said yes."},
	{"sentence": "I can help _____.", "choices": ["her", "thank", "said"], "answer": "her", "completed": "I can help her."},
	{"sentence": "_____ you, coach!", "choices": ["She", "Her", "Thank"], "answer": "Thank", "completed": "Thank you, coach!"},
	{"sentence": "_____ can run fast.", "choices": ["She", "Her", "Thank"], "answer": "She", "completed": "She can run fast."},
	{"sentence": "The girl _____ thank you.", "choices": ["her", "said", "you"], "answer": "said", "completed": "The girl said thank you."},
	{"sentence": "I will help _____.", "choices": ["she", "her", "said"], "answer": "her", "completed": "I will help her."},
	{"sentence": "_____, can you pass the ball?", "choices": ["Her", "Thank", "You"], "answer": "You", "completed": "You, can you pass the ball?"},
	{"sentence": "She said, “_____ you!”", "choices": ["her", "thank", "she"], "answer": "thank", "completed": "She said, “thank you!”"},
	{"sentence": "The coach spoke to _____.", "choices": ["she", "her", "thank"], "answer": "her", "completed": "The coach spoke to her."},
	{"sentence": "“Thank _____ for your help,” she said.", "choices": ["you", "her", "said"], "answer": "you", "completed": "“Thank you for your help,” she said."},
]

var _errors: Array[String] = []


func _ready() -> void:
	ActivityReviewMode.set_test_override(false)
	GymSentenceBuilder.suppress_navigation = true
	GameState.reset_progress()
	GameState.set_profile("Tester", "boy")
	await get_tree().process_frame

	_test_route_wiring()
	await _test_intro_and_content()
	await _test_retry_review_and_save()
	await _test_replay_reset()
	await _test_responsive()

	GymSentenceBuilder.suppress_navigation = false
	ActivityReviewMode.set_test_override(true)
	if _errors.is_empty():
		print("RESULT: PASS - Gym Sentence Builder delivers the exact 20 items with first-try stars and review.")
		get_tree().quit(0)
	else:
		for err: String in _errors:
			print("   FAIL %s" % err)
		print("RESULT: FAIL - %d Gym Sentence Builder error(s)." % _errors.size())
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
	_check(ActivityOverlay3D.HOSTED_SCREENS.has(SCREEN_SCENE), "Gym Sentence Builder registered in HOSTED_SCREENS")
	_check(ActivityOverlay3D.SELF_NAVIGATING_SCREENS.has(SCREEN_SCENE), "Gym Sentence Builder registered in SELF_NAVIGATING_SCREENS")
	var session: Node = load("res://scenes/ui/WordTrailSession.tscn").instantiate()
	_check(session.has_method("_open_gym_sentence_builder"), "WordTrailSession has gymnasium step4 route method")
	_check(str(session.get("GYM_SENTENCE_BUILDER_SCENE")) == SCREEN_SCENE, "WordTrailSession GYM_SENTENCE_BUILDER_SCENE points at the new screen")
	session.free()


func _make_screen() -> Control:
	var screen: Control = load(SCREEN_SCENE).instantiate() as Control
	add_child(screen)
	for _i: int in 6:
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


func _find_choice(screen: Node, word: String) -> Button:
	return screen.find_child("Choice_%s" % word.strip_edges().to_lower(), true, false) as Button


func _click_choice(screen: Node, word: String) -> bool:
	var b: Button = _find_choice(screen, word)
	if b == null:
		return false
	b.pressed.emit()
	await get_tree().process_frame
	return true


func _choice_texts(screen: Node) -> Array[String]:
	var out: Array[String] = []
	var words: Array = screen.get("_choice_words") as Array
	for entry: Variant in words:
		out.append(str(entry))
	return out


func _container_text(screen: Node, container_name: String) -> String:
	var tokens: Node = screen.find_child(container_name, true, false)
	if tokens == null:
		return ""
	var out: String = ""
	for child: Node in tokens.get_children():
		if child is Label:
			out += (child as Label).text
	return out.strip_edges()


func _target_token_texts(screen: Node, container_name: String) -> Array[String]:
	var out: Array[String] = []
	var tokens: Node = screen.find_child(container_name, true, false)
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


## True when any Label under the named container still shows underscore glyphs
## (the drawn BlankLine contributes no text, so a pass proves glyph-free rendering).
func _container_has_underscore_glyphs(screen: Node, container_name: String) -> bool:
	var container: Node = screen.find_child(container_name, true, false)
	if container == null:
		return true
	for child: Node in container.find_children("*", "Label", true, false):
		if (child as Label).text.contains("_____"):
			return true
	return false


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


func _test_intro_and_content() -> void:
	_reset_player()
	var screen: Control = await _make_screen()

	_check(_text_of(screen, "IntroSessionLabel") == "SESSION 5: GYM", "intro shows SESSION 5: GYM")
	_check(_text_of(screen, "IntroStepLabel").find("STEP 4") != -1, "intro shows STEP 4")
	_check(_text_of(screen, "IntroTitleLabel").find("Kind Words Challenge") != -1, "intro shows Kind Words Challenge")
	_check(_text_of(screen, "IntroSubtitleLabel").find("Gym Sentence Builder") != -1, "intro shows Gym Sentence Builder subtitle")
	_check(_text_of(screen, "WelcomeLabel").find("Welcome to the Kind Words Challenge!") != -1, "welcome line shown")
	_check(_text_of(screen, "ObjectiveLabel").find("recognize high-frequency words") != -1, "objective shown")
	_check(_text_of(screen, "InstructionText1").find("Read the incomplete sentence") != -1, "instruction 1 shown")
	_check(_text_of(screen, "InstructionText6").find("20 items") != -1, "instruction 6 shown")
	_check(_text_of(screen, "RememberLabel").find("complete and meaningful") != -1, "remember line shown")
	for word: String in TARGET_WORDS:
		_check(screen.find_child("IntroChip_%s" % word, true, false) != null,
			"intro target chip '%s' exists" % word)
	_check(_text_of(screen, "StartButton") == "START CHALLENGE", "START CHALLENGE button exists")
	_check(bool(screen.get("started")) == false, "activity has not started before START")
	_check(int(screen.get("stars")) == 0, "stars start at 0")
	_check(_text_of(screen, "StarCountLabel") == "0 / 20", "star counter starts 0 / 20")
	_check(str(screen.get("last_audio_request")) == "", "no audio is requested before START")
	_check_gym_backdrop(screen, "intro:")
	_check_gym_avatar(screen, "GymGirlAvatar", "girl", false)
	_check_gym_avatar(screen, "GymBoyAvatar", "boy", false)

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
		_check(str(item.get("sentence", "")).contains("_____"), "item %d shows a five-underscore blank" % (i + 1))
	await _free_screen(screen)


func _answer_current_correctly(screen: Control) -> bool:
	var items: Array = screen.get("items") as Array
	var idx: int = int(screen.get("item_index"))
	if bool(screen.get("in_review")):
		var queue: Array = screen.get("review_queue") as Array
		var pos: int = int(screen.get("review_pos"))
		if pos < 0 or pos >= queue.size():
			return false
		idx = int(queue[pos])
	if idx < 0 or idx >= items.size():
		return false
	var answer: String = str((items[idx] as Dictionary).get("answer", ""))
	return await _click_choice(screen, answer)


func _test_retry_review_and_save() -> void:
	_reset_player()
	# Untouched earlier records + the contiguous progression chain up to Farm.
	GameState.record_word_trail_step("farm", "step1", 20, 20, [])
	GameState.record_word_trail_step("farm", "step2", 19, 20, ["we"])
	GameState.record_word_trail_step("farm", "step3", 18, 20, ["they"])
	GameState.record_word_trail_step("gymnasium", "step1", 20, 20, [])
	for loc: String in ["home", "road", "church", "sari_sari_store", "farm"]:
		GameState.record_attempt(loc, 20, 20)
	GameState.save_progress()
	var stars_before: int = GameState.stars
	_check(GameState.is_location_unlocked("gymnasium"), "gymnasium unlocked by the seeded chain")
	_check(not GameState.is_location_unlocked("libuacan_cold_spring"), "libuacan still locked before Gym PLAY")

	var screen: Control = await _make_screen()
	await _click_named(screen, "StartButton")
	await _settle(3)

	# Item 1 loads with auto-spoken incomplete sentence, blank, gated NEXT.
	_check(bool(screen.get("started")), "START CHALLENGE begins the activity")
	_check(int(screen.get("item_index")) == 0, "starts at item 1")
	_check(_text_of(screen, "ItemLabel") == "Item 1 of 20", "item indicator reads Item 1 of 20")
	_check(_text_of(screen, "StarCountLabel") == "0 / 20", "star counter starts 0 / 20")
	_check(screen.find_child("BlankToken", true, false) != null, "item 1 shows its blank")
	var blank_line_1: Control = screen.find_child("BlankLine", true, false) as Control
	_check(blank_line_1 != null, "item 1 blank is a drawn BlankLine control")
	_check(blank_line_1 != null and str(blank_line_1.get("answer_text")) == "She",
		"item 1 blank width is measured from the answer She")
	var blank_w_she: float = blank_line_1.custom_minimum_size.x if blank_line_1 != null else 0.0
	_check(not _container_has_underscore_glyphs(screen, "SentenceTokens"),
		"item 1 sentence shows no underscore glyphs")
	_check(_text_of(screen, "AudioStatus").find("_____") == -1, "status line shows no underscore glyphs")
	_check(_choice_texts(screen) == ["She", "Thank", "You"], "item 1 choices in order")
	_check(str(screen.get("last_audio_request")) == "_____ helped her friend.", "item 1 incomplete sentence spoken on load")
	_check(bool(screen.get("last_audio_ok")) == false, "headless TTS reports unavailable honestly")
	var next_b: Button = screen.find_child("NextButton", true, false) as Button
	_check(next_b != null and not next_b.visible, "NEXT hidden before correct completion")
	_check_gym_avatar(screen, "GymGirlAvatar", "girl", true)
	_check_gym_avatar(screen, "GymBoyAvatar", "boy", true)

	# Speaker replay re-reads the incomplete sentence.
	await _click_named(screen, "SpeakerButton")
	_check(int(screen.get("speaker_press_count")) == 1, "speaker tap counted")
	_check(str(screen.get("last_audio_request")) == "_____ helped her friend.", "speaker replays the incomplete sentence")

	# Item 1 correct first try: star, completed panel, completed spoken, NEXT.
	await _click_choice(screen, "She")
	_check(int(screen.get("stars")) == 1, "first-try correct earns one star")
	_check(_text_of(screen, "StarCountLabel") == "1 / 20", "star counter updates to 1 / 20")
	_check(bool(screen.get("answered")), "correct tap resolves the item")
	_check(str(screen.get("displayed_sentence")) == "She helped her friend.", "completed sentence stored")
	_check(_container_text(screen, "CompletedTokens") == "She helped her friend.", "completed panel shows the sentence")
	_check(_target_token_texts(screen, "CompletedTokens") == ["she"], "inserted word highlighted in completed panel")
	_check(_container_text(screen, "SentenceTokens") == "She helped her friend.", "main sentence inserts the word after correct")
	_check(_target_token_texts(screen, "SentenceTokens") == ["she"], "inserted word highlighted in main sentence")
	_check(screen.find_child("BlankToken", true, false) == null, "blank line is gone after insertion")
	_check(str(screen.get("last_audio_request")) == "She helped her friend.", "completed sentence spoken on correct")
	next_b = screen.find_child("NextButton", true, false) as Button
	_check(next_b != null and next_b.visible and next_b.text == "NEXT", "NEXT appears after correct")

	# Duplicate taps cannot re-score.
	var subs: int = int(screen.get("submission_count"))
	await _click_choice(screen, "She")
	await _click_choice(screen, "Thank")
	_check(int(screen.get("stars")) == 1, "duplicate taps cannot add stars")
	_check(int(screen.get("submission_count")) == subs, "duplicate taps cannot resubmit")

	# NEXT advances exactly one, silently resets to the new prompt (auto-spoken).
	await _click_named(screen, "NextButton")
	await _settle(3)
	_check(int(screen.get("item_index")) == 1, "NEXT advances to item 2")
	_check(str(screen.get("last_audio_request")) == "She _____ hello.", "item 2 incomplete sentence spoken after NEXT")
	_check(screen.find_child("BlankToken", true, false) != null, "item 2 blank restored")

	# NEXT is gated: emitting it now is a no-op.
	var nexts: int = int(screen.get("next_press_count"))
	await _click_named(screen, "NextButton")
	_check(int(screen.get("item_index")) == 1, "gated NEXT cannot skip item 2")
	_check(int(screen.get("next_press_count")) == nexts, "gated NEXT does not count")

	# Item 2 wrong tap: no star, retry alive, correct word named, audio unchanged.
	await _click_choice(screen, "her")
	_check(int(screen.get("stars")) == 1, "wrong tap earns no star")
	_check(bool(screen.get("answered")) == false, "wrong tap does not resolve the item")
	var wrong_btn: Button = _find_choice(screen, "her")
	_check(wrong_btn != null and wrong_btn.disabled, "wrong card locks after a wrong tap")
	var right_btn: Button = _find_choice(screen, "said")
	_check(right_btn != null and not right_btn.disabled, "correct card stays tappable after a wrong tap")
	_check(_text_of(screen, "FeedbackLabel").to_lower().find("said") != -1, "wrong feedback names the correct word")
	_check(str(screen.get("last_audio_request")) == "She _____ hello.", "wrong tap leaves the audio request unchanged")
	next_b = screen.find_child("NextButton", true, false) as Button
	_check(next_b != null and not next_b.visible, "NEXT stays hidden after a wrong tap")

	# Item 2 retry correct: mastered, still no new star, completed spoken.
	await _click_choice(screen, "said")
	_check(int(screen.get("stars")) == 1, "retry correct earns no star")
	_check(bool(screen.get("answered")), "retry correct resolves the item")
	_check((screen.get("mastered_items") as Array).has(1), "retry correct masters item 2")
	_check(_container_text(screen, "CompletedTokens") == "She said hello.", "retry completion shown in panel")
	_check(_container_text(screen, "SentenceTokens") == "She said hello.", "main sentence inserts said after retry")
	_check(str(screen.get("last_audio_request")) == "She said hello.", "retry completion spoken aloud")

	# Items 3-20 first-try correct, checking progress + FINISH gating at 20.
	for idx: int in range(2, TOTAL):
		await _click_named(screen, "NextButton")
		await _settle(2)
		_check(int(screen.get("item_index")) == idx, "advanced to item %d" % (idx + 1))
		_check(_text_of(screen, "ItemLabel") == "Item %d of 20" % (idx + 1), "item %d indicator" % (idx + 1))
		if idx == 2:
			var blank_line_3: Control = screen.find_child("BlankLine", true, false) as Control
			_check(blank_line_3 != null and str(blank_line_3.get("answer_text")) == "Thank",
				"item 3 blank measured from Thank")
			_check(blank_line_3 != null and blank_line_3.custom_minimum_size.x > blank_w_she,
				"Thank blank is wider than She blank (dynamic width)")
			_check(not _container_has_underscore_glyphs(screen, "SentenceTokens"),
				"item 3 sentence shows no underscore glyphs")
		var ok: bool = await _answer_current_correctly(screen)
		_check(ok, "item %d correct choice tapped" % (idx + 1))
	_check(int(screen.get("stars")) == 19, "19 first-try stars before review")
	_check(_text_of(screen, "StarCountLabel") == "19 / 20", "star counter shows 19 / 20")
	next_b = screen.find_child("NextButton", true, false) as Button
	_check(next_b != null and next_b.visible and next_b.text == "FINISH", "item 20 shows FINISH after correct")
	_check(bool(screen.get("completed")) == false, "not completed before FINISH")
	_check(not GameState.word_trail_step_completed("gymnasium", "step4"), "step4 unrecorded before FINISH")
	_check(GameState.attempts_for("gymnasium") == 0, "no session attempt before FINISH")

	# FINISH routes into review (item 2 was missed), not completion/save yet.
	await _click_named(screen, "NextButton")
	await _settle(2)
	_check(bool(screen.get("review_intro")), "missed item routes to the review intro")
	_check(bool(screen.get("completed")) == false, "review intro is not completion")
	_check(_text_of(screen, "ReviewTitle").find("REVIEW MISSED WORDS") != -1, "review title shown")
	_check(screen.find_child("ReviewWord_said", true, false) != null, "review word button for said exists")
	_check(_text_of(screen, "ReviewCount").find("1 challenge") != -1, "review count shows 1 challenge")
	_check_gym_avatar(screen, "GymGirlAvatar", "girl", false)
	_check_gym_avatar(screen, "GymBoyAvatar", "boy", false)
	_check(not GameState.word_trail_step_completed("gymnasium", "step4"), "step4 still unrecorded at review intro")

	# Review word tap-to-hear, then START REVIEW.
	await _click_named(screen, "ReviewWord_said")
	_check(int(screen.get("review_word_press_count")) == 1, "review word tap counted")
	_check(str(screen.get("last_audio_request")) == "said", "review word spoken")

	await _click_named(screen, "ReviewStartButton")
	await _settle(3)
	_check(bool(screen.get("in_review")), "review begins")
	_check(_text_of(screen, "ItemLabel") == "Review 1 of 1", "review indicator shown")
	_check(str(screen.get("last_audio_request")) == "She _____ hello.", "review item auto-spoken on load")
	_check(screen.find_child("BlankToken", true, false) != null, "review item shows its blank")

	# Review wrong keeps the item open; review correct finishes without a star.
	await _click_choice(screen, "her")
	_check(bool(screen.get("answered")) == false, "review wrong keeps the item open")
	_check(int(screen.get("stars")) == 19, "review wrong earns nothing")
	await _click_choice(screen, "said")
	_check(bool(screen.get("answered")), "review correct resolves")
	_check(int(screen.get("stars")) == 19, "review correct earns no star")
	next_b = screen.find_child("NextButton", true, false) as Button
	_check(next_b != null and next_b.visible and next_b.text == "FINISH", "review end shows FINISH")
	await _click_named(screen, "NextButton")
	await _settle(3)

	_check(bool(screen.get("completed")), "review FINISH completes the mission")
	_check(screen.find_child("CompletionPanel", true, false) != null, "completion panel shown")
	_check(_text_of(screen, "CompletionTitle").find("GREAT JOB, GYM HELPER!") != -1, "completion title")
	_check(_text_of(screen, "CompletionProgress").find("20 / 20") != -1, "completion progress 20 / 20")
	_check(_text_of(screen, "CompletionStars").find("19 / 20") != -1, "completion shows 19 first-try stars")
	_check(_text_of(screen, "CompletionMastered").find("20 / 20") != -1, "completion mastered 20 / 20")
	_check(_text_of(screen, "CompletionPractice").find("said") != -1, "completion lists said to practice")
	_check(screen.find_child("PracticeAgainButton", true, false) != null, "PRACTICE AGAIN exists")
	_check(screen.find_child("BackToGymButton", true, false) != null, "BACK TO GYM exists")
	_check_gym_backdrop(screen, "completion:")
	_check_gym_avatar(screen, "GymGirlAvatar", "girl", false)
	_check_gym_avatar(screen, "GymBoyAvatar", "boy", false)

	# Save/progression: canonical step4 sequence recorded exactly once.
	_check(GameState.word_trail_step_completed("gymnasium", "step4"), "gym step4 recorded as completed")
	var rec: Dictionary = GameState.word_trail_step("gymnasium", "step4")
	_check(int(rec.get("correct", 0)) == 19, "step4 stored correct is first-try 19")
	_check(int(rec.get("total", 0)) == 20, "step4 stored total is 20")
	_check(int(rec.get("attempts", 0)) == 1, "step4 attempts recorded once")
	_check((rec.get("missed", []) as Array).has("said"), "step4 missed names said")
	_check(GameState.attempts_for("gymnasium") == 1, "one session attempt recorded")
	_check(GameState.best_correct("gymnasium") == 19, "best_correct is 19")
	_check(GameState.best_stars("gymnasium") == 3, "best_stars is 3 at 19/20")
	_check(GameState.best_percent("gymnasium") == 95, "best_percent is 95")
	_check(GameState.stars == stars_before + 3, "global stars synced +3")
	_check(GameState.competency_percent("EN3VWK-I-1") == 95, "competency is 95")
	_check(GameState.is_mission_completed("gymnasium"), "gymnasium mission completed")
	_check(GameState.is_location_unlocked("libuacan_cold_spring"), "libuacan unlocked by step4")
	_check(not GameState.is_location_unlocked("school"), "school still locked")
	_check(GameState.word_trail_completed("gymnasium"), "word_trail_completed(gymnasium) via step4")
	var gym1: Dictionary = GameState.word_trail_step("gymnasium", "step1")
	_check(int(gym1.get("correct", 0)) == 20, "gym LEARN record untouched")
	var farm2: Dictionary = GameState.word_trail_step("farm", "step2")
	_check(int(farm2.get("correct", 0)) == 19, "farm EXPLORE record untouched")

	# A second finish call cannot double-record (guard), and BACK is suppressed.
	screen.call("_finish_mission")
	_check(GameState.attempts_for("gymnasium") == 1, "second finish call does not re-record")
	var home_before: int = int(screen.get("home_press_count"))
	await _click_named(screen, "BackToGymButton")
	_check(int(screen.get("home_press_count")) == home_before + 1, "BACK TO GYM counted under suppression")
	_check(screen.find_child("CompletionPanel", true, false) != null, "suppressed back keeps the completion screen")
	await _free_screen(screen)


func _test_replay_reset() -> void:
	_reset_player()
	for loc: String in ["home", "road", "church", "sari_sari_store", "farm"]:
		GameState.record_attempt(loc, 20, 20)
	GameState.save_progress()
	var stars_before: int = GameState.stars
	var screen: Control = await _make_screen()
	await _click_named(screen, "StartButton")
	await _settle(2)
	# One quick run with a single retry, then replay perfectly.
	await _click_choice(screen, "Thank")
	await _click_choice(screen, "She")
	for idx: int in range(1, TOTAL):
		await _click_named(screen, "NextButton")
		await _settle(1)
		await _answer_current_correctly(screen)
	await _click_named(screen, "NextButton")
	await _settle(2)
	if bool(screen.get("review_intro")):
		await _click_named(screen, "ReviewStartButton")
		await _settle(2)
		await _answer_current_correctly(screen)
		await _click_named(screen, "NextButton")
		await _settle(2)
	_check(bool(screen.get("completed")), "first run completes")
	_check(GameState.attempts_for("gymnasium") == 1, "first run recorded one attempt")
	var stars_after_first: int = GameState.stars

	await _click_named(screen, "PracticeAgainButton")
	await _settle(3)
	_check(bool(screen.get("completed")) == false, "replay clears completion")
	_check(bool(screen.get("in_review")) == false, "replay clears review state")
	_check(int(screen.get("stars")) == 0, "replay resets stars")
	_check(_text_of(screen, "StarCountLabel") == "0 / 20", "replay star counter resets")
	_check(int(screen.get("item_index")) == 0, "replay resets to item 1")
	_check(str(screen.get("last_audio_request")) == "_____ helped her friend.", "replay auto-speaks item 1")

	# Perfect replay: bests rise, attempts increment, stars total unchanged.
	for idx: int in TOTAL:
		await _answer_current_correctly(screen)
		await _click_named(screen, "NextButton")
		await _settle(1)
	_check(bool(screen.get("completed")), "perfect replay completes")
	_check(int(screen.get("stars")) == 20, "perfect replay earns 20 stars on screen")
	var rec2: Dictionary = GameState.word_trail_step("gymnasium", "step4")
	_check(int(rec2.get("correct", 0)) == 20, "best step4 correct rises to 20")
	_check(int(rec2.get("attempts", 0)) == 2, "step attempts increment on replay")
	_check(GameState.attempts_for("gymnasium") == 2, "session attempts increment on replay")
	_check(GameState.best_stars("gymnasium") == 3, "best_stars stays 3")
	_check(GameState.stars == stars_after_first, "global stars unchanged when best_stars already maxed by first run")
	_check(GameState.competency_percent("EN3VWK-I-1") == 100, "competency rises to 100")
	await _free_screen(screen)


func _test_responsive() -> void:
	var resolutions: Array[Vector2] = [Vector2(1280, 720), Vector2(1024, 600), Vector2(854, 480), Vector2(800, 600)]
	for res: Vector2 in resolutions:
		get_viewport().content_scale_size = Vector2i(int(res.x), int(res.y))
		await get_tree().process_frame
		await get_tree().process_frame
		_reset_player()
		var screen: Control = await _make_screen()
		for node_name: String in ["IntroSessionLabel", "StartButton", "HomeButton", "StarCountLabel",
				"WelcomeLabel", "ObjectiveLabel", "InstructionText1"]:
			_check(screen.find_child(node_name, true, false) != null,
				"%dx%d: %s exists on the intro" % [int(res.x), int(res.y), node_name])
		await _click_named(screen, "StartButton")
		await _settle(1)
		for node_name: String in ["SpeakerButton", "SentenceTokens", "BlankToken", "NextButton",
				"ItemLabel", "StarCountLabel", "HomeButton", "FeedbackLabel", "CompletedPanel",
				"CompletedLabel", "GymBackdrop", "GymGirlAvatar", "GymBoyAvatar", "GymInterior"]:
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
			_check(speaker.custom_minimum_size.x >= 88.0 and speaker.custom_minimum_size.y >= 88.0,
				"%dx%d: speaker meets the 88px touch target" % [int(res.x), int(res.y)])
		var choice: Button = _find_choice(screen, "she")
		if choice != null:
			_check(choice.custom_minimum_size.x >= 88.0 and choice.custom_minimum_size.y >= 88.0,
				"%dx%d: choice cards meet the 88px touch target" % [int(res.x), int(res.y)])
		await _free_screen(screen)
	get_viewport().content_scale_size = Vector2i(1280, 720)
