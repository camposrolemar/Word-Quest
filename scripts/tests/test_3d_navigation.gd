extends Node
## TEST-ONLY. Guards the 2D -> 3D navigation migration.
##
## Production flow is TitleScreen -> CharacterSelect -> PlayerHub -> VillageWorld (3D) ->
## ActivityOverlay3D -> results -> back to VillageWorld (3D). The legacy 2D map
## (`res://scenes/ui/VillageMap.tscn`) is still shipped while it is re-audited, so a screen
## that quietly kept pointing at it would navigate into a scene the production flow never
## visits -- and it would look fine until someone played all the way through.
##
## This test covers both halves:
##   * DECLARED TARGETS. Every production screen that owns a "BACK TO MAP" destination
##     declares `MAP_SCENE` as the 3D village, and no script outside the test/tool folders
##     refers to the legacy 2D map.
##   * RUNTIME BEHAVIOUR. The production overlay is driven for real: BACK TO VILLAGE,
##     BACK TO MAP, PLAY AGAIN -> BACK TO MAP, and NEXT MISSION, and then Settings, My
##     Progress and In Progress each have their BACK TO MAP clicked and must land on
##     VillageWorld.tscn.
##
## Run:
##   Godot --headless --path C:\Maglambing-Word-Quest --quit-after 3000 \
##     scenes/ui/test_3d_navigation_harness.tscn
##
## The harness is detached from `current_scene` first, exactly as `test_title_navigation.gd`
## does, so a real scene change cannot free the test node driving it.

const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const LEGACY_MAP_SCENE: String = "res://scenes/ui/VillageMap.tscn"
const ACTIVITY_SCENE: String = "res://scenes/gameplay/ActivitySession.tscn"
const COMPLETE_SCENE: String = "res://scenes/ui/LevelComplete.tscn"
const PREVIEW_SCENE: String = "res://scenes/ui/LocationPreview.tscn"
const OVERLAY_SCRIPT: String = "res://scripts/gameplay/activity_overlay.gd"
const LEVEL_COMPLETE_SCRIPT := preload("res://scripts/ui/level_complete.gd")
const SESSION_PATH: String = "res://data/challenges/session_1_home.json"

## Every production script that declares a map destination. PlayerHub is included even
## though it was already correct, so a future edit cannot quietly point it back at 2D.
const MAP_SCENE_SCRIPTS: Array[String] = [
	"res://scripts/ui/player_hub.gd",
	"res://scripts/ui/activity_session.gd",
	"res://scripts/ui/level_complete.gd",
	"res://scripts/ui/location_preview.gd",
	"res://scripts/ui/in_progress_screen.gd",
	"res://scripts/ui/my_progress_screen.gd",
	"res://scripts/ui/settings_screen.gd",
]

## The three screens reachable from PlayerHub with no activity open. Their BACK TO MAP
## changes the scene for real, which is the path the migration actually had to fix.
const HUB_SCREENS: Array[Dictionary] = [
	{"label": "Settings", "scene": "res://scenes/ui/SettingsScreen.tscn"},
	{"label": "My Progress", "scene": "res://scenes/ui/MyProgressScreen.tscn"},
	{"label": "In Progress", "scene": "res://scenes/ui/InProgressScreen.tscn"},
]

## Folders whose references are allowed to point at the legacy map: this test, the legacy
## 2D flow test, and the screenshot tool that still renders it on request.
const NON_PRODUCTION_PREFIXES: Array[String] = [
	"res://scripts/tests/",
	"res://scripts/tools/",
]

const MAX_SETTLE_FRAMES: int = 600

var _failures: int = 0
## This test drives real progression (record_attempt autosaves), so it writes to a disposable
## save instead of the player's own profile.
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("test_3d_navigation")
	Engine.max_fps = 60
	await get_tree().process_frame

	# A mid-journey profile: Home played so LevelComplete can offer NEXT MISSION, and the
	# next location unlocked so that button is genuinely built.
	GameState.reset_progress()
	await get_tree().process_frame
	GameState.set_profile("Ana", "ana")
	GameState.record_attempt("home", 5, 5)
	GameState.active_session_id = ""
	LEVEL_COMPLETE_SCRIPT.last_result = {
		"location_id": "home",
		"correct": 5,
		"total": 5,
		"stars": 3,
		"journey_complete": false,
	}
	await get_tree().process_frame

	# SceneRouter frees the previous current_scene on every transition. Detaching keeps this
	# node alive through the real VillageWorld loads below.
	if get_tree().current_scene == self:
		get_tree().current_scene = null

	print("WORD QUEST - 3D navigation targets")
	print("Godot version: " + str(Engine.get_version_info()["string"]))

	_test_declared_targets()
	_test_no_production_legacy_reference()
	await _test_overlay_round_trip()
	await _test_hub_screens_land_on_the_world()
	_report()


