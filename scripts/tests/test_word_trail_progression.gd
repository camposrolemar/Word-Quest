extends SceneTree
## Progression and save tests for the Day 2-4 Word Trail.
##
## Verifies the rules that must survive UI wiring: a Daily Task never unlocks a location,
## a main-activity step record never completes a Daily Task, the PLAY step is the only place
## that reaches the existing unlock path, and everything persists through a save/load cycle.
## A TestSaveGuard keeps all writes out of the player's real profile.
##
## Run: Godot --headless --script res://scripts/tests/test_word_trail_progression.gd

var _failures: int = 0
var _guard: TestSaveGuard = null
var _gs = null


func _initialize() -> void:
	# These assertions describe the shipping progression rule, not the review build.
	ActivityReviewMode.set_test_override(false)
	var loop: SceneTree = Engine.get_main_loop() as SceneTree
	_gs = loop.root.get_node_or_null("GameState") if loop != null else null
	if _gs == null:
		_fail("the GameState autoload is unavailable")
		_finish()
		return
	_guard = TestSaveGuard.new("word_trail_progression")
	if _guard.path.is_empty():
		_fail("save guard could not isolate this run")
		_finish()
		return

	_gs.reset_progress()

	print("== Fresh profile ==")
	_check(_gs.available_daily_locations() == _list(["home"]), "only the Home Daily Task is available")
	_check(_gs.next_daily_location() == "home", "the single card points at Home")
	_check(not _gs.is_location_unlocked("road"), "Road starts locked")

	print("")
	print("== Daily Task does not unlock or complete main activity ==")
	_gs.record_daily("home", 8, 10, ["said", "we"])
	_check(_gs.daily_completed("home"), "Home Daily Task is recorded complete")
	_check(_gs.daily_correct("home") == 8, "Home Daily score is 8/10")
	_check(not _gs.is_mission_completed("home"), "Home main activity is still incomplete")
	_check(not _gs.is_location_unlocked("road"), "Daily Task completion does not unlock Road")
	_check(_gs.next_daily_location() == "home", "the card stays on Home while only Home is unlocked")

	print("")
	print("== Main completion unlocks the next location ==")
	_gs.record_attempt("home", 18, 20)
	_check(_gs.is_mission_completed("home"), "Home main activity is complete")
	_check(_gs.is_location_unlocked("road"), "completing Home unlocks Road")
	_check(not _gs.is_location_unlocked("church"), "Church is still locked")
	_check(_gs.next_daily_location() == "road", "the card moves to the uncompleted Road task")

	print("")
	print("== Step records are separate from Daily records ==")
	_gs.record_word_trail_step("road", "step1", 10, 10, [])
	_check(_gs.word_trail_step_completed("road", "step1"), "Road LEARN is recorded complete")
	_check(not _gs.daily_completed("road"), "LEARN does not complete the Road Daily Task")
	_check(not _gs.is_location_unlocked("church"), "LEARN does not unlock Church")
	_gs.record_word_trail_step("road", "step2", 10, 10, [])
	_gs.record_word_trail_step("road", "step3", 20, 20, [])
	_check(not _gs.word_trail_completed("road"), "Road is not complete before PLAY")
	_check(not _gs.is_location_unlocked("church"), "LEARN/EXPLORE/SIMULATE do not unlock Church")

	print("")
	print("== PLAY completion is the unlock path ==")
	_gs.record_word_trail_step("road", "step4", 19, 20, ["said"])
	_check(_gs.word_trail_completed("road"), "Road PLAY is recorded complete")
	_check(not _gs.is_location_unlocked("church"), "the step record alone does not unlock Church")
	_gs.record_attempt("road", 19, 20)
	_check(_gs.is_location_unlocked("church"), "the PLAY attempt unlocks Church")
	_check(not _gs.is_location_unlocked("sari_sari_store"), "Sari-Sari Store stays locked")
	# The card always names the next *uncompleted* task, so Road's still-pending warm-up
	# keeps the card until it is finished, even though Church has just opened.
	_check(_gs.next_daily_location() == "road", "the card holds on the uncompleted Road task")

	print("")
	print("== Daily and main remain independent through Store ==")
	_gs.record_daily("road", 6, 10, ["help"])
	_check(_gs.daily_completed("road"), "Road Daily Task is complete")
	_check(_gs.daily_correct("road") == 6, "Road Daily score is 6/10")
	_check(_gs.is_location_unlocked("road"), "Road remains accessible")
	_check(not _gs.is_location_unlocked("sari_sari_store"), "Road Daily Task does not unlock Store")
	_check(_gs.next_daily_location() == "church", "the card moves on once Road's task is done")

	_gs.record_attempt("church", 17, 20)
	_check(_gs.is_location_unlocked("sari_sari_store"), "completing Church unlocks Store")
	_gs.record_daily("church", 9, 10, [])
	_check(not _gs.is_location_unlocked("farm"), "Church Daily Task does not unlock Farm")
	_gs.record_attempt("sari_sari_store", 20, 20)
	_check(_gs.is_location_unlocked("farm"), "completing Store unlocks Farm")
	_check(_gs.next_daily_location() == "sari_sari_store", "with all four done the card shows the last task")

	print("")
	print("== Replay keeps the best Daily score ==")
	var before_attempts: int = int(_gs.daily_record("road").get("attempts", 0))
	_gs.record_daily("road", 3, 10, ["we", "and"])
	_check(_gs.daily_correct("road") == 6, "a worse replay does not lower the best Daily score")
	_check(int(_gs.daily_record("road").get("attempts", 0)) == before_attempts + 1,
		"a replay increments the Daily attempt counter once")

	print("")
	print("== Save / load persistence ==")
	_gs.save_progress()
	var home_daily: Dictionary = _gs.daily_record("home").duplicate(true)
	var road_step: Dictionary = _gs.word_trail_step("road", "step4").duplicate(true)
	_gs.reset_progress()
	_check(_gs.available_daily_locations() == _list(["home"]), "reset returns to a fresh profile")
	var loaded = _gs.load_progress()
	_check(loaded, "the saved Word Trail profile loads")
	_check(_gs.daily_correct("home") == int(home_daily.get("correct", -1)), "Home Daily score survives reload")
	_check(_gs.word_trail_step_completed("road", "step4"), "Road PLAY record survives reload")
	_check(int(_gs.word_trail_step("road", "step4").get("correct", -1)) == int(road_step.get("correct", -2)),
		"Road PLAY score survives reload")
	_check(_gs.is_location_unlocked("farm"), "unlocks survive reload")

	print("")
	print("== Earlier Daily Tasks are not discarded ==")
	for location: String in ["home", "road", "church"]:
		_check(_gs.daily_completed(location), "%s Daily record is still present" % location)
		_check(_gs.daily_correct(location) > 0, "%s Daily score is still present" % location)

	_finish()


func _list(values: Array) -> Array[String]:
	var out: Array[String] = []
	for value: Variant in values:
		out.append(str(value))
	return out


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_fail(message)


func _fail(message: String) -> void:
	_failures += 1
	print("   FAIL %s" % message)


func _finish() -> void:
	if _guard != null and not _guard.finish():
		_failures += 1
		print("   FAIL the inherited save changed during this test")
	if _failures == 0:
		print("RESULT: PASS - Daily and main progression stay independent and persist.")
	else:
		print("RESULT: FAIL - %d error(s)." % _failures)
	quit(0 if _failures == 0 else 1)
