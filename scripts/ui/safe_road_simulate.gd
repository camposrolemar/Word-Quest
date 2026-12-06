class_name SafeRoadSimulate
extends Control
## Session 2 - ROAD / Activity 3 SIMULATE: The Safe Road Word Trail.
##
## Client-locked content: a discussion, an instruction screen, ten three-choice listening
## items, ten find-the-word-in-the-sentence items, a part transition and a scored finish.
## Progress is stored additively in GameState.word_trail["road_activity3_simulate"].

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")
const WordTrailAudio = preload("res://scripts/ui/word_trail_audio.gd")
const StorybookBackdrop = preload("res://scripts/ui/components/road_storybook_backdrop.gd")
const WQStyles = preload("res://scripts/ui/word_quest_styles.gd")
const WQColors = preload("res://resources/ui/theme/WordQuestColors.gd")
const WQType = preload("res://resources/ui/theme/WordQuestTypography.gd")

const WORD_TRAIL_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"
const SAVE_KEY: String = "road_activity3_simulate"
const TOTAL_ITEMS: int = 20
const PART_SIZE: int = 10

const TITLE_TEXT: String = "The Safe Road Word Trail"
const DESTINATION_TEXT: String = "DESTINATION: ROAD"
const TARGETS: Array[String] = ["we", "can", "help", "said", "and"]

const DISCUSSION_INTRO: String = (
	"The road is part of our community. We see neighbours, signs and messages along the way.")
const DISCUSSION_WHY: String = (
	"High-frequency words help readers understand messages quickly.")
const DISCUSSION_SENTENCE: String = "We can help."
const DISCUSSION_QUESTIONS: Array[String] = [
	"Who can help?", "What does the sentence tell us?",
]
const DISCUSSION_ANSWERS: Array[String] = [
	"We can help.", "It tells us that we can help.",
]

const INSTRUCTIONS: Array[String] = [
	"1. Listen carefully as the app reads the sentence, \"We can help.\"",
	"2. Read the sentence on the screen and look at the picture clues.",
	"3. Tap the word named by the app.",
	"4. In the next activity, choose the correct word from three choices.",
	"5. Listen again or use the picture clues if you need help.",
	"6. Practice the target words: we, can, help, said, and and.",
]
const CHALLENGE: String = (
	"Can you recognize the words and understand the message? "
	+ "Remember, we can help when we work together!")
const PART1_TITLE: String = "Part 1 - Listen and Choose"
const PART2_TITLE: String = "Part 2 - Find the Word in the Sentence"
const SUCCESS: String = "Great job! You found the correct word!"
const RETRY: String = "Try again! Listen carefully and look at the words."
const COMPLETION_CHALLENGE: String = (
	"Can you answer all 20 items and reach the end of the road? "
	+ "Keep trying, listen carefully, and do your best!")

