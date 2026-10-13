extends SceneTree
## Replay and best-score tests for WORD QUEST.
##
## A learner may replay any completed location. Replay must never lower a stored best
## score, best star rating, or best percentage, must keep completion true, and must
## move the attempt counter exactly once per recorded attempt.
##
## Run: Godot --headless --script res://scripts/tests/test_replay_best_score.gd

const Progression := preload("res://scripts/gameplay/progression_service.gd")

var _failures: int = 0


func _initialize() -> void:
	var service: ProgressionService = Progression.new()
	if not service.is_ready():
		_failures += 1
		print("   FAIL location bank did not load")
		_finish()
		return

	print("== Star thresholds ==")
	_check(service.stars_for_score(5, 5) == 3, "5/5 earns 3 stars")
	_check(service.stars_for_score(9, 10) == 3, "90% earns 3 stars")
	_check(service.stars_for_score(8, 10) == 2, "80% earns 2 stars")
	_check(service.stars_for_score(7, 10) == 2, "70% earns 2 stars")
	_check(service.stars_for_score(6, 10) == 1, "60% earns 1 star")
	_check(service.stars_for_score(5, 10) == 1, "50% earns 1 star")
	_check(service.stars_for_score(4, 10) == 0, "40% earns 0 stars")
	_check(service.stars_for_score(0, 0) == 0, "an empty session earns 0 stars")

	print("")
	print("== First attempt records results ==")
	var first: Dictionary = service.merge_attempt({}, 5, 5)
	_check(bool(first.get("completed", false)), "a finished attempt marks the session completed")
	_check(int(first.get("best_correct", 0)) == 5, "best_correct is 5")
	_check(int(first.get("best_stars", 0)) == 3, "best_stars is 3")
	_check(int(first.get("best_percent", 0)) == 100, "best_percent is 100")
	_check(int(first.get("attempts", 0)) == 1, "attempts is 1")

	print("")
	print("== A worse replay never lowers a best ==")
	var worse: Dictionary = service.merge_attempt(first, 2, 5)
	_check(int(worse.get("best_correct", 0)) == 5, "best_correct stays at 5 (got %d)" % int(worse.get("best_correct", 0)))
	_check(int(worse.get("best_stars", 0)) == 3, "best_stars stays at 3 (got %d)" % int(worse.get("best_stars", 0)))
	_check(int(worse.get("best_percent", 0)) == 100, "best_percent stays at 100 (got %d)" % int(worse.get("best_percent", 0)))
	_check(bool(worse.get("completed", false)), "completed stays true")
	_check(int(worse.get("attempts", 0)) == 2, "attempts increments to exactly 2")

	print("")
	print("== A better replay raises a best ==")
	var better: Dictionary = service.merge_attempt(worse, 4, 5)
	_check(int(better.get("best_correct", 0)) == 5, "best_correct is still the maximum, 5 (got %d)" % int(better.get("best_correct", 0)))
	_check(int(better.get("best_stars", 0)) == 3, "best_stars stays at 3 (got %d)" % int(better.get("best_stars", 0)))
	_check(int(better.get("attempts", 0)) == 3, "attempts increments to exactly 3")

	var improved_from_low: Dictionary = service.merge_attempt({}, 2, 5)
	improved_from_low = service.merge_attempt(improved_from_low, 5, 5)
	_check(int(improved_from_low.get("best_correct", 0)) == 5, "best_correct improves from 2 to 5 (got %d)" % int(improved_from_low.get("best_correct", 0)))
	_check(int(improved_from_low.get("best_stars", 0)) == 3, "best_stars improves from 1 to 3 (got %d)" % int(improved_from_low.get("best_stars", 0)))

	print("")
	print("== Percent is derived from the best pair, not the latest run ==")
	var long_session: Dictionary = service.merge_attempt({}, 1, 4)
	_check(int(long_session.get("best_percent", 0)) == 25, "1/4 records 25%% (got %d)" % int(long_session.get("best_percent", 0)))
	var replay_short: Dictionary = service.merge_attempt(long_session, 0, 4)
	_check(int(replay_short.get("best_percent", 0)) == 25, "a 0/4 replay leaves the percentage at 25%% (got %d)" % int(replay_short.get("best_percent", 0)))

	print("")
	print("== Many replays stay consistent ==")
	var churn: Dictionary = {}
	# Scores cycle 0,2,4,0,2,4,... so the peak this sequence can reach is 4/6.
	for round_index: int in 10:
		churn = service.merge_attempt(churn, (round_index * 2) % 6, 6)
	_check(int(churn.get("attempts", 0)) == 10, "ten replays produce exactly 10 attempts (got %d)" % int(churn.get("attempts", 0)))
	_check(int(churn.get("best_correct", 0)) == 4, "best_correct peaks at the best score in the churn (got %d)" % int(churn.get("best_correct", 0)))
	_check(int(churn.get("best_stars", 0)) == 1, "best_stars holds the peak rating from that score (got %d)" % int(churn.get("best_stars", 0)))
	# A later perfect run must lift both values.
	churn = service.merge_attempt(churn, 6, 6)
	_check(int(churn.get("best_correct", 0)) == 6, "a later perfect run raises best_correct to 6 (got %d)" % int(churn.get("best_correct", 0)))
	_check(int(churn.get("best_stars", 0)) == 3, "a later perfect run raises best_stars to 3 (got %d)" % int(churn.get("best_stars", 0)))
	_check(int(churn.get("attempts", 0)) == 11, "the perfect run makes exactly 11 attempts (got %d)" % int(churn.get("attempts", 0)))

	print("")
	print("== Replay does not unlock further locations ==")
	var completed: Array[String] = ["home"]
	var after_one: Array[String] = service.derive_unlocked_ids(completed)
	for replay: int in 3:
		after_one = service.derive_unlocked_ids(completed)
	_check(after_one.size() == 2, "replaying home still unlocks exactly home + road (got %d)" % after_one.size())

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
