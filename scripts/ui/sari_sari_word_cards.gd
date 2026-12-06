class_name SariSariWordCards
extends Control
## SARI-SARI STORE / Activity 1 - LEARN: Store Word Cards.
##
## The learner meets the five target words on the store counter, listens to
## each one, reads it aloud and identifies the spoken word from three choices
## across the client's exact 20-item sequence. A correct answer awards one
## star and unlocks NEXT; a wrong answer keeps the same item open for a retry.
##
## The 20 items come from the session data (data/sessions/day_4_sari_sari_store.json,
## step1) and fall back to the embedded client list only if that data cannot be
## read. The test cross-checks both sources so they can never drift.
##
## Completion records through the existing convention:
##   GameState.record_word_trail_step("sari_sari_store", "step1", correct, total, missed)

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")
const WQStyles = preload("res://scripts/ui/word_quest_styles.gd")
const WQColors = preload("res://resources/ui/theme/WordQuestColors.gd")
const WQType = preload("res://resources/ui/theme/WordQuestTypography.gd")
const WordTrailAudio = preload("res://scripts/ui/word_trail_audio.gd")
const Session1Audio = preload("res://scripts/ui/session1_audio.gd")

const WORD_TRAIL_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"
const MAP_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"

const LOCATION_ID: String = "sari_sari_store"
const STEP_ID: String = "step1"
const DESTINATION_TEXT: String = "SARI-SARI STORE"
const TITLE_TEXT: String = "Store Word Cards"
const STEP_TEXT: String = "STEP 1: LEARN"
const TOTAL_ITEMS: int = 20

## The five target words in the client's exact order.
const TARGET_WORDS: Array[String] = ["is", "this", "your", "yes", "it"]

## The client's exact 20-item sequence. Used only when the session data cannot
## be loaded; the test asserts the loaded data matches this list item for item.
const CLIENT_ITEMS: Array[Dictionary] = [
	{"spoken": "is", "choices": ["is", "it", "yes"], "answer": "is"},
	{"spoken": "this", "choices": ["your", "this", "yes"], "answer": "this"},
	{"spoken": "your", "choices": ["it", "is", "your"], "answer": "your"},
	{"spoken": "yes", "choices": ["yes", "this", "your"], "answer": "yes"},
	{"spoken": "it", "choices": ["this", "it", "is"], "answer": "it"},
	{"spoken": "this", "choices": ["it", "your", "this"], "answer": "this"},
	{"spoken": "is", "choices": ["yes", "is", "your"], "answer": "is"},
	{"spoken": "your", "choices": ["your", "this", "it"], "answer": "your"},
	{"spoken": "it", "choices": ["is", "yes", "it"], "answer": "it"},
	{"spoken": "yes", "choices": ["this", "yes", "is"], "answer": "yes"},
	{"spoken": "is", "choices": ["your", "it", "is"], "answer": "is"},
	{"spoken": "this", "choices": ["this", "yes", "it"], "answer": "this"},
	{"spoken": "it", "choices": ["your", "it", "this"], "answer": "it"},
	{"spoken": "your", "choices": ["yes", "your", "is"], "answer": "your"},
	{"spoken": "yes", "choices": ["is", "it", "yes"], "answer": "yes"},
	{"spoken": "this", "choices": ["your", "this", "is"], "answer": "this"},
	{"spoken": "your", "choices": ["it", "your", "yes"], "answer": "your"},
	{"spoken": "is", "choices": ["is", "this", "it"], "answer": "is"},
	{"spoken": "yes", "choices": ["your", "yes", "this"], "answer": "yes"},
	{"spoken": "it", "choices": ["it", "is", "your"], "answer": "it"},
]

## The eight client instruction lines, shown as a numbered list.
const INSTRUCTIONS: Array[String] = [
	"Look at the five word cards on the store counter.",
	"Tap LISTEN to hear the target word.",
	"Read the printed word and repeat it aloud.",
	"Choose the word that matches what you heard.",
	"Tap your answer.",
	"If your answer is correct, you will see a star.",
	"Tap REPLAY if you need to hear the word again.",
	"Continue until you complete all 20 items.",
]

## Sample item shown in the instructional panel. It is not scored.
const SAMPLE_SPOKEN: String = "is"
const SAMPLE_CHOICES: Array[String] = ["is", "it", "yes"]

## Five non-scored examples for the review panel.
const MORE_EXAMPLES: Array[Dictionary] = [
	{"spoken": "this", "choices": ["your", "this", "yes"]},
	{"spoken": "your", "choices": ["it", "is", "your"]},
	{"spoken": "yes", "choices": ["yes", "this", "your"]},
	{"spoken": "it", "choices": ["this", "it", "is"]},
	{"spoken": "is", "choices": ["yes", "is", "your"]},
]

## The five target words keep one identity colour everywhere on the screen: the
## target cards, the assessment choices, the sample item and the review examples.
## Correct/wrong feedback still overrides it with green/red so the answer state is
## never mistaken for a word colour.
const WORD_COLORS: Dictionary = {
	"is": Color(1.0, 0.84, 0.52),     # warm yellow
	"this": Color(0.66, 0.85, 1.0),   # light blue
	"your": Color(1.0, 0.72, 0.66),   # soft pink
	"yes": Color(0.72, 0.88, 0.62),   # light green
	"it": Color(0.84, 0.74, 0.98),    # light purple
}

const CHOICE_FALLBACK_FILLS: Array[Color] = [
	Color(1.0, 0.80, 0.72), Color(0.74, 0.89, 1.0), Color(1.0, 0.92, 0.58),
]

static var suppress_navigation: bool = false

var items: Array[Dictionary] = []
var item_index: int = 0
var score: int = 0
var stars_earned: int = 0
var answered: bool = false
var completed: bool = false
var completion_recorded: bool = false
var missed: Array[String] = []
var attempts_by_item: Array[int] = []
var item_first_try_correct: Array[bool] = []
var correct_items: int = 0
var last_audio_request: String = ""
var last_audio_ok: bool = false
var last_tapped: String = ""
var last_feedback: String = ""
var last_feedback_correct: bool = false
var listen_press_count: int = 0
var replay_press_count: int = 0
var next_press_count: int = 0
var home_press_count: int = 0
var choice_press_count: int = 0
var layout_metrics: Dictionary = {}

var _question_label: Label = null
var _score_label: Label = null
var _star_label: Label = null
var _status_label: Label = null
var _feedback_label: Label = null
var _next_button: Button = null
var _listen_button: Button = null
var _replay_button: Button = null
var _star_reward: Control = null
var _choice_buttons: Array[Button] = []
var _target_cards: Dictionary = {}
var _progress_dots: Array[PanelContainer] = []
var _progress_label: Label = null
var _character_container: SubViewportContainer = null
var _character_viewport: SubViewport = null
var _character_avatar: Player3D = null
var _store_viewport: SubViewport = null


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	items = _load_items()
	_reset_attempts()
	_rebuild()
	if not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)


func _exit_tree() -> void:
	WordTrailAudio.stop()


func _on_viewport_resized() -> void:
	_rebuild()


