class_name SchoolWordCards
extends Control
## SESSION 8 / MAGLAMBING INTEGRATED SCHOOL / Activity 1 - LEARN:
## Maglambing Word Quest Final Challenge.
##
## The final destination's review screen, opened from the School hub's LEARN
## card and hosted over the live 3D village by ActivityOverlay3D. It follows
## the established dedicated-LEARN architecture (Libuacan pattern) adapted to
## the authoritative Day 8 data (`data/sessions/day_8_school.json` step1):
## exactly TEN word-only review cards (I, a, the, we, can, help, said, they,
## is, it) with NO example sentences and NO recognition round — the reference
## image's "1 / 20" is carry-over art from Days 5-7; Day 8's own data, status
## notes and content test all fix the count at 10, so progress reads n / 10
## and nothing was invented to reach 20. Audio-matching review already lives
## in step2 EXPLORE.
##
##   * The WHOLE card is the tap target (one Button per word, a mouse-ignore
##     speaker chip drawn inside it). Tapping speaks the word in the one
##     consistent Zira female voice, highlights the card, updates the review
##     strip, and marks the word heard (star). It never advances NEXT.
##   * REPLAY ALL plays the ten words sequentially in review order with a
##     moving card highlight; it is stoppable (button toggle, any card tap,
##     NEXT, leaving, app pause), never advances the counter, and never marks
##     words heard.
##   * NEXT walks the ten review items; on the last card it becomes FINISH and
##     records the step once. Completion is a celebration panel only — the
##     final badge / journey-complete state belongs to step4 PLAY through the
##     existing generic renderer (`record_attempt`), exactly as in every other
##     destination. This screen never calls `record_attempt()`, matching the
##     LEARN contract in `GameState.record_word_trail_step`.
##   * OUR JOURNEY board shows the eight destinations from true records only:
##     gold "Complete" tiles from `is_mission_completed`, open tiles for
##     reached destinations, padlocked dim tiles for locked ones. School's
##     own tile never lights as a completed destination from step1 alone.
##
## Behind the interface runs the persistent School3DPresentation: the actual
## production campus (gate sign, four signed buildings, playground, flag)
## built by `SchoolCampus.build()` in a dedicated SubViewport, with the
## learner's Player3D rig as guide and three idle Player3D classmates.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")
const WQStyles = preload("res://scripts/ui/word_quest_styles.gd")
const WQColors = preload("res://resources/ui/theme/WordQuestColors.gd")
const WordTrailAudio = preload("res://scripts/ui/word_trail_audio.gd")
const Session1Audio = preload("res://scripts/ui/session1_audio.gd")
const WORD_TRAIL_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"

const LOCATION_ID: String = "school"
const STEP_ID: String = "step1"
const TOTAL_ITEMS: int = 10
const SESSION_TEXT: String = "SESSION 8: MAGLAMBING INTEGRATED SCHOOL"
const STEP_TEXT: String = "STEP 1 – LEARN"
const TITLE_TEXT: String = "FINAL CHALLENGE: REVIEW WORD CARDS"

## The ten review words in Day 8 data order (display case preserved: "I").
const TARGET_WORDS: Array[String] = ["I", "a", "the", "we", "can", "help", "said", "they", "is", "it"]

## One identity colour per word (keyed by lowercase word).
const WORD_COLORS: Dictionary = {
	"i": Color(1.0, 0.72, 0.78),
	"a": Color(0.62, 0.85, 1.0),
	"the": Color(1.0, 0.93, 0.55),
	"we": Color(0.72, 0.95, 0.62),
	"can": Color(0.84, 0.78, 1.0),
	"help": Color(1.0, 0.80, 0.62),
	"said": Color(0.58, 0.90, 0.72),
	"they": Color(1.0, 0.66, 0.78),
	"is": Color(0.55, 0.82, 1.0),
	"it": Color(1.0, 0.90, 0.48),
}

## The six learner instructions (Day 8 step1 wording, Grade-3 short lines).
const INSTRUCTIONS: Array[String] = [
	"Look at the word cards on the screen.",
	"Tap a card to hear the word.",
	"Read the word aloud after listening.",
	"Review all ten words: I, a, the, we, can, help, said, they, is, and it.",
	"Replay the audio whenever you need help.",
	"Continue until you have reviewed all ten words.",
]

const CHALLENGE_TEXT: String = "Can you recognize all ten words? Collect your final badge and celebrate your progress!"

const PROMPT_LEARN: String = "Tap a word card to hear it, then read the word aloud."
const GUIDANCE_LEARN: String = "Tap a word card to hear it, then read the word aloud."
const FEEDBACK_UNAVAILABLE: String = "Voice is not available here. Read the word aloud!"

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
var item_index: int = 0
## When a card is tapped, the review strip previews that word's item (unique
## per word here). -1 means the strip follows the NEXT sequence.
var preview_index: int = -1
var completed: bool = false
var completion_recorded: bool = false
var last_audio_request: String = ""
var last_audio_ok: bool = false
var last_tapped: String = ""
## Words already heard by a deliberate card tap this run (drives card stars).
var heard_words: Dictionary = {}
## True after a failed speak attempt (honest message in the guidance plaque).
var audio_unavailable: bool = false
var next_press_count: int = 0
var word_card_press_count: int = 0
var replay_all_press_count: int = 0
var home_press_count: int = 0
var layout_metrics: Dictionary = {}

## Replay All sequential playback state (see _play_replay_sequence).
var replay_playing: bool = false
var replay_highlight_word: String = ""
## Test-adjustable pacing (production defaults unchanged).
var replay_gap_seconds: float = 0.18
var replay_poll_seconds: float = 0.025

var _progress_label: Label = null
var _progress_bar: ProgressBar = null
var _board_prompt: Label = null
var _review_chip: PanelContainer = null
var _review_word_label: Label = null
var _review_status_label: Label = null
var _guidance_label: Label = null
var _next_button: Button = null
var _replay_button: Button = null
var _next_chevron: Control = null
var _card_buttons: Dictionary = {}
var _speaker_chips: Dictionary = {}
var _heard_stars: Dictionary = {}
var _replay_token: int = 0
## Persistent 3D presentation backdrop (School3DPresentation component, built
## once in _ready, never freed by _clear).
var _presentation: School3DPresentation = null


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	items = _load_items()
	_make_school_presentation()
	_rebuild()
	if not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)


