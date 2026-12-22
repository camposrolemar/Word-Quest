extends Node
## Focused regression test for FARM / Activity 1 - LEARN: The Helpful Farm Mission.
##
## Checks the exact 20-item content, the 10/10 picture-clue split, the complete
## approved instructions and challenge, initial palette colours, preview vs
## sequence progress, the one-shot Round 2 announcement, the Joanna audio bank,
## completion recording and the 1280x720 no-scroll budget.

const SCREEN: String = "res://scenes/ui/FarmWordCards.tscn"
const SAVE_KEY: String = "farm"
const STEP: String = "step1"

const TARGETS: Array[String] = ["we", "can", "help", "they", "are"]
const VIEWPORTS: Array[Vector2] = [
	Vector2(1280, 720), Vector2(1024, 600), Vector2(854, 480), Vector2(600, 800),
]
const INSTRUCTIONS: Array[String] = [
	"Look at the five word cards near the vegetable crops.",
	"Tap each card to hear the word.",
	"Listen carefully and repeat the word aloud.",
	"Practice all five target words: we, can, help, they, are.",
	"In the next round, read the words with fewer picture clues.",
	"If a word is difficult, listen again and practice reading it.",
]
const CHALLENGE: String = ("Can you read all five words with less help from the pictures? "
	+ "Keep practicing and show how helpful you can be!")
const EXPECTED: Array = [
	{"word": "we", "sentence": "We work on the farm.", "clue": true},
	{"word": "can", "sentence": "We can plant seeds.", "clue": true},
	{"word": "help", "sentence": "I help on the farm.", "clue": true},
	{"word": "they", "sentence": "They plant vegetables.", "clue": true},
	{"word": "are", "sentence": "They are busy.", "clue": true},
	{"word": "we", "sentence": "We water the plants.", "clue": true},
	{"word": "can", "sentence": "They can carry a basket.", "clue": true},
	{"word": "help", "sentence": "We help the farmer.", "clue": true},
	{"word": "they", "sentence": "They pick the crops.", "clue": true},
	{"word": "are", "sentence": "We are ready.", "clue": true},
	{"word": "we", "sentence": "We grow vegetables.", "clue": false},
	{"word": "can", "sentence": "We can gather the crops.", "clue": false},
	{"word": "help", "sentence": "They help Jelian.", "clue": false},
	{"word": "they", "sentence": "They are working.", "clue": false},
	{"word": "are", "sentence": "The plants are green.", "clue": false},
	{"word": "we", "sentence": "We can help.", "clue": false},
	{"word": "can", "sentence": "They can plant seeds.", "clue": false},
	{"word": "help", "sentence": "I can help them.", "clue": false},
	{"word": "they", "sentence": "They are carrying baskets.", "clue": false},
	{"word": "are", "sentence": "We are farm helpers.", "clue": false},
]

var _failures: int = 0
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("test_farm_word_cards")
	get_tree().current_scene = null
	FarmWordCards.suppress_navigation = true
	GameState.reset_progress()
	GameState.set_profile("TEST_PLAYER_ONLY", "boy")
	await get_tree().process_frame

	await _check_content()
	await _check_instructions()
	await _check_palette_and_preview()
	await _check_audio_round_and_completion()
	await _check_responsive()
	await _check_farm_3d()
	await _check_typography()
	await _check_viewport_matrix()

	FarmWordCards.suppress_navigation = false
	if _save != null and not _save.finish():
		_failures += 1
	if _failures == 0:
		print("RESULT: PASS - Farm LEARN content, instructions, Round 2, palette, audio, completion and layout verified.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d Farm LEARN error(s)." % _failures)
	get_tree().quit(1)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ok   " + message)
	else:
		_failures += 1
		print("   FAIL " + message)


func _build(size: Vector2 = Vector2(1280, 720)) -> Array:
	UIKit.forced_viewport_size = size
	UIKit.begin(size)
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(int(size.x), int(size.y))
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var screen: Control = (load(SCREEN) as PackedScene).instantiate() as Control
	viewport.add_child(screen)
	for _i: int in 6:
		await get_tree().process_frame
	return [viewport, screen]


