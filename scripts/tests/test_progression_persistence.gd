extends SceneTree
## Progression persistence tests for WORD QUEST.
##
## A finished activity must stay finished: its completion, best score, stars and the location
## it unlocks all survive a reload, a replay and a full relaunch. These tests pin that contract
## on the authoritative store (`GameState` -> `SaveSystem`) for every one of the eight village
## locations, plus the load-time repair of saves written by builds that saved a result under a
## one-off additive key no hub reads.
##
## The fresh-process half -- that the records and the cleared Road barrier really come back in
## a new Godot process reading the persisted file -- runs in
## `scripts/tests/progression_restart_probe.gd`.
##
## A TestSaveGuard keeps every write out of the player's real profile.
##
## Run: Godot --headless --script res://scripts/tests/test_progression_persistence.gd

const PROBE_SCRIPT: String = "res://scripts/tests/progression_restart_probe.gd"
const LOCATIONS: Array[String] = [
	"home", "road", "church", "sari_sari_store",
	"farm", "gymnasium", "libuacan_cold_spring", "school",
]
const STEPS: Array[String] = ["step1", "step2", "step3", "step4"]
const WORLD_ID: String = "village_world"
const SAMPLE_POSITION: Vector3 = Vector3(-4.5, 0.05, -33.25)
const SAMPLE_ROTATION: float = -0.75

var _failures: int = 0
var _save: TestSaveGuard = null
var _gs = null
var _save_system: Node = null


func _initialize() -> void:
	var loop: SceneTree = Engine.get_main_loop() as SceneTree
	_gs = loop.root.get_node_or_null("GameState") if loop != null else null
	_save_system = loop.root.get_node_or_null("SaveSystem") if loop != null else null
	if _gs == null or _save_system == null:
		_fail("the GameState / SaveSystem autoloads are unavailable")
		_finish()
		return
	_save = TestSaveGuard.new("test_progression_persistence")
	if _save.path.is_empty():
		_fail("the save guard could not isolate this run")
		_finish()
		return

	_test_activity_completion_persists()
	_test_all_road_activities()
	_test_all_locations()
	_test_replay_protection()
	_test_existing_profile_preserved()
	_test_legacy_save_repair()
	_test_fresh_process_restart()
	_finish()


# --- Test A ------------------------------------------------------------------

## One finished activity stays finished across a save file round trip.
func _test_activity_completion_persists() -> void:
	print("== Test A: activity completion persistence ==")
	_gs.reset_progress()
	_gs.set_profile("Ana", "girl")
	_gs.record_word_trail_step("road", "step1", 18, 20, ["said"])
	_check(_gs.word_trail_step_completed("road", "step1"), "LEARN is completed in memory")
	_check(bool(_gs.load_progress()), "the save reloads")
	_check(_gs.word_trail_step_completed("road", "step1"), "LEARN is still completed after reloading")
	_check(int(_gs.word_trail_step("road", "step1").get("correct", 0)) == 18,
		"the stored score survives the reload")
	_check(int(_gs.word_trail_step("road", "step1").get("total", 0)) == 20,
		"the stored total survives the reload")
	print("")


# --- Test B ------------------------------------------------------------------

## All four Road activities, the exact set the Road hub shows as cards.
func _test_all_road_activities() -> void:
	print("== Test B: all four Road activities ==")
	_gs.reset_progress()
	_gs.set_profile("Ana", "girl")
	# Home first, because the shipped journey rule is sequential: Church opens after Home AND
	# Road are finished. Asserting it from a Road-only fixture would only pass when review mode
	# happened to be on, which made this test depend on whatever an earlier test left enabled.
	_gs.record_attempt("home", 20, 20)
	var scores: Dictionary = {"step1": 18, "step2": 9, "step3": 17, "step4": 19}
	var totals: Dictionary = {"step1": 20, "step2": 10, "step3": 20, "step4": 20}
	for step: String in STEPS:
		_gs.record_word_trail_step("road", step, int(scores[step]), int(totals[step]), [])
	_gs.record_attempt("road", 19, 20)
	_check(bool(_gs.load_progress()), "the save reloads")
	for step: String in STEPS:
		_check(_gs.word_trail_step_completed("road", step), "Road %s is still completed" % step)
		_check(int(_gs.word_trail_step("road", step).get("correct", 0)) == int(scores[step]),
			"Road %s kept its score" % step)
	_check(_gs.word_trail_completed("road"), "Road's PLAY completion still gates the barrier open")
	_check(_gs.unlocked_locations.has("church"),
		"the unlocked set derived from real completions contains Church")
	_check(_gs.is_location_unlocked("church"), "the location Road unlocks stays unlocked")
	print("")


# --- Test C ------------------------------------------------------------------

