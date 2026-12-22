class_name VillageWorld
extends Node3D

## Cartoon 3D village world. The design rationale, measurements and rejected
## alternatives for everything below live in docs/VILLAGE_WORLD_DESIGN.md.

const FilipinoHouse = preload("res://scripts/gameplay/building/filipino_house.gd")
const WQStyles = preload("res://scripts/ui/word_quest_styles.gd")
const WQColors = preload("res://resources/ui/theme/WordQuestColors.gd")

## Pale MOBA HUD palette (local to the village HUD; existing theme tokens stay
## untouched for every other screen). Ink #493D30 on pale fills keeps >=4.5:1.
const HUD_PALE_IVORY: Color = Color(0.961, 0.933, 0.863)
const HUD_PALE_CREAM: Color = Color(0.914, 0.875, 0.784)
const HUD_PALE_SAGE: Color = Color(0.863, 0.910, 0.847)
const HUD_MUTED_GREEN: Color = Color(0.686, 0.773, 0.666)
const HUD_SOFT_BLUE: Color = Color(0.847, 0.906, 0.937)
const HUD_INK: Color = Color(0.286, 0.239, 0.188)

## Wall-clock cost of the most recent `_ready()` build, in milliseconds. Read-only
## diagnostic for the transition probe and performance tests; nothing depends on it.
static var last_ready_ms: float = 0.0
var _perf_first_frame_done: bool = false

## Margin the corner controls (BACK top-left, RESET / 1ST PERSON top-right) keep
## from the real viewport edges. A device safe area (notch, rounded corner,
## status bar) can only make it larger.
const HUD_CORNER_MARGIN: float = 16.0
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
## A pale concrete strip runs outside each asphalt edge, then a low curb outside that.
const ROAD_SHOULDER_WIDTH: float = 0.65
## The asphalt is a 3 cm slab on the meadow. The walkable floor on the road sits at this height
## too, so a planted sole stands ON the asphalt and the paint instead of inside them.
const ROAD_SURFACE_Y: float = 0.030
## The paint is a thin layer ON the asphalt: 3 mm proud, so it stays clear of the road surface
## without cutting into the shoe of a learner standing on a dash.
const ROAD_MARKING_Y: float = 0.033
const ROAD_MARKING_WIDTH: float = 0.20
## Width of the pale concrete edge strip on each side of the asphalt. Matches the centre
## dashed marking width so the two edge strips read as thin as the centre line. This is a
## *visual* width only: gameplay clearance (ROAD_SHOULDER_WIDTH) is unchanged.
const ROAD_EDGE_STRIP_WIDTH: float = 0.20
const ROAD_DASH_LENGTH: float = 2.8
const ROAD_DASH_GAP: float = 5.0
const ROAD_CURB_WIDTH: float = 0.18
const ROAD_CURB_HEIGHT: float = 0.10
## The curb box wears the shoulder's own concrete tone (this is `CONCRETE` lerped 29% toward
## `CONCRETE_LIGHT`, the middle of the shoulder's joint range). Its old darker grey read as a
## second thin line beside the pale shoulder and made the road edge look doubled.
const ROAD_CURB_COLOUR: Color = Color(0.563, 0.543, 0.470)
## --- The fallen-tree roadblock (Road, Session 2) -----------------------------
## While Road's authoritative step4 PLAY completion is false, ONE windthrown tree
## lies across the asphalt of the Road corridor ahead of the stop marker: a tapered trunk
## sunk into the road, an exposed root plate and roots at the west end, a snapped broken
## end at the east, five limbs (two resting on the road), small leaf clusters, contact
## shade and debris. Built by `RoadBlockFallenTree`.
## The tree fits the road plus its shoulders and nothing else -- the Church yard stays
## clear. Colliders are the trunk, the root plate and the thick limbs' proximal sections;
## thin twigs and foliage never collide. Two thin invisible meadow arms continue the same
## barrier out to the existing world walls so the gate cannot be walked around. Visibility
## and every collider are gated by the same saved step4 value, including in REVIEW MODE.
const ROAD_BLOCK_ROOT: String = "RoadBlock"
## The trunk's line across the road, ahead of the stop marker.
const ROAD_BLOCK_LINE_Z: float = -20.0
## The trunk spans the asphalt (half-width 3.5) and both shoulders (0.65 each).
const FALLEN_TREE_LENGTH: float = 9.4
const FALLEN_TREE_RADIUS: float = 1.0
## Meadow arms close the only remaining way past the gate: walking around the tree's ends.
## They are thin invisible walls on the same z line as the tree, from just inside each end
## out to the existing WorldBoundary side walls. They carry no art and are not part of the
## tree mesh; they are physically indistinguishable from its collider while Road is open.
const ROAD_GATE_ARM_HEIGHT: float = 4.0
const ROAD_GATE_ARM_THICKNESS: float = 0.5
## Overlap into the trunk's own collider so no seam can be walked through at either end.
const ROAD_GATE_ARM_OVERLAP: float = 0.1
const GRASS_DEEP: Color = Color(0.11, 0.24, 0.09)
const GRASS_MID: Color = Color(0.24, 0.43, 0.18)
const GRASS_LIGHT: Color = Color(0.44, 0.64, 0.30)
const GRASS_WARM: Color = Color(0.52, 0.62, 0.28)
const EARTH: Color = Color(0.38, 0.29, 0.17)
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
const SITE_SCHOOL: Vector3 = Vector3(25.0, 0.0, -158.0)
const SITE_ORDER: Array[Vector3] = [
	SITE_HOME, SITE_ROAD, SITE_CHURCH, SITE_STORE,
	SITE_FARM, SITE_GYMNASIUM, SITE_COLD_SPRING, SITE_SCHOOL,
]
## Church (index 2) is 11.5 m: the new church is 8.6 m wide, 10 m deep and has a 5.4 m deep
## open forecourt plus a walkway to the street, all of which must stay clear of scatter. The old
## 8 m circle was sized for the 8 x 8 box church and its fenced yard.
const SITE_SCATTER_CLEAR: Array[float] = [8.0, 0.0, 11.5, 11.0, 16.0, 13.0, 19.0, 28.0]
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
## Roots merged by `StaticMeshBatcher`. Props, MeadowDetails and ColdSpring joined the
## original building list in the Phase 3.0 pass: measured at 53 + 47 + 96 visible mesh
## instances (231 surfaces) they were the largest unbatched remainder after the buildings.
## Their colliders live in separate bodies (NatureCollision, the spring's own basin body),
## their instances carry no script or animation, and nothing toggles them at runtime, so
## hiding the originals under a batch changes nothing but draw calls. Animated or
## runtime-toggled roots (RoadBlock, FarmWildlife, Markers) stay unbatched on purpose.
const STATIC_BATCH_ROOTS: Array[String] = [
	"Props",
	"MeadowDetails",
	"Cottage",
	"Store",
	"Church",
	"Farm",
	"Gymnasium",
	"ColdSpring",
	"School",
	"SchoolCampus",
]
const PLAYER_SPAWN: Vector3 = Vector3(0.0, 1.0, 17.0)
## --- persistent player position ---------------------------------------------
## Stable identifier this world stores its resume point under. A position saved here is only
## ever restored here, so a future second world cannot inherit the village's coordinates.
const WORLD_ID: String = "village_world"
## How far the learner must walk before the checkpoint writes again. One metre is about half a
## stride on this rig: standing still writes nothing, while an unexpected shutdown loses at
## most a few seconds of walking (see `POSITION_SAVE_INTERVAL`).
const POSITION_SAVE_DISTANCE: float = 1.0
## Minimum time between two checkpoint writes, so a learner who keeps walking cannot turn the
## save file into a per-frame write.
##
## Phase 3.0 measured the synchronous flush at ~4.5-5 ms (the JSON itself is 0.04 ms; the
## file open/write/close is the cost) and raised this to 5.0 s to space the hitches out.
## Phase 3.1 moves the MOVING checkpoint's disk write to SaveSystem's worker
## (`save_player_position(..., defer_disk_write = true)`), so the main thread only pays
## the snapshot + stringify (~0.1 ms) and the interval returns to 2.0 s -- same resume
## granularity as before Phase 3.0, no hitch. Stop, exit, pause and focus-loss writes
## stay synchronous and immediate (see `_update_player_position_checkpoint`).
const POSITION_SAVE_INTERVAL: float = 2.0
## Planar speed at or under which a learner who was walking counts as stopped. Stopping is the
## moment worth remembering: it is where a child leaves the avatar when they put the tablet
## down.
const POSITION_STOP_SPEED: float = 0.2
## Accepted vertical range for a restored position. The ground plate is flat at y = 0, the
## avatar's jump apex is about 1.4 m and the spawn point is y = 1, so this band accepts every
## real standing spot (the spring's bowl is the lowest) and rejects a transform that would
## drop the learner out of the world or inflate them into the sky.
const POSITION_VALID_MIN_Y: float = -3.0
const POSITION_VALID_MAX_Y: float = 30.0
## Inset from the ground plate's own edge. The boundary walls sit inside the rim, and a spot
## exactly on it is not worth restoring.
const POSITION_BOUNDS_INSET: float = 1.0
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
## The doorway cell on the south (road-facing) wall, and the marker the learner stands at.
const DOOR_CELL: Vector3 = Vector3(-1.0, 0.0, 2.0)
const INTERACT_RANGE: float = 3.6
# HOME front door: proximity-driven hinge animation. Distances are measured from a reference
# point on the veranda/porch front (not deep inside the doorway) so the door begins opening
# before the player reaches the entrance steps. The interior footprint keeps the door open
# while the player is inside the small house even if they are deeper than the exterior radius.
enum HomeDoorState { CLOSED, OPENING, OPEN, CLOSING }
# Negative Y swings the west-hinged leaf outward (+Z, toward the veranda/yard).
## Full-open swing: a half turn outward from closed, resting the leaf flat against
## the exterior wall east of the doorway (hinge on the east jamb; see FilipinoHouse).
const HOME_DOOR_OPEN_ANGLE: float = PI
const HOME_DOOR_CLOSED_ANGLE: float = 0.0
const HOME_DOOR_OPEN_DISTANCE: float = 4.0
const HOME_DOOR_CLOSE_DISTANCE: float = 5.5
const HOME_DOOR_OPEN_DURATION: float = 0.7
const HOME_DOOR_CLOSE_DURATION: float = 0.7
const HOME_DOOR_CLOSE_DELAY: float = 2.0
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

## Build progress for the loading pipeline: completed setup steps / total steps.
## SceneRouter polls get_loading_progress() on the live world so its bar tracks
## construction that has actually happened instead of guessing. In windowed play
## the build yields a frame whenever BUILD_FRAME_BUDGET_MS of work has run, so
## the host screen (and its loading card) stays responsive; headless runs keep
## the fully synchronous build that tests inspect on the first frame.
const BUILD_FRAME_BUDGET_MS: float = 10.0
## Slice budget for the live world's static batch, which now runs
## incrementally INSIDE _ready behind the loading overlay (Phase 2). Sized
## for load, not gameplay: behind the opaque card a slice hitch is invisible,
## while the batcher's 6 ms gameplay budget at load-time frame rates
## stretched the same work to ~18 s of wall time (measured), and 16 ms still
## took 16 s because load-time FPS starves slice opportunities. 48 ms keeps
## the spinner/bar updating between slices (measured max gap is one large
## group commit, ~0.7 s, behind the card) at a fraction of the wall time.
const LOAD_BATCH_FRAME_BUDGET_MS: float = 48.0

var _build_steps_total: int = 0
var _build_steps_done: int = 0
var _build_finished: bool = false
var _batch_cancelled: bool = false
var _batch_deferred_active: bool = false
var _batch_fraction: float = 0.0
## PhilippineFarm build context, set by _setup_farm_yard and consumed by the
## _farm_* steps (the farm builder's own sub-builders take these parameters).
var _farm_root: Node3D = null
var _farm_body: StaticBody3D = null
var _farm_centre: Vector3 = Vector3.ZERO
var _farm_p: Dictionary = {}
var _farm_rng: RandomNumberGenerator = null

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
	Color(0.012, 0.105, 0.135),
	Color(0.018, 0.190, 0.220),
	Color(0.045, 0.290, 0.280),
	Color(0.240, 0.360, 0.280),
	Color(0.420, 0.360, 0.230),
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
const STORE: Vector3 = SITE_STORE
const STORE_TILES: Vector2i = Vector2i(2, 3)
const STORE_APRON_TILES: Vector2i = Vector2i(2, 3)
const STORE_LOCATION_ID: String = "sari_sari_store"
const STORE_ROOF_KEY: String = "roof_4x6"
const STORE_ROOF_CENTRE_Y: float = 1.601
const STORE_SIGN_WIDTH: float = 2.60
const ROOF_6X8_SIZE: Vector3 = Vector3(8.250, 5.672, 9.683)
const EAVE_OVERHANG: float = 0.757
## The Church's own building lives in `ParishChurch`; the village keeps only the site of record,
## which the Day 3 signpost, its framing and the navigation checks read.
const CHURCH_CENTER: Vector3 = SITE_CHURCH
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
## Last transform written to the save file, so a checkpoint writes only after the learner has
## actually walked somewhere new. Starts at the default spawn, which is what the world does
## before anything has been restored.
var _last_saved_player_position: Vector3 = PLAYER_SPAWN
## Seconds accumulated since the last position write, used with `POSITION_SAVE_INTERVAL`.
var _position_save_elapsed: float = 0.0
## Where the body was on the last frame it was still in the tree. `_exit_tree()` is itself a
## save hook, and a node that has left the tree can no longer resolve `global_position` -- it
## returns the identity transform -- so the shutdown write has to read this instead.
var _player_live_position: Vector3 = PLAYER_SPAWN
## True while the avatar was moving on the previous frame, so the frame it comes to rest can
## write the resume point immediately instead of waiting for the interval.
var _was_moving: bool = false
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
var _road_block: StaticBody3D = null
var _road_block_colliders: Array[CollisionShape3D] = []
var _road_block_progression_connected: bool = false
## Activity-scoped suppression of ONLY the two invisible gate arms (meta
## road_block_part="gate"), used by ROAD LEARN live mode so the learner can
## walk the full sidewalk route past z=-20. Trunk/root/branch colliders and
## the mesh stay exactly as progression left them. Cleared atomically in
## _on_overlay_closed; _sync_road_block honours the flag so a progression
## signal mid-activity cannot re-seal the arms.
var _road_gate_arms_suppressed: bool = false
var _gate_arm_prior_disabled: Dictionary = {}
var _nature_collider_count: int = 0
var _nature_bounds_cache: Dictionary = {}
var _hud: Control
var _prompt: Label
var _prompt_panel: PanelContainer
var _run_button: Button
var _jog_button: Button
var _jump_button: Button
var _home_button: Button
## Right-thumb look area and the one-button way back to the behind-the-avatar view. Both are
## HUD controls; the camera rig itself never reads an input event.
var _camera_control: TouchCameraControl
var _reset_button: Button
var _camera_toggle_button: Button
var _touch_pad: TouchDirectionPad
var _marker_ring: MeshInstance3D

# HOME automatic front door.
var _home_door_hinge: Node3D = null
var _home_door_state: int = HomeDoorState.CLOSED
var _home_door_tween: Tween = null
var _home_door_close_timer: float = 0.0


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
	print("[WQ-START] VillageWorld player configured id=%s skin=%s cap=%s" % [
		avatar.character_key, avatar.skin_key, str(avatar.wear_baseball_cap)])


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
	# Mobile GPUs are fragment-bound at 1280x720: on Android exports, render the 3D
	# viewport at 85% and upscale (2D canvas stays full-resolution). Desktop/editor
	# (no "mobile" feature tag) is unaffected. No settings UI by design -- a fixed,
	# invisible default, not a player-facing quality choice.
	if OS.has_feature("mobile"):
		get_viewport().scaling_3d_scale = 0.85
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
	# picture of it. Only the gameplay layer is exclusive to the playable world.
	# Both modes now build as a step list in the same order as before. In windowed
	# play the loop yields a frame whenever BUILD_FRAME_BUDGET_MS of work has run,
	# so the host screen (and SceneRouter's loading card, for the live world) stays
	# alive between groups instead of freezing for the whole build; the router
	# reads get_loading_progress() to drive its bar from completed steps. Headless
	# runs keep the fully synchronous path tests inspect on the first frame.
	var slice_frames: bool = DisplayServer.get_name() != "headless"
	var steps: Array[Callable] = [
		_setup_ground, _setup_boundary, _setup_apron, _setup_ridges,
		_setup_treeline, _setup_road, _setup_road_location,
		_setup_props, _setup_ground_details, _setup_meadow_grass,
		_setup_cottage, _setup_home_door, _setup_store, _setup_church,
		_setup_farm_yard, _farm_prepare, _farm_ground_paths, _farm_fences,
		_farm_garden, _farm_root_crops, _farm_orchard, _farm_traditional,
		_farm_infrastructure, _farm_multimesh_wildlife, _farm_shade_tree,
		_setup_gymnasium, _setup_cold_spring, _setup_school,
		_setup_school_grounds, _setup_school_building_d, _setup_school_building_c,
		_setup_school_building_a, _setup_school_building_b,
		_setup_school_amenities, _setup_school_landscaping, _setup_electrical,
		_setup_gameplay_layer, _finish_build,
	]
	# +1: the static-batch phase after the loop counts as the final step, so
	# get_loading_progress() stays below 1.0 until batching has completed.
	_build_steps_total = steps.size() + 1
	_build_steps_done = 0
	_build_finished = false
	var frame_start_us: int = Time.get_ticks_usec()
	for step: Callable in steps:
		step.call()
		_build_steps_done += 1
		if slice_frames \
				and float(Time.get_ticks_usec() - frame_start_us) / 1000.0 >= BUILD_FRAME_BUDGET_MS:
			await get_tree().process_frame
			if not is_inside_tree():
				return
			if _batch_cancelled:
				return
			frame_start_us = Time.get_ticks_usec()
	# Static batching finishes the build HERE, behind the loading overlay, so
	# gameplay never starts while batching is incomplete (Phase 1's fix for
	# the first-movement stutter: measured 85 ms p95 movement frames while
	# the old fire-and-forget batch ran into gameplay). Phase 2 makes the
	# live world's batch incremental too: sliced under
	# LOAD_BATCH_FRAME_BUDGET_MS with real progress reporting, the card and
	# its spinner stay responsive instead of one long synchronous block.
	# Hub backdrops keep the deferred sliced path: no learner movement
	# happens over them to protect. Headless keeps the synchronous batch.
	# While the live batch slices, the camera cull mask is zeroed (Phase 7):
	# rendering the unbatched village (~14k draws) behind the card starved
	# slice throughput, while build-step renders before this point already
	# warmed shaders/textures progressively. Masking (not visible=false --
	# that would make every mesh ineligible for batching) restores before
	# _build_finished, so the first full draw lands behind the overlay.
	if hub_mode and slice_frames:
		_batch_static_geometry_deferred()
	elif slice_frames:
		var load_camera: Camera3D = get_viewport().get_camera_3d()
		var saved_cull_mask: int = 0
		if load_camera != null:
			saved_cull_mask = load_camera.cull_mask
			load_camera.cull_mask = 0
		await StaticMeshBatcher.batch_incremental(
			self, STATIC_BATCH_ROOTS, LOAD_BATCH_FRAME_BUDGET_MS, _on_batch_progress)
		if load_camera != null and is_instance_valid(load_camera):
			load_camera.cull_mask = saved_cull_mask
		if not is_inside_tree():
			return
	else:
		_batch_static_geometry()
	_build_steps_done = _build_steps_total
	_build_finished = true
	last_ready_ms = float(Time.get_ticks_usec() - ready_start_us) / 1000.0
	print("[WQ-PERF] stage=village_ready hub=%s build_ms=%.1f steps=%d t_ms=%d" % [
		str(hub_mode), last_ready_ms, _build_steps_total, Time.get_ticks_msec()])


