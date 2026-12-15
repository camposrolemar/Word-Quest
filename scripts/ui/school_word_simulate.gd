class_name SchoolWordSimulate
extends Control
## SESSION 8 / MAGLAMBING INTEGRATED SCHOOL / Activity 3 - SIMULATE:
## Maglambing Word Quest Final Challenge.
##
## The final challenge of the Word Quest journey, opened from the School hub's
## SIMULATE card and hosted over the live 3D village by ActivityOverlay3D.
##
## REFERENCE COMPOSITION. The target design puts the story, a story question
## with three illustrated answer cards and the word-hunt strip on ONE screen.
## The twenty authored items are therefore interleaved into ten paired screens:
## each screen pairs one word-hunt item (there are ten) with one other item
## (six comprehension questions, one event ordering, two character reflections
## and one read-aloud = ten). Every authored item is still completed and scored
## exactly once; NEXT enables only when BOTH halves of the pair are done.
##    A word hunt: the requested word is tapped inside the passage (or the
##      separate word-practice line for "I", which does not occur in the story).
##    A story task: illustrated A/B/C question, event ordering (tap to place,
##      no drag required), or read-aloud with a model reading and an honest
##      self-report (this project has no pronunciation assessment).
##
## Scoring follows the Farm / Gym SIMULATE precedent: `score` counts items
## answered correctly on the FIRST attempt (the read-aloud item completes but
## is never scored), the header shows completed items X / 20, and the step is
## recorded exactly once through
## `GameState.record_word_trail_step("school", "step3", ...)`.
## `record_attempt()` is never called: the final destination badge and journey
## completion still belong to step4 PLAY.
##
## Voice: ONE consistent Zira female speaker. Recorded Zira clips are used
## wherever they exist; the only fallback is explicitly female-selected
## device TTS, which fails closed with an honest on-screen note. Speaker
## buttons only touch audio and the sentence highlight - they never select,
## fill or solve an answer.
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
const GUIDE_GIRL: Texture2D = preload("res://assets/art/word_corner/guide_girl.svg")

## Pre-rendered 3D miniatures (rendered from the production Player3D rigs and
## the Quaternius story props by capture-time tooling, transparent background,
## one light rig). Every picture key carried by the Day 8 data has an entry.
## Missing files fall back to the flat storybook pictograms, so the screen
## never breaks on a partial install.
const SIMULATE_ART_DIR: String = "res://assets/art/school_simulate/"
const STORY_ART: String = SIMULATE_ART_DIR + "story.png"
const ANSWER_ART: Dictionary = {
	"sharing_story": SIMULATE_ART_DIR + "share.png",
	"returning": SIMULATE_ART_DIR + "share.png",
	"keeping": SIMULATE_ART_DIR + "keep.png",
	"throwing": SIMULATE_ART_DIR + "throw.png",
	"purse": SIMULATE_ART_DIR + "purse.png",
	"ball": SIMULATE_ART_DIR + "ball.png",
	"book": SIMULATE_ART_DIR + "book.png",
	"lola": SIMULATE_ART_DIR + "lola.png",
	"girl": SIMULATE_ART_DIR + "girl.png",
	"shopkeeper": SIMULATE_ART_DIR + "shopkeeper.png",
	"school": SIMULATE_ART_DIR + "school.png",
	"market": SIMULATE_ART_DIR + "market.png",
	"farm": SIMULATE_ART_DIR + "farm.png",
	"clock": SIMULATE_ART_DIR + "clock.png",
	"hiding": SIMULATE_ART_DIR + "hiding.png",
}

const LOCATION_ID: String = "school"
const STEP_ID: String = "step3"
const SESSION_TEXT: String = "SESSION 8"
const SCHOOL_TEXT: String = "MAGLAMBING INTEGRATED SCHOOL"
const STEP_TEXT: String = "STEP 3 – SIMULATE"
const TITLE_TEXT: String = "FINAL CHALLENGE: READ, FIND, AND SOLVE"
const TOTAL_ITEMS: int = 20
const PAIR_COUNT: int = 10
## The read-aloud item completes but is not scored (no pronunciation check).
const SCORABLE_ITEMS: int = 19

const KIND_WORD_HUNT: String = "word_hunt"
const KIND_COMPREHENSION: String = "comprehension"
const KIND_SEQUENCE: String = "sequence"
const KIND_REFLECTION: String = "reflection"
const KIND_READ_ALOUD: String = "read_aloud"

const TARGET_WORDS: Array[String] = ["I", "a", "the", "we", "can", "help", "said", "they", "is", "it"]

## One identity colour per word (keyed by lowercase word), used for the story
## highlight chips and the completion word bank.
const WORD_COLORS: Dictionary = {
	"i": Color(1.0, 0.72, 0.78), "a": Color(0.62, 0.85, 1.0),
	"the": Color(1.0, 0.93, 0.55), "we": Color(0.72, 0.95, 0.62),
	"can": Color(0.84, 0.78, 1.0), "help": Color(1.0, 0.80, 0.62),
	"said": Color(0.58, 0.90, 0.72), "they": Color(1.0, 0.66, 0.78),
	"is": Color(0.55, 0.82, 1.0), "it": Color(1.0, 0.90, 0.48),
}

## Strong letter-badge colours (white bold letters on top): coral A, blue B,
## green C. Deliberately much darker than the soft card fills.
const BADGE_COLORS: Array[Color] = [
	Color(0.80, 0.16, 0.20),
	Color(0.10, 0.34, 0.72),
	Color(0.10, 0.48, 0.20),
]

## Fixed A/B/C card colours, matching the reference's pink / blue / green.
const SLOT_COLORS: Array[Color] = [
	Color(1.0, 0.80, 0.84),
	Color(0.74, 0.88, 1.0),
	Color(0.76, 0.94, 0.74),
]
const SLOT_LETTERS: Array[String] = ["A", "B", "C"]

const INSTRUCTIONS: Array[String] = [
	"Read and listen to the story.",
	"Find and tap the requested word.",
	"Answer the question about the story.",
	"Arrange the events in the correct order.",
	"Read the story aloud with expression.",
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

const AUDIO_UNAVAILABLE: String = "Voice is not available here. Read the words aloud together!"
const AUDIO_READY: String = "Listen! Then tap the word in the story."


## Characters that wrap a word without being part of it. Internal punctuation
## (don't) is kept.
const TOKEN_PUNCTUATION: String = ".,!?:;\"'“”‘’"

## Warm reference palette.
const HEADER_FILL: Color = Color(0.95, 0.66, 0.30)
const HEADER_EDGE: Color = Color(0.42, 0.22, 0.07)
const HEADER_LIGHT: Color = Color(1.0, 0.82, 0.52)
const PLAQUE_GREEN: Color = Color(0.20, 0.50, 0.20)
const PLAQUE_GREEN_EDGE: Color = Color(0.10, 0.30, 0.10)
const QUESTION_FILL: Color = Color(1.0, 0.93, 0.66)
const QUESTION_EDGE: Color = Color(0.48, 0.28, 0.09)
const WOOD_FILL: Color = Color(0.62, 0.39, 0.18)
const WOOD_EDGE: Color = Color(0.28, 0.15, 0.05)
const TEAL: Color = Color(0.16, 0.55, 0.52)
const NEXT_GREEN: Color = Color(0.19, 0.58, 0.27)
const NEXT_EDGE: Color = Color(0.09, 0.34, 0.13)

## Set by a test harness so navigation can be exercised without leaving the tree.
static var suppress_navigation: bool = false

var story_passage: String = ""
var items: Array[Dictionary] = []
## Ten paired screens: {"hunt": Dictionary, "task": Dictionary}.
var pairs: Array[Dictionary] = []
var pair_index: int = 0
var completed_count: int = 0
var score: int = 0
var missed: Array[String] = []
## Each half of the pair completes on its own; NEXT needs both.
var hunt_solved: bool = false
var task_solved: bool = false
var pair_missed: bool = false
var completed: bool = false
var completion_recorded: bool = false
var feedback_text: String = ""
var feedback_kind: String = ""

# Word hunt state.
var _hunt_tokens: Array[Dictionary] = []
var _last_wrong_token: int = -1
var _hunt_wrong_count: int = 0
var _solved_hunt_word: String = ""
var _hunt_scored: bool = false
var _hunt_missed: bool = false

# Question state.
var _choice_buttons: Array[Button] = []
var _wrong_choices: Array[int] = []
var _solved_choice_slot: int = -1
var _task_scored: bool = false
var _task_missed: bool = false

# Event-ordering state.
var _sequence_order: Array[String] = []
var _sequence_cards: Dictionary = {}
var _sequence_slots: Array[Button] = []
var _sequence_checked_wrong: bool = false
var _check_order_button: Button = null
var _clear_order_button: Button = null
var _sequence_success_banner: PanelContainer = null

# Read-aloud state.
var _read_aloud_button: Button = null
var _model_read_button: Button = null
var _reading_done_label: Label = null
var _read_aloud_model_played: bool = false

# Audio state.
var last_audio_request: String = ""
var last_audio_ok: bool = false
var audio_unavailable: bool = false
var speaker_press_count: int = 0
var word_speaker_press_count: int = 0
var auto_speak_count: int = 0
var _spoken_for_pair: String = ""
var _speaker_tween: Tween = null
var _story_playing: bool = false
var _story_sentence: int = -1
var _story_token: int = 0
## Test hook: >= 0 replaces the per-sentence playback estimate.
var story_step_seconds: float = -1.0

# Navigation / metrics.
var home_press_count: int = 0
var next_press_count: int = 0
var layout_metrics: Dictionary = {}
var _advancing: bool = false

var _progress_label: Label = null
var _score_label: Label = null
var _progress_bar: ProgressBar = null
var _next_button: Button = null
var _feedback_label: Label = null
var _feedback_panel: PanelContainer = null
var _audio_status: Label = null
var _hunt_word_label: Label = null
var _hunt_progress_label: Label = null
var _hunt_next_button: Button = null
var _hunt_replay_button: Button = null
var _story_speaker_button: Button = null
var _story_sentence_panels: Array[PanelContainer] = []
var _presentation: School3DPresentation = null


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	_load_items()
	_make_school_presentation()
	_rebuild()
	if not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)


func _exit_tree() -> void:
	_story_token += 1
	_story_playing = false
	WordTrailAudio.stop()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_story_token += 1
		_story_playing = false
		WordTrailAudio.stop()


func _on_viewport_resized() -> void:
	_rebuild()


# -----------------------------------------------------------------------------
# Data: the authored 20-item final challenge, paired into 10 screens
# -----------------------------------------------------------------------------

