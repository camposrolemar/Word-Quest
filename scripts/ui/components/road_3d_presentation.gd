class_name Road3DPresentation
extends Control
## Shared 3D ROAD presentation backdrop for Session 2 / Activity 1 LEARN.
##
## Builds, once per host screen, a persistent presentation world in a dedicated
## SubViewport behind the 2D interface: the ACTUAL production village
## (`scenes/gameplay/VillageWorld.tscn`, the same scene the ROAD hub already
## previews) switched to its documented presentation-only `hub_mode`, plus the
## learner's real Player3D rig and two companions standing on the west shoulder
## beside the road at the ROAD stop (SITE_ROAD). This is the ROAD hub's own
## proven backdrop pattern (word_trail_session.gd `_build_village_preview_backdrop`):
## hub_mode builds the terrain, lighting, road with markings and curbs,
## buildings, trees and props while skipping the gameplay layer (no player
## restore, markers, overlay, HUD, input or fallen-tree roadblock), so the
## learner sees the real production road, sidewalk edge, houses and vegetation
## -- never a flat illustration or a second invented environment.
##
## The host adds this node first (behind its 2D page), calls build() once, and
## calls sync_backdrop() deferred after every rebuild/resize; the component also
## self-syncs on its container's resized signal. Rebuilds never free it.
## Nothing here touches the live VillageWorld nodes behind the overlay.

signal backdrop_settled

const UIKit = preload("res://scripts/ui/ui_kit.gd")

const MAP_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"

## Presentation camera: horizontal FOV (KEEP_WIDTH keeps the road's horizontal
## framing aspect-invariant; the pitch is re-solved per aspect so the guide's
## feet stay at FEET_SCREEN_Y). South-east of the ROAD stop looking north-west
## along the road (axis 13.5 deg west of north): the road reads as a diagonal
## corridor to a centre-right vanishing point, the church sits left-of-centre
## instead of dead-centre, and the store stays inside the right edge. The
## learner group moved south onto the near slab compensates the longer
## camera distance. Tune only from live-window captures.
const ROAD_CAMERA_HFOV: float = 62.0
const CAMERA_POS: Vector3 = Vector3(4.0, 2.9, 2.2)
const CAMERA_LOOK: Vector3 = Vector3(-0.8, 1.0, -17.8)
## Screen fraction (0 top .. 1 bottom of the 3D viewport) where the learner's
## feet rest at every aspect: above the bottom progress strip, below the boards.
const FEET_SCREEN_Y: float = 0.84

## Learner + companions as one tight echelon group on the west sidewalk slab
## (presentation dressing below: top y = SLAB_TOP_Y, x in [-6.30, -4.60]).
## The word signposts stand BESIDE the slab in the grass verge between the
## slab's east edge (-4.60) and the production curb (outer face -3.88):
## children on the path, signs beside the path, road clear -- the reference
## spatial relationship. Formation positions were solved against the camera
## projection so no child is hidden behind a signboard: learner leads at
## screen-left, boy trails west-behind, girl west-behind her, all strides
## parallel (yaws 0.72/0.68/0.64 faces readable to the SE camera).
const SLAB_TOP_Y: float = 0.02
const LEARNER_POS: Vector3 = Vector3(-5.20, SLAB_TOP_Y, -8.8)
const LEARNER_YAW: float = 0.72
const COMPANION_BOY_POS: Vector3 = Vector3(-6.05, SLAB_TOP_Y, -10.5)
const COMPANION_BOY_YAW: float = 0.68
const COMPANION_GIRL_POS: Vector3 = Vector3(-6.18, SLAB_TOP_Y, -11.3)
const COMPANION_GIRL_YAW: float = 0.64

## The five word signposts as REAL 3D roadside objects on the west verge
## (x = SIGN_X for every post: one straight line parallel to the road, never
## across the asphalt or the sidewalk). Sequence runs north with increasing
## gaps so perspective foreshortening toward the vanishing point still leaves
## every board separated on screen; boards are 2.3 m wide (large roadside
## signs) with centres 1.5 m up. The host projects these anchors to place its
## 2D hitboards exactly over the 3D faces (readability-clamped sizes).
const SIGN_WORDS: Array[String] = ["we", "can", "help", "said", "and"]
const SIGN_COLORS: Array[Color] = [
	Color(0.96, 0.66, 0.26), Color(0.30, 0.60, 0.92), Color(0.94, 0.42, 0.40),
	Color(0.42, 0.76, 0.42), Color(0.68, 0.52, 0.90),
]
const SIGN_X: float = -4.25
const SIGN_Z: Array[float] = [-13.5, -21.0, -30.0, -48.0, -110.0]
## Live-mode sequence: pushed north so no board sits between the follow
## camera and the player at the ROAD marker start (z=-14); the presentation
## list above keeps its proven fixed-camera spacing.
const SIGN_Z_LIVE: Array[float] = [-16.0, -21.0, -28.0, -37.0, -52.0]
const SIGN_BOARD_W: float = 2.6
const SIGN_BOARD_H: float = 1.3
const SIGN_BOARD_Y: float = 1.5

## Fixed pitch-solve anchor: the learner's HOME formation point. The walkers
## below move along the slab, but the camera framing must not chase them --
## anchoring to this fixed world point keeps the tuned composition (and the
## projected signboards) perfectly still while the group walks.
const LEARNER_HOME: Vector3 = Vector3(-5.20, SLAB_TOP_Y, -8.8)

