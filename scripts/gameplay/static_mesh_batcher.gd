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

## Alpha-scissor materials (`TRANSPARENCY_ALPHA_SCISSOR`) ARE merged: they render in the
## opaque pass with depth writing and a hard cutout, so baked triangles shade identically
## and need no per-instance sorting. Measured leftovers were 119 scissor meshes (~220
## surfaces of foliage) against 62 true alpha-blend/shader meshes that must stay separate.
const BATCH_ROOT_NAME: String = "StaticBatches"
## Wall-clock cost of the most recent batch, in milliseconds. A read-only diagnostic for
## the performance probe and tests; the batch itself never depends on it.
static var last_batch_ms: float = 0.0

## Merged results of finished batches, keyed by "<scene_file_path>|<root name>".
##
## The village builders are deterministic (fixed seeds, fixed layouts), so a later build of
## the same scene under the same roots produces the same eligible meshes at the same paths.
## Rebuilding the merge from scratch cost ~0.8 s on desktop (about 0.5 s of it gathering
## material signatures) on EVERY village entry -- hub backdrop, first arrival, and every
## return from an activity -- and in windowed play that work was sliced across frames while
## the unbatched village (16k mesh instances) was already being drawn. The cache keeps, per
## root, the merged ArrayMesh and the hide list as child-index chains. A hit re-resolves
## the chains and reuses the meshes; every chain must still land on the same imported mesh
## or the cache entry is dropped and the full batch runs, so a builder change can never
## silently hide the wrong nodes. Only batches taken at the identity transform are cached,
## because the merged vertices are baked in scene space.
static var _batch_cache: Dictionary = {}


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
	if _apply_cache_sync(scene, root_names, stats):
		last_batch_ms = float(Time.get_ticks_usec() - batch_start) / 1000.0
		return stats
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

	_install_batches(scene, root_meshes, originals, stats, false)
	_store_cache(scene, root_names, root_meshes, originals)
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
	frame_budget_ms: float = 6.0,
	progress: Callable = Callable(),
	append_check_every: int = 256
) -> Dictionary:
	var stats: Dictionary = {
		"batched_meshes": 0,
		"batched_surfaces": 0,
		"batched_triangles": 0,
		"groups": 0,
		"skipped_meshes": 0,
		"skip_reasons": {},
	}
	# Progress is reported as completed-work fraction (gather 0-0.35, merge
	# 0.35-0.90, install+store 0.90-1.0), throttled to 0.01 steps. The holder
	# array lets the lambda mutate the last-reported value (GDScript closures
	# capture primitives by value).
	var last_reported: Array[float] = [-1.0]
	var report_progress: Callable = func(frac: float) -> void:
		if progress.is_valid() and absf(frac - last_reported[0]) >= 0.01:
			last_reported[0] = frac
			progress.call(clampf(frac, 0.0, 1.0))
	if scene == null or not scene.is_inside_tree():
		return stats

	# One frame of the finished scene first: this coroutine must never delay the transition.
	await scene.get_tree().process_frame
	if not is_instance_valid(scene) or not scene.is_inside_tree() or _is_cancelled(scene):
		return stats

	# A warm cache (every village entry after the first this session) installs the merged
	# meshes without re-gathering 15k material signatures; resolution is sliced over frames
	# exactly like the merge below, and any mismatch falls back to the full batch.
	var cache_start: int = Time.get_ticks_usec()
	if await _apply_cache_incremental(scene, root_names, frame_budget_ms, stats, progress):
		last_batch_ms = float(Time.get_ticks_usec() - cache_start) / 1000.0
		return stats
	if not is_instance_valid(scene) or not scene.is_inside_tree() or _is_cancelled(scene):
		return stats

	var batch_start: int = Time.get_ticks_usec()
	var groups: Dictionary = {}
	var originals: Array[MeshInstance3D] = []
	var material_keys: Dictionary = {}
	var to_batch: Transform3D = scene.global_transform.affine_inverse()
	var slice_start: Array[int] = [Time.get_ticks_usec()]
	# Gather in two halves per root: collect the meshes (sliced tree walk --
	# the school/farm walks alone measured tens of ms unsliced), then fold
	# them in per mesh under the frame budget. Collecting first also fixes
	# the progress denominator before any folding starts.
	var gather_roots: Array = []
	if root_names.is_empty():
		gather_roots.append(["World", scene])
	else:
		for root_name: String in root_names:
			var root_node: Node3D = scene.get_node_or_null(root_name) as Node3D
			if root_node != null:
				gather_roots.append([root_name, root_node])
	var collected: Array = []
	var total_meshes: int = 0
	for gather_entry: Array in gather_roots:
		var meshes: Array[MeshInstance3D] = await _collect_meshes_sliced(
			scene, gather_entry[1] as Node, frame_budget_ms, slice_start)
		if not is_instance_valid(scene) or not scene.is_inside_tree():
			return stats
		collected.append([str(gather_entry[0]), meshes])
		total_meshes += meshes.size()
		report_progress.call(0.10 * float(collected.size()) / float(maxi(gather_roots.size(), 1)))
	var folded: int = 0
	for gather_entry: Array in collected:
		var label: String = str(gather_entry[0])
		var meshes: Array[MeshInstance3D] = gather_entry[1] as Array[MeshInstance3D]
		var since_slice: int = 0
		for instance: MeshInstance3D in meshes:
			_gather_mesh(instance, label, to_batch, groups, originals, material_keys, stats)
			folded += 1
			since_slice += 1
			if since_slice >= 128:
				since_slice = 0
				if not await _slice_wait(scene, frame_budget_ms, slice_start):
					return stats
				if total_meshes > 0:
					report_progress.call(0.10 + 0.25 * float(folded) / float(total_meshes))
	if total_meshes > 0:
		report_progress.call(0.35)
	if groups.is_empty():
		report_progress.call(1.0)
		last_batch_ms = float(Time.get_ticks_usec() - batch_start) / 1000.0
		return stats

	var total_entries: int = 0
	for key: String in groups:
		total_entries += (groups[key]["entries"] as Array).size()
	var appended: int = 0
	var root_meshes: Dictionary = {}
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
		var since_slice: int = 0
		for entry: Dictionary in entries:
			surface_tool.append_from(
				entry["mesh"] as Mesh,
				int(entry["surface"]),
				entry["transform"] as Transform3D
			)
			# One material group can hold thousands of entries (the farm's shared wood, the
			# school's desks): checking the budget only between groups let a single group
			# overrun a frame by tens of milliseconds. Yield mid-group instead; the
			# SurfaceTool simply carries on when this coroutine resumes.
			appended += 1
			since_slice += 1
			if since_slice >= append_check_every:
				since_slice = 0
				if not await _slice_wait(scene, frame_budget_ms, slice_start):
					return stats
				if total_entries > 0:
					report_progress.call(0.35 + 0.55 * float(appended) / float(total_entries))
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
		if not await _slice_wait(scene, frame_budget_ms, slice_start):
			return stats
	if total_entries > 0:
		report_progress.call(0.90)
	var install_report: Callable = func(frac: float) -> void:
		report_progress.call(0.90 + 0.07 * frac)
	if not await _install_batches_sliced(
			scene, root_meshes, originals, stats, frame_budget_ms, slice_start, install_report):
		return stats
	var store_report: Callable = func(frac: float) -> void:
		report_progress.call(0.97 + 0.03 * frac)
	if not await _store_cache_sliced(
			scene, root_names, root_meshes, originals, frame_budget_ms, slice_start, store_report):
		return stats
	report_progress.call(1.0)
	last_batch_ms = float(Time.get_ticks_usec() - batch_start) / 1000.0
	return stats


