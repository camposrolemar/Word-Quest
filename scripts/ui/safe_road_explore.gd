class_name SafeRoadExplore
extends Control
## Session 2 - ROAD / Activity 2 EXPLORE: The Safe Road Word Trail.
##
## Two five-item parts: listen-and-tap among THREE road signs, then find a requested word in
## a sentence among THREE signs. Content below is the client-supplied sequence verbatim.
## Progress is stored additively in GameState.word_trail["road_activity2_explore"].

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")
const WordTrailAudio = preload("res://scripts/ui/word_trail_audio.gd")
const StorybookBackdrop = preload("res://scripts/ui/components/road_storybook_backdrop.gd")
const WQStyles = preload("res://scripts/ui/word_quest_styles.gd")
const WQColors = preload("res://resources/ui/theme/WordQuestColors.gd")
const WQType = preload("res://resources/ui/theme/WordQuestTypography.gd")

const WORD_TRAIL_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"

const TARGETS: Array[String] = ["we", "can", "help", "said", "and"]
const TITLE_TEXT: String = "The Safe Road Word Trail"
const DESTINATION_TEXT: String = "DESTINATION: ROAD"

const INTRO_STEPS: Array[String] = [
	"1. Listen carefully to the word spoken by the app.",
	"2. Read the three word signs displayed on the screen.",
	"3. Tap the road sign that matches the word you heard.",
	"4. Check the sign's feedback to see if your answer is correct.",
	"5. If you need help, tap REPLAY to hear the word again.",
	"6. Continue until you have practiced all five target words: we, can, help, said, and and.",
]
const CHALLENGE: String = (
	"How many words can you recognize correctly? Listen carefully, choose wisely, and keep learning!")
const REMINDER: String = "Listen carefully, look at the words, and keep trying!"
const PART2_STEPS: Array[String] = [
	"Read or listen to the sentence.",
	"Find the target word named by the app.",
	"Tap the correct word in the sentence.",
]

