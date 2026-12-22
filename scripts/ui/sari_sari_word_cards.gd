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

## Full-screen framing of the real Sari-Sari Store. The learning column covers
## the left of the screen, so the store and the selected learner stay in the open right.
const STORE_CAMERA_OFFSET: Vector3 = Vector3(-10.0, 3.8, 12.0)
const STORE_CAMERA_PITCH_DEGREES: float = -5.5
const STORE_CAMERA_YAW_DEGREES: float = -10.8
const STORE_AVATAR_OFFSET: Vector3 = Vector3(-7.5, 0.0, 8.0)
const STORE_CAMERA_OFFSET_PORTRAIT: Vector3 = Vector3(-10.0, 3.8, 12.0)
const STORE_CAMERA_PITCH_PORTRAIT: float = -4.0
const STORE_CAMERA_YAW_PORTRAIT: float = -39.8
const STORE_AVATAR_OFFSET_PORTRAIT: Vector3 = Vector3(-5.0, 0.0, 6.0)

const LOCATION_ID: String = "sari_sari_store"
const STEP_ID: String = "step1"
const DESTINATION_TEXT: String = "SARI-SARI STORE"
const TITLE_TEXT: String = "Store Word Cards"
const STEP_TEXT: String = "STEP 1: LEARN"
const TOTAL_ITEMS: int = 20

## The five target words in the client's exact order.
const TARGET_WORDS: Array[String] = ["is", "this", "your", "yes", "it"]
## One stage at a time on the page: explore the word cards, then the formal
## 20-item assessment. RESULTS is the existing completed phase.
const STAGE_EXPLORE: String = "explore"
const STAGE_PRACTICE: String = "practice"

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
	"Look at the five word cards.",
	"Tap a card, then LISTEN.",
	"Read the word out loud.",
	"Choose the word you heard.",
	"Tap your answer.",
]

## The five target words keep one identity colour everywhere on the screen: the
## target cards and the assessment choices. Correct/wrong feedback still
## overrides it with green/red so the answer state is never mistaken for a word
## colour.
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
var stage: String = STAGE_EXPLORE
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
## Every spoken prompt goes through _play_word(); this counter lets a test prove
## that a UI rebuild alone never replays the question.
var audio_request_count: int = 0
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
var _active_word: String = ""
var _explored_words: Array[String] = []
var _progress_dots: Array[PanelContainer] = []
var _progress_label: Label = null
var _store_viewport: SubViewport = null
var _store_scene: SubViewportContainer = null
var _store_world: Node3D = null
var _store_camera: Camera3D = null
var _store_avatar: Player3D = null
var _store_idle_timer: Timer = null
var _sky_fallback: ColorRect = null
var store_ready: bool = false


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
	# AGENTS.md section 6: no text in this activity renders below 20 px.
	if _portrait():
		return maxi(20, portrait if portrait > 0 else int(round(float(base) * 0.94)))
	if _compact():
		return maxi(20, int(round(float(base) * 0.92)))
	return maxi(20, base)


func _current_item() -> Dictionary:
	if item_index < 0 or item_index >= items.size():
		return {}
	return items[item_index]


# -----------------------------------------------------------------------------
# Layout
# -----------------------------------------------------------------------------

func _clear() -> void:
	WordTrailAudio.stop()
	# The full-screen 3D store background and its sky fallback are permanent
	# children: never detached, rebuilt or freed here, so exactly one
	# VillageWorld lives for the whole activity entry.
	for child: Node in get_children():
		if child == _store_scene or child == _sky_fallback:
			continue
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


func _rebuild() -> void:
	if not is_inside_tree():
		return
	_clear()
	UIKit.begin(_layout_size())
	_mount_store_background()
	_apply_store_composition()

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
		root.add_child(_build_stage_body())
	call_deferred("_capture_layout_metrics")


## One learning stage at a time. The 3D world is a permanent child, so the
## stage rebuild never touches it.
func _build_stage_body() -> Control:
	var box: VBoxContainer = VBoxContainer.new()
	box.name = "StageBody"
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	if stage == STAGE_PRACTICE:
		box.add_child(_build_practice_stage())
	else:
		box.add_child(_build_explore_stage())
	return box


