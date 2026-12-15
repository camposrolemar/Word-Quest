class_name LibuacanWordQuest
extends Control
## SESSION 7 / LIBUACAN / Activity 4 - PLAY: Libuacan Word Quest.
##
## The dedicated Libuacan PLAY screen, opened from the Libuacan hub's PLAY card:
## the final individual challenge at the Cold Spring, in five sections across
## the exact 20 items of `data/sessions/day_7_libuacan_cold_spring.json` (step4):
##
##   * TAP THE WORD (1-5, listen_choice) -- hear the word, tap it;
##   * FIND THE WORD (6-10, find_sentence) -- the sentence is shown, tap the word;
##   * COMPLETE THE SENTENCE (11-15, fill_blank) -- a continuous underline blank;
##   * STORY QUESTIONS (16-19, question) -- illustrated A/B/C answer cards;
##   * FINAL SEQUENCE (20, sequence_events) -- tap-to-place the three story
##     events in order and press CHECK (correct order B-A-C).
##
## Answering follows the destination retry convention: a wrong tap spends only
## that choice and keeps the item open; only a first-try correct tap scores and
## awards one water-drop badge (max 20, once per item). Word Recognition
## (items 1-15) and Comprehension (16-20) are tracked separately. Passing is
## 16+ correct: only then does the screen record completion
## (record_word_trail_step + record_attempt + competency, the Farm/Gym PLAY
## triple), complete Libuacan and unlock School. Below target nothing canonical
## is recorded -- the hub PLAY card and Daily gate stay honestly incomplete --
## and the learner reviews mistakes (no points can change in review) or
## practices again.
##
## Behind the interface runs the persistent Libuacan3DPresentation: the real
## production spring water, rocks, palms, cottages, stone path and wooden sign
## in a dedicated SubViewport, with the learner's own Player3D rig standing in
## the GuideFlank reserve beside the board.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")
const WQStyles = preload("res://scripts/ui/word_quest_styles.gd")
const WQColors = preload("res://resources/ui/theme/WordQuestColors.gd")
const WordTrailAudio = preload("res://scripts/ui/word_trail_audio.gd")
const Session1Audio = preload("res://scripts/ui/session1_audio.gd")
const WORD_TRAIL_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"

const LOCATION_ID: String = "libuacan_cold_spring"
const STEP_ID: String = "step4"
const TOTAL_ITEMS: int = 20
const SESSION_TEXT: String = "SESSION 7: LIBUACAN"
const STEP_TEXT: String = "STEP 4 – PLAY"
const TITLE_TEXT: String = "Libuacan Word Quest"
const SUBTITLE_TEXT: String = "Libuacan Word Quest"
const BLANK: String = "_____"
const CHALLENGE_TEXT: String = "Can you find the words and solve the mystery?"

## The PLAY story, exactly as specified for this activity (the short form; the
## step3 passage in the JSON belongs to SIMULATE and is not reused here).
const STORY_TEXT: String = "We found a purse near the Libuacan Cold Spring. The purse was wet, and a visitor said it belonged to her. We gave it to the caretaker."
const FALLBACK_PASS_THRESHOLD: int = 16
const COMPETENCY_CODE: String = "EN3VWK-I-1"
const BOOK_TEXTURE: Texture2D = preload("res://assets/art/word_corner/clue_book.svg")

## Verified free story-object models (see docs/ASSET_INVENTORY.md section 15):
## Quaternius Bag / Book2_Open / Farmer / Worker / Casual2 / Key (CC0),
## the_normalgamer beach ball (CC BY 3.0), CreativeTrio Cottage + Hoe (CC0).
const PURSE_BAG_MODEL: PackedScene = preload("res://assets/models/story_props/purse_bag_quaternius.glb")
const BALL_MODEL: PackedScene = preload("res://assets/models/story_props/beach_ball_normalgamer.glb")
const BOOK_MODEL: PackedScene = preload("res://assets/models/story_props/book2_open_quaternius.glb")
const COTTAGE_MODEL: PackedScene = preload("res://assets/models/story_props/cottage_creativetrio.glb")
const FARMER_MODEL: PackedScene = preload("res://assets/models/story_props/farmer_quaternius.glb")
const WORKER_MODEL: PackedScene = preload("res://assets/models/story_props/worker_quaternius.glb")
const CASUAL_MODEL: PackedScene = preload("res://assets/models/story_props/casual2_quaternius.glb")
const KEY_MODEL: PackedScene = preload("res://assets/models/story_props/key_quaternius.glb")
const HOE_MODEL: PackedScene = preload("res://assets/models/story_props/hoe_creativetrio.glb")

## Illustrated-card picture kinds keyed by normalised choice text (items 16-19).
## Anything unmapped falls back to the purse -- never a blank card.
const CHOICE_PICTURES: Dictionary = {
	"a purse": "purse",
	"a ball": "ball",
	"a book": "book",
	"a purse was lost.": "purse_lost",
	"the spring disappeared.": "spring_dry",
	"the cottages were closed.": "cottages_closed",
	"the caretaker": "caretaker",
	"a shopkeeper": "shopkeeper",
	"a farmer": "farmer",
	"keeping the purse": "keeping",
	"returning the purse to its owner": "returning",
	"hiding the purse": "hiding",
}

## The five high-frequency target words, in the session JSON's order.
const TARGET_WORDS: Array[String] = ["the", "we", "was", "and", "said"]

## Category bands by 1-based item number: 1-15 word recognition, 16-20 comprehension.

## The eight learner instructions for the Word Quest, exactly as specified.
## The same list appears on the introduction and on the left gameplay panel.
const INSTRUCTIONS: Array[String] = [
	"Read the instruction displayed on the screen.",
	"Listen to the word or sentence when audio is available.",
	"Tap the correct target word or answer.",
	"Read the sentence aloud after answering.",
	"Arrange story events when prompted.",
	"Earn one water-drop badge for every correct answer.",
	"Review missed words and questions.",
	"Complete all 20 items.",
]

const PANEL_INSTRUCTIONS: Array[String] = [
	"Read the instruction displayed on the screen.",
	"Listen to the word or sentence when audio is available.",
	"Tap the correct target word or answer.",
	"Read the sentence aloud after answering.",
	"Arrange story events when prompted.",
	"Earn one water-drop badge for every correct answer.",
	"Review missed words and questions.",
	"Complete all 20 items.",
]

