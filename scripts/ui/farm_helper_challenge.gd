class_name FarmHelperChallenge
extends Control
## FARM / Activity 4 - PLAY: The Helpful Farm Mission - Farm Helper Challenge.
##
## The dedicated Farm PLAY screen, opened from the Farm hub's PLAY card. It runs the
## exact 20-item assessment in `data/sessions/day_5_farm.json` (step4), in the supplied
## order and with the supplied choices:
##
##   * tap the word          - items 1-5  (listen_choice: the requested word is shown)
##   * find the word         - items 6-10 (find_sentence: tap the target inside a sentence)
##   * complete the sentence - items 11-16 (fill_blank)
##   * mixed challenge       - items 17-20 (find + fill, exactly as supplied)
##
## Assessment rules:
##   * one seed is awarded per item, and only when the very first attempt is correct;
##     a retry can still complete the item but never earns another seed;
##   * a wrong tap is gentle: the tapped card is locked, the item stays open for another
##     attempt, and the correct answer is not revealed while the learner can still try;
##   * an item that needed a retry is collected into the missed-word review list.
##
## After the 20 initial items, if anything was missed the learner sees a REVIEW MISSED
## WORDS card (each word can be heard), then works through the missed challenges again.
## A review item leaves the queue only after it is answered correctly, and the review
## never awards seeds, so the maximum first-pass reward stays 20.
##
## Progression follows the existing Farm PLAY convention:
##   GameState.record_word_trail_step("farm", "step4", seeds, 20, missed)
##   GameState.record_attempt("farm", seeds, 20)
##   GameState.record_competency("EN3VWK-I-1", seeds / 20)
## record_attempt() is the same call the shipped step4 flow makes; it is the existing
## path that awards stars and opens the next location. LEARN, EXPLORE and SIMULATE are
## never touched: their records live under their own step ids.
##
## Content is data, not code: every item, choice and answer comes from the session JSON.
## The screen only decides how to present and score it.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")
const WQStyles = preload("res://scripts/ui/word_quest_styles.gd")
const WQColors = preload("res://resources/ui/theme/WordQuestColors.gd")
const WordTrailAudio = preload("res://scripts/ui/word_trail_audio.gd")
const Session1Audio = preload("res://scripts/ui/session1_audio.gd")
const FARM_BACKDROP = preload("res://scripts/ui/components/farm_storybook_backdrop.gd")

const WORD_TRAIL_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"

const LOCATION_ID: String = "farm"
const STEP_ID: String = "step4"
const TOTAL_ITEMS: int = 20
const COMPETENCY_CODE: String = "EN3VWK-I-1"
const SESSION_TEXT: String = "SESSION 6: FARM"
const STEP_TEXT: String = "STEP 4 – PLAY"
const TITLE_TEXT: String = "The Helpful Farm Mission"
const CHALLENGE_TEXT: String = "Can you answer the questions correctly and collect seed icons? Read carefully, do your best, and help Jelian complete the farm mission!"
const REMEMBER_TEXT: String = "Read carefully and use the target words we, can, help, they, and are."
const BLANK: String = "___"

## The five high-frequency target words, in the curriculum's order.
const TARGET_WORDS: Array[String] = ["we", "can", "help", "they", "are"]

## One identity colour per target word, shared with the Farm LEARN screen.
const WORD_COLORS: Dictionary = {
	"we": Color(1.0, 0.72, 0.36),
	"can": Color(0.56, 0.82, 1.0),
	"help": Color(1.0, 0.88, 0.40),
	"they": Color(1.0, 0.66, 0.79),
	"are": Color(0.78, 0.67, 1.0),
}

## The six learner instructions, in the client's own wording.
const INSTRUCTIONS: Array[String] = [
	"Tap the Word: Read the word and tap the requested word, such as can.",
	"Find the Word: Read the sentence and tap the target word, such as are.",
	"Complete the Sentence: Choose the correct word to complete We ___ help.",
	"Earn Rewards: Get one seed icon for every correct answer.",
	"Review Missed Words: Practice the words you answered incorrectly.",
	"Continue until you finish all the challenges.",
]

const INSTRUCTION_COLORS: Array[Color] = [
	Color(0.91, 0.35, 0.31),
	Color(0.28, 0.62, 0.90),
	Color(0.30, 0.68, 0.36),
	Color(0.95, 0.62, 0.18),
	Color(0.62, 0.40, 0.84),
	Color(0.90, 0.40, 0.62),
]

## Pastel faces for the three choice cards, in presentation order (the reference's
## pink / yellow / blue cards). Colour follows position only; verdicts repaint them.
const CHOICE_FILLS: Array[Color] = [
	Color(0.98, 0.71, 0.79),
	Color(1.0, 0.88, 0.44),
	Color(0.56, 0.82, 1.0),
]
const CHOICE_EDGE: Color = Color(0.35, 0.20, 0.08)

## Set by a test harness so navigation can be exercised without leaving the tree.
static var suppress_navigation: bool = false

# --- public, test-facing state ------------------------------------------------
var items: Array[Dictionary] = []
var step_data: Dictionary = {}
var started: bool = false
var item_index: int = 0
## True only once the current item has been answered correctly (NEXT is allowed).
var answered: bool = false
var completed: bool = false
var completion_recorded: bool = false
## Seeds earned on first attempts; also the score recorded for the PLAY step.
var seeds: int = 0
var score: int = 0
var incorrect: int = 0
## Unique target words that needed a retry, in first-missed order.
var missed: Array[String] = []
## The challenge indices that needed a retry, in first-missed order.
var missed_items: Array[int] = []
## Challenges still waiting for a correct answer in the review round.
var review_queue: Array[int] = []
var review_intro: bool = false
var in_review: bool = false
var review_total: int = 0
var review_cleared: int = 0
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
var review_start_press_count: int = 0
var review_word_press_count: int = 0
## Attempts per challenge in the initial pass, keyed by item index.
var attempts_by_item: Dictionary = {}
var awarded_items: Dictionary = {}
var layout_metrics: Dictionary = {}

# --- private state ------------------------------------------------------------
var _review_attempts: Dictionary = {}
var _progress_label: Label = null
var _progress_bar: ProgressBar = null
var _seed_count_label: Label = null
var _seed_plaque: Control = null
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
var _character_viewport: SubViewport = null
var _character_avatar: Player3D = null
var _fx_layer: Control = null
## The item whose prompt has already been spoken automatically, so a resize
## rebuild never makes the app talk over itself.
var _spoken_for_key: String = ""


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

