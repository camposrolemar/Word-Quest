class_name SafeRoadPlay
extends Control
## Session 2 - ROAD / Activity 4: PLAY -- The Safe Road Word Trail.
##
## The final production ROAD activity. A friendly roadside introduction leads into two
## ten-item assessments built from the client-supplied sequence:
##   Part 1 (items 1-10):  listen and choose from three road signs.
##   Part 2 (items 11-20): find the requested word inside a sentence, from three word cards.
##
## This is a presentation screen hosted by ActivityOverlay3D, exactly like the ROAD LEARN,
## EXPLORE and SIMULATE screens. Behind the 2D interface runs the shared
## Road3DPresentation: the ACTUAL production 3D village road (VillageWorld.tscn in
## hub_mode) with the learner's real Player3D rig and companions on the sidewalk --
## never a flat illustration. It uses the shared UI kit, theme, audio and progression
## helpers; it does not introduce a second save system, router or activity framework.
##
## Content is authored here as constants, matching activities 1-3 and
## data/sessions/day_2_road.json step4 item-for-item, because the shipped JSON belongs
## to the existing WordTrailSession flow. Nothing in this file overwrites another
## activity's record: the additive key is `road_activity4_play`. Completing step4 also
## goes through GameState.record_word_trail_step()/record_attempt(), which is the
## existing authoritative path that awards stars and unlocks the next place.
##
## Scoring (assessment): `score` counts FIRST-ATTEMPT correct answers only (out of 20).
## A wrong first tap is recorded, earns no point, and never inflates the score when the
## learner retries the same item correctly; final correctness per word still drives the
## mastered/practice review lists, and `first_try` per item feeds the accuracy report.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")
const WordTrailAudio = preload("res://scripts/ui/word_trail_audio.gd")
const WQStyles = preload("res://scripts/ui/word_quest_styles.gd")
const WQColors = preload("res://resources/ui/theme/WordQuestColors.gd")

const WORD_TRAIL_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"
const SAVE_KEY: String = "road_activity4_play"

const TARGETS: Array[String] = ["we", "can", "help", "said", "and"]
const DESTINATION_TEXT: String = "DESTINATION: ROAD"
const TITLE_TEXT: String = "The Safe Road Word Trail"
const BADGE_TEXT: String = "PLAY"
const HOME_TEXT: String = "BACK"

const INTRO_INSTRUCTION: String = (
	"Listen to the word, choose the correct answer, and follow the road "
	+ "to finish your word adventure!")
const INTRO_STEPS: Array[String] = [
	"1. Listen carefully to each word requested by the app.",
	"2. Choose the correct word from the three choices on the screen.",
	"3. Find target words in a sentence, such as \"We can help.\"",
	"4. Tap the correct answer to move forward along the road.",
	"5. Continue practicing the five target words: we, can, help, said, and.",
	"6. Check your score and review the words you missed.",
]
const CHALLENGE: String = (
	"Can you reach the end of the road by choosing the correct words? "
	+ "Keep practicing and do your best!")
const REMINDER: String = (
	"Stay on the safe walking path while learning new words. "
	+ "Enjoy your word adventure!")
const PART1_INSTRUCTION: String = "Listen to the word. Tap the road sign that matches it."
const PART2_INSTRUCTION: String = "Read the sentence. Tap the word the app asks you to find."
const COMPLETION_TITLE: String = "ROAD WORD TRAIL COMPLETE!"
const COMPLETION_MESSAGE: String = (
	"You made it to the end of the road! Great work learning new words!")
const SUCCESS: String = "Great job! That's the word!"
const RETRY: String = "Good try! Listen again and look at the words."

## Exact client Part 1 sequence (items 1-10). Choice order is authoritative.
const PART1: Array = [
	{"target": "we", "choices": ["we", "can", "help"]},
	{"target": "can", "choices": ["said", "can", "and"]},
	{"target": "help", "choices": ["help", "we", "said"]},
	{"target": "said", "choices": ["and", "help", "said"]},
	{"target": "and", "choices": ["can", "and", "we"]},
	{"target": "we", "choices": ["help", "we", "can"]},
	{"target": "said", "choices": ["said", "and", "help"]},
	{"target": "can", "choices": ["we", "said", "can"]},
	{"target": "and", "choices": ["and", "help", "said"]},
	{"target": "help", "choices": ["can", "help", "we"]},
]
## Exact client Part 2 sequence (items 11-20). Sentence, target and choice order are verbatim.
const PART2: Array = [
	{"sentence": "We can help.", "target": "we", "choices": ["we", "can", "help"]},
	{"sentence": "We can help.", "target": "can", "choices": ["help", "can", "we"]},
	{"sentence": "We can help.", "target": "help", "choices": ["can", "we", "help"]},
	{"sentence": "We can help and share.", "target": "and", "choices": ["we", "and", "can"]},
	{"sentence": "We said we can help.", "target": "said", "choices": ["help", "said", "and"]},
	{"sentence": "We said we can help.", "target": "we", "choices": ["can", "we", "said"]},
	{"sentence": "We can help and share.", "target": "and", "choices": ["help", "can", "and"]},
	{"sentence": "They said we can help.", "target": "said", "choices": ["said", "we", "help"]},
	{"sentence": "They said we can help.", "target": "can", "choices": ["and", "can", "said"]},
	{"sentence": "We said we can help and share.", "target": "help", "choices": ["said", "help", "and"]},
]

const WORD_COLORS: Dictionary = {
	"we": Color(1.0, 0.75, 0.38),
	"can": Color(0.55, 0.78, 0.95),
	"help": Color(1.0, 0.57, 0.52),
	"said": Color(0.60, 0.81, 0.52),
	"and": Color(0.76, 0.62, 0.92),
}

## Test hook: keep navigation inside the harness and make timing deterministic.
static var suppress_navigation: bool = false

## Public state for regression tests and for the hosting screen.
var phase: String = "intro"
var item_index: int = 0
var part1_score: int = 0
var part2_score: int = 0
var score: int = 0
## `missed` is the raw history of words answered wrong at least once in this attempt.
## It is deliberately NOT used for the completion review: a later correct answer must be
## able to clear a word from the practice list. The authoritative per-item result log below
## is the single source from which every completion result is derived.
var missed: Array[String] = []
var correct_words: Array[String] = []
var attempts_by_item: Dictionary = {}
var item_results: Dictionary = {}
var word_result_stats: Dictionary = {}
var mastered_words: Array[String] = []
var practice_words: Array[String] = []
var retried_words: Array[String] = []
var first_try_words: Array[String] = []
var answered: bool = false
var tried: bool = false
var wrong_choice: String = ""
var completed: bool = false
var completion_recorded: bool = false
var recorded_best_score: int = -1
var review_open: bool = false
var home_press_count: int = 0
var next_press_count: int = 0
var listen_count: int = 0
var replay_count: int = 0
var replay_activity_count: int = 0
var last_audio_request: String = ""
var last_audio_ok: bool = false
var last_tapped: String = ""

var _presentation: Road3DPresentation = null
var _status_label: Label = null
var _score_label: Label = null
var _practiced_label: Label = null
var _choice_buttons: Array[Button] = []
var _markers: Array[Control] = []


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
# 3D road presentation (shared Road3DPresentation component; host wrappers only,
# copied from ROAD EXPLORE/SIMULATE so every Road activity shows the same world)
# -----------------------------------------------------------------------------

func _make_road_presentation() -> void:
	_presentation = Road3DPresentation.new()
	_presentation.name = "Road3DBackdrop"
	add_child(_presentation)
	_presentation.build()
	_hide_presentation_word_signs()
	_avoid_cottage_roof_corner()


## PLAY-only camera exclusion: the shared presentation camera at (4.0, 2.9, 2.2)
## sits 0.3 m west of the HOME cottage roof's west edge (x = 4.3, eave y = 3.05,
## north eave z = 0.3), so the roof underside + north fascia fill the top-right
## corner of every Road backdrop as a flat green triangle over a brown band.
## Translating PLAY's camera 0.6 m west (pure translation, view axis preserved;
## the pitch solve re-anchors on LEARNER_HOME) puts the minimum roof-edge
## azimuth at +25.3 deg east of north vs the frame's right edge at +17.5 deg --
## the whole corner leaves the frustum at every aspect. This instance only:
## LEARN/EXPLORE/SIMULATE keep the shared framing untouched.
func _avoid_cottage_roof_corner() -> void:
	if _presentation == null:
		return
	var cam: Camera3D = _presentation.find_child("RoadCamera", true, false) as Camera3D
	if cam != null:
		cam.position += Vector3(-0.6, 0.0, 0.0)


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
	# SIMULATE rail parity: gameplay panels sit in a right-aligned 72% rail, so
	# the walking 3D group stays fully visible on the left in EVERY landscape
	# phase (intro sign/instructions geometry keeps the walker window clear).
	# Portrait always hides the group behind the scrolling page.
	var show_avatars: bool = not _portrait()
	_presentation.set_avatars_visible(show_avatars)
	_presentation.sync_backdrop()


