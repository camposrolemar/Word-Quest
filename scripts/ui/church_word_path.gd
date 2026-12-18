class_name ChurchWordPath
extends Control
## Church / Activity 1 - LEARN: Church Word Path.
##
## A 10-item listen-and-choose activity. The learner hears a target word, taps the
## matching stepping stone, and the character advances one step toward the church on
## each correct answer. Completing all 10 questions reaches the church entrance.
##
## Results are recorded through the existing Word Trail step convention:
## GameState.record_word_trail_step("church", "step1", correct, total, missed).
## That keeps progression canonical without unlocking the next destination.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")
const WordTrailAudio = preload("res://scripts/ui/word_trail_audio.gd")
const WQStyles = preload("res://scripts/ui/word_quest_styles.gd")
const WQColors = preload("res://resources/ui/theme/WordQuestColors.gd")
const WQType = preload("res://resources/ui/theme/WordQuestTypography.gd")

const WORD_TRAIL_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"
const MAP_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"

const ART_CHURCH: Texture2D = preload("res://assets/art/locations/church.svg")

const LOCATION_ID: String = "church"
const STEP_ID: String = "step1"
const DESTINATION_TEXT: String = "CHURCH"
const TITLE_TEXT: String = "Church Word Path"
const PART_TEXT: String = "Part 1 - Listen and Choose"
const INSTRUCTION_TEXT: String = (
	"Tap LISTEN to hear the word. Tap the stepping stone that matches what you heard. "
	+ "Each correct answer moves you one step closer to the church!")

const TARGETS: Array[String] = ["they", "went", "to", "the", "we"]

## Exact client question sequence and choice order.
const ITEMS: Array[Dictionary] = [
	{"spoken": "they", "choices": ["went", "they", "we"], "answer": "they"},
	{"spoken": "went", "choices": ["to", "went", "the"], "answer": "went"},
	{"spoken": "to", "choices": ["they", "the", "to"], "answer": "to"},
	{"spoken": "the", "choices": ["we", "went", "the"], "answer": "the"},
	{"spoken": "we", "choices": ["they", "to", "we"], "answer": "we"},
	{"spoken": "they", "choices": ["the", "they", "went"], "answer": "they"},
	{"spoken": "to", "choices": ["to", "we", "the"], "answer": "to"},
	{"spoken": "went", "choices": ["they", "went", "we"], "answer": "went"},
	{"spoken": "we", "choices": ["went", "the", "we"], "answer": "we"},
	{"spoken": "the", "choices": ["to", "the", "they"], "answer": "the"},
]

## The real church's world position, read from the instantiated VillageWorld.
var _church_world_pos: Vector3 = Vector3(-11.0, 0.0, -34.0)

## Rear-camera follow distance. The avatar is 3.698 m tall at scale 1.0
## (1.664 m at the 0.45 village scale); at FOV 55 this puts her at ~33% of
## the frame height, fully visible, with the church above her head.
const CAMERA_FOLLOW_DISTANCE: float = 4.8
## Oblique three-quarter composition (client reference): the camera sits this
## far to Jelian's right and yaws slightly left, so she reads on the left of
## the frame with the church centre-right and the path running diagonally.
const CAMERA_SIDE_OFFSET: float = 3.0
const CAMERA_YAW_DEGREES: float = 12.0
## Louder target-word narration for Grade 3 learners on small speakers. TTS goes
## to full platform volume (it bypasses every Godot bus); recorded words get
## +4 dB on top of the calibrated trim, whose peaks stay at or below -7 dBFS, so
## they stay at or below -3 dBFS. Voice OFF and master mute are still enforced.
const CHURCH_TTS_VOLUME: int = 100
const CHURCH_VOICE_GAIN_DB: float = 4.0

const CHOICE_COLORS: Array[Color] = [
	Color(0.98, 0.87, 0.58),
	Color(0.80, 0.93, 0.99),
	Color(0.90, 0.96, 0.78),
]

const INK: Color = Color(0.16, 0.11, 0.07)
const WOOD: Color = Color(0.50, 0.32, 0.16)
const WOOD_DARK: Color = Color(0.30, 0.18, 0.08)
const CREAM: Color = Color(1.0, 0.98, 0.93)
const GREEN: Color = Color(0.20, 0.58, 0.30)
const RED: Color = Color(0.72, 0.26, 0.24)
const GOLD: Color = Color(1.0, 0.86, 0.40)

static var suppress_navigation: bool = false

## Public state for tests and QA.
var item_index: int = 0
var score: int = 0
var answered: bool = false
var completed: bool = false
var completion_recorded: bool = false
var missed: Array[String] = []
var attempts_by_item: Array[int] = []
var item_first_try_correct: Array[bool] = []
var correct_items: int = 0
var path_position: int = 0
var character_moving: bool = false
var last_audio_request: String = ""
var last_audio_ok: bool = false
var last_tapped: String = ""
var home_press_count: int = 0
var replay_press_count: int = 0
var next_press_count: int = 0
var last_feedback: String = ""
var last_feedback_correct: bool = false

var _status_label: Label = null
var _feedback_label: Label = null
var _score_label: Label = null
var _question_label: Label = null
var _choice_buttons: Array[Button] = []
var _next_button: Button = null
var _listen_button: Button = null
var _replay_button: Button = null
var _character_viewport: SubViewport = null
var _character_avatar: Player3D = null
var _character_pivot: Node3D = null
var _camera_rig: Node3D = null
var _camera_3d: Camera3D = null
var _path_markers: Array[MeshInstance3D] = []
var _pending_advance: bool = false


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	_reset_attempts()
	_rebuild()
	if not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)


func _exit_tree() -> void:
	WordTrailAudio.stop()


func _on_viewport_resized() -> void:
	_rebuild()


func _reset_attempts() -> void:
	attempts_by_item.clear()
	item_first_try_correct.clear()
	for _i: int in ITEMS.size():
		attempts_by_item.append(0)
		item_first_try_correct.append(false)


func _layout_size() -> Vector2:
	var view: Vector2 = get_viewport().get_visible_rect().size
	if view.length_squared() <= 1.0:
		view = UIKit.DESIGN_SIZE
	return view


func _portrait() -> bool:
	var view: Vector2 = _layout_size()
	return view.y > view.x


