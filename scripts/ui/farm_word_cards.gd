class_name FarmWordCards
extends Control
## FARM / Activity 1 - LEARN: The Helpful Farm Mission.
##
## The dedicated Farm LEARN screen, opened from the Farm hub's LEARN card. It
## walks the learner through the exact 20-item Farm word-card sequence from
## `data/sessions/day_5_farm.json` (step1), one word and one meaningful farm
## sentence at a time:
##
##   * the large word card and the speaker button both speak the word;
##   * the five target cards (we, can, help, they, are) are always on the farm,
##     and the card that matches the item is highlighted;
##   * tapping a target card speaks it and shows one of its farm sentences;
##   * items 1-10 carry a full picture clue, items 11-20 put the clue away so
##     the printed word has to carry the reading (the source's round two);
##   * NEXT moves through all 20 items and a child-friendly completion card
##     closes the mission. There is no wrong-answer penalty: this is LEARN.
##
## Completion records through the existing convention only:
##   GameState.record_word_trail_step("farm", "step1", 20, 20, [])
## It deliberately never calls record_attempt(), so finishing LEARN cannot
## award stars, unlock another Farm activity or open the next location.
##
## Content is data, not code: every word, sentence and picture-clue flag comes
## from the session JSON. The screen only decides how to present it.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")
const WQStyles = preload("res://scripts/ui/word_quest_styles.gd")
const WQColors = preload("res://resources/ui/theme/WordQuestColors.gd")
const WordTrailAudio = preload("res://scripts/ui/word_trail_audio.gd")
const Session1Audio = preload("res://scripts/ui/session1_audio.gd")
const FARM_CLUE = preload("res://scripts/ui/components/farm_clue_picture.gd")

const WORD_TRAIL_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"

## The garden stage is the real PhilippineFarm built from its own production
## sub-builders: vegetable beds, ground/paths, fence and props, with no other
## village locations and no barn. Coordinates stay on VillageWorld.SITE_FARM so
## the same geometry matches the production farm.
const FARM_STAGE_SEED: int = 20261024

## The five word signboards planted among the vegetable rows, relative to
## VillageWorld.SITE_FARM, at varied depths so they read as garden signs rather
## than one flat row.
const SIGN_OFFSETS: Dictionary = {
	"we": Vector3(-20.5, 0.0, 13.9),
	"can": Vector3(-14.0, 0.0, 13.9),
	"help": Vector3(-23.0, 0.0, 11.3),
	"they": Vector3(-13.0, 0.0, 8.7),
	"are": Vector3(-14.5, 0.0, 6.1),
}

## Presentation camera and avatar placement, relative to VillageWorld.SITE_FARM.
## The camera stands south of the garden looking north across the vegetable rows;
## the child works in the bed walkway in the foreground-left. Offsets are kept in
## the same site-relative space as every farm builder, so the framing follows the
## production geometry instead of hand-tuned screen coordinates.
const FARM_CAMERA_OFFSET: Vector3 = Vector3(-19.0, 4.2, 22.0)
const FARM_CAMERA_PITCH_DEGREES: float = -12.0
const FARM_CAMERA_YAW_DEGREES: float = 4.0
const FARM_AVATAR_OFFSET: Vector3 = Vector3(-19.0, 0.0, 12.6)
const FARM_CAMERA_OFFSET_PORTRAIT: Vector3 = Vector3(-19.0, 4.2, 22.0)
const FARM_CAMERA_PITCH_PORTRAIT: float = -12.0
const FARM_CAMERA_YAW_PORTRAIT: float = 4.0
const FARM_AVATAR_OFFSET_PORTRAIT: Vector3 = Vector3(-19.0, 0.0, 12.6)

const LOCATION_ID: String = "farm"
const STEP_ID: String = "step1"
const TOTAL_ITEMS: int = 20
const SESSION_TEXT: String = "SESSION 6: FARM"
const STEP_TEXT: String = "STEP 1 – LEARN"
const TITLE_TEXT: String = "The Helpful Farm Mission"

## The five target words, in the curriculum's order.
const TARGET_WORDS: Array[String] = ["we", "can", "help", "they", "are"]

## One identity colour per target word, shared by the word card, the palette and
## the sentence highlight. Warm, distinct and all readable with dark ink on top.
const WORD_COLORS: Dictionary = {
	"we": Color(1.0, 0.72, 0.36),
	"can": Color(0.56, 0.82, 1.0),
	"help": Color(1.0, 0.88, 0.40),
	"they": Color(1.0, 0.66, 0.79),
	"are": Color(0.78, 0.67, 1.0),
}

## The six approved learner instructions, from the activity's instruction set.
const INSTRUCTIONS: Array[String] = [
	"Look at the five word cards near the vegetable crops.",
	"Tap each card to hear the word.",
	"Listen carefully and repeat the word aloud.",
	"Practice all five target words: we, can, help, they, are.",
	"In the next round, read the words with fewer picture clues.",
	"If a word is difficult, listen again and practice reading it.",
]

## The approved challenge, shown after the six instructions.
const CHALLENGE: String = ("Can you read all five words with less help from the pictures? "
	+ "Keep practicing and show how helpful you can be!")

const INSTRUCTION_COLORS: Array[Color] = [
	Color(0.91, 0.35, 0.31),
	Color(0.28, 0.62, 0.90),
	Color(0.30, 0.68, 0.36),
	Color(0.95, 0.62, 0.18),
	Color(0.62, 0.40, 0.84),
	Color(0.90, 0.40, 0.62),
]

## Picture-clue vignette for each of the 20 items. The clue kind follows what the
## sentence is about, not the target word, so repeated words still get a fresh
## image in round one.
const CLUE_KINDS: Array[String] = [
	"work", "seeds", "help", "vegetables", "busy",
	"water", "carry", "help_farmer", "pick", "ready",
	"grow", "gather", "help", "working", "green",
	"help", "seeds", "help_them", "carrying", "farm_helpers",
]

## Set by a test harness so navigation can be exercised without leaving the tree.
static var suppress_navigation: bool = false

var items: Array[Dictionary] = []
var item_index: int = 0
## When a target card is tapped, the board previews one of that word's items.
## -1 means the board follows the 20-item sequence.
var preview_index: int = -1
var completed: bool = false
var completion_recorded: bool = false
## Round 2 starts once, on the first forward move from item 10 to item 11.
var round_two_announced: bool = false
var show_round_two: bool = false
var last_audio_request: String = ""
var last_audio_ok: bool = false
var last_tapped: String = ""
var next_press_count: int = 0
var previous_press_count: int = 0
var speaker_press_count: int = 0
var word_card_press_count: int = 0
var palette_press_count: int = 0
var home_press_count: int = 0
var layout_metrics: Dictionary = {}

var _progress_label: Label = null
var _progress_seeds: Control = null
var _board_prompt: Label = null
var _word_card_button: Button = null
var _speaker_button: Button = null
var _clue_frame: PanelContainer = null
var _clue_picture: Control = null
var _no_clue_frame: PanelContainer = null
var _sentence_tokens: HFlowContainer = null
var _palette_buttons: Dictionary = {}
var _audio_status: Label = null
var _next_button: Button = null
var _prev_button: Button = null
var _prev_chevron: Control = null
var _next_chevron: Control = null
var _speaker_tween: Tween = null
var _garden_stage: Control = null
var _sign_layer: Control = null
var _sign_world: Dictionary = {}
var _sign_nodes: Dictionary = {}
var _farm_scene: SubViewportContainer = null
var _farm_viewport: SubViewport = null
var _farm_world: Node3D = null
var _farm_camera: Camera3D = null
var _farm_avatar: Player3D = null
var _farm_arm: ArmPose = null
var _farm_pose_applied: bool = false
var _farm_idle_timer: Timer = null
var _sky_fallback: ColorRect = null
var farm_ready: bool = false


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	items = _load_items()
	_rebuild()
	if not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)


func _exit_tree() -> void:
	WordTrailAudio.stop()
	if _farm_viewport != null and is_instance_valid(_farm_viewport):
		_farm_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _on_viewport_resized() -> void:
	_rebuild()


# -----------------------------------------------------------------------------
# Data
# -----------------------------------------------------------------------------

## Reads the exact Farm LEARN sequence from the session JSON. Returns an empty
## list -- and the screen shows an honest "mission not available" panel -- if the
## data is missing or unreadable, rather than inventing vocabulary.
func _load_items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not WordTrailContent.has_content(LOCATION_ID):
		return out
	var content: WordTrailContent = WordTrailContent.load_content(LOCATION_ID)
	if content == null or not content.loaded:
		return out
	for item: Dictionary in content.flat_items(STEP_ID):
		if str(item.get("kind", "")) != "learn_card":
			continue
		var word: String = str(item.get("word", "")).strip_edges().to_lower()
		var sentence: String = str(item.get("sentence", "")).strip_edges()
		if word.is_empty() or sentence.is_empty():
			continue
		out.append({
			"word": word,
			"sentence": sentence,
			"picture_clue": bool(item.get("picture_clue", true)),
		})
	if out.size() != TOTAL_ITEMS:
		push_error("[FarmWordCards] Farm LEARN expected %d items, got %d." % [TOTAL_ITEMS, out.size()])
	return out


func _display_index() -> int:
	if preview_index >= 0 and preview_index < items.size():
		return preview_index
	return clampi(item_index, 0, maxi(items.size() - 1, 0))


func _display_item() -> Dictionary:
	if items.is_empty():
		return {}
	return items[_display_index()]


## The first item carrying `word`, starting at the current item and wrapping, so
## a target-card tap previews the nearest real sentence instead of jumping away.
func _matching_item_index(word: String) -> int:
	if items.is_empty():
		return -1
	for offset: int in items.size():
		var index: int = (item_index + offset) % items.size()
		if str(items[index].get("word", "")) == word:
			return index
	return -1


