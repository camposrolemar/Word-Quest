extends "res://scripts/preview/girl_skirt_refine/skirt_variant_v2.gd"
## READ-ONLY PREVIEW builder (v3) - never wired into production.
##
## Stage 1 of the approved Option 3: the SAME Design B / After B geometry as v2, plus a
## leg-following weight field on the BACK panel. The front and side panels stay rigidly
## attached to the Hips bone; only the rear of the skirt picks up a fraction of the
## UpLeg rotation, so the fabric is pushed back by the trailing leg instead of being
## pierced by it. Widening is a separate, purely numeric change (the `rings` design key),
## so skinning and Candidate B can be measured apart or together.
##
## Geometry is inherited unchanged from v2 (`super._build_mesh()`), so there is exactly
## one implementation of the pleats, sway, depth wave, hem drop and waist band. This file
## adds only:
##
##   1. a weight field `_weight_at()`, the single definition shared by the rendered mesh
##      and the coverage measurement,
##   2. a `Skin` whose binds are the inverse Hips / LeftUpLeg / RightUpLeg global rests,
##      with the mesh authored in skeleton space and parented to the Skeleton3D - the
##      standard Godot skinned-mesh setup, so deformation runs on the GPU for free,
##   3. `deformed_rows()`, the deformed vertex grid in Hips-local metres, so the harness
##      measures the fabric the player actually sees rather than a rest-pose formula.
##
## Weight field (all lengths in world metres, heights signed above the Hips bone):
##   `back`    smoothstep on u = -cos(angle): 0 at the sides, 1 across the back panel
##             only, so with `front_max` at 0 the front and side structure is untouched.
##   `front`   the mirror image on +cos(angle), OFF by default. The approved Stage 1
##             prototype only skins the back panel; this exists so the harness can measure
##             what front-panel following would add, without changing the approved design.
##   `down`    smoothstep on height: 0 at the waist band (the skirt stays locked under
##             the blouse), 1 from mid-thigh down.
##   `split`   smoothstep on |x|: left-side vertices follow LeftUpLeg, right-side
##             vertices follow RightUpLeg, and the centre back stays on the Hips. The
##             centre therefore has NO leg weight, so the two halves can never be pulled
##             apart and no seam or gap can open between them.
##   weights   hips = 1 - (left + right), so every vertex still sums to exactly 1 and the
##             mesh can never collapse, float or detach.
##
## Design keys added on top of v2:
##   skin   {"enabled", "mode" = "steps" | "swing", "back_max", "back_start",
##           "back_full", "front_max", "front_start", "front_full", "height_start",
##           "height_full", "side_ramp", "centre" = "hips" | "legs"}

var _skeleton: Skeleton3D = null
var _skin: Skin = null
var _mesh_instance: MeshInstance3D = null
var _hips_bone: int = -1
var _left_bone: int = -1
var _right_bone: int = -1
## Bind indices in `_skin` for the same three bones (what ARRAY_BONES stores).
var _hips_bind: int = 0
var _left_bind: int = 0
var _right_bind: int = 0
## Grid caches, all indexed [row][column]: bone-local units, Hips-local metres, and the
## (hips, left, right) weight triplet per vertex.
var _grid_units: Array = []
var _grid_metres: Array = []
var _weight_grid: Array = []
## Measured at build time so a half-built grid can never be mistaken for a real one.
var _grid_ready: bool = false


func configure(design: Dictionary) -> void:
	super.configure(design)
	_grid_units.clear()
	_grid_metres.clear()
	_weight_grid.clear()
	_grid_ready = false


func _build() -> void:
	if _built or _design.is_empty():
		return
	_built = true
	_skeleton = _find_skeleton()
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = _colour("navy", Color(0.15, 0.21, 0.41))
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.92
	material.metallic = 0.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = "SkirtMesh"
	instance.mesh = _build_mesh()
	instance.material_override = material
	if _skin != null and _skeleton != null:
		# A skinned mesh must live in skeleton space: parenting it under the Hips bone
		# attachment (as the static skirt does) would apply the Hips transform twice.
		instance.skin = _skin
		_skeleton.add_child(instance)
		instance.skeleton = instance.get_path_to(_skeleton)
	else:
		add_child(instance)
	_mesh_instance = instance


