class_name SchoolWordPlay
extends Control
## SESSION 8 / MAGLAMBING INTEGRATED SCHOOL / Activity 4 - PLAY:
## Maglambing Word Quest Final Challenge.
##
## The FINAL PLAY activity of the Word Quest journey, opened from the School
## hub's PLAY card and hosted over the live 3D village by ActivityOverlay3D.
## It runs the authored 20-item final quest in `data/sessions/day_8_school.json`
## step4 `final_quest` (the generic step4 `parts` keep their three source
## example items for the in-screen renderer and its content test), in five
## mixed stages:
##    Stage 1 Listen and Choose      - 5 items (hear a word, tap it)
##    Stage 2 Find the Word          - 5 items (tap the word in a sentence)
##    Stage 3 Complete the Sentence  - 4 items (fill the blank line)
##    Stage 4 Read the Story         - 3 items (read a story chunk, tap its word)
##    Stage 5 Answer the Question    - 3 items (story comprehension)
##
## Scoring follows the Farm/Gym PLAY precedent: `score` counts items answered
## correctly on the FIRST attempt; a wrong tap locks only that choice/token,
## the item stays open, and the correct answer is never revealed early. Every
## item carries its target review word, so the final report's mastered /
## needs-practice lists come from actual first attempts per word (a word is
## mastered only when it was answered first-try correct at least once and
## never missed; reaching the end never marks a word mastered by itself).
##
## Completion is recorded exactly once through the production PLAY sequence:
##   GameState.record_word_trail_step("school", "step4", score, 20, missed)
##   GameState.record_attempt("school", score, 20)
##   GameState.record_competency("EN3VWK-I-1", score / 20)
##   GameState.save_progress()
## record_attempt() is the step4-only call that awards stars (via
## ProgressionService.stars_for_score), completes the School destination and
## finishes the journey. SIMULATE's word-trail recording is never duplicated.
## "Practice missed words" replays one listen-and-choose item per missed word
## WITHOUT recording again, so it can never duplicate completion or rewards.
## "Play again" starts a fresh run whose finish records a new attempt, while
## stored bests still only ever rise (GameState merge rules).
##
## Voice: ONE consistent Zira female speaker. Recorded Zira clips are used
## wherever they exist (all ten target words); the only fallback is explicitly
## female-selected device TTS, which fails closed with an honest on-screen
## note. Speaker buttons only touch audio - they never select, fill or solve
## an answer.
##
## Behind the interface runs the shared School3DPresentation: the real
## production campus at its authored coordinates, the learner's Player3D
## guide in the GuideFlank reserve, and three idle classmates.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")
const WQStyles = preload("res://scripts/ui/word_quest_styles.gd")
const WQColors = preload("res://resources/ui/theme/WordQuestColors.gd")
const WordTrailAudio = preload("res://scripts/ui/word_trail_audio.gd")
const Session1Audio = preload("res://scripts/ui/session1_audio.gd")
const WORD_TRAIL_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"
const MAP_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"

const LOCATION_ID: String = "school"
const STEP_ID: String = "step4"
const COMPETENCY_CODE: String = "EN3VWK-I-1"
const SESSION_TEXT: String = "SESSION 8"
const SCHOOL_TEXT: String = "MAGLAMBING INTEGRATED SCHOOL"
const STEP_TEXT: String = "STEP 4 – PLAY"
const TITLE_TEXT: String = "Final Word Quest"
const TOTAL_ITEMS: int = 20

const KIND_LISTEN: String = "listen_choice"
const KIND_FIND: String = "find_word"
const KIND_FILL: String = "fill_blank"
const KIND_STORY: String = "story_find"
const KIND_QUESTION: String = "question"

const STAGE_NAMES: Array[String] = [
	"Listen and Choose",
	"Find the Word",
	"Complete the Sentence",
	"Read the Story",
	"Answer the Question",
]
const STAGE_COUNTS: Array[int] = [5, 5, 4, 3, 3]

const STATUS_MASTERED: String = "mastered"
const STATUS_PRACTICE: String = "practice"
const STATUS_NOT_YET: String = "not_yet"

const TARGET_WORDS: Array[String] = ["I", "a", "the", "we", "can", "help", "said", "they", "is", "it"]

## One identity colour per word (keyed by lowercase word), shared with the
## other Session 8 screens.
const WORD_COLORS: Dictionary = {
	"i": Color(1.0, 0.72, 0.78), "a": Color(0.62, 0.85, 1.0),
	"the": Color(1.0, 0.93, 0.55), "we": Color(0.72, 0.95, 0.62),
	"can": Color(0.84, 0.78, 1.0), "help": Color(1.0, 0.80, 0.62),
	"said": Color(0.58, 0.90, 0.72), "they": Color(1.0, 0.66, 0.78),
	"is": Color(0.55, 0.82, 1.0), "it": Color(1.0, 0.90, 0.48),
}

## Fixed A/B/C card colours, matching the reference's pink / blue / green.
const SLOT_COLORS: Array[Color] = [
	Color(1.0, 0.80, 0.84),
	Color(0.74, 0.88, 1.0),
	Color(0.76, 0.94, 0.74),
]
const SLOT_LETTERS: Array[String] = ["A", "B", "C"]

const INSTRUCTIONS: Array[String] = [
	"Complete different word games.",
	"Listen, read, and choose the correct word.",
	"Find the words in the passage.",
	"Answer the story questions.",
	"Check your progress and try again if needed.",
	"Complete all 20 items to finish the Final Word Quest.",
]

const INSTRUCTION_COLORS: Array[Color] = [
	Color(0.91, 0.35, 0.31),
	Color(0.28, 0.62, 0.90),
	Color(0.30, 0.68, 0.36),
	Color(0.95, 0.62, 0.18),
	Color(0.62, 0.40, 0.84),
	Color(0.90, 0.40, 0.62),
]

const CHALLENGE_TEXT: String = \
	"Can you recognize all ten review words - I, a, the, we, can, help, said, they, is, and it - and complete every round?"

const AUDIO_UNAVAILABLE: String = "Voice is not available here. Read the words aloud together!"
const AUDIO_READY: String = "Listen carefully, then choose your answer."

## Characters that wrap a word without being part of it.
const TOKEN_PUNCTUATION: String = ".,!?:;\"'“”‘’"

## Warm reference palette.
const HEADER_FILL: Color = Color(0.95, 0.66, 0.30)
const HEADER_EDGE: Color = Color(0.42, 0.22, 0.07)
const PLAQUE_GREEN: Color = Color(0.20, 0.50, 0.20)
const PLAQUE_GREEN_EDGE: Color = Color(0.10, 0.30, 0.10)
const WOOD_FILL: Color = Color(0.62, 0.39, 0.18)
const TEAL: Color = Color(0.16, 0.55, 0.52)
const NEXT_GREEN: Color = Color(0.19, 0.58, 0.27)
const NEXT_EDGE: Color = Color(0.09, 0.34, 0.13)

## Set by a test harness so navigation can be exercised without leaving the tree.
static var suppress_navigation: bool = false

var story_passage: String = ""
var items: Array[Dictionary] = []
var item_index: int = 0
var completed_count: int = 0
var score: int = 0
## Display words missed on a first attempt, in first-missed order.
var missed_words: Array[String] = []
## lowercase word -> {"correct_first": int, "missed_first": int}
var word_stats: Dictionary = {}
## Item indices solved, for the stage strip.
var solved_items: Dictionary = {}
var completed: bool = false
var completion_recorded: bool = false
var feedback_text: String = ""
var feedback_kind: String = ""

# Per-item interaction state.
var item_solved: bool = false
var item_missed: bool = false
var _wrong_choices: Array[int] = []
var _solved_choice_slot: int = -1
var _tokens: Array[Dictionary] = []
var _last_wrong_token: int = -1
var _found_word: String = ""
var _choice_buttons: Array[Button] = []
var _blank_label: Label = null

# Missed-word practice state (never re-records completion).
var in_practice: bool = false
var practice_items: Array[Dictionary] = []
var practice_index: int = 0
## lowercase word -> true when its practice item was first-try correct.
var practice_outcome: Dictionary = {}

# Audio state.
var last_audio_request: String = ""
var last_audio_ok: bool = false
var audio_unavailable: bool = false
var speaker_press_count: int = 0
var auto_speak_count: int = 0
var _spoken_key: String = ""

# Navigation / metrics.
var home_press_count: int = 0
var next_press_count: int = 0
var practice_press_count: int = 0
var layout_metrics: Dictionary = {}
var _advancing: bool = false

var _progress_label: Label = null
var _score_label: Label = null
var _progress_bar: ProgressBar = null
var _next_button: Button = null
var _feedback_label: Label = null
var _audio_status: Label = null
var _speaker_button: Button = null
var _word_chips: Dictionary = {}
var _word_status_labels: Dictionary = {}
var _stage_chips: Dictionary = {}
var _speaker_tween: Tween = null
var _presentation: School3DPresentation = null
## Persistent 3D story vignettes (pool by slot), built once and re-parented
## into the Stage 4 picture frame / Stage 5 answer cards on each rebuild,
## following the StudentVignette pattern. Parked hidden between uses.
var _vignettes: Array[SchoolStoryVignette] = []


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	_load_items()
	_make_school_presentation()
	_rebuild()
	if not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)
	# Content-scale/window resizes do not always emit Viewport.size_changed;
	# the window signal covers the settling gap so tiered sizes never lag
	# behind the real viewport (a stale desktop layout in a 360px viewport
	# is exactly what pushed NEXT off-screen).
	var window: Window = get_window()
	if window != null and not window.size_changed.is_connected(_on_viewport_resized):
		window.size_changed.connect(_on_viewport_resized)


func _exit_tree() -> void:
	WordTrailAudio.stop()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		WordTrailAudio.stop()


func _on_viewport_resized() -> void:
	_rebuild()


# -----------------------------------------------------------------------------
# Data: the authored 20-item final quest (step4 final_quest)
# -----------------------------------------------------------------------------

func _load_items() -> void:
	items = []
	story_passage = ""
	var content: WordTrailContent = WordTrailContent.load_content(LOCATION_ID)
	if content == null or not content.loaded:
		push_error("[SchoolWordPlay] Day 8 content could not be loaded.")
		return
	var step: Dictionary = content.step(STEP_ID)
	var raw_quest: Variant = step.get("final_quest", {})
	if typeof(raw_quest) != TYPE_DICTIONARY:
		push_error("[SchoolWordPlay] step4 has no final_quest object.")
		return
	var quest: Dictionary = raw_quest
	story_passage = str(quest.get("story_passage", step.get("passage", ""))).strip_edges()
	var raw_items: Variant = quest.get("items", [])
	if typeof(raw_items) != TYPE_ARRAY:
		push_error("[SchoolWordPlay] final_quest.items is not an array.")
		return
	var built: Array[Dictionary] = []
	var stage_counts: Dictionary = {}
	var covered: Dictionary = {}
	for raw: Variant in (raw_items as Array):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = raw
		var kind: String = str(entry.get("kind", "")).strip_edges()
		var stage: int = int(entry.get("stage", 0))
		if stage != _stage_for_kind(kind):
			continue
		var word: String = str(entry.get("word", "")).strip_edges()
		if not _target_listed(word):
			continue
		var answer: String = str(entry.get("answer", "")).strip_edges()
		if answer.is_empty():
			continue
		var item: Dictionary = {
			"kind": kind,
			"stage": stage,
			"word": word,
			"word_key": word.to_lower(),
			"answer": answer,
		}
		match kind:
			KIND_LISTEN:
				var choices: Array[String] = _string_array(entry.get("choices", []))
				if choices.size() != 3 or not choices.has(answer):
					continue
				item["spoken"] = str(entry.get("spoken", answer)).strip_edges()
				item["choices"] = choices
				item["answer_index"] = choices.find(answer)
			KIND_FIND:
				var sentence: String = str(entry.get("sentence", "")).strip_edges()
				if not _text_has_word(sentence, answer):
					continue
				item["sentence"] = sentence
			KIND_FILL:
				var fill_choices: Array[String] = _string_array(entry.get("choices", []))
				var fill_sentence: String = str(entry.get("sentence", "")).strip_edges()
				if fill_choices.size() != 3 or not fill_choices.has(answer) \
						or not fill_sentence.contains("___"):
					continue
				item["sentence"] = fill_sentence
				item["choices"] = fill_choices
				item["answer_index"] = fill_choices.find(answer)
			KIND_STORY:
				var text: String = str(entry.get("text", "")).strip_edges()
				if not _text_has_word(text, answer):
					continue
				item["text"] = text
				item["picture"] = str(entry.get("picture", "sharing_story")).strip_edges()
			KIND_QUESTION:
				var q_choices: Array[String] = _string_array(entry.get("choices", []))
				var pictures: Array[String] = _string_array(entry.get("pictures", []))
				if q_choices.size() != 3 or not q_choices.has(answer) or pictures.size() != 3:
					continue
				item["question"] = str(entry.get("question", "")).strip_edges()
				item["choices"] = q_choices
				item["pictures"] = pictures
				item["answer_index"] = q_choices.find(answer)
			_:
				continue
		built.append(item)
		stage_counts[stage] = int(stage_counts.get(stage, 0)) + 1
		covered[word.to_lower()] = true
	if built.size() != TOTAL_ITEMS:
		push_error("[SchoolWordPlay] final_quest must hold %d valid items; got %d." % [TOTAL_ITEMS, built.size()])
		return
	for stage: int in range(1, 6):
		if int(stage_counts.get(stage, 0)) != STAGE_COUNTS[stage - 1]:
			push_error("[SchoolWordPlay] stage %d must hold %d items (got %d)." % [
				stage, STAGE_COUNTS[stage - 1], int(stage_counts.get(stage, 0))])
			return
	for target: String in TARGET_WORDS:
		if not bool(covered.get(target.to_lower(), false)):
			push_error("[SchoolWordPlay] final_quest never targets '%s'." % target)
			return
	items = built


