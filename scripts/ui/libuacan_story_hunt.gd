class_name LibuacanStoryHunt
extends Control
## SESSION 7 / LIBUACAN / Activity 2 - EXPLORE: Libuacan Community Story Hunt.
##
## The dedicated Libuacan EXPLORE screen, opened from the Libuacan hub's EXPLORE
## card and hosted over the live 3D village by ActivityOverlay3D. It runs the
## exact 20 listen-and-find sentence items from
## `data/sessions/day_7_libuacan_cold_spring.json` (step2), in the supplied
## order and with the supplied three sentence choices:
##
##   * the target word is shown large and is spoken automatically when an item
##     loads (a Session 1 recording when one exists, otherwise platform TTS);
##   * the speaker button replays it as often as the learner wants;
##   * the learner taps the sentence that contains the spoken word;
##   * a correct tap earns exactly one star and reveals NEXT plus the
##     read-the-sentence-aloud prompt; a wrong tap earns nothing, locks only
##     that card, and lets the learner try again on the same item without ever
##     revealing the answer;
##   * the activity finishes only after all 20 items have been answered
##     correctly.
##
## Choice positions are rotated deterministically per item (item index mod 3)
## so a learner cannot memorise "the answer is always B". The answer key is
## recomputed against the rotated display order, never copied from the source
## position; the sentences themselves are preserved verbatim.
##
## Progression follows the existing EXPLORE convention only:
##   GameState.record_word_trail_step("libuacan_cold_spring", "step2", stars, 20, missed)
## It deliberately never calls record_attempt(), so finishing EXPLORE cannot
## award location stars, complete Libuacan or unlock School.
##
## Behind the interface runs the shared persistent Libuacan3DPresentation: the
## production cold-spring water shader, rocks, palms, cottages, stone path and
## wooden sign in a dedicated SubViewport, with the learner's real Player3D rig
## standing in the GuideFlank reserve beside the cards as the guide.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")
const WQStyles = preload("res://scripts/ui/word_quest_styles.gd")
const WQColors = preload("res://resources/ui/theme/WordQuestColors.gd")
const WordTrailAudio = preload("res://scripts/ui/word_trail_audio.gd")
const Session1Audio = preload("res://scripts/ui/session1_audio.gd")

const WORD_TRAIL_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"

const LOCATION_ID: String = "libuacan_cold_spring"
const STEP_ID: String = "step2"
const TOTAL_ITEMS: int = 20
const SESSION_TEXT: String = "SESSION 7: LIBUACAN"
const STEP_TEXT: String = "STEP 2 – EXPLORE"
const TITLE_TEXT: String = "Find the Word Clue"
const ACTIVITY_TITLE: String = "Libuacan Community Story Hunt"

## The approved five-word vocabulary, in the reference order.
const TARGET_WORDS: Array[String] = ["we", "the", "was", "and", "said"]

## One identity colour per target word, matching Activity 1's cards.
const WORD_COLORS: Dictionary = {
	"the": Color(1.0, 0.93, 0.55),
	"and": Color(1.0, 0.72, 0.78),
	"was": Color(0.62, 0.85, 1.0),
	"said": Color(0.72, 0.95, 0.62),
	"we": Color(0.84, 0.78, 1.0),
}

