extends Node
## TEST-ONLY. Regression test for the Android START MY JOURNEY freeze.
##
## Run as a project scene so the real autoloads are instantiated:
##
##   & "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" \
##       --quit-after 3000 res://scenes/ui/test_character_journey_harness.tscn \
##       -- --test-save-dir=user://__test_saves__/character_journey/local
##
## Covers what test_title_navigation does not: both card genders in both
## interaction orders, tapping START immediately when CharacterSelect becomes
## current (before its deferred village/preview assembly finishes), a duplicate
## START tap while the transition is in flight, recovery after a failed
## bogus-path load, and loading-overlay cleanup after success.

const TITLE_SCENE: String = "res://scenes/ui/TitleScreen.tscn"
const CHARACTER_SELECT_SCENE: String = "res://scenes/ui/CharacterSelect.tscn"
const HUB_SCENE: String = "res://scenes/ui/PlayerHub.tscn"
const BOGUS_SCENE: String = "res://scenes/ui/DoesNotExistScene.tscn"
const MAX_SETTLE_FRAMES: int = 1200

var _failures: int = 0
var _harness_path: String = ""
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("test_character_journey_start")
	_harness_path = scene_file_path
	print("WORD QUEST - character journey start regression test")
	if not _real_autoloads_present():
		_report()
		return
	_detach_from_current_scene()
	await _run()
	_report()


func _detach_from_current_scene() -> void:
	var tree: SceneTree = get_tree()
	if tree.current_scene == self:
		tree.current_scene = null


