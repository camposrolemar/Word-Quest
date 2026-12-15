class_name GymKindWords
extends Control
## GYM / Activity 3 - SIMULATE: Kind Words Challenge.
##
## The dedicated Gym SIMULATE screen, opened from the Gym hub's SIMULATE card. It is a
## 20-item fill-in-the-blank conversation:
##
##   * the girl's speech bubble carries a short gym-side clue;
##   * the boy's speech bubble carries the exact sentence with its missing word;
##   * the learner chooses one of the three pastel answer pills at the bottom;
##   * one tap answers the item: the choices lock, the correctly completed sentence is
##     shown in the boy's bubble and read aloud, and NEXT turns on;
##   * NEXT walks the exact sequence and becomes FINISH on item 20.
##
## The 3D presentation behind the interface is the ACTUAL production Gymnasium
## (`GymnasiumInterior.build` at the origin with a null body -- pure presentation) plus the
## two production `Player3D` rigs dressed by `VillageWorld.configure_avatar`. It lives in
## its own `SubViewport` and is built once in `_ready`, so page rebuilds and resizing never
## rebuild the world.
##
## Completion records through the existing convention only:
##   GameState.record_word_trail_step("gymnasium", "step3", score, 20, missed)
## It deliberately never calls record_attempt(), so finishing SIMULATE cannot award a
## location star, complete the Gymnasium or unlock the next place.
##
## Presentation only: the screen reads the curriculum data, scores the learner's taps and
## records the finished step. It never mutates progression directly.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")
const WQStyles = preload("res://scripts/ui/word_quest_styles.gd")
const WQColors = preload("res://resources/ui/theme/WordQuestColors.gd")
const WordTrailAudio = preload("res://scripts/ui/word_trail_audio.gd")
const Session1Audio = preload("res://scripts/ui/session1_audio.gd")

const WORD_TRAIL_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"

const LOCATION_ID: String = "gymnasium"
const STEP_ID: String = "step3"
const TOTAL_ITEMS: int = 20
const SESSION_TEXT: String = "SESSION 5: GYM"
const STEP_TEXT: String = "STEP 3 – SIMULATE"
const TITLE_TEXT: String = "Kind Words Challenge"
const BLANK: String = "___"

## The five high-frequency target words, in the curriculum's order.
const TARGET_WORDS: Array[String] = ["her", "she", "said", "thank", "you"]