## The six learner instructions, exactly as specified for this activity.
const INSTRUCTIONS: Array[String] = [
	"Listen carefully to the word spoken by the app.",
	"Read the sentence choices carefully.",
	"Tap the sentence that contains the spoken word.",
	"Read the selected sentence aloud.",
	"If your answer is incorrect, try again.",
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

const CHALLENGE_TEXT: String = "Can you find all five target words?"
const CHALLENGE_HINT: String = "Find the hidden word in every sentence!"

const CHOICE_LETTERS: Array[String] = ["A", "B", "C"]
const CHOICE_COLORS: Array[Color] = [
	Color(0.95, 0.68, 0.16),
	Color(0.90, 0.36, 0.42),
	Color(0.24, 0.58, 0.90),
]

## Header title treatment: warm ivory with a dark carved outline so the text
## reads on every light or dark patch of the wooden sign texture.
const HEADER_TITLE_FILL: Color = Color(1.0, 0.97, 0.86)
const HEADER_TITLE_EDGE: Color = Color(0.22, 0.11, 0.04)


## Set by a test harness so navigation can be exercised without leaving the tree.
static var suppress_navigation: bool = false

# --- public, test-facing state ------------------------------------------------
var items: Array[Dictionary] = []
var item_index: int = 0
## True only once the current item has been answered correctly (NEXT is allowed).
var answered: bool = false
var completed: bool = false
var completion_recorded: bool = false
## One star per correctly completed item; the activity's own counter.
var stars: int = 0
var attempts_total: int = 0
## Unique target words that needed a retry, in first-missed order.
var missed: Array[String] = []
var missed_items: Array[int] = []
var selected_index: int = -1
var last_correct: bool = false
var choice_press_count: int = 0
var speaker_press_count: int = 0
var next_press_count: int = 0
var home_press_count: int = 0
var attempts_by_item: Dictionary = {}
var awarded_items: Dictionary = {}
var last_audio_request: String = ""
var last_audio_ok: bool = false
## Which source the last pronunciation used: "recording", "female_tts", "tts"
## or "none". Test-facing so the voice policy is observable without ears.
var last_voice_route: String = ""
## How many times a new item has auto-spoken; must equal one per loaded item.
var auto_speak_count: int = 0
var layout_metrics: Dictionary = {}
var content_errors: Array[String] = []

# --- private state ------------------------------------------------------------
var _presentation: Libuacan3DPresentation = null
var _progress_label: Label = null
var _progress_plaque: Control = null
var _progress_seeds: ProgressSeeds = null
var _target_label: Label = null
var _speaker_button: Button = null
var _feedback_banner: PanelContainer = null
var _feedback_glyph: FeedbackGlyph = null
var _feedback_label: Label = null
var _read_aloud_label: Label = null
var _audio_status: Label = null
var _progress_bar: ProgressBar = null
var _next_button: Button = null
var _choice_buttons: Array[Button] = []
var _choice_status: Array[Label] = []
var _wrong_choices: Dictionary = {}
var _speaker_tween: Tween = null
var _progress_tween: Tween = null
var _completion_panel: Control = null
## The item whose target has already been spoken automatically, so a resize
## rebuild never makes the app talk over itself.
var _spoken_for_key: String = ""
## Guards a programmatic double press of NEXT inside one frame.
var _last_advance_frame: int = -1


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


## ActivityOverlay3D hides its prototype chrome for a pending screen.
func is_content_pending() -> bool:
	return items.is_empty()


# -----------------------------------------------------------------------------
# Data
# -----------------------------------------------------------------------------

## Reads the exact Libuacan EXPLORE sequence from the session JSON and validates
## it against the educational contract: 20 items, three choices each, a spoken
## word from the approved five, the answer among the choices, and EXACTLY ONE
## sentence containing the spoken word as a complete word. Any violation is a
## console error and the screen shows an honest "mission not available" panel
## rather than serving ambiguous content.
func _load_items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	content_errors.clear()
	if not WordTrailContent.has_content(LOCATION_ID):
		content_errors.append("No Libuacan content is registered.")
		return out
	var content: WordTrailContent = WordTrailContent.load_content(LOCATION_ID)
	if content == null or not content.loaded:
		content_errors.append("The Libuacan session data did not load.")
		return out

	var used_words: Dictionary = {}
	var seen_choices: Dictionary = {}
	var item_number: int = 0
	for item: Dictionary in content.flat_items(STEP_ID):
		item_number += 1
		var label: String = "EXPLORE item %d" % item_number
		if str(item.get("kind", "")).strip_edges() != "sentence_choice":
			content_errors.append("%s is not a sentence_choice item." % label)
			continue
		var spoken: String = str(item.get("spoken", "")).strip_edges().to_lower()
		if not TARGET_WORDS.has(spoken):
			content_errors.append("%s speaks '%s', outside the approved five words." % [label, spoken])
		var raw_choices: Variant = item.get("choices", [])
		if typeof(raw_choices) != TYPE_ARRAY or (raw_choices as Array).size() != 3:
			content_errors.append("%s must have exactly three sentence choices." % label)
			continue
		var source_choices: Array[String] = []
		for raw: Variant in (raw_choices as Array):
			source_choices.append(str(raw).strip_edges())
		var answer: String = str(item.get("answer", "")).strip_edges()
		if not _choice_matches(source_choices, answer):
			content_errors.append("%s has an answer that is not one of its choices." % label)
			continue
		if not _sentence_has_word(answer, spoken):
			content_errors.append("%s answer does not contain '%s'." % [label, spoken])
		var matches: int = 0
		for choice: String in source_choices:
			if _sentence_has_word(choice, spoken):
				matches += 1
		if matches != 1:
			content_errors.append("%s has %d choices containing '%s'; exactly one is required."
				% [label, matches, spoken])
		var signature: String = "%s|%s" % [spoken, "|".join(source_choices)]
		if seen_choices.has(signature):
			content_errors.append("%s repeats an earlier choice set." % label)
		seen_choices[signature] = true
		used_words[spoken] = true

		# Deterministic rotation: the source sentences keep their relative order
		# but the correct answer does not stay at one letter all activity.
		var rotation: int = (item_number - 1) % 3
		var display: Array[String] = []
		for slot: int in 3:
			display.append(source_choices[(slot + rotation) % 3])
		var answer_index: int = -1
		for slot: int in display.size():
			if _norm(display[slot]) == _norm(answer):
				answer_index = slot
				break
		if answer_index < 0:
			content_errors.append("%s lost its answer while rotating choices." % label)
			continue
		out.append({
			"id": "q%d" % item_number,
			"spoken": spoken,
			"choices": display,
			"source_choices": source_choices,
			"answer": answer,
			"answer_index": answer_index,
		})

	if out.size() != TOTAL_ITEMS:
		content_errors.append("Expected %d EXPLORE items, got %d." % [TOTAL_ITEMS, out.size()])
	for word: String in TARGET_WORDS:
		if not used_words.has(word):
			content_errors.append("Target word '%s' never appears in the activity." % word)
	for issue: String in content_errors:
		push_error("[LibuacanStoryHunt] %s" % issue)
	if not content_errors.is_empty():
		return []
	return out


func _choice_matches(choices: Array, answer: String) -> bool:
	for choice: Variant in choices:
		if _norm(str(choice)) == _norm(answer):
			return true
	return false


func _norm(text: String) -> String:
	return text.strip_edges().to_lower()


## Word-boundary-aware match, case-insensitive: "we" matches "We" and "WE,"
## but never "wet" or "there". Only ASCII letters are part of a word, which is
## correct for this Grade 3 English content.
func _sentence_has_word(sentence: String, word: String) -> bool:
	var needle: String = word.strip_edges().to_lower()
	if needle.is_empty():
		return false
	var token: String = ""
	for index: int in sentence.length() + 1:
		var character: String = sentence[index] if index < sentence.length() else " "
		if _is_letter(character):
			token += character.to_lower()
			continue
		if not token.is_empty():
			if token == needle:
				return true
			token = ""
	return false


func _is_letter(character: String) -> bool:
	if character.is_empty():
		return false
	return (character >= "a" and character <= "z") or (character >= "A" and character <= "Z")


func _current_item() -> Dictionary:
	if items.is_empty() or item_index < 0 or item_index >= items.size():
		return {}
	return items[item_index]


func _target_word() -> String:
	return str(_current_item().get("spoken", ""))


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


## The shortest landscape band (854x480, 960x540) needs its own composition:
## the normal card/board/footer heights cannot fit even after scaling.
func _tight() -> bool:
	return not _portrait() and _layout_size().y <= 560.0


## Answer-card height: the three cards plus the board and the bottom action row
## must all fit inside the landscape viewport without a scrollbar.
func _card_height() -> float:
	if _tight():
		return 70.0
	if _compact():
		return 88.0
	return maxf(UIKit.px(_lv(102.0, 88.0, 94.0)), 88.0)


## Height of the combined feedback + NEXT row in compact landscape.
func _bottom_height() -> float:
	if _tight():
		return 60.0
	if _compact():
		return 72.0
	return 88.0


func _feedback_height() -> float:
	if _tight():
		return 56.0
	if _compact():
		return 60.0
	return 52.0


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
	_progress_plaque = null
	_progress_seeds = null
	_target_label = null
	_speaker_button = null
	_feedback_banner = null
	_feedback_glyph = null
	_feedback_label = null
	_read_aloud_label = null
	_audio_status = null
	_progress_bar = null
	_next_button = null
	_completion_panel = null
	_choice_buttons.clear()
	_choice_status.clear()
	_speaker_tween = null
	_progress_tween = null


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
	if _portrait():
		# Portrait is the only orientation allowed to scroll; landscape must
		# fit the complete playable activity on one screen.
		var scroll: ScrollContainer = ScrollContainer.new()
		scroll.name = "PageScroll"
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		page.add_child(scroll)
		scroll.add_child(column)
	else:
		page.add_child(column)

	column.add_child(_build_header())
	if items.is_empty():
		column.add_child(_build_missing())
	elif completed:
		column.add_child(_build_completion())
	else:
		column.add_child(_build_body())

	var fx: Control = Control.new()
	fx.name = "FxLayer"
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(fx)
	add_child(fx)

	call_deferred("_capture_layout_metrics")
	call_deferred("_sync_libuacan_backdrop")
	call_deferred("_speak_target_if_needed")
	if completed:
		call_deferred("_animate_completion")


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
	var board: HBoxContainer = HBoxContainer.new()
	board.name = "HeaderSign"
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))

	var home: Button = _pill_button("", false, Vector2(52.0, 52.0))
	home.name = "HomeButton"
	home.icon = ArtLibrary.UI_ICON_HOME
	home.add_theme_constant_override("icon_max_width", int(round(UIKit.px(24.0))))
	home.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	home.tooltip_text = "Back to the Libuacan activity selection"
	home.pressed.connect(_on_back_pressed)
	if _tight():
		# The header is the first place the 480-tall layout can reclaim height;
		# home is secondary to the answer controls.
		home.custom_minimum_size = Vector2(64.0, 64.0)

	var banner: PanelContainer = PanelContainer.new()
	banner.name = "SessionBanner"
	banner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var wood: StyleBoxTexture = WQStyles.wooden_sign_compact()
	wood.content_margin_left = UIKit.px(14.0)
	wood.content_margin_right = UIKit.px(14.0)
	wood.content_margin_top = UIKit.px(7.0)
	wood.content_margin_bottom = UIKit.px(7.0)
	banner.add_theme_stylebox_override("panel", wood)

	var banner_row: HBoxContainer = HBoxContainer.new()
	banner_row.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	banner.add_child(banner_row)

	var text_stack: VBoxContainer = VBoxContainer.new()
	text_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_stack.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	banner_row.add_child(text_stack)

	var session: PanelContainer = PanelContainer.new()
	session.name = "SessionPlaque"
	session.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	session.add_theme_stylebox_override("panel", _plaque_box(
		Color(1.0, 0.84, 0.36), Color(0.62, 0.40, 0.10), 12))
	var session_label: Label = UIKit.display_label(SESSION_TEXT, 15, WQColors.WOOD_DARK)
	session_label.name = "SessionLabel"
	session_label.add_theme_font_size_override("font_size", _fs(15, 12, 13))
	session_label.add_theme_constant_override("outline_size", 0)
	session.add_child(session_label)
	text_stack.add_child(session)

	# Ivory title on the wooden sign, with a dark carved outline. The previous
	# teal was too close to the wood's mid-tone to read at a glance.
	var step: Label = UIKit.display_label(STEP_TEXT, 32, HEADER_TITLE_FILL)
	step.name = "StepLabel"
	step.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	step.add_theme_font_size_override("font_size", _fs(32, 22, 25))
	step.add_theme_color_override("font_color", HEADER_TITLE_FILL)
	step.add_theme_color_override("font_outline_color", HEADER_TITLE_EDGE)
	step.add_theme_constant_override("outline_size", maxi(3, int(round(UIKit.px(5.0)))))
	text_stack.add_child(step)

	var title: Label = UIKit.body_medium_label(TITLE_TEXT, 16, true, false)
	title.name = "TitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", _fs(20, 14, 16))
	title.add_theme_color_override("font_color", HEADER_TITLE_FILL)
	title.add_theme_color_override("font_outline_color", HEADER_TITLE_EDGE)
	title.add_theme_constant_override("outline_size", maxi(2, int(round(UIKit.px(3.0)))))
	text_stack.add_child(title)

	var sprig: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_FOLIAGE,
		Vector2(UIKit.px(40.0), UIKit.px(22.0)))
	sprig.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	banner_row.add_child(sprig)

	_progress_plaque = _build_progress_plaque()

	if _portrait():
		var column: VBoxContainer = VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
		var top_row: HBoxContainer = HBoxContainer.new()
		top_row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
		top_row.add_child(home)
		var top_spacer: Control = Control.new()
		top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_row.add_child(top_spacer)
		top_row.add_child(_progress_plaque)
		column.add_child(top_row)
		column.add_child(banner)
		return column

	board.add_child(home)
	board.add_child(banner)
	board.add_child(_progress_plaque)
	return board