func _stage_for_kind(kind: String) -> int:
	match kind:
		KIND_LISTEN:
			return 1
		KIND_FIND:
			return 2
		KIND_FILL:
			return 3
		KIND_STORY:
			return 4
		KIND_QUESTION:
			return 5
	return 0


func _target_listed(word: String) -> bool:
	for target: String in TARGET_WORDS:
		if target.to_lower() == word.to_lower():
			return true
	return false


func _display_word(key: String) -> String:
	for target: String in TARGET_WORDS:
		if target.to_lower() == key.to_lower():
			return target
	return key


func _string_array(value: Variant) -> Array[String]:
	var out: Array[String] = []
	if typeof(value) != TYPE_ARRAY:
		return out
	for entry: Variant in (value as Array):
		var text: String = str(entry).strip_edges()
		if not text.is_empty():
			out.append(text)
	return out


func _normalise_token(token: String) -> String:
	var text: String = token.strip_edges().to_lower()
	var start: int = 0
	var end: int = text.length()
	while start < end and TOKEN_PUNCTUATION.contains(text[start]):
		start += 1
	while end > start and TOKEN_PUNCTUATION.contains(text[end - 1]):
		end -= 1
	return text.substr(start, end - start)


func _text_has_word(text: String, word: String) -> bool:
	var needle: String = word.strip_edges().to_lower()
	for raw: String in text.split(" ", false):
		if _normalise_token(raw) == needle:
			return true
	return false


# -----------------------------------------------------------------------------
# Public state accessors (also the test surface)
# -----------------------------------------------------------------------------

func current_item() -> Dictionary:
	if in_practice:
		if practice_index >= 0 and practice_index < practice_items.size():
			return practice_items[practice_index]
		return {}
	if item_index >= 0 and item_index < items.size():
		return items[item_index]
	return {}


func current_kind() -> String:
	return str(current_item().get("kind", ""))


func current_stage() -> int:
	if in_practice:
		return 1
	return int(current_item().get("stage", 0))


func current_word() -> String:
	return str(current_item().get("word", ""))


## Per-word mastery from actual first attempts in the main run:
## "mastered" (first-try correct, never missed), "practice" (missed at least
## once), or "not_yet" (no scored attempt yet).
func word_status(word: String) -> String:
	var stats: Dictionary = word_stats.get(word.to_lower(), {}) as Dictionary
	if int(stats.get("missed_first", 0)) > 0:
		return STATUS_PRACTICE
	if int(stats.get("correct_first", 0)) > 0:
		return STATUS_MASTERED
	return STATUS_NOT_YET


func mastered_words() -> Array[String]:
	var out: Array[String] = []
	for word: String in TARGET_WORDS:
		if word_status(word) == STATUS_MASTERED:
			out.append(word)
	return out


func practice_words() -> Array[String]:
	var out: Array[String] = []
	for word: String in TARGET_WORDS:
		if word_status(word) == STATUS_PRACTICE:
			out.append(word)
	return out


func accuracy_percent() -> int:
	if items.is_empty():
		return 0
	return int(round(100.0 * float(score) / float(TOTAL_ITEMS)))


func earned_stars() -> int:
	var progression: ProgressionService = GameState.progression()
	if progression == null:
		return 0
	return progression.stars_for_score(score, TOTAL_ITEMS)


# -----------------------------------------------------------------------------
# Responsive helpers
# -----------------------------------------------------------------------------

func _layout_size() -> Vector2:
	# Honor the test hook (PlayerHub precedent): headless visible rects do
	# not reliably track content_scale_size, while a forced size makes the
	# tiered layout deterministic in tests.
	if UIKit.forced_viewport_size.length_squared() > 1.0:
		return UIKit.forced_viewport_size
	var view: Vector2 = get_viewport().get_visible_rect().size
	if view.length_squared() <= 1.0:
		view = UIKit.DESIGN_SIZE
	return view


func _portrait() -> bool:
	var view: Vector2 = _layout_size()
	return view.y > view.x


func _compact() -> bool:
	return not _portrait() and _layout_size().y <= 620.0


## Very short landscape phones (about 360-480 px tall): the NEXT footer stays
## pinned, and the side panels tighten so the game itself still fits.
func _short() -> bool:
	return not _portrait() and _layout_size().y <= 500.0


## Tiny landscape band (800x360, 854x393): the whole interface must fit with
## no scrolling, so panels switch to compact grids and controls take their
## tiered sizes (touch floor 44 logical px at this band).
func _tiny() -> bool:
	return not _portrait() and _layout_size().y <= 420.0


## Viewport-height tier value: tiny (<=420) / compact (<=620) / normal,
## with an optional portrait value (defaults to the compact value).
func _th(normal: float, compact: float, tiny: float, portrait: float = 0.0) -> float:
	if _portrait():
		return portrait if portrait > 0.0 else compact
	if _tiny():
		return tiny
	if _compact():
		return compact
	return normal


func _touch_floor() -> float:
	return _th(88.0, 56.0, 44.0, 56.0)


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
	# Park the persistent vignettes on this root (hidden) before the page
	# children are freed, so their rigs/viewports survive every rebuild.
	for vignette: SchoolStoryVignette in _vignettes:
		if vignette != null and is_instance_valid(vignette):
			if vignette.get_parent() != null:
				vignette.get_parent().remove_child(vignette)
			add_child(vignette)
			vignette.visible = false
	for child: Node in get_children():
		if child == _presentation or _vignettes.has(child as SchoolStoryVignette):
			continue
		remove_child(child)
		child.queue_free()
	_progress_label = null
	_score_label = null
	_progress_bar = null
	_next_button = null
	_feedback_label = null
	_audio_status = null
	_speaker_button = null
	_blank_label = null
	_word_chips.clear()
	_word_status_labels.clear()
	_stage_chips.clear()
	_speaker_tween = null
	_choice_buttons.clear()
	_tokens.clear()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	_clear()
	UIKit.begin(_layout_size())

	var page: MarginContainer = MarginContainer.new()
	page.name = "Page"
	UIKit.full_rect(page)
	var side: float = clampf(UIKit.safe_inset(_layout_size().x, true), UIKit.px(8.0), UIKit.px(20.0))
	var vert: float = clampf(UIKit.safe_inset(_layout_size().y, false), UIKit.px(3.0), UIKit.px(8.0))
	page.add_theme_constant_override("margin_left", int(round(side)))
	page.add_theme_constant_override("margin_right", int(round(side)))
	page.add_theme_constant_override("margin_top", int(round(vert)))
	page.add_theme_constant_override("margin_bottom", int(round(vert)))
	add_child(page)

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "PageColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	page.add_child(column)

	column.add_child(_build_header())
	if items.is_empty():
		column.add_child(_build_missing())
	elif completed:
		column.add_child(_build_completion())
	else:
		# No scroll container anywhere: the tiered sizes are budgeted so the
		# complete interface (header, rails, game, footer) fits the viewport
		# height at every supported landscape size.
		var body: Control = _build_body()
		body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		column.add_child(body)
		column.add_child(_build_footer())
	call_deferred("_capture_layout_metrics")
	call_deferred("_sync_school_backdrop")
	call_deferred("_speak_item_word_if_needed")


# -----------------------------------------------------------------------------
# 3D school presentation (shared component; host wrappers only)
# -----------------------------------------------------------------------------

func _make_school_presentation() -> void:
	_presentation = School3DPresentation.new()
	_presentation.name = "School3DBackdrop"
	# Foreground guide framing for this activity only: closer to the camera and
	# slightly enlarged, so the learner's real Player3D rig reads as a guide
	# (same framing as SIMULATE).
	_presentation.guide_z = -127.2
	_presentation.guide_scale_factor = 1.22
	# PLAY-only foreground flower beds flanking the gate walk (opt-in flag;
	# LEARN/EXPLORE/SIMULATE builds are unchanged).
	_presentation.decorate_play = true
	add_child(_presentation)
	_presentation.build()


func _guide_should_show() -> bool:
	return not completed and not _portrait()


func _sync_school_backdrop() -> void:
	if _presentation == null:
		return
	_presentation.set_avatar_visible(_guide_should_show())
	_presentation.sync_backdrop()


# -----------------------------------------------------------------------------
# Header: warm orange school sign, green step plaque, star progress
# -----------------------------------------------------------------------------

func _build_header() -> Control:
	var board: PanelContainer = PanelContainer.new()
	board.name = "HeaderSign"
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = _flat_box(HEADER_FILL, HEADER_EDGE, 16)
	box.set_border_width_all(6)
	box.content_margin_left = UIKit.px(10.0)
	box.content_margin_right = UIKit.px(10.0)
	box.content_margin_top = UIKit.px(4.0)
	box.content_margin_bottom = UIKit.px(4.0)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.30)
	box.shadow_size = 6
	box.shadow_offset = Vector2(0.0, 3.0)
	board.add_theme_stylebox_override("panel", box)

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "HeaderRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	board.add_child(row)

	# BACK lives in the header's upper-left (never in the footer): children
	# find it instantly, symmetric with NEXT at the lower-right.
	var back_button: Button = _make_header_back_button()
	back_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(back_button)

	var session_stack: VBoxContainer = VBoxContainer.new()
	session_stack.name = "SessionStack"
	session_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	session_stack.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	session_stack.add_theme_constant_override("separation", int(round(UIKit.px(0.0))))
	row.add_child(session_stack)

	var session_title: HBoxContainer = HBoxContainer.new()
	session_title.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	session_stack.add_child(session_title)
	var sprig: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_FOLIAGE,
		Vector2(UIKit.px(24.0), UIKit.px(13.0)))
	sprig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	session_title.add_child(sprig)
	var session_label: Label = UIKit.display_label(SESSION_TEXT, 16, Color(1.0, 0.99, 0.90))
	session_label.name = "SessionLabel"
	session_label.visible = not _tiny()
	session_label.add_theme_font_size_override("font_size", _fs(16, 11, 13))
	session_label.add_theme_color_override("font_outline_color", HEADER_EDGE)
	session_label.add_theme_constant_override("outline_size", 4)
	session_title.add_child(session_label)

	var school_label: Label = UIKit.display_label(SCHOOL_TEXT, 23, Color(1.0, 0.99, 0.90))
	school_label.name = "SchoolLabel"
	school_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	school_label.add_theme_font_size_override("font_size", _fs(23, 15, 17))
	school_label.add_theme_color_override("font_outline_color", HEADER_EDGE)
	school_label.add_theme_constant_override("outline_size", 5)
	session_stack.add_child(school_label)

	var step_panel: PanelContainer = PanelContainer.new()
	step_panel.name = "StepPlaque"
	step_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	step_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var step_box: StyleBoxFlat = _flat_box(PLAQUE_GREEN, PLAQUE_GREEN_EDGE, 12)
	step_box.set_border_width_all(3)
	step_box.content_margin_left = UIKit.px(8.0)
	step_box.content_margin_right = UIKit.px(8.0)
	step_box.content_margin_top = UIKit.px(1.0)
	step_box.content_margin_bottom = UIKit.px(1.0)
	step_panel.add_theme_stylebox_override("panel", step_box)
	row.add_child(step_panel)

	var step_column: VBoxContainer = VBoxContainer.new()
	step_column.add_theme_constant_override("separation", int(round(UIKit.px(0.0))))
	step_panel.add_child(step_column)
	var step_label: Label = UIKit.display_label(STEP_TEXT, 27, Color(1.0, 0.99, 0.90))
	step_label.name = "StepLabel"
	step_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	step_label.add_theme_font_size_override("font_size", _fs(27, 17, 20))
	step_label.add_theme_color_override("font_outline_color", PLAQUE_GREEN_EDGE)
	step_label.add_theme_constant_override("outline_size", 4)
	step_column.add_child(step_label)
	var title: Label = UIKit.body_medium_label(TITLE_TEXT, 13, true, false)
	title.name = "TitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.visible = not _compact()
	title.add_theme_font_size_override("font_size", _fs(13, 9, 10))
	title.add_theme_color_override("font_color", Color(1.0, 0.96, 0.80))
	title.add_theme_constant_override("outline_size", 0)
	step_column.add_child(title)

	var progress: PanelContainer = PanelContainer.new()
	progress.name = "ProgressPlaque"
	progress.custom_minimum_size = Vector2(UIKit.px(172.0), 0.0)
	progress.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	progress.add_theme_stylebox_override("panel", _plaque_box(
		Color(1.0, 0.96, 0.78), Color(0.72, 0.44, 0.08), 14))
	var progress_row: HBoxContainer = HBoxContainer.new()
	progress_row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	progress.add_child(progress_row)

	var star: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_STAR,
		Vector2(UIKit.px(30.0), UIKit.px(30.0)))
	star.name = "ProgressStar"
	star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	progress_row.add_child(star)

	var progress_column: VBoxContainer = VBoxContainer.new()
	progress_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progress_column.add_theme_constant_override("separation", int(round(UIKit.px(0.0))))
	progress_row.add_child(progress_column)

	_progress_label = UIKit.display_label(_progress_text(), 21, WQColors.WOOD_DARK)
	_progress_label.name = "ProgressLabel"
	_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_progress_label.add_theme_font_size_override("font_size", _fs(21, 16, 18))
	_progress_label.add_theme_constant_override("outline_size", 0)
	progress_column.add_child(_progress_label)

	_score_label = UIKit.body_medium_label(_score_text(), 11, true, false)
	_score_label.name = "ScoreLabel"
	_score_label.visible = not _short()
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_score_label.add_theme_font_size_override("font_size", _fs(11, 9, 10))
	_score_label.add_theme_color_override("font_color", Color(0.08, 0.42, 0.40))
	_score_label.add_theme_constant_override("outline_size", 0)
	progress_column.add_child(_score_label)

	var caption: Label = UIKit.body_medium_label("FINAL QUEST", 9, true, false)
	caption.name = "ProgressCaption"
	# Caption line removed at every tier: the header reclaims its height
	# for the BACK button without growing the page.
	caption.visible = false
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", _fs(9, 8, 8))
	caption.add_theme_color_override("font_color", Color(0.55, 0.32, 0.08))
	caption.add_theme_constant_override("outline_size", 0)
	progress_column.add_child(caption)

	_progress_bar = ProgressBar.new()
	_progress_bar.name = "ProgressBar"
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = float(TOTAL_ITEMS)
	_progress_bar.value = float(completed_count)
	_progress_bar.show_percentage = false
	_progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress_bar.visible = not _compact()
	_progress_bar.custom_minimum_size = Vector2(UIKit.px(118.0), maxf(UIKit.px(9.0), 7.0))
	var bar_track: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.94), Color(0.72, 0.44, 0.08), 5)
	bar_track.set_border_width_all(1)
	_progress_bar.add_theme_stylebox_override("background", bar_track)
	_progress_bar.add_theme_stylebox_override("fill",
		_flat_box(Color(0.25, 0.62, 0.30), Color(0.16, 0.45, 0.20), 5))
	progress_column.add_child(_progress_bar)
	row.add_child(progress)
	return board