# --- static: what the shipped screens declare ---------------------------------------

func _test_declared_targets() -> void:
	print("")
	print("== Declared map destinations ==")
	for path: String in MAP_SCENE_SCRIPTS:
		var script: Script = load(path) as Script
		if script == null:
			_fail("%s failed to load" % path.get_file())
			continue
		var constants: Dictionary = script.get_script_constant_map()
		if not constants.has("MAP_SCENE"):
			_fail("%s does not declare MAP_SCENE" % path.get_file())
			continue
		var declared: String = str(constants["MAP_SCENE"])
		_check(declared == VILLAGE_SCENE,
			"%s: MAP_SCENE is the 3D village (got '%s')" % [path.get_file(), declared])

	_check(ResourceLoader.exists(VILLAGE_SCENE),
		"the declared destination exists as a resource")
	var packed: Resource = load(VILLAGE_SCENE)
	_check(packed is PackedScene, "VillageWorld.tscn loads as a PackedScene")

	# Any destination that is not hosted closes the overlay instead of being swapped in, so
	# neither map scene may appear in HOSTED_SCREENS. The village is reached by closing.
	var overlay_script: Script = load(OVERLAY_SCRIPT) as Script
	var overlay_constants: Dictionary = overlay_script.get_script_constant_map()
	var hosted: Array = overlay_constants.get("HOSTED_SCREENS", []) as Array
	_check(not hosted.has(LEGACY_MAP_SCENE),
		"the legacy 2D map is not a hosted screen (it would keep the overlay open)")
	_check(not hosted.has(VILLAGE_SCENE),
		"the 3D village is not a hosted screen (it is reached by closing the overlay)")


## Scans the shipping scripts (not tests, not tools) for a hard-coded reference to the
## legacy 2D scene. A constant check alone would miss a screen that kept a local literal.
func _test_no_production_legacy_reference() -> void:
	print("")
	print("== No production reference to the legacy 2D map ==")
	var offenders: Array[String] = []
	_scan_dir("res://scripts", offenders)
	_check(offenders.is_empty(),
		"no shipping script references '%s' (%d found)" % [LEGACY_MAP_SCENE, offenders.size()])
	for offender: String in offenders:
		_fail(offender)


func _scan_dir(dir_path: String, offenders: Array[String]) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		_fail("could not open '%s'" % dir_path)
		return
	dir.list_dir_begin()
	var name: String = dir.get_next()
	while name != "":
		if name.begins_with("."):
			name = dir.get_next()
			continue
		var full: String = dir_path.path_join(name)
		if dir.current_is_dir():
			var skip: bool = false
			for prefix: String in NON_PRODUCTION_PREFIXES:
				if (full + "/").begins_with(prefix):
					skip = true
					break
			if not skip:
				_scan_dir(full, offenders)
		elif name.ends_with(".gd"):
			var skip_file: bool = false
			for prefix: String in NON_PRODUCTION_PREFIXES:
				if full.begins_with(prefix):
					skip_file = true
					break
			if not skip_file:
				var text: String = FileAccess.get_file_as_string(full)
				if text.contains(LEGACY_MAP_SCENE):
					offenders.append(full)
		name = dir.get_next()
	dir.list_dir_end()


# --- runtime: the production overlay's four ways out ---------------------------------