func _load_items() -> void:
	items = []
	pairs = []
	story_passage = ""
	var content: WordTrailContent = WordTrailContent.load_content(LOCATION_ID)
	if content == null or not content.loaded:
		push_error("[SchoolWordSimulate] Day 8 content could not be loaded.")
		return
	var step: Dictionary = content.step(STEP_ID)
	var raw_challenge: Variant = step.get("final_challenge", {})
	if typeof(raw_challenge) != TYPE_DICTIONARY:
		push_error("[SchoolWordSimulate] step3 has no final_challenge object.")
		return
	var challenge: Dictionary = raw_challenge
	story_passage = str(challenge.get("story_passage", step.get("passage", ""))).strip_edges()
	var raw_items: Variant = challenge.get("items", [])
	if typeof(raw_items) != TYPE_ARRAY:
		push_error("[SchoolWordSimulate] final_challenge.items is not an array.")
		return
	var built: Array[Dictionary] = []
	var hunt_words: Array[String] = []
	for raw: Variant in (raw_items as Array):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = raw
		var kind: String = str(entry.get("kind", "")).strip_edges()
		var item: Dictionary = {}
		match kind:
			KIND_WORD_HUNT:
				var word: String = str(entry.get("word", "")).strip_edges()
				if word.is_empty() or hunt_words.has(word) or not _target_listed(word):
					continue
				hunt_words.append(word)
				var practice: String = str(entry.get("practice_text", "")).strip_edges()
				if practice.is_empty() and not _text_has_word(story_passage, word):
					continue
				if not practice.is_empty() and not _text_has_word(practice, word):
					continue
				item = {
					"kind": kind,
					"word": word,
					"label": str(entry.get("label", word)),
					"practice_text": practice,
				}
			KIND_COMPREHENSION, KIND_REFLECTION:
				var choices: Array[String] = _string_array(entry.get("choices", []))
				var answer: String = str(entry.get("answer", "")).strip_edges()
				if choices.size() != 3 or not choices.has(answer):
					continue
				var pictures: Array[String] = _string_array(entry.get("pictures", []))
				if pictures.size() != choices.size():
					pictures = ["returning", "keeping", "hiding"]
				item = {
					"kind": kind,
					"label": str(entry.get("label", "")),
					"question": str(entry.get("question", "")).strip_edges(),
					"choices": choices,
					"pictures": pictures,
					"answer": answer,
					"answer_index": choices.find(answer),
				}
			KIND_SEQUENCE:
				var events: Array[Dictionary] = []
				var raw_events: Variant = entry.get("events", [])
				if typeof(raw_events) == TYPE_ARRAY:
					for raw_event: Variant in (raw_events as Array):
						if typeof(raw_event) != TYPE_DICTIONARY:
							continue
						var event_data: Dictionary = raw_event
						var event_id: String = str(event_data.get("id", "")).strip_edges()
						var event_text: String = str(event_data.get("text", "")).strip_edges()
						if event_id.is_empty() or event_text.is_empty():
							continue
						events.append({"id": event_id, "text": event_text})
				var order: Array[String] = _string_array(entry.get("order", []))
				if events.size() < 2 or order.size() != events.size():
					continue
				item = {
					"kind": kind,
					"label": str(entry.get("label", "")),
					"question": str(entry.get("question", "")).strip_edges(),
					"events": events,
					"order": order,
				}
			KIND_READ_ALOUD:
				item = {"kind": kind, "label": str(entry.get("label", "Read aloud"))}
			_:
				continue
		if not item.is_empty():
			built.append(item)
	var counts: Dictionary = {}
	for item: Dictionary in built:
		var kind: String = str(item.get("kind", ""))
		counts[kind] = int(counts.get(kind, 0)) + 1
	if built.size() != TOTAL_ITEMS \
			or hunt_words.size() != TARGET_WORDS.size() \
			or int(counts.get(KIND_WORD_HUNT, 0)) != 10 \
			or int(counts.get(KIND_COMPREHENSION, 0)) != 6 \
			or int(counts.get(KIND_SEQUENCE, 0)) != 1 \
			or int(counts.get(KIND_REFLECTION, 0)) != 2 \
			or int(counts.get(KIND_READ_ALOUD, 0)) != 1:
		push_error("[SchoolWordSimulate] final_challenge must hold 20 valid items (10 hunt, 6 comprehension, 1 sequence, 2 reflection, 1 read-aloud); got %d." % built.size())
		return
	for word: String in TARGET_WORDS:
		if not hunt_words.has(word):
			push_error("[SchoolWordSimulate] word hunt is missing '%s'." % word)
			return
	items = built
	_build_pairs()


## Zips the ten hunt items with the ten story tasks in authored order, so every
## screen carries one of each (the reference's combined composition).
func _build_pairs() -> void:
	var hunts: Array[Dictionary] = []
	var tasks: Array[Dictionary] = []
	for item: Dictionary in items:
		if str(item.get("kind", "")) == KIND_WORD_HUNT:
			hunts.append(item)
		else:
			tasks.append(item)
	if hunts.size() != PAIR_COUNT or tasks.size() != PAIR_COUNT:
		push_error("[SchoolWordSimulate] pairing needs 10 hunts and 10 tasks (got %d / %d)." % [
			hunts.size(), tasks.size()])
		return
	pairs.clear()
	for index: int in PAIR_COUNT:
		pairs.append({"hunt": hunts[index], "task": tasks[index]})


func _target_listed(word: String) -> bool:
	for target: String in TARGET_WORDS:
		if target.to_lower() == word.to_lower():
			return true
	return false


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


func _split_sentences(text: String) -> Array[String]:
	var out: Array[String] = []
	var start: int = 0
	for index: int in text.length():
		var ch: String = text[index]
		if ch != "." and ch != "!" and ch != "?":
			continue
		var end: int = index + 1
		while end < text.length() and TOKEN_PUNCTUATION.contains(text[end]):
			end += 1
		var sentence: String = text.substr(start, end - start).strip_edges()
		if not sentence.is_empty():
			out.append(sentence)
		start = end
	if start < text.length():
		var rest: String = text.substr(start).strip_edges()
		if not rest.is_empty():
			out.append(rest)
	return out


func _story_sentences() -> Array[String]:
	return _split_sentences(story_passage)


# -----------------------------------------------------------------------------
# Public state accessors (also the test surface)
# -----------------------------------------------------------------------------

func current_hunt_item() -> Dictionary:
	if pair_index >= 0 and pair_index < pairs.size():
		return pairs[pair_index].get("hunt", {}) as Dictionary
	return {}


func current_task_item() -> Dictionary:
	if pair_index >= 0 and pair_index < pairs.size():
		return pairs[pair_index].get("task", {}) as Dictionary
	return {}


func current_item() -> Dictionary:
	return current_hunt_item()


func current_kind() -> String:
	return str(current_task_item().get("kind", ""))


func hunt_target_word() -> String:
	return str(current_hunt_item().get("word", ""))


func hunt_position() -> int:
	return pair_index + 1


func hunt_total() -> int:
	return PAIR_COUNT


func pair_solved() -> bool:
	return hunt_solved and task_solved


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
	_story_token += 1
	_story_playing = false
	_story_sentence = -1
	for child: Node in get_children():
		if child == _presentation:
			continue
		remove_child(child)
		child.queue_free()
	_progress_label = null
	_score_label = null
	_progress_bar = null
	_next_button = null
	_feedback_label = null
	_feedback_panel = null
	_audio_status = null
	_hunt_word_label = null
	_hunt_progress_label = null
	_hunt_next_button = null
	_hunt_replay_button = null
	_story_speaker_button = null
	_story_sentence_panels.clear()
	_choice_buttons.clear()
	_sequence_cards.clear()
	_sequence_slots.clear()
	_check_order_button = null
	_clear_order_button = null
	_sequence_success_banner = null
	_read_aloud_button = null
	_model_read_button = null
	_reading_done_label = null
	_speaker_tween = null


func _rebuild() -> void:
	if not is_inside_tree():
		return
	_clear()
	UIKit.begin(_layout_size())

	# No full-screen scrim: the 3D school must stay vibrant. Readability is
	# handled by the opaque cream panels behind every text block instead.
	var page: MarginContainer = MarginContainer.new()
	page.name = "Page"
	UIKit.full_rect(page)
	var side: float = clampf(UIKit.safe_inset(_layout_size().x, true), UIKit.px(8.0), UIKit.px(20.0))
	var vert: float = clampf(UIKit.safe_inset(_layout_size().y, false), UIKit.px(4.0), UIKit.px(6.0))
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
	column.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	scroll.add_child(column)

	column.add_child(_build_header())
	if pairs.is_empty():
		column.add_child(_build_missing())
	elif completed:
		column.add_child(_build_completion())
	else:
		column.add_child(_build_body())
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
	# instead of a distant speck. The shared defaults keep LEARN/EXPLORE as-is.
	_presentation.guide_z = -127.5
	_presentation.guide_scale_factor = 1.12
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
	box.set_border_width_all(4)
	box.content_margin_left = UIKit.px(10.0)
	box.content_margin_right = UIKit.px(10.0)
	box.content_margin_top = UIKit.px(5.0)
	box.content_margin_bottom = UIKit.px(5.0)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.30)
	box.shadow_size = 6
	box.shadow_offset = Vector2(0.0, 3.0)
	board.add_theme_stylebox_override("panel", box)

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "HeaderRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	board.add_child(row)

	# Three equal groups keep the step plaque centred: BACK + identity on the
	# left, the plaque in the middle, the progress on the right.
	var left_group: HBoxContainer = HBoxContainer.new()
	left_group.name = "HeaderLeft"
	left_group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_group.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	row.add_child(left_group)
	left_group.add_child(_build_back_button())

	var session_stack: VBoxContainer = VBoxContainer.new()
	session_stack.name = "SessionStack"
	session_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	session_stack.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	session_stack.add_theme_constant_override("separation", int(round(UIKit.px(0.0))))
	left_group.add_child(session_stack)

	var session_title: HBoxContainer = HBoxContainer.new()
	session_title.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	session_stack.add_child(session_title)
	var sprig: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_FOLIAGE,
		Vector2(UIKit.px(24.0), UIKit.px(13.0)))
	sprig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	session_title.add_child(sprig)
	var session_label: Label = UIKit.display_label(SESSION_TEXT, 16, Color(1.0, 0.99, 0.90))
	session_label.name = "SessionLabel"
	session_label.add_theme_font_size_override("font_size", _fs(16, 11, 13))
	session_label.add_theme_color_override("font_outline_color", HEADER_EDGE)
	session_label.add_theme_constant_override("outline_size", 4)
	session_title.add_child(session_label)

	var school_label: Label = UIKit.display_label(SCHOOL_TEXT, 23, Color(1.0, 0.99, 0.90))
	school_label.name = "SchoolLabel"
	school_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	school_label.add_theme_font_size_override("font_size", _fs(20, 14, 16))
	school_label.add_theme_color_override("font_outline_color", HEADER_EDGE)
	school_label.add_theme_constant_override("outline_size", 5)
	session_stack.add_child(school_label)

	var step_panel: PanelContainer = PanelContainer.new()
	step_panel.name = "StepPlaque"
	step_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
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
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_score_label.add_theme_font_size_override("font_size", _fs(11, 9, 10))
	_score_label.add_theme_color_override("font_color", Color(0.08, 0.42, 0.40))
	_score_label.add_theme_constant_override("outline_size", 0)
	progress_column.add_child(_score_label)

	var caption: Label = UIKit.body_medium_label("CHALLENGE", 9, true, false)
	caption.name = "ProgressCaption"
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
	_progress_bar.custom_minimum_size = Vector2(UIKit.px(118.0), maxf(UIKit.px(9.0), 7.0))
	var bar_track: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.94), Color(0.72, 0.44, 0.08), 5)
	bar_track.set_border_width_all(1)
	_progress_bar.add_theme_stylebox_override("background", bar_track)
	_progress_bar.add_theme_stylebox_override("fill",
		_flat_box(Color(0.25, 0.62, 0.30), Color(0.16, 0.45, 0.20), 5))
	progress_column.add_child(_progress_bar)
	var right_group: HBoxContainer = HBoxContainer.new()
	right_group.name = "HeaderRight"
	right_group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_group.alignment = BoxContainer.ALIGNMENT_END
	row.add_child(right_group)
	right_group.add_child(progress)
	return board


