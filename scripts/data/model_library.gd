class_name ModelLibrary
extends RefCounted
## Single access point for the imported 3D models in assets/models/.
##
## Mirrors ArtLibrary: every model is loaded in one obvious place, so a missing or
## renamed file fails here instead of silently producing an invisible character in
## whichever scene happened to load it first.
##
## Provenance, licence and the exact subset copied out of each download are recorded
## in docs/ASSET_INVENTORY.md. Everything listed here is CC0 1.0 (public domain) and
## was obtained from the authors' free tiers. No paid, Pro, Extra, Source or
## subscription-gated content is referenced, and the raw download archives are kept
## outside the repository so no third-party pack is redistributed wholesale.

## Characters used by the playable profiles, NPCs and review tools. Keys are stable
## identifiers used by scenes. Playability is decided by CharacterProfiles, not by the
## presence of a model here: Ranger and Mage are NPCs only.
const CHARACTERS: Dictionary = {
	"kaykit_ranger": preload("res://assets/models/characters/kaykit/Ranger.glb"),
	"kaykit_mage": preload("res://assets/models/characters/kaykit/Mage.glb"),
	"kenney_medium": preload("res://assets/models/characters/kenney/characterMedium.fbx"),
	"quaternius_superhero": preload("res://assets/models/characters/quaternius/Superhero_Male_FullBody.gltf"),
}

## Animation libraries per character, in load order. KayKit ships its animations as
## standalone scenes on the *same* 23-bone rig as its characters, so the tracks resolve
## against the character hierarchy with no retargeting step. Kenney likewise ships
## idle/run/jump as separate FBX files on the same rig as characterMedium.
const ANIMATION_SETS: Dictionary = {
	"kaykit_ranger": [
		preload("res://assets/models/animations/kaykit/Rig_Medium_General.glb"),
		preload("res://assets/models/animations/kaykit/Rig_Medium_MovementBasic.glb"),
	],
	"kaykit_mage": [
		preload("res://assets/models/animations/kaykit/Rig_Medium_General.glb"),
		preload("res://assets/models/animations/kaykit/Rig_Medium_MovementBasic.glb"),
	],
	"kenney_medium": [
		preload("res://assets/models/characters/kenney/idle.fbx"),
		preload("res://assets/models/characters/kenney/run.fbx"),
		preload("res://assets/models/characters/kenney/jump.fbx"),
	],
}

## Kenney's animated-character FBX ships without material assignments; the pack expects you
## to drop one of these skin textures onto the mesh. Without one the model renders as a
## plain white mannequin.
const SKINS: Dictionary = {
	"kenney_skater_male": preload("res://assets/models/characters/kenney/skaterMaleA.png"),
	"kenney_skater_female": preload("res://assets/models/characters/kenney/skaterFemaleA.png"),
	## Girl-only derivative of the CC0 Kenney female skin: the hair is recoloured to
	## match the separate 3D hair layer, and the painted lock that covered one eye is
	## removed so both eyes stay readable. The source SVG sits beside the PNG.
	"kenney_skater_girl": preload("res://assets/models/characters/kenney/skaterFemaleGirl.png"),
	## School Uniform V2, the two playable profiles' current look. Both are painted over
	## the *original* Kenney atlases (the originals stay in place and unchanged; the v1
	## prototype's byte-identical copies are kept under build/_inspect/school_uniform_v1/
	## for comparison). White polo with a shaded collar, placket, buttons and chest
	## pocket over navy shorts for the Boy, and a navy-trimmed collar with a bow over a
	## navy lower garment for the Girl. The school uniform is now the default look for
	## both; the earlier skins stay registered for anyone who wants to switch back.
	"kenney_school_boy_v2": preload("res://assets/models/characters/kenney/schoolBoyV2.png"),
	"kenney_school_girl_v2": preload("res://assets/models/characters/kenney/schoolGirlV2.png"),
	"kenney_cyborg_female": preload("res://assets/models/characters/kenney/cyborgFemaleA.png"),
	"kenney_criminal_male": preload("res://assets/models/characters/kenney/criminalMaleA.png"),
}

