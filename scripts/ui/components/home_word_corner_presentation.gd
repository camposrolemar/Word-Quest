class_name HomeWordCornerPresentation
extends Control
## Live 3D HOME presentation backdrop for the Session 1 HOME / LEARN screen.
##
## Builds, once per host screen, a persistent presentation world in a dedicated
## SubViewport: the ACTUAL production Filipino HOME (FilipinoHouse.build with a
## null body -- zero colliders, pure scenery) plus the production Player3D rig
## for the learner's SELECTED character (GameState.character_id, resolved by
## VillageWorld.configure_avatar exactly like the village spawn) and a blue
## school backpack prop, lit like the village home (shadowless sun/fill + a
## warm interior omni), behind a stable presentation camera.
## The host adds this node first (behind its 2D page) and calls build() once;
## rebuilds/resizes of the 2D page never touch this component, so the room is
## built a single time per screen instance (same contract as Gym3DPresentation).

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const FilipinoHouseBuilder = preload("res://scripts/gameplay/building/filipino_house.gd")
const CharacterBackpackScene: PackedScene = preload("res://scenes/gameplay/player/CharacterBackpack.tscn")

## Production HOME placement. FilipinoHouse interior furniture is authored at
## absolute village coordinates, so the build centre must stay (9, 0, 4) with
## door offset -1.0 (doorway axis x = 8.0) -- any other centre would strand the
## furniture at the village house while the shell moved.
const HOME_CENTRE: Vector3 = Vector3(9.0, 0.0, 4.0)
const HOME_FLOOR_Y: float = 0.20
## Presentation camera in the south-east of the sala at eye level, looking
## west-north-west: the sofa front sits left of centre, the coffee table and
## rug lead into it, the TV wall is right of centre and the kitchen corner is
## far enough away to stay out of frame. Standing here instead of in the NE
## corner keeps the near back wall and kitchen counter out of the right edge
## (they used to fill the frame at ~2-3 m), so nothing oversized sits in the
## foreground. The slight downward pitch puts the room floor in the lower band
## while the guide's head stays in the upper band.
const CAMERA_POS: Vector3 = Vector3(11.9, 1.70, 5.45)
const CAMERA_LOOK: Vector3 = Vector3(5.9, 0.55, 3.85)
const CAMERA_HFOV: float = 76.0
## Selected-character guide further back in the sala, left of frame beside the
## entrance wall, feet on the sala floor (origin = feet), turned to face the
## camera so they read as a welcoming classroom companion rather than a
## foreground figure. At (7.30, 6.35) the guide is ~4.9 m from the camera and
## occupies roughly 44% of the frame height at 16:9 (was ~64% at the old
## foreground spot), with crown/feet inside the guide rail.
const GUIDE_POS: Vector3 = Vector3(7.30, HOME_FLOOR_Y, 6.35)
const GUIDE_YAW: float = 1.76
## Blue backpack upright on the floor south-east of the guide (camera side), so it
## is visible beside them instead of hidden directly behind them along the view axis.
## Base rests on the floor: y - BAG_SCALE * backpack height = HOME_FLOOR_Y.
const BAG_POS: Vector3 = Vector3(7.98, 0.506, 6.78)
const BAG_YAW: float = -0.863
const BAG_SCALE: float = 45.0

var backdrop_container: SubViewportContainer = null
var backdrop_viewport: SubViewport = null
var home_root: Node3D = null
var guide_avatar: Player3D = null
## Opt-in LEARN-only classroom dressing (modern bookshelf): the LEARN host sets
## this before build(); Explore/Simulate/Play hosts leave it false so their
## shared presentation copy is unchanged.
var classroom_dressing: bool = false
## Opt-in for static-background hosts (Daily Word Warm-Up): skip the guide avatar
## build entirely and let the host park the viewport after its first frames.
## Defaults preserve every existing host bit-for-bit.
var guide_enabled: bool = true
var static_background: bool = false
var _camera: Camera3D = null
var _built: bool = false


