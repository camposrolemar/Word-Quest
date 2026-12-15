class_name GymWordBadges
extends Control
## GYM / Activity 1 - LEARN: Gym Word Badges.
##
## The dedicated Gym LEARN screen, opened from the Gym hub's LEARN card. This is a
## vocabulary-learning activity, not a quiz: one learn_card item at a time from
## `data/sessions/day_6_gymnasium.json` (step1):
##
##   * the current target word sits in a large colorful badge -- tap it to hear it;
##   * the speaker button beside it replays the same pronunciation;
##   * the example sentence sits below, with the target word highlighted;
##   * the five badges along the bottom (her, she, said, thank, you) are pure
##     pronunciation practice: tapping one speaks that word and changes nothing else;
##   * NEXT walks the exact 20-item sequence; nothing is scored, there are no wrong
##     answers, and an item is never auto-spoken -- the learner taps to hear.
##
## Completion records through the existing convention only:
##   GameState.record_word_trail_step("gymnasium", "step1", 20, 20, [])
## Like every LEARN step it deliberately never calls record_attempt(), so finishing
## cannot award stars, complete the Gymnasium or open the next location.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")
const WQStyles = preload("res://scripts/ui/word_quest_styles.gd")
const WQColors = preload("res://resources/ui/theme/WordQuestColors.gd")
const WordTrailAudio = preload("res://scripts/ui/word_trail_audio.gd")
const Session1Audio = preload("res://scripts/ui/session1_audio.gd")
const WORD_TRAIL_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"

const LOCATION_ID: String = "gymnasium"
const STEP_ID: String = "step1"
const TOTAL_ITEMS: int = 20
const SESSION_TEXT: String = "SESSION 5: GYM"
const STEP_TEXT: String = "STEP 1 – LEARN"
const TITLE_TEXT: String = "Gym Word Badges"

## The five target words, in the curriculum's order (and the bottom badge order).
const TARGET_WORDS: Array[String] = ["her", "she", "said", "thank", "you"]

## One identity colour per target word: pink, yellow, blue, green, purple.
const WORD_COLORS: Dictionary = {
	"her": Color(1.0, 0.66, 0.79),
	"she": Color(1.0, 0.88, 0.40),
	"said": Color(0.56, 0.82, 1.0),
	"thank": Color(0.62, 0.90, 0.62),
	"you": Color(0.78, 0.67, 1.0),
}

const OBJECTIVE_TEXT: String = "The learner will recognize and read the five target words through word cards and example sentences."
const WELCOME_TEXT: String = "Welcome to the Gym Word Badges! In this activity, you will learn five important words."
const REMEMBER_TEXT: String = "Listen, look, and read carefully. You may repeat an item whenever you need more practice."

## The six learner instructions, from the activity's own instruction set.
const INSTRUCTIONS: Array[String] = [
	"Look at the word badge displayed on the screen.",
	"Tap the badge to hear the word pronounced.",
	"Listen carefully and repeat the word aloud.",
	"Read the example sentence below the word.",
	"Tap the speaker icon again if you need to hear the word.",
	"Continue until you finish all 20 items.",
]

const INSTRUCTION_COLORS: Array[Color] = [
	Color(0.91, 0.35, 0.31),
	Color(0.28, 0.62, 0.90),
	Color(0.30, 0.68, 0.36),
	Color(0.95, 0.62, 0.18),
	Color(0.62, 0.40, 0.84),
	Color(0.90, 0.40, 0.62),
]

## Set by a test harness so navigation can be exercised without leaving the tree.
static var suppress_navigation: bool = false

var items: Array[Dictionary] = []
var started: bool = false
var item_index: int = 0
var completed: bool = false
var completion_recorded: bool = false
var last_audio_request: String = ""
var last_audio_ok: bool = false
var last_tapped: String = ""
var start_press_count: int = 0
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
var _sentence_tokens: HFlowContainer = null
var _palette_buttons: Dictionary = {}
var _audio_status: Label = null
var _next_button: Button = null
var _prev_button: Button = null
var _prev_chevron: Control = null
var _next_chevron: Control = null
var _speaker_tween: Tween = null
## Persistent 3D presentation backdrop (shared Gym3DPresentation component, built
## once in _ready, never freed by _clear): the actual production Gymnasium +
## boy/girl Player3D rigs in a dedicated SubViewport behind the 2D interface.
var _presentation: Gym3DPresentation = null


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	items = _load_items()
	_make_gym_presentation()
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

