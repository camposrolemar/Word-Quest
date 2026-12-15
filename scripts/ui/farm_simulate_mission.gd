class_name FarmSimulateMission
extends Control
## FARM / Activity 3 - SIMULATE: The Helpful Farm Mission.
##
## The dedicated Farm SIMULATE screen, opened from the Farm hub's SIMULATE card. Unlike
## EXPLORE (hear one word, tap it), SIMULATE works inside whole sentences, with two
## mechanics interleaved across the exact 20 items in `data/sessions/day_5_farm.json`
## (step3):
##
##   * find_sentence -- the complete sentence is shown and the learner taps the named
##     target word ("Find the word: they") among three choices;
##   * fill_blank -- the sentence is shown with a `___` blank and the learner chooses
##     the missing word; the correct word is inserted to complete the sentence.
##
## The target word is resolved per kind (`target` for find, `answer` for fill) and
## compared case-insensitively, while choice text keeps its JSON case (`We`, `They`)
## both on the buttons and in the completed sentence. One tap answers one item: the
## choices lock immediately, a wrong tap can never score, and either way the correctly
## completed sentence is shown and read aloud, with the speaker available to hear it
## again. The five target words (we, can, help, they, are) are kept distinct from the
## farm vocabulary (farm, crops, basket, workers) taught in the introduction.
##
## Completion records through the existing convention only:
##   GameState.record_word_trail_step("farm", "step3", score, 20, missed)
## It deliberately never calls record_attempt(), so finishing SIMULATE cannot award
## stars, complete the Farm location or unlock anything else.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")
const WQStyles = preload("res://scripts/ui/word_quest_styles.gd")
const WQColors = preload("res://resources/ui/theme/WordQuestColors.gd")
const WordTrailAudio = preload("res://scripts/ui/word_trail_audio.gd")
const Session1Audio = preload("res://scripts/ui/session1_audio.gd")
const FARM_BACKDROP = preload("res://scripts/ui/components/farm_storybook_backdrop.gd")
const FARM_CLUE = preload("res://scripts/ui/components/farm_clue_picture.gd")

const WORD_TRAIL_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"

const LOCATION_ID: String = "farm"
const STEP_ID: String = "step3"
const TOTAL_ITEMS: int = 20
const SESSION_TEXT: String = "SESSION 6: FARM"
const STEP_TEXT: String = "STEP 3 – SIMULATE"
const TITLE_TEXT: String = "The Helpful Farm Mission"
const BLANK: String = "___"

## The five high-frequency target words, in the curriculum's order.
const TARGET_WORDS: Array[String] = ["we", "can", "help", "they", "are"]

## Farm vocabulary introduced in the discussion. These are picture words, deliberately
## kept separate from the five target words above.
const FARM_VOCAB: Array[String] = ["farm", "crops", "basket", "workers"]

## The client's eight learner instructions, in their original sequence.
const INSTRUCTIONS: Array[String] = [
	"Listen to and read the sentence: They are ready to help.",
	"When the app asks, tap the target word: they, are, or help.",
	"Read the next sentence: We ___ help.",
	"Choose the missing word from the options to complete the sentence.",
	"Listen to the completed sentence and read it aloud.",
	"Look at the farm picture and identify the people who are helping.",
	"Practice the five target words: we, can, help, they, and are.",
	"If you make a mistake, try again.",
]

## The six short instructions on the gameplay panel, as in the reference layout.
const PANEL_INSTRUCTIONS: Array[String] = [
	"Read and listen to the sentence.",
	"Identify the target word or choose the missing word.",
	"Tap the correct word from the choices.",
	"Read the completed sentence aloud.",
	"Look at the picture and think about what is happening.",
	"Complete all 20 items.",
]

const INSTRUCTION_COLORS: Array[Color] = [
	Color(0.91, 0.35, 0.31),
	Color(0.28, 0.62, 0.90),
	Color(0.30, 0.68, 0.36),
	Color(0.95, 0.62, 0.18),
	Color(0.62, 0.40, 0.84),
	Color(0.90, 0.40, 0.62),
]

## Pastel faces for the three choice buttons, in presentation order (the reference
## screenshot's pink / yellow / blue pills). Colour follows position only; verdicts
## repaint green/coral after answering.
const CHOICE_FILLS: Array[Color] = [
	Color(0.98, 0.71, 0.79),
	Color(1.0, 0.88, 0.44),
	Color(0.56, 0.82, 1.0),
]

