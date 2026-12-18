class_name SafeRoadExplore
extends Control
## Session 2 - ROAD / Activity 2 EXPLORE: The Safe Road Word Trail.
##
## Two five-item parts over the production 3D ROAD backdrop (Road3DPresentation):
## Part 1 listens and taps among THREE road signs; Part 2 reads a sentence, hears
## it, then finds the requested word among THREE signs. Choice arrays are in
## client order and answers come from the target.
##
## Every item allows at most TWO attempts:
##   attempt 1 correct -> first-try mastery, 1 point
##   attempt 1 wrong   -> gentle retry, no point, no reveal
##   attempt 2 correct -> 1 point, NOT first-try mastery
##   attempt 2 wrong   -> reveal, needs practice, 0 points
## NEXT unlocks once the item is resolved (correct or two failures) and its
## feedback audio has finished. Mastery is never claimed for finishing:
## "Words you know" counts unique words recognized without a final failure
## (goal 4 of 5) and "First try" counts words whose every appearance was
## first-attempt correct - the two are reported separately.
##
## Progress is stored additively in GameState.word_trail["road_activity2_explore"]
## plus the canonical step record. `missed` keeps its legacy meaning (any wrong
## attempt); `needs_practice` is the two-failure list.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")
const WordTrailAudio = preload("res://scripts/ui/word_trail_audio.gd")
const WQStyles = preload("res://scripts/ui/word_quest_styles.gd")
const WQColors = preload("res://resources/ui/theme/WordQuestColors.gd")
const WQType = preload("res://resources/ui/theme/WordQuestTypography.gd")

const WORD_TRAIL_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"
const SAVE_KEY: String = "road_activity2_explore"
const MAX_ATTEMPTS: int = 2
const MASTERY_GOAL: int = 4

const TARGETS: Array[String] = ["we", "can", "help", "said", "and"]
const TITLE_LINE_1: String = "THE SAFE ROAD"
const TITLE_LINE_2: String = "WORD TRAIL"
const DESTINATION_TEXT: String = "DESTINATION: ROAD"
const TITLE_BLUE: Color = Color(0.30, 0.62, 1.0)
const TITLE_ORANGE: Color = Color(1.0, 0.55, 0.12)

const INTRO_STEPS: Array[String] = [
	"1. Listen. Tap the word you hear.",
	"2. Read a sentence. Listen. Find the word.",
	"3. If you miss, you get one more try.",
	"4. Tap REPLAY to hear it again.",
]
const CHALLENGE: String = "Can you master 4 of 5 words?"
const REMINDER: String = "Listen carefully. You can do it!"
const INTRO_AUDIO_TEXT: String = (
	"Listen. Tap the word you hear. Read a sentence. Listen. Find the word. "
	+ "If you miss, you get one more try. Tap replay to hear it again.")

const SUCCESS_FIRST: String = "Great job! You found the word!"
const SUCCESS_SECOND: String = "Good try! You found it on try two!"
const RETRY_PART1: String = "Not quite. Listen again. One more try."
const RETRY_PART2: String = "Not quite. Read it again. One more try."
const REVEAL_TEMPLATE: String = "The correct word is %s. Good try!"
const REVEAL_SENTENCE_TEMPLATE: String = "The word is %s. %s"
const NO_VOICE: String = "No voice available - read the words yourself."
const STATUS_PART1: String = "Listen to the word, then tap a sign."
const STATUS_PART2: String = "Read the sentence, then tap the word."

## Exact client sequences. Choice arrays are in client order and answers come from the target.
const PART1: Array = [
	{"target": "we", "choices": ["we", "can", "help"]},
	{"target": "can", "choices": ["said", "can", "and"]},
	{"target": "help", "choices": ["help", "we", "said"]},
	{"target": "said", "choices": ["and", "help", "said"]},
	{"target": "and", "choices": ["can", "and", "we"]},
]
const PART2: Array = [
	{"sentence": "We can help.", "target": "we", "choices": ["we", "can", "help"]},
	{"sentence": "We can help.", "target": "can", "choices": ["help", "can", "we"]},
	{"sentence": "We can help.", "target": "help", "choices": ["can", "we", "help"]},
	{"sentence": "We can help and share.", "target": "and", "choices": ["we", "and", "can"]},
	{"sentence": "We said we can help.", "target": "said", "choices": ["help", "said", "and"]},
]

const WORD_COLORS: Dictionary = {
	"we": Color(1.0, 0.75, 0.38),
	"can": Color(0.55, 0.78, 0.95),
	"help": Color(1.0, 0.57, 0.52),
	"said": Color(0.60, 0.81, 0.52),
	"and": Color(0.76, 0.62, 0.92),
}

## Test hooks: suppress real navigation, and resolve each speech line on the
## next tick so a headless run never waits for a clip's real-time length.
static var suppress_navigation: bool = false
static var fast_audio: bool = false

var phase: String = "intro"
var item_index: int = 0
var part1_score: int = 0
var part2_score: int = 0
var score: int = 0
var answered: bool = false
var item_resolved: bool = false
var wrong_choice: String = ""
var wrong_choices: Array[String] = []
var attempts_by_item: Array[int] = []
var item_records: Array[Dictionary] = []
var first_attempt_correct: int = 0
var second_attempt_correct: int = 0
var incorrect_after_two: int = 0
var part1_first_try: int = 0
var part2_first_try: int = 0
var part1_second_try: int = 0
var part2_second_try: int = 0
var part1_incorrect: int = 0
var part2_incorrect: int = 0
var missed: Array[String] = []
var needs_practice: Array[String] = []
var practiced_words: Array[String] = []
var recognized_words: Array[String] = []
var completed: bool = false
var completion_recorded: bool = false
var home_press_count: int = 0
var next_press_count: int = 0
var last_audio_request: String = ""
var last_audio_ok: bool = false
var last_tapped: String = ""
var audio_log: Array[String] = []
## True once a spoken line could not sound (no recording and no female TTS).
## The written sentence and instruction stay visible; the UI says so honestly
## and the queue keeps moving so the learner is never blocked.
var voice_unavailable: bool = false

var _presentation: Road3DPresentation = null
var _status_label: Label = null
var _score_label: Label = null
var _practiced_label: Label = null
var _choice_buttons: Array[Button] = []
var _markers: Dictionary = {}

## Speech queue (one utterance at a time; see _tick_speech).
var _speech_queue: Array = []
var _speech_waiting: bool = false
var _speech_recorded: bool = false
var _speech_elapsed: float = 0.0
var _speech_grace: float = 0.0
var _speech_cap: float = 0.0
var _speech_saw_playing: bool = false
var _speech_gap_frames: int = 0
var _audio_busy: bool = false


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	_make_road_presentation()
	_ensure_item_slots()
	_rebuild()
	if not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)


func _exit_tree() -> void:
	_cancel_audio()


## Android can pause or back out with the activity still in the tree.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_cancel_audio()


func _process(delta: float) -> void:
	_tick_speech(delta)


func _on_viewport_resized() -> void:
	# A resize must not kill narration mid-word; the queue survives the rebuild.
	_rebuild(true)


# -----------------------------------------------------------------------------
# 3D road presentation (shared Road3DPresentation component; host wrappers only)
# -----------------------------------------------------------------------------