## Reads the exact Gym LEARN sequence from the session JSON. Returns an empty list --
## and the screen shows an honest "mission not available" panel -- if the data is
## missing or unreadable, rather than inventing vocabulary. Gym cards carry no
## picture-clue flag; the sentence and the printed word carry every item.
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
		})
	if out.size() != TOTAL_ITEMS:
		push_error("[GymWordBadges] Gym LEARN expected %d items, got %d." % [TOTAL_ITEMS, out.size()])
	return out


func _display_item() -> Dictionary:
	if items.is_empty():
		return {}
	return items[clampi(item_index, 0, items.size() - 1)]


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
		if child == _presentation:
			continue
		remove_child(child)
		child.queue_free()
	_progress_label = null
	_progress_seeds = null
	_board_prompt = null
	_word_card_button = null
	_speaker_button = null
	_sentence_tokens = null
	_palette_buttons.clear()
	_audio_status = null
	_next_button = null
	_prev_button = null
	_prev_chevron = null
	_next_chevron = null
	_speaker_tween = null
	last_audio_request = ""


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
		column.add_child(_build_body())
	call_deferred("_capture_layout_metrics")
	call_deferred("_sync_gym_backdrop")


# -----------------------------------------------------------------------------
# 3D gym presentation (shared Gym3DPresentation component; host wrappers only)
# -----------------------------------------------------------------------------

func _make_gym_presentation() -> void:
	_presentation = Gym3DPresentation.new()
	_presentation.name = "Gym3DBackdrop"
	add_child(_presentation)
	_presentation.build()


func _gym_avatars_should_show() -> bool:
	return started and not completed and not _compact() and not _portrait()


func _sync_gym_backdrop() -> void:
	if _presentation == null:
		return
	_presentation.set_avatars_visible(_gym_avatars_should_show())
	_presentation.sync_backdrop()


# -----------------------------------------------------------------------------
# Header
# -----------------------------------------------------------------------------

func _build_header() -> Control:
	# Floating header like the reference: no backing bar -- the session ribbon sits
	# above the title plaque and the green target strip stands on its own. (The
	# HeaderSign node name is kept for layout/test continuity.)
	var board: PanelContainer = PanelContainer.new()
	board.name = "HeaderSign"
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.add_theme_stylebox_override("panel", StyleBoxEmpty.new())

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "HeaderRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(9.0))))
	board.add_child(row)

	var home: Button = _pill_button("GYM", false, Vector2(92.0, 50.0))
	home.name = "HomeButton"
	home.icon = ArtLibrary.UI_ICON_HOME
	home.add_theme_constant_override("icon_max_width", int(round(UIKit.px(19.0))))
	home.add_theme_constant_override("h_separation", int(round(UIKit.px(3.0))))
	home.add_theme_font_size_override("font_size", _fs(15, 12, 12))
	home.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	home.tooltip_text = "Back to the Gym activity selection"
	home.pressed.connect(_on_back_pressed)
	row.add_child(home)

	var title_stack: VBoxContainer = VBoxContainer.new()
	title_stack.name = "TitleStack"
	title_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_stack.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_stack.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	row.add_child(title_stack)

	if not _portrait() and _layout_size().x >= 1000.0:
		var session: PanelContainer = PanelContainer.new()
		session.name = "SessionPlaque"
		session.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		session.add_theme_stylebox_override("panel", _plaque_box(
			Color(1.0, 0.84, 0.36), Color(0.62, 0.40, 0.10), 12))
		var session_label: Label = UIKit.display_label(SESSION_TEXT, 15, WQColors.WOOD_DARK)
		session_label.name = "SessionLabel"
		session_label.add_theme_font_size_override("font_size", _fs(15, 12, 12))
		session_label.add_theme_constant_override("outline_size", 0)
		session.add_child(session_label)
		title_stack.add_child(session)

	var title_panel: PanelContainer = PanelContainer.new()
	title_panel.name = "TitlePlaque"
	title_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var title_box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.96), Color(0.42, 0.70, 0.90), 18)
	title_box.set_border_width_all(3)
	title_box.content_margin_left = UIKit.px(14.0)
	title_box.content_margin_right = UIKit.px(14.0)
	title_box.content_margin_top = UIKit.px(3.0)
	title_box.content_margin_bottom = UIKit.px(4.0)
	title_panel.add_theme_stylebox_override("panel", title_box)
	title_stack.add_child(title_panel)

	var title_column: VBoxContainer = VBoxContainer.new()
	title_column.add_theme_constant_override("separation", int(round(UIKit.px(1.0))))
	title_panel.add_child(title_column)

	var step: Label = UIKit.display_label(STEP_TEXT, 32, Color(0.14, 0.38, 0.72))
	step.name = "StepLabel"
	step.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	step.add_theme_font_size_override("font_size", _fs(32, 22, 25))
	step.add_theme_constant_override("outline_size", 0)
	title_column.add_child(step)

	var title: Label = UIKit.body_medium_label(TITLE_TEXT, 17, true, false)
	title.name = "TitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", _fs(17, 13, 14))
	title.add_theme_color_override("font_color", Color(0.14, 0.38, 0.72))
	title.add_theme_constant_override("outline_size", 0)
	title_column.add_child(title)

	row.add_child(_build_target_strip())
	return board


