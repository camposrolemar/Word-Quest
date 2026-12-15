extends SceneTree
## Regression cover for progress persistence across the MAP <-> DESTINATION <-> ACTIVITY
## round trip.
##
## The failure this pins down: `GameState.apply_save()` replaces `unlocked_locations`
## with `ProgressionService.derive_unlocked_ids(completed_ids)`, and that derivation used
## to walk only the sequential chain from Home. A location completed out of order -- which
## review mode and direct access allow -- was therefore dropped from the unlocked set even
## though its completion was still stored. Returning to the map (or restarting) then made
## earned progress look reset.
##
## Every check runs on a disposable save directory supplied by the runner
## (`-- --test-save-dir=...`); the player's profile is never opened.
##
## Run:
##   Godot --headless --path <project> --script res://scripts/tests/test_progress_persistence_navigation.gd `
##       -- --test-save-dir=user://__test_saves__/progress_persistence/local

var _gs: Node = null
var _save: Node = null
var _failures: int = 0


func _initialize() -> void:
	# The suite runner instantiates this script as a detached SceneTree, so `root`
	# is not the game tree; the real autoloads live on the main loop.
	var loop: SceneTree = Engine.get_main_loop() as SceneTree
	_gs = loop.root.get_node_or_null("GameState") if loop != null else null
	_save = loop.root.get_node_or_null("SaveSystem") if loop != null else null
	if _gs == null or _save == null:
		_failures += 1
		print("RESULT: FAIL - GameState/SaveSystem autoloads are unavailable.")
		quit(1)
		return

	_test_existing_progress_survives_map()
	_test_completed_destination_stays_unlocked()
	_test_activity_completion_persists()
	_test_replay_preserves_best()
	_test_restart_round_trip()
	_test_navigation_stress()
	_test_session7_integration()
	_test_new_game()

	print("")
	if _failures == 0:
		print("RESULT: PASS - progress survives map returns, reloads, replays and navigation stress.")
		quit(0)
		return
	print("RESULT: FAIL - %d progress persistence error(s)." % _failures)
	quit(1)


# -----------------------------------------------------------------------------
# Fixtures
# -----------------------------------------------------------------------------

func _fresh() -> void:
	_gs.call("reset_progress")
	_gs.call("set_profile", "TEST_PLAYER_ONLY", "boy")


## The map return / restart shape: the current state is written, then a process that
## knows nothing (defaults) loads it back through the real apply_save() path.
func _round_trip() -> Dictionary:
	_gs.call("save_progress")
	var payload: Dictionary = _save.call("read_save")
	_gs.call("reset_progress")
	_gs.call("apply_save", payload)
	return payload


func _snapshot() -> Dictionary:
	return {
		"player_name": str(_gs.get("player_name")),
		"character_id": str(_gs.get("character_id")),
		"stars": int(_gs.get("stars")),
		"unlocked": Array(_gs.get("unlocked_locations")),
		"completed": (_gs.get("completed_missions") as Dictionary).duplicate(true),
		"results": (_gs.get("session_results") as Dictionary).duplicate(true),
		# JSON stores numbers as floats; compare the semantic progress fields so a
		# 1 -> 1.0 representation change is not reported as lost progress.
		"trail": _trail_summary(),
		"has_position": bool(_gs.get("has_saved_position")),
		"world_id": str(_gs.get("player_world_id")),
	}


func _trail_summary() -> Dictionary:
	var summary: Dictionary = {}
	var trail: Dictionary = _gs.get("word_trail") as Dictionary
	for location_key: Variant in trail:
		var entry: Variant = trail[location_key]
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var steps: Variant = (entry as Dictionary).get("steps", {})
		if typeof(steps) != TYPE_DICTIONARY:
			continue
		for step_key: Variant in steps:
			var record: Variant = steps[step_key]
			if typeof(record) != TYPE_DICTIONARY:
				continue
			var data: Dictionary = record
			summary["%s/%s" % [str(location_key), str(step_key)]] = {
				"completed": bool(data.get("completed", false)),
				"correct": int(data.get("correct", 0)),
				"total": int(data.get("total", 0)),
				"attempts": int(data.get("attempts", 0)),
				"missed": Array(data.get("missed", [])),
			}
	return summary