## The geometry is exactly v2's; this only authorises it for skinning by moving every
## vertex into skeleton space and attaching the weight triplet.
func _build_mesh() -> ArrayMesh:
	var rest: ArrayMesh = super._build_mesh()
	_capture_grid()
	if _skeleton == null:
		push_warning("skirt_variant_v3: no Skeleton3D above the skirt - staying rigid.")
		return rest
	_hips_bone = _skeleton.find_bone("Hips")
	_left_bone = _skeleton.find_bone("LeftUpLeg")
	_right_bone = _skeleton.find_bone("RightUpLeg")
	if _hips_bone < 0 or _left_bone < 0 or _right_bone < 0:
		push_warning("skirt_variant_v3: rig is missing Hips/LeftUpLeg/RightUpLeg - staying rigid.")
		return rest
	var scale: float = float(_design.get("scale", DEFAULT_SCALE))
	var hips_rest: Transform3D = _skeleton.get_bone_global_rest(_hips_bone)
	_skin = Skin.new()
	# Bind index 0/1/2 = Hips / LeftUpLeg / RightUpLeg, in the order they are added. The
	# bind pose is the inverse of the bone's global rest, so at rest the deformation is
	# exactly the identity and the skirt is byte-for-byte the approved shape.
	_skin.add_bind(_hips_bone, hips_rest.affine_inverse())
	_skin.add_bind(_left_bone, _skeleton.get_bone_global_rest(_left_bone).affine_inverse())
	_skin.add_bind(_right_bone, _skeleton.get_bone_global_rest(_right_bone).affine_inverse())
	_hips_bind = 0
	_left_bind = 1
	_right_bind = 2

	var arrays: Array = rest.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var posed: PackedVector3Array = PackedVector3Array()
	var bones: PackedInt32Array = PackedInt32Array()
	var weights: PackedFloat32Array = PackedFloat32Array()
	posed.resize(vertices.size())
	bones.resize(vertices.size() * 4)
	weights.resize(vertices.size() * 4)
	for index: int in vertices.size():
		var local: Vector3 = vertices[index]
		var triplet: Vector3 = _weight_at(local * scale)
		posed[index] = hips_rest * local
		bones[index * 4 + 0] = _hips_bind
		bones[index * 4 + 1] = _left_bind
		bones[index * 4 + 2] = _right_bind
		bones[index * 4 + 3] = _hips_bind
		weights[index * 4 + 0] = triplet.x
		weights[index * 4 + 1] = triplet.y
		weights[index * 4 + 2] = triplet.z
		weights[index * 4 + 3] = 0.0
	arrays[Mesh.ARRAY_VERTEX] = posed
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Rebuilds the same row/column grid the inherited builder renders, and caches its
## weights. Pure function of the design, so it stays in lockstep with the mesh.
func _capture_grid() -> void:
	_grid_units.clear()
	_grid_metres.clear()
	_weight_grid.clear()
	_grid_ready = false
	var rings: Array = _rings()
	var samples: Array = _design.get("columns", [])
	if rings.is_empty() or samples.is_empty():
		return
	var scale: float = float(_design.get("scale", DEFAULT_SCALE))
	var count: int = samples.size() * int(_design.get("pleats", 10))
	for ring: Dictionary in rings:
		var row_units: Array = []
		var row_metres: Array = []
		var row_weights: Array = []
		for column: int in count:
			var point: Vector3 = _point(ring, column, samples)
			var metres: Vector3 = point * scale
			row_units.append(point)
			row_metres.append(metres)
			row_weights.append(_weight_at(metres))
		_grid_units.append(row_units)
		_grid_metres.append(row_metres)
		_weight_grid.append(row_weights)
	_grid_ready = not _grid_units.is_empty()


## THE weight field. Returns (hips, left, right) summing to exactly 1 for any vertex.
## Two families live here, selected by `skin.mode`:
##   "steps"  (default) the Stage 1 back / front blend,
##   "swing"  the rigid swing front panel: FULL weight 1.0 in the panel core.
func _weight_at(metres: Vector3) -> Vector3:
	var hips_only: Vector3 = Vector3(1.0, 0.0, 0.0)
	var skin: Dictionary = _design.get("skin", {})
	if not bool(skin.get("enabled", false)):
		return hips_only
	if String(skin.get("mode", "steps")) == "swing":
		return _swing_weight(metres, skin)
	var down: float = _ramp(
		float(skin.get("height_start", 0.005)), float(skin.get("height_full", -0.075)), metres.y
	)
	if down <= 0.0:
		return hips_only
	var cosine: float = cos(atan2(metres.x, metres.z))
	var back: float = _ramp(
		float(skin.get("back_start", 0.10)), float(skin.get("back_full", 0.82)), -cosine
	)
	var front: float = _ramp(
		float(skin.get("front_start", 0.12)), float(skin.get("front_full", 0.80)), cosine
	)
	var share: float = maxf(
		back * float(skin.get("back_max", 0.55)), front * float(skin.get("front_max", 0.0))
	)
	if share <= 0.0:
		return hips_only
	var split: float = _ramp(
		0.0, maxf(float(skin.get("side_ramp", 0.10)), 0.001), absf(metres.x)
	)
	share *= down * split
	if share <= 0.0:
		return hips_only
	if metres.x >= 0.0:
		return Vector3(1.0 - share, share, 0.0)
	return Vector3(1.0 - share, 0.0, share)