## The green "Target Words" strip from the reference: the five words as display
## chips (the interactive pronunciation badges are the bottom row in play).
func _build_target_strip() -> Control:
	var plaque: PanelContainer = PanelContainer.new()
	plaque.name = "TargetWordsPlaque"
	plaque.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plaque.visible = not _portrait() and _layout_size().x >= 760.0
	var box: StyleBoxFlat = _flat_box(Color(0.24, 0.62, 0.30), Color(0.14, 0.38, 0.18), 14)
	box.set_border_width_all(3)
	box.content_margin_left = UIKit.px(12.0)
	box.content_margin_right = UIKit.px(12.0)
	box.content_margin_top = UIKit.px(7.0)
	box.content_margin_bottom = UIKit.px(8.0)
	plaque.add_theme_stylebox_override("panel", box)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(round(UIKit.px(7.0))))
	plaque.add_child(row)

	var heading: Label = UIKit.display_label("Target Words:", 16, Color(1.0, 0.98, 0.92))
	heading.name = "TargetWordsLabel"
	heading.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	heading.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	heading.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	heading.add_theme_constant_override("outline_size", 2)
	row.add_child(heading)

	for word: String in TARGET_WORDS:
		row.add_child(_word_chip(word, "TargetChip_%s" % word,
			Color(1.0, 0.99, 0.93), Color(0.82, 0.56, 0.12), 15))
	return plaque


func _word_chip(text: String, node_name: String, fill: Color, edge: Color, base_size: int) -> Control:
	var chip: PanelContainer = PanelContainer.new()
	chip.name = node_name
	var box: StyleBoxFlat = _flat_box(fill, edge, 10)
	box.set_border_width_all(2)
	box.content_margin_left = UIKit.px(10.0)
	box.content_margin_right = UIKit.px(10.0)
	box.content_margin_top = UIKit.px(3.0)
	box.content_margin_bottom = UIKit.px(4.0)
	chip.add_theme_stylebox_override("panel", box)
	var label: Label = UIKit.display_label(text, base_size, WQColors.INK)
	label.name = node_name + "Label"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", _fs(base_size, 13, 14))
	label.add_theme_constant_override("outline_size", 0)
	chip.add_child(label)
	return chip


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
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(7.0))))
	panel.add_child(column)

	var session: Label = UIKit.display_label(SESSION_TEXT, 18, WQColors.GREEN_DEEP)
	session.name = "IntroSessionLabel"
	session.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	session.add_theme_font_size_override("font_size", _fs(18, 14, 15))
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

	var welcome: Label = UIKit.body_medium_label(WELCOME_TEXT, 16, true, true)
	welcome.name = "WelcomeLabel"
	welcome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	welcome.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	welcome.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	welcome.add_theme_color_override("font_color", WQColors.INK)
	welcome.add_theme_constant_override("outline_size", 0)
	column.add_child(welcome)

	var objective: Label = UIKit.body_medium_label(OBJECTIVE_TEXT, 15, true, true)
	objective.name = "ObjectiveLabel"
	objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective.add_theme_font_size_override("font_size", _fs(15, 13, 14))
	objective.add_theme_color_override("font_color", WQColors.INK_SOFT)
	objective.add_theme_constant_override("outline_size", 0)
	column.add_child(objective)

	var rows: VBoxContainer = VBoxContainer.new()
	rows.name = "InstructionRows"
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	column.add_child(rows)
	for index: int in INSTRUCTIONS.size():
		rows.add_child(_instruction_row(index + 1, INSTRUCTIONS[index],
			INSTRUCTION_COLORS[index % INSTRUCTION_COLORS.size()]))

	var remember: Label = UIKit.body_medium_label("Remember: %s" % REMEMBER_TEXT, 14, true, true)
	remember.name = "RememberLabel"
	remember.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	remember.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	remember.add_theme_font_size_override("font_size", _fs(14, 12, 13))
	remember.add_theme_color_override("font_color", WQColors.GREEN_DEEP)
	remember.add_theme_constant_override("outline_size", 0)
	column.add_child(remember)

	var chips: HBoxContainer = HBoxContainer.new()
	chips.name = "IntroWordChips"
	chips.alignment = BoxContainer.ALIGNMENT_CENTER
	chips.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	column.add_child(chips)
	for word: String in TARGET_WORDS:
		var fill: Color = _word_color(word)
		chips.add_child(_word_chip(word, "IntroChip_%s" % word,
			fill.lightened(0.45), fill.darkened(0.35), 17))

	var start: Button = _pill_button("START LEARNING", true, Vector2(260.0, 64.0))
	start.name = "StartButton"
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start.add_theme_font_size_override("font_size", _fs(22, 17, 19))
	start.tooltip_text = "Start Gym Word Badges"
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
	row.add_child(label)
	return row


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
	row.add_child(_build_flank("GirlFlank"))

	var main: VBoxContainer = VBoxContainer.new()
	main.name = "MainColumn"
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	main.add_child(_build_learning_board())
	main.add_child(_build_footer())
	main.add_child(_build_word_palette())
	row.add_child(main)
	row.add_child(_build_flank("BoyFlank"))
	_refresh_item()
	return row