func _load_items() -> Array[Dictionary]:
	var loaded: Array[Dictionary] = []
	if WordTrailContent.has_content(LOCATION_ID):
		var content: WordTrailContent = WordTrailContent.load_content(LOCATION_ID)
		if content != null:
			loaded = content.flat_items(STEP_ID)
	if loaded.size() != TOTAL_ITEMS:
		loaded.clear()
		for item: Dictionary in CLIENT_ITEMS:
			loaded.append(item)
	var out: Array[Dictionary] = []
	for item: Dictionary in loaded:
		out.append({
			"spoken": str(item.get("spoken", "")),
			"choices": (item.get("choices", []) as Array).duplicate(),
			"answer": str(item.get("answer", "")),
		})
	return out


func _reset_attempts() -> void:
	attempts_by_item.clear()
	item_first_try_correct.clear()
	for _i: int in items.size():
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


func _current_item() -> Dictionary:
	if item_index < 0 or item_index >= items.size():
		return {}
	return items[item_index]


# -----------------------------------------------------------------------------
# Layout
# -----------------------------------------------------------------------------

func _clear() -> void:
	WordTrailAudio.stop()
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_question_label = null
	_score_label = null
	_star_label = null
	_status_label = null
	_feedback_label = null
	_next_button = null
	_listen_button = null
	_replay_button = null
	_star_reward = null
	_choice_buttons.clear()
	_target_cards.clear()
	_progress_dots.clear()
	_progress_label = null
	_character_container = null
	_character_viewport = null
	_character_avatar = null
	_store_viewport = null


func _rebuild() -> void:
	if not is_inside_tree():
		return
	_clear()
	UIKit.begin(_layout_size())
	add_child_with_name(_build_backdrop(), "StoreBackdrop")

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "PageScroll"
	UIKit.full_rect(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	add_child(scroll)

	var page: MarginContainer = MarginContainer.new()
	page.name = "Page"
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var side: float = clampf(UIKit.safe_inset(_layout_size().x, true), 10.0, 26.0)
	var vert: float = clampf(UIKit.safe_inset(_layout_size().y, false), 4.0, 6.0)
	page.add_theme_constant_override("margin_left", int(round(UIKit.px(side))))
	page.add_theme_constant_override("margin_right", int(round(UIKit.px(side))))
	page.add_theme_constant_override("margin_top", int(round(UIKit.px(vert))))
	page.add_theme_constant_override("margin_bottom", int(round(UIKit.px(vert))))
	scroll.add_child(page)

	var root: VBoxContainer = VBoxContainer.new()
	root.name = "RootColumn"
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	page.add_child(root)

	root.add_child(_build_header())
	if completed:
		root.add_child(_build_completion_panel())
	else:
		root.add_child(_build_main_panel())
		root.add_child(_build_learning_panels())
		root.add_child(_build_progress_footer())
	call_deferred("_capture_layout_metrics")


func add_child_with_name(node: Node, node_name: String) -> void:
	node.name = node_name
	add_child(node)


# -----------------------------------------------------------------------------
# Backdrop
# -----------------------------------------------------------------------------

func _build_backdrop() -> Control:
	var root: Control = StoreBackdrop.new()
	root.name = "SariSariBackdrop"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return root


# -----------------------------------------------------------------------------
# Header
# -----------------------------------------------------------------------------

func _build_header() -> Control:
	var board: PanelContainer = PanelContainer.new()
	board.name = "HeaderSign"
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.add_theme_stylebox_override("panel", WQStyles.wooden_sign_compact())

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "HeaderRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	board.add_child(row)

	var home: Button = _pill_button("HOME", false, Vector2(84.0, 42.0))
	home.name = "HomeButton"
	home.icon = ArtLibrary.UI_ICON_HOME
	home.add_theme_constant_override("icon_max_width", int(round(UIKit.px(18.0))))
	home.add_theme_constant_override("h_separation", int(round(UIKit.px(4.0))))
	home.add_theme_font_size_override("font_size", _fs(13, 11, 11))
	home.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	home.pressed.connect(_on_back_pressed)
	row.add_child(home)

	var titles: VBoxContainer = VBoxContainer.new()
	titles.name = "HeaderTitles"
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.alignment = BoxContainer.ALIGNMENT_CENTER
	titles.add_theme_constant_override("separation", 0)
	row.add_child(titles)

	var dest: Label = UIKit.display_label("DESTINATION: " + DESTINATION_TEXT, 13,
		Color(1.0, 0.86, 0.48))
	dest.name = "DestinationLabel"
	dest.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dest.add_theme_font_size_override("font_size", _fs(13, 11, 12))
	dest.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	dest.add_theme_constant_override("outline_size", 2)
	titles.add_child(dest)

	var title: Label = UIKit.display_label(TITLE_TEXT.to_upper(), 26,
		Color(1.0, 0.97, 0.86))
	title.name = "TitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", _fs(26, 18, 20))
	title.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	title.add_theme_constant_override("outline_size", 3)
	titles.add_child(title)

	var step: Label = UIKit.display_label(STEP_TEXT, 13, Color(0.98, 0.93, 0.78))
	step.name = "StepLabel"
	step.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	step.add_theme_font_size_override("font_size", _fs(13, 11, 12))
	step.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	step.add_theme_constant_override("outline_size", 2)
	titles.add_child(step)

	var stats: VBoxContainer = VBoxContainer.new()
	stats.name = "StatsColumn"
	stats.custom_minimum_size = Vector2(UIKit.px(_lv(136.0, 120.0, 120.0)), 0.0)
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(stats)

	_question_label = UIKit.display_label(_question_counter_text(), 15,
		Color(1.0, 0.96, 0.82))
	_question_label.name = "QuestionCounter"
	_question_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_question_label.add_theme_font_size_override("font_size", _fs(15, 13, 13))
	_question_label.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	_question_label.add_theme_constant_override("outline_size", 2)
	stats.add_child(_question_label)

	_score_label = UIKit.display_label(_score_text(), 14, Color(0.92, 1.0, 0.84))
	_score_label.name = "ScoreLabel"
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_score_label.add_theme_font_size_override("font_size", _fs(14, 12, 12))
	_score_label.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	_score_label.add_theme_constant_override("outline_size", 2)
	stats.add_child(_score_label)

	_star_label = UIKit.display_label(_star_text(), 14, Color(1.0, 0.90, 0.40))
	_star_label.name = "StarLabel"
	_star_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_star_label.add_theme_font_size_override("font_size", _fs(14, 12, 12))
	_star_label.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	_star_label.add_theme_constant_override("outline_size", 2)
	stats.add_child(_star_label)
	return board


func _question_counter_text() -> String:
	return "Item %d of %d" % [clampi(item_index + 1, 1, TOTAL_ITEMS), TOTAL_ITEMS]


func _score_text() -> String:
	return "Score: %d / %d" % [score, TOTAL_ITEMS]


func _star_text() -> String:
	return "Stars: %d / %d" % [stars_earned, TOTAL_ITEMS]


# -----------------------------------------------------------------------------
# Main activity panel
# -----------------------------------------------------------------------------

func _build_main_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "MainPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", WQStyles.card_elevated())

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "ActivityColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(_lv(4.0, 3.0, 4.0)))))
	panel.add_child(column)

	var middle: BoxContainer = (VBoxContainer.new() if _portrait() else HBoxContainer.new())
	middle.name = "MainRow"
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.add_theme_constant_override("separation", int(round(UIKit.px(_lv(8.0, 6.0, 6.0)))))
	column.add_child(middle)
	middle.add_child(_build_scene_card())
	middle.add_child(_build_work_panel(_current_item()))
	return panel


