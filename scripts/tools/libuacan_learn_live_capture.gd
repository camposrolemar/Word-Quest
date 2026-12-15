extends SceneTree
## Live-game visual QA for SESSION 7 LIBUACAN / Activity 1 - LEARN. Not part of the suite.
##
## Launches the production VillageWorld, walks the real marker -> overlay -> Libuacan
## hub -> LEARN path with the production buttons and signals, plays through
## representative learning items and the audio-free recognition round, and captures
## the rendered window at each stop.
##
##   & "C:\dev\godot\Godot.exe" --path "C:\Maglambing-Word-Quest" --resolution 1280x720 `
##       --script res://scripts/tools/libuacan_learn_live_capture.gd -- `
##       --test-save-dir=user://__test_saves__/libuacan_live_capture/local

const OUT: String = "C:/Users/Rolemar Campos/AppData/Local/Temp/opencode/libuacan_learn_live"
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
		ActivityReviewMode.set_test_override(false)
		gs.call("reset_progress")
		gs.call("set_profile", "Ana", "girl")
		gs.call("unlock_location", "libuacan_cold_spring")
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

	# Stand at the Libuacan marker exactly as the learner would, then run the
	# production marker detection and the same _open_active_marker() ENTER calls.
	var player: Node3D = _world.get_node_or_null("Player") as Node3D
	var markers: Array = _world.get("_markers") as Array
	var spring_entry: Dictionary = {}
	for entry: Dictionary in markers:
		if str(entry.get("id", "")) == "libuacan_cold_spring":
			spring_entry = entry
			break
	_check(player != null, "production Player exists")
	_check(not spring_entry.is_empty(), "Libuacan marker is registered in the village")
	if player == null or spring_entry.is_empty():
		_finish()
		return
	player.global_position = spring_entry.get("anchor", Vector3.ZERO) as Vector3
	await _frames(12)
	_world.call("_update_interaction")
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("01_village_libuacan")

	_world.call("_open_active_marker")
	await _frames(20)
	await RenderingServer.frame_post_draw
	_overlay = _world.get_node_or_null("ActivityOverlay")
	_check(_overlay != null and bool(_overlay.call("is_open")), "Libuacan marker opens the activity overlay")
	await _shot("02_libuacan_hub")

	# The production LEARN card in the Libuacan hub.
	var learn_hit: Button = _find(_overlay, "Open_step1") as Button
	_check(learn_hit != null, "Libuacan hub has the LEARN card (Open_step1)")
	if learn_hit == null:
		_finish()
		return
	learn_hit.pressed.emit()
	await _frames(30)
	await RenderingServer.frame_post_draw
	var screen: Node = _find(_overlay, "LibuacanWordCards")
	_check(screen != null, "LEARN opens LibuacanWordCards inside the overlay")
	if screen == null:
		_finish()
		return
	await _shot("03_learn_item01")
	_log_state(screen, "item 1")

	# Whole-card taps reach the audio layer (one control per word).
	var the_card: Button = _find(screen, "WordCard_the") as Button
	var said_card: Button = _find(screen, "WordCard_said") as Button
	var we_card: Button = _find(screen, "WordCard_we") as Button
	_check(the_card != null, "the word card exists")
	_check(said_card != null, "said word card exists")
	_check(we_card != null, "we word card exists")
	_check(_find(screen, "SpeakerButton_the") == null, "no separate speaker buttons exist")
	if the_card != null:
		the_card.pressed.emit()
		await _frames(3)
		print("   the card   -> request='%s' audio_ok=%s" % [screen.get("last_audio_request"), str(screen.get("last_audio_ok"))])
	if said_card != null:
		said_card.pressed.emit()
		await _frames(3)
		print("   said card  -> request='%s' audio_ok=%s" % [screen.get("last_audio_request"), str(screen.get("last_audio_ok"))])
	if we_card != null:
		we_card.pressed.emit()
		await _frames(4)
		_check(_sentence_text(screen) == "We visit the spring.", "we card previews its matching sentence")
		await RenderingServer.frame_post_draw
		await _shot("04_learn_card_we")

	var previous: Button = _find(screen, "PreviousButton") as Button
	if previous != null:
		previous.pressed.emit()
		await _frames(6)
		previous.pressed.emit()
		await _frames(6)

	# Walk the 20-item learning sequence, stopping on representatives.
	var stops: Dictionary = {5: "05_learn_item05", 10: "06_learn_item10", 20: "07_learn_item20"}
	for target: int in [5, 10, 20]:
		while int(screen.get("item_index")) < target - 1 and not bool(screen.get("completed")):
			(_find(screen, "NextButton") as Button).pressed.emit()
			await _frames(3)
		await _frames(6)
		await RenderingServer.frame_post_draw
		await _shot(str(stops[target]))
		_log_state(screen, "item %d" % target)

	# Item 20 NEXT enters the audio-free recognition round.
	(_find(screen, "NextButton") as Button).pressed.emit()
	await _frames(20)
	await RenderingServer.frame_post_draw
	_check(bool(screen.call("is_recognition_phase")), "item 20 NEXT enters recognition")
	_check(_font_text(screen, "ProgressLabel").begins_with("FIND"), "progress shows FIND prefix in recognition")
	await _shot("08_recognize_blank01")
	_log_state(screen, "recognize 1")

	# Wrong tap: feedback, stays. Correct tap: advances.
	var target_word: String = str(screen.call("current_target_word"))
	(_find(screen, "WordCard_and" if target_word != "and" else "WordCard_we") as Button).pressed.emit()
	await _frames(6)
	_check(int(screen.get("recognition_index")) == 0, "wrong recognition tap stays on the item")
	await RenderingServer.frame_post_draw
	await _shot("09_recognize_wrong")
	(_find(screen, "WordCard_%s" % target_word) as Button).pressed.emit()
	await _frames(10)
	await RenderingServer.frame_post_draw
	await _shot("10_recognize_correct_hold")
	_check(int(screen.get("recognition_index")) == 0, "praise hold keeps the completed sentence visible")
	await _frames(110)
	_check(int(screen.get("recognition_index")) == 1, "correct recognition tap advances after the hold")

	# Finish the remaining blanks correctly -> completion card.
	var guard: int = 0
	while not bool(screen.get("completed")) and guard < 30:
		guard += 1
		var need: String = str(screen.call("current_target_word"))
		var card: Button = _find(screen, "WordCard_%s" % need) as Button
		if card == null:
			break
		card.pressed.emit()
		await _frames(110)
	await _frames(10)
	await RenderingServer.frame_post_draw
	_check(bool(screen.get("completed")), "recognition reaches the completion card")
	await _shot("11_complete")

	var stars_after: int = int(gs.get("stars")) if gs != null else 0
	_check(stars_after == stars_before, "LEARN awards no stars (%d -> %d)" % [stars_before, stars_after])
	if gs != null:
		_check(not bool(gs.call("is_mission_completed", "libuacan_cold_spring")), "LEARN does not complete Libuacan")
		_check(not bool(gs.call("is_location_unlocked", "school")), "LEARN does not unlock School")

	# BACK TO LIBUACAN returns to the hub inside the same overlay.
	var back: Button = _find(screen, "BackToLibuacanButton") as Button
	_check(back != null, "completion card has BACK TO LIBUACAN")
	if back != null:
		back.pressed.emit()
		await _frames(25)
		await RenderingServer.frame_post_draw
		await _shot("12_back_to_libuacan")
		var hub: Node = _find(_overlay, "WordTrailSession")
		_check(hub != null, "BACK TO LIBUACAN returns to the Libuacan hub")
	_finish()


func _log_state(screen: Node, label: String) -> void:
	var progress: Label = _find(screen, "ProgressLabel") as Label
	var metrics: Dictionary = screen.get("layout_metrics") as Dictionary
	print("   %s | %s | fits=%s content=%s avail=%s | target='%s' | sentence='%s'" % [
		label,
		progress.text if progress != null else "?",
		str(metrics.get("fits", "?")),
		str(metrics.get("content_height", "?")),
		str(metrics.get("available_height", "?")),
		str(screen.call("current_target_word")),
		_sentence_text(screen)])


func _sentence_text(screen: Node) -> String:
	var tokens: Node = _find(screen, "SentenceTokens")
	if tokens == null:
		return ""
	var out: String = ""
	for child: Node in tokens.get_children():
		if child is Label:
			out += (child as Label).text
	return out.strip_edges()


func _font_text(screen: Node, node_name: String) -> String:
	var n: Node = _find(screen, node_name)
	if n is Label:
		return (n as Label).text
	if n is Button:
		return (n as Button).text
	return ""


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
	ActivityReviewMode.clear_test_override()
	print("RESULT: %s" % ("PASS" if _failures == 0 else "FAIL - %d" % _failures))
	quit(0 if _failures == 0 else 1)