## Transparent layout reserver for one 3D character flank: the column of air beside
## the learning card where the presentation viewport's boy/girl rig stands. The
## holder itself draws nothing (the 3D world shows through); its rect is what the
## avatar placement unprojects onto. Hidden when compact or portrait, where it
## would squeeze the board.
func _build_flank(holder_name: String) -> Control:
	var holder: Control = Control.new()
	holder.name = holder_name
	holder.custom_minimum_size = Vector2(UIKit.px(150.0), 0.0)
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.visible = not _compact() and not _portrait()
	return holder


func _build_instructions_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "InstructionsPanel"
	if _portrait():
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		panel.custom_minimum_size = Vector2(UIKit.px(292.0), 0.0)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.94), Color(0.42, 0.70, 0.90), 18)
	box.set_border_width_all(3)
	box.content_margin_left = UIKit.px(12.0)
	box.content_margin_right = UIKit.px(12.0)
	box.content_margin_top = UIKit.px(9.0)
	box.content_margin_bottom = UIKit.px(9.0)
	panel.add_theme_stylebox_override("panel", box)

	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	panel.add_child(column)

	var title_row: HBoxContainer = HBoxContainer.new()
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	title_row.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	column.add_child(title_row)

	var sprig_left: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_FOLIAGE,
		Vector2(UIKit.px(38.0), UIKit.px(20.0)))
	sprig_left.flip_h = true
	title_row.add_child(sprig_left)
	var title: Label = UIKit.display_label("Instructions:", 20, Color(0.14, 0.38, 0.72))
	title.name = "PanelInstructionsTitle"
	title.add_theme_font_size_override("font_size", _fs(20, 15, 16))
	title.add_theme_constant_override("outline_size", 0)
	title_row.add_child(title)
	title_row.add_child(ArtLibrary.sprite(ArtLibrary.UI_FOLIAGE,
		Vector2(UIKit.px(38.0), UIKit.px(20.0))))

	var rows: VBoxContainer = VBoxContainer.new()
	rows.name = "PanelInstructionRows"
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	column.add_child(rows)
	for index: int in INSTRUCTIONS.size():
		rows.add_child(_instruction_row(index + 1, INSTRUCTIONS[index],
			INSTRUCTION_COLORS[index % INSTRUCTION_COLORS.size()]))
	return panel


# -----------------------------------------------------------------------------
# Learning board
# -----------------------------------------------------------------------------

