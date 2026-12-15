class_name SafeRoadExplore
extends Control
## Session 2 - ROAD / Activity 2 EXPLORE: The Safe Road Word Trail.
##
## Two five-item parts over the production 3D ROAD backdrop (Road3DPresentation):
## Part 1 listen-and-tap among THREE road signs (the app speaks the word on item
## start), Part 2 find a requested word for a displayed sentence among THREE
## signs (the app speaks `Tap "<word>."`). Choice arrays are in client order and
## answers come from the target. Progress is stored additively in
## GameState.word_trail["road_activity2_explore"] plus the canonical step record.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")
const WordTrailAudio = preload("res://scripts/ui/word_trail_audio.gd")
const WQStyles = preload("res://scripts/ui/word_quest_styles.gd")
const WQColors = preload("res://resources/ui/theme/WordQuestColors.gd")
const WQType = preload("res://resources/ui/theme/WordQuestTypography.gd")

const WORD_TRAIL_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"

const TARGETS: Array[String] = ["we", "can", "help", "said", "and"]
const TITLE_LINE_1: String = "THE SAFE ROAD"
const TITLE_LINE_2: String = "WORD TRAIL"
const DESTINATION_TEXT: String = "DESTINATION: ROAD"
const TITLE_BLUE: Color = Color(0.30, 0.62, 1.0)
const TITLE_ORANGE: Color = Color(1.0, 0.55, 0.12)

const INTRO_STEPS: Array[String] = [
	"1. Listen carefully to the word spoken by the app.",
	"2. Read the three word signs displayed on the screen.",
	"3. Tap the road sign that matches the word you heard.",
	"4. Check the sign's feedback to see if your answer is correct.",
	"5. If you need help, tap REPLAY to hear the word again.",
	"6. Continue until you have practiced all five target words: we, can, help, said, and.",
]
const CHALLENGE: String = (
	"How many words can you recognize correctly? Listen carefully, choose wisely, and keep learning!")
const REMINDER: String = "Listen carefully, look at the words, and keep trying!"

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

static var suppress_navigation: bool = false

var phase: String = "intro"
var item_index: int = 0
var part1_score: int = 0
var part2_score: int = 0
var score: int = 0
var missed: Array[String] = []
var practiced_words: Array[String] = []
var answered: bool = false
var wrong_choice: String = ""
var completed: bool = false
var completion_recorded: bool = false
var home_press_count: int = 0
var next_press_count: int = 0
var last_audio_request: String = ""
var last_audio_ok: bool = false
var last_tapped: String = ""

var _presentation: Road3DPresentation = null
var _status_label: Label = null
var _score_label: Label = null
var _practiced_label: Label = null
var _choice_buttons: Array[Button] = []
var _markers: Dictionary = {}


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	_make_road_presentation()
	_rebuild()
	if not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)


func _exit_tree() -> void:
	WordTrailAudio.stop()


func _on_viewport_resized() -> void:
	_rebuild()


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
	# overview and completion tableau instead (portrait always hides them).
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
		var floor_px: int = 20
		if _narrow_landscape():
			ratio *= 0.84
			floor_px = 16
		return maxi(floor_px, int(round(float(base) * ratio)))
	return base


func _clear() -> void:
	WordTrailAudio.stop()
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


func _rebuild() -> void:
	if not is_inside_tree():
		return
	_clear()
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
	var side: float = clampf(UIKit.safe_inset(_layout_size().x, true), 12.0, 28.0)
	page.add_theme_constant_override("margin_left", int(round(UIKit.px(side))))
	page.add_theme_constant_override("margin_right", int(round(UIKit.px(side))))
	page.add_theme_constant_override("margin_top", int(round(UIKit.px(_lv(8.0, 4.0, 3.0)))))
	page.add_theme_constant_override("margin_bottom", int(round(UIKit.px(_lv(8.0, 4.0, 3.0)))))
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
	box.content_margin_top = UIKit.px(8.0)
	box.content_margin_bottom = UIKit.px(8.0)
	strip.add_theme_stylebox_override("panel", box)
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "ProgressRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))
	strip.add_child(row)

	var sign: PanelContainer = PanelContainer.new()
	sign.name = "ProgressSign"
	sign.custom_minimum_size = Vector2(UIKit.px(172.0), UIKit.px(72.0))
	sign.add_theme_stylebox_override("panel", WQStyles.wooden_sign_compact())
	var sign_label: Label = UIKit.display_label("Progress Path", 24, Color(1.0, 0.94, 0.76))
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
			UIKit.px(_lv(132.0, 112.0, 92.0)), UIKit.px(72.0))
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
	counter.custom_minimum_size = Vector2(UIKit.px(210.0), UIKit.px(72.0))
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