## Reads the exact Farm PLAY sequence from the session JSON, in presentation order.
## Every entry is normalised into one shape: kind, choices, answer, the target word
## and the sentence (empty for tap-the-word items). Returns an empty list -- and the
## screen shows an honest "mission not available" panel -- if the data is missing.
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
		if kind != "listen_choice" and kind != "find_sentence" and kind != "fill_blank":
			continue
		var raw_choices: Array = item.get("choices", []) as Array
		var choices: Array[String] = []
		for raw: Variant in raw_choices:
			choices.append(str(raw).strip_edges())
		var sentence: String = str(item.get("sentence", "")).strip_edges()
		var word: String = ""
		match kind:
			"listen_choice":
				word = str(item.get("spoken", "")).strip_edges()
			"find_sentence":
				word = str(item.get("target", "")).strip_edges()
			"fill_blank":
				word = str(item.get("answer", "")).strip_edges()
		var answer: String = str(item.get("answer", word)).strip_edges()
		if kind == "find_sentence":
			answer = word
		if word.is_empty() or answer.is_empty() or choices.size() != 3:
			continue
		if not _choices_contain(choices, answer):
			push_error("[FarmHelperChallenge] %s item answer '%s' is not among its choices." % [kind, answer])
		if kind != "listen_choice" and sentence.is_empty():
			push_error("[FarmHelperChallenge] %s item has no sentence." % kind)
		out.append({
			"kind": kind,
			"choices": choices,
			"sentence": sentence,
			"word": word,
			"answer": answer,
			"prompt": _prompt_for(kind, word),
		})
	if out.size() != TOTAL_ITEMS:
		push_error("[FarmHelperChallenge] Farm PLAY expected %d items, got %d." % [TOTAL_ITEMS, out.size()])
	return out


func _prompt_for(kind: String, word: String) -> String:
	match kind:
		"listen_choice":
			return "Tap the word: \"%s\"." % word
		"find_sentence":
			return "Find the word \"%s\" in the sentence." % word
		_:
			return "Complete the sentence."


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


func _item_kind(item: Dictionary = {}) -> String:
	var source: Dictionary = item if not item.is_empty() else _current_item()
	return str(source.get("kind", ""))


func _is_sentence_item(item: Dictionary = {}) -> bool:
	var kind: String = _item_kind(item)
	return kind == "find_sentence" or kind == "fill_blank"


## The sentence with the correct word in place: unchanged for find items (already
## complete), the answer inserted preserving its JSON case for fill items.
func _completed_sentence_for(item: Dictionary) -> String:
	var sentence: String = str(item.get("sentence", ""))
	if _item_kind(item) != "fill_blank":
		return sentence
	return sentence.replace(BLANK, str(item.get("answer", "")))


## Index of the token carrying the blank in the raw fill sentence, or -1.
func _blank_token_index(item: Dictionary) -> int:
	var pieces: PackedStringArray = str(item.get("sentence", "")).split(" ", false)
	for index: int in pieces.size():
		if pieces[index].contains(BLANK):
			return index
	return -1


## Unique target words in the missed-word review list, in first-missed order.
func _review_words() -> Array[String]:
	var out: Array[String] = []
	for index: int in missed_items:
		if index < 0 or index >= items.size():
			continue
		var word: String = _norm(str(items[index].get("answer", "")))
		if not word.is_empty() and not out.has(word):
			out.append(word)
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
	_progress_bar = null
	_seed_count_label = null
	_seed_plaque = null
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
	_character_viewport = null
	_character_avatar = null
	_fx_layer = null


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
	elif review_intro:
		column.add_child(_build_review_intro())
	else:
		column.add_child(_build_playing())

	_fx_layer = Control.new()
	_fx_layer.name = "FxLayer"
	_fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(_fx_layer)
	add_child(_fx_layer)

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
	step.add_theme_font_size_override("font_size", _fs(32, 20, 25))
	step.add_theme_constant_override("outline_size", 0)
	title_column.add_child(step)

	var title: Label = UIKit.body_medium_label(TITLE_TEXT, 17, true, false)
	title.name = "TitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", _fs(17, 12, 14))
	title.add_theme_color_override("font_color", WQColors.GREEN_DEEP)
	title.add_theme_constant_override("outline_size", 0)
	title_column.add_child(title)

	var progress: PanelContainer = PanelContainer.new()
	progress.name = "ProgressPlaque"
	progress.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	progress.add_theme_stylebox_override("panel", _plaque_box(
		Color(1.0, 0.97, 0.86), Color(0.82, 0.56, 0.12), 14))
	var progress_column: VBoxContainer = VBoxContainer.new()
	progress_column.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	progress.add_child(progress_column)

	_progress_label = UIKit.display_label(_progress_text(), 18, WQColors.WOOD_DARK)
	_progress_label.name = "ProgressLabel"
	_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_progress_label.add_theme_font_size_override("font_size", _fs(18, 13, 15))
	_progress_label.add_theme_constant_override("outline_size", 0)
	progress_column.add_child(_progress_label)

	_progress_bar = _make_progress_bar()
	_progress_bar.name = "ProgressBar"
	_progress_bar.value = _progress_value()
	_progress_bar.max_value = _progress_max()
	progress_column.add_child(_progress_bar)
	row.add_child(progress)

	_seed_plaque = PanelContainer.new()
	_seed_plaque.name = "SeedPlaque"
	(_seed_plaque as PanelContainer).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	(_seed_plaque as PanelContainer).add_theme_stylebox_override("panel", _plaque_box(
		Color(1.0, 0.97, 0.86), Color(0.82, 0.56, 0.12), 14))
	(_seed_plaque as PanelContainer).tooltip_text = "Seeds collected"
	var seed_row: HBoxContainer = HBoxContainer.new()
	seed_row.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	_seed_plaque.add_child(seed_row)
	var seed_icon: Control = SeedIcon.new()
	seed_icon.name = "SeedIcon"
	seed_icon.custom_minimum_size = Vector2(UIKit.px(26.0), UIKit.px(26.0))
	seed_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	seed_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seed_row.add_child(seed_icon)
	_seed_count_label = UIKit.display_label(_seed_text(), 18, WQColors.WOOD_DARK)
	_seed_count_label.name = "SeedCountLabel"
	_seed_count_label.add_theme_font_size_override("font_size", _fs(18, 13, 15))
	_seed_count_label.add_theme_constant_override("outline_size", 0)
	seed_row.add_child(_seed_count_label)
	row.add_child(_seed_plaque)
	return board


