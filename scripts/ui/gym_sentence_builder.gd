class_name GymSentenceBuilder
extends Control
## GYM / Activity 4 - PLAY: Kind Words Challenge (Gym Sentence Builder).
##
## The dedicated Gym PLAY screen, opened from the Gym hub's PLAY card. The learner
## reads an incomplete sentence missing one of the five target words (her, she,
## said, thank, you), chooses the word that completes it from three cards, and
## reads the completed sentence aloud. Following the Farm PLAY architecture:
##
##   * a correct FIRST tap earns one star (max 20, shown as X / 20);
##   * a wrong tap locks only that card, names the correct word, and the learner
##     retries -- a retry correct completes the item (mastered) but earns no star;
##   * items not answered on the first try are re-practiced in a review round
##     after item 20 before the mission records its result;
##   * the completed sentence is revealed in the "Complete and Read" panel and
##     spoken aloud on every correct answer.
##
## The actual production 3D Gymnasium and boy/girl Player3D rigs (shared
## Gym3DPresentation component, same framing as Gym LEARN) stand behind the 2D
## interface. Completion follows the established step4 PLAY flow exactly:
##   record_word_trail_step("gymnasium", "step4", stars, 20, missed)
##   record_attempt("gymnasium", stars, 20)
##   record_competency("EN3VWK-I-1", stars / 20)
##   save_progress()
## so best stars, competency, the Daily gate and the Libuacan unlock all flow
## through the existing progression rules.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")
const WQStyles = preload("res://scripts/ui/word_quest_styles.gd")
const WQColors = preload("res://resources/ui/theme/WordQuestColors.gd")
const WordTrailAudio = preload("res://scripts/ui/word_trail_audio.gd")
const Session1Audio = preload("res://scripts/ui/session1_audio.gd")

const WORD_TRAIL_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"

const LOCATION_ID: String = "gymnasium"
const STEP_ID: String = "step4"
const TOTAL_ITEMS: int = 20
const COMPETENCY_CODE: String = "EN3VWK-I-1"
const SESSION_TEXT: String = "SESSION 5: GYM"
const STEP_TEXT: String = "STEP 4 – PLAY"
const TITLE_TEXT: String = "Gym Sentence Builder"
const INTRO_TITLE_TEXT: String = "Kind Words Challenge"

## The five target words, in the curriculum's order.
const TARGET_WORDS: Array[String] = ["her", "she", "said", "thank", "you"]

## One identity colour per target word (same family as Gym LEARN).
const WORD_COLORS: Dictionary = {
	"her": Color(1.0, 0.66, 0.79),
	"she": Color(1.0, 0.88, 0.40),
	"said": Color(0.56, 0.82, 1.0),
	"thank": Color(0.62, 0.90, 0.62),
	"you": Color(0.78, 0.67, 1.0),
}

const OBJECTIVE_TEXT: String = "The learner will recognize high-frequency words in short conversations and complete sentences using the correct words."
const WELCOME_TEXT: String = "Welcome to the Kind Words Challenge! In this activity, you will practice reading words used in simple conversations."
const REMEMBER_TEXT: String = "Read carefully and choose the word that makes the sentence complete and meaningful."
const EXAMPLE_TEXT: String = "Example: She said hello."