func _compact() -> bool:
	var view: Vector2 = _layout_size()
	return view.y <= 720.0 or view.x <= 1100.0


func _fs(desktop: int, mobile: int) -> int:
	var view: Vector2 = _layout_size()
	var base: int = desktop if view.x >= 900.0 else mobile
	if view.y <= 680.0:
		base = maxi(20, int(round(float(base) * clampf(view.y / 680.0, 0.74, 1.0))))
	return base


func _clear() -> void:
	WordTrailAudio.stop()
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_status_label = null
	_feedback_label = null
	_score_label = null
	_question_label = null
	_choice_buttons.clear()
	_next_button = null
	_listen_button = null
	_replay_button = null
	_character_viewport = null
	_character_avatar = null
	_character_pivot = null
	_camera_rig = null
	_camera_3d = null
	_path_markers.clear()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	_clear()
	var size: Vector2 = _layout_size()
	UIKit.begin(size)

	var backdrop: Control = _build_backdrop()
	backdrop.name = "ChurchGardenBackdrop"
	add_child(backdrop)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "PageScroll"
	UIKit.full_rect(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	add_child(scroll)

	var page: MarginContainer = MarginContainer.new()
	page.name = "Page"
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = (Control.SIZE_EXPAND_FILL if not _portrait()
		else Control.SIZE_SHRINK_BEGIN)
	var side: float = clampf(UIKit.safe_inset(size.x, true), 10.0, 24.0)
	var vert: float = clampf(UIKit.safe_inset(size.y, false), 4.0, 10.0)
	page.add_theme_constant_override("margin_left", int(round(UIKit.px(side))))
	page.add_theme_constant_override("margin_right", int(round(UIKit.px(side))))
	page.add_theme_constant_override("margin_top", int(round(UIKit.px(vert))))
	page.add_theme_constant_override("margin_bottom", int(round(UIKit.px(vert))))
	scroll.add_child(page)

	var root_col: VBoxContainer = VBoxContainer.new()
	root_col.name = "RootColumn"
	root_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_col.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	page.add_child(root_col)

	root_col.add_child(_build_header())
	root_col.add_child(_build_target_panel())

	# Client layout: the third-person 3D adventure view fills the upper area,
	# the dedicated information area sits below it.
	var scene_panel: Control = _build_path_scene()
	scene_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scene_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_col.add_child(scene_panel)

	if completed:
		var completion_panel: Control = _build_completion_panel()
		completion_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		root_col.add_child(completion_panel)
	else:
		var question_panel: Control = _build_question_panel()
		question_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		question_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		root_col.add_child(question_panel)

	_sync_choice_state()

func _build_backdrop() -> Control:
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var sky: ColorRect = ColorRect.new()
	sky.color = Color(0.72, 0.90, 1.0)
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(sky)

	var sun: ColorRect = ColorRect.new()
	sun.color = Color(1.0, 0.96, 0.72, 0.55)
	sun.set_anchors_preset(Control.PRESET_TOP_LEFT)
	sun.offset_left = UIKit.px(40.0)
	sun.offset_top = UIKit.px(20.0)
	sun.offset_right = UIKit.px(180.0)
	sun.offset_bottom = UIKit.px(160.0)
	sun.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(sun)

	var grass: ColorRect = ColorRect.new()
	grass.color = Color(0.56, 0.80, 0.42)
	grass.set_anchors_preset(Control.PRESET_FULL_RECT)
	grass.anchor_top = 0.45
	grass.offset_top = 0.0
	grass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(grass)

	var grass2: ColorRect = ColorRect.new()
	grass2.color = Color(0.50, 0.74, 0.38, 0.45)
	grass2.set_anchors_preset(Control.PRESET_FULL_RECT)
	grass2.anchor_top = 0.62
	grass2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(grass2)

	# Decorative flowers/trees as simple colored controls for GL-safe 2D garden.
	for spec: Dictionary in _garden_decor():
		var d: ColorRect = ColorRect.new()
		d.color = spec.get("color", Color.WHITE) as Color
		d.set_anchors_preset(Control.PRESET_TOP_LEFT)
		d.position = UIKit.svec(spec.get("pos", Vector2.ZERO) as Vector2)
		d.size = UIKit.svec(spec.get("size", Vector2(20, 20)) as Vector2)
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(d)

	var wash: ColorRect = ColorRect.new()
	wash.color = Color(1.0, 0.99, 0.95, 0.08)
	wash.set_anchors_preset(Control.PRESET_FULL_RECT)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(wash)
	return root


func _garden_decor() -> Array[Dictionary]:
	return [
		{"pos": Vector2(30, 420), "size": Vector2(90, 140), "color": Color(0.34, 0.58, 0.28)},
		{"pos": Vector2(55, 380), "size": Vector2(80, 80), "color": Color(0.42, 0.72, 0.34)},
		{"pos": Vector2(1160, 410), "size": Vector2(90, 150), "color": Color(0.33, 0.56, 0.27)},
		{"pos": Vector2(1185, 370), "size": Vector2(80, 80), "color": Color(0.44, 0.74, 0.35)},
		{"pos": Vector2(220, 560), "size": Vector2(18, 18), "color": Color(1.0, 0.72, 0.78)},
		{"pos": Vector2(250, 575), "size": Vector2(16, 16), "color": Color(1.0, 0.92, 0.55)},
		{"pos": Vector2(980, 560), "size": Vector2(18, 18), "color": Color(1.0, 0.74, 0.80)},
		{"pos": Vector2(1010, 575), "size": Vector2(16, 16), "color": Color(0.96, 0.84, 1.0)},
		{"pos": Vector2(520, 590), "size": Vector2(16, 16), "color": Color(1.0, 0.90, 0.62)},
		{"pos": Vector2(760, 585), "size": Vector2(16, 16), "color": Color(1.0, 0.78, 0.82)},
	]


func _build_header() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "HeaderRow"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))

	var sign: PanelContainer = PanelContainer.new()
	sign.name = "TitleSign"
	sign.custom_minimum_size = Vector2(UIKit.px(340.0), UIKit.px(84.0))
	# Local copy of the shared sign: tighter nine-patch margins so the stacked
	# header + path + info panel fit 720p. The shared resource is not modified.
	var sign_style: StyleBoxTexture = WQStyles.wooden_sign_compact()
	sign_style.texture_margin_left = 18.0
	sign_style.texture_margin_right = 18.0
	sign_style.texture_margin_top = 14.0
	sign_style.texture_margin_bottom = 14.0
	sign.add_theme_stylebox_override("panel", sign_style)
	var sign_col: VBoxContainer = VBoxContainer.new()
	sign_col.alignment = BoxContainer.ALIGNMENT_CENTER
	sign.add_child(sign_col)
	var dest: Label = UIKit.display_label(DESTINATION_TEXT, 20, Color(1.0, 0.94, 0.76))
	dest.name = "DestinationLabel"
	dest.add_theme_font_size_override("font_size", _fs(20, 20))
	dest.add_theme_color_override("font_outline_color", WOOD_DARK)
	dest.add_theme_constant_override("outline_size", 2)
	sign_col.add_child(dest)
	var title: Label = UIKit.display_label(TITLE_TEXT, 30, Color(1.0, 0.96, 0.80))
	title.name = "ActivityTitle"
	title.add_theme_font_size_override("font_size", _fs(30, 26))
	title.add_theme_color_override("font_outline_color", WOOD_DARK)
	title.add_theme_constant_override("outline_size", 3)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sign_col.add_child(title)
	row.add_child(sign)

	# Instructions now live in the lower information area; the header keeps sign + progress + BACK.
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)

	var status_box: VBoxContainer = VBoxContainer.new()
	status_box.name = "StatusBox"
	status_box.alignment = BoxContainer.ALIGNMENT_CENTER
	status_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	status_box.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	row.add_child(status_box)

	_question_label = UIKit.display_label(_question_counter_text(), 24, WOOD_DARK)
	_question_label.name = "QuestionCounter"
	_question_label.add_theme_font_size_override("font_size", _fs(24, 20))
	_question_label.add_theme_constant_override("outline_size", 0)
	status_box.add_child(_question_label)

	_score_label = UIKit.display_label(_score_text(), 24, GREEN)
	_score_label.name = "ScoreLabel"
	_score_label.add_theme_font_size_override("font_size", _fs(24, 20))
	_score_label.add_theme_constant_override("outline_size", 0)
	status_box.add_child(_score_label)

	var back: Button = _pill_button("BACK", false, Vector2(110.0, 88.0))
	back.name = "BackButton"
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(_on_back_pressed)
	row.add_child(back)
	return row