func _make_progress_bar() -> ProgressBar:
	var bar: ProgressBar = ProgressBar.new()
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.custom_minimum_size = Vector2(UIKit.px(112.0), UIKit.px(12.0))
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var background: StyleBoxFlat = _flat_box(
		Color(0.93, 0.88, 0.74), Color(0.62, 0.40, 0.10, 0.55), 6)
	background.set_border_width_all(1)
	var fill: StyleBoxFlat = _flat_box(
		Color(0.38, 0.68, 0.30), Color(0.20, 0.45, 0.16), 6)
	bar.add_theme_stylebox_override("background", background)
	bar.add_theme_stylebox_override("fill", fill)
	return bar


func _progress_max() -> int:
	if in_review or review_intro:
		return maxi(review_total, 1)
	return TOTAL_ITEMS


func _progress_value() -> int:
	if completed:
		return TOTAL_ITEMS
	if not started:
		return 0
	if review_intro:
		return 0
	if in_review:
		return review_cleared
	return clampi(item_index + (1 if answered else 0), 0, TOTAL_ITEMS)


func _progress_text() -> String:
	if completed:
		return "%d / %d" % [TOTAL_ITEMS, TOTAL_ITEMS]
	if not started:
		return "0 / %d" % TOTAL_ITEMS
	if review_intro or in_review:
		var shown: int = mini(review_cleared + 1, maxi(review_total, 1))
		return "REVIEW %d / %d" % [shown, maxi(review_total, 1)]
	return "%d / %d" % [clampi(item_index + 1, 1, TOTAL_ITEMS), TOTAL_ITEMS]


func _seed_text() -> String:
	return "%d / %d" % [seeds, TOTAL_ITEMS]


func _refresh_header() -> void:
	if _progress_label != null and is_instance_valid(_progress_label):
		_progress_label.text = _progress_text()
	if _progress_bar != null and is_instance_valid(_progress_bar):
		_progress_bar.max_value = _progress_max()
		_progress_bar.value = _progress_value()
	if _seed_count_label != null and is_instance_valid(_seed_count_label):
		_seed_count_label.text = _seed_text()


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
	panel.custom_minimum_size = Vector2(UIKit.px(640.0), 0.0)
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
	column.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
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

	var subtitle: Label = UIKit.body_medium_label(
		"Farm Helper Challenge", 17, true, true)
	subtitle.name = "IntroSubtitleLabel"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", _fs(17, 14, 15))
	subtitle.add_theme_color_override("font_color", WQColors.GREEN_DEEP)
	subtitle.add_theme_constant_override("outline_size", 0)
	column.add_child(subtitle)

	var instructions_panel: PanelContainer = PanelContainer.new()
	instructions_panel.name = "IntroInstructionsPanel"
	instructions_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var instructions_box: StyleBoxFlat = _flat_box(
		Color(1.0, 0.99, 0.94), Color(0.82, 0.64, 0.30), 16)
	instructions_box.set_border_width_all(2)
	instructions_box.content_margin_left = UIKit.px(12.0)
	instructions_box.content_margin_right = UIKit.px(12.0)
	instructions_box.content_margin_top = UIKit.px(8.0)
	instructions_box.content_margin_bottom = UIKit.px(8.0)
	instructions_panel.add_theme_stylebox_override("panel", instructions_box)
	column.add_child(instructions_panel)

	var instructions_column: VBoxContainer = VBoxContainer.new()
	instructions_column.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	instructions_panel.add_child(instructions_column)

	var heading_row: HBoxContainer = HBoxContainer.new()
	heading_row.alignment = BoxContainer.ALIGNMENT_CENTER
	heading_row.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	instructions_column.add_child(heading_row)
	var sprig_left: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_FOLIAGE,
		Vector2(UIKit.px(38.0), UIKit.px(20.0)))
	sprig_left.flip_h = true
	heading_row.add_child(sprig_left)
	var heading: Label = UIKit.display_label("Instructions: Farm Helper Challenge", 19, WQColors.GREEN_DEEP)
	heading.name = "IntroInstructionsTitle"
	heading.add_theme_font_size_override("font_size", _fs(19, 15, 16))
	heading.add_theme_constant_override("outline_size", 0)
	heading_row.add_child(heading)
	heading_row.add_child(ArtLibrary.sprite(ArtLibrary.UI_FOLIAGE,
		Vector2(UIKit.px(38.0), UIKit.px(20.0))))

	for index: int in INSTRUCTIONS.size():
		instructions_column.add_child(_instruction_row(index + 1, INSTRUCTIONS[index],
			INSTRUCTION_COLORS[index % INSTRUCTION_COLORS.size()], 14))

	var target_panel: PanelContainer = PanelContainer.new()
	target_panel.name = "TargetWordsPanel"
	target_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var target_box: StyleBoxFlat = _flat_box(
		Color(1.0, 0.96, 0.84), Color(0.82, 0.56, 0.12), 14)
	target_box.set_border_width_all(2)
	target_box.content_margin_left = UIKit.px(10.0)
	target_box.content_margin_right = UIKit.px(10.0)
	target_box.content_margin_top = UIKit.px(5.0)
	target_box.content_margin_bottom = UIKit.px(6.0)
	target_panel.add_theme_stylebox_override("panel", target_box)
	column.add_child(target_panel)
	var target_column: VBoxContainer = VBoxContainer.new()
	target_column.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	target_panel.add_child(target_column)
	var target_title: Label = UIKit.body_medium_label(
		"Practice these five target words:", 13, true, true)
	target_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	target_title.add_theme_font_size_override("font_size", _fs(13, 11, 12))
	target_title.add_theme_color_override("font_color", WQColors.WOOD_DARK)
	target_title.add_theme_constant_override("outline_size", 0)
	target_column.add_child(target_title)
	var target_row: HBoxContainer = HBoxContainer.new()
	target_row.alignment = BoxContainer.ALIGNMENT_CENTER
	target_row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	target_column.add_child(target_row)
	for word: String in TARGET_WORDS:
		target_row.add_child(_word_chip(word, "TargetWord_%s" % word,
			WORD_COLORS.get(word, Color(1.0, 0.88, 0.44)), Color(0.55, 0.36, 0.08)))

	var challenge: Label = UIKit.body_medium_label(
		"Challenge: " + CHALLENGE_TEXT, 14, true, true)
	challenge.name = "ChallengeText"
	challenge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	challenge.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	challenge.add_theme_font_size_override("font_size", _fs(14, 12, 13))
	challenge.add_theme_color_override("font_color", WQColors.INK)
	challenge.add_theme_constant_override("outline_size", 0)
	column.add_child(challenge)

	var remember: Label = UIKit.body_medium_label(
		"Remember: " + REMEMBER_TEXT, 14, true, true)
	remember.name = "RememberText"
	remember.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	remember.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	remember.add_theme_font_size_override("font_size", _fs(14, 12, 13))
	remember.add_theme_color_override("font_color", WQColors.INK_SOFT)
	remember.add_theme_constant_override("outline_size", 0)
	column.add_child(remember)

	var start: Button = _pill_button("START CHALLENGE", true, Vector2(280.0, 64.0))
	start.name = "StartButton"
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start.add_theme_font_size_override("font_size", _fs(22, 17, 19))
	start.tooltip_text = "Start the Farm Helper Challenge"
	start.pressed.connect(_on_start_pressed)
	column.add_child(start)
	return centre