func _exit_tree() -> void:
	_stop_replay()
	WordTrailAudio.stop()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_stop_replay()


func _on_viewport_resized() -> void:
	_rebuild()


# -----------------------------------------------------------------------------
# Data
# -----------------------------------------------------------------------------

## Reads the exact ten Day 8 review cards from the session JSON. Items are
## word-only (no sentences in the source data); anything other than exactly
## ten items is treated as missing content rather than inventing cards.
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
		var word: String = str(item.get("word", "")).strip_edges()
		if word.is_empty():
			continue
		out.append({"word": word})
	if out.size() != TOTAL_ITEMS:
		push_error("[SchoolWordCards] School LEARN expected %d items, got %d." % [TOTAL_ITEMS, out.size()])
		return []
	return out


func _key(word: String) -> String:
	return word.strip_edges().to_lower()


func _display_index() -> int:
	if preview_index >= 0 and preview_index < items.size():
		return preview_index
	return clampi(item_index, 0, maxi(items.size() - 1, 0))


func _display_item() -> Dictionary:
	if items.is_empty():
		return {}
	return items[_display_index()]


## The (unique) item index carrying `word`, first occurrence in data order.
func _matching_item_index(word: String) -> int:
	var key: String = _key(word)
	for index: int in items.size():
		if _key(str(items[index].get("word", ""))) == key:
			return index
	return -1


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
	_stop_replay()
	for child: Node in get_children():
		if child == _presentation:
			continue
		remove_child(child)
		child.queue_free()
	_progress_label = null
	_progress_bar = null
	_board_prompt = null
	_review_chip = null
	_review_word_label = null
	_review_status_label = null
	_guidance_label = null
	_next_button = null
	_replay_button = null
	_next_chevron = null
	_card_buttons.clear()
	_speaker_chips.clear()
	_heard_stars.clear()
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
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	scroll.add_child(column)

	column.add_child(_build_header())
	if items.is_empty():
		column.add_child(_build_missing())
	elif completed:
		column.add_child(_build_completion())
	else:
		column.add_child(_build_body())
	call_deferred("_capture_layout_metrics")
	call_deferred("_sync_school_backdrop")


# -----------------------------------------------------------------------------
# 3D school presentation (shared School3DPresentation; host wrappers only)
# -----------------------------------------------------------------------------

func _make_school_presentation() -> void:
	_presentation = School3DPresentation.new()
	_presentation.name = "School3DBackdrop"
	add_child(_presentation)
	_presentation.build()


func _guide_should_show() -> bool:
	return not completed and not _compact() and not _portrait()


func _sync_school_backdrop() -> void:
	if _presentation == null:
		return
	_presentation.set_avatar_visible(_guide_should_show())
	_presentation.sync_backdrop()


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

	var home: Button = _pill_button("SCHOOL", false, Vector2(128.0, _lv(88.0, 64.0, 88.0)))
	home.name = "HomeButton"
	home.icon = ArtLibrary.UI_ICON_HOME
	home.add_theme_constant_override("icon_max_width", int(round(UIKit.px(19.0))))
	home.add_theme_constant_override("h_separation", int(round(UIKit.px(3.0))))
	home.add_theme_font_size_override("font_size", _fs(14, 11, 12))
	home.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	home.tooltip_text = "Back to the School activity selection"
	home.pressed.connect(_on_back_pressed)
	row.add_child(home)

	# Session plaque in the header row (stacking it broke the 720p fit in
	# Session 7; the row placement keeps the full school name visible).
	if not _portrait() and not _compact() and _layout_size().x >= 900.0:
		var session: PanelContainer = PanelContainer.new()
		session.name = "SessionPlaque"
		session.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		session.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		session.add_theme_stylebox_override("panel", _plaque_box(
			Color(1.0, 0.84, 0.36), Color(0.62, 0.40, 0.10), 12))
		var session_label: Label = UIKit.display_label(SESSION_TEXT, 13, WQColors.WOOD_DARK)
		session_label.name = "SessionLabel"
		session_label.add_theme_font_size_override("font_size", _fs(12, 11, 12))
		session_label.add_theme_constant_override("outline_size", 0)
		session.add_child(session_label)
		row.add_child(session)

	var title_stack: VBoxContainer = VBoxContainer.new()
	title_stack.name = "TitleStack"
	title_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_stack.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_stack.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	row.add_child(title_stack)

	var title_panel: PanelContainer = PanelContainer.new()
	title_panel.name = "TitlePlaque"
	title_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var title_box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.94), Color(0.16, 0.55, 0.52), 18)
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

	var step: Label = UIKit.display_label(STEP_TEXT, 32, Color(0.08, 0.42, 0.40))
	step.name = "StepLabel"
	step.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	step.add_theme_font_size_override("font_size", _fs(32, 22, 25))
	step.add_theme_constant_override("outline_size", 0)
	title_column.add_child(step)

	var title: Label = UIKit.body_medium_label(TITLE_TEXT, 17, true, false)
	title.name = "TitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	title.add_theme_color_override("font_color", Color(0.08, 0.42, 0.40))
	title.add_theme_constant_override("outline_size", 0)
	title_column.add_child(title)

	var progress: PanelContainer = PanelContainer.new()
	progress.name = "ProgressPlaque"
	progress.custom_minimum_size = Vector2(UIKit.px(184.0), 0.0)
	progress.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	progress.add_theme_stylebox_override("panel", _plaque_box(
		Color(1.0, 0.97, 0.86), Color(0.82, 0.56, 0.12), 14))
	var progress_row: HBoxContainer = HBoxContainer.new()
	progress_row.add_theme_constant_override("separation", int(round(UIKit.px(7.0))))
	progress.add_child(progress_row)

	var star: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_STAR,
		Vector2(UIKit.px(30.0), UIKit.px(30.0)))
	star.name = "ProgressStar"
	star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	progress_row.add_child(star)

	var progress_column: VBoxContainer = VBoxContainer.new()
	progress_column.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	progress_row.add_child(progress_column)

	_progress_label = UIKit.display_label(_progress_text(), 24, WQColors.WOOD_DARK)
	_progress_label.name = "ProgressLabel"
	_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_progress_label.add_theme_font_size_override("font_size", _fs(22, 18, 20))
	_progress_label.add_theme_constant_override("outline_size", 0)
	progress_column.add_child(_progress_label)

	_progress_bar = ProgressBar.new()
	_progress_bar.name = "ProgressBar"
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = float(TOTAL_ITEMS)
	_progress_bar.value = 1.0
	_progress_bar.show_percentage = false
	_progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress_bar.custom_minimum_size = Vector2(UIKit.px(132.0), maxf(UIKit.px(14.0), 12.0))
	var bar_track: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.94), Color(0.82, 0.56, 0.12), 7)
	bar_track.set_border_width_all(2)
	_progress_bar.add_theme_stylebox_override("background", bar_track)
	_progress_bar.add_theme_stylebox_override("fill",
		_flat_box(Color(0.25, 0.62, 0.30), Color(0.16, 0.45, 0.20), 7))
	progress_column.add_child(_progress_bar)
	row.add_child(progress)
	return board