func _build_target_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "TargetWordPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", WQStyles.wooden())
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	panel.add_child(row)
	var label: Label = UIKit.display_label("TARGET WORDS:", 22, Color(1.0, 0.95, 0.82))
	label.add_theme_font_size_override("font_size", _fs(22, 20))
	label.add_theme_color_override("font_outline_color", WOOD_DARK)
	label.add_theme_constant_override("outline_size", 1)
	row.add_child(label)
	for word: String in TARGETS:
		var chip: PanelContainer = PanelContainer.new()
		chip.name = "TargetWord_%s" % word
		var box: StyleBoxFlat = WQStyles.card_soft()
		box.bg_color = Color(1.0, 0.97, 0.90)
		box.border_color = _target_border_color(word)
		box.set_border_width_all(maxi(2, int(round(UIKit.px(2.0)))))
		chip.add_theme_stylebox_override("panel", box)
		var chip_label: Label = UIKit.display_label(word.to_upper(), 24, WOOD_DARK)
		chip_label.add_theme_font_size_override("font_size", _fs(24, 20))
		chip_label.add_theme_constant_override("outline_size", 0)
		chip.add_child(chip_label)
		row.add_child(chip)
	return panel


func _target_border_color(word: String) -> Color:
	var stats: Dictionary = _target_stats().get(word, {}) as Dictionary
	var seen: int = int(stats.get("seen", 0))
	var correct: int = int(stats.get("correct", 0))
	var total: int = _target_total(word)
	if seen >= total and correct >= total and total > 0:
		return GREEN
	if seen > 0:
		return Color(0.88, 0.62, 0.20)
	return Color(0.74, 0.56, 0.30)


func _target_total(word: String) -> int:
	var total: int = 0
	for item: Dictionary in ITEMS:
		if _same(str(item.get("answer", "")), word):
			total += 1
	return total


func _target_stats() -> Dictionary:
	var stats: Dictionary = {}
	for word: String in TARGETS:
		stats[word] = {"seen": 0, "correct": 0, "first_try": 0}
	for i: int in ITEMS.size():
		var item: Dictionary = ITEMS[i]
		var target: String = str(item.get("answer", ""))
		if not stats.has(target):
			continue
		var entry: Dictionary = stats[target] as Dictionary
		var item_done: bool = i < correct_items or (i == item_index and answered)
		if item_done:
			entry["seen"] = int(entry.get("seen", 0)) + 1
			entry["correct"] = int(entry.get("correct", 0)) + 1
			if bool(item_first_try_correct[i]):
				entry["first_try"] = int(entry.get("first_try", 0)) + 1
		stats[target] = entry
	return stats

