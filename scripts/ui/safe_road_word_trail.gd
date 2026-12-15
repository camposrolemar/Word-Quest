class_name SafeRoadWordTrail
extends Control
## Session 2 - ROAD / Activity 1 LEARN: The Safe Road Word Trail.
##
## One landscape learning screen, exactly as the reference composition: wooden
## destination/title board (upper left), numbered instructions with a pink
## REMEMBER strip (upper right), and the Progress Path with its Words
## Practiced counter (bottom strip). The five colour word signposts are REAL
## 3D roadside signs standing in a receding sequence on the grass verge
## beside the sidewalk (posts off the path, boards off the asphalt, road
## open); their 2D hitboards are camera-projected onto the 3D faces, so the
## row staggers with road perspective instead of forming a horizontal
## barricade. Everything essential is visible at once -- no intro gate,
## no scrolling in landscape, no quiz. Tapping a signpost speaks its word in
## the one consistent female voice and marks that word practiced; tapping the
## round speaker chip on a signpost only replays the pronunciation and changes
## nothing else (no answer is ever filled, selected or navigated to). When all
## five words (we, can, help, said, and) are practiced the counter reads 5 / 5
## and a completion panel celebrates the learner.
##
## Behind the 2D interface runs the persistent Road3DPresentation: the actual
## production VillageWorld (hub_mode scenery: road, sidewalk edge, houses,
## trees, lighting) in its own SubViewport with the learner's real Player3D
## rig and companions on the west shoulder -- built once in _ready and never
## freed by page rebuilds, like the Gym/Libuacan/School presentations.
##
## Voice: ONE consistent female speaker (Microsoft Zira recordings in the
## simulate bank, which already contain all five words). `_speak_word_female`
## plays that recording when present, else explicitly female-selected device
## TTS, fail-closed. The generic speak_word path (Joanna bank / arbitrary
## first TTS voice) is never used here, so no male voice can sound.
##
## Completion records through the existing convention only:
##   GameState.record_word_trail_step("road", "step1", 5, 5, [])
## plus the additive `word_trail["road_activity1_learn"]` record this screen
## has always written. The canonical record is skipped when step1 is already
## completed under an older total, so a legacy 20-item record is never
## rewritten as a nonsensical 20/5. It deliberately never calls
## record_attempt(): LEARN awards no stars and unlocks nothing.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")
const WordTrailAudio = preload("res://scripts/ui/word_trail_audio.gd")
const WQStyles = preload("res://scripts/ui/word_quest_styles.gd")
const WQType = preload("res://resources/ui/theme/WordQuestTypography.gd")

const WORD_TRAIL_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"
const ART_ARROW: Texture2D = preload("res://assets/art/word_corner/clue_arrow.svg")

const LOCATION_ID: String = "road"
const STEP_ID: String = "step1"

const TARGETS: Array[String] = ["we", "can", "help", "said", "and"]
const DESTINATION_TEXT: String = "DESTINATION: ROAD"
const TITLE_TEXT: String = "The Safe Road Word Trail"
const TITLE_LINE_1: String = "The Safe Road"
const TITLE_LINE_2: String = "Word Trail"
const HOME_TEXT: String = "HOME"

## The six instructions, in order, exactly as specified. The UI adds the
## colourful numbered circles; the sentences themselves carry no numbers here.
const INSTRUCTIONS: Array[String] = [
	"Look at the word signposts along the village road.",
	"Tap each signpost to hear the word.",
	"Read the word aloud or repeat it after the app.",
	"Practice all five target words: we, can, help, said, and.",
	"Follow the progress path to see how many words you have practiced.",
	"Complete the activity and do your best to learn all five words!",
]
## Pink reminder strip, exact wording (heading + sentence).
const REMINDER_TEXT: String = (
	"REMEMBER: Stay on the safe walking path with Jelian and her friends while learning new words. "
	+ "Enjoy your word adventure!")
const REMINDER_HEADING: String = "REMEMBER:"
const REMINDER_BODY: String = (
	"Stay on the safe walking path with Jelian and her friends while learning new words. Enjoy your word adventure!")

const COMPLETION_MESSAGE: String = "Wonderful! You practiced all five words!"

## One identity colour per signpost, in target order: we orange/yellow,
## can blue, help red, said green, and purple. The progress marker for a word
## carries the same colour, so colour links signpost to trail position.
const SIGNPOST_COLORS: Array[Color] = [
	Color(0.96, 0.66, 0.26), Color(0.30, 0.60, 0.92), Color(0.94, 0.42, 0.40),
	Color(0.42, 0.76, 0.42), Color(0.68, 0.52, 0.90),
]
const INSTRUCTION_COLORS: Array[Color] = [
	Color(0.20, 0.58, 0.85), Color(0.30, 0.68, 0.36), Color(0.95, 0.62, 0.18),
	Color(0.62, 0.40, 0.84), Color(0.90, 0.40, 0.62), Color(0.16, 0.62, 0.62),
]

const INK: Color = Color(0.18, 0.12, 0.07)
const INK_SOFT: Color = Color(0.42, 0.30, 0.18)
const CREAM: Color = Color(1.0, 0.98, 0.92)
const WOOD_DARK: Color = Color(0.27, 0.15, 0.07)
const GREEN: Color = Color(0.20, 0.58, 0.30)
const GREEN_DEEP: Color = Color(0.16, 0.46, 0.20)
const RED: Color = Color(0.72, 0.26, 0.24)
const SPEAKER_BLUE: Color = Color(0.16, 0.45, 0.85)

## Test hooks.
static var suppress_navigation: bool = false

## Public state for regression tests.
var practiced: Array[String] = []
var completed: bool = false
var completion_recorded: bool = false
var last_audio_word: String = ""
var last_audio_ok: bool = false
var last_tapped: String = ""
var home_press_count: int = 0
var speaker_press_count: int = 0
var signpost_press_count: int = 0
var layout_metrics: Dictionary = {}

var _status_label: Label = null
var _practice_count_label: Label = null
var _completion_panel: PanelContainer = null
var _completion_practiced_label: Label = null
var _signposts: Array[Button] = []
var _speakers: Array[Button] = []
var _markers: Array[Control] = []
var _posts_layer: SignpostPostsLayer = null
var _instructions_panel: PanelContainer = null
## Projected sign geometry (host px) fed to the posts layer's _draw:
## [{center: Vector2, ground: Vector2, width: float}] per sign, -1-indexed
## entries skipped when a sign is behind the camera.
var _sign_screen: Array = []
var _speaker_tween: Tween = null
## Persistent 3D presentation backdrop (Road3DPresentation, built once in
## _ready, never freed by _clear): the actual production village + road in a
## dedicated SubViewport behind the 2D page.
var _presentation: Road3DPresentation = null

## Live player-controlled mode: when this screen is hosted by ActivityOverlay
## over the real VillageWorld, the learner personally walks the live Player3D
## along the sidewalk (keyboard + own joystick, follow camera), companions
## trail behind, and the same dressing/signs are built into the live world.
## Detected BEFORE any presentation is built; standalone/test launches fall
## back to the presentation vignette exactly as before.
var _live_mode: bool = false
var _live_overlay: ActivityOverlay3D = null
var _live_village: Node3D = null
var _live_player: Player3D = null
var _live_rig: FollowCamera3D = null
var _live_camera: Camera3D = null
var _live_helper: Road3DPresentation = null
var _live_props: Node3D = null
var _joystick: TouchDirectionPad = null
var _camera_control: TouchCameraControl = null
var _live_arm: ArmPose = null
## Timed pointing gesture (live mode): set on board tap, released on expiry
## or when the player walks off. Proximity alone never raises the arm.
var _live_point_sign: int = -1
var _live_point_t: float = 0.0
var _instructions_expanded: bool = true
var _steps_box: VBoxContainer = null
var _reminder_panel: PanelContainer = null
var _instructions_toggle: Button = null
var _prev_rig_offset: Vector3 = Vector3.ZERO
var _prev_look_offset: Vector3 = Vector3.ZERO
var _rig_framing_changed: bool = false
var _prev_min_pitch: float = 8.0
var _prev_max_pitch: float = 68.0
var _prev_min_zoom: float = 2.5
var _live_yaw_center: float = 0.588
## Follower companions: [{rig, ap, clip, authored, lag, lat, splay, anim_mode, speed}]
var _followers: Array = []
var _trail: Array[Vector3] = []
var _trail_timer: float = 0.0

## Sidewalk corridor clamp for the live player (capsule r=0.35 stays fully
## on the slab x[-6.30,-4.60] and clear of the fallen-tree roadblock line
## z=-20, whose invisible gate arms seal the road until ROAD step4).
## Corridor: x max -5.25 keeps the capsule (r0.35) clear of the fallen-tree
## root plate (west face -4.80) at the z=-20 line; z min -52 reaches the
## "said" sign on foot (the two invisible gate arms are suppressed for this
## activity only -- see _enter_live_mode); z max -12 keeps the receding
## signboards separated on the south walk-back (camera-verified bound).
const CORRIDOR_X_MIN: float = -5.90
const CORRIDOR_X_MAX: float = -5.25
const CORRIDOR_Z_MIN: float = -52.0
const CORRIDOR_Z_MAX: float = -12.0
const PROXIMITY_HINT_DIST: float = 5.0


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	_live_mode = _detect_live_village()
	if _live_mode:
		_instructions_expanded = false
		_enter_live_mode()
	else:
		_make_road_presentation()
	_rebuild()
	if not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)


func _exit_tree() -> void:
	WordTrailAudio.stop()
	if _live_mode:
		_exit_live_mode()


## Android can background the app with the activity still in the tree; stop the
## platform speech channel explicitly because no _exit_tree runs in that case.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		WordTrailAudio.stop()
		if _live_mode:
			if _joystick != null and is_instance_valid(_joystick):
				_joystick.release_all()
			if _live_player != null and is_instance_valid(_live_player):
				_live_player.external_direction = Vector2.ZERO


