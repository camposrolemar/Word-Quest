extends Node
## Read-only proof for a real profile, in one of two sanctioned shapes:
##  * FIXTURE (what the suite uses): a COPY of the production profile lives inside
##    the isolated test tree and is opened through `--test-save-dir`. The live
##    production save is never opened.
##  * STANDALONE (`--allow-production-read`): explicit read-only access to the
##    real profile for a manual check. Writes stay locked.
##
## The probe prints only hashes, sizes and booleans -- never the learner's name.
##
##   godot --headless --path <project> --quit-after 600 \
##       res://scenes/tests/production_readonly_probe.tscn \
##       -- --test-save-dir=user://__test_saves__/<suite>/<run>/production_fixture \
##          --expect-size=<n> --expect-sha=<hex>
##   godot --headless --path <project> --quit-after 600 \
##       res://scenes/tests/production_readonly_probe.tscn -- --allow-production-read

const SaveSystemScript := preload("res://scripts/autoload/save_system.gd")
const PRODUCTION_PATH: String = "user://word_quest_save.json"
const SYNTHETIC_NAME: String = "TEST_PLAYER_ONLY"

var _failures: int = 0


func _ready() -> void:
	await get_tree().process_frame
	var path: String = str(SaveSystem.save_path)
	print("EFFECTIVE_SAVE_PATH=%s" % path)
	print("MODE test_mode=%s isolated=%s writes_locked=%s prod_ro=%s" % [
		str(SaveSystem.is_test_mode()), str(SaveSystem.test_isolated()),
		str(SaveSystem.writes_locked), str(SaveSystem.production_read_only)])
	var expect_size: int = -1
	var expect_sha: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--expect-size="):
			expect_size = int(arg.trim_prefix("--expect-size="))
		elif arg.begins_with("--expect-sha="):
			expect_sha = arg.trim_prefix("--expect-sha=").strip_edges()

	if SaveSystem.uses_production_save():
		print("PROBE SOURCE=production")
		_check(not SaveSystem.is_test_mode(),
			"a standalone probe is not in isolated test mode")
		_check(SaveSystem.production_read_only,
			"the standalone probe is explicitly read-only")
		_check(SaveSystem.writes_locked,
			"writes stay refused on this read-only launch")
	else:
		print("PROBE SOURCE=fixture")
		_check(SaveSystem.test_isolated(),
			"the fixture probe runs isolated in the test tree")
		_check(not SaveSystem.uses_production_save(),
			"the fixture probe never opens the production save")
		var snapshot: Dictionary = SaveSystemScript.fingerprint_file(path)
		print("FIXTURE_FINGERPRINT size=%d sha=%s" % [
			int(snapshot.get("size", 0)), str(snapshot.get("sha256", ""))])
		if expect_size >= 0:
			_check(int(snapshot.get("size", 0)) == expect_size,
				"the fixture has the copied size")
		if not expect_sha.is_empty():
			_check(str(snapshot.get("sha256", "")) == expect_sha,
				"the fixture has the copied hash")

	var payload: Dictionary = SaveSystem.read_save()
	_check(not payload.is_empty(), "the profile is readable and valid")
	var stored_name: String = str(payload.get("player_name", ""))
	_check(not stored_name.is_empty(), "the profile carries a registered learner name")
	# This is the point of the check: the shipped boot path restored that profile by itself.
	_check(GameState.player_name == stored_name, "the running game loaded that same profile")
	_check(GameState.character_id == str(payload.get("character_id", "")),
		"the selected character came from the same profile")
	_check(GameState.has_profile(), "a profile is available to every screen after boot")
	_check(stored_name != SYNTHETIC_NAME, "no synthetic test profile replaced the real one")
	print("PROBE learner name fingerprint: %s" % _hash(stored_name))
	_finish()


static func _hash(text: String) -> String:
	var context: HashingContext = HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(text.to_utf8_buffer())
	return context.finish().hex_encode().substr(0, 12)


func _check(condition: bool, label: String) -> void:
	if condition:
		print("   ok   %s" % label)
		return
	_failures += 1
	print("   FAIL %s" % label)


func _finish() -> void:
	print("")
	if _failures == 0:
		print("PROBE RESULT: PASS")
		get_tree().quit(0)
		return
	print("PROBE RESULT: FAIL - %d error(s)" % _failures)
	get_tree().quit(1)
