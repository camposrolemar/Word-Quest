extends Node
## Regression test for the production LEARN route from the Session 1 HOME hub.
##
## The bug was not in the hub callback: ActivityOverlay3D owns SceneRouter navigation while
## the hub is open, and WordCornerActivity.tscn was missing from HOSTED_SCREENS, so LEARN
## closed the overlay and dropped the player back in the village. This test drives the real
## overlay (the same object VillageWorld creates) and asserts the hosted screen after every
## relevant press.
##
## Run:
##   Godot --headless --path C:\Maglambing-Word-Quest --quit-after 1800 \
##       scenes/ui/test_learn_routing_harness.tscn

const HOME_SELECT: String = "res://scenes/ui/HomeActivitySelect.tscn"
const HUB: String = "res://scenes/ui/HomeWordCorner.tscn"
const LESSON: String = "res://scenes/ui/WordCornerActivity.tscn"
const PLAYER_NAME: String = "AWD"

var _failures: int = 0
var _save: TestSaveGuard = null
var _overlay: ActivityOverlay3D = null


func _ready() -> void:
	_save = TestSaveGuard.new("test_learn_routing")
	get_tree().current_scene = null
	GameState.reset_progress()
	GameState.set_profile(PLAYER_NAME, "boy")
	await get_tree().process_frame

	_overlay = ActivityOverlay3D.new()
	_overlay.name = "ActivityOverlay"
	get_tree().root.add_child(_overlay)
	_check(_overlay.open("home"), "overlay opens the Home door")
	await _settle(6)
	_check(_hosted_path() == HOME_SELECT, "Home door shows the Session 1 selection")

	_press_activity_choice()
	await _wait_for_hosted(HUB)
	_check(_hosted_path() == HUB, "ACTIVITY shows the four-card hub")

	_check(_press_card("step1"), "LEARN pressed")
	await _wait_for_hosted(LESSON)
	_check(_hosted_path() == LESSON, "LEARN opens WordCornerActivity.tscn, not the village")

	var lesson: Control = _hosted_screen()
	var title: Label = null
	if lesson != null:
		title = lesson.find_child("PlayerTitle", true, false) as Label
	_check(title != null and title.text == "%s's Word Corner" % PLAYER_NAME,
		"lesson title uses the saved player name (got '%s')" % [
			"null" if title == null else title.text])
	for word: String in ["the", "a", "to", "is", "it"]:
		_check(lesson != null and lesson.find_child("Card_%s" % word, true, false) != null,
			"lesson card '%s' exists" % word)
		_check(lesson != null and lesson.find_child("Speak_%s" % word, true, false) != null,
			"lesson speaker '%s' exists" % word)

	_check(_press_named(_hosted_screen(), "HomeButton"), "HOME pressed in Word Corner")
	await _wait_for_hosted(HUB)
	_check(_hosted_path() == HUB, "HOME returns to the activity hub")

	# EXPLORE, SIMULATE and PLAY are standalone hosted activities.
	for spec: Array in [
		["step2", "_open_word_corner_explore", "EXPLORE"],
		["step3", "_open_word_corner_simulate", "SIMULATE"],
		["step4", "_open_word_corner_play", "PLAY"],
	]:
		var card: Control = _hosted_screen().find_child(
			"Card_%s" % str(spec[0]), true, false) as Control
		var wired: bool = false
		if card != null:
			for child: Node in card.get_children():
				if child is Button:
					for connection: Dictionary in (child as Button).pressed.get_connections():
						var callback: Callable = connection.get("callable", Callable()) as Callable
						if callback.is_valid() and callback.get_method() == str(spec[1]):
							wired = true
		_check(wired, "%s is wired to its standalone activity" % str(spec[2]))

	_overlay.close()
	await _settle(2)
	_check(not SceneRouter.has_return_host(), "overlay hands navigation back on close")

	if not _save.finish():
		_failures += 1
	if _failures == 0:
		print("RESULT: PASS - LEARN opens Word Corner inside the production overlay and HOME returns to the hub.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d routing error(s)." % _failures)
	get_tree().quit(1)


func _hosted_path() -> String:
	return "" if _overlay == null else _overlay.hosted_screen()


func _hosted_screen() -> Control:
	return _overlay.get("_screen") as Control


func _press_activity_choice() -> void:
	var screen: Control = _hosted_screen()
	var card: Control = screen.find_child("ActivityCard", true, false) as Control
	if card == null:
		_check(false, "ACTIVITY card exists")
		return
	for child: Node in card.get_children():
		if child is Button:
			(child as Button).pressed.emit()
			return
	_check(false, "ACTIVITY card has a tap target")


func _press_card(key: String) -> bool:
	var card: Control = _hosted_screen().find_child("Card_%s" % key, true, false) as Control
	if card == null:
		return false
	for child: Node in card.get_children():
		if child is Button:
			(child as Button).pressed.emit()
			return true
	return false


func _press_named(node: Node, name_text: String) -> bool:
	var target: Node = _find_named(node, name_text)
	if target is Button:
		(target as Button).pressed.emit()
		return true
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


func _wait_for_hosted(path: String) -> void:
	for frame: int in 600:
		if _hosted_path() == path:
			return
		await get_tree().process_frame
	_check(false, "timed out waiting for %s" % path.get_file())


func _settle(frames: int) -> void:
	for frame: int in frames:
		await get_tree().process_frame


func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ok   %s" % message)
		return
	_failures += 1
	print("   FAIL %s" % message)
