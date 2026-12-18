extends Node
## Focused regression test for Session 2 - ROAD Activity 2 EXPLORE.
##
## Pins the approved 5 + 5 content, the two-attempt rule, sentence-first audio,
## needs-practice semantics, mastery from unique words, the Part 1 transition,
## the additive save record and the 3D backdrop contract.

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
	"1. Listen. Tap the word you hear.",
	"2. Read a sentence. Listen. Find the word.",
	"3. If you miss, you get one more try.",
	"4. Tap REPLAY to hear it again.",
]
const CHALLENGE: String = "Can you master 4 of 5 words?"
const REMINDER: String = "Listen carefully. You can do it!"
const SUCCESS_FIRST: String = "Great job! You found the word!"
const SUCCESS_SECOND: String = "Good try! You found it on try two!"
const RETRY_PART1: String = "Not quite. Listen again. One more try."
const RETRY_PART2: String = "Not quite. Read it again. One more try."
const NO_VOICE: String = "No voice available - read the words yourself."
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
	SafeRoadExplore.fast_audio = true
	GameState.reset_progress()
	GameState.set_profile("AWD", "boy")
	await get_tree().process_frame

	await _check_route()
	await _check_content()
	await _check_presentation()
	await _check_part1()
	await _check_part2()
	await _check_part_transition()
	await _check_mastery_rules()
	await _check_completion()
	await _check_audio_cancel()
	for size: Vector2 in SIZES:
		await _check_layout(size)

	SafeRoadExplore.suppress_navigation = false
	SafeRoadExplore.fast_audio = false
	if not _save.finish():
		_failures += 1
	if _failures == 0:
		print("RESULT: PASS - Safe Road EXPLORE two-attempt flow verified.")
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


func _settle(frames: int) -> void:
	for frame: int in frames:
		await get_tree().process_frame


# -----------------------------------------------------------------------------
# Routing and content
# -----------------------------------------------------------------------------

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
		_check((row["choices"] as Array).has(str(row["target"])),
			"part 1 item %d target is one of its signs" % (index + 1))
		_check(not row.has("sentence"), "part 1 item %d is listen-only" % (index + 1))
		var part2row: Dictionary = p2[index]
		var expected2: Array = PART2_EXPECTED[index]
		_check(str(part2row["sentence"]) == str(expected2[0])
			and str(part2row["target"]) == str(expected2[1])
			and str(part2row["choices"]) == str(expected2[2]),
			"part 2 item %d is client-exact" % (index + 1))
		_check((part2row["choices"] as Array).has(str(part2row["target"])),
			"part 2 item %d target is one of its signs" % (index + 1))
		_check(_sentence_has_word(str(part2row["sentence"]), str(part2row["target"])),
			"part 2 item %d sentence contains its target" % (index + 1))
	var steps: Array = table.get("INTRO_STEPS", []) as Array
	for index: int in mini(steps.size(), INTRO_STEPS.size()):
		_check(str(steps[index]) == str(INTRO_STEPS[index]),
			"intro instruction %d is exact" % (index + 1))
	_check(steps.size() == 4, "introduction has exactly four steps")
	_check(str(table.get("CHALLENGE", "")) == CHALLENGE, "challenge wording is exact")
	_check(str(table.get("REMINDER", "")) == REMINDER, "reminder wording is exact")
	# The JSON is the data contract; the screen constants must not drift from it.
	var content: WordTrailContent = WordTrailContent.load_content("road")
	_check(content.loaded, "road content file validates")
	var parts: Array = content.step("step2").get("parts", []) as Array
	_check(parts.size() == 2, "step2 declares two parts")
	if parts.size() == 2:
		var data1: Array = (parts[0] as Dictionary).get("items", []) as Array
		var data2: Array = (parts[1] as Dictionary).get("items", []) as Array
		_check(data1.size() == 5 and data2.size() == 5, "JSON step2 is 5 + 5")
		for index: int in mini(data1.size(), p1.size()):
			var json_row: Dictionary = data1[index] as Dictionary
			var screen_row: Dictionary = p1[index] as Dictionary
			_check(str(json_row.get("answer", "")) == str(screen_row["target"])
				and str(json_row.get("choices", [])) == str(screen_row["choices"]),
				"part 1 item %d matches day_2_road.json" % (index + 1))
		for index: int in mini(data2.size(), p2.size()):
			var json_row: Dictionary = data2[index] as Dictionary
			var screen_row: Dictionary = p2[index] as Dictionary
			_check(str(json_row.get("sentence", "")) == str(screen_row["sentence"])
				and str(json_row.get("target", "")) == str(screen_row["target"])
				and str(json_row.get("choices", [])) == str(screen_row["choices"]),
				"part 2 item %d matches day_2_road.json" % (index + 1))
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
	_check(screen.find_child("IntroListenButton", true, false) == null,
		"LISTEN is hidden when no female voice can sound (headless)")
	await _release(viewport)