## Ten client-locked listening items. Choice arrays are in client order.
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
## Ten client-locked sentence items. Choice arrays are in client order.
const PART2: Array = [
	{"sentence": "We can help.", "target": "we", "choices": ["we", "can", "help"]},
	{"sentence": "We can help.", "target": "can", "choices": ["we", "can", "help"]},
	{"sentence": "We can help.", "target": "help", "choices": ["we", "can", "help"]},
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

static var suppress_navigation: bool = false

var phase: String = "discussion"
var item_index: int = 0
var part1_score: int = 0
var part2_score: int = 0
var score: int = 0
var answered: bool = false
var completed: bool = false
var completion_recorded: bool = false
var home_press_count: int = 0
var next_press_count: int = 0
var last_audio_request: String = ""
var last_audio_ok: bool = false
var last_tapped: String = ""
var _discussion_reading: bool = false
var item_attempts: Dictionary = {}
var item_resolved: Dictionary = {}
var missed: Array[String] = []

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

	if _portrait():
		column.add_child(_spacer("TopSpacer"))

	match phase:
		"discussion":
			column.add_child(_build_discussion())
		"instructions":
			column.add_child(_build_instructions())
		"part_transition":
			column.add_child(_build_part_transition())
		"complete":
			column.add_child(_build_completion())
		_:
			column.add_child(_build_hud())
			column.add_child(_build_stage())
			column.add_child(_build_answer_panel())
			column.add_child(_build_progress())

	if _portrait():
		column.add_child(_spacer("BottomSpacer"))


func add_child_with_name(node: Node, node_name: String) -> void:
	node.name = node_name
	add_child(node)


func _spacer(node_name: String) -> Control:
	var node: Control = Control.new()
	node.name = node_name
	node.size_flags_vertical = Control.SIZE_EXPAND_FILL
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


# -----------------------------------------------------------------------------
# Discussion and instructions
# -----------------------------------------------------------------------------

func _build_discussion() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "DiscussionPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", WQStyles.instruction())
	var column: VBoxContainer = VBoxContainer.new()
	column.name = "DiscussionColumn"
	column.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	panel.add_child(column)

	# Left/right columns in landscape, stacked in portrait. The sentence card is the
	# teaching anchor; the illustration supports it instead of competing with it.
	var main: BoxContainer = (VBoxContainer.new() if _portrait() else HBoxContainer.new())
	main.name = "DiscussionMain"
	main.add_theme_constant_override("separation", int(round(UIKit.px(18.0))))
	column.add_child(main)
	var details: VBoxContainer = VBoxContainer.new()
	details.name = "DiscussionDetails"
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	main.add_child(details)

	var board: PanelContainer = PanelContainer.new()
	board.name = "DiscussionBoard"
	board.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	board.custom_minimum_size = Vector2(
		UIKit.px(_lv(300.0, 250.0, 210.0)), UIKit.px(_lv(150.0, 124.0, 108.0)))
	board.add_theme_stylebox_override("panel", WQStyles.wooden_sign_compact())
	board.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var board_col: VBoxContainer = VBoxContainer.new()
	board_col.alignment = BoxContainer.ALIGNMENT_CENTER
	board.add_child(board_col)
	var dest: Label = UIKit.display_label(DESTINATION_TEXT, 13, Color(1.0, 0.94, 0.76))
	dest.add_theme_font_size_override("font_size", _fs(13, 14))
	dest.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	dest.add_theme_constant_override("outline_size", 2)
	board_col.add_child(dest)
	var title: Label = UIKit.display_label(TITLE_TEXT, 22, Color(1.0, 0.96, 0.80))
	title.name = "ActivityTitle"
	title.add_theme_font_size_override("font_size", _fs(22, 23))
	title.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	title.add_theme_constant_override("outline_size", 3)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	board_col.add_child(title)
	var badge: Label = UIKit.display_label("SIMULATE DISCUSSION", 16, WQColors.GREEN_DEEP)
	badge.name = "DiscussionBadge"
	badge.add_theme_font_size_override("font_size", _fs(16, 17))
	badge.add_theme_constant_override("outline_size", 0)
	board_col.add_child(badge)
	details.add_child(board)

	details.add_child(_body(DISCUSSION_INTRO, 15, WQColors.INK, "DiscussionIntro", true))
	details.add_child(_body(DISCUSSION_WHY, 15, WQColors.GREEN_DEEP, "DiscussionWhy", true))

	var sentence_card: PanelContainer = PanelContainer.new()
	sentence_card.name = "SentenceCard"
	sentence_card.add_theme_stylebox_override("panel", WQStyles.instruction())
	var sentence_box: StyleBoxFlat = WQStyles.instruction()
	sentence_box.bg_color = Color(0.90, 0.97, 0.90, 1.0)
	sentence_box.content_margin_top = UIKit.px(10.0)
	sentence_box.content_margin_bottom = UIKit.px(10.0)
	sentence_card.add_theme_stylebox_override("panel", sentence_box)
	var sentence: Label = UIKit.display_label(DISCUSSION_SENTENCE, 34, WQColors.GREEN_DEEP)
	sentence.name = "DiscussionSentence"
	sentence.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sentence.add_theme_font_size_override("font_size", _fs(34, 35))
	sentence.add_theme_constant_override("outline_size", 0)
	sentence.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sentence_card.add_child(sentence)
	details.add_child(sentence_card)

	details.add_child(_group_caption("WORDS IN THE SENTENCE", WQColors.GREEN_DEEP,
		"SentenceWordsCaption"))
	details.add_child(_word_chips(["we", "can", "help"], "SentenceWords"))
	for index: int in DISCUSSION_QUESTIONS.size():
		var question: Label = UIKit.body_medium_label(DISCUSSION_QUESTIONS[index], 16, true, true)
		question.name = "DiscussionQuestion_%d" % (index + 1)
		question.add_theme_font_size_override("font_size", _fs(16, 17))
		question.add_theme_color_override("font_color", WQColors.INK)
		question.add_theme_constant_override("outline_size", 0)
		question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		details.add_child(question)
		var answer: Label = UIKit.body_medium_label(DISCUSSION_ANSWERS[index], 15, true, true)
		answer.name = "DiscussionAnswer_%d" % (index + 1)
		answer.add_theme_font_size_override("font_size", _fs(15, 16))
		answer.add_theme_color_override("font_color", WQColors.INK_SOFT)
		answer.add_theme_constant_override("outline_size", 0)
		answer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		details.add_child(answer)
	details.add_child(_body("More target words: said and and.", 14,
		WQColors.CORAL_EDGE, "ExtraWords", true))
	details.add_child(_word_chips(["said", "and"], "ExtraWordChips"))

	if _portrait():
		main.add_child(_build_discussion_scene())
	else:
		var art_column: VBoxContainer = VBoxContainer.new()
		art_column.name = "DiscussionArtColumn"
		art_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
		art_column.add_theme_constant_override("separation", int(round(UIKit.px(14.0))))
		art_column.add_child(_build_discussion_scene())
		main.add_child(art_column)

	var controls: HBoxContainer = HBoxContainer.new()
	controls.name = "DiscussionControls"
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	controls.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	column.add_child(controls)
	var listen: Button = _pill_button("READ ALOUD", false, Vector2(160.0, 50.0))
	listen.name = "DiscussionListenButton"
	listen.icon = ArtLibrary.UI_ACTIVITY_SOUND
	listen.add_theme_constant_override("icon_max_width", int(round(UIKit.px(20.0))))
	listen.pressed.connect(_on_discussion_listen.bind(listen))
	controls.add_child(listen)
	var continue_button: Button = _pill_button("CONTINUE", true, Vector2(170.0, 50.0))
	continue_button.name = "DiscussionContinueButton"
	continue_button.pressed.connect(_on_discussion_continue)
	controls.add_child(continue_button)

	var status: Label = UIKit.body_medium_label("Tap READ ALOUD to hear the sentence.",
		13, true, true)
	status.name = "DiscussionAudioStatus"
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_font_size_override("font_size", _fs(13, 14))
	status.add_theme_color_override("font_color", WQColors.INK_SOFT)
	status.add_theme_constant_override("outline_size", 0)
	column.add_child(status)
	return panel