# -----------------------------------------------------------------------------
# Responsive helpers
# -----------------------------------------------------------------------------

func _layout_size() -> Vector2:
	var view: Vector2 = get_viewport().get_visible_rect().size
	if view.length_squared() <= 1.0:
		view = UIKit.DESIGN_SIZE
	return view


func _portrait() -> bool:
	var view: Vector2 = _layout_size()
	return view.y > view.x


func _compact() -> bool:
	return not _portrait() and _layout_size().y <= 620.0


func _lv(normal: float, compact: float, portrait: float) -> float:
	if _portrait():
		return portrait
	if _compact():
		return compact
	return normal


func _fs(desktop: int, mobile: int, portrait: int = 0) -> int:
	var view: Vector2 = _layout_size()
	var base: int = mobile if view.x < 1000.0 else desktop
	if _portrait():
		return maxi(20, portrait if portrait > 0 else int(round(float(base) * 0.94)))
	if _compact():
		return maxi(20, int(round(float(base) * 0.92)))
	return maxi(20, base)


# -----------------------------------------------------------------------------
# Page
# -----------------------------------------------------------------------------

func _clear() -> void:
	WordTrailAudio.stop()
	# The 3D farm presentation is permanent: exactly one VillageWorld lives for
	# the whole activity entry and every UI rebuild leaves it mounted.
	for child: Node in get_children():
		if child == _farm_scene or child == _sky_fallback:
			continue
		remove_child(child)
		child.queue_free()
	_progress_label = null
	_progress_seeds = null
	_board_prompt = null
	_word_card_button = null
	_speaker_button = null
	_clue_frame = null
	_clue_picture = null
	_no_clue_frame = null
	_sentence_tokens = null
	_palette_buttons.clear()
	_audio_status = null
	_next_button = null
	_prev_button = null
	_prev_chevron = null
	_next_chevron = null
	_speaker_tween = null
	_garden_stage = null
	_sign_layer = null
	last_audio_request = ""


func _rebuild() -> void:
	if not is_inside_tree():
		return
	_clear()
	UIKit.begin(_layout_size())
	_mount_farm_background()
	_apply_farm_composition()

	var page: MarginContainer = MarginContainer.new()
	page.name = "Page"
	UIKit.full_rect(page)
	var side: float = clampf(UIKit.safe_inset(_layout_size().x, true), UIKit.px(10.0), UIKit.px(24.0))
	var vert: float = clampf(UIKit.safe_inset(_layout_size().y, false),
		UIKit.px(2.0) if _compact() else UIKit.px(4.0),
		UIKit.px(6.0) if _compact() else UIKit.px(10.0))
	page.add_theme_constant_override("margin_left", int(round(side)))
	page.add_theme_constant_override("margin_right", int(round(side)))
	page.add_theme_constant_override("margin_top", int(round(vert)))
	page.add_theme_constant_override("margin_bottom", int(round(vert)))
	add_child(page)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "PageScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	page.add_child(scroll)

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "PageColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Fill the canvas when the content is shorter than it, so the spare height
	# goes to the garden stage instead of an empty band under the footer.
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	scroll.add_child(column)

	column.add_child(_build_header())
	if items.is_empty():
		column.add_child(_build_missing())
	elif completed:
		column.add_child(_build_completion())
	else:
		column.add_child(_build_body())
	_mount_sign_layer()
	call_deferred("_capture_layout_metrics")
	call_deferred("_place_sign_plaques")


# -----------------------------------------------------------------------------
# Full-screen 3D Farm
# -----------------------------------------------------------------------------

## The farm is a real 3D world, not a drawn backdrop: the production
## VillageWorld in hub_mode lives in its own SubViewport (its own World3D), with
## a dedicated camera and the learner's production avatar. It is mounted once
## and survives every UI rebuild.
func _mount_farm_background() -> void:
	if _sky_fallback == null or not is_instance_valid(_sky_fallback):
		_sky_fallback = ColorRect.new()
		_sky_fallback.name = "SkyFallback"
		_sky_fallback.color = Color(0.66, 0.86, 0.99)
		_sky_fallback.set_anchors_preset(Control.PRESET_FULL_RECT)
		_sky_fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_sky_fallback)
	var scene: SubViewportContainer = _ensure_farm_scene()
	if scene != null and scene.get_parent() == null:
		add_child(scene)
		_apply_farm_pose()


func _ensure_farm_scene() -> SubViewportContainer:
	if _farm_scene != null and is_instance_valid(_farm_scene):
		return _farm_scene

	var container: SubViewportContainer = SubViewportContainer.new()
	container.name = "FarmScene"
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.set_anchors_preset(Control.PRESET_FULL_RECT)
	container.visible = false

	var viewport: SubViewport = SubViewport.new()
	viewport.name = "FarmViewport"
	viewport.own_world_3d = true
	viewport.handle_input_locally = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.size = Vector2i(1280, 720)
	if OS.has_feature("mobile"):
		viewport.scaling_3d_scale = 0.85
	container.add_child(viewport)
	_farm_viewport = viewport

	if OS.has_feature("mobile"):
		# Full-screen 3D is fill-bound on Android: render the idle at a low rate.
		_farm_idle_timer = Timer.new()
		_farm_idle_timer.name = "FarmIdleTimer"
		_farm_idle_timer.wait_time = 0.2
		_farm_idle_timer.timeout.connect(_on_farm_idle_tick)
		viewport.add_child(_farm_idle_timer)
		_farm_idle_timer.start()

	var stage: Node3D = _build_farm_stage()
	viewport.add_child(stage)
	_farm_world = stage

	_farm_camera = Camera3D.new()
	_farm_camera.name = "FarmCamera"
	_farm_camera.fov = 50.0
	_farm_camera.near = 0.1
	_farm_camera.far = 300.0
	_farm_camera.current = true
	viewport.add_child(_farm_camera)

	var avatar: Player3D = Player3D.new()
	avatar.name = "Avatar"
	var character_id: String = str(GameState.character_id).strip_edges().to_lower()
	if character_id.is_empty():
		character_id = "boy"
	VillageWorld.configure_avatar(avatar, character_id)
	avatar.control_enabled = false
	avatar.face_movement = false
	avatar.simulate_physics = false
	avatar.analyze_gait = false
	viewport.add_child(avatar)
	_farm_avatar = avatar
	_apply_farm_composition()

	_farm_scene = container
	_reveal_farm_when_ready()
	return container


## The avatar only exists fully once its SubViewport is in the tree, so the
## idle loop and the presenting arm are attached after mounting, exactly once.
func _apply_farm_pose() -> void:
	if _farm_pose_applied or _farm_avatar == null or not is_instance_valid(_farm_avatar):
		return
	_farm_pose_applied = true
	if _farm_avatar.has_method("play_idle"):
		_farm_avatar.play_idle()
	var skeleton: Skeleton3D = ModelLibrary.find_node_of_class(
		_farm_avatar, "Skeleton3D") as Skeleton3D
	if skeleton == null:
		return
	_farm_arm = ArmPose.new()
	_farm_arm.name = "FarmArmPose"
	_farm_arm.skeleton = skeleton
	_farm_arm.side = "Left"
	_farm_arm.active_pose = true
	_farm_arm.target_world = VillageWorld.SITE_FARM + (SIGN_OFFSETS["help"] as Vector3) \
		+ Vector3(0.0, 0.95, 0.0)
	_farm_avatar.add_child(_farm_arm)


## Builds the garden stage from PhilippineFarm's own production sub-builders:
## the real vegetable beds, tilled ground and paths, a fence run and farm props.
## The barn and the other seven locations are deliberately absent so the
## vegetable plantation is the subject.
func _build_farm_stage() -> Node3D:
	var stage: Node3D = Node3D.new()
	stage.name = "FarmStage"

	var sky_material: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.45, 0.72, 0.98)
	sky_material.sky_horizon_color = Color(0.92, 0.78, 0.62)
	sky_material.sky_curve = 0.12
	# Below the horizon the meadow ends; matching the field tones keeps that gap
	# reading as distant farmland instead of a grey band.
	sky_material.ground_horizon_color = Color(0.62, 0.68, 0.44)
	sky_material.ground_bottom_color = Color(0.30, 0.46, 0.21)
	var sky: Sky = Sky.new()
	sky.sky_material = sky_material
	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.55
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_environment: WorldEnvironment = WorldEnvironment.new()
	world_environment.name = "FarmEnvironment"
	world_environment.environment = environment
	stage.add_child(world_environment)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.name = "FarmSun"
	sun.rotation_degrees = Vector3(-52.0, -38.0, 0.0)
	sun.light_energy = 0.78
	sun.light_color = Color(1.0, 0.97, 0.90)
	sun.shadow_enabled = false
	stage.add_child(sun)

	var ground: MeshInstance3D = MeshInstance3D.new()
	ground.name = "FarmMeadow"
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(90.0, 90.0)
	ground.mesh = plane
	# PlaneMesh is centred on its origin: without the site offset it covers the
	# world origin, not the farm, and the garden floats over the sky.
	ground.position = VillageWorld.SITE_FARM
	ground.material_override = WorldBuildingKit.flat_material(Color(0.30, 0.46, 0.21))
	stage.add_child(ground)

	PhilippineFarm._ensure_meshes()
	var palette: Dictionary = PhilippineFarm._palette()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = FARM_STAGE_SEED
	var centre: Vector3 = VillageWorld.SITE_FARM
	var farm: Node3D = Node3D.new()
	farm.name = "FarmLearn"
	stage.add_child(farm)
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "FarmBody"
	farm.add_child(body)

	# One solid floor plate under the whole garden, matching the production
	# VillageWorld ground plates (top at y = 0, layer 1). It lives only in this
	# stage's own World3D, so it cannot touch the live village's collision.
	var floor_shape: CollisionShape3D = CollisionShape3D.new()
	floor_shape.name = "GardenFloor"
	var floor_box: BoxShape3D = BoxShape3D.new()
	floor_box.size = Vector3(90.0, 1.0, 90.0)
	floor_shape.shape = floor_box
	floor_shape.position = VillageWorld.SITE_FARM + Vector3(0.0, -0.5, 0.0)
	body.add_child(floor_shape)

	PhilippineFarm._build_ground_and_paths(
		PhilippineFarm._zone(farm, "GroundAndPaths"), centre, palette, rng)
	PhilippineFarm._fence_run_x(
		PhilippineFarm._zone(farm, "PerimeterFence"), body, centre,
		PhilippineFarm.FENCE_X0, PhilippineFarm.FENCE_X1,
		PhilippineFarm.FENCE_Z1, palette)
	PhilippineFarm._build_vegetable_garden(
		PhilippineFarm._zone(farm, "VegetableGarden"), centre, palette, rng)
	PhilippineFarm._build_infrastructure(
		PhilippineFarm._zone(farm, "FarmInfrastructure"), body, centre, palette, rng)
	_build_sign_boards(farm)
	return stage


