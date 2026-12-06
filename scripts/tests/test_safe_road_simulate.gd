extends Node
## Focused regression test for Session 2 - ROAD Activity 3 SIMULATE.

const SCREEN: String = "res://scenes/ui/SafeRoadSimulate.tscn"
const HUB_SCREEN: String = "res://scenes/ui/WordTrailSession.tscn"
const TARGETS: Array = ["we", "can", "help", "said", "and"]
const TITLE_TEXT: String = "The Safe Road Word Trail"
const PART1_EXPECTED: Array = [
	["we", ["we", "can", "help"]],
	["can", ["said", "can", "and"]],
	["help", ["help", "we", "said"]],
	["said", ["and", "help", "said"]],
	["and", ["can", "and", "we"]],
	["we", ["help", "we", "can"]],
	["said", ["said", "and", "help"]],
	["can", ["we", "said", "can"]],
	["and", ["and", "help", "said"]],
	["help", ["can", "help", "we"]],
]
const PART2_EXPECTED: Array = [
	["We can help.", "we", ["we", "can", "help"]],
	["We can help.", "can", ["we", "can", "help"]],
	["We can help.", "help", ["we", "can", "help"]],
	["We can help and share.", "and", ["we", "and", "can"]],
	["We said we can help.", "said", ["help", "said", "and"]],
	["We said we can help.", "we", ["can", "we", "said"]],
	["We can help and share.", "and", ["help", "can", "and"]],
	["They said we can help.", "said", ["said", "we", "help"]],
	["They said we can help.", "can", ["and", "can", "said"]],
	["We said we can help and share.", "help", ["said", "help", "and"]],
]
const INSTRUCTIONS: Array = [
	"1. Listen carefully as the app reads the sentence, \"We can help.\"",
	"2. Read the sentence on the screen and look at the picture clues.",
	"3. Tap the word named by the app.",
	"4. In the next activity, choose the correct word from three choices.",
	"5. Listen again or use the picture clues if you need help.",
	"6. Practice the target words: we, can, help, said, and and.",
]
const CHALLENGE: String = (
	"Can you recognize the words and understand the message? "
	+ "Remember, we can help when we work together!")
const SUCCESS: String = "Great job! You found the correct word!"
const RETRY: String = "Try again! Listen carefully and look at the words."
const SIZES: Array = [
	Vector2(1280, 720), Vector2(1024, 600), Vector2(960, 540),
	Vector2(854, 480), Vector2(800, 450), Vector2(800, 600), Vector2(600, 800),
]

var _failures: int = 0
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("test_safe_road_simulate")
	get_tree().current_scene = null
	SafeRoadSimulate.suppress_navigation = true
	GameState.reset_progress()
	GameState.set_profile("AWD", "boy")
	await get_tree().process_frame

	await _check_route()
	await _check_content()
	await _check_discussion()
	await _check_part1()
	await _check_part2()
	await _check_completion()
	for size: Vector2 in SIZES:
		await _check_layout(size)

	SafeRoadSimulate.suppress_navigation = false
	if not _save.finish():
		_failures += 1
	if _failures == 0:
		print("RESULT: PASS - Safe Road SIMULATE delivers 10 + 10 client-exact items.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d Safe Road Simulate error(s)." % _failures)
	get_tree().quit(1)


func _build(size: Vector2) -> Array:
	UIKit.forced_viewport_size = size
	UIKit.begin(size)
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(int(size.x), int(size.y))
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var screen: Control = (load(SCREEN) as PackedScene).instantiate() as Control
	viewport.add_child(screen)
	for frame: int in 4:
		await get_tree().process_frame
	return [viewport, screen]


func _release(viewport: SubViewport) -> void:
	viewport.queue_free()
	await get_tree().process_frame
	UIKit.forced_viewport_size = Vector2.ZERO


func _check_route() -> void:
	var overlay: Script = load("res://scripts/gameplay/activity_overlay.gd") as Script
	for key: String in ["HOSTED_SCREENS", "SELF_NAVIGATING_SCREENS"]:
		var listed: Array = overlay.get_script_constant_map().get(key, []) as Array
		_check(listed.has(SCREEN), "Simulate scene registered in %s" % key)
	if not GameState.unlocked_locations.has("road"):
		GameState.unlocked_locations.append("road")
	var hub: Control = (load(HUB_SCREEN) as PackedScene).instantiate() as Control
	hub.set("entry_location", "road")
	add_child(hub)
	await get_tree().process_frame
	var card: Control = hub.find_child("StepCard_step3", true, false) as Control
	var wired: bool = false
	if card != null:
		for child: Node in card.get_children():
			if child is Button:
				for connection: Dictionary in (child as Button).pressed.get_connections():
					var callback: Callable = connection.get("callable", Callable()) as Callable
					if callback.is_valid() and callback.get_method() == "_open_step":
						wired = true
	_check(wired, "ROAD SIMULATE card routes to the new activity")
	var path: String = str(hub.get_script().get_script_constant_map().get(
		"SAFE_ROAD_SIMULATE_SCENE", ""))
	_check(ResourceLoader.exists(path), "Simulate destination scene exists")
	hub.queue_free()
	await get_tree().process_frame