## Exact client sequences. Choice arrays are in client order and answers come from the target.
const PART1: Array = [
	{"target": "we", "choices": ["we", "can", "help"]},
	{"target": "can", "choices": ["we", "can", "help"]},
	{"target": "help", "choices": ["help", "we", "said"]},
	{"target": "said", "choices": ["and", "help", "said"]},
	{"target": "and", "choices": ["can", "and", "we"]},
]
const PART2: Array = [
	{"sentence": "We can help.", "target": "we", "choices": ["we", "can", "help"]},
	{"sentence": "We can help.", "target": "can", "choices": ["help", "can", "we"]},
	{"sentence": "We can help and share.", "target": "help", "choices": ["can", "we", "help"]},
	{"sentence": "We said we can help.", "target": "said", "choices": ["help", "said", "and"]},
	{"sentence": "We said we can help.", "target": "and", "choices": ["we", "and", "can"]},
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
var answered: bool = false
var completed: bool = false
var completion_recorded: bool = false
var home_press_count: int = 0
var next_press_count: int = 0
var last_audio_request: String = ""
var last_audio_ok: bool = false
var last_tapped: String = ""

var _status_label: Label = null
var _score_label: Label = null
var _choice_buttons: Array[Button] = []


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

	# On tall portrait canvases, centre the whole gameplay block between two flexible
	# spacers so the composition reads as deliberate rather than top-anchored.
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
	var badge: Label = UIKit.display_label("EXPLORE", 18, Color(0.16, 0.46, 0.20))
	badge.name = "ExploreBadge"
	badge.add_theme_font_size_override("font_size", _fs(18, 19))
	badge.add_theme_constant_override("outline_size", 0)
	board_col.add_child(badge)
	row.add_child(board)

	var details: VBoxContainer = VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	row.add_child(details)
	var heading: Label = UIKit.display_label("Instructions", 17, WQColors.GREEN_DEEP)
	heading.add_theme_font_size_override("font_size", _fs(17, 18))
	heading.add_theme_constant_override("outline_size", 0)
	details.add_child(heading)
	for step: String in INTRO_STEPS:
		details.add_child(_body(step, 15, WQColors.INK, "IntroStep", _portrait()))
	details.add_child(_body(CHALLENGE, 15, WQColors.GREEN_DEEP, "ChallengeText", true))
	details.add_child(_body(REMINDER, 15, WQColors.CORAL_EDGE, "ReminderText", true))
	var start: Button = _pill_button("START EXPLORE", true, Vector2(200.0, 52.0))
	start.name = "StartButton"
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start.pressed.connect(_on_start_pressed)
	details.add_child(start)
	return panel


# -----------------------------------------------------------------------------
# Gameplay HUD and road stage
# -----------------------------------------------------------------------------

func _build_hud() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "TopRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	var title: Label = UIKit.display_label(
		"Part %d - %s" % [_current_part(),
		"Listen and Tap" if _current_part() == 1 else "Find the Word"], 18, WQColors.INK)
	title.name = "ActivityTitle"
	title.add_theme_font_size_override("font_size", _fs(18, 19))
	title.add_theme_constant_override("outline_size", 0)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	var progress: Label = UIKit.display_label(
		"Item %d of %d" % [item_index + 1, PART1.size()], 16, WQColors.INK_SOFT)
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
		"Score: %d / %d" % [_part_score(), PART1.size()], 15, WQColors.GREEN_DEEP)
	score.name = "ScoreCount"
	score.add_theme_font_size_override("font_size", _fs(15, 16))
	score.add_theme_constant_override("outline_size", 0)
	_score_label = score
	counter.add_child(score)
	row.add_child(counter)
	var home: Button = _pill_button("HOME", true, Vector2(110.0, 48.0))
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
	stage.name = "ExploreStage"
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.custom_minimum_size = Vector2(0.0, UIKit.px(_lv(246.0, 202.0, 172.0)))
	var frame: StyleBoxFlat = WQStyles.card_soft()
	frame.bg_color = Color(1.0, 0.99, 0.94, 0.45)
	stage.add_theme_stylebox_override("panel", frame)
	var holder: Control = Control.new()
	holder.name = "StageHolder"
	holder.custom_minimum_size = Vector2(0.0, UIKit.px(_lv(230.0, 190.0, 160.0)))
	stage.add_child(holder)

	# Learners walking safely along the path, using the approved character art.
	var ids: Array[String] = ["ana", "bino", "carlo", "daisy"]
	var friend_w: float = _lv(82.0, 62.0, 50.0)
	for index: int in ids.size():
		var x: float = UIKit.px(float(index) * 90.0 + 12.0)
		var shadow: GroundShadow = GroundShadow.new()
		shadow.name = "FriendShadow_%s" % ids[index]
		shadow.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		shadow.offset_left = x + UIKit.px(friend_w * 0.14)
		shadow.offset_right = x + UIKit.px(friend_w * 0.86)
		shadow.offset_top = -UIKit.px(15.0)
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

	_choice_buttons.clear()
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "SignpostRow"
	row.set_anchors_preset(Control.PRESET_TOP_WIDE)
	row.offset_left = UIKit.px(6.0)
	row.offset_right = -UIKit.px(6.0)
	row.offset_top = UIKit.px(_lv(40.0, 32.0, 26.0))
	row.offset_bottom = UIKit.px(_lv(190.0, 164.0, 150.0))
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(
		round(UIKit.px(_lv(30.0, 18.0, 10.0)))))
	holder.add_child(row)
	for choice: String in _choices():
		var mount: Control = Control.new()
		mount.name = "SignpostMount_%s" % choice
		mount.custom_minimum_size = Vector2(
			UIKit.px(_lv(184.0, 142.0, 112.0)), UIKit.px(_lv(150.0, 132.0, 124.0)))
		var post: ExplorePost = ExplorePost.new()
		UIKit.full_rect(post)
		mount.add_child(post)
		var button: Button = _choice_sign(choice)
		button.set_anchors_preset(Control.PRESET_TOP_WIDE)
		button.offset_top = 0.0
		button.offset_bottom = -UIKit.px(_lv(46.0, 36.0, 28.0))
		mount.add_child(button)
		row.add_child(mount)
		_choice_buttons.append(button)
	return stage


