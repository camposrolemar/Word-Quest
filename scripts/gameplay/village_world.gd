class_name VillageWorld
extends Node3D

## Cartoon 3D village world. The design rationale, measurements and rejected
## alternatives for everything below live in docs/VILLAGE_WORLD_DESIGN.md.

## Wall-clock cost of the most recent `_ready()` build, in milliseconds. Read-only
## diagnostic for the transition probe and performance tests; nothing depends on it.
static var last_ready_ms: float = 0.0

const HUD_TITLE_TOP: float = 4.0
const HUD_TITLE_BOTTOM: float = 58.0
## Two lines share the existing title band: the learner's saved name is the heading, and the
## small line under it keeps the Word Quest / Village branding. An empty, whitespace-only or
## missing name (fresh profile, legacy save) uses the neutral fallback instead of a blank.
const HUD_BRAND_TEXT: String = "WORD QUEST  ·  VILLAGE"
const HUD_WELCOME_FALLBACK: String = "WELCOME TO WORD QUEST!"
const HUD_WELCOME_FONT: int = 28
const HUD_BRAND_FONT: int = 14
## Top of the HOME / RESET row, directly below the title and branding band.
const HUD_TOP_CONTROLS_TOP: float = 66.0
## Testing-only override marker, below the top controls and clear of the top-right buttons.
const HUD_TEST_BANNER_TOP: float = 108.0
const HUD_TEST_BANNER_BOTTOM: float = 146.0

const PLAYER_HUB_SCENE: String = "res://scenes/ui/PlayerHub.tscn"
const GROUND_HALF_X: float = 45.0
## South (high z) end of the ground plate: just past the spawn, so the learner never starts on
## the island's edge.
const GROUND_Z_SOUTH: float = 40.0
## North (low z) end: past the School and its 18 m boundary ring, which is the last thing the
## journey reaches.
const GROUND_Z_NORTH: float = -196.0
const ROAD_HALF_WIDTH: float = 3.5
## The street runs from behind the spawn to past the School. It is one straight strip on
## x = 0 with every stop beside it, so the route is connected end to end.
const ROAD_Z_SOUTH: float = 26.0
const ROAD_Z_NORTH: float = -190.0
const ROAD_LENGTH: float = ROAD_Z_SOUTH - ROAD_Z_NORTH
const ROAD_CENTRE_Z: float = (ROAD_Z_SOUTH + ROAD_Z_NORTH) * 0.5
const ROAD_KEEP_CLEAR: float = ROAD_HALF_WIDTH + 1.5
const ROAD_SHOULDER_WIDTH: float = 0.65
const ROAD_SURFACE_Y: float = 0.030
const ROAD_MARKING_Y: float = 0.040
const ROAD_MARKING_WIDTH: float = 0.20
const ROAD_DASH_LENGTH: float = 2.8
const ROAD_DASH_GAP: float = 5.0
const ROAD_CURB_WIDTH: float = 0.18
const ROAD_CURB_HEIGHT: float = 0.10
const GRASS_DEEP: Color = Color(0.16, 0.30, 0.12)
const GRASS_MID: Color = Color(0.26, 0.45, 0.20)
const GRASS_LIGHT: Color = Color(0.37, 0.57, 0.26)
const GRASS_WARM: Color = Color(0.46, 0.59, 0.29)
const EARTH: Color = Color(0.36, 0.29, 0.19)
const ASPHALT_DARK: Color = Color(0.270, 0.250, 0.225)
const ASPHALT_MID: Color = Color(0.320, 0.300, 0.270)
const ASPHALT_LIGHT: Color = Color(0.370, 0.350, 0.315)
const CONCRETE: Color = Color(0.540, 0.520, 0.450)
const CONCRETE_LIGHT: Color = Color(0.620, 0.600, 0.520)
const ROAD_PAINT: Color = Color(0.950, 0.900, 0.740)
const GROUND_DETAIL_CLUSTERS: int = 22
const GROUND_DETAIL_MAIN_COUNT: int = 54
const GROUND_DETAIL_ROADSIDE_CLUSTERS: int = 18
const GROUND_DETAIL_ROADSIDE_COUNT: int = 26
const GROUND_DETAIL_SEED: int = 20261022
const GROUND_DETAIL_ROAD_MARGIN: float = 6.0
const MEADOW_GRASS_CLUSTERS: int = 100
const MEADOW_GRASS_MAX_INSTANCES: int = 500
const MEADOW_GRASS_SEED: int = 20261023
const MEADOW_GRASS_ROAD_MARGIN: float = (
	ROAD_HALF_WIDTH + ROAD_SHOULDER_WIDTH + ROAD_CURB_WIDTH + 0.60
)
const MEADOW_GRASS_MARKER_CLEAR: float = 4.2
const MEADOW_GRASS_SPAWN_CLEAR: float = 6.0
const SCATTER_COUNT: int = 54
const APRON_RING_OFFSETS: PackedFloat32Array = [0.0, 10.0, 25.0, 45.0, 70.0]
const APRON_RING_HEIGHTS: PackedFloat32Array = [-0.02, 0.55, 1.30, 2.05, 2.60]
const APRON_RING_WOBBLE: PackedFloat32Array = [0.0, 0.22, 0.38, 0.52, 0.62]
const APRON_HAZE_MIX: PackedFloat32Array = [0.0, 0.10, 0.20, 0.34, 0.50]
const APRON_HAZE_COLOUR: Color = Color(0.27, 0.30, 0.24)
const APRON_STATIONS: int = 96
## The seam is held 2 cm outside the plate and 2 cm below it: no overlap, no crack, no z-fight.
const APRON_SEAM_GAP: float = 0.02
const APRON_SEAM_RADIUS: float = 0.05
const RIDGE_OFFSETS: PackedFloat32Array = [
	66.0, 76.0, 140.0, 240.0, 330.0, 400.0, 470.0, 560.0, 660.0,
]
const RIDGE_HEIGHTS: PackedFloat32Array = [
	-0.55, 0.15, 1.8, 3.6, 2.2, 14.0, 7.0, 26.0, 13.0,
]
const RIDGE_WOBBLE: PackedFloat32Array = [0.0, 0.0, 0.5, 0.7, 0.5, 6.0, 1.5, 8.0, 5.0]
const RIDGE_COLOURS: Array[Color] = [
	Color(0.353, 0.674, 0.463),  # 2  the plain, 70 m past the apron rim
	Color(0.368, 0.647, 0.463),  # 3  the plain's low swell, 170 m past the apron rim
	Color(0.392, 0.627, 0.463),  # 4  the shallow dip before the first crest
	Color(0.384, 0.518, 0.439),  # 5  near ridge crest
	Color(0.439, 0.549, 0.549),  # 6  the saddle between the two ridges
	Color(0.573, 0.675, 0.729),  # 7  far ridge crest
	Color(0.549, 0.643, 0.706),  # 8  far back slope
]
const RIDGE_LIT_GAIN: Color = Color(1.62, 2.10, 2.35)
const TREELINE_KEY: String = "tree_pine_1"
const TREELINE_CROWN_SURFACE: int = 1
const TREELINE_COUNT: int = 48
const TREELINE_OFFSET_MIN: float = 258.0
const TREELINE_OFFSET_MAX: float = 345.0
const TREELINE_SLOT_JITTER: float = 0.45
const TREELINE_SCALE_MIN: float = 1.9
const TREELINE_SCALE_MAX: float = 2.3
const TREELINE_CROWN_WIDTH: float = 1.0
const TREELINE_SINK: float = 0.30
## Fixed seed, like the prop scatter's, so the horizon is identical in every capture.
const TREELINE_SEED: int = 20261016
const SITE_HOME: Vector3 = Vector3(9.0, 0.0, 4.0)
const SITE_ROAD: Vector3 = Vector3(0.0, 0.0, -14.0)
const SITE_CHURCH: Vector3 = Vector3(-11.0, 0.0, -34.0)
const SITE_STORE: Vector3 = Vector3(13.0, 0.0, -54.0)
const SITE_FARM: Vector3 = Vector3(-13.0, 0.0, -76.0)
const SITE_GYMNASIUM: Vector3 = Vector3(13.0, 0.0, -98.0)
const SITE_COLD_SPRING: Vector3 = Vector3(-11.0, 0.0, -118.0)
const SITE_SCHOOL: Vector3 = Vector3(11.0, 0.0, -140.0)
const SITE_ORDER: Array[Vector3] = [
	SITE_HOME, SITE_ROAD, SITE_CHURCH, SITE_STORE,
	SITE_FARM, SITE_GYMNASIUM, SITE_COLD_SPRING, SITE_SCHOOL,
]
const SITE_SCATTER_CLEAR: Array[float] = [8.0, 0.0, 8.0, 11.0, 16.0, 13.0, 19.0, 16.0]
## Small ground cover, picked separately from the full nature list so the field does not
## turn into a forest of full-size trees.
const GROUND_COVER_KEYS: Array[String] = [
	"bush_common", "bush_flowering", "fern", "flower_group", "clover",
	"grass_short", "grass_tall", "mushroom", "plant", "pebble_round_1",
]
const NATURE_TREE_TRUNKS: Dictionary = {
	"tree_common_1": {"radius": 0.56, "height": 2.80, "offset": Vector3(0.0, 0.0, 0.14)},
	"tree_common_3": {"radius": 0.56, "height": 3.00, "offset": Vector3(0.0, 0.0, 0.16)},
	"tree_pine_1": {"radius": 0.30, "height": 2.40, "offset": Vector3(0.0, 0.0, -0.02)},
	"tree_twisted_1": {"radius": 1.25, "height": 3.20, "offset": Vector3(0.30, 0.0, -0.10)},
}
const NATURE_ROCK_KEYS: Array[String] = ["rock_medium_1", "rock_medium_2"]
const NATURE_ROAD_CLEARANCE: float = 0.05
const STATIC_BATCH_ROOTS: Array[String] = [
	"Cottage",
	"Store",
	"Church",
	"Farm",
	"Gymnasium",
	"School",
]
const PLAYER_SPAWN: Vector3 = Vector3(0.0, 1.0, 17.0)
## Floating name above the learner's head. The text is sized from the font metrics of the saved
## name, and its height comes from the avatar's own rig (see `_player_visual_top`), so it sits
## above the head and any hat rather than at a guessed fixed height. It is plain text: a single
## billboarded Label3D with no plate, badge, panel or other background.
const NAMEPLATE_FONT_SIZE: int = 44
const NAMEPLATE_MIN_FONT_SIZE: int = 24
## `fixed_size` draws the label as if the camera were 1 m away, so this is a screen-size
## calibration rather than world metres per pixel. It reproduces the former on-screen size at
## the shipped follow camera (~8 m) while keeping that size at every other distance.
const NAMEPLATE_PIXEL_SIZE: float = 0.00075
## The follow camera's default distance, used only for the first placement before the camera
## exists. Afterwards the label is re-anchored from the real camera each frame.
const NAMEPLATE_REFERENCE_DISTANCE: float = 8.0
## Widest the text itself may get, in Label3D pixels, before the font shrinks or a two-word
## name wraps. At the reference distance this matches the former 1.8 m world-space cap.
const NAMEPLATE_MAX_WIDTH_PX: float = 300.0
## Below this size a two-word name is wrapped instead of being shrunk further: two short lines
## read better than one wide strip, and the name stays compact above the head.
const NAMEPLATE_WRAP_FONT_SIZE: int = 34
const NAMEPLATE_LINE_GAP_PX: int = 2
## Clearance between the top of the avatar's head and the bottom of the name text.
const NAMEPLATE_HEAD_GAP: float = 0.16
const COTTAGE: Vector3 = SITE_HOME
const WALL_HEIGHT: float = 3.123
const WALL_OUTER: float = 0.314
const CORNER_BRICK_CENTRE_Y: float = 1.501
## The doorway cell on the south (road-facing) wall, and the marker the learner stands at.
const DOOR_CELL: Vector3 = Vector3(-1.0, 0.0, 2.0)
const INTERACT_RANGE: float = 3.6
const CAMERA_DEFAULT_OFFSET: Vector3 = Vector3(0.0, 4.6, 6.6)
const CAMERA_DEFAULT_LOOK: Vector3 = Vector3.ZERO
const CAMERA_CLEARANCE_RADIUS: float = 4.5

## Hub backdrop mode, set by PlayerHub before the scene ever enters the tree.
##
## The village is built exactly once and in full -- terrain, lighting, road, buildings,
## trees, props and the static batch -- because the hub shows the real world rather
## than a picture of it. What hub mode strips is the *gameplay* layer only: no avatar node,
## no input actions, no Back override, no markers, no activity overlay, no HUD, and a fixed
## scenic camera pose instead of a rig that follows a learner. Nothing here duplicates the
## world; it is the same scene with its interactive half switched off.
var hub_mode: bool = false

## Fixed anchor and arm for the hub's backdrop view: standing on the street a little south
## of the cottage and looking north, which is the village's own authored first frame. The
## rig keeps its collision sweep and re-centre behaviour, it simply has nothing to follow.
## Posing this is what puts the village where the hub leaves it visible: the menu covers the
## left column and the top band, so the arm is long and nearly level rather than the
## gameplay's steep over-the-shoulder tilt. That pushes the foreground out of the bottom of
## the frame and drops the houses, the street and the treeline into the open right-hand
## side, behind the character.
const HUB_CAMERA_ANCHOR: Vector3 = Vector3(0.0, 0.0, 12.0)
const HUB_CAMERA_OFFSET: Vector3 = Vector3(-1.5, 3.6, 13.0)
const HUB_CAMERA_LOOK: Vector3 = Vector3.ZERO
const HOME_LOCATION_ID: String = "home"
const ROAD_LOCATION_ID: String = "road"
const CHURCH_LOCATION_ID: String = "church"
const FARM_LOCATION_ID: String = "farm"
const GYMNASIUM_LOCATION_ID: String = "gymnasium"
const LIBCUACAN_COLD_SPRING_LOCATION_ID: String = "libuacan_cold_spring"
const SPRING_WATER_SHADER: Shader = preload("res://resources/water/spring_water.gdshader")
## The shipped flat bed's radial gradient, kept stop for stop. The bed is a mesh now, so the
## gradient is sampled per vertex instead of sampled from a radial texture.
const SPRING_BED_STOPS: Array[float] = [0.0, 0.42, 0.72, 0.90, 1.0]
const SPRING_BED_TINTS: Array[Color] = [
	Color(0.018, 0.130, 0.150),
	Color(0.025, 0.220, 0.230),
	Color(0.060, 0.330, 0.300),
	Color(0.300, 0.420, 0.300),
	Color(0.480, 0.420, 0.270),
]
const SCHOOL_LOCATION_ID: String = "school"
const WINDOW_HOLE_BASE_Y: float = 1.13
const WINDOW_HOLE_CENTRE_Y: float = 1.735
const DOOR_OPENING_HALF_WIDTH: float = 0.619
const DOOR_OPENING_HEIGHT: float = 2.082
const GABLE_BASE_Y: float = 3.00
const GABLE_HALF_WIDTH: float = 1.562
const GABLE_APEX_Y: float = 5.28
## Plaster albedo, taken from the wall piece itself so the infill cannot end up a different
## shade of cream from the wall it is filling in.
const PLASTER_TEXTURE: String = "T_Plaster_BaseColor.png"
## Fence module. The imported `Prop_WoodenFence_Single` is 2.064 m long in its own local x,
## 0.838 m tall and only 0.12 m deep, with its bounds centre 0.391 m above its feet. Every
## yard below is built from whole panels stretched to the exact span between posts, so a run
## has no gap at a corner and no panel buried in a wall.
const FENCE_MODULE_LENGTH: float = 2.064
## The panel's bounds centre is 0.391 m above its feet, and its feet stand 0.028 m below the
## imported origin. Putting that centre at 0.40 m leaves the feet about 2 cm into the grass --
## enough to hide a seam on the flat village plate, without the 8 cm burial the old 0.34 m
## hand placements produced.
const FENCE_CENTRE_Y: float = 0.40
## Cottage front yard: a single line south of the porch, with the gate on the door/porch axis.
const COTTAGE_FENCE_HALF_WIDTH: float = 4.2
const COTTAGE_FENCE_Z_OFFSET: float = 8.0
const COTTAGE_FENCE_GATE_WIDTH: float = 2.4
const STORE: Vector3 = SITE_STORE
const STORE_TILES: Vector2i = Vector2i(2, 3)
const STORE_APRON_TILES: Vector2i = Vector2i(2, 3)
const STORE_LOCATION_ID: String = "sari_sari_store"
const STORE_ROOF_KEY: String = "roof_4x6"
const STORE_ROOF_CENTRE_Y: float = 1.601
const STORE_SIGN_WIDTH: float = 2.60
const ROOF_6X8_SIZE: Vector3 = Vector3(8.250, 5.672, 9.683)
const ROOF_6X8_CENTRE_Y: float = 2.054
const ROOF_6X8_RIDGE_TOP_Y: float = 4.846
const ROOF_6X8_PROFILE: Array[Vector2] = [
	Vector2(0.125, 3.7416), Vector2(0.375, 3.3914), Vector2(0.625, 3.0413),
	Vector2(0.875, 2.6911), Vector2(1.125, 2.3506), Vector2(1.375, 2.0255),
	Vector2(1.625, 1.6942), Vector2(1.875, 1.3629), Vector2(2.125, 1.0317),
	Vector2(2.375, 0.7159), Vector2(2.625, 0.4460), Vector2(2.875, 0.1761),
	Vector2(3.125, -0.0810), Vector2(3.375, -0.3383), Vector2(3.625, -0.6158),
]
const CHURCH_WIDTH: float = 8.0
const EAVE_OVERHANG: float = 0.757
const CHURCH_ROOF_SCALE_X: float = (CHURCH_WIDTH + 2.0 * EAVE_OVERHANG) / ROOF_6X8_SIZE.x
const CHURCH_CENTER: Vector3 = SITE_CHURCH
const CHURCH_TILES: Vector2i = Vector2i(4, 4)
## Churchyard fence. A rectangle, not a ring: the 8 x 8 m church roof plus its 0.757 m eave
## reaches 6.73 m at the corners, so a 6 m circle cut through the roof. These half extents keep
## the fence outside the roof (corner distance 7.99 m) while staying inside the 8 m church
## scatter clearing, and the 4.4 m south gate spans both the door and the marker.
const CHURCH_FENCE_HALF_WIDTH: float = 5.6
const CHURCH_FENCE_HALF_DEPTH: float = 5.7
const CHURCH_FENCE_GATE_OFFSET_X: float = 1.0
const CHURCH_FENCE_GATE_WIDTH: float = 4.4
## How far above the wall head the shell's underside is placed at the wall plane. The cottage's own
## measured clearance is 0.021 m, which is why no seam shows there.
const ROOF_WALL_CLEARANCE: float = 0.02
## How far the gable infill's base drops below the wall head so the join hides behind the wall, as
## the cottage's does (its GABLE_BASE_Y is 0.123 m below the wall head).
const GABLE_BASE_DROP: float = 0.12
const CHURCH_CROSS_SEAT: float = 0.15
const GYM_HALF_WIDTH: float = 8.0
const GYM_DEPTH: float = 12.0
const GYM_ROOF_SCALE_X: float = GYM_HALF_WIDTH / 3.625
const ROOF_BARGE_OVERHANG: float = 0.30
const GYM_ROOF_SCALE_Z: float = (GYM_DEPTH + 2.0 * ROOF_BARGE_OVERHANG) / ROOF_6X8_SIZE.z
## The Gymnasium abuts the street on its west side, so its yard is fenced on the south, east
## and north only; the road is the west boundary and the building itself closes the middle.
## The south line sits clear of the marker ring and its 4.4 m gate spans the marker and the
## double doors together.
const GYM_FENCE_WEST_END_OFFSET: float = -7.6
const GYM_FENCE_EAST_OFFSET: float = 10.0
const GYM_FENCE_SOUTH_OFFSET: float = 12.5
const GYM_FENCE_NORTH_OFFSET: float = -12.0
const GYM_FENCE_GATE_OFFSET_X: float = -1.2
const GYM_FENCE_GATE_WIDTH: float = 4.4
const SCHOOL_HALF_WIDTH: float = 4.0
const SCHOOL_DEPTH: float = 6.0
## Schoolyard: a full rectangle east of the street. The gate is in the west line at the
## south-west corner, directly on the road approach to the marker, so the learner enters at
## the marker instead of walking through a fence.
const SCHOOL_FENCE_WEST_OFFSET: float = -5.6
const SCHOOL_FENCE_EAST_OFFSET: float = 12.0
const SCHOOL_FENCE_SOUTH_OFFSET: float = 15.5
const SCHOOL_FENCE_NORTH_OFFSET: float = -13.0
const SCHOOL_FENCE_WEST_GATE_WIDTH: float = 3.3
## 8 m across plus the same 0.757 m eave the cottage, the store and the Church use. Unscaled the
## piece's 0.125 m edge would sit inside the wall's own 0.314 m thickness.
const SCHOOL_ROOF_SCALE_X: float = (
	SCHOOL_HALF_WIDTH * 2.0 + 2.0 * EAVE_OVERHANG
) / ROOF_6X8_SIZE.x
const SCHOOL_ROOF_SCALE_Z: float = (SCHOOL_DEPTH + 2.0 * ROOF_BARGE_OVERHANG) / ROOF_6X8_SIZE.z
const WALL_COURSE_TOP: float = 3.123
var _player: Player3D
## `Player/PlayerNameplate`: the child's name as plain billboarded text above the head.
## Parenting it to the avatar is what makes it follow walking, running and jumping for free.
var _nameplate_root: Node3D
var _nameplate_label: Label3D
## Height of the laid-out text in Label3D pixels, cached so the per-frame anchor does not have
## to re-measure the font.
var _nameplate_text_height_px: float = 0.0
var _camera_rig: FollowCamera3D
var _overlay: ActivityOverlay3D
var _nature_collision: StaticBody3D = null
var _nature_collider_count: int = 0
var _nature_bounds_cache: Dictionary = {}
var _hud: Control
var _title: Label
var _brand: Label
var _prompt: Label
var _open_button: Button
var _run_button: Button
## Slow-walk toggle directly above RUN. It is a sibling of RUN, not a replacement: RUN keeps its
## position, label, toggle state and 8.0 m/s behaviour exactly.
var _walk_button: Button
var _jump_button: Button
var _home_button: Button
## Right-thumb look area and the one-button way back to the behind-the-avatar view. Both are
## HUD controls; the camera rig itself never reads an input event.
var _camera_control: TouchCameraControl
var _reset_button: Button
var _touch_pad: TouchDirectionPad
var _marker_ring: MeshInstance3D
var _marker_prompt: Label3D


func _enter_tree() -> void:
	if hub_mode:
		_prepare_hub_camera()
		return
	_configure_player()


func _configure_player() -> void:
	var avatar: Player3D = get_node_or_null("Player") as Player3D
	if avatar == null:
		return
	configure_avatar(avatar, GameState.character_id)


## Applies the persisted character choice to any Player3D.
##
## Shared by this world's own avatar and by PlayerHub's showcase figure, so the hub can
## never show a different Boy or Girl than the village spawns. GameState stays outside:
## the caller decides whose profile is being applied.
static func configure_avatar(avatar: Player3D, character_id: String) -> void:
	# CharacterProfiles resolves legacy or unknown ids to a valid playable character before
	# any model is loaded, so an old save can never spawn an NPC or a white mannequin.
	var profile: Dictionary = CharacterProfiles.appearance(character_id)
	avatar.character_key = str(profile["model"])
	avatar.skin_key = str(profile["skin"])
	avatar.hair_style = str(profile["hair"])
	avatar.model_scale = float(profile["scale"])
	avatar.wear_backpack = true
	avatar.backpack_color = profile["backpack_color"] as Color
	avatar.backpack_accent_color = profile["backpack_accent"] as Color
	avatar.wear_skirt = bool(profile.get("wear_skirt", false))
	avatar.wear_sombrero = bool(profile["sombrero"])
	avatar.sombrero_band_color = profile["sombrero_band"] as Color
	avatar.wear_baseball_cap = bool(profile["baseball_cap"])
	avatar.cap_crown_color = profile["cap_crown"] as Color
	avatar.cap_panel_color = profile["cap_panel"] as Color
	avatar.cap_brim_color = profile["cap_brim"] as Color
	avatar.cap_emblem_color = profile["cap_emblem"] as Color


## Points the shared camera rig at a static anchor before the rig resolves its own target in
## _ready(). Doing it here is what keeps hub mode from warning about a Player node it never
## builds, and from swinging towards a target that does not exist.
func _prepare_hub_camera() -> void:
	var rig: FollowCamera3D = get_node_or_null("CameraRig") as FollowCamera3D
	if rig == null:
		push_error("VillageWorld: hub backdrop mode needs the CameraRig node.")
		return
	var anchor: Node3D = Node3D.new()
	anchor.name = "HubAnchor"
	anchor.position = HUB_CAMERA_ANCHOR
	add_child(anchor)
	rig.target_path = NodePath("../HubAnchor")
	rig.offset = HUB_CAMERA_OFFSET
	rig.look_offset = HUB_CAMERA_LOOK


func _ready() -> void:
	last_ready_ms = 0.0
	var ready_start_us: int = Time.get_ticks_usec()
	if hub_mode:
		# Backdrop only: the menu owns input, Back handling and scene changes, so this world
		# installs no actions and does not touch quit-on-back.
		_setup_sun()
		_setup_hub_camera()
	else:
		GameInput.install()
		var tree: SceneTree = get_tree()
		if tree != null:
			tree.set_quit_on_go_back(false)
		_setup_sun()
		_setup_player()
		_setup_camera()
	# The scenery is shared by both modes: the hub backdrop is the real village, not a
	# picture of it. Only the gameplay layer below is exclusive to the playable world.
	_setup_ground()
	_setup_boundary()
	_setup_apron()
	_setup_ridges()
	_setup_treeline()
	_setup_road()
	_setup_props()
	_setup_ground_details()
	_setup_meadow_grass()
	_setup_cottage()
	_setup_store()
	_setup_church()
	_setup_farm()
	_setup_gymnasium()
	_setup_cold_spring()
	_setup_school()
	if not hub_mode:
		_setup_markers()
		_setup_overlay()
		_setup_hud()
		_apply_hud_layout()
	_batch_static_geometry()
	_disable_realtime_shadows(self)
	if not hub_mode:
		get_viewport().size_changed.connect(_apply_hud_layout)
	last_ready_ms = float(Time.get_ticks_usec() - ready_start_us) / 1000.0


func _batch_static_geometry() -> void:
	# Headless runs have no renderer to optimise and their tests inspect the finished
	# batches on the first frame, so they keep the synchronous path. Windowed play defers
	# the merge until after the village has painted, spreading it across frames: the
	# learner sees the same geometry throughout, but the transition no longer blocks on it.
	if DisplayServer.get_name() == "headless":
		StaticMeshBatcher.batch(self, STATIC_BATCH_ROOTS)
		return
	_batch_static_geometry_deferred()


func _batch_static_geometry_deferred() -> void:
	await StaticMeshBatcher.batch_incremental(self, STATIC_BATCH_ROOTS)


func _disable_realtime_shadows(node: Node) -> void:
	if node is CanvasLayer:
		return
	if node is Light3D:
		(node as Light3D).shadow_enabled = false
	elif node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child: Node in node.get_children():
		_disable_realtime_shadows(child)
func _exit_tree() -> void:
	if is_instance_valid(_touch_pad):
		_touch_pad.release_all()
	if is_instance_valid(_camera_control):
		_camera_control.release_all()
		_camera_control.input_enabled = false
	if _player != null and is_instance_valid(_player):
		_player.external_direction = Vector2.ZERO
		_player.external_walk = false
		_player.external_sprint = false
	# Hand the engine's Android Back default back to whatever screen comes next. The request
	# that caused this exit has already been handled, so restoring it cannot quit that frame.
	# Backdrop mode never changed that flag, so it must not restore it either: while the
	# world is scenery behind the hub, Back belongs to the screen that owns the menu.
	if hub_mode:
		return
	var tree: SceneTree = get_tree()
	if tree != null:
		tree.set_quit_on_go_back(true)


func _process(_delta: float) -> void:
	if hub_mode:
		return
	if _player == null:
		return
	if _overlay != null and _overlay.is_open():
		return
	_player.external_direction = Vector2.ZERO if _touch_pad == null else _touch_pad.direction()
	if _camera_rig != null:
		_player.camera_yaw = _camera_rig.orbit_yaw
	_update_interaction()
	_update_nameplate_anchor()
# --- scene construction -----------------------------------------------------
func _setup_sun() -> void:
	var sun: DirectionalLight3D = get_node_or_null("Sun") as DirectionalLight3D
	if sun == null:
		push_warning("VillageWorld: no Sun node; the village will be ambient-only.")
		return
	sun.rotation_degrees = Vector3(-52.0, -38.0, 0.0)
	sun.light_energy = 0.78
	sun.light_color = Color(1.0, 0.97, 0.9)
	sun.shadow_enabled = false