## Bounded sidewalk walking route, in route coordinates s = metres north of
## each rig's home z (rig z = home_z - s). Bounds solved against the camera
## projection: at s in [-0.85, +2.60] every rig stays inside the frame, clear
## of the progress strip, and clear of every signboard rect; beyond either
## end a rig would leave the frame (south) or pass behind the "we" board
## (north). The group starts mid-route walking south (toward the camera,
## faces readable), ping-pongs with a pause-and-turn at each end.
## Bounds are trigger points: the turn's deceleration (~0.33 m from cruise)
## overshoots past them, and the overshoot extremes were projection-checked
## clear (south: learner fully in frame above the progress strip; north:
## girl clear of the "we" board).
const ROUTE_S_MIN: float = -0.50
const ROUTE_S_MAX: float = 2.30
const ROUTE_S_START: float = 1.10
## Cruise speed matches the WalkStroll clip's authored 1.2 m/s (cadence rate
## is speed/authored every frame, mirroring Player3D._lock_cadence, so the
## planted foot stays planted through every ramp). Gentle presentation
## accel/decel instead of the gameplay ACCELERATION.
const WALK_CRUISE: float = 1.2
const WALK_ACCEL: float = 2.2
const TURN_TIME: float = 0.9
## How long the group stays stopped, listening, after a signpost tap.
const LEARN_HOLD_TIME: float = 2.4

var backdrop_container: SubViewportContainer = null
var backdrop_viewport: SubViewport = null
var village: Node3D = null
var learner_avatar: Player3D = null
var companion_avatars: Array[Player3D] = []

var _camera: Camera3D = null
var _face_light: OmniLight3D = null
var _learner_arm: ArmPose = null

## Walking state (see _process). _walkers entries:
## {rig, lane_x, base_z, ap, clip, authored, anim_mode, learner}
## anim_mode: 0 idle, 1 stroll (manual cadence), 2 travel-walk fallback.
var _walkers: Array = []
var _route_s: float = ROUTE_S_START
var _dir_s: int = -1 ## -1 = southbound (toward camera), +1 = northbound
var _speed: float = 0.0
var _walk_state: String = "walk" ## walk | turn | learn
var _turn_phase: int = 0 ## 0 = decelerate, 1 = rotate in place (idle)
var _turn_t: float = 0.0
var _turn_from_yaw: float = 0.0
var _turn_to_yaw: float = 0.0
var _learn_sign: int = -1
var _learn_hold: float = 0.0
var _cruise_speed: float = WALK_CRUISE
var _walking_enabled: bool = true
var _avatars_visible: bool = true
var _base_yaw: float = 0.0
var _sync_token: int = 0
var _pitch_solving: bool = false


## Builds the presentation world inside this node. Call once, right after the
## host adds this node (first child, behind the page), before the first rebuild.
## A load failure degrades to a plain sky-coloured fallback, never a crash.
func build() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(self)

	backdrop_container = SubViewportContainer.new()
	backdrop_container.name = "RoadBackdrop"
	backdrop_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop_container.stretch = true
	UIKit.full_rect(backdrop_container)
	add_child(backdrop_container)

	backdrop_viewport = SubViewport.new()
	backdrop_viewport.name = "RoadBackdropViewport"
	backdrop_viewport.own_world_3d = true
	backdrop_viewport.handle_input_locally = false
	backdrop_viewport.transparent_bg = false
	backdrop_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if OS.has_feature("mobile"):
		backdrop_viewport.scaling_3d_scale = 0.85
	backdrop_viewport.size = Vector2i(1280, 720)
	backdrop_container.add_child(backdrop_viewport)

	var packed: PackedScene = load(MAP_SCENE) as PackedScene
	if packed == null:
		push_warning("Road3DPresentation: production village failed to load: %s" % MAP_SCENE)
		_build_fallback()
		return
	var instance: Node = packed.instantiate()
	village = instance as Node3D
	if village == null:
		push_warning("Road3DPresentation: '%s' is not a Node3D world." % MAP_SCENE)
		instance.free()
		_build_fallback()
		return
	# Free the default gameplay player before entering the tree, matching the
	# hub / ROAD-hub backdrop pattern: hub_mode then builds scenery only and
	# this screen adds exactly its own presentation rigs below.
	var default_player: Node = village.get_node_or_null("Player")
	if default_player != null:
		default_player.free()
	village.set("hub_mode", true)
	backdrop_viewport.add_child(village)

	# Disable the world's own follow-camera rig (retargeted at a hub anchor in
	# hub_mode) so the fixed presentation camera is the only active view.
	var rig: Node = village.get_node_or_null("CameraRig")
	if rig != null:
		rig.set_process(false)
		rig.set_physics_process(false)
		var rig_cam: Camera3D = rig.get_node_or_null("Camera3D") as Camera3D
		if rig_cam != null:
			rig_cam.current = false

	_apply_environment_tweaks()
	_build_roadside_dressing()

	_camera = Camera3D.new()
	_camera.name = "RoadCamera"
	_camera.keep_aspect = Camera3D.KEEP_WIDTH
	_camera.fov = ROAD_CAMERA_HFOV
	_camera.near = 0.2
	_camera.far = 260.0
	_camera.look_at_from_position(CAMERA_POS, CAMERA_LOOK, Vector3.UP)
	_camera.current = true
	village.add_child(_camera)
	_base_yaw = _camera.rotation.y

	_build_walkers()
	_apply_avatar_visibility()

	var scrim: ColorRect = ColorRect.new()
	scrim.name = "RoadScrim"
	scrim.color = Color(0.08, 0.12, 0.10, 0.045)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(scrim)
	add_child(scrim)

	if not backdrop_container.resized.is_connected(sync_backdrop):
		backdrop_container.resized.connect(sync_backdrop)
	sync_backdrop.call_deferred()


func _build_fallback() -> void:
	var fill: ColorRect = ColorRect.new()
	fill.name = "RoadFallback"
	fill.color = Color(0.55, 0.82, 0.98)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(fill)
	add_child(fill)