const INSTRUCTION_COLORS: Array[Color] = [
	Color(0.91, 0.35, 0.31),
	Color(0.28, 0.62, 0.90),
	Color(0.30, 0.68, 0.36),
	Color(0.95, 0.62, 0.18),
	Color(0.62, 0.40, 0.84),
	Color(0.90, 0.40, 0.62),
	Color(0.16, 0.65, 0.60),
	Color(0.78, 0.55, 0.20),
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
const FALLBACK_PASSAGE: String = "We found a purse near the Libuacan Cold Spring. The purse was wet, and a visitor said it belonged to her. We gave it to the caretaker."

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
## PLAY scoring state. `score` is the first-try correct count and also the
## water-drop count (one drop per first-try correct, once per item, main pass
## only). Category counters split items 1-15 (word) from 16-20 (comprehension).
var drops: int = 0
var word_recognition: int = 0
var comprehension: int = 0
var awarded_items: Array[int] = []
var missed_items: Array[int] = []
var passed: bool = false
var pass_threshold: int = 16
var _stars_before_finale: int = 0
## Review-list / practice-try state. Practice never touches score, drops,
## missed lists, or any recording call.
var show_mistakes: bool = false
var in_practice: bool = false
var practice_index: int = -1
var practiced_items: Array[int] = []
## Item 20 sequencing state: event ids in slot order, wrong CHECK count.
var _seq_placed: Array[String] = []
var _seq_wrong_checks: int = 0
var _seq_last_wrong: bool = false
var _drop_count_label: Label = null
var _drop_plaque: PanelContainer = null
var _drop_tween: Tween = null
var start_press_count: int = 0
var speaker_press_count: int = 0
var choice_press_count: int = 0
var next_press_count: int = 0
var home_press_count: int = 0
var layout_metrics: Dictionary = {}

var _progress_label: Label = null
var _progress_seeds: Control = null
var _score_label: Label = null  # (legacy name kept out of PLAY; drops use _drop_count_label)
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
var _check_button: Button = null
var _seq_count_label: Label = null
var _sequence_slot_buttons: Array[Button] = []
var _event_card_buttons: Dictionary = {}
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
## Shared offscreen story-object renderer: persistent like _presentation,
## idle-disabled, renders each picture kind once into a cached texture.
var _story_renderer: SubViewport = null
var _story_stage: Node3D = null
var _story_camera: Camera3D = null
var _picture_cache: Dictionary = {}
var _picture_capture_started: bool = false
var _presentation: Libuacan3DPresentation = null
## The item whose prompt has already been spoken automatically, so a viewport resize
## rebuild never makes the app talk over itself.
var _spoken_key: String = ""


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	items = _load_items()
	_make_libuacan_presentation()
	_make_story_renderer()
	call_deferred("_capture_all_pictures")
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

## Reads the exact Libuacan PLAY sequence (step4) from the session JSON, in
## presentation order: 5 listen_choice, 5 find_sentence, 5 fill_blank,
## 4 question, 1 sequence_events. The answer is resolved per kind (`spoken`
## for listen, `target` for find, `answer` for fill/question; the sequence
## item carries `events` + `order` instead of choices). Category is derived
## from position: items 1-15 word recognition, 16-20 comprehension. Returns
## an empty list -- and the screen shows an honest "mission not available"
## panel -- if the data is missing or unreadable.
func _load_items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not WordTrailContent.has_content(LOCATION_ID):
		return out
	var content: WordTrailContent = WordTrailContent.load_content(LOCATION_ID)
	if content == null or not content.loaded:
		return out
	step_data = content.step(STEP_ID)
	var threshold: int = int(step_data.get("pass_threshold", FALLBACK_PASS_THRESHOLD))
	pass_threshold = clampi(threshold, 1, TOTAL_ITEMS) if threshold > 0 else FALLBACK_PASS_THRESHOLD
	var counts: Dictionary = {"listen_choice": 0, "find_sentence": 0, "fill_blank": 0, "question": 0, "sequence_events": 0}
	for raw_item: Dictionary in content.flat_items(STEP_ID):
		var kind: String = str(raw_item.get("kind", "")).strip_edges()
		if not counts.has(kind):
			continue
		var number: int = out.size() + 1
		var category: String = "word" if number <= 15 else "comprehension"
		if kind == "sequence_events":
			var events: Array = []
			var ids: Array[String] = []
			for entry: Variant in raw_item.get("events", []) as Array:
				var ev: Dictionary = entry as Dictionary
				var id: String = str(ev.get("id", "")).strip_edges()
				var text: String = str(ev.get("text", "")).strip_edges()
				if not id.is_empty() and not text.is_empty():
					events.append({"id": id, "text": text})
					ids.append(id)
			var order: Array[String] = []
			for entry: Variant in raw_item.get("order", []) as Array:
				order.append(str(entry).strip_edges())
			if events.size() < 2 or order.size() != events.size():
				push_error("[LibuacanWordQuest] sequence item %d needs as many order entries as events." % number)
				continue
			out.append({
				"kind": kind,
				"section": "final_sequence",
				"category": category,
				"number": number,
				"spoken": "",
				"sentence": "",
				"target": "",
				"question": str(raw_item.get("question", "")).strip_edges(),
				"choices": [],
				"answer": "",
				"events": events,
				"order": order,
			})
			counts[kind] = int(counts[kind]) + 1
			continue
		var raw_choices: Array = raw_item.get("choices", []) as Array
		var choices: Array[String] = []
		for raw: Variant in raw_choices:
			choices.append(str(raw).strip_edges())
		if choices.size() != 3:
			continue
		var sentence: String = str(raw_item.get("sentence", "")).strip_edges()
		var target: String = str(raw_item.get("target", "")).strip_edges()
		var spoken: String = str(raw_item.get("spoken", "")).strip_edges()
		var question: String = str(raw_item.get("question", "")).strip_edges()
		var answer: String = ""
		match kind:
			"listen_choice":
				answer = spoken
			"find_sentence":
				answer = target
			_:
				answer = str(raw_item.get("answer", "")).strip_edges()
		if answer.is_empty() or not _choices_contain(choices, answer):
			push_error("[LibuacanWordQuest] item %d (%s) answer '%s' is not among its choices." % [number, kind, answer])
			continue
		if kind == "find_sentence" and _target_token_index(sentence, target) < 0:
			push_error("[LibuacanWordQuest] find item %d target '%s' does not occur in its sentence." % [number, target])
			continue
		if kind == "fill_blank" and _blank_token_index(sentence) < 0:
			push_error("[LibuacanWordQuest] fill item %d has no ___ blank in its sentence." % number)
			continue
		var section: String = "story_question"
		match kind:
			"listen_choice":
				section = "tap_the_word"
			"find_sentence":
				section = "find_the_word"
			"fill_blank":
				section = "complete_sentence"
		out.append({
			"kind": kind,
			"section": section,
			"category": category,
			"number": number,
			"spoken": spoken,
			"sentence": sentence,
			"target": target,
			"question": question,
			"choices": choices,
			"answer": answer,
			"events": [],
			"order": [],
		})
		counts[kind] = int(counts[kind]) + 1
	if out.size() != TOTAL_ITEMS or int(counts["listen_choice"]) != 5 or int(counts["find_sentence"]) != 5 or int(counts["fill_blank"]) != 5 or int(counts["question"]) != 4 or int(counts["sequence_events"]) != 1:
		push_error("[LibuacanWordQuest] Libuacan PLAY expected 20 items (5 listen, 5 find, 5 fill, 4 question, 1 sequence), got %d (%s)." % [out.size(), str(counts)])
	return out



## Practice/main narration identity: the same item re-presented in review
## practice must auto-speak once under its own key.
func _spoken_key_for(index: int) -> String:
	return "%s:%d" % ["review" if in_practice else "main", index]


func _category_for_number(number: int) -> String:
	return "word" if number <= 15 else "comprehension"


func _choices_contain(choices: Array, answer: String) -> bool:
	for choice: Variant in choices:
		if _norm(str(choice)) == _norm(answer):
			return true
	return false


func _norm(word: String) -> String:
	return word.strip_edges().to_lower()


func _current_item() -> Dictionary:
	if in_practice:
		if practice_index >= 0 and practice_index < items.size():
			return items[practice_index]
		return {}
	if items.is_empty() or item_index < 0 or item_index >= items.size():
		return {}
	return items[item_index]


func _answer_word() -> String:
	return str(_current_item().get("answer", ""))


func _is_find(item: Dictionary) -> bool:
	return str(item.get("kind", "")) == "find_sentence"


func _is_question(item: Dictionary) -> bool:
	return str(item.get("kind", "")) == "question"


func _is_listen(item: Dictionary) -> bool:
	return str(item.get("kind", "")) == "listen_choice"


func _is_fill(item: Dictionary) -> bool:
	return str(item.get("kind", "")) == "fill_blank"


func _is_sequence(item: Dictionary) -> bool:
	return str(item.get("kind", "")) == "sequence_events"


## Token index carrying the blank: the find target token, or the ___ token in
## a fill sentence (JSON stores the blank inline there).
func _blank_token_index(sentence: String) -> int:
	var pieces: PackedStringArray = sentence.split(" ", false)
	for index: int in pieces.size():
		if pieces[index].contains("___"):
			return index
	return -1


## The token index the blank/highlight belongs to for the current item kind.
func _item_blank_index(item: Dictionary) -> int:
	if _is_fill(item):
		return _blank_token_index(str(item.get("sentence", "")))
	return _target_token_index(str(item.get("sentence", "")), str(item.get("target", "")))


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
	if _is_fill(item):
		return sentence.replace("___", BLANK)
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


## The fully completed response for narration/feedback: find items insert the
## answer at the target token (capitalised at sentence start), fill items
## replace the stored ___ with the JSON answer (case preserved), listen items
## return the spoken word, questions return the answer text, and the sequence
## item returns its event texts joined in correct order.
func _completed_sentence_for(item: Dictionary) -> String:
	var kind: String = str(item.get("kind", ""))
	if kind == "listen_choice":
		return str(item.get("spoken", ""))
	if kind == "sequence_events":
		var by_id: Dictionary = {}
		for entry: Variant in item.get("events", []) as Array:
			var ev: Dictionary = entry as Dictionary
			by_id[str(ev.get("id", ""))] = str(ev.get("text", ""))
		var texts: Array[String] = []
		for id: Variant in item.get("order", []) as Array:
			texts.append(str(by_id.get(str(id), "")))
		return " ".join(texts)
	if _is_fill(item):
		return str(item.get("sentence", "")).replace("___", str(item.get("answer", "")))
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
	return text if not text.is_empty() else STORY_TEXT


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
		if child == _presentation or child == _story_renderer:
			continue
		remove_child(child)
		child.queue_free()
	_progress_label = null
	_progress_seeds = null
	_score_label = null
	_drop_count_label = null
	_drop_plaque = null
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
	elif in_practice:
		column.add_child(_build_playing())
	elif completed and show_mistakes:
		column.add_child(_build_review_mistakes())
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

	if not _portrait() and _layout_size().x >= 1024.0:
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

	var drop_plaque: PanelContainer = PanelContainer.new()
	drop_plaque.name = "DropPlaque"
	drop_plaque.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	drop_plaque.tooltip_text = "Water drops collected"
	drop_plaque.add_theme_stylebox_override("panel", _plaque_box(
		Color(1.0, 0.97, 0.86), Color(0.82, 0.56, 0.12), 14))
	var drop_row: HBoxContainer = HBoxContainer.new()
	drop_row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	drop_plaque.add_child(drop_row)
	var drop_icon: DropIcon = DropIcon.new()
	drop_icon.name = "DropIcon"
	drop_icon.custom_minimum_size = Vector2(UIKit.px(32.0), UIKit.px(32.0))
	drop_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	drop_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drop_row.add_child(drop_icon)
	_drop_count_label = UIKit.display_label("%d / %d" % [drops, maxi(items.size(), 1)], 19, WQColors.WOOD_DARK)
	_drop_count_label.name = "DropCountLabel"
	_drop_count_label.custom_minimum_size = Vector2(UIKit.px(64.0), 0.0)
	_drop_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_drop_count_label.add_theme_font_size_override("font_size", _fs(19, 15, 16))
	_drop_count_label.add_theme_constant_override("outline_size", 0)
	drop_row.add_child(_drop_count_label)
	row.add_child(drop_plaque)
	_drop_plaque = drop_plaque
	return board


func _answered_count() -> int:
	if completed:
		return maxi(items.size(), 1)
	if not started:
		return 0
	return clampi(item_index + (1 if answered else 0), 0, maxi(items.size(), 1))


func _progress_text() -> String:
	if in_practice:
		return "PRACTICE"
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
	if _drop_count_label != null and is_instance_valid(_drop_count_label):
		_drop_count_label.text = "%d / %d" % [drops, maxi(items.size(), 1)]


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

	# The short PLAY story beside the 3D purse object (landscape only, so the
	# text always keeps the room it needs).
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

	var story_row: HBoxContainer = HBoxContainer.new()
	story_row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	story_panel.add_child(story_row)

	var story_column: VBoxContainer = VBoxContainer.new()
	story_column.name = "StoryTextColumn"
	story_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	story_column.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	story_row.add_child(story_column)

	var story_title: Label = UIKit.display_label(_passage_title(), 28, Color(0.08, 0.42, 0.40))
	story_title.name = "StoryTitleLabel"
	story_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	story_title.add_theme_font_size_override("font_size", _fs(28, 21, 23))
	story_title.add_theme_constant_override("outline_size", 0)
	story_column.add_child(story_title)

	var passage: Label = UIKit.body_medium_label(_passage_text(), 20, true, true)
	passage.name = "PassageText"
	passage.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	passage.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	passage.add_theme_font_size_override("font_size", _fs(20, 16, 18))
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

	if not _compact() and not _portrait():
		story_row.add_child(_build_purse_picture())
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
	rows.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	right_column.add_child(rows)
	for index: int in INSTRUCTIONS.size():
		var colour: Color = INSTRUCTION_COLORS[index % INSTRUCTION_COLORS.size()]
		rows.add_child(_instruction_row(index + 1, INSTRUCTIONS[index], colour, 17))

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

	var challenge_drop: DropIcon = DropIcon.new()
	challenge_drop.name = "ChallengeDropIcon"
	challenge_drop.custom_minimum_size = Vector2(UIKit.px(28.0), UIKit.px(28.0))
	challenge_drop.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	challenge_drop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	challenge_row.add_child(challenge_drop)

	var challenge_heading: Label = UIKit.display_label("Challenge:", 18, WQColors.WOOD_DARK)
	challenge_heading.name = "ChallengeLabel"
	challenge_heading.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	challenge_heading.add_theme_font_size_override("font_size", _fs(18, 15, 16))
	challenge_heading.add_theme_constant_override("outline_size", 0)
	challenge_row.add_child(challenge_heading)

	var challenge_text: Label = UIKit.body_medium_label(
		"Earn %d or more correct answers to complete the Cold Spring Word Quest!" % pass_threshold, 19, true, true)
	challenge_text.name = "ChallengeText"
	challenge_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	challenge_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	challenge_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	challenge_text.add_theme_font_size_override("font_size", _fs(19, 15, 17))
	challenge_text.add_theme_color_override("font_color", WQColors.INK)
	challenge_text.add_theme_constant_override("outline_size", 0)
	challenge_row.add_child(challenge_text)
	column.add_child(challenge_panel)

	var start: Button = _pill_button("START CHALLENGE", true, Vector2(360.0, 88.0))
	start.name = "StartButton"
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start.add_theme_font_size_override("font_size", _fs(24, 18, 20))
	start.tooltip_text = "Start the Libuacan Word Quest"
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


## Places a packed model on the stage normalised by its largest horizontal/
## vertical extent, grounded at ground_y, and returns its framing dict.
func _story_scene_model(root: Node3D, packed: PackedScene, fit_size: float, centre_y: float, dir: Vector3, flatten_metallic: bool) -> Dictionary:
	if packed == null:
		return {}
	var inst: Node3D = packed.instantiate() as Node3D
	if inst == null:
		return {}
	var aabb: AABB = ModelLibrary.bounds_of(packed)
	var longest: float = maxf(aabb.size.x, aabb.size.y)
	if longest < 0.001:
		return {}
	var scale_value: float = fit_size / longest
	inst.scale = Vector3.ONE * scale_value
	inst.position = Vector3(-aabb.get_center().x * scale_value, centre_y - aabb.position.y * scale_value, -aabb.get_center().z * scale_value)
	root.add_child(inst)
	if flatten_metallic:
		_flatten_materials(inst)
	var size_v: Vector3 = aabb.size * scale_value
	return {"centre": Vector3(0.0, centre_y + size_v.y * 0.5, 0.0), "size": size_v, "dir": dir}


## Recolours surfaces by their imported material name (instance overrides only;
## imported materials are never mutated).
func _recolour_surfaces(node: Node, mapping: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			for s: int in mi.mesh.get_surface_count():
				var mat: Material = mi.mesh.surface_get_material(s)
				var mat_name: String = str(mat.get("resource_name")) if mat != null else ""
				if mapping.has(mat_name):
					var painted: StandardMaterial3D = StandardMaterial3D.new()
					painted.albedo_color = mapping[mat_name] as Color
					painted.roughness = 0.8
					painted.metallic = 0.0
					mi.set_surface_override_material(s, painted)
	for child: Node in node.get_children():
		_recolour_surfaces(child, mapping)


## Clones surface materials with metallic removed (Quaternius books darkened
## badly under GL Compatibility at metallic 0.4 without environment reflections).
func _flatten_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			for s: int in mi.mesh.get_surface_count():
				var mat: Material = mi.mesh.surface_get_material(s)
				if mat is StandardMaterial3D:
					var dup: StandardMaterial3D = (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.metallic = 0.0
					dup.roughness = 0.9
					mi.set_surface_override_material(s, dup)
	for child: Node in node.get_children():
		_flatten_materials(child)


## The pink story purse: Quaternius Bag (CC0) recoloured to storybook pink with
## a code-built torus handle, normalised to fill the card frame. Lost variant
## tilts it askew on a sandy patch with pebbles -- alone, not held.
func _story_scene_purse(root: Node3D, lost: bool) -> Dictionary:
	var holder: Node3D = Node3D.new()
	holder.name = "StoryPurse"
	root.add_child(holder)
	var inst: Node3D = PURSE_BAG_MODEL.instantiate() as Node3D
	if inst == null:
		return {}
	var aabb: AABB = ModelLibrary.bounds_of(PURSE_BAG_MODEL)
	var scale_value: float = 0.30 / maxf(aabb.size.y, 0.001)
	inst.scale = Vector3.ONE * scale_value
	inst.position = Vector3(-aabb.get_center().x * scale_value, -aabb.position.y * scale_value, -aabb.get_center().z * scale_value)
	holder.add_child(inst)
	_recolour_surfaces(inst, {
		"Brown": Color(0.94, 0.45, 0.62),
		"DarkBrown": Color(0.72, 0.25, 0.42),
	})
	var handle: MeshInstance3D = MeshInstance3D.new()
	handle.name = "PurseHandle"
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.105
	torus.outer_radius = 0.14
	torus.rings = 20
	torus.ring_segments = 10
	handle.mesh = torus
	handle.material_override = WorldBuildingKit.flat_material(Color(0.94, 0.45, 0.62))
	handle.position = Vector3(0.0, 0.30, 0.0)
	handle.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	handle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(handle)
	if lost:
		holder.rotation.z = -0.30
		holder.position = Vector3(0.0, 0.045, 0.0)
		var sand: MeshInstance3D = MeshInstance3D.new()
		sand.name = "LostPurseSand"
		var sand_mesh: CylinderMesh = CylinderMesh.new()
		sand_mesh.top_radius = 0.30
		sand_mesh.bottom_radius = 0.34
		sand_mesh.height = 0.025
		sand_mesh.radial_segments = 24
		sand.mesh = sand_mesh
		sand.material_override = WorldBuildingKit.flat_material(Color(0.82, 0.74, 0.54))
		sand.position = Vector3(0.05, 0.012, 0.02)
		sand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(sand)
		_purse_sphere(root, "LostPursePebble1", Vector3(-0.24, 0.03, 0.14), 0.045, WorldBuildingKit.flat_material(Color(0.62, 0.60, 0.55)))
		_purse_sphere(root, "LostPursePebble2", Vector3(0.28, 0.025, -0.10), 0.035, WorldBuildingKit.flat_material(Color(0.55, 0.55, 0.52)))
	return {"centre": Vector3(0.0, 0.24, 0.0), "size": Vector3(0.55, 0.50, 0.35), "dir": Vector3(0.30, 0.22, 1.0)}


## Dry spring basin: sandy cracked disc inside a ring of production-model rocks,
## deliberately waterless (contrast with the turquoise spring in the backdrop).
func _story_scene_spring_dry(root: Node3D) -> Dictionary:
	var sand_mat: Material = WorldBuildingKit.flat_material(Color(0.82, 0.74, 0.54))
	var dry_mat: Material = WorldBuildingKit.flat_material(Color(0.72, 0.64, 0.50))
	_story_disc(root, "DrySand", 0.46, 0.05, sand_mat, Vector3(0.0, 0.025, 0.0))
	_story_disc(root, "DryBed", 0.33, 0.062, dry_mat, Vector3(0.0, 0.031, 0.0))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20261210
	for i: int in 10:
		var angle: float = float(i) * TAU / 10.0 + rng.randf_range(-0.10, 0.10)
		var rock: Node3D = ModelLibrary.nature("rock_medium_2").instantiate() as Node3D
		if rock == null:
			continue
		rock.name = "DryRock%d" % i
		var dist: float = rng.randf_range(0.40, 0.46)
		rock.position = Vector3(cos(angle) * dist, 0.02, sin(angle) * dist)
		rock.rotation.y = rng.randf_range(0.0, TAU)
		var rs: float = rng.randf_range(0.10, 0.16)
		rock.scale = Vector3(rs, rs * 0.75, rs)
		root.add_child(rock)
	for i: int in 3:
		var pebble: Node3D = ModelLibrary.nature("pebble_round_1").instantiate() as Node3D
		if pebble == null:
			continue
		pebble.name = "DryPebble%d" % i
		pebble.position = Vector3(rng.randf_range(-0.25, 0.25), 0.055, rng.randf_range(-0.18, 0.18))
		pebble.scale = Vector3.ONE * rng.randf_range(0.5, 0.9)
		root.add_child(pebble)
	var crack_mat: Material = WorldBuildingKit.flat_material(Color(0.45, 0.32, 0.18))
	for i: int in 5:
		var crack: MeshInstance3D = MeshInstance3D.new()
		crack.name = "DryCrack%d" % i
		var cm: BoxMesh = BoxMesh.new()
		cm.size = Vector3(rng.randf_range(0.14, 0.24), 0.006, 0.02)
		crack.mesh = cm
		crack.material_override = crack_mat
		crack.position = Vector3(rng.randf_range(-0.18, 0.18), 0.065, rng.randf_range(-0.14, 0.14))
		crack.rotation.y = rng.randf_range(0.0, PI)
		crack.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(crack)
	return {"centre": Vector3(0.0, 0.05, 0.0), "size": Vector3(0.95, 0.22, 0.95), "dir": Vector3(0.35, 0.80, 1.0)}


func _story_disc(parent: Node3D, node_name: String, radius: float, height: float, material: Material, pos: Vector3) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius * 1.04
	mesh.height = height
	mesh.radial_segments = 36
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


## Two cottages with planked, X-braced doors: the "closed" state is drawn on the
## doors themselves, big enough to read at card size.
func _story_scene_cottages(root: Node3D) -> Dictionary:
	_story_disc(root, "CottageGround", 0.58, 0.03, WorldBuildingKit.flat_material(Color(0.45, 0.64, 0.33)), Vector3(0.0, 0.015, 0.0))
	var specs: Array = [
		{"x": -0.26, "z": 0.06, "h": 0.40, "yaw": 0.35},
		{"x": 0.28, "z": -0.10, "h": 0.30, "yaw": -0.30},
	]
	var plank_mat: Material = WorldBuildingKit.flat_material(Color(0.55, 0.38, 0.20))
	var ci: int = 0
	for spec: Variant in specs:
		var holder: Node3D = Node3D.new()
		holder.name = "StoryCottage%d" % ci
		holder.position = Vector3(float((spec as Dictionary)["x"]), 0.0, float((spec as Dictionary)["z"]))
		holder.rotation.y = float((spec as Dictionary)["yaw"])
		root.add_child(holder)
		var inst: Node3D = COTTAGE_MODEL.instantiate() as Node3D
		if inst == null:
			return {}
		var aabb: AABB = ModelLibrary.bounds_of(COTTAGE_MODEL)
		var scale_value: float = float((spec as Dictionary)["h"]) / maxf(aabb.size.y, 0.001)
		inst.scale = Vector3.ONE * scale_value
		inst.position = Vector3(-aabb.get_center().x * scale_value, -aabb.position.y * scale_value, -aabb.get_center().z * scale_value)
		holder.add_child(inst)
		var front_z: float = aabb.size.z * 0.5 * scale_value
		var door_y: float = aabb.size.y * 0.32 * scale_value
		_story_plank(holder, "CottagePlankH%d" % ci, Vector3(0.0, door_y, front_z + 0.012), Vector3(aabb.size.x * 0.55 * scale_value, 0.035, 0.015), 0.0, plank_mat)
		_story_plank(holder, "CottagePlankX1_%d" % ci, Vector3(0.0, door_y, front_z + 0.02), Vector3(aabb.size.x * 0.5 * scale_value, 0.03, 0.015), 0.65, plank_mat)
		_story_plank(holder, "CottagePlankX2_%d" % ci, Vector3(0.0, door_y, front_z + 0.028), Vector3(aabb.size.x * 0.5 * scale_value, 0.03, 0.015), -0.65, plank_mat)
		ci += 1
	return {"centre": Vector3(0.0, 0.20, 0.0), "size": Vector3(1.15, 0.45, 0.60), "dir": Vector3(0.30, 0.30, 1.0)}


func _story_plank(parent: Node3D, node_name: String, pos: Vector3, box_size: Vector3, rot_z: float, material: Material) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = box_size
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.rotation.z = rot_z
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


## One posed adult figure per role from the Quaternius CC0 rigged family (shared
## 62-bone skeleton): caretaker = Worker + key ring at the wrist; shopkeeper =
## Casual + apron panel and counter with goods; farmer = Farmer + hoe in hand
## and a vegetable basket at the feet. Static snapshot: Idle pose, no animation
## loop in the capture.
func _story_scene_person(root: Node3D, kind: String) -> Dictionary:
	var packed: PackedScene = CASUAL_MODEL
	if kind == "farmer":
		packed = FARMER_MODEL
	elif kind == "caretaker":
		packed = WORKER_MODEL
	var inst: Node3D = packed.instantiate() as Node3D
	if inst == null:
		return {}
	inst.name = "StoryPerson"
	root.add_child(inst)
	var shadow_disc: MeshInstance3D = MeshInstance3D.new()
	shadow_disc.name = "PersonContactShadow"
	var disc_mesh: CylinderMesh = CylinderMesh.new()
	disc_mesh.top_radius = 0.34
	disc_mesh.bottom_radius = 0.34
	disc_mesh.height = 0.012
	disc_mesh.radial_segments = 24
	shadow_disc.mesh = disc_mesh
	var shadow_mat: StandardMaterial3D = StandardMaterial3D.new()
	shadow_mat.albedo_color = Color(0.12, 0.07, 0.03, 0.22)
	shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow_disc.material_override = shadow_mat
	shadow_disc.position = Vector3(0.0, 0.006, 0.0)
	shadow_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(shadow_disc)
	_play_idle_on(inst)
	var skeleton: Skeleton3D = _find_child_of_type(inst, "Skeleton3D") as Skeleton3D
	if kind == "caretaker":
		var ring: MeshInstance3D = MeshInstance3D.new()
		ring.name = "KeyRing"
		var torus: TorusMesh = TorusMesh.new()
		torus.inner_radius = 0.055
		torus.outer_radius = 0.082
		torus.rings = 20
		torus.ring_segments = 10
		ring.mesh = torus
		ring.material_override = WorldBuildingKit.flat_material(Color(0.95, 0.75, 0.25))
		ring.position = Vector3(0.36, 0.96, 0.22)
		ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ring)
		var key_inst: Node3D = KEY_MODEL.instantiate() as Node3D
		if key_inst != null:
			key_inst.name = "CaretakerKey"
			var kaabb: AABB = ModelLibrary.bounds_of(KEY_MODEL)
			var ks: float = 0.30 / maxf(kaabb.size.z, 0.001)
			key_inst.scale = Vector3.ONE * ks
			key_inst.position = Vector3(0.36, 0.80, 0.22) - kaabb.get_center() * ks
			key_inst.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			root.add_child(key_inst)
	elif kind == "shopkeeper":
		var counter: MeshInstance3D = MeshInstance3D.new()
		counter.name = "ShopCounter"
		var cmesh: BoxMesh = BoxMesh.new()
		cmesh.size = Vector3(0.62, 0.40, 0.30)
		counter.mesh = cmesh
		counter.material_override = WorldBuildingKit.flat_material(Color(0.55, 0.38, 0.20))
		counter.position = Vector3(0.05, 0.20, 0.42)
		counter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(counter)
		var top: MeshInstance3D = MeshInstance3D.new()
		top.name = "ShopCounterTop"
		var tmesh: BoxMesh = BoxMesh.new()
		tmesh.size = Vector3(0.68, 0.045, 0.36)
		top.mesh = tmesh
		top.material_override = WorldBuildingKit.flat_material(Color(0.97, 0.92, 0.82))
		top.position = Vector3(0.05, 0.42, 0.42)
		top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(top)
		var goods_colours: Array[Color] = [Color(0.92, 0.38, 0.22), Color(0.30, 0.68, 0.36), Color(0.95, 0.75, 0.25)]
		for gi: int in 3:
			_purse_sphere(root, "ShopGood%d" % gi, Vector3(-0.16 + float(gi) * 0.20, 0.50, 0.42), 0.055, WorldBuildingKit.flat_material(goods_colours[gi]))
		var apron: MeshInstance3D = MeshInstance3D.new()
		apron.name = "ApronPanel"
		var amesh: BoxMesh = BoxMesh.new()
		amesh.size = Vector3(0.36, 0.48, 0.02)
		apron.mesh = amesh
		apron.material_override = WorldBuildingKit.flat_material(Color(0.97, 0.92, 0.82))
		apron.position = Vector3(0.0, 1.02, 0.20)
		apron.rotation_degrees = Vector3(-10.0, 0.0, 0.0)
		apron.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(apron)
	elif kind == "farmer":
		var hoe_holder: Node3D = Node3D.new()
		hoe_holder.name = "FarmerHoeHolder"
		hoe_holder.position = Vector3(0.42, 0.52, 0.20)
		hoe_holder.rotation_degrees = Vector3(0.0, -14.0, -50.0)
		root.add_child(hoe_holder)
		var hoe: Node3D = HOE_MODEL.instantiate() as Node3D
		if hoe != null:
			hoe.name = "Hoe"
			var haabb: AABB = ModelLibrary.bounds_of(HOE_MODEL)
			var hs: float = 0.80 / maxf(haabb.size.x, 0.001)
			hoe.scale = Vector3.ONE * hs
			hoe.position = -haabb.get_center() * hs
			hoe_holder.add_child(hoe)
		var basket: MeshInstance3D = MeshInstance3D.new()
		basket.name = "FarmerBasket"
		var bmesh: CylinderMesh = CylinderMesh.new()
		bmesh.top_radius = 0.17
		bmesh.bottom_radius = 0.12
		bmesh.height = 0.18
		bmesh.radial_segments = 14
		basket.mesh = bmesh
		basket.material_override = WorldBuildingKit.flat_material(Color(0.76, 0.51, 0.24))
		basket.position = Vector3(0.42, 0.09, 0.22)
		basket.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(basket)
		_purse_sphere(root, "BasketVeg1", Vector3(0.36, 0.20, 0.20), 0.055, WorldBuildingKit.flat_material(Color(0.30, 0.68, 0.36)))
		_purse_sphere(root, "BasketVeg2", Vector3(0.48, 0.21, 0.26), 0.05, WorldBuildingKit.flat_material(Color(0.94, 0.45, 0.30)))
		_purse_sphere(root, "BasketVeg3", Vector3(0.42, 0.23, 0.16), 0.045, WorldBuildingKit.flat_material(Color(0.95, 0.75, 0.25)))
	return {"centre": Vector3(0.0, 0.92, 0.0), "size": Vector3(1.05, 1.72, 0.60), "dir": Vector3(0.30, 0.18, 1.0), "margin": 1.0}


func _find_child_of_type(node: Node, type_name: String) -> Node:
	if node.is_class(type_name):
		return node
	for child: Node in node.get_children():
		var found: Node = _find_child_of_type(child, type_name)
		if found != null:
			return found
	return null


## Attaches a prop builder to a named bone (no-op with a warning when the bone
## is absent, so a rig rename degrades to the unadorned figure, never a crash).
func _attach_to_bone(skeleton: Skeleton3D, bone_name: String, att_name: String, build: Callable) -> void:
	var bone_idx: int = skeleton.find_bone(bone_name)
	if bone_idx < 0:
		push_warning("[LibuacanWordQuest] bone '%s' not found for %s; prop skipped." % [bone_name, att_name])
		return
	var att: BoneAttachment3D = BoneAttachment3D.new()
	att.name = att_name
	att.bone_name = bone_name
	skeleton.add_child(att)
	build.call(att)


## Keeping: one person holding the pink purse close in front of the chest.
func _story_scene_keeping(root: Node3D) -> Dictionary:
	if _story_place_person(root, CASUAL_MODEL, Vector3.ZERO, 0.0) == null:
		return {}
	var purse_holder: Node3D = Node3D.new()
	purse_holder.name = "KeptPurse"
	purse_holder.position = Vector3(0.0, 0.92, 0.34)
	purse_holder.rotation_degrees = Vector3(-12.0, 0.0, 0.0)
	root.add_child(purse_holder)
	_build_story_purse_into(purse_holder, 0.24)
	return {"centre": Vector3(0.0, 0.98, 0.05), "size": Vector3(1.15, 1.95, 0.75), "dir": Vector3(0.30, 0.18, 1.0)}


## Returning: two people facing each other with the purse handed over between
## them at chest height.
func _story_scene_returning(root: Node3D) -> Dictionary:
	var giver: Node3D = _story_place_person(root, CASUAL_MODEL, Vector3(-0.48, 0.0, 0.0), 1.35)
	var receiver: Node3D = _story_place_person(root, WORKER_MODEL, Vector3(0.48, 0.0, 0.0), -1.35)
	if giver == null or receiver == null:
		return {}
	var purse_holder: Node3D = Node3D.new()
	purse_holder.name = "ReturnedPurse"
	purse_holder.position = Vector3(0.0, 1.02, 0.16)
	root.add_child(purse_holder)
	_build_story_purse_into(purse_holder, 0.24)
	return {"centre": Vector3(0.0, 0.98, 0.05), "size": Vector3(1.85, 1.95, 0.75), "dir": Vector3(0.22, 0.16, 1.0)}


## Hiding: a person beside a crate with the purse half-sunk inside it, handle
## peeking over the rim -- visibly concealed, not stored.
func _story_scene_hiding(root: Node3D) -> Dictionary:
	var person: Node3D = _story_place_person(root, CASUAL_MODEL, Vector3(0.42, 0.0, -0.10), -0.45)
	if person == null:
		return {}
	var crate_mat: Material = WorldBuildingKit.flat_material(Color(0.76, 0.51, 0.24))
	var dark_mat: Material = WorldBuildingKit.flat_material(Color(0.58, 0.38, 0.18))
	_purse_box(root, "HideCrate", Vector3(-0.28, 0.17, 0.18), Vector3(0.56, 0.34, 0.40), crate_mat)
	_purse_box(root, "HideCrateRim", Vector3(-0.28, 0.36, 0.18), Vector3(0.60, 0.05, 0.44), dark_mat)
	_purse_box(root, "HideCrateSlat1", Vector3(-0.28, 0.20, 0.39), Vector3(0.56, 0.045, 0.02), dark_mat)
	_purse_box(root, "HideCrateSlat2", Vector3(-0.28, 0.30, 0.39), Vector3(0.56, 0.045, 0.02), dark_mat)
	var purse_holder: Node3D = Node3D.new()
	purse_holder.name = "HiddenPurse"
	purse_holder.position = Vector3(-0.28, 0.30, 0.18)
	purse_holder.rotation_degrees = Vector3(0.0, 0.0, 22.0)
	root.add_child(purse_holder)
	_build_story_purse_into(purse_holder, 0.24)
	return {"centre": Vector3(0.0, 0.85, 0.05), "size": Vector3(1.45, 1.85, 0.80), "dir": Vector3(0.30, 0.20, 1.0)}


## Plays the rig's Idle clip (seeking to a settled pose) for snapshot posing.
## Name variants are probed with has_animation so library naming differences
## across the three packs cannot break the capture.
func _play_idle_on(inst: Node3D) -> void:
	var player: AnimationPlayer = _find_child_of_type(inst, "AnimationPlayer") as AnimationPlayer
	if player == null:
		return
	for lib_name: String in player.get_animation_library_list():
		var lib: AnimationLibrary = player.get_animation_library(lib_name)
		for anim_name: String in lib.get_animation_list():
			var short_name: String = anim_name.split("|")[-1]
			if short_name != "Idle":
				continue
			for candidate: String in [anim_name, lib_name + "/" + short_name, lib_name + "|" + short_name]:
				if player.has_animation(candidate):
					player.play(candidate)
					player.seek(0.7, true)
					return


## Places one posed person (Idle seek) in the stage; returns its root or null.
func _story_place_person(root: Node3D, packed: PackedScene, pos: Vector3, yaw: float) -> Node3D:
	var inst: Node3D = packed.instantiate() as Node3D
	if inst == null:
		return null
	inst.position = pos
	inst.rotation.y = yaw
	root.add_child(inst)
	_play_idle_on(inst)
	return inst


## Builds the recoloured pink Bag + torus handle into a holder at story scale
## (shared by purse/lost/keeping/returning/hiding scenes).
func _build_story_purse_into(holder: Node3D, target_body_h: float) -> void:
	var inst: Node3D = PURSE_BAG_MODEL.instantiate() as Node3D
	if inst == null:
		return
	inst.name = "StoryPurseBag"
	var aabb: AABB = ModelLibrary.bounds_of(PURSE_BAG_MODEL)
	var scale_value: float = target_body_h / maxf(aabb.size.y, 0.001)
	inst.scale = Vector3.ONE * scale_value
	inst.position = Vector3(-aabb.get_center().x * scale_value, -aabb.position.y * scale_value, -aabb.get_center().z * scale_value)
	holder.add_child(inst)
	_recolour_surfaces(inst, {
		"Brown": Color(0.94, 0.45, 0.62),
		"DarkBrown": Color(0.72, 0.25, 0.42),
	})
	var handle: MeshInstance3D = MeshInstance3D.new()
	handle.name = "StoryPurseHandle"
	var torus: TorusMesh = TorusMesh.new()
	var hr: float = target_body_h * 0.47
	torus.inner_radius = hr - 0.018
	torus.outer_radius = hr + 0.018
	torus.rings = 20
	torus.ring_segments = 10
	handle.mesh = torus
	handle.material_override = WorldBuildingKit.flat_material(Color(0.94, 0.45, 0.62))
	handle.position = Vector3(0.0, target_body_h, 0.0)
	handle.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	handle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(handle)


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
	if _is_sequence(_current_item()):
		column.add_child(_build_sequence_slots_panel())
		column.add_child(_build_event_cards_row())
	else:
		column.add_child(_build_sentence_panel())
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
			_shake_node(_choice_buttons[index])
			return


## The yellow instruction sign for the current item kind.
func _prompt_text_for(item: Dictionary) -> String:
	var kind: String = str(item.get("kind", ""))
	if kind == "listen_choice":
		return "Tap the word: %s" % str(item.get("spoken", ""))
	if kind == "find_sentence":
		return "Find the word %s in the sentence:" % str(item.get("target", ""))
	if kind == "fill_blank":
		return "Complete the sentence:"
	if kind == "sequence_events":
		return "Put the story events in order: first, next, last."
	return "Read the question and tap the correct answer."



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


## The cream card, by item kind: listen items show the big target word, find
## items show the full sentence with the requested word highlighted, fill items
## show the sentence with a continuous underline blank, questions show the
## question. The procedural 3D purse sits beside find/fill sentences (landscape
## non-compact only) as the story object.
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
	var kind: String = str(item.get("kind", ""))
	if kind == "listen_choice":
		var big_word: Label = UIKit.display_label(str(item.get("spoken", "")), 54, WQColors.WOOD_DARK)
		big_word.name = "BigWordLabel"
		big_word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		big_word.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		big_word.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		big_word.size_flags_vertical = Control.SIZE_EXPAND_FILL
		big_word.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		big_word.add_theme_font_size_override("font_size", _fs(54, 40, 44))
		big_word.add_theme_constant_override("outline_size", 0)
		big_word.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(big_word)
	elif kind == "question":
		_question_label = UIKit.display_label(str(item.get("question", "")), 27, WQColors.INK)
		_question_label.name = "QuestionLabel"
		_question_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_question_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_question_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_question_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_question_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_question_label.add_theme_font_size_override("font_size", _fs(27, 22, 24))
		_question_label.add_theme_constant_override("outline_size", 0)
		_question_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(_question_label)
	else:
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
	return panel



func _build_sequence_slots_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "SequenceSlotsPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(0.0, UIKit.px(_lv(96.0, 84.0, 88.0)))
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.95), Color(0.62, 0.40, 0.08), 16)
	box.set_border_width_all(3)
	box.content_margin_left = UIKit.px(12.0)
	box.content_margin_right = UIKit.px(12.0)
	box.content_margin_top = UIKit.px(8.0)
	box.content_margin_bottom = UIKit.px(8.0)
	panel.add_theme_stylebox_override("panel", box)

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "SequenceSlotsRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	panel.add_child(row)
	_sequence_slot_buttons.clear()
	for slot: int in 3:
		var button: Button = Button.new()
		button.name = "SequenceSlot%d" % (slot + 1)
		button.text = ""
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.clip_text = false
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size = Vector2(maxf(UIKit.px(150.0), 88.0), maxf(UIKit.px(_lv(96.0, 88.0, 96.0)), 88.0))
		_paint_choice(button, Color(0.98, 0.97, 0.92), "normal")
		button.pressed.connect(_on_slot_pressed.bind(slot))
		var margin: MarginContainer = MarginContainer.new()
		margin.name = "SequenceSlotMargin"
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UIKit.full_rect(margin)
		margin.add_theme_constant_override("margin_left", int(round(UIKit.px(10.0))))
		margin.add_theme_constant_override("margin_right", int(round(UIKit.px(10.0))))
		margin.add_theme_constant_override("margin_top", int(round(UIKit.px(6.0))))
		margin.add_theme_constant_override("margin_bottom", int(round(UIKit.px(6.0))))
		button.add_child(margin)
		var inner: HBoxContainer = HBoxContainer.new()
		inner.name = "SequenceSlotRowRow"
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
		margin.add_child(inner)
		var badge: PanelContainer = PanelContainer.new()
		badge.name = "SequenceSlotBadge%d" % (slot + 1)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var badge_side: float = maxf(UIKit.px(40.0), 40.0)
		badge.custom_minimum_size = Vector2(badge_side, badge_side)
		var badge_box: StyleBoxFlat = _flat_box(CHOICE_EDGE, CHOICE_EDGE.darkened(0.3), int(round(badge_side * 0.5)))
		badge_box.set_border_width_all(3)
		badge.add_theme_stylebox_override("panel", badge_box)
		var number_label: Label = UIKit.display_label(str(slot + 1), 20, Color(1.0, 0.99, 0.94))
		number_label.name = "SequenceSlotNumber%d" % (slot + 1)
		number_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		number_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		number_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		number_label.add_theme_font_size_override("font_size", _fs(20, 17, 18))
		number_label.add_theme_constant_override("outline_size", 0)
		badge.add_child(number_label)
		inner.add_child(badge)
		var slot_text: Label = UIKit.body_medium_label("", 19, true, true)
		slot_text.name = "SequenceSlotText%d" % (slot + 1)
		slot_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		slot_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		slot_text.add_theme_font_size_override("font_size", _fs(19, 16, 17))
		slot_text.add_theme_color_override("font_color", WQColors.INK)
		slot_text.add_theme_constant_override("outline_size", 0)
		inner.add_child(slot_text)
		row.add_child(button)
		_sequence_slot_buttons.append(button)
		if slot < 2:
			var arrow: Label = UIKit.display_label(">", 22, WQColors.WOOD_DARK)
			arrow.name = "SequenceArrow%d" % (slot + 1)
			arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
			arrow.add_theme_font_size_override("font_size", _fs(22, 17, 19))
			arrow.add_theme_constant_override("outline_size", 0)
			row.add_child(arrow)
	_refresh_sequence_visuals()
	return panel


