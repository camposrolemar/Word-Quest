extends Node
## Headless regression checks for SESSION 8 SCHOOL / Activity 3 - SIMULATE:
## Maglambing Word Quest Final Challenge (reference-composition redesign).
##
## Verifies: the ten paired screens that interleave the ten word-hunt items with
## the ten story tasks (so the story, question, three illustrated A/B/C cards
## and word-hunt strip coexist as in the reference); the exact final passage;
## Zira-only word audio and the female story voice fallback; speaker buttons
## never solving or scoring anything; wrong word taps giving hints without
## revealing the answer; first-attempt scoring with no double score; event
## ordering by tap alone with correction; the honest read-aloud self-report;
## the single step3 record with no destination completion; replay; and
## responsive fit at 1280x720 and 854x480.

const SCREEN_SCENE: String = "res://scenes/ui/SchoolWordSimulate.tscn"
const SCREEN_SCRIPT: GDScript = preload("res://scripts/ui/school_word_simulate.gd")
const TOTAL: int = 20
const SCORABLE: int = 19
const TARGET_WORDS: Array[String] = ["I", "a", "the", "we", "can", "help", "said", "they", "is", "it"]
const STORY_PASSAGE: String = "At school, Jelian shared her story. They read how she returned the purse. 'We can help,' said Jelian. It is a good choice, and they are proud of her."
const FIRST_QUESTION: String = "How did Jelian help at school?"
const FIRST_ANSWER: String = "She shared her story and returned the purse."

var _errors: Array[String] = []


func _ready() -> void:
	ActivityReviewMode.set_test_override(false)
	SchoolWordSimulate.suppress_navigation = true
	GameState.reset_progress()
	GameState.set_profile("Tester", "boy")
	await get_tree().process_frame

	_test_route_wiring()
	await _test_content()
	await _test_3d_story_art()
	await _test_first_pair_flow()
	await _test_sequence_and_read_aloud()
	await _test_completion_and_save()
	await _test_replay()
	await _test_audio_unavailable()
	await _test_responsive()
	await _test_card_content_bounds()

	SchoolWordSimulate.suppress_navigation = false
	ActivityReviewMode.clear_test_override()
	if _errors.is_empty():
		print("RESULT: PASS - School Simulate pairs all 20 final-challenge items in one female voice.")
		get_tree().quit(0)
	else:
		for err: String in _errors:
			print("   FAIL %s" % err)
		print("RESULT: FAIL - %d School Simulate error(s)." % _errors.size())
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
	_check(ActivityOverlay3D.HOSTED_SCREENS.has(SCREEN_SCENE), "Simulate registered in HOSTED_SCREENS")
	_check(ActivityOverlay3D.SELF_NAVIGATING_SCREENS.has(SCREEN_SCENE), "Simulate registered in SELF_NAVIGATING_SCREENS")
	var session: Node = load("res://scenes/ui/WordTrailSession.tscn").instantiate()
	_check(session.has_method("_open_school_simulate"), "WordTrailSession has school step3 route method")
	_check(str(session.get("SCHOOL_SIMULATE_SCENE")) == SCREEN_SCENE, "WordTrailSession SCHOOL_SIMULATE_SCENE points at the new screen")
	session.free()


func _reset_player() -> void:
	GameState.reset_progress()
	GameState.set_profile("Tester", "boy")


func _make_screen() -> Control:
	var screen: Control = load(SCREEN_SCENE).instantiate() as Control
	add_child(screen)
	screen.set("story_step_seconds", 0.01)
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
	var arm: Node = screen.find_child("GuideArmPose", true, false)
	_check(arm != null, "%s the guide carries the pointing-arm pose" % label)