## Five real 3D garden signs: wooden post, thick coloured board and a Label3D.
## The screen-space plaques on SignLayer are the reliable touch targets and sit
## over these boards.
func _build_sign_boards(root: Node3D) -> void:
	var signs: Node3D = Node3D.new()
	signs.name = "FarmSigns"
	root.add_child(signs)
	_sign_nodes.clear()
	_sign_world.clear()
	var wood: StandardMaterial3D = StandardMaterial3D.new()
	wood.albedo_color = Color(0.58, 0.37, 0.18)
	wood.roughness = 0.9
	for word: String in TARGET_WORDS:
		var base: Vector3 = VillageWorld.SITE_FARM + (SIGN_OFFSETS[word] as Vector3)
		var sign: Node3D = Node3D.new()
		sign.name = "Sign_%s" % word
		sign.position = base
		signs.add_child(sign)

		var post: MeshInstance3D = MeshInstance3D.new()
		post.name = "Post"
		var post_mesh: BoxMesh = BoxMesh.new()
		post_mesh.size = Vector3(0.10, 1.05, 0.10)
		post.mesh = post_mesh
		post.material_override = wood
		post.position = Vector3(0.0, 0.52, 0.0)
		sign.add_child(post)

		var face: StandardMaterial3D = StandardMaterial3D.new()
		face.albedo_color = _word_color(word)
		face.roughness = 0.75
		var board: MeshInstance3D = MeshInstance3D.new()
		board.name = "Board"
		var board_mesh: BoxMesh = BoxMesh.new()
		board_mesh.size = Vector3(1.05, 0.62, 0.09)
		board.mesh = board_mesh
		board.material_override = face
		board.position = Vector3(0.0, 0.95, 0.0)
		sign.add_child(board)

		var label: Label3D = Label3D.new()
		label.name = "Label"
		label.text = word
		label.font_size = 96
		label.pixel_size = 0.005
		label.outline_size = 20
		label.outline_modulate = Color(1.0, 0.99, 0.94)
		label.modulate = WQColors.INK
		label.position = Vector3(0.0, 0.95, 0.06)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign.add_child(label)
		_sign_nodes[word] = sign
		_sign_world[word] = base + Vector3(0.0, 0.95, 0.0)


## Frames the real farm and the learner. The camera aims left of the child so
## the child lands in the open right-hand bay on wide layouts.
func _apply_farm_composition() -> void:
	if _farm_camera == null or not is_instance_valid(_farm_camera) \
			or _farm_avatar == null or not is_instance_valid(_farm_avatar):
		return
	var portrait: bool = _portrait()
	var cam_offset: Vector3 = FARM_CAMERA_OFFSET_PORTRAIT if portrait else FARM_CAMERA_OFFSET
	var pitch: float = FARM_CAMERA_PITCH_PORTRAIT if portrait else FARM_CAMERA_PITCH_DEGREES
	var yaw: float = FARM_CAMERA_YAW_PORTRAIT if portrait else FARM_CAMERA_YAW_DEGREES
	var avatar_offset: Vector3 = FARM_AVATAR_OFFSET_PORTRAIT if portrait else FARM_AVATAR_OFFSET
	_farm_camera.position = VillageWorld.SITE_FARM + cam_offset
	_farm_camera.rotation_degrees = Vector3(pitch, yaw, 0.0)
	_farm_camera.fov = 60.0 if portrait else 55.0
	_farm_avatar.position = VillageWorld.SITE_FARM + avatar_offset
	var to_camera: Vector3 = _farm_camera.position - _farm_avatar.position
	# The rig's forward is +Z (player_3d.gd turns +Z toward movement), so this
	# turns the child's face, not its back, toward the learner.
	_farm_avatar.rotation.y = atan2(to_camera.x, to_camera.z)

	# The five garden signs are fixed world objects in the beds; the camera is
	# aimed at the composition, never the other way round.
	for word: String in _sign_nodes:
		var sign: Node3D = _sign_nodes[word] as Node3D
		if sign != null and is_instance_valid(sign):
			var sign_to_cam: Vector3 = _farm_camera.position - sign.position
			sign.rotation.y = atan2(sign_to_cam.x, sign_to_cam.z)
	if _farm_arm != null and is_instance_valid(_farm_arm):
		_farm_arm.target_world = (VillageWorld.SITE_FARM + (SIGN_OFFSETS["help"] as Vector3)
			+ Vector3(0.0, 0.95, 0.0))


## Wait for the sliced village build and its deferred batch with a bounded budget.
func _reveal_farm_when_ready() -> void:
	var budget: int = 900
	while is_instance_valid(_farm_world) and budget > 0:
		budget -= 1
		var ready: bool = true
		if _farm_world.has_method("get_loading_progress"):
			ready = float(_farm_world.call("get_loading_progress")) >= 0.999
		if ready and _farm_world.has_method("is_pending_batch_active") \
				and bool(_farm_world.call("is_pending_batch_active")):
			ready = false
		if ready:
			break
		await get_tree().process_frame
	if _farm_scene == null or not is_instance_valid(_farm_scene):
		return
	farm_ready = true
	_farm_scene.visible = true


func _on_farm_idle_tick() -> void:
	if _farm_viewport == null or not is_instance_valid(_farm_viewport):
		return
	if _farm_scene == null or not _farm_scene.is_visible_in_tree():
		_farm_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	_farm_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


# -----------------------------------------------------------------------------
# Header
# -----------------------------------------------------------------------------

func _build_header() -> Control:
	var board: PanelContainer = PanelContainer.new()
	board.name = "HeaderSign"
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var wood: StyleBoxTexture = WQStyles.wooden_sign_compact()
	wood.content_margin_left = UIKit.px(14.0)
	wood.content_margin_right = UIKit.px(14.0)
	wood.content_margin_top = UIKit.px(3.0) if _compact() else UIKit.px(5.0)
	wood.content_margin_bottom = UIKit.px(3.0) if _compact() else UIKit.px(5.0)
	board.add_theme_stylebox_override("panel", wood)

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "HeaderRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(9.0))))
	board.add_child(row)

	var home: Button = _pill_button("FARM", false, Vector2(92.0, 50.0))
	home.name = "HomeButton"
	home.icon = ArtLibrary.UI_ICON_HOME
	home.add_theme_constant_override("icon_max_width", int(round(UIKit.px(19.0))))
	home.add_theme_constant_override("h_separation", int(round(UIKit.px(3.0))))
	home.add_theme_font_size_override("font_size", _fs(15, 12, 12))
	home.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	home.tooltip_text = "Back to the Farm activity selection"
	home.pressed.connect(_on_back_pressed)
	row.add_child(home)

	if not _portrait() and _layout_size().x >= 760.0:
		var session: PanelContainer = PanelContainer.new()
		session.name = "SessionPlaque"
		session.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		session.add_theme_stylebox_override("panel", _plaque_box(
			Color(1.0, 0.84, 0.36), Color(0.62, 0.40, 0.10), 12))
		var session_label: Label = UIKit.display_label(SESSION_TEXT, 15, WQColors.WOOD_DARK)
		session_label.name = "SessionLabel"
		session_label.add_theme_font_size_override("font_size", _fs(15, 12, 12))
		session_label.add_theme_constant_override("outline_size", 0)
		session.add_child(session_label)
		row.add_child(session)

	var title_panel: PanelContainer = PanelContainer.new()
	title_panel.name = "TitlePlaque"
	title_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var title_box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.93), Color(0.27, 0.60, 0.31), 18)
	title_box.set_border_width_all(3)
	title_box.content_margin_left = UIKit.px(14.0)
	title_box.content_margin_right = UIKit.px(14.0)
	title_box.content_margin_top = UIKit.px(3.0)
	title_box.content_margin_bottom = UIKit.px(4.0)
	title_panel.add_theme_stylebox_override("panel", title_box)
	row.add_child(title_panel)

	var title_column: VBoxContainer = VBoxContainer.new()
	title_column.add_theme_constant_override("separation", int(round(UIKit.px(1.0))))
	title_panel.add_child(title_column)

	var step: Label = UIKit.display_label(STEP_TEXT, 32, WQColors.GREEN_DEEP)
	step.name = "StepLabel"
	step.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	step.add_theme_font_size_override("font_size", _fs(32, 22, 25))
	step.add_theme_constant_override("outline_size", 0)
	title_column.add_child(step)

	var title: Label = UIKit.body_medium_label(TITLE_TEXT, 17, true, false)
	title.name = "TitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", _fs(17, 13, 14))
	title.add_theme_color_override("font_color", WQColors.GREEN_DEEP)
	title.add_theme_constant_override("outline_size", 0)
	title_column.add_child(title)

	var progress: PanelContainer = PanelContainer.new()
	progress.name = "ProgressPlaque"
	progress.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	progress.add_theme_stylebox_override("panel", _plaque_box(
		Color(1.0, 0.97, 0.86), Color(0.82, 0.56, 0.12), 14))
	var progress_row: HBoxContainer = HBoxContainer.new()
	progress_row.add_theme_constant_override("separation", int(round(UIKit.px(7.0))))
	progress.add_child(progress_row)

	var star: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_STAR,
		Vector2(UIKit.px(32.0), UIKit.px(32.0)))
	star.name = "ProgressStar"
	star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	progress_row.add_child(star)

	var progress_column: VBoxContainer = VBoxContainer.new()
	progress_column.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	progress_row.add_child(progress_column)

	_progress_label = UIKit.display_label(_progress_text(), 21, WQColors.WOOD_DARK)
	_progress_label.name = "ProgressLabel"
	_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_progress_label.add_theme_font_size_override("font_size", _fs(21, 16, 17))
	_progress_label.add_theme_constant_override("outline_size", 0)
	progress_column.add_child(_progress_label)

	_progress_seeds = ProgressSeeds.new()
	_progress_seeds.name = "ProgressSeeds"
	_progress_seeds.custom_minimum_size = Vector2(UIKit.px(112.0), UIKit.px(12.0))
	_progress_seeds.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress_seeds.call("set_progress", 1, TOTAL_ITEMS)
	progress_column.add_child(_progress_seeds)
	row.add_child(progress)
	return board