func _make_road_presentation() -> void:
	_presentation = Road3DPresentation.new()
	_presentation.name = "Road3DBackdrop"
	add_child(_presentation)
	_presentation.build()
	_hide_presentation_word_signs()


func _hide_presentation_word_signs() -> void:
	# The learner taps 2D choice signs; the five physical 3D word signs would
	# show a competing full word set, so they stay hidden (gestures still work).
	if _presentation == null:
		return
	for word: String in TARGETS:
		var holder: Node3D = _presentation.find_child(
			"WordSign_%s" % word, true, false) as Node3D
		if holder != null:
			holder.visible = false


func _sync_presentation() -> void:
	if _presentation == null:
		return
	# During gameplay the answer panel covers the walkers' feet line, leaving
	# only cut-off heads peeking over its top edge; the group shows on the
	# overview, the part transition and the completion tableau instead.
	var show_avatars: bool = not _portrait() and phase != "part1" and phase != "part2"
	_presentation.set_avatars_visible(show_avatars)
	_presentation.sync_backdrop()


func _presentation_point(word: String) -> void:
	if _presentation == null:
		return
	var sign_index: int = TARGETS.find(_normalise(word))
	if sign_index >= 0:
		_presentation.stop_for_word(sign_index)


# -----------------------------------------------------------------------------
# Layout helpers (tiers: at 1280x720 the compact tier is active, by design)
# -----------------------------------------------------------------------------

func _layout_size() -> Vector2:
	var view: Vector2 = get_viewport().get_visible_rect().size
	if view.length_squared() <= 1.0:
		view = UIKit.DESIGN_SIZE
	return view


func _portrait() -> bool:
	var view: Vector2 = _layout_size()
	return view.y > view.x


func _compact_landscape() -> bool:
	return not _portrait() and _layout_size().y <= 720.0


func _narrow_landscape() -> bool:
	return _compact_landscape() and _layout_size().x <= 900.0


func _lv(normal: float, compact: float, narrow: float) -> float:
	var value: float = normal
	if _narrow_landscape():
		value = narrow
	elif _compact_landscape():
		value = compact
	# Portrait keeps the 1280-wide canvas but grows it to ~1706 logical pixels tall.
	# Scaling the authored sizes up fills that canvas instead of stranding a tiny strip
	# of gameplay at the top with a large empty sky below.
	return value * (1.5 if _portrait() else 1.0)


func _fs(desktop: int, mobile: int) -> int:
	var view: Vector2 = _layout_size()
	var width: float = view.x
	var base: int = desktop
	if width < 1100.0:
		base = (maxi(mobile, int(round(float(desktop) * 0.95)))
			if width >= 900.0 else mobile)
	if _portrait():
		return mini(38, maxi(20, int(round(float(base) * 1.45))))
	if _compact_landscape():
		var ratio: float = clampf(minf(view.x / 1280.0, view.y / 720.0), 0.66, 1.0)
		if _narrow_landscape():
			ratio *= 0.84
		# Never below 20 px: Grade 3 text stays readable at every supported size.
		return maxi(20, int(round(float(base) * ratio)))
	return base


func _clear(preserve_audio: bool = false) -> void:
	if not preserve_audio:
		_cancel_audio()
	for child: Node in get_children():
		if child == _presentation:
			continue
		remove_child(child)
		child.queue_free()
	_status_label = null
	_score_label = null
	_practiced_label = null
	_choice_buttons.clear()
	_markers.clear()


func _rebuild(preserve_audio: bool = false) -> void:
	if not is_inside_tree():
		return
	_clear(preserve_audio)
	UIKit.begin(_layout_size())

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "PageScroll"
	UIKit.full_rect(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = (ScrollContainer.SCROLL_MODE_AUTO if _portrait()
		else ScrollContainer.SCROLL_MODE_DISABLED)
	add_child(scroll)
	var page: MarginContainer = MarginContainer.new()
	page.name = "Page"
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Full 5% horizontal safe inset (nothing interactive in the outer band);
	# the top keeps it too, while the bottom strip stays informational.
	var side: float = clampf(UIKit.safe_inset(_layout_size().x, true), 12.0, 64.0)
	var top: float = clampf(UIKit.safe_inset(_layout_size().y, false), 8.0, 36.0)
	page.add_theme_constant_override("margin_left", int(round(UIKit.px(side))))
	page.add_theme_constant_override("margin_right", int(round(UIKit.px(side))))
	page.add_theme_constant_override("margin_top", int(round(UIKit.px(top))))
	page.add_theme_constant_override("margin_bottom", int(round(UIKit.px(8.0))))
	scroll.add_child(page)
	var column: VBoxContainer = VBoxContainer.new()
	column.name = "PageColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	page.add_child(column)

	if _portrait():
		var top_spacer: Control = Control.new()
		top_spacer.name = "TopSpacer"
		top_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(top_spacer)

	if phase == "intro":
		column.add_child(_build_intro())
		var intro_spacer: Control = Control.new()
		intro_spacer.name = "IntroSpacer"
		intro_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		intro_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(intro_spacer)
		column.add_child(_build_progress_strip())
	elif phase == "part_transition":
		var top_fill: Control = Control.new()
		top_fill.name = "TransitionTopSpacer"
		top_fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
		top_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(top_fill)
		column.add_child(_build_part_transition())
		column.add_child(_build_progress_strip())
	elif phase == "complete":
		var top_fill: Control = Control.new()
		top_fill.name = "CompletionTopSpacer"
		top_fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
		top_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(top_fill)
		column.add_child(_build_completion())
		column.add_child(_build_progress_strip())
	else:
		column.add_child(_build_header())
		column.add_child(_build_stage())
		column.add_child(_build_answer_panel())
		column.add_child(_build_progress_strip())

	if _portrait():
		var bottom_spacer: Control = Control.new()
		bottom_spacer.name = "BottomSpacer"
		bottom_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		bottom_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(bottom_spacer)

	_sync_presentation()


func add_child_with_name(node: Node, node_name: String) -> void:
	node.name = node_name
	add_child(node)


# -----------------------------------------------------------------------------
# Shared chrome: title stack, progress strip
# -----------------------------------------------------------------------------

func _back_button() -> Button:
	var back: Button = _pill_button("BACK", false, Vector2(118.0, 88.0))
	back.name = "BackButton"
	back.pressed.connect(_on_home_pressed)
	return back


func _build_title_stack() -> Control:
	var stack: VBoxContainer = VBoxContainer.new()
	stack.name = "TitleStack"
	stack.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))

	var plaque: PanelContainer = PanelContainer.new()
	plaque.name = "DestinationPlaque"
	plaque.custom_minimum_size = Vector2(0.0, UIKit.px(_lv(44.0, 40.0, 36.0)))
	var plaque_style: StyleBoxFlat = WQStyles.flat(WQColors.WOOD_DARK, 10.0)
	plaque_style.border_color = Color(1.0, 0.86, 0.40)
	plaque_style.set_border_width_all(2)
	plaque_style.content_margin_left = UIKit.px(10.0)
	plaque_style.content_margin_right = UIKit.px(10.0)
	plaque_style.content_margin_top = UIKit.px(4.0)
	plaque_style.content_margin_bottom = UIKit.px(4.0)
	plaque.add_theme_stylebox_override("panel", plaque_style)
	var dest: Label = UIKit.display_label(DESTINATION_TEXT, 20, Color(1.0, 0.94, 0.76))
	dest.name = "DestinationLabel"
	dest.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dest.add_theme_font_size_override("font_size", _fs(20, 20))
	dest.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	dest.add_theme_constant_override("outline_size", 2)
	plaque.add_child(dest)
	stack.add_child(plaque)

	var sign: PanelContainer = PanelContainer.new()
	sign.name = "TitleSign"
	sign.custom_minimum_size = Vector2(
		UIKit.px(_lv(400.0, 344.0, 292.0)), UIKit.px(_lv(150.0, 132.0, 118.0)))
	sign.add_theme_stylebox_override("panel", WQStyles.wooden_sign_compact())
	var sign_col: VBoxContainer = VBoxContainer.new()
	sign_col.alignment = BoxContainer.ALIGNMENT_CENTER
	sign_col.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	sign.add_child(sign_col)
	var line1: Label = UIKit.display_label(TITLE_LINE_1, 36, TITLE_BLUE)
	line1.name = "ActivityTitle"
	line1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line1.add_theme_font_size_override("font_size", _fs(36, 36))
	line1.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	line1.add_theme_constant_override("outline_size", 4)
	sign_col.add_child(line1)
	var line2: Label = UIKit.display_label(TITLE_LINE_2, 36, TITLE_ORANGE)
	line2.name = "ActivityTitle2"
	line2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line2.add_theme_font_size_override("font_size", _fs(36, 36))
	line2.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	line2.add_theme_constant_override("outline_size", 4)
	sign_col.add_child(line2)
	stack.add_child(sign)
	return stack