func _build_discussion_scene() -> Control:
	var frame: PanelContainer = PanelContainer.new()
	frame.name = "DiscussionScene"
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel", WQStyles.card_soft())
	var column: VBoxContainer = VBoxContainer.new()
	column.name = "DiscussionArtColumn"
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	frame.add_child(column)

	var speech: PanelContainer = PanelContainer.new()
	speech.name = "HelpingSpeechBubble"
	var speech_box: StyleBoxFlat = WQStyles.card_soft()
	speech_box.bg_color = Color(1.0, 0.98, 0.88, 1.0)
	speech_box.content_margin_left = UIKit.px(12.0)
	speech_box.content_margin_right = UIKit.px(12.0)
	speech_box.content_margin_top = UIKit.px(6.0)
	speech_box.content_margin_bottom = UIKit.px(6.0)
	speech.add_theme_stylebox_override("panel", speech_box)
	var bubble: Label = UIKit.display_label("We can help.", 20, WQColors.GREEN_DEEP)
	bubble.name = "HelpingSpeechText"
	bubble.add_theme_font_size_override("font_size", _fs(20, 21))
	bubble.add_theme_constant_override("outline_size", 0)
	speech.add_child(bubble)
	column.add_child(speech)

	var road: TextureRect = ArtLibrary.sprite(ArtLibrary.location("road"),
		Vector2(UIKit.px(_lv(300.0, 240.0, 190.0)), UIKit.px(_lv(188.0, 150.0, 120.0))))
	road.name = "RoadPicture"
	road.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(road)

	var friends: HBoxContainer = HBoxContainer.new()
	friends.name = "DiscussionFriends"
	friends.alignment = BoxContainer.ALIGNMENT_CENTER
	friends.add_theme_constant_override("separation", int(round(UIKit.px(-8.0))))
	column.add_child(friends)
	for id: String in ["ana", "bino", "carlo", "daisy"]:
		var friend: TextureRect = ArtLibrary.sprite(ArtLibrary.character(id),
			Vector2(UIKit.px(_lv(62.0, 50.0, 42.0)), UIKit.px(_lv(62.0, 50.0, 42.0))))
		friend.name = "DiscussionFriend_%s" % id
		friends.add_child(friend)

	var star: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_STAR,
		Vector2(UIKit.px(_lv(38.0, 32.0, 28.0)), UIKit.px(_lv(38.0, 32.0, 28.0))))
	star.name = "HelpingStar"
	star.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(star)
	return frame


func _word_chips(words: Array[String], node_name: String) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = node_name
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	for word: String in words:
		var chip: Label = UIKit.display_label(word, 18, WQColors.INK)
		chip.name = "WordChip_%s" % word
		chip.add_theme_font_size_override("font_size", _fs(18, 19))
		chip.add_theme_constant_override("outline_size", 0)
		chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var box: StyleBoxFlat = WQStyles.card_soft()
		box.bg_color = WORD_COLORS.get(word, WQColors.CREAM)
		box.content_margin_left = UIKit.px(10.0)
		box.content_margin_right = UIKit.px(10.0)
		box.content_margin_top = UIKit.px(4.0)
		box.content_margin_bottom = UIKit.px(4.0)
		var holder: PanelContainer = PanelContainer.new()
		holder.add_theme_stylebox_override("panel", box)
		holder.add_child(chip)
		row.add_child(holder)
	return row


