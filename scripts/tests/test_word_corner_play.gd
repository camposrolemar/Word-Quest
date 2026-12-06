extends Node
## Focused regression test for Session 1 HOME / Activity 4: PLAY.

const SCREEN: String = "res://scenes/ui/WordCornerPlay.tscn"
const HUB_SCREEN: String = "res://scenes/ui/HomeWordCorner.tscn"
const TARGETS: Array = ["the", "a", "to", "is", "it"]
const SENTENCE: String = "It is a bag."
const PART1_EXPECTED: Array = [
	["the", ["the", "a"]], ["a", ["to", "a"]], ["to", ["to", "it"]],
	["is", ["the", "is"]], ["it", ["it", "a"]], ["the", ["to", "the"]],
	["is", ["is", "it"]], ["a", ["a", "the"]], ["it", ["to", "it"]],
	["to", ["to", "is"]],
]
const PART2_EXPECTED: Array = [
	["it", true], ["is", true], ["a", true], ["the", false], ["to", false],
	["it", true], ["a", true], ["is", true], ["the", false], ["to", false],
]
const INTRO_STEPS: Array = [
	"1. Look at the word cards and listen carefully to the audio.",
	"2. Tap the correct word from the two choices shown on the screen.",
	"3. Find all five target words: the, a, to, is, and it.",
	"4. Next, find the target words in the sentence \"It is a bag.\"",
	"5. Use the picture hints and listen again if you need help.",
	"6. Complete the activity to record your score and review the words you missed.",
]
const CHALLENGE: String = (
	"Can you find all five words correctly? Keep practicing and do your best!")
const PART2_INSTRUCTION: String = (
	"Look at the sentence and tap the requested word. "
	+ "If the word is not in the sentence, find it on the separate word cards.")
const ABSENT_DIRECTION: String = (
	"This word is not in the sentence. Tap it on the word cards below.")
const PICTURE_KEYS: Dictionary = {
	"the": "bag_here", "to": "child_room",
	"a": "bag", "is": "bag", "it": "bag",
}
const SIZES: Array = [
	Vector2(1280, 720), Vector2(1024, 600), Vector2(960, 540),
	Vector2(854, 480), Vector2(800, 450), Vector2(800, 600), Vector2(600, 800),
]

var _failures: int = 0
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("test_word_corner_play")
	get_tree().current_scene = null
	WordCornerPlay.suppress_navigation = true
	GameState.reset_progress()
	GameState.set_profile("AWD", "boy")
	await get_tree().process_frame

	await _check_route()
	await _check_content()
	await _check_part1()
	await _check_part2()
	await _check_completion()
	for size: Vector2 in SIZES:
		await _check_layout(size)

	WordCornerPlay.suppress_navigation = false
	if not _save.finish():
		_failures += 1
	if _failures == 0:
		print("RESULT: PASS - PLAY teaches both 10-item parts with scoring and review.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d PLAY error(s)." % _failures)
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


func _start(screen: Control) -> void:
	var start: Button = screen.find_child("StartButton", true, false) as Button
	if start != null:
		start.pressed.emit()
		await get_tree().process_frame


func _check_route() -> void:
	var hub: Control = (load(HUB_SCREEN) as PackedScene).instantiate() as Control
	add_child(hub)
	await get_tree().process_frame
	var card: Control = hub.find_child("Card_step4", true, false) as Control
	_check(card != null, "hub has a fourth activity card")
	if card != null:
		var wired: bool = false
		var shows_play: bool = false
		for label: Label in _labels(card):
			if label.text == "PLAY":
				shows_play = true
		_check(shows_play, "fourth card shows the PLAY action")
		for child: Node in card.get_children():
			if child is Button:
				for connection: Dictionary in (child as Button).pressed.get_connections():
					var callback: Callable = connection.get("callable", Callable()) as Callable
					if callback.is_valid() and callback.get_method() == "_open_word_corner_play":
						wired = true
		_check(wired, "fourth card opens the standalone PLAY activity")
	var screen_path: String = str(hub.get_script().get_script_constant_map().get("PLAY_SCENE", ""))
	_check(ResourceLoader.exists(screen_path), "PLAY destination scene exists")
	var overlay: Script = load("res://scripts/gameplay/activity_overlay.gd") as Script
	for key: String in ["HOSTED_SCREENS", "SELF_NAVIGATING_SCREENS"]:
		var listed: Array = overlay.get_script_constant_map().get(key, []) as Array
		_check(listed.has(screen_path), "PLAY is registered in %s" % key)
	hub.queue_free()
	await get_tree().process_frame


