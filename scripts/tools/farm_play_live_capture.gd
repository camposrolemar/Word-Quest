extends SceneTree
## TEMPORARY live-game visual QA for FARM / PLAY - The Farm Helper Challenge.
## Not part of the test suite.
##
## Launches the production VillageWorld, walks the real Farm marker -> overlay ->
## Farm hub -> PLAY path with the production buttons, then plays the exact 20
## challenges (one wrong first attempt, the rest first-try correct), clears the
## missed-word review and captures the rendered window at every stage.
##
## Input is injected as real InputEventMouseButton/Motion events through
## Viewport.push_input(), so every tap goes through the normal Control hit-testing
## instead of calling handlers directly.
##
## Run (isolated save; never the player's profile):
##   Godot.exe --path . --script res://scripts/tools/farm_play_live_capture.gd -- \
##       --test-save-dir=user://__test_saves__/farm_play_live --size=1280x720

const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const OUT_ROOT: String = "C:/Users/Rolemar Campos/AppData/Local/Temp/opencode/farm_play_live"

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
	DisplayServer.window_set_title("FARM PLAY LIVE QA %dx%d" % [_window_size.x, _window_size.y])
	DisplayServer.window_set_size(_window_size)
	_run.call_deferred()


func _run() -> void:
	var gs: Node = root.get_node_or_null("GameState")
	if gs != null:
		# In-memory profile inside the isolated test save directory only. Tonyo's
		# production profile is never read, reset or written.
		gs.call("reset_progress")
		gs.call("set_profile", "Tonyo", "boy")
		gs.call("unlock_location", "farm")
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
	var farm_entry: Dictionary = {}
	for entry: Dictionary in markers:
		if str(entry.get("id", "")) == "farm":
			farm_entry = entry
			break
	_check(player != null, "production Player exists")
	_check(not farm_entry.is_empty(), "Farm marker is registered in the village")
	if player == null or farm_entry.is_empty():
		_finish()
		return
	# The Farm marker's own anchor is the real interaction point; the production
	# player is moved there instead of faking an overlay open.
	player.global_position = farm_entry.get("anchor", Vector3.ZERO) as Vector3
	await _frames(12)
	_world.call("_update_interaction")
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("01_village_farm")

	_world.call("_open_active_marker")
	await _frames(30)
	await RenderingServer.frame_post_draw
	_overlay = _world.get_node_or_null("ActivityOverlay")
	_check(_overlay != null and bool(_overlay.call("is_open")), "Farm marker opens the activity overlay")
	await _shot("02_farm_hub")

	var play_hit: Button = _find(_overlay, "Open_step4") as Button
	_check(play_hit != null, "Farm hub has the PLAY card (Open_step4)")
	if play_hit == null:
		_finish()
		return
	await _ensure_visible(play_hit)
	print("   PLAY card rect: %s visible=%s" % [str(play_hit.get_global_rect()), str(play_hit.is_visible_in_tree())])
	await _click(play_hit)
	await _frames(30)
	await RenderingServer.frame_post_draw
	print("   overlay hosts: %s" % str(_overlay.call("hosted_screen")))
	var screen: Node = _find(_overlay, "FarmHelperChallenge")
	_check(screen != null, "PLAY opens FarmHelperChallenge inside the overlay")
	if screen == null:
		_finish()
		return
	await _shot("03_play_intro")
	_log_state(screen, "intro")
	_check(_text(screen, "ProgressLabel") == "0 / 20", "intro progress is 0 / 20")

	var start_button: Button = _find(screen, "StartButton") as Button
	_check(start_button != null, "intro START CHALLENGE button exists")
	if start_button != null:
		await _click(start_button)
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("04_item01_tap_word")
	_log_state(screen, "item 1 tap unanswered")
	_check(_text(screen, "ProgressLabel") == "1 / 20", "progress starts at 1 / 20")
	_check(_text(screen, "BoardPrompt").find("Tap the word") != -1, "item 1 asks to tap a word")
	_check(_find(screen, "NextButton") != null and not (_find(screen, "NextButton") as Button).visible,
		"NEXT is hidden before an answer")

	# Wrong first attempt: gentle retry, no seed, no revealed answer.
	var wrong_board: Button = _find(screen, "Choice_they") as Button
	_check(wrong_board != null, "item 1 'they' choice exists")
	if wrong_board != null:
		await _click(wrong_board)
	await _frames(6)
	await RenderingServer.frame_post_draw
	await _shot("05_item01_wrong_retry")
	_log_state(screen, "item 1 wrong attempt")
	_check(not bool(screen.get("answered")), "a wrong tap keeps the item open")
	_check(int(screen.get("seeds")) == 0, "a wrong tap earns no seed")
	var missed_items: Array = screen.get("missed_items") as Array
	_check(missed_items.has(0), "the missed challenge is queued for review")

	# Correct on the retry: completes the item, still no seed.
	var we_board: Button = _find(screen, "Choice_we") as Button
	if we_board != null:
		await _click(we_board)
	await _frames(6)
	await RenderingServer.frame_post_draw
	await _shot("06_item01_correct_retry")
	_log_state(screen, "item 1 correct on retry")
	_check(bool(screen.get("answered")), "the retry completes the item")
	_check(int(screen.get("seeds")) == 0, "the retry earns no seed")

	# Items 2-20, first-try correct. Capture the first find item and first fill item.
	await _press_next(screen)
	for item_number: int in range(2, 21):
		await _answer_current(screen)
		if item_number == 6:
			await _frames(4)
			await RenderingServer.frame_post_draw
			await _shot("07_item06_find_word")
			_log_state(screen, "item 6 find answered")
			_check(str(screen.get("displayed_sentence")) == "We can help.",
				"item 6 completed sentence is shown")
		if item_number == 11:
			await _frames(4)
			await RenderingServer.frame_post_draw
			await _shot("08_item11_fill_blank")
			_log_state(screen, "item 11 fill answered")
			_check(str(screen.get("displayed_sentence")) == "We can help.",
				"item 11 blank is filled with the answer")
		if item_number == 14:
			await _frames(4)
			await RenderingServer.frame_post_draw
			await _shot("09_item14_mid_progress")
			_log_state(screen, "item 14 answered")
			_check(_text(screen, "SeedCountLabel") == "13 / 20",
				"the seed counter tracks first-try seeds")
		await _press_next(screen)

	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("10_review_intro")
	_log_state(screen, "review intro")
	_check(bool(screen.get("review_intro")), "the missed-word review opens after item 20")
	_check(_find(screen, "ReviewWord_we") != null, "the missed word 'we' is listed for practice")
	_check(_text(screen, "ProgressLabel").find("REVIEW") != -1, "the header switches to the review round")

	var review_word: Button = _find(screen, "ReviewWord_we") as Button
	if review_word != null:
		await _click(review_word)
	await _frames(4)
	await RenderingServer.frame_post_draw
	await _shot("11_review_word_audio")
	_check(str(screen.get("last_audio_request")) == "we", "tapping the missed word speaks it")

	var review_start: Button = _find(screen, "ReviewStartButton") as Button
	if review_start != null:
		await _click(review_start)
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("12_review_item")
	_log_state(screen, "review item")
	_check(bool(screen.get("in_review")), "the review round started")
	_check(int(screen.get("item_index")) == 0, "the missed challenge is presented again")

	var review_correct: Button = _find(screen, "Choice_we") as Button
	if review_correct != null:
		await _click(review_correct)
	await _frames(6)
	await RenderingServer.frame_post_draw
	await _shot("13_review_correct")
	_log_state(screen, "review correct")
	_check(int(screen.get("seeds")) == 19, "the review awards no extra seed")

	await _press_next(screen)
	await _frames(10)
	await RenderingServer.frame_post_draw
	await _shot("14_completion")
	_log_state(screen, "completion")
	_check(bool(screen.get("completed")), "the challenge completes after the review")
	_check(int(screen.get("seeds")) == 19, "final seeds are 19 (item 1 needed a retry)")
	_check(_text(screen, "CompletionProgress") == "20 / 20 challenges completed",
		"completion reports 20 / 20 challenges")
	_check(_text(screen, "CompletionSeeds").find("19 / 20") != -1,
		"completion reports the seeds collected")

	var stars_after: int = int(gs.get("stars")) if gs != null else 0
	_check(stars_after >= stars_before, "the PLAY attempt records through the existing path")
	if gs != null:
		_check(bool(gs.call("word_trail_step_completed", "farm", "step4")), "step4 recorded complete")
		_check(not bool(gs.call("word_trail_step_completed", "farm", "step1")),
			"PLAY does not touch the LEARN record")
		_check(not bool(gs.call("word_trail_step_completed", "farm", "step2")),
			"PLAY does not touch the EXPLORE record")
		_check(not bool(gs.call("word_trail_step_completed", "farm", "step3")),
			"PLAY does not touch the SIMULATE record")
		var rec: Dictionary = gs.call("word_trail_step", "farm", "step4") as Dictionary
		_check(int(rec.get("correct", 0)) == 19 and int(rec.get("total", 0)) == 20,
			"step4 stored 19 / 20")

	var back: Button = _find(screen, "BackToFarmButton") as Button
	_check(back != null, "completion card has BACK TO FARM")
	if back != null:
		await _click(back)
		await _frames(30)
		await RenderingServer.frame_post_draw
		await _shot("15_back_to_farm")
		var hub: Node = _find(_overlay, "WordTrailSession")
		_check(hub != null, "BACK TO FARM returns to the Farm hub")
	_finish()


