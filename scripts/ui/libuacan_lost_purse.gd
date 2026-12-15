class_name LibuacanLostPurse
extends Control
## SESSION 7 / LIBUACAN / Activity 3 - SIMULATE: Libuacan Community Story Hunt.
##
## The dedicated Libuacan SIMULATE screen, opened from the Libuacan hub's SIMULATE
## card. The learner becomes a young story detective in "The Lost Purse" and works
## through the exact 20 items in `data/sessions/day_7_libuacan_cold_spring.json`
## (step3), in five sections:
##
##   * FIND THE WORD (1-7) -- the story sentence is shown with its target word
##     replaced by a highlighted blank; the learner taps the correct word of three
##     to complete the sentence (the blank is derived from the JSON `target` at
##     load; the data itself is unchanged);
##   * UNDERSTAND THE STORY (8-12) -- comprehension questions with three answers;
##   * STORY SEQUENCE (13-15) -- first / next / last questions, with a three-event
##     timeline strip that lights up as each event is placed (visual aid only --
##     the scored items are exactly the supplied questions);
##   * SOLVE THE MYSTERY (16-19) -- the solution, honesty and kindness;
##   * FINAL WORD CHALLENGE (20) -- "Which sentence uses AND?"
##
## Answering follows this destination's established retry convention (Libuacan
## LEARN recognition round, EXPLORE): a wrong tap paints and disables only that
## choice, gives friendly try-again feedback and keeps the item open; a correct
## tap locks the item, reveals the completed sentence (or correct answer) and
## reads it aloud. Only a first-try correct tap scores, so repeat taps can never
## gain extra points. The target word is resolved per kind (`target` for find,
## `answer` for questions) and compared case-insensitively, while display keeps
## JSON case.
##
## Completion records through the existing convention only:
##   GameState.record_word_trail_step("libuacan_cold_spring", "step3", score, 20, missed)
## It deliberately never calls record_attempt(), so finishing SIMULATE cannot
## award stars, complete Libuacan or unlock School.
##
## Behind the interface runs the persistent Libuacan3DPresentation: the real
## production spring water, rocks, palms, cottages, stone path and wooden sign
## in a dedicated SubViewport, with the learner's own Player3D rig standing in
## the GuideFlank reserve beside the board, guiding the story hunt.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")
const WQStyles = preload("res://scripts/ui/word_quest_styles.gd")
const WQColors = preload("res://resources/ui/theme/WordQuestColors.gd")
const WordTrailAudio = preload("res://scripts/ui/word_trail_audio.gd")
const Session1Audio = preload("res://scripts/ui/session1_audio.gd")
const WORD_TRAIL_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"

const LOCATION_ID: String = "libuacan_cold_spring"
const STEP_ID: String = "step3"
const TOTAL_ITEMS: int = 20
const SESSION_TEXT: String = "SESSION 7: LIBUACAN"
const STEP_TEXT: String = "STEP 3 – SIMULATE"
const TITLE_TEXT: String = "Libuacan Community Story Hunt"
const SUBTITLE_TEXT: String = "Read, Find, and Solve"
const BLANK: String = "_____"
const CHALLENGE_TEXT: String = "Can you find the words and solve the mystery?"

## The five high-frequency target words, in the session JSON's order.
const TARGET_WORDS: Array[String] = ["the", "we", "was", "and", "said"]

## The three story events, in story order: the supplemental sequence timeline on
## items 13-15 lights each one up as its question is answered correctly. This is a
## visual aid only; the scored items remain the supplied questions.
const SEQUENCE_EVENTS: Array[String] = [
	"We found a purse.",
	"A visitor said it belonged to her.",
	"The caretaker helped return it to its owner.",
]

## The story sentence each comprehension/mystery question draws on, shown as a
## hint line under the question (item index -> sentence). Item 20 deliberately
## has no hint: its choices are the story sentences themselves.
const STORY_HINTS: Dictionary = {
	7: "We found a purse near the Libuacan Cold Spring.",
	8: "We found a purse near the Libuacan Cold Spring.",
	9: "The purse was wet, and a visitor said it belonged to her.",
	10: "The purse was wet, and a visitor said it belonged to her.",
	11: "We gave it to the caretaker.",
	15: "We gave it to the caretaker.",
	16: "We gave it to the caretaker, who helped return it to its owner.",
	17: "We gave it to the caretaker, who helped return it to its owner.",
}

## The six learner instructions, exactly as specified for this activity. The same
## list appears on the introduction and on the left gameplay panel.
const INSTRUCTIONS: Array[String] = [
	"Read and listen to the sentence.",
	"Look at the highlighted blank.",
	"Tap the correct word from the choices.",
	"Read the complete sentence aloud.",
	"Answer the next question if there is one.",
	"Complete all 20 items.",
]