## Nature props used by the prototype village. Only the models actually placed are
## copied out of the 68-model free tier of the Stylized Nature MegaKit.
const NATURE: Dictionary = {
	"tree_common_1": preload("res://assets/models/nature/CommonTree_1.gltf"),
	"tree_common_3": preload("res://assets/models/nature/CommonTree_3.gltf"),
	"tree_pine_1": preload("res://assets/models/nature/Pine_1.gltf"),
	"tree_twisted_1": preload("res://assets/models/nature/TwistedTree_1.gltf"),
	"bush_common": preload("res://assets/models/nature/Bush_Common.gltf"),
	"bush_flowering": preload("res://assets/models/nature/Bush_Common_Flowers.gltf"),
	"fern": preload("res://assets/models/nature/Fern_1.gltf"),
	"flower_group": preload("res://assets/models/nature/Flower_4_Group.gltf"),
	"clover": preload("res://assets/models/nature/Clover_1.gltf"),
	"grass_short": preload("res://assets/models/nature/Grass_Common_Short.gltf"),
	"grass_tall": preload("res://assets/models/nature/Grass_Common_Tall.gltf"),
	"mushroom": preload("res://assets/models/nature/Mushroom_Common.gltf"),
	"plant": preload("res://assets/models/nature/Plant_1.gltf"),
	"rock_medium_1": preload("res://assets/models/nature/Rock_Medium_1.gltf"),
	"rock_medium_2": preload("res://assets/models/nature/Rock_Medium_2.gltf"),
	"pebble_round_1": preload("res://assets/models/nature/Pebble_Round_1.gltf"),
}

## Vinish jungle pack (CC BY 4.0, see docs/ASSET_INVENTORY.md section 12): the
## farm's coconut row, banana clusters and bamboo clumps. Kept OUT of `NATURE`
## on purpose: the village scatter picks from `NATURE.keys()` by seeded index,
## so adding keys there would reshuffle every scattered prop in the world.
## Leaf surfaces use alpha cut-outs, so these instances stay unbatched by design.
const FARM_IMPORTED: Dictionary = {
	"coconut_palm": preload("res://assets/models/nature/CoconutPalm_Vinish.glb"),
	"banana_plant": preload("res://assets/models/nature/BananaPlant_Vinish.glb"),
	"bamboo_clump": preload("res://assets/models/nature/BambooClump_Vinish.glb"),
	## Phase 2.7C integrations (Polyfork, CC BY 4.0 for the mesh files): the
	## taro plant and the crosshatched pineapple fruit. The Polyfork banana
	## and both pumpkin-vine candidates were prototyped and rejected in
	## favour of the Vinish banana and the custom squash build (inventory §13).
	"taro_plant": preload("res://assets/models/nature/TaroPlant_Polyfork.glb"),
	"pineapple": preload("res://assets/models/nature/Pineapple_Polyfork.glb"),
}

## Sprite-free nameplates for the review lineup.
const DISPLAY_NAMES: Dictionary = {
	"kaykit_ranger": "KayKit Adventurers\n(Ranger, CC0)",
	"kaykit_mage": "KayKit Adventurers\n(Mage, CC0)",
	"kenney_medium": "Kenney Animated Characters\n(characterMedium, CC0)",
	"quaternius_superhero": "Quaternius Universal Base Characters\n(Superhero M, CC0)",
}

## Modular Medieval Village pieces. This kit is a construction set on a fixed grid, not a
## set of finished buildings: a house is composed from floor + wall + corner + roof pieces.
## Only the pieces the prototype actually places are copied out of the 176-model free tier.
## `measure_village_kit.gd` prints each piece's bounds so placement uses real numbers
## rather than guessed ones.
## Per-scene caches. The village calls `bounds_of()` hundreds of times while assembling
## slab after slab, and it calls `material_for_texture()` for every patched gable. Both
## used to instantiate the whole imported scene on every call, walk it and free it again;
## on a phone that was a measurable share of the world's build time. Imported scenes are
## immutable at runtime, so the measured AABB and the source material are safe to reuse.
static var _bounds_cache: Dictionary = {}
static var _material_source_cache: Dictionary = {}