## The learner's own rig plus two companions (the other playable id and a
## colour-varied classmate), dressed by the production configure_avatar and
## idling on the shoulder. Exports are set BEFORE tree entry because Player3D
## consumes them in _ready; gameplay/physics are fully disabled.
func _build_walkers() -> void:
	var learner_id: String = str(GameState.character_id).strip_edges().to_lower()
	if learner_id.is_empty():
		learner_id = "girl"
	learner_avatar = _create_avatar(village, "LearnerAvatar", learner_id, LEARNER_POS, LEARNER_YAW)
	_attach_learner_arm(learner_avatar)
	# Companions are the other playable id plus a colour-varied classmate, so
	# the group never clones the learner. A non-transparent backpack colour is
	# a variant request, applied in _create_avatar before tree entry.
	var boy_pack: Color = Color(0, 0, 0, 0)
	if learner_id == "boy":
		boy_pack = Color(0.85, 0.45, 0.15)
	var boy: Player3D = _create_avatar(village, "CompanionBoyAvatar", "boy",
		COMPANION_BOY_POS, COMPANION_BOY_YAW, boy_pack)
	companion_avatars.append(boy)
	var girl: Player3D = _create_avatar(village, "CompanionGirlAvatar", "girl",
		COMPANION_GIRL_POS, COMPANION_GIRL_YAW, Color(0.55, 0.40, 0.80))
	companion_avatars.append(girl)

	_face_light = OmniLight3D.new()
	_face_light.name = "WalkersFaceLight"
	_face_light.position = LEARNER_POS + Vector3(0.6, 2.2, 1.8)
	_face_light.light_color = Color(1.0, 0.90, 0.72)
	_face_light.light_energy = 0.55
	_face_light.omni_range = 8.0
	_face_light.shadow_enabled = false
	village.add_child(_face_light)
	_init_walkers()


## Registers the three rigs as walkers on fixed sidewalk lanes (rig x never
## changes; only z advances along the bounded route), resolves each rig's
## stroll clip + authored speed, places the formation mid-route heading
## south toward the camera, and starts the stroll cycle already moving so
## the first rendered frame is a group mid-walk, feet planted.
func _init_walkers() -> void:
	_walkers.clear()
	var rigs: Array[Player3D] = []
	if learner_avatar != null:
		rigs.append(learner_avatar)
	for companion: Player3D in companion_avatars:
		rigs.append(companion)
	_speed = WALK_CRUISE
	for rig: Player3D in rigs:
		if rig == null or not is_instance_valid(rig):
			continue
		var clip: String = rig.stroll_clip()
		var authored: float = rig.authored_speed(clip) if clip != "" else 0.0
		if authored <= 0.01:
			authored = Player3D.STROLL_SPEED if clip != "" else Player3D.WALK_SPEED
		var ap: AnimationPlayer = rig.find_child("PrototypeAnimPlayer", true, false) \
			as AnimationPlayer
		_walkers.append({
			"rig": rig,
			"lane_x": rig.position.x,
			"base_z": rig.position.z,
			"ap": ap,
			"clip": clip,
			"authored": authored,
			"anim_mode": 0,
			"learner": rig == learner_avatar,
			"yaw_delta": rig.rotation.y,
		})
	if _walkers.is_empty():
		return
	# Cruise matches the gait actually available: stroll rigs walk at their
	# authored stroll speed; a rig with only the travel walk must move at
	# WALK_SPEED for its forced 1x playback to stay planted.
	var first: Dictionary = _walkers[0]
	_cruise_speed = WALK_CRUISE if str(first.get("clip", "")) != "" else Player3D.WALK_SPEED
	_speed = _cruise_speed
	_route_s = ROUTE_S_START
	_dir_s = -1
	_walk_state = "walk"
	_apply_formation()
	_set_anim_walk()


## Host API: a word signpost was tapped. The group decelerates to a stop,
## the learner turns and points at sign `sign_index`, holds while the word
## is listened to, then resumes walking. Repeat taps refresh the target and
## the hold. No-op once walking is disabled (completion tableau).
func stop_for_word(sign_index: int) -> void:
	if _walkers.is_empty() or not _walking_enabled:
		return
	if sign_index < 0 or sign_index >= SIGN_WORDS.size():
		return
	_learn_sign = sign_index
	_learn_hold = LEARN_HOLD_TIME
	_walk_state = "learn"


## Host API: enable/disable the walking loop. Disabling (completion)
## decelerates to a settled idle tableau; enabling resumes from rest.
func set_walking(enabled: bool) -> void:
	_walking_enabled = enabled
	if enabled:
		if _walk_state == "idle" and not _walkers.is_empty():
			_walk_state = "walk"
			_set_anim_walk()
	else:
		if _walk_state == "walk" or _walk_state == "turn":
			_walk_state = "learn"
			_learn_hold = 0.0
		elif _walk_state == "learn" and _speed <= 0.35:
			_walk_state = "idle"
			_set_anim_idle()


## Test hooks.
func walk_speed_now() -> float:
	return _speed


func route_s_now() -> float:
	return _route_s


func walk_state_name() -> String:
	return _walk_state


## One production Player3D rig in presentation mode: configure BEFORE tree
## entry (it only sets exports consumed in _ready), gameplay/physics fully
## disabled, looping idle after entry. Feet at the avatar origin (y=0 ground).
func _create_avatar(parent: Node3D, node_name: String, character_id: String,
		pos: Vector3, rot_y: float, backpack_variant: Color = Color(0, 0, 0, 0)) -> Player3D:
	var avatar: Player3D = Player3D.new()
	avatar.name = node_name
	VillageWorld.configure_avatar(avatar, character_id)
	if backpack_variant.a > 0.0:
		avatar.backpack_color = backpack_variant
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


