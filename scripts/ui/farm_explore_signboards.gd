class_name FarmExploreSignboards
extends Control
## FARM / Activity 2 - EXPLORE: The Helpful Farm Mission (signboards).
##
## The dedicated Farm EXPLORE screen, opened from the Farm hub's EXPLORE card. This is an
## audio-based high-frequency word recognition activity, not a picture game:
##
##   * the app speaks a target word (we / can / help / they / are);
##   * three printed words wait on wooden farm signboards, in the exact source order;
##   * the learner taps the signboard that matches the spoken word;
##   * the tapped word is then read aloud -- right or wrong -- and NEXT appears.
##
## Every item, choice and answer comes from `data/sessions/day_5_farm.json` (step2),
## loaded through WordTrailContent in presentation order. Nothing is randomized and no
## picture clue ever stands in for a printed word: the only way through is listening and
## reading.
##
## One tap answers one item. The signboards lock the moment an answer is submitted, so a
## question can never be scored twice, and an incorrect tap is never scored as correct --
## the correct signboard is painted green and the feedback names the word that was heard.
##
## Completion records through the existing convention only:
##   GameState.record_word_trail_step("farm", "step2", score, 20, missed)
## It deliberately never calls record_attempt(), so finishing EXPLORE cannot award stars,
## complete the Farm location or unlock anything else.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")
const WQStyles = preload("res://scripts/ui/word_quest_styles.gd")
const WQColors = preload("res://resources/ui/theme/WordQuestColors.gd")
const WordTrailAudio = preload("res://scripts/ui/word_trail_audio.gd")
const Session1Audio = preload("res://scripts/ui/session1_audio.gd")
const FARM_BACKDROP = preload("res://scripts/ui/components/farm_storybook_backdrop.gd")

const WORD_TRAIL_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"

const LOCATION_ID: String = "farm"
const STEP_ID: String = "step2"
const TOTAL_ITEMS: int = 20
const SESSION_TEXT: String = "SESSION 6: FARM"
const STEP_TEXT: String = "STEP 2 – EXPLORE"
const TITLE_TEXT: String = "The Helpful Farm Mission"

## The five learner instructions shown on the mission sign.
const INSTRUCTIONS: Array[String] = [
	"Listen carefully to the word spoken by the app.",
	"Look at the words on the signboards.",
	"Tap the word that matches what you hear.",
	"Read the selected word aloud.",
	"Complete all 20 items.",
]

const INSTRUCTION_COLORS: Array[Color] = [
	Color(0.91, 0.35, 0.31),
	Color(0.28, 0.62, 0.90),
	Color(0.30, 0.68, 0.36),
	Color(0.95, 0.62, 0.18),
	Color(0.62, 0.40, 0.84),
]

## Set by a test harness so navigation can be exercised without leaving the tree.
static var suppress_navigation: bool = false

var items: Array[Dictionary] = []
var started: bool = false
var item_index: int = 0
var answered: bool = false
var completed: bool = false
var completion_recorded: bool = false
var score: int = 0
var incorrect: int = 0
var missed: Array = []
var selected_word: String = ""
var last_correct: bool = false
var submission_count: int = 0
var last_audio_request: String = ""
var last_audio_ok: bool = false
var start_press_count: int = 0
var speaker_press_count: int = 0
var choice_press_count: int = 0
var next_press_count: int = 0
var home_press_count: int = 0
var layout_metrics: Dictionary = {}

var _progress_label: Label = null
var _progress_seeds: Control = null
var _score_label: Label = null
var _board_prompt: Label = null
var _speaker_button: Button = null
var _feedback_label: Label = null
var _audio_status: Label = null
var _next_button: Button = null
var _choice_buttons: Array[Button] = []
var _choice_words: Array[String] = []
var _speaker_tween: Tween = null
## The item whose target word has already been spoken automatically, so a viewport
## resize rebuild never makes the app talk over itself.
var _spoken_for_index: int = -1


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	items = _load_items()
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

