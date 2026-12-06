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
## EXPLORE and SIMULATE screens. It uses the shared UI kit, theme, audio and progression
## helpers; it does not introduce a second save system, router or activity framework.
##
## Content is authored here as constants, matching activities 1-3, because the shipped JSON
## belongs to the existing WordTrailSession flow and must not be changed. Nothing in this
## file overwrites another activity's record: the additive key is `road_activity4_play`.
## Completing step4 also goes through GameState.record_word_trail_step()/record_attempt(),
## which is the existing authoritative path that awards stars and unlocks the next place.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")
const WordTrailAudio = preload("res://scripts/ui/word_trail_audio.gd")
const WQStyles = preload("res://scripts/ui/word_quest_styles.gd")
const WQColors = preload("res://resources/ui/theme/WordQuestColors.gd")
const WQType = preload("res://resources/ui/theme/WordQuestTypography.gd")
const StorybookBackdrop = preload("res://scripts/ui/components/road_storybook_backdrop.gd")

const WORD_TRAIL_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"
const SAVE_KEY: String = "road_activity4_play"

const TARGETS: Array[String] = ["we", "can", "help", "said", "and"]
const DESTINATION_TEXT: String = "DESTINATION: ROAD"
const TITLE_TEXT: String = "The Safe Road Word Trail"
const BADGE_TEXT: String = "PLAY"
const HOME_TEXT: String = "HOME"

const INTRO_INSTRUCTION: String = (
	"Listen to the word, choose the correct answer, and follow the road "
	+ "to finish your word adventure!")
const INTRO_STEPS: Array[String] = [
	"1. Listen to the word spoken by the app.",
	"2. Choose the correct answer from the three road signs.",
	"3. Tap REPLAY whenever you want to hear the word again.",
	"4. In Part 2, find the requested word inside a sentence.",
	"5. Follow the trail and collect all five word milestones.",
	"6. Finish all 20 questions to complete your word adventure!",
]
const CHALLENGE: String = (
	"Can you follow the whole trail and find every word? Keep going -- you can do it!")
const REMINDER: String = "Stay on the safe walking path and listen carefully!"
const PART1_INSTRUCTION: String = "Listen to the word. Tap the road sign that matches it."
const PART2_INSTRUCTION: String = "Read the sentence. Tap the word the app asks you to find."
const COMPLETION_TITLE: String = "Road Word Trail Completed!"
const COMPLETION_MESSAGE: String = (
	"Congratulations! You followed the safe road and finished your word adventure.")
const SUCCESS: String = "Great job! That's the word!"
const RETRY: String = "Good try! Listen again and choose the word you heard."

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
	{"sentence": "We can help.", "target": "can", "choices": ["and", "can", "said"]},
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
var completed: bool = false
var completion_recorded: bool = false
var recorded_best_score: int = -1
var home_press_count: int = 0
var next_press_count: int = 0
var listen_count: int = 0
var replay_count: int = 0
var replay_activity_count: int = 0
var last_audio_request: String = ""
var last_audio_ok: bool = false
var last_tapped: String = ""

var _status_label: Label = null
var _score_label: Label = null
var _choice_buttons: Array[Button] = []
var _markers: Array[Control] = []


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	_rebuild()
	if not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)


func _exit_tree() -> void:
	WordTrailAudio.stop()


func _on_viewport_resized() -> void:
	_rebuild()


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
	var view: Vector2 = _layout_size()
	var width: float = view.x
	var base: int = desktop
	if width < 1100.0:
		base = (maxi(mobile, int(round(float(desktop) * 0.95)))
			if width >= 900.0 else mobile)
	if _portrait():
		return mini(38, maxi(11, int(round(float(base) * 1.45))))
	if _compact_landscape():
		var ratio: float = clampf(view.y / 680.0, 0.66, 1.0)
		if _narrow_landscape():
			ratio *= 0.84
		return maxi(11, int(round(float(base) * ratio)))
	return base


