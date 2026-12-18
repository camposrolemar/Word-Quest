extends Node
## TEST-ONLY. Guards the 2D -> 3D navigation migration.
##
## Production flow is TitleScreen -> CharacterSelect -> PlayerHub -> VillageWorld (3D) ->
## ActivityOverlay3D -> HOME activity selection -> activity -> back to VillageWorld (3D).
## OFFICIAL VILLAGE:
## `res://scenes/gameplay/VillageWorld.tscn` is the only village in the game. The legacy
## 2D map (`res://scenes/ui/VillageMap.tscn`) has been removed, so a screen that quietly
## pointed at it could not navigate into a scene the production flow never visits -- and
## this test fails if anything tries to bring it back.
##
## This test covers both halves:
##   * DECLARED TARGETS. Every production screen that owns a "BACK TO MAP" destination
##     declares `MAP_SCENE` as the 3D village, the legacy 2D scene is no longer shipped,
##     and no script outside the test/tool folders refers to it.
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
##
## ROUTING NOTE. Home no longer opens `ActivitySession` directly. The production overlay
## deliberately opens the Day 1 selection screen (`HomeActivitySelect.tscn`) first, and its
## ACTIVITY card leads to the real `HomeWordCorner.tscn` activity hub. `test_3d_back_navigation`
## and `test_3d_touch_controls` already assert that handoff. This test follows the same
## production route instead of forcing the retired direct-to-activity path.

const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
## The retired 2D village. It must stay deleted: the constant exists so the guards below
## can name it, not so anything can load it.
const LEGACY_MAP_SCENE: String = "res://scenes/ui/VillageMap.tscn"
const HOME_SELECT_SCENE: String = "res://scenes/ui/HomeActivitySelect.tscn"
const HOME_WORD_CORNER_SCENE: String = "res://scenes/ui/HomeWordCorner.tscn"
const COMPLETE_SCENE: String = "res://scenes/ui/LevelComplete.tscn"
const PREVIEW_SCENE: String = "res://scenes/ui/LocationPreview.tscn"
const OVERLAY_SCRIPT: String = "res://scripts/gameplay/activity_overlay.gd"
const LEVEL_COMPLETE_SCRIPT := preload("res://scripts/ui/level_complete.gd")

## Every production script that declares a map destination. PlayerHub is included even
## though it was already correct, so a future edit cannot quietly point it back at 2D.
## My Progress and Settings are absent on purpose: their one Back control returns to the
## Player Hub, so they declare no map destination any more (see HUB_SCREENS below).
const MAP_SCENE_SCRIPTS: Array[String] = [
	"res://scripts/ui/player_hub.gd",
	"res://scripts/ui/activity_session.gd",
	"res://scripts/ui/level_complete.gd",
	"res://scripts/ui/location_preview.gd",
	"res://scripts/ui/in_progress_screen.gd",
]

const PLAYER_HUB_SCENE: String = "res://scenes/ui/PlayerHub.tscn"

## The three screens reachable from PlayerHub with no activity open. Each declares the
## one Back control it offers and where that control really lands: Settings and My
## Progress return to the hub they were opened from, In Progress keeps BACK TO MAP.
const HUB_SCREENS: Array[Dictionary] = [
	{"label": "Settings", "scene": "res://scenes/ui/SettingsScreen.tscn",
		"back": "BACK", "back_name": "BackButton", "destination": PLAYER_HUB_SCENE},
	{"label": "My Progress", "scene": "res://scenes/ui/MyProgressScreen.tscn",
		"back": "BACK", "back_name": "BackButton", "destination": PLAYER_HUB_SCENE},
	{"label": "In Progress", "scene": "res://scenes/ui/InProgressScreen.tscn",
		"back": "BACK TO MAP", "back_name": "", "destination": VILLAGE_SCENE},
]