func _test_content() -> void:
	_reset_player()
	var screen: Control = await _make_screen()

	_check(_text_of(screen, "SessionLabel") == "SESSION 8", "header shows Session 8")
	_check(_text_of(screen, "SchoolLabel") == "MAGLAMBING INTEGRATED SCHOOL", "header shows the school name")
	_check(_text_of(screen, "StepLabel").find("STEP 3") != -1, "header shows STEP 3")
	_check(_text_of(screen, "TitleLabel") == "FINAL CHALLENGE: READ, FIND, AND SOLVE", "header subtitle is exact")
	_check(_text_of(screen, "ProgressLabel") == "0 / 20", "challenge progress starts at 0 / 20")
	_check(_text_of(screen, "ScoreLabel") == "Score: 0", "score plaque starts at 0")
	_check(_text_of(screen, "ProgressCaption") == "CHALLENGE", "header counter is labelled CHALLENGE")
	# BACK belongs to the header now, not to a separate row below it.
	var header: Node = screen.find_child("HeaderSign", true, false)
	var back: Node = screen.find_child("BackButton", true, false)
	_check(header != null and back != null and header.is_ancestor_of(back),
		"BACK is integrated into the header")
	var footer: Node = screen.find_child("Footer", true, false)
	_check(footer != null and footer.find_child("BackButton", true, false) == null,
		"the old bottom BACK is gone")
	_check(_text_of(screen, "HuntCaption") == "WORD HUNT", "strip counter is labelled WORD HUNT")
	for index: int in 6:
		_check(screen.find_child("InstructionText%d" % (index + 1), true, false) != null,
			"instruction %d is shown" % (index + 1))
	_check(str(screen.get("story_passage")) == STORY_PASSAGE, "the full final passage is exact")

	var items: Array = screen.get("items") as Array
	_check(items.size() == TOTAL, "exactly 20 final-challenge items (got %d)" % items.size())
	var pairs: Array = screen.get("pairs") as Array
	_check(pairs.size() == 10, "the 20 items are paired into 10 screens")
	var counts: Dictionary = {}
	var hunt_words: Array[String] = []
	var read_aloud_index: int = -1
	for index: int in items.size():
		var item: Dictionary = items[index] as Dictionary
		var kind: String = str(item.get("kind", ""))
		counts[kind] = int(counts.get(kind, 0)) + 1
		if kind == "word_hunt":
			hunt_words.append(str(item.get("word", "")))
		if kind == "read_aloud":
			read_aloud_index = index
		if kind in ["comprehension", "reflection"]:
			var choices: Array = item.get("choices", []) as Array
			var answer_index: int = int(item.get("answer_index", -1))
			_check(choices.size() == 3, "item %d has three choices" % (index + 1))
			_check(answer_index >= 0 and answer_index < choices.size(),
				"item %d answer slot is valid" % (index + 1))
			# EVERY illustrated choice must carry rendered 3D art, not a
			# flat pictogram: the picture key must exist in the art map and
			# its file must be installed.
			var pictures: Array = item.get("pictures", []) as Array
			_check(pictures.size() == choices.size(),
				"item %d has one picture per choice" % (index + 1))
			for picture: Variant in pictures:
				var key: String = str(picture)
				var art_path: String = str(SCREEN_SCRIPT.ANSWER_ART.get(key, ""))
				_check(not art_path.is_empty(), "picture key '%s' has 3D art" % key)
				if not art_path.is_empty():
					_check(ResourceLoader.exists(art_path),
						"3D art for '%s' is installed" % key)
	_check(int(counts.get("word_hunt", 0)) == 10, "ten word-hunt items")
	_check(int(counts.get("comprehension", 0)) == 6, "six comprehension questions")
	_check(int(counts.get("sequence", 0)) == 1, "one event-ordering task")
	_check(int(counts.get("reflection", 0)) == 2, "two honesty/helpfulness reflections")
	_check(int(counts.get("read_aloud", 0)) == 1, "one read-aloud item")
	_check(read_aloud_index == TOTAL - 1, "read-aloud item closes the run")
	for word: String in TARGET_WORDS:
		var found: bool = false
		for hunted: String in hunt_words:
			if hunted.to_lower() == word.to_lower():
				found = true
		_check(found, "word hunt reviews '%s'" % word)
	for index: int in pairs.size():
		var pair: Dictionary = pairs[index] as Dictionary
		var hunt: Dictionary = pair.get("hunt", {}) as Dictionary
		var task: Dictionary = pair.get("task", {}) as Dictionary
		_check(str(hunt.get("kind", "")) == "word_hunt", "pair %d starts from a word hunt" % (index + 1))
		_check(str(task.get("kind", "")) != "word_hunt", "pair %d carries a story task" % (index + 1))

	_check(str(screen.call("hunt_target_word")) == "they", "the first hunt asks for 'they'")
	_check(_text_of(screen, "HuntProgressLabel") == "TARGET 1 / 10", "word hunt starts at target 1 / 10")
	_check(screen.find_child("HuntStrip", true, false) != null, "word-hunt strip is built")
	_check(screen.find_child("QuestionPanel", true, false) != null, "the question panel is present on the hunt screen")
	_check(_text_of(screen, "QuestionLabel") == FIRST_QUESTION, "the first question matches the reference")
	for slot: String in ["A", "B", "C"]:
		_check(screen.find_child("ChoiceCard_%s" % slot, true, false) != null, "answer card %s is present" % slot)
		_check(screen.find_child("ChoicePicture_%s" % slot, true, false) != null, "card %s has an illustration" % slot)
	_check(_text_of(screen, "ChoiceText_A") == FIRST_ANSWER, "card A carries the reference answer")
	# The purse answers use the rendered 3D miniatures, not flat clipart.
	var expected_art: Dictionary = {
		"ChoicePicture_A": "res://assets/art/school_simulate/share.png",
		"ChoicePicture_B": "res://assets/art/school_simulate/keep.png",
		"ChoicePicture_C": "res://assets/art/school_simulate/throw.png",
		"StoryPicture": "res://assets/art/school_simulate/story.png",
	}
	for node_name: String in expected_art:
		var art_node: Node = screen.find_child(node_name, true, false)
		_check(art_node is TextureRect, "%s is the rendered 3D art" % node_name)
		if art_node is TextureRect:
			var expected: Texture2D = load(str(expected_art[node_name])) as Texture2D
			_check((art_node as TextureRect).texture == expected,
				"%s shows its own 3D scene" % node_name)
	_check(screen.find_child("NextButton", true, false) != null, "NEXT is present")
	var next_button: Button = screen.find_child("NextButton", true, false) as Button
	_check(next_button != null and next_button.disabled, "NEXT starts disabled")
	_check(screen.find_child("StoryBoard", true, false) != null, "story panel exists")
	_check(screen.find_child("SpeakerButton", true, false) != null, "story speaker exists")
	_check(screen.find_child("WordSpeakerButton", true, false) != null, "word speaker exists")
	_check((screen.get("_story_sentence_panels") as Array).size() == 4, "the passage is split into four sentence rows")
	var tokens: Array = screen.get("_hunt_tokens") as Array
	_check(tokens.size() == 29, "every passage word is a token (got %d)" % tokens.size())

	_check(bool((screen.get("layout_metrics") as Dictionary).get("fits", false)),
		"the combined screen fits at design size without scrolling")
	_check_school_backdrop(screen, "simulate:")
	await _free_screen(screen)


