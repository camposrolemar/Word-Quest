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
	["said", ["can", "and", "said"]],
	["and", ["can", "and", "we"]],
	["we", ["help", "we", "can"]],
	["said", ["said", "and", "help"]],
	["can", ["we", "said", "can"]],
	["and", ["can", "and", "help"]],
	["help", ["can", "help", "we"]],
]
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
const INSTRUCTIONS: Array = [
	"1. Listen to \"We can help.\" Look at the picture clues.",
	"2. Tap the word the app asks for. Choose 1 of 3.",
	"3. Not sure? Listen again. Use the picture clues again.",
]
const CHALLENGE: String = (
	"Can you recognize the words and understand the message? "
	+ "Remember, we can help when we work together!")
const SUCCESS: String = "Great job! You found the correct word!"
const RETRY: String = "Try again! Listen carefully and look at the words."
const PART1_INSTRUCTION: String = (
	"Listen carefully to the app and choose the correct word from the three choices.")
const PART2_INSTRUCTION: String = (
	"Listen to the sentence. Read it carefully and find the target word from the three choices.")
const GUIDED_PROMPT: String = "Tap the word we."
const GUIDED_UTTERANCE: String = "We can help. Tap the word we."
const MASTERY_NOTE: String = (
	"Mastered means right on the first try, every time. "
	+ "Review words were answered correctly too!")
const GUIDED_SUCCESS: String = (
	"Great job! You tapped \"we\". \"We\" is a high-frequency word. "
	+ "We see it in many sentences.")
const GUIDED_RETRY: String = "Try again. Listen again, then tap \"we\" at the start of the sentence."
const OTHER_TARGETS: String = "Other target words: said, and."
const SIZES: Array = [
	Vector2(1280, 720), Vector2(1600, 720), Vector2(1024, 600), Vector2(960, 540),
	Vector2(854, 480), Vector2(800, 450), Vector2(800, 600), Vector2(600, 800),
]

var _failures: int = 0
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("test_safe_road_simulate")
	get_tree().current_scene = null
	SafeRoadSimulate.suppress_navigation = true
	GameState.reset_progress()
	GameState.set_profile("TEST_PLAYER_ONLY", "boy")
	await get_tree().process_frame

	await _check_route()
	await _check_content()
	await _check_intro()
	await _check_part1()
	await _check_part2()
	await _check_sequential()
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
	_check(str(table.get("PART1_INSTRUCTION", "")) == PART1_INSTRUCTION,
		"Part 1 in-play instruction is exact")
	_check(str(table.get("PART2_INSTRUCTION", "")) == PART2_INSTRUCTION,
		"Part 2 in-play instruction is exact")
	_check(str(table.get("GUIDED_DEMO_UTTERANCE", "")) == GUIDED_UTTERANCE
		and str(table.get("GUIDED_PROMPT", "")) == GUIDED_PROMPT
		and str(table.get("GUIDED_SUCCESS", "")) == GUIDED_SUCCESS
		and str(table.get("GUIDED_RETRY", "")) == GUIDED_RETRY
		and str(table.get("GUIDED_TARGET", "")) == "we",
		"guided demo strings are exact")
	_check(str(table.get("OTHER_TARGETS_TEXT", "")) == OTHER_TARGETS,
		"other-targets wording is exact")
	_check(screen.find_child("Road3DBackdrop", true, false) != null,
		"production 3D Road backdrop is present")
	await _release(viewport)