const PANEL_INSTRUCTIONS: Array[String] = [
	"Read and listen to the sentence.",
	"Look at the highlighted blank.",
	"Tap the correct word from the choices.",
	"Read the complete sentence aloud.",
	"Answer the next question if there is one.",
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

## Fallbacks keep the introduction honest if a JSON field is ever missing; the
## shipped Libuacan data carries the passage (and a test pins the loaded values).
const FALLBACK_PASSAGE_TITLE: String = "The Lost Purse"
const FALLBACK_PASSAGE: String = "We found a purse near the Libuacan Cold Spring. The purse was wet, and a visitor said it belonged to her. We gave it to the caretaker, who helped return it to its owner."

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
## Items not answered correctly on the first try (retry convention: only
## first-try correct taps score, so these never grow the score).
var incorrect: int = 0
var missed: Array = []
var selected_word: String = ""
var last_correct: bool = false
var submission_count: int = 0
var displayed_sentence: String = ""
var last_audio_request: String = ""
var last_audio_ok: bool = false
## Retry state for the current item: a wrong tap was made (this item can no
## longer score) and the normalised wrong choices already spent on it.
var tried_wrong: bool = false
var wrong_choices: Array[String] = []
var _wrong_feedback: String = ""
## How many of the three story-sequence events (items 13-15) are placed.
var sequence_progress: int = 0
## Portrait-only instructions toggle; landscape always shows the full panel.
var instructions_expanded: bool = false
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
var _feedback_banner: PanelContainer = null
var _feedback_headline: Label = null
var _feedback_badge: PanelContainer = null
var _feedback_badge_label: Label = null
var _feedback_tween: Tween = null
var _audio_status: Label = null
var _next_button: Button = null
var _choice_buttons: Array[Button] = []
var _choice_words: Array[String] = []
var _choice_fills: Array[Color] = []
var _speaker_tween: Tween = null
var _question_label: Label = null
var _story_hint_label: Label = null
var _sequence_nodes: Array[PanelContainer] = []
## Persistent 3D presentation backdrop (shared Libuacan3DPresentation component,
## built once in _ready, never freed by _clear): the production cold spring and
## the learner's Player3D rig in a dedicated SubViewport behind the 2D interface.
var _presentation: Libuacan3DPresentation = null
## The item whose prompt has already been spoken automatically, so a viewport resize
## rebuild never makes the app talk over itself.
var _spoken_for_index: int = -1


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


## Android backgrounding fires no _exit_tree; stop speech when the app pauses
## (Gym SIMULATE precedent) so narration never talks over another app.
func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			WordTrailAudio.stop()


func _on_viewport_resized() -> void:
	_rebuild()


# -----------------------------------------------------------------------------
# Data
# -----------------------------------------------------------------------------

## Reads the exact Libuacan SIMULATE sequence (step3) from the session JSON, in
## presentation order: 7x find_sentence (answer = `target`) then 13x question
## (answer = `answer`). The answer wording is resolved per kind because the generic
## flow's answer-only lookup cannot score the find items. Choice text keeps its
## JSON case; only comparisons are normalised. Returns an empty list -- and the
## screen shows an honest "mission not available" panel -- if data is missing.
func _load_items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not WordTrailContent.has_content(LOCATION_ID):
		return out
	var content: WordTrailContent = WordTrailContent.load_content(LOCATION_ID)
	if content == null or not content.loaded:
		return out
	step_data = content.step(STEP_ID)
	var find_count: int = 0
	var question_count: int = 0
	for item: Dictionary in content.flat_items(STEP_ID):
		var kind: String = str(item.get("kind", "")).strip_edges()
		if kind != "find_sentence" and kind != "question":
			continue
		var raw_choices: Array = item.get("choices", []) as Array
		var choices: Array[String] = []
		for raw: Variant in raw_choices:
			choices.append(str(raw).strip_edges())
		if choices.size() != 3:
			continue
		var number: int = out.size() + 1
		if kind == "find_sentence":
			var sentence: String = str(item.get("sentence", "")).strip_edges()
			var target: String = str(item.get("target", "")).strip_edges()
			if sentence.is_empty() or target.is_empty():
				continue
			if not _choices_contain(choices, target):
				push_error("[LibuacanLostPurse] find item %d target '%s' is not among its choices." % [number, target])
			if _target_token_index(sentence, target) < 0:
				push_error("[LibuacanLostPurse] find item %d target '%s' does not occur in its sentence." % [number, target])
			find_count += 1
			out.append({
				"kind": kind,
				"section": "find_the_word",
				"sentence": sentence,
				"target": target,
				"question": "",
				"choices": choices,
				"answer": target,
			})
		else:
			var question: String = str(item.get("question", "")).strip_edges()
			var answer: String = str(item.get("answer", "")).strip_edges()
			if question.is_empty() or answer.is_empty():
				continue
			if not _choices_contain(choices, answer):
				push_error("[LibuacanLostPurse] question item %d answer '%s' is not among its choices." % [number, answer])
			question_count += 1
			out.append({
				"kind": kind,
				"section": _section_for_number(number),
				"sentence": "",
				"target": "",
				"question": question,
				"choices": choices,
				"answer": answer,
			})
	if out.size() != TOTAL_ITEMS or find_count != 7 or question_count != 13:
		push_error("[LibuacanLostPurse] Libuacan SIMULATE expected 20 items (7 find + 13 question), got %d (%d find, %d question)." % [out.size(), find_count, question_count])
	return out


## Story section by 1-based item number (items 1-7 are always find_the_word).
func _section_for_number(number: int) -> String:
	if number <= 7:
		return "find_the_word"
	if number <= 12:
		return "understand_the_story"
	if number <= 15:
		return "story_sequence"
	if number <= 19:
		return "solve_the_mystery"
	return "final_challenge"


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


func _is_question(item: Dictionary) -> bool:
	return str(item.get("kind", "")) == "question"


## Index of the first token whose core word equals `target` (whole-token,
## case-insensitive, edge punctuation stripped), or -1. Item 3's sentence holds
## both "was" and "wet", so substring matching must never be used here.
func _target_token_index(sentence: String, target: String) -> int:
	var pieces: PackedStringArray = sentence.split(" ", false)
	for index: int in pieces.size():
		if _core_word(pieces[index]) == _norm(target):
			return index
	return -1


## The find sentence with its target token replaced by the highlighted blank,
## preserving any punctuation attached to that token.
func _blanked_sentence_for(item: Dictionary) -> String:
	var sentence: String = str(item.get("sentence", ""))
	var target_index: int = _target_token_index(sentence, str(item.get("target", "")))
	if target_index < 0:
		return sentence
	var pieces: PackedStringArray = sentence.split(" ", false)
	var token: String = pieces[target_index]
	var prefix: String = ""
	var suffix: String = ""
	var core_end: int = token.length()
	while core_end > 0 and not _is_letter(token.substr(core_end - 1, 1)):
		suffix = token.substr(core_end - 1, 1) + suffix
		core_end -= 1
	var core_start: int = 0
	while core_start < core_end and not _is_letter(token.substr(core_start, 1)):
		prefix += token.substr(core_start, 1)
		core_start += 1
	pieces[target_index] = prefix + BLANK + suffix
	return " ".join(pieces)


## The fully completed response: for find items the sentence with the correct
## word inserted (capitalised when it opens the sentence, e.g. "We found ..."),
## for questions the correct answer text.
func _completed_sentence_for(item: Dictionary) -> String:
	if not _is_find(item):
		return str(item.get("answer", ""))
	var sentence: String = str(item.get("sentence", ""))
	var target_index: int = _target_token_index(sentence, str(item.get("target", "")))
	if target_index < 0:
		return sentence
	var pieces: PackedStringArray = sentence.split(" ", false)
	var token: String = pieces[target_index]
	var suffix: String = ""
	var core_end: int = token.length()
	while core_end > 0 and not _is_letter(token.substr(core_end - 1, 1)):
		suffix = token.substr(core_end - 1, 1) + suffix
		core_end -= 1
	var word: String = str(item.get("answer", ""))
	if target_index == 0 and not word.is_empty():
		word = word.substr(0, 1).to_upper() + word.substr(1)
	pieces[target_index] = word + suffix
	return " ".join(pieces)


func _passage_title() -> String:
	var text: String = str(step_data.get("passage_title", "")).strip_edges()
	return text if not text.is_empty() else FALLBACK_PASSAGE_TITLE


func _passage_text() -> String:
	var text: String = str(step_data.get("passage", "")).strip_edges()
	return text if not text.is_empty() else FALLBACK_PASSAGE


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
	_score_label = null
	_board_prompt = null
	_speaker_button = null
	_sentence_tokens = null
	_question_label = null
	_story_hint_label = null
	_sequence_nodes.clear()
	_feedback_label = null
	_feedback_banner = null
	_feedback_headline = null
	_feedback_badge = null
	_feedback_badge_label = null
	_feedback_tween = null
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
	call_deferred("_sync_libuacan_backdrop")


# -----------------------------------------------------------------------------
# 3D cold-spring presentation (shared Libuacan3DPresentation; host wrappers only,
# copied from LibuacanWordCards so SIMULATE stands at the same spring as LEARN)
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
	wood.content_margin_top = UIKit.px(5.0)
	wood.content_margin_bottom = UIKit.px(5.0)
	board.add_theme_stylebox_override("panel", wood)

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "HeaderRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(9.0))))
	board.add_child(row)

	var home: Button = _pill_button("LIBUACAN", false, Vector2(118.0, 50.0))
	home.name = "HomeButton"
	home.icon = ArtLibrary.UI_ICON_HOME
	home.add_theme_constant_override("icon_max_width", int(round(UIKit.px(19.0))))
	home.add_theme_constant_override("h_separation", int(round(UIKit.px(3.0))))
	home.add_theme_font_size_override("font_size", _fs(15, 12, 12))
	home.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	home.tooltip_text = "Back to the Libuacan activity selection"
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
	var title_box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.93), Color(0.16, 0.55, 0.52), 18)
	title_box.set_border_width_all(3)
	title_box.content_margin_left = UIKit.px(14.0)
	title_box.content_margin_right = UIKit.px(14.0)
	title_box.content_margin_top = UIKit.px(2.0)
	title_box.content_margin_bottom = UIKit.px(2.0)
	title_panel.add_theme_stylebox_override("panel", title_box)
	row.add_child(title_panel)

	var title_column: VBoxContainer = VBoxContainer.new()
	title_column.add_theme_constant_override("separation", int(round(UIKit.px(1.0))))
	title_panel.add_child(title_column)

	var step: Label = UIKit.display_label(STEP_TEXT, 32, Color(0.08, 0.42, 0.40))
	step.name = "StepLabel"
	step.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	step.add_theme_font_size_override("font_size", 20 if _compact() else _fs(32, 22, 25))
	step.add_theme_constant_override("outline_size", 0)
	title_column.add_child(step)

	var title: Label = UIKit.body_medium_label(SUBTITLE_TEXT, 17, true, false)
	title.name = "SubtitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 12 if _compact() else _fs(17, 13, 14))
	title.add_theme_color_override("font_color", Color(0.08, 0.42, 0.40))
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
	panel.custom_minimum_size = Vector2(UIKit.px(480.0 if _portrait() else 980.0), 0.0)
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.92), Color(0.16, 0.55, 0.52), 24)
	box.set_border_width_all(4)
	box.content_margin_left = UIKit.px(22.0)
	box.content_margin_right = UIKit.px(22.0)
	box.content_margin_top = UIKit.px(8.0)
	box.content_margin_bottom = UIKit.px(8.0)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.24)
	box.shadow_size = 8
	box.shadow_offset = Vector2(0.0, 4.0)
	panel.add_theme_stylebox_override("panel", box)
	centre.add_child(panel)

	var column: VBoxContainer = VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	panel.add_child(column)

	# The persistent header already carries the session plaque, STEP 3 -
	# SIMULATE and its subtitle on every screen, so the card opens straight on
	# the activity title and a short invitation instead of repeating them.
	var title: Label = UIKit.display_label(TITLE_TEXT.to_upper(), 30, WQColors.WOOD_DARK)
	title.name = "IntroTitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", _fs(30, 23, 26))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)

	var tagline: Label = UIKit.body_medium_label("Help return the lost purse to its owner!", 20, true, false)
	tagline.name = "IntroSubtitleLabel"
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tagline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tagline.add_theme_font_size_override("font_size", _fs(20, 16, 17))
	tagline.add_theme_color_override("font_color", Color(0.08, 0.42, 0.40))
	tagline.add_theme_constant_override("outline_size", 0)
	column.add_child(tagline)

	# Body in two columns on landscape (story + target words on the left, how
	# to play on the right) so the whole introduction -- START button included
	# -- fits the 720p screen without scrolling. Portrait stacks the columns.
	var body_row: BoxContainer = VBoxContainer.new() if _portrait() else HBoxContainer.new()
	body_row.name = "IntroBodyRow"
	body_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_row.add_theme_constant_override("separation", int(round(UIKit.px(16.0))))
	column.add_child(body_row)

	var left_column: VBoxContainer = VBoxContainer.new()
	left_column.name = "IntroLeftColumn"
	left_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_column.size_flags_stretch_ratio = 1.3
	left_column.add_theme_constant_override("separation", int(round(UIKit.px(7.0))))
	body_row.add_child(left_column)

	var right_column: VBoxContainer = VBoxContainer.new()
	right_column.name = "IntroInstructionsColumn"
	right_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_column.size_flags_stretch_ratio = 1.0
	right_column.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	body_row.add_child(right_column)

	# The Lost Purse story is the hero of the card: large heading, large body
	# text, and a prominent speaker that reads the whole story aloud.
	var story_panel: PanelContainer = PanelContainer.new()
	story_panel.name = "StoryPanel"
	story_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var story_box: StyleBoxFlat = _flat_box(Color(0.93, 0.97, 0.94), Color(0.16, 0.55, 0.52), 14)
	story_box.set_border_width_all(2)
	story_box.content_margin_left = UIKit.px(14.0)
	story_box.content_margin_right = UIKit.px(14.0)
	story_box.content_margin_top = UIKit.px(8.0)
	story_box.content_margin_bottom = UIKit.px(8.0)
	story_panel.add_theme_stylebox_override("panel", story_box)
	var story_column: VBoxContainer = VBoxContainer.new()
	story_column.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	story_panel.add_child(story_column)

	var story_title: Label = UIKit.display_label(_passage_title(), 28, Color(0.08, 0.42, 0.40))
	story_title.name = "StoryTitleLabel"
	story_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	story_title.add_theme_font_size_override("font_size", _fs(28, 21, 23))
	story_title.add_theme_constant_override("outline_size", 0)
	story_column.add_child(story_title)

	var passage: Label = UIKit.body_medium_label(_passage_text(), 22, true, true)
	passage.name = "PassageText"
	passage.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	passage.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	passage.add_theme_font_size_override("font_size", _fs(22, 17, 19))
	passage.add_theme_color_override("font_color", WQColors.INK)
	passage.add_theme_constant_override("outline_size", 0)
	story_column.add_child(passage)

	var listen_row: HBoxContainer = HBoxContainer.new()
	listen_row.alignment = BoxContainer.ALIGNMENT_CENTER
	listen_row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	story_column.add_child(listen_row)

	_speaker_button = Button.new()
	_speaker_button.name = "IntroSpeakerButton"
	_speaker_button.focus_mode = Control.FOCUS_NONE
	_speaker_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_speaker_button.icon = ArtLibrary.UI_ACTIVITY_SOUND
	_speaker_button.expand_icon = true
	var speaker_side: float = maxf(UIKit.px(88.0), 88.0)
	_speaker_button.custom_minimum_size = Vector2(speaker_side, speaker_side)
	_speaker_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_speaker_button.tooltip_text = "Hear the story"
	_speaker_button.add_theme_constant_override("icon_max_width", int(round(UIKit.px(58.0))))
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		_speaker_button.add_theme_stylebox_override(state, _speaker_box(state))
	_speaker_button.pressed.connect(_on_intro_speaker_pressed)
	listen_row.add_child(_speaker_button)

	var listen_hint: Label = UIKit.body_medium_label("Tap the speaker to hear the story.", 16, true, true)
	listen_hint.name = "IntroListenHint"
	listen_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	listen_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	listen_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	listen_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	listen_hint.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	listen_hint.add_theme_color_override("font_color", WQColors.INK)
	listen_hint.add_theme_constant_override("outline_size", 0)
	listen_row.add_child(listen_hint)
	left_column.add_child(story_panel)

	left_column.add_child(_chip_group("TargetWordsTitle", "Our five target words:", TARGET_WORDS,
		Color(1.0, 0.88, 0.44), Color(0.62, 0.40, 0.08), "TargetWord"))

	var how_title: Label = UIKit.display_label("How to play:", 20, Color(0.08, 0.42, 0.40))
	how_title.name = "IntroInstructionsTitle"
	how_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	how_title.add_theme_font_size_override("font_size", _fs(20, 16, 17))
	how_title.add_theme_constant_override("outline_size", 0)
	right_column.add_child(how_title)

	var rows: VBoxContainer = VBoxContainer.new()
	rows.name = "InstructionRows"
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	right_column.add_child(rows)
	for index: int in INSTRUCTIONS.size():
		var colour: Color = INSTRUCTION_COLORS[index % INSTRUCTION_COLORS.size()]
		rows.add_child(_instruction_row(index + 1, INSTRUCTIONS[index], colour, 19))

	# The challenge sits in one full-width bar under the body columns, so it
	# never squeezes the story column.
	var challenge_panel: PanelContainer = PanelContainer.new()
	challenge_panel.name = "ChallengePanel"
	challenge_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var challenge_box: StyleBoxFlat = _flat_box(Color(1.0, 0.93, 0.62), Color(0.82, 0.56, 0.12), 14)
	challenge_box.set_border_width_all(2)
	challenge_box.content_margin_left = UIKit.px(12.0)
	challenge_box.content_margin_right = UIKit.px(12.0)
	challenge_box.content_margin_top = UIKit.px(6.0)
	challenge_box.content_margin_bottom = UIKit.px(7.0)
	challenge_panel.add_theme_stylebox_override("panel", challenge_box)

	var challenge_row: HBoxContainer = HBoxContainer.new()
	challenge_row.alignment = BoxContainer.ALIGNMENT_CENTER
	challenge_row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	challenge_panel.add_child(challenge_row)

	var challenge_heading: Label = UIKit.display_label("Challenge:", 18, WQColors.WOOD_DARK)
	challenge_heading.name = "ChallengeLabel"
	challenge_heading.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	challenge_heading.add_theme_font_size_override("font_size", _fs(18, 15, 16))
	challenge_heading.add_theme_constant_override("outline_size", 0)
	challenge_row.add_child(challenge_heading)

	var challenge_text: Label = UIKit.body_medium_label(CHALLENGE_TEXT, 19, true, true)
	challenge_text.name = "ChallengeText"
	challenge_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	challenge_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	challenge_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	challenge_text.add_theme_font_size_override("font_size", _fs(19, 15, 17))
	challenge_text.add_theme_color_override("font_color", WQColors.INK)
	challenge_text.add_theme_constant_override("outline_size", 0)
	challenge_row.add_child(challenge_text)
	column.add_child(challenge_panel)

	var start: Button = _pill_button("START STORY HUNT", true, Vector2(360.0, 88.0))
	start.name = "StartButton"
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start.add_theme_font_size_override("font_size", _fs(24, 18, 20))
	start.tooltip_text = "Start the Libuacan Community Story Hunt"
	start.pressed.connect(_on_start_pressed)
	column.add_child(start)
	return centre