func _sentence_has_word(sentence: String, word: String) -> bool:
	var needle: String = word.strip_edges().to_lower()
	for raw: String in sentence.split(" "):
		var token: String = raw.strip_edges().to_lower()
		while not token.is_empty() and ".,!?:;\"'".contains(token[0]):
			token = token.substr(1)
		while not token.is_empty() and ".,!?:;\"'".contains(token[token.length() - 1]):
			token = token.substr(0, token.length() - 1)
		if token == needle:
			return true
	return false


# -----------------------------------------------------------------------------
# 3D presentation
# -----------------------------------------------------------------------------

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
	for rebuild: int in 3:
		screen.call("_rebuild")
		await _settle(3)
	_check(screen.find_children("Road3DBackdrop", "", true, false).size() == 1,
		"repeated rebuilds keep exactly one 3D backdrop")
	_check(screen.find_children("VillageWorld", "", true, false).size() == 1,
		"repeated rebuilds never duplicate the village")
	if sub != null:
		_check(sub.render_target_update_mode == SubViewport.UPDATE_ALWAYS,
			"intro keeps the 3D viewport live for the walking group")
		screen.set("phase", "part1")
		screen.call("_rebuild")
		await _settle(20)
		_check(sub.render_target_update_mode != SubViewport.UPDATE_ALWAYS,
			"static gameplay stops redrawing the 3D viewport every frame")
		screen.set("phase", "complete")
		screen.call("_rebuild")
		await _settle(20)
		_check(sub.render_target_update_mode == SubViewport.UPDATE_ALWAYS,
			"completion tableau resumes live 3D frames")
	await _release(viewport)


# -----------------------------------------------------------------------------
# Part 1: two failures, first-try, retry
# -----------------------------------------------------------------------------