func _check_content() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var table: Dictionary = screen.get_script().get_script_constant_map()
	_check(str(table.get("TARGETS", [])) == str(TARGETS), "five target words are exact")
	var p1: Array = table.get("PART1", []) as Array
	var p2: Array = table.get("PART2", []) as Array
	_check(p1.size() == 10 and p2.size() == 10, "two ten-item parts exist")
	for index: int in 10:
		var row: Dictionary = p1[index]
		var expected: Array = PART1_EXPECTED[index]
		_check(str(row["target"]) == str(expected[0])
			and str(row["choices"]) == str(expected[1]),
			"part 1 item %d is client-exact" % (index + 1))
		var part2row: Dictionary = p2[index]
		var expected2: Array = PART2_EXPECTED[index]
		_check(str(part2row["sentence"]) == str(expected2[0])
			and str(part2row["target"]) == str(expected2[1])
			and str(part2row["choices"]) == str(expected2[2]),
			"part 2 item %d is client-exact" % (index + 1))
	var steps: Array = table.get("INSTRUCTIONS", []) as Array
	for index: int in mini(steps.size(), INSTRUCTIONS.size()):
		_check(str(steps[index]) == str(INSTRUCTIONS[index]),
			"instruction %d is exact" % (index + 1))
	_check(str(table.get("CHALLENGE", "")) == CHALLENGE, "challenge wording is exact")
	await _release(viewport)


func _check_discussion() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	_check(str(screen.get("phase")) == "discussion", "discussion opens first")
	var text: String = _collect_text(screen)
	_check(text.contains(TITLE_TEXT), "activity title is shown in discussion")
	_check(text.contains("We can help."), "discussion presents the sentence")
	_check(text.contains("Who can help?") and text.contains("What does the sentence tell us?"),
		"discussion asks both guided questions")
	_check(text.contains("we") and text.contains("can") and text.contains("help")
		and text.contains("said") and text.contains("and"),
		"discussion introduces all five target words")
	var listen: Button = screen.find_child("DiscussionListenButton", true, false) as Button
	if listen != null:
		listen.pressed.emit()
		await get_tree().process_frame
		_check(str(screen.get("last_audio_request")) == "We can help.",
			"READ ALOUD speaks the discussion sentence")
	var continue_button: Button = screen.find_child("DiscussionContinueButton", true, false) as Button
	if continue_button != null:
		continue_button.pressed.emit()
		await get_tree().process_frame
	_check(str(screen.get("phase")) == "instructions", "discussion leads to instructions")
	text = _collect_text(screen)
	for step: String in INSTRUCTIONS:
		_check(text.contains(step), "instruction displays: %s" % step)
	_check(text.contains(CHALLENGE), "challenge is displayed")
	var start: Button = screen.find_child("StartButton", true, false) as Button
	if start != null:
		start.pressed.emit()
		await get_tree().process_frame
	_check(str(screen.get("phase")) == "part1" and int(screen.get("item_index")) == 0,
		"START SIMULATE begins Part 1 item 1")
	await _release(viewport)


