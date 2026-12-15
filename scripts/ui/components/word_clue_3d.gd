class_name WordClue3D
extends Control
## One HOME LEARN word-card picture clue as a real low-poly 3D model.
##
## Each card owns one tiny 128x128 own-world SubViewport showing a single
## fitted learning object (open book / apple / arrow / star / cat) under one
## shadowless directional light. The viewport renders for two frames on entry
## and is then parked UPDATE_DISABLED, so steady-state cost is one static
## 128x128 texture blit per card (the project's vignette parking pattern);
## the 2D page rebuild on resize recreates the clues, each re-rendering once.
##
## Models: book and apple and cat are CC0 GLBs (see
## docs/HOME_LEARN_ASSET_MANIFEST.md); arrow and star are code-built extruded
## prisms (no download: the CC0 "arrow" candidates are projectile/signpost
## props, wrong for teaching "to"). Imported surface materials get metallic
## removed (Quaternius/Kenney GLBs ship metallic 0.4, which darkens badly
## under GL Compatibility; same fix as Libuacan Word Quest).
##
## Host contract: create, set name "Clue_<word>", call setup(word) BEFORE
## adding to the tree, then add. Meta "word" and "model_path" record the
## object-to-word mapping for tests. Mouse input stays on the parent card.

const VIEW_SIZE: int = 128
const TARGET_SIZE: float = 1.0

const BOOK_PATH: String = "res://assets/models/story_props/book2_open_quaternius.glb"
const APPLE_PATH: String = "res://assets/models/word_corner/apple_kenney.glb"
const CAT_PATH: String = "res://assets/models/word_corner/cat_quaternius.glb"
const TEDDY_PATH: String = "res://assets/models/word_corner/word_quest_teddy_bear.glb"
const BACKPACK_BLUE_PATH: String = "res://assets/models/word_corner/backpack_blue_final.glb"
const BACKPACK_RED_PATH: String = "res://assets/models/word_corner/backpack_red_final.glb"
const BAG_HERE_PATH: String = "res://assets/models/word_corner/backpack_here_final.glb"
const CHILD_ROOM_PATH: String = "res://assets/models/word_corner/child_room_final.glb"
const CHILD_DOOR_PATH: String = "res://assets/models/word_corner/child_door_final.glb"
const BOOK_HERE_PATH: String = "res://assets/models/word_corner/book_here_final.glb"

const MODEL_PATHS: Dictionary = {
	"the": BOOK_PATH,
	"a": APPLE_PATH,
	"to": "procedural:arrow",
	"is": "procedural:star",
	"it": CAT_PATH,
	"toy": TEDDY_PATH,
	"bag": BACKPACK_BLUE_PATH,
	"red_bag": BACKPACK_RED_PATH,
	"bag_here": BAG_HERE_PATH,
	"book": BOOK_PATH,
	"book_here": BOOK_HERE_PATH,
	"child_room": CHILD_ROOM_PATH,
	"child_door": CHILD_DOOR_PATH,
}

## Camera position per word (model is AABB-fitted to TARGET_SIZE at origin).
const CAMERA_POS: Dictionary = {
	"the": Vector3(0.85, 0.95, 1.55),
	"a": Vector3(0.55, 0.35, 1.85),
	"to": Vector3(0.35, 0.30, 1.95),
	"is": Vector3(0.45, 0.30, 1.80),
	"it": Vector3(0.35, 0.18, 2.35),
	"toy": Vector3(0.35, 0.35, 1.9),
	"bag": Vector3(0.30, 0.32, 1.62),
	"red_bag": Vector3(0.30, 0.32, 1.62),
	"bag_here": Vector3(0.22, 0.38, 1.42),
	"book": Vector3(0.64, 0.71, 1.16),
	"book_here": Vector3(0.27, 0.44, 1.48),
	"child_room": Vector3(0.28, 0.34, 1.02),
	"child_door": Vector3(0.05, 0.18, 0.85),
}