## Builds the presentation world inside this node. Call once, right after the
## host adds this node (first child, behind the page), before the first rebuild.
func build() -> void:
	if _built:
		return
	_built = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(self)

	backdrop_container = SubViewportContainer.new()
	backdrop_container.name = "RoomBackdrop"
	backdrop_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop_container.stretch = true
	UIKit.full_rect(backdrop_container)
	add_child(backdrop_container)

	backdrop_viewport = SubViewport.new()
	backdrop_viewport.name = "RoomBackdropViewport"
	backdrop_viewport.own_world_3d = true
	backdrop_viewport.handle_input_locally = false
	backdrop_viewport.transparent_bg = false
	backdrop_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if OS.has_feature("mobile"):
		backdrop_viewport.scaling_3d_scale = 0.85
	backdrop_viewport.size = Vector2i(1280, 720)
	backdrop_container.add_child(backdrop_viewport)

	# Village-parity environment (approved P0): same Sky background, sky ambient
	# and Filmic tonemap as VillageWorld.tscn so the room does not pop between
	# the village walk-up and this presentation. Fill/interior/face lights below
	# remain presentation-only staging and are re-tuned by capture, not by preset.
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = ProceduralSkyMaterial.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.name = "HomeWorldEnvironment"
	world_env.environment = env
	backdrop_viewport.add_child(world_env)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.name = "HomeSun"
	sun.rotation_degrees = Vector3(-52.0, -38.0, 0.0)
	sun.light_color = Color(1.0, 0.93, 0.80)
	sun.light_energy = 0.78
	sun.shadow_enabled = false
	backdrop_viewport.add_child(sun)

	var fill: DirectionalLight3D = DirectionalLight3D.new()
	fill.name = "HomeFill"
	fill.rotation_degrees = Vector3(-18.0, 140.0, 0.0)
	fill.light_energy = 0.22
	fill.light_color = Color(0.96, 0.91, 0.83)
	fill.shadow_enabled = false
	backdrop_viewport.add_child(fill)

	home_root = Node3D.new()
	home_root.name = "HomeRoot"
	backdrop_viewport.add_child(home_root)

	# The actual production HOME, scenery only (null body: no colliders).
	FilipinoHouseBuilder.build(home_root, null, HOME_CENTRE, -1.0)
	_prune_exterior(home_root)
	_presentable_door(home_root)
	_dress_interior(home_root)
	if classroom_dressing:
		_add_classroom_shelf(home_root)
	for node: Node in home_root.find_children("*", "GeometryInstance3D", true, false):
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	WorldBuildingKit.interior_light(home_root, Vector3(7.8, 2.5, 4.4), 1.2, 7.0)

	_camera = Camera3D.new()
	_camera.name = "HomeCamera"
	_camera.keep_aspect = Camera3D.KEEP_WIDTH
	_camera.fov = CAMERA_HFOV
	_camera.near = 0.15
	_camera.far = 80.0
	_camera.look_at_from_position(CAMERA_POS, CAMERA_LOOK, Vector3.UP)
	_camera.current = true
	backdrop_viewport.add_child(_camera)

	if guide_enabled:
		guide_avatar = _create_guide(home_root, GameState.character_id)
	_add_blue_backpack(home_root)
	if guide_avatar != null:
		_add_face_light(home_root)
	if not backdrop_container.resized.is_connected(_sync_camera):
		backdrop_container.resized.connect(_sync_camera)
	_sync_camera.call_deferred()


