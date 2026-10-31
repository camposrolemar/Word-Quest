extends Node
## End-to-end village, movement, and eight-session journey test.
##
## TEST-ONLY. LEGACY 2D COVERAGE. Production navigation now returns to the 3D
## `VillageWorld.tscn`; that path is covered by `test_3d_navigation.gd`. This test is kept
## because it exercises the 2D `VillageMap`/`PlayerCharacter` pair directly, which still
## ships while it is re-audited for removal.
##
## Needs a real scene tree because it instantiates the live VillageMap,
## steps physics frames so the player actually moves and collides, and drives the real
## GameState through the whole journey.
##
## Run:
##   Godot --headless --path C:\Maglambing-Word-Quest --quit-after 900 scenes/ui/test_village_harness.tscn

const MAP_SCENE: String = "res://scenes/ui/VillageMap.tscn"
const SESSION_DIR: String = "res://data/challenges/"

var _failures: int = 0
var _map: Node = null
## This test records eight attempts and round-trips save/load, so it writes to a disposable
## file rather than the real profile.
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("test_village_flow")
	# Detach so SceneRouter transitions inside the map cannot free this test node.
	get_tree().current_scene = null

	GameState.reset_progress()
	await get_tree().process_frame

	await _test_map_builds()
	await _test_movement_and_collision()
	await _test_full_journey()
	await _test_persistence()

	print("")
	if not _save.finish():
		_failures += 1
	if _failures == 0:
		print("RESULT: PASS - village flow OK.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d error(s)." % _failures)
	get_tree().quit(1)


func _test_map_builds() -> void:
	print("== Village map builds ==")
	_map = load(MAP_SCENE).instantiate()
	add_child(_map)
	await get_tree().process_frame
	await get_tree().process_frame

	_check(_map != null, "the VillageMap scene instantiates")
	_check(_map.get_node_or_null("Ground") != null, "ground layer exists")
	_check(_map.get_node_or_null("Decor") != null, "scenery layer exists")
	_check(_map.get_node_or_null("Markers") != null, "location markers container exists")
	_check(_map.get_node_or_null("Player") != null, "the player character exists")
	_check(_map.get_node_or_null("Camera") != null, "a follow camera exists")
	_check(_map.get_node_or_null("Boundaries") != null, "map boundary colliders exist")

	var markers: Node = _map.get_node_or_null("Markers")
	if markers != null:
		_check(markers.get_child_count() == 8, "eight location markers are placed (got %d)" % markers.get_child_count())

	_check(InputMap.has_action("move_left"), "keyboard movement actions are registered at runtime")
	_check(InputMap.has_action("move_up"), "up movement is registered")
	_check(InputMap.has_action("interact"), "the interact action is registered")


func _test_movement_and_collision() -> void:
	print("")
	print("== Character movement and collision ==")
	var player: PlayerCharacter = _map.get_node_or_null("Player") as PlayerCharacter
	_check(player != null, "player resolves to a PlayerCharacter")
	if player == null:
		return

	# --- keyboard path (desktop demonstration) -------------------------------
	var start: Vector2 = player.global_position
	Input.action_press("move_right")
	for frame: int in 30:
		await get_tree().physics_frame
	var moved: Vector2 = player.global_position - start
	_check(moved.x > 20.0, "WASD / arrow movement moves the player right (moved %.0f px)" % moved.x)
	_check(player.velocity.length() > 0.0, "the player has velocity while walking")
	Input.action_release("move_right")
	for frame: int in 90:
		await get_tree().physics_frame
	_check(player.velocity.length() < 5.0, "the player stops when input is released")

	# --- touch path (Android) ------------------------------------------------
	# The map polls the joystick every frame, so the stick has to be driven with real
	# touch events rather than an injected vector the poll would immediately clear.
	var joystick: TouchJoystick = _map.get_node_or_null("UI/Visualizer") as TouchJoystick
	if joystick == null:
		var layer: CanvasLayer = _map.get_node_or_null("UI") as CanvasLayer
		if layer != null:
			for child: Node in layer.get_children():
				if child is TouchJoystick:
					joystick = child
					break
	_check(joystick != null, "an on-screen touch joystick exists for Android")
	if joystick != null:
		_check(joystick.value() == Vector2.ZERO, "the joystick rests at zero while untouched")
		player.global_position = Vector2(1300.0, 700.0)
		var centre: Vector2 = joystick.size * 0.5
		var touch: InputEventScreenTouch = InputEventScreenTouch.new()
		touch.index = 1
		touch.pressed = true
		touch.position = centre
		joystick._gui_input(touch)
		var drag: InputEventScreenDrag = InputEventScreenDrag.new()
		drag.index = 1
		drag.position = centre + Vector2(90.0, 0.0)
		joystick._gui_input(drag)
		_check(joystick.value().length() > 0.2, "dragging the stick produces a real direction (%.2f)" % joystick.value().length())
		var touch_start: Vector2 = player.global_position
		for frame: int in 40:
			await get_tree().physics_frame
		_check(player.global_position.x > touch_start.x + 15.0, "the touch joystick actually moves the player")
		var release: InputEventScreenTouch = InputEventScreenTouch.new()
		release.index = 1
		release.pressed = false
		release.position = drag.position
		joystick._gui_input(release)
		_check(joystick.value() == Vector2.ZERO, "releasing the stick returns it to zero")

	# --- map boundary --------------------------------------------------------
	var boundary_y: float = 1800.0
	player.global_position = Vector2(1300.0, boundary_y - 20.0)
	Input.action_press("move_down")
	for frame: int in 120:
		await get_tree().physics_frame
	Input.action_release("move_down")
	_check(player.global_position.y < boundary_y, "the player cannot walk through the map boundary (y=%.0f)" % player.global_position.y)

	# --- scenery collider ----------------------------------------------------
	var obstacle_position: Vector2 = Vector2(840.0, 1150.0)
	player.global_position = obstacle_position + Vector2(0, 130)
	Input.action_press("move_up")
	for frame: int in 150:
		await get_tree().physics_frame
	Input.action_release("move_up")
	var gap: float = player.global_position.distance_to(obstacle_position)
	_check(gap > 20.0, "the player is blocked by scenery instead of walking through it (gap %.0f px)" % gap)


