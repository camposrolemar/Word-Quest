class_name SkirtFitMeasure
extends RefCounted
## READ-ONLY fit measurement for the isolated school-skirt final preview.
##
## Everything here derives the skirt's dimensions from the real production Girl avatar
## instead of hard-coded guesses:
##   * the live Hips BoneAttachment3D global scale (Hips-local units per metre),
##   * world-space heights above the Hips bone (natural waist, pelvis, mid-thigh, knee),
##   * body cross-section radii in measurement windows (torso / hips / thighs).
##
## The radii are the UNION of every non-accessory skinned sub-mesh of the character, so
## a model split into several surfaces still yields the true body silhouette.
##
## IMPORTANT - bone-index translation: a mesh's ARRAY_BONES values index the
## MeshInstance3D's Skin binds, NOT the Skeleton3D's bone list. On this imported FBX the
## two orders differ (leg vertices appeared to be owned by arm bones until the bind names
## were consulted), so every index is translated through `mesh_bone_map()` before it is
## compared with a skeleton bone. Arm vertices are then excluded by bone weights so the
## arms hanging beside the hips cannot inflate the measured waist. Geometry is sampled in
## the model's bind pose and bone positions come from the bone REST chain, so the numbers
## are stable whether or not an animation happens to be playing. No production file is
## modified by this script.

## Half-height of the cross-section measurement window, in metres.
const WINDOW: float = 0.012
## Bone-name fragments that mark arm / hand / shoulder vertices (excluded from the radii).
const ARM_MARKERS: Array[String] = ["Arm", "Hand", "Shoulder"]