## Fraction of this world's construction that has actually completed (0..1).
## Polled by SceneRouter while the live world builds behind the loading card.
## An instance that has not started building reports 0.0.
func get_loading_progress() -> float:
	if _build_finished:
		return 1.0
	if _build_steps_total <= 0:
		return 0.0
	# The batch phase is the final step: during it _build_steps_done sits at
	# total-1 and _batch_fraction carries the batcher's real completed work.
	var done: float = float(_build_steps_done) + _batch_fraction
	return clampf(done / float(_build_steps_total), 0.0, 1.0)


func _on_batch_progress(frac: float) -> void:
	_batch_fraction = clampf(frac, 0.0, 1.0)


## The playable world's exclusive layer, as one build step (no-op in hub mode).
func _setup_gameplay_layer() -> void:
	if hub_mode:
		return
	_setup_markers()
	_setup_overlay()
	_setup_hud()
	GameState.progression_changed.connect(_sync_road_block)
	_road_block_progression_connected = true
	# Close the build->connect gap with one idempotent re-derive.
	_sync_road_block()
	SceneRouter.scene_change_failed.connect(_on_hub_nav_failed)
	_apply_hud_layout()
	# Last, and only in the playable world: the ground, every building's collider and the
	# camera rig exist by now, so the saved transform is applied over the default spawn and
	# before the first `_process` frame takes control.
	_restore_player_position()


## Final build step: shadow switch-off, viewport hookup and the hub wildlife pause.
func _finish_build() -> void:
	_disable_realtime_shadows(self)
	if not hub_mode:
		get_viewport().size_changed.connect(_apply_hud_layout)
	if hub_mode:
		var wildlife: Node = find_child("FarmWildlife", true, false)
		if wildlife != null:
			wildlife.set_process(false)


func _batch_static_geometry() -> void:
	# Synchronous merge used by the live world (and headless tests, which
	# inspect finished batches on the first frame). See the batch phase in
	# _ready for why the live world must not defer this into gameplay.
	StaticMeshBatcher.batch(self, STATIC_BATCH_ROOTS)


func _batch_static_geometry_deferred() -> void:
	# Hub backdrops only: sliced merge after the host screen has painted. The
	# finer append check cadence caps one slice's overshoot past the budget
	# (Phase 13: a single 256-entry chunk measured up to ~141 ms); the budget
	# itself is unchanged and group/entry order is identical.
	if _batch_cancelled:
		return
	_batch_deferred_active = true
	await StaticMeshBatcher.batch_incremental(
		self, STATIC_BATCH_ROOTS, LOAD_BATCH_FRAME_BUDGET_MS, Callable(), 8)
	_batch_deferred_active = false


## H1-a quiescence: SceneRouter cancels the preview village's deferred merge
## before detaching it for incremental cleanup. The batcher polls the meta.
func cancel_pending_batch() -> void:
	_batch_cancelled = true
	set_meta("wq_batch_cancelled", true)


func is_pending_batch_active() -> bool:
	return _batch_deferred_active


func _disable_realtime_shadows(node: Node) -> void:
	# Iterative walk: the village is ~19k nodes deep in places, and a recursive call per
	# node cost ~28 ms of every _ready for what is a one-time shadow switch. A stack walk
	# does the same traversal (CanvasLayer subtrees skipped, lights and geometry
	# instances switched off) in roughly a third of the time.
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var current: Node = stack.pop_back()
		if current is CanvasLayer:
			continue
		if current is Light3D:
			(current as Light3D).shadow_enabled = false
		elif current is GeometryInstance3D:
			(current as GeometryInstance3D).cast_shadow = \
				GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for child: Node in current.get_children():
			stack.append(child)
func _exit_tree() -> void:
	# Leaving the village -- for a menu, for an activity that replaces the scene, or because
	# the application is shutting down -- always writes where the learner was standing.
	_capture_player_position()
	if _road_block_progression_connected:
		GameState.progression_changed.disconnect(_sync_road_block)
		_road_block_progression_connected = false
	if is_instance_valid(_touch_pad):
		_touch_pad.release_all()
	if is_instance_valid(_camera_control):
		_camera_control.release_all()
		_camera_control.input_enabled = false
	if _player != null and is_instance_valid(_player):
		_player.external_direction = Vector2.ZERO
		_player.external_touch_active = false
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


func _process(delta: float) -> void:
	if hub_mode:
		return
	if _player == null:
		return
	if not _perf_first_frame_done:
		_perf_first_frame_done = true
		print("[WQ-PERF] stage=first_frame t_ms=%d" % Time.get_ticks_msec())
	_update_home_door(delta)
	_update_player_position_checkpoint(delta)
	if _overlay != null and _overlay.is_open():
		return
	_player.external_direction = Vector2.ZERO if _touch_pad == null else _touch_pad.direction()
	_player.external_touch_active = _touch_pad != null and _touch_pad.is_touch_active()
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
	# Default spawn: the fallback for a first-time player, an unreadable save or a saved spot
	# that is no longer valid. A valid saved transform replaces it in `_restore_player_position()`
	# once the rest of the world is built.
	_player.global_position = PLAYER_SPAWN
	_player.rotation.y = PI
	_last_saved_player_position = PLAYER_SPAWN
	_player_live_position = PLAYER_SPAWN
	_setup_player_nameplate()


## Puts the learner back where the last session left them.
##
## Runs at the very end of `_ready()`, after the scene's own spawn assignment and after the
## ground and every building's colliders exist, so nothing can overwrite it afterwards. The
## camera is snapped once as well: its follow smoothing would otherwise visibly drag the view
## from the spawn point to the restored one on the first frames.
##
## Returns true only when a valid saved transform was applied.
func _restore_player_position() -> bool:
	if hub_mode or _player == null or not is_instance_valid(_player):
		return false
	var saved: Dictionary = GameState.saved_player_position(WORLD_ID)
	if saved.is_empty():
		return false
	var position: Vector3 = saved.get("position", PLAYER_SPAWN)
	if not _is_valid_world_position(position):
		push_warning(
			"[VillageWorld] Saved player position %s is outside the village; using the spawn." % str(position)
		)
		return false
	_player.global_position = position
	_player.rotation.y = float(saved.get("rotation_y", PI))
	_player_live_position = position
	# A restore is not a step. A velocity left over from the saved frame would fling the avatar
	# the moment physics resumes; gravity is left to settle it onto the ground normally.
	_player.velocity = Vector3.ZERO
	_last_saved_player_position = position
	_position_save_elapsed = 0.0
	if _camera_rig != null:
		_camera_rig.snap_to_target()
	return true


## True when `position` is a spot this village can actually hold a learner in.
func _is_valid_world_position(position: Vector3) -> bool:
	if not is_finite(position.x) or not is_finite(position.y) or not is_finite(position.z):
		return false
	if position.y < POSITION_VALID_MIN_Y or position.y > POSITION_VALID_MAX_Y:
		return false
	if absf(position.x) > GROUND_HALF_X - POSITION_BOUNDS_INSET:
		return false
	if position.z > GROUND_Z_SOUTH - POSITION_BOUNDS_INSET:
		return false
	if position.z < GROUND_Z_NORTH + POSITION_BOUNDS_INSET:
		return false
	return true


## Periodic resume point. Deliberately cheap in the common case: it returns before touching
## the disk unless the learner has walked `POSITION_SAVE_DISTANCE` since the last write, and
## no more often than `POSITION_SAVE_INTERVAL`.
func _update_player_position_checkpoint(delta: float) -> void:
	if hub_mode or _player == null or not is_instance_valid(_player):
		return
	# Remember where the body is while it can still answer: the exit hook cannot.
	_player_live_position = _player.global_position
	if not _can_capture_player_position():
		return
	_position_save_elapsed += delta
	var planar_speed: float = Vector2(_player.velocity.x, _player.velocity.z).length()
	var stopped_after_walking: bool = _was_moving and planar_speed <= POSITION_STOP_SPEED
	_was_moving = planar_speed > POSITION_STOP_SPEED
	# Mid-jump the body's height is not a standing spot; the next grounded frame captures it
	# anyway, so skipping the airborne ones costs nothing.
	if not _player.is_on_floor() and not _player.is_swimming:
		return
	if _player.global_position.distance_to(_last_saved_player_position) < POSITION_SAVE_DISTANCE:
		return
	# Coming to rest writes at once, synchronously -- that is the point a child leaves
	# the avatar at, and it must be durable now. While still walking the interval paces
	# background writes that never touch this frame's budget.
	if stopped_after_walking:
		_capture_player_position()
	elif _position_save_elapsed >= POSITION_SAVE_INTERVAL:
		_capture_player_position(true)


## Writes the live avatar's transform through `GameState`. This is the only place in the world
## that saves a position, so there is no competing writer and no duplicate save system.
## `defer_disk_write` is only for the moving checkpoint: the disk flush runs on
## SaveSystem's worker (generation-ordered, flushed by any later read or exit), while
## stop/exit/pause captures stay synchronous and durable on return.
func _capture_player_position(defer_disk_write: bool = false) -> bool:
	if not _can_capture_player_position():
		return false
	var position: Vector3 = _player_live_position
	if _player.is_inside_tree():
		# While the body is live its own transform is authoritative; the cached value is only
		# the fallback for the exit hook, where that transform is no longer resolvable.
		position = _player.global_position
		_player_live_position = position
	if not _is_valid_world_position(position):
		return false
	if not GameState.save_player_position(position, _player.rotation.y, WORLD_ID, defer_disk_write):
		return false
	_last_saved_player_position = position
	_position_save_elapsed = 0.0
	return true


## True when this world owns a real, playable learner.
##
## `hub_mode` covers every presentation-only instance -- the Player Hub backdrop, the
## Character Select preview and the Road hub's SubViewport all switch it on and free the
## `Player` node before the tree is entered -- so a backdrop can never write its own camera or
## pedestal position over the learner's resume point. `GameState.has_profile()` keeps a
## throwaway profile-less preview from writing either.
func _can_capture_player_position() -> bool:
	if hub_mode or _player == null or not is_instance_valid(_player):
		return false
	# Deliberately no `is_inside_tree()` here: `_exit_tree()` is itself the exit hook, and the
	# node has already left the tree by the time it runs. `hub_mode` is what excludes the
	# backdrop instances, and it is set before they ever enter the tree.
	if not GameState.has_profile():
		return false
	return true


## Writes the resume point only if the learner has actually moved since the last write. Used
## by the focus-loss hook, which fires on every alt-tab and must not turn into a stream of
## identical writes.
func _capture_player_position_if_moved() -> void:
	if not _can_capture_player_position():
		return
	if _player.global_position.distance_to(_last_saved_player_position) < POSITION_SAVE_DISTANCE:
		return
	_capture_player_position()


## The floating name above the learner's head, built once and then only re-measured when the
## saved name changes. It is one billboarded Label3D: no SubViewport, no per-frame script, and
## no background plate or decorative container of any kind.
var _nameplate_skeleton: Skeleton3D = null
var _nameplate_head_bone: int = -1
var _nameplate_top_cached: float = -1.0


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
	var name_text: String = GameState.player_name.strip_edges()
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
	if _nameplate_top_cached > 0.0:
		return _nameplate_top_cached
	var skeleton: Skeleton3D = _nameplate_skeleton
	if skeleton == null or not is_instance_valid(skeleton):
		skeleton = ModelLibrary.find_node_of_class(_player, "Skeleton3D") as Skeleton3D
		_nameplate_skeleton = skeleton
	if skeleton == null:
		return top
	var head_bone: int = _nameplate_head_bone
	if head_bone < 0:
		head_bone = skeleton.find_bone("Head")
		_nameplate_head_bone = head_bone
	if head_bone < 0:
		return top
	# The REST pose, not the animated one: a crouch, jump or run must never lower the plaque.
	var head_world: Vector3 = skeleton.global_transform * skeleton.get_bone_global_rest(head_bone).origin
	var head_y: float = (_player.global_transform.affine_inverse() * head_world).y
	var scale: float = maxf(_player.model_scale, 0.5)
	top = head_y + 0.72 * scale
	if _player.wear_sombrero:
		top += 0.42 * scale
	top = clampf(top, 1.60, 2.30)
	_nameplate_top_cached = top
	return top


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
	# Hub-mode villagers are static backdrops: the follow rig's per-frame rays
	# against the fixed anchor are pure waste (presentations disable theirs).
	_camera_rig.set_process(false)
	_camera_rig.set_physics_process(false)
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
	# One plate with a rectangle removed under the spring, its stream and its apron, where the
	# basin is cut into the ground. Four boxes rather than one: the basin's own mesh carries the
	# collision inside the hole, so the learner walks down the bowl instead of standing on a
	# disc over it. The rectangle comes from `WaterVolume3D` so the mesh cut and the collider
	# cut can never disagree.
	var hole_xmin: float = SITE_COLD_SPRING.x + WaterVolume3D.CARVE_MIN.x
	var hole_xmax: float = SITE_COLD_SPRING.x + WaterVolume3D.CARVE_MAX.x
	var hole_zmin: float = SITE_COLD_SPRING.z + WaterVolume3D.CARVE_MIN.y
	var hole_zmax: float = SITE_COLD_SPRING.z + WaterVolume3D.CARVE_MAX.y
	var north_depth: float = hole_zmin - GROUND_Z_NORTH
	var south_depth: float = GROUND_Z_SOUTH - hole_zmax
	_ground_plate_collider(ground, Vector3(
		0.0, -0.5, (GROUND_Z_NORTH + hole_zmin) * 0.5
	), Vector3(GROUND_HALF_X * 2.0, 1.0, north_depth))
	_ground_plate_collider(ground, Vector3(
		0.0, -0.5, (hole_zmax + GROUND_Z_SOUTH) * 0.5
	), Vector3(GROUND_HALF_X * 2.0, 1.0, south_depth))
	_ground_plate_collider(ground, Vector3(
		(-GROUND_HALF_X + hole_xmin) * 0.5, -0.5, (hole_zmin + hole_zmax) * 0.5
	), Vector3(hole_xmin + GROUND_HALF_X, 1.0, hole_zmax - hole_zmin))
	_ground_plate_collider(ground, Vector3(
		(hole_xmax + GROUND_HALF_X) * 0.5, -0.5, (hole_zmin + hole_zmax) * 0.5
	), Vector3(GROUND_HALF_X - hole_xmax, 1.0, hole_zmax - hole_zmin))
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
	var local: Vector2 = Vector2(x - SITE_COLD_SPRING.x, z - SITE_COLD_SPRING.z)
	return (
		local.x >= WaterVolume3D.CARVE_MIN.x and local.x <= WaterVolume3D.CARVE_MAX.x
		and local.y >= WaterVolume3D.CARVE_MIN.y and local.y <= WaterVolume3D.CARVE_MAX.y
	)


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
	base = base.lerp(GRASS_LIGHT, smoothstep(0.55, 0.92, drift) * 0.55)
	base = base.lerp(GRASS_WARM, smoothstep(0.52, 0.88, fleck) * 0.30)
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
	# Grounding tint under the remaining building sites: darkened earth with a
	# noise-wobbled edge so the transition never reads as a drawn circle.
	var grounding_sites: Array[Vector3] = [SITE_CHURCH, SITE_GYMNASIUM, SITE_SCHOOL]
	var grounding_radii: Array[float] = [11.5, 13.0, 12.0]
	for gi: int in grounding_sites.size():
		var gs: Vector3 = grounding_sites[gi]
		var gr: float = grounding_radii[gi]
		var gd: float = Vector2(x - gs.x, z - gs.z).length()
		var gw: float = (_ground_noise(x * 0.30 + 40.0, z * 0.30 - 40.0) - 0.5) * 3.0
		if gd - gw < gr:
			var gblend: float = 1.0 - clampf((gd - gw) / gr, 0.0, 1.0)
			base = base.lerp(EARTH.darkened(0.25), smoothstep(0.0, 1.0, gblend) * 0.45)
	# A packed-earth verge outside the curb, fading into the meadow, so the built road ends in
	# ground rather than on a hard line.
	var across: float = absf(x)
	var shoulder_outer: float = ROAD_HALF_WIDTH + ROAD_SHOULDER_WIDTH + ROAD_CURB_WIDTH
	if across < shoulder_outer + 2.2 and z < ROAD_Z_SOUTH + 4.0 and z > ROAD_Z_NORTH - 4.0:
		var edge: float = 1.0 - smoothstep(shoulder_outer, shoulder_outer + 2.2, across)
		base = base.lerp(EARTH, edge * 0.65)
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
	# The asphalt is a slab 3 cm above the meadow, so the walkable floor on it has to be the
	# asphalt's own surface. The ground plate tops out at y = 0 and used to be the only floor, which
	# planted the learner's soles 3 cm inside the road and 4 cm inside the paint: the lower part of
	# the shoe was simply below the road surface and never drawn.
	var road_floor: StaticBody3D = StaticBody3D.new()
	road_floor.name = "RoadFloor"
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	var floor_box: BoxShape3D = BoxShape3D.new()
	# The asphalt plus both concrete edge strips, so the whole visible built surface is walkable at
	# one height and stepping off the asphalt onto a strip is not a 3 cm drop. The strip is now as
	# narrow as the centre marking, so the floor matches that visible width (no invisible ledge).
	floor_box.size = Vector3(
		(ROAD_HALF_WIDTH + ROAD_EDGE_STRIP_WIDTH) * 2.0, 0.2, ROAD_LENGTH
	)
	floor_shape.shape = floor_box
	floor_shape.position = Vector3(0.0, ROAD_SURFACE_Y - 0.1, ROAD_CENTRE_Z)
	road_floor.add_child(floor_shape)
	add_child(road_floor)
	var markings: MeshInstance3D = MeshInstance3D.new()
	markings.name = "RoadMarkings"
	markings.mesh = _road_markings_mesh()
	markings.material_override = material
	road.add_child(markings)
	var curb_material: StandardMaterial3D = BuildingKit.flat_material(ROAD_CURB_COLOUR)
	for side: float in [-1.0, 1.0]:
		var curb: MeshInstance3D = MeshInstance3D.new()
		curb.name = "RoadCurbEast" if side > 0.0 else "RoadCurbWest"
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(ROAD_CURB_WIDTH, ROAD_CURB_HEIGHT, ROAD_LENGTH)
		curb.mesh = box
		curb.material_override = curb_material
		curb.position = Vector3(
			side * (ROAD_HALF_WIDTH + ROAD_EDGE_STRIP_WIDTH + ROAD_CURB_WIDTH * 0.5),
			ROAD_CURB_HEIGHT * 0.5,
			ROAD_CENTRE_Z
		)
		road.add_child(curb)


