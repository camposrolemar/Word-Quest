extends Node3D
## Slim-skirt silhouette capture: the SHIPPED production skirt, exactly as a learner gets
## it, photographed from the seven angles the slim-profile pass has to be judged on.
##
## Nothing is swapped or forced: the girl is built through `VillageWorld.configure_avatar`
## (profile -> appearance -> wear_skirt -> Player3D attaches GirlSkirt.tscn to the Hips
## BoneAttachment3D), so the mesh on screen is `scripts/gameplay/player/girl_skirt.gd`.
##
## Set SKIRT_TAG to name the output folder, so the current and the slimmed profile can be
## photographed side by side without touching the script:
##   SKIRT_TAG=before Godot.exe --path <project> --resolution 1280x720 \
##       res://scenes/preview/girl_skirt_slim/SlimCapture.tscn
##
## Save data is isolated through TestSaveGuard; nothing is written outside OUT_DIR.

const OUT_ROOT: String = "C:/Maglambing-Word-Quest-review/build/screenshots/girl_skirt_slim"
const SETTLE: int = 24

var _failures: int = 0
var _written: int = 0
var _save: TestSaveGuard = null
var _camera: Camera3D = null
var _out_dir: String = OUT_ROOT + "/current"
var _anim: AnimationPlayer = null


func _ready() -> void:
	var tag: String = OS.get_environment("SKIRT_TAG")
	if tag != "":
		_out_dir = OUT_ROOT + "/" + tag
	_save = TestSaveGuard.new("girl_skirt_slim_capture")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	print("skirt_slim_capture: writing to %s" % _out_dir)
	await get_tree().process_frame
	await _run()
	if _save != null and not _save.finish():
		_failures += 1
	print("")
	if _failures == 0:
		print("SLIM CAPTURE RESULT: PASS (%d shots)." % _written)
		get_tree().quit(0)
	else:
		print("SLIM CAPTURE RESULT: FAIL - %d issue(s), %d shots." % [_failures, _written])
		get_tree().quit(1)


func _run() -> void:
	_build_studio()
	_camera = _add_camera(34.0)
	_camera.current = true
	var girl: Player3D = _make_avatar("girl", "Girl", 0.0)
	add_child(girl)
	await _frames(SETTLE)

	var skirt: Node3D = _find_named(girl, "Skirt") as Node3D
	if skirt == null:
		_fail("production GirlSkirt is missing - nothing to photograph")
		return
	_anim = _find_anim(girl)
	if _anim == null:
		_fail("girl avatar has no AnimationPlayer")
		return
	_print_mesh(skirt)

	# --- idle: the four required angles plus the two close-ups -------------------
	_play(["Idle_A", "Idle", "Idle_B"], 0.4)
	await _frames(4)
	await _shot(girl, "idle_front", 0.55, 1.8, "front")
	await _shot(girl, "idle_quarter", 0.55, 1.8, "quarter")
	await _shot(girl, "idle_side", 0.55, 1.8, "side")
	await _shot(girl, "idle_back", 0.55, 1.8, "back")
	await _shot(girl, "idle_pleats_quarter", 0.47, 1.0, "quarter")
	await _shot(girl, "idle_hem_front", 0.42, 1.1, "front")

	# --- walking ---------------------------------------------------------------
	_play(["Walk", "Walk_A", "Walking_A"], 0.30)
	await _frames(4)
	await _shot(girl, "walk_front", 0.50, 1.8, "front")
	await _shot(girl, "walk_quarter", 0.50, 1.8, "quarter")
	await _shot(girl, "walk_side", 0.50, 1.8, "side")
	await _shot(girl, "walk_hem_front", 0.42, 1.1, "front")

	# --- running ---------------------------------------------------------------
	_play(["Run", "Running_A", "Jog"], 0.30)
	await _frames(4)
	await _shot(girl, "run_front", 0.50, 1.8, "front")
	await _shot(girl, "run_quarter", 0.50, 1.8, "quarter")
	await _shot(girl, "run_side", 0.50, 1.8, "side")
	await _shot(girl, "run_hem_front", 0.42, 1.1, "front")

	# --- jumping ---------------------------------------------------------------
	_play(["Jump_Full_Short", "Jump"], 0.35)
	await _frames(4)
	await _shot(girl, "jump_front", 0.55, 1.8, "front")
	await _shot(girl, "jump_side", 0.55, 1.8, "side")
	await _shot(girl, "jump_hem_front", 0.42, 1.1, "front")


## Ring radii read straight off the shipped mesh, so each build's profile is on record next
## to its screenshots (metres, radii about the Hips axis).
func _print_mesh(skirt: Node3D) -> void:
	var instance: MeshInstance3D = null
	if skirt.get_child_count() > 0 and skirt.get_child(0) is MeshInstance3D:
		instance = skirt.get_child(0) as MeshInstance3D
	if instance == null or instance.mesh == null:
		_fail("production skirt has no mesh")
		return
	var arrays: Array = instance.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var best: Dictionary = {}
	var lowest: float = INF
	for vertex: Vector3 in vertices:
		var y: float = snappedf(vertex.y * 45.0, 0.001)
		var radius: float = sqrt(vertex.x * vertex.x + vertex.z * vertex.z) * 45.0
		best[y] = maxf(float(best.get(y, 0.0)), radius)
		lowest = minf(lowest, vertex.y * 45.0)
	var parts: PackedStringArray = PackedStringArray()
	for key: float in [0.110, 0.020, -0.050, -0.095, -0.135, -0.165]:
		parts.append("%+.3f: %.4f" % [key, float(best.get(snappedf(key, 0.001), 0.0))])
	print("   info peak radii %s, lowest fabric %+.4f m, %d verts" % [
		", ".join(parts), lowest, vertices.size(),
	])