func _progress_text() -> String:
	if items.is_empty():
		return "LEARN 0 / %d" % TOTAL_ITEMS
	var total: int = items.size()
	if completed:
		return "%d / %d" % [total, total]
	return "LEARN %d / %d" % [clampi(item_index + 1, 1, total), total]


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
	if _portrait():
		row.add_child(_build_journey_panel())
	row.add_child(_build_guide_flank())

	var main: VBoxContainer = VBoxContainer.new()
	main.name = "MainColumn"
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	main.add_child(_build_learning_board())
	main.add_child(_build_footer())
	row.add_child(main)
	if not _portrait():
		row.add_child(_build_journey_panel())
	_refresh_item()
	return row


## Transparent layout reserver for the guide: where the presentation viewport's
## Player3D rig stands. Hidden when compact or portrait.
func _build_guide_flank() -> Control:
	var holder: Control = Control.new()
	holder.name = "GuideFlank"
	holder.custom_minimum_size = Vector2(UIKit.px(72.0), 0.0)
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.visible = not _compact() and not _portrait()
	return holder


# -----------------------------------------------------------------------------
# Instructions panel + Final Challenge strip
# -----------------------------------------------------------------------------

func _build_instructions_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "InstructionsPanel"
	if _portrait():
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		panel.custom_minimum_size = Vector2(UIKit.px(_lv(248.0, 216.0, 248.0)), 0.0)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.92), Color(0.16, 0.55, 0.52), 18)
	box.set_border_width_all(3)
	box.content_margin_left = UIKit.px(12.0)
	box.content_margin_right = UIKit.px(12.0)
	box.content_margin_top = UIKit.px(9.0)
	box.content_margin_bottom = UIKit.px(9.0)
	panel.add_theme_stylebox_override("panel", box)

	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(_lv(6.0, 6.0, 8.0)))))
	panel.add_child(column)

	var title_row: HBoxContainer = HBoxContainer.new()
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	title_row.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	column.add_child(title_row)

	var sprig_left: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_FOLIAGE,
		Vector2(UIKit.px(34.0), UIKit.px(18.0)))
	sprig_left.flip_h = true
	sprig_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_row.add_child(sprig_left)
	var title: Label = UIKit.display_label("Instructions:", 20, Color(0.08, 0.42, 0.40))
	title.name = "InstructionsTitle"
	title.add_theme_font_size_override("font_size", _fs(20, 16, 18))
	title.add_theme_constant_override("outline_size", 0)
	title_row.add_child(title)
	var sprig_right: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_FOLIAGE,
		Vector2(UIKit.px(34.0), UIKit.px(18.0)))
	sprig_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_row.add_child(sprig_right)

	var rows: Container = null
	if _portrait():
		var grid: GridContainer = GridContainer.new()
		grid.columns = 2
		grid.name = "InstructionRows"
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", int(round(UIKit.px(10.0))))
		grid.add_theme_constant_override("v_separation", int(round(UIKit.px(8.0))))
		rows = grid
	else:
		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.name = "InstructionRows"
		vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vbox.add_theme_constant_override("separation", int(round(UIKit.px(_lv(6.0, 6.0, 8.0)))))
		rows = vbox
	column.add_child(rows)
	for index: int in INSTRUCTIONS.size():
		rows.add_child(_instruction_row(index + 1, INSTRUCTIONS[index],
			INSTRUCTION_COLORS[index % INSTRUCTION_COLORS.size()]))

	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.custom_minimum_size = Vector2(0.0, UIKit.px(12.0))
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(spacer)
	column.add_child(_build_challenge_panel())
	return panel


func _build_challenge_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "ChallengePanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.93, 0.62), Color(0.82, 0.56, 0.12), 14)
	box.set_border_width_all(3)
	box.content_margin_left = UIKit.px(10.0)
	box.content_margin_right = UIKit.px(10.0)
	box.content_margin_top = UIKit.px(7.0)
	box.content_margin_bottom = UIKit.px(8.0)
	panel.add_theme_stylebox_override("panel", box)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	panel.add_child(column)

	var heading_row: HBoxContainer = HBoxContainer.new()
	heading_row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	column.add_child(heading_row)
	var heading: Label = UIKit.display_label("FINAL CHALLENGE:", 18, WQColors.WOOD_DARK)
	heading.name = "ChallengeLabel"
	heading.add_theme_font_size_override("font_size", _fs(16, 14, 15))
	heading.add_theme_constant_override("outline_size", 0)
	heading_row.add_child(heading)
	var trophy: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_STARBURST,
		Vector2(UIKit.px(26.0), UIKit.px(26.0)))
	trophy.name = "ChallengeTrophy"
	trophy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	trophy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading_row.add_child(trophy)

	var text: Label = UIKit.body_medium_label(CHALLENGE_TEXT, 17, true, true)
	text.name = "ChallengeText"
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_font_size_override("font_size", _fs(16, 14, 15))
	text.add_theme_color_override("font_color", WQColors.INK)
	text.add_theme_constant_override("outline_size", 0)
	column.add_child(text)
	return panel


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
	var badge_box: StyleBoxFlat = _flat_box(colour, colour.darkened(0.35), int(round(side * 0.5)))
	badge_box.set_border_width_all(2)
	badge_box.content_margin_left = 0.0
	badge_box.content_margin_right = 0.0
	badge_box.content_margin_top = 0.0
	badge_box.content_margin_bottom = 0.0
	badge.add_theme_stylebox_override("panel", badge_box)
	var number_label: Label = UIKit.display_label(str(number), 15, Color(1.0, 0.99, 0.94))
	number_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number_label.add_theme_font_size_override("font_size", _fs(15, 13, 14))
	number_label.add_theme_constant_override("outline_size", 0)
	badge.add_child(number_label)
	row.add_child(badge)

	var label: Label = UIKit.body_medium_label(text, 18, true, true)
	label.name = "InstructionText%d" % number
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", _fs(16, 16, 19))
	label.add_theme_color_override("font_color", WQColors.INK)
	label.add_theme_constant_override("outline_size", 0)
	row.add_child(label)
	return row