func _build_progress_strip() -> Control:
	var strip: PanelContainer = PanelContainer.new()
	strip.name = "ProgressStrip"
	strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = WQStyles.card_soft()
	box.border_color = WQColors.WOOD_DARK
	box.set_border_width_all(3)
	box.content_margin_left = UIKit.px(12.0)
	box.content_margin_right = UIKit.px(12.0)
	box.content_margin_top = UIKit.px(_lv(8.0, 8.0, 6.0))
	box.content_margin_bottom = UIKit.px(_lv(8.0, 8.0, 6.0))
	strip.add_theme_stylebox_override("panel", box)
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "ProgressRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))
	strip.add_child(row)

	# Narrow landscape drops the redundant sign so the five word chips and the
	# counter still fit beside the safe margins.
	if not _narrow_landscape():
		var sign: PanelContainer = PanelContainer.new()
		sign.name = "ProgressSign"
		sign.custom_minimum_size = Vector2(UIKit.px(172.0), UIKit.px(72.0))
		sign.add_theme_stylebox_override("panel", WQStyles.wooden_sign_compact())
		var sign_label: Label = UIKit.display_label("YOUR WORDS", 24, Color(1.0, 0.94, 0.76))
		sign_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sign_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		sign_label.add_theme_font_size_override("font_size", _fs(24, 24))
		sign_label.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
		sign_label.add_theme_constant_override("outline_size", 2)
		sign.add_child(sign_label)
		row.add_child(sign)

	var markers: HBoxContainer = HBoxContainer.new()
	markers.name = "ProgressMarkers"
	markers.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	markers.alignment = BoxContainer.ALIGNMENT_CENTER
	markers.add_theme_constant_override("separation", int(round(UIKit.px(_lv(16.0, 12.0, 10.0)))))
	row.add_child(markers)
	for word: String in TARGETS:
		var marker: PanelContainer = PanelContainer.new()
		marker.name = "Marker_%s" % word
		marker.custom_minimum_size = Vector2(
			UIKit.px(_lv(132.0, 112.0, 92.0)), UIKit.px(_lv(72.0, 72.0, 68.0)))
		var word_label: Label = UIKit.display_label(word, 20, WQColors.INK)
		word_label.name = "MarkerLabel_%s" % word
		word_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		word_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		word_label.add_theme_font_size_override("font_size", _fs(20, 20))
		word_label.add_theme_constant_override("outline_size", 0)
		word_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
		marker.add_child(word_label)
		_markers[word] = marker
		_style_marker(word)
		markers.add_child(marker)

	var counter: PanelContainer = PanelContainer.new()
	counter.name = "PracticedPanel"
	counter.custom_minimum_size = Vector2(UIKit.px(210.0), UIKit.px(_lv(72.0, 72.0, 68.0)))
	counter.add_theme_stylebox_override("panel", WQStyles.wooden())
	var counter_col: VBoxContainer = VBoxContainer.new()
	counter_col.alignment = BoxContainer.ALIGNMENT_CENTER
	counter_col.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	counter.add_child(counter_col)
	var heading: Label = UIKit.display_label("WORDS PRACTICED:", 20, Color(1.0, 0.94, 0.76))
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", _fs(20, 20))
	heading.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	heading.add_theme_constant_override("outline_size", 2)
	counter_col.add_child(heading)
	_practiced_label = UIKit.display_label(
		"%d / %d" % [practiced_words.size(), TARGETS.size()], 32, Color(1.0, 0.98, 0.92))
	_practiced_label.name = "PracticedCount"
	_practiced_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_practiced_label.add_theme_font_size_override("font_size", _fs(32, 32))
	_practiced_label.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	_practiced_label.add_theme_constant_override("outline_size", 2)
	counter_col.add_child(_practiced_label)
	row.add_child(counter)
	return strip


## Never highlights the current target: in Part 1 the spoken word is the only
## clue, so a highlighted chip would be a readable answer.
func _style_marker(word: String) -> void:
	var marker: PanelContainer = _markers.get(word, null) as PanelContainer
	if marker == null or not is_instance_valid(marker):
		return
	var identity: Color = WORD_COLORS.get(word, WQColors.CREAM) as Color
	var fill: Color = identity
	var border: Color = WQColors.WOOD_DARK
	var border_width: int = 2
	var label_text: String = word
	if needs_practice.has(word):
		fill = WQColors.CORAL
		border = WQColors.CORAL_EDGE
		border_width = 4
		label_text = "%s !" % word
	elif practiced_words.has(word):
		fill = identity.lightened(0.35)
		border = WQColors.GREEN_DEEP
		border_width = 4
		label_text = "%s ✓" % word
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(36)
	marker.add_theme_stylebox_override("panel", style)
	var word_label: Label = marker.get_node("MarkerLabel_%s" % word) as Label
	if word_label != null:
		word_label.text = label_text


func _refresh_counter() -> void:
	if _practiced_label != null and is_instance_valid(_practiced_label):
		_practiced_label.text = "%d / %d" % [practiced_words.size(), TARGETS.size()]
	for word: String in TARGETS:
		_style_marker(word)


# -----------------------------------------------------------------------------
# Introduction (overview board over the 3D road)
# -----------------------------------------------------------------------------