## Reads the exact Farm EXPLORE sequence from the session JSON. Returns an empty list --
## and the screen shows an honest "mission not available" panel -- if the data is missing
## or unreadable, rather than inventing items. Choice order is preserved exactly.
func _load_items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not WordTrailContent.has_content(LOCATION_ID):
		return out
	var content: WordTrailContent = WordTrailContent.load_content(LOCATION_ID)
	if content == null or not content.loaded:
		return out
	for item: Dictionary in content.flat_items(STEP_ID):
		if str(item.get("kind", "")) != "listen_choice":
			continue
		var spoken: String = str(item.get("spoken", "")).strip_edges().to_lower()
		var answer: String = str(item.get("answer", "")).strip_edges().to_lower()
		var raw_choices: Array = item.get("choices", []) as Array
		var choices: Array[String] = []
		for raw: Variant in raw_choices:
			choices.append(str(raw).strip_edges().to_lower())
		if spoken.is_empty() or choices.size() != 3:
			continue
		if not answer.is_empty() and answer != spoken:
			push_error("[FarmExploreSignboards] Item answer '%s' disagrees with its spoken target '%s'." % [answer, spoken])
		out.append({
			"spoken": spoken,
			"choices": choices,
			"answer": spoken,
		})
	if out.size() != TOTAL_ITEMS:
		push_error("[FarmExploreSignboards] Farm EXPLORE expected %d items, got %d." % [TOTAL_ITEMS, out.size()])
	return out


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
		remove_child(child)
		child.queue_free()
	_progress_label = null
	_progress_seeds = null
	_score_label = null
	_board_prompt = null
	_speaker_button = null
	_feedback_label = null
	_audio_status = null
	_next_button = null
	_choice_buttons.clear()
	_choice_words.clear()
	_speaker_tween = null
	last_audio_request = ""


func _rebuild() -> void:
	if not is_inside_tree():
		return
	_clear()
	UIKit.begin(_layout_size())

	var backdrop: Control = FARM_BACKDROP.new() as Control
	backdrop.name = "FarmBackdrop"
	UIKit.full_rect(backdrop)
	add_child(backdrop)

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
	column.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	scroll.add_child(column)

	column.add_child(_build_header())
	if items.is_empty():
		column.add_child(_build_missing())
	elif completed:
		column.add_child(_build_completion())
	elif not started:
		column.add_child(_build_intro())
	else:
		column.add_child(_build_playing())
	call_deferred("_capture_layout_metrics")
	call_deferred("_speak_target_if_needed")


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
	wood.content_margin_top = UIKit.px(8.0)
	wood.content_margin_bottom = UIKit.px(8.0)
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
	_progress_seeds.call("set_progress", _answered_count(), maxi(items.size(), 1))
	progress_column.add_child(_progress_seeds)
	row.add_child(progress)

	var score_plaque: PanelContainer = PanelContainer.new()
	score_plaque.name = "ScorePlaque"
	score_plaque.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	score_plaque.add_theme_stylebox_override("panel", _plaque_box(
		Color(1.0, 0.97, 0.86), Color(0.82, 0.56, 0.12), 14))
	var score_row: HBoxContainer = HBoxContainer.new()
	score_row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	score_plaque.add_child(score_row)
	var score_star: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_STAR,
		Vector2(UIKit.px(28.0), UIKit.px(28.0)))
	score_star.name = "ScoreStar"
	score_star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	score_row.add_child(score_star)
	_score_label = UIKit.display_label("%d / %d" % [score, maxi(items.size(), 1)], 19, WQColors.WOOD_DARK)
	_score_label.name = "ScoreLabel"
	_score_label.add_theme_font_size_override("font_size", _fs(19, 15, 16))
	_score_label.add_theme_constant_override("outline_size", 0)
	score_row.add_child(_score_label)
	row.add_child(score_plaque)
	return board


func _answered_count() -> int:
	if completed:
		return maxi(items.size(), 1)
	if not started:
		return 0
	return clampi(item_index + (1 if answered else 0), 0, maxi(items.size(), 1))


func _progress_text() -> String:
	var total: int = maxi(items.size(), 1)
	if completed:
		return "%d / %d" % [total, total]
	if not started:
		return "0 / %d" % total
	return "%d / %d" % [clampi(item_index + 1, 1, total), total]


