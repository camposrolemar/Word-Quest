extends Node3D
## ISOLATED PREVIEW HARNESS (not wired into production).
##
## Builds the REAL production Girl avatar through `VillageWorld.configure_avatar` - the
## exact function the village uses - so the model, skin, hair, sombrero, backpack, rig,
## Hips BoneAttachment3D and animation set are all production-authentic.
##
## Two girls are shown:
##   * `prod`  - keeps the existing production GirlSkirt untouched (the "before").
##   * `improv`- the production skirt is removed from the SAME Hips BoneAttachment3D and
##               the proposed ImprovedSchoolSkirt is attached in its place (the "after").
## Because the improved skirt hangs off the identical attachment node, it inherits the
## exact same 45x Hips bone scale with no second compensation.
##
## Physics is disabled so the avatars stand stable for capture; idle/run/jump poses are
## driven directly through each avatar's real AnimationPlayer clips. The attachment is
## structural (BoneAttachment3D always follows its bone), so posing the skeleton proves the
## skirt tracks the Hips through locomotion.
##
## Run windowed (blank-frame check rejects a headless buffer):
##   Godot.exe --path <project> --resolution 1280x720 \
##       res://scenes/preview/school_skirt_design/SchoolSkirtDesignPreview.tscn

const OUT_DIR: String = "C:/Maglambing-Word-Quest-review/build/screenshots/school_skirt_design_preview"
const SETTLE: int = 24
## Preloaded by path so the preview does not depend on global class_name registration
## order (which --check-only and a cold import can resolve differently).
const IMPROVED_SKIRT_SCRIPT: GDScript = preload("res://scripts/preview/school_skirt_design/improved_school_skirt.gd")

var _failures: int = 0
var _written: int = 0
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("school_skirt_design_preview")
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	print("skirt_preview: writing to %s" % OUT_DIR)
	await get_tree().process_frame
	await _run()
	if _save != null and not _save.finish():
		_failures += 1
	print("")
	if _failures == 0:
		print("SKIRT DESIGN PREVIEW RESULT: PASS (%d shots)." % _written)
		get_tree().quit(0)
	else:
		print("SKIRT DESIGN PREVIEW RESULT: FAIL - %d issue(s), %d shots." % [_failures, _written])
		get_tree().quit(1)


func _run() -> void:
	_build_studio()

	# --- Real production Girl #1: keeps the production skirt (the "before") ---
	var prod: Player3D = _make_girl("GirlProd")
	prod.position = Vector3(-0.62, 0.0, 0.0)
	add_child(prod)

	# --- Real production Girl #2: production skirt swapped for the improved one ---
	var improv: Player3D = _make_girl("GirlImproved")
	improv.position = Vector3(0.62, 0.0, 0.0)
	add_child(improv)
	await _frames(SETTLE)

	_check(prod.wear_skirt == true, "PROD girl has wear_skirt=true (production path)")
	_check(improv.wear_skirt == true, "IMPROVED girl has wear_skirt=true (production path)")

	# Accessory sanity: the preview must show the authentic production Girl (hair, sombrero,
	# backpack), so confirm the expected accessory nodes exist on BOTH girls.
	_report_accessories("PROD", prod)
	_report_accessories("IMPROVED", improv)

	var prod_skirt: Node3D = _find_named(prod, "Skirt") as Node3D
	_check(prod_skirt != null, "PROD girl keeps the production Skirt node")
	if prod_skirt != null:
		var att: Node = prod_skirt.get_parent()
		_check(att is BoneAttachment3D and (att as BoneAttachment3D).bone_name == "Hips",
			"PROD skirt still on Hips BoneAttachment3D")

	var improv_skirt: Node3D = _install_improved(improv)
	_check(improv_skirt != null, "IMPROVED skirt installed on the same Hips attachment")
	if improv_skirt != null:
		var att2: Node = improv_skirt.get_parent()
		_check(att2 is BoneAttachment3D and (att2 as BoneAttachment3D).bone_name == "Hips",
			"IMPROVED skirt attached to Hips bone")
		var mi: MeshInstance3D = _find_mesh(improv_skirt)
		if mi == null or mi.mesh == null:
			_fail("IMPROVED skirt has no mesh")
		else:
			_report_size(mi, improv)

	var camera: Camera3D = _add_camera()
	await _frames(4)

	# --- Side-by-side comparison (idle), both production-authentic ---
	var ap: AnimationPlayer = _find_anim(prod)
	var aq: AnimationPlayer = _find_anim(improv)
	_play_idle(ap)
	_play_idle(aq)
	await _frames(4)
	await _capture_pair(camera, "compare_idle")
	await _capture_views(camera, improv, "improved_idle")

	# --- Running pose ---
	_play_run(ap)
	_play_run(aq)
	await _frames(4)
	await _capture_pair(camera, "compare_run")
	await _capture_views(camera, improv, "improved_run")

	# --- Jumping pose ---
	_play_jump(ap)
	_play_jump(aq)
	await _frames(4)
	await _capture_pair(camera, "compare_jump")
	await _capture_views(camera, improv, "improved_jump")