func _build_progress_plaque() -> Control:
	var progress: PanelContainer = PanelContainer.new()
	progress.name = "ProgressPlaque"
	progress.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	progress.add_theme_stylebox_override("panel", _plaque_box(
		Color(1.0, 0.97, 0.86), Color(0.82, 0.56, 0.12), 14))
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	progress.add_child(row)

	var star: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_STAR,
		Vector2(UIKit.px(32.0), UIKit.px(32.0)))
	star.name = "ProgressStar"
	star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(star)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(round(UIKit.px(1.0))))
	row.add_child(column)

	_progress_label = UIKit.display_label(_progress_text(), 21, WQColors.WOOD_DARK)
	_progress_label.name = "ProgressLabel"
	_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_progress_label.add_theme_font_size_override("font_size", _fs(21, 16, 17))
	_progress_label.add_theme_constant_override("outline_size", 0)
	column.add_child(_progress_label)

	_progress_seeds = ProgressSeeds.new()
	_progress_seeds.name = "ProgressSeeds"
	_progress_seeds.custom_minimum_size = Vector2(UIKit.px(112.0), UIKit.px(9.0))
	_progress_seeds.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress_seeds.set_progress(_seed_value(), TOTAL_ITEMS, completed)
	column.add_child(_progress_seeds)
	return progress


func _progress_text() -> String:
	return "%d / %d" % [stars, TOTAL_ITEMS]


func _seed_value() -> int:
	if completed:
		return TOTAL_ITEMS
	return clampi(stars + 1, 1, TOTAL_ITEMS)


func _refresh_progress() -> void:
	if _progress_label != null and is_instance_valid(_progress_label):
		_progress_label.text = _progress_text()
	if _progress_seeds != null and is_instance_valid(_progress_seeds):
		_progress_seeds.set_progress(_seed_value(), TOTAL_ITEMS, completed)
	if _progress_bar != null and is_instance_valid(_progress_bar):
		_progress_bar.value = stars
	_bump_progress()


## A short, subtle pop on the star plaque whenever real progress is earned.
func _bump_progress() -> void:
	if _progress_plaque == null or not is_instance_valid(_progress_plaque):
		return
	if not _progress_plaque.is_inside_tree():
		return
	if _progress_tween != null and _progress_tween.is_valid():
		_progress_tween.kill()
	_progress_plaque.pivot_offset = _progress_plaque.size * 0.5
	_progress_plaque.scale = Vector2.ONE
	_progress_tween = create_tween()
	_progress_tween.tween_property(_progress_plaque, "scale", Vector2(1.10, 1.10), 0.10) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_progress_tween.tween_property(_progress_plaque, "scale", Vector2.ONE, 0.16) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


# -----------------------------------------------------------------------------
# Body
# -----------------------------------------------------------------------------

func _build_body() -> Control:
	var row: BoxContainer = VBoxContainer.new() if _portrait() else HBoxContainer.new()
	row.name = "ActivityRow"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(_lv(10.0, 6.0, 8.0)))))

	var left: VBoxContainer = VBoxContainer.new()
	left.name = "LeftColumn"
	left.add_theme_constant_override("separation", int(round(UIKit.px(_lv(7.0, 4.0, 6.0)))))
	left.add_child(_build_instructions_panel())
	left.add_child(_build_challenge_panel())
	var left_spacer: Control = Control.new()
	left_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(left_spacer)

	var main: VBoxContainer = VBoxContainer.new()
	main.name = "MainColumn"
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", int(round(UIKit.px(
		3.0 if _tight() else (5.0 if _compact() else 7.0)))))
	main.add_child(_build_listening_board())
	main.add_child(_build_choices())
	if _portrait():
		# Portrait scrolls, so the two bands can stay independent and full width.
		main.add_child(_build_feedback())
		main.add_child(_build_footer())
	else:
		# One reserved band: verdict on the left, NEXT on the right. Keeping
		# NEXT in this row from the start means answering never reflows the page.
		var bottom: HBoxContainer = HBoxContainer.new()
		bottom.name = "BottomRow"
		bottom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bottom.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
		bottom.add_child(_build_feedback())
		bottom.add_child(_build_footer())
		main.add_child(bottom)

	if _portrait():
		row.add_child(main)
		row.add_child(left)
	else:
		row.add_child(left)
		row.add_child(_build_guide_flank())
		row.add_child(main)

	_refresh_item()
	return row


## Transparent layout reserver for the guide: the column of air beside the cards
## where the presentation viewport's Player3D rig stands. The holder draws
## nothing (the 3D spring shows through); its rect is what the avatar placement
## unprojects onto. Hidden when compact or portrait.
func _build_guide_flank() -> Control:
	var holder: Control = Control.new()
	holder.name = "GuideFlank"
	holder.custom_minimum_size = Vector2(UIKit.px(140.0), 0.0)
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.visible = _guide_should_show()
	return holder


# -----------------------------------------------------------------------------
# Instructions + Challenge (left)
# -----------------------------------------------------------------------------

