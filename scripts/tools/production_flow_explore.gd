extends Node
## REAL-WINDOW production verification for Session 1 HOME / EXPLORE.
##
## Launched by scenes/tools/capture_production_explore.tscn. The driver survives scene
## changes as a root child, walks the shipped game from TitleScreen to the Session 1 hub,
## clicks the shipped EXPLORE card, plays the activity and reads the framebuffer back.

const TITLE: String = "res://scenes/ui/TitleScreen.tscn"
const CHAR_SELECT: String = "res://scenes/ui/CharacterSelect.tscn"
const PLAYER_HUB: String = "res://scenes/ui/PlayerHub.tscn"
const VILLAGE: String = "res://scenes/gameplay/VillageWorld.tscn"
const HOME_SELECT: String = "res://scenes/ui/HomeActivitySelect.tscn"
const ACTIVITY_HUB: String = "res://scenes/ui/HomeWordCorner.tscn"
const EXPLORE: String = "res://scenes/ui/WordCornerExplore.tscn"
const PLAYER_NAME: String = "AWD"
const ITEMS: Array = [
	["the", "the", "a", "the"], ["a", "to", "a", "a"],
	["to", "to", "a", "to"], ["is", "it", "is", "is"],
	["it", "it", "the", "it"], ["the", "a", "the", "the"],
	["to", "is", "to", "to"], ["it", "it", "a", "it"],
	["is", "is", "the", "is"], ["a", "a", "it", "a"],
]

var _out_dir: String = ReviewPaths.build_screenshots() + "/session_1_home/explore_flow"
var _guard: TestSaveGuard = null
var _failures: int = 0
var _shots: int = 0


func begin() -> void:
	_guard = TestSaveGuard.new("capture_production_explore")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	get_tree().change_scene_to_file(TITLE)
	await _wait_scene(TITLE)
	await _settle(20)

	await _step_title()
	await _step_character()
	await _step_hub_to_village()
	await _step_home_door()
	await _step_activity_selection()
	await _step_explore()

	print("PRODUCTION EXPLORE FLOW: %d screenshot(s), %d failure(s)" % [_shots, _failures])
	if not _guard.finish():
		_failures += 1
	get_tree().quit(1 if _failures > 0 else 0)


func _step_title() -> void:
	_check(_press_named(get_tree().current_scene, "PlayButton"), "TITLE: PLAY pressed")
	await _wait_scene(CHAR_SELECT)
	await _settle(12)


func _step_character() -> void:
	var scene: Node = get_tree().current_scene
	_check(_press_named(scene, "BoyButton"), "CHARACTER: Boy selected")
	var input: LineEdit = scene.find_child("NameInput", true, false) as LineEdit
	if input != null:
		input.text = PLAYER_NAME
	await _settle(3)
	_check(_press_named(scene, "StartButton"), "CHARACTER: START pressed")
	await _wait_scene(PLAYER_HUB)
	await _settle(16)


func _step_hub_to_village() -> void:
	_check(_press_named(get_tree().current_scene, "AdventureMapButton"),
		"HUB: ADVENTURE MAP pressed")
	await _wait_scene(VILLAGE)
	await _settle(40)


func _step_home_door() -> void:
	var village: Node = get_tree().current_scene
	var player: Node3D = village.get("_player") as Node3D
	var anchor: Variant = village.call("marker_anchor", "home")
	if player == null or anchor == null:
		_check(false, "VILLAGE: home marker and player available")
		return
	player.global_position = (anchor as Vector3) + Vector3(0.0, 0.05, 0.0)
	await _settle(12)
	var prompt: Control = village.find_child("InteractPrompt", true, false) as Control
	if prompt == null:
		_check(false, "VILLAGE: InteractPrompt exists")
		return
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = prompt.get_global_rect().get_center()
	prompt.gui_input.emit(click)
	await _settle(20)
	_check(_hosted_path() == HOME_SELECT, "VILLAGE: Home door opens Session 1 selection")