func _presentation_point(word: String) -> void:
	if _presentation == null:
		return
	var sign_index: int = TARGETS.find(_normalise(word))
	if sign_index >= 0:
		_presentation.stop_for_word(sign_index)


func _layout_size() -> Vector2:
	var view: Vector2 = get_viewport().get_visible_rect().size
	if view.length_squared() <= 1.0:
		view = UIKit.DESIGN_SIZE
	return view


func _portrait() -> bool:
	return _layout_size().y > _layout_size().x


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
	return value * (1.5 if _portrait() else 1.0)


func _fs(desktop: int, mobile: int) -> int:
	# Same helper as Road EXPLORE/SIMULATE: body floor 20px in compact landscape
	# (16px only in narrow landscape, the documented Road limitation).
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
		# 20px is the project's absolute floor (AGENTS.md §6): never go below it,
		# even in narrow landscape. The ratio reduction stays for larger text.
		if _narrow_landscape():
			ratio *= 0.84
		return maxi(20, int(round(float(base) * ratio)))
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
	# Uncapped 5% safe inset (64px at 1280x720): nothing critical sits in the
	# outer 5% where cutouts/gesture zones live on expanded aspects.
	var side: float = UIKit.safe_inset(_layout_size().x, true)
	page.add_theme_constant_override("margin_left", int(round(UIKit.px(side))))
	page.add_theme_constant_override("margin_right", int(round(UIKit.px(side))))
	page.add_theme_constant_override("margin_top", int(round(UIKit.px(_lv(8.0, 2.0, 1.0)))))
	page.add_theme_constant_override("margin_bottom", int(round(UIKit.px(_lv(8.0, 2.0, 1.0)))))
	scroll.add_child(page)
	var column: VBoxContainer = VBoxContainer.new()
	column.name = "PageColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	page.add_child(column)

	if _portrait():
		# Fixed (non-expanding) top spacer: if it expanded, feedback growth
		# below the stage would shrink it and visibly lift the stage.
		var top_spacer: Control = Control.new()
		top_spacer.name = "TopSpacer"
		top_spacer.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		top_spacer.custom_minimum_size = Vector2(0.0, UIKit.px(8.0))
		top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(top_spacer)

	if phase == "intro":
		column.add_child(_build_intro())
		column.add_child(_build_progress_trail())
	elif phase == "complete":
		column.add_child(_build_rail([_build_completion()]))
		column.add_child(_build_progress_trail())
	elif phase == "review":
		column.add_child(_build_rail([_build_review()]))
		column.add_child(_build_progress_trail())
	else:
		column.add_child(_build_hud())
		column.add_child(_build_rail([_build_stage(), _build_answer_panel()]))
		column.add_child(_build_progress_trail())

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


## Right-rail wrapper (SIMULATE pattern): panels sit in a column at 72% of the
## page content width, right-aligned, leaving the left window clear where the
## walking 3D group crosses the road. Portrait keeps the full width (rigs
## hidden, page scrolls). The progress strip always stays full-width below.
func _build_rail(children: Array) -> Control:
	var rail_row: HBoxContainer = HBoxContainer.new()
	rail_row.name = "GameplayRail"
	rail_row.alignment = BoxContainer.ALIGNMENT_END
	rail_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rail_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rail_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rail: VBoxContainer = VBoxContainer.new()
	rail.name = "GameplayRailColumn"
	rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rail.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	var content_w: float = _layout_size().x \
		- 2.0 * UIKit.px(UIKit.safe_inset(_layout_size().x, true))
	if _portrait():
		# Portrait rail is full-width (72% would squeeze the stacked layout
		# into a narrow right column; the page scrolls instead).
		rail.custom_minimum_size = Vector2(content_w, 0.0)
	else:
		rail.custom_minimum_size = Vector2(content_w * 0.72, 0.0)
	rail_row.add_child(rail)
	for child: Variant in children:
		rail.add_child(child as Control)
	return rail_row


# -----------------------------------------------------------------------------
# Introduction
# -----------------------------------------------------------------------------

func _build_intro() -> Control:
	var block: VBoxContainer = VBoxContainer.new()
	block.name = "IntroBlock"
	block.size_flags_vertical = Control.SIZE_EXPAND_FILL
	block.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))

	# BACK upper-left in every phase (standing rule): the intro's only escape
	# on touch devices, since the overlay chrome is hidden for this screen.
	var top_row: HBoxContainer = HBoxContainer.new()
	top_row.name = "IntroTopRow"
	block.add_child(top_row)
	var back: Button = _pill_button("BACK", false,
		Vector2(_lv(132.0, 132.0, 112.0), 88.0))
	back.name = "BackButton"
	back.icon = ArtLibrary.UI_ICON_HOME
	back.add_theme_constant_override("icon_max_width", int(round(UIKit.px(28.0))))
	back.add_theme_constant_override("h_separation", int(round(UIKit.px(8.0))))
	back.pressed.connect(_on_home_pressed)
	top_row.add_child(back)
	var top_spacer: Control = Control.new()
	top_spacer.name = "IntroTopSpacer"
	top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(top_spacer)

	if _portrait():
		var board_cell: CenterContainer = CenterContainer.new()
		board_cell.name = "IntroBoardCell"
		board_cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		board_cell.add_child(_build_title_board())
		block.add_child(board_cell)
		block.add_child(_build_word_badges())
		block.add_child(_build_instructions_panel(false))
		var buttons: HBoxContainer = HBoxContainer.new()
		buttons.name = "IntroButtons"
		buttons.alignment = BoxContainer.ALIGNMENT_CENTER
		buttons.add_child(_build_start_button())
		block.add_child(buttons)
		return block

	var main_row: HBoxContainer = HBoxContainer.new()
	main_row.name = "IntroMainRow"
	main_row.add_theme_constant_override("separation", int(round(UIKit.px(16.0))))
	block.add_child(main_row)

	# LEFT: prominent wooden destination/title sign with the five word badges
	# under it. The column ends well above the walker heads, so the 3D group
	# stays visible below the sign on the left.
	var left_col: VBoxContainer = VBoxContainer.new()
	left_col.name = "IntroSignColumn"
	left_col.custom_minimum_size = Vector2(UIKit.px(_lv(330.0, 320.0, 250.0)), 0.0)
	left_col.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_col.add_child(_build_title_board())
	left_col.add_child(_build_word_badges())
	main_row.add_child(left_col)

	# RIGHT: compact instructions panel (internally scrolling only in narrow
	# landscape, where full text cannot fit the height with pinned controls).
	main_row.add_child(_build_instructions_panel(_narrow_landscape()))

	var spacer: Control = Control.new()
	spacer.name = "IntroSpacer"
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	block.add_child(spacer)

	# START pinned at the bottom of the right segment; the left stays clear
	# for the walking group and the road behind the intro.
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.name = "IntroButtons"
	buttons.alignment = BoxContainer.ALIGNMENT_END
	var btn_spacer: Control = Control.new()
	btn_spacer.name = "IntroButtonsSpacer"
	btn_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	buttons.add_child(btn_spacer)
	buttons.add_child(_build_start_button())
	block.add_child(buttons)
	return block


func _build_start_button() -> Button:
	var start: Button = _pill_button("START PLAY", true, Vector2(260.0, 96.0))
	start.name = "StartButton"
	start.pressed.connect(_on_start_pressed)
	return start


## The wooden Destination/title sign. Cream badge text: green-on-wood was
## illegible in captures (dark text on the dark-brown sign texture).
func _build_title_board() -> PanelContainer:
	var board: PanelContainer = PanelContainer.new()
	board.name = "IntroTitleBoard"
	board.custom_minimum_size = Vector2(UIKit.px(_lv(330.0, 320.0, 250.0)), 0.0)
	board.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	if _portrait():
		board.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	board.add_theme_stylebox_override("panel", WQStyles.wooden_sign_compact())
	var board_col: VBoxContainer = VBoxContainer.new()
	board_col.alignment = BoxContainer.ALIGNMENT_CENTER
	board.add_child(board_col)
	var dest: Label = UIKit.display_label(DESTINATION_TEXT, 20, Color(1.0, 0.94, 0.76))
	dest.add_theme_font_size_override("font_size", _fs(20, 20))
	dest.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	dest.add_theme_constant_override("outline_size", 2)
	dest.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	board_col.add_child(dest)
	var title: Label = UIKit.display_label(TITLE_TEXT, 48, Color(1.0, 0.96, 0.80))
	title.name = "ActivityTitle"
	title.add_theme_font_size_override("font_size", _fs(48, 48))
	title.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	title.add_theme_constant_override("outline_size", 3)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	board_col.add_child(title)
	var badge: Label = UIKit.display_label(BADGE_TEXT, 24, Color(1.0, 0.94, 0.76))
	badge.name = "ActivityBadge"
	badge.add_theme_font_size_override("font_size", _fs(24, 24))
	badge.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	badge.add_theme_constant_override("outline_size", 3)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	board_col.add_child(badge)
	return board


