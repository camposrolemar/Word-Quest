extends Node
## Focused regression test for Session 2 - ROAD Activity 2 EXPLORE.

const SCREEN: String = "res://scenes/ui/SafeRoadExplore.tscn"
const HUB_SCREEN: String = "res://scenes/ui/WordTrailSession.tscn"
const TARGETS: Array = ["we", "can", "help", "said", "and"]
const TITLE_TEXT: String = "THE SAFE ROAD"
const TITLE_TEXT_2: String = "WORD TRAIL"
const PART1_EXPECTED: Array = [
	["we", ["we", "can", "help"]], ["can", ["said", "can", "and"]],
	["help", ["help", "we", "said"]], ["said", ["and", "help", "said"]],
	["and", ["can", "and", "we"]],
]
const PART2_EXPECTED: Array = [
	["We can help.", "we", ["we", "can", "help"]],
	["We can help.", "can", ["help", "can", "we"]],
	["We can help.", "help", ["can", "we", "help"]],
	["We can help and share.", "and", ["we", "and", "can"]],
	["We said we can help.", "said", ["help", "said", "and"]],
]
const INTRO_STEPS: Array = [
	"1. Listen carefully to the word spoken by the app.",
	"2. Read the three word signs displayed on the screen.",
	"3. Tap the road sign that matches the word you heard.",
	"4. Check the sign's feedback to see if your answer is correct.",
	"5. If you need help, tap REPLAY to hear the word again.",
	"6. Continue until you have practiced all five target words: we, can, help, said, and.",
]
const CHALLENGE: String = (
	"How many words can you recognize correctly? Listen carefully, choose wisely, and keep learning!")
const REMINDER: String = "Listen carefully, look at the words, and keep trying!"
const SUCCESS: String = "Great job! You found the correct word!"
const RETRY: String = "Try again! Listen carefully and look at the words."
const SIZES: Array = [
	Vector2(1280, 720), Vector2(1024, 600), Vector2(960, 540),
	Vector2(854, 480), Vector2(800, 450), Vector2(800, 600), Vector2(600, 800),
]

var _failures: int = 0
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("test_safe_road_explore")
	get_tree().current_scene = null
	SafeRoadExplore.suppress_navigation = true
	GameState.reset_progress()
	GameState.set_profile("AWD", "boy")
	await get_tree().process_frame

	await _check_route()
	await _check_content()
	await _check_presentation()
	await _check_part1()
	await _check_part2()
	await _check_sequential()
	await _check_completion()
	for size: Vector2 in SIZES:
		await _check_layout(size)

	SafeRoadExplore.suppress_navigation = false
	if not _save.finish():
		_failures += 1
	if _failures == 0:
		print("RESULT: PASS - Safe Road EXPLORE delivers 5 + 5 client-exact items.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d Safe Road Explore error(s)." % _failures)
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
	for frame: int in 12:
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
		_check(listed.has(SCREEN), "Explore scene registered in %s" % key)
	if not GameState.unlocked_locations.has("road"):
		GameState.unlocked_locations.append("road")
	var hub: Control = (load(HUB_SCREEN) as PackedScene).instantiate() as Control
	hub.set("entry_location", "road")
	add_child(hub)
	await get_tree().process_frame
	var card: Control = hub.find_child("StepCard_step2", true, false) as Control
	var wired: bool = false
	if card != null:
		for child: Node in card.get_children():
			if child is Button:
				for connection: Dictionary in (child as Button).pressed.get_connections():
					var callback: Callable = connection.get("callable", Callable()) as Callable
					if callback.is_valid() and callback.get_method() == "_open_step":
						wired = true
	_check(wired, "ROAD EXPLORE card routes to the new activity")
	var path: String = str(hub.get_script().get_script_constant_map().get(
		"SAFE_ROAD_EXPLORE_SCENE", ""))
	_check(ResourceLoader.exists(path), "Explore destination scene exists")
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
	_check(p1.size() == 5 and p2.size() == 5, "two five-item parts exist")
	for index: int in 5:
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
	var steps: Array = table.get("INTRO_STEPS", []) as Array
	for index: int in mini(steps.size(), INTRO_STEPS.size()):
		_check(str(steps[index]) == str(INTRO_STEPS[index]),
			"intro instruction %d is exact" % (index + 1))
	_check(str(table.get("CHALLENGE", "")) == CHALLENGE, "challenge wording is exact")
	_check(str(table.get("REMINDER", "")) == REMINDER, "reminder wording is exact")
	var intro: Control = screen.find_child("IntroPanel", true, false) as Control
	_check(intro != null and intro.visible, "introduction is shown first")
	_check(screen.find_child("StartButton", true, false) != null,
		"START EXPLORE is present")
	var text: String = _collect_text(screen)
	_check(text.contains(TITLE_TEXT) and text.contains(TITLE_TEXT_2),
		"activity title is shown")
	for step: String in INTRO_STEPS:
		_check(text.contains(step), "introduction displays: %s" % step)
	_check(text.contains(CHALLENGE) and text.contains(REMINDER),
		"challenge and reminder are displayed once")
	await _release(viewport)


