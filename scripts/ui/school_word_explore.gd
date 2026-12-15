class_name SchoolWordExplore
extends Control
## SESSION 8 / MAGLAMBING INTEGRATED SCHOOL / Activity 2 - EXPLORE:
## Maglambing Word Quest Final Challenge — Find the Word.
##
## The final destination's word-recognition screen, opened from the School
## hub's EXPLORE card and hosted over the live 3D village by ActivityOverlay3D.
## The app speaks one target word (Zira female recording, autoplayed once per
## question, replayable via the big speaker button); the learner taps which
## of three printed word cards (A/B/C) matches. Wrong taps lock only that
## card, never reveal the answer, and allow retry (with manual replay). Correct
## taps turn green with praise, hold a moment, then auto-advance. Scoring is
## FIRST-ATTEMPT (generic/Farm precedent): `score` counts only items answered
## correctly before any wrong tap; progress counter = question position.
##
## Question set: Day 8 JSON step2 defines exactly ten listen_choice items
## (one per review word, `source_described_incomplete`, distractors pending
## teacher approval). The activity's 20-question sequence is built
## deterministically from those ten in code — pass 1 reuses each authored
## choice set with the answer re-slotted on an A/B/C rotation, pass 2 repeats
## each target with cyclic-successor distractors — giving balanced A7/B7/C6
## answer positions, no duplicates, and no vocabulary beyond the ten approved
## words. The generic entry_view step2 renderer remains untouched and
## reachable for existing harnesses.
##
## After the main 20, words missed on first attempt get ONE practice pass
## (same choice set, answer rotated one slot). The step record is written
## once when the main pass completes:
##   record_word_trail_step("school", "step2", first_attempt_correct, 20, missed)
## Practice never re-records. `record_attempt()` is never called: the final
## badge / journey completion belongs to step4 PLAY, exactly as elsewhere.
##
## Voice: ONE consistent Zira female speaker for all ten words (simulate bank
## first, explicit female TTS fallback, fail-closed honest message). The
## target word is never printed anywhere on screen and audio status text
## never names it, so the answer cannot leak except through listening.
##
## Behind the interface runs the shared School3DPresentation (built once,
## preserved across rebuilds): the real production campus, the learner's
## Player3D guide in the GuideFlank reserve, and three idle classmates.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")
const WQStyles = preload("res://scripts/ui/word_quest_styles.gd")
const WQColors = preload("res://resources/ui/theme/WordQuestColors.gd")
const WordTrailAudio = preload("res://scripts/ui/word_trail_audio.gd")
const Session1Audio = preload("res://scripts/ui/session1_audio.gd")
const WORD_TRAIL_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"
const GUIDE_GIRL: Texture2D = preload("res://assets/art/word_corner/guide_girl.svg")

const LOCATION_ID: String = "school"
const STEP_ID: String = "step2"
const SESSION_TEXT: String = "SESSION 8: MAGLAMBING INTEGRATED SCHOOL"
const STEP_TEXT: String = "STEP 2 – EXPLORE"
const TITLE_TEXT: String = "FINAL CHALLENGE: FIND THE WORD"
const TITLE_PRACTICE_TEXT: String = "PRACTICE: FIND THE WORD"
const TOTAL_QUESTIONS: int = 20

const PHASE_MAIN: String = "main"
const PHASE_PRACTICE: String = "practice"

## The ten review words in Day 8 data order (display case preserved: "I").
const TARGET_WORDS: Array[String] = ["I", "a", "the", "we", "can", "help", "said", "they", "is", "it"]

## One identity colour per word (keyed by lowercase word), for chips only.
const WORD_COLORS: Dictionary = {
	"i": Color(1.0, 0.72, 0.78), "a": Color(0.62, 0.85, 1.0),
	"the": Color(1.0, 0.93, 0.55), "we": Color(0.72, 0.95, 0.62),
	"can": Color(0.84, 0.78, 1.0), "help": Color(1.0, 0.80, 0.62),
	"said": Color(0.58, 0.90, 0.72), "they": Color(1.0, 0.66, 0.78),
	"is": Color(0.55, 0.82, 1.0), "it": Color(1.0, 0.90, 0.48),
}

## Fixed slot colours (position A/B/C, NEVER tied to the word — no colour cue).
const SLOT_COLORS: Array[Color] = [
	Color(1.0, 0.72, 0.78),
	Color(0.62, 0.85, 1.0),
	Color(0.72, 0.95, 0.62),
]
## Fixed-by-slot decorative portraits (same image per slot on every question,
## so pictures carry zero information about the answer).
const SLOT_LETTERS: Array[String] = ["A", "B", "C"]

## Phase 5 short copy: each message has ONE home on screen (left panel =
## sequence, audio panel = hear/replay, feedback label = verdict, footer =
## encouragement). No instruction is repeated.
const INSTRUCTIONS: Array[String] = [
	"Hear the word.",
	"Choose A, B, or C.",
	"Read your answer aloud.",
	"Try again if needed!",
]

const CHALLENGE_TEXT: String = \
	"Can you match all the words? Keep trying and finish the Word Quest!"
const CHALLENGE_PRACTICE_TEXT: String = \
	"Practice the words you missed. You can do it!"

const PROMPT_MAIN: String = "HEAR THE WORD!"
const PROMPT_PRACTICE: String = "PRACTICE TIME!"
const FOOTER_NEUTRAL: String = "You can do it!"
const FOOTER_WRONG: String = "Good try!"
const FOOTER_CORRECT: String = "You did it!"
const FEEDBACK_CORRECT: String = "Great job!"
const FEEDBACK_WRONG: String = "Try again! Listen carefully."
const AUDIO_UNAVAILABLE: String = "No voice right now. Ask a grown-up to read it!"
const AUDIO_READY: String = "Tap the speaker to listen again."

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

## The 10 authored step2 items from JSON (spoken/choices/answer, verbatim sets).
var base_items: Array[Dictionary] = []
## The deterministic 20-question sequence built from base_items in _load_questions.
var questions: Array[Dictionary] = []
var phase: String = PHASE_MAIN
var item_index: int = 0
var answered: bool = false
var completed: bool = false
var completion_recorded: bool = false
var score: int = 0
var completed_count: int = 0
var missed: Array[String] = []
var missed_source: Dictionary = {}
var wrong_choices: Array[int] = []
var practice_queue: Array[Dictionary] = []
var practice_index: int = 0
var practice_completed: int = 0
var practice_first_try: int = 0
var last_audio_request: String = ""
var last_audio_ok: bool = false
var last_answer_word: String = ""
var last_answer_correct: bool = true
var feedback_kind: String = ""
var audio_unavailable: bool = false
var speaker_press_count: int = 0
var choice_press_count: int = 0
var auto_speak_count: int = 0
var home_press_count: int = 0
var layout_metrics: Dictionary = {}

var _tried: bool = false
var _practice_tried: bool = false
var _correct_hold_pending: bool = false
var _hold_token: int = 0
var _hold_phase: String = ""
var _hold_index: int = -1
var _spoken_for_key: String = ""