func _test_overlay_round_trip() -> void:
	print("")
	print("== Activity overlay round trip ==")
	var overlay: ActivityOverlay3D = ActivityOverlay3D.new()
	overlay.name = "TestActivityOverlay"
	add_child(overlay)
	await _frames(2)

	# A. Leave the content-pending screen from its own primary action. The old placeholder
	# header (and its QUIT) was replaced by the redesigned card's BACK TO VILLAGE button.
	if await _open_overlay(overlay):
		var leave: Button = _find_button(overlay, "BACK TO VILLAGE", true)
		_check(leave != null, "the content-pending screen offers BACK TO VILLAGE")
		if leave != null:
			leave.pressed.emit()
			await _frames(4)
			_check(not overlay.is_open(), "BACK TO VILLAGE closes the overlay and reveals the village")
			_check(not SceneRouter.has_return_host(), "BACK TO VILLAGE releases the router")
			_check(GameState.active_session_id == "", "BACK TO VILLAGE clears the session id")
			_check(_still_no_scene(), "BACK TO VILLAGE did not change the scene")

	# B. Play the session to completion for real, then take BACK TO MAP.
	if await _open_overlay(overlay):
		var attempts_before: int = GameState.attempts_for("home")
		var answered: int = await _answer_all_correctly(overlay)
		await _frames(3)
		_check(answered == 5, "all five Day 1 questions were answerable (got %d)" % answered)
		_check(overlay.is_open(), "the overlay stays open on the rewards screen")
		_check(overlay.hosted_screen() == COMPLETE_SCENE,
			"finishing hosts the rewards screen (got '%s')" % overlay.hosted_screen())
		_check(GameState.attempts_for("home") == attempts_before + 1,
			"finishing records exactly one attempt (got %d)" % GameState.attempts_for("home"))
		_check(_still_no_scene(), "finishing did not replace the 3D world")
		var back: Button = _find_button(overlay, "BACK TO MAP", true)
		_check(back != null, "the rewards screen offers BACK TO MAP")
		if back != null:
			back.pressed.emit()
			await _frames(4)
			_check(not overlay.is_open(), "the rewards screen's BACK TO MAP returns to the village")
			_check(not SceneRouter.has_return_host(), "the router is handed back to the village")
			_check(_still_no_scene(), "BACK TO MAP did not replace the 3D world")

	# C. PLAY AGAIN stays in the overlay, and the preview's BACK TO MAP closes it.
	if await _open_rewards(overlay):
		var again: Button = _find_button(overlay, "PLAY AGAIN", true)
		_check(again != null, "the rewards screen offers PLAY AGAIN")
		if again != null:
			again.pressed.emit()
			await _frames(4)
			_check(overlay.is_open(), "PLAY AGAIN keeps the overlay open")
			_check(overlay.hosted_screen() == PREVIEW_SCENE,
				"PLAY AGAIN hosts the location preview (got '%s')" % overlay.hosted_screen())
			_check(_still_no_scene(), "hosting the preview did not replace the 3D world")
			var preview_back: Button = _find_button(overlay, "BACK TO MAP", true)
			_check(preview_back != null, "the location preview offers BACK TO MAP")
			if preview_back != null:
				preview_back.pressed.emit()
				await _frames(4)
				_check(not overlay.is_open(), "the preview's BACK TO MAP returns to the village")
				_check(not SceneRouter.has_return_host(), "the router is released after the preview")

	# D. NEXT MISSION also returns to the village (the learner walks to the next marker).
	if await _open_rewards(overlay):
		var next: Button = _find_button(overlay, "NEXT MISSION", true)
		_check(next != null, "the rewards screen offers NEXT MISSION when another mission is open")
		if next != null:
			next.pressed.emit()
			await _frames(4)
			_check(not overlay.is_open(), "NEXT MISSION returns to the village")
			_check(not SceneRouter.has_return_host(), "the router is released after NEXT MISSION")
			_check(_still_no_scene(), "NEXT MISSION did not replace the 3D world")

	# Leave the router clean for the scene-change section.
	if SceneRouter.has_return_host():
		SceneRouter.clear_return_host(overlay)
	if overlay.is_open():
		overlay.close()
	await _frames(2)
	overlay.queue_free()
	await get_tree().process_frame
	GameState.active_session_id = ""


func _open_overlay(overlay: ActivityOverlay3D) -> bool:
	var opened: bool = overlay.open("home")
	_check(opened, "the production overlay opens the real activity")
	if not opened:
		return false
	await _frames(3)
	_check(overlay.hosted_screen() == ACTIVITY_SCENE,
		"it hosts the real ActivitySession (got '%s')" % overlay.hosted_screen())
	_check(SceneRouter.has_return_host(), "the router is redirected while the activity is open")
	_check(_still_no_scene(), "opening the activity did not change the scene")
	return overlay.is_open()


## Answers the five verified Day 1 items through the real CHECK and NEXT buttons. The answers
## come from the session data rather than a hardcoded list, so editing the content cannot make
## this test lie about which word was tapped.
func _answer_all_correctly(overlay: ActivityOverlay3D) -> int:
	var screen: Control = _hosted_screen(overlay)
	if screen == null:
		_fail("the overlay is hosting an activity screen to play")
		return 0
	var session: ChallengeSession = ChallengeSession.load_session(SESSION_PATH)
	if not session.is_valid():
		_fail("the Day 1 session file validates")
		return 0
	var answered: int = 0
	for item: Dictionary in session.items:
		var answer: String = str(item.get("correct_answer", ""))
		var card: Button = _find_answer_card(screen, answer)
		_check(card != null, "question %d offers its verified answer '%s'" % [answered + 1, answer])
		if card == null:
			return answered
		card.pressed.emit()
		await _frames(1)
		var check_button: Button = _find_button(screen, "CHECK", true)
		_check(check_button != null, "question %d shows CHECK" % (answered + 1))
		if check_button == null:
			return answered
		check_button.pressed.emit()
		await _frames(1)
		var next: Button = _find_button(screen, "NEXT", true)
		_check(next != null, "question %d shows NEXT after a correct answer" % (answered + 1))
		if next == null:
			return answered
		next.pressed.emit()
		await _frames(1)
		answered += 1
	return answered