func _answer_current(screen: Node) -> void:
	var items: Array = screen.get("items") as Array
	var idx: int = int(screen.get("item_index"))
	if idx < 0 or idx >= items.size():
		return
	var answer: String = str((items[idx] as Dictionary).get("answer", ""))
	var board: Button = _find(screen, "Choice_%s" % answer.strip_edges().to_lower()) as Button
	if board != null:
		await _click(board)
	await _frames(3)


func _press_next(screen: Node) -> void:
	var next_button: Button = _find(screen, "NextButton") as Button
	if next_button != null:
		await _click(next_button)
	await _frames(6)


## Scrolls a control into view inside its nearest ScrollContainer, the way a
## learner would scroll the hub before tapping a card.
func _ensure_visible(control: Control) -> void:
	var ancestor: Node = control.get_parent()
	while ancestor != null:
		if ancestor is ScrollContainer:
			var scroll: ScrollContainer = ancestor as ScrollContainer
			scroll.ensure_control_visible(control)
			await _frames(4)
			var viewport_rect: Rect2 = root.get_visible_rect()
			if not viewport_rect.encloses(control.get_global_rect()):
				var offset: float = control.get_global_rect().position.y - scroll.get_global_rect().position.y
				scroll.scroll_vertical += int(offset)
				await _frames(4)
				print("   scrolled hub by %d (scroll_vertical now %d)" % [int(offset), scroll.scroll_vertical])
			return
		ancestor = ancestor.get_parent()


## Injects a real mouse move + press + release at the control's centre through the
## viewport, so the normal Control hit-testing decides what was clicked.
func _click(control: Control) -> void:
	if control == null or not is_instance_valid(control):
		return
	var pos: Vector2 = control.get_global_rect().get_center()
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


func _text(screen: Node, node_name: String) -> String:
	var node: Node = _find(screen, node_name)
	if node is Label:
		return (node as Label).text
	if node is Button:
		return (node as Button).text
	return ""


func _log_state(screen: Node, label: String) -> void:
	print("   %s | progress='%s' | prompt='%s' | displayed='%s' | seeds=%d | feedback='%s' | audio='%s'" % [
		label,
		_text(screen, "ProgressLabel"),
		_text(screen, "BoardPrompt"),
		str(screen.get("displayed_sentence")),
		int(screen.get("seeds")),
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
