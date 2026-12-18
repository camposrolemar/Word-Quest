extends Node
## DIAGNOSTIC TOOL - renders the Daily Word Warm-Up states to PNG. Not part of the game.
##
## Run windowed (no --headless) so a real renderer is available, with an isolated save:
##
##   & "C:\dev\godot\Godot.exe" --path "C:\Maglambing-Word-Quest" --resolution 1280x720 `
##       scenes/tools/capture_daily_warmup.tscn `
##       -- --test-save-dir=user://__test_saves__/capture_daily/local
##
## Writes to the review tree beside the project, never into res://.

const SCREEN: String = "res://scenes/ui/HomeWordCorner.tscn"
const NAV_CAPTIONS: Array = [
	"NEXT", "TRY AGAIN", "BACK", "START", "PRACTICE AGAIN", "CONTINUE",
	"PLAY THE WORD", "REPLAY", "TURN VOICE ON",
]

var _out_dir: String = ""
var _save: TestSaveGuard = null
var _screen: Control = null


func _ready() -> void:
	_save = TestSaveGuard.new("capture_daily_warmup")
	_out_dir = ReviewPaths.build_screenshots() + "/daily/"
	DirAccess.make_dir_recursive_absolute(_out_dir)
	GameState.reset_progress()
	await get_tree().process_frame
	GameState.set_profile("Ana", "boy")
	GameState.record_attempt("home", 8, 10)
	await get_tree().process_frame

	_screen = (load(SCREEN) as PackedScene).instantiate() as Control
	get_tree().root.add_child(_screen)
	await _frames(8)
	_screen.call("_open_view", "daily")
	await _frames(6)
	await _shot("01_intro_with_objects")

	_screen.call("_start_daily")
	await _frames(6)
	await _shot("02_part_a_unanswered")

	_press_answer("the")
	await _frames(5)
	await _shot("03_part_a_correct")

	_press_any_text("NEXT")
	await _frames(4)
	var wrong: Button = _first_wrong("a")
	if wrong != null:
		wrong.pressed.emit()
	await _frames(5)
	await _shot("04_part_a_incorrect_retry")

	for spec: Dictionary in [
		{"index": 5, "label": "05_part_b_item6"},
		{"index": 6, "label": "08_part_b_item7"},
		{"index": 7, "label": "09_part_b_item8"},
		{"index": 8, "label": "10_part_b_item9"},
		{"index": 9, "label": "11_part_b_item10"},
	]:
		_screen.set("_daily_index", int(spec["index"]))
		_screen.set("_daily_answered", false)
		_screen.set("_daily_tried", false)
		_screen.call("_render")
		await _frames(6)
		await _shot(str(spec["label"]))
		if int(spec["index"]) == 5:
			# The two feedback states that used to overflow the page.
			var wrong_word: Button = _first_wrong("it")
			if wrong_word != null:
				wrong_word.pressed.emit()
			await _frames(5)
			await _shot("06_part_b_item6_incorrect")
			_press_any_text("TRY AGAIN")
			await _frames(4)
			_press_answer("it")
			await _frames(5)
			await _shot("07_part_b_item6_correct")

	_force_results(true)
	await _frames(6)
	await _shot("12_results_ready")

	_force_results(false)
	await _frames(6)
	await _shot("13_results_needs_practice")

	if not _save.finish():
		get_tree().quit(1)
		return
	get_tree().quit(0)


## Renders the results with every word recognized, or none of them.
func _force_results(recognized: bool) -> void:
	_screen.call("_reset_view_state", "daily")
	var attempts: Array = []
	attempts.resize(10)
	attempts.fill(recognized)
	_screen.set("_daily_first_attempt", attempts)
	_screen.set("_daily_index", 10)
	_screen.set("_daily_correct", 10 if recognized else 0)
	_screen.set("_daily_final_correct", 10)
	_screen.set("_daily_recorded", false)
	_screen.call("_render")


func _shot(label: String) -> void:
	await get_tree().process_frame
	var image: Image = get_tree().root.get_texture().get_image()
	if image == null:
		print("SHOT FAILED %s: no image" % label)
		return
	var suffix: String = ""
	if image.get_width() != 1280 or image.get_height() != 720:
		suffix = "_%dx%d" % [image.get_width(), image.get_height()]
	var path: String = "%s%s%s.png" % [_out_dir, label, suffix]
	if image.save_png(path) == OK:
		print("SHOT OK %s (%dx%d)" % [label, image.get_width(), image.get_height()])
	else:
		print("SHOT FAILED %s" % label)


func _answer_buttons() -> Array[Button]:
	var out: Array[Button] = []
	_collect_answers(_screen, out)
	return out


func _collect_answers(node: Node, out: Array[Button]) -> void:
	for child: Node in node.get_children():
		if child is Button:
			var text: String = (child as Button).text
			if not text.is_empty() and not NAV_CAPTIONS.has(text):
				out.append(child as Button)
		_collect_answers(child, out)


func _press_answer(answer: String) -> void:
	for button: Button in _answer_buttons():
		if button.text.strip_edges().to_lower() == answer:
			button.pressed.emit()
			return


func _first_wrong(answer: String) -> Button:
	for button: Button in _answer_buttons():
		if button.text.strip_edges().to_lower() != answer:
			return button
	return null


## Any button by caption, including navigation controls that _answer_buttons() filters.
func _press_any_text(text: String) -> void:
	var stack: Array[Node] = [_screen]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is Button and (node as Button).text == text:
			(node as Button).pressed.emit()
			return
		for child: Node in node.get_children():
			stack.append(child)


func _frames(count: int) -> void:
	for _frame: int in count:
		await get_tree().process_frame