## The six short learner instructions on the left panel, as in the reference layout.
const INSTRUCTIONS: Array[String] = [
	"Listen to the short conversation.",
	"Read the sentence and find the missing word.",
	"Choose the correct word from the choices.",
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

## Pastel faces for the three choice pills (the reference's pink / yellow / blue).
const CHOICE_FILLS: Array[Color] = [
	Color(0.98, 0.71, 0.79),
	Color(1.0, 0.88, 0.44),
	Color(0.56, 0.82, 1.0),
]
const CHOICE_EDGE: Color = Color(0.35, 0.20, 0.08)

## Screen fractions where the two 3D players stand, under their speech bubbles. The
## shared Gym3DPresentation component unprojects each flank's centre onto the floor.
const GIRL_SCREEN_X: float = 0.35
const BOY_SCREEN_X: float = 0.72

const COLOR_GIRL_EDGE: Color = Color(0.92, 0.36, 0.47)
const COLOR_BOY_EDGE: Color = Color(0.23, 0.50, 0.88)
const COLOR_GIRL_PINK: Color = Color(0.89, 0.28, 0.48)
const COLOR_BOY_BLUE: Color = Color(0.20, 0.47, 0.85)

## Set by a test harness so navigation can be exercised without leaving the tree.
static var suppress_navigation: bool = false

var items: Array[Dictionary] = []
var step_data: Dictionary = {}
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
var last_sfx_key: String = ""
var speaker_press_count: int = 0
var choice_press_count: int = 0
var next_press_count: int = 0
var home_press_count: int = 0
var layout_metrics: Dictionary = {}

var _header: Control = null
var _instructions_panel: Control = null
var _choice_tray: Control = null
var _score_label: Label = null
var _item_label: Label = null
var _score_star: TextureRect = null
var _girl_bubble: SpeechBubble = null
var _boy_bubble: SpeechBubble = null
var _girl_line_label: Label = null
var _boy_tokens: HFlowContainer = null
var _feedback_label: Label = null
var _speaker_button: Button = null
var _next_button: Button = null
var _next_chevron: Chevron = null
var _choice_buttons: Array[Button] = []
var _choice_words: Array[String] = []
var _choice_fills: Array[Color] = []
var _speaker_tween: Tween = null
var _score_tween: Tween = null
## The item whose prompt has already been spoken, so a viewport resize never makes the
## app talk over itself. Reset only when the item changes.
var _spoken_for_index: int = -1

## Persistent 3D presentation backdrop (built once in _ready, never freed by _clear).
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


## Android can background the app with the activity still in the tree; stop the platform
## speech channel explicitly because no _exit_tree runs in that case.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		WordTrailAudio.stop()


func _on_viewport_resized() -> void:
	_rebuild()


# -----------------------------------------------------------------------------
# Data
# -----------------------------------------------------------------------------

## Reads the exact Gym SIMULATE sequence from the session JSON. The supplied 20 items are
## fill_blank items with three choices and a girl_line clue. Returns an empty list -- and
## the screen shows an honest "challenge not available" panel -- if the data is missing or
## unreadable. The choice order and the answer key are preserved exactly as supplied.
func _load_items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not WordTrailContent.has_content(LOCATION_ID):
		return out
	var content: WordTrailContent = WordTrailContent.load_content(LOCATION_ID)
	if content == null or not content.loaded:
		return out
	step_data = content.step(STEP_ID)
	for item: Dictionary in content.flat_items(STEP_ID):
		if str(item.get("kind", "")).strip_edges() != "fill_blank":
			continue
		var sentence: String = str(item.get("sentence", "")).strip_edges()
		var answer: String = str(item.get("answer", "")).strip_edges()
		var girl_line: String = str(item.get("girl_line", "")).strip_edges()
		var raw_choices: Array = item.get("choices", []) as Array
		var choices: Array[String] = []
		for raw: Variant in raw_choices:
			choices.append(str(raw).strip_edges())
		if sentence.is_empty() or answer.is_empty() or choices.size() != 3:
			continue
		if not sentence.contains(BLANK):
			push_error("[GymKindWords] A sentence has no blank: '%s'." % sentence)
			continue
		if not _choices_contain(choices, answer):
			push_error("[GymKindWords] The answer '%s' is not among its choices." % answer)
			continue
		if girl_line.is_empty():
			# The bubble must never be empty; this is an honest, answer-free fallback that
			# still lets the item be played if the content file loses its clue.
			push_warning("[GymKindWords] Item %d has no girl_line; using a generic clue."
				% (out.size() + 1))
			girl_line = "Let us play together!"
		out.append({
			"kind": "fill_blank",
			"sentence": sentence,
			"choices": choices,
			"answer": answer,
			"girl_line": girl_line,
		})
	if out.size() != TOTAL_ITEMS:
		push_error("[GymKindWords] Gym SIMULATE expected %d items, got %d."
			% [TOTAL_ITEMS, out.size()])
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
	# The 3D world is persistent; only the 2D page and its references are rebuilt.
	# Deliberately no WordTrailAudio.stop() here: a pure relayout (window resize) must not
	# silence a prompt that is currently being read. Transitions that change items stop it
	# explicitly in their own handlers.
	for child: Node in get_children():
		if child == _presentation:
			continue
		remove_child(child)
		child.queue_free()
	_header = null
	_instructions_panel = null
	_choice_tray = null
	_score_label = null
	_item_label = null
	_score_star = null
	_girl_bubble = null
	_boy_bubble = null
	_girl_line_label = null
	_boy_tokens = null
	_feedback_label = null
	_speaker_button = null
	_next_button = null
	_next_chevron = null
	_choice_buttons.clear()
	_choice_words.clear()
	_choice_fills.clear()
	_speaker_tween = null
	_score_tween = null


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

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "PageColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	page.add_child(column)

	column.add_child(_build_header())
	if items.is_empty():
		column.add_child(_build_missing())
	elif completed:
		column.add_child(_build_completion())
	else:
		column.add_child(_build_activity_row())
		# Bubbles and the speaker float over the 3D scene. The stage is mouse-transparent
		# except for the speaker, so every tap still reaches the tray underneath.
		_build_stage_overlay()
		column.add_child(_build_choice_tray())

	call_deferred("_capture_layout_metrics")
	call_deferred("_sync_gym_backdrop")
	call_deferred("_speak_prompt_if_needed")


# -----------------------------------------------------------------------------
# 3D gym presentation (shared Gym3DPresentation component; host wrappers only)
# -----------------------------------------------------------------------------

## Builds the same production Gymnasium presentation Gym LEARN and PLAY use: the real
## `GymnasiumInterior` shell plus two `Player3D` rigs in a dedicated SubViewport. The
## component is added first so it always renders behind the 2D page and survives every
## `_rebuild`; only the transparent character flanks are rebuilt with the page.
func _make_gym_presentation() -> void:
	_presentation = Gym3DPresentation.new()
	_presentation.name = "Gym3DBackdrop"
	add_child(_presentation)
	# The component does not anchor itself: without a full-rect parent its container
	# collapses to zero size and the gym never renders. Anchor it to this screen first.
	UIKit.full_rect(_presentation)
	# Foreground framing for this screen only (LEARN/PLAY keep the grand gym view):
	# a lower, longer lens with the rigs ~3.1 m ahead puts the girl and boy at
	# ~55% of screen height (feet ~80.5%, head-tops ~26% at 1280x720) facing each
	# other in three-quarter view, the girl holding a basketball. The gym, hoops
	# and court stay recognizable behind them. Sync K/theta keep the feet planted
	# at that height at every aspect (see Gym3DPresentation.set_framing_override).
	_presentation.set_framing_override(
		80.0, Vector3(-1.99, 1.55, 9.30), Vector3(-1.99, -0.15, 0.0),
		10.35, 6.22, 0.61, 16.06, 0.95, -0.95, true)
	_presentation.build()


func _gym_avatars_should_show() -> bool:
	return not _portrait() and not _compact() and not items.is_empty() and not completed


## Pushes avatar visibility and lets the shared component unproject the two transparent
## flanks onto the gym floor. The component also self-syncs on its container resize.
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
	_header = board

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "HeaderRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(9.0))))
	board.add_child(row)

	var home: Button = _pill_button("GYM", false, Vector2(92.0, 56.0))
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
	# Compact top-left cluster (reference): the title plaque keeps a fixed plaque width
	# instead of stretching across the whole header.
	title_stack.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	title_stack.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_stack.custom_minimum_size = Vector2(UIKit.px(302.0), 0.0)
	title_stack.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	row.add_child(title_stack)

	if not _portrait():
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
	title_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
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

	var step: Label = UIKit.display_label(STEP_TEXT, 27, Color(0.14, 0.38, 0.72))
	step.name = "StepLabel"
	step.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	step.add_theme_font_size_override("font_size", _fs(27, 20, 22))
	step.add_theme_constant_override("outline_size", 0)
	title_column.add_child(step)

	var title: Label = UIKit.body_medium_label(TITLE_TEXT, 15, true, false)
	title.name = "TitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", _fs(15, 12, 13))
	title.add_theme_color_override("font_color", Color(0.14, 0.38, 0.72))
	title.add_theme_constant_override("outline_size", 0)
	title_column.add_child(title)

	var score_plaque: PanelContainer = PanelContainer.new()
	score_plaque.name = "ScorePlaque"
	score_plaque.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	score_plaque.add_theme_stylebox_override("panel", _plaque_box(
		Color(1.0, 0.97, 0.86), Color(0.82, 0.56, 0.12), 16))
	var score_row: HBoxContainer = HBoxContainer.new()
	score_row.add_theme_constant_override("separation", int(round(UIKit.px(7.0))))
	score_plaque.add_child(score_row)

	_score_star = ArtLibrary.sprite(ArtLibrary.UI_STAR,
		Vector2(UIKit.px(30.0), UIKit.px(30.0)))
	_score_star.name = "ScoreStar"
	_score_star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	score_row.add_child(_score_star)

	var score_column: VBoxContainer = VBoxContainer.new()
	score_column.add_theme_constant_override("separation", int(round(UIKit.px(1.0))))
	score_row.add_child(score_column)

	_score_label = UIKit.display_label("%d / %d" % [score, maxi(items.size(), 1)], 21,
		WQColors.WOOD_DARK)
	_score_label.name = "ScoreLabel"
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_score_label.add_theme_font_size_override("font_size", _fs(21, 16, 18))
	_score_label.add_theme_constant_override("outline_size", 0)
	score_column.add_child(_score_label)

	_item_label = UIKit.body_medium_label(_item_text(), 12, true, false)
	_item_label.name = "ItemLabel"
	_item_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_item_label.add_theme_font_size_override("font_size", _fs(12, 10, 10))
	_item_label.add_theme_color_override("font_color", WQColors.WOOD_DARK)
	_item_label.add_theme_constant_override("outline_size", 0)
	score_column.add_child(_item_label)

	# Transparent centre: the header is a compact left cluster plus the score at the
	# right edge, leaving the middle of the top band to the gym (reference hierarchy).
	var header_spacer: Control = Control.new()
	header_spacer.name = "HeaderSpacer"
	header_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(header_spacer)
	row.add_child(score_plaque)
	return board


