class_name GymWordHunt
extends Control
## GYM / Activity 2 - EXPLORE: Gym Word Hunt.
##
## The dedicated Gym EXPLORE screen, opened from the Gym hub's EXPLORE card. It
## presents the real production 3D Gymnasium behind a 2D word-hunt interface and
## runs the exact 20 listen-and-find items in `data/sessions/day_6_gymnasium.json`
## (step2), in the supplied order and with the supplied three choices:
##
##   * the target word is shown large and can be heard (platform TTS when no
##     recording exists) and replayed at any time;
##   * the learner taps one of the three word cards;
##   * a correct tap earns exactly one star and reveals NEXT; a wrong tap earns
##     nothing, locks only that card, and lets the learner try again on the same
##     word without ever revealing the answer;
##   * the activity finishes only after all 20 items have been answered
##     correctly, so the completion always reports 20 / 20 stars.
##
## The 3D presentation is the same production architecture Gym LEARN uses: a
## full-screen SubViewport with the real `GymnasiumInterior.build()` output, the
## established presentation camera and the learner's real `Player3D` rig as a
## guide. The gym is built with no collision body; it is scenery, not a level.
## EXPLORE adds only a handful of low-poly gym props (traffic cones, mats and
## word stands) inside its own SubViewport, so Gym LEARN is untouched.
##
## Progression follows the existing EXPLORE convention only:
##   GameState.record_word_trail_step("gymnasium", "step2", stars, 20, missed)
## It deliberately never calls record_attempt(), so finishing EXPLORE cannot
## award location stars or unlock anything. The stars on this screen are the
## activity's own counter, exactly like the other EXPLORE screens.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")
const WQStyles = preload("res://scripts/ui/word_quest_styles.gd")
const WQColors = preload("res://resources/ui/theme/WordQuestColors.gd")
const WordTrailAudio = preload("res://scripts/ui/word_trail_audio.gd")
const Session1Audio = preload("res://scripts/ui/session1_audio.gd")

const WORD_TRAIL_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"

const LOCATION_ID: String = "gymnasium"
const STEP_ID: String = "step2"
const TOTAL_ITEMS: int = 20
const SESSION_TEXT: String = "SESSION 5: GYM"
const STEP_TEXT: String = "STEP 2 – EXPLORE"
const TITLE_TEXT: String = "Gym Word Hunt"

## The five target words, in the curriculum's order.
const TARGET_WORDS: Array[String] = ["her", "she", "said", "thank", "you"]

## One identity colour per target word, matching the reference word cards.
const WORD_COLORS: Dictionary = {
	"her": Color(0.56, 0.82, 1.0),
	"she": Color(0.62, 0.90, 0.58),
	"said": Color(0.83, 0.70, 1.0),
	"thank": Color(1.0, 0.68, 0.80),
	"you": Color(1.0, 0.88, 0.44),
}
const CHOICE_EDGE: Color = Color(0.25, 0.15, 0.06)

## The six learner instructions, from the activity's instruction panel.
const INSTRUCTIONS: Array[String] = [
	"Listen carefully to the word spoken by the app.",
	"Look at the word cards around the gym.",
	"Tap the word that matches the spoken word.",
	"If your answer is correct, you will earn a star.",
	"If your answer is incorrect, review the choices and try again.",
	"Continue until you complete all 20 items.",
]

const INSTRUCTION_COLORS: Array[Color] = [
	Color(0.91, 0.35, 0.31),
	Color(0.28, 0.62, 0.90),
	Color(0.30, 0.68, 0.36),
	Color(0.95, 0.62, 0.18),
	Color(0.62, 0.40, 0.84),
	Color(0.90, 0.40, 0.62),
]

# --- 3D presentation (mirrors the approved Gym LEARN camera) ------------------
## Horizontal FOV: KEEP_WIDTH keeps the court's horizontal framing aspect-invariant.
const GYM_CAMERA_HFOV: float = 93.8
const GYM_CAMERA_BASE_PITCH_DEG: float = 12.0
## Width of the transparent left flank that reserves clear space for the 3D
## guide beside the instructions panel (the same layout idea Gym LEARN uses).
const GUIDE_FLANK_WIDTH: float = 130.0
const GUIDE_FEET_Y: float = 0.02
const GUIDE_DEPTH_Z: float = 3.20

# --- 3D word placards ---------------------------------------------------------
## Where the three answer placards stand on the court (left, centre, right),
## with varied depth and height so the hunt feels spread through the gym.
const PLACARD_POSITIONS: Array[Vector3] = [
	Vector3(-4.60, 0.0, -2.80),
	Vector3(-0.10, 0.0, 0.80),
	Vector3(4.20, 0.0, 0.10),
]
## Slight yaw variation keeps the three boards from looking like one flat row.
const PLACARD_YAW: Array[float] = [0.16, -0.05, -0.18]
const PLACARD_BOARD_SIZE: Vector3 = Vector3(1.90, 1.05, 0.14)
const PLACARD_HIT_SIZE: Vector3 = Vector3(2.20, 2.10, 0.80)
## Board centres: deliberately different heights so the hunt reads as depth.
const PLACARD_BOARD_HEIGHTS: Array[float] = [1.95, 2.25, 1.85]
## Dedicated physics layer for the placard Area3D hit boxes.
const PLACARD_LAYER: int = 2

## Set by a test harness so navigation can be exercised without leaving the tree.
static var suppress_navigation: bool = false

# --- public, test-facing state ------------------------------------------------
var items: Array[Dictionary] = []
var step_data: Dictionary = {}
var item_index: int = 0
## True only once the current item has been answered correctly (NEXT is allowed).
var answered: bool = false
var completed: bool = false
var completion_recorded: bool = false
## One star per correctly completed item; the activity's own counter.
var stars: int = 0
var incorrect: int = 0
## Unique target words that needed a retry, in first-missed order.
var missed: Array[String] = []
var missed_items: Array[int] = []
var selected_word: String = ""
var last_correct: bool = false
var submission_count: int = 0
var last_audio_request: String = ""
var last_audio_ok: bool = false
var speaker_press_count: int = 0
var choice_press_count: int = 0
var next_press_count: int = 0
var home_press_count: int = 0
var replay_press_count: int = 0
var attempts_by_item: Dictionary = {}
var awarded_items: Dictionary = {}
var layout_metrics: Dictionary = {}

# --- private state ------------------------------------------------------------
var _gym_backdrop_root: Control = null
var _gym_container: SubViewportContainer = null
var _gym_viewport: SubViewport = null
var _gym_camera: Camera3D = null
var _guide_avatar: Player3D = null
var _guide_light: OmniLight3D = null

var _score_label: Label = null
var _star_plaque: Control = null
var _progress_bar: ProgressBar = null
var _item_label: Label = null
var _target_label: Label = null
var _speaker_button: Button = null
var _feedback_label: Label = null
var _audio_status: Label = null
var _next_button: Button = null
var _choice_words: Array[String] = []
var _placards_root: Node3D = null
var _placard_boards: Dictionary = {}
var _placard_materials: Dictionary = {}
var _placard_labels: Dictionary = {}
var _placard_areas: Dictionary = {}
var _placard_disabled: Dictionary = {}
var _hovered_word: String = ""
var _input_area: Control = null
var _placard_hint: Label = null
var _speaker_tween: Tween = null
var _fx_layer: Control = null
## The item whose target has already been spoken automatically, so a resize
## rebuild never makes the app talk over itself.
var _spoken_for_key: String = ""


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	items = _load_items()
	_build_gym_backdrop()
	_rebuild()
	if not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)


func _exit_tree() -> void:
	WordTrailAudio.stop()


func _on_viewport_resized() -> void:
	_rebuild()


# -----------------------------------------------------------------------------
# Data
# -----------------------------------------------------------------------------