func _check_part1() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	screen.set("phase", "part1")
	for index: int in 10:
		screen.set("item_index", index)
		screen.set("score", 0)
		screen.set("part1_score", 0)
		screen.set("answered", false)
		(screen.get("missed") as Array).clear()
		(screen.get("item_attempts") as Dictionary).clear()
		(screen.get("item_resolved") as Dictionary).clear()
		screen.call("_rebuild")
		await get_tree().process_frame
		var expected: Array = PART1_EXPECTED[index]
		var choices: Array[Button] = _choices(screen)
		_check(choices.size() == 3, "part 1 item %d shows three signs" % (index + 1))
		if choices.size() == 3:
			for slot: int in 3:
				_check(choices[slot].text == str((expected[1] as Array)[slot]),
					"part 1 item %d choice %d is exact" % [index + 1, slot + 1])
		_check(screen.find_child("RequestedWord", true, false) == null,
			"part 1 item %d does not print the spoken target" % (index + 1))
		var listen: Button = screen.find_child("ListenButton", true, false) as Button
		var replay: Button = screen.find_child("ReplayButton", true, false) as Button
		_check(listen != null and replay != null,
			"part 1 item %d shows LISTEN and REPLAY" % (index + 1))
		if listen != null:
			listen.pressed.emit()
			await get_tree().process_frame
			_check(str(screen.get("last_audio_request")) == str(expected[0]),
				"part 1 item %d speaks the requested word" % (index + 1))
			_check(int(screen.get("score")) == 0,
				"part 1 item %d listening scores nothing" % (index + 1))
		if replay != null:
			replay.pressed.emit()
			await get_tree().process_frame
			_check(str(screen.get("last_audio_request")) == str(expected[0]),
				"part 1 item %d replay repeats the same word" % (index + 1))
		var wrong: Button = null
		for button: Button in choices:
			if not _same(button.text, str(expected[0])):
				wrong = button
				break
		if wrong != null:
			wrong.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("score")) == 0, "part 1 item %d wrong scores nothing" % (index + 1))
			_check(_text_of(screen, "Feedback") == RETRY,
				"part 1 item %d shows retry feedback" % (index + 1))
			_check((screen.get("missed") as Array).size() == 1,
				"part 1 item %d records the missed word once" % (index + 1))
			_check(not (screen.find_child("NextButton", true, false) as Button).visible,
				"part 1 item %d hides NEXT after a wrong sign" % (index + 1))
		var right: Button = _find_choice(screen, str(expected[0]), wrong)
		if right != null:
			right.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("score")) == 1, "part 1 item %d correct scores once" % (index + 1))
			_check(_text_of(screen, "ScoreCount") == "Score: 1 / 20",
				"part 1 item %d score updates in /20 format" % (index + 1))
			_check(_text_of(screen, "Feedback") == SUCCESS,
				"part 1 item %d shows success feedback" % (index + 1))
			_check((screen.find_child("NextButton", true, false) as Button).visible,
				"part 1 item %d offers NEXT" % (index + 1))
			right.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("score")) == 1,
				"part 1 item %d duplicate tap scores once" % (index + 1))
	# Boundary: after item 10 NEXT enters the part transition, never completion.
	screen.set("phase", "part1")
	screen.set("item_index", 9)
	screen.set("answered", true)
	(screen.get("item_resolved") as Dictionary)[9] = true
	screen.call("_rebuild")
	await get_tree().process_frame
	var boundary_next: Button = screen.find_child("NextButton", true, false) as Button
	if boundary_next != null and boundary_next.visible:
		boundary_next.pressed.emit()
		await get_tree().process_frame
	_check(str(screen.get("phase")) == "part_transition",
		"tenth Part 1 NEXT enters the part transition")
	_check(not bool(screen.get("completed")), "Part 1 does not complete the activity")
	_check(screen.find_child("PartTransitionPanel", true, false) != null,
		"part transition panel is shown")
	await _release(viewport)


func _check_part2() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	screen.set("phase", "part2")
	for index: int in 10:
		screen.set("item_index", 10 + index)
		screen.set("score", 0)
		screen.set("part2_score", 0)
		screen.set("answered", false)
		(screen.get("missed") as Array).clear()
		(screen.get("item_attempts") as Dictionary).clear()
		(screen.get("item_resolved") as Dictionary).clear()
		screen.call("_rebuild")
		await get_tree().process_frame
		var expected: Array = PART2_EXPECTED[index]
		_check(_text_of(screen, "SentenceText") == str(expected[0]),
			"part 2 item %d sentence is exact" % (index + 1))
		_check(_text_of(screen, "RequestedWord") == "Find the word: \"%s\"." % str(expected[1]),
			"part 2 item %d request is exact" % (index + 1))
		_check(screen.find_child("PictureClue", true, false) != null,
			"part 2 item %d shows a picture clue" % (index + 1))
		var choices: Array[Button] = _choices(screen)
		_check(choices.size() == 3, "part 2 item %d shows three signs" % (index + 1))
		if choices.size() == 3:
			for slot: int in 3:
				_check(choices[slot].text == str((expected[2] as Array)[slot]),
					"part 2 item %d choice %d is exact" % [index + 1, slot + 1])
		var replay: Button = screen.find_child("ReplayButton", true, false) as Button
		if replay != null:
			replay.pressed.emit()
			await get_tree().process_frame
			_check(str(screen.get("last_audio_request")) == str(expected[0]),
				"part 2 item %d replay speaks the sentence" % (index + 1))
		var wrong: Button = null
		for button: Button in choices:
			if not _same(button.text, str(expected[1])):
				wrong = button
				break
		if wrong != null:
			wrong.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("score")) == 0, "part 2 item %d wrong scores nothing" % (index + 1))
			_check(_text_of(screen, "Feedback") == RETRY,
				"part 2 item %d shows retry feedback" % (index + 1))
		var right: Button = _find_choice(screen, str(expected[1]), wrong)
		if right != null:
			right.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("score")) == 1, "part 2 item %d correct scores once" % (index + 1))
			_check(_text_of(screen, "Feedback") == SUCCESS,
				"part 2 item %d shows success feedback" % (index + 1))
			_check((screen.find_child("NextButton", true, false) as Button).visible,
				"part 2 item %d offers NEXT" % (index + 1))
			right.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("score")) == 1,
				"part 2 item %d duplicate tap scores once" % (index + 1))
	await _release(viewport)


