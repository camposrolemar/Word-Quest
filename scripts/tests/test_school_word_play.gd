extends Node
## Headless regression checks for SESSION 8 SCHOOL / Activity 4 - PLAY:
## Maglambing Word Quest Final Challenge (the 20-item final quest).
##
## Verifies: routing (hosted + self-navigating + hub route); the five stages
## and their 5/5/4/3/3 item split with all ten review words targeted; the
## exact story passage and required example items; Zira female word audio
## with speakers that never solve or score; wrong taps locking only the tapped
## choice; first-attempt scoring; per-word mastery (a missed word needs
## practice even if later items are correct); the single step4 record with
## stars and destination completion; missed-word practice that never
## re-records; play-again replay; and responsive fit with a pinned NEXT
## footer at desktop and mobile landscape sizes.

const SCREEN_SCENE: String = "res://scenes/ui/SchoolWordPlay.tscn"
const TOTAL: int = 20
const TARGET_WORDS: Array[String] = ["I", "a", "the", "we", "can", "help", "said", "they", "is", "it"]
const STORY_PASSAGE: String = "At school, Jelian shared her story. They read how she returned the purse. 'We can help,' said Jelian. She returned it to Lola Nena. It is a good choice, and they are proud of her."

var _errors: Array[String] = []


func _ready() -> void:
	ActivityReviewMode.set_test_override(false)
	SchoolWordPlay.suppress_navigation = true
	GameState.reset_progress()
	GameState.set_profile("Tester", "boy")
	await get_tree().process_frame

	_test_route_wiring()
	await _test_direct_entry()
	await _test_content()
	await _test_first_item_flow()
	await _test_full_run_practice_and_replay()
	await _test_audio_acceptance()
	await _test_audio_unavailable()
	await _test_responsive()

	SchoolWordPlay.suppress_navigation = false
	ActivityReviewMode.clear_test_override()
	if _errors.is_empty():
		print("RESULT: PASS - School Play completes all 20 final-quest items with honest mastery.")
		get_tree().quit(0)
	else:
		for err: String in _errors:
			print("   FAIL %s" % err)
		print("RESULT: FAIL - %d School Play error(s)." % _errors.size())
		get_tree().quit(1)


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_errors.append(msg)


func _text_of(screen: Node, node_name: String) -> String:
	var node: Node = screen.find_child(node_name, true, false)
	if node is Label:
		return (node as Label).text
	if node is Button:
		return (node as Button).text
	return ""


func _frames(count: int) -> void:
	for _i: int in count:
		await get_tree().process_frame


func _test_route_wiring() -> void:
	_check(ActivityOverlay3D.HOSTED_SCREENS.has(SCREEN_SCENE), "Play registered in HOSTED_SCREENS")
	_check(ActivityOverlay3D.SELF_NAVIGATING_SCREENS.has(SCREEN_SCENE), "Play registered in SELF_NAVIGATING_SCREENS")
	_check(ResourceLoader.exists(SCREEN_SCENE), "Play scene exists")
	var session: Node = load("res://scenes/ui/WordTrailSession.tscn").instantiate()
	_check(session.has_method("_open_school_play"), "WordTrailSession has school step4 route method")
	_check(str(session.get("SCHOOL_PLAY_SCENE")) == SCREEN_SCENE, "WordTrailSession SCHOOL_PLAY_SCENE points at the new screen")
	session.free()


## Direct entry (entry_view = "step4", the WordTrailSession static contract)
## must open this dedicated screen through the real overlay return-host
## round trip, not the generic three-item renderer, and its BACK must return
## to the School hub. Navigation is not suppressed here (the overlay is the
## SceneRouter return host); it is restored afterwards.
func _test_direct_entry() -> void:
	_reset_player()
	if not GameState.unlocked_locations.has("school"):
		GameState.unlocked_locations.append("school")
	SchoolWordPlay.suppress_navigation = false
	var overlay: ActivityOverlay3D = ActivityOverlay3D.new()
	overlay.name = "ActivityOverlay"
	get_tree().root.add_child(overlay)
	WordTrailSession.entry_location = "school"
	WordTrailSession.entry_view = "step4"
	_check(overlay.open("school"), "direct entry: overlay opens the school hub")
	await _wait_for_hosted(overlay, SCREEN_SCENE)
	_check(overlay.hosted_screen() == SCREEN_SCENE,
		"direct entry opens SchoolWordPlay (got %s)" % overlay.hosted_screen())
	var dedicated: Control = overlay.get("_screen") as Control
	_check(dedicated != null and dedicated.scene_file_path == SCREEN_SCENE,
		"direct entry hosts the dedicated screen")
	if dedicated != null:
		_check((dedicated.get("items") as Array).size() == TOTAL,
			"direct-entry screen carries all 20 final-quest items")
		dedicated.call("_on_back_pressed")
		await _wait_for_hosted(overlay, "res://scenes/ui/WordTrailSession.tscn")
		_check(overlay.hosted_screen() == "res://scenes/ui/WordTrailSession.tscn",
			"direct-entry BACK returns to the School hub")
		var hub: Control = overlay.get("_screen") as Control
		if hub != null:
			_check(str(hub.get("_view")) == "hub", "hub restarts on its hub view after direct entry")
	overlay.close()
	await _frames(3)
	_check(not SceneRouter.has_return_host(), "direct entry: overlay hands navigation back on close")
	_check(not GameState.word_trail_step_completed("school", "step4"),
		"direct entry alone records no completion")
	SchoolWordPlay.suppress_navigation = true