## Base model rotation per word (radians). The chibi cat blob faces the
## camera in its bind/Idle pose with only a slight turn for depth.
const MODEL_ROTATION: Dictionary = {
	"it": Vector3(0.0, 0.45, 0.0),
}

var word: String = ""
var model_path: String = ""
var clue_viewport: SubViewport = null
var clue_model: Node3D = null

var _fit_box: AABB = AABB()
var _fit_found: bool = false
var _view_size: int = VIEW_SIZE


## Builds the clue viewport and model for `p_word`. Call before tree entry.
## Optional overrides (camera position, look-at target, model yaw) let one host
## reframe a clue without touching the shared CAMERA_POS presets; defaults keep
## the established LEARN/SIMULATE framing bit-for-bit.
func setup(p_word: String, p_view_size: int = VIEW_SIZE,
		p_camera_pos: Vector3 = Vector3.INF, p_target: Vector3 = Vector3.ZERO,
		p_model_yaw: float = 0.0, p_hide_nodes: Array[String] = []) -> void:
	_view_size = p_view_size
	word = p_word
	model_path = str(MODEL_PATHS.get(word, ""))
	set_meta("word", word)
	set_meta("model_path", model_path)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	clue_viewport = SubViewport.new()
	clue_viewport.name = "ClueViewport"
	clue_viewport.own_world_3d = true
	clue_viewport.handle_input_locally = false
	clue_viewport.transparent_bg = true
	clue_viewport.size = Vector2i(p_view_size, p_view_size)
	clue_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(clue_viewport)
	# Display the parked render texture scaled to this control's rect, so the
	# host's slot size drives layout instead of the render-target size.
	var clue_texture: TextureRect = TextureRect.new()
	clue_texture.name = "ClueTexture"
	clue_texture.texture = clue_viewport.get_texture()
	clue_texture.stretch_mode = TextureRect.STRETCH_SCALE
	clue_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	clue_texture.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(clue_texture)

	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.97, 0.90)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.name = "ClueEnvironment"
	world_env.environment = env
	clue_viewport.add_child(world_env)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.name = "ClueSun"
	sun.rotation_degrees = Vector3(-42.0, -32.0, 0.0)
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 1.0
	sun.shadow_enabled = false
	clue_viewport.add_child(sun)

	var fill: DirectionalLight3D = DirectionalLight3D.new()
	fill.name = "ClueFill"
	fill.rotation_degrees = Vector3(-15.0, 140.0, 0.0)
	fill.light_color = Color(0.90, 0.94, 1.0)
	fill.light_energy = 0.35
	fill.shadow_enabled = false
	clue_viewport.add_child(fill)

	clue_model = _build_model(word, p_hide_nodes)
	if p_model_yaw != 0.0:
		clue_model.rotation.y += p_model_yaw
	clue_viewport.add_child(clue_model)

	var camera: Camera3D = Camera3D.new()
	camera.name = "ClueCamera"
	camera.fov = 40.0
	camera.near = 0.05
	camera.far = 20.0
	var cam_pos: Vector3 = p_camera_pos if p_camera_pos != Vector3.INF \
		else CAMERA_POS.get(word, Vector3(0.6, 0.4, 1.9)) as Vector3
	camera.look_at_from_position(cam_pos, p_target, Vector3.UP)
	camera.current = true
	clue_viewport.add_child(camera)


## Oversized SIMULATE viewports honour the host-declared slot (the display
## rect scales the render texture); the 128 LEARN default keeps the full
## render-target minimum, exactly as the old container behaved.
func _get_minimum_size() -> Vector2:
	if _view_size > VIEW_SIZE \
			and (custom_minimum_size.x > 0.0 or custom_minimum_size.y > 0.0):
		return custom_minimum_size
	return Vector2(_view_size, _view_size)


func _ready() -> void:
	# Let the tiny scene render (twice, covering first-frame skinning/pose
	# application), then park the viewport: the clue is a static picture.
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(clue_viewport):
		clue_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