## The three story-event cards in presentation order (ids A/B/C from the data).
## Tap a card to place it in the next free slot; tap it again to take it back.
func _build_event_cards_row() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "EventCardsRow"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))
	_event_card_buttons.clear()
	var item: Dictionary = _current_item()
	var index: int = 0
	for entry: Variant in item.get("events", []) as Array:
		var ev: Dictionary = entry as Dictionary
		var event_id: String = str(ev.get("id", ""))
		var fill: Color = CHOICE_FILLS[index % CHOICE_FILLS.size()]
		var button: Button = Button.new()
		button.name = "EventCard_%s" % event_id
		button.text = ""
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.clip_text = false
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size = Vector2(maxf(UIKit.px(150.0), 88.0), maxf(UIKit.px(_lv(104.0, 92.0, 96.0)), 88.0))
		_paint_choice(button, fill, "normal")
		button.pressed.connect(_on_event_card_pressed.bind(event_id))
		var margin: MarginContainer = MarginContainer.new()
		margin.name = "EventCardMargin"
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UIKit.full_rect(margin)
		margin.add_theme_constant_override("margin_left", int(round(UIKit.px(10.0))))
		margin.add_theme_constant_override("margin_right", int(round(UIKit.px(10.0))))
		margin.add_theme_constant_override("margin_top", int(round(UIKit.px(6.0))))
		margin.add_theme_constant_override("margin_bottom", int(round(UIKit.px(6.0))))
		button.add_child(margin)
		var inner: HBoxContainer = HBoxContainer.new()
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
		margin.add_child(inner)
		var badge: PanelContainer = PanelContainer.new()
		badge.name = "EventBadge_%s" % event_id
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var badge_side: float = maxf(UIKit.px(44.0), 44.0)
		badge.custom_minimum_size = Vector2(badge_side, badge_side)
		var badge_box: StyleBoxFlat = _flat_box(CHOICE_EDGE, CHOICE_EDGE.darkened(0.3), int(round(badge_side * 0.5)))
		badge_box.set_border_width_all(3)
		badge.add_theme_stylebox_override("panel", badge_box)
		var letter_label: Label = UIKit.display_label(event_id, 22, Color(1.0, 0.99, 0.94))
		letter_label.name = "EventLetter_%s" % event_id
		letter_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		letter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		letter_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		letter_label.add_theme_font_size_override("font_size", _fs(22, 18, 20))
		letter_label.add_theme_constant_override("outline_size", 0)
		badge.add_child(letter_label)
		inner.add_child(badge)
		var text_label: Label = UIKit.body_medium_label(str(ev.get("text", "")), 19, true, true)
		text_label.name = "EventText_%s" % event_id
		text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text_label.add_theme_font_size_override("font_size", _fs(19, 16, 17))
		text_label.add_theme_color_override("font_color", WQColors.INK)
		text_label.add_theme_constant_override("outline_size", 0)
		inner.add_child(text_label)
		row.add_child(button)
		_event_card_buttons[event_id] = button
		index += 1
	return row


