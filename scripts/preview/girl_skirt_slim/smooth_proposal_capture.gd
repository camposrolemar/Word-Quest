extends Node3D
## READ-ONLY mockups: the shipped After B skirt against proposed geometry-only corrections.
##
## The production file is never touched. `current` is the real `GirlSkirt` instance built
## through `VillageWorld.configure_avatar`; every proposal is the same approved design
## (width, length, 10 knife pleats, waistband, material, hem roll) installed from
## `skirt_variant_v2.gd` on the same avatar, differing ONLY in the pleat phase, the crease
## sampling, the crease sway and the per-pleat depth wave.
##
## Shots per subject: front, quarter, side, back, plus tight crops of the front centre,
## the front-left and front-right pleats and the hem.
##
##   Godot.exe --path <project> --resolution 1280x720 \
##       res://scenes/preview/girl_skirt_slim/SmoothProposalCapture.tscn

const VARIANT_SCRIPT: GDScript = preload("res://scripts/preview/girl_skirt_refine/skirt_variant_v2.gd")

const OUT_ROOT: String = "C:/Maglambing-Word-Quest-review/build/screenshots/girl_skirt_smooth"
const SETTLE: int = 24
const BONE_SCALE: float = 45.0

## Approved After B peaks - the width stays exactly as approved in every subject.
const PEAKS: Array = [0.1170, 0.1635, 0.1964, 0.2045, 0.2114, 0.2180]
const HEIGHTS: Array = [0.110, 0.020, -0.050, -0.095, -0.135, -0.165]
const DEPTHS: Array = [0.0008, 0.0045, 0.0052, 0.0065, 0.0075, 0.0090]
const SHIFTS: Array = [0.020, 0.016, 0.008, 0.0, -0.008, -0.014]

## The shipped 8-column knife cross-section.
const AFTER_B: Array = [
	Vector3(0.00, 0.00, 1.000),
	Vector3(0.18, 0.02, 0.713),
	Vector3(0.36, 0.04, 0.182),
	Vector3(0.52, 0.07, 0.004),
	Vector3(0.66, 0.20, 0.232),
	Vector3(0.78, 0.45, 0.594),
	Vector3(0.88, 0.72, 0.865),
	Vector3(0.96, 0.95, 0.984),
]

## The same knife pleat with a gentler return: the tuck holds its deepest radius over a
## wider arc (10 % of the pleat instead of 4 %) so the fabric comes back to the peak over
## a facet three times as wide - a fold rather than a near-vertical wall.
const SOFT_RETURN: Array = [
	Vector3(0.00, 0.00, 1.000),
	Vector3(0.18, 0.02, 0.713),
	Vector3(0.36, 0.04, 0.182),
	Vector3(0.52, 0.07, 0.004),
	Vector3(0.64, 0.18, 0.232),
	Vector3(0.75, 0.42, 0.594),
	Vector3(0.84, 0.70, 0.865),
	Vector3(0.90, 0.95, 0.984),
]

var _failures: int = 0
var _written: int = 0
var _camera: Camera3D = null
var _anim: AnimationPlayer = null
var _girl: Player3D = null
var _attachment: Node = null
var _out_dir: String = OUT_ROOT


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_ROOT)
	await get_tree().process_frame
	await _run()
	print("")
	if _failures == 0:
		print("SMOOTH PROPOSAL RESULT: PASS (%d shots)." % _written)
		get_tree().quit(0)
	else:
		print("SMOOTH PROPOSAL RESULT: FAIL - %d issue(s), %d shots." % [_failures, _written])
		get_tree().quit(1)


func _run() -> void:
	_build_studio()
	_camera = _add_camera()
	_camera.current = true
	_girl = _make_avatar("girl", "Girl")
	add_child(_girl)
	await _frames(SETTLE)
	_anim = _find_anim(_girl)
	if _anim == null:
		_fail("no AnimationPlayer")
		return
	var skirt: Node3D = _find_named(_girl, "Skirt") as Node3D
	if skirt == null:
		_fail("no production skirt")
		return
	_attachment = skirt.get_parent()

	await _capture_set("current", skirt)
	for proposal: Dictionary in _proposals():
		var variant: Node3D = await _install(proposal["design"])
		if variant == null:
			continue
		await _capture_set(String(proposal["label"]), variant)
		await _frames(2)


func _proposals() -> Array:
	return [
		{
			"label": "p1_even",
			"design": _design(AFTER_B, 0.5, 0.0, 0.0035),
		},
		{
			"label": "p2_soft",
			"design": _design(SOFT_RETURN, 0.5, 0.0, 0.0035),
		},
		{
			"label": "p3_smooth_profile",
			"design": _design(AFTER_B, 0.5, 0.0, 0.0035, _smooth_rings(0.5)),
		},
		{
			"label": "p4_smooth_soft",
			"design": _design(SOFT_RETURN, 0.5, 0.0, 0.0035, _smooth_rings(0.5)),
		},
	]


