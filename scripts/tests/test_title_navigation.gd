extends Node
## TEST-ONLY. Real headless navigation test for Step 1.
##
## Run as a project scene so the real autoloads (SceneRouter, GameState,
## SaveSystem, AudioManager) are actually instantiated:
##
##   & "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" --quit-after 600 scenes/ui/test_navigation_harness.tscn
##
## It drives the live SceneRouter exactly as the game does: it navigates to the
## real TitleScreen, presses the real PLAY button, waits for the deferred scene
## change to settle, and asserts SceneRouter.current_scene_path() equals
## res://scenes/ui/CharacterSelect.tscn. It then presses the real BACK button
## on that freshly loaded scene and asserts the path returns to
## res://scenes/ui/TitleScreen.tscn.
##
## It re-parents itself under /root in _ready(). SceneRouter frees the previous
## current_scene on every transition, so a test node living inside the harness
## scene would be destroyed by its own first navigation and lose its tree.
##
## Delete scenes/ui/test_navigation_harness.tscn together with this file once
## Step 2 provides a real entry-point screen.

const TITLE_SCENE: String = "res://scenes/ui/TitleScreen.tscn"
const CHARACTER_SELECT_SCENE: String = "res://scenes/ui/CharacterSelect.tscn"
const MAX_SETTLE_FRAMES: int = 240

var _failures: int = 0
var _harness_path: String = ""


func _ready() -> void:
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
	print("-- Triggering PLAY --")
	play_button.pressed.emit()
	_check(await _await_scene(CHARACTER_SELECT_SCENE), "PLAY: TitleScreen -> CharacterSelect transition completed")
	_check(
		SceneRouter.current_scene_path() == CHARACTER_SELECT_SCENE,
		"PLAY: current_scene_path() == '%s' (got '%s')" % [CHARACTER_SELECT_SCENE, SceneRouter.current_scene_path()]
	)

	# --- BACK ---------------------------------------------------------------
	var character_scene: Node = get_tree().current_scene
	if character_scene == null:
		_fail("get_tree().current_scene was null after PLAY")
		return
	_check(character_scene.scene_file_path == CHARACTER_SELECT_SCENE, "CharacterSelect is the live scene instance")
	var back_button: Button = character_scene.get_node_or_null("BackButton") as Button
	_check(back_button != null, "CharacterSelect exposes BackButton")
	if back_button == null:
		return
	print("")
	print("-- Triggering BACK --")
	back_button.pressed.emit()
	_check(await _await_scene(TITLE_SCENE), "BACK: CharacterSelect -> TitleScreen transition completed")
	_check(
		SceneRouter.current_scene_path() == TITLE_SCENE,
		"BACK: current_scene_path() == '%s' (got '%s')" % [TITLE_SCENE, SceneRouter.current_scene_path()]
	)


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
	print("")
	if _failures == 0:
		print("RESULT: PASS - PLAY and BACK both observed reaching their expected scene paths.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d assertion(s) failed. Navigation is NOT verified." % _failures)
	get_tree().quit(1)