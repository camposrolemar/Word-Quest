extends SceneTree
## Throwaway measuring tool for the imported 3D packs.
##
## Two things the prototype must not guess: the real size of each imported model, and the
## real name of every animation clip inside each animation source. The Medieval Village kit
## is a construction set on a fixed grid, so placing a cottage means knowing each piece's
## bounds and which way its roof ridge runs -- the per-slice data below is what shows that.
##
##   Godot.exe --headless --path <project> --script res://scripts/gameplay/prototype/measure_models.gd
##
## Delete with the rest of scripts/gameplay/prototype/ once the direction is signed off.

const SLICE_COUNT: int = 5

## Wall pieces whose face is probed for a genuine aperture. The kit names these "..._Flat",
## so "does the door wall actually have a hole in it?" is a question that has to be measured
## rather than read off the filename.
const OPENING_PROBE_KEYS: Array[String] = ["wall_door", "wall_window", "wall_straight"]
const OPENING_COLUMNS: int = 21
const OPENING_ROWS: int = 18

## The free Quaternius animation library, staged so the run-only locomotion question can be
## answered with a measurement instead of a guess. Not placed in any scene.
const RIG_PROBE_PATH: String = "res://assets/models/animations/quaternius/UAL1_Standard.glb"

## Where the roof's underside sits above the wall head, measured by firing rays upward. The
## gable infill has to stay below this line everywhere or it pokes through the tiles. It
## cannot be derived from the AABB alone, because that includes the tiles' own thickness.
##
## One entry per roof the prototype actually places, because each roof piece's underside is a
## different surface and the store's 6 x 8 roof is much deeper than the cottage's 4 x 4.
const UNDERSIDE_PROBES: Array[Dictionary] = [
	{
		"key": "roof_tiles_4x4",
		# Local z of the cottage's door (south) wall plane inside the roof piece: the roof is
		# placed at COTTAGE.z - 0.041 and the wall plane is COTTAGE.z + 2.0.
		"z": 2.041,
		"x": [-2.0, -1.5, -1.0, -0.5, 0.0, 0.5, 1.0, 1.5, 2.0],
	},
	{
		"key": "roof_4x6",
		# The store's roof, from the same family as the cottage's, so the relationship between
		# the roof underside and the wall head is directly comparable. Its gable ends sit at
		# world z = +/-3 (a 6 m deep building), and the roof origin lands on STORE.z, so the
		# wall plane is local z = 3.0 exactly.
		"axis": "x",
		"at": 3.0,
		"span": [-2.0, -1.5, -1.0, -0.5, 0.0, 0.5, 1.0, 1.5, 2.0],
	},
]
## Local y the rays start from: below the wall head (world 3.123 - placed origin 2.624 = 0.499).
const UNDERSIDE_PROBE_FROM_Y: float = 0.40


func _initialize() -> void:
	print("=== CHARACTERS ===")
	var character_keys: Array = ModelLibrary.CHARACTERS.keys()
	character_keys.sort()
	for key: String in character_keys:
		_report_bounds(key, ModelLibrary.character(key))
		_report_animation_sources(key)

	print("")
	print("=== VILLAGE KIT ===")
	var keys: Array = ModelLibrary.VILLAGE.keys()
	keys.sort()
	for key: String in keys:
		_measure(key, ModelLibrary.village(key))

	print("")
	print("=== WALL FACES: is there a real aperture? ===")
	for key: String in OPENING_PROBE_KEYS:
		print("")
		print(key)
		_report_material_colours(key, ModelLibrary.village(key))
		_report_opening_map(key, ModelLibrary.village(key))

	print("")
	print("=== ROOF UNDERSIDE ABOVE THE WALL HEAD (gable infill ceiling) ===")
	for entry: Dictionary in UNDERSIDE_PROBES:
		var probe_key: String = entry.get("key", "")
		print("")
		print("%s  (%s)" % [probe_key, entry.get("note", "measured underside profile")])
		_report_underside_probe(probe_key, ModelLibrary.village(probe_key), entry)

	_report_rig_compatibility()
	quit(0)