## Reads the exact Gym EXPLORE sequence from the session JSON. Validates that
## every item is a listen_choice with three distinct choices, that the spoken
## word is among them, and that the five target words are the only ones used.
func _load_items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not WordTrailContent.has_content(LOCATION_ID):
		return out
	var content: WordTrailContent = WordTrailContent.load_content(LOCATION_ID)
	if content == null or not content.loaded:
		return out
	step_data = content.step(STEP_ID)
	var used_words: Dictionary = {}
	for item: Dictionary in content.flat_items(STEP_ID):
		var kind: String = str(item.get("kind", "")).strip_edges()
		if kind != "listen_choice":
			continue
		var spoken: String = str(item.get("spoken", "")).strip_edges().to_lower()
		var raw_choices: Array = item.get("choices", []) as Array
		var choices: Array[String] = []
		for raw: Variant in raw_choices:
			choices.append(str(raw).strip_edges())
		var answer: String = str(item.get("answer", spoken)).strip_edges().to_lower()
		if spoken.is_empty() or choices.size() != 3:
			continue
		if not _choices_contain(choices, spoken):
			push_error("[GymWordHunt] Spoken word '%s' is not among its choices." % spoken)
		if answer != spoken:
			push_error("[GymWordHunt] Item answer '%s' disagrees with spoken '%s'." % [answer, spoken])
		used_words[spoken] = true
		out.append({
			"spoken": spoken,
			"choices": choices,
			"answer": spoken,
		})
	if out.size() != TOTAL_ITEMS:
		push_error("[GymWordHunt] Gym EXPLORE expected %d items, got %d." % [TOTAL_ITEMS, out.size()])
	for word: String in TARGET_WORDS:
		if not used_words.has(word):
			push_error("[GymWordHunt] Target word '%s' is missing from the activity." % word)
	return out


func _choices_contain(choices: Array, answer: String) -> bool:
	for choice: Variant in choices:
		if _norm(str(choice)) == _norm(answer):
			return true
	return false


func _norm(word: String) -> String:
	return word.strip_edges().to_lower()


func _current_item() -> Dictionary:
	if items.is_empty() or item_index < 0 or item_index >= items.size():
		return {}
	return items[item_index]


func _target_word() -> String:
	return str(_current_item().get("spoken", ""))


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
		return portrait if portrait > 0 else maxi(12, int(round(float(base) * 0.94)))
	if _compact():
		return maxi(12, int(round(float(base) * 0.92)))
	return base


# -----------------------------------------------------------------------------
# Page
# -----------------------------------------------------------------------------

func _clear() -> void:
	WordTrailAudio.stop()
	for child: Node in get_children():
		if child == _gym_backdrop_root:
			continue
		remove_child(child)
		child.queue_free()
	_score_label = null
	_star_plaque = null
	_progress_bar = null
	_item_label = null
	_target_label = null
	_speaker_button = null
	_feedback_label = null
	_audio_status = null
	_next_button = null
	_choice_words.clear()
	_input_area = null
	_placard_hint = null
	_speaker_tween = null
	_fx_layer = null


func _rebuild() -> void:
	if not is_inside_tree():
		return
	_clear()
	UIKit.begin(_layout_size())

	var page: MarginContainer = MarginContainer.new()
	page.name = "Page"
	UIKit.full_rect(page)
	var side: float = clampf(UIKit.safe_inset(_layout_size().x, true), UIKit.px(10.0), UIKit.px(24.0))
	var vert: float = clampf(UIKit.safe_inset(_layout_size().y, false), UIKit.px(4.0), UIKit.px(10.0))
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
	column.add_theme_constant_override("separation", int(round(UIKit.px(7.0))))
	scroll.add_child(column)

	column.add_child(_build_header())
	if items.is_empty():
		column.add_child(_build_missing())
	elif completed:
		column.add_child(_build_completion())
	else:
		column.add_child(_build_body())

	_fx_layer = Control.new()
	_fx_layer.name = "FxLayer"
	_fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(_fx_layer)
	add_child(_fx_layer)

	call_deferred("_capture_layout_metrics")
	call_deferred("_speak_target_if_needed")
	_refresh_placards()


# -----------------------------------------------------------------------------
# Header
# -----------------------------------------------------------------------------

func _build_header() -> Control:
	# Compact reference-style header: small home control, the yellow session
	# badge above the blue-rimmed step heading, and the star counter at the end.
	var board: HBoxContainer = HBoxContainer.new()
	board.name = "HeaderSign"
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))

	var home: Button = _pill_button("", false, Vector2(52.0, 52.0))
	home.name = "HomeButton"
	home.icon = ArtLibrary.UI_ICON_HOME
	home.add_theme_constant_override("icon_max_width", int(round(UIKit.px(24.0))))
	home.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	home.tooltip_text = "Back to the Gym activity selection"
	home.pressed.connect(_on_back_pressed)
	board.add_child(home)

	var stack: VBoxContainer = VBoxContainer.new()
	stack.name = "HeaderStack"
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	board.add_child(stack)

	var session: PanelContainer = PanelContainer.new()
	session.name = "SessionPlaque"
	session.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	session.add_theme_stylebox_override("panel", _plaque_box(
		Color(1.0, 0.86, 0.28), Color(0.72, 0.48, 0.05), 10))
	var session_label: Label = UIKit.display_label(SESSION_TEXT, 16, WQColors.WOOD_DARK)
	session_label.name = "SessionLabel"
	session_label.add_theme_font_size_override("font_size", _fs(16, 12, 13))
	session_label.add_theme_constant_override("outline_size", 0)
	session.add_child(session_label)
	stack.add_child(session)

	var title_panel: PanelContainer = PanelContainer.new()
	title_panel.name = "TitlePlaque"
	title_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title_box: StyleBoxFlat = _flat_box(Color(1.0, 1.0, 0.99), Color(0.16, 0.45, 0.85), 14)
	title_box.set_border_width_all(3)
	title_box.content_margin_left = UIKit.px(12.0)
	title_box.content_margin_right = UIKit.px(12.0)
	title_box.content_margin_top = UIKit.px(2.0)
	title_box.content_margin_bottom = UIKit.px(3.0)
	title_panel.add_theme_stylebox_override("panel", title_box)
	stack.add_child(title_panel)

	var title_column: VBoxContainer = VBoxContainer.new()
	title_column.add_theme_constant_override("separation", 0)
	title_panel.add_child(title_column)

	var step: Label = UIKit.display_label(STEP_TEXT, 30, Color(0.08, 0.36, 0.76))
	step.name = "StepLabel"
	step.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	step.add_theme_font_size_override("font_size", _fs(30, 20, 24))
	step.add_theme_constant_override("outline_size", 0)
	title_column.add_child(step)

	var title: Label = UIKit.body_medium_label(TITLE_TEXT, 16, true, false)
	title.name = "TitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", _fs(16, 12, 13))
	title.add_theme_color_override("font_color", Color(0.08, 0.36, 0.76))
	title.add_theme_constant_override("outline_size", 0)
	title_column.add_child(title)

	_star_plaque = PanelContainer.new()
	_star_plaque.name = "StarPlaque"
	(_star_plaque as PanelContainer).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	(_star_plaque as PanelContainer).add_theme_stylebox_override("panel", _plaque_box(
		Color(1.0, 0.86, 0.28), Color(0.72, 0.48, 0.05), 14))
	(_star_plaque as PanelContainer).tooltip_text = "Stars earned"
	var star_row: HBoxContainer = HBoxContainer.new()
	star_row.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	_star_plaque.add_child(star_row)
	var star_icon: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_STAR,
		Vector2(UIKit.px(30.0), UIKit.px(30.0)))
	star_icon.name = "ScoreStar"
	star_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	star_row.add_child(star_icon)
	_score_label = UIKit.display_label(_score_text(), 20, WQColors.WOOD_DARK)
	_score_label.name = "ScoreLabel"
	_score_label.add_theme_font_size_override("font_size", _fs(20, 15, 17))
	_score_label.add_theme_constant_override("outline_size", 0)
	star_row.add_child(_score_label)
	board.add_child(_star_plaque)
	return board


func _score_text() -> String:
	return "%d / %d" % [stars, TOTAL_ITEMS]


func _progress_text() -> String:
	if completed:
		return "Item %d of %d" % [TOTAL_ITEMS, TOTAL_ITEMS]
	return "Item %d of %d" % [clampi(item_index + 1, 1, TOTAL_ITEMS), TOTAL_ITEMS]


func _refresh_header() -> void:
	if _score_label != null and is_instance_valid(_score_label):
		_score_label.text = _score_text()


# -----------------------------------------------------------------------------
# Body
# -----------------------------------------------------------------------------

