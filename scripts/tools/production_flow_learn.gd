extends Node
## Persistent driver for a REAL-WINDOW production-flow verification.
##
## Launched by scenes/tools/capture_production_learn.tscn. It adds itself to the root so it
## survives SceneRouter's scene changes, then opens the shipped main scene and walks the
## normal player path, pressing the shipped controls (PlayButton, BoyButton, NameInput,
## StartButton, AdventureMapButton, the village's interact prompt, the hub's LEARN card, the five
## word cards and speakers, and the lesson's HOME button). Every screenshot is read back from
## the live window framebuffer, not from a mock or a SubViewport.

const MAIN_SCENE: String = "res://scenes/ui/TitleScreen.tscn"
const CHAR_SELECT_SCENE: String = "res://scenes/ui/CharacterSelect.tscn"
const PLAYER_HUB_SCENE: String = "res://scenes/ui/PlayerHub.tscn"
const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const HOME_SELECT_SCENE: String = "res://scenes/ui/HomeActivitySelect.tscn"
const ACTIVITY_HUB_SCENE: String = "res://scenes/ui/HomeWordCorner.tscn"
const WORD_CORNER_SCENE: String = "res://scenes/ui/WordCornerActivity.tscn"
const PLAYER_NAME: String = "AWD"
const WORDS: Array[String] = ["the", "a", "to", "is", "it"]

var _out_dir: String = ReviewPaths.build_screenshots() + "/session_1_home/production_flow"
var _guard: TestSaveGuard = null
var _failures: int = 0
var _shots: int = 0


func begin() -> void:
	_guard = TestSaveGuard.new("capture_production_learn")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	get_tree().change_scene_to_file(MAIN_SCENE)
	await _wait_for_current_scene(MAIN_SCENE)
	await _settle(20)

	await _step_title()
	await _step_character_select()
	await _step_player_hub()
	await _step_village()
	await _step_activity_select()
	await _step_hub()
	await _step_word_corner()
	await _step_home_return()
	await _step_other_activities()

	print("PRODUCTION FLOW: %d screenshot(s), %d failure(s)" % [_shots, _failures])
	if not _guard.finish():
		_failures += 1
	get_tree().quit(1 if _failures > 0 else 0)


# -----------------------------------------------------------------------------
# The production path, in the order a player walks it.
# -----------------------------------------------------------------------------

func _step_title() -> void:
	_check(_press_named(get_tree().current_scene, "PlayButton"), "TITLE: PLAY pressed")
	await _wait_for_current_scene(CHAR_SELECT_SCENE)
	await _settle(12)


func _step_character_select() -> void:
	var scene: Node = get_tree().current_scene
	_check(_press_named(scene, "BoyButton"), "CHARACTER: Boy selected")
	var input: LineEdit = scene.find_child("NameInput", true, false) as LineEdit
	if input == null:
		_check(false, "CHARACTER: NameInput exists")
	else:
		input.text = PLAYER_NAME
	await _settle(3)
	_check(_press_named(scene, "StartButton"), "CHARACTER: START pressed")
	await _wait_for_current_scene(PLAYER_HUB_SCENE)
	await _settle(16)


func _step_player_hub() -> void:
	_check(_press_named(get_tree().current_scene, "AdventureMapButton"),
		"HUB: ADVENTURE MAP pressed")
	await _wait_for_current_scene(VILLAGE_SCENE)
	await _settle(40)


func _step_village() -> void:
	var village: Node = get_tree().current_scene
	var player: Node3D = village.get("_player") as Node3D
	var anchor: Variant = village.call("marker_anchor", "home")
	if player == null or anchor == null:
		_check(false, "VILLAGE: home marker and player are available")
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
	_check(_hosted_path() == HOME_SELECT_SCENE,
		"VILLAGE: HOME door opens Session 1 selection (%s)" % _hosted_path().get_file())
	await _shot("01_session1_home_selection")


func _step_activity_select() -> void:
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
	await _wait_for_hosted(ACTIVITY_HUB_SCENE)
	await _settle(12)
	_check(_find_card(_hosted_screen(), "step1") != null, "SESSION 1: four-activity hub is shown")
	await _shot("02_activity_hub")


func _step_hub() -> void:
	var hub: Control = _hosted_screen()
	_check(_press_card(hub, "step1"), "HUB: LEARN pressed")
	await _wait_for_hosted(WORD_CORNER_SCENE)
	await _settle(16)
	_check(_hosted_path() == WORD_CORNER_SCENE,
		"HUB -> LEARN opens WordCornerActivity.tscn (%s)" % _hosted_path().get_file())
	var lesson: Control = _hosted_screen()
	if lesson == null:
		_check(false, "WORD CORNER: lesson screen exists")
		return
	var title: Label = lesson.find_child("PlayerTitle", true, false) as Label
	_check(title != null and title.text == "%s's Word Corner" % PLAYER_NAME,
		"WORD CORNER: title uses the saved player name (got '%s')" % [
			"null" if title == null else title.text])
	await _shot("03_word_corner_after_learn")
	await _crop_shot("06_guide_and_title", Rect2(16.0, 8.0, 850.0, 570.0))
	await _crop_shot("07_word_cards", Rect2(230.0, 345.0, 1030.0, 225.0))
	await _crop_shot("08_instruction_strip", Rect2(35.0, 562.0, 1210.0, 142.0))