func _check_content() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var table: Dictionary = screen.get_script().get_script_constant_map()
	var targets: Array = table.get("TARGETS", []) as Array
	_check(str(targets) == str(TARGETS), "the five target words are exact and ordered")
	_check(str(table.get("SENTENCE", "")) == SENTENCE, "the sentence is exactly 'It is a bag.'")
	var part1: Array = table.get("PART1", []) as Array
	var part2: Array = table.get("PART2", []) as Array
	_check(part1.size() == 10 and part2.size() == 10, "two parts of ten items exist")
	for index: int in mini(part1.size(), 10):
		var row: Dictionary = part1[index]
		var expected: Array = PART1_EXPECTED[index]
		_check(str(row["target"]) == str(expected[0])
			and str(row["choices"]) == str(expected[1]),
			"part 1 item %d has the exact target and choice order" % (index + 1))
	for index: int in mini(part2.size(), 10):
		var row: Dictionary = part2[index]
		var expected: Array = PART2_EXPECTED[index]
		_check(str(row["target"]) == str(expected[0])
			and bool(row["in_sentence"]) == bool(expected[1]),
			"part 2 item %d has the exact target and location" % (index + 1))
	var steps: Array = table.get("INTRO_STEPS", []) as Array
	_check(steps.size() == INTRO_STEPS.size(), "six introduction steps exist")
	for index: int in mini(steps.size(), INTRO_STEPS.size()):
		_check(str(steps[index]) == str(INTRO_STEPS[index]),
			"introduction step %d matches the client wording" % (index + 1))
	_check(str(table.get("CHALLENGE", "")) == CHALLENGE, "the challenge line is exact")
	_check(str(table.get("PART2_INSTRUCTION", "")) == PART2_INSTRUCTION,
		"the part 2 instruction is exact")

	var intro: Control = screen.find_child("IntroPanel", true, false) as Control
	_check(intro != null and intro.visible, "the introduction is shown first")
	var seen: String = _collect_text(screen)
	for step: String in INTRO_STEPS:
		_check(seen.contains(step), "introduction shows: %s" % step)
	_check(seen.contains(CHALLENGE), "introduction shows the challenge")
	_check(screen.find_child("StartButton", true, false) != null,
		"START PLAY is visible on the introduction")
	_check(screen.find_child("ChoiceRow", true, false) == null,
		"no answer is revealed on the introduction")
	_check(screen.find_child("NextButton", true, false) == null,
		"NEXT is hidden on the introduction")
	_check(screen.find_child("PlayIdentity", true, false) != null,
		"PLAY identity is visible")
	await _release(viewport)