func _check_part1() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var start: Button = screen.find_child("StartButton", true, false) as Button
	if start != null:
		start.pressed.emit()
		await _settle(12)
	_check(str(screen.get("phase")) == "part1", "START begins Part 1")
	_check(str(screen.get("last_audio_request")) == "we"
		and bool(screen.get("last_audio_ok")),
		"START speaks the first target word automatically")
	_check(screen.find_child("BackButton", true, false) != null,
		"BACK is present in the gameplay header")
	_check(screen.find_child("HomeButton", true, false) == null,
		"HOME was replaced by the upper-left BACK control")

	# Item 1: two failures.
	_check(_text_of(screen, "AttemptLabel") == "TRY 1 OF 2", "first item starts on try 1")
	var choices: Array[Button] = _choices(screen)
	_check(choices.size() == 3, "part 1 item 1 shows three signs")
	_check(screen.find_child("RequestedWord", true, false) == null,
		"part 1 does not print the spoken target")
	var next_early: Button = screen.find_child("NextButton", true, false) as Button
	_check(next_early != null and next_early.visible and next_early.disabled,
		"NEXT is visible but disabled before answering")
	var replay: Button = screen.find_child("ReplayButton", true, false) as Button
	_check(replay != null and not replay.disabled, "REPLAY is available before answering")
	if replay != null:
		var before: int = (screen.get("audio_log") as Array).size()
		replay.pressed.emit()
		await _settle(12)
		var log_after: Array = screen.get("audio_log") as Array
		_check(log_after.size() == before + 1 and str(log_after[log_after.size() - 1]) == "we",
			"replay repeats only the same word")
		_check(int(screen.get("score")) == 0, "replaying scores nothing")
		_check(_voice_stream() == Session1Audio.simulate_word_stream("we"),
			"replay plays the female Zira recording")
	var wrong: Button = _find_choice(screen, "can")
	if wrong != null:
		wrong.pressed.emit()
		await _settle(12)
		_check(int(screen.get("score")) == 0, "first miss scores nothing")
		_check((screen.get("needs_practice") as Array).is_empty(),
			"first miss is not needs-practice yet")
		_check((screen.get("missed") as Array).size() == 1,
			"first miss is still recorded in the legacy history")
		_check(_text_of(screen, "Feedback") == RETRY_PART1,
			"first miss shows the gentle retry")
		_check(wrong.disabled, "the tried sign is disabled")
		_check(_text_of(screen, "AttemptLabel") == "TRY 2 OF 2",
			"first miss moves to try 2")
		var next_wrong: Button = screen.find_child("NextButton", true, false) as Button
		_check(next_wrong != null and next_wrong.visible and next_wrong.disabled,
			"NEXT stays disabled after one miss")
	var wrong2: Button = _find_choice(screen, "help")
	if wrong2 != null:
		wrong2.pressed.emit()
		await _settle(12)
		_check(bool(screen.get("item_resolved")), "two misses resolve the item")
		_check(int(screen.get("score")) == 0, "two misses score nothing")
		var needs: Array = screen.get("needs_practice") as Array
		_check(needs.size() == 1 and str(needs[0]) == "we",
			"two misses record needs-practice exactly once")
		_check(_text_of(screen, "AttemptLabel") == "ANSWER SHOWN",
			"the attempt line shows the answer state")
		var reveal: String = _text_of(screen, "Feedback")
		_check(reveal.contains("The correct word is WE"), "the reveal names the word")
		var target_button: Button = _find_choice(screen, "we")
		_check(target_button != null and _mark_of(target_button) == "✓",
			"the correct sign is marked after two misses")
		for button: Button in _choices(screen):
			_check(button.disabled, "every sign is locked after two misses")
		var next_after: Button = screen.find_child("NextButton", true, false) as Button
		_check(next_after != null and not next_after.disabled,
			"NEXT unlocks after two misses")
		var attempts_before: int = int((screen.get("attempts_by_item") as Array)[0])
		if target_button != null:
			target_button.pressed.emit()
			await _settle(6)
		_check(int(screen.get("score")) == 0
			and int((screen.get("attempts_by_item") as Array)[0]) == attempts_before,
			"a third tap cannot score or add attempts")
		if next_after != null:
			next_after.pressed.emit()
			await _settle(12)

	# Item 2: first-try correct.
	var right_can: Button = _find_choice(screen, "can")
	if right_can != null:
		right_can.pressed.emit()
		await _settle(12)
	_check(int(screen.get("score")) == 1, "first-try correct scores once")
	_check(int(screen.get("first_attempt_correct")) == 1,
		"first-try correct counts as first-attempt mastery")
	_check(_text_of(screen, "Feedback") == SUCCESS_FIRST,
		"first-try success has its own message")
	_check(screen.find_child("FeedbackStar", true, false) != null,
		"first-try success shows the star reward")
	var next_right: Button = screen.find_child("NextButton", true, false) as Button
	_check(next_right != null and not next_right.disabled, "NEXT unlocks after success")
	if next_right != null:
		next_right.pressed.emit()
		await _settle(12)

	# Item 3: wrong then correct.
	var wrong_help: Button = _find_choice(screen, "we")
	if wrong_help != null:
		wrong_help.pressed.emit()
		await _settle(12)
	var right_help: Button = _find_choice(screen, "help")
	if right_help != null:
		right_help.pressed.emit()
		await _settle(12)
	_check(int(screen.get("score")) == 2, "second-attempt correct still scores one")
	_check(int(screen.get("second_attempt_correct")) == 1,
		"second-attempt correct is tracked separately")
	_check(int(screen.get("first_attempt_correct")) == 1,
		"second-attempt correct never claims first-attempt mastery")
	_check(_text_of(screen, "Feedback") == SUCCESS_SECOND,
		"second-attempt success has its own message")
	var next_retry: Button = screen.find_child("NextButton", true, false) as Button
	_check(next_retry != null and not next_retry.disabled,
		"NEXT unlocks after second-attempt success")
	if next_retry != null:
		next_retry.pressed.emit()
		await _settle(12)

	# Items 4-5: first-try correct, then the real boundary into the transition.
	for expected_word: String in ["said", "and"]:
		var button: Button = _find_choice(screen, expected_word)
		if button != null:
			button.pressed.emit()
			await _settle(12)
		var next: Button = screen.find_child("NextButton", true, false) as Button
		if next != null:
			next.pressed.emit()
			await _settle(12)
	_check(str(screen.get("phase")) == "part_transition",
		"the fifth Part 1 NEXT enters the Part 1 transition")
	_check(int(screen.get("part1_score")) == 4, "Part 1 score counts every correct item")
	_check(int(screen.get("score")) == 4, "total score matches Part 1")
	_check(int(screen.get("incorrect_after_two")) == 1,
		"one item ended after two failures")
	await _release(viewport)