func _refresh_header() -> void:
	if _progress_label != null and is_instance_valid(_progress_label):
		_progress_label.text = _progress_text()
	if _progress_seeds != null and is_instance_valid(_progress_seeds):
		_progress_seeds.call("set_progress", _answered_count(), maxi(items.size(), 1))
	if _score_label != null and is_instance_valid(_score_label):
		_score_label.text = "%d / %d" % [score, maxi(items.size(), 1)]


# -----------------------------------------------------------------------------
# Introduction
# -----------------------------------------------------------------------------

func _build_intro() -> Control:
	var centre: CenterContainer = CenterContainer.new()
	centre.name = "IntroCentre"
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centre.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var panel: PanelContainer = PanelContainer.new()
	panel.name = "IntroPanel"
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
	column.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	panel.add_child(column)

	var session: Label = UIKit.display_label(SESSION_TEXT, 20, WQColors.GREEN_DEEP)
	session.name = "IntroSessionLabel"
	session.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	session.add_theme_font_size_override("font_size", _fs(20, 15, 16))
	session.add_theme_constant_override("outline_size", 0)
	column.add_child(session)

	var step: Label = UIKit.display_label(STEP_TEXT, 34, WQColors.GREEN_DEEP)
	step.name = "IntroStepLabel"
	step.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	step.add_theme_font_size_override("font_size", _fs(34, 24, 27))
	step.add_theme_constant_override("outline_size", 0)
	column.add_child(step)

	var title: Label = UIKit.display_label(TITLE_TEXT, 26, WQColors.WOOD_DARK)
	title.name = "IntroTitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", _fs(26, 19, 21))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)

	var rows: VBoxContainer = VBoxContainer.new()
	rows.name = "InstructionRows"
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	column.add_child(rows)
	for index: int in INSTRUCTIONS.size():
		rows.add_child(_instruction_row(index + 1, INSTRUCTIONS[index], INSTRUCTION_COLORS[index]))

	var start: Button = _pill_button("START", true, Vector2(210.0, 64.0))
	start.name = "StartButton"
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start.add_theme_font_size_override("font_size", _fs(24, 18, 20))
	start.tooltip_text = "Start The Helpful Farm Mission"
	start.pressed.connect(_on_start_pressed)
	column.add_child(start)
	return centre


func _instruction_row(number: int, text: String, colour: Color) -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "InstructionRow%d" % number
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))

	var badge: PanelContainer = PanelContainer.new()
	badge.name = "InstructionBadge%d" % number
	badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var side: float = maxf(UIKit.px(26.0), 24.0)
	badge.custom_minimum_size = Vector2(side, side)
	var badge_box: StyleBoxFlat = _flat_box(colour, colour.darkened(0.28), int(round(side * 0.5)))
	badge_box.set_border_width_all(2)
	badge_box.content_margin_left = 0.0
	badge_box.content_margin_right = 0.0
	badge_box.content_margin_top = 0.0
	badge_box.content_margin_bottom = 0.0
	badge.add_theme_stylebox_override("panel", badge_box)
	var number_label: Label = UIKit.display_label(str(number), 14, Color(1.0, 0.99, 0.94))
	number_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number_label.add_theme_font_size_override("font_size", _fs(14, 12, 12))
	number_label.add_theme_constant_override("outline_size", 0)
	badge.add_child(number_label)
	row.add_child(badge)

	var label: Label = UIKit.body_medium_label(text, 16, true, true)
	label.name = "InstructionText%d" % number
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	label.add_theme_color_override("font_color", WQColors.INK)
	label.add_theme_constant_override("outline_size", 0)
	row.add_child(label)
	return row


# -----------------------------------------------------------------------------
# Gameplay
# -----------------------------------------------------------------------------