func _build_scene_card() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "ScenePanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = 0.95
	panel.custom_minimum_size = Vector2(UIKit.px(_lv(330.0, 300.0, 0.0)),
		UIKit.px(_lv(250.0, 230.0, 200.0)))
	var box: StyleBoxFlat = WQStyles.card_soft()
	box.set_border_width_all(2)
	box.border_color = Color(0.55, 0.73, 0.42)
	box.set_corner_radius_all(int(round(UIKit.px(14.0))))
	box.content_margin_left = UIKit.px(3.0)
	box.content_margin_right = UIKit.px(3.0)
	box.content_margin_top = UIKit.px(3.0)
	box.content_margin_bottom = UIKit.px(3.0)
	panel.add_theme_stylebox_override("panel", box)

	var layer: Control = Control.new()
	layer.name = "SceneLayer"
	layer.clip_contents = true
	layer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(layer)

	_character_container = _create_store_display()
	_character_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_character_container)

	var plaque: PanelContainer = PanelContainer.new()
	plaque.name = "SceneTitlePlaque"
	plaque.set_anchors_preset(Control.PRESET_CENTER_TOP)
	plaque.offset_left = -UIKit.px(86.0)
	plaque.offset_right = UIKit.px(86.0)
	plaque.offset_top = UIKit.px(5.0)
	plaque.offset_bottom = UIKit.px(31.0)
	var plaque_box: StyleBoxFlat = WQStyles.wooden()
	plaque_box.content_margin_left = UIKit.px(8.0)
	plaque_box.content_margin_right = UIKit.px(8.0)
	plaque_box.content_margin_top = UIKit.px(1.0)
	plaque_box.content_margin_bottom = UIKit.px(1.0)
	plaque.add_theme_stylebox_override("panel", plaque_box)
	layer.add_child(plaque)
	var title: Label = UIKit.display_label("SARI-SARI STORE", 13,
		Color(1.0, 0.96, 0.84))
	title.name = "SceneTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", _fs(13, 11, 12))
	title.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	title.add_theme_constant_override("outline_size", 2)
	plaque.add_child(title)

	var bubble: PanelContainer = PanelContainer.new()
	bubble.name = "GuideBubble"
	bubble.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	bubble.offset_left = -UIKit.px(_lv(146.0, 128.0, 140.0))
	bubble.offset_right = -UIKit.px(6.0)
	bubble.offset_top = -UIKit.px(_lv(48.0, 42.0, 44.0))
	bubble.offset_bottom = -UIKit.px(6.0)
	var bubble_box: StyleBoxFlat = WQStyles.card_soft()
	bubble_box.bg_color = Color(1.0, 0.99, 0.92, 0.98)
	bubble_box.border_color = Color(0.72, 0.56, 0.30)
	bubble_box.set_border_width_all(2)
	bubble_box.set_corner_radius_all(int(round(UIKit.px(12.0))))
	bubble_box.content_margin_left = UIKit.px(6.0)
	bubble_box.content_margin_right = UIKit.px(6.0)
	bubble_box.content_margin_top = UIKit.px(2.0)
	bubble_box.content_margin_bottom = UIKit.px(2.0)
	bubble.add_theme_stylebox_override("panel", bubble_box)
	layer.add_child(bubble)
	var bubble_label: Label = UIKit.body_medium_label(
		"Listen, then tap\nthe word you heard!", 11, true, true)
	bubble_label.name = "GuideBubbleText"
	bubble_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bubble_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bubble_label.add_theme_font_size_override("font_size", _fs(11, 10, 10))
	bubble_label.add_theme_color_override("font_color", WQColors.INK_SOFT)
	bubble_label.add_theme_constant_override("outline_size", 0)
	bubble.add_child(bubble_label)
	return panel


func _build_work_panel(item: Dictionary) -> Control:
	var work: VBoxContainer = VBoxContainer.new()
	work.name = "WorkColumn"
	work.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	work.size_flags_stretch_ratio = 1.25
	work.add_theme_constant_override("separation", int(round(UIKit.px(_lv(4.0, 3.0, 4.0)))))
	work.add_child(_build_target_strip())
	work.add_child(_build_audio_row())
	work.add_child(_build_prompt(item))
	work.add_child(_build_choices(item))
	work.add_child(_build_feedback_row())
	return work


func _build_target_strip() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "TargetWordPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = WQStyles.card_soft()
	box.bg_color = Color(1.0, 0.98, 0.90, 0.98)
	box.border_color = Color(0.80, 0.64, 0.34)
	box.set_border_width_all(2)
	box.set_corner_radius_all(int(round(UIKit.px(12.0))))
	box.content_margin_left = UIKit.px(6.0)
	box.content_margin_right = UIKit.px(6.0)
	box.content_margin_top = UIKit.px(2.0)
	box.content_margin_bottom = UIKit.px(2.0)
	panel.add_theme_stylebox_override("panel", box)

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "TargetWordsRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	panel.add_child(row)

	var caption: Label = UIKit.display_label("WORD CARDS", 11, WQColors.GREEN_DEEP)
	caption.name = "TargetWordsCaption"
	caption.add_theme_font_size_override("font_size", _fs(11, 10, 10))
	caption.add_theme_constant_override("outline_size", 0)
	row.add_child(caption)

	_target_cards.clear()
	for word: String in TARGET_WORDS:
		var card: PanelContainer = PanelContainer.new()
		card.name = "TargetWord_%s" % word
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(maxf(UIKit.px(_lv(76.0, 66.0, 64.0)), 44.0),
			maxf(UIKit.px(_lv(36.0, 32.0, 34.0)), 30.0))
		card.add_theme_stylebox_override("panel", _target_box(word, "normal"))
		var label: Label = UIKit.display_label(word, 18, WQColors.INK)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", _fs(18, 15, 16))
		label.add_theme_constant_override("outline_size", 0)
		card.add_child(label)
		row.add_child(card)
		_target_cards[word] = card
	return panel


func _target_box(word: String, state: String) -> StyleBoxFlat:
	var box: StyleBoxFlat = WQStyles.card_soft()
	box.bg_color = WORD_COLORS.get(word, WQColors.CREAM)
	box.border_color = Color(0.56, 0.44, 0.24)
	box.set_border_width_all(2)
	box.set_corner_radius_all(int(round(UIKit.px(9.0))))
	if state == "active":
		box.bg_color = Color(1.0, 0.94, 0.60)
		box.border_color = Color(0.86, 0.58, 0.10)
		box.set_border_width_all(4)
	elif state == "done":
		box.border_color = Color(0.24, 0.58, 0.24)
		box.set_border_width_all(3)
	return box


func _refresh_target_cards() -> void:
	for word: String in TARGET_WORDS:
		var card: PanelContainer = _target_cards.get(word) as PanelContainer
		if card == null or not is_instance_valid(card):
			continue
		var item: Dictionary = _current_item()
		var state: String = "normal"
		if not item.is_empty() and str(item.get("answer", "")) == word and answered:
			state = "done"
		card.add_theme_stylebox_override("panel", _target_box(word, state))