# -----------------------------------------------------------------------------
# Our Journey board (true progression records only)
# -----------------------------------------------------------------------------

func _build_journey_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "JourneyPanel"
	panel.add_theme_stylebox_override("panel", _wood_box())
	if _portrait():
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	else:
		panel.custom_minimum_size = Vector2(UIKit.px(180.0), 0.0)
		panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	panel.add_child(column)

	var title: Label = UIKit.display_label("OUR JOURNEY", 20, Color(1.0, 0.98, 0.90))
	title.name = "JourneyTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", _fs(17, 15, 17))
	title.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	title.add_theme_constant_override("outline_size", 4)
	column.add_child(title)

	var tiles: BoxContainer = null
	if _portrait():
		var strip: HBoxContainer = HBoxContainer.new()
		strip.name = "JourneyTiles"
		strip.alignment = BoxContainer.ALIGNMENT_CENTER
		strip.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
		tiles = strip
	else:
		var list: VBoxContainer = VBoxContainer.new()
		list.name = "JourneyTiles"
		list.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
		tiles = list
	column.add_child(tiles)

	for entry: Location in GameState.progression().ordered_locations():
		tiles.add_child(_build_journey_tile(entry))
	return panel


func _build_journey_tile(entry: Location) -> Control:
	var location_id: String = entry.id
	var is_complete: bool = GameState.is_mission_completed(location_id)
	var is_reached: bool = GameState.unlocked_locations.has(location_id)
	var tile: PanelContainer = PanelContainer.new()
	tile.name = "JourneyTile_%s" % location_id
	var fill: Color = Color(1.0, 0.99, 0.94)
	var edge: Color = Color(0.16, 0.55, 0.52)
	if is_complete:
		edge = Color(0.82, 0.56, 0.12)
	elif not is_reached:
		fill = Color(0.88, 0.87, 0.84)
		edge = Color(0.55, 0.53, 0.50)
	var tile_box: StyleBoxFlat = _flat_box(fill, edge, 12)
	tile_box.set_border_width_all(3 if is_complete else 2)
	tile_box.content_margin_left = UIKit.px(8.0)
	tile_box.content_margin_right = UIKit.px(8.0)
	tile_box.content_margin_top = UIKit.px(3.0)
	tile_box.content_margin_bottom = UIKit.px(3.0)
	tile.add_theme_stylebox_override("panel", tile_box)
	if not _portrait():
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	if _portrait():
		var mini: VBoxContainer = VBoxContainer.new()
		mini.alignment = BoxContainer.ALIGNMENT_CENTER
		mini.add_theme_constant_override("separation", int(round(UIKit.px(1.0))))
		tile.add_child(mini)
		var mini_icon: TextureRect = ArtLibrary.sprite(ArtLibrary.location(location_id),
			Vector2(UIKit.px(34.0), UIKit.px(34.0)))
		mini_icon.name = "JourneyIcon_%s" % location_id
		mini_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		mini_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not is_reached and not is_complete:
			mini_icon.modulate = Color(0.55, 0.55, 0.55)
		mini.add_child(mini_icon)
		var mini_name: Label = UIKit.body_medium_label(entry.display_name, 11, true, false)
		mini_name.name = "JourneyName_%s" % location_id
		mini_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mini_name.add_theme_font_size_override("font_size", 11)
		mini_name.add_theme_color_override("font_color", WQColors.INK if is_reached or is_complete else Color(0.45, 0.43, 0.40))
		mini_name.add_theme_constant_override("outline_size", 0)
		mini.add_child(mini_name)
		var mini_status: Label = UIKit.body_medium_label(_journey_status_text(location_id, is_complete, is_reached), 10, true, false)
		mini_status.name = "JourneyStatus_%s" % location_id
		mini_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mini_status.add_theme_font_size_override("font_size", 10)
		mini_status.add_theme_color_override("font_color", _journey_status_color(is_complete, is_reached))
		mini_status.add_theme_constant_override("outline_size", 0)
		mini.add_child(mini_status)
		return tile

	var tile_row: HBoxContainer = HBoxContainer.new()
	tile_row.add_theme_constant_override("separation", int(round(UIKit.px(7.0))))
	tile.add_child(tile_row)

	var icon: TextureRect = ArtLibrary.sprite(ArtLibrary.location(location_id),
		Vector2(UIKit.px(28.0), UIKit.px(28.0)))
	icon.name = "JourneyIcon_%s" % location_id
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not is_reached and not is_complete:
		icon.modulate = Color(0.55, 0.55, 0.55)
	tile_row.add_child(icon)

	var text_column: VBoxContainer = VBoxContainer.new()
	text_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_column.add_theme_constant_override("separation", int(round(UIKit.px(1.0))))
	tile_row.add_child(text_column)

	var name_label: Label = UIKit.body_medium_label(entry.display_name, 14, true, true)
	name_label.name = "JourneyName_%s" % location_id
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.add_theme_font_size_override("font_size", _fs(12, 12, 13))
	name_label.add_theme_color_override("font_color", WQColors.INK if is_reached or is_complete else Color(0.45, 0.43, 0.40))
	name_label.add_theme_constant_override("outline_size", 0)
	text_column.add_child(name_label)

	var status: Label = UIKit.body_medium_label(_journey_status_text(location_id, is_complete, is_reached), 12, true, false)
	status.name = "JourneyStatus_%s" % location_id
	status.add_theme_font_size_override("font_size", _fs(10, 10, 12))
	status.add_theme_color_override("font_color", _journey_status_color(is_complete, is_reached))
	status.add_theme_constant_override("outline_size", 0)
	text_column.add_child(status)

	if not is_reached and not is_complete:
		var lock: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_PADLOCK,
			Vector2(UIKit.px(22.0), UIKit.px(22.0)))
		lock.name = "JourneyLock_%s" % location_id
		lock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile_row.add_child(lock)
	return tile


