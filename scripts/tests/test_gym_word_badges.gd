extends Node
## Headless regression checks for GYM / Activity 1 - LEARN: Gym Word Badges.
##
## Verifies the exact client 20 learn_card items, tap-to-hear pronunciation (main
## badge, speaker, and the five bottom practice badges), speak-only bottom badges
## (current item never changes), silent NEXT/PREVIOUS progression, the item-20
## finish, PRACTICE AGAIN reset, and that completion records gymnasium step1
## through GameState without stars or touching the Farm records. Headless TTS is
## unavailable, so speech is asserted via last_audio_request (last_audio_ok is
## deterministically false for these TTS-only words).

const SCREEN_SCENE: String = "res://scenes/ui/GymWordBadges.tscn"
const TOTAL: int = 20

const TARGET_WORDS: Array[String] = ["her", "she", "said", "thank", "you"]

## The exact supplied learning sequence: word and example sentence, in order.
const EXPECTED: Array = [
	{"word": "her", "sentence": "I gave the ball to her."},
	{"word": "she", "sentence": "She can run."},
	{"word": "said", "sentence": "She said hello."},
	{"word": "thank", "sentence": "Thank you for helping."},
	{"word": "you", "sentence": "You can do it."},
	{"word": "she", "sentence": "She is happy."},
	{"word": "her", "sentence": "This is her bag."},
	{"word": "you", "sentence": "I see you."},
	{"word": "said", "sentence": "He said thank you."},
	{"word": "thank", "sentence": "Thank her for the help."},
	{"word": "you", "sentence": "You are kind."},
	{"word": "her", "sentence": "I helped her."},
	{"word": "she", "sentence": "She likes to play."},
	{"word": "said", "sentence": "She said yes."},
	{"word": "thank", "sentence": "Thank you, teacher."},
	{"word": "you", "sentence": "Can you help?"},
	{"word": "she", "sentence": "She can jump."},
	{"word": "her", "sentence": "I will help her."},
	{"word": "said", "sentence": "He said hello."},
	{"word": "thank", "sentence": "We thank you."},
]

var _errors: Array[String] = []


func _ready() -> void:
	GymWordBadges.suppress_navigation = true
	GameState.reset_progress()
	GameState.set_profile("Tester", "boy")
	await get_tree().process_frame

	_test_route_wiring()
	await _test_intro_and_content()
	await _test_badge_audio_flow()
	await _test_completion_and_save()
	await _test_replay_reset()
	await _test_responsive()

	GymWordBadges.suppress_navigation = false
	if _errors.is_empty():
		print("RESULT: PASS - Gym Word Badges deliver the exact 20 learning items with tap-to-hear audio.")
		get_tree().quit(0)
	else:
		for err: String in _errors:
			print("   FAIL %s" % err)
		print("RESULT: FAIL - %d Gym Word Badges error(s)." % _errors.size())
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
	_check(ActivityOverlay3D.HOSTED_SCREENS.has(SCREEN_SCENE), "Gym Word Badges registered in HOSTED_SCREENS")
	_check(ActivityOverlay3D.SELF_NAVIGATING_SCREENS.has(SCREEN_SCENE), "Gym Word Badges registered in SELF_NAVIGATING_SCREENS")
	var session: Node = load("res://scenes/ui/WordTrailSession.tscn").instantiate()
	_check(session.has_method("_open_gym_word_badges"), "WordTrailSession has gymnasium step1 route method")
	_check(str(session.get("GYM_WORD_BADGES_SCENE")) == SCREEN_SCENE, "WordTrailSession GYM_WORD_BADGES_SCENE points at the new screen")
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


func _find_badge(screen: Node, word: String) -> Button:
	var badge: Button = screen.find_child("WordCard_%s" % word, true, false) as Button
	return badge


func _click_badge(screen: Node, word: String) -> bool:
	var b: Button = _find_badge(screen, word)
	if b == null:
		return false
	b.pressed.emit()
	await get_tree().process_frame
	return true


func _click_named(screen: Node, node_name: String) -> bool:
	var button: Button = screen.find_child(node_name, true, false) as Button
	if button == null:
		return false
	button.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	return true


