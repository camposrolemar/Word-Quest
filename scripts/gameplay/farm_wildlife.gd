class_name FarmWildlife
extends Node3D
## Ambient farm animals for the Philippine farm: butterflies over the vegetable
## beds, small birds on the fruit trees and shelter ridge (one circling the
## orchard), chickens pecking in the yard, and ducks on the gabi flood patch
## and the garden irrigation channel.
##
## Deliberately outside the static geometry: `VillageWorld` batches only its
## named roots, and this node is a sibling of `Farm`, so nothing here is merged
## or hidden by `StaticMeshBatcher` -- the critters keep moving. There is no
## collision anywhere in this subtree (a Grade 3 learner walks straight past a
## chicken), every critter is a handful of shared-mesh primitives, and the
## whole menagerie is animated from one `_process` over prebuilt records with
## a few dozen sin/cos calls per frame. Hub backdrop mode animates it too.

var _t: float = 0.0
var _critters: Array[Dictionary] = []

static var _box_mesh: BoxMesh = null
static var _sphere_mesh: SphereMesh = null
static var _cyl_mesh: CylinderMesh = null
static var _cone_mesh: CylinderMesh = null


func build(centre: Vector3) -> void:
	_ensure_meshes()
	var p: Dictionary = _palette()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20261025
	# Butterflies drift over the beds, the squash patch and the orchard edge.
	_butterfly(centre + Vector3(-16.0, 1.35, 11.0), p["wing_orange"], p, rng)
	_butterfly(centre + Vector3(-20.5, 1.55, 8.0), p["wing_yellow"], p, rng)
	_butterfly(centre + Vector3(-8.5, 1.45, -4.5), p["wing_white"], p, rng)
	_butterfly(centre + Vector3(-12.5, 1.25, 15.5), p["wing_orange"], p, rng)
	# Perched birds: papaya crown, mango branch, shelter ridge.
	_bird(centre + Vector3(6.3, 3.78, -3.7), -0.7, p["bird_brown"], p)
	_bird(centre + Vector3(5.6, 3.32, -9.6), 2.2, p["bird_bluegrey"], p)
	_bird(centre + Vector3(-10.9, 3.66, -9.8), 0.5, p["bird_brown"], p)
	# One bird circling the orchard.
	_flying_bird(centre + Vector3(2.0, 5.6, -7.0), p)
	# Chickens: by the shelter, at the garden gate, and in the barn yard.
	_chicken(centre + Vector3(-8.6, 0.0, -7.6), 0.8, p["feather_buff"], p, rng)
	_chicken(centre + Vector3(-7.4, 0.0, 7.6), -1.9, p["feather_white"], p, rng)
	_chicken(centre + Vector3(2.8, 0.0, 2.6), 2.6, p["feather_brown"], p, rng)
	# Ducks: gabi flood strip and the garden channel.
	_duck(centre + Vector3(-22.5, 0.06, -1.7), PI * 0.5, p["duck_mallard"], p)
	_duck(centre + Vector3(-14.0, 0.06, 17.9), 0.1, p["duck_brown"], p)


func _process(delta: float) -> void:
	if _critters.is_empty():
		return
	_t += delta
	for entry: Dictionary in _critters:
		var kind: String = str(entry["kind"])
		var phase: float = float(entry["phase"])
		var root: Node3D = entry["root"] as Node3D
		if root == null or not is_instance_valid(root):
			continue
		match kind:
			"butterfly":
				_update_butterfly(entry, root, phase)
			"bird":
				root.rotation.y = float(entry["yaw"]) + sin(_t * 0.40 + phase) * 0.55
				root.position.y = float(entry["anchor_y"]) \
					+ absf(sin(_t * 2.1 + phase)) * 0.012
				var head_b: Node3D = entry["head"] as Node3D
				head_b.rotation.y = sin(_t * 0.90 + phase * 2.0) * 0.45
			"flying_bird":
				_update_flying(entry, root, phase)
			"chicken":
				_update_chicken(entry, root, phase)
			"duck":
				var anchor: Vector3 = entry["anchor"] as Vector3
				root.position = anchor + Vector3(0.0, sin(_t * 2.0 + phase) * 0.012, 0.0)
				root.rotation.z = sin(_t * 1.7 + phase) * 0.06
				root.rotation.y = float(entry["yaw"]) + sin(_t * 0.21 + phase) * 0.35
				var head_d: Node3D = entry["head"] as Node3D
				head_d.rotation.y = sin(_t * 0.80 + phase) * 0.40