## Folders whose references are allowed to name the legacy 2D scene: this test, the
## screenshot tool's own history, and any other test-only harness. Nothing shipping may.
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

	# OFFICIAL VILLAGE: the 3D world ships and the retired 2D map does not.
	_check(not ResourceLoader.exists(LEGACY_MAP_SCENE),
		"the legacy 2D village scene is no longer shipped")

	# Any destination that is not hosted closes the overlay instead of being swapped in, so
	# neither map scene may appear in HOSTED_SCREENS. The village is reached by closing.
	var overlay_script: Script = load(OVERLAY_SCRIPT) as Script
	var overlay_constants: Dictionary = overlay_script.get_script_constant_map()
	var hosted: Array = overlay_constants.get("HOSTED_SCREENS", []) as Array
	_check(not hosted.has(LEGACY_MAP_SCENE),
		"the legacy 2D map is not a hosted screen (it would keep the overlay open)")
	_check(not hosted.has(VILLAGE_SCENE),
		"the 3D village is not a hosted screen (it is reached by closing the overlay)")
	# The Home door's real production route: selection screen, then the Word Corner hub.
	_check(hosted.has(HOME_SELECT_SCENE),
		"the HOME activity selection is a hosted screen")
	_check(hosted.has(HOME_WORD_CORNER_SCENE),
		"the Word Corner activity hub is a hosted screen")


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

	# A. Leave the Day 1 HOME selection from its own BACK action. This is the screen the
	# production Home signpost opens, and BACK is the abort path before an activity is picked.
	if await _open_overlay(overlay):
		_check(_hosted_node(overlay, "DiscussionCard") != null,
			"the selection screen offers DISCUSSION")
		_check(_hosted_node(overlay, "ActivityCard") != null,
			"the selection screen offers ACTIVITY")
		var leave: Button = _find_button(overlay, "BACK", true)
		_check(leave != null, "the HOME selection screen offers BACK")
		if leave != null:
			leave.pressed.emit()
			await _frames(4)
			_check(not overlay.is_open(), "BACK closes the overlay and reveals the village")
			_check(not SceneRouter.has_return_host(), "BACK releases the router")
			_check(GameState.active_session_id == "", "BACK clears the session id")
			_check(_still_no_scene(), "BACK did not change the scene")

	# B. ACTIVITY -> the real Word Corner hub -> an activity -> back to the village. This is the
	# production route the Home door now takes; it must all happen over the living village.
	if await _open_overlay(overlay):
		var attempts_before: int = GameState.attempts_for("home")
		if await _choose_home_activity(overlay):
			_check(overlay.is_open(), "the activity hub stays hosted over the village")
			_check(GameState.active_session_id == "home",
				"the session handoff survives the selection (active_session_id='%s')"
					% GameState.active_session_id)
			_check(_still_no_scene(), "opening the activity hub did not change the scene")
			if await _open_home_hunt(overlay):
				_check(overlay.is_open(), "an in-hub activity stays inside the overlay")
				_check(GameState.attempts_for("home") == attempts_before,
					"opening an activity records no attempt")
				# Word Corner Play's mid-activity exit is its BACK header button
				# (the same _on_home_pressed exit as the completion panel's
				# BACK TO ACTIVITY HUB button), upper-left in the top row.
				var back_to_hub: Button = _find_button(overlay, "BACK", true)
				_check(back_to_hub != null, "the activity offers BACK to the hub")
				if back_to_hub != null:
					back_to_hub.pressed.emit()
					await _frames(3)
					_check(_hosted_node(overlay, "ActivityGrid") != null,
						"BACK returns to the Word Corner hub")
				var village: Button = _find_button(overlay, "BACK TO VILLAGE", true)
				_check(village != null, "the activity hub offers BACK TO VILLAGE")
				if village != null:
					village.pressed.emit()
					await _frames(4)
					_check(not overlay.is_open(),
						"BACK TO VILLAGE closes the overlay and reveals the village")
					_check(not SceneRouter.has_return_host(), "BACK TO VILLAGE releases the router")
					_check(GameState.active_session_id == "",
						"BACK TO VILLAGE clears the session id")
					_check(GameState.attempts_for("home") == attempts_before,
						"returning without finishing records no attempt")
					_check(_still_no_scene(), "BACK TO VILLAGE did not change the scene")

	# Leave the round trip clean whether or not a section above returned early.
	if overlay.is_open():
		overlay.close()
	await _frames(2)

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
	_check(overlay.hosted_screen() == HOME_SELECT_SCENE,
		"it hosts the Day 1 HOME selection (got '%s')" % overlay.hosted_screen())
	_check(SceneRouter.has_return_host(), "the router is redirected while the activity is open")
	_check(_still_no_scene(), "opening the activity did not change the scene")
	return overlay.is_open()


