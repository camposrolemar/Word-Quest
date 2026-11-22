class_name StaticMeshBatcher
extends RefCounted
## Merges the opaque, static visuals of a finished scene into one mesh per authored root,
## with one surface per equivalent material, leaving every original node in place but hidden.
##
## The village is assembled from hundreds of small kit pieces: a wall, a roof tile, a
## window sill and a fence rail are each their own MeshInstance3D, and the imported kit
## ships a separate material resource per piece even when two pieces sample the same
## texture set. That is cheap to author and expensive to draw on a phone: the village was
## measured at 1078 mesh instances and 1817 surfaces for a spawn view of about 1297 draw
## calls. Merging is the part of the fix that does not change what the learner sees.
##
## Why the originals stay: tests and the layout verification tools navigate the authored
## node tree by name and measure the authored meshes. Deleting those nodes would turn a
## rendering optimisation into a behaviour change. Hiding them takes them out of the
## render list while leaving the tree, the colliders and every measurement intact. The
## merged copies live under a sibling `StaticBatches` node, so tools that walk a location
## root still see exactly the children they saw before.
##
## Only opaque `MeshInstance3D` surfaces are merged. Skinned meshes, ShaderMaterials,
## blended materials, billboards, visibility-range nodes and MultiMeshInstance3D are left
## alone: they either need per-instance sorting/facing or are already instanced.

## Materials whose transparency mode is not DISABLED are skipped. Alpha-scissor foliage
## could be merged safely, but leaving it out keeps the first optimisation conservative.
const BATCH_ROOT_NAME: String = "StaticBatches"
## Wall-clock cost of the most recent batch, in milliseconds. A read-only diagnostic for
## the performance probe and tests; the batch itself never depends on it.
static var last_batch_ms: float = 0.0


## Merges `scene`'s eligible visuals. Returns counters for the profiler; gameplay does not
## depend on them.
static func batch(scene: Node3D, root_names: Array[String] = []) -> Dictionary:
	var stats: Dictionary = {
		"batched_meshes": 0,
		"batched_surfaces": 0,
		"batched_triangles": 0,
		"groups": 0,
		"skipped_meshes": 0,
		"skip_reasons": {},
	}
	if scene == null:
		return stats

	var batch_start: int = Time.get_ticks_usec()
	var groups: Dictionary = {}
	var originals: Array[MeshInstance3D] = []
	var material_keys: Dictionary = {}
	var to_batch: Transform3D = scene.global_transform.affine_inverse()
	if root_names.is_empty():
		_gather(scene, "World", to_batch, groups, originals, material_keys, stats)
	else:
		for root_name: String in root_names:
			var root: Node3D = scene.get_node_or_null(root_name) as Node3D
			if root != null:
				_gather(root, root_name, to_batch, groups, originals, material_keys, stats)

	if groups.is_empty():
		last_batch_ms = float(Time.get_ticks_usec() - batch_start) / 1000.0
		return stats

	var batch_root: Node3D = Node3D.new()
	batch_root.name = BATCH_ROOT_NAME
	# One mesh per authored root, not one per material group. Each root's materials become
	# surfaces of a single ArrayMesh, so the renderer receives six mesh resources instead of
	# sixty-nine while draw calls and per-root culling stay the same. Keeping the roots
	# separate also means looking away from the School still culls its geometry.
	var root_meshes: Dictionary = {}
	var failed: bool = false
	for key: String in groups:
		var group: Dictionary = groups[key]
		var entries: Array = group.get("entries", [])
		if entries.is_empty():
			continue
		var root_label: String = str(group.get("root", "World"))
		var merged: ArrayMesh = root_meshes.get(root_label, null) as ArrayMesh
		if merged == null:
			merged = ArrayMesh.new()
			root_meshes[root_label] = merged
		var before: int = merged.get_surface_count()
		var surface_tool: SurfaceTool = SurfaceTool.new()
		surface_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for entry: Dictionary in entries:
			surface_tool.append_from(
				entry["mesh"] as Mesh,
				int(entry["surface"]),
				entry["transform"] as Transform3D
			)
		var material: Material = group.get("material") as Material
		if material != null:
			surface_tool.set_material(material)
		surface_tool.commit(merged)
		if merged.get_surface_count() != before + 1:
			failed = true
			break
		stats["groups"] = int(stats["groups"]) + 1
		stats["batched_surfaces"] = int(stats["batched_surfaces"]) + entries.size()

	if failed:
		# Never hide an original unless every replacement was built. A partial batch would
		# show duplicated geometry for some pieces and missing geometry for others.
		last_batch_ms = float(Time.get_ticks_usec() - batch_start) / 1000.0
		return stats

	var made: Array[MeshInstance3D] = []
	for root_label: String in root_meshes:
		var instance: MeshInstance3D = MeshInstance3D.new()
		instance.name = "Batch_%s" % root_label
		instance.mesh = root_meshes[root_label] as ArrayMesh
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		made.append(instance)

	scene.add_child(batch_root)
	for instance: MeshInstance3D in made:
		batch_root.add_child(instance)
	for original: MeshInstance3D in originals:
		original.visible = false
		stats["batched_meshes"] = int(stats["batched_meshes"]) + 1
	last_batch_ms = float(Time.get_ticks_usec() - batch_start) / 1000.0
	return stats