# -----------------------------------------------------------------------------
# Body
# -----------------------------------------------------------------------------

func _build_body() -> Control:
	var row: BoxContainer = VBoxContainer.new() if _portrait() else HBoxContainer.new()
	row.name = "ActivityRow"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	row.add_child(_build_instructions_panel())

	var main: VBoxContainer = VBoxContainer.new()
	main.name = "MainColumn"
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	main.add_child(_build_learning_board())
	main.add_child(_build_garden_stage())
	main.add_child(_build_footer())
	row.add_child(main)
	return row


## The open garden window: no panel is drawn here, so the 3D vegetable rows,
## the child and the word signboards stay visible while the reading deck sits
## below it.
func _build_garden_stage() -> Control:
	_garden_stage = Control.new()
	_garden_stage.name = "GardenStage"
	_garden_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_garden_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_garden_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_garden_stage.custom_minimum_size = Vector2(
		0.0, UIKit.px(_lv(240.0, 44.0, 80.0)))
	return _garden_stage


# -----------------------------------------------------------------------------
# Instructions panel
# -----------------------------------------------------------------------------

func _build_instructions_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "InstructionsPanel"
	if _portrait() or _compact():
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	if not _portrait():
		# At compact sizes UIKit.px() would shrink the column and explode the
		# instruction wrapping; a fixed logical width keeps the text readable.
		panel.custom_minimum_size = Vector2(
			500.0 if _compact() else UIKit.px(340.0), 0.0)
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.91), Color(0.27, 0.58, 0.30), 18)
	box.set_border_width_all(3)
	box.content_margin_left = UIKit.px(12.0)
	box.content_margin_right = UIKit.px(12.0)
	box.content_margin_top = 0.0 if _compact() else UIKit.px(5.0)
	box.content_margin_bottom = 0.0 if _compact() else UIKit.px(5.0)
	panel.add_theme_stylebox_override("panel", box)

	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation",
		int(round(UIKit.px(1.0))) if _compact() else int(round(UIKit.px(3.0))))
	panel.add_child(column)

	var title_row: HBoxContainer = HBoxContainer.new()
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	title_row.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	column.add_child(title_row)

	var sprig_left: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_FOLIAGE,
		Vector2(UIKit.px(38.0), UIKit.px(20.0)))
	sprig_left.flip_h = true
	title_row.add_child(sprig_left)
	var title: Label = UIKit.display_label("Instructions:", 22, WQColors.GREEN_DEEP)
	title.name = "InstructionsTitle"
	title.add_theme_font_size_override("font_size", _fs(22, 16, 17))
	title.add_theme_constant_override("outline_size", 0)
	title_row.add_child(title)
	title_row.add_child(ArtLibrary.sprite(ArtLibrary.UI_FOLIAGE,
		Vector2(UIKit.px(38.0), UIKit.px(20.0))))

	var rows: VBoxContainer = VBoxContainer.new()
	rows.name = "InstructionRows"
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation",
		0 if _compact() else int(round(UIKit.px(3.0))))
	column.add_child(rows)
	for index: int in INSTRUCTIONS.size():
		rows.add_child(_instruction_row(index + 1, INSTRUCTIONS[index], INSTRUCTION_COLORS[index]))

	var challenge_panel: PanelContainer = PanelContainer.new()
	challenge_panel.name = "ChallengePanel"
	var challenge_box: StyleBoxFlat = _flat_box(
		Color(1.0, 0.94, 0.72), Color(0.78, 0.56, 0.20), 12)
	challenge_box.set_border_width_all(2)
	challenge_box.content_margin_left = UIKit.px(8.0)
	challenge_box.content_margin_right = UIKit.px(8.0)
	challenge_box.content_margin_top = UIKit.px(4.0)
	challenge_box.content_margin_bottom = UIKit.px(4.0)
	challenge_panel.add_theme_stylebox_override("panel", challenge_box)
	var challenge: Label = UIKit.body_medium_label(CHALLENGE, 16, true, true)
	challenge.name = "ChallengeLabel"
	challenge.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	challenge.add_theme_font_size_override("font_size", _fs(15, 13, 13))
	challenge.add_theme_color_override("font_color", WQColors.WOOD_DARK)
	challenge.add_theme_constant_override("outline_size", 0)
	if _compact():
		challenge.add_theme_constant_override("line_spacing", -6)
	challenge_panel.add_child(challenge)
	column.add_child(challenge_panel)

	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(spacer)
	return panel


func _instruction_row(number: int, text: String, colour: Color) -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "InstructionRow%d" % number
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))

	var badge: PanelContainer = PanelContainer.new()
	badge.name = "InstructionBadge%d" % number
	badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var side: float = maxf(UIKit.px(24.0), 22.0)
	badge.custom_minimum_size = Vector2(side, side)
	var badge_box: StyleBoxFlat = _flat_box(colour, colour.darkened(0.28), int(round(side * 0.5)))
	badge_box.set_border_width_all(2)
	badge_box.content_margin_left = 0.0
	badge_box.content_margin_right = 0.0
	badge_box.content_margin_top = 0.0
	badge_box.content_margin_bottom = 0.0
	badge.add_theme_stylebox_override("panel", badge_box)
	var number_label: Label = UIKit.display_label(str(number), 13, Color(1.0, 0.99, 0.94))
	number_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number_label.add_theme_font_size_override("font_size", _fs(13, 11, 11))
	number_label.add_theme_constant_override("outline_size", 0)
	badge.add_child(number_label)
	row.add_child(badge)

	var label: Label = UIKit.body_medium_label(text, 14, true, true)
	label.name = "InstructionText%d" % number
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", _fs(15, 13, 13))
	label.add_theme_color_override("font_color", WQColors.INK)
	label.add_theme_constant_override("outline_size", 0)
	if _compact():
		# Leading, not size: the 20 px glyphs stay, the blank space between
		# lines gives the height back.
		label.add_theme_constant_override("line_spacing", -6)
	row.add_child(label)
	return row


# -----------------------------------------------------------------------------
# Learning board
# -----------------------------------------------------------------------------