## Builds the fitted model wrapper for one word (real GLB or prism fallback).
func _build_model(p_word: String, p_hide_nodes: Array[String] = []) -> Node3D:
	var wrapper: Node3D = Node3D.new()
	wrapper.name = "ClueModel"
	var root: Node3D = null
	match p_word:
		"to":
			root = _prism_node("Arrow", _arrow_points(), Color(0.92, 0.30, 0.22))
		"is":
			root = _prism_node("Star", _star_points(), Color(1.0, 0.78, 0.20))
		"the", "a", "it", "toy", "bag", "red_bag", "bag_here", "book", \
				"book_here", "child_room", "child_door":
			root = _glb_node(p_word, p_hide_nodes)
		_:
			push_warning("WordClue3D: unknown word '%s', showing star fallback" % p_word)
			root = _prism_node("Star", _star_points(), Color(1.0, 0.78, 0.20))
	if root == null:
		root = _prism_node("Star", _star_points(), Color(1.0, 0.78, 0.20))
	_fit_wrapper(wrapper, root)
	if MODEL_ROTATION.has(p_word):
		wrapper.rotation = MODEL_ROTATION[p_word] as Vector3
	return wrapper


## Loads and instances a CC0 GLB, flattens its materials for GL Compatibility,
## settles any skinned pose on a neutral frame, returns the model root.
func _glb_node(p_word: String, p_hide_nodes: Array[String] = []) -> Node3D:
	var path: String = str(MODEL_PATHS.get(p_word, ""))
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		push_warning("WordClue3D: model missing at %s, showing star fallback" % path)
		return _prism_node("Star", _star_points(), Color(1.0, 0.78, 0.20))
	var instance: Node3D = scene.instantiate() as Node3D
	if instance == null:
		push_warning("WordClue3D: could not instantiate %s" % path)
		return _prism_node("Star", _star_points(), Color(1.0, 0.78, 0.20))
	_flatten_materials(instance)
	_settle_pose(instance)
	# Host-specific exclusions (e.g. PLAY drops bag_here's marker pin): hidden
	# before fitting, and the AABB pass skips invisible subtrees, so the kept
	# model frames exactly as if the hidden part were not in the GLB.
	for hide_name: String in p_hide_nodes:
		var hidden: Node = instance.find_child(hide_name, true, false)
		if hidden != null:
			hidden.set("visible", false)
	return instance


## Freezes an imported animal rig on its Idle pose (first neutral frame) so
## the skinned mesh renders a standing cat without an AnimationPlayer running.
func _settle_pose(root: Node) -> void:
	for node: Node in root.find_children("*", "AnimationPlayer", true, false):
		var player: AnimationPlayer = node as AnimationPlayer
		var library: AnimationLibrary = player.get_animation_library("")
		if library == null:
			continue
		var clip: String = ""
		for clip_id: String in library.get_animation_list():
			if clip_id.ends_with("Idle"):
				clip = clip_id
				break
		if clip.is_empty():
			var clips: PackedStringArray = library.get_animation_list()
			if not clips.is_empty():
				clip = clips[0]
		if not clip.is_empty():
			player.play(clip)
			player.seek(0.0, true)
			player.stop(false)


## Clones surface materials with metallic removed (see class notes).
func _flatten_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			for s: int in mi.mesh.get_surface_count():
				var mat: Material = mi.mesh.surface_get_material(s)
				if mat is StandardMaterial3D:
					var dup: StandardMaterial3D = (
						(mat as StandardMaterial3D).duplicate() as StandardMaterial3D)
					dup.metallic = 0.0
					dup.roughness = 0.85
					mi.set_surface_override_material(s, dup)
	for child: Node in node.get_children():
		_flatten_materials(child)