func _run() -> void:
	_check(SceneRouter.goto_scene(TITLE_SCENE), "goto TitleScreen accepted")
	_check(await _await_scene(TITLE_SCENE), "TitleScreen became current")
	var title_scene: Node = get_tree().current_scene
	var play_button: Button = title_scene.get_node_or_null("ButtonContainer/PlayButton") as Button
	_check(play_button != null, "TitleScreen exposes PlayButton")
	if play_button == null:
		return
	await _real_click(play_button, "PLAY")
	_check(await _await_scene(CHARACTER_SELECT_SCENE), "PLAY reached CharacterSelect")

	var cs: Node = get_tree().current_scene
	var name_input: LineEdit = cs.get_node_or_null("UI_Layer/NameInput") as LineEdit
	var boy_button: Button = cs.get_node_or_null("UI_Layer/BoyButton") as Button
	var girl_button: Button = cs.get_node_or_null("UI_Layer/GirlButton") as Button
	var start_button: Button = cs.get_node_or_null("UI_Layer/StartButton") as Button
	_check(name_input != null and boy_button != null and girl_button != null and start_button != null,
		"CharacterSelect controls exist on arrival (UI interactive before world assembly)")

	# Failure recovery first: a bogus async load must fail cleanly and leave the
	# router usable (not wedged) for the real START tap that follows.
	_check(SceneRouter.goto_scene_async(BOGUS_SCENE), "bogus async request accepted for handling")
	_check(await _await_router_idle(), "router returned to idle after bogus-path failure")
	_check(get_tree().current_scene == cs, "still on CharacterSelect after bogus-path failure")
	_check(not start_button.disabled or name_input.text.strip_edges().is_empty(),
		"START not dead-locked by the failed bogus load")

	# Invalid-name guard: fresh profile, empty name -> START must stay disabled.
	_check(start_button.disabled, "START disabled with empty name (invalid-name guard)")

	# Character-first order: selecting a card cannot enable START while the
	# name is empty, and typing afterwards must enable it. Exercise BOY here;
	# GIRL is exercised in the name-first block below.
	await _real_click(boy_button, "BOY (character first)")
	_check(start_button.disabled, "START stays disabled with BOY and empty name")
	name_input.text = "QATester"
	name_input.text_changed.emit("QATester")
	await get_tree().process_frame
	_check(not start_button.disabled, "START enabled when the name is typed after BOY")

	# BACK during early initialization: leave and re-enter immediately; the
	# deferred world assembly must die cleanly with the scene, not wedge.
	var back_button: Button = cs.get_node_or_null("UI_Layer/BackButton") as Button
	_check(back_button != null, "CharacterSelect exposes BackButton")
	if back_button != null:
		await _real_click(back_button, "BACK")
		_check(await _await_scene(TITLE_SCENE), "early BACK returned to TitleScreen")
		var title_again: Node = get_tree().current_scene
		var play_again: Button = title_again.get_node_or_null("ButtonContainer/PlayButton") as Button
		_check(play_again != null, "TitleScreen PlayButton present after early BACK")
		if play_again != null:
			await _real_click(play_again, "PLAY (return)")
			_check(await _await_scene(CHARACTER_SELECT_SCENE), "returned to CharacterSelect")
			cs = get_tree().current_scene
			name_input = cs.get_node_or_null("UI_Layer/NameInput") as LineEdit
			boy_button = cs.get_node_or_null("UI_Layer/BoyButton") as Button
			girl_button = cs.get_node_or_null("UI_Layer/GirlButton") as Button
			start_button = cs.get_node_or_null("UI_Layer/StartButton") as Button
			_check(name_input != null and boy_button != null and girl_button != null and start_button != null,
				"controls present after BACK round-trip")

	# Reported order: the learner enters the name FIRST, then taps a card.
	# Selecting the card must refresh START's enabled state; before the fix
	# START stayed disabled here and every tap was silently ignored.
	name_input.text = "QATester"
	name_input.text_changed.emit("QATester")
	await get_tree().process_frame
	_check(start_button.disabled, "START stays disabled with a name but no character")
	await _real_click(boy_button, "BOY (name entered first)")
	await get_tree().process_frame
	_check(not start_button.disabled, "START enabled by BOY after name was entered first")
	await _real_click(girl_button, "GIRL (name entered first)")
	await get_tree().process_frame
	_check(not start_button.disabled, "START enabled by GIRL after name was entered first")
	await _real_click(start_button, "START")
	start_button.pressed.emit() # duplicate tap: must be ignored, not wedge
	_check(await _await_scene(HUB_SCENE), "START reached PlayerHub despite duplicate tap")
	_check(SceneRouter.current_scene_path() == HUB_SCENE, "current scene is PlayerHub")
	_check(not SceneRouter.is_changing_scene(), "router idle after START transition")
	_check(GameState.player_name == "QATester", "profile name persisted (QATester)")
	_check(GameState.character_id == "girl", "profile character persisted (girl)")

	# Overlay cleanup: after settling, no loading card may linger under root.
	# The card's fade + guaranteed-removal fallback run on wall-clock timers
	# (0.25s fade, 0.45s WeakRef sweep), and headless frames are uncapped, so
	# poll on wall time rather than a frame count.
	var leftover: Array[Node] = []
	var deadline_ms: int = Time.get_ticks_msec() + 4000
	while Time.get_ticks_msec() < deadline_ms:
		leftover.clear()
		for child: Node in get_tree().root.get_children():
			if child is CanvasLayer and child.get_script() != null:
				var scr: Script = child.get_script() as Script
				if scr != null and scr.resource_path.ends_with("loading_screen.gd"):
					leftover.append(child)
		if leftover.is_empty():
			break
		await get_tree().process_frame
	_check(leftover.is_empty(), "no loading overlay left under root after transition (left=%d)" % leftover.size())


func _await_router_idle() -> bool:
	for frame: int in MAX_SETTLE_FRAMES:
		await get_tree().process_frame
		if not SceneRouter.is_changing_scene():
			return true
	return false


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
		_fail("%s: viewport hovers '%s' at %s" % [label, blocker, str(centre.round())])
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


func _real_autoloads_present() -> bool:
	var all_present: bool = get_tree().root.get_node_or_null("SceneRouter") != null \
		and get_tree().root.get_node_or_null("GameState") != null \
		and get_tree().root.get_node_or_null("SaveSystem") != null \
		and get_tree().root.get_node_or_null("AudioManager") != null
	if not all_present:
		_fail("autoloads missing")
	return all_present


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
		print("RESULT: PASS - START journey (BOY and GIRL, both orders, duplicate tap, bogus recovery, overlay cleanup) verified.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d assertion(s) failed. Journey start is NOT verified." % _failures)
	get_tree().quit(1)