static func _is_cancelled(scene: Node3D) -> bool:
	return is_instance_valid(scene) and bool(scene.get_meta("wq_batch_cancelled", false))


## Yields one frame once the slice budget is spent. Returns false when the
## scene went away mid-slice (the caller must abandon the batch). The start
## stamp is a one-element holder so every phase shares one budget clock.
static func _slice_wait(
		scene: Node3D, frame_budget_ms: float, slice_start: Array[int]) -> bool:
	if not is_instance_valid(scene) or _is_cancelled(scene):
		return false
	if Time.get_ticks_usec() - slice_start[0] >= int(frame_budget_ms * 1000.0):
		await scene.get_tree().process_frame
		if not is_instance_valid(scene) or not scene.is_inside_tree() or _is_cancelled(scene):
			return false
		slice_start[0] = Time.get_ticks_usec()
	return true


## Sliced twin of `_collect_meshes`: identical order, budget-checked walk.
## Returns [] when the scene goes away mid-walk.
static func _collect_meshes_sliced(
		scene: Node3D, root: Node, frame_budget_ms: float,
		slice_start: Array[int]) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var stack: Array[Node] = [root]
	var visited: int = 0
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		visited += 1
		if node is MeshInstance3D:
			out.append(node as MeshInstance3D)
		elif node is MultiMeshInstance3D or node is Label3D or node is Light3D:
			continue
		var children: Array[Node] = node.get_children()
		for index: int in range(children.size() - 1, -1, -1):
			stack.append(children[index])
		if visited % 512 == 0:
			if not await _slice_wait(scene, frame_budget_ms, slice_start):
				return []
	return out