func _build_learning_board() -> Control:
	var board: PanelContainer = PanelContainer.new()
	board.name = "LearningBoard"
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# The board asks for its content height only; the garden stage below takes the
	# rest of the column, so the 3D vegetable rows stay the dominant element.
	board.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var wood: StyleBoxFlat = _wood_box()
	board.add_theme_stylebox_override("panel", wood)

	var inset: PanelContainer = PanelContainer.new()
	inset.name = "BoardInset"
	inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inset.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inset.add_theme_stylebox_override("panel", _board_inset_box())
	board.add_child(inset)

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "BoardColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	inset.add_child(column)

	var prompt_plaque: PanelContainer = PanelContainer.new()
	prompt_plaque.name = "PromptPlaque"
	prompt_plaque.add_theme_stylebox_override("panel", _plaque_box(
		Color(1.0, 0.88, 0.44), Color(0.62, 0.40, 0.08), 10))
	_board_prompt = UIKit.display_label("Tap the card to hear and read the word:", 16,
		WQColors.WOOD_DARK)
	_board_prompt.name = "BoardPrompt"
	_board_prompt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_board_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_board_prompt.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	_board_prompt.add_theme_constant_override("outline_size", 0)
	var prompt_row: HBoxContainer = HBoxContainer.new()
	prompt_row.alignment = BoxContainer.ALIGNMENT_CENTER
	prompt_row.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	prompt_plaque.add_child(prompt_row)
	var prompt_icon: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_ACTIVITY_SOUND,
		Vector2(UIKit.px(20.0), UIKit.px(20.0)))
	prompt_icon.name = "PromptAudioIcon"
	prompt_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prompt_row.add_child(prompt_icon)
	prompt_row.add_child(_board_prompt)
	column.add_child(prompt_plaque)

	var word_row: HBoxContainer = HBoxContainer.new()
	word_row.name = "WordRow"
	word_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	word_row.size_flags_stretch_ratio = 0.85
	word_row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	# Short and portrait layouts keep the stacked rows; the wide layout folds the
	# word row into the single reading tier built further below.
	if _compact() or _portrait():
		column.add_child(word_row)

	_word_card_button = Button.new()
	_word_card_button.name = "WordCard"
	_word_card_button.text = ""
	_word_card_button.focus_mode = Control.FOCUS_NONE
	_word_card_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_word_card_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_word_card_button.custom_minimum_size = Vector2(0.0, maxf(UIKit.px(_lv(100.0, 82.0, 88.0)), 64.0))
	_word_card_button.add_theme_font_override("font", UIKit.font_display_face())
	_word_card_button.add_theme_font_size_override("font_size", _fs(60, 44, 50))
	_word_card_button.add_theme_color_override("font_color", WQColors.INK)
	_word_card_button.add_theme_color_override("font_hover_color", WQColors.INK)
	_word_card_button.add_theme_color_override("font_pressed_color", WQColors.INK)
	_word_card_button.add_theme_color_override("font_focus_color", WQColors.INK)
	_word_card_button.pressed.connect(_on_word_card_pressed)
	PressFeedback.attach(_word_card_button, 20, false)
	word_row.add_child(_word_card_button)

	_speaker_button = Button.new()
	_speaker_button.name = "SpeakerButton"
	_speaker_button.focus_mode = Control.FOCUS_NONE
	_speaker_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_speaker_button.icon = ArtLibrary.UI_ACTIVITY_SOUND
	_speaker_button.expand_icon = true
	_speaker_button.custom_minimum_size = Vector2(
		maxf(UIKit.px(_lv(88.0, 72.0, 80.0)), 58.0),
		maxf(UIKit.px(_lv(88.0, 72.0, 80.0)), 58.0))
	_speaker_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_speaker_button.tooltip_text = "Hear the word"
	_speaker_button.add_theme_constant_override("icon_max_width",
		int(round(UIKit.px(_lv(62.0, 48.0, 54.0)))))
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		_speaker_button.add_theme_stylebox_override(state, _speaker_box(state))
	_speaker_button.pressed.connect(_on_speaker_pressed)
	word_row.add_child(_speaker_button)

	var clue_row: BoxContainer = VBoxContainer.new() if _compact() else HBoxContainer.new()
	clue_row.name = "ClueRow" if _compact() or _portrait() else "BoardContentRow"
	clue_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	clue_row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	column.add_child(clue_row)

	_clue_frame = PanelContainer.new()
	_clue_frame.name = "PictureClueFrame"
	_clue_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_clue_frame.size_flags_stretch_ratio = 1.0
	_clue_frame.custom_minimum_size = Vector2(
		UIKit.px(_lv(210.0, 150.0, 0.0)),
		UIKit.px(_lv(120.0, 90.0, 110.0)))
	var clue_box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.93), Color(0.36, 0.60, 0.26), 14)
	clue_box.set_border_width_all(3)
	clue_box.content_margin_left = UIKit.px(4.0)
	clue_box.content_margin_right = UIKit.px(4.0)
	clue_box.content_margin_top = UIKit.px(4.0)
	clue_box.content_margin_bottom = UIKit.px(4.0)
	_clue_frame.add_theme_stylebox_override("panel", clue_box)
	clue_row.add_child(_clue_frame)

	_clue_picture = FARM_CLUE.new() as Control
	_clue_picture.name = "PictureClue"
	_clue_picture.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_clue_picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_clue_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clue_frame.add_child(_clue_picture)

	_no_clue_frame = PanelContainer.new()
	_no_clue_frame.name = "NoPictureClue"
	_no_clue_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_no_clue_frame.size_flags_stretch_ratio = 1.0
	_no_clue_frame.custom_minimum_size = Vector2(
		UIKit.px(_lv(210.0, 150.0, 0.0)),
		UIKit.px(_lv(120.0, 90.0, 110.0)))
	var no_clue_box: StyleBoxFlat = _flat_box(Color(1.0, 0.97, 0.86), Color(0.78, 0.58, 0.26), 12)
	no_clue_box.set_border_width_all(2)
	no_clue_box.content_margin_left = UIKit.px(8.0)
	no_clue_box.content_margin_right = UIKit.px(8.0)
	no_clue_box.content_margin_top = UIKit.px(6.0)
	no_clue_box.content_margin_bottom = UIKit.px(6.0)
	_no_clue_frame.add_theme_stylebox_override("panel", no_clue_box)
	clue_row.add_child(_no_clue_frame)

	var no_clue_column: VBoxContainer = VBoxContainer.new()
	no_clue_column.alignment = BoxContainer.ALIGNMENT_CENTER
	no_clue_column.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	_no_clue_frame.add_child(no_clue_column)
	var no_clue_title: Label = UIKit.display_label("Read the word!", 17, WQColors.GREEN_DEEP)
	no_clue_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	no_clue_title.add_theme_font_size_override("font_size", _fs(17, 13, 14))
	no_clue_title.add_theme_constant_override("outline_size", 0)
	no_clue_column.add_child(no_clue_title)
	var no_clue_body: Label = UIKit.body_medium_label(
		"Read the words by yourself!" if _compact()
		else "The pictures are resting. Read the words and sentences by yourself!",
		12, true, true)
	no_clue_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	no_clue_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	no_clue_body.add_theme_font_size_override("font_size", _fs(12, 11, 11))
	no_clue_body.add_theme_color_override("font_color", WQColors.INK_SOFT)
	no_clue_body.add_theme_constant_override("outline_size", 0)
	no_clue_column.add_child(no_clue_body)
	if not (_compact() or _portrait()):
		clue_row.add_child(word_row)

	var sentence_panel: PanelContainer = PanelContainer.new()
	sentence_panel.name = "SentencePanel"
	sentence_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sentence_panel.size_flags_stretch_ratio = 1.15
	sentence_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sentence_panel.custom_minimum_size = Vector2(UIKit.px(_lv(220.0, 150.0, 0.0)), 0.0)
	var sentence_box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.93), Color(0.72, 0.50, 0.22), 14)
	sentence_box.set_border_width_all(2)
	sentence_box.content_margin_left = UIKit.px(10.0)
	sentence_box.content_margin_right = UIKit.px(10.0)
	sentence_box.content_margin_top = UIKit.px(5.0)
	sentence_box.content_margin_bottom = UIKit.px(5.0)
	sentence_panel.add_theme_stylebox_override("panel", sentence_box)
	clue_row.add_child(sentence_panel)

	var sentence_row: HBoxContainer = HBoxContainer.new()
	sentence_row.add_theme_constant_override("separation", int(round(UIKit.px(7.0))))
	sentence_panel.add_child(sentence_row)
	var sentence_accent: ColorRect = ColorRect.new()
	sentence_accent.name = "SentenceAccent"
	sentence_accent.color = Color(0.31, 0.62, 0.31)
	sentence_accent.custom_minimum_size = Vector2(UIKit.px(4.0), 0.0)
	sentence_accent.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sentence_accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sentence_row.add_child(sentence_accent)

	var sentence_column: VBoxContainer = VBoxContainer.new()
	sentence_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sentence_column.alignment = BoxContainer.ALIGNMENT_CENTER
	sentence_column.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	sentence_row.add_child(sentence_column)

	var read_caption: Label = UIKit.body_medium_label("Read the sentence:", 13, true, false)
	read_caption.name = "SentenceCaption"
	read_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	read_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	read_caption.add_theme_font_size_override("font_size", _fs(13, 10, 11))
	read_caption.add_theme_color_override("font_color", WQColors.INK_SOFT)
	read_caption.add_theme_constant_override("outline_size", 0)
	sentence_column.add_child(read_caption)

	_sentence_tokens = HFlowContainer.new()
	_sentence_tokens.name = "SentenceTokens"
	_sentence_tokens.alignment = FlowContainer.ALIGNMENT_CENTER
	_sentence_tokens.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sentence_tokens.add_theme_constant_override("h_separation", int(round(UIKit.px(2.0))))
	_sentence_tokens.add_theme_constant_override("v_separation", int(round(UIKit.px(1.0))))
	sentence_column.add_child(_sentence_tokens)

	_refresh_item()
	return board


# -----------------------------------------------------------------------------
# Word palette
# -----------------------------------------------------------------------------

## The five word controls live in a transparent layer above the page. They are
## the reliable touch/readable faces of the 3D garden signs, not a second row.
func _mount_sign_layer() -> void:
	if _garden_stage == null:
		return
	var layer: Control = Control.new()
	layer.name = "SignLayer"
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(layer)
	add_child(layer)
	_sign_layer = layer

	var holder: Control = Control.new()
	holder.name = "WordPalette"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(holder)
	layer.add_child(holder)

	_palette_buttons.clear()
	for word: String in TARGET_WORDS:
		var button: Button = Button.new()
		button.name = "WordCard_%s" % word
		button.text = word
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.add_theme_font_override("font", UIKit.font_display_face())
		button.add_theme_font_size_override("font_size", _fs(28, 20, 23))
		for state: String in ["font_color", "font_hover_color", "font_pressed_color",
				"font_focus_color", "font_disabled_color"]:
			button.add_theme_color_override(state, WQColors.INK)
		button.tooltip_text = "Practice the word '%s'" % word
		button.pressed.connect(_on_palette_pressed.bind(word))
		PressFeedback.attach(button, 13, false)
		holder.add_child(button)
		_palette_buttons[word] = button
	_refresh_palette(str(_display_item().get("word", "")))