## Roadside distribution line: decorative poles, overhead cables and building service
## drops on the east verge of the street (see `ElectricalLineManager` for the placement
## measurements). The manager generates the poles, cables and drops once and merges them
## into a single mesh, so the whole network costs one draw call and adds no colliders,
## lights or per-frame work.
func _setup_electrical() -> void:
	var root: Node3D = _node("Electrical")
	var line: ElectricalLineManager = root.get_node_or_null("ElectricalLine") as ElectricalLineManager
	if line == null:
		line = ElectricalLineManager.new()
		line.name = "ElectricalLine"
		root.add_child(line)
	line.build(
		ElectricalLineManager.village_road_section(),
		ElectricalLineManager.village_service_drops()
	)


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
		tool, ROAD_HALF_WIDTH, ROAD_HALF_WIDTH + ROAD_EDGE_STRIP_WIDTH, 2, segments, step, true, base
	)
	_add_road_strip(
		tool, -ROAD_HALF_WIDTH - ROAD_EDGE_STRIP_WIDTH, -ROAD_HALF_WIDTH,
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
		if not SchoolCampus.building_clear(Vector3(x, 0.0, z), 2.0):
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
		# Keep the electrical verge clear: a tree whose canopy reaches the pole line would
		# have the conductors grow through its leaves.
		if key.begins_with("tree") and not _electrical_verge_clear(Vector3(x, 0.0, z)):
			instance.free()
			continue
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
	if not SchoolCampus.building_clear(Vector3(point.x, 0.0, point.y), 2.0):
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
	# The four school buildings are enclosed or covered space: meadow grass must
	# never stand on a classroom floor, in a corridor or across a doorway. The
	# gate lawn is deliberately not excluded, so the entrance stays landscaped.
	for index: int in 4:
		var building: AABB = SchoolCampus.BUILDING_CLEARANCES[index]
		if building.has_point(Vector3(point.x, 0.0, point.y)):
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
	# HOME / Day 1 is a modern provincial Filipino family house: a rectangular cream-plastered
	# volume with a wide galvanized gable roof, jalousie windows and a covered timber veranda.
	# All of its geometry and colliders are built by the dedicated low-poly builder. The road,
	# the marker anchor and the interaction wiring below are deliberately untouched.
	FilipinoHouse.build(root, body, COTTAGE, DOOR_CELL.x)
	# The koral front fence is built by FilipinoHouse._perimeter (same posts/rails as
	# the side and rear runs, gate on the door axis), so the whole compound reads as
	# one fence system; nothing fence-related is added here.
# --- HOME front door (permanently open) --------------------------------------

func _setup_home_door() -> void:
	_home_door_hinge = find_child("HomeDoorHinge", true, false) as Node3D
	# Permanently open by design: starts fully open and never closes (see
	# _update_home_door, which now only re-pins the open angle).
	_home_door_state = HomeDoorState.OPEN
	_home_door_close_timer = 0.0
	if _home_door_hinge == null:
		push_warning("VillageWorld: HomeDoorHinge not found; automatic door disabled.")
		return
	_home_door_hinge.rotation.y = HOME_DOOR_OPEN_ANGLE


func _home_door_entrance_point() -> Vector3:
	# Veranda/front-porch reference: triggers before the player reaches the entrance steps,
	# while still being close to the actual HOME doorway.
	return Vector3(COTTAGE.x + DOOR_CELL.x, 0.0, COTTAGE.z + 5.0)


func _is_player_near_home_door(opening: bool) -> bool:
	if _player == null:
		return false
	var entrance: Vector3 = _home_door_entrance_point()
	var player_pos: Vector3 = _player.global_position
	var dist: float = Vector2(player_pos.x - entrance.x, player_pos.z - entrance.z).length()
	var threshold: float = HOME_DOOR_OPEN_DISTANCE if opening else HOME_DOOR_CLOSE_DISTANCE
	if dist <= threshold:
		return true
	# Keep the door open while the player is inside the HOME footprint (small house interior),
	# so crossing the threshold or standing inside never triggers auto-close.
	if not opening:
		var inside_home: bool = (
			player_pos.x >= COTTAGE.x - 4.5 and player_pos.x <= COTTAGE.x + 4.5
			and player_pos.z >= COTTAGE.z - 3.5 and player_pos.z <= COTTAGE.z + 3.5
		)
		if inside_home:
			return true
	return false


func _set_home_door_state(new_state: int) -> void:
	if _home_door_state == new_state:
		return
	_home_door_state = new_state


func _kill_home_door_tween() -> void:
	if _home_door_tween != null and is_instance_valid(_home_door_tween):
		_home_door_tween.kill()
	_home_door_tween = null


func _animate_home_door(target_angle: float, duration: float, opening: bool) -> void:
	if _home_door_hinge == null:
		return
	_kill_home_door_tween()
	_home_door_close_timer = 0.0
	_set_home_door_state(HomeDoorState.OPENING if opening else HomeDoorState.CLOSING)
	_home_door_tween = create_tween()
	_home_door_tween.set_trans(Tween.TRANS_QUAD)
	_home_door_tween.set_ease(Tween.EASE_OUT if opening else Tween.EASE_IN_OUT)
	_home_door_tween.tween_property(
		_home_door_hinge, "rotation:y", target_angle, duration
	).from_current()
	var finished_state: int = HomeDoorState.OPEN if opening else HomeDoorState.CLOSED
	_home_door_tween.finished.connect(func() -> void:
		if _home_door_hinge != null:
			_home_door_hinge.rotation.y = target_angle
		_set_home_door_state(finished_state)
		_home_door_tween = null
	)


func _update_home_door(_delta: float) -> void:
	# Permanently open by design (see HOME_DOOR_OPEN_ANGLE): the automatic
	# proximity open/close behaviour was removed for this door, so nothing here can
	# close it. Pinning the fully-open angle every frame guarantees no timer,
	# animation or proximity event can ever move the leaf from flat against the wall.
	if _home_door_hinge != null:
		_home_door_hinge.rotation.y = HOME_DOOR_OPEN_ANGLE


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
	# Duplicated before the uv1_scale mutation: the fallback material is BuildingKit's
	# shared flat cache, which must never be mutated through one caller.
	var long_material: StandardMaterial3D = material.duplicate() as StandardMaterial3D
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
	# The old detached door leaf stood edge-on in the apron, reading as a floating slab in front
	# of the counter. A tindahan is served through an open doorway, so the leaf is omitted; the
	# frame, doorway and its colliders are unchanged.
	# Closed shutters above the two shop windows: the cottage shows the open variant, so the two
	# buildings together cover both shutters states without a second material hack.
	# The south window is the open serving window of the tindahan; the north one stays shut.
	_place_centred(
		root, "window_shutters",
		Vector3(STORE.x - wide * 0.5, 1.80, STORE.z + deep * 0.5 - 1.0), PI * 0.5
	)
	_place_centred(
		root, "shutters_closed",
		Vector3(STORE.x - wide * 0.5, 1.80, STORE.z - deep * 0.5 + 1.0), PI * 0.5
	)
	SariSariStorefront.build(root, body, STORE, wide, deep)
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
	var produce_centre: Vector3 = STORE + Vector3(
		-wide * 0.5 - 2.6, 0.45, deep * 0.5 - 1.2
	)
	_build_produce_counter(
		root, Vector3(produce_centre.x, 0.0, produce_centre.z), dark_wood, tan_wood
	)
	# The old collider reused prop_crate bounds: 1.08 m cube, too small in plan and too tall.
	# Replace it with one named box matching the table's 1.40 x 0.90 x 1.20 visible footprint.
	SariSariStorefront.add_box_collider(
		body, "ProduceCounterCollider", produce_centre, Vector3(1.40, 0.90, 1.20)
	)
	# Both crates are stored on the grass OUTSIDE the south fence, which ends at z = -49.90.
	# Their southern faces start at about z = -49.39 and -49.14, leaving a clear gap outside
	# the fence; the fenced apron and the serving frontage stay completely free. Centred at
	# y = 0.54, their 1.06 m tall mesh bottoms rest on the grass at about y = 0.01. Their
	# colliders come from the same transform, so they move and settle with the props.
	_place_centred(root, "prop_crate", STORE + Vector3(-wide * 0.5 - 3.55, 0.54, deep * 0.5 + 2.15), 0.2, body)
	_place_centred(root, "prop_crate", STORE + Vector3(-wide * 0.5 - 2.15, 0.54, deep * 0.5 + 2.40), -0.3, body)
	_place_centred(root, "prop_brick", STORE + Vector3(-wide * 0.5 - 2.7, 0.9, deep * 0.5 - 0.7), 0.9, body)
	_place_centred(root, "prop_brick", STORE + Vector3(-wide * 0.5 - 2.3, 0.9, deep * 0.5 - 1.6), -0.3, body)
	# The old counter-top flowers swallowed the merchandise. Move them off the shop's visual
	# frontage entirely, to the grass past the north apron fence, leaving the display readable.
	_place_centred(root, "mushroom", STORE + Vector3(-wide * 0.5 - 4.8, 0.9, -deep * 0.5 - 2.4), 0.7, body)
	_place_centred(root, "flower_group", STORE + Vector3(-wide * 0.5 - 4.6, 0.9, -deep * 0.5 - 2.0), -0.2, body)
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

## The Farm location: a Philippine diversified farm (vegetable garden, root crops, fruit
## orchard, traditional coconut/banana/corn/pineapple and farm infrastructure) around a
## small barn, west of the street one stop past the Sari-Sari Store. The barn and apron
## below are the farmstead shell; the fields themselves are built by `PhilippineFarm`.
func _setup_farm_yard() -> void:
	var root: Node3D = _node("Farm")
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "FarmBody"
	root.add_child(body)
	
	var FARM_CENTER: Vector3 = SITE_FARM
	_farm_root = root
	_farm_body = body
	_farm_centre = FARM_CENTER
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
	
	# The diversified Philippine farm itself (vegetable beds, root crops,
	# orchard, traditional block, infrastructure) is built by the _farm_*
	# steps that follow in the build list: they call PhilippineFarm's own
	# sub-builders in the same order PhilippineFarm.build() does, so the
	# load can yield between them instead of one ~600 ms farm frame.

## PhilippineFarm orchestration, sliced into build steps (Phase 4). The
## sequence and parameters mirror PhilippineFarm.build() exactly -- the farm
## sub-builders are called, never copied. KEEP IN SYNC if build() changes:
## a sub-builder added there must get a step here (test_philippine_farm is
## the guard). The multimesh conversion itself is sliced inside the farm
## builder now (Phase 5 additive budget_ms path).
func _farm_prepare() -> void:
	PhilippineFarm._ensure_meshes()
	_farm_p = PhilippineFarm._palette()
	_farm_rng = RandomNumberGenerator.new()
	_farm_rng.seed = PhilippineFarm.FARM_SEED


func _farm_ground_paths() -> void:
	PhilippineFarm._build_ground_and_paths(
		PhilippineFarm._zone(_farm_root, "GroundAndPaths"), _farm_centre, _farm_p, _farm_rng)


func _farm_fences() -> void:
	var fence: Node3D = PhilippineFarm._zone(_farm_root, "PerimeterFence")
	PhilippineFarm._fence_run_x(fence, _farm_body, _farm_centre,
		PhilippineFarm.FENCE_X0, PhilippineFarm.FENCE_X1, PhilippineFarm.FENCE_Z0, _farm_p)
	PhilippineFarm._fence_run_x(fence, _farm_body, _farm_centre,
		PhilippineFarm.FENCE_X0, PhilippineFarm.FENCE_X1, PhilippineFarm.FENCE_Z1, _farm_p)
	PhilippineFarm._fence_run_z(fence, _farm_body, _farm_centre,
		PhilippineFarm.FENCE_Z0, PhilippineFarm.FENCE_Z1, PhilippineFarm.FENCE_X0, _farm_p)
	PhilippineFarm._fence_run_z(fence, _farm_body, _farm_centre,
		PhilippineFarm.FENCE_Z0, PhilippineFarm.FENCE_Z1, PhilippineFarm.FENCE_X1, _farm_p,
		Vector2(PhilippineFarm.PATH_EW_Z - PhilippineFarm.GATE_HALF,
			PhilippineFarm.PATH_EW_Z + PhilippineFarm.GATE_HALF))
	PhilippineFarm._build_gate_posts(fence, _farm_centre, _farm_p)


func _farm_garden() -> void:
	PhilippineFarm._build_vegetable_garden(
		PhilippineFarm._zone(_farm_root, "VegetableGarden"), _farm_centre, _farm_p, _farm_rng)


func _farm_root_crops() -> void:
	PhilippineFarm._build_root_crops(
		PhilippineFarm._zone(_farm_root, "RootCropPlantation"), _farm_body, _farm_centre, _farm_p, _farm_rng)


func _farm_orchard() -> void:
	PhilippineFarm._build_orchard(
		PhilippineFarm._zone(_farm_root, "FruitOrchard"), _farm_body, _farm_centre, _farm_p, _farm_rng)


func _farm_traditional() -> void:
	PhilippineFarm._build_traditional(
		PhilippineFarm._zone(_farm_root, "TraditionalFarm"), _farm_body, _farm_centre, _farm_p, _farm_rng)


func _farm_infrastructure() -> void:
	PhilippineFarm._build_infrastructure(
		PhilippineFarm._zone(_farm_root, "FarmInfrastructure"), _farm_body, _farm_centre, _farm_p, _farm_rng)


func _farm_multimesh_wildlife() -> void:
	# Sliced with the load budget (Phase 5): identical output, but the walk
	# and group builds yield frames instead of one ~200-600 ms stall. The
	# await keeps wildlife creation and step completion strictly after it.
	await PhilippineFarm._multimesh_primitives(_farm_root, 0.0 if DisplayServer.get_name() == "headless" else LOAD_BATCH_FRAME_BUDGET_MS)
	# Ambient animals live beside the Farm root, never inside it (mirrors
	# the tail of PhilippineFarm.build()).
	var world_parent: Node = _farm_root.get_parent()
	if world_parent != null:
		var wildlife: FarmWildlife = FarmWildlife.new()
		wildlife.name = "FarmWildlife"
		world_parent.add_child(wildlife)
		wildlife.build(_farm_centre)


func _farm_shade_tree() -> void:
	# One imported shade tree in the south-east yard, as the farm's solid-nature
	# anchor: `test_3d_nature_collision` requires the Farm root to place at least
	# one catalogued tree with a linked trunk collider, and the yard tree keeps
	# that guarantee without a European ring of specimen trees around the crops.
	# Its spot is clear of the arrival camera corridor and the compost corner.
	var shade_tree: Node3D = ModelLibrary.nature("tree_common_1").instantiate() as Node3D
	if shade_tree != null:
		shade_tree.position = _farm_centre + Vector3(5.8, 0.0, 14.5)
		shade_tree.rotation.y = 0.7
		shade_tree.scale = Vector3.ONE * 0.85
		_farm_root.add_child(shade_tree)
		_add_solid_nature_collider(shade_tree, "tree_common_1")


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
	
	# A barangay covered court has NO enclosing perimeter walls: the roof is carried by
	# structural posts and the sides are open to the village. The roof, floor, trusses,
	# basketball equipment and fence below are retained.
	# The old scaled kit roof made a house-shaped gable. The arched long-span canopy is now
	# built procedurally by GymnasiumInterior along with its curved trusses and purlins.
	BuildingKit.interior_light(root, GYM_CENTER + Vector3(0.0, 3.5, 0.0), 10.0, 15.0)
	
	var dark_wood: StandardMaterial3D = BuildingKit.flat_material(Color(0.30, 0.18, 0.09))
	var tan_wood: StandardMaterial3D = BuildingKit.flat_material(Color(0.66, 0.47, 0.26))
	# The sign hangs from the south header beam built by the interior builder.
	_build_gym_sign(root, GYM_CENTER + Vector3(0.0, 3.15, 6.2), 0.0, dark_wood, tan_wood)
	# Court, goals, equipment, posts, trusses and bleachers for the open covered court.
	GymnasiumInterior.build(root, body, GYM_CENTER)
	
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
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20261018

	var wood: StandardMaterial3D = _flat_stone_material(Color(0.44, 0.29, 0.17))
	wood.roughness = 0.88
	var wood_dark: StandardMaterial3D = _flat_stone_material(Color(0.28, 0.18, 0.10))
	wood_dark.roughness = 0.90
	var concrete: StandardMaterial3D = _flat_stone_material(Color(0.58, 0.57, 0.53))
	var metal: StandardMaterial3D = _flat_stone_material(Color(0.52, 0.57, 0.56))
	metal.roughness = 0.60
	metal.metallic = 0.22
	var wet_stone: StandardMaterial3D = _flat_stone_material(Color(0.190, 0.250, 0.235))
	var dry_pebble: StandardMaterial3D = _flat_stone_material(Color(0.520, 0.490, 0.400))

	# --- basin, apron and outflow bed: one vertex-coloured mesh ------------------------------
	# The old circular disc is replaced by a grid mesh that carries the irregular shore, the
	# deeper source pocket, the stream channel and gentle bank relief. It fills the rectangle the
	# ground plate cuts out (`WaterVolume3D.CARVE_MIN/MAX`) and its outer margin hides under the
	# village ground, so the transition from spring terrain to grass has no seam.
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

	# --- water: one thin shader sheet over the basin and one over the outflow stream ----------
	var surface_material: ShaderMaterial = ShaderMaterial.new()
	surface_material.shader = SPRING_WATER_SHADER
	surface_material.set_shader_parameter("pool_radius", WaterVolume3D.SHORE_BASE)
	surface_material.set_shader_parameter("use_uv_depth", 1.0)
	var surface: MeshInstance3D = MeshInstance3D.new()
	surface.name = "SpringWater"
	surface.mesh = _spring_surface_mesh()
	surface.material_override = surface_material
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surface.position = CS_CENTER + Vector3(0.0, WaterVolume3D.SURFACE_HEIGHT, 0.0)
	root.add_child(surface)
	var stream_surface: MeshInstance3D = MeshInstance3D.new()
	stream_surface.name = "SpringStreamWater"
	stream_surface.mesh = _spring_stream_surface_mesh()
	stream_surface.material_override = surface_material
	stream_surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stream_surface.position = CS_CENTER + Vector3(0.0, WaterVolume3D.SURFACE_HEIGHT, 0.0)
	root.add_child(stream_surface)

	# --- collision and water volume ----------------------------------------------------------
	var basin_collider: CollisionShape3D = CollisionShape3D.new()
	basin_collider.name = "BasinCollider"
	basin_collider.shape = (pool.mesh as ArrayMesh).create_trimesh_shape()
	basin_collider.position = CS_CENTER
	body.add_child(basin_collider)
	var floor_span: Vector2 = WaterVolume3D.CARVE_MAX - WaterVolume3D.CARVE_MIN
	var floor_shape: BoxShape3D = BoxShape3D.new()
	floor_shape.size = Vector3(floor_span.x + 2.0, 0.40, floor_span.y + 2.0)
	var basin_floor: CollisionShape3D = CollisionShape3D.new()
	basin_floor.name = "BasinFloor"
	basin_floor.shape = floor_shape
	basin_floor.position = CS_CENTER + Vector3(
		(WaterVolume3D.CARVE_MIN.x + WaterVolume3D.CARVE_MAX.x) * 0.5,
		-WaterVolume3D.SOURCE_DEPTH - 1.35,
		(WaterVolume3D.CARVE_MIN.y + WaterVolume3D.CARVE_MAX.y) * 0.5
	)
	body.add_child(basin_floor)
	# The volume the avatar reads its wading depth and swim state from. It is monitorable so a
	# future system can find it, but it does not monitor.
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
	volume_cylinder.radius = WaterVolume3D.SHORE_RADIUS_MAX
	volume_cylinder.height = WaterVolume3D.SOURCE_DEPTH + 0.80
	volume_shape.shape = volume_cylinder
	volume_shape.position = Vector3(0.0, WaterVolume3D.SURFACE_HEIGHT - volume_cylinder.height * 0.5, 0.0)
	water.add_child(volume_shape)
	root.add_child(water)

	# --- rim stones: irregular, scaled, never on the walk, steps, stream or structures -------
	var scatter_bounds: Dictionary = {}
	for index: int in 30:
		var angle: float = float(index) * TAU / 30.0 + rng.randf_range(-0.09, 0.09)
		var shore: float = WaterVolume3D.shore_radius_at(angle)
		var dist: float = shore + rng.randf_range(-0.12, 0.85)
		var local: Vector2 = Vector2(cos(angle) * dist, sin(angle) * dist)
		if not _spring_shore_clear(local, 0.20) or not _spring_structure_clear(local, 0.35):
			continue
		if local.x > 3.4:
			continue
		var rock_pos: Vector3 = CS_CENTER + Vector3(local.x, _spring_ground_y(local) + 0.03, local.y)
		if not _road_clear(rock_pos):
			continue
		var rock_scale: float = rng.randf_range(0.30, 0.62)
		if rock_pos.x + 1.6125 * rock_scale > CS_CENTER.x + 4.2:
			continue
		var rock_key: String = "rock_medium_1" if rng.randi_range(0, 1) == 0 else "rock_medium_2"
		_place_scaled_scatter(
			root, body, rock_key, rock_pos, rng.randf_range(0.0, TAU), rock_scale, scatter_bounds
		)
	# Larger land boulders and outcrops embedded in the west, north and south slopes.
	for index: int in 18:
		var angle: float = PI * 0.45 + float(index) * TAU / 18.0 + rng.randf_range(-0.16, 0.16)
		var shore: float = WaterVolume3D.shore_radius_at(angle)
		var dist: float = shore * rng.randf_range(1.28, 1.70)
		var local: Vector2 = Vector2(cos(angle) * dist, sin(angle) * dist)
		if local.length() > 17.0 or local.x > 2.0:
			continue
		if not _spring_shore_clear(local, 0.6) or not _spring_structure_clear(local, 0.8):
			continue
		if WaterVolume3D.stream_distance_local(local.x, local.y) < 1.8:
			continue
		var boulder_pos: Vector3 = CS_CENTER + Vector3(local.x, _spring_ground_y(local) + 0.05, local.y)
		if not _road_clear(boulder_pos):
			continue
		var boulder_key: String = "rock_medium_1" if index % 2 == 0 else "rock_medium_2"
		_place_scaled_scatter(
			root, body, boulder_key, boulder_pos, rng.randf_range(0.0, TAU),
			rng.randf_range(0.45, 0.70), scatter_bounds
		)

	# --- underwater rock formations: flat wet stones and a few boulders near the source ------
	for index: int in 16:
		var angle: float = rng.randf_range(0.0, TAU)
		var t: float = rng.randf_range(0.36, 0.88)
		var shore: float = WaterVolume3D.shore_radius_at(angle)
		var local: Vector2 = Vector2(cos(angle) * shore * t, sin(angle) * shore * t)
		var bed: float = WaterVolume3D.bed_height_local(local.x, local.y)
		var stone: Node3D = ModelLibrary.nature("rock_medium_2").instantiate() as Node3D
		if stone == null:
			continue
		stone.position = CS_CENTER + Vector3(local.x, bed + 0.035, local.y)
		stone.rotation.y = rng.randf_range(0.0, TAU)
		stone.scale = Vector3(
			rng.randf_range(0.16, 0.40), rng.randf_range(0.055, 0.10), rng.randf_range(0.14, 0.32)
		)
		_apply_material_override(stone, wet_stone)
		root.add_child(stone)
	for index: int in 3:
		var offset: Vector2 = Vector2(rng.randf_range(-1.2, 1.2), rng.randf_range(-1.2, 1.2))
		var local: Vector2 = WaterVolume3D.SOURCE_LOCAL + offset
		var distance: float = local.length()
		var shore: float = WaterVolume3D.shore_radius_at(atan2(local.y, local.x))
		if distance / maxf(shore, 0.001) > 0.45:
			continue
		var bed: float = WaterVolume3D.bed_height_local(local.x, local.y)
		var boulder: Node3D = ModelLibrary.nature("rock_medium_1").instantiate() as Node3D
		if boulder == null:
			continue
		boulder.position = CS_CENTER + Vector3(local.x, bed + 0.14, local.y)
		boulder.rotation.y = rng.randf_range(0.0, TAU)
		boulder.scale = Vector3.ONE * rng.randf_range(0.16, 0.22)
		_apply_material_override(boulder, wet_stone)
		root.add_child(boulder)

	# --- pebbles along the wet beach ---------------------------------------------------------
	for index: int in 52:
		var angle: float = rng.randf_range(0.0, TAU)
		var shore: float = WaterVolume3D.shore_radius_at(angle)
		var dist: float = shore * rng.randf_range(1.00, 1.16)
		var local: Vector2 = Vector2(cos(angle) * dist, sin(angle) * dist)
		if not _spring_shore_clear(local, 0.15) or not _spring_structure_clear(local, 0.25):
			continue
		if local.x > 3.5:
			continue
		var pebble_pos: Vector3 = CS_CENTER + Vector3(
			local.x, _spring_ground_y(local) + 0.02, local.y
		)
		if not _road_clear(pebble_pos):
			continue
		var pebble: Node3D = ModelLibrary.nature("pebble_round_1").instantiate() as Node3D
		if pebble == null:
			continue
		pebble.position = pebble_pos
		pebble.rotation.y = rng.randf_range(0.0, TAU)
		pebble.scale = Vector3.ONE * rng.randf_range(0.9, 1.8)
		_apply_material_override(pebble, dry_pebble)
		root.add_child(pebble)

	# --- submerged rock overhang and dark spring source cave --------------------------------
	_spring_build_cave_source(root, body, CS_CENTER, rng)

	# --- recreational facilities -------------------------------------------------------------
	var steps_ground: float = _spring_ground_y(Vector2(4.0, -3.0))
	_spring_build_steps(root, body, CS_CENTER, concrete, steps_ground)
	_spring_build_bridge(root, body, CS_CENTER, wood, wood_dark)
	var picnic_a_local: Vector2 = Vector2(-5.0, 9.8)
	_spring_build_picnic_set(
		root, body, "PicnicA",
		CS_CENTER + Vector3(picnic_a_local.x, _spring_ground_y(picnic_a_local), picnic_a_local.y),
		0.15, wood, wood_dark
	)
	var table2_local: Vector2 = Vector2(-7.5, -7.0)
	_spring_build_picnic_set(
		root, body, "PicnicB",
		CS_CENTER + Vector3(table2_local.x, _spring_ground_y(table2_local), table2_local.y),
		0.35, wood, wood_dark
	)
	var hut_local: Vector2 = Vector2(-4.2, 13.4)
	_spring_build_changing_hut(
		root, body, CS_CENTER + Vector3(hut_local.x, _spring_ground_y(hut_local), hut_local.y),
		metal, wood_dark
	)

	# --- timber shelter (moved clear of the larger basin) ------------------------------------
	var shelter_local: Vector2 = Vector2(0.5, 11.8)
	var SHELTER_CENTER: Vector3 = CS_CENTER + Vector3(
		shelter_local.x, _spring_ground_y(shelter_local), shelter_local.y
	)
	var POST_HEIGHT: float = 3.0
	for deck_x: float in [-1.0, 1.0]:
		for deck_z: float in [-1.0, 1.0]:
			_place_wall_or_floor(
				root, body, "floor_wood_light",
				SHELTER_CENTER + Vector3(deck_x, 0.02, deck_z), 0.0
			)
	for corner_x: float in [-2.0, 2.0]:
		for corner_z: float in [-2.0, 2.0]:
			_place_centred(
				root, "corner_wood",
				SHELTER_CENTER + Vector3(corner_x, POST_HEIGHT * 0.5, corner_z), 0.0, body
			)
	_place_centred(
		root, "roof_tiles_4x4", SHELTER_CENTER + Vector3(0.0, POST_HEIGHT + 1.609, 0.0), 0.0
	)
	BuildingKit.interior_light(root, SHELTER_CENTER + Vector3(0.0, 2.0, 0.0), 4.0, 5.0)

	# --- paved walk from the street to the spring --------------------------------------------
	# The walk follows the terrain: it sits low by the steps and climbs gently onto the south
	# terrace, and each tile tilts with the slope it covers instead of floating level.
	for index: int in 10:
		var walk_z: float = -8.0 + float(index) * 2.0
		var walk_local: Vector2 = Vector2(5.4, walk_z)
		var walk_y: float = _spring_ground_y(walk_local)
		var ahead_y: float = _spring_ground_y(Vector2(5.4, walk_z + 0.8))
		var behind_y: float = _spring_ground_y(Vector2(5.4, walk_z - 0.8))
		var tile: Node3D = _place_piece(
			root, "floor_brick", CS_CENTER + Vector3(5.4, walk_y + 0.02, walk_z), 0.0
		)
		if tile != null:
			tile.rotation.x = atan2(behind_y - ahead_y, 1.6)

	# --- vegetation: MultiMesh ground cover, shrubs, mature trees and tropical accents -------
	_spring_build_groundcover(root, CS_CENTER, rng)
	var shrub_keys: Array[String] = ["bush_common", "fern", "plant", "bush_common", "fern", "bush_common"]
	var shrub_locals: Array[Vector2] = [
		Vector2(-5.6, -10.4), Vector2(-10.8, -7.5), Vector2(-12.6, 6.4),
		Vector2(-7.4, 11.6), Vector2(4.0, -9.4), Vector2(-14.8, -4.4),
		Vector2(-8.2, -12.0),
	]
	for index: int in shrub_locals.size():
		var local: Vector2 = shrub_locals[index]
		var shrub_pos: Vector3 = CS_CENTER + Vector3(local.x, _spring_ground_y(local), local.y)
		if not _road_clear(shrub_pos):
			continue
		var key: String = shrub_keys[index % shrub_keys.size()]
		var shrub: Node3D = ModelLibrary.nature(key).instantiate() as Node3D
		if shrub == null:
			continue
		shrub.position = shrub_pos
		shrub.rotation.y = rng.randf_range(0.0, TAU)
		shrub.scale = Vector3.ONE * rng.randf_range(0.85, 1.25)
		root.add_child(shrub)

	var tree_keys: Array[String] = [
		"tree_common_1", "tree_common_3", "tree_common_1", "tree_common_3",
	]
	var tree_count: int = 0
	var tree_attempts: int = 0
	var placed_trees: Array[Vector2] = []
	# Irregular dense tropical ring on the elevated banks: random angles and distances, with
	# spacing and clearances, rather than evenly spaced trees.
	while tree_count < 12 and tree_attempts < 500:
		tree_attempts += 1
		var angle: float = rng.randf_range(0.0, TAU)
		var dist: float = rng.randf_range(8.8, 20.0)
		var local: Vector2 = Vector2(cos(angle) * dist, sin(angle) * dist)
		if local.length() > 21.0 or local.x > 4.7:
			continue
		# Keep the east approach corridor (walk and steps) open.
		if local.x > 1.8 and absf(local.y - 0.8) < 11.0:
			continue
		if not _spring_structure_clear(local, 1.5):
			continue
		if WaterVolume3D.stream_distance_local(local.x, local.y) < 2.0:
			continue
		var too_close: bool = false
		for placed: Vector2 in placed_trees:
			if placed.distance_to(local) < 2.9:
				too_close = true
				break
		if too_close:
			continue
		var tree_ground: float = _spring_ground_y(local)
		# The bank can be high, but the absolute-height trunk coverage check in the nature
		# collision test measures a fixed low-trunk band, so keep trees below 1.55 m.
		if tree_ground > 1.55 or tree_ground < 0.10:
			continue
		var tree_pos: Vector3 = CS_CENTER + Vector3(local.x, tree_ground, local.y)
		if not _road_clear(tree_pos) or not _electrical_verge_clear(tree_pos):
			continue
		var tree_key: String = tree_keys[rng.randi_range(0, tree_keys.size() - 1)]
		var tree: Node3D = ModelLibrary.nature(tree_key).instantiate() as Node3D
		if tree == null:
			continue
		tree.position = tree_pos
		tree.rotation.y = rng.randf_range(0.0, TAU)
		tree.scale = Vector3.ONE * rng.randf_range(0.90, 1.28)
		root.add_child(tree)
		_add_solid_nature_collider(tree, tree_key)
		if tree_ground > 0.25:
			_spring_widen_tree_collider(tree)
		placed_trees.append(local)
		tree_count += 1
		# Exposed roots on the steep banks: a few low ridges running out from the trunk base.
		if tree_ground > 0.45 and tree_count % 2 == 0:
			_spring_add_tree_roots(root, CS_CENTER, tree_pos, tree.rotation.y, wood_dark, rng)

	var tropical: Array[Dictionary] = [
		{"key": "coconut_palm", "local": Vector2(-12.5, -6.5), "scale": 1.0, "yaw": 0.6},
		{"key": "coconut_palm", "local": Vector2(-13.5, 6.2), "scale": 0.95, "yaw": 2.1},
		{"key": "coconut_palm", "local": Vector2(-18.0, -8.0), "scale": 1.05, "yaw": 1.4},
		{"key": "banana_plant", "local": Vector2(-8.0, -8.0), "scale": 1.1, "yaw": 1.0},
		{"key": "banana_plant", "local": Vector2(-11.5, -11.5), "scale": 1.0, "yaw": 2.6},
		{"key": "bamboo_clump", "local": Vector2(-2.5, -11.0), "scale": 0.9, "yaw": 0.3},
		{"key": "bamboo_clump", "local": Vector2(-16.5, 7.5), "scale": 0.95, "yaw": 1.8},
	]
	for entry: Dictionary in tropical:
		var local: Vector2 = entry["local"]
		var plant_pos: Vector3 = CS_CENTER + Vector3(local.x, _spring_ground_y(local), local.y)
		if not _road_clear(plant_pos):
			continue
		var packed: PackedScene = ModelLibrary.farm_imported(str(entry["key"]))
		if packed == null:
			continue
		var plant: Node3D = packed.instantiate() as Node3D
		if plant == null:
			continue
		plant.position = plant_pos
		plant.rotation.y = float(entry["yaw"])
		plant.scale = Vector3.ONE * float(entry["scale"])
		root.add_child(plant)


## Local-XZ clearance for anything placed on the bank: off the paved walk and the steps, and off
## the outflow stream channel.
static func _spring_shore_clear(local: Vector2, margin: float) -> bool:
	if local.x > 3.4 - margin and local.y > -9.0 - margin and local.y < 10.5 + margin:
		return false
	if WaterVolume3D.stream_at(local.x, local.y).x > 0.0:
		return false
	return WaterVolume3D.stream_distance_local(local.x, local.y) >= 1.0 + margin


## Local-XZ clearance around the built features (shelter, changing hut, picnic sets, bridge).
static func _spring_structure_clear(local: Vector2, margin: float) -> bool:
	var zones: Array[Rect2] = [
		Rect2(-1.8, 9.0, 5.2, 5.6),     # shelter
		Rect2(-6.2, 11.6, 4.0, 4.0),    # changing hut
		Rect2(-6.8, 8.6, 3.6, 2.8),     # picnic table south-west
		Rect2(-9.6, -8.8, 4.2, 3.6),    # picnic table north-west
		Rect2(-13.2, -3.0, 4.8, 10.2),  # wooden bridge, ramps and both approaches
	]
	for zone: Rect2 in zones:
		if zone.grow(margin).has_point(local):
			return false
	return true


## Ground height for planting at a local XZ point: the apron relief inside the carve rectangle,
## and the flat village ground outside it.
static func _spring_ground_y(local: Vector2) -> float:
	if local.x < WaterVolume3D.CARVE_MIN.x or local.x > WaterVolume3D.CARVE_MAX.x:
		return 0.0
	if local.y < WaterVolume3D.CARVE_MIN.y or local.y > WaterVolume3D.CARVE_MAX.y:
		return 0.0
	return WaterVolume3D.ground_relief_local(local.x, local.y)


## One box mesh plus an optional matching box collider in the site's StaticBody3D.
func _spring_box(
	parent: Node3D, body: StaticBody3D, node_name: String, centre: Vector3, size: Vector3,
	material: Material, yaw: float = 0.0, pitch: float = 0.0, collide: bool = true
) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = centre
	instance.rotation = Vector3(pitch, yaw, 0.0)
	parent.add_child(instance)
	if collide and body != null:
		_spring_collider_box(body, centre, size, yaw, pitch)
	return instance


func _spring_collider_box(
	body: StaticBody3D, centre: Vector3, size: Vector3, yaw: float = 0.0, pitch: float = 0.0
) -> void:
	if body == null:
		return
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = shape
	collider.transform = Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0.0)), centre)
	body.add_child(collider)