func _release(viewport: SubViewport) -> void:
	viewport.queue_free()
	await get_tree().process_frame
	UIKit.forced_viewport_size = Vector2.ZERO


func _text_of(screen: Node, node_name: String) -> String:
	var node: Node = screen.find_child(node_name, true, false)
	if node is Label:
		return (node as Label).text
	if node is Button:
		return (node as Button).text
	return ""


func _current_items(screen: Control) -> Array:
	return screen.get("items") as Array


func _check_content() -> void:
	var built: Array = await _build()
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var items: Array = _current_items(screen)
	_check(items.size() == 20, "exactly 20 learning items load")
	for i: int in mini(items.size(), EXPECTED.size()):
		var actual: Dictionary = items[i] as Dictionary
		var expected: Dictionary = EXPECTED[i] as Dictionary
		_check(str(actual.get("word", "")) == str(expected.get("word", "")),
			"item %d target word is %s" % [i + 1, str(expected.get("word", ""))])
		_check(str(actual.get("sentence", "")) == str(expected.get("sentence", "")),
			"item %d sentence is exact" % (i + 1))
		_check(bool(actual.get("picture_clue", true)) == bool(expected.get("clue", true)),
			"item %d picture clue flag is %s" % [i + 1, str(expected.get("clue", true))])
	_check(str((items[12] as Dictionary).get("sentence", "")) == "They help Jelian.",
		"item 13 is 'They help Jelian.'")
	_check(str((items[13] as Dictionary).get("sentence", "")) == "They are working.",
		"item 14 remains exact")
	_check(str((items[15] as Dictionary).get("sentence", "")) == "We can help.",
		"item 16 remains exact")
	var round_one: int = 0
	var round_two: int = 0
	for item: Dictionary in items:
		if bool(item.get("picture_clue", true)):
			round_one += 1
		else:
			round_two += 1
	_check(round_one == 10 and round_two == 10, "the picture-clue split is 10 / 10")
	for i: int in 10:
		_check(bool((items[i] as Dictionary).get("picture_clue", false)),
			"item %d is in the picture round" % (i + 1))
	for i: int in range(10, 20):
		_check(not bool((items[i] as Dictionary).get("picture_clue", true)),
			"item %d is in the no-picture round" % (i + 1))
	await _release(viewport)


func _check_instructions() -> void:
	var built: Array = await _build()
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	for i: int in INSTRUCTIONS.size():
		var shown: String = _text_of(screen, "InstructionText%d" % (i + 1))
		_check(shown == INSTRUCTIONS[i],
			"approved instruction %d is displayed exactly" % (i + 1))
	_check(_text_of(screen, "InstructionText7").is_empty(),
		"no seventh instruction exists")
	_check(_text_of(screen, "ChallengeLabel") == CHALLENGE,
		"the approved challenge is displayed exactly")
	await _release(viewport)