## Puts each plaque over its 3D sign, clamped inside the open garden stage and
## separated from its neighbours. Runs after every rebuild/resize.
func _place_sign_plaques() -> void:
	await get_tree().process_frame
	if _garden_stage == null or not is_instance_valid(_garden_stage):
		return
	var stage: Rect2 = _garden_stage.get_global_rect()
	if stage.size.x < 40.0 or stage.size.y < 40.0:
		return
	var count: int = TARGET_WORDS.size()
	var gap: float = 10.0
	var side: float = clampf(minf(
		(stage.size.x - gap * float(count - 1) - 16.0) / float(count),
		stage.size.y - 16.0), 40.0, 104.0)
	var desired: Array[Dictionary] = []
	for index: int in count:
		var word: String = TARGET_WORDS[index]
		var button: Button = _palette_buttons.get(word) as Button
		if button == null or not is_instance_valid(button):
			continue
		var centre: Vector2 = _project_sign(word)
		if centre.x < 0.0:
			centre = stage.position + Vector2(
				stage.size.x * (float(index) + 0.5) / float(count), stage.size.y * 0.5)
		desired.append({"button": button, "centre": centre})
	desired.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a["centre"] as Vector2).x < (b["centre"] as Vector2).x)
	# One ordered row: every plaque keeps its own sign's height and is separated
	# horizontally from its left neighbour. Clamping happens before this pass, so
	# it can never push a plaque back onto another one.
	var left: float = stage.position.x + 8.0
	var right: float = stage.end.x - side - 8.0
	var xs: Array[float] = []
	for index: int in desired.size():
		var centre: Vector2 = desired[index]["centre"] as Vector2
		var x: float = maxf(centre.x - side * 0.5, left)
		if index > 0:
			x = maxf(x, xs[index - 1] + side + gap)
		xs.append(x)
	if not xs.is_empty() and xs[xs.size() - 1] > right:
		var shift: float = xs[xs.size() - 1] - right
		for index: int in xs.size():
			xs[index] = maxf(left, xs[index] - shift)
		for index: int in range(1, xs.size()):
			xs[index] = maxf(xs[index], xs[index - 1] + side + gap)
	for index: int in desired.size():
		var button: Button = desired[index]["button"] as Button
		var centre: Vector2 = desired[index]["centre"] as Vector2
		var y: float = clampf(centre.y - side * 0.5,
			stage.position.y + 8.0, stage.end.y - side - 8.0)
		button.position = Vector2(xs[index], y)
		button.size = Vector2(side, side)


## Screen-space position of a garden sign, through the presentation camera.
func _project_sign(word: String) -> Vector2:
	if _farm_camera == null or _farm_viewport == null or _farm_scene == null \
			or not _sign_world.has(word):
		return Vector2(-1.0, -1.0)
	var world: Vector3 = _sign_world[word] as Vector3
	if _farm_camera.is_position_behind(world):
		return Vector2(-1.0, -1.0)
	var point: Vector2 = _farm_camera.unproject_position(world)
	var vp_size: Vector2 = Vector2(_farm_viewport.size)
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		return Vector2(-1.0, -1.0)
	var rect: Rect2 = _farm_scene.get_global_rect()
	return rect.position + Vector2(
		point.x / vp_size.x * rect.size.x, point.y / vp_size.y * rect.size.y)


# -----------------------------------------------------------------------------
# Footer
# -----------------------------------------------------------------------------

func _build_footer() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "Footer"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))

	_prev_button = _pill_button("PREVIOUS", false, Vector2(142.0, _lv(88.0, 56.0, 64.0)))
	_prev_button.name = "PreviousButton"
	_prev_button.add_theme_font_size_override("font_size", _fs(15, 12, 13))
	_pad_nav_button(_prev_button, false)
	_prev_chevron = _add_nav_chevron(_prev_button, false, WQColors.INK)
	_prev_button.pressed.connect(_on_previous_pressed)
	row.add_child(_prev_button)

	_audio_status = UIKit.body_medium_label(
		"Tap the word card or the speaker to hear the word.", 13, true, true)
	_audio_status.name = "AudioStatus"
	_audio_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_audio_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_audio_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_audio_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_audio_status.add_theme_font_size_override("font_size", _fs(14, 12, 13))
	_audio_status.add_theme_color_override("font_color", Color(1.0, 0.98, 0.90))
	_audio_status.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	_audio_status.add_theme_constant_override("outline_size", 2)
	# The prompt plaque already carries the same hint; on short screens the
	# wrapped status line is what makes the footer tall.
	_audio_status.visible = not _compact() and not _portrait()
	row.add_child(_audio_status)

	_next_button = _pill_button("NEXT", true, Vector2(180.0, _lv(88.0, 56.0, 64.0)))
	_next_button.name = "NextButton"
	_next_button.add_theme_font_size_override("font_size", _fs(22, 17, 18))
	_pad_nav_button(_next_button, true)
	_next_chevron = _add_nav_chevron(_next_button, true, Color(1.0, 0.98, 0.92))
	_next_button.pressed.connect(_on_next_pressed)
	row.add_child(_next_button)
	return row


## Reserves room for the drawn chevron inside a pill button's text area.
func _pad_nav_button(button: Button, arrow_right: bool) -> void:
	if button == null:
		return
	var pad: float = UIKit.px(20.0)
	for state: String in ["normal", "hover", "focus", "pressed", "hover_pressed", "disabled"]:
		var source: StyleBox = button.get_theme_stylebox(state)
		if not (source is StyleBoxFlat):
			continue
		var box: StyleBoxFlat = (source as StyleBoxFlat).duplicate() as StyleBoxFlat
		if arrow_right:
			box.content_margin_right += pad
		else:
			box.content_margin_left += pad
		button.add_theme_stylebox_override(state, box)


## A crisp vector chevron instead of an arrow glyph the display font may not
## carry. Mouse-transparent, so the whole pill stays one touch target.
func _add_nav_chevron(button: Button, right: bool, colour: Color) -> Control:
	var chevron: Chevron = Chevron.new()
	chevron.name = "NextChevron" if right else "PreviousChevron"
	chevron.points_right = right
	chevron.colour = colour
	button.add_child(chevron)
	if right:
		chevron.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
		chevron.offset_left = -UIKit.px(26.0)
		chevron.offset_right = -UIKit.px(10.0)
	else:
		chevron.set_anchors_preset(Control.PRESET_LEFT_WIDE)
		chevron.offset_left = UIKit.px(10.0)
		chevron.offset_right = UIKit.px(26.0)
	return chevron


# -----------------------------------------------------------------------------
# Item rendering
# -----------------------------------------------------------------------------

func _refresh_item() -> void:
	var item: Dictionary = _display_item()
	if item.is_empty():
		return
	var word: String = str(item.get("word", ""))
	var previewing: bool = preview_index >= 0

	if _word_card_button != null and is_instance_valid(_word_card_button):
		_word_card_button.text = word
		_style_word_card(word)
	if _speaker_button != null and is_instance_valid(_speaker_button):
		_speaker_button.disabled = false
	if _board_prompt != null and is_instance_valid(_board_prompt):
		if show_round_two:
			# The announcement lives in the existing prompt plaque instead of
			# stacking another panel, so it costs no extra board height.
			_board_prompt.text = "ROUND 2 - READ WITHOUT THE PICTURE!"
		elif previewing:
			_board_prompt.text = "Practice word: %s (tap again to return)" % word.to_upper()
		else:
			_board_prompt.text = "Tap the card to hear and read the word:"
		var prompt_icon: Control = find_child("PromptAudioIcon", true, false) as Control
		if prompt_icon != null:
			prompt_icon.visible = not show_round_two
	_refresh_clue(item)
	_refresh_sentence(item)
	_refresh_palette(word)
	_refresh_progress()
	if _prev_button != null and is_instance_valid(_prev_button):
		_prev_button.disabled = item_index <= 0
		if _prev_chevron != null and is_instance_valid(_prev_chevron):
			_prev_chevron.modulate = Color(1.0, 1.0, 1.0, 0.40) if _prev_button.disabled else Color.WHITE
	if _next_button != null and is_instance_valid(_next_button):
		_next_button.text = "FINISH" if item_index >= items.size() - 1 else "NEXT"
	if _audio_status != null and is_instance_valid(_audio_status) and last_audio_request.is_empty():
		_audio_status.text = "Tap the word card or the speaker to hear the word."


func _style_word_card(word: String) -> void:
	if _word_card_button == null or not is_instance_valid(_word_card_button):
		return
	var fill: Color = _word_color(word)
	var normal: StyleBoxFlat = _word_card_box(fill, "normal")
	var hover: StyleBoxFlat = _word_card_box(fill, "hover")
	var pressed: StyleBoxFlat = _word_card_box(fill, "pressed")
	_word_card_button.add_theme_stylebox_override("normal", normal)
	_word_card_button.add_theme_stylebox_override("hover", hover)
	_word_card_button.add_theme_stylebox_override("pressed", pressed)
	_word_card_button.add_theme_stylebox_override("hover_pressed", pressed)
	_word_card_button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _word_card_box(fill: Color, state: String) -> StyleBoxFlat:
	var face: Color = fill.lightened(0.62)
	var edge: Color = fill.darkened(0.34)
	if state == "hover":
		face = fill.lightened(0.70)
	elif state == "pressed":
		face = fill.lightened(0.50)
	var box: StyleBoxFlat = _flat_box(face, edge, 20)
	box.set_border_width_all(4)
	box.content_margin_left = UIKit.px(12.0)
	box.content_margin_right = UIKit.px(12.0)
	box.content_margin_top = UIKit.px(2.0)
	box.content_margin_bottom = UIKit.px(4.0)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.22)
	box.shadow_size = 5
	box.shadow_offset = Vector2(0.0, 3.0)
	return box


func _refresh_clue(item: Dictionary) -> void:
	var has_clue: bool = bool(item.get("picture_clue", true))
	if _clue_frame != null and is_instance_valid(_clue_frame):
		_clue_frame.visible = has_clue
	if _no_clue_frame != null and is_instance_valid(_no_clue_frame):
		_no_clue_frame.visible = not has_clue
	if has_clue and _clue_picture != null and is_instance_valid(_clue_picture):
		var kind_index: int = clampi(_display_index(), 0, CLUE_KINDS.size() - 1)
		_clue_picture.set("kind", CLUE_KINDS[kind_index])
		_clue_picture.queue_redraw()


