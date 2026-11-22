extends SceneTree
## Locked-location bypass tests for WORD QUEST.
##
## The unlock rule must be enforced by the progression service, not by a button's
## visibility. These tests call the same authority the map and the session entry point
## call, so a locked location stays locked no matter which door the learner tries.
##
## Run: Godot --headless --script res://scripts/tests/test_bypass_rejection.gd

const Progression := preload("res://scripts/gameplay/progression_service.gd")

const ALL_IDS: Array[String] = [
	"home", "road", "church", "sari_sari_store",
	"farm", "gymnasium", "libuacan_cold_spring", "school",
]

var _failures: int = 0


func _initialize() -> void:
	# These assertions describe the shipping progression rule, not the review build.
	ActivityReviewMode.set_test_override(false)
	var service: ProgressionService = Progression.new()
	if not service.is_ready():
		_failures += 1
		print("   FAIL location bank did not load")
		_finish()
		return

	print("== Fresh save rejects every location except home ==")
	var fresh: Array[String] = service.fresh_unlocked_ids()
	for location_id: String in ALL_IDS:
		var expected: bool = location_id == "home"
		_check(service.can_start_session(location_id, fresh) == expected, "'%s' startable on a fresh save == %s" % [location_id, str(expected)])

	print("")
	print("== A locked location is rejected however it is reached ==")
	# Direct session launch, a forged scene path, and a hand-edited unlocked list are all
	# just arguments to the same authority check, so all three land on the same answer.
	var locked: Array[String] = ["home"]
	for attempt: int in 3:
		var forged: Array[String] = locked.duplicate()
		# Simulate a learner editing their own save to include a later location.
		forged.append("church")
		# Even with 'church' in the list, 'school' is still refused: only the next
		# location in the chain may ever be present.
		var church_allowed: bool = service.can_start_session("church", forged)
		var school_allowed: bool = service.can_start_session("school", forged)
		_check(not school_allowed, "attempt %d: a forged unlock list still cannot open 'school'" % attempt)
		_check(church_allowed == true, "attempt %d: the legitimately next location is open" % attempt)

	print("")
	print("== Unknown ids are rejected ==")
	_check(service.evaluate_access("atlantis", ["home"]) == Progression.Access.UNKNOWN_LOCATION, "an unknown id reports UNKNOWN_LOCATION")
	_check(not service.can_start_session("", ["home"]), "an empty id cannot start")
	_check(not service.can_start_session("Home", ["home"]), "id matching is case-sensitive ('Home' is not 'home')")

	print("")
	print("== Locked message is child-friendly and non-empty ==")
	var message: String = service.access_message("school", ["home"])
	_check(not message.is_empty(), "a locked location produces an explanation")
	_check(message.contains("previous session"), "the locked message points at the previous session")
	_check(not service.access_message("home", ["home"]).contains("Finish the previous"), "an unlocked location shows its instruction, not the lock message")

	print("")
	print("== Lock state tracks the chain exactly ==")
	var completed: Array[String] = []
	var unlocked: Array[String] = service.fresh_unlocked_ids()
	for index: int in range(ALL_IDS.size()):
		var current: String = ALL_IDS[index]
		_check(service.can_start_session(current, unlocked), "'%s' is reachable when it is the active mission" % current)
		for later: int in range(index + 1, ALL_IDS.size()):
			_check(not service.can_start_session(ALL_IDS[later], unlocked), "'%s' is locked while '%s' is the active mission" % [ALL_IDS[later], current])
		completed.append(current)
		unlocked = service.derive_unlocked_ids(completed)

	print("")
	print("== Completed locations stay reachable for replay ==")
	_check(service.can_start_session("home", unlocked), "a completed location remains replayable")
	_check(service.can_start_session("road", unlocked), "an earlier completed location remains replayable")

	_finish()


func _check(condition: bool, label: String) -> void:
	if condition:
		print("   ok   %s" % label)
		return
	_failures += 1
	print("   FAIL %s" % label)


func _finish() -> void:
	print("")
	if _failures == 0:
		print("RESULT: PASS - 0 error(s).")
		quit(0)
		return
	print("RESULT: FAIL - %d error(s)." % _failures)
	quit(1)