const CHOICE_EDGE: Color = Color(0.35, 0.20, 0.08)

## Fallbacks keep the introduction honest if a JSON field is ever missing; the shipped
## farm data carries all of them (and a test pins the loaded values).
const FALLBACK_DISCUSSION: String = "Discuss farm work and words connected to helping in the community. Briefly introduce farm-related vocabulary shown in the picture, such as farm, crops, basket, and workers, while keeping these vocabulary words separate from the five target high-frequency words."
const FALLBACK_QUESTIONS: Array[String] = [
	"Who is helping on the farm?",
	"What can the people do to help?",
]

## Set by a test harness so navigation can be exercised without leaving the tree.
static var suppress_navigation: bool = false

var items: Array[Dictionary] = []
var step_data: Dictionary = {}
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
var displayed_sentence: String = ""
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
var _sentence_tokens: HFlowContainer = null
var _feedback_label: Label = null
var _audio_status: Label = null
var _next_button: Button = null
var _choice_buttons: Array[Button] = []
var _choice_words: Array[String] = []
var _choice_fills: Array[Color] = []
var _speaker_tween: Tween = null
## The item whose prompt has already been spoken automatically, so a viewport resize
## rebuild never makes the app talk over itself.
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

## Reads the exact Farm SIMULATE sequence from the session JSON, in presentation order.
## The answer word is resolved per kind (`target` for find_sentence, `answer` for
## fill_blank) because the generic flow's answer-only lookup cannot score the find
## items. Choice text and the answer keep their JSON case for display and insertion;
## only comparisons are normalised. Returns an empty list -- and the screen shows an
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
		var kind: String = str(item.get("kind", "")).strip_edges()
		if kind != "find_sentence" and kind != "fill_blank":
			continue
		var sentence: String = str(item.get("sentence", "")).strip_edges()
		var answer: String = str(item.get("target", "")).strip_edges() \
			if kind == "find_sentence" else str(item.get("answer", "")).strip_edges()
		var raw_choices: Array = item.get("choices", []) as Array
		var choices: Array[String] = []
		for raw: Variant in raw_choices:
			choices.append(str(raw).strip_edges())
		if sentence.is_empty() or answer.is_empty() or choices.size() != 3:
			continue
		if not _choices_contain(choices, answer):
			push_error("[FarmSimulateMission] %s item answer '%s' is not among its choices." % [kind, answer])
		out.append({
			"kind": kind,
			"sentence": sentence,
			"choices": choices,
			"answer": answer,
		})
	if out.size() != TOTAL_ITEMS:
		push_error("[FarmSimulateMission] Farm SIMULATE expected %d items, got %d." % [TOTAL_ITEMS, out.size()])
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


func _answer_word() -> String:
	return str(_current_item().get("answer", ""))


func _is_find(item: Dictionary) -> bool:
	return str(item.get("kind", "")) == "find_sentence"


## The sentence with the correct word in place: unchanged for find items (already
## complete), the answer inserted preserving its JSON case for fill items.
func _completed_sentence_for(item: Dictionary) -> String:
	var sentence: String = str(item.get("sentence", ""))
	if _is_find(item):
		return sentence
	var answer: String = str(item.get("answer", ""))
	return sentence.replace(BLANK, answer)


## Index of the token carrying the blank in the raw fill_blank sentence, or -1.
func _blank_token_index(item: Dictionary) -> int:
	var pieces: PackedStringArray = str(item.get("sentence", "")).split(" ", false)
	for index: int in pieces.size():
		if pieces[index].contains(BLANK):
			return index
	return -1


func _discussion_text() -> String:
	var text: String = str(step_data.get("discussion", "")).strip_edges()
	return text if not text.is_empty() else FALLBACK_DISCUSSION