func _check_part1() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var start: Button = screen.find_child("StartButton", true, false) as Button
	if start != null:
		start.pressed.emit()
		await get_tree().process_frame
	_check(str(screen.get("phase")) == "part1", "START begins Part 1")
	_check(str(screen.get("last_audio_request")) == "we"
		and bool(screen.get("last_audio_ok")),
		"START speaks the first target word automatically")
	for index: int in 5:
		screen.set("item_index", index)
		screen.set("score", 0)
		screen.set("part1_score", 0)
		screen.set("answered", false)
		(screen.get("missed") as Array).clear()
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
			"part 1 does not print the spoken target")
		var replay: Button = screen.find_child("ReplayButton", true, false) as Button
		_check(replay != null, "part 1 item %d shows REPLAY" % (index + 1))
		var next_early: Button = screen.find_child("NextButton", true, false) as Button
		_check(next_early != null and next_early.visible and next_early.disabled,
			"part 1 item %d NEXT is visible but disabled before answering" % (index + 1))
		_check(_text_of(screen, "PracticedCount") == "%d / 5" % index,
			"part 1 item %d unique-word counter before answering" % (index + 1))
		if replay != null:
			replay.pressed.emit()
			await get_tree().process_frame
			_check(str(screen.get("last_audio_request")) == str(expected[0]),
				"part 1 item %d replay repeats the same word" % (index + 1))
			_check(bool(screen.get("last_audio_ok")),
				"part 1 item %d replay reports audible speech" % (index + 1))
			_check(_voice_stream() == Session1Audio.simulate_word_stream(str(expected[0])),
				"part 1 item %d replay plays the female target recording" % (index + 1))
			_check(int(screen.get("score")) == 0,
				"part 1 item %d replaying scores nothing" % (index + 1))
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
			var next_wrong: Button = screen.find_child("NextButton", true, false) as Button
			_check(next_wrong != null and next_wrong.visible and next_wrong.disabled,
				"part 1 item %d NEXT stays disabled after a wrong sign" % (index + 1))
		var right: Button = _find_choice(screen, str(expected[0]), wrong)
		if right != null:
			right.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("score")) == 1, "part 1 item %d correct scores once" % (index + 1))
			_check(_text_of(screen, "ScoreCount") == "Score: 1 / 5",
				"part 1 item %d score updates in /5 format" % (index + 1))
			_check(_text_of(screen, "Feedback") == SUCCESS,
				"part 1 item %d shows success feedback" % (index + 1))
			var next_right: Button = screen.find_child("NextButton", true, false) as Button
			_check(next_right != null and next_right.visible and not next_right.disabled,
				"part 1 item %d offers an enabled NEXT" % (index + 1))
			_check(_text_of(screen, "PracticedCount") == "%d / 5" % (index + 1),
				"part 1 item %d unique-word counter increments once" % (index + 1))
			right.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("score")) == 1, "part 1 item %d duplicate tap scores once" % (index + 1))
			if replay != null:
				replay.pressed.emit()
				await get_tree().process_frame
				_check(int(screen.get("score")) == 1,
					"part 1 item %d replay after success scores once" % (index + 1))
	# Real boundary: after the fifth Part 1 item, NEXT must enter Part 2 item 1.
	screen.set("phase", "part1")
	screen.set("item_index", 4)
	screen.set("answered", false)
	screen.call("_rebuild")
	await get_tree().process_frame
	var last_right: Button = _find_choice(screen, "and")
	if last_right != null:
		last_right.pressed.emit()
		await get_tree().process_frame
	var boundary_next: Button = screen.find_child("NextButton", true, false) as Button
	if boundary_next != null:
		boundary_next.pressed.emit()
		await get_tree().process_frame
	_check(str(screen.get("phase")) == "part2" and int(screen.get("item_index")) == 0,
		"fifth Part 1 NEXT enters Part 2 item 1")
	_check(_text_of(screen, "SentenceText") == "We can help.",
		"Part 2 opens with the client sentence")
	_check(str(screen.get("last_audio_request")) == "Tap \"we\".",
		"Part 2 entry speaks the Tap instruction automatically")
	await _release(viewport)