var _progress_label: Label = null
var _score_label: Label = null
var _progress_bar: ProgressBar = null
var _prompt_label: Label = null
var _audio_status: Label = null
var _speaker_button: Button = null
var _feedback_label: Label = null
var _guidance_label: Label = null
var _back_button: Button = null
var _choice_buttons: Array[Button] = []
## Per-slot verdict discs (Phase 5): {"disc": PanelContainer, "check": Label,
## "retry": RetryArrow} aligned with _choice_buttons; toggled in
## _refresh_choices so the verdict symbol sits on the tapped card itself.
var _verdict_badges: Array[Dictionary] = []
var _speaker_tween: Tween = null
## Persistent 3D presentation backdrop (shared School3DPresentation component,
## built once in _ready, never freed by _clear).
var _presentation: School3DPresentation = null
## Persistent student vignettes (parked under the holder across rebuilds).
var _vignette_holder: Control = null
var _vignettes: Array[StudentVignette] = []


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	_load_questions()
	_make_school_presentation()
	_make_student_vignettes()
	_rebuild()
	if not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)


func _exit_tree() -> void:
	_hold_token += 1
	WordTrailAudio.stop()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_hold_token += 1
		_correct_hold_pending = false
		WordTrailAudio.stop()


func _on_viewport_resized() -> void:
	_rebuild()


func is_practice_phase() -> bool:
	return phase == PHASE_PRACTICE


## The current question dict ({target, choices, answer_index}), main or practice.
func current_question() -> Dictionary:
	if phase == PHASE_PRACTICE:
		if practice_index >= 0 and practice_index < practice_queue.size():
			return practice_queue[practice_index]
		return {}
	if item_index >= 0 and item_index < questions.size():
		return questions[item_index]
	return {}


func current_target_word() -> String:
	return str(current_question().get("target", ""))


# -----------------------------------------------------------------------------
# Data: authoritative 10 -> deterministic 20
# -----------------------------------------------------------------------------

## Loads the ten authored step2 listen_choice items from JSON and builds the
## deterministic 20-question sequence:
##  - pass 1 (items 1-10): verbatim authored choice SETS, answer re-slotted on
##    a fixed A/B/C rotation (the authored order puts every answer at A);
##  - pass 2 (items 11-20): same targets in the same order again, distractors
##    = the two cyclic successors in the ten-word list, rotation continues.
## Resulting answer positions: A7 B7 C6, no duplicate items, every choice a
## review word. Anything other than exactly ten valid authored items shows
## the honest missing-content panel instead of inventing a sequence.
func _load_questions() -> void:
	base_items = _load_base_items()
	questions = _build_questions(base_items)


func _load_base_items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not WordTrailContent.has_content(LOCATION_ID):
		return out
	var content: WordTrailContent = WordTrailContent.load_content(LOCATION_ID)
	if content == null or not content.loaded:
		return out
	for item: Dictionary in content.flat_items(STEP_ID):
		if str(item.get("kind", "")) != "listen_choice":
			continue
		var spoken: String = str(item.get("spoken", "")).strip_edges()
		var answer: String = str(item.get("answer", "")).strip_edges()
		var raw_choices: Array = item.get("choices", []) as Array
		var choices: Array[String] = []
		for choice: Variant in raw_choices:
			choices.append(str(choice).strip_edges())
		if spoken.is_empty() or choices.size() != 3 or answer.is_empty():
			continue
		if _key(answer) != _key(spoken) or not _choices_contain(choices, answer):
			continue
		out.append({"spoken": spoken, "choices": choices, "answer": answer})
	if out.size() != 10:
		push_error("[SchoolWordExplore] School EXPLORE expected 10 authored items, got %d." % out.size())
		return []
	return out


func _build_questions(base: Array[Dictionary]) -> Array[Dictionary]:
	var built: Array[Dictionary] = []
	if base.size() != 10:
		return built
	# Pass 1: authored sets, answer rotated through A/B/C by global index.
	for index: int in base.size():
		var item: Dictionary = base[index]
		var target: String = str(item.get("spoken", ""))
		var authored: Array = item.get("choices", []) as Array
		var distractors: Array[String] = []
		for choice: Variant in authored:
			if _key(str(choice)) != _key(target):
				distractors.append(str(choice))
		built.append(_make_question(target, distractors, index % 3))
	# Pass 2: cyclic successors as distractors, rotation continues.
	for k: int in base.size():
		var global_index: int = 10 + k
		var target: String = TARGET_WORDS[k]
		var distractors: Array[String] = [
			TARGET_WORDS[(k + 1) % TARGET_WORDS.size()],
			TARGET_WORDS[(k + 2) % TARGET_WORDS.size()],
		]
		built.append(_make_question(target, distractors, global_index % 3))
	return built


## Places `target` at `slot` (0=A,1=B,2=C); distractors fill the remaining
## slots in their given relative order.
func _make_question(target: String, distractors: Array[String], slot: int) -> Dictionary:
	var choices: Array[String] = ["", "", ""]
	choices[slot] = target
	var next_distractor: int = 0
	for position: int in 3:
		if position == slot:
			continue
		choices[position] = distractors[next_distractor]
		next_distractor += 1
	return {"target": target, "choices": choices, "answer_index": slot}


func _choices_contain(choices: Array[String], word: String) -> bool:
	for choice: String in choices:
		if _key(choice) == _key(word):
			return true
	return false


func _key(word: String) -> String:
	return word.strip_edges().to_lower()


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
	# NOTE: _hold_token deliberately NOT bumped here — a resize rebuild during
	# the correct-answer hold must still let the pending advance fire.
	# Park student vignettes before freeing cards, or they would die with them.
	for vignette: StudentVignette in _vignettes:
		if vignette.get_parent() != null and vignette.get_parent() != _vignette_holder:
			vignette.get_parent().remove_child(vignette)
			_vignette_holder.add_child(vignette)
		vignette.visible = false
	for child: Node in get_children():
		if child == _presentation or child == _vignette_holder:
			continue
		remove_child(child)
		child.queue_free()
	_progress_label = null
	_score_label = null
	_progress_bar = null
	_prompt_label = null
	_audio_status = null
	_speaker_button = null
	_feedback_label = null
	_guidance_label = null
	_back_button = null
	_choice_buttons.clear()
	_verdict_badges.clear()
	_speaker_tween = null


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
	column.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	scroll.add_child(column)

	column.add_child(_build_header())
	if questions.is_empty():
		column.add_child(_build_missing())
	elif completed:
		column.add_child(_build_completion())
	else:
		column.add_child(_build_body())
	call_deferred("_capture_layout_metrics")
	call_deferred("_sync_school_backdrop")
	call_deferred("_speak_target_if_needed")


# -----------------------------------------------------------------------------
# 3D school presentation (shared School3DPresentation; host wrappers only)
# -----------------------------------------------------------------------------