## Removes everything the interior framing must not carry: the yard, the
## clothesline sway rig, camera occluder bodies (and their group entries) and
## the village camera interior zone. The zone joins the village camera's
## group scan at the same world coordinates as the real HOME, so a copy left
## alive could hijack the live village camera.
func _prune_exterior(root: Node3D) -> void:
	var yard_prefixes: Array[String] = [
		"YardPathStone", "WaterDrum", "Clothesline", "Sampayan", "Garden",
		"Vegetable", "Slipper", "Broom", "YardFence",
		# Dining set: at ~3 m from the NE presentation camera it renders as an
		# oversized foreground desk in every host. Pruned from this copy only;
		# the village house keeps its real dining room.
		"DiningTableTop", "DiningTableLeg", "ChairSeat", "ChairBack", "ChairLeg",
		"TableRunner", "Centerpiece", "DiningPlate", "DiningGlass",
		"DiningCabinet", "CabinetShelf", "CabinetDecor",
		# Veranda posts/balusters read as stray sticks in the foreground
		# margins (especially portrait); deck/canopy/bench stay for depth.
		"VerandaPost", "VerandaBackPost", "VerandaBaluster",
	]
	var to_free: Array[Node] = []
	for child: Node in root.get_children():
		var node_name: String = child.name
		var prune: bool = node_name == "HomeInteriorZone" or node_name.ends_with("_OccluderBody")
		if not prune:
			for prefix: String in yard_prefixes:
				if node_name.begins_with(prefix):
					prune = true
					break
		if not prune and child is Node3D and not (child is GeometryInstance3D):
			# ModelLibrary yard plants (scene-root Node3Ds): anything standing
			# well outside the house footprint is yard dressing, not interior.
			var p: Vector3 = (child as Node3D).position
			if p.z > 7.6 or p.z < 0.4 or p.x < 4.4 or p.x > 13.6:
				prune = true
		if not prune and node_name.begins_with("@") and child is Node3D:
			# Duplicate-named nodes (fence/veranda posts, bamboo slats) are
			# auto-renamed @MeshInstance3D@N by the engine, so name prefixes
			# miss them. Anything unnamed standing outside the house shell
			# is exterior dressing; named shell/roof/foundation nodes keep
			# their authored names and are never touched by this rule.
			var up: Vector3 = (child as Node3D).position
			if up.x < 4.9 or up.x > 13.1 or up.z > 7.15 or up.z < 0.85:
				prune = true
			# Dining legs/settings are also duplicate-named (@) and sit INSIDE
			# the footprint, so the rect above keeps them as floating posts
			# once the named tabletop is pruned. The dining rectangle in the
			# NE room contains nothing else unnamed (kitchen is at z<2.5).
			if up.x >= 9.4 and up.x <= 12.1 and up.z >= 2.5 and up.z <= 4.5:
				prune = true
		if prune:
			to_free.append(child)
	for node: Node in to_free:
		root.remove_child(node)
		node.queue_free()
	# Occluder meshes registered themselves with the village follow camera.
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		if node.is_in_group("camera_occluders"):
			node.remove_from_group("camera_occluders")


## The production door leaf rests flat against the exterior wall (village
## walkthrough settings). For the interior presentation, swing this copy's
## hinge nearly closed so the wooden door panel reads in the south wall.
func _presentable_door(root: Node3D) -> void:
	var hinge: Node3D = root.get_node_or_null("HomeDoorHinge") as Node3D
	if hinge != null:
		hinge.rotation.y = PI * 0.12


## Presentation-copy dressing so the sala reads like the reference living room.
## Every tweak assigns a NEW material to this copy only (the production palette
## materials are shared statics -- mutating them would bleed into the village).
func _dress_interior(root: Node3D) -> void:
	var green_fabric: StandardMaterial3D = _copy_mat(Color(0.34, 0.52, 0.30))
	var cushion_green: StandardMaterial3D = _copy_mat(Color(0.28, 0.60, 0.26))
	var cushion_rust: StandardMaterial3D = _copy_mat(Color(0.88, 0.47, 0.24))
	var curtain_mat: StandardMaterial3D = _copy_mat(Color(0.96, 0.68, 0.54))
	var leaf_mat: StandardMaterial3D = _copy_mat(Color(0.24, 0.54, 0.20))
	var roof_mat: StandardMaterial3D = _copy_mat(Color(0.90, 0.82, 0.64))
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node as MeshInstance3D
		match str(mi.name):
			"SofaSeat", "SofaBack":
				mi.material_override = green_fabric
			"SofaCushion":
				mi.material_override = cushion_green
			"SofaCushionMid":
				mi.material_override = cushion_rust
			"WindowCurtain":
				mi.material_override = curtain_mat
			"SalaPlantLeaf", "ShelfPlant", "TVDecorPlant":
				mi.material_override = leaf_mat
			"RoofNorthSlope", "RoofSouthSlope":
				# Warm ceiling tint: the visible roof underside band then reads
				# as a ceiling instead of grey corrugated roofing.
				mi.material_override = roof_mat
	# The authored wall clock disc lies horizontal (cylinder axis is Y); tip this
	# copy upright so its face and the authored hands read on the north wall.
	var clock: Node3D = root.get_node_or_null("WallClock") as Node3D
	if clock != null:
		clock.rotation.x = PI * 0.5
	# Bring the middle production picture frame onto the west wall above the
	# sofa back (its authored east-wall spots sit behind this camera). The
	# frame/inner are the existing production nodes, repositioned in this copy
	# only; the inner gets a warm matted-print tint (no family-photo texture
	# exists in the project to apply honestly).
	var frame: Node3D = root.get_node_or_null("PictureFrame1") as Node3D
	var inner: MeshInstance3D = root.get_node_or_null("PictureInner1") as MeshInstance3D
	if frame != null:
		frame.rotation.y = PI * 0.5
		frame.position = Vector3(9.12, 1.98, 6.86)
	if inner != null:
		inner.rotation.y = PI * 0.5
		inner.position = Vector3(9.12, 1.98, 6.84)
		inner.material_override = _copy_mat(Color(0.55, 0.70, 0.82))


