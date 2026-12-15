class_name Libuacan3DPresentation
extends Control
## Shared 3D Libuacan Cold Spring presentation backdrop for the Session 7 LEARN screen.
##
## Builds, once per host screen, a persistent presentation world in a dedicated
## SubViewport behind the 2D interface: the production cold-spring elements (the
## actual spring-water shader disc over a turquoise basin, a ring of production
## ModelLibrary rocks and pebbles, coconut palms and trees, wooden cottages, a
## stone stepping path, a wooden fence and the LIBUACAN COLD SPRING sign) plus the
## learner's real Player3D rig, standing in the GuideFlank reserve beside the word
## cards. The host adds this node first (behind its page), calls build(), pushes
## guide visibility with set_avatar_visible(), and calls sync_backdrop() deferred
## after every rebuild/resize; the component also self-syncs on its container's
## resized signal. Nothing here touches the production VillageWorld nodes.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const SPRING_WATER_SHADER: Shader = preload("res://resources/water/spring_water.gdshader")

## Presentation camera: horizontal FOV (KEEP_WIDTH keeps the spring/character
## horizontal framing aspect-invariant; the guide is re-grounded per aspect).
const SPRING_CAMERA_HFOV: float = 72.0
const AVATAR_Z: float = 3.40
const AVATAR_Y: float = 0.02

var _container: SubViewportContainer = null
var _viewport: SubViewport = null
var _camera: Camera3D = null
var _guide_avatar: Player3D = null
var _face_light: OmniLight3D = null
var _avatar_visible: bool = false

## Builds the presentation world inside this node. Call once, right after the
## host adds this node (first child, behind the page), before the first rebuild.
func build() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(self)

	_container = SubViewportContainer.new()
	_container.name = "LibuacanBackdrop"
	_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_container.stretch = true
	UIKit.full_rect(_container)
	add_child(_container)

	_viewport = SubViewport.new()
	_viewport.name = "LibuacanBackdropViewport"
	_viewport.own_world_3d = true
	_viewport.handle_input_locally = false
	_viewport.transparent_bg = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if OS.has_feature("mobile"):
		_viewport.scaling_3d_scale = 0.85
	_viewport.size = Vector2i(1280, 720)
	_container.add_child(_viewport)

	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.82, 0.98)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.92, 0.98)
	env.ambient_light_energy = 0.85
	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.name = "LibuacanWorldEnvironment"
	world_env.environment = env
	_viewport.add_child(world_env)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.name = "LibuacanSun"
	sun.rotation_degrees = Vector3(-52.0, -38.0, 0.0)
	sun.light_energy = 0.85
	sun.shadow_enabled = false
	_viewport.add_child(sun)

	var fill: DirectionalLight3D = DirectionalLight3D.new()
	fill.name = "LibuacanFill"
	fill.rotation_degrees = Vector3(-18.0, 140.0, 0.0)
	fill.light_energy = 0.32
	fill.light_color = Color(0.88, 0.95, 1.0)
	fill.shadow_enabled = false
	_viewport.add_child(fill)

	var root: Node3D = Node3D.new()
	root.name = "ColdSpring"
	_viewport.add_child(root)
	_build_cold_spring(root)

	_camera = Camera3D.new()
	_camera.name = "LibuacanCamera"
	_camera.keep_aspect = Camera3D.KEEP_WIDTH
	_camera.fov = SPRING_CAMERA_HFOV
	_camera.near = 0.2
	_camera.far = 90.0
	_camera.look_at_from_position(Vector3(0.0, 3.10, 10.50), Vector3(0.40, 1.05, -2.0), Vector3.UP)
	_camera.current = true
	_viewport.add_child(_camera)

	var character_id: String = str(GameState.character_id).strip_edges().to_lower()
	if character_id.is_empty():
		character_id = "girl"
	_guide_avatar = _create_avatar(root, "GuideAvatar", character_id,
		Vector3(-3.05, AVATAR_Y, AVATAR_Z), 0.35)

	_face_light = OmniLight3D.new()
	_face_light.name = "GuideFaceLight"
	_face_light.position = Vector3(-3.0, 2.2, AVATAR_Z + 1.6)
	_face_light.light_color = Color(1.0, 0.90, 0.72)
	_face_light.light_energy = 0.55
	_face_light.omni_range = 6.0
	_face_light.shadow_enabled = false
	root.add_child(_face_light)

	var scrim: ColorRect = ColorRect.new()
	scrim.name = "LibuacanScrim"
	scrim.color = Color(0.05, 0.14, 0.12, 0.10)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(scrim)
	add_child(scrim)

	if not _container.resized.is_connected(sync_backdrop):
		_container.resized.connect(sync_backdrop)
	_apply_avatar_visibility()