## True-state tile caption. Destination completion comes only from
## `is_mission_completed` (record_attempt); School's step-1 trail record gets
## its own small mark and never lights the destination badge.
func _journey_status_text(location_id: String, is_complete: bool, is_reached: bool) -> String:
	if is_complete:
		return "Complete · Stars: %d" % GameState.best_stars(location_id)
	if location_id == LOCATION_ID and GameState.word_trail_step_completed(location_id, STEP_ID):
		return "Step 1 done"
	if is_reached:
		return "Open"
	return "Locked"


func _journey_status_color(is_complete: bool, is_reached: bool) -> Color:
	if is_complete:
		return Color(0.62, 0.40, 0.08)
	if is_reached:
		return Color(0.08, 0.42, 0.40)
	return Color(0.45, 0.43, 0.40)


# -----------------------------------------------------------------------------
# Learning board: prompt, ten word cards, review strip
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
	inset.add_theme_stylebox_override("panel", _board_inset_box())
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
	_board_prompt = UIKit.display_label(PROMPT_LEARN, 23, WQColors.WOOD_DARK)
	_board_prompt.name = "BoardPrompt"
	_board_prompt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_board_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_board_prompt.add_theme_font_size_override("font_size", _fs(23, 18, 20))
	_board_prompt.add_theme_constant_override("outline_size", 0)
	prompt_plaque.add_child(_board_prompt)
	column.add_child(prompt_plaque)

	column.add_child(_build_cards_grid())
	column.add_child(_build_review_panel())
	return board


## Ten word cards: five across, two rows (reference arrangement). Each card
## is ONE button; the small speaker chip inside is decoration only.
func _build_cards_grid() -> Control:
	var grid: GridContainer = GridContainer.new()
	grid.name = "WordCardsGrid"
	grid.columns = 5 if _layout_size().x >= 900.0 else 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", int(round(UIKit.px(12.0))))
	grid.add_theme_constant_override("v_separation", int(round(UIKit.px(12.0))))

	_card_buttons.clear()
	_speaker_chips.clear()
	_heard_stars.clear()
	for item: Dictionary in items:
		grid.add_child(_build_card(str(item.get("word", ""))))
	return grid


func _build_card(word: String) -> Button:
	var key: String = _key(word)
	var button: Button = Button.new()
	button.name = "WordCard_%s" % key
	button.text = word
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(
		maxf(UIKit.px(124.0), 88.0),
		maxf(UIKit.px(_lv(120.0, 104.0, 124.0)), 88.0))
	button.add_theme_font_override("font", UIKit.font_display_face())
	button.add_theme_font_size_override("font_size", _fs(40, 30, 36))
	button.add_theme_color_override("font_color", WQColors.INK)
	button.add_theme_color_override("font_hover_color", WQColors.INK)
	button.add_theme_color_override("font_pressed_color", WQColors.INK)
	button.add_theme_color_override("font_focus_color", WQColors.INK)
	button.tooltip_text = "Hear the word '%s'" % word
	button.pressed.connect(_on_card_pressed.bind(word))

	var chip: PanelContainer = PanelContainer.new()
	chip.name = "SpeakerChip_%s" % key
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	chip.offset_left = -UIKit.px(56.0)
	chip.offset_top = -UIKit.px(56.0)
	chip.offset_right = -UIKit.px(12.0)
	chip.offset_bottom = -UIKit.px(12.0)
	chip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	chip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var chip_box: StyleBoxFlat = _flat_box(Color(0.16, 0.55, 0.95), Color(0.08, 0.32, 0.62), 22)
	chip_box.set_border_width_all(3)
	chip_box.content_margin_left = UIKit.px(9.0)
	chip_box.content_margin_right = UIKit.px(9.0)
	chip_box.content_margin_top = UIKit.px(9.0)
	chip_box.content_margin_bottom = UIKit.px(9.0)
	chip.add_theme_stylebox_override("panel", chip_box)
	button.add_child(chip)
	_speaker_chips[key] = chip

	var icon: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_ACTIVITY_SOUND,
		Vector2(UIKit.px(26.0), UIKit.px(26.0)))
	icon.name = "SpeakerIcon_%s" % key
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	icon.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chip.add_child(icon)

	var heard: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_STAR,
		Vector2(UIKit.px(28.0), UIKit.px(28.0)))
	heard.name = "HeardStar_%s" % key
	heard.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heard.set_anchors_preset(Control.PRESET_TOP_LEFT)
	heard.offset_left = UIKit.px(8.0)
	heard.offset_top = UIKit.px(8.0)
	heard.offset_right = UIKit.px(36.0)
	heard.offset_bottom = UIKit.px(36.0)
	heard.visible = false
	button.add_child(heard)
	_heard_stars[key] = heard

	PressFeedback.attach(button, 18, false)
	_card_buttons[key] = button
	return button