# -----------------------------------------------------------------------------
# Part 2: sentence first, instruction second
# -----------------------------------------------------------------------------

func _check_part2() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	screen.set("phase", "part2")
	screen.set("item_index", 0)
	screen.call("_rebuild")
	screen.call("_play_current")
	await _settle(12)
	_check(_text_of(screen, "SentenceText") == "We can help.",
		"Part 2 shows the sentence")
	_check(_text_of(screen, "RequestedWord") == "Find the word we.",
		"Part 2 shows the requested word")
	var log: Array = screen.get("audio_log") as Array
	_check(log.size() >= 2 and str(log[log.size() - 2]) == "We can help."
		and str(log[log.size() - 1]) == "Find the word we.",
		"Part 2 speaks the sentence BEFORE the target instruction")
	_check(bool(screen.get("voice_unavailable")),
		"Part 2 reports the missing voice instead of pretending")
	_check(_text_of(screen, "AudioStatus") == NO_VOICE,
		"Part 2 shows the voice-unavailable notice")
	_check(_text_of(screen, "SentenceText") == "We can help."
		and _text_of(screen, "RequestedWord") == "Find the word we.",
		"the written sentence and instruction stay visible without a voice")
	var replay: Button = screen.find_child("ReplayButton", true, false) as Button
	if replay != null:
		var before: int = (screen.get("audio_log") as Array).size()
		replay.pressed.emit()
		await _settle(12)
		var after: Array = screen.get("audio_log") as Array
		_check(after.size() == before + 2
			and str(after[after.size() - 2]) == "We can help."
			and str(after[after.size() - 1]) == "Find the word we.",
			"Part 2 replay repeats the same sentence then instruction pair")
		_check(int(screen.get("score")) == 0, "Part 2 replay scores nothing")
	# Two failures on the shared sentence.
	var wrong: Button = _find_choice(screen, "can")
	if wrong != null:
		wrong.pressed.emit()
		await _settle(12)
	_check(_text_of(screen, "Feedback") == RETRY_PART2,
		"Part 2 first miss shows the reading retry")
	var wrong2: Button = _find_choice(screen, "help")
	if wrong2 != null:
		wrong2.pressed.emit()
		await _settle(12)
	_check(bool(screen.get("item_resolved")), "Part 2 two misses resolve the item")
	var needs: Array = screen.get("needs_practice") as Array
	_check(needs.size() == 1 and str(needs[0]) == "we",
		"Part 2 two misses record needs-practice once")
	var target_button: Button = _find_choice(screen, "we")
	_check(target_button != null and _mark_of(target_button) == "✓",
		"Part 2 reveal marks the correct sign")
	var next: Button = screen.find_child("NextButton", true, false) as Button
	_check(next != null and not next.disabled, "Part 2 NEXT unlocks after two misses")
	# Second item: wrong then correct.
	if next != null:
		next.pressed.emit()
		await _settle(12)
	var wrong_item2: Button = _find_choice(screen, "help")
	if wrong_item2 != null:
		wrong_item2.pressed.emit()
		await _settle(12)
	var right_item2: Button = _find_choice(screen, "can")
	if right_item2 != null:
		right_item2.pressed.emit()
		await _settle(12)
	_check(int(screen.get("part2_score")) == 1, "Part 2 second-try success scores one")
	_check(int(screen.get("second_attempt_correct")) == 1,
		"Part 2 retry is tracked as a second attempt")
	_check(int(screen.get("first_attempt_correct")) == 0,
		"Part 2 retry is not first-attempt mastery")
	await _release(viewport)