func _wait_for_hosted(overlay: ActivityOverlay3D, path: String) -> void:
	for _frame: int in 600:
		if overlay.hosted_screen() == path:
			return
		await get_tree().process_frame


func _reset_player() -> void:
	GameState.reset_progress()
	GameState.set_profile("Tester", "boy")


func _make_screen() -> Control:
	var screen: Control = load(SCREEN_SCENE).instantiate() as Control
	add_child(screen)
	await _frames(8)
	return screen


func _free_screen(screen: Control) -> void:
	if screen != null and is_instance_valid(screen):
		screen.queue_free()
		await _frames(3)


func _click_named(screen: Node, node_name: String) -> bool:
	var button: Button = screen.find_child(node_name, true, false) as Button
	if button == null:
		return false
	button.pressed.emit()
	await _frames(2)
	return true


func _voice_stream() -> AudioStream:
	var am: Node = get_node_or_null("/root/AudioManager")
	if am == null:
		return null
	var player: Node = am.get_node_or_null("VoicePlayer")
	if player is AudioStreamPlayer:
		return (player as AudioStreamPlayer).stream
	return null


func _check_school_backdrop(screen: Node, label: String) -> void:
	var backdrop: Node = screen.find_child("SchoolBackdrop", true, false)
	_check(backdrop is SubViewportContainer, "%s SchoolBackdrop is a SubViewportContainer" % label)
	if backdrop is Control:
		_check((backdrop as Control).mouse_filter == Control.MOUSE_FILTER_IGNORE,
			"%s SchoolBackdrop ignores mouse input" % label)
	var viewport: SubViewport = screen.find_child("SchoolBackdropViewport", true, false) as SubViewport
	_check(viewport != null, "%s school viewport exists" % label)
	if viewport != null:
		_check(viewport.own_world_3d, "%s school viewport owns its world" % label)
		_check(viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS,
			"%s school viewport updates always (idle animation)" % label)
	_check(screen.find_child("SchoolCampus", true, false) != null, "%s real SchoolCampus was built" % label)
	for rig_name: String in ["GuideAvatar", "Classmate1", "Classmate2", "Classmate3"]:
		var rig: Node = screen.find_child(rig_name, true, false)
		_check(rig != null, "%s %s exists" % [label, rig_name])
		if rig != null:
			_check(rig is Player3D, "%s %s is a Player3D" % [label, rig_name])
			_check(bool(rig.get("control_enabled")) == false, "%s %s control disabled" % [label, rig_name])
			if viewport != null:
				_check(rig.get_viewport() == viewport, "%s %s lives inside the school viewport" % [label, rig_name])
	_check(screen.find_child("GuideFlank", true, false) != null, "%s GuideFlank reserve exists" % label)


