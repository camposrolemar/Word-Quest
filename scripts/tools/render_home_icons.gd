extends Node
## BUILD TOOL - renders the two Home activity icons from real 3D geometry.
##
## Each icon is modelled as actual meshes (leather boards, curved page slabs with thickness,
## spiral rings, a faceted pencil), lit with the same three-point rig and viewed from the same
## three-quarter camera, then read back from a transparent SubViewport and saved as a PNG.
## The PNG is what ships: Android never renders this scene, and there is no SubViewport in the
## game. Run windowed (a real renderer is required for the read-back):
##
##   Godot --path C:\Maglambing-Word-Quest scenes/tools/render_home_icons.tscn
##   (then `--headless --import` so Godot picks up the new PNGs)
##
## Output: assets/art/ui/home_icon_discussion.png and home_icon_activity.png

const OUT_DIR: String = "res://assets/art/ui"
const CANVAS: int = 512

var _viewport: SubViewport = null
var _stage: Node3D = null


func _ready() -> void:
	_build_viewport()
	await get_tree().process_frame
	await _render("home_icon_discussion", _build_book)
	await _render("home_icon_activity", _build_notebook)
	print("RENDER DONE")
	get_tree().quit(0)


# --- stage -------------------------------------------------------------------

func _build_viewport() -> void:
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(CANVAS, CANVAS)
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.own_world_3d = true
	var world: World3D = World3D.new()
	world.environment = _make_environment()
	_viewport.world_3d = world
	add_child(_viewport)

	_stage = Node3D.new()
	_viewport.add_child(_stage)

	var camera: Camera3D = Camera3D.new()
	camera.fov = 28.0
	camera.near = 0.1
	camera.far = 20.0
	_stage.add_child(camera)
	camera.look_at_from_position(Vector3(1.72, 1.24, 2.14), Vector3(0.0, -0.01, 0.0), Vector3.UP)
	camera.current = true

	var key: DirectionalLight3D = DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-52.0, -34.0, 0.0)
	key.light_color = Color(1.0, 0.96, 0.89)
	key.light_energy = 1.15
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 8.0
	key.shadow_bias = 0.015
	key.shadow_blur = 2.5
	_stage.add_child(key)

	var fill: DirectionalLight3D = DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-18.0, 62.0, 0.0)
	fill.light_color = Color(0.78, 0.87, 1.0)
	fill.light_energy = 0.20
	_stage.add_child(fill)

	var rim: DirectionalLight3D = DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-68.0, 158.0, 0.0)
	rim.light_color = Color(1.0, 0.93, 0.80)
	rim.light_energy = 0.30
	_stage.add_child(rim)


func _make_environment() -> Environment:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.background_color = Color(0.0, 0.0, 0.0, 0.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.95, 0.87)
	env.ambient_light_energy = 0.12
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.92
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.92
	return env


func _render(icon_name: String, builder: Callable) -> void:
	for child: Node in _stage.get_children():
		if child is Camera3D or child is DirectionalLight3D:
			continue
		child.queue_free()
	await get_tree().process_frame

	var model: Node3D = Node3D.new()
	_stage.add_child(model)
	builder.call(model)
	model.add_child(_shadow_blob())

	for _frame: int in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw

	var image: Image = _viewport.get_texture().get_image()
	if image == null:
		print("RENDER FAILED: no image for %s" % icon_name)
		return
	var used: Rect2i = _content_rect(image)
	if used.size.x <= 0 or used.size.y <= 0:
		print("RENDER FAILED: empty image for %s" % icon_name)
		return
	# Saved at the artwork's own aspect with a small margin, not padded to a square: the card
	# badge needs every pixel of a wide object, and a square canvas would shrink it.
	var crop: Image = image.get_region(used)
	var pad: int = int(round(float(maxi(crop.get_width(), crop.get_height())) * 0.04))
	var canvas: Image = Image.create(
		crop.get_width() + pad * 2, crop.get_height() + pad * 2, false, Image.FORMAT_RGBA8)
	canvas.fill(Color(0.0, 0.0, 0.0, 0.0))
	canvas.blit_rect(crop, Rect2i(Vector2i.ZERO, crop.get_size()), Vector2i(pad, pad))
	var path: String = "%s/%s.png" % [OUT_DIR, icon_name]
	var error: int = canvas.save_png(path)
	print("RENDER %s %s (%dx%d)" % [
		"OK  " if error == OK else "FAIL", path, canvas.get_width(), canvas.get_height(),
	])