## Stage 1: explore the five word cards before any assessment.
func _build_explore_stage() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "ExplorePanel"
	panel.size_flags_horizontal = (Control.SIZE_EXPAND_FILL if _panel_width() <= 0.0
		else Control.SIZE_SHRINK_BEGIN)
	panel.custom_minimum_size = Vector2(_panel_width(), 0.0)
	panel.add_theme_stylebox_override("panel", WQStyles.card_elevated())

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "ExploreColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	panel.add_child(column)
	column.add_child(_build_target_strip())
	column.add_child(_build_audio_row())
	column.add_child(_build_instructions_panel())

	var start: Button = _pill_button("START PRACTICE", true, Vector2(280.0, 88.0))
	start.name = "StartButton"
	start.add_theme_font_size_override("font_size", _fs(34, 26))
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start.pressed.connect(_on_start_practice_pressed)
	column.add_child(start)
	return panel


## Stage 2: the formal 20-item listening assessment.
func _build_practice_stage() -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	column.name = "PracticeStage"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	column.add_child(_build_main_panel())
	column.add_child(_build_progress_footer())
	return column


## The introduction is the only pre-assessment step: this goes straight to item
## 1 of 20 and speaks it. No sample or demonstration stage exists.
func _on_start_practice_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	# The card selection belongs to the word-card stage only.
	_active_word = ""
	stage = STAGE_PRACTICE
	item_index = 0
	answered = false
	_rebuild()
	_play_question_audio()


func add_child_with_name(node: Node, node_name: String) -> void:
	node.name = node_name
	add_child(node)


# -----------------------------------------------------------------------------
# Full-screen 3D Sari-Sari Store
# -----------------------------------------------------------------------------

## Width of the learning column. Zero means full width (portrait or very narrow);
## otherwise the right side stays open for the real 3D store.
func _panel_width() -> float:
	var view: Vector2 = _layout_size()
	if _portrait() or view.x < 700.0:
		return 0.0
	return view.x * 0.62


## The 3D background is mounted once and stays mounted for every phase. Later
## page children are added after it, so the UI always draws on top.
func _mount_store_background() -> void:
	if _sky_fallback == null or not is_instance_valid(_sky_fallback):
		_sky_fallback = ColorRect.new()
		_sky_fallback.name = "SkyFallback"
		_sky_fallback.color = Color(0.66, 0.86, 0.99)
		_sky_fallback.set_anchors_preset(Control.PRESET_FULL_RECT)
		_sky_fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_sky_fallback)
	var scene: SubViewportContainer = _ensure_store_scene()
	if scene != null and scene.get_parent() == null:
		add_child(scene)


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

	var home: Button = _pill_button("BACK", false, Vector2(110.0, 88.0))
	home.name = "HomeButton"
	home.add_theme_font_size_override("font_size", _fs(28, 22))
	home.icon = ArtLibrary.UI_ICON_HOME
	home.add_theme_constant_override("icon_max_width", int(round(UIKit.px(18.0))))
	home.add_theme_constant_override("h_separation", int(round(UIKit.px(4.0))))
	home.add_theme_font_size_override("font_size", _fs(22, 20, 20))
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
	dest.add_theme_font_size_override("font_size", _fs(22, 20, 20))
	dest.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	dest.add_theme_constant_override("outline_size", 2)
	titles.add_child(dest)

	var title: Label = UIKit.display_label(TITLE_TEXT.to_upper(), 26,
		Color(1.0, 0.97, 0.86))
	title.name = "TitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", _fs(30, 24, 26))
	title.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	title.add_theme_constant_override("outline_size", 3)
	titles.add_child(title)

	var step: Label = UIKit.display_label(STEP_TEXT, 13, Color(0.98, 0.93, 0.78))
	step.name = "StepLabel"
	step.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	step.add_theme_font_size_override("font_size", _fs(22, 20, 20))
	step.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	step.add_theme_constant_override("outline_size", 2)
	titles.add_child(step)

	var stats: VBoxContainer = VBoxContainer.new()
	stats.name = "StatsColumn"
	stats.custom_minimum_size = Vector2(UIKit.px(_lv(170.0, 150.0, 140.0)), 0.0)
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(stats)

	_question_label = UIKit.display_label(_question_counter_text(), 15,
		Color(1.0, 0.96, 0.82))
	_question_label.name = "QuestionCounter"
	_question_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_question_label.add_theme_font_size_override("font_size", _fs(22, 20, 20))
	_question_label.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	_question_label.add_theme_constant_override("outline_size", 2)
	stats.add_child(_question_label)

	_score_label = UIKit.display_label(_score_text(), 14, Color(0.92, 1.0, 0.84))
	_score_label.name = "ScoreLabel"
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_score_label.add_theme_font_size_override("font_size", _fs(22, 20, 20))
	_score_label.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	_score_label.add_theme_constant_override("outline_size", 2)
	stats.add_child(_score_label)

	_star_label = UIKit.display_label(_star_text(), 14, Color(1.0, 0.90, 0.40))
	_star_label.name = "StarLabel"
	_star_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_star_label.add_theme_font_size_override("font_size", _fs(22, 20, 20))
	_star_label.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	_star_label.add_theme_constant_override("outline_size", 2)
	stats.add_child(_star_label)
	return board