func _progress_text() -> String:
	return "%d / %d" % [completed_count, TOTAL_ITEMS]


func _score_text() -> String:
	return "Score: %d" % score


# -----------------------------------------------------------------------------
# Body
# -----------------------------------------------------------------------------

func _build_body() -> Control:
	var row: BoxContainer = VBoxContainer.new() if _portrait() else HBoxContainer.new()
	row.name = "ActivityRow"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	row.add_child(_build_instructions_panel())
	row.add_child(_build_guide_flank())

	var main: VBoxContainer = VBoxContainer.new()
	main.name = "MainColumn"
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	main.add_child(_build_story_panel())
	main.add_child(_build_task_board())
	main.add_child(_build_hunt_strip())
	main.add_child(_build_footer())
	row.add_child(main)
	_refresh_all()
	return row


func _build_guide_flank() -> Control:
	var holder: Control = Control.new()
	holder.name = "GuideFlank"
	holder.custom_minimum_size = Vector2(UIKit.px(_lv(148.0, 92.0, 0.0)), 0.0)
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.visible = not _portrait()
	return holder


# -----------------------------------------------------------------------------
# Instructions panel
# -----------------------------------------------------------------------------

## Upper-left navigation: returns to the School hub (same handler as before).
func _build_back_button() -> Button:
	var button: Button = _pill_button("", false, Vector2(110.0, 56.0))
	button.name = "BackButton"
	button.custom_minimum_size.y = maxf(UIKit.px(56.0), 48.0)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.tooltip_text = "Back to the School hub"
	button.pressed.connect(_on_back_pressed)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", int(round(UIKit.px(10.0))))
	margin.add_theme_constant_override("margin_right", int(round(UIKit.px(10.0))))
	button.add_child(margin)
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	margin.add_child(row)
	var chevron: Chevron = Chevron.new()
	chevron.points_right = false
	chevron.colour = WQColors.INK
	chevron.custom_minimum_size = Vector2(UIKit.px(14.0), UIKit.px(14.0))
	chevron.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(chevron)
	var label: Label = UIKit.display_label("BACK", 16, WQColors.INK)
	label.name = "BackLabel"
	label.add_theme_font_size_override("font_size", _fs(15, 11, 12))
	label.add_theme_constant_override("outline_size", 0)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(label)
	return button


func _build_instructions_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "InstructionsPanel"
	if _portrait():
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		panel.custom_minimum_size = Vector2(UIKit.px(_lv(226.0, 186.0, 226.0)), 0.0)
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
	if _portrait():
		var grid: GridContainer = GridContainer.new()
		grid.columns = 2
		grid.name = "InstructionRows"
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", int(round(UIKit.px(8.0))))
		grid.add_theme_constant_override("v_separation", int(round(UIKit.px(6.0))))
		rows = grid
	else:
		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.name = "InstructionRows"
		vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vbox.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
		rows = vbox
	column.add_child(rows)
	for index: int in INSTRUCTIONS.size():
		rows.add_child(_instruction_row(index + 1, INSTRUCTIONS[index],
			INSTRUCTION_COLORS[index % INSTRUCTION_COLORS.size()]))

	return panel


func _instruction_row(number: int, text: String, colour: Color) -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "InstructionRow%d" % number
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))

	var badge: PanelContainer = PanelContainer.new()
	badge.name = "InstructionBadge%d" % number
	badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var side: float = maxf(UIKit.px(23.0), 21.0)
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
	label.add_theme_font_size_override("font_size", _fs(14, 13, 16))
	label.add_theme_color_override("font_color", Color(0.10, 0.26, 0.48))
	label.add_theme_constant_override("outline_size", 0)
	row.add_child(label)
	return row


# -----------------------------------------------------------------------------
# Story panel: speaker + inline word chips + illustration
# -----------------------------------------------------------------------------

func _build_story_panel() -> Control:
	var board: PanelContainer = PanelContainer.new()
	board.name = "StoryBoard"
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.98, 0.91), WOOD_FILL, 16)
	box.set_border_width_all(4)
	box.content_margin_left = UIKit.px(8.0)
	box.content_margin_right = UIKit.px(8.0)
	box.content_margin_top = UIKit.px(5.0)
	box.content_margin_bottom = UIKit.px(5.0)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.22)
	box.shadow_size = 5
	box.shadow_offset = Vector2(0.0, 3.0)
	board.add_theme_stylebox_override("panel", box)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(round(UIKit.px(7.0))))
	board.add_child(row)

	var speaker_column: VBoxContainer = VBoxContainer.new()
	speaker_column.alignment = BoxContainer.ALIGNMENT_CENTER
	speaker_column.add_theme_constant_override("separation", int(round(UIKit.px(1.0))))
	row.add_child(speaker_column)

	_story_speaker_button = Button.new()
	_story_speaker_button.name = "SpeakerButton"
	_story_speaker_button.focus_mode = Control.FOCUS_NONE
	_story_speaker_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_story_speaker_button.icon = ArtLibrary.UI_ACTIVITY_SOUND
	_story_speaker_button.expand_icon = true
	_story_speaker_button.custom_minimum_size = Vector2(88.0, 88.0)
	_story_speaker_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_story_speaker_button.tooltip_text = "Hear the story again"
	_story_speaker_button.add_theme_constant_override("icon_max_width", int(round(UIKit.px(56.0))))
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		_story_speaker_button.add_theme_stylebox_override(state, _speaker_box(state))
	_story_speaker_button.pressed.connect(_on_speaker_pressed)
	speaker_column.add_child(_story_speaker_button)

	var speaker_caption: Label = UIKit.body_medium_label("Hear story", 11, true, false)
	speaker_caption.name = "SpeakerCaption"
	speaker_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speaker_caption.add_theme_font_size_override("font_size", _fs(11, 9, 10))
	speaker_caption.add_theme_color_override("font_color", Color(0.08, 0.42, 0.40))
	speaker_caption.add_theme_constant_override("outline_size", 0)
	speaker_column.add_child(speaker_caption)

	var text_column: VBoxContainer = VBoxContainer.new()
	text_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_column.add_theme_constant_override("separation", int(round(UIKit.px(1.0))))
	row.add_child(text_column)

	var title_row: HBoxContainer = HBoxContainer.new()
	title_row.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	text_column.add_child(title_row)
	var story_title: Label = UIKit.display_label("JELIAN'S STORY", 18, Color(0.08, 0.42, 0.40))
	story_title.name = "StoryTitle"
	story_title.add_theme_font_size_override("font_size", _fs(18, 13, 15))
	story_title.add_theme_constant_override("outline_size", 0)
	title_row.add_child(story_title)
	var story_tag: Label = UIKit.body_medium_label("Listen and follow the words.", 11, true, false)
	story_tag.name = "StoryTag"
	story_tag.add_theme_font_size_override("font_size", _fs(11, 9, 10))
	story_tag.add_theme_color_override("font_color", WQColors.INK_SOFT)
	story_tag.add_theme_constant_override("outline_size", 0)
	title_row.add_child(story_tag)

	var sentences_column: VBoxContainer = VBoxContainer.new()
	sentences_column.name = "StorySentences"
	sentences_column.add_theme_constant_override("separation", int(round(UIKit.px(0.0))))
	text_column.add_child(sentences_column)

	_hunt_tokens.clear()
	_story_sentence_panels.clear()
	var token_index: int = 0
	var sentences: Array[String] = _story_sentences()
	for sentence_index: int in sentences.size():
		var sentence_panel: PanelContainer = PanelContainer.new()
		sentence_panel.name = "StorySentence%d" % sentence_index
		sentence_panel.add_theme_stylebox_override("panel", _sentence_box(false))
		var flow: HFlowContainer = HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", int(round(UIKit.px(1.0))))
		flow.add_theme_constant_override("v_separation", int(round(UIKit.px(0.0))))
		for raw: String in sentences[sentence_index].split(" ", false):
			var token_button: Button = _make_story_token(raw, token_index)
			flow.add_child(token_button)
			_hunt_tokens.append({
				"button": token_button,
				"word": _normalise_token(raw),
				"index": token_index,
			})
			token_index += 1
		sentence_panel.add_child(flow)
		sentences_column.add_child(sentence_panel)
		_story_sentence_panels.append(sentence_panel)

	var practice_text: String = str(current_hunt_item().get("practice_text", "")).strip_edges()
	if not practice_text.is_empty():
		var practice_title: Label = UIKit.body_medium_label("Word practice:", 12, true, false)
		practice_title.name = "PracticeTitle"
		practice_title.add_theme_font_size_override("font_size", _fs(12, 10, 11))
		practice_title.add_theme_color_override("font_color", Color(0.62, 0.40, 0.08))
		practice_title.add_theme_constant_override("outline_size", 0)
		sentences_column.add_child(practice_title)
		var practice_panel: PanelContainer = PanelContainer.new()
		practice_panel.name = "PracticeSentence"
		practice_panel.add_theme_stylebox_override("panel", _sentence_box(false))
		var practice_flow: HFlowContainer = HFlowContainer.new()
		practice_flow.add_theme_constant_override("h_separation", int(round(UIKit.px(1.0))))
		for raw: String in practice_text.split(" ", false):
			var token_button: Button = _make_story_token(raw, token_index)
			practice_flow.add_child(token_button)
			_hunt_tokens.append({
				"button": token_button,
				"word": _normalise_token(raw),
				"index": token_index,
			})
			token_index += 1
		practice_panel.add_child(practice_flow)
		sentences_column.add_child(practice_panel)

	row.add_child(_build_story_picture())
	return board


## The story vignette: the rendered 3D classroom miniature when its PNG is
## installed, otherwise the flat "sharing story" pictogram.
func _build_story_picture() -> Control:
	var frame: PanelContainer = PanelContainer.new()
	frame.name = "StoryPictureFrame"
	frame.custom_minimum_size = Vector2(UIKit.px(_lv(100.0, 76.0, 90.0)), 0.0)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var box: StyleBoxFlat = _flat_box(Color(0.98, 1.0, 1.0), TEAL, 12)
	box.set_border_width_all(2)
	box.content_margin_left = UIKit.px(3.0)
	box.content_margin_right = UIKit.px(3.0)
	box.content_margin_top = UIKit.px(3.0)
	box.content_margin_bottom = UIKit.px(3.0)
	frame.add_theme_stylebox_override("panel", box)
	var texture: Texture2D = _art_texture(STORY_ART)
	if texture != null:
		var picture: TextureRect = TextureRect.new()
		picture.name = "StoryPicture"
		picture.texture = texture
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.custom_minimum_size = Vector2(
			UIKit.px(_lv(92.0, 68.0, 82.0)), UIKit.px(_lv(66.0, 50.0, 58.0)))
		picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(picture)
	else:
		var fallback: LibuacanAnswerPicture = LibuacanAnswerPicture.new()
		fallback.name = "StoryPicture"
		fallback.kind = "sharing_story"
		fallback.custom_minimum_size = Vector2(UIKit.px(_lv(80.0, 56.0, 68.0)), UIKit.px(_lv(60.0, 42.0, 50.0)))
		fallback.size_flags_vertical = Control.SIZE_EXPAND_FILL
		frame.add_child(fallback)
	return frame