## The six short gameplay instructions, as in the reference panel.
const INSTRUCTIONS: Array[String] = [
	"Read the incomplete sentence.",
	"Look at the three word cards.",
	"Tap the correct word to complete the sentence.",
	"Read the completed sentence aloud.",
	"If your answer is correct, you will earn a star.",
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

## Pastel faces for the three choice cards, by position (pink / yellow / blue).
const CHOICE_FILLS: Array[Color] = [
	Color(0.98, 0.71, 0.79),
	Color(1.0, 0.88, 0.44),
	Color(0.56, 0.82, 1.0),
]

const CHOICE_EDGE: Color = Color(0.35, 0.20, 0.08)

## Set by a test harness so navigation can be exercised without leaving the tree.
static var suppress_navigation: bool = false

var items: Array[Dictionary] = []
var step_data: Dictionary = {}
var started: bool = false
var item_index: int = 0
var answered: bool = false
var completed: bool = false
var completion_recorded: bool = false
var stars: int = 0
var score: int = 0
var incorrect: int = 0
var mastered_items: Array[int] = []
var missed: Array = []
var missed_items: Array[int] = []
var review_queue: Array[int] = []
var review_pos: int = 0
var in_review: bool = false
var review_intro: bool = false
var review_cleared: int = 0
var review_cleared_items: Array[int] = []
var selected_word: String = ""
var last_correct: bool = false
var submission_count: int = 0
var displayed_sentence: String = ""
var attempts_by_item: Dictionary = {}
var awarded_items: Dictionary = {}
var last_audio_request: String = ""
var last_audio_ok: bool = false
var start_press_count: int = 0
var speaker_press_count: int = 0
var choice_press_count: int = 0
var next_press_count: int = 0
var home_press_count: int = 0
var review_start_press_count: int = 0
var review_word_press_count: int = 0
var layout_metrics: Dictionary = {}

var _review_attempts: Dictionary = {}
var _feedback_text_value: String = ""
var _feedback_good: bool = false
var _spoken_for_key: String = ""

var _presentation: Gym3DPresentation = null
var _star_count_label: Label = null
var _item_label: Label = null
var _board_prompt: Label = null
var _speaker_button: Button = null
var _sentence_tokens: HFlowContainer = null
var _completed_tokens: HFlowContainer = null
var _completed_placeholder: Label = null
var _completed_label: Label = null
var _feedback_label: Label = null
var _audio_status: Label = null
var _next_button: Button = null
var _next_chevron: Control = null
var _choice_buttons: Array[Button] = []
var _choice_words: Array[String] = []
var _choice_fills: Array[Color] = []
var _speaker_tween: Tween = null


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

## Reads the exact Gym PLAY sequence from the session JSON (20 fill_blank items).
## Choice text and answers keep their JSON case for display and insertion; only
## comparisons are normalised. Returns an empty list -- and the screen shows an
## honest "mission not available" panel -- if the data is missing or unreadable.
func _load_items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not WordTrailContent.has_content(LOCATION_ID):
		return out
	var content: WordTrailContent = WordTrailContent.load_content(LOCATION_ID)
	if content == null or not content.loaded:
		return out
	step_data = content.step(STEP_ID)
	for item: Dictionary in content.flat_items(STEP_ID):
		if str(item.get("kind", "")) != "fill_blank":
			continue
		var sentence: String = str(item.get("sentence", "")).strip_edges()
		var answer: String = str(item.get("answer", "")).strip_edges()
		var raw_choices: Array = item.get("choices", []) as Array
		var choices: Array[String] = []
		for raw: Variant in raw_choices:
			choices.append(str(raw).strip_edges())
		if sentence.is_empty() or answer.is_empty() or choices.size() != 3:
			continue
		if not _choices_contain(choices, answer):
			push_error("[GymSentenceBuilder] fill_blank answer '%s' is not among its choices." % answer)
		out.append({
			"kind": "fill_blank",
			"sentence": sentence,
			"choices": choices,
			"answer": answer,
		})
	if out.size() != TOTAL_ITEMS:
		push_error("[GymSentenceBuilder] Gym PLAY expected %d items, got %d." % [TOTAL_ITEMS, out.size()])
	return out


func _choices_contain(choices: Array, answer: String) -> bool:
	for choice: Variant in choices:
		if _norm(str(choice)) == _norm(answer):
			return true
	return false


func _norm(word: String) -> String:
	return word.strip_edges().to_lower()


func _current_index() -> int:
	if in_review and review_pos >= 0 and review_pos < review_queue.size():
		return review_queue[review_pos]
	return item_index


func _current_item() -> Dictionary:
	if items.is_empty():
		return {}
	return items[clampi(_current_index(), 0, items.size() - 1)]


func _answer_word() -> String:
	return str(_current_item().get("answer", ""))


## The sentence with the correct word inserted, preserving the JSON case of the
## answer (Gym blanks are five underscores; Farm's three are handled too).
func _completed_sentence_for(item: Dictionary) -> String:
	var sentence: String = str(item.get("sentence", ""))
	var answer: String = str(item.get("answer", ""))
	return sentence.replace("_____", answer).replace("___", answer)


func _blank_token_index(item: Dictionary) -> int:
	var pieces: PackedStringArray = str(item.get("sentence", "")).split(" ", false)
	for index: int in pieces.size():
		if pieces[index].contains("_____") or pieces[index].contains("___"):
			return index
	return -1


## Unique missed answer words in first-missed order (review chips + completion line).
func _review_words() -> Array[String]:
	var out: Array[String] = []
	for word: Variant in missed:
		var clean: String = str(word)
		if not clean.is_empty() and not out.has(clean):
			out.append(clean)
	return out


func _remember_text() -> String:
	var text: String = str(step_data.get("remember", "")).strip_edges()
	return text if not text.is_empty() else REMEMBER_TEXT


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
	_star_count_label = null
	_item_label = null
	_board_prompt = null
	_speaker_button = null
	_sentence_tokens = null
	_completed_tokens = null
	_completed_placeholder = null
	_completed_label = null
	_feedback_label = null
	_audio_status = null
	_next_button = null
	_next_chevron = null
	_choice_buttons.clear()
	_choice_words.clear()
	_choice_fills.clear()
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
	elif review_intro:
		column.add_child(_build_review_intro())
	elif not started:
		column.add_child(_build_intro())
	else:
		column.add_child(_build_body())
	call_deferred("_capture_layout_metrics")
	call_deferred("_sync_gym_backdrop")
	call_deferred("_speak_prompt_if_needed")


# -----------------------------------------------------------------------------
# 3D gym presentation (shared Gym3DPresentation component; host wrappers only)
# -----------------------------------------------------------------------------

func _make_gym_presentation() -> void:
	_presentation = Gym3DPresentation.new()
	_presentation.name = "Gym3DBackdrop"
	add_child(_presentation)
	_presentation.build()


func _gym_avatars_should_show() -> bool:
	return started and not completed and not review_intro and not _compact() and not _portrait()


func _sync_gym_backdrop() -> void:
	if _presentation == null:
		return
	_presentation.set_avatars_visible(_gym_avatars_should_show())
	_presentation.sync_backdrop()


# -----------------------------------------------------------------------------
# Header
# -----------------------------------------------------------------------------

func _build_header() -> Control:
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

	row.add_child(_build_star_plaque())
	return board


## The star counter (first-try stars earned), top-right as in the reference.
func _build_star_plaque() -> Control:
	var plaque: PanelContainer = PanelContainer.new()
	plaque.name = "StarPlaque"
	plaque.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plaque.visible = not _portrait() and _layout_size().x >= 760.0
	var box: StyleBoxFlat = _plaque_box(Color(1.0, 0.97, 0.86), Color(0.82, 0.56, 0.12), 14)
	box.content_margin_left = UIKit.px(12.0)
	box.content_margin_right = UIKit.px(12.0)
	box.content_margin_top = UIKit.px(7.0)
	box.content_margin_bottom = UIKit.px(8.0)
	plaque.add_theme_stylebox_override("panel", box)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	plaque.add_child(row)

	var star: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_STAR,
		Vector2(UIKit.px(28.0), UIKit.px(28.0)))
	star.name = "StarIcon"
	star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(star)

	_star_count_label = UIKit.display_label("%d / %d" % [stars, maxi(items.size(), 1)], 19, WQColors.WOOD_DARK)
	_star_count_label.name = "StarCountLabel"
	_star_count_label.custom_minimum_size = Vector2(UIKit.px(64.0), 0.0)
	_star_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_star_count_label.add_theme_font_size_override("font_size", _fs(19, 15, 16))
	_star_count_label.add_theme_constant_override("outline_size", 0)
	row.add_child(_star_count_label)
	return plaque


func _refresh_header() -> void:
	if _star_count_label != null and is_instance_valid(_star_count_label):
		_star_count_label.text = "%d / %d" % [stars, maxi(items.size(), 1)]
	if _item_label != null and is_instance_valid(_item_label):
		_item_label.text = _item_text()