func _on_viewport_resized() -> void:
	_rebuild()


# -----------------------------------------------------------------------------
# 3D road presentation (shared Road3DPresentation component; host wrappers only)
# -----------------------------------------------------------------------------

func _make_road_presentation() -> void:
	_presentation = Road3DPresentation.new()
	_presentation.name = "Road3DBackdrop"
	add_child(_presentation)
	_presentation.build()
	# Every time the presentation camera pitch settles (build, resize), the
	# projected signpost hitboards are re-placed over their 3D faces.
	if not _presentation.backdrop_settled.is_connected(_place_signposts):
		_presentation.backdrop_settled.connect(_place_signposts)


func _sync_road_backdrop() -> void:
	if _presentation == null:
		return
	_presentation.set_avatars_visible(not _portrait())
	_presentation.sync_backdrop()


# -----------------------------------------------------------------------------
# Live player-controlled mode (hosted over the real VillageWorld)
# -----------------------------------------------------------------------------

## Fail-closed detection: only a screen hosted by an OPEN ActivityOverlay
## whose village is the live (non-hub_mode) world with a Player enters live
## mode. Standalone launches and the test harness keep the presentation.
func _detect_live_village() -> bool:
	var ov: ActivityOverlay3D = get_parent() as ActivityOverlay3D
	if ov == null or not ov.is_open():
		return false
	if ov.hosted_screen() != scene_file_path:
		return false
	var vil: Node3D = ov.get_parent() as Node3D
	if vil == null or bool(vil.get("hub_mode")):
		return false
	var pl: Player3D = vil.get_node_or_null("Player") as Player3D
	if pl == null:
		return false
	var rig: FollowCamera3D = vil.get_node_or_null("CameraRig") as FollowCamera3D
	var cam: Camera3D = rig.get_node_or_null("Camera3D") as Camera3D if rig != null else null
	if cam == null:
		return false
	_live_overlay = ov
	_live_village = vil
	_live_player = pl
	_live_rig = rig
	_live_camera = cam
	return true


## Builds the same dressing into the LIVE village, spawns follower companions
## behind the player, attaches the pointing arm, enables player control
## (stroll gear, jump off), and creates this screen's own joystick + camera
## look control (the village HUD's instances stay hidden/disabled and their
## signal handlers early-return while the overlay is open).
func _enter_live_mode() -> void:
	GameInput.install()
	_live_helper = Road3DPresentation.new()
	var existing: Node = _live_village.get_node_or_null("RoadLearnLiveProps")
	if existing != null:
		_live_village.remove_child(existing)
		existing.free()
	_live_props = _live_helper._build_roadside_dressing(_live_village, "RoadLearnLiveProps", true)
	var ppos: Vector3 = _live_player.global_position
	var learner_id: String = str(GameState.character_id).strip_edges().to_lower()
	if learner_id.is_empty():
		learner_id = "girl"
	var boy_pack: Color = Color(0.85, 0.45, 0.15) if learner_id == "boy" else Color(0, 0, 0, 0)
	var spawn_yaw: float = _live_player.rotation.y
	var boy: Player3D = _live_helper._create_avatar(_live_village, "FollowerBoy", "boy",
		Vector3(ppos.x - 0.85, Road3DPresentation.SLAB_TOP_Y, ppos.z - 1.7),
		spawn_yaw - 0.04, boy_pack)
	var girl: Player3D = _live_helper._create_avatar(_live_village, "FollowerGirl", "girl",
		Vector3(ppos.x - 1.03, Road3DPresentation.SLAB_TOP_Y, ppos.z - 2.5),
		spawn_yaw - 0.08, Color(0.55, 0.40, 0.80))
	_live_helper._attach_learner_arm(_live_player)
	_live_arm = _live_helper.get("_learner_arm") as ArmPose
	_trail.clear()
	for i: int in 48:
		_trail.append(ppos)
	_followers.clear()
	_register_follower(boy, 1.7, -0.55, -0.04)
	_register_follower(girl, 2.6, -0.95, -0.08)
	_live_player.control_enabled = true
	_live_player.simulate_physics = true
	_live_player.external_walk = true
	_live_player.jump_enabled = false
	_live_player.external_direction = Vector2.ZERO
	_live_player.external_jump = false
	_live_player.velocity = Vector3.ZERO
	# Open the Step-4 gate's invisible arms for this activity only (tree and
	# root stay solid; village flag cleared atomically on overlay close).
	if _live_village.has_method("set_road_gate_arms_suppressed"):
		_live_village.call("set_road_gate_arms_suppressed", true)
	else:
		push_warning("SafeRoadWordTrail live mode: village gate suppression API missing")
	# Frame like the presentation camera (south-east of the learner, looking
	# north-west along the road) so the five signs spread in perspective
	# instead of stacking at the vanishing point behind the instructions.
	# Pitch is boxed to [16,30]deg and zoom floored at 9 m: below pitch 30
	# the receding boards lose some vertical separation only at the extreme
	# yaw corner, while pitch 30+ lifts them behind the instructions panel
	# (projection grid + capture check); zooming in past ~8 m collapses
	# them onto the vanishing point. Authored limits restored on exit.
	if _live_rig != null and is_instance_valid(_live_rig):
		_prev_rig_offset = _live_rig.offset
		_prev_look_offset = _live_rig.look_offset
		_prev_min_pitch = _live_rig.min_pitch_degrees
		_prev_max_pitch = _live_rig.max_pitch_degrees
		_prev_min_zoom = _live_rig.min_zoom_distance
		_live_rig.min_pitch_degrees = 16.0
		_live_rig.max_pitch_degrees = 30.0
		_live_rig.min_zoom_distance = 9.0
		_live_rig.offset = Vector3(7.0, 2.4, 10.5)
		_live_rig.refresh_default_pose()
		_live_rig.snap_to_target()
		_live_yaw_center = _live_rig.orbit_yaw
		_rig_framing_changed = true
	_build_live_controls()


func _register_follower(rig: Player3D, lag: float, lat: float, splay: float) -> void:
	if rig == null or not is_instance_valid(rig):
		return
	var clip: String = rig.stroll_clip()
	var authored: float = rig.authored_speed(clip) if clip != "" else 0.0
	if authored <= 0.01:
		authored = Player3D.STROLL_SPEED if clip != "" else Player3D.WALK_SPEED
	_followers.append({
		"rig": rig,
		"ap": rig.find_child("PrototypeAnimPlayer", true, false) as AnimationPlayer,
		"clip": clip,
		"authored": authored,
		"lag": lag,
		"lat": lat,
		"splay": splay,
		"anim_mode": 1,
		"speed": 0.0,
	})


func _build_live_controls() -> void:
	_joystick = TouchDirectionPad.new()
	_joystick.name = "RoadJoystick"
	_joystick.apply_layout(72.0, 16.0)
	var strip_px: float = UIKit.px(_lv(64.0, 54.0, 44.0) + 22.0)
	var extent: float = _joystick.extent()
	_joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_joystick.offset_left = UIKit.px(20.0)
	_joystick.offset_right = _joystick.offset_left + extent
	_joystick.offset_bottom = -(strip_px + UIKit.px(14.0))
	_joystick.offset_top = _joystick.offset_bottom - extent
	add_child(_joystick)
	_camera_control = TouchCameraControl.new()
	_camera_control.name = "RoadCameraLook"
	UIKit.full_rect(_camera_control)
	_camera_control.look.connect(func(d: Vector2) -> void:
		if _live_rig != null and is_instance_valid(_live_rig):
			_live_rig.look_by_pixels(d)
			# Synchronous yaw box (see _process): clamp inside the input
			# handling itself so no unclamped frame is ever presented.
			var rel: float = wrapf(_live_rig.orbit_yaw - _live_yaw_center, -PI, PI)
			_live_rig.orbit_yaw = _live_yaw_center + clampf(rel, -0.200, 0.200))
	_camera_control.zoom.connect(func(f: float) -> void:
		if _live_rig != null and is_instance_valid(_live_rig):
			_live_rig.zoom_by_factor(f))
	add_child(_camera_control)


## Symmetric teardown. The overlay-close path restores the player itself
## (village _on_overlay_closed) BEFORE this screen is freed, so flags are
## only re-frozen when the overlay is still open (hosted swap to the hub).
func _exit_live_mode() -> void:
	if _joystick != null and is_instance_valid(_joystick):
		_joystick.release_all()
	if _live_village != null and is_instance_valid(_live_village) \
			and _live_village.has_method("set_road_gate_arms_suppressed"):
		# Idempotent: the close case already cleared + guard-repositioned in
		# the village handler; the swap case clears here while still frozen.
		_live_village.call("set_road_gate_arms_suppressed", false)
	if _rig_framing_changed and _live_rig != null and is_instance_valid(_live_rig):
		_live_rig.min_pitch_degrees = _prev_min_pitch
		_live_rig.max_pitch_degrees = _prev_max_pitch
		_live_rig.min_zoom_distance = _prev_min_zoom
		_live_rig.offset = _prev_rig_offset
		_live_rig.look_offset = _prev_look_offset
		_live_rig.refresh_default_pose()
		_live_rig.snap_to_target()
		_rig_framing_changed = false
	if _live_player != null and is_instance_valid(_live_player):
		if _live_overlay != null and is_instance_valid(_live_overlay) and _live_overlay.is_open():
			_live_player.control_enabled = false
			_live_player.simulate_physics = false
			_live_player.external_direction = Vector2.ZERO
			_live_player.external_jump = false
			_live_player.external_walk = false
			_live_player.external_jog = false
			_live_player.external_sprint = false
			_live_player.velocity = Vector3.ZERO
			_live_player.jump_enabled = true
		var arm_node: Node = _live_player.get_node_or_null("LearnerArmPose")
		if arm_node != null:
			arm_node.queue_free()
	for entry: Dictionary in _followers:
		var rig: Player3D = entry.get("rig") as Player3D
		if rig != null and is_instance_valid(rig):
			rig.queue_free()
	_followers.clear()
	if _live_props != null and is_instance_valid(_live_props):
		_live_props.queue_free()
	_live_props = null


