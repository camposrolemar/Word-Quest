class_name School3DPresentation
extends Control
## Shared 3D Maglambing Integrated School presentation backdrop for Session 8.
##
## Builds, once per host screen, a persistent presentation world in a dedicated
## SubViewport behind the 2D interface: the ACTUAL production campus built by
## `SchoolCampus.build()` at its authored village coordinates (gate sign,
## four signed buildings, playground, flag, landscaping), sanitized for
## presentation (gameplay-only registrations stripped, static geometry
## batched, shadows off), plus the learner's real Player3D rig grounded under
## the host's GuideFlank reserve and three idle classmates in the courtyard.
## The host adds this node first (behind its page), calls build(), pushes
## guide visibility with set_avatar_visible(), and calls sync_backdrop()
## deferred after every rebuild/resize; the component also self-syncs on its
## container's resized signal. Nothing here touches the production VillageWorld
## nodes, and the campus builder itself is unchanged.

const UIKit = preload("res://scripts/ui/ui_kit.gd")

## Presentation camera: horizontal FOV (KEEP_WIDTH keeps the gate-sign framing
## aspect-invariant), positioned south of the gate on the playground axis.
const SCHOOL_CAMERA_HFOV: float = 72.0
const CAMERA_POS: Vector3 = Vector3(25.1, 2.6, -120.0)
const CAMERA_LOOK: Vector3 = Vector3(25.1, 1.8, -140.0)
## Guide stands on the south walk band in front of the gate (top y = 0.09).
const AVATAR_Z: float = -131.5
const AVATAR_Y: float = 0.09
## Merge the campus's static meshes into batched draws (the village does the
## same). Skipped materials (flag shader, labels) stay live.
const USE_STATIC_BATCH: bool = true

## Host opt-ins set BEFORE build() (defaults = the Activity 1 framing, so
## existing hosts are untouched). EXPLORE enlarges/advances its guide.
var guide_z: float = AVATAR_Z
var guide_y: float = AVATAR_Y
var guide_scale_factor: float = 1.0
var guide_rot_y: float = 0.35
## PLAY-only opt-in: two low flower beds flanking the gate walk in the
## foreground corners. Defaults false, so LEARN/EXPLORE/SIMULATE builds are
## byte-identical to before.
var decorate_play: bool = false

var _container: SubViewportContainer = null
var _viewport: SubViewport = null
var _camera: Camera3D = null
var _guide_avatar: Player3D = null
var _guide_arm: ArmPose = null
var _classmates: Array[Player3D] = []
var _face_light: OmniLight3D = null
var _avatar_visible: bool = false