func _make_school_presentation() -> void:
	_presentation = School3DPresentation.new()
	_presentation.name = "School3DBackdrop"
	# EXPLORE opts into the larger, closer guide framing (Activity 1 keeps
	# the shared component defaults).
	_presentation.guide_z = -128.0
	_presentation.guide_y = 0.07
	_presentation.guide_scale_factor = 1.22
	_presentation.guide_rot_y = 0.55
	add_child(_presentation)
	_presentation.build()


## Builds the three persistent student vignettes once (after the school
## presentation, so the Player3D animation cache is warm). They live under a
## mouse-ignore holder and are re-parented into choice cards per rebuild —
## rigs/worlds are never rebuilt per question.
func _make_student_vignettes() -> void:
	_vignette_holder = Control.new()
	_vignette_holder.name = "StudentVignetteHolder"
	_vignette_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_vignette_holder)
	for slot: int in 3:
		var vignette: StudentVignette = StudentVignette.new()
		vignette.name = "StudentVignette_%s" % SLOT_LETTERS[slot]
		_vignette_holder.add_child(vignette)
		vignette.build(slot)
		vignette.visible = false
		_vignettes.append(vignette)


## (Illustrations are word-keyed per card — see StudentVignette.apply_word.)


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
	wood.content_margin_top = UIKit.px(5.0)
	wood.content_margin_bottom = UIKit.px(5.0)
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

	if not _portrait() and not _compact() and _layout_size().x >= 900.0:
		var session: PanelContainer = PanelContainer.new()
		session.name = "SessionPlaque"
		session.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		session.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		session.add_theme_stylebox_override("panel", _plaque_box(
			Color(1.0, 0.84, 0.36), Color(0.62, 0.40, 0.10), 12))
		var session_label: Label = UIKit.display_label(SESSION_TEXT, 12, WQColors.WOOD_DARK)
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

	var title: Label = UIKit.body_medium_label(
		TITLE_PRACTICE_TEXT if phase == PHASE_PRACTICE else TITLE_TEXT, 16, true, false)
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
	progress_column.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	progress_row.add_child(progress_column)

	_progress_label = UIKit.display_label(_progress_text(), 22, WQColors.WOOD_DARK)
	_progress_label.name = "ProgressLabel"
	_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_progress_label.add_theme_font_size_override("font_size", _fs(22, 18, 20))
	_progress_label.add_theme_constant_override("outline_size", 0)
	progress_column.add_child(_progress_label)

	_score_label = UIKit.body_medium_label(_score_text(), 13, true, false)
	_score_label.name = "ScoreLabel"
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_score_label.add_theme_font_size_override("font_size", _fs(13, 11, 12))
	_score_label.add_theme_color_override("font_color", Color(0.08, 0.42, 0.40))
	_score_label.add_theme_constant_override("outline_size", 0)
	progress_column.add_child(_score_label)

	_progress_bar = ProgressBar.new()
	_progress_bar.name = "ProgressBar"
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = float(TOTAL_QUESTIONS)
	_progress_bar.value = 1.0
	_progress_bar.show_percentage = false
	_progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress_bar.custom_minimum_size = Vector2(UIKit.px(132.0), maxf(UIKit.px(12.0), 10.0))
	var bar_track: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.94), Color(0.82, 0.56, 0.12), 7)
	bar_track.set_border_width_all(2)
	_progress_bar.add_theme_stylebox_override("background", bar_track)
	_progress_bar.add_theme_stylebox_override("fill",
		_flat_box(Color(0.25, 0.62, 0.30), Color(0.16, 0.45, 0.20), 7))
	progress_column.add_child(_progress_bar)
	row.add_child(progress)
	return board


func _progress_text() -> String:
	if questions.is_empty():
		return "0 / %d" % TOTAL_QUESTIONS
	if completed:
		return "%d / %d" % [TOTAL_QUESTIONS, TOTAL_QUESTIONS]
	if phase == PHASE_PRACTICE:
		return "PRACTICE %d / %d" % [clampi(practice_index + 1, 1, maxi(practice_queue.size(), 1)), maxi(practice_queue.size(), 1)]
	return "%d / %d" % [clampi(item_index + 1, 1, TOTAL_QUESTIONS), TOTAL_QUESTIONS]


func _score_text() -> String:
	return "Score: %d" % score


# -----------------------------------------------------------------------------
# Body
# -----------------------------------------------------------------------------

func _build_body() -> Control:
	var row: BoxContainer = VBoxContainer.new() if _portrait() else HBoxContainer.new()
	if _portrait():
		row.alignment = BoxContainer.ALIGNMENT_CENTER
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
	main.add_child(_build_question_board())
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
	holder.custom_minimum_size = Vector2(UIKit.px(96.0), 0.0)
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
		panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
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
	column.add_theme_constant_override("separation", int(round(UIKit.px(_lv(4.0, 4.0, 8.0)))))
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
	var title: Label = UIKit.display_label("HOW TO PLAY!", 20, Color(0.08, 0.42, 0.40))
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
		vbox.add_theme_constant_override("separation", int(round(UIKit.px(_lv(4.0, 4.0, 8.0)))))
		rows = vbox
	column.add_child(rows)
	for index: int in INSTRUCTIONS.size():
		rows.add_child(_instruction_row(index + 1, INSTRUCTIONS[index],
			INSTRUCTION_COLORS[index % INSTRUCTION_COLORS.size()]))

	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.custom_minimum_size = Vector2(0.0, UIKit.px(4.0))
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
	var heading: Label = UIKit.display_label(
		"PRACTICE!" if phase == PHASE_PRACTICE else "FINAL CHALLENGE!", 16, WQColors.WOOD_DARK)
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

	var text: Label = UIKit.body_medium_label(
		CHALLENGE_PRACTICE_TEXT if phase == PHASE_PRACTICE else CHALLENGE_TEXT, 16, true, true)
	text.name = "ChallengeText"
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_font_size_override("font_size", _fs(15, 14, 15))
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
	var number_label: Label = UIKit.display_label(str(number), 14, Color(1.0, 0.99, 0.94))
	number_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number_label.add_theme_font_size_override("font_size", _fs(14, 12, 13))
	number_label.add_theme_constant_override("outline_size", 0)
	badge.add_child(number_label)
	row.add_child(badge)

	var label: Label = UIKit.body_medium_label(text, 16, true, true)
	label.name = "InstructionText%d" % number
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", _fs(15, 15, 19))
	label.add_theme_color_override("font_color", WQColors.INK)
	label.add_theme_constant_override("outline_size", 0)
	row.add_child(label)
	return row


# -----------------------------------------------------------------------------
# Our Journey board (true progression records only; mirrors Activity 1)
# -----------------------------------------------------------------------------