func _badge_texts(screen: Node) -> Array[String]:
	var out: Array[String] = []
	for word: String in TARGET_WORDS:
		var badge: Button = _find_badge(screen, word)
		out.append(badge.text.strip_edges().to_lower() if badge != null else "<missing>")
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


## The 3D presentation contract: a real Player3D rig inside the gym SubViewport,
## dressed as the expected character, with every gameplay flag disabled.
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


## The 3D backdrop contract: a full-rect SubViewportContainer (mouse-ignore) whose
## own-world viewport holds the real builder output (GymInterior + goals).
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


func _reset_player() -> void:
	GameState.reset_progress()
	GameState.set_profile("Tester", "boy")


func _test_intro_and_content() -> void:
	_reset_player()
	var screen: Control = await _make_screen()

	# Introduction: session/step/title, welcome, objective, instructions, remember,
	# target-word chips, START LEARNING. Nothing has started or spoken yet.
	_check(_text_of(screen, "IntroSessionLabel") == "SESSION 5: GYM", "intro shows SESSION 5: GYM")
	_check(_text_of(screen, "IntroStepLabel").find("STEP 1") != -1, "intro shows STEP 1")
	_check(_text_of(screen, "IntroTitleLabel").find("Gym Word Badges") != -1, "intro shows the activity title")
	_check(_text_of(screen, "WelcomeLabel").find("Welcome to the Gym Word Badges!") != -1, "welcome line shown")
	_check(_text_of(screen, "ObjectiveLabel").find("recognize and read the five target words") != -1, "objective shown")
	_check(_text_of(screen, "InstructionText1").find("Look at the word badge") != -1, "instruction 1 shown")
	_check(_text_of(screen, "InstructionText6").find("20 items") != -1, "instruction 6 shown")
	_check(_text_of(screen, "RememberLabel").find("Listen, look, and read carefully") != -1, "remember line shown")
	for word: String in TARGET_WORDS:
		_check(screen.find_child("IntroChip_%s" % word, true, false) != null,
			"intro target chip '%s' exists" % word)
	_check(_text_of(screen, "StartButton") == "START LEARNING", "START LEARNING button exists")
	_check(bool(screen.get("started")) == false, "activity has not started before START")
	_check(str(screen.get("last_audio_request")) == "", "no audio is requested before START")

	# Exact content loaded from the session data.
	var loaded: Array = screen.get("items") as Array
	_check(loaded.size() == TOTAL, "exactly 20 items loaded (got %d)" % loaded.size())
	for i: int in mini(loaded.size(), TOTAL):
		var item: Dictionary = loaded[i] as Dictionary
		var exp: Dictionary = EXPECTED[i] as Dictionary
		_check(str(item.get("word", "")) == str(exp.get("word", "")), "item %d word" % (i + 1))
		_check(str(item.get("sentence", "")) == str(exp.get("sentence", "")), "item %d sentence preserved" % (i + 1))
		_check(TARGET_WORDS.has(str(item.get("word", ""))), "item %d word is a target word" % (i + 1))
		_check(str(item.get("sentence", "")).to_lower().contains(str(exp.get("word", ""))),
			"item %d sentence contains its word" % (i + 1))
	_check_gym_backdrop(screen, "intro:")
	_check_gym_avatar(screen, "GymGirlAvatar", "girl", false)
	_check_gym_avatar(screen, "GymBoyAvatar", "boy", false)
	await _free_screen(screen)


