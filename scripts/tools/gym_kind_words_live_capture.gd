extends SceneTree
## TEMPORARY live-game visual QA for GYM / SIMULATE - Kind Words Challenge.
## Not part of the test suite.
##
## Launches the production VillageWorld, walks the real marker -> overlay -> Gym hub ->
## SIMULATE path, answers item 1 correct and item 2 wrong, walks representative items,
## finishes, verifies the step3 record and Practice Again, then captures the rendered
## window at each stop.
##
## Run (isolated save; never the player's profile):
##   Godot.exe --path . --script res://scripts/tools/gym_kind_words_live_capture.gd -- \
##       --test-save-dir=user://__test_saves__/gym_kind_words_live --size=1280x720

const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const OUT_ROOT: String = "C:/Users/Rolemar Campos/AppData/Local/Temp/opencode/gym_kind_words_live"

var _failures: int = 0
var _world: Node = null
var _overlay: Node = null
var _out_dir: String = OUT_ROOT
var _window_size: Vector2i = Vector2i(1280, 720)


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--size="):
			var parts: PackedStringArray = arg.trim_prefix("--size=").split("x")
			if parts.size() == 2:
				_window_size = Vector2i(int(parts[0]), int(parts[1]))
	_out_dir = "%s/%dx%d" % [OUT_ROOT, _window_size.x, _window_size.y]
	DirAccess.make_dir_recursive_absolute(_out_dir)
	DisplayServer.window_set_title("GYM KIND WORDS LIVE QA %dx%d" % [_window_size.x, _window_size.y])
	DisplayServer.window_set_size(_window_size)
	_run.call_deferred()


func _run() -> void:
	var gs: Node = root.get_node_or_null("GameState")
	if gs != null:
		gs.call("reset_progress")
		gs.call("set_profile", "Ana", "girl")
		gs.call("unlock_location", "gymnasium")
	var stars_before: int = int(gs.get("stars")) if gs != null else 0

	var packed: PackedScene = load(VILLAGE_SCENE)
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
	var gym_entry: Dictionary = {}
	for entry: Dictionary in markers:
		if str(entry.get("id", "")) == "gymnasium":
			gym_entry = entry
			break
	_check(player != null, "production Player exists")
	_check(not gym_entry.is_empty(), "Gymnasium marker is registered in the village")
	if player == null or gym_entry.is_empty():
		_finish()
		return
	player.global_position = gym_entry.get("anchor", Vector3.ZERO) as Vector3
	await _frames(12)
	_world.call("_update_interaction")
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("01_village_gym")

	_world.call("_open_active_marker")
	await _frames(30)
	await RenderingServer.frame_post_draw
	_overlay = _world.get_node_or_null("ActivityOverlay")
	_check(_overlay != null and bool(_overlay.call("is_open")), "Gym marker opens the activity overlay")
	await _shot("02_gym_hub")

	var simulate_hit: Button = _find(_overlay, "Open_step3") as Button
	_check(simulate_hit != null, "Gym hub has the SIMULATE card (Open_step3)")
	if simulate_hit == null:
		_finish()
		return
	simulate_hit.pressed.emit()
	await _frames(45)
	await RenderingServer.frame_post_draw
	var screen: Node = _find(_overlay, "GymKindWords")
	_check(screen != null, "SIMULATE opens GymKindWords inside the overlay")
	if screen == null:
		_finish()
		return
	await _shot("03_item01_unanswered")
	_log_state(screen, "item 1 unanswered")
	_check(int(screen.get("item_index")) == 0, "screen opens directly on item 1")
	_check(str(screen.get("last_audio_request")) == "Give the basketball to ___.", "item 1 prompt auto-spoken")
	var next_b: Button = _find(screen, "NextButton") as Button
	_check(next_b != null and next_b.visible and next_b.disabled, "NEXT visible but disabled before answering")

	# Item 1 correct (her): one star, completed sentence shown + spoken.
	await _tap_choice(screen, "her")
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("04_item01_correct")
	_log_state(screen, "item 1 correct")
	_check(int(screen.get("score")) == 1, "item 1 correct earns one star")
	_check(str(screen.get("displayed_sentence")) == "Give the basketball to her.", "item 1 completed sentence shown")
	next_b = _find(screen, "NextButton") as Button
	_check(next_b != null and not next_b.disabled, "NEXT enables after answering")

	# Item 2 wrong (said): no star, correct completed sentence shown + spoken.
	await _press_next(screen)
	await _frames(8)
	await _tap_choice(screen, "said")
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("05_item02_wrong")
	_log_state(screen, "item 2 wrong")
	_check(int(screen.get("score")) == 1, "wrong tap earns no star")
	_check(str(screen.get("displayed_sentence")) == "She is my teammate.", "item 2 shows correct completed sentence")

	# Representative unanswered stops: items 5, 10, 15, 20.
	var named_stops: Dictionary = {
		5: "06_item05_unanswered",
		10: "07_item10_unanswered",
		15: "08_item15_unanswered",
		20: "09_item20_unanswered",
	}
	for target: int in [5, 10, 15, 20]:
		while int(screen.get("item_index")) < target - 1 and not bool(screen.get("completed")):
			await _answer_current(screen)
			await _press_next(screen)
		await _frames(8)
		await RenderingServer.frame_post_draw
		await _shot(str(named_stops[target]))
		_log_state(screen, "item %d" % target)

	next_b = _find(screen, "NextButton") as Button
	_check(next_b != null and next_b.text == "FINISH" and next_b.disabled, "item 20 shows disabled FINISH before answering")

	# Item 20 correct -> FINISH -> completion; step3 recorded once, nothing else awarded.
	await _answer_current(screen)
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("10_item20_answered")
	await _press_next(screen)
	await _frames(14)
	await RenderingServer.frame_post_draw
	await _shot("11_completion")
	_log_state(screen, "completion")
	_check(bool(screen.get("completed")), "FINISH completes the challenge")
	_check(int(screen.get("score")) == 19, "19 stars on the completion screen")
	if gs != null:
		var rec: Dictionary = gs.call("word_trail_step", "gymnasium", "step3") as Dictionary
		_check(int(rec.get("correct", 0)) == 19 and int(rec.get("attempts", 0)) == 1, "step3 recorded 19/20 once")
		_check(int(gs.get("stars")) == stars_before, "no location stars awarded")
		_check(bool(gs.call("is_mission_completed", "gymnasium")) == false, "Gymnasium not completed by SIMULATE")

	# PRACTICE AGAIN resets to item 1; Home returns to the Gym hub.
	var again: Button = _find(screen, "PracticeAgainButton") as Button
	_check(again != null, "PRACTICE AGAIN exists on completion")
	if again != null:
		again.pressed.emit()
	await _frames(12)
	await RenderingServer.frame_post_draw
	await _shot("12_practice_again_item1")
	_log_state(screen, "practice again item 1")
	_check(int(screen.get("score")) == 0, "replay resets the score")

	var home: Button = _find(screen, "HomeButton") as Button
	_check(home != null, "header Home button exists")
	if home != null:
		home.pressed.emit()
		await _frames(35)
		await RenderingServer.frame_post_draw
		await _shot("13_back_to_gym_hub")
		var hub: Node = _find(_overlay, "WordTrailSession")
		_check(hub != null, "header Home returns to the Gym hub")
	_finish()