func _build_instructions_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "InstructionsPanel"
	if _portrait():
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		# The shortest landscape band gives the instructions more width: fewer
		# wrapped lines is what keeps the whole activity inside 480 px.
		panel.custom_minimum_size = Vector2(
			UIKit.px(310.0 if _tight() else _lv(286.0, 250.0, 0.0)), 0.0)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.92), Color(0.16, 0.55, 0.52), 18)
	box.set_border_width_all(3)
	box.content_margin_left = UIKit.px(11.0)
	box.content_margin_right = UIKit.px(11.0)
	box.content_margin_top = UIKit.px(8.0)
	box.content_margin_bottom = UIKit.px(8.0)
	panel.add_theme_stylebox_override("panel", box)

	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	panel.add_child(column)

	var title_row: HBoxContainer = HBoxContainer.new()
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	title_row.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	column.add_child(title_row)
	var sprig_left: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_FOLIAGE,
		Vector2(UIKit.px(34.0), UIKit.px(18.0)))
	sprig_left.flip_h = true
	title_row.add_child(sprig_left)
	var title: Label = UIKit.display_label("Instructions:", 19, Color(0.08, 0.42, 0.40))
	title.name = "InstructionsTitle"
	title.add_theme_font_size_override("font_size", _fs(19, 14, 15))
	title.add_theme_constant_override("outline_size", 0)
	title_row.add_child(title)
	title_row.add_child(ArtLibrary.sprite(ArtLibrary.UI_FOLIAGE,
		Vector2(UIKit.px(34.0), UIKit.px(18.0))))

	for index: int in INSTRUCTIONS.size():
		column.add_child(_instruction_row(index + 1, INSTRUCTIONS[index],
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
	var side: float = maxf(UIKit.px(24.0), 22.0)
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
	number_label.add_theme_font_size_override("font_size", _fs(13, 10, 11))
	number_label.add_theme_constant_override("outline_size", 0)
	badge.add_child(number_label)
	row.add_child(badge)

	var label: Label = UIKit.body_medium_label(text, 14, true, true)
	label.name = "InstructionText%d" % number
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", _fs(14, 12, 13))
	label.add_theme_color_override("font_color", WQColors.INK)
	label.add_theme_constant_override("outline_size", 0)
	row.add_child(label)
	return row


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
	heading_row.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	column.add_child(heading_row)
	var heading: Label = UIKit.display_label("Challenge:", 16, WQColors.WOOD_DARK)
	heading.name = "ChallengeLabel"
	heading.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	heading.add_theme_constant_override("outline_size", 0)
	heading_row.add_child(heading)
	var leaf: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_FOLIAGE,
		Vector2(UIKit.px(30.0), UIKit.px(16.0)))
	leaf.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	heading_row.add_child(leaf)

	var text: Label = UIKit.body_medium_label(CHALLENGE_TEXT, 14, true, true)
	text.name = "ChallengeText"
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_font_size_override("font_size", _fs(14, 12, 13))
	text.add_theme_color_override("font_color", WQColors.INK)
	text.add_theme_constant_override("outline_size", 0)
	column.add_child(text)

	var hint: Label = UIKit.body_medium_label(CHALLENGE_HINT, 13, true, true)
	hint.name = "ChallengeHint"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", _fs(13, 11, 12))
	hint.add_theme_color_override("font_color", WQColors.INK_SOFT)
	hint.add_theme_constant_override("outline_size", 0)
	column.add_child(hint)
	return panel


# -----------------------------------------------------------------------------
# Listening board + sentence choices (main)
# -----------------------------------------------------------------------------

func _build_listening_board() -> Control:
	var board: PanelContainer = PanelContainer.new()
	board.name = "ListeningBoard"
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.add_theme_stylebox_override("panel", _wood_box())

	var inset: PanelContainer = PanelContainer.new()
	inset.name = "BoardInset"
	inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inset.add_theme_stylebox_override("panel", _board_inset_box())
	board.add_child(inset)

	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(
		3.0 if _tight() else (4.0 if _compact() else 6.0)))))
	inset.add_child(column)

	var prompt_plaque: PanelContainer = PanelContainer.new()
	prompt_plaque.name = "PromptPlaque"
	prompt_plaque.add_theme_stylebox_override("panel", _plaque_box(
		Color(1.0, 0.88, 0.44), Color(0.62, 0.40, 0.08), 10))
	var prompt_row: HBoxContainer = HBoxContainer.new()
	prompt_row.alignment = BoxContainer.ALIGNMENT_CENTER
	prompt_row.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	prompt_plaque.add_child(prompt_row)
	var prompt_side: float = UIKit.px(_lv(20.0, 16.0, 18.0))
	var prompt_icon: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_ACTIVITY_SOUND,
		Vector2(prompt_side, prompt_side))
	prompt_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prompt_row.add_child(prompt_icon)
	var prompt: Label = UIKit.display_label(
		"Listen to the word and choose the sentence that has the word:", 16, WQColors.WOOD_DARK)
	prompt.name = "PromptLabel"
	prompt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prompt.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	prompt.add_theme_constant_override("outline_size", 0)
	prompt_row.add_child(prompt)
	column.add_child(prompt_plaque)

	var target_row: HBoxContainer = HBoxContainer.new()
	target_row.name = "TargetRow"
	target_row.alignment = BoxContainer.ALIGNMENT_CENTER
	target_row.add_theme_constant_override("separation", int(round(UIKit.px(_lv(12.0, 6.0, 10.0)))))
	column.add_child(target_row)

	_speaker_button = Button.new()
	_speaker_button.name = "SpeakerButton"
	_speaker_button.focus_mode = Control.FOCUS_NONE
	_speaker_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_speaker_button.icon = ArtLibrary.UI_ACTIVITY_SOUND
	_speaker_button.expand_icon = true
	var speaker_side: float = maxf(UIKit.px(_lv(92.0, 80.0, 84.0)), 88.0)
	if _tight():
		speaker_side = 64.0
	elif _compact():
		speaker_side = 72.0
	_speaker_button.custom_minimum_size = Vector2(speaker_side, speaker_side)
	_speaker_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_speaker_button.tooltip_text = "Hear the word again"
	_speaker_button.add_theme_constant_override("icon_max_width",
		int(round(speaker_side * 0.62)))
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		_speaker_button.add_theme_stylebox_override(state, _speaker_box(state))
	_speaker_button.pressed.connect(_on_speaker_pressed)
	target_row.add_child(_speaker_button)

	var word_frame: PanelContainer = PanelContainer.new()
	word_frame.name = "TargetWordFrame"
	word_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var word_box: StyleBoxFlat = _flat_box(
		Color(1.0, 1.0, 0.97), Color(0.82, 0.56, 0.12), 14)
	word_box.set_border_width_all(3)
	word_box.content_margin_left = UIKit.px(_lv(12.0, 7.0, 10.0))
	word_box.content_margin_right = UIKit.px(_lv(12.0, 7.0, 10.0))
	word_box.content_margin_top = 0.0
	word_box.content_margin_bottom = UIKit.px(2.0)
	word_frame.add_theme_stylebox_override("panel", word_box)
	target_row.add_child(word_frame)

	_target_label = UIKit.display_label(_target_word(), 58, WQColors.INK)
	_target_label.name = "TargetWordLabel"
	_target_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_target_label.add_theme_font_size_override("font_size",
		34 if _tight() else (40 if _compact() else _fs(58, 46, 48)))
	_target_label.add_theme_constant_override("outline_size", 0)
	word_frame.add_child(_target_label)
	return board