## Builds the presentation world inside this node. Call once, right after the
## host adds this node (first child, behind the page), before the first rebuild.
func build() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(self)

	_container = SubViewportContainer.new()
	_container.name = "SchoolBackdrop"
	_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_container.stretch = true
	UIKit.full_rect(_container)
	add_child(_container)

	_viewport = SubViewport.new()
	_viewport.name = "SchoolBackdropViewport"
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
	world_env.name = "SchoolWorldEnvironment"
	world_env.environment = env
	_viewport.add_child(world_env)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.name = "SchoolSun"
	sun.rotation_degrees = Vector3(-52.0, -38.0, 0.0)
	sun.light_energy = 0.85
	sun.shadow_enabled = false
	_viewport.add_child(sun)

	var fill: DirectionalLight3D = DirectionalLight3D.new()
	fill.name = "SchoolFill"
	fill.rotation_degrees = Vector3(-18.0, 140.0, 0.0)
	fill.light_energy = 0.32
	fill.light_color = Color(0.88, 0.95, 1.0)
	fill.shadow_enabled = false
	_viewport.add_child(fill)

	var world_root: Node3D = Node3D.new()
	world_root.name = "SchoolPresentationWorld"
	_viewport.add_child(world_root)

	# Wide grass apron under the campus rectangle (the builder draws its own
	# grounds; this only covers the void beyond them). Top at y = 0.
	_add_apron(world_root)

	# The actual production campus at its authored village coordinates.
	# Keeping those coordinates (identity root) is load-bearing: it lets the
	# static batcher reuse its cache and keeps the campus interior zones'
	# world-space profiles identical to the village's benign duplicates.
	SchoolCampus.build(world_root)
	_sanitize_campus(world_root)
	if USE_STATIC_BATCH:
		StaticMeshBatcher.batch(world_root, ["SchoolCampus"])
	if decorate_play:
		_build_flower_beds(world_root)
	_sweep_shadows(world_root)

	_camera = Camera3D.new()
	_camera.name = "SchoolCamera"
	_camera.keep_aspect = Camera3D.KEEP_WIDTH
	_camera.fov = SCHOOL_CAMERA_HFOV
	_camera.near = 0.2
	_camera.far = 200.0
	_camera.look_at_from_position(CAMERA_POS, CAMERA_LOOK, Vector3.UP)
	_camera.current = true
	_viewport.add_child(_camera)

	var character_id: String = str(GameState.character_id).strip_edges().to_lower()
	if character_id.is_empty():
		character_id = "girl"
	_guide_avatar = _create_avatar(world_root, "GuideAvatar", character_id,
		Vector3(22.4, guide_y, guide_z), guide_rot_y)
	_guide_avatar.scale = Vector3.ONE * guide_scale_factor
	_attach_guide_arm(_guide_avatar)
	_build_classmates(world_root)

	_face_light = OmniLight3D.new()
	_face_light.name = "GuideFaceLight"
	_face_light.position = Vector3(22.4, AVATAR_Y + 2.2, AVATAR_Z + 1.6)
	_face_light.light_color = Color(1.0, 0.90, 0.72)
	_face_light.light_energy = 0.55
	_face_light.omni_range = 6.0
	_face_light.shadow_enabled = false
	world_root.add_child(_face_light)

	var scrim: ColorRect = ColorRect.new()
	scrim.name = "SchoolScrim"
	scrim.color = Color(0.05, 0.14, 0.12, 0.08)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(scrim)
	add_child(scrim)

	if not _container.resized.is_connected(sync_backdrop):
		_container.resized.connect(sync_backdrop)
	_apply_avatar_visibility()