func _test_badge_audio_flow() -> void:
	_reset_player()
	var screen: Control = await _make_screen()
	await _click_named(screen, "StartButton")

	# Item 1 loads silently: badge her, sentence with her highlighted, no auto-audio.
	_check(bool(screen.get("started")), "START LEARNING begins the activity")
	_check(int(screen.get("item_index")) == 0, "starts at item 1")
	_check(str(screen.get("last_audio_request")) == "", "no auto-audio on item load")
	_check(_text_of(screen, "WordCard") == "her", "main badge shows her")
	_check(_text_of(screen, "ItemLabel") == "Item 1 of 20", "item indicator reads Item 1 of 20")
	_check(_sentence_text(screen) == "I gave the ball to her.", "item 1 sentence displayed")
	_check(_target_token_texts(screen) == ["her"], "item 1 highlights exactly her")
	_check(_badge_texts(screen) == TARGET_WORDS, "bottom badges are her/she/said/thank/you in order")
	_check_gym_avatar(screen, "GymGirlAvatar", "girl", true)
	_check_gym_avatar(screen, "GymBoyAvatar", "boy", true)
	_check(screen.find_child("TargetChip_her", true, false) != null, "header target strip exists")
	_check(_text_of(screen, "NextButton") == "NEXT", "NEXT is offered while learning")

	# Main badge tap speaks the current word (TTS unavailable headless -> ok false).
	await _click_named(screen, "WordCard")
	_check(int(screen.get("word_card_press_count")) == 1, "main badge tap counted")
	_check(str(screen.get("last_audio_request")) == "her", "main badge speaks the current word")
	_check(bool(screen.get("last_audio_ok")) == false, "headless TTS reports unavailable honestly")
	_check(int(screen.get("item_index")) == 0, "badge tap does not advance the item")

	# Speaker replay speaks the same word again.
	await _click_named(screen, "SpeakerButton")
	_check(int(screen.get("speaker_press_count")) == 1, "speaker tap counted")
	_check(str(screen.get("last_audio_request")) == "her", "speaker replays the current word")

	# Every bottom badge speaks only its own word; the current item never changes.
	for word: String in TARGET_WORDS:
		var before: int = int(screen.get("palette_press_count"))
		var ok: bool = await _click_badge(screen, word)
		_check(ok, "bottom badge '%s' exists and taps" % word)
		_check(int(screen.get("palette_press_count")) == before + 1, "badge '%s' tap counted" % word)
		_check(str(screen.get("last_audio_request")) == word, "badge '%s' speaks its word" % word)
		_check(str(screen.get("last_tapped")) == word, "last tapped badge is '%s'" % word)
		_check(int(screen.get("item_index")) == 0, "badge '%s' does not advance the item" % word)
		_check(_text_of(screen, "WordCard") == "her", "badge '%s' leaves the main badge on her" % word)
		_check(_sentence_text(screen) == "I gave the ball to her.", "badge '%s' leaves the sentence unchanged" % word)
		_check(_text_of(screen, "ItemLabel") == "Item 1 of 20", "badge '%s' leaves progress unchanged" % word)

	# NEXT advances exactly one item, silently, with the new word/sentence/highlight.
	await _click_named(screen, "NextButton")
	_check(int(screen.get("next_press_count")) == 1, "NEXT counted once")
	_check(int(screen.get("item_index")) == 1, "NEXT advances exactly one item")
	_check(str(screen.get("last_audio_request")) == "", "NEXT stops audio and does not auto-speak")
	_check(_text_of(screen, "WordCard") == "she", "item 2 badge shows she")
	_check(_sentence_text(screen) == "She can run.", "item 2 sentence displayed")
	_check(_target_token_texts(screen) == ["she"], "item 2 highlights she (not an earlier word)")
	_check(_text_of(screen, "ItemLabel") == "Item 2 of 20", "item indicator reads Item 2 of 20")

	# PREVIOUS returns to item 1, silently.
	await _click_named(screen, "PreviousButton")
	_check(int(screen.get("previous_press_count")) == 1, "PREVIOUS counted once")
	_check(int(screen.get("item_index")) == 0, "PREVIOUS returns to item 1")
	_check(_text_of(screen, "WordCard") == "her", "back on item 1 badge her")
	_check(str(screen.get("last_audio_request")) == "", "PREVIOUS does not auto-speak")

	# Walk the whole sequence: every word/sentence/highlight matches, FINISH at 20.
	for expected_index: int in range(1, TOTAL):
		await _click_named(screen, "NextButton")
		var exp: Dictionary = EXPECTED[expected_index] as Dictionary
		_check(int(screen.get("item_index")) == expected_index, "advanced to item %d" % (expected_index + 1))
		_check(_text_of(screen, "WordCard") == str(exp.get("word", "")), "item %d badge word" % (expected_index + 1))
		_check(_sentence_text(screen) == str(exp.get("sentence", "")), "item %d sentence" % (expected_index + 1))
		_check(_target_token_texts(screen) == [str(exp.get("word", ""))], "item %d highlight" % (expected_index + 1))
		_check(_text_of(screen, "ItemLabel") == "Item %d of 20" % (expected_index + 1), "item %d indicator" % (expected_index + 1))
	_check(_text_of(screen, "NextButton") == "FINISH", "item 20 NEXT becomes FINISH")
	_check(bool(screen.get("completed")) == false, "not complete before FINISH")
	await _free_screen(screen)


