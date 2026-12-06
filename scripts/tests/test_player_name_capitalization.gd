extends Node
## Focused test for player-name capitalization preservation (3D Village).
##
## Run:
##   Godot --headless --path C:\Maglambing-Word-Quest --quit-after 1800 \
##       scenes/ui/test_player_name_capitalization_harness.tscn
##
## Verifies that the exact name entered at Character Select reaches the 3D Village
## welcome heading and floating player nameplate without any uppercase conversion,
## and that it survives a save/load round trip.

const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const CHAR_SELECT_SCENE: String = "res://scenes/ui/CharacterSelect.tscn"
## Synthetic names only: a real learner's registered name must never be a test fixture.
const NAMES: Array[String] = ["Mika", "jeliana", "Maria Rose", "JOHN", "Ken123"]

var _failures: int = 0
var _checks: int = 0
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("test_player_name_capitalization")
	get_tree().current_scene = null
	GameState.reset_progress()
	ActivityReviewMode.set_test_override(false)

	for name_text: String in NAMES:
		await _check_name(name_text)

	if not _save.finish():
		_failures += 1
	if _failures == 0:
		print("RESULT: PASS - player name capitalization preserved across all %d names (%d checks)." % [NAMES.size(), _checks])
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d error(s) out of %d checks." % [_failures, _checks])
	get_tree().quit(1)


func _check_name(name_text: String) -> void:
	print("== name '%s' ==" % name_text)
	# Registration writes the exact typed name through GameState.set_profile().
	_check(GameState.set_profile(name_text, "girl_1"), "'%s': set_profile succeeds" % name_text)
	_check(GameState.player_name == name_text,
		"'%s': GameState stores the exact name (got '%s')" % [name_text, GameState.player_name])

	# Character Select restores the saved name verbatim into the input field.
	await _check_char_select(name_text)

	# 3D Village welcome heading and floating nameplate.
	await _check_village(name_text)

	# Reloaded saved profile keeps the exact capitalization.
	await _check_save_round_trip(name_text)


func _check_char_select(name_text: String) -> void:
	var screen: Control = (load(CHAR_SELECT_SCENE) as PackedScene).instantiate() as Control
	if screen == null:
		_fail("'%s': CharacterSelect did not instantiate" % name_text)
		return
	add_child(screen)
	for frame: int in 5:
		await get_tree().process_frame
	var input: LineEdit = screen.find_child("NameInput", true, false) as LineEdit
	_check(input != null and input.text == name_text,
		"'%s': Character Select shows the exact name (got '%s')" % [
			name_text, "null" if input == null else input.text])
	screen.queue_free()
	await get_tree().process_frame


func _check_village(name_text: String) -> void:
	var packed: PackedScene = load(VILLAGE_SCENE) as PackedScene
	if packed == null:
		_fail("'%s': VillageWorld.tscn did not load" % name_text)
		return
	var world: Node = packed.instantiate()
	if world == null:
		_fail("'%s': VillageWorld did not instantiate" % name_text)
		return
	add_child(world)
	for frame: int in 8:
		await get_tree().process_frame

	var title: Label = world.find_child("WelcomeTitle", true, false) as Label
	var expected_welcome: String = "WELCOME, %s!" % name_text
	_check(title != null and title.text == expected_welcome,
		"'%s': village welcome reads '%s' (got '%s')" % [
			name_text, expected_welcome, "null" if title == null else title.text])

	var nameplate: Label3D = world.find_child("NameText", true, false) as Label3D
	_check(nameplate != null and nameplate.text == name_text,
		"'%s': floating nameplate reads the exact name (got '%s')" % [
			name_text, "null" if nameplate == null else nameplate.text])

	world.queue_free()
	await get_tree().process_frame


func _check_save_round_trip(name_text: String) -> void:
	GameState.set_profile(name_text, "girl_1")
	_check(GameState.save_progress(), "'%s': progress saved" % name_text)
	# Wipe the in-memory profile so the reload genuinely reads from disk.
	GameState.player_name = ""
	GameState.character_id = ""
	_check(GameState.load_progress(), "'%s': progress loaded" % name_text)
	_check(GameState.player_name == name_text,
		"'%s': reloaded save preserves exact capitalization (got '%s')" % [name_text, GameState.player_name])


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("   ok   %s" % message)
		return
	_fail(message)


func _fail(message: String) -> void:
	_failures += 1
	print("   FAIL %s" % message)