# -----------------------------------------------------------------------------
# Playing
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
		panel.custom_minimum_size = Vector2(UIKit.px(_lv(292.0, 246.0, 0.0)), 0.0)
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
	column.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	panel.add_child(column)

	var title_row: HBoxContainer = HBoxContainer.new()
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	title_row.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	column.add_child(title_row)

	var sprig_left: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_FOLIAGE,
		Vector2(UIKit.px(34.0), UIKit.px(18.0)))
	sprig_left.flip_h = true
	title_row.add_child(sprig_left)
	var title: Label = UIKit.display_label("Instructions:", 19, WQColors.GREEN_DEEP)
	title.name = "PanelInstructionsTitle"
	title.add_theme_font_size_override("font_size", _fs(19, 14, 16))
	title.add_theme_constant_override("outline_size", 0)
	title_row.add_child(title)
	title_row.add_child(ArtLibrary.sprite(ArtLibrary.UI_FOLIAGE,
		Vector2(UIKit.px(34.0), UIKit.px(18.0))))

	var rows: VBoxContainer = VBoxContainer.new()
	rows.name = "PanelInstructionRows"
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	column.add_child(rows)
	for index: int in INSTRUCTIONS.size():
		rows.add_child(_instruction_row(index + 1, INSTRUCTIONS[index],
			INSTRUCTION_COLORS[index % INSTRUCTION_COLORS.size()], 12))

	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(spacer)
	column.add_child(_build_farm_guide())
	return panel


## The learner's real avatar as the farm guide, matching Farm LEARN: a live
## Player3D configured through VillageWorld.configure_avatar inside a dedicated
## SubViewport. Presentation only; the production model is never modified.
func _build_farm_guide() -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	column.name = "FarmGuide"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var frame: PanelContainer = PanelContainer.new()
	frame.name = "CharacterFrame"
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var frame_box: StyleBoxFlat = _flat_box(Color(1.0, 0.98, 0.88), Color(0.27, 0.58, 0.30), 18)
	frame_box.set_border_width_all(3)
	frame_box.content_margin_left = UIKit.px(5.0)
	frame_box.content_margin_right = UIKit.px(5.0)
	frame_box.content_margin_top = UIKit.px(5.0)
	frame_box.content_margin_bottom = UIKit.px(5.0)
	frame.add_theme_stylebox_override("panel", frame_box)
	column.add_child(frame)

	var holder: Control = Control.new()
	holder.name = "CharacterHolder"
	holder.custom_minimum_size = Vector2(
		UIKit.px(_lv(206.0, 120.0, 164.0)),
		UIKit.px(_lv(176.0, 108.0, 158.0)))
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(holder)

	var display: SubViewportContainer = _create_character_display()
	display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(display)

	var caption: PanelContainer = PanelContainer.new()
	caption.name = "CharacterCaption"
	caption.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	caption.add_theme_stylebox_override("panel", _plaque_box(
		Color(0.24, 0.55, 0.28), Color(0.14, 0.38, 0.18), 9))
	var caption_label: Label = UIKit.display_label(_guide_caption(), 12, Color(1.0, 0.98, 0.90))
	caption_label.name = "CharacterCaptionLabel"
	caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption_label.add_theme_font_size_override("font_size", _fs(12, 9, 10))
	caption_label.add_theme_constant_override("outline_size", 0)
	caption.add_child(caption_label)
	column.add_child(caption)
	return column


func _guide_caption() -> String:
	var learner: String = str(GameState.player_name).strip_edges()
	if learner.is_empty() or learner.length() > 14:
		return "LET'S HELP!"
	return "HI, %s!" % learner.to_upper()


## The live avatar in its own small 3D world. Same presentation contract as Farm
## LEARN: dedicated camera, cheap lights, idle animation, no gameplay simulation.
func _create_character_display() -> SubViewportContainer:
	var container: SubViewportContainer = SubViewportContainer.new()
	container.name = "CharacterDisplay"
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	container.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var viewport: SubViewport = SubViewport.new()
	viewport.name = "CharacterViewport"
	viewport.own_world_3d = true
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.size = Vector2i(428, 392)
	container.add_child(viewport)
	_character_viewport = viewport

	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.70, 0.88, 0.98)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.85, 0.91, 0.97)
	environment.ambient_light_energy = 0.85
	var world_environment: WorldEnvironment = WorldEnvironment.new()
	world_environment.environment = environment
	viewport.add_child(world_environment)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -30.0, 0.0)
	sun.light_energy = 1.05
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.shadow_enabled = false
	viewport.add_child(sun)

	var fill: DirectionalLight3D = DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-18.0, 140.0, 0.0)
	fill.light_energy = 0.35
	fill.light_color = Color(0.88, 0.93, 1.0)
	fill.shadow_enabled = false
	viewport.add_child(fill)

	var warm: OmniLight3D = OmniLight3D.new()
	warm.name = "FaceLight"
	warm.position = Vector3(0.9, 1.7, 1.8)
	warm.light_color = Color(1.0, 0.90, 0.72)
	warm.light_energy = 0.55
	warm.omni_range = 6.0
	warm.shadow_enabled = false
	viewport.add_child(warm)

	var camera: Camera3D = Camera3D.new()
	camera.name = "CharacterCamera"
	camera.fov = 40.0
	camera.position = Vector3(0.55, 1.05, 3.0)
	camera.look_at_from_position(camera.position, Vector3(0.0, 0.82, 0.0), Vector3.UP)
	camera.current = true
	viewport.add_child(camera)

	var set_root: Node3D = Node3D.new()
	set_root.name = "FarmVignette"
	viewport.add_child(set_root)
	_build_farm_vignette(set_root)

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
	avatar.position = Vector3.ZERO
	# Three-quarter front view: the learner sees the character's face, not its back.
	avatar.rotation.y = atan2(1.0, 0.72)
	_character_avatar = avatar
	if avatar.has_method("play_idle"):
		avatar.play_idle()
	return container