func _setup_player() -> void:
	if hub_mode:
		return
	_player = get_node_or_null("Player") as Player3D
	if _player == null:
		push_error("VillageWorld: Player node missing or wrong type.")
		return
	var shape_node: CollisionShape3D = _player.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape_node != null:
		shape_node.position = Vector3(0.0, 0.85, 0.0)
	if shape_node != null and shape_node.shape == null:
		var capsule: CapsuleShape3D = CapsuleShape3D.new()
		capsule.radius = 0.35
		capsule.height = 1.7
		shape_node.shape = capsule
	_player.global_position = PLAYER_SPAWN
	_player.rotation.y = PI
	_setup_player_nameplate()


## The floating name above the learner's head, built once and then only re-measured when the
## saved name changes. It is one billboarded Label3D: no SubViewport, no per-frame script, and
## no background plate or decorative container of any kind.
func _setup_player_nameplate() -> void:
	if _player == null:
		return
	_nameplate_root = Node3D.new()
	_nameplate_root.name = "PlayerNameplate"
	_player.add_child(_nameplate_root)

	_nameplate_label = Label3D.new()
	_nameplate_label.name = "NameText"
	_nameplate_label.font = UIKit.font_display_face()
	_nameplate_label.font_size = NAMEPLATE_FONT_SIZE
	_nameplate_label.pixel_size = NAMEPLATE_PIXEL_SIZE
	# Constant screen size: the label must not grow toward the camera when the child walks up
	# to it or the camera is pulled in close.
	_nameplate_label.fixed_size = true
	_nameplate_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_nameplate_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# Warm cream lettering with a chocolate outline: plain text, but strong contrast over grass,
	# road and sky without any background shape behind it.
	_nameplate_label.modulate = Color(1.0, 0.95, 0.80)
	_nameplate_label.outline_modulate = Color(0.20, 0.12, 0.06)
	_nameplate_label.outline_size = 10
	_nameplate_label.shaded = false
	_nameplate_label.double_sided = true
	_nameplate_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_nameplate_root.add_child(_nameplate_label)

	GameState.profile_changed.connect(_refresh_player_nameplate)
	_refresh_player_nameplate()
	# Bone attachments resolve their pose over the first frame, so measure once more after it.
	_refresh_player_nameplate.call_deferred()


func _refresh_player_nameplate() -> void:
	if _nameplate_root == null or not is_instance_valid(_nameplate_root):
		return
	if _nameplate_label == null:
		return
	var name_text: String = GameState.player_name.strip_edges().to_upper()
	# An empty or missing profile shows no nameplate at all rather than the wrong child's name.
	_nameplate_root.visible = not name_text.is_empty()
	if name_text.is_empty():
		return

	var font: Font = _nameplate_label.font
	var size: int = NAMEPLATE_FONT_SIZE
	var lines: PackedStringArray = PackedStringArray([name_text])
	var widest_px: float = _nameplate_text_width(name_text, font, size)
	# Shrink a long single line only to the point where wrapping a two-word name is better.
	while size > NAMEPLATE_WRAP_FONT_SIZE \
			and widest_px > NAMEPLATE_MAX_WIDTH_PX:
		size -= 2
		widest_px = _nameplate_text_width(name_text, font, size)
	# A two-word name that is still too wide becomes two balanced, centred lines: narrower and
	# more readable than one plaque stretching into a banner.
	if widest_px > NAMEPLATE_MAX_WIDTH_PX:
		var split: PackedStringArray = _nameplate_split(name_text)
		if split.size() == 2:
			lines = split
			size = NAMEPLATE_FONT_SIZE
			widest_px = maxf(
				_nameplate_text_width(lines[0], font, size),
				_nameplate_text_width(lines[1], font, size)
			)
			while size > NAMEPLATE_MIN_FONT_SIZE \
					and widest_px > NAMEPLATE_MAX_WIDTH_PX:
				size -= 2
				widest_px = maxf(
					_nameplate_text_width(lines[0], font, size),
					_nameplate_text_width(lines[1], font, size)
				)
	# A name with no space keeps shrinking to the readable floor instead.
	if lines.size() == 1:
		while size > NAMEPLATE_MIN_FONT_SIZE \
				and widest_px > NAMEPLATE_MAX_WIDTH_PX:
			size -= 2
			widest_px = _nameplate_text_width(name_text, font, size)
	_nameplate_label.font_size = size
	_nameplate_label.line_spacing = NAMEPLATE_LINE_GAP_PX
	_nameplate_label.text = "\n".join(lines)

	var line_height_px: float = widest_px
	if font != null:
		line_height_px = font.get_string_size("Ag", HORIZONTAL_ALIGNMENT_LEFT, -1, size).y
	else:
		line_height_px = float(size)
	_nameplate_text_height_px = line_height_px * float(lines.size())
	_nameplate_text_height_px += float(NAMEPLATE_LINE_GAP_PX * (lines.size() - 1))
	_update_nameplate_anchor()


## `fixed_size` keeps the text the same size on screen, which means its height in world space
## grows with camera distance. Re-anchor it every frame from the real camera distance so the
## bottom of the text stays just above the head instead of sinking through it when the camera
## pulls back or floating away when it is close.
func _update_nameplate_anchor() -> void:
	if _nameplate_root == null or not is_instance_valid(_nameplate_root):
		return
	if _player == null or not is_instance_valid(_player):
		return
	var head_top: float = _player_visual_top()
	var distance: float = NAMEPLATE_REFERENCE_DISTANCE
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera != null:
		var head_world: Vector3 = _player.global_transform * Vector3(0.0, head_top, 0.0)
		distance = camera.global_position.distance_to(head_world)
	var text_height: float = _nameplate_text_height_px * NAMEPLATE_PIXEL_SIZE * distance
	_nameplate_root.position = Vector3(
		0.0, head_top + NAMEPLATE_HEAD_GAP + text_height * 0.5, 0.0
	)


func _nameplate_text_width(text: String, font: Font, size: int) -> float:
	if font != null:
		return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	# Without the display face, estimate a sane width rather than measuring zero.
	return float(text.length()) * float(size) * 0.6


## Splits a two-word name at the space nearest its middle, so both lines stay balanced. A
## single word (or a name whose only space is at an edge) is returned unchanged.
func _nameplate_split(text: String) -> PackedStringArray:
	var middle: int = text.length() / 2
	var best: int = -1
	for index: int in text.length():
		if text[index] != " ":
			continue
		if best < 0 or absi(index - middle) < absi(best - middle):
			best = index
	if best <= 0 or best >= text.length() - 1:
		return PackedStringArray([text])
	var first: String = text.substr(0, best).strip_edges()
	var second: String = text.substr(best + 1).strip_edges()
	if first.is_empty() or second.is_empty():
		return PackedStringArray([text])
	return PackedStringArray([first, second])


## Height of the top of the learner's head in the player's own space, read from the rig's Head
## joint rather than from loose mesh bounds: accessory meshes that are present but switched off
## still carry high bounding boxes, and they must not lift the name above the child's head.
## The rig's Head joint sits about 0.72 m below the top of the head/hair, and the sombrero adds
## about 0.42 m when it is actually worn, so both are measured against the model's own scale.
func _player_visual_top() -> float:
	var top: float = 1.75
	if _player == null:
		return top
	var skeleton: Skeleton3D = ModelLibrary.find_node_of_class(_player, "Skeleton3D") as Skeleton3D
	if skeleton == null:
		return top
	var head_bone: int = skeleton.find_bone("Head")
	if head_bone < 0:
		return top
	# The REST pose, not the animated one: a crouch, jump or run must never lower the plaque.
	var head_world: Vector3 = skeleton.global_transform * skeleton.get_bone_global_rest(head_bone).origin
	var head_y: float = (_player.global_transform.affine_inverse() * head_world).y
	var scale: float = maxf(_player.model_scale, 0.5)
	top = head_y + 0.72 * scale
	if _player.wear_sombrero:
		top += 0.42 * scale
	return clampf(top, 1.60, 2.30)


func _setup_camera() -> void:
	if hub_mode:
		return
	_camera_rig = get_node_or_null("CameraRig") as FollowCamera3D
	if _camera_rig == null:
		push_error("VillageWorld: CameraRig node missing or wrong type.")
		return
	_camera_rig.target_path = NodePath("../Player")
	_camera_rig.offset = CAMERA_DEFAULT_OFFSET
	_camera_rig.look_offset = CAMERA_DEFAULT_LOOK
	_camera_rig.refresh_default_pose()
	_camera_rig.snap_to_target()


## Hub backdrop: the rig already carries its anchor and arm from _prepare_hub_camera(), so
## this only resolves the pose once the scene is in the tree.
func _setup_hub_camera() -> void:
	_camera_rig = get_node_or_null("CameraRig") as FollowCamera3D
	if _camera_rig == null:
		push_error("VillageWorld: CameraRig node missing or wrong type.")
		return
	_camera_rig.refresh_default_pose()
	_camera_rig.snap_to_target()
## The ground grid and its vertex colours are identical on every visit, so the generated
## mesh (and the one material that reads those colours) is built once and shared. Resource
## sharing is safe here: neither is mutated after creation, and only one village is visible
## at a time.
static var _ground_mesh_cache: ArrayMesh = null
static var _ground_material_cache: StandardMaterial3D = null


func _setup_ground() -> void:
	var ground: StaticBody3D = StaticBody3D.new()
	ground.name = "Ground"
	add_child(ground)
	var depth: float = GROUND_Z_SOUTH - GROUND_Z_NORTH
	# One plate with a square of it removed under the spring, where the pool basin is cut into
	# the ground. Four boxes rather than one: the basin's own mesh carries the collision inside
	# the hole, so the learner walks down the bowl instead of standing on a disc over it.
	var hole: float = WaterVolume3D.GROUND_CARVE_RADIUS
	var hole_x: float = SITE_COLD_SPRING.x
	var hole_z: float = SITE_COLD_SPRING.z
	var north_depth: float = (hole_z - hole) - GROUND_Z_NORTH
	var south_depth: float = GROUND_Z_SOUTH - (hole_z + hole)
	_ground_plate_collider(ground, Vector3(
		0.0, -0.5, (GROUND_Z_NORTH + hole_z - hole) * 0.5
	), Vector3(GROUND_HALF_X * 2.0, 1.0, north_depth))
	_ground_plate_collider(ground, Vector3(
		0.0, -0.5, (hole_z + hole + GROUND_Z_SOUTH) * 0.5
	), Vector3(GROUND_HALF_X * 2.0, 1.0, south_depth))
	_ground_plate_collider(ground, Vector3(
		(-GROUND_HALF_X + hole_x - hole) * 0.5, -0.5, hole_z
	), Vector3((hole_x - hole) + GROUND_HALF_X, 1.0, hole * 2.0))
	_ground_plate_collider(ground, Vector3(
		(hole_x + hole + GROUND_HALF_X) * 0.5, -0.5, hole_z
	), Vector3(GROUND_HALF_X - (hole_x + hole), 1.0, hole * 2.0))
	const CELL: float = 2.5
	var x_segments: int = int(round(GROUND_HALF_X * 2.0 / CELL))
	var z_segments: int = int(round(depth / CELL))
	var x_step: float = GROUND_HALF_X * 2.0 / float(x_segments)
	var z_step: float = depth / float(z_segments)
	if _ground_mesh_cache == null:
		var tool: SurfaceTool = SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for z_index: int in (z_segments + 1):
			for x_index: int in (x_segments + 1):
				var x: float = -GROUND_HALF_X + float(x_index) * x_step
				var z: float = GROUND_Z_NORTH + float(z_index) * z_step
				tool.set_color(_ground_colour(x, z))
				tool.set_normal(Vector3.UP)
				tool.add_vertex(Vector3(x, 0.0, z))
		for z_index: int in z_segments:
			for x_index: int in x_segments:
				# The quads over the spring are removed: the pool basin mesh fills that gap, and a
				# flat grass triangle left in place would be drawn across the bowl and hide the water.
				if _ground_carved_at(
					-GROUND_HALF_X + (float(x_index) + 0.5) * x_step,
					GROUND_Z_NORTH + (float(z_index) + 0.5) * z_step
				):
					continue
				var i0: int = z_index * (x_segments + 1) + x_index
				var i1: int = i0 + (x_segments + 1)
				var i2: int = i0 + 1
				var i3: int = i1 + 1
				tool.add_index(i0)
				tool.add_index(i2)
				tool.add_index(i1)
				tool.add_index(i1)
				tool.add_index(i2)
				tool.add_index(i3)
		_ground_mesh_cache = tool.commit() as ArrayMesh
	if _ground_material_cache == null:
		# The colour comes from the vertex data, not from a material override, so this is
		# unlit-friendly: the sun still shades the surface through the per-vertex normal.
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.roughness = 0.92
		material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		_ground_material_cache = material
	var mesh_instance: MeshInstance3D = MeshInstance3D.new()
	mesh_instance.name = "GroundMesh"
	mesh_instance.mesh = _ground_mesh_cache
	mesh_instance.material_override = _ground_material_cache
	ground.add_child(mesh_instance)
const BOUNDARY_INSET: float = 0.6
const BOUNDARY_HEIGHT: float = 4.0
const BOUNDARY_THICKNESS: float = 1.0


func _setup_boundary() -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "WorldBoundary"
	add_child(body)
	var half_x: float = GROUND_HALF_X - BOUNDARY_INSET
	var south: float = GROUND_Z_SOUTH - BOUNDARY_INSET
	var north: float = GROUND_Z_NORTH + BOUNDARY_INSET
	var middle_z: float = (south + north) * 0.5
	var thickness: float = BOUNDARY_THICKNESS
	var height: float = BOUNDARY_HEIGHT
	# Each wall's inner face sits exactly on the inset line and the wall grows outward from
	# it, so the walkable rectangle is the inset rectangle and nothing more.
	_add_boundary_wall(
		body,
		Vector3(-half_x - thickness * 0.5, height * 0.5, middle_z),
		Vector3(thickness, height, south - north + thickness * 2.0)
	)
	_add_boundary_wall(
		body,
		Vector3(half_x + thickness * 0.5, height * 0.5, middle_z),
		Vector3(thickness, height, south - north + thickness * 2.0)
	)
	_add_boundary_wall(
		body,
		Vector3(0.0, height * 0.5, south + thickness * 0.5),
		Vector3(half_x * 2.0 + thickness * 2.0, height, thickness)
	)
	_add_boundary_wall(
		body,
		Vector3(0.0, height * 0.5, north - thickness * 0.5),
		Vector3(half_x * 2.0 + thickness * 2.0, height, thickness)
	)


func _add_boundary_wall(body: StaticBody3D, centre: Vector3, size: Vector3) -> void:
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = box
	collider.position = centre
	body.add_child(collider)


## True for a ground cell whose centre is over the spring: those triangles are not emitted, and
## the spring's own apron mesh covers the hole.
static func _ground_carved_at(x: float, z: float) -> bool:
	var gap: Vector2 = Vector2(x - SITE_COLD_SPRING.x, z - SITE_COLD_SPRING.z)
	return gap.length() < WaterVolume3D.GROUND_CARVE_RADIUS


func _ground_plate_collider(ground: StaticBody3D, centre: Vector3, size: Vector3) -> void:
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = box
	collider.position = centre
	ground.add_child(collider)


func _ground_colour(x: float, z: float) -> Color:
	var patches: float = _ground_noise(x * 0.032, z * 0.032)
	var drift: float = _ground_noise(x * 0.085 + 13.7, z * 0.085 - 7.4)
	var fleck: float = _ground_noise(x * 0.21 - 5.1, z * 0.21 + 4.8)
	var patch_tone: float = smoothstep(0.22, 0.78, patches)
	var base: Color = GRASS_DEEP.lerp(GRASS_MID, 0.08 + patch_tone * 0.84)
	base = base.lerp(GRASS_LIGHT, smoothstep(0.55, 0.92, drift) * 0.50)
	base = base.lerp(GRASS_WARM, smoothstep(0.60, 0.94, fleck) * 0.14)
	# A dirt yard around the cottage.
	var c: Vector2 = Vector2(x - COTTAGE.x, z - COTTAGE.z)
	var d_cottage: float = c.length()
	if d_cottage < 8.0:
		var blend: float = 1.0 - (d_cottage / 8.0)
		base = base.lerp(EARTH, smoothstep(0.0, 1.0, blend) * 0.65)
	# A dirt yard around the store.
	var s: Vector2 = Vector2(x - STORE.x, z - STORE.z)
	var d_store: float = s.length()
	if d_store < 8.0:
		var blend2: float = 1.0 - (d_store / 8.0)
		base = base.lerp(EARTH, smoothstep(0.0, 1.0, blend2) * 0.65)
	var across: float = absf(x)
	var shoulder_outer: float = ROAD_HALF_WIDTH + ROAD_SHOULDER_WIDTH + ROAD_CURB_WIDTH
	if across < shoulder_outer + 1.6 and z < ROAD_Z_SOUTH + 4.0 and z > ROAD_Z_NORTH - 4.0:
		var edge: float = 1.0 - smoothstep(shoulder_outer, shoulder_outer + 1.6, across)
		base = base.lerp(EARTH, edge * 0.55)
	var d_end: float = minf(absf(z - ROAD_Z_SOUTH), absf(z - ROAD_Z_NORTH))
	if d_end < 8.0 and across < 35.0:
		var shoulder: float = 1.0 - (d_end / 8.0)
		base = base.lerp(EARTH, shoulder * 0.55)
	return base


func _ground_noise(x: float, z: float) -> float:
	var x0: int = floori(x)
	var z0: int = floori(z)
	var fx: float = x - float(x0)
	var fz: float = z - float(z0)
	var ux: float = fx * fx * (3.0 - 2.0 * fx)
	var uz: float = fz * fz * (3.0 - 2.0 * fz)
	var a: float = _ground_hash(x0, z0)
	var b: float = _ground_hash(x0 + 1, z0)
	var c: float = _ground_hash(x0, z0 + 1)
	var d: float = _ground_hash(x0 + 1, z0 + 1)
	return lerpf(lerpf(a, b, ux), lerpf(c, d, ux), uz)


func _ground_hash(x: int, z: int) -> float:
	var value: int = (x * 73856093) ^ (z * 19349663) ^ 83492791
	value = (value ^ (value >> 13)) * 1274126177
	value = value & 0x7fffffff
	return float(value) / 2147483647.0
func _setup_apron() -> void:
	var backdrop: Node3D = Node3D.new()
	backdrop.name = "Backdrop"
	add_child(backdrop)
	var apron: MeshInstance3D = MeshInstance3D.new()
	apron.name = "Apron"
	apron.mesh = _apron_mesh()
	# Background land casts nothing: the sun does not need a shadow pass for it, and the 60 m
	# directional cutoff would otherwise draw a hard edge across the apron further out.
	apron.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.92
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	apron.material_override = material
	backdrop.add_child(apron)
func _apron_mesh() -> ArrayMesh:
	var loop: Dictionary = _apron_seam_loop(APRON_STATIONS)
	var points: PackedVector2Array = loop["points"]
	var normals: PackedVector2Array = loop["normals"]
	var rings: int = APRON_RING_OFFSETS.size()
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring: int in rings:
		var offset: float = APRON_RING_OFFSETS[ring]
		for station: int in APRON_STATIONS:
			var u: float = float(station) / float(APRON_STATIONS)
			var flat: Vector2 = points[station] + normals[station] * offset
			var y: float = APRON_RING_HEIGHTS[ring] + APRON_RING_WOBBLE[ring] * _apron_wobble(u)
			var grass: Color = _ground_colour(flat.x, flat.y)
			tool.set_color(grass.lerp(APRON_HAZE_COLOUR, APRON_HAZE_MIX[ring]))
			tool.set_normal(Vector3.UP)
			tool.add_vertex(Vector3(flat.x, y, flat.y))
	for ring: int in rings - 1:
		for station: int in APRON_STATIONS:
			var next: int = (station + 1) % APRON_STATIONS
			var inner: int = ring * APRON_STATIONS + station
			var inner_next: int = ring * APRON_STATIONS + next
			var outer: int = (ring + 1) * APRON_STATIONS + station
			var outer_next: int = (ring + 1) * APRON_STATIONS + next
			tool.add_index(inner)
			tool.add_index(inner_next)
			tool.add_index(outer)
			tool.add_index(outer)
			tool.add_index(inner_next)
			tool.add_index(outer_next)
	return tool.commit()
func _apron_seam_loop(stations: int) -> Dictionary:
	var a: float = GROUND_HALF_X + APRON_SEAM_GAP
	var cz: float = (GROUND_Z_SOUTH + GROUND_Z_NORTH) * 0.5
	var b: float = (GROUND_Z_SOUTH - GROUND_Z_NORTH) * 0.5
	var r: float = APRON_SEAM_RADIUS
	var half_w: float = a - r
	var half_h: float = b - r
	var arc_length: float = PI * r * 0.5
	var pieces: Array = [
		# south edge, east half
		[half_w, Vector2(0.0, cz + b), Vector2(half_w, cz + b), Vector2(0.0, 1.0), Vector2(0.0, 1.0), false],
		# south-east corner
		[arc_length, Vector2(half_w, cz + b), Vector2(a, cz + half_h), Vector2(0.0, 1.0), Vector2(1.0, 0.0), true],
		# east edge
		[half_h * 2.0, Vector2(a, cz + half_h), Vector2(a, cz - half_h), Vector2(1.0, 0.0), Vector2(1.0, 0.0), false],
		# north-east corner
		[arc_length, Vector2(a, cz - half_h), Vector2(half_w, cz - b), Vector2(1.0, 0.0), Vector2(0.0, -1.0), true],
		# north edge
		[half_w * 2.0, Vector2(half_w, cz - b), Vector2(-half_w, cz - b), Vector2(0.0, -1.0), Vector2(0.0, -1.0), false],
		# north-west corner
		[arc_length, Vector2(-half_w, cz - b), Vector2(-a, cz - half_h), Vector2(0.0, -1.0), Vector2(-1.0, 0.0), true],
		# west edge
		[half_h * 2.0, Vector2(-a, cz - half_h), Vector2(-a, cz + half_h), Vector2(-1.0, 0.0), Vector2(-1.0, 0.0), false],
		# south-west corner
		[arc_length, Vector2(-a, cz + half_h), Vector2(-half_w, cz + b), Vector2(-1.0, 0.0), Vector2(0.0, 1.0), true],
		# south edge, west half
		[half_w, Vector2(-half_w, cz + b), Vector2(0.0, cz + b), Vector2(0.0, 1.0), Vector2(0.0, 1.0), false],
	]
	var total: float = 0.0
	for piece: Array in pieces:
		total += float(piece[0])
	var points: PackedVector2Array = PackedVector2Array()
	var normals: PackedVector2Array = PackedVector2Array()
	for station: int in stations:
		var travelled: float = total * float(station) / float(stations)
		var point: Vector2 = Vector2.ZERO
		var normal: Vector2 = Vector2(0.0, 1.0)
		for piece: Array in pieces:
			var length: float = float(piece[0])
			if travelled > length:
				travelled -= length
				continue
			var t: float = clampf(travelled / maxf(length, 0.0001), 0.0, 1.0)
			var from: Vector2 = piece[1]
			var to: Vector2 = piece[2]
			var normal_from: Vector2 = piece[3]
			var normal_to: Vector2 = piece[4]
			if bool(piece[5]):
				# An arc turns from `normal_from` to `normal_to` around the centre its own normal
				# implies, so the point and the normal are the same rotation.
				var centre: Vector2 = from - normal_from * r
				var angle_from: float = normal_from.angle()
				var angle: float = angle_from + angle_difference(angle_from, normal_to.angle()) * t
				normal = Vector2(cos(angle), sin(angle))
				point = centre + normal * r
			else:
				point = from.lerp(to, t)
				normal = normal_from
			break
		points.append(point)
		normals.append(normal)
	return {"points": points, "normals": normals}
## A smooth, seamless wobble around the apron's perimeter. Integer harmonics only, so the value at
## u = 0 and at u = 1 is the same and the closing quad cannot open a step.
func _apron_wobble(u: float) -> float:
	return sin(u * TAU * 3.0 + 0.7) * 0.62 + sin(u * TAU * 5.0 - 1.9) * 0.38
func _setup_ridges() -> void:
	var bands: Node3D = Node3D.new()
	bands.name = "RidgeBands"
	add_child(bands)
	var ridges: MeshInstance3D = MeshInstance3D.new()
	ridges.name = "Ridges"
	ridges.mesh = _ridge_mesh()
	# Background land casts nothing, for the apron's reason: no shadow pass is needed for it, and the
	# 60 m directional cutoff would otherwise draw a hard edge across the plain.
	ridges.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.92
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	ridges.material_override = material
	bands.add_child(ridges)
func _ridge_mesh() -> ArrayMesh:
	var loop: Dictionary = _apron_seam_loop(APRON_STATIONS)
	var points: PackedVector2Array = loop["points"]
	var normals: PackedVector2Array = loop["normals"]
	var rings: int = RIDGE_OFFSETS.size()
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring: int in rings:
		var offset: float = RIDGE_OFFSETS[ring]
		for station: int in APRON_STATIONS:
			var u: float = float(station) / float(APRON_STATIONS)
			var flat: Vector2 = points[station] + normals[station] * offset
			tool.set_color(_ridge_colour(u, ring, flat))
			tool.set_normal(Vector3.UP)
			tool.add_vertex(Vector3(flat.x, _ridge_height(u, ring), flat.y))
	# The apron's own winding, so the rings are stitched outward the same way it is.
	for ring: int in rings - 1:
		for station: int in APRON_STATIONS:
			var next: int = (station + 1) % APRON_STATIONS
			var inner: int = ring * APRON_STATIONS + station
			var inner_next: int = ring * APRON_STATIONS + next
			var outer: int = (ring + 1) * APRON_STATIONS + station
			var outer_next: int = (ring + 1) * APRON_STATIONS + next
			tool.add_index(inner)
			tool.add_index(inner_next)
			tool.add_index(outer)
			tool.add_index(outer)
			tool.add_index(inner_next)
			tool.add_index(outer_next)
	return tool.commit()
func _ridge_height(u: float, ring: int) -> float:
	if ring < 2:
		var edge: float = APRON_RING_HEIGHTS[APRON_RING_HEIGHTS.size() - 1] \
			+ APRON_RING_WOBBLE[APRON_RING_WOBBLE.size() - 1] * _apron_wobble(u)
		return edge + RIDGE_HEIGHTS[ring]
	return RIDGE_HEIGHTS[ring] + RIDGE_WOBBLE[ring] * _ridge_wobble(u, ring)
func _ridge_wobble(u: float, ring: int) -> float:
	var phase: float = float(ring)
	return sin(u * TAU * 7.0 + phase * 1.7 + 0.4) * 0.62 \
		+ sin(u * TAU * 11.0 - phase * 2.3 + 1.1) * 0.38
func _ridge_colour(u: float, ring: int, flat: Vector2) -> Color:
	if ring < 2:
		return _ground_colour(flat.x, flat.y).lerp(
			APRON_HAZE_COLOUR, APRON_HAZE_MIX[APRON_HAZE_MIX.size() - 1]
		)
	var tone: Color = RIDGE_COLOURS[ring - 2]
	var drift: float = 1.0 + 0.04 * _ridge_wobble(u, ring)
	return Color(
		minf(tone.r / RIDGE_LIT_GAIN.r * drift, 1.0),
		minf(tone.g / RIDGE_LIT_GAIN.g * drift, 1.0),
		minf(tone.b / RIDGE_LIT_GAIN.b * drift, 1.0),
		1.0
	)