func _question_counter_text() -> String:
	return "Item %d of %d" % [clampi(item_index + 1, 1, TOTAL_ITEMS), TOTAL_ITEMS]


func _score_text() -> String:
	# During play this is the running count of completed items; at completion
	# the header must agree with the result panel, so it reports the actual
	# first-attempt performance instead of a perfect completion count.
	if completed:
		return "First try: %d / %d" % [_first_try_count(), TOTAL_ITEMS]
	return "Score: %d / %d" % [score, TOTAL_ITEMS]


func _star_text() -> String:
	if completed:
		return "Stars: %d / 3" % _performance_rating()
	return "Stars: %d / %d" % [stars_earned, TOTAL_ITEMS]


# -----------------------------------------------------------------------------
# Main activity panel
# -----------------------------------------------------------------------------

func _build_main_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "MainPanel"
	panel.size_flags_horizontal = (Control.SIZE_EXPAND_FILL if _panel_width() <= 0.0
		else Control.SIZE_SHRINK_BEGIN)
	panel.custom_minimum_size = Vector2(_panel_width(), 0.0)
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	panel.add_theme_stylebox_override("panel", WQStyles.card_elevated())

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "ActivityColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(_lv(4.0, 3.0, 4.0)))))
	panel.add_child(column)

	column.add_child(_build_work_panel(_current_item()))
	return panel


func _build_work_panel(item: Dictionary) -> Control:
	var work: VBoxContainer = VBoxContainer.new()
	work.name = "WorkColumn"
	work.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	work.size_flags_stretch_ratio = 1.25
	work.add_theme_constant_override("separation", int(round(UIKit.px(_lv(4.0, 3.0, 4.0)))))
	work.add_child(_build_audio_row())
	if stage == STAGE_EXPLORE:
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
	box.content_margin_top = UIKit.px(0.0)
	box.content_margin_bottom = UIKit.px(0.0)
	panel.add_theme_stylebox_override("panel", box)

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "TargetWordsRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	panel.add_child(row)

	var caption: Label = UIKit.display_label("WORD CARDS", 11, WQColors.GREEN_DEEP)
	caption.name = "TargetWordsCaption"
	caption.add_theme_font_size_override("font_size", _fs(22, 20, 20))
	caption.add_theme_constant_override("outline_size", 0)
	row.add_child(caption)

	_target_cards.clear()
	for word: String in TARGET_WORDS:
		var card: Button = Button.new()
		card.name = "TargetWord_%s" % word
		card.text = word
		card.focus_mode = Control.FOCUS_NONE
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(maxf(UIKit.px(_lv(96.0, 76.0, 70.0)), 60.0),
			maxf(UIKit.px(_lv(48.0, 40.0, 42.0)), 44.0))
		card.add_theme_font_override("font", UIKit.font_display_face())
		card.add_theme_font_size_override("font_size", _fs(32, 24, 26))
		for state: String in ["font_color", "font_hover_color", "font_pressed_color",
				"font_focus_color", "font_disabled_color"]:
			card.add_theme_color_override(state, WQColors.INK)
		var style: StyleBoxFlat = _target_box(word, "normal")
		for state: String in ["normal", "hover", "pressed", "focus"]:
			card.add_theme_stylebox_override(state, style)
		card.pressed.connect(_on_target_card_pressed.bind(word))
		row.add_child(card)
		_target_cards[word] = card
	return panel