## The review strip under the cards: the word currently being reviewed in a
## big colour chip, plus how many distinct words have been heard. Day 8 items
## carry no example sentences, so this panel replaces the sentence panel
## without inventing any.
func _build_review_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "ReviewPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(0.0, UIKit.px(88.0))
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.98, 0.88), Color(0.08, 0.42, 0.40), 16)
	box.set_border_width_all(3)
	box.content_margin_left = UIKit.px(16.0)
	box.content_margin_right = UIKit.px(16.0)
	box.content_margin_top = UIKit.px(8.0)
	box.content_margin_bottom = UIKit.px(9.0)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.20)
	box.shadow_size = 4
	box.shadow_offset = Vector2(0.0, 3.0)
	panel.add_theme_stylebox_override("panel", box)

	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(14.0))))
	panel.add_child(row)

	var caption: Label = UIKit.display_label("NOW REVIEWING:", 20, Color(0.08, 0.42, 0.40))
	caption.name = "ReviewCaption"
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", _fs(20, 16, 18))
	caption.add_theme_constant_override("outline_size", 0)
	row.add_child(caption)

	_review_chip = PanelContainer.new()
	_review_chip.name = "ReviewWordChip"
	_review_chip.custom_minimum_size = Vector2(UIKit.px(150.0), UIKit.px(56.0))
	row.add_child(_review_chip)
	_review_word_label = UIKit.display_label("", 40, WQColors.INK)
	_review_word_label.name = "ReviewWordLabel"
	_review_word_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_review_word_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_review_word_label.add_theme_font_size_override("font_size", _fs(40, 32, 36))
	_review_word_label.add_theme_constant_override("outline_size", 0)
	_review_chip.add_child(_review_word_label)

	_review_status_label = UIKit.body_medium_label("", 19, true, false)
	_review_status_label.name = "ReviewStatusLabel"
	_review_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_review_status_label.add_theme_font_size_override("font_size", _fs(19, 16, 18))
	_review_status_label.add_theme_color_override("font_color", Color(0.08, 0.42, 0.40))
	_review_status_label.add_theme_constant_override("outline_size", 0)
	row.add_child(_review_status_label)
	return panel


# -----------------------------------------------------------------------------
# Footer: REPLAY ALL / guidance / NEXT
# -----------------------------------------------------------------------------

func _build_footer() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "Footer"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))

	_replay_button = _pill_button("REPLAY ALL", false, Vector2(208.0, 88.0))
	_replay_button.name = "ReplayAllButton"
	_replay_button.custom_minimum_size.y = 88.0
	_replay_button.icon = ArtLibrary.UI_ACTIVITY_SOUND
	_replay_button.add_theme_constant_override("icon_max_width", int(round(UIKit.px(24.0))))
	_replay_button.add_theme_font_size_override("font_size", _fs(19, 15, 16))
	_replay_button.tooltip_text = "Hear all ten words, one by one"
	_replay_button.pressed.connect(_on_replay_all_pressed)
	row.add_child(_replay_button)

	var plaque: PanelContainer = PanelContainer.new()
	plaque.name = "FooterGuidancePlaque"
	plaque.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plaque.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plaque.custom_minimum_size = Vector2(0.0, UIKit.px(52.0))
	var plaque_box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.94), Color(0.16, 0.55, 0.52), 14)
	plaque_box.set_border_width_all(2)
	plaque_box.content_margin_left = UIKit.px(12.0)
	plaque_box.content_margin_right = UIKit.px(12.0)
	plaque_box.content_margin_top = UIKit.px(4.0)
	plaque_box.content_margin_bottom = UIKit.px(4.0)
	plaque.add_theme_stylebox_override("panel", plaque_box)
	row.add_child(plaque)

	_guidance_label = UIKit.body_medium_label(GUIDANCE_LEARN, 21, true, true)
	_guidance_label.name = "FooterGuidance"
	_guidance_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_guidance_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_guidance_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_guidance_label.add_theme_font_size_override("font_size", _fs(21, 17, 19))
	_guidance_label.add_theme_color_override("font_color", WQColors.INK)
	_guidance_label.add_theme_constant_override("outline_size", 0)
	plaque.add_child(_guidance_label)

	_next_button = _pill_button("NEXT", true, Vector2(208.0, 88.0))
	_next_button.name = "NextButton"
	_next_button.custom_minimum_size.y = 88.0
	_next_button.add_theme_font_size_override("font_size", _fs(25, 19, 21))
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


## A crisp vector chevron instead of an arrow glyph the display font may not
## carry. Mouse-transparent, so the whole pill stays one touch target.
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
	_refresh_cards(_key(word))
	_refresh_review_strip(word)
	_refresh_progress()
	if _next_button != null and is_instance_valid(_next_button):
		_next_button.text = "FINISH" if item_index >= items.size() - 1 else "NEXT"
	if _guidance_label != null and is_instance_valid(_guidance_label):
		_guidance_label.text = FEEDBACK_UNAVAILABLE if audio_unavailable else GUIDANCE_LEARN
	if _replay_button != null and is_instance_valid(_replay_button):
		_replay_button.text = "STOP" if replay_playing else "REPLAY ALL"


func _refresh_review_strip(word: String) -> void:
	if _review_word_label != null and is_instance_valid(_review_word_label):
		_review_word_label.text = word
	if _review_chip != null and is_instance_valid(_review_chip):
		var fill: Color = _word_color(word)
		var chip_box: StyleBoxFlat = _flat_box(fill.lightened(0.35), fill.darkened(0.38), 14)
		chip_box.set_border_width_all(3)
		chip_box.content_margin_left = UIKit.px(18.0)
		chip_box.content_margin_right = UIKit.px(18.0)
		chip_box.content_margin_top = UIKit.px(4.0)
		chip_box.content_margin_bottom = UIKit.px(6.0)
		_review_chip.add_theme_stylebox_override("panel", chip_box)
	if _review_status_label != null and is_instance_valid(_review_status_label):
		_review_status_label.text = "Heard: %d / %d" % [heard_words.size(), TOTAL_ITEMS]


## Restyles all ten cards. The display word gets the gold selected glow; while
## Replay All runs, the currently sounding word gets the same glow.
func _refresh_cards(selected_key: String) -> void:
	for word: String in TARGET_WORDS:
		var key: String = _key(word)
		var button: Button = _card_buttons.get(key) as Button
		if button == null or not is_instance_valid(button):
			continue
		var kind: String = "normal"
		if replay_playing and key == replay_highlight_word:
			kind = "selected"
		elif key == selected_key:
			kind = "selected"
		button.add_theme_stylebox_override("normal", _card_box(key, kind, "normal"))
		button.add_theme_stylebox_override("hover", _card_box(key, kind, "hover"))
		button.add_theme_stylebox_override("pressed", _card_box(key, kind, "pressed"))
		button.add_theme_stylebox_override("hover_pressed", _card_box(key, kind, "pressed"))
		button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var heard: Control = _heard_stars.get(key) as Control
		if heard != null and is_instance_valid(heard):
			heard.visible = bool(heard_words.get(key, false))


