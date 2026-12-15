extends SceneTree
## TEMPORARY live-game visual QA for GYM / PLAY. Not part of the test suite.
##
## Launches the production VillageWorld, walks the real marker -> overlay -> Gym hub ->
## PLAY path, plays item 1 correct, item 2 wrong+retry, the review round, walks
## representative items, completes twice (practice-again perfect run), and captures
## the rendered window at each stop.

const OUT: String = "C:/Users/Rolemar Campos/AppData/Local/Temp/opencode/gym_sentence_builder_live"
const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"

var _failures: int = 0
var _world: Node = null
var _overlay: Node = null


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	_run.call_deferred()


func _run() -> void:
	var gs: Node = root.get_node_or_null("GameState")
	if gs != null:
		gs.call("reset_progress")
		gs.call("set_profile", "Ana", "girl")
		gs.call("unlock_location", "gymnasium")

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

	var play_hit: Button = _find(_overlay, "Open_step4") as Button
	_check(play_hit != null, "Gym hub has the PLAY card (Open_step4)")
	if play_hit == null:
		_finish()
		return
	play_hit.pressed.emit()
	await _frames(40)
	await RenderingServer.frame_post_draw
	var screen: Node = _find(_overlay, "GymSentenceBuilder")
	_check(screen != null, "PLAY opens GymSentenceBuilder inside the overlay")
	if screen == null:
		_finish()
		return
	await _shot("03_play_intro")
	_log_state(screen, "intro")

	var start_button: Button = _find(screen, "StartButton") as Button
	_check(start_button != null, "intro START CHALLENGE button exists")
	if start_button != null:
		start_button.pressed.emit()
	await _frames(12)
	await RenderingServer.frame_post_draw
	await _shot("04_item01_unanswered")
	_log_state(screen, "item 1 unanswered")
	_check(str(screen.get("last_audio_request")) == "_____ helped her friend.", "item 1 prompt auto-spoken")

	# Item 1 correct first try (She): star earned, completed panel filled.
	await _tap_choice(screen, "She")
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("05_item01_correct")
	_log_state(screen, "item 1 correct")
	_check(int(screen.get("stars")) == 1, "item 1 first-try star earned")
	_check(str(screen.get("displayed_sentence")) == "She helped her friend.", "item 1 completed sentence shown")

	# Item 2 wrong (her), then retry correct (said): no new star.
	await _press_next(screen)
	await _frames(8)
	await _tap_choice(screen, "her")
	await _frames(6)
	await RenderingServer.frame_post_draw
	await _shot("06_item02_wrong")
	_log_state(screen, "item 2 wrong")
	_check(int(screen.get("stars")) == 1, "wrong tap earns no star")
	_check(bool(screen.get("answered")) == false, "wrong tap keeps item 2 open")
	await _tap_choice(screen, "said")
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("07_item02_correct_retry")
	_log_state(screen, "item 2 correct after retry")
	_check(int(screen.get("stars")) == 1, "retry correct earns no star")
	_check(bool(screen.get("answered")), "retry correct resolves item 2")

	# Items 3, 4, 5, 10, 15, 17, 18, 20 stops (blank-rendering edge cases).
	var named_stops: Dictionary = {
		3: "08_item03_unanswered",
		4: "09_item04_unanswered",
		5: "11_item05",
		10: "12_item10",
		15: "13_item15",
		17: "14_item17_unanswered",
		18: "15_item18_unanswered",
		20: "16_item20_unanswered",
	}
	for target: int in [3, 4, 5, 10, 15, 17, 18, 20]:
		while _current_number(screen) < target and not bool(screen.get("completed")):
			await _answer_current(screen)
			await _press_next(screen)
		await _frames(6)
		await RenderingServer.frame_post_draw
		await _shot(str(named_stops[target]))
		_log_state(screen, "item %d" % target)
		if target == 4:
			# Item 4 correct state: period-glued blank replaced in main sentence.
			await _answer_current(screen)
			await _frames(6)
			await RenderingServer.frame_post_draw
			await _shot("10_item04_correct")
			_log_state(screen, "item 4 correct")
			await _press_next(screen)

	# Item 20 correct -> FINISH -> review intro (item 2 was missed).
	await _answer_current(screen)
	await _frames(6)
	await RenderingServer.frame_post_draw
	await _shot("17_item20_finish_ready")
	await _press_next(screen)
	await _frames(12)
	await RenderingServer.frame_post_draw
	await _shot("18_review_intro")
	_log_state(screen, "review intro")
	_check(bool(screen.get("review_intro")), "missed item routes to review intro")
	_check(bool(screen.get("completed")) == false, "not completed before review")

	var review_start: Button = _find(screen, "ReviewStartButton") as Button
	_check(review_start != null, "START REVIEW button exists")
	if review_start != null:
		review_start.pressed.emit()
	await _frames(10)
	await _answer_current(screen)
	await _frames(6)
	await _press_next(screen)
	await _frames(10)
	await RenderingServer.frame_post_draw
	await _shot("19_completion")
	_log_state(screen, "completion")
	_check(bool(screen.get("completed")), "review finish completes the mission")
	_check(int(screen.get("stars")) == 19, "19 first-try stars recorded on screen")
	if gs != null:
		var rec: Dictionary = gs.call("word_trail_step", "gymnasium", "step4") as Dictionary
		_check(int(rec.get("correct", 0)) == 19 and int(rec.get("attempts", 0)) == 1, "step4 recorded 19/20 once")

	# PRACTICE AGAIN -> perfect replay -> completion again -> BACK TO GYM.
	var again: Button = _find(screen, "PracticeAgainButton") as Button
	_check(again != null, "PRACTICE AGAIN exists on completion")
	if again != null:
		again.pressed.emit()
	await _frames(12)
	await RenderingServer.frame_post_draw
	await _shot("20_practice_again_item1")
	_log_state(screen, "practice again item 1")
	_check(int(screen.get("stars")) == 0, "replay resets stars")
	var guard: int = 0
	while not bool(screen.get("completed")) and guard < 300:
		guard += 1
		if bool(screen.get("review_intro")):
			var rs_btn: Button = _find(screen, "ReviewStartButton") as Button
			if rs_btn != null:
				rs_btn.pressed.emit()
			await _frames(8)
			continue
		if not bool(screen.get("answered")):
			await _answer_current(screen)
			await _frames(2)
		await _press_next(screen)
		await _frames(2)
	await _frames(10)
	await RenderingServer.frame_post_draw
	await _shot("21_completion_again")
	_log_state(screen, "replay completion")
	_check(int(screen.get("stars")) == 20, "perfect replay earns 20 stars")
	if gs != null:
		var rec2: Dictionary = gs.call("word_trail_step", "gymnasium", "step4") as Dictionary
		_check(int(rec2.get("correct", 0)) == 20 and int(rec2.get("attempts", 0)) == 2,
			"step4 best rises to 20 with attempts 2")

	var back: Button = _find(screen, "BackToGymButton") as Button
	_check(back != null, "completion card has BACK TO GYM")
	if back != null:
		back.pressed.emit()
		await _frames(30)
		await RenderingServer.frame_post_draw
		await _shot("22_back_to_gym")
		var hub: Node = _find(_overlay, "WordTrailSession")
		_check(hub != null, "BACK TO GYM returns to the Gym hub")
	_finish()