## The five colorful target-word badges (we/can/help/said/and). A 3+2 grid in
## narrow landscape, one centred row otherwise. Non-interactive preview only.
func _build_word_badges() -> Control:
	var narrow_grid: bool = _narrow_landscape()
	var preview: Control
	if narrow_grid:
		var grid: GridContainer = GridContainer.new()
		grid.columns = 3
		grid.name = "WordPreview"
		grid.add_theme_constant_override("h_separation", int(round(UIKit.px(6.0))))
		grid.add_theme_constant_override("v_separation", int(round(UIKit.px(4.0))))
		preview = grid
	else:
		var row: HBoxContainer = HBoxContainer.new()
		row.name = "WordPreview"
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
		preview = row
	for word: String in TARGETS:
		var chip: PanelContainer = PanelContainer.new()
		chip.name = "WordChip_%s" % word
		var chip_box: StyleBoxFlat = WQStyles.answer(
			WORD_COLORS.get(word, WQColors.CREAM), WQColors.WOOD_DARK)
		chip_box.content_margin_left = UIKit.px(6.0)
		chip_box.content_margin_right = UIKit.px(6.0)
		chip_box.content_margin_top = UIKit.px(2.0)
		chip_box.content_margin_bottom = UIKit.px(2.0)
		chip.add_theme_stylebox_override("panel", chip_box)
		var chip_label: Label = UIKit.display_label(word.to_upper(), 20, WQColors.INK)
		chip_label.name = "WordPreview_%s" % word
		chip_label.add_theme_font_size_override("font_size", _fs(20, 20))
		chip_label.add_theme_constant_override("outline_size", 0)
		chip.add_child(chip_label)
		preview.add_child(chip)
	return preview


## Compact instructions panel: heading + orientation line pinned, then the six
## numbered steps, challenge and reminder. In narrow landscape the body sits
## in a fixed-height internal ScrollContainer so START and the progress strip
## stay pinned and visible; every other tier shows the full text at once.
func _build_instructions_panel(scroll_body: bool) -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "IntroPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", WQStyles.instruction())
	var column: VBoxContainer = VBoxContainer.new()
	column.name = "IntroDetails"
	column.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	panel.add_child(column)
	var heading: Label = UIKit.display_label("Instructions", 32, WQColors.GREEN_DEEP)
	heading.name = "IntroHeading"
	heading.add_theme_font_size_override("font_size", _fs(32, 32))
	heading.add_theme_constant_override("outline_size", 0)
	column.add_child(heading)

	var body_col: VBoxContainer = VBoxContainer.new()
	body_col.name = "IntroBody"
	body_col.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	body_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var instruction: Label = UIKit.display_label(INTRO_INSTRUCTION, 20, WQColors.GREEN_DEEP)
	instruction.name = "IntroInstruction"
	instruction.add_theme_font_size_override("font_size", _fs(20, 20))
	instruction.add_theme_constant_override("outline_size", 0)
	instruction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	instruction.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_col.add_child(instruction)
	for step: String in INTRO_STEPS:
		body_col.add_child(_body(step, 20, WQColors.INK, "IntroStep", true))
	body_col.add_child(_body(CHALLENGE, 20, WQColors.GREEN_DEEP, "ChallengeText", true))
	body_col.add_child(_body(REMINDER, 20, WQColors.CORAL_EDGE, "ReminderText", true))

	if scroll_body:
		# Fixed-height holder (plain Control): a ScrollContainer propagates its
		# child's minimum height to ancestors, which would stretch this panel
		# past the viewport; the holder's custom minimum caps the viewport
		# height while the body scrolls inside it.
		var holder: Control = Control.new()
		holder.name = "IntroBodyHolder"
		holder.custom_minimum_size = Vector2(0.0, UIKit.px(210.0))
		holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		holder.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var scroll: ScrollContainer = ScrollContainer.new()
		scroll.name = "IntroBodyScroll"
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		UIKit.full_rect(scroll)
		scroll.add_child(body_col)
		holder.add_child(scroll)
		column.add_child(holder)
	else:
		column.add_child(body_col)
	return panel


# -----------------------------------------------------------------------------
# Gameplay HUD / road stage / answer panel
# -----------------------------------------------------------------------------

func _build_hud() -> Control:
	# BACK stays upper-left in every gameplay phase (standing Road rule).
	var home: Button = _pill_button(HOME_TEXT, false, Vector2(132.0, 88.0))
	home.name = "HomeButton"
	home.icon = ArtLibrary.UI_ICON_HOME
	home.add_theme_constant_override("icon_max_width", int(round(UIKit.px(28.0))))
	home.add_theme_constant_override("h_separation", int(round(UIKit.px(8.0))))
	home.pressed.connect(_on_home_pressed)
	var title: Label = UIKit.display_label(
		"Part %d - %s" % [_current_part(),
		"Listen and Choose" if _current_part() == 1 else "Find the Word"], 28, WQColors.INK)
	title.name = "ActivityTitle"
	title.add_theme_font_size_override("font_size", _fs(28, 28))
	title.add_theme_constant_override("outline_size", 0)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var progress: Label = UIKit.display_label(_progress_text(), 24, WQColors.INK_SOFT)
	progress.name = "ProgressText"
	progress.add_theme_font_size_override("font_size", _fs(24, 24))
	progress.add_theme_constant_override("outline_size", 0)
	progress.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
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
		"Score: %d / %d" % [score, total_questions()], 24, WQColors.GREEN_DEEP)
	score_label.name = "ScoreCount"
	score_label.add_theme_font_size_override("font_size", _fs(24, 24))
	score_label.add_theme_constant_override("outline_size", 0)
	_score_label = score_label
	counter.add_child(score_label)

	if _portrait():
		# Two rows in portrait: BACK + score, then title + progress (the
		# single landscape row cannot fit a portrait content width).
		var outer: VBoxContainer = VBoxContainer.new()
		outer.name = "TopRow"
		outer.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
		var row1: HBoxContainer = HBoxContainer.new()
		row1.name = "HudRow1"
		row1.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))
		row1.add_child(home)
		var hud_spacer: Control = Control.new()
		hud_spacer.name = "HudSpacer"
		hud_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hud_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row1.add_child(hud_spacer)
		row1.add_child(counter)
		var row2: HBoxContainer = HBoxContainer.new()
		row2.name = "HudRow2"
		row2.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))
		row2.add_child(title)
		row2.add_child(progress)
		outer.add_child(row1)
		outer.add_child(row2)
		return outer

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "TopRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))
	row.add_child(home)
	row.add_child(title)
	row.add_child(progress)
	row.add_child(counter)
	return row


func _build_stage() -> Control:
	# Transparent stage: the real 3D road shows in every gap around the signs
	# (EXPLORE pattern). No painted 2D path or sprite friends -- the production
	# Player3D rigs are the characters in this activity.
	var stage: Control = Control.new()
	stage.name = "PlayStage"
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Portrait keeps a fixed stage height so feedback growth in the scrolling
	# page can never resize or move it; landscape expands to fill the rail.
	stage.size_flags_vertical = (Control.SIZE_SHRINK_BEGIN if _portrait()
		else Control.SIZE_EXPAND_FILL)
	var min_h: float = UIKit.px(_lv(240.0, 190.0, 160.0))
	if _portrait():
		# Stacked portrait content (mounts/cards at portrait x1.5 heights) is
		# far taller than the design minimum; pin the stage to the stacked
		# block height so nothing overflows behind the answer panel. The page
		# scrolls in portrait, so a taller stage only adds scroll length.
		min_h = 880.0 if _current_part() == 1 else 780.0
	stage.custom_minimum_size = Vector2(0.0, min_h)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var holder: Control = Control.new()
	holder.name = "StageHolder"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(holder)
	stage.add_child(holder)

	_choice_buttons.clear()
	if _current_part() == 1:
		_build_signpost_row(holder)
	else:
		_build_sentence_row(holder)
	return stage


