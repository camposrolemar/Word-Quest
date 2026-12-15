extends Node
## Focused regression test for Session 2 - ROAD Activity 4: PLAY.
## The Safe Road Word Trail: 10 listen-and-choose items + 10 find-the-word items.

const SCREEN: String = "res://scenes/ui/SafeRoadPlay.tscn"
const HUB_SCREEN: String = "res://scenes/ui/WordTrailSession.tscn"
const TARGETS: Array = ["we", "can", "help", "said", "and"]
const TITLE_TEXT: String = "The Safe Road Word Trail"
const INTRO_INSTRUCTION: String = (
	"Listen to the word, choose the correct answer, and follow the road "
	+ "to finish your word adventure!")
const SUCCESS: String = "Great job! That's the word!"
const RETRY: String = "Good try! Listen again and look at the words."
const COMPLETION_TITLE: String = "ROAD WORD TRAIL COMPLETE!"
const COMPLETION_MESSAGE: String = (
	"You made it to the end of the road! Great work learning new words!")

## Exact client Part 1 sequence (items 1-10), including choice order.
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
## Exact client Part 2 sequence (items 11-20): sentence, target, choices.
const PART2_EXPECTED: Array = [
	["We can help.", "we", ["we", "can", "help"]],
	["We can help.", "can", ["help", "can", "we"]],
	["We can help.", "help", ["can", "we", "help"]],
	["We can help and share.", "and", ["we", "and", "can"]],
	["We said we can help.", "said", ["help", "said", "and"]],
	["We said we can help.", "we", ["can", "we", "said"]],
	["We can help and share.", "and", ["help", "can", "and"]],
	["They said we can help.", "said", ["said", "we", "help"]],
	["They said we can help.", "can", ["and", "can", "said"]],
	["We said we can help and share.", "help", ["said", "help", "and"]],
]
const SIZES: Array = [
	Vector2(1280, 720), Vector2(1280, 576), Vector2(1024, 600), Vector2(960, 540),
	Vector2(854, 480), Vector2(800, 450), Vector2(800, 600), Vector2(600, 800),
]

var _failures: int = 0
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("test_safe_road_play")
	get_tree().current_scene = null
	SafeRoadPlay.suppress_navigation = true
	GameState.reset_progress()
	GameState.set_profile("AWD", "boy")
	await get_tree().process_frame

	await _check_route()
	await _check_content()
	await _check_part1()
	await _check_part2()
	await _check_completion()
	await _check_mastery_perfect()
	await _check_mastery_retries()
	await _check_mastery_mixed()
	await _check_mastery_replay()
	await _check_sequential()
	for size: Vector2 in SIZES:
		await _check_layout(size)
	await _check_accepted_legacy_clipping()

	SafeRoadPlay.suppress_navigation = false
	if not _save.finish():
		_failures += 1
	if _failures == 0:
		print("RESULT: PASS - Safe Road PLAY delivers 10 + 10 client-exact items.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d Safe Road Play error(s)." % _failures)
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
		_check(listed.has(SCREEN), "Play scene registered in %s" % key)
	if not GameState.unlocked_locations.has("road"):
		GameState.unlocked_locations.append("road")
	var hub: Control = (load(HUB_SCREEN) as PackedScene).instantiate() as Control
	hub.set("entry_location", "road")
	add_child(hub)
	await get_tree().process_frame
	# The scenic Road hub camera is built inside a detached SubViewport. If it is
	# oriented with look_at() before entering the tree, Godot reports "Node not
	# inside tree" and leaves the default identity orientation. Pin the intended
	# aim so that regression cannot pass silently again.
	var hub_cam: Camera3D = hub.find_child("RoadHubCamera", true, false) as Camera3D
	_check(hub_cam != null, "Road hub scenic camera exists")
	if hub_cam != null:
		var to_village: Vector3 = (Vector3(2.0, 1.0, -58.0) - hub_cam.global_position).normalized()
		var forward: Vector3 = -hub_cam.global_transform.basis.z
		_check(forward.dot(to_village) > 0.999,
			"Road hub scenic camera aims at the village, not the default orientation")
	var card: Control = hub.find_child("StepCard_step4", true, false) as Control
	var wired: bool = false
	if card != null:
		for child: Node in card.get_children():
			if child is Button:
				for connection: Dictionary in (child as Button).pressed.get_connections():
					var callback: Callable = connection.get("callable", Callable()) as Callable
					if callback.is_valid() and callback.get_method() == "_open_step":
						wired = true
	_check(wired, "ROAD PLAY card routes to the new activity")
	var path: String = str(hub.get_script().get_script_constant_map().get(
		"SAFE_ROAD_PLAY_SCENE", ""))
	_check(ResourceLoader.exists(path), "Play destination scene exists")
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
	_check(int(screen.call("total_questions")) == 20, "activity has twenty questions")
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
			"part 2 item %d is client-exact" % (index + 11))
	_check(str(table.get("INTRO_INSTRUCTION", "")) == INTRO_INSTRUCTION,
		"intro instruction is exact")
	_check(str(table.get("COMPLETION_TITLE", "")) == COMPLETION_TITLE,
		"completion heading is exact")
	var intro: Control = screen.find_child("IntroPanel", true, false) as Control
	_check(intro != null and intro.visible, "introduction is shown first")
	_check(screen.find_child("StartButton", true, false) != null, "START PLAY is present")
	var text: String = _collect_text(screen)
	_check(text.contains(TITLE_TEXT), "activity title is shown")
	var title_label: Label = screen.find_child("ActivityTitle", true, false) as Label
	_check(title_label != null and title_label.get_theme_font_size("font_size") >= 48,
		"activity title meets the 48px heading minimum")
	_check(text.contains(INTRO_INSTRUCTION), "short instruction is displayed")
	_check(text.contains("WE") and text.contains("CAN") and text.contains("HELP")
		and text.contains("SAID") and text.contains("AND"), "five words previewed")
	for index: int in 20:
		_check(screen.find_child("ProgressMarker_%02d" % (index + 1), true, false) != null,
			"progress marker %02d is present" % (index + 1))
	_check(_text_of(screen, "PracticedCount") == "0 / 5",
		"words-practiced counter starts at 0 / 5")
	_check(screen.find_child("Road3DBackdrop", true, false) != null,
		"real 3D road backdrop is present")
	_check(screen.find_child("BackButton", true, false) != null,
		"intro has a BACK escape")
	var steps: Array = table.get("INTRO_STEPS", []) as Array
	_check(steps.size() == 6, "six intro steps exist")
	_check(text.contains(str(table.get("REMINDER", ""))), "reminder is displayed")
	_check(text.contains(str(table.get("CHALLENGE", ""))), "challenge is displayed")
	_check(text.contains(COMPLETION_MESSAGE) == false,
		"completion message is not shown on the intro")
	_check_avatars(screen, true, "intro")
	var intro_panel: Control = screen.find_child("IntroPanel", true, false) as Control
	_check(intro_panel != null
		and _inside(intro_panel.get_global_rect(), Rect2(Vector2.ZERO, Vector2(1280, 720))),
		"intro instructions panel fits the design viewport")
	var start_b: Button = screen.find_child("StartButton", true, false) as Button
	_check(start_b != null and start_b.size.x >= 88.0 and start_b.size.y >= 88.0,
		"START PLAY meets the 88px floor at design size")
	var backdrop_before: Node = screen.find_child("Road3DBackdrop", true, false)
	screen.call("_rebuild")
	await get_tree().process_frame
	_check((screen.find_children("Road3DBackdrop", "Road3DPresentation", true, false)).size() == 1
		and screen.find_child("Road3DBackdrop", true, false) == backdrop_before,
		"3D backdrop survives rebuild as the same single instance")
	await _release(viewport)


