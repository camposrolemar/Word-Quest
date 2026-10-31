extends SceneTree
## Save-schema migration tests for WORD QUEST.
##
## The schema moved from version 1 to version 2. The previous build discarded any save
## whose version did not match its constant, which would have silently wiped real player
## progress. These tests pin the opposite behaviour: a version 1 save must be accepted
## and converted, unknown or corrupt data must fall back safely without crashing, and
## no historical score may ever be invented.
##
## Run: Godot --headless --script res://scripts/tests/test_save_migration.gd

const SaveSystemScript := preload("res://scripts/autoload/save_system.gd")

## A representative version 1 payload as the old build would have written it.
const V1_PAYLOAD: String = '{"player_name":"Ana","character_id":"girl_1","level":3,"experience":40,"experience_to_next_level":200,"stars":5,"hearts":3,"unlocked_locations":["church"],"completed_missions":{"home":true},"competency_scores":{"EN3VWK-I-1":0.75}}'

var _failures: int = 0
## This test writes corrupt and unsupported save files on purpose. They go to a disposable
## path: before this guard existed, the fixtures were written to the real profile and then
## deleted, which is exactly how running the suite could wipe a player's progress.
var _save: TestSaveGuard = null


func _initialize() -> void:
	_save = TestSaveGuard.new("test_save_migration")
	print("== Version 1 payload migrates to version 2 ==")
	var v1: Dictionary = _parse(V1_PAYLOAD)
	_check(not v1.is_empty(), "the version 1 fixture parses")
	var migrated: Dictionary = SaveSystemScript.migrate_payload(v1, 1)
	_check(migrated.has("session_results"), "migration adds 'session_results'")
	_check(migrated.has("active_session_id"), "migration adds 'active_session_id'")
	_check(migrated.has("journey_complete"), "migration adds 'journey_complete'")

	print("")
	print("== Preserved player information ==")
	_check(str(migrated.get("player_name", "")) == "Ana", "player_name is preserved")
	_check(str(migrated.get("character_id", "")) == "girl_1", "character_id is preserved")
	_check(int(migrated.get("level", 0)) == 3, "level is preserved")
	_check(int(migrated.get("experience", 0)) == 40, "experience is preserved")
	_check(int(migrated.get("stars", 0)) == 5, "stars are preserved")
	_check(int(migrated.get("hearts", 0)) == 3, "hearts are preserved")
	_check(is_equal_approx(float(migrated.get("competency_scores", {}).get("EN3VWK-I-1", 0.0)), 0.75), "competency scores are preserved")

	print("")
	print("== Completion records migrate without inventing scores ==")
	var results: Dictionary = migrated.get("session_results", {})
	_check(results.has("home"), "the completed location has a result record")
	var home: Dictionary = results.get("home", {})
	_check(bool(home.get("completed", false)), "completion flag survives the migration")
	# Version 1 stored no score data at all. Zeros are the only honest value here.
	_check(int(home.get("best_correct", -1)) == 0, "migrated best_correct is 0, not a fabricated score (got %d)" % int(home.get("best_correct", -1)))
	_check(int(home.get("best_total", -1)) == 0, "migrated best_total is 0 (got %d)" % int(home.get("best_total", -1)))
	_check(int(home.get("best_stars", -1)) == 0, "migrated best_stars is 0, not a fabricated rating (got %d)" % int(home.get("best_stars", -1)))
	_check(int(home.get("attempts", -1)) == 0, "migrated attempts is 0, not an invented count (got %d)" % int(home.get("attempts", -1)))
	var flags: Dictionary = migrated.get("completed_missions", {})
	_check(bool(flags.get("home", false)), "the legacy boolean completion map is rebuilt")

	print("")
	print("== Migration is idempotent ==")
	var again: Dictionary = SaveSystemScript.migrate_payload(migrated, 1)
	_check(again.has("session_results"), "migrating twice is safe")
	_check(bool((again.get("session_results", {}) as Dictionary).get("home", {}).get("completed", false)), "completion survives a second migration")

	print("")
	print("== Unknown fields are carried through, not dropped ==")
	var exotic: Dictionary = _parse('{"player_name":"Ana","some_future_field":42}')
	var exotic_migrated: Dictionary = SaveSystemScript.migrate_payload(exotic, 1)
	_check(int(exotic_migrated.get("some_future_field", 0)) == 42, "an unrecognised field is carried through")

	print("")
	print("== Corrupt and unsupported saves fall back safely ==")
	_write_raw('this is not json at all')
	_check(_read_save().is_empty(), "a non-JSON save returns an empty payload instead of crashing")
	_write_raw('{"version":1,"payload":"not-a-dictionary"}')
	_check(_read_save().is_empty(), "a malformed payload returns an empty payload")
	_write_raw('{"version":99,"payload":{"player_name":"Ana"}}')
	_check(_read_save().is_empty(), "a future version is refused safely")
	_write_raw('{"version":0,"payload":{}}')
	_check(_read_save().is_empty(), "version 0 is refused safely")
	_write_raw('{"payload":{}}')
	_check(_read_save().is_empty(), "a missing version is refused safely")

	print("")
	print("== A real version 1 file is read back and migrated through the file API ==")
	_write_raw('{"version":1,"payload":%s}' % V1_PAYLOAD)
	var from_disk: Dictionary = _read_save()
	_check(not from_disk.is_empty(), "a version 1 save file is accepted, not discarded")
	_check(str(from_disk.get("player_name", "")) == "Ana", "player_name survives the file round trip")
	_check(from_disk.has("session_results"), "the file round trip yields migrated v2 fields")

	print("")
	print("== A current version 2 file is read unchanged ==")
	_write_raw('{"version":2,"payload":{"player_name":"Ana","session_results":{"home":{"completed":true,"best_correct":4,"best_total":5,"best_stars":3,"best_percent":80,"attempts":2}}}}')
	var v2_payload: Dictionary = _read_save()
	_check(not v2_payload.is_empty(), "a version 2 save is accepted")
	var stored: Dictionary = v2_payload.get("session_results", {}).get("home", {})
	_check(int(stored.get("best_correct", 0)) == 4, "version 2 scores are read back intact")
	_check(int(stored.get("attempts", 0)) == 2, "version 2 attempt counts are read back intact")

	_finish()


func _parse(text: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(text)
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


## A SaveSystem instance pointed at this run's disposable file, so the fixtures below are
## written and read next to each other without ever touching the real profile. The instance is
## a Node, not RefCounted, so it is freed before returning; otherwise each corrupt-fixture read
## leaves an orphan node for the runner to report at exit.
func _read_save() -> Dictionary:
	var reader: Node = SaveSystemScript.new()
	reader.set("save_path", _save.path)
	var payload: Dictionary = reader.read_save()
	reader.free()
	return payload


func _write_raw(contents: String) -> void:
	var file: FileAccess = FileAccess.open(_save.path, FileAccess.WRITE)
	if file == null:
		_failures += 1
		print("   FAIL could not write the test save file")
		return
	file.store_string(contents)
	file.close()


func _check(condition: bool, label: String) -> void:
	if condition:
		print("   ok   %s" % label)
		return
	_failures += 1
	print("   FAIL %s" % label)


func _finish() -> void:
	print("")
	if not _save.finish():
		_failures += 1
	if _failures == 0:
		print("RESULT: PASS - 0 error(s).")
		quit(0)
		return
	print("RESULT: FAIL - %d error(s)." % _failures)
	quit(1)