## LEARN-only modern classroom dressing on this presentation copy: a painted
## teal/white bookshelf with colourful book spines and a small globe, against
## the west wall north section (same proven placement as the PLAY sibling's
## shelf). Every shelf box merges into ONE vertex-coloured mesh (one draw
## total, not one per book); the globe is a second draw. castShadow off.
func _add_classroom_shelf(root: Node3D) -> void:
	var shelf: Node3D = Node3D.new()
	shelf.name = "ClassroomShelf"
	root.add_child(shelf)
	var frame_col: Color = Color(0.16, 0.55, 0.58)
	var board_col: Color = Color(0.97, 0.95, 0.88)
	var floor_y: float = HOME_FLOOR_Y
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_shelf_box(st, Vector3(5.28, floor_y + 0.78, 2.55), Vector3(0.04, 1.56, 1.32), frame_col)
	for side_z: float in [1.94, 3.16]:
		_shelf_box(st, Vector3(5.44, floor_y + 0.78, side_z), Vector3(0.34, 1.56, 0.05), frame_col)
	var shelf_tops: Array[float] = [floor_y + 0.04, floor_y + 0.52, floor_y + 1.00, floor_y + 1.52]
	for top_y: float in shelf_tops:
		_shelf_box(st, Vector3(5.44, top_y - 0.02, 2.55), Vector3(0.30, 0.04, 1.26), board_col)
	var book_colours: Array[Color] = [
		Color(0.92, 0.42, 0.36), Color(0.25, 0.48, 0.78), Color(0.30, 0.62, 0.34),
		Color(0.98, 0.75, 0.25), Color(0.88, 0.47, 0.24), Color(0.30, 0.64, 0.66),
		Color(0.85, 0.45, 0.65),
	]
	var book_index: int = 0
	for row: int in [1, 2, 3]:
		var base_y: float = shelf_tops[row]
		var z: float = 2.02
		while z < 3.02:
			var h: float = 0.30 + 0.03 * float((book_index * 7) % 3)
			var colour: Color = book_colours[book_index % book_colours.size()]
			_shelf_box(st, Vector3(5.43, base_y + h * 0.5, z), Vector3(0.19, h, 0.045), colour)
			z += 0.058
			book_index += 1
	_shelf_box(st, Vector3(5.43, floor_y + 1.52 + 0.02, 2.85), Vector3(0.16, 0.04, 0.16), frame_col)
	var shelf_mi: MeshInstance3D = MeshInstance3D.new()
	shelf_mi.name = "ClassroomShelfMesh"
	shelf_mi.mesh = st.commit()
	var shelf_mat: StandardMaterial3D = StandardMaterial3D.new()
	shelf_mat.vertex_color_use_as_albedo = true
	shelf_mat.roughness = 0.9
	shelf_mat.metallic = 0.0
	shelf_mi.material_override = shelf_mat
	shelf_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shelf.add_child(shelf_mi)
	var globe: MeshInstance3D = MeshInstance3D.new()
	globe.name = "ClassroomGlobe"
	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 0.16
	sphere.height = 0.32
	sphere.radial_segments = 16
	sphere.rings = 12
	globe.mesh = sphere
	globe.material_override = WorldBuildingKit.flat_material(Color(0.35, 0.65, 0.90))
	globe.position = Vector3(5.43, floor_y + 1.52 + 0.20, 2.85)
	globe.rotation.z = 0.35
	globe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shelf.add_child(globe)