func _item_text() -> String:
	var total: int = maxi(items.size(), 1)
	if in_review:
		return "Review %d of %d" % [review_pos + 1, maxi(review_queue.size(), 1)]
	return "Item %d of %d" % [clampi(item_index + 1, 1, total), total]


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
	panel.custom_minimum_size = Vector2(UIKit.px(560.0 if _portrait() else 880.0), 0.0)
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.92), Color(0.27, 0.58, 0.30), 24)
	box.set_border_width_all(4)
	box.content_margin_left = UIKit.px(22.0)
	box.content_margin_right = UIKit.px(22.0)
	box.content_margin_top = UIKit.px(14.0)
	box.content_margin_bottom = UIKit.px(14.0)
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

	var step: Label = UIKit.display_label(STEP_TEXT, 32, WQColors.GREEN_DEEP)
	step.name = "IntroStepLabel"
	step.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	step.add_theme_font_size_override("font_size", _fs(32, 23, 26))
	step.add_theme_constant_override("outline_size", 0)
	column.add_child(step)

	var title: Label = UIKit.display_label(INTRO_TITLE_TEXT, 26, WQColors.WOOD_DARK)
	title.name = "IntroTitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", _fs(26, 19, 21))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)

	var subtitle: Label = UIKit.body_medium_label(TITLE_TEXT, 17, true, true)
	subtitle.name = "IntroSubtitleLabel"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_font_size_override("font_size", _fs(17, 14, 15))
	subtitle.add_theme_color_override("font_color", WQColors.GREEN_DEEP)
	subtitle.add_theme_constant_override("outline_size", 0)
	column.add_child(subtitle)

	var body_row: BoxContainer = VBoxContainer.new() if _portrait() else HBoxContainer.new()
	body_row.name = "IntroBodyRow"
	body_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	column.add_child(body_row)

	var left_column: VBoxContainer = VBoxContainer.new()
	left_column.name = "IntroLeftColumn"
	left_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_column.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	body_row.add_child(left_column)

	var welcome: Label = UIKit.body_medium_label(WELCOME_TEXT, 16, true, true)
	welcome.name = "WelcomeLabel"
	welcome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	welcome.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	welcome.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	welcome.add_theme_color_override("font_color", WQColors.INK)
	welcome.add_theme_constant_override("outline_size", 0)
	left_column.add_child(welcome)

	var objective: Label = UIKit.body_medium_label(OBJECTIVE_TEXT, 15, true, true)
	objective.name = "ObjectiveLabel"
	objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective.add_theme_font_size_override("font_size", _fs(15, 13, 14))
	objective.add_theme_color_override("font_color", WQColors.INK_SOFT)
	objective.add_theme_constant_override("outline_size", 0)
	left_column.add_child(objective)

	var chips: HBoxContainer = HBoxContainer.new()
	chips.name = "IntroWordChips"
	chips.alignment = BoxContainer.ALIGNMENT_CENTER
	chips.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	left_column.add_child(chips)
	for word: String in TARGET_WORDS:
		var fill: Color = _word_color(word)
		chips.add_child(_word_chip(word, "IntroChip_%s" % word,
			fill.lightened(0.45), fill.darkened(0.35), 17))

	var example: Label = UIKit.body_medium_label(EXAMPLE_TEXT, 16, true, true)
	example.name = "ExampleSentenceLabel"
	example.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	example.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	example.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	example.add_theme_color_override("font_color", WQColors.WOOD_DARK)
	example.add_theme_constant_override("outline_size", 0)
	left_column.add_child(example)

	var remember: Label = UIKit.body_medium_label("Remember: %s" % _remember_text(), 14, true, true)
	remember.name = "RememberLabel"
	remember.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	remember.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	remember.add_theme_font_size_override("font_size", _fs(14, 12, 13))
	remember.add_theme_color_override("font_color", WQColors.GREEN_DEEP)
	remember.add_theme_constant_override("outline_size", 0)
	left_column.add_child(remember)

	var right_column: VBoxContainer = VBoxContainer.new()
	right_column.name = "IntroInstructionsColumn"
	right_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_column.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	body_row.add_child(right_column)

	var rows: VBoxContainer = VBoxContainer.new()
	rows.name = "InstructionRows"
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	right_column.add_child(rows)
	for index: int in INSTRUCTIONS.size():
		rows.add_child(_instruction_row(index + 1, INSTRUCTIONS[index],
			INSTRUCTION_COLORS[index % INSTRUCTION_COLORS.size()]))

	var start: Button = _pill_button("START CHALLENGE", true, Vector2(280.0, 64.0))
	start.name = "StartButton"
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start.add_theme_font_size_override("font_size", _fs(22, 17, 19))
	start.tooltip_text = "Start Gym Sentence Builder"
	start.pressed.connect(_on_start_pressed)
	column.add_child(start)
	return centre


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
	main.add_child(_build_completed_panel())
	main.add_child(_build_footer())
	row.add_child(main)
	row.add_child(_build_flank("BoyFlank"))
	_refresh_item()
	return row


## Transparent layout reserver for one 3D character flank (the column of air
## beside the learning card where the presentation viewport's boy/girl rig
## stands). Draws nothing; its rect is what avatar placement unprojects onto.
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
		panel.custom_minimum_size = Vector2(UIKit.px(_lv(292.0, 246.0, 0.0)), 0.0)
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

	# Prompt plaque kept (hidden) for contract stability; the reference board has
	# no prompt strip and the instructions panel already states the task.
	var prompt_plaque: PanelContainer = PanelContainer.new()
	prompt_plaque.name = "PromptPlaque"
	prompt_plaque.visible = false
	prompt_plaque.add_theme_stylebox_override("panel", _plaque_box(
		Color(1.0, 0.88, 0.44), Color(0.62, 0.40, 0.08), 10))
	_board_prompt = UIKit.display_label("Choose the correct word to complete the sentence.", 16,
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

	var sentence_panel: PanelContainer = PanelContainer.new()
	sentence_panel.name = "SentencePanel"
	sentence_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sentence_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sentence_panel.custom_minimum_size = Vector2(0.0, UIKit.px(_lv(104.0, 82.0, 90.0)))
	var sentence_box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.95), Color(0.42, 0.70, 0.90), 16)
	sentence_box.set_border_width_all(3)
	sentence_box.content_margin_left = UIKit.px(14.0)
	sentence_box.content_margin_right = UIKit.px(14.0)
	sentence_box.content_margin_top = UIKit.px(8.0)
	sentence_box.content_margin_bottom = UIKit.px(9.0)
	sentence_panel.add_theme_stylebox_override("panel", sentence_box)
	word_row.add_child(sentence_panel)

	_sentence_tokens = HFlowContainer.new()
	_sentence_tokens.name = "SentenceTokens"
	_sentence_tokens.alignment = FlowContainer.ALIGNMENT_CENTER
	_sentence_tokens.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sentence_tokens.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_sentence_tokens.add_theme_constant_override("h_separation", int(round(UIKit.px(4.0))))
	_sentence_tokens.add_theme_constant_override("v_separation", int(round(UIKit.px(3.0))))
	sentence_panel.add_child(_sentence_tokens)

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
	_speaker_button.tooltip_text = "Hear the sentence"
	_speaker_button.add_theme_constant_override("icon_max_width",
		int(round(UIKit.px(_lv(74.0, 60.0, 66.0)))))
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		_speaker_button.add_theme_stylebox_override(state, _speaker_box(state))
	_speaker_button.pressed.connect(_on_speaker_pressed)
	word_row.add_child(_speaker_button)

	column.add_child(_build_choices_row())

	_feedback_label = UIKit.body_medium_label("", 18, true, true)
	_feedback_label.name = "FeedbackLabel"
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_label.custom_minimum_size = Vector2(0.0, UIKit.px(26.0))
	_feedback_label.add_theme_font_size_override("font_size", _fs(18, 15, 16))
	_feedback_label.add_theme_constant_override("outline_size", 0)
	column.add_child(_feedback_label)

	_audio_status = UIKit.body_medium_label(
		"Tap the speaker to hear the sentence, then choose the correct word.", 13, true, true)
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