## The spring vignette, assembled from the production assets the village uses:
## the spring-water shader, ModelLibrary nature packs, and flat low-poly Cartoon 3D
## timberwork matching the village cottages. Presentation only: no colliders.
func _build_cold_spring(root: Node3D) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20261210

	_add_slab(root, "GroundApron", Vector3(64.0, 0.1, 64.0), Vector3(0.0, -0.06, -4.0),
		Color(0.45, 0.64, 0.33))

	# Distant mountains on the horizon, like the village backdrop.
	_add_mountain(root, "MountainWest", Vector3(-9.0, 0.0, -20.0), 6.0, 5.0,
		Color(0.30, 0.52, 0.42))
	_add_mountain(root, "MountainCentre", Vector3(0.0, 0.0, -23.0), 8.0, 6.5,
		Color(0.36, 0.58, 0.46))
	_add_mountain(root, "MountainEast", Vector3(9.5, 0.0, -19.0), 5.5, 4.4,
		Color(0.28, 0.50, 0.44))

	# Sandy shore, turquoise basin and the production spring-water surface.
	# Foreground-right of the camera axis, so the turquoise water and its rock
	# ring stay visible around the learning board (bottom/right margins).
	var centre: Vector3 = Vector3(4.0, 0.0, 2.6)
	_add_disc(root, "SpringShore", centre + Vector3(0.0, 0.015, 0.0), 5.3, 0.07,
		Color(0.82, 0.74, 0.54))
	_add_disc(root, "SpringPool", centre + Vector3(0.0, 0.045, 0.0), 4.1, 0.09,
		Color(0.16, 0.55, 0.58))
	var water: MeshInstance3D = MeshInstance3D.new()
	water.name = "SpringWater"
	var water_mesh: CylinderMesh = CylinderMesh.new()
	water_mesh.top_radius = 3.95
	water_mesh.bottom_radius = 3.95
	water_mesh.height = 0.05
	water_mesh.radial_segments = 48
	water_mesh.rings = 1
	water.mesh = water_mesh
	var water_material: ShaderMaterial = ShaderMaterial.new()
	water_material.shader = SPRING_WATER_SHADER
	water_material.set_shader_parameter("pool_radius", 4.0)
	water.material_override = water_material
	water.position = centre + Vector3(0.0, 0.095, 0.0)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(water)

	# A ring of production rocks and pebbles around the basin, like the village pool.
	for i: int in 14:
		var angle: float = float(i) * TAU / 14.0 + rng.randf_range(-0.08, 0.08)
		var dist: float = rng.randf_range(4.05, 4.45)
		var rock: Node3D = ModelLibrary.nature("rock_medium_2").instantiate() as Node3D
		if rock == null:
			continue
		rock.name = "SpringRock%d" % i
		rock.position = centre + Vector3(sin(angle) * dist, 0.06, cos(angle) * dist)
		rock.rotation.y = rng.randf_range(0.0, TAU)
		rock.scale = Vector3.ONE * rng.randf_range(0.30, 0.48)
		rock.scale.y *= 0.7
		root.add_child(rock)
	for i: int in 10:
		var pebble_angle: float = float(i) * TAU / 10.0 + rng.randf_range(-0.12, 0.12)
		var pebble_dist: float = rng.randf_range(4.55, 4.95)
		var pebble: Node3D = ModelLibrary.nature("pebble_round_1").instantiate() as Node3D
		if pebble == null:
			continue
		pebble.name = "SpringPebble%d" % i
		pebble.position = centre + Vector3(sin(pebble_angle) * pebble_dist, 0.05,
			cos(pebble_angle) * pebble_dist)
		pebble.rotation.y = rng.randf_range(0.0, TAU)
		pebble.scale = Vector3.ONE * rng.randf_range(0.9, 1.5)
		root.add_child(pebble)

	_build_stone_path(root)
	# Sign in the left-back gap beside the cards, above the guide's head.
	_build_sign(root, Vector3(-3.1, 0.0, -6.4))
	_build_cottage(root, "ColdSpringCottageWest", Vector3(-6.6, 0.0, -4.2), 0.42)
	_build_cottage(root, "ColdSpringCottageEast", Vector3(6.1, 0.0, -7.0), -0.38)
	_build_fence(root)

	_add_palm(root, "PalmWest", Vector3(-4.3, 0.0, -3.6), 1.25, 0.7)
	_add_palm(root, "PalmEast", Vector3(5.6, 0.0, -3.2), 1.40, -0.5)
	_add_palm(root, "PalmFarEast", Vector3(7.6, 0.0, -6.0), 1.15, 2.1)
	_add_nature(root, "tree_common_1", "SpringTreeWest", Vector3(-7.2, 0.0, -2.6), 1.20, 1.3)
	_add_nature(root, "tree_common_3", "SpringTreeEast", Vector3(8.2, 0.0, -7.6), 1.35, -0.9)
	_add_nature(root, "bush_flowering", "SpringBushWest", Vector3(-3.4, 0.0, -1.2), 1.0, 0.2)
	_add_nature(root, "bush_flowering", "SpringBushEast", Vector3(8.1, 0.0, 0.6), 1.0, 2.4)
	_add_nature(root, "bush_common", "SpringBushFar", Vector3(-6.4, 0.0, -7.8), 1.2, 1.1)