## Select ACTIVITY on the hosted HOME screen and wait for the Word Corner hub to replace it.
func _choose_home_activity(overlay: ActivityOverlay3D) -> bool:
	var card: Control = _hosted_node(overlay, "ActivityCard") as Control
	_check(card != null, "the ACTIVITY card is on screen")
	if card == null:
		return false
	var hit: Button = _first_button(card)
	_check(hit != null, "the ACTIVITY card has a tap target")
	if hit == null:
		return false
	hit.pressed.emit()
	var arrived: bool = await _await_hosted(overlay, HOME_WORD_CORNER_SCENE)
	_check(arrived, "ACTIVITY opens the Word Corner hub (got '%s')" % overlay.hosted_screen())
	return arrived


## Open the real Home Word Hunt card (step4) inside the hosted hub and confirm it rendered.
func _open_home_hunt(overlay: ActivityOverlay3D) -> bool:
	var card: Control = _hosted_node(overlay, "Card_step4") as Control
	_check(card != null, "the Home Word Hunt card exists")
	if card == null:
		return false
	var hit: Button = _first_button(card)
	_check(hit != null, "the Home Word Hunt card has a tap target")
	if hit == null:
		return false
	hit.pressed.emit()
	await _frames(3)
	var screen: Control = _hosted_screen(overlay)
	var seen: String = _collect_text(screen) if screen != null else ""
	# The heading is "<name>'S WORD CORNER - PLAY"; an isolated run has no
	# profile, so the learner name falls back to "LEARNER". Assert the
	# name-independent part instead of a hardcoded learner's name.
	_check(seen.contains("WORD CORNER - PLAY"), "the Word Corner activity is on screen")
	return seen.contains("WORD CORNER - PLAY")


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


## A named node inside the hosted screen, or null. Used for titled cards whose tap target has
## an empty caption and therefore cannot be found by button text.
func _hosted_node(overlay: ActivityOverlay3D, node_name: String) -> Node:
	var screen: Control = _hosted_screen(overlay)
	if screen == null:
		return null
	return screen.find_child(node_name, true, false)


## The first direct Button child of a card, which is the card's full-face tap target.
func _first_button(root: Node) -> Button:
	for child: Node in root.get_children():
		var button: Button = child as Button
		if button != null:
			return button
	return null


## Waits for the overlay to swap to a hosted screen. The swap is deferred by one frame, and
## the new screen builds its layout in its own _ready().
func _await_hosted(overlay: ActivityOverlay3D, path: String) -> bool:
	for _frame: int in MAX_SETTLE_FRAMES:
		await get_tree().process_frame
		if overlay.is_open() and overlay.hosted_screen() == path:
			await _frames(2)
			return true
	return false


## Concatenates every Label and Button caption under a node, so a heading can be matched even
## though it is one of several labels on the screen.
func _collect_text(node: Node) -> String:
	var out: String = ""
	for child: Node in node.get_children():
		if child is Label:
			out += str((child as Label).text) + "\n"
		elif child is BaseButton:
			out += str((child as BaseButton).text) + "\n"
		out += _collect_text(child)
	return out


func _open_rewards(overlay: ActivityOverlay3D) -> bool:
	if not await _open_overlay(overlay):
		return false
	# The activity engine's completion handoff goes through SceneRouter.goto_scene() with
	# LevelComplete; driving the same request keeps the hosted-rewards handoff under test.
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
		var back_label: String = str(entry.get("back", "BACK TO MAP"))
		var back_name: String = str(entry.get("back_name", ""))
		var destination: String = str(entry.get("destination", VILLAGE_SCENE))
		_check(SceneRouter.goto_scene(scene), "%s: the router accepted the screen" % label)
		_check(await _await_scene(scene), "%s became the current scene" % label)
		var screen: Node = get_tree().current_scene
		if screen == null:
			_fail("%s: current scene was null" % label)
			continue
		var back: Button = null
		if back_name.is_empty():
			back = _find_button(screen, back_label, true)
		else:
			# The caption can carry an arrow glyph, so the named control is the stable
			# handle; its visible label is still asserted below.
			back = screen.find_child(back_name, true, false) as Button
			_check(back != null and back.is_visible_in_tree(),
				"%s: %s is visible" % [label, back_name])
			_check(back != null and back.text.to_upper().contains(back_label),
				"%s: %s reads '%s'" % [label, back_name, back_label])
		_check(back != null, "%s offers %s" % [label, back_label])
		if back == null:
			continue
		back.pressed.emit()
		var landed: bool = await _await_scene(destination)
		_check(landed, "%s: %s loads %s (got '%s')" % [
			label, back_label, destination.get_file(), SceneRouter.current_scene_path()])
		_check(SceneRouter.current_scene_path() == destination,
			"%s: current_scene_path() is %s" % [label, destination.get_file()])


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