func _refresh_sentence(item: Dictionary) -> void:
	if _sentence_tokens == null or not is_instance_valid(_sentence_tokens):
		return
	for child: Node in _sentence_tokens.get_children():
		_sentence_tokens.remove_child(child)
		child.queue_free()
	var target: String = str(item.get("word", "")).to_lower()
	var sentence: String = str(item.get("sentence", ""))
	var pieces: PackedStringArray = sentence.split(" ", false)
	for piece_index: int in pieces.size():
		var token: String = pieces[piece_index]
		var label: Label = Label.new()
		label.name = "Token%d" % piece_index
		label.text = token if piece_index == pieces.size() - 1 else token + " "
		label.add_theme_font_override("font", UIKit.font_body_medium())
		label.add_theme_font_size_override("font_size", _fs(25, 20, 22))
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if _core_word(token) == target:
			label.add_theme_color_override("font_color", Color(0.72, 0.14, 0.14))
			var highlight: StyleBoxFlat = _flat_box(
				Color(1.0, 0.85, 0.85), Color(0.86, 0.40, 0.40), 7)
			highlight.set_border_width_all(1)
			highlight.content_margin_left = UIKit.px(4.0)
			highlight.content_margin_right = UIKit.px(4.0)
			highlight.content_margin_top = 0.0
			highlight.content_margin_bottom = 0.0
			label.add_theme_stylebox_override("normal", highlight)
			label.name = "TargetToken%d" % piece_index
		else:
			label.add_theme_color_override("font_color", WQColors.INK)
		_sentence_tokens.add_child(label)


func _core_word(token: String) -> String:
	var text: String = token.to_lower()
	while not text.is_empty() and not _is_letter(text.substr(0, 1)):
		text = text.substr(1)
	while not text.is_empty() and not _is_letter(text.substr(text.length() - 1, 1)):
		text = text.substr(0, text.length() - 1)
	return text


func _is_letter(character: String) -> bool:
	if character.is_empty():
		return false
	return (character >= "a" and character <= "z") or (character >= "A" and character <= "Z")


func _refresh_palette(selected_word: String) -> void:
	for word: String in TARGET_WORDS:
		var button: Button = _palette_buttons.get(word) as Button
		if button == null or not is_instance_valid(button):
			continue
		var selected: bool = word == selected_word
		var normal: StyleBoxFlat = _palette_box(word, selected, "normal")
		button.add_theme_stylebox_override("normal", normal)
		button.add_theme_stylebox_override("hover", _palette_box(word, selected, "hover"))
		button.add_theme_stylebox_override("pressed", _palette_box(word, selected, "pressed"))
		button.add_theme_stylebox_override("hover_pressed", _palette_box(word, selected, "pressed"))
		button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _palette_box(word: String, selected: bool, state: String) -> StyleBoxFlat:
	var fill: Color = _word_color(word)
	if state == "hover":
		fill = fill.lightened(0.10)
	elif state == "pressed":
		fill = fill.darkened(0.08)
	var edge: Color = Color(0.30, 0.18, 0.07) if selected else fill.darkened(0.38)
	var box: StyleBoxFlat = _flat_box(fill, edge, 13)
	box.set_border_width_all(5 if selected else 3)
	box.content_margin_left = UIKit.px(4.0)
	box.content_margin_right = UIKit.px(4.0)
	box.content_margin_top = UIKit.px(2.0)
	box.content_margin_bottom = UIKit.px(3.0)
	if selected:
		box.shadow_color = Color(1.0, 0.86, 0.30, 0.70)
		box.shadow_size = 6
		box.shadow_offset = Vector2.ZERO
	return box


func _refresh_progress() -> void:
	var previewing: bool = preview_index >= 0
	if _progress_label != null and is_instance_valid(_progress_label):
		_progress_label.text = (
			"Practice: %s" % str(_display_item().get("word", "")).to_upper()) if previewing \
			else _progress_text()
	if _progress_seeds != null and is_instance_valid(_progress_seeds):
		# A preview is not the current numbered item: hide the sequence meter.
		_progress_seeds.visible = not previewing
		_progress_seeds.call("set_progress",
			clampi(item_index + 1, 1, maxi(items.size(), 1)), maxi(items.size(), 1))


func _progress_text() -> String:
	if items.is_empty():
		return "0 / %d" % TOTAL_ITEMS
	var total: int = items.size()
	return "%d / %d" % [clampi(item_index + 1, 1, total), total]


func _on_word_card_pressed() -> void:
	word_card_press_count += 1
	_speak_word(str(_display_item().get("word", "")))


func _on_speaker_pressed() -> void:
	speaker_press_count += 1
	_speak_word(str(_display_item().get("word", "")))


func _on_palette_pressed(word: String) -> void:
	palette_press_count += 1
	last_tapped = word
	show_round_two = false
	var match_index: int = _matching_item_index(word)
	# Tapping the same card again leaves the preview and restores the sequence.
	preview_index = -1 if match_index == preview_index else match_index
	_speak_word(word)
	_refresh_item()


func _speak_word(word: String) -> void:
	if word.is_empty():
		return
	WordTrailAudio.stop()
	last_audio_request = word
	# The five target words must always use their Joanna recordings. A missing
	# or invalid file is reported explicitly instead of silently switching to
	# the device TTS voice.
	if TARGET_WORDS.has(word.to_lower()) and not Session1Audio.has_word(word):
		last_audio_ok = false
		if _audio_status != null and is_instance_valid(_audio_status):
			_audio_status.text = "Voice recording missing for '%s'." % word
		_pulse_speaker()
		return
	last_audio_ok = WordTrailAudio.speak_word(word)
	if _audio_status != null and is_instance_valid(_audio_status):
		if last_audio_ok:
			_audio_status.text = "Listen: %s" % word.to_upper()
		else:
			_audio_status.text = "Voice is not available here. Read the word aloud!"
	_pulse_speaker()


## A short scale pulse on the speaker, the visible half of "the audio played".
## It never pretends to know how long the utterance lasts.
func _pulse_speaker() -> void:
	if _speaker_button == null or not is_instance_valid(_speaker_button):
		return
	if _speaker_tween != null and _speaker_tween.is_valid():
		_speaker_tween.kill()
	_speaker_button.pivot_offset = _speaker_button.size * 0.5
	_speaker_button.scale = Vector2.ONE
	_speaker_tween = create_tween()
	_speaker_tween.tween_property(_speaker_button, "scale", Vector2(1.12, 1.12), 0.10) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_speaker_tween.tween_property(_speaker_button, "scale", Vector2.ONE, 0.18) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func _on_next_pressed() -> void:
	next_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	show_round_two = false
	# A preview is not the sequence: NEXT returns to the real item first.
	if preview_index >= 0:
		preview_index = -1
		last_audio_request = ""
		_refresh_item()
		return
	if item_index >= items.size() - 1:
		_finish_mission()
		return
	var previous_index: int = item_index
	item_index += 1
	if previous_index == 9 and item_index == 10 and not round_two_announced:
		round_two_announced = true
		show_round_two = true
	last_audio_request = ""
	_refresh_item()


func _on_previous_pressed() -> void:
	previous_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	show_round_two = false
	if preview_index >= 0:
		preview_index = -1
		last_audio_request = ""
		_refresh_item()
		return
	item_index = maxi(0, item_index - 1)
	last_audio_request = ""
	_refresh_item()


# -----------------------------------------------------------------------------
# Completion
# -----------------------------------------------------------------------------

## Records the finished LEARN step through the canonical word-trail record.
## LEARN has no wrong answers, so every presented item counts as practiced;
## the record can never award stars or unlock a location (record_attempt is
## deliberately not called).
func _finish_mission() -> void:
	completed = true
	preview_index = -1
	if not completion_recorded:
		completion_recorded = true
		GameState.record_word_trail_step(LOCATION_ID, STEP_ID, items.size(), items.size(), [])
		Session1Audio.play_sfx(Session1Audio.KEY_COMPLETE)
	_rebuild()


func _build_completion() -> Control:
	var centre: CenterContainer = CenterContainer.new()
	centre.name = "CompletionCentre"
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centre.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var panel: PanelContainer = PanelContainer.new()
	panel.name = "CompletionPanel"
	panel.custom_minimum_size = Vector2(UIKit.px(560.0), 0.0)
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.92), Color(0.27, 0.58, 0.30), 24)
	box.set_border_width_all(4)
	box.content_margin_left = UIKit.px(24.0)
	box.content_margin_right = UIKit.px(24.0)
	box.content_margin_top = UIKit.px(16.0)
	box.content_margin_bottom = UIKit.px(16.0)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.24)
	box.shadow_size = 8
	box.shadow_offset = Vector2(0.0, 4.0)
	panel.add_theme_stylebox_override("panel", box)
	centre.add_child(panel)

	var column: VBoxContainer = VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	panel.add_child(column)

	var stars: HBoxContainer = HBoxContainer.new()
	stars.alignment = BoxContainer.ALIGNMENT_CENTER
	stars.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	column.add_child(stars)
	for index: int in 3:
		var star: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_STAR,
			Vector2(UIKit.px(54.0 - float(index) * 6.0), UIKit.px(54.0 - float(index) * 6.0)))
		stars.add_child(star)

	var title: Label = UIKit.display_label("Great Job, Farm Helper!", 40, WQColors.GREEN_DEEP)
	title.name = "CompletionTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", _fs(40, 28, 32))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)

	var subtitle: Label = UIKit.body_medium_label(
		"You have practiced all 20 learning items!", 20, true, true)
	subtitle.name = "CompletionSubtitle"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_font_size_override("font_size", _fs(20, 15, 17))
	subtitle.add_theme_color_override("font_color", WQColors.INK_SOFT)
	subtitle.add_theme_constant_override("outline_size", 0)
	column.add_child(subtitle)

	var words: HBoxContainer = HBoxContainer.new()
	words.name = "CompletionWords"
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	column.add_child(words)
	for word: String in TARGET_WORDS:
		var chip: PanelContainer = PanelContainer.new()
		chip.custom_minimum_size = Vector2(UIKit.px(74.0), UIKit.px(40.0))
		var chip_box: StyleBoxFlat = _flat_box(_word_color(word), _word_color(word).darkened(0.38), 11)
		chip_box.set_border_width_all(2)
		chip.add_theme_stylebox_override("panel", chip_box)
		var chip_label: Label = UIKit.display_label(word, 20, WQColors.INK)
		chip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chip_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		chip_label.add_theme_font_size_override("font_size", _fs(20, 16, 17))
		chip_label.add_theme_constant_override("outline_size", 0)
		chip.add_child(chip_label)
		words.add_child(chip)

	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.name = "CompletionButtons"
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	column.add_child(buttons)

	var again: Button = _pill_button("PRACTICE AGAIN", true, Vector2(210.0, 56.0))
	again.name = "PracticeAgainButton"
	again.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	again.pressed.connect(_on_practice_again_pressed)
	buttons.add_child(again)

	var back: Button = _pill_button("BACK TO FARM", false, Vector2(210.0, 56.0))
	back.name = "BackToFarmButton"
	back.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	back.pressed.connect(_on_back_pressed)
	buttons.add_child(back)
	return centre