func _sequence_event_text(event_id: String) -> String:
	for entry: Variant in _current_item().get("events", []) as Array:
		var ev: Dictionary = entry as Dictionary
		if str(ev.get("id", "")) == event_id:
			return str(ev.get("text", ""))
	return ""


## Repaints slots, cards, count and CHECK from _seq_placed (in place, no
## rebuild): placed = green tint, wrong-checked placements = coral until the
## next placement tap, answered = locked verdicts.
func _refresh_sequence_visuals() -> void:
	var item: Dictionary = _current_item()
	var order: Array = item.get("order", []) as Array
	var is_correct_order: bool = _seq_placed.size() == order.size()
	if is_correct_order:
		for i: int in order.size():
			if _seq_placed[i] != str(order[i]):
				is_correct_order = false
				break
	for slot: int in _sequence_slot_buttons.size():
		var button: Button = _sequence_slot_buttons[slot]
		if button == null or not is_instance_valid(button):
			continue
		var label: Label = button.find_child("SequenceSlotText%d" % (slot + 1), true, false) as Label
		var placed_id: String = _seq_placed[slot] if slot < _seq_placed.size() else ""
		if label != null:
			label.text = _sequence_event_text(placed_id) if not placed_id.is_empty() else ""
		if answered and is_correct_order:
			_paint_choice(button, Color(0.98, 0.97, 0.92), "correct")
		elif not placed_id.is_empty() and _seq_last_wrong:
			_paint_choice(button, Color(0.98, 0.97, 0.92), "wrong")
		elif not placed_id.is_empty():
			_paint_choice(button, Color(0.78, 0.93, 0.76), "normal")
		else:
			_paint_choice(button, Color(0.98, 0.97, 0.92), "normal")
		button.disabled = answered
	var index: int = 0
	for entry: Variant in item.get("events", []) as Array:
		var ev: Dictionary = entry as Dictionary
		var event_id: String = str(ev.get("id", ""))
		var card: Button = _event_card_buttons.get(event_id, null) as Button
		if card != null and is_instance_valid(card):
			var fill: Color = CHOICE_FILLS[index % CHOICE_FILLS.size()]
			if answered and is_correct_order:
				_paint_choice(card, fill, "correct")
			elif _seq_last_wrong and _seq_placed.has(event_id):
				_paint_choice(card, fill, "wrong")
			elif _seq_placed.has(event_id):
				_paint_choice(card, Color(0.78, 0.93, 0.76), "normal")
			else:
				_paint_choice(card, fill, "normal")
			card.disabled = answered
		index += 1
	if _seq_count_label != null and is_instance_valid(_seq_count_label):
		_seq_count_label.text = "Placed: %d of 3" % _seq_placed.size()
	if _check_button != null and is_instance_valid(_check_button):
		_check_button.disabled = answered or _seq_placed.size() != 3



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
	if not _portrait():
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
		if _is_listen(item) or _is_find(item) or _is_fill(item):
			row.add_child(_build_choice_button(word, fill))
		else:
			row.add_child(_build_illustrated_choice_button(word, letters[index % letters.size()], fill))
		_choice_words.append(word)
		_choice_fills.append(fill)
	if answered:
		_apply_locked_choices()
	else:
		_apply_spent_choices()
	if str(item.get("kind", "")) == "question":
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