## Loads a pre-rendered illustration when it is installed, else null.
func _art_texture(path: String) -> Texture2D:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


func _make_story_token(raw: String, index: int) -> Button:
	var word: String = _normalise_token(raw)
	var button: Button = Button.new()
	button.name = "StoryToken_%d" % index
	button.text = raw
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(
		maxf(UIKit.px(32.0), 22.0), maxf(UIKit.px(_lv(28.0, 25.0, 27.0)), 22.0))
	button.add_theme_font_override("font", UIKit.font_body_medium())
	# The story is the primary learning content: its words lead the screen.
	button.add_theme_font_size_override("font_size", _fs(23, 16, 19))
	button.add_theme_color_override("font_color", WQColors.INK)
	button.add_theme_color_override("font_hover_color", WQColors.INK)
	button.add_theme_color_override("font_pressed_color", WQColors.INK)
	button.add_theme_color_override("font_focus_color", WQColors.INK)
	button.add_theme_color_override("font_disabled_color", WQColors.INK)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, _token_box(word, "plain"))
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.tooltip_text = "Tap this word"
	button.pressed.connect(_on_story_word_pressed.bind(index))
	return button


func _sentence_box(active: bool) -> StyleBoxFlat:
	var box: StyleBoxFlat = _flat_box(
		Color(1.0, 0.93, 0.55, 0.38) if active else Color(0, 0, 0, 0),
		Color(0.82, 0.56, 0.12) if active else Color(0, 0, 0, 0), 7)
	box.set_border_width_all(2)
	box.content_margin_left = UIKit.px(2.0)
	box.content_margin_right = UIKit.px(2.0)
	box.content_margin_top = UIKit.px(0.0)
	box.content_margin_bottom = UIKit.px(0.0)
	return box


# -----------------------------------------------------------------------------
# Task board: question plaque + illustrated cards / ordering / read-aloud
# -----------------------------------------------------------------------------

func _build_task_board() -> Control:
	var wrapper: VBoxContainer = VBoxContainer.new()
	wrapper.name = "TaskBoard"
	wrapper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrapper.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wrapper.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))

	var question_panel: PanelContainer = PanelContainer.new()
	question_panel.name = "QuestionPanel"
	question_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var qbox: StyleBoxFlat = _flat_box(QUESTION_FILL, QUESTION_EDGE, 14)
	qbox.set_border_width_all(4)
	qbox.content_margin_left = UIKit.px(8.0)
	qbox.content_margin_right = UIKit.px(8.0)
	qbox.content_margin_top = UIKit.px(1.0)
	qbox.content_margin_bottom = UIKit.px(2.0)
	question_panel.add_theme_stylebox_override("panel", qbox)

	var question_stack: VBoxContainer = VBoxContainer.new()
	question_stack.add_theme_constant_override("separation", int(round(UIKit.px(1.0))))
	question_panel.add_child(question_stack)

	# The caption lives INSIDE the banner as a high-contrast pill, so it can
	# never read as tiny floating text over the school background.
	var question_head: HBoxContainer = HBoxContainer.new()
	question_head.name = "QuestionHead"
	question_head.alignment = BoxContainer.ALIGNMENT_CENTER
	question_head.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	question_stack.add_child(question_head)
	var mark: PanelContainer = PanelContainer.new()
	mark.name = "QuestionMarkBadge"
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var mark_side: float = maxf(UIKit.px(26.0), 22.0)
	mark.custom_minimum_size = Vector2(mark_side, mark_side)
	var mark_box: StyleBoxFlat = _flat_box(Color(0.98, 0.72, 0.25), Color(0.60, 0.36, 0.06), int(round(mark_side * 0.5)))
	mark_box.set_border_width_all(2)
	mark.add_theme_stylebox_override("panel", mark_box)
	var mark_label: Label = UIKit.display_label("?", 15, Color(0.30, 0.16, 0.02))
	mark_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mark_label.add_theme_font_size_override("font_size", _fs(15, 12, 12))
	mark_label.add_theme_constant_override("outline_size", 0)
	mark.add_child(mark_label)
	question_head.add_child(mark)
	var caption_pill: PanelContainer = PanelContainer.new()
	caption_pill.name = "QuestionCaptionPill"
	caption_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pill_box: StyleBoxFlat = _flat_box(Color(0.10, 0.38, 0.16), Color(0.06, 0.26, 0.10), 9)
	pill_box.set_border_width_all(2)
	pill_box.content_margin_left = UIKit.px(7.0)
	pill_box.content_margin_right = UIKit.px(7.0)
	pill_box.content_margin_top = UIKit.px(0.0)
	pill_box.content_margin_bottom = UIKit.px(1.0)
	caption_pill.add_theme_stylebox_override("panel", pill_box)
	var question_caption: Label = UIKit.display_label("YOUR QUESTION", 14, Color(1.0, 0.99, 0.92))
	question_caption.name = "QuestionCaption"
	question_caption.add_theme_font_size_override("font_size", _fs(14, 11, 12))
	question_caption.add_theme_constant_override("outline_size", 0)
	caption_pill.add_child(question_caption)
	question_head.add_child(caption_pill)

	var question: Label = UIKit.display_label(
		str(current_task_item().get("question", _task_prompt())), 22, WQColors.WOOD_DARK)
	question.name = "QuestionLabel"
	question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	question.add_theme_font_size_override("font_size", _fs(30, 19, 22))
	# Deep navy on the warm banner: much stronger contrast than dark brown.
	question.add_theme_color_override("font_color", Color(0.071, 0.231, 0.388))
	question.add_theme_constant_override("outline_size", 0)
	question_stack.add_child(question)
	wrapper.add_child(question_panel)

	match current_kind():
		KIND_COMPREHENSION, KIND_REFLECTION:
			wrapper.add_child(_build_choices_row())
		KIND_SEQUENCE:
			wrapper.add_child(_build_sequence_body())
		KIND_READ_ALOUD:
			wrapper.add_child(_build_read_aloud_body())

	_refresh_feedback()
	return wrapper


func _task_prompt() -> String:
	match current_kind():
		KIND_SEQUENCE:
			return "Arrange the events in the correct order."
		KIND_READ_ALOUD:
			return "Read the story aloud with expression."
	return ""


func _build_choices_row() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "ChoicesRow"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	_choice_buttons.clear()
	var choices: Array = current_task_item().get("choices", []) as Array
	var pictures: Array = current_task_item().get("pictures", []) as Array
	for slot: int in 3:
		var text: String = str(choices[slot]) if slot < choices.size() else ""
		var picture: String = str(pictures[slot]) if slot < pictures.size() else "purse"
		row.add_child(_build_choice_card(slot, text, picture))
	_refresh_choices()
	return row


func _build_choice_card(slot: int, text: String, picture_kind: String) -> Button:
	var button: Button = Button.new()
	button.name = "ChoiceCard_%s" % SLOT_LETTERS[slot]
	button.text = ""
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Height = margins + badge (44/30) + picture (105/56) + two-line text (60/36).
	button.custom_minimum_size = Vector2(
		maxf(UIKit.px(170.0), 88.0), maxf(UIKit.px(_lv(214.0, 128.0, 148.0)), 88.0))
	button.tooltip_text = "Choose this answer"
	button.pressed.connect(_on_choice_pressed.bind(slot))

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", int(round(UIKit.px(4.0))))
	margin.add_theme_constant_override("margin_right", int(round(UIKit.px(4.0))))
	margin.add_theme_constant_override("margin_top", int(round(UIKit.px(3.0))))
	margin.add_theme_constant_override("margin_bottom", int(round(UIKit.px(3.0))))
	button.add_child(margin)

	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", int(round(UIKit.px(0.0))))
	margin.add_child(column)

	var badge_row: HBoxContainer = HBoxContainer.new()
	badge_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(badge_row)
	var badge: PanelContainer = PanelContainer.new()
	badge.name = "ChoiceBadge_%s" % SLOT_LETTERS[slot]
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge_side: float = maxf(UIKit.px(_lv(44.0, 30.0, 34.0)), 26.0)
	badge.custom_minimum_size = Vector2(badge_side, badge_side)
	# Strong, unmistakable letter colours: coral A, blue B, green C.
	var badge_fill: Color = BADGE_COLORS[slot % BADGE_COLORS.size()]
	var badge_box: StyleBoxFlat = _flat_box(badge_fill, badge_fill.darkened(0.35), int(badge_side * 0.5))
	badge_box.set_border_width_all(2)
	badge.add_theme_stylebox_override("panel", badge_box)
	var badge_label: Label = UIKit.display_label(SLOT_LETTERS[slot], 16, Color(1.0, 1.0, 1.0))
	badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_label.add_theme_font_size_override("font_size", _fs(22, 14, 16))
	badge_label.add_theme_constant_override("outline_size", 0)
	badge.add_child(badge_label)
	badge_row.add_child(badge)

	column.add_child(_build_choice_picture(slot, picture_kind))

	var label: Label = UIKit.body_medium_label(text, 16, true, true)
	label.name = "ChoiceText_%s" % SLOT_LETTERS[slot]
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", _fs(22, 13, 16))
	label.add_theme_color_override("font_color", WQColors.INK)
	label.add_theme_constant_override("outline_size", 0)
	# Reserved two-line text area: the sentence can never outgrow the card.
	# Two lines of Nunito at the sizes above (line height ~1.35x), plus slack.
	label.custom_minimum_size = Vector2(0.0, UIKit.px(_lv(60.0, 36.0, 42.0)))
	column.add_child(label)

	PressFeedback.attach(button, 18, false)
	_choice_buttons.append(button)
	return button


## One inset illustration window: the rendered 3D miniature for the purse
## scenes, the flat storybook pictogram for every other picture key.
func _build_choice_picture(slot: int, picture_kind: String) -> Control:
	var window: PanelContainer = PanelContainer.new()
	window.name = "ChoicePictureWindow_%s" % SLOT_LETTERS[slot]
	window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# A snug frame around the 3:1 card art: the characters get the full window
	# height instead of sitting in a wide box of empty white.
	window.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	window.size_flags_vertical = Control.SIZE_EXPAND_FILL
	window.custom_minimum_size = Vector2(
		UIKit.px(_lv(240.0, 156.0, 174.0)), UIKit.px(_lv(105.0, 56.0, 62.0)))
	var box: StyleBoxFlat = _flat_box(
		Color(1.0, 0.995, 0.97), Color(0.62, 0.45, 0.28, 0.55), 10)
	box.set_border_width_all(2)
	box.content_margin_left = UIKit.px(2.0)
	box.content_margin_right = UIKit.px(2.0)
	box.content_margin_top = UIKit.px(2.0)
	box.content_margin_bottom = UIKit.px(2.0)
	window.add_theme_stylebox_override("panel", box)
	var texture: Texture2D = _art_texture(str(ANSWER_ART.get(picture_kind, "")))
	if texture != null:
		var picture: TextureRect = TextureRect.new()
		picture.name = "ChoicePicture_%s" % SLOT_LETTERS[slot]
		picture.texture = texture
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		window.add_child(picture)
	else:
		var fallback: LibuacanAnswerPicture = LibuacanAnswerPicture.new()
		fallback.name = "ChoicePicture_%s" % SLOT_LETTERS[slot]
		fallback.kind = picture_kind
		fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
		window.add_child(fallback)
	return window