func _check(condition: bool, label: String) -> void:
	if condition:
		print("   ok   %s" % label)
		return
	_failures += 1
	print("   FAIL %s" % label)


# -----------------------------------------------------------------------------
# 1. Existing progress survives GO TO MAP
# -----------------------------------------------------------------------------

func _test_existing_progress_survives_map() -> void:
	print("")
	print("== 1. Existing progress survives GO TO MAP ==")
	_fresh()
	_gs.call("record_attempt", "home", 20, 20)
	_gs.call("record_attempt", "road", 20, 20)
	var before: Dictionary = _snapshot()
	var payload: Dictionary = _round_trip()
	_check(payload.has("player_name") and payload.has("word_trail"),
		"the round trip wrote a complete save payload")
	var after: Dictionary = _snapshot()
	_check(bool((after["completed"] as Dictionary).get("home", false)),
		"Home stays completed after returning to the map")
	_check(bool((after["completed"] as Dictionary).get("road", false)),
		"Road stays completed after returning to the map")
	_check((after["unlocked"] as Array).has("road"),
		"Road stays unlocked after returning to the map")
	_check(int(after["stars"]) == int(before["stars"]),
		"stars are unchanged (%d -> %d)" % [int(before["stars"]), int(after["stars"])])
	_check(str(after["player_name"]) == str(before["player_name"]),
		"the player profile is unchanged")


# -----------------------------------------------------------------------------
# 2. Unlocked destinations remain unlocked (the reproduced failure)
# -----------------------------------------------------------------------------

func _test_completed_destination_stays_unlocked() -> void:
	print("")
	print("== 2. A completed destination remains unlocked ==")
	_fresh()
	# Review mode / direct access: Road finished before Home.
	_gs.call("record_attempt", "road", 20, 20)
	var unlocked_now: Array = Array(_gs.get("unlocked_locations"))
	_check(unlocked_now.has("road"),
		"Road is unlocked immediately after being completed (got %s)" % str(unlocked_now))
	_check(unlocked_now.has("church"),
		"completing Road still unlocks Church (got %s)" % str(unlocked_now))
	_round_trip()
	var unlocked_after: Array = Array(_gs.get("unlocked_locations"))
	_check(unlocked_after.has("road"),
		"Road is still unlocked after the save reloads (got %s)" % str(unlocked_after))
	_check((_gs.get("completed_missions") as Dictionary).has("road"),
		"Road's completion record survives the reload")


# -----------------------------------------------------------------------------
# 3. Activity completion persists
# -----------------------------------------------------------------------------

func _test_activity_completion_persists() -> void:
	print("")
	print("== 3. Activity completion persists ==")
	_fresh()
	_gs.call("record_word_trail_step", "libuacan_cold_spring", "step2", 20, 20, ["we"])
	_round_trip()
	var record: Dictionary = _gs.call("word_trail_step", "libuacan_cold_spring", "step2")
	_check(bool(record.get("completed", false)), "EXPLORE completion survives the reload")
	_check(int(record.get("correct", 0)) == 20, "EXPLORE score survives the reload")
	_check(int(record.get("total", 0)) == 20, "EXPLORE total survives the reload")
	_check((record.get("missed", []) as Array).has("we"), "EXPLORE missed words survive the reload")


# -----------------------------------------------------------------------------
# 4. Replay preserves the best score
# -----------------------------------------------------------------------------

func _test_replay_preserves_best() -> void:
	print("")
	print("== 4. Replay preserves the best score ==")
	_fresh()
	_gs.call("record_attempt", "road", 20, 20)
	var best_stars: int = int(_gs.call("best_stars", "road"))
	_gs.call("record_attempt", "road", 10, 20)
	_check(int(_gs.call("best_correct", "road")) == 20,
		"a weaker replay keeps best_correct 20 (got %d)" % int(_gs.call("best_correct", "road")))
	_check(int(_gs.call("best_stars", "road")) == best_stars,
		"a weaker replay keeps the best stars")
	_check(int(_gs.call("attempts_for", "road")) == 2,
		"the attempt counter still increments (got %d)" % int(_gs.call("attempts_for", "road")))
	_round_trip()
	_check(int(_gs.call("best_correct", "road")) == 20, "the best score survives the reload")