func _build_intro() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "IntroPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", WQStyles.instruction())
	var row: BoxContainer = (VBoxContainer.new() if _portrait() else HBoxContainer.new())
	row.add_theme_constant_override("separation", int(round(UIKit.px(16.0))))
	panel.add_child(row)

	var title_col: VBoxContainer = VBoxContainer.new()
	title_col.name = "IntroTitleColumn"
	title_col.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	var back: Button = _back_button()
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	title_col.add_child(back)
	title_col.add_child(_build_title_stack())
	row.add_child(title_col)

	var details: VBoxContainer = VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	row.add_child(details)
	var heading: Label = UIKit.display_label("How to play", 32, WQColors.GREEN_DEEP)
	heading.name = "IntroHeading"
	heading.add_theme_font_size_override("font_size", _fs(32, 32))
	heading.add_theme_constant_override("outline_size", 0)
	details.add_child(heading)
	for step: String in INTRO_STEPS:
		details.add_child(_body(step, 24, WQColors.INK, "IntroStep", true))
	details.add_child(_body(CHALLENGE, 24, WQColors.GREEN_DEEP, "ChallengeText", true))
	details.add_child(_body(REMINDER, 24, WQColors.CORAL_EDGE, "ReminderText", true))
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.name = "IntroButtons"
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", int(round(UIKit.px(16.0))))
	details.add_child(buttons)
	# A speaker that only speaks: it never starts the activity or changes state.
	# Hidden when no female voice can sound, so it is never a dead control.
	if WordTrailAudio.can_speak_female_sentence(INTRO_AUDIO_TEXT):
		var listen: Button = _pill_button("LISTEN", false, Vector2(176.0, 88.0))
		listen.name = "IntroListenButton"
		listen.icon = ArtLibrary.UI_ACTIVITY_SOUND
		listen.add_theme_constant_override("icon_max_width", int(round(UIKit.px(28.0))))
		listen.add_theme_constant_override("h_separation", int(round(UIKit.px(8.0))))
		listen.pressed.connect(_on_intro_listen_pressed)
		buttons.add_child(listen)
	var start: Button = _pill_button("START EXPLORE", true, Vector2(230.0, 96.0))
	start.name = "StartButton"
	start.pressed.connect(_on_start_pressed)
	buttons.add_child(start)
	var status: Label = _body("", 20, WQColors.INK_SOFT, "IntroAudioStatus", true)
	details.add_child(status)
	return panel


func _on_intro_listen_pressed() -> void:
	_cancel_audio()
	var text: String = INTRO_AUDIO_TEXT
	audio_log.append(text)
	if not _speak_sentence_female(text):
		var status: Label = find_child("IntroAudioStatus", true, false) as Label
		if status != null:
			status.text = NO_VOICE


# -----------------------------------------------------------------------------
# Gameplay header, stage, answer row
# -----------------------------------------------------------------------------

func _build_header() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "TopRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))
	row.add_child(_back_button())
	row.add_child(_build_title_stack())

	var board: PanelContainer = PanelContainer.new()
	board.name = "PartBoard"
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.add_theme_stylebox_override("panel", WQStyles.instruction())
	var board_col: VBoxContainer = VBoxContainer.new()
	board_col.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	board.add_child(board_col)

	var top_row: HBoxContainer = HBoxContainer.new()
	top_row.name = "PartRow"
	top_row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	board_col.add_child(top_row)
	var pill: PanelContainer = PanelContainer.new()
	pill.name = "PartPill"
	var pill_style: StyleBoxFlat = WQStyles.flat(Color(0.18, 0.48, 0.24), 12.0)
	pill_style.content_margin_left = UIKit.px(14.0)
	pill_style.content_margin_right = UIKit.px(14.0)
	pill_style.content_margin_top = UIKit.px(8.0)
	pill_style.content_margin_bottom = UIKit.px(8.0)
	pill.add_theme_stylebox_override("panel", pill_style)
	var part_label: Label = UIKit.display_label(
		("PART %d" % _current_part()) if _narrow_landscape() else (
			"PART %d - %s" % [_current_part(),
			"LISTEN AND TAP" if _current_part() == 1 else "FIND THE WORD"]),
		28, Color(1.0, 0.98, 0.92))
	part_label.name = "PartLabel"
	part_label.add_theme_font_size_override("font_size", _fs(28, 28))
	part_label.add_theme_constant_override("outline_size", 0)
	pill.add_child(part_label)
	top_row.add_child(pill)

	var progress: Label = UIKit.display_label(
		"Word %d of %d" % [item_index + 1, _part_total()], 24, WQColors.INK_SOFT)
	progress.name = "ProgressText"
	progress.add_theme_font_size_override("font_size", _fs(24, 24))
	progress.add_theme_constant_override("outline_size", 0)
	progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	progress.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top_row.add_child(progress)

	var counter: PanelContainer = PanelContainer.new()
	counter.name = "ScorePanel"
	counter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var box: StyleBoxFlat = WQStyles.instruction()
	box.content_margin_top = UIKit.px(6.0)
	box.content_margin_bottom = UIKit.px(6.0)
	box.content_margin_left = UIKit.px(12.0)
	box.content_margin_right = UIKit.px(12.0)
	counter.add_theme_stylebox_override("panel", box)
	var score_label: Label = UIKit.display_label(
		"Score: %d / %d" % [_part_score(), _part_total()], 24, WQColors.GREEN_DEEP)
	score_label.name = "ScoreCount"
	score_label.add_theme_font_size_override("font_size", _fs(24, 24))
	score_label.add_theme_constant_override("outline_size", 0)
	_score_label = score_label
	counter.add_child(score_label)
	top_row.add_child(counter)

	if _current_part() == 1:
		var listen_prompt: Label = UIKit.body_medium_label(
			"Listen. Then tap the word you hear.", 24, true, true)
		listen_prompt.name = "InstructionText"
		listen_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		listen_prompt.add_theme_font_size_override("font_size", _fs(24, 24))
		listen_prompt.add_theme_color_override("font_color", WQColors.INK)
		listen_prompt.add_theme_constant_override("outline_size", 0)
		board_col.add_child(listen_prompt)
	else:
		var sentence: Label = UIKit.display_label(
			str(_item()["sentence"]), 40, Color(0.18, 0.42, 0.22))
		sentence.name = "SentenceText"
		sentence.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sentence.add_theme_font_size_override("font_size", _fs(40, 40))
		sentence.add_theme_constant_override("outline_size", 0)
		board_col.add_child(sentence)
		var request: Label = UIKit.display_label(
			_instruction_text(), 24, WQColors.INK)
		request.name = "RequestedWord"
		request.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		request.add_theme_font_size_override("font_size", _fs(24, 24))
		request.add_theme_constant_override("outline_size", 0)
		board_col.add_child(request)

	var attempt: Label = UIKit.display_label(_attempt_text(), 20, WQColors.INK_SOFT)
	attempt.name = "AttemptLabel"
	attempt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	attempt.add_theme_font_size_override("font_size", _fs(20, 20))
	attempt.add_theme_constant_override("outline_size", 0)
	board_col.add_child(attempt)

	row.add_child(board)
	return row


func _build_stage() -> Control:
	var stage: Control = Control.new()
	stage.name = "ExploreStage"
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.custom_minimum_size = Vector2(0.0, UIKit.px(_lv(200.0, 180.0, 132.0)))
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var center: CenterContainer = CenterContainer.new()
	center.name = "StageCenter"
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(center)
	stage.add_child(center)

	_choice_buttons.clear()
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "SignpostRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", int(round(UIKit.px(_lv(28.0, 20.0, 16.0)))))
	center.add_child(row)
	for choice: String in _choices():
		var button: Button = _choice_sign(choice)
		row.add_child(button)
		_choice_buttons.append(button)
	_repaint_choices()
	return stage