func _step_activity_selection() -> void:
	var screen: Control = _hosted_screen()
	var card: Control = screen.find_child("ActivityCard", true, false) as Control
	var pressed: bool = false
	if card != null:
		for child: Node in card.get_children():
			if child is Button:
				(child as Button).pressed.emit()
				pressed = true
				break
	_check(pressed, "SESSION 1: ACTIVITY pressed")
	await _wait_hosted(ACTIVITY_HUB)
	await _settle(10)
	_check(_press_card("step2"), "HUB: EXPLORE pressed")
	await _wait_hosted(EXPLORE)
	await _settle(16)
	_check(_hosted_path() == EXPLORE, "EXPLORE opens WordCornerExplore.tscn in the overlay")


func _step_explore() -> void:
	var screen: Control = _hosted_screen()
	if screen == null:
		_check(false, "EXPLORE: screen exists")
		return
	var title: Label = screen.find_child("PlayerTitle", true, false) as Label
	_check(title != null and title.text == "%s's Word Corner" % PLAYER_NAME,
		"EXPLORE: title uses the saved player name (got '%s')" % [
			"null" if title == null else title.text])
	await _shot("00_explore_intro")
	await _crop("02_explore_header", Rect2(16.0, 8.0, 1248.0, 300.0))
	await _crop("03_explore_instructions", Rect2(16.0, 300.0, 1248.0, 200.0))

	var start: Button = screen.find_child("StartButton", true, false) as Button
	if start != null:
		start.pressed.emit()
	await _settle(6)
	await _shot("01_explore_full")
	var progress: Label = screen.find_child("ProgressText", true, false) as Label
	_check(progress != null and progress.text == "Item 1 of 10", "EXPLORE: item 1 is shown")
	_check(screen.get("last_spoken_word") == "the", "EXPLORE: item 1 asks for 'the'")
	await _shot("05_explore_active_item")

	# Wrong pick first: no star, no advance, retry feedback.
	var wrong: Button = screen.find_child("Choice_a", true, false) as Button
	if wrong != null:
		wrong.pressed.emit()
	await _settle(4)
	_check(int(screen.get("stars")) == 0 and int(screen.get("item_index")) == 0,
		"EXPLORE: wrong answer gives no star and does not advance")
	var feedback: Label = screen.find_child("Feedback", true, false) as Label
	_check(feedback != null and feedback.text.begins_with("Try again!"),
		"EXPLORE: wrong answer shows retry feedback")
	await _shot("06_explore_incorrect")

	# Correct pick: star awarded and NEXT offered.
	var replay: Button = screen.find_child("ReplayWord", true, false) as Button
	if replay != null:
		replay.pressed.emit()
		await _settle(3)
		_check(screen.get("last_spoken_word") == "the", "EXPLORE: replay uses the current word")
	await _shot("06b_explore_retry_after_incorrect")
	var right: Button = screen.find_child("Choice_the", true, false) as Button
	if right != null:
		right.pressed.emit()
	await _settle(4)
	_check(int(screen.get("stars")) == 1, "EXPLORE: correct answer awards a star")
	_check(screen.find_child("NextButton", true, false) != null,
		"EXPLORE: NEXT appears after a correct answer")
	await _shot("07_explore_correct")

	# Play out the remaining nine items with first-try correct answers.
	for index: int in range(1, 10):
		var next: Button = screen.find_child("NextButton", true, false) as Button
		if next == null:
			_check(false, "EXPLORE: NEXT missing at item %d" % (index + 1))
			return
		next.pressed.emit()
		await _settle(4)
		var row: Array = ITEMS[index]
		_check(screen.get("last_spoken_word") == str(row[0]),
			"EXPLORE: item %d speaks '%s'" % [index + 1, str(row[0])])
		var choice: Button = screen.find_child("Choice_%s" % str(row[3]), true, false) as Button
		if choice != null:
			choice.pressed.emit()
		await _settle(3)
	_check(int(screen.get("stars")) == 10, "EXPLORE: ten stars after the final item")
	var final_next: Button = screen.find_child("NextButton", true, false) as Button
	if final_next != null:
		final_next.pressed.emit()
	await _settle(8)
	_check(bool(screen.get("completed")), "EXPLORE: completion screen shown")
	var score: Label = screen.find_child("CompletionScore", true, false) as Label
	_check(score != null and score.text == "Stars earned: 10 / 10",
		"EXPLORE: completion shows ten stars (got '%s')" % [
			"null" if score == null else score.text])
	await _shot("08_explore_completion")

	var back: Button = screen.find_child("BackToHub", true, false) as Button
	if back != null:
		back.pressed.emit()
	await _wait_hosted(ACTIVITY_HUB)
	await _settle(12)
	_check(_hosted_path() == ACTIVITY_HUB, "EXPLORE HOME returns to the activity hub")
	await _shot("09_hub_after_explore")