## A handful of low-poly farm props so the portrait is a farm window rather than
## an avatar floating in a void. Presentation only.
func _build_farm_vignette(root: Node3D) -> void:
	var grass: Material = WorldBuildingKit.flat_material(Color(0.50, 0.76, 0.36))
	var soil: Material = WorldBuildingKit.flat_material(Color(0.55, 0.38, 0.20))
	var wood: Material = WorldBuildingKit.flat_material(Color(0.76, 0.54, 0.26))
	var wood_dark: Material = WorldBuildingKit.flat_material(Color(0.40, 0.25, 0.11))
	var leaf: Material = WorldBuildingKit.flat_material(Color(0.24, 0.58, 0.24))
	var tomato: Material = WorldBuildingKit.flat_material(Color(0.88, 0.25, 0.20))

	_vignette_cylinder(root, "Grass", Vector3(0.0, -0.07, 0.0), 1.75, 0.14, grass, 40)
	_vignette_cylinder(root, "SoilBed", Vector3(0.0, -0.01, -0.35), 0.90, 0.05, soil, 28)
	for index: int in 4:
		var x: float = -0.90 + 0.60 * float(index)
		_vignette_sphere(root, "CropLeaves%d" % index, Vector3(x, 0.12, -0.55), 0.13, leaf)
		_vignette_sphere(root, "CropFruit%d" % index, Vector3(x, 0.24, -0.55), 0.06, tomato)
	for index: int in 5:
		var x: float = -1.10 + 0.55 * float(index)
		_vignette_box(root, "FencePost%d" % index,
			Vector3(x, 0.30, -0.95), Vector3(0.09, 0.60, 0.09), wood)
	for rail: int in 2:
		_vignette_box(root, "FenceRail%d" % rail,
			Vector3(0.0, 0.22 + 0.20 * float(rail), -0.95), Vector3(2.35, 0.07, 0.06), wood_dark)
	_vignette_cylinder(root, "Basket", Vector3(0.95, 0.10, 0.25), 0.16, 0.20, wood, 12)

	# Soft contact shadow: a flat, unshaded disc so the avatar is grounded without
	# turning on real shadows in GL Compatibility.
	var shadow_material: StandardMaterial3D = StandardMaterial3D.new()
	shadow_material.albedo_color = Color(0.12, 0.07, 0.03, 0.26)
	shadow_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_vignette_cylinder(root, "AvatarShadow", Vector3(0.0, 0.012, 0.0), 0.42, 0.01,
		shadow_material, 24)


func _vignette_box(root: Node3D, node_name: String, pos: Vector3, box_size: Vector3,
		material: Material) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = box_size
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	root.add_child(instance)
	return instance


func _vignette_cylinder(root: Node3D, node_name: String, pos: Vector3, radius: float,
		height: float, material: Material, segments: int = 24) -> MeshInstance3D:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 1
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	root.add_child(instance)
	return instance


func _vignette_sphere(root: Node3D, node_name: String, pos: Vector3, radius: float,
		material: Material) -> MeshInstance3D:
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	root.add_child(instance)
	return instance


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
	column.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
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
	column.add_child(_feedback_label)
	column.add_child(_build_footer())
	return board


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
	_board_prompt = UIKit.display_label(str(_current_item().get("prompt", "")), 20, WQColors.WOOD_DARK)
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
	_speaker_button.tooltip_text = "Hear the word or sentence"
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
	panel.custom_minimum_size = Vector2(0.0, UIKit.px(_lv(104.0, 82.0, 90.0)))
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
		maxf(UIKit.px(_lv(150.0, 118.0, 150.0)), 88.0),
		maxf(UIKit.px(_lv(100.0, 84.0, 88.0)), 88.0))
	button.add_theme_font_override("font", UIKit.font_display_face())
	button.add_theme_font_size_override("font_size", _fs(38, 28, 32))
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

	_audio_status = UIKit.body_medium_label("", 13, true, true)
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

	_next_button = _pill_button(_next_text(), true, Vector2(180.0, 72.0))
	_next_button.name = "NextButton"
	_next_button.add_theme_font_size_override("font_size", _fs(22, 17, 18))
	_next_button.visible = answered
	_next_button.pressed.connect(_on_next_pressed)
	row.add_child(_next_button)
	return row


func _next_text() -> String:
	if in_review:
		return "FINISH" if review_queue.size() <= 1 else "NEXT"
	return "FINISH" if item_index >= TOTAL_ITEMS - 1 else "NEXT"


# -----------------------------------------------------------------------------
# Sentence rendering
# -----------------------------------------------------------------------------

func _refresh_sentence() -> void:
	if _sentence_tokens == null or not is_instance_valid(_sentence_tokens):
		return
	for child: Node in _sentence_tokens.get_children():
		_sentence_tokens.remove_child(child)
		child.queue_free()
	var item: Dictionary = _current_item()
	if item.is_empty():
		return
	if not _is_sentence_item(item):
		var word_label: Label = Label.new()
		word_label.name = "WordDisplay"
		word_label.text = str(item.get("word", ""))
		word_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		word_label.add_theme_font_override("font", UIKit.font_display_face())
		word_label.add_theme_font_size_override("font_size", _fs(64, 46, 54))
		word_label.add_theme_color_override("font_color",
			Color(0.16, 0.45, 0.16) if answered and last_correct else WQColors.INK)
		word_label.add_theme_constant_override("outline_size", 0)
		_sentence_tokens.add_child(word_label)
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
		if token.contains(BLANK) and not answered:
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
			if answered and last_correct:
				if _item_kind(item) == "fill_blank" and piece_index == blank_index:
					highlighted = true
				elif _item_kind(item) == "find_sentence" and _core_word(token) == answer:
					highlighted = true
			if highlighted:
				label.name = "TargetToken%d" % piece_index
				label.add_theme_color_override("font_color", Color(0.16, 0.45, 0.16))
				var highlight: StyleBoxFlat = _flat_box(
					Color(0.78, 0.93, 0.76), Color(0.27, 0.58, 0.30), 9)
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
	_prepare_item(0)