## Scales the wrapper so the model fills TARGET_SIZE and centres it on the
## origin. AABB is accumulated through local transforms (works pre-tree).
func _fit_wrapper(wrapper: Node3D, root: Node3D) -> void:
	_fit_found = false
	_fit_box = AABB()
	_collect_aabb(root, Transform3D.IDENTITY)
	root.position = Vector3.ZERO
	if _fit_found:
		var max_dim: float = maxf(
			maxf(_fit_box.size.x, _fit_box.size.y), _fit_box.size.z)
		if max_dim > 0.001:
			wrapper.scale = Vector3.ONE * (TARGET_SIZE / max_dim)
		root.position = -_fit_box.get_center()
	wrapper.add_child(root)


func _collect_aabb(node: Node, parent_t: Transform3D) -> void:
	var t: Transform3D = parent_t
	if node is Node3D:
		if not (node as Node3D).visible:
			return
		t = parent_t * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			var box: AABB = t * mi.get_aabb()
			if _fit_found:
				_fit_box = _fit_box.merge(box)
			else:
				_fit_box = box
				_fit_found = true
	for child: Node in node.get_children():
		_collect_aabb(child, t)


# -----------------------------------------------------------------------------
# Procedural extruded prisms (arrow / star): real 3D solids, flat colours.
# -----------------------------------------------------------------------------

func _prism_node(node_name: String, points: PackedVector2Array, colour: Color) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = node_name
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name + "Mesh"
	mi.mesh = _prism_mesh(points, 0.20)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.roughness = 0.55
	mat.metallic = 0.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return root


## Extruded polygon solid centred on the origin (front +Z, depth along Z),
## explicit flat normals; material culling is disabled by the caller.
func _prism_mesh(points: PackedVector2Array, depth: float) -> ArrayMesh:
	var centre: Vector2 = Vector2.ZERO
	for p: Vector2 in points:
		centre += p
	centre /= float(maxi(points.size(), 1))
	var half: float = depth * 0.5
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count: int = points.size()
	for i: int in count:
		var a: Vector2 = points[i]
		var b: Vector2 = points[(i + 1) % count]
		# Front cap (+Z) and back cap (-Z), triangle fan from centroid.
		_tri(st, Vector3(centre.x, centre.y, half), Vector3(a.x, a.y, half), Vector3(b.x, b.y, half), Vector3(0, 0, 1))
		_tri(st, Vector3(centre.x, centre.y, -half), Vector3(b.x, b.y, -half), Vector3(a.x, a.y, -half), Vector3(0, 0, -1))
		# Side wall; outward normal for a CCW outline is (dy, -dx).
		var d: Vector2 = b - a
		var n: Vector3 = Vector3(d.y, -d.x, 0.0).normalized()
		var a_f: Vector3 = Vector3(a.x, a.y, half)
		var b_f: Vector3 = Vector3(b.x, b.y, half)
		var a_b: Vector3 = Vector3(a.x, a.y, -half)
		var b_b: Vector3 = Vector3(b.x, b.y, -half)
		_tri(st, a_f, b_f, b_b, n)
		_tri(st, a_f, b_b, a_b, n)
	return st.commit()


func _tri(st: SurfaceTool, v0: Vector3, v1: Vector3, v2: Vector3, normal: Vector3) -> void:
	st.set_normal(normal)
	st.add_vertex(v0)
	st.set_normal(normal)
	st.add_vertex(v1)
	st.set_normal(normal)
	st.add_vertex(v2)


func _star_points() -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for i: int in 10:
		var angle: float = -PI * 0.5 + float(i) * PI / 5.0
		var r: float = 0.5 if i % 2 == 0 else 0.235
		points.append(Vector2(cos(angle), sin(angle)) * r)
	return points


## Directional arrow pointing right (+X), CCW outline.
func _arrow_points() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(-0.50, -0.16), Vector2(-0.06, -0.16), Vector2(-0.06, -0.38),
		Vector2(0.48, 0.0), Vector2(-0.06, 0.38), Vector2(-0.06, 0.16),
		Vector2(-0.50, 0.16),
	])