## A word card is selectable: it becomes the active word for LISTEN/REPLAY and
## is marked explored once opened, so the learner can visit all five.
func _on_target_card_pressed(word: String) -> void:
	_active_word = word
	if not _explored_words.has(word):
		_explored_words.append(word)
	_refresh_target_cards()
	_play_active_word()


## The word the audio controls must speak. The explored card is authoritative
## only while the learner is still on the word cards; every other stage uses the
## current item, so an old card can never override an assessment question.
func _audio_target_word() -> String:
	if stage == STAGE_EXPLORE and not _active_word.is_empty():
		return _active_word
	return str(_current_item().get("spoken", ""))


func _play_active_word() -> void:
	_play_word(_audio_target_word())


## One guarded entry point for every spoken prompt (card, LISTEN, REPLAY and the
## automatic question prompt). The previous voice is stopped first, so prompts
## never overlap and a stale item can never keep talking.
func _play_word(word: String) -> void:
	if word.is_empty() or completed:
		return
	audio_request_count += 1
	WordTrailAudio.stop()
	last_audio_request = word
	# The five target words must always use their recorded Joanna clips. A
	# missing or invalid file is reported explicitly and never silently
	# replaced by the device TTS voice.
	if TARGET_WORDS.has(_normalise(word)) and not Session1Audio.has_word(word):
		last_audio_ok = false
		if _status_label != null and is_instance_valid(_status_label):
			_status_label.text = "Voice recording missing for '%s'." % word
		return
	last_audio_ok = WordTrailAudio.speak_word(word)
	if _status_label != null and is_instance_valid(_status_label):
		_status_label.text = ("Listen. Now tap the word you heard." if last_audio_ok
			else "No voice available - ask a teacher to say the word.")


## Speaks the item that is on screen now. Called only from explicit assessment
## transitions -- never from _rebuild() -- so a resize or any other UI
## reconstruction cannot replay the prompt.
func _play_question_audio() -> void:
	if stage != STAGE_PRACTICE or completed:
		return
	_play_word(str(_current_item().get("spoken", "")))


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
	elif state == "explored":
		box.border_color = Color(0.30, 0.62, 0.30)
		box.set_border_width_all(3)
	return box


func _refresh_target_cards() -> void:
	for word: String in TARGET_WORDS:
		var card: Control = _target_cards.get(word) as Control
		if card == null or not is_instance_valid(card):
			continue
		var item: Dictionary = _current_item()
		var state: String = "normal"
		if not item.is_empty() and str(item.get("answer", "")) == word and answered:
			state = "done"
		elif word == _active_word:
			state = "active"
		elif _explored_words.has(word):
			state = "explored"
		var style: StyleBoxFlat = _target_box(word, state)
		for skin: String in ["normal", "hover", "pressed", "focus"]:
			card.add_theme_stylebox_override(skin, style)
		if card is Button:
			(card as Button).text = ("%s ✓" % word) if _explored_words.has(word) else word