## Concrete steps down the east bank into the shallow water, south of the marker approach.
func _spring_build_steps(
	root: Node3D, body: StaticBody3D, centre: Vector3, concrete: Material, ground_y: float = 0.0
) -> void:
	var drop_z: float = -3.0
	var thickness: float = 0.22
	# Top landing flush with the east bank, then treads stepping down into the shallows.
	var top_y: float = ground_y + 0.04
	var top_pos: Vector3 = centre + Vector3(4.02, top_y - thickness * 0.5, drop_z)
	_spring_box(root, body, "SpringStepTop", top_pos, Vector3(0.75, thickness, 1.9), concrete)
	var tops: Array[float] = [top_y - 0.10, top_y - 0.22, top_y - 0.34]
	for index: int in tops.size():
		var x: float = 3.43 - float(index) * 0.42
		var pos: Vector3 = centre + Vector3(x, tops[index] - thickness * 0.5, drop_z)
		_spring_box(root, body, "SpringStep%d" % (index + 1), pos, Vector3(0.42, thickness, 1.9), concrete)
	for side_index: int in 2:
		var side: float = -1.0 if side_index == 0 else 1.0
		var kerb_pos: Vector3 = centre + Vector3(3.42, top_y - 0.10, drop_z + side * 0.98)
		_spring_box(root, body, "SpringStepKerb%d" % side_index, kerb_pos, Vector3(1.9, 0.36, 0.10), concrete)