func _build_instructions() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "InstructionsPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", WQStyles.instruction())
	var column: VBoxContainer = VBoxContainer.new()
	column.name = "InstructionsColumn"
	column.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	panel.add_child(column)
	var title: Label = UIKit.display_label("Instructions: %s" % TITLE_TEXT, 22,
		WQColors.GREEN_DEEP)
	title.name = "InstructionsTitle"
	title.add_theme_font_size_override("font_size", _fs(22, 23))
	title.add_theme_constant_override("outline_size", 0)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)

	# Each card keeps the complete client step verbatim; the icon is only a visual cue.
	var grid: GridContainer = GridContainer.new()
	grid.name = "InstructionGrid"
	grid.columns = 1 if _portrait() else 2
	grid.add_theme_constant_override("h_separation", int(round(UIKit.px(10.0))))
	grid.add_theme_constant_override("v_separation", int(round(UIKit.px(8.0))))
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(grid)
	var icons: Array[Texture2D] = [
		ArtLibrary.UI_ACTIVITY_SOUND, ArtLibrary.UI_ACTIVITY_SENTENCE,
		ArtLibrary.UI_ICON_TASK, ArtLibrary.UI_ACTIVITY_SENTENCE,
		ArtLibrary.UI_ACTIVITY_SOUND, ArtLibrary.UI_STAR,
	]
	for index: int in INSTRUCTIONS.size():
		var card: PanelContainer = PanelContainer.new()
		card.name = "InstructionCard_%d" % (index + 1)
		var box: StyleBoxFlat = WQStyles.card_soft()
		box.bg_color = Color(1.0, 0.985, 0.94, 1.0)
		card.add_theme_stylebox_override("panel", box)
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
		card.add_child(row)
		var icon: TextureRect = ArtLibrary.sprite(icons[index],
			Vector2(UIKit.px(_lv(30.0, 26.0, 24.0)), UIKit.px(_lv(30.0, 26.0, 24.0))))
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(icon)
		var step: Label = UIKit.body_medium_label(INSTRUCTIONS[index], 15, true, true)
		step.name = "InstructionStep"
		step.custom_minimum_size = Vector2(UIKit.px(_lv(500.0, 390.0, 330.0)), 0.0)
		step.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		step.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		step.add_theme_font_size_override("font_size", _fs(15, 16))
		step.add_theme_color_override("font_color", WQColors.INK)
		step.add_theme_constant_override("outline_size", 0)
		step.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(step)
		grid.add_child(card)

	var challenge_card: PanelContainer = PanelContainer.new()
	challenge_card.name = "ChallengeCard"
	var challenge_box: StyleBoxFlat = WQStyles.instruction()
	challenge_box.bg_color = Color(0.90, 0.97, 0.90, 1.0)
	challenge_box.content_margin_left = UIKit.px(12.0)
	challenge_box.content_margin_right = UIKit.px(12.0)
	challenge_box.content_margin_top = UIKit.px(6.0)
	challenge_box.content_margin_bottom = UIKit.px(6.0)
	challenge_card.add_theme_stylebox_override("panel", challenge_box)
	column.add_child(challenge_card)
	challenge_card.add_child(_body(CHALLENGE, 15, WQColors.GREEN_DEEP, "ChallengeText", true))

	column.add_child(_group_caption("TARGET WORDS", WQColors.INK_SOFT, "TargetWordsCaption"))
	column.add_child(_word_chips(TARGETS, "TargetWords"))

	var controls: HBoxContainer = HBoxContainer.new()
	controls.name = "InstructionControls"
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	controls.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	column.add_child(controls)
	var start: Button = _pill_button("START SIMULATE", true, Vector2(230.0, 52.0))
	start.name = "StartButton"
	start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start.pressed.connect(_on_start_pressed)
	controls.add_child(start)
	return panel


# -----------------------------------------------------------------------------
# Gameplay header, stage, controls and progress
# -----------------------------------------------------------------------------

func _build_hud() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "TopRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	var title: Label = UIKit.display_label(
		"SIMULATE - %s" % (PART1_TITLE if _current_part() == 1 else PART2_TITLE),
		17, WQColors.INK)
	title.name = "ActivityTitle"
	title.add_theme_font_size_override("font_size", _fs(17, 18))
	title.add_theme_constant_override("outline_size", 0)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	var progress: Label = UIKit.display_label(
		"Item %d of %d" % [item_index + 1, TOTAL_ITEMS], 16, WQColors.INK_SOFT)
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
	var score_label: Label = UIKit.display_label(
		"Score: %d / %d" % [score, TOTAL_ITEMS], 15, WQColors.GREEN_DEEP)
	score_label.name = "ScoreCount"
	score_label.add_theme_font_size_override("font_size", _fs(15, 16))
	score_label.add_theme_constant_override("outline_size", 0)
	_score_label = score_label
	counter.add_child(score_label)
	row.add_child(counter)
	var home: Button = _pill_button("HOME", true, Vector2(110.0, 48.0))
	home.name = "HomeButton"
	home.icon = ArtLibrary.UI_ICON_HOME
	home.add_theme_constant_override("icon_max_width", int(round(UIKit.px(20.0))))
	home.add_theme_constant_override("h_separation", int(round(UIKit.px(6.0))))
	home.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	home.pressed.connect(_on_home_pressed)
	row.add_child(home)
	return row