## Frame-sliced variant of `batch()` for windowed play.
##
## The merge is identical, but it runs after the destination has painted its first frame and
## spreads the expensive `SurfaceTool.append_from()` work across frames. Originals stay
## visible until every replacement exists, so the learner sees exactly the same village;
## only the draw-call count is higher for the ~0.4 s the slicing lasts. A headless run has
## nothing to render, so callers keep using `batch()` there and tests still observe the
## finished batches on the first check.
##
## The scene may be freed mid-slice (the learner navigated away). Every await re-checks the
## instance before touching it.
static func batch_incremental(
	scene: Node3D,
	root_names: Array[String] = [],
	frame_budget_ms: float = 6.0
) -> Dictionary:
	var stats: Dictionary = {
		"batched_meshes": 0,
		"batched_surfaces": 0,
		"batched_triangles": 0,
		"groups": 0,
		"skipped_meshes": 0,
		"skip_reasons": {},
	}
	if scene == null or not scene.is_inside_tree():
		return stats

	# One frame of the finished scene first: this coroutine must never delay the transition.
	await scene.get_tree().process_frame
	if not is_instance_valid(scene) or not scene.is_inside_tree():
		return stats

	var batch_start: int = Time.get_ticks_usec()
	var groups: Dictionary = {}
	var originals: Array[MeshInstance3D] = []
	var material_keys: Dictionary = {}
	var to_batch: Transform3D = scene.global_transform.affine_inverse()
	var slice_start: int = Time.get_ticks_usec()
	if root_names.is_empty():
		_gather(scene, "World", to_batch, groups, originals, material_keys, stats)
	else:
		for root_name: String in root_names:
			var root: Node3D = scene.get_node_or_null(root_name) as Node3D
			if root != null:
				_gather(root, root_name, to_batch, groups, originals, material_keys, stats)
			# The gather is also main-thread work; slice it between authored roots so the
			# first frame after arrival is never followed by one long inspection hitch.
			if Time.get_ticks_usec() - slice_start >= int(frame_budget_ms * 1000.0):
				await scene.get_tree().process_frame
				if not is_instance_valid(scene) or not scene.is_inside_tree():
					return stats
				slice_start = Time.get_ticks_usec()
	if groups.is_empty():
		last_batch_ms = float(Time.get_ticks_usec() - batch_start) / 1000.0
		return stats

	var root_meshes: Dictionary = {}
	slice_start = Time.get_ticks_usec()
	for key: String in groups:
		var group: Dictionary = groups[key]
		var entries: Array = group.get("entries", [])
		if entries.is_empty():
			continue
		var root_label: String = str(group.get("root", "World"))
		var merged: ArrayMesh = root_meshes.get(root_label, null) as ArrayMesh
		if merged == null:
			merged = ArrayMesh.new()
			root_meshes[root_label] = merged
		var before: int = merged.get_surface_count()
		var surface_tool: SurfaceTool = SurfaceTool.new()
		surface_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for entry: Dictionary in entries:
			surface_tool.append_from(
				entry["mesh"] as Mesh,
				int(entry["surface"]),
				entry["transform"] as Transform3D
			)
		var material: Material = group.get("material") as Material
		if material != null:
			surface_tool.set_material(material)
		surface_tool.commit(merged)
		if merged.get_surface_count() != before + 1:
			# Same safety rule as the synchronous batch: no partial replacements.
			_clear_merged(scene, root_meshes)
			return stats
		stats["groups"] = int(stats["groups"]) + 1
		stats["batched_surfaces"] = int(stats["batched_surfaces"]) + entries.size()
		if Time.get_ticks_usec() - slice_start >= int(frame_budget_ms * 1000.0):
			await scene.get_tree().process_frame
			if not is_instance_valid(scene) or not scene.is_inside_tree():
				return stats
			slice_start = Time.get_ticks_usec()

	var batch_root: Node3D = Node3D.new()
	batch_root.name = BATCH_ROOT_NAME
	var made: Array[MeshInstance3D] = []
	for root_label: String in root_meshes:
		var instance: MeshInstance3D = MeshInstance3D.new()
		instance.name = "Batch_%s" % root_label
		instance.mesh = root_meshes[root_label] as ArrayMesh
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		made.append(instance)
	scene.add_child(batch_root)
	for instance: MeshInstance3D in made:
		batch_root.add_child(instance)
	for original: MeshInstance3D in originals:
		if is_instance_valid(original):
			original.visible = false
			stats["batched_meshes"] = int(stats["batched_meshes"]) + 1
	last_batch_ms = float(Time.get_ticks_usec() - batch_start) / 1000.0
	return stats