## Part 1: three wooden road signs standing along the safe walking path.
## Landscape: one centred row of mounts (240 px design at 1280). Portrait:
## stacked mounts (the row cannot fit a portrait content width). Mount and
## button heights carry RAW 88 px floors so choices never drop below the
## touch-target minimum at narrow landscape sizes.
func _build_signpost_row(holder: Control) -> void:
	var post_h: float = maxf(UIKit.px(_lv(40.0, 32.0, 26.0)), 14.0)
	var mount_min: Vector2 = Vector2(
		maxf(UIKit.px(_lv(240.0, 220.0, 180.0)), 88.0),
		maxf(UIKit.px(_lv(190.0, 170.0, 150.0)), 110.0))
	if _portrait():
		mount_min.x = maxf(mount_min.x, 200.0)
	var row: BoxContainer
	if _portrait():
		var stack: VBoxContainer = VBoxContainer.new()
		stack.name = "SignpostRow"
		row = stack
	else:
		var hrow: HBoxContainer = HBoxContainer.new()
		hrow.name = "SignpostRow"
		row = hrow
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_preset(Control.PRESET_TOP_WIDE)
	row.offset_left = UIKit.px(6.0)
	row.offset_right = -UIKit.px(6.0)
	row.offset_top = maxf(UIKit.px(_lv(24.0, 18.0, 14.0)), 12.0)
	var stack_sep: float = maxf(UIKit.px(_lv(28.0, 20.0, 12.0)), 8.0)
	if _portrait():
		row.offset_bottom = row.offset_top + 3.0 * mount_min.y + 2.0 * stack_sep
	else:
		row.offset_bottom = maxf(UIKit.px(_lv(198.0, 176.0, 158.0)),
			row.offset_top + mount_min.y + 8.0)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(stack_sep)))
	holder.add_child(row)
	for choice: String in _choices():
		var mount: Control = Control.new()
		mount.name = "SignpostMount_%s" % choice
		mount.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mount.custom_minimum_size = mount_min
		var post: WoodenPost = WoodenPost.new()
		post.name = "Post_%s" % choice
		UIKit.full_rect(post)
		mount.add_child(post)
		var button: Button = _word_button(choice, true)
		button.set_anchors_preset(Control.PRESET_TOP_WIDE)
		button.offset_top = 0.0
		button.offset_bottom = -post_h
		mount.add_child(button)
		row.add_child(mount)
		_choice_buttons.append(button)
	_repaint_choices()


## Part 2: a readable parchment sentence board plus three flat word cards. This is
## deliberately a different visual and interaction from Part 1's signposts.
## Landscape: board over one centred card row (cards keep a raw 88 px height
## floor at narrow sizes). Portrait: board over stacked cards, sentence wraps.
func _build_sentence_row(holder: Control) -> void:
	var board_top: float = UIKit.px(_lv(8.0, 6.0, 4.0))
	var board_bottom: float = maxf(UIKit.px(_lv(132.0, 118.0, 106.0)),
		board_top + (58.0 if _narrow_landscape() else 96.0))
	var board: PanelContainer = PanelContainer.new()
	board.name = "SentenceBoard"
	board.set_anchors_preset(Control.PRESET_TOP_WIDE)
	board.offset_left = UIKit.px(6.0)
	board.offset_right = -UIKit.px(6.0)
	board.offset_top = board_top
	board.offset_bottom = board_bottom
	var board_box: StyleBoxFlat = WQStyles.instruction()
	board_box.bg_color = WQColors.CREAM_LIGHT
	board_box.content_margin_left = UIKit.px(10.0)
	board_box.content_margin_right = UIKit.px(10.0)
	board_box.content_margin_top = UIKit.px(4.0)
	board_box.content_margin_bottom = UIKit.px(4.0)
	board.add_theme_stylebox_override("panel", board_box)
	var board_col: VBoxContainer = VBoxContainer.new()
	board_col.alignment = BoxContainer.ALIGNMENT_CENTER
	board.add_child(board_col)
	if not _narrow_landscape():
		var eyebrow: Label = UIKit.display_label("READ THE SENTENCE", 20, WQColors.WOOD_DARK)
		eyebrow.name = "SentenceEyebrow"
		eyebrow.add_theme_font_size_override("font_size", _fs(20, 20))
		eyebrow.add_theme_constant_override("outline_size", 0)
		eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		board_col.add_child(eyebrow)
	# One continuous line at 40px in landscape: Part 2 sentences are complete
	# (no cloze blank) and the target word is never highlighted in the
	# sentence. Portrait wraps to two lines (documented exception).
	var sentence: Label = UIKit.display_label(_sentence(), 40, WQColors.GREEN_DEEP)
	sentence.name = "SentenceText"
	sentence.add_theme_font_size_override("font_size", _fs(40, 40))
	sentence.add_theme_constant_override("outline_size", 0)
	sentence.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sentence.autowrap_mode = (TextServer.AUTOWRAP_WORD_SMART if _portrait()
		else TextServer.AUTOWRAP_OFF)
	sentence.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_col.add_child(sentence)
	var request: Label = UIKit.display_label("Find \"%s\"." % _target(), 28, WQColors.INK)
	request.name = "RequestedWord"
	request.add_theme_font_size_override("font_size", _fs(28, 28))
	request.add_theme_constant_override("outline_size", 0)
	request.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	board_col.add_child(request)
	holder.add_child(board)

	var gap: float = maxf(UIKit.px(_lv(12.0, 10.0, 8.0)), 6.0)
	var cards_top: float = board_bottom + gap
	var row: BoxContainer
	if _portrait():
		var stack: VBoxContainer = VBoxContainer.new()
		stack.name = "ChoiceRow"
		row = stack
	else:
		var hrow: HBoxContainer = HBoxContainer.new()
		hrow.name = "ChoiceRow"
		row = hrow
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_preset(Control.PRESET_TOP_WIDE)
	row.offset_left = UIKit.px(6.0)
	row.offset_right = -UIKit.px(6.0)
	row.offset_top = cards_top
	var card_sep: float = maxf(UIKit.px(_lv(22.0, 16.0, 12.0)), 8.0)
	var card_min_h: float = maxf(UIKit.px(_lv(120.0, 104.0, 96.0)), 88.0)
	if _portrait():
		row.offset_bottom = cards_top + 3.0 * card_min_h + 2.0 * card_sep
	else:
		row.offset_bottom = maxf(UIKit.px(_lv(248.0, 222.0, 202.0)), cards_top + 88.0)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(card_sep)))
	holder.add_child(row)
	for choice: String in _choices():
		var button: Button = _word_button(choice, false)
		button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		row.add_child(button)
		_choice_buttons.append(button)
	_repaint_choices()


## Rebuild-safe choice states: a resize after answering must not lose the paint
## or re-enable a spent wrong sign (EXPLORE pattern).
func _repaint_choices() -> void:
	if answered:
		for button: Button in _choice_buttons:
			if _normalise(button.text) == _normalise(_target()):
				_style_word_button(button, "correct")
			else:
				_style_word_button(button, "disabled")
			button.disabled = true
	elif wrong_choice != "":
		for button: Button in _choice_buttons:
			if _normalise(button.text) == _normalise(wrong_choice):
				_style_word_button(button, "wrong")
				button.disabled = true