func _answer_current(screen: Node) -> void:
	var items: Array = screen.get("items") as Array
	var idx: int = int(screen.get("item_index"))
	if idx < 0 or idx >= items.size():
		return
	var answer: String = str((items[idx] as Dictionary).get("answer", ""))
	await _tap_choice(screen, answer)


func _tap_choice(screen: Node, word: String) -> void:
	var board: Button = _find(screen, "Choice_%s" % word.strip_edges().to_lower()) as Button
	if board != null:
		board.pressed.emit()
	await _frames(3)


func _press_next(screen: Node) -> void:
	var next_button: Button = _find(screen, "NextButton") as Button
	if next_button != null:
		next_button.pressed.emit()
	await _frames(6)


func _log_state(screen: Node, label: String) -> void:
	var item_label: Label = _find(screen, "ItemLabel") as Label
	var score_label: Label = _find(screen, "ScoreLabel") as Label
	print("   %s | item='%s' | score='%s' | score_var=%d | audio_request='%s'" % [
		label,
		item_label.text if item_label != null else "?",
		score_label.text if score_label != null else "?",
		int(screen.get("score")),
		str(screen.get("last_audio_request")),
	])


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


func _frames(count: int) -> void:
	for _i: int in count:
		await process_frame


func _shot(shot_name: String) -> void:
	var image: Image = root.get_texture().get_image()
	if image == null:
		_fail("no viewport image for '%s'" % shot_name)
		return
	image.save_png("%s/%s.png" % [_out_dir, shot_name])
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
	print("RESULT: %s" % ("PASS" if _failures == 0 else "FAIL - %d" % _failures))
	quit(0 if _failures == 0 else 1)