func _check_part1() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	await _start(screen)
	_check(_score_text(screen) == "Score: 0 / 20", "initial score is zero")
	for index: int in 10:
		screen.set("item_index", index)
		screen.set("score", 0)
		screen.set("answered", false)
		screen.set("tried", false)
		screen.set("hint_shown", false)
		screen.call("_rebuild")
		await get_tree().process_frame
		var expected: Array = PART1_EXPECTED[index]
		var request: Label = screen.find_child("RequestedWord", true, false) as Label
		_check(request != null and request.text == "Find the word: %s" % str(expected[0])
			and str(screen.call("_expected_answer")) == str(expected[0]),
			"item %d heading is 'Find the word: %s' in lowercase" % [index + 1, str(expected[0])])
		var choices: Array[Button] = _choices(screen)
		_check(choices.size() == 2, "item %d shows exactly two choices" % (index + 1))
		if choices.size() == 2:
			_check(choices[0].text == str((expected[1] as Array)[0])
				and choices[1].text == str((expected[1] as Array)[1]),
				"item %d keeps the supplied choice order" % (index + 1))
		var clue: TextureRect = screen.find_child("PictureClue", true, false) as TextureRect
		var picture_key: String = str(PICTURE_KEYS.get(str(expected[0]), "bag"))
		_check(clue != null and clue.get_meta("picture_key", "") == picture_key,
			"item %d picture hint supports '%s' (%s)" % [index + 1, str(expected[0]), picture_key])
		_check(_score_text(screen) == "Score: 0 / 20",
			"item %d starts with a zero counter" % (index + 1))
		var listen: Button = screen.find_child("ListenButton", true, false) as Button
		var hint: Button = screen.find_child("HintButton", true, false) as Button
		_check(listen != null and hint != null, "item %d shows LISTEN and HINT" % (index + 1))
		if hint != null:
			hint.pressed.emit()
			await get_tree().process_frame
			var hint_panel: Control = screen.find_child("HintPanel", true, false) as Control
			var hint_text: Label = screen.find_child("HintText", true, false) as Label
			_check(hint_panel != null and hint_panel.visible and hint_text != null,
				"item %d HINT shows guidance" % (index + 1))
			_check(hint_text == null or not hint_text.text.contains(
				str(expected[0]).to_upper()), "item %d HINT does not name the answer" % (index + 1))
			_check(int(screen.get("score")) == 0
				and not (screen.find_child("NextButton", true, false) as Button).visible,
				"item %d HINT neither selects nor reveals" % (index + 1))
			hint.pressed.emit()
			await get_tree().process_frame
		if listen != null:
			listen.pressed.emit()
			await get_tree().process_frame
			_check(str(screen.get("last_listen_request")) == str(expected[0]),
				"item %d LISTEN plays the requested word" % (index + 1))
			_check(bool(screen.get("last_listen_ok")) ==
				Session1Audio.has_word(str(expected[0])),
				"item %d reports word audio honestly" % (index + 1))
			_check(int(screen.get("score")) == 0,
				"item %d replay never changes the score" % (index + 1))
			Session1Audio.stop_voice()
			screen.call("_process", 0.0)
			_check(_text_of(screen, "AudioStatus") == "",
				"item %d clears the listening status when audio stops" % (index + 1))
		var wrong: Button = null
		for button: Button in choices:
			if not _same(button.text, str(expected[0])):
				wrong = button
				break
		_check(wrong != null, "item %d has a wrong choice" % (index + 1))
		if wrong != null:
			wrong.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("score")) == 0, "item %d wrong choice scores nothing" % (index + 1))
			var feedback: Label = screen.find_child("Feedback", true, false) as Label
			_check(feedback != null and feedback.text == "Try again! Listen carefully.",
				"item %d shows the retry message" % (index + 1))
			var wrong_style: StyleBoxFlat = wrong.get_theme_stylebox("normal") as StyleBoxFlat
			_check(wrong_style != null and wrong_style.bg_color.r > 0.9
				and wrong_style.bg_color.g < 0.9,
				"item %d marks only the wrong choice pink" % (index + 1))
			_check(not (screen.find_child("NextButton", true, false) as Button).visible,
				"item %d does not show NEXT after a wrong choice" % (index + 1))
		var right: Button = _find_choice(screen, str(expected[0]), wrong)
		_check(right != null, "item %d has the correct choice visible" % (index + 1))
		if right != null:
			right.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("score")) == 1, "item %d correct choice scores once" % (index + 1))
			_check(_score_text(screen) == "Score: 1 / 20",
				"item %d visible score updates immediately" % (index + 1))
			var success: Label = screen.find_child("Feedback", true, false) as Label
			_check(success != null and success.text == "Great job! Correct answer!",
				"item %d shows the success message" % (index + 1))
			var right_style: StyleBoxFlat = right.get_theme_stylebox("normal") as StyleBoxFlat
			_check(right_style != null and right_style.bg_color.g > 0.9
				and right_style.bg_color.r < 0.9,
				"item %d marks the correct choice green" % (index + 1))
			_check((screen.find_child("NextButton", true, false) as Button).visible,
				"item %d shows NEXT after the correct choice" % (index + 1))
			right.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("score")) == 1, "item %d duplicate tap scores once" % (index + 1))
			if listen != null:
				listen.pressed.emit()
				await get_tree().process_frame
				_check(int(screen.get("score")) == 1,
					"item %d replay after answering scores once" % (index + 1))
	var missed: Array = screen.get("missed") as Array
	_check(missed.size() == TARGETS.size(), "part 1 records the five distinct missed words once each")
	for word: String in TARGETS:
		var count: int = 0
		for entry: Variant in missed:
			if _same(str(entry), word):
				count += 1
		_check(count == 1, "part 1 records '%s' exactly once" % word)
	await _release(viewport)