func _clear() -> void:
	WordTrailAudio.stop()
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_status_label = null
	_score_label = null
	_choice_buttons.clear()
	_markers.clear()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	_clear()
	UIKit.begin(_layout_size())
	add_child_with_name(StorybookBackdrop.create(), "RoadStorybookBackdrop")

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
	page.add_theme_constant_override("margin_top", int(round(UIKit.px(_lv(8.0, 2.0, 1.0)))))
	page.add_theme_constant_override("margin_bottom", int(round(UIKit.px(_lv(8.0, 2.0, 1.0)))))
	scroll.add_child(page)
	var column: VBoxContainer = VBoxContainer.new()
	column.name = "PageColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	page.add_child(column)

	if _portrait():
		var top_spacer: Control = Control.new()
		top_spacer.name = "TopSpacer"
		top_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(top_spacer)

	if phase == "intro":
		column.add_child(_build_intro())
	elif phase == "complete":
		column.add_child(_build_completion())
	else:
		column.add_child(_build_hud())
		column.add_child(_build_stage())
		column.add_child(_build_progress_trail())
		column.add_child(_build_answer_panel())

	if _portrait():
		var bottom_spacer: Control = Control.new()
		bottom_spacer.name = "BottomSpacer"
		bottom_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		bottom_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(bottom_spacer)


func add_child_with_name(node: Node, node_name: String) -> void:
	node.name = node_name
	add_child(node)


# -----------------------------------------------------------------------------
# Introduction
# -----------------------------------------------------------------------------

func _build_intro() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "IntroPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", WQStyles.instruction())
	var row: BoxContainer = (VBoxContainer.new() if _portrait() else HBoxContainer.new())
	row.add_theme_constant_override("separation", int(round(UIKit.px(16.0))))
	panel.add_child(row)

	var board: PanelContainer = PanelContainer.new()
	board.name = "IntroTitleBoard"
	board.custom_minimum_size = Vector2(
		UIKit.px(_lv(320.0, 260.0, 210.0)), UIKit.px(_lv(180.0, 150.0, 126.0)))
	if _portrait():
		board.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	board.add_theme_stylebox_override("panel", WQStyles.wooden_sign_compact())
	var board_col: VBoxContainer = VBoxContainer.new()
	board_col.alignment = BoxContainer.ALIGNMENT_CENTER
	board.add_child(board_col)
	var dest: Label = UIKit.display_label(DESTINATION_TEXT, 13, Color(1.0, 0.94, 0.76))
	dest.add_theme_font_size_override("font_size", _fs(13, 14))
	dest.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	dest.add_theme_constant_override("outline_size", 2)
	board_col.add_child(dest)
	var title: Label = UIKit.display_label(TITLE_TEXT, 23, Color(1.0, 0.96, 0.80))
	title.name = "ActivityTitle"
	title.add_theme_font_size_override("font_size", _fs(23, 24))
	title.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	title.add_theme_constant_override("outline_size", 3)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	board_col.add_child(title)
	var badge: Label = UIKit.display_label(BADGE_TEXT, 18, WQColors.GREEN_DEEP)
	badge.name = "ActivityBadge"
	badge.add_theme_font_size_override("font_size", _fs(18, 19))
	badge.add_theme_constant_override("outline_size", 0)
	board_col.add_child(badge)
	row.add_child(board)

	var details: VBoxContainer = VBoxContainer.new()
	details.name = "IntroDetails"
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	row.add_child(details)
	var instruction: Label = UIKit.display_label(INTRO_INSTRUCTION, 18, WQColors.GREEN_DEEP)
	instruction.name = "IntroInstruction"
	instruction.add_theme_font_size_override("font_size", _fs(18, 19))
	instruction.add_theme_constant_override("outline_size", 0)
	instruction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	instruction.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_child(instruction)
	for step: String in INTRO_STEPS:
		details.add_child(_body(step, 15, WQColors.INK, "IntroStep", _portrait()))
	details.add_child(_body(CHALLENGE, 15, WQColors.GREEN_DEEP, "ChallengeText", true))
	details.add_child(_body(REMINDER, 15, WQColors.CORAL_EDGE, "ReminderText", true))
	# Readable preview of the five target words, plus the milestone trail below it.
	var preview: HBoxContainer = HBoxContainer.new()
	preview.name = "WordPreview"
	preview.alignment = BoxContainer.ALIGNMENT_CENTER
	preview.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	for word: String in TARGETS:
		var chip: PanelContainer = PanelContainer.new()
		chip.name = "WordChip_%s" % word
		var chip_box: StyleBoxFlat = WQStyles.answer(
			WORD_COLORS.get(word, WQColors.CREAM), WQColors.WOOD_DARK)
		chip_box.content_margin_left = UIKit.px(10.0)
		chip_box.content_margin_right = UIKit.px(10.0)
		chip_box.content_margin_top = UIKit.px(2.0)
		chip_box.content_margin_bottom = UIKit.px(2.0)
		chip.add_theme_stylebox_override("panel", chip_box)
		var chip_label: Label = UIKit.display_label(word.to_upper(), 16, WQColors.INK)
		chip_label.name = "WordPreview_%s" % word
		chip_label.add_theme_font_size_override("font_size", _fs(16, 17))
		chip_label.add_theme_constant_override("outline_size", 0)
		chip.add_child(chip_label)
		preview.add_child(chip)
	details.add_child(preview)
	details.add_child(_build_progress_trail())
	var start: Button = _pill_button("START PLAY", true, Vector2(200.0, 52.0))
	start.name = "StartButton"
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start.pressed.connect(_on_start_pressed)
	details.add_child(start)
	return panel


