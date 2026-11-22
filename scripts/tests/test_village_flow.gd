extends Node
## End-to-end village build, and eight-session journey test.
##
## TEST-ONLY. OFFICIAL VILLAGE COVERAGE. WORD QUEST has exactly one village: the
## production 3D village at `res://scenes/gameplay/VillageWorld.tscn`. The legacy 2D
## VillageMap (`res://scenes/ui/VillageMap.tscn`) and its exclusive scripts have been
## removed, so nothing in this project can open it again.
##
## This harness instantiates that production scene to prove it still builds, then drives
## the real GameState through the whole eight-session journey and a save/load round trip.
## Player locomotion (walking, collision, the world boundary, the touch pad and the
## camera) is asserted against the same scene by `test_3d_touch_controls.gd`,
## `test_3d_camera.gd` and `test_3d_navigation.gd`, so it is deliberately not duplicated
## here.
##
## Needs a real scene tree because it instantiates the live VillageWorld, steps frames so
## the village finishes building, and drives the real GameState through the journey.
##
## Run:
##   Godot --headless --path C:\Maglambing-Word-Quest --quit-after 1800 scenes/ui/test_village_harness.tscn

const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const SESSION_DIR: String = "res://data/challenges/"

var _failures: int = 0
var _village: Node = null
## This test records eight attempts and round-trips save/load, so it writes to a disposable
## file rather than the real profile.
var _save: TestSaveGuard = null


func _ready() -> void:
	# This test asserts the real sequential lock, so keep review mode out of the run.
	ActivityReviewMode.set_test_override(false)
	_save = TestSaveGuard.new("test_village_flow")
	# Detach so SceneRouter transitions inside the village cannot free this test node.
	get_tree().current_scene = null

	GameState.reset_progress()
	await get_tree().process_frame

	await _test_village_builds()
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


func _test_village_builds() -> void:
	print("== Production 3D village builds ==")
	var packed: PackedScene = load(VILLAGE_SCENE) as PackedScene
	_check(packed != null, "%s loads as a PackedScene" % VILLAGE_SCENE)
	if packed == null:
		return

	_village = packed.instantiate()
	add_child(_village)
	# The village builds its HUD, markers and colliders over the first few frames.
	for frame: int in 8:
		await get_tree().process_frame

	_check(_village is VillageWorld, "the scene root is a VillageWorld (the official village)")
	_check(_village.get_node_or_null("WorldEnvironment") != null, "a 3D WorldEnvironment is present")
	_check(_village.get_node_or_null("Sun") != null, "the village sun light is present")
	_check(_village.get_node_or_null("Player") is CharacterBody3D, "the 3D player body exists")
	_check(_village.get_node_or_null("CameraRig") != null, "the follow camera rig exists")
	_check(_village.get_node_or_null("HUD/HUDRoot") != null, "the village HUD is built")
	_check(_village.get_node_or_null("ActivityOverlay") != null, "the activity overlay is attached")

	_check(InputMap.has_action("move_left"), "keyboard movement actions are registered at runtime")
	_check(InputMap.has_action("move_up"), "up movement is registered")
	_check(InputMap.has_action("interact"), "the interact action is registered")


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
		# Days 2-8 ship their content through the Word Trail bank (data/sessions/);
		# the legacy challenge files only still carry Day 1's items.
		var session: ChallengeSession = ChallengeSession.load_session(SESSION_DIR + "session_%d_%s.json" % [entry.day_index, entry.id])
		_check(session.is_valid(), "session %d content loads" % entry.day_index)
		var correct: int = session.item_count()
		if WordTrailContent.has_content(entry.id):
			var content: WordTrailContent = WordTrailContent.load_content(entry.id)
			for step_id: String in ["step1", "step2", "step3", "step4"]:
				correct += content.item_count(step_id)
		_check(GameState.record_attempt(entry.id, correct, correct).get("completed", false),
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