func _build_audio_row() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "ControlsRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))

	_listen_button = _pill_button("LISTEN", true, Vector2(138.0, 52.0))
	_listen_button.name = "ListenButton"
	_listen_button.icon = ArtLibrary.UI_ACTIVITY_SOUND
	_listen_button.add_theme_constant_override("icon_max_width", int(round(UIKit.px(22.0))))
	_listen_button.add_theme_font_size_override("font_size", _fs(18, 15, 16))
	_listen_button.pressed.connect(_on_listen_pressed)
	row.add_child(_listen_button)

	_replay_button = _pill_button("REPLAY", false, Vector2(124.0, 52.0))
	_replay_button.name = "ReplayButton"
	_replay_button.add_theme_font_size_override("font_size", _fs(18, 15, 16))
	_replay_button.pressed.connect(_on_replay_pressed)
	row.add_child(_replay_button)

	_status_label = UIKit.body_medium_label(
		"LISTEN says the word to find.", 12, true, true)
	_status_label.name = "AudioStatus"
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.add_theme_font_size_override("font_size", _fs(12, 11, 11))
	_status_label.add_theme_color_override("font_color", WQColors.INK_SOFT)
	_status_label.add_theme_constant_override("outline_size", 0)
	row.add_child(_status_label)
	return row


func _build_prompt(item: Dictionary) -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "RequestPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = WQStyles.instruction()
	box.bg_color = Color(1.0, 0.93, 0.60, 1.0)
	box.border_color = Color(0.80, 0.56, 0.14)
	box.set_border_width_all(2)
	box.set_corner_radius_all(int(round(UIKit.px(10.0))))
	box.content_margin_left = UIKit.px(8.0)
	box.content_margin_right = UIKit.px(8.0)
	box.content_margin_top = UIKit.px(2.0)
	box.content_margin_bottom = UIKit.px(2.0)
	panel.add_theme_stylebox_override("panel", box)
	var request: Label = UIKit.display_label(
		"Tap the word that matches what you heard.", 16, WQColors.WOOD_DARK)
	request.name = "RequestText"
	request.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	request.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	request.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	request.add_theme_constant_override("outline_size", 0)
	panel.add_child(request)
	return panel


func _build_choices(item: Dictionary) -> Control:
	var holder: VBoxContainer = VBoxContainer.new()
	holder.name = "ChoicesHolder"
	holder.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "ChoicesRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	holder.add_child(row)
	_choice_buttons.clear()
	var choices: Array = item.get("choices", []) as Array
	for i: int in choices.size():
		var word: String = str(choices[i])
		var button: Button = _create_choice_button(word, i)
		button.name = "Choice_%s" % word.to_lower()
		row.add_child(button)
		_choice_buttons.append(button)
	return holder


func _create_choice_button(word: String, index: int) -> Button:
	var button: Button = Button.new()
	button.text = word
	button.focus_mode = Control.FOCUS_NONE
	button.clip_text = false
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size = Vector2(
		maxf(UIKit.px(_lv(168.0, 140.0, 150.0)), 96.0),
		maxf(UIKit.px(_lv(84.0, 70.0, 76.0)), 64.0))
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_override("font", UIKit.font_display_face())
	button.add_theme_font_size_override("font_size", _fs(32, 26, 28))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_focus_color", "font_disabled_color"]:
		button.add_theme_color_override(state, WQColors.INK)
	_style_choice_button(button, "normal")
	button.pressed.connect(_on_choice_pressed.bind(word, button))
	return button


func _word_fill(word: String, index: int = 0) -> Color:
	return WORD_COLORS.get(word.strip_edges().to_lower(),
		CHOICE_FALLBACK_FILLS[index % CHOICE_FALLBACK_FILLS.size()])


func _choice_fill(button: Button) -> Color:
	var index: int = maxi(0, _choice_buttons.find(button))
	return _word_fill(button.text, index)


func _style_choice_button(button: Button, state: String) -> void:
	if button == null or not is_instance_valid(button):
		return
	var fill: Color = _choice_fill(button)
	var edge: Color = Color(0.52, 0.40, 0.24)
	if state == "correct":
		fill = Color(0.64, 0.90, 0.58)
		edge = Color(0.20, 0.56, 0.20)
	elif state == "wrong":
		fill = Color(1.0, 0.70, 0.70)
		edge = Color(0.76, 0.24, 0.28)
	elif state == "disabled":
		fill = fill.lerp(Color(0.86, 0.86, 0.86), 0.42)
	for state_name: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		button.add_theme_stylebox_override(state_name,
			WQStyles.answer(fill, edge, state_name if state_name != "hover_pressed" else "pressed"))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _build_feedback_row() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "FeedbackRow"
	row.custom_minimum_size = Vector2(0.0, maxf(UIKit.px(36.0), 36.0))
	row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))

	_feedback_label = UIKit.body_medium_label("", 14, true, true)
	_feedback_label.name = "FeedbackLabel"
	_feedback_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_feedback_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_label.add_theme_font_size_override("font_size", _fs(14, 12, 13))
	_feedback_label.add_theme_constant_override("outline_size", 0)
	row.add_child(_feedback_label)

	_star_reward = _build_star_reward()
	_star_reward.visible = false
	row.add_child(_star_reward)

	_next_button = _pill_button("NEXT", true, Vector2(112.0, 44.0))
	_next_button.name = "NextButton"
	_next_button.text = "FINISH" if item_index >= TOTAL_ITEMS - 1 else "NEXT"
	_next_button.visible = false
	_next_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_next_button.pressed.connect(_on_next_pressed)
	row.add_child(_next_button)
	return row


func _build_star_reward() -> Control:
	var holder: HBoxContainer = HBoxContainer.new()
	holder.name = "StarReward"
	holder.alignment = BoxContainer.ALIGNMENT_CENTER
	holder.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	var icon: TextureRect = TextureRect.new()
	icon.name = "StarRewardIcon"
	icon.texture = ArtLibrary.UI_STAR
	icon.custom_minimum_size = Vector2(UIKit.px(30.0), UIKit.px(30.0))
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(icon)
	var label: Label = UIKit.display_label("+1 STAR", 16, Color(0.76, 0.48, 0.02))
	label.name = "StarRewardLabel"
	label.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	label.add_theme_constant_override("outline_size", 0)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	holder.add_child(label)
	return holder


# -----------------------------------------------------------------------------
# Instructional panels
# -----------------------------------------------------------------------------

func _build_learning_panels() -> Control:
	var row: BoxContainer = (VBoxContainer.new() if _portrait() else HBoxContainer.new())
	row.name = "LearningPanels"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_theme_constant_override("separation", int(round(UIKit.px(_lv(6.0, 5.0, 6.0)))))
	# On a very short landscape window only the essential task survives; the
	# instructional panels are secondary and come back as soon as there is room.
	if not _portrait() and _layout_size().y <= 520.0:
		row.visible = false
		row.custom_minimum_size = Vector2.ZERO
		return row
	row.add_child(_build_instructions_panel())
	# Sample Item is the next panel to give up space when the screen is short.
	if _portrait() or _layout_size().y > 520.0:
		row.add_child(_build_sample_panel())
	# More Examples is the first panel to give up space on short or narrow screens.
	if not _compact() and _layout_size().x >= 1000.0:
		row.add_child(_build_examples_panel())
	return row


