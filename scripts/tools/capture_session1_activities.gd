extends Node
## DIAGNOSTIC TOOL - captures every Session 1 activity state from the REAL window.
##
## Not part of the game. Each PNG is read back from the live window framebuffer, so it is
## exactly what a player sees at that window size, including the engine's own canvas_items
## stretch. The views are opened by pressing the hub cards' real hit buttons, and answers are
## given by pressing the real answer buttons, so the captures reflect the shipped flow rather
## than a hand-built mock.
##
##   Godot.exe --path C:\Maglambing-Word-Quest --resolution 1280x720 \
##       scenes/tools/capture_session1_activities.tscn
##   ... --resolution 1024x600 scenes/tools/capture_session1_activities.tscn -- --core
##   ... --resolution 800x600  scenes/tools/capture_session1_activities.tscn -- --core
##
## `--core` limits the run to the initial state of each activity plus one feedback state, for
## the smaller resolutions where the full 20-shot matrix adds little.
##
## Output: <project>-review/build/screenshots/session_1_home/. File names carry the real
## captured pixel size and a tag, so no existing capture is overwritten.

const SCREEN: String = "res://scenes/ui/HomeWordCorner.tscn"
const WORD_CORNER_SCENE: String = "res://scenes/ui/WordCornerActivity.tscn"
const EXPLORE_SCENE: String = "res://scenes/ui/WordCornerExplore.tscn"
const SIMULATE_SCENE: String = "res://scenes/ui/WordCornerSimulate.tscn"

## Captions that belong to navigation or narration rather than to an answer. A wrong pick
## must never accidentally press one of these.
const RESERVED: Array = [
	"", "NEXT", "TRY AGAIN", "BACK", "BACK TO VILLAGE", "CONTINUE TO STEP 2",
	"VIEW MY PROGRESS", "VILLAGE", "AUDIO", "VOICE: ON", "VOICE: OFF", "SOUND: ON", "SOUND: OFF",
]
## Narration controls, recognised by prefix so the wording can change without this tool
## silently mistaking a speaker for an answer.
const NARRATION_PREFIXES: Array = ["PLAY", "REPLAY", "HEAR"]

var _out_dir: String = ReviewPaths.build_screenshots() + "/session_1_home"

## GameState is read and written by the activities themselves; the guard keeps the run away
## from the player's real profile so the captures cannot rewrite it.
var _save: TestSaveGuard = null
var _screen: Control = null
var _core: bool = false
var _shots: int = 0


func _ready() -> void:
	_save = TestSaveGuard.new("capture_session1_activities")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_core = OS.get_cmdline_user_args().has("--core")

	GameState.reset_progress()
	GameState.set_profile("Ana", "ana")
	await get_tree().process_frame

	_screen = (load(SCREEN) as PackedScene).instantiate() as Control
	get_tree().root.add_child(_screen)
	# No hover states or hover tooltips in review shots: the OS cursor parks somewhere over
	# the window, and a tooltip floating over a card reads as a layout glitch.
	get_tree().root.get_viewport().gui_disable_input = true
	await _settle(10)

	await _capture_hub_audio()
	await _capture_daily()
	await _capture_step1()
	await _capture_step2()
	await _capture_step3()
	await _capture_step4()
	await _capture_progress()

	print("CAPTURE DONE - %d screenshot(s)" % _shots)
	if not _save.finish():
		get_tree().quit(1)
		return
	get_tree().quit(0)


# ---------- scenarios ----------
## The hub's two audio switches, captured in both states so the ON/OFF labelling and the
## green/cream restyle are both on record.
func _capture_hub_audio() -> void:
	# The screen always boots on the hub, so no navigation is needed here.
	await _settle(4)
	await _shot("hub_audio_01_defaults")
	var voice: Button = _find_node("VoiceToggle") as Button
	var sound: Button = _find_node("SoundToggle") as Button
	if voice == null or sound == null:
		push_warning("capture: audio switches not found")
		return
	voice.pressed.emit()
	sound.pressed.emit()
	await _settle(4)
	await _shot("hub_audio_02_switched_off")
	voice.pressed.emit()
	sound.pressed.emit()
	await _settle(4)


func _capture_daily() -> void:
	await _open("daily")
	await _shot("daily_01_item")

	_press_answer(str(_item(screen_const("DAILY"), 0)["answer"]))
	await _shot("daily_02_correct")
	if _core:
		return
	_press("NEXT")
	_press_answer(_wrong_answer(_item(screen_const("DAILY"), 1)))
	await _shot("daily_03_wrong")
	_press("TRY AGAIN")
	_press_answer(str(_item(screen_const("DAILY"), 1)["answer"]))
	_press("NEXT")
	for index: int in range(2, (screen_const("DAILY") as Array).size()):
		_press_answer(str(_item(screen_const("DAILY"), index)["answer"]))
		_press("NEXT")
	await _shot("daily_04_complete")