func _item_text() -> String:
	if completed:
		return "COMPLETE"
	return "ITEM %d OF %d" % [clampi(item_index + 1, 1, maxi(items.size(), 1)),
		maxi(items.size(), 1)]


func _refresh_header() -> void:
	if _score_label != null and is_instance_valid(_score_label):
		_score_label.text = "%d / %d" % [score, maxi(items.size(), 1)]
	if _item_label != null and is_instance_valid(_item_label):
		_item_label.text = _item_text()


# -----------------------------------------------------------------------------
# Activity row and instructions
# -----------------------------------------------------------------------------

func _build_activity_row() -> Control:
	var row: BoxContainer = VBoxContainer.new() if _portrait() else HBoxContainer.new()
	row.name = "ActivityRow"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	row.add_child(_build_instructions_panel())

	var spacer: Control = Control.new()
	spacer.name = "SceneSpace"
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)
	return row


func _build_instructions_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "InstructionsPanel"
	var panel_width: float = clampf(_layout_size().x * 0.209, 190.0, 272.0)
	if _portrait():
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		panel.custom_minimum_size = Vector2(panel_width, 0.0)
	# Reference: a compact parchment card hugging its content, not a full-height column.
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_instructions_panel = panel

	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.93), Color(0.36, 0.64, 0.90), 18)
	box.set_border_width_all(3)
	box.content_margin_left = UIKit.px(11.0)
	box.content_margin_right = UIKit.px(11.0)
	box.content_margin_top = UIKit.px(9.0)
	box.content_margin_bottom = UIKit.px(9.0)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.20)
	box.shadow_size = 6
	box.shadow_offset = Vector2(0.0, 3.0)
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
		Vector2(UIKit.px(34.0), UIKit.px(17.0)))
	sprig_left.flip_h = true
	title_row.add_child(sprig_left)
	var title: Label = UIKit.display_label("Instructions:", 19, WQColors.GREEN_DEEP)
	title.name = "PanelInstructionsTitle"
	title.add_theme_font_size_override("font_size", _fs(19, 15, 16))
	title.add_theme_constant_override("outline_size", 0)
	title_row.add_child(title)
	title_row.add_child(ArtLibrary.sprite(ArtLibrary.UI_FOLIAGE,
		Vector2(UIKit.px(34.0), UIKit.px(17.0))))

	var rows: VBoxContainer = VBoxContainer.new()
	rows.name = "PanelInstructionRows"
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	column.add_child(rows)
	for index: int in INSTRUCTIONS.size():
		rows.add_child(_instruction_row(index + 1, INSTRUCTIONS[index],
			INSTRUCTION_COLORS[index % INSTRUCTION_COLORS.size()], 15))

	if not _compact() and not _portrait():
		var spacer: Control = Control.new()
		spacer.custom_minimum_size = Vector2(0.0, UIKit.px(7.0))
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(spacer)
		column.add_child(_build_target_words())
	return panel


func _build_target_words() -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	column.name = "TargetWordsColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var caption: Label = UIKit.body_medium_label("Words to practice:", 13, true, true)
	caption.name = "TargetWordsCaption"
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", _fs(13, 11, 12))
	caption.add_theme_color_override("font_color", WQColors.WOOD_DARK)
	caption.add_theme_constant_override("outline_size", 0)
	column.add_child(caption)

	var flow: HFlowContainer = HFlowContainer.new()
	flow.name = "TargetWordsFlow"
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", int(round(UIKit.px(4.0))))
	flow.add_theme_constant_override("v_separation", int(round(UIKit.px(3.0))))
	column.add_child(flow)
	for word: String in TARGET_WORDS:
		flow.add_child(_word_chip(word, "TargetChip_%s" % word,
			Color(1.0, 0.88, 0.44), Color(0.62, 0.40, 0.08)))
	return column


func _instruction_row(number: int, text: String, colour: Color, base_size: int) -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "InstructionRow%d" % number
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))

	var badge: PanelContainer = PanelContainer.new()
	badge.name = "InstructionBadge%d" % number
	badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var side: float = maxf(UIKit.px(25.0), 20.0)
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
	number_label.add_theme_font_size_override("font_size", _fs(13, 11, 12))
	number_label.add_theme_constant_override("outline_size", 0)
	badge.add_child(number_label)
	row.add_child(badge)

	var label: Label = UIKit.body_medium_label(text, base_size, true, true)
	label.name = "InstructionText%d" % number
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", _fs(base_size, 12, 13))
	label.add_theme_color_override("font_color", WQColors.INK)
	label.add_theme_constant_override("outline_size", 0)
	row.add_child(label)
	return row


func _word_chip(text: String, node_name: String, fill: Color, edge: Color) -> Control:
	var chip: PanelContainer = PanelContainer.new()
	chip.name = node_name
	var box: StyleBoxFlat = _flat_box(fill, edge, 9)
	box.set_border_width_all(2)
	box.content_margin_left = UIKit.px(7.0)
	box.content_margin_right = UIKit.px(7.0)
	box.content_margin_top = UIKit.px(1.0)
	box.content_margin_bottom = UIKit.px(2.0)
	chip.add_theme_stylebox_override("panel", box)
	var label: Label = UIKit.display_label(text, 15, WQColors.INK)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", _fs(15, 12, 13))
	label.add_theme_constant_override("outline_size", 0)
	chip.add_child(label)
	return chip


# -----------------------------------------------------------------------------
# Conversation bubbles and speaker (full-screen stage over the 3D scene)
# -----------------------------------------------------------------------------

