class_name LibuacanWordCards
extends Control
## SESSION 7 / LIBUACAN / Activity 1 - LEARN: Cold Spring Word Cards.
##
## The dedicated Libuacan LEARN screen, opened from the Libuacan hub's LEARN card
## and hosted over the live 3D village by ActivityOverlay3D. Simplified Phase-2
## interaction (one control per word):
##
##   PHASE A - WORD LEARNING: five colorful word cards are always on screen
##   (three over two). The WHOLE card is the tap target: tapping a card speaks
##   that word in the one consistent female voice, highlights the card, and
##   shows one of its example sentences with the target word boxed in the
##   card's own colour. A small speaker chip is drawn inside each card as a
##   visual cue only (mouse-ignore, never a second control). A star appears on
##   a card once its word has been heard. NEXT is the only way the numbered
##   item advances. (Phase 4: the first-open tutorial visual was removed
##   entirely — its tap dot read as a stray white circle on THE.)
##
##   PHASE B - AUDIO-FREE RECOGNITION: after item 20 ("FIND THE WORDS") every
##   target occurrence in the same 20 sentences is a plain black blank and the
##   speaker chips disappear. The learner taps the card that belongs in the
##   blank: a wrong tap leaves the blank plain with "Try again! You can do
##   it!" and stays; a correct tap fills the blank green with "Great job!
##   That's correct!" for a moment, then advances automatically. The only
##   audio in this phase is on explicit request: HEAR THE WORDS AGAIN plays
##   the target word's Zira recording in place and changes nothing else.
##
##   PHASE C - COMPLETION: celebration panel, PRACTICE AGAIN, BACK TO LIBUACAN.
##
## Voice: ONE consistent female speaker (Microsoft Zira) for all five words.
## `_speak_word_female` plays the simulate-bank Zira recording when present,
## else explicitly female-selected device TTS (`WordTrailAudio.speak_female_word`,
## fail-closed). The Joanna MP3 bank and the arbitrary `voices[0]` default are
## never used here, so no male or mismatched voice can sound in this activity.
##
## Progression follows the existing LEARN convention only:
##   GameState.record_word_trail_step("libuacan_cold_spring", "step1", 20, 20, [])
## recorded once, when the learning round finishes. It deliberately never calls
## record_attempt(), so LEARN cannot award stars, complete Libuacan or unlock
## School. Recognition mistakes are practice feedback only.
##
## Behind the interface runs the persistent Libuacan3DPresentation: the actual
## production spring water, rocks, palms, cottages, stone path and wooden sign
## in a dedicated SubViewport, with the learner's own Player3D rig standing in
## the GuideFlank reserve beside the cards.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")
const WQStyles = preload("res://scripts/ui/word_quest_styles.gd")
const WQColors = preload("res://resources/ui/theme/WordQuestColors.gd")
const WordTrailAudio = preload("res://scripts/ui/word_trail_audio.gd")
const Session1Audio = preload("res://scripts/ui/session1_audio.gd")
const WORD_TRAIL_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"

const LOCATION_ID: String = "libuacan_cold_spring"
const STEP_ID: String = "step1"
const TOTAL_ITEMS: int = 20
const SESSION_TEXT: String = "SESSION 7: LIBUACAN"
const STEP_TEXT: String = "STEP 1 – LEARN"
const TITLE_TEXT: String = "Cold Spring Word Cards"

const PHASE_LEARN: String = "learn"
const PHASE_RECOGNIZE: String = "recognize"

## Seconds the filled-in correct sentence + praise stay on screen before the
## recognition round advances on its own (no extra tap needed). A var (not a
## const) so headless tests can shorten it instead of waiting in real time.
var correct_hold_seconds: float = 1.4

## The five target words in the reference card order (three over two).
const TARGET_WORDS: Array[String] = ["the", "and", "was", "said", "we"]

## One identity colour per target word, matching the reference cards.
const WORD_COLORS: Dictionary = {
	"the": Color(1.0, 0.93, 0.55),
	"and": Color(1.0, 0.72, 0.78),
	"was": Color(0.62, 0.85, 1.0),
	"said": Color(0.72, 0.95, 0.62),
	"we": Color(0.84, 0.78, 1.0),
}

## Short Grade-3 instruction wording (curriculum meaning unchanged).
const INSTRUCTIONS: Array[String] = [
	"Look at the word cards.",
	"Tap a card to hear the word.",
	"Say the word out loud.",
	"Read the example sentence.",
	"Try all five words.",
	"Next round: no sound. Find the word!",
	"Finish all 20 items.",
]

const RECOGNITION_INSTRUCTIONS: Array[String] = [
	"Read the sentence.",
	"Tap the missing word.",
	"Finish all 20 items.",
]

const CHALLENGE_TEXT: String = "Can you recognize the five words without audio help?"

const PROMPT_LEARN: String = "Tap a word card to hear it."
const PROMPT_RECOGNIZE: String = "Find the missing word! Read the sentence and tap the correct word."
const CAPTION_LEARN: String = "READ THE EXAMPLE SENTENCE"
const GUIDANCE_LEARN: String = "Press NEXT when you are ready."
const GUIDANCE_RECOGNIZE: String = "Read the sentence. Tap the missing word!"
const FEEDBACK_CORRECT: String = "Great job! That's correct!"
const FEEDBACK_WRONG: String = "Try again! You can do it!"
const FEEDBACK_UNAVAILABLE: String = "Voice is not available here. Read the word aloud!"