func _build_learning_board() -> Control:
	var board: PanelContainer = PanelContainer.new()
	board.name = "LearningBoard"
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.add_theme_stylebox_override("panel", _wood_box())

	var inset: PanelContainer = PanelContainer.new()
	inset.name = "BoardInset"
	inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inset.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var inset_box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.95), Color(0.42, 0.70, 0.90), 14)
	inset_box.set_border_width_all(3)
	inset_box.content_margin_left = UIKit.px(10.0)
	inset_box.content_margin_right = UIKit.px(10.0)
	inset_box.content_margin_top = UIKit.px(9.0)
	inset_box.content_margin_bottom = UIKit.px(9.0)
	inset.add_theme_stylebox_override("panel", inset_box)
	board.add_child(inset)

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "BoardColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	inset.add_child(column)

	var prompt_plaque: PanelContainer = PanelContainer.new()
	prompt_plaque.name = "PromptPlaque"
	prompt_plaque.add_theme_stylebox_override("panel", _plaque_box(
		Color(1.0, 0.88, 0.44), Color(0.62, 0.40, 0.08), 10))
	_board_prompt = UIKit.display_label("Tap the badge to hear and read the word:", 16,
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
	word_row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	column.add_child(word_row)

	_word_card_button = Button.new()
	_word_card_button.name = "WordCard"
	_word_card_button.text = ""
	_word_card_button.focus_mode = Control.FOCUS_NONE
	_word_card_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_word_card_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_word_card_button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_word_card_button.custom_minimum_size = Vector2(0.0, maxf(UIKit.px(_lv(126.0, 96.0, 104.0)), 88.0))
	_word_card_button.add_theme_font_override("font", UIKit.font_display_face())
	_word_card_button.add_theme_font_size_override("font_size", _fs(62, 46, 52))
	_word_card_button.add_theme_color_override("font_color", WQColors.INK)
	_word_card_button.add_theme_color_override("font_hover_color", WQColors.INK)
	_word_card_button.add_theme_color_override("font_pressed_color", WQColors.INK)
	_word_card_button.add_theme_color_override("font_focus_color", WQColors.INK)
	_word_card_button.tooltip_text = "Tap to hear the word"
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
		maxf(UIKit.px(_lv(92.0, 74.0, 80.0)), 88.0),
		maxf(UIKit.px(_lv(92.0, 74.0, 80.0)), 88.0))
	_speaker_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_speaker_button.tooltip_text = "Hear the word"
	_speaker_button.add_theme_constant_override("icon_max_width",
		int(round(UIKit.px(_lv(74.0, 60.0, 66.0)))))
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		_speaker_button.add_theme_stylebox_override(state, _speaker_box(state))
	_speaker_button.pressed.connect(_on_speaker_pressed)
	word_row.add_child(_speaker_button)

	var sentence_panel: PanelContainer = PanelContainer.new()
	sentence_panel.name = "SentencePanel"
	sentence_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sentence_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var sentence_box: StyleBoxFlat = _flat_box(Color(0.84, 0.91, 1.0), Color(0.42, 0.70, 0.90), 14)
	sentence_box.set_border_width_all(2)
	sentence_box.content_margin_left = UIKit.px(10.0)
	sentence_box.content_margin_right = UIKit.px(10.0)
	sentence_box.content_margin_top = UIKit.px(6.0)
	sentence_box.content_margin_bottom = UIKit.px(7.0)
	sentence_panel.add_theme_stylebox_override("panel", sentence_box)
	column.add_child(sentence_panel)

	var sentence_column: VBoxContainer = VBoxContainer.new()
	sentence_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sentence_column.alignment = BoxContainer.ALIGNMENT_CENTER
	sentence_column.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	sentence_panel.add_child(sentence_column)

	var read_caption: Label = UIKit.body_medium_label("Read the sentence:", 13, true, false)
	read_caption.name = "SentenceCaption"
	read_caption.visible = false
	read_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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

	# Listening feedback lives inside the board, under the sentence, so the footer
	# stays as uncluttered as the reference (item pill + navigation only).
	_audio_status = UIKit.body_medium_label(
		"Tap the word badge or the speaker to hear the word.", 13, true, true)
	_audio_status.name = "AudioStatus"
	_audio_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_audio_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_audio_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_audio_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_audio_status.custom_minimum_size = Vector2(0.0, UIKit.px(24.0))
	_audio_status.add_theme_font_size_override("font_size", _fs(13, 11, 12))
	_audio_status.add_theme_color_override("font_color", WQColors.INK_SOFT)
	_audio_status.add_theme_constant_override("outline_size", 0)
	column.add_child(_audio_status)
	return board


# -----------------------------------------------------------------------------
# Word palette (bottom badges: pronunciation practice only)
# -----------------------------------------------------------------------------