## Host-driven visibility (portrait layouts hide the group behind the page).
func set_avatars_visible(visible_now: bool) -> void:
	_avatars_visible = visible_now
	_apply_avatar_visibility()
	_apply_update_mode()


func _apply_avatar_visibility() -> void:
	if learner_avatar != null and is_instance_valid(learner_avatar):
		learner_avatar.visible = _avatars_visible
		_set_avatar_playback(learner_avatar)
	for avatar: Player3D in companion_avatars:
		if avatar != null and is_instance_valid(avatar):
			avatar.visible = _avatars_visible
			_set_avatar_playback(avatar)
	if _face_light != null and is_instance_valid(_face_light):
		_face_light.visible = _avatars_visible


func _set_avatar_playback(avatar: Player3D) -> void:
	# Hidden rigs must not keep skinning (StudentVignette precedent); showing
	# resumes the current clip exactly where the walker state machine left it.
	if avatar == null or not is_instance_valid(avatar):
		return
	var ap: AnimationPlayer = avatar.find_child(
		"PrototypeAnimPlayer", true, false) as AnimationPlayer
	if ap != null:
		ap.playback_active = _avatars_visible


## Re-solves the camera pitch for the current container aspect so the
## learner's feet keep the same screen height at every aspect (KEEP_WIDTH
## already holds the horizontal framing). Yaw is preserved; the pitch walks
## onto the target over a few frames using the real projection, so no
## design-aspect constants can drift from the tuned camera. A token kept
## per call makes a resize storm collapse into the latest solve only.
func sync_backdrop() -> void:
	if _camera == null or learner_avatar == null or backdrop_viewport == null:
		return
	_sync_token += 1
	_pitch_solving = true
	_apply_update_mode()
	_solve_pitch(_sync_token)


## Keeps the SubViewport cheap while nothing in it moves: the walkers are the
## only animated content here, so a hidden group on a settled camera means the
## last rendered frame can simply be kept (UPDATE_ONCE). A pitch solve or a
## visible group needs live frames again (UPDATE_ALWAYS).
func _apply_update_mode() -> void:
	if backdrop_viewport == null:
		return
	backdrop_viewport.render_target_update_mode = (
		SubViewport.UPDATE_ALWAYS if _avatars_visible or _pitch_solving
		else SubViewport.UPDATE_ONCE)


func _solve_pitch(token: int) -> void:
	for attempt: int in 3:
		if token != _sync_token or not is_instance_valid(_camera):
			return
		if not is_inside_tree() or get_tree() == null:
			return
		await get_tree().process_frame
		if token != _sync_token or not is_instance_valid(_camera) \
				or learner_avatar == null or not is_instance_valid(learner_avatar):
			return
		var viewport_size: Vector2 = Vector2(backdrop_viewport.size)
		if viewport_size.x < 2.0 or viewport_size.y < 2.0:
			return
		# Fixed home anchor, NOT the (walking) learner: the camera framing
		# must stay still while the group walks the slab.
		var feet_world: Vector3 = LEARNER_HOME
		var feet_screen: Vector2 = _camera.unproject_position(feet_world)
		var frac_y: float = feet_screen.y / viewport_size.y
		var error: float = frac_y - FEET_SCREEN_Y
		if absf(error) < 0.004:
			_settle_backdrop()
			return
		var aspect: float = viewport_size.x / viewport_size.y
		var tan_v: float = tan(deg_to_rad(ROAD_CAMERA_HFOV) * 0.5) / maxf(aspect, 0.2)
		var vfov_rad: float = 2.0 * atan(tan_v)
		_camera.rotation = Vector3(_camera.rotation.x - error * vfov_rad, _base_yaw, 0.0)
	# Attempts exhausted: the last correction stands; notify anyway so any
	# projection-driven placement (the word signboards) uses the final pitch.
	if token == _sync_token and is_inside_tree():
		_settle_backdrop()


func _settle_backdrop() -> void:
	_pitch_solving = false
	_apply_update_mode()
	backdrop_settled.emit()


## Projects a world point (village/presentation space) to viewport fractions
## (x right, y down, 0..1 across the SubViewport). Returns (-1,-1) when the
## point is behind the camera or the camera is not ready. The host maps
## fractions through this component's container rect to place its 2D boards
## exactly over these 3D signs at any aspect.
func project_to_frac(world_pos: Vector3) -> Vector2:
	if _camera == null or backdrop_viewport == null or not is_instance_valid(_camera):
		return Vector2(-1.0, -1.0)
	if _camera.is_position_behind(world_pos):
		return Vector2(-1.0, -1.0)
	var viewport_size: Vector2 = Vector2(backdrop_viewport.size)
	if viewport_size.x < 2.0 or viewport_size.y < 2.0:
		return Vector2(-1.0, -1.0)
	var screen: Vector2 = _camera.unproject_position(world_pos)
	return Vector2(screen.x / viewport_size.x, screen.y / viewport_size.y)


## World-space centre of sign i's board face.
func sign_board_center(i: int) -> Vector3:
	return Vector3(SIGN_X, SIGN_BOARD_Y, SIGN_Z[i])


## World-space right vector of sign i's board (boards face the camera).
func sign_right(i: int) -> Vector3:
	var yaw: float = sign_yaw(i)
	return Vector3(cos(yaw), 0.0, -sin(yaw))


## Yaw that turns sign i's face (+Z local) toward the presentation camera.
func sign_yaw(i: int) -> float:
	return atan2(CAMERA_POS.x - SIGN_X, CAMERA_POS.z - SIGN_Z[i])