func _build_choices() -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	column.name = "ChoicesColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(7.0))))
	for index: int in 3:
		column.add_child(_build_choice_card(index))
	return column


func _build_choice_card(index: int) -> Control:
	var letter: String = CHOICE_LETTERS[index]
	var button: Button = Button.new()
	button.name = "ChoiceCard_%s" % letter
	button.text = ""
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size = Vector2(0.0, _card_height())
	button.tooltip_text = "Choose sentence %s" % letter
	button.pressed.connect(_on_choice_pressed.bind(index))
	PressFeedback.attach(button, 18, false)

	var margin: MarginContainer = MarginContainer.new()
	margin.name = "ChoiceMargin"
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(margin)
	margin.add_theme_constant_override("margin_left", int(round(UIKit.px(_lv(12.0, 7.0, 10.0)))))
	margin.add_theme_constant_override("margin_right", int(round(UIKit.px(_lv(12.0, 7.0, 10.0)))))
	margin.add_theme_constant_override("margin_top", int(round(UIKit.px(_lv(5.0, 2.0, 4.0)))))
	margin.add_theme_constant_override("margin_bottom", int(round(UIKit.px(_lv(5.0, 2.0, 4.0)))))
	button.add_child(margin)

	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", int(round(UIKit.px(_lv(10.0, 6.0, 8.0)))))
	margin.add_child(row)

	var badge: PanelContainer = PanelContainer.new()
	badge.name = "ChoiceBadge_%s" % letter
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var badge_side: float = 34.0 if _tight() else maxf(UIKit.px(48.0), 44.0)
	badge.custom_minimum_size = Vector2(badge_side, badge_side)
	var badge_colour: Color = CHOICE_COLORS[index]
	var badge_box: StyleBoxFlat = _flat_box(badge_colour, badge_colour.darkened(0.30),
		int(round(badge_side * 0.5)))
	badge_box.set_border_width_all(3)
	badge.add_theme_stylebox_override("panel", badge_box)
	var badge_label: Label = UIKit.display_label(letter, 24, Color(1.0, 0.99, 0.94))
	badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge_label.add_theme_font_size_override("font_size",
		15 if _tight() else _fs(24, 18, 20))
	badge_label.add_theme_constant_override("outline_size", 0)
	badge.add_child(badge_label)
	row.add_child(badge)

	var sentence: Label = UIKit.body_medium_label("", 21, true, true)
	sentence.name = "ChoiceSentence_%s" % letter
	sentence.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sentence.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sentence.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sentence.add_theme_font_size_override("font_size",
		14 if _tight() else (16 if _compact() else _fs(21, 18, 19)))
	sentence.add_theme_color_override("font_color", WQColors.INK)
	sentence.add_theme_constant_override("outline_size", 0)
	row.add_child(sentence)

	var status: Label = UIKit.display_label("", 14, WQColors.GREEN_DEEP)
	status.name = "ChoiceStatus_%s" % letter
	status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	status.add_theme_font_size_override("font_size",
		11 if _tight() else (12 if _compact() else _fs(14, 12, 13)))
	status.add_theme_constant_override("outline_size", 0)
	row.add_child(status)

	_choice_buttons.append(button)
	_choice_status.append(status)
	return button


func _build_feedback() -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	column.name = "FeedbackColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 0)

	# A reserved verdict banner: its height never changes, so a message can
	# never push the answer row or NEXT out of the viewport.
	_feedback_banner = PanelContainer.new()
	_feedback_banner.name = "FeedbackBanner"
	_feedback_banner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_feedback_banner.custom_minimum_size = Vector2(0.0, _feedback_height())
	_feedback_banner.add_theme_stylebox_override("panel", _feedback_box("idle"))
	column.add_child(_feedback_banner)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	_feedback_banner.add_child(row)

	_feedback_glyph = FeedbackGlyph.new()
	_feedback_glyph.name = "FeedbackGlyph"
	var glyph_side: float = 22.0 if _tight() else 26.0
	_feedback_glyph.custom_minimum_size = Vector2(glyph_side, glyph_side)
	_feedback_glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_feedback_glyph)

	var text_column: VBoxContainer = VBoxContainer.new()
	text_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_column.alignment = BoxContainer.ALIGNMENT_CENTER
	text_column.add_theme_constant_override("separation", 0)
	row.add_child(text_column)

	_feedback_label = UIKit.body_medium_label("", 20, true, true)
	_feedback_label.name = "FeedbackLabel"
	_feedback_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_label.add_theme_font_size_override("font_size",
		13 if _tight() else (15 if _compact() else _fs(20, 17, 18)))
	_feedback_label.add_theme_color_override("font_color", WQColors.INK)
	_feedback_label.add_theme_constant_override("outline_size", 0)
	text_column.add_child(_feedback_label)

	_read_aloud_label = UIKit.body_medium_label("", 15, true, true)
	_read_aloud_label.name = "ReadAloudLabel"
	_read_aloud_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_read_aloud_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_read_aloud_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_read_aloud_label.add_theme_font_size_override("font_size",
		11 if _tight() else (12 if _compact() else _fs(15, 13, 14)))
	_read_aloud_label.add_theme_color_override("font_color", WQColors.GREEN_DEEP)
	_read_aloud_label.add_theme_constant_override("outline_size", 0)
	text_column.add_child(_read_aloud_label)
	return column


## Banner surface per verdict. Idle is fully transparent but keeps its rect.
func _feedback_box(kind: String) -> StyleBoxFlat:
	var fill: Color = Color(1.0, 0.99, 0.94, 0.0)
	var edge: Color = Color(0.0, 0.0, 0.0, 0.0)
	if kind == "correct":
		fill = Color(0.84, 0.96, 0.87)
		edge = WQColors.GREEN_DEEP
	elif kind == "wrong":
		fill = Color(1.0, 0.86, 0.88)
		edge = WQColors.CORAL_EDGE
	var box: StyleBoxFlat = _flat_box(fill, edge, 12)
	box.set_border_width_all(0 if kind == "idle" else 3)
	box.content_margin_left = UIKit.px(8.0)
	box.content_margin_right = UIKit.px(8.0)
	box.content_margin_top = UIKit.px(3.0)
	box.content_margin_bottom = UIKit.px(3.0)
	return box


