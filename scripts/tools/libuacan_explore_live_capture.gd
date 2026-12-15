extends SceneTree
## Live-production visual QA for SESSION 7 LIBUACAN / Activity 2 - EXPLORE.
## Not part of the suite.
##
## Navigates the real production game path -- VillageWorld -> Libuacan marker ->
## ActivityOverlay3D -> WordTrailSession hub -> the Step 2 EXPLORE card -> the
## LibuacanStoryHunt screen -- then plays through the 20 items and captures the
## rendered window at each representative stop.
##
##   & "C:\dev\godot\Godot.exe" --path "C:\Maglambing-Word-Quest" --resolution 1280x720 `
##       --script res://scripts/tools/libuacan_explore_live_capture.gd -- `
##       --test-save-dir=user://__test_saves__/libuacan_explore_live_capture/local

const OUT: String = "C:/Users/Rolemar Campos/AppData/Local/Temp/opencode/libuacan_explore_production"
const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const TOTAL: int = 20

var _failures: int = 0
var _world: Node = null
var _overlay: Node = null
var _screen: Control = null


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	_run.call_deferred()


func _run() -> void:
	var gs: Node = root.get_node_or_null("GameState")
	var audio: Node = root.get_node_or_null("AudioManager")
	if gs != null:
		ActivityReviewMode.set_test_override(false)
		gs.call("reset_progress")
		gs.call("set_profile", "Ana", "girl")
		gs.call("unlock_location", "libuacan_cold_spring")
	if audio != null:
		audio.call("set_voice_enabled", false)

	var packed: PackedScene = load(VILLAGE_SCENE) as PackedScene
	if packed == null:
		_fail("VillageWorld.tscn does not load")
		_finish()
		return
	_world = packed.instantiate()
	root.add_child(_world)
	await _frames(150)
	await RenderingServer.frame_post_draw

	var player: Node3D = _world.get_node_or_null("Player") as Node3D
	var markers: Array = _world.get("_markers") as Array
	var spring_entry: Dictionary = {}
	for entry: Dictionary in markers:
		if str(entry.get("id", "")) == "libuacan_cold_spring":
			spring_entry = entry
			break
	_check(player != null, "the production Player exists")
	_check(not spring_entry.is_empty(), "the Libuacan marker is registered in the village")
	if player == null or spring_entry.is_empty():
		_finish()
		return
	player.global_position = spring_entry.get("anchor", Vector3.ZERO) as Vector3
	await _frames(12)
	_world.call("_update_interaction")
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("01_village_libuacan_marker")

	_world.call("_open_active_marker")
	await _frames(20)
	await RenderingServer.frame_post_draw
	_overlay = _world.get_node_or_null("ActivityOverlay")
	_check(_overlay != null and bool(_overlay.call("is_open")),
		"the Libuacan marker opens the activity overlay")
	if _overlay == null:
		_finish()
		return
	await _shot("02_libuacan_activity_hub")

	var explore: Button = _find(_overlay, "Open_step2") as Button
	_check(explore != null, "the hub has the EXPLORE card (Open_step2)")
	if explore == null:
		_finish()
		return
	explore.pressed.emit()
	await _frames(30)
	await RenderingServer.frame_post_draw
	_screen = _find(_overlay, "LibuacanStoryHunt") as Control
	_check(_screen != null, "EXPLORE opens LibuacanStoryHunt inside the overlay")
	if _screen == null:
		_finish()
		return
	await _shot("03_explore_item01")

	var items: Array = _screen.get("items") as Array
	_check(items.size() == TOTAL, "all 20 EXPLORE items loaded (got %d)" % items.size())
	if items.is_empty():
		_finish()
		return
	var item: Dictionary = items[0] as Dictionary
	var answer_index: int = int(item.get("answer_index", 0))
	var wrong_index: int = (answer_index + 1) % 3
	var second_wrong: int = (answer_index + 2) % 3

	# The same real hosted screen at the two mobile landscape sizes.
	await _set_resolution(Vector2i(960, 540))
	await _shot("03b_item01_960x540")
	await _set_resolution(Vector2i(854, 480))
	await _shot("03c_item01_854x480")

	await _set_resolution(Vector2i(1280, 720))
	_press_choice(wrong_index)
	await _frames(6)
	_check(int(_screen.get("stars")) == 0, "a wrong answer earns no star")
	_check(int(_screen.get("item_index")) == 0, "a wrong answer stays on the item")
	await RenderingServer.frame_post_draw
	await _shot("04_wrong_try_again_1280x720")

	# The tight band is where feedback used to be clipped: show the second
	# wrong card and the solved state there.
	await _set_resolution(Vector2i(854, 480))
	_press_choice(second_wrong)
	await _frames(6)
	await RenderingServer.frame_post_draw
	await _shot("04b_wrong_try_again_854x480")

	_press_choice(answer_index)
	await _frames(6)
	_check(int(_screen.get("stars")) == 1, "the correct answer earns one star")
	await RenderingServer.frame_post_draw
	await _shot("05_correct_found_it_854x480")
	await _set_resolution(Vector2i(1280, 720))
	_press_next()
	await _frames(6)

	for target: int in [5, 10, 20]:
		while int(_screen.get("item_index")) < target - 1 and not bool(_screen.get("completed")):
			_answer_current()
			_press_next()
			await _frames(3)
		await _frames(6)
		await RenderingServer.frame_post_draw
		await _shot("%02d_item%02d" % [target, target])

	var guard: int = 0
	while not bool(_screen.get("completed")) and guard < TOTAL + 2:
		guard += 1
		_answer_current()
		_press_next()
		await _frames(3)
	await _frames(10)
	_check(bool(_screen.get("completed")), "all 20 items complete the activity")
	await RenderingServer.frame_post_draw
	await _shot("09_complete")

	var back: Button = _screen.find_child("BackToLibuacanButton", true, false) as Button
	_check(back != null, "the completion screen offers BACK TO LIBUACAN")
	if back != null:
		back.pressed.emit()
	await _frames(25)
	await RenderingServer.frame_post_draw
	await _shot("10_back_to_hub")
	_check(_find(_overlay, "WordTrailSession") != null,
		"BACK TO LIBUACAN returns to the hub")
	_finish()


