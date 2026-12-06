extends Node
## Regression coverage for GameState legacy word_trail backfill.

const SAVE_GUARD_SCRIPT: String = "res://scripts/tests/save_guard.gd"

var _failures: int = 0
var _guard = null

func _ready() -> void:
	var guard_script: Script = load(SAVE_GUARD_SCRIPT) as Script
	if guard_script == null:
		printerr("FAIL: could not load save guard")
		get_tree().quit(1)
		return
	_guard = guard_script.new("test_gamestate_legacy_backfill")
	var gs: Node = get_node_or_null("/root/GameState")
	if gs == null:
		_fail("GameState autoload missing")
		_finish(); return
	_test_safe_int(gs)
	_test_normal_numeric(gs)
	_test_numeric_strings(gs)
	_test_null_values(gs)
	_test_unexpected_dict(gs)
	_test_unexpected_array(gs)
	_test_missing_fields(gs)
	_test_preserves_existing_canonical(gs)
	_test_preserves_valid_legacy(gs)
	_test_idempotent(gs)
	_test_fresh_profile_load(gs)
	_test_existing_profile_preservation(gs)
	_test_real_world_attempts_dict(gs)
	_finish()

func _fail(message: String) -> void:
	_failures += 1
	printerr("FAIL: %s" % message)

func _pass(message: String) -> void:
	print("PASS: %s" % message)

func _check(cond: bool, message: String) -> void:
	if cond:
		_pass(message)
	else:
		_fail(message)

func _finish() -> void:
	var guard_ok: bool = true
	if _guard != null and _guard.has_method("finish"):
		guard_ok = bool(_guard.call("finish"))
	if not guard_ok:
		_fail("SaveGuard reported a violation")
	if _failures > 0:
		printerr("RESULT: FAIL (%d)" % _failures)
		get_tree().quit(1)
	else:
		print("RESULT: PASS - legacy backfill handles malformed values safely")
		get_tree().quit(0)

func _reset(gs: Node) -> void:
	gs.call("reset_progress")
	gs.set("word_trail", {})
	gs.set("session_results", {})

func _test_safe_int(gs: Node) -> void:
	_check(int(gs.call("_safe_int", 7, 0)) == 7, "safe_int accepts int")
	_check(int(gs.call("_safe_int", 7.9, 0)) == 7, "safe_int accepts float")
	_check(int(gs.call("_safe_int", true, 0)) == 1, "safe_int accepts bool true")
	_check(int(gs.call("_safe_int", false, 5)) == 0, "safe_int accepts bool false")
	_check(int(gs.call("_safe_int", "12", 0)) == 12, "safe_int accepts numeric string")
	_check(int(gs.call("_safe_int", "  9  ", 0)) == 9, "safe_int trims numeric string")
	_check(int(gs.call("_safe_int", "3.7", 0)) == 3, "safe_int accepts decimal string")
	_check(int(gs.call("_safe_int", "", 4)) == 4, "safe_int rejects empty string")
	_check(int(gs.call("_safe_int", "abc", 4)) == 4, "safe_int rejects non-numeric string")
	_check(int(gs.call("_safe_int", null, 4)) == 4, "safe_int defaults null")
	_check(int(gs.call("_safe_int", {"a": 1}, 2)) == 2, "safe_int defaults Dictionary")
	_check(int(gs.call("_safe_int", [1, 2], 2)) == 2, "safe_int defaults Array")

func _test_normal_numeric(gs: Node) -> void:
	_reset(gs)
	gs.set("word_trail", {"road_activity4_play": {"completed": true, "score": 18, "total": 20, "attempts": 2, "missed": ["and"]}})
	gs.call("_backfill_word_trail_steps")
	var step: Dictionary = gs.call("word_trail_step", "road", "step4")
	_check(bool(step.get("completed", false)) == true, "numeric: completed")
	_check(int(step.get("correct", -1)) == 18, "numeric: correct from score")
	_check(int(step.get("total", -1)) == 20, "numeric: total")
	_check(int(step.get("attempts", -1)) == 2, "numeric: attempts preserved")
	_check(str(step.get("missed", [])) == str(["and"]), "numeric: missed preserved")

func _test_numeric_strings(gs: Node) -> void:
	_reset(gs)
	gs.set("word_trail", {"road_activity1_learn": {"completed": true, "score": "9", "total": "10", "attempts": "3", "missed": ["said"]}})
	gs.call("_backfill_word_trail_steps")
	var step: Dictionary = gs.call("word_trail_step", "road", "step1")
	_check(int(step.get("correct", -1)) == 9, "numeric strings: correct")
	_check(int(step.get("total", -1)) == 10, "numeric strings: total")
	_check(int(step.get("attempts", -1)) == 3, "numeric strings: attempts")

