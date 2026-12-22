extends Node
## Focused regression test for the first-launch registration gate.
##
## It runs as SEVERAL separate Godot processes that share one isolated save
## directory, so persistence is proven across real launches instead of by
## reopening a scene in the same process. TestSaveGuard is deliberately NOT used:
## it deletes the save on entry, which is exactly the data this test must carry
## between launches. Isolation still comes from SaveSystem itself
## (`-- --test-save-dir=...`): every read and write outside
## `user://__test_saves__/` is refused.
##
##   & "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" --quit-after 30000 `
##       res://scenes/tests/test_profile_registration_gate_harness.tscn `
##       -- --test-save-dir=user://__test_saves__/profile_gate/boy --phase=register_boy
##   ... same directory ... --phase=return_boy
##   ... user://__test_saves__/profile_gate/girl ... --phase=girl_register
##   ... same directory ... --phase=girl_return
##   ... user://__test_saves__/profile_gate/incomplete ... --phase=incomplete_seed
##   ... same directory ... --phase=incomplete_verify
##   ... user://__test_saves__/profile_gate/failure ... --phase=save_failure
##
## The "first launch" phases clear the isolated save first, so a re-run is
## deterministic. "Returning" phases never clear anything: that is the point.

const TITLE_SCENE: String = "res://scenes/ui/TitleScreen.tscn"
const CHARACTER_SELECT_SCENE: String = "res://scenes/ui/CharacterSelect.tscn"
const HUB_SCENE: String = "res://scenes/ui/PlayerHub.tscn"
const MAX_SETTLE_FRAMES: int = 1200

var _failures: int = 0
var _phase: String = ""
var _checks: int = 0
## Set by node_added: proves whether CharacterSelect was ever instantiated.
var _character_select_seen: bool = false


func _ready() -> void:
	_phase = str(_args().get("phase", "register_boy"))
	print("REGISTRATION GATE | phase=%s | save=%s" % [_phase, SaveSystem.save_path])
	if SaveSystem.uses_production_save():
		_fail("not save-isolated: refusing to touch the player's real profile")
		_finish()
		return
	get_tree().node_added.connect(_on_node_added)
	match _phase:
		"register_boy": await _register_boy()
		"return_boy": await _return_boy()
		"girl_register": await _girl_register()
		"girl_return": await _girl_return()
		"incomplete_seed": await _incomplete_seed()
		"incomplete_verify": await _incomplete_verify()
		"save_failure": await _save_failure()
		_:
			_fail("unknown phase '%s'" % _phase)
	_finish()


# -----------------------------------------------------------------------------
# Phases
# -----------------------------------------------------------------------------

## A + B: a fresh install has no completed profile, PLAY opens registration, and
## START with a valid name and Boy persists the profile before the hub opens.
func _register_boy() -> void:
	_reset_isolated_profile()
	_check(not GameState.has_completed_profile(), "fresh install: no completed profile")
	_check(not GameState.has_profile(), "fresh install: no profile at all")
	var title: Node = await _open_scene(TITLE_SCENE)
	if title == null:
		return
	_check(str(title.call("_play_target")) == CHARACTER_SELECT_SCENE,
		"PLAY targets CharacterSelect before registration")
	var play: Button = title.get_node_or_null("ButtonContainer/PlayButton") as Button
	_check(play != null, "TitleScreen exposes the PLAY button")
	if play == null:
		return
	play.pressed.emit()
	_check(await _await_scene(CHARACTER_SELECT_SCENE), "PLAY reached CharacterSelect")
	_check(_character_select_seen, "CharacterSelect was shown on a fresh install")
	var select: Node = get_tree().current_scene
	if select == null:
		_fail("CharacterSelect did not become the current scene")
		return
	var name_input: LineEdit = select.get_node_or_null("UI_Layer/NameInput") as LineEdit
	var boy: Button = select.get_node_or_null("UI_Layer/BoyButton") as Button
	var start: Button = select.get_node_or_null("UI_Layer/StartButton") as Button
	if name_input == null or boy == null or start == null:
		_fail("CharacterSelect is missing NameInput/BoyButton/StartButton")
		return
	_check(start.disabled, "START starts disabled")
	name_input.text = "Ana"
	name_input.text_changed.emit("Ana")
	boy.pressed.emit()
	await get_tree().process_frame
	_check(not start.disabled, "START is enabled with a name and Boy selected")
	start.pressed.emit()
	_check(await _await_scene(HUB_SCENE), "START reached PlayerHub")
	_check(GameState.has_completed_profile(), "registration is marked complete in memory")
	_check(GameState.player_name == "Ana" and GameState.character_id == "boy",
		"the profile holds Ana / boy")
	var disk: Dictionary = SaveSystem.read_save()
	_check(bool(disk.get("profile_completed", false)),
		"the completion flag was written to disk")
	_check(str(disk.get("player_name", "")) == "Ana"
		and str(disk.get("character_id", "")) == "boy",
		"the name and character were written to disk")