func _build_stage() -> Control:
	var stage: PanelContainer = PanelContainer.new()
	stage.name = "ExploreStage"
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.custom_minimum_size = Vector2(0.0, UIKit.px(_lv(250.0, 208.0, 176.0)))
	var frame: StyleBoxFlat = WQStyles.card_soft()
	frame.bg_color = Color(1.0, 0.99, 0.94, 0.55)
	stage.add_theme_stylebox_override("panel", frame)
	var holder: Control = Control.new()
	holder.name = "StageHolder"
	holder.custom_minimum_size = Vector2(0.0, UIKit.px(_lv(236.0, 196.0, 164.0)))
	stage.add_child(holder)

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
	row.offset_bottom = UIKit.px(_lv(200.0, 172.0, 156.0))
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(
		round(UIKit.px(_lv(30.0, 18.0, 10.0)))))
	holder.add_child(row)
	for choice: String in _choices():
		var mount: Control = Control.new()
		mount.name = "SignpostMount_%s" % choice
		mount.custom_minimum_size = Vector2(
			UIKit.px(_lv(184.0, 142.0, 112.0)), UIKit.px(_lv(154.0, 136.0, 128.0)))
		var post: ExplorePost = ExplorePost.new()
		UIKit.full_rect(post)
		mount.add_child(post)
		var button: Button = _choice_sign(choice)
		button.set_anchors_preset(Control.PRESET_TOP_WIDE)
		button.offset_top = 0.0
		button.offset_bottom = -UIKit.px(_lv(48.0, 38.0, 30.0))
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
	column.name = "AnswerColumn"
	column.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	panel.add_child(column)

	if _current_part() == 1:
		var instruction: Label = UIKit.body_medium_label(
			"Listen to the word. Tap the road sign that matches it.", 15, true, true)
		instruction.name = "InstructionText"
		instruction.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		instruction.add_theme_font_size_override("font_size", _fs(15, 16))
		instruction.add_theme_color_override("font_color", WQColors.INK_SOFT)
		instruction.add_theme_constant_override("outline_size", 0)
		column.add_child(instruction)
	else:
		var clue: PanelContainer = _build_picture_clue()
		clue.name = "PictureClue"
		column.add_child(clue)
		var sentence_card: PanelContainer = PanelContainer.new()
		sentence_card.name = "SentenceCard"
		var sentence_box: StyleBoxFlat = WQStyles.instruction()
		sentence_box.bg_color = Color(0.90, 0.97, 0.90, 1.0)
		sentence_box.content_margin_top = UIKit.px(8.0)
		sentence_box.content_margin_bottom = UIKit.px(8.0)
		sentence_card.add_theme_stylebox_override("panel", sentence_box)
		var sentence: Label = UIKit.display_label(str(_item()["sentence"]), 32,
			Color(0.14, 0.38, 0.18))
		sentence.name = "SentenceText"
		sentence.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sentence.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sentence.add_theme_font_size_override("font_size", _fs(32, 33))
		sentence.add_theme_constant_override("outline_size", 0)
		sentence_card.add_child(sentence)
		column.add_child(sentence_card)
		var request_holder: PanelContainer = PanelContainer.new()
		request_holder.name = "RequestHolder"
		var request_box: StyleBoxFlat = WQStyles.instruction()
		request_box.bg_color = Color(1.0, 0.96, 0.86, 1.0)
		request_box.content_margin_left = UIKit.px(10.0)
		request_box.content_margin_right = UIKit.px(10.0)
		request_box.content_margin_top = UIKit.px(3.0)
		request_box.content_margin_bottom = UIKit.px(3.0)
		request_holder.add_theme_stylebox_override("panel", request_box)
		request_holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var request: Label = UIKit.display_label(
			"Find the word: \"%s\"." % str(_item()["target"]), 18, WQColors.INK)
		request.name = "RequestedWord"
		request.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		request.add_theme_font_size_override("font_size", _fs(18, 19))
		request.add_theme_constant_override("outline_size", 0)
		request_holder.add_child(request)
		column.add_child(request_holder)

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
	next.visible = answered and bool(item_resolved.get(item_index, false))
	next.custom_minimum_size = Vector2(
		maxf(UIKit.px(120.0), 100.0), maxf(UIKit.px(48.0), 44.0))
	next.pressed.connect(_on_next_pressed)
	action.add_child(next)
	return panel