func _card_box(key: String, kind: String, state: String) -> StyleBoxFlat:
	var fill: Color = _word_color(key)
	var face: Color = fill.lightened(0.22)
	var edge: Color = fill.darkened(0.34)
	if state == "hover":
		face = fill.lightened(0.30)
	elif state == "pressed":
		face = fill.darkened(0.06)
	if kind == "selected":
		edge = Color(0.30, 0.18, 0.07)
	var box: StyleBoxFlat = _flat_box(face, edge, 18)
	box.set_border_width_all(5 if kind == "selected" else 4)
	box.content_margin_left = UIKit.px(8.0)
	box.content_margin_right = UIKit.px(8.0)
	box.content_margin_top = UIKit.px(4.0)
	box.content_margin_bottom = UIKit.px(6.0)
	if kind == "selected":
		box.shadow_color = Color(1.0, 0.84, 0.30, 0.75)
		box.shadow_size = 7
		box.shadow_offset = Vector2(0.0, 3.0)
	else:
		box.shadow_color = Color(0.10, 0.05, 0.02, 0.22)
		box.shadow_size = 4
		box.shadow_offset = Vector2(0.0, 3.0)
	return box


func _refresh_progress() -> void:
	if _progress_label != null and is_instance_valid(_progress_label):
		_progress_label.text = _progress_text()
	if _progress_bar != null and is_instance_valid(_progress_bar):
		var current: int = TOTAL_ITEMS if completed else item_index + 1
		_progress_bar.value = float(clampi(current, 0, TOTAL_ITEMS))


# -----------------------------------------------------------------------------
# Voice: ONE consistent female speaker (Zira recordings, female TTS fallback)
# -----------------------------------------------------------------------------

## Speaks one word with the activity's single female voice. Recordings in the
## simulate bank (Microsoft Zira) always win; the only fallback is explicitly
## female-selected device TTS, which fails closed. The Joanna MP3 bank and the
## arbitrary default voice are never used here.
func _speak_word_female(word: String) -> bool:
	WordTrailAudio.stop()
	if Session1Audio.has_simulate_word(word):
		var stream: AudioStream = Session1Audio.simulate_word_stream(word)
		return stream != null and AudioManager.play_voice(stream)
	return WordTrailAudio.speak_female_word(word)


## True when every target word can sound in the one female voice right now:
## a Zira recording exists, or a female-identifiable TTS voice does (the
## sentence-style predicate that never consults the Joanna bank).
func _can_speak_all() -> bool:
	if not AudioManager.is_voice_enabled():
		return false
	for word: String in TARGET_WORDS:
		if not Session1Audio.has_simulate_word(word) \
				and not WordTrailAudio.can_speak_female_sentence(word):
			return false
	return true


func _speak_word(word: String) -> void:
	if word.is_empty():
		return
	last_audio_request = word
	last_audio_ok = _speak_word_female(word)
	if last_audio_ok:
		heard_words[_key(word)] = true
		audio_unavailable = false
	else:
		audio_unavailable = true


# -----------------------------------------------------------------------------
# Interaction: card taps, NEXT, REPLAY ALL
# -----------------------------------------------------------------------------

## The one card tap: hear the tapped word, preview it in the review strip,
## mark it heard. Never advances the item counter and never navigates. Any
## tap stops a running Replay All sequence first (the tap owns the voice).
func _on_card_pressed(word: String) -> void:
	_stop_replay()
	word_card_press_count += 1
	last_tapped = word
	var match_index: int = _matching_item_index(word)
	if match_index >= 0:
		preview_index = match_index
	_speak_word(word)
	_refresh_item()


func _on_next_pressed() -> void:
	_stop_replay()
	next_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	preview_index = -1
	audio_unavailable = false
	if item_index >= items.size() - 1:
		_finish_mission()
		return
	item_index += 1
	last_audio_request = ""
	_refresh_item()


## REPLAY ALL: toggle. Playing speaks the ten words sequentially in review
## order with a moving card highlight; pressing again stops. It never touches
## the item counter, heard stars, or any save state.
func _on_replay_all_pressed() -> void:
	replay_all_press_count += 1
	if replay_playing:
		_stop_replay()
		return
	if not _can_speak_all():
		audio_unavailable = true
		_refresh_item()
		return
	audio_unavailable = false
	_replay_token += 1
	var token: int = _replay_token
	replay_playing = true
	_refresh_item()
	_play_replay_sequence(token)


func _stop_replay() -> void:
	_replay_token += 1
	if replay_playing:
		replay_playing = false
		replay_highlight_word = ""
		WordTrailAudio.stop()
		if _replay_button != null and is_instance_valid(_replay_button):
			_replay_button.text = "REPLAY ALL"
		_refresh_cards(_key(str(_display_item().get("word", ""))))


## Sequential Replay All playback: one word at a time, poll-with-cap end
## detection (word_corner_simulate precedent), token-guarded throughout.
## Fire-and-forget; every stop path bumps the token first.
func _play_replay_sequence(token: int) -> void:
	for word: String in TARGET_WORDS:
		if token != _replay_token or not is_inside_tree():
			return
		if not AudioManager.is_voice_enabled():
			break
		var key: String = _key(word)
		replay_highlight_word = key
		_refresh_cards(_key(str(_display_item().get("word", ""))))
		var recorded: bool = Session1Audio.has_simulate_word(word)
		var stream: AudioStream = Session1Audio.simulate_word_stream(word) if recorded else null
		var total: float = stream.get_length() if recorded and stream != null \
			else clampf(0.12 * float(word.length()) + 0.25, 0.4, 1.2)
		if not _speak_word_female(word):
			audio_unavailable = true
			_refresh_item()
			break
		var cap: float = total + 0.3 if recorded else maxf(total * 1.75, total + 0.6)
		var elapsed: float = 0.0
		var saw_playing: bool = false
		while elapsed < cap:
			await get_tree().create_timer(replay_poll_seconds).timeout
			elapsed += replay_poll_seconds
			if token != _replay_token or not is_inside_tree() or not AudioManager.is_voice_enabled():
				return
			var playing_now: bool = AudioManager.is_voice_playing() if recorded \
				else WordTrailAudio.is_tts_speaking()
			saw_playing = saw_playing or playing_now
			if saw_playing and not playing_now:
				break
		if token != _replay_token or not is_inside_tree():
			return
		await get_tree().create_timer(replay_gap_seconds).timeout
	if token != _replay_token:
		return
	replay_playing = false
	replay_highlight_word = ""
	_refresh_item()