func _check_completion() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	screen.set("phase", "part2")
	screen.set("item_index", 19)
	screen.set("score", 19)
	screen.set("part1_score", 10)
	screen.set("part2_score", 9)
	for index: int in 20:
		(screen.get("item_attempts") as Dictionary)[index] = 1
		(screen.get("item_resolved") as Dictionary)[index] = true
	(screen.get("item_attempts") as Dictionary)[19] = 2
	(screen.get("item_resolved") as Dictionary)[19] = true
	(screen.get("missed") as Array).append("help")
	var sentinel_trail: Dictionary = GameState.word_trail.duplicate(true)
	sentinel_trail["sentinel_activity3"] = {"keep": true}
	GameState.word_trail = sentinel_trail
	screen.call("_rebuild")
	await get_tree().process_frame
	var right: Button = _find_choice(screen, "help")
	if right != null:
		right.pressed.emit()
		await get_tree().process_frame
	var next: Button = screen.find_child("NextButton", true, false) as Button
	if next != null:
		next.pressed.emit()
		await get_tree().process_frame
	_check(bool(screen.get("completed")), "completion is reached after item 20")
	_check(str(screen.get("phase")) == "complete", "completion phase is authoritative")
	_check(_text_of(screen, "CompletionScore") == "Total score: 20 / 20",
		"completion shows total score")
	_check(_text_of(screen, "CompletionScorePart1") == "Part 1 Score: 10 / 10",
		"completion shows Part 1 score")
	_check(_text_of(screen, "CompletionScorePart2") == "Part 2 Score: 10 / 10",
		"completion shows Part 2 score")
	_check(_text_of(screen, "WordsMastered") == "Words mastered: we, can, said, and",
		"mastery excludes the word that needed a retry")
	_check(_text_of(screen, "WordsReview") == "Words needing review: help",
		"review lists the retried word")
	_check(bool((GameState.word_trail.get("sentinel_activity3", {}) as Dictionary)
		.get("keep", false)), "other word_trail records are preserved by Activity 3")
	var saved: Dictionary = GameState.word_trail.get("road_activity3_simulate", {}) as Dictionary
	_check(bool(saved.get("completed", false)) and int(saved.get("score", 0)) == 20
		and int(saved.get("part1_score", 0)) == 10
		and int(saved.get("part2_score", 0)) == 10
		and int(saved.get("total", 0)) == 20,
		"Activity 3 saves its own additive record")
	_check(GameState.word_trail_step_completed("road", "step3"),
		"Activity 3 also writes the canonical record the Road hub reads")
	var stats: Dictionary = saved.get("word_stats", {}) as Dictionary
	_check(int((stats.get("help", {}) as Dictionary).get("retries", 0)) == 1,
		"per-word retry data is saved")
	screen.call("_finish")
	await get_tree().process_frame
	_check(int(screen.get("next_press_count")) == 1, "repeated completion stays idempotent")
	var back: Button = screen.find_child("BackToRoad", true, false) as Button
	if back != null:
		back.pressed.emit()
		await get_tree().process_frame
	_check(int(screen.get("home_press_count")) >= 1, "BACK TO ROAD is wired")
	await _release(viewport)