const INSTRUCTION_COLORS: Array[Color] = [
	Color(0.91, 0.35, 0.31),
	Color(0.28, 0.62, 0.90),
	Color(0.30, 0.68, 0.36),
	Color(0.95, 0.62, 0.18),
	Color(0.62, 0.40, 0.84),
	Color(0.90, 0.40, 0.62),
	Color(0.16, 0.62, 0.62),
]

## Set by a test harness so navigation can be exercised without leaving the tree.
static var suppress_navigation: bool = false

var items: Array[Dictionary] = []
var item_index: int = 0
## When a target card is tapped in the learning round, the board previews one of
## that word's items. -1 means the board follows the 20-item sequence. The item
## counter always follows item_index, never the preview.
var preview_index: int = -1
var phase: String = PHASE_LEARN
var recognition_index: int = 0
var recognition_correct: int = 0
var recognition_mistakes: int = 0
var completed: bool = false
var completion_recorded: bool = false
var last_audio_request: String = ""
var last_audio_ok: bool = false
var last_tapped: String = ""
var last_answer_word: String = ""
var last_answer_correct: bool = true
## "", "correct" or "wrong": drives the recognition feedback line.
var feedback_kind: String = ""
## Words already heard this run (drives the star on each card).
var heard_words: Dictionary = {}
## True after a failed speak attempt in the learning round (honest message).
var audio_unavailable: bool = false
var next_press_count: int = 0
var previous_press_count: int = 0
var word_card_press_count: int = 0
var recognition_press_count: int = 0
var listen_again_press_count: int = 0
var home_press_count: int = 0
var layout_metrics: Dictionary = {}

var _progress_label: Label = null
var _progress_bar: ProgressBar = null
var _board_prompt: Label = null
var _sentence_caption: Label = null
var _sentence_tokens: HFlowContainer = null
var _feedback_label: Label = null
var _guidance_label: Label = null
var _next_button: Button = null
var _prev_button: Button = null
var _listen_again_button: Button = null
var _prev_chevron: Control = null
var _next_chevron: Control = null
var _card_buttons: Dictionary = {}
var _speaker_chips: Dictionary = {}
var _heard_stars: Dictionary = {}
var _wrong_word: String = ""
## Correct-answer hold (recognition): the filled sentence + praise pause.
var _correct_hold_pending: bool = false
var _correct_hold_index: int = -1
var _hold_token: int = 0
## Persistent 3D presentation backdrop (shared Libuacan3DPresentation component,
## built once in _ready, never freed by _clear).
var _presentation: Libuacan3DPresentation = null


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	items = _load_items()
	_make_libuacan_presentation()
	_rebuild()
	if not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)


func _exit_tree() -> void:
	WordTrailAudio.stop()


func _on_viewport_resized() -> void:
	_rebuild()


func is_recognition_phase() -> bool:
	return phase == PHASE_RECOGNIZE


## The word the learner must produce right now: the learning display word in
## PHASE A, the blanked target word in PHASE B.
func current_target_word() -> String:
	if phase == PHASE_RECOGNIZE:
		var item: Dictionary = _recognition_item()
		return str(item.get("word", ""))
	return str(_display_item().get("word", ""))


# -----------------------------------------------------------------------------
# Data
# -----------------------------------------------------------------------------

## Reads the exact Libuacan LEARN sequence from the session JSON. Anything other
## than exactly 20 items is treated as missing content (honest panel) rather
## than presenting a partial sequence.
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
		push_error("[LibuacanWordCards] Libuacan LEARN expected %d items, got %d." % [TOTAL_ITEMS, out.size()])
		return []
	return out


func _display_index() -> int:
	if preview_index >= 0 and preview_index < items.size():
		return preview_index
	return clampi(item_index, 0, maxi(items.size() - 1, 0))


func _display_item() -> Dictionary:
	if items.is_empty():
		return {}
	return items[_display_index()]


func _recognition_item() -> Dictionary:
	if items.is_empty():
		return {}
	return items[clampi(recognition_index, 0, items.size() - 1)]


## The first item carrying `word`, starting at the current item and wrapping, so
## a target-card tap previews the nearest real sentence instead of jumping away.
func _matching_item_index(word: String) -> int:
	if items.is_empty():
		return -1
	for offset: int in items.size():
		var index: int = (item_index + offset) % items.size()
		if str(items[index].get("word", "")) == word:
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
	WordTrailAudio.stop()
	_correct_hold_pending = false
	_hold_token += 1
	for child: Node in get_children():
		if child == _presentation:
			continue
		remove_child(child)
		child.queue_free()
	_progress_label = null
	_progress_bar = null
	_board_prompt = null
	_sentence_caption = null
	_sentence_tokens = null
	_feedback_label = null
	_guidance_label = null
	_next_button = null
	_prev_button = null
	_listen_again_button = null
	_prev_chevron = null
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
	# Expand vertically so slack is absorbed by the board/row (footer pinned to
	# the viewport bottom) instead of leaving a gap or needing scroll.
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
	call_deferred("_sync_libuacan_backdrop")


