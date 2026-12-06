extends Node
## Focused regression test for Session 2 - ROAD / Activity 1 LEARN.

const SCREEN: String = "res://scenes/ui/SafeRoadWordTrail.tscn"
const TRAIL_SCREEN: String = "res://scenes/ui/WordTrailSession.tscn"
const HUB_SCREEN: String = "res://scenes/ui/HomeWordCorner.tscn"
const TARGETS: Array = ["we", "can", "help", "said", "and"]
const PART1_EXPECTED: Array = [
	["we", ["we", "can"]], ["can", ["help", "can"]], ["help", ["help", "said"]],
	["said", ["and", "said"]], ["and", ["and", "we"]], ["can", ["can", "help"]],
	["we", ["said", "we"]], ["and", ["and", "can"]], ["said", ["said", "help"]],
	["help", ["we", "help"]],
]
const PART2_EXPECTED: Array = [
	"we", "can", "help", "said", "and", "we", "help", "and", "can", "said",
]
const INTRO_STEPS: Array = [
	"1. Look at the word signposts along the village road.",
	"2. Tap each signpost to hear the word.",
	"3. Read the word aloud or repeat it after the app.",
	"4. Practice all five target words: we, can, help, said, and and.",
	"5. Follow the progress path to see how many words you have practiced.",
	"6. Complete the activity and do your best to learn all five words.",
]
const REMINDER: String = (
	"Stay on the safe walking path while learning new words. Enjoy your word adventure!")
const CHALLENGE: String = (
	"Can you practice all five words and help Jeljan and her friends "
	+ "reach the finish line safely?")
const COMPLETION_MESSAGE: String = (
	"Great job! Keep practicing your road words. You're ready to begin the Safe Road Word Trail!")
const SIZES: Array = [
	Vector2(1280, 720), Vector2(1024, 600), Vector2(960, 540),
	Vector2(854, 480), Vector2(800, 450), Vector2(800, 600), Vector2(600, 800),
]

var _failures: int = 0
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("test_safe_road_word_trail")
	get_tree().current_scene = null
	SafeRoadWordTrail.suppress_navigation = true
	GameState.reset_progress()
	GameState.set_profile("AWD", "boy")
	await get_tree().process_frame

	await _check_route()
	await _check_content()
	await _check_signposts()
	await _check_part1()
	await _check_part2()
	await _check_completion()
	for size: Vector2 in SIZES:
		await _check_layout(size)

	SafeRoadWordTrail.suppress_navigation = false
	if not _save.finish():
		_failures += 1
	if _failures == 0:
		print("RESULT: PASS - Safe Road Word Trail teaches five words and both 10-item parts.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d Safe Road error(s)." % _failures)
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
		_check(listed.has(SCREEN), "Safe Road is registered in %s" % key)
	if not GameState.unlocked_locations.has("road"):
		GameState.unlocked_locations.append("road")
	var trail: Control = (load(TRAIL_SCREEN) as PackedScene).instantiate() as Control
	trail.set("entry_location", "road")
	add_child(trail)
	await get_tree().process_frame
	var card: Control = trail.find_child("StepCard_step1", true, false) as Control
	var wired: bool = false
	if card != null:
		for child: Node in card.get_children():
			if child is Button:
				for connection: Dictionary in (child as Button).pressed.get_connections():
					var callback: Callable = connection.get("callable", Callable()) as Callable
					if callback.is_valid() and callback.get_method() == "_open_step":
						wired = true
	_check(wired and trail.find_child("OpenSafeRoadWordTrail", true, false) == null,
		"ROAD LEARN card is the single route and the duplicate banner is gone")
	var path: String = str(trail.get_script().get_script_constant_map().get("SAFE_ROAD_SCENE", ""))
	_check(ResourceLoader.exists(path), "Safe Road destination exists")
	trail.queue_free()
	await get_tree().process_frame