func _build_audio_row() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "ControlsRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(16.0))))

	_listen_button = _pill_button("LISTEN", true, Vector2(150.0, 88.0))
	_listen_button.name = "ListenButton"
	_listen_button.icon = ArtLibrary.UI_ACTIVITY_SOUND
	_listen_button.add_theme_constant_override("icon_max_width", int(round(UIKit.px(26.0))))
	_listen_button.add_theme_font_size_override("font_size", _fs(32, 24, 26))
	_listen_button.pressed.connect(_on_listen_pressed)
	row.add_child(_listen_button)

	_replay_button = _pill_button("REPLAY", false, Vector2(150.0, 88.0))
	_replay_button.name = "ReplayButton"
	_replay_button.add_theme_font_size_override("font_size", _fs(32, 24, 26))
	_replay_button.pressed.connect(_on_replay_pressed)
	row.add_child(_replay_button)

	_status_label = UIKit.body_medium_label(
		"LISTEN says the word to find.", 22, true, true)
	_status_label.name = "AudioStatus"
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.add_theme_font_size_override("font_size", _fs(24, 22, 22))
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
		"Tap the word that matches what you heard.", 32, WQColors.WOOD_DARK)
	request.name = "RequestText"
	request.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	request.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	request.add_theme_font_size_override("font_size", _fs(32, 24, 26))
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
	row.add_theme_constant_override("separation", int(round(UIKit.px(16.0))))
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
		maxf(UIKit.px(_lv(180.0, 140.0, 150.0)), 96.0),
		maxf(UIKit.px(_lv(96.0, 74.0, 80.0)), 64.0))
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_override("font", UIKit.font_display_face())
	button.add_theme_font_size_override("font_size", _fs(40, 32, 34))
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
	row.custom_minimum_size = Vector2(0.0, maxf(UIKit.px(30.0), 30.0))
	row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))

	_feedback_label = UIKit.body_medium_label("", 14, true, true)
	_feedback_label.name = "FeedbackLabel"
	_feedback_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_feedback_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_label.add_theme_font_size_override("font_size", _fs(26, 22, 24))
	_feedback_label.add_theme_constant_override("outline_size", 0)
	row.add_child(_feedback_label)

	_star_reward = _build_star_reward()
	_star_reward.visible = false
	row.add_child(_star_reward)

	_next_button = _pill_button("NEXT", true, Vector2(145.0, 88.0))
	_next_button.name = "NextButton"
	_next_button.text = "FINISH" if item_index >= items.size() - 1 else "NEXT"
	_next_button.add_theme_font_size_override("font_size", _fs(34, 26, 28))
	# `answered` survives a rebuild (resize): keep NEXT reachable or the item locks.
	_next_button.visible = answered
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
	label.add_theme_font_size_override("font_size", _fs(22, 20, 20))
	label.add_theme_constant_override("outline_size", 0)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	holder.add_child(label)
	return holder


# -----------------------------------------------------------------------------
# Instructional panels
# -----------------------------------------------------------------------------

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
	title.add_theme_font_size_override("font_size", _fs(26, 22, 24))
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
	label.add_theme_font_size_override("font_size", _fs(24, 22, 22))
	label.add_theme_color_override("font_color", WQColors.INK)
	label.add_theme_constant_override("outline_size", 0)
	row.add_child(label)
	return row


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
	progress_label.add_theme_font_size_override("font_size", _fs(22, 20, 20))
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
	button.add_theme_font_size_override("font_size", _fs(22, 20, 20))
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

func _ensure_store_scene() -> SubViewportContainer:
	if _store_scene != null and is_instance_valid(_store_scene):
		return _store_scene

	var container: SubViewportContainer = SubViewportContainer.new()
	container.name = "StoreScene"
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.set_anchors_preset(Control.PRESET_FULL_RECT)
	container.visible = false

	var viewport: SubViewport = SubViewport.new()
	viewport.name = "StoreViewport"
	viewport.own_world_3d = true
	viewport.handle_input_locally = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if OS.has_feature("mobile"):
		viewport.scaling_3d_scale = 0.85
	container.add_child(viewport)
	_store_viewport = viewport

	if OS.has_feature("mobile"):
		# Full-screen 3D is fill-bound on Android: render the idle at a low rate.
		_store_idle_timer = Timer.new()
		_store_idle_timer.name = "StoreIdleTimer"
		_store_idle_timer.wait_time = 0.2
		_store_idle_timer.timeout.connect(_on_store_idle_tick)
		viewport.add_child(_store_idle_timer)
		_store_idle_timer.start()

	var packed: PackedScene = load(MAP_SCENE) as PackedScene
	if packed == null:
		push_error("SariSariWordCards: %s could not be loaded." % MAP_SCENE)
		_store_scene = container
		container.visible = true
		return container
	var village: Node3D = packed.instantiate() as Node3D
	# Hub mode builds scenery only; free the default player before tree entry.
	var default_player: Node = village.get_node_or_null("Player")
	if default_player != null:
		default_player.free()
	village.hub_mode = true
	viewport.add_child(village)
	_store_world = village
	var rig: Node = village.get_node_or_null("CameraRig")
	if rig != null:
		rig.process_mode = Node.PROCESS_MODE_DISABLED
		var rig_cam: Camera3D = rig.find_child("Camera3D", true, false) as Camera3D
		if rig_cam != null:
			rig_cam.current = false

	_store_camera = Camera3D.new()
	_store_camera.name = "StoreCamera"
	_store_camera.fov = 52.0
	_store_camera.near = 0.1
	_store_camera.far = 300.0
	_store_camera.current = true
	viewport.add_child(_store_camera)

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
	_store_avatar = avatar
	_apply_store_composition()
	if avatar.has_method("play_idle"):
		avatar.play_idle()

	_store_scene = container
	_reveal_store_when_ready()
	return container