func _check_palette_and_preview() -> void:
	var built: Array = await _build()
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var colours: Dictionary = screen.get_script().get_script_constant_map().get("WORD_COLORS", {})

	# Initial colours, before any learner interaction.
	for word: String in TARGETS:
		var card: Button = screen.find_child("WordCard_%s" % word, true, false) as Button
		_check(card != null, "palette card %s exists" % word)
		if card == null:
			continue
		var box: StyleBoxFlat = card.get_theme_stylebox("normal") as StyleBoxFlat
		var expected: Color = colours.get(word, Color.BLACK) as Color
		_check(box != null and box.bg_color.is_equal_approx(expected),
			"palette card %s has its colour on first load" % word)

	# Preview must never pretend to be the numbered item.
	var help: Button = screen.find_child("WordCard_help", true, false) as Button
	help.pressed.emit()
	await get_tree().process_frame
	_check(int(screen.get("item_index")) == 0, "preview does not move the sequence index")
	_check(int(screen.get("preview_index")) == 2, "preview shows the matching help item")
	_check(_text_of(screen, "ProgressLabel") == "Practice: HELP",
		"preview replaces the item number with a practice label")
	_check(not (screen.find_child("ProgressSeeds", true, false) as Control).visible,
		"the sequence meter is hidden during preview")
	_check(_text_of(screen, "WordCard") == "help", "the board shows the previewed word")
	var next: Button = screen.find_child("NextButton", true, false) as Button
	next.pressed.emit()
	await get_tree().process_frame
	_check(int(screen.get("preview_index")) == -1, "NEXT leaves the preview")
	_check(int(screen.get("item_index")) == 0, "NEXT in preview does not advance the sequence")
	_check(_text_of(screen, "ProgressLabel") == "1 / 20", "the item progress is restored")
	_check((screen.find_child("ProgressSeeds", true, false) as Control).visible,
		"the sequence meter returns")
	_check(_text_of(screen, "WordCard") == "we", "the sequence item is restored")

	# A second tap on the same card also returns.
	help.pressed.emit()
	await get_tree().process_frame
	help.pressed.emit()
	await get_tree().process_frame
	_check(int(screen.get("preview_index")) == -1, "tapping the same card again returns")
	_check(_text_of(screen, "ProgressLabel") == "1 / 20", "progress is restored after the toggle")
	await _release(viewport)


func _check_audio_round_and_completion() -> void:
	GameState.reset_progress()
	var built: Array = await _build()
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var items: Array = _current_items(screen)
	var stars_before: int = int(GameState.stars)

	for word: String in TARGETS:
		_check(Session1Audio.has_word(word), "Joanna recording exists for %s" % word)

	for i: int in items.size():
		_check(int(screen.get("item_index")) == i, "item %d is on screen in order" % (i + 1))
		var word: String = str((items[i] as Dictionary).get("word", ""))
		var speaker: Button = screen.find_child("SpeakerButton", true, false) as Button
		speaker.pressed.emit()
		await get_tree().process_frame
		_check(str(screen.get("last_audio_request")) == word,
			"item %d speaker requests %s" % [i + 1, word])
		# Headless has no TTS: a true result proves the Joanna bank was used.
		_check(bool(screen.get("last_audio_ok")),
			"item %d plays a recording, not TTS" % (i + 1))
		if i == 10:
			_check(_text_of(screen, "BoardPrompt").begins_with("ROUND 2"),
				"Round 2 is announced on the first arrival at item 11")
			var prev: Button = screen.find_child("PreviousButton", true, false) as Button
			prev.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("item_index")) == 9, "Round 2 test returns to item 10")
			_check(not _text_of(screen, "BoardPrompt").begins_with("ROUND 2"),
				"the announcement is gone after going back")
			var next: Button = screen.find_child("NextButton", true, false) as Button
			next.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("item_index")) == 10, "the learner is back on item 11")
			_check(not _text_of(screen, "BoardPrompt").begins_with("ROUND 2"),
				"Round 2 is not announced a second time")
			_check(_text_of(screen, "ProgressLabel") == "11 / 20",
				"progress stays correct through the round transition")
			_check(_text_of(screen, "BoardPrompt") == "Tap the card to hear and read the word:",
				"the normal prompt returns after the one-shot announcement")
		var advance: Button = screen.find_child("NextButton", true, false) as Button
		advance.pressed.emit()
		await get_tree().process_frame
	_check(bool(screen.get("completed")), "the activity completes after item 20")
	_check(screen.find_child("CompletionPanel", true, false) != null,
		"the completion card is shown")
	var record: Dictionary = GameState.word_trail_step(SAVE_KEY, STEP)
	_check(bool(record.get("completed", false)), "the step is recorded as completed")
	_check(int(record.get("correct", 0)) == 20 and int(record.get("total", 0)) == 20,
		"the Farm LEARN record is 20 / 20")
	_check(int(GameState.stars) == stars_before, "LEARN awards no stars")
	# PRACTICE AGAIN starts a fresh progression, so Round 2 can be announced again.
	var again: Button = screen.find_child("PracticeAgainButton", true, false) as Button
	again.pressed.emit()
	await get_tree().process_frame
	_check(not bool(screen.get("completed")), "PRACTICE AGAIN resets completion")
	_check(not bool(screen.get("round_two_announced")),
		"PRACTICE AGAIN resets the Round 2 announcement")
	await _release(viewport)