func _chip_group(title_name: String, title_text: String, words: Array[String],
		fill: Color, edge: Color, chip_prefix: String) -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))

	var title: Label = UIKit.body_medium_label(title_text, 17, true, true)
	title.name = title_name
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", _fs(17, 14, 15))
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
	var label: Label = UIKit.display_label(text, 20, WQColors.INK)
	label.name = node_name + "Label"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", _fs(20, 16, 17))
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
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", _fs(base_size, 15, 17))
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
	row.add_child(_build_guide_flank())

	var main: VBoxContainer = VBoxContainer.new()
	main.name = "MainColumn"
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	main.add_child(_build_mission_board())
	row.add_child(main)
	return row


## Transparent layout reserve for the guide: the column of air beside the board
## where the presentation viewport's Player3D rig stands (LibuacanWordCards
## precedent). Hidden when compact or portrait, where it would squeeze the board.
func _build_guide_flank() -> Control:
	var holder: Control = Control.new()
	holder.name = "GuideFlank"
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
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.91), Color(0.16, 0.55, 0.52), 18)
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
	var title: Label = UIKit.display_label("Instructions:", 17, Color(0.08, 0.42, 0.40))
	title.name = "PanelInstructionsTitle"
	title.add_theme_font_size_override("font_size", _fs(17, 14, 15))
	title.add_theme_constant_override("outline_size", 0)
	title_row.add_child(title)
	title_row.add_child(ArtLibrary.sprite(ArtLibrary.UI_FOLIAGE,
		Vector2(UIKit.px(38.0), UIKit.px(20.0))))

	# Portrait stacks the panel above the board; a collapsed toggle keeps the
	# answers reachable without scrolling on a tall narrow screen. Landscape
	# always shows the full panel (the reference layout).
	if _portrait():
		var toggle_text: String = "Hide instructions" if instructions_expanded else "Show instructions"
		var toggle: Button = _pill_button(toggle_text, false, Vector2(220.0, 88.0))
		toggle.name = "InstructionsToggleButton"
		toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		toggle.add_theme_font_size_override("font_size", _fs(16, 14, 15))
		toggle.tooltip_text = "Show or hide the instructions"
		toggle.pressed.connect(_on_instructions_toggle_pressed)
		column.add_child(toggle)

	var body: VBoxContainer = VBoxContainer.new()
	body.name = "InstructionsBody"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	body.visible = not _portrait() or instructions_expanded
	column.add_child(body)

	var rows: VBoxContainer = VBoxContainer.new()
	rows.name = "PanelInstructionRows"
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	body.add_child(rows)
	for index: int in PANEL_INSTRUCTIONS.size():
		rows.add_child(_instruction_row(index + 1, PANEL_INSTRUCTIONS[index],
			INSTRUCTION_COLORS[index % INSTRUCTION_COLORS.size()], 17))
	return panel