# -----------------------------------------------------------------------------
# Gameplay HUD / road stage / answer panel
# -----------------------------------------------------------------------------

func _build_hud() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "TopRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	var title: Label = UIKit.display_label(
		"Part %d - %s" % [_current_part(),
		"Listen and Choose" if _current_part() == 1 else "Find the Word"], 18, WQColors.INK)
	title.name = "ActivityTitle"
	title.add_theme_font_size_override("font_size", _fs(18, 19))
	title.add_theme_constant_override("outline_size", 0)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	var progress: Label = UIKit.display_label(_progress_text(), 16, WQColors.INK_SOFT)
	progress.name = "ProgressText"
	progress.add_theme_font_size_override("font_size", _fs(16, 17))
	progress.add_theme_constant_override("outline_size", 0)
	row.add_child(progress)
	var counter: PanelContainer = PanelContainer.new()
	counter.name = "ScorePanel"
	counter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var box: StyleBoxFlat = WQStyles.instruction()
	box.content_margin_top = UIKit.px(3.0)
	box.content_margin_bottom = UIKit.px(3.0)
	box.content_margin_left = UIKit.px(8.0)
	box.content_margin_right = UIKit.px(8.0)
	counter.add_theme_stylebox_override("panel", box)
	var score: Label = UIKit.display_label(
		"Score: %d / %d" % [score, total_questions()], 15, WQColors.GREEN_DEEP)
	score.name = "ScoreCount"
	score.add_theme_font_size_override("font_size", _fs(15, 16))
	score.add_theme_constant_override("outline_size", 0)
	_score_label = score
	counter.add_child(score)
	row.add_child(counter)
	var home: Button = _pill_button(HOME_TEXT, true, Vector2(110.0, 48.0))
	home.name = "HomeButton"
	home.icon = ArtLibrary.UI_ICON_HOME
	home.add_theme_constant_override("icon_max_width", int(round(UIKit.px(20.0))))
	home.add_theme_constant_override("h_separation", int(round(UIKit.px(6.0))))
	home.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if _compact_landscape():
		home.custom_minimum_size = Vector2(
			maxf(UIKit.px(110.0), 104.0), maxf(UIKit.px(48.0), 44.0))
	home.pressed.connect(_on_home_pressed)
	row.add_child(home)
	return row


func _build_stage() -> Control:
	var stage: PanelContainer = PanelContainer.new()
	stage.name = "PlayStage"
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.custom_minimum_size = Vector2(0.0, UIKit.px(_lv(250.0, 206.0, 176.0)))
	var frame: StyleBoxFlat = WQStyles.card_soft()
	frame.bg_color = Color(1.0, 0.99, 0.94, 0.45)
	stage.add_theme_stylebox_override("panel", frame)
	var holder: Control = Control.new()
	holder.name = "StageHolder"
	holder.custom_minimum_size = Vector2(0.0, UIKit.px(_lv(234.0, 194.0, 166.0)))
	stage.add_child(holder)

	var road: RoadPath = RoadPath.new()
	road.name = "RoadPath"
	UIKit.full_rect(road)
	holder.add_child(road)

	_choice_buttons.clear()
	if _current_part() == 1:
		_build_signpost_row(holder)
	else:
		_build_sentence_row(holder)
	return stage


