class_name Gym3DPresentation
extends Control
## Shared 3D Gymnasium presentation backdrop for the Gym screens (LEARN + PLAY).
##
## Builds, once per host screen, a persistent presentation world in a dedicated
## SubViewport: the ACTUAL production Gymnasium (GymnasiumInterior.build at the
## origin with a null body -- zero colliders, pure presentation) plus the two
## production Player3D rigs (girl/boy), lit like the village gym (shadowless
## sun/fill + the copied interior omni), behind a stable presentation camera.
## The host adds this node first (behind its 2D page), calls build(), pushes
## avatar visibility with set_avatars_visible(), and calls sync_backdrop()
## deferred after every rebuild/resize; the component also self-syncs on its
## container's resized signal. Camera constants below are the approved Gym
## LEARN framing -- PLAY reuses them unchanged.

const UIKit = preload("res://scripts/ui/ui_kit.gd")

## Presentation camera: horizontal FOV (KEEP_WIDTH keeps the court/characters'
## horizontal framing aspect-invariant; vertical pitch is corrected per aspect).
const GYM_CAMERA_HFOV: float = 93.8
const GYM_CAMERA_BASE_PITCH_DEG: float = 12.0

var _gym_container: SubViewportContainer = null
var _gym_viewport: SubViewport = null
var _gym_camera: Camera3D = null
var _girl_avatar: Player3D = null
var _boy_avatar: Player3D = null
var _gym_face_lights: Array[OmniLight3D] = []
## Pushed by the host (started && !completed && !compact && !portrait).
var _avatars_visible: bool = false

## Optional host framing override (defaults reproduce the approved LEARN framing
## exactly). A host calls set_framing_override() BEFORE build() to bring the two rigs
## into the foreground (Kind Words SIMULATE); hosts that never call it are untouched.
var _hfov_deg: float = GYM_CAMERA_HFOV
var _camera_pos: Vector3 = Vector3(-1.99, 3.80, 9.30)
var _camera_look: Vector3 = Vector3(-1.99, 1.82, 0.0)
var _base_pitch_deg: float = GYM_CAMERA_BASE_PITCH_DEG
var _avatar_z: float = 3.20
var _sync_k: float = 0.598
var _sync_theta_design_deg: float = 19.79
var _avatar_yaw_girl: float = 0.55
var _avatar_yaw_boy: float = -0.90
var _ball_for_girl: bool = false
var _framing_override: bool = false


## Overrides the presentation framing for this host only. sync_k is |NDC_y| of the feet
## at the 1280x720 design aspect; sync_theta_deg is atan(sync_k * tan_v_at_design).
func set_framing_override(hfov_deg: float, cam_pos: Vector3, look: Vector3,
		base_pitch_deg: float, avatar_z: float, sync_k: float, sync_theta_deg: float,
		yaw_girl: float, yaw_boy: float, ball_for_girl: bool) -> void:
	_hfov_deg = hfov_deg
	_camera_pos = cam_pos
	_camera_look = look
	_base_pitch_deg = base_pitch_deg
	_avatar_z = avatar_z
	_sync_k = sync_k
	_sync_theta_design_deg = sync_theta_deg
	_avatar_yaw_girl = yaw_girl
	_avatar_yaw_boy = yaw_boy
	_ball_for_girl = ball_for_girl
	_framing_override = true