func _build_journey_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "JourneyPanel"
	panel.add_theme_stylebox_override("panel", _wood_box())
	if _portrait():
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	else:
		panel.custom_minimum_size = Vector2(UIKit.px(160.0), 0.0)
		panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	panel.add_child(column)

	var title: Label = UIKit.display_label("OUR JOURNEY", 17, Color(1.0, 0.98, 0.90))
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

	var name_label: Label = UIKit.body_medium_label(entry.display_name, 12, true, true)
	name_label.name = "JourneyName_%s" % location_id
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.add_theme_font_size_override("font_size", _fs(12, 12, 13))
	name_label.add_theme_color_override("font_color", WQColors.INK if is_reached or is_complete else Color(0.45, 0.43, 0.40))
	name_label.add_theme_constant_override("outline_size", 0)
	text_column.add_child(name_label)

	var status: Label = UIKit.body_medium_label(_journey_status_text(location_id, is_complete, is_reached), 10, true, false)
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
## `is_mission_completed` (record_attempt at step4); step trail records show
## their own small marks and never light the destination badge.
func _journey_status_text(location_id: String, is_complete: bool, is_reached: bool) -> String:
	if is_complete:
		return "Complete · Stars: %d" % GameState.best_stars(location_id)
	if location_id == LOCATION_ID and GameState.word_trail_step_completed(location_id, STEP_ID):
		return "Step 2 done"
	if location_id == LOCATION_ID and GameState.word_trail_step_completed(location_id, "step1"):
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
# Question board: audio panel, three choices, feedback
# -----------------------------------------------------------------------------

func _build_question_board() -> Control:
	var board: PanelContainer = PanelContainer.new()
	board.name = "QuestionBoard"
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

	column.add_child(_build_audio_panel())
	column.add_child(_build_choices_row())

	_feedback_label = UIKit.body_medium_label("", 23, true, true)
	_feedback_label.name = "FeedbackLabel"
	_feedback_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_label.custom_minimum_size = Vector2(0.0, UIKit.px(34.0))
	_feedback_label.add_theme_font_size_override("font_size", _fs(24, 19, 21))
	_feedback_label.add_theme_color_override("font_color", Color(0.08, 0.42, 0.40))
	_feedback_label.add_theme_constant_override("outline_size", 0)
	column.add_child(_feedback_label)
	return board


## Audio prompt panel: big speaker replay button + instruction line + status
## sub-line. The target word is NEVER printed here (it would leak the answer).
func _build_audio_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "AudioPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(0.0, UIKit.px(_lv(116.0, 100.0, 100.0)))
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.94), Color(0.16, 0.55, 0.52), 16)
	box.set_border_width_all(3)
	box.content_margin_left = UIKit.px(12.0)
	box.content_margin_right = UIKit.px(12.0)
	box.content_margin_top = UIKit.px(6.0)
	box.content_margin_bottom = UIKit.px(6.0)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.20)
	box.shadow_size = 4
	box.shadow_offset = Vector2(0.0, 3.0)
	panel.add_theme_stylebox_override("panel", box)

	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(14.0))))
	panel.add_child(row)

	_speaker_button = Button.new()
	_speaker_button.name = "SpeakerButton"
	_speaker_button.focus_mode = Control.FOCUS_NONE
	_speaker_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_speaker_button.icon = ArtLibrary.UI_ACTIVITY_SOUND
	_speaker_button.expand_icon = true
	# Phase 5: speaker grows 88 -> 104 px landscape (portrait/compact keep
	# 88). Funded by the 66 px global slack (projected content 650/700);
	# the shorter left panel cannot fund it (its spacer absorbs savings).
	var speaker_side: float = maxf(UIKit.px(_lv(104.0, 88.0, 88.0)), 88.0)
	_speaker_button.custom_minimum_size = Vector2(speaker_side, speaker_side)
	_speaker_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_speaker_button.tooltip_text = "Hear the word again"
	_speaker_button.add_theme_constant_override("icon_max_width", int(round(UIKit.px(_lv(71.0, 60.0, 60.0)))))
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		_speaker_button.add_theme_stylebox_override(state, _speaker_box(state))
	_speaker_button.pressed.connect(_on_speaker_pressed)
	row.add_child(_speaker_button)

	var text_column: VBoxContainer = VBoxContainer.new()
	text_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_column.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	row.add_child(text_column)

	var prompt_text: String = PROMPT_PRACTICE if phase == PHASE_PRACTICE else PROMPT_MAIN
	_prompt_label = UIKit.display_label(prompt_text, 24, Color(0.08, 0.42, 0.40))
	_prompt_label.name = "QuestionPrompt"
	_prompt_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_prompt_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prompt_label.add_theme_font_size_override("font_size", _fs(30, 24, 26))
	_prompt_label.add_theme_constant_override("outline_size", 0)
	text_column.add_child(_prompt_label)

	_audio_status = UIKit.body_medium_label(AUDIO_READY, 16, true, true)
	_audio_status.name = "AudioStatusLabel"
	_audio_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_audio_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_audio_status.add_theme_font_size_override("font_size", _fs(20, 17, 18))
	_audio_status.add_theme_color_override("font_color", Color(0.62, 0.40, 0.08))
	_audio_status.add_theme_constant_override("outline_size", 0)
	text_column.add_child(_audio_status)
	return panel


func _build_choices_row() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "ChoicesRow"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))
	_choice_buttons.clear()
	_verdict_badges.clear()
	var question: Dictionary = current_question()
	var choices: Array = question.get("choices", []) as Array
	for slot: int in 3:
		var word: String = str(choices[slot]) if slot < choices.size() else ""
		row.add_child(_build_choice_card(slot, word))
	return row