func _build_footer() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "Footer"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))

	var item_plaque: PanelContainer = PanelContainer.new()
	item_plaque.name = "ItemPlaque"
	item_plaque.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	item_plaque.add_theme_stylebox_override("panel", _plaque_box(
		Color(1.0, 0.98, 0.90), Color(0.72, 0.50, 0.20), 12))
	var item_label: Label = UIKit.display_label(_item_text(), 16, WQColors.WOOD_DARK)
	item_label.name = "ItemLabel"
	item_label.add_theme_font_size_override("font_size", _fs(16, 12, 14))
	item_label.add_theme_constant_override("outline_size", 0)
	item_plaque.add_child(item_label)
	row.add_child(item_plaque)

	var bar: ProgressBar = ProgressBar.new()
	bar.name = "ProgressBar"
	bar.show_percentage = false
	bar.max_value = TOTAL_ITEMS
	bar.value = stars
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.custom_minimum_size = Vector2(UIKit.px(130.0), UIKit.px(14.0))
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var background: StyleBoxFlat = _flat_box(
		Color(0.93, 0.88, 0.74), Color(0.62, 0.40, 0.10, 0.55), 7)
	background.set_border_width_all(1)
	var fill: StyleBoxFlat = _flat_box(
		Color(0.38, 0.68, 0.30), Color(0.20, 0.45, 0.16), 7)
	bar.add_theme_stylebox_override("background", background)
	bar.add_theme_stylebox_override("fill", fill)
	_progress_bar = bar
	row.add_child(bar)

	_audio_status = UIKit.body_medium_label("", 13, true, true)
	_audio_status.name = "AudioStatus"
	_audio_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_audio_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_audio_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_audio_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_audio_status.add_theme_font_size_override("font_size", _fs(13, 11, 12))
	_audio_status.add_theme_color_override("font_color", Color(1.0, 0.98, 0.90))
	_audio_status.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	_audio_status.add_theme_constant_override("outline_size", 2)
	row.add_child(_audio_status)

	_next_button = _pill_button("NEXT", true, Vector2(180.0, 88.0))
	_next_button.name = "NextButton"
	# The 88 px touch floor is a design-space floor: keep it even when UIKit
	# scales the rest of the page down on a smaller window (Activity 1 does the same).
	_next_button.custom_minimum_size.y = 88.0
	if _compact():
		# Shares the reserved bottom band with the verdict; never reflows the
		# layout when it appears.
		_next_button.custom_minimum_size = Vector2(UIKit.px(150.0), _bottom_height())
	_next_button.add_theme_font_size_override("font_size",
		14 if _tight() else _fs(20, 16, 17))
	_next_button.visible = false
	_next_button.pressed.connect(_on_next_pressed)
	row.add_child(_next_button)

	if _compact():
		item_plaque.visible = false
	if not _portrait():
		# The header already carries the star counter and the 20-seed meter;
		# the landscape bottom band is reserved for verdict + action.
		bar.visible = false
		_audio_status.visible = false
	return row


func _item_text() -> String:
	if completed:
		return "Item %d of %d" % [TOTAL_ITEMS, TOTAL_ITEMS]
	return "Item %d of %d" % [clampi(item_index + 1, 1, TOTAL_ITEMS), TOTAL_ITEMS]


# -----------------------------------------------------------------------------
# Item rendering
# -----------------------------------------------------------------------------

func _refresh_item() -> void:
	var item: Dictionary = _current_item()
	if item.is_empty():
		return
	_target_label.text = str(item.get("spoken", ""))
	var choices: Array = item.get("choices", []) as Array
	for index: int in mini(choices.size(), _choice_buttons.size()):
		var sentence: Label = _choice_buttons[index].find_child(
			"ChoiceSentence_%s" % CHOICE_LETTERS[index], true, false) as Label
		if sentence != null:
			sentence.text = str(choices[index])
	_refresh_choice_styles()
	if _next_button != null and is_instance_valid(_next_button):
		_next_button.visible = answered
		if answered:
			_next_button.text = "FINISH" if item_index >= TOTAL_ITEMS - 1 else "NEXT"
	if _audio_status != null and is_instance_valid(_audio_status) and last_audio_request.is_empty():
		_audio_status.text = "Tap the speaker to hear the word again."
	_set_feedback("", false)


## Repaints the three cards from the current answer state. A wrong card is
## locked (never removed) and the answer is never revealed by colour.
func _refresh_choice_styles() -> void:
	for index: int in _choice_buttons.size():
		var button: Button = _choice_buttons[index]
		if button == null or not is_instance_valid(button):
			continue
		var is_correct_card: bool = answered and index == selected_index and last_correct
		var is_wrong: bool = _wrong_choices.has(index)
		var is_dimmed: bool = answered and not is_correct_card
		for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			button.add_theme_stylebox_override(state,
				_choice_box(index, state, is_correct_card, is_wrong, is_dimmed))
		button.disabled = answered or is_wrong
		button.mouse_default_cursor_shape = Control.CURSOR_ARROW if button.disabled \
			else Control.CURSOR_POINTING_HAND
		var status: Label = _choice_status[index]
		if status == null or not is_instance_valid(status):
			continue
		if is_correct_card:
			status.text = "FOUND IT!"
			status.add_theme_color_override("font_color", WQColors.GREEN_DEEP)
		elif is_wrong and not answered:
			status.text = "TRY AGAIN"
			status.add_theme_color_override("font_color", Color(0.72, 0.18, 0.16))
		else:
			# Once the item is solved, an earlier wrong card must not keep
			# shouting TRY AGAIN beside the correct verdict.
			status.text = ""


func _choice_box(index: int, state: String, is_correct_card: bool,
		is_wrong: bool, is_dimmed: bool) -> StyleBoxFlat:
	var face: Color = Color(1.0, 0.98, 0.90)
	var edge: Color = Color(0.62, 0.40, 0.16)
	var border: int = 4
	if state == "hover" and not is_dimmed and not is_wrong:
		face = Color(1.0, 0.99, 0.94)
		edge = Color(0.72, 0.50, 0.20)
	elif state == "pressed" or state == "hover_pressed":
		face = Color(0.97, 0.92, 0.80)
	if is_correct_card:
		face = Color(0.86, 0.96, 0.80)
		edge = Color(0.20, 0.52, 0.20)
		border = 5
	elif is_wrong:
		face = Color(1.0, 0.88, 0.88)
		edge = Color(0.72, 0.20, 0.20)
		border = 5
	elif is_dimmed:
		face = face.lerp(Color(0.90, 0.88, 0.82), 0.45)
		edge = edge.lerp(Color(0.60, 0.55, 0.48), 0.45)
	var box: StyleBoxFlat = _flat_box(face, edge, 18)
	box.set_border_width_all(border)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.18)
	box.shadow_size = 4
	box.shadow_offset = Vector2(0.0, 3.0)
	return box


# -----------------------------------------------------------------------------
# Answering
# -----------------------------------------------------------------------------

func _on_speaker_pressed() -> void:
	speaker_press_count += 1
	_speak_target()


func _on_choice_pressed(index: int) -> void:
	if completed or answered or items.is_empty():
		return
	if _wrong_choices.has(index):
		return
	choice_press_count += 1
	attempts_total += 1
	attempts_by_item[item_index] = int(attempts_by_item.get(item_index, 0)) + 1
	var item: Dictionary = _current_item()
	if item.is_empty():
		return
	var answer_index: int = int(item.get("answer_index", -1))
	selected_index = index
	if index == answer_index:
		last_correct = true
		answered = true
		if not awarded_items.has(item_index):
			awarded_items[item_index] = true
			stars += 1
		Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
		_set_feedback("Excellent! You found the word!", true)
		if _read_aloud_label != null and is_instance_valid(_read_aloud_label):
			_read_aloud_label.text = "Now read the sentence aloud, then tap NEXT."
		_refresh_choice_styles()
		_refresh_progress()
		if _next_button != null and is_instance_valid(_next_button):
			_next_button.visible = true
			_next_button.text = "FINISH" if item_index >= TOTAL_ITEMS - 1 else "NEXT"
	else:
		last_correct = false
		_wrong_choices[index] = true
		if not missed_items.has(item_index):
			missed_items.append(item_index)
		var target: String = str(item.get("spoken", ""))
		if not target.is_empty() and not missed.has(target):
			missed.append(target)
		Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
		_set_feedback("Not quite! Listen carefully and try again.", false)
		_refresh_choice_styles()


