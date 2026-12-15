extends SceneTree
## TEMPORARY live-game visual QA for GYM / LEARN. Not part of the test suite.
##
## Launches the production VillageWorld, walks the real marker -> overlay -> Gym hub ->
## LEARN path with the production buttons and signals, taps badge/speaker/bottom badges,
## walks representative items and captures the rendered window at each stop.

const OUT: String = "C:/Users/Rolemar Campos/AppData/Local/Temp/opencode/gym_word_badges_live"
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

	var learn_hit: Button = _find(_overlay, "Open_step1") as Button
	_check(learn_hit != null, "Gym hub has the LEARN card (Open_step1)")
	if learn_hit == null:
		_finish()
		return
	learn_hit.pressed.emit()
	await _frames(30)
	await RenderingServer.frame_post_draw
	var screen: Node = _find(_overlay, "GymWordBadges")
	_check(screen != null, "LEARN opens GymWordBadges inside the overlay")
	if screen == null:
		_finish()
		return
	await _shot("03_learn_intro")
	_log_state(screen, "intro")
	_check(str(screen.get("last_audio_request")) == "", "no audio requested before START")

	var start_button: Button = _find(screen, "StartButton") as Button
	_check(start_button != null, "intro START LEARNING button exists")
	if start_button != null:
		start_button.pressed.emit()
	await _frames(10)
	await RenderingServer.frame_post_draw
	await _shot("04_item01_her")
	_log_state(screen, "item 1 her")
	_check(_word_text(screen) == "her", "item 1 badge shows her")
	_check(str(screen.get("last_audio_request")) == "", "no auto-audio on item load")

	# Main badge, speaker, and a bottom badge all reach the audio layer; the bottom
	# badge must not move the current item.
	var word_card: Button = _find(screen, "WordCard") as Button
	var speaker: Button = _find(screen, "SpeakerButton") as Button
	_check(word_card != null, "main word badge exists")
	_check(speaker != null, "speaker button exists")
	if word_card != null:
		word_card.pressed.emit()
		await _frames(3)
		_check(str(screen.get("last_audio_request")) == "her", "main badge speaks her")
	if speaker != null:
		speaker.pressed.emit()
		await _frames(3)
		_check(str(screen.get("last_audio_request")) == "her", "speaker replays her")
	var you_badge: Button = _find(screen, "WordCard_you") as Button
	_check(you_badge != null, "bottom badge 'you' exists")
	if you_badge != null:
		you_badge.pressed.emit()
		await _frames(3)
		_check(str(screen.get("last_audio_request")) == "you", "bottom badge speaks you")
		_check(int(screen.get("item_index")) == 0, "bottom badge does not advance the item")
		_check(_word_text(screen) == "her", "main badge stays on her after bottom tap")
	await RenderingServer.frame_post_draw
	await _shot("05_practice_badge_you")

	# Walk items 2-5 with a shot each stop the brief calls out.
	var named_stops: Dictionary = {
		2: "06_item02_she",
		3: "07_item03_said",
		4: "08_item04_thank",
		5: "09_item05_you",
		10: "10_item10_thank",
		15: "11_item15_thank",
		20: "12_item20_thank",
	}
	for target: int in [2, 3, 4, 5, 10, 15, 20]:
		while int(screen.get("item_index")) < target - 1 and not bool(screen.get("completed")):
			await _press_next(screen)
		await _frames(4)
		await RenderingServer.frame_post_draw
		await _shot(str(named_stops[target]))
		_log_state(screen, "item %d" % target)

	# FINISH on item 20 -> completion card.
	await _press_next(screen)
	await _frames(10)
	await RenderingServer.frame_post_draw
	_check(bool(screen.get("completed")), "item 20 reaches the completion card")
	await _shot("13_complete")

	var stars_after: int = int(gs.get("stars")) if gs != null else 0
	_check(stars_after == stars_before, "LEARN awards no stars (%d -> %d)" % [stars_before, stars_after])
	if gs != null:
		_check(not bool(gs.call("is_mission_completed", "gymnasium")), "LEARN does not complete the Gymnasium")
		_check(bool(gs.call("word_trail_step_completed", "gymnasium", "step1")), "gym step1 recorded complete")

	var back: Button = _find(screen, "BackToGymButton") as Button
	_check(back != null, "completion card has BACK TO GYM")
	if back != null:
		back.pressed.emit()
		await _frames(30)
		await RenderingServer.frame_post_draw
		await _shot("14_back_to_gym")
		var hub: Node = _find(_overlay, "WordTrailSession")
		_check(hub != null, "BACK TO GYM returns to the Gym hub")
	_finish()


func _word_text(screen: Node) -> String:
	var word_card: Button = _find(screen, "WordCard") as Button
	return word_card.text if word_card != null else ""


func _press_next(screen: Node) -> void:
	var next_button: Button = _find(screen, "NextButton") as Button
	if next_button != null:
		next_button.pressed.emit()
	await _frames(4)


func _log_state(screen: Node, label: String) -> void:
	var indicator: Label = _find(screen, "ItemLabel") as Label
	var word_card: Button = _find(screen, "WordCard") as Button
	print("   %s | indicator='%s' | badge='%s' | audio_request='%s'" % [
		label,
		indicator.text if indicator != null else "?",
		word_card.text if word_card != null else "?",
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
