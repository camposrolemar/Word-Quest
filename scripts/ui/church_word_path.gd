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
var _character_container: SubViewportContainer = null
var _character_viewport: SubViewport = null
var _character_avatar: Player3D = null
var _path_markers: Array[Control] = []
var _path_area: Control = null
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
		base = maxi(12, int(round(float(base) * clampf(view.y / 680.0, 0.74, 1.0))))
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
	_character_container = null
	_character_viewport = null
	_character_avatar = null
	_path_markers.clear()
	_path_area = null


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
	root_col.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	page.add_child(root_col)

	root_col.add_child(_build_header())
	root_col.add_child(_build_target_panel())

	var content_row: HBoxContainer = HBoxContainer.new()
	content_row.name = "ContentRow"
	content_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	root_col.add_child(content_row)

	var scene_panel: Control = _build_path_scene()
	scene_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scene_panel.size_flags_stretch_ratio = 1.25
	content_row.add_child(scene_panel)

	if completed:
		var completion_panel: Control = _build_completion_panel()
		completion_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		completion_panel.size_flags_stretch_ratio = 1.0
		content_row.add_child(completion_panel)
	else:
		var question_panel: Control = _build_question_panel()
		question_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		question_panel.size_flags_stretch_ratio = 1.0
		content_row.add_child(question_panel)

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
	sign.custom_minimum_size = Vector2(UIKit.px(360.0), UIKit.px(92.0))
	sign.add_theme_stylebox_override("panel", WQStyles.wooden_sign_compact())
	var sign_col: VBoxContainer = VBoxContainer.new()
	sign_col.alignment = BoxContainer.ALIGNMENT_CENTER
	sign.add_child(sign_col)
	var dest: Label = UIKit.display_label(DESTINATION_TEXT, 13, Color(1.0, 0.94, 0.76))
	dest.name = "DestinationLabel"
	dest.add_theme_font_size_override("font_size", _fs(13, 13))
	dest.add_theme_color_override("font_outline_color", WOOD_DARK)
	dest.add_theme_constant_override("outline_size", 2)
	sign_col.add_child(dest)
	var title: Label = UIKit.display_label(TITLE_TEXT, 24, Color(1.0, 0.96, 0.80))
	title.name = "ActivityTitle"
	title.add_theme_font_size_override("font_size", _fs(24, 22))
	title.add_theme_color_override("font_outline_color", WOOD_DARK)
	title.add_theme_constant_override("outline_size", 3)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sign_col.add_child(title)
	row.add_child(sign)

	var info: VBoxContainer = VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	row.add_child(info)
	var part: Label = UIKit.display_label(PART_TEXT, 16, WOOD_DARK)
	part.name = "PartLabel"
	part.add_theme_font_size_override("font_size", _fs(16, 15))
	part.add_theme_constant_override("outline_size", 0)
	info.add_child(part)
	var instruction: Label = UIKit.body_medium_label(INSTRUCTION_TEXT, 13, true, true)
	instruction.name = "InstructionLabel"
	instruction.add_theme_font_size_override("font_size", _fs(13, 13))
	instruction.add_theme_color_override("font_color", Color(0.30, 0.20, 0.10))
	instruction.add_theme_constant_override("outline_size", 0)
	instruction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(instruction)

	var status_box: VBoxContainer = VBoxContainer.new()
	status_box.name = "StatusBox"
	status_box.alignment = BoxContainer.ALIGNMENT_CENTER
	status_box.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	row.add_child(status_box)

	_question_label = UIKit.display_label(_question_counter_text(), 18, WOOD_DARK)
	_question_label.name = "QuestionCounter"
	_question_label.add_theme_font_size_override("font_size", _fs(18, 16))
	_question_label.add_theme_constant_override("outline_size", 0)
	status_box.add_child(_question_label)

	_score_label = UIKit.display_label(_score_text(), 18, GREEN)
	_score_label.name = "ScoreLabel"
	_score_label.add_theme_font_size_override("font_size", _fs(18, 16))
	_score_label.add_theme_constant_override("outline_size", 0)
	status_box.add_child(_score_label)

	var back: Button = _pill_button("BACK", false, Vector2(110.0, 44.0))
	back.name = "BackButton"
	back.pressed.connect(_on_back_pressed)
	status_box.add_child(back)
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
	var label: Label = UIKit.display_label("TARGET WORDS:", 14, Color(1.0, 0.95, 0.82))
	label.add_theme_font_size_override("font_size", _fs(14, 13))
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
		var chip_label: Label = UIKit.display_label(word.to_upper(), 18, WOOD_DARK)
		chip_label.add_theme_font_size_override("font_size", _fs(18, 16))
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
	panel.custom_minimum_size = Vector2(0.0, UIKit.px(360.0))
	var panel_style: StyleBoxFlat = WQStyles.card_soft()
	panel_style.bg_color = Color(0.98, 1.0, 0.96, 0.72)
	panel.add_theme_stylebox_override("panel", panel_style)

	var area: Control = Control.new()
	area.name = "PathArea"
	area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	area.custom_minimum_size = Vector2(0.0, UIKit.px(340.0))
	area.clip_contents = false
	panel.add_child(area)
	_path_area = area
	area.resized.connect(_layout_path_elements)

	var path_draw: PathDraw = PathDraw.new()
	path_draw.name = "PathDraw"
	UIKit.full_rect(path_draw)
	path_draw.stone_count = ITEMS.size()
	path_draw.completed_count = path_position
	area.add_child(path_draw)

	# Church at the end
	var church: TextureRect = TextureRect.new()
	church.name = "ChurchGoal"
	church.texture = ART_CHURCH
	church.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	church.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	church.mouse_filter = Control.MOUSE_FILTER_IGNORE
	church.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	church.offset_left = -UIKit.px(190.0)
	church.offset_right = -UIKit.px(10.0)
	church.offset_top = UIKit.px(20.0)
	church.offset_bottom = UIKit.px(210.0)
	area.add_child(church)

	var goal_label: Label = UIKit.display_label("CHURCH", 14, WOOD_DARK)
	goal_label.name = "ChurchLabel"
	goal_label.add_theme_font_size_override("font_size", _fs(14, 13))
	goal_label.add_theme_constant_override("outline_size", 0)
	goal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	goal_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	goal_label.offset_left = -UIKit.px(190.0)
	goal_label.offset_right = -UIKit.px(10.0)
	goal_label.offset_top = UIKit.px(210.0)
	goal_label.offset_bottom = UIKit.px(232.0)
	goal_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.add_child(goal_label)

	# Stepping stones
	_path_markers.clear()
	for i: int in ITEMS.size():
		var stone: PanelContainer = _create_path_stone(i)
		area.add_child(stone)
		_path_markers.append(stone)

	# Character
	_character_container = _create_character()
	area.add_child(_character_container)
	_layout_path_elements()
	return panel