func _check_content() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var table: Dictionary = screen.get_script().get_script_constant_map()
	_check(str(table.get("TARGETS", [])) == str(TARGETS), "five target words are exact and ordered")
	var part1: Array = table.get("PART1", []) as Array
	var part2: Array = table.get("PART2", []) as Array
	_check(part1.size() == 10 and part2.size() == 10, "two 10-item parts exist")
	for index: int in 10:
		var row: Dictionary = part1[index]
		var expected: Array = PART1_EXPECTED[index]
		_check(str(row["target"]) == str(expected[0])
			and str(row["choices"]) == str(expected[1]),
			"part 1 item %d matches target and choice order" % (index + 1))
		_check(str(part2[index]) == str(PART2_EXPECTED[index]),
			"part 2 item %d matches the requested target" % (index + 1))
	var steps: Array = table.get("INTRO_STEPS", []) as Array
	for index: int in mini(steps.size(), INTRO_STEPS.size()):
		_check(str(steps[index]) == str(INTRO_STEPS[index]),
			"intro step %d matches the client wording" % (index + 1))
	_check(str(table.get("REMINDER", "")) == REMINDER, "client reminder is exact")
	_check(str(table.get("CHALLENGE", "")) == CHALLENGE, "client challenge is exact")
	var intro: Control = screen.find_child("IntroPanel", true, false) as Control
	_check(intro != null and intro.visible, "introduction is shown first")
	_check(screen.find_child("StartButton", true, false) != null, "START is available")
	_check(screen.find_child("SignpostRow", true, false) != null,
		"five signposts are visible during the introduction")
	await _release(viewport)


func _check_signposts() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var start: Button = screen.find_child("StartButton", true, false) as Button
	if start != null:
		start.pressed.emit()
		await get_tree().process_frame
	_check(str(screen.get("phase")) == "signposts", "START enters the signpost trail")
	_check(screen.find_child("ContinueButton", true, false) == null,
		"CONTINUE is locked before any word is practiced")
	_check(screen.find_child("PracticePicture_we", true, false) != null,
		"practice picture cues are shown during the road walk")
	var practiced_count: int = 0
	for word: String in TARGETS:
		var sign: Button = screen.find_child("Signpost_%s" % word, true, false) as Button
		_check(sign != null and sign.text == word, "signpost '%s' is visible" % word)
		if sign == null:
			continue
		sign.pressed.emit()
		await get_tree().process_frame
		_check(str(screen.get("last_audio_word")) == word,
			"signpost '%s' requests the correct word audio" % word)
		_check((screen.get("practiced") as Array).has(word),
			"signpost '%s' is marked practiced after a tap" % word)
		_check(_practice_count(screen) == "Words Practiced: %d / 5" % (
			(screen.get("practiced") as Array).size()), "practiced counter updates immediately")
		var again: Button = screen.find_child("Signpost_%s" % word, true, false) as Button
		practiced_count += 1
		if again != null:
			again.pressed.emit()
			await get_tree().process_frame
		_check((screen.get("practiced") as Array).size() == practiced_count,
			"replay cannot award extra practice for '%s'" % word)
		if practiced_count < TARGETS.size():
			_check(screen.find_child("ContinueButton", true, false) == null,
				"CONTINUE stays locked until all five words are practiced")
	_check((screen.get("practiced") as Array).size() == TARGETS.size(),
		"all five words are practiced")
	var marker: Control = screen.find_child("ProgressMarker_and", true, false) as Control
	_check(marker != null and bool(marker.get_meta("practiced", false)),
		"progress marker reflects practice")
	var continue_button: Button = screen.find_child("ContinueButton", true, false) as Button
	_check(continue_button != null and continue_button.visible,
		"CONTINUE appears after all five words are practiced")
	if continue_button != null:
		continue_button.pressed.emit()
		await get_tree().process_frame
	_check(str(screen.get("phase")) == "part1", "CONTINUE opens Part 1")
	await _release(viewport)