func _build_answer_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "AnswerPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	panel.add_theme_stylebox_override("panel", WQStyles.instruction())
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	panel.add_child(column)

	if _current_part() == 1:
		var listen_prompt: Label = UIKit.body_medium_label(
			"Listen to the word. Tap the road sign that matches it.", 15, true, true)
		listen_prompt.name = "InstructionText"
		listen_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		listen_prompt.add_theme_font_size_override("font_size", _fs(15, 16))
		listen_prompt.add_theme_color_override("font_color", WQColors.INK_SOFT)
		listen_prompt.add_theme_constant_override("outline_size", 0)
		column.add_child(listen_prompt)

	if _current_part() == 2:
		var sentence: Label = UIKit.display_label(_item()["sentence"], 24, Color(0.18, 0.42, 0.22))
		sentence.name = "SentenceText"
		sentence.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sentence.add_theme_font_size_override("font_size", _fs(22, 23))
		sentence.add_theme_constant_override("outline_size", 0)
		column.add_child(sentence)
		var request: Label = UIKit.display_label(
			"Tap \"%s\"." % str(_item()["target"]), 18, WQColors.INK)
		request.name = "RequestedWord"
		request.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		request.add_theme_font_size_override("font_size", _fs(18, 19))
		request.add_theme_constant_override("outline_size", 0)
		column.add_child(request)
		for step: String in PART2_STEPS:
			column.add_child(_body(step, 13, WQColors.INK_SOFT, "Part2Step"))

	var controls: HBoxContainer = HBoxContainer.new()
	controls.name = "ControlsRow"
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	controls.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	column.add_child(controls)
	var listen: Button = _pill_button("LISTEN", true, Vector2(140.0, 50.0))
	listen.name = "ListenButton"
	listen.icon = ArtLibrary.UI_ACTIVITY_SOUND
	listen.add_theme_constant_override("icon_max_width", int(round(UIKit.px(20.0))))
	listen.pressed.connect(_on_listen_pressed)
	controls.add_child(listen)
	var replay: Button = _pill_button("REPLAY", false, Vector2(130.0, 50.0))
	replay.name = "ReplayButton"
	replay.pressed.connect(_on_listen_pressed)
	controls.add_child(replay)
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
	var title: Label = UIKit.display_label("EXPLORE Complete!", 24, WQColors.GREEN_DEEP)
	title.name = "CompletionTitle"
	title.add_theme_font_size_override("font_size", _fs(24, 25))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)
	var total: Label = UIKit.display_label(
		"Total score: %d / %d" % [score, PART1.size() + PART2.size()], 20, WQColors.INK)
	total.name = "CompletionScore"
	total.add_theme_font_size_override("font_size", _fs(20, 21))
	total.add_theme_constant_override("outline_size", 0)
	column.add_child(total)
	column.add_child(_body("Part 1 Score: %d / %d" % [part1_score, PART1.size()],
		15, WQColors.INK, "CompletionScorePart1"))
	column.add_child(_body("Part 2 Score: %d / %d" % [part2_score, PART2.size()],
		15, WQColors.INK, "CompletionScorePart2"))
	column.add_child(_body("Words to practice: %s" % (
		", ".join(missed) if not missed.is_empty() else "none"),
		15, WQColors.CORAL_EDGE, "MissedReview", true))
	column.add_child(_body("Listen carefully, look at the words, and keep trying!",
		15, WQColors.GREEN_DEEP, "CompletionMessage", true))
	var back: Button = _pill_button("BACK TO ROAD", true, Vector2(200.0, 50.0))
	back.name = "BackToRoad"
	back.pressed.connect(_on_home_pressed)
	column.add_child(back)
	return panel


# -----------------------------------------------------------------------------
# Gameplay
# -----------------------------------------------------------------------------