func _capture_step1() -> void:
	# LEARN opens its own scene now. Capture that real screen instead of the old in-hub
	# step1 view, then restore the hub so the remaining activity scenarios still run.
	if _screen != null and is_instance_valid(_screen):
		_screen.queue_free()
	_screen = (load(WORD_CORNER_SCENE) as PackedScene).instantiate() as Control
	get_tree().root.add_child(_screen)
	await _settle(10)
	await _shot("word_corner_01_initial")
	_tap_word("the")
	await _shot("word_corner_02_selected_the")
	if not _core:
		for word: String in ["a", "to", "is", "it"]:
			_tap_word(word)
		await _shot("word_corner_03_all_explored")
	_screen.queue_free()
	_screen = (load(SCREEN) as PackedScene).instantiate() as Control
	get_tree().root.add_child(_screen)
	await _settle(4)


func _tap_word(word: String) -> void:
	var tap: Control = _screen.find_child("Tap_%s" % word, true, false) as Control
	if tap == null:
		push_warning("capture: word card '%s' missing" % word)
		return
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	tap.gui_input.emit(event)


func _capture_step2() -> void:
	# EXPLORE opens its own scene from the hub now. Capture that production screen, then
	# restore the hub so the remaining in-hub activities still run in this tool.
	if _screen != null and is_instance_valid(_screen):
		_screen.queue_free()
	_screen = (load(EXPLORE_SCENE) as PackedScene).instantiate() as Control
	get_tree().root.add_child(_screen)
	await _settle(10)
	await _shot("explore_00_intro")
	_press("START")
	await _settle(4)
	await _shot("explore_01_item")
	_tap_explore_choice("a")  # wrong for item 1 (the)
	await _shot("explore_02_wrong")
	_tap_explore_choice("the")
	await _shot("explore_03_correct")
	if not _core:
		_press("NEXT")
		for index: int in range(1, 10):
			var row: Dictionary = _item(screen_const("ITEMS"), index)
			_tap_explore_choice(str(row["answer"]))
			_press("NEXT")
		await _shot("explore_04_complete")
	_screen.queue_free()
	_screen = (load(SCREEN) as PackedScene).instantiate() as Control
	get_tree().root.add_child(_screen)
	await _settle(4)


func _tap_explore_choice(word: String) -> void:
	var button: Button = _screen.find_child("Choice_%s" % word, true, false) as Button
	if button == null:
		push_warning("capture: explore choice '%s' missing" % word)
		return
	button.pressed.emit()


func _capture_step3() -> void:
	# SIMULATE opens its own scene from the hub now. Capture that production screen, then
	# restore the hub so the remaining in-hub activity still runs in this tool.
	if _screen != null and is_instance_valid(_screen):
		_screen.queue_free()
	_screen = (load(SIMULATE_SCENE) as PackedScene).instantiate() as Control
	get_tree().root.add_child(_screen)
	await _settle(10)
	await _shot("simulate_01_item")
	_tap_simulate_word("a")  # wrong for item 1 (it)
	await _shot("simulate_02_wrong")
	_tap_simulate_word("it")
	await _shot("simulate_03_correct")
	_screen.queue_free()
	_screen = (load(SCREEN) as PackedScene).instantiate() as Control
	get_tree().root.add_child(_screen)
	await _settle(4)


func _tap_simulate_word(word: String) -> void:
	for button: Button in _buttons(_screen):
		if button.text == word:
			button.pressed.emit()
			return
	push_warning("capture: simulate word '%s' missing" % word)


## Step 4 keeps its two item lists inside the screen rather than in a constant, so the
## answers are read from what the screen actually rendered: the target word is printed in the
## instruction, and the correct card is the one carrying that word.
func _capture_step4() -> void:
	await _open("step4")
	await _shot("step4_01_part1_item")
	_press_answer(_step4_target())
	await _shot("step4_02_part1_correct")
	if _core:
		_press("NEXT")
		for index: int in range(1, 10):
			_press_answer(_step4_target())
			_press("NEXT")
		await _shot("step4_03_part2_item")
		return
	_press("NEXT")
	_press_answer(_wrong_answer_from_text(_step4_target()))
	await _shot("step4_03_part1_wrong")
	_press("TRY AGAIN")
	_press_answer(_step4_target())
	_press("NEXT")
	for index: int in range(2, 10):
		_press_answer(_step4_target())
		_press("NEXT")
	await _shot("step4_04_part2_item")
	_press_answer(_step4_target())
	_press("NEXT")
	_press_answer(_wrong_answer_from_text(_step4_target()))
	await _shot("step4_05_part2_wrong")
	_press("TRY AGAIN")
	for index: int in range(1, 10):
		_press_answer(_step4_target())
		_press("NEXT")
	await _shot("step4_06_complete")