## Rustic wooden pedestrian bridge across the outflow stream, with low ramps on both banks.
func _spring_build_bridge(
	root: Node3D, body: StaticBody3D, centre: Vector3, wood: Material, wood_dark: Material
) -> void:
	var bridge_local: Vector2 = Vector2(-10.8, 1.12)
	var base_y: float = _spring_ground_y(bridge_local)
	var base: Vector3 = centre + Vector3(bridge_local.x, base_y, bridge_local.y)
	var deck_top: float = 0.34
	for side_index: int in 2:
		var side: float = -1.0 if side_index == 0 else 1.0
		_spring_box(
			root, body, "SpringBridgeBeam%d" % side_index, base + Vector3(side * 0.48, 0.14, 0.0),
			Vector3(0.16, 0.18, 3.7), wood_dark, 0.0, 0.0, false
		)
	for index: int in 7:
		var z: float = -1.56 + float(index) * 0.52
		# Planks are visual only; the single deck collider below carries the player across so
		# the seams between planks cannot catch the capsule.
		_spring_box(
			root, body, "SpringBridgePlank%d" % index,
			base + Vector3(0.0, deck_top - 0.035, z), Vector3(1.34, 0.07, 0.46), wood,
			0.0, 0.0, false
		)
	_spring_collider_box(body, base + Vector3(0.0, deck_top - 0.045, 0.0), Vector3(1.34, 0.09, 3.66))
	for side_index: int in 2:
		var side: float = -1.0 if side_index == 0 else 1.0
		var ramp_z: float = side * 2.45
		var pitch: float = side * 0.286
		# Ramp collider/mesh centre lowered so the ramp top meets the deck top exactly (no lip).
		_spring_box(
			root, body, "SpringBridgeRamp%d" % side_index, base + Vector3(0.0, 0.137, ramp_z),
			Vector3(1.30, 0.07, 1.20), wood_dark, 0.0, pitch, true
		)
	for side_index: int in 2:
		var side_x: float = -1.0 if side_index == 0 else 1.0
		var post_z_values: Array[float] = [-1.78, 0.0, 1.78]
		for post_index: int in post_z_values.size():
			_spring_box(
				root, body, "SpringBridgePost%d_%d" % [side_index, post_index],
				base + Vector3(side_x * 0.62, deck_top + 0.47, post_z_values[post_index]),
				Vector3(0.09, 0.94, 0.09), wood_dark, 0.0, 0.0, false
			)
		_spring_box(
			root, body, "SpringBridgeRailTop%d" % side_index,
			base + Vector3(side_x * 0.62, deck_top + 0.92, 0.0),
			Vector3(0.07, 0.07, 3.7), wood, 0.0, 0.0, false
		)
		_spring_box(
			root, body, "SpringBridgeRailMid%d" % side_index,
			base + Vector3(side_x * 0.62, deck_top + 0.52, 0.0),
			Vector3(0.06, 0.06, 3.7), wood, 0.0, 0.0, false
		)


## Simple wooden picnic table with two attached benches.
func _spring_build_picnic_set(
	root: Node3D, body: StaticBody3D, tag: String, centre: Vector3, yaw: float,
	wood: Material, wood_dark: Material
) -> void:
	var up: Vector3 = Vector3.UP
	var top_pos: Vector3 = centre + Vector3(0.0, 0.72, 0.0).rotated(up, yaw)
	_spring_box(root, body, "%sTop" % tag, top_pos, Vector3(1.8, 0.07, 0.8), wood, yaw, 0.0, false)
	_spring_collider_box(body, centre + Vector3(0.0, 0.36, 0.0).rotated(up, yaw), Vector3(1.8, 0.72, 0.8), yaw)
	var leg_x_values: Array[float] = [-0.72, 0.72]
	var leg_z_values: Array[float] = [-0.28, 0.28]
	for leg_x: float in leg_x_values:
		for leg_z: float in leg_z_values:
			var leg_pos: Vector3 = centre + Vector3(leg_x, 0.36, leg_z).rotated(up, yaw)
			_spring_box(root, body, "%sLeg" % tag, leg_pos, Vector3(0.09, 0.72, 0.09), wood_dark, yaw, 0.0, false)
	for side_index: int in 2:
		var side: float = -1.0 if side_index == 0 else 1.0
		var bench_z: float = side * 0.74
		var bench_pos: Vector3 = centre + Vector3(0.0, 0.43, bench_z).rotated(up, yaw)
		_spring_box(root, body, "%sBench%d" % [tag, side_index], bench_pos, Vector3(1.8, 0.06, 0.28), wood, yaw, 0.0, false)
		_spring_collider_box(body, centre + Vector3(0.0, 0.215, bench_z).rotated(up, yaw), Vector3(1.8, 0.43, 0.28), yaw)
		for leg_x: float in [-0.66, 0.66]:
			var leg_pos: Vector3 = centre + Vector3(leg_x, 0.215, bench_z).rotated(up, yaw)
			_spring_box(root, body, "%sBenchLeg" % tag, leg_pos, Vector3(0.08, 0.43, 0.08), wood_dark, yaw, 0.0, false)


## Modest rustic changing area with corrugated-iron panels and a timber frame, as documented
## for the community-managed spring.
func _spring_build_changing_hut(
	root: Node3D, body: StaticBody3D, centre: Vector3, metal: Material, wood_dark: Material
) -> void:
	var slab: StandardMaterial3D = _flat_stone_material(Color(0.62, 0.61, 0.57))
	_spring_box(root, body, "ChangingBase", centre + Vector3(0.0, 0.06, 0.0), Vector3(2.7, 0.12, 2.1), slab, 0.0, 0.0, false)
	for cx: float in [-1.2, 1.2]:
		for cz: float in [-0.9, 0.9]:
			_spring_box(
				root, body, "ChangingPost", centre + Vector3(cx, 1.1, cz),
				Vector3(0.11, 2.1, 0.11), wood_dark, 0.0, 0.0, false
			)
	_spring_box(root, body, "ChangingWallBack", centre + Vector3(-1.25, 1.1, 0.0), Vector3(0.08, 1.95, 1.85), metal)
	_spring_box(root, body, "ChangingWallNorth", centre + Vector3(0.0, 1.1, -0.95), Vector3(2.5, 1.95, 0.08), metal)
	_spring_box(root, body, "ChangingWallSouth", centre + Vector3(0.0, 1.1, 0.95), Vector3(2.5, 1.95, 0.08), metal)
	_spring_box(root, body, "ChangingFrontScreen", centre + Vector3(1.25, 0.55, -0.48), Vector3(0.08, 1.0, 0.95), metal)
	_spring_box(root, body, "ChangingRoof", centre + Vector3(0.05, 2.24, 0.0), Vector3(2.95, 0.07, 2.35), metal, 0.0, 0.0, false)


## Ferns and grasses around the bank, instanced through one MultiMesh per species so the repeated
## ground cover costs four draws on the phone target.
## Elevated bank trees show more of their low spreading branches inside the fixed-height trunk
## coverage band, so their capsule is widened to keep the same solid coverage.
func _spring_widen_tree_collider(tree: Node3D) -> void:
	var collider_path: Variant = tree.get_meta("nature_collider_path", null)
	if not (collider_path is NodePath):
		return
	var collider: CollisionShape3D = get_node_or_null(collider_path as NodePath) as CollisionShape3D
	if collider == null:
		return
	var capsule: CapsuleShape3D = collider.shape as CapsuleShape3D
	if capsule != null:
		capsule.radius *= 1.60


## Low-poly faceted boulder used to build the submerged rock overhang around the source cave.
func _spring_cave_rock(
	parent: Node3D, rock_name: String, centre: Vector3, rock_scale: Vector3, yaw: float,
	material: Material
) -> MeshInstance3D:
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 9
	mesh.rings = 5
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = rock_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = centre
	instance.rotation.y = yaw
	instance.scale = rock_scale
	parent.add_child(instance)
	return instance


## Small natural rocky opening at the deepest source section: a low overhanging rock mass
## partly under the waterline, side boulders framing an irregular submerged mouth, and a dark
## recessed interior below them. It is deliberately small and sits inside the basin water, not
## on dry land and not as a decorative gateway.
func _spring_build_cave_source(
	root: Node3D, body: StaticBody3D, centre: Vector3, rng: RandomNumberGenerator
) -> void:
	var cave_node: Node3D = Node3D.new()
	cave_node.name = "CaveSource"
	root.add_child(cave_node)
	var c: Vector2 = WaterVolume3D.CAVE_LOCAL
	var forward: Vector2 = Vector2(0.707, 0.707)
	var side_axis: Vector2 = Vector2(0.707, -0.707)
	var dark_rock: StandardMaterial3D = _flat_stone_material(Color(0.210, 0.225, 0.200))
	dark_rock.roughness = 0.90
	var wet_rock: StandardMaterial3D = _flat_stone_material(Color(0.135, 0.165, 0.155))
	wet_rock.roughness = 0.72
	var cave_dark: StandardMaterial3D = StandardMaterial3D.new()
	cave_dark.albedo_color = Color(0.006, 0.018, 0.028)
	cave_dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cave_dark.cull_mode = BaseMaterial3D.CULL_DISABLED
	# The dark recessed chamber sits back under the rock overhang, below the waterline.
	var cavity_local: Vector2 = c - forward * 0.42
	var cavity: MeshInstance3D = _spring_cave_rock(
		cave_node, "CaveMouthInterior",
		centre + Vector3(cavity_local.x, -0.72, cavity_local.y),
		Vector3(1.12, 0.68, 0.94), -PI * 0.25, cave_dark
	)
	cavity.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Natural low-poly rock pieces form an irregular arch and overhang around the dark mouth.
	# Existing rock meshes keep the cave in the same stylised language as the rest of the bank.
	var bounds_cache: Dictionary = {}
	var specs: Array[Dictionary] = [
		{"name": "CaveRockBack", "off": c - forward * 0.80, "y": 0.38, "scale": 0.70,
			"key": "rock_medium_1", "mat": dark_rock},
		{"name": "CaveRockOverhang", "off": c + forward * 0.14, "y": 0.42, "scale": 0.64,
			"key": "rock_medium_2", "mat": dark_rock},
		{"name": "CaveRockSideA", "off": c + side_axis * 0.92 + forward * 0.02, "y": 0.10,
			"scale": 0.60, "key": "rock_medium_1", "mat": wet_rock},
		{"name": "CaveRockSideB", "off": c - side_axis * 0.92 + forward * 0.02, "y": 0.07,
			"scale": 0.62, "key": "rock_medium_2", "mat": wet_rock},
		{"name": "CaveRockCrown", "off": c - forward * 0.20 + side_axis * 0.34, "y": 0.88,
			"scale": 0.50, "key": "rock_medium_1", "mat": dark_rock},
		{"name": "CaveRockLipA", "off": c + forward * 0.46 + side_axis * 0.72, "y": 0.02,
			"scale": 0.46, "key": "rock_medium_2", "mat": wet_rock},
		{"name": "CaveRockLipB", "off": c + forward * 0.44 - side_axis * 0.68, "y": -0.02,
			"scale": 0.48, "key": "rock_medium_1", "mat": wet_rock},
	]
	for spec: Dictionary in specs:
		var off: Vector2 = spec["off"] as Vector2
		var rock_centre: Vector3 = centre + Vector3(off.x, float(spec["y"]), off.y)
		var rock: Node3D = _place_scaled_scatter(
			cave_node, body, str(spec["key"]), rock_centre,
			rng.randf_range(0.0, TAU), float(spec["scale"]), bounds_cache
		)
		if rock != null:
			rock.name = str(spec["name"])
			_apply_material_override(rock, spec["mat"] as Material)
	# A few broken submerged stones scatter around the foot of the overhang.
	var low_offsets: Array[Vector2] = [
		Vector2(-1.35, 0.15), Vector2(0.35, -1.35), Vector2(-0.55, 1.45), Vector2(1.65, 0.60),
	]
	for index: int in low_offsets.size():
		var p: Vector2 = c + low_offsets[index]
		var bed: float = WaterVolume3D.bed_height_local(p.x, p.y)
		var low_pos: Vector3 = centre + Vector3(p.x, bed + 0.10, p.y)
		var stone: Node3D = ModelLibrary.nature(
			"rock_medium_1" if index % 2 == 0 else "rock_medium_2"
		).instantiate() as Node3D
		if stone == null:
			continue
		stone.name = "CaveRockLow%d" % index
		stone.position = low_pos
		stone.rotation.y = rng.randf_range(0.0, TAU)
		stone.scale = Vector3(
			rng.randf_range(0.36, 0.52), rng.randf_range(0.26, 0.38),
			rng.randf_range(0.34, 0.50)
		)
		_apply_material_override(stone, wet_rock)
		cave_node.add_child(stone)