## A small section caption used inside the activity boards.
func _section_caption(text: String, colour: Color) -> Label:
	var label: Label = UIKit.display_label(text, 14, colour)
	label.name = "SectionCaption"
	label.add_theme_font_size_override("font_size", _fs(14, 11, 12))
	label.add_theme_constant_override("outline_size", 0)
	return label


## The story-ordering board: events to read, numbered slots to fill, then the
## action row and an in-board success banner (never floating text over the 3D).
func _build_sequence_body() -> Control:
	var board: PanelContainer = PanelContainer.new()
	board.name = "SequenceBoard"
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.98, 0.90), WOOD_FILL, 16)
	box.set_border_width_all(4)
	box.content_margin_left = UIKit.px(8.0)
	box.content_margin_right = UIKit.px(8.0)
	box.content_margin_top = UIKit.px(5.0)
	box.content_margin_bottom = UIKit.px(5.0)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.20)
	box.shadow_size = 4
	box.shadow_offset = Vector2(0.0, 2.0)
	board.add_theme_stylebox_override("panel", box)

	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	board.add_child(column)

	column.add_child(_section_caption("STORY EVENTS", Color(0.08, 0.42, 0.40)))
	var cards_row: HBoxContainer = HBoxContainer.new()
	cards_row.name = "SequenceCards"
	cards_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards_row.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	column.add_child(cards_row)

	var events: Array = current_task_item().get("events", []) as Array
	var display_order: Array[int] = []
	for index: int in events.size():
		display_order.append((index + 1) % events.size())
	for display_index: int in display_order:
		var event: Dictionary = events[display_index] as Dictionary
		var event_id: String = str(event.get("id", ""))
		var button: Button = _labelled_button(str(event.get("text", "")))
		button.name = "SequenceCard_%s" % event_id
		button.custom_minimum_size = Vector2(0.0, maxf(UIKit.px(_lv(58.0, 46.0, 52.0)), 44.0))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_on_sequence_event_pressed.bind(event_id))
		cards_row.add_child(button)
		_sequence_cards[event_id] = button

	column.add_child(_section_caption("ARRANGE THE EVENTS", Color(0.62, 0.40, 0.08)))
	var slots_row: HBoxContainer = HBoxContainer.new()
	slots_row.name = "SequenceSlots"
	slots_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slots_row.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	column.add_child(slots_row)
	_sequence_slots.clear()
	for slot: int in 3:
		var button: Button = _labelled_button("%d · Tap an event" % (slot + 1))
		button.name = "SequenceSlot_%d" % (slot + 1)
		button.custom_minimum_size = Vector2(0.0, maxf(UIKit.px(_lv(54.0, 42.0, 48.0)), 42.0))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_on_sequence_slot_pressed.bind(slot))
		slots_row.add_child(button)
		_sequence_slots.append(button)

	_sequence_success_banner = PanelContainer.new()
	_sequence_success_banner.name = "SequenceSuccessBanner"
	_sequence_success_banner.visible = false
	var banner_box: StyleBoxFlat = _flat_box(Color(0.85, 0.97, 0.82), Color(0.16, 0.55, 0.22), 12)
	banner_box.set_border_width_all(3)
	banner_box.content_margin_left = UIKit.px(7.0)
	banner_box.content_margin_right = UIKit.px(7.0)
	banner_box.content_margin_top = UIKit.px(2.0)
	banner_box.content_margin_bottom = UIKit.px(2.0)
	_sequence_success_banner.add_theme_stylebox_override("panel", banner_box)
	var banner_row: HBoxContainer = HBoxContainer.new()
	banner_row.alignment = BoxContainer.ALIGNMENT_CENTER
	banner_row.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	_sequence_success_banner.add_child(banner_row)
	var banner_star: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_STARBURST,
		Vector2(UIKit.px(22.0), UIKit.px(22.0)))
	banner_star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_row.add_child(banner_star)
	var banner_label: Label = UIKit.display_label(
		"Great job! The story is in order.", 16, Color(0.09, 0.36, 0.13))
	banner_label.name = "SequenceSuccessLabel"
	banner_label.add_theme_font_size_override("font_size", _fs(16, 12, 13))
	banner_label.add_theme_constant_override("outline_size", 0)
	banner_row.add_child(banner_label)
	column.add_child(_sequence_success_banner)

	var actions: HBoxContainer = HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	column.add_child(actions)
	_check_order_button = _pill_button("CHECK ORDER", true, Vector2(200.0, 68.0))
	_check_order_button.name = "CheckOrderButton"
	_check_order_button.custom_minimum_size.y = 68.0
	_check_order_button.add_theme_font_size_override("font_size", _fs(16, 12, 14))
	_check_order_button.disabled = true
	_check_order_button.pressed.connect(_on_check_order_pressed)
	actions.add_child(_check_order_button)

	_clear_order_button = _pill_button("CLEAR", false, Vector2(120.0, 68.0))
	_clear_order_button.name = "ClearOrderButton"
	_clear_order_button.custom_minimum_size.y = 68.0
	_clear_order_button.add_theme_font_size_override("font_size", _fs(14, 11, 12))
	_clear_order_button.disabled = true
	_clear_order_button.pressed.connect(_on_clear_order_pressed)
	actions.add_child(_clear_order_button)
	_refresh_sequence()
	return board


## The read-aloud reading panel: the story as a book page, two large reading
## actions and the honest self-report, with completion feedback inside.
func _build_read_aloud_body() -> Control:
	var board: PanelContainer = PanelContainer.new()
	board.name = "ReadingPanel"
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.98, 0.92), Color(0.80, 0.42, 0.32), 16)
	box.set_border_width_all(4)
	box.content_margin_left = UIKit.px(8.0)
	box.content_margin_right = UIKit.px(8.0)
	box.content_margin_top = UIKit.px(4.0)
	box.content_margin_bottom = UIKit.px(5.0)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.20)
	box.shadow_size = 4
	box.shadow_offset = Vector2(0.0, 2.0)
	board.add_theme_stylebox_override("panel", box)

	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	board.add_child(column)

	var heading: Label = UIKit.display_label("READ THE STORY ALOUD!", 24, Color(0.08, 0.42, 0.40))
	heading.name = "ReadAloudHeading"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", _fs(24, 16, 18))
	heading.add_theme_constant_override("outline_size", 0)
	column.add_child(heading)

	var text: Label = UIKit.body_medium_label(
		"Read Jelian's story with expression.", 15, true, true)
	text.name = "ReadAloudInstructions"
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_font_size_override("font_size", _fs(15, 12, 13))
	text.add_theme_color_override("font_color", WQColors.INK_SOFT)
	text.add_theme_constant_override("outline_size", 0)
	column.add_child(text)

	var page: PanelContainer = PanelContainer.new()
	page.name = "ReadingPage"
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var page_box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.94), Color(0.62, 0.45, 0.28, 0.55), 10)
	page_box.set_border_width_all(2)
	page_box.content_margin_left = UIKit.px(8.0)
	page_box.content_margin_right = UIKit.px(8.0)
	page_box.content_margin_top = UIKit.px(3.0)
	page_box.content_margin_bottom = UIKit.px(3.0)
	page.add_theme_stylebox_override("panel", page_box)
	var passage: Label = UIKit.body_medium_label(story_passage, 17, true, true)
	passage.name = "ReadAloudPassage"
	passage.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	passage.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	passage.add_theme_font_size_override("font_size", _fs(17, 13, 15))
	passage.add_theme_color_override("font_color", WQColors.INK)
	passage.add_theme_constant_override("outline_size", 0)
	page.add_child(passage)
	column.add_child(page)

	var actions: HBoxContainer = HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	column.add_child(actions)

	_model_read_button = _pill_button("HEAR THE STORY", false, Vector2(210.0, 72.0))
	_model_read_button.name = "ModelReadButton"
	_model_read_button.custom_minimum_size.y = 72.0
	_model_read_button.icon = ArtLibrary.UI_ACTIVITY_SOUND
	_model_read_button.expand_icon = true
	_model_read_button.add_theme_constant_override("icon_max_width", int(round(UIKit.px(30.0))))
	_model_read_button.add_theme_font_size_override("font_size", _fs(15, 12, 13))
	_model_read_button.pressed.connect(_on_model_read_pressed)
	actions.add_child(_model_read_button)

	_read_aloud_button = _pill_button("I READ IT ALOUD", true, Vector2(220.0, 72.0))
	_read_aloud_button.name = "ReadAloudButton"
	_read_aloud_button.custom_minimum_size.y = 72.0
	_read_aloud_button.add_theme_font_size_override("font_size", _fs(15, 12, 13))
	_read_aloud_button.pressed.connect(_on_read_aloud_pressed)
	actions.add_child(_read_aloud_button)

	_reading_done_label = UIKit.body_medium_label(
		"Wonderful reading! You finished the story.", 14, true, true)
	_reading_done_label.name = "ReadingDoneLabel"
	_reading_done_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reading_done_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reading_done_label.visible = false
	_reading_done_label.add_theme_font_size_override("font_size", _fs(14, 11, 12))
	_reading_done_label.add_theme_color_override("font_color", Color(0.09, 0.36, 0.13))
	_reading_done_label.add_theme_constant_override("outline_size", 0)
	column.add_child(_reading_done_label)

	var honest: Label = UIKit.body_medium_label(
		"There is no microphone check here. Read aloud to your teacher or a classmate.",
		12, true, true)
	honest.name = "ReadAloudHonestNote"
	honest.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	honest.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	honest.add_theme_font_size_override("font_size", _fs(12, 10, 11))
	honest.add_theme_color_override("font_color", WQColors.INK_SOFT)
	honest.add_theme_constant_override("outline_size", 0)
	column.add_child(honest)
	return board


## A Button whose visible text is a wrapping child Label, so long answer and
## event strings never depend on Button's own text wrapping.
func _labelled_button(text: String) -> Button:
	var button: Button = Button.new()
	button.text = ""
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_stylebox_override("normal", _cream_card_box())
	button.add_theme_stylebox_override("hover", _cream_card_box(true))
	button.add_theme_stylebox_override("pressed", _cream_card_box(false, true))
	button.add_theme_stylebox_override("hover_pressed", _cream_card_box(true, true))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.add_theme_stylebox_override("disabled", _cream_card_box(false, false, true))

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", int(round(UIKit.px(4.0))))
	margin.add_theme_constant_override("margin_right", int(round(UIKit.px(4.0))))
	margin.add_theme_constant_override("margin_top", int(round(UIKit.px(2.0))))
	margin.add_theme_constant_override("margin_bottom", int(round(UIKit.px(2.0))))
	button.add_child(margin)
	var label: Label = UIKit.body_medium_label(text, 14, true, true)
	label.name = "CardLabel"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", _fs(14, 11, 12))
	label.add_theme_constant_override("outline_size", 0)
	margin.add_child(label)
	return button


func _set_button_label(button: Button, text: String) -> void:
	if button == null:
		return
	var label: Label = button.find_child("CardLabel", true, false) as Label
	if label != null:
		label.text = text