func _check_part2() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	await _start(screen)
	for index: int in 10:
		screen.set("item_index", 10 + index)
		screen.set("score", index)
		screen.set("answered", false)
		screen.set("tried", false)
		(screen.get("missed") as Array).clear()
		screen.call("_rebuild")
		await get_tree().process_frame
		var expected: Array = PART2_EXPECTED[index]
		var request: Label = screen.find_child("RequestedWord", true, false) as Label
		_check(request != null and request.text == "Find the word: %s" % str(expected[0])
			and str(screen.call("_expected_answer")) == str(expected[0]),
			"part 2 item %d heading is 'Find the word: %s' in lowercase" % [
				index + 1, str(expected[0])])
		_check(str(screen.call("_expected_answer")) == str(expected[0]),
			"part 2 item %d answer is the requested target" % (index + 1))
		var clue: TextureRect = screen.find_child("PictureClue", true, false) as TextureRect
		_check(clue != null and clue.get_meta("picture_key", "") == "bag",
			"part 2 item %d keeps the fixed-sentence bag picture" % (index + 1))
		var listen: Button = screen.find_child("ListenButton", true, false) as Button
		if listen != null:
			listen.pressed.emit()
			await get_tree().process_frame
			_check(str(screen.get("last_listen_request")) == SENTENCE,
				"part 2 item %d plays the fixed sentence audio" % (index + 1))
			_check(bool(screen.get("last_listen_ok")) == Session1Audio.has_sentence(SENTENCE),
				"part 2 item %d reports sentence audio honestly" % (index + 1))
			Session1Audio.stop_voice()
			screen.call("_process", 0.0)
			_check(_text_of(screen, "AudioStatus") == "",
				"part 2 item %d clears the listening status when audio stops" % (index + 1))
		var in_sentence: bool = bool(expected[1])
		var sentence_row: Control = screen.find_child("SentenceWordRow", true, false) as Control
		var sentence_text: Label = screen.find_child("SentenceText", true, false) as Label
		var plain_sentence_ok: bool = (sentence_text != null and sentence_text.text == SENTENCE)
		if in_sentence:
			_check(sentence_row != null and _choices(screen).size() >= 4,
				"part 2 item %d offers the sentence words" % (index + 1))
			_check(screen.find_child("AbsentDirection", true, false) == null,
				"part 2 item %d keeps the word inside the sentence" % (index + 1))
		else:
			_check(plain_sentence_ok, "part 2 item %d keeps the exact sentence text" % (index + 1))
			var direction: Label = screen.find_child("AbsentDirection", true, false) as Label
			_check(direction != null and direction.text == ABSENT_DIRECTION,
				"part 2 item %d directs the learner to the word cards" % (index + 1))
			_check(screen.find_child("WordCardRow", true, false) != null,
				"part 2 item %d shows the separate word cards" % (index + 1))
			_check(_choices(screen).size() == TARGETS.size(),
				"part 2 item %d offers all five target cards" % (index + 1))
		# The sentence must never be silently rewritten to contain 'the' or 'to'.
		_check(not _collect_text(screen).contains("The bag is here."),
			"part 2 item %d never changes the supplied sentence" % (index + 1))
		var wrong: Button = null
		for button: Button in _choices(screen):
			if not _same(button.text, str(expected[0])):
				wrong = button
				break
		if wrong != null:
			wrong.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("score")) == index,
				"part 2 item %d wrong choice scores nothing" % (index + 1))
			var missed: Array = screen.get("missed") as Array
			_check(missed.size() == 1 and _same(str(missed[0]), str(expected[0])),
				"part 2 item %d records the missed target once" % (index + 1))
		var right: Button = _find_choice(screen, str(expected[0]), wrong)
		_check(right != null, "part 2 item %d exposes the correct location" % (index + 1))
		if right != null:
			right.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("score")) == index + 1,
				"part 2 item %d correct location scores once" % (index + 1))
			_check(_score_text(screen) == "Score: %d / 20" % (index + 1),
				"part 2 item %d visible score updates" % (index + 1))
			_check((screen.find_child("NextButton", true, false) as Button).visible,
				"part 2 item %d offers NEXT after success" % (index + 1))
			if listen != null:
				listen.pressed.emit()
				await get_tree().process_frame
				_check(int(screen.get("score")) == index + 1,
					"part 2 item %d replay after answering scores once" % (index + 1))
	await _release(viewport)