## Part 1: three wooden road signs standing along the safe walking path.
func _build_signpost_row(holder: Control) -> void:
	var ids: Array[String] = ["ana", "bino", "carlo", "daisy"]
	var friend_w: float = _lv(78.0, 58.0, 46.0)
	for index: int in ids.size():
		var x: float = UIKit.px(float(index) * 88.0 + 12.0)
		var shadow: GroundShadow = GroundShadow.new()
		shadow.name = "FriendShadow_%s" % ids[index]
		shadow.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		shadow.offset_left = x + UIKit.px(friend_w * 0.14)
		shadow.offset_right = x + UIKit.px(friend_w * 0.86)
		shadow.offset_top = -UIKit.px(14.0)
		shadow.offset_bottom = -UIKit.px(4.0)
		holder.add_child(shadow)
		var friend: TextureRect = ArtLibrary.sprite(
			ArtLibrary.character(ids[index]),
			Vector2(UIKit.px(friend_w), UIKit.px(friend_w)))
		friend.name = "Friend_%s" % ids[index]
		friend.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		friend.offset_left = x
		friend.offset_right = x + UIKit.px(friend_w)
		friend.offset_top = -UIKit.px(friend_w + 10.0)
		friend.offset_bottom = -UIKit.px(10.0)
		holder.add_child(friend)

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "SignpostRow"
	row.set_anchors_preset(Control.PRESET_TOP_WIDE)
	row.offset_left = UIKit.px(6.0)
	row.offset_right = -UIKit.px(6.0)
	row.offset_top = UIKit.px(_lv(38.0, 30.0, 24.0))
	row.offset_bottom = UIKit.px(_lv(184.0, 156.0, 138.0))
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(
		round(UIKit.px(_lv(28.0, 16.0, 8.0)))))
	holder.add_child(row)
	for choice: String in _choices():
		var mount: Control = Control.new()
		mount.name = "SignpostMount_%s" % choice
		mount.custom_minimum_size = Vector2(
			UIKit.px(_lv(180.0, 138.0, 110.0)), UIKit.px(_lv(146.0, 128.0, 118.0)))
		var post: WoodenPost = WoodenPost.new()
		post.name = "Post_%s" % choice
		UIKit.full_rect(post)
		mount.add_child(post)
		var button: Button = _word_button(choice, true)
		button.set_anchors_preset(Control.PRESET_TOP_WIDE)
		button.offset_top = 0.0
		button.offset_bottom = -UIKit.px(_lv(44.0, 34.0, 28.0))
		mount.add_child(button)
		row.add_child(mount)
		_choice_buttons.append(button)


## Part 2: a readable parchment sentence board plus three flat word cards. This is
## deliberately a different visual and interaction from Part 1's signposts.
func _build_sentence_row(holder: Control) -> void:
	var board: PanelContainer = PanelContainer.new()
	board.name = "SentenceBoard"
	board.set_anchors_preset(Control.PRESET_TOP_WIDE)
	board.offset_left = UIKit.px(6.0)
	board.offset_right = -UIKit.px(6.0)
	board.offset_top = UIKit.px(_lv(8.0, 6.0, 4.0))
	board.offset_bottom = UIKit.px(_lv(104.0, 86.0, 74.0))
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
	var eyebrow: Label = UIKit.display_label("READ THE SENTENCE", 13, WQColors.WOOD_DARK)
	eyebrow.name = "SentenceEyebrow"
	eyebrow.add_theme_font_size_override("font_size", _fs(13, 14))
	eyebrow.add_theme_constant_override("outline_size", 0)
	eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	board_col.add_child(eyebrow)
	var sentence: Label = UIKit.display_label(_sentence(), 22, WQColors.GREEN_DEEP)
	sentence.name = "SentenceText"
	sentence.add_theme_font_size_override("font_size", _fs(22, 23))
	sentence.add_theme_constant_override("outline_size", 0)
	sentence.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sentence.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sentence.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_col.add_child(sentence)
	var request: Label = UIKit.display_label("Find \"%s\"." % _target(), 18, WQColors.INK)
	request.name = "RequestedWord"
	request.add_theme_font_size_override("font_size", _fs(18, 19))
	request.add_theme_constant_override("outline_size", 0)
	request.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	board_col.add_child(request)
	holder.add_child(board)

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "ChoiceRow"
	row.set_anchors_preset(Control.PRESET_TOP_WIDE)
	row.offset_left = UIKit.px(6.0)
	row.offset_right = -UIKit.px(6.0)
	row.offset_top = UIKit.px(_lv(112.0, 92.0, 80.0))
	row.offset_bottom = UIKit.px(_lv(196.0, 164.0, 146.0))
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(
		round(UIKit.px(_lv(22.0, 12.0, 6.0)))))
	holder.add_child(row)
	for choice: String in _choices():
		var button: Button = _word_button(choice, false)
		button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		row.add_child(button)
		_choice_buttons.append(button)