## The lost purse as a real 3D story object in its own tiny transparent
## SubViewport inside the sentence card (the Libuacan spring backdrop behind the
## board is untouched). Built only on find items in landscape (the caller gates
## it), so the sentence always keeps the room it needs.
func _build_purse_picture() -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	column.name = "PursePictureColumn"
	column.custom_minimum_size = Vector2(UIKit.px(150.0), 0.0)
	column.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var frame: PanelContainer = PanelContainer.new()
	frame.name = "PursePictureFrame"
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.custom_minimum_size = Vector2(0.0, UIKit.px(_lv(118.0, 96.0, 104.0)))
	var frame_box: StyleBoxFlat = _flat_box(Color(0.62, 0.86, 0.88), Color(0.62, 0.40, 0.08), 14)
	frame_box.set_border_width_all(3)
	frame_box.content_margin_left = UIKit.px(4.0)
	frame_box.content_margin_right = UIKit.px(4.0)
	frame_box.content_margin_top = UIKit.px(4.0)
	frame_box.content_margin_bottom = UIKit.px(4.0)
	frame.add_theme_stylebox_override("panel", frame_box)
	column.add_child(frame)

	var container: SubViewportContainer = SubViewportContainer.new()
	container.name = "PursePicture"
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_child(container)

	var viewport: SubViewport = SubViewport.new()
	viewport.name = "PurseViewport"
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.handle_input_locally = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.size = Vector2i(300, 236)
	container.add_child(viewport)

	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.74, 0.81, 0.90)
	env.ambient_light_energy = 0.8
	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.name = "PurseWorldEnvironment"
	world_env.environment = env
	viewport.add_child(world_env)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.name = "PurseSun"
	sun.rotation_degrees = Vector3(-52.0, -38.0, 0.0)
	sun.light_energy = 0.85
	sun.shadow_enabled = false
	viewport.add_child(sun)

	var fill: DirectionalLight3D = DirectionalLight3D.new()
	fill.name = "PurseFill"
	fill.rotation_degrees = Vector3(-18.0, 140.0, 0.0)
	fill.light_energy = 0.32
	fill.light_color = Color(0.88, 0.95, 1.0)
	fill.shadow_enabled = false
	viewport.add_child(fill)

	var root: Node3D = Node3D.new()
	root.name = "LostPurse"
	viewport.add_child(root)
	_build_purse_object(root)

	var camera: Camera3D = Camera3D.new()
	camera.name = "PurseCamera"
	camera.fov = 42.0
	camera.near = 0.05
	camera.far = 10.0
	camera.look_at_from_position(Vector3(0.34, 0.40, 0.88), Vector3(0.0, 0.25, 0.0), Vector3.UP)
	camera.current = true
	viewport.add_child(camera)

	var caption: PanelContainer = PanelContainer.new()
	caption.name = "PursePictureCaption"
	caption.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	caption.add_theme_stylebox_override("panel", _plaque_box(
		Color(0.85, 0.38, 0.55), Color(0.55, 0.20, 0.35), 9))
	var caption_label: Label = UIKit.display_label("THE LOST PURSE", 11, Color(1.0, 0.98, 0.90))
	caption_label.name = "PursePictureCaptionLabel"
	caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption_label.add_theme_font_size_override("font_size", _fs(11, 10, 10))
	caption_label.add_theme_constant_override("outline_size", 0)
	caption.add_child(caption_label)
	column.add_child(caption)
	return column


## Puts the story object on the purse root: a procedural low-poly purse (the
## Sari-Sari diorama pattern, in the story's pink/gold with water drops) on a
## soft contact shadow. A verified external model (Poly Pizza "Purse", CC BY
## 3.0) was evaluated first and rejected on proportions alone: its long
## shoulder strap renders small or cropped in this frame at every framing,
## while the procedural purse fills the card by design.
func _build_purse_object(root: Node3D) -> void:
	_add_purse_contact_shadow(root)
	_build_purse_procedural(root)


## The story purse, built like the Sari-Sari Return-the-Purse diorama purse
## (flat low-poly boxes) plus the story cues: a gold clasp and water drops,
## because the purse was wet.
func _build_purse_procedural(root: Node3D) -> void:
	var pink: Material = WorldBuildingKit.flat_material(Color(0.94, 0.45, 0.62))
	var pale: Material = WorldBuildingKit.flat_material(Color(0.98, 0.68, 0.78))
	_purse_box(root, "LostPurseBody", Vector3(0.0, 0.14, 0.0), Vector3(0.38, 0.28, 0.15), pink)
	_purse_box(root, "LostPurseFlap", Vector3(0.0, 0.32, 0.0), Vector3(0.40, 0.10, 0.17), pale)
	_purse_box(root, "LostPurseHandleTop", Vector3(0.0, 0.49, 0.0), Vector3(0.26, 0.05, 0.05), pink)
	_purse_box(root, "LostPurseHandleSideL", Vector3(-0.11, 0.41, 0.0), Vector3(0.05, 0.16, 0.05), pink)
	_purse_box(root, "LostPurseHandleSideR", Vector3(0.11, 0.41, 0.0), Vector3(0.05, 0.16, 0.05), pink)
	_purse_sphere(root, "LostPurseClasp", Vector3(0.0, 0.24, 0.09), 0.035, WorldBuildingKit.flat_material(Color(0.95, 0.75, 0.25)))
	var drop_mat: Material = WorldBuildingKit.flat_material(Color(0.55, 0.85, 0.95))
	_purse_sphere(root, "LostPurseDrop1", Vector3(-0.10, 0.10, 0.085), 0.022, drop_mat)
	_purse_sphere(root, "LostPurseDrop2", Vector3(0.08, 0.08, 0.085), 0.018, drop_mat)
	_purse_sphere(root, "LostPurseDrop3", Vector3(0.12, 0.16, 0.085), 0.015, drop_mat)


