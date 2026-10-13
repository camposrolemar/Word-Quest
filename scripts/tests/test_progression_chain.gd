extends SceneTree
## Sequential-unlock chain tests for WORD QUEST.
##
## Verifies the authoritative progression rules: a fresh save owns Home only, each
## completed session unlocks exactly the next location, and completing the final
## destination unlocks nothing further.
##
## Run: Godot --headless --script res://scripts/tests/test_progression_chain.gd

const Progression := preload("res://scripts/gameplay/progression_service.gd")

var _failures: int = 0


func _initialize() -> void:
	var service: ProgressionService = Progression.new()

	print("== Location bank ==")
	_check(service.is_ready(), "location bank loads without errors")
	if not service.is_ready():
		for message: String in service.bank_errors():
			print("   bank error: %s" % message)
		_finish()
		return
	_check(service.location_count() == 8, "exactly 8 locations are defined (got %d)" % service.location_count())

	print("")
	print("== Fresh save ==")
	var fresh: Array[String] = service.fresh_unlocked_ids()
	_check(fresh.size() == 1, "a fresh save unlocks exactly 1 location (got %d)" % fresh.size())
	_check(fresh[0] == "home", "the fresh location is 'home' (got '%s')" % fresh[0])
	_check(not service.is_journey_complete([]), "a fresh save is not journey complete")
	_check(service.current_mission_id([]) == "home", "the first mission is 'home'")

	print("")
	print("== Ordered ids ==")
	var expected_order: Array[String] = [
		"home", "road", "church", "sari_sari_store",
		"farm", "gymnasium", "libuacan_cold_spring", "school",
	]
	var actual: PackedStringArray = service.ids_in_order()
	_check(actual.size() == expected_order.size(), "ordered id count is 8 (got %d)" % actual.size())
	var order_ok: bool = true
	for index: int in mini(expected_order.size(), actual.size()):
		if actual[index] != expected_order[index]:
			order_ok = false
			print("   position %d: expected '%s', got '%s'" % [index, expected_order[index], actual[index]])
	_check(order_ok, "locations are ordered home -> school with no gaps")

	print("")
	print("== Unlock chain: each completion opens exactly the next ==")
	var completed: Array[String] = []
	var unlocked: Array[String] = service.fresh_unlocked_ids()
	for step: int in range(expected_order.size()):
		var current: String = expected_order[step]
		_check(unlocked.has(current), "step %d: '%s' is unlocked before it is played" % [step, current])

		var next_id: String = service.unlocks_on_completion(current)
		if step < expected_order.size() - 1:
			_check(next_id == expected_order[step + 1], "completing '%s' unlocks '%s'" % [current, expected_order[step + 1]])
		else:
			_check(next_id.is_empty(), "completing the final location '%s' unlocks nothing" % current)

		completed.append(current)
		unlocked = service.derive_unlocked_ids(completed)
		# Completing the final location leaves exactly 8 unlocked; there is no ninth.
		var expected_unlocked: int = mini(step + 2, expected_order.size())
		_check(unlocked.size() == expected_unlocked, "after '%s' exactly %d locations are unlocked (got %d)" % [current, expected_unlocked, unlocked.size()])

	print("")
	print("== Chain is never over-unlocked ==")
	# Deriving repeatedly from the same completion set must be idempotent, so replaying
	# a session or loading a stale save cannot open an extra location.
	var stable: Array[String] = service.derive_unlocked_ids(completed)
	for repeat: int in 5:
		stable = service.derive_unlocked_ids(completed)
	_check(stable.size() == 8, "replaying the whole chain never exceeds 8 unlocked (got %d)" % stable.size())

	print("")
	print("== Out-of-order completion cannot skip ahead ==")
	var skipped: Array[String] = ["home"]
	_check(not service.derive_unlocked_ids(skipped).has("school"), "completing only home does not unlock school")
	_check(service.derive_unlocked_ids(skipped) == ["home", "road"], "completing only home unlocks home + road")

	print("")
	print("== Journey completion ==")
	_check(service.is_journey_complete(completed), "completing all 8 marks the journey complete")
	_check(service.overall_progress_percent(completed) == 100, "overall progress reaches 100%% (got %d)" % service.overall_progress_percent(completed))
	_check(service.overall_progress_percent([]) == 0, "a fresh save reports 0%% progress (got %d)" % service.overall_progress_percent([]))

	print("")
	print("== Partial progress is derived, never invented ==")
	var half: Array[String] = ["home", "road", "church"]
	var half_percent: int = service.overall_progress_percent(half)
	_check(half_percent == 38, "3 of 8 completed reports 38%% (got %d)" % half_percent)
	_check(service.highest_completed_day(half) == 3, "highest completed day is 3 (got %d)" % service.highest_completed_day(half))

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