func _progress_text() -> String:
	return "%d / %d" % [completed_count, TOTAL_ITEMS]


func _score_text() -> String:
	return "Score: %d" % score


# -----------------------------------------------------------------------------
# Body: instructions | guide flank | main column | your progress
# -----------------------------------------------------------------------------

func _build_body() -> Control:
	var row: BoxContainer = VBoxContainer.new() if _portrait() else HBoxContainer.new()
	row.name = "ActivityRow"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	row.add_child(_build_instructions_panel())
	if not _portrait():
		row.add_child(_build_guide_flank())
		var main: VBoxContainer = _build_main_column()
		main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(main)
		row.add_child(_build_progress_panel())
	else:
		row.add_child(_build_main_column())
		row.add_child(_build_progress_panel())
	_refresh_all()
	return row


func _build_main_column() -> VBoxContainer:
	var main: VBoxContainer = VBoxContainer.new()
	main.name = "MainColumn"
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", int(round(_th(5.0, 4.0, 3.0, 4.0))))
	main.add_child(_build_stage_strip())
	main.add_child(_build_activity_identifier())
	main.add_child(_build_game_panel())
	return main


## LEVEL 1 activity identifier: its own compact row between the stage tabs
## and the question panel, so "which activity am I doing?" is answered
## before the question plaque — never merged into it.
func _build_activity_identifier() -> Control:
	# Cream plaque backing so the identifier stays readable over the 3D
	# backdrop (bare teal text vanished against the brown campus sign).
	var plaque: PanelContainer = PanelContainer.new()
	plaque.name = "ActivityIdentifier"
	plaque.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var plaque_box: StyleBoxFlat = _flat_box(Color(1.0, 0.98, 0.90), TEAL, 12)
	plaque_box.set_border_width_all(2)
	plaque_box.content_margin_left = UIKit.px(10.0)
	plaque_box.content_margin_right = UIKit.px(10.0)
	plaque_box.content_margin_top = UIKit.px(3.0)
	plaque_box.content_margin_bottom = UIKit.px(3.0)
	plaque.add_theme_stylebox_override("panel", plaque_box)
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(_th(8.0, 7.0, 6.0, 7.0))))
	plaque.add_child(row)

	var stage_of_label: Label = UIKit.body_medium_label(_stage_of_text(), 11, true, false)
	stage_of_label.name = "StageOfLabel"
	stage_of_label.visible = not _tiny() and not in_practice
	stage_of_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	stage_of_label.add_theme_font_size_override("font_size", int(round(_th(11.0, 11.0, 10.0, 11.0))))
	stage_of_label.add_theme_color_override("font_color", Color(0.08, 0.42, 0.40))
	stage_of_label.add_theme_constant_override("outline_size", 0)
	row.add_child(stage_of_label)

	var activity_label: Label = UIKit.display_label(_activity_label_text(), 20, Color(0.08, 0.42, 0.40))
	activity_label.name = "ActivityLabel"
	activity_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	activity_label.add_theme_font_size_override("font_size", int(round(_th(20.0, 17.0, 15.0, 18.0))))
	activity_label.add_theme_constant_override("outline_size", 0)
	row.add_child(activity_label)
	return plaque


func _build_guide_flank() -> Control:
	var holder: Control = Control.new()
	holder.name = "GuideFlank"
	holder.custom_minimum_size = Vector2(_th(120.0, 92.0, 64.0), 0.0)
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.visible = not _portrait()
	return holder


# -----------------------------------------------------------------------------
# Left instructions panel
# -----------------------------------------------------------------------------

func _build_instructions_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "InstructionsPanel"
	if _portrait():
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		# Wider column = fewer wrapped lines: the panel's wrapped text was
		# the tallest element in the row at desktop and tiny heights alike.
		panel.custom_minimum_size = Vector2(_th(248.0, 200.0, 216.0, 200.0), 0.0)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.98, 0.90), TEAL, 16)
	box.set_border_width_all(3)
	box.content_margin_left = UIKit.px(9.0)
	box.content_margin_right = UIKit.px(9.0)
	box.content_margin_top = UIKit.px(6.0)
	box.content_margin_bottom = UIKit.px(6.0)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.18)
	box.shadow_size = 4
	box.shadow_offset = Vector2(0.0, 3.0)
	panel.add_theme_stylebox_override("panel", box)

	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	panel.add_child(column)

	var title_row: HBoxContainer = HBoxContainer.new()
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	title_row.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	column.add_child(title_row)

	var sprig_left: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_FOLIAGE,
		Vector2(UIKit.px(28.0), UIKit.px(15.0)))
	sprig_left.flip_h = true
	sprig_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_row.add_child(sprig_left)
	var title: Label = UIKit.display_label("Instructions:", 18, Color(0.08, 0.42, 0.40))
	title.name = "InstructionsTitle"
	title.add_theme_font_size_override("font_size", _fs(18, 13, 15))
	title.add_theme_constant_override("outline_size", 0)
	title_row.add_child(title)
	var sprig_right: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_FOLIAGE,
		Vector2(UIKit.px(28.0), UIKit.px(15.0)))
	sprig_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_row.add_child(sprig_right)

	var rows: Container = null
	# Two-column grid only in portrait: at short landscape the panel is wide
	# enough for a single readable column (grid cells would crush the text).
	if _portrait():
		var grid: GridContainer = GridContainer.new()
		grid.columns = 2
		grid.name = "InstructionRows"
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", int(round(_th(8.0, 6.0, 4.0))))
		grid.add_theme_constant_override("v_separation", int(round(_th(6.0, 5.0, 3.0))))
		rows = grid
	else:
		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.name = "InstructionRows"
		vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vbox.add_theme_constant_override("separation", int(round(_th(4.0, 3.0, 2.0, 3.0))))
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
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.93, 0.62), Color(0.82, 0.56, 0.12), 12)
	box.set_border_width_all(3)
	box.content_margin_left = UIKit.px(7.0)
	box.content_margin_right = UIKit.px(7.0)
	box.content_margin_top = UIKit.px(4.0)
	box.content_margin_bottom = UIKit.px(5.0)
	panel.add_theme_stylebox_override("panel", box)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(round(UIKit.px(1.0))))
	panel.add_child(column)

	var heading_row: HBoxContainer = HBoxContainer.new()
	heading_row.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	column.add_child(heading_row)
	var heading: Label = UIKit.display_label("FINAL CHALLENGE:", 13, WQColors.WOOD_DARK)
	heading.name = "ChallengeLabel"
	heading.add_theme_font_size_override("font_size", _fs(13, 11, 12))
	heading.add_theme_constant_override("outline_size", 0)
	heading_row.add_child(heading)
	var trophy: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_STARBURST,
		Vector2(UIKit.px(20.0), UIKit.px(20.0)))
	trophy.name = "ChallengeTrophy"
	trophy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	trophy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading_row.add_child(trophy)

	var text: Label = UIKit.body_medium_label(CHALLENGE_TEXT, 13, true, true)
	text.name = "ChallengeText"
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.visible = not _compact()
	text.add_theme_font_size_override("font_size", _fs(15, 11, 12))
	text.add_theme_color_override("font_color", WQColors.INK)
	text.add_theme_constant_override("outline_size", 0)
	column.add_child(text)
	return panel


func _instruction_row(number: int, text: String, colour: Color) -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "InstructionRow%d" % number
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))

	var badge: PanelContainer = PanelContainer.new()
	badge.name = "InstructionBadge%d" % number
	badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var side: float = maxf(_th(23.0, 21.0, 18.0), 18.0)
	badge.custom_minimum_size = Vector2(side, side)
	var badge_box: StyleBoxFlat = _flat_box(colour, colour.darkened(0.35), int(round(side * 0.5)))
	badge_box.set_border_width_all(2)
	badge_box.content_margin_left = 0.0
	badge_box.content_margin_right = 0.0
	badge_box.content_margin_top = 0.0
	badge_box.content_margin_bottom = 0.0
	badge.add_theme_stylebox_override("panel", badge_box)
	var number_label: Label = UIKit.display_label(str(number), 12, Color(1.0, 0.99, 0.94))
	number_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number_label.add_theme_font_size_override("font_size", _fs(12, 10, 11))
	number_label.add_theme_constant_override("outline_size", 0)
	badge.add_child(number_label)
	row.add_child(badge)

	var label: Label = UIKit.body_medium_label(text, 14, true, true)
	label.name = "InstructionText%d" % number
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", int(round(_th(17.0, 13.0, 12.0, 16.0))))
	label.add_theme_color_override("font_color", Color(0.10, 0.26, 0.48))
	label.add_theme_constant_override("outline_size", 0)
	row.add_child(label)
	return row


# -----------------------------------------------------------------------------
# Right progress panel: the ten review words and their live mastery
# -----------------------------------------------------------------------------

func _build_progress_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "YourProgressPanel"
	if _portrait():
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		panel.size_flags_horizontal = Control.SIZE_SHRINK_END
		panel.custom_minimum_size = Vector2(_th(158.0, 150.0, 150.0), 0.0)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.98, 0.90), TEAL, 16)
	box.set_border_width_all(3)
	box.content_margin_left = UIKit.px(8.0)
	box.content_margin_right = UIKit.px(8.0)
	box.content_margin_top = UIKit.px(6.0)
	box.content_margin_bottom = UIKit.px(6.0)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.18)
	box.shadow_size = 4
	box.shadow_offset = Vector2(0.0, 3.0)
	panel.add_theme_stylebox_override("panel", box)

	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	panel.add_child(column)

	var title: Label = UIKit.display_label("Your Progress", 17, Color(0.08, 0.42, 0.40))
	title.name = "ProgressPanelTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", _fs(17, 13, 15))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)

	var legend: Label = UIKit.body_medium_label("✓ mastered    ! practice", 10, true, true)
	legend.name = "ProgressLegend"
	legend.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	legend.visible = not _short()
	legend.add_theme_font_size_override("font_size", _fs(12, 11, 12))
	legend.add_theme_color_override("font_color", WQColors.INK_SOFT)
	legend.add_theme_constant_override("outline_size", 0)
	column.add_child(legend)

	var rows: Container = null
	# Two-column grid in portrait AND at short landscape heights, so all ten
	# words fit beside the game without scrolling.
	if _portrait() or _short():
		var grid: GridContainer = GridContainer.new()
		grid.columns = 2
		grid.name = "WordProgressRows"
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", int(round(_th(5.0, 5.0, 4.0))))
		grid.add_theme_constant_override("v_separation", int(round(_th(4.0, 3.0, 3.0))))
		rows = grid
	else:
		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.name = "WordProgressRows"
		vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vbox.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
		rows = vbox
	column.add_child(rows)
	for word: String in TARGET_WORDS:
		rows.add_child(_word_progress_chip(word))
	_refresh_word_progress()
	return panel