func _build_word_palette() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "WordPalette"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# No backing panel: in the reference the five badges sit directly on the court
	# floor, each carrying its own coloured frame.
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "WordBadgesRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	panel.add_child(row)

	_palette_buttons.clear()
	for word: String in TARGET_WORDS:
		var button: Button = Button.new()
		button.name = "WordCard_%s" % word
		button.text = word
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size = Vector2(
			maxf(UIKit.px(120.0), 88.0), maxf(UIKit.px(_lv(88.0, 72.0, 80.0)), 88.0))
		button.add_theme_font_override("font", UIKit.font_display_face())
		button.add_theme_font_size_override("font_size", _fs(34, 26, 30))
		button.add_theme_color_override("font_color", WQColors.INK)
		button.add_theme_color_override("font_hover_color", WQColors.INK)
		button.add_theme_color_override("font_pressed_color", WQColors.INK)
		button.add_theme_color_override("font_focus_color", WQColors.INK)
		button.tooltip_text = "Hear the word '%s'" % word
		button.pressed.connect(_on_palette_pressed.bind(word))
		PressFeedback.attach(button, 13, false)
		row.add_child(button)
		_palette_buttons[word] = button
	return panel


# -----------------------------------------------------------------------------
# Footer
# -----------------------------------------------------------------------------

func _build_footer() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "Footer"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))

	var indicator: PanelContainer = PanelContainer.new()
	indicator.name = "ItemIndicator"
	indicator.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	indicator.add_theme_stylebox_override("panel", _plaque_box(
		Color(1.0, 0.97, 0.86), Color(0.82, 0.56, 0.12), 14))
	var indicator_row: HBoxContainer = HBoxContainer.new()
	indicator_row.add_theme_constant_override("separation", int(round(UIKit.px(7.0))))
	indicator.add_child(indicator_row)
	var star: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_STAR,
		Vector2(UIKit.px(26.0), UIKit.px(26.0)))
	star.name = "ItemStar"
	star.visible = false
	star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	indicator_row.add_child(star)
	var indicator_column: VBoxContainer = VBoxContainer.new()
	indicator_column.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	indicator_row.add_child(indicator_column)
	_progress_label = UIKit.display_label(_progress_text(), 18, WQColors.WOOD_DARK)
	_progress_label.name = "ItemLabel"
	_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_progress_label.add_theme_font_size_override("font_size", _fs(18, 15, 16))
	_progress_label.add_theme_constant_override("outline_size", 0)
	indicator_column.add_child(_progress_label)
	_progress_seeds = ProgressSeeds.new()
	_progress_seeds.name = "ProgressSeeds"
	_progress_seeds.visible = false
	_progress_seeds.custom_minimum_size = Vector2(UIKit.px(112.0), UIKit.px(12.0))
	_progress_seeds.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress_seeds.call("set_progress", 1, maxi(items.size(), 1))
	indicator_column.add_child(_progress_seeds)
	row.add_child(indicator)

	_prev_button = _pill_button("PREVIOUS", false, Vector2(142.0, 64.0))
	_prev_button.name = "PreviousButton"
	_prev_button.add_theme_font_size_override("font_size", _fs(15, 12, 13))
	_pad_nav_button(_prev_button, false)
	_prev_chevron = _add_nav_chevron(_prev_button, false, WQColors.INK)
	_prev_button.pressed.connect(_on_previous_pressed)
	# Hidden to match the reference's uncluttered footer (item pill + NEXT only);
	# the button, handler and repeat-item behaviour remain fully functional.
	_prev_button.visible = false
	row.add_child(_prev_button)

	var footer_spacer: Control = Control.new()
	footer_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(footer_spacer)

	_next_button = _pill_button("NEXT", true, Vector2(96.0, 96.0))
	_next_button.name = "NextButton"
	# The reference's yellow circle arrow: gold "hint" styles at full corner radius
	# (near-circular while NEXT), dark-blue ink. FINISH widens in _refresh_item.
	var arrow_ink: Color = Color(0.10, 0.25, 0.55)
	for token: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_focus_color", "font_disabled_color"]:
		_next_button.add_theme_color_override(token, arrow_ink)
	for state: String in ["normal", "hover", "focus", "pressed", "hover_pressed"]:
		var hint_box: StyleBoxFlat = WQStyles.button("hint", state) as StyleBoxFlat
		if hint_box != null:
			hint_box = hint_box.duplicate() as StyleBoxFlat
			hint_box.set_corner_radius_all(48)
		_next_button.add_theme_stylebox_override(state, hint_box)
	_next_button.add_theme_font_size_override("font_size", _fs(22, 17, 18))
	_pad_nav_button(_next_button, true)
	_next_chevron = _add_nav_chevron(_next_button, true, arrow_ink)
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