## Paints the reserved verdict banner. Colour, icon and text always change
## together, so correctness never depends on hue alone.
func _set_feedback(text: String, positive: bool) -> void:
	var kind: String = "idle"
	if not text.is_empty():
		kind = "correct" if positive else "wrong"
	if _feedback_banner != null and is_instance_valid(_feedback_banner):
		_feedback_banner.add_theme_stylebox_override("panel", _feedback_box(kind))
	if _feedback_glyph != null and is_instance_valid(_feedback_glyph):
		_feedback_glyph.set_state(positive, kind != "idle")
	if _feedback_label != null and is_instance_valid(_feedback_label):
		_feedback_label.text = text
		var ink: Color = WQColors.INK
		if kind == "correct":
			ink = WQColors.GREEN_DEEP
		elif kind == "wrong":
			ink = Color(0.72, 0.18, 0.16)
		_feedback_label.add_theme_color_override("font_color", ink)
	if not positive and _read_aloud_label != null and is_instance_valid(_read_aloud_label):
		_read_aloud_label.text = ""


func _on_next_pressed() -> void:
	if not answered or completed:
		return
	var frame: int = Engine.get_process_frames()
	if frame == _last_advance_frame:
		return
	_last_advance_frame = frame
	next_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if item_index >= TOTAL_ITEMS - 1:
		_finish()
		return
	item_index += 1
	answered = false
	selected_index = -1
	last_correct = false
	_wrong_choices.clear()
	_rebuild()


# -----------------------------------------------------------------------------
# Audio
# -----------------------------------------------------------------------------

func _speak_target_if_needed() -> void:
	if completed or items.is_empty():
		return
	var key: String = "item_%d" % item_index
	if _spoken_for_key == key:
		return
	_spoken_for_key = key
	auto_speak_count += 1
	_speak_target()


## The pronunciation source for one word. The recorded target-word bank wins
## (Zira WAV first, then the Joanna MP3 bank); otherwise a female-identifiable
## TTS voice is preferred so the five words still sound like one teacher. The
## plain TTS fallback exists only for platforms whose only voice has no gender
## metadata. Voice-off and mute report "none" instead of pretending to play.
func _voice_route(word: String) -> String:
	if not AudioManager.is_voice_enabled() or AudioManager.is_muted():
		return "none"
	# Prefer the project's target-word bank: the same Zira recordings LEARN and
	# PLAY use. TTS is outside Godot's mixer and varies by device, so it is the
	# fallback, not the first choice for a word that already has a recording.
	if Session1Audio.has_simulate_word(word) or Session1Audio.has_word(word):
		return "recording"
	if WordTrailAudio.can_speak_female_word(word):
		return "female_tts"
	if WordTrailAudio.can_speak_word(word):
		return "tts"
	return "none"


## Speaks the current target word. Every route stops the previous utterance
## first (WordTrailAudio does this internally), so rapid replays and question
## changes can never overlap.
func _speak_target() -> void:
	var word: String = _target_word()
	if word.is_empty() or completed:
		return
	last_audio_request = word
	last_voice_route = _voice_route(word)
	match last_voice_route:
		"recording":
			if Session1Audio.has_simulate_word(word):
				last_audio_ok = Session1Audio.play_simulate_word(word)
			else:
				last_audio_ok = WordTrailAudio.speak_word(word)
		"female_tts":
			last_audio_ok = WordTrailAudio.speak_female_word(word)
		"tts":
			last_audio_ok = WordTrailAudio.speak_word(word)
		_:
			WordTrailAudio.stop()
			last_audio_ok = false
	if _audio_status != null and is_instance_valid(_audio_status):
		if last_audio_ok:
			_audio_status.text = "Listen: %s" % word.to_upper()
		else:
			_audio_status.text = "Voice is not available here. Read the word aloud!"
	if last_audio_ok:
		_pulse_speaker()


## A short scale pulse on the speaker, the visible half of "the audio played".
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


# -----------------------------------------------------------------------------
# Completion
# -----------------------------------------------------------------------------

## Records the finished EXPLORE step through the canonical word-trail record.
## Step completion alone never calls record_attempt(), so it cannot award
## location stars, complete Libuacan or unlock School.
func _finish() -> void:
	completed = true
	answered = false
	if not completion_recorded:
		completion_recorded = true
		GameState.record_word_trail_step(LOCATION_ID, STEP_ID, stars, TOTAL_ITEMS,
			missed.duplicate())
		Session1Audio.play_sfx(Session1Audio.KEY_COMPLETE)
	_rebuild()


func _build_completion() -> Control:
	var centre: CenterContainer = CenterContainer.new()
	centre.name = "CompletionCentre"
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centre.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var panel: PanelContainer = PanelContainer.new()
	panel.name = "CompletionPanel"
	panel.custom_minimum_size = Vector2(UIKit.px(600.0), 0.0)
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
	_completion_panel = panel

	# Drawn behind the content, inside the panel's content rect. EXPAND_IGNORE_SIZE
	# keeps the big texture from inflating the panel's minimum size.
	var burst: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_STARBURST,
		Vector2(UIKit.px(420.0), UIKit.px(420.0)))
	burst.name = "CompletionBurst"
	burst.mouse_filter = Control.MOUSE_FILTER_IGNORE
	burst.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	burst.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	burst.modulate = Color(1.0, 1.0, 1.0, 0.45)
	panel.add_child(burst)

	var column: VBoxContainer = VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	panel.add_child(column)

	var stars_row: HBoxContainer = HBoxContainer.new()
	stars_row.name = "CompletionStars"
	stars_row.alignment = BoxContainer.ALIGNMENT_CENTER
	stars_row.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	column.add_child(stars_row)
	for index: int in 3:
		var star: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_STAR,
			Vector2(UIKit.px(54.0 - float(index) * 6.0), UIKit.px(54.0 - float(index) * 6.0)))
		star.name = "CompletionStar%d" % index
		stars_row.add_child(star)

	var activity: Label = UIKit.display_label(ACTIVITY_TITLE.to_upper(), 17, WQColors.WOOD_DARK)
	activity.name = "CompletionActivityTitle"
	activity.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	activity.add_theme_font_size_override("font_size", _fs(17, 13, 14))
	activity.add_theme_constant_override("outline_size", 0)
	column.add_child(activity)

	var title: Label = UIKit.display_label("LIBUACAN WORD HUNT COMPLETE!", 36, WQColors.GREEN_DEEP)
	title.name = "CompletionTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", _fs(36, 26, 29))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)

	var score: Label = UIKit.display_label("%d / %d sentences found!" % [stars, TOTAL_ITEMS],
		24, WQColors.WOOD_DARK)
	score.name = "CompletionScore"
	score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score.add_theme_font_size_override("font_size", _fs(24, 18, 20))
	score.add_theme_constant_override("outline_size", 0)
	column.add_child(score)

	var stats: Label = UIKit.body_medium_label(
		"Correct answers: %d / %d     Total tries: %d" % [stars, TOTAL_ITEMS, attempts_total],
		15, true, true)
	stats.name = "CompletionStats"
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats.add_theme_font_size_override("font_size", _fs(15, 12, 13))
	stats.add_theme_color_override("font_color", WQColors.INK_SOFT)
	stats.add_theme_constant_override("outline_size", 0)
	column.add_child(stats)

	var words: HBoxContainer = HBoxContainer.new()
	words.name = "CompletionWords"
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	column.add_child(words)
	for word: String in TARGET_WORDS:
		words.add_child(_word_chip(word, "CompletionChip_%s" % word,
			WORD_COLORS.get(word, Color(1.0, 0.88, 0.44)) as Color,
			Color(0.45, 0.30, 0.08)))

	var message: Label = UIKit.body_medium_label(
		"Wonderful work, Word Explorer! You found the hidden words throughout Libuacan Cold Spring!",
		17, true, true)
	message.name = "CompletionMessage"
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.add_theme_font_size_override("font_size", _fs(17, 14, 15))
	message.add_theme_color_override("font_color", WQColors.INK_SOFT)
	message.add_theme_constant_override("outline_size", 0)
	column.add_child(message)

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

	var back: Button = _pill_button("BACK TO LIBUACAN", true, Vector2(210.0, 56.0))
	back.name = "BackToLibuacanButton"
	back.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	back.pressed.connect(_on_back_pressed)
	buttons.add_child(back)
	return centre