func _setup_treeline() -> void:
	var line: Node3D = Node3D.new()
	line.name = "Treeline"
	add_child(line)
	var mesh: Mesh = _treeline_mesh()
	if mesh == null:
		push_warning("VillageWorld: no treeline mesh; the distant forest is skipped.")
		return
	# Same seam loop and same 96 stations as the apron and the ridges: a tree's distance out is
	# projected onto the one frame all three surfaces already agree on.
	var loop: Dictionary = _apron_seam_loop(APRON_STATIONS)
	var points: PackedVector2Array = loop["points"]
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = TREELINE_SEED
	var batch: MultiMesh = MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = TREELINE_COUNT
	var tree_box: AABB = mesh.get_aabb()
	var union: AABB = AABB()
	var placed: Array[Transform3D] = []
	for index: int in TREELINE_COUNT:
		var offset: float = rng.randf_range(TREELINE_OFFSET_MIN, TREELINE_OFFSET_MAX)
		# One tree per slot around that tree's own ring, nudged within it.
		var run: float = _inflated_perimeter(offset)
		var along: float = (float(index) + rng.randf_range(
			-TREELINE_SLOT_JITTER, TREELINE_SLOT_JITTER
		)) * run / float(TREELINE_COUNT)
		var flat: Vector2 = _inflated_outline(offset, along)
		var projection: Dictionary = _seam_projection(flat, points)
		var surface: float = _ridge_surface_height(
			float(projection["station"]), float(projection["offset"])
		)
		var size: float = rng.randf_range(TREELINE_SCALE_MIN, TREELINE_SCALE_MAX)
		var yaw: float = rng.randf_range(0.0, TAU)
		var basis: Basis = Basis(Vector3.UP, yaw).scaled(
			Vector3(size * TREELINE_CROWN_WIDTH, size, size * TREELINE_CROWN_WIDTH)
		)
		var transform: Transform3D = Transform3D(
			basis, Vector3(flat.x, surface - TREELINE_SINK, flat.y)
		)
		batch.set_instance_transform(index, transform)
		placed.append(transform)
		var box: AABB = transform * tree_box
		union = box if index == 0 else union.merge(box)
	batch.custom_aabb = union
	var trees: MultiMeshInstance3D = MultiMeshInstance3D.new()
	trees.name = "DistantTrees"
	trees.multimesh = batch
	trees.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trees.custom_aabb = union
	line.add_child(trees)
	line.set_meta("instance_transforms", placed)
func treeline_instances() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var line: Node = get_node_or_null("Treeline")
	if line == null or not line.has_meta("instance_transforms"):
		return out
	var placed: Array = line.get_meta("instance_transforms") as Array
	for value: Variant in placed:
		out.append(value as Transform3D)
	return out
## Half extents and centre of the ground plate, as the treeline ring needs them: (x, z) with z
## positive to the south, matching `GROUND_Z_SOUTH` / `GROUND_Z_NORTH`.
func _plate_half_span() -> Dictionary:
	return {
		"centre": Vector2(0.0, (GROUND_Z_SOUTH + GROUND_Z_NORTH) * 0.5),
		"half": Vector2(GROUND_HALF_X, (GROUND_Z_SOUTH - GROUND_Z_NORTH) * 0.5),
	}
## How far a point on the plate's outline pushed out by `offset` metres travels all the way round.
func _inflated_perimeter(offset: float) -> float:
	var half: Vector2 = _plate_half_span()["half"]
	return 4.0 * (half.x + half.y) + 2.0 * PI * offset
func _inflated_outline(offset: float, along: float) -> Vector2:
	var span: Dictionary = _plate_half_span()
	var centre: Vector2 = span["centre"]
	var half: Vector2 = span["half"]
	var corners: Array[Vector2] = [
		Vector2(half.x, half.y),
		Vector2(-half.x, half.y),
		Vector2(-half.x, -half.y),
		Vector2(half.x, -half.y),
	]
	var face_from: Array[Vector2] = [
		Vector2(half.x + offset, -half.y),
		Vector2(half.x, half.y + offset),
		Vector2(-half.x - offset, half.y),
		Vector2(-half.x, -half.y - offset),
	]
	var face_to: Array[Vector2] = [
		Vector2(half.x + offset, half.y),
		Vector2(-half.x, half.y + offset),
		Vector2(-half.x - offset, -half.y),
		Vector2(half.x, -half.y - offset),
	]
	var arc_from: Array[float] = [0.0, PI * 0.5, PI, PI * 1.5]
	var arc: float = PI * offset * 0.5
	var travelled: float = fposmod(along, _inflated_perimeter(offset))
	for side: int in 4:
		var run: float = face_from[side].distance_to(face_to[side])
		if travelled <= run:
			return centre + face_from[side].lerp(face_to[side], travelled / maxf(run, 0.0001))
		travelled -= run
		if travelled <= arc:
			var angle: float = arc_from[side] + PI * 0.5 * (travelled / maxf(arc, 0.0001))
			return centre + corners[side] + Vector2(cos(angle), sin(angle)) * offset
		travelled -= arc
	return centre + face_from[0]
func _treeline_mesh() -> Mesh:
	var packed: PackedScene = ModelLibrary.nature(TREELINE_KEY)
	if packed == null:
		return null
	var instance: Node = packed.instantiate()
	if instance == null:
		return null
	var meshes: Array[Node] = ModelLibrary.collect_nodes_of_class(instance, "MeshInstance3D")
	var mesh: Mesh = null
	for node: Node in meshes:
		var mesh_instance: MeshInstance3D = node as MeshInstance3D
		if mesh_instance != null and mesh_instance.mesh != null:
			mesh = mesh_instance.mesh
			break
	var crown: Mesh = _treeline_crown_mesh(mesh)
	instance.free()
	return crown if crown != null else mesh
func _treeline_crown_mesh(mesh: Mesh) -> Mesh:
	if mesh == null or TREELINE_CROWN_SURFACE >= mesh.get_surface_count():
		return null
	var arrays: Array = mesh.surface_get_arrays(TREELINE_CROWN_SURFACE)
	if arrays.is_empty():
		return null
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if vertices.is_empty():
		return null
	var low: float = INF
	var high: float = -INF
	for vertex: Vector3 in vertices:
		low = minf(low, vertex.y)
		high = maxf(high, vertex.y)
	if high - low < 0.001:
		return null
	var whole: AABB = mesh.get_aabb()
	var stretch: float = whole.size.y / (high - low)
	for index: int in vertices.size():
		var vertex: Vector3 = vertices[index]
		vertices[index] = Vector3(
			vertex.x, whole.position.y + (vertex.y - low) * stretch, vertex.z
		)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	if arrays[Mesh.ARRAY_NORMAL] != null:
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for index: int in normals.size():
			var normal: Vector3 = normals[index]
			normals[index] = Vector3(normal.x, normal.y / stretch, normal.z).normalized()
		arrays[Mesh.ARRAY_NORMAL] = normals
	var built: ArrayMesh = ArrayMesh.new()
	built.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material: Material = mesh.surface_get_material(TREELINE_CROWN_SURFACE)
	if material != null:
		built.surface_set_material(0, material)
	return built
func _ridge_surface_height(station: float, offset: float) -> float:
	var rings: int = RIDGE_OFFSETS.size()
	var lower: int = int(floor(station)) % APRON_STATIONS
	var upper: int = (lower + 1) % APRON_STATIONS
	var t: float = station - floor(station)
	var ua: float = float(lower) / float(APRON_STATIONS)
	var ub: float = float(upper) / float(APRON_STATIONS)
	var clamped: float = clampf(offset, RIDGE_OFFSETS[0], RIDGE_OFFSETS[rings - 1])
	var ring: int = 0
	for index: int in rings - 1:
		ring = index
		if clamped <= RIDGE_OFFSETS[index + 1]:
			break
	var inner: float = lerpf(_ridge_height(ua, ring), _ridge_height(ub, ring), t)
	if ring >= rings - 1:
		return inner
	var step: float = RIDGE_OFFSETS[ring + 1] - RIDGE_OFFSETS[ring]
	var outer: float = lerpf(_ridge_height(ua, ring + 1), _ridge_height(ub, ring + 1), t)
	return lerpf(inner, outer, (clamped - RIDGE_OFFSETS[ring]) / maxf(step, 0.0001))
func _seam_projection(point: Vector2, points: PackedVector2Array) -> Dictionary:
	var best_station: float = 0.0
	var best_distance: float = INF
	for station: int in points.size():
		var from: Vector2 = points[station]
		var span: Vector2 = points[(station + 1) % points.size()] - from
		var length_squared: float = span.length_squared()
		var t: float = 0.0
		if length_squared > 0.000001:
			t = clampf((point - from).dot(span) / length_squared, 0.0, 1.0)
		var distance: float = (from + span * t).distance_squared_to(point)
		if distance < best_distance:
			best_distance = distance
			best_station = float(station) + t
	return {"station": best_station, "offset": sqrt(best_distance)}
func _setup_road() -> void:
	var road: MeshInstance3D = get_node_or_null("Road") as MeshInstance3D
	if road == null:
		road = MeshInstance3D.new()
		road.name = "Road"
		add_child(road)
	var material: StandardMaterial3D = _vertex_colour_material(0.93)
	road.mesh = _road_surface_mesh()
	road.material_override = material
	var markings: MeshInstance3D = MeshInstance3D.new()
	markings.name = "RoadMarkings"
	markings.mesh = _road_markings_mesh()
	markings.material_override = material
	road.add_child(markings)
	var curb_material: StandardMaterial3D = BuildingKit.flat_material(Color(0.50, 0.48, 0.42))
	for side: float in [-1.0, 1.0]:
		var curb: MeshInstance3D = MeshInstance3D.new()
		curb.name = "RoadCurbEast" if side > 0.0 else "RoadCurbWest"
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(ROAD_CURB_WIDTH, ROAD_CURB_HEIGHT, ROAD_LENGTH)
		curb.mesh = box
		curb.material_override = curb_material
		curb.position = Vector3(
			side * (ROAD_HALF_WIDTH + ROAD_SHOULDER_WIDTH + ROAD_CURB_WIDTH * 0.5),
			ROAD_CURB_HEIGHT * 0.5,
			ROAD_CENTRE_Z
		)
		road.add_child(curb)


func _vertex_colour_material(roughness: float) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = roughness
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return material


func _road_surface_mesh() -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments: int = int(round(ROAD_LENGTH / 4.0))
	var step: float = ROAD_LENGTH / float(segments)
	var base: int = 0
	base = _add_road_strip(tool, -ROAD_HALF_WIDTH, ROAD_HALF_WIDTH, 5, segments, step, false, base)
	base = _add_road_strip(
		tool, ROAD_HALF_WIDTH, ROAD_HALF_WIDTH + ROAD_SHOULDER_WIDTH, 2, segments, step, true, base
	)
	_add_road_strip(
		tool, -ROAD_HALF_WIDTH - ROAD_SHOULDER_WIDTH, -ROAD_HALF_WIDTH,
		2, segments, step, true, base
	)
	return tool.commit()


func _add_road_strip(
	tool: SurfaceTool, x_from: float, x_to: float, columns: int,
	segments: int, z_step: float, concrete: bool, base: int
) -> int:
	for z_index: int in (segments + 1):
		var z: float = ROAD_Z_NORTH + float(z_index) * z_step
		for column: int in (columns + 1):
			var t: float = float(column) / float(columns)
			var x: float = lerpf(x_from, x_to, t)
			tool.set_color(_road_strip_colour(x, z, concrete))
			tool.set_normal(Vector3.UP)
			tool.add_vertex(Vector3(x, ROAD_SURFACE_Y, z))
	for z_index: int in segments:
		for column: int in columns:
			var i0: int = base + z_index * (columns + 1) + column
			var i1: int = i0 + (columns + 1)
			var i2: int = i0 + 1
			var i3: int = i1 + 1
			tool.add_index(i0)
			tool.add_index(i2)
			tool.add_index(i1)
			tool.add_index(i1)
			tool.add_index(i2)
			tool.add_index(i3)
	return base + (segments + 1) * (columns + 1)


func _road_strip_colour(x: float, z: float, concrete: bool) -> Color:
	if concrete:
		var joint: float = 0.5 + 0.5 * sin(z * 0.55 + x * 0.17)
		return CONCRETE.lerp(CONCRETE_LIGHT, 0.18 + joint * 0.22)
	var broad: float = 0.5 + 0.5 * sin(z * 0.043 + x * 0.31)
	var grain: float = 0.5 + 0.5 * sin(z * 0.37 - x * 0.83) * sin(z * 0.19 + x * 1.7)
	var tone: Color = ASPHALT_DARK.lerp(ASPHALT_MID, 0.35 + broad * 0.45)
	tone = tone.lerp(ASPHALT_LIGHT, grain * 0.16)
	# A slightly darker outer band reads as the repaired edge of a village road and makes the
	# concrete boundary crisper without needing an outline or a texture.
	if absf(x) > ROAD_HALF_WIDTH - 0.45:
		tone = tone.lerp(ASPHALT_DARK, 0.18)
	return tone


func _road_markings_mesh() -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var period: float = ROAD_DASH_LENGTH + ROAD_DASH_GAP
	var high_z: float = ROAD_Z_SOUTH - 4.0
	var low_limit: float = ROAD_Z_NORTH + 3.0
	var base: int = 0
	while high_z - ROAD_DASH_LENGTH > low_limit:
		var low_z: float = high_z - ROAD_DASH_LENGTH
		base = _add_flat_quad(
			tool, -ROAD_MARKING_WIDTH * 0.5, ROAD_MARKING_WIDTH * 0.5,
			low_z, high_z, ROAD_MARKING_Y, ROAD_PAINT, base
		)
		high_z -= period
	return tool.commit()


func _add_flat_quad(
	tool: SurfaceTool, x_from: float, x_to: float, low_z: float, high_z: float,
	y: float, colour: Color, base: int
) -> int:
	tool.set_color(colour)
	tool.set_normal(Vector3.UP)
	tool.add_vertex(Vector3(x_from, y, low_z))
	tool.add_vertex(Vector3(x_to, y, low_z))
	tool.add_vertex(Vector3(x_from, y, high_z))
	tool.add_vertex(Vector3(x_to, y, high_z))
	tool.add_index(base)
	tool.add_index(base + 1)
	tool.add_index(base + 2)
	tool.add_index(base + 2)
	tool.add_index(base + 1)
	tool.add_index(base + 3)
	return base + 4


func _setup_props() -> void:
	var props: Node3D = _node("Props")
	var kind_keys: Array = ModelLibrary.NATURE.keys()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	# Fixed seed so the review screenshots are reproducible.
	rng.seed = 20261015
	var placed: int = 0
	var attempts: int = 0
	while placed < SCATTER_COUNT and attempts < SCATTER_COUNT * 12:
		attempts += 1
		var x: float = rng.randf_range(-GROUND_HALF_X + 4.0, GROUND_HALF_X - 4.0)
		var z: float = rng.randf_range(GROUND_Z_NORTH + 4.0, GROUND_Z_SOUTH - 4.0)
		var candidate: Vector2 = Vector2(x, z)
		if absf(x) < ROAD_KEEP_CLEAR:
			continue
		if _in_site_clearing(candidate):
			continue
		var too_close: bool = candidate.distance_to(Vector2(0.0, PLAYER_SPAWN.z)) < 4.0
		if too_close:
			continue
		# Weight the scatter toward small ground cover; a field of 54 trees reads as a forest.
		var key: String = String(kind_keys[rng.randi_range(0, kind_keys.size() - 1)])
		if key.begins_with("tree") and rng.randf() > 0.35:
			key = GROUND_COVER_KEYS[rng.randi_range(0, GROUND_COVER_KEYS.size() - 1)]
		var packed: PackedScene = ModelLibrary.nature(key)
		if packed == null:
			continue
		var instance: Node3D = packed.instantiate() as Node3D
		if instance == null:
			continue
		instance.position = Vector3(x, 0.0, z)
		instance.rotation.y = rng.randf_range(0.0, TAU)
		instance.scale = Vector3.ONE * rng.randf_range(0.85, 1.35)
		props.add_child(instance)
		_add_solid_nature_collider(instance, key)
		placed += 1


func _setup_ground_details() -> void:
	var details: Node3D = _node("MeadowDetails")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = GROUND_DETAIL_SEED
	var occupied: Array[Vector2] = _existing_prop_points()
	var placed: int = 0
	for cluster: int in GROUND_DETAIL_CLUSTERS:
		placed = _try_ground_cluster(
			details, rng, occupied, placed, GROUND_DETAIL_MAIN_COUNT, false
		)
	for cluster: int in GROUND_DETAIL_ROADSIDE_CLUSTERS:
		placed = _try_ground_cluster(
			details, rng, occupied, placed,
			GROUND_DETAIL_MAIN_COUNT + GROUND_DETAIL_ROADSIDE_COUNT, true
		)


func _try_ground_cluster(
	details: Node3D, rng: RandomNumberGenerator, occupied: Array[Vector2],
	placed: int, limit: int, roadside: bool
) -> int:
	if placed >= limit:
		return placed
	var centre: Vector2
	if roadside:
		var side: float = -1.0 if rng.randf() < 0.5 else 1.0
		centre = Vector2(
			side * rng.randf_range(6.0, 8.4),
			rng.randf_range(GROUND_Z_NORTH + 4.0, GROUND_Z_SOUTH - 4.0)
		)
	else:
		centre = Vector2(
			rng.randf_range(-GROUND_HALF_X + 4.0, GROUND_HALF_X - 4.0),
			rng.randf_range(GROUND_Z_NORTH + 4.0, GROUND_Z_SOUTH - 4.0)
		)
	if not _ground_detail_allowed(centre, occupied, 1.8):
		return placed
	var members: int = rng.randi_range(2, 4)
	for member: int in members:
		if placed >= limit:
			break
		var angle: float = rng.randf_range(0.0, TAU)
		var max_radius: float = 1.5 if roadside else 1.8
		var radius: float = rng.randf_range(0.25, max_radius)
		var point: Vector2 = centre + Vector2(cos(angle), sin(angle)) * radius
		if not _ground_detail_allowed(point, occupied, 0.75):
			continue
		var key: String = _ground_detail_key(rng)
		if roadside and (key.begins_with("rock") or key.begins_with("pebble")
				or key == "flower_group"):
			var soft_keys: Array[String] = ["grass_short", "grass_tall", "clover"]
			key = soft_keys[rng.randi_range(0, soft_keys.size() - 1)]
		var packed: PackedScene = ModelLibrary.nature(key)
		if packed == null:
			continue
		var instance: Node3D = packed.instantiate() as Node3D
		if instance == null:
			continue
		instance.position = Vector3(point.x, 0.0, point.y)
		instance.rotation.y = rng.randf_range(0.0, TAU)
		instance.scale = Vector3.ONE * _ground_detail_scale(key, rng)
		details.add_child(instance)
		_add_solid_nature_collider(instance, key)
		occupied.append(point)
		placed += 1
	return placed


func _existing_prop_points() -> Array[Vector2]:
	var points: Array[Vector2] = []
	var props: Node3D = get_node_or_null("Props") as Node3D
	if props == null:
		return points
	for child: Node in props.get_children():
		if child is Node3D:
			var node: Node3D = child as Node3D
			points.append(Vector2(node.position.x, node.position.z))
	return points


func _ground_detail_allowed(point: Vector2, occupied: Array[Vector2], gap: float) -> bool:
	if absf(point.x) < GROUND_DETAIL_ROAD_MARGIN:
		return false
	if _in_site_clearing(point) or _in_farm_field_clearance(point):
		return false
	if point.distance_to(Vector2(0.0, PLAYER_SPAWN.z)) < 5.0:
		return false
	for used: Vector2 in occupied:
		if point.distance_to(used) < gap:
			return false
	return true


func _in_farm_field_clearance(point: Vector2) -> bool:
	var field_min: Vector2 = Vector2(SITE_FARM.x - 20.0, SITE_FARM.z + 4.0)
	var field_max: Vector2 = field_min + Vector2(18.0, 12.0)
	return (
		point.x > field_min.x - 1.5 and point.x < field_max.x + 1.5
		and point.y > field_min.y - 1.5 and point.y < field_max.y + 1.5
	)


func _ground_detail_key(rng: RandomNumberGenerator) -> String:
	var roll: float = rng.randf()
	if roll < 0.36:
		return "grass_short" if rng.randf() < 0.65 else "grass_tall"
	if roll < 0.55:
		return "clover"
	if roll < 0.70:
		return "flower_group"
	if roll < 0.80:
		return "fern" if rng.randf() < 0.5 else "plant"
	if roll < 0.91:
		return "pebble_round_1"
	return "rock_medium_1" if rng.randf() < 0.5 else "rock_medium_2"


func _ground_detail_scale(key: String, rng: RandomNumberGenerator) -> float:
	if key.begins_with("rock") or key.begins_with("pebble"):
		return rng.randf_range(0.55, 0.85)
	if key == "flower_group":
		return rng.randf_range(0.70, 1.05)
	if key == "fern" or key == "plant":
		return rng.randf_range(0.65, 0.95)
	if key == "clover":
		return rng.randf_range(0.60, 1.00)
	return rng.randf_range(0.70, 1.15)


func _add_solid_nature_collider(instance: Node3D, key: String) -> void:
	if instance == null or instance.has_meta("nature_collider_path"):
		return
	if NATURE_TREE_TRUNKS.has(key):
		_add_tree_trunk_collider(instance, key)
	elif NATURE_ROCK_KEYS.has(key):
		_add_rock_collider(instance, key)
	_nudge_solid_nature_clear_of_road(instance)


func _nudge_solid_nature_clear_of_road(instance: Node3D) -> void:
	if instance == null or not instance.has_meta("nature_collider_path"):
		return
	var collider_path: Variant = instance.get_meta("nature_collider_path", null)
	if not (collider_path is NodePath):
		return
	var collider: CollisionShape3D = get_node_or_null(collider_path as NodePath) as CollisionShape3D
	if collider == null:
		return
	var box: AABB = _nature_collider_aabb(collider)
	if box.size == Vector3.ZERO:
		return
	# Only shapes that can stop a standing learner matter. A trunk below knee height or a rock
	# already above head height does not obstruct the road.
	if box.end.y < 0.10 or box.position.y > 1.80:
		return
	if box.end.z < ROAD_Z_NORTH or box.position.z > ROAD_Z_SOUTH:
		return
	var limit: float = ROAD_HALF_WIDTH + NATURE_ROAD_CLEARANCE
	if box.position.x >= limit or box.end.x <= -limit:
		return
	var side: float = 1.0 if instance.global_position.x >= 0.0 else -1.0
	var target: float = side * limit
	var shift: float = (target - box.position.x) if side > 0.0 else (target - box.end.x)
	if absf(shift) < 0.001:
		return
	instance.global_position = instance.global_position + Vector3(shift, 0.0, 0.0)
	collider.global_position = collider.global_position + Vector3(shift, 0.0, 0.0)
	instance.set_meta("nature_road_shift", shift)
	collider.set_meta("nature_road_shift", shift)


func _nature_collider_aabb(collider: CollisionShape3D) -> AABB:
	var local: AABB = AABB()
	if collider.shape is CapsuleShape3D:
		var capsule: CapsuleShape3D = collider.shape as CapsuleShape3D
		local = AABB(
			Vector3(-capsule.radius, -capsule.height * 0.5, -capsule.radius),
			Vector3(capsule.radius * 2.0, capsule.height, capsule.radius * 2.0)
		)
	elif collider.shape is BoxShape3D:
		var box: BoxShape3D = collider.shape as BoxShape3D
		local = AABB(-box.size * 0.5, box.size)
	elif collider.shape is CylinderShape3D:
		var cylinder: CylinderShape3D = collider.shape as CylinderShape3D
		local = AABB(
			Vector3(-cylinder.radius, -cylinder.height * 0.5, -cylinder.radius),
			Vector3(cylinder.radius * 2.0, cylinder.height, cylinder.radius * 2.0)
		)
	elif collider.shape is SphereShape3D:
		var sphere: SphereShape3D = collider.shape as SphereShape3D
		local = AABB(Vector3.ONE * -sphere.radius, Vector3.ONE * sphere.radius * 2.0)
	return collider.global_transform * local


func _add_tree_trunk_collider(instance: Node3D, key: String) -> void:
	var spec: Dictionary = NATURE_TREE_TRUNKS[key] as Dictionary
	var scale: Vector3 = instance.global_transform.basis.get_scale()
	var uniform: float = minf(scale.x, minf(scale.y, scale.z))
	if uniform <= 0.0001:
		push_warning("VillageWorld: %s has a degenerate scale; no trunk collider was added." % key)
		return
	var radius: float = float(spec.get("radius", 0.5)) * uniform
	var height: float = maxf(float(spec.get("height", 2.0)) * uniform, radius * 2.0)
	var local_offset: Vector3 = spec.get("offset", Vector3.ZERO) as Vector3
	# The basis carries the tree's yaw and scale, so a leaning tree's offset lands on its own wood.
	var offset: Vector3 = instance.global_transform.basis * local_offset
	var centre: Vector3 = instance.global_position + offset + Vector3(0.0, height * 0.5, 0.0)
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = radius
	capsule.height = height
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = capsule
	collider.transform = Transform3D(Basis(), centre)
	_attach_nature_collider(instance, key, "tree_trunk", collider)


func _add_rock_collider(instance: Node3D, key: String) -> void:
	if not _nature_bounds_cache.has(key):
		var packed: PackedScene = ModelLibrary.nature(key)
		if packed == null:
			push_warning("VillageWorld: %s is missing; no rock collider was added." % key)
			return
		_nature_bounds_cache[key] = ModelLibrary.bounds_of(packed)
	var bounds: AABB = _nature_bounds_cache[key] as AABB
	if bounds.size == Vector3.ZERO:
		push_warning("VillageWorld: %s has no measurable bounds; no rock collider was added." % key)
		return
	var scale: Vector3 = instance.global_transform.basis.get_scale()
	var size: Vector3 = Vector3(
		bounds.size.x * absf(scale.x),
		bounds.size.y * absf(scale.y),
		bounds.size.z * absf(scale.z)
	)
	if size.x <= 0.0001 or size.y <= 0.0001 or size.z <= 0.0001:
		push_warning("VillageWorld: %s has a degenerate scale; no rock collider was added." % key)
		return
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = box
	# The rock's own local AABB centre, transformed into the world; the yaw keeps the box aligned
	# with the visible stone instead of with the world axes.
	collider.transform = Transform3D(
		Basis(Vector3.UP, instance.global_rotation.y),
		instance.global_transform * bounds.get_center()
	)
	_attach_nature_collider(instance, key, "rock", collider)


func _attach_nature_collider(
	instance: Node3D, key: String, kind: String, collider: CollisionShape3D
) -> void:
	var body: StaticBody3D = _nature_body()
	_nature_collider_count += 1
	collider.name = "NatureShape%03d" % _nature_collider_count
	body.add_child(collider)
	# Meta on the instance is the duplicate guard and the test/verifier link back to the shape.
	instance.set_meta("nature_key", key)
	instance.set_meta("nature_collider_kind", kind)
	instance.set_meta("nature_collider_path", collider.get_path())
	collider.set_meta("nature_key", key)
	collider.set_meta("nature_kind", kind)
	collider.set_meta("source_path", instance.get_path())


func _nature_body() -> StaticBody3D:
	if _nature_collision != null and is_instance_valid(_nature_collision):
		return _nature_collision
	_nature_collision = StaticBody3D.new()
	_nature_collision.name = "NatureCollision"
	_nature_collision.collision_layer = 1
	_nature_collision.collision_mask = 1
	add_child(_nature_collision)
	return _nature_collision


## Meadow tufts are deterministic (fixed seed, fixed prop layout), so the MultiMesh and the
## placement list are generated once and reused. The list is still copied onto the root as
## metadata because verification tools read it per instance.
static var _grass_batch_cache: MultiMesh = null
static var _grass_transforms_cache: Array[Transform3D] = []


func _setup_meadow_grass() -> void:
	var root: Node3D = _node("MeadowGrass")
	if _grass_batch_cache != null:
		var cached: MultiMeshInstance3D = MultiMeshInstance3D.new()
		cached.name = "GrassTufts"
		cached.multimesh = _grass_batch_cache
		cached.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cached.custom_aabb = _grass_batch_cache.custom_aabb
		root.add_child(cached)
		root.set_meta("instance_transforms", _grass_transforms_cache.duplicate())
		return
	var packed: PackedScene = ModelLibrary.nature("grass_short")
	if packed == null:
		push_warning("VillageWorld: grass_short is missing; the meadow layer is skipped.")
		return
	var template: Node3D = packed.instantiate() as Node3D
	if template == null:
		push_warning("VillageWorld: grass_short did not instantiate; the meadow layer is skipped.")
		return
	var grass_instance: MeshInstance3D = _first_mesh_child(template)
	if grass_instance == null or grass_instance.mesh == null:
		template.free()
		push_warning("VillageWorld: grass_short has no mesh; the meadow layer is skipped.")
		return
	var grass_mesh: Mesh = grass_instance.mesh
	template.free()

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = MEADOW_GRASS_SEED
	var occupied: Array[Vector2] = _meadow_grass_occupied_points()
	var transforms: Array[Transform3D] = []
	var placed: int = 0
	var attempts: int = 0
	while placed < MEADOW_GRASS_MAX_INSTANCES and attempts < MEADOW_GRASS_CLUSTERS * 8:
		attempts += 1
		var centre: Vector2 = _meadow_grass_cluster_centre(rng)
		if not _meadow_grass_allowed(centre, occupied, 2.0):
			continue
		var members: int = rng.randi_range(3, 6)
		for member: int in members:
			if placed >= MEADOW_GRASS_MAX_INSTANCES:
				break
			var angle: float = rng.randf_range(0.0, TAU)
			var radius: float = rng.randf_range(0.30, 1.25)
			var point: Vector2 = centre + Vector2(cos(angle), sin(angle)) * radius
			if not _meadow_grass_allowed(point, occupied, 0.55):
				continue
			var size: float = rng.randf_range(0.55, 0.90)
			var width: float = size * rng.randf_range(0.84, 1.10)
			var height: float = size * rng.randf_range(0.90, 1.15)
			var basis: Basis = Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(
				Vector3(width, height, width)
			)
			transforms.append(Transform3D(basis, Vector3(point.x, 0.0, point.y)))
			occupied.append(point)
			placed += 1

	if transforms.is_empty():
		push_warning("VillageWorld: no clear meadow-grass positions; the layer is skipped.")
		return
	var batch: MultiMesh = MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = grass_mesh
	batch.instance_count = transforms.size()
	var box: AABB = grass_mesh.get_aabb()
	var union: AABB = AABB()
	for index: int in transforms.size():
		batch.set_instance_transform(index, transforms[index])
		var instance_box: AABB = transforms[index] * box
		union = instance_box if index == 0 else union.merge(instance_box)
	# Both boxes are hand-set: the batch never moves, so neither the MultiMesh nor the node should
	# recompute 500 transforms, and the verifier measures the same box the culler uses.
	batch.custom_aabb = union
	var tufts: MultiMeshInstance3D = MultiMeshInstance3D.new()
	tufts.name = "GrassTufts"
	tufts.multimesh = batch
	tufts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tufts.custom_aabb = union
	root.add_child(tufts)
	root.set_meta("instance_transforms", transforms)
	_grass_batch_cache = batch
	_grass_transforms_cache = transforms