## A crisp vector chevron instead of an arrow glyph the display font may not carry.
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

	if _word_card_button != null and is_instance_valid(_word_card_button):
		_word_card_button.text = word
		_style_word_card(word)
	if _speaker_button != null and is_instance_valid(_speaker_button):
		_speaker_button.disabled = false
	if _board_prompt != null and is_instance_valid(_board_prompt):
		_board_prompt.text = "Tap the badge to hear and read the word:"
	_refresh_sentence(item)
	_refresh_palette(word)
	_refresh_progress()
	if _prev_button != null and is_instance_valid(_prev_button):
		_prev_button.disabled = item_index <= 0
		if _prev_chevron != null and is_instance_valid(_prev_chevron):
			_prev_chevron.modulate = Color(1.0, 1.0, 1.0, 0.40) if _prev_button.disabled else Color.WHITE
	if _next_button != null and is_instance_valid(_next_button):
		var is_last: bool = item_index >= items.size() - 1
		_next_button.text = "FINISH" if is_last else "NEXT"
		_next_button.custom_minimum_size = Vector2(
			maxf(UIKit.px(176.0 if is_last else 96.0), 88.0),
			maxf(UIKit.px(96.0), 88.0))
	if _audio_status != null and is_instance_valid(_audio_status) and last_audio_request.is_empty():
		_audio_status.text = "Tap the word badge or the speaker to hear the word."


func _style_word_card(word: String) -> void:
	if _word_card_button == null or not is_instance_valid(_word_card_button):
		return
	var fill: Color = _word_color(word)
	_word_card_button.add_theme_stylebox_override("normal", _word_card_box(fill, "normal"))
	_word_card_button.add_theme_stylebox_override("hover", _word_card_box(fill, "hover"))
	_word_card_button.add_theme_stylebox_override("pressed", _word_card_box(fill, "pressed"))
	_word_card_button.add_theme_stylebox_override("hover_pressed", _word_card_box(fill, "pressed"))
	_word_card_button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _word_card_box(fill: Color, state: String) -> StyleBoxFlat:
	# The reference badge: a thick purple frame around a white interior, whatever
	# the current word (the word's own colour lives on the bottom badges).
	var face: Color = Color(1.0, 0.99, 0.96)
	var edge: Color = Color(0.62, 0.40, 0.90)
	if state == "hover":
		face = Color(0.97, 0.94, 1.0)
	elif state == "pressed":
		face = Color(0.93, 0.89, 1.0)
	var box: StyleBoxFlat = _flat_box(face, edge, 28)
	box.set_border_width_all(9)
	box.content_margin_left = UIKit.px(12.0)
	box.content_margin_right = UIKit.px(12.0)
	box.content_margin_top = UIKit.px(2.0)
	box.content_margin_bottom = UIKit.px(4.0)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.22)
	box.shadow_size = 5
	box.shadow_offset = Vector2(0.0, 3.0)
	return box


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
		label.add_theme_font_size_override("font_size", _fs(27, 21, 24))
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if _core_word(token) == target:
			# Red word, as in the reference (its underline cannot be drawn with a
			# plain Label, so colour alone carries the highlight).
			label.add_theme_color_override("font_color", Color(0.72, 0.14, 0.14))
			label.add_theme_font_override("font", UIKit.font_display_face())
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
		button.add_theme_stylebox_override("normal", _palette_box(word, selected, "normal"))
		button.add_theme_stylebox_override("hover", _palette_box(word, selected, "hover"))
		button.add_theme_stylebox_override("pressed", _palette_box(word, selected, "pressed"))
		button.add_theme_stylebox_override("hover_pressed", _palette_box(word, selected, "pressed"))
		button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _palette_box(word: String, selected: bool, state: String) -> StyleBoxFlat:
	# Pale interior with the word's colour as the frame, like the reference badges.
	var base_fill: Color = _word_color(word)
	var face: Color = base_fill.lightened(0.45)
	var edge: Color = base_fill.darkened(0.25)
	if state == "hover":
		face = base_fill.lightened(0.55)
	elif state == "pressed":
		face = base_fill.lightened(0.35)
	if selected:
		edge = Color(0.30, 0.18, 0.07)
	var box: StyleBoxFlat = _flat_box(face, edge, 22)
	box.set_border_width_all(6 if selected else 4)
	box.content_margin_left = UIKit.px(4.0)
	box.content_margin_right = UIKit.px(4.0)
	box.content_margin_top = UIKit.px(2.0)
	box.content_margin_bottom = UIKit.px(3.0)
	if selected:
		box.shadow_color = Color(1.0, 0.86, 0.30, 0.75)
		box.shadow_size = 7
		box.shadow_offset = Vector2.ZERO
	return box