func _purse_box(parent: Node3D, node_name: String, centre: Vector3, box_size: Vector3, material: Material) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = box_size
	mi.mesh = mesh
	mi.material_override = material
	mi.position = centre
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _purse_sphere(parent: Node3D, node_name: String, centre: Vector3, radius: float, material: Material) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 8
	mi.mesh = mesh
	mi.material_override = material
	mi.position = centre
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _add_purse_contact_shadow(parent: Node3D) -> void:
	var disc: MeshInstance3D = MeshInstance3D.new()
	disc.name = "LostPurseContactShadow"
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = 0.28
	mesh.bottom_radius = 0.28
	mesh.height = 0.012
	mesh.radial_segments = 24
	disc.mesh = mesh
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.07, 0.03, 0.26)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc.material_override = mat
	disc.position = Vector3(0.0, 0.006, 0.0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(disc)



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
	column.add_theme_constant_override("separation", int(round(UIKit.px(_lv(6.0, 6.0, 8.0)))))
	inset.add_child(column)

	column.add_child(_build_prompt_row())
	column.add_child(_build_sentence_panel())
	if str(_current_item().get("section", "")) == "story_sequence":
		column.add_child(_build_sequence_strip())
	column.add_child(_build_choices_row())

	column.add_child(_build_feedback_banner())
	column.add_child(_build_footer())
	return board


## Strong answer feedback in a reserved-height banner slot (same position every
## state, so the board never jumps): badge glyph + headline + the detail line.
## Idle shows an empty transparent slot; verdicts dress it green or coral.
## Presentation only -- the retry/scoring rules behind it are unchanged.
func _build_feedback_banner() -> Control:
	var banner: PanelContainer = PanelContainer.new()
	banner.name = "FeedbackBanner"
	banner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	banner.custom_minimum_size = Vector2(0.0, UIKit.px(_lv(84.0, 76.0, 112.0)))
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_feedback_banner = banner

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "FeedbackBannerRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_child(row)

	_feedback_badge = PanelContainer.new()
	_feedback_badge.name = "FeedbackBadge"
	_feedback_badge.custom_minimum_size = Vector2(UIKit.px(40.0), UIKit.px(40.0))
	_feedback_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feedback_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_feedback_badge.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	row.add_child(_feedback_badge)

	_feedback_badge_label = UIKit.display_label("", 24, Color(1.0, 0.99, 0.94))
	_feedback_badge_label.name = "FeedbackBadgeLabel"
	_feedback_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_feedback_badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feedback_badge_label.add_theme_font_size_override("font_size", _fs(24, 20, 20))
	_feedback_badge_label.add_theme_constant_override("outline_size", 0)
	_feedback_badge.add_child(_feedback_badge_label)

	var text_column: VBoxContainer = VBoxContainer.new()
	text_column.name = "FeedbackBannerText"
	text_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_column.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	text_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text_column)

	_feedback_headline = UIKit.display_label("", 22, WQColors.GREEN_DEEP)
	_feedback_headline.name = "FeedbackHeadline"
	_feedback_headline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_headline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feedback_headline.add_theme_font_size_override("font_size", _fs(22, 18, 19))
	_feedback_headline.add_theme_constant_override("outline_size", 0)
	text_column.add_child(_feedback_headline)

	_feedback_label = UIKit.body_medium_label("", 20, true, true)
	_feedback_label.name = "FeedbackLabel"
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feedback_label.add_theme_font_size_override("font_size", _fs(20, 16, 17))
	_feedback_label.add_theme_constant_override("outline_size", 0)
	text_column.add_child(_feedback_label)

	if answered:
		_show_feedback_banner(true)
	elif not _wrong_feedback.is_empty():
		_show_feedback_banner(false)
	return banner


## Dresses the reserved banner for one verdict and fills its texts. The detail
## line keeps the established wording (_feedback_text/_wrong_feedback) verbatim.
func _show_feedback_banner(correct: bool) -> void:
	if _feedback_banner == null or not is_instance_valid(_feedback_banner):
		return
	var box: StyleBoxFlat = _flat_box(
		WQColors.GREEN_LIGHT if correct else WQColors.CORAL,
		WQColors.GREEN_DEEP if correct else WQColors.CORAL_EDGE, 14)
	box.set_border_width_all(4)
	box.content_margin_left = UIKit.px(12.0)
	box.content_margin_right = UIKit.px(12.0)
	box.content_margin_top = UIKit.px(5.0)
	box.content_margin_bottom = UIKit.px(5.0)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.24)
	box.shadow_size = 4
	box.shadow_offset = Vector2(0.0, 3.0)
	_feedback_banner.add_theme_stylebox_override("panel", box)
	if _feedback_headline != null and is_instance_valid(_feedback_headline):
		_feedback_headline.text = "EXCELLENT! CORRECT ANSWER!" if correct else "NOT QUITE! TRY AGAIN!"
		_feedback_headline.add_theme_color_override("font_color",
			WQColors.GREEN_DEEP if correct else Color(0.72, 0.18, 0.16))
	if _feedback_label != null and is_instance_valid(_feedback_label):
		_feedback_label.text = _feedback_text() if correct else _wrong_feedback
		_feedback_label.add_theme_color_override("font_color",
			Color(0.16, 0.48, 0.18) if correct else Color(0.72, 0.18, 0.16))
	if _feedback_badge != null and is_instance_valid(_feedback_badge):
		var badge_fill: Color = WQColors.GREEN_DEEP if correct else WQColors.CORAL_EDGE
		var badge_box: StyleBoxFlat = _flat_box(badge_fill, badge_fill, 20)
		badge_box.set_border_width_all(2)
		_feedback_badge.add_theme_stylebox_override("panel", badge_box)
	if _feedback_badge_label != null and is_instance_valid(_feedback_badge_label):
		_feedback_badge_label.text = "✓" if correct else "✕"