## Drops the temporary ArrayMeshes of an abandoned incremental batch so a failed slice does
## not keep duplicate geometry alive for the rest of the session.
static func _clear_merged(_scene: Node3D, root_meshes: Dictionary) -> void:
	root_meshes.clear()


static func _gather(
	node: Node,
	root_name: String,
	to_batch: Transform3D,
	groups: Dictionary,
	originals: Array[MeshInstance3D],
	material_keys: Dictionary,
	stats: Dictionary
) -> void:
	if node is MeshInstance3D:
		var instance: MeshInstance3D = node as MeshInstance3D
		if not _can_batch(instance):
			var reason: String = _cannot_batch_reason(instance)
			var reasons: Dictionary = stats["skip_reasons"]
			reasons[reason] = int(reasons.get(reason, 0)) + 1
			stats["skip_reasons"] = reasons
			stats["skipped_meshes"] = int(stats["skipped_meshes"]) + 1
		else:
			var entries: Array = []
			var triangles: int = 0
			var surfaces: int = instance.mesh.get_surface_count()
			var material_for_mesh: Dictionary = {}
			var eligible: bool = true
			for surface: int in surfaces:
				var material: Material = instance.get_active_material(surface)
				if material == null:
					material = instance.mesh.surface_get_material(surface)
				if not _can_batch_material(material):
					eligible = false
					break
				var key: String = _material_key(material, material_keys)
				if not material_for_mesh.has(key):
					material_for_mesh[key] = material
				entries.append({
					"mesh": instance.mesh,
					"surface": surface,
					"transform": to_batch * instance.global_transform,
					"key": key,
				})
				triangles += _surface_triangles(instance.mesh, surface)
			if eligible and not entries.is_empty():
				for entry: Dictionary in entries:
					var key: String = "%s|%s" % [root_name, str(entry["key"])]
					if not groups.has(key):
						groups[key] = {
							"material": material_for_mesh[str(entry["key"])],
							"entries": [],
							"root": root_name,
						}
					(groups[key]["entries"] as Array).append(entry)
				originals.append(instance)
				stats["batched_triangles"] = int(stats["batched_triangles"]) + triangles
			else:
				stats["skipped_meshes"] = int(stats["skipped_meshes"]) + 1
	elif node is MultiMeshInstance3D or node is Label3D or node is Light3D:
		# Already instanced, or not a mesh at all. Do not descend into a skinned model.
		return
	for child: Node in node.get_children():
		_gather(child, root_name, to_batch, groups, originals, material_keys, stats)