## Exposed roots running out from a tree base down the bank: slim dark ridges half buried in
## the slope, not another crate-like prop.
func _spring_add_tree_roots(
	root: Node3D, centre: Vector3, tree_pos: Vector3, tree_yaw: float,
	material: Material, rng: RandomNumberGenerator
) -> void:
	for index: int in 3:
		var angle: float = tree_yaw + float(index) * TAU / 3.0 + rng.randf_range(-0.35, 0.35)
		var reach: float = rng.randf_range(0.60, 1.15)
		var local_x: float = tree_pos.x - centre.x + cos(angle) * reach
		var local_z: float = tree_pos.z - centre.z + sin(angle) * reach
		var end_ground: float = _spring_ground_y(Vector2(local_x, local_z))
		var start: Vector3 = tree_pos + Vector3(0.0, 0.24, 0.0)
		var end: Vector3 = centre + Vector3(local_x, end_ground + 0.04, local_z)
		var span: Vector3 = end - start
		var planar: float = Vector2(span.x, span.z).length()
		if planar < 0.2:
			continue
		var yaw: float = atan2(span.x, span.z)
		var pitch: float = atan2(-span.y, planar)
		var mid: Vector3 = (start + end) * 0.5
		var root_box: MeshInstance3D = _spring_box(
			root, null, "SpringRoot_%d_%d" % [int(tree_pos.x * 10.0), index], mid,
			Vector3(0.10, 0.08, span.length()), material, yaw, pitch, false
		)
		root_box.rotation.z = rng.randf_range(-0.18, 0.18)


func _spring_build_groundcover(root: Node3D, centre: Vector3, rng: RandomNumberGenerator) -> void:
	var specs: Array[Dictionary] = [
		{"key": "fern", "count": 34, "scale_min": 0.65, "scale_max": 1.15},
		{"key": "grass_tall", "count": 46, "scale_min": 0.55, "scale_max": 1.00},
		{"key": "grass_short", "count": 56, "scale_min": 0.65, "scale_max": 1.10},
		{"key": "plant", "count": 24, "scale_min": 0.65, "scale_max": 1.10},
	]
	for spec: Dictionary in specs:
		var key: String = str(spec["key"])
		var mesh: Mesh = _spring_single_mesh(key)
		if mesh == null:
			continue
		var count: int = int(spec["count"])
		var transforms: Array[Transform3D] = []
		var attempts: int = 0
		while transforms.size() < count and attempts < count * 16:
			attempts += 1
			var angle: float = rng.randf_range(0.0, TAU)
			var shore: float = WaterVolume3D.shore_radius_at(angle)
			var t: float = rng.randf_range(1.03, 2.65)
			var local: Vector2 = Vector2(cos(angle) * shore * t, sin(angle) * shore * t)
			if local.length() > 21.0 or local.x > 3.1:
				continue
			if WaterVolume3D.stream_distance_local(local.x, local.y) < 1.02:
				continue
			if not _spring_shore_clear(local, 0.10) or not _spring_structure_clear(local, 0.35):
				continue
			if WaterVolume3D.stream_distance_local(local.x, local.y) < 1.30:
				continue
			var world_pos: Vector3 = centre + Vector3(local.x, _spring_ground_y(local), local.y)
			if not _road_clear(world_pos):
				continue
			var scale: float = rng.randf_range(float(spec["scale_min"]), float(spec["scale_max"]))
			var basis: Basis = Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * scale)
			transforms.append(Transform3D(basis, world_pos))
		if transforms.is_empty():
			continue
		var batch: MultiMesh = MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = mesh
		batch.instance_count = transforms.size()
		var union: AABB = AABB()
		for index: int in transforms.size():
			batch.set_instance_transform(index, transforms[index])
			var box: AABB = transforms[index] * mesh.get_aabb()
			union = box if index == 0 else union.merge(box)
		batch.custom_aabb = union
		var batch_node: MultiMeshInstance3D = MultiMeshInstance3D.new()
		batch_node.name = "SpringCover_%s" % key
		batch_node.multimesh = batch
		batch_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		batch_node.custom_aabb = union
		root.add_child(batch_node)


func _spring_single_mesh(key: String) -> Mesh:
	var packed: PackedScene = ModelLibrary.nature(key)
	if packed == null:
		return null
	var instance: Node = packed.instantiate()
	if instance == null:
		return null
	var mesh: Mesh = null
	for node: Node in ModelLibrary.collect_nodes_of_class(instance, "MeshInstance3D"):
		var mesh_instance: MeshInstance3D = node as MeshInstance3D
		if mesh_instance != null and mesh_instance.mesh != null:
			mesh = mesh_instance.mesh
			break
	instance.free()
	return mesh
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


func _spring_apron_height(x: float, z: float) -> float:
	var bed: float = WaterVolume3D.bed_height_local(x, z)
	if bed < -0.0001:
		return bed
	var inside_hole: bool = (
		x >= WaterVolume3D.CARVE_MIN.x and x <= WaterVolume3D.CARVE_MAX.x
		and z >= WaterVolume3D.CARVE_MIN.y and z <= WaterVolume3D.CARVE_MAX.y
	)
	if inside_hole:
		return WaterVolume3D.ground_relief_local(x, z)
	return -0.03


## The basin, its stream channel and the surrounding apron as one vertex-coloured grid mesh.
## The grid follows the mesh's own height function, so the bowl, stream, bank relief and outer
## apron share smooth normals and colours with no seam between separate meshes.
func _spring_basin_mesh() -> ArrayMesh:
	var margin: float = WaterVolume3D.APRON_MARGIN
	var apron_min: Vector2 = WaterVolume3D.CARVE_MIN - Vector2(margin, margin)
	var apron_max: Vector2 = WaterVolume3D.CARVE_MAX + Vector2(margin, margin)
	var cell: float = 0.65
	var nx: int = int(ceil((apron_max.x - apron_min.x) / cell))
	var nz: int = int(ceil((apron_max.y - apron_min.y) / cell))
	var step_x: float = (apron_max.x - apron_min.x) / float(nx)
	var step_z: float = (apron_max.y - apron_min.y) / float(nz)
	var row: int = nx + 1
	var heights: PackedFloat32Array = PackedFloat32Array()
	heights.resize(row * (nz + 1))
	for iz: int in (nz + 1):
		for ix: int in (nx + 1):
			var x: float = apron_min.x + float(ix) * step_x
			var z: float = apron_min.y + float(iz) * step_z
			heights[iz * row + ix] = _spring_apron_height(x, z)
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz: int in (nz + 1):
		for ix: int in (nx + 1):
			var index: int = iz * row + ix
			var x: float = apron_min.x + float(ix) * step_x
			var z: float = apron_min.y + float(iz) * step_z
			var left_index: int = index - 1 if ix > 0 else index
			var right_index: int = index + 1 if ix < nx else index
			var up_index: int = index - row if iz > 0 else index
			var down_index: int = index + row if iz < nz else index
			var span_x: float = step_x * (2.0 if ix > 0 and ix < nx else 1.0)
			var span_z: float = step_z * (2.0 if iz > 0 and iz < nz else 1.0)
			var dhdx: float = (heights[right_index] - heights[left_index]) / span_x
			var dhdz: float = (heights[down_index] - heights[up_index]) / span_z
			tool.set_normal(Vector3(-dhdx, 1.0, -dhdz).normalized())
			tool.set_color(_spring_apron_colour(x, z))
			tool.add_vertex(Vector3(x, heights[index], z))
	for iz: int in nz:
		for ix: int in nx:
			var i0: int = iz * row + ix
			var i1: int = i0 + row
			var i2: int = i0 + 1
			var i3: int = i1 + 1
			tool.add_index(i0)
			tool.add_index(i2)
			tool.add_index(i1)
			tool.add_index(i1)
			tool.add_index(i2)
			tool.add_index(i3)
	return tool.commit() as ArrayMesh


## Ground colour on the apron: deep blue-green bed under the water (darkest around the source
## cave), wet earth and pebbles at the waterline, dark mossy soil and exposed rock on the
## slopes, and the village grass colour only where the terrain fades out at the boundary.
func _spring_apron_colour(x: float, z: float) -> Color:
	var distance: float = sqrt(x * x + z * z)
	var angle: float = atan2(z, x)
	var shore: float = WaterVolume3D.shore_radius_at(angle)
	var t: float = distance / maxf(shore, 0.001)
	var stream: Vector3 = WaterVolume3D.stream_at(x, z)
	if t < 1.0:
		var bed_colour: Color = _spring_bed_colour(t)
		# The source pocket and cave mouth fall into a deeper blue-black.
		var source_distance: float = Vector2(x, z).distance_to(WaterVolume3D.SOURCE_LOCAL)
		var source_mix: float = 1.0 - smoothstep(0.7, 4.4, source_distance)
		bed_colour = bed_colour.lerp(Color(0.006, 0.024, 0.040), source_mix * 0.78)
		# Mottled bed keeps the shallow water from reading as a flat coloured disc.
		var mottle: float = 0.5 + 0.5 * sin(x * 1.7 + z * 0.9) * sin(x * 0.6 - z * 1.3)
		bed_colour = bed_colour * (0.86 + 0.22 * mottle)
		bed_colour.a = 1.0
		return bed_colour
	if stream.x > 0.0001:
		var wet_colour: Color = Color(0.220, 0.260, 0.205)
		var pebble_colour: Color = Color(0.420, 0.395, 0.300)
		var strength: float = clampf(stream.x / maxf(WaterVolume3D.STREAM_DEPTH_START, 0.001), 0.0, 1.0)
		var stream_noise: float = 0.5 + 0.5 * sin(x * 2.1 + z * 1.4)
		return pebble_colour.lerp(wet_colour, 0.35 + 0.40 * strength + 0.15 * stream_noise)
	var world_x: float = SITE_COLD_SPRING.x + x
	var world_z: float = SITE_COLD_SPRING.z + z
	var ground: Color = _ground_colour(world_x, world_z)
	var relief: float = WaterVolume3D.ground_relief_local(x, z)
	var shore_gap: float = maxf(0.0, (t - 1.0) * shore)
	var stream_edge: float = WaterVolume3D.stream_distance_local(x, z)
	var bank_mix: float = clampf(
		maxf(1.0 - smoothstep(0.0, 1.6, shore_gap), 1.0 - smoothstep(1.0, 2.0, stream_edge)),
		0.0, 1.0
	)
	var patch: float = 0.5 + 0.5 * sin(x * 0.53 + z * 0.41 + 1.3) * sin(x * 0.21 - z * 0.37)
	var soil_colour: Color = Color(0.300, 0.250, 0.165)
	var moss_colour: Color = Color(0.190, 0.300, 0.120)
	var rock_colour: Color = Color(0.360, 0.345, 0.300)
	var forest_mix: float = smoothstep(0.08, 1.80, relief)
	var colour: Color = ground.lerp(moss_colour, forest_mix * 0.35)
	colour = colour.lerp(soil_colour, clampf(forest_mix * 0.42 + patch * 0.14, 0.0, 1.0))
	# Exposed rock faces where the bank is steepest.
	var dx: float = WaterVolume3D.ground_relief_local(x + 0.35, z) \
		- WaterVolume3D.ground_relief_local(x - 0.35, z)
	var dz: float = WaterVolume3D.ground_relief_local(x, z + 0.35) \
		- WaterVolume3D.ground_relief_local(x, z - 0.35)
	var slope: float = sqrt(dx * dx + dz * dz) / 0.70
	colour = colour.lerp(rock_colour, smoothstep(0.50, 1.10, slope) * 0.65)
	# Wet earth at the waterline, broken up by noise so there is no circular sand collar.
	var break_noise: float = 0.35 + 0.65 * (0.5 + 0.5 * sin(x * 1.9 + z * 1.1 + 0.7)
		* sin(x * 0.9 - z * 1.7))
	colour = colour.lerp(Color(0.250, 0.225, 0.160), bank_mix * 0.55 * break_noise)
	var pebble_patch: float = (1.0 - smoothstep(0.0, 0.50, shore_gap)) \
		* smoothstep(0.62, 0.88, break_noise)
	colour = colour.lerp(Color(0.455, 0.420, 0.335), pebble_patch * 0.55)
	colour = colour * (0.92 + 0.12 * patch)
	colour.a = 1.0
	return colour


## The painted bed's radial gradient, sampled by normalised radius t (0 at the centre, 1 at the
## shoreline).
func _spring_bed_colour(t: float) -> Color:
	t = clampf(t, 0.0, 1.0)
	for index: int in range(1, SPRING_BED_STOPS.size()):
		if t <= SPRING_BED_STOPS[index]:
			var span: float = SPRING_BED_STOPS[index] - SPRING_BED_STOPS[index - 1]
			var local_t: float = 0.0 if span <= 0.0 else (t - SPRING_BED_STOPS[index - 1]) / span
			return SPRING_BED_TINTS[index - 1].lerp(SPRING_BED_TINTS[index], local_t)
	return SPRING_BED_TINTS[SPRING_BED_TINTS.size() - 1]


## The visible basin water sheet: a polar mesh that follows the irregular shoreline, with
## UV.x = normalised depth parameter and UV.y = shoreline proximity for the shader's UV mode.
func _spring_surface_mesh() -> ArrayMesh:
	const SEGMENTS: int = 84
	const RINGS: int = 12
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	tool.set_uv(Vector2(0.0, 0.0))
	tool.add_vertex(Vector3.ZERO)
	for ring: int in range(1, RINGS + 1):
		var t: float = float(ring) / float(RINGS)
		for segment: int in range(SEGMENTS):
			var angle: float = TAU * float(segment) / float(SEGMENTS)
			var radius: float = WaterVolume3D.shore_radius_at(angle) \
				* WaterVolume3D.WATER_RADIUS_SCALE * t
			var px: float = cos(angle) * radius
			var pz: float = sin(angle) * radius
			# The shader's depth parameter follows the real basin bed, so the offset source
			# pocket reads darker than the flat floor even from the same radial distance.
			var bed: float = WaterVolume3D.bed_height_local(px, pz)
			var depth: float = maxf(0.0, -bed)
			var depth_t: float = clampf(
				1.0 - depth / (WaterVolume3D.SOURCE_DEPTH * 0.85), 0.0, 1.0
			)
			tool.set_normal(Vector3.UP)
			tool.set_uv(Vector2(depth_t, t))
			tool.add_vertex(Vector3(px, 0.0, pz))
	for segment: int in range(SEGMENTS):
		var next: int = (segment + 1) % SEGMENTS
		tool.add_index(0)
		tool.add_index(1 + segment)
		tool.add_index(1 + next)
	for ring: int in range(1, RINGS):
		var inner_start: int = 1 + (ring - 1) * SEGMENTS
		var outer_start: int = 1 + ring * SEGMENTS
		for segment: int in range(SEGMENTS):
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


func _spring_stream_point(points: Array[Vector2], t: float) -> Vector2:
	var scaled: float = clampf(t, 0.0, 1.0) * float(points.size() - 1)
	var index: int = mini(int(floor(scaled)), points.size() - 2)
	return points[index].lerp(points[index + 1], scaled - float(index))


## The outflow stream's thin water sheet: a ribbon along the stream centreline that carries the
## shader's UV depth and edge values.
func _spring_stream_surface_mesh() -> ArrayMesh:
	var points: Array[Vector2] = WaterVolume3D.STREAM_POINTS
	var segments: int = points.size() - 1
	var subdivisions: int = 5
	var steps: int = segments * subdivisions
	var columns: int = 3
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for step: int in range(steps + 1):
		var along: float = float(step) / float(steps)
		var centre: Vector2 = _spring_stream_point(points, along)
		var ahead: Vector2 = _spring_stream_point(points, minf(1.0, along + 0.02))
		var behind: Vector2 = _spring_stream_point(points, maxf(0.0, along - 0.02))
		var tangent: Vector2 = (ahead - behind).normalized()
		if tangent.length_squared() < 0.0001:
			tangent = Vector2(-1.0, 0.0)
		var normal: Vector2 = Vector2(-tangent.y, tangent.x)
		var half_width: float = 0.5 * lerpf(
			WaterVolume3D.STREAM_WIDTH_START, WaterVolume3D.STREAM_WIDTH_END, along
		) * 0.92
		for col: int in range(columns):
			var u: float = float(col) / float(columns - 1) * 2.0 - 1.0
			var point: Vector2 = centre + normal * (u * half_width)
			var edge: float = absf(u)
			tool.set_normal(Vector3.UP)
			tool.set_uv(Vector2(0.58 + 0.32 * edge, edge))
			tool.add_vertex(Vector3(point.x, 0.0, point.y))
	for step: int in range(steps):
		for col: int in range(columns - 1):
			var a: int = step * columns + col
			var b: int = a + 1
			var c: int = a + columns
			var d: int = c + 1
			tool.add_index(a)
			tool.add_index(c)
			tool.add_index(b)
			tool.add_index(b)
			tool.add_index(c)
			tool.add_index(d)
	return tool.commit() as ArrayMesh


func _setup_road_location() -> void:
	if hub_mode:
		return
	var root: Node3D = _node(ROAD_BLOCK_ROOT)
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "RoadBlockBody"
	root.add_child(body)
	_road_block = body
	_road_block_colliders = []
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20261030
	_road_block_fallen_tree(root, body, rng)
	_add_road_gate_arms(body)
	_sync_road_block()


## Two invisible meadow arms on the tree's line, joining its ends to the existing world
## boundary. They are thin, tall enough that a jump cannot clear them, and deliberately have
## no mesh: the learner sees only the fallen tree. Both shapes are appended to the same
## collider list, so `_sync_road_block()` opens the whole gate on Road completion.
func _add_road_gate_arms(body: StaticBody3D) -> void:
	var inner_x: float = FALLEN_TREE_LENGTH * 0.5 - ROAD_GATE_ARM_OVERLAP
	var outer_x: float = GROUND_HALF_X - BOUNDARY_INSET
	for side: float in [-1.0, 1.0]:
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(outer_x - inner_x, ROAD_GATE_ARM_HEIGHT, ROAD_GATE_ARM_THICKNESS)
		var shape: CollisionShape3D = CollisionShape3D.new()
		shape.name = "RoadGateArmEast" if side > 0.0 else "RoadGateArmWest"
		shape.shape = box
		shape.position = Vector3(
			side * (inner_x + outer_x) * 0.5,
			ROAD_GATE_ARM_HEIGHT * 0.5,
			ROAD_BLOCK_LINE_Z
		)
		shape.set_meta("road_block_part", "gate")
		body.add_child(shape)
		_road_block_colliders.append(shape)