## Appends one flat-shaded, vertex-coloured box (12 triangles) to `st`.
func _shelf_box(st: SurfaceTool, pos: Vector3, size: Vector3, colour: Color) -> void:
	var h: Vector3 = size * 0.5
	var faces: Array = [
		[Vector3(1, 0, 0), Vector3(h.x, -h.y, -h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(h.x, h.y, -h.z)],
		[Vector3(-1, 0, 0), Vector3(-h.x, -h.y, h.z), Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, h.y, -h.z), Vector3(-h.x, h.y, h.z)],
		[Vector3(0, 1, 0), Vector3(-h.x, h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)],
		[Vector3(0, -1, 0), Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, -h.y, -h.z), Vector3(-h.x, -h.y, -h.z)],
		[Vector3(0, 0, 1), Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)],
		[Vector3(0, 0, -1), Vector3(h.x, -h.y, -h.z), Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, h.y, -h.z), Vector3(h.x, h.y, -h.z)],
	]
	for face: Array in faces:
		var n: Vector3 = face[0] as Vector3
		var verts: Array[Vector3] = [
			pos + (face[1] as Vector3), pos + (face[2] as Vector3),
			pos + (face[3] as Vector3), pos + (face[4] as Vector3),
		]
		for v: Vector3 in [verts[0], verts[1], verts[2], verts[0], verts[2], verts[3]]:
			st.set_color(colour)
			st.set_normal(n)
			st.add_vertex(v)


func _copy_mat(colour: Color) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.roughness = 0.9
	return mat


## Keeps the vertical field of view capped (~56 deg) in narrow aspects so the
## 4:3 window does not pull the roof slope and dining set into frame, and pans
## slightly toward the guide. Camera pose/fov only -- the room is built once.
func _sync_camera() -> void:
	if _camera == null or backdrop_container == null:
		return
	var csize: Vector2 = backdrop_container.size
	if csize.x < 2.0 or csize.y < 2.0:
		return
	var aspect: float = csize.x / csize.y
	var capped_hfov: float = 2.0 * rad_to_deg(atan(tan(deg_to_rad(28.0)) * aspect))
	_camera.fov = minf(CAMERA_HFOV, capped_hfov)
	_camera.look_at_from_position(CAMERA_POS, CAMERA_LOOK, Vector3.UP)
	var pan: float = clampf((1.45 - aspect) / 0.12, 0.0, 1.0)
	if pan > 0.001:
		_camera.rotate_y(0.17 * pan)
	# Static hosts park the viewport between resizes; ask for exactly one render
	# with the new framing instead of resuming continuous updates.
	if static_background and backdrop_viewport != null:
		backdrop_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


## One production Player3D rig for the learner's selected character in
## presentation mode: configure BEFORE tree entry (exports are consumed in
## _ready), gameplay/physics disabled, looping idle after entry. The id comes
## from GameState.character_id; VillageWorld.configure_avatar resolves empty,
## legacy or unknown ids through CharacterProfiles (fallback boy), so a boy
## profile shows the boy and a girl profile shows the girl. Feet at the
## avatar origin (y = floor top).
func _create_guide(parent: Node3D, character_id: String) -> Player3D:
	var avatar: Player3D = Player3D.new()
	avatar.name = "WordCornerGuide"
	VillageWorld.configure_avatar(avatar, character_id)
	avatar.wear_sombrero = false
	avatar.wear_backpack = false
	avatar.control_enabled = false
	avatar.face_movement = false
	avatar.simulate_physics = false
	avatar.analyze_gait = false
	parent.add_child(avatar)
	avatar.position = GUIDE_POS
	avatar.rotation.y = GUIDE_YAW
	_add_contact_shadow(avatar)
	if avatar.has_method("play_idle"):
		avatar.play_idle()
		# First-build guard (mirrors CharacterSelect): walk synthesis poses foot
		# controls Idle does not drive; reset this instance's poses so a direct
		# launch cannot leave the guide frozen mid-step. Instance-only. Play the
		# idle clip directly: Player3D._try_play() no-ops when its tracked clip
		# is unchanged, which after stop() would leave the player stopped.
		var anim_player: AnimationPlayer = avatar.get_node_or_null(
			"Model/PrototypeAnimPlayer") as AnimationPlayer
		if anim_player != null:
			anim_player.stop()
			var skeletons: Array[Node] = avatar.find_children(
				"*", "Skeleton3D", true, false)
			if not skeletons.is_empty():
				(skeletons[0] as Skeleton3D).reset_bone_poses()
			var library: AnimationLibrary = anim_player.get_animation_library("")
			if library != null:
				for clip_id: String in library.get_animation_list():
					var short: String = clip_id.substr(clip_id.rfind("|") + 1)
					if short == "Idle":
						anim_player.play(clip_id)
						anim_player.seek(0.0, true)
						break
	return avatar