## One illustrated answer card for a comprehension question (items 16-19): a
## dark letter badge generated here exactly once, a storybook picture, and the
## stored answer text verbatim beside it. Landscape cards stack picture over
## label; portrait cards lay the picture beside the label instead.
func _build_illustrated_choice_button(word: String, letter: String, fill: Color) -> Button:
	var kind: String = str(CHOICE_PICTURES.get(_norm(word), "purse"))
	var button: Button = Button.new()
	button.name = "Choice%s" % letter
	button.text = ""
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.clip_text = false
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(
		maxf(UIKit.px(150.0), 88.0), maxf(UIKit.px(_lv(172.0, 148.0, 160.0)), 88.0))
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

	var badge: PanelContainer = _build_choice_badge(letter)
	var answer_label: Label = UIKit.body_medium_label(word, 21, true, true)
	answer_label.name = "ChoiceText_%s" % letter
	answer_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	answer_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	answer_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	answer_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	answer_label.add_theme_font_size_override("font_size", _fs(21, 17, 19))
	answer_label.add_theme_color_override("font_color", WQColors.INK)
	answer_label.add_theme_constant_override("outline_size", 0)

	if _portrait():
		var row: HBoxContainer = HBoxContainer.new()
		row.name = "ChoiceRow"
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
		margin.add_child(row)
		row.add_child(_build_choice_picture_frame(kind, letter, Vector2(UIKit.px(120.0), UIKit.px(72.0))))
		var label_row: HBoxContainer = HBoxContainer.new()
		label_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label_row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
		label_row.add_child(badge)
		label_row.add_child(answer_label)
		row.add_child(label_row)
	else:
		var column: VBoxContainer = VBoxContainer.new()
		column.name = "ChoiceColumn"
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.alignment = BoxContainer.ALIGNMENT_CENTER
		column.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
		margin.add_child(column)
		column.add_child(_build_choice_picture_frame(kind, letter, Vector2(0.0, UIKit.px(_lv(96.0, 72.0, 64.0)))))
		var label_row: HBoxContainer = HBoxContainer.new()
		label_row.name = "ChoiceLabelRow"
		label_row.alignment = BoxContainer.ALIGNMENT_CENTER
		label_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label_row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
		label_row.add_child(badge)
		label_row.add_child(answer_label)
		column.add_child(label_row)

	PressFeedback.attach(button, 16, false)
	_choice_buttons.append(button)
	return button


## The dark circular letter badge shared by illustrated cards (letter drawn
## once, here, never written into the answer text).
func _build_choice_badge(letter: String) -> PanelContainer:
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
	return badge


## The framed picture slot of an illustrated card. Preference order: the
## cached 3D snapshot texture for this kind, then (book only) the existing
## clue-book art, then the drawn LibuacanAnswerPicture fallback (also used
## headlessly where snapshot readback is unavailable). The node is always
## named ChoicePicture_<letter> so existing find-by-name contracts hold.
func _build_choice_picture_frame(kind: String, letter: String, frame_min: Vector2) -> Control:
	var frame: PanelContainer = PanelContainer.new()
	frame.name = "ChoicePictureFrame"
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.custom_minimum_size = frame_min
	var frame_box: StyleBoxFlat = _flat_box(Color(0.88, 0.96, 0.97), CHOICE_EDGE, 14)
	frame_box.set_border_width_all(3)
	frame_box.content_margin_left = UIKit.px(4.0)
	frame_box.content_margin_right = UIKit.px(4.0)
	frame_box.content_margin_top = UIKit.px(4.0)
	frame_box.content_margin_bottom = UIKit.px(4.0)
	frame.add_theme_stylebox_override("panel", frame_box)

	var cached: Texture2D = _picture_cache.get(kind, null) as Texture2D
	if cached != null:
		frame.add_child(_make_picture_texture_rect(cached, letter))
	elif kind == "book":
		frame.add_child(_make_picture_texture_rect(BOOK_TEXTURE, letter))
	else:
		var picture: LibuacanAnswerPicture = LibuacanAnswerPicture.new()
		picture.name = "ChoicePicture_%s" % letter
		picture.kind = kind
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
		picture.set_meta("picture_kind", kind)
		frame.add_child(picture)
	return frame


func _make_picture_texture_rect(texture: Texture2D, letter: String) -> TextureRect:
	var tex: TextureRect = TextureRect.new()
	tex.name = "ChoicePicture_%s" % letter
	tex.texture = texture
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tex.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return tex


## Builds the one persistent offscreen story renderer (never freed by _clear,
## idle-disabled between captures so it costs nothing per frame).
func _make_story_renderer() -> void:
	var viewport: SubViewport = SubViewport.new()
	viewport.name = "StoryRendererViewport"
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.handle_input_locally = false
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	viewport.size = Vector2i(384, 192)
	viewport.msaa_3d = Viewport.MSAA_4X
	add_child(viewport)
	_story_renderer = viewport

	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.74, 0.81, 0.90)
	env.ambient_light_energy = 0.85
	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.name = "StoryRendererEnvironment"
	world_env.environment = env
	viewport.add_child(world_env)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.name = "StorySun"
	sun.rotation_degrees = Vector3(-52.0, -38.0, 0.0)
	sun.light_energy = 0.85
	sun.shadow_enabled = false
	viewport.add_child(sun)

	var fill: DirectionalLight3D = DirectionalLight3D.new()
	fill.name = "StoryFill"
	fill.rotation_degrees = Vector3(-18.0, 140.0, 0.0)
	fill.light_energy = 0.32
	fill.light_color = Color(0.88, 0.95, 1.0)
	fill.shadow_enabled = false
	viewport.add_child(fill)

	_story_stage = Node3D.new()
	_story_stage.name = "StoryStage"
	viewport.add_child(_story_stage)

	_story_camera = Camera3D.new()
	_story_camera.name = "StoryCamera"
	_story_camera.fov = 42.0
	_story_camera.near = 0.05
	_story_camera.far = 20.0
	_story_camera.current = true
	viewport.add_child(_story_camera)