func _report_bounds(key: String, packed: PackedScene) -> void:
	if packed == null:
		print("%s LOAD FAILED" % key)
		return
	var box: AABB = ModelLibrary.bounds_of(packed)
	var joints: AABB = ModelLibrary.skeleton_joint_bounds(packed)
	print("%-22s mesh_aabb size=(%.3f, %.3f, %.3f)  joints y %.3f..%.3f (standing height %.3f)" % [
		key, box.size.x, box.size.y, box.size.z,
		joints.position.y, joints.end.y, joints.size.y,
	])


## Clip names per animation source, plus the bone count of the character they are meant to
## drive. A clip carrying a library prefix is printed with it, so the prototype's
## last-segment matching rule is verifiable rather than assumed.
func _report_animation_sources(key: String) -> void:
	var sources: Array[PackedScene] = ModelLibrary.animation_sources(key)
	if sources.is_empty():
		print("    no animation sources registered for '%s'" % key)
		return
	for source: PackedScene in sources:
		var instance: Node = source.instantiate()
		var player: AnimationPlayer = ModelLibrary.find_node_of_class(instance, "AnimationPlayer") as AnimationPlayer
		var skeleton: Skeleton3D = ModelLibrary.find_node_of_class(instance, "Skeleton3D") as Skeleton3D
		var names: PackedStringArray = PackedStringArray()
		if player != null:
			for library_name: StringName in player.get_animation_library_list():
				var library: AnimationLibrary = player.get_animation_library(library_name)
				for clip: StringName in library.get_animation_list():
					names.append("%s%s" % ["" if library_name == "" else "%s|" % library_name, clip])
		print("    %s  skeleton=%s bones=%d clips=%d" % [
			source.resource_path.get_file(),
			skeleton.name if skeleton != null else "-",
			skeleton.get_bone_count() if skeleton != null else 0,
			names.size(),
		])
		if not names.is_empty():
			print("      %s" % ", ".join(names))
		instance.free()


func _measure(key: String, packed: PackedScene) -> void:
	if packed == null:
		print("%s LOAD FAILED" % key)
		return
	var root: Node = packed.instantiate()
	var box: AABB = ModelLibrary.bounds_of(packed)
	print("")
	print("%s" % key)
	print("  bounds  size=(%.3f, %.3f, %.3f)  min=(%.3f, %.3f, %.3f)  max=(%.3f, %.3f, %.3f)" % [
		box.size.x, box.size.y, box.size.z,
		box.position.x, box.position.y, box.position.z,
		box.end.x, box.end.y, box.end.z,
	])
	# Gather every vertex in the scene, in scene-root space.
	var points: PackedVector3Array = PackedVector3Array()
	for node: Node in ModelLibrary.collect_nodes_of_class(root, "MeshInstance3D"):
		var mesh_instance: MeshInstance3D = node as MeshInstance3D
		var mesh: Mesh = mesh_instance.mesh
		if mesh == null:
			continue
		var to_root: Transform3D = ModelLibrary.transform_to(root, mesh_instance)
		var count: int = mesh.get_surface_count()
		for surface: int in count:
			var arrays: Array = mesh.surface_get_arrays(surface)
			if arrays.is_empty():
				continue
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for vertex: Vector3 in vertices:
				points.append(to_root * vertex)
	root.free()
	if points.is_empty():
		print("  no vertices")
		return
	# Horizontal slices bottom to top. A roof ridge shows up as the slice where one axis
	# collapses to a line while the other stays at full span.
	var top: float = box.end.y
	var bottom: float = box.position.y
	var span: float = maxf(0.001, top - bottom)
	for slice_index: int in SLICE_COUNT:
		var low: float = bottom + span * float(slice_index) / float(SLICE_COUNT)
		var high: float = bottom + span * float(slice_index + 1) / float(SLICE_COUNT)
		var band: PackedVector3Array = PackedVector3Array()
		for point: Vector3 in points:
			if point.y >= low and point.y <= high:
				band.append(point)
		if band.is_empty():
			print("  slice %d  y %.2f..%.2f  (empty)" % [slice_index, low, high])
			continue
		var min_x: float = INF
		var max_x: float = -INF
		var min_z: float = INF
		var max_z: float = -INF
		for point: Vector3 in band:
			min_x = minf(min_x, point.x)
			max_x = maxf(max_x, point.x)
			min_z = minf(min_z, point.z)
			max_z = maxf(max_z, point.z)
		print("  slice %d  y %.2f..%.2f  x %.2f..%.2f (w %.2f)  z %.2f..%.2f (d %.2f)" % [
			slice_index, low, high, min_x, max_x, max_x - min_x, min_z, max_z, max_z - min_z,
		])


