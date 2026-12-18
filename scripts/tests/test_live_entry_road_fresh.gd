extends Node
## Fresh-save live-entry regression (device-found classes):
##   * GIRL: fresh profile in the live village must find the ROAD marker,
##     see locked feedback (not a silent dead-end), then unlock Road via a
##     real Home PLAY attempt and open the Road hub.
##   * BOY: CharacterSelect previews build for both ids, and the Hub's
##     Adventure button reaches the live VillageWorld with the boy avatar
##     (skin + baseball cap) processing.

const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const HUB_SCENE: String = "res://scenes/ui/PlayerHub.tscn"
const CHAR_SELECT_SCENE: String = "res://scenes/ui/CharacterSelect.tscn"

var _failures: int = 0
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("test_live_entry_road_fresh")
	ActivityReviewMode.set_test_override(false)
	await _case_previews()
	await _case_fresh_girl_road()
	await _case_fresh_boy_via_hub()
	if _save != null and not _save.finish():
		_failures += 1
	if _failures == 0:
		print("RESULT: PASS - fresh live entry (girl road lock/unlock, boy via hub).")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d live-entry error(s)." % _failures)
	get_tree().quit(1)


func _case_previews() -> void:
	GameState.reset_progress()
	var screen: Node = (load(CHAR_SELECT_SCENE) as PackedScene).instantiate()
	add_child(screen)
	# Bounded poll instead of a fixed 30-frame settle: the village prewarm is
	# threaded and takes seconds on a cold process. The checks below still fail
	# if the previews never build.
	var waited: int = 0
	while waited < 1800:
		var v: Node = screen.get("village") as Node
		if screen.get("boy_preview") != null and screen.get("girl_preview") != null \
				and v != null and is_instance_valid(v) and bool(v.get("_build_finished")):
			break
		await get_tree().process_frame
		waited += 1
	var boy: Object = screen.get("boy_preview")
	var girl: Object = screen.get("girl_preview")
	_check(boy != null, "boy preview built")
	_check(girl != null, "girl preview built")
	if boy != null:
		_check(str(boy.get("skin_key")) == "kenney_school_boy_v2", "boy preview skin")
		_check(not bool(boy.get("simulate_physics")), "boy preview physics off")
		_check((boy as Node).find_child("BaseballCapAttachment", true, false) != null,
			"boy preview cap attached")
	if girl != null:
		_check(str(girl.get("skin_key")) == "kenney_school_girl_v2", "girl preview skin")
		_check(not bool(girl.get("simulate_physics")), "girl preview physics off")
	var village: Node = screen.get("village") as Node
	_check(village != null and bool(village.get("hub_mode")), "preview village is hub_mode")
	_check(village != null and village.get_node_or_null("Player") == null,
		"preview village has no gameplay player")
	screen.queue_free()
	await _settle(5)