func meadow_grass_instances() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var root: Node = get_node_or_null("MeadowGrass")
	if root == null or not root.has_meta("instance_transforms"):
		return out
	var placed: Array = root.get_meta("instance_transforms") as Array
	for value: Variant in placed:
		out.append(value as Transform3D)
	return out


func _first_mesh_child(node: Node) -> MeshInstance3D:
	var mesh_instance: MeshInstance3D = node as MeshInstance3D
	if mesh_instance != null and mesh_instance.mesh != null:
		return mesh_instance
	for child: Node in node.get_children():
		var found: MeshInstance3D = _first_mesh_child(child)
		if found != null:
			return found
	return null


func _meadow_grass_cluster_centre(rng: RandomNumberGenerator) -> Vector2:
	var side: float = -1.0 if rng.randf() < 0.5 else 1.0
	var z: float = rng.randf_range(GROUND_Z_NORTH + 3.0, GROUND_Z_SOUTH - 3.0)
	if rng.randf() < 0.68:
		return Vector2(side * rng.randf_range(MEADOW_GRASS_ROAD_MARGIN + 0.20, 12.0), z)
	return Vector2(side * rng.randf_range(9.0, GROUND_HALF_X - 3.0), z)


func _meadow_grass_occupied_points() -> Array[Vector2]:
	var points: Array[Vector2] = _existing_prop_points()
	var details: Node3D = get_node_or_null("MeadowDetails") as Node3D
	if details == null:
		return points
	for child: Node in details.get_children():
		if child is Node3D:
			var node: Node3D = child as Node3D
			points.append(Vector2(node.position.x, node.position.z))
	return points


func _meadow_grass_allowed(point: Vector2, occupied: Array[Vector2], gap: float) -> bool:
	if point.x < -GROUND_HALF_X + 2.0 or point.x > GROUND_HALF_X - 2.0 \
			or point.y < GROUND_Z_NORTH + 2.0 or point.y > GROUND_Z_SOUTH - 2.0:
		return false
	if point.y > ROAD_Z_NORTH - 1.0 and point.y < ROAD_Z_SOUTH + 1.0 \
			and absf(point.x) < MEADOW_GRASS_ROAD_MARGIN:
		return false
	if _in_site_clearing(point) or _in_farm_field_clearance(point):
		return false
	if point.distance_to(Vector2(0.0, PLAYER_SPAWN.z)) < MEADOW_GRASS_SPAWN_CLEAR:
		return false
	for spec: Dictionary in LOCATION_MARKERS:
		var anchor: Vector3 = spec.get("anchor", Vector3.ZERO) as Vector3
		if point.distance_to(Vector2(anchor.x, anchor.z)) < MEADOW_GRASS_MARKER_CLEAR:
			return false
	for used: Vector2 in occupied:
		if point.distance_to(used) < gap:
			return false
	return true


func _setup_cottage() -> void:
	var root: Node3D = _node("Cottage")
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "CottageBody"
	root.add_child(body)
	# Floor: four 2 x 2 m tiles centred on the half-grid form the 4 x 4 m footprint.
	for cell: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		_place_wall_or_floor(root, body, "floor_wood_light", COTTAGE + Vector3(cell.x, 0.0, cell.y), 0.0)
	# A small porch outside the door, so the threshold does not read as a hole in the grass.
	_place_wall_or_floor(root, body, "floor_wood_dark", COTTAGE + DOOR_CELL + Vector3(0.0, 0.0, 2.0), 0.0)
	_place_wall_or_floor(root, body, "floor_wood_dark", COTTAGE + DOOR_CELL + Vector3(0.0, 0.0, 4.0), 0.0)
	BuildingKit.window_unit(
		root, body, COTTAGE + Vector3(-1.0, 0.0, -2.0), 0.0,
		WINDOW_HOLE_BASE_Y, WINDOW_HOLE_CENTRE_Y
	)
	_place_wall_or_floor(root, body, "wall_straight", COTTAGE + Vector3(1.0, 0.0, -2.0), 0.0)
	# The door wall is the only one with a real hole in it, so it gets a cut-out collider.
	BuildingKit.doorway_colliders(
		body, _place_piece(root, "wall_door", COTTAGE + DOOR_CELL, PI),
		DOOR_OPENING_HALF_WIDTH, DOOR_OPENING_HEIGHT
	)
	_place_wall_or_floor(root, body, "wall_straight_base", COTTAGE + Vector3(1.0, 0.0, 2.0), PI)
	_place_wall_or_floor(root, body, "wall_woodgrid", COTTAGE + Vector3(-2.0, 0.0, -1.0), PI * 0.5)
	_place_wall_or_floor(root, body, "wall_straight", COTTAGE + Vector3(-2.0, 0.0, 1.0), PI * 0.5)
	_place_wall_or_floor(root, body, "wall_straight", COTTAGE + Vector3(2.0, 0.0, -1.0), -PI * 0.5)
	BuildingKit.window_unit(
		root, body, COTTAGE + Vector3(2.0, 0.0, 1.0), -PI * 0.5,
		WINDOW_HOLE_BASE_Y, WINDOW_HOLE_CENTRE_Y
	)
	# Corner pilasters.
	for corner: Vector2 in [Vector2(-2, -2), Vector2(2, -2), Vector2(-2, 2), Vector2(2, 2)]:
		_place_centred(root, "corner_wood", COTTAGE + Vector3(corner.x, 1.5, corner.y), 0.0)
	# Roof.
	_place_centred(root, "roof_tiles_4x4", COTTAGE + Vector3(0.0, WALL_HEIGHT + 1.11, 0.0), 0.0)
	BuildingKit.gable_infill(
		root, "GableSouth", Vector3(COTTAGE.x, GABLE_BASE_Y, COTTAGE.z + 2.0), 0.0,
		GABLE_HALF_WIDTH, GABLE_BASE_Y, GABLE_APEX_Y, PLASTER_TEXTURE
	)
	BuildingKit.gable_infill(
		root, "GableNorth", Vector3(COTTAGE.x, GABLE_BASE_Y, COTTAGE.z - 2.0), PI,
		GABLE_HALF_WIDTH, GABLE_BASE_Y, GABLE_APEX_Y, PLASTER_TEXTURE
	)
	BuildingKit.gable_trim(
		root, "GableSouth", Vector3(COTTAGE.x, GABLE_BASE_Y, COTTAGE.z + 2.0), 0.0,
		GABLE_HALF_WIDTH, GABLE_BASE_Y, GABLE_APEX_Y, 0.16, 0.10
	)
	BuildingKit.gable_trim(
		root, "GableNorth", Vector3(COTTAGE.x, GABLE_BASE_Y, COTTAGE.z - 2.0), PI,
		GABLE_HALF_WIDTH, GABLE_BASE_Y, GABLE_APEX_Y, 0.16, 0.10
	)
	BuildingKit.loft_window(
		root,
		Vector3(COTTAGE.x, GABLE_BASE_Y + (GABLE_APEX_Y - GABLE_BASE_Y) * 0.42, COTTAGE.z + 2.0),
		0.0, 0.50, 0.58
	)
	# Door, frame and the open door leaf.
	var south_face: float = COTTAGE.z + 2.0 + WALL_OUTER
	var north_face: float = COTTAGE.z - 2.0 - WALL_OUTER
	_place_centred(root, "door_frame", Vector3(COTTAGE.x + DOOR_CELL.x, 1.16, south_face - 0.10), PI)
	_place_centred(
		root, "door_flat",
		Vector3(
			COTTAGE.x + DOOR_CELL.x + DOOR_OPENING_HALF_WIDTH,
			1.09, south_face + 0.55
		),
		PI * 1.5
	)
	_place_centred(root, "window_shutters", Vector3(COTTAGE.x - 1.0, 1.80, north_face - 0.30), PI)
	_place_centred(root, "prop_vine", Vector3(COTTAGE.x + 1.0, 1.6, north_face - 0.11), PI)
	_place_centred(root, "prop_chimney", COTTAGE + Vector3(1.5, 3.4, 0.6), 0.0)
	# Plinth: a foundation course under the three walls the porch does not cover, with a gap at the
	# door axis so the learner can still step through.
	var plinth_half: float = 2.161
	BuildingKit.plinth_ring(
		root, body, COTTAGE, plinth_half, plinth_half, 0.14, 0.55,
		DOOR_CELL.x, 1.1
	)
	# Interior light, so the house reads as lit from outside and is never a black box.
	BuildingKit.interior_light(root, COTTAGE + Vector3(0.0, 2.3, 0.0), 7.0, 6.5)
	# Yard: one front fence line with a gate on the porch axis, plus the props that make the
	# place read as lived in. The old slots were rotated 90 degrees, so each panel stood
	# north-south as an isolated spur and three of them cut across the porch. The line is now
	# parallel to the front, 1 m south of the porch, and the gate is exactly the door width.
	# The panels carry collision, so the yard is real geometry rather than a backdrop.
	var cottage_gate_x: float = COTTAGE.x + DOOR_CELL.x
	_fence_run_x(
		root, body,
		COTTAGE.x - COTTAGE_FENCE_HALF_WIDTH,
		COTTAGE.x + COTTAGE_FENCE_HALF_WIDTH,
		COTTAGE.z + COTTAGE_FENCE_Z_OFFSET,
		[Vector2(
			cottage_gate_x - COTTAGE_FENCE_GATE_WIDTH * 0.5,
			cottage_gate_x + COTTAGE_FENCE_GATE_WIDTH * 0.5
		)]
	)
	_place_centred(root, "prop_wagon", COTTAGE + Vector3(-4.6, 0.8, 2.4), 0.6, body)
	_place_centred(root, "prop_crate", COTTAGE + Vector3(2.6, 0.55, 3.4), 0.3, body)
	_place_centred(root, "prop_crate", COTTAGE + Vector3(3.5, 0.55, 2.6), 1.1, body)
	_place_centred(root, "prop_brick", COTTAGE + Vector3(3.4, 0.11, -1.6), 0.4, body)
func _place_wall_or_floor(parent: Node3D, body: StaticBody3D, key: String, position: Vector3, yaw: float) -> Node3D:
	return BuildingKit.place_wall_or_floor(parent, body, key, position, yaw)
func _place_centred(parent: Node3D, key: String, centre: Vector3, yaw: float, body: StaticBody3D = null) -> Node3D:
	return BuildingKit.place_centred(parent, key, centre, yaw, body)
func _place_piece(parent: Node3D, key: String, position: Vector3, yaw: float) -> Node3D:
	return BuildingKit.place_piece(parent, key, position, yaw)
## One fence panel stretched to the exact socket-to-socket span it has to cover. Stretching
## the imported module instead of spacing unscaled copies is what lets a run turn a corner or
## finish at a gate post without a visible gap or a second panel overlapping the first.
func _place_fence_panel(
	parent: Node3D, body: StaticBody3D, centre: Vector3, yaw: float, length: float
) -> void:
	var instance: Node3D = _place_centred(parent, "prop_fence", centre, yaw)
	if instance == null:
		return
	var bounds: AABB = ModelLibrary.bounds_of(ModelLibrary.piece_any("prop_fence"))
	if bounds.size.x > 0.001:
		instance.scale = Vector3(length / bounds.size.x, 1.0, 1.0)
	if body != null:
		# Added after the scale is set: box_collider copies the instance transform into the
		# collision shape's transform, so the stretched panel and its collision stay identical.
		BuildingKit.box_collider(body, instance, bounds)
## A fence run parallel to world x, with optional gate intervals measured in x.
func _fence_run_x(
	parent: Node3D, body: StaticBody3D, from_x: float, to_x: float, z: float,
	gaps: Array[Vector2] = []
) -> void:
	for span: Vector2 in _fence_spans(from_x, to_x, gaps):
		var length: float = span.y - span.x
		var panels: int = maxi(1, int(round(length / FENCE_MODULE_LENGTH)))
		var panel_length: float = length / float(panels)
		for index: int in panels:
			var x: float = span.x + (float(index) + 0.5) * panel_length
			_place_fence_panel(parent, body, Vector3(x, FENCE_CENTRE_Y, z), 0.0, panel_length)
## A fence run parallel to world z, with optional gate intervals measured in z.
func _fence_run_z(
	parent: Node3D, body: StaticBody3D, from_z: float, to_z: float, x: float,
	gaps: Array[Vector2] = []
) -> void:
	for span: Vector2 in _fence_spans(from_z, to_z, gaps):
		var length: float = span.y - span.x
		var panels: int = maxi(1, int(round(length / FENCE_MODULE_LENGTH)))
		var panel_length: float = length / float(panels)
		for index: int in panels:
			var z: float = span.x + (float(index) + 0.5) * panel_length
			_place_fence_panel(parent, body, Vector3(x, FENCE_CENTRE_Y, z), PI * 0.5, panel_length)
## Splits a fence run around gate intervals. The result is in ascending order, so callers can
## run it in either direction; overlapping or out-of-range gaps are clipped rather than trusted.
func _fence_spans(from_value: float, to_value: float, gaps: Array[Vector2]) -> Array[Vector2]:
	var start: float = minf(from_value, to_value)
	var end: float = maxf(from_value, to_value)
	var cuts: Array[Vector2] = []
	for gap: Vector2 in gaps:
		var cut_start: float = maxf(start, minf(gap.x, gap.y))
		var cut_end: float = minf(end, maxf(gap.x, gap.y))
		if cut_end - cut_start > 0.001:
			cuts.append(Vector2(cut_start, cut_end))
	cuts.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var spans: Array[Vector2] = []
	var cursor: float = start
	for cut: Vector2 in cuts:
		if cut.x - cursor > 0.001:
			spans.append(Vector2(cursor, cut.x))
		cursor = maxf(cursor, cut.y)
	if end - cursor > 0.001:
		spans.append(Vector2(cursor, end))
	return spans
func _add_box_collider(body: StaticBody3D, instance: Node3D, bounds: AABB) -> void:
	BuildingKit.box_collider(body, instance, bounds)
func _wall_head_band(
	parent: Node3D, node_name: String, centre: Vector3,
	half_x: float, half_z: float, head_y: float
) -> void:
	var height: float = head_y - WALL_COURSE_TOP
	if height <= 0.001:
		return
	var material: StandardMaterial3D = BuildingKit.material_for_texture(
		"wall_straight", PLASTER_TEXTURE
	)
	if material == null:
		material = BuildingKit.flat_material(Color(0.685, 0.620, 0.498))
	var mid_y: float = (WALL_COURSE_TOP + head_y) * 0.5
	var thickness: float = 0.406
	var offset: float = 0.111
	# The long bands run to the side bands' outer faces so the four meet at the corners.
	var long_span: float = half_x * 2.0 + (thickness - 0.092) * 2.0
	var side_span: float = half_z * 2.0 + (thickness - 0.092) * 2.0
	var long_material: StandardMaterial3D = material
	long_material.uv1_scale = Vector3(long_span / 2.0, height / WALL_COURSE_TOP, 1.0)
	var side_material: StandardMaterial3D = material.duplicate() as StandardMaterial3D
	side_material.uv1_scale = Vector3(side_span / 2.0, height / WALL_COURSE_TOP, 1.0)
	BuildingKit._box(parent, "%sNorth" % node_name,
		centre + Vector3(0.0, mid_y, -half_z - offset),
		Vector3(long_span, height, thickness), long_material)
	BuildingKit._box(parent, "%sSouth" % node_name,
		centre + Vector3(0.0, mid_y, half_z + offset),
		Vector3(long_span, height, thickness), long_material)
	BuildingKit._box(parent, "%sEast" % node_name,
		centre + Vector3(half_x + offset, mid_y, 0.0),
		Vector3(thickness, height, side_span), side_material)
	BuildingKit._box(parent, "%sWest" % node_name,
		centre + Vector3(-half_x - offset, mid_y, 0.0),
		Vector3(thickness, height, side_span), side_material)
func _setup_store() -> void:
	var root: Node3D = _node("Store")
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "StoreBody"
	root.add_child(body)
	var wide: float = float(STORE_TILES.x) * 2.0
	var deep: float = float(STORE_TILES.y) * 2.0
	var north_face: float = STORE.z - deep * 0.5 - WALL_OUTER
	var south_face: float = STORE.z + deep * 0.5 + WALL_OUTER
	var west_face: float = STORE.x - wide * 0.5 - WALL_OUTER
	# Floor: six 2 x 2 m tiles, two across by three deep.
	for cell_x: int in STORE_TILES.x:
		for cell_z: int in STORE_TILES.y:
			_place_wall_or_floor(
				root, body, "floor_wood_light",
				STORE + Vector3(cell_x * 2.0 - 1.0, 0.0, cell_z * 2.0 - 1.0), 0.0
			)
	var wall_x: Array = [-1.0, 1.0]
	for offset_x: float in wall_x:
		_place_wall_or_floor(root, body, "wall_straight", STORE + Vector3(offset_x, 0.0, -deep * 0.5), 0.0)
		_place_wall_or_floor(root, body, "wall_straight_base", STORE + Vector3(offset_x, 0.0, deep * 0.5), PI)
	for offset_z: float in [-deep * 0.5 + 1.0, 0.0, deep * 0.5 - 1.0]:
		var is_front: bool = absf(offset_z) < 0.01
		var key: String = "wall_door" if is_front else "wall_window"
		var wall: Node3D = _place_piece(
			root, key, STORE + Vector3(-wide * 0.5, 0.0, offset_z), PI * 0.5
		)
		if is_front:
			# Same measured aperture as the cottage's door wall, because it is the same mesh:
			# Wall_Plaster_Door_Flat is a genuinely open doorway in every building.
			BuildingKit.doorway_colliders(body, wall, DOOR_OPENING_HALF_WIDTH, DOOR_OPENING_HEIGHT)
		else:
			BuildingKit.box_collider(body, wall, ModelLibrary.bounds_of(ModelLibrary.village(key)))
	for offset_z: float in [-deep * 0.5 + 1.0, 0.0, deep * 0.5 - 1.0]:
		_place_wall_or_floor(
			root, body, "wall_straight", STORE + Vector3(wide * 0.5, 0.0, offset_z), -PI * 0.5
		)
	# Corner pilasters, one per corner.
	for corner_x: float in [-wide * 0.5, wide * 0.5]:
		for corner_z: float in [-deep * 0.5, deep * 0.5]:
			_place_centred(
				root, "corner_wood",
				STORE + Vector3(corner_x, 1.5, corner_z), 0.0
			)
	_place_centred(root, STORE_ROOF_KEY, STORE + Vector3(0.0, WALL_HEIGHT + STORE_ROOF_CENTRE_Y, 0.0), 0.0)
	# Both gable ends. The ridge runs along local Z, so the gable walls face north and south.
	BuildingKit.gable_infill(
		root, "StoreGableNorth", Vector3(STORE.x, GABLE_BASE_Y, STORE.z - deep * 0.5), 0.0,
		GABLE_HALF_WIDTH, GABLE_BASE_Y, GABLE_APEX_Y, PLASTER_TEXTURE
	)
	BuildingKit.gable_infill(
		root, "StoreGableSouth", Vector3(STORE.x, GABLE_BASE_Y, STORE.z + deep * 0.5), PI,
		GABLE_HALF_WIDTH, GABLE_BASE_Y, GABLE_APEX_Y, PLASTER_TEXTURE
	)
	_place_centred(root, "door_frame", Vector3(west_face + 0.10, 1.16, STORE.z), PI * 0.5)
	_place_centred(
		root, "door_flat",
		Vector3(west_face - 0.55, 1.09, STORE.z + DOOR_OPENING_HALF_WIDTH),
		0.0
	)
	# Closed shutters above the two shop windows: the cottage shows the open variant, so the two
	# buildings together cover both shutters states without a second material hack.
	for offset_z: float in [-deep * 0.5 + 1.0, deep * 0.5 - 1.0]:
		_place_centred(root, "shutters_closed", Vector3(STORE.x - wide * 0.5, 1.80, offset_z), PI * 0.5)
	_place_centred(root, "prop_vine", Vector3(STORE.x + wide * 0.5, 1.6, STORE.z), -PI * 0.5)
	_place_centred(root, "prop_vine", Vector3(STORE.x - wide * 0.5, 1.6, STORE.z + deep * 0.5 + 1.0), PI * 0.5)
	var dark_wood: StandardMaterial3D = BuildingKit.flat_material(Color(0.30, 0.18, 0.09))
	var tan_wood: StandardMaterial3D = BuildingKit.flat_material(Color(0.66, 0.47, 0.26))
	_build_shop_sign(root, Vector3(STORE.x - wide * 0.5, 2.62, STORE.z), -PI * 0.5, dark_wood, tan_wood)
	for cell_x: int in STORE_APRON_TILES.x:
		for cell_z: int in STORE_APRON_TILES.y:
			var tile_x: float = -wide * 0.5 - 2.0 - float(cell_x) * 2.0
			var tile_z: float = -deep * 0.5 + 1.0 + float(cell_z) * 2.0
			_place_piece(root, "floor_brick", STORE + Vector3(tile_x, 0.02, tile_z), 0.0)
	var counter: Node3D = _build_produce_counter(
		root, STORE + Vector3(-wide * 0.5 - 2.6, 0.0, deep * 0.5 - 1.2), dark_wood, tan_wood
	)
	BuildingKit.box_collider(body, counter, ModelLibrary.bounds_of(ModelLibrary.piece_any("prop_crate")))
	_place_centred(root, "prop_crate", STORE + Vector3(-wide * 0.5 - 2.9, 0.9, deep * 0.5 - 1.4), 0.2, body)
	_place_centred(root, "prop_crate", STORE + Vector3(-wide * 0.5 - 2.3, 0.9, deep * 0.5 - 1.0), -0.4, body)
	_place_centred(root, "prop_brick", STORE + Vector3(-wide * 0.5 - 2.7, 0.9, deep * 0.5 - 0.7), 0.9, body)
	_place_centred(root, "prop_brick", STORE + Vector3(-wide * 0.5 - 2.3, 0.9, deep * 0.5 - 1.6), -0.3, body)
	_place_centred(root, "mushroom", STORE + Vector3(-wide * 0.5 - 2.55, 0.9, deep * 0.5 - 1.5), 0.7, body)
	_place_centred(root, "flower_group", STORE + Vector3(-wide * 0.5 - 2.4, 0.9, deep * 0.5 - 0.9), -0.2, body)
	# Fence lines running along the two long sides of the apron, leaving the west approach clear.
	# They carry collision: without it the yard is a backdrop the learner walks through.
	for side: float in [-1.0, 1.0]:
		for step: int in 2:
			var fence_x: float = -wide * 0.5 - 2.0 - float(step) * 2.064
			_place_centred(
				root, "prop_fence",
				STORE + Vector3(fence_x, FENCE_CENTRE_Y, side * (deep * 0.5 + 1.04)), 0.0, body
			)
	var store_half_x: float = wide * 0.5 + 0.0 + 0.161
	var store_half_z: float = deep * 0.5 + 0.161
	BuildingKit.plinth_ring(
		root, body, STORE, store_half_x, store_half_z, 0.14, 0.55,
		0.0, 1.1,
		null, BuildingKit.PLINTH_GAP_WEST
	)
	BuildingKit.gable_trim(
		root, "StoreGableNorth",
		Vector3(STORE.x, GABLE_BASE_Y, STORE.z - deep * 0.5), 0.0,
		GABLE_HALF_WIDTH, GABLE_BASE_Y, GABLE_APEX_Y, 0.16, 0.10
	)
	BuildingKit.gable_trim(
		root, "StoreGableSouth",
		Vector3(STORE.x, GABLE_BASE_Y, STORE.z + deep * 0.5), PI,
		GABLE_HALF_WIDTH, GABLE_BASE_Y, GABLE_APEX_Y, 0.16, 0.10
	)
	BuildingKit.interior_light(root, STORE + Vector3(0.0, 2.3, 0.0), 6.0, 7.5)