func _check_responsive() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var metrics: Dictionary = screen.get("layout_metrics") as Dictionary
	_check(bool(metrics.get("fits", false)), "the 1280x720 layout fits without scrolling")
	_check(float(metrics.get("available_height", 0.0)) >= 700.0,
		"the design viewport provides the full 720-px canvas")
	await _release(viewport)


## The 3D farm is real, input-safe, single-instance and freed with the screen.
func _check_farm_3d() -> void:
	var built: Array = await _build()
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var farm_scene: SubViewportContainer = screen.find_child(
		"FarmScene", true, false) as SubViewportContainer
	_check(farm_scene != null, "3D: FarmScene exists")
	_check(farm_scene != null and farm_scene.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"3D: the farm never blocks input")
	_check(farm_scene != null and farm_scene.get_parent() == screen,
		"3D: FarmScene is a direct child of the screen")
	var scroll: Control = screen.find_child("PageScroll", true, false) as Control
	_check(farm_scene != null and scroll != null and not scroll.is_ancestor_of(farm_scene),
		"3D: the farm is outside the scrolling page")
	var farm_viewport: SubViewport = screen.find_child(
		"FarmViewport", true, false) as SubViewport
	_check(farm_viewport != null and farm_viewport.own_world_3d,
		"3D: the farm renders in its own World3D")
	_check(farm_viewport != null and not farm_viewport.handle_input_locally,
		"3D: the farm viewport does not handle input")
	var stage: Node3D = screen.find_child("FarmStage", true, false) as Node3D
	_check(stage != null, "3D: the garden stage is built")
	_check(stage != null and stage.get_parent() == farm_viewport,
		"3D: the stage lives in the farm viewport")
	_check(screen.find_children("FarmStage", "", true, false).size() == 1,
		"3D: exactly one garden stage exists")
	_check(stage != null and stage.find_child("VegetableGarden", true, false) != null,
		"3D: the real vegetable garden is built")
	var body: StaticBody3D = null
	if stage != null:
		body = stage.find_child("FarmBody", true, false) as StaticBody3D
	_check(body != null, "3D: the farm collision body exists")
	var floor: CollisionShape3D = null
	if body != null:
		floor = body.find_child("GardenFloor", true, false) as CollisionShape3D
	_check(floor != null and floor.shape is BoxShape3D,
		"3D: the garden has a solid floor collider")
	_check(floor != null and is_equal_approx(floor.global_position.y
		+ (floor.shape as BoxShape3D).size.y * 0.5, 0.0),
		"3D: the garden floor's top surface is at y = 0")
	var avatar: Node3D = screen.find_child("Avatar", true, false) as Node3D
	_check(avatar is Player3D, "3D: the learner avatar is a production Player3D")
	_check(avatar != null and farm_viewport != null
		and avatar.get_viewport() == farm_viewport,
		"3D: the avatar lives in the farm viewport")
	_check(avatar != null and absf(avatar.global_position.y) < 0.01,
		"3D: the avatar stands on the garden floor")
	_check(screen.find_child("FarmBackdrop", true, false) == null,
		"3D: the flat storybook backdrop is not the environment")
	# Real physics: every sign post and the child's feet must land on the floor.
	if farm_viewport != null and stage != null:
		await _frames(2)
		var space: PhysicsDirectSpaceState3D = farm_viewport.find_world_3d().direct_space_state
		var sign_world: Dictionary = screen.get("_sign_world") as Dictionary
		_check(sign_world.size() == 5, "3D: five signboards are planted")
		for word: String in TARGETS:
			var at: Vector3 = sign_world.get(word, Vector3.ZERO) as Vector3
			var probe: Vector3 = Vector3(at.x, 0.0, at.z)
			var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				probe + Vector3(0.0, 2.0, 0.0), probe - Vector3(0.0, 2.0, 0.0))
			var hit: Dictionary = space.intersect_ray(query)
			_check(not hit.is_empty() and absf((hit["position"] as Vector3).y) < 0.01,
				"3D: the %s sign post stands on the garden floor" % word)
		var feet: Vector3 = avatar.global_position if avatar != null else Vector3.ZERO
		var feet_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			feet + Vector3(0.0, 2.0, 0.0), feet - Vector3(0.0, 2.0, 0.0))
		var feet_hit: Dictionary = space.intersect_ray(feet_query)
		_check(not feet_hit.is_empty()
			and absf((feet_hit["position"] as Vector3).y) < 0.01,
			"3D: the child's feet touch the garden floor")
	var stage_id: int = stage.get_instance_id() if stage != null else 0
	_press_name(screen, "NextButton")
	await _frames(2)
	_press_name(screen, "NextButton")
	await _frames(2)
	var stage_after: Node3D = screen.find_child("FarmStage", true, false) as Node3D
	_check(stage_after != null and stage_after.get_instance_id() == stage_id,
		"3D: the same world instance survives UI rebuilds")
	_check(screen.find_children("FarmStage", "", true, false).size() == 1,
		"3D: rebuilds do not duplicate the world")
	_check(screen.find_children("FarmScene", "", true, false).size() == 1,
		"3D: rebuilds do not duplicate the farm container")
	await _release(viewport)
	await _frames(2)
	_check(not is_instance_valid(stage), "3D: the world is freed with the screen")
	_check(not is_instance_valid(farm_viewport),
		"3D: the viewport is freed with the screen")