func _test_content() -> void:
	_reset_player()
	var screen: Control = await _make_screen()

	_check(_text_of(screen, "SessionLabel") == "SESSION 8", "header shows Session 8")
	_check(_text_of(screen, "SchoolLabel") == "MAGLAMBING INTEGRATED SCHOOL", "header shows the school name")
	_check(_text_of(screen, "StepLabel").find("STEP 4") != -1, "header shows STEP 4")
	_check(_text_of(screen, "TitleLabel") == "Final Word Quest", "header subtitle is exact")
	_check(_text_of(screen, "ProgressLabel") == "0 / 20", "quest progress starts at 0 / 20")
	_check(_text_of(screen, "ScoreLabel") == "Score: 0", "score plaque starts at 0")
	for index: int in 6:
		_check(screen.find_child("InstructionText%d" % (index + 1), true, false) != null,
			"instruction %d is shown" % (index + 1))
	_check(_text_of(screen, "ChallengeText").find("ten review words") != -1,
		"final challenge reminder lists the ten words")
	_check(str(screen.get("story_passage")) == STORY_PASSAGE, "the full story passage is exact")
	for stage: int in range(1, 6):
		_check(screen.find_child("StageChip%d" % stage, true, false) != null,
			"stage chip %d is shown" % stage)
	for word: String in TARGET_WORDS:
		_check(screen.find_child("WordProgress_%s" % word.to_lower(), true, false) != null,
			"progress chip for '%s' exists" % word)
		_check(str(screen.call("word_status", word)) == "not_yet",
			"'%s' starts as not yet practiced" % word)
	_check(screen.find_child("YourProgressPanel", true, false) != null, "progress panel exists")

	var items: Array = screen.get("items") as Array
	_check(items.size() == TOTAL, "exactly 20 final-quest items (got %d)" % items.size())
	var stage_counts: Dictionary = {}
	var covered: Dictionary = {}
	for index: int in items.size():
		var item: Dictionary = items[index] as Dictionary
		var stage: int = int(item.get("stage", 0))
		stage_counts[stage] = int(stage_counts.get(stage, 0)) + 1
		covered[str(item.get("word_key", ""))] = true
		match str(item.get("kind", "")):
			"listen_choice", "fill_blank", "question":
				var choices: Array = item.get("choices", []) as Array
				_check(choices.size() == 3, "item %d has three choices" % (index + 1))
				_check(int(item.get("answer_index", -1)) >= 0 and int(item.get("answer_index", -1)) < 3,
					"item %d answer slot is valid" % (index + 1))
			"find_word", "story_find":
				_check(not str(item.get("answer", "")).is_empty(), "item %d has an answer word" % (index + 1))
	_check(int(stage_counts.get(1, 0)) == 5, "stage 1 Listen and Choose has 5 items")
	_check(int(stage_counts.get(2, 0)) == 5, "stage 2 Find the Word has 5 items")
	_check(int(stage_counts.get(3, 0)) == 4, "stage 3 Complete the Sentence has 4 items")
	_check(int(stage_counts.get(4, 0)) == 3, "stage 4 Read the Story has 3 items")
	_check(int(stage_counts.get(5, 0)) == 3, "stage 5 Answer the Question has 3 items")
	for word: String in TARGET_WORDS:
		_check(bool(covered.get(word.to_lower(), false)), "the quest targets '%s'" % word)

	# Required examples from the task / reference.
	var first: Dictionary = items[0] as Dictionary
	_check(str(first.get("kind", "")) == "listen_choice" and str(first.get("answer", "")) == "they",
		"first item listens for 'they'")
	_check(str((items[10] as Dictionary).get("sentence", "")) == "It ___ a good place.",
		"stage 3 first item is the reference sentence")
	_check(str((items[11] as Dictionary).get("sentence", "")) == "It ___ a purse."
		and str((items[11] as Dictionary).get("answer", "")) == "is",
		"stage 3 second item completes 'It ___ a purse.' with 'is'")
	var last: Dictionary = items[TOTAL - 1] as Dictionary
	_check(str(last.get("question", "")) == "How did Jelian help Lola Nena?"
		or str((items[17] as Dictionary).get("question", "")) == "How did Jelian help Lola Nena?",
		"stage 5 asks how Jelian helped Lola Nena")
	var q1: Dictionary = items[17] as Dictionary
	_check(str(q1.get("answer", "")) == "She returned the purse.", "stage 5 correct answer is returning the purse")
	# Hardening audit: "They" also fits "___ read a story together.", so the
	# distractors are non-subject review words and only "We" is grammatical.
	var fill_last: Dictionary = items[13] as Dictionary
	_check(str(fill_last.get("answer", "")) == "We"
		and not (fill_last.get("choices", []) as Array).has("They"),
		"stage 3 last item has exactly one grammatical answer")

	_check(_text_of(screen, "StageTitleLabel") == "1. Listen and Choose", "stage banner names stage 1")
	var back_button: Button = screen.find_child("BackButton", true, false) as Button
	_check(back_button != null and back_button.text.find("BACK") != -1,
		"BACK button with label exists")
	var back_in_header: bool = false
	var back_cursor: Node = back_button
	while back_cursor != null:
		if back_cursor.name == "HeaderRow":
			back_in_header = true
			break
		back_cursor = back_cursor.get_parent()
	_check(back_in_header, "BACK lives in the header's upper-left")
	_check((screen.find_children("BackButton", "", true, false) as Array).size() == 1,
		"exactly one BACK button (old footer BACK removed)")
	_check(_text_of(screen, "QuestionLabel") == "Tap the word you hear.",
		"level-1 question banner shows the stage 1 question")
	_check(screen.find_child("SupportLabel", true, false) == null,
		"no redundant supporting-instruction line under the question")
	_check(screen.find_child("FooterGuidance", true, false) == null,
		"no redundant bottom guidance strip (footer is BACK/NEXT only)")
	var question_node: Label = screen.find_child("QuestionLabel", true, false) as Label
	var activity_node: Label = screen.find_child("ActivityLabel", true, false) as Label
	_check(question_node != null and activity_node != null
		and question_node.get_theme_font_size("font_size") > activity_node.get_theme_font_size("font_size"),
		"question text is larger than the activity label")
	_check(question_node != null
		and question_node.get_theme_color("font_color") == Color(0.090, 0.196, 0.302),
		"question text uses the deep navy emphasis color")
	var in_identifier: bool = false
	var cursor: Node = activity_node
	while cursor != null:
		if cursor.name == "ActivityIdentifier":
			in_identifier = true
			break
		cursor = cursor.get_parent()
	_check(in_identifier and activity_node != null
		and (activity_node.get_parent() == null or activity_node.get_parent().name != "PromptRow"),
		"activity identifier is its own row, separate from the question panel")
	_check(_text_of(screen, "ActivityLabel") == "LISTEN AND CHOOSE",
		"stage 1 carries its explicit activity label")
	_check(_text_of(screen, "StageOfLabel") == "STAGE 1 OF 5",
		"stage 1 carries its stage-of label")
	_check(screen.find_child("ChoiceButton_0", true, false) != null, "stage 1 choice buttons exist")
	_check(screen.find_child("SpeakerButton", true, false) != null, "speaker button exists")
	_check(screen.find_child("GamePanel", true, false) != null, "game panel exists")
	_check(screen.find_child("NextButton", true, false) != null, "NEXT is present")
	var next_button: Button = screen.find_child("NextButton", true, false) as Button
	_check(next_button != null and next_button.disabled, "NEXT starts disabled")
	_check(bool((screen.get("layout_metrics") as Dictionary).get("fits", false)),
		"the play screen fits at design size without scrolling")
	_check_school_backdrop(screen, "play:")
	await _free_screen(screen)