func _build_body() -> Control:
	var stack: Control = Control.new()
	stack.name = "BodyStack"
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.custom_minimum_size = Vector2(0.0, UIKit.px(_lv(420.0, 340.0, 380.0)))
	stack.mouse_filter = Control.MOUSE_FILTER_PASS

	# The 3D placard input surface sits underneath the layout: controls above it
	# still take their own clicks, while empty space falls through to the picker.
	stack.add_child(_build_placard_input_area())

	var row: BoxContainer = VBoxContainer.new() if _portrait() else HBoxContainer.new()
	row.name = "ActivityRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	UIKit.full_rect(row)
	stack.add_child(row)

	# Transparent flank that reserves clear screen space for the 3D guide, so
	# the character is never hidden behind the instructions panel.
	var flank: Control = Control.new()
	flank.name = "GuideFlank"
	flank.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flank.custom_minimum_size = Vector2(
		UIKit.px(_lv(GUIDE_FLANK_WIDTH, 0.0, 0.0)), 0.0)
	flank.size_flags_vertical = Control.SIZE_EXPAND_FILL
	flank.visible = not _portrait()
	row.add_child(flank)

	var left: VBoxContainer = VBoxContainer.new()
	left.name = "LeftColumn"
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if not _portrait():
		left.custom_minimum_size = Vector2(UIKit.px(_lv(250.0, 220.0, 0.0)), 0.0)
	left.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	left.add_child(_build_instructions_panel())
	var left_spacer: Control = Control.new()
	left_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(left_spacer)
	row.add_child(left)

	var main: VBoxContainer = VBoxContainer.new()
	main.name = "MainColumn"
	main.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", int(round(UIKit.px(7.0))))
	main.add_child(_build_prompt_card())
	main.add_child(_build_feedback_row())
	main.add_child(_build_footer())
	row.add_child(main)
	return stack


func _build_instructions_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "InstructionsPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.91), Color(0.27, 0.58, 0.30), 18)
	box.set_border_width_all(3)
	box.content_margin_left = UIKit.px(11.0)
	box.content_margin_right = UIKit.px(11.0)
	box.content_margin_top = UIKit.px(8.0)
	box.content_margin_bottom = UIKit.px(8.0)
	panel.add_theme_stylebox_override("panel", box)

	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	panel.add_child(column)

	var title_row: HBoxContainer = HBoxContainer.new()
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	title_row.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	column.add_child(title_row)
	var sprig_left: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_FOLIAGE,
		Vector2(UIKit.px(30.0), UIKit.px(16.0)))
	sprig_left.flip_h = true
	title_row.add_child(sprig_left)
	var title: Label = UIKit.display_label("Instructions:", 18, WQColors.GREEN_DEEP)
	title.name = "PanelInstructionsTitle"
	title.add_theme_font_size_override("font_size", _fs(18, 14, 15))
	title.add_theme_constant_override("outline_size", 0)
	title_row.add_child(title)
	title_row.add_child(ArtLibrary.sprite(ArtLibrary.UI_FOLIAGE,
		Vector2(UIKit.px(30.0), UIKit.px(16.0))))

	for index: int in INSTRUCTIONS.size():
		column.add_child(_instruction_row(index + 1, INSTRUCTIONS[index],
			INSTRUCTION_COLORS[index % INSTRUCTION_COLORS.size()], 12))
	return panel


func _instruction_row(number: int, text: String, colour: Color, base_size: int) -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "InstructionRow%d" % number
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))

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
	number_label.add_theme_font_size_override("font_size", _fs(13, 10, 11))
	number_label.add_theme_constant_override("outline_size", 0)
	badge.add_child(number_label)
	row.add_child(badge)

	var label: Label = UIKit.body_medium_label(text, base_size, true, true)
	label.name = "InstructionText%d" % number
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", _fs(base_size, 11, 12))
	label.add_theme_color_override("font_color", WQColors.INK)
	label.add_theme_constant_override("outline_size", 0)
	row.add_child(label)
	return row


func _build_prompt_card() -> Control:
	# Compact target panel: speaker, "Find the word:", the big word and REPLAY.
	var outer: PanelContainer = PanelContainer.new()
	outer.name = "PromptCard"
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var outer_box: StyleBoxFlat = _flat_box(
		Color(1.0, 0.98, 0.90), Color(0.62, 0.40, 0.08), 18)
	outer_box.set_border_width_all(3)
	outer_box.content_margin_left = UIKit.px(10.0)
	outer_box.content_margin_right = UIKit.px(10.0)
	outer_box.content_margin_top = UIKit.px(6.0)
	outer_box.content_margin_bottom = UIKit.px(6.0)
	outer.add_theme_stylebox_override("panel", outer_box)

	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	outer.add_child(row)

	_speaker_button = Button.new()
	_speaker_button.name = "SpeakerButton"
	_speaker_button.focus_mode = Control.FOCUS_NONE
	_speaker_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_speaker_button.icon = ArtLibrary.UI_ACTIVITY_SOUND
	_speaker_button.expand_icon = true
	var speaker_side: float = maxf(UIKit.px(_lv(80.0, 68.0, 72.0)), 88.0)
	_speaker_button.custom_minimum_size = Vector2(speaker_side, speaker_side)
	_speaker_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_speaker_button.tooltip_text = "Hear the word"
	_speaker_button.add_theme_constant_override("icon_max_width",
		int(round(UIKit.px(_lv(58.0, 48.0, 52.0)))))
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		_speaker_button.add_theme_stylebox_override(state, _speaker_box(state))
	_speaker_button.pressed.connect(_on_speaker_pressed)
	row.add_child(_speaker_button)

	var centre: VBoxContainer = VBoxContainer.new()
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centre.alignment = BoxContainer.ALIGNMENT_CENTER
	centre.add_theme_constant_override("separation", 0)
	row.add_child(centre)

	var prompt: Label = UIKit.display_label("Find the word:", 16, WQColors.WOOD_DARK)
	prompt.name = "PromptLabel"
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	prompt.add_theme_constant_override("outline_size", 0)
	centre.add_child(prompt)

	var word_frame: PanelContainer = PanelContainer.new()
	word_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var word_box: StyleBoxFlat = _flat_box(
		Color(1.0, 1.0, 0.97), Color(0.82, 0.56, 0.12), 12)
	word_box.set_border_width_all(2)
	word_box.content_margin_left = UIKit.px(10.0)
	word_box.content_margin_right = UIKit.px(10.0)
	word_box.content_margin_top = 0.0
	word_box.content_margin_bottom = UIKit.px(2.0)
	word_frame.add_theme_stylebox_override("panel", word_box)
	centre.add_child(word_frame)

	_target_label = UIKit.display_label(_target_word(), 46, WQColors.INK)
	_target_label.name = "TargetWordLabel"
	_target_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_target_label.add_theme_font_size_override("font_size", _fs(46, 34, 38))
	_target_label.add_theme_constant_override("outline_size", 0)
	word_frame.add_child(_target_label)

	var replay: Button = _pill_button("REPLAY", false, Vector2(110.0, 46.0))
	replay.name = "ReplayButton"
	replay.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	replay.add_theme_font_size_override("font_size", _fs(13, 10, 11))
	replay.tooltip_text = "Hear the word again"
	replay.pressed.connect(_on_replay_pressed)
	row.add_child(replay)
	return outer


## The transparent input surface over the 3D placards. It only occupies the
## main interaction region, so taps on the panels and buttons above behave as
## before while taps in the gym are ray-picked against the placard Area3D boxes.
func _build_placard_input_area() -> Control:
	_input_area = Control.new()
	_input_area.name = "PlacardInputArea"
	_input_area.mouse_filter = Control.MOUSE_FILTER_STOP
	UIKit.full_rect(_input_area)
	_input_area.gui_input.connect(_on_placard_input)
	_input_area.mouse_exited.connect(_clear_hover)
	_input_area.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	_placard_hint = UIKit.body_medium_label(
		"Tap a word card in the gym.", 16, true, true)
	_placard_hint.name = "PlacardHint"
	_placard_hint.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_placard_hint.offset_top = UIKit.px(4.0)
	_placard_hint.offset_bottom = UIKit.px(34.0)
	_placard_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_placard_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_placard_hint.add_theme_font_size_override("font_size", _fs(16, 12, 14))
	_placard_hint.add_theme_color_override("font_color", Color(1.0, 0.98, 0.90))
	_placard_hint.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	_placard_hint.add_theme_constant_override("outline_size", 4)
	_placard_hint.visible = not answered and not completed
	_input_area.add_child(_placard_hint)
	return _input_area