func _check_part1() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var start: Button = screen.find_child("StartButton", true, false) as Button
	if start != null:
		start.pressed.emit()
		await get_tree().process_frame
	_check(str(screen.get("phase")) == "part1", "START PLAY begins Part 1")
	for index: int in 10:
		screen.set("item_index", index)
		screen.set("score", 0)
		screen.set("part1_score", 0)
		screen.set("answered", false)
		screen.set("wrong_choice", "")
		(screen.get("missed") as Array).clear()
		screen.call("_rebuild")
		await get_tree().process_frame
		if index == 0 or index == 9:
			_check_avatars(screen, true, "part1 item %d" % (index + 1))
		var expected: Array = PART1_EXPECTED[index]
		var choices: Array[Button] = _choices(screen)
		_check(choices.size() == 3, "part 1 item %d shows three signs" % (index + 1))
		if choices.size() == 3:
			for slot: int in 3:
				_check(choices[slot].text == str((expected[1] as Array)[slot]),
					"part 1 item %d choice %d is exact" % [index + 1, slot + 1])
			for button: Button in choices:
				_check(button.size.x >= 88.0 and button.size.y >= 88.0,
					"part 1 item %d sign '%s' is 88x88+" % [index + 1, button.text])
		_check(screen.find_child("RequestedWord", true, false) == null,
			"part 1 item %d does not print the spoken target" % (index + 1))
		_check(screen.find_child("SignpostRow", true, false) != null,
			"part 1 item %d uses the road-sign layout" % (index + 1))
		_check(_text_of(screen, "ProgressText") == "%d / 20" % (index + 1),
			"part 1 item %d progress is accurate" % (index + 1))
		var listen: Button = screen.find_child("ListenButton", true, false) as Button
		var replay: Button = screen.find_child("ReplayButton", true, false) as Button
		_check(listen != null and replay != null,
			"part 1 item %d shows LISTEN and REPLAY" % (index + 1))
		if listen != null:
			listen.pressed.emit()
			await get_tree().process_frame
			_check(str(screen.get("last_audio_request")) == str(expected[0]),
				"part 1 item %d speaks the requested word" % (index + 1))
			_check(bool(screen.get("last_audio_ok")),
				"part 1 item %d female voice actually plays" % (index + 1))
			_check(_voice_stream() == Session1Audio.simulate_word_stream(str(expected[0])),
				"part 1 item %d plays the established female recording" % (index + 1))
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
			var step_next: Button = screen.find_child("NextButton", true, false) as Button
			_check(step_next != null and step_next.visible and step_next.disabled,
				"part 1 item %d keeps NEXT visible but disabled after a wrong answer" % (index + 1))
		var right: Button = _find_choice(screen, str(expected[0]), wrong)
		if right != null:
			right.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("score")) == 0,
				"part 1 item %d retried correct earns no first-attempt point" % (index + 1))
			_check(_text_of(screen, "ScoreCount") == "Score: 0 / 20",
				"part 1 item %d score stays first-attempt accurate" % (index + 1))
			_check(_text_of(screen, "Feedback") == SUCCESS,
				"part 1 item %d shows success feedback" % (index + 1))
			var on_next: Button = screen.find_child("NextButton", true, false) as Button
			_check(on_next != null and on_next.visible and not on_next.disabled,
				"part 1 item %d enables NEXT after a correct answer" % (index + 1))
			right.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("score")) == 0, "part 1 item %d duplicate tap scores nothing" % (index + 1))
			if replay != null:
				replay.pressed.emit()
				await get_tree().process_frame
				_check(int(screen.get("score")) == 0,
					"part 1 item %d replay after success scores nothing" % (index + 1))
	# Real boundary: after item 10, NEXT must enter Part 2 item 11.
	screen.set("phase", "part1")
	screen.set("item_index", 9)
	screen.set("answered", false)
	screen.call("_rebuild")
	await get_tree().process_frame
	var last_right: Button = _find_choice(screen, "help")
	if last_right != null:
		last_right.pressed.emit()
		await get_tree().process_frame
	var boundary_next: Button = screen.find_child("NextButton", true, false) as Button
	if boundary_next != null:
		boundary_next.pressed.emit()
		await get_tree().process_frame
	_check(str(screen.get("phase")) == "part2" and int(screen.get("item_index")) == 10,
		"item 10 NEXT enters Part 2 item 11")
	_check(_text_of(screen, "SentenceText") == "We can help.",
		"Part 2 opens with the client sentence")
	await _release(viewport)