func _build_stage_overlay() -> void:
	var stage: Control = Control.new()
	stage.name = "ConversationStage"
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(stage)
	add_child(stage)

	var compact: bool = _compact()
	# Reference: short oval conversation bubbles floating just above the characters'
	# heads (top ~12%, bottom ~30%), not full-height information cards.
	var bubble_top: float = 0.145 if compact else 0.13
	var bubble_bottom: float = 0.35 if compact else 0.305
	var padding: float = UIKit.px(9.0 if compact else 12.0)
	var tail_w: float = UIKit.px(25.0 if compact else 32.0)
	var tail_h: float = UIKit.px(18.0 if compact else 24.0)

	# Girl's clue bubble: sits above the left-hand Player3D rig, pink outline.
	_girl_bubble = SpeechBubble.new()
	_girl_bubble.name = "GirlSpeechBubble"
	_girl_bubble.fill = Color(1.0, 0.995, 0.97)
	_girl_bubble.edge = COLOR_GIRL_EDGE
	_girl_bubble.tail_anchor = 0.43
	_girl_bubble.padding = padding
	_girl_bubble.tail_width = tail_w
	_girl_bubble.tail_height = tail_h
	_girl_bubble.radius = UIKit.px(40.0)
	stage.add_child(_girl_bubble)
	_place_bubble(_girl_bubble, 0.230, 0.510, bubble_top, bubble_bottom)

	var girl_column: VBoxContainer = VBoxContainer.new()
	girl_column.alignment = BoxContainer.ALIGNMENT_CENTER
	girl_column.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	girl_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_girl_bubble.add_content(girl_column)
	_girl_line_label = UIKit.body_medium_label(str(_current_item().get("girl_line", "")),
		21 if not compact else 18, true, true)
	_girl_line_label.name = "GirlLineLabel"
	_girl_line_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_girl_line_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_girl_line_label.add_theme_font_size_override("font_size", 21 if not compact else 18)
	_girl_line_label.add_theme_color_override("font_color", WQColors.INK)
	_girl_line_label.add_theme_constant_override("outline_size", 0)
	girl_column.add_child(_girl_line_label)

	# Boy's sentence bubble: the exact fill-in-the-blank sentence, then the completed
	# sentence with the inserted word highlighted after the learner answers.
	_boy_bubble = SpeechBubble.new()
	_boy_bubble.name = "BoySpeechBubble"
	_boy_bubble.fill = Color(1.0, 0.995, 0.97)
	_boy_bubble.edge = COLOR_BOY_EDGE
	_boy_bubble.tail_anchor = 0.53
	_boy_bubble.padding = padding
	_boy_bubble.tail_width = tail_w
	_boy_bubble.tail_height = tail_h
	_boy_bubble.radius = UIKit.px(40.0)
	stage.add_child(_boy_bubble)
	_place_bubble(_boy_bubble, 0.560, 0.860, bubble_top, bubble_bottom)

	var boy_column: VBoxContainer = VBoxContainer.new()
	boy_column.name = "BoyBubbleColumn"
	boy_column.alignment = BoxContainer.ALIGNMENT_CENTER
	boy_column.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	boy_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boy_bubble.add_content(boy_column)

	_boy_tokens = HFlowContainer.new()
	_boy_tokens.name = "BoySentenceTokens"
	_boy_tokens.alignment = FlowContainer.ALIGNMENT_CENTER
	_boy_tokens.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_boy_tokens.add_theme_constant_override("h_separation", int(round(UIKit.px(4.0))))
	_boy_tokens.add_theme_constant_override("v_separation", int(round(UIKit.px(2.0))))
	_boy_tokens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boy_column.add_child(_boy_tokens)
	_fill_boy_tokens()

	_feedback_label = UIKit.body_medium_label("", 15 if not compact else 12, true, true)
	_feedback_label.name = "FeedbackLabel"
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_label.custom_minimum_size = Vector2(0.0, UIKit.px(18.0))
	_feedback_label.add_theme_font_size_override("font_size", 15 if not compact else 12)
	_feedback_label.add_theme_constant_override("outline_size", 0)
	_feedback_label.visible = answered
	if answered:
		_feedback_label.text = _feedback_text()
		_feedback_label.add_theme_color_override("font_color",
			Color(0.16, 0.48, 0.18) if last_correct else Color(0.72, 0.18, 0.16))
	boy_column.add_child(_feedback_label)

	_build_speaker(stage, compact)

	# Invisible layout reservers the shared presentation component unprojects the two
	# Player3D rigs onto. Their centre X sits under each bubble's tail.
	var girl_flank: Control = _flank("GirlFlank", GIRL_SCREEN_X)
	stage.add_child(girl_flank)
	var boy_flank: Control = _flank("BoyFlank", BOY_SCREEN_X)
	stage.add_child(boy_flank)


## One transparent character flank. The component reads only its global centre X, but it
## must be a real Control in the tree so resizing re-solves the avatar's world position.
func _flank(holder_name: String, screen_x: float) -> Control:
	var holder: Control = Control.new()
	holder.name = holder_name
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.anchor_left = screen_x - 0.06
	holder.anchor_right = screen_x + 0.06
	holder.anchor_top = 0.42
	holder.anchor_bottom = 0.96
	holder.offset_left = 0.0
	holder.offset_right = 0.0
	holder.offset_top = 0.0
	holder.offset_bottom = 0.0
	holder.visible = not _compact() and not _portrait()
	return holder


func _place_bubble(bubble: Control, left: float, right: float, top: float, bottom: float) -> void:
	bubble.anchor_left = left
	bubble.anchor_right = right
	bubble.anchor_top = top
	bubble.anchor_bottom = bottom
	bubble.offset_left = 0.0
	bubble.offset_right = 0.0
	bubble.offset_top = 0.0
	bubble.offset_bottom = 0.0


func _bubble_tag(text: String, fill: Color) -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "%sTag" % text.capitalize()
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var box: StyleBoxFlat = _plaque_box(fill, fill.darkened(0.30), 8)
	box.content_margin_left = UIKit.px(8.0)
	box.content_margin_right = UIKit.px(8.0)
	box.content_margin_top = UIKit.px(0.0)
	box.content_margin_bottom = UIKit.px(1.0)
	panel.add_theme_stylebox_override("panel", box)
	var label: Label = UIKit.display_label(text, 11, Color(1.0, 0.99, 0.95))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", _fs(11, 9, 9))
	label.add_theme_constant_override("outline_size", 0)
	panel.add_child(label)
	return panel


func _build_speaker(stage: Control, compact: bool) -> void:
	var side: float = maxf(UIKit.px(96.0), 88.0)
	var inset: float = clampf(UIKit.safe_inset(_layout_size().x, true), 10.0, 24.0)
	# Reference: the blue speaker sits at the top-right, just under the score plaque,
	# clear of the boy and his bubble.
	var top: float = _layout_size().y * (0.165 if compact else 0.145)

	_speaker_button = Button.new()
	_speaker_button.name = "SpeakerButton"
	_speaker_button.focus_mode = Control.FOCUS_NONE
	_speaker_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_speaker_button.icon = ArtLibrary.UI_ACTIVITY_SOUND
	_speaker_button.expand_icon = true
	_speaker_button.add_theme_constant_override("icon_max_width",
		int(round(side * 0.62)))
	_speaker_button.tooltip_text = "Hear the sentence again"
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		_speaker_button.add_theme_stylebox_override(state, _speaker_box(state))
	_speaker_button.anchor_left = 1.0
	_speaker_button.anchor_right = 1.0
	_speaker_button.anchor_top = 0.0
	_speaker_button.anchor_bottom = 0.0
	_speaker_button.offset_left = -side - inset
	_speaker_button.offset_right = -inset
	_speaker_button.offset_top = round(top)
	_speaker_button.offset_bottom = round(top + side)
	_speaker_button.pressed.connect(_on_speaker_pressed)
	stage.add_child(_speaker_button)