## Bottom strip: wooden Progress Path plaque, the 01-20 item path (current
## gold, completed green, upcoming cream) and the separate Words Practiced
## counter (distinct target words answered correctly, x / 5). The 20-item
## score lives in the HUD `Score: x / 20` plaque -- never merged with x / 5.
func _build_progress_trail() -> Control:
	var strip: PanelContainer = PanelContainer.new()
	strip.name = "ProgressTrail"
	strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = WQStyles.card_soft()
	box.border_color = WQColors.WOOD_DARK
	box.set_border_width_all(3)
	box.content_margin_left = UIKit.px(12.0)
	box.content_margin_right = UIKit.px(12.0)
	box.content_margin_top = UIKit.px(8.0)
	box.content_margin_bottom = UIKit.px(8.0)
	strip.add_theme_stylebox_override("panel", box)
	# Landscape: one row (sign | markers | counter). Portrait: two rows
	# (sign + counter, then the full-width marker path) so nothing overflows.
	var row: BoxContainer
	var top_row: HBoxContainer = null
	if _portrait():
		var vrow: VBoxContainer = VBoxContainer.new()
		vrow.name = "ProgressRow"
		row = vrow
		top_row = HBoxContainer.new()
		top_row.name = "ProgressTopRow"
		top_row.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))
		row.add_child(top_row)
	else:
		var hrow: HBoxContainer = HBoxContainer.new()
		hrow.name = "ProgressRow"
		row = hrow
	row.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))
	strip.add_child(row)

	var sign: PanelContainer = PanelContainer.new()
	sign.name = "ProgressSign"
	sign.custom_minimum_size = Vector2(UIKit.px(_lv(176.0, 180.0, 170.0)), UIKit.px(64.0))
	# Flat plaque (not the nine-patch wooden sign): controlled content margins
	# keep this strip's minimum height honest at small landscape sizes.
	var sign_style: StyleBoxFlat = WQStyles.flat(WQColors.WOOD_DARK, 10.0)
	sign_style.border_color = Color(1.0, 0.86, 0.40)
	sign_style.set_border_width_all(2)
	sign_style.content_margin_left = UIKit.px(10.0)
	sign_style.content_margin_right = UIKit.px(10.0)
	sign_style.content_margin_top = UIKit.px(6.0)
	sign_style.content_margin_bottom = UIKit.px(6.0)
	sign.add_theme_stylebox_override("panel", sign_style)
	var sign_label: Label = UIKit.display_label("Progress Path", 20, Color(1.0, 0.94, 0.76))
	sign_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sign_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sign_label.add_theme_font_size_override("font_size", _fs(20, 20))
	sign_label.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	sign_label.add_theme_constant_override("outline_size", 2)
	sign_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sign.add_child(sign_label)
	if _portrait():
		top_row.add_child(sign)
		var top_spacer: Control = Control.new()
		top_spacer.name = "ProgressTopSpacer"
		top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_row.add_child(top_spacer)
	else:
		row.add_child(sign)

	# Chip width solved from the live content width so the strip never
	# overflows at narrow landscape sizes (plaque/counter shrink first via px()).
	var content_w: float = _layout_size().x \
		- 2.0 * UIKit.px(UIKit.safe_inset(_layout_size().x, true))
	var fixed_w: float = UIKit.px(_lv(176.0, 180.0, 170.0)) \
		+ UIKit.px(_lv(210.0, 200.0, 190.0)) + UIKit.px(48.0)
	var chip_w: float = clampf((content_w - fixed_w - UIKit.px(112.0)) / 20.0, 16.0, 34.0)
	if _portrait():
		chip_w = clampf((content_w - UIKit.px(112.0)) / 20.0, 16.0, 34.0)
	var markers: HBoxContainer = HBoxContainer.new()
	markers.name = "ProgressPath"
	markers.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	markers.alignment = BoxContainer.ALIGNMENT_CENTER
	markers.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	row.add_child(markers)
	_markers.clear()
	for index: int in total_questions():
		if index == PART1.size():
			var break_spacer: Control = Control.new()
			break_spacer.name = "ProgressPartBreak"
			break_spacer.custom_minimum_size = Vector2(UIKit.px(12.0), 0.0)
			break_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
			markers.add_child(break_spacer)
		var marker: PanelContainer = PanelContainer.new()
		marker.name = "ProgressMarker_%02d" % (index + 1)
		marker.custom_minimum_size = Vector2(chip_w, UIKit.px(_lv(48.0, 44.0, 40.0)))
		marker.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var num: Label = UIKit.display_label("%02d" % (index + 1), 20, WQColors.INK)
		num.name = "MarkerLabel_%02d" % (index + 1)
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		# Marker numerals track the px scale (they are chrome, not body text)
		# so a 20px-floor label can never force the chip wider than budgeted.
		num.add_theme_font_size_override("font_size",
			maxi(13, int(round(20.0 * UIKit.scale))))
		num.add_theme_constant_override("outline_size", 0)
		num.size_flags_vertical = Control.SIZE_EXPAND_FILL
		marker.add_child(num)
		marker.set_meta("index", index)
		_markers.append(marker)
		markers.add_child(marker)
		_style_progress_marker(index)

	var counter: PanelContainer = PanelContainer.new()
	counter.name = "PracticedPanel"
	counter.custom_minimum_size = Vector2(UIKit.px(_lv(210.0, 200.0, 190.0)), UIKit.px(64.0))
	var counter_style: StyleBoxFlat = WQStyles.flat(Color(0.42, 0.26, 0.12), 10.0)
	counter_style.border_color = WQColors.WOOD_DARK
	counter_style.set_border_width_all(2)
	counter_style.content_margin_left = UIKit.px(10.0)
	counter_style.content_margin_right = UIKit.px(10.0)
	counter_style.content_margin_top = UIKit.px(6.0)
	counter_style.content_margin_bottom = UIKit.px(6.0)
	counter.add_theme_stylebox_override("panel", counter_style)
	var counter_col: VBoxContainer = VBoxContainer.new()
	counter_col.alignment = BoxContainer.ALIGNMENT_CENTER
	counter_col.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	counter.add_child(counter_col)
	var heading: Label = UIKit.display_label("WORDS PRACTICED:", 20, Color(1.0, 0.94, 0.76))
	heading.name = "PracticedHeading"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", _fs(20, 20))
	heading.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	heading.add_theme_constant_override("outline_size", 2)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	counter_col.add_child(heading)
	_practiced_label = UIKit.display_label(
		"%d / %d" % [correct_words.size(), TARGETS.size()], 32, Color(1.0, 0.98, 0.92))
	_practiced_label.name = "PracticedCount"
	_practiced_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_practiced_label.add_theme_font_size_override("font_size", _fs(32, 32))
	_practiced_label.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	_practiced_label.add_theme_constant_override("outline_size", 2)
	counter_col.add_child(_practiced_label)
	if _portrait():
		top_row.add_child(counter)
	else:
		row.add_child(counter)
	return strip


func _marker_state(index: int) -> String:
	if phase == "complete":
		return "done"
	if phase == "intro":
		return "pending"
	if index < item_index or (index == item_index and answered):
		return "done"
	if index == item_index:
		return "current"
	return "pending"


func _style_progress_marker(index: int) -> void:
	if index < 0 or index >= _markers.size():
		return
	var marker: PanelContainer = _markers[index] as PanelContainer
	if marker == null or not is_instance_valid(marker):
		return
	var state: String = _marker_state(index)
	var fill: Color = WQColors.CREAM_LIGHT
	var border: Color = WQColors.WOOD_DARK
	if state == "done":
		fill = Color(0.55, 0.85, 0.55)
		border = WQColors.GREEN_DEEP
	elif state == "current":
		fill = Color(1.0, 0.84, 0.30)
		border = Color(0.80, 0.55, 0.05)
	# Border WIDTH stays constant in every state: StyleBoxFlat minimum size
	# includes border widths, so changing it would resize the whole strip
	# (and shift the stage) the moment an answer is accepted.
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	marker.add_theme_stylebox_override("panel", style)


func _refresh_progress() -> void:
	if _practiced_label != null and is_instance_valid(_practiced_label):
		_practiced_label.text = "%d / %d" % [correct_words.size(), TARGETS.size()]
	for index: int in _markers.size():
		_style_progress_marker(index)