func _build_feedback_row() -> Control:
	_feedback_label = UIKit.body_medium_label("", 20, true, true)
	_feedback_label.name = "FeedbackLabel"
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_label.custom_minimum_size = Vector2(0.0, UIKit.px(32.0))
	_feedback_label.add_theme_font_size_override("font_size", _fs(20, 16, 17))
	_feedback_label.add_theme_constant_override("outline_size", 0)
	return _feedback_label


func _build_footer() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "Footer"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))

	var item_plaque: PanelContainer = PanelContainer.new()
	item_plaque.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	item_plaque.add_theme_stylebox_override("panel", _plaque_box(
		Color(1.0, 0.98, 0.90), Color(0.72, 0.50, 0.20), 12))
	_item_label = UIKit.display_label(_progress_text(), 16, WQColors.WOOD_DARK)
	_item_label.name = "ItemLabel"
	_item_label.add_theme_font_size_override("font_size", _fs(16, 12, 14))
	_item_label.add_theme_constant_override("outline_size", 0)
	item_plaque.add_child(_item_label)
	row.add_child(item_plaque)

	_progress_bar = ProgressBar.new()
	_progress_bar.name = "ProgressBar"
	_progress_bar.show_percentage = false
	_progress_bar.max_value = TOTAL_ITEMS
	_progress_bar.value = stars
	_progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress_bar.custom_minimum_size = Vector2(UIKit.px(150.0), UIKit.px(14.0))
	_progress_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var background: StyleBoxFlat = _flat_box(
		Color(0.93, 0.88, 0.74), Color(0.62, 0.40, 0.10, 0.55), 7)
	background.set_border_width_all(1)
	var fill: StyleBoxFlat = _flat_box(
		Color(0.38, 0.68, 0.30), Color(0.20, 0.45, 0.16), 7)
	_progress_bar.add_theme_stylebox_override("background", background)
	_progress_bar.add_theme_stylebox_override("fill", fill)
	row.add_child(_progress_bar)

	_audio_status = UIKit.body_medium_label("", 13, true, true)
	_audio_status.name = "AudioStatus"
	_audio_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_audio_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_audio_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_audio_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_audio_status.add_theme_font_size_override("font_size", _fs(13, 11, 12))
	_audio_status.add_theme_color_override("font_color", Color(1.0, 0.98, 0.90))
	_audio_status.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	_audio_status.add_theme_constant_override("outline_size", 2)
	row.add_child(_audio_status)

	_next_button = _pill_button("NEXT", true, Vector2(170.0, 66.0))
	_next_button.name = "NextButton"
	_next_button.add_theme_font_size_override("font_size", _fs(20, 16, 17))
	_next_button.visible = answered
	if answered and item_index >= TOTAL_ITEMS - 1:
		_next_button.text = "FINISH"
	_next_button.pressed.connect(_on_next_pressed)
	row.add_child(_next_button)
	return row


# -----------------------------------------------------------------------------
# Answering
# -----------------------------------------------------------------------------

func _on_speaker_pressed() -> void:
	speaker_press_count += 1
	_speak_target()


func _on_replay_pressed() -> void:
	replay_press_count += 1
	_speak_target()


func _on_choice_pressed(word: String) -> void:
	if _placard_disabled.has(_norm(word)):
		return
	choice_press_count += 1
	if completed or answered or items.is_empty():
		return
	var item: Dictionary = _current_item()
	if item.is_empty():
		return
	var target: String = str(item.get("answer", ""))
	var correct: bool = _norm(word) == _norm(target)
	submission_count += 1
	selected_word = word
	last_correct = correct
	var attempt: int = int(attempts_by_item.get(item_index, 0)) + 1
	attempts_by_item[item_index] = attempt

	if correct:
		answered = true
		if not awarded_items.has(item_index):
			awarded_items[item_index] = true
			stars += 1
		_paint_all_choices()
		_refresh_header()
		if _progress_bar != null and is_instance_valid(_progress_bar):
			_progress_bar.value = stars
		if _item_label != null and is_instance_valid(_item_label):
			_item_label.text = _progress_text()
		_set_feedback("Great job! You earned a star!", true)
		_spawn_star_flight()
		Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
		if _next_button != null and is_instance_valid(_next_button):
			_next_button.visible = true
			_next_button.text = "FINISH" if item_index >= TOTAL_ITEMS - 1 else "NEXT"
		_speak_target()
	else:
		# A wrong tap never scores and never reveals the answer: only that card
		# locks, the same word stays on the board and the learner tries again.
		incorrect += 1
		if not missed_items.has(item_index):
			missed_items.append(item_index)
		var missed_word: String = _norm(target)
		if not missed_word.is_empty() and not missed.has(missed_word):
			missed.append(missed_word)
		Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
		_placard_disabled[_norm(word)] = true
		_set_hovered("")
		_paint_placard_state()
		_set_feedback("Try again! Listen carefully and pick another word.", false)


func _paint_all_choices() -> void:
	_paint_placard_state()
	if _placard_hint != null and is_instance_valid(_placard_hint):
		_placard_hint.visible = not answered


func _apply_locked_choices() -> void:
	_paint_all_choices()


func _on_next_pressed() -> void:
	if not answered or completed:
		return
	next_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if item_index >= TOTAL_ITEMS - 1:
		_finish()
		return
	item_index += 1
	answered = false
	selected_word = ""
	last_correct = false
	_spoken_for_key = ""
	_rebuild()


func _set_feedback(text: String, positive: bool) -> void:
	if _feedback_label == null or not is_instance_valid(_feedback_label):
		return
	_feedback_label.text = text
	_feedback_label.add_theme_color_override("font_color",
		Color(0.16, 0.48, 0.18) if positive else Color(0.72, 0.18, 0.16))


# -----------------------------------------------------------------------------
# Audio: target spoken on item load, speaker and REPLAY re-speak it.
# -----------------------------------------------------------------------------

func _speak_target_if_needed() -> void:
	if completed or items.is_empty():
		return
	var key: String = str(item_index)
	if _spoken_for_key == key:
		return
	_spoken_for_key = key
	_speak_target()


func _speak_target() -> void:
	var word: String = _target_word()
	if word.is_empty():
		return
	WordTrailAudio.stop()
	last_audio_request = word
	last_audio_ok = WordTrailAudio.speak_word(word)
	if _audio_status != null and is_instance_valid(_audio_status):
		if last_audio_ok:
			_audio_status.text = "Listen: %s" % word.to_upper()
		else:
			_audio_status.text = "Voice is not available here. Read the word aloud together!"
	_pulse_speaker()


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


# -----------------------------------------------------------------------------
# Completion
# -----------------------------------------------------------------------------