func _build_instructions_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "InstructionsPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = 1.2
	var box: StyleBoxFlat = WQStyles.card_soft()
	box.bg_color = Color(1.0, 0.99, 0.91, 0.98)
	box.border_color = Color(0.88, 0.72, 0.40)
	box.set_border_width_all(2)
	box.set_corner_radius_all(int(round(UIKit.px(14.0))))
	box.content_margin_left = UIKit.px(10.0)
	box.content_margin_right = UIKit.px(10.0)
	box.content_margin_top = UIKit.px(6.0)
	box.content_margin_bottom = UIKit.px(6.0)
	panel.add_theme_stylebox_override("panel", box)

	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	panel.add_child(column)

	var title: Label = UIKit.display_label("Instructions: Store Word Cards", 16,
		WQColors.GREEN_DEEP)
	title.name = "InstructionsTitle"
	title.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)

	var rows: VBoxContainer = VBoxContainer.new()
	rows.name = "InstructionRows"
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", int(round(UIKit.px(1.0))))
	column.add_child(rows)
	for i: int in INSTRUCTIONS.size():
		rows.add_child(_instruction_row(i + 1, INSTRUCTIONS[i]))
	return panel


func _instruction_row(number: int, text: String) -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "InstructionRow%d" % number
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))

	var badge: PanelContainer = PanelContainer.new()
	var badge_box: StyleBoxFlat = StyleBoxFlat.new()
	badge_box.bg_color = Color(0.94, 0.44, 0.42)
	badge_box.set_corner_radius_all(int(round(UIKit.px(8.0))))
	badge_box.content_margin_left = UIKit.px(4.0)
	badge_box.content_margin_right = UIKit.px(4.0)
	badge.add_theme_stylebox_override("panel", badge_box)
	badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var badge_label: Label = UIKit.display_label(str(number), 11,
		Color(1.0, 0.98, 0.92))
	badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_label.add_theme_font_size_override("font_size", _fs(11, 9, 10))
	badge_label.add_theme_constant_override("outline_size", 0)
	badge.add_child(badge_label)
	row.add_child(badge)

	var label: Label = UIKit.body_medium_label(text, 12, true, true)
	label.name = "InstructionLabel%d" % number
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", _fs(12, 10, 11))
	label.add_theme_color_override("font_color", WQColors.INK)
	label.add_theme_constant_override("outline_size", 0)
	row.add_child(label)
	return row


func _build_sample_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "SampleItemPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = WQStyles.card_soft()
	box.bg_color = Color(0.92, 0.98, 1.0, 0.98)
	box.border_color = Color(0.50, 0.72, 0.88)
	box.set_border_width_all(2)
	box.set_corner_radius_all(int(round(UIKit.px(14.0))))
	box.content_margin_left = UIKit.px(10.0)
	box.content_margin_right = UIKit.px(10.0)
	box.content_margin_top = UIKit.px(6.0)
	box.content_margin_bottom = UIKit.px(6.0)
	panel.add_theme_stylebox_override("panel", box)

	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	panel.add_child(column)

	var title: Label = UIKit.display_label("Sample Item (Step 1)", 16,
		Color(0.14, 0.38, 0.58))
	title.name = "SampleTitle"
	title.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)

	var says: HBoxContainer = HBoxContainer.new()
	says.alignment = BoxContainer.ALIGNMENT_CENTER
	says.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	column.add_child(says)
	var sound: TextureRect = TextureRect.new()
	sound.texture = ArtLibrary.UI_ACTIVITY_SOUND
	sound.custom_minimum_size = Vector2(UIKit.px(26.0), UIKit.px(26.0))
	sound.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sound.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sound.mouse_filter = Control.MOUSE_FILTER_IGNORE
	says.add_child(sound)
	var says_label: Label = UIKit.body_medium_label(
		"The app says:  \"%s\"" % SAMPLE_SPOKEN, 14, true, false)
	says_label.name = "SampleSpoken"
	says_label.add_theme_font_size_override("font_size", _fs(14, 12, 13))
	says_label.add_theme_constant_override("outline_size", 0)
	says.add_child(says_label)

	var choices: HBoxContainer = HBoxContainer.new()
	choices.alignment = BoxContainer.ALIGNMENT_CENTER
	choices.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	column.add_child(choices)
	for i: int in SAMPLE_CHOICES.size():
		var word: String = SAMPLE_CHOICES[i]
		var is_correct: bool = word == SAMPLE_SPOKEN
		var chip: PanelContainer = PanelContainer.new()
		chip.name = "SampleChoice_%s" % word
		chip.custom_minimum_size = Vector2(UIKit.px(_lv(58.0, 50.0, 54.0)),
			UIKit.px(_lv(30.0, 26.0, 28.0)))
		var style: StyleBoxFlat = WQStyles.card_soft()
		# Identity colour first; the correct answer is marked with a green frame and
		# tick instead of recolouring the word.
		style.bg_color = _word_fill(word, i)
		style.border_color = Color(0.24, 0.56, 0.22) if is_correct else Color(0.52, 0.40, 0.24)
		style.set_border_width_all(3 if is_correct else 2)
		style.set_corner_radius_all(int(round(UIKit.px(8.0))))
		chip.add_theme_stylebox_override("panel", style)
		var chip_label: Label = UIKit.display_label(
			("%s ✓" % word) if is_correct else word, 14, WQColors.INK)
		chip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chip_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		chip_label.add_theme_font_size_override("font_size", _fs(14, 12, 13))
		chip_label.add_theme_constant_override("outline_size", 0)
		chip.add_child(chip_label)
		choices.add_child(chip)

	var star_row: HBoxContainer = HBoxContainer.new()
	star_row.alignment = BoxContainer.ALIGNMENT_CENTER
	star_row.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	column.add_child(star_row)
	var star: TextureRect = TextureRect.new()
	star.texture = ArtLibrary.UI_STAR
	star.custom_minimum_size = Vector2(UIKit.px(28.0), UIKit.px(28.0))
	star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	star_row.add_child(star)
	var correct: Label = UIKit.body_medium_label(
		"Correct!  You read the word is.", 14, true, false)
	correct.name = "SampleFeedback"
	correct.add_theme_font_size_override("font_size", _fs(14, 12, 13))
	correct.add_theme_color_override("font_color", Color(0.16, 0.48, 0.20))
	correct.add_theme_constant_override("outline_size", 0)
	star_row.add_child(correct)
	return panel