# -----------------------------------------------------------------------------
# 3D cold-spring presentation (shared Libuacan3DPresentation; host wrappers only)
# -----------------------------------------------------------------------------

func _make_libuacan_presentation() -> void:
	_presentation = Libuacan3DPresentation.new()
	_presentation.name = "Libuacan3DBackdrop"
	add_child(_presentation)
	_presentation.build()


func _guide_should_show() -> bool:
	return not completed and not _compact() and not _portrait()


func _sync_libuacan_backdrop() -> void:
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

	var home: Button = _pill_button("LIBUACAN", false, Vector2(128.0, _lv(88.0, 64.0, 88.0)))
	home.name = "HomeButton"
	home.icon = ArtLibrary.UI_ICON_HOME
	home.add_theme_constant_override("icon_max_width", int(round(UIKit.px(19.0))))
	home.add_theme_constant_override("h_separation", int(round(UIKit.px(3.0))))
	home.add_theme_font_size_override("font_size", _fs(15, 12, 12))
	home.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	home.tooltip_text = "Back to the Libuacan activity selection"
	home.pressed.connect(_on_back_pressed)
	row.add_child(home)

	var title_stack: VBoxContainer = VBoxContainer.new()
	title_stack.name = "TitleStack"
	title_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_stack.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_stack.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	row.add_child(title_stack)

	# Session plaque sits in the header row itself (not stacked over the title):
	# stacking it expanded the header by ~26px and broke the 720p fit.
	if not _portrait() and not _compact() and _layout_size().x >= 900.0:
		var session: PanelContainer = PanelContainer.new()
		session.name = "SessionPlaque"
		session.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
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

	var base_title: String = "Find the Missing Word!" if phase == PHASE_RECOGNIZE else TITLE_TEXT
	var title_text: String = "%s · %s" % [SESSION_TEXT, base_title] if _compact() else base_title
	var title: Label = UIKit.body_medium_label(title_text, 17, true, false)
	title.name = "TitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", _fs(17, 13, 14))
	title.add_theme_color_override("font_color", Color(0.08, 0.42, 0.40))
	title.add_theme_constant_override("outline_size", 0)
	title_column.add_child(title)

	var progress: PanelContainer = PanelContainer.new()
	progress.name = "ProgressPlaque"
	progress.custom_minimum_size = Vector2(UIKit.px(196.0), 0.0)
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
	_progress_label.add_theme_font_size_override("font_size", _fs(24, 19, 21))
	_progress_label.add_theme_constant_override("outline_size", 0)
	progress_column.add_child(_progress_label)

	_progress_bar = ProgressBar.new()
	_progress_bar.name = "ProgressBar"
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = float(TOTAL_ITEMS)
	_progress_bar.value = 1.0
	_progress_bar.show_percentage = false
	_progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress_bar.custom_minimum_size = Vector2(UIKit.px(150.0), maxf(UIKit.px(14.0), 12.0))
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
	if phase == PHASE_RECOGNIZE:
		return "FIND %d / %d" % [clampi(recognition_index + 1, 1, total), total]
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
	row.add_child(_build_guide_flank())

	var main: VBoxContainer = VBoxContainer.new()
	main.name = "MainColumn"
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	main.add_child(_build_learning_board())
	main.add_child(_build_footer())
	row.add_child(main)
	_refresh_item()
	return row


## Transparent layout reserver for the guide: where the presentation viewport's
## Player3D rig stands. Hidden when compact or portrait.
func _build_guide_flank() -> Control:
	var holder: Control = Control.new()
	holder.name = "GuideFlank"
	holder.custom_minimum_size = Vector2(UIKit.px(120.0), 0.0)
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.visible = not _compact() and not _portrait()
	return holder


# -----------------------------------------------------------------------------
# Instructions panel (phase-specific, compact) + Challenge strip
# -----------------------------------------------------------------------------