func _build_picture_clue() -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "PictureCluePanel"
	panel.custom_minimum_size = Vector2(0.0, UIKit.px(_lv(58.0, 48.0, 42.0)))
	var box: StyleBoxFlat = WQStyles.card_soft()
	box.bg_color = Color(1.0, 0.99, 0.94, 1.0)
	box.content_margin_left = UIKit.px(10.0)
	box.content_margin_right = UIKit.px(10.0)
	box.content_margin_top = UIKit.px(3.0)
	box.content_margin_bottom = UIKit.px(3.0)
	panel.add_theme_stylebox_override("panel", box)
	# A single compact row: road art at a readable size, caption on one line.
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))
	panel.add_child(row)
	var road: TextureRect = ArtLibrary.sprite(ArtLibrary.location("road"),
		Vector2(UIKit.px(_lv(96.0, 78.0, 64.0)), UIKit.px(_lv(58.0, 48.0, 40.0))))
	road.name = "PictureClueArt"
	road.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(road)
	var caption: Label = UIKit.body_medium_label("Picture clue: friends on the safe road",
		14, true, false)
	caption.name = "PictureClueCaption"
	caption.custom_minimum_size = Vector2(UIKit.px(_lv(360.0, 290.0, 230.0)), 0.0)
	caption.add_theme_font_size_override("font_size", _fs(14, 15))
	caption.add_theme_color_override("font_color", WQColors.INK_SOFT)
	caption.add_theme_constant_override("outline_size", 0)
	row.add_child(caption)
	return panel


func _build_progress() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "ProgressPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.add_theme_stylebox_override("panel", WQStyles.card_soft())
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "CheckpointRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	panel.add_child(row)
	for part: int in [1, 2]:
		var label: Label = UIKit.display_label("P%d" % part, 12, WQColors.INK_SOFT)
		label.add_theme_font_size_override("font_size", _fs(12, 13))
		label.add_theme_constant_override("outline_size", 0)
		row.add_child(label)
		for slot: int in PART_SIZE:
			var index: int = (part - 1) * PART_SIZE + slot
			var dot: CheckpointDot = CheckpointDot.new()
			dot.name = "Checkpoint_%02d" % (index + 1)
			dot.state = ("done" if bool(item_resolved.get(index, false))
				else "current" if index == item_index else "pending")
			dot.custom_minimum_size = Vector2(
				maxf(UIKit.px(_lv(24.0, 20.0, 16.0)), 16.0),
				maxf(UIKit.px(_lv(24.0, 20.0, 16.0)), 16.0))
			row.add_child(dot)
	return panel


# -----------------------------------------------------------------------------
# Part transition and completion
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
	var milestone: HBoxContainer = HBoxContainer.new()
	milestone.name = "PartMilestone"
	milestone.alignment = BoxContainer.ALIGNMENT_CENTER
	milestone.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	column.add_child(milestone)
	var star: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_STAR,
		Vector2(UIKit.px(42.0), UIKit.px(42.0)))
	star.name = "MilestoneStar"
	milestone.add_child(star)
	var milestone_label: Label = UIKit.display_label("10 / 20 CHECKPOINTS", 16,
		WQColors.GOLD_EDGE)
	milestone_label.name = "MilestoneLabel"
	milestone_label.add_theme_font_size_override("font_size", _fs(16, 17))
	milestone_label.add_theme_constant_override("outline_size", 0)
	milestone.add_child(milestone_label)
	var title: Label = UIKit.display_label("PART 1 COMPLETE!", 26, WQColors.GREEN_DEEP)
	title.name = "PartTransitionTitle"
	title.add_theme_font_size_override("font_size", _fs(26, 27))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)
	column.add_child(_body("Part 1 score: %d / %d" % [part1_score, PART_SIZE],
		18, WQColors.INK, "PartTransitionScore"))
	column.add_child(_body("Next: %s" % PART2_TITLE, 16, WQColors.INK,
		"PartTransitionDescription", true))
	column.add_child(_body("Read the sentence, find the requested word, and tap its sign.",
		15, WQColors.INK_SOFT, "PartTransitionHint", true))
	var continue_button: Button = _pill_button("CONTINUE TO PART 2", true,
		Vector2(230.0, 50.0))
	continue_button.name = "ContinuePart2Button"
	continue_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	continue_button.pressed.connect(_on_continue_part2)
	column.add_child(continue_button)
	return panel