func _process(delta: float) -> void:
	if not _live_mode:
		return
	if _live_player == null or not is_instance_valid(_live_player):
		return
	delta = minf(delta, 0.05)
	# Hosted feed (village _process is gated while the overlay is open):
	# joystick direction + camera yaw + stroll intent re-assertion.
	_live_player.external_direction = _joystick.direction() \
		if _joystick != null and is_instance_valid(_joystick) else Vector2.ZERO
	_live_player.external_walk = true
	if _live_rig != null and is_instance_valid(_live_rig):
		# Yaw box around the establishing view (+-0.200 rad): outside it the
		# camera looks along the road and the five boards stack onto the
		# vanishing point. Belt-and-braces beside the synchronous clamp in
		# the look lambda (also keeps the movement basis inside the box).
		var rel_yaw: float = wrapf(_live_rig.orbit_yaw - _live_yaw_center, -PI, PI)
		_live_rig.orbit_yaw = _live_yaw_center + clampf(rel_yaw, -0.200, 0.200)
		_live_player.camera_yaw = _live_rig.orbit_yaw
	_trail_timer += delta
	if _trail_timer >= 0.08:
		_trail_timer = 0.0
		_trail.append(_live_player.global_position)
		while _trail.size() > 90:
			_trail.pop_front()
	_update_followers(delta)
	_update_live_arm(delta)
	_place_live_signs()


func _physics_process(_delta: float) -> void:
	if not _live_mode or _live_player == null or not is_instance_valid(_live_player):
		return
	var pos: Vector3 = _live_player.global_position
	var cx: float = clampf(pos.x, CORRIDOR_X_MIN, CORRIDOR_X_MAX)
	var cz: float = clampf(pos.z, CORRIDOR_Z_MIN, CORRIDOR_Z_MAX)
	if cx != pos.x or cz != pos.z:
		if cx != pos.x:
			_live_player.velocity.x = 0.0
		if cz != pos.z:
			_live_player.velocity.z = 0.0
		_live_player.global_position = Vector3(cx, pos.y, cz)


## Trail-history followers: each companion aims at the player's path point
## `lag` metres behind (plus a west lateral offset, clamped to the slab),
## moves at a capped catch-up speed, and cadence-matches its stroll clip to
## its own measured ground speed -- feet planted at every speed, idle when
## the group stands. Single-file trail following is the stable formation on
## a 1.7 m sidewalk; no physics, no teleporting.
func _update_followers(delta: float) -> void:
	for entry: Dictionary in _followers:
		var rig: Player3D = entry.get("rig") as Player3D
		if rig == null or not is_instance_valid(rig):
			continue
		var target: Vector3 = _trail_point_at(float(entry["lag"]))
		target.x = clampf(target.x + float(entry["lat"]), -6.05, -5.00)
		target.y = Road3DPresentation.SLAB_TOP_Y
		var to: Vector3 = target - rig.position
		to.y = 0.0
		var dist: float = to.length()
		var step: float = minf(dist, 1.7 * delta)
		var inst_speed: float = step / maxf(delta, 0.001)
		entry["speed"] = lerpf(float(entry["speed"]), inst_speed, minf(1.0, 10.0 * delta))
		if dist > 0.02 and step > 0.0:
			rig.position += to.normalized() * step
			rig.position.y = Road3DPresentation.SLAB_TOP_Y
		var target_yaw: float = _live_player.rotation.y + float(entry["splay"])
		if dist > 0.12:
			target_yaw = atan2(to.x, to.z)
		rig.rotation.y = lerp_angle(rig.rotation.y, target_yaw, minf(1.0, 6.0 * delta))
		if float(entry["speed"]) > 0.35:
			_follower_set_walk(entry)
		else:
			_follower_set_idle(entry)


func _trail_point_at(distance_back: float) -> Vector3:
	if _trail.is_empty():
		return _live_player.global_position if _live_player != null else Vector3.ZERO
	var remaining: float = distance_back
	for i: int in range(_trail.size() - 1, 0, -1):
		var a: Vector3 = _trail[i]
		var b: Vector3 = _trail[i - 1]
		var seg: float = Vector2(a.x - b.x, a.z - b.z).length()
		if seg >= remaining and seg > 0.0001:
			return a.lerp(b, remaining / seg)
		remaining -= seg
	return _trail[0]


func _follower_set_walk(entry: Dictionary) -> void:
	var rig: Player3D = entry["rig"] as Player3D
	var ap: AnimationPlayer = entry["ap"] as AnimationPlayer
	var clip: String = str(entry["clip"])
	if int(entry["anim_mode"]) == 1:
		if ap != null and is_instance_valid(ap):
			ap.speed_scale = clampf(float(entry["speed"]) / float(entry["authored"]),
				Player3D.CADENCE_MIN, Player3D.WALK_CLIP_MAX_RATE)
		return
	if clip != "" and ap != null and is_instance_valid(ap):
		if ap.current_animation != clip:
			var anim: Animation = ap.get_animation(clip)
			if anim != null and anim.loop_mode != Animation.LOOP_LINEAR:
				anim.loop_mode = Animation.LOOP_LINEAR
			ap.play(clip, Player3D.ANIM_BLEND)
		rig.set("_current_clip", clip)
		ap.speed_scale = clampf(float(entry["speed"]) / float(entry["authored"]),
			Player3D.CADENCE_MIN, Player3D.WALK_CLIP_MAX_RATE)
		entry["anim_mode"] = 1
	else:
		rig.play_walk()
		entry["anim_mode"] = 2


func _follower_set_idle(entry: Dictionary) -> void:
	if int(entry["anim_mode"]) == 0:
		return
	var rig: Player3D = entry["rig"] as Player3D
	if rig != null and is_instance_valid(rig):
		rig.play_idle()
	entry["anim_mode"] = 0


## Pointing is a timed gesture, never proximity-driven: it starts only on a
## board tap (_live_point_sign/_live_point_t set there), holds while the
## learner listens, and releases on expiry or the moment the player walks
## off (speed > 0.35) -- the clip then re-poses both arm bones next frame
## (both are tracked by Idle and WalkStroll, so nothing stays stuck).
func _update_live_arm(delta: float) -> void:
	if _live_arm == null or not is_instance_valid(_live_arm):
		return
	if _live_point_t > 0.0 and _live_point_sign >= 0 \
			and _live_player != null and is_instance_valid(_live_player):
		_live_point_t -= delta
		var speed: float = Vector2(_live_player.velocity.x, _live_player.velocity.z).length()
		if _live_point_t <= 0.0 or speed > 0.35:
			_live_point_t = 0.0
			_live_point_sign = -1
			_live_arm.active_pose = false
		else:
			_live_arm.active_pose = true
			_live_arm.target_world = Vector3(Road3DPresentation.SIGN_X,
				Road3DPresentation.SIGN_BOARD_Y,
				Road3DPresentation.SIGN_Z_LIVE[_live_point_sign])
	else:
		_live_arm.active_pose = false


# -----------------------------------------------------------------------------
# Layout helpers (one scale for every size; landscape never scrolls)
# -----------------------------------------------------------------------------

func _layout_size() -> Vector2:
	var view: Vector2 = get_viewport().get_visible_rect().size
	if view.length_squared() <= 1.0:
		view = UIKit.DESIGN_SIZE
	return view


func _portrait() -> bool:
	var view: Vector2 = _layout_size()
	return view.y > view.x


func _compact_landscape() -> bool:
	return not _portrait() and _layout_size().y <= 720.0


func _narrow_landscape() -> bool:
	return _compact_landscape() and _layout_size().x <= 900.0


func _lv(normal: float, compact: float, narrow: float) -> float:
	if _narrow_landscape():
		return narrow
	if _compact_landscape():
		return compact
	return normal


func _fs(desktop: int, mobile: int) -> int:
	var view: Vector2 = _layout_size()
	var width: float = view.x
	var base: int = desktop
	if width < 1100.0:
		base = (maxi(mobile, int(round(float(desktop) * 0.95)))
			if width >= 900.0 else mobile)
	if _compact_landscape():
		var ratio: float = clampf(view.y / 680.0, 0.66, 1.0)
		if _narrow_landscape():
			ratio *= 0.84
		return maxi(11, int(round(float(base) * ratio)))
	return base