func _check_completion() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	await _start(screen)
	screen.set("item_index", 19)
	screen.set("score", 19)
	(screen.get("missed") as Array).clear()
	(screen.get("missed") as Array).append("the")
	(screen.get("missed") as Array).append("to")
	screen.call("_rebuild")
	await get_tree().process_frame
	var right: Button = _find_choice(screen, "to")
	_check(right != null, "final item exposes the word 'to' on the word cards")
	if right != null:
		right.pressed.emit()
		await get_tree().process_frame
	_check(int(screen.get("score")) == 20, "final item raises the score to 20")
	var next: Button = screen.find_child("NextButton", true, false) as Button
	if next != null:
		next.pressed.emit()
		await get_tree().process_frame
	_check(bool(screen.get("completed")), "completion state is reached")
	var panel: Control = screen.find_child("CompletionPanel", true, false) as Control
	_check(panel != null and panel.visible, "completion panel is shown")
	_check(_text_of(screen, "CompletionScore") == "Total score: 20 / 20",
		"completion shows the total score")
	_check(_text_of(screen, "CompletionCorrect") == "Correct answers: 20",
		"completion shows correct answers")
	var review: Label = screen.find_child("MissedReview", true, false) as Label
	_check(review != null and review.text.contains("Missed answers: 2")
		and review.text.contains("the") and review.text.contains("to"),
		"completion review lists the actual missed words")
	var saved: Dictionary = GameState.home_word_corner.get("step4_play", {}) as Dictionary
	_check(bool(saved.get("completed", false)) and int(saved.get("correct", 0)) == 20
		and (saved.get("missed", []) as Array).size() == 2,
		"Activity 4 saves its own completion record")
	for other: String in ["step1", "step2", "step3", "step4"]:
		_check(not (GameState.home_word_corner as Dictionary).has(other),
			"Activity 4 does not overwrite '%s'" % other)
	var attempts_before: int = GameState.attempts_for("home")
	screen.call("_finish")
	await get_tree().process_frame
	_check(GameState.attempts_for("home") == attempts_before,
		"repeated completion does not record another attempt")
	var back: Button = screen.find_child("BackToHub", true, false) as Button
	if back != null:
		back.pressed.emit()
		await get_tree().process_frame
	_check(int(screen.get("home_press_count")) >= 1, "completion BACK returns toward the hub")
	await _release(viewport)