func _update_butterfly(entry: Dictionary, root: Node3D, phase: float) -> void:
	var anchor: Vector3 = entry["anchor"] as Vector3
	var dx: float = cos(_t * 0.37 + phase) * 0.63
	var dz: float = -sin(_t * 0.29 + phase) * 0.49
	root.position = anchor + Vector3(
		sin(_t * 0.37 + phase) * 1.7,
		sin(_t * 1.9 + phase * 2.0) * 0.22,
		cos(_t * 0.29 + phase) * 1.7)
	root.rotation.y = atan2(dx, dz)
	var flap: float = 0.12 + 0.88 * absf(sin(_t * 15.0 + phase))
	(entry["wing_l"] as Node3D).rotation.z = -flap
	(entry["wing_r"] as Node3D).rotation.z = flap


func _update_flying(entry: Dictionary, root: Node3D, phase: float) -> void:
	var centre_p: Vector3 = entry["anchor"] as Vector3
	var ang: float = _t * 0.14 + phase
	root.position = centre_p + Vector3(
		cos(ang) * 6.5, sin(_t * 0.7 + phase) * 0.35, sin(ang) * 6.5)
	root.rotation.y = atan2(-sin(ang), cos(ang))
	root.rotation.z = 0.22
	var flap: float = 0.10 + 0.65 * absf(sin(_t * 5.5 + phase))
	(entry["wing_l"] as Node3D).rotation.z = -flap
	(entry["wing_r"] as Node3D).rotation.z = flap


func _update_chicken(entry: Dictionary, root: Node3D, phase: float) -> void:
	var peck: float = pow(maxf(sin(_t * 1.35 + phase), 0.0), 3.0)
	(entry["head"] as Node3D).rotation.x = peck * 1.10
	(entry["body"] as Node3D).rotation.x = peck * 0.20
	root.rotation.y = float(entry["yaw"]) + sin(_t * 0.13 + phase) * 0.45


# --- builders --------------------------------------------------------------------

static func _ensure_meshes() -> void:
	if _box_mesh != null:
		return
	_box_mesh = BoxMesh.new()
	_box_mesh.size = Vector3.ONE
	_sphere_mesh = SphereMesh.new()
	_sphere_mesh.radius = 0.5
	_sphere_mesh.height = 1.0
	_sphere_mesh.radial_segments = 10
	_sphere_mesh.rings = 6
	_cyl_mesh = CylinderMesh.new()
	_cyl_mesh.top_radius = 0.5
	_cyl_mesh.bottom_radius = 0.5
	_cyl_mesh.height = 1.0
	_cyl_mesh.radial_segments = 8
	_cyl_mesh.rings = 1
	_cone_mesh = CylinderMesh.new()
	_cone_mesh.top_radius = 0.02
	_cone_mesh.bottom_radius = 0.5
	_cone_mesh.height = 1.0
	_cone_mesh.radial_segments = 8
	_cone_mesh.rings = 1


static func _mat(colour: Color, roughness: float = 0.85) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = roughness
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return material


static func _palette() -> Dictionary:
	return {
		"wing_orange": _mat(Color(0.950, 0.550, 0.150), 0.6),
		"wing_yellow": _mat(Color(0.950, 0.800, 0.250), 0.6),
		"wing_white": _mat(Color(0.950, 0.940, 0.880), 0.6),
		"dark": _mat(Color(0.160, 0.130, 0.110), 0.8),
		"beak": _mat(Color(0.910, 0.570, 0.180), 0.6),
		"comb": _mat(Color(0.830, 0.200, 0.150), 0.6),
		"feather_white": _mat(Color(0.940, 0.920, 0.860), 0.9),
		"feather_buff": _mat(Color(0.770, 0.570, 0.360), 0.9),
		"feather_brown": _mat(Color(0.480, 0.320, 0.190), 0.9),
		"bird_brown": _mat(Color(0.520, 0.380, 0.240), 0.85),
		"bird_bluegrey": _mat(Color(0.360, 0.440, 0.550), 0.85),
		"bird_belly": _mat(Color(0.880, 0.840, 0.740), 0.85),
		"duck_mallard": _mat(Color(0.520, 0.520, 0.500), 0.85),
		"duck_brown": _mat(Color(0.520, 0.360, 0.210), 0.85),
		"mallard_head": _mat(Color(0.120, 0.350, 0.220), 0.6),
		"bill": _mat(Color(0.930, 0.680, 0.200), 0.55),
	}


