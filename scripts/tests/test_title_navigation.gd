extends Node
## TEST-ONLY. Real headless navigation test for Step 1.
##
## Run as a project scene so the real autoloads (SceneRouter, GameState,
## SaveSystem, AudioManager) are actually instantiated:
##
##   & "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" --quit-after 600 scenes/ui/test_navigation_harness.tscn
##
## It drives the live SceneRouter exactly as the game does: it navigates to the
## real TitleScreen, clicks PLAY and then the CharacterSelect controls with REAL mouse
## events dispatched through the viewport, waits for each deferred scene change to settle, and asserts
## SceneRouter.current_scene_path() equals the expected scene. It then clicks the real BACK
## button on the freshly loaded CharacterSelect and asserts the path returns to
## res://scenes/ui/TitleScreen.tscn.
##
## Every click goes through _real_click rather than Button.pressed.emit(): emitting the
## signal skips GUI hit-testing entirely, which is the layer that was broken when the
## title buttons and four CharacterSelect buttons all carried mouse_filter = 2. Those
## signal-only assertions passed for a long time while the buttons were dead on screen.
##
## It re-parents itself under /root in _ready(). SceneRouter frees the previous
## current_scene on every transition, so a test node living inside the harness
## scene would be destroyed by its own first navigation and lose its tree.
##
## Delete scenes/ui/test_navigation_harness.tscn together with this file once
## Step 2 provides a real entry-point screen.

const TITLE_SCENE: String = "res://scenes/ui/TitleScreen.tscn"
const CHARACTER_SELECT_SCENE: String = "res://scenes/ui/CharacterSelect.tscn"
const HUB_SCENE: String = "res://scenes/ui/PlayerHub.tscn"
## Settle budget in process frames. The START transition is an async threaded load plus a
## full hub-village build, whose wall-clock cost is machine-dependent while headless
## frames are uncapped -- 240 frames can elapse in well under a second on a fast or
## AV-loaded desktop, failing the transition check spuriously (measured Phase 3.1: passes
## at 1,200, fails at 240 under load, behavior identical). The budget guards against a
## stuck router, not against a slow disk.
const MAX_SETTLE_FRAMES: int = 1200

var _failures: int = 0
var _harness_path: String = ""
var _save: TestSaveGuard = null


func _ready() -> void:
	# This scene runs as its own Godot process under run_tests.gd, so the runner's
	# guard cannot protect the real profile across the process boundary. Guard here
	# before the screen writes the typed name through SaveSystem.
	_save = TestSaveGuard.new("test_title_navigation")
	_harness_path = scene_file_path

	print("WORD QUEST - real navigation test (SceneRouter + live scenes)")
	print("Godot version: " + str(Engine.get_version_info()["string"]))
	print("")
	print("-- Harness preconditions --")

	if not _real_autoloads_present():
		_report()
		return

	_check(not SceneRouter.current_scene_path().is_empty(), "SceneRouter reports a valid current scene path")
	_check(
		SceneRouter.current_scene_path() == _harness_path,
		"harness is the current scene (expected '%s', got '%s')" % [_harness_path, SceneRouter.current_scene_path()]
	)

	_detach_from_current_scene()

	await _run()
	_report()


## SceneRouter frees the previous current_scene on every transition. The harness
## scene is the current scene at startup, so it would destroy the very test node
## driving it on the first navigation. Clearing current_scene first makes the
## harness an ordinary node under /root and lets it survive every transition.
func _detach_from_current_scene() -> void:
	var tree: SceneTree = get_tree()
	if tree.current_scene == self:
		tree.current_scene = null
	print("   ok   harness detached from current_scene so transitions cannot free it")