func _current_number(screen: Node) -> int:
	if bool(screen.get("in_review")):
		return 20
	return int(screen.get("item_index")) + 1


func _answer_current(screen: Node) -> void:
	var items: Array = screen.get("items") as Array
	var idx: int = _current_index(screen)
	if idx < 0 or idx >= items.size():
		return
	var answer: String = str((items[idx] as Dictionary).get("answer", ""))
	await _tap_choice(screen, answer)


func _current_index(screen: Node) -> int:
	if bool(screen.get("in_review")):
		var queue: Array = screen.get("review_queue") as Array
		var pos: int = int(screen.get("review_pos"))
		if pos >= 0 and pos < queue.size():
			return int(queue[pos])
	return int(screen.get("item_index"))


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
	var star_label: Label = _find(screen, "StarCountLabel") as Label
	print("   %s | item='%s' | stars='%s' | stars_var=%d | audio_request='%s'" % [
		label,
		item_label.text if item_label != null else "?",
		star_label.text if star_label != null else "?",
		int(screen.get("stars")),
		str(screen.get("last_audio_request")),
	])
	var pres: Node = screen.get("_presentation")
	if pres != null:
		var girl: Node3D = pres.get("_girl_avatar") as Node3D
		var boy: Node3D = pres.get("_boy_avatar") as Node3D
		var gf: Control = _find(screen, "GirlFlank") as Control
		var bf: Control = _find(screen, "BoyFlank") as Control
		var cont: Control = _find(screen, "GymBackdrop") as Control
		print("   DBG girl_pos=%s girl_vis=%s boy_pos=%s boy_vis=%s girlflank=%s boyflank=%s container=%s" % [
			str(girl.position) if girl != null else "null",
			str(girl.visible) if girl != null else "?",
			str(boy.position) if boy != null else "null",
			str(boy.visible) if boy != null else "?",
			str(gf.get_global_rect()) if gf != null else "null",
			str(bf.get_global_rect()) if bf != null else "null",
			str(cont.get_global_rect()) if cont != null else "null",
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
	print("RESULT: %s" % ("PASS" if _failures == 0 else "FAIL - %d" % _failures))
	quit(0 if _failures == 0 else 1)