# -----------------------------------------------------------------------------
# Presentation-only environment balance + roadside dressing
# -----------------------------------------------------------------------------
# The instanced village brings its own WorldEnvironment/Sun from the .tscn.
# Tweaks below apply to DUPLICATES assigned back to this instance only (the
# embedded sub-resources may be shared with a live VillageWorld, and the
# village's own _ready already swept every cast_shadow off, so nothing here
# re-enables real shadows). Dressing lives under one named props root that is
# deliberately not in StaticMeshBatcher's STATIC_BATCH_ROOTS: no colliders,
# physics-disabled avatars, own_world_3d viewport. Deleting that one root
# reverts every addition.

func _apply_environment_tweaks() -> void:
	var world_env: WorldEnvironment = village.get_node_or_null("WorldEnvironment") \
		as WorldEnvironment
	if world_env != null and world_env.environment != null:
		var env: Environment = world_env.environment.duplicate() as Environment
		if env != null:
			env.ambient_light_energy = 0.40
			if env.sky != null:
				var sky: Sky = env.sky.duplicate() as Sky
				if sky != null and sky.sky_material is ProceduralSkyMaterial:
					var mat: ProceduralSkyMaterial = sky.sky_material.duplicate() \
						as ProceduralSkyMaterial
					if mat != null:
						mat.sky_top_color = Color(0.30, 0.60, 0.98)
						mat.sky_horizon_color = Color(0.80, 0.86, 0.92)
						mat.sky_curve = 0.06
						mat.ground_bottom_color = Color(0.30, 0.48, 0.30)
						mat.ground_horizon_color = Color(0.52, 0.68, 0.48)
						sky.sky_material = mat
				env.sky = sky
			world_env.environment = env
	var sun: DirectionalLight3D = village.get_node_or_null("Sun") as DirectionalLight3D
	if sun != null:
		sun.light_energy = 1.05


## Concrete sidewalk slabs beside both curbs, a zebra crossing on the asphalt
## in front of the learner group, and production planting/fences/palm filling
## the west verge (empty by design in the playable scatter) and the east
## roadside window the P1b camera opens up. `target` is the world the dressing
## belongs to: this presentation's hub village normally, or the LIVE village
## when the host screen runs player-controlled over ActivityOverlay (the
## host builds the identical dressing into the live world under its own root
## name and frees it on exit). Returns the props root.
func _build_roadside_dressing(target: Node3D = null, root_name: String = "RoadLearnPresentationProps", live_signs: bool = false) -> Node3D:
	var props: Node3D = Node3D.new()
	props.name = root_name
	var host: Node3D = target if target != null else village
	host.add_child(props)

	# West sidewalk: segments with expansion-joint gaps, top at SLAB_TOP_Y,
	# running from the foreground to the church walkway. Width 1.7 m ending
	# at x = -4.60 leaves a grass verge strip between slab and curb where the
	# word signposts stand -- path, signpost zone and road stay separate.
	# East twin balances the corridor in the right window.
	var concrete_a: Color = Color(0.60, 0.585, 0.515)
	var concrete_b: Color = Color(0.54, 0.52, 0.45)
	# Extended north to z=-53 (coverage to -54.96) so the live walking route
	# to the "said" sign at -48/-50 stays on continuous sidewalk; the seam
	# at z≈-27 hides under the church walkway.
	var west_z: Array[float] = [-5.0, -9.0, -13.0, -17.0, -21.0, -25.0,
		-29.0, -33.0, -37.0, -41.0, -45.0, -49.0, -53.0]
	for index: int in west_z.size():
		_add_box(props, "SidewalkWest%d" % index, Vector3(1.70, 0.06, 3.92),
			Vector3(-5.45, SLAB_TOP_Y - 0.03, west_z[index]),
			concrete_a if index % 2 == 0 else concrete_b)
	var east_z: Array[float] = [-17.0, -21.0, -25.0, -29.0, -33.0, -37.0, -41.0, -45.0, -49.0]
	for index: int in east_z.size():
		_add_box(props, "SidewalkEast%d" % index, Vector3(2.42, 0.06, 3.92),
			Vector3(5.09, SLAB_TOP_Y - 0.03, east_z[index]),
			concrete_b if index % 2 == 0 else concrete_a)

	# Zebra crossings beside the group and at the route's far end: production
	# ROAD_PAINT tone, thin slab proud of the centre-dash paint.
	var paint: Color = Color(0.95, 0.90, 0.74)
	var stripe_x: Array[float] = [-2.4, -1.2, 0.0, 1.2, 2.4]
	for index: int in stripe_x.size():
		_add_box(props, "CrossingStripe%d" % index, Vector3(0.55, 0.012, 1.9),
			Vector3(stripe_x[index], 0.042, -8.6), paint)
		_add_box(props, "CrossingStripeFar%d" % index, Vector3(0.55, 0.012, 1.9),
			Vector3(stripe_x[index], 0.042, -52.0), paint)

	# West planting (left window), kept clear of the slab and every avatar.
	_add_nature_prop(props, "bush_flowering", Vector3(-8.2, 0.0, -12.8), 0.7, 0.95)
	_add_nature_prop(props, "grass_tall", Vector3(-6.6, 0.0, -15.8), 2.1, 1.10)
	_add_nature_prop(props, "bush_common", Vector3(-9.5, 0.0, -18.5), 1.3, 1.0)
	_add_nature_prop(props, "fern", Vector3(-6.9, 0.0, -19.5), 0.4, 0.9)
	_add_nature_prop(props, "flower_group", Vector3(-7.0, 0.0, -22.5), 2.8, 1.0)
	_add_nature_prop(props, "tree_common_1", Vector3(-14.0, 0.0, -22.0), 1.0, 1.1)
	# West planting extension along the long route (clear of the church
	# nave strip z[-40.45,-24.6] west of the slab).
	_add_nature_prop(props, "bush_common", Vector3(-8.2, 0.0, -43.0), 1.0, 1.0)
	_add_nature_prop(props, "grass_tall", Vector3(-6.8, 0.0, -47.5), 2.1, 1.1)
	_add_nature_prop(props, "flower_group", Vector3(-7.4, 0.0, -50.5), 0.5, 1.0)
	_add_nature_prop(props, "fern", Vector3(-6.7, 0.0, -52.0), 1.4, 0.9)
	_add_nature_prop(props, "tree_common_1", Vector3(-13.0, 0.0, -47.0), 2.2, 1.1)

	# East roadside (right window under the P1b axis) + extension to the
	# store frontage, stopping clear of its crates/fence line.
	_add_nature_prop(props, "bush_flowering", Vector3(6.2, 0.0, -10.5), 0.5, 1.0)
	_add_nature_prop(props, "flower_group", Vector3(5.4, 0.0, -14.5), 1.9, 1.05)
	_add_nature_prop(props, "grass_tall", Vector3(7.0, 0.0, -17.5), 2.4, 1.1)
	_add_nature_prop(props, "bush_common", Vector3(6.4, 0.0, -24.5), 1.1, 1.0)
	_add_palm(props, Vector3(8.5, 0.0, -21.0), 0.8, 5.2)
	_add_nature_prop(props, "bush_common", Vector3(7.4, 0.0, -31.0), 2.6, 1.0)
	_add_nature_prop(props, "grass_tall", Vector3(7.2, 0.0, -36.5), 0.9, 1.1)
	_add_nature_prop(props, "flower_group", Vector3(6.9, 0.0, -41.0), 1.7, 1.0)
	_add_nature_prop(props, "bush_flowering", Vector3(7.6, 0.0, -45.5), 2.9, 0.95)
	_add_palm(props, Vector3(8.8, 0.0, -33.0), 2.1, 5.2)

	# Wooden fence runs from the production village kit (2.06 m panels),
	# length along z east of the east slab, and a short west-north run behind
	# the slab in front of the church lawn.
	_add_fence_run(props, 6.4, [-13.5, -15.6, -17.7, -19.8, -21.9,
		-24.0, -26.1, -28.2, -30.3, -32.4, -34.5, -36.6, -38.7, -40.8, -42.9, -45.0, -47.1])
	_add_fence_run(props, -7.6, [-20.5, -22.6])

	_build_word_signs(props, SIGN_Z_LIVE if live_signs else SIGN_Z)

	for node: Node in props.find_children("*", "GeometryInstance3D", true, false):
		(node as GeometryInstance3D).cast_shadow = \
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return props