## The 3D diorama component: the same purse instance across all scenes, the
## bin only in the throwing scene, and the correct cast size per scene.
func _test_3d_story_art() -> void:
	# The story panel is 4:3; the answer cards are wide 3:1 windows. Each
	# texture must at least cover its own frame with margin.
	var minimum: Dictionary = {
		"story": Vector2i(512, 384),
		"share": Vector2i(480, 240),
		"keep": Vector2i(480, 240),
		"throw": Vector2i(480, 240),
	}
	for scene_name: String in minimum:
		var path: String = "res://assets/art/school_simulate/%s.png" % scene_name
		_check(ResourceLoader.exists(path), "rendered 3D image '%s' is installed" % scene_name)
		var texture: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
		var need: Vector2i = minimum[scene_name] as Vector2i
		_check(texture != null and texture.get_width() >= need.x and texture.get_height() >= need.y,
			"'%s' is a full-resolution illustration (needs %dx%d)" % [scene_name, need.x, need.y])

	var builder: Node = (load("res://scripts/ui/components/school_story_scene.gd") as GDScript).new()
	add_child(builder)
	builder.call("build", false)
	await _frames(6)
	var purse: Node = builder.find_child("Purse", true, false)
	_check(purse != null, "the purse prop is built")
	var purse_id: int = purse.get_instance_id() if purse != null else 0

	builder.call("apply", "share")
	await _frames(2)
	_check(int(builder.call("visible_rig_count")) == 3, "the sharing scene shows Jelian + two classmates")
	_check(bool(builder.get("purse_visible")), "the sharing scene shows the purse")
	_check(not bool(builder.get("bin_visible")), "the sharing scene has no trash bin")
	_check(builder.find_child("Purse", true, false).get_instance_id() == purse_id,
		"the sharing scene reuses the same purse model")

	builder.call("apply", "keep")
	await _frames(2)
	_check(int(builder.call("visible_rig_count")) == 1, "the keeping scene shows Jelian alone")
	_check(bool(builder.get("purse_visible")), "the keeping scene shows the purse")
	_check(not bool(builder.get("bin_visible")), "the keeping scene has no trash bin")
	_check(builder.find_child("Purse", true, false).get_instance_id() == purse_id,
		"the keeping scene reuses the same purse model")

	builder.call("apply", "throw")
	await _frames(2)
	_check(int(builder.call("visible_rig_count")) == 1, "the throwing scene shows Jelian alone")
	_check(bool(builder.get("purse_visible")), "the throwing scene shows the purse")
	_check(bool(builder.get("bin_visible")), "the throwing scene shows the trash bin")
	_check(builder.find_child("Purse", true, false).get_instance_id() == purse_id,
		"the throwing scene reuses the same purse model")

	builder.call("apply", "story")
	await _frames(2)
	_check(int(builder.call("visible_rig_count")) == 3, "the story scene shows the reading group")
	_check(bool(builder.get("book_visible")), "the story scene shows the open book")
	_check(bool(builder.get("purse_visible")), "the story scene keeps the purse visible")
	builder.queue_free()
	await _frames(2)