## One gentle pop-in on a fresh correct verdict (deferred so layout has settled).
## Resize rebuilds never call this, so the pop never replays.
func _pop_feedback_banner() -> void:
	if _feedback_banner == null or not is_instance_valid(_feedback_banner):
		return
	if _feedback_tween != null and _feedback_tween.is_valid():
		_feedback_tween.kill()
	_feedback_banner.pivot_offset = _feedback_banner.size * 0.5
	_feedback_banner.scale = Vector2(0.92, 0.92)
	_feedback_tween = create_tween()
	_feedback_tween.tween_property(_feedback_banner, "scale", Vector2.ONE, 0.22) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Brief side-to-side shake on the spent wrong choice (position only, so it never
## fights PressFeedback's scale tween). Local tween dies with the button.
func _shake_choice(word: String) -> void:
	for index: int in _choice_buttons.size():
		if _norm(_choice_words[index]) == _norm(word):
			var button: Button = _choice_buttons[index]
			if button == null or not is_instance_valid(button):
				return
			var origin: float = button.position.x
			var shake: float = UIKit.px(5.0)
			var tween: Tween = button.create_tween()
			tween.tween_property(button, "position:x", origin + shake, 0.06)
			tween.tween_property(button, "position:x", origin - shake, 0.10)
			tween.tween_property(button, "position:x", origin, 0.08)
			return


## The yellow instruction sign for the current story section.
func _prompt_text_for(item: Dictionary) -> String:
	match str(item.get("section", "")):
		"find_the_word":
			return "Read the sentence and tap the correct word."
		"understand_the_story":
			return "Read the question and tap the correct answer."
		"story_sequence":
			return "Put the story events in order: first, next, last."
		"solve_the_mystery":
			return "Solve the mystery! Read the question and tap the correct answer."
		"final_challenge":
			return "Final Challenge! Which sentence uses AND?"
	return "Read the sentence and tap the correct word."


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
	var speaker_side: float = maxf(UIKit.px(_lv(88.0, 74.0, 80.0)), 88.0)
	_speaker_button.custom_minimum_size = Vector2(speaker_side, speaker_side)
	_speaker_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_speaker_button.tooltip_text = "Hear the sentence" if _is_find(_current_item()) else "Hear the question"
	_speaker_button.add_theme_constant_override("icon_max_width",
		int(round(UIKit.px(_lv(66.0, 52.0, 58.0)))))
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		_speaker_button.add_theme_stylebox_override(state, _speaker_box(state))
	_speaker_button.pressed.connect(_on_speaker_pressed)
	row.add_child(_speaker_button)
	return row


## The cream card: find items show the sentence token by token with the missing
## word as a highlighted blank (and the lost purse beside it, landscape only);
## question items show the question plus the story sentence it draws on.
func _build_sentence_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "SentencePanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(0.0, UIKit.px(_lv(76.0, 76.0, 88.0)))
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
	accent.color = Color(0.16, 0.55, 0.52)
	accent.custom_minimum_size = Vector2(UIKit.px(4.0), 0.0)
	accent.size_flags_vertical = Control.SIZE_EXPAND_FILL
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(accent)

	var item: Dictionary = _current_item()
	if _is_find(item):
		_sentence_tokens = HFlowContainer.new()
		_sentence_tokens.name = "SentenceTokens"
		_sentence_tokens.alignment = FlowContainer.ALIGNMENT_CENTER
		_sentence_tokens.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_sentence_tokens.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_sentence_tokens.add_theme_constant_override("h_separation", int(round(UIKit.px(4.0))))
		_sentence_tokens.add_theme_constant_override("v_separation", int(round(UIKit.px(3.0))))
		row.add_child(_sentence_tokens)
		_refresh_sentence()
		if not _compact() and not _portrait():
			row.add_child(_build_purse_picture())
	else:
		var column: VBoxContainer = VBoxContainer.new()
		column.name = "QuestionColumn"
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.size_flags_vertical = Control.SIZE_EXPAND_FILL
		column.alignment = BoxContainer.ALIGNMENT_CENTER
		column.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
		row.add_child(column)

		_question_label = UIKit.display_label(str(item.get("question", "")), 27, WQColors.INK)
		_question_label.name = "QuestionLabel"
		_question_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_question_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_question_label.add_theme_font_size_override("font_size", _fs(27, 22, 24))
		_question_label.add_theme_constant_override("outline_size", 0)
		column.add_child(_question_label)

		if STORY_HINTS.has(item_index):
			_story_hint_label = UIKit.body_medium_label("Story: %s" % str(STORY_HINTS[item_index]), 16, true, true)
			_story_hint_label.name = "StoryHintLabel"
			_story_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_story_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_story_hint_label.add_theme_font_size_override("font_size", _fs(16, 13, 14))
			_story_hint_label.add_theme_color_override("font_color", WQColors.INK_SOFT)
			_story_hint_label.add_theme_constant_override("outline_size", 0)
			column.add_child(_story_hint_label)
	return panel


## Supplemental sequence aid for items 13-15: the three story events in order,
## lighting up as each sequence question is answered correctly. Unscored beyond
## the supplied questions themselves; nothing here can be tapped.
func _build_sequence_strip() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "SequenceStrip"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sequence_nodes.clear()
	for index: int in SEQUENCE_EVENTS.size():
		var lit: bool = index < sequence_progress
		var node: PanelContainer = PanelContainer.new()
		node.name = "SequenceNode%d" % (index + 1)
		node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		node.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		node.custom_minimum_size = Vector2(0.0, UIKit.px(58.0))
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fill: Color = Color(0.78, 0.93, 0.76) if lit else Color(1.0, 0.99, 0.93)
		var edge: Color = Color(0.16, 0.45, 0.16) if lit else Color(0.62, 0.40, 0.08)
		var node_box: StyleBoxFlat = _flat_box(fill, edge, 12)
		node_box.set_border_width_all(3)
		node_box.content_margin_left = UIKit.px(8.0)
		node_box.content_margin_right = UIKit.px(8.0)
		node_box.content_margin_top = UIKit.px(5.0)
		node_box.content_margin_bottom = UIKit.px(6.0)
		node.add_theme_stylebox_override("panel", node_box)

		var inner: HBoxContainer = HBoxContainer.new()
		inner.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		node.add_child(inner)

		var badge: PanelContainer = PanelContainer.new()
		badge.name = "SequenceBadge%d" % (index + 1)
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var badge_side: float = maxf(UIKit.px(26.0), 24.0)
		badge.custom_minimum_size = Vector2(badge_side, badge_side)
		var badge_colour: Color = Color(0.30, 0.68, 0.36) if lit else Color(0.62, 0.40, 0.08)
		var badge_box: StyleBoxFlat = _flat_box(badge_colour, badge_colour.darkened(0.28), int(round(badge_side * 0.5)))
		badge_box.set_border_width_all(2)
		badge.add_theme_stylebox_override("panel", badge_box)
		var number_label: Label = UIKit.display_label(str(index + 1), 14, Color(1.0, 0.99, 0.94))
		number_label.name = "SequenceNumber%d" % (index + 1)
		number_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		number_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		number_label.add_theme_font_size_override("font_size", _fs(14, 12, 12))
		number_label.add_theme_constant_override("outline_size", 0)
		badge.add_child(number_label)
		inner.add_child(badge)

		var label: Label = UIKit.body_medium_label(SEQUENCE_EVENTS[index], 15, true, true)
		label.name = "SequenceLabel%d" % (index + 1)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override("font_size", _fs(15, 13, 14))
		label.add_theme_color_override("font_color", WQColors.INK)
		label.add_theme_constant_override("outline_size", 0)
		inner.add_child(label)

		row.add_child(node)
		_sequence_nodes.append(node)
		if index < SEQUENCE_EVENTS.size() - 1:
			var arrow: Label = UIKit.display_label(">", 22, WQColors.WOOD_DARK)
			arrow.name = "SequenceArrow%d" % (index + 1)
			arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
			arrow.add_theme_font_size_override("font_size", _fs(22, 17, 19))
			arrow.add_theme_constant_override("outline_size", 0)
			row.add_child(arrow)
	return row


func _build_choices_row() -> Control:
	var item: Dictionary = _current_item()
	var choices: Array = item.get("choices", []) as Array
	_choice_buttons.clear()
	_choice_words.clear()
	_choice_fills.clear()

	# Landscape lays question choices three-across (like find items) so the
	# whole board -- feedback and NEXT included -- fits the viewport height
	# without scrolling; narrow portrait stacks them full-width instead.
	var row: BoxContainer
	if _is_find(item) or not _portrait():
		row = HBoxContainer.new()
	else:
		row = VBoxContainer.new()
	row.name = "ChoicesRow"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))

	var letters: Array[String] = ["A", "B", "C"]
	for index: int in choices.size():
		var word: String = str(choices[index])
		var fill: Color = CHOICE_FILLS[index % CHOICE_FILLS.size()]
		if _is_find(item):
			row.add_child(_build_choice_button(word, fill))
		else:
			row.add_child(_build_question_choice_button(word, letters[index % letters.size()], fill))
		_choice_words.append(word)
		_choice_fills.append(fill)
	if answered:
		_apply_locked_choices()
	else:
		_apply_spent_choices()
	if not _is_find(item):
		_sync_question_pill_heights()
	return row


func _build_choice_button(word: String, fill: Color) -> Button:
	var button: Button = Button.new()
	button.name = "Choice_%s" % _norm(word)
	button.text = word
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(
		maxf(UIKit.px(150.0), 88.0), maxf(UIKit.px(_lv(96.0, 88.0, 88.0)), 88.0))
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


## One lettered answer pill for a comprehension/sequence/mystery question. The
## option letter is its own dark badge element and the stored answer text is
## shown verbatim beside it -- the letter is generated here, exactly once, and
## never written into the text (answers like "A purse" keep their article).
func _build_question_choice_button(word: String, letter: String, fill: Color) -> Button:
	var button: Button = Button.new()
	button.name = "Choice%s" % letter
	button.text = ""
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.clip_text = false
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(
		maxf(UIKit.px(150.0), 88.0), maxf(UIKit.px(88.0), 88.0))
	button.tooltip_text = "Choose answer %s" % letter
	_paint_choice(button, fill, "normal")
	button.pressed.connect(_on_choice_pressed.bind(word))

	var margin: MarginContainer = MarginContainer.new()
	margin.name = "ChoiceMargin"
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(margin)
	margin.add_theme_constant_override("margin_left", int(round(UIKit.px(10.0))))
	margin.add_theme_constant_override("margin_right", int(round(UIKit.px(10.0))))
	margin.add_theme_constant_override("margin_top", int(round(UIKit.px(6.0))))
	margin.add_theme_constant_override("margin_bottom", int(round(UIKit.px(6.0))))
	button.add_child(margin)

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "ChoiceRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	margin.add_child(row)

	var badge: PanelContainer = PanelContainer.new()
	badge.name = "ChoiceBadge_%s" % letter
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var badge_side: float = maxf(UIKit.px(44.0), 44.0)
	badge.custom_minimum_size = Vector2(badge_side, badge_side)
	var badge_box: StyleBoxFlat = _flat_box(CHOICE_EDGE, CHOICE_EDGE.darkened(0.3), int(round(badge_side * 0.5)))
	badge_box.set_border_width_all(3)
	badge.add_theme_stylebox_override("panel", badge_box)
	var letter_label: Label = UIKit.display_label(letter, 22, Color(1.0, 0.99, 0.94))
	letter_label.name = "ChoiceLetter_%s" % letter
	letter_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	letter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letter_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	letter_label.add_theme_font_size_override("font_size", _fs(22, 18, 20))
	letter_label.add_theme_constant_override("outline_size", 0)
	badge.add_child(letter_label)
	row.add_child(badge)

	var answer_label: Label = UIKit.body_medium_label(word, 21, true, true)
	answer_label.name = "ChoiceText_%s" % letter
	answer_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	answer_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	answer_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	answer_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	answer_label.add_theme_font_size_override("font_size", _fs(21, 17, 19))
	answer_label.add_theme_color_override("font_color", WQColors.INK)
	answer_label.add_theme_constant_override("outline_size", 0)
	row.add_child(answer_label)

	PressFeedback.attach(button, 16, false)
	_choice_buttons.append(button)
	return button