func _token_index_for(screen: Control, word: String, skip_first: bool = false) -> int:
	var tokens: Array = screen.get("_tokens") as Array
	var seen: bool = false
	for entry: Dictionary in tokens:
		if str(entry.get("word", "")) != word.to_lower():
			continue
		if skip_first and not seen:
			seen = true
			continue
		return int(entry.get("index", -1))
	return -1


func _wrong_token_index(screen: Control) -> int:
	var tokens: Array = screen.get("_tokens") as Array
	var target: String = str((screen.call("current_item") as Dictionary).get("answer", "")).to_lower()
	for entry: Dictionary in tokens:
		if str(entry.get("word", "")) != target:
			return int(entry.get("index", -1))
	return -1


func _solve_current(screen: Control, miss_first: bool) -> void:
	var kind: String = str(screen.call("current_kind"))
	match kind:
		"listen_choice", "fill_blank", "question":
			var item: Dictionary = screen.call("current_item") as Dictionary
			var answer: int = int(item.get("answer_index", 0))
			if miss_first:
				screen.call("_on_choice_pressed", (answer + 1) % 3)
				await _frames(2)
			screen.call("_on_choice_pressed", answer)
			await _frames(2)
		"find_word", "story_find":
			if miss_first:
				var wrong: int = _wrong_token_index(screen)
				if wrong >= 0:
					screen.call("_on_token_pressed", wrong)
					await _frames(2)
			var target: String = str((screen.call("current_item") as Dictionary).get("answer", ""))
			screen.call("_on_token_pressed", _token_index_for(screen, target))
			await _frames(2)


func _advance(screen: Control) -> void:
	screen.call("_on_next_pressed")
	await _frames(3)


func _test_first_item_flow() -> void:
	_reset_player()
	var screen: Control = await _make_screen()

	_check(int(screen.get("auto_speak_count")) == 1, "the stage 1 word autoplays exactly once")
	_check(str(screen.get("last_audio_request")) == "they", "autoplay speaks the first word")
	_check(_voice_stream() == Session1Audio.simulate_word_stream("they"),
		"autoplay uses the Zira female recording")

	# Speaker purity: listening again must never answer or score.
	await _click_named(screen, "SpeakerButton")
	_check(not bool(screen.get("item_solved")), "speaker does not solve the item")
	_check(int(screen.get("score")) == 0, "speaker does not score")
	_check(_text_of(screen, "ProgressLabel") == "0 / 20", "speaker does not advance progress")
	_check(str(screen.get("last_audio_request")) == "they", "speaker replays the word")

	# Wrong choice locks only itself and marks the word for practice.
	screen.call("_on_choice_pressed", 1)
	await _frames(2)
	_check(not bool(screen.get("item_solved")), "wrong choice does not solve")
	_check(str(screen.call("word_status", "they")) == "practice", "a missed first try marks 'they' for practice")
	var wrong_button: Button = screen.find_child("ChoiceButton_1", true, false) as Button
	_check(wrong_button != null and wrong_button.disabled, "wrong choice locks only itself")
	_check(_text_of(screen, "ProgressLabel") == "0 / 20", "wrong choice leaves progress at 0 / 20")

	# Correct choice completes the item without a point (first try was missed).
	screen.call("_on_choice_pressed", 0)
	await _frames(2)
	_check(bool(screen.get("item_solved")), "correct choice solves the item")
	_check(int(screen.get("score")) == 0, "a retry earns no point")
	_check(_text_of(screen, "ProgressLabel") == "1 / 20", "progress reads 1 / 20 after solving")
	_check(_text_of(screen, "WordStatus_they") == "!", "progress panel flags 'they' as needing practice")
	var next_button: Button = screen.find_child("NextButton", true, false) as Button
	_check(next_button != null and not next_button.disabled, "NEXT enables once solved")

	await _advance(screen)
	_check(int(screen.get("item_index")) == 1, "NEXT advances to the second item")
	_check(_text_of(screen, "StageTitleLabel") == "1. Listen and Choose", "still in stage 1")
	await _free_screen(screen)