func _repaint_choices() -> void:
	# Rebuild-safe states: a resize after answering must not lose the paints.
	for button: Button in _choice_buttons:
		var word: String = _normalise(button.text)
		if item_resolved:
			if word == _normalise(_target()):
				_style_choice(button, "correct")
				_set_choice_mark(button, "✓")
			else:
				_style_choice(button, "disabled")
				if wrong_choices.has(word):
					_set_choice_mark(button, "✗")
		elif wrong_choices.has(word):
			_style_choice(button, "wrong")
			_set_choice_mark(button, "✗")
		else:
			_style_choice(button, "normal")
	_refresh_choices_enabled()


func _build_answer_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "AnswerPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	panel.add_theme_stylebox_override("panel", WQStyles.instruction())
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "ControlsRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))
	panel.add_child(row)

	var replay: Button = _pill_button("REPLAY", false, Vector2(176.0, 88.0))
	replay.name = "ReplayButton"
	replay.icon = ArtLibrary.UI_ACTIVITY_SOUND
	replay.add_theme_constant_override("icon_max_width", int(round(UIKit.px(28.0))))
	replay.add_theme_constant_override("h_separation", int(round(UIKit.px(8.0))))
	replay.disabled = item_resolved or _audio_busy
	replay.pressed.connect(_on_listen_pressed)
	row.add_child(replay)

	var feedback: PanelContainer = PanelContainer.new()
	feedback.name = "FeedbackPanel"
	feedback.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	feedback.size_flags_vertical = Control.SIZE_EXPAND_FILL
	feedback.custom_minimum_size = Vector2(0.0, UIKit.px(118.0))
	feedback.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	row.add_child(feedback)
	var state: Dictionary = _feedback_state()
	if bool(state.get("status", false)):
		_status_label = UIKit.body_medium_label(
			str(state["message"]), 24, true, true)
		_status_label.name = "AudioStatus"
		_status_label.add_theme_font_size_override("font_size", _fs(24, 24))
		_status_label.add_theme_color_override("font_color", WQColors.INK_SOFT)
		_status_label.add_theme_constant_override("outline_size", 0)
		_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		feedback.add_child(_status_label)
	else:
		feedback.add_theme_stylebox_override("panel",
			WQStyles.feedback(bool(state["success"])))
		feedback.add_child(_make_feedback_row(
			str(state["message"]), bool(state["success"]), bool(state["star"])))

	var next: Button = _pill_button("NEXT", true, Vector2(200.0, 96.0))
	next.name = "NextButton"
	next.disabled = not item_resolved or _audio_busy
	next.pressed.connect(_on_next_pressed)
	row.add_child(next)
	return panel


func _feedback_state() -> Dictionary:
	if item_resolved:
		if answered:
			var first: bool = _attempts(_global_index()) <= 1
			return {
				"message": SUCCESS_FIRST if first else SUCCESS_SECOND,
				"success": true, "star": first,
			}
		return {"message": _reveal_text(true), "success": false, "star": false}
	if not wrong_choices.is_empty():
		return {
			"message": RETRY_PART1 if _current_part() == 1 else RETRY_PART2,
			"success": false, "star": false,
		}
	return {
		"message": (NO_VOICE if voice_unavailable else (
			STATUS_PART1 if _current_part() == 1 else STATUS_PART2)),
		"success": false, "star": false, "status": true,
	}


func _make_feedback_row(message: String, success: bool, star: bool) -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "FeedbackRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	if star:
		var icon: TextureRect = TextureRect.new()
		icon.name = "FeedbackStar"
		icon.texture = ArtLibrary.UI_STAR
		icon.custom_minimum_size = Vector2(UIKit.px(36.0), UIKit.px(36.0))
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)
	row.add_child(_make_feedback_label(message, success))
	return row


func _make_feedback_label(message: String, success: bool) -> Label:
	var label: Label = UIKit.body_medium_label(message, 28, true, true)
	label.name = "Feedback"
	label.add_theme_font_size_override("font_size", _fs(28, 28))
	label.add_theme_color_override("font_color",
		WQColors.GREEN_DEEP if success else WQColors.CORAL_EDGE)
	label.add_theme_constant_override("outline_size", 0)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


# -----------------------------------------------------------------------------
# Part 1 completion transition
# -----------------------------------------------------------------------------

func _build_part_transition() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "PartTransitionPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", WQStyles.card_elevated())
	var column: VBoxContainer = VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	panel.add_child(column)
	var stars: HBoxContainer = UIKit.star_row(part1_score, 5, 32)
	stars.name = "PartTransitionStars"
	column.add_child(stars)
	var title: Label = UIKit.display_label("PART 1 COMPLETE!", 32, WQColors.GREEN_DEEP)
	title.name = "PartTransitionTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", _fs(32, 32))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)
	column.add_child(_body("Part 1 score: %d / %d" % [part1_score, PART1.size()],
		24, WQColors.INK, "PartTransitionScore"))
	column.add_child(_body("First try: %d / %d" % [part1_first_try, PART1.size()],
		20, WQColors.INK_SOFT, "PartTransitionFirstTry"))
	column.add_child(_body("Next: read the sentence, then find the word.",
		20, WQColors.INK_SOFT, "PartTransitionHint", true))
	var continue_button: Button = _pill_button("CONTINUE TO PART 2", true,
		Vector2(260.0, 96.0))
	continue_button.name = "ContinuePart2Button"
	continue_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	continue_button.pressed.connect(_on_continue_part2)
	column.add_child(continue_button)
	return panel


# -----------------------------------------------------------------------------
# Completion
# -----------------------------------------------------------------------------

func _build_completion() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "CompletionPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", WQStyles.card_elevated())
	var column: VBoxContainer = VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	panel.add_child(column)
	var stars: HBoxContainer = UIKit.star_row(_first_try_words().size(), 5, 36)
	stars.name = "CompletionStars"
	column.add_child(stars)
	var title: Label = UIKit.display_label("EXPLORE Complete!", 32, WQColors.GREEN_DEEP)
	title.name = "CompletionTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", _fs(32, 32))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)
	var mastery: Label = UIKit.display_label(
		"Words you know: %d / %d" % [_known_word_count(), TARGETS.size()],
		24, WQColors.INK)
	mastery.name = "CompletionMastery"
	mastery.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mastery.add_theme_font_size_override("font_size", _fs(24, 24))
	mastery.add_theme_constant_override("outline_size", 0)
	column.add_child(mastery)
	var first_try: Label = UIKit.display_label(
		"First try: %d / %d" % [_first_try_words().size(), TARGETS.size()],
		20, WQColors.INK_SOFT)
	first_try.name = "CompletionFirstTry"
	first_try.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	first_try.add_theme_font_size_override("font_size", _fs(20, 20))
	first_try.add_theme_constant_override("outline_size", 0)
	column.add_child(first_try)
	var goal: Label = UIKit.display_label(
		"GOAL MET! You know 4 or more words." if _mastery_goal_met()
		else "Keep practicing. You can do it!",
		20, WQColors.GREEN_DEEP if _mastery_goal_met() else WQColors.CORAL_EDGE)
	goal.name = "CompletionGoal"
	goal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	goal.add_theme_font_size_override("font_size", _fs(20, 20))
	goal.add_theme_constant_override("outline_size", 0)
	column.add_child(goal)
	var total: Label = UIKit.display_label(
		"Total score: %d / %d" % [score, PART1.size() + PART2.size()], 28, WQColors.INK)
	total.name = "CompletionScore"
	total.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	total.add_theme_font_size_override("font_size", _fs(28, 28))
	total.add_theme_constant_override("outline_size", 0)
	column.add_child(total)
	column.add_child(_body("Part 1 Score: %d / %d" % [part1_score, PART1.size()],
		24, WQColors.INK, "CompletionScorePart1"))
	column.add_child(_body("Part 2 Score: %d / %d" % [part2_score, PART2.size()],
		24, WQColors.INK, "CompletionScorePart2"))
	column.add_child(_body("Words to practice: %s" % (
		", ".join(needs_practice) if not needs_practice.is_empty() else "none"),
		24, WQColors.CORAL_EDGE, "MissedReview", true))
	column.add_child(_body("Great work! Keep listening and reading.",
		24, WQColors.GREEN_DEEP, "CompletionMessage", true))
	var back: Button = _pill_button("BACK TO ROAD", true, Vector2(230.0, 96.0))
	back.name = "BackToRoad"
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(_on_home_pressed)
	column.add_child(back)
	return panel