# --- wall faces: real apertures, and the plaster colour to match ------------------

## Every triangle of a packed scene, in scene-root space. Used by the opening probe: a wall
## panel and a wall panel with a hole in it can have the same AABB, so the AABB cannot answer
## "can the learner walk through this?".
func _triangles_of(root: Node) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for node: Node in ModelLibrary.collect_nodes_of_class(root, "MeshInstance3D"):
		var mesh_instance: MeshInstance3D = node as MeshInstance3D
		var mesh: Mesh = mesh_instance.mesh
		if mesh == null:
			continue
		var to_root: Transform3D = ModelLibrary.transform_to(root, mesh_instance)
		for surface: int in mesh.get_surface_count():
			var arrays: Array = mesh.surface_get_arrays(surface)
			if arrays.is_empty():
				continue
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			if indices.is_empty():
				for vertex_index: int in range(0, vertices.size() - 2, 3):
					out.append(to_root * vertices[vertex_index])
					out.append(to_root * vertices[vertex_index + 1])
					out.append(to_root * vertices[vertex_index + 2])
				continue
			for index: int in range(0, indices.size() - 2, 3):
				out.append(to_root * vertices[indices[index]])
				out.append(to_root * vertices[indices[index + 1]])
				out.append(to_root * vertices[indices[index + 2]])
	return out


## Casts a ray straight through the piece at a grid of (x, y) points and prints whether it hit
## any geometry. A wall panel prints solid edge to edge; a doorway prints a character-shaped
## void. This is what turns "the name says Door" into "the opening is 0.0 m wide".
func _report_opening_map(key: String, packed: PackedScene) -> void:
	if packed == null:
		print("  opening probe: LOAD FAILED")
		return
	var root: Node = packed.instantiate()
	var triangles: PackedVector3Array = _triangles_of(root)
	var box: AABB = ModelLibrary.bounds_of(packed)
	root.free()
	if triangles.is_empty():
		print("  opening probe: no triangles")
		return
	var origin_z: float = box.position.z - 0.6
	print("  opening probe: %d triangles, ray along +z from z=%.2f (X = solid, . = void)" % [
		triangles.size() / 3, origin_z,
	])
	print("    %8s %s" % ["", "x %.2f .. %.2f, left to right" % [box.position.x, box.end.x]])
	for row: int in OPENING_ROWS:
		var y: float = box.end.y - box.size.y * (float(row) + 0.5) / float(OPENING_ROWS)
		var line: String = ""
		for column: int in OPENING_COLUMNS:
			var x: float = box.position.x + box.size.x * (float(column) + 0.5) / float(OPENING_COLUMNS)
			line += "X" if _is_solid(triangles, Vector3(x, y, origin_z)) else "."
		print("    y=%5.2f  %s" % [y, line])