func _clear() -> void:
	WordTrailAudio.stop()
	if _speaker_tween != null and _speaker_tween.is_valid():
		_speaker_tween.kill()
	_speaker_tween = null
	for child: Node in get_children():
		if child == _presentation or child == _joystick or child == _camera_control:
			continue
		remove_child(child)
		child.queue_free()
	_status_label = null
	_practice_count_label = null
	_completion_panel = null
	_completion_practiced_label = null
	_signposts.clear()
	_speakers.clear()
	_markers.clear()
	_posts_layer = null
	_instructions_panel = null
	_steps_box = null
	_reminder_panel = null
	_instructions_toggle = null
	_sign_screen.clear()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	_clear()
	var size: Vector2 = _layout_size()
	UIKit.begin(size)

	# Landscape is single-screen by design: vertical scrolling is portrait-only.
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "PageScroll"
	UIKit.full_rect(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = (ScrollContainer.SCROLL_MODE_AUTO if _portrait()
		else ScrollContainer.SCROLL_MODE_DISABLED)
	add_child(scroll)

	var page: MarginContainer = MarginContainer.new()
	page.name = "Page"
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var side: float = clampf(UIKit.safe_inset(size.x, true), 12.0, 28.0)
	var vertical: float = (_lv(8.0, 3.0, 2.0) if _compact_landscape()
		else clampf(UIKit.safe_inset(size.y, false), 5.0, 8.0))
	page.add_theme_constant_override("margin_left", int(round(UIKit.px(side))))
	page.add_theme_constant_override("margin_right", int(round(UIKit.px(side))))
	page.add_theme_constant_override("margin_top", int(round(UIKit.px(vertical))))
	page.add_theme_constant_override("margin_bottom", int(round(UIKit.px(vertical))))
	scroll.add_child(page)

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "PageColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = (Control.SIZE_EXPAND_FILL if not _portrait()
		else Control.SIZE_SHRINK_BEGIN)
	column.add_theme_constant_override("separation", int(round(UIKit.px(_lv(8.0, 4.0, 3.0)))))
	page.add_child(column)

	column.add_child(_build_header())
	var top_spacer: Control = _spacer("TopSpacer")
	# Pushes the status pill (and completion panel) to the lower band, clear
	# of the receding signboards projected across the middle of the frame.
	top_spacer.size_flags_stretch_ratio = 2.1
	column.add_child(top_spacer)
	column.add_child(_build_signpost_section())
	var bottom_spacer: Control = _spacer("BottomSpacer")
	column.add_child(bottom_spacer)
	column.add_child(_build_progress_strip())

	# Interactive signpost boards live on their own full-screen layer ABOVE
	# the scroll page (below it, the page's containers would swallow every
	# click -- verified by mouse-dispatch probe). The completion panel is
	# built into this same layer so it wins overlap with the boards without
	# ever blocking their clicks elsewhere.
	add_child(_build_signpost_layer())
	call_deferred("_place_signposts")
	if _live_mode and _camera_control != null and is_instance_valid(_camera_control):
		var blocked: Array[Control] = []
		if _joystick != null:
			blocked.append(_joystick)
		blocked.append_array(_signposts)
		blocked.append_array(_speakers)
		_camera_control.blocked_controls = blocked

	call_deferred("_capture_layout_metrics")
	call_deferred("_sync_road_backdrop")


func _spacer(node_name: String) -> Control:
	var spacer: Control = Control.new()
	spacer.name = node_name
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.visible = not _portrait()
	return spacer


func _capture_layout_metrics() -> void:
	layout_metrics = {}
	for node_name: String in ["TopRow", "DestinationSign", "InstructionsPanel", "HomeButton",
			"SignpostLayer", "AudioStatusPanel", "ProgressStrip", "PracticeCounter"]:
		var node: Control = find_child(node_name, true, false) as Control
		layout_metrics[node_name] = node.get_global_rect() if node != null else Rect2()
	for word: String in TARGETS:
		var sign: Control = find_child("Signpost_%s" % word, true, false) as Control
		layout_metrics["Signpost_%s" % word] = sign.get_global_rect() if sign != null else Rect2()
		var marker: Control = find_child("ProgressMarker_%s" % word, true, false) as Control
		layout_metrics["ProgressMarker_%s" % word] = (
			marker.get_global_rect() if marker != null else Rect2())


# -----------------------------------------------------------------------------
# Header: wooden title board (left) + instructions board (right)
# -----------------------------------------------------------------------------

func _build_header() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "TopRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	row.add_child(_build_title_stack())
	# Breathing gap of real 3D sky/world between the title board and the
	# instructions board, instead of one continuous cream/wood band.
	var gap: Control = Control.new()
	gap.name = "HeaderGap"
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gap)
	row.add_child(_build_instructions())
	return row


func _build_title_stack() -> Control:
	var stack: VBoxContainer = VBoxContainer.new()
	stack.name = "TitleStack"
	stack.custom_minimum_size = Vector2(
		UIKit.px(_lv(344.0, 300.0, 248.0)), 0.0)
	stack.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))

	var plaque: PanelContainer = PanelContainer.new()
	plaque.name = "DestinationPlaque"
	plaque.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var plaque_box: StyleBoxFlat = WQStyles.flat(WOOD_DARK, 10)
	plaque_box.border_color = Color(1.0, 0.86, 0.40)
	plaque_box.set_border_width_all(2)
	plaque_box.content_margin_left = UIKit.px(14.0)
	plaque_box.content_margin_right = UIKit.px(14.0)
	plaque_box.content_margin_top = UIKit.px(5.0)
	plaque_box.content_margin_bottom = UIKit.px(6.0)
	plaque.add_theme_stylebox_override("panel", plaque_box)
	var dest: Label = UIKit.display_label(DESTINATION_TEXT, 15, Color(1.0, 0.94, 0.76))
	dest.name = "DestinationLabel"
	dest.add_theme_font_size_override("font_size", _fs(15, 15))
	dest.add_theme_color_override("font_outline_color", WOOD_DARK)
	dest.add_theme_constant_override("outline_size", maxi(2, int(round(UIKit.px(2.0)))))
	dest.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plaque.add_child(dest)
	stack.add_child(plaque)

	var sign: PanelContainer = PanelContainer.new()
	sign.name = "DestinationSign"
	sign.custom_minimum_size = Vector2(0.0, UIKit.px(_lv(88.0, 76.0, 66.0)))
	sign.add_theme_stylebox_override("panel", WQStyles.wooden_sign_compact())
	var sign_col: VBoxContainer = VBoxContainer.new()
	sign_col.name = "TitleColumn"
	sign_col.alignment = BoxContainer.ALIGNMENT_CENTER
	sign_col.add_theme_constant_override("separation", int(round(UIKit.px(1.0))))
	sign.add_child(sign_col)
	var line1: Label = UIKit.display_label(TITLE_LINE_1, 30, Color(0.30, 0.62, 1.0))
	line1.name = "ActivityTitleLine1"
	line1.add_theme_font_size_override("font_size", _fs(30, 27))
	line1.add_theme_color_override("font_outline_color", WOOD_DARK)
	line1.add_theme_constant_override("outline_size", maxi(2, int(round(UIKit.px(3.0)))))
	line1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sign_col.add_child(line1)
	var line2: Label = UIKit.display_label(TITLE_LINE_2, 30, Color(1.0, 0.55, 0.12))
	line2.name = "ActivityTitle"
	line2.add_theme_font_size_override("font_size", _fs(30, 27))
	line2.add_theme_color_override("font_outline_color", WOOD_DARK)
	line2.add_theme_constant_override("outline_size", maxi(2, int(round(UIKit.px(3.0)))))
	line2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sign_col.add_child(line2)
	stack.add_child(sign)
	return stack


func _build_instructions() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "InstructionsPanel"
	_instructions_panel = panel
	# Sized to its text (~700px at design width) instead of swallowing every
	# spare pixel beside the title board: the right third was empty cream.
	panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	panel.custom_minimum_size = Vector2(UIKit.px(_lv(700.0, 600.0, 560.0)), 0.0)
	var box: StyleBoxFlat = WQStyles.instruction()
	box.border_color = GREEN
	box.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	box.shadow_size = 6
	box.shadow_offset = Vector2(0.0, 3.0)
	box.shadow_color = Color(0.10, 0.08, 0.03, 0.28)
	box.content_margin_left = UIKit.px(12.0)
	box.content_margin_right = UIKit.px(12.0)
	box.content_margin_top = UIKit.px(7.0)
	box.content_margin_bottom = UIKit.px(7.0)
	panel.add_theme_stylebox_override("panel", box)

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "InstructionsColumn"
	column.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	panel.add_child(column)

	var head_row: HBoxContainer = HBoxContainer.new()
	head_row.name = "InstructionsHeaderRow"
	head_row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	var heading: Label = UIKit.display_label("INSTRUCTIONS:", 20, GREEN_DEEP)
	heading.name = "InstructionsHeading"
	heading.add_theme_font_size_override("font_size", _fs(20, 18))
	heading.add_theme_constant_override("outline_size", 0)
	head_row.add_child(heading)
	var head_spacer: Control = Control.new()
	head_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_row.add_child(head_spacer)
	# Collapse toggle: in live mode the panel starts collapsed (header bar
	# only) so the exploring view stays clear; expanding is one tap and
	# never scrolls. Fallback presentation starts expanded as before.
	_instructions_toggle = _pill_button("", false, Vector2(132.0, 46.0))
	_instructions_toggle.name = "InstructionsToggle"
	_instructions_toggle.tooltip_text = "Show or hide the instructions"
	_instructions_toggle.pressed.connect(_on_instructions_toggle_pressed)
	head_row.add_child(_instructions_toggle)
	head_row.add_child(_home_button())
	column.add_child(head_row)

	var steps: VBoxContainer = VBoxContainer.new()
	steps.name = "InstructionSteps"
	_steps_box = steps
	steps.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	for index: int in INSTRUCTIONS.size():
		steps.add_child(_instruction_row(index))
	column.add_child(steps)

	var reminder: PanelContainer = PanelContainer.new()
	reminder.name = "ReminderPanel"
	_reminder_panel = reminder
	var reminder_box: StyleBoxFlat = WQStyles.flat(Color(1.0, 0.84, 0.89), 12)
	reminder_box.border_color = Color(0.85, 0.35, 0.45)
	reminder_box.set_border_width_all(maxi(2, int(round(UIKit.px(2.0)))))
	reminder_box.content_margin_left = UIKit.px(10.0)
	reminder_box.content_margin_right = UIKit.px(10.0)
	reminder_box.content_margin_top = UIKit.px(6.0)
	reminder_box.content_margin_bottom = UIKit.px(6.0)
	reminder.add_theme_stylebox_override("panel", reminder_box)
	var reminder_row: HBoxContainer = HBoxContainer.new()
	reminder_row.name = "ReminderRow"
	reminder_row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	var remember: Label = UIKit.display_label(REMINDER_HEADING, 15, RED)
	remember.name = "ReminderHeading"
	remember.add_theme_font_size_override("font_size", _fs(15, 14))
	remember.add_theme_constant_override("outline_size", 0)
	remember.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	reminder_row.add_child(remember)
	reminder_row.add_child(_body(REMINDER_BODY, 15, INK, "ReminderText", true))
	reminder.add_child(reminder_row)
	column.add_child(reminder)
	_apply_instructions_expanded()
	return panel