static func _mi(
	parent: Node3D, mesh: Mesh, mat: BaseMaterial3D, pos: Vector3,
	scl: Vector3, rot: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = mat
	instance.position = pos
	instance.rotation = rot
	instance.scale = scl
	parent.add_child(instance)
	return instance


static func _ball(parent: Node3D, pos: Vector3, dia: Vector3, mat: BaseMaterial3D) -> MeshInstance3D:
	return _mi(parent, _sphere_mesh, mat, pos, dia)


func _node(at: Vector3, yaw: float = 0.0) -> Node3D:
	var node: Node3D = Node3D.new()
	node.position = at
	node.rotation.y = yaw
	add_child(node)
	return node


func _wing_pivot(parent: Node3D, side: float, wing_mat: BaseMaterial3D, span: float) -> Node3D:
	var pivot: Node3D = Node3D.new()
	pivot.position = Vector3(side * 0.02, 0.03, 0.0)
	parent.add_child(pivot)
	_mi(pivot, _box_mesh, wing_mat, Vector3(side * span * 0.52, 0.0, -0.01),
		Vector3(span, 0.008, span * 0.78))
	return pivot


func _butterfly(anchor: Vector3, wing_mat: BaseMaterial3D, p: Dictionary, rng: RandomNumberGenerator) -> void:
	var root: Node3D = _node(anchor)
	_mi(root, _cyl_mesh, p["dark"], Vector3.ZERO, Vector3(0.035, 0.17, 0.035),
		Vector3(PI * 0.5, 0.0, 0.0))
	_ball(root, Vector3(0.0, 0.01, 0.10), Vector3(0.05, 0.05, 0.05), p["dark"])
	var wing_l: Node3D = _wing_pivot(root, -1.0, wing_mat, 0.14)
	var wing_r: Node3D = _wing_pivot(root, 1.0, wing_mat, 0.14)
	_critters.append({
		"kind": "butterfly", "root": root, "anchor": anchor,
		"phase": rng.randf_range(0.0, TAU), "wing_l": wing_l, "wing_r": wing_r,
	})


func _bird_body(parent: Node3D, body_mat: BaseMaterial3D, p: Dictionary, scale_v: float) -> Node3D:
	_ball(parent, Vector3.ZERO, Vector3(0.15, 0.14, 0.22) * scale_v, body_mat)
	_ball(parent, Vector3(0.0, -0.03, 0.03) * scale_v,
		Vector3(0.12, 0.10, 0.17) * scale_v, p["bird_belly"])
	var head: Node3D = Node3D.new()
	head.position = Vector3(0.0, 0.09, 0.09) * scale_v
	parent.add_child(head)
	_ball(head, Vector3.ZERO, Vector3(0.095, 0.095, 0.095) * scale_v, body_mat)
	_mi(head, _cone_mesh, p["beak"], Vector3(0.0, -0.005, 0.075) * scale_v,
		Vector3(0.045, 0.09, 0.045) * scale_v, Vector3(PI * 0.5, 0.0, 0.0))
	_mi(parent, _box_mesh, body_mat, Vector3(0.0, 0.035, -0.16) * scale_v,
		Vector3(0.09, 0.015, 0.17) * scale_v, Vector3(-0.45, 0.0, 0.0))
	return head


func _bird(anchor: Vector3, yaw: float, body_mat: BaseMaterial3D, p: Dictionary) -> void:
	var root: Node3D = _node(anchor, yaw)
	var head: Node3D = _bird_body(root, body_mat, p, 1.0)
	_critters.append({
		"kind": "bird", "root": root, "anchor": anchor, "yaw": yaw,
		"anchor_y": anchor.y, "phase": randf_range(0.0, TAU), "head": head,
	})


func _flying_bird(anchor: Vector3, p: Dictionary) -> void:
	var root: Node3D = _node(anchor)
	var head: Node3D = _bird_body(root, p["bird_bluegrey"], p, 1.35)
	var wing_l: Node3D = _wing_pivot(root, -1.0, p["bird_bluegrey"], 0.42)
	var wing_r: Node3D = _wing_pivot(root, 1.0, p["bird_bluegrey"], 0.42)
	_critters.append({
		"kind": "flying_bird", "root": root, "anchor": anchor,
		"phase": randf_range(0.0, TAU), "head": head,
		"wing_l": wing_l, "wing_r": wing_r,
	})


func _chicken(anchor: Vector3, yaw: float, feather_mat: BaseMaterial3D, p: Dictionary, rng: RandomNumberGenerator) -> void:
	var root: Node3D = _node(anchor, yaw)
	for sx: float in [-0.05, 0.05]:
		_mi(root, _cyl_mesh, p["beak"], Vector3(sx, 0.08, 0.02), Vector3(0.030, 0.16, 0.030))
	var body_group: Node3D = Node3D.new()
	body_group.position = Vector3(0.0, 0.16, 0.0)
	root.add_child(body_group)
	_ball(body_group, Vector3(0.0, 0.14, 0.0), Vector3(0.26, 0.25, 0.33), feather_mat)
	for i: int in 3:
		var tx: float = -0.06 + float(i) * 0.06
		_mi(body_group, _box_mesh, feather_mat, Vector3(tx, 0.30, -0.17),
			Vector3(0.055, 0.20, 0.03), Vector3(-0.65, 0.0, tx * 2.2))
	var head: Node3D = Node3D.new()
	head.position = Vector3(0.0, 0.26, 0.13)
	body_group.add_child(head)
	_ball(head, Vector3(0.0, 0.05, 0.02), Vector3(0.115, 0.115, 0.115), feather_mat)
	_mi(head, _cone_mesh, p["beak"], Vector3(0.0, 0.04, 0.10),
		Vector3(0.05, 0.10, 0.05), Vector3(PI * 0.5, 0.0, 0.0))
	_mi(head, _box_mesh, p["comb"], Vector3(0.0, 0.13, 0.02), Vector3(0.03, 0.07, 0.09))
	_ball(head, Vector3(0.0, -0.03, 0.07), Vector3(0.05, 0.07, 0.05), p["comb"])
	_critters.append({
		"kind": "chicken", "root": root, "anchor": anchor, "yaw": yaw,
		"phase": rng.randf_range(0.0, TAU), "head": head, "body": body_group,
	})


func _duck(anchor: Vector3, yaw: float, kind_mat: BaseMaterial3D, p: Dictionary) -> void:
	var root: Node3D = _node(anchor, yaw)
	_ball(root, Vector3(0.0, 0.08, 0.0), Vector3(0.24, 0.17, 0.31), kind_mat)
	_mi(root, _box_mesh, kind_mat, Vector3(0.0, 0.13, -0.17),
		Vector3(0.12, 0.02, 0.12), Vector3(-0.5, 0.0, 0.0))
	var head_mat: BaseMaterial3D = p["mallard_head"] \
		if (kind_mat as StandardMaterial3D).albedo_color == p["duck_mallard"].albedo_color \
		else kind_mat
	var head: Node3D = Node3D.new()
	head.position = Vector3(0.0, 0.18, 0.10)
	root.add_child(head)
	_ball(head, Vector3(0.0, 0.04, 0.0), Vector3(0.115, 0.115, 0.115), head_mat)
	_ball(head, Vector3(0.0, 0.02, 0.10), Vector3(0.11, 0.04, 0.12), p["bill"])
	_critters.append({
		"kind": "duck", "root": root, "anchor": anchor, "yaw": yaw,
		"phase": randf_range(0.0, TAU), "head": head,
	})