func _answer_current() -> void:
	var index: int = int(_screen.get("item_index"))
	var items: Array = _screen.get("items") as Array
	if index < 0 or index >= items.size():
		return
	var item: Dictionary = items[index] as Dictionary
	_press_choice(int(item.get("answer_index", 0)))


func _press_choice(index: int) -> void:
	var button: Button = _screen.find_child(
		"ChoiceCard_%s" % ["A", "B", "C"][index], true, false) as Button
	if button != null:
		button.pressed.emit()


func _press_next() -> void:
	var button: Button = _screen.find_child("NextButton", true, false) as Button
	if button != null:
		button.pressed.emit()


func _find(node: Node, target: String) -> Node:
	if node == null:
		return null
	if str(node.name) == target:
		return node
	for child: Node in node.get_children():
		var found: Node = _find(child, target)
		if found != null:
			return found
	return null


func _set_resolution(resolution: Vector2i) -> void:
	root.size = resolution
	root.content_scale_size = resolution
	await _frames(8)
	await RenderingServer.frame_post_draw


func _frames(count: int) -> void:
	for _i: int in count:
		await process_frame


func _shot(shot_name: String) -> void:
	var image: Image = root.get_texture().get_image()
	if image == null:
		_fail("no viewport image for '%s'" % shot_name)
		return
	image.save_png("%s/%s.png" % [OUT, shot_name])
	print("   shot %s (%dx%d)" % [shot_name, image.get_width(), image.get_height()])


func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ok   %s" % message)
	else:
		_fail(message)


func _fail(message: String) -> void:
	_failures += 1
	print("   FAIL %s" % message)


func _finish() -> void:
	ActivityReviewMode.clear_test_override()
	print("RESULT: %s" % ("PASS" if _failures == 0 else "FAIL - %d" % _failures))
	quit(0 if _failures == 0 else 1)