## Show/hide the step list + reminder (the header bar with HOME and the
## toggle always stays). Collapsed is the live-mode starting state so the
## exploring view and the receding signboards stay unobstructed.
func _on_instructions_toggle_pressed() -> void:
	_instructions_expanded = not _instructions_expanded
	_apply_instructions_expanded()


func _apply_instructions_expanded() -> void:
	if _steps_box != null and is_instance_valid(_steps_box):
		_steps_box.visible = _instructions_expanded
	if _reminder_panel != null and is_instance_valid(_reminder_panel):
		_reminder_panel.visible = _instructions_expanded
	if _instructions_toggle != null and is_instance_valid(_instructions_toggle):
		_instructions_toggle.text = "HIDE HELP" if _instructions_expanded else "SHOW HELP"


func _instruction_row(index: int) -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "InstructionRow%d" % (index + 1)
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	var badge: PanelContainer = PanelContainer.new()
	badge.name = "InstructionNumber%d" % (index + 1)
	var badge_px: float = UIKit.px(_lv(25.0, 23.0, 21.0))
	badge.custom_minimum_size = Vector2(badge_px, badge_px)
	badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var badge_box: StyleBoxFlat = WQStyles.flat(
		INSTRUCTION_COLORS[index % INSTRUCTION_COLORS.size()], 14)
	badge_box.border_color = CREAM
	badge_box.set_border_width_all(2)
	badge_box.content_margin_top = 0.0
	badge_box.content_margin_bottom = 0.0
	badge.add_theme_stylebox_override("panel", badge_box)
	var number: Label = UIKit.display_label(str(index + 1), 14, Color.WHITE)
	number.name = "InstructionNumberLabel%d" % (index + 1)
	number.add_theme_font_size_override("font_size", _fs(14, 13))
	number.add_theme_constant_override("outline_size", 0)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_child(number)
	row.add_child(badge)
	row.add_child(_body(INSTRUCTIONS[index], 17, INK, "InstructionStep%d" % (index + 1), true))
	return row


func _home_button() -> Button:
	var home: Button = _pill_button(HOME_TEXT, true, Vector2(118.0, 46.0))
	home.name = "HomeButton"
	home.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	home.icon = ArtLibrary.UI_ICON_HOME
	home.add_theme_constant_override("icon_max_width", int(round(UIKit.px(22.0))))
	home.add_theme_constant_override("h_separation", int(round(UIKit.px(6.0))))
	home.tooltip_text = "Back to the Road activity selection"
	home.pressed.connect(_on_home_pressed)
	return home


# -----------------------------------------------------------------------------
# Five word signposts + speaker chips
# -----------------------------------------------------------------------------

func _build_signpost_section() -> Control:
	var section: VBoxContainer = VBoxContainer.new()
	section.name = "SignpostSection"
	section.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))

	# The boards themselves are NOT in this flow layout: they live on the
	# projected SignpostLayer (see _build_signpost_layer), placed over the
	# real 3D roadside signs that recede along the verge. Only the status
	# pill stays in the column.

	var status_row: CenterContainer = CenterContainer.new()
	status_row.name = "AudioStatusRow"
	status_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var status_panel: PanelContainer = PanelContainer.new()
	status_panel.name = "AudioStatusPanel"
	var status_box: StyleBoxFlat = WQStyles.card_soft()
	status_box.bg_color = Color(1.0, 0.98, 0.93, 0.94)
	status_box.border_color = Color(0.72, 0.50, 0.24)
	status_box.set_border_width_all(2)
	status_box.content_margin_left = UIKit.px(14.0)
	status_box.content_margin_right = UIKit.px(14.0)
	status_box.content_margin_top = UIKit.px(6.0)
	status_box.content_margin_bottom = UIKit.px(6.0)
	status_panel.add_theme_stylebox_override("panel", status_box)
	# No wrap: a wrapped label reports a tiny minimum width and would stack
	# one letter per line inside this centered panel (UIKit's documented trap).
	_status_label = UIKit.body_medium_label(
		"Walk to a signpost and tap it!" if _live_mode else "Tap a signpost to hear the word!",
		15, true, false)
	_status_label.name = "AudioStatus"
	_status_label.add_theme_font_size_override("font_size", _fs(15, 14))
	_status_label.add_theme_color_override("font_color", INK_SOFT)
	_status_label.add_theme_constant_override("outline_size", 0)
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_panel.add_child(_status_label)
	status_row.add_child(status_panel)
	section.add_child(status_row)
	return section


## Full-screen layer holding the five projected hitboards + speaker chips.
## Positions/sizes are assigned by _place_signposts from the camera
## projection of the 3D signs; until the first placement they sit collapsed
## at the origin (invisible, zero-size) for at most a few frames.
func _build_signpost_layer() -> Control:
	var layer: Control = Control.new()
	layer.name = "SignpostLayer"
	UIKit.full_rect(layer)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_posts_layer = SignpostPostsLayer.new()
	_posts_layer.name = "SignpostPosts"
	UIKit.full_rect(_posts_layer)
	layer.add_child(_posts_layer)
	_signposts.clear()
	_speakers.clear()
	for index: int in TARGETS.size():
		var word: String = TARGETS[index]
		var board: Button = _signpost_button(word, index)
		layer.add_child(board)
		_signposts.append(board)
		var speaker: Button = _speaker_button(word)
		layer.add_child(speaker)
		_speakers.append(speaker)
	# Completion celebration lives in this layer (above the boards) anchored
	# above the progress strip; it appears in place at 5/5 with no rebuild.
	layer.add_child(_build_completion())
	return layer


func _speaker_button(word: String) -> Button:
	# Round speaker chip overlapping the board's lower edge. It is its own
	# control: pressing it ONLY replays the pronunciation (never practiced,
	# never navigation). The board above it is the practiced tap target.
	var speaker: Button = Button.new()
	speaker.name = "Speaker_%s" % word
	speaker.focus_mode = Control.FOCUS_NONE
	speaker.clip_text = false
	speaker.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	speaker.icon = ArtLibrary.UI_ACTIVITY_SOUND
	speaker.tooltip_text = "Hear '%s' again" % word
	speaker.custom_minimum_size = Vector2.ZERO
	speaker.add_theme_constant_override("icon_max_width", int(round(UIKit.px(24.0))))
	var speaker_box: StyleBoxFlat = WQStyles.flat(SPEAKER_BLUE, 34)
	speaker_box.border_color = Color.WHITE
	speaker_box.set_border_width_all(3)
	speaker_box.shadow_color = Color(0.10, 0.05, 0.02, 0.30)
	speaker_box.shadow_size = 3
	speaker_box.shadow_offset = Vector2(0.0, 2.0)
	speaker.add_theme_stylebox_override("normal", speaker_box)
	speaker.add_theme_stylebox_override("hover", WQStyles.flat(
		SPEAKER_BLUE.lightened(0.10), 34))
	speaker.add_theme_stylebox_override("pressed", WQStyles.flat(
		SPEAKER_BLUE.darkened(0.14), 34))
	speaker.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	speaker.set_meta("word", word)
	speaker.pressed.connect(_on_speaker_pressed.bind(word, speaker))
	return speaker


func _signpost_button(word: String, index: int) -> Button:
	var node: Button = Button.new()
	node.name = "Signpost_%s" % word
	node.text = word
	node.focus_mode = Control.FOCUS_NONE
	node.clip_text = false
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.tooltip_text = "Hear and practice '%s'" % word
	node.custom_minimum_size = Vector2.ZERO
	node.add_theme_font_override("font", UIKit.font_display_face())
	node.add_theme_font_size_override("font_size", _fs(38, 34))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_focus_color", "font_disabled_color"]:
		node.add_theme_color_override(state, INK)
	node.set_meta("signpost_index", index)
	node.set_meta("word", word)
	_style_signpost(node, practiced.has(word))
	node.pressed.connect(_on_signpost_pressed.bind(word, node))
	return node


## Projects every 3D sign anchor to host pixels and places its hitboard +
## speaker chip exactly over the 3D face. Board width comes from projecting
## the board's real left/right edges, then clamped to a Grade-3-readable
## minimum (scaled by host width so forced-small viewports keep tap targets
## without overlap); far boards therefore sit slightly larger than their
## distant 3D faces -- the deliberate, documented readability cheat the
## reference illustration also makes. Runs after a couple of frames (camera
## pitch settle) and again on every backdrop_settled signal.
func _place_signposts() -> void:
	if _live_mode:
		return
	if not is_inside_tree() or get_tree() == null:
		return
	await get_tree().process_frame
	await get_tree().process_frame
	if _presentation == null or _posts_layer == null or _signposts.is_empty():
		return
	var container: SubViewportContainer = _presentation.backdrop_container
	if container == null:
		return
	var base: Vector2 = container.get_global_rect().position
	var csize: Vector2 = container.get_global_rect().size
	if csize.x < 2.0 or csize.y < 2.0:
		return
	var pres: Road3DPresentation = _presentation
	var projector: Callable = func(w: Vector3) -> Vector2:
		var frac: Vector2 = pres.project_to_frac(w)
		if frac.x < 0.0:
			return Vector2(-1.0, -1.0)
		return base + Vector2(frac.x * csize.x, frac.y * csize.y)
	_place_boards(projector, func(i: int) -> Vector3: return pres.sign_right(i), csize,
		Road3DPresentation.SIGN_Z)