func _build_examples_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "MoreExamplesPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = WQStyles.card_soft()
	box.bg_color = Color(1.0, 0.97, 0.99, 0.98)
	box.border_color = Color(0.86, 0.58, 0.76)
	box.set_border_width_all(2)
	box.set_corner_radius_all(int(round(UIKit.px(14.0))))
	box.content_margin_left = UIKit.px(10.0)
	box.content_margin_right = UIKit.px(10.0)
	box.content_margin_top = UIKit.px(6.0)
	box.content_margin_bottom = UIKit.px(6.0)
	panel.add_theme_stylebox_override("panel", box)

	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	panel.add_child(column)

	var title: Label = UIKit.display_label("More Examples (Step 1)", 16,
		Color(0.62, 0.24, 0.44))
	title.name = "ExamplesTitle"
	title.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)

	for i: int in MORE_EXAMPLES.size():
		var example: Dictionary = MORE_EXAMPLES[i]
		var row: HBoxContainer = HBoxContainer.new()
		row.name = "ExampleRow%d" % (i + 1)
		row.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
		column.add_child(row)
		var badge: PanelContainer = PanelContainer.new()
		badge.custom_minimum_size = Vector2(UIKit.px(16.0), UIKit.px(16.0))
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var badge_box: StyleBoxFlat = StyleBoxFlat.new()
		badge_box.bg_color = Color(0.80, 0.46, 0.66)
		badge_box.set_corner_radius_all(int(round(UIKit.px(8.0))))
		badge.add_theme_stylebox_override("panel", badge_box)
		var badge_label: Label = UIKit.display_label(str(i + 1), 10,
			Color(1.0, 0.98, 0.94))
		badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge_label.add_theme_font_size_override("font_size", _fs(10, 9, 9))
		badge_label.add_theme_constant_override("outline_size", 0)
		badge.add_child(badge_label)
		row.add_child(badge)
		var says: Label = UIKit.body_medium_label(
			"App says: \"%s\"" % str(example.get("spoken", "")), 12, true, false)
		says.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		says.add_theme_font_size_override("font_size", _fs(12, 11, 11))
		says.add_theme_color_override("font_color", WQColors.INK_SOFT)
		says.add_theme_constant_override("outline_size", 0)
		row.add_child(says)
		for word: String in example.get("choices", []):
			var chip: PanelContainer = PanelContainer.new()
			var style: StyleBoxFlat = WQStyles.card_soft()
			style.bg_color = _word_fill(word)
			style.border_color = _word_fill(word).darkened(0.34)
			style.set_border_width_all(1)
			style.set_corner_radius_all(int(round(UIKit.px(6.0))))
			style.content_margin_left = UIKit.px(5.0)
			style.content_margin_right = UIKit.px(5.0)
			chip.add_theme_stylebox_override("panel", style)
			var chip_label: Label = UIKit.display_label(word, 12, WQColors.INK)
			chip_label.add_theme_font_size_override("font_size", _fs(12, 10, 10))
			chip_label.add_theme_constant_override("outline_size", 0)
			chip.add_child(chip_label)
			row.add_child(chip)
	return panel


func _build_progress_footer() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "ProgressPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = WQStyles.card_soft()
	box.bg_color = Color(1.0, 0.98, 0.91, 0.96)
	box.content_margin_left = UIKit.px(8.0)
	box.content_margin_right = UIKit.px(8.0)
	box.content_margin_top = UIKit.px(2.0)
	box.content_margin_bottom = UIKit.px(2.0)
	panel.add_theme_stylebox_override("panel", box)

	var row: HFlowContainer = HFlowContainer.new()
	row.name = "ProgressSummary"
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", int(round(UIKit.px(8.0))))
	row.add_theme_constant_override("v_separation", int(round(UIKit.px(2.0))))
	panel.add_child(row)

	var progress_label: Label = UIKit.body_medium_label(
		"Progress: %d / %d" % [correct_items, TOTAL_ITEMS], 12, true, false)
	progress_label.name = "ProgressLabel"
	_progress_label = progress_label
	progress_label.add_theme_font_size_override("font_size", _fs(12, 11, 11))
	progress_label.add_theme_color_override("font_color", WQColors.INK_SOFT)
	progress_label.add_theme_constant_override("outline_size", 0)
	row.add_child(progress_label)

	var dots: HBoxContainer = HBoxContainer.new()
	dots.name = "CheckpointRow"
	dots.alignment = BoxContainer.ALIGNMENT_CENTER
	dots.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	row.add_child(dots)
	_progress_dots.clear()
	for i: int in TOTAL_ITEMS:
		var dot: PanelContainer = PanelContainer.new()
		dot.name = "Checkpoint_%02d" % (i + 1)
		var side: float = maxf(UIKit.px(_lv(12.0, 9.0, 10.0)), 8.0)
		dot.custom_minimum_size = Vector2(side, side)
		dot.add_theme_stylebox_override("panel", _dot_box(i))
		dots.add_child(dot)
		_progress_dots.append(dot)
	return panel


func _dot_box(index: int) -> StyleBoxFlat:
	var fill: Color = Color(0.99, 0.96, 0.87)
	var edge: Color = Color(0.62, 0.52, 0.36)
	if index < item_index or (index == item_index and answered):
		fill = Color(0.42, 0.76, 0.36)
		edge = Color(0.20, 0.48, 0.18)
	elif index == item_index:
		fill = Color(1.0, 0.82, 0.30)
		edge = Color(0.72, 0.46, 0.08)
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(1)
	box.set_corner_radius_all(6)
	return box


# -----------------------------------------------------------------------------
# Shared widget helpers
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
	button.add_theme_font_size_override("font_size", _fs(15, 13, 13))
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
	return button


# -----------------------------------------------------------------------------
# Store display: the real 3D storefront plus the selected learner avatar
# -----------------------------------------------------------------------------

func _create_store_display() -> SubViewportContainer:
	var container: SubViewportContainer = SubViewportContainer.new()
	container.name = "StoreDisplay"
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	container.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var viewport: SubViewport = SubViewport.new()
	viewport.name = "StoreViewport"
	viewport.own_world_3d = true
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.size = Vector2i(640, 420)
	container.add_child(viewport)
	_store_viewport = viewport

	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.72, 0.88, 0.98)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.86, 0.90, 0.94)
	environment.ambient_light_energy = 0.72
	var world_environment: WorldEnvironment = WorldEnvironment.new()
	world_environment.environment = environment
	viewport.add_child(world_environment)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46.0, -34.0, 0.0)
	sun.light_energy = 0.95
	sun.light_color = Color(1.0, 0.97, 0.90)
	sun.shadow_enabled = false
	viewport.add_child(sun)

	var fill: DirectionalLight3D = DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-18.0, 138.0, 0.0)
	fill.light_energy = 0.30
	fill.light_color = Color(0.90, 0.94, 1.0)
	fill.shadow_enabled = false
	viewport.add_child(fill)

	# Warm counter lamp: lifts the hanging sachets, jars and shelf goods out of
	# the shadow of the awning so the tindahan reads clearly at small sizes.
	var lamp: OmniLight3D = OmniLight3D.new()
	lamp.name = "CounterLamp"
	lamp.position = Vector3(-2.4, 2.35, 0.6)
	lamp.light_color = Color(1.0, 0.90, 0.68)
	lamp.light_energy = 0.85
	lamp.omni_range = 8.0
	lamp.shadow_enabled = false
	viewport.add_child(lamp)

	var camera: Camera3D = Camera3D.new()
	camera.name = "StoreCamera"
	camera.fov = 50.0
	camera.position = Vector3(-9.4, 2.6, 4.4)
	camera.look_at_from_position(camera.position, Vector3(-1.8, 1.15, -0.6), Vector3.UP)
	camera.current = true
	viewport.add_child(camera)

	var set_root: Node3D = Node3D.new()
	set_root.name = "StoreDiorama"
	viewport.add_child(set_root)
	_build_store_diorama(set_root)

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
	avatar.position = Vector3(-5.1, 0.0, 2.6)
	avatar.rotation.y = -0.80
	_character_avatar = avatar
	if avatar.has_method("play_idle"):
		avatar.play_idle()
	return container


