extends SceneTree
## TEMPORARY live-game visual QA for GYM / EXPLORE - Gym Word Hunt.
## Not part of the test suite.
##
## Launches the production VillageWorld, walks the real Gym marker -> overlay ->
## Gym hub -> EXPLORE path with the production buttons, plays the exact 20
## items (item 1 wrong first, then correct; the rest correct), captures the
## rendered window and checks progression never awards location stars.
##
## Input is injected as real InputEventMouseButton/Motion events through
## Viewport.push_input(..., true) so every tap goes through normal Control
## hit-testing. The second argument is required: the project stretches a
## 1280x720 canvas into the window, so the events are in canvas coordinates.
##
## Run (isolated save; never the player's profile):
##   Godot.exe --path . --script res://scripts/tools/gym_word_hunt_live_capture.gd -- \
##       --test-save-dir=user://__test_saves__/gym_word_hunt_live --size=1280x720

const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const OUT_ROOT: String = "C:/Users/Rolemar Campos/AppData/Local/Temp/opencode/gym_word_hunt_live"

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
	DisplayServer.window_set_title("GYM WORD HUNT LIVE QA %dx%d" % [_window_size.x, _window_size.y])
	DisplayServer.window_set_size(_window_size)
	_run.call_deferred()


func _run() -> void:
	var gs: Node = root.get_node_or_null("GameState")
	if gs != null:
		# In-memory profile inside the isolated test save directory only.
		gs.call("reset_progress")
		gs.call("set_profile", "Tonyo", "girl")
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

	var explore_hit: Button = _find(_overlay, "Open_step2") as Button
	_check(explore_hit != null, "Gym hub has the EXPLORE card (Open_step2)")
	if explore_hit == null:
		_finish()
		return
	await _ensure_visible(explore_hit)
	await _click(explore_hit)
	await _frames(30)
	await RenderingServer.frame_post_draw
	var screen: Node = _find(_overlay, "GymWordHunt")
	_check(screen != null, "EXPLORE opens GymWordHunt inside the overlay")
	if screen == null:
		_finish()
		return
	await _shot("03_word_hunt_initial")
	_log_state(screen, "initial")
	_check(_text(screen, "ScoreLabel") == "0 / 20", "the score starts at 0 / 20")
	_check(_text(screen, "ItemLabel") == "Item 1 of 20", "the item counter starts at 1 of 20")
	_check(_text(screen, "TargetWordLabel") == "her", "item 1 target is her")
	_check(_find(screen, "GymInterior") != null, "the real 3D gymnasium is in the backdrop")
	_check(_find(screen, "GymGuideAvatar") != null, "the 3D learner character is in the backdrop")

	# Wrong first attempt: no star, no advance, gentle retry.
	_check(_find(screen, "Placard_she") != null, "item 1 'she' 3D placard exists")
	await _click_placard(screen, "she")
	await _frames(6)
	await RenderingServer.frame_post_draw
	await _shot("04_item01_wrong_feedback")
	_log_state(screen, "item 1 wrong")
	_check(int(screen.get("stars")) == 0, "a wrong tap awards no star")
	_check(not bool(screen.get("answered")), "a wrong tap keeps the item open")
	_check(int(screen.get("item_index")) == 0, "a wrong tap does not advance")

	# Correct on retry: one star.
	await _click_placard(screen, "her")
	await _frames(6)
	await RenderingServer.frame_post_draw
	await _shot("05_item01_correct_feedback")
	_log_state(screen, "item 1 correct")
	_check(int(screen.get("stars")) == 1, "a correct retry earns exactly one star")

	await _press_next(screen)
	for item_number: int in range(2, 21):
		await _answer_current(screen)
		if item_number == 6:
			await _frames(4)
			await RenderingServer.frame_post_draw
			await _shot("06_item06_mid_progress")
			_log_state(screen, "item 6 answered")
			_check(int(screen.get("stars")) == 6, "the star counter tracks six answered items")
		if item_number == 11:
			await _frames(4)
			await RenderingServer.frame_post_draw
			await _shot("07_item11_mid_progress")
			_log_state(screen, "item 11 answered")
		if item_number == 20:
			await _frames(4)
			await RenderingServer.frame_post_draw
			await _shot("08_item20_finish")
			_log_state(screen, "item 20 answered")
		await _press_next(screen)

	await _frames(10)
	await RenderingServer.frame_post_draw
	await _shot("09_completion")
	_log_state(screen, "completion")
	_check(bool(screen.get("completed")), "the activity completes after item 20")
	_check(int(screen.get("stars")) == 20, "all 20 items earned their stars")
	_check(_text(screen, "CompletionScore").find("20 / 20") != -1,
		"the completion shows 20 / 20 stars")

	var stars_after: int = int(gs.get("stars")) if gs != null else 0
	_check(stars_after == stars_before,
		"EXPLORE awards no location stars (%d -> %d)" % [stars_before, stars_after])
	if gs != null:
		_check(bool(gs.call("word_trail_step_completed", "gymnasium", "step2")),
			"step2 recorded complete")
		var rec: Dictionary = gs.call("word_trail_step", "gymnasium", "step2") as Dictionary
		_check(int(rec.get("correct", 0)) == 20 and int(rec.get("total", 0)) == 20,
			"step2 stored 20 / 20")
		var missed_stored: Array = rec.get("missed", []) as Array
		_check(missed_stored.has("her"), "step2 stored the retried word")
		_check(not bool(gs.call("word_trail_step_completed", "gymnasium", "step1")),
			"EXPLORE does not touch the LEARN record")
		_check(int(gs.call("attempts_for", "gymnasium")) == 0,
			"EXPLORE records no location attempt")

	var back: Button = _find(screen, "BackToGymButton") as Button
	_check(back != null, "the completion card has BACK TO GYM")
	if back != null:
		await _click(back)
		await _frames(30)
		await RenderingServer.frame_post_draw
		await _shot("10_back_to_gym")
		var hub: Node = _find(_overlay, "WordTrailSession")
		_check(hub != null, "BACK TO GYM returns to the Gym hub")
	_finish()