func _word_progress_chip(word: String) -> Control:
	var key: String = word.to_lower()
	var chip: PanelContainer = PanelContainer.new()
	chip.name = "WordProgress_%s" % key
	chip.custom_minimum_size = Vector2(_th(120.0, 104.0, 66.0, 104.0), _th(34.0, 30.0, 26.0, 30.0))
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	chip.add_child(row)

	var word_label: Label = UIKit.display_label(word, 17, WQColors.INK)
	word_label.name = "WordProgressWord_%s" % key
	word_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	word_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	word_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	word_label.add_theme_font_size_override("font_size", _fs(17, 14, 15))
	word_label.add_theme_constant_override("outline_size", 0)
	row.add_child(word_label)

	var status: Label = UIKit.display_label("•", 15, WQColors.INK_SOFT)
	status.name = "WordStatus_%s" % key
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status.custom_minimum_size = Vector2(UIKit.px(28.0), 0.0)
	status.add_theme_font_size_override("font_size", _fs(18, 15, 16))
	status.add_theme_constant_override("outline_size", 0)
	row.add_child(status)

	_word_chips[key] = chip
	_word_status_labels[key] = status
	return chip


func _refresh_word_progress() -> void:
	for word: String in TARGET_WORDS:
		var key: String = word.to_lower()
		var chip: PanelContainer = _word_chips.get(key, null) as PanelContainer
		var status: Label = _word_status_labels.get(key, null) as Label
		if chip == null or status == null:
			continue
		var fill: Color = Color(1.0, 0.99, 0.94)
		var edge: Color = Color(0.82, 0.56, 0.12)
		match word_status(word):
			STATUS_MASTERED:
				fill = Color(0.82, 0.96, 0.84)
				edge = Color(0.16, 0.48, 0.22)
				status.text = "✓"
				status.add_theme_color_override("font_color", Color(0.10, 0.44, 0.14))
			STATUS_PRACTICE:
				fill = Color(1.0, 0.90, 0.68)
				edge = Color(0.82, 0.56, 0.12)
				status.text = "!"
				status.add_theme_color_override("font_color", Color(0.70, 0.38, 0.06))
			_:
				status.text = "•"
				status.add_theme_color_override("font_color", WQColors.INK_SOFT)
		var chip_box: StyleBoxFlat = _flat_box(fill, edge, 10)
		chip_box.set_border_width_all(2)
		chip_box.content_margin_left = UIKit.px(7.0)
		chip_box.content_margin_right = UIKit.px(7.0)
		chip_box.content_margin_top = UIKit.px(2.0)
		chip_box.content_margin_bottom = UIKit.px(2.0)
		chip.add_theme_stylebox_override("panel", chip_box)


# -----------------------------------------------------------------------------
# Stage strip: the five activity stages, the active one highlighted
# -----------------------------------------------------------------------------

func _stage_done(stage: int) -> bool:
	for index: int in items.size():
		if int(items[index].get("stage", 0)) == stage and not bool(solved_items.get(index, false)):
			return false
	return not items.is_empty()


func _build_stage_strip() -> Control:
	var board: PanelContainer = PanelContainer.new()
	board.name = "StageStrip"
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.97, 0.86), WOOD_FILL, 14)
	box.set_border_width_all(3)
	box.content_margin_left = UIKit.px(7.0)
	box.content_margin_right = UIKit.px(7.0)
	box.content_margin_top = UIKit.px(3.0)
	box.content_margin_bottom = UIKit.px(3.0)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.18)
	box.shadow_size = 4
	box.shadow_offset = Vector2(0.0, 2.0)
	board.add_theme_stylebox_override("panel", box)

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "StageRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	board.add_child(row)
	for stage: int in range(1, 6):
		var chip: PanelContainer = _stage_chip(stage)
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(chip)
		_stage_chips[stage] = chip
	_refresh_stage_strip()
	return board


func _stage_chip(stage: int) -> PanelContainer:
	var chip: PanelContainer = PanelContainer.new()
	chip.name = "StageChip%d" % stage
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Tiny landscape band: badge and label share one row so the strip costs
	# one badge height instead of two stacked lines.
	var compact_row: bool = _tiny() and not _portrait()
	var column: BoxContainer = HBoxContainer.new() if compact_row else VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", int(round(UIKit.px(1.0) if not compact_row else 3.0)))
	chip.add_child(column)

	var badge_parent: Container = column
	if not compact_row:
		var badge_row: HBoxContainer = HBoxContainer.new()
		badge_row.alignment = BoxContainer.ALIGNMENT_CENTER
		badge_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(badge_row)
		badge_parent = badge_row
	var badge: PanelContainer = PanelContainer.new()
	badge.name = "StageBadge%d" % stage
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if compact_row:
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var side: float = maxf(_th(26.0, 22.0, 18.0), 18.0)
	badge.custom_minimum_size = Vector2(side, side)
	var badge_box: StyleBoxFlat = _flat_box(
		INSTRUCTION_COLORS[(stage - 1) % INSTRUCTION_COLORS.size()],
		INSTRUCTION_COLORS[(stage - 1) % INSTRUCTION_COLORS.size()].darkened(0.35),
		int(round(side * 0.5)))
	badge_box.set_border_width_all(2)
	badge.add_theme_stylebox_override("panel", badge_box)
	var badge_label: Label = UIKit.display_label(str(stage), 15, Color(1.0, 0.99, 0.94))
	badge_label.name = "StageBadgeLabel%d" % stage
	badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_label.add_theme_font_size_override("font_size", _fs(15, 12, 13))
	badge_label.add_theme_constant_override("outline_size", 0)
	badge.add_child(badge_label)
	badge_parent.add_child(badge)

	var label: Label = UIKit.body_medium_label(STAGE_NAMES[stage - 1], 11, true, true)
	label.name = "StageLabel%d" % stage
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if compact_row:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.clip_text = true
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	else:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", _fs(11, 9, 10))
	label.add_theme_color_override("font_color", WQColors.INK)
	label.add_theme_constant_override("outline_size", 0)
	column.add_child(label)
	return chip


func _refresh_stage_strip() -> void:
	for stage: int in range(1, 6):
		var chip: PanelContainer = _stage_chips.get(stage, null) as PanelContainer
		if chip == null:
			continue
		var active: bool = stage == current_stage() and not completed
		var done: bool = _stage_done(stage)
		var fill: Color = Color(1.0, 0.99, 0.94)
		var edge: Color = Color(0.86, 0.64, 0.32)
		if done:
			fill = Color(0.84, 0.96, 0.86)
			edge = Color(0.16, 0.48, 0.22)
		elif active:
			fill = Color(1.0, 0.95, 0.70)
			edge = Color(0.82, 0.56, 0.12)
		var chip_box: StyleBoxFlat = _flat_box(fill, edge, 12)
		chip_box.set_border_width_all(4 if active else 2)
		chip_box.content_margin_left = UIKit.px(3.0)
		chip_box.content_margin_right = UIKit.px(3.0)
		chip_box.content_margin_top = UIKit.px(3.0)
		chip_box.content_margin_bottom = UIKit.px(3.0)
		chip.add_theme_stylebox_override("panel", chip_box)
		var badge_label: Label = chip.find_child("StageBadgeLabel%d" % stage, true, false) as Label
		if badge_label != null:
			badge_label.text = "✓" if done else str(stage)


# -----------------------------------------------------------------------------
# Central gameplay panel
# -----------------------------------------------------------------------------

func _build_game_panel() -> Control:
	var board: PanelContainer = PanelContainer.new()
	board.name = "GamePanel"
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.98, 0.91), WOOD_FILL, 16)
	box.set_border_width_all(4)
	box.content_margin_left = UIKit.px(9.0)
	box.content_margin_right = UIKit.px(9.0)
	box.content_margin_top = UIKit.px(6.0)
	box.content_margin_bottom = UIKit.px(6.0)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.22)
	box.shadow_size = 5
	box.shadow_offset = Vector2(0.0, 3.0)
	board.add_theme_stylebox_override("panel", box)

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "GameColumn"
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(_th(5.0, 4.0, 3.0, 4.0))))
	board.add_child(column)

	# Stage banner: hidden in landscape at every tier (the stage strip tabs
	# already name the stage, and the question banner carries the task);
	# kept in portrait where vertical space is plentiful.
	var banner: PanelContainer = PanelContainer.new()
	banner.name = "StageBanner"
	banner.visible = _portrait()
	var stage: int = current_stage()
	var banner_fill: Color = INSTRUCTION_COLORS[clampi(stage - 1, 0, INSTRUCTION_COLORS.size() - 1)]
	var banner_box: StyleBoxFlat = _flat_box(banner_fill, banner_fill.darkened(0.35), 12)
	banner_box.set_border_width_all(3)
	banner_box.content_margin_left = UIKit.px(9.0)
	banner_box.content_margin_right = UIKit.px(9.0)
	banner_box.content_margin_top = UIKit.px(3.0)
	banner_box.content_margin_bottom = UIKit.px(3.0)
	banner.add_theme_stylebox_override("panel", banner_box)
	var banner_row: HBoxContainer = HBoxContainer.new()
	banner_row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	banner.add_child(banner_row)
	var stage_title: Label = UIKit.display_label(_stage_banner_text(), 20, Color(1.0, 0.99, 0.94))
	stage_title.name = "StageTitleLabel"
	stage_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	stage_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stage_title.add_theme_font_size_override("font_size", _fs(20, 15, 17))
	stage_title.add_theme_color_override("font_outline_color", banner_fill.darkened(0.45))
	stage_title.add_theme_constant_override("outline_size", 3)
	banner_row.add_child(stage_title)
	var item_progress: Label = UIKit.body_medium_label(_item_progress_text(), 13, true, false)
	item_progress.name = "ItemProgressLabel"
	item_progress.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	item_progress.add_theme_font_size_override("font_size", _fs(15, 12, 13))
	item_progress.add_theme_color_override("font_color", Color(1.0, 0.99, 0.94))
	item_progress.add_theme_constant_override("outline_size", 0)
	banner_row.add_child(item_progress)
	column.add_child(banner)

	# LEVEL 1 question banner + speaker (Level 2 supporting lines inside it).
	# The question is the largest text in the panel, on its own highlighted
	# yellow plaque, so a Grade 3 learner sees the task before the answers.
	var question_panel: PanelContainer = PanelContainer.new()
	question_panel.name = "QuestionPanel"
	question_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var question_box: StyleBoxFlat = _flat_box(Color(1.0, 0.93, 0.66), Color(0.48, 0.28, 0.09), 14)
	question_box.set_border_width_all(4)
	question_box.content_margin_left = UIKit.px(9.0)
	question_box.content_margin_right = UIKit.px(9.0)
	question_box.content_margin_top = UIKit.px(_th(7.0, 5.0, 4.0, 5.0))
	question_box.content_margin_bottom = UIKit.px(_th(7.0, 5.0, 4.0, 5.0))
	question_panel.add_theme_stylebox_override("panel", question_box)
	column.add_child(question_panel)

	var prompt_row: HBoxContainer = HBoxContainer.new()
	prompt_row.name = "PromptRow"
	prompt_row.add_theme_constant_override("separation", int(round(_th(8.0, 7.0, 6.0, 7.0))))
	question_panel.add_child(prompt_row)

	var speaker_column: VBoxContainer = VBoxContainer.new()
	speaker_column.alignment = BoxContainer.ALIGNMENT_CENTER
	speaker_column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	speaker_column.add_theme_constant_override("separation", int(round(UIKit.px(1.0))))
	prompt_row.add_child(speaker_column)

	var speaker_size: float = _th(88.0, 64.0, 48.0, 64.0)
	_speaker_button = Button.new()
	_speaker_button.name = "SpeakerButton"
	_speaker_button.focus_mode = Control.FOCUS_NONE
	_speaker_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_speaker_button.icon = ArtLibrary.UI_ACTIVITY_SOUND
	_speaker_button.expand_icon = true
	_speaker_button.custom_minimum_size = Vector2(speaker_size, speaker_size)
	_speaker_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_speaker_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_speaker_button.tooltip_text = "Tap to listen"
	_speaker_button.add_theme_constant_override("icon_max_width", int(round(speaker_size * 0.64)))
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		_speaker_button.add_theme_stylebox_override(state, _speaker_box(state))
	_speaker_button.pressed.connect(_on_speaker_pressed)
	speaker_column.add_child(_speaker_button)

	var speaker_caption: Label = UIKit.body_medium_label("Listen", 11, true, false)
	speaker_caption.name = "SpeakerCaption"
	speaker_caption.visible = _portrait()
	speaker_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speaker_caption.add_theme_font_size_override("font_size", _fs(11, 9, 10))
	speaker_caption.add_theme_color_override("font_color", Color(0.08, 0.42, 0.40))
	speaker_caption.add_theme_constant_override("outline_size", 0)
	speaker_column.add_child(speaker_caption)

	var prompt_column: VBoxContainer = VBoxContainer.new()
	prompt_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prompt_column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prompt_column.add_theme_constant_override("separation", int(round(_th(2.0, 2.0, 1.0, 2.0))))
	prompt_row.add_child(prompt_column)

	# Deep navy on the warm yellow plaque: the strongest contrast on screen,
	# so the question is the first text a child reads (Phase 6: #17324D).
	var question_label: Label = UIKit.display_label(_question_text(), 27, Color(0.090, 0.196, 0.302))
	question_label.name = "QuestionLabel"
	question_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	question_label.add_theme_font_size_override("font_size", int(round(_th(31.0, 24.0, 19.0, 24.0))))
	question_label.add_theme_constant_override("outline_size", 0)
	prompt_column.add_child(question_label)

	# No supporting-instruction line: the question is the only instruction
	# (the speaker icon communicates listening). The audio status line
	# exists solely for the honest failure message.
	_audio_status = UIKit.body_medium_label(_audio_status_text(), 12, true, true)
	_audio_status.name = "AudioStatusLabel"
	_audio_status.visible = audio_unavailable
	_audio_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_audio_status.add_theme_font_size_override("font_size", _fs(14, 12, 13))
	_audio_status.add_theme_color_override("font_color",
		Color(0.70, 0.12, 0.12) if audio_unavailable else Color(0.45, 0.26, 0.06))
	_audio_status.add_theme_constant_override("outline_size", 0)
	prompt_column.add_child(_audio_status)

	# Stage-specific game content.
	var content: Control = _build_game_content()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(content)

	_feedback_label = UIKit.body_medium_label(feedback_text, 18, true, true)
	_feedback_label.name = "FeedbackLabel"
	_feedback_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_label.custom_minimum_size = Vector2(0.0, _th(20.0, 16.0, 0.0, 22.0))
	_feedback_label.add_theme_font_size_override("font_size", _fs(18, 13, 15))
	_feedback_label.add_theme_constant_override("outline_size", 0)
	column.add_child(_feedback_label)
	_refresh_feedback()
	return board