func _step_word_corner() -> void:
	var lesson: Control = _hosted_screen()
	if lesson == null:
		_check(false, "WORD CORNER: screen still hosted before card taps")
		return
	for word: String in WORDS:
		var tap: Control = lesson.find_child("Tap_%s" % word, true, false) as Control
		if tap == null:
			_check(false, "WORD CORNER: card '%s' exists" % word)
			continue
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = true
		tap.gui_input.emit(event)
		await _settle(3)
		_check(lesson.get("selected_word") == word and lesson.get("last_spoken_word") == word,
			"WORD CORNER: '%s' card selected and pronounced" % word)
		var speaker: Button = lesson.find_child("Speak_%s" % word, true, false) as Button
		if speaker == null:
			_check(false, "WORD CORNER: speaker '%s' exists" % word)
			continue
		lesson.set("last_spoken_word", "")
		speaker.pressed.emit()
		await _settle(2)
		_check(lesson.get("last_spoken_word") == word,
			"WORD CORNER: '%s' speaker replays its word" % word)
		if word == "a":
			await _shot("04_word_corner_selected_a")
			await _crop_shot("09_selected_card_closeup", Rect2(230.0, 345.0, 450.0, 225.0))


func _step_home_return() -> void:
	_check(_press_named(_hosted_screen(), "HomeButton"), "WORD CORNER: HOME pressed")
	await _wait_for_hosted(ACTIVITY_HUB_SCENE)
	await _settle(14)
	_check(_hosted_path() == ACTIVITY_HUB_SCENE,
		"WORD CORNER HOME returns to the activity hub, not the village (%s)" % _hosted_path().get_file())
	_check(get_tree().current_scene.scene_file_path == VILLAGE_SCENE,
		"VILLAGE is still the live scene behind the hub")
	await _shot("05_activity_hub_after_home")


func _step_other_activities() -> void:
	for entry: Array in [["step2", "EXPLORE"], ["step3", "PRACTICE"], ["step4", "PLAY"]]:
		var key: String = str(entry[0])
		var label: String = str(entry[1])
		var hub: Control = _hosted_screen()
		_check(_press_card(hub, key), "%s: button pressed" % label)
		await _settle(8)
		var screen: Control = _hosted_screen()
		_check(screen != null and str(screen.get("_view")) == key,
			"%s: opens its own activity (view %s)" % [label, str(screen.get("_view")) if screen != null else "null"])
		var back: Button = null
		for button: Button in _buttons(screen):
			if button.name == "BackToHub":
				back = button
				break
		_check(back != null, "%s: BACK control exists" % label)
		if back != null:
			back.pressed.emit()
			await _settle(8)
			_check(_hosted_path() == ACTIVITY_HUB_SCENE, "%s: BACK returns to the hub" % label)


# -----------------------------------------------------------------------------
# Helpers
# -----------------------------------------------------------------------------

func _wait_for_current_scene(path: String) -> void:
	for frame: int in 1200:
		var current: Node = get_tree().current_scene
		if current != null and current.scene_file_path == path:
			return
		await get_tree().process_frame
	_check(false, "timed out waiting for scene %s" % path.get_file())


func _wait_for_hosted(path: String) -> void:
	for frame: int in 1200:
		if _hosted_path() == path:
			return
		await get_tree().process_frame
	_check(false, "timed out waiting for hosted screen %s" % path.get_file())


func _overlay() -> ActivityOverlay3D:
	var current: Node = get_tree().current_scene
	if current == null:
		return null
	return current.find_child("ActivityOverlay", true, false) as ActivityOverlay3D


func _hosted_path() -> String:
	var overlay: ActivityOverlay3D = _overlay()
	return "" if overlay == null else overlay.hosted_screen()


func _hosted_screen() -> Control:
	var overlay: ActivityOverlay3D = _overlay()
	if overlay == null:
		return null
	return overlay.get("_screen") as Control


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


func _press_named(node: Node, name_text: String) -> bool:
	var target: Node = _find_named(node, name_text)
	if target is Button:
		(target as Button).pressed.emit()
		return true
	_check(false, "control '%s' not found" % name_text)
	return false


func _find_card(node: Node, key: String) -> Control:
	var card: Control = node.find_child("Card_%s" % key, true, false) as Control
	return card


func _press_card(node: Node, key: String) -> bool:
	var card: Control = _find_card(node, key)
	if card == null:
		_check(false, "card '%s' missing from hub" % key)
		return false
	for child: Node in card.get_children():
		if child is Button:
			(child as Button).pressed.emit()
			return true
	_check(false, "card '%s' has no tap target" % key)
	return false


func _buttons(node: Node) -> Array[Button]:
	var out: Array[Button] = []
	if node == null:
		return out
	for child: Node in node.get_children():
		if child is Button:
			out.append(child as Button)
		out.append_array(_buttons(child))
	return out


func _settle(frames: int) -> void:
	for frame: int in frames:
		await get_tree().process_frame


func _shot(tag: String) -> void:
	# process_frame always fires, even in headless mode where frame_post_draw may never
	# arrive. A headless image is empty, so it is simply skipped there; screenshot runs
	# are windowed and get the real framebuffer.
	await get_tree().process_frame
	var image: Image = get_tree().root.get_texture().get_image()
	if image == null or image.get_width() < 2 or image.get_height() < 2:
		return
	var path: String = "%s/%s_%dx%d.png" % [
		_out_dir, tag, image.get_width(), image.get_height()]
	if image.save_png(path) == OK:
		_shots += 1
		print("CAPTURE OK   %s" % path)
	else:
		_check(false, "could not save %s" % path)


func _crop_shot(tag: String, crop: Rect2) -> void:
	if OS.get_cmdline_args().has("--headless"):
		return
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