func _check_part1() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	screen.set("phase", "part1")
	screen.set("practice_complete", true)
	screen.call("_rebuild")
	await get_tree().process_frame
	for index: int in 10:
		screen.set("item_index", index)
		screen.set("score", 0)
		screen.set("part1_score", 0)
		screen.set("answered", false)
		screen.call("_rebuild")
		await get_tree().process_frame
		var expected: Array = PART1_EXPECTED[index]
		var choices: Array[Button] = _buttons_named(screen, "Choice_")
		_check(choices.size() == 2, "part 1 item %d shows two choices" % (index + 1))
		if choices.size() == 2:
			_check(choices[0].text == str((expected[1] as Array)[0])
				and choices[1].text == str((expected[1] as Array)[1]),
				"part 1 item %d keeps the supplied choice order" % (index + 1))
		var listen: Button = screen.find_child("ListenButton", true, false) as Button
		if listen != null:
			listen.pressed.emit()
			await get_tree().process_frame
			_check(str(screen.get("last_audio_word")) == str(expected[0]),
				"part 1 item %d plays the requested word audio" % (index + 1))
			_check(int(screen.get("score")) == 0,
				"part 1 item %d replay scores nothing" % (index + 1))
		var wrong: Button = null
		for button: Button in choices:
			if not _same(button.text, str(expected[0])):
				wrong = button
				break
		if wrong != null:
			wrong.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("score")) == 0, "part 1 item %d wrong choice scores nothing" % (index + 1))
			_check(_text_of(screen, "Feedback") == "Try again! Listen carefully.",
				"part 1 item %d shows retry feedback" % (index + 1))
			_check(not (screen.find_child("NextButton", true, false) as Button).visible,
				"part 1 item %d hides NEXT after a wrong choice" % (index + 1))
		var right: Button = _find_named(screen, "Choice_%s" % str(expected[0]), wrong)
		if right != null:
			right.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("score")) == 1, "part 1 item %d scores once" % (index + 1))
			_check(_text_of(screen, "ScoreCount") == "Score: 1 / 10",
				"part 1 item %d visible score updates in /10 format" % (index + 1))
			_check(_text_of(screen, "Feedback") == "Great job! Correct answer!",
				"part 1 item %d shows success feedback" % (index + 1))
			_check((screen.find_child("NextButton", true, false) as Button).visible,
				"part 1 item %d reveals NEXT" % (index + 1))
			right.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("score")) == 1, "part 1 item %d duplicate tap scores once" % (index + 1))
	_check((screen.get("missed") as Array).size() == TARGETS.size(),
		"part 1 missed words are recorded without duplicates")
	await _release(viewport)


func _check_part2() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	screen.set("phase", "part2")
	screen.call("_rebuild")
	await get_tree().process_frame
	for index: int in 10:
		screen.set("item_index", index)
		screen.set("score", 0)
		screen.set("answered", false)
		(screen.get("missed") as Array).clear()
		screen.call("_rebuild")
		await get_tree().process_frame
		var target: String = str(PART2_EXPECTED[index])
		_check(_text_of(screen, "RequestedWord") == "Find the word: %s" % target,
			"part 2 item %d shows the lowercase requested word" % (index + 1))
		var signs: Array[Button] = []
		for word: String in TARGETS:
			var sign: Button = screen.find_child("Signpost_%s" % word, true, false) as Button
			if sign != null:
				signs.append(sign)
		_check(signs.size() == TARGETS.size()
			and screen.find_child("Part2SignRow", true, false) == null,
			"part 2 item %d shows one unique set of five signposts" % (index + 1))
		var wrong: Button = null
		for sign: Button in signs:
			if not _same(sign.text, target):
				wrong = sign
				break
		if wrong != null:
			wrong.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("score")) == 0, "part 2 item %d wrong sign scores nothing" % (index + 1))
			_check((screen.get("missed") as Array).size() == 1,
				"part 2 item %d records the missed target once" % (index + 1))
			_check(not (screen.find_child("NextButton", true, false) as Button).visible,
				"part 2 item %d hides NEXT after a wrong sign" % (index + 1))
		var right: Button = screen.find_child("Signpost_%s" % target, true, false) as Button
		if right != null:
			right.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("score")) == 1, "part 2 item %d scores once" % (index + 1))
			_check(str(screen.get("last_audio_word")) == target,
				"part 2 item %d plays the requested word" % (index + 1))
			_check(_text_of(screen, "Feedback") == "Great job! Correct answer!",
				"part 2 item %d shows success feedback" % (index + 1))
			right.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("score")) == 1, "part 2 item %d duplicate tap scores once" % (index + 1))
	await _release(viewport)