func _stage_of_text() -> String:
	if in_practice:
		return "PRACTICE"
	return "STAGE %d OF 5" % maxi(current_stage(), 1)


func _activity_label_text() -> String:
	var stage: int = current_stage()
	if in_practice:
		return "PRACTICE: LISTEN AND CHOOSE"
	if stage >= 1 and stage <= STAGE_NAMES.size():
		return STAGE_NAMES[stage - 1].to_upper()
	return "FINAL WORD QUEST"


func _stage_banner_text() -> String:
	if in_practice:
		return "Practice Missed Words"
	var stage: int = current_stage()
	if stage >= 1 and stage <= STAGE_NAMES.size():
		return "%d. %s" % [stage, STAGE_NAMES[stage - 1]]
	return "Final Word Quest"


func _item_progress_text() -> String:
	if in_practice:
		return "Practice %d / %d" % [practice_index + 1, practice_items.size()]
	return "Item %d of %d" % [item_index + 1, items.size()]


## LEVEL 1 question (largest text in the panel). The requested word is
## upper-cased so it stands out without selecting anything for the learner.
func _question_text() -> String:
	if in_practice or current_kind() == KIND_LISTEN:
		return "Tap the word you hear."
	match current_kind():
		KIND_FIND:
			return "Find the word %s in the sentence." % current_word().to_upper()
		KIND_FILL:
			return "Complete the sentence."
		KIND_STORY:
			return "Find the word %s in the story." % current_word().to_upper()
		KIND_QUESTION:
			return str(current_item().get("question", "Answer the question."))
	return "Complete the activity."


func _audio_status_text() -> String:
	return AUDIO_UNAVAILABLE if audio_unavailable else AUDIO_READY


func _build_game_content() -> Control:
	match current_kind():
		KIND_LISTEN:
			return _build_word_choices()
		KIND_FIND:
			return _build_token_sentence(str(current_item().get("sentence", "")), "")
		KIND_FILL:
			return _build_fill_blank()
		KIND_STORY:
			return _build_token_sentence(str(current_item().get("text", "")),
				str(current_item().get("picture", "sharing_story")))
		KIND_QUESTION:
			return _build_question_choices()
	var empty: Control = Control.new()
	empty.name = "GameContentEmpty"
	return empty


# --- Stage 1 & 3: three big word choices --------------------------------------

func _build_word_choices() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "ChoicesRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	_choice_buttons.clear()
	var choices: Array = current_item().get("choices", []) as Array
	for slot: int in choices.size():
		var button: Button = _make_word_choice_button(slot, str(choices[slot]))
		row.add_child(button)
		_choice_buttons.append(button)
	_refresh_choices()
	return row


func _make_word_choice_button(slot: int, text: String) -> Button:
	var button: Button = Button.new()
	button.name = "ChoiceButton_%d" % slot
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.tooltip_text = "Choose this word"
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Compact tiered height, vertically centred in the row: the card never
	# stretches to fill the panel (the old EXPAND_FILL + 88px floor combo is
	# what made these cards enormous and pushed them behind the footer).
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.custom_minimum_size = Vector2(
		_th(_lv(170.0, 130.0, 150.0), 124.0, 96.0, 124.0),
		_th(92.0, 68.0, 60.0, 80.0))
	button.add_theme_font_override("font", UIKit.font_display_face())
	button.add_theme_font_size_override("font_size", _fs(30, 22, 26))
	for font_state: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_focus_color", "font_disabled_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(font_state, WQColors.INK)
	button.pressed.connect(_on_choice_pressed.bind(slot))
	return button


# --- Stage 2 & 4: tappable sentence tokens ------------------------------------

func _build_token_sentence(text: String, picture_kind: String) -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "SentenceRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))

	var sentence_panel: PanelContainer = PanelContainer.new()
	sentence_panel.name = "SentencePanel"
	sentence_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sentence_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sentence_box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.94), TEAL, 14)
	sentence_box.set_border_width_all(3)
	sentence_box.content_margin_left = UIKit.px(10.0)
	sentence_box.content_margin_right = UIKit.px(10.0)
	sentence_box.content_margin_top = UIKit.px(8.0)
	sentence_box.content_margin_bottom = UIKit.px(8.0)
	sentence_panel.add_theme_stylebox_override("panel", sentence_box)
	var flow: HFlowContainer = HFlowContainer.new()
	flow.name = "SentenceTokens"
	flow.add_theme_constant_override("h_separation", int(round(UIKit.px(4.0))))
	flow.add_theme_constant_override("v_separation", int(round(UIKit.px(5.0))))
	sentence_panel.add_child(flow)

	_tokens.clear()
	var token_index: int = 0
	for raw: String in text.split(" ", false):
		var button: Button = _make_token_button(raw, token_index)
		flow.add_child(button)
		_tokens.append({
			"button": button,
			"word": _normalise_token(raw),
			"index": token_index,
		})
		token_index += 1
	row.add_child(sentence_panel)

	if not picture_kind.is_empty():
		row.add_child(_build_story_picture(picture_kind))
	_refresh_tokens()
	return row


## Takes the persistent vignette for `slot` (building it once), un-parents it
## from wherever the last rebuild left it, and shows it. The caller parents
## it into the new card/frame; _clear parks the pool again next rebuild.
func _take_vignette(slot: int) -> SchoolStoryVignette:
	var vignette: SchoolStoryVignette = null
	if slot >= 0 and slot < _vignettes.size():
		vignette = _vignettes[slot]
	else:
		vignette = SchoolStoryVignette.new()
		add_child(vignette)
		vignette.build(slot)
		_vignettes.append(vignette)
	if vignette.get_parent() != null:
		vignette.get_parent().remove_child(vignette)
	vignette.visible = true
	return vignette


func _build_story_picture(picture_kind: String) -> Control:
	var frame: PanelContainer = PanelContainer.new()
	frame.name = "StoryPictureFrame"
	frame.custom_minimum_size = Vector2(_th(214.0, 150.0, 92.0, 150.0), 0.0)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var box: StyleBoxFlat = _flat_box(Color(0.98, 1.0, 1.0), TEAL, 12)
	box.set_border_width_all(2)
	box.content_margin_left = UIKit.px(3.0)
	box.content_margin_right = UIKit.px(3.0)
	box.content_margin_top = UIKit.px(3.0)
	box.content_margin_bottom = UIKit.px(3.0)
	frame.add_theme_stylebox_override("panel", box)
	var vignette: SchoolStoryVignette = _take_vignette(0)
	vignette.apply_picture(picture_kind)
	vignette.custom_minimum_size = Vector2(
		_th(196.0, 136.0, 82.0, 136.0), _th(172.0, 110.0, 64.0, 110.0))
	vignette.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_child(vignette)
	return frame


func _make_token_button(raw: String, index: int) -> Button:
	var button: Button = Button.new()
	button.name = "SentenceToken_%d" % index
	button.text = raw
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.tooltip_text = "Tap this word"
	button.custom_minimum_size = Vector2(
		_th(60.0, 52.0, 44.0, 52.0),
		_th(66.0, 58.0, 42.0, 58.0))
	button.add_theme_font_override("font", UIKit.font_body_medium())
	button.add_theme_font_size_override("font_size", 15 if _tiny() else _fs(24, 18, 20))
	for font_state: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_focus_color", "font_disabled_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(font_state, WQColors.INK)
	button.pressed.connect(_on_token_pressed.bind(index))
	return button


# --- Stage 3: complete the sentence (continuous blank line) -------------------

func _build_fill_blank() -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	column.name = "FillBlankColumn"
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))

	var sentence: String = str(current_item().get("sentence", ""))
	var parts: PackedStringArray = sentence.split("___", true)
	var before: String = parts[0].strip_edges() if parts.size() > 0 else ""
	var after: String = parts[1].strip_edges() if parts.size() > 1 else ""

	var panel: PanelContainer = PanelContainer.new()
	panel.name = "SentencePanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var panel_box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.94), TEAL, 14)
	panel_box.set_border_width_all(3)
	panel_box.content_margin_left = UIKit.px(12.0)
	panel_box.content_margin_right = UIKit.px(12.0)
	panel_box.content_margin_top = UIKit.px(10.0)
	panel_box.content_margin_bottom = UIKit.px(10.0)
	panel.add_theme_stylebox_override("panel", panel_box)

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "FillSentenceRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	panel.add_child(row)

	# No wrapping on any piece: the three labels keep their natural widths, so
	# the sentence always reads left-to-right on one line (wrapping here once
	# squeezed the tail label letter-by-letter in the capture QA).
	if not before.is_empty():
		var before_label: Label = UIKit.display_label(before, 26, WQColors.INK)
		before_label.name = "SentenceBeforeLabel"
		before_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		before_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		before_label.add_theme_font_size_override("font_size", _fs(26, 19, 22))
		before_label.add_theme_constant_override("outline_size", 0)
		row.add_child(before_label)

	# The blank is one drawn continuous line (BlankLine, no underscore
	# glyphs, no box): a traditional worksheet answer blank. The answer
	# word, once chosen correctly, is revealed over the line by BlankLabel.
	var blank_slot: Control = Control.new()
	blank_slot.name = "BlankSlot"
	blank_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	blank_slot.custom_minimum_size = Vector2(_th(132.0, 104.0, 76.0, 104.0), _th(36.0, 32.0, 28.0, 32.0))
	blank_slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	blank_slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(blank_slot)

	var blank_line: BlankLine = BlankLine.new()
	blank_line.name = "BlankLine"
	blank_line.set_anchors_preset(Control.PRESET_FULL_RECT)
	blank_slot.add_child(blank_line)

	_blank_label = UIKit.display_label("", 26, WQColors.WOOD_DARK)
	_blank_label.name = "BlankLabel"
	_blank_label.visible = false
	_blank_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_blank_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_blank_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_blank_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blank_label.add_theme_font_size_override("font_size", _fs(28, 21, 24))
	_blank_label.add_theme_color_override("font_color", Color(0.10, 0.44, 0.14))
	_blank_label.add_theme_constant_override("outline_size", 0)
	blank_slot.add_child(_blank_label)
	# Resize rebuilds recreate the blank: a fill item already solved before
	# the resize must show its word again (gated on item_solved only).
	if item_solved:
		_blank_label.text = str(current_item().get("answer", ""))
		_blank_label.visible = true

	if not after.is_empty():
		var after_label: Label = UIKit.display_label(after, 26, WQColors.INK)
		after_label.name = "SentenceAfterLabel"
		after_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		after_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		after_label.add_theme_font_size_override("font_size", _fs(26, 19, 22))
		after_label.add_theme_constant_override("outline_size", 0)
		row.add_child(after_label)
	column.add_child(panel)

	var choices: Array = current_item().get("choices", []) as Array
	var choice_row: HBoxContainer = HBoxContainer.new()
	choice_row.name = "ChoicesRow"
	choice_row.alignment = BoxContainer.ALIGNMENT_CENTER
	choice_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	choice_row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	column.add_child(choice_row)
	_choice_buttons.clear()
	for slot: int in choices.size():
		var button: Button = _make_word_choice_button(slot, str(choices[slot]))
		button.name = "ChoiceButton_%d" % slot
		choice_row.add_child(button)
		_choice_buttons.append(button)
	_refresh_choices()
	return column


# --- Stage 5: comprehension question with illustrated cards -------------------