# -----------------------------------------------------------------------------
# Gameplay
# -----------------------------------------------------------------------------

func _current_part() -> int:
	# Phase is authoritative during gameplay; item_index is 0-based within each part.
	return 2 if phase == "part2" or phase == "complete" else 1


func _item() -> Dictionary:
	if _current_part() == 1:
		return PART1[clampi(item_index, 0, PART1.size() - 1)] as Dictionary
	return PART2[clampi(item_index, 0, PART2.size() - 1)] as Dictionary


func _choices() -> Array:
	return _item()["choices"] as Array


func _target() -> String:
	return str(_item()["target"])


func _instruction_text() -> String:
	return "Find the word %s." % _target()


func _part_score() -> int:
	return part1_score if _current_part() == 1 else part2_score


func _part_total() -> int:
	return PART1.size() if _current_part() == 1 else PART2.size()


func _normalise(value: String) -> String:
	return value.strip_edges().to_lower().trim_suffix(".").trim_suffix(",") \
		.trim_suffix("!").trim_suffix("?")


func _global_index() -> int:
	var part: int = _current_part()
	var local: int = clampi(item_index, 0,
		(PART1.size() if part == 1 else PART2.size()) - 1)
	return local if part == 1 else PART1.size() + local


func _ensure_item_slots() -> void:
	var total: int = PART1.size() + PART2.size()
	if attempts_by_item.size() != total:
		attempts_by_item.resize(total)
		attempts_by_item.fill(0)
	if item_records.size() != total:
		item_records.resize(total)
		for index: int in total:
			item_records[index] = {}


func _attempts(index: int) -> int:
	if index < 0 or index >= attempts_by_item.size():
		return 0
	return int(attempts_by_item[index])


func _set_attempts(index: int, value: int) -> void:
	_ensure_item_slots()
	if index >= 0 and index < attempts_by_item.size():
		attempts_by_item[index] = value


func _attempts_total() -> int:
	var total: int = 0
	for value: int in attempts_by_item:
		total += value
	return total


func _attempt_text() -> String:
	if item_resolved:
		return "CORRECT!" if answered else "ANSWER SHOWN"
	var current: int = mini(_attempts(_global_index()) + 1, MAX_ATTEMPTS)
	return "TRY %d OF %d" % [current, MAX_ATTEMPTS]


func _reset_item_state() -> void:
	answered = false
	item_resolved = false
	wrong_choice = ""
	wrong_choices.clear()


func _reset_run_state() -> void:
	score = 0
	part1_score = 0
	part2_score = 0
	first_attempt_correct = 0
	second_attempt_correct = 0
	incorrect_after_two = 0
	part1_first_try = 0
	part2_first_try = 0
	part1_second_try = 0
	part2_second_try = 0
	part1_incorrect = 0
	part2_incorrect = 0
	missed.clear()
	needs_practice.clear()
	practiced_words.clear()
	recognized_words.clear()
	voice_unavailable = false
	attempts_by_item.clear()
	item_records.clear()
	audio_log.clear()
	completed = false
	completion_recorded = false
	_ensure_item_slots()
	_reset_item_state()


func _on_start_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	phase = "part1"
	item_index = 0
	_reset_run_state()
	_rebuild()
	_play_current()


func _speak_word_female(word: String) -> bool:
	# Proven female-consistent pattern (LEARN and sibling activities): Zira
	# recording first, else fail-closed female-selected TTS. Never generic TTS.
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


func _speak_text(text: String, kind: String) -> bool:
	WordTrailAudio.stop()
	if kind == "word":
		return _speak_word_female(text)
	return _speak_sentence_female(text)


func _queue_speech(text: String, kind: String = "text") -> void:
	_speech_queue.append({"text": text, "kind": kind})


## Stops every speech backend and drops anything still queued.
func _cancel_audio() -> void:
	_speech_queue.clear()
	_speech_waiting = false
	_speech_gap_frames = 0
	_audio_busy = false
	Session1Audio.stop_voice()
	WordTrailAudio.stop()


## Runs the queued utterances one at a time, never overlapping, and releases
## NEXT once the last one finished (or could not sound at all).
func _tick_speech(delta: float) -> void:
	if _speech_gap_frames > 0:
		_speech_gap_frames -= 1
		return
	if _speech_waiting:
		_speech_elapsed += delta
		var playing: bool = _line_is_playing()
		if playing:
			_speech_saw_playing = true
		if fast_audio \
				or (_speech_saw_playing and not playing and _speech_elapsed >= _speech_grace) \
				or _speech_elapsed >= _speech_cap:
			_speech_waiting = false
			_speech_gap_frames = 3
		return
	if _speech_queue.is_empty():
		if _audio_busy:
			_audio_busy = false
			_on_audio_finished()
		return
	_start_speech_line(_speech_queue.pop_front() as Dictionary)


func _start_speech_line(line: Dictionary) -> void:
	var text: String = str(line.get("text", ""))
	var kind: String = str(line.get("kind", "text"))
	audio_log.append(text)
	last_audio_request = text
	_speech_recorded = (Session1Audio.has_simulate_word(text) if kind == "word"
		else Session1Audio.has_simulate_sentence(text))
	last_audio_ok = _speak_text(text, kind)
	_speech_waiting = last_audio_ok
	_speech_elapsed = 0.0
	_speech_saw_playing = false
	_speech_grace = 0.25 if _speech_recorded else 0.6
	var stream: AudioStream = null
	if _speech_recorded:
		stream = (Session1Audio.simulate_word_stream(text) if kind == "word"
			else Session1Audio.simulate_sentence_stream(text))
	_speech_cap = (maxf(1.5, stream.get_length() + 0.6) if stream != null
		else clampf(0.09 * float(text.length()) + 1.5, 1.5, 7.0))
	if not last_audio_ok:
		# Honest fallback: nothing sounded, so say so instead of pretending.
		# A 3-frame gap keeps the sequence (and therefore NEXT) moving.
		voice_unavailable = true
		if _status_label != null and is_instance_valid(_status_label):
			_status_label.text = NO_VOICE
		_speech_gap_frames = 3