## Authoritative road-gate completion: Home's mission is done AND Road PLAY is durably
## recorded complete -- either the canonical step4 trail record or the session attempt
## record Road PLAY writes in the same batch. Step4 alone is not sufficient (the
## sequential unlock chain intends Home first, and review-mode/legacy saves must not
## skip it), and a session-only record (legacy v1 migration, generic session path) is
## real PLAY completion that must not lock the learner out forever. Steps 1-3 and
## destination unlock alone satisfy neither side.
func _road_gate_completed() -> bool:
	return GameState.is_mission_completed(HOME_LOCATION_ID) and (
		GameState.word_trail_completed(ROAD_LOCATION_ID)
		or GameState.is_mission_completed(ROAD_LOCATION_ID))


## Every collider currently under RoadBlockBody, read live from the tree. The sync must
## sweep the body's actual children -- never a cached list from build time -- so "tree
## hidden" always means "every shape under the body disabled", even if a builder ever
## adds a shape it does not return.
func _road_block_shapes() -> Array[CollisionShape3D]:
	var shapes: Array[CollisionShape3D] = []
	if _road_block == null or not is_instance_valid(_road_block):
		return shapes
	for child: Node in _road_block.get_children():
		var shape: CollisionShape3D = child as CollisionShape3D
		if shape != null:
			shapes.append(shape)
	return shapes


## Hides or shows the roadblock from `_road_gate_completed()`.
## Called from `_ready()` and from the `progression_changed` connection, so the barrier
## reacts live when the overlay hands completion back to the world.
## The SAME `completed` value drives both visibility and every collider: a tree that is
## drawn must be solid, and a completed Road removes the tree and opens the street together.
## REVIEW MODE only bypasses activity access; it never writes completion and never changes
## this gate, so it cannot leave a visible obstacle with disabled collision.
func _sync_road_block() -> void:
	if _road_block == null or not is_instance_valid(_road_block):
		return
	if hub_mode:
		return
	var completed: bool = _road_gate_completed()
	var root: Node3D = _road_block.get_parent() as Node3D
	if root != null:
		root.visible = not completed
	for shape: CollisionShape3D in _road_block_shapes():
		var is_gate: bool = str(shape.get_meta("road_block_part", "")) == "gate"
		shape.disabled = completed or (_road_gate_arms_suppressed and is_gate)


## Suppresses (or restores) ONLY the invisible gate arms; see the flag's
## declaration. Prior disabled states are captured on suppress and restored
## exactly on release, then _sync_road_block re-derives from progression.
func set_road_gate_arms_suppressed(suppressed: bool) -> void:
	if suppressed == _road_gate_arms_suppressed:
		return
	_road_gate_arms_suppressed = suppressed
	if suppressed:
		_gate_arm_prior_disabled.clear()
		for shape: CollisionShape3D in _road_block_shapes():
			if str(shape.get_meta("road_block_part", "")) == "gate":
				_gate_arm_prior_disabled[shape.get_instance_id()] = shape.disabled
				shape.disabled = true
	else:
		for shape: CollisionShape3D in _road_block_shapes():
			if str(shape.get_meta("road_block_part", "")) == "gate":
				shape.disabled = bool(_gate_arm_prior_disabled.get(
					shape.get_instance_id(), false))
		_gate_arm_prior_disabled.clear()
		_sync_road_block()


## The Road obstacle: one windthrown tree, built by `RoadBlockFallenTree`. The shapes it
## returns are kept so `_sync_road_block()` can disable them with the progression gate.
func _road_block_fallen_tree(root: Node3D, body: StaticBody3D, rng: RandomNumberGenerator) -> void:
	_road_block_colliders = RoadBlockFallenTree.build(
		root, body, ROAD_BLOCK_LINE_Z, FALLEN_TREE_LENGTH, FALLEN_TREE_RADIUS, rng
	)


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
## The Church location (Day 3): a Filipino provincial parish church, built by `ParishChurch`.
## The old Medieval-Village box, its roof, belfry, gable infill and the whole churchyard fence
## and gate were removed with it. The churchyard is open now; the Day 3 signpost stays at the
## same anchor on the new forecourt, so interaction, framing and progression are unchanged.
func _setup_church() -> void:
	ParishChurch.build(self, CHURCH_CENTER)


## The School location: the final destination of the journey - a school building
## with a playground, flagpole, and a welcoming entrance.
func _setup_school() -> void:
	var root: Node3D = _node("School")
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "SchoolBody"
	root.add_child(body)

	# The old house-like front building and every School-owned fence are gone. The complete four-
	# building MAGLAMBING INTEGRATED SCHOOL, including its own flagpole and courtyard, is built by
	# `SchoolCampus`; this node keeps only the perimeter ring trees outside the new footprints.

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20261019
	for i: int in 8:
		var tree: Node3D = ModelLibrary.nature("tree_common_1").instantiate() as Node3D
		if tree != null:
			var angle: float = i * TAU / 8.0
			var tree_pos: Vector3 = SITE_SCHOOL + Vector3(sin(angle) * 18.0, 0.0, cos(angle) * 18.0)
			if not _road_clear(tree_pos):
				tree.free()
				continue
			if _in_arrival_camera_corridor(tree_pos):
				tree.free()
				continue
			# The radius-18 ring crossed the school footprints at (29,-140), (23.7,-152.7)
			# and (11,-158). Drop those trunks instead of growing them through classrooms.
			if not SchoolCampus.building_clear(tree_pos, 2.0):
				tree.free()
				continue
			tree.position = tree_pos
			tree.rotation.y = rng.randf_range(0.0, TAU)
			tree.scale = Vector3.ONE * rng.randf_range(0.9, 1.3)
			root.add_child(tree)
			_add_solid_nature_collider(tree, "tree_common_1")

	# The campus itself is built by the _setup_school_* steps that follow in
	# the build list (grounds, one step per building, amenities,
	# landscaping + the vegetation-overlap clear), so no single school frame
	# carries the whole campus (measured ~600 ms unsliced).


## SchoolCampus root, created exactly as SchoolCampus.build() creates it.
func _school_campus_root() -> Node3D:
	var existing: Node = get_node_or_null("SchoolCampus")
	if existing != null:
		return existing as Node3D
	var root: Node3D = Node3D.new()
	root.name = "SchoolCampus"
	add_child(root)
	return root


func _setup_school_grounds() -> void:
	SchoolCampus._build_grounds(_school_campus_root())


## Per-building steps. Parameters mirror SchoolCampus._build_buildings
## exactly -- KEEP IN SYNC if the campus layout changes there.
func _setup_school_building_d() -> void:
	SchoolCampus._building(_school_campus_root(), "D", Vector3(12.5, 0.0, -141.0), PI * 0.5,
		["PRINCIPAL", "FACULTY ROOM", "CLINIC", "GUIDANCE / RECORDS", "CANTEEN"],
		["office", "faculty", "clinic", "guidance", "canteen"], 1, 5.5)


func _setup_school_building_c() -> void:
	SchoolCampus._building(_school_campus_root(), "C", Vector3(12.5, 0.0, -175.0), PI * 0.5,
		["LIBRARY", "COMPUTER LAB", "SCIENCE ROOM", "READING ROOM"],
		["library", "computer", "science", "reading"], 1, 7.0)


func _setup_school_building_a() -> void:
	SchoolCampus._building(_school_campus_root(), "A", Vector3(38.0, 0.0, -143.0), -PI * 0.5,
		["GRADE 1", "GRADE 2", "GRADE 3"],
		["class", "class", "class"], 2, 7.0)


func _setup_school_building_b() -> void:
	SchoolCampus._building(_school_campus_root(), "B", Vector3(38.5, 0.0, -175.0), -PI * 0.5,
		["CLASSROOM 1", "CLASSROOM 2", "CLASSROOM 3", "CLASSROOM 4"],
		["class", "class", "class", "class"], 1, 7.0)


func _setup_school_amenities() -> void:
	SchoolCampus._build_amenities(_school_campus_root())


func _setup_school_landscaping() -> void:
	SchoolCampus._build_landscaping(_school_campus_root())
	_clear_school_vegetation_overlaps()


func _clear_school_vegetation_overlaps() -> void:
	var campus: Node3D = get_node_or_null("SchoolCampus") as Node3D
	var props: Node3D = get_node_or_null("Props") as Node3D
	var meadow: Node3D = get_node_or_null("MeadowDetails") as Node3D
	for container: Node3D in [props, meadow, get_node_or_null("School") as Node3D]:
		if container == null:
			continue
		for child: Node in container.get_children():
			if campus != null and campus.is_ancestor_of(child):
				continue
			var hit := false
			for n in _subtree_nodes(child):
				if not (n is MeshInstance3D):
					continue
				var nn := String(n.name).to_lower()
				if not ("tree" in nn or "leaves" in nn or "trunk" in nn or "log" in nn):
					continue
				var mi := n as MeshInstance3D
				var aabb := mi.global_transform * mi.get_aabb()
				var flat := AABB(Vector3(aabb.position.x, -1.0, aabb.position.z), Vector3(aabb.size.x, 10.0, aabb.size.z))
				for box in SchoolCampus.BUILDING_CLEARANCES:
					if flat.intersects(box):
						hit = true
						break
				# Keep the central playground open.
				var centre := Vector3((aabb.position.x + aabb.end.x) * 0.5, 0.0, (aabb.position.z + aabb.end.z) * 0.5)
				if centre.x > 17.5 and centre.x < 32.7 and centre.z > -157.5 and centre.z < -132.5:
					hit = true
				if hit:
					break
			if hit:
				_free_nature_instance(child)


## Frees a pruned nature instance together with every collider it owns.
## Colliders live under NatureCollision, not under the instance, so freeing the
## instance alone would leave an active invisible shape behind.
func _free_nature_instance(instance: Node) -> void:
	for n: Node in _subtree_nodes(instance):
		if not n.has_meta("nature_collider_path"):
			continue
		var collider_path: Variant = n.get_meta("nature_collider_path")
		if collider_path is NodePath:
			var collider: Node = get_node_or_null(collider_path as NodePath)
			if collider != null:
				collider.free()
	instance.free()


func _subtree_nodes(node: Node) -> Array:
	var out := [node]
	for c in node.get_children():
		out.append_array(_subtree_nodes(c))
	return out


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
		_markers.append(entry)
	if not _markers.is_empty():
		var first: Dictionary = _markers[0]
		_marker_ring = first.get("ring", null) as MeshInstance3D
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
	if _camera_rig != null:
		_camera_rig.follow_paused = false
	if _touch_pad != null:
		_touch_pad.release_all()
		_touch_pad.input_enabled = true
	if _camera_control != null:
		_camera_control.release_all()
		_camera_control.input_enabled = true
	if _run_button != null:
		_run_button.disabled = false
	if _jog_button != null:
		_jog_button.disabled = false
	if _jump_button != null:
		_jump_button.disabled = false
	if _home_button != null:
		_home_button.disabled = false
	if _reset_button != null:
		_reset_button.disabled = false
	if _player == null:
		return
	if _road_gate_arms_suppressed:
		# LEARN exploration may have walked the learner north of the gate
		# line while the arms were suppressed. Before the arms re-solidify
		# and control returns, settle them back on the south side if Step 4
		# is still incomplete (never teleport a legitimately cleared road).
		if not _road_gate_completed() \
				and _player.global_position.z < -18.9:
			_player.global_position = Vector3(
				clampf(_player.global_position.x, -5.90, -5.25),
				_player.global_position.y, -18.0)
		set_road_gate_arms_suppressed(false)
	_player.control_enabled = true
	_player.simulate_physics = true
	_player.external_direction = Vector2.ZERO
	_player.external_jump = false
	_player.external_walk = false
	_player.external_jog = false
	_player.external_sprint = false
	if _jog_button != null:
		_jog_button.set_pressed_no_signal(false)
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
		# Outside the koral fence (front line z = COTTAGE.z + 8.0), on the roadside
		# verge beside the gate approach: the sign stands where approaching players
		# see it before reaching the gate, clear of the road, gate and fence posts.
		# (It previously sat inside the yard at the porch canopy's west edge.) The
		# ring, prompt and camera framing travel with this anchor.
		"anchor": COTTAGE + Vector3(-2.6, 0.0, 9.2),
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
		# Nudged north and slightly west of the storefront so the signpost frames the shop
		# instead of standing in front of the serving counter. The ring and trigger travel
		# with this anchor, so interaction is unchanged.
		"anchor": Vector3(STORE.x - 6.4, 0.0, STORE.z - 2.6),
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
		# Marker stands OUTSIDE the entrance, on the exterior approach lawn left (west)
		# of the gate, from the approaching player's viewpoint. The gate boundary is
		# z = -126.0 (gate posts x 21.25..28.95), so this is 4.5 m in front of it and
		# 2.45 m clear of the west post: unmistakably outside, never in the courtyard.
		# The board keeps facing +Z, which is the direction the player approaches from.
		"anchor": Vector3(18.8, 0.0, -121.5),
		"camera_offset": Vector3(0.0, 8.0, 13.0),
		"camera_look": Vector3(0.0, 1.5, -14.0),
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
	return _enter_prompt_text_for(title, OS.has_feature("mobile"))


static func _enter_prompt_text_for(title: String, is_mobile: bool) -> String:
	return ("TAP TO ENTER %s" % title.to_upper() if is_mobile
		else "E - ENTER %s" % title.to_upper())


static func _start_prompt_text_for(is_mobile: bool) -> String:
	return "TAP TO START" if is_mobile else "E - START"


func _start_prompt_text() -> String:
	return _start_prompt_text_for(OS.has_feature("mobile"))


## True once Home has any durable progress (a PLAY attempt result or any
## finished Home step record). Opening the activity without recording
## anything still counts as initial, so START remains until progress exists.
func _home_started() -> bool:
	if not GameState.result_for(HOME_LOCATION_ID).is_empty():
		return true
	var trail: Variant = GameState.word_trail.get(HOME_LOCATION_ID, {})
	if typeof(trail) == TYPE_DICTIONARY:
		var steps: Variant = (trail as Dictionary).get("steps", {})
		if typeof(steps) == TYPE_DICTIONARY and not (steps as Dictionary).is_empty():
			return true
	return false


func _is_initial_home_start(location_id: String) -> bool:
	return location_id == HOME_LOCATION_ID and not _home_started()


## Points both prompts at the marker the learner is standing at: the floating signpost label
## and the HUD line. Called when the active marker changes, so the text always names the
## place the interaction will open.
func _update_prompt_texts(entry: Dictionary) -> void:
	var title: String = str(entry.get("title", ""))
	if title.is_empty():
		return
	var location_id: String = str(entry.get("id", ""))
	var locked: bool = not location_id.is_empty() \
		and not GameState.progression().can_start_session(
			location_id, GameState.unlocked_locations)
	if _prompt != null:
		if locked:
			_prompt.text = GameState.progression().access_message(
				location_id, GameState.unlocked_locations)
		elif _is_initial_home_start(location_id):
			_prompt.text = _start_prompt_text()
		else:
			_prompt.text = _enter_prompt_text(title)
	_fit_prompt_panel()
## Returns true while the learner is standing in a marker's ring. Also drives that marker's
## prompt and pulse.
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
	_marker_ring = closest.get("ring", null) as MeshInstance3D
	# Every marker's prompt follows its own ring, so two destinations in range cannot leave two
	# interaction labels floating in the village.
	for entry: Dictionary in _markers:
		var ring: Variant = entry.get("ring", null)
		if ring is MeshInstance3D:
			var pulse: float = 1.0 + 0.08 * sin(Time.get_ticks_msec() * 0.004)
			(ring as MeshInstance3D).scale = Vector3(pulse, 1.0, pulse)
	_set_prompt_visible(near)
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
		if _prompt != null:
			_prompt.text = GameState.progression().access_message(
				location_id, GameState.unlocked_locations)
			_set_prompt_visible(true)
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
		if _camera_rig != null:
			_camera_rig.follow_paused = true
		_set_prompt_visible(false)
		print("VillageWorld: opened activity overlay for '%s' at %s" % [
			location_id, str(_player.global_position),
		])
		print("[WQ-PERF] stage=activity_opened path=%s t_ms=%d" % [
			location_id, Time.get_ticks_msec()])
func _on_jump_pressed() -> void:
	if _player == null:
		return
	if _overlay != null and _overlay.is_open():
		return
	_player.request_jump()
## The three gears are one choice, not three: lighting any one hands the other two back, so the lit
## button is always the gear the avatar is actually in and two modes can never fight over the target
## speed. RUN wins when it is switched on last, WALK is the slowest, JOG sits between them.
func _on_run_toggled(pressed: bool) -> void:
	if _player != null:
		_player.external_sprint = pressed
		if pressed:
			_clear_walk_toggle()
			_clear_jog_toggle()
	_sync_gear_styles()
func _on_jog_toggled(pressed: bool) -> void:
	if _player != null:
		_player.external_jog = pressed
	if pressed:
		_clear_walk_toggle()
		_clear_run_toggle()
	_sync_gear_styles()
## Clears the internal stroll gear (no HUD button any more; the walk gait
## remains the default travel state and the desktop CTRL stroll route).
func _clear_walk_toggle() -> void:
	if _player != null:
		_player.external_walk = false
func _clear_jog_toggle() -> void:
	if _jog_button != null:
		_jog_button.set_pressed_no_signal(false)
	if _player != null:
		_player.external_jog = false
func _clear_run_toggle() -> void:
	if _run_button != null:
		_run_button.set_pressed_no_signal(false)
	if _player != null:
		_player.external_sprint = false