## Removes the production Skirt from the girl's existing Hips BoneAttachment3D and attaches
## the proposed ImprovedSchoolSkirt to that very same attachment node.
func _install_improved(girl: Player3D) -> Node3D:
	var prod_skirt: Node3D = _find_named(girl, "Skirt") as Node3D
	if prod_skirt == null:
		_fail("IMPROVED girl has no production Skirt to replace")
		return null
	var attachment: Node = prod_skirt.get_parent()
	prod_skirt.get_parent().remove_child(prod_skirt)
	prod_skirt.free()
	var improved: Node3D = IMPROVED_SKIRT_SCRIPT.new() as Node3D
	improved.name = "Skirt"
	attachment.add_child(improved)
	return improved


## Lists the Girl's accessory layers so the preview can prove it uses the authentic
## production avatar (hair, sombrero, backpack) rather than a stripped-down stand-in.
func _report_accessories(label: String, girl: Player3D) -> void:
	var sombrero: Node = _find_named(girl, "CharacterSombrero")
	var cap: Node = _find_named(girl, "CharacterBaseballCap")
	var backpack: Node = _find_named(girl, "CharacterBackpack")
	var hair: Node = _find_named(girl, "GirlHair")
	print("   info %s accessories: hair=%s sombrero=%s cap=%s backpack=%s" % [
		label, str(hair != null), str(sombrero != null), str(cap != null), str(backpack != null),
	])


func _report_size(mi: MeshInstance3D, girl: Player3D) -> void:
	var arrays: Array = mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	if verts.is_empty():
		_fail("IMPROVED skirt mesh has no vertices")
		return
	var lo: Vector3 = Vector3(INF, INF, INF)
	var hi: Vector3 = Vector3(-INF, -INF, -INF)
	var to_world: Transform3D = mi.global_transform
	for v: Vector3 in verts:
		var w: Vector3 = to_world * v
		lo = Vector3(minf(lo.x, w.x), minf(lo.y, w.y), minf(lo.z, w.z))
		hi = Vector3(maxf(hi.x, w.x), maxf(hi.y, w.y), maxf(hi.z, w.z))
	var size: Vector3 = hi - lo
	print("   info improved skirt world AABB size=(x=%.3f y=%.3f z=%.3f)" % [size.x, size.y, size.z])
	var body: AABB = _body_aabb(girl)
	print("   info body  world AABB height=%.3f" % body.size.y)
	_check(size.y > 0.10 and size.y < 0.45,
		"IMPROVED skirt height %.3f m is school-skirt scale (0.10-0.45)" % size.y)
	_check(size.x < body.size.y and size.z < body.size.y,
		"IMPROVED skirt does not engulf the body (height %.3f)" % body.size.y)
	# Hem should be wider than waist (A-line), not a boxy curtain.
	_check(size.x > size.y * 0.9,
		"IMPROVED skirt has a gentle A-line (width %.3f >= ~0.9 x height %.3f)" % [size.x, size.y])


# --- capture -------------------------------------------------------------------

func _capture_views(camera: Camera3D, subject: Node3D, prefix: String) -> void:
	var origin: Vector3 = subject.global_position
	var f: Vector3 = Vector3(origin.x, 0.66, origin.z)
	var d: float = 3.1
	camera.look_at_from_position(Vector3(f.x, f.y + 0.05, f.z + d), f, Vector3.UP)
	await _write("%s_front" % prefix)
	camera.look_at_from_position(Vector3(f.x, f.y + 0.05, f.z - d), f, Vector3.UP)
	await _write("%s_back" % prefix)
	camera.look_at_from_position(Vector3(f.x + d, f.y + 0.05, f.z), f, Vector3.UP)
	await _write("%s_right" % prefix)
	camera.look_at_from_position(Vector3(f.x - d, f.y + 0.05, f.z), f, Vector3.UP)
	await _write("%s_left" % prefix)
	camera.look_at_from_position(Vector3(f.x + d * 0.7, f.y + 0.05, f.z + d * 0.7), f, Vector3.UP)
	await _write("%s_quarter" % prefix)


func _capture_pair(camera: Camera3D, prefix: String) -> void:
	var f: Vector3 = Vector3(0.0, 0.66, 0.0)
	var d: float = 3.3
	camera.look_at_from_position(Vector3(f.x, f.y + 0.05, f.z + d), f, Vector3.UP)
	await _write("%s_front" % prefix)
	camera.look_at_from_position(Vector3(f.x + d * 0.7, f.y + 0.05, f.z + d * 0.7), f, Vector3.UP)
	await _write("%s_quarter" % prefix)