func _test_completion_and_save() -> void:
	_reset_player()
	# Earlier Farm steps must survive a Gym LEARN run untouched.
	GameState.record_word_trail_step("farm", "step1", 20, 20, [])
	GameState.record_word_trail_step("farm", "step2", 19, 20, ["we"])
	GameState.record_word_trail_step("farm", "step3", 19, 20, ["we"])
	var stars_before: int = GameState.stars

	var screen: Control = await _make_screen()
	await _click_named(screen, "StartButton")
	for step_index: int in TOTAL:
		await _click_named(screen, "NextButton")

	_check(bool(screen.get("completed")), "FINISH on item 20 completes the activity")
	_check_gym_backdrop(screen, "completion:")
	_check_gym_avatar(screen, "GymGirlAvatar", "girl", false)
	_check_gym_avatar(screen, "GymBoyAvatar", "boy", false)
	_check(screen.find_child("CompletionPanel", true, false) != null, "completion panel is shown")
	_check(_text_of(screen, "CompletionTitle").find("LEARNING COMPLETED!") != -1, "completion title")
	_check(_text_of(screen, "CompletionScore") == "20 / 20 ITEMS", "completion shows 20 / 20 ITEMS")
	_check(_text_of(screen, "CompletionSubtitle").find("practiced all 20") != -1, "completion encouragement shown")
	for word: String in TARGET_WORDS:
		_check(screen.find_child("CompletionChip_%s" % word, true, false) != null,
			"completion chip '%s' exists" % word)
	_check(screen.find_child("PracticeAgainButton", true, false) != null, "PRACTICE AGAIN action exists")
	_check(screen.find_child("BackToGymButton", true, false) != null, "BACK TO GYM return action exists")

	# Save/progression integration: gymnasium step1 recorded, nothing else changed.
	_check(GameState.word_trail_step_completed("gymnasium", "step1"), "gym step1 recorded as completed")
	var rec: Dictionary = GameState.word_trail_step("gymnasium", "step1")
	_check(int(rec.get("correct", 0)) == 20, "gym step1 stored correct is 20")
	_check(int(rec.get("total", 0)) == 20, "gym step1 stored total is 20")
	_check(int(rec.get("attempts", 0)) >= 1, "gym step1 attempts recorded")
	_check((rec.get("missed", []) as Array).is_empty(), "LEARN records no missed words")
	_check(GameState.stars == stars_before, "LEARN awards no stars")
	_check(not GameState.is_mission_completed("gymnasium"), "LEARN does not complete the Gymnasium")
	_check(not GameState.is_mission_completed("farm"), "LEARN does not complete the Farm")
	var farm1: Dictionary = GameState.word_trail_step("farm", "step1")
	_check(int(farm1.get("correct", 0)) == 20 and int(farm1.get("total", 0)) == 20, "Farm LEARN record untouched")
	var farm2: Dictionary = GameState.word_trail_step("farm", "step2")
	_check(int(farm2.get("correct", 0)) == 19 and int(farm2.get("total", 0)) == 20, "Farm EXPLORE record untouched")
	var farm3: Dictionary = GameState.word_trail_step("farm", "step3")
	_check(int(farm3.get("correct", 0)) == 19 and int(farm3.get("total", 0)) == 20, "Farm SIMULATE record untouched")

	# Back navigation is suppressed in tests: counters move, the screen survives.
	var home_before: int = int(screen.get("home_press_count"))
	await _click_named(screen, "BackToGymButton")
	_check(int(screen.get("home_press_count")) == home_before + 1, "BACK TO GYM counted under suppression")
	_check(is_instance_valid(screen) and screen.find_child("CompletionPanel", true, false) != null,
		"suppressed navigation keeps the screen in the tree")
	await _free_screen(screen)