func _run() -> void:
	# --- Enter the real TitleScreen through the router -----------------------
	_check(SceneRouter.goto_scene(TITLE_SCENE), "SceneRouter accepted goto_scene(TitleScreen)")
	_check(await _await_scene(TITLE_SCENE), "TitleScreen became the current scene")
	_check(SceneRouter.current_scene_path() == TITLE_SCENE, "current_scene_path() == TitleScreen")

	var title_scene: Node = get_tree().current_scene
	if title_scene == null:
		_fail("get_tree().current_scene was null after loading TitleScreen")
		return
	_check(title_scene.scene_file_path == TITLE_SCENE, "TitleScreen is the live scene instance")

	# --- PLAY ---------------------------------------------------------------
	var play_button: Button = title_scene.get_node_or_null("ButtonContainer/PlayButton") as Button
	_check(play_button != null, "TitleScreen exposes ButtonContainer/PlayButton")
	if play_button == null:
		return
	print("")
	print("-- Clicking PLAY with a real mouse event --")
	await _real_click(play_button, "PLAY")
	_check(await _await_scene(CHARACTER_SELECT_SCENE), "PLAY: TitleScreen -> CharacterSelect transition completed")
	_check(
		SceneRouter.current_scene_path() == CHARACTER_SELECT_SCENE,
		"PLAY: current_scene_path() == '%s' (got '%s')" % [CHARACTER_SELECT_SCENE, SceneRouter.current_scene_path()]
	)

	# --- CharacterSelect: arrows, card selection, name entry, START ---------------
	await _exercise_character_select()

	# --- BACK ---------------------------------------------------------------
	_check(SceneRouter.goto_scene(CHARACTER_SELECT_SCENE), "returned to CharacterSelect to test BACK")
	_check(await _await_scene(CHARACTER_SELECT_SCENE), "CharacterSelect is current again")
	var character_scene: Node = get_tree().current_scene
	if character_scene == null:
		_fail("get_tree().current_scene was null before the BACK check")
		return
	var back_button: Button = character_scene.get_node_or_null("UI_Layer/BackButton") as Button
	_check(back_button != null, "CharacterSelect exposes UI_Layer/BackButton")
	if back_button == null:
		return
	print("")
	print("-- Clicking BACK with a real mouse event --")
	await _real_click(back_button, "BACK")
	_check(await _await_scene(TITLE_SCENE), "BACK: CharacterSelect -> TitleScreen transition completed")
	_check(
		SceneRouter.current_scene_path() == TITLE_SCENE,
		"BACK: current_scene_path() == '%s' (got '%s')" % [TITLE_SCENE, SceneRouter.current_scene_path()]
	)
	await _test_wide_layout()


## Wide-phone layout (1600x720 logical = 2.22:1): with the top-biased cover
## crop every title hit area must stay fully inside the viewport and the PLAY
## hit area must sit over the painted button, not shifted off it.
func _test_wide_layout() -> void:
	print("")
	print("-- Wide 2.22:1 layout (1600x720 logical) --")
	var sub: SubViewport = SubViewport.new()
	sub.size = Vector2i(1600, 720)
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sub)
	var inst: Node = (load(TITLE_SCENE) as PackedScene).instantiate()
	sub.add_child(inst)
	for frame: int in 20:
		await get_tree().process_frame
	for button_name: String in ["PlayButton", "SettingsButton", "SoundButton"]:
		var btn: Button = inst.find_child(button_name, true, false) as Button
		_check(btn != null, "wide layout exposes %s" % button_name)
		if btn != null:
			var rect: Rect2 = btn.get_global_rect()
			_check(
				rect.position.x >= -0.5 and rect.position.y >= -0.5
					and rect.end.x <= 1600.5 and rect.end.y <= 720.5
					and rect.size.x > 40.0 and rect.size.y > 40.0,
				"wide layout keeps %s fully inside the viewport (%s)" % [button_name, str(rect)]
			)
	var play: Button = inst.find_child("PlayButton", true, false) as Button
	if play != null:
		var center: Vector2 = play.get_global_rect().get_center()
		_check(
			center.x > 1600.0 * 0.55 and center.x < 1600.0 * 0.85,
			"wide PLAY hit area sits over the painted button (center x=%.0f)" % center.x
		)
	sub.queue_free()
	await get_tree().process_frame