func _build_choices_row() -> Control:
	var row: BoxContainer = VBoxContainer.new() if _portrait() else HBoxContainer.new()
	row.name = "ChoicesRow"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))

	var item: Dictionary = _current_item()
	var choices: Array = item.get("choices", []) as Array
	_choice_buttons.clear()
	_choice_words.clear()
	_choice_fills.clear()
	for index: int in choices.size():
		var word: String = str(choices[index])
		var fill: Color = CHOICE_FILLS[index % CHOICE_FILLS.size()]
		row.add_child(_build_choice_button(word, fill))
		_choice_words.append(word)
		_choice_fills.append(fill)
	if answered:
		_apply_locked_choices()
	return row


func _build_choice_button(word: String, fill: Color) -> Button:
	var button: Button = Button.new()
	button.name = "Choice_%s" % _norm(word)
	button.text = word
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(
		maxf(UIKit.px(_lv(150.0, 118.0, 150.0)), 88.0),
		maxf(UIKit.px(_lv(96.0, 84.0, 88.0)), 88.0))
	button.add_theme_font_override("font", UIKit.font_display_face())
	button.add_theme_font_size_override("font_size", _fs(38, 30, 34))
	for token: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_focus_color", "font_disabled_color"]:
		button.add_theme_color_override(token, WQColors.INK)
	button.tooltip_text = "Choose the word '%s'" % word
	_paint_choice(button, fill, "normal")
	button.pressed.connect(_on_choice_pressed.bind(word))
	PressFeedback.attach(button, 16, false)
	_choice_buttons.append(button)
	return button


# -----------------------------------------------------------------------------
# Completed sentence panel
# -----------------------------------------------------------------------------

## The "Complete and Read:" panel below the board: reserved height (no layout
## jump), gold pill straddling the top edge, placeholder until the item resolves.
func _build_completed_panel() -> Control:
	var root: Control = Control.new()
	root.name = "CompletedPanelRoot"
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.custom_minimum_size = Vector2(0.0, UIKit.px(_lv(92.0, 80.0, 88.0)))
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var panel: PanelContainer = PanelContainer.new()
	panel.name = "CompletedPanel"
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.offset_top = UIKit.px(14.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.95), Color(0.42, 0.70, 0.90), 14)
	box.set_border_width_all(3)
	box.content_margin_left = UIKit.px(14.0)
	box.content_margin_right = UIKit.px(14.0)
	box.content_margin_top = UIKit.px(22.0)
	box.content_margin_bottom = UIKit.px(9.0)
	panel.add_theme_stylebox_override("panel", box)
	root.add_child(panel)

	var column: VBoxContainer = VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	panel.add_child(column)

	_completed_tokens = HFlowContainer.new()
	_completed_tokens.name = "CompletedTokens"
	_completed_tokens.alignment = FlowContainer.ALIGNMENT_CENTER
	_completed_tokens.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_completed_tokens.add_theme_constant_override("h_separation", int(round(UIKit.px(4.0))))
	_completed_tokens.add_theme_constant_override("v_separation", int(round(UIKit.px(3.0))))
	column.add_child(_completed_tokens)

	_completed_placeholder = UIKit.body_medium_label(
		"Complete the sentence to read it here.", 15, true, true)
	_completed_placeholder.name = "CompletedPlaceholder"
	_completed_placeholder.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_completed_placeholder.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_completed_placeholder.add_theme_font_size_override("font_size", _fs(15, 13, 14))
	_completed_placeholder.add_theme_color_override("font_color", WQColors.INK_SOFT)
	_completed_placeholder.add_theme_constant_override("outline_size", 0)
	column.add_child(_completed_placeholder)

	var pill: PanelContainer = PanelContainer.new()
	pill.name = "CompletedPill"
	pill.anchor_left = 0.5
	pill.anchor_right = 0.5
	pill.anchor_top = 0.0
	pill.anchor_bottom = 0.0
	pill.offset_left = -UIKit.px(96.0)
	pill.offset_right = UIKit.px(96.0)
	pill.offset_top = 0.0
	pill.offset_bottom = UIKit.px(28.0)
	pill.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", _plaque_box(
		Color(1.0, 0.88, 0.44), Color(0.62, 0.40, 0.08), 12))
	root.add_child(pill)

	_completed_label = UIKit.display_label("Complete and Read:", 16, WQColors.WOOD_DARK)
	_completed_label.name = "CompletedLabel"
	_completed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_completed_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_completed_label.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	_completed_label.add_theme_constant_override("outline_size", 0)
	pill.add_child(_completed_label)
	return root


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
	_item_label = UIKit.display_label(_item_text(), 18, WQColors.WOOD_DARK)
	_item_label.name = "ItemLabel"
	_item_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_item_label.add_theme_font_size_override("font_size", _fs(18, 15, 16))
	_item_label.add_theme_constant_override("outline_size", 0)
	indicator_row.add_child(_item_label)
	row.add_child(indicator)

	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)

	_next_button = _pill_button("NEXT", true, Vector2(180.0, 72.0))
	_next_button.name = "NextButton"
	_next_button.add_theme_font_size_override("font_size", _fs(22, 17, 18))
	_next_button.visible = answered
	if answered:
		_next_button.text = _next_text()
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
	var item: Dictionary = _current_item()
	if item.is_empty():
		return
	_refresh_sentence(item)
	_refresh_completed_panel(item)
	if answered:
		_apply_locked_choices()
	_refresh_header()
	if _feedback_label != null and is_instance_valid(_feedback_label):
		_feedback_label.text = _feedback_text_value if answered else ""
		_feedback_label.add_theme_color_override("font_color",
			Color(0.16, 0.48, 0.18) if _feedback_good else Color(0.72, 0.18, 0.16))
	if _next_button != null and is_instance_valid(_next_button):
		_next_button.visible = answered
		if answered:
			_next_button.text = _next_text()
	if _audio_status != null and is_instance_valid(_audio_status) and last_audio_request.is_empty():
		_audio_status.text = "Tap the speaker to hear the sentence, then choose the correct word."