## One answer card: letter badge, printed word, fixed-by-slot decorative
## portrait (identical per slot on every question — carries no information
## about the answer). Slot colour is fixed per position, never per word.
func _build_choice_card(slot: int, word: String) -> Button:
	var button: Button = Button.new()
	button.name = "ChoiceCard_%s" % SLOT_LETTERS[slot]
	button.text = ""
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(
		maxf(UIKit.px(200.0), 88.0),
		maxf(UIKit.px(_lv(252.0, 252.0, 320.0)), 88.0))
	button.tooltip_text = "Choose this word"
	button.pressed.connect(_on_choice_pressed.bind(slot))

	var badge: PanelContainer = PanelContainer.new()
	badge.name = "ChoiceBadge_%s" % SLOT_LETTERS[slot]
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.set_anchors_preset(Control.PRESET_CENTER_TOP)
	badge.offset_left = -UIKit.px(27.0)
	badge.offset_top = -UIKit.px(12.0)
	badge.offset_right = UIKit.px(27.0)
	badge.offset_bottom = UIKit.px(42.0)
	badge.grow_horizontal = Control.GROW_DIRECTION_BOTH
	badge.grow_vertical = Control.GROW_DIRECTION_END
	var badge_fill: Color = SLOT_COLORS[slot].darkened(0.10)
	var badge_box: StyleBoxFlat = _flat_box(badge_fill, badge_fill.darkened(0.35), 27)
	badge_box.set_border_width_all(3)
	badge_box.content_margin_left = 0.0
	badge_box.content_margin_right = 0.0
	badge_box.content_margin_top = 0.0
	badge_box.content_margin_bottom = 0.0
	badge.add_theme_stylebox_override("panel", badge_box)
	button.add_child(badge)
	var badge_label: Label = UIKit.display_label(SLOT_LETTERS[slot], 22, Color(1.0, 0.99, 0.94))
	badge_label.name = "ChoiceLetter_%s" % SLOT_LETTERS[slot]
	badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge_label.add_theme_font_size_override("font_size", _fs(28, 22, 24))
	badge_label.add_theme_color_override("font_outline_color", Color(0.30, 0.18, 0.07))
	badge_label.add_theme_constant_override("outline_size", 3)
	badge.add_child(badge_label)

	var word_label: Label = UIKit.display_label(word, 44, WQColors.INK)
	word_label.name = "ChoiceWord_%s" % SLOT_LETTERS[slot]
	word_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	word_label.offset_top = UIKit.px(40.0)
	word_label.offset_bottom = -UIKit.px(142.0)
	word_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	word_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# Short words render larger so every printed word is equally prominent
	# ("I"/"a" would otherwise be a bare glyph marooned in the card).
	var word_font: int = _fs(52, 38, 48)
	if word.length() == 1:
		word_font = _fs(64, 44, 56)
	elif word.length() == 2:
		word_font = _fs(56, 40, 48)
	word_label.add_theme_font_size_override("font_size", word_font)
	word_label.add_theme_constant_override("outline_size", 0)
	word_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(word_label)

	# Student vignette: the persistent per-slot 3D stage, re-parented into this
	# card (never rebuilt). Falls back to the fixed-by-slot 2D portrait if a
	# vignette is unavailable, so a card never goes blank.
	var vignette: StudentVignette = _vignettes[slot] if slot < _vignettes.size() else null
	if vignette != null:
		if vignette.get_parent() != null:
			vignette.get_parent().remove_child(vignette)
		button.add_child(vignette)
		vignette.visible = true
		vignette.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		vignette.offset_left = -UIKit.px(75.0)
		vignette.offset_top = -UIKit.px(140.0)
		vignette.offset_right = UIKit.px(75.0)
		vignette.offset_bottom = -UIKit.px(12.0)
		vignette.grow_horizontal = Control.GROW_DIRECTION_BOTH
		vignette.grow_vertical = Control.GROW_DIRECTION_BEGIN
		# Word-keyed scene: this card's illustration follows ITS printed word.
		vignette.apply_word(_key(word))
	else:
		var picture: TextureRect = TextureRect.new()
		picture.name = "ChoicePicture_%s" % SLOT_LETTERS[slot]
		picture.texture = _slot_picture(slot)
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		picture.offset_left = -UIKit.px(75.0)
		picture.offset_top = -UIKit.px(140.0)
		picture.offset_right = UIKit.px(75.0)
		picture.offset_bottom = -UIKit.px(12.0)
		picture.grow_horizontal = Control.GROW_DIRECTION_BOTH
		picture.grow_vertical = Control.GROW_DIRECTION_BEGIN
		button.add_child(picture)

	# Empty speech bubble for "said" cards only (no text — never prints a word).
	var bubble: Control = _build_speech_bubble(slot)
	bubble.visible = _key(word) == "said"
	button.add_child(bubble)

	# Verdict disc (Phase 5): symbol on the tapped card itself so correct /
	# wrong reads without relying on colour or board text. Anchored overlay
	# (zero layout cost), hidden until _refresh_choices sets a verdict kind.
	var disc: PanelContainer = PanelContainer.new()
	disc.name = "VerdictDisc_%s" % SLOT_LETTERS[slot]
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	disc.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	disc.offset_left = -UIKit.px(54.0)
	disc.offset_top = UIKit.px(10.0)
	disc.offset_right = -UIKit.px(10.0)
	disc.offset_bottom = UIKit.px(54.0)
	disc.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	disc.grow_vertical = Control.GROW_DIRECTION_END
	disc.visible = false
	button.add_child(disc)
	var check_label: Label = UIKit.display_label("✓", 22, Color(1.0, 0.99, 0.94))
	check_label.name = "VerdictCheck_%s" % SLOT_LETTERS[slot]
	check_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	check_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	check_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	check_label.add_theme_font_size_override("font_size", _fs(28, 22, 24))
	check_label.add_theme_constant_override("outline_size", 0)
	check_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	disc.add_child(check_label)
	var retry_arrow: RetryArrow = RetryArrow.new()
	retry_arrow.name = "VerdictRetry_%s" % SLOT_LETTERS[slot]
	retry_arrow.set_anchors_preset(Control.PRESET_FULL_RECT)
	retry_arrow.offset_left = UIKit.px(9.0)
	retry_arrow.offset_top = UIKit.px(9.0)
	retry_arrow.offset_right = -UIKit.px(9.0)
	retry_arrow.offset_bottom = -UIKit.px(9.0)
	retry_arrow.colour = Color(1.0, 0.99, 0.94)
	retry_arrow.visible = false
	disc.add_child(retry_arrow)
	_verdict_badges.append({"disc": disc, "check": check_label, "retry": retry_arrow})

	PressFeedback.attach(button, 18, false)
	_choice_buttons.append(button)
	return button


## Empty speech bubble overlay beside the vignette speaker's head (left rig).
## Pure decoration: white rounded panel + tail polygon, mouse-ignore, created
## on every card but visible only for "said". Phase 4 anchoring (measured on
## the Q6/Q7 frames, blind-QA corrected): the panel sits left of and above
## the speaker's head, clearing her sombrero crown and the listener's cap,
## with the tail dropping toward her face. The speaker is always rig0 in
## the pair bucket, so one anchor serves every slot.
func _build_speech_bubble(slot: int) -> Control:
	var root: Control = Control.new()
	root.name = "SpeechBubble_%s" % SLOT_LETTERS[slot]
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	root.offset_left = -UIKit.px(98.0)
	root.offset_right = -UIKit.px(6.0)
	root.offset_top = -UIKit.px(176.0)
	root.offset_bottom = -UIKit.px(140.0)
	root.grow_horizontal = Control.GROW_DIRECTION_BOTH
	root.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var tail: Polygon2D = Polygon2D.new()
	tail.name = "SpeechBubbleTail_%s" % SLOT_LETTERS[slot]
	tail.polygon = PackedVector2Array([
		Vector2(UIKit.px(60.0), UIKit.px(30.0)),
		Vector2(UIKit.px(84.0), UIKit.px(30.0)),
		Vector2(UIKit.px(72.0), UIKit.px(52.0)),
	])
	tail.color = Color(1.0, 0.99, 0.96)
	root.add_child(tail)
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "SpeechBubblePanel_%s" % SLOT_LETTERS[slot]
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	var panel_box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.96), Color(0.16, 0.55, 0.52), 14)
	panel_box.set_border_width_all(3)
	panel.add_theme_stylebox_override("panel", panel_box)
	root.add_child(panel)
	# Three drawn speech dots (shapes, not text): an empty pill read as a
	# glitch in blind QA; dots say "someone is talking" without printing any
	# word that could leak an answer.
	for dot_index: int in 3:
		var dot: Polygon2D = Polygon2D.new()
		dot.name = "SpeechDot_%s_%d" % [SLOT_LETTERS[slot], dot_index]
		var centre: Vector2 = Vector2(UIKit.px(46.0) + float(dot_index - 1) * UIKit.px(14.0), UIKit.px(17.0))
		var radius: float = UIKit.px(3.5)
		var points: PackedVector2Array = PackedVector2Array()
		for step: int in 12:
			var angle: float = TAU * float(step) / 12.0
			points.append(centre + Vector2(cos(angle), sin(angle)) * radius)
		dot.polygon = points
		dot.color = Color(0.16, 0.55, 0.52)
		root.add_child(dot)
	return root