func _build_stone_path(root: Node3D) -> void:
	var stone_material: Color = Color(0.62, 0.58, 0.48)
	for i: int in 7:
		var t: float = float(i) / 6.0
		var pos: Vector3 = Vector3(
			lerpf(-2.4, -0.4, t) + sin(t * 5.0) * 0.35,
			0.03,
			lerpf(5.6, 2.0, t))
		_add_disc(root, "PathStone%d" % i, pos, lerpf(0.62, 0.48, t), 0.06, stone_material)


func _build_sign(root: Node3D, pos: Vector3) -> void:
	var sign: Node3D = Node3D.new()
	sign.name = "LibuacanSign"
	sign.position = pos
	root.add_child(sign)
	var post_material: Material = WorldBuildingKit.flat_material(Color(0.42, 0.27, 0.12))
	for side: int in [-1, 1]:
		_add_box(sign, "SignPost%d" % (side + 1), Vector3(0.14, 2.9, 0.14),
			Vector3(float(side) * 1.45, 1.45, 0.0), post_material)
	_add_box(sign, "SignBoard", Vector3(3.4, 1.15, 0.12), Vector3(0.0, 2.45, 0.0),
		WorldBuildingKit.flat_material(Color(0.55, 0.36, 0.18)))
	var label: Label3D = Label3D.new()
	label.name = "LibuacanSignLabel"
	label.text = "LIBUACAN\nCOLD SPRING"
	label.font_size = 64
	label.pixel_size = 0.0034
	label.outline_size = 14
	label.modulate = Color(1.0, 0.98, 0.90)
	label.outline_modulate = Color(0.16, 0.10, 0.05)
	label.position = Vector3(0.0, 2.45, 0.09)
	sign.add_child(label)