func _check_part2() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	screen.set("phase", "part2")
	screen.call("_rebuild")
	await get_tree().process_frame
	for index: int in 10:
		screen.set("item_index", 10 + index)
		screen.set("score", 0)
		screen.set("part2_score", 0)
		screen.set("answered", false)
		screen.set("wrong_choice", "")
		(screen.get("missed") as Array).clear()
		screen.call("_rebuild")
		await get_tree().process_frame
		if index == 0 or index == 9:
			_check_avatars(screen, true, "part2 item %d" % (index + 11))
		var expected: Array = PART2_EXPECTED[index]
		_check(_text_of(screen, "SentenceText") == str(expected[0]),
			"part 2 item %d sentence is exact" % (index + 11))
		_check(_text_of(screen, "RequestedWord") == "Find \"%s\"." % str(expected[1]),
			"part 2 item %d request is exact" % (index + 11))
		_check(screen.find_child("SentenceBoard", true, false) != null,
			"part 2 item %d uses a sentence board" % (index + 11))
		_check(screen.find_child("SignpostRow", true, false) == null,
			"part 2 item %d is visually distinct from Part 1" % (index + 11))
		_check(_text_of(screen, "ProgressText") == "%d / 20" % (index + 11),
			"part 2 item %d progress is accurate" % (index + 11))
		var choices: Array[Button] = _choices(screen)
		_check(choices.size() == 3, "part 2 item %d shows three word cards" % (index + 11))
		if choices.size() == 3:
			for slot: int in 3:
				_check(choices[slot].text == str((expected[2] as Array)[slot]),
					"part 2 item %d choice %d is exact" % [index + 11, slot + 1])
			for button: Button in choices:
				_check(button.size.x >= 88.0 and button.size.y >= 88.0,
					"part 2 item %d card '%s' is 88x88+" % [index + 11, button.text])
		var replay: Button = screen.find_child("ReplayButton", true, false) as Button
		var say_word: Button = screen.find_child("SayWordButton", true, false) as Button
		_check(replay != null and say_word != null,
			"part 2 item %d shows REPLAY and SAY WORD" % (index + 11))
		if replay != null:
			replay.pressed.emit()
			await get_tree().process_frame
			_check(str(screen.get("last_audio_request")) == str(expected[0]),
				"part 2 item %d replay speaks the sentence" % (index + 11))
		if say_word != null:
			say_word.pressed.emit()
			await get_tree().process_frame
			_check(str(screen.get("last_audio_request")) == str(expected[1]),
				"part 2 item %d can pronounce the target word" % (index + 11))
			_check(bool(screen.get("last_audio_ok"))
				and _voice_stream() == Session1Audio.simulate_word_stream(str(expected[1])),
				"part 2 item %d SAY WORD plays the female recording" % (index + 11))
		var wrong: Button = null
		for button: Button in choices:
			if not _same(button.text, str(expected[1])):
				wrong = button
				break
		if wrong != null:
			wrong.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("score")) == 0, "part 2 item %d wrong scores nothing" % (index + 11))
			_check(_text_of(screen, "Feedback") == RETRY,
				"part 2 item %d shows retry feedback" % (index + 11))
			_check((screen.get("missed") as Array).size() == 1,
				"part 2 item %d records the missed target once" % (index + 11))
			var p2_next: Button = screen.find_child("NextButton", true, false) as Button
			_check(p2_next != null and p2_next.visible and p2_next.disabled,
				"part 2 item %d keeps NEXT visible but disabled after a wrong answer" % (index + 11))
		var right: Button = _find_choice(screen, str(expected[1]), wrong)
		if right != null:
			right.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("score")) == 0,
				"part 2 item %d retried correct earns no first-attempt point" % (index + 11))
			_check(_text_of(screen, "Feedback") == SUCCESS,
				"part 2 item %d shows success feedback" % (index + 11))
			var p2_on_next: Button = screen.find_child("NextButton", true, false) as Button
			_check(p2_on_next != null and p2_on_next.visible and not p2_on_next.disabled,
				"part 2 item %d enables NEXT after a correct answer" % (index + 11))
			right.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("score")) == 0,
				"part 2 item %d duplicate tap scores nothing" % (index + 11))
	await _release(viewport)