func _check_part2() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	screen.set("phase", "part2")
	screen.call("_rebuild")
	await get_tree().process_frame
	for index: int in 5:
		screen.set("item_index", index)
		screen.set("score", 0)
		screen.set("part2_score", 0)
		screen.set("answered", false)
		(screen.get("missed") as Array).clear()
		screen.call("_rebuild")
		await get_tree().process_frame
		var expected: Array = PART2_EXPECTED[index]
		_check(_text_of(screen, "SentenceText") == str(expected[0]),
			"part 2 item %d sentence is exact" % (index + 1))
		_check(_text_of(screen, "RequestedWord") == "Tap \"%s\"." % str(expected[1]),
			"part 2 item %d request is exact" % (index + 1))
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
			_check(str(screen.get("last_audio_request")) == "Tap \"%s\"." % str(expected[1]),
				"part 2 item %d replay speaks the Tap instruction" % (index + 1))
			_check(int(screen.get("score")) == 0,
				"part 2 item %d replaying scores nothing" % (index + 1))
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
			_check((screen.get("missed") as Array).size() == 1,
				"part 2 item %d records missed target once" % (index + 1))
			var next_p2_wrong: Button = screen.find_child("NextButton", true, false) as Button
			_check(next_p2_wrong != null and next_p2_wrong.visible and next_p2_wrong.disabled,
				"part 2 item %d NEXT stays disabled after a wrong sign" % (index + 1))
		var right: Button = _find_choice(screen, str(expected[1]), wrong)
		if right != null:
			right.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("score")) == 1, "part 2 item %d correct scores once" % (index + 1))
			_check(_text_of(screen, "Feedback") == SUCCESS,
				"part 2 item %d shows success feedback" % (index + 1))
			var next_p2_right: Button = screen.find_child("NextButton", true, false) as Button
			_check(next_p2_right != null and next_p2_right.visible and not next_p2_right.disabled,
				"part 2 item %d offers an enabled NEXT" % (index + 1))
			right.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("score")) == 1, "part 2 item %d duplicate tap scores once" % (index + 1))
	await _release(viewport)