func _is_solid(triangles: PackedVector3Array, from: Vector3) -> bool:
	var forward: Vector3 = Vector3(0.0, 0.0, 1.0)
	for index: int in range(0, triangles.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(
			from, forward, triangles[index], triangles[index + 1], triangles[index + 2]
		)
		if hit != null:
			return true
	return false


## First surface met by a ray fired straight up through the piece, sampled across the gable
## plane. Low y means the roof comes down close to the wall head there, so the infill triangle
## has to be shallower than the roof's outer silhouette suggests.
func _report_underside_probe(key: String, packed: PackedScene, entry: Dictionary) -> void:
	if packed == null:
		print("  underside probe: LOAD FAILED")
		return
	var root: Node = packed.instantiate()
	var triangles: PackedVector3Array = _triangles_of(root)
	root.free()
	if triangles.is_empty():
		print("  underside probe: no triangles")
		return
	# A gable end is a plane, and the roof's underside height has to be measured *across that
	# plane*. For a roof whose ridge runs along local Z the plane is at a fixed z and the
	# profile runs along x; for the store's roof the gable is at a fixed x and the profile runs
	# along z. Which one this roof needs is in the probe entry, not guessed here.
	var along_x: bool = str(entry.get("axis", "x")) == "x"
	var fixed: float = entry.get("at", entry.get("z", 2.041))
	var span: Array = entry.get("span", entry.get("x", []))
	var label: String = entry.get("axis", "x")
	print("  rays fired upward from local y=%.2f at local %s=%.3f, sweeping %s" % [
		UNDERSIDE_PROBE_FROM_Y, "z" if along_x else "x", fixed, label,
	])
	for value: Variant in span:
		var from: Vector3 = Vector3(value, UNDERSIDE_PROBE_FROM_Y, fixed) if along_x \
			else Vector3(fixed, UNDERSIDE_PROBE_FROM_Y, value)
		var up: Vector3 = Vector3(0.0, 1.0, 0.0)
		var lowest: float = INF
		for index: int in range(0, triangles.size(), 3):
			var hit: Variant = Geometry3D.ray_intersects_triangle(
				from, up, triangles[index], triangles[index + 1], triangles[index + 2]
			)
			if hit != null:
				lowest = minf(lowest, (hit as Vector3).y)
		if lowest == INF:
			print("    %s=%+5.2f  no hit (open above)" % [label, float(value)])
		else:
			print("    %s=%+5.2f  underside local y=%+.3f" % [label, float(value), lowest])


## Albedo colours of every surface, plus the mean colour of each albedo texture. Needed when
## an in-engine piece has to sit flush against an imported one: matching a texture by eye is
## how a patch ends up a different shade of cream from the wall it is patching.
func _report_material_colours(key: String, packed: PackedScene) -> void:
	if packed == null:
		return
	var root: Node = packed.instantiate()
	var lines: PackedStringArray = PackedStringArray()
	for node: Node in ModelLibrary.collect_nodes_of_class(root, "MeshInstance3D"):
		var mesh_instance: MeshInstance3D = node as MeshInstance3D
		var mesh: Mesh = mesh_instance.mesh
		if mesh == null:
			continue
		for surface: int in mesh.get_surface_count():
			var standard: StandardMaterial3D = mesh.surface_get_material(surface) as StandardMaterial3D
			if standard == null:
				continue
			var texture_name: String = "-"
			var average: Color = standard.albedo_color
			if standard.albedo_texture != null:
				texture_name = standard.albedo_texture.resource_path.get_file()
				average = _average_colour(standard.albedo_texture)
			lines.append("    %s surface %d  albedo=Color(%.3f, %.3f, %.3f)  mean_texture=%s  texture=%s" % [
				mesh_instance.name, surface,
				standard.albedo_color.r, standard.albedo_color.g, standard.albedo_color.b,
				"Color(%.3f, %.3f, %.3f)" % [average.r, average.g, average.b] if texture_name != "-" else "-",
				texture_name,
			])
	root.free()
	if lines.is_empty():
		print("    materials: none")
		return
	for line: String in lines:
		print(line)


## Mean colour of a texture, sampled on a coarse grid. Texture pixel counts are large and the
## value is only used to pick a filler colour, so a sampled mean is honest enough here.
func _average_colour(texture: Texture2D) -> Color:
	var image: Image = texture.get_image()
	if image == null:
		return Color.MAGENTA
	if image.is_compressed():
		image.decompress()
	var width: int = image.get_width()
	var height: int = image.get_height()
	if width == 0 or height == 0:
		return Color.MAGENTA
	var step: int = maxi(1, int(sqrt(float(width * height) / 256.0)))
	var total: Color = Color(0.0, 0.0, 0.0, 0.0)
	var samples: int = 0
	for y: int in range(0, height, step):
		for x: int in range(0, width, step):
			total += image.get_pixel(x, y)
			samples += 1
	if samples == 0:
		return Color.MAGENTA
	return Color(total.r / float(samples), total.g / float(samples), total.b / float(samples), 1.0)


# --- free walk-cycle option: is the Quaternius library usable without retargeting? ---

## Kenney's free tier has no walk clip. Before declaring run-only locomotion the only free
## option, the other free packs already downloaded are measured: do their animation tracks
## name the bones that the free characters actually have? If the names line up, a walk cycle
## costs nothing. If they do not, it needs a BoneMap retargeting step, which is a different
## amount of work.
func _report_rig_compatibility() -> void:
	print("")
	print("=== FREE WALK-CYCLE OPTION (measured, not assumed) ===")
	if not ResourceLoader.exists(RIG_PROBE_PATH):
		print("  %s is not staged; nothing to measure." % RIG_PROBE_PATH)
		return
	var source: PackedScene = load(RIG_PROBE_PATH) as PackedScene
	if source == null:
		print("  %s failed to load." % RIG_PROBE_PATH)
		return

	var clips: PackedStringArray = _clip_names(source)
	print("  %s" % RIG_PROBE_PATH.get_file())
	print("    clips=%d" % clips.size())
	if not clips.is_empty():
		print("    %s" % ", ".join(clips))
	var animation_bones: PackedStringArray = _bone_names(source)
	print("    bones=%d" % animation_bones.size())

	var character_keys: Array = ModelLibrary.CHARACTERS.keys()
	character_keys.sort()
	for key: String in character_keys:
		var character_bones: PackedStringArray = _bone_names(ModelLibrary.character(key))
		if character_bones.is_empty():
			print("    vs %-22s no skeleton" % key)
			continue
		var matched: int = 0
		var matched_case_insensitive: int = 0
		for bone: String in animation_bones:
			if character_bones.has(bone):
				matched += 1
			for candidate: String in character_bones:
				if candidate.to_lower() == bone.to_lower():
					matched_case_insensitive += 1
					break
		print("    vs %-22s bones=%d  shared_names=%d  shared_names_ignoring_case=%d  -> %s" % [
			key, character_bones.size(), matched, matched_case_insensitive,
			"clips bind directly" if matched == animation_bones.size() else "needs a BoneMap retarget",
		])
		_report_track_binding(source, character_bones, key)


## Counts, per clip, how many of its tracks name a bone the character actually has. A track
## whose bone is missing binds nothing and silently leaves that limb in its rest pose, which
## is exactly the failure a name-count alone would miss.
func _report_track_binding(source: PackedScene, character_bones: PackedStringArray, character_key: String) -> void:
	var instance: Node = source.instantiate()
	var player: AnimationPlayer = ModelLibrary.find_node_of_class(instance, "AnimationPlayer") as AnimationPlayer
	if player == null:
		instance.free()
		return
	var sample: String = ""
	var wanted: Array[String] = ["Walk", "Sprint", "Jump_Start"]
	for library_name: StringName in player.get_animation_library_list():
		var library: AnimationLibrary = player.get_animation_library(library_name)
		for clip: StringName in library.get_animation_list():
			if not wanted.has(String(clip)):
				continue
			var animation: Animation = library.get_animation(clip)
			var bound: int = 0
			var total: int = animation.get_track_count()
			for track: int in total:
				var path: NodePath = animation.track_get_path(track)
				if _path_hits_a_bone(path, character_bones):
					bound += 1
			print("      clip '%s' on %-22s tracks=%d target_a_bone_of_this_rig=%d" % [
				clip, character_key, total, bound,
			])
			if sample == "" and total > 0:
				sample = str(animation.track_get_path(0))
	instance.free()
	if sample != "":
		print("      (sample track path: '%s')" % sample)


## True when any part of a track path names a bone of the rig. The glTF importer puts a bone's
## name in the path's *name* segments in some files and in its *subnames* in others -- the
## Medieval Village and Quaternius exports disagree -- so both are searched rather than
## assuming one layout and reporting a false zero.
func _path_hits_a_bone(path: NodePath, bones: PackedStringArray) -> bool:
	for segment: int in range(1, path.get_name_count()):
		if bones.has(String(path.get_name(segment))):
			return true
	for part: String in path.get_concatenated_subnames().split(":", false):
		if bones.has(part):
			return true
	return false


func _bone_names(packed: PackedScene) -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	if packed == null:
		return names
	var instance: Node = packed.instantiate()
	var skeleton: Skeleton3D = ModelLibrary.find_node_of_class(instance, "Skeleton3D") as Skeleton3D
	if skeleton != null:
		for index: int in skeleton.get_bone_count():
			names.append(skeleton.get_bone_name(index))
	instance.free()
	return names


func _clip_names(packed: PackedScene) -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	if packed == null:
		return names
	var instance: Node = packed.instantiate()
	var player: AnimationPlayer = ModelLibrary.find_node_of_class(instance, "AnimationPlayer") as AnimationPlayer
	if player != null:
		for library_name: StringName in player.get_animation_library_list():
			var library: AnimationLibrary = player.get_animation_library(library_name)
			for clip: StringName in library.get_animation_list():
				names.append("%s%s" % ["" if library_name == "" else "%s|" % library_name, clip])
	instance.free()
	return names