func _build_cottage(root: Node3D, node_name: String, pos: Vector3, yaw: float) -> void:
	var cottage: Node3D = Node3D.new()
	cottage.name = node_name
	cottage.position = pos
	cottage.rotation.y = yaw
	root.add_child(cottage)
	var wall_mat: Material = WorldBuildingKit.flat_material(Color(0.78, 0.62, 0.38))
	var dark_wood: Material = WorldBuildingKit.flat_material(Color(0.42, 0.27, 0.12))
	var roof_mat: Material = WorldBuildingKit.flat_material(Color(0.55, 0.38, 0.20))
	_add_box(cottage, "Walls", Vector3(2.7, 1.8, 2.2), Vector3(0.0, 0.9, 0.0), wall_mat)
	_add_box(cottage, "Door", Vector3(0.62, 1.15, 0.06), Vector3(-0.45, 0.58, 1.13), dark_wood)
	_add_box(cottage, "Window", Vector3(0.62, 0.55, 0.06), Vector3(0.62, 1.05, 1.13),
		WorldBuildingKit.flat_material(Color(0.55, 0.80, 0.92)))
	for side: int in [-1, 1]:
		var roof: MeshInstance3D = _add_box(cottage, "RoofPanel%d" % (side + 1),
			Vector3(3.3, 0.10, 1.75), Vector3(0.0, 2.28, float(side) * 0.62), roof_mat)
		roof.rotation.x = deg_to_rad(float(side) * 38.0)
	for px: int in [-1, 1]:
		for pz: int in [-1, 1]:
			_add_box(cottage, "Post_%d_%d" % [px, pz], Vector3(0.13, 2.0, 0.13),
				Vector3(float(px) * 1.25, 1.0, float(pz) * 1.05), dark_wood)


func _build_fence(root: Node3D) -> void:
	var wood: Material = WorldBuildingKit.flat_material(Color(0.52, 0.34, 0.17))
	var dark: Material = WorldBuildingKit.flat_material(Color(0.38, 0.24, 0.11))
	for i: int in 5:
		var z: float = lerpf(4.8, 0.6, float(i) / 4.0)
		_add_box(root, "FencePost%d" % i, Vector3(0.11, 0.85, 0.11),
			Vector3(-3.35, 0.42, z), wood)
	for rail: int in 2:
		_add_box(root, "FenceRail%d" % rail, Vector3(0.07, 0.09, 4.6),
			Vector3(-3.35, 0.38 + float(rail) * 0.30, 2.7), dark)


## Coconut palms live in the farm-imported Vinish pack, deliberately outside the
## nature scatter pool (see ModelLibrary.FARM_IMPORTED).
func _add_palm(root: Node3D, node_name: String, pos: Vector3,
		scale_value: float, yaw: float) -> void:
	_add_packed(root, ModelLibrary.farm_imported("coconut_palm"), node_name, pos, scale_value, yaw)


func _add_nature(root: Node3D, key: String, node_name: String, pos: Vector3,
		scale_value: float, yaw: float) -> void:
	_add_packed(root, ModelLibrary.nature(key), node_name, pos, scale_value, yaw)


func _add_packed(root: Node3D, packed: PackedScene, node_name: String, pos: Vector3,
		scale_value: float, yaw: float) -> void:
	if packed == null:
		return
	var instance: Node3D = packed.instantiate() as Node3D
	if instance == null:
		return
	instance.name = node_name
	instance.position = pos
	instance.rotation.y = yaw
	instance.scale = Vector3.ONE * scale_value
	root.add_child(instance)