func _slot_picture(slot: int) -> Texture2D:
	match slot:
		0:
			return ArtLibrary.TITLE_BOY
		1:
			return ArtLibrary.TITLE_GIRL
		_:
			return GUIDE_GIRL


# -----------------------------------------------------------------------------
# Footer: BACK / guidance
# -----------------------------------------------------------------------------

func _build_footer() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "Footer"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))

	_back_button = _pill_button("BACK", false, Vector2(208.0, 88.0))
	_back_button.name = "BackButton"
	_back_button.custom_minimum_size.y = 88.0
	_back_button.add_theme_font_size_override("font_size", _fs(19, 15, 16))
	_pad_nav_button(_back_button, false)
	_add_nav_chevron(_back_button, false, WQColors.INK)
	_back_button.pressed.connect(_on_back_pressed)
	row.add_child(_back_button)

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

	_guidance_label = UIKit.body_medium_label(FOOTER_NEUTRAL, 21, true, true)
	_guidance_label.name = "FooterGuidance"
	_guidance_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_guidance_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_guidance_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_guidance_label.add_theme_font_size_override("font_size", _fs(24, 19, 21))
	_guidance_label.add_theme_color_override("font_color", WQColors.INK)
	_guidance_label.add_theme_constant_override("outline_size", 0)
	plaque.add_child(_guidance_label)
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
	if questions.is_empty() or completed:
		return
	_refresh_choices()
	_refresh_progress()
	_refresh_audio_status()
	if _guidance_label != null and is_instance_valid(_guidance_label):
		# Footer job is encouragement only (Phase 5): it never repeats the
		# instruction (left/audio panels own that) and never echoes the
		# verdict (feedback label owns that) — so it can never contradict.
		if _correct_hold_pending or feedback_kind == "correct":
			_guidance_label.text = FOOTER_CORRECT
		elif feedback_kind == "wrong":
			_guidance_label.text = FOOTER_WRONG
		else:
			_guidance_label.text = FOOTER_NEUTRAL
	if _prompt_label != null and is_instance_valid(_prompt_label):
		_prompt_label.text = PROMPT_PRACTICE if phase == PHASE_PRACTICE else PROMPT_MAIN
	if _feedback_label != null and is_instance_valid(_feedback_label):
		# Cream on the brown board (Phase 5 contrast fix): teal/red text on
		# the inset measured ~1.6:1; cream is ~3.9:1. Verdict meaning stays
		# redundantly carried by card fill/border + verdict disc + footer.
		if _correct_hold_pending or feedback_kind == "correct":
			_feedback_label.text = FEEDBACK_CORRECT
			_feedback_label.add_theme_color_override("font_color", Color(1.0, 0.99, 0.94))
		elif feedback_kind == "wrong":
			_feedback_label.text = FEEDBACK_WRONG
			_feedback_label.add_theme_color_override("font_color", Color(1.0, 0.99, 0.94))
		else:
			_feedback_label.text = ""
	# Speaker stays enabled (blue) even during the praise hold — presses are
	# guarded in _on_speaker_pressed, so it never looks dead.


func _refresh_audio_status() -> void:
	if _audio_status != null and is_instance_valid(_audio_status):
		_audio_status.text = AUDIO_UNAVAILABLE if audio_unavailable else AUDIO_READY
		_audio_status.add_theme_color_override("font_color",
			Color(0.72, 0.14, 0.14) if audio_unavailable else Color(0.62, 0.40, 0.08))


## Paints choice cards from current question state: spent wrong cards red +
## disabled, correct card green during the hold with the rest dimmed/locked.
func _refresh_choices() -> void:
	var question: Dictionary = current_question()
	var answer_index: int = int(question.get("answer_index", -1))
	for slot: int in _choice_buttons.size():
		var button: Button = _choice_buttons[slot]
		if button == null or not is_instance_valid(button):
			continue
		var kind: String = "normal"
		if _correct_hold_pending and slot == answer_index:
			kind = "correct"
		elif wrong_choices.has(slot):
			kind = "wrong"
		button.disabled = _correct_hold_pending or wrong_choices.has(slot)
		button.modulate = Color(0.78, 0.78, 0.78) if _correct_hold_pending and slot != answer_index else Color.WHITE
		button.add_theme_stylebox_override("normal", _choice_box(slot, kind, "normal"))
		button.add_theme_stylebox_override("hover", _choice_box(slot, kind, "hover"))
		button.add_theme_stylebox_override("pressed", _choice_box(slot, kind, "pressed"))
		button.add_theme_stylebox_override("hover_pressed", _choice_box(slot, kind, "pressed"))
		button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		button.add_theme_stylebox_override("disabled", _choice_box(slot, kind, "normal"))
		_refresh_verdict_badge(slot, kind)


## Shows/hides one card's verdict disc from its painted kind: cream check on
## deep green for correct (during the praise hold), cream retry arrow on red
## for a spent wrong card, hidden otherwise (pre-answer cards are identical).
func _refresh_verdict_badge(slot: int, kind: String) -> void:
	if slot < 0 or slot >= _verdict_badges.size():
		return
	var entry: Dictionary = _verdict_badges[slot]
	var disc: PanelContainer = entry.get("disc", null) as PanelContainer
	var check_label: Label = entry.get("check", null) as Label
	var retry_arrow: RetryArrow = entry.get("retry", null) as RetryArrow
	if disc == null:
		return
	if kind == "correct" or kind == "wrong":
		var fill: Color = Color(0.10, 0.42, 0.18) if kind == "correct" else Color(0.72, 0.14, 0.14)
		var disc_box: StyleBoxFlat = _flat_box(fill, fill.darkened(0.30), 22)
		disc_box.set_border_width_all(3)
		disc.add_theme_stylebox_override("panel", disc_box)
		disc.visible = true
		if check_label != null:
			check_label.visible = kind == "correct"
		if retry_arrow != null:
			retry_arrow.visible = kind == "wrong"
	else:
		disc.visible = false