func _prepare_item(index: int) -> void:
	item_index = index
	answered = false
	selected_word = ""
	last_correct = false
	displayed_sentence = ""
	_spoken_for_key = ""
	_rebuild()


func _on_speaker_pressed() -> void:
	if completed or items.is_empty():
		return
	speaker_press_count += 1
	_speak_text(_spoken_text())


## What the speaker reads: the word for tap items; the raw sentence before a
## correct answer (a blank is heard as "blank"); the completed sentence after.
func _spoken_text() -> String:
	var item: Dictionary = _current_item()
	if item.is_empty():
		return ""
	if not _is_sentence_item(item):
		return str(item.get("word", ""))
	if answered and last_correct:
		return _completed_sentence_for(item)
	return str(item.get("sentence", ""))


func _on_choice_pressed(word: String) -> void:
	choice_press_count += 1
	if not started or completed or answered or items.is_empty():
		return
	var item: Dictionary = _current_item()
	if item.is_empty():
		return
	var answer: String = str(item.get("answer", ""))
	var correct: bool = _norm(word) == _norm(answer)
	submission_count += 1
	selected_word = word
	last_correct = correct

	if in_review:
		var review_attempts: int = int(_review_attempts.get(item_index, 0)) + 1
		_review_attempts[item_index] = review_attempts
		if correct:
			answered = true
			displayed_sentence = _completed_sentence_for(item) if _is_sentence_item(item) \
				else str(item.get("word", ""))
			Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
			_set_feedback("Great job! You practiced '%s'." % answer.to_lower(), true)
			_apply_locked_choices()
			_refresh_sentence()
			_refresh_header()
			_show_next()
			_speak_text(_spoken_text())
		else:
			Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
			_lock_one_choice(word, answer)
			_set_feedback("Let's practice! Try again.", false)
			if review_attempts >= _choice_words.size():
				# Give the same item a fresh set of choices instead of trapping the
				# learner on a board with every card locked. It stays in the review
				# queue until it is answered correctly.
				_review_attempts[item_index] = 0
				_relock_choices_for_retry()
				_set_feedback("Let's read it together. Try again!", false)
		return

	var attempt: int = int(attempts_by_item.get(item_index, 0)) + 1
	attempts_by_item[item_index] = attempt
	if correct:
		answered = true
		displayed_sentence = _completed_sentence_for(item) if _is_sentence_item(item) \
			else str(item.get("word", ""))
		if attempt == 1 and not awarded_items.has(item_index):
			awarded_items[item_index] = true
			seeds += 1
			score = seeds
			_spawn_seed_flight()
			Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
			_set_feedback("Great job! You earned a seed!", true)
		else:
			Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
			_set_feedback("Great job! You found it!", true)
		_apply_locked_choices()
		_refresh_sentence()
		_refresh_header()
		_show_next()
		_speak_text(_spoken_text())
	else:
		# A wrong tap never scores and never reveals the answer while the
		# learner can still try. The item is remembered for the review round.
		incorrect += 1
		if not missed_items.has(item_index):
			missed_items.append(item_index)
		var missed_word: String = _norm(answer)
		if not missed_word.is_empty() and not missed.has(missed_word):
			missed.append(missed_word)
		Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
		_lock_one_choice(word, answer)
		_set_feedback("Let's practice! Try again.", false)
		if attempt >= _choice_words.size():
			# Three different wrong taps: show the answer, finish the item and
			# practice it again in the review round rather than leaving it stuck.
			answered = true
			_apply_locked_choices()
			_refresh_sentence()
			_refresh_header()
			_show_next()
			_set_feedback("The word is '%s'. We will practice it again." % answer.to_lower(), false)


## Locks only the tapped card (unless it is the answer) and repaints it coral.
func _lock_one_choice(word: String, answer: String) -> void:
	for index: int in _choice_buttons.size():
		var button: Button = _choice_buttons[index]
		if _norm(_choice_words[index]) != _norm(word):
			continue
		if _norm(word) == _norm(answer):
			return
		_paint_choice(button, _choice_fills[index], "wrong")
		button.disabled = true
		button.mouse_default_cursor_shape = Control.CURSOR_ARROW


## Re-enables the three choice cards for another attempt on the same item.
func _relock_choices_for_retry() -> void:
	for index: int in _choice_buttons.size():
		var button: Button = _choice_buttons[index]
		button.disabled = false
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_paint_choice(button, _choice_fills[index], "normal")


## Paints every choice for its locked verdict and disables it: the answer green,
## the last wrong selection coral, everything else plain.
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


func _show_next() -> void:
	if _next_button == null or not is_instance_valid(_next_button):
		return
	_next_button.text = _next_text()
	_next_button.visible = true


func _on_next_pressed() -> void:
	if not answered or completed:
		return
	next_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if in_review:
		if last_correct and not review_queue.is_empty():
			review_queue.pop_front()
			review_cleared += 1
		if review_queue.is_empty():
			_finish_mission()
			return
		_prepare_item(review_queue[0])
		return
	if item_index >= TOTAL_ITEMS - 1:
		if missed_items.is_empty():
			_finish_mission()
		else:
			_open_review_intro()
		return
	_prepare_item(item_index + 1)


func _set_feedback(text: String, positive: bool) -> void:
	if _feedback_label == null or not is_instance_valid(_feedback_label):
		return
	_feedback_label.text = text
	_feedback_label.add_theme_color_override("font_color",
		Color(0.16, 0.48, 0.18) if positive else Color(0.72, 0.18, 0.16))


# -----------------------------------------------------------------------------
# Missed-word review
# -----------------------------------------------------------------------------