# -----------------------------------------------------------------------------
# 5. Restart persistence
# -----------------------------------------------------------------------------

func _test_restart_round_trip() -> void:
	print("")
	print("== 5. Restart persistence ==")
	_fresh()
	_gs.call("record_attempt", "home", 20, 20)
	_gs.call("record_attempt", "road", 18, 20)
	_gs.call("record_word_trail_step", "libuacan_cold_spring", "step2", 20, 20, [])
	_gs.call("save_player_position", Vector3(3.0, 1.5, -12.0), 0.75, "village_world")
	var before: Dictionary = _snapshot()
	_round_trip()
	var after: Dictionary = _snapshot()
	for key: String in ["player_name", "character_id", "stars", "unlocked",
			"completed", "results", "trail", "has_position", "world_id"]:
		if before[key] != after[key]:
			print("   DIFF %s before=%s after=%s" % [key, str(before[key]), str(after[key])])
		_check(before[key] == after[key], "restart keeps '%s' identical" % key)


# -----------------------------------------------------------------------------
# 6. Navigation stress
# -----------------------------------------------------------------------------

func _test_navigation_stress() -> void:
	print("")
	print("== 6. Repeated MAP -> ACTIVITY -> MAP round trips ==")
	_fresh()
	_gs.call("record_attempt", "home", 20, 20)
	var last_stars: int = int(_gs.get("stars"))
	for cycle: int in 8:
		_gs.call("record_word_trail_step", "libuacan_cold_spring", "step2", 20, 20, [])
		_round_trip()
		var stars_now: int = int(_gs.get("stars"))
		_check(stars_now >= last_stars, "cycle %d never loses stars (%d -> %d)"
			% [cycle + 1, last_stars, stars_now])
		last_stars = stars_now
		_check(Array(_gs.get("unlocked_locations")).has("road"),
			"cycle %d keeps Road unlocked" % (cycle + 1))
		_check(bool(_gs.call("word_trail_step_completed", "libuacan_cold_spring", "step2")),
			"cycle %d keeps the EXPLORE record" % (cycle + 1))


# -----------------------------------------------------------------------------
# 7. Session 7 integration
# -----------------------------------------------------------------------------

func _test_session7_integration() -> void:
	print("")
	print("== 7. Session 7 LEARN/EXPLORE/SIMULATE/PLAY ==")
	_fresh()
	var steps: Array[String] = ["step1", "step2", "step3", "step4"]
	for step_id: String in steps:
		_gs.call("record_word_trail_step", "libuacan_cold_spring", step_id, 20, 20, [])
	_gs.call("record_attempt", "libuacan_cold_spring", 20, 20)
	_round_trip()
	for step_id: String in steps:
		_check(bool(_gs.call("word_trail_step_completed", "libuacan_cold_spring", step_id)),
			"Session 7 %s survives the reload" % step_id)
	_check(bool(_gs.call("word_trail_completed", "libuacan_cold_spring")),
		"the finished Libuacan trail is recognised")
	_check(Array(_gs.get("unlocked_locations")).has("libuacan_cold_spring"),
		"the completed Libuacan destination stays unlocked")
	# Activity 2 and Activity 3 records are independent.
	var explore: Dictionary = _gs.call("word_trail_step", "libuacan_cold_spring", "step2")
	var simulate: Dictionary = _gs.call("word_trail_step", "libuacan_cold_spring", "step3")
	_check(bool(explore.get("completed", false)) and bool(simulate.get("completed", false)),
		"EXPLORE and SIMULATE records coexist")


# -----------------------------------------------------------------------------
# 8. New Game remains intentional
# -----------------------------------------------------------------------------

func _test_new_game() -> void:
	print("")
	print("== 8. Intentional new game ==")
	_fresh()
	_check(Array(_gs.get("unlocked_locations")) == ["home"],
		"a fresh game owns exactly Home")
	_check((_gs.get("completed_missions") as Dictionary).is_empty(),
		"a fresh game has no completed missions")
	_round_trip()
	_check(Array(_gs.get("unlocked_locations")) == ["home"],
		"a fresh game stays fresh after a reload")
	_check((_gs.get("completed_missions") as Dictionary).is_empty(),
		"a reload does not invent completed missions")
