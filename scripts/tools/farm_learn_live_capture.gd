extends SceneTree
## TEMPORARY live-game visual QA for FARM / LEARN. Not part of the test suite.
##
## Launches the production VillageWorld, walks the real marker -> overlay -> Farm hub ->
## LEARN path with the production buttons and signals, plays through representative items
## and captures the rendered window at each stop.

const OUT: String = "C:/Users/Rolemar Campos/AppData/Local/Temp/opencode/farm_learn_live"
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

	# Stand at the Farm marker exactly as the learner would, then run the production
	# marker detection and the same _open_active_marker() the ENTER key calls.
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
	player.global_position = farm_entry.get("anchor", Vector3.ZERO) as Vector3
	await _frames(12)
	_world.call("_update_interaction")
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("01_village_farm")

	_world.call("_open_active_marker")
	await _frames(20)
	await RenderingServer.frame_post_draw
	_overlay = _world.get_node_or_null("ActivityOverlay")
	_check(_overlay != null and bool(_overlay.call("is_open")), "Farm marker opens the activity overlay")
	await _shot("02_farm_hub")

	# The production LEARN card in the Farm hub.
	var learn_hit: Button = _find(_overlay, "Open_step1") as Button
	_check(learn_hit != null, "Farm hub has the LEARN card (Open_step1)")
	if learn_hit == null:
		_finish()
		return
	learn_hit.pressed.emit()
	await _frames(20)
	await RenderingServer.frame_post_draw
	var screen: Node = _find(_overlay, "FarmWordCards")
	_check(screen != null, "LEARN opens FarmWordCards")
	if screen == null:
		_finish()
		return
	await _shot("03_learn_item01")
	_log_state(screen, "item 1")

	# Main word card + speaker both reach the audio layer.
	var word_card: Button = _find(screen, "WordCard") as Button
	var speaker: Button = _find(screen, "SpeakerButton") as Button
	_check(word_card != null, "main word card exists")
	_check(speaker != null, "speaker button exists")
	if word_card != null:
		word_card.pressed.emit()
		await _frames(2)
		print("   word card -> request='%s' audio_ok=%s" % [screen.get("last_audio_request"), str(screen.get("last_audio_ok"))])
	if speaker != null:
		speaker.pressed.emit()
		await _frames(2)
		print("   speaker   -> request='%s' audio_ok=%s" % [screen.get("last_audio_request"), str(screen.get("last_audio_ok"))])

	# Five vocabulary cards: tap HELP, check the board follows, then NEXT returns.
	var help_card: Button = _find(screen, "WordCard_help") as Button
	_check(help_card != null, "HELP vocabulary card exists")
	if help_card != null:
		help_card.pressed.emit()
		await _frames(4)
		_check(int(screen.get("preview_index")) == 2, "HELP card previews its matching item")
		_check((_find(screen, "WordCard") as Button).text == "help", "board word follows the vocabulary card")
		await RenderingServer.frame_post_draw
		await _shot("04_learn_palette_help")

	var previous: Button = _find(screen, "PreviousButton") as Button
	if previous != null:
		previous.pressed.emit()
		await _frames(3)
		_check(int(screen.get("item_index")) == 0, "PREVIOUS returns to item 1")

	# Walk the 20-item sequence, stopping on the requested representatives.
	var stops: Dictionary = {5: "05_learn_item05", 10: "06_learn_item10", 11: "07_learn_item11",
		15: "08_learn_item15", 20: "09_learn_item20"}
	for target: int in [5, 10, 11, 15, 20]:
		while int(screen.get("item_index")) < target - 1 and not bool(screen.get("completed")):
			(_find(screen, "NextButton") as Button).pressed.emit()
			await _frames(2)
		await RenderingServer.frame_post_draw
		await _shot(str(stops[target]))
		_log_state(screen, "item %d" % target)

	# FINISH on item 20 -> completion card.
	(_find(screen, "NextButton") as Button).pressed.emit()
	await _frames(10)
	await RenderingServer.frame_post_draw
	_check(bool(screen.get("completed")), "item 20 reaches the completion card")
	await _shot("10_complete")

	var stars_after: int = int(gs.get("stars")) if gs != null else 0
	_check(stars_after == stars_before, "LEARN awards no stars (%d -> %d)" % [stars_before, stars_after])
	if gs != null:
		_check(not bool(gs.call("is_mission_completed", "farm")), "LEARN does not complete the Farm location")

	# BACK TO FARM returns to the Farm hub.
	var back: Button = _find(screen, "BackToFarmButton") as Button
	_check(back != null, "completion card has BACK TO FARM")
	if back != null:
		back.pressed.emit()
		await _frames(20)
		await RenderingServer.frame_post_draw
		await _shot("11_back_to_farm")
		var hub: Node = _find(_overlay, "WordTrailSession")
		_check(hub != null, "BACK TO FARM returns to the Farm hub")
	_finish()


func _log_state(screen: Node, label: String) -> void:
	var progress: Label = _find(screen, "ProgressLabel") as Label
	var word: Button = _find(screen, "WordCard") as Button
	var targets: Array[String] = []
	for child: Node in (_find(screen, "SentenceTokens").get_children() if _find(screen, "SentenceTokens") != null else []):
		if str(child.name).begins_with("TargetToken"):
			targets.append((child as Label).text.strip_edges())
	var clue: Control = _find(screen, "PictureClueFrame") as Control
	var index: int = int(screen.get("item_index")) + 1
	print("   %s | %s | word='%s' | highlighted=%s | picture=%s" % [
		label, progress.text if progress != null else "?", word.text if word != null else "?",
		str(targets), str(clue != null and clue.visible)])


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