func _path_stone_positions() -> Array[Vector2]:
	# 10 clearly separated stepping stones along a garden path toward the church.
	return [
		Vector2(0.08, 0.76),
		Vector2(0.16, 0.68),
		Vector2(0.24, 0.73),
		Vector2(0.32, 0.64),
		Vector2(0.40, 0.69),
		Vector2(0.48, 0.60),
		Vector2(0.56, 0.64),
		Vector2(0.64, 0.55),
		Vector2(0.72, 0.50),
		Vector2(0.80, 0.42),
	]


func _create_path_stone(index: int) -> PanelContainer:
	var stone: PanelContainer = PanelContainer.new()
	stone.name = "PathStone_%d" % (index + 1)
	stone.custom_minimum_size = Vector2(UIKit.px(68.0), UIKit.px(52.0))
	stone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var done: bool = index < path_position
	var current: bool = index == path_position and not completed
	var final_stone: bool = index == ITEMS.size() - 1
	var box: StyleBoxFlat = StyleBoxFlat.new()
	if done:
		box.bg_color = Color(0.56, 0.78, 0.44)
		box.border_color = Color(0.24, 0.46, 0.20)
	elif current:
		box.bg_color = Color(1.0, 0.95, 0.72)
		box.border_color = Color(0.92, 0.68, 0.18)
	else:
		box.bg_color = Color(0.86, 0.83, 0.78)
		box.border_color = Color(0.58, 0.54, 0.48)
	if final_stone and not done:
		box.border_color = Color(0.72, 0.58, 0.32)
	box.set_border_width_all(3 if current else 2)
	box.corner_radius_top_left = 26
	box.corner_radius_top_right = 30
	box.corner_radius_bottom_left = 22
	box.corner_radius_bottom_right = 24
	box.shadow_color = Color(0.18, 0.14, 0.08, 0.22)
	box.shadow_size = 4 if current else 3
	box.shadow_offset = Vector2(0, 3)
	box.content_margin_left = 4.0
	box.content_margin_right = 4.0
	stone.add_theme_stylebox_override("panel", box)
	var lbl: Label = UIKit.display_label(str(index + 1), 16, CREAM if done else WOOD_DARK)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", _fs(16, 15))
	lbl.add_theme_constant_override("outline_size", 1)
	lbl.add_theme_color_override("font_outline_color", Color(0.18, 0.12, 0.06, 0.35))
	stone.add_child(lbl)
	stone.set_meta("stone_index", index)
	return stone