func _think_questions() -> Array[String]:
	var out: Array[String] = []
	var raw: Array = step_data.get("questions", []) as Array
	for entry: Variant in raw:
		var clean: String = str(entry).strip_edges()
		if not clean.is_empty():
			out.append(clean)
	if out.is_empty():
		out.append_array(FALLBACK_QUESTIONS)
	return out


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
	_sentence_tokens = null
	_feedback_label = null
	_audio_status = null
	_next_button = null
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
	call_deferred("_speak_prompt_if_needed")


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
# Introduction and discussion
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

	var title: Label = UIKit.display_label(TITLE_TEXT, 24, WQColors.WOOD_DARK)
	title.name = "IntroTitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", _fs(24, 18, 20))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)

	# Body in two columns on landscape (discussion + Think and Answer on the left,
	# the eight instructions on the right) so the whole introduction -- START button
	# included -- fits the 720p screen without scrolling. Portrait stacks the columns.
	var body_row: BoxContainer = VBoxContainer.new() if _portrait() else HBoxContainer.new()
	body_row.name = "IntroBodyRow"
	body_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	column.add_child(body_row)

	var left_column: VBoxContainer = VBoxContainer.new()
	left_column.name = "IntroLeftColumn"
	left_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_column.add_theme_constant_override("separation", int(round(UIKit.px(7.0))))
	body_row.add_child(left_column)

	var right_column: VBoxContainer = VBoxContainer.new()
	right_column.name = "IntroInstructionsColumn"
	right_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_column.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	body_row.add_child(right_column)

	# Discussion: helping on the farm, with the picture vocabulary kept separate from
	# the five target words and the two example sentences the mission works with.
	var discussion_panel: PanelContainer = PanelContainer.new()
	discussion_panel.name = "DiscussionPanel"
	discussion_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	discussion_panel.add_theme_stylebox_override("panel", _flat_box(
		Color(0.93, 0.97, 0.90), Color(0.27, 0.58, 0.30), 14))
	var discussion_column: VBoxContainer = VBoxContainer.new()
	discussion_column.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	discussion_panel.add_child(discussion_column)

	var discussion_title: Label = UIKit.display_label("Talk About It: Helping on the Farm", 17, WQColors.GREEN_DEEP)
	discussion_title.name = "DiscussionTitle"
	discussion_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	discussion_title.add_theme_font_size_override("font_size", _fs(17, 14, 15))
	discussion_title.add_theme_constant_override("outline_size", 0)
	discussion_column.add_child(discussion_title)

	var discussion_text: Label = UIKit.body_medium_label(_discussion_text(), 14, true, true)
	discussion_text.name = "DiscussionText"
	discussion_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	discussion_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	discussion_text.add_theme_font_size_override("font_size", _fs(14, 12, 13))
	discussion_text.add_theme_color_override("font_color", WQColors.INK)
	discussion_text.add_theme_constant_override("outline_size", 0)
	discussion_column.add_child(discussion_text)

	discussion_column.add_child(_chip_group("FarmVocabTitle", "Farm words to know:", FARM_VOCAB,
		Color(0.93, 0.97, 0.90), Color(0.27, 0.58, 0.30), "FarmVocab"))
	discussion_column.add_child(_chip_group("TargetWordsTitle", "Our five target words:", TARGET_WORDS,
		Color(1.0, 0.88, 0.44), Color(0.62, 0.40, 0.08), "TargetWord"))

	var example1: Label = UIKit.body_medium_label("They are ready to help.", 16, true, true)
	example1.name = "ExampleSentence1"
	example1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	example1.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	example1.add_theme_color_override("font_color", WQColors.WOOD_DARK)
	example1.add_theme_constant_override("outline_size", 0)
	discussion_column.add_child(example1)

	var example2: Label = UIKit.body_medium_label("We can help.", 16, true, true)
	example2.name = "ExampleSentence2"
	example2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	example2.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	example2.add_theme_color_override("font_color", WQColors.WOOD_DARK)
	example2.add_theme_constant_override("outline_size", 0)
	discussion_column.add_child(example2)
	left_column.add_child(discussion_panel)

	# Think and Answer reflection questions about the farm picture.
	var think_panel: PanelContainer = PanelContainer.new()
	think_panel.name = "ThinkAnswerPanel"
	think_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	think_panel.add_theme_stylebox_override("panel", _flat_box(
		Color(1.0, 0.97, 0.86), Color(0.82, 0.56, 0.12), 14))
	var think_column: VBoxContainer = VBoxContainer.new()
	think_column.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	think_panel.add_child(think_column)

	var think_title: Label = UIKit.display_label("Think and Answer:", 17, WQColors.WOOD_DARK)
	think_title.name = "ThinkAnswerTitle"
	think_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	think_title.add_theme_font_size_override("font_size", _fs(17, 14, 15))
	think_title.add_theme_constant_override("outline_size", 0)
	think_column.add_child(think_title)

	var questions: Array[String] = _think_questions()
	for q_index: int in questions.size():
		var question: Label = UIKit.body_medium_label(
			"%d. %s" % [q_index + 1, questions[q_index]], 15, true, true)
		question.name = "ThinkQuestion%d" % (q_index + 1)
		question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		question.add_theme_font_size_override("font_size", _fs(15, 13, 14))
		question.add_theme_color_override("font_color", WQColors.INK)
		question.add_theme_constant_override("outline_size", 0)
		think_column.add_child(question)
	left_column.add_child(think_panel)

	var rows: VBoxContainer = VBoxContainer.new()
	rows.name = "InstructionRows"
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	right_column.add_child(rows)
	for index: int in INSTRUCTIONS.size():
		var colour: Color = INSTRUCTION_COLORS[index % INSTRUCTION_COLORS.size()]
		rows.add_child(_instruction_row(index + 1, INSTRUCTIONS[index], colour, 15))

	var start: Button = _pill_button("START SIMULATION", true, Vector2(280.0, 64.0))
	start.name = "StartButton"
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start.add_theme_font_size_override("font_size", _fs(22, 17, 19))
	start.tooltip_text = "Start The Helpful Farm Mission"
	start.pressed.connect(_on_start_pressed)
	column.add_child(start)
	return centre