func _check_completion() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	await _play_full(screen, [])
	_check_avatars(screen, true, "completion")
	_check(bool(screen.get("completed")), "completion is reached after item 20")
	_check(_text_of(screen, "CompletionTitle") == COMPLETION_TITLE,
		"completion shows the required heading")
	var completion_title: Label = screen.find_child("CompletionTitle", true, false) as Label
	_check(completion_title != null and completion_title.get_theme_font_size("font_size") >= 48,
		"completion title meets the 48px heading minimum")
	_check(_text_of(screen, "CompletionScore") == "Score: 20 / 20",
		"completion shows the real score")
	_check(_text_of(screen, "CompletionCompleted") == "Questions completed: 20 / 20",
		"completion shows the real completed-question count")
	_check(_text_of(screen, "CompletionScorePart1") == "Part 1 Score: 10 / 10",
		"completion shows Part 1 score")
	_check(_text_of(screen, "CompletionScorePart2") == "Part 2 Score: 10 / 10",
		"completion shows Part 2 score")
	_check(_text_of(screen, "CompletionWords") == "Words practiced: WE, CAN, HELP, SAID, AND",
		"completion lists the five target words")
	_check(_text_of(screen, "CompletionPercent") == "Accuracy: 100%",
		"completion shows first-attempt accuracy")
	_check(_text_of(screen, "CompletionMessage") == COMPLETION_MESSAGE,
		"completion shows the congratulatory message")
	_check(_text_of(screen, "CompletionWordStatus") ==
		"we: mastered · can: mastered · help: mastered · said: mastered · and: mastered",
		"completion shows per-word mastery status")
	_check(GameState.word_trail_step_completed("road", "step4"),
		"step4 is marked complete through the authoritative path")
	_check(GameState.attempts_for("road") >= 1,
		"completion records one real attempt for progression")
	screen.call("_finish")
	await get_tree().process_frame
	_check(GameState.attempts_for("road") == 1,
		"repeated completion does not duplicate the reward")
	# Missed-word review opens from completion and only plays audio.
	var review_button: Button = screen.find_child("ReviewWordsButton", true, false) as Button
	_check(review_button != null, "REVIEW WORDS is present on completion")
	if review_button != null:
		review_button.pressed.emit()
		await get_tree().process_frame
	_check(str(screen.get("phase")) == "review", "REVIEW WORDS opens the review screen")
	_check(screen.find_child("ReviewPanel", true, false) != null, "review panel is shown")
	var review_title: Label = screen.find_child("ReviewTitle", true, false) as Label
	_check(review_title != null and review_title.get_theme_font_size("font_size") >= 48,
		"review title meets the 48px heading minimum")
	var review_panel: Control = screen.find_child("ReviewPanel", true, false) as Control
	_check(review_title != null and review_panel != null
		and _inside(review_title.get_global_rect(), review_panel.get_global_rect()),
		"review title stays inside its panel")
	var review_intro: Control = screen.find_child("ReviewIntro", true, false) as Control
	_check(review_title != null and review_intro != null
		and not review_title.get_global_rect().intersects(review_intro.get_global_rect()),
		"review title does not overlap the review intro")
	var review_chip: Button = screen.find_child("ReviewWord_we", true, false) as Button
	_check(review_chip != null, "review lists the practiced word chips")
	if review_chip != null:
		review_chip.pressed.emit()
		await get_tree().process_frame
		_check(str(screen.get("last_audio_request")) == "we" and int(screen.get("score")) == 20,
			"review speaker plays audio only and changes no score")
	var back_results: Button = screen.find_child("BackToResults", true, false) as Button
	if back_results != null:
		back_results.pressed.emit()
		await get_tree().process_frame
	_check(str(screen.get("phase")) == "complete", "BACK TO RESULTS returns to completion")
	var back: Button = screen.find_child("BackToRoad", true, false) as Button
	if back != null:
		back.pressed.emit()
		await get_tree().process_frame
	_check(int(screen.get("home_press_count")) >= 1, "BACK TO ROAD is wired")
	await _release(viewport)