func _build_progress_trail() -> Control:
	var wrap: PanelContainer = PanelContainer.new()
	wrap.name = "ProgressTrail"
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = WQStyles.card_soft()
	box.content_margin_top = UIKit.px(2.0)
	box.content_margin_bottom = UIKit.px(2.0)
	wrap.add_theme_stylebox_override("panel", box)
	var holder: Control = Control.new()
	holder.name = "TrailHolder"
	holder.custom_minimum_size = Vector2(0.0, maxf(UIKit.px(_lv(66.0, 52.0, 44.0)), 44.0))
	wrap.add_child(holder)

	var line: TrailLine = TrailLine.new()
	line.name = "TrailLine"
	line.set_anchors_preset(Control.PRESET_TOP_WIDE)
	line.offset_top = UIKit.px(_lv(20.0, 16.0, 13.0))
	line.offset_bottom = UIKit.px(_lv(42.0, 34.0, 28.0))
	holder.add_child(line)

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "ProgressPath"
	row.set_anchors_preset(Control.PRESET_TOP_WIDE)
	row.offset_top = 0.0
	row.offset_bottom = UIKit.px(_lv(60.0, 48.0, 40.0))
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(
		round(UIKit.px(_lv(12.0, 6.0, 3.0)))))
	holder.add_child(row)
	_markers.clear()
	for index: int in TARGETS.size():
		var marker: TrailNode = TrailNode.new()
		marker.name = "ProgressMarker_%s" % TARGETS[index]
		marker.word = TARGETS[index]
		marker.step = index + 1
		marker.mastered = correct_words.has(TARGETS[index])
		marker.set_meta("word", TARGETS[index])
		marker.custom_minimum_size = Vector2(
			UIKit.px(_lv(86.0, 70.0, 56.0)), UIKit.px(_lv(56.0, 46.0, 38.0)))
		row.add_child(marker)
		_markers.append(marker)
	return wrap


func _refresh_progress() -> void:
	for marker: Control in _markers:
		if marker is TrailNode:
			(marker as TrailNode).mastered = correct_words.has(
				str(marker.get_meta("word", "")))
			marker.queue_redraw()