func _test_full_run_practice_and_replay() -> void:
	_reset_player()
	var screen: Control = await _make_screen()
	# Miss item 1 (they) and item 7 (the, stage 2); everything else first try.
	for index: int in TOTAL:
		if index == 14:
			_check(screen.find_child("SchoolStoryVignette_A", true, false) != null,
				"stage 4 shows a live 3D story vignette")
			_check(screen.find_child("SchoolStoryScene_A", true, false) != null,
				"stage 4 vignette hosts the story mini-scene")
		if index >= 17:
			# Let the freshly built cards finish their container sort before
			# measuring rects (get_global_rect can lag a frame behind).
			await _frames(10)
			# Every Stage 5 answer sentence must sit entirely inside its card.
			for slot_letter: String in ["A", "B", "C"]:
				var card: Control = screen.find_child("ChoiceCard_%s" % slot_letter, true, false) as Control
				var answer_text: Label = screen.find_child("ChoiceText_%s" % slot_letter, true, false) as Label
				_check(card != null and answer_text != null, "stage 5 card %s has answer text" % slot_letter)
				if card != null and answer_text != null:
					var card_rect: Rect2 = card.get_global_rect()
					var text_rect: Rect2 = answer_text.get_global_rect()
					_check(text_rect.end.y <= card_rect.end.y + 1.0 and text_rect.end.x <= card_rect.end.x + 1.0
						and text_rect.position.y >= card_rect.position.y - 1.0,
						"stage 5 answer %s text fits inside its card (text %s in card %s)"
						% [slot_letter, str(text_rect), str(card_rect)])
			var expected_c: String = str((screen.call("current_item") as Dictionary).get("choices", [])[2])
			_check(_text_of(screen, "ChoiceText_C") == expected_c,
				"longest answer sentence is shown in full (no truncation)")
		if index == 17:
			_check(_text_of(screen, "QuestionLabel") == "How did Jelian help Lola Nena?",
				"stage 5 question banner carries the comprehension question")
			var badge_a: Control = screen.find_child("ChoiceBadge_A", true, false) as Control
			_check(badge_a != null and badge_a.custom_minimum_size.x >= 34.0,
				"stage 5 letter badges are prominent (desktop >= 34px)")
			_check(_text_of(screen, "MultipleChoiceLabel") == "MULTIPLE CHOICE",
				"stage 5 shows the MULTIPLE CHOICE heading")
			_check(_text_of(screen, "ActivityLabel") == "ANSWER THE QUESTION",
				"stage 5 carries its explicit activity label")
			_check(_text_of(screen, "StageOfLabel") == "STAGE 5 OF 5",
				"stage 5 carries its stage-of label")
			var heights: Array[float] = []
			for letter2: String in ["A", "B", "C"]:
				var c: Control = screen.find_child("ChoiceCard_%s" % letter2, true, false) as Control
				heights.append(c.get_global_rect().size.y if c != null else -1.0)
			_check(heights[0] > 0.0 and absf(heights[0] - heights[1]) <= 1.0 and absf(heights[1] - heights[2]) <= 1.0,
				"stage 5 cards have identical heights (got %s)" % str(heights))
			var card_b: Node = screen.find_child("SchoolStoryVignette_B", true, false)
			_check(card_b != null and str(card_b.call("scene_kind")) == "return",
				"stage 5 card B shows the returning-the-purse scene (got %s)"
				% (str(card_b.call("scene_kind")) if card_b != null else "missing"))
			var card_a: Node = screen.find_child("SchoolStoryVignette_A", true, false)
			_check(card_a != null and str(card_a.call("scene_kind")) == "keep",
				"stage 5 card A shows the keeping-the-purse scene (got %s)"
				% (str(card_a.call("scene_kind")) if card_a != null else "missing"))
			var card_c: Node = screen.find_child("SchoolStoryVignette_C", true, false)
			_check(card_c != null and str(card_c.call("scene_kind")) == "throw",
				"stage 5 card C shows the throwing-the-purse scene (got %s)"
				% (str(card_c.call("scene_kind")) if card_c != null else "missing"))
		if index == 18:
			var qa: Node = screen.find_child("SchoolStoryVignette_A", true, false)
			var qb: Node = screen.find_child("SchoolStoryVignette_B", true, false)
			var qc: Node = screen.find_child("SchoolStoryVignette_C", true, false)
			_check(qa != null and str(qa.call("scene_kind")) == "lola", "Q19 card A shows Lola")
			_check(qb != null and str(qb.call("scene_kind")) == "speak", "Q19 card B shows Jelian speaking")
			_check(qc != null and str(qc.call("scene_kind")) == "shop", "Q19 card C shows the adult shopkeeper")
		if index == 19:
			var qa2: Node = screen.find_child("SchoolStoryVignette_A", true, false)
			var qb2: Node = screen.find_child("SchoolStoryVignette_B", true, false)
			var qc2: Node = screen.find_child("SchoolStoryVignette_C", true, false)
			_check(qa2 != null and str(qa2.call("scene_kind")) == "return", "Q20 card A shows the return")
			_check(qb2 != null and str(qb2.call("scene_kind")) == "ball", "Q20 card B shows the kept ball")
			_check(qc2 != null and str(qc2.call("scene_kind")) == "throwbook", "Q20 card C shows the thrown book")
			for letter: String in ["A", "B", "C"]:
				_check(screen.find_child("SchoolStoryVignette_%s" % letter, true, false) != null,
					"stage 5 card %s shows a 3D vignette" % letter)
		if index == 10:
			_check(screen.find_child("BlankLine", true, false) != null,
				"fill blank is a drawn continuous line control")
			var blank_now: Label = screen.find_child("BlankLabel", true, false) as Label
			_check(blank_now != null and blank_now.text.is_empty() and not blank_now.visible,
				"blank shows no underscore glyphs and no revealed word before answering")
		await _solve_current(screen, index == 0 or index == 6)
		if index == 10:
			_check(_text_of(screen, "BlankLabel") == "is", "correct fill writes 'is' into the blank")
			var blank_done: Label = screen.find_child("BlankLabel", true, false) as Label
			_check(blank_done != null and blank_done.visible, "correct fill reveals the word over the line")
		await _advance(screen)
		if index == 4:
			_check(_text_of(screen, "StageBadgeLabel1") == "✓", "stage 1 badge ticks when its items are done")

	_check(bool(screen.get("completed")), "the run reaches the completion report")
	_check(screen.find_child("CompletionPanel", true, false) != null, "completion panel is shown")
	_check(screen.find_child("CompletionTrophy", true, false) != null, "celebration trophy is shown")
	_check(_text_of(screen, "CompletionTitle") == "GREAT JOB!", "completion celebrates the learner")
	_check(_text_of(screen, "CompletionScore") == "Correct answers: 18 / 20", "completion shows 18 correct")
	_check(_text_of(screen, "CompletionStats").find("Incorrect answers: 2") != -1, "completion shows 2 incorrect")
	_check(_text_of(screen, "CompletionStats").find("Accuracy: 90%") != -1, "completion shows 90% accuracy")
	_check(_text_of(screen, "CompletionStarsEarned") == "Stars earned: 3 / 3", "18 / 20 earns 3 stars")

	var record: Dictionary = GameState.word_trail_step("school", "step4")
	_check(GameState.word_trail_step_completed("school", "step4"), "step4 is recorded")
	_check(int(record.get("correct", 0)) == 18, "stored step4 correct is first-try 18")
	_check(int(record.get("total", 0)) == TOTAL, "stored step4 total is 20")
	_check(int(record.get("attempts", 0)) == 1, "step4 is recorded exactly once")
	var missed_stored: Array = record.get("missed", []) as Array
	_check(missed_stored.has("they") and missed_stored.has("the"), "stored missed names they and the")
	_check(GameState.is_mission_completed("school"), "PLAY completes the School destination")
	_check(GameState.best_stars("school") == 3, "stored best stars are 3")
	_check(not GameState.word_trail_step_completed("school", "step3"), "PLAY does not touch step3")
	_check(not GameState.word_trail_step_completed("school", "step1"), "PLAY does not touch step1")
	_check(not GameState.word_trail_step_completed("school", "step2"), "PLAY does not touch step2")

	# Mastery report: only the two missed words need practice.
	_check(screen.find_child("PracticeChip_they", true, false) != null, "report lists they to practice")
	_check(screen.find_child("PracticeChip_the", true, false) != null, "report lists the to practice")
	for word: String in TARGET_WORDS:
		if word == "they" or word == "the":
			continue
		_check(screen.find_child("MasteredChip_%s" % word.to_lower(), true, false) != null,
			"report lists '%s' as mastered" % word)
	_check(screen.find_child("PracticeMissedButton", true, false) != null, "missed-word practice is offered")

	# Practice the missed words: must never re-record completion.
	var attempts_before: int = int(record.get("attempts", 0))
	await _click_named(screen, "PracticeMissedButton")
	_check(bool(screen.get("in_practice")), "practice mode starts")
	_check((screen.get("practice_items") as Array).size() == 2, "practice covers the two missed words")
	_check(_text_of(screen, "StageTitleLabel") == "Practice Missed Words", "practice banner is shown")
	for _i: int in 2:
		await _solve_current(screen, false)
		await _advance(screen)
	_check(bool(screen.get("completed")), "finishing practice returns to the report")
	_check(screen.find_child("CompletionPracticeNote", true, false) != null, "report notes the practice")
	var record_after_practice: Dictionary = GameState.word_trail_step("school", "step4")
	_check(int(record_after_practice.get("attempts", 0)) == attempts_before,
		"practice does not duplicate the completion record")
	_check(int(record_after_practice.get("correct", 0)) == 18, "practice does not change the stored score")

	# Play again: a fresh perfect run records a new attempt and raises the best.
	await _click_named(screen, "PracticeAgainButton")
	_check(not bool(screen.get("completed")), "PLAY AGAIN clears completion")
	_check(int(screen.get("score")) == 0, "PLAY AGAIN resets the score")
	_check(_text_of(screen, "ProgressLabel") == "0 / 20", "PLAY AGAIN resets progress")
	_check(str(screen.call("word_status", "they")) == "not_yet", "PLAY AGAIN resets word mastery")
	for index: int in TOTAL:
		await _solve_current(screen, false)
		await _advance(screen)
	_check(bool(screen.get("completed")), "a perfect replay completes")
	var record2: Dictionary = GameState.word_trail_step("school", "step4")
	_check(int(record2.get("attempts", 0)) == attempts_before + 1, "each finished run records one new attempt")
	_check(int(record2.get("correct", 0)) == TOTAL, "a perfect run improves the stored best to 20")
	_check(screen.find_child("PracticeMissedButton", true, false) == null,
		"a perfect run offers no missed-word practice")
	await _free_screen(screen)