## Every village location keeps every activity record.
func _test_all_locations() -> void:
	print("== Test C: all eight locations ==")
	_gs.reset_progress()
	_gs.set_profile("Ana", "girl")
	for location_id: String in LOCATIONS:
		for index: int in STEPS.size():
			_gs.record_word_trail_step(location_id, STEPS[index], 16 + index, 20, [])
		_gs.record_attempt(location_id, 19, 20)
	_check(bool(_gs.load_progress()), "the save reloads")
	for location_id: String in LOCATIONS:
		var missing: Array[String] = []
		for step: String in STEPS:
			if not _gs.word_trail_step_completed(location_id, step):
				missing.append(step)
		_check(missing.is_empty(),
			"%s keeps all four activity records%s" % [
				location_id, "" if missing.is_empty() else " (missing %s)" % str(missing),
			])
		for index: int in STEPS.size():
			_check(int(_gs.word_trail_step(location_id, STEPS[index]).get("correct", 0)) == 16 + index,
				"%s %s kept its score" % [location_id, STEPS[index]])
	_check(_gs.unlocked_locations.size() == LOCATIONS.size(),
		"every location stays unlocked after reloading (got %d)" % _gs.unlocked_locations.size())
	print("")


# --- Test F ------------------------------------------------------------------

## A weaker replay never lowers the best score and never pays the reward twice.
func _test_replay_protection() -> void:
	print("== Test F: replay protection ==")
	_gs.reset_progress()
	_gs.set_profile("Ana", "girl")
	_gs.record_attempt("home", 20, 20)
	_gs.record_word_trail_step("road", "step4", 19, 20, [])
	_gs.record_attempt("road", 19, 20)
	var stars_after_first: int = int(_gs.stars)
	var home_stars: int = int(_gs.best_stars("home"))
	_check(stars_after_first > 0, "the first completion earned stars")

	_gs.record_word_trail_step("road", "step4", 4, 20, ["said"])
	_gs.record_attempt("road", 4, 20)
	_check(int(_gs.best_correct("road")) == 19, "a weaker replay keeps the better best score")
	_check(int(_gs.best_stars("road")) == 3, "a weaker replay keeps the better star rating")
	_check(int(_gs.stars) == stars_after_first, "a weaker replay pays no extra stars")
	_check(_gs.word_trail_step_completed("road", "step4"), "a replay never un-completes an activity")
	_check(_gs.is_mission_completed("road"), "a replay never un-completes the location")
	_check(_gs.is_location_unlocked("church"), "a replay never re-locks the next location")
	_check(int(_gs.best_stars("home")) == home_stars, "other locations' stars are untouched")

	_check(bool(_gs.load_progress()), "the save reloads after the replay")
	_check(int(_gs.best_stars("road")) == 3, "the better rating survives the reload")
	_check(_gs.word_trail_step_completed("road", "step4"),
		"the activity stays completed after reloading the replay")
	print("")


# --- Test G ------------------------------------------------------------------

## Adding completion data must not disturb the profile or the resume point.
func _test_existing_profile_preserved() -> void:
	print("== Test G: existing profile, position and rewards preserved ==")
	_gs.reset_progress()
	_gs.set_profile("Maria", "girl")
	_gs.record_attempt("home", 18, 20)
	_gs.record_word_trail_step("road", "step1", 15, 20, [])
	_gs.save_player_position(SAMPLE_POSITION, SAMPLE_ROTATION, WORLD_ID)
	var stars_before: int = int(_gs.stars)
	var level_before: int = int(_gs.level)
	var experience_before: int = int(_gs.experience)
	# Give the position write a completion to sit next to, then reload.
	_gs.record_word_trail_step("road", "step2", 10, 10, [])
	_check(bool(_gs.load_progress()), "the save reloads")
	_check(str(_gs.player_name) == "Maria", "the player name is unchanged")
	_check(str(_gs.character_id) == "girl", "the selected character is unchanged")
	_check(int(_gs.stars) == stars_before, "stars are unchanged")
	_check(int(_gs.level) == level_before, "the level is unchanged")
	_check(int(_gs.experience) == experience_before, "experience is unchanged")
	_check(bool(_gs.is_mission_completed("home")), "the earlier completion is unchanged")
	_check(int(_gs.best_correct("home")) == 18, "the earlier best score is unchanged")
	_check(_gs.word_trail_step_completed("road", "step1"), "the earlier activity record is unchanged")
	_check(_gs.word_trail_step_completed("road", "step2"), "the new activity record is present")
	var position: Dictionary = _gs.saved_player_position(WORLD_ID)
	_check(int(position.size()) == 2, "the saved player position is still present")
	if position.size() == 2:
		var saved: Vector3 = position.get("position", Vector3.ZERO)
		_check(saved.is_equal_approx(SAMPLE_POSITION), "the saved player position is unchanged")
		_check(is_equal_approx(float(position.get("rotation_y", 0.0)), SAMPLE_ROTATION),
			"the saved facing direction is unchanged")
	print("")


# --- Test: legacy save repair ------------------------------------------------