## Sliced install for the incremental paths: the batch instances appear
## first (cheap), then the ~14k originals hide in budgeted chunks instead of
## one synchronous loop. `progress` receives the hidden fraction 0..1.
## Returns false when the scene goes away mid-install.
static func _install_batches_sliced(
		scene: Node3D, meshes_by_root: Dictionary, hide_nodes: Array,
		stats: Dictionary, frame_budget_ms: float, slice_start: Array[int],
		progress: Callable) -> bool:
	var batch_root: Node3D = Node3D.new()
	batch_root.name = BATCH_ROOT_NAME
	var made: Array[MeshInstance3D] = []
	for root_label: String in meshes_by_root:
		var instance: MeshInstance3D = MeshInstance3D.new()
		instance.name = "Batch_%s" % root_label
		instance.mesh = meshes_by_root[root_label] as ArrayMesh
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		made.append(instance)
	scene.add_child(batch_root)
	for instance: MeshInstance3D in made:
		batch_root.add_child(instance)
	var total: int = hide_nodes.size()
	var hidden: int = 0
	for original: MeshInstance3D in hide_nodes:
		if is_instance_valid(original):
			original.visible = false
			stats["batched_meshes"] = int(stats["batched_meshes"]) + 1
		hidden += 1
		if hidden % 512 == 0:
			if progress.is_valid():
				progress.call(float(hidden) / float(maxi(total, 1)))
			if not await _slice_wait(scene, frame_budget_ms, slice_start):
				return false
	if progress.is_valid():
		progress.call(1.0)
	return true


## Sliced twin of `_store_cache` (identical output): the per-original parent
## walks are chunked under the frame budget. Returns false only when the
## scene goes away; a non-identity scene stores nothing and still succeeds.
static func _store_cache_sliced(
		scene: Node3D, root_names: Array[String], meshes_by_root: Dictionary,
		originals: Array[MeshInstance3D], frame_budget_ms: float,
		slice_start: Array[int], progress: Callable) -> bool:
	if scene.global_transform != Transform3D.IDENTITY:
		return true
	var world_mode: bool = root_names.is_empty()
	var labels: Array[String] = ["World"] if world_mode else root_names
	var per_root: Dictionary = {}
	for label: String in labels:
		per_root[label] = {
			"mesh": meshes_by_root.get(label, null),
			"hide": [],
			"hide_mesh": [],
		}
	var total: int = originals.size()
	var stored: int = 0
	for original: MeshInstance3D in originals:
		var indices_rev: Array[int] = []
		var cur: Node = original
		var label: String = ""
		while cur != null and cur != scene:
			if not world_mode and cur.get_parent() == scene:
				label = String(cur.name)
				break
			indices_rev.append(cur.get_index())
			cur = cur.get_parent()
		if world_mode and cur == scene:
			label = "World"
		if label != "" and per_root.has(label):
			indices_rev.reverse()
			(per_root[label]["hide"] as Array).append(PackedInt32Array(indices_rev))
			var mesh_path: String = ""
			if original.mesh != null:
				mesh_path = original.mesh.resource_path
			(per_root[label]["hide_mesh"] as Array).append(mesh_path)
		stored += 1
		if stored % 512 == 0:
			if progress.is_valid():
				progress.call(float(stored) / float(maxi(total, 1)))
			if not await _slice_wait(scene, frame_budget_ms, slice_start):
				return false
	_batch_cache[scene.scene_file_path] = per_root
	if progress.is_valid():
		progress.call(1.0)
	return true