## Records the finished EXPLORE step through the canonical word-trail record.
## Step completion alone never calls record_attempt(), so it cannot award
## location stars, complete the Gym or unlock the next place.
func _finish() -> void:
	completed = true
	if not completion_recorded:
		completion_recorded = true
		GameState.record_word_trail_step(LOCATION_ID, STEP_ID, stars, TOTAL_ITEMS,
			missed.duplicate())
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

	var stars_row: HBoxContainer = HBoxContainer.new()
	stars_row.alignment = BoxContainer.ALIGNMENT_CENTER
	stars_row.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	column.add_child(stars_row)
	for index: int in 3:
		var star: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_STAR,
			Vector2(UIKit.px(54.0 - float(index) * 6.0), UIKit.px(54.0 - float(index) * 6.0)))
		stars_row.add_child(star)

	var activity: Label = UIKit.display_label(TITLE_TEXT, 20, WQColors.WOOD_DARK)
	activity.name = "CompletionActivityTitle"
	activity.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	activity.add_theme_font_size_override("font_size", _fs(20, 16, 17))
	activity.add_theme_constant_override("outline_size", 0)
	column.add_child(activity)

	var title: Label = UIKit.display_label("GYM WORD HUNT COMPLETE!", 38, WQColors.GREEN_DEEP)
	title.name = "CompletionTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", _fs(38, 27, 30))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)

	var score: Label = UIKit.display_label(
		"You earned %d / %d stars!" % [stars, TOTAL_ITEMS], 24, WQColors.WOOD_DARK)
	score.name = "CompletionScore"
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score.add_theme_font_size_override("font_size", _fs(24, 18, 20))
	score.add_theme_constant_override("outline_size", 0)
	column.add_child(score)

	var words_title: Label = UIKit.body_medium_label(
		"Target words practiced:", 14, true, true)
	words_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words_title.add_theme_font_size_override("font_size", _fs(14, 12, 13))
	words_title.add_theme_color_override("font_color", WQColors.INK_SOFT)
	words_title.add_theme_constant_override("outline_size", 0)
	column.add_child(words_title)

	var words_row: HBoxContainer = HBoxContainer.new()
	words_row.name = "CompletionWords"
	words_row.alignment = BoxContainer.ALIGNMENT_CENTER
	words_row.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	column.add_child(words_row)
	for word: String in TARGET_WORDS:
		words_row.add_child(_word_chip(word, "CompletionWord_%s" % word,
			WORD_COLORS.get(word, Color(1.0, 0.88, 0.44)), Color(0.45, 0.30, 0.08)))

	var message: Label = UIKit.body_medium_label(
		"Wonderful! You found all the words. Keep listening and reading every day!",
		17, true, true)
	message.name = "CompletionMessage"
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.add_theme_font_size_override("font_size", _fs(17, 14, 15))
	message.add_theme_color_override("font_color", WQColors.INK_SOFT)
	message.add_theme_constant_override("outline_size", 0)
	column.add_child(message)

	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.name = "CompletionButtons"
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	column.add_child(buttons)

	var again: Button = _pill_button("PRACTICE AGAIN", false, Vector2(210.0, 56.0))
	again.name = "PracticeAgainButton"
	again.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	again.pressed.connect(_on_practice_again_pressed)
	buttons.add_child(again)

	var back: Button = _pill_button("BACK TO GYM", true, Vector2(210.0, 56.0))
	back.name = "BackToGymButton"
	back.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	back.pressed.connect(_on_back_pressed)
	buttons.add_child(back)
	return centre


func _on_practice_again_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	item_index = 0
	answered = false
	completed = false
	completion_recorded = false
	stars = 0
	incorrect = 0
	missed.clear()
	missed_items.clear()
	selected_word = ""
	last_correct = false
	submission_count = 0
	attempts_by_item.clear()
	awarded_items.clear()
	_spoken_for_key = ""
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
		"The Gym Word Hunt could not be read. Please go back and try again.",
		16, true, true)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	body.add_theme_color_override("font_color", WQColors.INK_SOFT)
	body.add_theme_constant_override("outline_size", 0)
	column.add_child(body)

	var back: Button = _pill_button("BACK TO GYM", true, Vector2(200.0, 52.0))
	back.name = "BackToGymButton"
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
# 3D Gym backdrop (same production presentation as Gym LEARN)
# -----------------------------------------------------------------------------

func _build_gym_backdrop() -> void:
	_gym_backdrop_root = Control.new()
	_gym_backdrop_root.name = "Gym3DBackdrop"
	_gym_backdrop_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(_gym_backdrop_root)
	add_child(_gym_backdrop_root)

	_gym_container = SubViewportContainer.new()
	_gym_container.name = "GymBackdrop"
	_gym_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gym_container.stretch = true
	UIKit.full_rect(_gym_container)
	_gym_backdrop_root.add_child(_gym_container)

	_gym_viewport = SubViewport.new()
	_gym_viewport.name = "GymBackdropViewport"
	_gym_viewport.own_world_3d = true
	_gym_viewport.handle_input_locally = false
	_gym_viewport.transparent_bg = false
	_gym_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_gym_viewport.size = Vector2i(1280, 720)
	_gym_container.add_child(_gym_viewport)

	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.70, 0.88, 0.98)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.94, 0.84)
	env.ambient_light_energy = 0.95
	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.name = "GymWorldEnvironment"
	world_env.environment = env
	_gym_viewport.add_child(world_env)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.name = "GymSun"
	sun.rotation_degrees = Vector3(-58.0, -28.0, 0.0)
	sun.light_energy = 1.0
	sun.light_color = Color(1.0, 0.94, 0.78)
	sun.shadow_enabled = false
	_gym_viewport.add_child(sun)

	var fill: DirectionalLight3D = DirectionalLight3D.new()
	fill.name = "GymFill"
	fill.rotation_degrees = Vector3(-18.0, 140.0, 0.0)
	fill.light_energy = 0.22
	fill.light_color = Color(0.97, 0.90, 0.84)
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
	_clear_foreground_supports(gym_root)
	for node: Node in gym_root.find_children("*", "GeometryInstance3D", true, false):
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_add_gym_props(gym_root)

	_placards_root = Node3D.new()
	_placards_root.name = "PlacardsRoot"
	gym_root.add_child(_placards_root)

	# The village's real gym light, dimmed for presentation (no hotspot behind cards).
	var omni: OmniLight3D = OmniLight3D.new()
	omni.name = "GymInteriorLight"
	omni.position = Vector3(0.0, 3.5, 0.0)
	omni.light_color = Color(1.0, 0.76, 0.46)
	omni.light_energy = 7.5
	omni.omni_range = 18.0
	omni.shadow_enabled = false
	gym_root.add_child(omni)

	_gym_camera = Camera3D.new()
	_gym_camera.name = "GymCamera"
	_gym_camera.keep_aspect = Camera3D.KEEP_WIDTH
	_gym_camera.fov = GYM_CAMERA_HFOV
	_gym_camera.near = 0.2
	_gym_camera.far = 80.0
	_gym_camera.look_at_from_position(Vector3(-1.99, 3.80, 9.30),
		Vector3(-1.99, 1.82, 0.0), Vector3.UP)
	_gym_camera.current = true
	_gym_viewport.add_child(_gym_camera)

	_guide_avatar = _create_gym_avatar(gym_root, "GymGuideAvatar")
	_guide_light = _add_face_light(gym_root, "GymGuideFaceLight")

	var scrim: ColorRect = ColorRect.new()
	scrim.name = "GymScrim"
	scrim.color = Color(0.08, 0.12, 0.10, 0.08)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(scrim)
	_gym_backdrop_root.add_child(scrim)

	if not _gym_container.resized.is_connected(_sync_gym_backdrop):
		_gym_container.resized.connect(_sync_gym_backdrop)
	_apply_gym_avatar_visibility()


## The learner's real avatar as the gym guide: the same Player3D rig the
## village spawns, configured through VillageWorld.configure_avatar, with no
## gameplay simulation. Presentation only; the production model is untouched.
## The reference art for this activity shows the schoolgirl, so the EXPLORE
## guide is the girl rig specifically - an activity-local display character,
## not the learner's globally selected avatar (GameState is never changed).
func _create_gym_avatar(parent: Node3D, node_name: String) -> Player3D:
	var avatar: Player3D = Player3D.new()
	avatar.name = node_name
	VillageWorld.configure_avatar(avatar, "girl")
	avatar.control_enabled = false
	avatar.face_movement = false
	avatar.simulate_physics = false
	avatar.analyze_gait = false
	parent.add_child(avatar)
	avatar.position = Vector3(-4.70, GUIDE_FEET_Y, GUIDE_DEPTH_Z)
	avatar.rotation.y = 0.55
	_add_contact_shadow(avatar)
	if avatar.has_method("play_idle"):
		avatar.play_idle()
	var skeleton: Skeleton3D = ModelLibrary.find_node_of_class(avatar, "Skeleton3D") as Skeleton3D
	if skeleton != null:
		var pose: GuideArmPose = GuideArmPose.new()
		pose.name = "GuideArmPose"
		pose.skeleton = skeleton
		pose.target = Vector3(-0.10, 2.25, 0.80)
		avatar.add_child(pose)
	return avatar


func _add_contact_shadow(parent: Node3D) -> void:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = Color(0.12, 0.07, 0.03, 0.26)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = 0.42
	mesh.bottom_radius = 0.42
	mesh.height = 0.01
	mesh.radial_segments = 24
	mesh.rings = 1
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = "GuideContactShadow"
	instance.mesh = mesh
	instance.material_override = material
	instance.position = Vector3(0.0, 0.008, 0.0)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)