## The Control the overlay is currently showing, or null.
func _hosted_screen(overlay: ActivityOverlay3D) -> Control:
	var wanted: String = overlay.hosted_screen()
	if wanted.is_empty():
		return null
	for child: Node in overlay.get_children():
		var screen: Control = child as Control
		if screen != null and screen.visible and screen.scene_file_path == wanted:
			return screen
	return null


## Scoped to the answer row: the footer controls are legitimately large buttons too, so matching
## by size or by "any large word" sweeps HINT and CHECK into the results.
func _find_answer_card(root: Node, answer: String) -> Button:
	for row: Node in _find_containers(root, "AnswerRow"):
		for child: Node in row.get_children():
			var card: Button = child as Button
			if card != null and card.text.strip_edges() == answer:
				return card
	return null


func _find_containers(root: Node, node_name: String) -> Array[Node]:
	var found: Array[Node] = []
	if root.name == node_name:
		found.append(root)
	for child: Node in root.get_children():
		found.append_array(_find_containers(child, node_name))
	return found


func _open_rewards(overlay: ActivityOverlay3D) -> bool:
	if not await _open_overlay(overlay):
		return false
	# ActivitySession._finish() navigates here through SceneRouter, which hands the request
	# to the overlay. Driving the router keeps the real handoff under test.
	_check(SceneRouter.goto_scene(COMPLETE_SCENE), "the finish handoff was accepted by the router")
	await _frames(4)
	if not overlay.is_open():
		_fail("the overlay closed instead of hosting the rewards screen")
		return false
	return true


# --- runtime: the three PlayerHub screens --------------------------------------------

func _test_hub_screens_land_on_the_world() -> void:
	print("")
	print("== Hub screens return to the 3D village ==")
	for entry: Dictionary in HUB_SCREENS:
		var label: String = str(entry["label"])
		var scene: String = str(entry["scene"])
		_check(SceneRouter.goto_scene(scene), "%s: the router accepted the screen" % label)
		_check(await _await_scene(scene), "%s became the current scene" % label)
		var screen: Node = get_tree().current_scene
		if screen == null:
			_fail("%s: current scene was null" % label)
			continue
		var back: Button = _find_button(screen, "BACK TO MAP", true)
		_check(back != null, "%s offers BACK TO MAP" % label)
		if back == null:
			continue
		back.pressed.emit()
		var landed: bool = await _await_scene(VILLAGE_SCENE)
		_check(landed, "%s: BACK TO MAP loads VillageWorld.tscn (got '%s')" % [
			label, SceneRouter.current_scene_path()])
		_check(SceneRouter.current_scene_path() == VILLAGE_SCENE,
			"%s: current_scene_path() is the 3D village" % label)


# --- helpers -------------------------------------------------------------------------

## True when, after a detached harness, no scene change has taken place. The overlay's job
## is to close and reveal the world underneath, never to replace the current scene.
func _still_no_scene() -> bool:
	return SceneRouter.current_scene_path() == ""


func _await_scene(expected: String) -> bool:
	for _frame: int in MAX_SETTLE_FRAMES:
		await get_tree().process_frame
		if SceneRouter.is_changing_scene():
			continue
		var current: Node = get_tree().current_scene
		if current != null and current.scene_file_path == expected:
			return true
	return false


func _find_button(root: Node, label: String, must_be_visible: bool) -> Button:
	if root is Button:
		var button: Button = root
		if button.text.strip_edges().to_upper() == label.to_upper():
			if not must_be_visible or button.is_visible_in_tree():
				return button
	for child: Node in root.get_children():
		var found: Button = _find_button(child, label, must_be_visible)
		if found != null:
			return found
	return null


func _frames(count: int) -> void:
	for _step: int in count:
		await get_tree().process_frame


func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ok   %s" % message)
		return
	_fail(message)


func _fail(message: String) -> void:
	_failures += 1
	print("   FAIL %s" % message)


func _report() -> void:
	if not _save.finish():
		_failures += 1
	print("")
	if _failures == 0:
		print("RESULT: PASS - production navigation returns to VillageWorld.tscn from every screen.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d error(s)." % _failures)
	get_tree().quit(1)