func _build_path_scene() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "PathPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# The 3D view takes whatever the header, target panel and info area leave.
	# The floor only matters on very short screens; the completion card needs more room.
	var view: Vector2 = _layout_size()
	var frac: float = 0.10 if completed else 0.14
	panel.custom_minimum_size = Vector2(0.0, clampf(view.y * frac, 60.0, 240.0))
	var panel_style: StyleBoxFlat = WQStyles.card_soft()
	panel_style.bg_color = Color(0.98, 1.0, 0.96, 0.72)
	panel.add_theme_stylebox_override("panel", panel_style)

	# The 3D adventure view. Named CharacterMarker because the QA harness
	# requires that Control, and it is where Jelian is presented.
	var container: SubViewportContainer = SubViewportContainer.new()
	container.name = "CharacterMarker"
	# Stretched, with a fixed render resolution: resizing the viewport to the
	# container made the container's minimum size grow with the panel, which
	# pushed the whole page taller on every NEXT (measured 339 -> 672 px).
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(container)

	var viewport: SubViewport = SubViewport.new()
	viewport.name = "AdventureViewport"
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.size = Vector2i(1232, 320)
	container.add_child(viewport)
	_character_viewport = viewport

	_build_adventure_world(viewport)

	# Word choices are the interaction layer on top of the foreground word stones.
	var choice_row: Control = Control.new()
	choice_row.name = "ChoiceRow"
	choice_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(choice_row)
	panel.add_child(choice_row)

	_choice_buttons.clear()
	var item: Dictionary = _current_item()
	var choices: Array = item.get("choices", []) as Array
	for i: int in choices.size():
		var word: String = str(choices[i])
		var btn: Button = _stone_choice_button(word, i)
		btn.pressed.connect(_on_choice_pressed.bind(word, btn))
		choice_row.add_child(btn)
		_choice_buttons.append(btn)

	# Destination tag over the church (the harness requires a Control named ChurchGoal).
	var goal: Control = Control.new()
	goal.name = "ChurchGoal"
	goal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(goal)
	var goal_label: Label = UIKit.display_label("CHURCH", 20, Color(1.0, 0.97, 0.88))
	goal_label.name = "ChurchLabel"
	goal_label.add_theme_font_size_override("font_size", _fs(20, 20))
	goal_label.add_theme_color_override("font_outline_color", WOOD_DARK)
	goal_label.add_theme_constant_override("outline_size", 3)
	goal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	goal_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	goal_label.offset_left = -UIKit.px(150.0)
	goal_label.offset_right = -UIKit.px(10.0)
	goal_label.offset_top = UIKit.px(8.0)
	goal_label.offset_bottom = UIKit.px(34.0)
	goal.add_child(goal_label)

	container.resized.connect(_layout_path_elements)
	_layout_path_elements()
	return panel


## The adventure view: the ACTUAL VillageWorld (as a hub backdrop, the same
## pattern CharacterSelect and Road3DPresentation use), with Jelian walking
## the real churchyard toward the real ParishChurch. Only the camera, the
## character and the stepping stones are added here.
func _build_adventure_world(viewport: SubViewport) -> void:
	# Reuse the production village: free its default player before it enters
	# the tree, run it as a hub backdrop, then take the camera over.
	var world_scene: PackedScene = load(MAP_SCENE) as PackedScene
	if world_scene == null:
		push_error("ChurchWordPath: VillageWorld.tscn could not be loaded.")
		return
	var village: Node3D = world_scene.instantiate() as Node3D
	var default_player: Node = village.get_node_or_null("Player")
	if default_player != null:
		default_player.free()
	village.hub_mode = true
	viewport.add_child(village)
	var village_rig: Node = village.get_node_or_null("CameraRig")
	if village_rig != null:
		village_rig.process_mode = Node.PROCESS_MODE_DISABLED
		var village_cam: Camera3D = village_rig.find_child("Camera3D", true, false) as Camera3D
		if village_cam != null:
			village_cam.current = false
	var church: Node3D = village.get_node_or_null("Church") as Node3D
	if church == null:
		church = village.find_child("Church", true, false) as Node3D
	if church != null:
		_church_world_pos = church.global_position

	# Stepping stones on the real ground, leading to the church façade.
	var points: Array[Vector3] = _path_points_3d()
	_path_markers.clear()
	for i: int in ITEMS.size():
		var stone: MeshInstance3D = MeshInstance3D.new()
		stone.name = "PathStone_%d" % (i + 1)
		var cyl: CylinderMesh = CylinderMesh.new()
		cyl.top_radius = 0.30
		cyl.bottom_radius = 0.34
		cyl.height = 0.07
		cyl.radial_segments = 10
		cyl.rings = 1
		stone.mesh = cyl
		stone.material_override = _solid(Color(0.78, 0.76, 0.70))
		stone.position = Vector3(points[i].x, 0.04, points[i].z)
		viewport.add_child(stone)
		_path_markers.append(stone)

	# Rear third-person camera rig: behind Jelian, facing the church.
	_camera_rig = Node3D.new()
	_camera_rig.name = "CameraRig"
	_camera_rig.position = Vector3(points[0].x + CAMERA_SIDE_OFFSET, 0.0, points[0].z + CAMERA_FOLLOW_DISTANCE)
	viewport.add_child(_camera_rig)

	_camera_3d = Camera3D.new()
	_camera_3d.name = "AdventureCamera"
	_camera_3d.fov = 55.0
	_camera_3d.position = Vector3(0.0, 0.95, 0.0)
	_camera_3d.rotation_degrees = Vector3(-6.0, CAMERA_YAW_DEGREES, 0.0)
	_camera_rig.add_child(_camera_3d)
	_camera_3d.current = true

	# Foreground word stones in front of the camera, kept in view as it follows.
	for i: int in 3:
		var word_stone: MeshInstance3D = MeshInstance3D.new()
		word_stone.name = "WordStone_%d" % (i + 1)
		var wcyl: CylinderMesh = CylinderMesh.new()
		wcyl.top_radius = 0.55
		wcyl.bottom_radius = 0.60
		wcyl.height = 0.10
		wcyl.radial_segments = 12
		wcyl.rings = 1
		word_stone.mesh = wcyl
		var stone_color: Color = CHOICE_COLORS[i % CHOICE_COLORS.size()]
		word_stone.material_override = _solid(stone_color.darkened(0.12))
		var wx: float = [-1.4, 0.0, 1.4][i]
		word_stone.position = Vector3(wx, 0.05, -1.9)
		_camera_rig.add_child(word_stone)

	_create_character_3d(viewport, points[0])