## C: a second process on the same save skips registration entirely.
func _return_boy() -> void:
	_check(GameState.has_completed_profile(),
		"a new process loads the saved profile as completed")
	_check(GameState.player_name == "Ana" and GameState.character_id == "boy",
		"the saved name and character are restored")
	var stars: int = GameState.stars
	var trail: Dictionary = GameState.word_trail.duplicate(true)
	var title: Node = await _open_scene(TITLE_SCENE)
	if title == null:
		return
	_check(str(title.call("_play_target")) == HUB_SCENE,
		"PLAY targets PlayerHub for a registered player")
	var play: Button = title.get_node_or_null("ButtonContainer/PlayButton") as Button
	if play == null:
		_fail("TitleScreen exposes no PLAY button")
		return
	play.pressed.emit()
	_check(await _await_scene(HUB_SCENE), "PLAY reached PlayerHub directly")
	_check(not _character_select_seen, "CharacterSelect was never shown to a returning player")
	_check(GameState.stars == stars and GameState.word_trail == trail,
		"the returning launch leaves progression unchanged")


## D (first half): Girl is registered and written in its own directory.
func _girl_register() -> void:
	_reset_isolated_profile()
	_check(GameState.complete_profile("Mia", "girl"), "Girl registration saves")
	_check(GameState.has_completed_profile(), "Girl registration is marked complete")
	_check(_play_target_now() == HUB_SCENE, "PLAY targets PlayerHub after Girl registration")


## D (second half): another process restores the Girl selection.
func _girl_return() -> void:
	_check(GameState.has_completed_profile(), "the Girl profile loads as completed")
	_check(GameState.player_name == "Mia" and GameState.character_id == "girl",
		"the Girl selection persists across launches")
	_check(_play_target_now() == HUB_SCENE, "PLAY targets PlayerHub for the returning Girl")


## E (first half): an existing save with real progression but no usable profile.
func _incomplete_seed() -> void:
	_reset_isolated_profile()
	GameState.stars = 7
	GameState.word_trail = {"farm": {"step1": {
		"completed": true, "correct": 20, "total": 20}}}
	GameState.session_results = {"home": {
		"completed": true, "best_correct": 5, "best_total": 5,
		"best_stars": 3, "best_percent": 100, "attempts": 2}}
	_check(GameState.save_progress(), "seeded an incomplete profile with progression")
	_check(not GameState.has_completed_profile(), "the seeded profile is not completed")