## A small stage built from the production storefront dressing: the same
## SariSariStorefront fixtures used beside the village store (awning, counter,
## hanging sachets, candy jars, goods shelf, rice sacks, price board), with a
## simple plaster wall and ground so it reads as the tindahan.
func _build_store_diorama(root: Node3D) -> void:
	var ground: MeshInstance3D = MeshInstance3D.new()
	ground.name = "Ground"
	var ground_mesh: BoxMesh = BoxMesh.new()
	ground_mesh.size = Vector3(26.0, 0.2, 26.0)
	ground.mesh = ground_mesh
	ground.material_override = WorldBuildingKit.flat_material(Color(0.55, 0.80, 0.42))
	ground.position = Vector3(0.0, -0.1, 0.0)
	root.add_child(ground)

	var path: MeshInstance3D = MeshInstance3D.new()
	path.name = "Path"
	var path_mesh: BoxMesh = BoxMesh.new()
	path_mesh.size = Vector3(9.0, 0.06, 3.2)
	path.mesh = path_mesh
	path.material_override = WorldBuildingKit.flat_material(Color(0.86, 0.74, 0.52))
	path.position = Vector3(-4.6, 0.0, 0.55)
	root.add_child(path)

	# The store building behind the fixtures: two wall segments leaving the
	# doorway lane open, plus a lintel.
	var plaster: Material = WorldBuildingKit.flat_material(Color(0.95, 0.88, 0.74))
	for segment: Array in [[-2.25, 1.5], [2.25, 1.5]]:
		var wall: MeshInstance3D = MeshInstance3D.new()
		wall.name = "StoreWall"
		var wall_mesh: BoxMesh = BoxMesh.new()
		wall_mesh.size = Vector3(0.5, 3.0, 3.0)
		wall.mesh = wall_mesh
		wall.material_override = plaster
		wall.position = Vector3(-2.05, 1.5, float(segment[0]))
		root.add_child(wall)
	var lintel: MeshInstance3D = MeshInstance3D.new()
	lintel.name = "StoreLintel"
	var lintel_mesh: BoxMesh = BoxMesh.new()
	lintel_mesh.size = Vector3(0.5, 0.9, 1.5)
	lintel.mesh = lintel_mesh
	lintel.material_override = plaster
	lintel.position = Vector3(-2.05, 2.55, 0.0)
	root.add_child(lintel)
	var floor: MeshInstance3D = MeshInstance3D.new()
	floor.name = "StoreFloor"
	var floor_mesh: BoxMesh = BoxMesh.new()
	floor_mesh.size = Vector3(2.2, 0.12, 6.0)
	floor.mesh = floor_mesh
	floor.material_override = WorldBuildingKit.flat_material(Color(0.72, 0.62, 0.46))
	floor.position = Vector3(-1.2, 0.06, 0.0)
	root.add_child(floor)

	var front: Node3D = Node3D.new()
	front.name = "Storefront"
	root.add_child(front)
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "StoreBody"
	front.add_child(body)
	SariSariStorefront.build(front, body, Vector3.ZERO, 4.0, 6.0)


# -----------------------------------------------------------------------------
# Gameplay
# -----------------------------------------------------------------------------

func _play_target_word() -> void:
	var item: Dictionary = _current_item()
	if item.is_empty():
		return
	WordTrailAudio.stop()
	last_audio_request = str(item.get("spoken", ""))
	last_audio_ok = WordTrailAudio.speak_word(last_audio_request)
	if _status_label != null and is_instance_valid(_status_label):
		_status_label.text = ("Listen and tap the word you heard." if last_audio_ok
			else "No voice available - ask a teacher to say the word.")


func _on_listen_pressed() -> void:
	if completed:
		return
	listen_press_count += 1
	_play_target_word()


func _on_replay_pressed() -> void:
	if completed:
		return
	replay_press_count += 1
	_play_target_word()


func _on_choice_pressed(choice: String, chosen: Button) -> void:
	if answered or completed:
		return
	var item: Dictionary = _current_item()
	if item.is_empty() or item_index < 0 or item_index >= attempts_by_item.size():
		return
	choice_press_count += 1
	last_tapped = choice
	attempts_by_item[item_index] = int(attempts_by_item[item_index]) + 1
	var correct: bool = _normalise(choice) == _normalise(str(item.get("answer", "")))
	WordTrailAudio.stop()

	if not correct:
		_style_choice_button(chosen, "wrong")
		chosen.disabled = true
		chosen.mouse_default_cursor_shape = Control.CURSOR_ARROW
		Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
		_set_feedback("Try again! Listen carefully and tap the word.", false)
		return

	answered = true
	item_first_try_correct[item_index] = int(attempts_by_item[item_index]) == 1
	score += 1
	stars_earned += 1
	correct_items += 1
	_style_choice_button(chosen, "correct")
	for button: Button in _choice_buttons:
		if button != chosen:
			_style_choice_button(button, "disabled")
			button.disabled = true
			button.mouse_default_cursor_shape = Control.CURSOR_ARROW
	_update_stats_labels()
	_refresh_target_cards()
	Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
	_set_feedback("Correct!  You read the word %s." % str(item.get("answer", "")),
		true)
	if _star_reward != null and is_instance_valid(_star_reward):
		_star_reward.visible = true
	_set_next_visible(true)


func _normalise(value: String) -> String:
	return value.strip_edges().to_lower()


func _set_feedback(text: String, correct: bool) -> void:
	last_feedback = text
	last_feedback_correct = correct
	if _feedback_label != null and is_instance_valid(_feedback_label):
		_feedback_label.text = text
		_feedback_label.add_theme_color_override("font_color",
			Color(0.16, 0.48, 0.20) if correct else Color(0.62, 0.22, 0.20))


func _set_next_visible(visible: bool) -> void:
	if _next_button != null and is_instance_valid(_next_button):
		_next_button.visible = visible


func _update_stats_labels() -> void:
	if _question_label != null and is_instance_valid(_question_label):
		_question_label.text = _question_counter_text()
	if _score_label != null and is_instance_valid(_score_label):
		_score_label.text = _score_text()
	if _star_label != null and is_instance_valid(_star_label):
		_star_label.text = _star_text()
	_refresh_progress_footer()


## The footer reports completed items (one per correct answer), so it has to be
## repainted the moment an answer is scored -- otherwise it lags one item behind
## the header until the NEXT rebuild.
func _refresh_progress_footer() -> void:
	if _progress_label != null and is_instance_valid(_progress_label):
		_progress_label.text = "Progress: %d / %d" % [correct_items, TOTAL_ITEMS]
	for i: int in _progress_dots.size():
		var dot: PanelContainer = _progress_dots[i]
		if dot != null and is_instance_valid(dot):
			dot.add_theme_stylebox_override("panel", _dot_box(i))


func _on_next_pressed() -> void:
	if not answered or completed:
		return
	next_press_count += 1
	answered = false
	if item_index + 1 >= items.size():
		_finish()
		return
	item_index += 1
	_rebuild()


func _finish() -> void:
	if completed:
		return
	completed = true
	answered = true
	if not completion_recorded:
		completion_recorded = true
		var total := items.size()
		GameState.record_word_trail_step(LOCATION_ID, STEP_ID, score, total,
			missed.duplicate())
		Session1Audio.play_sfx(Session1Audio.KEY_COMPLETE)
	_rebuild()