## `phase` is added to every ring's crease sway, in fractions of a pleat (0.5 puts the
## front centre in the middle of a flat panel instead of on a fold). `wave` is the
## per-pleat depth amplitude (0 = all ten pleats identical). `dip` is the hem drop.
func _design(columns: Array, phase: float, wave: float, dip: float, rings_override: Array = []) -> Dictionary:
	var rings: Array = []
	if not rings_override.is_empty():
		rings = rings_override
	else:
		for index: int in PEAKS.size():
			rings.append({
				"h": HEIGHTS[index],
				"peak": PEAKS[index],
				"depth": DEPTHS[index],
				"shift": SHIFTS[index] + phase,
			})
	var samples: Array = []
	for sample: Vector3 in columns:
		samples.append({"f": sample.x, "inset": sample.y, "dip": sample.z})
	return {
		"scale": BONE_SCALE,
		"pleats": 10,
		"columns": samples,
		"rings": rings,
		"dip_metres": dip,
		"depth_wave": {"amp": wave, "lobes": 3, "phase": 1.6},
		"hem": {
			"bulge_drop": 0.0024, "bulge_scale": 1.006,
			"tuck_drop": 0.0058, "tuck_scale": 0.994,
			"hide_drop": 0.0050, "hide_scale": 0.90,
		},
		"waist": {"height": 0.030, "top_depth_scale": 0.25, "inset": 0.80, "lift": 0.0015},
		"navy": Color(0.15, 0.21, 0.41),
		"tint_peak": Color(1.0, 1.0, 1.0),
		"tint_valley": Color(0.965, 0.97, 0.98),
		"tint_band": Color(1.0, 1.0, 1.0),
		"tint_roll": Color(0.985, 0.988, 0.992),
		"tint_cap": Color(0.98, 0.985, 0.99),
	}


## Replaces whatever Skirt node is currently on the Hips attachment (production on the
## first call, the previous proposal afterwards), so each subject is photographed alone.
## The six approved profile rings, resampled every 15 mm along a monotone cubic through
## the same six anchor points. The anchors keep their exact approved radius, height and
## pleat depth, so width and length are unchanged; only the rows BETWEEN them are filled
## in, which is what removes the hinge at the hip ring where the linear profile changes
## slope.
func _smooth_rings(phase: float) -> Array:
	var out: Array = []
	var top: float = float(HEIGHTS[0])
	var bottom: float = float(HEIGHTS[HEIGHTS.size() - 1])
	var heights: Array = [top]
	var cursor: float = top
	while cursor > bottom + 0.00001:
		cursor = maxf(bottom, cursor - 0.015)
		heights.append(cursor)
	for height: float in heights:
		out.append({
			"h": height,
			"peak": _monotone(PEAKS, height),
			"depth": _monotone(DEPTHS, height),
			"shift": _monotone(SHIFTS, height) + phase,
		})
	return out


## Shape-preserving cubic (Fritsch-Carlson tangents) through (HEIGHTS, values). Heights
## descend in the constant table, so the maths runs on reversed, ascending copies.
func _monotone(values: Array, height: float) -> float:
	var xs: Array = []
	var ys: Array = []
	for index: int in range(HEIGHTS.size() - 1, -1, -1):
		xs.append(float(HEIGHTS[index]))
		ys.append(float(values[index]))
	var count: int = xs.size()
	if height <= float(xs[0]):
		return float(ys[0])
	if height >= float(xs[count - 1]):
		return float(ys[count - 1])
	var segment: int = 0
	for index: int in count - 1:
		if height >= float(xs[index]) and height <= float(xs[index + 1]):
			segment = index
			break
	var h0: float = float(xs[segment])
	var h1: float = float(xs[segment + 1])
	var y0: float = float(ys[segment])
	var y1: float = float(ys[segment + 1])
	var slope: float = (y1 - y0) / (h1 - h0)
	var m0: float = _tangent(xs, ys, segment)
	var m1: float = _tangent(xs, ys, segment + 1)
	# Fritsch-Carlson: no tangent may exceed three times the segment slope, so the curve
	# can never overshoot the approved radii.
	m0 = clampf(m0, -3.0 * absf(slope), 3.0 * absf(slope))
	m1 = clampf(m1, -3.0 * absf(slope), 3.0 * absf(slope))
	var t: float = (height - h0) / (h1 - h0)
	var t2: float = t * t
	var t3: float = t2 * t
	return (2.0 * t3 - 3.0 * t2 + 1.0) * y0 \
		+ (t3 - 2.0 * t2 + t) * (h1 - h0) * m0 \
		+ (-2.0 * t3 + 3.0 * t2) * y1 \
		+ (t3 - t2) * (h1 - h0) * m1