func _check_completion() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	screen.set("phase", "part2")
	screen.set("item_index", 9)
	screen.set("score", 19)
	screen.set("part1_score", 10)
	screen.set("part2_score", 9)
	for word: String in TARGETS:
		(screen.get("practiced") as Array).append(word)
	(screen.get("missed") as Array).clear()
	(screen.get("missed") as Array).append("said")
	screen.call("_rebuild")
	await get_tree().process_frame
	var right: Button = screen.find_child("Signpost_said", true, false) as Button
	if right != null:
		right.pressed.emit()
		await get_tree().process_frame
	var next: Button = screen.find_child("NextButton", true, false) as Button
	if next != null:
		next.pressed.emit()
		await get_tree().process_frame
	_check(bool(screen.get("completed")), "completion is reached")
	_check(_text_of(screen, "CompletionScore") == "Score: 10 / 10",
		"completion uses the client's /10 Progress Record format")
	_check(_text_of(screen, "CompletionScorePart2") == "Part 2 Score: 10 / 10",
		"completion reports Part 2 separately in /10 format")
	_check(int(screen.get("score")) == 20, "combined internal score remains accurate")
	_check(_text_of(screen, "CompletionTotal") == "Total score: 20 / 20",
		"completion reports the clearly labelled overall score")
	_check(_text_of(screen, "CompletionPracticed") == "Words Practiced: 5 / 5",
		"completion reports five practiced words")
	_check(_text_of(screen, "MissedReview") == "Words to practice: said",
		"completion review lists missed words")
	_check(_text_of(screen, "CompletionMessage") == COMPLETION_MESSAGE,
		"completion encouragement is exact")
	var saved: Dictionary = GameState.word_trail.get("road_activity1_learn", {}) as Dictionary
	_check(bool(saved.get("completed", false)) and int(saved.get("score", 0)) == 20
		and int(saved.get("part1_score", 0)) == 10 and int(saved.get("part2_score", 0)) == 10,
		"Activity 1 saves its own completion record with both part scores")
	_check(GameState.word_trail_step_completed("road", "step1"),
		"Activity 1 also writes the canonical record the Road hub reads")
	_check(not (GameState.home_word_corner as Dictionary).has("step1")
		or str((GameState.home_word_corner as Dictionary).get("step1", "")) == "",
		"Session 1 records are untouched")
	screen.call("_finish")
	await get_tree().process_frame
	_check(bool(saved.get("completed", false)), "repeated completion stays idempotent")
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
		else ScrollContainer.SCROLL_MODE_AUTO),
		"%s: correct scroll mode" % tag)
	for node_name: String in ["DestinationSign", "HomeButton", "RoadScene", "SignpostRow",
			"ProgressPath", "IntroPanel", "StartButton"]:
		var node: Control = screen.find_child(node_name, true, false) as Control
		_check(node != null, "%s: %s exists" % [tag, node_name])
		if landscape and node != null:
			_check(_rect_inside(node.get_global_rect(), Rect2(Vector2.ZERO, size)),
				"%s: %s fits the viewport" % [tag, node_name])
	var home: Button = screen.find_child("HomeButton", true, false) as Button
	_check(home != null and home.size.x >= 44.0 and home.size.y >= 44.0,
		"%s: HOME is tappable" % tag)
	for sign: Button in _buttons_named(screen, "Signpost_"):
		_check(sign.size.x >= 44.0 and sign.size.y >= 44.0,
			"%s: signpost '%s' is tappable" % [tag, sign.text])
		if landscape:
			_check(_rect_inside(sign.get_global_rect(), Rect2(Vector2.ZERO, size)),
				"%s: signpost '%s' is on screen" % [tag, sign.text])
	var intro_rect: Rect2 = _rect_of(screen, "IntroPanel")
	var start: Button = screen.find_child("StartButton", true, false) as Button
	if start != null:
		start.pressed.emit()
		await get_tree().process_frame
	var trail_rect: Rect2 = _rect_of(screen, "QuestionPanel")
	_check(trail_rect != Rect2(), "%s: gameplay panel is built after START" % tag)
	var activity_rect: Rect2 = trail_rect
	var wrong: Button = screen.find_child("Signpost_can", true, false) as Button
	if wrong != null:
		wrong.pressed.emit()
		await get_tree().process_frame
		if landscape:
			_check(_rect_of(screen, "QuestionPanel") == activity_rect,
				"%s: feedback does not move the activity" % tag)
	var right: Button = screen.find_child("Signpost_we", true, false) as Button
	if right != null:
		right.pressed.emit()
		await get_tree().process_frame
		if landscape:
			_check(_rect_of(screen, "QuestionPanel") == activity_rect,
				"%s: correct feedback does not move the activity" % tag)
	screen.set("phase", "part1")
	screen.call("_rebuild")
	await get_tree().process_frame
	var choice: Button = screen.find_child("Choice_we", true, false) as Button
	var listen: Button = screen.find_child("ListenButton", true, false) as Button
	var hint: Button = screen.find_child("HintButton", true, false) as Button
	_check(choice != null and listen != null and hint != null,
		"%s: Part 1 controls are present" % tag)
	for control: Control in [choice, listen, hint]:
		if control != null:
			_check(control.size.x >= 44.0 and control.size.y >= 44.0,
				"%s: %s is tappable" % [tag, control.name])
	screen.set("phase", "part2")
	screen.call("_rebuild")
	await get_tree().process_frame
	_check(screen.find_child("Part2SignRow", true, false) == null
		and screen.find_child("Signpost_we", true, false) != null,
		"%s: Part 2 reuses the single authoritative signpost row" % tag)
	await _release(viewport)