func _fill_boy_tokens() -> void:
	if _boy_tokens == null or not is_instance_valid(_boy_tokens):
		return
	for child: Node in _boy_tokens.get_children():
		_boy_tokens.remove_child(child)
		child.queue_free()
	var item: Dictionary = _current_item()
	if item.is_empty():
		return
	var raw: String = str(item.get("sentence", ""))
	var answer: String = str(item.get("answer", ""))
	var pieces: PackedStringArray = raw.split(" ", false)
	var blank_index: int = _blank_token_index(item)
	var compact: bool = _compact()
	var font_size: int = 19 if compact else 24
	for piece_index: int in pieces.size():
		var token: String = pieces[piece_index]
		var label: Label = Label.new()
		label.name = "Token%d" % piece_index
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_override("font", UIKit.font_display_face())
		label.add_theme_font_size_override("font_size", font_size)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if token.contains(BLANK) and not answered:
			label.name = "BlankToken"
			label.text = "_____"
			label.add_theme_color_override("font_color", WQColors.WOOD_DARK)
			var blank_box: StyleBoxFlat = _flat_box(
				Color(1.0, 0.92, 0.62), Color(0.82, 0.56, 0.12), 9)
			blank_box.set_border_width_all(2)
			blank_box.content_margin_left = UIKit.px(8.0)
			blank_box.content_margin_right = UIKit.px(8.0)
			blank_box.content_margin_top = UIKit.px(1.0)
			blank_box.content_margin_bottom = UIKit.px(2.0)
			label.add_theme_stylebox_override("normal", blank_box)
		elif token.contains(BLANK) and answered:
			label.name = "AnswerToken"
			label.text = token.replace(BLANK,
				_display_answer_for_index(answer, piece_index, blank_index))
			label.add_theme_color_override("font_color",
				Color(0.16, 0.45, 0.16) if last_correct else Color(0.72, 0.18, 0.16))
			var highlight: StyleBoxFlat = _flat_box(
				Color(0.78, 0.93, 0.76) if last_correct else Color(1.0, 0.85, 0.62),
				Color(0.27, 0.58, 0.30) if last_correct else Color(0.82, 0.56, 0.12), 9)
			highlight.set_border_width_all(2)
			highlight.content_margin_left = UIKit.px(5.0)
			highlight.content_margin_right = UIKit.px(5.0)
			highlight.content_margin_top = UIKit.px(1.0)
			highlight.content_margin_bottom = UIKit.px(2.0)
			label.add_theme_stylebox_override("normal", highlight)
		else:
			label.text = token
			label.add_theme_color_override("font_color", WQColors.INK)
		_boy_tokens.add_child(label)


func _blank_token_index(item: Dictionary) -> int:
	var pieces: PackedStringArray = str(item.get("sentence", "")).split(" ", false)
	for index: int in pieces.size():
		if pieces[index].contains(BLANK):
			return index
	return -1


func _display_answer_for_index(answer: String, piece_index: int, blank_index: int) -> String:
	if piece_index != blank_index or piece_index != 0:
		return answer
	if answer.is_empty():
		return answer
	return answer.substr(0, 1).to_upper() + answer.substr(1)


## The completed sentence as shown and spoken: the key word inserted, with a sentence-
## initial answer capitalized for Grade 3 reading. The stored choice text stays lowercase.
func _completed_sentence_for(item: Dictionary) -> String:
	var sentence: String = str(item.get("sentence", ""))
	var answer: String = str(item.get("answer", ""))
	var completed: String = sentence.replace(BLANK, answer)
	if sentence.strip_edges().begins_with(BLANK) and not answer.is_empty():
		completed = answer.substr(0, 1).to_upper() + answer.substr(1) \
			+ sentence.strip_edges().substr(BLANK.length())
	return completed


# -----------------------------------------------------------------------------
# Choice tray
# -----------------------------------------------------------------------------

func _build_choice_tray() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "ChoiceTray"
	# The tray hugs its buttons at the bottom centre (reference), instead of stretching
	# a full-width bar across the screen.
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_choice_tray = panel
	panel.add_theme_stylebox_override("panel", _tray_box())

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "TrayRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	# Reference tray: three fixed-width pastel pills, then the green NEXT/FINISH pill
	# immediately to their right.
	row.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))
	panel.add_child(row)

	var item: Dictionary = _current_item()
	var choices: Array = item.get("choices", []) as Array
	_choice_buttons.clear()
	_choice_words.clear()
	_choice_fills.clear()
	for index: int in choices.size():
		var word: String = str(choices[index])
		var fill: Color = CHOICE_FILLS[index % CHOICE_FILLS.size()]
		var choice_button: Button = _build_choice_button(word, fill)
		row.add_child(choice_button)
		_choice_buttons.append(choice_button)
		_choice_words.append(word)
		_choice_fills.append(fill)

	_next_button = _pill_button("NEXT", true, Vector2(168.0, 92.0))
	_next_button.name = "NextButton"
	_next_button.add_theme_font_size_override("font_size", _fs(21, 17, 18))
	# Disabled NEXT stays green (muted), never the shared grey disabled face.
	_next_button.add_theme_color_override("font_disabled_color", Color(1.0, 1.0, 1.0, 0.92))
	_next_button.add_theme_stylebox_override("disabled", _next_disabled_box())
	_next_button.pressed.connect(_on_next_pressed)
	_next_chevron = _add_nav_chevron(_next_button, true, Color(1.0, 1.0, 1.0))
	row.add_child(_next_button)
	_refresh_next_button()

	if answered:
		_apply_locked_choices()
	return panel


func _build_choice_button(word: String, fill: Color) -> Button:
	var button: Button = Button.new()
	button.name = "Choice_%s" % _norm(word)
	button.text = word
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	# Fixed-width pill (reference), never stretched across the tray.
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.custom_minimum_size = Vector2(
		maxf(UIKit.px(248.0), 88.0), maxf(UIKit.px(92.0), 88.0))
	button.add_theme_font_override("font", UIKit.font_display_face())
	button.add_theme_font_size_override("font_size", _fs(32, 26, 29))
	for token: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_focus_color", "font_disabled_color"]:
		button.add_theme_color_override(token, WQColors.INK)
	button.tooltip_text = "Choose the word '%s'" % word
	_paint_choice(button, fill, "normal")
	button.pressed.connect(_on_choice_pressed.bind(word))
	PressFeedback.attach(button, 16, false)
	return button


func _refresh_next_button() -> void:
	if _next_button == null or not is_instance_valid(_next_button):
		return
	var is_last: bool = item_index >= items.size() - 1
	_next_button.text = "FINISH" if is_last else "NEXT"
	_next_button.disabled = not answered
	_next_button.custom_minimum_size = Vector2(
		maxf(UIKit.px(168.0 if not is_last else 190.0), 88.0),
		maxf(UIKit.px(92.0), 88.0))
	if _next_chevron != null and is_instance_valid(_next_chevron):
		_next_chevron.colour = Color(1.0, 1.0, 1.0, 0.85) if _next_button.disabled else Color.WHITE
		_next_chevron.queue_redraw()