## The Farm location: a farmstead with crop rows, fencing, and a small barn, west of the street
## one stop past the Sari-Sari Store.
func _setup_farm() -> void:
	var root: Node3D = _node("Farm")
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "FarmBody"
	root.add_child(body)
	
	var FARM_CENTER: Vector3 = SITE_FARM
	var FARM_TILES_X: int = 6
	var FARM_TILES_Z: int = 4
	var FARM_WALL_HEIGHT: float = 3.0
	
	# Ground: farm tiles (dirt/crop rows)
	for cell_x: int in 6:
		for cell_z: int in 4:
			_place_wall_or_floor(
				root, body, "floor_brick",
				FARM_CENTER + Vector3(cell_x * 2.0 - 5.0, 0.02, cell_z * 2.0 - 3.0), 0.0
			)
	
	# Small barn/shed (2x2 tiles) at the north end of the farm
	var BARN_CENTER: Vector3 = FARM_CENTER + Vector3(0.0, 0.0, -3.0)
	# Barn floor
	for cell_x: int in 2:
		for cell_z: int in 2:
			_place_wall_or_floor(
				root, body, "floor_wood_light",
				BARN_CENTER + Vector3(cell_x * 2.0 - 1.0, 0.0, cell_z * 2.0 - 1.0), 0.0
			)
	const BARN_DOOR_CELL_X: float = -1.0
	for i: int in 2:
		_place_wall_or_floor(root, body, "wall_straight", 
			BARN_CENTER + Vector3(i * 2.0 - 1.0, 0.0, -2.0), 0.0)
	# South wall (with door). The door stands on `BARN_DOOR_CELL_X`, the window on the other cell.
	for cell_x: float in [BARN_DOOR_CELL_X, 1.0]:
		var is_door: bool = is_equal_approx(cell_x, BARN_DOOR_CELL_X)
		var key: String = "wall_door" if is_door else "wall_window"
		var wall: Node3D = _place_piece(
			root, key, BARN_CENTER + Vector3(cell_x, 0.0, 2.0), PI
		)
		if is_door:
			BuildingKit.doorway_colliders(body, wall, DOOR_OPENING_HALF_WIDTH, DOOR_OPENING_HEIGHT)
		else:
			BuildingKit.box_collider(body, wall, ModelLibrary.bounds_of(ModelLibrary.village(key)))
	# East wall
	for i: int in 2:
		_place_wall_or_floor(root, body, "wall_straight", 
			BARN_CENTER + Vector3(2.0, 0.0, i * 2.0 - 1.0), -PI * 0.5)
	# West wall
	for i: int in 2:
		_place_wall_or_floor(root, body, "wall_straight", 
			BARN_CENTER + Vector3(-2.0, 0.0, i * 2.0 - 1.0), PI * 0.5)
	
	# Barn corners
	for corner_x: float in [-2.0, 2.0]:
		for corner_z: float in [-2.0, 2.0]:
			_place_centred(root, "corner_wood", 
				BARN_CENTER + Vector3(corner_x, 1.5, corner_z), 0.0, body)
	
	# Barn roof (4x4 roof)
	_place_centred(root, "roof_tiles_4x4", BARN_CENTER + Vector3(0.0, WALL_HEIGHT + 1.11, 0.0), 0.0)
	
	# Gable ends for barn
	BuildingKit.gable_infill(
		root, "BarnGableNorth", 
		Vector3(BARN_CENTER.x, GABLE_BASE_Y, BARN_CENTER.z - 2.0), 0.0,
		GABLE_HALF_WIDTH, GABLE_BASE_Y, GABLE_APEX_Y, PLASTER_TEXTURE
	)
	BuildingKit.gable_infill(
		root, "BarnGableSouth", 
		Vector3(BARN_CENTER.x, GABLE_BASE_Y, BARN_CENTER.z + 2.0), PI,
		GABLE_HALF_WIDTH, GABLE_BASE_Y, GABLE_APEX_Y, PLASTER_TEXTURE
	)
	BuildingKit.gable_trim(
		root, "BarnGableNorth", 
		Vector3(BARN_CENTER.x, GABLE_BASE_Y, BARN_CENTER.z - 2.0), 0.0,
		GABLE_HALF_WIDTH, GABLE_BASE_Y, GABLE_APEX_Y, 0.16, 0.10
	)
	BuildingKit.gable_trim(
		root, "BarnGableSouth", 
		Vector3(BARN_CENTER.x, GABLE_BASE_Y, BARN_CENTER.z + 2.0), PI,
		GABLE_HALF_WIDTH, GABLE_BASE_Y, GABLE_APEX_Y, 0.16, 0.10
	)
	
	BuildingKit.plinth_ring(
		root, body, BARN_CENTER, 2.5, 2.5, 0.14, 0.55,
		BARN_DOOR_CELL_X, DOOR_OPENING_HALF_WIDTH + 0.4
	)
	BuildingKit.interior_light(root, BARN_CENTER + Vector3(0.0, 2.0, 0.0), 5.0, 6.0)
	
	const FIELD_COLS: int = 9
	const FIELD_BED_ROWS: int = 6
	const FIELD_CROP_ROWS: int = 5
	var field_origin: Vector3 = FARM_CENTER + Vector3(-19.0, 0.0, 5.0)
	var field_min: Vector3 = field_origin - Vector3(1.0, 0.0, 1.0)
	var field_max: Vector3 = field_min + Vector3(FIELD_COLS * 2.0, 0.0, FIELD_BED_ROWS * 2.0)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20261017
	var crop_keys: Array = ["plant", "flower_group", "clover", "grass_tall"]
	for bed_row: int in FIELD_BED_ROWS:
		for col: int in FIELD_COLS:
			_place_wall_or_floor(
				root, null, "floor_wood_dark",
				Vector3(field_origin.x + col * 2.0, 0.02, field_origin.z + bed_row * 2.0), 0.0
			)
	for row: int in FIELD_CROP_ROWS:
		var z: float = field_origin.z + float(row + 1) * 2.0
		var key: String = crop_keys[row % crop_keys.size()]
		for col: int in FIELD_COLS:
			var x: float = field_origin.x + col * 2.0
			if not _road_clear(Vector3(x, 0.0, z)):
				continue
			var plant: Node3D = ModelLibrary.nature(key).instantiate() as Node3D
			if plant == null:
				continue
			plant.position = Vector3(x, 0.0, z)
			plant.rotation.y = 0.0
			plant.scale = Vector3.ONE * 0.9
			root.add_child(plant)
	
	# Fence along the crop field's south edge. Built through the same run helper as the yards:
	# the old 2.000 m centre spacing with a 2.064 m module overlapped every neighbouring end post
	# by 6.4 cm. A run from the field's west boundary to its east boundary now fits whole panels.
	_fence_run_x(root, body, field_min.x, field_max.x, field_max.z + 0.5)
	
	for i: int in 4:
		var tree: Node3D = ModelLibrary.nature("tree_common_1").instantiate() as Node3D
		if tree == null:
			continue
		var angle: float = i * PI * 0.5
		var tree_pos: Vector3 = FARM_CENTER + Vector3(sin(angle) * 14.0, 0.0, cos(angle) * 14.0)
		tree.position = tree_pos
		tree.rotation.y = rng.randf_range(0.0, TAU)
		tree.scale = Vector3.ONE * rng.randf_range(0.9, 1.3)
		if not _road_clear(tree_pos):
			tree.free()
			continue
		if (
			tree_pos.x > field_min.x and tree_pos.x < field_max.x
			and tree_pos.z > field_min.z and tree_pos.z < field_max.z
		):
			tree.free()
			continue
		# The field moved west, so its old southern tree is no longer caught by the field test;
		# the corridor rule is what keeps it out of the camera's arrival spot.
		if _in_arrival_camera_corridor(tree_pos):
			tree.free()
			continue
		root.add_child(tree)
		_add_solid_nature_collider(tree, "tree_common_1")

## The Gymnasium location: a community gymnasium building with a distinctive roof,
## basketball court markings, and a entrance sign. Built from the Medieval Village kit.
func _setup_gymnasium() -> void:
	var root: Node3D = _node("Gymnasium")
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "GymnasiumBody"
	root.add_child(body)
	
	var GYM_CENTER: Vector3 = SITE_GYMNASIUM
	var GYM_TILES_X: int = 8
	var GYM_TILES_Z: int = 6
	var GYM_WALL_HEIGHT: float = 5.0  # Higher walls for gymnasium
	
	# Floor: gymnasium tiles (using wood_dark for a polished look)
	for cell_x: int in 8:
		for cell_z: int in 6:
			_place_wall_or_floor(
				root, body, "floor_wood_dark",
				GYM_CENTER + Vector3(cell_x * 2.0 - 7.0, 0.0, cell_z * 2.0 - 5.0), 0.0
			)
	
	for i: int in 8:
		_place_wall_or_floor(root, body, "wall_straight", 
			GYM_CENTER + Vector3(i * 2.0 - 7.0, 0.0, -6.0), 0.0)
	
	# South wall (facing north, yaw=PI) - main entrance with double door in center
	for i: int in 8:
		var is_door: bool = (i == 3 or i == 4)  # Center two tiles for wide entrance
		var key: String = "wall_door" if is_door else "wall_window"
		var wall: Node3D = _place_piece(
			root, key, GYM_CENTER + Vector3(i * 2.0 - 7.0, 0.0, 6.0), PI
		)
		if is_door:
			BuildingKit.doorway_colliders(body, wall, DOOR_OPENING_HALF_WIDTH, DOOR_OPENING_HEIGHT)
		else:
			BuildingKit.box_collider(body, wall, ModelLibrary.bounds_of(ModelLibrary.village(key)))
	
	# East wall (facing west, yaw=-PI/2)
	for i: int in 6:
		_place_wall_or_floor(root, body, "wall_straight", 
			GYM_CENTER + Vector3(8.0, 0.0, i * 2.0 - 5.0), -PI * 0.5)
	
	# West wall (facing east, yaw=PI/2)
	for i: int in 6:
		_place_wall_or_floor(root, body, "wall_straight", 
			GYM_CENTER + Vector3(-8.0, 0.0, i * 2.0 - 5.0), PI * 0.5)
	
	# Corner pilasters (using brick for a more institutional look)
	for corner_x: float in [-8.0, 8.0]:
		for corner_z: float in [-6.0, 6.0]:
			_place_centred(root, "corner_brick", 
				GYM_CENTER + Vector3(corner_x, 2.5, corner_z), 0.0, body)
	
	_wall_head_band(
		root, "GymWallHead", GYM_CENTER, GYM_HALF_WIDTH, GYM_DEPTH * 0.5, GYM_WALL_HEIGHT
	)
	
	var gym_roof_origin_y: float = GYM_WALL_HEIGHT + ROOF_WALL_CLEARANCE - _roof_6x8_underside(
		GYM_HALF_WIDTH / GYM_ROOF_SCALE_X
	)
	var gym_roof: Node3D = _place_centred(
		root, "roof_6x8",
		GYM_CENTER + Vector3(0.0, gym_roof_origin_y + ROOF_6X8_CENTRE_Y, 0.0), 0.0
	)
	if gym_roof != null:
		gym_roof.scale = Vector3(GYM_ROOF_SCALE_X, 1.0, GYM_ROOF_SCALE_Z)

	var gym_gable_edge: PackedVector2Array = _roof_6x8_gable_edge(
		gym_roof_origin_y, GYM_WALL_HEIGHT, GYM_ROOF_SCALE_X
	)
	BuildingKit.gable_panel(
		root, "GymGableNorth",
		Vector3(GYM_CENTER.x, GYM_WALL_HEIGHT, GYM_CENTER.z - 6.0), 0.0,
		gym_gable_edge, PLASTER_TEXTURE, GABLE_BASE_DROP
	)
	BuildingKit.gable_panel(
		root, "GymGableSouth",
		Vector3(GYM_CENTER.x, GYM_WALL_HEIGHT, GYM_CENTER.z + 6.0), PI,
		gym_gable_edge, PLASTER_TEXTURE, GABLE_BASE_DROP
	)
	
	# Main entrance (south side, center)
	BuildingKit.plinth_ring(
		root, body, GYM_CENTER, 8.5, 6.5, 0.14, 0.55,
		0.0, 3.0  # wide gap for double doors
	)
	BuildingKit.interior_light(root, GYM_CENTER + Vector3(0.0, 3.5, 0.0), 10.0, 15.0)
	
	var dark_wood: StandardMaterial3D = BuildingKit.flat_material(Color(0.30, 0.18, 0.09))
	var tan_wood: StandardMaterial3D = BuildingKit.flat_material(Color(0.66, 0.47, 0.26))
	_build_gym_sign(root, GYM_CENTER + Vector3(0.0, 2.8, 6.5), 0.0, dark_wood, tan_wood)
	
	# Yard fence. Twelve tangent modules on a 12 m circle were never going to close (the ring
	# is 75 m around and the panels total 25 m), and the old yaw pointed every panel at the
	# building instead of along the ring. A three-sided rectilinear yard now follows the
	# property: the street is the open west edge, and the south gate lines up with the marker
	# and the double doors.
	var gym_west_x: float = GYM_CENTER.x + GYM_FENCE_WEST_END_OFFSET
	var gym_east_x: float = GYM_CENTER.x + GYM_FENCE_EAST_OFFSET
	var gym_south_z: float = GYM_CENTER.z + GYM_FENCE_SOUTH_OFFSET
	var gym_north_z: float = GYM_CENTER.z + GYM_FENCE_NORTH_OFFSET
	var gym_gate_x: float = GYM_CENTER.x + GYM_FENCE_GATE_OFFSET_X
	_fence_run_x(
		root, body, gym_west_x, gym_east_x, gym_south_z,
		[Vector2(
			gym_gate_x - GYM_FENCE_GATE_WIDTH * 0.5,
			gym_gate_x + GYM_FENCE_GATE_WIDTH * 0.5
		)]
	)
	_fence_run_x(root, body, gym_west_x, gym_east_x, gym_north_z)
	_fence_run_z(root, body, gym_north_z, gym_south_z, gym_east_x)

## A sign board for the Gymnasium, mounted on the front wall above the entrance.
## Larger sign for a larger building.
func _build_gym_sign(
	parent: Node3D, centre: Vector3, yaw: float,
	dark_wood: StandardMaterial3D, tan_wood: StandardMaterial3D
) -> void:
	var backing: MeshInstance3D = MeshInstance3D.new()
	backing.name = "GymSignBacking"
	var backing_mesh: BoxMesh = BoxMesh.new()
	backing_mesh.size = Vector3(3.0, 1.2, 0.07)
	backing.mesh = backing_mesh
	backing.material_override = dark_wood
	backing.position = centre
	parent.add_child(backing)
	
	var face: MeshInstance3D = MeshInstance3D.new()
	face.name = "GymSignFace"
	var face_mesh: BoxMesh = BoxMesh.new()
	face_mesh.size = Vector3(2.85, 1.05, 0.09)
	face.mesh = face_mesh
	face.material_override = tan_wood
	face.position = centre
	face.rotation.y = yaw
	face.translate(Vector3(0.0, 0.0, 0.02))
	parent.add_child(face)
	
	var label: Label3D = Label3D.new()
	label.name = "GymSignLabel"
	label.text = "GYMNASIUM"
	label.font_size = 52
	label.pixel_size = 0.004
	label.outline_size = 18
	label.modulate = Color(1, 1, 1)
	label.outline_modulate = Color(0.15, 0.1, 0.06)
	label.rotation.y = yaw
	label.position = face.position + Vector3(0.0, 0.0, 0.065)
	parent.add_child(label)

func _setup_cold_spring() -> void:
	var root: Node3D = _node("ColdSpring")
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "ColdSpringBody"
	root.add_child(body)
	
	var CS_CENTER: Vector3 = SITE_COLD_SPRING
	var pool_radius: float = 4.0
	var ring_radius: float = 4.3
	var walk_offset_x: float = 5.4
	var walk_half_width: float = 1.0
	# `Rock_Medium_1` is 3.225 m across in x, so half of it is what a scaled stone adds to its own
	# centre when asking whether it reaches the walk.
	var rock_half_width_unscaled: float = 1.6125
	# Rim-stone and inner-boulder scales. A rim stone is a 1.1-1.8 m rock with roughly half of its
	# body below the surface, so it stands about 0.4-0.6 m proud -- a bank, not a wall. The three
	# inner stones now stand on the beach of the basin rather than on a flat bed, so they are a
	# little larger: at 0.30-0.42 of the 2.26 m piece their tops still clear the water sheet.
	var rim_scale_min: float = 0.35
	var rim_scale_max: float = 0.55
	var inner_scale_min: float = 0.30
	var inner_scale_max: float = 0.42
	# Bounds are read once per key: `_place_scaled_scatter()` needs them for the collider and
	# `ModelLibrary.bounds_of()` instantiates the scene to measure it.
	var scatter_bounds: Dictionary = {}
	
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20261018

	# The pool is a basin cut into the ground, not a disc painted on it: a flat deep floor, a
	# drop-off and a walkable beach, so the avatar wades in and swims instead of standing on top of
	# the water. Its vertex colours carry the same turquoise gradient the old flat bed texture did,
	# and it keeps the `SpringPool` name it has always had.
	var pool: MeshInstance3D = MeshInstance3D.new()
	pool.name = "SpringPool"
	pool.mesh = _spring_basin_mesh()
	var bed_material: StandardMaterial3D = StandardMaterial3D.new()
	bed_material.vertex_color_use_as_albedo = true
	bed_material.roughness = 0.92
	bed_material.metallic = 0.0
	bed_material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	bed_material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	pool.material_override = bed_material
	pool.position = CS_CENTER
	root.add_child(pool)

	var shore: MeshInstance3D = MeshInstance3D.new()
	shore.name = "SpringShore"
	# Draped on the beach rather than laid flat over it: the collar now follows the bed down to
	# the waterline, so there is no gap under its inner edge where the basin was dug out.
	shore.mesh = _spring_shore_mesh(
		pool_radius - 0.12, ring_radius,
		WaterVolume3D.bed_height(pool_radius - 0.12) + 0.006, 0.012
	)
	var shore_material: StandardMaterial3D = StandardMaterial3D.new()
	shore_material.vertex_color_use_as_albedo = true
	shore_material.roughness = 0.94
	shore_material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	shore.material_override = shore_material
	shore.position = CS_CENTER
	root.add_child(shore)

	var wet_stone_material: StandardMaterial3D = _flat_stone_material(Color(0.200, 0.255, 0.245))
	var dry_pebble_material: StandardMaterial3D = _flat_stone_material(Color(0.520, 0.490, 0.400))
	for i: int in 9:
		var stone_angle: float = rng.randf_range(0.0, TAU)
		var stone_dist: float = rng.randf_range(1.3, 3.55)
		var stone: Node3D = ModelLibrary.nature("rock_medium_2").instantiate() as Node3D
		if stone == null:
			continue
		stone.position = CS_CENTER + Vector3(
			sin(stone_angle) * stone_dist,
			WaterVolume3D.bed_height(stone_dist) + 0.012,
			cos(stone_angle) * stone_dist
		)
		stone.rotation.y = rng.randf_range(0.0, TAU)
		stone.scale = Vector3(
			rng.randf_range(0.09, 0.21), rng.randf_range(0.014, 0.024), rng.randf_range(0.08, 0.19)
		)
		_apply_material_override(stone, wet_stone_material)
		root.add_child(stone)

	for i: int in 18:
		var shore_angle: float = rng.randf_range(0.0, TAU)
		var shore_dist: float = rng.randf_range(3.90, 4.28)
		var shore_pos: Vector3 = CS_CENTER + Vector3(
			sin(shore_angle) * shore_dist,
			WaterVolume3D.bed_height(shore_dist) + 0.010,
			cos(shore_angle) * shore_dist
		)
		if shore_pos.x - CS_CENTER.x > 4.05 or not _road_clear(shore_pos):
			continue
		var shore_pebble: Node3D = ModelLibrary.nature("pebble_round_1").instantiate() as Node3D
		if shore_pebble == null:
			continue
		shore_pebble.position = shore_pos
		shore_pebble.rotation.y = rng.randf_range(0.0, TAU)
		shore_pebble.scale = Vector3.ONE * rng.randf_range(0.9, 1.7)
		_apply_material_override(shore_pebble, dry_pebble_material)
		root.add_child(shore_pebble)

	# The water: one subdivided disc, one blended draw, animated entirely by the shader.
	var surface: MeshInstance3D = MeshInstance3D.new()
	surface.name = "SpringWater"
	surface.mesh = _spring_surface_mesh(pool_radius, 64, 10)
	var surface_material: ShaderMaterial = ShaderMaterial.new()
	surface_material.shader = SPRING_WATER_SHADER
	surface_material.set_shader_parameter("pool_radius", pool_radius)
	surface.material_override = surface_material
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surface.position = CS_CENTER + Vector3(0.0, 0.060, 0.0)
	root.add_child(surface)
	
	# The basin's own surface is the pool's collision: concave, because a bowl is not a primitive.
	# The flat cylinder that used to sit here (a 10 cm disc whose top stood 4 cm over the water
	# sheet) was what the learner was standing on.
	var basin_collider: CollisionShape3D = CollisionShape3D.new()
	basin_collider.name = "BasinCollider"
	basin_collider.shape = (pool.mesh as ArrayMesh).create_trimesh_shape()
	basin_collider.position = CS_CENTER
	body.add_child(basin_collider)
	# A safe bottom boundary under the bowl: nothing the learner can do puts them under it, and a
	# fall through the basin cannot become a fall out of the world.
	var floor_shape: BoxShape3D = BoxShape3D.new()
	floor_shape.size = Vector3(
		WaterVolume3D.APRON_RADIUS * 2.0, 0.40, WaterVolume3D.APRON_RADIUS * 2.0
	)
	var basin_floor: CollisionShape3D = CollisionShape3D.new()
	basin_floor.name = "BasinFloor"
	basin_floor.shape = floor_shape
	basin_floor.position = CS_CENTER + Vector3(0.0, -WaterVolume3D.BED_DEPTH - 1.15, 0.0)
	body.add_child(basin_floor)
	# The volume the avatar reads its wading depth and swim state from. It is monitorable so a
	# future system can find it, but it does not monitor: an overlap signal is a boolean, and a
	# learner half a metre into a beach needs a depth, not a yes.
	var water: WaterVolume3D = WaterVolume3D.new()
	water.name = "WaterVolume"
	water.center = CS_CENTER
	water.surface_y = CS_CENTER.y + WaterVolume3D.SURFACE_HEIGHT
	water.position = CS_CENTER
	water.monitoring = false
	water.monitorable = true
	water.collision_mask = 0
	water.add_to_group(WaterVolume3D.GROUP)
	var volume_shape: CollisionShape3D = CollisionShape3D.new()
	var volume_cylinder: CylinderShape3D = CylinderShape3D.new()
	volume_cylinder.radius = WaterVolume3D.POOL_RADIUS
	volume_cylinder.height = WaterVolume3D.BED_DEPTH + 0.60
	volume_shape.shape = volume_cylinder
	volume_shape.position = Vector3(0.0, WaterVolume3D.SURFACE_HEIGHT - volume_cylinder.height * 0.5, 0.0)
	water.add_child(volume_shape)
	root.add_child(water)
	
	for i: int in 16:
		var angle: float = i * TAU / 16.0
		var rock_pos: Vector3 = CS_CENTER + Vector3(sin(angle) * ring_radius, 0.0, cos(angle) * ring_radius)
		var rock_scale: float = rng.randf_range(rim_scale_min, rim_scale_max)
		if rock_pos.x - CS_CENTER.x + rock_half_width_unscaled * rock_scale > walk_offset_x - walk_half_width:
			continue
		var rock_key: String = "rock_medium_1" if rng.randi_range(0, 1) == 0 else "rock_medium_2"
		_place_scaled_scatter(
			root, body, rock_key, rock_pos, rng.randf_range(0.0, TAU), rock_scale, scatter_bounds
		)
	
	# A few stones breaking the surface of the water, on the shallow beach where the bowl is still
	# close below the sheet. They sit on the bed at that radius rather than at ground level, so they
	# cannot hang in the water over the dug-out pool.
	var inner_dist: float = 3.15
	var inner_bed: float = WaterVolume3D.bed_height(inner_dist)
	for i: int in 3:
		var angle: float = i * TAU / 3.0 + 0.6
		if not scatter_bounds.has("rock_medium_1"):
			scatter_bounds["rock_medium_1"] = ModelLibrary.bounds_of(
				ModelLibrary.piece_any("rock_medium_1")
			)
		var inner_bounds: AABB = scatter_bounds["rock_medium_1"] as AABB
		var inner_scale: float = rng.randf_range(inner_scale_min, inner_scale_max)
		var inner_half: float = inner_bounds.size.y * inner_scale * 0.5
		var rock_pos: Vector3 = CS_CENTER + Vector3(
			sin(angle) * inner_dist, inner_bed + inner_half * 0.55, cos(angle) * inner_dist
		)
		_place_scaled_scatter(
			root, body, "rock_medium_1", rock_pos, rng.randf_range(0.0, TAU),
			inner_scale, scatter_bounds
		)
	
	# Spring shelter: a small wooden structure near the spring
	var SHELTER_CENTER: Vector3 = CS_CENTER + Vector3(0.0, 0.0, 8.0)
	var POST_HEIGHT: float = 3.0
	# Shelter deck: four 2 x 2 m tiles centred on the roof above them.
	for deck_x: float in [-1.0, 1.0]:
		for deck_z: float in [-1.0, 1.0]:
			_place_wall_or_floor(
				root, body, "floor_wood_light",
				SHELTER_CENTER + Vector3(deck_x, 0.02, deck_z), 0.0
			)
	
	# Shelter posts (corners).
	for corner_x: float in [-2.0, 2.0]:
		for corner_z: float in [-2.0, 2.0]:
			_place_centred(root, "corner_wood",
				SHELTER_CENTER + Vector3(corner_x, POST_HEIGHT * 0.5, corner_z), 0.0, body
			)
	
	_place_centred(root, "roof_tiles_4x4",
		SHELTER_CENTER + Vector3(0.0, POST_HEIGHT + 1.609, 0.0), 0.0
	)
	
	# Shelter interior light
	BuildingKit.interior_light(root, SHELTER_CENTER + Vector3(0.0, 2.0, 0.0), 4.0, 5.0)
	
	for i: int in 10:
		_place_piece(root, "floor_brick",
			CS_CENTER + Vector3(walk_offset_x, 0.02, -8.0 + i * 2.0), 0.0
		)
	
	# Vegetation around the spring. The ring's radius reaches 12 m, so its eastern arc crosses the
	# street and those plants are dropped.
	var nature_keys: Array = ["plant", "grass_tall", "flower_group", "clover", "fern"]
	for i: int in 20:
		var angle: float = rng.randf_range(0.0, TAU)
		var dist: float = rng.randf_range(5.0, 12.0)
		var veg_pos: Vector3 = CS_CENTER + Vector3(sin(angle) * dist, 0.0, cos(angle) * dist)
		var veg: Node3D = ModelLibrary.nature(nature_keys[rng.randi_range(0, 3)]).instantiate() as Node3D
		if veg != null:
			if not _road_clear(veg_pos):
				veg.free()
				continue
			veg.position = veg_pos
			veg.rotation.y = rng.randf_range(0.0, TAU)
			veg.scale = Vector3.ONE * rng.randf_range(0.7, 1.3)
			root.add_child(veg)
	
	for reed_spot: Vector3 in [
		Vector3(-4.55, 0.0, 0.55), Vector3(-4.35, 0.0, 1.55), Vector3(-3.90, 0.0, -2.40),
		Vector3(-2.95, 0.0, 3.35), Vector3(-0.35, 0.0, 4.35),
	]:
		var reed_pos: Vector3 = CS_CENTER + reed_spot
		if not _road_clear(reed_pos):
			continue
		var reed: Node3D = ModelLibrary.nature("grass_tall").instantiate() as Node3D
		if reed == null:
			continue
		reed.position = reed_pos
		reed.rotation.y = rng.randf_range(0.0, TAU)
		reed.scale = Vector3.ONE * rng.randf_range(0.8, 1.1)
		root.add_child(reed)

	# Trees around the spring area. A 15 m ring reaches the street on its eastern side, so the
	# corridor test drops those rather than leaving a trunk in the learner's path.
	for i: int in 6:
		var tree: Node3D = ModelLibrary.nature("tree_common_1").instantiate() as Node3D
		if tree != null:
			var angle: float = i * TAU / 6.0
			var tree_pos: Vector3 = CS_CENTER + Vector3(sin(angle) * 15.0, 0.0, cos(angle) * 15.0)
			if not _road_clear(tree_pos):
				tree.free()
				continue
			tree.position = tree_pos
			tree.rotation.y = rng.randf_range(0.0, TAU)
			tree.scale = Vector3.ONE * rng.randf_range(0.9, 1.3)
			root.add_child(tree)
			_add_solid_nature_collider(tree, "tree_common_1")
	
	
	# Add some boundary trees. The 18 m ring is the widest piece of scenery on this stop and it too
	# crosses the street on the east side.
	for i: int in 8:
		var tree: Node3D = ModelLibrary.nature("tree_common_1").instantiate() as Node3D
		if tree != null:
			var angle: float = i * TAU / 8.0
			var tree_pos: Vector3 = CS_CENTER + Vector3(sin(angle) * 18.0, 0.0, cos(angle) * 18.0)
			if not _road_clear(tree_pos):
				tree.free()
				continue
			tree.position = tree_pos
			tree.rotation.y = rng.randf_range(0.0, TAU)
			tree.scale = Vector3.ONE * rng.randf_range(0.9, 1.3)
			root.add_child(tree)
			_add_solid_nature_collider(tree, "tree_common_1")

func _place_scaled_scatter(
	parent: Node3D, body: StaticBody3D, key: String, centre: Vector3, yaw: float,
	scale: float, bounds_cache: Dictionary
) -> Node3D:
	if not bounds_cache.has(key):
		bounds_cache[key] = ModelLibrary.bounds_of(ModelLibrary.piece_any(key))
	var bounds: AABB = bounds_cache[key] as AABB
	var offset: Vector3 = bounds.get_center().rotated(Vector3.UP, yaw) * scale
	var instance: Node3D = BuildingKit.place_piece(parent, key, centre - offset, yaw)
	if instance == null:
		return null
	instance.scale = Vector3.ONE * scale
	if body != null:
		BuildingKit.local_box(body, instance, bounds)
	return instance