func _check_completion() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	screen.set("phase", "part2")
	screen.set("item_index", 4)
	screen.set("score", 9)
	screen.set("part1_score", 5)
	screen.set("part2_score", 4)
	(screen.get("missed") as Array).append("said")
	screen.call("_rebuild")
	await get_tree().process_frame
	var right: Button = _find_choice(screen, "said")
	if right != null:
		right.pressed.emit()
		await get_tree().process_frame
	var next: Button = screen.find_child("NextButton", true, false) as Button
	if next != null:
		next.pressed.emit()
		await get_tree().process_frame
	_check(bool(screen.get("completed")), "completion is reached")
	_check(_text_of(screen, "CompletionScore") == "Total score: 10 / 10",
		"completion shows total score")
	_check(_text_of(screen, "CompletionScorePart1") == "Part 1 Score: 5 / 5",
		"completion shows Part 1 score")
	_check(_text_of(screen, "CompletionScorePart2") == "Part 2 Score: 5 / 5",
		"completion shows Part 2 score")
	_check(_text_of(screen, "MissedReview") == "Words to practice: said",
		"completion shows deduplicated missed words")
	var saved: Dictionary = GameState.word_trail.get("road_activity2_explore", {}) as Dictionary
	_check(bool(saved.get("completed", false)) and int(saved.get("score", 0)) == 10
		and int(saved.get("part1_score", 0)) == 5 and int(saved.get("part2_score", 0)) == 5,
		"Activity 2 saves its own additive record")
	_check(GameState.word_trail_step_completed("road", "step2"),
		"Activity 2 also writes the canonical record the Road hub reads")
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
	var intro: Control = screen.find_child("IntroPanel", true, false) as Control
	_check(intro != null and intro.size.x > 0.0 and intro.size.y > 0.0,
		"%s: introduction laid out" % tag)
	var start: Button = screen.find_child("StartButton", true, false) as Button
	if start != null:
		start.pressed.emit()
		for settle_frame: int in 4:
			await get_tree().process_frame
	for node_name: String in ["TopRow", "ExploreStage", "SignpostRow", "AnswerPanel",
			"ReplayButton", "FeedbackPanel", "ProgressStrip", "PracticedCount"]:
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
		for settle_frame: int in 3:
			await get_tree().process_frame
		_check(_rect_of(screen, "ExploreStage") == stage_rect,
			"%s: feedback does not move the stage" % tag)
	var right: Button = _find_choice(screen, "we", wrong)
	if right != null:
		right.pressed.emit()
		for settle_frame: int in 3:
			await get_tree().process_frame
		if landscape:
			_check(_rect_of(screen, "ExploreStage") == stage_rect,
				"%s: correct feedback does not move the stage" % tag)
		var next: Button = screen.find_child("NextButton", true, false) as Button
		_check(next != null and next.visible and not next.disabled and
			(not landscape or _inside(next.get_global_rect(), Rect2(Vector2.ZERO, size))),
			"%s: NEXT visible and enabled on screen" % tag)
	screen.set("phase", "part2")
	screen.set("item_index", 0)
	screen.call("_rebuild")
	for settle_frame: int in 4:
		await get_tree().process_frame
	_check(_text_of(screen, "SentenceText") == "We can help.",
		"%s: Part 2 sentence visible" % tag)
	_check(_choices(screen).size() == 3, "%s: Part 2 has three signs" % tag)
	await _release(viewport)


func _check_presentation() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var backdrop: Control = screen.find_child("Road3DBackdrop", true, false) as Control
	_check(backdrop != null, "production 3D road backdrop exists")
	var sub: SubViewport = null
	var village: Node = null
	if backdrop != null:
		sub = backdrop.find_child("RoadBackdropViewport", true, false) as SubViewport
		village = backdrop.find_child("VillageWorld", true, false)
	_check(sub != null and sub.own_world_3d, "backdrop renders the real own-world village")
	_check(village != null and bool(village.get("hub_mode")),
		"backdrop village runs in presentation hub_mode")
	_check(village != null and village.get_node_or_null("Player") == null,
		"backdrop carries no gameplay player")
	_check(village != null and village.find_child("Road", true, false) != null,
		"production ROAD surface is present behind the UI")
	var sign_we: Node3D = null
	if backdrop != null:
		sign_we = backdrop.find_child("WordSign_we", true, false) as Node3D
	_check(sign_we != null and not sign_we.visible,
		"physical 3D word signs stay hidden behind the 2D choices")
	await _release(viewport)