# -----------------------------------------------------------------------------
# Answering
# -----------------------------------------------------------------------------

func _on_choice_pressed(word: String) -> void:
	choice_press_count += 1
	if answered or completed or items.is_empty():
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
	# speaker stays live after answering so the learner can hear it again and practise.
	displayed_sentence = _completed_sentence_for(item)
	_spoken_for_index = item_index
	_apply_locked_choices()
	_fill_boy_tokens()
	if _feedback_label != null and is_instance_valid(_feedback_label):
		_feedback_label.text = _feedback_text()
		_feedback_label.visible = true
		_feedback_label.add_theme_color_override("font_color",
			Color(0.16, 0.48, 0.18) if last_correct else Color(0.72, 0.18, 0.16))
	_refresh_next_button()
	_refresh_header()
	_pulse_score()

	last_sfx_key = Session1Audio.KEY_CORRECT if last_correct else Session1Audio.KEY_INCORRECT
	Session1Audio.play_sfx(last_sfx_key)
	WordTrailAudio.stop()
	_speak_sentence(displayed_sentence)


## Paints every choice for its locked verdict and disables it: the answer green, a wrong
## selection coral, everything else plain. Also used on a rebuild so a resized answered
## screen keeps its verdicts.
func _apply_locked_choices() -> void:
	var answer: String = str(_current_item().get("answer", ""))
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


func _feedback_text() -> String:
	var answer: String = str(_current_item().get("answer", ""))
	if last_correct:
		return "Correct! +1 star"
	return "Good try! The word is '%s'." % answer


func _on_next_pressed() -> void:
	if not answered or completed:
		return
	next_press_count += 1
	last_sfx_key = Session1Audio.KEY_CLICK
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if item_index >= items.size() - 1:
		_finish_challenge()
		return
	item_index += 1
	answered = false
	selected_word = ""
	last_correct = false
	displayed_sentence = ""
	_spoken_for_index = -1
	_rebuild()


# -----------------------------------------------------------------------------
# Audio: prompt on item load, speaker replay, completed sentence after answering.
# WordTrailAudio prefers a recording and falls back to platform TTS; either way stop()
# before a new request so the recorded Voice player and the platform channel never overlap.
# -----------------------------------------------------------------------------

func _spoken_text() -> String:
	var item: Dictionary = _current_item()
	if item.is_empty():
		return ""
	if answered:
		return _completed_sentence_for(item)
	return str(item.get("sentence", ""))


func _speak_prompt_if_needed() -> void:
	if completed or items.is_empty():
		return
	if _spoken_for_index == item_index:
		return
	_spoken_for_index = item_index
	_speak_sentence(_spoken_text())


func _on_speaker_pressed() -> void:
	if completed or items.is_empty():
		return
	speaker_press_count += 1
	_speak_sentence(_spoken_text())


func _speak_sentence(text: String) -> void:
	if text.is_empty():
		return
	last_audio_request = text
	if AudioManager.is_muted():
		last_audio_ok = false
		return
	WordTrailAudio.stop()
	last_audio_ok = WordTrailAudio.speak_sentence(text)
	_pulse_speaker()


## A short scale pulse on the speaker, the visible half of "the audio was requested".
func _pulse_speaker() -> void:
	if _speaker_button == null or not is_instance_valid(_speaker_button):
		return
	if _speaker_tween != null and _speaker_tween.is_valid():
		_speaker_tween.kill()
	_speaker_button.pivot_offset = _speaker_button.size * 0.5
	_speaker_button.scale = Vector2.ONE
	_speaker_tween = create_tween()
	_speaker_tween.tween_property(_speaker_button, "scale", Vector2(1.10, 1.10), 0.10) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_speaker_tween.tween_property(_speaker_button, "scale", Vector2.ONE, 0.18) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func _pulse_score() -> void:
	if _score_star == null or not is_instance_valid(_score_star):
		return
	if _score_tween != null and _score_tween.is_valid():
		_score_tween.kill()
	_score_star.pivot_offset = _score_star.size * 0.5
	_score_star.scale = Vector2.ONE
	_score_tween = create_tween()
	_score_tween.tween_property(_score_star, "scale", Vector2(1.18, 1.18), 0.10) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_score_tween.tween_property(_score_star, "scale", Vector2.ONE, 0.20) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


# -----------------------------------------------------------------------------
# Completion
# -----------------------------------------------------------------------------

