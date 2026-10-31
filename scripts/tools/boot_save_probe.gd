extends Node
## Startup save-loading probe. Runs as a normal game scene so the autoload chain
## (SaveSystem -> GameState) boots exactly as it does for a player, then compares the
## in-memory GameState against the payload on disk. READ-ONLY: it never writes, resets
## or repairs anything; a mismatch is reported, not fixed.
##
##   godot --headless --path . --scene res://scenes/tools/boot_save_probe.tscn

var _failures: int = 0


func _ready() -> void:
	print("PROBE save_path = %s" % SaveSystem.save_path)
	var on_disk: Dictionary = SaveSystem.read_save()
	if on_disk.is_empty():
		print("PROBE RESULT: FAIL - the save file exists at boot but produced no payload")
		get_tree().quit(1)
		return

	_check(str(GameState.player_name) == str(on_disk.get("player_name", "")),
		"player_name matches disk ('%s' vs '%s')" % [GameState.player_name, str(on_disk.get("player_name", ""))])
	_check(str(GameState.character_id) == str(on_disk.get("character_id", "")),
		"character_id matches disk ('%s' vs '%s')" % [GameState.character_id, str(on_disk.get("character_id", ""))])
	_check(GameState.level == int(on_disk.get("level", -1)),
		"level matches disk (%d vs %d)" % [GameState.level, int(on_disk.get("level", -1))])
	_check(GameState.experience == int(on_disk.get("experience", -1)),
		"experience matches disk (%d vs %d)" % [GameState.experience, int(on_disk.get("experience", -1))])
	_check(GameState.stars == int(on_disk.get("stars", -1)),
		"stars match disk (%d vs %d)" % [GameState.stars, int(on_disk.get("stars", -1))])
	_check(GameState.hearts == int(on_disk.get("hearts", -1)),
		"hearts match disk (%d vs %d)" % [GameState.hearts, int(on_disk.get("hearts", -1))])
	_check(str(GameState.completed_missions) == str(on_disk.get("completed_missions", {})),
		"completed_missions match disk")
	_check(str(GameState.unlocked_locations) == str(on_disk.get("unlocked_locations", [])),
		"unlocked_locations match disk (%s vs %s)" % [str(GameState.unlocked_locations), str(on_disk.get("unlocked_locations", []))])
	_check(str(GameState.session_results) == str(on_disk.get("session_results", {})),
		"session_results match disk")
	_check(GameState.has_profile(), "a profile is available to every screen after boot")

	if _failures == 0:
		print("PROBE RESULT: PASS - saved progress restored at startup, nothing overwritten")
		get_tree().quit(0)
		return
	print("PROBE RESULT: FAIL - %d mismatch(es) between memory and disk" % _failures)
	get_tree().quit(1)


func _check(condition: bool, label: String) -> void:
	if condition:
		print("PROBE ok   %s" % label)
		return
	_failures += 1
	print("PROBE FAIL %s" % label)