## Installs one Batch_<root> instance per merged mesh and hides the originals it replaces.
## Shared by both batch paths and the cache applies, so the replacement can never drift
## between them. `guard_valid` is for the incremental path, whose scene may be freed while
## a slice is in flight.
static func _install_batches(
	scene: Node3D,
	meshes_by_root: Dictionary,
	hide_nodes: Array,
	stats: Dictionary,
	guard_valid: bool
) -> void:
	var batch_root: Node3D = Node3D.new()
	batch_root.name = BATCH_ROOT_NAME
	var made: Array[MeshInstance3D] = []
	for root_label: String in meshes_by_root:
		var instance: MeshInstance3D = MeshInstance3D.new()
		instance.name = "Batch_%s" % root_label
		instance.mesh = meshes_by_root[root_label] as ArrayMesh
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		made.append(instance)
	scene.add_child(batch_root)
	for instance: MeshInstance3D in made:
		batch_root.add_child(instance)
	for original: MeshInstance3D in hide_nodes:
		if original == null:
			continue
		if guard_valid and not is_instance_valid(original):
			continue
		original.visible = false
		stats["batched_meshes"] = int(stats["batched_meshes"]) + 1


## Records a finished batch for reuse: per root label, the merged mesh (or null when the
## root contributed nothing eligible) and every hidden original as a child-index chain
## relative to that root, plus the original's mesh resource path.
##
## Names cannot key the hide list: the builders create auto-named nodes
## ("@MeshInstance3D@97") whose numbers differ between builds, so a name path stored
## today resolves to a different node -- or nothing -- tomorrow. Child order is
## deterministic, and the mesh path check catches a builder that swaps a piece for a
## different imported model at the same position. Generated (SurfaceTool) meshes have an
## empty resource path and rely on the index chain alone.
##
## Skipped unless the scene sits at the identity transform, because the merged vertices
## are baked in the scene space of the build that produced them.
static func _store_cache(
	scene: Node3D,
	root_names: Array[String],
	meshes_by_root: Dictionary,
	originals: Array[MeshInstance3D]
) -> void:
	if scene.global_transform != Transform3D.IDENTITY:
		return
	var world_mode: bool = root_names.is_empty()
	var labels: Array[String] = ["World"] if world_mode else root_names
	var per_root: Dictionary = {}
	for label: String in labels:
		per_root[label] = {
			"mesh": meshes_by_root.get(label, null),
			"hide": [],
			"hide_mesh": [],
		}
	for original: MeshInstance3D in originals:
		var indices_rev: Array[int] = []
		var cur: Node = original
		var label: String = ""
		while cur != null and cur != scene:
			if not world_mode and cur.get_parent() == scene:
				label = String(cur.name)
				break
			indices_rev.append(cur.get_index())
			cur = cur.get_parent()
		if world_mode and cur == scene:
			label = "World"
		if label == "" or not per_root.has(label):
			continue
		indices_rev.reverse()
		(per_root[label]["hide"] as Array).append(PackedInt32Array(indices_rev))
		var mesh_path: String = ""
		if original.mesh != null:
			mesh_path = original.mesh.resource_path
		(per_root[label]["hide_mesh"] as Array).append(mesh_path)
	_batch_cache[scene.scene_file_path] = per_root


## Resolves one cached hide entry under `root_node`, or returns null when the chain runs
## off the tree, lands on a non-mesh node, or lands on a mesh whose imported resource is
## not the one that was hidden when the cache was stored.
static func _resolve_hide(
	root_node: Node, chain: PackedInt32Array, mesh_path: String
) -> MeshInstance3D:
	var cur: Node = root_node
	for idx: int in chain:
		if idx < 0 or idx >= cur.get_child_count():
			return null
		cur = cur.get_child(idx)
	var instance: MeshInstance3D = cur as MeshInstance3D
	if instance == null or instance.mesh == null:
		return null
	if mesh_path != "" and instance.mesh.resource_path != mesh_path:
		return null
	return instance