func _press_token(screen: Control, token_index: int) -> void:
	screen.call("_on_story_word_pressed", token_index)
	await _frames(2)


func _token_index_for(screen: Control, word: String, skip_first: bool = false) -> int:
	var tokens: Array = screen.get("_hunt_tokens") as Array
	var seen: bool = false
	for entry: Dictionary in tokens:
		if str(entry.get("word", "")) != word.to_lower():
			continue
		if skip_first and not seen:
			seen = true
			continue
		return int(entry.get("index", -1))
	return -1


func _solve_hunt(screen: Control, miss_first: bool) -> void:
	if miss_first:
		var wrong_index: int = _token_index_for(screen, "school")
		if wrong_index < 0:
			wrong_index = _token_index_for(screen, "story")
		if wrong_index >= 0:
			await _press_token(screen, wrong_index)
	var target: String = str(screen.call("hunt_target_word"))
	await _press_token(screen, _token_index_for(screen, target))


func _solve_task(screen: Control, miss_first: bool) -> void:
	match str(screen.call("current_kind")):
		"comprehension", "reflection":
			var item: Dictionary = screen.call("current_task_item") as Dictionary
			var answer: int = int(item.get("answer_index", 0))
			if miss_first:
				screen.call("_on_choice_pressed", (answer + 1) % 3)
				await _frames(2)
			screen.call("_on_choice_pressed", answer)
			await _frames(2)
		"sequence":
			var item: Dictionary = screen.call("current_task_item") as Dictionary
			var order: Array = item.get("order", []) as Array
			if miss_first:
				for index: int in range(order.size() - 1, -1, -1):
					screen.call("_on_sequence_event_pressed", str(order[index]))
				screen.call("_on_check_order_pressed")
				await _frames(2)
				screen.call("_on_clear_order_pressed")
				await _frames(2)
			for event_id: Variant in order:
				screen.call("_on_sequence_event_pressed", str(event_id))
			screen.call("_on_check_order_pressed")
			await _frames(2)
		"read_aloud":
			screen.call("_on_read_aloud_pressed")
			await _frames(2)


func _solve_pair(screen: Control, miss_hunt: bool = false, miss_task: bool = false) -> void:
	await _solve_hunt(screen, miss_hunt)
	await _solve_task(screen, miss_task)


func _advance(screen: Control) -> void:
	screen.call("_on_next_pressed")
	await _frames(3)