## A small celebration: the three stars pop in one after another. Pivots are
## resolved after the container has laid them out.
func _animate_completion() -> void:
	if _completion_panel == null or not is_instance_valid(_completion_panel):
		return
	await get_tree().process_frame
	if not is_inside_tree():
		return
	var stars_row: Node = _completion_panel.find_child("CompletionStars", true, false)
	if stars_row == null:
		return
	var order: int = 0
	for child: Node in stars_row.get_children():
		var star: TextureRect = child as TextureRect
		if star == null:
			continue
		star.pivot_offset = star.size * 0.5
		star.scale = Vector2(0.4, 0.4)
		star.modulate = Color(1, 1, 1, 0)
		var tween: Tween = create_tween()
		tween.tween_interval(0.10 * float(order))
		tween.tween_property(star, "scale", Vector2.ONE, 0.22) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(star, "modulate", Color.WHITE, 0.18)
		order += 1


func _on_practice_again_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	item_index = 0
	answered = false
	completed = false
	completion_recorded = false
	stars = 0
	attempts_total = 0
	missed.clear()
	missed_items.clear()
	selected_index = -1
	last_correct = false
	choice_press_count = 0
	speaker_press_count = 0
	next_press_count = 0
	home_press_count = 0
	attempts_by_item.clear()
	awarded_items.clear()
	_wrong_choices.clear()
	_spoken_for_key = ""
	last_audio_request = ""
	last_voice_route = ""
	auto_speak_count = 0
	_last_advance_frame = -1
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
		"The Libuacan story hunt could not be read. Please go back and try again.",
		16, true, true)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", _fs(16, 13, 14))
	body.add_theme_color_override("font_color", WQColors.INK_SOFT)
	body.add_theme_constant_override("outline_size", 0)
	column.add_child(body)

	var back: Button = _pill_button("BACK TO LIBUACAN", true, Vector2(200.0, 52.0))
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
		maxf(UIKit.px(min_size.x), 88.0), maxf(UIKit.px(min_size.y), 88.0))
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


func _word_chip(word: String, node_name: String, fill: Color, edge: Color) -> Control:
	var chip: PanelContainer = PanelContainer.new()
	chip.name = node_name
	chip.custom_minimum_size = Vector2(UIKit.px(72.0), UIKit.px(38.0))
	var chip_box: StyleBoxFlat = _flat_box(fill, edge, 11)
	chip_box.set_border_width_all(2)
	chip.add_theme_stylebox_override("panel", chip_box)
	var label: Label = UIKit.display_label(word, 19, WQColors.INK)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", _fs(19, 15, 16))
	label.add_theme_constant_override("outline_size", 0)
	chip.add_child(label)
	return chip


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
	box.set_border_width_all(3 if _compact() else 4)
	box.content_margin_left = UIKit.px(_lv(11.0, 6.0, 9.0))
	box.content_margin_right = UIKit.px(_lv(11.0, 6.0, 9.0))
	box.content_margin_top = UIKit.px(_lv(8.0, 4.0, 6.0))
	box.content_margin_bottom = UIKit.px(_lv(8.0, 4.0, 6.0))
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.26)
	box.shadow_size = 7
	box.shadow_offset = Vector2(0.0, 4.0)
	return box


## The lighter carved plank inset inside the main wooden board.
func _board_inset_box() -> StyleBoxFlat:
	var box: StyleBoxFlat = _flat_box(
		Color(0.67, 0.45, 0.23), Color(0.35, 0.20, 0.08), 14)
	box.set_border_width_all(2)
	box.content_margin_left = UIKit.px(_lv(8.0, 4.0, 6.0))
	box.content_margin_right = UIKit.px(_lv(8.0, 4.0, 6.0))
	box.content_margin_top = UIKit.px(_lv(7.0, 3.0, 5.0))
	box.content_margin_bottom = UIKit.px(_lv(7.0, 3.0, 5.0))
	return box


## Big blue round speaker, like Activity 1's reference control.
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
	var column: Control = find_child("PageColumn", true, false) as Control
	var content: float = column.get_combined_minimum_size().y if column != null else 0.0
	# Landscape has no ScrollContainer by design: the column's own size is the
	# space the composition had to fit into.
	var available: float = scroll.size.y if scroll != null \
		else (column.size.y if column != null else 0.0)
	layout_metrics = {
		"viewport": _layout_size(),
		"content_height": content,
		"available_height": available,
		"fits": content <= available + 1.0,
	}


# -----------------------------------------------------------------------------
# Small drawn widgets
# -----------------------------------------------------------------------------

## A drawn verdict disc: a check for success, a cross for retry. Drawn rather
## than typed so it cannot become a missing-glyph box on Android.
class FeedbackGlyph extends Control:
	var positive: bool = false
	var active: bool = false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func set_state(is_positive: bool, is_active: bool) -> void:
		positive = is_positive
		active = is_active
		queue_redraw()

	func _draw() -> void:
		if not active:
			return
		var side: float = minf(size.x, size.y)
		if side < 6.0:
			return
		var centre: Vector2 = size * 0.5
		var radius: float = side * 0.5
		draw_circle(centre, radius,
			Color(0.16, 0.46, 0.20) if positive else Color(0.72, 0.20, 0.20))
		var ink: Color = Color(1.0, 0.99, 0.94)
		var width: float = maxf(2.0, radius * 0.24)
		if positive:
			draw_polyline(PackedVector2Array([
				centre + Vector2(-radius * 0.45, 0.0),
				centre + Vector2(-radius * 0.10, radius * 0.35),
				centre + Vector2(radius * 0.50, -radius * 0.35),
			]), ink, width, true)
		else:
			draw_line(centre + Vector2(-radius * 0.35, -radius * 0.35),
				centre + Vector2(radius * 0.35, radius * 0.35), ink, width, true)
			draw_line(centre + Vector2(-radius * 0.35, radius * 0.35),
				centre + Vector2(radius * 0.35, -radius * 0.35), ink, width, true)


## The 20-item progress meter: one little segment per item -- green once
## completed, gold for the current one, cream for the rest.
class ProgressSeeds extends Control:
	var value: int = 1
	var total: int = 20
	var done: bool = false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func set_progress(current: int, count: int, finished: bool = false) -> void:
		value = current
		total = maxi(count, 1)
		done = finished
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
			# Higher-contrast than the original pastel ticks on the cream plaque.
			var colour: Color = Color(0.63, 0.52, 0.33)
			if done or index < value - 1:
				colour = Color(0.25, 0.48, 0.16)
			elif index == value - 1:
				top = 0.0
				height = h
				colour = Color(0.72, 0.47, 0.0)
			draw_rect(Rect2(x, top, maxf(segment, 1.0), height), colour, true)