static func _can_batch(instance: MeshInstance3D) -> bool:
	if instance.mesh == null:
		return false
	if instance.skin != null or not instance.skeleton.is_empty():
		return false
	if instance.get_script() != null:
		return false
	if not instance.visible:
		return false
	if not instance.is_visible_in_tree():
		return false
	if instance.visibility_range_begin > 0.0 or instance.visibility_range_end > 0.0:
		return false
	if instance.material_override is ShaderMaterial:
		return false
	if instance.material_override is BaseMaterial3D:
		var override: BaseMaterial3D = instance.material_override as BaseMaterial3D
		if override.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			return false
		if override.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED:
			return false
	return instance.mesh.get_surface_count() > 0


static func _cannot_batch_reason(instance: MeshInstance3D) -> String:
	if instance.mesh == null:
		return "no_mesh"
	if instance.skin != null or not instance.skeleton.is_empty():
		return "skinned"
	if instance.get_script() != null:
		return "scripted"
	if not instance.visible:
		return "hidden"
	if not instance.is_visible_in_tree():
		return "hidden_in_tree"
	if instance.visibility_range_begin > 0.0 or instance.visibility_range_end > 0.0:
		return "visibility_range"
	if instance.material_override is ShaderMaterial:
		return "override_shader"
	if instance.material_override is BaseMaterial3D:
		var override: BaseMaterial3D = instance.material_override as BaseMaterial3D
		if override.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			return "override_transparent"
		if override.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED:
			return "override_billboard"
	if instance.mesh.get_surface_count() <= 0:
		return "no_surfaces"
	return "eligible"


static func _can_batch_material(material: Material) -> bool:
	if material == null:
		return true
	if material is ShaderMaterial:
		return false
	if material is BaseMaterial3D:
		var base: BaseMaterial3D = material as BaseMaterial3D
		if base.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			return false
		if base.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED:
			return false
		return true
	return material is StandardMaterial3D


## A content signature rather than the resource identity: the imported kit gives every
## piece its own StandardMaterial3D, so identity would never merge two walls that sample
## the same plaster set. Every stored property is included so two materials only share a
## group when the renderer would shade them identically.
##
## The storage-property names are a property of the material class, not of each imported
## material. Asking Godot for the same 170-entry reflection list once per kit piece was
## the largest single cost in gathering the batch; the names are cached per class (and
## per attached script) and only the values are read per material.
static var _material_property_names: Dictionary = {}
static func _material_key(material: Material, cache: Dictionary) -> String:
	if material == null:
		return "none"
	var id: int = material.get_instance_id()
	if cache.has(id):
		return str(cache[id])
	var parts: Array[String] = [material.get_class()]
	var script: Script = material.get_script() as Script
	var names_key: String = material.get_class()
	if script != null:
		names_key += "|" + script.resource_path
	var names: Array = _material_property_names.get(names_key, [])
	if names.is_empty():
		for property: Dictionary in material.get_property_list():
			var usage: int = int(property.get("usage", 0))
			if (usage & PROPERTY_USAGE_STORAGE) == 0:
				continue
			var property_name: String = str(property.get("name", ""))
			if property_name in ["resource_name", "resource_path", "resource_local_to_scene", "script"]:
				continue
			names.append(property_name)
		_material_property_names[names_key] = names
	for name: String in names:
		var value: Variant = material.get(name)
		if value is Texture2D:
			var texture: Texture2D = value as Texture2D
			parts.append("%s=%s" % [name, texture.resource_path])
		elif value is Resource:
			var resource: Resource = value as Resource
			parts.append("%s=%s" % [name, resource.resource_path if resource.resource_path != "" else str(resource.get_instance_id())])
		else:
			parts.append("%s=%s" % [name, str(value)])
	var key: String = "|".join(parts)
	cache[id] = key
	return key


static func _surface_triangles(mesh: Mesh, surface: int) -> int:
	if not (mesh is ArrayMesh):
		return 0
	if mesh.surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES:
		return 0
	# Counts only. Reading the full vertex arrays here copied every surface's position,
	# normal, tangent, UV and colour data just to divide a count by three; the length
	# queries answer the same question without allocating the arrays.
	var indices: int = mesh.surface_get_array_index_len(surface)
	if indices > 0:
		return indices / 3
	return mesh.surface_get_array_len(surface) / 3