func _add_face_light(parent: Node3D, node_name: String) -> OmniLight3D:
	var light: OmniLight3D = OmniLight3D.new()
	light.name = node_name
	light.position = Vector3(-4.7, 2.6, 4.6)
	light.light_color = Color(1.0, 0.90, 0.72)
	light.light_energy = 0.70
	light.omni_range = 6.0
	light.shadow_enabled = false
	parent.add_child(light)
	return light


func _add_gym_slab(parent: Node3D, node_name: String, box_size: Vector3,
		pos: Vector3, colour: Color) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = box_size
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = WorldBuildingKit.flat_material(colour)
	instance.position = pos
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


## A few low-poly props layered on the production gym for the word hunt: the
## cones and mats from the reference, plus two blank word stands. Pure scenery
## with no collision, no shadows and shared materials, so the GL Compatibility
## cost stays small and Gym LEARN's own gym is unaffected.
func _add_gym_props(root: Node3D) -> void:
	var orange: Color = Color(0.94, 0.35, 0.12)
	var blue: Color = Color(0.16, 0.42, 0.85)
	var cone_positions: Array[Vector3] = [
		Vector3(-5.4, 0.0, -2.7), Vector3(-2.9, 0.0, -3.4), Vector3(2.9, 0.0, -3.4),
		Vector3(5.4, 0.0, -2.7), Vector3(-5.4, 0.0, 2.9), Vector3(-2.9, 0.0, 3.5),
		Vector3(2.9, 0.0, 3.5), Vector3(5.4, 0.0, 2.9),
	]
	for index: int in cone_positions.size():
		_add_traffic_cone(root, "TrafficCone%02d" % index, cone_positions[index],
			orange if index % 2 == 0 else blue)

	_add_gym_mat(root, "BlueMatLeft", Vector3(-5.6, 0.03, 1.45), Vector3(2.2, 0.05, 1.2))
	_add_gym_mat(root, "BlueMatRight", Vector3(5.6, 0.03, 1.45), Vector3(2.2, 0.05, 1.2))

	_add_word_stand(root, "WordStandLeft", Vector3(-3.6, 0.0, -1.2), WORD_COLORS["she"])
	_add_word_stand(root, "WordStandRight", Vector3(3.6, 0.0, -1.2), WORD_COLORS["you"])


func _add_traffic_cone(root: Node3D, node_name: String, pos: Vector3,
		colour: Color) -> void:
	var group: Node3D = Node3D.new()
	group.name = node_name
	group.position = pos
	root.add_child(group)
	# Wide stable base, tapered body, one white reflective band.
	_add_prop_box(group, "Base", Vector3(0.0, 0.025, 0.0), Vector3(0.40, 0.05, 0.40),
		Color(0.16, 0.16, 0.18))
	_add_prop_cylinder(group, "Body", Vector3(0.0, 0.24, 0.0), 0.045, 0.19, 0.44,
		colour, 14)
	_add_prop_cylinder(group, "Band", Vector3(0.0, 0.26, 0.0), 0.115, 0.145, 0.10,
		Color(0.97, 0.96, 0.92), 14)


func _add_gym_mat(root: Node3D, node_name: String, pos: Vector3,
		box_size: Vector3) -> void:
	_add_prop_box(root, node_name, pos, box_size, Color(0.20, 0.46, 0.85))


func _add_word_stand(root: Node3D, node_name: String, pos: Vector3,
		card_colour: Color) -> void:
	var group: Node3D = Node3D.new()
	group.name = node_name
	group.position = pos
	root.add_child(group)
	_add_prop_box(group, "Base", Vector3(0.0, 0.04, 0.0), Vector3(0.62, 0.08, 0.34),
		Color(0.52, 0.34, 0.16))
	_add_prop_box(group, "Post", Vector3(0.0, 0.32, 0.0), Vector3(0.07, 0.56, 0.07),
		Color(0.60, 0.40, 0.20))
	_add_prop_box(group, "Card", Vector3(0.0, 0.68, 0.0), Vector3(0.56, 0.36, 0.06),
		card_colour)


func _add_prop_box(root: Node3D, node_name: String, pos: Vector3,
		box_size: Vector3, colour: Color) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = box_size
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = WorldBuildingKit.flat_material(colour)
	instance.position = pos
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(instance)
	return instance


func _add_prop_cylinder(root: Node3D, node_name: String, pos: Vector3,
		top_radius: float, bottom_radius: float, height: float, colour: Color,
		segments: int = 12) -> MeshInstance3D:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = top_radius
	mesh.bottom_radius = bottom_radius
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 1
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = WorldBuildingKit.flat_material(colour)
	instance.position = pos
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(instance)
	return instance


func _gym_avatars_should_show() -> bool:
	return not completed and not _compact() and not _portrait()


func _apply_gym_avatar_visibility() -> void:
	var show: bool = _gym_avatars_should_show()
	if _guide_avatar != null and is_instance_valid(_guide_avatar):
		_guide_avatar.visible = show
	if _guide_light != null and is_instance_valid(_guide_light):
		_guide_light.visible = show


## Corrects camera X/pitch for the current aspect under KEEP_WIDTH, then
## re-grounds the guide under its screen fraction.
func _sync_gym_backdrop() -> void:
	if _gym_viewport == null or _gym_camera == null or _gym_container == null:
		return
	var csize: Vector2 = _gym_container.size
	if csize.x < 2.0 or csize.y < 2.0:
		return
	var aspect: float = csize.x / maxf(csize.y, 1.0)
	_gym_camera.position.x = -(128.0 / maxf(csize.x, 1.0)) * 19.88
	var tan_v: float = tan(deg_to_rad(GYM_CAMERA_HFOV) * 0.5) / maxf(aspect, 0.2)
	var theta_deg: float = rad_to_deg(atan(0.598 * tan_v))
	var pitch_deg: float = GYM_CAMERA_BASE_PITCH_DEG + (theta_deg - 19.79)
	_gym_camera.rotation = Vector3(deg_to_rad(-pitch_deg), 0.0, 0.0)
	_place_gym_avatar.call_deferred()


## Grounds the guide's feet point so it projects onto the chosen screen
## fraction at any aspect (the feet depth is X-independent under yaw 0).
func _place_gym_avatar() -> void:
	_apply_gym_avatar_visibility()
	if not _gym_avatars_should_show():
		return
	if _gym_container == null or _gym_camera == null or _guide_avatar == null:
		return
	var backdrop_rect: Rect2 = _gym_container.get_global_rect()
	if backdrop_rect.size.x < 2.0 or backdrop_rect.size.y < 2.0:
		return
	var tan_h: float = tan(deg_to_rad(GYM_CAMERA_HFOV) * 0.5)
	var pitch: float = -_gym_camera.rotation.x
	var dy: float = GUIDE_FEET_Y - _gym_camera.position.y
	var dz: float = GUIDE_DEPTH_Z - _gym_camera.position.z
	var depth: float = -(dy * sin(pitch) + dz * cos(pitch))
	if depth <= 0.1:
		return
	var flank: Control = find_child("GuideFlank", true, false) as Control
	if flank == null or not flank.visible or flank.get_global_rect().size.x < 2.0:
		return
	var fx: float = (flank.get_global_rect().get_center().x - backdrop_rect.position.x) \
		/ backdrop_rect.size.x
	_guide_avatar.position = Vector3(
		_gym_camera.position.x + (2.0 * fx - 1.0) * depth * tan_h,
		GUIDE_FEET_Y, GUIDE_DEPTH_Z)
	if _guide_light != null and is_instance_valid(_guide_light):
		_guide_light.position = _guide_avatar.position + Vector3(0.0, 2.4, 1.4)


## EXPLORE-only presentation clean-up: the entrance and near-side posts plus
## their beams sit between this camera and the court, hiding the guide and the
## floor. They are hidden on this screen's own GymnasiumInterior instance only;
## the shared builder and Gym LEARN's separate instance are untouched.
func _clear_foreground_supports(interior: Node3D) -> void:
	var supports: Node3D = interior.get_node_or_null("CourtSupports") as Node3D
	if supports == null:
		return
	for node_name: String in ["CourtPost02", "CourtPost03", "CourtPost08",
			"CourtPost09", "EntranceHeader", "HeaderBeam+5.7"]:
		var node: Node = supports.get_node_or_null(node_name)
		if node != null:
			node.visible = false