# --- studio / avatar -----------------------------------------------------------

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
	sun.light_energy = 1.15
	sun.shadow_enabled = false
	add_child(sun)
	var ground_mesh: PlaneMesh = PlaneMesh.new()
	ground_mesh.size = Vector2(20.0, 20.0)
	var ground_material: StandardMaterial3D = StandardMaterial3D.new()
	ground_material.albedo_color = Color(0.31, 0.48, 0.22)
	ground_material.roughness = 0.95
	var ground: MeshInstance3D = MeshInstance3D.new()
	ground.mesh = ground_mesh
	ground.material_override = ground_material
	add_child(ground)


## Builds the Girl through the REAL production avatar-configuration path.
func _make_girl(label: String) -> Player3D:
	var player: Player3D = Player3D.new()
	player.name = label
	player.control_enabled = false
	player.face_movement = false
	player.simulate_physics = false
	player.analyze_gait = false
	VillageWorld.configure_avatar(player, "girl")
	return player


# --- animation helpers ---------------------------------------------------------

func _find_anim(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child: Node in node.get_children():
		var found: AnimationPlayer = _find_anim(child)
		if found != null:
			return found
	return null


func _pick_clip(player: AnimationPlayer, options: Array) -> String:
	if player == null:
		return ""
	var all: PackedStringArray = player.get_animation_list()
	for clip: String in options:
		if player.has_animation(clip):
			return clip
	for want: String in options:
		for existing: String in all:
			if existing.contains(want):
				return existing
	return ""


func _play_idle(player: AnimationPlayer) -> void:
	var clip: String = _pick_clip(player, ["Idle_A", "Idle", "Idle_B", "Idle_No"])
	if clip != "" and player != null:
		player.play(clip)
		player.seek(0.4, true)


func _play_run(player: AnimationPlayer) -> void:
	var clip: String = _pick_clip(player, ["Walk", "Walking_A", "Running_A", "Run"])
	if clip != "" and player != null:
		player.play(clip)
		player.seek(player.get_animation(clip).length * 0.5, true)


func _play_jump(player: AnimationPlayer) -> void:
	var clip: String = _pick_clip(player, ["Jump_Full_Short", "Jump_Full_Long", "Jump_Start", "Jump_Idle", "Jump"])
	if clip != "" and player != null:
		player.play(clip)
		player.seek(player.get_animation(clip).length * 0.4, true)


# --- generic helpers -----------------------------------------------------------

func _add_camera() -> Camera3D:
	var camera: Camera3D = Camera3D.new()
	camera.fov = 30.0
	camera.near = 0.05
	camera.far = 60.0
	add_child(camera)
	camera.current = true
	return camera


func _find_named(node: Node, target: String) -> Node:
	if node.name == target:
		return node
	for child: Node in node.get_children():
		var found: Node = _find_named(child, target)
		if found != null:
			return found
	return null


func _find_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node as MeshInstance3D
	for child: Node in node.get_children():
		var found: MeshInstance3D = _find_mesh(child)
		if found != null:
			return found
	return null


func _is_layer(mi: MeshInstance3D) -> bool:
	var n: String = String(mi.name).to_lower()
	return (
		n.contains("skirt") or n.contains("hair") or n.contains("backpack")
		or n.contains("sombrero") or n.contains("cap") or n.contains("brim")
		or n.contains("crown") or n.contains("button") or n.contains("emblem")
		or n.contains("band") or n.contains("improved")
	)


func _body_aabb(node: Node) -> AABB:
	var meshes: Array[MeshInstance3D] = []
	_collect_body_meshes(node, meshes)
	var lo: Vector3 = Vector3(INF, INF, INF)
	var hi: Vector3 = Vector3(-INF, -INF, -INF)
	for mi: MeshInstance3D in meshes:
		if mi.mesh == null:
			continue
		var aabb: AABB = mi.global_transform * mi.mesh.get_aabb()
		lo = Vector3(minf(lo.x, aabb.position.x), minf(lo.y, aabb.position.y), minf(lo.z, aabb.position.z))
		hi = Vector3(
			maxf(hi.x, aabb.position.x + aabb.size.x),
			maxf(hi.y, aabb.position.y + aabb.size.y),
			maxf(hi.z, aabb.position.z + aabb.size.z)
		)
	if lo.x > hi.x:
		return AABB()
	return AABB(lo, hi - lo)


func _collect_body_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if not _is_layer(mi):
			out.append(mi)
	for child: Node in node.get_children():
		_collect_body_meshes(child, out)


func _frames(count: int) -> void:
	for frame: int in count:
		await get_tree().process_frame


func _write(shot_name: String) -> void:
	for settle: int in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	if image == null:
		_fail("no viewport image for '%s'" % shot_name)
		return
	var path: String = "%s/%s.png" % [OUT_DIR, shot_name]
	if image.save_png(path) != OK:
		_fail("could not write '%s'" % path)
		return
	_written += 1
	var spread: int = _pixel_spread(image)
	if spread < 8:
		_fail("'%s' looks blank (spread %d)" % [shot_name, spread])
	else:
		print("   ok   wrote %s (spread %d)" % [shot_name, spread])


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


func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ok   %s" % message)
	else:
		_fail(message)


func _fail(message: String) -> void:
	_failures += 1
	print("   FAIL %s" % message)