## Test 1 - a genuine 20-item perfect playthrough.
func _check_mastery_perfect() -> void:
	GameState.reset_progress()
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	await _play_full(screen, [])
	_check(int(screen.get("score")) == 20, "perfect run scores 20 / 20")
	_check(int(screen.get("part1_score")) == 10 and int(screen.get("part2_score")) == 10,
		"perfect run scores 10 / 10 in both parts")
	var results: Dictionary = screen.call("_compute_results") as Dictionary
	_check((results["mastered"] as Array).size() == 5,
		"perfect run masters all five target words")
	_check((results["practice"] as Array).is_empty(),
		"perfect run has no words needing practice")
	_check((results["retried"] as Array).is_empty(),
		"perfect run needed no retries")
	_check(_text_of(screen, "MissedReview") == "All 5 words mastered!",
		"perfect run shows a positive mastery message")
	_check(not _text_of(screen, "MissedReview").contains("Words to practice"),
		"perfect run does not list mastered words as needing practice")
	var saved: Dictionary = GameState.word_trail.get("road_activity4_play", {}) as Dictionary
	_check((saved.get("practice", []) as Array).is_empty()
		and (saved.get("mastered", []) as Array).size() == 5,
		"saved result reconciles mastery with the displayed result")
	_check((saved.get("missed", []) as Array).is_empty(),
		"saved legacy missed field is the reconciled practice list")
	await _release(viewport)


## Test 2 - mistakes followed by successful retries.
func _check_mastery_retries() -> void:
	GameState.reset_progress()
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	# Item index -> word: 0=we, 3=said, 11=can, 19=help.
	await _play_full(screen, [0, 3, 11, 19])
	_check(int(screen.get("score")) == 16,
		"retried run keeps its first-attempt score of 16 / 20")
	_check(int(screen.get("part1_score")) == 8 and int(screen.get("part2_score")) == 8,
		"first-attempt part scores exclude retried items")
	_check(_text_of(screen, "CompletionPercent") == "Accuracy: 80%",
		"retried run reports 80% first-attempt accuracy")
	var results: Dictionary = screen.call("_compute_results") as Dictionary
	_check((results["practice"] as Array).is_empty(),
		"words answered correctly after retries are not left needing practice")
	_check((results["mastered"] as Array).size() == 5,
		"all words mastered after retries")
	var retried: Array = results["retried"] as Array
	_check(retried.size() == 4 and retried.has("we") and retried.has("can")
		and retried.has("help") and retried.has("said"),
		"retry history is reported per word")
	_check(not retried.has("and"), "a word answered first-try is not marked retried")
	var records: Dictionary = screen.get("item_results") as Dictionary
	var first: Dictionary = records.get("0", {}) as Dictionary
	_check(int(first.get("attempts", 0)) == 2 and bool(first.get("correct", false))
		and not bool(first.get("first_try", false)),
		"a retried item records both attempts and its final correct answer")
	var stats: Dictionary = results["stats"] as Dictionary
	_check(int((stats["we"] as Dictionary).get("attempts", 0)) == 5
		and int((stats["we"] as Dictionary).get("correct", 0)) == 4,
		"per-word attempt and correct counts agree with the 20 answers")
	_check(_text_of(screen, "MissedReview") == (
		"All 5 words mastered! Needed a retry: we, can, help, said"),
		"completion distinguishes mastered-after-retry words")
	_check(not _text_of(screen, "MissedReview").contains("Words to practice"),
		"retried-but-mastered words are not listed as needing practice")
	await _release(viewport)


## Test 3 - mixed per-word results, checked directly against the result calculation.
func _check_mastery_mixed() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var records: Dictionary = {}
	for index: int in 20:
		records[str(index)] = {
			"target": _target_for(index),
			"part": 1 if index < 10 else 2,
			"attempts": 1, "correct": true, "first_try": true,
		}
	# Two "said" questions were never answered correctly; "can" needed one retry.
	(records["3"] as Dictionary)["correct"] = false
	(records["3"] as Dictionary)["first_try"] = false
	(records["6"] as Dictionary)["correct"] = false
	(records["6"] as Dictionary)["first_try"] = false
	(records["1"] as Dictionary)["attempts"] = 2
	(records["1"] as Dictionary)["first_try"] = false
	screen.set("item_results", records)
	var results: Dictionary = screen.call("_compute_results") as Dictionary
	var practice: Array = results["practice"] as Array
	_check(practice.size() == 1 and practice.has("said"),
		"only the word with unanswered-correct items needs practice")
	_check((results["mastered"] as Array).size() == 4
		and not (results["mastered"] as Array).has("said"),
		"each word's mastery is calculated independently")
	_check((results["retried"] as Array).has("can")
		and not (results["retried"] as Array).has("and"),
		"retry classification is per word, not a global default")
	var stats: Dictionary = results["stats"] as Dictionary
	_check(int((stats["said"] as Dictionary).get("presented", 0)) == 4
		and int((stats["said"] as Dictionary).get("correct", 0)) == 2,
		"Part 1 and Part 2 questions are both aggregated for a word")
	screen.set("mastered_words", results["mastered"])
	screen.set("practice_words", results["practice"])
	screen.set("retried_words", results["retried"])
	_check(str(screen.call("_review_text")) == "Words to practice: said | Mastered after retries: can",
		"mixed results review text lists practice and retry words separately")
	await _release(viewport)