func _solid(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	return material


## Ten forward steps from the foreground to the church entrance, gently
## winding. Index 0 is Jelian's start; index ITEMS.size() is the arrival.
func _path_points_3d() -> Array[Vector3]:
	var points: Array[Vector3] = []
	for i: int in ITEMS.size() + 1:
		var t: float = float(i) / float(ITEMS.size())
		# From the street side of the churchyard to the forecourt. The path
		# drifts slightly west of the façade axis so it runs diagonally in
		# frame. The church is ~18 m ahead at the start (fully in frame) and
		# ~6 m ahead at the end (arrival).
		points.append(Vector3(_church_world_pos.x + sin(t * TAU) * 0.4 - t * 1.5, 0.02,
			_church_world_pos.z + 18.0 - t * 12.0))
	return points


## Jelian as a real 3D avatar on the path, facing away from the camera
## toward the church (rear third-person view).
func _create_character_3d(parent: Node, start: Vector3) -> void:
	_character_pivot = Node3D.new()
	_character_pivot.name = "Jelian"
	_character_pivot.position = start
	parent.add_child(_character_pivot)

	var avatar: Player3D = Player3D.new()
	VillageWorld.configure_avatar(avatar, GameState.character_id)
	avatar.control_enabled = false
	avatar.face_movement = false
	avatar.simulate_physics = false
	avatar.analyze_gait = false
	# The established village avatar scale - framing is the camera's job, not scale's.
	avatar.model_scale = 0.45
	_character_pivot.add_child(avatar)
	# Model front is +Z at rotation.y = 0, so PI turns the back to the camera.
	_character_pivot.rotation.y = PI
	_character_avatar = avatar
	avatar.play_idle()





## Keeps the viewport at the container's real size (stretch is off, so this is
## allowed and never warns) and lays the three choices out in a FIXED
## foreground band.
##
## Root cause of the old drift: the buttons were positioned from
## `Camera3D.unproject_position()` of the word stones 1.9 m ahead of a camera
## pitched down, which lands below the viewport bottom; the clamp then pinned
## them to the edge, so they read as displaced/clipped as the view changed.
## A fixed band never depends on where the camera is in the world; the stone
## meshes are instead placed on the ground under the buttons.
func _layout_path_elements() -> void:
	if _character_viewport == null or not is_instance_valid(_character_viewport):
		return
	var container: SubViewportContainer = null
	if _character_viewport.get_parent() is SubViewportContainer:
		container = _character_viewport.get_parent() as SubViewportContainer
	if _camera_3d == null or not is_instance_valid(_camera_3d) or _camera_rig == null:
		return
	if not _camera_3d.is_inside_tree():
		return
	# Never reset the character while a step is in flight: this layout runs on
	# every panel resize (feedback/NEXT appearing), and snapping here killed
	# the walk tween one frame after it started, so Jelian teleported instead
	# of walking. Placement still happens when the screen is at rest.
	if not character_moving and not _pending_advance:
		_position_character_at(path_position, false)
	var view: Vector2 = container.size if container != null else _layout_size()
	var btn_h: float = clampf(UIKit.px(88.0), 44.0, maxf(44.0, view.y - UIKit.px(12.0)))
	var margin: float = UIKit.px(6.0)
	for i: int in _choice_buttons.size():
		var btn: Button = _choice_buttons[i]
		if btn == null or not is_instance_valid(btn):
			continue
		btn.custom_minimum_size = Vector2(btn.custom_minimum_size.x, btn_h)
		btn.size = btn.custom_minimum_size
		# Three equal columns along the bottom edge of the gameplay view.
		var centre: Vector2 = Vector2(view.x * (0.25 + 0.25 * float(i)), view.y - margin - btn_h * 0.5)
		btn.position = centre - btn.size * 0.5
		var stone: MeshInstance3D = _camera_rig.get_node_or_null("WordStone_%d" % (i + 1)) as MeshInstance3D
		if stone != null:
			var ground: Vector3 = _ground_under_screen(centre)
			stone.position = ground - _camera_rig.position
			# Fit the stone disc under its button instead of letting its rim
			# protrude beside it: metres per screen pixel at the stone's depth.
			var dist: float = (_camera_3d.global_position - ground).length()
			var mpp: float = 2.0 * tan(deg_to_rad(_camera_3d.fov) * 0.5) * dist / maxf(view.y, 1.0)
			var wanted: float = btn.size.x * mpp * 0.9
			var fit: float = clampf(wanted / 1.2, 0.35, 1.0)
			stone.scale = Vector3(fit, 1.0, fit)


## The village ground point seen under a screen position. Used to keep each
## word stone physically beneath its button, wherever the camera stands.
func _ground_under_screen(screen: Vector2) -> Vector3:
	# Container pixels -> viewport pixels (the container stretches the render).
	var container: SubViewportContainer = _character_viewport.get_parent() as SubViewportContainer
	var vp: Vector2 = screen
	if container != null and container.size.x > 1.0 and container.size.y > 1.0:
		vp = screen * (Vector2(_character_viewport.size) / container.size)
	var origin: Vector3 = _camera_3d.project_ray_origin(vp)
	var dir: Vector3 = _camera_3d.project_ray_normal(vp)
	if absf(dir.y) < 0.0001:
		return _camera_rig.position + Vector3(0.0, 0.05, -3.0)
	# Clamped in front of the camera but never past Jelian, so the stones can
	# never be hidden behind her.
	var t: float = clampf((0.05 - origin.y) / dir.y, 1.0, 3.5)
	return origin + dir * t


## Where the camera rig should sit for a character at `character_pos`:
## 2.4 m directly behind, same height, so the view stays a rear third-person view.
func _camera_target_for(character_pos: Vector3) -> Vector3:
	return Vector3(character_pos.x + CAMERA_SIDE_OFFSET, 0.0, character_pos.z + CAMERA_FOLLOW_DISTANCE)


## Moves Jelian forward along the 3D path and carries the camera with her.
func _position_character_at(progress: int, animate: bool) -> void:
	if _character_pivot == null or not is_instance_valid(_character_pivot):
		return
	var points: Array[Vector3] = _path_points_3d()
	var target: Vector3 = points[clampi(progress, 0, points.size() - 1)]
	var cam_target: Vector3 = _camera_target_for(target)
	if not animate or not is_inside_tree():
		_character_pivot.position = target
		if _camera_rig != null and is_instance_valid(_camera_rig):
			_camera_rig.position = cam_target
		character_moving = false
		if _character_avatar != null and is_instance_valid(_character_avatar):
			_character_avatar.play_idle()
		return
	character_moving = true
	if _character_avatar != null and is_instance_valid(_character_avatar):
		_character_avatar.play_walk()
	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(_character_pivot, "position", target, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if _camera_rig != null and is_instance_valid(_camera_rig):
		tween.tween_property(_camera_rig, "position", cam_target, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.finished.connect(func() -> void:
		character_moving = false
		if _character_avatar != null and is_instance_valid(_character_avatar):
			_character_avatar.play_idle()
		if _pending_advance and not completed:
			_pending_advance = false
			_after_movement())

## Lower information area: instructions + prompt + audio status on the left,
## LISTEN/REPLAY, feedback and NEXT on the right. Word choices live on the
## path stones above (see _build_path_scene); handlers are unchanged.
func _build_question_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "QuestionPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var style: StyleBoxFlat = WQStyles.instruction()
	style.set_border_width_all(maxi(2, int(round(UIKit.px(2.0)))))
	style.border_color = Color(0.84, 0.60, 0.28)
	panel.add_theme_stylebox_override("panel", style)

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "LowerRow"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(14.0))))
	panel.add_child(row)

	var left_col: VBoxContainer = VBoxContainer.new()
	left_col.name = "InfoColumn"
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_stretch_ratio = 1.5
	left_col.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	row.add_child(left_col)

	var instruction: Label = UIKit.body_medium_label(INSTRUCTION_TEXT, 24, true, true)
	instruction.name = "InstructionLabel"
	instruction.add_theme_font_size_override("font_size", _fs(24, 20))
	instruction.add_theme_color_override("font_color", Color(0.30, 0.20, 0.10))
	instruction.add_theme_constant_override("outline_size", 0)
	instruction.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	instruction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left_col.add_child(instruction)

	var prompt: Label = UIKit.display_label(_prompt_text(), 24, WOOD_DARK)
	prompt.name = "PromptLabel"
	prompt.add_theme_font_size_override("font_size", _fs(24, 20))
	prompt.add_theme_constant_override("outline_size", 0)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left_col.add_child(prompt)

	_status_label = UIKit.body_medium_label("", 20, true, true)
	_status_label.name = "AudioStatus"
	_status_label.add_theme_font_size_override("font_size", _fs(20, 20))
	_status_label.add_theme_color_override("font_color", Color(0.42, 0.30, 0.14))
	_status_label.add_theme_constant_override("outline_size", 0)
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	left_col.add_child(_status_label)

	_feedback_label = UIKit.body_medium_label("", 24, true, true)
	_feedback_label.name = "FeedbackLabel"
	_feedback_label.add_theme_font_size_override("font_size", _fs(24, 20))
	_feedback_label.add_theme_constant_override("outline_size", 0)
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left_col.add_child(_feedback_label)

	# One action row keeps the info area short enough that NEXT is always on screen.
	var controls: HBoxContainer = HBoxContainer.new()
	controls.name = "AudioControls"
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	controls.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	controls.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	row.add_child(controls)

	_listen_button = _pill_button("LISTEN", true, Vector2(136.0, 88.0))
	_listen_button.name = "ListenButton"
	_listen_button.icon = ArtLibrary.UI_ACTIVITY_SOUND
	_listen_button.add_theme_constant_override("icon_max_width", int(round(UIKit.px(20.0))))
	_listen_button.pressed.connect(_on_listen_pressed)
	controls.add_child(_listen_button)

	_replay_button = _pill_button("REPLAY", false, Vector2(136.0, 88.0))
	_replay_button.name = "ReplayButton"
	_replay_button.pressed.connect(_on_replay_pressed)
	controls.add_child(_replay_button)

	_next_button = _pill_button("NEXT", true, Vector2(120.0, 88.0))
	_next_button.name = "NextButton"
	_next_button.visible = false
	_next_button.pressed.connect(_on_next_pressed)
	controls.add_child(_next_button)

	return panel