# -----------------------------------------------------------------------------
# Part 1 transition
# -----------------------------------------------------------------------------

func _check_part_transition() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	screen.set("phase", "part1")
	screen.set("item_index", 4)
	screen.set("part1_score", 4)
	screen.set("score", 4)
	screen.call("_reset_item_state")
	screen.call("_rebuild")
	await _settle(3)
	var right: Button = _find_choice(screen, "and")
	if right != null:
		right.pressed.emit()
		await _settle(12)
	var next: Button = screen.find_child("NextButton", true, false) as Button
	if next != null:
		next.pressed.emit()
		await _settle(6)
	_check(str(screen.get("phase")) == "part_transition",
		"fifth Part 1 NEXT opens the transition, not Part 2")
	_check(not bool(screen.get("completed")), "the transition does not complete the activity")
	var panel: Control = screen.find_child("PartTransitionPanel", true, false) as Control
	_check(panel != null, "the transition panel exists")
	_check(_text_of(screen, "PartTransitionScore") == "Part 1 score: 5 / 5",
		"the transition shows the Part 1 score")
	var log_before: int = (screen.get("audio_log") as Array).size()
	var continue_button: Button = screen.find_child(
		"ContinuePart2Button", true, false) as Button
	_check(continue_button != null, "the transition offers CONTINUE")
	if continue_button != null:
		continue_button.pressed.emit()
		await _settle(12)
	_check(str(screen.get("phase")) == "part2" and int(screen.get("item_index")) == 0,
		"CONTINUE opens Part 2 item 1")
	var log_after: Array = screen.get("audio_log") as Array
	_check(log_after.size() >= log_before + 2
		and str(log_after[log_after.size() - 2]) == "We can help."
		and str(log_after[log_after.size() - 1]) == "Find the word we.",
		"Part 2 audio starts only after CONTINUE, sentence first")
	await _release(viewport)


# -----------------------------------------------------------------------------
# Mastery rules
# -----------------------------------------------------------------------------