## E + F (second half): registration is required, and repairing the profile keeps
## every saved learning record.
func _incomplete_verify() -> void:
	_check(not GameState.has_completed_profile(),
		"an incomplete profile is not treated as registered")
	_check(not GameState.has_profile(), "the incomplete profile has no usable identity")
	_check(_play_target_now() == CHARACTER_SELECT_SCENE,
		"PLAY routes an incomplete profile to registration")
	_check(GameState.stars == 7, "stars survived the load")
	_check(GameState.word_trail.has("farm"), "word trail survived the load")
	_check(GameState.session_results.has("home"), "session results survived the load")
	_check(GameState.complete_profile("Repair", "girl"), "registration succeeds")
	_check(GameState.stars == 7 and GameState.word_trail.has("farm")
		and GameState.session_results.has("home"),
		"registration preserves existing progression")
	var disk: Dictionary = SaveSystem.read_save()
	_check(int(disk.get("stars", 0)) == 7
		and (disk.get("word_trail", {}) as Dictionary).has("farm"),
		"the saved file still carries the progression after registration")


## G: a refused write must not complete registration or open the hub.
func _save_failure() -> void:
	_reset_isolated_profile()
	SaveSystem.lock_writes("focused registration test: simulated write failure")
	var ok: bool = GameState.complete_profile("Ana", "boy")
	_check(not ok, "complete_profile reports failure when the save cannot be written")
	_check(not GameState.profile_completed, "the completion flag stays false")
	_check(not GameState.has_completed_profile(), "the profile is not completed")
	_check(GameState.player_name.is_empty() and GameState.character_id.is_empty(),
		"the profile is rolled back after the failed write")
	_check(not SaveSystem.has_save(), "nothing was persisted")
	_check(_play_target_now() == CHARACTER_SELECT_SCENE,
		"PLAY still targets registration, so PlayerHub cannot open")


# -----------------------------------------------------------------------------
# Helpers
# -----------------------------------------------------------------------------

func _args() -> Dictionary:
	var out: Dictionary = {}
	for arg: String in OS.get_cmdline_user_args():
		var text: String = arg.trim_prefix("--")
		var split: int = text.find("=")
		if split > 0:
			out[text.substr(0, split)] = text.substr(split + 1)
	return out


## Only the isolated save is touched: SaveSystem refuses anything else in test mode.
func _reset_isolated_profile() -> void:
	SaveSystem.delete_save()
	GameState.reset_progress()


func _on_node_added(node: Node) -> void:
	if node.scene_file_path == CHARACTER_SELECT_SCENE:
		_character_select_seen = true


## Enters `path` through the real router. The harness leaves current_scene first so
## the router cannot free the node driving the test.
func _open_scene(path: String) -> Node:
	if get_tree().current_scene == self:
		get_tree().current_scene = null
	if not SceneRouter.goto_scene(path):
		_fail("SceneRouter refused goto_scene(%s)" % path)
		return null
	if not await _await_scene(path):
		_fail("%s did not become the current scene" % path)
		return null
	return get_tree().current_scene


func _await_scene(expected: String) -> bool:
	for _frame: int in MAX_SETTLE_FRAMES:
		await get_tree().process_frame
		if SceneRouter.is_changing_scene():
			continue
		var current: Node = get_tree().current_scene
		if current != null and current.scene_file_path == expected:
			return true
	await get_tree().process_frame
	return false


## The routing decision without paying TitleScreen's prewarm: _play_target() only
## reads GameState, so an unparented instance is enough.
func _play_target_now() -> String:
	var packed: PackedScene = load(TITLE_SCENE) as PackedScene
	if packed == null:
		return ""
	var title: Node = packed.instantiate()
	var target: String = str(title.call("_play_target"))
	title.free()
	return target


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("   ok   " + message)
	else:
		_fail(message)


func _fail(message: String) -> void:
	_failures += 1
	print("   FAIL " + message)


func _finish() -> void:
	if _failures == 0:
		print("PHASE|%s|PASS|%d checks" % [_phase, _checks])
		get_tree().quit(0)
		return
	print("PHASE|%s|FAIL|%d failure(s) of %d checks" % [_phase, _failures, _checks])
	get_tree().quit(1)