func _check_sequential() -> void:
	# Pure production flow: START, then real REPLAY/correct/NEXT presses only.
	# This is the regression guard for the Part 2 index model (item 1 must not
	# repeat) and for auto-speak on every item entry.
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var start: Button = screen.find_child("StartButton", true, false) as Button
	if start != null:
		start.pressed.emit()
		await get_tree().process_frame
	_check(str(screen.get("last_audio_request")) == "we",
		"sequential: START auto-speaks the first word")
	var expected_total: int = 0
	for part: int in [1, 2]:
		for index: int in 5:
			var expected: Array = (PART1_EXPECTED[index] if part == 1
				else PART2_EXPECTED[index])
			var target: String = str(expected[0] if part == 1 else expected[1])
			var wanted_request: String = (target if part == 1
				else "Tap \"%s\"." % target)
			if part == 2:
				_check(_text_of(screen, "SentenceText") == str(expected[0]),
					"sequential part 2 item %d serves its own sentence" % (index + 1))
				_check(_text_of(screen, "RequestedWord") == "Tap \"%s\"." % target,
					"sequential part 2 item %d requests its own word" % (index + 1))
			var choices: Array[Button] = _choices(screen)
			_check(choices.size() == 3,
				"sequential part %d item %d shows three signs" % [part, index + 1])
			if choices.size() == 3:
				var slots: Array = (expected[1] as Array) if part == 1 else (expected[2] as Array)
				for slot: int in 3:
					_check(choices[slot].text == str(slots[slot]),
						"sequential part %d item %d choice %d is exact" % [part, index + 1, slot + 1])
			var replay: Button = screen.find_child("ReplayButton", true, false) as Button
			if replay != null:
				replay.pressed.emit()
				await get_tree().process_frame
				_check(str(screen.get("last_audio_request")) == wanted_request,
					"sequential part %d item %d replay requests its own audio" % [part, index + 1])
				_check(int(screen.get("score")) == expected_total,
					"sequential part %d item %d replay scores nothing" % [part, index + 1])
			var right: Button = _find_choice(screen, target)
			if right != null:
				right.pressed.emit()
				await get_tree().process_frame
			expected_total += 1
			_check(int(screen.get("score")) == expected_total,
				"sequential part %d item %d correct scores once" % [part, index + 1])
			if part == 1:
				_check(_text_of(screen, "PracticedCount") == "%d / 5" % (index + 1),
					"sequential part 1 item %d grows the unique-word counter" % (index + 1))
			else:
				_check(_text_of(screen, "PracticedCount") == "5 / 5",
					"sequential part 2 item %d does not double-count" % (index + 1))
				_check((screen.get("practiced_words") as Array).size() == 5,
					"sequential part 2 item %d keeps five unique words" % (index + 1))
			var next: Button = screen.find_child("NextButton", true, false) as Button
			if next != null:
				next.pressed.emit()
				await get_tree().process_frame
			if part == 1 and index < 4:
				_check(str(screen.get("phase")) == "part1"
					and int(screen.get("item_index")) == index + 1,
					"sequential part 1 advances to item %d" % (index + 2))
				_check(str(screen.get("last_audio_request"))
					== str(PART1_EXPECTED[index + 1][0]),
					"sequential part 1 item %d auto-speaks" % (index + 2))
			elif part == 1 and index == 4:
				_check(str(screen.get("phase")) == "part2"
					and int(screen.get("item_index")) == 0,
					"sequential boundary enters Part 2 item 1")
			elif part == 2 and index < 4:
				_check(str(screen.get("last_audio_request"))
					== "Tap \"%s\"." % str(PART2_EXPECTED[index + 1][1]),
					"sequential part 2 item %d auto-speaks its instruction" % (index + 2))
	_check(bool(screen.get("completed")), "sequential playthrough completes the activity")
	_check(_text_of(screen, "CompletionScore") == "Total score: 10 / 10",
		"sequential completion shows 10 / 10")
	await _release(viewport)


func _voice_stream() -> AudioStream:
	var player: AudioStreamPlayer = AudioManager.get_node_or_null("VoicePlayer") as AudioStreamPlayer
	return player.stream if player != null else null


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