func _chip_group(title_name: String, title_text: String, words: Array[String],
		fill: Color, edge: Color, chip_prefix: String) -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))

	var title: Label = UIKit.body_medium_label(title_text, 13, true, true)
	title.name = title_name
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", _fs(13, 11, 12))
	title.add_theme_color_override("font_color", WQColors.WOOD_DARK)
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)

	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	column.add_child(row)
	for word: String in words:
		row.add_child(_word_chip(word, "%s_%s" % [chip_prefix, word], fill, edge))
	return column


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


func _instruction_row(number: int, text: String, colour: Color, base_size: int) -> Control:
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

	var label: Label = UIKit.body_medium_label(text, base_size, true, true)
	label.name = "InstructionText%d" % number
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", _fs(base_size, 13, 14))
	label.add_theme_color_override("font_color", WQColors.INK)
	label.add_theme_constant_override("outline_size", 0)
	row.add_child(label)
	return row


# -----------------------------------------------------------------------------
# Gameplay
# -----------------------------------------------------------------------------

func _build_playing() -> Control:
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
	main.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	main.add_child(_build_mission_board())
	row.add_child(main)
	return row


func _build_instructions_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "InstructionsPanel"
	if _portrait():
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		panel.custom_minimum_size = Vector2(UIKit.px(292.0), 0.0)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.91), Color(0.27, 0.58, 0.30), 18)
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
	var title: Label = UIKit.display_label("Instructions:", 20, WQColors.GREEN_DEEP)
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
	for index: int in PANEL_INSTRUCTIONS.size():
		rows.add_child(_instruction_row(index + 1, PANEL_INSTRUCTIONS[index],
			INSTRUCTION_COLORS[index % INSTRUCTION_COLORS.size()], 14))

	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(spacer)
	column.add_child(_build_farm_picture())
	return panel


## The cooperation picture: two children helping in the vegetable garden, drawn by
## the shared FarmCluePicture component. It supports comprehension -- the words on the
## board always carry the question.
func _build_farm_picture() -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	column.name = "FarmPictureColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var frame: PanelContainer = PanelContainer.new()
	frame.name = "FarmPictureFrame"
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.custom_minimum_size = Vector2(UIKit.px(260.0), UIKit.px(_lv(150.0, 116.0, 140.0)))
	var frame_box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.93), Color(0.36, 0.60, 0.26), 14)
	frame_box.set_border_width_all(3)
	frame_box.content_margin_left = UIKit.px(4.0)
	frame_box.content_margin_right = UIKit.px(4.0)
	frame_box.content_margin_top = UIKit.px(4.0)
	frame_box.content_margin_bottom = UIKit.px(4.0)
	frame.add_theme_stylebox_override("panel", frame_box)
	column.add_child(frame)

	var picture: Control = FARM_CLUE.new() as Control
	picture.name = "FarmPicture"
	picture.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.set("kind", "garden_helpers")
	frame.add_child(picture)

	var caption: PanelContainer = PanelContainer.new()
	caption.name = "FarmPictureCaption"
	caption.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	caption.add_theme_stylebox_override("panel", _plaque_box(
		Color(0.24, 0.55, 0.28), Color(0.14, 0.38, 0.18), 9))
	var caption_label: Label = UIKit.display_label("THE CHILDREN ARE HELPING!", 11, Color(1.0, 0.98, 0.90))
	caption_label.name = "FarmPictureCaptionLabel"
	caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption_label.add_theme_font_size_override("font_size", _fs(11, 10, 10))
	caption_label.add_theme_constant_override("outline_size", 0)
	caption.add_child(caption_label)
	column.add_child(caption)
	return column