func _build_answer_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "AnswerPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	panel.add_theme_stylebox_override("panel", WQStyles.instruction())
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	panel.add_child(column)

	var instruction_text: String = (PART1_INSTRUCTION if _current_part() == 1
		else PART2_INSTRUCTION)
	var instruction: Label = UIKit.body_medium_label(instruction_text, 15, true, true)
	instruction.name = "InstructionText"
	instruction.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	instruction.add_theme_font_size_override("font_size", _fs(15, 16))
	instruction.add_theme_color_override("font_color", WQColors.INK_SOFT)
	instruction.add_theme_constant_override("outline_size", 0)
	column.add_child(instruction)

	var controls: HBoxContainer = HBoxContainer.new()
	controls.name = "ControlsRow"
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	controls.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	column.add_child(controls)
	var listen: Button = _pill_button("LISTEN", true, Vector2(132.0, 50.0))
	listen.name = "ListenButton"
	listen.icon = ArtLibrary.UI_ACTIVITY_SOUND
	listen.add_theme_constant_override("icon_max_width", int(round(UIKit.px(20.0))))
	listen.pressed.connect(_on_listen_pressed)
	controls.add_child(listen)
	var replay: Button = _pill_button("REPLAY", false, Vector2(126.0, 50.0))
	replay.name = "ReplayButton"
	replay.icon = ArtLibrary.UI_ACTIVITY_SOUND
	replay.add_theme_constant_override("icon_max_width", int(round(UIKit.px(18.0))))
	replay.pressed.connect(_on_replay_pressed)
	controls.add_child(replay)
	if _current_part() == 2:
		var say_word: Button = _pill_button("SAY WORD", false, Vector2(140.0, 50.0))
		say_word.name = "SayWordButton"
		say_word.icon = ArtLibrary.UI_ACTIVITY_SOUND
		say_word.add_theme_constant_override("icon_max_width", int(round(UIKit.px(18.0))))
		say_word.pressed.connect(_on_say_word_pressed)
		controls.add_child(say_word)
	_status_label = UIKit.body_medium_label(
		"Tap LISTEN to hear the word." if _current_part() == 1
		else "Read the sentence, then tap LISTEN to hear it.", 14, true, true)
	_status_label.name = "AudioStatus"
	_status_label.add_theme_font_size_override("font_size", _fs(13, 14))
	_status_label.add_theme_color_override("font_color", WQColors.INK_SOFT)
	_status_label.add_theme_constant_override("outline_size", 0)
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_child(_status_label)

	var action: HBoxContainer = HBoxContainer.new()
	action.name = "ActionRegion"
	action.custom_minimum_size = Vector2(0.0, maxf(UIKit.px(46.0), 44.0))
	action.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	column.add_child(action)
	var feedback: PanelContainer = PanelContainer.new()
	feedback.name = "FeedbackPanel"
	feedback.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	feedback.size_flags_vertical = Control.SIZE_EXPAND_FILL
	feedback.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	action.add_child(feedback)
	var next: Button = _pill_button("NEXT", true, Vector2(120.0, 48.0))
	next.name = "NextButton"
	next.visible = false
	next.custom_minimum_size = Vector2(
		maxf(UIKit.px(120.0), 100.0), maxf(UIKit.px(48.0), 44.0))
	next.pressed.connect(_on_next_pressed)
	action.add_child(next)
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

	var title: Label = UIKit.display_label(COMPLETION_TITLE, 24, WQColors.GREEN_DEEP)
	title.name = "CompletionTitle"
	title.add_theme_font_size_override("font_size", _fs(24, 25))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)
	var message: Label = UIKit.body_medium_label(COMPLETION_MESSAGE, 16, true, true)
	message.name = "CompletionMessage"
	message.add_theme_font_size_override("font_size", _fs(16, 17))
	message.add_theme_color_override("font_color", WQColors.INK_SOFT)
	message.add_theme_constant_override("outline_size", 0)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(message)
	var total: Label = UIKit.display_label(
		"Score: %d / %d" % [score, total_questions()], 21, WQColors.INK)
	total.name = "CompletionScore"
	total.add_theme_font_size_override("font_size", _fs(21, 22))
	total.add_theme_constant_override("outline_size", 0)
	column.add_child(total)
	var done: Label = UIKit.body_medium_label(
		"Questions completed: %d / %d" % [completed_question_count(), total_questions()], 16, true)
	done.name = "CompletionCompleted"
	done.add_theme_font_size_override("font_size", _fs(16, 17))
	done.add_theme_constant_override("outline_size", 0)
	column.add_child(done)
	column.add_child(_body("Part 1 Score: %d / %d" % [part1_score, PART1.size()],
		15, WQColors.INK, "CompletionScorePart1"))
	column.add_child(_body("Part 2 Score: %d / %d" % [part2_score, PART2.size()],
		15, WQColors.INK, "CompletionScorePart2"))
	var words: Array[String] = []
	for word: String in TARGETS:
		words.append(word.to_upper())
	column.add_child(_body("Words practiced: %s" % ", ".join(words),
		15, WQColors.GREEN_DEEP, "CompletionWords", true))
	column.add_child(_body("Stars earned here: %d" % GameState.best_stars("road"),
		15, WQColors.GOLD_EDGE, "CompletionReward"))
	column.add_child(_body(_review_text(),
		15, WQColors.CORAL_EDGE, "MissedReview", true))
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.name = "CompletionButtons"
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	column.add_child(buttons)
	var replay: Button = _pill_button("REPLAY ACTIVITY", false, Vector2(220.0, 50.0))
	replay.name = "ReplayButton"
	replay.pressed.connect(_on_replay_activity_pressed)
	buttons.add_child(replay)
	var back: Button = _pill_button("BACK TO ROAD", true, Vector2(200.0, 50.0))
	back.name = "BackToRoad"
	back.pressed.connect(_on_home_pressed)
	buttons.add_child(back)
	return panel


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