## The main sentence shows the blank line until the item resolves; once the
## correct sentence is revealed (correct tap or lockout), the inserted word
## takes the blank's place, highlighted like the CompletedPanel's target word.
func _refresh_sentence(item: Dictionary) -> void:
	if _sentence_tokens == null or not is_instance_valid(_sentence_tokens):
		return
	for child: Node in _sentence_tokens.get_children():
		_sentence_tokens.remove_child(child)
		child.queue_free()
	var revealed: bool = not displayed_sentence.is_empty()
	var shown: String = displayed_sentence if revealed else str(item.get("sentence", ""))
	var blank_index: int = _blank_token_index(item)
	var pieces: PackedStringArray = shown.split(" ", false)
	for piece_index: int in pieces.size():
		var token: String = pieces[piece_index]
		var is_last: bool = piece_index == pieces.size() - 1
		if revealed and piece_index == blank_index:
			var target_label: Label = Label.new()
			target_label.name = "TargetToken%d" % piece_index
			target_label.text = token if is_last else token + " "
			target_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			target_label.add_theme_font_override("font", UIKit.font_display_face())
			target_label.add_theme_font_size_override("font_size", _fs(34, 26, 30))
			target_label.add_theme_color_override("font_color", Color(0.72, 0.14, 0.14))
			var underline: StyleBoxFlat = _flat_box(
				Color(0.0, 0.0, 0.0, 0.0), Color(0.72, 0.14, 0.14), 0)
			underline.border_width_top = 0
			underline.border_width_left = 0
			underline.border_width_right = 0
			underline.border_width_bottom = 3
			underline.content_margin_left = UIKit.px(2.0)
			underline.content_margin_right = UIKit.px(2.0)
			underline.content_margin_top = 0.0
			underline.content_margin_bottom = UIKit.px(2.0)
			target_label.add_theme_stylebox_override("normal", underline)
			_sentence_tokens.add_child(target_label)
		elif not revealed and (token.contains("_____") or token.contains("___")):
			_sentence_tokens.add_child(_build_blank_wrapper(token, item, is_last))
		else:
			var label: Label = Label.new()
			label.name = "Token%d" % piece_index
			label.text = token if is_last else token + " "
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			label.add_theme_font_override("font", UIKit.font_display_face())
			label.add_theme_font_size_override("font_size", _fs(34, 26, 30))
			label.add_theme_color_override("font_color", WQColors.INK)
			_sentence_tokens.add_child(label)


## One flow item for the missing word: attached punctuation labels around a
## drawn continuous line whose width is measured from the correct answer at the
## sentence font size (clamped), so the blank fits the word it hides.
func _build_blank_wrapper(token: String, item: Dictionary, is_last: bool) -> Control:
	var core_at: int = token.find("_____")
	var core_len: int = 5
	if core_at < 0:
		core_at = token.find("___")
		core_len = 3
	var prefix: String = token.substr(0, core_at)
	var suffix: String = token.substr(core_at + core_len)
	var answer: String = str(item.get("answer", "")).strip_edges()
	var fs: int = _fs(34, 26, 30)
	var font: Font = UIKit.font_display_face()
	var measure_text: String = answer if not answer.is_empty() else "thank"
	var answer_w: float = font.get_string_size(measure_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, float(fs)).x
	var pad_total: float = roundf(0.47 * float(fs))
	var blank_w: float = clampf(answer_w + pad_total, 2.0 * float(fs), 3.35 * float(fs))

	var wrapper: HBoxContainer = HBoxContainer.new()
	wrapper.name = "BlankToken"
	wrapper.add_theme_constant_override("separation", 0)
	wrapper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not prefix.is_empty():
		wrapper.add_child(_blank_punct_label(prefix, fs))
	var blank: BlankLine = BlankLine.new()
	blank.name = "BlankLine"
	blank.answer_text = answer
	blank.font = font
	blank.font_size = fs
	blank.line_thickness = clampf(0.09 * float(fs), 2.0, 3.5)
	blank.custom_minimum_size = Vector2(blank_w, ceilf(font.get_height(float(fs))))
	blank.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	blank.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrapper.add_child(blank)
	var suffix_text: String = suffix + ("" if is_last else " ")
	if not suffix_text.strip_edges().is_empty() or not suffix.is_empty():
		wrapper.add_child(_blank_punct_label(suffix_text, fs))
	elif not is_last:
		wrapper.add_child(_blank_punct_label(" ", fs))
	return wrapper


func _blank_punct_label(text: String, fs: int) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", UIKit.font_display_face())
	label.add_theme_font_size_override("font_size", fs)
	label.add_theme_color_override("font_color", WQColors.INK)
	return label


func _refresh_completed_panel(item: Dictionary) -> void:
	if _completed_tokens == null or not is_instance_valid(_completed_tokens):
		return
	for child: Node in _completed_tokens.get_children():
		_completed_tokens.remove_child(child)
		child.queue_free()
	var revealed: bool = not displayed_sentence.is_empty()
	if _completed_placeholder != null and is_instance_valid(_completed_placeholder):
		_completed_placeholder.visible = not revealed
	if not revealed:
		return
	var blank_index: int = _blank_token_index(item)
	var pieces: PackedStringArray = displayed_sentence.split(" ", false)
	for piece_index: int in pieces.size():
		var token: String = pieces[piece_index]
		var label: Label = Label.new()
		label.name = "Token%d" % piece_index
		label.text = token if piece_index == pieces.size() - 1 else token + " "
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_override("font", UIKit.font_display_face())
		label.add_theme_font_size_override("font_size", _fs(34, 26, 30))
		if piece_index == blank_index:
			label.add_theme_color_override("font_color", Color(0.72, 0.14, 0.14))
			var underline: StyleBoxFlat = _flat_box(
				Color(0.0, 0.0, 0.0, 0.0), Color(0.72, 0.14, 0.14), 0)
			underline.border_width_top = 0
			underline.border_width_left = 0
			underline.border_width_right = 0
			underline.border_width_bottom = 3
			underline.content_margin_left = UIKit.px(2.0)
			underline.content_margin_right = UIKit.px(2.0)
			underline.content_margin_top = 0.0
			underline.content_margin_bottom = UIKit.px(2.0)
			label.add_theme_stylebox_override("normal", underline)
			label.name = "TargetToken%d" % piece_index
		else:
			label.add_theme_color_override("font_color", WQColors.INK)
		_completed_tokens.add_child(label)


