extends Node
## Development-only transition probe.
##
## Measures the real Player Hub -> VillageWorld path: the button press, the
## prewarm/threaded load handoff, the scene change, `VillageWorld._ready()`, the
## first rendered frame, and the first frame on which the world and avatar are
## both processing. Detaches itself from `current_scene` first so the two real
## scene changes cannot free it.
##
## Run windowed for draw/frame timings:
##   Godot.exe --path <project> --resolution 1280x720 res://scenes/tools/transition_probe.tscn
## Press immediately instead of waiting for the automatic prewarm:
##   ... -- --wait-frames=8

const HUB_SCENE: String = "res://scenes/ui/PlayerHub.tscn"
const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"


func _ready() -> void:
	# Survive both scene changes: only the current scene is freed.
	if get_tree().current_scene == self:
		get_tree().current_scene = null
	await get_tree().process_frame

	# Read-only use of the real profile when one exists. If the machine has no
	# profile, set one in memory only: the hub needs a name to build its board,
	# and this probe never saves.
	var had_profile: bool = GameState.has_profile()
	if not had_profile:
		GameState.set_profile("Probe", "boy")
	print("TRANSITION_PROFILE had=%s used=%s" % [str(had_profile), str(GameState.has_profile())])

	var hub_error: int = get_tree().change_scene_to_file(HUB_SCENE)
	if hub_error != OK:
		print("TRANSITION_JSON=" + JSON.stringify({"error": "hub load failed", "code": hub_error}))
		get_tree().quit(1)
		return
	var hub: Node = await _await_scene(HUB_SCENE, 600)
	if hub == null:
		print("TRANSITION_JSON=" + JSON.stringify({"error": "hub did not arrive"}))
		get_tree().quit(1)
		return
	await get_tree().process_frame

	var map_button: Button = _find_button(hub, "MapButton")
	if map_button == null:
		print("TRANSITION_JSON=" + JSON.stringify({"error": "MapButton not found", "has_profile": GameState.has_profile()}))
		get_tree().quit(1)
		return

	# Let the hub's own fade settle and give an automatic prewarm time to finish, so this
	# run measures the press-to-world path rather than the hub's first frame. Pass
	# `-- --wait-frames=8` to measure a learner who presses Play immediately instead.
	var wait_frames: int = 180
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--wait-frames="):
			wait_frames = maxi(0, int(argument.trim_prefix("--wait-frames=")))
	for frame: int in wait_frames:
		await get_tree().process_frame

	var result: Dictionary = {
		"renderer": ProjectSettings.get_setting("rendering/renderer/rendering_method", ""),
		"display": DisplayServer.get_name(),
		"window": {
			"width": DisplayServer.window_get_size().x,
			"height": DisplayServer.window_get_size().y,
		},
		"has_profile": GameState.has_profile(),
		"village_prewarmed_before_press": SceneRouter.is_scene_prewarmed(WORLD_SCENE),
	}

	# Lambdas capture local variables by value in GDScript. Use a Dictionary, which is a
	# reference type, so the signal callback can actually record the timestamp.
	var changed_state: Dictionary = {"us": 0}
	var changed: Callable = func(path: String) -> void:
		if path == WORLD_SCENE and int(changed_state["us"]) == 0:
			changed_state["us"] = Time.get_ticks_usec()
	SceneRouter.scene_changed.connect(changed)

	var press_us: int = Time.get_ticks_usec()
	map_button.emit_signal("pressed")
	var load_return_us: int = Time.get_ticks_usec()
	result["press_to_load_return_ms"] = float(load_return_us - press_us) / 1000.0

	var world: Node = await _await_scene(WORLD_SCENE, 1800)
	if world == null:
		print("TRANSITION_JSON=" + JSON.stringify({"error": "world did not arrive"}))
		get_tree().quit(1)
		return
	var scene_ready_us: int = Time.get_ticks_usec()
	var scene_changed_us: int = int(changed_state["us"])
	if scene_changed_us == 0:
		scene_changed_us = scene_ready_us
	result["router_dispatch_ms"] = float(scene_changed_us - press_us) / 1000.0
	result["press_to_scene_ready_ms"] = float(scene_ready_us - press_us) / 1000.0
	result["router_dispatch_to_scene_ready_ms"] = float(scene_ready_us - scene_changed_us) / 1000.0
	result["village_ready_ms"] = VillageWorld.last_ready_ms
	result["static_batch_ms"] = StaticMeshBatcher.last_batch_ms

	# `_await_scene` resumes on the process frame after `_ready()` and after the first
	# village frame has been drawn, so `press_to_scene_ready_ms` already includes that first
	# frame. This extra draw sample is the next frame, used only to keep the frame clock
	# grounded; the first-frame cost is `press_to_scene_ready_ms - village_ready_ms`.
	var first_frame_us: int = 0
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		first_frame_us = Time.get_ticks_usec()
	else:
		await get_tree().process_frame
		first_frame_us = Time.get_ticks_usec()
	result["post_ready_frame_ms"] = float(first_frame_us - scene_ready_us) / 1000.0
	result["press_to_first_frame_ms"] = float(first_frame_us - press_us) / 1000.0

	var interactive_us: int = first_frame_us
	var player: Node = world.get_node_or_null("Player")
	var frames_waited: int = 0
	while frames_waited < 300:
		player = world.get_node_or_null("Player")
		var hud: Node = world.get_node_or_null("HUD")
		if player != null and player.is_inside_tree() and player.is_physics_processing() \
				and world.is_processing() and hud != null:
			interactive_us = Time.get_ticks_usec()
			break
		frames_waited += 1
		await get_tree().process_frame
	result["first_frame_to_interactive_ms"] = float(interactive_us - first_frame_us) / 1000.0
	result["press_to_interactive_ms"] = float(interactive_us - press_us) / 1000.0
	result["interactive_wait_frames"] = frames_waited

	# Do a short sample after arrival so the same run also reports steady state.
	var draw_sum: float = 0.0
	var frame_sum: float = 0.0
	var frame_max: float = 0.0
	var last_us: int = Time.get_ticks_usec()
	for frame: int in 60:
		await get_tree().process_frame
		var now_us: int = Time.get_ticks_usec()
		frame_sum += float(now_us - last_us) / 1000.0
		frame_max = maxf(frame_max, float(now_us - last_us) / 1000.0)
		last_us = now_us
		draw_sum += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	result["steady_avg_frame_ms"] = frame_sum / 60.0
	result["steady_max_frame_ms"] = frame_max
	result["steady_avg_draw_calls"] = draw_sum / 60.0
	result["video_mem_mb"] = float(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) / 1048576.0
	result["texture_mem_mb"] = float(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)) / 1048576.0

	print("TRANSITION_JSON=" + JSON.stringify(result))

	if OS.get_cmdline_user_args().has("--second-entry"):
		await _measure_second_entry()

	get_tree().quit(0)