func _build_completion_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "CompletionPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", WQStyles.card_elevated())

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "CompletionColumn"
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	panel.add_child(column)

	var rating: int = 3 if score >= 18 else 2 if score >= 14 else 1 if score >= 8 else 0
	var star_row: HBoxContainer = UIKit.star_row(rating, 3, 38)
	star_row.name = "CompletionStarsRow"
	column.add_child(star_row)

	var heading: Label = UIKit.display_label(
		"STORE WORD CARDS COMPLETE!", 26, WQColors.GREEN_DEEP)
	heading.name = "CompletionTitle"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.add_theme_font_size_override("font_size", _fs(26, 20, 22))
	heading.add_theme_constant_override("outline_size", 0)
	column.add_child(heading)

	var message: Label = UIKit.body_medium_label(
		"Great job! You listened, read and matched all the store words.", 16, true, true)
	message.name = "CompletionMessage"
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.add_theme_font_size_override("font_size", _fs(16, 14, 15))
	message.add_theme_color_override("font_color", WQColors.GREEN_DEEP)
	message.add_theme_constant_override("outline_size", 0)
	column.add_child(message)

	var stats: Array = [
		["CompletionScore", "Score: %d / %d" % [score, TOTAL_ITEMS]],
		["CompletionCompleted", "Questions completed: %d / %d" % [TOTAL_ITEMS, TOTAL_ITEMS]],
		["CompletionStars", "Stars earned: %d / %d" % [stars_earned, TOTAL_ITEMS]],
		["CompletionMissed", "Words to review: %s" % _format_word_list(missed)],
	]
	for entry: Array in stats:
		var label: Label = UIKit.body_medium_label(str(entry[1]), 14, true, true)
		label.name = str(entry[0])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", _fs(14, 12, 13))
		label.add_theme_color_override("font_color", WQColors.INK)
		label.add_theme_constant_override("outline_size", 0)
		column.add_child(label)

	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.name = "CompletionButtons"
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	column.add_child(buttons)

	var replay: Button = _pill_button("REPLAY ACTIVITY", true, Vector2(180.0, 52.0))
	replay.name = "ReplayActivityButton"
	replay.pressed.connect(_on_replay_activity_pressed)
	buttons.add_child(replay)

	var back: Button = _pill_button("BACK TO MAP", false, Vector2(180.0, 52.0))
	back.name = "BackToMapButton"
	back.pressed.connect(_on_back_pressed)
	buttons.add_child(back)
	return panel


func _format_word_list(words: Array) -> String:
	if words.is_empty():
		return "None"
	var out: Array[String] = []
	for word: String in words:
		var upper: String = word.to_upper()
		if not out.has(upper):
			out.append(upper)
	return ", ".join(out)


func _on_replay_activity_pressed() -> void:
	WordTrailAudio.stop()
	item_index = 0
	score = 0
	stars_earned = 0
	correct_items = 0
	answered = false
	completed = false
	missed.clear()
	_reset_attempts()
	_rebuild()


func _on_back_pressed() -> void:
	home_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if suppress_navigation:
		return
	GameState.active_session_id = LOCATION_ID
	var router: Node = get_node_or_null("/root/SceneRouter")
	if router != null and router.has_method("goto_scene_faded"):
		router.call("goto_scene_faded", WORD_TRAIL_SCENE)


# -----------------------------------------------------------------------------
# Layout metrics (QA aid: proves the no-scroll budget per screen)
# -----------------------------------------------------------------------------

func _capture_layout_metrics() -> void:
	# Three frames lets fonts and containers settle so the measured minimum is the
	# real one, not a half-laid-out intermediate.
	for _i: int in 3:
		await get_tree().process_frame
	if not is_inside_tree():
		return
	var scroll: ScrollContainer = find_child("PageScroll", true, false) as ScrollContainer
	var page: Control = scroll.get_child(0) as Control if scroll and scroll.get_child_count() > 0 else null
	layout_metrics = {
		"viewport": _layout_size(),
		"phase": "complete" if completed else "item",
		"scroll_height": scroll.size.y if scroll else 0.0,
		"scroll_content_height": page.size.y if page else 0.0,
		"scroll_natural_min_height": page.get_combined_minimum_size().y if page else 0.0,
		"scrollbar_visible": scroll.get_v_scroll_bar().visible if scroll else false,
	}
	for section: String in ["HeaderSign", "MainPanel", "ScenePanel", "TargetWordPanel",
			"ChoicesRow", "ControlsRow", "FeedbackRow", "InstructionsPanel",
			"SampleItemPanel", "MoreExamplesPanel", "ProgressPanel", "CompletionPanel"]:
		var node: Control = find_child(section, true, false) as Control
		layout_metrics["section_" + section] = node.size.y if node else 0.0
		layout_metrics["min_" + section] = node.get_combined_minimum_size().y if node else 0.0
	print("[SariSariWordCards][layout] %s" % JSON.stringify(layout_metrics))


# -----------------------------------------------------------------------------
# Painted backdrop
# -----------------------------------------------------------------------------

## Soft storybook wash behind the activity: warm sky, distant greenery and a
## wooden store counter along the bottom, so the panels sit on a place rather
## than a flat colour.
class StoreBackdrop extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	## A calm, cohesive sari-sari morning: soft sky gradient, a warm sun and two
	## green ridge layers. No awning stripes or repeated props, so the backdrop
	## supports the 3D storefront and the learning panels instead of competing.
	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		if r.size.x <= 2.0 or r.size.y <= 2.0:
			return
		var w: float = r.size.x
		var h: float = r.size.y
		var bands: int = 30
		var top: Color = Color(0.70, 0.89, 0.99)
		var bottom: Color = Color(1.0, 0.97, 0.88)
		for i: int in bands:
			var t: float = float(i) / float(bands - 1)
			draw_rect(Rect2(0.0, h * float(i) / float(bands), w,
				h / float(bands) + 1.0), top.lerp(bottom, t))
		# Warm sun with a soft halo.
		var sun: Vector2 = Vector2(w * 0.84, h * 0.14)
		var sun_r: float = minf(w, h) * 0.055
		draw_circle(sun, sun_r * 1.9, Color(1.0, 0.95, 0.70, 0.30))
		draw_circle(sun, sun_r, Color(1.0, 0.93, 0.58, 0.90))
		# Green ridges, low on the screen so the panels stay readable.
		draw_colored_polygon(PackedVector2Array([
			Vector2(0.0, h * 0.62), Vector2(w * 0.20, h * 0.50),
			Vector2(w * 0.44, h * 0.60), Vector2(w * 0.68, h * 0.48),
			Vector2(w, h * 0.58), Vector2(w, h), Vector2(0.0, h),
		]), Color(0.56, 0.80, 0.47))
		draw_colored_polygon(PackedVector2Array([
			Vector2(0.0, h * 0.72), Vector2(w * 0.26, h * 0.62),
			Vector2(w * 0.52, h * 0.71), Vector2(w * 0.76, h * 0.61),
			Vector2(w, h * 0.70), Vector2(w, h), Vector2(0.0, h),
		]), Color(0.47, 0.73, 0.40))