func _build_mission_board() -> Control:
	var board: PanelContainer = PanelContainer.new()
	board.name = "MissionBoard"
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

	column.add_child(_build_prompt_row())
	column.add_child(_build_sentence_panel())
	column.add_child(_build_choices_row())

	_feedback_label = UIKit.body_medium_label("", 20, true, true)
	_feedback_label.name = "FeedbackLabel"
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_label.custom_minimum_size = Vector2(0.0, UIKit.px(34.0))
	_feedback_label.add_theme_font_size_override("font_size", _fs(20, 16, 17))
	_feedback_label.add_theme_constant_override("outline_size", 0)
	if answered:
		_feedback_label.text = _feedback_text()
		_feedback_label.add_theme_color_override("font_color",
			Color(0.16, 0.48, 0.18) if last_correct else Color(0.72, 0.18, 0.16))
	column.add_child(_feedback_label)
	column.add_child(_build_footer())
	return board


func _prompt_text_for(item: Dictionary) -> String:
	if _is_find(item):
		return "Find the word: \"%s\"." % str(item.get("answer", ""))
	return "Choose the correct word to complete the sentence."


func _build_prompt_row() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "PromptRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))

	var plaque: PanelContainer = PanelContainer.new()
	plaque.name = "PromptPlaque"
	plaque.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plaque.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plaque.add_theme_stylebox_override("panel", _plaque_box(
		Color(1.0, 0.88, 0.44), Color(0.62, 0.40, 0.08), 12))
	var plaque_row: HBoxContainer = HBoxContainer.new()
	plaque_row.alignment = BoxContainer.ALIGNMENT_CENTER
	plaque_row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	plaque.add_child(plaque_row)
	var prompt_icon: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_ACTIVITY_SENTENCE,
		Vector2(UIKit.px(26.0), UIKit.px(26.0)))
	prompt_icon.name = "PromptIcon"
	prompt_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plaque_row.add_child(prompt_icon)
	_board_prompt = UIKit.display_label(_prompt_text_for(_current_item()), 20, WQColors.WOOD_DARK)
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
	_speaker_button.tooltip_text = "Hear the sentence"
	_speaker_button.add_theme_constant_override("icon_max_width",
		int(round(UIKit.px(_lv(66.0, 52.0, 58.0)))))
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		_speaker_button.add_theme_stylebox_override(state, _speaker_box(state))
	_speaker_button.pressed.connect(_on_speaker_pressed)
	row.add_child(_speaker_button)
	return row


func _build_sentence_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "SentencePanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(0.0, UIKit.px(_lv(96.0, 78.0, 84.0)))
	var sentence_box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.95), Color(0.62, 0.40, 0.08), 16)
	sentence_box.set_border_width_all(3)
	sentence_box.content_margin_left = UIKit.px(14.0)
	sentence_box.content_margin_right = UIKit.px(14.0)
	sentence_box.content_margin_top = UIKit.px(8.0)
	sentence_box.content_margin_bottom = UIKit.px(9.0)
	panel.add_theme_stylebox_override("panel", sentence_box)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	panel.add_child(row)
	var accent: ColorRect = ColorRect.new()
	accent.name = "SentenceAccent"
	accent.color = Color(0.31, 0.62, 0.31)
	accent.custom_minimum_size = Vector2(UIKit.px(4.0), 0.0)
	accent.size_flags_vertical = Control.SIZE_EXPAND_FILL
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(accent)

	_sentence_tokens = HFlowContainer.new()
	_sentence_tokens.name = "SentenceTokens"
	_sentence_tokens.alignment = FlowContainer.ALIGNMENT_CENTER
	_sentence_tokens.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sentence_tokens.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_sentence_tokens.add_theme_constant_override("h_separation", int(round(UIKit.px(4.0))))
	_sentence_tokens.add_theme_constant_override("v_separation", int(round(UIKit.px(3.0))))
	row.add_child(_sentence_tokens)
	_refresh_sentence()
	return panel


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
		maxf(UIKit.px(150.0), 88.0), maxf(UIKit.px(_lv(96.0, 80.0, 84.0)), 88.0))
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