func _set_feedback(text: String, good: bool) -> void:
	_feedback_text_value = text
	_feedback_good = good
	if _feedback_label != null and is_instance_valid(_feedback_label):
		_feedback_label.text = text
		_feedback_label.add_theme_color_override("font_color",
			Color(0.16, 0.48, 0.18) if good else Color(0.72, 0.18, 0.16))


func _next_text() -> String:
	if in_review:
		return "FINISH" if review_pos >= review_queue.size() - 1 else "NEXT"
	return "FINISH" if item_index >= items.size() - 1 else "NEXT"


func _show_next() -> void:
	if _next_button != null and is_instance_valid(_next_button):
		_next_button.visible = true
		_next_button.text = _next_text()


# -----------------------------------------------------------------------------
# Answering: first-try stars, retry to mastery, review of missed items
# -----------------------------------------------------------------------------

func _on_start_pressed() -> void:
	start_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	started = true
	item_index = 0
	answered = false
	displayed_sentence = ""
	_spoken_for_key = ""
	_rebuild()


func _on_speaker_pressed() -> void:
	if completed or review_intro or items.is_empty():
		return
	speaker_press_count += 1
	_speak_sentence(_spoken_text())


func _on_choice_pressed(word: String) -> void:
	choice_press_count += 1
	if not started or completed or review_intro or answered or items.is_empty():
		return
	if in_review:
		_on_review_choice_pressed(word)
		return
	var item: Dictionary = _current_item()
	if item.is_empty():
		return
	var answer: String = str(item.get("answer", ""))
	var idx: int = item_index
	var attempt: int = int(attempts_by_item.get(idx, 0)) + 1
	attempts_by_item[idx] = attempt
	submission_count += 1
	selected_word = word
	if _norm(word) == _norm(answer):
		answered = true
		last_correct = true
		displayed_sentence = _completed_sentence_for(item)
		if attempt == 1 and not awarded_items.has(idx):
			awarded_items[idx] = true
			stars += 1
			score = stars
			Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
			_set_feedback("Great job! You earned a star!", true)
		else:
			Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
			_set_feedback("Great job! You found it!", true)
		if not mastered_items.has(idx):
			mastered_items.append(idx)
		_apply_locked_choices()
		_refresh_sentence(item)
		_refresh_completed_panel(item)
		_refresh_header()
		_show_next()
		_speak_sentence(displayed_sentence)
	else:
		incorrect += 1
		if not missed_items.has(idx):
			missed_items.append(idx)
		var missed_word: String = _norm(answer)
		if not missed_word.is_empty() and not missed.has(missed_word):
			missed.append(missed_word)
		Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
		_lock_one_choice(word)
		if attempt >= _choice_words.size():
			answered = true
			last_correct = false
			displayed_sentence = _completed_sentence_for(item)
			_apply_locked_choices()
			_refresh_sentence(item)
			_refresh_completed_panel(item)
			_set_feedback("The word is '%s'. We will practice it again." % answer, false)
			_show_next()
		else:
			_set_feedback("Not quite. The missing word is '%s'. Try again!" % answer, false)


func _on_review_choice_pressed(word: String) -> void:
	var item: Dictionary = _current_item()
	if item.is_empty():
		return
	var answer: String = str(item.get("answer", ""))
	var idx: int = _current_index()
	var attempt: int = int(_review_attempts.get(idx, 0)) + 1
	_review_attempts[idx] = attempt
	submission_count += 1
	selected_word = word
	if _norm(word) == _norm(answer):
		answered = true
		last_correct = true
		displayed_sentence = _completed_sentence_for(item)
		Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
		_set_feedback("Great job! You practiced '%s'." % answer, true)
		_apply_locked_choices()
		_refresh_sentence(item)
		_refresh_completed_panel(item)
		_show_next()
		_speak_sentence(displayed_sentence)
	else:
		Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
		_lock_one_choice(word)
		if attempt >= _choice_words.size():
			_review_attempts[idx] = 0
			_relock_choices_for_retry()
			_set_feedback("Let's read it together. Try again! The word is '%s'." % answer, false)
		else:
			_set_feedback("Not quite. The missing word is '%s'. Try again!" % answer, false)


func _apply_locked_choices() -> void:
	var answer: String = _answer_word()
	for index: int in _choice_buttons.size():
		var button: Button = _choice_buttons[index]
		var choice: String = _choice_words[index]
		var kind: String = "plain"
		if _norm(choice) == _norm(answer):
			kind = "correct"
		elif _norm(choice) == _norm(selected_word):
			kind = "wrong"
		_paint_choice(button, _choice_fills[index], kind)
		button.disabled = true
		button.mouse_default_cursor_shape = Control.CURSOR_ARROW


func _lock_one_choice(word: String) -> void:
	for index: int in _choice_buttons.size():
		if _norm(_choice_words[index]) == _norm(word):
			_paint_choice(_choice_buttons[index], _choice_fills[index], "wrong")
			_choice_buttons[index].disabled = true
			_choice_buttons[index].mouse_default_cursor_shape = Control.CURSOR_ARROW
			return


func _relock_choices_for_retry() -> void:
	for index: int in _choice_buttons.size():
		_paint_choice(_choice_buttons[index], _choice_fills[index], "normal")
		_choice_buttons[index].disabled = false
		_choice_buttons[index].mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _on_next_pressed() -> void:
	if not answered or completed:
		return
	next_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if in_review:
		if last_correct and review_pos >= 0 and review_pos < review_queue.size():
			review_cleared += 1
			var cleared_idx: int = review_queue[review_pos]
			if not review_cleared_items.has(cleared_idx):
				review_cleared_items.append(cleared_idx)
			review_pos += 1
		if review_pos >= review_queue.size():
			_finish_mission()
			return
		_prepare_review_item()
		return
	if item_index >= items.size() - 1:
		if missed_items.is_empty():
			_finish_mission()
		else:
			review_queue = missed_items.duplicate()
			review_pos = 0
			review_intro = true
			_rebuild()
		return
	_prepare_main_item(item_index + 1)