## Test 4 - replay resets the active attempt without corrupting best-score or mastery data.
func _check_mastery_replay() -> void:
	GameState.reset_progress()
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	await _play_full(screen, [])
	var attempts_before: int = GameState.attempts_for("road")
	var saved_before: Dictionary = GameState.word_trail.get("road_activity4_play", {}) as Dictionary
	var replay: Button = screen.find_child("ReplayButton", true, false) as Button
	if replay != null:
		replay.pressed.emit()
		await get_tree().process_frame
	_check(str(screen.get("phase")) == "part1" and int(screen.get("score")) == 0
		and not bool(screen.get("completed")), "REPLAY ACTIVITY restarts cleanly")
	_check((screen.get("item_results") as Dictionary).is_empty()
		and (screen.get("practice_words") as Array).is_empty()
		and (screen.get("mastered_words") as Array).is_empty(),
		"replay clears per-word result state")
	_check(GameState.attempts_for("road") == attempts_before,
		"replay itself does not duplicate the prior attempt")
	await _play_full(screen, [])
	_check(int(screen.get("score")) == 20
		and _text_of(screen, "MissedReview") == "All 5 words mastered!",
		"the replay completion screen reflects its own attempt accurately")
	_check(GameState.attempts_for("road") == attempts_before,
		"an equal-score replay does not duplicate the reward")
	var saved_after: Dictionary = GameState.word_trail.get("road_activity4_play", {}) as Dictionary
	_check(int(saved_after.get("score", 0)) == int(saved_before.get("score", 0))
		and (saved_after.get("mastered", []) as Array).size() == 5,
		"best score and mastery survive replay")
	await _release(viewport)


## Pure sequential playthrough: real START/NEXT/choice presses only, no state
## poking. Guards the Part-1->Part-2 boundary, first-attempt scoring across
## retries, item-entry autoplay, and rapid-replay invariance.
func _check_sequential() -> void:
	GameState.reset_progress()
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var start: Button = screen.find_child("StartButton", true, false) as Button
	_check(start != null, "sequential: START PLAY exists")
	if start != null:
		start.pressed.emit()
		await get_tree().process_frame
	_check(str(screen.get("phase")) == "part1", "sequential: START enters Part 1")
	_check(str(screen.get("last_audio_request")) == "we" and bool(screen.get("last_audio_ok")),
		"sequential: item 1 auto-speaks the requested word")
	# Six rapid REPLAY presses: one narration, zero answer/score mutation.
	var replay_btn: Button = screen.find_child("ReplayButton", true, false) as Button
	if replay_btn != null:
		for press: int in 6:
			replay_btn.pressed.emit()
		await get_tree().process_frame
	_check(int(screen.get("score")) == 0 and int(screen.get("item_index")) == 0
		and (screen.get("attempts_by_item") as Dictionary).is_empty(),
		"sequential: rapid replay changes no score, attempt or item")
	_check(str(screen.get("last_audio_request")) == "we"
		and _voice_stream() == Session1Audio.simulate_word_stream("we"),
		"sequential: rapid replay repeats the same female recording")
	var wrong_items: Array[int] = [0, 5, 12]
	var expected_score: int = 0
	for index: int in 20:
		var target: String = _target_for(index)
		if index < 10:
			_check(str(screen.get("last_audio_request")) == target,
				"sequential item %d auto-speaks its word" % (index + 1))
		else:
			_check(str(screen.get("last_audio_request")) == str((PART2_EXPECTED[index - 10] as Array)[0]),
				"sequential item %d auto-speaks its sentence" % (index + 1))
		if wrong_items.has(index):
			var wrong: Button = _wrong_choice(screen, target)
			if wrong != null:
				wrong.pressed.emit()
				await get_tree().process_frame
			_check(int(screen.get("score")) == expected_score,
				"sequential item %d wrong tap scores nothing" % (index + 1))
			var step_next: Button = screen.find_child("NextButton", true, false) as Button
			_check(step_next != null and step_next.disabled,
				"sequential item %d NEXT stays disabled after a wrong tap" % (index + 1))
		else:
			expected_score += 1
		var right: Button = _find_choice(screen, target)
		_check(right != null, "sequential item %d correct choice exists" % (index + 1))
		if right != null:
			right.pressed.emit()
			await get_tree().process_frame
		_check(int(screen.get("score")) == expected_score,
			"sequential item %d score is first-attempt exact" % (index + 1))
		var attempts: Dictionary = screen.get("attempts_by_item") as Dictionary
		_check(int(attempts.get(str(index), 0)) == (2 if wrong_items.has(index) else 1),
			"sequential item %d attempt count is exact" % (index + 1))
		var next: Button = screen.find_child("NextButton", true, false) as Button
		if next != null:
			next.pressed.emit()
			await get_tree().process_frame
		if index == 9:
			_check(str(screen.get("phase")) == "part2" and int(screen.get("item_index")) == 10,
				"sequential: item 10 NEXT enters Part 2 item 11")
	_check(bool(screen.get("completed")) and str(screen.get("phase")) == "complete",
		"sequential: item 20 NEXT completes the activity")
	_check(int(screen.get("score")) == 17 and _text_of(screen, "CompletionPercent") == "Accuracy: 85%",
		"sequential: final score is 17 / 20 first-attempt (85%)")
	_check(GameState.attempts_for("road") == 1,
		"sequential: exactly one recorded attempt")
	await _release(viewport)


