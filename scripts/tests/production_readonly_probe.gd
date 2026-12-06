extends Node
## Read-only proof that a real game launch still loads the player's production profile.
##
## Runs as a *scene*, not as a `--script`, so the autoload chain boots exactly as it does for a
## player: `SaveSystem` resolves the production path, `GameState._ready()` loads it, and this
## probe then compares memory against disk. It is started with `-- --allow-production-read`,
## which makes the save layer permit reads of the production profile while keeping every write
## locked. The probe itself never calls a save method.
##
## Every reported value is a hash or a boolean, so a test log never contains the learner's name.
##
##   godot --headless --path <project> --quit-after 600 \
##       res://scenes/tests/production_readonly_probe.tscn -- --allow-production-read

const PRODUCTION_PATH: String = "user://word_quest_save.json"
const SYNTHETIC_NAME: String = "TEST_PLAYER_ONLY"

var _failures: int = 0


func _ready() -> void:
	_check(str(SaveSystem.save_path) == PRODUCTION_PATH,
		"a plain launch resolves the production save path")
	_check(not SaveSystem.is_test_mode(), "a plain launch is not in isolated test mode")
	_check(SaveSystem.writes_locked, "writes stay refused on this read-only launch")
	_check(SaveSystem.uses_production_save(), "the open save IS the production save")

	var snapshot: Dictionary = SaveSystem.production_fingerprint()
	print("PROBE production save: %s" % SaveSystem.describe_fingerprint(snapshot))
	if not bool(snapshot.get("exists", false)):
		print("PROBE RESULT: PASS - no production profile exists on this machine")
		get_tree().quit(0)
		return

	var payload: Dictionary = SaveSystem.read_save()
	_check(not payload.is_empty(), "the production save is readable and valid")
	var stored_name: String = str(payload.get("player_name", ""))
	_check(not stored_name.is_empty(), "the production save carries a registered learner name")
	# This is the point of the check: the shipped boot path restored that profile by itself.
	_check(GameState.player_name == stored_name, "the running game loaded that same profile")
	_check(GameState.character_id == str(payload.get("character_id", "")),
		"the selected character came from the production save")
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