## Captures every card picture kind once (deferred from _ready): builds the
## 3D scene on the shared stage, renders one frame, snapshots, crops to the
## painted content and caches an ImageTexture. Any failure (headless readback,
## missing model) leaves the drawn fallback in place and warns -- a card can
## never go blank. Cards built before their kind lands swap in place when the
## capture completes.
func _capture_all_pictures() -> void:
	if _picture_capture_started or _story_renderer == null:
		return
	_picture_capture_started = true
	var kinds: Array[String] = ["purse", "ball", "book", "purse_lost", "spring_dry", "cottages_closed", "caretaker", "shopkeeper", "farmer", "keeping", "returning", "hiding"]
	for kind: String in kinds:
		if _picture_cache.has(kind):
			continue
		var tex: Texture2D = await _capture_picture(kind)
		if tex != null:
			_picture_cache[kind] = tex
			_apply_picture_texture(kind, tex)
		else:
			push_warning("[LibuacanWordQuest] 3D snapshot for '%s' unavailable; drawn fallback stays." % kind)


func _capture_picture(kind: String) -> Texture2D:
	if _story_renderer == null or _story_stage == null or _story_camera == null:
		return null
	for child: Node in _story_stage.get_children():
		_story_stage.remove_child(child)
		child.queue_free()
	var framing: Dictionary = _build_story_scene(kind, _story_stage)
	if framing.is_empty():
		return null
	var centre: Vector3 = framing.get("centre", Vector3.ZERO) as Vector3
	var size_v: Vector3 = framing.get("size", Vector3.ONE) as Vector3
	var dir: Vector3 = framing.get("dir", Vector3(0.34, 0.24, 1.0)) as Vector3
	var aspect: float = 384.0 / 192.0
	var fit: float = maxf(size_v.y * 0.5, size_v.x * 0.5 / aspect)
	var dist: float = fit / tan(deg_to_rad(21.0)) * float(framing.get("margin", 1.18)) + size_v.z * 0.5
	_story_camera.look_at_from_position(centre + dir.normalized() * dist, centre, Vector3.UP)
	_story_renderer.render_target_update_mode = SubViewport.UPDATE_ONCE
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_story_renderer.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if not is_inside_tree():
		return null
	var image: Image = _story_renderer.get_texture().get_image()
	if image == null or image.is_empty():
		return null
	var used: Rect2i = image.get_used_rect()
	if used.size.x < 4 or used.size.y < 4:
		return null
	var pad: int = 10
	var x0: int = maxi(0, used.position.x - pad)
	var y0: int = maxi(0, used.position.y - pad)
	var x1: int = mini(image.get_width(), used.end.x + pad)
	var y1: int = mini(image.get_height(), used.end.y + pad)
	var cropped: Image = image.get_region(Rect2i(x0, y0, x1 - x0, y1 - y0))
	if cropped == null or cropped.is_empty():
		return null
	return ImageTexture.create_from_image(cropped)


## Swaps freshly captured textures into any fallback picture nodes already on
## screen (cards built while captures were pending). Rebuilds pick the cache
## up directly, so this is a best-effort polish, never required for correctness.
func _apply_picture_texture(kind: String, tex: Texture2D) -> void:
	if not is_inside_tree():
		return
	var replaced: Array[Node] = []
	for node: Node in find_children("ChoicePicture_*", "Control", true, false):
		if node.has_meta("picture_kind") and str(node.get_meta("picture_kind")) == kind:
			replaced.append(node)
	for node: Node in replaced:
		if not is_instance_valid(node):
			continue
		var parent: Node = node.get_parent()
		if parent == null:
			continue
		var letter: String = str(node.name).trim_prefix("ChoicePicture_")
		var rect: TextureRect = _make_picture_texture_rect(tex, letter)
		var idx: int = parent.get_children().find(node)
		parent.remove_child(node)
		parent.add_child(rect)
		parent.move_child(rect, idx)
		node.queue_free()


## Builds one story scene on the shared stage and returns its framing
## ({centre, size, dir}) or {} when the kind cannot be built (caller falls
## back to the drawn illustration). Load-once model caching via consts below.
func _build_story_scene(kind: String, root: Node3D) -> Dictionary:
	match kind:
		"purse", "purse_lost":
			return _story_scene_purse(root, kind == "purse_lost")
		"ball":
			return _story_scene_model(root, BALL_MODEL, 0.44, 0.0, Vector3(0.34, 0.24, 1.0), false)
		"book":
			return _story_scene_model(root, BOOK_MODEL, 0.52, 0.0, Vector3(0.30, 0.55, 1.0), true)
		"spring_dry":
			return _story_scene_spring_dry(root)
		"cottages_closed":
			return _story_scene_cottages(root)
		"caretaker", "shopkeeper", "farmer":
			return _story_scene_person(root, kind)
		"keeping":
			return _story_scene_keeping(root)
		"returning":
			return _story_scene_returning(root)
		"hiding":
			return _story_scene_hiding(root)
	return {}



## After layout settles, grows the illustrated cards to one uniform height that
## fits the tallest wrapped label (88px floor preserved). Rebuild-safe: refs are
## re-read from _choice_buttons and stale nodes are skipped.
func _sync_question_pill_heights() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree():
		return
	var cards: Array[Button] = []
	var want: float = maxf(UIKit.px(88.0), 88.0)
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
		cards.append(button)
		var frame: Control = button.find_child("ChoicePictureFrame", true, false) as Control
		var frame_h: float = frame.get_combined_minimum_size().y if frame != null else 0.0
		var label_h: float = answer_label.get_combined_minimum_size().y
		var needed: float
		if _portrait():
			needed = maxf(frame_h, label_h + UIKit.px(44.0)) + UIKit.px(16.0)
		else:
			needed = frame_h + label_h + UIKit.px(34.0)
		want = maxf(want, needed)
	for card: Button in cards:
		if absf(card.custom_minimum_size.y - want) > 1.0:
			card.custom_minimum_size.y = want



## Footer for the sequencing item: placement count, audio status, CHECK (until
## the order is proven) and NEXT/FINISH -- all inside the reserved footer row.
func _build_sequence_footer() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "Footer"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))

	_seq_count_label = UIKit.body_medium_label("Placed: 0 of 3", 16, true, true)
	_seq_count_label.name = "SequenceCountLabel"
	_seq_count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seq_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_seq_count_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_seq_count_label.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	_seq_count_label.add_theme_color_override("font_color", Color(1.0, 0.98, 0.90))
	_seq_count_label.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	_seq_count_label.add_theme_constant_override("outline_size", 2)
	row.add_child(_seq_count_label)

	_audio_status = UIKit.body_medium_label("Tap the speaker to hear the question.", 13, true, true)
	_audio_status.name = "AudioStatus"
	_audio_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_audio_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_audio_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_audio_status.add_theme_font_size_override("font_size", _fs(14, 12, 13))
	_audio_status.add_theme_color_override("font_color", Color(1.0, 0.98, 0.90))
	_audio_status.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	_audio_status.add_theme_constant_override("outline_size", 2)
	row.add_child(_audio_status)

	_check_button = _pill_button("CHECK", true, Vector2(190.0, 88.0))
	_check_button.name = "CheckButton"
	_check_button.custom_minimum_size = Vector2(
		_check_button.custom_minimum_size.x, maxf(_check_button.custom_minimum_size.y, 88.0))
	_check_button.add_theme_font_size_override("font_size", _fs(22, 17, 18))
	_check_button.disabled = answered or _seq_placed.size() != 3
	_check_button.pressed.connect(_on_check_pressed)
	row.add_child(_check_button)

	_next_button = _pill_button("NEXT", true, Vector2(190.0, 88.0))
	_next_button.name = "NextButton"
	_next_button.custom_minimum_size = Vector2(
		_next_button.custom_minimum_size.x, maxf(_next_button.custom_minimum_size.y, 88.0))
	_next_button.add_theme_font_size_override("font_size", _fs(22, 17, 18))
	_next_button.visible = answered and not completed
	if in_practice:
		_next_button.text = "BACK TO LIST"
	elif answered and item_index >= items.size() - 1:
		_next_button.text = "FINISH"
	_next_button.pressed.connect(_on_next_pressed)
	row.add_child(_next_button)
	return row


func _build_footer() -> Control:
	if _is_sequence(_current_item()):
		return _build_sequence_footer()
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
	if in_practice:
		_next_button.text = "BACK TO LIST"
	elif answered and item_index >= items.size() - 1:
		_next_button.text = "FINISH"
	_next_button.pressed.connect(_on_next_pressed)
	row.add_child(_next_button)
	return row




# -----------------------------------------------------------------------------
# Sentence rendering
# -----------------------------------------------------------------------------

## Paints the sentence token by token. Find items always show the full sentence
## with the requested word boxed (soft pink before answering, green after); fill
## items show the continuous underline blank, replaced by the green highlighted
## inserted word once answered. Capitalisation comes from _completed_sentence_for.
func _refresh_sentence() -> void:
	if _sentence_tokens == null or not is_instance_valid(_sentence_tokens):
		return
	for child: Node in _sentence_tokens.get_children():
		_sentence_tokens.remove_child(child)
		child.queue_free()
	var item: Dictionary = _current_item()
	if item.is_empty() or not (_is_find(item) or _is_fill(item)):
		return
	var shown: String = displayed_sentence if answered and not displayed_sentence.is_empty() \
		else (_blanked_sentence_for(item) if _is_fill(item) else str(item.get("sentence", "")))
	var pieces: PackedStringArray = shown.split(" ", false)
	var blank_index: int = _item_blank_index(item)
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
		if piece_index == blank_index:
			label.name = "TargetToken%d" % piece_index
			var fill_colour: Color = Color(0.78, 0.93, 0.76) if answered else Color(1.0, 0.85, 0.78)
			var edge_colour: Color = Color(0.27, 0.58, 0.30) if answered else Color(0.85, 0.45, 0.35)
			label.add_theme_color_override("font_color",
				Color(0.16, 0.45, 0.16) if answered else WQColors.WOOD_DARK)
			var highlight: StyleBoxFlat = _flat_box(fill_colour, edge_colour, 9)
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
	_seq_placed.clear()
	_seq_wrong_checks = 0
	_seq_last_wrong = false


func _on_start_pressed() -> void:
	start_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	started = true
	item_index = 0
	answered = false
	drops = 0
	word_recognition = 0
	comprehension = 0
	awarded_items.clear()
	missed_items.clear()
	passed = false
	show_mistakes = false
	in_practice = false
	practice_index = -1
	practiced_items.clear()
	_reset_retry_state()
	_spoken_key = ""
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


## What the speaker reads for the current item: the prompt form before a correct
## lock (listen word, blanked find/fill sentence, question, sequence question)
## and the completed form afterwards. Wrong taps never flip `answered`, so a
## replay after a wrong tap re-reads the prompt form (no answer leak).
func _spoken_text() -> String:
	return _spoken_text_for(_current_item(), answered)


func _spoken_text_for(item: Dictionary, is_answered: bool) -> String:
	if item.is_empty():
		return ""
	var kind: String = str(item.get("kind", ""))
	if kind == "listen_choice":
		return str(item.get("spoken", ""))
	if kind == "sequence_events":
		if is_answered:
			return "%s %s" % [str(item.get("question", "")), _completed_sentence_for(item)]
		return str(item.get("question", ""))
	if _is_find(item) or _is_fill(item):
		return _completed_sentence_for(item) if is_answered else _blanked_sentence_for(item)
	if is_answered:
		return "%s %s" % [str(item.get("question", "")), str(item.get("answer", ""))]
	return str(item.get("question", ""))


## Speaks the current item in its proper voice path: single listen words use the
## female word bank first (all five targets have Zira clips), everything else
## uses the sentence chain.
func _speak_current() -> void:
	if _is_listen(_current_item()):
		_speak_word_text(_spoken_text())
	else:
		_speak_text(_spoken_text())


## Single-word pronunciation: female word bank recording wins, then female TTS,
## then the shared word path -- the speaker is never dead while a voice exists.
func _speak_word_text(word: String) -> void:
	if word.is_empty():
		return
	last_audio_request = word
	WordTrailAudio.stop()
	var ok: bool = false
	if Session1Audio.has_simulate_word(word):
		ok = AudioManager.play_voice(Session1Audio.simulate_word_stream(word))
	elif WordTrailAudio.can_speak_female_sentence(word):
		ok = WordTrailAudio.speak_female_word(word)
	else:
		ok = WordTrailAudio.speak_word(word)
	last_audio_ok = ok
	if _audio_status != null and is_instance_valid(_audio_status):
		if ok:
			_audio_status.text = "Listen: %s" % word
		else:
			_audio_status.text = "Voice is not available here. Read it aloud together!"
	_pulse_speaker()



## Feedback detail for the answered (correct) state, by item kind.
func _feedback_text() -> String:
	var item: Dictionary = _current_item()
	var prefix: String = "That's correct!" if tried_wrong else "Excellent!"
	var kind: String = str(item.get("kind", ""))
	if kind == "listen_choice":
		return "%s You found the word: %s" % [prefix, str(item.get("spoken", ""))]
	if kind == "sequence_events":
		return "%s You put the story in order!" % prefix
	if _is_find(item) or _is_fill(item):
		return "%s The sentence is now: %s" % [prefix, _completed_sentence_for(item)]
	return "%s The answer is: %s" % [prefix, str(item.get("answer", ""))]