func _build_answer_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "AnswerPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	panel.add_theme_stylebox_override("panel", WQStyles.instruction())
	var column: VBoxContainer = VBoxContainer.new()
	column.name = "AnswerColumn"
	column.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	panel.add_child(column)

	var instruction_text: String = (PART1_INSTRUCTION if _current_part() == 1
		else PART2_INSTRUCTION)
	var instruction: Label = UIKit.body_medium_label(instruction_text, 24, true, true)
	instruction.name = "InstructionText"
	instruction.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	instruction.add_theme_font_size_override("font_size", _fs(24, 24))
	instruction.add_theme_color_override("font_color", WQColors.INK_SOFT)
	instruction.add_theme_constant_override("outline_size", 0)
	column.add_child(instruction)

	# Feedback strip with a FIXED height above the buttons: swapped in place by
	# _show_feedback, so feedback never moves the stage or the controls row.
	var feedback: PanelContainer = PanelContainer.new()
	feedback.name = "FeedbackPanel"
	feedback.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Tall enough for the worst-case two-line feedback label at every tier, so
	# showing feedback can never grow this panel and shift the stage above it.
	# Reserve at least one full feedback line at the ACTIVE font size: after the
	# 20px floor the label is ~37px in narrow landscape, above the scaled design
	# reserve, and that 1px growth used to shift the stage.
	feedback.custom_minimum_size = Vector2(0.0, maxf(
		UIKit.px(_lv(76.0, 76.0, 52.0)),
		float(_fs(28, 28)) * 2.0))
	feedback.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	column.add_child(feedback)
	if answered:
		feedback.add_theme_stylebox_override("panel", WQStyles.feedback(true))
		feedback.add_child(_make_feedback_label(SUCCESS, true))
	elif wrong_choice != "":
		feedback.add_theme_stylebox_override("panel", WQStyles.feedback(false))
		feedback.add_child(_make_feedback_label(RETRY, false))
	else:
		_status_label = UIKit.body_medium_label(
			"Tap LISTEN to hear the word." if _current_part() == 1
			else "Read the sentence, then tap LISTEN to hear it.", 24, true, true)
		_status_label.name = "AudioStatus"
		_status_label.add_theme_font_size_override("font_size", _fs(24, 24))
		_status_label.add_theme_color_override("font_color", WQColors.INK_SOFT)
		_status_label.add_theme_constant_override("outline_size", 0)
		_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		feedback.add_child(_status_label)

	# Speaker controls ONLY play audio (target word in Part 1; sentence via
	# LISTEN/REPLAY and the requested word via SAY WORD in Part 2). They never
	# select, fill, score or advance an answer. Portrait stacks NEXT on its
	# own wide row (NEXT reachable by scroll on the portrait page).
	var listen_w: float = _lv(176.0, 176.0, 128.0)
	var say_w: float = _lv(176.0, 176.0, 160.0)
	var next_w: float = _lv(200.0, 200.0, 144.0)
	var controls: BoxContainer
	var next_row: HBoxContainer = null
	if _portrait():
		var stack: VBoxContainer = VBoxContainer.new()
		stack.name = "ControlsRow"
		stack.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))
		controls = stack
		next_row = HBoxContainer.new()
		next_row.name = "NextRow"
		next_row.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))
	else:
		var hrow: HBoxContainer = HBoxContainer.new()
		hrow.name = "ControlsRow"
		hrow.add_theme_constant_override("separation", int(round(UIKit.px(16.0))))
		controls = hrow
	column.add_child(controls)
	var sep_px: int = int(round(maxf(UIKit.px(16.0), 8.0)))
	if not _portrait():
		controls.add_theme_constant_override("separation", sep_px)
	var listen: Button = _pill_button("LISTEN", true, Vector2(listen_w, 88.0))
	listen.name = "ListenButton"
	listen.icon = ArtLibrary.UI_ACTIVITY_SOUND
	listen.add_theme_constant_override("icon_max_width", int(round(UIKit.px(28.0))))
	listen.add_theme_constant_override("h_separation", int(round(UIKit.px(8.0))))
	listen.pressed.connect(_on_listen_pressed)
	controls.add_child(listen)
	var replay: Button = _pill_button("REPLAY", false, Vector2(listen_w, 88.0))
	replay.name = "ReplayButton"
	replay.icon = ArtLibrary.UI_ACTIVITY_SOUND
	replay.add_theme_constant_override("icon_max_width", int(round(UIKit.px(28.0))))
	replay.add_theme_constant_override("h_separation", int(round(UIKit.px(8.0))))
	replay.pressed.connect(_on_replay_pressed)
	controls.add_child(replay)
	if _current_part() == 2:
		var say_word: Button = _pill_button("SAY WORD", false, Vector2(say_w, 88.0))
		say_word.name = "SayWordButton"
		say_word.icon = ArtLibrary.UI_ACTIVITY_SOUND
		say_word.add_theme_constant_override("icon_max_width", int(round(UIKit.px(28.0))))
		say_word.add_theme_constant_override("h_separation", int(round(UIKit.px(8.0))))
		say_word.pressed.connect(_on_say_word_pressed)
		controls.add_child(say_word)
	# NEXT is always visible (no scrolling to reach it in landscape); it
	# enables only after a correct answer, so the controls never shift.
	var next: Button = _pill_button("NEXT", true, Vector2(next_w, 88.0))
	next.name = "NextButton"
	next.disabled = not answered
	next.pressed.connect(_on_next_pressed)
	if _portrait():
		next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		next_row.add_child(next)
		controls.add_child(next_row)
	else:
		var spacer: Control = Control.new()
		spacer.name = "ControlsSpacer"
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		controls.add_child(spacer)
		controls.add_child(next)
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


func _refresh_next() -> void:
	var next: Button = find_child("NextButton", true, false) as Button
	if next != null:
		next.disabled = not answered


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
	column.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	panel.add_child(column)

	var title: Label = UIKit.display_label(COMPLETION_TITLE, 48, WQColors.GREEN_DEEP)
	title.name = "CompletionTitle"
	title.add_theme_font_size_override("font_size", _fs(48, 48))
	title.add_theme_constant_override("outline_size", 0)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var message: Label = UIKit.body_medium_label(COMPLETION_MESSAGE, 24, true, true)
	message.name = "CompletionMessage"
	message.add_theme_font_size_override("font_size", _fs(24, 24))
	message.add_theme_color_override("font_color", WQColors.INK_SOFT)
	message.add_theme_constant_override("outline_size", 0)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(message)
	var total: Label = UIKit.display_label(
		"Score: %d / %d" % [score, total_questions()], 28, WQColors.INK)
	total.name = "CompletionScore"
	total.add_theme_font_size_override("font_size", _fs(28, 28))
	total.add_theme_constant_override("outline_size", 0)
	total.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(total)
	# `score` is first-attempt correct, so it IS the accuracy numerator.
	var percent: int = int(round(100.0 * float(score) / float(maxi(total_questions(), 1))))
	var accuracy: Label = UIKit.display_label("Accuracy: %d%%" % percent, 24, WQColors.GREEN_DEEP)
	accuracy.name = "CompletionPercent"
	accuracy.add_theme_font_size_override("font_size", _fs(24, 24))
	accuracy.add_theme_constant_override("outline_size", 0)
	accuracy.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(accuracy)
	var done: Label = UIKit.body_medium_label(
		"Questions completed: %d / %d" % [completed_question_count(), total_questions()], 20, true)
	done.name = "CompletionCompleted"
	done.add_theme_font_size_override("font_size", _fs(20, 20))
	done.add_theme_constant_override("outline_size", 0)
	done.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(done)
	column.add_child(_body("Part 1 Score: %d / %d" % [part1_score, PART1.size()],
		20, WQColors.INK, "CompletionScorePart1"))
	column.add_child(_body("Part 2 Score: %d / %d" % [part2_score, PART2.size()],
		20, WQColors.INK, "CompletionScorePart2"))
	var words: Array[String] = []
	for word: String in TARGETS:
		words.append(word.to_upper())
	column.add_child(_body("Words practiced: %s" % ", ".join(words),
		20, WQColors.GREEN_DEEP, "CompletionWords", true))
	column.add_child(_body(_word_status_text(),
		20, WQColors.INK, "CompletionWordStatus", true))
	column.add_child(_body("Stars earned here: %d" % GameState.best_stars("road"),
		20, WQColors.GOLD_EDGE, "CompletionReward"))
	column.add_child(_body(_review_text(),
		20, WQColors.CORAL_EDGE, "MissedReview", true))
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.name = "CompletionButtons"
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))
	column.add_child(buttons)
	var review: Button = _pill_button("REVIEW WORDS", false, Vector2(230.0, 96.0))
	review.name = "ReviewWordsButton"
	review.pressed.connect(_on_review_words_pressed)
	buttons.add_child(review)
	var replay: Button = _pill_button("REPLAY ACTIVITY", false, Vector2(260.0, 96.0))
	replay.name = "ReplayButton"
	replay.pressed.connect(_on_replay_activity_pressed)
	buttons.add_child(replay)
	var back: Button = _pill_button("BACK TO ROAD", true, Vector2(240.0, 96.0))
	back.name = "BackToRoad"
	back.pressed.connect(_on_home_pressed)
	buttons.add_child(back)
	return panel


## Per-word practice status for the completion screen, derived only from the
## reconciled result lists (never the raw miss history).
func _word_status_text() -> String:
	var parts: Array[String] = []
	for word: String in TARGETS:
		parts.append("%s: %s" % [word, "mastered" if mastered_words.has(word) else "practice"])
	return " · ".join(parts)


## Missed-word review: listen to each word that still needs practice (or to
## all five words when every word was mastered). Speaker buttons here only
## play the female word audio -- they never change any result.
func _build_review() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "ReviewPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", WQStyles.card_elevated())
	var column: VBoxContainer = VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	panel.add_child(column)
	var title: Label = UIKit.display_label("REVIEW WORDS", 48, WQColors.GREEN_DEEP)
	title.name = "ReviewTitle"
	title.add_theme_font_size_override("font_size", _fs(48, 48))
	title.add_theme_constant_override("outline_size", 0)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var review_words: Array[String] = practice_words.duplicate() \
		if not practice_words.is_empty() else TARGETS.duplicate()
	var intro_text: String = ("Tap a word to hear it again:" if not practice_words.is_empty()
		else "All five words mastered! Tap a word to hear it again:")
	var intro: Label = UIKit.body_medium_label(intro_text, 24, true, true)
	intro.name = "ReviewIntro"
	intro.add_theme_font_size_override("font_size", _fs(24, 24))
	intro.add_theme_color_override("font_color", WQColors.INK_SOFT)
	intro.add_theme_constant_override("outline_size", 0)
	intro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(intro)
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "ReviewWordRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))
	column.add_child(row)
	for word: String in review_words:
		var chip: Button = _pill_button(word, false, Vector2(160.0, 96.0))
		chip.name = "ReviewWord_%s" % word
		chip.icon = ArtLibrary.UI_ACTIVITY_SOUND
		chip.add_theme_constant_override("icon_max_width", int(round(UIKit.px(28.0))))
		chip.add_theme_constant_override("h_separation", int(round(UIKit.px(8.0))))
		chip.pressed.connect(_on_review_word_pressed.bind(word))
		row.add_child(chip)
	column.add_child(_body(_review_text(), 20, WQColors.CORAL_EDGE, "ReviewText", true))
	var back_results: Button = _pill_button("BACK TO RESULTS", true, Vector2(280.0, 96.0))
	back_results.name = "BackToResults"
	back_results.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back_results.pressed.connect(_on_back_to_results_pressed)
	column.add_child(back_results)
	return panel