func _prepare_main_item(idx: int) -> void:
	item_index = idx
	answered = false
	selected_word = ""
	last_correct = false
	displayed_sentence = ""
	_feedback_text_value = ""
	_spoken_for_key = ""
	_rebuild()


func _prepare_review_item() -> void:
	answered = false
	selected_word = ""
	last_correct = false
	displayed_sentence = ""
	_feedback_text_value = ""
	var idx: int = _current_index()
	_review_attempts[idx] = 0
	_spoken_for_key = ""
	_rebuild()


func _on_review_start_pressed() -> void:
	review_start_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	review_intro = false
	in_review = true
	review_pos = 0
	_prepare_review_item()


func _on_review_word_pressed(word: String) -> void:
	review_word_press_count += 1
	_speak_sentence(word)


# -----------------------------------------------------------------------------
# Audio: prompt sentence on load, speaker replay, completed sentence on correct.
# WordTrailAudio prefers a recording and falls back to platform TTS; a new request
# cleanly replaces the previous utterance, so speech never overlaps.
# -----------------------------------------------------------------------------

func _spoken_text() -> String:
	var item: Dictionary = _current_item()
	if item.is_empty():
		return ""
	if not displayed_sentence.is_empty():
		return displayed_sentence
	return str(item.get("sentence", ""))


func _speak_prompt_if_needed() -> void:
	if not started or completed or review_intro or items.is_empty():
		return
	var key: String = ("review:%d" % review_pos) if in_review else ("main:%d" % item_index)
	if _spoken_for_key == key:
		return
	_spoken_for_key = key
	_speak_sentence(_spoken_text())


func _speak_sentence(text: String) -> void:
	if text.is_empty():
		return
	# Stop any current utterance first (recording or TTS) so speech never overlaps.
	WordTrailAudio.stop()
	last_audio_request = text
	last_audio_ok = WordTrailAudio.speak_sentence(text)
	if _audio_status != null and is_instance_valid(_audio_status):
		if last_audio_ok:
			# Display-only: never show underscore glyphs in the status line
			# (the spoken request itself stays verbatim in last_audio_request).
			var display_text: String = text.replace("_____", "blank").replace("___", "blank")
			_audio_status.text = "Listen: %s" % display_text
		else:
			_audio_status.text = "Voice is not available here. Read it aloud together!"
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
# Review intro, completion, missing
# -----------------------------------------------------------------------------

func _build_review_intro() -> Control:
	var centre: CenterContainer = CenterContainer.new()
	centre.name = "ReviewCentre"
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centre.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var panel: PanelContainer = PanelContainer.new()
	panel.name = "ReviewPanel"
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
	column.add_theme_constant_override("separation", int(round(UIKit.px(7.0))))
	panel.add_child(column)

	var title: Label = UIKit.display_label("REVIEW MISSED WORDS", 30, WQColors.GREEN_DEEP)
	title.name = "ReviewTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", _fs(30, 22, 24))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)

	var message: Label = UIKit.body_medium_label(
		"Let's practice the words you missed. Tap a word to hear it, then tap START REVIEW.",
		16, true, true)
	message.name = "ReviewMessage"
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	message.add_theme_color_override("font_color", WQColors.INK)
	message.add_theme_constant_override("outline_size", 0)
	column.add_child(message)

	var words_row: HBoxContainer = HBoxContainer.new()
	words_row.name = "ReviewWordsRow"
	words_row.alignment = BoxContainer.ALIGNMENT_CENTER
	words_row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	column.add_child(words_row)
	for word: String in _review_words():
		words_row.add_child(_build_review_word_button(word))

	var count: Label = UIKit.body_medium_label(
		"%d challenge(s) to review" % review_queue.size(), 15, true, true)
	count.name = "ReviewCount"
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count.add_theme_font_size_override("font_size", _fs(15, 13, 14))
	count.add_theme_color_override("font_color", WQColors.INK_SOFT)
	count.add_theme_constant_override("outline_size", 0)
	column.add_child(count)

	var start_review: Button = _pill_button("START REVIEW", true, Vector2(240.0, 60.0))
	start_review.name = "ReviewStartButton"
	start_review.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start_review.add_theme_font_size_override("font_size", _fs(20, 16, 18))
	start_review.pressed.connect(_on_review_start_pressed)
	column.add_child(start_review)
	return centre


func _build_review_word_button(word: String) -> Button:
	var button: Button = Button.new()
	button.name = "ReviewWord_%s" % _norm(word)
	button.text = word
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size = Vector2(
		maxf(UIKit.px(110.0), 88.0), maxf(UIKit.px(56.0), 88.0))
	button.add_theme_font_override("font", UIKit.font_display_face())
	button.add_theme_font_size_override("font_size", _fs(24, 19, 21))
	for token: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_focus_color", "font_disabled_color"]:
		button.add_theme_color_override(token, WQColors.INK)
	var fill: Color = _word_color(word)
	_paint_choice(button, fill.lightened(0.35), "normal")
	button.tooltip_text = "Hear the word '%s'" % word
	button.pressed.connect(_on_review_word_pressed.bind(word))
	PressFeedback.attach(button, 13, false)
	return button


## Records the finished PLAY step through the canonical step4 flow: word-trail
## step record, session attempt (stars/unlock chain), competency, final save.
## The recorded correct count is first-try stars -- retry/review success after a
## miss never counts toward it.
func _finish_mission() -> void:
	completed = true
	in_review = false
	review_intro = false
	if not completion_recorded:
		completion_recorded = true
		GameState.record_word_trail_step(LOCATION_ID, STEP_ID, stars, items.size(), missed.duplicate())
		GameState.record_attempt(LOCATION_ID, stars, items.size())
		GameState.record_competency(COMPETENCY_CODE,
			float(stars) / float(maxi(items.size(), 1)))
		GameState.save_progress()
		Session1Audio.play_sfx(Session1Audio.KEY_COMPLETE)
	_rebuild()