func _style_marker(word: String) -> void:
	var marker: PanelContainer = _markers.get(word, null) as PanelContainer
	if marker == null or not is_instance_valid(marker):
		return
	var identity: Color = WORD_COLORS.get(word, WQColors.CREAM) as Color
	var fill: Color = identity
	var border: Color = WQColors.WOOD_DARK
	var border_width: int = 2
	var label_text: String = word
	if practiced_words.has(word):
		fill = identity.lightened(0.35)
		border = WQColors.GREEN_DEEP
		border_width = 4
		label_text = "%s ✓" % word
	elif (phase == "part1" or phase == "part2") and word == _target():
		fill = identity.lightened(0.12)
		border = Color(1.0, 0.84, 0.30)
		border_width = 4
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
	row.add_child(_build_title_stack())

	var details: VBoxContainer = VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	row.add_child(details)
	var heading: Label = UIKit.display_label("Instructions", 32, WQColors.GREEN_DEEP)
	heading.name = "IntroHeading"
	heading.add_theme_font_size_override("font_size", _fs(32, 32))
	heading.add_theme_constant_override("outline_size", 0)
	details.add_child(heading)
	for step: String in INTRO_STEPS:
		details.add_child(_body(step, 24, WQColors.INK, "IntroStep", true))
	details.add_child(_body(CHALLENGE, 24, WQColors.GREEN_DEEP, "ChallengeText", true))
	details.add_child(_body(REMINDER, 24, WQColors.CORAL_EDGE, "ReminderText", true))
	var start: Button = _pill_button("START EXPLORE", true, Vector2(230.0, 88.0))
	start.name = "StartButton"
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start.pressed.connect(_on_start_pressed)
	details.add_child(start)
	return panel


# -----------------------------------------------------------------------------
# Gameplay header, stage, answer row
# -----------------------------------------------------------------------------

func _build_header() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "TopRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))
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
		"PART %d - %s" % [_current_part(),
		"LISTEN AND TAP" if _current_part() == 1 else "FIND THE WORD"],
		28, Color(1.0, 0.98, 0.92))
	part_label.name = "PartLabel"
	part_label.add_theme_font_size_override("font_size", _fs(28, 28))
	part_label.add_theme_constant_override("outline_size", 0)
	pill.add_child(part_label)
	top_row.add_child(pill)

	var progress: Label = UIKit.display_label(
		"Item %d of %d" % [item_index + 1, _part_total()], 24, WQColors.INK_SOFT)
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

	var home: Button = _pill_button("HOME", true, Vector2(118.0, 88.0))
	home.name = "HomeButton"
	home.icon = ArtLibrary.UI_ICON_HOME
	home.add_theme_constant_override("icon_max_width", int(round(UIKit.px(28.0))))
	home.add_theme_constant_override("h_separation", int(round(UIKit.px(6.0))))
	home.pressed.connect(_on_home_pressed)
	top_row.add_child(home)

	if _current_part() == 1:
		var listen_prompt: Label = UIKit.body_medium_label(
			"Listen to the word. Tap the road sign that matches it.", 24, true, true)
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
			"Tap \"%s\"." % str(_item()["target"]), 24, WQColors.INK)
		request.name = "RequestedWord"
		request.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		request.add_theme_font_size_override("font_size", _fs(24, 24))
		request.add_theme_constant_override("outline_size", 0)
		board_col.add_child(request)

	row.add_child(board)
	return row


func _build_stage() -> Control:
	var stage: Control = Control.new()
	stage.name = "ExploreStage"
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.custom_minimum_size = Vector2(0.0, UIKit.px(_lv(200.0, 180.0, 160.0)))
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
	row.add_theme_constant_override("separation", int(round(UIKit.px(_lv(28.0, 20.0, 14.0)))))
	center.add_child(row)
	for choice: String in _choices():
		var button: Button = _choice_sign(choice)
		row.add_child(button)
		_choice_buttons.append(button)
	_repaint_choices()
	return stage


func _repaint_choices() -> void:
	# Rebuild-safe states: a resize after answering must not lose the paints.
	if answered:
		for button: Button in _choice_buttons:
			if _normalise(button.text) == _normalise(_target()):
				_style_choice(button, "correct")
			else:
				_style_choice(button, "disabled")
			button.disabled = true
	elif wrong_choice != "":
		for button: Button in _choice_buttons:
			if _normalise(button.text) == _normalise(wrong_choice):
				_style_choice(button, "wrong")
				button.disabled = true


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
	replay.pressed.connect(_on_listen_pressed)
	row.add_child(replay)

	var feedback: PanelContainer = PanelContainer.new()
	feedback.name = "FeedbackPanel"
	feedback.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	feedback.size_flags_vertical = Control.SIZE_EXPAND_FILL
	feedback.custom_minimum_size = Vector2(0.0, UIKit.px(118.0))
	feedback.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	row.add_child(feedback)
	if answered:
		feedback.add_theme_stylebox_override("panel", WQStyles.feedback(true))
		feedback.add_child(_make_feedback_label(
			"Great job! You found the correct word!", true))
	elif wrong_choice != "":
		feedback.add_theme_stylebox_override("panel", WQStyles.feedback(false))
		feedback.add_child(_make_feedback_label(
			"Try again! Listen carefully and look at the words.", false))
	else:
		_status_label = UIKit.body_medium_label(
			"Listen to the word, then tap a sign." if _current_part() == 1
			else "Read the sentence, then tap the word you find.", 24, true, true)
		_status_label.name = "AudioStatus"
		_status_label.add_theme_font_size_override("font_size", _fs(24, 24))
		_status_label.add_theme_color_override("font_color", WQColors.INK_SOFT)
		_status_label.add_theme_constant_override("outline_size", 0)
		_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		feedback.add_child(_status_label)

	var next: Button = _pill_button("NEXT", true, Vector2(200.0, 88.0))
	next.name = "NextButton"
	next.disabled = not answered
	next.pressed.connect(_on_next_pressed)
	row.add_child(next)
	return panel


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
# Completion
# -----------------------------------------------------------------------------