func _build_playing() -> Control:
	var board: PanelContainer = PanelContainer.new()
	board.name = "ListeningBoard"
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.add_theme_stylebox_override("panel", _wood_box())

	var inset: PanelContainer = PanelContainer.new()
	inset.name = "BoardInset"
	inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inset.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inset.add_theme_stylebox_override("panel", _board_inset_box())
	board.add_child(inset)

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "BoardColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(9.0))))
	inset.add_child(column)

	column.add_child(_build_listen_row())
	column.add_child(_build_signboards_row())

	_feedback_label = UIKit.body_medium_label("", 20, true, true)
	_feedback_label.name = "FeedbackLabel"
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_label.custom_minimum_size = Vector2(0.0, UIKit.px(34.0))
	_feedback_label.add_theme_font_size_override("font_size", _fs(20, 16, 17))
	_feedback_label.add_theme_color_override("font_color", WQColors.WOOD_DARK)
	_feedback_label.add_theme_constant_override("outline_size", 0)
	column.add_child(_feedback_label)

	column.add_child(_build_footer())
	return board


func _build_listen_row() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "ListenRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))

	var plaque: PanelContainer = PanelContainer.new()
	plaque.name = "ListenPlaque"
	plaque.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plaque.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plaque.add_theme_stylebox_override("panel", _plaque_box(
		Color(1.0, 0.88, 0.44), Color(0.62, 0.40, 0.08), 12))
	var plaque_row: HBoxContainer = HBoxContainer.new()
	plaque_row.alignment = BoxContainer.ALIGNMENT_CENTER
	plaque_row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	plaque.add_child(plaque_row)
	var listen_icon: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_ACTIVITY_SOUND,
		Vector2(UIKit.px(26.0), UIKit.px(26.0)))
	listen_icon.name = "ListenIcon"
	listen_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plaque_row.add_child(listen_icon)
	_board_prompt = UIKit.display_label("Listen carefully. Tap the word you hear:", 20, WQColors.WOOD_DARK)
	_board_prompt.name = "BoardPrompt"
	_board_prompt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board_prompt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_board_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_board_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_board_prompt.add_theme_font_size_override("font_size", _fs(20, 16, 17))
	_board_prompt.add_theme_constant_override("outline_size", 0)
	plaque_row.add_child(_board_prompt)
	row.add_child(plaque)

	_speaker_button = Button.new()
	_speaker_button.name = "SpeakerButton"
	_speaker_button.focus_mode = Control.FOCUS_NONE
	_speaker_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_speaker_button.icon = ArtLibrary.UI_ACTIVITY_SOUND
	_speaker_button.expand_icon = true
	var speaker_side: float = maxf(UIKit.px(_lv(92.0, 74.0, 80.0)), 88.0)
	_speaker_button.custom_minimum_size = Vector2(speaker_side, speaker_side)
	_speaker_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_speaker_button.tooltip_text = "Hear the word again"
	_speaker_button.add_theme_constant_override("icon_max_width",
		int(round(UIKit.px(_lv(66.0, 52.0, 58.0)))))
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		_speaker_button.add_theme_stylebox_override(state, _speaker_box(state))
	_speaker_button.pressed.connect(_on_speaker_pressed)
	row.add_child(_speaker_button)
	return row


func _build_signboards_row() -> Control:
	var row: BoxContainer = VBoxContainer.new() if _portrait() else HBoxContainer.new()
	row.name = "SignboardsRow"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))

	var item: Dictionary = _current_item()
	var choices: Array = item.get("choices", []) as Array
	_choice_buttons.clear()
	_choice_words.clear()
	for raw: Variant in choices:
		var word: String = str(raw)
		row.add_child(_build_signboard(word))
	return row


## One printed word on its own wooden farm signboard: a plank-faced board button on a
## short post. The word is the whole choice -- no picture ever hints at the answer.
func _build_signboard(word: String) -> Control:
	var wrap: VBoxContainer = VBoxContainer.new()
	wrap.name = "SignboardWrap_%s" % word
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wrap.add_theme_constant_override("separation", 0)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var button: Button = Button.new()
	button.name = "Choice_%s" % word
	button.text = word
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(
		maxf(UIKit.px(120.0), 88.0), maxf(UIKit.px(_lv(132.0, 104.0, 104.0)), 88.0))
	button.add_theme_font_override("font", UIKit.font_display_face())
	button.add_theme_font_size_override("font_size", _fs(48, 36, 40))
	for token: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_focus_color", "font_disabled_color"]:
		button.add_theme_color_override(token, WQColors.INK)
	button.tooltip_text = "Tap the word '%s'" % word
	_paint_signboard(button, "normal")
	button.pressed.connect(_on_choice_pressed.bind(word))
	PressFeedback.attach(button, 16, false)
	wrap.add_child(button)

	var post: ColorRect = ColorRect.new()
	post.name = "SignboardPost_%s" % word
	post.color = Color(0.40, 0.25, 0.11)
	post.custom_minimum_size = Vector2(UIKit.px(26.0), UIKit.px(26.0))
	post.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(post)

	_choice_buttons.append(button)
	_choice_words.append(word)
	return wrap