## Live-mode placement, called every frame: the follow camera moves with
## the player, so the hitboards track their 3D faces continuously.
func _place_live_signs() -> void:
	if not _live_mode or _live_camera == null or not is_instance_valid(_live_camera) \
			or _posts_layer == null or _signposts.is_empty():
		return
	var cam: Camera3D = _live_camera
	var projector: Callable = func(w: Vector3) -> Vector2:
		if cam.is_position_behind(w):
			return Vector2(-1.0, -1.0)
		return cam.unproject_position(w)
	var avoid: Rect2 = Rect2()
	if _instructions_panel != null and is_instance_valid(_instructions_panel):
		avoid = _instructions_panel.get_global_rect()
	_place_boards(projector,
		func(i: int) -> Vector3:
			var yaw: float = atan2(Road3DPresentation.CAMERA_POS.x - Road3DPresentation.SIGN_X,
				Road3DPresentation.CAMERA_POS.z - Road3DPresentation.SIGN_Z_LIVE[i])
			return Vector3(cos(yaw), 0.0, -sin(yaw)),
		get_viewport().get_visible_rect().size,
		Road3DPresentation.SIGN_Z_LIVE, avoid)


## Shared board placement: `projector` maps a world point to host pixels
## (or (-1,-1) when behind the camera); `right_provider(i)` gives sign i's
## board right vector. Used for both the presentation camera (settled) and
## the live follow camera (per frame).
func _place_boards(projector: Callable, right_provider: Callable, csize: Vector2,
		zlist: Array, avoid_rect: Rect2 = Rect2()) -> void:
	if csize.x < 2.0 or csize.y < 2.0:
		return
	var scale_f: float = clampf(csize.x / 1280.0, 0.4, 1.0)
	# Landscape keeps >=44px boards; the portrait fallback (540px logical
	# canvas) drops to a 34px floor and shrinks boards 18% so the far
	# receding boards cannot overlap at portrait widths.
	var is_portrait: bool = csize.y > csize.x
	# Live mode: the follow camera moves with the player, so distant signs
	# legitimately converge toward the vanishing point; a 56px floor keeps
	# them tileable (readable on approach) instead of stacking at 88px.
	var min_w: float = 34.0 if is_portrait else (
		clampf(56.0 * scale_f, 40.0, 56.0) if _live_mode
		else clampf(88.0 * scale_f, 44.0, 88.0))
	var width_factor: float = 0.62 if is_portrait else 1.0
	_sign_screen.clear()
	for index: int in TARGETS.size():
		var board: Button = _signposts[index]
		var speaker: Button = _speakers[index]
		var centre_world: Vector3 = Vector3(Road3DPresentation.SIGN_X,
			Road3DPresentation.SIGN_BOARD_Y, float(zlist[index]))
		var centre_px: Vector2 = projector.call(centre_world) as Vector2
		var right_vec: Vector3 = right_provider.call(index) as Vector3
		var left_px: Vector2 = projector.call(
			centre_world - right_vec * (Road3DPresentation.SIGN_BOARD_W * 0.5)) as Vector2
		var right_px: Vector2 = projector.call(
			centre_world + right_vec * (Road3DPresentation.SIGN_BOARD_W * 0.5)) as Vector2
		var ground_px: Vector2 = projector.call(
			Vector3(Road3DPresentation.SIGN_X, 0.03, float(zlist[index]))) as Vector2
		var speaker_px: Vector2 = projector.call(
			centre_world + Vector3(0.0, -(Road3DPresentation.SIGN_BOARD_H * 0.5) - 0.02, 0.0)) as Vector2
		if centre_px.x < 0.0 or left_px.x < 0.0 or right_px.x < 0.0 \
				or centre_px.x < -40.0 or centre_px.x > csize.x + 40.0 \
				or centre_px.y < -40.0 or centre_px.y > csize.y + 40.0:
			# Behind the camera, or centred off-frame (live follow-cam at
			# spawn can push the farthest sign past the edge until approached).
			board.visible = false
			speaker.visible = false
			_sign_screen.append({})
			continue
		# The projected edge segment runs diagonally in depth (the board
		# faces the camera), inflating its screen length ~15% past the
		# board's true width; correct back, then clamp for readability.
		var width_px: float = clampf((right_px - left_px).length() * 0.85 * width_factor, min_w, 210.0)
		var height_px: float = maxf(width_px * (Road3DPresentation.SIGN_BOARD_H
			/ Road3DPresentation.SIGN_BOARD_W), 46.0)
		if avoid_rect != Rect2() and Rect2(
				centre_px - Vector2(width_px, height_px) * 0.5,
				Vector2(width_px, height_px)).intersects(avoid_rect):
			# Live follow-cam: this board currently sits behind the
			# instructions panel. Hide it (and its post) until the player
			# walks it clear -- never draw boards over the instruction text.
			board.visible = false
			speaker.visible = false
			_sign_screen.append({})
			continue
		board.visible = true
		board.set_anchors_preset(Control.PRESET_TOP_LEFT)
		board.offset_left = centre_px.x - width_px * 0.5
		board.offset_right = centre_px.x + width_px * 0.5
		board.offset_top = centre_px.y - height_px * 0.5
		board.offset_bottom = centre_px.y + height_px * 0.5
		var font_px: int = int(clampf(minf(height_px * 0.44, width_px * 0.36),
			18.0 * scale_f, 40.0))
		board.add_theme_font_size_override("font_size", maxi(11, font_px))
		var speaker_d: float = clampf(width_px * 0.38, 40.0, 76.0)
		if speaker_px.x >= 0.0:
			# Screen-space placement just below the (possibly readability-
			# clamped) board bottom, overlapping its edge by ~30% of the
			# disc -- never centred over the word, however small the board.
			speaker_px = Vector2(
				centre_px.x, centre_px.y + height_px * 0.5 + speaker_d * 0.20)
			speaker.visible = true
			speaker.set_anchors_preset(Control.PRESET_TOP_LEFT)
			speaker.offset_left = speaker_px.x - speaker_d * 0.5
			speaker.offset_right = speaker_px.x + speaker_d * 0.5
			speaker.offset_top = speaker_px.y - speaker_d * 0.5
			speaker.offset_bottom = speaker_px.y + speaker_d * 0.5
			speaker.add_theme_constant_override("icon_max_width",
				int(clampf(speaker_d * 0.42, 16.0, 30.0)))
		else:
			speaker.visible = false
		if ground_px.x < 0.0:
			ground_px = centre_px + Vector2(0.0, height_px * 0.5)
		_sign_screen.append({
			"center": centre_px, "ground": ground_px, "width": width_px,
		})
	if _posts_layer != null and is_instance_valid(_posts_layer):
		_posts_layer.signs = _sign_screen.duplicate()
		_posts_layer.queue_redraw()


func _style_signpost(button: Button, is_practiced: bool) -> void:
	if button == null or not is_instance_valid(button):
		return
	var index: int = int(button.get_meta("signpost_index", 0))
	var fill: Color = SIGNPOST_COLORS[index % SIGNPOST_COLORS.size()]
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box: StyleBoxFlat = WQStyles.signpost(fill, state)
		# Physical board cues: a heavier bottom edge (the board's underside
		# catching light) and a soft drop shadow so the board sits on its
		# post instead of floating as a flat card.
		box.border_width_bottom = 6
		box.shadow_size = 4
		box.shadow_offset = Vector2(0.0, 3.0)
		box.shadow_color = Color(0.12, 0.07, 0.02, 0.32)
		if is_practiced and state != "disabled":
			# Practiced keeps the word's identity colour; a deep-green frame
			# and a lightened face carry the completed state instead.
			box.border_color = GREEN_DEEP
			box.set_border_width_all(4)
			if state == "normal":
				box.bg_color = fill.lightened(0.10)
		button.add_theme_stylebox_override(state, box)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


# -----------------------------------------------------------------------------
# Completion panel (built hidden; shown in place at 5/5 -- no rebuild, so the
# fifth word's pronunciation is never cut off by its own celebration)
# -----------------------------------------------------------------------------

func _build_completion() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "CompletionPanel"
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.add_theme_stylebox_override("panel", WQStyles.card_elevated())
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "CompletionRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(14.0))))
	panel.add_child(row)

	var burst: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_STARBURST, Vector2(UIKit.px(44.0), UIKit.px(44.0)))
	burst.name = "CompletionBurst"
	burst.mouse_filter = Control.MOUSE_FILTER_IGNORE
	burst.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(burst)

	var texts: VBoxContainer = VBoxContainer.new()
	texts.name = "CompletionTexts"
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	var message: Label = UIKit.display_label(COMPLETION_MESSAGE, 22, GREEN_DEEP)
	message.name = "CompletionMessage"
	message.add_theme_font_size_override("font_size", _fs(22, 20))
	message.add_theme_constant_override("outline_size", 0)
	texts.add_child(message)
	_completion_practiced_label = UIKit.body_medium_label(
		"Words Practiced: %d / %d" % [practiced.size(), TARGETS.size()], 16, true)
	_completion_practiced_label.name = "CompletionPracticed"
	_completion_practiced_label.add_theme_font_size_override("font_size", _fs(16, 15))
	_completion_practiced_label.add_theme_color_override("font_color", INK)
	_completion_practiced_label.add_theme_constant_override("outline_size", 0)
	texts.add_child(_completion_practiced_label)
	row.add_child(texts)

	var back: Button = _pill_button("BACK TO ROAD", true, Vector2(186.0, 76.0))
	back.name = "BackToRoad"
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(_on_home_pressed)
	row.add_child(back)

	panel.visible = completed
	_completion_panel = panel
	# Anchored overlay (built into the signpost layer, above the boards):
	# centred horizontally, floating just above the Progress Path strip.
	# The strip's height is known from the same _lv budget it is built with.
	var strip_px: float = UIKit.px(_lv(64.0, 54.0, 44.0) + 22.0)
	panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	panel.offset_left = -UIKit.px(400.0)
	panel.offset_right = UIKit.px(400.0)
	panel.offset_bottom = -(strip_px + UIKit.px(10.0))
	panel.offset_top = panel.offset_bottom - UIKit.px(112.0)
	return panel