func _check_layout(size: Vector2) -> void:
	var built: Array = await _build(size)
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var tag: String = "%dx%d" % [int(size.x), int(size.y)]
	var landscape: bool = size.x > size.y
	var scroll: ScrollContainer = screen.find_child("PageScroll", true, false) as ScrollContainer
	if landscape:
		_check(scroll != null and scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED,
			"%s: landscape PLAY never needs vertical scrolling" % tag)
	else:
		_check(scroll != null and scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_AUTO,
			"%s: portrait keeps the scroll fallback" % tag)
	var intro: Control = screen.find_child("IntroPanel", true, false) as Control
	_check(intro != null and intro.size.x > 0.0 and intro.size.y > 0.0,
		"%s: introduction is laid out" % tag)
	if landscape and intro != null:
		_check(_rect_inside(intro.get_global_rect(), Rect2(Vector2.ZERO, size)),
			"%s: introduction fits the landscape viewport" % tag)
	var start: Button = screen.find_child("StartButton", true, false) as Button
	_check(start != null and start.size.x >= 44.0 and start.size.y >= 44.0,
		"%s: START is tappable" % tag)
	await _start(screen)
	var activity: Control = screen.find_child("ActivityPanel", true, false) as Control
	var picture: Control = screen.find_child("PicturePanel", true, false) as Control
	var listen: Button = screen.find_child("ListenButton", true, false) as Button
	var hint: Button = screen.find_child("HintButton", true, false) as Button
	var home: Button = screen.find_child("HomeButton", true, false) as Button
	_check(activity != null and picture != null and listen != null and hint != null and home != null,
		"%s: all essential controls exist" % tag)
	for control: Control in [listen, hint, home]:
		if control != null:
			_check(control.size.x >= 44.0 and control.size.y >= 44.0,
				"%s: %s is tappable" % [tag, control.name])
	if hint != null:
		var hint_style: StyleBoxFlat = hint.get_theme_stylebox("normal") as StyleBoxFlat
		_check(hint_style != null and hint_style.bg_color.r > 0.9
			and hint_style.bg_color.b < 0.9, "%s: HINT uses high-contrast gold" % tag)
	for button: Button in _choices(screen):
		_check(button.size.x >= 44.0 and button.size.y >= 44.0,
			"%s: choice '%s' is tappable" % [tag, button.text])
		if landscape:
			_check(_rect_inside(button.get_global_rect(), Rect2(Vector2.ZERO, size)),
				"%s: choice '%s' is on screen" % [tag, button.text])
	if landscape and activity != null:
		_check(_rect_inside(activity.get_global_rect(), Rect2(Vector2.ZERO, size)),
			"%s: activity panel fits the landscape viewport" % tag)

	# State changes must not move the surrounding layout.
	var activity_rect: Rect2 = _rect_of(screen, "ActivityPanel")
	var picture_rect: Rect2 = _rect_of(screen, "PicturePanel")
	var action_rect: Rect2 = _rect_of(screen, "ActionRegion")
	var bubble_rect: Rect2 = _rect_of(screen, "WelcomeBubble")
	var choice_rect: Rect2 = _rect_of(screen, "ChoiceRow")
	if landscape and bubble_rect != Rect2():
		_check(_rect_inside(bubble_rect, Rect2(Vector2.ZERO, size)),
			"%s: guide bubble stays inside the landscape screen" % tag)
	var bubble_text: Label = screen.find_child("WelcomeText", true, false) as Label
	if bubble_text != null and bubble_rect != Rect2():
		_check(_rect_inside(bubble_text.get_global_rect(), bubble_rect),
			"%s: guide message is centred inside its fixed bubble" % tag)

	if hint != null:
		hint.pressed.emit()
		await get_tree().process_frame
		_check(_rect_of(screen, "ActivityPanel") == activity_rect
			and _rect_of(screen, "ChoiceRow") == choice_rect
			and _rect_of(screen, "ActionRegion") == action_rect,
			"%s: showing the hint does not move the activity or choices" % tag)
		hint.pressed.emit()
		await get_tree().process_frame
		_check(_rect_of(screen, "ActivityPanel") == activity_rect,
			"%s: hiding the hint restores the same layout" % tag)
	var wrong: Button = null
	for button: Button in _choices(screen):
		if not _same(button.text, str(PART1_EXPECTED[0][0])):
			wrong = button
			break
	if wrong != null:
		wrong.pressed.emit()
		await get_tree().process_frame
		_check(_rect_of(screen, "ActivityPanel") == activity_rect
			and _rect_of(screen, "PicturePanel") == picture_rect
			and _rect_of(screen, "ActionRegion") == action_rect
			and _rect_of(screen, "WelcomeBubble") == bubble_rect,
			"%s: wrong feedback does not move the layout or guide bubble" % tag)
	var right: Button = _find_choice(screen, str(PART1_EXPECTED[0][0]), wrong)
	if right != null:
		right.pressed.emit()
		await get_tree().process_frame
		_check(_rect_of(screen, "ActivityPanel") == activity_rect
			and _rect_of(screen, "PicturePanel") == picture_rect
			and _rect_of(screen, "ActionRegion") == action_rect
			and _rect_of(screen, "WelcomeBubble") == bubble_rect,
			"%s: correct feedback does not move the layout or guide bubble" % tag)
		var next: Button = screen.find_child("NextButton", true, false) as Button
		_check(next != null and next.visible, "%s: NEXT is visible after success" % tag)
		if next != null and landscape:
			_check(_rect_inside(next.get_global_rect(), Rect2(Vector2.ZERO, size)),
				"%s: NEXT is on screen" % tag)

	# Both part 2 layouts must fit without scrolling.
	for idx: int in [3, 0]:
		screen.set("item_index", 10 + idx)
		screen.set("answered", false)
		screen.call("_rebuild")
		await get_tree().process_frame
		var sentence: Control = (screen.find_child("SentenceWordRow", true, false) as Control)
		if sentence == null:
			sentence = screen.find_child("WordCardRow", true, false) as Control
		_check(sentence != null, "%s: part 2 item %d has a visible answer area" % [tag, idx + 1])
		if sentence != null and landscape:
			_check(_rect_inside(sentence.get_global_rect(), Rect2(Vector2.ZERO, size)),
				"%s: part 2 item %d answer area is on screen" % [tag, idx + 1])

	# The completion/review state must fit too, without a scroll view.
	screen.set("item_index", 19)
	screen.set("score", 19)
	screen.call("_rebuild")
	await get_tree().process_frame
	var final_choice: Button = _find_choice(screen, "to")
	if final_choice != null:
		final_choice.pressed.emit()
		await get_tree().process_frame
	var finish_next: Button = screen.find_child("NextButton", true, false) as Button
	if finish_next != null:
		finish_next.pressed.emit()
		await get_tree().process_frame
	var completion_panel: Control = screen.find_child("CompletionPanel", true, false) as Control
	_check(completion_panel != null and completion_panel.visible,
		"%s: completion panel is shown" % tag)
	if landscape and completion_panel != null:
		_check(_rect_inside(completion_panel.get_global_rect(), Rect2(Vector2.ZERO, size)),
			"%s: completion panel fits the landscape viewport" % tag)
	await _release(viewport)