func _on_review_words_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	phase = "review"
	_rebuild()


func _on_back_to_results_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	phase = "complete"
	_rebuild()


func _on_review_word_pressed(word: String) -> void:
	_play_word(word)


# -----------------------------------------------------------------------------
# Gameplay
# -----------------------------------------------------------------------------

func total_questions() -> int:
	return PART1.size() + PART2.size()


func completed_question_count() -> int:
	if phase == "complete":
		return total_questions()
	return clampi(item_index, 0, total_questions())


func _current_part() -> int:
	# Phase is authoritative: at the boundary both parts would otherwise report index 0.
	return 2 if phase == "part2" or phase == "complete" else 1


func _item() -> Dictionary:
	if _current_part() == 1:
		return PART1[clampi(item_index, 0, PART1.size() - 1)] as Dictionary
	return PART2[clampi(item_index - PART1.size(), 0, PART2.size() - 1)] as Dictionary


func _choices() -> Array:
	return _item()["choices"] as Array


func _target() -> String:
	return str(_item()["target"])


func _sentence() -> String:
	return str(_item().get("sentence", ""))


func _part_score() -> int:
	return part1_score if _current_part() == 1 else part2_score


func _progress_text() -> String:
	return "%d / %d" % [mini(item_index + 1, total_questions()), total_questions()]


func _normalise(value: String) -> String:
	return value.strip_edges().to_lower().trim_suffix(".").trim_suffix(",") \
		.trim_suffix("!").trim_suffix("?")


## Clears every result accumulator for a fresh attempt. Kept in one place so START and
## REPLAY ACTIVITY can never leave stale per-word state behind.
func _reset_result_state() -> void:
	missed.clear()
	correct_words.clear()
	attempts_by_item.clear()
	item_results.clear()
	word_result_stats.clear()
	mastered_words.clear()
	practice_words.clear()
	retried_words.clear()
	first_try_words.clear()
	answered = false
	tried = false
	wrong_choice = ""
	review_open = false


## Authoritative result calculation. Every word result comes from the per-item answer log
## (attempts, final correctness and first-try correctness), reconciled with the number of
## questions that actually target that word. Nothing here reads the raw `missed` history.
func _compute_results() -> Dictionary:
	var stats: Dictionary = {}
	for word: String in TARGETS:
		stats[word] = {
			"presented": 0, "correct": 0, "attempts": 0, "first_try": 0,
			"retried_ok": 0,
		}
	for index: int in PART1.size():
		var word: String = str((PART1[index] as Dictionary).get("target", ""))
		if stats.has(word):
			var slot: Dictionary = stats[word] as Dictionary
			slot["presented"] = int(slot["presented"]) + 1
	for index: int in PART2.size():
		var word: String = str((PART2[index] as Dictionary).get("target", ""))
		if stats.has(word):
			var slot: Dictionary = stats[word] as Dictionary
			slot["presented"] = int(slot["presented"]) + 1
	for key: String in item_results:
		var record: Dictionary = item_results[key] as Dictionary
		var word: String = str(record.get("target", ""))
		if not stats.has(word):
			continue
		var slot: Dictionary = stats[word] as Dictionary
		var attempts: int = int(record.get("attempts", 0))
		var correct: bool = bool(record.get("correct", false))
		slot["attempts"] = int(slot["attempts"]) + attempts
		if correct:
			slot["correct"] = int(slot["correct"]) + 1
			# Only an item that ended correct after extra attempts counts as a successful
			# retry. Wrong-and-unfinished items must not be reported as "mastered after retry".
			if attempts > 1:
				slot["retried_ok"] = int(slot["retried_ok"]) + 1
		if bool(record.get("first_try", false)):
			slot["first_try"] = int(slot["first_try"]) + 1

	var mastered: Array[String] = []
	var practice: Array[String] = []
	var retried: Array[String] = []
	var first_try_all: Array[String] = []
	for word: String in TARGETS:
		var slot: Dictionary = stats[word] as Dictionary
		var presented: int = int(slot["presented"])
		var correct: int = int(slot["correct"])
		# A word is mastered only when every question targeting it ended correctly.
		if presented > 0 and correct >= presented:
			mastered.append(word)
		else:
			practice.append(word)
		# A successful retry is an item answered wrong first and then answered correctly.
		# Such a word can still be fully mastered in the end.
		if int(slot["retried_ok"]) > 0:
			retried.append(word)
		if presented > 0 and int(slot["first_try"]) >= presented:
			first_try_all.append(word)
	return {
		"stats": stats,
		"mastered": mastered,
		"practice": practice,
		"retried": retried,
		"first_try": first_try_all,
	}


func _review_text() -> String:
	if practice_words.is_empty() and mastered_words.size() == TARGETS.size():
		if retried_words.is_empty():
			return "All 5 words mastered!"
		return "All 5 words mastered! Needed a retry: %s" % ", ".join(retried_words)
	var text: String = "Words to practice: %s" % (
		", ".join(practice_words) if not practice_words.is_empty() else "none")
	if not retried_words.is_empty():
		text += " | Mastered after retries: %s" % ", ".join(retried_words)
	return text


func _record_miss(word: String) -> void:
	var normalised: String = _normalise(word)
	for existing: String in missed:
		if _normalise(existing) == normalised:
			return
	missed.append(normalised)


## Female-voice helpers, identical to Road LEARN/EXPLORE/SIMULATE: the Zira
## SIMULATE recording bank first, otherwise platform TTS restricted to a
## verified female voice (fail-closed `false` instead of ever falling back to
## a male/default voice). All five target words have Zira clips; the Part 2
## sentences have no clips and are served by female TTS by design.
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


func _play_word(word: String) -> void:
	WordTrailAudio.stop()
	last_audio_request = word
	last_audio_ok = _speak_word_female(word)
	# Generic status text only: in Part 1 the spoken target is never printed
	# back as an orthographic reveal (EXPLORE/SIMULATE precedent).
	if _status_label != null and is_instance_valid(_status_label):
		_status_label.text = ("Listen carefully!" if last_audio_ok
			else "No voice available - read the words yourself.")


func _play_sentence() -> void:
	WordTrailAudio.stop()
	last_audio_request = _sentence()
	last_audio_ok = _speak_sentence_female(last_audio_request)
	if _status_label != null and is_instance_valid(_status_label):
		_status_label.text = ("Listen to the sentence!" if last_audio_ok
			else "No voice available - read the sentence yourself.")


## The single current-item utterance: Part 1 speaks the requested word,
## Part 2 speaks the full sentence. LISTEN, REPLAY and item-entry autoplay
## all route here; it only ever plays audio, never changes answers or score.
func _play_current() -> void:
	if _current_part() == 2:
		_play_sentence()
	else:
		_play_word(_target())
	_presentation_point(_target())


func _on_start_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	_reset_result_state()
	phase = "part1"
	item_index = 0
	_rebuild()
	_play_current()


func _on_listen_pressed() -> void:
	if completed:
		return
	listen_count += 1
	_play_current()


func _on_replay_pressed() -> void:
	if completed:
		return
	replay_count += 1
	_play_current()


func _on_say_word_pressed() -> void:
	if completed:
		return
	listen_count += 1
	_play_word(_target())


func _style_word_button(button: Button, state: String) -> void:
	if button == null or not is_instance_valid(button):
		return
	var is_signpost: bool = button.name.begins_with("Choice_") and button.get_parent() != null \
		and button.get_parent().name.begins_with("SignpostMount_")
	var fill: Color = WORD_COLORS.get(button.text, WQColors.CREAM)
	var edge: Color = WQColors.BORDER_WOOD
	if is_signpost:
		edge = WQColors.WOOD_DARK
	if state == "correct":
		fill = WQColors.GREEN_LIGHT
		edge = WQColors.GREEN_DEEP
	elif state == "wrong":
		fill = WQColors.CORAL
		edge = WQColors.CORAL_EDGE
	elif state == "disabled":
		fill = fill.lerp(Color(0.78, 0.78, 0.78), 0.35)
	if is_signpost:
		var box: StyleBoxFlat = WQStyles.signpost(fill, state)
		for state_name: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			button.add_theme_stylebox_override(state_name, box.duplicate())
	else:
		for state_name: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			button.add_theme_stylebox_override(state_name,
				WQStyles.answer(fill, edge, state))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _word_button(text: String, signpost: bool) -> Button:
	var node: Button = Button.new()
	node.name = "Choice_%s" % text
	node.text = text
	node.focus_mode = Control.FOCUS_NONE
	node.clip_text = false
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.custom_minimum_size = Vector2(
		maxf(UIKit.px(_lv(220.0, 180.0, 150.0)), 88.0),
		maxf(UIKit.px(_lv(120.0, 104.0, 96.0)), 88.0))
	node.add_theme_font_override("font", UIKit.font_display_face())
	node.add_theme_font_size_override("font_size", _fs(40, 40))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_focus_color", "font_disabled_color"]:
		node.add_theme_color_override(state, WQColors.INK)
	# No speaker icon on answer signs: tapping a choice submits an answer,
	# it never plays audio (SIMULATE _choice_sign precedent). Audio lives on
	# the separate LISTEN/REPLAY/SAY WORD controls in the answer panel.
	_style_word_button(node, "normal")
	node.pressed.connect(_on_choice_pressed.bind(text, node))
	return node