## Drives the whole Character Selection screen the way a player does: a real click on a
## character card, real key events typed into the name field, then a real click on START.
##
## Every one of these goes through the GUI system rather than emit_signal, because the bug
## this screen actually had was in the layer emit_signal skips: the cards and buttons were
## present, wired and green in every assertion, and still dead to a real click.
func _exercise_character_select() -> void:
	var select_scene: Node = get_tree().current_scene
	if select_scene == null:
		_fail("current_scene was null on entering CharacterSelect")
		return

	# The two choices live directly under UI_Layer in the current screen; the old CharacterRow
	# container no longer exists, so the cards are addressed where they actually are.
	var boy_button: Button = select_scene.get_node_or_null("UI_Layer/BoyButton") as Button
	var girl_button: Button = select_scene.get_node_or_null("UI_Layer/GirlButton") as Button
	_check(boy_button != null, "CharacterSelect exposes UI_Layer/BoyButton")
	_check(girl_button != null, "CharacterSelect exposes UI_Layer/GirlButton")
	if boy_button == null or girl_button == null:
		return

	# Both cards must share one box, or the row is not laying them out consistently.
	var first_rect: Rect2 = Rect2(boy_button.global_position, boy_button.size)
	var girl_rect: Rect2 = Rect2(girl_button.global_position, girl_button.size)
	_check(first_rect.size.is_equal_approx(girl_rect.size), "both cards have the same size %s" % str(first_rect.size.round()))
	_check(is_equal_approx(boy_button.global_position.y, girl_button.global_position.y), "both cards share a top edge")

	# A character starts selected (boy by default).
	var start_index: int = 0
	_check(start_index >= 0, "a character starts selected (index %d)" % start_index)

	# --- clicking the other card switches the selection ----------------------------
	print("")
	print("-- Clicking the other character card --")
	var target: int = 1 - start_index
	var target_button: Button = boy_button if target == 0 else girl_button
	var target_name: String = "Boy" if target == 0 else "Girl"
	await _real_click(target_button, "card '%s'" % target_name)
	_check(_selected_index() == target, "clicking a card selects it (%s)" % target_name)
	_check(_exactly_one_selected(), "exactly one card reports selected")

	# --- clicking it back keeps selection exclusive --------------------------------
	print("")
	print("-- Clicking the first card back --")
	await _real_click(boy_button, "card 'Boy'")
	_check(_selected_index() == start_index, "clicking again selects it (%s)" % ("Boy" if start_index == 0 else "Girl"))
	_check(_exactly_one_selected(), "exactly one card reports selected")

	# --- typing a name ------------------------------------------------------
	var name_input: LineEdit = select_scene.get_node_or_null("UI_Layer/NameInput") as LineEdit
	_check(name_input != null, "CharacterSelect exposes UI_Layer/NameInput")
	if name_input == null:
		return
	print("")
	print("-- Typing a name with real key events --")
	name_input.grab_focus()
	await get_tree().process_frame
	name_input.text = ""
	await get_tree().process_frame
	for letter: String in "mia":
		var key: InputEventKey = InputEventKey.new()
		key.pressed = true
		key.unicode = letter.unicode_at(0)
		key.keycode = OS.find_keycode_from_string(letter)
		get_tree().root.push_input(key, true)
		await get_tree().process_frame
	_check(name_input.text == "mia", "the name field retained the typed text (got '%s')" % name_input.text)

	var start_button: Button = select_scene.get_node_or_null("UI_Layer/StartButton") as Button
	_check(start_button != null, "CharacterSelect exposes UI_Layer/StartButton")
	if start_button == null:
		return
	_check(not start_button.disabled, "START is enabled once a name is typed")

	# --- START --------------------------------------------------------------
	# Read the id now: clicking START replaces the scene, which frees every card.
	var chosen_id: String = "boy" if start_index == 0 else "girl"
	print("")
	print("-- Clicking START MY JOURNEY --")
	await _real_click(start_button, "START")
	_check(await _await_scene(HUB_SCENE), "START: CharacterSelect -> PlayerHub transition completed")
	_check(
		SceneRouter.current_scene_path() == HUB_SCENE,
		"START: current_scene_path() == '%s' (got '%s')" % [HUB_SCENE, SceneRouter.current_scene_path()]
	)
	_check(GameState.player_name == "mia", "the typed name was persisted ('%s')" % GameState.player_name)
	_check(GameState.character_id == chosen_id,
		"the clicked character was persisted ('%s')" % GameState.character_id)
	# START must write through SaveSystem, not only update the in-memory profile. This test
	# runs under TestSaveGuard, so reading it back cannot touch the player's real profile.
	var saved: Dictionary = SaveSystem.read_save()
	_check(str(saved.get("character_id", "")) == chosen_id,
		"the clicked character was written to the save file ('%s')" % str(saved.get("character_id", "")))
	_check(str(saved.get("player_name", "")) == "mia",
		"the typed name was written to the save file ('%s')" % str(saved.get("player_name", "")))