## The cache entry for one root label, or {} on a miss. A miss is any gap at all: the
## caller simply runs the full batch, which re-stores a complete entry on success.
static func _cache_entry(scene: Node3D, label: String) -> Dictionary:
	var per_root: Dictionary = _batch_cache.get(scene.scene_file_path, {}) as Dictionary
	return per_root.get(label, {}) as Dictionary


## Synchronous cache apply for `batch()`: resolve every hide path, then install. Returns
## false (and evicts the scene's cache) if any path no longer resolves to a mesh instance,
## so a changed builder can never hide the wrong nodes. Nothing is hidden before every
## path has resolved.
static func _apply_cache_sync(scene: Node3D, root_names: Array[String], stats: Dictionary) -> bool:
	if scene.global_transform != Transform3D.IDENTITY:
		return false
	var labels: Array[String] = ["World"] if root_names.is_empty() else root_names
	var meshes_by_root: Dictionary = {}
	var hide_nodes: Array[MeshInstance3D] = []
	for label: String in labels:
		var entry: Dictionary = _cache_entry(scene, label)
		if entry.is_empty():
			return false
		var root_node: Node = scene if label == "World" and root_names.is_empty() \
			else scene.get_node_or_null(NodePath(label))
		var mesh: ArrayMesh = entry.get("mesh", null) as ArrayMesh
		if mesh != null:
			if root_node == null:
				return false
			meshes_by_root[label] = mesh
		var hide_chains: Array = entry.get("hide", []) as Array
		var hide_meshes: Array = entry.get("hide_mesh", []) as Array
		if hide_chains.size() != hide_meshes.size():
			_batch_cache.erase(scene.scene_file_path)
			return false
		for hide_index: int in hide_chains.size():
			if root_node == null:
				_batch_cache.erase(scene.scene_file_path)
				return false
			var node: MeshInstance3D = _resolve_hide(
				root_node, hide_chains[hide_index], str(hide_meshes[hide_index]))
			if node == null:
				_batch_cache.erase(scene.scene_file_path)
				return false
			hide_nodes.append(node)
	_install_batches(scene, meshes_by_root, hide_nodes, stats, false)
	_fill_cache_stats(meshes_by_root, stats)
	return true


## Frame-sliced cache apply for `batch_incremental()`: the same resolution and validation
## as `_apply_cache_sync`, but the path lookups are spread across frames under the same
## budget as the merge, so a warm arrival paints one frame and then installs in slices of
## a few milliseconds instead of one long hitch. Originals stay visible until the atomic
## install at the end, exactly like the full incremental batch.
static func _apply_cache_incremental(
	scene: Node3D,
	root_names: Array[String],
	frame_budget_ms: float,
	stats: Dictionary,
	progress: Callable = Callable()
) -> bool:
	if scene.global_transform != Transform3D.IDENTITY:
		return false
	var labels: Array[String] = ["World"] if root_names.is_empty() else root_names
	var meshes_by_root: Dictionary = {}
	var job_roots: Array[Node] = []
	var job_chains: Array[PackedInt32Array] = []
	var job_mesh_paths: Array[String] = []
	for label: String in labels:
		var entry: Dictionary = _cache_entry(scene, label)
		if entry.is_empty():
			return false
		var root_node: Node = scene if label == "World" and root_names.is_empty() \
			else scene.get_node_or_null(NodePath(label))
		var mesh: ArrayMesh = entry.get("mesh", null) as ArrayMesh
		if mesh != null:
			if root_node == null:
				return false
			meshes_by_root[label] = mesh
		if root_node == null and not (entry.get("hide", []) as Array).is_empty():
			return false
		var hide_chains: Array = entry.get("hide", []) as Array
		var hide_meshes: Array = entry.get("hide_mesh", []) as Array
		if hide_chains.size() != hide_meshes.size():
			_batch_cache.erase(scene.scene_file_path)
			return false
		for hide_index: int in hide_chains.size():
			job_roots.append(root_node)
			job_chains.append(hide_chains[hide_index])
			job_mesh_paths.append(str(hide_meshes[hide_index]))
	var hide_nodes: Array[MeshInstance3D] = []
	hide_nodes.resize(job_chains.size())
	var slice_start: Array[int] = [Time.get_ticks_usec()]
	for index: int in job_chains.size():
		var node: MeshInstance3D = _resolve_hide(
			job_roots[index], job_chains[index], job_mesh_paths[index])
		if node == null:
			_batch_cache.erase(scene.scene_file_path)
			return false
		hide_nodes[index] = node
		if index % 256 == 255:
			if progress.is_valid():
				progress.call(0.90 * float(index + 1) / float(maxi(job_chains.size(), 1)))
			if not await _slice_wait(scene, frame_budget_ms, slice_start):
				return false
	var install_report: Callable = func(frac: float) -> void:
		if progress.is_valid():
			progress.call(0.90 + 0.10 * frac)
	if not await _install_batches_sliced(
			scene, meshes_by_root, hide_nodes, stats, frame_budget_ms, slice_start, install_report):
		return false
	_fill_cache_stats(meshes_by_root, stats)
	return true