func _test_first_pair_flow() -> void:
	_reset_player()
	var screen: Control = await _make_screen()

	_check(int(screen.get("auto_speak_count")) == 1, "the requested word autoplays exactly once")
	_check(str(screen.get("last_audio_request")) == "they", "autoplay speaks the requested word")
	_check(_voice_stream() == Session1Audio.simulate_word_stream("they"),
		"autoplay uses the Zira female recording")

	# Speaker purity: neither speaker may answer anything.
	var hunt_before: bool = bool(screen.get("hunt_solved"))
	var task_before: bool = bool(screen.get("task_solved"))
	var score_before: int = int(screen.get("score"))
	var count_before: int = int(screen.get("completed_count"))
	screen.set("story_step_seconds", 5.0)
	await _click_named(screen, "SpeakerButton")
	_check(bool(screen.get("hunt_solved")) == hunt_before, "story speaker does not solve the hunt")
	_check(bool(screen.get("task_solved")) == task_before, "story speaker does not solve the question")
	_check(int(screen.get("score")) == score_before, "story speaker does not score")
	_check(int(screen.get("completed_count")) == count_before, "story speaker does not advance progress")
	_check(str(screen.get("last_audio_request")) == "At school, Jelian shared her story.",
		"story speaker starts with sentence 1")
	screen.set("story_step_seconds", 0.01)
	await _click_named(screen, "WordSpeakerButton")
	_check(bool(screen.get("hunt_solved")) == hunt_before, "word speaker does not solve the hunt")
	_check(str(screen.get("last_audio_request")) == "they", "word speaker replays the requested word")
	_check(_voice_stream() == Session1Audio.simulate_word_stream("they"), "word replay stream identity")

	# Wrong hunt token: gentle feedback, no reveal, no progress.
	await _press_token(screen, _token_index_for(screen, "school"))
	_check(not bool(screen.get("hunt_solved")), "wrong word tap does not solve the hunt")
	_check(_text_of(screen, "FeedbackLabel").find("Good try") != -1, "wrong tap gives gentle feedback")
	_check(_text_of(screen, "ProgressLabel") == "0 / 20", "wrong tap leaves progress at 0 / 20")

	# Correct hunt: completes only its half.
	await _press_token(screen, _token_index_for(screen, "they"))
	_check(bool(screen.get("hunt_solved")), "correct word tap solves the hunt")
	_check(not bool(screen.get("task_solved")), "solving the hunt leaves the question open")
	_check(_text_of(screen, "ProgressLabel") == "1 / 20", "progress reads 1 / 20 after the hunt")
	var next_button: Button = screen.find_child("NextButton", true, false) as Button
	_check(next_button != null and next_button.disabled, "NEXT stays disabled until the question is done")

	# Wrong answer card locks only itself; the correct one completes the pair.
	var answer_slot: int = int((screen.call("current_task_item") as Dictionary).get("answer_index", 0))
	screen.call("_on_choice_pressed", (answer_slot + 1) % 3)
	await _frames(2)
	_check(not bool(screen.get("task_solved")), "wrong choice does not solve the question")
	var wrong_card: Button = screen.find_child(
		"ChoiceCard_%s" % ["A", "B", "C"][(answer_slot + 1) % 3], true, false) as Button
	_check(wrong_card != null and wrong_card.disabled, "wrong choice locks only that card")
	screen.call("_on_choice_pressed", answer_slot)
	await _frames(2)
	_check(bool(screen.get("task_solved")), "correct choice solves the question")
	_check(_text_of(screen, "ProgressLabel") == "2 / 20", "progress reads 2 / 20 after both halves")
	_check(int(screen.get("score")) == 0, "a pair answered after two misses scores zero")
	_check(next_button != null and not next_button.disabled, "NEXT enables once both halves are done")

	# No double scoring.
	await _press_token(screen, _token_index_for(screen, "they", true))
	screen.call("_on_choice_pressed", answer_slot)
	await _frames(2)
	_check(int(screen.get("completed_count")) == 2, "repeat taps do not double progress")

	await _advance(screen)
	_check(int(screen.get("pair_index")) == 1, "NEXT advances to the second pair")
	_check(str(screen.call("hunt_target_word")) == "the", "pair 2 hunts 'the'")
	_check(_text_of(screen, "HuntProgressLabel") == "TARGET 2 / 10", "word hunt target advances")
	_check(_text_of(screen, "ProgressLabel") == "2 / 20", "challenge progress keeps the completed pair")
	await _free_screen(screen)