# -----------------------------------------------------------------------------
# Word-hunt strip
# -----------------------------------------------------------------------------

func _build_hunt_strip() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "HuntStrip"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.92, 0.66), Color(0.62, 0.40, 0.10), 14)
	box.set_border_width_all(3)
	box.content_margin_left = UIKit.px(6.0)
	box.content_margin_right = UIKit.px(6.0)
	box.content_margin_top = UIKit.px(3.0)
	box.content_margin_bottom = UIKit.px(3.0)
	panel.add_theme_stylebox_override("panel", box)

	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(7.0))))
	panel.add_child(row)

	_hunt_replay_button = Button.new()
	_hunt_replay_button.name = "WordSpeakerButton"
	_hunt_replay_button.focus_mode = Control.FOCUS_NONE
	_hunt_replay_button.icon = ArtLibrary.UI_ACTIVITY_SOUND
	_hunt_replay_button.expand_icon = true
	var replay_side: float = maxf(UIKit.px(_lv(58.0, 46.0, 54.0)), 44.0)
	_hunt_replay_button.custom_minimum_size = Vector2(replay_side, replay_side)
	_hunt_replay_button.tooltip_text = "Hear the word again"
	_hunt_replay_button.add_theme_constant_override("icon_max_width", int(round(UIKit.px(32.0))))
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		_hunt_replay_button.add_theme_stylebox_override(state, _speaker_box(state))
	_hunt_replay_button.pressed.connect(_on_word_speaker_pressed)
	row.add_child(_hunt_replay_button)

	var find_column: VBoxContainer = VBoxContainer.new()
	find_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	find_column.add_theme_constant_override("separation", int(round(UIKit.px(0.0))))
	row.add_child(find_column)
	var find_label: Label = UIKit.body_medium_label("FIND THE WORD:", 11, true, false)
	find_label.name = "HuntFindLabel"
	find_label.add_theme_font_size_override("font_size", _fs(11, 9, 10))
	find_label.add_theme_color_override("font_color", Color(0.45, 0.26, 0.06))
	find_label.add_theme_constant_override("outline_size", 0)
	find_column.add_child(find_label)
	var word_row: HBoxContainer = HBoxContainer.new()
	word_row.alignment = BoxContainer.ALIGNMENT_CENTER
	word_row.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	find_column.add_child(word_row)
	var chip: PanelContainer = PanelContainer.new()
	chip.name = "HuntWordChip"
	var chip_box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.88), Color(0.62, 0.40, 0.10), 9)
	chip_box.set_border_width_all(2)
	chip_box.content_margin_left = UIKit.px(9.0)
	chip_box.content_margin_right = UIKit.px(9.0)
	chip_box.content_margin_top = UIKit.px(0.0)
	chip_box.content_margin_bottom = UIKit.px(1.0)
	chip.add_theme_stylebox_override("panel", chip_box)
	_hunt_word_label = UIKit.display_label(hunt_target_word(), 26, WQColors.WOOD_DARK)
	_hunt_word_label.name = "HuntWordLabel"
	_hunt_word_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hunt_word_label.add_theme_font_size_override("font_size", _fs(23, 18, 20))
	_hunt_word_label.add_theme_constant_override("outline_size", 0)
	chip.add_child(_hunt_word_label)
	word_row.add_child(chip)

	_audio_status = UIKit.body_medium_label(AUDIO_READY, 9, true, false)
	_audio_status.name = "AudioStatusLabel"
	_audio_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_audio_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_audio_status.add_theme_font_size_override("font_size", _fs(9, 8, 8))
	_audio_status.add_theme_color_override("font_color", Color(0.45, 0.26, 0.06))
	_audio_status.add_theme_constant_override("outline_size", 0)
	find_column.add_child(_audio_status)

	var progress_column: VBoxContainer = VBoxContainer.new()
	progress_column.alignment = BoxContainer.ALIGNMENT_CENTER
	progress_column.add_theme_constant_override("separation", int(round(UIKit.px(0.0))))
	row.add_child(progress_column)
	var hunt_caption: Label = UIKit.body_medium_label("WORD HUNT", 9, true, false)
	hunt_caption.name = "HuntCaption"
	hunt_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hunt_caption.add_theme_font_size_override("font_size", _fs(9, 8, 8))
	hunt_caption.add_theme_color_override("font_color", Color(0.45, 0.26, 0.06))
	hunt_caption.add_theme_constant_override("outline_size", 0)
	progress_column.add_child(hunt_caption)
	# This counter is the CURRENT target position, never completed words, so it
	# is labelled explicitly instead of reading like awarded progress.
	_hunt_progress_label = UIKit.display_label(
		"TARGET %d / %d" % [hunt_position(), hunt_total()], 17, WQColors.WOOD_DARK)
	_hunt_progress_label.name = "HuntProgressLabel"
	_hunt_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hunt_progress_label.add_theme_font_size_override("font_size", _fs(17, 13, 14))
	_hunt_progress_label.add_theme_constant_override("outline_size", 0)
	progress_column.add_child(_hunt_progress_label)

	_hunt_next_button = Button.new()
	_hunt_next_button.name = "HuntNextButton"
	_hunt_next_button.focus_mode = Control.FOCUS_NONE
	_hunt_next_button.custom_minimum_size = Vector2(replay_side, replay_side)
	_hunt_next_button.tooltip_text = "Go to the next item"
	_hunt_next_button.add_theme_stylebox_override("normal", _round_action_box(NEXT_GREEN, false))
	_hunt_next_button.add_theme_stylebox_override("hover", _round_action_box(NEXT_GREEN.lightened(0.12), false))
	_hunt_next_button.add_theme_stylebox_override("pressed", _round_action_box(NEXT_GREEN.darkened(0.18), true))
	_hunt_next_button.add_theme_stylebox_override("hover_pressed", _round_action_box(NEXT_GREEN.darkened(0.18), true))
	_hunt_next_button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_hunt_next_button.add_theme_stylebox_override("disabled", _round_action_box(Color(0.62, 0.66, 0.58), false))
	var chevron: Chevron = Chevron.new()
	chevron.points_right = true
	chevron.colour = Color(1.0, 0.98, 0.92)
	_hunt_next_button.add_child(chevron)
	chevron.set_anchors_preset(Control.PRESET_FULL_RECT)
	chevron.offset_left = UIKit.px(18.0)
	chevron.offset_right = -UIKit.px(18.0)
	chevron.offset_top = UIKit.px(16.0)
	chevron.offset_bottom = -UIKit.px(16.0)
	_hunt_next_button.pressed.connect(_on_next_pressed)
	row.add_child(_hunt_next_button)
	return panel


# -----------------------------------------------------------------------------
# Footer
# -----------------------------------------------------------------------------

func _build_footer() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "Footer"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(7.0))))

	# Feedback lives in the footer's reserved row (the row is already as tall
	# as NEXT), so showing a message can never push NEXT out of the viewport.
	_feedback_label = UIKit.body_medium_label(feedback_text, 18, true, true)
	_feedback_label.name = "FeedbackLabel"
	_feedback_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_label.add_theme_font_size_override("font_size", _fs(18, 13, 15))
	_feedback_label.add_theme_constant_override("outline_size", 0)
	_feedback_panel = PanelContainer.new()
	_feedback_panel.name = "FeedbackPanel"
	_feedback_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_feedback_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_feedback_panel.visible = not feedback_text.strip_edges().is_empty()
	var feedback_box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.94), Color(0.62, 0.45, 0.28, 0.55), 10)
	feedback_box.set_border_width_all(2)
	feedback_box.content_margin_left = UIKit.px(6.0)
	feedback_box.content_margin_right = UIKit.px(6.0)
	feedback_box.content_margin_top = UIKit.px(1.0)
	feedback_box.content_margin_bottom = UIKit.px(1.0)
	_feedback_panel.add_theme_stylebox_override("panel", feedback_box)
	_feedback_panel.add_child(_feedback_label)
	row.add_child(_feedback_panel)
	_refresh_feedback()

	_next_button = _pill_button("NEXT  ›", true, Vector2(190.0, 88.0))
	_next_button.name = "NextButton"
	_next_button.custom_minimum_size.y = 88.0
	_next_button.add_theme_font_size_override("font_size", _fs(21, 16, 18))
	_next_button.disabled = not pair_solved()
	_next_button.pressed.connect(_on_next_pressed)
	row.add_child(_next_button)
	return row


# -----------------------------------------------------------------------------
# Refresh
# -----------------------------------------------------------------------------

func _refresh_all() -> void:
	_refresh_progress()
	_refresh_feedback()
	_refresh_next()
	_refresh_hunt_tokens()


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
	if _feedback_panel != null and is_instance_valid(_feedback_panel):
		_feedback_panel.visible = not feedback_text.strip_edges().is_empty()
	if _reading_done_label != null and is_instance_valid(_reading_done_label):
		_reading_done_label.visible = current_kind() == KIND_READ_ALOUD and task_solved


func _refresh_next() -> void:
	var ready: bool = pair_solved()
	if _next_button != null and is_instance_valid(_next_button):
		_next_button.disabled = not ready or _advancing
		_next_button.modulate = Color.WHITE if ready else Color(0.82, 0.86, 0.80, 0.85)
	if _hunt_next_button != null and is_instance_valid(_hunt_next_button):
		_hunt_next_button.disabled = not ready or _advancing


func _refresh_choices() -> void:
	var answer_index: int = int(current_task_item().get("answer_index", -1))
	for slot: int in _choice_buttons.size():
		var button: Button = _choice_buttons[slot]
		if button == null or not is_instance_valid(button):
			continue
		var kind: String = "normal"
		if _solved_choice_slot == slot or (task_solved and slot == answer_index):
			kind = "correct"
		elif _wrong_choices.has(slot):
			kind = "wrong"
		button.disabled = _wrong_choices.has(slot) or _solved_choice_slot == slot
		button.add_theme_stylebox_override("normal", _choice_box(slot, kind, "normal"))
		button.add_theme_stylebox_override("hover", _choice_box(slot, kind, "hover"))
		button.add_theme_stylebox_override("pressed", _choice_box(slot, kind, "pressed"))
		button.add_theme_stylebox_override("hover_pressed", _choice_box(slot, kind, "pressed"))
		button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		button.add_theme_stylebox_override("disabled", _choice_box(slot, kind, "normal"))


func _refresh_hunt_tokens() -> void:
	for entry: Dictionary in _hunt_tokens:
		var button: Button = entry.get("button") as Button
		if button == null or not is_instance_valid(button):
			continue
		var word: String = str(entry.get("word", ""))
		var index: int = int(entry.get("index", -1))
		var state: String = "plain"
		if hunt_solved and word == _solved_hunt_word.to_lower():
			state = "found"
		elif index == _last_wrong_token:
			state = "wrong"
		elif _target_listed(word):
			state = "target"
		for style_state: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			button.add_theme_stylebox_override(style_state, _token_box(word, state))