const VILLAGE: Dictionary = {
	"floor_wood_light": preload("res://assets/models/village/Floor_WoodLight.gltf"),
	"floor_wood_dark": preload("res://assets/models/village/Floor_WoodDark.gltf"),
	"wall_straight": preload("res://assets/models/village/Wall_Plaster_Straight.gltf"),
	"wall_straight_base": preload("res://assets/models/village/Wall_Plaster_Straight_Base.gltf"),
	"wall_door": preload("res://assets/models/village/Wall_Plaster_Door_Flat.gltf"),
	"wall_window": preload("res://assets/models/village/Wall_Plaster_Window_Wide_Flat.gltf"),
	"wall_woodgrid": preload("res://assets/models/village/Wall_Plaster_WoodGrid.gltf"),
	"corner_wood": preload("res://assets/models/village/Corner_Exterior_Wood.gltf"),
	"corner_brick": preload("res://assets/models/village/Corner_Exterior_Brick.gltf"),
	"roof_tiles_4x4": preload("res://assets/models/village/Roof_RoundTiles_4x4.gltf"),
	"roof_2x4": preload("res://assets/models/village/Roof_2x4_RoundTile.gltf"),
	"roof_front_supports": preload("res://assets/models/village/Roof_FrontSupports.gltf"),
	"roof_support": preload("res://assets/models/village/Roof_Support2.gltf"),
	"door_flat": preload("res://assets/models/village/Door_1_Flat.gltf"),
	"door_frame": preload("res://assets/models/village/DoorFrame_Flat_WoodDark.gltf"),
	"window_shutters": preload("res://assets/models/village/WindowShutters_Wide_Flat_Open.gltf"),
	"prop_wagon": preload("res://assets/models/village/Prop_Wagon.gltf"),
	"prop_crate": preload("res://assets/models/village/Prop_Crate.gltf"),
	"prop_fence": preload("res://assets/models/village/Prop_WoodenFence_Single.gltf"),
	"prop_fence_ext": preload("res://assets/models/village/Prop_WoodenFence_Extension1.gltf"),
	"prop_vine": preload("res://assets/models/village/Prop_Vine1.gltf"),
	"prop_chimney": preload("res://assets/models/village/Prop_Chimney.gltf"),
	"prop_brick": preload("res://assets/models/village/Prop_Brick1.gltf"),
	"prop_metal_fence": preload("res://assets/models/village/Prop_MetalFence_Simple.gltf"),
	"prop_support": preload("res://assets/models/village/Prop_Support.gltf"),
	"prop_border": preload("res://assets/models/village/Prop_ExteriorBorder_Straight1.gltf"),
	"prop_border_corner": preload("res://assets/models/village/Prop_ExteriorBorder_Corner.gltf"),
	"stairs_straight": preload("res://assets/models/village/Stairs_Exterior_Straight.gltf"),
	"overhang_long": preload("res://assets/models/village/Overhang_Plaster_Long.gltf"),
	"overhang_short": preload("res://assets/models/village/Overhang_Plaster_Short.gltf"),
	"floor_brick": preload("res://assets/models/village/Floor_UnevenBrick.gltf"),
	"shutters_closed": preload("res://assets/models/village/WindowShutters_Wide_Flat_Closed.gltf"),
	"roof_4x6": preload("res://assets/models/village/Roof_RoundTiles_4x6.gltf"),
	"roof_6x8": preload("res://assets/models/village/Roof_RoundTiles_6x8.gltf"),
}


static func character(key: String) -> PackedScene:
	if not CHARACTERS.has(key):
		push_error("ModelLibrary: unknown character key '%s'" % key)
		return null
	return CHARACTERS[key] as PackedScene


static func animation_sources(key: String) -> Array[PackedScene]:
	var out: Array[PackedScene] = []
	if not ANIMATION_SETS.has(key):
		return out
	for scene: PackedScene in ANIMATION_SETS[key]:
		out.append(scene)
	return out


static func skin(key: String) -> Texture2D:
	if not SKINS.has(key):
		push_error("ModelLibrary: unknown skin key '%s'" % key)
		return null
	return SKINS[key] as Texture2D


## Every node of the given class in the subtree, in depth-first order. Imported packs do not
## agree on node naming, so callers ask for a class rather than a NodePath.
static func collect_nodes_of_class(root: Node, type_name: String) -> Array[Node]:
	var found: Array[Node] = []
	if root.is_class(type_name):
		found.append(root)
	for child: Node in root.get_children():
		found.append_array(collect_nodes_of_class(child, type_name))
	return found


static func nature(key: String) -> PackedScene:
	if not NATURE.has(key):
		push_error("ModelLibrary: unknown nature key '%s'" % key)
		return null
	return NATURE[key] as PackedScene