# ---------- helpers ----------

func _buttons_named(node: Node, prefix: String) -> Array[Button]:
	var out: Array[Button] = []
	for child: Node in node.get_children():
		if child is Button and (child as Button).name.begins_with(prefix):
			out.append(child as Button)
		out.append_array(_buttons_named(child, prefix))
	return out


func _find_named(node: Node, name: String, exclude: Button = null) -> Button:
	for button: Button in _buttons_named(node, "Choice_"):
		if button != exclude and button.name == name:
			return button
	return null


func _text_of(screen: Control, node_name: String) -> String:
	var label: Label = screen.find_child(node_name, true, false) as Label
	return label.text if label != null else "<missing>"


func _practice_count(screen: Control) -> String:
	return _text_of(screen, "PracticeCount")


func _rect_of(screen: Control, node_name: String) -> Rect2:
	var node: Control = screen.find_child(node_name, true, false) as Control
	return node.get_global_rect() if node != null else Rect2()


func _rect_inside(inner: Rect2, outer: Rect2) -> bool:
	return inner.position.x >= outer.position.x - 1.0 \
		and inner.position.y >= outer.position.y - 1.0 \
		and inner.end.x <= outer.end.x + 1.0 \
		and inner.end.y <= outer.end.y + 1.0


func _same(left: String, right: String) -> bool:
	return left.strip_edges().to_lower() == right.strip_edges().to_lower()


func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ok   %s" % message)
		return
	_failures += 1
	print("   FAIL %s" % message)