func _stone_choice_button(word: String, index: int) -> Button:
	var btn: Button = Button.new()
	btn.name = "Choice_%s_%d" % [word, index]
	btn.text = word
	btn.focus_mode = Control.FOCUS_NONE
	btn.clip_text = false
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	# 88 design px at the 1280x720 base; scales down with the viewport, never below 44.
	btn.custom_minimum_size = Vector2(maxf(UIKit.px(136.0), 44.0), maxf(UIKit.px(88.0), 44.0))
	btn.add_theme_font_override("font", UIKit.font_display_face())
	btn.add_theme_font_size_override("font_size", _fs(34, 28))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		btn.add_theme_color_override(state, INK)
	_apply_stone_style(btn, index, "normal")
	return btn


func _apply_stone_style(btn: Button, index: int, state: String) -> void:
	if btn == null or not is_instance_valid(btn):
		return
	var fill: Color = CHOICE_COLORS[index % CHOICE_COLORS.size()]
	var edge: Color = Color(0.58, 0.45, 0.28)
	if state == "correct":
		fill = Color(0.76, 0.93, 0.78)
		edge = GREEN
	elif state == "wrong":
		fill = Color(1.0, 0.84, 0.84)
		edge = RED
	elif state == "disabled":
		fill = fill.lerp(Color(0.86, 0.86, 0.86), 0.35)
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(3)
	box.corner_radius_top_left = 28
	box.corner_radius_top_right = 28
	box.corner_radius_bottom_left = 20
	box.corner_radius_bottom_right = 20
	box.shadow_color = Color(0, 0, 0, 0.14)
	box.shadow_size = 3
	box.shadow_offset = Vector2(0, 3)
	box.content_margin_left = 10.0
	box.content_margin_right = 10.0
	box.content_margin_top = 8.0
	box.content_margin_bottom = 8.0
	for style_name: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		btn.add_theme_stylebox_override(style_name, box.duplicate())
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

func _current_item() -> Dictionary:
	if item_index < 0 or item_index >= ITEMS.size():
		return {}
	return ITEMS[item_index]


func _current_answer() -> String:
	return str(_current_item().get("answer", ""))


func _question_counter_text() -> String:
	var shown: int = clampi(item_index + 1, 1, ITEMS.size())
	if completed:
		shown = ITEMS.size()
	return "%d / %d" % [shown, ITEMS.size()]


func _score_text() -> String:
	return "Score: %d / %d" % [score, ITEMS.size()]


func _prompt_text() -> String:
	if completed:
		return "You reached the church!"
	return "Listen to the word, then tap the matching stepping stone."


func _sync_choice_state() -> void:
	if _score_label != null and is_instance_valid(_score_label):
		_score_label.text = _score_text()
	if _question_label != null and is_instance_valid(_question_label):
		_question_label.text = _question_counter_text()
	if _next_button != null and is_instance_valid(_next_button):
		_next_button.visible = answered and not completed and not character_moving and not _pending_advance


func _on_listen_pressed() -> void:
	if completed:
		return
	_play_word(_current_answer(), true)