## Gentle retry feedback by kind: names the tap, never reveals the answer.
func _wrong_feedback_text(item: Dictionary, word: String) -> String:
	var kind: String = str(item.get("kind", ""))
	if kind == "listen_choice":
		return "Try again! Listen once more and tap the word."
	if kind == "find_sentence":
		return "Try again! '%s' is not the word. Look at the sentence and listen once more." % word
	if kind == "fill_blank":
		return "Try again! '%s' does not fit the blank. Listen once more and look at the sentence." % word
	if kind == "sequence_events":
		return "Not quite! Think about what happened first, next, and last."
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


## Correct lock: reveals the completed response, plays the correct sound and
## reads it aloud. Only a first-try correct tap in the main pass scores and
## awards a water drop (once per item); retry corrects and practice tries lock
## the item without changing any score.
func _on_correct_choice(item: Dictionary, word: String) -> void:
	answered = true
	selected_word = word
	last_correct = true
	var awarded_drop: bool = false
	if not in_practice and not tried_wrong:
		score += 1
		drops += 1
		awarded_drop = true
		if not awarded_items.has(item_index):
			awarded_items.append(item_index)
		if str(item.get("category", "")) == "word":
			word_recognition += 1
		else:
			comprehension += 1
	displayed_sentence = _completed_sentence_for(item)
	_spoken_key = _spoken_key_for(item_index)
	_rebuild()
	call_deferred("_pop_feedback_banner")
	if awarded_drop:
		call_deferred("_pulse_drop_plaque")
	_refresh_header()
	Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
	_speak_current()



func _on_wrong_choice(item: Dictionary, word: String, answer: String) -> void:
	selected_word = word
	if not tried_wrong:
		tried_wrong = true
		if not in_practice:
			incorrect += 1
			var missed_entry: String = answer if (_is_question(item) or _is_sequence(item)) else _norm(answer)
			if not missed.has(missed_entry):
				missed.append(missed_entry)
			if not missed_items.has(item_index):
				missed_items.append(item_index)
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


## Item 20 tap-to-place: tap a bank card to place it in the next free slot,
## tap a placed card (or its slot) to take it back. Placement taps only speak
## the event text -- no verdicts move before CHECK.
func _on_event_card_pressed(event_id: String) -> void:
	if completed or answered or items.is_empty():
		return
	var pos: int = _seq_placed.find(event_id)
	if pos >= 0:
		_seq_placed.remove_at(pos)
		_seq_last_wrong = false
	elif _seq_placed.size() < 3:
		_seq_placed.append(event_id)
		_seq_last_wrong = false
	else:
		var card: Button = _event_card_buttons.get(event_id, null) as Button
		if card != null and is_instance_valid(card):
			_shake_node(card)
		_wrong_feedback = "Tap a placed card to take it back."
		_show_feedback_banner(false)
		return
	_refresh_sequence_visuals()
	_speak_text(_sequence_event_text(event_id))


func _on_slot_pressed(slot: int) -> void:
	if completed or answered or slot < 0 or slot >= _seq_placed.size():
		return
	_seq_placed.remove_at(slot)
	_seq_last_wrong = false
	_refresh_sequence_visuals()


## Item 20 CHECK: the attempt unit is the CHECK press. First correct CHECK
## (main pass) awards the comprehension point and water drop; a wrong CHECK
## marks the item tried (once), keeps placements editable, and can never earn
## the drop afterwards. Practice checks never touch scores.
func _on_check_pressed() -> void:
	if completed or answered or _seq_placed.size() != 3:
		return
	var item: Dictionary = _current_item()
	var order: Array = item.get("order", []) as Array
	var is_correct_order: bool = true
	for i: int in order.size():
		if _seq_placed[i] != str(order[i]):
			is_correct_order = false
			break
	if is_correct_order:
		answered = true
		last_correct = true
		selected_word = ""
		var awarded_drop: bool = false
		if not in_practice and _seq_wrong_checks == 0 and not tried_wrong:
			score += 1
			drops += 1
			comprehension += 1
			awarded_drop = true
			if not awarded_items.has(item_index):
				awarded_items.append(item_index)
		displayed_sentence = _completed_sentence_for(item)
		_spoken_key = _spoken_key_for(item_index)
		_seq_last_wrong = false
		_refresh_sequence_visuals()
		_show_feedback_banner(true)
		if _next_button != null and is_instance_valid(_next_button):
			_next_button.visible = true
			_next_button.text = "BACK TO LIST" if in_practice else "FINISH"
		call_deferred("_pop_feedback_banner")
		if awarded_drop:
			call_deferred("_pulse_drop_plaque")
		_refresh_header()
		Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
		_speak_current()
	else:
		var first_wrong_check: bool = _seq_wrong_checks == 0
		_seq_wrong_checks += 1
		_seq_last_wrong = true
		if not in_practice and first_wrong_check and not tried_wrong:
			tried_wrong = true
			incorrect += 1
			var missed_entry: String = "Event order: B - A - C"
			if not missed.has(missed_entry):
				missed.append(missed_entry)
			if not missed_items.has(item_index):
				missed_items.append(item_index)
		_wrong_feedback = _wrong_feedback_text(item, "")
		_refresh_sequence_visuals()
		_show_feedback_banner(false)
		for event_id: Variant in _seq_placed:
			var card: Button = _event_card_buttons.get(str(event_id), null) as Button
			if card != null and is_instance_valid(card):
				_shake_node(card)
		_refresh_header()
		Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)


## Shared shake used by choice taps and sequence cards (position only, so it
## never fights PressFeedback's scale tween).
func _shake_node(button: Button) -> void:
	if button == null or not is_instance_valid(button):
		return
	var origin: float = button.position.x
	var shake: float = UIKit.px(5.0)
	var tween: Tween = button.create_tween()
	tween.tween_property(button, "position:x", origin + shake, 0.06)
	tween.tween_property(button, "position:x", origin - shake, 0.10)
	tween.tween_property(button, "position:x", origin, 0.08)


func _on_next_pressed() -> void:
	if in_practice:
		_on_practice_back_pressed()
		return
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
	_spoken_key = ""
	_rebuild()


# -----------------------------------------------------------------------------
# Audio: prompt on load (once per item), speaker replay, completed response
# after a correct answer. WordTrailAudio stops any previous utterance first, so
# speech never overlaps; a viewport resize never re-speaks the same item.
# -----------------------------------------------------------------------------

func _speak_prompt_if_needed() -> void:
	if not started or completed or items.is_empty():
		return
	var key: String = _spoken_key_for(item_index)
	if _spoken_key == key:
		return
	_spoken_key = key
	_speak_current()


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
## A short scale pulse on the drop counter plaque when a drop is awarded
## (same kill/pivot/reset discipline as _pulse_speaker).
func _pulse_drop_plaque() -> void:
	if _drop_plaque == null or not is_instance_valid(_drop_plaque):
		return
	if _drop_tween != null and _drop_tween.is_valid():
		_drop_tween.kill()
	_drop_plaque.pivot_offset = _drop_plaque.size * 0.5
	_drop_plaque.scale = Vector2.ONE
	_drop_tween = create_tween()
	_drop_tween.tween_property(_drop_plaque, "scale", Vector2(1.12, 1.12), 0.10) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_drop_tween.tween_property(_drop_plaque, "scale", Vector2.ONE, 0.18) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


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

## Records the finished PLAY run through the canonical step4 triple ONLY on a
## pass (>= pass_threshold from the step data, 16): the step record, the attempt
## (which completes Libuacan and unlocks School), competency and save. Below
## target nothing canonical is recorded, so the hub PLAY card, the Daily gate
## and School unlock all stay honestly incomplete; the run's scores remain
## visible on the result panel and in Review Mistakes for this session.
func _finish_mission() -> void:
	completed = true
	passed = score >= pass_threshold
	if not completion_recorded:
		completion_recorded = true
		if passed:
			_stars_before_finale = GameState.stars
			GameState.record_word_trail_step(LOCATION_ID, STEP_ID, score, items.size(), missed.duplicate())
			GameState.record_attempt(LOCATION_ID, score, items.size())
			GameState.record_competency(COMPETENCY_CODE, float(score) / float(maxi(items.size(), 1)))
			GameState.save_progress()
			Session1Audio.play_sfx(Session1Audio.KEY_COMPLETE)
			call_deferred("_delayed_star_sparkle")
	_rebuild()


## Delayed star sparkle when a passing run raised the stored star total
## (generic step4 precedent; SFX pool voice, guarded against exit).
func _delayed_star_sparkle() -> void:
	if GameState.stars <= _stars_before_finale:
		return
	await get_tree().create_timer(0.6).timeout
	if is_inside_tree():
		Session1Audio.play_sfx(Session1Audio.KEY_STAR)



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

	if passed:
		var stars: HBoxContainer = HBoxContainer.new()
		stars.alignment = BoxContainer.ALIGNMENT_CENTER
		stars.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
		column.add_child(stars)
		var earned_stars: int = 3 if drops >= 18 else (2 if drops >= 14 else (1 if drops >= 10 else 0))
		for index: int in 3:
			var star: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_STAR,
				Vector2(UIKit.px(54.0 - float(index) * 6.0), UIKit.px(54.0 - float(index) * 6.0)))
			if index >= earned_stars:
				star.modulate = Color(0.75, 0.72, 0.68, 0.55)
			stars.add_child(star)

	var activity: Label = UIKit.display_label(TITLE_TEXT, 20, WQColors.WOOD_DARK)
	activity.name = "CompletionActivityTitle"
	activity.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	activity.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	activity.add_theme_font_size_override("font_size", _fs(20, 16, 17))
	activity.add_theme_constant_override("outline_size", 0)
	column.add_child(activity)

	var title_text: String = "COLD SPRING WORD QUEST COMPLETED!" if passed else "GOOD EFFORT! LET'S REVIEW AND TRY AGAIN!"
	var title: Label = UIKit.display_label(title_text, 36, Color(0.08, 0.42, 0.40) if passed else WQColors.WOOD_DARK)
	title.name = "CompletionTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", _fs(36, 26, 30))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)

	var message_text: String = ("Congratulations, Word Explorer! You collected your water drops and completed the Libuacan challenge!"
		if passed else
		"Good effort! Let's review and try again!")
	var message: Label = UIKit.body_medium_label(message_text, 17, true, true)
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

	var drops_line: Label = UIKit.body_medium_label(
		"Water drops: %d / %d" % [drops, items.size()], 20, true, true)
	drops_line.name = "CompletionDrops"
	drops_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	drops_line.add_theme_font_size_override("font_size", _fs(20, 15, 17))
	drops_line.add_theme_color_override("font_color", Color(0.08, 0.42, 0.40))
	drops_line.add_theme_constant_override("outline_size", 0)
	column.add_child(drops_line)

	var word_line: Label = UIKit.body_medium_label(
		"Word Recognition: %d / 15" % word_recognition, 18, true, true)
	word_line.name = "CompletionWordScore"
	word_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	word_line.add_theme_font_size_override("font_size", _fs(18, 14, 15))
	word_line.add_theme_color_override("font_color", WQColors.INK)
	word_line.add_theme_constant_override("outline_size", 0)
	column.add_child(word_line)

	var comp_line: Label = UIKit.body_medium_label(
		"Comprehension: %d / 5" % comprehension, 18, true, true)
	comp_line.name = "CompletionCompScore"
	comp_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	comp_line.add_theme_font_size_override("font_size", _fs(18, 14, 15))
	comp_line.add_theme_color_override("font_color", WQColors.INK)
	comp_line.add_theme_constant_override("outline_size", 0)
	column.add_child(comp_line)

	if not passed:
		var goal_line: Label = UIKit.body_medium_label(
			"Goal: earn %d or more correct answers. You earned %d." % [pass_threshold, score], 16, true, true)
		goal_line.name = "CompletionGoal"
		goal_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		goal_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		goal_line.add_theme_font_size_override("font_size", _fs(16, 13, 14))
		goal_line.add_theme_color_override("font_color", WQColors.INK_SOFT)
		goal_line.add_theme_constant_override("outline_size", 0)
		column.add_child(goal_line)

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

	var buttons: BoxContainer = VBoxContainer.new() if _compact() or _portrait() else HBoxContainer.new()
	buttons.name = "CompletionButtons"
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	column.add_child(buttons)

	if not missed_items.is_empty():
		var review: Button = _pill_button("REVIEW MISTAKES", false, Vector2(230.0, 56.0))
		review.name = "ReviewMistakesButton"
		review.add_theme_font_size_override("font_size", _fs(16, 13, 14))
		review.pressed.connect(_on_review_mistakes_pressed)
		buttons.add_child(review)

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