func _line_is_playing() -> bool:
	if _speech_recorded:
		return AudioManager.is_voice_playing()
	return WordTrailAudio.is_tts_speaking()


func _on_audio_finished() -> void:
	_refresh_controls()
	_refresh_attempt_line()


func _play_current() -> void:
	_cancel_audio()
	_audio_busy = true
	if _current_part() == 2:
		_queue_speech(str(_item()["sentence"]), "text")
		_queue_speech(_instruction_text(), "text")
	else:
		_queue_speech(_target(), "word")
	_tick_speech(0.0)


## Plays one or more feedback lines (stops the prompt first).
func _play_speech(lines: Array) -> void:
	_cancel_audio()
	_audio_busy = true
	for line: String in lines:
		_queue_speech(line, "text")
	_tick_speech(0.0)


func _on_listen_pressed() -> void:
	if completed or item_resolved or phase not in ["part1", "part2"]:
		return
	_play_current()


func _record_miss(word: String) -> void:
	var normalised: String = _normalise(word)
	for existing: String in missed:
		if _normalise(existing) == normalised:
			return
	missed.append(normalised)


func _record_needs_practice(word: String) -> void:
	var normalised: String = _normalise(word)
	if not needs_practice.has(normalised):
		needs_practice.append(normalised)


func _record_recognized(word: String) -> void:
	var normalised: String = _normalise(word)
	if not recognized_words.has(normalised):
		recognized_words.append(normalised)


func _record_practiced(word: String) -> void:
	var normalised: String = _normalise(word)
	if not practiced_words.has(normalised):
		practiced_words.append(normalised)
	_refresh_counter()


func _record_item(index: int, attempts: int, correct: bool) -> void:
	_ensure_item_slots()
	if index < 0 or index >= item_records.size():
		return
	var part: int = 1 if index < PART1.size() else 2
	var local: int = index if part == 1 else index - PART1.size()
	var data: Dictionary = ((PART1[local] as Dictionary) if part == 1
		else (PART2[local] as Dictionary))
	item_records[index] = {
		"part": part,
		"index": local,
		"word": _normalise(str(data.get("target", ""))),
		"attempts": attempts,
		"correct": correct,
		"first_try": correct and attempts == 1,
		"outcome": ("first_try" if correct and attempts == 1
			else "second_try" if correct else "incorrect"),
	}


func _style_choice(button: Button, state: String) -> void:
	if button == null or not is_instance_valid(button):
		return
	var fill: Color = WORD_COLORS.get(button.text, WQColors.CREAM)
	var edge: Color = WQColors.WOOD_DARK
	if state == "correct":
		fill = WQColors.GREEN_LIGHT
		edge = WQColors.GREEN_DEEP
	elif state == "wrong":
		fill = WQColors.CORAL
		edge = WQColors.CORAL_EDGE
	elif state == "disabled":
		fill = fill.lerp(Color(0.78, 0.78, 0.78), 0.35)
	for state_name: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		button.add_theme_stylebox_override(state_name,
			WQStyles.answer(fill, edge, state))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


## A text mark beside colour so correct/wrong never relies on hue alone.
func _set_choice_mark(button: Button, mark: String) -> void:
	if button == null or not is_instance_valid(button):
		return
	var existing: Label = button.get_node_or_null("AttemptMark") as Label
	if existing != null:
		if mark.is_empty():
			existing.queue_free()
			return
		existing.text = mark
		return
	if mark.is_empty():
		return
	var label: Label = Label.new()
	label.name = "AttemptMark"
	label.text = mark
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", UIKit.font_display_face())
	label.add_theme_font_size_override("font_size", _fs(32, 32))
	label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	label.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	label.add_theme_constant_override("outline_size", 4)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	button.add_child(label)
	label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	label.offset_left = -UIKit.px(40.0)
	label.offset_top = UIKit.px(4.0)
	label.offset_right = -UIKit.px(8.0)
	label.offset_bottom = UIKit.px(40.0)


func _choice_sign(text: String) -> Button:
	var node: Button = Button.new()
	node.name = "Choice_%s" % text
	node.text = text
	node.focus_mode = Control.FOCUS_NONE
	node.clip_text = false
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.custom_minimum_size = Vector2(
		maxf(UIKit.px(_lv(240.0, 200.0, 164.0)), UIKit.px(88.0)),
		maxf(UIKit.px(_lv(132.0, 120.0, 104.0)), UIKit.px(88.0)))
	node.add_theme_font_override("font", UIKit.font_display_face())
	node.add_theme_font_size_override("font_size", _fs(44, 44))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_focus_color", "font_disabled_color"]:
		node.add_theme_color_override(state, WQColors.INK)
	_style_choice(node, "normal")
	node.pressed.connect(_on_choice_pressed.bind(text, node))
	return node


func _on_choice_pressed(choice: String, chosen: Button) -> void:
	if item_resolved or completed or _audio_busy:
		return
	last_tapped = choice
	var index: int = _global_index()
	var attempt: int = _attempts(index) + 1
	_set_attempts(index, attempt)
	_cancel_audio()
	var correct: bool = _normalise(choice) == _normalise(_target())
	if correct:
		answered = true
		item_resolved = true
		wrong_choice = ""
		score += 1
		if _current_part() == 1:
			part1_score += 1
		else:
			part2_score += 1
		if _score_label != null and is_instance_valid(_score_label):
			_score_label.text = "Score: %d / %d" % [_part_score(), _part_total()]
		_style_choice(chosen, "correct")
		_set_choice_mark(chosen, "✓")
		_lock_choices()
		if attempt == 1:
			first_attempt_correct += 1
			if _current_part() == 1:
				part1_first_try += 1
			else:
				part2_first_try += 1
			Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
			_show_feedback(SUCCESS_FIRST, true, true)
			_play_speech([SUCCESS_FIRST])
		else:
			second_attempt_correct += 1
			if _current_part() == 1:
				part1_second_try += 1
			else:
				part2_second_try += 1
			Session1Audio.play_sfx(Session1Audio.KEY_STAR)
			_show_feedback(SUCCESS_SECOND, true, false)
			_play_speech([SUCCESS_SECOND])
		_record_recognized(_target())
		_record_practiced(_target())
		_record_item(index, attempt, true)
		_presentation_point(_target())
	else:
		Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
		_record_miss(_target())
		wrong_choice = choice
		var normalised: String = _normalise(choice)
		if not wrong_choices.has(normalised):
			wrong_choices.append(normalised)
		_style_choice(chosen, "wrong")
		_set_choice_mark(chosen, "✗")
		chosen.disabled = true
		if attempt >= MAX_ATTEMPTS:
			item_resolved = true
			incorrect_after_two += 1
			if _current_part() == 1:
				part1_incorrect += 1
			else:
				part2_incorrect += 1
			_record_needs_practice(_target())
			_lock_choices()
			var shown: String = _reveal_text(true)
			_show_feedback(shown, false, false)
			_record_item(index, attempt, false)
			_presentation_point(_target())
			_play_speech([_reveal_text(false)])
			_refresh_counter()
		else:
			var retry: String = RETRY_PART1 if _current_part() == 1 else RETRY_PART2
			_show_feedback(retry, false, false)
			_play_speech([retry])
	_refresh_controls()
	_refresh_attempt_line()