func _add_box(parent: Node3D, node_name: String, box_size: Vector3, pos: Vector3,
		colour: Color) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = box_size
	mi.mesh = mesh
	mi.material_override = WorldBuildingKit.flat_material(colour)
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


## One production nature prop, placed exactly as the village scatter places
## them (origin at base, yaw, uniform scale); scenery only, no collider.
func _add_nature_prop(parent: Node3D, key: String, pos: Vector3, yaw: float,
		scale_value: float) -> void:
	var packed: PackedScene = ModelLibrary.nature(key)
	if packed == null:
		push_warning("Road3DPresentation: nature prop '%s' unavailable." % key)
		return
	var instance: Node3D = packed.instantiate() as Node3D
	if instance == null:
		push_warning("Road3DPresentation: nature prop '%s' did not instantiate." % key)
		return
	instance.name = "Dressing_%s" % key
	instance.position = pos
	instance.rotation.y = yaw
	instance.scale = Vector3.ONE * scale_value
	parent.add_child(instance)


## The farm coconut palm scaled to a measured target height the way
## PhilippineFarm._place_imported does it (bounds-centred holder).
func _add_palm(parent: Node3D, pos: Vector3, yaw: float, target_height: float) -> void:
	var packed: PackedScene = ModelLibrary.farm_imported("coconut_palm")
	if packed == null:
		push_warning("Road3DPresentation: coconut palm unavailable.")
		return
	var bounds: AABB = ModelLibrary.bounds_of(packed)
	var inst: Node3D = packed.instantiate() as Node3D
	if inst == null:
		push_warning("Road3DPresentation: coconut palm did not instantiate.")
		return
	var centre: Vector3 = bounds.get_center()
	inst.position = Vector3(-centre.x, -bounds.position.y, -centre.z)
	var holder: Node3D = Node3D.new()
	holder.name = "Dressing_coconut_palm"
	holder.add_child(inst)
	holder.position = pos
	holder.rotation.y = yaw
	if bounds.size.y > 0.01:
		holder.scale = Vector3.ONE * (target_height / bounds.size.y)
	parent.add_child(holder)


func _add_fence_run(parent: Node3D, x: float, centres_z: Array) -> void:
	var packed: PackedScene = ModelLibrary.village("prop_fence")
	if packed == null:
		push_warning("Road3DPresentation: wooden fence unavailable.")
		return
	var centre_y: float = ModelLibrary.bounds_of(packed).get_center().y
	for z: float in centres_z:
		WorldBuildingKit.place_centred(parent, "prop_fence",
			Vector3(x, centre_y, float(z)), PI * 0.5)


