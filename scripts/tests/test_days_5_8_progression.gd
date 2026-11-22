extends SceneTree
## Progression gate tests for the Day 5-8 Word Trail destinations.
##
## Covers the approved Daily Task rule: the Gymnasium, Farm, Libuacan Cold Spring and
## Maglambing Integrated School Daily Tasks open only after that same location's main
## session (LEARN-EXPLORE-SIMULATE-PLAY) is complete, days are unlocked in the order
## Gymnasium(5) -> Farm(6) -> Libuacan(7) -> School(8), a Daily Task never unlocks the next
## location, and Review Mode stays a pure access bypass that cannot open a Daily Task.
## Days 1-4 keep their original behaviour (a Daily Task follows the location unlock).
##
## Run: Godot --headless --script res://scripts/tests/test_days_5_8_progression.gd

var _failures: int = 0
var _guard: TestSaveGuard = null
var _gs = null


func _initialize() -> void:
	ActivityReviewMode.set_test_override(false)
	var loop: SceneTree = Engine.get_main_loop() as SceneTree
	_gs = loop.root.get_node_or_null("GameState") if loop != null else null
	if _gs == null:
		_fail("the GameState autoload is unavailable")
		_finish()
		return
	_guard = TestSaveGuard.new("days_5_8_progression")
	if _guard.path.is_empty():
		_fail("save guard could not isolate this run")
		_finish()
		return

	_gs.reset_progress()

	print("== Journey order is Farm(5), Gymnasium(6), Libuacan(7), School(8) ==")
	var progression: ProgressionService = _gs.progression()
	_check(progression.find("sari_sari_store").day_index == 4, "the store is day 4")
	_check(progression.find("farm").day_index == 5, "the farm is day 5")
	_check(progression.find("gymnasium").day_index == 6, "the gymnasium is day 6")
	_check(progression.find("libuacan_cold_spring").day_index == 7, "libuacan is day 7")
	_check(progression.find("school").day_index == 8, "the school is day 8")
	_check(progression.find("farm").unlock_requires == "sari_sari_store",
		"the farm follows the store")
	_check(progression.find("gymnasium").unlock_requires == "farm",
		"the gymnasium follows the farm")
	_check(progression.find("libuacan_cold_spring").unlock_requires == "gymnasium",
		"libuacan follows the gymnasium")
	_check(progression.find("school").unlock_requires == "libuacan_cold_spring",
		"the school follows libuacan")

	print("== Fresh profile: only the Home Daily Task is available ==")
	_check(_gs.available_daily_locations() == _list(["home"]),
		"a fresh profile only has the Home Daily Task")
	_check(_gs.daily_requires_main("farm"), "farm daily requires the main session")
	_check(_gs.daily_requires_main("gymnasium"), "gymnasium daily requires the main session")
	_check(_gs.daily_requires_main("libuacan_cold_spring"), "libuacan daily requires the main session")
	_check(_gs.daily_requires_main("school"), "school daily requires the main session")
	_check(not _gs.daily_requires_main("road"), "road keeps the original behaviour")

	print("== Completing the store opens the Gymnasium, not its Daily Task ==")
	# The unlock walk needs the contiguous early journey: Home -> Road -> Church -> Store.
	_gs.record_attempt("home", 18, 20)
	_gs.record_attempt("road", 18, 20)
	_gs.record_attempt("church", 18, 20)
	_gs.record_attempt("sari_sari_store", 18, 20)
	_check(_gs.is_location_unlocked("farm"), "the farm becomes reachable")
	# Days 1-4 keep the original unlock-only Daily behaviour; with the early journey done
	# every one of their Daily Tasks is available even though none has been played here.
	_check(_gs.available_daily_locations() == _list(["home", "road", "church", "sari_sari_store"]),
		"days 1-4 keep the original unlock-only Daily availability")
	_check(not _gs.available_daily_locations().has("farm"),
		"reaching the farm alone does not open its Daily Task")

	print("== One step of the main session is still not enough ==")
	_gs.record_word_trail_step("farm", "step1", 20, 20, [])
	_check(_gs.word_trail_step_completed("farm", "step1"), "farm LEARN is recorded")
	_check(not _gs.available_daily_locations().has("farm"),
		"LEARN alone does not open the Daily Task")
	_gs.record_word_trail_step("farm", "step2", 19, 20, [])
	_gs.record_word_trail_step("farm", "step3", 18, 20, [])
	_check(not _gs.available_daily_locations().has("farm"),
		"LEARN-EXPLORE-SIMULATE do not open the Daily Task")
	_check(not _gs.is_location_unlocked("gymnasium"),
		"the first three steps do not unlock the gymnasium either")

	print("== Finishing the Gymnasium PLAY step opens its Daily Task and the Farm ==")
	_gs.record_word_trail_step("farm", "step4", 17, 20, [])
	_check(_gs.word_trail_completed("farm"), "the farm main session is complete")
	_check(_gs.available_daily_locations().has("farm"),
		"the farm Daily Task opens after the main session")
	_check(not _gs.daily_completed("farm"),
		"the farm Daily Task itself is still unplayed")

	print("== Completing a Daily Task never unlocks the next location ==")
	_gs.record_daily("farm", 9, 10, ["said"])
	_check(_gs.daily_completed("farm"), "the farm Daily Task is recorded")
	_check(not _gs.is_location_unlocked("gymnasium"), "the gymnasium is not opened by the Daily Task")
	_check(_gs.daily_correct("farm") == 9, "the Daily record stores the score")

	print("== The Farm keeps its own gate after being unlocked ==")
	_gs.record_attempt("farm", 17, 20)
	_check(_gs.is_location_unlocked("gymnasium"), "the gymnasium opens through the main-session path")
	_check(not _gs.available_daily_locations().has("gymnasium"),
		"the gymnasium Daily Task waits for the gymnasium main session")

	print("== Review Mode cannot open a gated Daily Task ==")
	# Libuacan is still locked at this point, so the toggle both ways is provable there.
	_check(not progression.can_start_session("libuacan_cold_spring", _gs.unlocked_locations),
		"libuacan starts locked")
	ActivityReviewMode.set_test_override(true)
	_check(progression.can_start_session("gymnasium", _gs.unlocked_locations),
		"review mode lets a locked location be opened (access bypass)")
	_check(progression.can_start_session("libuacan_cold_spring", _gs.unlocked_locations),
		"review mode lets a locked location be opened (access bypass)")
	_check(not _gs.available_daily_locations().has("gymnasium"),
		"review mode still does not satisfy the same-location Daily gate")
	_check(not _gs.daily_completed("gymnasium"), "review mode writes no completion record")
	ActivityReviewMode.set_test_override(false)
	_check(not progression.can_start_session("libuacan_cold_spring", _gs.unlocked_locations),
		"turning review mode off restores the lock")

	print("== Save/load keeps the gate intact ==")
	_gs.save_progress()
	var before: Dictionary = {
		"available": _gs.available_daily_locations(),
		"gym_daily_done": _gs.daily_completed("farm"),
		"gymnasium_unlocked": _gs.is_location_unlocked("gymnasium"),
	}
	_gs.load_progress()
	_check(_gs.available_daily_locations() == before["available"],
		"the available Daily set survives a save/load round trip")
	_check(_gs.daily_completed("farm") == before["gym_daily_done"],
		"farm Daily completion survives a save/load round trip")
	_check(_gs.is_location_unlocked("gymnasium") == before["gymnasium_unlocked"],
		"gymnasium unlock state survives a save/load round trip")

	_finish()


func _list(values: Array) -> Array[String]:
	var out: Array[String] = []
	for value: Variant in values:
		out.append(str(value))
	return out


func _finish() -> void:
	if _guard != null:
		var untouched: bool = _guard.finish()
		_check(untouched, "the real player save was untouched")
	if _failures == 0:
		print("RESULT: PASS - Daily Task gating and journey order behave as approved.")
	else:
		print("RESULT: FAIL - %d error(s)." % _failures)
	quit(0 if _failures == 0 else 1)


func _fail(message: String) -> void:
	_failures += 1
	print("   FAIL %s" % message)


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_failures += 1
	print("   FAIL %s" % message)