func _on_replay_pressed() -> void:
	if completed:
		return
	_play_word(_current_answer(), true)


func _play_word(word: String, announce: bool) -> void:
	if word.is_empty():
		return
	WordTrailAudio.stop()
	last_audio_request = word
	# One-narrator policy: the recorded Joanna bank is the only normal narrator.
	# A missing clip is reported by its exact path and the fallback is labelled,
	# never silently swapped in mid-activity.
	var recorded: bool = Session1Audio.has_word(word)
	if not recorded:
		push_warning("[ChurchWordPath] Missing narrator recording: %sword_%s.mp3 - OS TTS fallback is being used for '%s'." % [
			Session1Audio.VOICE_DIR, word.to_lower(), word])
	last_audio_ok = WordTrailAudio.speak_word(word, CHURCH_TTS_VOLUME, CHURCH_VOICE_GAIN_DB)
	if announce and _status_label != null and is_instance_valid(_status_label):
		if not last_audio_ok:
			_status_label.text = "No voice available - read the word aloud: %s" % word
		elif recorded:
			_status_label.text = "Listen: %s" % word
		else:
			_status_label.text = "Listen (fallback voice): %s" % word


func _on_choice_pressed(choice: String, btn: Button) -> void:
	if completed or answered or character_moving:
		return
	last_tapped = choice
	var expected: String = _current_answer()
	var item_attempt_idx: int = clampi(item_index, 0, attempts_by_item.size() - 1)
	attempts_by_item[item_attempt_idx] = int(attempts_by_item[item_attempt_idx]) + 1
	if _same(choice, expected):
		_handle_correct(btn)
	else:
		_handle_wrong(btn, expected)


func _handle_correct(btn: Button) -> void:
	answered = true
	score += 1
	var item_idx: int = clampi(item_index, 0, ITEMS.size() - 1)
	if int(attempts_by_item[item_idx]) == 1:
		item_first_try_correct[item_idx] = true
	correct_items += 1
	path_position = clampi(path_position + 1, 0, ITEMS.size())
	last_feedback = "Correct! Move forward one step!"
	last_feedback_correct = true
	Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
	_show_feedback(last_feedback, true)
	_set_choice_feedback(btn, true)
	_disable_choices()
	_sync_choice_state()
	_animate_progress()


func _handle_wrong(btn: Button, expected: String) -> void:
	last_feedback = "Try again! Listen carefully."
	last_feedback_correct = false
	_record_miss(expected)
	Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
	_show_feedback(last_feedback, false)
	_set_choice_feedback(btn, false)
	# Keep LISTEN/REPLAY and other choices available.
	for b: Button in _choice_buttons:
		if b != null and is_instance_valid(b) and b != btn:
			b.disabled = false
			b.mouse_filter = Control.MOUSE_FILTER_STOP
	# Allow retry on the wrong button as well? It was a wrong choice; better keep it enabled
	# but visually marked wrong so learner can choose another. Re-clicking same wrong choice
	# should just give feedback again; we'll allow it.
	if btn != null and is_instance_valid(btn):
		btn.disabled = false
		btn.mouse_filter = Control.MOUSE_FILTER_STOP


func _set_choice_feedback(selected: Button, correct: bool) -> void:
	for i: int in _choice_buttons.size():
		var b: Button = _choice_buttons[i]
		if b == null or not is_instance_valid(b):
			continue
		if b == selected:
			_apply_stone_style(b, i, "correct" if correct else "wrong")
		elif correct:
			# dim others on correct
			_apply_stone_style(b, i, "disabled")


func _disable_choices() -> void:
	for b: Button in _choice_buttons:
		if b != null and is_instance_valid(b):
			b.disabled = true
			b.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _show_feedback(message: String, success: bool) -> void:
	if _feedback_label == null or not is_instance_valid(_feedback_label):
		return
	_feedback_label.text = message
	_feedback_label.add_theme_color_override("font_color", GREEN if success else RED)
	var panel: PanelContainer = _feedback_label.get_parent() as PanelContainer
	if panel != null:
		panel.add_theme_stylebox_override("panel", WQStyles.feedback(success))


func _record_miss(word: String) -> void:
	var n: String = _normalise(word)
	for existing: String in missed:
		if _normalise(existing) == n:
			return
	missed.append(n)


func _animate_progress() -> void:
	_update_path_markers()
	_pending_advance = true
	_position_character_at(path_position, true)
	# If no tween was created (not in tree), finish immediately.
	if not character_moving:
		_pending_advance = false
		_after_movement()


## Recolours the 3D stepping stones: walked stones green, the current one gold.
func _update_path_markers() -> void:
	for i: int in _path_markers.size():
		var stone: MeshInstance3D = _path_markers[i]
		if stone == null or not is_instance_valid(stone):
			continue
		var done: bool = i < path_position
		var current: bool = i == path_position and not completed
		var material: StandardMaterial3D = stone.material_override as StandardMaterial3D
		if material == null:
			continue
		if done:
			material.albedo_color = Color(0.56, 0.78, 0.44)
		elif current:
			material.albedo_color = Color(1.0, 0.95, 0.72)
		else:
			material.albedo_color = Color(0.78, 0.76, 0.70)


func _after_movement() -> void:
	if completed:
		return
	if path_position >= ITEMS.size():
		_finish()
		return
	_sync_choice_state()
	if _next_button != null and is_instance_valid(_next_button):
		_next_button.visible = true

func _on_next_pressed() -> void:
	if not answered or completed or character_moving:
		return
	next_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	item_index += 1
	answered = false
	last_feedback = ""
	last_feedback_correct = false
	if item_index >= ITEMS.size():
		_finish()
		return
	# Refresh only the question layer: rebuilding would throw away and rebuild
	# the whole 3D world for every question.
	_refresh_for_item()