## Measures one configured avatar. Returns {} when a prerequisite is missing so the caller
## can fail loudly instead of receiving plausible-looking numbers that were never measured.
static func measure(girl: Node3D) -> Dictionary:
	var attachment: BoneAttachment3D = find_hips_attachment(girl)
	var skeleton: Skeleton3D = find_skeleton(girl)
	if attachment == null or skeleton == null:
		push_warning("SkirtFitMeasure: no Hips attachment or Skeleton3D on the avatar.")
		return {}
	var hips_idx: int = skeleton.find_bone("Hips")
	var upleg_idx: int = skeleton.find_bone("LeftUpLeg")
	var knee_idx: int = skeleton.find_bone("LeftLeg")
	if hips_idx < 0 or upleg_idx < 0 or knee_idx < 0:
		push_warning("SkirtFitMeasure: rig is missing Hips / LeftUpLeg / LeftLeg bones.")
		return {}

	var scale_vec: Vector3 = attachment.global_transform.basis.get_scale()
	var bone_scale: float = (absf(scale_vec.x) + absf(scale_vec.y) + absf(scale_vec.z)) / 3.0
	if bone_scale <= 0.001:
		push_warning("SkirtFitMeasure: degenerate attachment scale %s" % str(scale_vec))
		return {}
	# Local-up vs world-up. The skirt is built along the attachment's local Y, so the fit
	# only maps correctly when local up is (nearly) world up, as the production skirt
	# already assumes. Measured rather than trusted.
	var up_dot: float = (attachment.global_transform.basis.orthonormalized() * Vector3.UP).dot(Vector3.UP)

	var hips: Transform3D = bone_rest_world(skeleton, hips_idx)
	var hip_joint: Transform3D = bone_rest_world(skeleton, upleg_idx)
	var knee: Transform3D = bone_rest_world(skeleton, knee_idx)

	var meshes: Array[MeshInstance3D] = collect_skinned_meshes(girl)
	if meshes.is_empty():
		push_warning("SkirtFitMeasure: no skinned body MeshInstance3D found.")
		return {}
	var arm_bones: Dictionary = _arm_bone_set(skeleton)
	var buckets: Dictionary = {}
	var names: PackedStringArray = PackedStringArray()
	var array_notes: PackedStringArray = PackedStringArray()
	for mi: MeshInstance3D in meshes:
		names.append(String(mi.name))
		_collect_radii(mi, skeleton, arm_bones, hips.origin, buckets, array_notes)
	if buckets.is_empty():
		push_warning("SkirtFitMeasure: body produced no measurable cross-sections.")
		return {}

	var hips_y: float = hips.origin.y
	# Natural waist: the narrowest windowed cross-section above the pelvis band.
	var waist_y: float = hips_y + 0.078
	var waist_r: float = INF
	var probe: float = hips_y + 0.03
	while probe <= hips_y + 0.15:
		var radius: float = window_radius(buckets, probe, WINDOW)
		if radius > 0.005 and radius < waist_r:
			waist_r = radius
			waist_y = probe
		probe += 0.005
	if waist_r == INF:
		push_warning("SkirtFitMeasure: no waist cross-section found above the pelvis.")
		return {}

	# Pelvis: the widest cross-section below the waist band. A BAND search rather than a
	# single window: this low-poly mesh stores the pelvis box's vertices only at its
	# corners (Hips-owned verts span y0.52..0.73), so one +-12 mm window at exactly the
	# Hips-bone height can land in a genuine gap even though the body fills that area.
	# The band stops just below the waist so the ring ordering waist > hip is guaranteed.
	var hip_y: float = hips_y
	var hip_r: float = 0.0
	var probe_hi: float = minf(hips_y + 0.01, waist_y - 0.015)
	var probe2: float = hips_y - 0.05
	while probe2 <= probe_hi:
		var radius2: float = window_radius(buckets, probe2, WINDOW)
		if radius2 > hip_r:
			hip_r = radius2
			hip_y = probe2
		probe2 += 0.004

	# Signed heights above the Hips bone (the skirt attachment's origin).
	var waist_h: float = waist_y - hips_y
	var hip_h: float = hip_y - hips_y
	var hem_y: float = (hip_joint.origin.y + knee.origin.y) * 0.5  # mid-thigh
	var hem_h: float = hem_y - hips_y
	var mid_y: float = (hip_y + hem_y) * 0.5                        # between pelvis and hem
	var mid_h: float = mid_y - hips_y

	var mid_r: float = band_radius(buckets, mid_y, 0.020)
	var hem_r: float = band_radius(buckets, hem_y, 0.020)
	var y_lo: float = INF
	var y_hi: float = -INF
	for key: int in buckets:
		y_lo = minf(y_lo, float(key) / 1000.0)
		y_hi = maxf(y_hi, float(key) / 1000.0)
	var diag: String = "meshes=[%s] %s buckets=%d y_range=%+.3f..%+.3f (Hips y=%+.3f) rings: waist=%.3f@%+.3f hip=%.3f@%+.3f mid=%.3f@%+.3f hem=%.3f@%+.3f knees_y=%+.3f upleg_y=%+.3f" % [
		" ".join(names), " ".join(array_notes), buckets.size(), y_lo, y_hi, hips_y,
		window_radius(buckets, waist_y, WINDOW), waist_h,
		hip_r, hip_h, mid_r, mid_h, hem_r, hem_h,
		knee.origin.y, hip_joint.origin.y,
	]
	if hip_r <= 0.005 or mid_r <= 0.005 or hem_r <= 0.005:
		push_warning(
			"SkirtFitMeasure: a required cross-section band is empty. " + diag
			+ "\n" + failure_dump(girl, skeleton, arm_bones, hips_y)
		)
		return {}

	return {
		"diagnostic": diag,
		"bone_scale": bone_scale,
		"scale_vec": scale_vec,
		"up_dot": up_dot,
		"waist_h": waist_h,
		"waist_r": waist_r,
		"hip_h": hip_h,
		"hip_r": hip_r,
		"mid_h": mid_h,
		"mid_r": mid_r,
		"hem_h": hem_h,
		"hem_r": hem_r,
		"knee_h": knee.origin.y - hips_y,
		"hip_joint_h": hip_joint.origin.y - hips_y,
		"meshes": " ".join(names),
		"array_note": " ".join(array_notes),
		"profile": _profile_string(buckets, hips_y),
	}


## The skeleton's Skeleton3D under an avatar, or null.
static func find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child: Node in node.get_children():
		var found: Skeleton3D = find_skeleton(child)
		if found != null:
			return found
	return null


## The BoneAttachment3D the production Player3D hangs the skirt from, or null.
static func find_hips_attachment(node: Node) -> BoneAttachment3D:
	if node is BoneAttachment3D and (node as BoneAttachment3D).bone_name == "Hips":
		return node as BoneAttachment3D
	for child: Node in node.get_children():
		var found: BoneAttachment3D = find_hips_attachment(child)
		if found != null:
			return found
	return null