func _check_intro() -> void:
	# ONE combined intro screen: discussion content + instructions + the
	# unscored guided demo. START stays locked until "we" is tapped, and the
	# demo never touches scored state.
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	_check(str(screen.get("phase")) == "intro", "combined intro opens first")
	_check(screen.find_child("IntroPanel", true, false) != null,
		"combined intro panel is shown")
	_check(screen.find_child("DiscussionPanel", true, false) == null
		and screen.find_child("InstructionsPanel", true, false) == null,
		"no separate discussion/instructions screens remain")
	_check(screen.find_child("DiscussionContinueButton", true, false) == null,
		"no CONTINUE transition between intro screens")
	_check(screen.find_child("BackButton", true, false) != null,
		"intro has an upper-left BACK escape")
	var text: String = _collect_text(screen)
	_check(text.contains(TITLE_TEXT), "activity title is shown in intro")
	_check(text.contains("We can help."), "intro presents the sentence")
	_check(text.contains("Who can help?") and text.contains("What does the sentence tell us?"),
		"intro asks both guided questions")
	_check(text.contains(OTHER_TARGETS), "intro names said and and as other target words")
	_check(text.contains("we") and text.contains("can") and text.contains("help")
		and text.contains("said") and text.contains("and"),
		"intro introduces all five target words")
	for step: String in INSTRUCTIONS:
		_check(text.contains(step), "instruction displays: %s" % step)
	_check(text.contains(CHALLENGE), "challenge is displayed")
	_check(_text_of(screen, "DiscussionAnswer_2") == "It tells us we can help.",
		"second discussion answer keeps the original meaning, concisely")
	_check(text.contains("These words help us read messages quickly!"),
		"high-frequency word objective is present on the intro")
	_check(screen.find_child("IntroPictureClue", true, false) != null,
		"road picture clue is present beside the guided words")
	var intro_panel_node: Control = screen.find_child("IntroPanel", true, false) as Control
	_check(intro_panel_node != null
		and intro_panel_node.get_global_rect().position.x >= 0.28 * 1280.0 - 4.0,
		"intro panel sits in the right rail (walkers clear on the left)")
	var pres_node: Node = screen.find_child("Road3DBackdrop", true, false)
	var learner_node: Node3D = pres_node.find_child("LearnerAvatar", true, false) as Node3D \
		if pres_node != null else null
	_check(learner_node != null and learner_node.visible,
		"learner rig is visible on the intro in landscape")
	var start: Button = screen.find_child("StartButton", true, false) as Button
	_check(start != null and start.disabled, "START SIMULATE starts locked")
	if start != null:
		start.pressed.emit()
		await get_tree().process_frame
	_check(str(screen.get("phase")) == "intro",
		"START before the guided tap does not advance (handler guard)")
	# LISTEN-first regression: tapping the guided prompt speaker BEFORE
	# READ ALOUD must still speak sentence-then-prompt (one combined
	# utterance), never the prompt alone. Headless: no clip + no TTS, so
	# last_audio_ok is honestly false; the request string is the proof.
	var guided_listen: Button = screen.find_child(
		"GuidedListenButton", true, false) as Button
	if guided_listen != null:
		for press: int in 6:
			guided_listen.pressed.emit()
		await get_tree().process_frame
	_check(str(screen.get("last_audio_request")) == GUIDED_UTTERANCE
		and not bool(screen.get("last_audio_ok"))
		and bool(screen.get("_demo_reading"))
		and not bool(screen.get("guided_done"))
		and int(screen.get("score")) == 0 and start != null and start.disabled,
		"guided LISTEN first still speaks sentence-then-prompt, START locked")
	_check(_text_of(screen, "DiscussionAudioStatus")
		== "No voice available - read the words yourself.",
		"guided LISTEN failure status is honest headless")
	await get_tree().create_timer(1.4).timeout
	_check(not bool(screen.get("_demo_reading")),
		"shared demo speaking guard clears after the cooldown")
	var listen: Button = screen.find_child("DiscussionListenButton", true, false) as Button
	if listen != null:
		listen.pressed.emit()
		await get_tree().process_frame
	_check(str(screen.get("last_audio_request")) == GUIDED_UTTERANCE
		and not bool(screen.get("last_audio_ok")),
		"READ ALOUD speaks the same combined sentence-then-prompt utterance")
	_check(listen != null and listen.text == "READING...",
		"READ ALOUD shows its reading state synchronously")
	_check(_text_of(screen, "DiscussionAudioStatus")
		== "No voice available - read the sentence yourself.",
		"READ ALOUD failure status is honest headless")
	if listen != null:
		for press: int in 5:
			listen.pressed.emit()
		await get_tree().process_frame
	_check(bool(screen.get("_demo_reading")) and listen != null
		and listen.text == "READING...",
		"rapid READ ALOUD re-presses stay single-flight")
	await get_tree().create_timer(1.4).timeout
	_check(not bool(screen.get("_demo_reading")) and listen != null
		and listen.text == "READ ALOUD"
		and _text_of(screen, "DiscussionAudioStatus")
			== "Tap LISTEN or READ ALOUD to hear the sentence.",
		"speaking guard clears and status restores the combined hint")
	if start != null:
		start.pressed.emit()
		await get_tree().process_frame
	_check(str(screen.get("phase")) == "intro" and start.disabled,
		"speakers never unlock START (handler guard holds)")
	var guided_we_btn: Button = screen.find_child(
		"GuidedWord_we", true, false) as Button
	var guided_can_btn: Button = screen.find_child(
		"GuidedWord_can", true, false) as Button
	_check(guided_we_btn != null and guided_we_btn.text == "We"
		and guided_can_btn != null and guided_can_btn.text == "can",
		"guided sentence words are tappable buttons with exact text")
	var wrong_word: Button = screen.find_child(
		"GuidedWord_can", true, false) as Button
	if wrong_word != null:
		wrong_word.pressed.emit()
		await get_tree().process_frame
	_check(_text_of(screen, "GuidedFeedback") == GUIDED_RETRY,
		"guided wrong tap shows the retry guidance")
	_check(int(screen.get("score")) == 0 and int(screen.get("part1_score")) == 0
		and int(screen.get("part2_score")) == 0
		and (screen.get("missed") as Array).is_empty()
		and (screen.get("item_attempts") as Dictionary).is_empty()
		and not bool(screen.get("guided_done")) and start != null and start.disabled,
		"guided wrong tap scores nothing and changes no scored state")
	_check(wrong_word != null and not wrong_word.disabled,
		"guided wrong word stays enabled for unlimited retries")
	if wrong_word != null:
		wrong_word.pressed.emit()
		await get_tree().process_frame
	_check(_text_of(screen, "GuidedFeedback") == GUIDED_RETRY
		and str(screen.get("last_audio_request")) == GUIDED_UTTERANCE
		and int(screen.get("score")) == 0 and start != null and start.disabled,
		"second guided wrong tap repeats guidance, still unscored and locked")
	var right_word: Button = screen.find_child(
		"GuidedWord_we", true, false) as Button
	if right_word != null:
		right_word.pressed.emit()
		await get_tree().process_frame
	_check(_text_of(screen, "GuidedFeedback") == GUIDED_SUCCESS,
		"guided correct tap names the word and its high-frequency status")
	_check(bool(screen.get("guided_done")) and start != null and not start.disabled,
		"guided correct tap unlocks START SIMULATE")
	_check(int(screen.get("score")) == 0
		and (screen.get("item_attempts") as Dictionary).is_empty(),
		"guided demo is unscored")
	if right_word != null:
		right_word.pressed.emit()
		await get_tree().process_frame
	_check(int(screen.get("score")) == 0 and start != null and not start.disabled,
		"duplicate guided tap stays unscored and START stays unlocked")
	if wrong_word != null:
		wrong_word.pressed.emit()
		await get_tree().process_frame
	_check(_text_of(screen, "GuidedFeedback") == GUIDED_SUCCESS
		and bool(screen.get("guided_done")) and int(screen.get("score")) == 0,
		"post-demo wrong-word emit is ignored (early return)")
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
		screen.set("wrong_choice", "")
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
		_check(_text_of(screen, "InstructionText") == PART1_INSTRUCTION,
			"part 1 item %d shows the Part 1 instruction" % (index + 1))
		var listen: Button = screen.find_child("ListenButton", true, false) as Button
		var replay: Button = screen.find_child("ReplayButton", true, false) as Button
		_check(listen != null and replay != null,
			"part 1 item %d shows LISTEN and REPLAY" % (index + 1))
		if listen != null:
			listen.pressed.emit()
			await get_tree().process_frame
			_check(str(screen.get("last_audio_request")) == str(expected[0]),
				"part 1 item %d speaks the requested word" % (index + 1))
			_check(_voice_stream() == Session1Audio.simulate_word_stream(str(expected[0])),
				"part 1 item %d plays the female target recording" % (index + 1))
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
			_check((screen.find_child("NextButton", true, false) as Button).visible
				and (screen.find_child("NextButton", true, false) as Button).disabled,
				"part 1 item %d NEXT stays visible but disabled after a wrong sign" % (index + 1))
			_check(wrong.disabled, "part 1 item %d wrong sign is disabled for retry" % (index + 1))
		var right: Button = _find_choice(screen, str(expected[0]), wrong)
		if right != null:
			right.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("score")) == 1, "part 1 item %d correct scores once" % (index + 1))
			_check(_text_of(screen, "ScoreCount") == "Score: 1 / 20",
				"part 1 item %d score updates in /20 format" % (index + 1))
			_check(_text_of(screen, "Feedback") == SUCCESS,
				"part 1 item %d shows success feedback" % (index + 1))
			_check((screen.find_child("NextButton", true, false) as Button).visible
				and not (screen.find_child("NextButton", true, false) as Button).disabled,
				"part 1 item %d NEXT is enabled after a correct sign" % (index + 1))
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
		screen.set("wrong_choice", "")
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
		_check(_text_of(screen, "Part2InstructionText") == PART2_INSTRUCTION,
			"part 2 item %d shows the Part 2 instruction" % (index + 1))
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
			_check((screen.find_child("NextButton", true, false) as Button).visible
				and not (screen.find_child("NextButton", true, false) as Button).disabled,
				"part 2 item %d NEXT is enabled after a correct sign" % (index + 1))
			right.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("score")) == 1,
				"part 2 item %d duplicate tap scores once" % (index + 1))
	await _release(viewport)