## A save written by a build that stored a finished activity under a one-off additive key must
## still read as completed, with its own score, and without inventing a reward.
func _test_legacy_save_repair() -> void:
	print("== Legacy save repair ==")
	_write_raw(
		'{"version":2,"payload":{"player_name":"Ana","character_id":"girl",'
		+ '"level":4,"experience":30,"stars":0,"hearts":3,'
		+ '"unlocked_locations":["home","road"],'
		+ '"word_trail":{'
		+ '"road_activity1_learn":{"score":18,"total":20,"missed":["said"],"completed":true},'
		+ '"road_activity2_explore":{"score":9,"total":10,"missed":[],"completed":true},'
		+ '"road_activity3_simulate":{"score":17,"total":20,"missed":[],"completed":true},'
		+ '"road_activity4_play":{"score":15,"total":20,"missed":[],"completed":true}'
		+ '}}}'
	)
	# Start the process from a clean in-memory state, then load the legacy file.
	_gs.reset_progress()
	_check(bool(_gs.load_progress()), "the legacy save loads")
	_check(_gs.word_trail_step_completed("road", "step1"),
		"a legacy LEARN record reads as completed in the hub's shape")
	_check(int(_gs.word_trail_step("road", "step1").get("correct", 0)) == 18,
		"the legacy LEARN score is carried over, not invented")
	_check(_gs.word_trail_step_completed("road", "step2"),
		"a legacy EXPLORE record reads as completed")
	_check(_gs.word_trail_step_completed("road", "step3"),
		"a legacy SIMULATE record reads as completed")
	_check(_gs.word_trail_completed("road"),
		"a legacy PLAY record still clears the Road barrier")
	_check(_gs.word_trail.has("road_activity1_learn"),
		"the legacy key itself is preserved, not deleted")
	_check(int(_gs.stars) == 0,
		"repairing a record pays no reward that was never earned")

	# An existing canonical record must win over the legacy key.
	_write_raw(
		'{"version":2,"payload":{"player_name":"Ana","character_id":"girl",'
		+ '"word_trail":{"road_activity1_learn":{"score":5,"total":20,"completed":true},'
		+ '"road":{"steps":{"step1":{"completed":true,"correct":20,"total":20,'
		+ '"attempts":1,"missed":[]}}}}}}'
	)
	_gs.reset_progress()
	_gs.load_progress()
	_check(int(_gs.word_trail_step("road", "step1").get("correct", 0)) == 20,
		"a real canonical score is never replaced by the legacy copy")
	print("")


# --- Test E ------------------------------------------------------------------

## The real thing: complete everything, then start a new Godot process that reads the file,
## checks the records and unlocks, and builds the village to confirm the barrier is gone.
func _test_fresh_process_restart() -> void:
	print("== Test E: full restart in a fresh process ==")
	_gs.reset_progress()
	_gs.set_profile("Progression", "girl")
	for location_id: String in LOCATIONS:
		for index: int in STEPS.size():
			_gs.record_word_trail_step(location_id, STEPS[index], 17 + index, 20, [])
		_gs.record_attempt(location_id, 19, 20)
	_gs.save_player_position(SAMPLE_POSITION, SAMPLE_ROTATION, WORLD_ID)
	_check(_gs.word_trail_completed("road"), "Road is complete before the restart")
	_check(_gs.is_location_unlocked("school"), "the whole journey is unlocked before the restart")
	if not FileAccess.file_exists(_save.path):
		_fail("the save file does not exist on disk before the restart")
		print("")
		return

	var args: PackedStringArray = PackedStringArray([
		"--headless",
		"--path", ProjectSettings.globalize_path("res://"),
		"--quit-after", "2400",
		"--script", PROBE_SCRIPT,
		"--",
		"--test-save-dir=%s" % _save.dir,
		str(SAMPLE_POSITION.x),
		str(SAMPLE_POSITION.y),
		str(SAMPLE_POSITION.z),
		str(SAMPLE_ROTATION),
	])
	var output: Array = []
	var code: int = OS.execute(OS.get_executable_path(), args, output, true)
	var combined: String = ""
	for chunk: Variant in output:
		combined += str(chunk)
	var passed: bool = code == 0 and combined.contains("PROBE RESULT: PASS")
	for line: String in combined.split("\n"):
		var trimmed: String = line.strip_edges()
		if trimmed.begins_with("ok ") or trimmed.begins_with("FAIL ") \
				or trimmed.begins_with("PROBE RESULT"):
			print("   [restarted process] %s" % trimmed)
	_check(code == 0, "the restarted process exited cleanly (code %d)" % code)
	_check(combined.contains("PROBE RESULT: PASS"),
		"the restarted process kept every completion, unlock and the cleared barrier")
	if not passed:
		print("    --- restarted process output ---")
		print(combined)
		print("    --- end restarted process output ---")
	print("")


# --- helpers -----------------------------------------------------------------

func _write_raw(contents: String) -> void:
	var file: FileAccess = FileAccess.open(_save.path, FileAccess.WRITE)
	if file == null:
		_fail("could not write the test save file")
		return
	file.store_string(contents)
	file.close()


func _check(condition: bool, label: String) -> void:
	if condition:
		print("   ok   %s" % label)
		return
	_fail(label)


func _fail(label: String) -> void:
	_failures += 1
	print("   FAIL %s" % label)


func _finish() -> void:
	if _save != null and not _save.finish():
		_failures += 1
	print("")
	if _failures == 0:
		print("RESULT: PASS - 0 error(s).")
		quit(0)
		return
	print("RESULT: FAIL - %d error(s)." % _failures)
	quit(1)