func _build_question_choices() -> Control:
	# The comprehension question itself lives in the Level 1 banner above
	# (see _build_game_panel); this column is only the three answer cards.
	var column: VBoxContainer = VBoxContainer.new()
	column.name = "QuestionColumn"
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(_th(6.0, 5.0, 3.0, 5.0))))

	# Explicit MULTIPLE CHOICE heading above the three cards.
	var mc_row: HBoxContainer = HBoxContainer.new()
	mc_row.name = "MultipleChoiceRow"
	mc_row.alignment = BoxContainer.ALIGNMENT_CENTER
	mc_row.add_theme_constant_override("separation", int(round(_th(6.0, 5.0, 4.0, 5.0))))
	column.add_child(mc_row)
	var mc_star: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_STAR,
		Vector2(UIKit.px(_th(20.0, 18.0, 15.0, 18.0)), UIKit.px(_th(20.0, 18.0, 15.0, 18.0))))
	mc_star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mc_row.add_child(mc_star)
	var mc_label: Label = UIKit.display_label("MULTIPLE CHOICE", 17, Color(0.05, 0.35, 0.38))
	mc_label.name = "MultipleChoiceLabel"
	mc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mc_label.add_theme_font_size_override("font_size", int(round(_th(17.0, 15.0, 13.0, 15.0))))
	mc_label.add_theme_constant_override("outline_size", 0)
	mc_row.add_child(mc_label)
	var mc_star2: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_STAR,
		Vector2(UIKit.px(_th(20.0, 18.0, 15.0, 18.0)), UIKit.px(_th(20.0, 18.0, 15.0, 18.0))))
	mc_star2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mc_row.add_child(mc_star2)

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "ChoicesRow"
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(7.0))))
	column.add_child(row)
	_choice_buttons.clear()
	var choices: Array = current_item().get("choices", []) as Array
	var pictures: Array = current_item().get("pictures", []) as Array
	# One uniform height for all three cards, sized by the LONGEST answer:
	# identical dimensions regardless of each sentence's length.
	var uniform_height: float = 0.0
	for choice: Variant in choices:
		uniform_height = maxf(uniform_height, _estimate_card_height(str(choice)))
	for slot: int in choices.size():
		var picture_kind: String = str(pictures[slot]) if slot < pictures.size() else "purse"
		var button: Button = _make_question_choice_button(slot, str(choices[slot]), picture_kind, uniform_height)
		row.add_child(button)
		_choice_buttons.append(button)
	_refresh_choices()
	return column


## Estimated card height for one answer: picture tier + wrapped text lines
## at the card's minimum inner width + padding. Used to give all three
## cards one uniform height driven by the longest answer.
func _estimate_card_height(text: String) -> float:
	var caption_font: int = 12 if _tiny() else _fs(16, 13, 15)
	var badge_side_est: float = maxf(_th(36.0, 32.0, 28.0, 32.0), 24.0)
	var inner_width: float = _th(176.0, 150.0, 110.0, 150.0) - badge_side_est \
		- _th(8.0, 7.0, 5.0, 7.0) - 24.0
	var chars_per_line: float = maxf(inner_width / (float(caption_font) * 0.62), 8.0)
	var text_lines: int = clampi(int(ceil(float(text.length()) / chars_per_line)), 1, 3)
	var text_height: float = float(text_lines) * float(caption_font) * 1.45
	return _th(110.0, 88.0, 56.0, 88.0) \
		+ _th(4.0, 3.0, 2.0, 3.0) + text_height + _th(18.0, 16.0, 12.0, 16.0)


func _make_question_choice_button(slot: int, text: String, picture_kind: String, card_height: float) -> Button:
	var button: Button = Button.new()
	button.name = "ChoiceCard_%s" % SLOT_LETTERS[slot]
	button.text = ""
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.tooltip_text = "Choose this answer"
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Height is computed from the card's own content below (picture tier +
	# estimated wrapped-text lines + padding) and applied as the minimum
	# height before returning: a Button is not a container, so anchored
	# children's minimums never propagate to it (a zero minimum collapsed
	# the card to its stylebox insets and clipped the text).
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.custom_minimum_size = Vector2(_th(176.0, 150.0, 110.0, 150.0), card_height)
	button.pressed.connect(_on_choice_pressed.bind(slot))

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", int(round(UIKit.px(6.0))))
	margin.add_theme_constant_override("margin_right", int(round(UIKit.px(6.0))))
	margin.add_theme_constant_override("margin_top", int(round(UIKit.px(5.0))))
	margin.add_theme_constant_override("margin_bottom", int(round(UIKit.px(5.0))))
	button.add_child(margin)

	var card_column: VBoxContainer = VBoxContainer.new()
	card_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_column.add_theme_constant_override("separation", int(round(_th(4.0, 3.0, 2.0, 3.0))))
	margin.add_child(card_column)

	# A real 3D miniature of the answer action (StudentVignette pattern):
	# pooled per slot and re-parented here, so cards never rebuild rigs.
	# The picture fills the card width at a tiered height; the badge+text
	# row below is a dedicated region that expands to the card height, so
	# wrapped answer text always stays inside the border.
	var picture: SchoolStoryVignette = _take_vignette(slot)
	picture.apply_picture(picture_kind)
	picture.custom_minimum_size = Vector2(0.0, _th(110.0, 88.0, 56.0, 88.0))
	picture.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	card_column.add_child(picture)

	var text_row: HBoxContainer = HBoxContainer.new()
	text_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text_row.add_theme_constant_override("separation", int(round(_th(8.0, 7.0, 5.0, 7.0))))
	card_column.add_child(text_row)

	var badge: PanelContainer = PanelContainer.new()
	badge.name = "ChoiceBadge_%s" % SLOT_LETTERS[slot]
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var badge_side: float = maxf(_th(36.0, 32.0, 28.0, 32.0), 24.0)
	badge.custom_minimum_size = Vector2(badge_side, badge_side)
	# Identical strong navy-teal badge on every card: A/B/C read instantly,
	# and no badge color can hint at the correct answer.
	var badge_fill: Color = Color(0.07, 0.32, 0.42)
	var badge_box: StyleBoxFlat = _flat_box(badge_fill, Color(0.04, 0.20, 0.28), int(badge_side * 0.5))
	badge_box.set_border_width_all(3)
	badge.add_theme_stylebox_override("panel", badge_box)
	var badge_label: Label = UIKit.display_label(SLOT_LETTERS[slot], 15, Color(1.0, 0.99, 0.94))
	badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_label.add_theme_font_size_override("font_size", int(round(_th(20.0, 18.0, 16.0, 18.0))))
	badge_label.add_theme_constant_override("outline_size", 0)
	badge.add_child(badge_label)
	text_row.add_child(badge)

	var text_label: Label = UIKit.body_medium_label(text, 16, true, true)
	text_label.name = "ChoiceText_%s" % SLOT_LETTERS[slot]
	text_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var caption_font: int = 12 if _tiny() else _fs(16, 13, 15)
	text_label.add_theme_font_size_override("font_size", caption_font)
	text_label.add_theme_color_override("font_color", WQColors.INK)
	text_label.add_theme_constant_override("outline_size", 0)
	text_row.add_child(text_label)
	# Height was reserved up front (uniform across the three cards, driven
	# by the longest answer) via card_height; nothing more to compute here.
	return button


# -----------------------------------------------------------------------------
# Footer (pinned below the scroll area): BACK | guidance | NEXT
# -----------------------------------------------------------------------------

func _build_footer() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "Footer"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(7.0))))

	# No guidance strip and no BACK here: the footer is navigation only with
	# NEXT at the lower-right; BACK lives in the header's upper-left.
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)

	_next_button = _pill_button("NEXT  ›", true, Vector2(190.0, 88.0))
	_next_button.name = "NextButton"
	# Dark text on the disabled grey face, so a not-yet-ready NEXT still reads
	# clearly as a button (white on grey was low-contrast over the 3D backdrop).
	_next_button.add_theme_color_override("font_disabled_color", Color(0.30, 0.22, 0.12))
	_next_button.disabled = not item_solved
	_next_button.pressed.connect(_on_next_pressed)
	row.add_child(_next_button)
	_refresh_next()
	return row


# -----------------------------------------------------------------------------
# Refresh
# -----------------------------------------------------------------------------

func _refresh_all() -> void:
	_refresh_progress()
	_refresh_word_progress()
	_refresh_stage_strip()
	_refresh_feedback()
	_refresh_next()
	_refresh_choices()
	_refresh_tokens()


func _refresh_progress() -> void:
	if _progress_label != null and is_instance_valid(_progress_label):
		_progress_label.text = _progress_text()
	if _score_label != null and is_instance_valid(_score_label):
		_score_label.text = _score_text()
	if _progress_bar != null and is_instance_valid(_progress_bar):
		_progress_bar.value = float(completed_count)


func _refresh_feedback() -> void:
	if _feedback_label == null or not is_instance_valid(_feedback_label):
		return
	_feedback_label.text = feedback_text
	var colour: Color = WQColors.INK_SOFT
	if feedback_kind == "correct":
		colour = Color(0.10, 0.44, 0.14)
	elif feedback_kind == "wrong":
		colour = Color(0.70, 0.12, 0.12)
	elif feedback_kind == "hint":
		colour = Color(0.55, 0.32, 0.08)
	_feedback_label.add_theme_color_override("font_color", colour)


func _refresh_next() -> void:
	if _next_button != null and is_instance_valid(_next_button):
		var ready: bool = item_solved and not _advancing
		_next_button.disabled = not ready
		_next_button.modulate = Color.WHITE


func _refresh_choices() -> void:
	var answer_index: int = int(current_item().get("answer_index", -1))
	for slot: int in _choice_buttons.size():
		var button: Button = _choice_buttons[slot]
		if button == null or not is_instance_valid(button):
			continue
		var kind: String = "normal"
		if _solved_choice_slot == slot or (item_solved and slot == answer_index):
			kind = "correct"
		elif _wrong_choices.has(slot):
			kind = "wrong"
		button.disabled = _wrong_choices.has(slot) or _solved_choice_slot == slot
		for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
			button.add_theme_stylebox_override(state, _choice_box(slot, kind, state))
		button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		button.add_theme_stylebox_override("disabled", _choice_box(slot, kind, "normal"))


func _refresh_tokens() -> void:
	for entry: Dictionary in _tokens:
		var button: Button = entry.get("button") as Button
		if button == null or not is_instance_valid(button):
			continue
		var word: String = str(entry.get("word", ""))
		var index: int = int(entry.get("index", -1))
		var state: String = "plain"
		if item_solved and word == _found_word:
			state = "found"
		elif index == _last_wrong_token:
			state = "wrong"
		elif word == str(current_item().get("answer", "")).to_lower():
			# Only the requested word gets the strong treatment; other review
			# words stay as a soft tint so the target is unmistakable.
			state = "target"
		elif _target_listed(word):
			state = "soft"
		for style_state: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			button.add_theme_stylebox_override(style_state, _token_box(word, state))


# -----------------------------------------------------------------------------
# Audio (one female Zira speaker; speakers never touch answers)
# -----------------------------------------------------------------------------

## ONE consistent female speaker. Recorded Zira clips win; the only fallback
## is explicitly female-selected device TTS, which fails closed.
func _speak_word_female(word: String) -> bool:
	WordTrailAudio.stop()
	if Session1Audio.has_simulate_word(word):
		var stream: AudioStream = Session1Audio.simulate_word_stream(word)
		return stream != null and AudioManager.play_voice(stream)
	return WordTrailAudio.speak_female_word(word)


func _speak_sentence_female(sentence: String) -> bool:
	WordTrailAudio.stop()
	if Session1Audio.has_simulate_sentence(sentence):
		return Session1Audio.play_simulate_sentence(sentence)
	return WordTrailAudio.speak_female_sentence(sentence)


func _speaker_text() -> String:
	match current_kind():
		KIND_LISTEN:
			return str(current_item().get("spoken", current_item().get("answer", "")))
		KIND_FIND:
			return str(current_item().get("sentence", ""))
		KIND_FILL:
			# Read the sentence around the blank without ever saying the answer.
			return str(current_item().get("sentence", "")).replace("___", "...")
		KIND_STORY:
			return str(current_item().get("text", ""))
		KIND_QUESTION:
			return str(current_item().get("question", ""))
	return ""


func _pulse_speaker() -> void:
	if _speaker_button == null or not is_instance_valid(_speaker_button):
		return
	_speaker_button.pivot_offset = _speaker_button.size * 0.5
	_speaker_button.scale = Vector2.ONE
	if _speaker_tween != null and _speaker_tween.is_valid():
		_speaker_tween.kill()
	_speaker_tween = create_tween()
	_speaker_tween.tween_property(_speaker_button, "scale", Vector2(1.16, 1.16), 0.12) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_speaker_tween.tween_property(_speaker_button, "scale", Vector2.ONE, 0.22) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_speaker_tween.tween_property(_speaker_button, "scale", Vector2(1.10, 1.10), 0.12)
	_speaker_tween.tween_property(_speaker_button, "scale", Vector2.ONE, 0.20) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func _on_speaker_pressed() -> void:
	if completed:
		return
	speaker_press_count += 1
	_pulse_speaker()
	var text: String = _speaker_text()
	if text.is_empty():
		return
	last_audio_request = text
	if current_kind() == KIND_LISTEN:
		last_audio_ok = _speak_word_female(text)
	else:
		last_audio_ok = _speak_sentence_female(text)
	audio_unavailable = not last_audio_ok
	_sync_audio_status()


## The audio status line exists only for the honest failure message; while
## audio plays successfully the pulsing speaker button is the indicator.
func _sync_audio_status() -> void:
	if _audio_status != null and is_instance_valid(_audio_status):
		_audio_status.text = _audio_status_text()
		_audio_status.visible = audio_unavailable
		_audio_status.add_theme_color_override("font_color",
			Color(0.70, 0.12, 0.12) if audio_unavailable else Color(0.45, 0.26, 0.06))