# -----------------------------------------------------------------------------
# 3D word placards: real gym objects with Area3D hit boxes, picked by a camera ray
# -----------------------------------------------------------------------------

## Rebuilds the three answer placards from the current item. Called on every page
## rebuild, so the boards always match the JSON-driven choices of this question.
func _refresh_placards() -> void:
	if _placards_root == null or not is_instance_valid(_placards_root):
		return
	for child: Node in _placards_root.get_children():
		_placards_root.remove_child(child)
		child.queue_free()
	_placard_boards.clear()
	_placard_materials.clear()
	_placard_labels.clear()
	_placard_areas.clear()
	_placard_disabled.clear()
	_hovered_word = ""
	_choice_words.clear()
	_placards_root.visible = not completed
	if completed:
		return
	var item: Dictionary = _current_item()
	if item.is_empty():
		return
	var choices: Array = item.get("choices", []) as Array
	for index: int in mini(choices.size(), PLACARD_POSITIONS.size()):
		var word: String = str(choices[index])
		_choice_words.append(word)
		_build_placard(word, index)
	if answered:
		_paint_all_choices()


## One placard: a colourful board with a darker frame, cream inset, big Label3D
## word, wooden stand, traffic-cone support and an Area3D hit box. All geometry
## is presentation-only low-poly primitives in the GL-Compatible style.
func _build_placard(word: String, index: int) -> void:
	var key: String = _norm(word)
	var fill: Color = WORD_COLORS.get(key, Color(1.0, 0.88, 0.44))
	var holder: Node3D = Node3D.new()
	holder.name = "Placard_%s" % key
	holder.position = PLACARD_POSITIONS[index]
	holder.rotation.y = PLACARD_YAW[index]
	if _compact():
		# Small screens scale the whole presentation down; enlarging the
		# placards keeps the real 3D hit boxes comfortably tappable.
		holder.scale = Vector3.ONE * 1.35
	_placards_root.add_child(holder)

	# Stand: wooden base and post, plus a small traffic cone for colour.
	var board_y: float = PLACARD_BOARD_HEIGHTS[index]
	var post_height: float = board_y - 0.55
	_add_prop_box(holder, "Base", Vector3(0.0, 0.05, 0.0),
		Vector3(0.95, 0.10, 0.62), Color(0.52, 0.34, 0.16))
	_add_prop_cylinder(holder, "Post", Vector3(0.0, post_height * 0.5, -0.02),
		0.055, 0.075, post_height, Color(0.62, 0.41, 0.20), 10)
	_add_traffic_cone(holder, "SupportCone", Vector3(0.58, 0.0, 0.30),
		Color(0.94, 0.35, 0.12) if index % 2 == 0 else Color(0.16, 0.42, 0.85))

	var board: Node3D = Node3D.new()
	board.name = "Board"
	board.position = Vector3(0.0, board_y, 0.0)
	holder.add_child(board)
	_placard_boards[key] = board

	# Face: one per-placard material so hover/verdict states can repaint it.
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = fill
	material.roughness = 0.9
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	_placard_materials[key] = material
	_placard_mesh(board, "Face", Vector3.ZERO, PLACARD_BOARD_SIZE, material)

	# Thick darker frame around the face.
	var border: Color = fill.darkened(0.38)
	var board_size: Vector3 = PLACARD_BOARD_SIZE
	_add_prop_box(board, "FrameTop", Vector3(0.0, board_size.y * 0.5, 0.02),
		Vector3(board_size.x + 0.12, 0.11, board_size.z + 0.06), border)
	_add_prop_box(board, "FrameBottom", Vector3(0.0, -board_size.y * 0.5, 0.02),
		Vector3(board_size.x + 0.12, 0.11, board_size.z + 0.06), border)
	_add_prop_box(board, "FrameLeft", Vector3(-board_size.x * 0.5, 0.0, 0.02),
		Vector3(0.11, board_size.y, board_size.z + 0.06), border)
	_add_prop_box(board, "FrameRight", Vector3(board_size.x * 0.5, 0.0, 0.02),
		Vector3(0.11, board_size.y, board_size.z + 0.06), border)

	# Cream inset carries the word.
	_add_prop_box(board, "Inset", Vector3(0.0, 0.0, 0.055),
		Vector3(board_size.x - 0.28, board_size.y - 0.22, 0.06),
		Color(1.0, 0.99, 0.94))

	var label: Label3D = Label3D.new()
	label.name = "WordLabel"
	label.text = word
	label.font = UIKit.font_display_face()
	label.font_size = 96
	label.pixel_size = 0.0052
	label.modulate = WQColors.INK
	label.outline_modulate = Color(1.0, 1.0, 1.0, 0.85)
	label.outline_size = 10
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.position = Vector3(0.0, 0.0, 0.10)
	label.width = 320.0
	board.add_child(label)
	_placard_labels[key] = label

	var area: Area3D = Area3D.new()
	area.name = "HitArea"
	area.collision_layer = PLACARD_LAYER
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = true
	area.set_meta("word", key)
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.name = "HitShape"
	var box: BoxShape3D = BoxShape3D.new()
	box.size = PLACARD_HIT_SIZE
	shape.shape = box
	area.add_child(shape)
	board.add_child(area)
	_placard_areas[key] = area


func _placard_mesh(parent: Node3D, node_name: String, pos: Vector3,
		size: Vector3, material: Material) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


# --- picking -----------------------------------------------------------------

## Maps a canvas-space point onto the 3D SubViewport and raycasts the placard
## hit layer. Returns the placard's word, or "" when the ray misses.
func _pick_placard_at(canvas_point: Vector2) -> String:
	if _gym_viewport == null or _gym_camera == null or _gym_container == null:
		return ""
	if _gym_container.size.x < 2.0 or _gym_container.size.y < 2.0:
		return ""
	var local: Vector2 = canvas_point - _gym_container.get_global_rect().position
	var vp_size: Vector2 = Vector2(_gym_viewport.size)
	if vp_size.x < 2.0 or vp_size.y < 2.0:
		return ""
	var point: Vector2 = Vector2(
		local.x / _gym_container.size.x * vp_size.x,
		local.y / _gym_container.size.y * vp_size.y)
	var origin: Vector3 = _gym_camera.project_ray_origin(point)
	var direction: Vector3 = _gym_camera.project_ray_normal(point)
	var world: World3D = _gym_camera.get_world_3d()
	if world == null:
		return ""
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		origin, origin + direction * 60.0, PLACARD_LAYER)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var hit: Dictionary = world.direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return ""
	var collider: Node = hit.get("collider") as Node
	if collider == null:
		return ""
	return str(collider.get_meta("word", ""))


## Projects a placard board centre back to canvas space (for the star flight).
func _placard_canvas_position(word: String) -> Vector2:
	var board: Node3D = _placard_boards.get(_norm(word)) as Node3D
	if board == null or _gym_camera == null or _gym_container == null or _gym_viewport == null:
		return Vector2.ZERO
	var unproject: Vector2 = _gym_camera.unproject_position(board.global_position)
	var vp_size: Vector2 = Vector2(_gym_viewport.size)
	var canvas: Vector2 = Vector2(
		unproject.x / maxf(vp_size.x, 1.0) * _gym_container.size.x,
		unproject.y / maxf(vp_size.y, 1.0) * _gym_container.size.y)
	return _gym_container.get_global_rect().position + canvas


func _on_placard_input(event: InputEvent) -> void:
	if completed:
		return
	if event is InputEventMouseMotion:
		_set_hovered(_pick_placard_at((event as InputEventMouseMotion).global_position))
	elif event is InputEventMouseButton:
		var mouse: InputEventMouseButton = event as InputEventMouseButton
		if mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
			var word: String = _pick_placard_at(mouse.global_position)
			if not word.is_empty():
				_input_area.accept_event()
				_on_choice_pressed(word)


func _set_hovered(word: String) -> void:
	var key: String = _norm(word)
	if _placard_disabled.has(key):
		key = ""
	if key == _hovered_word:
		return
	_hovered_word = key
	for entry: String in _choice_words:
		_paint_placard(entry)