func _build_instructions_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "InstructionsPanel"
	if _portrait():
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		panel.custom_minimum_size = Vector2(UIKit.px(_lv(260.0, 224.0, 260.0)), 0.0)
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

	var texts: Array[String] = RECOGNITION_INSTRUCTIONS if phase == PHASE_RECOGNIZE else INSTRUCTIONS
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
	for index: int in texts.size():
		rows.add_child(_instruction_row(index + 1, texts[index],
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

	var heading: Label = UIKit.display_label("Challenge:", 18, WQColors.WOOD_DARK)
	heading.name = "ChallengeLabel"
	heading.add_theme_font_size_override("font_size", _fs(18, 15, 16))
	heading.add_theme_constant_override("outline_size", 0)
	column.add_child(heading)

	var text: Label = UIKit.body_medium_label(CHALLENGE_TEXT, 17, true, true)
	text.name = "ChallengeText"
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_font_size_override("font_size", _fs(17, 14, 15))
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
	var side: float = maxf(UIKit.px(28.0), 24.0)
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

	var label: Label = UIKit.body_medium_label(text, 20, true, true)
	label.name = "InstructionText%d" % number
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", _fs(18, 16, 19))
	label.add_theme_color_override("font_color", WQColors.INK)
	label.add_theme_constant_override("outline_size", 0)
	row.add_child(label)
	return row


# -----------------------------------------------------------------------------
# Learning board: prompt, the five word cards, sentence and feedback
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
	var prompt_text: String = PROMPT_RECOGNIZE if phase == PHASE_RECOGNIZE else PROMPT_LEARN
	_board_prompt = UIKit.display_label(prompt_text, 23, WQColors.WOOD_DARK)
	_board_prompt.name = "BoardPrompt"
	_board_prompt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_board_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_board_prompt.add_theme_font_size_override("font_size", _fs(23, 18, 20))
	_board_prompt.add_theme_constant_override("outline_size", 0)
	prompt_plaque.add_child(_board_prompt)
	column.add_child(prompt_plaque)

	column.add_child(_build_cards_grid())
	column.add_child(_build_sentence_panel())
	return board


## The five vocabulary cards in the reference arrangement: three over two
## (the / and / was, then said / we). Each card is ONE button; the small speaker
## chip inside it is decoration only (mouse-ignore), visible in the learning
## round and gone in recognition.
func _build_cards_grid() -> Control:
	var grid: GridContainer = GridContainer.new()
	grid.name = "WordCardsGrid"
	grid.columns = 2 if (_portrait() or _layout_size().x < 760.0) else 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", int(round(UIKit.px(12.0))))
	grid.add_theme_constant_override("v_separation", int(round(UIKit.px(12.0))))

	_card_buttons.clear()
	_speaker_chips.clear()
	_heard_stars.clear()
	for word: String in TARGET_WORDS:
		grid.add_child(_build_card(word))
	return grid


func _build_card(word: String) -> Button:
	var button: Button = Button.new()
	button.name = "WordCard_%s" % word
	button.text = word
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(
		maxf(UIKit.px(168.0), 88.0),
		maxf(UIKit.px(_lv(120.0, 104.0, 124.0)), 88.0))
	button.add_theme_font_override("font", UIKit.font_display_face())
	button.add_theme_font_size_override("font_size", _fs(48, 36, 44))
	button.add_theme_color_override("font_color", WQColors.INK)
	button.add_theme_color_override("font_hover_color", WQColors.INK)
	button.add_theme_color_override("font_pressed_color", WQColors.INK)
	button.add_theme_color_override("font_focus_color", WQColors.INK)
	button.tooltip_text = "Hear the word '%s'" % word if phase == PHASE_LEARN else ""
	button.pressed.connect(_on_card_pressed.bind(word))

	# Small speaker chip drawn inside the card: visual cue only, never a
	# separate control (mouse-ignore children cannot steal the card tap).
	var chip: PanelContainer = PanelContainer.new()
	chip.name = "SpeakerChip_%s" % word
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
	chip.visible = phase == PHASE_LEARN
	button.add_child(chip)
	_speaker_chips[word] = chip

	var icon: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_ACTIVITY_SOUND,
		Vector2(UIKit.px(26.0), UIKit.px(26.0)))
	icon.name = "SpeakerIcon_%s" % word
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	icon.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chip.add_child(icon)

	# "I heard this word" star, shown once the word has been spoken this run.
	var heard: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_STAR,
		Vector2(UIKit.px(28.0), UIKit.px(28.0)))
	heard.name = "HeardStar_%s" % word
	heard.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heard.set_anchors_preset(Control.PRESET_TOP_LEFT)
	heard.offset_left = UIKit.px(8.0)
	heard.offset_top = UIKit.px(8.0)
	heard.offset_right = UIKit.px(36.0)
	heard.offset_bottom = UIKit.px(36.0)
	heard.visible = false
	button.add_child(heard)
	_heard_stars[word] = heard

	PressFeedback.attach(button, 18, false)
	_card_buttons[word] = button
	return button


func _build_sentence_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "SentencePanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(0.0, UIKit.px(104.0 if phase == PHASE_LEARN else 120.0))
	var sentence_box: StyleBoxFlat = _flat_box(Color(1.0, 0.98, 0.88), Color(0.08, 0.42, 0.40), 16)
	sentence_box.set_border_width_all(3)
	sentence_box.content_margin_left = UIKit.px(12.0)
	sentence_box.content_margin_right = UIKit.px(12.0)
	sentence_box.content_margin_top = UIKit.px(8.0)
	sentence_box.content_margin_bottom = UIKit.px(9.0)
	sentence_box.shadow_color = Color(0.10, 0.05, 0.02, 0.20)
	sentence_box.shadow_size = 4
	sentence_box.shadow_offset = Vector2(0.0, 3.0)
	panel.add_theme_stylebox_override("panel", sentence_box)

	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	panel.add_child(column)

	_sentence_caption = UIKit.display_label(CAPTION_LEARN, 24, Color(0.08, 0.42, 0.40))
	_sentence_caption.name = "SentenceCaption"
	_sentence_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sentence_caption.add_theme_font_size_override("font_size", _fs(24, 20, 22))
	_sentence_caption.add_theme_color_override("font_color", Color(0.08, 0.42, 0.40))
	_sentence_caption.add_theme_constant_override("outline_size", 0)
	_sentence_caption.visible = phase == PHASE_LEARN
	column.add_child(_sentence_caption)

	_sentence_tokens = HFlowContainer.new()
	_sentence_tokens.name = "SentenceTokens"
	_sentence_tokens.alignment = FlowContainer.ALIGNMENT_CENTER
	_sentence_tokens.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sentence_tokens.add_theme_constant_override("h_separation", int(round(UIKit.px(2.0))))
	_sentence_tokens.add_theme_constant_override("v_separation", int(round(UIKit.px(1.0))))
	column.add_child(_sentence_tokens)

	_feedback_label = UIKit.body_medium_label("", 23, true, true)
	_feedback_label.name = "RecognitionFeedback"
	_feedback_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_label.custom_minimum_size = Vector2(0.0, UIKit.px(34.0) if phase == PHASE_RECOGNIZE else 0.0)
	_feedback_label.add_theme_font_size_override("font_size", _fs(23, 18, 20))
	_feedback_label.add_theme_color_override("font_color", Color(0.08, 0.42, 0.40))
	_feedback_label.add_theme_constant_override("outline_size", 0)
	_feedback_label.visible = phase == PHASE_RECOGNIZE
	column.add_child(_feedback_label)
	return panel