func _reveal_text(upper: bool) -> String:
	var word: String = _target().to_upper() if upper else _target()
	if _current_part() == 2:
		return REVEAL_SENTENCE_TEMPLATE % [word, str(_item()["sentence"])]
	return REVEAL_TEMPLATE % word


func _lock_choices() -> void:
	for button: Button in _choice_buttons:
		if _normalise(button.text) == _normalise(_target()):
			_style_choice(button, "correct")
			_set_choice_mark(button, "✓")
		else:
			_style_choice(button, "disabled")
		button.disabled = true


func _show_feedback(message: String, success: bool, star: bool = false) -> void:
	var panel: PanelContainer = find_child("FeedbackPanel", true, false) as PanelContainer
	if panel == null:
		return
	for child: Node in panel.get_children():
		panel.remove_child(child)
		child.queue_free()
	panel.add_theme_stylebox_override("panel", WQStyles.feedback(success))
	panel.add_child(_make_feedback_row(message, success, star))
	_status_label = null


func _refresh_attempt_line() -> void:
	var label: Label = find_child("AttemptLabel", true, false) as Label
	if label != null:
		label.text = _attempt_text()


func _refresh_controls() -> void:
	var next: Button = find_child("NextButton", true, false) as Button
	if next != null:
		next.disabled = not item_resolved or _audio_busy
	var replay: Button = find_child("ReplayButton", true, false) as Button
	if replay != null:
		replay.disabled = item_resolved or _audio_busy
	_refresh_choices_enabled()


func _refresh_choices_enabled() -> void:
	for button: Button in _choice_buttons:
		if button == null or not is_instance_valid(button):
			continue
		button.disabled = item_resolved or _audio_busy \
			or wrong_choices.has(_normalise(button.text))


func _on_next_pressed() -> void:
	if not item_resolved or _audio_busy:
		return
	next_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	_cancel_audio()
	var part: int = _current_part()
	if part == 1 and item_index >= PART1.size() - 1:
		phase = "part_transition"
		item_index = 0
		_reset_item_state()
		_rebuild()
		return
	if part == 2 and item_index >= PART2.size() - 1:
		_finish()
		return
	item_index += 1
	_reset_item_state()
	_rebuild()
	_play_current()


func _on_continue_part2() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	phase = "part2"
	item_index = 0
	_reset_item_state()
	_rebuild()
	_play_current()


## Unique words recognized without a final failure (the learning goal).
func _known_word_count() -> int:
	var known: Array[String] = []
	for word: String in recognized_words:
		if not needs_practice.has(word) and not known.has(word):
			known.append(word)
	return known.size()


func _mastery_goal_met() -> bool:
	return _known_word_count() >= MASTERY_GOAL


## First-attempt mastery: every appearance of the word was correct on try 1.
func _first_try_words() -> Array[String]:
	var out: Array[String] = []
	for word: String in TARGETS:
		var seen: bool = false
		var perfect: bool = true
		for record: Dictionary in item_records:
			if record.is_empty() or str(record.get("word", "")) != word:
				continue
			seen = true
			if not bool(record.get("first_try", false)):
				perfect = false
		if seen and perfect:
			out.append(word)
	return out


func _finish() -> void:
	_cancel_audio()
	completed = true
	phase = "complete"
	if not completion_recorded:
		completion_recorded = true
		GameState.begin_batch()
		var d: Dictionary = GameState.word_trail.duplicate(true)
		var prior: Dictionary = {}
		var existing: Variant = d.get(SAVE_KEY, {})
		if typeof(existing) == TYPE_DICTIONARY:
			prior = existing as Dictionary
		var best: int = maxi(int(prior.get("best_score", 0)), score)
		d[SAVE_KEY] = {
			"score": score,
			"best_score": best,
			"first_attempt_score": first_attempt_correct,
			"part1_score": part1_score,
			"part2_score": part2_score,
			"part1_first_try": part1_first_try,
			"part2_first_try": part2_first_try,
			"part1_second_try": part1_second_try,
			"part2_second_try": part2_second_try,
			"part1_incorrect": part1_incorrect,
			"part2_incorrect": part2_incorrect,
			"total": PART1.size() + PART2.size(),
			"attempts_total": _attempts_total(),
			"attempts_by_item": attempts_by_item.duplicate(),
			"item_results": item_records.duplicate(true),
			"first_attempt_correct": first_attempt_correct,
			"second_attempt_correct": second_attempt_correct,
			"incorrect_after_two": incorrect_after_two,
			"recognized": recognized_words.duplicate(),
			"needs_practice": needs_practice.duplicate(),
			"mastered_first_try": _first_try_words(),
			"mastery_goal_met": _mastery_goal_met(),
			"missed": missed.duplicate(),
			"completed": true,
		}
		GameState.word_trail = d
		# Canonical record for the same reason as Road LEARN: the hub reads
		# `word_trail["road"]["steps"]["step2"]`, not the additive key above.
		GameState.record_word_trail_step(
			"road", "step2", score, PART1.size() + PART2.size(), missed.duplicate())
		GameState.end_batch()
		Session1Audio.play_sfx(Session1Audio.KEY_COMPLETE)
	if _presentation != null:
		_presentation.set_walking(false)
	_rebuild()


func _on_home_pressed() -> void:
	home_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	_cancel_audio()
	if suppress_navigation:
		return
	GameState.active_session_id = "road"
	SceneRouter.goto_scene_faded(WORD_TRAIL_SCENE)


# -----------------------------------------------------------------------------
# Helpers
# -----------------------------------------------------------------------------

func _body(text: String, size: int, colour: Color, node_name: String, wrap: bool = false) -> Label:
	var label: Label = UIKit.body_medium_label(text, size, true, wrap)
	label.name = node_name
	label.add_theme_font_size_override("font_size", _fs(size, size + 1))
	label.add_theme_color_override("font_color", colour)
	label.add_theme_constant_override("outline_size", 0)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _pill_button(text: String, primary: bool, min_size: Vector2) -> Button:
	var node: Button = Button.new()
	node.text = text
	node.focus_mode = Control.FOCUS_NONE
	node.clip_text = false
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.custom_minimum_size = Vector2(
		maxf(UIKit.px(min_size.x), UIKit.px(88.0)),
		maxf(UIKit.px(min_size.y), UIKit.px(88.0)))
	node.add_theme_font_override("font", UIKit.font_display_face())
	node.add_theme_font_size_override("font_size", _fs(28, 28))
	var ink: Color = Color(1.0, 0.98, 0.92) if primary else WQColors.INK
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		node.add_theme_color_override(state, ink)
	node.add_theme_color_override("font_disabled_color", ink)
	var kind: String = "primary" if primary else "secondary"
	node.add_theme_stylebox_override("normal", WQStyles.button(kind))
	node.add_theme_stylebox_override("hover", WQStyles.button(kind, "hover"))
	node.add_theme_stylebox_override("focus", WQStyles.button(kind, "focus"))
	node.add_theme_stylebox_override("pressed", WQStyles.button(kind, "pressed"))
	node.add_theme_stylebox_override("hover_pressed", WQStyles.button(kind, "pressed"))
	node.add_theme_stylebox_override("disabled", WQStyles.button("disabled"))
	return node