func _current_part() -> int:
	# Phase is authoritative during gameplay; item_index alone is ambiguous at the
	# Part 1 -> Part 2 boundary because both parts use a 0-based index.
	return 2 if phase == "part2" or phase == "complete" else 1


func _item() -> Dictionary:
	if _current_part() == 1:
		return PART1[clampi(item_index, 0, PART1.size() - 1)] as Dictionary
	return PART2[clampi(item_index - PART1.size(), 0, PART2.size() - 1)] as Dictionary


func _choices() -> Array:
	return _item()["choices"] as Array


func _target() -> String:
	return str(_item()["target"])


func _part_score() -> int:
	return part1_score if _current_part() == 1 else part2_score


func _normalise(value: String) -> String:
	return value.strip_edges().to_lower().trim_suffix(".").trim_suffix(",") \
		.trim_suffix("!").trim_suffix("?")


func _on_start_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	phase = "part1"
	item_index = 0
	_rebuild()


func _play_current() -> void:
	WordTrailAudio.stop()
	last_audio_request = (_item()["sentence"] if _current_part() == 2 else _target())
	last_audio_ok = (WordTrailAudio.speak_sentence(last_audio_request)
		if _current_part() == 2 else WordTrailAudio.speak_word(last_audio_request))
	if _status_label != null and is_instance_valid(_status_label):
		_status_label.text = ("Listen carefully!" if last_audio_ok
			else "No voice available - read the words yourself.")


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
	node.icon = ArtLibrary.UI_ACTIVITY_SOUND
	node.add_theme_constant_override("icon_max_width", int(round(UIKit.px(18.0))))
	node.add_theme_constant_override("h_separation", int(round(UIKit.px(4.0))))
	node.custom_minimum_size = Vector2(
		maxf(UIKit.px(_lv(184.0, 142.0, 112.0)), 88.0),
		maxf(UIKit.px(_lv(88.0, 72.0, 56.0)), 88.0))
	node.add_theme_font_override("font", UIKit.font_display_face())
	node.add_theme_font_size_override(
		"font_size", _fs(WQType.SIGNPOST, WQType.SIGNPOST + 1))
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
	answered = true
	WordTrailAudio.stop()
	for button: Button in _choice_buttons:
		_style_choice(button, "normal")
	if correct:
		score += 1
		if _current_part() == 1:
			part1_score += 1
		else:
			part2_score += 1
		if _score_label != null and is_instance_valid(_score_label):
			_score_label.text = "Score: %d / %d" % [_part_score(), PART1.size()]
		_style_choice(chosen, "correct")
		for button: Button in _choice_buttons:
			if button != chosen:
				_style_choice(button, "disabled")
		Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
		_show_feedback("Great job! You found the correct word!", true)
		_reveal_next()
	else:
		_record_miss(_target())
		_style_choice(chosen, "wrong")
		Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
		_show_feedback("Try again! Listen carefully and look at the words.", false)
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
	if part == 1 and item_index >= PART1.size():
		phase = "part2"
		item_index = 0
	elif part == 2 and item_index >= PART2.size():
		_finish()
		return
	_rebuild()


func _finish() -> void:
	completed = true
	phase = "complete"
	if not completion_recorded:
		completion_recorded = true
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
		GameState.save_progress()
		Session1Audio.play_sfx(Session1Audio.KEY_COMPLETE)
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
		maxf(UIKit.px(min_size.y), 44.0))
	node.add_theme_font_override("font", UIKit.font_display_face())
	node.add_theme_font_size_override(
		"font_size", _fs(WQType.BUTTON - 1, WQType.BUTTON))
	var ink: Color = Color(1.0, 0.98, 0.92) if primary else WQColors.INK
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


## Soft contact shadow that seats each learner on the road instead of floating.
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


## Wooden post beneath each answer sign.
class ExplorePost extends Control:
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
		draw_rect(Rect2(x - w * 0.35, r.size.y * 0.86, w * 1.7, w * 0.35),
			Color(0.42, 0.25, 0.10, 0.45))