func _test_full_journey() -> void:
	print("")
	print("== Full eight-session journey ==")
	var progression: ProgressionService = GameState.progression()
	GameState.reset_progress()

	_check(GameState.unlocked_locations.size() == 1, "a fresh journey unlocks exactly one location")
	_check(GameState.unlocked_locations[0] == "home", "the fresh location is home")
	_check(not GameState.is_mission_completed("home"), "home is NOT marked complete on a new save")

	for entry: Location in progression.ordered_locations():
		var current: String = GameState.current_mission_id()
		_check(current == entry.id, "the active mission is '%s' (got '%s')" % [entry.id, current])
		_check(GameState.is_location_unlocked(entry.id), "'%s' is unlocked when it is the active mission" % entry.id)

		# A locked session must be refused by the authoritative service.
		for later: Location in progression.ordered_locations():
			if later.day_index <= entry.day_index:
				continue
			if not GameState.is_location_unlocked(later.id):
				_check(not progression.can_start_session(later.id, GameState.unlocked_locations),
					"'%s' stays locked while '%s' is active" % [later.id, entry.id])

		# Play the session for real: load it, answer every item correctly.
		var session: ChallengeSession = ChallengeSession.load_session(SESSION_DIR + "session_%d_%s.json" % [entry.day_index, entry.id])
		_check(session.is_valid(), "session %d content loads" % entry.day_index)
		_check(GameState.record_attempt(entry.id, session.item_count(), session.item_count()).get("completed", false),
			"playing '%s' marks it complete" % entry.display_name)
		_check(GameState.best_stars(entry.id) == 3, "'%s' scores 3 stars for a perfect run" % entry.id)

		if not entry.is_final:
			var next_id: String = progression.unlocks_on_completion(entry.id)
			_check(GameState.is_location_unlocked(next_id), "completing '%s' unlocks '%s'" % [entry.id, next_id])

	_check(GameState.is_journey_complete(), "finishing all eight marks the journey complete")
	_check(GameState.overall_progress_percent() == 100, "overall progress reaches 100%")
	_check(progression.unlocks_on_completion("school").is_empty(), "the School unlocks nothing further")
	_check(GameState.unlocked_locations.size() == 8, "still exactly eight locations exist (got %d)" % GameState.unlocked_locations.size())


func _test_persistence() -> void:
	print("")
	print("== Progress persists across a reload ==")
	GameState.save_progress()
	_check(SaveSystem.has_save(), "a save file was written")

	var stars_before: int = GameState.best_stars("school")
	var attempts_before: int = GameState.attempts_for("school")
	var progress_before: int = GameState.overall_progress_percent()

	# Replaying a finished session must not damage the stored best.
	GameState.record_attempt("school", 1, 10)
	_check(GameState.best_stars("school") == stars_before, "replay with a worse score keeps the best stars")
	_check(GameState.attempts_for("school") == attempts_before + 1, "replay increments attempts exactly once")
	_check(GameState.is_journey_complete(), "replay keeps the journey complete")

	# Simulate a restart: clear in-memory state and reload from disk.
	GameState.reset_progress()
	_check(GameState.overall_progress_percent() == 0, "state really was cleared before reload")
	_check(GameState.load_progress(), "progress reloads from disk")
	_check(GameState.overall_progress_percent() == progress_before, "overall progress is restored (%d%%)" % GameState.overall_progress_percent())
	_check(GameState.best_stars("school") == stars_before, "best stars are restored")
	_check(GameState.is_journey_complete(), "journey completion is restored")
	_check(GameState.unlocked_locations.size() == 8, "all eight locations are still unlocked after reload")


func _check(condition: bool, label: String) -> void:
	if condition:
		print("   ok   %s" % label)
		return
	_failures += 1
	print("   FAIL %s" % label)