func _add_apron(parent: Node3D) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "GroundApron"
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3(80.0, 0.12, 105.0)
	mi.mesh = mesh
	mi.material_override = WorldBuildingKit.flat_material(Color(0.45, 0.64, 0.33))
	mi.position = Vector3(25.0, -0.06, -160.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


## PLAY-only foreground flower beds: two low soil beds with oversized
## storybook flowers flanking the gate walk, clear of the guide flank solve
## (guide_z band), the gate axis and the classmate spots. Cheap primitives,
## shadows swept off with the rest of the presentation build.
func _build_flower_beds(root: Node3D) -> void:
	# Spots sit in the visible guide-flank gap and the right completion
	# margin at desktop framing; the guide herself stands in front of the
	# left bed so flowers peek around her feet without covering her.
	var bed_spots: Array[Vector3] = [Vector3(20.2, 0.09, -130.6), Vector3(30.1, 0.09, -130.6)]
	var petal_colours: Array[Color] = [
		Color(0.98, 0.45, 0.62), Color(1.0, 0.82, 0.25),
		Color(0.95, 0.35, 0.30), Color(1.0, 0.97, 0.90),
	]
	var flower_index: int = 0
	for spot: Vector3 in bed_spots:
		var bed: Node3D = Node3D.new()
		bed.name = "PlayFlowerBed"
		bed.position = spot
		root.add_child(bed)
		var soil: MeshInstance3D = MeshInstance3D.new()
		soil.name = "FlowerBedSoil"
		var soil_mesh: BoxMesh = BoxMesh.new()
		soil_mesh.size = Vector3(2.0, 0.16, 0.55)
		soil.mesh = soil_mesh
		soil.material_override = WorldBuildingKit.flat_material(Color(0.42, 0.28, 0.16))
		soil.position = Vector3(0.0, 0.08, 0.0)
		soil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bed.add_child(soil)
		for i: int in 6:
			var fx: float = -0.8 + float(i) * 0.32
			var height: float = 0.34 + float((flower_index + i) % 3) * 0.07
			var stem: MeshInstance3D = MeshInstance3D.new()
			stem.name = "FlowerStem"
			var stem_mesh: CylinderMesh = CylinderMesh.new()
			stem_mesh.top_radius = 0.022
			stem_mesh.bottom_radius = 0.028
			stem_mesh.height = height
			stem_mesh.radial_segments = 8
			stem.mesh = stem_mesh
			stem.material_override = WorldBuildingKit.flat_material(Color(0.25, 0.55, 0.28))
			stem.position = Vector3(fx, 0.16 + height * 0.5, 0.0)
			stem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			bed.add_child(stem)
			var head: MeshInstance3D = MeshInstance3D.new()
			head.name = "FlowerHead"
			var head_mesh: SphereMesh = SphereMesh.new()
			head_mesh.radius = 0.115
			head_mesh.height = 0.23
			head_mesh.radial_segments = 14
			head_mesh.rings = 8
			head.mesh = head_mesh
			head.material_override = WorldBuildingKit.flat_material(
				petal_colours[(flower_index + i) % petal_colours.size()])
			head.position = Vector3(fx, 0.16 + height + 0.08, 0.0)
			head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			bed.add_child(head)
		flower_index += 1


## Strips gameplay-only registrations from the presentation build: interior
## camera zones (SceneTree-group polled by the village camera) and every
## collision body (inert in the own world, but free to remove). Meshes,
## signs and the live flag shader are untouched.
func _sanitize_campus(root: Node3D) -> void:
	var to_free: Array[Node] = []
	for node: Node in root.find_children("*", "Area3D", true, false):
		to_free.append(node)
	for node: Node in root.find_children("*", "StaticBody3D", true, false):
		to_free.append(node)
	for node: Node in to_free:
		if is_instance_valid(node):
			node.queue_free()


func _sweep_shadows(root: Node3D) -> void:
	for node: Node in root.find_children("*", "GeometryInstance3D", true, false):
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Three background classmates on the proven Player3D rig, dressed in school
## uniforms with varied accessories (exports set before tree entry). Placed
## off the central gate axis so none obstructs the sign, guide, or board.
func _build_classmates(root: Node3D) -> void:
	# Spots sit in the visible left gap / right sliver of the presentation
	# framing (on the west/east walk bands, tops y=0.09), clear of the gate
	# axis, ramp, benches and marker ring.
	var spots: Array = [
		{"name": "Classmate1", "id": "girl", "pos": Vector3(17.8, 0.09, -133.5), "yaw": 0.5},
		{"name": "Classmate2", "id": "boy", "pos": Vector3(17.4, 0.09, -135.5), "yaw": -0.3},
		{"name": "Classmate3", "id": "girl", "pos": Vector3(33.0, 0.09, -136.5), "yaw": -0.5},
	]
	for entry: Dictionary in spots:
		var avatar: Player3D = Player3D.new()
		avatar.name = str(entry.get("name", "Classmate"))
		VillageWorld.configure_avatar(avatar, str(entry.get("id", "girl")))
		# Accessory variety only (school skins stay); all set BEFORE tree entry.
		match str(entry.get("name", "")):
			"Classmate1":
				avatar.backpack_color = Color(0.10, 0.55, 0.45)
				avatar.backpack_accent_color = Color(0.06, 0.38, 0.32)
				avatar.sombrero_band_color = Color(0.15, 0.55, 0.55)
			"Classmate2":
				avatar.backpack_color = Color(0.85, 0.45, 0.15)
				avatar.backpack_accent_color = Color(0.65, 0.32, 0.10)
				avatar.cap_crown_color = Color(0.78, 0.18, 0.18)
				avatar.cap_panel_color = Color(0.22, 0.42, 0.76)
			"Classmate3":
				avatar.wear_sombrero = false
				avatar.backpack_color = Color(0.55, 0.40, 0.80)
				avatar.backpack_accent_color = Color(0.40, 0.28, 0.62)
		avatar.control_enabled = false
		avatar.face_movement = false
		avatar.simulate_physics = false
		avatar.analyze_gait = false
		root.add_child(avatar)
		avatar.position = entry.get("pos", Vector3.ZERO) as Vector3
		avatar.rotation.y = float(entry.get("yaw", 0.0))
		_add_contact_shadow(avatar)
		if avatar.has_method("play_idle"):
			avatar.play_idle()
		_classmates.append(avatar)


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


## Host-driven visibility (completion/compact/portrait hide guide + classmates).
func set_avatar_visible(visible_now: bool) -> void:
	_avatar_visible = visible_now
	_apply_avatar_visibility()


func _apply_avatar_visibility() -> void:
	if _guide_avatar != null and is_instance_valid(_guide_avatar):
		_guide_avatar.visible = _avatar_visible
		_set_avatar_playback(_guide_avatar)
	if _face_light != null and is_instance_valid(_face_light):
		_face_light.visible = _avatar_visible
	for classmate: Player3D in _classmates:
		if is_instance_valid(classmate):
			classmate.visible = _avatar_visible
			_set_avatar_playback(classmate)


func _set_avatar_playback(avatar: Player3D) -> void:
	if avatar == null or not is_instance_valid(avatar):
		return
	var ap: AnimationPlayer = avatar.find_child(
		"PrototypeAnimPlayer", true, false) as AnimationPlayer
	if ap != null:
		ap.playback_active = _avatar_visible


## Re-grounds the guide under its 2D GuideFlank reserve at the current aspect.
## The camera has yaw 0 (looking down -Z), so the feet point's depth is
## X-independent and the solve is exact horizontally at any aspect.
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
	var tan_h: float = tan(deg_to_rad(SCHOOL_CAMERA_HFOV) * 0.5)
	var pitch: float = -_camera.rotation.x
	var dy: float = guide_y - _camera.position.y
	var dz: float = guide_z - _camera.position.z
	var depth: float = -(dy * sin(pitch) + dz * cos(pitch))
	if depth <= 0.1:
		return
	_guide_avatar.position = Vector3(
		_camera.position.x + (2.0 * fx - 1.0) * depth * tan_h, guide_y, guide_z)
	if _face_light != null and is_instance_valid(_face_light):
		_face_light.position = _guide_avatar.position + Vector3(0.0, 2.2, 1.6)
	if _guide_arm != null and is_instance_valid(_guide_arm):
		# Point east toward the vocabulary board, head height (direction-only
		# aim) — kept short so the hand stays visible in the flank gap.
		_guide_arm.target_world = _guide_avatar.position + Vector3(1.5, 1.75, 1.1)


## Host-driven celebration/commiseration: a small hop on success, a gentle
## side-to-side sway on a miss. Purely presentational; the flank solve owns
## x/z/y each sync, so a resize mid-reaction simply re-seats the guide.
func guide_react(success: bool) -> void:
	if _guide_avatar == null or not is_instance_valid(_guide_avatar) or not _avatar_visible:
		return
	var base_pos: Vector3 = _guide_avatar.position
	var tween: Tween = create_tween()
	if success:
		tween.tween_property(_guide_avatar, "position:y", base_pos.y + 0.14, 0.16) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(_guide_avatar, "position:y", base_pos.y, 0.22) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	else:
		tween.tween_property(_guide_avatar, "position:x", base_pos.x - 0.07, 0.09)
		tween.tween_property(_guide_avatar, "position:x", base_pos.x + 0.07, 0.12)
		tween.tween_property(_guide_avatar, "position:x", base_pos.x, 0.10)


## Attaches the persistent pointing-arm pose to the guide (Gym precedent):
## after the AnimationPlayer (process_priority 1) it re-aims the left arm —
## screen-right for a camera-facing guide — at the board. No-op if the rig
## skeleton/bones cannot be found.
func _attach_guide_arm(avatar: Player3D) -> void:
	var skeleton: Skeleton3D = ModelLibrary.find_node_of_class(avatar, "Skeleton3D") as Skeleton3D
	if skeleton == null:
		return
	_guide_arm = ArmPose.new()
	_guide_arm.name = "GuideArmPose"
	_guide_arm.skeleton = skeleton
	_guide_arm.side = "Left"
	_guide_arm.target_world = avatar.position + Vector3(2.2, 1.75, 1.1)
	avatar.add_child(_guide_arm)