## Presentation avatar visibility (rail contract): rigs visible in every
## landscape phase, hidden in portrait. Checked via presentation state.
func _check_avatars(screen: Control, expected: bool, tag: String) -> void:
	var pres: Node = screen.find_child("Road3DBackdrop", true, false)
	_check(pres != null, "%s: 3D presentation present for avatar check" % tag)
	if pres == null:
		return
	_check(bool(pres.get("_avatars_visible")) == expected,
		"%s: avatar visibility flag is %s" % [tag, str(expected)])
	var learner: Node3D = pres.find_child("LearnerAvatar", true, false) as Node3D
	_check(learner != null and learner.visible == expected,
		"%s: learner rig visible=%s" % [tag, str(expected)])


func _voice_stream() -> AudioStream:
	var player: AudioStreamPlayer = AudioManager.get_node_or_null("VoicePlayer") as AudioStreamPlayer
	return player.stream if player != null else null


func _target_for(index: int) -> String:
	if index < 10:
		return str((PART1_EXPECTED[index] as Array)[0])
	return str((PART2_EXPECTED[index - 10] as Array)[1])


func _wrong_choice(screen: Node, target: String) -> Button:
	for button: Button in _choices(screen):
		if not _same(button.text, target):
			return button
	return null


func _play_full(screen: Control, wrong_items: Array[int]) -> void:
	screen.call("_reset_result_state")
	screen.set("phase", "part1")
	screen.set("item_index", 0)
	screen.set("score", 0)
	screen.set("part1_score", 0)
	screen.set("part2_score", 0)
	screen.set("completed", false)
	screen.set("completion_recorded", false)
	screen.set("wrong_choice", "")
	screen.call("_rebuild")
	await get_tree().process_frame
	for index: int in 20:
		var target: String = _target_for(index)
		if wrong_items.has(index):
			var wrong: Button = _wrong_choice(screen, target)
			if wrong != null:
				wrong.pressed.emit()
				await get_tree().process_frame
		var right: Button = _find_choice(screen, target)
		if right != null:
			right.pressed.emit()
			await get_tree().process_frame
		var next: Button = screen.find_child("NextButton", true, false) as Button
		if next != null and next.visible and not next.disabled:
			next.pressed.emit()
			await get_tree().process_frame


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
	if size == Vector2(1280, 576):
		var title_label: Label = screen.find_child("ActivityTitle", true, false) as Label
		_check(title_label != null and title_label.is_visible_in_tree()
			and title_label.get_theme_font_size("font_size") >= 20,
			"%s: activity title visible and >= 20 px" % tag)
		_check(title_label != null
			and _inside(title_label.get_global_rect(), Rect2(Vector2.ZERO, size)),
			"%s: activity title inside viewport" % tag)
		var intro_back: Button = screen.find_child("BackButton", true, false) as Button
		_check(intro_back != null and intro_back.is_visible_in_tree()
			and _inside(intro_back.get_global_rect(), Rect2(Vector2.ZERO, size)),
			"%s: BACK visible and usable on intro" % tag)
	var start: Button = screen.find_child("StartButton", true, false) as Button
	if start != null:
		start.pressed.emit()
		await get_tree().process_frame
	_check_avatars(screen, landscape, "%s gameplay" % tag)
	# Project typography floor: body text is never below 20px, at any supported size.
	for node_name: String in ["InstructionText", "AudioStatus", "ListenButton",
			"ReplayButton", "NextButton"]:
		var font_px: int = _font_size_of(screen, node_name)
		_check(font_px >= 20, "%s: %s font %d px >= 20" % [tag, node_name, font_px])
	for button: Button in _choices(screen):
		_check(button.get_theme_font_size("font_size") >= 20,
			"%s: choice '%s' font >= 20" % [tag, button.text])
	if landscape:
		var rail: Control = screen.find_child("GameplayRailColumn", true, false) as Control
		_check(rail != null and rail.get_global_rect().position.x >= 0.28 * size.x - 4.0,
			"%s: right rail leaves the left walker window clear" % tag)
	for node_name: String in ["TopRow", "PlayStage", "SignpostRow", "AnswerPanel",
			"ListenButton", "ReplayButton", "FeedbackPanel", "ProgressTrail", "ProgressPath"]:
		var node: Control = screen.find_child(node_name, true, false) as Control
		_check(node != null, "%s: %s exists" % [tag, node_name])
		if landscape and node != null:
			var fitted: bool = _inside(node.get_global_rect(), Rect2(Vector2.ZERO, size))
			if not fitted:
				print("LAYOUTDBG %s %s rect=%s viewport=%s" % [
					tag, node_name, str(node.get_global_rect()), str(size)])
			_check(fitted, "%s: %s fits viewport" % [tag, node_name])
	# Hard 88x88 raw floor for CHOICES at every landscape size (mounts/cards
	# carry raw floors); portrait keeps the scaled 44px floor (stacked layout
	# in a scrolling page, documented exception).
	var touch_floor: float = 88.0 if landscape else 44.0
	for button: Button in _choices(screen):
		_check(button.size.x >= touch_floor and button.size.y >= touch_floor,
			"%s: sign '%s' is tappable" % [tag, button.text])
		if landscape:
			_check(_inside(button.get_global_rect(), Rect2(Vector2.ZERO, size)),
				"%s: sign '%s' is on screen" % [tag, button.text])
	var stage_rect: Rect2 = _rect_of(screen, "PlayStage")
	var wrong: Button = null
	for button: Button in _choices(screen):
		if not _same(button.text, "we"):
			wrong = button
			break
	if wrong != null:
		wrong.pressed.emit()
		await get_tree().process_frame
		_check(_rect_of(screen, "PlayStage") == stage_rect,
			"%s: feedback does not move the stage" % tag)
	if size == Vector2(1280, 576):
		var stage_now: Rect2 = _rect_of(screen, "PlayStage")
		var feedback_rect: Rect2 = _rect_of(screen, "FeedbackPanel")
		for choice_button: Button in _choices(screen):
			_check(_inside(choice_button.get_global_rect(), stage_now),
				"%s: choice '%s' stays inside the stage" % [tag, choice_button.text])
			_check(not feedback_rect.intersects(choice_button.get_global_rect()),
				"%s: feedback does not overlap choice '%s'" % [tag, choice_button.text])
		for control_name: String in ["ListenButton", "ReplayButton", "NextButton"]:
			var control: Control = screen.find_child(control_name, true, false) as Control
			_check(control != null
				and _inside(control.get_global_rect(), Rect2(Vector2.ZERO, size)),
				"%s: %s on screen" % [tag, control_name])
			_check(control != null and not feedback_rect.intersects(control.get_global_rect()),
				"%s: feedback does not overlap %s" % [tag, control_name])
		var hud_back: Button = screen.find_child("HomeButton", true, false) as Button
		_check(hud_back != null and hud_back.is_visible_in_tree()
			and _inside(hud_back.get_global_rect(), Rect2(Vector2.ZERO, size)),
			"%s: BACK visible and usable in gameplay" % tag)
	var right: Button = _find_choice(screen, "we", wrong)
	if right != null:
		right.pressed.emit()
		await get_tree().process_frame
		if landscape:
			var after_correct: Rect2 = _rect_of(screen, "PlayStage")
			if after_correct != stage_rect:
				print("STAGEDBG %s before=%s after=%s answer=%s feedback=%s" % [
					tag, str(stage_rect), str(after_correct),
					str(_rect_of(screen, "AnswerPanel")), str(_rect_of(screen, "FeedbackPanel"))])
			_check(after_correct == stage_rect,
				"%s: correct feedback does not move the stage" % tag)
		var next: Button = screen.find_child("NextButton", true, false) as Button
		_check(next != null and next.visible and not next.disabled and
			(not landscape or _inside(next.get_global_rect(), Rect2(Vector2.ZERO, size))),
			"%s: NEXT visible and enabled on screen" % tag)
	screen.set("phase", "part2")
	screen.set("item_index", 10)
	screen.call("_rebuild")
	await get_tree().process_frame
	_check(_text_of(screen, "SentenceText") == "We can help.",
		"%s: Part 2 sentence visible" % tag)
	_check(_choices(screen).size() == 3, "%s: Part 2 has three cards" % tag)
	_check(screen.find_child("SentenceBoard", true, false) != null,
		"%s: Part 2 sentence board visible" % tag)
	for button: Button in _choices(screen):
		_check(button.size.x >= touch_floor and button.size.y >= touch_floor,
			"%s: Part 2 card '%s' meets the touch floor" % [tag, button.text])
		if landscape:
			_check(_inside(button.get_global_rect(), Rect2(Vector2.ZERO, size)),
				"%s: Part 2 card '%s' is on screen" % [tag, button.text])
	var board_node: Control = screen.find_child("SentenceBoard", true, false) as Control
	var sentence_node: Control = screen.find_child("SentenceText", true, false) as Control
	_check(board_node != null and sentence_node != null
		and _inside(sentence_node.get_global_rect(), board_node.get_global_rect()),
		"%s: sentence sits inside its board" % tag)
	await _release(viewport)


