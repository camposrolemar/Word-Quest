extends Node
## Production regression test for Session 1 HOME / EXPLORE.
##
##   Godot --headless --path C:\Maglambing-Word-Quest --quit-after 1800 \
##       scenes/ui/test_word_corner_explore_harness.tscn

const SCREEN: String = "res://scenes/ui/WordCornerExplore.tscn"
const HUB: String = "res://scenes/ui/HomeWordCorner.tscn"
const EXPECTED: Array = [
	["the", "the", "a", "the"],
	["a", "to", "a", "a"],
	["to", "to", "is", "to"],
	["is", "it", "is", "is"],
	["it", "it", "the", "it"],
	["the", "a", "the", "the"],
	["to", "is", "to", "to"],
	["it", "it", "a", "it"],
	["is", "is", "the", "is"],
	["a", "a", "it", "a"],
]
const INSTRUCTIONS: Array[String] = [
	"Listen carefully to the word spoken by the app.",
	"Read the two word cards displayed on the screen.",
	"Tap the word that matches the word you heard.",
	"Earn a star for every correct answer.",
	"If your answer is incorrect, listen again, check the choices, and try once more.",
]
const SIZES: Array = [Vector2(1280, 720), Vector2(1024, 600), Vector2(800, 600)]

var _failures: int = 0
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("test_word_corner_explore")
	get_tree().current_scene = null
	WordCornerExplore.suppress_navigation = true
	GameState.reset_progress()
	GameState.set_profile("AWD", "boy")
	await get_tree().process_frame

	await _check_content()
	await _check_name_cases()
	for size: Vector2 in SIZES:
		await _check_layout(size)
	await _check_items()
	await _check_completion_and_navigation()

	WordCornerExplore.suppress_navigation = false
	if not _save.finish():
		_failures += 1
	if _failures == 0:
		print("RESULT: PASS - Explore has the ten approved items, audio, stars and hub return.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d Explore error(s)." % _failures)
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


func _check_content() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control

	var title: Label = screen.find_child("PlayerTitle", true, false) as Label
	_check(title != null and title.text == "AWD's Word Corner",
		"title uses the saved name verbatim (got '%s')" % [
			"null" if title == null else title.text])
	var words: Label = screen.find_child("TargetWordList", true, false) as Label
	_check(words != null and words.text == "the   a   to   is   it", "target words are shown")
	_check(screen.find_child("RoomBackdrop", true, false) != null, "illustrated room is drawn")
	_check(screen.find_child("GuideFigure", true, false) != null, "girl guide is present")
	_check(screen.find_child("WelcomeText", true, false) != null, "welcome bubble is present")
	_check(screen.find_child("ChallengeBanner", true, false) == null,
		"no permanent challenge banner crowds the gameplay")
	_check(screen.find_child("DemoStrip", true, false) == null,
		"no permanent four-outcome demonstration is shown")
	var hint: Label = screen.find_child("FeedbackHint", true, false) as Label
	_check(hint != null, "feedback area starts neutral")
	_check(screen.find_child("Feedback", true, false) == null,
		"no success or error result is shown before an answer")
	for index: int in INSTRUCTIONS.size():
		var text: Label = screen.find_child(
			"InstructionText_%d" % (index + 1), true, false) as Label
		_check(text != null and text.text == INSTRUCTIONS[index],
			"instruction %d has the exact wording" % (index + 1))
	await _release(viewport)


## The entered name must survive unchanged all the way to the Explore title.
func _check_name_cases() -> void:
	for name_case: String in ["AWD", "Maria", "Juan Miguel"]:
		GameState.set_profile(name_case, "boy")
		await get_tree().process_frame
		var built: Array = await _build(Vector2(1280, 720))
		var viewport: SubViewport = built[0] as SubViewport
		var screen: Control = built[1] as Control
		var title: Label = screen.find_child("PlayerTitle", true, false) as Label
		_check(title != null and title.text == "%s's Word Corner" % name_case,
			"name '%s' keeps its capitalization in the title (got '%s')" % [
				name_case, "null" if title == null else title.text])
		await _release(viewport)
	GameState.set_profile("AWD", "boy")
	await get_tree().process_frame


func _check_layout(size: Vector2) -> void:
	var built: Array = await _build(size)
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var tag: String = "%dx%d" % [int(size.x), int(size.y)]

	var choices: Array[Button] = []
	for button: Button in _buttons(screen):
		if button.name.begins_with("Choice_"):
			choices.append(button)
	_check(choices.size() == 2, "%s: exactly two answer cards (%d)" % [tag, choices.size()])
	for button: Button in choices:
		var rect: Rect2 = button.get_global_rect()
		_check(rect.size.x >= 50.0 and rect.size.y >= 50.0,
			"%s: '%s' is a real touch target (%.0fx%.0f)" % [
				tag, button.text, rect.size.x, rect.size.y])
		_check(rect.position.x >= -1.0 and rect.end.x <= size.x + 1.0
			and rect.position.y >= -1.0 and rect.end.y <= size.y + 1.0,
			"%s: '%s' is on screen (y %.0f..%.0f of %.0f)" % [
				tag, button.text, rect.position.y, rect.end.y, size.y])

	for index: int in 5:
		var card: Control = screen.find_child(
			"InstructionCard_%d" % (index + 1), true, false) as Control
		_check(card != null, "%s: instruction card %d exists" % [tag, index + 1])
		var text: Label = screen.find_child(
			"InstructionText_%d" % (index + 1), true, false) as Label
		if text != null:
			var rect: Rect2 = text.get_global_rect()
			_check(rect.end.y <= size.y + 1.0,
				"%s: instruction %d text is inside the window" % [tag, index + 1])
	var game: Control = screen.find_child("GamePanel", true, false) as Control
	_check(game != null and game.get_global_rect().end.y <= size.y + 1.0,
		"%s: game panel is on screen (y %.0f..%.0f of %.0f)" % [
			tag,
			game.get_global_rect().position.y if game != null else -1.0,
			game.get_global_rect().end.y if game != null else -1.0,
			size.y])
	await _release(viewport)