## Records the finished SIMULATE step through the canonical word-trail record. Step
## completion alone never calls record_attempt(), so it cannot award stars, complete the
## Gymnasium or unlock the next place.
func _finish_challenge() -> void:
	completed = true
	answered = true
	WordTrailAudio.stop()
	if not completion_recorded:
		completion_recorded = true
		GameState.record_word_trail_step(LOCATION_ID, STEP_ID, score, items.size(),
			missed.duplicate())
		last_sfx_key = Session1Audio.KEY_COMPLETE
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
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.92), Color(0.36, 0.64, 0.90), 24)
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
	stars.name = "CompletionStars"
	stars.alignment = BoxContainer.ALIGNMENT_CENTER
	stars.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	column.add_child(stars)
	for index: int in 3:
		var star: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_STAR,
			Vector2(UIKit.px(52.0 - float(index) * 6.0), UIKit.px(52.0 - float(index) * 6.0)))
		star.name = "CompletionStar%d" % (index + 1)
		star.modulate = Color.WHITE if index < _earned_stars() else Color(0.62, 0.60, 0.56)
		stars.add_child(star)

	var activity: Label = UIKit.display_label(TITLE_TEXT, 20, WQColors.WOOD_DARK)
	activity.name = "CompletionActivityTitle"
	activity.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	activity.add_theme_font_size_override("font_size", _fs(20, 16, 17))
	activity.add_theme_constant_override("outline_size", 0)
	column.add_child(activity)

	var title: Label = UIKit.display_label("CHALLENGE COMPLETE!", 40, WQColors.GREEN_DEEP)
	title.name = "CompletionTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", _fs(40, 28, 32))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)

	var progress: Label = UIKit.display_label("%d / %d" % [score, maxi(items.size(), 1)],
		24, WQColors.WOOD_DARK)
	progress.name = "CompletionScore"
	progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	progress.add_theme_font_size_override("font_size", _fs(24, 18, 20))
	progress.add_theme_constant_override("outline_size", 0)
	column.add_child(progress)

	var score_line: Label = UIKit.body_medium_label(
		"Stars earned: %d / %d" % [score, maxi(items.size(), 1)], 18, true, true)
	score_line.name = "CompletionStarsEarned"
	score_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_line.add_theme_font_size_override("font_size", _fs(18, 14, 15))
	score_line.add_theme_color_override("font_color", WQColors.INK_SOFT)
	score_line.add_theme_constant_override("outline_size", 0)
	column.add_child(score_line)

	var correct_line: Label = UIKit.body_medium_label(
		"Correct answers: %d" % score, 17, true, true)
	correct_line.name = "CompletionCorrect"
	correct_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	correct_line.add_theme_font_size_override("font_size", _fs(17, 13, 14))
	correct_line.add_theme_color_override("font_color", Color(0.16, 0.48, 0.18))
	correct_line.add_theme_constant_override("outline_size", 0)
	column.add_child(correct_line)

	var incorrect_line: Label = UIKit.body_medium_label(
		"Incorrect answers: %d" % incorrect, 17, true, true)
	incorrect_line.name = "CompletionIncorrect"
	incorrect_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	incorrect_line.add_theme_font_size_override("font_size", _fs(17, 13, 14))
	incorrect_line.add_theme_color_override("font_color", Color(0.72, 0.18, 0.16))
	incorrect_line.add_theme_constant_override("outline_size", 0)
	column.add_child(incorrect_line)

	var message: Label = UIKit.body_medium_label(
		"Wonderful! You used kind words and completed every sentence. Great teamwork in the gym!",
		16, true, true)
	message.name = "CompletionMessage"
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	message.add_theme_color_override("font_color", WQColors.INK_SOFT)
	message.add_theme_constant_override("outline_size", 0)
	column.add_child(message)

	if not missed.is_empty():
		var practice_words: Array[String] = []
		for entry: Variant in missed:
			practice_words.append(str(entry))
		var practice: Label = UIKit.body_medium_label(
			"Words to practice: %s" % ", ".join(practice_words), 14, true, true)
		practice.name = "CompletionPractice"
		practice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		practice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		practice.add_theme_font_size_override("font_size", _fs(14, 12, 13))
		practice.add_theme_color_override("font_color", WQColors.INK_SOFT)
		practice.add_theme_constant_override("outline_size", 0)
		column.add_child(practice)

	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.name = "CompletionButtons"
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	column.add_child(buttons)

	var again: Button = _pill_button("PRACTICE AGAIN", false, Vector2(210.0, 58.0))
	again.name = "PracticeAgainButton"
	again.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	again.pressed.connect(_on_practice_again_pressed)
	buttons.add_child(again)

	var back: Button = _pill_button("BACK TO GYM", true, Vector2(210.0, 58.0))
	back.name = "BackToGymButton"
	back.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	back.pressed.connect(_on_back_pressed)
	buttons.add_child(back)
	return centre


func _earned_stars() -> int:
	if score >= 18:
		return 3
	if score >= 14:
		return 2
	if score >= 10:
		return 1
	return 0


func _on_practice_again_pressed() -> void:
	last_sfx_key = Session1Audio.KEY_CLICK
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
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
	last_audio_request = ""
	last_audio_ok = false
	_spoken_for_index = -1
	_rebuild()


# -----------------------------------------------------------------------------
# Missing content
# -----------------------------------------------------------------------------

func _build_missing() -> Control:
	var centre: CenterContainer = CenterContainer.new()
	centre.name = "MissingCentre"
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centre.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "MissingPanel"
	panel.add_theme_stylebox_override("panel", _flat_box(
		Color(1.0, 0.98, 0.90), Color(0.72, 0.50, 0.24), 20))
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	panel.add_child(column)
	centre.add_child(panel)

	var title: Label = UIKit.display_label("CHALLENGE NOT AVAILABLE", 30, WQColors.WOOD_DARK)
	title.name = "MissingTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", _fs(30, 22, 24))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)

	var body: Label = UIKit.body_medium_label(
		"The Kind Words Challenge could not be read. Please go back and try again.",
		16, true, true)
	body.name = "MissingBody"
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	body.add_theme_color_override("font_color", WQColors.INK_SOFT)
	body.add_theme_constant_override("outline_size", 0)
	column.add_child(body)

	var back: Button = _pill_button("BACK TO GYM", true, Vector2(200.0, 52.0))
	back.name = "MissingBackButton"
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(_on_back_pressed)
	column.add_child(back)
	return centre


# -----------------------------------------------------------------------------
# Navigation
# -----------------------------------------------------------------------------

func _on_back_pressed() -> void:
	home_press_count += 1
	last_sfx_key = Session1Audio.KEY_CLICK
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


## Pale rounded tray for the three answer pills and NEXT.
func _tray_box() -> StyleBoxFlat:
	var box: StyleBoxFlat = _flat_box(
		Color(1.0, 0.965, 0.86), Color(0.46, 0.28, 0.10), 22)
	box.set_border_width_all(4)
	box.content_margin_left = UIKit.px(10.0)
	box.content_margin_right = UIKit.px(10.0)
	box.content_margin_top = UIKit.px(8.0)
	box.content_margin_bottom = UIKit.px(8.0)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.24)
	box.shadow_size = 7
	box.shadow_offset = Vector2(0.0, 4.0)
	return box


## Muted-green disabled face for NEXT/FINISH: still clearly green (reference), just
## quieter than the enabled primary, with white bold text.
func _next_disabled_box() -> StyleBoxFlat:
	var box: StyleBoxFlat = _flat_box(
		Color(0.47, 0.64, 0.44), Color(0.30, 0.49, 0.30), 18)
	box.set_border_width_all(3)
	box.content_margin_left = UIKit.px(14.0)
	box.content_margin_right = UIKit.px(14.0)
	box.content_margin_top = UIKit.px(8.0)
	box.content_margin_bottom = UIKit.px(8.0)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.18)
	box.shadow_size = 4
	box.shadow_offset = Vector2(0.0, 3.0)
	return box


## Round blue speaker control with a pale carved rim.
func _speaker_box(state: String) -> StyleBoxFlat:
	var fill: Color = Color(0.20, 0.48, 0.86)
	var edge: Color = Color(0.08, 0.24, 0.52)
	if state == "hover":
		fill = Color(0.26, 0.56, 0.94)
		edge = Color(0.10, 0.28, 0.60)
	elif state == "pressed" or state == "hover_pressed":
		fill = Color(0.14, 0.38, 0.72)
		edge = Color(0.06, 0.18, 0.42)
	elif state == "disabled":
		fill = Color(0.70, 0.72, 0.75)
		edge = Color(0.44, 0.46, 0.50)
	var box: StyleBoxFlat = _flat_box(fill, edge, 48)
	box.set_border_width_all(4)
	box.content_margin_left = UIKit.px(7.0)
	box.content_margin_right = UIKit.px(7.0)
	box.content_margin_top = UIKit.px(7.0)
	box.content_margin_bottom = UIKit.px(7.0)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.28)
	box.shadow_size = 5
	box.shadow_offset = Vector2(0.0, 3.0)
	return box