func _open_review_intro() -> void:
	review_intro = true
	in_review = false
	review_queue = missed_items.duplicate()
	review_total = review_queue.size()
	review_cleared = 0
	_review_attempts.clear()
	_rebuild()


func _start_review() -> void:
	review_start_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	if review_queue.is_empty():
		_finish_mission()
		return
	review_intro = false
	in_review = true
	_prepare_item(review_queue[0])


func _build_review_intro() -> Control:
	var centre: CenterContainer = CenterContainer.new()
	centre.name = "ReviewCentre"
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centre.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var panel: PanelContainer = PanelContainer.new()
	panel.name = "ReviewPanel"
	panel.custom_minimum_size = Vector2(UIKit.px(560.0), 0.0)
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.92), Color(0.72, 0.50, 0.16), 22)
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
	column.add_theme_constant_override("separation", int(round(UIKit.px(7.0))))
	panel.add_child(column)

	var title: Label = UIKit.display_label("REVIEW MISSED WORDS", 32, WQColors.GREEN_DEEP)
	title.name = "ReviewTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", _fs(32, 23, 26))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)

	var body: Label = UIKit.body_medium_label(
		"Tap a word to hear it, then practice these challenges again.", 16, true, true)
	body.name = "ReviewMessage"
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	body.add_theme_color_override("font_color", WQColors.INK_SOFT)
	body.add_theme_constant_override("outline_size", 0)
	column.add_child(body)

	var words_row: HFlowContainer = HFlowContainer.new()
	words_row.name = "ReviewWordsRow"
	words_row.alignment = FlowContainer.ALIGNMENT_CENTER
	words_row.add_theme_constant_override("h_separation", int(round(UIKit.px(8.0))))
	words_row.add_theme_constant_override("v_separation", int(round(UIKit.px(6.0))))
	column.add_child(words_row)
	for word: String in _review_words():
		var chip: Button = _review_word_button(word)
		words_row.add_child(chip)

	var count: Label = UIKit.display_label(
		"%d challenge%s to review" % [review_total, "" if review_total == 1 else "s"],
		17, WQColors.WOOD_DARK)
	count.name = "ReviewCount"
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count.add_theme_font_size_override("font_size", _fs(17, 13, 15))
	count.add_theme_constant_override("outline_size", 0)
	column.add_child(count)

	var start: Button = _pill_button("START REVIEW", true, Vector2(250.0, 60.0))
	start.name = "ReviewStartButton"
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start.add_theme_font_size_override("font_size", _fs(20, 16, 18))
	start.pressed.connect(_start_review)
	column.add_child(start)
	return centre


func _review_word_button(word: String) -> Button:
	var fill: Color = WORD_COLORS.get(word, Color(1.0, 0.88, 0.44))
	var button: Button = Button.new()
	button.name = "ReviewWord_%s" % word
	button.text = word.to_upper()
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size = Vector2(maxf(UIKit.px(96.0), 88.0), maxf(UIKit.px(56.0), 44.0))
	button.add_theme_font_override("font", UIKit.font_display_face())
	button.add_theme_font_size_override("font_size", _fs(24, 19, 21))
	button.add_theme_color_override("font_color", WQColors.INK)
	button.tooltip_text = "Hear the word '%s'" % word
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var face: Color = fill
		if state == "hover":
			face = fill.lightened(0.08)
		elif state == "pressed" or state == "hover_pressed":
			face = fill.darkened(0.10)
		var box: StyleBoxFlat = _flat_box(face, Color(0.45, 0.30, 0.08), 12)
		box.set_border_width_all(3)
		box.content_margin_left = UIKit.px(12.0)
		box.content_margin_right = UIKit.px(12.0)
		box.content_margin_top = UIKit.px(3.0)
		box.content_margin_bottom = UIKit.px(4.0)
		button.add_theme_stylebox_override(state, box)
	button.pressed.connect(_on_review_word_pressed.bind(word))
	PressFeedback.attach(button, 14, false)
	return button


func _on_review_word_pressed(word: String) -> void:
	review_word_press_count += 1
	_speak_text(word)


# -----------------------------------------------------------------------------
# Completion
# -----------------------------------------------------------------------------

## Records the finished PLAY step through the existing convention, then shows
## the completion card. The step record and the attempt are the same two calls
## the shipped step4 flow makes; nothing else is written.
func _finish_mission() -> void:
	completed = true
	in_review = false
	review_intro = false
	if not completion_recorded:
		completion_recorded = true
		GameState.record_word_trail_step(LOCATION_ID, STEP_ID, seeds, TOTAL_ITEMS,
			missed.duplicate())
		GameState.record_attempt(LOCATION_ID, seeds, TOTAL_ITEMS)
		GameState.record_competency(COMPETENCY_CODE,
			float(seeds) / float(maxi(TOTAL_ITEMS, 1)))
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

	var seeds_row: HBoxContainer = HBoxContainer.new()
	seeds_row.alignment = BoxContainer.ALIGNMENT_CENTER
	seeds_row.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	column.add_child(seeds_row)
	for index: int in 3:
		var seed: Control = SeedIcon.new()
		var side: float = UIKit.px(54.0 - float(index) * 6.0)
		seed.custom_minimum_size = Vector2(side, side)
		seed.mouse_filter = Control.MOUSE_FILTER_IGNORE
		seeds_row.add_child(seed)

	var activity: Label = UIKit.display_label(TITLE_TEXT, 20, WQColors.WOOD_DARK)
	activity.name = "CompletionActivityTitle"
	activity.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	activity.add_theme_font_size_override("font_size", _fs(20, 16, 17))
	activity.add_theme_constant_override("outline_size", 0)
	column.add_child(activity)

	var title: Label = UIKit.display_label("GREAT JOB, FARM HELPER!", 38, WQColors.GREEN_DEEP)
	title.name = "CompletionTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", _fs(38, 27, 30))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)

	var subtitle: Label = UIKit.body_medium_label(
		"You completed the Farm Helper Challenge!", 19, true, true)
	subtitle.name = "CompletionSubtitle"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_font_size_override("font_size", _fs(19, 15, 16))
	subtitle.add_theme_color_override("font_color", WQColors.GREEN_DEEP)
	subtitle.add_theme_constant_override("outline_size", 0)
	column.add_child(subtitle)

	var progress: Label = UIKit.display_label(
		"%d / %d challenges completed" % [TOTAL_ITEMS, TOTAL_ITEMS], 22, WQColors.WOOD_DARK)
	progress.name = "CompletionProgress"
	progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	progress.add_theme_font_size_override("font_size", _fs(22, 17, 19))
	progress.add_theme_constant_override("outline_size", 0)
	column.add_child(progress)

	var seeds_line: Label = UIKit.body_medium_label(
		"Seeds collected: %d / %d" % [seeds, TOTAL_ITEMS], 19, true, true)
	seeds_line.name = "CompletionSeeds"
	seeds_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	seeds_line.add_theme_font_size_override("font_size", _fs(19, 15, 16))
	seeds_line.add_theme_color_override("font_color", Color(0.55, 0.36, 0.08))
	seeds_line.add_theme_constant_override("outline_size", 0)
	column.add_child(seeds_line)

	var words_title: Label = UIKit.body_medium_label(
		"Five target words practiced:", 14, true, true)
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
			WORD_COLORS.get(word, Color(1.0, 0.88, 0.44)), Color(0.55, 0.36, 0.08)))

	var message: Label = UIKit.body_medium_label(
		"You helped complete the farm mission! Keep practicing your reading skills!",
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
	seeds = 0
	score = 0
	incorrect = 0
	missed.clear()
	missed_items.clear()
	review_queue.clear()
	review_intro = false
	in_review = false
	review_total = 0
	review_cleared = 0
	selected_word = ""
	last_correct = false
	submission_count = 0
	displayed_sentence = ""
	attempts_by_item.clear()
	awarded_items.clear()
	_review_attempts.clear()
	_spoken_for_key = ""
	last_audio_request = ""
	_prepare_item(0)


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
		"The Farm Helper Challenge could not be read. Please go back and try again.",
		16, true, true)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	body.add_theme_color_override("font_color", WQColors.INK_SOFT)
	body.add_theme_constant_override("outline_size", 0)
	column.add_child(body)

	var back: Button = _pill_button("BACK TO FARM", true, Vector2(200.0, 52.0))
	back.name = "BackToFarmButton"
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(_on_back_pressed)
	column.add_child(back)
	return centre