func _test_null_values(gs: Node) -> void:
	_reset(gs)
	gs.set("word_trail", {"road_activity2_explore": {"completed": true, "score": null, "total": null, "attempts": null, "missed": null}})
	gs.call("_backfill_word_trail_steps")
	var step: Dictionary = gs.call("word_trail_step", "road", "step2")
	_check(int(step.get("correct", -1)) == 0, "null: correct defaults to 0")
	_check(int(step.get("total", -1)) == 0, "null: total defaults to 0")
	_check(int(step.get("attempts", -1)) == 1, "null: attempts defaults to 1 (completed once)")
	_check((step.get("missed", ["x"]) as Array).is_empty(), "null: missed defaults to empty array")

func _test_unexpected_dict(gs: Node) -> void:
	_reset(gs)
	gs.set("word_trail", {"road_activity3_simulate": {"completed": true, "score": {"value": 10}, "total": {"n": 20}, "attempts": {"0": 1.0, "1": 2.0}, "missed": {"bad": true}}})
	gs.call("_backfill_word_trail_steps")
	var step: Dictionary = gs.call("word_trail_step", "road", "step3")
	_check(bool(step.get("completed", false)) == true, "dict values: completed preserved")
	_check(int(step.get("correct", -1)) == 0, "dict values: malformed score defaults safely")
	_check(int(step.get("total", -1)) == 0, "dict values: malformed total defaults safely")
	_check(int(step.get("attempts", -1)) == 1, "dict values: dict attempts fallback to 1")
	_check((step.get("missed", ["x"]) as Array).is_empty(), "dict values: malformed missed defaults")

func _test_unexpected_array(gs: Node) -> void:
	_reset(gs)
	gs.set("word_trail", {"road_activity4_play": {"completed": true, "score": [20], "total": [20], "attempts": [1, 2, 3], "missed": "not-array"}})
	gs.call("_backfill_word_trail_steps")
	var step: Dictionary = gs.call("word_trail_step", "road", "step4")
	_check(int(step.get("correct", -1)) == 0, "array values: malformed score defaults safely")
	_check(int(step.get("total", -1)) == 0, "array values: malformed total defaults safely")
	_check(int(step.get("attempts", -1)) == 1, "array values: malformed attempts fallback to 1")
	_check((step.get("missed", ["x"]) as Array).is_empty(), "array values: malformed missed defaults")

func _test_missing_fields(gs: Node) -> void:
	_reset(gs)
	gs.set("word_trail", {"road_activity1_learn": {"completed": true}})
	gs.call("_backfill_word_trail_steps")
	var step: Dictionary = gs.call("word_trail_step", "road", "step1")
	_check(int(step.get("correct", -1)) == 0, "missing fields: correct defaults")
	_check(int(step.get("total", -1)) == 0, "missing fields: total defaults")
	_check(int(step.get("attempts", -1)) == 1, "missing fields: attempts defaults to 1")
	_check((step.get("missed", ["x"]) as Array).is_empty(), "missing fields: missed defaults")

func _test_preserves_existing_canonical(gs: Node) -> void:
	_reset(gs)
	gs.set("word_trail", {"road": {"steps": {"step4": {"completed": true, "correct": 20, "total": 20, "attempts": 3, "missed": []}}}, "road_activity4_play": {"completed": true, "score": 5, "total": 20, "attempts": 1, "missed": ["we"]}})
	gs.call("_backfill_word_trail_steps")
	var step: Dictionary = gs.call("word_trail_step", "road", "step4")
	_check(int(step.get("correct", -1)) == 20, "existing canonical: correct preserved")
	_check(int(step.get("attempts", -1)) == 3, "existing canonical: attempts preserved")
	_check((step.get("missed", ["x"]) as Array).is_empty(), "existing canonical: missed preserved")

func _test_preserves_valid_legacy(gs: Node) -> void:
	_reset(gs)
	gs.set("word_trail", {"road_activity3_simulate": {"completed": true, "score": 15, "total": 20, "attempts": 2, "missed": ["help"]}})
	gs.call("_backfill_word_trail_steps")
	var step: Dictionary = gs.call("word_trail_step", "road", "step3")
	_check(int(step.get("correct", -1)) == 15, "valid legacy: correct preserved")
	_check(int(step.get("total", -1)) == 20, "valid legacy: total preserved")
	_check(int(step.get("attempts", -1)) == 2, "valid legacy: attempts preserved")
	_check(str(step.get("missed", [])) == str(["help"]), "valid legacy: missed preserved")