## Village button palette (existing WQStyles infra only, pale MOBA direction):
## gears = pale-sage family with ink text, active = muted green + gold border
## (no text suffix/badge); JUMP = soft blue; HOME/RESET = soft ivory utility.
## Every state key is set explicitly (no grey-flash fallback).
func _apply_button_styles(button: Button, mode: String) -> void:
	if button == null:
		return
	var text_color: Color = HUD_INK
	var hover_style: StyleBoxFlat = null
	for state_name: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var style: StyleBoxFlat
		match mode:
			"gear_on":
				style = WQStyles.signpost(HUD_MUTED_GREEN, state_name)
				style.border_color = WQColors.GOLD_EDGE
				style.set_border_width_all(4)
			"jump":
				style = WQStyles.signpost(HUD_SOFT_BLUE, state_name)
			"utility":
				style = WQStyles.signpost(HUD_PALE_IVORY, state_name)
			_:  # gear_off
				style = WQStyles.signpost(HUD_PALE_SAGE, state_name)
		if mode != "gear_on":
			style.border_color = HUD_INK
		button.add_theme_stylebox_override(state_name, style)
		if state_name == "hover":
			hover_style = style
	if hover_style != null:
		button.add_theme_stylebox_override("focus", hover_style.duplicate())
	for state_name: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_hover_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state_name, text_color)
	button.add_theme_color_override("font_disabled_color", WQColors.INK_SOFT)


func _sync_gear_styles() -> void:
	if _run_button != null:
		_apply_button_styles(_run_button,
			"gear_on" if _run_button.button_pressed else "gear_off")
	if _jog_button != null:
		_apply_button_styles(_jog_button,
			"gear_on" if _jog_button.button_pressed else "gear_off")
	_apply_hud_layout()


## Drops every temporary movement mode without changing the default `Player3D.WALK_SPEED`.
func _clear_movement_modes() -> void:
	if _player != null:
		_player.external_walk = false
		_player.external_jog = false
		_player.external_sprint = false
	if _jog_button != null:
		_jog_button.set_pressed_no_signal(false)
	if _run_button != null:
		_run_button.set_pressed_no_signal(false)
	_sync_gear_styles()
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
	if not SceneRouter.goto_scene_faded(PLAYER_HUB_SCENE):
		_restore_after_failed_navigation()
## Undoes the stand-down from `_return_to_hub()` when the router could not start the change.
## The village is still the current scene in that case, so it has to remain playable.
func _on_hub_nav_failed(path: String) -> void:
	if path == PLAYER_HUB_SCENE and get_tree().current_scene == self:
		_restore_after_failed_navigation()


func _restore_after_failed_navigation() -> void:
	if _touch_pad != null:
		_touch_pad.input_enabled = true
	if _camera_control != null:
		_camera_control.release_all()
		_camera_control.input_enabled = true
	if _run_button != null:
		_run_button.disabled = false
	if _jog_button != null:
		_jog_button.disabled = false
	if _jump_button != null:
		_jump_button.disabled = false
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
##
## The same hook is where the resume point is written on desktop close requests and on the
## Android pause notification: the process may be terminated while suspended and a close
## request is followed by the engine quitting, so neither can wait for another frame. The
## regular checkpoint in `_process()` is what covers a shutdown with no notification at all.
func _notification(what: int) -> void:
	if hub_mode:
		return
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_on_back_requested()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_capture_player_position()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		# Losing focus is a movement stop: drop the held direction and both temporary gears.
		_clear_movement_modes()
		if _player != null:
			_player.external_direction = Vector2.ZERO
			_player.external_touch_active = false
		_capture_player_position_if_moved()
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
## Wheel/pinch zoom reaches the rig as a multiplicative factor. The rig owns the limits,
## the smoothing and the collision shortening, exactly as it owns the orbit limits for look.
func _on_camera_zoom(factor: float) -> void:
	if _camera_rig == null:
		return
	if _overlay != null and _overlay.is_open():
		return
	_camera_rig.zoom_by_factor(factor)
## RESET is a camera action only. It does not move the avatar, change its facing, or leave the
## location; it puts the view back behind the character where it already stands.
## Camera perspective toggle: exactly one mode change per tap, routed
## through the player's switch API (the HUD owns no camera state itself).
func _on_camera_toggle_pressed() -> void:
	if _player == null:
		return
	if _overlay != null and _overlay.is_open():
		return
	_player.set_first_person_active(not bool(_player.get("first_person_active")))
	_sync_camera_toggle_label()


## The toggle label names the mode the NEXT tap activates, read back from
## the player's actual state so it can never drift from the active camera.
func _sync_camera_toggle_label() -> void:
	if _camera_toggle_button == null or _player == null:
		return
	_camera_toggle_button.text = "3RD\nPERSON" \
		if bool(_player.get("first_person_active")) else "1ST\nPERSON"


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
	if _jog_button != null:
		_jog_button.disabled = true
	if _jump_button != null:
		_jump_button.disabled = true
	if _home_button != null:
		_home_button.disabled = true
	if _reset_button != null:
		_reset_button.disabled = true
	if _player != null:
		_player.external_direction = Vector2.ZERO
		_player.external_touch_active = false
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
	# No welcome/branding heading: the top band is left to the 3D village itself.
	# The HOME / RESET controls keep their existing band below it.
	_prompt_panel = PanelContainer.new()
	_prompt_panel.name = "InteractPrompt"
	var prompt_style: StyleBoxFlat = WQStyles.wooden()
	prompt_style.bg_color = HUD_PALE_CREAM
	prompt_style.border_color = HUD_INK
	prompt_style.content_margin_left = UIKit.px(24.0)
	prompt_style.content_margin_right = UIKit.px(24.0)
	prompt_style.content_margin_top = UIKit.px(10.0)
	prompt_style.content_margin_bottom = UIKit.px(10.0)
	_prompt_panel.add_theme_stylebox_override("panel", prompt_style)
	_prompt_panel.set_anchors_preset(Control.PRESET_CENTER)
	_prompt_panel.anchor_top = 0.66
	_prompt_panel.anchor_bottom = 0.66
	_prompt_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	# The prompt IS the enter control now (the corner button was removed), so the panel
	# takes clicks itself; the label stays ignore so the whole panel is one hit area.
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_prompt_panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_prompt_panel.gui_input.connect(_on_prompt_input)
	_prompt_panel.visible = false
	_prompt = Label.new()
	_prompt.name = "InteractPromptLabel"
	_prompt.text = _action_prompt_text()
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prompt.add_theme_font_size_override("font_size", UIKit.sfont(28))
	_prompt.add_theme_color_override("font_color", HUD_INK)
	_prompt.add_theme_constant_override("outline_size", 0)
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_panel.add_child(_prompt)
	_hud.add_child(_prompt_panel)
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
	_camera_control.zoom.connect(_on_camera_zoom)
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
	_jog_button = Button.new()
	_jog_button.name = "JogButton"
	_jog_button.text = "JOG"
	_jog_button.toggle_mode = true
	_jog_button.focus_mode = Control.FOCUS_NONE
	_jog_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_jog_button.tooltip_text = "Jog at 3.5 m/s"
	_jog_button.toggled.connect(_on_jog_toggled)
	PressFeedback.attach(_jog_button)
	_hud.add_child(_jog_button)
	_jump_button = UIKit.button("JUMP", false, Vector2(96.0, 96.0), 20)
	_jump_button.name = "JumpButton"
	_jump_button.focus_mode = Control.FOCUS_NONE
	_jump_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_jump_button.tooltip_text = "Hop"
	_jump_button.button_down.connect(_on_jump_pressed)
	_hud.add_child(_jump_button)
	_apply_button_styles(_jump_button, "jump")
	_home_button = UIKit.button("BACK", false, Vector2(96.0, 96.0), 20)
	_home_button.name = "HomeButton"
	_home_button.focus_mode = Control.FOCUS_NONE
	_home_button.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_home_button.tooltip_text = "Return to the Player Hub"
	_home_button.pressed.connect(_on_home_pressed)
	_hud.add_child(_home_button)
	_apply_button_styles(_home_button, "utility")
	_reset_button = UIKit.button("RESET", false, Vector2(96.0, 96.0), 20)
	_reset_button.name = "ResetCameraButton"
	_reset_button.focus_mode = Control.FOCUS_NONE
	_reset_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_reset_button.tooltip_text = "Put the camera back behind the player"
	_reset_button.pressed.connect(_on_reset_camera_pressed)
	_hud.add_child(_reset_button)
	_apply_button_styles(_reset_button, "utility")
	# Camera perspective toggle (Phase 11E): switches between the third-person
	# rig and the player's first-person camera via the player's own switch
	# API. The label names the NEXT mode a tap will activate; it is synced
	# from the player's actual state on every press.
	_camera_toggle_button = Button.new()
	_camera_toggle_button.name = "CameraToggleButton"
	_camera_toggle_button.text = "1ST\nPERSON"
	_camera_toggle_button.focus_mode = Control.FOCUS_NONE
	_camera_toggle_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_camera_toggle_button.tooltip_text = "Switch between first-person and third-person view"
	_camera_toggle_button.pressed.connect(_on_camera_toggle_pressed)
	PressFeedback.attach(_camera_toggle_button)
	_hud.add_child(_camera_toggle_button)
	_apply_button_styles(_camera_toggle_button, "utility")
	# A drag that begins on any of these belongs to that control, not to the camera. Registered
	# after construction because the rects and visibility are what the hit test reads.
	_camera_control.blocked_controls = [
		_touch_pad, _run_button, _jog_button, _jump_button, _prompt_panel,
		_home_button, _reset_button, _camera_toggle_button,
	]
	_sync_camera_toggle_label()
	_sync_gear_styles()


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


## The line above the bottom edge while the learner is standing at a signpost. The desktop
## sentence offers both routes; the mobile one names the only control a phone has.
func _action_prompt_text() -> String:
	return "TAP ENTER TO GO IN" if OS.has_feature("mobile") else "PRESS E OR TAP ENTER"


## Minimum height of the interact prompt on touch platforms, in logical UI units: the
## logical size whose PHYSICAL height still meets the 88 px floor at the current window
## height (UIKit.touch_size_for_window_height). Desktop keeps the prompt's original
## dimensions, so it returns 0 there. Window height is a parameter so a headless test can
## prove the mobile rule without a device.
static func _prompt_touch_height_for(is_mobile: bool, window_height: float) -> float:
	if not is_mobile:
		return 0.0
	return UIKit.touch_size_for_window_height(window_height)


## The prompt itself is the enter control (desktop: mouse, mobile: touch). The keyboard
## path stays in _update_interaction(); this handler only mirrors it for a press on the
## panel. Mouse and touch are split the way TouchCameraControl splits them, so a touch
## cannot double-fire through Godot's emulated mouse events on mobile.
func _on_prompt_input(event: InputEvent) -> void:
	if _overlay != null and _overlay.is_open():
		return
	if event is InputEventMouseButton and not OS.has_feature("mobile"):
		var mouse: InputEventMouseButton = event as InputEventMouseButton
		if mouse.button_index == MOUSE_BUTTON_LEFT and mouse.pressed:
			_open_active_marker()
			_prompt_panel.accept_event()
	elif event is InputEventScreenTouch:
		if (event as InputEventScreenTouch).pressed:
			_open_active_marker()
			_prompt_panel.accept_event()


func _set_prompt_visible(shown: bool) -> void:
	if _prompt_panel != null and is_instance_valid(_prompt_panel):
		_prompt_panel.visible = shown


## Sizes the centred interact prompt to its current text: width clamped to the
## safe margins, height from the (possibly wrapped) label. Anchored at
## (0.5, 0.66) so the panel reads as one centred instruction, never duplicated
## at the signpost or the bottom edge.
func _fit_prompt_panel() -> void:
	if _prompt == null or _prompt_panel == null:
		return
	var canvas: Vector2 = get_viewport().get_visible_rect().size
	var margin_x: float = UIKit.safe_inset(canvas.x, true)
	var font: Font = _prompt.get_theme_font("font")
	var font_size: int = _prompt.get_theme_font_size("font")
	var text_width: float = 0.0
	if font != null:
		text_width = font.get_string_size(
			_prompt.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var max_width: float = minf(UIKit.px(560.0), canvas.x - margin_x * 2.0)
	var desired: float = clampf(
		text_width + UIKit.px(48.0), UIKit.px(320.0), max_width)
	_prompt.custom_minimum_size = Vector2(maxf(desired - UIKit.px(48.0), 0.0), 0.0)
	# The prompt is the only enter control now: on touch platforms its panel must be a
	# legal 88 x 88 physical target (logical units, viewport-scaled). Desktop keeps the
	# original dimensions exactly.
	_prompt_panel.custom_minimum_size.y = _prompt_touch_height_for(
		OS.has_feature("mobile"), float(DisplayServer.window_get_size().y))
	var panel_size: Vector2 = _prompt_panel.get_combined_minimum_size()
	_prompt_panel.offset_left = -panel_size.x * 0.5
	_prompt_panel.offset_right = panel_size.x * 0.5
	_prompt_panel.offset_top = -panel_size.y * 0.5
	_prompt_panel.offset_bottom = panel_size.y * 0.5


## Logical margin for the top-left corner control: the design margin, raised only
## when the display reports a safe area that needs more. Desktop and headless
## report no usable screen size and keep the design margin. This measures the
## safe area the same way UIKit.safe_inset does, without its global 24 px / 5%
## floor, which is meant for full-width panels rather than a corner button.
func _corner_margin(canvas: Vector2, horizontal: bool) -> float:
	var margin: float = UIKit.px(HUD_CORNER_MARGIN)
	var screen: Vector2i = DisplayServer.screen_get_size()
	if screen.x <= 0 or screen.y <= 0:
		return margin
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var fraction: float = 0.0
	if horizontal:
		fraction = maxf(float(safe.position.x) / float(screen.x),
			float(screen.x - safe.end.x) / float(screen.x))
	else:
		fraction = maxf(float(safe.position.y) / float(screen.y),
			float(screen.y - safe.end.y) / float(screen.y))
	return maxf(margin, canvas.x * fraction if horizontal else canvas.y * fraction)


func _apply_hud_layout() -> void:
	if _hud == null:
		return
	var canvas: Vector2 = get_viewport().get_visible_rect().size
	var target: float = maxf(UIKit.touch_size(), UIKit.px(96.0))
	# Clearance grows with the target so the gap stays proportionate: 16 px at the 720p design
	# height, ~24 px on a 480p phone, where the targets themselves are larger.
	var gap: float = maxf(
		UIKit.MIN_CLEARANCE, target * UIKit.MIN_CLEARANCE / UIKit.MIN_TOUCH_PHYSICAL
	)
	var margin_x: float = UIKit.safe_inset(canvas.x, true)
	var margin_y: float = UIKit.safe_inset(canvas.y, false)
	if _touch_pad != null:
		_touch_pad.apply_layout(maxf(target, UIKit.px(104.0)), gap)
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
		# JOG stacks directly above RUN: same width, same right edge, one clearance
		# between. The right column stays two buttons tall on every aspect ratio.
		if _jog_button != null:
			_jog_button.custom_minimum_size = Vector2(target, target)
			_jog_button.add_theme_font_size_override(
				"font_size", maxi(20, int(round(target * 0.26)))
			)
			var jog_width: float = maxf(target, _jog_button.get_combined_minimum_size().x)
			_jog_button.offset_right = action_right
			_jog_button.offset_left = _jog_button.offset_right - jog_width
			_jog_button.offset_top = -(margin_y + target * 2.0 + gap)
			_jog_button.offset_bottom = -(margin_y + target + gap)
		action_right -= run_width + gap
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
	# Both corner controls use the same margin: BACK on the left, the
	# RESET / 1ST PERSON group on the right, each hugging the real viewport edge.
	var corner_left: float = _corner_margin(canvas, true)
	var corner_top: float = _corner_margin(canvas, false)
	var home_width: float = 0.0
	var reset_width: float = 0.0
	if _home_button != null:
		_home_button.custom_minimum_size = Vector2(target, target)
		_home_button.add_theme_font_size_override(
			"font_size", maxi(20, int(round(target * 0.24)))
		)
		home_width = maxf(target, _home_button.get_combined_minimum_size().x)
		_home_button.offset_left = corner_left
		_home_button.offset_right = corner_left + home_width
		_home_button.offset_top = corner_top
		_home_button.offset_bottom = corner_top + target
	if _reset_button != null:
		_reset_button.custom_minimum_size = Vector2(target, target)
		_reset_button.add_theme_font_size_override(
			"font_size", maxi(20, int(round(target * 0.24)))
		)
		# Rightmost control of the top-right group, on the same corner margin as BACK.
		reset_width = maxf(target, _reset_button.get_combined_minimum_size().x)
		_reset_button.offset_right = -corner_left
		_reset_button.offset_left = -(corner_left + reset_width)
		_reset_button.offset_top = corner_top
		_reset_button.offset_bottom = corner_top + target
	if _camera_toggle_button != null:
		_camera_toggle_button.custom_minimum_size = Vector2(target, target)
		_camera_toggle_button.add_theme_font_size_override(
			"font_size", maxi(20, int(round(target * 0.22)))
		)
		# Immediately left of RESET on the same top edge: one compact group that
		# reads 1ST PERSON | RESET from left to right.
		var cam_width: float = maxf(
			target, _camera_toggle_button.get_combined_minimum_size().x)
		var cam_right: float = -(corner_left + reset_width + gap)
		_camera_toggle_button.offset_right = cam_right
		_camera_toggle_button.offset_left = cam_right - cam_width
		_camera_toggle_button.offset_top = corner_top
		_camera_toggle_button.offset_bottom = corner_top + target
	_fit_prompt_panel()
static func _road_clear(point: Vector3) -> bool:
	return absf(point.x) >= ROAD_KEEP_CLEAR
## True when a tree planted at `point` would grow through the roadside conductors: the
## pole line plus a canopy's reach, over the length the line covers. Ring and scatter
## trees use it the same way they already use `_road_clear`.
static func _electrical_verge_clear(point: Vector3) -> bool:
	var first_z: float = ElectricalLineManager.ROAD_POLE_Z[0]
	var last_z: float = ElectricalLineManager.ROAD_POLE_Z[
		ElectricalLineManager.ROAD_POLE_Z.size() - 1]
	if point.z > first_z + 4.0 or point.z < last_z - 4.0:
		return true
	return absf(point.x - ElectricalLineManager.ROAD_POLE_X) >= 3.6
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