func _build_completion() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "CompletionPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", WQStyles.card_elevated())
	var column: VBoxContainer = VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	panel.add_child(column)
	var title: Label = UIKit.display_label("EXPLORE Complete!", 32, WQColors.GREEN_DEEP)
	title.name = "CompletionTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", _fs(32, 32))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)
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
		", ".join(missed) if not missed.is_empty() else "none"),
		24, WQColors.CORAL_EDGE, "MissedReview", true))
	column.add_child(_body("Listen carefully, look at the words, and keep trying!",
		24, WQColors.GREEN_DEEP, "CompletionMessage", true))
	var back: Button = _pill_button("BACK TO ROAD", true, Vector2(230.0, 88.0))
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


func _part_score() -> int:
	return part1_score if _current_part() == 1 else part2_score


func _part_total() -> int:
	return PART1.size() if _current_part() == 1 else PART2.size()


func _normalise(value: String) -> String:
	return value.strip_edges().to_lower().trim_suffix(".").trim_suffix(",") \
		.trim_suffix("!").trim_suffix("?")


func _on_start_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	phase = "part1"
	item_index = 0
	answered = false
	wrong_choice = ""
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


func _play_current() -> void:
	if _current_part() == 2:
		last_audio_request = "Tap \"%s\"." % _target()
		last_audio_ok = _speak_sentence_female(last_audio_request)
	else:
		last_audio_request = _target()
		last_audio_ok = _speak_word_female(last_audio_request)
	if _status_label != null and is_instance_valid(_status_label):
		_status_label.text = ("Listen carefully!" if last_audio_ok
			else "No voice available - read the words yourself.")
	_presentation_point(_target())


func _on_listen_pressed() -> void:
	if completed:
		return
	_play_current()


func _record_miss(word: String) -> void:
	var normalised: String = _normalise(word)
	for existing: String in missed:
		if _normalise(existing) == normalised:
			return
	missed.append(normalised)


func _record_practiced(word: String) -> void:
	var normalised: String = _normalise(word)
	if not practiced_words.has(normalised):
		practiced_words.append(normalised)
	_refresh_counter()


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
	if answered or completed:
		return
	last_tapped = choice
	var correct: bool = _normalise(choice) == _normalise(_target())
	WordTrailAudio.stop()
	for button: Button in _choice_buttons:
		_style_choice(button, "normal")
	if correct:
		answered = true
		wrong_choice = ""
		score += 1
		if _current_part() == 1:
			part1_score += 1
		else:
			part2_score += 1
		if _score_label != null and is_instance_valid(_score_label):
			_score_label.text = "Score: %d / %d" % [_part_score(), _part_total()]
		_style_choice(chosen, "correct")
		for button: Button in _choice_buttons:
			if button != chosen:
				_style_choice(button, "disabled")
			button.disabled = true
		Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
		_show_feedback("Great job! You found the correct word!", true)
		_refresh_next()
		_record_practiced(_target())
		_presentation_point(_target())
	else:
		_record_miss(_target())
		wrong_choice = choice
		_style_choice(chosen, "wrong")
		chosen.disabled = true
		Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
		_show_feedback("Try again! Listen carefully and look at the words.", false)
		_refresh_next()


func _show_feedback(message: String, success: bool) -> void:
	var panel: PanelContainer = find_child("FeedbackPanel", true, false) as PanelContainer
	if panel == null:
		return
	for child: Node in panel.get_children():
		panel.remove_child(child)
		child.queue_free()
	panel.add_theme_stylebox_override("panel", WQStyles.feedback(success))
	panel.add_child(_make_feedback_label(message, success))
	_status_label = null


func _refresh_next() -> void:
	# NEXT is always visible; it enables only after a correct answer.
	var next: Button = find_child("NextButton", true, false) as Button
	if next != null:
		next.disabled = not answered


func _on_next_pressed() -> void:
	next_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	var part: int = _current_part()
	item_index += 1
	answered = false
	wrong_choice = ""
	if part == 1 and item_index >= PART1.size():
		phase = "part2"
		item_index = 0
	elif part == 2 and item_index >= PART2.size():
		_finish()
		return
	_rebuild()
	_play_current()


func _finish() -> void:
	completed = true
	phase = "complete"
	if not completion_recorded:
		completion_recorded = true
		GameState.begin_batch()
		var d: Dictionary = GameState.word_trail.duplicate(true)
		d["road_activity2_explore"] = {
			"score": score,
			"part1_score": part1_score,
			"part2_score": part2_score,
			"total": PART1.size() + PART2.size(),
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
	WordTrailAudio.stop()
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