# -----------------------------------------------------------------------------
# Footer
# -----------------------------------------------------------------------------

func _build_footer() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "Footer"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))

	_prev_button = _pill_button("PREVIOUS", false, Vector2(168.0, 88.0))
	_prev_button.name = "PreviousButton"
	_prev_button.custom_minimum_size.y = 88.0
	_prev_button.add_theme_font_size_override("font_size", _fs(19, 15, 16))
	_pad_nav_button(_prev_button, false)
	_prev_chevron = _add_nav_chevron(_prev_button, false, WQColors.INK)
	_prev_button.pressed.connect(_on_previous_pressed)
	_prev_button.visible = phase == PHASE_LEARN and item_index > 0
	row.add_child(_prev_button)

	var guidance_text: String = GUIDANCE_RECOGNIZE if phase == PHASE_RECOGNIZE else GUIDANCE_LEARN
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

	_guidance_label = UIKit.body_medium_label(guidance_text, 21, true, true)
	_guidance_label.name = "FooterGuidance"
	_guidance_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_guidance_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_guidance_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_guidance_label.add_theme_font_size_override("font_size", _fs(21, 17, 19))
	_guidance_label.add_theme_color_override("font_color", WQColors.INK)
	_guidance_label.add_theme_constant_override("outline_size", 0)
	plaque.add_child(_guidance_label)

	_listen_again_button = _pill_button("HEAR THE WORDS AGAIN", false, Vector2(190.0, 88.0))
	_listen_again_button.name = "ListenAgainButton"
	_listen_again_button.custom_minimum_size.y = 88.0
	_listen_again_button.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	_listen_again_button.tooltip_text = "Go back, hear the words, then come back to finding"
	_listen_again_button.pressed.connect(_on_listen_again_pressed)
	_listen_again_button.visible = phase == PHASE_RECOGNIZE
	row.add_child(_listen_again_button)

	_next_button = _pill_button("NEXT", true, Vector2(208.0, 88.0))
	_next_button.name = "NextButton"
	_next_button.custom_minimum_size.y = 88.0
	_next_button.add_theme_font_size_override("font_size", _fs(25, 19, 21))
	_pad_nav_button(_next_button, true)
	_next_chevron = _add_nav_chevron(_next_button, true, Color(1.0, 0.98, 0.92))
	_next_button.pressed.connect(_on_next_pressed)
	_next_button.visible = phase == PHASE_LEARN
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
	if phase == PHASE_RECOGNIZE:
		_refresh_recognition_item()
		return
	var item: Dictionary = _display_item()
	if item.is_empty():
		return
	var word: String = str(item.get("word", ""))
	_refresh_cards(word, "", "")
	_refresh_sentence(item, false)
	_refresh_progress()
	if _prev_button != null and is_instance_valid(_prev_button):
		_prev_button.visible = item_index > 0
		_prev_button.disabled = item_index <= 0
		if _prev_chevron != null and is_instance_valid(_prev_chevron):
			_prev_chevron.modulate = Color(1.0, 1.0, 1.0, 0.40) if _prev_button.disabled else Color.WHITE
	if _next_button != null and is_instance_valid(_next_button):
		_next_button.text = "FIND THE WORDS" if item_index >= items.size() - 1 else "NEXT"
	if _guidance_label != null and is_instance_valid(_guidance_label):
		if item_index >= items.size() - 1:
			_guidance_label.text = "Press FIND THE WORDS when you are ready."
		else:
			_guidance_label.text = GUIDANCE_LEARN
	if _feedback_label != null and is_instance_valid(_feedback_label):
		_feedback_label.visible = audio_unavailable
		_feedback_label.text = FEEDBACK_UNAVAILABLE if audio_unavailable else ""
		_feedback_label.add_theme_color_override("font_color", WQColors.INK)