func _check_layout(size: Vector2) -> void:
	var built: Array = await _build(size)
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var tag: String = "%dx%d" % [int(size.x), int(size.y)]
	var landscape: bool = size.x > size.y
	var scroll: ScrollContainer = screen.find_child("PageScroll", true, false) as ScrollContainer
	_check(scroll != null and scroll.vertical_scroll_mode == (
		ScrollContainer.SCROLL_MODE_DISABLED if landscape
		else ScrollContainer.SCROLL_MODE_AUTO), "%s: scroll mode" % tag)
	_check(screen.find_child("DiscussionPanel", true, false) != null,
		"%s: discussion laid out" % tag)
	var continue_button: Button = screen.find_child("DiscussionContinueButton", true, false) as Button
	if continue_button != null:
		continue_button.pressed.emit()
		await get_tree().process_frame
	_check(screen.find_child("InstructionsPanel", true, false) != null,
		"%s: instructions laid out" % tag)
	var start: Button = screen.find_child("StartButton", true, false) as Button
	if start != null:
		start.pressed.emit()
		await get_tree().process_frame
	for node_name: String in ["TopRow", "ExploreStage", "SignpostRow", "AnswerPanel",
			"ListenButton", "ReplayButton", "FeedbackPanel", "ProgressPanel"]:
		var node: Control = screen.find_child(node_name, true, false) as Control
		_check(node != null, "%s: %s exists" % [tag, node_name])
		if landscape and node != null:
			_check(_inside(node.get_global_rect(), Rect2(Vector2.ZERO, size)),
				"%s: %s fits viewport" % [tag, node_name])
	for button: Button in _choices(screen):
		_check(button.size.x >= 44.0 and button.size.y >= 44.0,
			"%s: sign '%s' is tappable" % [tag, button.text])
		if landscape:
			_check(_inside(button.get_global_rect(), Rect2(Vector2.ZERO, size)),
				"%s: sign '%s' is on screen" % [tag, button.text])
	var stage_rect: Rect2 = _rect_of(screen, "ExploreStage")
	var wrong: Button = null
	for button: Button in _choices(screen):
		if not _same(button.text, "we"):
			wrong = button
			break
	if wrong != null:
		wrong.pressed.emit()
		await get_tree().process_frame
		_check(_rect_of(screen, "ExploreStage") == stage_rect,
			"%s: feedback does not move the stage" % tag)
	var right: Button = _find_choice(screen, "we", wrong)
	if right != null:
		right.pressed.emit()
		await get_tree().process_frame
		if landscape:
			_check(_rect_of(screen, "ExploreStage") == stage_rect,
				"%s: correct feedback does not move the stage" % tag)
		var next: Button = screen.find_child("NextButton", true, false) as Button
		_check(next != null and next.visible and
			(not landscape or _inside(next.get_global_rect(), Rect2(Vector2.ZERO, size))),
			"%s: NEXT visible on screen" % tag)
	screen.set("phase", "part2")
	screen.set("item_index", 10)
	screen.call("_rebuild")
	await get_tree().process_frame
	_check(_text_of(screen, "SentenceText") == "We can help.",
		"%s: Part 2 sentence visible" % tag)
	_check(screen.find_child("PictureClue", true, false) != null,
		"%s: picture clue visible" % tag)
	_check(_choices(screen).size() == 3, "%s: Part 2 has three signs" % tag)
	await _release(viewport)


# ---------- helpers ----------

func _choices(screen: Node) -> Array[Button]:
	var out: Array[Button] = []
	_collect_buttons(screen, out)
	return out


func _collect_buttons(node: Node, out: Array[Button]) -> void:
	for child: Node in node.get_children():
		if child is Button and (child as Button).name.begins_with("Choice_"):
			out.append(child as Button)
		_collect_buttons(child, out)


func _find_choice(screen: Node, text: String, exclude: Button = null) -> Button:
	for button: Button in _choices(screen):
		if button != exclude and _same(button.text, text):
			return button
	return null


func _text_of(screen: Node, node_name: String) -> String:
	var label: Label = screen.find_child(node_name, true, false) as Label
	return label.text if label != null else "<missing>"


func _rect_of(screen: Node, node_name: String) -> Rect2:
	var node: Control = screen.find_child(node_name, true, false) as Control
	return node.get_global_rect() if node != null else Rect2()


func _inside(inner: Rect2, outer: Rect2) -> bool:
	return inner.position.x >= outer.position.x - 1.0 \
		and inner.position.y >= outer.position.y - 1.0 \
		and inner.end.x <= outer.end.x + 1.0 \
		and inner.end.y <= outer.end.y + 1.0


func _collect_text(node: Node) -> String:
	var out: String = ""
	if node is Label:
		out += str((node as Label).text) + "\n"
	elif node is Button:
		out += str((node as Button).text) + "\n"
	for child: Node in node.get_children():
		out += _collect_text(child)
	return out


func _same(left: String, right: String) -> bool:
	return left.strip_edges().to_lower() == right.strip_edges().to_lower()


func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ok   %s" % message)
		return
	_failures += 1
	print("   FAIL %s" % message)