func _create_character() -> SubViewportContainer:
	var container: SubViewportContainer = SubViewportContainer.new()
	container.name = "CharacterMarker"
	container.custom_minimum_size = Vector2(UIKit.px(110.0), UIKit.px(140.0))
	container.size = container.custom_minimum_size
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var viewport: SubViewport = SubViewport.new()
	viewport.name = "CharacterViewport"
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.size = Vector2i(220, 280)
	container.add_child(viewport)
	_character_viewport = viewport

	var ambient: Environment = Environment.new()
	ambient.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambient.ambient_light_color = Color(0.74, 0.81, 0.90)
	ambient.ambient_light_energy = 0.55
	ambient.background_mode = Environment.BG_COLOR
	ambient.background_color = Color(0.0, 0.0, 0.0, 0.0)
	var world_environment: WorldEnvironment = WorldEnvironment.new()
	world_environment.environment = ambient
	viewport.add_child(world_environment)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, -38.0, 0.0)
	sun.light_energy = 0.78
	sun.light_color = Color(1.0, 0.97, 0.9)
	sun.shadow_enabled = false
	viewport.add_child(sun)

	var fill: DirectionalLight3D = DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20.0, 140.0, 0.0)
	fill.light_energy = 0.28
	fill.light_color = Color(0.90, 0.94, 1.0)
	fill.shadow_enabled = false
	viewport.add_child(fill)

	var camera: Camera3D = Camera3D.new()
	camera.name = "CharacterCamera"
	camera.fov = 42.0
	# Slight front-right camera gives a natural three-quarter view of a character facing
	# the travel direction (toward the church on the right).
	camera.position = Vector3(0.55, 1.0, 2.95)
	camera.look_at(Vector3(0.0, 0.78, 0.0), Vector3.UP)
	camera.current = true
	viewport.add_child(camera)

	var avatar: Player3D = Player3D.new()
	VillageWorld.configure_avatar(avatar, GameState.character_id)
	avatar.control_enabled = false
	avatar.face_movement = false
	avatar.simulate_physics = false
	avatar.analyze_gait = false
	viewport.add_child(avatar)
	avatar.position = Vector3.ZERO
	# Default: face toward the church (rightward travel) with a toward-camera component
	# so the learner sees a three-quarter front view, not the back.
	_character_avatar = avatar
	_set_character_facing_target(Vector2(1.0, -0.2))

	_size_character_viewport(container)
	return container


func _size_character_viewport(container: SubViewportContainer) -> void:
	if container == null or _character_viewport == null:
		return
	var w: float = maxf(UIKit.px(96.0), container.custom_minimum_size.x)
	var h: float = maxf(UIKit.px(124.0), container.custom_minimum_size.y)
	# Compact on small viewports.
	var view: Vector2 = _layout_size()
	if view.y <= 680.0:
		w = maxf(UIKit.px(82.0), w * 0.88)
		h = maxf(UIKit.px(108.0), h * 0.88)
	container.custom_minimum_size = Vector2(w, h)
	container.size = Vector2(w, h)
	var px_w: int = clampi(int(round(w * 2.0)), 128, 320)
	var px_h: int = clampi(int(round(h * 2.0)), 160, 384)
	_character_viewport.size = Vector2i(px_w, px_h)