func _refresh_recognition_item() -> void:
	var item: Dictionary = _recognition_item()
	if item.is_empty():
		return
	var correct_word: String = current_target_word() if _correct_hold_pending else ""
	_refresh_cards("", _wrong_word, correct_word)
	_refresh_sentence(item, true)
	_refresh_progress()
	if _feedback_label != null and is_instance_valid(_feedback_label):
		_feedback_label.visible = true
		if _correct_hold_pending or feedback_kind == "correct":
			_feedback_label.text = FEEDBACK_CORRECT
			_feedback_label.add_theme_color_override("font_color", Color(0.08, 0.42, 0.40))
		elif feedback_kind == "wrong":
			_feedback_label.text = FEEDBACK_WRONG
			_feedback_label.add_theme_color_override("font_color", Color(0.72, 0.14, 0.14))
		else:
			_feedback_label.text = ""


## Restyles all five cards and their decorations. Learning: the display word
## gets the gold selected glow. Recognition: no card is ever marked selected
## (that would leak the answer) except during the correct-answer hold, where
## the just-tapped card turns green; a wrong tap gets the red edge.
func _refresh_cards(selected_word: String, wrong_word: String, correct_word: String) -> void:
	for word: String in TARGET_WORDS:
		var button: Button = _card_buttons.get(word) as Button
		if button == null or not is_instance_valid(button):
			continue
		var kind: String = "normal"
		if phase == PHASE_LEARN and word == selected_word:
			kind = "selected"
		elif phase == PHASE_RECOGNIZE and not correct_word.is_empty() and word == correct_word:
			kind = "correct"
		elif phase == PHASE_RECOGNIZE and not wrong_word.is_empty() and word == wrong_word:
			kind = "wrong"
		button.add_theme_stylebox_override("normal", _card_box(word, kind, "normal"))
		button.add_theme_stylebox_override("hover", _card_box(word, kind, "hover"))
		button.add_theme_stylebox_override("pressed", _card_box(word, kind, "pressed"))
		button.add_theme_stylebox_override("hover_pressed", _card_box(word, kind, "pressed"))
		button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		button.tooltip_text = "Hear the word '%s'" % word if phase == PHASE_LEARN else ""
		var chip: Control = _speaker_chips.get(word) as Control
		if chip != null and is_instance_valid(chip):
			chip.visible = phase == PHASE_LEARN
		var heard: Control = _heard_stars.get(word) as Control
		if heard != null and is_instance_valid(heard):
			heard.visible = phase == PHASE_LEARN and bool(heard_words.get(word, false))


func _card_box(word: String, kind: String, state: String) -> StyleBoxFlat:
	var fill: Color = _word_color(word)
	var face: Color = fill.lightened(0.22)
	var edge: Color = fill.darkened(0.34)
	if state == "hover":
		face = fill.lightened(0.30)
	elif state == "pressed":
		face = fill.darkened(0.06)
	if kind == "wrong":
		edge = Color(0.72, 0.14, 0.14)
		face = fill.lightened(0.45)
	elif kind == "correct":
		edge = Color(0.16, 0.48, 0.22)
		face = Color(0.82, 0.96, 0.84)
	elif kind == "selected":
		edge = Color(0.30, 0.18, 0.07)
	var box: StyleBoxFlat = _flat_box(face, edge, 18)
	box.set_border_width_all(5 if kind != "normal" else 4)
	box.content_margin_left = UIKit.px(8.0)
	box.content_margin_right = UIKit.px(8.0)
	box.content_margin_top = UIKit.px(4.0)
	box.content_margin_bottom = UIKit.px(6.0)
	if kind == "selected":
		box.shadow_color = Color(1.0, 0.84, 0.30, 0.75)
		box.shadow_size = 7
		box.shadow_offset = Vector2(0.0, 3.0)
	elif kind == "correct":
		box.shadow_color = Color(0.30, 0.70, 0.35, 0.65)
		box.shadow_size = 7
		box.shadow_offset = Vector2(0.0, 3.0)
	else:
		box.shadow_color = Color(0.10, 0.05, 0.02, 0.22)
		box.shadow_size = 4
		box.shadow_offset = Vector2(0.0, 3.0)
	return box