func _choice_box(slot: int, kind: String, state: String) -> StyleBoxFlat:
	var fill: Color = SLOT_COLORS[slot]
	var face: Color = fill.lightened(0.30)
	var edge: Color = fill.darkened(0.34)
	if state == "hover":
		face = fill.lightened(0.38)
	elif state == "pressed":
		face = fill.lightened(0.18)
	if kind == "wrong":
		edge = Color(0.72, 0.14, 0.14)
		face = Color(1.0, 0.82, 0.72)
	elif kind == "correct":
		# Saturated celebration green (Phase 4 blind-QA correction): the old
		# pale mint matched slot C's resting pastel green, so the correct
		# card was indistinguishable by colour alone.
		edge = Color(0.10, 0.42, 0.18)
		face = Color(0.45, 0.92, 0.50)
	var box: StyleBoxFlat = _flat_box(face, edge, 20)
	box.set_border_width_all(5 if kind != "normal" else 4)
	box.content_margin_left = UIKit.px(8.0)
	box.content_margin_right = UIKit.px(8.0)
	box.content_margin_top = UIKit.px(4.0)
	box.content_margin_bottom = UIKit.px(6.0)
	if kind == "correct":
		box.shadow_color = Color(0.30, 0.70, 0.35, 0.65)
		box.shadow_size = 7
		box.shadow_offset = Vector2(0.0, 3.0)
	else:
		box.shadow_color = Color(0.10, 0.05, 0.02, 0.25)
		box.shadow_size = 6
		box.shadow_offset = Vector2(0.0, 4.0)
	return box


func _refresh_progress() -> void:
	if _progress_label != null and is_instance_valid(_progress_label):
		_progress_label.text = _progress_text()
	if _score_label != null and is_instance_valid(_score_label):
		_score_label.text = _score_text()
	if _progress_bar != null and is_instance_valid(_progress_bar):
		if phase == PHASE_PRACTICE:
			_progress_bar.max_value = float(maxi(practice_queue.size(), 1))
			_progress_bar.value = float(clampi(practice_index + 1, 0, maxi(practice_queue.size(), 1)))
		else:
			_progress_bar.max_value = float(TOTAL_QUESTIONS)
			_progress_bar.value = float(clampi(item_index + 1, 0, TOTAL_QUESTIONS))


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


## True when this word can sound in the female voice right now (Zira recording
## present, or female-identifiable TTS). Deliberately the sentence-style
## predicate that never consults the Joanna bank.
func _can_speak_word_female(word: String) -> bool:
	if not AudioManager.is_voice_enabled():
		return false
	return Session1Audio.has_simulate_word(word) \
		or WordTrailAudio.can_speak_female_sentence(word)


## Autoplay-once guard key for the current question (resize-safe).
func _question_key() -> String:
	if phase == PHASE_PRACTICE:
		return "practice:%d" % practice_index
	return "main:%d" % item_index


func _speak_target_if_needed() -> void:
	if completed or questions.is_empty():
		return
	var key: String = _question_key()
	if _spoken_for_key == key:
		return
	_spoken_for_key = key
	auto_speak_count += 1
	_speak_target()


## Speaks the current target word. NEVER prints the word anywhere (that would
## leak the answer); status text stays generic. Replay changes no game state.
func _speak_target() -> void:
	var word: String = current_target_word()
	if word.is_empty() or completed:
		return
	last_audio_request = word
	last_audio_ok = _speak_word_female(word)
	audio_unavailable = not last_audio_ok
	_refresh_audio_status()
	_pulse_speaker()


func _on_speaker_pressed() -> void:
	if _correct_hold_pending or completed:
		return
	speaker_press_count += 1
	_speak_target()


## A short scale pulse on the speaker, the visible half of "audio is playing".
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
# Interaction: answering questions (main + practice share this path)
# -----------------------------------------------------------------------------

## Seconds the green correct state + praise stay before auto-advance. A var
## (not a const) so headless tests can shorten it instead of waiting.
var correct_hold_seconds: float = 1.4


func _on_choice_pressed(slot: int) -> void:
	if completed or _correct_hold_pending:
		return
	if slot < 0 or slot >= 3 or wrong_choices.has(slot):
		return
	choice_press_count += 1
	var question: Dictionary = current_question()
	var choices: Array = question.get("choices", []) as Array
	if slot >= choices.size():
		return
	var chosen: String = str(choices[slot])
	last_answer_word = chosen
	var answer_index: int = int(question.get("answer_index", -1))
	if slot == answer_index:
		_on_correct(slot)
	else:
		_on_wrong(slot)


func _on_wrong(slot: int) -> void:
	last_answer_correct = false
	feedback_kind = "wrong"
	wrong_choices.append(slot)
	# Gentle incorrect tick (Phase 5), exactly once per valid selection:
	# reached only past the completed/hold/spent guards in
	# _on_choice_pressed. No voice-stop: the word tail is the retry cue and
	# SFX/voice run on disjoint players/buses at the established -4 dB.
	Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
	if _presentation != null:
		_presentation.guide_react(false)
	if phase == PHASE_MAIN:
		if not _tried:
			var target: String = current_target_word()
			if not missed.has(target):
				missed.append(target)
				missed_source[_key(target)] = item_index
		_tried = true
	else:
		_practice_tried = true
	# No speech on a wrong tap (the target is never spoken as a hint), the
	# correct card is never revealed, and the item stays open for retry.
	_refresh_item()


func _on_correct(_slot: int) -> void:
	last_answer_correct = true
	feedback_kind = "correct"
	# Cheerful confirmation tick (Phase 5), exactly once per valid selection
	# (post-guard; _correct_hold_pending set below blocks any re-fire).
	Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
	if _presentation != null:
		_presentation.guide_react(true)
	if phase == PHASE_MAIN:
		if not _tried:
			score += 1
	else:
		if not _practice_tried:
			practice_first_try += 1
	answered = true
	_correct_hold_pending = true
	_hold_phase = phase
	_hold_index = practice_index if phase == PHASE_PRACTICE else item_index
	_hold_token += 1
	var token: int = _hold_token
	var hold_phase: String = phase
	var hold_index: int = _hold_index
	_refresh_item()
	get_tree().create_timer(correct_hold_seconds).timeout.connect(
		_on_correct_hold_finished.bind(token, hold_phase, hold_index))


func _on_correct_hold_finished(token: int, hold_phase: String, hold_index: int) -> void:
	if token != _hold_token or not _correct_hold_pending:
		return
	if phase != hold_phase:
		return
	var current_index: int = practice_index if phase == PHASE_PRACTICE else item_index
	if current_index != hold_index:
		return
	_correct_hold_pending = false
	answered = false
	feedback_kind = ""
	wrong_choices.clear()
	last_answer_word = ""
	last_answer_correct = true
	_tried = false
	_practice_tried = false
	if phase == PHASE_PRACTICE:
		practice_completed += 1
		practice_index += 1
		if practice_index >= practice_queue.size():
			_finish_mission()
			return
	else:
		completed_count += 1
		item_index += 1
		if item_index >= questions.size():
			_record_main_result()
			_begin_practice_or_finish()
			return
	_rebuild()


## Writes the main-pass step2 record exactly once (first-attempt score, total,
## distinct missed words in first-missed order). Practice never re-records.
func _record_main_result() -> void:
	if completion_recorded:
		return
	completion_recorded = true
	GameState.record_word_trail_step(
		LOCATION_ID, STEP_ID, score, questions.size(), missed.duplicate())