func _layout_path_elements() -> void:
	if _path_area == null or not is_instance_valid(_path_area):
		return
	var area_size: Vector2 = _path_area_size()
	var positions: Array[Vector2] = _path_stone_positions()
	for i: int in _path_markers.size():
		var stone: Control = _path_markers[i]
		if stone == null or not is_instance_valid(stone):
			continue
		var p: Vector2 = positions[i] if i < positions.size() else Vector2(0.1 + 0.08 * i, 0.7)
		var pos: Vector2 = Vector2(p.x * area_size.x, p.y * area_size.y)
		stone.position = pos - stone.custom_minimum_size * 0.5
	if _character_container != null and is_instance_valid(_character_container):
		_size_character_viewport(_character_container)
	_position_character_at(path_position, false)


func _path_area_size() -> Vector2:
	var area_size: Vector2 = Vector2(420.0, 340.0)
	if _path_area != null and is_instance_valid(_path_area):
		area_size = _path_area.size
		if area_size.x <= 10.0:
			area_size.x = maxf(_layout_size().x * 0.55, 420.0)
		if area_size.y <= 10.0:
			area_size.y = maxf(_path_area.custom_minimum_size.y, 340.0)
	return area_size


func _character_container_size() -> Vector2:
	if _character_container != null and is_instance_valid(_character_container):
		var s: Vector2 = _character_container.custom_minimum_size
		if s.x > 1.0 and s.y > 1.0:
			return s
	return Vector2(UIKit.px(110.0), UIKit.px(140.0))


func _character_position_for(progress: int) -> Vector2:
	var area_size: Vector2 = _path_area_size()
	var positions: Array[Vector2] = _path_stone_positions()
	var csize: Vector2 = _character_container_size()
	# Anchor: bottom-center of container sits slightly above the stone/path point so feet touch.
	var foot_lift: float = UIKit.px(8.0)
	var start_anchor: Vector2 = Vector2(0.05 * area_size.x, 0.74 * area_size.y)
	if progress <= 0:
		return start_anchor - Vector2(csize.x * 0.5, csize.y - foot_lift)
	if progress >= ITEMS.size():
		# Final arrival at church entrance.
		var arrival_anchor: Vector2 = Vector2(area_size.x * 0.80, area_size.y * 0.46)
		return arrival_anchor - Vector2(csize.x * 0.5, csize.y - foot_lift)
	var idx: int = clampi(progress - 1, 0, positions.size() - 1)
	var p: Vector2 = positions[idx]
	var stone_anchor: Vector2 = Vector2(p.x * area_size.x, p.y * area_size.y) + Vector2(0.0, UIKit.px(8.0))
	return stone_anchor - Vector2(csize.x * 0.5, csize.y - foot_lift)


func _set_character_facing_target(screen_dir: Vector2) -> void:
	if _character_avatar == null or not is_instance_valid(_character_avatar):
		return
	var dx: float = screen_dir.x
	if absf(dx) < 0.001:
		dx = 1.0
	# Model front is +Z at rotation.y=0 (Player3D uses atan2(wish.x, wish.z)).
	# Keep a toward-camera Z component so the learner sees a three-quarter front view
	# while the character faces the travel direction (rightward toward the church).
	var toward_camera: float = 0.72
	var target_yaw: float = atan2(dx, toward_camera)
	_character_avatar.rotation.y = target_yaw


func _face_character_toward_progress(progress: int) -> void:
	if _character_container == null or not is_instance_valid(_character_container):
		return
	var from: Vector2 = _character_position_for(progress)
	var to_progress: int = mini(progress + 1, ITEMS.size())
	var to: Vector2 = _character_position_for(to_progress)
	var dir: Vector2 = to - from
	if dir.length() < 0.001:
		dir = Vector2(1.0, -0.2)
	_set_character_facing_target(dir)