func _build_completion() -> Control:
	var centre: CenterContainer = CenterContainer.new()
	centre.name = "CompletionCentre"
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centre.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var panel: PanelContainer = PanelContainer.new()
	panel.name = "CompletionPanel"
	panel.custom_minimum_size = Vector2(UIKit.px(580.0), 0.0)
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
	stars_row.name = "CompletionStarRow"
	stars_row.alignment = BoxContainer.ALIGNMENT_CENTER
	stars_row.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	column.add_child(stars_row)
	for index: int in 3:
		var star: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_STAR,
			Vector2(UIKit.px(54.0 - float(index) * 6.0), UIKit.px(54.0 - float(index) * 6.0)))
		star.name = "CompletionStar%d" % (index + 1)
		stars_row.add_child(star)

	var title: Label = UIKit.display_label("GREAT JOB, GYM HELPER!", 38, WQColors.GREEN_DEEP)
	title.name = "CompletionTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", _fs(38, 27, 30))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)

	var subtitle: Label = UIKit.body_medium_label(
		"You completed the Gym Sentence Builder!", 19, true, true)
	subtitle.name = "CompletionSubtitle"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_font_size_override("font_size", _fs(19, 15, 16))
	subtitle.add_theme_color_override("font_color", WQColors.INK_SOFT)
	subtitle.add_theme_constant_override("outline_size", 0)
	column.add_child(subtitle)

	var progress: Label = UIKit.display_label("%d / %d items completed" % [items.size(), items.size()], 22, WQColors.WOOD_DARK)
	progress.name = "CompletionProgress"
	progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	progress.add_theme_font_size_override("font_size", _fs(22, 17, 19))
	progress.add_theme_constant_override("outline_size", 0)
	column.add_child(progress)

	var stars_line: Label = UIKit.body_medium_label(
		"First-try stars: %d / %d" % [stars, items.size()], 19, true, true)
	stars_line.name = "CompletionStars"
	stars_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stars_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stars_line.add_theme_font_size_override("font_size", _fs(19, 15, 16))
	stars_line.add_theme_color_override("font_color", Color(0.55, 0.36, 0.08))
	stars_line.add_theme_constant_override("outline_size", 0)
	column.add_child(stars_line)

	var mastered_union: Dictionary = {}
	for mastered_idx: int in mastered_items:
		mastered_union[mastered_idx] = true
	for cleared_idx: int in review_cleared_items:
		mastered_union[cleared_idx] = true
	var total_mastered: int = mastered_union.size()
	var mastered_line: Label = UIKit.body_medium_label(
		"Mastered: %d / %d" % [total_mastered, items.size()], 18, true, true)
	mastered_line.name = "CompletionMastered"
	mastered_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mastered_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mastered_line.add_theme_font_size_override("font_size", _fs(18, 14, 15))
	mastered_line.add_theme_color_override("font_color", Color(0.16, 0.48, 0.18))
	mastered_line.add_theme_constant_override("outline_size", 0)
	column.add_child(mastered_line)

	var retry_line: Label = UIKit.body_medium_label(
		"Correct after retry: %d" % maxi(mastered_items.size() - stars, 0), 18, true, true)
	retry_line.name = "CompletionRetry"
	retry_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	retry_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	retry_line.add_theme_font_size_override("font_size", _fs(18, 14, 15))
	retry_line.add_theme_color_override("font_color", Color(0.72, 0.18, 0.16))
	retry_line.add_theme_constant_override("outline_size", 0)
	column.add_child(retry_line)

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

	var words: HBoxContainer = HBoxContainer.new()
	words.name = "CompletionWords"
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	column.add_child(words)
	for word: String in TARGET_WORDS:
		var fill: Color = _word_color(word)
		words.add_child(_word_chip(word, "CompletionChip_%s" % word,
			fill.lightened(0.35), fill.darkened(0.38), 19))

	var message: Label = UIKit.body_medium_label(
		"You completed sentences with her, she, said, thank, and you. Keep practicing your reading!",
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
	started = true
	item_index = 0
	answered = false
	completed = false
	completion_recorded = false
	in_review = false
	review_intro = false
	review_queue.clear()
	review_pos = 0
	review_cleared = 0
	review_cleared_items.clear()
	stars = 0
	score = 0
	incorrect = 0
	mastered_items.clear()
	missed.clear()
	missed_items.clear()
	attempts_by_item.clear()
	awarded_items.clear()
	_review_attempts.clear()
	submission_count = 0
	selected_word = ""
	last_correct = false
	displayed_sentence = ""
	_feedback_text_value = ""
	_spoken_for_key = ""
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
		"The Gym Sentence Builder could not be read. Please go back and try again.", 16, true, true)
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
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.24)
	box.shadow_size = 7
	box.shadow_offset = Vector2(0.0, 4.0)
	return box


## Round blue speaker control, as in Gym LEARN (the sound icon's own disc and
## white glyph read on top of the blue fill).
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


## Paints one choice button in a state. Live states derive from its pastel fill;
## "correct", "wrong" and "plain" are the locked looks, applied to every state so
## the verdict stays visible while the button is disabled.
func _paint_choice(button: Button, fill: Color, kind: String) -> void:
	if button == null or not is_instance_valid(button):
		return
	var face: Color = fill
	var edge: Color = CHOICE_EDGE
	var width: int = 4
	match kind:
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
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var state_face: Color = face
		var state_edge: Color = edge
		var state_width: int = width
		if kind == "normal":
			if state == "hover":
				state_face = face.lightened(0.06)
			elif state == "pressed" or state == "hover_pressed":
				state_face = face.darkened(0.10)
		var box: StyleBoxFlat = _flat_box(state_face, state_edge, 14)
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


func _word_color(word: String) -> Color:
	return WORD_COLORS.get(word.to_lower(), WQColors.CREAM_WARM) as Color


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


## Reserves room for the drawn chevron inside a pill button's text area.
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

## One continuous drawn blank line for the missing word: a rounded-end bar
## sitting on the text baseline, sized by the measured answer width (set by
## the factory in _build_blank_wrapper). Drawn, never underscore glyphs.
class BlankLine extends Control:
	var answer_text: String = ""
	var font: Font = null
	var font_size: int = 34
	var line_thickness: float = 3.0
	var line_colour: Color = Color(0.27, 0.15, 0.07)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		if font == null or size.x < 2.0 or size.y < 2.0:
			return
		var fs: float = float(font_size)
		var full_height: float = font.get_height(fs)
		var baseline: float = maxf(0.0, (size.y - full_height) * 0.5) \
			+ font.get_ascent(fs) + 0.07 * fs
		var r: float = line_thickness * 0.5
		var y: float = baseline + r
		draw_line(Vector2(r, y), Vector2(size.x - r, y), line_colour, line_thickness, true)
		draw_circle(Vector2(r, y), r, line_colour)
		draw_circle(Vector2(size.x - r, y), r, line_colour)


## A vector chevron for the navigation pill, drawn rather than typed so it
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