func _begin_practice_or_finish() -> void:
	practice_queue = _build_practice_queue()
	if practice_queue.is_empty():
		_finish_mission()
		return
	phase = PHASE_PRACTICE
	practice_index = 0
	practice_completed = 0
	practice_first_try = 0
	_rebuild()


## One practice item per distinct first-attempt-missed word, in first-missed
## order, reusing that word's first-missed question: same three words, answer
## rotated one slot so position memory cannot answer it.
func _build_practice_queue() -> Array[Dictionary]:
	var queue: Array[Dictionary] = []
	for word: String in missed:
		var source_index: int = int(missed_source.get(_key(word), -1))
		if source_index < 0 or source_index >= questions.size():
			continue
		var source: Dictionary = questions[source_index]
		var source_choices: Array = source.get("choices", []) as Array
		var source_pos: int = int(source.get("answer_index", 0))
		var distractors: Array[String] = []
		for position: int in source_choices.size():
			if position != source_pos:
				distractors.append(str(source_choices[position]))
		var new_pos: int = (source_pos + 1) % 3
		queue.append(_make_question(word, distractors, new_pos))
	return queue


# -----------------------------------------------------------------------------
# Completion
# -----------------------------------------------------------------------------

## Shows the completion panel. The main-pass record was written when the main
## sequence finished (before practice); this guard keeps it exactly once even
## if the flows ever change.
func _finish_mission() -> void:
	completed = true
	answered = false
	_correct_hold_pending = false
	if not completion_recorded:
		_record_main_result()
	Session1Audio.play_sfx(Session1Audio.KEY_COMPLETE)
	_rebuild()


func _build_completion() -> Control:
	var centre: CenterContainer = CenterContainer.new()
	centre.name = "CompletionCentre"
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centre.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var panel: PanelContainer = PanelContainer.new()
	panel.name = "CompletionPanel"
	panel.custom_minimum_size = Vector2(UIKit.px(640.0), 0.0)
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

	var title: Label = UIKit.display_label(
		"MAGLAMBING WORD QUEST FINAL CHALLENGE COMPLETE!", 30, Color(0.08, 0.42, 0.40))
	title.name = "CompletionTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", _fs(30, 22, 24))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)

	var subtitle: Label = UIKit.body_medium_label(
		"You did it! You recognized the words you learned throughout your Word Quest journey!",
		20, true, true)
	subtitle.name = "CompletionSubtitle"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_font_size_override("font_size", _fs(20, 15, 17))
	subtitle.add_theme_color_override("font_color", WQColors.INK_SOFT)
	subtitle.add_theme_constant_override("outline_size", 0)
	column.add_child(subtitle)

	var score_line: Label = UIKit.display_label("Score: %d / %d" % [score, TOTAL_QUESTIONS],
		24, WQColors.WOOD_DARK)
	score_line.name = "CompletionScore"
	score_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_line.add_theme_font_size_override("font_size", _fs(24, 18, 20))
	score_line.add_theme_constant_override("outline_size", 0)
	column.add_child(score_line)

	var missed_text: String = "none"
	if not missed.is_empty():
		missed_text = ""
		for missed_index: int in missed.size():
			if missed_index > 0:
				missed_text += ", "
			missed_text += missed[missed_index]
	var missed_line: Label = UIKit.body_medium_label(
		"Words to practice: %s" % missed_text, 18, true, true)
	missed_line.name = "CompletionMissed"
	missed_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	missed_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	missed_line.add_theme_font_size_override("font_size", _fs(18, 15, 16))
	missed_line.add_theme_color_override("font_color", WQColors.INK_SOFT)
	missed_line.add_theme_constant_override("outline_size", 0)
	column.add_child(missed_line)

	if not practice_queue.is_empty():
		var practice_line: Label = UIKit.body_medium_label(
			"Practice: %d of %d words correct on the first try." % [practice_first_try, practice_queue.size()],
			18, true, true)
		practice_line.name = "CompletionPractice"
		practice_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		practice_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		practice_line.add_theme_font_size_override("font_size", _fs(18, 15, 16))
		practice_line.add_theme_color_override("font_color", Color(0.08, 0.42, 0.40))
		practice_line.add_theme_constant_override("outline_size", 0)
		column.add_child(practice_line)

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


func _word_color(word: String) -> Color:
	return WORD_COLORS.get(_key(word), WQColors.CREAM_WARM) as Color


func _on_practice_again_pressed() -> void:
	_hold_token += 1
	_correct_hold_pending = false
	answered = false
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	phase = PHASE_MAIN
	item_index = 0
	score = 0
	completed_count = 0
	missed.clear()
	missed_source.clear()
	wrong_choices.clear()
	practice_queue.clear()
	practice_index = 0
	practice_completed = 0
	practice_first_try = 0
	_tried = false
	_practice_tried = false
	feedback_kind = ""
	last_answer_word = ""
	last_answer_correct = true
	completed = false
	completion_recorded = false
	last_audio_request = ""
	audio_unavailable = false
	_spoken_for_key = ""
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
		"The final challenge word cards could not be read. Please go back and try again.", 16, true, true)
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
	_hold_token += 1
	_correct_hold_pending = false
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


## Round blue speaker control for the audio panel, reused for every state.
func _speaker_box(state: String) -> StyleBoxFlat:
	var fill: Color = Color(0.16, 0.55, 0.95)
	var edge: Color = Color(0.08, 0.32, 0.62)
	if state == "hover":
		fill = Color(0.28, 0.66, 1.0)
	elif state == "pressed" or state == "hover_pressed":
		fill = Color(0.08, 0.38, 0.78)
	elif state == "disabled":
		fill = Color(0.62, 0.70, 0.78)
		edge = Color(0.45, 0.54, 0.62)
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


## Circular retry arrow for the wrong-answer verdict disc, drawn (arc +
## arrowhead) rather than typed: no project font has a verified ↻ glyph.
## Reads as "try again" for pre-readers without the stop/failed meaning of ✕.
class RetryArrow extends Control:
	var colour: Color = Color(1.0, 0.99, 0.94)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 4.0 or h < 4.0:
			return
		var centre: Vector2 = Vector2(w * 0.5, h * 0.5)
		var radius: float = minf(w, h) * 0.32
		var width: float = maxf(2.0, h * 0.10)
		var start_angle: float = -PI * 0.5 + 0.7
		var end_angle: float = start_angle + PI * 1.55
		draw_arc(centre, radius, start_angle, end_angle, 24, colour, width, true)
		var radial: Vector2 = Vector2(cos(end_angle), sin(end_angle))
		var tangent: Vector2 = Vector2(-sin(end_angle), cos(end_angle))
		var tip: Vector2 = centre + radial * radius + tangent * width * 1.1
		var head_len: float = width * 2.4
		var points: PackedVector2Array = PackedVector2Array([
			tip,
			centre + radial * radius - tangent * head_len * 0.7 + radial * width * 1.1,
			centre + radial * radius - tangent * head_len * 0.7 - radial * width * 1.1,
		])
		draw_colored_polygon(points, colour)