## Audio acceptance: every target word has a recorded Zira clip, the female
## picker prefers Zira and rejects male-only lists, repeated speaker presses
## only replay sound, the Stage 3 speaker never says the answer, and the
## story-sentence fallback changes no activity state.
func _test_audio_acceptance() -> void:
	_reset_player()
	var screen: Control = await _make_screen()

	for word: String in TARGET_WORDS:
		_check(Session1Audio.has_simulate_word(word), "recorded Zira clip exists for '%s'" % word)
		_check(Session1Audio.simulate_word_stream(word) != null, "Zira stream loads for '%s'" % word)

	var zira_id: String = WordTrailAudio.find_female_voice_id([
		{"id": "Microsoft David en-US", "name": "Microsoft David", "language": "en-US"},
		{"id": "Microsoft Zira en-US", "name": "Microsoft Zira", "language": "en-US"},
	])
	_check(zira_id.find("Zira") != -1, "female picker prefers Zira over a male voice (got '%s')" % zira_id)
	var male_only: String = WordTrailAudio.find_female_voice_id([
		{"id": "Microsoft David en-US", "name": "Microsoft David", "language": "en-US"},
	])
	_check(male_only.is_empty(), "female picker fails closed on a male-only voice list")
	var explicit_female: String = WordTrailAudio.find_female_voice_id([
		{"id": "Custom Voice", "name": "Custom Voice", "language": "en-US", "gender": "female"},
	])
	_check(explicit_female == "Custom Voice", "explicit female gender wins the picker")

	# Repeated playback: three speaker presses replay the word three times and
	# change nothing else.
	for _i: int in 3:
		await _click_named(screen, "SpeakerButton")
	_check(int(screen.get("speaker_press_count")) == 3, "each speaker press is counted once")
	_check(str(screen.get("last_audio_request")) == "they", "repeated presses replay the same word")
	_check(not bool(screen.get("item_solved")), "repeated playback does not solve")
	_check(int(screen.get("score")) == 0 and int(screen.get("completed_count")) == 0,
		"repeated playback awards nothing")

	# Overlap/interruption: speaking again after solving still changes no state.
	screen.call("_on_choice_pressed", 0)
	await _frames(2)
	_check(bool(screen.get("item_solved")) and int(screen.get("score")) == 1,
		"first-try solve scores exactly one point")
	await _click_named(screen, "SpeakerButton")
	_check(int(screen.get("score")) == 1, "speaker after solving awards nothing more")
	_check(int(screen.get("completed_count")) == 1, "speaker after solving advances nothing")

	# Story sentence fallback returns a plain bool and touches no state.
	screen.call("_reset_item_state")
	var story_ok: Variant = screen.call("_speak_sentence_female", "At school, Jelian shared her story.")
	_check(story_ok is bool, "story sentence fallback returns a bool")
	_check(not bool(screen.get("item_solved")), "story playback does not solve")
	_check(int(screen.get("score")) == 1, "story playback does not score")

	# Stage 3 speaker text says the sentence around the blank, never the answer.
	screen.set("item_index", 10)
	var stage3_text: String = str(screen.call("_speaker_text"))
	_check(stage3_text == "It ... a good place.",
		"stage 3 speaker reads around the blank (got '%s')" % stage3_text)
	await _free_screen(screen)