## Frames the real store and the selected learner in the open right-hand strip.
func _apply_store_composition() -> void:
	if _store_camera == null or not is_instance_valid(_store_camera) \
			or _store_avatar == null or not is_instance_valid(_store_avatar):
		return
	var portrait: bool = _portrait()
	var cam_offset: Vector3 = STORE_CAMERA_OFFSET_PORTRAIT if portrait else STORE_CAMERA_OFFSET
	var pitch: float = STORE_CAMERA_PITCH_PORTRAIT if portrait else STORE_CAMERA_PITCH_DEGREES
	var yaw: float = STORE_CAMERA_YAW_PORTRAIT if portrait else STORE_CAMERA_YAW_DEGREES
	var avatar_offset: Vector3 = STORE_AVATAR_OFFSET_PORTRAIT if portrait else STORE_AVATAR_OFFSET
	_store_camera.position = VillageWorld.SITE_STORE + cam_offset
	_store_camera.rotation_degrees = Vector3(pitch, yaw, 0.0)
	_store_avatar.position = VillageWorld.SITE_STORE + avatar_offset
	var to_camera: Vector3 = _store_camera.position - _store_avatar.position
	_store_avatar.rotation.y = atan2(to_camera.x, to_camera.z)


## Wait for the sliced village build and its deferred batch with a bounded budget.
func _reveal_store_when_ready() -> void:
	var budget: int = 900
	while is_instance_valid(_store_world) and budget > 0:
		budget -= 1
		var ready: bool = true
		if _store_world.has_method("get_loading_progress"):
			ready = float(_store_world.call("get_loading_progress")) >= 0.999
		if ready and _store_world.has_method("is_pending_batch_active") \
				and bool(_store_world.call("is_pending_batch_active")):
			ready = false
		if ready:
			break
		await get_tree().process_frame
	if _store_scene == null or not is_instance_valid(_store_scene):
		return
	store_ready = true
	_store_scene.visible = true


func _on_store_idle_tick() -> void:
	if _store_viewport == null or not is_instance_valid(_store_viewport):
		return
	if _store_scene == null or not _store_scene.is_visible_in_tree():
		_store_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	_store_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

# Gameplay
# -----------------------------------------------------------------------------

func _on_listen_pressed() -> void:
	if completed:
		return
	listen_press_count += 1
	_play_active_word()


func _on_replay_pressed() -> void:
	if completed:
		return
	replay_press_count += 1
	_play_active_word()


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
		_record_miss(str(item.get("spoken", choice)))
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


## Remembers a word the learner got wrong, once, for the practice list.
func _record_miss(word: String) -> void:
	var clean: String = _normalise(word)
	if clean.is_empty():
		return
	for existing: String in missed:
		if _normalise(existing) == clean:
			return
	missed.append(clean)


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
	_play_question_audio()