func _check_sequential() -> void:
	# True playthrough with real presses only (Church/EXPLORE pattern): no
	# seeded scores or attempts. One deliberate wrong tap on item 20 drives
	# the mastery/review assertions below from actual play.
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	_check(str(screen.get("phase")) == "intro",
		"sequential: combined intro opens first")
	var guided: Button = screen.find_child("GuidedWord_we", true, false) as Button
	if guided != null:
		guided.pressed.emit()
		await get_tree().process_frame
	var start: Button = screen.find_child("StartButton", true, false) as Button
	_check(start != null and not start.disabled,
		"sequential: guided tap unlocks START")
	if start != null:
		start.pressed.emit()
		await get_tree().process_frame
	_check(str(screen.get("phase")) == "part1" and int(screen.get("item_index")) == 0,
		"sequential: START begins at item 1")
	var listener: Button = screen.find_child("ListenButton", true, false) as Button
	if listener != null:
		for press: int in 6:
			listener.pressed.emit()
		await get_tree().process_frame
		_check(int(screen.get("score")) == 0 and not bool(screen.get("answered"))
			and int(screen.get("item_index")) == 0
			and str(screen.get("last_audio_request")) == "we",
			"sequential: six LISTEN presses change no game state")
	for index: int in 20:
		var expected: Array = PART1_EXPECTED[index] if index < 10 else PART2_EXPECTED[index - 10]
		var target: String = str(expected[0]) if index < 10 else str(expected[1])
		_check(int(screen.get("item_index")) == index,
			"sequential: item %d is current before answering" % (index + 1))
		if index == 19:
			var wrong_first: Button = null
			for button: Button in _choices(screen):
				if not _same(button.text, target):
					wrong_first = button
					break
			if wrong_first != null:
				wrong_first.pressed.emit()
				await get_tree().process_frame
				_check(int(screen.get("score")) == 19,
					"sequential: item 20 wrong tap scores nothing")
				var replay: Button = screen.find_child(
					"ReplayButton", true, false) as Button
				if replay != null:
					replay.pressed.emit()
					await get_tree().process_frame
				_check(int(screen.get("score")) == 19
					and str(screen.get("last_audio_request"))
						== str((expected as Array)[0]),
					"sequential: REPLAY after a wrong tap speaks the sentence, scores nothing")
		var right: Button = _find_choice(screen, target)
		if right != null:
			right.pressed.emit()
			await get_tree().process_frame
		_check(int(screen.get("score")) == index + 1,
			"sequential: item %d correct scores cumulatively" % (index + 1))
		var next: Button = screen.find_child("NextButton", true, false) as Button
		if next != null:
			next.pressed.emit()
			await get_tree().process_frame
		if index == 9:
			_check(str(screen.get("phase")) == "part_transition",
				"sequential: item 10 NEXT enters the part transition")
			_check(_text_of(screen, "PartTransitionScore") == "Part 1 score: 10 / 10",
				"sequential: transition shows the Part 1 score")
			var to_part2: Button = screen.find_child(
				"ContinuePart2Button", true, false) as Button
			if to_part2 != null:
				to_part2.pressed.emit()
				await get_tree().process_frame
			_check(str(screen.get("phase")) == "part2" and int(screen.get("item_index")) == 10
				and not bool(screen.get("answered")),
				"sequential: CONTINUE TO PART 2 starts item 11")
	_check(bool(screen.get("completed")), "sequential: item 20 NEXT completes the activity")
	_check(_text_of(screen, "CompletionScore") == "Total score: 20 / 20",
		"sequential: completion total is exact")
	_check(_text_of(screen, "WordsMastered") == "Words mastered: we, can, said, and",
		"sequential: only the retried word misses mastery")
	_check(_text_of(screen, "WordsReview") == "Words needing review: help",
		"sequential: review lists only the retried word")
	var canonical: Dictionary = GameState.word_trail_step("road", "step3")
	_check(bool(canonical.get("completed", false)) and int(canonical.get("correct", 0)) == 20
		and int(canonical.get("attempts", 0)) == 1,
		"sequential: canonical step3 recorded exactly once at full score")
	var saved: Dictionary = GameState.word_trail.get(
		"road_activity3_simulate", {}) as Dictionary
	_check(int(saved.get("best_score", 0)) == 20,
		"sequential: additive record preserves best_score")
	var help_stats: Dictionary = (saved.get("word_stats", {}) as Dictionary).get(
		"help", {}) as Dictionary
	_check(int(help_stats.get("first_try_correct", -1)) == 3
		and int(help_stats.get("first_try_total", 0)) == 4,
		"sequential: per-word first-try tracking is saved")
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
	_check(_text_of(screen, "MasteryNote") == MASTERY_NOTE,
		"completion explains first-try mastery vs correct answers")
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
	_check(screen.find_child("IntroPanel", true, false) != null,
		"%s: combined intro laid out" % tag)
	_check(_collect_text(screen).contains("The road is part of our community."),
		"%s: full discussion context preserved at this size" % tag)
	_check(_collect_text(screen).contains(OTHER_TARGETS),
		"%s: other-targets line preserved at this size" % tag)
	if landscape:
		var intro_rail_panel: Control = screen.find_child(
			"IntroPanel", true, false) as Control
		_check(intro_rail_panel != null
			and intro_rail_panel.get_global_rect().position.x >= 0.28 * size.x - 4.0,
			"%s: intro panel sits in the right rail" % tag)
	var intro_pres: Node = screen.find_child("Road3DBackdrop", true, false)
	var intro_learner: Node3D = intro_pres.find_child("LearnerAvatar", true, false) as Node3D \
		if intro_pres != null else null
	_check(intro_learner != null and intro_learner.visible == landscape,
		"%s: learner rig visibility on intro is %s" % [tag, str(landscape)])
	var intro_floor: float = 88.0 if size == Vector2(1280, 720) else 44.0
	for guided_name: String in ["GuidedWord_we", "GuidedWord_can", "GuidedWord_help"]:
		var guided_button: Button = screen.find_child(
			guided_name, true, false) as Button
		_check(guided_button != null
			and guided_button.size.x >= intro_floor
			and guided_button.size.y >= intro_floor,
			"%s: %s is tappable (>=%.0fpx)" % [tag, guided_name, intro_floor])
		if landscape and guided_button != null:
			_check(_inside(guided_button.get_global_rect(), Rect2(Vector2.ZERO, size)),
				"%s: %s is on screen" % [tag, guided_name])
	var start: Button = screen.find_child("StartButton", true, false) as Button
	_check(start != null and start.disabled, "%s: START starts locked" % tag)
	if landscape and start != null:
		var start_fits: bool = _inside(start.get_global_rect(), Rect2(Vector2.ZERO, size))
		if not start_fits:
			var dbg_panel: Control = screen.find_child("IntroPanel", true, false) as Control
			print("INTRODBG %s start=%s panel=%s colmin=%s" % [tag,
				str(start.get_global_rect()),
				str(dbg_panel.get_global_rect()) if dbg_panel != null else "none",
				str((screen.find_child("PageColumn", true, false) as Control).get_combined_minimum_size())])
			var dbg_col: Control = screen.find_child("IntroColumn", true, false) as Control
			if dbg_col != null:
				for dbg_child: Node in dbg_col.get_children():
					if dbg_child is Control:
						print("INTROZONE %s %s min=%s rect=%s" % [tag, dbg_child.name,
							str((dbg_child as Control).get_combined_minimum_size()),
							str((dbg_child as Control).get_global_rect())])
						for dbg_grand: Node in dbg_child.get_children():
							if dbg_grand is Control:
								print("INTROZONE2 %s %s/%s min=%s rect=%s" % [tag, dbg_child.name, dbg_grand.name,
									str((dbg_grand as Control).get_combined_minimum_size()),
									str((dbg_grand as Control).get_global_rect())])
								for dbg_great: Node in dbg_grand.get_children():
									if dbg_great is Control:
										print("INTROZONE3 %s %s/%s/%s min=%s rect=%s" % [tag, dbg_child.name, dbg_grand.name, dbg_great.name,
											str((dbg_great as Control).get_combined_minimum_size()),
											str((dbg_great as Control).get_global_rect())])
		_check(start_fits, "%s: START SIMULATE visible without scrolling" % tag)
	var guided_wrong: Button = screen.find_child(
		"GuidedWord_can", true, false) as Button
	if guided_wrong != null:
		guided_wrong.pressed.emit()
		await get_tree().process_frame
	_check(start != null and start.disabled,
		"%s: guided wrong tap keeps START locked" % tag)
	var guided_right: Button = screen.find_child(
		"GuidedWord_we", true, false) as Button
	if guided_right != null:
		guided_right.pressed.emit()
		await get_tree().process_frame
	_check(start != null and not start.disabled,
		"%s: guided correct tap unlocks START" % tag)
	if landscape:
		var intro_panel_chk: Control = screen.find_child(
			"IntroPanel", true, false) as Control
		_check(intro_panel_chk != null
			and _inside(intro_panel_chk.get_global_rect(), Rect2(Vector2.ZERO, size))
			and start != null
			and _inside(start.get_global_rect(), Rect2(Vector2.ZERO, size)),
			"%s: intro + START still fit after the guided tap" % tag)
	if start != null:
		start.pressed.emit()
		await get_tree().process_frame
	for node_name: String in ["TopRow", "BackButton", "InstructionPanel", "ExploreStage",
			"SignpostRow", "AnswerPanel",
			"ListenButton", "ReplayButton", "FeedbackPanel", "NextButton", "ProgressPanel"]:
		var node: Control = screen.find_child(node_name, true, false) as Control
		_check(node != null, "%s: %s exists" % [tag, node_name])
		if landscape and node != null:
			_check(_inside(node.get_global_rect(), Rect2(Vector2.ZERO, size)),
				"%s: %s fits viewport" % [tag, node_name])
	# Right rail: gameplay panels start at >=28% of width, reserving the left
	# side region for the walking 3D group (landscape only; portrait hides it).
	var backdrop: Control = screen.find_child("Road3DBackdrop", true, false) as Control
	_check(backdrop != null and bool(backdrop.get("_avatars_visible")) == landscape,
		"%s: avatars visible=%s in gameplay" % [tag, str(landscape)])
	var learner: Node3D = screen.find_child("LearnerAvatar", true, false) as Node3D
	_check(learner != null and learner.visible == landscape,
		"%s: learner rig visible=%s in gameplay" % [tag, str(landscape)])
	if landscape:
		for rail_name: String in ["AnswerPanel", "ProgressPanel"]:
			var rail_node: Control = screen.find_child(
				rail_name, true, false) as Control
			_check(rail_node != null
				and rail_node.get_global_rect().position.x >= 0.28 * size.x,
				"%s: %s sits in the right rail (>=28%% width)" % [tag, rail_name])
	# 88x88 floor is specified at the 1280x720 design size (scale 1.0); at
	# smaller test windows UIKit.px() scales logical sizes down, where only
	# the legacy 44px physical floor is meaningful (documented EXPLORE gap).
	var floor_px: float = 88.0 if size == Vector2(1280, 720) else 44.0
	for button: Button in _choices(screen):
		_check(button.size.x >= floor_px and button.size.y >= floor_px,
			"%s: sign '%s' is tappable (>=%.0fpx)" % [tag, button.text, floor_px])
		if landscape:
			_check(_inside(button.get_global_rect(), Rect2(Vector2.ZERO, size)),
				"%s: sign '%s' is on screen" % [tag, button.text])
	if size == Vector2(1280, 720):
		for pill_name: String in ["BackButton", "ListenButton", "ReplayButton", "NextButton"]:
			var pill: Button = screen.find_child(pill_name, true, false) as Button
			_check(pill != null and pill.size.x >= 88.0 and pill.size.y >= 88.0,
				"%s: %s meets the 88px touch floor" % [tag, pill_name])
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

func _voice_stream() -> AudioStream:
	var player: AudioStreamPlayer = AudioManager.get_node_or_null(
		"VoicePlayer") as AudioStreamPlayer
	return player.stream if player != null else null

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