# --- capture ---------------------------------------------------------------------------

func _shot(
	subject: Node3D,
	shot_name: String,
	focus_y: float,
	distance: float,
	view: String,
	fov: float = 34.0
) -> void:
	_camera.fov = fov
	var centre: Vector3 = subject.global_position + Vector3(0.0, focus_y, 0.0)
	var camera_pos: Vector3
	match view:
		"quarter":
			camera_pos = Vector3(centre.x + distance * 0.7, centre.y + 0.05, centre.z + distance * 0.7)
		"side":
			camera_pos = Vector3(centre.x + distance, centre.y + 0.05, centre.z)
		"back":
			camera_pos = Vector3(centre.x, centre.y + 0.05, centre.z - distance)
		_:
			camera_pos = Vector3(centre.x, centre.y + 0.05, centre.z + distance)
	_camera.look_at_from_position(camera_pos, centre, Vector3.UP)
	await _write(shot_name)


func _write(shot_name: String) -> void:
	for settle: int in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	if image == null:
		_fail("no viewport image for '%s'" % shot_name)
		return
	var path: String = "%s/%s.png" % [_out_dir, shot_name]
	if image.save_png(path) != OK:
		_fail("could not write '%s'" % path)
		return
	_written += 1
	var spread: int = _pixel_spread(image)
	if spread < 8:
		_fail("'%s' looks blank (spread %d)" % [shot_name, spread])
	else:
		print("   ok   wrote %s" % shot_name)


func _pixel_spread(image: Image) -> int:
	var low: int = 255
	var high: int = 0
	var step_x: int = maxi(1, image.get_width() / 32)
	var step_y: int = maxi(1, image.get_height() / 18)
	for y: int in range(0, image.get_height(), step_y):
		for x: int in range(0, image.get_width(), step_x):
			var colour: Color = image.get_pixel(x, y)
			for channel: float in [colour.r, colour.g, colour.b]:
				var value: int = int(channel * 255.0)
				low = mini(low, value)
				high = maxi(high, value)
	return high - low


# --- studio / avatars ------------------------------------------------------------------

func _build_studio() -> void:
	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.54, 0.72, 0.86)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.85, 0.90, 1.0)
	environment.ambient_light_energy = 0.9
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_environment: WorldEnvironment = WorldEnvironment.new()
	world_environment.environment = environment
	add_child(world_environment)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.light_energy = 1.15
	sun.shadow_enabled = false
	add_child(sun)
	var ground_mesh: PlaneMesh = PlaneMesh.new()
	ground_mesh.size = Vector2(24.0, 24.0)
	var ground_material: StandardMaterial3D = StandardMaterial3D.new()
	ground_material.albedo_color = Color(0.31, 0.48, 0.22)
	ground_material.roughness = 0.95
	var ground: MeshInstance3D = MeshInstance3D.new()
	ground.mesh = ground_mesh
	ground.material_override = ground_material
	add_child(ground)


func _make_avatar(character_id: String, node_name: String, x: float) -> Player3D:
	var player: Player3D = Player3D.new()
	player.name = node_name
	player.control_enabled = false
	player.face_movement = false
	player.simulate_physics = false
	player.analyze_gait = false
	VillageWorld.configure_avatar(player, character_id)
	player.position = Vector3(x, 0.0, 0.0)
	return player


func _add_camera(fov: float) -> Camera3D:
	var camera: Camera3D = Camera3D.new()
	camera.fov = fov
	camera.near = 0.05
	camera.far = 60.0
	add_child(camera)
	return camera


# --- animation / generic helpers -------------------------------------------------------

func _play(options: Array, fraction: float) -> void:
	if _anim == null:
		return
	var clip: String = _pick_clip(_anim, options)
	if clip == "":
		return
	_anim.play(clip)
	_anim.seek(_anim.get_animation(clip).length * fraction, true)


func _pick_clip(player: AnimationPlayer, options: Array) -> String:
	for clip: String in options:
		if player.has_animation(clip):
			return clip
	for want: String in options:
		for existing: String in player.get_animation_list():
			if existing.contains(want):
				return existing
	return ""


func _find_anim(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child: Node in node.get_children():
		var found: AnimationPlayer = _find_anim(child)
		if found != null:
			return found
	return null


func _find_named(node: Node, target: String) -> Node:
	if String(node.name).to_lower() == target.to_lower():
		return node
	for child: Node in node.get_children():
		var found: Node = _find_named(child, target)
		if found != null:
			return found
	return null


func _frames(count: int) -> void:
	for frame: int in count:
		await get_tree().process_frame


func _fail(message: String) -> void:
	_failures += 1
	print("   FAIL %s" % message)