## Autoplays the Stage 1 word once per item (also in practice). It never
## selects an answer, and a resize rebuild does not replay it.
func _speak_item_word_if_needed() -> void:
	if completed or current_kind() != KIND_LISTEN:
		return
	var key: String = ("practice:%d" % practice_index) if in_practice else ("main:%d" % item_index)
	if _spoken_key == key:
		return
	_spoken_key = key
	auto_speak_count += 1
	_pulse_speaker()
	var word: String = str(current_item().get("spoken", current_item().get("answer", "")))
	last_audio_request = word
	last_audio_ok = _speak_word_female(word)
	audio_unavailable = not last_audio_ok
	_sync_audio_status()


# -----------------------------------------------------------------------------
# Interaction: word choices (Stages 1, 3, 5) and sentence tokens (Stages 2, 4)
# -----------------------------------------------------------------------------

func _word_stats_for(key: String) -> Dictionary:
	var stats: Dictionary = word_stats.get(key, {}) as Dictionary
	if not stats.has("correct_first"):
		stats["correct_first"] = 0
	if not stats.has("missed_first"):
		stats["missed_first"] = 0
	word_stats[key] = stats
	return stats


## Records the first wrong attempt of the current item exactly once. In the
## main run it feeds the per-word mastery stats and the missed list; practice
## attempts never touch the recorded run.
func _note_wrong_attempt() -> void:
	if item_missed:
		return
	item_missed = true
	if in_practice:
		return
	var key: String = str(current_item().get("word_key", "")).to_lower()
	var stats: Dictionary = _word_stats_for(key)
	stats["missed_first"] = int(stats.get("missed_first", 0)) + 1
	word_stats[key] = stats
	var display: String = current_word()
	if not display.is_empty() and not missed_words.has(display):
		missed_words.append(display)


func _note_solved() -> void:
	item_solved = true
	if in_practice:
		practice_outcome[str(current_item().get("word_key", "")).to_lower()] = not item_missed
		return
	completed_count = mini(completed_count + 1, TOTAL_ITEMS)
	solved_items[item_index] = true
	if not item_missed:
		score += 1
		var key: String = str(current_item().get("word_key", "")).to_lower()
		var stats: Dictionary = _word_stats_for(key)
		stats["correct_first"] = int(stats.get("correct_first", 0)) + 1
		word_stats[key] = stats


func _on_choice_pressed(slot: int) -> void:
	if item_solved or completed:
		return
	if slot < 0 or slot >= _choice_buttons.size() or _wrong_choices.has(slot):
		return
	var answer_index: int = int(current_item().get("answer_index", -1))
	if slot == answer_index:
		_solved_choice_slot = slot
		feedback_text = "Great job! That's correct!"
		feedback_kind = "correct"
		Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
		_guide_react(true)
		if current_kind() == KIND_FILL and _blank_label != null and is_instance_valid(_blank_label):
			_blank_label.text = str(current_item().get("answer", ""))
			_blank_label.visible = true
		_note_solved()
		_refresh_all()
		return
	_wrong_choices.append(slot)
	_note_wrong_attempt()
	feedback_text = "Good try! Look again and choose another answer."
	feedback_kind = "wrong"
	Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
	_guide_react(false)
	_refresh_all()


func _on_token_pressed(token_index: int) -> void:
	if item_solved or completed:
		return
	if token_index < 0 or token_index >= _tokens.size():
		return
	var entry: Dictionary = _tokens[token_index]
	var word: String = str(entry.get("word", ""))
	var target: String = str(current_item().get("answer", "")).to_lower()
	if word == target:
		_found_word = target
		_last_wrong_token = -1
		feedback_text = "Yes! You found '%s'." % current_word()
		feedback_kind = "correct"
		Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
		_guide_react(true)
		_note_solved()
		_refresh_all()
		return
	_last_wrong_token = token_index
	_note_wrong_attempt()
	feedback_text = "Good try! Look for '%s'." % current_word()
	feedback_kind = "wrong"
	Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
	_guide_react(false)
	_refresh_all()


func _guide_react(success: bool) -> void:
	if _presentation != null:
		_presentation.guide_react(success)


func _on_next_pressed() -> void:
	if _advancing or not item_solved or completed:
		return
	_advancing = true
	next_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if in_practice:
		practice_index += 1
		if practice_index >= practice_items.size():
			in_practice = false
			completed = true
			_advancing = false
			_rebuild()
			return
		_reset_item_state()
		_advancing = false
		_rebuild()
		return
	item_index += 1
	if item_index >= items.size():
		_advancing = false
		_finish_mission()
		return
	_reset_item_state()
	_advancing = false
	_rebuild()


func _reset_item_state() -> void:
	item_solved = false
	item_missed = false
	feedback_text = ""
	feedback_kind = ""
	_wrong_choices.clear()
	_solved_choice_slot = -1
	_last_wrong_token = -1
	_found_word = ""


# -----------------------------------------------------------------------------
# Completion: record once, report mastery, offer missed-word practice
# -----------------------------------------------------------------------------

func _finish_mission() -> void:
	completed = true
	in_practice = false
	WordTrailAudio.stop()
	if not completion_recorded:
		completion_recorded = true
		GameState.record_word_trail_step(LOCATION_ID, STEP_ID, score, TOTAL_ITEMS,
			missed_words.duplicate())
		GameState.record_attempt(LOCATION_ID, score, TOTAL_ITEMS)
		GameState.record_competency(COMPETENCY_CODE,
			float(score) / float(maxi(TOTAL_ITEMS, 1)))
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
	panel.custom_minimum_size = Vector2(UIKit.px(_lv(640.0, 540.0, 560.0)), 0.0)
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.92), TEAL, 24)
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
	column.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	panel.add_child(column)

	var trophy_row: HBoxContainer = HBoxContainer.new()
	trophy_row.alignment = BoxContainer.ALIGNMENT_CENTER
	trophy_row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	column.add_child(trophy_row)
	var trophy: Trophy = Trophy.new()
	trophy.name = "CompletionTrophy"
	var trophy_side: float = UIKit.px(_lv(112.0, 82.0, 96.0))
	trophy.custom_minimum_size = Vector2(trophy_side, trophy_side)
	trophy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	trophy_row.add_child(trophy)

	var stars_row: HBoxContainer = HBoxContainer.new()
	stars_row.name = "CompletionStars"
	stars_row.alignment = BoxContainer.ALIGNMENT_CENTER
	stars_row.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	trophy_row.add_child(stars_row)
	for index: int in 3:
		var star: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_STAR,
			Vector2(UIKit.px(44.0 - float(index) * 4.0), UIKit.px(44.0 - float(index) * 4.0)))
		star.name = "CompletionStar%d" % (index + 1)
		star.modulate = Color.WHITE if index < earned_stars() else Color(0.62, 0.60, 0.56)
		stars_row.add_child(star)

	var title: Label = UIKit.display_label("GREAT JOB!", 34, Color(0.08, 0.42, 0.40))
	title.name = "CompletionTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", _fs(34, 25, 28))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)

	var subtitle: Label = UIKit.body_medium_label(
		"You completed the Final Word Quest!", 19, true, true)
	subtitle.name = "CompletionSubtitle"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_font_size_override("font_size", _fs(19, 15, 16))
	subtitle.add_theme_color_override("font_color", WQColors.GREEN_DEEP)
	subtitle.add_theme_constant_override("outline_size", 0)
	column.add_child(subtitle)

	var score_line: Label = UIKit.display_label(
		"Correct answers: %d / %d" % [score, TOTAL_ITEMS], 22, WQColors.WOOD_DARK)
	score_line.name = "CompletionScore"
	score_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_line.add_theme_font_size_override("font_size", _fs(22, 17, 19))
	score_line.add_theme_constant_override("outline_size", 0)
	column.add_child(score_line)

	var stats_line: Label = UIKit.body_medium_label(
		"Incorrect answers: %d    Accuracy: %d%%" % [TOTAL_ITEMS - score, accuracy_percent()],
		16, true, true)
	stats_line.name = "CompletionStats"
	stats_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats_line.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	stats_line.add_theme_color_override("font_color", WQColors.INK_SOFT)
	stats_line.add_theme_constant_override("outline_size", 0)
	column.add_child(stats_line)

	var stars_line: Label = UIKit.body_medium_label(
		"Stars earned: %d / 3" % earned_stars(), 16, true, true)
	stars_line.name = "CompletionStarsEarned"
	stars_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stars_line.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	stars_line.add_theme_color_override("font_color", Color(0.55, 0.36, 0.08))
	stars_line.add_theme_constant_override("outline_size", 0)
	column.add_child(stars_line)

	column.add_child(_build_completion_words())
	if not practice_outcome.is_empty():
		var practiced: Array[String] = []
		for word: String in TARGET_WORDS:
			if practice_outcome.has(word.to_lower()):
				practiced.append(word)
		var note: Label = UIKit.body_medium_label(
			"You practiced: %s" % ", ".join(practiced), 15, true, true)
		note.name = "CompletionPracticeNote"
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.add_theme_font_size_override("font_size", _fs(15, 12, 13))
		note.add_theme_color_override("font_color", Color(0.08, 0.42, 0.40))
		note.add_theme_constant_override("outline_size", 0)
		column.add_child(note)

	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.name = "CompletionButtons"
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	column.add_child(buttons)

	var has_practice: bool = not practice_words().is_empty()
	if has_practice:
		var practice_button: Button = _pill_button("PRACTICE MISSED WORDS", true, Vector2(250.0, 88.0))
		practice_button.name = "PracticeMissedButton"
		practice_button.add_theme_font_size_override("font_size", _fs(16, 13, 14))
		practice_button.pressed.connect(_on_practice_missed_pressed)
		buttons.add_child(practice_button)

	var again: Button = _pill_button("PLAY AGAIN", not has_practice, Vector2(210.0, 88.0))
	again.name = "PracticeAgainButton"
	again.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	again.pressed.connect(_on_practice_again_pressed)
	buttons.add_child(again)

	var back_map: Button = _pill_button("BACK TO MAP", false, Vector2(210.0, 88.0))
	back_map.name = "BackToMapButton"
	back_map.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	back_map.pressed.connect(_on_back_to_map_pressed)
	buttons.add_child(back_map)
	return centre


func _build_completion_words() -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	column.name = "CompletionWords"
	column.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	column.add_child(_completion_word_group("Words You Mastered:", mastered_words(), true))
	column.add_child(_completion_word_group("Words to Practice:", practice_words(), false))
	return column


func _completion_word_group(heading: String, words: Array[String], mastered: bool) -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	var title: Label = UIKit.body_medium_label(heading, 15, true, false)
	title.name = "CompletionMasteredTitle" if mastered else "CompletionPracticeTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", _fs(15, 12, 13))
	title.add_theme_color_override("font_color",
		Color(0.10, 0.44, 0.14) if mastered else Color(0.70, 0.38, 0.06))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)

	if words.is_empty():
		var empty_text: String = "Keep practicing!" if mastered else "You mastered every word!"
		var empty_label: Label = UIKit.body_medium_label(empty_text, 15, true, true)
		empty_label.name = "CompletionMasteredEmpty" if mastered else "CompletionPracticeEmpty"
		empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_label.add_theme_font_size_override("font_size", _fs(15, 12, 13))
		empty_label.add_theme_color_override("font_color", WQColors.INK_SOFT)
		empty_label.add_theme_constant_override("outline_size", 0)
		column.add_child(empty_label)
		return column

	# Balanced rows of at most five chips, so a short remainder row is centred
	# instead of leaving one orphan chip.
	var row_index: int = 0
	while row_index < words.size():
		var words_row: HBoxContainer = HBoxContainer.new()
		words_row.alignment = BoxContainer.ALIGNMENT_CENTER
		words_row.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
		column.add_child(words_row)
		var end: int = mini(row_index + 5, words.size())
		for index: int in range(row_index, end):
			words_row.add_child(_completion_chip(words[index], mastered))
		row_index = end
	return column


func _completion_chip(word: String, mastered: bool) -> PanelContainer:
	var chip: PanelContainer = PanelContainer.new()
	chip.name = ("MasteredChip_%s" % word.to_lower()) if mastered else ("PracticeChip_%s" % word.to_lower())
	chip.custom_minimum_size = Vector2(UIKit.px(72.0), UIKit.px(38.0))
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill: Color = Color(0.82, 0.96, 0.84) if mastered else Color(1.0, 0.90, 0.68)
	var edge: Color = Color(0.16, 0.48, 0.22) if mastered else Color(0.82, 0.56, 0.12)
	var chip_box: StyleBoxFlat = _flat_box(fill, edge, 10)
	chip_box.set_border_width_all(2)
	chip.add_theme_stylebox_override("panel", chip_box)
	var label_text: String = ("%s ✓" % word) if mastered else ("%s !" % word)
	var chip_label: Label = UIKit.display_label(label_text, 18, WQColors.INK)
	chip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chip_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	chip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip_label.add_theme_font_size_override("font_size", _fs(18, 15, 16))
	chip_label.add_theme_constant_override("outline_size", 0)
	chip.add_child(chip_label)
	return chip