func _test_idempotent(gs: Node) -> void:
	_reset(gs)
	gs.set("word_trail", {"road_activity4_play": {"completed": true, "score": 20, "total": 20, "attempts": 1, "missed": []}})
	gs.call("_backfill_word_trail_steps")
	var first: Dictionary = gs.call("word_trail_step", "road", "step4").duplicate(true)
	gs.call("_backfill_word_trail_steps")
	var second: Dictionary = gs.call("word_trail_step", "road", "step4")
	_check(str(first) == str(second), "idempotent: second backfill does not change record")

func _test_fresh_profile_load(gs: Node) -> void:
	_reset(gs)
	gs.call("save_progress")
	var loaded: bool = bool(gs.call("load_progress"))
	_check(loaded, "fresh profile: load_progress succeeds after save")
	_check(gs.get("word_trail") is Dictionary, "fresh profile: word_trail is dictionary")

func _test_existing_profile_preservation(gs: Node) -> void:
	_reset(gs)
	gs.set("player_name", "Learner")
	gs.set("character_id", "boy")
	gs.set("word_trail", {"road_activity4_play": {"completed": true, "score": 20.0, "total": 20.0, "attempts": {"0": 1.0, "1": 1.0}, "missed": [], "part1_score": 10.0, "part2_score": 10.0}, "church": {"steps": {"step1": {"completed": true, "correct": 8, "total": 10, "attempts": 1, "missed": []}}}})
	gs.call("save_progress")
	var ok: bool = bool(gs.call("load_progress"))
	_check(ok, "existing profile: load_progress succeeds")
	var step: Dictionary = gs.call("word_trail_step", "road", "step4")
	_check(int(step.get("correct", -1)) == 20, "existing profile: backfilled correct preserved")
	_check(int(step.get("total", -1)) == 20, "existing profile: backfilled total preserved")
	var church_step: Dictionary = gs.call("word_trail_step", "church", "step1")
	_check(int(church_step.get("correct", -1)) == 8, "existing profile: unrelated church record preserved")
	var raw: Dictionary = gs.get("word_trail")
	var legacy: Dictionary = raw.get("road_activity4_play", {}) as Dictionary
	_check(int(legacy.get("part1_score", -1)) == 10, "existing profile: legacy extra fields preserved")
	_check(int(legacy.get("part2_score", -1)) == 10, "existing profile: legacy part2 preserved")

func _test_real_world_attempts_dict(gs: Node) -> void:
	# Exact shape from the reported production save: attempts is a per-item Dictionary.
	_reset(gs)
	gs.set("word_trail", {"road_activity4_play": {"attempt_history": ["help", "said", "and", "we", "can"], "attempts": {"0": 1.0, "1": 1.0, "10": 1.0, "11": 1.0, "12": 1.0, "13": 1.0, "14": 1.0, "15": 1.0, "16": 1.0, "17": 1.0, "18": 1.0, "19": 1.0, "2": 3.0, "3": 3.0, "4": 2.0, "5": 2.0, "6": 3.0, "7": 3.0, "8": 1.0, "9": 2.0}, "completed": true, "first_try": [], "missed": [], "part1_score": 10.0, "part2_score": 10.0, "score": 20.0, "total": 20.0}, "road": {"steps": {}}})
	gs.call("_backfill_word_trail_steps")
	var step: Dictionary = gs.call("word_trail_step", "road", "step4")
	_check(bool(step.get("completed", false)) == true, "real-world: completed")
	_check(int(step.get("correct", -1)) == 20, "real-world: correct preserved from score")
	_check(int(step.get("total", -1)) == 20, "real-world: total preserved")
	_check(int(step.get("attempts", -1)) == 1, "real-world: dict attempts safely default to 1")
	_check((step.get("missed", ["x"]) as Array).is_empty(), "real-world: missed preserved")
	var raw: Dictionary = gs.get("word_trail")
	var legacy: Dictionary = raw.get("road_activity4_play", {}) as Dictionary
	_check(int(legacy.get("part1_score", -1)) == 10, "real-world: legacy record left intact")
	_check(legacy.get("attempts") is Dictionary, "real-world: original attempts dict not overwritten")