func _flat_stone_material(colour: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 0.95
	material.metallic = 0.0
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return material


## Applies one shared material to every `MeshInstance3D` under an instantiated model, so a scatter of
## stones stays one material (one batch) instead of one per instance.
func _apply_material_override(instance: Node3D, material: Material) -> void:
	var stack: Array[Node] = [instance]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		var mesh: MeshInstance3D = node as MeshInstance3D
		if mesh != null:
			mesh.material_override = material
		for child: Node in node.get_children():
			stack.append(child)


func _spring_surface_mesh(radius: float, segments: int, rings: int) -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	tool.set_uv(Vector2(0.5, 0.5))
	tool.add_vertex(Vector3.ZERO)
	for ring: int in range(1, rings + 1):
		var ring_fraction: float = float(ring) / float(rings)
		var ring_radius: float = radius * ring_fraction
		for segment: int in range(segments):
			var angle: float = TAU * float(segment) / float(segments)
			var wobble: float = 1.0 - (
				0.035 * (0.5 + 0.5 * sin(angle * 5.0 + 0.9))
				+ 0.020 * (0.5 + 0.5 * sin(angle * 9.0 + 0.35))
			) * smoothstep(0.55, 1.0, ring_fraction)
			var point: Vector3 = Vector3(
				cos(angle) * ring_radius * wobble, 0.0, sin(angle) * ring_radius * wobble
			)
			tool.set_normal(Vector3.UP)
			tool.set_uv(Vector2(
				point.x / (radius * 2.0) + 0.5, point.z / (radius * 2.0) + 0.5
			))
			tool.add_vertex(point)
	# Fan from the centre to the first ring.
	for segment: int in range(segments):
		var next: int = (segment + 1) % segments
		tool.add_index(0)
		tool.add_index(1 + segment)
		tool.add_index(1 + next)
	# Quads between consecutive rings.
	for ring: int in range(1, rings):
		var inner_start: int = 1 + (ring - 1) * segments
		var outer_start: int = 1 + ring * segments
		for segment: int in range(segments):
			var next: int = (segment + 1) % segments
			var inner_a: int = inner_start + segment
			var inner_b: int = inner_start + next
			var outer_a: int = outer_start + segment
			var outer_b: int = outer_start + next
			tool.add_index(inner_a)
			tool.add_index(outer_a)
			tool.add_index(inner_b)
			tool.add_index(inner_b)
			tool.add_index(outer_a)
			tool.add_index(outer_b)
	return tool.commit() as ArrayMesh

## The basin the spring is cut into: a flat deep floor, a drop-off, a beach, and a flat apron out
## to `APRON_RADIUS` that fills the hole cut in the ground plate. The apron sits 2 cm under the
## ground and is coloured with `_ground_colour()`, so the ground's ragged cell edge is hidden by
## grass-coloured geometry rather than by a visible scar.
func _spring_basin_mesh() -> ArrayMesh:
	const SEGMENTS: int = 96
	const RINGS: int = 36
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_color(_spring_basin_colour(0.0, SITE_COLD_SPRING.x, SITE_COLD_SPRING.z))
	tool.set_normal(Vector3.UP)
	tool.add_vertex(Vector3(0.0, WaterVolume3D.bed_height(0.0), 0.0))
	for ring: int in range(1, RINGS + 1):
		var ring_radius: float = WaterVolume3D.APRON_RADIUS * float(ring) / float(RINGS)
		var sink: float = WaterVolume3D.APRON_SINK * smoothstep(
			WaterVolume3D.SHORE_RADIUS, WaterVolume3D.SHORE_RADIUS + 0.35, ring_radius
		)
		var ring_y: float = WaterVolume3D.bed_height(ring_radius) - sink
		var slope: float = _spring_bed_slope(ring_radius)
		for segment: int in SEGMENTS:
			var angle: float = TAU * float(segment) / float(SEGMENTS)
			var point: Vector3 = Vector3(cos(angle) * ring_radius, ring_y, sin(angle) * ring_radius)
			tool.set_color(_spring_basin_colour(
				ring_radius, SITE_COLD_SPRING.x + point.x, SITE_COLD_SPRING.z + point.z
			))
			tool.set_normal(Vector3(
				-slope * cos(angle), 1.0, -slope * sin(angle)
			).normalized())
			tool.add_vertex(point)
	# Fan from the centre to the first ring, then quads between consecutive rings. The winding is
	# the one `_spring_surface_mesh()` already uses, which renders from above under GL Compatibility.
	for segment: int in SEGMENTS:
		var next: int = (segment + 1) % SEGMENTS
		tool.add_index(0)
		tool.add_index(1 + segment)
		tool.add_index(1 + next)
	for ring: int in range(1, RINGS):
		var inner_start: int = 1 + (ring - 1) * SEGMENTS
		var outer_start: int = 1 + ring * SEGMENTS
		for segment: int in SEGMENTS:
			var next: int = (segment + 1) % SEGMENTS
			var inner_a: int = inner_start + segment
			var inner_b: int = inner_start + next
			var outer_a: int = outer_start + segment
			var outer_b: int = outer_start + next
			tool.add_index(inner_a)
			tool.add_index(outer_a)
			tool.add_index(inner_b)
			tool.add_index(inner_b)
			tool.add_index(outer_a)
			tool.add_index(outer_b)
	return tool.commit() as ArrayMesh


## Turquoise on the bed, grass on the apron, with the two blended across the bank so the water's
## edge does not end on a hard colour seam.
func _spring_basin_colour(distance: float, x: float, z: float) -> Color:
	var bed: Color = _spring_bed_colour(distance)
	var blend: float = smoothstep(
		WaterVolume3D.POOL_RADIUS - 0.15, WaterVolume3D.SHORE_RADIUS + 0.35, distance
	)
	if blend <= 0.0:
		return bed
	return bed.lerp(_ground_colour(x, z), blend)


## The original flat bed's five-stop radial gradient, sampled in code now that the bed is a mesh
## rather than a cylinder cap with a texture. Same stops, same colours, same pool.
func _spring_bed_colour(distance: float) -> Color:
	var t: float = clampf(distance / WaterVolume3D.POOL_RADIUS, 0.0, 1.0)
	for index: int in range(1, SPRING_BED_STOPS.size()):
		if t <= SPRING_BED_STOPS[index]:
			var span: float = SPRING_BED_STOPS[index] - SPRING_BED_STOPS[index - 1]
			var local_t: float = 0.0 if span <= 0.0 else (t - SPRING_BED_STOPS[index - 1]) / span
			return SPRING_BED_TINTS[index - 1].lerp(SPRING_BED_TINTS[index], local_t)
	return SPRING_BED_TINTS[SPRING_BED_TINTS.size() - 1]


## How steeply the bed rises with distance, used for the basin's vertex normals so the beach is
## shaded as a slope instead of as flat ground.
static func _spring_bed_slope(distance: float) -> float:
	if distance <= WaterVolume3D.DEEP_RADIUS or distance >= WaterVolume3D.SHORE_RADIUS:
		return 0.0
	if distance <= WaterVolume3D.SHELF_RADIUS:
		return (WaterVolume3D.SHELF_DEPTH - WaterVolume3D.BED_DEPTH) \
			/ (WaterVolume3D.SHELF_RADIUS - WaterVolume3D.DEEP_RADIUS)
	return WaterVolume3D.SHELF_DEPTH / (WaterVolume3D.SHORE_RADIUS - WaterVolume3D.SHELF_RADIUS)


func _spring_shore_mesh(
	inner_radius: float, outer_radius: float, inner_height: float, outer_height: float
) -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments: int = 64
	for ring: int in 2:
		var ring_radius: float = inner_radius if ring == 0 else outer_radius
		var ring_height: float = inner_height if ring == 0 else outer_height
		var base_colour: Color = (
			Color(0.300, 0.320, 0.220) if ring == 0 else Color(0.500, 0.450, 0.300)
		)
		for segment: int in range(segments):
			var angle: float = TAU * float(segment) / float(segments)
			# Inward-only wobble: the collar never grows past its 4.3 m ring, so it cannot reach
			# the paved walk on the east side, but its edge still stops reading as a compass arc.
			var wobble: float = 1.0 - (
				0.045 * (0.5 + 0.5 * sin(angle * 5.0 + 1.3))
				+ 0.025 * (0.5 + 0.5 * sin(angle * 9.0 + 0.4))
			)
			var point: Vector3 = Vector3(
				cos(angle) * ring_radius * wobble, ring_height, sin(angle) * ring_radius * wobble
			)
			var tint: Color = base_colour * (0.94 + 0.06 * sin(angle * 7.0 + float(ring)))
			tint.a = 1.0
			tool.set_color(tint)
			tool.set_normal(Vector3.UP)
			tool.add_vertex(point)
	for segment: int in range(segments):
		var next: int = (segment + 1) % segments
		var inner_a: int = segment
		var inner_b: int = next
		var outer_a: int = segments + segment
		var outer_b: int = segments + next
		tool.add_index(inner_a)
		tool.add_index(outer_a)
		tool.add_index(inner_b)
		tool.add_index(inner_b)
		tool.add_index(outer_a)
		tool.add_index(outer_b)
	return tool.commit() as ArrayMesh

func _setup_road_location() -> void:
	var root: Node3D = _node("RoadLocation")
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "RoadLocationBody"
	root.add_child(body)
	
	# Road obstacle: a fallen log across the road at the Road stop.
	# The log is made from the kit's prop_crate scaled and rotated to look like a fallen tree trunk.
	var log: Node3D = _place_centred(
		root, "prop_crate", 
		Vector3(0.0, 0.6, SITE_ROAD.z), 
		PI * 0.5, 
		body
	)
	if log != null:
		log.scale = Vector3(2.5, 0.8, 0.8)  # Stretch to look like a long log
		# Update collider to match scaled size
		var bounds: AABB = ModelLibrary.bounds_of(ModelLibrary.village("prop_crate"))
		BuildingKit.box_collider(body, log, AABB(bounds.position * log.scale, bounds.size * log.scale))
	
	# Add some scattered branches/debris around the obstacle for visual interest
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20261016
	for i in 8:
		var x: float = rng.randf_range(-3.0, 3.0)
		var z: float = SITE_ROAD.z + rng.randf_range(-3.0, 3.0)
		var branch: Node3D = _place_centred(
			root, "prop_crate",
			Vector3(x, 0.3, z),
			rng.randf_range(0.0, TAU),
			body
		)
		if branch != null:
			branch.scale = Vector3(0.4, 0.3, 0.4)
			# Update collider for small debris
			var bounds2: AABB = ModelLibrary.bounds_of(ModelLibrary.village("prop_crate"))
			BuildingKit.box_collider(body, branch, AABB(bounds2.position * branch.scale, bounds2.size * branch.scale))
	
	# Add a signpost-style marker board specific to the Road obstacle
	var dark_wood: StandardMaterial3D = BuildingKit.flat_material(Color(0.30, 0.18, 0.09))
	var tan_wood: StandardMaterial3D = BuildingKit.flat_material(Color(0.66, 0.47, 0.26))
	_build_road_obstacle_sign(root, Vector3(0.0, 1.5, SITE_ROAD.z + 1.5), 0.0, dark_wood, tan_wood)

## A sign board for the Road obstacle, distinct from the main location signpost.
## This one sits at the obstacle itself and reads "ROAD BLOCKED". It used to name the
## sentence puzzle; that instruction was removed with the old teaching content, and the
## obstacle itself stays as part of the village.
func _build_road_obstacle_sign(
	parent: Node3D, centre: Vector3, yaw: float,
	dark_wood: StandardMaterial3D, tan_wood: StandardMaterial3D
) -> void:
	var backing: MeshInstance3D = MeshInstance3D.new()
	backing.name = "ObstacleSignBacking"
	var backing_mesh: BoxMesh = BoxMesh.new()
	backing_mesh.size = Vector3(2.5, 1.0, 0.07)
	backing.mesh = backing_mesh
	backing.material_override = dark_wood
	backing.position = centre
	parent.add_child(backing)
	
	var face: MeshInstance3D = MeshInstance3D.new()
	face.name = "ObstacleSignFace"
	var face_mesh: BoxMesh = BoxMesh.new()
	face_mesh.size = Vector3(2.35, 0.85, 0.09)
	face.mesh = face_mesh
	face.material_override = tan_wood
	face.position = centre
	face.rotation.y = yaw
	face.translate(Vector3(0.0, 0.0, 0.02))
	parent.add_child(face)
	
	var label: Label3D = Label3D.new()
	label.name = "ObstacleSignLabel"
	label.text = "ROAD BLOCKED"
	label.font_size = 36
	label.pixel_size = 0.004
	label.outline_size = 12
	label.modulate = Color(1, 1, 1)
	label.outline_modulate = Color(0.15, 0.1, 0.06)
	label.rotation.y = yaw
	label.position = face.position + Vector3(0.0, 0.0, 0.065)
	parent.add_child(label)

func _build_shop_sign(
	parent: Node3D, centre: Vector3, yaw: float,
	dark_wood: StandardMaterial3D, tan_wood: StandardMaterial3D
) -> void:
	var backing: MeshInstance3D = MeshInstance3D.new()
	backing.name = "ShopSignBacking"
	var backing_mesh: BoxMesh = BoxMesh.new()
	backing_mesh.size = Vector3(2.74, 0.92, 0.07)
	backing.mesh = backing_mesh
	backing.material_override = dark_wood
	backing.position = centre
	backing.rotation.y = yaw
	parent.add_child(backing)
	var face: MeshInstance3D = MeshInstance3D.new()
	face.name = "ShopSignFace"
	var face_mesh: BoxMesh = BoxMesh.new()
	face_mesh.size = Vector3(2.60, 0.78, 0.09)
	face.mesh = face_mesh
	face.material_override = tan_wood
	face.position = centre
	face.rotation.y = yaw
	# Painted slightly proud of the backing so the rim reads from an angle.
	face.translate(Vector3(0.0, 0.0, 0.02))
	parent.add_child(face)
	var label: Label3D = Label3D.new()
	label.name = "ShopSignLabel"
	label.text = "SARI-SARI\nSTORE"
	label.font_size = 40
	label.pixel_size = 0.004
	label.outline_size = 16
	label.modulate = Color(1, 1, 1)
	label.outline_modulate = Color(0.15, 0.1, 0.06)
	label.rotation.y = yaw
	label.position = face.position + Vector3(0.0, 0.0, 0.065).rotated(Vector3.UP, yaw)
	parent.add_child(label)
func _build_produce_counter(
	parent: Node3D, origin: Vector3,
	dark_wood: StandardMaterial3D, tan_wood: StandardMaterial3D
) -> Node3D:
	var counter: Node3D = Node3D.new()
	counter.name = "ProduceCounter"
	counter.position = origin
	parent.add_child(counter)
	var top: MeshInstance3D = MeshInstance3D.new()
	var top_mesh: BoxMesh = BoxMesh.new()
	top_mesh.size = Vector3(1.40, 0.10, 1.20)
	top.mesh = top_mesh
	top.material_override = tan_wood
	top.position = Vector3(0.0, 0.85, 0.0)
	counter.add_child(top)
	for side_z: float in [-0.45, 0.45]:
		var leg: MeshInstance3D = MeshInstance3D.new()
		var leg_mesh: BoxMesh = BoxMesh.new()
		leg_mesh.size = Vector3(1.20, 0.80, 0.12)
		leg.mesh = leg_mesh
		leg.material_override = dark_wood
		leg.position = Vector3(0.0, 0.40, side_z)
		counter.add_child(leg)
	# A low shelf, so there is something below the counter to hide the counter's "back".
	var shelf: MeshInstance3D = MeshInstance3D.new()
	var shelf_mesh: BoxMesh = BoxMesh.new()
	shelf_mesh.size = Vector3(1.30, 0.08, 1.10)
	shelf.mesh = shelf_mesh
	shelf.material_override = dark_wood
	shelf.position = Vector3(0.0, 0.20, 0.0)
	counter.add_child(shelf)
	return counter
## The Church location: a stone church with a bell tower, built from the Medieval Village kit.
## The Church is placed further north along the road, past the Farm at z=36.
func _setup_church() -> void:
	var root: Node3D = _node("Church")
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "ChurchBody"
	root.add_child(body)

	var half_x: float = float(CHURCH_TILES.x) * 0.5 * 2.0
	var half_z: float = float(CHURCH_TILES.y) * 0.5 * 2.0
	# The first tile's centre sits one tile in from the wall plane.
	var first_cell: float = half_x - 1.0

	# Floor: 16 tiles (4x4)
	for cell_x: int in CHURCH_TILES.x:
		for cell_z: int in CHURCH_TILES.y:
			_place_wall_or_floor(
				root, body, "floor_wood_light",
				CHURCH_CENTER + Vector3(cell_x * 2.0 - first_cell, 0.0, cell_z * 2.0 - first_cell), 0.0
			)

	# Walls: 4x4 grid, so perimeter is 4 tiles each side = 8m each side
	# North wall (facing south, yaw=0)
	for i: int in 4:
		_place_wall_or_floor(root, body, "wall_straight",
			CHURCH_CENTER + Vector3(i * 2.0 - first_cell, 0.0, -half_z), 0.0)

	for i: int in 4:
		var is_door: bool = (i == 1 or i == 2)  # Center two tiles for double door
		var key: String = "wall_door" if is_door else "wall_window"
		var wall: Node3D = _place_piece(
			root, key, CHURCH_CENTER + Vector3(i * 2.0 - first_cell, 0.0, half_z), PI
		)
		if is_door:
			BuildingKit.doorway_colliders(body, wall, DOOR_OPENING_HALF_WIDTH, DOOR_OPENING_HEIGHT)
		else:
			BuildingKit.box_collider(body, wall, ModelLibrary.bounds_of(ModelLibrary.village(key)))

	# East wall (facing west, yaw=-PI/2)
	for i: int in 4:
		_place_wall_or_floor(root, body, "wall_straight",
			CHURCH_CENTER + Vector3(half_x, 0.0, i * 2.0 - first_cell), -PI * 0.5)

	# West wall (facing east, yaw=PI/2)
	for i: int in 4:
		_place_wall_or_floor(root, body, "wall_straight",
			CHURCH_CENTER + Vector3(-half_x, 0.0, i * 2.0 - first_cell), PI * 0.5)

	for corner_x: float in [-half_x, half_x]:
		for corner_z: float in [-half_z, half_z]:
			_place_centred(root, "corner_brick",
				CHURCH_CENTER + Vector3(corner_x, CORNER_BRICK_CENTRE_Y, corner_z), 0.0, body)

	var roof_origin_y: float = WALL_HEIGHT + ROOF_WALL_CLEARANCE - _roof_6x8_underside(
		half_x / CHURCH_ROOF_SCALE_X
	)
	var roof_center: Vector3 = CHURCH_CENTER + Vector3(
		0.0, roof_origin_y + ROOF_6X8_CENTRE_Y, 0.0
	)
	var roof: Node3D = _place_centred(root, "roof_6x8", roof_center, 0.0)
	if roof != null:
		# Scaled about the piece's own origin, and its measured bounds centre sits on x = 0, so
		# `place_centred` has already put the ridge on the church's centreline.
		roof.scale = Vector3(CHURCH_ROOF_SCALE_X, 1.0, 1.0)

	# Gable ends (north and south), filled from the roof's own measured outline rather than from the
	# cottage's one triangle -- see `gable_panel`.
	var gable_edge: PackedVector2Array = _church_gable_top_edge(roof_origin_y)
	BuildingKit.gable_panel(
		root, "ChurchGableNorth",
		CHURCH_CENTER + Vector3(0.0, WALL_HEIGHT, -half_z), 0.0,
		gable_edge, PLASTER_TEXTURE, GABLE_BASE_DROP
	)
	BuildingKit.gable_panel(
		root, "ChurchGableSouth",
		CHURCH_CENTER + Vector3(0.0, WALL_HEIGHT, half_z), PI,
		gable_edge, PLASTER_TEXTURE, GABLE_BASE_DROP
	)

	var ridge_top_y: float = roof_origin_y + ROOF_6X8_RIDGE_TOP_Y
	_build_belfry(root, body, ridge_top_y, CHURCH_CENTER.z - 3.0)

	# Door frame and leaf (south entrance)
	BuildingKit.plinth_ring(
		root, body, CHURCH_CENTER, 4.5, 4.5, 0.14, 0.55,
		0.0, 2.5  # gap at center for double door
	)
	BuildingKit.interior_light(root, CHURCH_CENTER + Vector3(0.0, 3.0, 0.0), 8.0, 10.0)

	var gable_cross: Node3D = _build_cross(
		root,
		Vector3(
			CHURCH_CENTER.x,
			ridge_top_y - CHURCH_CROSS_SEAT,
			CHURCH_CENTER.z + half_z + 0.2
		),
		1.4, 0.55, 0.12, BuildingKit.timber_material()
	)
	if gable_cross != null:
		gable_cross.name = "GableCross"

	# Churchyard fence. The old eight panels were placed on a 6 m circle but rotated radially,
	# so they pointed at the church, cut into the roof corners and left 21 m of open ring
	# between them. A closed rectangle now stands outside the roof and inside the scatter
	# clearing, with one wide south gate spanning the door and the marker.
	var church_west_x: float = CHURCH_CENTER.x - CHURCH_FENCE_HALF_WIDTH
	var church_east_x: float = CHURCH_CENTER.x + CHURCH_FENCE_HALF_WIDTH
	var church_south_z: float = CHURCH_CENTER.z + CHURCH_FENCE_HALF_DEPTH
	var church_north_z: float = CHURCH_CENTER.z - CHURCH_FENCE_HALF_DEPTH
	var church_gate_x: float = CHURCH_CENTER.x + CHURCH_FENCE_GATE_OFFSET_X
	_fence_run_x(
		root, body, church_west_x, church_east_x, church_south_z,
		[Vector2(
			church_gate_x - CHURCH_FENCE_GATE_WIDTH * 0.5,
			church_gate_x + CHURCH_FENCE_GATE_WIDTH * 0.5
		)]
	)
	_fence_run_x(root, body, church_west_x, church_east_x, church_north_z)
	_fence_run_z(root, body, church_north_z, church_south_z, church_west_x)
	_fence_run_z(root, body, church_north_z, church_south_z, church_east_x)

	var dark_wood: StandardMaterial3D = BuildingKit.flat_material(Color(0.30, 0.18, 0.09))
	var tan_wood: StandardMaterial3D = BuildingKit.flat_material(Color(0.66, 0.47, 0.26))
	_build_church_sign(root, CHURCH_CENTER + Vector3(0.0, 2.60, 4.5), 0.0, dark_wood, tan_wood)


func _roof_6x8_underside(local_x: float) -> float:
	var x: float = absf(local_x)
	if x <= ROOF_6X8_PROFILE[0].x:
		return ROOF_6X8_PROFILE[0].y
	for index: int in range(1, ROOF_6X8_PROFILE.size()):
		var a: Vector2 = ROOF_6X8_PROFILE[index - 1]
		var b: Vector2 = ROOF_6X8_PROFILE[index]
		if x <= b.x:
			return lerpf(a.y, b.y, (x - a.x) / (b.x - a.x))
	return ROOF_6X8_PROFILE[ROOF_6X8_PROFILE.size() - 1].y


## The Church's gable upper boundary, from the shared `roof_6x8` profile at the Church's own wall
## height and roof scale.
func _church_gable_top_edge(roof_origin_y: float) -> PackedVector2Array:
	return _roof_6x8_gable_edge(roof_origin_y, WALL_HEIGHT, CHURCH_ROOF_SCALE_X)


func _roof_6x8_gable_edge(
	roof_origin_y: float, wall_height: float, scale_x: float
) -> PackedVector2Array:
	var wall_head_local: float = wall_height - roof_origin_y
	var half: Array[Vector2] = [
		Vector2(0.0, roof_origin_y + ROOF_6X8_PROFILE[0].y - wall_height)
	]
	for index: int in range(1, ROOF_6X8_PROFILE.size()):
		var previous: Vector2 = ROOF_6X8_PROFILE[index - 1]
		var sample: Vector2 = ROOF_6X8_PROFILE[index]
		if sample.y > wall_head_local:
			half.append(Vector2(
				sample.x * scale_x, roof_origin_y + sample.y - wall_height
			))
			continue
		var fraction: float = (wall_head_local - previous.y) / (sample.y - previous.y)
		var crossing_x: float = previous.x + (sample.x - previous.x) * fraction
		half.append(Vector2(crossing_x * scale_x, 0.0))
		break

	var edge: PackedVector2Array = PackedVector2Array()
	for index: int in range(half.size() - 1, 0, -1):
		edge.append(Vector2(-half[index].x, half[index].y))
	for point: Vector2 in half:
		edge.append(point)
	return edge


func _build_cross(
	parent: Node3D,
	base: Vector3,
	height: float,
	arm: float,
	thickness: float,
	material: BaseMaterial3D
) -> Node3D:
	var node: Node3D = Node3D.new()
	node.name = "Cross"
	node.position = base
	parent.add_child(node)
	BuildingKit._box(
		node, "CrossUpright", Vector3(0.0, height * 0.5, 0.0),
		Vector3(thickness, height, thickness), material
	)
	BuildingKit._box(
		node, "CrossBar", Vector3(0.0, height * 0.68, 0.0),
		Vector3(arm * 2.0, thickness, thickness), material
	)
	return node


func _build_belfry(
	parent: Node3D, body: StaticBody3D, ridge_top_y: float, centre_z: float
) -> void:
	var centre: Vector3 = Vector3(CHURCH_CENTER.x, 0.0, centre_z)
	var stone: StandardMaterial3D = BuildingKit.stone_material()
	var tile: BaseMaterial3D = ModelLibrary.material_for_texture(
		ModelLibrary.village("roof_6x8"), "T_RoundTiles_BaseColor.png"
	)
	if tile == null:
		tile = BuildingKit.flat_material(Color(0.62, 0.30, 0.20))
	else:
		# The pyramid's four faces are drawn from hand-set normals, but a face seen from the inside
		# must not become a hole if a corner is wound the other way.
		tile.cull_mode = BaseMaterial3D.CULL_DISABLED

	var shaft_centre: Vector3 = centre + Vector3(0.0, ridge_top_y + 0.45, 0.0)
	BuildingKit._box(
		parent, "BelfryShaft", shaft_centre, Vector3(0.80, 1.60, 0.80), stone, body
	)

	# A dark opening on each face, just under the cornice: what makes the shaft read as a belfry
	# rather than a chimney.
	for facing: Vector3 in [
		Vector3(0.0, 0.0, 1.0), Vector3(0.0, 0.0, -1.0), Vector3(1.0, 0.0, 0.0), Vector3(-1.0, 0.0, 0.0),
	]:
		var opening: Vector3 = Vector3(0.50, 0.78, 0.50)
		if absf(facing.x) > 0.5:
			opening.x = 0.10
		else:
			opening.z = 0.10
		BuildingKit._box(
			parent, "BelfryOpening",
			centre + Vector3(0.0, ridge_top_y + 0.78, 0.0) + facing * 0.40,
			opening, BuildingKit.pane_material()
		)

	# Cornice: a 1.00 m band overhanging the 0.80 m shaft, so the cap has its own eave.
	BuildingKit._box(
		parent, "BelfryCornice", centre + Vector3(0.0, ridge_top_y + 1.32, 0.0),
		Vector3(1.00, 0.14, 1.00), stone
	)

	var cap_base_y: float = ridge_top_y + 1.39
	var cap_height: float = 0.62
	BuildingKit.pyramid_cap(
		parent, "BelfryCap", centre + Vector3(0.0, cap_base_y, 0.0),
		Vector2(1.00, 1.00), cap_height, tile
	)

	var cross: Node3D = _build_cross(
		parent, centre + Vector3(0.0, cap_base_y + cap_height - 0.10, 0.0),
		1.30, 0.50, 0.13, BuildingKit.timber_material()
	)
	if cross != null:
		cross.name = "BelfryCross"


## A sign board for the Church, mounted on the front wall above the entrance.
## Similar style to the shop sign but with "CHURCH" text.
func _build_church_sign(
	parent: Node3D, centre: Vector3, yaw: float,
	dark_wood: StandardMaterial3D, tan_wood: StandardMaterial3D
) -> void:
	var backing: MeshInstance3D = MeshInstance3D.new()
	backing.name = "ChurchSignBacking"
	var backing_mesh: BoxMesh = BoxMesh.new()
	backing_mesh.size = Vector3(2.5, 1.0, 0.07)
	backing.mesh = backing_mesh
	backing.material_override = dark_wood
	backing.position = centre
	parent.add_child(backing)
	
	var face: MeshInstance3D = MeshInstance3D.new()
	face.name = "ChurchSignFace"
	var face_mesh: BoxMesh = BoxMesh.new()
	face_mesh.size = Vector3(2.35, 0.85, 0.09)
	face.mesh = face_mesh
	face.material_override = tan_wood
	face.position = centre
	face.rotation.y = yaw
	face.translate(Vector3(0.0, 0.0, 0.02))
	parent.add_child(face)
	
	var label: Label3D = Label3D.new()
	label.name = "ChurchSignLabel"
	label.text = "CHURCH"
	label.font_size = 48
	label.pixel_size = 0.004
	label.outline_size = 16
	label.modulate = Color(1, 1, 1)
	label.outline_modulate = Color(0.15, 0.1, 0.06)
	label.rotation.y = yaw
	label.position = face.position + Vector3(0.0, 0.0, 0.065)
	parent.add_child(label)


## The School location: the final destination of the journey - a school building
## with a playground, flagpole, and a welcoming entrance.
func _setup_school() -> void:
	var root: Node3D = _node("School")
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "SchoolBody"
	root.add_child(body)
	
	var SCHOOL_CENTER: Vector3 = SITE_SCHOOL
	var SCHOOL_TILES_X: int = 6
	var SCHOOL_TILES_Z: int = 4
	var SCHOOL_WALL_HEIGHT: float = 4.0
	
	# Floor: school tiles
	for cell_x: int in 6:
		for cell_z: int in 4:
			_place_wall_or_floor(
				root, body, "floor_wood_light",
				SCHOOL_CENTER + Vector3(cell_x * 2.0 - 5.0, 0.0, cell_z * 2.0 - 3.0), 0.0
			)
	
	# Main school building (6x3 tiles = 12m x 6m) centered
	var BUILDING_CENTER: Vector3 = SCHOOL_CENTER + Vector3(0.0, 0.0, 1.0)
	var BUILDING_TILES_X: int = 4
	var BUILDING_TILES_Z: int = 3
	
	# Building floor
	for cell_x: int in BUILDING_TILES_X:
		for cell_z: int in BUILDING_TILES_Z:
			_place_wall_or_floor(
				root, body, "floor_wood_light",
				BUILDING_CENTER + Vector3(cell_x * 2.0 - 3.0, 0.0, cell_z * 2.0 - 2.0), 0.0
			)
	
	for i: int in 4:
		_place_wall_or_floor(root, body, "wall_window", 
			BUILDING_CENTER + Vector3(i * 2.0 - 3.0, 0.0, -3.0), 0.0)
	
	# South wall (facing north, yaw=PI) - main entrance with double door
	for i: int in 4:
		var is_door: bool = (i == 1 or i == 2)  # Center two tiles for double door
		var key: String = "wall_door" if is_door else "wall_window"
		var wall: Node3D = _place_piece(
			root, key, BUILDING_CENTER + Vector3(i * 2.0 - 3.0, 0.0, 3.0), PI
		)
		if is_door:
			BuildingKit.doorway_colliders(body, wall, DOOR_OPENING_HALF_WIDTH, DOOR_OPENING_HEIGHT)
		else:
			BuildingKit.box_collider(body, wall, ModelLibrary.bounds_of(ModelLibrary.village(key)))
	
	# East wall (facing west, yaw=-PI/2) - windows
	for i: int in 3:
		_place_wall_or_floor(root, body, "wall_window", 
			BUILDING_CENTER + Vector3(4.0, 0.0, i * 2.0 - 2.0), -PI * 0.5)
	
	# West wall (facing east, yaw=PI/2) - windows
	for i: int in 3:
		_place_wall_or_floor(root, body, "wall_window", 
			BUILDING_CENTER + Vector3(-4.0, 0.0, i * 2.0 - 2.0), PI * 0.5)
	
	# Corner pilasters
	for corner_x: float in [-4.0, 4.0]:
		for corner_z: float in [-3.0, 3.0]:
			_place_centred(root, "corner_brick", 
				BUILDING_CENTER + Vector3(corner_x, 2.0, corner_z), 0.0, body)
	
	_wall_head_band(
		root, "SchoolWallHead", BUILDING_CENTER,
		SCHOOL_HALF_WIDTH, SCHOOL_DEPTH * 0.5, SCHOOL_WALL_HEIGHT
	)
	
	var school_roof_origin_y: float = SCHOOL_WALL_HEIGHT + ROOF_WALL_CLEARANCE - _roof_6x8_underside(
		SCHOOL_HALF_WIDTH / SCHOOL_ROOF_SCALE_X
	)
	var school_roof: Node3D = _place_centred(
		root, "roof_6x8",
		BUILDING_CENTER + Vector3(0.0, school_roof_origin_y + ROOF_6X8_CENTRE_Y, 0.0), 0.0
	)
	if school_roof != null:
		school_roof.scale = Vector3(SCHOOL_ROOF_SCALE_X, 1.0, SCHOOL_ROOF_SCALE_Z)

	var school_gable_edge: PackedVector2Array = _roof_6x8_gable_edge(
		school_roof_origin_y, SCHOOL_WALL_HEIGHT, SCHOOL_ROOF_SCALE_X
	)
	BuildingKit.gable_panel(
		root, "SchoolGableNorth",
		Vector3(BUILDING_CENTER.x, SCHOOL_WALL_HEIGHT, BUILDING_CENTER.z - 3.0), 0.0,
		school_gable_edge, PLASTER_TEXTURE, GABLE_BASE_DROP
	)
	BuildingKit.gable_panel(
		root, "SchoolGableSouth",
		Vector3(BUILDING_CENTER.x, SCHOOL_WALL_HEIGHT, BUILDING_CENTER.z + 3.0), PI,
		school_gable_edge, PLASTER_TEXTURE, GABLE_BASE_DROP
	)
	
	# Main entrance (south side, center double doors)
	BuildingKit.plinth_ring(
		root, body, BUILDING_CENTER, 4.5, 3.5, 0.14, 0.55,
		0.0, 2.5  # wide gap for double doors
	)
	BuildingKit.interior_light(root, BUILDING_CENTER + Vector3(0.0, 2.5, 0.0), 8.0, 10.0)
	
	_build_school_veranda(root, body, BUILDING_CENTER)
	
	# Playground area (south of building)
	var PLAYGROUND_CENTER: Vector3 = SCHOOL_CENTER + Vector3(0.0, 0.0, 7.0)
	
	# Playground surface (dirt/grass mix)
	for cell_x: int in 6:
		for cell_z: int in 4:
			_place_piece(root, "floor_brick",
				PLAYGROUND_CENTER + Vector3(cell_x * 2.0 - 5.0, 0.02, cell_z * 2.0 - 3.0), 0.0
			)
	
	for cell_z: int in 3:
		for cell_x: int in 2:
			_place_piece(root, "floor_brick",
				Vector3(SCHOOL_CENTER.x - 1.0 + cell_x * 2.0, 0.04, -132.0 + cell_z * 2.0), 0.0
			)
	
	_build_school_flagpole(root, body, SCHOOL_CENTER + Vector3(3.8, 0.0, 9.0))
	
	# Schoolyard fence. The 16 radial panels on the old 14 m ring left 55 m of the 88 m
	# perimeter unfenced and pointed every panel at the building. The yard is now a closed
	# rectangle east of the street with its gate in the west line at the south-west corner,
	# which is the road approach to the marker.
	var school_west_x: float = SCHOOL_CENTER.x + SCHOOL_FENCE_WEST_OFFSET
	var school_east_x: float = SCHOOL_CENTER.x + SCHOOL_FENCE_EAST_OFFSET
	var school_south_z: float = SCHOOL_CENTER.z + SCHOOL_FENCE_SOUTH_OFFSET
	var school_north_z: float = SCHOOL_CENTER.z + SCHOOL_FENCE_NORTH_OFFSET
	_fence_run_x(root, body, school_west_x, school_east_x, school_south_z)
	_fence_run_x(root, body, school_west_x, school_east_x, school_north_z)
	_fence_run_z(root, body, school_north_z, school_south_z, school_east_x)
	_fence_run_z(
		root, body, school_north_z, school_south_z, school_west_x,
		[Vector2(school_south_z - SCHOOL_FENCE_WEST_GATE_WIDTH, school_south_z)]
	)
	
	var dark_wood: StandardMaterial3D = BuildingKit.flat_material(Color(0.30, 0.18, 0.09))
	var tan_wood: StandardMaterial3D = BuildingKit.flat_material(Color(0.66, 0.47, 0.26))
	_build_school_sign(
		root, Vector3(BUILDING_CENTER.x, 3.40, BUILDING_CENTER.z + 6.90), 0.0, dark_wood, tan_wood
	)
	
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20261019
	for i: int in 8:
		var tree: Node3D = ModelLibrary.nature("tree_common_1").instantiate() as Node3D
		if tree != null:
			var angle: float = i * TAU / 8.0
			var tree_pos: Vector3 = SCHOOL_CENTER + Vector3(sin(angle) * 18.0, 0.0, cos(angle) * 18.0)
			if not _road_clear(tree_pos):
				tree.free()
				continue
			if _in_arrival_camera_corridor(tree_pos):
				tree.free()
				continue
			tree.position = tree_pos
			tree.rotation.y = rng.randf_range(0.0, TAU)
			tree.scale = Vector3.ONE * rng.randf_range(0.9, 1.3)
			root.add_child(tree)
			_add_solid_nature_collider(tree, "tree_common_1")
	
	var school_plants: Array[Dictionary] = [
		{"key": "fern", "pos": Vector3(5.8, 0.0, -131.4), "yaw": 0.4, "scale": 0.8},
		{"key": "plant", "pos": Vector3(7.2, 0.0, -131.8), "yaw": 1.9, "scale": 0.7},
		{"key": "plant", "pos": Vector3(15.4, 0.0, -131.8), "yaw": 0.9, "scale": 0.7},
		{"key": "fern", "pos": Vector3(16.4, 0.0, -131.4), "yaw": 2.6, "scale": 0.8},
		{"key": "flower_group", "pos": Vector3(8.4, 0.0, -129.3), "yaw": 0.2, "scale": 0.55},
		{"key": "flower_group", "pos": Vector3(13.6, 0.0, -129.3), "yaw": 1.2, "scale": 0.55},
	]
	for entry: Dictionary in school_plants:
		var veg_pos: Vector3 = entry["pos"] as Vector3
		if not _road_clear(veg_pos) or _in_arrival_camera_corridor(veg_pos):
			continue
		var veg: Node3D = ModelLibrary.nature(str(entry["key"])).instantiate() as Node3D
		if veg == null:
			continue
		veg.position = veg_pos
		veg.rotation.y = float(entry["yaw"])
		veg.scale = Vector3.ONE * float(entry["scale"])
		root.add_child(veg)


func _build_school_veranda(parent: Node3D, body: StaticBody3D, centre: Vector3) -> void:
	var timber: StandardMaterial3D = BuildingKit.timber_material()
	var stone: StandardMaterial3D = BuildingKit.stone_material()
	var tile: BaseMaterial3D = ModelLibrary.material_for_texture(
		ModelLibrary.village("roof_6x8"), "T_RoundTiles_BaseColor.png"
	)
	var roof_tile: BaseMaterial3D = null
	if tile != null:
		# A 12.4 x 3.64 m box would otherwise stretch one texture tile across the whole canopy.
		# Duplicated so the building's own roof keeps its original UV scale.
		roof_tile = tile.duplicate() as BaseMaterial3D
		roof_tile.uv1_scale = Vector3(5.2, 2.0, 1.0)
	if roof_tile == null:
		roof_tile = BuildingKit.flat_material(Color(0.62, 0.30, 0.20))
	
	# Deck: six 2 m tiles across and two deep, from the wall face out to z = centre.z + 7. It is
	# 3 cm above the ground and 2 cm above the playground paving, so no face z-fights.
	for cell_x: int in 6:
		for cell_z: int in 2:
			_place_piece(
				parent, "floor_wood_dark",
				centre + Vector3(cell_x * 2.0 - 5.0, 0.03, cell_z * 2.0 + 4.0), 0.0
			)
	
	BuildingKit._box(
		parent, "SchoolVerandaCurb", centre + Vector3(0.0, 0.04, 7.02),
		Vector3(12.0, 0.08, 0.12), stone
	)
	
	var post_offsets: Array[float] = [-5.2, -2.8, 2.8, 5.2]
	for index: int in post_offsets.size():
		var post_x: float = centre.x + post_offsets[index]
		BuildingKit._box(
			parent, "SchoolVerandaPost%d" % (index + 1),
			Vector3(post_x, 1.65, centre.z + 6.5),
			Vector3(0.26, 3.30, 0.26), timber, body
		)
		BuildingKit._box(
			parent, "SchoolVerandaCapital%d" % (index + 1),
			Vector3(post_x, 3.24, centre.z + 6.5),
			Vector3(0.40, 0.12, 0.40), timber
		)
	
	# The lean-to slab: 0.60 m fall over 3.6 m (9.5 degrees), attached under the wall head.
	var pitch: float = atan2(0.60, 3.6)
	var slab: MeshInstance3D = BuildingKit._box(
		parent, "SchoolVerandaRoof", centre + Vector3(0.0, 3.65, 5.0),
		Vector3(12.4, 0.14, 3.65), roof_tile
	)
	slab.rotation.x = pitch
	# Timber fascia beam along the low edge, and a barge on each side so the slab reads as a
	# finished roof rather than a floating board.
	BuildingKit._box(
		parent, "SchoolVerandaFascia", centre + Vector3(0.0, 3.30, 6.78),
		Vector3(12.5, 0.26, 0.16), timber
	)
	for side: float in [-1.0, 1.0]:
		var barge: MeshInstance3D = BuildingKit._box(
			parent, "SchoolVerandaBarge%s" % ("West" if side < 0.0 else "East"),
			centre + Vector3(side * 6.22, 3.50, 5.0),
			Vector3(0.16, 0.22, 3.65), timber
		)
		barge.rotation.x = pitch
	# Back beam against the wall and five rafters under the slab: the structure the corridor is
	# actually carried by, seen from below as the learner walks in.
	BuildingKit._box(
		parent, "SchoolVerandaBackBeam", centre + Vector3(0.0, 3.90, 3.28),
		Vector3(12.4, 0.14, 0.16), timber
	)
	for index: int in 5:
		var rafter_x: float = centre.x + (float(index) - 2.0) * 2.3
		var rafter: MeshInstance3D = BuildingKit._box(
			parent, "SchoolVerandaRafter%d" % (index + 1),
			Vector3(rafter_x, 3.4995, centre.z + 5.0),
			Vector3(0.12, 0.16, 3.65), timber
		)
		rafter.rotation.x = pitch


func _build_school_flagpole(parent: Node3D, body: StaticBody3D, base: Vector3) -> void:
	var pole_root: Node3D = Node3D.new()
	pole_root.name = "SchoolFlagpole"
	pole_root.position = base
	parent.add_child(pole_root)
	
	var metal: StandardMaterial3D = BuildingKit.flat_material(Color(0.84, 0.85, 0.82))
	var stone: StandardMaterial3D = BuildingKit.stone_material()
	BuildingKit._box(
		pole_root, "FlagpoleFooting", Vector3(0.0, 0.10, 0.0),
		Vector3(0.56, 0.20, 0.56), stone
	)
	var pole_mesh: CylinderMesh = CylinderMesh.new()
	pole_mesh.top_radius = 0.045
	pole_mesh.bottom_radius = 0.065
	pole_mesh.height = 5.2
	pole_mesh.radial_segments = 8
	pole_mesh.rings = 1
	var pole: MeshInstance3D = MeshInstance3D.new()
	pole.name = "Flagpole"
	pole.mesh = pole_mesh
	pole.material_override = metal
	pole.position = Vector3(0.0, 2.6, 0.0)
	pole_root.add_child(pole)
	BuildingKit.local_box(
		body, pole_root, AABB(Vector3(-0.10, 0.0, -0.10), Vector3(0.20, 5.2, 0.20))
	)
	var finial: SphereMesh = SphereMesh.new()
	finial.radius = 0.09
	finial.height = 0.18
	finial.radial_segments = 8
	finial.rings = 4
	var ball: MeshInstance3D = MeshInstance3D.new()
	ball.name = "FlagpoleFinial"
	ball.mesh = finial
	ball.material_override = metal
	ball.position = Vector3(0.0, 5.25, 0.0)
	pole_root.add_child(ball)
	
	var blue: StandardMaterial3D = BuildingKit.flat_material(Color(0.14, 0.28, 0.62))
	var red: StandardMaterial3D = BuildingKit.flat_material(Color(0.78, 0.16, 0.18))
	var white: StandardMaterial3D = BuildingKit.flat_material(Color(0.95, 0.95, 0.92))
	white.cull_mode = BaseMaterial3D.CULL_DISABLED
	var hoist_x: float = 0.07
	var cloth_mid_x: float = hoist_x + 0.625
	BuildingKit._box(
		pole_root, "FlagBlue", Vector3(cloth_mid_x, 4.88, 0.0),
		Vector3(1.25, 0.36, 0.02), blue
	)
	BuildingKit._box(
		pole_root, "FlagRed", Vector3(cloth_mid_x, 4.52, 0.0),
		Vector3(1.25, 0.36, 0.02), red
	)
	var hoist_tool: SurfaceTool = SurfaceTool.new()
	hoist_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	hoist_tool.set_normal(Vector3(0.0, 0.0, 1.0))
	for point: Vector3 in [
		Vector3(hoist_x, 4.34, 0.02),
		Vector3(hoist_x, 5.06, 0.02),
		Vector3(hoist_x + 0.46, 4.70, 0.02),
	]:
		hoist_tool.add_vertex(point)
	var hoist: MeshInstance3D = MeshInstance3D.new()
	hoist.name = "FlagHoist"
	hoist.mesh = hoist_tool.commit()
	hoist.material_override = white
	pole_root.add_child(hoist)


func _build_school_sign(
	parent: Node3D, centre: Vector3, yaw: float,
	dark_wood: StandardMaterial3D, tan_wood: StandardMaterial3D
) -> void:
	var backing: MeshInstance3D = MeshInstance3D.new()
	backing.name = "SchoolSignBacking"
	var backing_mesh: BoxMesh = BoxMesh.new()
	backing_mesh.size = Vector3(5.60, 0.86, 0.07)
	backing.mesh = backing_mesh
	backing.material_override = dark_wood
	backing.position = centre
	parent.add_child(backing)
	
	var face: MeshInstance3D = MeshInstance3D.new()
	face.name = "SchoolSignFace"
	var face_mesh: BoxMesh = BoxMesh.new()
	face_mesh.size = Vector3(5.44, 0.72, 0.09)
	face.mesh = face_mesh
	face.material_override = tan_wood
	face.position = centre
	face.rotation.y = yaw
	face.translate(Vector3(0.0, 0.0, 0.02))
	parent.add_child(face)
	
	var label: Label3D = Label3D.new()
	label.name = "SchoolSignLabel"
	label.text = "SCHOOL"
	label.font_size = 88
	label.pixel_size = 0.0055
	label.outline_size = 22
	label.modulate = Color(1, 1, 1)
	label.outline_modulate = Color(0.15, 0.1, 0.06)
	label.rotation.y = yaw
	label.position = face.position + Vector3(0.0, 0.13, 0.065)
	parent.add_child(label)
	
	var sub_label: Label3D = Label3D.new()
	sub_label.name = "SchoolSignSubLabel"
	sub_label.text = "ELEMENTARY"
	sub_label.font_size = 34
	sub_label.pixel_size = 0.0055
	sub_label.outline_size = 12
	sub_label.modulate = Color(1, 0.96, 0.82)
	sub_label.outline_modulate = Color(0.15, 0.1, 0.06)
	sub_label.rotation.y = yaw
	sub_label.position = face.position + Vector3(0.0, -0.27, 0.065)
	parent.add_child(sub_label)




func _setup_markers() -> void:
	var root: Node3D = _node("Markers")
	var dark_wood: StandardMaterial3D = BuildingKit.flat_material(Color(0.30, 0.18, 0.09))
	var tan_wood: StandardMaterial3D = BuildingKit.flat_material(Color(0.66, 0.47, 0.26))
	for spec: Dictionary in LOCATION_MARKERS:
		var anchor: Vector3 = spec.get("anchor", Vector3.ZERO) as Vector3
		var board_width: float = spec.get("width", 1.70) as float
		var board_height: float = spec.get("height", 0.64) as float
		var post_height: float = spec.get("post_height", 2.25) as float
		var node: Node3D = Node3D.new()
		node.name = "Marker_%s" % str(spec.get("id", ""))
		root.add_child(node)
		_build_signpost(
			node, anchor, dark_wood, tan_wood,
			str(spec.get("title", "")), str(spec.get("subtitle", "")),
			board_width, board_height, post_height
		)
		var entry: Dictionary = spec.duplicate()
		entry["node"] = node
		entry["ring"] = _find_child_named(node, "MarkerRing")
		entry["prompt"] = _find_child_named(node, "MarkerPrompt")
		_markers.append(entry)
	if not _markers.is_empty():
		var first: Dictionary = _markers[0]
		_marker_prompt = first.get("prompt", null) as Label3D
		_marker_ring = first.get("ring", null) as MeshInstance3D
func _marker_prompt_text() -> String:
	return "TAP ENTER" if OS.has_feature("mobile") else "PRESS E"
func _build_signpost(
	parent: Node3D,
	anchor: Vector3,
	dark_wood: StandardMaterial3D,
	tan_wood: StandardMaterial3D,
	title: String,
	subtitle: String,
	board_width: float,
	board_height: float,
	post_height: float
) -> void:
	var post: MeshInstance3D = MeshInstance3D.new()
	post.name = "MarkerPost"
	var post_mesh: CylinderMesh = CylinderMesh.new()
	post_mesh.top_radius = 0.075
	post_mesh.bottom_radius = 0.105
	post_mesh.height = post_height
	post_mesh.radial_segments = 8
	post_mesh.rings = 1
	post.mesh = post_mesh
	post.material_override = dark_wood
	# Sat back from the board: with the post centred on the anchor its front face landed
	# ahead of the plank and cut the lettering in half.
	post.position = anchor + Vector3(0.0, post_height * 0.5, -post_height * 0.0533)
	parent.add_child(post)
	# Four-sided cap, which reads as the chamfered top of a hand-cut post.
	var cap: MeshInstance3D = MeshInstance3D.new()
	var cap_mesh: CylinderMesh = CylinderMesh.new()
	cap_mesh.top_radius = 0.0
	cap_mesh.bottom_radius = 0.135
	cap_mesh.height = 0.16
	cap_mesh.radial_segments = 4
	cap.mesh = cap_mesh
	cap.material_override = dark_wood
	cap.position = post.position + Vector3(0.0, 1.205, 0.0)
	cap.rotation.y = PI * 0.25
	parent.add_child(cap)
	# Framed plank: a wider, thinner dark board behind a warm tan face. That is how the
	# reference art gets a carved rim and visible plank edge without a nine-patch.
	var backing: MeshInstance3D = MeshInstance3D.new()
	backing.name = "MarkerBacking"
	var backing_mesh: BoxMesh = BoxMesh.new()
	backing_mesh.size = Vector3(board_width + 0.14, board_height + 0.14, 0.07)
	backing.mesh = backing_mesh
	backing.material_override = dark_wood
	backing.position = anchor + Vector3(0.0, post_height + 0.12, -0.045)
	parent.add_child(backing)
	var face: MeshInstance3D = MeshInstance3D.new()
	face.name = "MarkerFace"
	var face_mesh: BoxMesh = BoxMesh.new()
	face_mesh.size = Vector3(board_width, board_height, 0.09)
	face.mesh = face_mesh
	face.material_override = tan_wood
	face.position = anchor + Vector3(0.0, post_height + 0.12, 0.02)
	parent.add_child(face)
	# Two braces, so the plank is carried rather than floating on the post.
	for side: float in [-1.0, 1.0]:
		var brace: MeshInstance3D = MeshInstance3D.new()
		brace.name = "MarkerBrace%s" % ("A" if side < 0.0 else "B")
		var brace_mesh: BoxMesh = BoxMesh.new()
		brace_mesh.size = Vector3(0.065, 0.50, 0.065)
		brace.mesh = brace_mesh
		brace.material_override = dark_wood
		brace.position = anchor + Vector3(side * 0.19, post_height - 0.47, -0.02)
		# Leans outward from the post up to the underside of the plank.
		brace.rotation.z = -side * 0.62
		parent.add_child(brace)
	# Glowing gold ring: the same "active destination" cue the reference art uses on the
	# map's destination strip, here marking the place the learner can enter.
	_marker_ring = MeshInstance3D.new()
	_marker_ring.name = "MarkerRing"
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 1.15
	torus.outer_radius = 1.34
	torus.rings = 24
	_marker_ring.mesh = torus
	var ring_material: StandardMaterial3D = StandardMaterial3D.new()
	ring_material.albedo_color = Color(1.0, 0.82, 0.25)
	ring_material.emission_enabled = true
	ring_material.emission = Color(1.0, 0.75, 0.2)
	ring_material.emission_energy_multiplier = 1.4
	ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_marker_ring.material_override = ring_material
	_marker_ring.position = anchor + Vector3(0.0, 0.06, 0.0)
	parent.add_child(_marker_ring)
	var plate: Label3D = Label3D.new()
	plate.name = "MarkerPlate"
	plate.text = "%s\n%s" % [title, subtitle]
	plate.font_size = 44
	plate.pixel_size = 0.004
	plate.outline_size = 16
	plate.modulate = Color(1, 1, 1)
	plate.outline_modulate = Color(0.15, 0.1, 0.06)
	plate.position = anchor + Vector3(0.0, post_height + 0.12, 0.075)
	parent.add_child(plate)
	var prompt: Label3D = Label3D.new()
	prompt.name = "MarkerPrompt"
	prompt.text = _marker_prompt_text()
	prompt.font_size = 40
	prompt.pixel_size = 0.004
	prompt.outline_size = 16
	prompt.modulate = Color(1.0, 0.92, 0.55)
	prompt.outline_modulate = Color(0.15, 0.1, 0.06)
	prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prompt.position = anchor + Vector3(0.0, post_height + 1.05, 0.0)
	prompt.visible = false
	parent.add_child(prompt)
func _setup_overlay() -> void:
	_overlay = ActivityOverlay3D.new()
	_overlay.name = "ActivityOverlay"
	_overlay.closed.connect(_on_overlay_closed)
	add_child(_overlay)

## Takes the village chrome down while an overlay owns the screen and puts it back when the
## learner returns. The controls stay alive and disabled -- only their drawing is switched
## off -- so every existing input guard and restore path still applies.
func _set_hud_visible(is_visible: bool) -> void:
	if _hud == null or not is_instance_valid(_hud):
		return
	_hud.visible = is_visible


func _on_overlay_closed() -> void:
	_set_hud_visible(true)
	if _touch_pad != null:
		_touch_pad.release_all()
		_touch_pad.input_enabled = true
	if _camera_control != null:
		_camera_control.release_all()
		_camera_control.input_enabled = true
	if _run_button != null:
		_run_button.disabled = false
	if _walk_button != null:
		_walk_button.disabled = false
	if _jump_button != null:
		_jump_button.disabled = false
	if _open_button != null:
		_open_button.disabled = false
	if _home_button != null:
		_home_button.disabled = false
	if _reset_button != null:
		_reset_button.disabled = false
	if _player == null:
		return
	_player.control_enabled = true
	_player.simulate_physics = true
	_player.external_direction = Vector2.ZERO
	_player.external_jump = false
	_player.external_walk = false
	_player.external_sprint = false
	if _walk_button != null:
		_walk_button.set_pressed_no_signal(false)
	if _run_button != null:
		_run_button.set_pressed_no_signal(false)
	_player.velocity = Vector3.ZERO
	print("VillageWorld: activity overlay closed; village restored, player at %s" % str(
		_player.global_position
	))
const BuildingKit = preload("res://scripts/gameplay/building/building_kit.gd")
const LOCATION_MARKERS: Array[Dictionary] = [
	{
		"id": HOME_LOCATION_ID,
		"title": "HOME",
		"subtitle": "Day 1",
		"anchor": COTTAGE + DOOR_CELL + Vector3(-2.4, 0.0, 4.6),
		"width": 1.70,
		"height": 0.64,
		"post_height": 2.25,
	},
	{
		# The Road stop is a waypoint with no building: its post stands on the west shoulder,
		# outside `ROAD_KEEP_CLEAR`, on the opposite side of the street from Home.
		"id": ROAD_LOCATION_ID,
		"title": "ROAD",
		"subtitle": "Day 2",
		"anchor": Vector3(-(ROAD_HALF_WIDTH + 2.3), 0.0, SITE_ROAD.z),
		"width": 1.70,
		"height": 0.64,
		"post_height": 2.25,
	},
	{
		"id": CHURCH_LOCATION_ID,
		"title": "CHURCH",
		"subtitle": "Day 3",
		"anchor": Vector3(CHURCH_CENTER.x + 2.4, 0.0, CHURCH_CENTER.z + 8.6),
		"width": 1.70,
		"height": 0.64,
		"post_height": 2.25,
	},
	{
		"id": STORE_LOCATION_ID,
		"title": "SARI-SARI STORE",
		"subtitle": "Day 4",
		"anchor": Vector3(STORE.x - 6.0, 0.0, STORE.z),
		"camera_look": Vector3(2.4, 0.0, 0.0),
		"width": STORE_SIGN_WIDTH,
		"height": 0.78,
		"post_height": 2.60,
	},
	{
		"id": FARM_LOCATION_ID,
		"title": "FARM",
		"subtitle": "Day 5",
		"anchor": Vector3(SITE_FARM.x + 1.4, 0.0, SITE_FARM.z + 3.6),
		"width": 1.70,
		"height": 0.64,
		"post_height": 2.25,
	},
	{
		# Gymnasium: double door on the south wall at z = SITE_GYMNASIUM.z + 6.0, and the post
		# 4.6 m further out and 2.4 m west of the west leaf -- toward the street.
		"id": GYMNASIUM_LOCATION_ID,
		"title": "GYMNASIUM",
		"subtitle": "Day 6",
		"anchor": Vector3(SITE_GYMNASIUM.x - 2.4, 0.0, SITE_GYMNASIUM.z + 10.6),
		"width": 2.20,
		"height": 0.72,
		"post_height": 2.40,
	},
	{
		"id": LIBCUACAN_COLD_SPRING_LOCATION_ID,
		"title": "LIBUACAN COLD SPRING",
		"subtitle": "Day 7",
		"anchor": Vector3(SITE_COLD_SPRING.x + 6.5, 0.0, SITE_COLD_SPRING.z),
		"width": 3.60,
		"height": 0.78,
		"post_height": 2.60,
	},
	{
		"id": SCHOOL_LOCATION_ID,
		"title": "SCHOOL",
		"subtitle": "Day 8",
		"anchor": Vector3(SITE_SCHOOL.x - 2.4, 0.0, SITE_SCHOOL.z + 13.0),
		"width": 1.70,
		"height": 0.64,
		"post_height": 2.25,
	},
]
var _markers: Array[Dictionary] = []
var _active_marker: Dictionary = {}
func active_marker_id() -> String:
	return str(_active_marker.get("id", ""))
func marker_anchor(location_id: String) -> Vector3:
	for entry: Dictionary in _markers:
		if str(entry.get("id", "")) == location_id:
			return entry.get("anchor", Vector3.ZERO) as Vector3
	return Vector3.ZERO
## The camera pose a marker asks for, or the default pose when it asks for nothing.
## Read from `LOCATION_MARKERS` so a location's framing travels with its anchor.
func _camera_framing(location_id: String) -> Dictionary:
	for spec: Dictionary in LOCATION_MARKERS:
		if str(spec.get("id", "")) == location_id:
			return {
				"offset": spec.get("camera_offset", CAMERA_DEFAULT_OFFSET) as Vector3,
				"look": spec.get("camera_look", CAMERA_DEFAULT_LOOK) as Vector3,
			}
	return {"offset": CAMERA_DEFAULT_OFFSET, "look": CAMERA_DEFAULT_LOOK}
func apply_camera_framing(location_id: String) -> void:
	if _camera_rig == null:
		return
	var framing: Dictionary = _camera_framing(location_id)
	_camera_rig.offset = framing.get("offset", CAMERA_DEFAULT_OFFSET) as Vector3
	_camera_rig.look_offset = framing.get("look", CAMERA_DEFAULT_LOOK) as Vector3


## The prompt for one destination, e.g. "E - ENTER HOME". Naming the place, not just the key,
## is what tells a Grade 3 learner what pressing it will do before they press it.
func _enter_prompt_text(title: String) -> String:
	var key_hint: String = "TAP" if OS.has_feature("mobile") else "E"
	return "%s - ENTER %s" % [key_hint, title.to_upper()]


## Points both prompts at the marker the learner is standing at: the floating signpost label
## and the HUD line. Called when the active marker changes, so the text always names the
## place the interaction will open.
func _update_prompt_texts(entry: Dictionary) -> void:
	var title: String = str(entry.get("title", ""))
	if title.is_empty():
		return
	var marker_prompt: Variant = entry.get("prompt", null)
	if marker_prompt is Label3D:
		(marker_prompt as Label3D).text = _enter_prompt_text(title)
	if _prompt != null:
		_prompt.text = _enter_prompt_text(title)
## Returns true while the learner is standing in a marker's ring. Also drives that marker's
## prompt and pulse, and the shared ENTER button.
func _update_interaction() -> bool:
	var closest: Dictionary = {}
	var closest_distance: float = INTERACT_RANGE
	for entry: Dictionary in _markers:
		var anchor: Vector3 = entry.get("anchor", Vector3.ZERO) as Vector3
		var distance: float = _player.global_position.distance_to(anchor)
		if distance > closest_distance:
			continue
		closest_distance = distance
		closest = entry
	var near: bool = not closest.is_empty()
	var previous: Dictionary = _active_marker
	_active_marker = closest
	if str(closest.get("id", "")) != str(previous.get("id", "")):
		apply_camera_framing(str(closest.get("id", "")))
		_update_prompt_texts(closest)
	# Also the current home of the shared prompt and ring nodes, so opening an activity can
	# take the prompt down without knowing which marker it came from.
	_marker_prompt = closest.get("prompt", null) as Label3D
	_marker_ring = closest.get("ring", null) as MeshInstance3D
	# Every marker's prompt follows its own ring, so two destinations in range cannot leave two
	# interaction labels floating in the village.
	for entry: Dictionary in _markers:
		var ring: Variant = entry.get("ring", null)
		if ring is MeshInstance3D:
			var pulse: float = 1.0 + 0.08 * sin(Time.get_ticks_msec() * 0.004)
			(ring as MeshInstance3D).scale = Vector3(pulse, 1.0, pulse)
		var prompt: Variant = entry.get("prompt", null)
		if prompt is Label3D:
			(prompt as Label3D).visible = entry == closest
	if _open_button != null:
		_open_button.visible = near
	if _prompt != null:
		_prompt.visible = near
	if near and not (_overlay != null and _overlay.is_open()):
		var jump_pressed: bool = Input.is_action_just_pressed("jump")
		if Input.is_action_just_pressed("interact") and not jump_pressed:
			_open_active_marker()
	return near
func _open_active_marker() -> void:
	if _overlay == null or _active_marker.is_empty():
		return
	var location_id: String = str(_active_marker.get("id", ""))
	if not GameState.progression().can_start_session(location_id, GameState.unlocked_locations):
		push_warning("VillageWorld: '%s' is locked on this profile." % location_id)
		return
	if _overlay.open(location_id):
		_player.control_enabled = false
		_player.simulate_physics = false
		_player.external_direction = Vector2.ZERO
		_player.external_jump = false
		_clear_movement_modes()
		_stop_touch_movement()
		# The overlay owns the screen now; the village chrome was competing with it.
		_set_hud_visible(false)
		if _marker_prompt != null:
			_marker_prompt.visible = false
		if _open_button != null:
			_open_button.visible = false
		if _prompt != null:
			_prompt.visible = false
		print("VillageWorld: opened activity overlay for '%s' at %s" % [
			location_id, str(_player.global_position),
		])
func _open_button_pressed() -> void:
	_open_active_marker()
func _on_jump_pressed() -> void:
	if _player == null:
		return
	if _overlay != null and _overlay.is_open():
		return
	_player.request_jump()
func _on_run_toggled(pressed: bool) -> void:
	if _player != null:
		_player.external_sprint = pressed
		# RUN wins over WALK: turning sprint on hands the walk toggle back so the two can never
		# both be lit, and the player's speed is always the one the lit button says.
		if pressed:
			_clear_walk_toggle()
func _on_walk_toggled(pressed: bool) -> void:
	if _player != null:
		_player.external_walk = pressed
	if pressed and _run_button != null:
		_run_button.set_pressed_no_signal(false)
		if _player != null:
			_player.external_sprint = false
## Switches the walk toggle off without emitting `toggled`, so the mutual-exclusion handlers
## cannot recurse into each other.
func _clear_walk_toggle() -> void:
	if _walk_button != null:
		_walk_button.set_pressed_no_signal(false)
	if _player != null:
		_player.external_walk = false
## Drops both temporary movement modes without changing the default 5.0 m/s travel speed.
func _clear_movement_modes() -> void:
	if _player != null:
		_player.external_walk = false
		_player.external_sprint = false
	if _walk_button != null:
		_walk_button.set_pressed_no_signal(false)
	if _run_button != null:
		_run_button.set_pressed_no_signal(false)
func _on_home_pressed() -> void:
	if _overlay != null and _overlay.is_open():
		return
	_return_to_hub()
func _return_to_hub() -> void:
	if get_tree() == null or get_tree().current_scene != self:
		return
	if SceneRouter.is_changing_scene():
		return
	if _overlay != null and _overlay.is_open():
		return
	_stop_touch_movement()
	if _player != null:
		_player.control_enabled = false
		_player.external_direction = Vector2.ZERO
	if not SceneRouter.goto_scene(PLAYER_HUB_SCENE):
		_restore_after_failed_navigation()
## Undoes the stand-down from `_return_to_hub()` when the router could not start the change.
## The village is still the current scene in that case, so it has to remain playable.
func _restore_after_failed_navigation() -> void:
	if _touch_pad != null:
		_touch_pad.input_enabled = true
	if _camera_control != null:
		_camera_control.release_all()
		_camera_control.input_enabled = true
	if _run_button != null:
		_run_button.disabled = false
	if _walk_button != null:
		_walk_button.disabled = false
	if _jump_button != null:
		_jump_button.disabled = false
	if _open_button != null:
		_open_button.disabled = false
	if _reset_button != null:
		_reset_button.disabled = false
	if _home_button != null:
		_home_button.disabled = false
	if _player != null:
		_player.control_enabled = true
func _on_back_requested() -> void:
	if get_tree() == null or get_tree().current_scene != self:
		return
	if SceneRouter.is_changing_scene():
		return
	if _overlay != null and _overlay.is_open():
		_overlay.close()
		return
	_return_to_hub()
## Android sends the go-back request as a window notification. The engine only quits on it
## while `quit_on_go_back` is true, which `_ready()` disables for this scene.
func _notification(what: int) -> void:
	if hub_mode:
		return
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_on_back_requested()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		# Losing focus is a movement stop: drop the held direction and both temporary gears.
		_clear_movement_modes()
		if _player != null:
			_player.external_direction = Vector2.ZERO
func _unhandled_input(event: InputEvent) -> void:
	if hub_mode:
		return
	if event.is_action_pressed("ui_cancel"):
		_on_back_requested()
		get_viewport().set_input_as_handled()
func _on_touch_direction_changed(direction: Vector2) -> void:
	if _player == null:
		return
	if _overlay != null and _overlay.is_open():
		return
	_player.external_direction = direction
## A right-thumb drag reaches the rig as a pixel delta. The rig owns the sensitivity and the
## vertical clamp, so the HUD does not have to know the camera's limits.
func _on_camera_look(delta: Vector2) -> void:
	if _camera_rig == null:
		return
	if _overlay != null and _overlay.is_open():
		return
	_camera_rig.look_by_pixels(delta)
## RESET is a camera action only. It does not move the avatar, change its facing, or leave the
## location; it puts the view back behind the character where it already stands.
func _on_reset_camera_pressed() -> void:
	if _camera_rig == null:
		return
	if _overlay != null and _overlay.is_open():
		return
	_camera_rig.reset_behind()
func _stop_touch_movement() -> void:
	if _touch_pad != null:
		_touch_pad.release_all()
		_touch_pad.input_enabled = false
	if _camera_control != null:
		_camera_control.release_all()
		_camera_control.input_enabled = false
	# A forced stop (overlay, scene change, home) also drops the temporary walk/sprint modes, so
	# the child never resumes in a gear they no longer chose.
	_clear_movement_modes()
	if _run_button != null:
		_run_button.disabled = true
	if _walk_button != null:
		_walk_button.disabled = true
	if _jump_button != null:
		_jump_button.disabled = true
	if _open_button != null:
		_open_button.disabled = true
	if _home_button != null:
		_home_button.disabled = true
	if _reset_button != null:
		_reset_button.disabled = true
	if _player != null:
		_player.external_direction = Vector2.ZERO
# --- HUD --------------------------------------------------------------------
func _setup_hud() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "HUD"
	add_child(layer)
	_hud = Control.new()
	_hud.name = "HUDRoot"
	UIKit.full_rect(_hud)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_hud)
	# Picks up the project's shared theme and its viewport-derived scale factor, so the
	# prototype's chrome matches the 2D screens instead of inventing a second scale rule.
	UIKit.begin_for(_hud)
	_title = Label.new()
	_title.name = "WelcomeTitle"
	_title.text = _welcome_text()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", UIKit.sfont(HUD_WELCOME_FONT))
	_title.add_theme_color_override("font_color", Color(1, 1, 1))
	_title.add_theme_color_override("font_outline_color", Color(0.2, 0.12, 0.06))
	_title.add_theme_constant_override("outline_size", 8)
	# Safety net for a pathological legacy name that cannot fit even at the readable floor: the
	# line is trimmed with an ellipsis inside its own band instead of drawing under the HUD.
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.clip_text = true
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_brand = Label.new()
	_brand.name = "BrandLabel"
	_brand.text = HUD_BRAND_TEXT
	_brand.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_brand.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_brand.add_theme_font_size_override(
		"font_size", maxi(HUD_BRAND_FONT, int(round(float(HUD_BRAND_FONT) * UIKit.scale)))
	)
	_brand.add_theme_color_override("font_color", Color(1.0, 0.91, 0.60))
	_brand.add_theme_color_override("font_outline_color", Color(0.2, 0.12, 0.06))
	_brand.add_theme_constant_override("outline_size", 4)
	_brand.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# The heading keeps the original 4..58 band; the top-right HOME / RESET controls sit in
	# the clear band below it, with no desktop control legend between them.
	var heading: VBoxContainer = VBoxContainer.new()
	heading.name = "Heading"
	heading.set_anchors_preset(Control.PRESET_TOP_WIDE)
	heading.offset_top = UIKit.px(HUD_TITLE_TOP)
	heading.offset_bottom = UIKit.px(HUD_TITLE_BOTTOM)
	heading.alignment = BoxContainer.ALIGNMENT_CENTER
	heading.add_theme_constant_override("separation", 0)
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading.add_child(_title)
	heading.add_child(_brand)
	_hud.add_child(heading)
	# Renaming the child in Settings, loading another save or starting a new profile updates
	# this heading in place: the village never has to reload to show the right name.
	GameState.profile_changed.connect(_refresh_welcome_heading)
	_prompt = Label.new()
	_prompt.text = _action_prompt_text()
	_prompt.visible = false
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	# Its own band above the bottom edge. Anchored with the preset's zero offsets it sat at the
	# bottom edge itself, i.e. off the visible canvas entirely.
	_prompt.offset_top = -UIKit.px(52.0)
	_prompt.offset_bottom = -UIKit.px(20.0)
	_prompt.add_theme_font_size_override("font_size", UIKit.sfont(28))
	_prompt.add_theme_color_override("font_color", Color(1.0, 0.93, 0.6))
	_prompt.add_theme_color_override("font_outline_color", Color(0.2, 0.12, 0.06))
	_prompt.add_theme_constant_override("outline_size", 8)
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_prompt)
	# TEMPORARY: a visible marker whenever review mode is active, so an open village can
	# never be mistaken for real progression.
	if ActivityReviewMode.is_enabled():
		_hud.add_child(_build_testing_banner())
	# The look control owns the right half of empty screen. It is invisible and never
	# intercepts GUI picking; the pad and the buttons are registered as reserved rects below.
	_camera_control = TouchCameraControl.new()
	_camera_control.name = "CameraLook"
	UIKit.full_rect(_camera_control)
	_camera_control.look.connect(_on_camera_look)
	_hud.add_child(_camera_control)
	# The movement pad. Added before the action buttons so the reading order matches the
	# screen: walk on the left, act on the right.
	_touch_pad = TouchDirectionPad.new()
	_touch_pad.name = "TouchPad"
	_touch_pad.direction_changed.connect(_on_touch_direction_changed)
	_touch_pad.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_hud.add_child(_touch_pad)
	_run_button = Button.new()
	_run_button.name = "RunButton"
	_run_button.text = "RUN"
	_run_button.toggle_mode = true
	_run_button.focus_mode = Control.FOCUS_NONE
	_run_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_run_button.toggled.connect(_on_run_toggled)
	PressFeedback.attach(_run_button)
	_hud.add_child(_run_button)
	_walk_button = Button.new()
	_walk_button.name = "WalkButton"
	_walk_button.text = "WALK"
	_walk_button.toggle_mode = true
	_walk_button.focus_mode = Control.FOCUS_NONE
	_walk_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_walk_button.tooltip_text = "Stroll at 1.2 m/s"
	_walk_button.toggled.connect(_on_walk_toggled)
	PressFeedback.attach(_walk_button)
	_hud.add_child(_walk_button)
	_jump_button = UIKit.button("JUMP", false, Vector2(96.0, 96.0), 20)
	_jump_button.name = "JumpButton"
	_jump_button.focus_mode = Control.FOCUS_NONE
	_jump_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_jump_button.tooltip_text = "Hop"
	_jump_button.button_down.connect(_on_jump_pressed)
	_hud.add_child(_jump_button)
	# Touch equivalent of the E key. Hidden until the learner is actually in the ring, so it
	# never competes with the movement pad for attention.
	_open_button = Button.new()
	_open_button.name = "EnterButton"
	_open_button.text = "ENTER"
	_open_button.visible = false
	_open_button.focus_mode = Control.FOCUS_NONE
	_open_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_open_button.pressed.connect(_open_button_pressed)
	PressFeedback.attach(_open_button, -1, false)
	_hud.add_child(_open_button)
	_home_button = UIKit.button("HOME", false, Vector2(96.0, 96.0), 20)
	_home_button.name = "HomeButton"
	_home_button.focus_mode = Control.FOCUS_NONE
	_home_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_home_button.tooltip_text = "Return to the Player Hub"
	_home_button.pressed.connect(_on_home_pressed)
	_hud.add_child(_home_button)
	_reset_button = UIKit.button("RESET", false, Vector2(96.0, 96.0), 20)
	_reset_button.name = "ResetCameraButton"
	_reset_button.focus_mode = Control.FOCUS_NONE
	_reset_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_reset_button.tooltip_text = "Put the camera back behind the player"
	_reset_button.pressed.connect(_on_reset_camera_pressed)
	_hud.add_child(_reset_button)
	# A drag that begins on any of these belongs to that control, not to the camera. Registered
	# after construction because the rects and visibility are what the hit test reads.
	_camera_control.blocked_controls = [
		_touch_pad, _run_button, _walk_button, _jump_button, _open_button, _home_button,
		_reset_button,
	]