func _check_mastery_rules() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	screen.set("recognized_words", _strings(["we", "can", "help", "said", "and"]))
	screen.set("needs_practice", _strings(["said"]))
	_check(int(screen.call("_known_word_count")) == 4, "known words exclude needs-practice")
	_check(bool(screen.call("_mastery_goal_met")), "4 of 5 meets the mastery goal")
	screen.set("needs_practice", _strings(["said", "and"]))
	_check(int(screen.call("_known_word_count")) == 3, "two missed words leave three known")
	_check(not bool(screen.call("_mastery_goal_met")), "3 of 5 does not meet the goal")
	screen.set("needs_practice", _strings([]))
	screen.set("recognized_words", _strings(["we", "we", "can"]))
	_check(int(screen.call("_known_word_count")) == 2, "duplicate records count once")
	var records: Array[Dictionary] = []
	records.resize(10)
	for index: int in 10:
		records[index] = {}
	records[0] = {"word": "we", "attempts": 1, "correct": true, "first_try": true}
	records[5] = {"word": "we", "attempts": 1, "correct": true, "first_try": true}
	records[1] = {"word": "can", "attempts": 2, "correct": true, "first_try": false}
	screen.set("item_records", records)
	var first_try: Array = screen.call("_first_try_words") as Array
	_check(first_try.has("we"), "a word correct on every first attempt is first-try mastered")
	_check(not first_try.has("can"), "a second-attempt word is not first-try mastered")
	await _release(viewport)


# -----------------------------------------------------------------------------
# Completion and save
# -----------------------------------------------------------------------------

func _check_completion() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	# Real presses for the last item; the nine earlier items are seeded exactly
	# as a finished run would have them.
	var attempts: Array[int] = []
	attempts.resize(10)
	attempts.fill(1)
	attempts[9] = 0
	var records: Array[Dictionary] = []
	records.resize(10)
	for index: int in 10:
		var part: int = 1 if index < 5 else 2
		var local: int = index if part == 1 else index - 5
		var target: String = str((PART1_EXPECTED[local] as Array)[0]) if part == 1 \
			else str((PART2_EXPECTED[local] as Array)[1])
		records[index] = {"part": part, "index": local,
			"word": target, "attempts": 1, "correct": true,
			"first_try": true, "outcome": "first_try"}
	screen.set("phase", "part2")
	screen.set("item_index", 4)
	screen.set("score", 9)
	screen.set("part1_score", 5)
	screen.set("part2_score", 4)
	screen.set("first_attempt_correct", 9)
	screen.set("attempts_by_item", attempts)
	screen.set("item_records", records)
	screen.set("recognized_words", _strings(["we", "can", "help", "said", "and"]))
	screen.set("practiced_words", _strings(["we", "can", "help", "said", "and"]))
	screen.set("missed", _strings(["said"]))
	screen.set("needs_practice", _strings(["said"]))
	screen.call("_reset_item_state")
	screen.call("_rebuild")
	await _settle(3)
	var wrong_a: Button = _find_choice(screen, "help")
	if wrong_a != null:
		wrong_a.pressed.emit()
		await _settle(12)
	var wrong_b: Button = _find_choice(screen, "and")
	if wrong_b != null:
		wrong_b.pressed.emit()
		await _settle(12)
	var next: Button = screen.find_child("NextButton", true, false) as Button
	if next != null:
		next.pressed.emit()
		await _settle(12)
	_check(bool(screen.get("completed")), "completion is reached")
	_check(_text_of(screen, "CompletionScore") == "Total score: 9 / 10",
		"completion shows total score")
	_check(_text_of(screen, "CompletionScorePart1") == "Part 1 Score: 5 / 5",
		"completion shows Part 1 score")
	_check(_text_of(screen, "CompletionScorePart2") == "Part 2 Score: 4 / 5",
		"completion shows Part 2 score")
	_check(_text_of(screen, "CompletionMastery") == "Words you know: 4 / 5",
		"completion shows unique known words")
	_check(_text_of(screen, "CompletionGoal").begins_with("GOAL MET!"),
		"completion states the goal from real results")
	_check(_text_of(screen, "MissedReview") == "Words to practice: said",
		"completion shows deduplicated needs-practice words")
	var saved: Dictionary = GameState.word_trail.get("road_activity2_explore", {}) as Dictionary
	_check(bool(saved.get("completed", false)) and int(saved.get("score", 0)) == 9
		and int(saved.get("part1_score", 0)) == 5 and int(saved.get("part2_score", 0)) == 4,
		"Activity 2 saves its own additive record")
	for key: String in ["best_score", "first_attempt_score", "second_attempt_correct",
			"incorrect_after_two", "attempts_by_item", "item_results", "recognized",
			"needs_practice", "mastered_first_try", "mastery_goal_met", "missed"]:
		_check(saved.has(key), "additive save record keeps '%s'" % key)
	_check(int(saved.get("best_score", 0)) == 9, "best score is recorded")
	_check((saved.get("attempts_by_item", []) as Array).size() == 10,
		"per-item attempts are stored")
	_check((saved.get("item_results", []) as Array).size() == 10,
		"per-item results are stored")
	_check(GameState.word_trail_step_completed("road", "step2"),
		"Activity 2 also writes the canonical record the Road hub reads")
	var canonical: Dictionary = GameState.word_trail_step("road", "step2")
	_check(int(canonical.get("correct", 0)) == 9 and int(canonical.get("total", 0)) == 10,
		"canonical step keeps score and total")
	var attempts_before: int = int(canonical.get("attempts", 0))
	screen.call("_finish")
	await _settle(3)
	var canonical_after: Dictionary = GameState.word_trail_step("road", "step2")
	_check(int(canonical_after.get("attempts", 0)) == attempts_before,
		"repeated completion stays idempotent")
	_check(int(screen.get("next_press_count")) == 1, "NEXT was pressed exactly once")
	# A worse replay may lower the run score but never the stored best.
	screen.set("completion_recorded", false)
	screen.set("score", 2)
	screen.call("_finish")
	await _settle(3)
	var replayed: Dictionary = GameState.word_trail.get("road_activity2_explore", {}) as Dictionary
	_check(int(replayed.get("best_score", 0)) == 9,
		"a worse replay never lowers the additive best score")
	_check(int(GameState.word_trail_step("road", "step2").get("correct", 0)) == 9,
		"a worse replay never lowers the canonical score")
	var back: Button = screen.find_child("BackToRoad", true, false) as Button
	if back != null:
		back.pressed.emit()
		await _settle(3)
	_check(int(screen.get("home_press_count")) >= 1, "BACK TO ROAD is wired")
	await _release(viewport)