func _build_completion() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "CompletionPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", WQStyles.card_elevated())
	var column: VBoxContainer = VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	panel.add_child(column)
	var stars: int = 0
	if score >= 18:
		stars = 3
	elif score >= 14:
		stars = 2
	elif score >= 8:
		stars = 1
	var star_row: HBoxContainer = UIKit.star_row(stars, 3, 40)
	star_row.name = "CompletionStars"
	column.add_child(star_row)
	var title: Label = UIKit.display_label("SIMULATE COMPLETED!", 26, WQColors.GREEN_DEEP)
	title.name = "CompletionTitle"
	title.add_theme_font_size_override("font_size", _fs(26, 27))
	title.add_theme_constant_override("outline_size", 0)
	column.add_child(title)
	column.add_child(_body(TITLE_TEXT, 16, WQColors.INK_SOFT, "CompletionActivityTitle"))
	var total: Label = UIKit.display_label(
		"Total score: %d / %d" % [score, TOTAL_ITEMS], 22, WQColors.INK)
	total.name = "CompletionScore"
	total.add_theme_font_size_override("font_size", _fs(22, 23))
	total.add_theme_constant_override("outline_size", 0)
	column.add_child(total)
	column.add_child(_body("Part 1 Score: %d / %d" % [part1_score, PART_SIZE],
		15, WQColors.INK, "CompletionScorePart1"))
	column.add_child(_body("Part 2 Score: %d / %d" % [part2_score, PART_SIZE],
		15, WQColors.INK, "CompletionScorePart2"))
	var performance: Dictionary = _word_performance()
	var mastered_text: String = ", ".join(performance["mastered"])
	var review_text: String = ", ".join(performance["review"])
	column.add_child(_body("Words mastered: %s" % (
		mastered_text if not mastered_text.is_empty() else "none"),
		15, WQColors.GREEN_DEEP, "WordsMastered", true))
	column.add_child(_body("Words needing review: %s" % (
		review_text if not review_text.is_empty() else "none"),
		15, WQColors.CORAL_EDGE, "WordsReview", true))
	column.add_child(_body(COMPLETION_CHALLENGE, 15, WQColors.INK_SOFT,
		"CompletionChallenge", true))
	var back: Button = _pill_button("BACK TO ROAD", true, Vector2(200.0, 50.0))
	back.name = "BackToRoad"
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(_on_home_pressed)
	column.add_child(back)
	return panel


# -----------------------------------------------------------------------------
# Gameplay
# -----------------------------------------------------------------------------

func _current_part() -> int:
	# Phase is authoritative; item_index alone is ambiguous at the 10/11 boundary.
	return 2 if phase in ["part2", "part_transition", "complete"] else 1


func _item_at(index: int) -> Dictionary:
	if index < PART_SIZE:
		return PART1[clampi(index, 0, PART1.size() - 1)] as Dictionary
	return PART2[clampi(index - PART_SIZE, 0, PART2.size() - 1)] as Dictionary


func _item() -> Dictionary:
	return _item_at(clampi(item_index, 0, TOTAL_ITEMS - 1))


func _choices() -> Array:
	return _item()["choices"] as Array


func _target() -> String:
	return str(_item()["target"])


func _normalise(value: String) -> String:
	return value.strip_edges().to_lower().trim_suffix(".").trim_suffix(",") \
		.trim_suffix("!").trim_suffix("?")


## Deterministic mastery rule: a word is mastered only when every one of its items was
## resolved correctly on the first attempt. Any retry or unfinished item means review.
func _word_performance() -> Dictionary:
	var mastered: Array[String] = []
	var review: Array[String] = []
	for word: String in TARGETS:
		var seen: bool = false
		var perfect: bool = true
		for index: int in TOTAL_ITEMS:
			if str(_item_at(index).get("target", "")) != word:
				continue
			seen = true
			if not bool(item_resolved.get(index, false)) \
					or int(item_attempts.get(index, 0)) != 1:
				perfect = false
		if seen and perfect:
			mastered.append(word)
		else:
			review.append(word)
	return {"mastered": mastered, "review": review}


func _word_stats() -> Dictionary:
	var result: Dictionary = {}
	for word: String in TARGETS:
		var attempts: int = 0
		var resolved: int = 0
		var retries: int = 0
		var items: int = 0
		for index: int in TOTAL_ITEMS:
			if str(_item_at(index).get("target", "")) != word:
				continue
			items += 1
			attempts += int(item_attempts.get(index, 0))
			if bool(item_resolved.get(index, false)):
				resolved += 1
			if int(item_attempts.get(index, 0)) > 1:
				retries += 1
		result[word] = {
			"attempts": attempts, "resolved": resolved, "retries": retries, "items": items,
		}
	return result