## Review Mistakes: every missed item grouped Word Recognition (1-15) then
## Comprehension (16-20), each with its correct answer, a speaker replay and a
## TRY practice button. Practice in review never changes scores or records.
func _build_review_mistakes() -> Control:
	var centre: CenterContainer = CenterContainer.new()
	centre.name = "ReviewMistakesCentre"
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centre.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var panel: PanelContainer = PanelContainer.new()
	panel.name = "ReviewMistakesPanel"
	panel.custom_minimum_size = Vector2(UIKit.px(480.0 if _portrait() else 980.0), 0.0)
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.92), Color(0.16, 0.55, 0.52), 24)
	box.set_border_width_all(4)
	box.content_margin_left = UIKit.px(22.0)
	box.content_margin_right = UIKit.px(22.0)
	box.content_margin_top = UIKit.px(10.0)
	box.content_margin_bottom = UIKit.px(10.0)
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

	var title: Label = UIKit.display_label("REVIEW YOUR MISTAKES", 30, Color(0.08, 0.42, 0.40))
	title.name = "ReviewMistakesTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", _fs(30, 23, 26))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)

	var message: Label = UIKit.body_medium_label(
		"Tap a speaker to hear it. Tap TRY to practice again. Practice will not change your drops.", 16, true, true)
	message.name = "ReviewMistakesMessage"
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	message.add_theme_color_override("font_color", WQColors.INK_SOFT)
	message.add_theme_constant_override("outline_size", 0)
	column.add_child(message)

	var body_row: BoxContainer = VBoxContainer.new() if _portrait() else HBoxContainer.new()
	body_row.name = "ReviewBodyRow"
	body_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_row.add_theme_constant_override("separation", int(round(UIKit.px(16.0))))
	column.add_child(body_row)

	body_row.add_child(_build_review_group("WordRecognitionGroup", "WORD RECOGNITION  \u00b7  ITEMS 1\u201315", "ReviewNone_Word", 1, 15, 1.3))
	body_row.add_child(_build_review_group("ComprehensionGroup", "COMPREHENSION  \u00b7  ITEMS 16\u201320", "ReviewNone_Comprehension", 16, 20, 1.0))

	var footer: HBoxContainer = HBoxContainer.new()
	footer.name = "ReviewFooter"
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	footer.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	column.add_child(footer)

	var back: Button = _pill_button("BACK", false, Vector2(180.0, 56.0))
	back.name = "ReviewBackButton"
	back.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	back.pressed.connect(_on_review_back_pressed)
	footer.add_child(back)

	var again: Button = _pill_button("PRACTICE AGAIN", true, Vector2(230.0, 56.0))
	again.name = "ReviewPracticeAgainButton"
	again.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	again.pressed.connect(_on_practice_again_pressed)
	footer.add_child(again)
	return centre


func _build_review_group(group_name: String, group_title: String, none_name: String, first: int, last: int, stretch: float) -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	column.name = group_name
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_stretch_ratio = stretch
	column.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))

	var pill: PanelContainer = PanelContainer.new()
	pill.name = group_name + "Title"
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pill.add_theme_stylebox_override("panel", _plaque_box(
		Color(1.0, 0.88, 0.44) if first == 1 else Color(0.16, 0.55, 0.52),
		Color(0.62, 0.40, 0.08) if first == 1 else Color(0.08, 0.42, 0.40), 12))
	var pill_label: Label = UIKit.display_label(group_title, 18, WQColors.WOOD_DARK if first == 1 else Color(1.0, 0.99, 0.94))
	pill_label.name = group_name + "TitleLabel"
	pill_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pill_label.add_theme_font_size_override("font_size", _fs(18, 15, 16))
	pill_label.add_theme_constant_override("outline_size", 0)
	pill.add_child(pill_label)
	column.add_child(pill)

	var rows_in_group: Array[int] = []
	for missed_index: int in missed_items:
		var number: int = missed_index + 1
		if number >= first and number <= last:
			rows_in_group.append(missed_index)
	if rows_in_group.is_empty():
		var none_label: Label = UIKit.body_medium_label("No mistakes here \u2014 great job!", 16, true, true)
		none_label.name = none_name
		none_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		none_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		none_label.add_theme_font_size_override("font_size", _fs(16, 13, 14))
		none_label.add_theme_color_override("font_color", Color(0.16, 0.48, 0.18))
		none_label.add_theme_constant_override("outline_size", 0)
		column.add_child(none_label)
		return column
	for missed_index: int in rows_in_group:
		column.add_child(_build_mistake_row(missed_index))
	return column


## One missed-item review row: item badge, prompt, correct answer chip, speaker
## replay, and a TRY button into non-scoring practice.
func _build_mistake_row(index: int) -> Control:
	var item: Dictionary = items[index]
	var number: int = index + 1
	var practiced: bool = practiced_items.has(index)
	var row_panel: PanelContainer = PanelContainer.new()
	row_panel.name = "ReviewRow_Item%d" % number
	row_panel.custom_minimum_size = Vector2(0.0, UIKit.px(52.0))
	var fill: Color = Color(0.90, 0.97, 0.90) if practiced else (Color(0.96, 0.98, 0.94) if number % 2 == 0 else Color(1.0, 0.99, 0.93))
	row_panel.add_theme_stylebox_override("panel", _flat_box(fill, Color(0.62, 0.40, 0.08), 12))

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "ReviewRowInner%d" % number
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	row_panel.add_child(row)

	var badge: PanelContainer = PanelContainer.new()
	badge.name = "ReviewItemBadge%d" % number
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var badge_side: float = maxf(UIKit.px(36.0), 36.0)
	badge.custom_minimum_size = Vector2(badge_side, badge_side)
	var badge_fill: Color = Color(0.30, 0.68, 0.36) if practiced else Color(0.16, 0.55, 0.52)
	var badge_box: StyleBoxFlat = _flat_box(badge_fill, badge_fill.darkened(0.28), int(round(badge_side * 0.5)))
	badge_box.set_border_width_all(2)
	badge.add_theme_stylebox_override("panel", badge_box)
	var badge_label: Label = UIKit.display_label("\u2713" if practiced else str(number), 17, Color(1.0, 0.99, 0.94))
	badge_label.name = "ReviewItemBadgeLabel%d" % number
	badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge_label.add_theme_font_size_override("font_size", _fs(17, 14, 15))
	badge_label.add_theme_constant_override("outline_size", 0)
	badge.add_child(badge_label)
	row.add_child(badge)

	var prompt_label: Label = UIKit.body_medium_label(_review_prompt_text(item), 16, true, true)
	prompt_label.name = "MistakePrompt%d" % number
	prompt_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prompt_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prompt_label.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	prompt_label.add_theme_color_override("font_color", WQColors.INK)
	prompt_label.add_theme_constant_override("outline_size", 0)
	row.add_child(prompt_label)

	var answer_chip: PanelContainer = PanelContainer.new()
	answer_chip.name = "MistakeAnswerChip%d" % number
	answer_chip.custom_minimum_size = Vector2(UIKit.px(150.0), 0.0)
	answer_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	answer_chip.add_theme_stylebox_override("panel", _plaque_box(Color(1.0, 0.93, 0.62), Color(0.82, 0.56, 0.12), 10))
	var answer_label: Label = UIKit.display_label(_review_answer_text(item), 18, WQColors.WOOD_DARK)
	answer_label.name = "MistakeAnswer%d" % number
	answer_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	answer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	answer_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	answer_label.add_theme_font_size_override("font_size", _fs(18, 15, 16))
	answer_label.add_theme_constant_override("outline_size", 0)
	answer_chip.add_child(answer_label)
	row.add_child(answer_chip)

	var speaker: Button = Button.new()
	speaker.name = "MistakeSpeaker%d" % number
	speaker.focus_mode = Control.FOCUS_NONE
	speaker.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	speaker.icon = ArtLibrary.UI_ACTIVITY_SOUND
	speaker.expand_icon = true
	speaker.custom_minimum_size = Vector2(maxf(UIKit.px(56.0), 48.0), maxf(UIKit.px(56.0), 48.0))
	speaker.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	speaker.tooltip_text = "Hear the answer"
	speaker.add_theme_constant_override("icon_max_width", int(round(UIKit.px(36.0))))
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		speaker.add_theme_stylebox_override(state, _speaker_box(state))
	speaker.pressed.connect(_on_mistake_speaker_pressed.bind(index))
	row.add_child(speaker)

	var try_button: Button = _pill_button("TRY AGAIN" if practiced else "TRY", practiced, Vector2(110.0, 52.0))
	try_button.name = "MistakeTry%d" % number
	try_button.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	try_button.pressed.connect(_start_mistake_practice.bind(index))
	row.add_child(try_button)
	return row_panel


## What the review row shows as the prompt (completed form for find/fill).
func _review_prompt_text(item: Dictionary) -> String:
	var kind: String = str(item.get("kind", ""))
	if kind == "listen_choice":
		return "Tap the word: %s" % str(item.get("spoken", ""))
	if kind == "find_sentence" or kind == "fill_blank":
		return _completed_sentence_for(item)
	if kind == "sequence_events":
		return str(item.get("question", ""))
	return str(item.get("question", ""))


## The correct answer shown on a review row (sequence in reading order).
func _review_answer_text(item: Dictionary) -> String:
	if str(item.get("kind", "")) == "sequence_events":
		var by_id: Dictionary = {}
		for entry: Variant in item.get("events", []) as Array:
			var ev: Dictionary = entry as Dictionary
			by_id[str(ev.get("id", ""))] = str(ev.get("text", ""))
		var parts: Array[String] = []
		for id: Variant in item.get("order", []) as Array:
			parts.append(str(by_id.get(str(id), "")))
		return " \u2192 ".join(parts)
	return str(item.get("answer", ""))


func _on_review_mistakes_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	show_mistakes = true
	_rebuild()


func _on_review_back_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	show_mistakes = false
	_rebuild()


func _on_mistake_speaker_pressed(index: int) -> void:
	if index < 0 or index >= items.size():
		return
	speaker_press_count += 1
	var item: Dictionary = items[index]
	if _is_listen(item):
		_speak_word_text(str(item.get("spoken", "")))
	else:
		_speak_text(_spoken_text_for(item, true))


## Enters non-scoring practice on one missed item. Nothing here may touch
## score, drops, categories, missed lists, or recording state.
func _start_mistake_practice(index: int) -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	in_practice = true
	practice_index = index
	show_mistakes = false
	_reset_retry_state()
	_spoken_key = ""
	_rebuild()


## Leaves practice back to the review list, ticking the row as practiced.
func _on_practice_back_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if practice_index >= 0 and not practiced_items.has(practice_index):
		practiced_items.append(practice_index)
	in_practice = false
	practice_index = -1
	show_mistakes = true
	_reset_retry_state()
	_spoken_key = ""
	_rebuild()



func _on_practice_again_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	started = true
	item_index = 0
	answered = false
	completed = false
	completion_recorded = false
	passed = false
	show_mistakes = false
	in_practice = false
	practice_index = -1
	practiced_items.clear()
	score = 0
	drops = 0
	word_recognition = 0
	comprehension = 0
	incorrect = 0
	missed.clear()
	missed_items.clear()
	awarded_items.clear()
	_reset_retry_state()
	submission_count = 0
	_spoken_key = ""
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


## A turquoise water drop drawn in code (no drop texture exists in the project;
## Farm's SeedIcon teardrop precedent, retinted and without the sprout).
class DropIcon extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 4.0 or h < 4.0:
			return
		var tint: Color = Color(0.30, 0.75, 0.85)
		var deep: Color = Color(0.16, 0.55, 0.65)
		var edge: Color = Color(0.08, 0.42, 0.40)
		var cx: float = w * 0.5
		var cy: float = h * 0.62
		var r: float = minf(w, h) * 0.34
		var apex: Vector2 = Vector2(cx, h * 0.06)
		draw_colored_polygon(PackedVector2Array([
			apex, Vector2(cx - r * 0.92, cy - r * 0.25), Vector2(cx + r * 0.92, cy - r * 0.25)]), tint)
		draw_circle(Vector2(cx, cy), r, tint)
		draw_set_transform(Vector2(cx, cy + r * 0.38), 0.0, Vector2(1.0, 0.55))
		draw_circle(Vector2.ZERO, r * 0.78, deep)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var lw: float = maxf(1.5, w * 0.07)
		draw_arc(Vector2(cx, cy), r, PI * 0.08, PI * 0.92, 20, edge, lw, true)
		draw_line(apex, Vector2(cx - r * 0.92, cy - r * 0.25), edge, lw, true)
		draw_line(apex, Vector2(cx + r * 0.92, cy - r * 0.25), edge, lw, true)
		draw_circle(Vector2(cx - r * 0.36, cy - r * 0.30), r * 0.20, Color(1, 1, 1, 0.85))
		draw_circle(Vector2(cx - r * 0.36, cy - r * 0.30), r * 0.09, Color(1, 1, 1, 0.95))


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