func _build_footer() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "Footer"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))

	_audio_status = UIKit.body_medium_label(
		"Tap the speaker to hear the sentence.", 13, true, true)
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
	if answered and item_index >= items.size() - 1:
		_next_button.text = "FINISH"
	_next_button.pressed.connect(_on_next_pressed)
	row.add_child(_next_button)
	return row


# -----------------------------------------------------------------------------
# Sentence rendering
# -----------------------------------------------------------------------------

## Paints the sentence token by token. Before answering a fill_blank item the blank
## shows as an obvious gold "_____" chip; after answering, the completed sentence is
## shown with the inserted/found word highlighted (the blank position for fill items,
## the target token for find items).
func _refresh_sentence() -> void:
	if _sentence_tokens == null or not is_instance_valid(_sentence_tokens):
		return
	for child: Node in _sentence_tokens.get_children():
		_sentence_tokens.remove_child(child)
		child.queue_free()
	var item: Dictionary = _current_item()
	if item.is_empty():
		return
	var shown: String = displayed_sentence if answered and not displayed_sentence.is_empty() \
		else str(item.get("sentence", ""))
	var pieces: PackedStringArray = shown.split(" ", false)
	var answer: String = _norm(str(item.get("answer", "")))
	var blank_index: int = _blank_token_index(item)
	for piece_index: int in pieces.size():
		var token: String = pieces[piece_index]
		var label: Label = Label.new()
		label.name = "Token%d" % piece_index
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_override("font", UIKit.font_display_face())
		label.add_theme_font_size_override("font_size", _fs(34, 26, 30))
		if token.contains(BLANK):
			label.name = "BlankToken"
			label.text = "_____"
			label.add_theme_color_override("font_color", WQColors.WOOD_DARK)
			var blank_box: StyleBoxFlat = _flat_box(
				Color(1.0, 0.92, 0.62), Color(0.82, 0.56, 0.12), 10)
			blank_box.set_border_width_all(2)
			blank_box.content_margin_left = UIKit.px(10.0)
			blank_box.content_margin_right = UIKit.px(10.0)
			blank_box.content_margin_top = UIKit.px(2.0)
			blank_box.content_margin_bottom = UIKit.px(4.0)
			label.add_theme_stylebox_override("normal", blank_box)
		else:
			label.text = token if piece_index == pieces.size() - 1 else token + " "
			var highlighted: bool = false
			if answered and not _is_find(item) and piece_index == blank_index:
				highlighted = true
			elif answered and _is_find(item) and _core_word(token) == answer:
				highlighted = true
			if highlighted:
				label.name = "TargetToken%d" % piece_index
				label.add_theme_color_override("font_color",
					Color(0.16, 0.45, 0.16) if last_correct else Color(0.72, 0.18, 0.16))
				var highlight: StyleBoxFlat = _flat_box(
					Color(0.78, 0.93, 0.76) if last_correct else Color(1.0, 0.85, 0.62),
					Color(0.27, 0.58, 0.30) if last_correct else Color(0.82, 0.56, 0.12), 9)
				highlight.set_border_width_all(2)
				highlight.content_margin_left = UIKit.px(6.0)
				highlight.content_margin_right = UIKit.px(6.0)
				highlight.content_margin_top = UIKit.px(2.0)
				highlight.content_margin_bottom = UIKit.px(3.0)
				label.add_theme_stylebox_override("normal", highlight)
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


# -----------------------------------------------------------------------------
# Answering
# -----------------------------------------------------------------------------

func _on_start_pressed() -> void:
	start_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	started = true
	item_index = 0
	answered = false
	displayed_sentence = ""
	_spoken_for_index = -1
	_rebuild()


func _on_speaker_pressed() -> void:
	if completed or items.is_empty():
		return
	speaker_press_count += 1
	_speak_sentence(_spoken_text())