func _on_discussion_listen(button: Button = null) -> void:
	# Stop first so rapid taps cannot stack two readings of the same sentence.
	if _discussion_reading:
		return
	_discussion_reading = true
	WordTrailAudio.stop()
	last_audio_request = DISCUSSION_SENTENCE
	last_audio_ok = WordTrailAudio.speak_sentence(last_audio_request)
	if button != null and is_instance_valid(button):
		button.text = "READING..."
		if button.has_theme_stylebox_override("normal"):
			button.add_theme_stylebox_override("normal", WQStyles.button("hint"))
	var status: Label = find_child("DiscussionAudioStatus", true, false) as Label
	if status != null and is_instance_valid(status):
		status.text = ("Reading the sentence..." if last_audio_ok
			else "No voice available - read the sentence yourself.")
	await get_tree().create_timer(1.2).timeout
	_discussion_reading = false
	if button != null and is_instance_valid(button):
		button.text = "READ ALOUD"
		button.add_theme_stylebox_override("normal", WQStyles.button("secondary"))
	if status != null and is_instance_valid(status):
		status.text = "Tap READ ALOUD to hear the sentence."


func _on_discussion_continue() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	_discussion_reading = false
	phase = "instructions"
	_rebuild()


func _on_start_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	phase = "part1"
	item_index = 0
	_rebuild()


func _play_current() -> void:
	WordTrailAudio.stop()
	if _current_part() == 2:
		last_audio_request = str(_item()["sentence"])
		last_audio_ok = WordTrailAudio.speak_sentence(last_audio_request)
	else:
		last_audio_request = _target()
		last_audio_ok = WordTrailAudio.speak_word(last_audio_request)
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
	item_attempts[item_index] = int(item_attempts.get(item_index, 0)) + 1
	var correct: bool = _normalise(choice) == _normalise(_target())
	WordTrailAudio.stop()
	for button: Button in _choice_buttons:
		_style_choice(button, "normal")
	if correct:
		answered = true
		item_resolved[item_index] = true
		score += 1
		if _current_part() == 1:
			part1_score += 1
		else:
			part2_score += 1
		if _score_label != null and is_instance_valid(_score_label):
			_score_label.text = "Score: %d / %d" % [score, TOTAL_ITEMS]
		_style_choice(chosen, "correct")
		for button: Button in _choice_buttons:
			if button != chosen:
				_style_choice(button, "disabled")
		Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
		_show_feedback(SUCCESS, true)
		_reveal_next()
	else:
		_record_miss(_target())
		_style_choice(chosen, "wrong")
		Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
		_show_feedback(RETRY, false)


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
	if not bool(item_resolved.get(item_index, false)):
		return
	next_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	var part: int = _current_part()
	if part == 1 and item_index >= PART_SIZE - 1:
		phase = "part_transition"
		item_index = PART_SIZE
		_rebuild()
		return
	if part == 2 and item_index >= TOTAL_ITEMS - 1:
		_finish()
		return
	item_index += 1
	answered = false
	_rebuild()


func _on_continue_part2() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	phase = "part2"
	item_index = PART_SIZE
	answered = false
	_rebuild()


func _finish() -> void:
	completed = true
	phase = "complete"
	if not completion_recorded:
		completion_recorded = true
		var performance: Dictionary = _word_performance()
		var d: Dictionary = GameState.word_trail.duplicate(true)
		d[SAVE_KEY] = {
			"score": score,
			"part1_score": part1_score,
			"part2_score": part2_score,
			"total": TOTAL_ITEMS,
			"mastered": (performance["mastered"] as Array).duplicate(),
			"review": (performance["review"] as Array).duplicate(),
			"word_stats": _word_stats(),
			"missed": missed.duplicate(),
			"completed": true,
		}
		GameState.word_trail = d
		# Canonical record for the same reason as Road LEARN and EXPLORE: the hub reads
		# `word_trail["road"]["steps"]["step3"]`, not the additive key above.
		GameState.record_word_trail_step(
			"road", "step3", score, TOTAL_ITEMS, missed.duplicate())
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

func _group_caption(text: String, colour: Color, node_name: String) -> Label:
	var label: Label = UIKit.display_label(text, 14, colour)
	label.name = node_name
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.add_theme_font_size_override("font_size", _fs(14, 15))
	label.add_theme_constant_override("outline_size", 0)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


func _body(text: String, size: int, colour: Color, node_name: String,
		wrap: bool = false) -> Label:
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


## Soft contact shadow that seats each learner on the road.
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


## Compact 20-step road checkpoint. State is authored by the screen; no interaction.
class CheckpointDot extends Control:
	var state: String = "pending"

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		if size.x <= 1.0 or size.y <= 1.0:
			return
		var centre: Vector2 = size * 0.5
		var radius: float = minf(size.x, size.y) * 0.42
		var fill: Color = WQColors.CREAM
		var edge: Color = WQColors.BORDER_SOFT
		match state:
			"done":
				fill = WQColors.GREEN
				edge = WQColors.GREEN_DEEP
			"current":
				fill = WQColors.GOLD
				edge = WQColors.GOLD_EDGE
		draw_circle(centre, radius, fill)
		draw_arc(centre, radius, 0.0, TAU, 16, edge, 2.0, true)