# ---------- helpers ----------

func _choice_buttons(node: Node) -> Array[Button]:
	var out: Array[Button] = []
	for child: Node in node.get_children():
		if child is Button:
			out.append(child as Button)
		out.append_array(_choice_buttons(child))
	return out


func _choices(screen: Control) -> Array[Button]:
	var out: Array[Button] = []
	for button: Button in _choice_buttons(screen):
		if button.name.begins_with("Choice_"):
			out.append(button)
	return out


func _find_choice(screen: Control, text: String, exclude: Button = null) -> Button:
	for button: Button in _choices(screen):
		if button != exclude and _same(button.text, text):
			return button
	return null


func _labels(node: Node) -> Array[Label]:
	var out: Array[Label] = []
	for child: Node in node.get_children():
		if child is Label:
			out.append(child as Label)
		out.append_array(_labels(child))
	return out


func _collect_text(node: Node) -> String:
	var out: String = ""
	if node is Label:
		out += str((node as Label).text) + "\n"
	elif node is Button:
		out += str((node as Button).text) + "\n"
	for child: Node in node.get_children():
		out += _collect_text(child)
	return out


func _text_of(screen: Control, node_name: String) -> String:
	var label: Label = screen.find_child(node_name, true, false) as Label
	return label.text if label != null else "<missing>"


func _score_text(screen: Control) -> String:
	return _text_of(screen, "ScoreCount")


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