func _add_mountain(root: Node3D, node_name: String, pos: Vector3, radius: float,
		height: float, colour: Color) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 24
	mesh.rings = 1
	mi.mesh = mesh
	mi.material_override = WorldBuildingKit.flat_material(colour)
	mi.position = pos + Vector3(0.0, height * 0.5, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


func _add_slab(parent: Node3D, node_name: String, box_size: Vector3, pos: Vector3,
		colour: Color) -> void:
	_add_box(parent, node_name, box_size, pos, WorldBuildingKit.flat_material(colour))


func _add_disc(parent: Node3D, node_name: String, pos: Vector3, radius: float,
		height: float, colour: Color) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius * 1.04
	mesh.height = height
	mesh.radial_segments = 40
	mesh.rings = 1
	mi.mesh = mesh
	mi.material_override = WorldBuildingKit.flat_material(colour)
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_box(parent: Node3D, node_name: String, box_size: Vector3, pos: Vector3,
		material: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = box_size
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## One production Player3D rig in presentation mode: configure BEFORE tree entry
## (it only sets exports consumed in _ready), gameplay/physics fully disabled,
## looping idle after entry. Feet at the avatar origin (y=0 is ground).
func _create_avatar(parent: Node3D, node_name: String, character_id: String,
		pos: Vector3, rot_y: float) -> Player3D:
	var avatar: Player3D = Player3D.new()
	avatar.name = node_name
	VillageWorld.configure_avatar(avatar, character_id)
	avatar.control_enabled = false
	avatar.face_movement = false
	avatar.simulate_physics = false
	avatar.analyze_gait = false
	parent.add_child(avatar)
	avatar.position = pos
	avatar.rotation.y = rot_y
	_add_contact_shadow(avatar)
	if avatar.has_method("play_idle"):
		avatar.play_idle()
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


## Host-driven visibility (completion/missing/compact/portrait hide the guide).
func set_avatar_visible(visible_now: bool) -> void:
	_avatar_visible = visible_now
	_apply_avatar_visibility()


func _apply_avatar_visibility() -> void:
	if _guide_avatar != null and is_instance_valid(_guide_avatar):
		_guide_avatar.visible = _avatar_visible
		_set_avatar_playback(_guide_avatar)
	if _face_light != null and is_instance_valid(_face_light):
		_face_light.visible = _avatar_visible


func _set_avatar_playback(avatar: Player3D) -> void:
	if avatar == null or not is_instance_valid(avatar):
		return
	var ap: AnimationPlayer = avatar.find_child(
		"PrototypeAnimPlayer", true, false) as AnimationPlayer
	if ap != null:
		ap.playback_active = _avatar_visible


## Re-grounds the guide under its 2D GuideFlank reserve at the current aspect.
## The camera has yaw ~0, so the feet point's depth is X-independent and the
## solve is exact horizontally at any aspect (same contract as the Gym backdrop).
func sync_backdrop() -> void:
	if _viewport == null or _camera == null or _container == null:
		return
	var csize: Vector2 = _container.size
	if csize.x < 2.0 or csize.y < 2.0:
		return
	_place_avatar_at_flank()


func _place_avatar_at_flank() -> void:
	_apply_avatar_visibility()
	if not _avatar_visible:
		return
	if _guide_avatar == null or not is_instance_valid(_guide_avatar):
		return
	if _container == null or _camera == null:
		return
	var host: Node = get_parent() if get_parent() != null else self
	var flank: Control = host.find_child("GuideFlank", true, false) as Control
	if flank == null or not flank.visible:
		return
	var backdrop_rect: Rect2 = _container.get_global_rect()
	if backdrop_rect.size.x < 2.0 or backdrop_rect.size.y < 2.0:
		return
	var fr: Rect2 = flank.get_global_rect()
	var fx: float = (fr.get_center().x - backdrop_rect.position.x) / backdrop_rect.size.x
	var tan_h: float = tan(deg_to_rad(SPRING_CAMERA_HFOV) * 0.5)
	var pitch: float = -_camera.rotation.x
	var dy: float = AVATAR_Y - _camera.position.y
	var dz: float = AVATAR_Z - _camera.position.z
	var depth: float = -(dy * sin(pitch) + dz * cos(pitch))
	if depth <= 0.1:
		return
	_guide_avatar.position = Vector3(
		_camera.position.x + (2.0 * fx - 1.0) * depth * tan_h, AVATAR_Y, AVATAR_Z)
	if _face_light != null and is_instance_valid(_face_light):
		_face_light.position = _guide_avatar.position + Vector3(0.0, 2.2, 1.6)