func _refresh_sequence() -> void:
	var order: Array = current_task_item().get("order", []) as Array
	var events: Array = current_task_item().get("events", []) as Array
	var event_text: Dictionary = {}
	for raw: Variant in events:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var event: Dictionary = raw
		event_text[str(event.get("id", ""))] = str(event.get("text", ""))
	for event_id: String in _sequence_cards:
		var card: Button = _sequence_cards[event_id] as Button
		if card == null or not is_instance_valid(card):
			continue
		var placed: bool = _sequence_order.has(event_id)
		card.disabled = placed or task_solved
		card.modulate = Color(0.72, 0.72, 0.72) if placed else Color.WHITE
	for slot: int in _sequence_slots.size():
		var slot_button: Button = _sequence_slots[slot]
		if slot_button == null or not is_instance_valid(slot_button):
			continue
		var placed_id: String = _sequence_order[slot] if slot < _sequence_order.size() else ""
		if placed_id.is_empty():
			_set_button_label(slot_button, "%d · Tap an event" % (slot + 1))
			slot_button.disabled = true
		else:
			_set_button_label(slot_button, "%d. %s" % [slot + 1, str(event_text.get(placed_id, ""))])
			slot_button.disabled = task_solved
		var kind: String = "normal"
		if task_solved:
			kind = "correct"
		elif _sequence_checked_wrong and slot < _sequence_order.size():
			kind = "wrong"
		slot_button.add_theme_stylebox_override("normal", _cream_card_box(false, false, false, kind))
		slot_button.add_theme_stylebox_override("hover", _cream_card_box(true, false, false, kind))
		slot_button.add_theme_stylebox_override("pressed", _cream_card_box(false, true, false, kind))
		slot_button.add_theme_stylebox_override("hover_pressed", _cream_card_box(true, true, false, kind))
		slot_button.add_theme_stylebox_override("disabled", _cream_card_box(false, false, true, kind))
	if _check_order_button != null and is_instance_valid(_check_order_button):
		_check_order_button.disabled = task_solved or _sequence_order.size() < 3
	if _clear_order_button != null and is_instance_valid(_clear_order_button):
		_clear_order_button.disabled = task_solved or _sequence_order.is_empty()
	if _sequence_success_banner != null and is_instance_valid(_sequence_success_banner):
		_sequence_success_banner.visible = task_solved
	if order.is_empty():
		push_error("[SchoolWordSimulate] sequence item has no order.")


# -----------------------------------------------------------------------------
# Audio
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


func _on_word_speaker_pressed() -> void:
	if completed:
		return
	word_speaker_press_count += 1
	var word: String = hunt_target_word()
	if word.is_empty():
		return
	last_audio_request = word
	last_audio_ok = _speak_word_female(word)
	audio_unavailable = not last_audio_ok
	if _audio_status != null and is_instance_valid(_audio_status):
		_audio_status.text = AUDIO_UNAVAILABLE if audio_unavailable else AUDIO_READY
		_audio_status.add_theme_color_override("font_color",
			Color(0.70, 0.12, 0.12) if audio_unavailable else Color(0.45, 0.26, 0.06))


## Autoplays the requested word once per paired screen. It never selects an
## answer, and a resize rebuild does not replay it.
func _speak_item_word_if_needed() -> void:
	if completed or current_hunt_item().is_empty():
		return
	var key: String = "pair:%d" % pair_index
	if _spoken_for_pair == key:
		return
	_spoken_for_pair = key
	auto_speak_count += 1
	var word: String = hunt_target_word()
	last_audio_request = word
	last_audio_ok = _speak_word_female(word)
	audio_unavailable = not last_audio_ok
	if _audio_status != null and is_instance_valid(_audio_status):
		_audio_status.text = AUDIO_UNAVAILABLE if audio_unavailable else AUDIO_READY
		_audio_status.add_theme_color_override("font_color",
			Color(0.70, 0.12, 0.12) if audio_unavailable else Color(0.45, 0.26, 0.06))


func _on_speaker_pressed() -> void:
	if completed:
		return
	speaker_press_count += 1
	_play_story()


## Plays the passage sentence by sentence, highlighting the current sentence.
## Only audio and highlight state change: no answer, score or progress state is
## touched, which is what keeps the speaker independent of the activity.
func _play_story() -> void:
	_story_token += 1
	var token: int = _story_token
	_story_playing = true
	_story_sentence = 0
	_story_tick(token)


func _story_tick(token: int) -> void:
	if token != _story_token or not _story_playing:
		return
	var sentences: Array[String] = _story_sentences()
	if _story_sentence >= sentences.size():
		_story_playing = false
		_story_sentence = -1
		_refresh_story_highlight()
		return
	var index: int = _story_sentence
	var sentence: String = sentences[index]
	last_audio_request = sentence
	last_audio_ok = _speak_sentence_female(sentence)
	audio_unavailable = not last_audio_ok
	_refresh_story_highlight()
	_story_sentence += 1
	var delay: float = _sentence_seconds(sentence)
	get_tree().create_timer(delay).timeout.connect(_story_tick.bind(token))


func _sentence_seconds(sentence: String) -> float:
	if story_step_seconds >= 0.0:
		return story_step_seconds
	var word_count: int = sentence.split(" ", false).size()
	return clampf(0.9 + float(word_count) * 0.42, 1.8, 5.5)


func _refresh_story_highlight() -> void:
	for index: int in _story_sentence_panels.size():
		var panel: PanelContainer = _story_sentence_panels[index]
		if panel == null or not is_instance_valid(panel):
			continue
		panel.add_theme_stylebox_override("panel", _sentence_box(index == _story_sentence))


# -----------------------------------------------------------------------------
# Interaction: word hunt
# -----------------------------------------------------------------------------

func _on_story_word_pressed(token_index: int) -> void:
	if hunt_solved or completed:
		return
	if token_index < 0 or token_index >= _hunt_tokens.size():
		return
	var entry: Dictionary = _hunt_tokens[token_index]
	var word: String = str(entry.get("word", ""))
	var target: String = hunt_target_word().to_lower()
	if word == target:
		_solved_hunt_word = target
		_last_wrong_token = -1
		feedback_text = "Yes! You found '%s'." % hunt_target_word()
		feedback_kind = "correct"
		Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
		_guide_react(true)
		_mark_hunt_solved()
		_refresh_hunt_tokens()
		return
	_hunt_wrong_count += 1
	_last_wrong_token = token_index
	_hunt_missed = true
	feedback_kind = "hint" if _hunt_wrong_count >= 2 else "wrong"
	feedback_text = _hunt_hint_text() if _hunt_wrong_count >= 2 \
		else "Good try! Look for '%s'." % hunt_target_word()
	Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
	_guide_react(false)
	_refresh_hunt_tokens()
	_refresh_feedback()


func _hunt_hint_text() -> String:
	if _hunt_wrong_count >= 2 and not hunt_target_word().is_empty():
		var word: String = hunt_target_word()
		return "Hint: it starts with '%s' and has %d letters." % [word.substr(0, 1).to_upper(), word.length()]
	return "Tap the word where it appears above. Some words appear more than once!"


# -----------------------------------------------------------------------------
# Interaction: multiple choice (comprehension + reflection)
# -----------------------------------------------------------------------------

func _on_choice_pressed(slot: int) -> void:
	if task_solved or completed:
		return
	if slot < 0 or slot >= 3 or _wrong_choices.has(slot):
		return
	var answer_index: int = int(current_task_item().get("answer_index", -1))
	if slot == answer_index:
		_solved_choice_slot = slot
		feedback_text = "Great job! That's correct!"
		feedback_kind = "correct"
		Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
		_guide_react(true)
		_mark_task_solved()
		_refresh_choices()
		return
	_wrong_choices.append(slot)
	_task_missed = true
	feedback_text = "Good try! Read the story again and choose another answer."
	feedback_kind = "wrong"
	Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
	_guide_react(false)
	_refresh_choices()
	_refresh_feedback()


# -----------------------------------------------------------------------------
# Interaction: event ordering
# -----------------------------------------------------------------------------

func _on_sequence_event_pressed(event_id: String) -> void:
	if task_solved or completed:
		return
	if _sequence_order.has(event_id) or _sequence_order.size() >= 3:
		return
	_sequence_order.append(event_id)
	_sequence_checked_wrong = false
	feedback_text = "Keep going! Place the other events."
	feedback_kind = ""
	_refresh_sequence()
	_refresh_feedback()


func _on_sequence_slot_pressed(slot: int) -> void:
	if task_solved or completed:
		return
	if slot < 0 or slot >= _sequence_order.size():
		return
	_sequence_order.remove_at(slot)
	_sequence_checked_wrong = false
	feedback_text = "Tap the cards in the order they happened."
	feedback_kind = ""
	_refresh_sequence()
	_refresh_feedback()


func _on_clear_order_pressed() -> void:
	if task_solved or completed:
		return
	_sequence_order.clear()
	_sequence_checked_wrong = false
	feedback_text = ""
	feedback_kind = ""
	_refresh_sequence()
	_refresh_feedback()


func _on_check_order_pressed() -> void:
	if task_solved or completed:
		return
	var correct: Array = current_task_item().get("order", []) as Array
	if _sequence_order.size() != correct.size():
		feedback_text = "Place all three events first."
		feedback_kind = "wrong"
		return
	var matches: bool = true
	for index: int in correct.size():
		if _sequence_order[index] != str(correct[index]):
			matches = false
			break
	if matches:
		feedback_text = "Well done! The events are in the right order."
		feedback_kind = "correct"
		Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
		_guide_react(true)
		_mark_task_solved()
		_refresh_sequence()
		return
	_sequence_checked_wrong = true
	_task_missed = true
	feedback_text = "Not quite. Think: what happened first?"
	feedback_kind = "wrong"
	Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
	_guide_react(false)
	_refresh_sequence()
	_refresh_feedback()


# -----------------------------------------------------------------------------
# Interaction: read aloud
# -----------------------------------------------------------------------------

func _on_model_read_pressed() -> void:
	_read_aloud_model_played = true
	_play_story()


func _on_read_aloud_pressed() -> void:
	if task_solved or completed:
		return
	feedback_text = "Wonderful reading! Keep your voice strong and clear."
	feedback_kind = "correct"
	Session1Audio.play_sfx(Session1Audio.KEY_COMPLETE)
	_guide_react(true)
	_mark_task_solved()


# -----------------------------------------------------------------------------
# Shared item completion
# -----------------------------------------------------------------------------

func _mark_hunt_solved() -> void:
	if hunt_solved:
		return
	hunt_solved = true
	completed_count = mini(completed_count + 1, TOTAL_ITEMS)
	if not _hunt_scored:
		_hunt_scored = true
		if not _hunt_missed:
			score += 1
		else:
			_record_missed(str(current_hunt_item().get("label", hunt_target_word())))
	_refresh_all()


func _mark_task_solved() -> void:
	if task_solved:
		return
	task_solved = true
	completed_count = mini(completed_count + 1, TOTAL_ITEMS)
	if not _task_scored:
		_task_scored = true
		if current_kind() != KIND_READ_ALOUD:
			if not _task_missed:
				score += 1
			else:
				_record_missed(str(current_task_item().get("label", "")))
	_refresh_all()


func _record_missed(label: String) -> void:
	var clean: String = label.strip_edges()
	if clean.is_empty():
		return
	if not missed.has(clean):
		missed.append(clean)


func _guide_react(success: bool) -> void:
	if _presentation != null:
		_presentation.guide_react(success)


func _on_next_pressed() -> void:
	if _advancing or not pair_solved() or completed:
		return
	_advancing = true
	next_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	_story_token += 1
	_story_playing = false
	pair_index += 1
	if pair_index >= pairs.size():
		_finish_mission()
		_advancing = false
		return
	_reset_pair_state()
	_advancing = false
	_rebuild()