## Paints one choice button in a state. Live states derive from its pastel fill;
## "correct", "wrong" and "plain" are the locked looks shown after an answer, applied to
## every state so the verdict stays visible while the button is disabled.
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


func _add_nav_chevron(button: Button, right: bool, colour: Color) -> Chevron:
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
# Layout metrics (QA aid: proves every interactive control fits and meets the touch floor)
# -----------------------------------------------------------------------------

func _capture_layout_metrics() -> void:
	for _i: int in 3:
		await get_tree().process_frame
	if not is_inside_tree():
		return
	var view: Vector2 = _layout_size()
	var choice_sizes: Array[Vector2] = []
	for button: Button in _choice_buttons:
		if is_instance_valid(button):
			choice_sizes.append(button.size)
	var speaker_size: Vector2 = _speaker_button.size if _speaker_button != null \
		and is_instance_valid(_speaker_button) else Vector2.ZERO
	var next_size: Vector2 = _next_button.size if _next_button != null \
		and is_instance_valid(_next_button) else Vector2.ZERO
	var min_choice: float = 9999.0
	for choice_size: Vector2 in choice_sizes:
		min_choice = minf(min_choice, minf(choice_size.x, choice_size.y))
	if choice_sizes.is_empty():
		min_choice = 0.0
	layout_metrics = {
		"viewport": view,
		"header": _rect_of(_header),
		"instructions": _rect_of(_instructions_panel),
		"girl_bubble": _rect_of(_girl_bubble),
		"boy_bubble": _rect_of(_boy_bubble),
		"tray": _rect_of(_choice_tray),
		"speaker": Rect2(_speaker_button.position, speaker_size) if _speaker_button != null \
			and is_instance_valid(_speaker_button) else Rect2(),
		"next": Rect2(_next_button.position, next_size) if _next_button != null \
			and is_instance_valid(_next_button) else Rect2(),
		"choice_sizes": choice_sizes,
		"min_choice_touch": min_choice,
		"speaker_touch": minf(speaker_size.x, speaker_size.y),
		"next_touch": minf(next_size.x, next_size.y),
		"fits": _layout_fits(view),
	}


func _rect_of(control: Control) -> Rect2:
	if control == null or not is_instance_valid(control):
		return Rect2()
	return control.get_global_rect()


func _layout_fits(view: Vector2) -> bool:
	var rects: Array[Rect2] = []
	for control: Control in [_header, _instructions_panel, _choice_tray, _speaker_button,
			_next_button, _girl_bubble, _boy_bubble]:
		if control == null or not is_instance_valid(control):
			continue
		var rect: Rect2 = control.get_global_rect()
		if rect.position.x < -1.0 or rect.position.y < -1.0 \
				or rect.end.x > view.x + 1.0 or rect.end.y > view.y + 1.0:
			return false
		rects.append(rect)
	return true


# -----------------------------------------------------------------------------
# Drawn widgets
# -----------------------------------------------------------------------------

## Oval conversation bubble with a colored outline and a curved downward tail pointing
## at the speaker. The content is added through `add_content()` after the bubble enters
## the tree, so the internal margin can reserve the tail and keep text clear of it.
class SpeechBubble extends Control:
	var fill: Color = Color(1.0, 1.0, 1.0)
	var edge: Color = Color(0.10, 0.12, 0.18)
	var tail_anchor: float = 0.30
	var tail_width: float = 30.0
	var tail_height: float = 22.0
	var radius: float = 40.0
	var padding: float = 12.0
	var _content: MarginContainer = null

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		_content = MarginContainer.new()
		_content.name = "BubbleContent"
		_content.set_anchors_preset(Control.PRESET_FULL_RECT)
		_content.offset_left = padding
		_content.offset_right = -padding
		_content.offset_top = padding
		_content.offset_bottom = -(tail_height + padding * 0.45)
		_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_content)

	func add_content(child: Control) -> void:
		if _content == null:
			add_child(child)
			return
		_content.add_child(child)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 8.0 or h < 8.0:
			return
		var body_h: float = h - tail_height
		# Oval pod: the corner radius saturates at half the body height (reference shape).
		var eff_radius: float = clampf(minf(radius, minf(w, body_h) * 0.5), 4.0, 72.0)
		var box: StyleBoxFlat = StyleBoxFlat.new()
		box.bg_color = fill
		box.border_color = edge
		box.border_width_left = 4
		box.border_width_right = 4
		box.border_width_top = 4
		box.border_width_bottom = 4
		box.set_corner_radius_all(int(round(eff_radius)))
		box.shadow_color = Color(0.06, 0.08, 0.12, 0.18)
		box.shadow_size = 5
		box.shadow_offset = Vector2(0.0, 3.0)
		box.anti_aliasing = true
		draw_style_box(box, Rect2(2.0, 2.0, w - 4.0, body_h - 2.0))

		# Curved tail: two quadratic sides bowing outward from the body into the tip,
		# filled with the bubble color and stroked with the outline color.
		var tx: float = w * clampf(tail_anchor, 0.12, 0.88)
		var half: float = tail_width * 0.5
		var base_y: float = body_h - 4.0
		var left_base: Vector2 = Vector2(tx - half, base_y)
		var right_base: Vector2 = Vector2(tx + half, base_y)
		var tip: Vector2 = Vector2(tx + tail_width * 0.10, h - 2.0)
		var ctrl_left: Vector2 = Vector2(tx - half * 0.72, base_y + tail_height * 0.55)
		var ctrl_right: Vector2 = Vector2(tx + half * 0.78, base_y + tail_height * 0.55)
		var left_side: PackedVector2Array = _quad_points(left_base, ctrl_left, tip, 6)
		var right_side: PackedVector2Array = _quad_points(tip, ctrl_right, right_base, 6)
		var tail_poly: PackedVector2Array = PackedVector2Array()
		tail_poly.append_array(left_side)
		tail_poly.append_array(right_side)
		draw_colored_polygon(tail_poly, fill)
		var tail_edge: PackedVector2Array = PackedVector2Array()
		tail_edge.append_array(left_side)
		tail_edge.append_array(right_side)
		draw_polyline(tail_edge, edge, 3.5, true)

	func _quad_points(a: Vector2, c: Vector2, b: Vector2, steps: int) -> PackedVector2Array:
		var out: PackedVector2Array = PackedVector2Array()
		for i: int in steps + 1:
			var t: float = float(i) / float(maxi(steps, 1))
			var inv: float = 1.0 - t
			out.append(a * inv * inv + c * 2.0 * inv * t + b * t * t)
		return out


## Crisp vector chevron instead of an arrow glyph the display font may not carry.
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