func _play_word(word: String) -> void:
	WordTrailAudio.stop()
	last_audio_request = word
	last_audio_ok = WordTrailAudio.speak_word(word)
	if _status_label != null and is_instance_valid(_status_label):
		_status_label.text = ("Listen carefully and repeat '%s' aloud!" % word
			if last_audio_ok else "No voice for '%s' yet - read it aloud yourself." % word)


func _play_sentence() -> void:
	WordTrailAudio.stop()
	last_audio_request = _sentence()
	last_audio_ok = WordTrailAudio.speak_sentence(last_audio_request)
	if _status_label != null and is_instance_valid(_status_label):
		_status_label.text = ("Listen to the sentence!" if last_audio_ok
			else "No voice yet - read the sentence aloud yourself.")


func _on_start_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	_reset_result_state()
	phase = "part1"
	item_index = 0
	_rebuild()


func _on_listen_pressed() -> void:
	if completed:
		return
	listen_count += 1
	if _current_part() == 1:
		_play_word(_target())
	else:
		_play_sentence()


func _on_replay_pressed() -> void:
	if completed:
		return
	replay_count += 1
	if _current_part() == 1:
		_play_word(_target())
	else:
		_play_sentence()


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
		maxf(UIKit.px(_lv(176.0, 136.0, 108.0)), 88.0),
		maxf(UIKit.px(_lv(96.0, 88.0, 88.0)), 88.0))
	node.add_theme_font_override("font", UIKit.font_display_face())
	node.add_theme_font_size_override(
		"font_size", _fs(WQType.SIGNPOST, WQType.SIGNPOST + 1))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_focus_color", "font_disabled_color"]:
		node.add_theme_color_override(state, WQColors.INK)
	if signpost:
		node.icon = ArtLibrary.UI_ACTIVITY_SOUND
		node.add_theme_constant_override("icon_max_width", int(round(UIKit.px(18.0))))
		node.add_theme_constant_override("h_separation", int(round(UIKit.px(4.0))))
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
		Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
		_show_feedback(SUCCESS, true)
		_refresh_progress()
		_reveal_next()
	else:
		tried = true
		_record_miss(expected)
		_style_word_button(chosen, "wrong")
		Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
		_show_feedback(RETRY, false)
		# A wrong answer is a learning attempt: let the learner listen again and retry.
		answered = false


func _show_feedback(message: String, success: bool) -> void:
	var panel: PanelContainer = find_child("FeedbackPanel", true, false) as PanelContainer
	if panel == null:
		return
	for child: Node in panel.get_children():
		panel.remove_child(child)
		child.queue_free()
	panel.add_theme_stylebox_override("panel", WQStyles.feedback(success))
	var label: Label = UIKit.body_medium_label(message, 15, true, true)
	label.name = "Feedback"
	label.add_theme_font_size_override("font_size", _fs(15, 16))
	label.add_theme_color_override("font_color",
		WQColors.GREEN_DEEP if success else WQColors.CORAL_EDGE)
	label.add_theme_constant_override("outline_size", 0)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(label)


func _reveal_next() -> void:
	var next: Button = find_child("NextButton", true, false) as Button
	if next != null:
		next.visible = true