func _test_replay_reset() -> void:
	_reset_player()
	var screen: Control = await _make_screen()
	await _click_named(screen, "StartButton")
	for step_index: int in TOTAL:
		await _click_named(screen, "NextButton")
	_check(bool(screen.get("completed")), "first run completes")
	var rec1: Dictionary = GameState.word_trail_step("gymnasium", "step1")
	var attempts1: int = int(rec1.get("attempts", 0))

	await _click_named(screen, "PracticeAgainButton")
	_check(bool(screen.get("completed")) == false, "replay clears completion")
	_check(int(screen.get("item_index")) == 0, "replay resets to item 1")
	_check(_text_of(screen, "WordCard") == "her", "replay badge shows her")
	_check(str(screen.get("last_audio_request")) == "", "replay resets the audio request")

	for step_index: int in TOTAL:
		await _click_named(screen, "NextButton")
	_check(bool(screen.get("completed")), "replay run completes again")
	var rec2: Dictionary = GameState.word_trail_step("gymnasium", "step1")
	_check(int(rec2.get("correct", 0)) == 20, "best stored score stays 20 after replay")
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
		for node_name: String in ["IntroSessionLabel", "StartButton", "HomeButton", "WelcomeLabel",
				"ObjectiveLabel", "InstructionText1", "TargetChip_her"]:
			_check(screen.find_child(node_name, true, false) != null,
				"%dx%d: %s exists on the intro" % [int(res.x), int(res.y), node_name])
		await _click_named(screen, "StartButton")
		for node_name: String in ["WordCard", "SpeakerButton", "SentenceTokens", "NextButton",
				"PreviousButton", "ItemLabel", "HomeButton", "WordPalette", "GirlFlank", "BoyFlank",
				"GymBackdrop", "GymGirlAvatar", "GymBoyAvatar", "GymInterior"]:
			_check(screen.find_child(node_name, true, false) != null,
				"%dx%d: %s exists in play" % [int(res.x), int(res.y), node_name])
		_check(_badge_texts(screen) == TARGET_WORDS,
			"%dx%d: all five bottom badges are shown" % [int(res.x), int(res.y)])
		# One build-once 3D backdrop: rebuilds must never duplicate the gym/world.
		var gym_count: int = 0
		for node: Node in screen.find_children("*", "Node3D", true, false):
			if str(node.name) == "GymInterior":
				gym_count += 1
		_check(gym_count == 1,
			"%dx%d: exactly one GymInterior is built" % [int(res.x), int(res.y)])
		_check(screen.find_children("*", "SubViewportContainer", true, false).size() == 1,
			"%dx%d: exactly one presentation SubViewportContainer" % [int(res.x), int(res.y)])
		var word_card: Button = screen.find_child("WordCard", true, false) as Button
		if word_card != null:
			_check(word_card.custom_minimum_size.y >= 88.0,
				"%dx%d: main badge meets the 88px touch target" % [int(res.x), int(res.y)])
		var speaker: Button = screen.find_child("SpeakerButton", true, false) as Button
		if speaker != null:
			_check(speaker.custom_minimum_size.x >= 88.0 and speaker.custom_minimum_size.y >= 88.0,
				"%dx%d: speaker meets the 88px touch target" % [int(res.x), int(res.y)])
		var badge: Button = _find_badge(screen, "her")
		if badge != null:
			_check(badge.custom_minimum_size.x >= 88.0 and badge.custom_minimum_size.y >= 88.0,
				"%dx%d: bottom badges meet the 88px touch target" % [int(res.x), int(res.y)])
		await _free_screen(screen)
	get_viewport().content_scale_size = Vector2i(1280, 720)