## Every learner-facing label respects the 20 px floor at the design viewport.
func _check_typography() -> void:
	var built: Array = await _build()
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	_check(int(screen.call("_fs", 1, 1)) >= 20, "the font helper never returns below 20 px")
	var names: Array[String] = [
		"TitleLabel", "StepLabel", "HomeButton", "ProgressLabel",
		"InstructionsTitle", "ChallengeLabel", "BoardPrompt", "WordCard",
		"SentenceCaption", "AudioStatus", "NextButton", "PreviousButton",
	]
	for i: int in 6:
		names.append("InstructionText%d" % (i + 1))
	for word: String in TARGETS:
		names.append("WordCard_%s" % word)
	for node_name: String in names:
		var control: Control = screen.find_child(node_name, true, false) as Control
		_check(control != null, "typography: %s exists" % node_name)
		if control != null:
			var size: int = control.get_theme_font_size("font_size")
			_check(size >= 20, "typography: %s is %d px (>= 20)" % [node_name, size])
	await _release(viewport)


## The seven required states at all four viewports: no scrolling, required
## content present, and no overlapping primary controls.
func _check_viewport_matrix() -> void:
	for size: Vector2 in VIEWPORTS:
		var built: Array = await _build(size)
		var viewport: SubViewport = built[0] as SubViewport
		var screen: Control = built[1] as Control
		var tag: String = "%dx%d" % [int(size.x), int(size.y)]
		await _assert_state(screen, tag, "intro", true, false)
		for _i: int in 9:
			_press_name(screen, "NextButton")
			await _frames(1)
		await _assert_state(screen, tag, "item10", true, false)
		_press_name(screen, "NextButton")
		await _frames(2)
		await _assert_state(screen, tag, "item11_round2", false, true)
		for _i: int in 4:
			_press_name(screen, "NextButton")
			await _frames(1)
		await _assert_state(screen, tag, "item15", false, true)
		_press_name(screen, "WordCard_help")
		await _frames(2)
		await _assert_state(screen, tag, "preview", false, true)
		_press_name(screen, "NextButton")
		await _frames(2)
		while int(screen.get("item_index")) < 19:
			_press_name(screen, "NextButton")
			await _frames(1)
		_press_name(screen, "NextButton")
		await _frames(8)
		await _assert_state(screen, tag, "completion", false, false, true)
		await _release(viewport)


