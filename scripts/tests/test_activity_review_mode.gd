extends SceneTree
## Tests for the temporary content-review access switch.
##
## Verifies the two things the switch must guarantee:
##   1. ON  - every known location can start even with a fresh unlocked list, while unknown
##            ids and a broken location bank still fail.
##   2. OFF - the original sequential unlock rule returns unchanged.
##
## The switch is read-only: enabling it must not enlarge or rewrite the caller's unlocked
## list. This test uses ProgressionService directly so it never touches a save file.
##
## Run: Godot --headless --script res://scripts/tests/test_activity_review_mode.gd

const Progression := preload("res://scripts/gameplay/progression_service.gd")

const ALL_IDS: Array[String] = [
	"home", "road", "church", "sari_sari_store",
	"farm", "gymnasium", "libuacan_cold_spring", "school",
]

var _failures: int = 0


func _initialize() -> void:
	var service: ProgressionService = Progression.new()
	if not service.is_ready():
		_fail("location bank did not load")
		_finish()
		return

	print("== Review mode OFF preserves sequential unlocking ==")
	ActivityReviewMode.set_test_override(false)
	var fresh: Array[String] = service.fresh_unlocked_ids()
	_check(not ActivityReviewMode.is_enabled(), "review mode reports disabled")
	_check(service.can_start_session("home", fresh), "Home remains startable")
	for location_id: String in ALL_IDS:
		if location_id == "home":
			continue
		_check(not service.can_start_session(location_id, fresh),
			"'%s' is locked on a fresh profile" % location_id)

	print("")
	print("== Review mode ON opens every known activity ==")
	ActivityReviewMode.set_test_override(true)
	_check(ActivityReviewMode.is_enabled(), "review mode reports enabled")
	var list_before: Array[String] = fresh.duplicate()
	for location_id: String in ALL_IDS:
		_check(service.can_start_session(location_id, fresh),
			"'%s' is accessible in review mode" % location_id)
	_check(fresh == list_before, "review mode did not mutate the unlocked list")
	_check(service.evaluate_access("atlantis", fresh) == Progression.Access.UNKNOWN_LOCATION,
		"an unknown id is still rejected in review mode")
	_check(not service.can_start_session("", fresh),
		"an empty id is still rejected in review mode")
	var message: String = service.access_message("school", fresh)
	_check(not message.contains("previous session"),
		"an open activity shows its instruction, not the lock message")

	print("")
	print("== Review mode OFF again restores the original rule ==")
	ActivityReviewMode.set_test_override(false)
	_check(not service.can_start_session("road", fresh),
		"Road is locked again with the switch off")
	_check(not service.can_start_session("school", fresh),
		"School is locked again with the switch off")
	# Leave the suite on the shipping rule, never on the review build.
	ActivityReviewMode.set_test_override(false)
	_finish()


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_fail(message)


func _fail(message: String) -> void:
	_failures += 1
	print("   FAIL %s" % message)


func _finish() -> void:
	if _failures == 0:
		print("RESULT: PASS - review mode opens every activity and turns off cleanly.")
	else:
		print("RESULT: FAIL - %d error(s)." % _failures)
	quit(0 if _failures == 0 else 1)