## Paints the sentence token by token. Learning: every occurrence of the
## target word is boxed in that word's card colour. Recognition: EVERY
## occurrence is a plain black blank line (_____); a wrong tap leaves the
## blank unchanged, and the correct hold fills blanks with the real words
## (green) for a moment before advancing.
func _refresh_sentence(item: Dictionary, blank_target: bool) -> void:
	if _sentence_tokens == null or not is_instance_valid(_sentence_tokens):
		return
	for child: Node in _sentence_tokens.get_children():
		_sentence_tokens.remove_child(child)
		child.queue_free()
	var target: String = str(item.get("word", "")).to_lower()
	var sentence: String = str(item.get("sentence", ""))
	var pieces: PackedStringArray = sentence.split(" ", false)
	var filled_correct: bool = blank_target and _correct_hold_pending \
		and _correct_hold_index == recognition_index
	for piece_index: int in pieces.size():
		var token: String = pieces[piece_index]
		var is_target: bool = _core_word(token) == target
		var suffix: String = "" if piece_index == pieces.size() - 1 else " "
		var label: Label = Label.new()
		label.name = "Token%d" % piece_index
		label.add_theme_font_override("font", UIKit.font_body_medium())
		label.add_theme_font_size_override("font_size", _fs(38, 30, 32))
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if blank_target and is_target:
			label.name = "BlankToken%d" % piece_index
			if filled_correct:
				label.custom_minimum_size = Vector2(UIKit.px(108.0), UIKit.px(56.0))
				label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				label.add_theme_font_size_override("font_size", _fs(38, 32, 34))
				label.text = token + suffix
				label.add_theme_color_override("font_color", Color(0.08, 0.34, 0.16))
				_apply_token_box(label, Color(0.82, 0.96, 0.84), Color(0.16, 0.48, 0.22), 10, 3)
			else:
				# Plain workbook blank: black underscores only — no box, no
				# background, no minimum size, same font as the sentence.
				label.text = "_____" + suffix
				label.add_theme_color_override("font_color", Color(0.05, 0.04, 0.03))
		elif is_target and not blank_target:
			label.text = token + suffix
			label.name = "TargetToken%d" % piece_index
			label.add_theme_color_override("font_color", WQColors.INK)
			_apply_token_box(label, _word_color(target).lightened(0.35),
				_word_color(target).darkened(0.38), 9, 3)
		else:
			label.text = token + suffix
			label.add_theme_color_override("font_color", WQColors.INK)
		_sentence_tokens.add_child(label)


func _apply_token_box(label: Label, fill: Color, edge: Color, radius: int, border: int) -> void:
	var box: StyleBoxFlat = _flat_box(fill, edge, radius)
	box.set_border_width_all(border)
	box.content_margin_left = UIKit.px(8.0)
	box.content_margin_right = UIKit.px(8.0)
	box.content_margin_top = UIKit.px(3.0)
	box.content_margin_bottom = UIKit.px(3.0)
	label.add_theme_stylebox_override("normal", box)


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


func _refresh_progress() -> void:
	if _progress_label != null and is_instance_valid(_progress_label):
		_progress_label.text = _progress_text()
	if _progress_bar != null and is_instance_valid(_progress_bar):
		var current: int = TOTAL_ITEMS if completed else \
			(recognition_index + 1 if phase == PHASE_RECOGNIZE else item_index + 1)
		_progress_bar.value = float(clampi(current, 0, TOTAL_ITEMS))


# -----------------------------------------------------------------------------
# Voice: ONE consistent female speaker (Zira recordings, female TTS fallback)
# -----------------------------------------------------------------------------

## Speaks one word with the activity's single female voice. Recordings in the
## simulate bank (Microsoft Zira, generated by
## scripts/tools/generate_simulate_word_clips.ps1) always win; the only
## fallback is explicitly female-selected device TTS, which fails closed.
## The Joanna MP3 bank and the arbitrary default voice are never used here.
## Learning phase only — recognition can never reach this function.
func _speak_word_female(word: String) -> bool:
	WordTrailAudio.stop()
	if Session1Audio.has_simulate_word(word):
		var stream: AudioStream = Session1Audio.simulate_word_stream(word)
		return stream != null and AudioManager.play_voice(stream)
	return WordTrailAudio.speak_female_word(word)


func _speak_word(word: String) -> void:
	if word.is_empty() or phase != PHASE_LEARN:
		return
	last_audio_request = word
	last_audio_ok = _speak_word_female(word)
	if last_audio_ok:
		heard_words[word] = true
		audio_unavailable = false
	else:
		audio_unavailable = true


# -----------------------------------------------------------------------------
# Interaction: learning round
# -----------------------------------------------------------------------------

## The one and only card tap. Learning round: hear the tapped word (female
## voice), preview one of its sentences, mark the card heard. Never advances
## the item counter and never navigates. Recognition round: answer the blank.
func _on_card_pressed(word: String) -> void:
	if phase == PHASE_RECOGNIZE:
		_answer_recognition(word)
		return
	word_card_press_count += 1
	last_tapped = word
	var match_index: int = _matching_item_index(word)
	if match_index >= 0:
		preview_index = match_index
	_speak_word(word)
	_refresh_item()


func _on_next_pressed() -> void:
	if phase != PHASE_LEARN:
		return
	next_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	preview_index = -1
	audio_unavailable = false
	if item_index >= items.size() - 1:
		_enter_recognition()
		return
	item_index += 1
	last_audio_request = ""
	_refresh_item()


func _on_previous_pressed() -> void:
	if phase != PHASE_LEARN:
		return
	previous_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	preview_index = -1
	audio_unavailable = false
	item_index = maxi(0, item_index - 1)
	last_audio_request = ""
	_refresh_item()


# -----------------------------------------------------------------------------
# Interaction: recognition round (audio-free)
# -----------------------------------------------------------------------------

## Records the finished learning round through the canonical word-trail record
## (once), then rebuilds the screen in its audio-free recognition form.
func _enter_recognition() -> void:
	phase = PHASE_RECOGNIZE
	recognition_index = 0
	recognition_correct = 0
	recognition_mistakes = 0
	_wrong_word = ""
	feedback_kind = ""
	last_answer_word = ""
	last_answer_correct = true
	last_audio_request = ""
	audio_unavailable = false
	_correct_hold_pending = false
	_hold_token += 1
	if not completion_recorded:
		completion_recorded = true
		GameState.record_word_trail_step(LOCATION_ID, STEP_ID, items.size(), items.size(), [])
	_rebuild()