# -----------------------------------------------------------------------------
# Bottom Progress Path strip with the Words Practiced counter
# -----------------------------------------------------------------------------

func _build_progress_strip() -> Control:
	var strip: PanelContainer = PanelContainer.new()
	strip.name = "ProgressStrip"
	var box: StyleBoxFlat = WQStyles.card_soft()
	box.bg_color = Color(1.0, 0.98, 0.92, 0.97)
	box.border_color = Color(0.66, 0.44, 0.24)
	box.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	box.corner_radius_top_left = 18
	box.corner_radius_top_right = 18
	box.corner_radius_bottom_left = 18
	box.corner_radius_bottom_right = 18
	box.content_margin_left = UIKit.px(12.0)
	box.content_margin_right = UIKit.px(12.0)
	box.content_margin_top = UIKit.px(6.0)
	box.content_margin_bottom = UIKit.px(6.0)
	strip.add_theme_stylebox_override("panel", box)

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "ProgressStripRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	strip.add_child(row)
	row.add_child(_build_progress_sign())
	row.add_child(_build_progress_markers())
	row.add_child(_build_practice_counter())
	return strip


func _build_progress_sign() -> Control:
	var sign: PanelContainer = PanelContainer.new()
	sign.name = "ProgressPathSign"
	sign.custom_minimum_size = Vector2(
		UIKit.px(_lv(172.0, 150.0, 118.0)), UIKit.px(_lv(58.0, 52.0, 46.0)))
	sign.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sign.add_theme_stylebox_override("panel", WQStyles.wooden_sign_compact())
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "ProgressPathSignRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	sign.add_child(row)
	var label: Label = UIKit.display_label("Progress Path", 20, Color(1.0, 0.96, 0.82))
	label.name = "ProgressPathLabel"
	label.add_theme_font_size_override("font_size", _fs(20, 17))
	label.add_theme_color_override("font_outline_color", WOOD_DARK)
	label.add_theme_constant_override("outline_size", maxi(2, int(round(UIKit.px(2.0)))))
	row.add_child(label)
	var arrow: TextureRect = ArtLibrary.sprite(
		ART_ARROW, Vector2(UIKit.px(30.0), UIKit.px(24.0)))
	arrow.name = "ProgressPathArrow"
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(arrow)
	return sign


func _build_progress_markers() -> Control:
	var holder: Control = Control.new()
	holder.name = "ProgressMarkersHolder"
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var line: ProgressLine = ProgressLine.new()
	line.name = "ProgressLine"
	UIKit.full_rect(line)
	holder.add_child(line)

	_markers.clear()
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "ProgressPath"
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(_lv(14.0, 10.0, 6.0)))))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(row)
	for index: int in TARGETS.size():
		var marker: ProgressNode = ProgressNode.new()
		marker.name = "ProgressMarker_%s" % TARGETS[index]
		marker.word = TARGETS[index]
		marker.step = index + 1
		marker.practiced = practiced.has(TARGETS[index])
		marker.set_meta("word", TARGETS[index])
		marker.set_meta("practiced", marker.practiced)
		marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
		marker.custom_minimum_size = Vector2(
			UIKit.px(_lv(104.0, 84.0, 68.0)), UIKit.px(_lv(64.0, 54.0, 44.0)))
		row.add_child(marker)
		_markers.append(marker)
	return holder


func _build_practice_counter() -> Control:
	var counter: PanelContainer = PanelContainer.new()
	counter.name = "PracticeCounter"
	counter.custom_minimum_size = Vector2(
		UIKit.px(_lv(192.0, 168.0, 134.0)), UIKit.px(_lv(58.0, 52.0, 46.0)))
	counter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	counter.add_theme_stylebox_override("panel", WQStyles.wooden())
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "PracticeCounterRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	counter.add_child(row)

	var star: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_STAR, Vector2(UIKit.px(42.0), UIKit.px(42.0)))
	star.name = "PracticeStar"
	star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(star)

	var texts: VBoxContainer = VBoxContainer.new()
	texts.name = "PracticeCounterTexts"
	texts.add_theme_constant_override("separation", int(round(UIKit.px(1.0))))
	var heading: Label = UIKit.display_label("Words Practiced:", 15, Color(1.0, 0.96, 0.82))
	heading.name = "WordsPracticedLabel"
	heading.add_theme_font_size_override("font_size", _fs(15, 14))
	heading.add_theme_color_override("font_outline_color", WOOD_DARK)
	heading.add_theme_constant_override("outline_size", maxi(2, int(round(UIKit.px(2.0)))))
	texts.add_child(heading)
	_practice_count_label = UIKit.display_label(
		"%d / %d" % [practiced.size(), TARGETS.size()], 24, Color(1.0, 0.97, 0.85))
	_practice_count_label.name = "PracticeCount"
	_practice_count_label.add_theme_font_size_override("font_size", _fs(24, 21))
	_practice_count_label.add_theme_color_override("font_outline_color", WOOD_DARK)
	_practice_count_label.add_theme_constant_override("outline_size", maxi(2, int(round(UIKit.px(2.0)))))
	texts.add_child(_practice_count_label)
	row.add_child(texts)
	return counter


# -----------------------------------------------------------------------------
# Interaction: signpost tap (speak + practiced) vs speaker tap (speak only)
# -----------------------------------------------------------------------------

## One consistent female speaker: Zira simulate-bank recording wins; the only
## fallback is explicitly female-selected device TTS (fail-closed). The
## Joanna MP3 bank and the arbitrary default voice are never used here.
func _speak_word_female(word: String) -> bool:
	WordTrailAudio.stop()
	if Session1Audio.has_simulate_word(word):
		var stream: AudioStream = Session1Audio.simulate_word_stream(word)
		return stream != null and AudioManager.play_voice(stream)
	return WordTrailAudio.speak_female_word(word)


func _play_word(word: String) -> void:
	last_audio_word = word
	last_audio_ok = _speak_word_female(word)
	if _status_label != null and is_instance_valid(_status_label):
		_status_label.text = ("Listen carefully and repeat '%s' aloud!" % word
			if last_audio_ok else "Voice is not available here. Read the word aloud together!")


func _pulse_speaker(word: String) -> void:
	for speaker: Button in _speakers:
		if str(speaker.get_meta("word", "")) != word:
			continue
		if _speaker_tween != null and _speaker_tween.is_valid():
			_speaker_tween.kill()
		speaker.pivot_offset = speaker.size * 0.5
		speaker.scale = Vector2.ONE
		_speaker_tween = create_tween()
		_speaker_tween.tween_property(speaker, "scale", Vector2.ONE * 1.18, 0.09)
		_speaker_tween.tween_property(speaker, "scale", Vector2.ONE, 0.14)
		return


## The speaker chip's ONLY job is the pronunciation: replay the same female
## recording. It never marks a word practiced, never fills/selects an answer
## (LEARN has none) and never navigates.
func _on_speaker_pressed(word: String, _button: Button) -> void:
	speaker_press_count += 1
	_play_word(word)
	_pulse_speaker(word)


## The signpost board: hear the word, then it counts as practiced (once).
## A board tap is the practice act itself -- the learner looked at the word
## and repeated it -- so the mark does not depend on the device voice
## succeeding; the honest status line covers a silent device. Replays via
## board or speaker never double-count.
func _on_signpost_pressed(word: String, button: Button) -> void:
	signpost_press_count += 1
	last_tapped = word
	_play_word(word)
	_pulse_speaker(word)
	# Presentation fallback: the vignette group stops walking to listen and
	# point, then resumes after the hold (audio above is never delayed).
	# Live mode: the PLAYER decides movement -- a board tap never moves the
	# character; far taps get a gentle walk-closer message (practice still
	# counts, because the fallen-tree gate at z=-20 seals the road until
	# ROAD step 4, so a hard proximity gate would strand the far signs).
	# Speaker-chip taps deliberately trigger neither.
	if _presentation != null:
		_presentation.stop_for_word(int(button.get_meta("signpost_index", TARGETS.find(word))))
	elif _live_mode and _live_player != null and is_instance_valid(_live_player):
		var idx: int = int(button.get_meta("signpost_index", TARGETS.find(word)))
		# Brief pointing gesture at the tapped sign (released on expiry or
		# when the player walks off -- see _update_live_arm).
		_live_point_sign = idx
		_live_point_t = 2.4
		var sp: Vector3 = Vector3(Road3DPresentation.SIGN_X, 0.0,
			Road3DPresentation.SIGN_Z_LIVE[idx])
		var pp: Vector3 = _live_player.global_position
		var dist: float = Vector2(pp.x - sp.x, pp.z - sp.z).length()
		if _status_label != null and is_instance_valid(_status_label) and dist > PROXIMITY_HINT_DIST:
			_status_label.text = "Listen carefully and repeat '%s' aloud! Walk closer to its signpost!" % word
	if practiced.has(word):
		return
	practiced.append(word)
	_style_signpost(button, true)
	_refresh_progress()
	_update_counter()
	if practiced.size() >= TARGETS.size() and not completed:
		_finish()