func _reset_pair_state() -> void:
	hunt_solved = false
	task_solved = false
	pair_missed = false
	feedback_text = ""
	feedback_kind = ""
	_last_wrong_token = -1
	_hunt_wrong_count = 0
	_solved_hunt_word = ""
	_hunt_scored = false
	_hunt_missed = false
	_wrong_choices.clear()
	_solved_choice_slot = -1
	_task_scored = false
	_task_missed = false
	_sequence_order.clear()
	_sequence_checked_wrong = false
	_read_aloud_model_played = false


# -----------------------------------------------------------------------------
# Completion
# -----------------------------------------------------------------------------

func _finish_mission() -> void:
	completed = true
	_story_token += 1
	_story_playing = false
	WordTrailAudio.stop()
	if not completion_recorded:
		completion_recorded = true
		GameState.record_word_trail_step(LOCATION_ID, STEP_ID, score, SCORABLE_ITEMS, missed.duplicate())
		Session1Audio.play_sfx(Session1Audio.KEY_COMPLETE)
	_rebuild()


func _earned_stars() -> int:
	if score >= 17:
		return 3
	if score >= 13:
		return 2
	if score >= 9:
		return 1
	return 0


func _build_completion() -> Control:
	var centre: CenterContainer = CenterContainer.new()
	centre.name = "CompletionCentre"
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centre.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var panel: PanelContainer = PanelContainer.new()
	panel.name = "CompletionPanel"
	panel.custom_minimum_size = Vector2(UIKit.px(640.0), 0.0)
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

	var stars: HBoxContainer = HBoxContainer.new()
	stars.name = "CompletionStars"
	stars.alignment = BoxContainer.ALIGNMENT_CENTER
	stars.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	column.add_child(stars)
	for index: int in 3:
		var star: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_STAR,
			Vector2(UIKit.px(46.0 - float(index) * 5.0), UIKit.px(46.0 - float(index) * 5.0)))
		star.name = "CompletionStar%d" % (index + 1)
		star.modulate = Color.WHITE if index < _earned_stars() else Color(0.62, 0.60, 0.56)
		stars.add_child(star)

	var title: Label = UIKit.display_label("FINAL CHALLENGE COMPLETE!", 30, Color(0.08, 0.42, 0.40))
	title.name = "CompletionTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", _fs(30, 22, 24))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)

	var subtitle: Label = UIKit.body_medium_label(
		"Congratulations, Word Quest Hero! You completed the Maglambing Word Quest Final Challenge! You learned that honesty and helpfulness make our school community better.",
		18, true, true)
	subtitle.name = "CompletionSubtitle"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_font_size_override("font_size", _fs(18, 14, 15))
	subtitle.add_theme_color_override("font_color", WQColors.INK_SOFT)
	subtitle.add_theme_constant_override("outline_size", 0)
	column.add_child(subtitle)

	var score_line: Label = UIKit.display_label(
		"Correct answers: %d / %d" % [score, SCORABLE_ITEMS], 22, WQColors.WOOD_DARK)
	score_line.name = "CompletionScore"
	score_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_line.add_theme_font_size_override("font_size", _fs(22, 17, 19))
	score_line.add_theme_constant_override("outline_size", 0)
	column.add_child(score_line)

	var stars_line: Label = UIKit.body_medium_label(
		"Stars earned: %d / %d" % [score, SCORABLE_ITEMS], 16, true, true)
	stars_line.name = "CompletionStarsEarned"
	stars_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stars_line.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	stars_line.add_theme_color_override("font_color", WQColors.INK_SOFT)
	stars_line.add_theme_constant_override("outline_size", 0)
	column.add_child(stars_line)

	var read_line: Label = UIKit.body_medium_label(
		"Read-aloud practice: completed", 15, true, true)
	read_line.name = "CompletionReadAloud"
	read_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	read_line.add_theme_font_size_override("font_size", _fs(15, 12, 13))
	read_line.add_theme_color_override("font_color", Color(0.08, 0.42, 0.40))
	read_line.add_theme_constant_override("outline_size", 0)
	column.add_child(read_line)

	if not missed.is_empty():
		var missed_line: Label = UIKit.body_medium_label(
			"Practice next: %s" % ", ".join(missed), 15, true, true)
		missed_line.name = "CompletionMissed"
		missed_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		missed_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		missed_line.add_theme_font_size_override("font_size", _fs(15, 12, 13))
		missed_line.add_theme_color_override("font_color", WQColors.INK_SOFT)
		missed_line.add_theme_constant_override("outline_size", 0)
		column.add_child(missed_line)

	var words_column: VBoxContainer = VBoxContainer.new()
	words_column.name = "CompletionWords"
	words_column.alignment = BoxContainer.ALIGNMENT_CENTER
	words_column.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	column.add_child(words_column)
	for row_index: int in 2:
		var words_row: HBoxContainer = HBoxContainer.new()
		words_row.alignment = BoxContainer.ALIGNMENT_CENTER
		words_row.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
		words_column.add_child(words_row)
		for col_index: int in 5:
			var word: String = TARGET_WORDS[row_index * 5 + col_index]
			var chip: PanelContainer = PanelContainer.new()
			chip.name = "CompletionChip_%s" % word.to_lower()
			chip.custom_minimum_size = Vector2(UIKit.px(66.0), UIKit.px(34.0))
			var chip_box: StyleBoxFlat = _flat_box(_word_color(word), _word_color(word).darkened(0.38), 10)
			chip_box.set_border_width_all(2)
			chip.add_theme_stylebox_override("panel", chip_box)
			var chip_label: Label = UIKit.display_label(word, 18, WQColors.INK)
			chip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			chip_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			chip_label.add_theme_font_size_override("font_size", _fs(18, 15, 16))
			chip_label.add_theme_constant_override("outline_size", 0)
			chip.add_child(chip_label)
			words_row.add_child(chip)

	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.name = "CompletionButtons"
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	column.add_child(buttons)

	var again: Button = _pill_button("PLAY AGAIN", true, Vector2(220.0, 88.0))
	again.name = "PracticeAgainButton"
	again.add_theme_font_size_override("font_size", _fs(17, 14, 15))
	again.pressed.connect(_on_practice_again_pressed)
	buttons.add_child(again)

	var back: Button = _pill_button("BACK TO SCHOOL", false, Vector2(220.0, 88.0))
	back.name = "BackToSchoolButton"
	back.add_theme_font_size_override("font_size", _fs(17, 14, 15))
	back.pressed.connect(_on_back_pressed)
	buttons.add_child(back)
	return centre


func _word_color(word: String) -> Color:
	return WORD_COLORS.get(word.to_lower(), WQColors.CREAM_WARM) as Color


func _on_practice_again_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	_story_token += 1
	_story_playing = false
	pair_index = 0
	completed_count = 0
	score = 0
	missed.clear()
	completed = false
	completion_recorded = false
	last_audio_request = ""
	last_audio_ok = false
	audio_unavailable = false
	speaker_press_count = 0
	word_speaker_press_count = 0
	auto_speak_count = 0
	_spoken_for_pair = ""
	next_press_count = 0
	_reset_pair_state()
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
	_story_token += 1
	_story_playing = false
	home_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if suppress_navigation:
		return
	GameState.active_session_id = LOCATION_ID
	SceneRouter.goto_scene_faded(WORD_TRAIL_SCENE)


# -----------------------------------------------------------------------------
# Shared widgets and styles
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


func _round_action_box(fill: Color, pressed: bool) -> StyleBoxFlat:
	var box: StyleBoxFlat = _flat_box(fill, fill.darkened(0.30), 28)
	box.set_border_width_all(3)
	box.content_margin_left = UIKit.px(3.0)
	box.content_margin_right = UIKit.px(3.0)
	box.content_margin_top = UIKit.px(3.0)
	box.content_margin_bottom = UIKit.px(3.0)
	if pressed:
		box.content_margin_top = UIKit.px(5.0)
		box.content_margin_bottom = UIKit.px(1.0)
	return box


## Word-token chip. State: plain, target, wrong, found. Plain tokens stay
## transparent so the passage reads as flowing text, not as boxes.
func _token_box(word: String, state: String) -> StyleBoxFlat:
	var fill: Color = Color(0, 0, 0, 0)
	var edge: Color = Color(0, 0, 0, 0)
	if _target_listed(word):
		fill = _word_color(word)
		edge = _word_color(word).darkened(0.28)
	if state == "wrong":
		fill = Color(1.0, 0.80, 0.76)
		edge = Color(0.72, 0.14, 0.14)
	elif state == "found":
		fill = Color(0.70, 0.94, 0.72)
		edge = Color(0.16, 0.48, 0.22)
	var box: StyleBoxFlat = _flat_box(fill, edge, 6)
	box.set_border_width_all(2 if state != "plain" else (1 if _target_listed(word) else 0))
	box.content_margin_left = UIKit.px(3.0)
	box.content_margin_right = UIKit.px(3.0)
	box.content_margin_top = UIKit.px(0.0)
	box.content_margin_bottom = UIKit.px(1.0)
	return box


func _choice_box(slot: int, kind: String, state: String) -> StyleBoxFlat:
	var fill: Color = SLOT_COLORS[slot]
	var face: Color = fill
	var edge: Color = fill.darkened(0.34)
	if state == "hover":
		face = fill.lightened(0.08)
	elif state == "pressed":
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


func _cream_card_box(hover: bool = false, pressed: bool = false,
		disabled: bool = false, kind: String = "normal") -> StyleBoxFlat:
	var fill: Color = Color(1.0, 0.99, 0.93)
	var edge: Color = Color(0.66, 0.44, 0.24)
	if hover:
		fill = Color(1.0, 0.97, 0.84)
	if pressed:
		fill = Color(0.95, 0.88, 0.70)
	if disabled:
		fill = Color(0.90, 0.88, 0.82)
		edge = Color(0.60, 0.56, 0.50)
	if kind == "correct":
		fill = Color(0.82, 0.96, 0.84)
		edge = Color(0.16, 0.48, 0.22)
	elif kind == "wrong":
		fill = Color(1.0, 0.88, 0.88)
		edge = Color(0.72, 0.14, 0.14)
	var box: StyleBoxFlat = _flat_box(fill, edge, 10)
	box.set_border_width_all(2)
	box.content_margin_left = UIKit.px(3.0)
	box.content_margin_right = UIKit.px(3.0)
	box.content_margin_top = UIKit.px(1.0)
	box.content_margin_bottom = UIKit.px(1.0)
	return box


# -----------------------------------------------------------------------------
# Layout metrics (QA aid: proves the screen fits without a scrollbar)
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

## A vector chevron for the round navigation controls, drawn rather than typed
## so it cannot become a missing-glyph box.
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
		var reach: float = clampf(minf(h * 0.18, w * 0.9), 4.0, 10.0)
		var centre: Vector2 = Vector2(w * 0.5, h * 0.5)
		var points: PackedVector2Array = PackedVector2Array([
			centre + Vector2(-direction * reach * 0.6, -reach),
			centre + Vector2(direction * reach * 0.6, 0.0),
			centre + Vector2(-direction * reach * 0.6, reach),
		])
		draw_polyline(points, colour, maxf(2.0, h * 0.06), true)