func _test_sequence_and_read_aloud() -> void:
	_reset_player()
	var screen: Control = await _make_screen()
	# Pairs 1-6 are the comprehension set; pair 7 is the event ordering.
	for _index: int in 6:
		await _solve_pair(screen)
		await _advance(screen)
	_check(str(screen.call("current_kind")) == "sequence", "pair 7 carries the event-ordering task")
	_check(screen.find_child("SequenceCard_A", true, false) != null, "event cards exist")
	_check(screen.find_child("SequenceSlot_1", true, false) != null, "placement slots exist")
	# The hunt and the ordering are independent halves.
	await _solve_hunt(screen, false)
	for event_id: String in ["C", "B", "A"]:
		screen.call("_on_sequence_event_pressed", event_id)
		await _frames(1)
	var check_button: Button = screen.find_child("CheckOrderButton", true, false) as Button
	_check(check_button != null and not check_button.disabled, "CHECK ORDER enables when three events are placed")
	screen.call("_on_check_order_pressed")
	await _frames(2)
	_check(not bool(screen.get("task_solved")), "a wrong order is not accepted")
	_check(_text_of(screen, "FeedbackLabel").find("Not quite") != -1, "wrong order gives corrective feedback")
	screen.call("_on_clear_order_pressed")
	await _frames(2)
	_check((screen.get("_sequence_order") as Array).is_empty(), "CLEAR empties the arrangement")
	for event_id: String in ["A", "B", "C"]:
		screen.call("_on_sequence_event_pressed", event_id)
		await _frames(1)
	screen.call("_on_check_order_pressed")
	await _frames(2)
	_check(bool(screen.get("task_solved")), "the correct order is accepted")
	await _advance(screen)
	# Pairs 8-9 are reflections, pair 10 the read-aloud.
	for _index: int in 2:
		await _solve_pair(screen)
		await _advance(screen)
	_check(str(screen.call("current_kind")) == "read_aloud", "pair 10 carries the read-aloud")
	await _solve_hunt(screen, false)
	var score_before: int = int(screen.get("score"))
	var count_before: int = int(screen.get("completed_count"))
	screen.set("story_step_seconds", 5.0)
	await _click_named(screen, "ModelReadButton")
	_check(str(screen.get("last_audio_request")) == "At school, Jelian shared her story.",
		"model reading starts the story")
	await _click_named(screen, "ReadAloudButton")
	_check(bool(screen.get("task_solved")), "the read-aloud self-report completes its half")
	_check(int(screen.get("score")) == score_before,
		"read-aloud is never scored as correct pronunciation")
	_check(int(screen.get("completed_count")) == count_before + 1, "read-aloud completes exactly one item")
	_check(_text_of(screen, "ProgressLabel") == "20 / 20", "progress reaches 20 / 20")
	await _advance(screen)
	_check(bool(screen.get("completed")), "the final NEXT reaches the completion screen")
	await _free_screen(screen)


func _test_completion_and_save() -> void:
	_reset_player()
	var stars_before: int = GameState.stars
	var screen: Control = await _make_screen()
	for index: int in 10:
		# Miss the first hunt and the second question, everything else first try.
		await _solve_pair(screen, index == 0, index == 1)
		await _advance(screen)
	_check(bool(screen.get("completed")), "the run reaches the completion screen")
	_check(screen.find_child("CompletionPanel", true, false) != null, "completion panel is shown")
	var record: Dictionary = GameState.word_trail_step("school", "step3")
	_check(GameState.word_trail_step_completed("school", "step3"), "step3 is recorded")
	_check(int(record.get("correct", 0)) == 17, "first-attempt score is 17 / 19 (two misses)")
	_check(int(record.get("total", 0)) == SCORABLE, "recorded total is the 19 scorable items")
	_check(int(record.get("attempts", 0)) == 1, "step3 is recorded exactly once")
	_check((record.get("missed", []) as Array).size() == 2, "two practice labels are recorded")
	_check(GameState.stars == stars_before, "SIMULATE awards no destination stars")
	_check(not GameState.is_mission_completed("school"), "SIMULATE does not complete the School destination")
	_check(_text_of(screen, "CompletionScore") == "Correct answers: 17 / 19", "completion shows the honest score")
	_check(_text_of(screen, "CompletionReadAloud").find("completed") != -1, "completion reports the read-aloud honestly")
	_check(_text_of(screen, "CompletionSubtitle").find("Word Quest Hero") != -1, "completion celebrates the learner")
	for word: String in TARGET_WORDS:
		_check(screen.find_child("CompletionChip_%s" % word.to_lower(), true, false) != null,
			"completion chip '%s' exists" % word)
	var rec_before: Dictionary = GameState.word_trail_step("school", "step3")
	await _advance(screen)
	var rec_after: Dictionary = GameState.word_trail_step("school", "step3")
	_check(int(rec_after.get("attempts", 0)) == int(rec_before.get("attempts", 0)),
		"completion screen cannot record a second attempt")
	await _free_screen(screen)