## Optional second arrival in the same process. The first village load has populated the
## ResourceLoader cache, so this measures the subsequent-entry path rather than a cold read.
func _measure_second_entry() -> void:
	if not SceneRouter.goto_scene(HUB_SCENE):
		print("TRANSITION_JSON_SECOND=" + JSON.stringify({"error": "hub return failed"}))
		return
	var hub: Node = await _await_scene(HUB_SCENE, 900)
	if hub == null:
		print("TRANSITION_JSON_SECOND=" + JSON.stringify({"error": "hub did not return"}))
		return
	for frame: int in 180:
		await get_tree().process_frame
	var button: Button = _find_button(hub, "MapButton")
	if button == null:
		print("TRANSITION_JSON_SECOND=" + JSON.stringify({"error": "MapButton not found"}))
		return
	var second: Dictionary = {
		"village_prewarmed_before_press": SceneRouter.is_scene_prewarmed(WORLD_SCENE),
	}
	var press_us: int = Time.get_ticks_usec()
	button.emit_signal("pressed")
	var world: Node = await _await_scene(WORLD_SCENE, 1800)
	if world == null:
		print("TRANSITION_JSON_SECOND=" + JSON.stringify({"error": "world did not return"}))
		return
	var ready_us: int = Time.get_ticks_usec()
	second["press_to_scene_ready_ms"] = float(ready_us - press_us) / 1000.0
	second["village_ready_ms"] = VillageWorld.last_ready_ms
	second["static_batch_ms"] = StaticMeshBatcher.last_batch_ms
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var first_frame_us: int = Time.get_ticks_usec()
		second["press_to_first_frame_ms"] = float(first_frame_us - press_us) / 1000.0
	else:
		await get_tree().process_frame
		var first_frame_us: int = Time.get_ticks_usec()
		second["press_to_first_frame_ms"] = float(first_frame_us - press_us) / 1000.0
	print("TRANSITION_JSON_SECOND=" + JSON.stringify(second))


func _await_scene(path: String, max_frames: int) -> Node:
	for frame: int in max_frames:
		await get_tree().process_frame
		var current: Node = get_tree().current_scene
		if current != null and current.scene_file_path == path:
			return current
	return null


func _find_button(root: Node, name: String) -> Button:
	var direct: Node = root.find_child(name, true, false)
	if direct is Button:
		return direct as Button
	for child: Node in root.get_children():
		var found: Button = _find_button(child, name)
		if found != null:
			return found
	return null