func _build_footer() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "Footer"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))

	_audio_status = UIKit.body_medium_label(
		"Tap the speaker to hear the word again.", 13, true, true)
	_audio_status.name = "AudioStatus"
	_audio_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_audio_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_audio_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_audio_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_audio_status.add_theme_font_size_override("font_size", _fs(14, 12, 13))
	_audio_status.add_theme_color_override("font_color", Color(1.0, 0.98, 0.90))
	_audio_status.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	_audio_status.add_theme_constant_override("outline_size", 2)
	row.add_child(_audio_status)

	_next_button = _pill_button("NEXT", true, Vector2(180.0, 72.0))
	_next_button.name = "NextButton"
	_next_button.add_theme_font_size_override("font_size", _fs(22, 17, 18))
	_next_button.visible = answered and not completed
	_next_button.pressed.connect(_on_next_pressed)
	row.add_child(_next_button)
	return row


# -----------------------------------------------------------------------------
# Answering
# -----------------------------------------------------------------------------

func _on_start_pressed() -> void:
	start_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	started = true
	item_index = 0
	answered = false
	_spoken_for_index = -1
	_rebuild()


func _on_speaker_pressed() -> void:
	if completed or answered:
		return
	speaker_press_count += 1
	_speak_word(_target_word())


func _on_choice_pressed(word: String) -> void:
	choice_press_count += 1
	if not started or completed or answered or items.is_empty():
		return
	var item: Dictionary = _current_item()
	if item.is_empty():
		return
	submission_count += 1
	answered = true
	selected_word = word
	var target: String = _target_word()
	last_correct = word == target
	if last_correct:
		score += 1
	else:
		incorrect += 1
		if not missed.has(target):
			missed.append(target)

	for index: int in _choice_buttons.size():
		var button: Button = _choice_buttons[index]
		var choice: String = _choice_words[index]
		var kind: String = "plain"
		if choice == target:
			kind = "correct"
		elif choice == word:
			kind = "wrong"
		_paint_signboard(button, kind)
		button.disabled = true
		button.mouse_default_cursor_shape = Control.CURSOR_ARROW

	if _speaker_button != null and is_instance_valid(_speaker_button):
		_speaker_button.disabled = true
	if _next_button != null and is_instance_valid(_next_button):
		_next_button.visible = true
		_next_button.text = "FINISH" if item_index >= items.size() - 1 else "NEXT"

	if _feedback_label != null and is_instance_valid(_feedback_label):
		if last_correct:
			_feedback_label.text = "Correct! The word you heard was '%s'." % target
			_feedback_label.add_theme_color_override("font_color", Color(0.16, 0.48, 0.18))
		else:
			_feedback_label.text = "That word is '%s'. The word you heard was '%s'." % [word, target]
			_feedback_label.add_theme_color_override("font_color", Color(0.72, 0.18, 0.16))

	_refresh_header()
	Session1Audio.play_sfx(Session1Audio.KEY_CORRECT if last_correct else Session1Audio.KEY_INCORRECT)
	# The selected printed word is always read aloud, right or wrong.
	_speak_word(word)


func _on_next_pressed() -> void:
	if not answered or completed:
		return
	next_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if item_index >= items.size() - 1:
		_finish_mission()
		return
	item_index += 1
	answered = false
	selected_word = ""
	last_correct = false
	_spoken_for_index = -1
	_rebuild()