## AUDIO ASSISTANCE ONLY (Phase 3): plays the current recognition question's
## target word in the Zira voice and changes NOTHING else — no navigation, no
## phase/index/feedback/counter changes, blank untouched, nothing selected.
## The learner still chooses the answer manually. Repeatable; a no-op during
## the correct-answer hold. (The previous navigate-to-learning-item design
## revealed the filled sentence + selected card, which read as the answer
## being given away; in-place audio cannot leak the answer.)
func _on_listen_again_pressed() -> void:
	if phase != PHASE_RECOGNIZE or _correct_hold_pending:
		return
	listen_again_press_count += 1
	var target: String = current_target_word()
	last_audio_request = target
	last_audio_ok = _speak_word_female(target)


## A card tap in the recognition round is an answer, never a pronunciation:
## no audio path exists here. Wrong: the tapped word appears inside the blank
## (red) with retry feedback and the item stays. Correct: the blank fills
## green with the real word, praise shows for a moment, then the round
## advances on its own — no extra tap.
func _answer_recognition(word: String) -> void:
	if _correct_hold_pending:
		return
	recognition_press_count += 1
	last_tapped = word
	last_answer_word = word
	var target: String = current_target_word()
	if word.strip_edges().to_lower() == target:
		last_answer_correct = true
		feedback_kind = "correct"
		_wrong_word = ""
		recognition_correct += 1
		_correct_hold_pending = true
		_correct_hold_index = recognition_index
		_hold_token += 1
		var token: int = _hold_token
		var hold_index: int = recognition_index
		_refresh_item()
		get_tree().create_timer(correct_hold_seconds).timeout.connect(
			_on_correct_hold_finished.bind(token, hold_index))
	else:
		last_answer_correct = false
		feedback_kind = "wrong"
		_wrong_word = word
		recognition_mistakes += 1
		_refresh_item()


func _on_correct_hold_finished(token: int, hold_index: int) -> void:
	if token != _hold_token or not _correct_hold_pending:
		return
	if phase != PHASE_RECOGNIZE or recognition_index != hold_index:
		return
	_correct_hold_pending = false
	if hold_index >= items.size() - 1:
		_finish_mission()
		return
	recognition_index += 1
	# The next blank starts clean: no stale praise or answer diagnostics.
	feedback_kind = ""
	_wrong_word = ""
	last_answer_word = ""
	last_answer_correct = true
	_refresh_item()


# -----------------------------------------------------------------------------
# Completion
# -----------------------------------------------------------------------------

## Records the finished LEARN step. The learning round already recorded it on
## entering recognition; this keeps the once-guard airtight if the flows ever
## change, and plays the completion jingle for the recognition finish.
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
	panel.custom_minimum_size = Vector2(UIKit.px(560.0), 0.0)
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

	var title: Label = UIKit.display_label("Great Job, Cold Spring Reader!", 38, Color(0.08, 0.42, 0.40))
	title.name = "CompletionTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", _fs(38, 27, 30))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)

	var subtitle: Label = UIKit.body_medium_label(
		"You can read all five words!", 20, true, true)
	subtitle.name = "CompletionSubtitle"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_font_size_override("font_size", _fs(20, 15, 17))
	subtitle.add_theme_color_override("font_color", WQColors.INK_SOFT)
	subtitle.add_theme_constant_override("outline_size", 0)
	column.add_child(subtitle)

	var score: Label = UIKit.display_label("20 / 20 ITEMS", 24, WQColors.WOOD_DARK)
	score.name = "CompletionScore"
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score.add_theme_font_size_override("font_size", _fs(24, 18, 20))
	score.add_theme_constant_override("outline_size", 0)
	column.add_child(score)

	var words: HBoxContainer = HBoxContainer.new()
	words.name = "CompletionWords"
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	column.add_child(words)
	for word: String in TARGET_WORDS:
		var chip: PanelContainer = PanelContainer.new()
		chip.name = "CompletionChip_%s" % word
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
		words.add_child(chip)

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

	var back: Button = _pill_button("BACK TO LIBUACAN", false, Vector2(232.0, 88.0))
	back.name = "BackToLibuacanButton"
	back.add_theme_font_size_override("font_size", _fs(17, 14, 15))
	back.pressed.connect(_on_back_pressed)
	buttons.add_child(back)
	return centre


func _on_practice_again_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	item_index = 0
	preview_index = -1
	phase = PHASE_LEARN
	recognition_index = 0
	recognition_correct = 0
	recognition_mistakes = 0
	_wrong_word = ""
	feedback_kind = ""
	last_answer_word = ""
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
		"The Cold Spring word cards could not be read. Please go back and try again.", 16, true, true)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	body.add_theme_color_override("font_color", WQColors.INK_SOFT)
	body.add_theme_constant_override("outline_size", 0)
	column.add_child(body)

	var back: Button = _pill_button("BACK TO LIBUACAN", true, Vector2(232.0, 88.0))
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
			centre + Vector2(-direction * reach * 0.6, reach),
		])
		draw_polyline(points, colour, maxf(2.0, h * 0.045), true)