# -----------------------------------------------------------------------------
# Helpers
# -----------------------------------------------------------------------------

func _wait_scene(path: String) -> void:
	for frame: int in 1200:
		var current: Node = get_tree().current_scene
		if current != null and current.scene_file_path == path:
			return
		await get_tree().process_frame
	_check(false, "timed out waiting for scene %s" % path.get_file())


func _wait_hosted(path: String) -> void:
	for frame: int in 1200:
		if _hosted_path() == path:
			return
		await get_tree().process_frame
	_check(false, "timed out waiting for hosted screen %s" % path.get_file())


func _overlay() -> ActivityOverlay3D:
	var current: Node = get_tree().current_scene
	return null if current == null else current.find_child("ActivityOverlay", true, false) as ActivityOverlay3D


func _hosted_path() -> String:
	var overlay: ActivityOverlay3D = _overlay()
	return "" if overlay == null else overlay.hosted_screen()


func _hosted_screen() -> Control:
	var overlay: ActivityOverlay3D = _overlay()
	return null if overlay == null else overlay.get("_screen") as Control


func _press_named(node: Node, name_text: String) -> bool:
	var target: Node = _find_named(node, name_text)
	if target is Button:
		(target as Button).pressed.emit()
		return true
	_check(false, "control '%s' not found" % name_text)
	return false


func _find_named(node: Node, name_text: String) -> Node:
	if node == null:
		return null
	for child: Node in node.get_children():
		if child.name == name_text:
			return child
		var found: Node = _find_named(child, name_text)
		if found != null:
			return found
	return null


func _press_card(key: String) -> bool:
	var card: Control = _hosted_screen().find_child("Card_%s" % key, true, false) as Control
	if card == null:
		return false
	for child: Node in card.get_children():
		if child is Button:
			(child as Button).pressed.emit()
			return true
	return false


func _settle(frames: int) -> void:
	for frame: int in frames:
		await get_tree().process_frame


func _shot(tag: String) -> void:
	await get_tree().process_frame
	var image: Image = get_tree().root.get_texture().get_image()
	if image == null or image.get_width() < 2:
		return
	var path: String = "%s/%s_%dx%d.png" % [
		_out_dir, tag, image.get_width(), image.get_height()]
	if image.save_png(path) == OK:
		_shots += 1
		print("CAPTURE OK   %s" % path)


func _crop(tag: String, crop: Rect2) -> void:
	await get_tree().process_frame
	var image: Image = get_tree().root.get_texture().get_image()
	if image == null:
		return
	var bounds: Rect2 = crop.intersection(
		Rect2(Vector2.ZERO, Vector2(image.get_width(), image.get_height())))
	if bounds.size.x < 2.0 or bounds.size.y < 2.0:
		return
	var cropped: Image = image.get_region(bounds)
	var path: String = "%s/%s_%dx%d.png" % [
		_out_dir, tag, cropped.get_width(), cropped.get_height()]
	if cropped.save_png(path) == OK:
		_shots += 1
		print("CAPTURE OK   %s" % path)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ok   %s" % message)
		return
	_failures += 1
	print("   FAIL %s" % message)