# -----------------------------------------------------------------------------
# Audio cancellation
# -----------------------------------------------------------------------------

func _check_audio_cancel() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var start: Button = screen.find_child("StartButton", true, false) as Button
	if start != null:
		start.pressed.emit()
		await get_tree().process_frame
	_check(AudioManager.is_voice_playing(), "the target word is playing on START")
	screen.queue_free()
	await _settle(2)
	_check(not AudioManager.is_voice_playing(), "leaving the screen stops narration")
	await _release(viewport)


# -----------------------------------------------------------------------------
# Layout at every supported size
# -----------------------------------------------------------------------------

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
	_check(_min_font_size(screen) >= 20, "%s: every visible text is at least 20 px" % tag)
	var start: Button = screen.find_child("StartButton", true, false) as Button
	if start != null:
		start.pressed.emit()
		await _settle(12)
	for node_name: String in ["TopRow", "ExploreStage", "SignpostRow", "AnswerPanel",
			"ReplayButton", "FeedbackPanel", "ProgressStrip", "PracticedCount",
			"BackButton", "AttemptLabel"]:
		var node: Control = screen.find_child(node_name, true, false) as Control
		_check(node != null, "%s: %s exists" % [tag, node_name])
		if landscape and node != null:
			_check(_inside(node.get_global_rect(), Rect2(Vector2.ZERO, size)),
				"%s: %s fits viewport (rect %s)" % [tag, node_name, node.get_global_rect()])
	var choices: Array[Button] = _choices(screen)
	for button: Button in choices:
		_check(button.size.x >= UIKit.px(88.0) - 1.0 and button.size.y >= UIKit.px(88.0) - 1.0,
			"%s: sign '%s' meets the scaled 88 px touch floor" % [tag, button.text])
		if landscape:
			_check(_inside(button.get_global_rect(), Rect2(Vector2.ZERO, size)),
				"%s: sign '%s' is on screen" % [tag, button.text])
	for index: int in maxi(choices.size() - 1, 0):
		var gap: float = choices[index + 1].position.x - choices[index].position.x \
			- choices[index].size.x
		_check(gap >= UIKit.px(16.0) - 1.0, "%s: sign clearance is at least 16 px" % tag)
	var stage_rect: Rect2 = _rect_of(screen, "ExploreStage")
	var wrong: Button = null
	for button: Button in choices:
		if not _same(button.text, "we"):
			wrong = button
			break
	if wrong != null:
		wrong.pressed.emit()
		await _settle(12)
		var stage_after_wrong: Rect2 = _rect_of(screen, "ExploreStage")
		_check(stage_after_wrong == stage_rect,
			"%s: feedback does not move the stage (%s -> %s)" % [tag, stage_rect, stage_after_wrong])
	var right: Button = _find_choice(screen, "we", wrong)
	if right != null:
		right.pressed.emit()
		await _settle(12)
		if landscape:
			var stage_after_right: Rect2 = _rect_of(screen, "ExploreStage")
			_check(stage_after_right == stage_rect,
				"%s: correct feedback does not move the stage (%s -> %s)" % [
					tag, stage_rect, stage_after_right])
		var next: Button = screen.find_child("NextButton", true, false) as Button
		_check(next != null and next.visible and not next.disabled and
			(not landscape or _inside(next.get_global_rect(), Rect2(Vector2.ZERO, size))),
			"%s: NEXT visible and enabled on screen" % tag)
	var row_rect: Rect2 = _rect_of(screen, "SignpostRow")
	var board_rect: Rect2 = _rect_of(screen, "PartBoard")
	_check(not row_rect.intersects(board_rect), "%s: instructions never overlap choices" % tag)
	_check(not row_rect.intersects(_rect_of(screen, "AnswerPanel")),
		"%s: answer controls never overlap choices" % tag)
	screen.set("phase", "part2")
	screen.set("item_index", 0)
	screen.call("_reset_item_state")
	screen.call("_rebuild")
	await _settle(12)
	_check(_text_of(screen, "SentenceText") == "We can help.",
		"%s: Part 2 sentence visible" % tag)
	_check(_choices(screen).size() == 3, "%s: Part 2 has three signs" % tag)
	await _release(viewport)


func _min_font_size(node: Node) -> int:
	var smallest: int = 999
	if node is Label and (node as Label).is_visible_in_tree():
		smallest = mini(smallest, (node as Label).get_theme_font_size("font_size"))
	elif node is Button and (node as Button).is_visible_in_tree():
		smallest = mini(smallest, (node as Button).get_theme_font_size("font_size"))
	for child: Node in node.get_children():
		smallest = mini(smallest, _min_font_size(child))
	return smallest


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


func _mark_of(button: Button) -> String:
	var label: Label = button.get_node_or_null("AttemptMark") as Label
	return label.text if label != null else ""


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


func _strings(values: Array) -> Array[String]:
	var out: Array[String] = []
	for value: Variant in values:
		out.append(str(value))
	return out


func _voice_stream() -> AudioStream:
	var player: AudioStreamPlayer = AudioManager.get_node_or_null("VoicePlayer") as AudioStreamPlayer
	return player.stream if player != null else null


func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ok   %s" % message)
		return
	_failures += 1
	print("   FAIL %s" % message)