# -----------------------------------------------------------------------------
# Completion
# -----------------------------------------------------------------------------

## Records the finished LEARN step once (10/10 trail record). Deliberately
## never calls `record_attempt()`: the final badge and journey completion
## belong to step4 PLAY, exactly as in every other destination.
func _finish_mission() -> void:
	completed = true
	preview_index = -1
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
	panel.custom_minimum_size = Vector2(UIKit.px(620.0), 0.0)
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.92), Color(0.16, 0.55, 0.52), 24)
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

	var title: Label = UIKit.display_label("Great Job!", 40, Color(0.08, 0.42, 0.40))
	title.name = "CompletionTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", _fs(40, 28, 32))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)

	var subtitle: Label = UIKit.body_medium_label(
		"You reviewed all ten words! Step 1 complete.", 20, true, true)
	subtitle.name = "CompletionSubtitle"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_font_size_override("font_size", _fs(20, 15, 17))
	subtitle.add_theme_color_override("font_color", WQColors.INK_SOFT)
	subtitle.add_theme_constant_override("outline_size", 0)
	column.add_child(subtitle)

	var score: Label = UIKit.display_label("10 / 10 WORDS", 24, WQColors.WOOD_DARK)
	score.name = "CompletionScore"
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score.add_theme_font_size_override("font_size", _fs(24, 18, 20))
	score.add_theme_constant_override("outline_size", 0)
	column.add_child(score)

	var words_column: VBoxContainer = VBoxContainer.new()
	words_column.name = "CompletionWords"
	words_column.alignment = BoxContainer.ALIGNMENT_CENTER
	words_column.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	column.add_child(words_column)
	for row_index: int in 2:
		var words_row: HBoxContainer = HBoxContainer.new()
		words_row.alignment = BoxContainer.ALIGNMENT_CENTER
		words_row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
		words_column.add_child(words_row)
		for col_index: int in 5:
			var word: String = TARGET_WORDS[row_index * 5 + col_index]
			var chip: PanelContainer = PanelContainer.new()
			chip.name = "CompletionChip_%s" % _key(word)
			chip.custom_minimum_size = Vector2(UIKit.px(74.0), UIKit.px(40.0))
			var chip_box: StyleBoxFlat = _flat_box(_word_color(word), _word_color(word).darkened(0.38), 11)
			chip_box.set_border_width_all(2)
			chip.add_theme_stylebox_override("panel", chip_box)
			var chip_label: Label = UIKit.display_label(word, 20, WQColors.INK)
			chip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			chip_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			chip_label.add_theme_font_size_override("font_size", _fs(20, 16, 17))
			chip_label.add_theme_constant_override("outline_size", 0)
			chip.add_child(chip_label)
			words_row.add_child(chip)

	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.name = "CompletionButtons"
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	column.add_child(buttons)

	var again: Button = _pill_button("PRACTICE AGAIN", true, Vector2(232.0, 88.0))
	again.name = "PracticeAgainButton"
	again.add_theme_font_size_override("font_size", _fs(17, 14, 15))
	again.pressed.connect(_on_practice_again_pressed)
	buttons.add_child(again)

	var back: Button = _pill_button("BACK TO SCHOOL", false, Vector2(232.0, 88.0))
	back.name = "BackToSchoolButton"
	back.add_theme_font_size_override("font_size", _fs(17, 14, 15))
	back.pressed.connect(_on_back_pressed)
	buttons.add_child(back)
	return centre


func _on_practice_again_pressed() -> void:
	_stop_replay()
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	item_index = 0
	preview_index = -1
	completed = false
	completion_recorded = false
	last_audio_request = ""
	heard_words.clear()
	audio_unavailable = false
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
		"The final review word cards could not be read. Please go back and try again.", 16, true, true)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	body.add_theme_color_override("font_color", WQColors.INK_SOFT)
	body.add_theme_constant_override("outline_size", 0)
	column.add_child(body)

	var back: Button = _pill_button("BACK TO SCHOOL", true, Vector2(232.0, 88.0))
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(_on_back_pressed)
	column.add_child(back)
	return centre


# -----------------------------------------------------------------------------
# Navigation
# -----------------------------------------------------------------------------

func _on_back_pressed() -> void:
	_stop_replay()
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
	var ink: Color = Color(1.0, 0.98, 0.90) if primary else WQColors.INK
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


## The lighter carved plank inset inside the main wooden board.
func _board_inset_box() -> StyleBoxFlat:
	var box: StyleBoxFlat = _flat_box(
		Color(0.67, 0.45, 0.23), Color(0.35, 0.20, 0.08), 14)
	box.set_border_width_all(2)
	box.content_margin_left = UIKit.px(8.0)
	box.content_margin_right = UIKit.px(8.0)
	box.content_margin_top = UIKit.px(7.0)
	box.content_margin_bottom = UIKit.px(7.0)
	return box


func _word_color(word: String) -> Color:
	return WORD_COLORS.get(_key(word), WQColors.CREAM_WARM) as Color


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

## A vector chevron for the navigation pill, drawn rather than typed so it
## cannot turn into a missing-glyph box at large display sizes.
class Chevron extends Control:
	var points_right: bool = true
	var colour: Color = Color(1.0, 0.98, 0.92)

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
			centre + Vector2(-direction * reach * 0.6, reach),
		])
		draw_polyline(points, colour, maxf(2.0, h * 0.045), true)