func _test_replay() -> void:
	_reset_player()
	GameState.record_word_trail_step("school", "step1", 10, 10, [])
	GameState.record_word_trail_step("school", "step3", 12, SCORABLE, ["help"])
	var attempts_before: int = int((GameState.word_trail_step("school", "step3") as Dictionary).get("attempts", 0))
	var screen: Control = await _make_screen()
	for _index: int in 10:
		await _solve_pair(screen)
		await _advance(screen)
	_check(bool(screen.get("completed")), "a perfect replay completes")
	await _click_named(screen, "PracticeAgainButton")
	_check(not bool(screen.get("completed")), "PLAY AGAIN clears completion")
	_check(int(screen.get("pair_index")) == 0, "PLAY AGAIN resets to the first pair")
	_check(int(screen.get("score")) == 0, "PLAY AGAIN resets the score")
	_check(_text_of(screen, "ProgressLabel") == "0 / 20", "PLAY AGAIN resets progress")
	_check((screen.get("missed") as Array).is_empty(), "PLAY AGAIN clears missed labels")
	for _index: int in 10:
		await _solve_pair(screen)
		await _advance(screen)
	var record: Dictionary = GameState.word_trail_step("school", "step3")
	_check(int(record.get("attempts", 0)) >= attempts_before + 2,
		"each completed run records a new attempt")
	_check(int(record.get("correct", 0)) == SCORABLE, "a perfect run improves the stored best")
	await _free_screen(screen)


func _test_audio_unavailable() -> void:
	_reset_player()
	var screen: Control = await _make_screen()
	AudioManager.set_voice_enabled(false)
	await _click_named(screen, "WordSpeakerButton")
	_check(bool(screen.get("last_audio_ok")) == false, "voice-off speak fails honestly")
	_check(_text_of(screen, "AudioStatusLabel").find("Voice is not available") != -1,
		"the honest unavailable message is shown")
	_check(not bool(screen.get("hunt_solved")), "audio failure does not solve anything")
	AudioManager.set_voice_enabled(true)
	await _free_screen(screen)


## Every answer sentence must stay inside its own card - for EVERY question at
## EVERY target resolution, not just the short ones. A Button does not derive
## its height from its children, so this is the assertion that catches an
## overflowing card even when the screen as a whole "fits".
##
## Cost: one screen (and therefore one 3D school backdrop build) per
## resolution; each question is reached by rebuilding only the 2D page, which
## renders the exact same pair state as advancing through the activity.
func _test_card_content_bounds() -> void:
	var original: Vector2i = get_viewport().content_scale_size
	for res: Vector2i in [Vector2i(1280, 720), Vector2i(960, 540), Vector2i(854, 480)]:
		get_viewport().content_scale_size = res
		await _frames(2)
		_reset_player()
		var screen: Control = await _make_screen()
		var viewport_rect: Rect2 = Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
		var scroll: ScrollContainer = screen.find_child("PageScroll", true, false) as ScrollContainer
		var next: Button = screen.find_child("NextButton", true, false) as Button
		_check(next != null and viewport_rect.grow(1.0).encloses(next.get_global_rect()),
			"%dx%d: NEXT is fully inside the viewport" % [res.x, res.y])
		_check(scroll != null and not scroll.get_v_scroll_bar().visible,
			"%dx%d: no vertical scrollbar is shown" % [res.x, res.y])
		var caption: Label = screen.find_child("QuestionCaption", true, false) as Label
		_check(caption != null and caption.is_visible_in_tree() and caption.get_global_rect().size.x > 40.0,
			"%dx%d: YOUR QUESTION caption is visible" % [res.x, res.y])
		# Showing feedback must not move NEXT out of the viewport or force a
		# scrollbar: this is the dynamic state the old fits metric missed.
		var first_item: Dictionary = screen.call("current_task_item") as Dictionary
		screen.call("_on_choice_pressed", (int(first_item.get("answer_index", 0)) + 1) % 3)
		await _frames(3)
		_check(_text_of(screen, "FeedbackLabel") != "",
			"%dx%d: feedback text appears after a wrong answer" % [res.x, res.y])
		_check(scroll != null and not scroll.get_v_scroll_bar().visible,
			"%dx%d: showing feedback does not create a scrollbar" % [res.x, res.y])
		_check(next != null and viewport_rect.grow(1.0).encloses(next.get_global_rect()),
			"%dx%d: NEXT stays inside the viewport with feedback shown" % [res.x, res.y])
		var pairs_total: int = (screen.get("pairs") as Array).size()
		for pair_index: int in pairs_total:
			screen.set("pair_index", pair_index)
			screen.call("_rebuild")
			await _frames(5)
			var kind: String = str(screen.call("current_kind"))
			for slot: String in ["A", "B", "C"]:
				var card: Button = screen.find_child("ChoiceCard_%s" % slot, true, false) as Button
				if card == null:
					continue
				var text: Label = screen.find_child("ChoiceText_%s" % slot, true, false) as Label
				var badge: Node = screen.find_child("ChoiceBadge_%s" % slot, true, false)
				_check(text != null, "%dx%d pair %d (%s): card %s carries answer text" % [res.x, res.y, pair_index + 1, kind, slot])
				_check(badge != null, "%dx%d pair %d (%s): card %s carries its letter badge" % [res.x, res.y, pair_index + 1, kind, slot])
				if text == null:
					continue
				var card_rect: Rect2 = card.get_global_rect()
				var text_rect: Rect2 = text.get_global_rect()
				_check(card_rect.grow(1.0).encloses(text_rect),
					"%dx%d pair %d (%s): card %s text stays inside the card (text %s, card %s)" % [
						res.x, res.y, pair_index + 1, kind, slot, str(text_rect), str(card_rect)])
				_check(viewport_rect.grow(1.0).encloses(text_rect),
					"%dx%d pair %d (%s): card %s text stays inside the viewport" % [res.x, res.y, pair_index + 1, kind, slot])
				# The rendered lines themselves - not just the label rect - must
				# fit the label's height (catches a clipped second line).
				var rendered: int = text.get_line_count() * text.get_line_height()
				_check(rendered <= int(text.size.y) + 1,
					"%dx%d pair %d (%s): card %s rendered %d px of text fit %d px" % [
						res.x, res.y, pair_index + 1, kind, slot, rendered, int(text.size.y)])
		await _free_screen(screen)
	get_viewport().content_scale_size = original
	await _frames(2)