func _answer_current(screen: Node) -> void:
	var items: Array = screen.get("items") as Array
	var idx: int = int(screen.get("item_index"))
	if idx < 0 or idx >= items.size():
		return
	var answer: String = str((items[idx] as Dictionary).get("answer", ""))
	await _click_placard(screen, answer)
	await _frames(3)


func _press_next(screen: Node) -> void:
	var next_button: Button = _find(screen, "NextButton") as Button
	if next_button != null:
		await _click(next_button)
	await _frames(6)


## Injects a real mouse move + press + release at the control's centre.
## `true` = the coordinates are canvas-local (required because the window may
## be a scaled 1280x720 canvas).
func _click(control: Control) -> void:
	if control == null or not is_instance_valid(control):
		return
	await _click_at(control.get_global_rect().get_center())


## The canvas point where a 3D placard's board renders.
func _placard_canvas_point(screen: Node, word: String) -> Vector2:
	var placard: Node3D = _find(screen, "Placard_%s" % word.strip_edges().to_lower()) as Node3D
	if placard == null:
		return Vector2(-1.0, -1.0)
	var board: Node3D = placard.find_child("Board", true, false) as Node3D
	var point3: Vector3 = board.global_position if board != null else placard.global_position
	var viewport: SubViewport = _find(screen, "GymBackdropViewport") as SubViewport
	var camera: Camera3D = _find(screen, "GymCamera") as Camera3D
	var container: SubViewportContainer = _find(screen, "GymBackdrop") as SubViewportContainer
	if viewport == null or camera == null or container == null:
		return Vector2(-1.0, -1.0)
	var vp_point: Vector2 = camera.unproject_position(point3)
	return container.get_global_rect().position + Vector2(
		vp_point.x / maxf(float(viewport.size.x), 1.0) * container.size.x,
		vp_point.y / maxf(float(viewport.size.y), 1.0) * container.size.y)


## Real mouse click on a 3D placard, through the production input area and the
## same camera-ray picking the learner uses.
func _click_placard(screen: Node, word: String) -> bool:
	var pos: Vector2 = _placard_canvas_point(screen, word)
	if pos.x < 0.0:
		_fail("placard '%s' has no projected position" % word)
		return false
	await _click_at(pos)
	return true


func _click_at(pos: Vector2) -> void:
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	root.push_input(motion, true)
	await _frames(1)
	var down: InputEventMouseButton = InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = pos
	down.global_position = pos
	root.push_input(down, true)
	await _frames(1)
	var up: InputEventMouseButton = InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = pos
	up.global_position = pos
	root.push_input(up, true)
	await _frames(3)


## Scrolls a control into view inside its nearest ScrollContainer.
func _ensure_visible(control: Control) -> void:
	var ancestor: Node = control.get_parent()
	while ancestor != null:
		if ancestor is ScrollContainer:
			var scroll: ScrollContainer = ancestor as ScrollContainer
			scroll.ensure_control_visible(control)
			await _frames(4)
			if not root.get_visible_rect().encloses(control.get_global_rect()):
				var offset: float = control.get_global_rect().position.y - scroll.get_global_rect().position.y
				scroll.scroll_vertical += int(offset)
				await _frames(4)
			return
		ancestor = ancestor.get_parent()


func _text(screen: Node, node_name: String) -> String:
	var node: Node = _find(screen, node_name)
	if node is Label:
		return (node as Label).text
	if node is Button:
		return (node as Button).text
	return ""


func _log_state(screen: Node, label: String) -> void:
	print("   %s | target='%s' | item='%s' | score='%s' | stars=%d | feedback='%s' | audio='%s'" % [
		label,
		_text(screen, "TargetWordLabel"),
		_text(screen, "ItemLabel"),
		_text(screen, "ScoreLabel"),
		int(screen.get("stars")),
		_text(screen, "FeedbackLabel"),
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