func _finish() -> void:
	if completed:
		return
	completed = true
	answered = true
	if not completion_recorded:
		completion_recorded = true
		var total := items.size()
		# `correct` is this activity's SCORE: first-attempt correct, matching the
		# completion screen and the School EXPLORE convention. `completed` remains
		# the completion marker and `total` the number of questions.
		GameState.record_word_trail_step(LOCATION_ID, STEP_ID, _first_try_count(), total,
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

	var rating: int = _performance_rating()
	var star_row: HBoxContainer = UIKit.star_row(rating, 3, 38)
	star_row.name = "CompletionStarsRow"
	column.add_child(star_row)

	var heading: Label = UIKit.display_label(
		"STORE WORD CARDS COMPLETE!", 26, WQColors.GREEN_DEEP)
	heading.name = "CompletionTitle"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.add_theme_font_size_override("font_size", _fs(30, 24, 26))
	heading.add_theme_constant_override("outline_size", 0)
	column.add_child(heading)

	var message: Label = UIKit.body_medium_label(
		"Great job! You listened, read and matched all the store words.", 16, true, true)
	message.name = "CompletionMessage"
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.add_theme_font_size_override("font_size", _fs(22, 20, 20))
	message.add_theme_color_override("font_color", WQColors.GREEN_DEEP)
	message.add_theme_constant_override("outline_size", 0)
	column.add_child(message)

	var stats: Array = [
		["CompletionScore", "First-attempt score: %d / %d" % [
			_first_try_count(), TOTAL_ITEMS]],
		["CompletionCompleted", "Questions completed: %d / %d" % [
			correct_items, TOTAL_ITEMS]],
		["CompletionFirstTry", "Questions needing practice: %d" % _retry_item_count()],
		["CompletionRetries", "Wrong tries: %d" % _wrong_attempt_count()],
		["CompletionStars", "Stars: %d / 3" % rating],
		["CompletionMissed", "Words needing practice: %s" % _format_word_list(missed)],
	]
	for entry: Array in stats:
		var label: Label = UIKit.body_medium_label(str(entry[1]), 14, true, true)
		label.name = str(entry[0])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", _fs(22, 20, 20))
		label.add_theme_color_override("font_color", WQColors.INK)
		label.add_theme_constant_override("outline_size", 0)
		column.add_child(label)

	var buttons: HFlowContainer = HFlowContainer.new()
	buttons.name = "CompletionButtons"
	buttons.alignment = FlowContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("h_separation", int(round(UIKit.px(12.0))))
	buttons.add_theme_constant_override("v_separation", int(round(UIKit.px(8.0))))
	column.add_child(buttons)

	var replay: Button = _pill_button("PRACTICE AGAIN", true, Vector2(210.0, 88.0))
	replay.name = "ReplayActivityButton"
	replay.pressed.connect(_on_replay_activity_pressed)
	buttons.add_child(replay)

	var cont: Button = _pill_button("CONTINUE TO STEP 2", true, Vector2(240.0, 88.0))
	cont.name = "ContinueButton"
	cont.pressed.connect(_on_continue_pressed)
	buttons.add_child(cont)

	var back: Button = _pill_button("BACK TO MAP", false, Vector2(180.0, 88.0))
	back.name = "BackToMapButton"
	back.pressed.connect(_on_back_pressed)
	buttons.add_child(back)
	return panel


func _first_try_count() -> int:
	var count: int = 0
	for value: bool in item_first_try_correct:
		if value:
			count += 1
	return count


## Items that needed at least one retry before they were completed.
func _retry_item_count() -> int:
	var count: int = 0
	for attempts: int in attempts_by_item:
		if attempts > 1:
			count += 1
	return count


## Wrong taps beyond the one correct answer each item needs.
func _wrong_attempt_count() -> int:
	var extra: int = 0
	for attempts: int in attempts_by_item:
		extra += maxi(0, attempts - 1)
	return extra


## Three-star rubric applied to first-attempt performance, not to completion.
func _performance_rating() -> int:
	var first_try: int = _first_try_count()
	return 3 if first_try >= 18 else 2 if first_try >= 14 else 1 if first_try >= 8 else 0


## Step 2 is the next store screen the hub opens; step 1 is recorded before this.
func _on_continue_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if suppress_navigation:
		return
	GameState.active_session_id = LOCATION_ID
	var router: Node = get_node_or_null("/root/SceneRouter")
	if router != null and router.has_method("goto_scene_faded"):
		router.call("goto_scene_faded", "res://scenes/ui/SariSariStoreMessages.tscn")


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
	completion_recorded = false
	_active_word = ""
	_explored_words.clear()
	missed.clear()
	_reset_attempts()
	_rebuild()
	_play_question_audio()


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
			"ProgressPanel", "CompletionPanel"]:
		var node: Control = find_child(section, true, false) as Control
		layout_metrics["section_" + section] = node.size.y if node else 0.0
		layout_metrics["min_" + section] = node.get_combined_minimum_size().y if node else 0.0
	print("[SariSariWordCards][layout] %s" % JSON.stringify(layout_metrics))


# -----------------------------------------------------------------------------
# Painted backdrop
# -----------------------------------------------------------------------------