# -----------------------------------------------------------------------------
# Audio
# -----------------------------------------------------------------------------

## Reads the prompt once per item. A resize rebuild keeps the same key, so it
## never talks over itself.
func _speak_prompt_if_needed() -> void:
	if not started or completed or items.is_empty() or review_intro:
		return
	var key: String = "%s:%d" % ["review" if in_review else "main", item_index]
	if _spoken_for_key == key:
		return
	_spoken_for_key = key
	_speak_text(_spoken_text())


func _speak_text(text: String) -> void:
	if text.is_empty():
		return
	last_audio_request = text
	var item: Dictionary = _current_item()
	if not item.is_empty() and not _is_sentence_item(item):
		last_audio_ok = WordTrailAudio.speak_word(text)
	else:
		last_audio_ok = WordTrailAudio.speak_sentence(text)
	if _audio_status != null and is_instance_valid(_audio_status):
		if last_audio_ok:
			_audio_status.text = "Listen: %s" % text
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
	number_label.add_theme_font_size_override("font_size", _fs(14, 11, 12))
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


## Paints one choice card in a state. Live states derive from its pastel fill;
## "correct", "wrong" and "plain" are the locked looks shown after an answer.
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
# Seed reward animation
# -----------------------------------------------------------------------------

## Flies one little seed from the answered card to the seed counter. Purely
## visual: the seed itself was already awarded before this is called.
func _spawn_seed_flight() -> void:
	if _fx_layer == null or _seed_plaque == null or not is_instance_valid(_seed_plaque):
		return
	var from: Button = null
	for index: int in _choice_buttons.size():
		if _norm(_choice_words[index]) == _norm(selected_word):
			from = _choice_buttons[index]
	if from == null:
		return
	var seed: Control = SeedIcon.new()
	seed.name = "SeedFlight"
	seed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seed.custom_minimum_size = Vector2(UIKit.px(34.0), UIKit.px(34.0))
	seed.size = Vector2(UIKit.px(34.0), UIKit.px(34.0))
	_fx_layer.add_child(seed)
	var origin: Vector2 = from.get_global_rect().get_center() - _fx_layer.get_global_position()
	var destination: Vector2 = _seed_plaque.get_global_rect().get_center() - _fx_layer.get_global_position()
	seed.position = origin - seed.size * 0.5
	var tween: Tween = create_tween()
	tween.tween_property(seed, "position", destination - seed.size * 0.5, 0.42) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(seed, "scale", Vector2(0.45, 0.45), 0.42)
	tween.tween_callback(seed.queue_free)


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

## A little seed: teardrop body, highlight and a green sprout. Drawn, so the
## reward motif needs no imported art and stays crisp at every size.
class SeedIcon extends Control:
	var tint: Color = Color(0.80, 0.56, 0.20)
	var sprout: Color = Color(0.30, 0.62, 0.24)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 2.0 or h < 2.0:
			return
		var centre: Vector2 = Vector2(w * 0.5, h * 0.58)
		var rx: float = w * 0.27
		var ry: float = h * 0.31
		var points: PackedVector2Array = PackedVector2Array()
		for index: int in 24:
			var angle: float = TAU * float(index) / 24.0
			points.append(centre + Vector2(cos(angle) * rx, sin(angle) * ry).rotated(-0.55))
		draw_colored_polygon(points, tint)
		draw_arc(centre + Vector2(-rx * 0.25, -ry * 0.30), minf(rx, ry) * 0.55,
			PI * 0.85, PI * 1.55, 10, Color(1.0, 0.92, 0.68, 0.85),
			maxf(1.2, w * 0.05), true)
		var stem_top: Vector2 = centre + Vector2(0.0, -ry * 0.95)
		draw_line(centre + Vector2(0.0, -ry * 0.55), stem_top,
			Color(0.24, 0.50, 0.20), maxf(1.2, w * 0.045), true)
		draw_colored_polygon(PackedVector2Array([
			stem_top,
			stem_top + Vector2(w * 0.16, -h * 0.05),
			stem_top + Vector2(w * 0.05, h * 0.03),
		]), sprout)
		draw_colored_polygon(PackedVector2Array([
			stem_top,
			stem_top + Vector2(-w * 0.14, -h * 0.06),
			stem_top + Vector2(-w * 0.03, h * 0.02),
		]), sprout.lightened(0.12))