## Every non-accessory MeshInstance3D whose mesh actually carries bone weights: the
## skinned body parts. Accessories (hair, hat, backpack, skirt) are excluded by an
## attachment ancestor and static props by the absence of skinning.
static func collect_skinned_meshes(node: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	_collect_skinned_recursive(node, out)
	return out


static func _collect_skinned_recursive(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if not _is_accessory_layer(mi) and mi.mesh != null and _skinned_vertex_count(mi) > 0:
			out.append(mi)
	for child: Node in node.get_children():
		_collect_skinned_recursive(child, out)


## True for the added costume layers that must never be measured as body. The production
## Player3D hangs EVERY costume layer (hair, skirt, backpack, sombrero, cap) off a
## BoneAttachment3D, so an attachment ancestor is the precise test - a name substring
## would wrongly swallow body meshes like a "Capsule_Legs" part. The skirt name is kept
## as a belt-and-braces fallback.
static func _is_accessory_layer(mi: MeshInstance3D) -> bool:
	var node: Node = mi.get_parent()
	while node != null:
		if node is BoneAttachment3D:
			return true
		node = node.get_parent()
	return String(mi.name).to_lower().contains("skirt")


## Maps ARRAY_BONES indices (indices into the MeshInstance3D's Skin binds) to Skeleton3D
## bone indices. Bind names are used first; a nameless bind is matched by its bind pose
## (the inverse of the bone's rest transform in skeleton space). A mesh with no Skin is
## assumed to index the skeleton directly. Unresolvable indices map to -1.
static func mesh_bone_map(body: MeshInstance3D, skeleton: Skeleton3D) -> Dictionary:
	var map: Dictionary = {}
	var skin: Skin = body.get_skin()
	if skin == null or skin.get_bind_count() == 0:
		for idx: int in skeleton.get_bone_count():
			map[idx] = idx
		return map
	for bind: int in skin.get_bind_count():
		var bone_name: String = String(skin.get_bind_name(bind))
		var skel_idx: int = -1
		if bone_name != "":
			skel_idx = skeleton.find_bone(bone_name)
		if skel_idx < 0:
			skel_idx = _match_bone_by_bind_pose(skeleton, skin.get_bind_pose(bind))
		map[bind] = skel_idx
	return map


## Fallback for a nameless Skin bind: the bone whose REST chain (in skeleton space)
## coincides with the bind pose inverted. Returns -1 when nothing is close enough.
static func _match_bone_by_bind_pose(skeleton: Skeleton3D, bind_pose: Transform3D) -> int:
	var want: Transform3D = bind_pose.affine_inverse()
	var best: int = -1
	var best_err: float = 0.01
	for idx: int in skeleton.get_bone_count():
		var rest: Transform3D = bone_rest_local(skeleton, idx)
		var angle: float = rest.basis.get_rotation_quaternion().angle_to(
			want.basis.get_rotation_quaternion()
		)
		var err: float = (rest.origin - want.origin).length() + angle * 0.05
		if err < best_err:
			best_err = err
			best = idx
	return best


## Diagnostics for a failed measurement: every MeshInstance3D under the avatar (name,
## skinned vertices, world Y span), the Skin bind details, the skeleton's bone names, and
## a per-bone histogram of who owns the low vertices - so an empty window can be traced
## to its real cause instead of guessed.
static func failure_dump(
	girl: Node3D, skeleton: Skeleton3D, arm_bones: Dictionary, hips_y: float
) -> String:
	var parts: PackedStringArray = PackedStringArray()
	var all: Array[MeshInstance3D] = []
	_collect_all_meshes(girl, all)
	var kept_below: int = 0
	var excluded_below: int = 0
	var excluded_bones: Dictionary = {}
	var per_bone: Dictionary = {}
	var skin_notes: PackedStringArray = PackedStringArray()
	for mi: MeshInstance3D in all:
		var skinned: int = 0
		var lo: float = INF
		var hi: float = -INF
		var accessory: bool = _is_accessory_layer(mi)
		var bone_map: Dictionary = {}
		if not accessory:
			bone_map = mesh_bone_map(mi, skeleton)
			if skin_notes.is_empty():
				var skin: Skin = mi.get_skin()
				var bind_names: PackedStringArray = PackedStringArray()
				if skin != null:
					for bind: int in mini(skin.get_bind_count(), 6):
						bind_names.append("%d=%s" % [bind, String(skin.get_bind_name(bind))])
				skin_notes.append(
					"skin=%s binds=%d first_binds=[%s]" % [
						("null" if skin == null else "present"),
						(skin.get_bind_count() if skin != null else 0),
						" ".join(bind_names),
					]
				)
		for surface: int in mi.mesh.get_surface_count():
			var arrays: Array = mi.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
			var bones: PackedFloat32Array = bone_indices(arrays)
			var weights: PackedFloat32Array = bone_weights(arrays)
			skinned += bones.size() / 4
			for vi: int in vertices.size():
				var world: Vector3 = mi.global_transform * vertices[vi]
				lo = minf(lo, world.y)
				hi = maxf(hi, world.y)
				if accessory or bones.size() < (vi + 1) * 4:
					continue
				var best_slot: int = -1
				var best_weight: float = 0.05
				for slot: int in 4:
					if weights.size() >= (vi + 1) * 4 and weights[vi * 4 + slot] > best_weight:
						best_weight = weights[vi * 4 + slot]
						best_slot = slot
				var owner: String = "?"
				var skel_idx: int = -1
				if best_slot >= 0:
					skel_idx = int(bone_map.get(int(bones[vi * 4 + best_slot]), -1))
					if skel_idx >= 0 and skel_idx < skeleton.get_bone_count():
						owner = skeleton.get_bone_name(skel_idx)
				var is_arm: bool = false
				for slot2: int in 4:
					if weights.size() >= (vi + 1) * 4 and weights[vi * 4 + slot2] > 0.05:
						var mapped: int = int(bone_map.get(int(bones[vi * 4 + slot2]), -1))
						if mapped >= 0 and arm_bones.has(mapped):
							is_arm = true
							excluded_bones[owner] = int(excluded_bones.get(owner, 0)) + 1
							break
				var stats: Array = per_bone.get(owner, [0, INF, -INF])
				stats[0] = int(stats[0]) + 1
				stats[1] = minf(float(stats[1]), world.y)
				stats[2] = maxf(float(stats[2]), world.y)
				per_bone[owner] = stats
				if world.y < hips_y + 0.05:
					if is_arm:
						excluded_below += 1
					else:
						kept_below += 1
		parts.append("%s[skin=%d y=%.3f..%.3f]" % [mi.name, skinned, lo, hi])
	var bone_names: PackedStringArray = PackedStringArray()
	for idx: int in skeleton.get_bone_count():
		bone_names.append("%d:%s" % [idx, skeleton.get_bone_name(idx)])
	var hist: PackedStringArray = PackedStringArray()
	var owners: Array = per_bone.keys()
	owners.sort()
	for owner: Variant in owners:
		var stats2: Array = per_bone[owner]
		hist.append("%s:%d[y%.2f-%.2f]" % [str(owner), int(stats2[0]), float(stats2[1]), float(stats2[2])])
	return "all_meshes=%s | %s | kept_below_waist=%d excluded_as_arm=%d excluded_bones=%s | per_bone=%s | bones=%s" % [
		" ".join(parts), " ".join(skin_notes), kept_below, excluded_below,
		str(excluded_bones), " ".join(hist), " ".join(bone_names),
	]


static func _collect_all_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for child: Node in node.get_children():
		_collect_all_meshes(child, out)


## Bone indices normalised to floats, whatever container the importer stored them in.
static func bone_indices(arrays: Array) -> PackedFloat32Array:
	var raw: Variant = arrays[Mesh.ARRAY_BONES]
	if raw is PackedFloat32Array:
		return raw as PackedFloat32Array
	var out: PackedFloat32Array = PackedFloat32Array()
	if raw is PackedInt32Array:
		var ints: PackedInt32Array = raw as PackedInt32Array
		out.resize(ints.size())
		for i: int in ints.size():
			out[i] = float(ints[i])
	elif raw is PackedByteArray:
		var bytes: PackedByteArray = raw as PackedByteArray
		out.resize(bytes.size())
		for i: int in bytes.size():
			out[i] = float(bytes[i])
	elif raw is Array:
		for value: Variant in raw as Array:
			out.append(float(value))
	return out


## Weights normalised to floats, same tolerance for container differences.
static func bone_weights(arrays: Array) -> PackedFloat32Array:
	var raw: Variant = arrays[Mesh.ARRAY_WEIGHTS]
	if raw is PackedFloat32Array:
		return raw as PackedFloat32Array
	var out: PackedFloat32Array = PackedFloat32Array()
	if raw is PackedInt32Array:
		var ints: PackedInt32Array = raw as PackedInt32Array
		out.resize(ints.size())
		for i: int in ints.size():
			out[i] = float(ints[i])
	elif raw is Array:
		for value: Variant in raw as Array:
			out.append(float(value))
	return out


## Vertices that actually carry bone weights (the skinned body, not a static prop).
static func _skinned_vertex_count(mi: MeshInstance3D) -> int:
	var vertices: int = 0
	for surface: int in mi.mesh.get_surface_count():
		var arrays: Array = mi.mesh.surface_get_arrays(surface)
		if bone_indices(arrays).size() > 0:
			vertices += bone_indices(arrays).size() / 4
	return vertices


## Bone transform in skeleton-local space (the REST chain, bind pose).
static func bone_rest_local(skeleton: Skeleton3D, idx: int) -> Transform3D:
	var transform: Transform3D = skeleton.get_bone_rest(idx)
	var parent: int = skeleton.get_bone_parent(idx)
	while parent >= 0:
		transform = skeleton.get_bone_rest(parent) * transform
		parent = skeleton.get_bone_parent(parent)
	return transform


## World transform of a bone's REST chain (bind pose), independent of any live animation.
static func bone_rest_world(skeleton: Skeleton3D, idx: int) -> Transform3D:
	return skeleton.global_transform * bone_rest_local(skeleton, idx)


## Bone indices whose vertices are arm / hand / shoulder (excluded from radii).
static func _arm_bone_set(skeleton: Skeleton3D) -> Dictionary:
	var set: Dictionary = {}
	for idx: int in skeleton.get_bone_count():
		var name: String = skeleton.get_bone_name(idx)
		for marker: String in ARM_MARKERS:
			if name.contains(marker):
				set[idx] = true
				break
	return set


## Buckets each bind-pose body vertex by rounded world Y (mm) into its radial distance
## from the Hips axis. Arm-weighted vertices are skipped (after translating the mesh's
## Skin-bind indices to skeleton indices). `array_notes` records the container types and
## Skin facts actually seen (reported once, for honest diagnostics).
static func _collect_radii(
	body: MeshInstance3D,
	skeleton: Skeleton3D,
	arm_bones: Dictionary,
	hips_origin: Vector3,
	buckets: Dictionary,
	array_notes: PackedStringArray
) -> void:
	var bone_map: Dictionary = mesh_bone_map(body, skeleton)
	for surface: int in body.mesh.get_surface_count():
		var arrays: Array = body.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
		if vertices.is_empty():
			continue
		var bones: PackedFloat32Array = bone_indices(arrays)
		var weights: PackedFloat32Array = bone_weights(arrays)
		if bones.is_empty():
			continue  # unskinned surface: not part of the measured body silhouette
		if array_notes.is_empty():
			var skin: Skin = body.get_skin()
			array_notes.append(
				"(bones=%s weights=%s skin=%s binds=%d)" % [
					type_string(typeof(arrays[Mesh.ARRAY_BONES])),
					type_string(typeof(arrays[Mesh.ARRAY_WEIGHTS])),
					("null" if skin == null else "present"),
					(skin.get_bind_count() if skin != null else 0),
				]
			)
		for vi: int in vertices.size():
			if bones.size() >= (vi + 1) * 4:
				var is_arm: bool = false
				for slot: int in 4:
					var weight: float = weights[vi * 4 + slot] if weights.size() >= (vi + 1) * 4 else 0.0
					if weight > 0.05:
						var skel_idx: int = int(bone_map.get(int(bones[vi * 4 + slot]), -1))
						if skel_idx >= 0 and arm_bones.has(skel_idx):
							is_arm = true
							break
				if is_arm:
					continue
			var world: Vector3 = body.global_transform * vertices[vi]
			var radius: float = Vector2(
				world.x - hips_origin.x, world.z - hips_origin.z
			).length()
			var key: int = int(round(world.y * 1000.0))
			buckets[key] = maxf(float(buckets.get(key, 0.0)), radius)


## Largest body radius inside a +-half window around y0 (metres), 0.0 when empty.
static func window_radius(buckets: Dictionary, y0: float, half: float) -> float:
	var lo: int = int(floor((y0 - half) * 1000.0))
	var hi: int = int(ceil((y0 + half) * 1000.0))
	var best: float = 0.0
	for key: int in buckets:
		if key >= lo and key <= hi:
			best = maxf(best, float(buckets[key]))
	return best


## Widest radius over a band of probe windows around y0. Robust to this low-poly mesh
## storing a box's vertices only at its corners (a single window can be empty even when
## the body fills the area), and the correct semantics for clearance: the fabric must
## clear the WIDEST body radius in the zone, never the narrowest.
static func band_radius(buckets: Dictionary, y0: float, band: float) -> float:
	var best: float = 0.0
	var probe: float = y0 - band
	while probe <= y0 + band:
		best = maxf(best, window_radius(buckets, probe, WINDOW))
		probe += 0.004
	return best


## Sampled radius profile around the pelvis, for the report (honest, printed numbers).
static func _profile_string(buckets: Dictionary, hips_y: float) -> String:
	var parts: PackedStringArray = PackedStringArray()
	var offset: float = -0.06
	while offset <= 0.16:
		var radius: float = window_radius(buckets, hips_y + offset, WINDOW)
		parts.append("%+.2fm:%.3f" % [offset, radius])
		offset += 0.02
	return " ".join(parts)