## Rigid swing front panel (the experiment this stage asks for).
##
## The front sector carries the UpLeg at FULL weight, so in the panel core `share` is
## exactly 1.0 and the fabric there is rotated rigidly with the thigh: rigid rotation
## preserves every length, so the panel itself cannot stretch, squeeze or tear. The panel
## is attached on all four sides by narrow ramps, not hard cuts:
##
##   `down`    one ROW only, from the waist-band top row to the band's bottom row, so the
##             whole skirt body below the band swings and the seam hides under the blouse.
##             `down` may instead straddle the hip ring (`height_start` 0.020) to test how
##             far up the swing has to reach.
##   `front`   the sector edge, from `front_full` (full weight) out to `front_start` (0),
##             so the side and back panels stay rigidly on the Hips as approved.
##   `pin`     the centre line: `side_ramp` metres of |x| either side of x = 0, so the two
##             halves can never be pulled apart and no gap can open between them.
##             `centre` = "legs" divides that pinned strip 50/50 between both legs instead
##             of leaving it on the Hips, which is how a real skirt's centre drapes.
##
## weights still sum to exactly 1, so the mesh can never collapse, float or detach.
func _swing_weight(metres: Vector3, skin: Dictionary) -> Vector3:
	var hips_only: Vector3 = Vector3(1.0, 0.0, 0.0)
	var down: float = _ramp(
		float(skin.get("height_start", 0.110)), float(skin.get("height_full", 0.020)), metres.y
	)
	if down <= 0.0:
		return hips_only
	var cosine: float = maxf(cos(atan2(metres.x, metres.z)), 0.0)
	var front: float = _ramp(
		float(skin.get("front_start", 0.35)), float(skin.get("front_full", 0.72)), cosine
	)
	if front <= 0.0:
		return hips_only
	var share: float = front * down * float(skin.get("front_max", 1.0))
	if share <= 0.0:
		return hips_only
	var pin_width: float = maxf(float(skin.get("side_ramp", 0.045)), 0.0)
	var pin: float = _ramp(0.0, maxf(pin_width, 0.0001), absf(metres.x))
	if String(skin.get("centre", "hips")) == "legs" and pin < 1.0:
		# The centre strip shares the swing between both legs, so the two halves stay
		# joined while each still follows its own thigh further out.
		var to_hips: float = 1.0 - pin
		if metres.x >= 0.0:
			return Vector3(1.0 - share, share * (pin + 0.5 * to_hips), share * 0.5 * to_hips)
		return Vector3(1.0 - share, share * 0.5 * to_hips, share * (pin + 0.5 * to_hips))
	share *= pin
	if share <= 0.0:
		return hips_only
	if metres.x >= 0.0:
		return Vector3(1.0 - share, share, 0.0)
	return Vector3(1.0 - share, 0.0, share)


## smoothstep that accepts either argument order, so a descending height ramp reads the
## same way as an ascending one.
func _ramp(edge_a: float, edge_b: float, value: float) -> float:
	var span: float = edge_b - edge_a
	if absf(span) < 0.0000001:
		return 0.0
	var t: float = clampf((value - edge_a) / span, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## Rest grid in Hips-local metres, [row][column], rows top to bottom.
func rest_rows() -> Array:
	return _grid_metres


func weight_rows() -> Array:
	return _weight_grid


func grid_ready() -> bool:
	return _grid_ready


## The same grid deformed by the live skeleton pose, in Hips-local metres. This is the
## fabric the player sees: hips weight reproduces the rest point exactly, and each leg
## weight applies that UpLeg's own bone deformation around the hip joint. Mathematically
## identical to the GPU skinning the mesh instance uses, so the measurement and the
## picture cannot disagree.
func deformed_rows() -> Array:
	if not _grid_ready:
		return []
	if _skeleton == null or _hips_bone < 0:
		return _grid_metres.duplicate(true)
	var scale: float = float(_design.get("scale", DEFAULT_SCALE))
	var hips_now: Transform3D = _skeleton.get_bone_global_pose(_hips_bone)
	var hips_rest: Transform3D = _skeleton.get_bone_global_rest(_hips_bone)
	var to_hips: Transform3D = hips_now.affine_inverse()
	var left: Transform3D = to_hips \
		* _skeleton.get_bone_global_pose(_left_bone) \
		* _skeleton.get_bone_global_rest(_left_bone).affine_inverse() \
		* hips_rest
	var right: Transform3D = to_hips \
		* _skeleton.get_bone_global_pose(_right_bone) \
		* _skeleton.get_bone_global_rest(_right_bone).affine_inverse() \
		* hips_rest
	var out: Array = []
	for row_index: int in _grid_units.size():
		var row_units: Array = _grid_units[row_index]
		var row_weights: Array = _weight_grid[row_index]
		var row: Array = []
		for column: int in row_units.size():
			var local: Vector3 = row_units[column]
			var triplet: Vector3 = row_weights[column]
			var posed: Vector3 = triplet.x * local
			if triplet.y > 0.0:
				posed += triplet.y * (left * local)
			if triplet.z > 0.0:
				posed += triplet.z * (right * local)
			row.append(posed * scale)
		out.append(row)
	return out


func max_leg_weight() -> float:
	var best: float = 0.0
	for row: Array in _weight_grid:
		for triplet: Vector3 in row:
			best = maxf(best, triplet.y + triplet.z)
	return best


func skeleton() -> Skeleton3D:
	return _skeleton


func mesh_instance() -> MeshInstance3D:
	return _mesh_instance


func _find_skeleton() -> Skeleton3D:
	var node: Node = get_parent()
	while node != null:
		if node is Skeleton3D:
			return node as Skeleton3D
		node = node.get_parent()
	return null