func _clear_hover() -> void:
	_set_hovered("")


## Repaints one placard from the current gameplay state (normal, hover, wrong,
## correct or dimmed) without touching the scoring state machine.
func _paint_placard(word: String) -> void:
	var key: String = _norm(word)
	var material: StandardMaterial3D = _placard_materials.get(key) as StandardMaterial3D
	if material == null:
		return
	var fill: Color = WORD_COLORS.get(key, Color(1.0, 0.88, 0.44))
	var target: String = _norm(_target_word())
	var selected: String = _norm(selected_word)
	var colour: Color = fill
	if answered and key == target:
		colour = Color(0.42, 0.82, 0.36)
	elif key == selected and (_placard_disabled.has(key) or answered):
		colour = Color(0.98, 0.55, 0.50)
	elif _placard_disabled.has(key) or answered:
		colour = fill.darkened(0.42)
	elif key == _hovered_word:
		colour = fill.lightened(0.18)
	material.albedo_color = colour
	var board: Node3D = _placard_boards.get(key) as Node3D
	if board != null:
		var wanted: float = 1.06 if key == _hovered_word and not answered else 1.0
		board.scale = Vector3.ONE * wanted


func _paint_placard_state() -> void:
	for word: String in _choice_words:
		_paint_placard(word)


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
	box.content_margin_top = UIKit.px(10.0)
	box.content_margin_bottom = UIKit.px(10.0)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.26)
	box.shadow_size = 7
	box.shadow_offset = Vector2(0.0, 4.0)
	return box


func _board_inset_box() -> StyleBoxFlat:
	var box: StyleBoxFlat = _flat_box(
		Color(0.67, 0.45, 0.23), Color(0.35, 0.20, 0.08), 14)
	box.set_border_width_all(2)
	box.content_margin_left = UIKit.px(10.0)
	box.content_margin_right = UIKit.px(10.0)
	box.content_margin_top = UIKit.px(10.0)
	box.content_margin_bottom = UIKit.px(10.0)
	return box


## Round blue speaker control, matching the Gym LEARN speaker.
func _speaker_box(state: String) -> StyleBoxFlat:
	var fill: Color = Color(0.22, 0.52, 0.86)
	var edge: Color = Color(0.10, 0.30, 0.62)
	if state == "hover":
		fill = Color(0.28, 0.60, 0.94)
		edge = Color(0.12, 0.34, 0.68)
	elif state == "pressed" or state == "hover_pressed":
		fill = Color(0.16, 0.42, 0.74)
		edge = Color(0.08, 0.24, 0.52)
	elif state == "disabled":
		fill = Color(0.60, 0.68, 0.78)
		edge = Color(0.36, 0.42, 0.50)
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


func _word_chip(text: String, node_name: String, fill: Color, edge: Color) -> Control:
	var chip: PanelContainer = PanelContainer.new()
	chip.name = node_name
	var box: StyleBoxFlat = _flat_box(fill, edge, 10)
	box.set_border_width_all(2)
	box.content_margin_left = UIKit.px(10.0)
	box.content_margin_right = UIKit.px(10.0)
	box.content_margin_top = UIKit.px(3.0)
	box.content_margin_bottom = UIKit.px(4.0)
	chip.add_theme_stylebox_override("panel", box)
	var label: Label = UIKit.display_label(text, 16, WQColors.INK)
	label.name = node_name + "Label"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	label.add_theme_constant_override("outline_size", 0)
	chip.add_child(label)
	return chip


## Paints one choice card. Live states derive from its word fill; "correct",
## "wrong" and "plain" are the locked looks shown after an answer.
func _paint_choice(button: Button, fill: Color, kind: String) -> void:
	if button == null or not is_instance_valid(button):
		return
	var face: Color = fill
	var edge: Color = CHOICE_EDGE
	var width: int = 4
	match kind:
		"correct":
			face = Color(0.62, 0.88, 0.55)
			edge = Color(0.14, 0.45, 0.14)
			width = 6
		"wrong":
			face = Color(0.99, 0.70, 0.68)
			edge = Color(0.72, 0.20, 0.20)
			width = 6
		"plain":
			face = Color(0.90, 0.86, 0.76)
			edge = Color(0.42, 0.36, 0.28)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var state_face: Color = face
		var state_edge: Color = edge
		var state_width: int = width
		if kind == "normal":
			if state == "hover":
				state_face = face.lightened(0.06)
			elif state == "pressed" or state == "hover_pressed":
				state_face = face.darkened(0.10)
		var box: StyleBoxFlat = _flat_box(state_face, state_edge, 16)
		box.set_border_width_all(state_width)
		box.content_margin_left = UIKit.px(8.0)
		box.content_margin_right = UIKit.px(8.0)
		box.content_margin_top = UIKit.px(4.0)
		box.content_margin_bottom = UIKit.px(5.0)
		box.shadow_color = Color(0.10, 0.05, 0.02, 0.24)
		box.shadow_size = 4
		box.shadow_offset = Vector2(0.0, 3.0)
		button.add_theme_stylebox_override(state, box)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


# -----------------------------------------------------------------------------
# Star reward animation
# -----------------------------------------------------------------------------

## Flies one star from the answered card to the star counter. Purely visual:
## the star was already counted before this is called.
func _spawn_star_flight() -> void:
	if _fx_layer == null or _star_plaque == null or not is_instance_valid(_star_plaque):
		return
	var origin_in_canvas: Vector2 = _placard_canvas_position(selected_word)
	if origin_in_canvas == Vector2.ZERO:
		return
	var star: TextureRect = TextureRect.new()
	star.name = "StarFlight"
	star.texture = ArtLibrary.UI_STAR
	star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	star.custom_minimum_size = Vector2(UIKit.px(34.0), UIKit.px(34.0))
	star.size = Vector2(UIKit.px(34.0), UIKit.px(34.0))
	_fx_layer.add_child(star)
	var origin: Vector2 = origin_in_canvas - _fx_layer.get_global_position()
	var destination: Vector2 = _star_plaque.get_global_rect().get_center() - _fx_layer.get_global_position()
	star.position = origin - star.size * 0.5
	var tween: Tween = create_tween()
	tween.tween_property(star, "position", destination - star.size * 0.5, 0.42) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(star, "scale", Vector2(0.45, 0.45), 0.42)
	tween.tween_callback(star.queue_free)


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


## Holds a friendly pointing arm over the looping Idle animation. Idle keys the
## whole arm chain every frame, so this node runs after the AnimationPlayer
## (process_priority 1) and re-aims the girl's left arm at the word placards.
## It only reads the shared rig and writes bone poses; no model or clip changes.
class GuideArmPose extends Node:
	var skeleton: Skeleton3D = null
	var target: Vector3 = Vector3.ZERO
	var _arm: int = -1
	var _forearm: int = -1
	var _hand: int = -1

	func _ready() -> void:
		process_priority = 1
		if skeleton != null:
			_arm = skeleton.find_bone("LeftArm")
			_forearm = skeleton.find_bone("LeftForeArm")
			_hand = skeleton.find_bone("LeftHand")

	func _process(_delta: float) -> void:
		if skeleton == null or not is_instance_valid(skeleton):
			return
		if _arm < 0 or _forearm < 0:
			return
		_aim(_arm, _forearm)
		skeleton.force_update_all_bone_transforms()
		_aim(_forearm, _hand)

	## Rotates one bone so the segment toward `child` points at the target,
	## expressed as a local delta so it composes with the running Idle pose.
	func _aim(bone: int, child: int) -> void:
		var bone_global: Transform3D = skeleton.get_bone_global_pose(bone)
		var dir_now: Vector3 = (skeleton.get_bone_global_pose(child).origin
			- bone_global.origin).normalized()
		var dir_want: Vector3 = (target - bone_global.origin).normalized()
		if dir_now.is_zero_approx() or dir_want.is_zero_approx():
			return
		var world_delta: Quaternion = Quaternion(dir_now, dir_want)
		var local_delta: Quaternion = (bone_global.basis.inverse()
			* Basis(world_delta) * bone_global.basis).get_rotation_quaternion()
		var pose: Quaternion = skeleton.get_bone_pose_rotation(bone)
		skeleton.set_bone_pose_rotation(bone, (pose * local_delta).normalized())