func _on_next_pressed() -> void:
	next_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	var part: int = _current_part()
	item_index += 1
	answered = false
	tried = false
	if part == 1 and item_index >= PART1.size():
		phase = "part2"
	elif part == 2 and item_index >= total_questions():
		_finish()
		return
	_rebuild()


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
	# One reward per playthrough. A replay only records again when the score improved,
	# so a weaker replay can never lower the stored best and stars are never duplicated.
	var worth_recording: bool = recorded_best_score < 0 or score > recorded_best_score
	if worth_recording:
		recorded_best_score = score
		var d: Dictionary = GameState.word_trail.duplicate(true)
		d[SAVE_KEY] = {
			"score": score,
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
		GameState.save_progress()
		Session1Audio.play_sfx(Session1Audio.KEY_COMPLETE)
	completion_recorded = true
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
	node.custom_minimum_size = Vector2(
		maxf(UIKit.px(min_size.x), UIKit.px(88.0)),
		maxf(UIKit.px(min_size.y), 44.0))
	node.add_theme_font_override("font", UIKit.font_display_face())
	node.add_theme_font_size_override(
		"font_size", _fs(WQType.BUTTON - 1, WQType.BUTTON))
	var ink: Color = WQColors.CREAM_LIGHT if primary else WQColors.INK
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		node.add_theme_color_override(state, ink)
	var kind: String = "primary" if primary else "secondary"
	node.add_theme_stylebox_override("normal", WQStyles.button(kind))
	node.add_theme_stylebox_override("hover", WQStyles.button(kind, "hover"))
	node.add_theme_stylebox_override("focus", WQStyles.button(kind, "focus"))
	node.add_theme_stylebox_override("pressed", WQStyles.button(kind, "pressed"))
	node.add_theme_stylebox_override("hover_pressed", WQStyles.button(kind, "pressed"))
	node.add_theme_stylebox_override("disabled", WQStyles.button("disabled"))
	return node


## Painted safe walking path that grounds the road signs and the learner's friends.
class RoadPath extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		if r.size.x <= 1.0 or r.size.y <= 1.0:
			return
		var y: float = r.size.y * 0.80
		var h: float = r.size.y * 0.16
		draw_rect(Rect2(0.0, y, r.size.x, h), Color(1.0, 0.93, 0.76, 0.92))
		draw_line(Vector2(0.0, y), Vector2(r.size.x, y), Color(0.78, 0.55, 0.26), 2.0)
		draw_line(Vector2(0.0, y + h), Vector2(r.size.x, y + h), Color(0.78, 0.55, 0.26), 2.0)
		var step: float = maxf(18.0, UIKit.px(26.0))
		var x: float = step * 0.5
		while x < r.size.x - step * 0.5:
			draw_line(Vector2(x, y + h * 0.5), Vector2(x + step * 0.45, y + h * 0.5),
				Color(0.86, 0.62, 0.28, 0.75), maxf(1.0, UIKit.px(2.0)))
			x += step


## Soft contact shadow for each companion on the safe path.
class GroundShadow extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		if size.x <= 1.0 or size.y <= 1.0:
			return
		draw_set_transform(size * 0.5, 0.0, Vector2(1.0, size.y / size.x))
		draw_circle(Vector2.ZERO, size.x * 0.5, Color(0.20, 0.12, 0.06, 0.20))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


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


## Dashed trail connecting the five target-word milestones.
class TrailLine extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		if r.size.x <= 1.0 or r.size.y <= 1.0:
			return
		var y: float = r.size.y * 0.42
		var step: float = maxf(12.0, UIKit.px(18.0))
		var x: float = 0.0
		while x < r.size.x:
			draw_line(Vector2(x, y), Vector2(minf(x + step * 0.55, r.size.x), y),
				Color(0.78, 0.56, 0.28, 0.85), maxf(2.0, UIKit.px(3.0)))
			x += step


## Circular numbered milestone on the trail. Turns green when the word is answered correctly.
class TrailNode extends Control:
	var word: String = ""
	var step: int = 1
	var mastered: bool = false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		if r.size.x <= 1.0 or r.size.y <= 1.0:
			return
		var palette: Array[Color] = [
			Color(1.0, 0.75, 0.38), Color(0.55, 0.78, 0.95), Color(1.0, 0.57, 0.52),
			Color(0.60, 0.81, 0.52), Color(0.76, 0.62, 0.92)]
		var fill: Color = palette[(step - 1) % palette.size()]
		if mastered:
			fill = Color(0.36, 0.70, 0.36)
		var centre: Vector2 = Vector2(r.size.x * 0.5, r.size.y * 0.42)
		var radius: float = minf(r.size.x, r.size.y) * 0.34
		draw_circle(centre, radius + 2.0, Color(1.0, 0.98, 0.92))
		draw_circle(centre, radius, fill)
		draw_arc(centre, radius, 0.0, TAU, 20, Color(0.38, 0.23, 0.10), 2.0, true)
		var font: Font = UIKit.font_display_face()
		if font != null:
			var fs: int = 13
			var measured: Vector2 = font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs)
			draw_string(font, Vector2(centre.x - measured.x * 0.5, centre.y + fs * 0.34),
				word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fs, Color(0.18, 0.12, 0.07))
			var num: String = str(step)
			var nm: Vector2 = font.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11)
			draw_string(font, Vector2(r.size.x * 0.5 - nm.x * 0.5, r.size.y - 4.0),
				num, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11, Color(0.38, 0.23, 0.10))