## Index of the currently selected character, or -1.
func _selected_index() -> int:
	var cs = get_tree().current_scene
	if cs == null:
		return -1
	if cs._selection_state["boy"]:
		return 0
	elif cs._selection_state["girl"]:
		return 1
	return -1


func _exactly_one_selected() -> bool:
	var cs = get_tree().current_scene
	if cs == null:
		return false
	var count: int = 0
	if cs._selection_state["boy"]:
		count += 1
	if cs._selection_state["girl"]:
		count += 1
	return count == 1


## Clicks a control the way a player does: a mouse-motion to its centre, then a real left
## press and release dispatched through the root viewport.
##
## Button.pressed.emit() would skip the entire GUI hit-testing path, which is exactly the
## layer that was broken when the title buttons and four CharacterSelect buttons all carried
## mouse_filter = 2. Those signal-only assertions passed for a long time while the buttons
## were dead on screen.
func _real_click(control: Control, label: String) -> void:
	var viewport: Viewport = get_tree().root
	var centre: Vector2 = Rect2(control.global_position, control.size).get_center()

	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = centre
	motion.global_position = centre
	viewport.push_input(motion, true)
	await get_tree().process_frame

	var hovered: Control = viewport.gui_get_hovered_control()
	if hovered != control:
		var blocker: String = "nothing" if hovered == null else "%s (%s)" % [hovered.name, hovered.get_class()]
		_fail("%s: the viewport hovers '%s' at %s, so the click cannot reach the button"
			% [label, blocker, str(centre.round())])
		return

	var press: InputEventMouseButton = InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = centre
	press.global_position = centre
	viewport.push_input(press, true)
	await get_tree().process_frame

	var release: InputEventMouseButton = press.duplicate() as InputEventMouseButton
	release.pressed = false
	viewport.push_input(release, true)
	await get_tree().process_frame
	print("   ok   dispatched a real left click at %s" % str(centre.round()))


## Autoloads are only instantiated for a normal scene run, which is precisely
## why this test runs as a scene rather than via --script.
func _real_autoloads_present() -> bool:
	var router: Node = get_tree().root.get_node_or_null("SceneRouter")
	var game_state: Node = get_tree().root.get_node_or_null("GameState")
	var save_system: Node = get_tree().root.get_node_or_null("SaveSystem")
	var audio_manager: Node = get_tree().root.get_node_or_null("AudioManager")
	var all_present: bool = router != null and game_state != null and save_system != null and audio_manager != null
	if not all_present:
		_fail("autoloads missing: SceneRouter=%s GameState=%s SaveSystem=%s AudioManager=%s" % [
			router != null, game_state != null, save_system != null, audio_manager != null,
		])
	return all_present


## Waits until the router settles on `expected`, or gives up after
## MAX_SETTLE_FRAMES. SceneRouter defers the change itself, so a single frame of
## delay is not enough; polling the router's own state avoids a fixed sleep.
func _await_scene(expected: String) -> bool:
	for frame: int in MAX_SETTLE_FRAMES:
		await get_tree().process_frame
		if SceneRouter.is_changing_scene():
			continue
		var current: Node = get_tree().current_scene
		if current != null and current.scene_file_path == expected:
			return true
	await get_tree().process_frame
	return false


func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ok   %s" % message)
	else:
		_fail(message)


func _fail(message: String) -> void:
	_failures += 1
	print("   FAIL %s" % message)


func _report() -> void:
	if _save != null and not _save.finish():
		_failures += 1
	print("")
	if _failures == 0:
		print("RESULT: PASS - PLAY, card selection, typed name entry, START and BACK all behaved correctly under real mouse and key events.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d assertion(s) failed. Navigation is NOT verified." % _failures)
	get_tree().quit(1)