func _refresh_progress() -> void:
	if _progress_label != null and is_instance_valid(_progress_label):
		_progress_label.text = _progress_text()
	if _progress_seeds != null and is_instance_valid(_progress_seeds):
		_progress_seeds.call("set_progress", clampi(item_index + 1, 1, maxi(items.size(), 1)), maxi(items.size(), 1))


func _progress_text() -> String:
	if items.is_empty():
		return "Item 0 of %d" % TOTAL_ITEMS
	var total: int = items.size()
	return "Item %d of %d" % [clampi(item_index + 1, 1, total), total]


# -----------------------------------------------------------------------------
# Interaction: tap to hear. Nothing auto-plays; nothing is scored.
# -----------------------------------------------------------------------------

func _on_start_pressed() -> void:
	start_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	started = true
	item_index = 0
	last_audio_request = ""
	last_audio_ok = false
	_rebuild()


func _on_word_card_pressed() -> void:
	word_card_press_count += 1
	_speak_word(str(_display_item().get("word", "")))


func _on_speaker_pressed() -> void:
	speaker_press_count += 1
	_speak_word(str(_display_item().get("word", "")))


## Bottom badges are pronunciation practice only: speak the tapped word and change
## nothing else -- the current item, its sentence and the sequence stay put.
func _on_palette_pressed(word: String) -> void:
	palette_press_count += 1
	last_tapped = word
	_speak_word(word)


func _speak_word(word: String) -> void:
	if word.strip_edges().is_empty():
		return
	# Stop any current utterance first (recording or TTS) so speech never overlaps.
	WordTrailAudio.stop()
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


func _on_next_pressed() -> void:
	next_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if item_index >= items.size() - 1:
		_finish_mission()
		return
	item_index += 1
	last_audio_request = ""
	last_audio_ok = false
	_refresh_item()


func _on_previous_pressed() -> void:
	previous_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	item_index = maxi(0, item_index - 1)
	last_audio_request = ""
	last_audio_ok = false
	_refresh_item()


# -----------------------------------------------------------------------------
# Completion
# -----------------------------------------------------------------------------

## Records the finished LEARN step through the canonical word-trail record. LEARN has
## no wrong answers, so every presented item counts as practiced; the record can never
## award stars or unlock a location (record_attempt is deliberately not called).
func _finish_mission() -> void:
	completed = true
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

	var title: Label = UIKit.display_label("LEARNING COMPLETED!", 40, WQColors.GREEN_DEEP)
	title.name = "CompletionTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", _fs(40, 28, 32))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)

	var score_line: Label = UIKit.display_label("20 / 20 ITEMS", 24, WQColors.WOOD_DARK)
	score_line.name = "CompletionScore"
	score_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_line.add_theme_font_size_override("font_size", _fs(24, 18, 20))
	score_line.add_theme_constant_override("outline_size", 0)
	column.add_child(score_line)

	var subtitle: Label = UIKit.body_medium_label(
		"You have practiced all 20 learning items! Great job!", 20, true, true)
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
		var fill: Color = _word_color(word)
		words.add_child(_word_chip(word, "CompletionChip_%s" % word,
			fill.lightened(0.35), fill.darkened(0.38), 19))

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
	started = true
	item_index = 0
	completed = false
	completion_recorded = false
	last_audio_request = ""
	last_audio_ok = false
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
		"The Gym word badges could not be read. Please go back and try again.", 16, true, true)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	body.add_theme_color_override("font_color", WQColors.INK_SOFT)
	body.add_theme_constant_override("outline_size", 0)
	column.add_child(body)

	var back: Button = _pill_button("BACK TO GYM", true, Vector2(200.0, 52.0))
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


## Round blue speaker control, as in the reference (the sound icon's own disc
## and white glyph read on top of the blue fill).
func _speaker_box(state: String) -> StyleBoxFlat:
	var fill: Color = Color(0.25, 0.55, 0.90)
	var edge: Color = Color(0.12, 0.30, 0.60)
	if state == "hover":
		fill = Color(0.32, 0.61, 0.93)
	elif state == "pressed" or state == "hover_pressed":
		fill = Color(0.18, 0.47, 0.82)
	elif state == "disabled":
		fill = Color(0.55, 0.65, 0.78)
		edge = Color(0.40, 0.48, 0.58)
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
## practiced, gold for the current one, cream for the rest.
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
			centre + Vector2(direction * reach * 0.6, reach),
		])
		draw_polyline(points, colour, maxf(2.0, h * 0.045), true)