func _test_responsive() -> void:
	var resolutions: Array[Vector2] = [
		Vector2(1280, 720), Vector2(1290, 722), Vector2(1296, 745),
		Vector2(1024, 600), Vector2(960, 540),
		Vector2(854, 480), Vector2(800, 600), Vector2(720, 1280),
	]
	for res: Vector2 in resolutions:
		get_viewport().content_scale_size = Vector2i(int(res.x), int(res.y))
		await _frames(2)
		_reset_player()
		var screen: Control = await _make_screen()
		for node_name: String in ["StepLabel", "TitleLabel", "ProgressLabel", "ScoreLabel",
				"InstructionText1", "InstructionText6", "StoryBoard", "SpeakerButton",
				"QuestionPanel", "QuestionLabel", "ChoiceCard_A", "ChoiceCard_C",
				"HuntStrip", "HuntProgressLabel", "FeedbackLabel", "BackButton", "NextButton",
				"GuideFlank", "SchoolBackdrop", "SchoolCampus", "GuideAvatar"]:
			_check(screen.find_child(node_name, true, false) != null,
				"%dx%d: %s exists" % [int(res.x), int(res.y), node_name])
		var speaker: Button = screen.find_child("SpeakerButton", true, false) as Button
		if speaker != null:
			_check(speaker.custom_minimum_size.x >= 88.0 and speaker.custom_minimum_size.y >= 88.0,
				"%dx%d: speaker meets the 88px touch target" % [int(res.x), int(res.y)])
		var next: Button = screen.find_child("NextButton", true, false) as Button
		if next != null:
			_check(next.custom_minimum_size.y >= 88.0,
				"%dx%d: NEXT meets the 88px touch target" % [int(res.x), int(res.y)])
		if res.x >= res.y:
			_check(bool((screen.get("layout_metrics") as Dictionary).get("fits", false)),
				"%dx%d: paired screen fits without scrolling" % [int(res.x), int(res.y)])
			if next != null:
				var next_rect: Rect2 = next.get_global_rect()
				var viewport_size: Vector2 = get_viewport().get_visible_rect().size
				_check(next_rect.end.y <= viewport_size.y + 1.0 and next_rect.end.x <= viewport_size.x + 1.0,
					"%dx%d: NEXT rect is fully inside the viewport" % [int(res.x), int(res.y)])
		if res == Vector2(854, 480):
			var choice: Button = screen.find_child("ChoiceCard_A", true, false) as Button
			_check(choice != null and choice.custom_minimum_size.y >= 88.0,
				"854x480: answer card meets the 88px touch target")
		await _free_screen(screen)
	get_viewport().content_scale_size = Vector2i(1280, 720)