## Diagnostic counters for a cache install. The merged meshes keep one surface per
## material group they were built from, so surface and group counts are the same number
## the full batch would have reported; triangles come from the meshes' own index lengths.
static func _fill_cache_stats(meshes_by_root: Dictionary, stats: Dictionary) -> void:
	for label: String in meshes_by_root:
		var mesh: ArrayMesh = meshes_by_root[label] as ArrayMesh
		if mesh == null:
			continue
		for surface: int in mesh.get_surface_count():
			stats["groups"] = int(stats["groups"]) + 1
			stats["batched_surfaces"] = int(stats["batched_surfaces"]) + 1
			stats["batched_triangles"] = int(stats["batched_triangles"]) \
				+ _surface_triangles(mesh, surface)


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
		_gather_mesh(node as MeshInstance3D, root_name, to_batch, groups, originals,
			material_keys, stats)
	elif node is MultiMeshInstance3D or node is Label3D or node is Light3D:
		# Already instanced, or not a mesh at all. Do not descend into a skinned model.
		return
	for child: Node in node.get_children():
		_gather(child, root_name, to_batch, groups, originals, material_keys, stats)


## Every MeshInstance3D under `root` in the same depth-first order `_gather` visits them,
## without descending into MultiMesh/Label/Light subtrees. `batch_incremental` collects
## first so the expensive half of gathering (material signatures) can be sliced across
## frames per mesh instead of per root; the walk itself is the cheap half.
static func _collect_meshes(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is MeshInstance3D:
			out.append(node as MeshInstance3D)
		elif node is MultiMeshInstance3D or node is Label3D or node is Light3D:
			continue
		var children: Array[Node] = node.get_children()
		for index: int in range(children.size() - 1, -1, -1):
			stack.append(children[index])
	return out


## Folds one mesh instance into the batch groups, or records why it was skipped.
static func _gather_mesh(
	instance: MeshInstance3D,
	root_name: String,
	to_batch: Transform3D,
	groups: Dictionary,
	originals: Array[MeshInstance3D],
	material_keys: Dictionary,
	stats: Dictionary
) -> void:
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
		if not _is_batchable_transparency(override.transparency):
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
		if not _is_batchable_transparency(override.transparency):
			return "override_transparent"
		if override.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED:
			return "override_billboard"
	if instance.mesh.get_surface_count() <= 0:
		return "no_surfaces"
	return "eligible"


## Opaque and alpha-scissor materials batch; alpha-blend and alpha-hash do not (blended
## surfaces need per-instance render sorting, and hash keeps its noise in the opaque pass
## only by convention -- neither is risked here).
static func _is_batchable_transparency(mode: BaseMaterial3D.Transparency) -> bool:
	return mode == BaseMaterial3D.TRANSPARENCY_DISABLED \
		or mode == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR


static func _can_batch_material(material: Material) -> bool:
	if material == null:
		return true
	if material is ShaderMaterial:
		return false
	if material is BaseMaterial3D:
		var base: BaseMaterial3D = material as BaseMaterial3D
		if not _is_batchable_transparency(base.transparency):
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