## Informational chip for review mode. It takes no input and is not created at all when
## the switch is off, so the normal HUD is byte-for-byte unchanged.
func _build_testing_banner() -> Control:
	var chip: PanelContainer = PanelContainer.new()
	chip.name = "ActivityReviewBanner"
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.set_anchors_preset(Control.PRESET_TOP_LEFT)
	chip.offset_left = UIKit.px(16.0)
	chip.offset_right = UIKit.px(460.0)
	chip.offset_top = UIKit.px(HUD_TEST_BANNER_TOP)
	chip.offset_bottom = UIKit.px(HUD_TEST_BANNER_BOTTOM)

	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = Color(0.20, 0.11, 0.05, 0.88)
	box.border_color = Color(1.0, 0.84, 0.28)
	box.set_border_width_all(2)
	box.set_corner_radius_all(int(UIKit.px(10.0)))
	box.content_margin_left = UIKit.px(12.0)
	box.content_margin_right = UIKit.px(12.0)
	chip.add_theme_stylebox_override("panel", box)

	var label: Label = Label.new()
	label.text = ActivityReviewMode.BANNER_TEXT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", UIKit.sfont(18))
	label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.45))
	label.add_theme_color_override("font_outline_color", Color(0.15, 0.08, 0.04))
	label.add_theme_constant_override("outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(label)
	return chip


## The child's own saved name, in the HUD's voice. Empty or missing names fall back to the
## neutral welcome, so a legacy save or a fresh profile never shows a blank heading.
func _welcome_text() -> String:
	var stored: String = GameState.player_name.strip_edges()
	if stored.is_empty():
		return HUD_WELCOME_FALLBACK
	return "WELCOME, %s!" % stored.to_upper()


## Re-reads the profile and repaints the heading. Connected to `GameState.profile_changed`.
func _refresh_welcome_heading() -> void:
	if _title == null:
		return
	_title.text = _welcome_text()
	_fit_welcome_heading()


## Shrinks the welcome line only as far as it must to stay inside the safe margins. The entry
## field caps names at 16 characters, but a legacy save can carry a longer one, and the
## heading must never clip or run under the HUD controls at any width.
func _fit_welcome_heading() -> void:
	if _title == null:
		return
	var canvas: Vector2 = get_viewport().get_visible_rect().size
	var available: float = canvas.x - UIKit.safe_inset(canvas.x, true) * 2.0 - UIKit.px(24.0)
	var floor_size: int = UIKit.sfont(18)
	var size: int = UIKit.sfont(HUD_WELCOME_FONT)
	var font: Font = _title.get_theme_font("font")
	if font != null:
		while size > floor_size:
			var width: float = font.get_string_size(
				_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size
			).x
			if width <= available:
				break
			size -= 1
	_title.add_theme_font_size_override("font_size", size)


## The line above the bottom edge while the learner is standing at a signpost. The desktop
## sentence offers both routes; the mobile one names the only control a phone has.
func _action_prompt_text() -> String:
	return "TAP ENTER TO GO IN" if OS.has_feature("mobile") else "PRESS E OR TAP ENTER"


func _apply_hud_layout() -> void:
	if _hud == null:
		return
	_fit_welcome_heading()
	var canvas: Vector2 = get_viewport().get_visible_rect().size
	var target: float = UIKit.touch_size()
	# Clearance grows with the target so the gap stays proportionate: 16 px at the 720p design
	# height, ~24 px on a 480p phone, where the targets themselves are larger.
	var gap: float = maxf(
		UIKit.MIN_CLEARANCE, target * UIKit.MIN_CLEARANCE / UIKit.MIN_TOUCH_PHYSICAL
	)
	var margin_x: float = UIKit.safe_inset(canvas.x, true)
	var margin_y: float = UIKit.safe_inset(canvas.y, false)
	if _touch_pad != null:
		_touch_pad.apply_layout(target, gap)
		var edge: float = _touch_pad.extent()
		_touch_pad.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		_touch_pad.offset_left = margin_x
		_touch_pad.offset_right = margin_x + edge
		_touch_pad.offset_top = -(margin_y + edge)
		_touch_pad.offset_bottom = -margin_y
	var action_right: float = -margin_x
	if _run_button != null:
		_run_button.custom_minimum_size = Vector2(target, target)
		_run_button.add_theme_font_size_override(
			"font_size", maxi(20, int(round(target * 0.26)))
		)
		var run_width: float = maxf(target, _run_button.get_combined_minimum_size().x)
		_run_button.offset_right = action_right
		_run_button.offset_left = action_right - run_width
		_run_button.offset_top = -(margin_y + target)
		_run_button.offset_bottom = -margin_y
		# WALK stacks directly above RUN: same width, same right edge, one clearance between.
		# It adds no width to the action row, so RUN/JUMP/ENTER keep their positions on every
		# aspect ratio.
		if _walk_button != null:
			_walk_button.custom_minimum_size = Vector2(target, target)
			_walk_button.add_theme_font_size_override(
				"font_size", maxi(20, int(round(target * 0.26)))
			)
			var walk_width: float = maxf(target, _walk_button.get_combined_minimum_size().x)
			_walk_button.offset_right = action_right
			_walk_button.offset_left = action_right - walk_width
			_walk_button.offset_top = -(margin_y + target * 2.0 + gap)
			_walk_button.offset_bottom = -(margin_y + target + gap)
		action_right -= run_width + gap
	if _open_button != null:
		_open_button.custom_minimum_size = Vector2(target, target)
		_open_button.add_theme_font_size_override(
			"font_size", maxi(20, int(round(target * 0.26)))
		)
		var enter_width: float = maxf(target, _open_button.get_combined_minimum_size().x)
		_open_button.offset_right = action_right
		_open_button.offset_left = action_right - enter_width
		_open_button.offset_top = -(margin_y + target)
		_open_button.offset_bottom = -margin_y
		action_right -= enter_width + gap
	if _jump_button != null:
		_jump_button.custom_minimum_size = Vector2(target, target)
		_jump_button.add_theme_font_size_override(
			"font_size", maxi(20, int(round(target * 0.26)))
		)
		var jump_width: float = maxf(target, _jump_button.get_combined_minimum_size().x)
		_jump_button.offset_right = action_right
		_jump_button.offset_left = action_right - jump_width
		_jump_button.offset_top = -(margin_y + target)
		_jump_button.offset_bottom = -margin_y
	var top: float = UIKit.px(HUD_TOP_CONTROLS_TOP) + gap
	var home_width: float = 0.0
	if _home_button != null:
		_home_button.custom_minimum_size = Vector2(target, target)
		_home_button.add_theme_font_size_override(
			"font_size", maxi(20, int(round(target * 0.24)))
		)
		home_width = maxf(target, _home_button.get_combined_minimum_size().x)
		_home_button.offset_right = -margin_x
		_home_button.offset_left = -(margin_x + home_width)
		_home_button.offset_top = top
		_home_button.offset_bottom = top + target
	if _reset_button != null:
		_reset_button.custom_minimum_size = Vector2(target, target)
		_reset_button.add_theme_font_size_override(
			"font_size", maxi(20, int(round(target * 0.24)))
		)
		# Beside HOME with the same clearance as the action row, but always to its left so the
		# two never cover each other on a narrow canvas.
		var reset_width: float = maxf(target, _reset_button.get_combined_minimum_size().x)
		var reset_right: float = -(margin_x + gap)
		if _home_button != null:
			reset_right -= home_width
		_reset_button.offset_right = reset_right
		_reset_button.offset_left = reset_right - reset_width
		_reset_button.offset_top = top
		_reset_button.offset_bottom = top + target
static func _road_clear(point: Vector3) -> bool:
	return absf(point.x) >= ROAD_KEEP_CLEAR
static func _in_site_clearing(point: Vector2) -> bool:
	for index: int in SITE_ORDER.size():
		var radius: float = SITE_SCATTER_CLEAR[index]
		if radius <= 0.0:
			continue
		var site: Vector3 = SITE_ORDER[index]
		if Vector2(point.x - site.x, point.y - site.z).length() < radius:
			return true
	return false
static func _in_arrival_camera_corridor(point: Vector3) -> bool:
	for spec: Dictionary in LOCATION_MARKERS:
		var anchor: Vector3 = spec.get("anchor", Vector3.ZERO) as Vector3
		var offset: Vector3 = spec.get("camera_offset", CAMERA_DEFAULT_OFFSET) as Vector3
		var camera_ground: Vector3 = anchor + Vector3(offset.x, 0.0, offset.z)
		var gap: Vector2 = Vector2(point.x - camera_ground.x, point.z - camera_ground.z)
		if gap.length() < CAMERA_CLEARANCE_RADIUS:
			return true
	return false
func _node(node_name: String) -> Node3D:
	var existing: Node3D = get_node_or_null(node_name) as Node3D
	if existing != null:
		return existing
	var created: Node3D = Node3D.new()
	created.name = node_name
	add_child(created)
	return created
func _find_child_named(root: Node, node_name: String) -> Node:
	for child: Node in root.get_children():
		if child.name == node_name:
			return child
		var deeper: Node = _find_child_named(child, node_name)
		if deeper != null:
			return deeper
	return null
# --- verification -----------------------------------------------------------
func _child_count_of(node_name: String) -> int:
	var node: Node = get_node_or_null(node_name)
	return node.get_child_count() if node != null else 0
func _count_nodes_of_class(root: Node, type_name: String) -> int:
	var total: int = 1 if root.is_class(type_name) else 0
	for child: Node in root.get_children():
		total += _count_nodes_of_class(child, type_name)
	return total
func _settle(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
func _probe_foot_slide(frames: int, plant: float) -> Dictionary:
	var cycle: float = _player.cycle_seconds()
	var window: int = clampi(
		int(round(cycle / 8.0 * float(Engine.physics_ticks_per_second))), 3, 12
	)
	var positions: Array = []
	var bodies: Array[Vector3] = []
	var yaws: Array[float] = []
	var speeds: Array[float] = []
	for _frame: int in frames:
		await get_tree().physics_frame
		positions.append(_player.foot_world_positions())
		bodies.append(_player.global_position)
		yaws.append(_player.rotation.y)
		speeds.append(_player.planar_speed())
	var lowest: Array[float] = [INF, INF]
	for sample: int in positions.size():
		var feet: Array[Vector3] = positions[sample]
		for foot: int in 2:
			lowest[foot] = minf(lowest[foot], feet[foot].y)
	var rates: Array[float] = []
	var seconds: float = float(window) / float(Engine.physics_ticks_per_second)
	for sample: int in frames - window:
		for foot: int in 2:
			var first: Vector3 = positions[sample][foot]
			var last: Vector3 = positions[sample + window][foot]
			if first.y > lowest[foot] + plant or last.y > lowest[foot] + plant:
				continue
			var planted: int = 0
			for step: int in window + 1:
				if (positions[sample + step][foot] as Vector3).y <= lowest[foot] + plant:
					planted += 1
			if planted * 2 < window:
				continue
			var turned: float = wrapf(yaws[sample + window] - yaws[sample], -PI, PI)
			var carried: Vector3 = (first - bodies[sample]).rotated(Vector3.UP, turned)
			var residual: Vector3 = last - (bodies[sample + window] + carried)
			rates.append(Vector2(residual.x, residual.z).length() / seconds)
	rates.sort()
	var skate: float = 0.0
	if not rates.is_empty():
		skate = rates[rates.size() / 2]
	var speed: float = 0.0
	for value: float in speeds:
		speed += value
	if not speeds.is_empty():
		speed /= float(speeds.size())
	return {"speed": speed, "skate": skate, "frames": rates.size(), "window": window, "cycle": cycle}
# --- capture ----------------------------------------------------------------