func _refresh_progress() -> void:
	for marker: Control in _markers:
		var is_practiced: bool = practiced.has(str(marker.get_meta("word", "")))
		marker.set_meta("practiced", is_practiced)
		if marker is ProgressNode:
			(marker as ProgressNode).practiced = is_practiced
			marker.queue_redraw()


func _update_counter() -> void:
	if _practice_count_label != null and is_instance_valid(_practice_count_label):
		_practice_count_label.text = "%d / %d" % [practiced.size(), TARGETS.size()]
	if _completion_practiced_label != null and is_instance_valid(_completion_practiced_label):
		_completion_practiced_label.text = "Words Practiced: %d / %d" % [
			practiced.size(), TARGETS.size()]


func _finish() -> void:
	completed = true
	if not completion_recorded:
		completion_recorded = true
		var d: Dictionary = GameState.word_trail.duplicate(true)
		d["road_activity1_learn"] = {
			"score": practiced.size(),
			"total": TARGETS.size(),
			"practiced": practiced.duplicate(),
			"completed": true,
		}
		GameState.word_trail = d
		# Canonical record the ROAD hub reads. Skipped only when step1 already
		# completed under an older total, so legacy records are never
		# rewritten with a mismatched total (see header).
		if not GameState.word_trail_step_completed(LOCATION_ID, STEP_ID):
			GameState.record_word_trail_step(
				LOCATION_ID, STEP_ID, TARGETS.size(), TARGETS.size(), [])
		else:
			GameState.save_progress()
		Session1Audio.play_sfx(Session1Audio.KEY_COMPLETE)
	if _completion_panel != null and is_instance_valid(_completion_panel):
		_completion_panel.visible = true
	_update_counter()
	# Final tableau: the decelerating group settles to idle under the panel
	# instead of looping behind it forever.
	if _presentation != null:
		_presentation.set_walking(false)


func _on_home_pressed() -> void:
	home_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if _live_mode:
		# Stop input now (navigation applies deferred): no walking on a stuck
		# direction during the fade. _exit_tree re-freezes for the hub swap.
		if _joystick != null and is_instance_valid(_joystick):
			_joystick.release_all()
		if _live_player != null and is_instance_valid(_live_player):
			_live_player.external_direction = Vector2.ZERO
	if suppress_navigation:
		return
	GameState.active_session_id = LOCATION_ID
	SceneRouter.goto_scene_faded(WORD_TRAIL_SCENE)


# -----------------------------------------------------------------------------
# Shared controls
# -----------------------------------------------------------------------------

func _body(text: String, size: int, colour: Color, node_name: String, wrap: bool = false) -> Label:
	var label: Label = UIKit.body_medium_label(text, size, true, wrap)
	label.name = node_name
	label.add_theme_font_size_override("font_size", _fs(size, size + 1))
	label.add_theme_color_override("font_color", colour)
	label.add_theme_constant_override("outline_size", 0)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# UIKit labels default to centered text; body copy here reads left-aligned
	# from its numbered badge / heading, like the reference panels.
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _pill_button(text: String, primary: bool, min_size: Vector2) -> Button:
	var node: Button = Button.new()
	node.text = text
	node.focus_mode = Control.FOCUS_NONE
	node.clip_text = false
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.custom_minimum_size = Vector2(
		maxf(UIKit.px(min_size.x), UIKit.px(88.0)),
		maxf(UIKit.px(min_size.y), 44.0))
	node.add_theme_font_override("font", UIKit.font_display_face())
	node.add_theme_font_size_override(
		"font_size", _fs(WQType.BUTTON - 1, WQType.BUTTON))
	var ink: Color = CREAM if primary else INK
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		node.add_theme_color_override(state, ink)
	var kind: String = "primary" if primary else "secondary"
	node.add_theme_stylebox_override("normal", WQStyles.button(kind))
	node.add_theme_stylebox_override("hover", WQStyles.button(kind, "hover"))
	node.add_theme_stylebox_override("focus", WQStyles.button(kind, "focus"))
	node.add_theme_stylebox_override("pressed", WQStyles.button(kind, "pressed"))
	node.add_theme_stylebox_override("hover_pressed", WQStyles.button(kind, "pressed"))
	node.add_theme_stylebox_override("disabled", WQStyles.button("disabled"))
	return node


# -----------------------------------------------------------------------------
# Painted pieces: wooden post, dashed trail line, circular progress markers
# -----------------------------------------------------------------------------

## Painted wooden posts for the projected signboards: for each sign, a post
## from just under the board down to its projected ground anchor on the
## verge, a brace under the board, and a soft ground shadow. The 3D posts in
## the presentation world sit at the same anchors; this 2D line guarantees
## the post stays visibly grounded even where the distant 3D post is a
## couple of pixels. `signs` entries: {center, ground, width} in host px.
class SignpostPostsLayer extends Control:
	var signs: Array = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		for entry: Dictionary in signs:
			if entry.is_empty():
				continue
			var centre: Vector2 = entry.get("center", Vector2.ZERO) as Vector2
			var ground: Vector2 = entry.get("ground", centre) as Vector2
			var width_px: float = float(entry.get("width", 0.0))
			if width_px < 4.0:
				continue
			# Ground shadow ellipse at the projected anchor.
			var shadow_pts: PackedVector2Array = PackedVector2Array()
			for i: int in 18:
				var a: float = TAU * float(i) / 18.0
				shadow_pts.append(ground + Vector2(
					cos(a) * width_px * 0.34, sin(a) * width_px * 0.085))
			draw_colored_polygon(shadow_pts, Color(0.14, 0.24, 0.07, 0.32))
			# Post shaft (dark edge + lit face), from under the board to ground.
			var post_w: float = clampf(width_px * 0.075, 3.0, 11.0)
			var board_bottom: Vector2 = Vector2(centre.x, centre.y + width_px * 0.25)
			draw_line(board_bottom, ground, Color(0.30, 0.18, 0.07), post_w)
			draw_line(board_bottom + Vector2(-post_w * 0.28, 0.0),
				ground + Vector2(-post_w * 0.28, 0.0),
				Color(0.58, 0.38, 0.18), post_w * 0.45)
			# Horizontal brace just under the board.
			var brace_y: float = board_bottom.y + post_w * 0.55
			draw_line(Vector2(centre.x - width_px * 0.34, brace_y),
				Vector2(centre.x + width_px * 0.34, brace_y),
				Color(0.46, 0.28, 0.12), maxf(2.0, post_w * 0.55))
			# Grass blades at the foot.
			for i: int in 5:
				var gx: float = ground.x + (float(i) - 2.0) * post_w * 0.9
				var lean: float = (float(i) - 2.0) * post_w * 0.22
				draw_line(Vector2(gx, ground.y),
					Vector2(gx + lean, ground.y - post_w * 1.1),
					Color(0.22, 0.48, 0.16, 0.9), maxf(1.2, post_w * 0.16))


## Dashed trail connecting the five progress markers.
class ProgressLine extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		if r.size.x <= 1.0 or r.size.y <= 1.0:
			return
		var y: float = r.size.y * 0.40
		var step: float = maxf(12.0, UIKit.px(18.0))
		var x: float = 0.0
		while x < r.size.x:
			draw_line(Vector2(x, y), Vector2(minf(x + step * 0.55, r.size.x), y),
				Color(0.60, 0.40, 0.18, 0.85), maxf(2.0, UIKit.px(3.0)))
			x += step


## Circular numbered marker on the progress trail. The fill always carries
## the word's signpost colour; practiced adds a deep-green ring and turns the
## number badge green, so colour identity and completion read at a glance.
class ProgressNode extends Control:
	var word: String = ""
	var step: int = 1
	var practiced: bool = false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		if r.size.x <= 1.0 or r.size.y <= 1.0:
			return
		var colours: Array[Color] = [
			Color(0.96, 0.66, 0.26), Color(0.30, 0.60, 0.92), Color(0.94, 0.42, 0.40),
			Color(0.42, 0.76, 0.42), Color(0.68, 0.52, 0.90)]
		var fill: Color = colours[(step - 1) % colours.size()]
		var centre: Vector2 = Vector2(r.size.x * 0.5, r.size.y * 0.40)
		var radius: float = minf(r.size.x * 0.42, r.size.y * 0.36)
		draw_circle(centre, radius + 3.0, Color(1.0, 0.98, 0.92))
		if practiced:
			draw_arc(centre, radius + 1.5, 0.0, TAU, 28,
				Color(0.16, 0.46, 0.20), maxf(2.5, UIKit.px(4.0)), true)
		draw_circle(centre, radius, fill.lightened(0.08) if practiced else fill)
		draw_arc(centre, radius, 0.0, TAU, 28, Color(0.38, 0.23, 0.10), 2.0, true)
		var font: Font = UIKit.font_display_face()
		if font != null:
			var fs: int = maxi(11, int(round(16.0 * UIKit.scale)))
			var measured: Vector2 = font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs)
			draw_string(font, Vector2(centre.x - measured.x * 0.5, centre.y + fs * 0.36),
				word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, Color(0.18, 0.12, 0.07))
			var num: String = str(step)
			var badge_r: float = maxf(8.0, UIKit.px(11.0))
			var badge_c: Vector2 = Vector2(r.size.x * 0.5, r.size.y - badge_r - 1.0)
			draw_circle(badge_c, badge_r + 1.5, Color(1.0, 0.98, 0.92))
			draw_circle(badge_c, badge_r,
				Color(0.16, 0.46, 0.20) if practiced else Color(0.38, 0.23, 0.10))
			var nfs: int = maxi(10, int(round(13.0 * UIKit.scale)))
			var nm: Vector2 = font.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1.0, nfs)
			draw_string(font, Vector2(badge_c.x - nm.x * 0.5, badge_c.y + nfs * 0.36),
				num, HORIZONTAL_ALIGNMENT_LEFT, -1.0, nfs, Color(1.0, 0.98, 0.92))