## Bounding box of the visible object, so the faint outer edge of the shadow cannot decide the
## crop and shrink the artwork inside its frame.
func _content_rect(image: Image) -> Rect2i:
	var min_x: int = image.get_width()
	var min_y: int = image.get_height()
	var max_x: int = -1
	var max_y: int = -1
	for y: int in image.get_height():
		for x: int in image.get_width():
			if image.get_pixel(x, y).a > 0.12:
				min_x = mini(min_x, x)
				min_y = mini(min_y, y)
				max_x = maxi(max_x, x)
				max_y = maxi(max_y, y)
	if max_x < min_x:
		return Rect2i()
	return Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)


## Soft contact shadow on transparent paper. Unshaded, so it reads as a graphic drop shadow
## under both objects without needing a floor to catch light.
func _shadow_blob() -> MeshInstance3D:
	var image: Image = Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y: int in 128:
		for x: int in 128:
			var d: float = Vector2(float(x) - 63.5, float(y) - 63.5).length() / 63.5
			var a: float = pow(clampf(1.0 - d, 0.0, 1.0), 1.7) * 0.30
			image.set_pixel(x, y, Color(0.16, 0.10, 0.05, a))
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(1.02, 0.70)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = plane
	mi.position = Vector3(0.0, -0.058, 0.0)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = ImageTexture.create_from_image(image)
	mat.disable_receive_shadows = true
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


# --- helpers -----------------------------------------------------------------