## After layout settles, grows each question pill to fit its wrapped answer text
## at the width the row actually allocated (floor stays 88px). Rebuild-safe:
## refs are re-read from _choice_buttons and stale nodes are skipped.
func _sync_question_pill_heights() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree():
		return
	for button: Button in _choice_buttons:
		if button == null or not is_instance_valid(button):
			continue
		var answer_label: Label = null
		for node: Node in button.find_children("*", "Label", true, false):
			if (node as Label).name.begins_with("ChoiceText_"):
				answer_label = node as Label
				break
		if answer_label == null or answer_label.size.x < 10.0:
			continue
		var needed: float = answer_label.get_combined_minimum_size().y + UIKit.px(12.0) + 8.0
		var want: float = maxf(maxf(UIKit.px(88.0), 88.0), needed)
		if absf(button.custom_minimum_size.y - want) > 1.0:
			button.custom_minimum_size.y = want



func _build_footer() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "Footer"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))

	_audio_status = UIKit.body_medium_label(
		"Tap the speaker to hear the sentence." if _is_find(_current_item()) else "Tap the speaker to hear the question.",
		13, true, true)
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

	_next_button = _pill_button("NEXT", true, Vector2(190.0, 88.0))
	_next_button.name = "NextButton"
	_next_button.custom_minimum_size = Vector2(
		_next_button.custom_minimum_size.x, maxf(_next_button.custom_minimum_size.y, 88.0))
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

## Paints the sentence token by token. Before answering, the missing word is one
## continuous graphical underline (a thin gold line sized from the hidden word, no
## underscore glyphs); after answering, the completed sentence is shown with the
## inserted word in a green-highlighted label chip.
func _refresh_sentence() -> void:
	if _sentence_tokens == null or not is_instance_valid(_sentence_tokens):
		return
	for child: Node in _sentence_tokens.get_children():
		_sentence_tokens.remove_child(child)
		child.queue_free()
	var item: Dictionary = _current_item()
	if item.is_empty() or not _is_find(item):
		return
	var shown: String = displayed_sentence if answered and not displayed_sentence.is_empty() \
		else _blanked_sentence_for(item)
	var pieces: PackedStringArray = shown.split(" ", false)
	var target_index: int = _target_token_index(str(item.get("sentence", "")), str(item.get("target", "")))
	for piece_index: int in pieces.size():
		var token: String = pieces[piece_index]
		if token.contains(BLANK):
			_sentence_tokens.add_child(_build_blank_wrapper(token, item, piece_index, pieces.size()))
			continue
		var label: Label = Label.new()
		label.name = "Token%d" % piece_index
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_override("font", UIKit.font_display_face())
		label.add_theme_font_size_override("font_size", _fs(34, 26, 30))
		label.text = token if piece_index == pieces.size() - 1 else token + " "
		if answered and piece_index == target_index:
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


## The missing-word slot as one atomic flow item: optional punctuation edges, then
## a single continuous gold underline whose width is measured from the word
## that belongs there (capitalised at sentence start), clamped so short words get
## a short slot and long words a slightly wider one. No underscore glyphs anywhere:
## the string-level BLANK token still exists for speech/data, never for display.
func _build_blank_wrapper(token: String, item: Dictionary, piece_index: int, piece_count: int) -> Control:
	var wrapper: HBoxContainer = HBoxContainer.new()
	wrapper.name = "BlankToken"
	wrapper.add_theme_constant_override("separation", 0)
	wrapper.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var fs: int = _fs(34, 26, 30)
	var blank_at: int = token.find(BLANK)
	var prefix: String = token.substr(0, blank_at) if blank_at > 0 else ""
	var suffix: String = token.substr(blank_at + BLANK.length()) if blank_at >= 0 else ""
	if not prefix.is_empty():
		wrapper.add_child(_blank_edge_label(prefix, fs))

	var font: Font = UIKit.font_display_face()
	var measure_word: String = str(item.get("answer", ""))
	var target_index: int = _target_token_index(str(item.get("sentence", "")), str(item.get("target", "")))
	if target_index == 0 and not measure_word.is_empty():
		measure_word = measure_word.substr(0, 1).to_upper() + measure_word.substr(1)
	var word_w: float = 2.2 * float(fs)
	if font != null and not measure_word.is_empty():
		word_w = font.get_string_size(measure_word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs).x
	var blank_w: float = clampf(word_w + roundf(0.47 * float(fs)), 2.0 * float(fs), 3.35 * float(fs))
	var chip_h: float = ceilf(font.get_height(float(fs))) if font != null else ceilf(float(fs) * 1.3)

	var blank: BlankLine = BlankLine.new()
	blank.name = "BlankChip"
	blank.answer_text = measure_word
	blank.font = font
	blank.font_size = fs
	blank.line_thickness = clampf(0.12 * float(fs), 3.0, 4.0)
	blank.line_colour = WQColors.GOLD_EDGE
	blank.custom_minimum_size = Vector2(blank_w, chip_h)
	blank.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	blank.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrapper.add_child(blank)

	var tail: String = suffix + (" " if piece_index < piece_count - 1 else "")
	if not tail.is_empty():
		wrapper.add_child(_blank_edge_label(tail, fs))
	return wrapper


func _blank_edge_label(text: String, fs: int) -> Label:
	var label: Label = Label.new()
	label.name = "BlankEdge"
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", UIKit.font_display_face())
	label.add_theme_font_size_override("font_size", fs)
	label.add_theme_color_override("font_color", WQColors.INK)
	return label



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

func _reset_retry_state() -> void:
	tried_wrong = false
	wrong_choices.clear()
	_wrong_feedback = ""
	selected_word = ""
	last_correct = false
	displayed_sentence = ""


func _on_start_pressed() -> void:
	start_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	started = true
	item_index = 0
	answered = false
	sequence_progress = 0
	_reset_retry_state()
	_spoken_for_index = -1
	_rebuild()


func _on_instructions_toggle_pressed() -> void:
	instructions_expanded = not instructions_expanded
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	_rebuild()


func _on_intro_speaker_pressed() -> void:
	if started or completed:
		return
	speaker_press_count += 1
	_speak_text(_passage_text())


func _on_speaker_pressed() -> void:
	if completed or not started or items.is_empty():
		return
	speaker_press_count += 1
	_speak_text(_spoken_text())


## What the speaker reads: find items hear the blanked sentence before answering
## (the blank is read as "blank") and the completed sentence afterwards;
## questions hear the question, then the question with its correct answer.
func _spoken_text() -> String:
	var item: Dictionary = _current_item()
	if item.is_empty():
		return ""
	if _is_find(item):
		return _completed_sentence_for(item) if answered else _blanked_sentence_for(item)
	if answered:
		return "%s %s" % [str(item.get("question", "")), str(item.get("answer", ""))]
	return str(item.get("question", ""))


## Feedback for the answered (correct) state, read from the item's section.
func _feedback_text() -> String:
	var item: Dictionary = _current_item()
	if str(item.get("section", "")) == "final_challenge":
		return "Excellent! You found the words and solved the mystery!"
	var prefix: String = "That's correct!" if tried_wrong else "Excellent!"
	if _is_find(item):
		return "%s The sentence is now: %s" % [prefix, _completed_sentence_for(item)]
	return "%s The answer is: %s" % [prefix, str(item.get("answer", ""))]


## Gentle retry feedback: names the tap, never reveals the answer.
func _wrong_feedback_text(item: Dictionary, word: String) -> String:
	if _is_find(item):
		return "Try again! '%s' does not fit the blank. Listen once more and look at the sentence." % word
	match str(item.get("section", "")):
		"story_sequence":
			return "Try again! Think about what happened first, next, and last."
		"final_challenge":
			return "Try again! Look for the sentence that uses AND."
	return "Try again! Read the story sentence once more, then choose again."