## Farm-only imported models (see FARM_IMPORTED): deliberately not part of the
## scatter pool in `nature()`.
static func farm_imported(key: String) -> PackedScene:
	if not FARM_IMPORTED.has(key):
		push_error("ModelLibrary: unknown farm-imported key '%s'" % key)
		return null
	return FARM_IMPORTED[key] as PackedScene


static func piece_any(key: String) -> PackedScene:
	if VILLAGE.has(key):
		return VILLAGE[key] as PackedScene
	if NATURE.has(key):
		return NATURE[key] as PackedScene
	return null


## The raw piece dictionary lookup, for callers that need the AABB of a piece before placing it.
static func piece_bounds(key: String) -> AABB:
	var packed: PackedScene = piece_any(key)
	if packed == null:
		return AABB()
	return bounds_of(packed)


static func village(key: String) -> PackedScene:
	if not VILLAGE.has(key):
		push_error("ModelLibrary: unknown village key '%s'" % key)
		return null
	return VILLAGE[key] as PackedScene


## The material of the first surface whose albedo texture is the named file, duplicated so a
## caller can change it -- to render double-sided, say -- without editing the imported material
## that every other instance of the piece shares. Used where an in-engine piece has to sit
## flush against an imported one and has to match its plaster: picking that colour by eye is
## how a patch ends up a different shade of cream from the wall it is patching.
## Returns null (with a warning) when no surface of the piece uses that texture.
static func material_for_texture(packed: PackedScene, texture_file_name: String) -> StandardMaterial3D:
	if packed == null:
		push_warning("ModelLibrary: material_for_texture() got no scene.")
		return null
	var cache_key: String = "%d|%s" % [packed.get_instance_id(), texture_file_name]
	var found: StandardMaterial3D = null
	if _material_source_cache.has(cache_key):
		found = _material_source_cache[cache_key] as StandardMaterial3D
	else:
		var instance: Node = packed.instantiate()
		for node: Node in collect_nodes_of_class(instance, "MeshInstance3D"):
			var mesh: Mesh = (node as MeshInstance3D).mesh
			if mesh == null:
				continue
			for surface: int in mesh.get_surface_count():
				var standard: StandardMaterial3D = mesh.surface_get_material(surface) as StandardMaterial3D
				if standard == null or standard.albedo_texture == null:
					continue
				if standard.albedo_texture.resource_path.get_file() == texture_file_name:
					found = standard
					break
			if found != null:
				break
		instance.free()
		_material_source_cache[cache_key] = found
	# Always hand the caller its own copy: gable patches set cull_mode on the result, and a
	# shared copy would turn every other wall that samples the same plaster double-sided.
	var duplicate: StandardMaterial3D = null
	if found != null:
		duplicate = found.duplicate() as StandardMaterial3D
	if duplicate == null:
		push_warning("ModelLibrary: no surface uses the texture '%s'." % texture_file_name)
	return duplicate


## Local-space bounds of a whole packed scene, unions of every VisualInstance3D it contains.
## Used to place modular kit pieces on their real grid instead of guessing the tile size.
## Returns a zero-size AABB when the scene has no geometry.
static func bounds_of(packed: PackedScene) -> AABB:
	if packed == null:
		return AABB()
	if _bounds_cache.has(packed):
		return _bounds_cache[packed] as AABB
	var instance: Node = packed.instantiate()
	var total: AABB = AABB()
	var found: bool = false
	for node: Node in collect_nodes_of_class(instance, "VisualInstance3D"):
		var visual: VisualInstance3D = node as VisualInstance3D
		var local: AABB = visual.get_aabb()
		var to_root: Transform3D = transform_to(instance, visual)
		local = to_root * local
		total = local if not found else total.merge(local)
		found = true
	instance.free()
	_bounds_cache[packed] = total
	return total