func _case_fresh_girl_road() -> void:
	GameState.reset_progress()
	GameState.set_profile("TEST_PLAYER_ONLY", "girl")
	_check(str(GameState.unlocked_locations) == str(["home"]),
		"fresh profile unlocks home only")
	_check(not GameState.progression().can_start_session(
			"road", GameState.unlocked_locations),
		"fresh profile cannot start road")
	var world: Node = await _spawn_village()
	if world == null:
		return
	var player: Node3D = world.get_node_or_null("Player") as Node3D
	_check(player != null and player.is_physics_processing(), "girl live player processing")
	if player != null:
		_check(str(player.get("skin_key")) == "kenney_school_girl_v2", "girl live skin applied")
	var marker: Node = world.get_node_or_null("Markers/Marker_road")
	_check(marker != null, "road marker node exists for fresh save")
	var home_anchor_v: Variant = world.call("marker_anchor", "home")
	var home_anchor: Vector3 = home_anchor_v
	_check(home_anchor != Vector3.ZERO, "home marker anchor resolved")
	if player != null:
		player.global_position = home_anchor + Vector3(0.0, 0.2, 0.0)
	await _settle(10)
	var home_prompt: Label = world.get("_prompt") as Label
	_check(
		home_prompt != null and home_prompt.text == "E - START",
		"fresh home prompt says E - START on desktop"
	)
	var home_prompt_panel: PanelContainer = world.get_node_or_null(
		"HUD/HUDRoot/InteractPrompt") as PanelContainer
	_check(
		home_prompt_panel != null and home_prompt_panel.visible,
		"fresh home prompt is visible"
	)
	var anchor_v: Variant = world.call("marker_anchor", "road")
	var anchor: Vector3 = anchor_v
	_check(anchor != Vector3.ZERO, "road marker anchor resolved")
	if player == null:
		world.queue_free()
		await _settle(5)
		return
	player.global_position = anchor + Vector3(0.0, 0.2, 0.0)
	await _settle(10)
	_check(str(world.call("active_marker_id")) == "road", "road marker active in ring")
	var prompt_panel: PanelContainer = world.get_node_or_null(
		"HUD/HUDRoot/InteractPrompt") as PanelContainer
	_check(prompt_panel != null and prompt_panel.visible, "interact prompt visible at road")
	var prompt_label: Label = world.get("_prompt") as Label
	var expected_lock_text: String = GameState.progression().access_message(
		"road", GameState.unlocked_locations)
	_check(prompt_label != null and not prompt_label.text.contains("ENTER ROAD")
		and not prompt_label.text.contains("TAP TO ENTER ROAD"),
		"locked prompt does not promise entry")
	_check(prompt_label != null and prompt_label.text == expected_lock_text,
		"locked prompt shows the access explanation")
	var overlay: Object = world.get("_overlay")
	if prompt_panel != null:
		await _tap_control(prompt_panel)
	await _settle(10)
	_check(overlay != null and not bool(overlay.call("is_open")),
		"locked road tap does not open overlay")
	prompt_panel = world.get("_prompt_panel") as PanelContainer
	_check(prompt_panel != null and prompt_panel.is_visible_in_tree(),
		"locked feedback stays visible after tap")
	GameState.record_attempt("home", 20, 20)
	_check(GameState.progression().can_start_session(
			"road", GameState.unlocked_locations),
		"road unlocked after real home attempt")
	player.global_position = anchor + Vector3(5.0, 0.2, 0.0)
	await _settle(5)
	player.global_position = anchor + Vector3(0.0, 0.2, 0.0)
	await _settle(10)
	_check(prompt_label != null and prompt_label.text == "E - ENTER ROAD",
		"unlocked prompt names the destination on desktop")
	if prompt_panel != null and is_instance_valid(prompt_panel):
		await _tap_control(prompt_panel)
	await _settle(30)
	_check(overlay != null and bool(overlay.call("is_open")),
		"unlocked road tap opens overlay")
	if overlay != null and bool(overlay.call("is_open")):
		_check(str(overlay.call("hosted_screen")).contains("WordTrailSession"),
			"road opens the word trail hub")
		overlay.call("close")
		await _settle(10)
		_check(not bool(overlay.call("is_open")), "overlay closes back to village")
	world.queue_free()
	await _settle(5)


func _case_fresh_boy_via_hub() -> void:
	GameState.reset_progress()
	GameState.set_profile("TEST_PLAYER_ONLY", "boy")
	if get_tree().current_scene == self:
		get_tree().current_scene = null
	SceneRouter.goto_scene(HUB_SCENE)
	var hub: Node = await _await_scene(HUB_SCENE, 1800)
	_check(hub != null, "boy flow reaches PlayerHub")
	if hub == null:
		return
	var adventure: Button = hub.find_child("AdventureMapButton", true, false) as Button
	if adventure == null:
		adventure = hub.find_child("ContinueAdventureButton", true, false) as Button
	_check(adventure != null, "hub adventure button exists")
	if adventure != null:
		adventure.pressed.emit()
	var world: Node = await _await_scene(VILLAGE_SCENE, 3600)
	_check(world != null, "boy flow reaches live VillageWorld via hub button")
	if world == null:
		return
	await _settle(10)
	var player: Node3D = world.get_node_or_null("Player") as Node3D
	_check(player != null and player.is_physics_processing(), "boy live player processing")
	if player != null:
		_check(str(player.get("skin_key")) == "kenney_school_boy_v2", "boy live skin applied")
		_check(player.find_child("BaseballCapAttachment", true, false) != null,
			"boy cap attached in live village")
	_check(not SceneRouter.is_changing_scene(), "router not stuck after boy entry")
	world.queue_free()
	await _settle(5)


func _spawn_village() -> Node:
	var world: Node = (load(VILLAGE_SCENE) as PackedScene).instantiate()
	add_child(world)
	await _settle(45)
	return world


func _await_scene(path: String, max_frames: int) -> Node:
	for frame: int in max_frames:
		var current: Node = get_tree().current_scene
		if current != null and current.scene_file_path == path:
			return current
		await get_tree().process_frame
	return null


func _settle(frames: int) -> void:
	for frame: int in frames:
		await get_tree().process_frame


func _tap_control(control: Control) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = 1
	event.position = control.get_global_rect().get_center()
	event.pressed = true
	get_viewport().push_input(event, true)
	await _settle(1)
	event.pressed = false
	get_viewport().push_input(event, true)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ok   %s" % message)
		return
	_failures += 1
	print("   FAIL %s" % message)