## One tap on a live choice. Retry convention (this destination's LEARN/EXPLORE
## rules): a wrong tap spends only that choice and keeps the item open; a correct
## tap locks the item. Only a first-try correct tap scores.
func _on_choice_pressed(word: String) -> void:
	choice_press_count += 1
	if not started or completed or answered or items.is_empty():
		return
	var item: Dictionary = _current_item()
	if item.is_empty():
		return
	if wrong_choices.has(_norm(word)):
		return
	submission_count += 1
	var answer: String = str(item.get("answer", ""))
	if _norm(word) == _norm(answer):
		_on_correct_choice(item, word)
	else:
		_on_wrong_choice(item, word, answer)


func _on_correct_choice(item: Dictionary, word: String) -> void:
	answered = true
	selected_word = word
	last_correct = true
	if not tried_wrong:
		score += 1
	displayed_sentence = _completed_sentence_for(item)
	if str(item.get("section", "")) == "story_sequence":
		sequence_progress = maxi(sequence_progress, clampi(item_index - 11, 0, 3))
	_spoken_for_index = item_index
	_rebuild()
	call_deferred("_pop_feedback_banner")
	_refresh_header()
	Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
	_speak_text(_spoken_text())


func _on_wrong_choice(item: Dictionary, word: String, answer: String) -> void:
	selected_word = word
	if not tried_wrong:
		tried_wrong = true
		incorrect += 1
		var missed_entry: String = answer if _is_question(item) else _norm(answer)
		if not missed.has(missed_entry):
			missed.append(missed_entry)
	wrong_choices.append(_norm(word))
	_wrong_feedback = _wrong_feedback_text(item, word)
	_apply_wrong_choice(word)
	_show_feedback_banner(false)
	_shake_choice(word)
	_refresh_header()
	Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)


## Paints and disables the one spent choice, leaving the others live for a retry.
func _apply_wrong_choice(word: String) -> void:
	for index: int in _choice_buttons.size():
		if _norm(_choice_words[index]) == _norm(word):
			var button: Button = _choice_buttons[index]
			_paint_choice(button, _choice_fills[index], "wrong")
			button.disabled = true
			button.mouse_default_cursor_shape = Control.CURSOR_ARROW


## Repaints every spent choice after a rebuild kept the item open.
func _apply_spent_choices() -> void:
	for spent: String in wrong_choices:
		_apply_wrong_choice(spent)


## Paints the locked verdicts after a correct tap: the answer green, every spent
## wrong choice coral, everything else plain pastel. Also used on rebuild so a
## resized answered screen keeps its verdicts.
func _apply_locked_choices() -> void:
	var answer: String = _answer_word()
	for index: int in _choice_buttons.size():
		var button: Button = _choice_buttons[index]
		var choice: String = _choice_words[index]
		var fill: Color = _choice_fills[index]
		var kind: String = "plain"
		if _norm(choice) == _norm(answer):
			kind = "correct"
		elif wrong_choices.has(_norm(choice)):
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
	_reset_retry_state()
	_spoken_for_index = -1
	_rebuild()


# -----------------------------------------------------------------------------
# Audio: prompt on load (once per item), speaker replay, completed response
# after a correct answer. WordTrailAudio stops any previous utterance first, so
# speech never overlaps; a viewport resize never re-speaks the same item.
# -----------------------------------------------------------------------------

func _speak_prompt_if_needed() -> void:
	if not started or completed or items.is_empty():
		return
	if _spoken_for_index == item_index:
		return
	_spoken_for_index = item_index
	_speak_text(_spoken_text())


func _speak_text(text: String) -> void:
	if text.is_empty():
		return
	var spoken: String = text.replace("_____", "blank").replace("___", "blank").strip_edges()
	last_audio_request = text
	last_audio_ok = _speak_simulate(spoken)
	if _audio_status != null and is_instance_valid(_audio_status):
		if last_audio_ok:
			_audio_status.text = "Listen: %s" % spoken
		else:
			_audio_status.text = "Voice is not available here. Read it aloud together!"
	_pulse_speaker()


## SIMULATE narration voice policy: the female SIMULATE sentence bank first if a
## clip exists for this text, then a female-selected platform TTS voice (one
## consistent voice for the whole screen), then the shared WordTrailAudio path
## (recorded sentence, else the device voice) so the speaker is never dead while
## any voice exists on the device.
func _speak_simulate(text: String) -> bool:
	WordTrailAudio.stop()
	if Session1Audio.has_simulate_sentence(text):
		return AudioManager.play_voice(Session1Audio.simulate_sentence_stream(text))
	if WordTrailAudio.can_speak_female_sentence(text):
		return WordTrailAudio.speak_female_sentence(text)
	return WordTrailAudio.speak_sentence(text)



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

	var activity: Label = UIKit.display_label(TITLE_TEXT, 20, WQColors.WOOD_DARK)
	activity.name = "CompletionActivityTitle"
	activity.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	activity.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	activity.add_theme_font_size_override("font_size", _fs(20, 16, 17))
	activity.add_theme_constant_override("outline_size", 0)
	column.add_child(activity)

	var title: Label = UIKit.display_label("MISSION COMPLETED!", 40, Color(0.08, 0.42, 0.40))
	title.name = "CompletionTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", _fs(40, 28, 32))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)

	var message: Label = UIKit.body_medium_label(
		"Great job, Story Detective! You found the words and solved the mystery!", 17, true, true)
	message.name = "CompletionMessage"
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.add_theme_font_size_override("font_size", _fs(17, 14, 15))
	message.add_theme_color_override("font_color", WQColors.INK_SOFT)
	message.add_theme_constant_override("outline_size", 0)
	column.add_child(message)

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
		"Items to try again: %d" % incorrect, 18, true, true)
	incorrect_line.name = "CompletionIncorrect"
	incorrect_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	incorrect_line.add_theme_font_size_override("font_size", _fs(18, 14, 15))
	incorrect_line.add_theme_color_override("font_color", Color(0.72, 0.18, 0.16))
	incorrect_line.add_theme_constant_override("outline_size", 0)
	column.add_child(incorrect_line)

	if not missed.is_empty():
		var practice_words: Array[String] = []
		for entry: Variant in missed:
			practice_words.append(str(entry))
		var practice: Label = UIKit.body_medium_label(
			"Answers to practice: %s" % ", ".join(practice_words), 15, true, true)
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

	var back: Button = _pill_button("BACK TO LIBUACAN", true, Vector2(230.0, 56.0))
	back.name = "BackToLibuacanButton"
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
	sequence_progress = 0
	_reset_retry_state()
	submission_count = 0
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
		"The Libuacan story hunt could not be read. Please go back and try again.", 16, true, true)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	body.add_theme_color_override("font_color", WQColors.INK_SOFT)
	body.add_theme_constant_override("outline_size", 0)
	column.add_child(body)

	var back: Button = _pill_button("BACK TO LIBUACAN", true, Vector2(230.0, 52.0))
	back.name = "BackToLibuacanButton"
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
	box.content_margin_top = UIKit.px(7.0)
	box.content_margin_bottom = UIKit.px(7.0)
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
	box.content_margin_top = UIKit.px(5.0)
	box.content_margin_bottom = UIKit.px(5.0)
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
			width = 7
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

## A simple continuous missing-word underline: one thin gold line with rounded
## caps drawn at the text baseline (Gym Sentence Builder precedent). No fill, no
## glyphs -- the measured width comes from custom_minimum_size set by the factory.
class BlankLine extends Control:
	var answer_text: String = ""
	var font: Font = null
	var font_size: int = 34
	var line_thickness: float = 3.0
	var line_colour: Color = Color(0.82, 0.56, 0.12)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		if font == null or size.x < 2.0 or size.y < 2.0:
			return
		var fs: float = float(font_size)
		var full_height: float = font.get_height(fs)
		var baseline: float = maxf(0.0, (size.y - full_height) * 0.5) + font.get_ascent(fs) + 0.07 * fs
		var r: float = line_thickness * 0.5
		var y: float = baseline + r
		draw_line(Vector2(r, y), Vector2(size.x - r, y), line_colour, line_thickness, true)
		draw_circle(Vector2(r, y), r, line_colour)
		draw_circle(Vector2(size.x - r, y), r, line_colour)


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