func _check_items() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var table: Array = screen.get_script().get_script_constant_map().get("ITEMS", []) as Array
	_check(table.size() == EXPECTED.size(), "ten approved items are loaded (%d)" % table.size())
	for index: int in mini(table.size(), EXPECTED.size()):
		var row: Dictionary = table[index]
		var expected: Array = EXPECTED[index]
		_check(str(row["spoken"]) == str(expected[0])
			and (row["choices"] as Array)[0] == expected[1]
			and (row["choices"] as Array)[1] == expected[2]
			and str(row["answer"]) == expected[3],
			"item %d matches the approved spoken word, choices and answer" % (index + 1))

	# Play through every item: first a wrong pick, then the correct one.
	for index: int in EXPECTED.size():
		var expected: Array = EXPECTED[index]
		screen.set("item_index", index)
		screen.set("answered", false)
		screen.set("tried", false)
		screen.call("_render_game", true)
		await get_tree().process_frame
		_check(screen.get("last_spoken_word") == str(expected[0]),
			"item %d asks for the right recording (%s)" % [index + 1, str(expected[0])])
		_check(screen.get("last_play_ok") == Session1Audio.has_word(str(expected[0])),
			"item %d uses the real pronunciation asset" % (index + 1))
		var progress: Label = screen.find_child("ProgressText", true, false) as Label
		_check(progress != null and progress.text == "Item %d of 10" % (index + 1),
			"item %d progress is correct" % (index + 1))

		var wrong: String = str(expected[2] if str(expected[1]) == str(expected[3]) else expected[1])
		var wrong_button: Button = screen.find_child("Choice_%s" % wrong, true, false) as Button
		var stars_before: int = int(screen.get("stars"))
		if wrong_button != null:
			wrong_button.pressed.emit()
			await get_tree().process_frame
			_check(bool(screen.get("tried")) and int(screen.get("item_index")) == index
				and not bool(screen.get("answered")),
				"item %d wrong answer does not advance and stays tappable" % (index + 1))
			_check(int(screen.get("stars")) == stars_before,
				"item %d wrong answer awards no star" % (index + 1))
			var feedback: Label = screen.find_child("Feedback", true, false) as Label
			_check(feedback != null and feedback.text.begins_with("Try again!"),
				"item %d shows retry feedback" % (index + 1))
			_check(feedback == null or not feedback.text.contains("Great job"),
				"item %d never shows success after a wrong answer" % (index + 1))
			_check(screen.find_child("NextButton", true, false) == null,
				"item %d offers no NEXT after a wrong answer" % (index + 1))
		var right_button: Button = screen.find_child(
			"Choice_%s" % str(expected[3]), true, false) as Button
		if right_button != null:
			right_button.pressed.emit()
			await get_tree().process_frame
			var success: Label = screen.find_child("Feedback", true, false) as Label
			_check(success != null and success.text.begins_with("Great job!"),
				"item %d shows one success state after the correct answer" % (index + 1))
			_check(success == null or not success.text.contains("Try again"),
				"item %d never shows retry after the correct answer" % (index + 1))
			_check(screen.find_child("NextButton", true, false) != null,
				"item %d offers NEXT after the correct answer" % (index + 1))
	await _release(viewport)


func _check_completion_and_navigation() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	screen.set("item_index", 9)
	screen.set("answered", false)
	screen.set("tried", false)
	screen.set("stars", 9)
	screen.call("_render_game", true)
	await get_tree().process_frame
	var right: Button = screen.find_child("Choice_a", true, false) as Button
	if right != null:
		right.pressed.emit()
	await get_tree().process_frame
	var next: Button = screen.find_child("NextButton", true, false) as Button
	if next != null:
		next.pressed.emit()
	await get_tree().process_frame
	_check(bool(screen.get("completed")), "completion screen is shown")
	var score: Label = screen.find_child("CompletionScore", true, false) as Label
	_check(score != null and score.text == "Stars earned: 10 / 10",
		"completion shows the earned stars (got '%s')" % [
			"null" if score == null else score.text])
	var hub_path: String = str(screen.get_script().get_script_constant_map().get("HUB_SCENE", ""))
	_check(ResourceLoader.exists(hub_path), "HOME target is the Session 1 hub")

	screen.set("home_press_count", 0)
	var home: Button = screen.find_child("HomeButton", true, false) as Button
	if home != null:
		home.pressed.emit()
	await get_tree().process_frame
	_check(int(screen.get("home_press_count")) == 1, "HOME button handles a tap")
	await _release(viewport)


func _buttons(node: Node) -> Array[Button]:
	var out: Array[Button] = []
	if node == null:
		return out
	for child: Node in node.get_children():
		if child is Button:
			out.append(child as Button)
		out.append_array(_buttons(child))
	return out


func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ok   %s" % message)
		return
	_failures += 1
	print("   FAIL %s" % message)