## What the speaker reads: the raw sentence before answering (a fill blank is heard
## as "blank" by the audio helper), the correctly completed sentence afterwards.
func _spoken_text() -> String:
	var item: Dictionary = _current_item()
	if item.is_empty():
		return ""
	if answered:
		return _completed_sentence_for(item)
	return str(item.get("sentence", ""))


func _feedback_text() -> String:
	var item: Dictionary = _current_item()
	var answer: String = str(item.get("answer", ""))
	if last_correct:
		if _is_find(item):
			return "Correct! The target word is '%s'." % answer
		return "Correct! The sentence is now: %s" % _completed_sentence_for(item)
	if _is_find(item):
		return "That word is '%s'. The target word is '%s'." % [selected_word, answer]
	return "That word is '%s'. The correct sentence is: %s" % [selected_word, _completed_sentence_for(item)]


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
	var answer: String = str(item.get("answer", ""))
	last_correct = _norm(word) == _norm(answer)
	if last_correct:
		score += 1
	else:
		incorrect += 1
		var missed_word: String = _norm(answer)
		if not missed.has(missed_word):
			missed.append(missed_word)

	# Show the correctly completed sentence in both outcomes, then read it aloud. The
	# speaker stays live after answering so the learner can hear it again and practice.
	displayed_sentence = _completed_sentence_for(item)
	_spoken_for_index = item_index
	_apply_locked_choices()
	_refresh_sentence()

	if _feedback_label != null and is_instance_valid(_feedback_label):
		_feedback_label.text = _feedback_text()
		_feedback_label.add_theme_color_override("font_color",
			Color(0.16, 0.48, 0.18) if last_correct else Color(0.72, 0.18, 0.16))
	if _next_button != null and is_instance_valid(_next_button):
		_next_button.visible = true
		_next_button.text = "FINISH" if item_index >= items.size() - 1 else "NEXT"

	_refresh_header()
	Session1Audio.play_sfx(Session1Audio.KEY_CORRECT if last_correct else Session1Audio.KEY_INCORRECT)
	_speak_sentence(displayed_sentence)


## Paints every choice for its locked verdict and disables it: the answer green, a
## wrong selection coral, everything else plain. Also used on rebuild so a resized
## answered screen keeps its verdicts.
func _apply_locked_choices() -> void:
	var answer: String = _answer_word()
	for index: int in _choice_buttons.size():
		var button: Button = _choice_buttons[index]
		var choice: String = _choice_words[index]
		var fill: Color = _choice_fills[index]
		var kind: String = "plain"
		if _norm(choice) == _norm(answer):
			kind = "correct"
		elif _norm(choice) == _norm(selected_word):
			kind = "wrong"
		_paint_choice(button, fill, kind)
		button.disabled = true
		button.mouse_default_cursor_shape = Control.CURSOR_ARROW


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
	displayed_sentence = ""
	_spoken_for_index = -1
	_rebuild()


# -----------------------------------------------------------------------------
# Audio: prompt sentence on load, speaker replay, completed sentence after answering.
# WordTrailAudio prefers a recording and falls back to platform text-to-speech; either
# way a new request cleanly replaces the previous utterance, so speech never overlaps.
# -----------------------------------------------------------------------------

func _speak_prompt_if_needed() -> void:
	if not started or completed or items.is_empty():
		return
	if _spoken_for_index == item_index:
		return
	_spoken_for_index = item_index
	_speak_sentence(_spoken_text())


func _speak_sentence(text: String) -> void:
	if text.is_empty():
		return
	last_audio_request = text
	last_audio_ok = WordTrailAudio.speak_sentence(text)
	if _audio_status != null and is_instance_valid(_audio_status):
		if last_audio_ok:
			_audio_status.text = "Listen: %s" % text
		else:
			_audio_status.text = "Voice is not available here. Read the sentence aloud together!"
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

## Records the finished SIMULATE step through the canonical word-trail record. Step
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

	var title: Label = UIKit.display_label("SIMULATION COMPLETED!", 40, WQColors.GREEN_DEEP)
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
		"Wonderful! You found the target words and completed the sentences. Great helping on the farm!",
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
	displayed_sentence = ""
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
		"The Farm simulation could not be read. Please go back and try again.", 16, true, true)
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


## Paints one choice button in a state. Live states derive from its pastel fill;
## "correct", "wrong" and "plain" are the locked looks shown after an answer, applied
## to every state so the verdict stays visible while the button is disabled.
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