func _tangent(xs: Array, ys: Array, index: int) -> float:
	var count: int = xs.size()
	if index == 0:
		return (float(ys[1]) - float(ys[0])) / (float(xs[1]) - float(xs[0]))
	if index == count - 1:
		return (float(ys[count - 1]) - float(ys[count - 2])) / (float(xs[count - 1]) - float(xs[count - 2]))
	var left: float = (float(ys[index]) - float(ys[index - 1])) / (float(xs[index]) - float(xs[index - 1]))
	var right: float = (float(ys[index + 1]) - float(ys[index])) / (float(xs[index + 1]) - float(xs[index]))
	if left * right <= 0.0:
		return 0.0
	return (left + right) * 0.5


func _install(design: Dictionary) -> Node3D:
	for child: Node in _attachment.get_children():
		if String(child.name).to_lower() == "skirt":
			_attachment.remove_child(child)
			child.free()
	var variant: Node3D = VARIANT_SCRIPT.new() as Node3D
	variant.name = "Skirt"
	variant.call("configure", design)
	_attachment.add_child(variant)
	await get_tree().process_frame
	return variant


# --- capture ---------------------------------------------------------------------------

func _capture_set(label: String, skirt: Node3D) -> void:
	_out_dir = "%s/%s" % [OUT_ROOT, label]
	DirAccess.make_dir_recursive_absolute(_out_dir)
	await _play_idle()
	await _shot("idle_front", 0.55, 1.8, "front")
	await _shot("idle_quarter", 0.55, 1.8, "quarter")
	await _shot("idle_side", 0.55, 1.8, "side")
	await _shot("idle_back", 0.55, 1.8, "back")
	await _shot("cu_front_center", 0.46, 0.75, "front", 26.0)
	await _shot("cu_front_left", 0.46, 0.75, "front_left", 26.0)
	await _shot("cu_front_right", 0.46, 0.75, "front_right", 26.0)
	await _shot("cu_hem", 0.42, 0.85, "front", 26.0)
	print("   info %s: %s" % [label, _mesh_stats(skirt)])


## Same numbers the production harness checks, so every mockup proves it kept the
## approved width and length: verts, max width, top, lowest fabric, knee gap.
func _mesh_stats(skirt: Node3D) -> String:
	if skirt.get_child_count() == 0 or not (skirt.get_child(0) is MeshInstance3D):
		return "no mesh"
	var instance: MeshInstance3D = skirt.get_child(0) as MeshInstance3D
	if instance.mesh == null or instance.mesh.get_surface_count() == 0:
		return "no mesh"
	var vertices: PackedVector3Array = instance.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var lowest: float = 1000.0
	var highest: float = -1000.0
	var widest: float = 0.0
	for vertex: Vector3 in vertices:
		var y: float = vertex.y * BONE_SCALE
		lowest = minf(lowest, y)
		highest = maxf(highest, y)
		widest = maxf(widest, sqrt(vertex.x * vertex.x + vertex.z * vertex.z) * BONE_SCALE)
	return "%d verts, width %.4f m, top %+.4f, bottom %+.4f, height %.4f" % [
		vertices.size(), widest * 2.0, highest, lowest, highest - lowest,
	]


func _shot(shot_name: String, focus_y: float, distance: float, view: String, fov: float = 34.0) -> void:
	_camera.fov = fov
	var centre: Vector3 = _girl.global_position + Vector3(0.0, focus_y, 0.0)
	var camera_pos: Vector3
	match view:
		"quarter":
			camera_pos = centre + Vector3(distance * 0.7, 0.05, distance * 0.7)
		"side":
			camera_pos = centre + Vector3(distance, 0.05, 0.0)
		"back":
			camera_pos = centre + Vector3(0.0, 0.05, -distance)
		"front_left":
			camera_pos = centre + Vector3(distance * 0.42, 0.05, distance * 0.9)
		"front_right":
			camera_pos = centre + Vector3(-distance * 0.42, 0.05, distance * 0.9)
		_:
			camera_pos = centre + Vector3(0.0, 0.05, distance)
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
	if _pixel_spread(image) < 8:
		_fail("'%s' looks blank" % shot_name)
	else:
		print("   ok   wrote %s/%s" % [_out_dir.get_file(), shot_name])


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


# --- studio / avatar -------------------------------------------------------------------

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


func _make_avatar(character_id: String, node_name: String) -> Player3D:
	var player: Player3D = Player3D.new()
	player.name = node_name
	player.control_enabled = false
	player.face_movement = false
	player.simulate_physics = false
	player.analyze_gait = false
	VillageWorld.configure_avatar(player, character_id)
	return player


func _add_camera() -> Camera3D:
	var camera: Camera3D = Camera3D.new()
	camera.fov = 34.0
	camera.near = 0.05
	camera.far = 60.0
	add_child(camera)
	return camera


# --- helpers ---------------------------------------------------------------------------

func _play_idle() -> void:
	for clip: String in ["Idle_A", "Idle", "Idle_B"]:
		if _anim.has_animation(clip):
			_anim.play(clip)
			_anim.seek(_anim.get_animation(clip).length * 0.4, true)
			break
	await _frames(4)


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
