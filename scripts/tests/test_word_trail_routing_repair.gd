extends Node
## Regression test for the Word Trail hub dedicated-screen routes that were
## missing their early return in `_open_step`:
##   * CHURCH step4 -> ChurchKindnessPlay
##   * SARI-SARI STORE step1 -> SariSariWordCards
## Without the return, execution fell through into `_begin_step` + generic
## `_render()` after the dedicated navigation had already been requested.
##
## Drives the real ActivityOverlay3D (the same object VillageWorld creates):
## open a location hub, press the step card, assert synchronously that the hub
## did not fall through to generic rendering, then assert the dedicated screen
## hosts and that its back control returns to the Word Trail hub.
##
## Run:
##   Godot --headless --path C:\Maglambing-Word-Quest --quit-after 3600 \
##       scenes/tests/test_word_trail_routing_repair_harness.tscn \
##       -- --test-save-dir=user://__test_saves__/routing_repair/local

const WORD_TRAIL: String = "res://scenes/ui/WordTrailSession.tscn"
const CHURCH_PLAY: String = "res://scenes/ui/ChurchKindnessPlay.tscn"
const SARI_LEARN: String = "res://scenes/ui/SariSariWordCards.tscn"

var _failures: int = 0
var _save: TestSaveGuard = null
var _overlay: ActivityOverlay3D = null


func _ready() -> void:
	_save = TestSaveGuard.new("test_word_trail_routing_repair")
	get_tree().current_scene = null
	GameState.reset_progress()
	GameState.set_profile("TEST_PLAYER_ONLY", "boy")
	for location_id: String in ["church", "sari_sari_store"]:
		if not GameState.unlocked_locations.has(location_id):
			GameState.unlocked_locations.append(location_id)
	await get_tree().process_frame

	# Navigation is NOT suppressed on the dedicated screens: the overlay is the
	# SceneRouter return host, so their back controls swap hosted screens here
	# instead of changing the real scene.
	_overlay = ActivityOverlay3D.new()
	_overlay.name = "ActivityOverlay"
	get_tree().root.add_child(_overlay)

	await _run_route("church", "step4", CHURCH_PLAY, "_on_back_pressed")
	await _run_route("sari_sari_store", "step1", SARI_LEARN, "_on_back_pressed")

	if not _save.finish():
		_failures += 1
	if _failures == 0:
		print("RESULT: PASS - Church step4 and Sari step1 open their dedicated screens without falling through to generic rendering, and return to the hub.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d routing repair error(s)." % _failures)
	get_tree().quit(1)


func _run_route(location_id: String, step_id: String, dedicated: String, back_method: String) -> void:
	_check(_overlay.open(location_id), "%s overlay opens its Word Trail hub" % location_id)
	await _wait_for_hosted(WORD_TRAIL)
	_check(_hosted_path() == WORD_TRAIL, "%s hub is hosted" % location_id)
	var hub: Control = _hosted_screen()
	_check(hub != null, "%s hub screen exists" % location_id)
	if hub == null:
		_overlay.close()
		await _settle(2)
		return
	_check(str(hub.get("_view")) == "hub", "%s hub starts on its hub view" % location_id)
	_check(_press_step_card(hub, step_id), "%s %s card pressed" % [location_id, step_id])
	# The dedicated navigation is deferred by the overlay; synchronously after
	# the press the hub must NOT have fallen through into generic rendering.
	_check(str(hub.get("_view")) == "hub",
		"%s %s does not fall through to generic step rendering (view='%s')" % [
			location_id, step_id, str(hub.get("_view"))])
	await _wait_for_hosted(dedicated)
	_check(_hosted_path() == dedicated,
		"%s %s opens its dedicated screen" % [location_id, step_id])
	var screen: Control = _hosted_screen()
	_check(screen != null and screen.scene_file_path == dedicated,
		"%s dedicated screen is the hosted control" % location_id)
	_check(_press_by_method(screen, back_method),
		"%s dedicated screen back control pressed" % location_id)
	await _wait_for_hosted(WORD_TRAIL)
	_check(_hosted_path() == WORD_TRAIL,
		"%s back control returns to the Word Trail hub" % location_id)
	_overlay.close()
	await _settle(2)
	_check(not SceneRouter.has_return_host(), "%s overlay hands navigation back on close" % location_id)


func _hosted_path() -> String:
	return "" if _overlay == null else _overlay.hosted_screen()


func _hosted_screen() -> Control:
	return _overlay.get("_screen") as Control


func _press_step_card(hub: Control, step_id: String) -> bool:
	var card: Control = hub.find_child("StepCard_%s" % step_id, true, false) as Control
	if card == null:
		return false
	for child: Node in card.get_children():
		if child is Button:
			(child as Button).pressed.emit()
			return true
	return false


func _press_by_method(screen: Control, method: String) -> bool:
	if screen == null:
		return false
	for child: Node in screen.find_children("*", "Button", true, false):
		var button: Button = child as Button
		if button == null or button.disabled or not button.is_visible_in_tree():
			continue
		for connection: Dictionary in button.pressed.get_connections():
			var callback: Callable = connection.get("callable", Callable()) as Callable
			if callback.is_valid() and callback.get_method() == method:
				button.pressed.emit()
				return true
	return false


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