## The restored pre-D.1 results composition is taller than 854x480. This is an
## accepted legacy limitation, not a regression, and it is deliberately NOT
## worked around with scrolling, a compact layout or smaller typography.
func _check_accepted_legacy_clipping() -> void:
	var size: Vector2 = Vector2(854, 480)
	var built: Array = await _build(size)
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	screen.set("phase", "complete")
	screen.call("_rebuild")
	await get_tree().process_frame
	var path: Control = screen.find_child("ProgressPath", true, false) as Control
	var path_bottom: float = path.get_global_rect().end.y if path != null else -1.0
	_check(path != null and path_bottom > size.y,
		"854x480: documented pre-D.1 clipping accepted (ProgressPath bottom %.1f > %.1f)"
			% [path_bottom, size.y])
	var title: Control = screen.find_child("CompletionTitle", true, false) as Control
	_check(title != null and title.get_global_rect().position.y < size.y,
		"854x480: completion title stays visible above the accepted clip")
	var scroll: ScrollContainer = screen.find_child("PageScroll", true, false) as ScrollContainer
	_check(scroll != null and scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED,
		"854x480: accepted clipping is not worked around with scrolling")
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


## Effective runtime font size (theme override included), or -1 when absent.
func _font_size_of(screen: Node, node_name: String) -> int:
	var control: Control = screen.find_child(node_name, true, false) as Control
	return control.get_theme_font_size("font_size") if control != null else -1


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