## Builds the presentation world inside this node. Call once, right after the
## host adds this node (first child, behind the page), before the first rebuild.
func build() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Anchor to the host screen: without this the container below collapses to zero
	# size (its parent has no size of its own) and the gym never renders.
	UIKit.full_rect(self)

	_gym_container = SubViewportContainer.new()
	_gym_container.name = "GymBackdrop"
	_gym_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gym_container.stretch = true
	UIKit.full_rect(_gym_container)
	add_child(_gym_container)

	_gym_viewport = SubViewport.new()
	_gym_viewport.name = "GymBackdropViewport"
	_gym_viewport.own_world_3d = true
	_gym_viewport.handle_input_locally = false
	_gym_viewport.transparent_bg = false
	_gym_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if OS.has_feature("mobile"):
		_gym_viewport.scaling_3d_scale = 0.85
	_gym_viewport.size = Vector2i(1280, 720)
	_gym_container.add_child(_gym_viewport)

	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.70, 0.88, 0.98)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.91, 0.97)
	env.ambient_light_energy = 0.80
	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.name = "GymWorldEnvironment"
	world_env.environment = env
	_gym_viewport.add_child(world_env)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.name = "GymSun"
	sun.rotation_degrees = Vector3(-52.0, -38.0, 0.0)
	sun.light_energy = 0.78
	sun.shadow_enabled = false
	_gym_viewport.add_child(sun)

	var fill: DirectionalLight3D = DirectionalLight3D.new()
	fill.name = "GymFill"
	fill.rotation_degrees = Vector3(-18.0, 140.0, 0.0)
	fill.light_energy = 0.30
	fill.light_color = Color(0.88, 0.93, 1.0)
	fill.shadow_enabled = false
	_gym_viewport.add_child(fill)

	var gym_root: Node3D = Node3D.new()
	gym_root.name = "GymRoot"
	_gym_viewport.add_child(gym_root)

	# The builder makes no floor (production adds tiles whose top is y=0.01):
	# one court slab at that height plus a wide apron so no void shows at edges.
	_add_gym_slab(gym_root, "GroundApron", Vector3(40.0, 0.1, 40.0),
		Vector3(0.0, -0.06, 0.0), Color(0.45, 0.62, 0.35))
	_add_gym_slab(gym_root, "GymFloor", Vector3(17.2, 0.04, 13.2),
		Vector3(0.0, -0.01, 0.0), Color(0.55, 0.38, 0.20))

	GymnasiumInterior.build(gym_root, null, Vector3.ZERO)
	for node: Node in gym_root.find_children("*", "GeometryInstance3D", true, false):
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# The village's real gym light, dimmed for presentation (no hotspot behind card).
	var omni: OmniLight3D = OmniLight3D.new()
	omni.name = "GymInteriorLight"
	omni.position = Vector3(0.0, 3.5, 0.0)
	omni.light_color = Color(1.0, 0.82, 0.58)
	omni.light_energy = 6.0
	omni.omni_range = 15.0
	omni.shadow_enabled = false
	gym_root.add_child(omni)

	_gym_camera = Camera3D.new()
	_gym_camera.name = "GymCamera"
	_gym_camera.keep_aspect = Camera3D.KEEP_WIDTH
	_gym_camera.fov = _hfov_deg
	_gym_camera.near = 0.2
	_gym_camera.far = 80.0
	_gym_camera.look_at_from_position(_camera_pos, _camera_look, Vector3.UP)
	_gym_camera.current = true
	_gym_viewport.add_child(_gym_camera)

	_girl_avatar = _create_gym_avatar(gym_root, "GymGirlAvatar", "girl",
		Vector3(-4.70, 0.02, _avatar_z), _avatar_yaw_girl)
	_boy_avatar = _create_gym_avatar(gym_root, "GymBoyAvatar", "boy",
		Vector3(4.27, 0.02, _avatar_z), _avatar_yaw_boy)
	if _ball_for_girl:
		_add_held_basketball(_girl_avatar)
	_add_face_light(gym_root, "GymFaceLightGirl", Vector3(-4.7, 2.6, _avatar_z + 1.40))
	_add_face_light(gym_root, "GymFaceLightBoy", Vector3(4.3, 2.6, _avatar_z + 1.40))

	var scrim: ColorRect = ColorRect.new()
	scrim.name = "GymScrim"
	scrim.color = Color(0.08, 0.12, 0.10, 0.08)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(scrim)
	add_child(scrim)

	if not _gym_container.resized.is_connected(sync_backdrop):
		_gym_container.resized.connect(sync_backdrop)
	_apply_gym_avatar_visibility()


func _add_gym_slab(parent: Node3D, node_name: String, box_size: Vector3,
		pos: Vector3, colour: Color) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = box_size
	mi.mesh = mesh
	mi.material_override = WorldBuildingKit.flat_material(colour)
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