func _position_character_at(progress: int, animate: bool) -> void:
	if _character_container == null or not is_instance_valid(_character_container):
		return
	var target: Vector2 = _character_position_for(progress)
	if not animate or not is_inside_tree():
		_character_container.position = target
		character_moving = false
		_face_character_toward_progress(progress)
		if _character_avatar != null and is_instance_valid(_character_avatar):
			_character_avatar.play_idle()
		return
	var current_pos: Vector2 = _character_container.position
	var move_dir: Vector2 = target - current_pos
	if move_dir.length() > 0.001:
		_set_character_facing_target(move_dir)
	character_moving = true
	if _character_avatar != null and is_instance_valid(_character_avatar):
		_character_avatar.play_walk()
	var tween: Tween = create_tween()
	tween.tween_property(_character_container, "position", target, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.finished.connect(func() -> void:
		character_moving = false
		if _character_avatar != null and is_instance_valid(_character_avatar):
			_character_avatar.play_idle()
		_face_character_toward_progress(progress)
		if _pending_advance and not completed:
			_pending_advance = false
			_after_movement())

func _build_question_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "QuestionPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var style: StyleBoxFlat = WQStyles.instruction()
	style.set_border_width_all(maxi(2, int(round(UIKit.px(2.0)))))
	style.border_color = Color(0.84, 0.60, 0.28)
	panel.add_theme_stylebox_override("panel", style)

	var col: VBoxContainer = VBoxContainer.new()
	col.name = "QuestionColumn"
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	panel.add_child(col)

	var prompt: Label = UIKit.display_label(_prompt_text(), 22, WOOD_DARK)
	prompt.name = "PromptLabel"
	prompt.add_theme_font_size_override("font_size", _fs(22, 20))
	prompt.add_theme_constant_override("outline_size", 0)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(prompt)

	var controls: HBoxContainer = HBoxContainer.new()
	controls.name = "AudioControls"
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	controls.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	col.add_child(controls)

	_listen_button = _pill_button("LISTEN", true, Vector2(140.0, 52.0))
	_listen_button.name = "ListenButton"
	_listen_button.icon = ArtLibrary.UI_ACTIVITY_SOUND
	_listen_button.add_theme_constant_override("icon_max_width", int(round(UIKit.px(20.0))))
	_listen_button.pressed.connect(_on_listen_pressed)
	controls.add_child(_listen_button)

	_replay_button = _pill_button("REPLAY", false, Vector2(140.0, 52.0))
	_replay_button.name = "ReplayButton"
	_replay_button.pressed.connect(_on_replay_pressed)
	controls.add_child(_replay_button)

	_status_label = UIKit.body_medium_label("", 14, true, true)
	_status_label.name = "AudioStatus"
	_status_label.add_theme_font_size_override("font_size", _fs(14, 14))
	_status_label.add_theme_color_override("font_color", Color(0.42, 0.30, 0.14))
	_status_label.add_theme_constant_override("outline_size", 0)
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_status_label)

	var choices_label: Label = UIKit.body_medium_label("Choose the word you heard:", 15, true)
	choices_label.name = "ChoicesLabel"
	choices_label.add_theme_font_size_override("font_size", _fs(15, 15))
	choices_label.add_theme_color_override("font_color", WOOD_DARK)
	choices_label.add_theme_constant_override("outline_size", 0)
	choices_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(choices_label)

	var choice_row: HBoxContainer = HBoxContainer.new()
	choice_row.name = "ChoiceRow"
	choice_row.alignment = BoxContainer.ALIGNMENT_CENTER
	choice_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choice_row.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))
	col.add_child(choice_row)

	_choice_buttons.clear()
	var item: Dictionary = _current_item()
	var choices: Array = item.get("choices", []) as Array
	for i: int in choices.size():
		var word: String = str(choices[i])
		var btn: Button = _stone_choice_button(word, i)
		btn.pressed.connect(_on_choice_pressed.bind(word, btn))
		choice_row.add_child(btn)
		_choice_buttons.append(btn)

	var feedback_panel: PanelContainer = PanelContainer.new()
	feedback_panel.name = "FeedbackPanel"
	feedback_panel.custom_minimum_size = Vector2(0.0, UIKit.px(52.0))
	feedback_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	col.add_child(feedback_panel)
	_feedback_label = UIKit.body_medium_label("", 16, true, true)
	_feedback_label.name = "FeedbackLabel"
	_feedback_label.add_theme_font_size_override("font_size", _fs(16, 16))
	_feedback_label.add_theme_constant_override("outline_size", 0)
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback_panel.add_child(_feedback_label)

	var action_row: HBoxContainer = HBoxContainer.new()
	action_row.name = "ActionRow"
	action_row.alignment = BoxContainer.ALIGNMENT_CENTER
	action_row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	col.add_child(action_row)

	_next_button = _pill_button("NEXT", true, Vector2(140.0, 48.0))
	_next_button.name = "NextButton"
	_next_button.visible = false
	_next_button.pressed.connect(_on_next_pressed)
	action_row.add_child(_next_button)

	return panel