func _on_practice_again_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	item_index = 0
	preview_index = -1
	completed = false
	round_two_announced = false
	show_round_two = false
	last_audio_request = ""
	_rebuild()


# -----------------------------------------------------------------------------
# Missing content
# -----------------------------------------------------------------------------

func _build_missing() -> Control:
	var centre: CenterContainer = CenterContainer.new()
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centre.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _flat_box(
		Color(1.0, 0.98, 0.90), Color(0.72, 0.50, 0.24), 20))
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	panel.add_child(column)
	centre.add_child(panel)

	var title: Label = UIKit.display_label("MISSION NOT AVAILABLE", 30, WQColors.WOOD_DARK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", _fs(30, 22, 24))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)

	var body: Label = UIKit.body_medium_label(
		"The Farm word cards could not be read. Please go back and try again.", 16, true, true)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	body.add_theme_color_override("font_color", WQColors.INK_SOFT)
	body.add_theme_constant_override("outline_size", 0)
	column.add_child(body)

	var back: Button = _pill_button("BACK TO FARM", true, Vector2(200.0, 52.0))
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(_on_back_pressed)
	column.add_child(back)
	return centre


# -----------------------------------------------------------------------------
# Navigation
# -----------------------------------------------------------------------------

func _on_back_pressed() -> void:
	home_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if suppress_navigation:
		return
	GameState.active_session_id = LOCATION_ID
	SceneRouter.goto_scene_faded(WORD_TRAIL_SCENE)


# -----------------------------------------------------------------------------
# Shared widgets
# -----------------------------------------------------------------------------

func _pill_button(text: String, primary: bool, min_size: Vector2) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.clip_text = false
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size = Vector2(
		maxf(UIKit.px(min_size.x), 88.0), maxf(UIKit.px(min_size.y), 44.0))
	button.add_theme_font_override("font", UIKit.font_display_face())
	button.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	var ink: Color = Color(1.0, 0.98, 0.92) if primary else WQColors.INK
	for state: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_focus_color", "font_disabled_color"]:
		button.add_theme_color_override(state, ink)
	var kind: String = "primary" if primary else "secondary"
	button.add_theme_stylebox_override("normal", WQStyles.button(kind))
	button.add_theme_stylebox_override("hover", WQStyles.button(kind, "hover"))
	button.add_theme_stylebox_override("focus", WQStyles.button(kind, "focus"))
	button.add_theme_stylebox_override("pressed", WQStyles.button(kind, "pressed"))
	button.add_theme_stylebox_override("hover_pressed", WQStyles.button(kind, "pressed"))
	button.add_theme_stylebox_override("disabled", WQStyles.button("disabled"))
	PressFeedback.attach(button)
	return button


func _flat_box(fill: Color, edge: Color, radius: int) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_corner_radius_all(radius)
	box.anti_aliasing = true
	return box


func _plaque_box(fill: Color, edge: Color, radius: int) -> StyleBoxFlat:
	var box: StyleBoxFlat = _flat_box(fill, edge, radius)
	box.set_border_width_all(2)
	box.content_margin_left = UIKit.px(10.0)
	box.content_margin_right = UIKit.px(10.0)
	box.content_margin_top = UIKit.px(2.0)
	box.content_margin_bottom = UIKit.px(2.0)
	return box


func _wood_box() -> StyleBoxFlat:
	var box: StyleBoxFlat = _flat_box(
		Color(0.60, 0.38, 0.19), Color(0.27, 0.15, 0.06), 18)
	box.set_border_width_all(4)
	box.content_margin_left = UIKit.px(11.0)
	box.content_margin_right = UIKit.px(11.0)
	box.content_margin_top = UIKit.px(8.0)
	box.content_margin_bottom = UIKit.px(8.0)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.26)
	box.shadow_size = 7
	box.shadow_offset = Vector2(0.0, 4.0)
	return box


## The lighter carved plank inset inside the main wooden board. Two wood tones
## give the board a frame depth a single flat panel cannot.
func _board_inset_box() -> StyleBoxFlat:
	var box: StyleBoxFlat = _flat_box(
		Color(0.67, 0.45, 0.23), Color(0.35, 0.20, 0.08), 14)
	box.set_border_width_all(2)
	box.content_margin_left = UIKit.px(8.0)
	box.content_margin_right = UIKit.px(8.0)
	box.content_margin_top = UIKit.px(4.0)
	box.content_margin_bottom = UIKit.px(4.0)
	return box


## Round cream speaker control with a gold carved rim. `state` covers the states
## Godot can ask for; "focus" is intentionally empty because the control is touch-first.
func _speaker_box(state: String) -> StyleBoxFlat:
	var fill: Color = Color(1.0, 0.97, 0.86)
	var edge: Color = Color(0.78, 0.56, 0.18)
	if state == "hover":
		fill = Color(1.0, 0.99, 0.92)
		edge = Color(0.88, 0.66, 0.20)
	elif state == "pressed" or state == "hover_pressed":
		fill = Color(1.0, 0.86, 0.45)
		edge = Color(0.60, 0.38, 0.08)
	elif state == "disabled":
		fill = Color(0.88, 0.86, 0.80)
		edge = Color(0.58, 0.54, 0.46)
	var box: StyleBoxFlat = _flat_box(fill, edge, 48)
	box.set_border_width_all(3)
	box.content_margin_left = UIKit.px(7.0)
	box.content_margin_right = UIKit.px(7.0)
	box.content_margin_top = UIKit.px(7.0)
	box.content_margin_bottom = UIKit.px(7.0)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.24)
	box.shadow_size = 4
	box.shadow_offset = Vector2(0.0, 2.0)
	return box


func _word_color(word: String) -> Color:
	return WORD_COLORS.get(word.to_lower(), WQColors.CREAM_WARM) as Color


# -----------------------------------------------------------------------------
# Layout metrics (QA aid: proves the 1280x720 screen fits without a scrollbar)
# -----------------------------------------------------------------------------

func _capture_layout_metrics() -> void:
	for _i: int in 3:
		await get_tree().process_frame
	if not is_inside_tree():
		return
	var scroll: ScrollContainer = find_child("PageScroll", true, false) as ScrollContainer
	var page: Control = scroll.get_child(0) as Control if scroll != null and scroll.get_child_count() > 0 else null
	var content: float = page.get_combined_minimum_size().y if page != null else 0.0
	var available: float = scroll.size.y if scroll != null else 0.0
	layout_metrics = {
		"viewport": _layout_size(),
		"content_height": content,
		"available_height": available,
		"fits": content <= available + 1.0,
	}


# -----------------------------------------------------------------------------
# Small drawn widgets
# -----------------------------------------------------------------------------

## The 20-item progress meter: one little seed per learning item -- green once
## practiced, gold for the current one, cream for the rest. A segmented meter
## stays legible in the compact header where a continuous bar reads as a smudge.
class ProgressSeeds extends Control:
	var value: int = 1
	var total: int = 20

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func set_progress(current: int, count: int) -> void:
		value = current
		total = maxi(count, 1)
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 4.0 or h < 2.0:
			return
		var gap: float = maxf(1.0, w * 0.004)
		var segment: float = (w - gap * float(total - 1)) / float(total)
		for index: int in total:
			var x: float = float(index) * (segment + gap)
			var top: float = h * 0.18
			var height: float = h * 0.64
			var colour: Color = Color(0.86, 0.79, 0.62)
			if index < value - 1:
				colour = Color(0.38, 0.66, 0.30)
			elif index == value - 1:
				top = 0.0
				height = h
				colour = Color(1.0, 0.76, 0.20)
			draw_rect(Rect2(x, top, maxf(segment, 1.0), height), colour, true)


## A vector chevron for the navigation pills, drawn rather than typed so it
## cannot turn into a missing-glyph box at large display sizes.
class Chevron extends Control:
	var points_right: bool = true
	var colour: Color = Color(1.0, 1.0, 1.0)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 2.0 or h < 2.0:
			return
		var direction: float = 1.0 if points_right else -1.0
		var reach: float = clampf(minf(h * 0.16, w * 0.9), 4.0, 10.0)
		var centre: Vector2 = Vector2(w * 0.5, h * 0.5)
		var points: PackedVector2Array = PackedVector2Array([
			centre + Vector2(-direction * reach * 0.6, -reach),
			centre + Vector2(direction * reach * 0.6, 0.0),
			centre + Vector2(-direction * reach * 0.6, reach),
		])
		draw_polyline(points, colour, maxf(2.0, h * 0.045), true)