func _on_choice_pressed(choice: String, chosen: Button) -> void:
	if answered or completed:
		return
	var expected: String = _target()
	last_tapped = choice
	answered = true
	var key: String = str(item_index)
	attempts_by_item[key] = int(attempts_by_item.get(key, 0)) + 1
	# The per-item record is the authoritative result data. A wrong first attempt is kept
	# as an attempt, but a later correct answer still records final correctness.
	var record: Dictionary = item_results.get(key, {
		"target": expected, "part": _current_part(),
		"attempts": 0, "correct": false, "first_try": false,
	}) as Dictionary
	record["attempts"] = int(record.get("attempts", 0)) + 1
	WordTrailAudio.stop()
	for button: Button in _choice_buttons:
		_style_word_button(button, "normal")
	var correct: bool = _normalise(choice) == _normalise(expected)
	if correct:
		record["correct"] = true
		record["first_try"] = (int(record["attempts"]) == 1)
	item_results[key] = record
	if correct:
		answered = true
		wrong_choice = ""
		# First-attempt scoring: only a first-try correct answer earns the
		# point. A retried correct answer completes the item and practices
		# the word, but never inflates the first-attempt score/accuracy.
		if int(record["attempts"]) == 1:
			score += 1
			if _current_part() == 1:
				part1_score += 1
			else:
				part2_score += 1
		if not correct_words.has(expected):
			correct_words.append(expected)
		if _score_label != null and is_instance_valid(_score_label):
			_score_label.text = "Score: %d / %d" % [score, total_questions()]
		_style_word_button(chosen, "correct")
		for button: Button in _choice_buttons:
			if button != chosen:
				_style_word_button(button, "disabled")
			button.disabled = true
		Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
		_show_feedback(SUCCESS, true)
		_refresh_progress()
		_refresh_next()
		_presentation_point(_target())
	else:
		tried = true
		wrong_choice = choice
		_record_miss(expected)
		_style_word_button(chosen, "wrong")
		chosen.disabled = true
		Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
		_show_feedback(RETRY, false)
		# A wrong answer is a learning attempt: let the learner listen again and retry.
		answered = false
		_refresh_progress()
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


func _on_next_pressed() -> void:
	if not answered:
		return
	next_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	var part: int = _current_part()
	item_index += 1
	answered = false
	tried = false
	wrong_choice = ""
	if part == 1 and item_index >= PART1.size():
		phase = "part2"
	elif part == 2 and item_index >= total_questions():
		_finish()
		return
	_rebuild()
	_play_current()


func _finish() -> void:
	completed = true
	phase = "complete"
	var total: int = total_questions()
	# One authoritative result set for the screen, the save record and progression.
	var results: Dictionary = _compute_results()
	word_result_stats = results["stats"] as Dictionary
	mastered_words = results["mastered"] as Array[String]
	practice_words = results["practice"] as Array[String]
	retried_words = results["retried"] as Array[String]
	first_try_words = results["first_try"] as Array[String]
	# One reward per playthrough. A replay only records again when the
	# first-attempt score improved over the STORED best (not just this
	# instance's var), so reopening the screen cannot duplicate attempts or
	# stars and a weaker replay can never lower the stored best.
	var prior_saved: Dictionary = GameState.word_trail.get(SAVE_KEY, {}) as Dictionary
	var prior_best: int = int(prior_saved.get("best_score", prior_saved.get("score", -1)))
	if recorded_best_score > prior_best:
		prior_best = recorded_best_score
	var worth_recording: bool = prior_best < 0 or score > prior_best
	if worth_recording:
		recorded_best_score = score
		# One batched save for every write (EXPLORE/SIMULATE pattern): the
		# recorders' own save_progress() no-ops while the batch is suspended
		# and end_batch() persists the whole payload exactly once.
		GameState.begin_batch()
		var d: Dictionary = GameState.word_trail.duplicate(true)
		d[SAVE_KEY] = {
			"score": score,
			"best_score": maxi(prior_best, score),
			"part1_score": part1_score,
			"part2_score": part2_score,
			"total": total,
			"missed": practice_words.duplicate(),
			"practiced": mastered_words.duplicate(),
			"attempts": attempts_by_item.duplicate(true),
			"mastered": mastered_words.duplicate(),
			"practice": practice_words.duplicate(),
			"retried": retried_words.duplicate(),
			"first_try": first_try_words.duplicate(),
			"word_stats": word_result_stats.duplicate(true),
			"item_results": item_results.duplicate(true),
			"attempt_history": missed.duplicate(),
			"completed": true,
		}
		GameState.word_trail = d
		# The authoritative step4 completion path unlocks the next destination and awards
		# stars exactly once per (improved) attempt, never from a presentation layer guess.
		GameState.record_word_trail_step("road", "step4", score, total, practice_words)
		GameState.record_attempt("road", score, total)
		GameState.record_competency("EN3VWK-I-1", float(score) / float(maxi(total, 1)))
		GameState.end_batch()
		Session1Audio.play_sfx(Session1Audio.KEY_COMPLETE)
	else:
		recorded_best_score = maxi(recorded_best_score, prior_best)
	completion_recorded = true
	if _presentation != null:
		_presentation.set_walking(false)
	_rebuild()


func _on_replay_activity_pressed() -> void:
	replay_activity_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	phase = "part1"
	item_index = 0
	part1_score = 0
	part2_score = 0
	score = 0
	_reset_result_state()
	completed = false
	completion_recorded = false
	_rebuild()
	_play_current()


func _on_home_pressed() -> void:
	home_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if suppress_navigation:
		return
	GameState.active_session_id = "road"
	SceneRouter.goto_scene_faded(WORD_TRAIL_SCENE)


# -----------------------------------------------------------------------------
# Helpers and custom-draw road art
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
	# EXPLORE parity: BOTH dimensions floored at 88px (this screen previously
	# floored height at 44px, below the 88x88 touch-target rule).
	node.custom_minimum_size = Vector2(
		maxf(UIKit.px(min_size.x), UIKit.px(88.0)),
		maxf(UIKit.px(min_size.y), UIKit.px(88.0)))
	node.add_theme_font_override("font", UIKit.font_display_face())
	node.add_theme_font_size_override("font_size", _fs(26, 26))
	var ink: Color = WQColors.CREAM_LIGHT if primary else WQColors.INK
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		node.add_theme_color_override(state, ink)
	var kind: String = "primary" if primary else "secondary"
	node.add_theme_stylebox_override("normal", WQStyles.button(kind))
	node.add_theme_stylebox_override("hover", WQStyles.button(kind, "hover"))
	node.add_theme_stylebox_override("focus", WQStyles.button(kind, "focus"))
	node.add_theme_stylebox_override("pressed", WQStyles.button(kind, "pressed"))
	node.add_theme_stylebox_override("hover_pressed", WQStyles.button(kind, "pressed"))
	node.add_theme_stylebox_override("disabled", WQStyles.button("disabled"))
	return node


## Wooden post beneath a Part 1 answer sign.
class WoodenPost extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		if r.size.x <= 1.0 or r.size.y <= 1.0:
			return
		var w: float = r.size.x * 0.13
		var x: float = r.get_center().x - w * 0.5
		var plate: Rect2 = Rect2(r.size.x * 0.03, 0.0, r.size.x * 0.94, r.size.y * 0.66)
		plate.position.y += 2.0
		draw_rect(plate, Color(0.32, 0.19, 0.08, 0.28))
		draw_rect(Rect2(x, r.size.y * 0.24, w, r.size.y * 0.76), Color(0.50, 0.31, 0.14))
		draw_rect(Rect2(x + w * 0.16, r.size.y * 0.24, w * 0.26, r.size.y * 0.76),
			Color(0.74, 0.52, 0.28, 0.70))