func _stone_choice_button(word: String, index: int) -> Button:
	var btn: Button = Button.new()
	btn.name = "Choice_%s_%d" % [word, index]
	btn.text = word
	btn.focus_mode = Control.FOCUS_NONE
	btn.clip_text = false
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.custom_minimum_size = Vector2(maxf(UIKit.px(136.0), 88.0), maxf(UIKit.px(72.0), 88.0))
	btn.add_theme_font_override("font", UIKit.font_display_face())
	btn.add_theme_font_size_override("font_size", _fs(28, 24))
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
	last_audio_ok = WordTrailAudio.speak_word(word)
	if announce and _status_label != null and is_instance_valid(_status_label):
		_status_label.text = ("Listen: %s" % word) if last_audio_ok else "No voice available - read the word aloud: %s" % word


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


func _update_path_markers() -> void:
	if _path_area == null or not is_instance_valid(_path_area):
		return
	for i: int in _path_markers.size():
		var stone: Control = _path_markers[i]
		if stone == null or not is_instance_valid(stone):
			continue
		var done: bool = i < path_position
		var current: bool = i == path_position and not completed
		var final_stone: bool = i == ITEMS.size() - 1
		var panel: PanelContainer = stone as PanelContainer
		if panel == null:
			continue
		var box: StyleBoxFlat = StyleBoxFlat.new()
		if done:
			box.bg_color = Color(0.56, 0.78, 0.44)
			box.border_color = Color(0.24, 0.46, 0.20)
		elif current:
			box.bg_color = Color(1.0, 0.95, 0.72)
			box.border_color = Color(0.92, 0.68, 0.18)
		else:
			box.bg_color = Color(0.86, 0.83, 0.78)
			box.border_color = Color(0.58, 0.54, 0.48)
		if final_stone and not done:
			box.border_color = Color(0.72, 0.58, 0.32)
		box.set_border_width_all(3 if current else 2)
		box.corner_radius_top_left = 26
		box.corner_radius_top_right = 30
		box.corner_radius_bottom_left = 22
		box.corner_radius_bottom_right = 24
		box.shadow_color = Color(0.18, 0.14, 0.08, 0.22)
		box.shadow_size = 4 if current else 3
		box.shadow_offset = Vector2(0, 3)
		box.content_margin_left = 4.0
		box.content_margin_right = 4.0
		panel.add_theme_stylebox_override("panel", box)
		var lbl: Label = panel.get_child(0) as Label
		if lbl != null:
			lbl.add_theme_color_override("font_color", CREAM if done else WOOD_DARK)
	var draw: PathDraw = _path_area.find_child("PathDraw", true, false) as PathDraw
	if draw != null:
		draw.completed_count = path_position
		draw.queue_redraw()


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
	_rebuild()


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

	var heading: Label = UIKit.display_label("YOU REACHED THE CHURCH!", 28, GREEN)
	heading.name = "CompletionTitle"
	heading.add_theme_font_size_override("font_size", _fs(28, 24))
	heading.add_theme_constant_override("outline_size", 0)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(heading)

	var msg: Label = UIKit.body_medium_label(
		"Amazing! You completed the Church Word Path!", 17, true, true)
	msg.name = "CompletionMessage"
	msg.add_theme_font_size_override("font_size", _fs(17, 16))
	msg.add_theme_color_override("font_color", Color(0.24, 0.48, 0.24))
	msg.add_theme_constant_override("outline_size", 0)
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(msg)

	var score_lbl: Label = UIKit.display_label(
		"Score: %d / %d" % [score, ITEMS.size()], 22, WOOD_DARK)
	score_lbl.name = "CompletionScore"
	score_lbl.add_theme_font_size_override("font_size", _fs(22, 20))
	score_lbl.add_theme_constant_override("outline_size", 0)
	score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(score_lbl)

	var completed_lbl: Label = UIKit.body_medium_label(
		"Questions completed: %d / %d" % [ITEMS.size(), ITEMS.size()], 15, true)
	completed_lbl.name = "CompletionCompleted"
	completed_lbl.add_theme_font_size_override("font_size", _fs(15, 15))
	completed_lbl.add_theme_color_override("font_color", WOOD_DARK)
	completed_lbl.add_theme_constant_override("outline_size", 0)
	completed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(completed_lbl)

	var words_lbl: Label = UIKit.body_medium_label(
		"Target words practiced: THEY, WENT, TO, THE, WE", 15, true, true)
	words_lbl.name = "CompletionWords"
	words_lbl.add_theme_font_size_override("font_size", _fs(15, 14))
	words_lbl.add_theme_color_override("font_color", Color(0.36, 0.24, 0.10))
	words_lbl.add_theme_constant_override("outline_size", 0)
	words_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(words_lbl)

	var attempts_text: String = "Attempts: %d" % _total_attempts()
	var review_text: String = "Words to review: %s" % (", ".join(missed) if not missed.is_empty() else "none")
	var attempts_lbl: Label = UIKit.body_medium_label(
		"%s  |  %s" % [attempts_text, review_text], 14, true, true)
	attempts_lbl.name = "CompletionReview"
	attempts_lbl.add_theme_font_size_override("font_size", _fs(14, 13))
	attempts_lbl.add_theme_color_override("font_color", Color(0.42, 0.28, 0.12))
	attempts_lbl.add_theme_constant_override("outline_size", 0)
	attempts_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(attempts_lbl)

	var btn_row: HBoxContainer = HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))
	col.add_child(btn_row)

	var replay: Button = _pill_button("REPLAY ACTIVITY", true, Vector2(180.0, 52.0))
	replay.name = "ReplayActivityButton"
	replay.pressed.connect(_on_replay_activity_pressed)
	btn_row.add_child(replay)

	var back: Button = _pill_button("BACK TO CHURCH", false, Vector2(180.0, 52.0))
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
	node.custom_minimum_size = Vector2(maxf(UIKit.px(min_size.x), 88.0), maxf(UIKit.px(min_size.y), 44.0))
	node.add_theme_font_override("font", UIKit.font_display_face())
	node.add_theme_font_size_override("font_size", _fs(WQType.BUTTON - 1, WQType.BUTTON))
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


class PathDraw extends Control:
	var stone_count: int = 10
	var completed_count: int = 0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		if r.size.x <= 1.0 or r.size.y <= 1.0:
			return
		# Subtle garden path as secondary scenery; individual stones are the primary route.
		var points: PackedVector2Array = PackedVector2Array([
			Vector2(r.size.x * 0.01, r.size.y * 0.84),
			Vector2(r.size.x * 0.20, r.size.y * 0.77),
			Vector2(r.size.x * 0.40, r.size.y * 0.70),
			Vector2(r.size.x * 0.60, r.size.y * 0.62),
			Vector2(r.size.x * 0.78, r.size.y * 0.52),
			Vector2(r.size.x * 0.90, r.size.y * 0.44),
			Vector2(r.size.x * 0.92, r.size.y * 0.52),
			Vector2(r.size.x * 0.79, r.size.y * 0.60),
			Vector2(r.size.x * 0.60, r.size.y * 0.70),
			Vector2(r.size.x * 0.40, r.size.y * 0.78),
			Vector2(r.size.x * 0.20, r.size.y * 0.85),
			Vector2(r.size.x * 0.01, r.size.y * 0.92),
		])
		draw_colored_polygon(points, Color(0.90, 0.84, 0.72, 0.20))