# -----------------------------------------------------------------------------
# Audio: spoken target on load, speaker replay, selected word read aloud.
# WordTrailAudio prefers a recording and falls back to platform text-to-speech; either
# way a new request cleanly replaces the previous utterance, so playback never overlaps.
# -----------------------------------------------------------------------------

func _speak_target_if_needed() -> void:
	if not started or completed or answered or items.is_empty():
		return
	if _spoken_for_index == item_index:
		return
	_spoken_for_index = item_index
	_speak_word(_target_word())


func _speak_word(word: String) -> void:
	if word.is_empty():
		return
	last_audio_request = word
	last_audio_ok = WordTrailAudio.speak_word(word)
	if _audio_status != null and is_instance_valid(_audio_status):
		if last_audio_ok:
			_audio_status.text = "Listen: %s" % word.to_upper()
		else:
			_audio_status.text = "Voice is not available here. Read the word aloud together!"
	_pulse_speaker()


## A short scale pulse on the speaker, the visible half of "the audio played".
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

## Records the finished EXPLORE step through the canonical word-trail record. Step
## completion alone never calls record_attempt(), so it cannot award stars, complete
## the Farm location or unlock the next place.
func _finish_mission() -> void:
	completed = true
	if not completion_recorded:
		completion_recorded = true
		GameState.record_word_trail_step(LOCATION_ID, STEP_ID, score, items.size(), missed.duplicate())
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

	var activity: Label = UIKit.display_label(TITLE_TEXT, 20, WQColors.WOOD_DARK)
	activity.name = "CompletionActivityTitle"
	activity.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	activity.add_theme_font_size_override("font_size", _fs(20, 16, 17))
	activity.add_theme_constant_override("outline_size", 0)
	column.add_child(activity)

	var title: Label = UIKit.display_label("Mission Complete!", 40, WQColors.GREEN_DEEP)
	title.name = "CompletionTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", _fs(40, 28, 32))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)

	var progress: Label = UIKit.display_label(_progress_text(), 24, WQColors.WOOD_DARK)
	progress.name = "CompletionProgress"
	progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	progress.add_theme_font_size_override("font_size", _fs(24, 18, 20))
	progress.add_theme_constant_override("outline_size", 0)
	column.add_child(progress)

	var score_line: Label = UIKit.body_medium_label(
		"Final score: %d / %d" % [score, items.size()], 20, true, true)
	score_line.name = "CompletionScore"
	score_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_line.add_theme_font_size_override("font_size", _fs(20, 15, 17))
	score_line.add_theme_color_override("font_color", WQColors.INK_SOFT)
	score_line.add_theme_constant_override("outline_size", 0)
	column.add_child(score_line)

	var correct_line: Label = UIKit.body_medium_label(
		"Correct answers: %d" % score, 18, true, true)
	correct_line.name = "CompletionCorrect"
	correct_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	correct_line.add_theme_font_size_override("font_size", _fs(18, 14, 15))
	correct_line.add_theme_color_override("font_color", Color(0.16, 0.48, 0.18))
	correct_line.add_theme_constant_override("outline_size", 0)
	column.add_child(correct_line)

	var incorrect_line: Label = UIKit.body_medium_label(
		"Incorrect answers: %d" % incorrect, 18, true, true)
	incorrect_line.name = "CompletionIncorrect"
	incorrect_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	incorrect_line.add_theme_font_size_override("font_size", _fs(18, 14, 15))
	incorrect_line.add_theme_color_override("font_color", Color(0.72, 0.18, 0.16))
	incorrect_line.add_theme_constant_override("outline_size", 0)
	column.add_child(incorrect_line)

	var message: Label = UIKit.body_medium_label(
		"Wonderful! You listened carefully and matched the words you heard. Great helping on the farm!",
		17, true, true)
	message.name = "CompletionMessage"
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.add_theme_font_size_override("font_size", _fs(17, 14, 15))
	message.add_theme_color_override("font_color", WQColors.INK_SOFT)
	message.add_theme_constant_override("outline_size", 0)
	column.add_child(message)

	if not missed.is_empty():
		var practice_words: Array[String] = []
		for entry: Variant in missed:
			practice_words.append(str(entry))
		var practice: Label = UIKit.body_medium_label(
			"Words to practice: %s" % ", ".join(practice_words), 15, true, true)
		practice.name = "CompletionPractice"
		practice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		practice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		practice.add_theme_font_size_override("font_size", _fs(15, 13, 14))
		practice.add_theme_color_override("font_color", WQColors.INK_SOFT)
		practice.add_theme_constant_override("outline_size", 0)
		column.add_child(practice)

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

	var back: Button = _pill_button("BACK TO FARM", true, Vector2(210.0, 56.0))
	back.name = "BackToFarmButton"
	back.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	back.pressed.connect(_on_back_pressed)
	buttons.add_child(back)
	return centre