## The learner points her free (screen-right) arm toward the signposts, the
## reference gesture. World target converts to skeleton space every frame, so
## set-once is correct for a static rig (School precedent). Learner only:
## three pointing arms would read as clutter.
func _attach_learner_arm(avatar: Player3D) -> void:
	if avatar == null or not is_instance_valid(avatar):
		return
	var skeleton: Skeleton3D = ModelLibrary.find_node_of_class(avatar, "Skeleton3D") \
		as Skeleton3D
	if skeleton == null:
		return
	_learner_arm = ArmPose.new()
	_learner_arm.name = "LearnerArmPose"
	# Belt-and-braces: never raise the arm at attach; the host's gesture
	# state machine owns activation (School precedent).
	_learner_arm.active_pose = false
	_learner_arm.skeleton = skeleton
	_learner_arm.side = "Left"
	_learner_arm.target_world = LEARNER_POS + Vector3(2.6, 2.05, 0.35)
	avatar.add_child(_learner_arm)


## The five word signposts as physical 3D roadside signs on the grass verge
## (x = SIGN_X, between the slab's east edge and the curb): wooden post,
## dark backing board, coloured face and a Label3D word, each grounded with
## a contact disc and turned to face the presentation camera. The host's 2D
## hitboards are projected onto these faces every settle/resize; the 3D
## board is the visual anchor (its post/shadow/depth), the 2D board carries
## the Grade-3-readable word and speaker chip at a clamped minimum size.
func _build_word_signs(parent: Node3D, zlist: Array = []) -> void:
	var wood_dark: Color = Color(0.35, 0.22, 0.11)
	var post_wood: Color = Color(0.46, 0.28, 0.12)
	for i: int in SIGN_WORDS.size():
		var holder: Node3D = Node3D.new()
		holder.name = "WordSign_%s" % SIGN_WORDS[i]
		var sz: float = float(zlist[i]) if zlist.size() > i else SIGN_Z[i]
		holder.position = Vector3(SIGN_X, 0.0, sz)
		holder.rotation.y = atan2(CAMERA_POS.x - SIGN_X, CAMERA_POS.z - sz)
		parent.add_child(holder)
		_add_box(holder, "Post", Vector3(0.16, SIGN_BOARD_Y + 0.35, 0.16),
			Vector3(0.0, (SIGN_BOARD_Y + 0.35) * 0.5 - 0.05, -0.10), post_wood)
		_add_box(holder, "Backing", Vector3(SIGN_BOARD_W + 0.16, SIGN_BOARD_H + 0.16, 0.07),
			Vector3(0.0, SIGN_BOARD_Y, -0.055), wood_dark)
		_add_box(holder, "Face", Vector3(SIGN_BOARD_W, SIGN_BOARD_H, 0.09),
			Vector3(0.0, SIGN_BOARD_Y, 0.0), SIGN_COLORS[i])
		var label: Label3D = Label3D.new()
		label.name = "WordLabel"
		label.text = SIGN_WORDS[i]
		label.font_size = 128
		label.pixel_size = 0.0048
		label.modulate = Color(0.16, 0.10, 0.05)
		label.outline_size = 0
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.position = Vector3(0.0, SIGN_BOARD_Y, 0.08)
		holder.add_child(label)
		_add_ground_disc(holder, Vector3(0.0, 0.015, 0.0), 0.55)


func _add_ground_disc(parent: Node3D, pos: Vector3, radius: float) -> void:
	var disc: MeshInstance3D = MeshInstance3D.new()
	disc.name = "GroundDisc"
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius * 1.05
	mesh.height = 0.03
	mesh.radial_segments = 24
	disc.mesh = mesh
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.14, 0.24, 0.07, 0.34)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc.material_override = mat
	disc.position = pos
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(disc)


# -----------------------------------------------------------------------------
# Bounded sidewalk walking (manual translation + cadence-matched playback)
# -----------------------------------------------------------------------------
# Player3D's own locomotion (_update_animation/_lock_cadence) only runs under
# physics, which presentation rigs deliberately disable. Instead the group
# translates manually along fixed lanes and every frame sets the stroll
# clip's speed_scale = clamp(speed/authored, 0.45, 3.0) -- the same formula
# _lock_cadence uses -- so the planted foot stays planted through every
# acceleration, deceleration and cruise. Nothing in Player3D runs _process,
# so nothing fights manual playback; _current_clip goes stale while physics
# stays off (never flip simulate_physics on these rigs without re-syncing
# via play_idle/play_walk first).
#
# State flow: walk (ping-pong the bounded route, pause-turn at each end)
#   -> learn (board tap: decelerate, learner turns + points at the sign,
#      hold through the listening, then resume) -> walk. Completion calls
# set_walking(false): the same decel lands in "idle" and stays.

func _process(delta: float) -> void:
	if _walkers.is_empty() or not _avatars_visible:
		# Portrait hides the rigs: freeze the machine in place (invisible
		# mid-stride is never seen; positions resume coherently).
		return
	delta = minf(delta, 0.05)
	match _walk_state:
		"walk":
			_speed = move_toward(_speed, _cruise_speed, WALK_ACCEL * delta)
			_route_s += float(_dir_s) * _speed * delta
			_update_anim_speeds()
			_yaw_walkers(_travel_yaw(), delta, -1)
			if (_dir_s > 0 and _route_s >= ROUTE_S_MAX) \
					or (_dir_s < 0 and _route_s <= ROUTE_S_MIN):
				_walk_state = "turn"
				_turn_phase = 0
				_turn_t = 0.0
		"turn":
			if _turn_phase == 0:
				_speed = move_toward(_speed, 0.0, WALK_ACCEL * delta)
				_route_s += float(_dir_s) * _speed * delta
				_update_anim_speeds()
				if _speed <= 0.35:
					_speed = 0.0
					_set_anim_idle()
					_turn_phase = 1
					_turn_t = 0.0
					_turn_from_yaw = _travel_yaw()
					_turn_to_yaw = _turn_from_yaw + PI
			else:
				_turn_t += delta / TURN_TIME
				var t: float = smoothstep(0.0, 1.0, minf(_turn_t, 1.0))
				var yaw_now: float = lerp_angle(_turn_from_yaw, _turn_to_yaw, t)
				for w: Dictionary in _walkers:
					var rig: Player3D = w["rig"] as Player3D
					rig.rotation.y = yaw_now + float(w["yaw_delta"])
				if _turn_t >= 1.0:
					_dir_s = -_dir_s
					_walk_state = "walk"
					_set_anim_walk()
		"learn":
			if _speed > 0.35:
				# Decelerating along current heading; cadence follows speed.
				_speed = move_toward(_speed, 0.0, WALK_ACCEL * delta)
				_route_s += float(_dir_s) * _speed * delta
				_update_anim_speeds()
				_yaw_walkers(_travel_yaw(), delta, -1)
			else:
				if _speed > 0.0:
					_speed = 0.0
					_set_anim_idle()
				_yaw_walkers(_travel_yaw(), delta, _learn_sign)
				_learn_hold -= delta
				if _learn_hold <= 0.0:
					if _walking_enabled:
						_walk_state = "walk"
						_set_anim_walk()
					else:
						_walk_state = "idle"
	_apply_formation()
	_update_arm()