func _material(colour: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.roughness = roughness
	mat.metallic = metallic
	return mat


## Two printed checks, anti-aliased by measuring each pixel's distance to the glyph strokes.
## Mapped onto a flat plane on the page, so the perspective and lighting of the icon apply.
func _check_texture() -> ImageTexture:
	var size: int = 256
	var image: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	image.fill(Color(1.0, 1.0, 1.0, 0.0))
	var strokes: Array[PackedVector2Array] = [
		PackedVector2Array([Vector2(38.0, 74.0), Vector2(102.0, 186.0), Vector2(224.0, 36.0)]),
	]
	var half: float = 17.0
	for y: int in size:
		for x: int in size:
			var p: Vector2 = Vector2(float(x) + 0.5, float(y) + 0.5)
			var nearest: float = 1.0e9
			for stroke: PackedVector2Array in strokes:
				for i: int in stroke.size() - 1:
					nearest = minf(nearest, _segment_distance(p, stroke[i], stroke[i + 1]))
			var alpha: float = clampf(half - nearest + 0.5, 0.0, 1.0)
			if alpha > 0.0:
				image.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	# PlaneMesh maps v upwards, so the drawn glyphs would land elbow-up; flip them to sit right
	image.flip_y()
	return ImageTexture.create_from_image(image)


func _segment_distance(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var length_sq: float = ab.length_squared()
	if length_sq <= 0.0001:
		return p.distance_to(a)
	var t: float = clampf((p - a).dot(ab) / length_sq, 0.0, 1.0)
	return p.distance_to(a + ab * t)


## Fine paper grain: a neutral detail map multiplied by the paper tint, so sheets stop reading
## as flat white plastic. Used only while rendering -- it is not a shipped texture.
func _paper_texture() -> ImageTexture:
	var size: int = 256
	var image: Image = Image.create(size, size, false, Image.FORMAT_RGB8)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4021
	for y: int in size:
		for x: int in size:
			var grain: float = rng.randf_range(-0.030, 0.026)
			var fibre: float = -0.012 if (x + y * 3) % 9 == 0 else 0.0
			var value: float = 0.96 + grain + fibre
			image.set_pixel(x, y, Color(value, value * 0.99, value * 0.965))
	return ImageTexture.create_from_image(image)


## Leather grain: blotchy greyscale detail under the warm cover tint.
func _leather_texture() -> ImageTexture:
	var size: int = 192
	var image: Image = Image.create(size, size, false, Image.FORMAT_RGB8)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 9137
	for y: int in size:
		for x: int in size:
			var blotch: float = sin(float(x) * 0.09) * sin(float(y) * 0.07) * 0.05
			var value: float = clampf(0.82 + rng.randf_range(-0.10, 0.10) + blotch, 0.6, 1.0)
			image.set_pixel(x, y, Color(value, value * 0.97, value * 0.93))
	return ImageTexture.create_from_image(image)


func _box(parent: Node3D, size: Vector3, pos: Vector3, rot: Vector3, mat: Material) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _cylinder(
		parent: Node3D, radius: float, height: float, pos: Vector3, rot: Vector3,
		mat: Material, segments: int = 24) -> MeshInstance3D:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = segments
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot
	mi.material_override = mat
	parent.add_child(mi)
	return mi


## A tapered cylinder: `top_radius` 0 makes a tip. Used for the pencil's wood and graphite.
func _cone(
		parent: Node3D, bottom_radius: float, top_radius: float, height: float,
		pos: Vector3, rot: Vector3, mat: Material, segments: int = 20) -> MeshInstance3D:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.bottom_radius = bottom_radius
	mesh.top_radius = top_radius
	mesh.height = height
	mesh.radial_segments = segments
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot
	mi.material_override = mat
	parent.add_child(mi)
	return mi


# --- the curved page slab ----------------------------------------------------

## Page depth at the gutter: y = -curve * (1 - smoothstep(0, 0.14, x)), so the sheet is flat
## across the printed area and dips into the binding, like a real open book.
const GUTTER: float = 0.20
func _page_y(x: float, curve: float) -> float:
	return -curve * (1.0 - smoothstep(0.0, GUTTER, x))


func _page_slope(x: float, curve: float) -> float:
	if x <= 0.0 or x >= GUTTER:
		return 0.0
	var t: float = x / GUTTER
	return curve * 6.0 * t * (1.0 - t) / GUTTER


func _slab_quad(
		st: SurfaceTool, a: Vector3, na: Vector3, b: Vector3, nb: Vector3,
		c: Vector3, nc: Vector3, d: Vector3, nd: Vector3, flip: bool) -> void:
	var verts: Array[Vector3] = [a, b, c, a, c, d]
	var norms: Array[Vector3] = [na, nb, nc, na, nc, nd]
	if flip:
		verts = [a, c, b, a, d, c]
		norms = [na, nc, nb, na, nd, nc]
	for i: int in 6:
		st.set_normal(norms[i])
		st.set_uv(Vector2(verts[i].x, verts[i].z))
		# Baked gutter occlusion: paper darkens as it disappears into the binding.
		var shade: float = lerpf(0.58, 1.0, smoothstep(0.0, 0.26, absf(verts[i].x)))
		st.set_color(Color(shade, shade, shade))
		st.add_vertex(verts[i])


func _curved_slab(width: float, depth: float, thickness: float, curve: float) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments: int = 20
	var half_depth: float = depth * 0.5
	var xs: Array[float] = []
	var ys: Array[float] = []
	var ns: Array[Vector3] = []
	for i: int in segments + 1:
		var x: float = float(i) / float(segments) * width
		xs.append(x)
		ys.append(_page_y(x, curve))
		ns.append(Vector3(-_page_slope(x, curve), 1.0, 0.0).normalized())

	for i: int in segments:
		var x0: float = xs[i]
		var x1: float = xs[i + 1]
		var y0: float = ys[i]
		var y1: float = ys[i + 1]
		var n0: Vector3 = ns[i]
		var n1: Vector3 = ns[i + 1]
		_slab_quad(st,
			Vector3(x0, y0, -half_depth), n0, Vector3(x1, y1, -half_depth), n1,
			Vector3(x1, y1, half_depth), n1, Vector3(x0, y0, half_depth), n0, false)
		_slab_quad(st,
			Vector3(x0, y0 - thickness, -half_depth), -n0, Vector3(x1, y1 - thickness, -half_depth), -n1,
			Vector3(x1, y1 - thickness, half_depth), -n1,
			Vector3(x0, y0 - thickness, half_depth), -n0, true)
		# the page edge at the fore-edge: this is what reads as paper thickness
		_slab_quad(st,
			Vector3(width, y0 * 0.0 + ys[i], -half_depth), Vector3(0.0, 0.0, 1.0),
			Vector3(width, ys[i], half_depth), Vector3(0.0, 0.0, 1.0),
			Vector3(width, ys[i] - thickness, half_depth), Vector3(0.0, 0.0, 1.0),
			Vector3(width, ys[i] - thickness, -half_depth), Vector3(0.0, 0.0, 1.0), false)

	_slab_quad(st,
		Vector3(width, ys[segments], -half_depth), Vector3(0.0, 0.0, 1.0),
		Vector3(width, ys[segments], half_depth), Vector3(0.0, 0.0, 1.0),
		Vector3(width, ys[segments] - thickness, half_depth), Vector3(0.0, 0.0, 1.0),
		Vector3(width, ys[segments] - thickness, -half_depth), Vector3(0.0, 0.0, 1.0), false)

	# end caps: the stacked page edges visible at the top and bottom of the book
	for end_index: int in 2:
		var z: float = -half_depth if end_index == 0 else half_depth
		var flip: bool = end_index == 0
		for i: int in segments:
			_slab_quad(st,
				Vector3(xs[i], ys[i], z), Vector3(0.0, 0.0, 1.0),
				Vector3(xs[i + 1], ys[i + 1], z), Vector3(0.0, 0.0, 1.0),
				Vector3(xs[i + 1], ys[i + 1] - thickness, z), Vector3(0.0, 0.0, 1.0),
				Vector3(xs[i], ys[i] - thickness, z), Vector3(0.0, 0.0, 1.0), flip)

	# gutter wall
	_slab_quad(st,
		Vector3(0.0, ys[0], -half_depth), Vector3(-1.0, 0.0, 0.0),
		Vector3(0.0, ys[0], half_depth), Vector3(-1.0, 0.0, 0.0),
		Vector3(0.0, ys[0] - thickness, half_depth), Vector3(-1.0, 0.0, 0.0),
		Vector3(0.0, ys[0] - thickness, -half_depth), Vector3(-1.0, 0.0, 0.0), false)
	return st.commit()


# --- icon 1: the open storybook ---------------------------------------------

func _build_book(parent: Node3D) -> void:
	# A few degrees of yaw keeps the silhouette from reading as a symmetrical diagram.
	var root: Node3D = Node3D.new()
	root.rotation_degrees = Vector3(0.0, 9.0, 0.0)
	parent.add_child(root)
	parent = root
	var paper_tex: ImageTexture = _paper_texture()
	var leather_tex: ImageTexture = _leather_texture()
	var leather: StandardMaterial3D = _material(Color(0.33, 0.18, 0.09), 0.62, 0.0)
	leather.albedo_texture = leather_tex
	leather.uv1_scale = Vector3(2.0, 2.0, 2.0)
	var leather_light: StandardMaterial3D = _material(Color(0.38, 0.22, 0.11), 0.62, 0.0)
	leather_light.albedo_texture = leather_tex
	leather_light.uv1_scale = Vector3(2.0, 2.0, 2.0)
	var paper: StandardMaterial3D = _material(Color(0.94, 0.90, 0.80), 0.88, 0.0)
	paper.albedo_texture = paper_tex
	paper.uv1_scale = Vector3(5.0, 5.0, 5.0)
	paper.vertex_color_use_as_albedo = true
	var paper_lower: StandardMaterial3D = _material(Color(0.90, 0.86, 0.75), 0.90, 0.0)
	paper_lower.albedo_texture = paper_tex
	paper_lower.uv1_scale = Vector3(5.0, 5.0, 5.0)
	paper_lower.vertex_color_use_as_albedo = true
	var paper_edge: StandardMaterial3D = _material(Color(0.86, 0.81, 0.70), 0.92, 0.0)
	var ink: StandardMaterial3D = _material(Color(0.23, 0.18, 0.13), 0.95, 0.0)

	# leather boards under the pages
	_box(parent, Vector3(0.572, 0.030, 0.752), Vector3(0.286, -0.062, 0.0), Vector3.ZERO, leather)
	_box(parent, Vector3(0.572, 0.030, 0.752), Vector3(-0.286, -0.062, 0.0), Vector3.ZERO, leather)
	# rounded spine, well below the page block so the gutter reads as paper, not leather
	_cylinder(parent, 0.026, 0.700, Vector3(0.0, -0.088, 0.0), Vector3(90.0, 0.0, 0.0), leather_light)

	# the page block: the mass of paper that makes the fore-edge read as a real stack. One
	# block across the whole spread, so the gutter cannot show a seam or the spine beneath it.
	_box(parent, Vector3(1.104, 0.048, 0.736), Vector3(0.0, -0.026, 0.0), Vector3.ZERO, paper_edge)

	# three layered sheets per side: real thickness, real gutter dip, layered edges
	for side: float in [1.0, -1.0]:
		for layer: int in 3:
			var curve: float = 0.055 + 0.006 * float(layer)
			# Each sheet is 4 mm narrower than the one below, so their cut edges are separate
			# strips instead of three coplanar faces fighting for the same pixels.
			var slab: ArrayMesh = _curved_slab(0.552 - 0.004 * float(layer),
				0.740 - 0.002 * float(layer), 0.010, curve)
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.mesh = slab
			mi.scale = Vector3(side, 1.0, 1.0)
			mi.position = Vector3(0.0, 0.002 + 0.010 * float(layer), 0.0)
			mi.material_override = paper if layer == 2 else paper_lower
			parent.add_child(mi)

	# printed lines, only across the flat part of the top sheet
	for side: float in [1.0, -1.0]:
		for row: int in 3:
			_box(parent, Vector3(0.25, 0.002, 0.007),
				Vector3(side * 0.325, 0.0225, -0.12 + 0.11 * float(row)),
				Vector3.ZERO, ink)



# --- icon 2: the activity notebook and pencil -------------------------------

func _build_notebook(parent: Node3D) -> void:
	var cover: StandardMaterial3D = _material(Color(0.46, 0.28, 0.10), 0.54, 0.0)
	var cover_edge: StandardMaterial3D = _material(Color(0.38, 0.23, 0.08), 0.60, 0.0)
	var paper_tex: ImageTexture = _paper_texture()
	var paper: StandardMaterial3D = _material(Color(0.95, 0.91, 0.82), 0.9, 0.0)
	paper.albedo_texture = paper_tex
	paper.uv1_scale = Vector3(4.0, 4.0, 4.0)
	var paper_edge: StandardMaterial3D = _material(Color(0.90, 0.86, 0.76), 0.92, 0.0)
	var metal: StandardMaterial3D = _material(Color(0.72, 0.73, 0.76), 0.28, 0.9)
	var ink: StandardMaterial3D = _material(Color(0.13, 0.35, 0.20), 0.95, 0.0)
	ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	var paint: StandardMaterial3D = _material(Color(0.86, 0.62, 0.12), 0.38, 0.0)
	var wood: StandardMaterial3D = _material(Color(0.80, 0.63, 0.41), 0.78, 0.0)
	var graphite: StandardMaterial3D = _material(Color(0.14, 0.14, 0.15), 0.42, 0.45)
	var rubber: StandardMaterial3D = _material(Color(0.78, 0.39, 0.37), 0.86, 0.0)

	# back cover, a little larger than the paper block
	_box(parent, Vector3(0.68, 0.018, 0.90), Vector3(0.0, -0.055, 0.0), Vector3.ZERO, cover)
	_box(parent, Vector3(0.66, 0.010, 0.88), Vector3(0.0, -0.041, 0.0), Vector3.ZERO, cover_edge)
	# paper block: four sheets so the fore-edge shows real thickness
	for sheet: int in 4:
		_box(parent, Vector3(0.62, 0.014, 0.84),
			Vector3(0.01, -0.028 + 0.015 * float(sheet), 0.0),
			Vector3.ZERO, paper if sheet == 3 else paper_edge)

	# spiral binding: loops around the bound edge, low enough that only the coil shows
	var ring: TorusMesh = TorusMesh.new()
	ring.inner_radius = 0.024
	ring.outer_radius = 0.042
	ring.rings = 28
	ring.ring_segments = 12
	for i: int in 6:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = ring
		mi.rotation_degrees = Vector3(90.0, 0.0, 6.0)
		mi.position = Vector3(-0.318, -0.004, -0.30 + 0.12 * float(i))
		mi.material_override = metal
		parent.add_child(mi)

	# two printed checks in the open page area the pencil does not cover
	# two printed checks on the open page, drawn as one anti-aliased ink texture so the
	# strokes foreshorten with the page instead of being modelled as boxes
	var checks: MeshInstance3D = MeshInstance3D.new()
	var check_plane: PlaneMesh = PlaneMesh.new()
	check_plane.size = Vector2(0.290, 0.300)
	checks.mesh = check_plane
	checks.position = Vector3(0.160, 0.0265, -0.150)
	checks.rotation_degrees = Vector3(0.0, -6.0, 0.0)
	var check_mat: StandardMaterial3D = _material(Color(0.22, 0.46, 0.28, 1.0), 0.95, 0.0)
	check_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	check_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	check_mat.albedo_texture = _check_texture()
	check_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	checks.material_override = check_mat
	checks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(checks)

	# the pencil, lying diagonally across the notebook
	var pencil: Node3D = Node3D.new()
	pencil.position = Vector3(0.06, 0.062, 0.06)
	pencil.rotation_degrees = Vector3(0.0, -24.0, 0.0)
	parent.add_child(pencil)
	var flat: Vector3 = Vector3(0.0, 0.0, 90.0)
	_cylinder(pencil, 0.030, 0.62, Vector3(-0.04, 0.0, 0.0), flat, paint, 6)
	_cylinder(pencil, 0.031, 0.060, Vector3(-0.395, 0.0, 0.0), flat, metal)
	_cylinder(pencil, 0.030, 0.048, Vector3(-0.452, 0.0, 0.0), flat, rubber)
	_cone(pencil, 0.030, 0.0, 0.145, Vector3(0.343, 0.0, 0.0), Vector3(0.0, 0.0, -90.0), wood)
	_cone(pencil, 0.0105, 0.0, 0.036, Vector3(0.424, 0.0, 0.0), Vector3(0.0, 0.0, -90.0), graphite)

	# a shallow groove of shadow under the pencil, so it sits on the paper
	var shade: PlaneMesh = PlaneMesh.new()
	shade.size = Vector2(0.76, 0.10)
	var shade_mi: MeshInstance3D = MeshInstance3D.new()
	shade_mi.mesh = shade
	shade_mi.position = Vector3(0.06, 0.0274, 0.062)
	shade_mi.rotation_degrees = Vector3(-90.0, -24.0, 0.0)
	var shade_mat: StandardMaterial3D = _material(Color(0.22, 0.16, 0.09, 0.16), 1.0, 0.0)
	shade_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shade_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shade_mi.material_override = shade_mat
	shade_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(shade_mi)