func _test_audio_unavailable() -> void:
	_reset_player()
	var screen: Control = await _make_screen()
	AudioManager.set_voice_enabled(false)
	await _click_named(screen, "SpeakerButton")
	_check(bool(screen.get("last_audio_ok")) == false, "voice-off speak fails honestly")
	_check(_text_of(screen, "AudioStatusLabel").find("Voice is not available") != -1,
		"the honest unavailable message is shown")
	_check(not bool(screen.get("item_solved")), "audio failure does not solve anything")
	AudioManager.set_voice_enabled(true)
	await _free_screen(screen)


func _test_responsive() -> void:
	var resolutions: Array[Vector2] = [
		Vector2(1280, 720), Vector2(1024, 600), Vector2(960, 540),
		Vector2(854, 480), Vector2(854, 393), Vector2(800, 360),
		Vector2(800, 600), Vector2(720, 1280),
	]
	for res: Vector2 in resolutions:
		# Drive tiers deterministically via the forced-size hook (the
		# established pattern in this project's responsive tests): the
		# headless visible rect does not reliably follow content_scale_size.
		UIKit.forced_viewport_size = res
		get_viewport().content_scale_size = Vector2i(int(res.x), int(res.y))
		await _frames(2)
		_reset_player()
		var screen: Control = await _make_screen()
		var names: Array[String] = ["StepLabel", "TitleLabel", "ProgressLabel", "ScoreLabel",
			"InstructionText1", "InstructionText6", "ChallengeText", "StageChip1", "StageChip5",
			"GamePanel", "StageTitleLabel", "QuestionLabel", "ActivityLabel", "StageOfLabel", "SpeakerButton",
			"ChoiceButton_0", "ChoiceButton_2", "YourProgressPanel", "WordProgress_they",
			"WordStatus_they", "FeedbackLabel", "BackButton", "NextButton",
			"SchoolBackdrop", "SchoolCampus", "GuideAvatar"]
		if res.x >= res.y:
			names.append("GuideFlank")
		for node_name: String in names:
			_check(screen.find_child(node_name, true, false) != null,
				"%dx%d: %s exists" % [int(res.x), int(res.y), node_name])
		# Tiered touch floors: 88px at desktop heights, 56px compact, 44px at
		# the tiny band (<=420px tall), where a fixed 88px floor is what blew
		# up the layout in the first place.
		var floor: float = 88.0
		if res.y > res.x:
			floor = 56.0
		elif res.y <= 420:
			floor = 44.0
		elif res.y <= 620:
			floor = 56.0
		var speaker: Button = screen.find_child("SpeakerButton", true, false) as Button
		if speaker != null:
			_check(speaker.custom_minimum_size.x >= floor and speaker.custom_minimum_size.y >= floor,
				"%dx%d: speaker meets the %dpx touch floor" % [int(res.x), int(res.y), int(floor)])
		var next: Button = screen.find_child("NextButton", true, false) as Button
		if next != null:
			_check(next.custom_minimum_size.y >= floor,
				"%dx%d: NEXT meets the %dpx touch floor" % [int(res.x), int(res.y), int(floor)])
			var next_rect: Rect2 = next.get_global_rect()
			# Rect is checked against the ACTUAL laid-out page (headless
			# visible size), while `fits` below checks the minimum height
			# against the intended forced size.
			var page_rect: Rect2 = next.get_global_rect()
			var page: Control = screen.find_child("Page", true, false) as Control
			if page != null:
				page_rect = page.get_global_rect()
			_check(next_rect.end.y <= page_rect.end.y + 1.0 and next_rect.end.x <= page_rect.end.x + 1.0
					and next_rect.position.y >= page_rect.position.y - 1.0,
				"%dx%d: NEXT rect is inside the page (no scrolling to reach it)"
				% [int(res.x), int(res.y)])
		var choice: Button = screen.find_child("ChoiceButton_0", true, false) as Button
		if choice != null:
			_check(choice.custom_minimum_size.y >= floor,
				"%dx%d: answer choice meets the %dpx touch floor" % [int(res.x), int(res.y), int(floor)])
		if res.x >= res.y:
			var metrics: Dictionary = screen.get("layout_metrics") as Dictionary
			_check(bool(metrics.get("next_visible", false)),
				"%dx%d: NEXT is pinned visible" % [int(res.x), int(res.y)])
			# The ENTIRE interface must fit: header, both rails, game panel
			# and footer together, with no scrolling anywhere.
			_check(bool(metrics.get("fits", false)),
				"%dx%d: entire interface fits without scrolling (content %s vs available %s)"
				% [int(res.x), int(res.y), str(metrics.get("content_height", "?")),
					str(metrics.get("available_height", "?"))])
			_check(screen.find_child("BodyScroll", true, false) == null,
				"%dx%d: no scroll container on the gameplay screen" % [int(res.x), int(res.y)])
		await _free_screen(screen)
	UIKit.forced_viewport_size = Vector2.ZERO
	get_viewport().content_scale_size = Vector2i(1280, 720)