func _travel_yaw() -> float:
	return PI if _dir_s > 0 else 0.0


## Writes every rig's transform from the shared route coordinate: fixed lane
## x, z = home_z - s. Formation offsets are world-fixed (no rotation of the
## group), so the slab bounds hold at every heading. Also follows the
## learner's face light.
func _apply_formation() -> void:
	for w: Dictionary in _walkers:
		var rig: Player3D = w["rig"] as Player3D
		if rig != null and is_instance_valid(rig):
			rig.position = Vector3(
				float(w["lane_x"]), SLAB_TOP_Y, float(w["base_z"]) - _route_s)
	if _face_light != null and learner_avatar != null and is_instance_valid(learner_avatar):
		_face_light.position = learner_avatar.position + Vector3(0.6, 2.2, 1.8)


## Yaw chase: everyone follows the travel heading (+ spawn splay); in a
## stopped learn hold the learner instead turns to face the tapped sign.
func _yaw_walkers(travel_yaw: float, delta: float, learn_sign: int) -> void:
	for w: Dictionary in _walkers:
		var rig: Player3D = w["rig"] as Player3D
		if rig == null or not is_instance_valid(rig):
			continue
		var target: float = travel_yaw + float(w["yaw_delta"])
		if bool(w["learner"]) and learn_sign >= 0 and learn_sign < SIGN_WORDS.size():
			var sp: Vector3 = sign_board_center(learn_sign)
			target = atan2(sp.x - rig.position.x, sp.z - rig.position.z)
		rig.rotation.y = lerp_angle(rig.rotation.y, target, minf(1.0, 5.0 * delta))


## Pointing arm follows the learning state, never the walk swing: active
## only while stopped to listen, aimed at the tapped sign's real board
## centre; released while walking so the stroll swing shows through.
func _update_arm() -> void:
	if _learner_arm == null or not is_instance_valid(_learner_arm):
		return
	if _walk_state == "learn" and _speed <= 0.35 and _learn_sign >= 0 \
			and _learn_sign < SIGN_WORDS.size():
		_learner_arm.active_pose = true
		_learner_arm.target_world = sign_board_center(_learn_sign)
	else:
		_learner_arm.active_pose = false


## Starts the stroll gait on every rig (transition call only -- calling
## play_* per frame would fight the manual speed_scale). Rigs without a
## stroll clip fall back to the public travel-walk API, whose forced 1x
## playback is cadence-correct at exactly WALK_SPEED (the cruise then).
func _set_anim_walk() -> void:
	for w: Dictionary in _walkers:
		var rig: Player3D = w["rig"] as Player3D
		if rig == null or not is_instance_valid(rig):
			continue
		var clip: String = str(w["clip"])
		var ap: AnimationPlayer = w["ap"] as AnimationPlayer
		if clip != "" and ap != null:
			if ap.current_animation != clip:
				var anim: Animation = ap.get_animation(clip)
				if anim != null and anim.loop_mode != Animation.LOOP_LINEAR:
					anim.loop_mode = Animation.LOOP_LINEAR
				ap.play(clip, Player3D.ANIM_BLEND)
			# Direct play() bypasses Player3D._try_play, leaving its
			# _current_clip stale -- which would make a later play_idle()
			# a no-op ("already idle"). Resync it to the clip we started.
			rig.set("_current_clip", clip)
			ap.speed_scale = clampf(_speed / float(w["authored"]),
				Player3D.CADENCE_MIN, Player3D.WALK_CLIP_MAX_RATE)
			w["anim_mode"] = 1
		else:
			rig.play_walk()
			w["anim_mode"] = 2


func _set_anim_idle() -> void:
	for w: Dictionary in _walkers:
		var rig: Player3D = w["rig"] as Player3D
		if rig != null and is_instance_valid(rig) and int(w["anim_mode"]) != 0:
			rig.play_idle()
			w["anim_mode"] = 0


## Mirrors Player3D._lock_cadence for manually driven rigs: playback rate
## follows ground speed so the planted foot never slides, in cruise and
## through every ramp.
func _update_anim_speeds() -> void:
	for w: Dictionary in _walkers:
		if int(w["anim_mode"]) != 1:
			continue
		var ap: AnimationPlayer = w["ap"] as AnimationPlayer
		if ap != null and is_instance_valid(ap):
			ap.speed_scale = clampf(_speed / float(w["authored"]),
				Player3D.CADENCE_MIN, Player3D.WALK_CLIP_MAX_RATE)