## Updates the choice stones, prompt, counters and feedback for the new item.
func _refresh_for_item() -> void:
	if _question_label != null and is_instance_valid(_question_label):
		_question_label.text = _question_counter_text()
	if _score_label != null and is_instance_valid(_score_label):
		_score_label.text = _score_text()
	var prompt: Label = find_child("PromptLabel", true, false) as Label
	if prompt != null:
		prompt.text = _prompt_text()
	if _feedback_label != null and is_instance_valid(_feedback_label):
		_feedback_label.text = ""
		_feedback_label.add_theme_color_override("font_color", Color(0.42, 0.30, 0.14))
	var choice_row: Control = find_child("ChoiceRow", true, false) as Control
	if choice_row != null:
		for btn: Button in _choice_buttons:
			if btn != null and is_instance_valid(btn):
				choice_row.remove_child(btn)
				btn.queue_free()
		_choice_buttons.clear()
		var item: Dictionary = _current_item()
		var choices: Array = item.get("choices", []) as Array
		for i: int in choices.size():
			var word: String = str(choices[i])
			var btn: Button = _stone_choice_button(word, i)
			btn.pressed.connect(_on_choice_pressed.bind(word, btn))
			choice_row.add_child(btn)
			_choice_buttons.append(btn)
	_update_path_markers()
	_layout_path_elements()
	_sync_choice_state()


func _finish() -> void:
	if completed:
		return
	completed = true
	path_position = ITEMS.size()
	_sync_choice_state()
	if not completion_recorded:
		completion_recorded = true
		GameState.record_word_trail_step(LOCATION_ID, STEP_ID, score, ITEMS.size(), missed.duplicate())
		Session1Audio.play_sfx(Session1Audio.KEY_COMPLETE)
	_rebuild()


func _build_completion_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "CompletionPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", WQStyles.card_elevated())
	var col: VBoxContainer = VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	panel.add_child(col)

	var heading: Label = UIKit.display_label("YOU REACHED THE CHURCH!", 32, GREEN)
	heading.name = "CompletionTitle"
	heading.add_theme_font_size_override("font_size", _fs(32, 26))
	heading.add_theme_constant_override("outline_size", 0)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(heading)

	var msg: Label = UIKit.body_medium_label(
		"Amazing! You completed the Church Word Path!", 24, true, true)
	msg.name = "CompletionMessage"
	msg.add_theme_font_size_override("font_size", _fs(24, 20))
	msg.add_theme_color_override("font_color", Color(0.24, 0.48, 0.24))
	msg.add_theme_constant_override("outline_size", 0)
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(msg)

	var score_lbl: Label = UIKit.display_label(
		"Score: %d / %d" % [score, ITEMS.size()], 28, WOOD_DARK)
	score_lbl.name = "CompletionScore"
	score_lbl.add_theme_font_size_override("font_size", _fs(28, 24))
	score_lbl.add_theme_constant_override("outline_size", 0)
	score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(score_lbl)

	var completed_lbl: Label = UIKit.body_medium_label(
		"Questions completed: %d / %d" % [ITEMS.size(), ITEMS.size()], 22, true)
	completed_lbl.name = "CompletionCompleted"
	completed_lbl.add_theme_font_size_override("font_size", _fs(22, 20))
	completed_lbl.add_theme_color_override("font_color", WOOD_DARK)
	completed_lbl.add_theme_constant_override("outline_size", 0)
	completed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(completed_lbl)

	var words_lbl: Label = UIKit.body_medium_label(
		"Target words practiced: THEY, WENT, TO, THE, WE", 20, true, true)
	words_lbl.name = "CompletionWords"
	words_lbl.add_theme_font_size_override("font_size", _fs(20, 20))
	words_lbl.add_theme_color_override("font_color", Color(0.36, 0.24, 0.10))
	words_lbl.add_theme_constant_override("outline_size", 0)
	words_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(words_lbl)

	var attempts_text: String = "Attempts: %d" % _total_attempts()
	var review_text: String = "Words to review: %s" % (", ".join(missed) if not missed.is_empty() else "none")
	var attempts_lbl: Label = UIKit.body_medium_label(
		"%s  |  %s" % [attempts_text, review_text], 20, true, true)
	attempts_lbl.name = "CompletionReview"
	attempts_lbl.add_theme_font_size_override("font_size", _fs(20, 20))
	attempts_lbl.add_theme_color_override("font_color", Color(0.42, 0.28, 0.12))
	attempts_lbl.add_theme_constant_override("outline_size", 0)
	attempts_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(attempts_lbl)

	var btn_row: HBoxContainer = HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))
	col.add_child(btn_row)

	var replay: Button = _pill_button("REPLAY ACTIVITY", true, Vector2(200.0, 88.0))
	replay.name = "ReplayActivityButton"
	replay.pressed.connect(_on_replay_activity_pressed)
	btn_row.add_child(replay)

	var back: Button = _pill_button("BACK TO CHURCH", false, Vector2(200.0, 88.0))
	back.name = "BackToChurchButton"
	back.pressed.connect(_on_back_pressed)
	btn_row.add_child(back)

	return panel


func _total_attempts() -> int:
	var total: int = 0
	for a: int in attempts_by_item:
		total += maxi(0, a)
	return total


func _on_replay_activity_pressed() -> void:
	replay_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	item_index = 0
	score = 0
	answered = false
	completed = false
	# completion_recorded stays true; record_word_trail_step handles best/attempts.
	missed.clear()
	_reset_attempts()
	correct_items = 0
	path_position = 0
	character_moving = false
	_pending_advance = false
	last_feedback = ""
	last_feedback_correct = false
	_rebuild()


func _on_back_pressed() -> void:
	home_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if suppress_navigation:
		return
	GameState.active_session_id = LOCATION_ID
	SceneRouter.goto_scene_faded(WORD_TRAIL_SCENE)


func _normalise(value: String) -> String:
	return value.strip_edges().to_lower().trim_suffix(".").trim_suffix(",")


func _same(left: String, right: String) -> bool:
	return _normalise(left) == _normalise(right)


func _pill_button(text: String, primary: bool, min_size: Vector2) -> Button:
	var node: Button = Button.new()
	node.text = text
	node.focus_mode = Control.FOCUS_NONE
	node.clip_text = false
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	# 88 design px height at the 1280x720 base; scales down with the viewport, never below 44.
	node.custom_minimum_size = Vector2(maxf(UIKit.px(min_size.x), 88.0), maxf(UIKit.px(min_size.y), 44.0))
	node.add_theme_font_override("font", UIKit.font_display_face())
	node.add_theme_font_size_override("font_size", _fs(WQType.BUTTON + 6, WQType.BUTTON + 4))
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