## One production Player3D rig in presentation mode: configure BEFORE tree entry
## (it only sets exports consumed in _ready), gameplay/physics fully disabled,
## looping idle after entry. Feet at the avatar origin (y=0 is ground).
func _create_gym_avatar(parent: Node3D, node_name: String, character_id: String,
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


## A basketball (r = 0.18 m, the gym's own floor-ball size) tucked against the girl's
## near hip/hand so she reads as holding it while facing the boy. Plain child of the
## unscaled avatar root, so avatar-local metres are world metres and it yaws with her.
func _add_held_basketball(avatar: Player3D) -> void:
	var ball: MeshInstance3D = MeshInstance3D.new()
	ball.name = "HeldBasketball"
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = 0.18
	mesh.height = 0.36
	mesh.radial_segments = 20
	mesh.rings = 12
	ball.mesh = mesh
	ball.material_override = WorldBuildingKit.flat_material(Color(0.82, 0.42, 0.14))
	ball.position = Vector3(0.33, 0.76, 0.16)
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	avatar.add_child(ball)


func _add_face_light(parent: Node3D, node_name: String, pos: Vector3) -> void:
	var light: OmniLight3D = OmniLight3D.new()
	light.name = node_name
	light.position = pos
	light.light_color = Color(1.0, 0.90, 0.72)
	light.light_energy = 0.55
	light.omni_range = 6.0
	light.shadow_enabled = false
	parent.add_child(light)
	_gym_face_lights.append(light)


## Host-driven visibility (intro/completion/compact hide the players).
func set_avatars_visible(visible_now: bool) -> void:
	_avatars_visible = visible_now
	_apply_gym_avatar_visibility()


func _apply_gym_avatar_visibility() -> void:
	var show: bool = _avatars_visible
	if _girl_avatar != null and is_instance_valid(_girl_avatar):
		_girl_avatar.visible = show
		_set_avatar_playback(_girl_avatar)
	if _boy_avatar != null and is_instance_valid(_boy_avatar):
		_boy_avatar.visible = show
		_set_avatar_playback(_boy_avatar)
	for light: OmniLight3D in _gym_face_lights:
		if is_instance_valid(light):
			light.visible = show


func _set_avatar_playback(avatar: Player3D) -> void:
	if avatar == null or not is_instance_valid(avatar):
		return
	var ap: AnimationPlayer = avatar.find_child(
		"PrototypeAnimPlayer", true, false) as AnimationPlayer
	if ap != null:
		ap.playback_active = _avatars_visible


## Corrects camera X/pitch for the current container aspect under KEEP_WIDTH
## (the stretch container keeps the RT matched to the container, undistorted),
## then re-places the avatars under their flanks.
func sync_backdrop() -> void:
	if _gym_viewport == null or _gym_camera == null or _gym_container == null:
		return
	var csize: Vector2 = _gym_container.size
	if csize.x < 2.0 or csize.y < 2.0:
		return
	var aspect: float = csize.x / maxf(csize.y, 1.0)
	_gym_camera.position.x = -(128.0 / maxf(csize.x, 1.0)) * 19.88
	var tan_v: float = tan(deg_to_rad(_hfov_deg) * 0.5) / maxf(aspect, 0.2)
	var theta_deg: float = rad_to_deg(atan(_sync_k * tan_v))
	var pitch_deg: float = _base_pitch_deg + (theta_deg - _sync_theta_design_deg)
	_gym_camera.rotation = Vector3(deg_to_rad(-pitch_deg), 0.0, 0.0)
	_place_gym_avatars.call_deferred()


## Grounds each avatar under its 2D flank reserver: solves the world X whose
## FEET point (x, 0.02, 3.20) projects exactly onto the flank centre (depth of
## the feet point is X-independent under yaw 0, so this is exact at any aspect),
## so the 3D players track the layout without drifting behind panels.
func _place_gym_avatars() -> void:
	_apply_gym_avatar_visibility()
	if not _avatars_visible:
		return
	if _gym_container == null or _gym_camera == null:
		return
	var backdrop_rect: Rect2 = _gym_container.get_global_rect()
	if backdrop_rect.size.x < 2.0 or backdrop_rect.size.y < 2.0:
		return
	var tan_h: float = tan(deg_to_rad(_hfov_deg) * 0.5)
	_ground_avatar_at_flank(_girl_avatar, "GirlFlank", 0.0, tan_h, backdrop_rect)
	# The boy's backpack trails behind him away from the card; nudging his target
	# 18px west keeps his whole silhouette inside the right frame edge.
	_ground_avatar_at_flank(_boy_avatar, "BoyFlank", -18.0, tan_h, backdrop_rect)
	if _framing_override:
		# With the foreground framing the solved X can sit metres from the lights'
		# build-time spots; track both face lights to their rigs (override hosts only).
		if _gym_face_lights.size() >= 2 and _girl_avatar != null and _boy_avatar != null:
			_gym_face_lights[0].position = _girl_avatar.position + Vector3(0.0, 2.58, 1.40)
			_gym_face_lights[1].position = _boy_avatar.position + Vector3(0.0, 2.58, 1.40)


func _ground_avatar_at_flank(avatar: Player3D, flank_name: String, shift_px: float,
		tan_h: float, backdrop_rect: Rect2) -> void:
	if avatar == null or not is_instance_valid(avatar):
		return
	var host: Node = get_parent() if get_parent() != null else self
	var flank: Control = host.find_child(flank_name, true, false) as Control
	if flank == null or not flank.visible:
		return
	var fr: Rect2 = flank.get_global_rect()
	var fx: float = (fr.get_center().x + shift_px - backdrop_rect.position.x) / backdrop_rect.size.x
	var pitch: float = -_gym_camera.rotation.x
	var dy: float = 0.02 - _gym_camera.position.y
	var dz: float = _avatar_z - _gym_camera.position.z
	var depth: float = -(dy * sin(pitch) + dz * cos(pitch))
	if depth <= 0.1:
		return
	avatar.position = Vector3(
		_gym_camera.position.x + (2.0 * fx - 1.0) * depth * tan_h, 0.02, _avatar_z)