func _add_contact_shadow(avatar: Player3D) -> void:
	var disc: MeshInstance3D = MeshInstance3D.new()
	disc.name = "ContactShadow"
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = 0.36
	mesh.bottom_radius = 0.36
	mesh.height = 0.02
	mesh.radial_segments = 24
	disc.mesh = mesh
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.07, 0.03, 0.26)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc.material_override = mat
	disc.position = Vector3(0.0, 0.03, 0.0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	avatar.add_child(disc)


## The production CharacterBackpack (authored in UpperChest-bone units, so it
## is scaled 45x into room metres), blue way, pocket facing the camera, with a
## gold star applique on the pocket like the reference school bag.
func _add_blue_backpack(parent: Node3D) -> Node3D:
	var bag: Node3D = CharacterBackpackScene.instantiate() as Node3D
	bag.name = "BlueSchoolBag"
	bag.set("pack_color", Color(0.12, 0.36, 0.72))
	bag.set("accent_color", Color(0.09, 0.26, 0.56))
	bag.set("strap_color", Color(0.10, 0.30, 0.62))
	bag.set("metal_color", Color(0.95, 0.76, 0.28))
	parent.add_child(bag)
	bag.scale = Vector3.ONE * BAG_SCALE
	bag.position = BAG_POS
	bag.rotation.y = BAG_YAW
	_add_bag_star(bag)
	return bag


func _add_bag_star(bag: Node3D) -> void:
	var star: MeshInstance3D = MeshInstance3D.new()
	star.name = "BagStar"
	star.mesh = _star_mesh(0.0021)
	# flat_material() returns a cached SHARED material -- duplicate before mutating
	# so the kit singleton (and every other user of it) is never altered.
	var mat: StandardMaterial3D = (
		WorldBuildingKit.flat_material(Color(0.98, 0.78, 0.22)) as StandardMaterial3D
	).duplicate() as StandardMaterial3D
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	star.material_override = mat
	# On the pocket face (-Z local), centred on the pocket, just proud of it.
	star.position = Vector3(0.0, -0.0043, -0.00685)
	star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bag.add_child(star)


## Flat five-point star in the XY plane (front face -Z), radius in bag units.
func _star_mesh(radius: float) -> ArrayMesh:
	var points: Array[Vector2] = []
	for index: int in 10:
		var angle: float = -PI * 0.5 + float(index) * PI / 5.0
		var r: float = radius if index % 2 == 0 else radius * 0.47
		points.append(Vector2(cos(angle), sin(angle)) * r)
	var verts: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var centre: Vector3 = Vector3.ZERO
	for index: int in 10:
		var a: Vector2 = points[index]
		var b: Vector2 = points[(index + 1) % 10]
		verts.append(centre)
		verts.append(Vector3(b.x, b.y, 0.0))
		verts.append(Vector3(a.x, a.y, 0.0))
		for _v: int in 3:
			normals.append(Vector3(0.0, 0.0, -1.0))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _add_face_light(parent: Node3D) -> void:
	var light: OmniLight3D = OmniLight3D.new()
	light.name = "GuideFaceLight"
	# On the camera side of the guide (they face the presentation camera), a
	# little above head height, so the face stays lit without flattening the room.
	light.position = GUIDE_POS + Vector3(2.1, 2.2, -0.6)
	light.light_color = Color(1.0, 0.90, 0.72)
	light.light_energy = 0.55
	light.omni_range = 3.5
	light.shadow_enabled = false
	parent.add_child(light)