func _on_practice_missed_pressed() -> void:
	if not completed or practice_words().is_empty():
		return
	practice_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	practice_items = _build_practice_items(practice_words())
	practice_outcome.clear()
	practice_index = 0
	in_practice = true
	completed = false
	_reset_item_state()
	_rebuild()


## One listen-and-choose item per missed word; distractors are the next two
## review words in TARGET_WORDS order, the answer rotates position by index.
func _build_practice_items(words: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for word: String in words:
		var index: int = TARGET_WORDS.find(word)
		var choices: Array[String] = []
		choices.append(TARGET_WORDS[(index + 1) % TARGET_WORDS.size()])
		choices.append(TARGET_WORDS[(index + 2) % TARGET_WORDS.size()])
		choices.insert(index % 3, word)
		out.append({
			"kind": KIND_LISTEN,
			"stage": 1,
			"word": word,
			"word_key": word.to_lower(),
			"spoken": word,
			"choices": choices,
			"answer": word,
			"answer_index": choices.find(word),
		})
	return out


func _on_practice_again_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	item_index = 0
	completed_count = 0
	score = 0
	missed_words.clear()
	word_stats.clear()
	solved_items.clear()
	completed = false
	completion_recorded = false
	in_practice = false
	practice_items.clear()
	practice_index = 0
	practice_outcome.clear()
	last_audio_request = ""
	last_audio_ok = false
	audio_unavailable = false
	speaker_press_count = 0
	auto_speak_count = 0
	_spoken_key = ""
	next_press_count = 0
	_reset_item_state()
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
		"The final challenge content could not be read. Please go back and try again.",
		16, true, true)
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
	home_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if suppress_navigation:
		return
	GameState.active_session_id = LOCATION_ID
	SceneRouter.goto_scene_faded(WORD_TRAIL_SCENE)


func _on_back_to_map_pressed() -> void:
	home_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if suppress_navigation:
		return
	GameState.active_session_id = ""
	SceneRouter.goto_scene_faded(MAP_SCENE)


# -----------------------------------------------------------------------------
# Shared widgets and styles
# -----------------------------------------------------------------------------

## Header BACK button: warm cream plaque, brown border, left chevron + BACK.
## Tiered minimum size keeps it comfortably tappable at every landscape
## height without growing the header row beyond its other plaques.
func _make_header_back_button() -> Button:
	var button: Button = Button.new()
	button.name = "BackButton"
	button.text = "‹ BACK"
	button.focus_mode = Control.FOCUS_NONE
	button.clip_text = false
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.tooltip_text = "Back to School hub"
	button.custom_minimum_size = Vector2(_th(118.0, 104.0, 92.0, 104.0), _th(64.0, 52.0, 36.0, 52.0))
	button.add_theme_font_override("font", UIKit.font_display_face())
	button.add_theme_font_size_override("font_size", int(round(_th(19.0, 17.0, 15.0, 17.0))))
	for font_state: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_focus_color", "font_disabled_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(font_state, Color(0.42, 0.26, 0.10))
	button.add_theme_stylebox_override("normal", _header_back_box(false))
	button.add_theme_stylebox_override("hover", _header_back_box(false, true))
	button.add_theme_stylebox_override("pressed", _header_back_box(true))
	button.add_theme_stylebox_override("hover_pressed", _header_back_box(true))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.add_theme_stylebox_override("disabled", _header_back_box(false))
	button.pressed.connect(_on_back_pressed)
	PressFeedback.attach(button)
	return button


func _header_back_box(pressed: bool, hover: bool = false) -> StyleBoxFlat:
	var fill: Color = Color(1.0, 0.97, 0.88)
	if hover:
		fill = Color(1.0, 0.99, 0.94)
	if pressed:
		fill = Color(0.95, 0.88, 0.72)
	var box: StyleBoxFlat = _flat_box(fill, Color(0.42, 0.26, 0.10), 12)
	box.set_border_width_all(3)
	box.content_margin_left = UIKit.px(8.0)
	box.content_margin_right = UIKit.px(8.0)
	box.content_margin_top = UIKit.px(4.0)
	box.content_margin_bottom = UIKit.px(4.0)
	if not pressed:
		box.shadow_color = Color(0.10, 0.05, 0.02, 0.22)
		box.shadow_size = 3
		box.shadow_offset = Vector2(0.0, 2.0)
	return box


func _pill_button(text: String, primary: bool, min_size: Vector2) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.clip_text = false
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	# Tiered height replaces the px(88) design height at short viewports:
	# px() floors at 0.68 scale, which used to force a 60px footer even at
	# 360px tall. Desktop keeps the full 88px target.
	var pill_height: float = _th(88.0, 60.0, 48.0, 64.0) if min_size.y >= 88.0 \
		else maxf(UIKit.px(min_size.y), _touch_floor())
	button.custom_minimum_size = Vector2(
		maxf(UIKit.px(min_size.x), _touch_floor()), pill_height)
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
	box.content_margin_left = UIKit.px(7.0)
	box.content_margin_right = UIKit.px(7.0)
	box.content_margin_top = UIKit.px(1.0)
	box.content_margin_bottom = UIKit.px(1.0)
	return box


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
	var box: StyleBoxFlat = _flat_box(fill, edge, 44)
	box.set_border_width_all(3)
	box.content_margin_left = UIKit.px(5.0)
	box.content_margin_right = UIKit.px(5.0)
	box.content_margin_top = UIKit.px(5.0)
	box.content_margin_bottom = UIKit.px(5.0)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.24)
	box.shadow_size = 4
	box.shadow_offset = Vector2(0.0, 2.0)
	return box


func _choice_box(slot: int, kind: String, state: String) -> StyleBoxFlat:
	var fill: Color = SLOT_COLORS[slot % SLOT_COLORS.size()]
	var face: Color = fill
	var edge: Color = fill.darkened(0.34)
	if state == "hover":
		face = fill.lightened(0.08)
	elif state == "pressed" or state == "hover_pressed":
		face = fill.darkened(0.06)
	if kind == "wrong":
		edge = Color(0.72, 0.14, 0.14)
		face = Color(1.0, 0.88, 0.88)
	elif kind == "correct":
		edge = Color(0.16, 0.48, 0.22)
		face = Color(0.82, 0.96, 0.84)
	var box: StyleBoxFlat = _flat_box(face, edge, 14)
	box.set_border_width_all(5 if kind != "normal" else 4)
	box.content_margin_left = UIKit.px(5.0)
	box.content_margin_right = UIKit.px(5.0)
	box.content_margin_top = UIKit.px(2.0)
	box.content_margin_bottom = UIKit.px(3.0)
	if kind == "correct":
		box.shadow_color = Color(0.30, 0.70, 0.35, 0.65)
		box.shadow_size = 6
		box.shadow_offset = Vector2(0.0, 3.0)
	else:
		box.shadow_color = Color(0.10, 0.05, 0.02, 0.22)
		box.shadow_size = 3
		box.shadow_offset = Vector2(0.0, 2.0)
	return box


## Sentence-token chip. States: plain, soft (a review word that is not the
## requested one: faint tint only), target (the requested word: strong fill
## and border), wrong, found. Plain words stay transparent so the sentence
## reads as flowing text and only the target looks like the answer.
func _token_box(word: String, state: String) -> StyleBoxFlat:
	var fill: Color = Color(0, 0, 0, 0)
	var edge: Color = Color(0, 0, 0, 0)
	if state == "target":
		fill = _word_color(word)
		edge = _word_color(word).darkened(0.35)
	elif state == "soft":
		var soft: Color = _word_color(word)
		fill = Color(soft.r, soft.g, soft.b, 0.30)
		edge = Color(soft.r, soft.g, soft.b, 0.45)
	if state == "wrong":
		fill = Color(1.0, 0.80, 0.76)
		edge = Color(0.72, 0.14, 0.14)
	elif state == "found":
		fill = Color(0.70, 0.94, 0.72)
		edge = Color(0.16, 0.48, 0.22)
	var box: StyleBoxFlat = _flat_box(fill, edge, 6)
	var border_width: int = 1
	if state == "target" or state == "wrong" or state == "found":
		border_width = 3
	elif state == "soft":
		border_width = 1
	box.set_border_width_all(border_width)
	box.content_margin_left = UIKit.px(4.0)
	box.content_margin_right = UIKit.px(4.0)
	box.content_margin_top = UIKit.px(2.0)
	box.content_margin_bottom = UIKit.px(2.0)
	return box


func _word_color(word: String) -> Color:
	return WORD_COLORS.get(word.to_lower(), WQColors.CREAM_WARM) as Color


# -----------------------------------------------------------------------------
# Layout metrics (QA aid: NEXT is pinned on screen; body fit is measured)
# -----------------------------------------------------------------------------

func _capture_layout_metrics() -> void:
	for _i: int in 3:
		await get_tree().process_frame
	if not is_inside_tree():
		return
	# No scroll container anywhere: "fits" means the whole page's minimum
	# height fits the viewport height, so nothing needs scrolling to reach.
	var page: Control = find_child("Page", true, false) as Control
	var content: float = page.get_combined_minimum_size().y if page != null else 0.0
	var available: float = _layout_size().y
	var next_visible: bool = false
	var next_button: Button = find_child("NextButton", true, false) as Button
	if next_button != null and next_button.is_visible_in_tree():
		var rect: Rect2 = next_button.get_global_rect()
		# Compare against the laid-out page rect: under a forced test size
		# the headless visible rect may legitimately differ from the forced
		# height, and the page is what the learner actually sees.
		var bounds: Rect2 = rect
		if page != null:
			bounds = page.get_global_rect()
		next_visible = rect.end.y <= bounds.end.y + 1.0 and rect.end.x <= bounds.end.x + 1.0 \
			and rect.position.y >= bounds.position.y - 1.0 and rect.position.x >= bounds.position.x - 1.0
	layout_metrics = {
		"viewport": _layout_size(),
		"content_height": content,
		"available_height": available,
		"fits": content <= available + 1.0,
		"next_visible": next_visible,
	}


# -----------------------------------------------------------------------------
# Drawn worksheet blank for Stage 3: one continuous solid line, no glyphs.
# -----------------------------------------------------------------------------

class BlankLine extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		if size.x < 8.0 or size.y < 6.0:
			return
		var y: float = size.y - 3.0
		draw_line(Vector2(1.0, y), Vector2(size.x - 1.0, y),
			Color(0.42, 0.26, 0.10), 3.0, true)


# -----------------------------------------------------------------------------
# Drawn trophy for the completion celebration (no trophy texture asset exists)
# -----------------------------------------------------------------------------

class Trophy extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 8.0 or h < 8.0:
			return
		var gold: Color = Color(0.98, 0.75, 0.25)
		var gold_dark: Color = Color(0.82, 0.56, 0.12)
		var gold_light: Color = Color(1.0, 0.88, 0.45)
		var cx: float = w * 0.5
		# Handles.
		draw_arc(Vector2(cx - w * 0.30, h * 0.34), w * 0.13, PI * 0.5, PI * 1.5, 20, gold_dark, maxf(w * 0.055, 2.0), true)
		draw_arc(Vector2(cx + w * 0.30, h * 0.34), w * 0.13, -PI * 0.5, PI * 0.5, 20, gold_dark, maxf(w * 0.055, 2.0), true)
		# Cup body.
		var cup: PackedVector2Array = PackedVector2Array([
			Vector2(cx - w * 0.30, h * 0.16), Vector2(cx + w * 0.30, h * 0.16),
			Vector2(cx + w * 0.24, h * 0.46), Vector2(cx + w * 0.10, h * 0.58),
			Vector2(cx - w * 0.10, h * 0.58), Vector2(cx - w * 0.24, h * 0.46),
		])
		draw_colored_polygon(cup, gold)
		draw_polyline(PackedVector2Array([
			cup[0], cup[1], cup[2], cup[3], cup[4], cup[5], cup[0],
		]), gold_dark, maxf(w * 0.03, 1.5), true)
		# Rim and shine.
		draw_rect(Rect2(cx - w * 0.32, h * 0.10, w * 0.64, h * 0.08), gold_light)
		draw_polyline(PackedVector2Array([
			Vector2(cx - w * 0.20, h * 0.22), Vector2(cx - w * 0.16, h * 0.44),
		]), Color(1.0, 0.96, 0.80, 0.85), maxf(w * 0.045, 2.0), true)
		# Star medallion in the cup.
		var star_c: Vector2 = Vector2(cx, h * 0.36)
		var outer: float = w * 0.13
		var inner: float = outer * 0.48
		var points: PackedVector2Array = PackedVector2Array()
		for i: int in 10:
			var angle: float = -PI * 0.5 + float(i) * PI / 5.0
			var radius: float = outer if i % 2 == 0 else inner
			points.append(star_c + Vector2(cos(angle), sin(angle)) * radius)
		draw_colored_polygon(points, Color(1.0, 0.97, 0.85))
		# Stem and base.
		draw_rect(Rect2(cx - w * 0.05, h * 0.58, w * 0.10, h * 0.14), gold_dark)
		draw_rect(Rect2(cx - w * 0.16, h * 0.72, w * 0.32, h * 0.09), gold)
		draw_rect(Rect2(cx - w * 0.20, h * 0.81, w * 0.40, h * 0.09), gold_dark)