## Vertical extent of a packed scene's skeleton joints, in the scene-root's space.
##
## Deliberately different from bounds_of(): an imported skinned mesh reports an inflated
## AABB, and Kenney's characterMedium returns 3.6 x 3.8 x 1.0 -- that is its T-pose arm
## span, not how tall the character stands. Joint positions are the honest measure, so the
## prototype's scale claims are checkable rather than eyeballed. Falls back to bounds_of()
## when the scene carries no skeleton.
static func skeleton_joint_bounds(packed: PackedScene) -> AABB:
	if packed == null:
		return AABB()
	var instance: Node = packed.instantiate()
	var skeleton: Skeleton3D = find_node_of_class(instance, "Skeleton3D") as Skeleton3D
	if skeleton == null:
		instance.free()
		return bounds_of(packed)
	var to_root: Transform3D = transform_to(instance, skeleton)
	var total: AABB = AABB()
	var found: bool = false
	for index: int in skeleton.get_bone_count():
		var joint: Vector3 = to_root * skeleton.get_bone_global_pose(index).origin
		var point: AABB = AABB(joint, Vector3.ZERO)
		total = point if not found else total.merge(point)
		found = true
	instance.free()
	return total


## Accumulated transform from `root` down to `node`, or identity when node is not a
## descendant. Imported packs nest their meshes under arbitrary parent nodes, so the
## local AABB alone is not enough to place a piece.
static func transform_to(root: Node, node: Node) -> Transform3D:
	var chain: Array[Node] = []
	var walker: Node = node
	while walker != null and walker != root:
		chain.append(walker)
		walker = walker.get_parent()
	if walker != root:
		return Transform3D()
	var result: Transform3D = Transform3D()
	for index: int in range(chain.size() - 1, -1, -1):
		var current: Node = chain[index]
		if current is Node3D:
			result *= (current as Node3D).transform
	return result


static func display_name(key: String) -> String:
	return String(DISPLAY_NAMES.get(key, key))


## Harvests every AnimationLibrary reachable from the given animation scenes into one
## merged library, so a caller can simply play("Walking_A") without caring which pack
## the clip came from. Returns an empty library when a scene has no AnimationPlayer.
##
## The packs are authored so that a clip's tracks are written relative to the *animation
## file's* scene root, e.g. "Rig_Medium/Skeleton3D:hips". The character file has its own
## root name, so those paths would never bind. `skeleton_name` lets us trim each track
## back to "<skeleton>/<bone>" so the clip can be replayed against any character that
## exposes the same rig. No BoneMap or humanoid retargeting is involved: KayKit's
## characters and clips already share a 23-bone rig, and Kenney's share a 58-bone rig.
static func merged_animation_library(key: String, skeleton_name: String) -> AnimationLibrary:
	var merged: AnimationLibrary = AnimationLibrary.new()
	for source: PackedScene in animation_sources(key):
		var instance: Node = source.instantiate()
		var player: AnimationPlayer = _find_animation_player(instance)
		if player != null:
			for library_name: StringName in player.get_animation_library_list():
				var library: AnimationLibrary = player.get_animation_library(library_name)
				for clip: StringName in library.get_animation_list():
					if merged.has_animation(clip):
						continue
					var original: Animation = library.get_animation(clip)
					var copy: Animation = original.duplicate(true) as Animation
					_rebase_animation(copy, skeleton_name)
					merged.add_animation(clip, copy)
		instance.free()
	return merged


## Rewrites every track path so it starts at the skeleton node. Deep-duplicated first, so
## the imported resource that Godot caches for the whole run is never mutated in place.
static func _rebase_animation(animation: Animation, skeleton_name: String) -> void:
	for track_index: int in animation.get_track_count():
		var path: NodePath = animation.track_get_path(track_index)
		var name_count: int = path.get_name_count()
		var keep_from: int = -1
		for index: int in name_count:
			if String(path.get_name(index)) == skeleton_name:
				keep_from = index
				break
		if keep_from <= 0:
			continue
		var rebuilt: String = ""
		for index: int in range(keep_from, name_count):
			if rebuilt != "":
				rebuilt += "/"
			rebuilt += String(path.get_name(index))
		var subnames: String = path.get_concatenated_subnames()
		if subnames != "":
			rebuilt = "%s:%s" % [rebuilt, subnames]
		animation.track_set_path(track_index, NodePath(rebuilt))


## Depth-first search for the first node of the given class. Used instead of an
## exported NodePath because the internal hierarchy of imported glTF/FBX files is not
## ours to depend on.
static func find_node_of_class(root: Node, type_name: String) -> Node:
	if root.is_class(type_name):
		return root
	for child: Node in root.get_children():
		var found: Node = find_node_of_class(child, type_name)
		if found != null:
			return found
	return null


static func _find_animation_player(root: Node) -> AnimationPlayer:
	return find_node_of_class(root, "AnimationPlayer") as AnimationPlayer