func _capture_progress() -> void:
	await _open("progress")
	await _shot("progress_01_after")


# ---------- screen driving ----------
## Returns a top-level constant of the screen script. Reading the live tables means the
## captures follow the shipped answer keys instead of a second copy in this tool.
func screen_const(name: String) -> Variant:
	return _screen.get_script().get_script_constant_map().get(name)


func _item(table: Variant, index: int) -> Dictionary:
	var rows: Array = table as Array
	return rows[index] as Dictionary


func _step4_target() -> String:
	var text: String = _collect_text(_screen)
	# The instruction is "Tap the word 'x'." or "Find 'x'."
	var open_quote: int = text.find("'")
	var close_quote: int = text.find("'", open_quote + 1)
	if open_quote < 0 or close_quote < 0:
		return ""
	return text.substr(open_quote + 1, close_quote - open_quote - 1)


## A wrong pick from the item's own choice list. Step 3's items have no list of their own
## (the sentence itself is the choice set), so it falls back to whatever was rendered.
func _wrong_answer(item: Dictionary) -> String:
	var choices: Array = item.get("choices", [])
	var answer: String = str(item["answer"])
	for choice: Variant in choices:
		if _normalise(str(choice)) != _normalise(answer):
			return str(choice)
	return _wrong_answer_from_text(answer)


func _wrong_answer_from_text(answer: String) -> String:
	var words: Array[Button] = _answer_buttons()
	for button: Button in words:
		if _normalise(button.text) != _normalise(answer):
			return button.text
	return ""


func _open(view: String) -> void:
	_screen.call("_clear")
	_screen.set("_view", "hub")
	_screen.call("_render")
	await _settle(3)
	if view == "hub":
		return
	var card: Control = _screen.find_child("Card_" + view, true, false) as Control
	if card == null:
		push_error("capture: card 'Card_%s' not found" % view)
		return
	for child: Node in card.get_children():
		if child is Button:
			(child as Button).pressed.emit()
			break
	await _settle(4)


func _press(caption: String) -> bool:
	for button: Button in _buttons(_screen):
		if button.text == caption:
			button.pressed.emit()
			return true
	push_warning("capture: no button captioned '%s'" % caption)
	return false


## Presses the answer card carrying `answer`, whatever punctuation or case it was drawn with.
func _press_answer(answer: String) -> bool:
	for button: Button in _answer_buttons():
		if _normalise(button.text) == _normalise(answer):
			button.pressed.emit()
			return true
	push_warning("capture: no answer card reads '%s'" % answer)
	return false


func _answer_buttons() -> Array[Button]:
	var out: Array[Button] = []
	for button: Button in _buttons(_screen):
		if RESERVED.has(button.text):
			continue
		var narration: bool = false
		for prefix: String in NARRATION_PREFIXES:
			if button.text.begins_with(prefix):
				narration = true
		if narration:
			continue
		out.append(button)
	return out


func _find_node(needle: String) -> Node:
	return _find_in(_screen, needle)


func _find_in(node: Node, needle: String) -> Node:
	for child: Node in node.get_children():
		if String(child.name) == needle:
			return child
		var found: Node = _find_in(child, needle)
		if found != null:
			return found
	return null


func _buttons(node: Node) -> Array[Button]:
	var out: Array[Button] = []
	for child: Node in node.get_children():
		if child is Button:
			out.append(child as Button)
		out.append_array(_buttons(child))
	return out


func _collect_text(node: Node) -> String:
	var out: String = ""
	for child: Node in node.get_children():
		if child is Label:
			out += str((child as Label).text) + "\n"
		elif child is BaseButton and not str((child as BaseButton).text).is_empty():
			out += str((child as BaseButton).text) + "\n"
		out += _collect_text(child)
	return out


func _normalise(text: String) -> String:
	return text.strip_edges().replace(".", "").replace(",", "").to_lower()


# ---------- capture ----------
func _settle(frames: int) -> void:
	for frame: int in frames:
		await get_tree().process_frame


func _shot(tag: String) -> void:
	await _settle(2)
	await RenderingServer.frame_post_draw
	var image: Image = get_tree().root.get_texture().get_image()
	if image == null:
		print("CAPTURE FAILED: no image for %s" % tag)
		return
	var path: String = "%s/activity_%s_%dx%d.png" % [_out_dir, tag, image.get_width(), image.get_height()]
	var error: int = image.save_png(path)
	if error == OK:
		_shots += 1
		print("CAPTURE OK   %s  (%dx%d)" % [path, image.get_width(), image.get_height()])
	else:
		print("CAPTURE FAIL %s  error %d" % [path, error])