func _assert_state(screen: Control, tag: String, state: String,
		picture: bool, no_picture: bool, completion: bool = false) -> void:
	var label: String = "%s %s" % [tag, state]
	_check(screen.find_child("FarmScene", true, false) != null,
		label + ": the 3D farm is present")
	_check(screen.find_child("FarmStage", true, false) != null,
		label + ": the 3D world is present")
	var scroll: ScrollContainer = screen.find_child("PageScroll", true, false) as ScrollContainer
	_check(scroll != null, label + ": the page scroll exists")
	if scroll != null:
		var page: Control = scroll.get_child(0) as Control
		_check(page != null, label + ": the page column exists")
		if page != null:
			var content: float = page.get_combined_minimum_size().y
			var available: float = scroll.size.y
			_check(not scroll.get_v_scroll_bar().visible and content <= available + 1.0,
				"%s: no vertical scrolling (%.0f / %.0f)" % [label, content, available])
	if completion:
		_check(screen.find_child("CompletionPanel", true, false) != null,
			label + ": the completion panel is shown")
		_check(screen.find_child("PracticeAgainButton", true, false) != null,
			label + ": PRACTICE AGAIN is available")
		_check(screen.find_child("BackToFarmButton", true, false) != null,
			label + ": BACK TO FARM is available")
		return
	_check(screen.find_child("InstructionsPanel", true, false) != null,
		label + ": the instructions are visible")
	_check(screen.find_child("WordPalette", true, false) != null,
		label + ": the word palette is visible")
	for word: String in TARGETS:
		_check(screen.find_child("WordCard_%s" % word, true, false) != null,
			"%s: the %s card is present" % [label, word])
	_check(screen.find_child("SentenceTokens", true, false) != null,
		label + ": the target sentence is present")
	var clue: Control = screen.find_child("PictureClueFrame", true, false) as Control
	var no_clue: Control = screen.find_child("NoPictureClue", true, false) as Control
	_check(clue != null and clue.visible == picture,
		"%s: the picture clue visibility is %s" % [label, str(picture)])
	_check(no_clue != null and no_clue.visible == no_picture,
		"%s: the no-picture board visibility is %s" % [label, str(no_picture)])
	var prev: Control = screen.find_child("PreviousButton", true, false) as Control
	var next: Control = screen.find_child("NextButton", true, false) as Control
	_check(prev != null and prev.is_visible_in_tree(), label + ": PREVIOUS is visible")
	_check(next != null and next.is_visible_in_tree(), label + ": NEXT is visible")
	if state == "item11_round2":
		_check(_text_of(screen, "BoardPrompt").begins_with("ROUND 2"),
			label + ": the Round 2 announcement is shown")
	else:
		_check(not _text_of(screen, "BoardPrompt").begins_with("ROUND 2"),
			label + ": no stale Round 2 announcement")
	_no_overlap(prev, next, label)
	_no_overlap(screen.find_child("InstructionsPanel", true, false) as Control,
		screen.find_child("MainColumn", true, false) as Control, label)
	_no_overlap(screen.find_child("WordCard", true, false) as Control,
		screen.find_child("SpeakerButton", true, false) as Control, label)
	for i: int in TARGETS.size() - 1:
		_no_overlap(screen.find_child("WordCard_%s" % TARGETS[i], true, false) as Control,
			screen.find_child("WordCard_%s" % TARGETS[i + 1], true, false) as Control, label)


func _no_overlap(a: Control, b: Control, label: String) -> void:
	if a == null or b == null or not a.is_visible_in_tree() or not b.is_visible_in_tree():
		return
	_check(not a.get_global_rect().intersects(b.get_global_rect()),
		"%s: %s and %s do not overlap" % [label, a.name, b.name])


func _press_name(screen: Control, node_name: String) -> void:
	var button: Button = screen.find_child(node_name, true, false) as Button
	if button != null:
		button.pressed.emit()


func _frames(count: int) -> void:
	for _i: int in count:
		await get_tree().process_frame