func _on_practice_again_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	started = true
	item_index = 0
	answered = false
	completed = false
	completion_recorded = false
	score = 0
	incorrect = 0
	missed.clear()
	selected_word = ""
	last_correct = false
	submission_count = 0
	_spoken_for_index = -1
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
		"The Farm signboards could not be read. Please go back and try again.", 16, true, true)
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
	box.content_margin_top = UIKit.px(10.0)
	box.content_margin_bottom = UIKit.px(10.0)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.26)
	box.shadow_size = 7
	box.shadow_offset = Vector2(0.0, 4.0)
	return box


## The lighter carved plank inset inside the main wooden board.
func _board_inset_box() -> StyleBoxFlat:
	var box: StyleBoxFlat = _flat_box(
		Color(0.67, 0.45, 0.23), Color(0.35, 0.20, 0.08), 14)
	box.set_border_width_all(2)
	box.content_margin_left = UIKit.px(10.0)
	box.content_margin_right = UIKit.px(10.0)
	box.content_margin_top = UIKit.px(10.0)
	box.content_margin_bottom = UIKit.px(10.0)
	return box


## Round cream speaker control with a gold carved rim.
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


## Paints one signboard in a state. "normal"/"hover"/"pressed" are the live looks;
## "correct", "wrong" and "plain" are the locked looks shown after an answer, applied
## to every state so the verdict stays visible while the board is disabled.
func _paint_signboard(button: Button, kind: String) -> void:
	if button == null or not is_instance_valid(button):
		return
	var face: Color = Color(0.95, 0.83, 0.58)
	var edge: Color = Color(0.35, 0.20, 0.08)
	var width: int = 4
	match kind:
		"hover":
			face = face.lightened(0.06)
		"pressed":
			face = face.darkened(0.10)
		"correct":
			face = Color(0.62, 0.85, 0.55)
			edge = Color(0.16, 0.45, 0.16)
			width = 6
		"wrong":
			face = Color(0.98, 0.72, 0.70)
			edge = Color(0.72, 0.22, 0.22)
			width = 6
		"plain":
			face = Color(0.90, 0.84, 0.72)
			edge = Color(0.45, 0.38, 0.30)
	var live_kind: String = kind
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var state_face: Color = face
		var state_edge: Color = edge
		var state_width: int = width
		if live_kind == "normal":
			if state == "hover":
				state_face = face.lightened(0.06)
			elif state == "pressed" or state == "hover_pressed":
				state_face = face.darkened(0.10)
		var box: StyleBoxFlat = _flat_box(state_face, state_edge, 12)
		box.set_border_width_all(state_width)
		box.content_margin_left = UIKit.px(10.0)
		box.content_margin_right = UIKit.px(10.0)
		box.content_margin_top = UIKit.px(6.0)
		box.content_margin_bottom = UIKit.px(8.0)
		box.shadow_color = Color(0.10, 0.05, 0.02, 0.24)
		box.shadow_size = 4
		box.shadow_offset = Vector2(0.0, 3.0)
		button.add_theme_stylebox_override(state, box)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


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

## The 20-item progress meter: one little seed per item -- green once answered, gold
## for the current one, cream for the rest.
class ProgressSeeds extends Control:
	var value: int = 0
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
			if index < value:
				colour = Color(0.38, 0.66, 0.30)
			elif index == value:
				top = 0.0
				height = h
				colour = Color(1.0, 0.76, 0.20)
			draw_rect(Rect2(x, top, maxf(segment, 1.0), height), colour, true)
