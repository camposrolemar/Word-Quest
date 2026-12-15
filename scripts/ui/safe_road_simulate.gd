class_name SafeRoadSimulate
extends Control
## Session 2 - ROAD / Activity 3 SIMULATE: The Safe Road Word Trail.
##
## Client-locked content: a discussion, an instruction screen, ten three-choice listening
## items, ten find-the-word-in-the-sentence items, a part transition and a scored finish,
## played over the production 3D road (Road3DPresentation / VillageWorld hub_mode).
## Progress is stored additively in GameState.word_trail["road_activity3_simulate"]
## plus the canonical word_trail["road"]["steps"]["step3"] record.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")
const WordTrailAudio = preload("res://scripts/ui/word_trail_audio.gd")
## Real production 3D road (VillageWorld in hub_mode via Road3DPresentation, the
## same backdrop Road EXPLORE uses); the learner's selected Player3D avatar is
## built inside it from GameState.character_id.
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

const DISCUSSION_INTRO: String = "The road is part of our community."
const DISCUSSION_WHY: String = "These words help us read messages quickly!"
const DISCUSSION_SENTENCE: String = "We can help."
const DISCUSSION_QUESTIONS: Array[String] = [
	"Who can help?", "What does the sentence tell us?",
]
const DISCUSSION_ANSWERS: Array[String] = [
	"We can help.", "It tells us we can help.",
]

## Three-step child-friendly guide (replaces the old six adult instructions).
## Every clause of the original JSON step instructions survives: listen to the
## sentence + picture clues, tap the named word / choose 1 of 3, listen again
## or reuse the picture clues when unsure.
const INSTRUCTIONS: Array[String] = [
	"1. Listen to \"We can help.\" Look at the picture clues.",
	"2. Tap the word the app asks for. Choose 1 of 3.",
	"3. Not sure? Listen again. Use the picture clues again.",
]
const CHALLENGE: String = (
	"Can you recognize the words and understand the message? "
	+ "Remember, we can help when we work together!")
const PART1_TITLE: String = "Part 1 - Listen and Choose"
const PART2_TITLE: String = "Part 2 - Find the Word in the Sentence"
const PART1_INSTRUCTION: String = (
	"Listen carefully to the app and choose the correct word from the three choices.")
const PART2_INSTRUCTION: String = (
	"Listen to the sentence. Read it carefully and find the target word from the three choices.")
## Guided demonstration on the combined intro (unscored; never a 21st item).
const GUIDED_TARGET: String = "we"
const GUIDED_PROMPT: String = "Tap the word we."
## Single combined narration for BOTH intro speakers: the sentence is always
## heard first, then the target prompt - whichever button is tapped first.
## One female-TTS utterance (no clip exists for any part), so order is
## guaranteed by construction and the target is never announced early.
const GUIDED_DEMO_UTTERANCE: String = DISCUSSION_SENTENCE + " " + GUIDED_PROMPT
const GUIDED_SUCCESS: String = (
	"Great job! You tapped \"we\". \"We\" is a high-frequency word. "
	+ "We see it in many sentences.")
const GUIDED_RETRY: String = "Try again. Listen again, then tap \"we\" at the start of the sentence."
const GUIDED_GATE_TEXT: String = "First, tap the word we in the sentence."
const GUIDED_OPEN_TEXT: String = "Now you can tap START SIMULATE."
const OTHER_TARGETS_TEXT: String = "Other target words: said, and."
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
	{"target": "said", "choices": ["can", "and", "said"]},
	{"target": "and", "choices": ["can", "and", "we"]},
	{"target": "we", "choices": ["help", "we", "can"]},
	{"target": "said", "choices": ["said", "and", "help"]},
	{"target": "can", "choices": ["we", "said", "can"]},
	{"target": "and", "choices": ["can", "and", "help"]},
	{"target": "help", "choices": ["can", "help", "we"]},
]
## Ten client-locked sentence items. Choice arrays are in client order.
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

static var suppress_navigation: bool = false

var phase: String = "intro"
var item_index: int = 0
var part1_score: int = 0
var part2_score: int = 0
var score: int = 0
var answered: bool = false
var wrong_choice: String = ""
var completed: bool = false
var completion_recorded: bool = false
var home_press_count: int = 0
var next_press_count: int = 0
var last_audio_request: String = ""
var last_audio_ok: bool = false
var last_tapped: String = ""
var _demo_reading: bool = false
var guided_done: bool = false
var _guided_buttons: Array[Button] = []
var item_attempts: Dictionary = {}
var item_resolved: Dictionary = {}
var missed: Array[String] = []

var _presentation: Road3DPresentation = null
var _status_label: Label = null
var _score_label: Label = null
var _choice_buttons: Array[Button] = []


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
# copied from Road EXPLORE so both Road activities present the same world)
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
	# Rigs stay visible in every landscape phase: the intro panel now sits in
	# the same right rail as gameplay (see _build_intro), leaving the walkers'
	# side region clear instead of slicing them at a full-width panel edge.
	# Portrait always hides the group (EXPLORE/presentation precedent).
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
	# Same helper as Road EXPLORE: body floor 20px in compact landscape
	# (16px only in narrow landscape, the documented EXPLORE limitation).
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
	_demo_reading = false
	for child: Node in get_children():
		if child == _presentation:
			continue
		remove_child(child)
		child.queue_free()
	_status_label = null
	_score_label = null
	_choice_buttons.clear()
	_guided_buttons.clear()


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
	column.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	page.add_child(column)

	if _portrait():
		# Fixed (non-expanding) top spacer: if it expanded, feedback growth
		# below the stage would shrink it and visibly lift the stage.
		var top_spacer: Control = _spacer("TopSpacer")
		top_spacer.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		top_spacer.custom_minimum_size = Vector2(0.0, UIKit.px(8.0))
		column.add_child(top_spacer)

	match phase:
		"intro":
			column.add_child(_build_intro())
		"part_transition":
			column.add_child(_build_part_transition())
		"complete":
			column.add_child(_build_completion())
		_:
			column.add_child(_build_hud())
			column.add_child(_build_instruction_panel())
			# Gameplay rail: stage + answer + progress right-aligned at 72% of
			# the page content width, reserving the left side region where the
			# walking 3D group stays fully visible (see _sync_presentation).
			# Portrait keeps the full width (rigs hidden, page scrolls).
			var rail_row: HBoxContainer = HBoxContainer.new()
			rail_row.name = "GameplayRail"
			rail_row.alignment = BoxContainer.ALIGNMENT_END
			rail_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			column.add_child(rail_row)
			var rail: VBoxContainer = VBoxContainer.new()
			rail.name = "GameplayRailColumn"
			rail.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
			if not _portrait():
				var content_w: float = _layout_size().x - 2.0 * UIKit.px(side)
				rail.custom_minimum_size = Vector2(content_w * 0.72, 0.0)
			rail_row.add_child(rail)
			rail.add_child(_build_stage())
			rail.add_child(_build_answer_panel())
			rail.add_child(_build_progress())

	if _portrait():
		column.add_child(_spacer("BottomSpacer"))
	_sync_presentation()


func _spacer(node_name: String) -> Control:
	var node: Control = Control.new()
	node.name = node_name
	node.size_flags_vertical = Control.SIZE_EXPAND_FILL
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


# -----------------------------------------------------------------------------
# Combined intro: discussion + instructions + guided word demo (ONE screen)
# -----------------------------------------------------------------------------

func _build_intro() -> Control:
	# Simplified Grade 3 first screen (single combined intro, no scrolling in
	# landscape): slim header on top, then the SAME 72% right rail as gameplay
	# holding one compact panel - context line, guided demo (prompt + LISTEN,
	# the three sentence words, picture clue), feedback, 3-step guide,
	# discussion pills, challenge + target chips, controls. The left window
	# stays clear so the 3D road and walking group remain visible throughout.
	# Body font: 20px at the 1280 design size; below 1100px wide it scales
	# with px() instead of the _fs 20px physical floor so the panel fits.
	var narrow_intro: bool = _layout_size().x < 1100.0
	# Short-height tier: intro buttons drop to 72 design px below 600px tall
	# logical heights to fund the reserved two-line feedback strip.
	var btn_h: float = 72.0 if _layout_size().y < 600.0 else 88.0
	var body_px: int = _fs(20, 20) if not narrow_intro \
		else int(round(UIKit.px(20.0)))
	# Reserve trim (<900px only): QA/challenge text at 18 design px.
	var body_px_small: int = int(round(UIKit.px(18.0))) \
		if _layout_size().x < 900.0 else body_px

	var block: VBoxContainer = VBoxContainer.new()
	block.name = "IntroBlock"
	block.size_flags_vertical = Control.SIZE_EXPAND_FILL
	block.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))

	# Header row (full width): BACK upper-left + destination/title board.
	var top: HBoxContainer = HBoxContainer.new()
	top.name = "IntroTopRow"
	top.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))
	block.add_child(top)
	var back: Button = _pill_button("BACK", false, Vector2(112.0, 88.0))
	back.name = "BackButton"
	if _layout_size().x < 900.0:
		back.custom_minimum_size.y = UIKit.px(72.0)
	back.icon = ArtLibrary.UI_ICON_HOME
	back.add_theme_constant_override("icon_max_width", int(round(UIKit.px(24.0))))
	back.add_theme_constant_override("h_separation", int(round(UIKit.px(6.0))))
	back.pressed.connect(_on_home_pressed)
	top.add_child(back)
	var board: PanelContainer = PanelContainer.new()
	board.name = "IntroBoard"
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var board_style: StyleBoxTexture = WQStyles.wooden_sign_compact()
	board_style.texture_margin_top = UIKit.px(12.0)
	board_style.texture_margin_bottom = UIKit.px(12.0)
	board.add_theme_stylebox_override("panel", board_style)
	var board_row: BoxContainer = (VBoxContainer.new() if _portrait() else HBoxContainer.new())
	board_row.name = "IntroBoardRow"
	board_row.alignment = BoxContainer.ALIGNMENT_CENTER
	board_row.add_theme_constant_override("separation", int(round(UIKit.px(16.0))))
	board.add_child(board_row)
	var dest: Label = UIKit.display_label(DESTINATION_TEXT, 20, Color(1.0, 0.94, 0.76))
	dest.name = "DestinationLabel"
	dest.add_theme_font_size_override("font_size", _fs(20, 20))
	dest.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	dest.add_theme_constant_override("outline_size", 2)
	dest.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	board_row.add_child(dest)
	var title: Label = UIKit.display_label(TITLE_TEXT, 28, Color(1.0, 0.96, 0.80))
	title.name = "ActivityTitle"
	title.add_theme_font_size_override("font_size", _fs(28, 28))
	title.add_theme_color_override("font_outline_color", WQColors.WOOD_DARK)
	title.add_theme_constant_override("outline_size", 3)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	board_row.add_child(title)
	top.add_child(board)

	# Rail row: intro panel right-aligned at 72% (full width in portrait),
	# mirroring the gameplay rail so START does not jump geometry.
	var rail_row: HBoxContainer = HBoxContainer.new()
	rail_row.name = "IntroRailRow"
	rail_row.alignment = BoxContainer.ALIGNMENT_END
	rail_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rail_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rail_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	block.add_child(rail_row)
	var rail: VBoxContainer = VBoxContainer.new()
	rail.name = "IntroRailColumn"
	rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var side_inset: float = UIKit.safe_inset(_layout_size().x, true)
	var content_w: float = _layout_size().x - 2.0 * UIKit.px(side_inset)
	rail.custom_minimum_size = Vector2(
		content_w if _portrait() else content_w * 0.72, 0.0)
	rail_row.add_child(rail)

	var panel: PanelContainer = PanelContainer.new()
	panel.name = "IntroPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var intro_box: StyleBoxFlat = WQStyles.instruction()
	var intro_pad: float = UIKit.px(2.0) if narrow_intro else UIKit.px(4.0)
	intro_box.content_margin_top = intro_pad
	intro_box.content_margin_bottom = intro_pad
	panel.add_theme_stylebox_override("panel", intro_box)
	rail.add_child(panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.name = "IntroColumn"
	column.add_theme_constant_override("separation", int(round(UIKit.px(0.0))))
	panel.add_child(column)

	# Z1: one compact context line (community sentence + the high-frequency
	# word idea in one short Grade 3 sentence; GUIDED_SUCCESS reinforces it
	# at the moment of relevance).
	var context_text: String = DISCUSSION_INTRO + " " + DISCUSSION_WHY
	var context_label: Label = _body(context_text, 20, WQColors.INK, "IntroContext", true)
	context_label.add_theme_font_size_override("font_size", body_px)
	column.add_child(context_label)

	# Z2/Z3: guided demonstration FIRST in reading order - prompt + LISTEN on
	# its own row, then the three sentence words with the road picture clue.
	# Unscored; completing it unlocks START SIMULATE.
	var demo_block: VBoxContainer = VBoxContainer.new()
	demo_block.name = "DemoRow"
	demo_block.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	column.add_child(demo_block)
	var prompt_row: HBoxContainer = HBoxContainer.new()
	prompt_row.name = "GuidedPromptRow"
	prompt_row.alignment = BoxContainer.ALIGNMENT_CENTER
	prompt_row.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))
	demo_block.add_child(prompt_row)
	var prompt: Label = UIKit.display_label(GUIDED_PROMPT, 24, WQColors.GREEN_DEEP)
	prompt.name = "GuidedPromptLabel"
	prompt.add_theme_font_size_override("font_size", _fs(24, 24))
	prompt.add_theme_constant_override("outline_size", 0)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prompt.custom_minimum_size = Vector2(UIKit.px(230.0), 0.0)
	prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prompt_row.add_child(prompt)
	var guided_listen: Button = _pill_button("LISTEN", false, Vector2(150.0, btn_h))
	guided_listen.custom_minimum_size.y = UIKit.px(btn_h)
	guided_listen.name = "GuidedListenButton"
	guided_listen.icon = ArtLibrary.UI_ACTIVITY_SOUND
	guided_listen.add_theme_constant_override("icon_max_width", int(round(UIKit.px(24.0))))
	guided_listen.add_theme_constant_override("h_separation", int(round(UIKit.px(6.0))))
	guided_listen.pressed.connect(_on_guided_listen)
	prompt_row.add_child(guided_listen)

	var words_row: BoxContainer = (VBoxContainer.new() if _portrait() else HBoxContainer.new())
	words_row.name = "GuidedWordsRow"
	words_row.alignment = BoxContainer.ALIGNMENT_CENTER
	words_row.add_theme_constant_override("separation", int(round(UIKit.px(16.0))))
	demo_block.add_child(words_row)
	_guided_buttons.clear()
	for pair: Array in [["We", "we"], ["can", "can"], ["help.", "help"]]:
		var word_button: Button = _guided_word_button(str(pair[0]), str(pair[1]))
		if _portrait():
			word_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words_row.add_child(word_button)
		_guided_buttons.append(word_button)
	words_row.add_child(_build_intro_picture_clue())

	# Z4: guided feedback (in-place swap; owned by the demo handler only).
	var guided_feedback: PanelContainer = PanelContainer.new()
	guided_feedback.name = "GuidedFeedbackPanel"
	guided_feedback.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Reserve the two-line SUCCESS height from the start: swapping the gate
	# text for the longer success text must never grow the panel (it would
	# push START below the viewport at short landscape heights).
	guided_feedback.custom_minimum_size = Vector2(
		0.0, UIKit.px(_lv(76.0, 76.0, 64.0)))
	if guided_done:
		guided_feedback.add_theme_stylebox_override("panel", WQStyles.feedback(true))
		guided_feedback.add_child(_make_guided_feedback_label(GUIDED_SUCCESS, true))
	else:
		guided_feedback.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		guided_feedback.add_child(_make_guided_feedback_label(GUIDED_GATE_TEXT, false))
	column.add_child(guided_feedback)

	# Z5: three-step visual guide (one label, three short lines).
	var steps_text: String = "\n".join(INSTRUCTIONS)
	var steps: Label = UIKit.body_medium_label(steps_text, 20, true, true)
	steps.name = "InstructionsList"
	steps.add_theme_font_size_override("font_size", body_px)
	steps.add_theme_color_override("font_color", WQColors.INK)
	steps.add_theme_constant_override("outline_size", 0)
	steps.add_theme_constant_override("line_spacing", int(round(-5.0 * UIKit.scale)))
	steps.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	steps.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(steps)

	# Z6: discussion questions with short answers, one compact row each
	# (question min-width kept from the original layout: a wrapping label in
	# an HBox otherwise collapses to one character per line).
	var qa_block: VBoxContainer = VBoxContainer.new()
	qa_block.name = "DiscussionRow"
	qa_block.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	column.add_child(qa_block)
	for index: int in DISCUSSION_QUESTIONS.size():
		var qa_row: BoxContainer = (VBoxContainer.new() if _portrait() else HBoxContainer.new())
		qa_row.name = "QARow_%d" % (index + 1)
		qa_row.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))
		var question: Label = UIKit.body_medium_label(
			DISCUSSION_QUESTIONS[index], 20, true, true)
		question.name = "DiscussionQuestion_%d" % (index + 1)
		question.add_theme_font_size_override("font_size", body_px)
		question.add_theme_color_override("font_color", WQColors.INK)
		question.add_theme_constant_override("outline_size", 0)
		question.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		question.custom_minimum_size = Vector2(UIKit.px(_lv(430.0, 430.0, 320.0)), 0.0)
		qa_row.add_child(question)
		var answer: Label = UIKit.body_medium_label(DISCUSSION_ANSWERS[index], 20, true, true)
		answer.name = "DiscussionAnswer_%d" % (index + 1)
		answer.add_theme_font_size_override("font_size", body_px)
		answer.add_theme_color_override("font_color", WQColors.GREEN_DEEP)
		answer.add_theme_constant_override("outline_size", 0)
		answer.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		answer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		qa_row.add_child(answer)
		qa_block.add_child(qa_row)

	# Z7: challenge motto beside the five target-word chips.
	var challenge_row: BoxContainer = (VBoxContainer.new() if _portrait() else HBoxContainer.new())
	challenge_row.name = "ChallengeTargetRow"
	challenge_row.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))
	column.add_child(challenge_row)
	var challenge_card: PanelContainer = PanelContainer.new()
	challenge_card.name = "ChallengeCard"
	challenge_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var challenge_box: StyleBoxFlat = WQStyles.instruction()
	challenge_box.bg_color = Color(0.90, 0.97, 0.90, 1.0)
	challenge_box.content_margin_left = UIKit.px(12.0)
	challenge_box.content_margin_right = UIKit.px(12.0)
	var challenge_pad: float = UIKit.px(2.0) if narrow_intro else UIKit.px(6.0)
	challenge_box.content_margin_top = challenge_pad
	challenge_box.content_margin_bottom = challenge_pad
	challenge_card.add_theme_stylebox_override("panel", challenge_box)
	var challenge_label: Label = _body(
		CHALLENGE, 20, WQColors.GREEN_DEEP, "ChallengeText", true)
	challenge_label.add_theme_font_size_override("font_size", body_px_small)
	challenge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	challenge_card.add_child(challenge_label)
	challenge_row.add_child(challenge_card)
	var target_panel: PanelContainer = PanelContainer.new()
	target_panel.name = "TargetWordsPanel"
	target_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	target_panel.add_theme_stylebox_override("panel", WQStyles.card_soft())
	# Always a VBox: in an HBox the wrapping OtherTargets label collapses to
	# one character per line and explodes the panel height at narrow widths.
	var target_col: VBoxContainer = VBoxContainer.new()
	target_col.alignment = BoxContainer.ALIGNMENT_CENTER
	target_col.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	target_panel.add_child(target_col)
	var other_targets: Label = UIKit.body_medium_label(OTHER_TARGETS_TEXT, 20, true, true)
	other_targets.name = "OtherTargetsText"
	other_targets.add_theme_font_size_override("font_size", body_px_small)
	other_targets.add_theme_color_override("font_color", WQColors.INK_SOFT)
	other_targets.add_theme_constant_override("outline_size", 0)
	other_targets.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	target_col.add_child(other_targets)
	target_col.add_child(_word_chips(TARGETS, "TargetWords"))
	challenge_row.add_child(target_panel)

	# Z8: READ ALOUD (secondary speaker, same combined utterance), audio/gate
	# status, gated START.
	var controls: BoxContainer = (VBoxContainer.new() if _portrait() else HBoxContainer.new())
	controls.name = "IntroControls"
	controls.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))
	column.add_child(controls)
	var listen: Button = _pill_button("READ ALOUD", false, Vector2(_lv(220.0, 220.0, 170.0), btn_h))
	listen.custom_minimum_size.y = UIKit.px(btn_h)
	listen.name = "DiscussionListenButton"
	listen.icon = ArtLibrary.UI_ACTIVITY_SOUND
	listen.add_theme_constant_override("icon_max_width", int(round(UIKit.px(24.0))))
	listen.add_theme_constant_override("h_separation", int(round(UIKit.px(8.0))))
	listen.pressed.connect(_on_discussion_listen.bind(listen))
	controls.add_child(listen)
	var status_text: String = GUIDED_OPEN_TEXT if guided_done \
		else "Tap LISTEN or READ ALOUD to hear the sentence."
	var status: Label = UIKit.body_medium_label(status_text, 20, true, true)
	status.name = "DiscussionAudioStatus"
	# Narrow widths: scale-true font so the status wraps in 2 lines instead
	# of inflating the controls row past the viewport height.
	var status_px: int = _fs(20, 20) if _layout_size().x >= 1100.0 \
		else maxi(12, int(round(20.0 * UIKit.scale)))
	status.add_theme_font_size_override("font_size", status_px)
	status.add_theme_color_override("font_color", WQColors.INK_SOFT)
	status.add_theme_constant_override("outline_size", 0)
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	controls.add_child(status)
	var start: Button = _pill_button("START SIMULATE", true, Vector2(_lv(280.0, 280.0, 220.0), btn_h))
	start.custom_minimum_size.y = UIKit.px(btn_h)
	start.name = "StartButton"
	start.disabled = not guided_done
	start.pressed.connect(_on_start_pressed)
	controls.add_child(start)
	return block


## Compact road picture clue beside the guided sentence words (the same road
## art Part 2 uses), so the guide's "look at the picture clues" points at a
## real cue on this screen. Non-interactive.
func _build_intro_picture_clue() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "IntroPicturePanel"
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var box: StyleBoxFlat = WQStyles.card_soft()
	box.content_margin_left = UIKit.px(8.0)
	box.content_margin_right = UIKit.px(8.0)
	box.content_margin_top = UIKit.px(6.0)
	box.content_margin_bottom = UIKit.px(6.0)
	panel.add_theme_stylebox_override("panel", box)
	var col: VBoxContainer = VBoxContainer.new()
	col.name = "IntroPictureCol"
	col.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	panel.add_child(col)
	var art_size: Vector2 = Vector2(UIKit.px(260.0), UIKit.px(110.0)) if _portrait() \
		else Vector2(UIKit.px(84.0), UIKit.px(40.0))
	var art: TextureRect = ArtLibrary.sprite(ArtLibrary.location("road"), art_size)
	art.name = "IntroPictureClue"
	col.add_child(art)
	var caption: Label = UIKit.body_medium_label("Picture clue", 20, true, false)
	caption.name = "IntroPictureCaption"
	caption.add_theme_font_size_override("font_size",
		maxi(12, int(round(20.0 * UIKit.scale))))
	caption.add_theme_color_override("font_color", WQColors.INK_SOFT)
	caption.add_theme_constant_override("outline_size", 0)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(caption)
	return panel


func _guided_word_button(text: String, token: String) -> Button:
	var node: Button = Button.new()
	node.name = "GuidedWord_%s" % token
	node.text = text
	node.focus_mode = Control.FOCUS_NONE
	node.clip_text = false
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.custom_minimum_size = Vector2(
		maxf(UIKit.px(_lv(180.0, 170.0, 140.0)), UIKit.px(88.0)),
		UIKit.px(72.0 if _layout_size().y < 600.0 else 88.0))
	node.add_theme_font_override("font", UIKit.font_display_face())
	node.add_theme_font_size_override("font_size", _fs(36, 36))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_focus_color", "font_disabled_color"]:
		node.add_theme_color_override(state, WQColors.INK)
	_style_choice(node, "normal")
	if guided_done:
		if token == GUIDED_TARGET:
			_style_choice(node, "correct")
		else:
			_style_choice(node, "disabled")
		node.disabled = true
	node.pressed.connect(_on_guided_word.bind(token, node))
	return node


func _make_guided_feedback_label(message: String, success: bool) -> Label:
	var label: Label = UIKit.body_medium_label(message, 20, true, true)
	label.name = "GuidedFeedback"
	# Below 1100px wide the feedback font tracks the px scale (like the intro
	# body) so the two-line success text fits the reserved panel height.
	var feedback_px: int = _fs(20, 20) if _layout_size().x >= 1100.0 \
		else maxi(12, int(round(20.0 * UIKit.scale)))
	label.add_theme_font_size_override("font_size", feedback_px)
	label.add_theme_color_override("font_color",
		WQColors.GREEN_DEEP if success else WQColors.INK_SOFT)
	label.add_theme_constant_override("outline_size", 0)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _word_chips(words: Array[String], node_name: String) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = node_name
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	for word: String in words:
		var chip: Label = UIKit.display_label(word, 18, WQColors.INK)
		chip.name = "WordChip_%s" % word
		# Chip numerals/text track the px scale (chrome, not body text) so a
		# 20px-floor label cannot inflate the intro panel at small heights.
		chip.add_theme_font_size_override("font_size",
			maxi(12, int(round(18.0 * UIKit.scale))))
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


# -----------------------------------------------------------------------------
# Gameplay header, stage, controls and progress
# -----------------------------------------------------------------------------

func _build_hud() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "TopRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))
	# BACK stays in the consistent upper-left position (team UI rules); it
	# routes through the same handler as the old HOME button.
	var back: Button = _pill_button("BACK", false, Vector2(112.0, 88.0))
	back.name = "BackButton"
	back.icon = ArtLibrary.UI_ICON_HOME
	back.add_theme_constant_override("icon_max_width", int(round(UIKit.px(24.0))))
	back.add_theme_constant_override("h_separation", int(round(UIKit.px(6.0))))
	back.pressed.connect(_on_home_pressed)
	row.add_child(back)

	var heading: VBoxContainer = VBoxContainer.new()
	heading.name = "HeaderHeading"
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	heading.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	row.add_child(heading)
	var destination: Label = UIKit.display_label(DESTINATION_TEXT, 20, WQColors.GREEN_DEEP)
	destination.name = "DestinationLabel"
	destination.add_theme_font_size_override("font_size", _fs(20, 20))
	destination.add_theme_constant_override("outline_size", 0)
	heading.add_child(destination)
	var title: Label = UIKit.display_label(
		"SIMULATE - %s" % (PART1_TITLE if _current_part() == 1 else PART2_TITLE),
		24, WQColors.INK)
	title.name = "ActivityTitle"
	title.add_theme_font_size_override("font_size", _fs(24, 24))
	title.add_theme_constant_override("outline_size", 0)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.add_child(title)

	var part_pill: PanelContainer = PanelContainer.new()
	part_pill.name = "PartPill"
	part_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pill_box: StyleBoxFlat = WQStyles.instruction()
	pill_box.bg_color = WQColors.GREEN_LIGHT
	pill_box.content_margin_top = UIKit.px(6.0)
	pill_box.content_margin_bottom = UIKit.px(6.0)
	pill_box.content_margin_left = UIKit.px(12.0)
	pill_box.content_margin_right = UIKit.px(12.0)
	part_pill.add_theme_stylebox_override("panel", pill_box)
	var part_label: Label = UIKit.display_label(
		"PART %d OF 2" % _current_part(), 20, WQColors.GREEN_DEEP)
	part_label.name = "PartLabel"
	part_label.add_theme_font_size_override("font_size", _fs(20, 20))
	part_label.add_theme_constant_override("outline_size", 0)
	part_pill.add_child(part_label)
	row.add_child(part_pill)

	var progress: Label = UIKit.display_label(
		"Item %d of %d" % [item_index + 1, TOTAL_ITEMS], 24, WQColors.INK_SOFT)
	progress.name = "ProgressText"
	progress.add_theme_font_size_override("font_size", _fs(24, 24))
	progress.add_theme_constant_override("outline_size", 0)
	progress.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(progress)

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
		"Score: %d / %d" % [score, TOTAL_ITEMS], 24, WQColors.GREEN_DEEP)
	score_label.name = "ScoreCount"
	score_label.add_theme_font_size_override("font_size", _fs(24, 24))
	score_label.add_theme_constant_override("outline_size", 0)
	_score_label = score_label
	counter.add_child(score_label)
	row.add_child(counter)
	return row


func _build_instruction_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "InstructionPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	panel.add_theme_stylebox_override("panel", WQStyles.instruction())
	var column: VBoxContainer = VBoxContainer.new()
	column.name = "InstructionColumn"
	column.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	panel.add_child(column)

	if _current_part() == 1:
		var instruction: Label = UIKit.body_medium_label(PART1_INSTRUCTION, 24, true, true)
		instruction.name = "InstructionText"
		instruction.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		instruction.add_theme_font_size_override("font_size", _fs(24, 24))
		instruction.add_theme_color_override("font_color", WQColors.INK)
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
		var sentence: Label = UIKit.display_label(str(_item()["sentence"]), 36,
			Color(0.14, 0.38, 0.18))
		sentence.name = "SentenceText"
		sentence.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sentence.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sentence.add_theme_font_size_override("font_size", _fs(36, 36))
		sentence.add_theme_constant_override("outline_size", 0)
		sentence_card.add_child(sentence)
		column.add_child(sentence_card)
		var instruction2: Label = UIKit.body_medium_label(PART2_INSTRUCTION, 24, true, true)
		instruction2.name = "Part2InstructionText"
		instruction2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		instruction2.add_theme_font_size_override("font_size", _fs(24, 24))
		instruction2.add_theme_color_override("font_color", WQColors.INK)
		instruction2.add_theme_constant_override("outline_size", 0)
		column.add_child(instruction2)
		var request_holder: PanelContainer = PanelContainer.new()
		request_holder.name = "RequestHolder"
		var request_box: StyleBoxFlat = WQStyles.instruction()
		request_box.bg_color = Color(1.0, 0.96, 0.86, 1.0)
		request_box.content_margin_left = UIKit.px(10.0)
		request_box.content_margin_right = UIKit.px(10.0)
		request_box.content_margin_top = UIKit.px(4.0)
		request_box.content_margin_bottom = UIKit.px(4.0)
		request_holder.add_theme_stylebox_override("panel", request_box)
		request_holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var request: Label = UIKit.display_label(
			"Find the word: \"%s\"." % str(_item()["target"]), 24, WQColors.INK)
		request.name = "RequestedWord"
		request.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		request.add_theme_font_size_override("font_size", _fs(24, 24))
		request.add_theme_constant_override("outline_size", 0)
		request_holder.add_child(request)
		column.add_child(request_holder)
	return panel


func _build_stage() -> Control:
	# Transparent stage: the production 3D road stays visible behind the
	# signpost choices (EXPLORE pattern). No panel, no 2D friends.
	var stage: Control = Control.new()
	stage.name = "ExploreStage"
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Fill to its minimum height, never expand: when feedback text appears
	# the controls row may grow a few pixels, and an expanding stage would
	# shrink/move with it. Leftover column space (or the portrait spacers)
	# absorbs the change instead, keeping the stage rect pixel-stable.
	stage.custom_minimum_size = Vector2(0.0, UIKit.px(_lv(176.0, 164.0, 150.0)))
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
	# Rebuild-safe states: a resize after answering must not lose the paints
	# (and a wrongly tapped sign stays disabled for this item).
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
	var column: VBoxContainer = VBoxContainer.new()
	column.name = "AnswerColumn"
	column.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	panel.add_child(column)

	# Feedback strip ABOVE the buttons: inside the right rail the feedback
	# text gets the full rail width (one line) instead of squeezing between
	# LISTEN/REPLAY/NEXT. Swapped in place by _show_feedback, never rebuilt.
	var feedback: PanelContainer = PanelContainer.new()
	feedback.name = "FeedbackPanel"
	feedback.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	feedback.custom_minimum_size = Vector2(0.0, UIKit.px(64.0))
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
		feedback.add_child(_status_label)

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "ControlsRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))
	column.add_child(row)

	# Speaker controls ONLY play audio (target word in Part 1, the full
	# sentence in Part 2). They never select, fill, score or advance.
	var listen: Button = _pill_button("LISTEN", true, Vector2(176.0, 88.0))
	listen.name = "ListenButton"
	listen.icon = ArtLibrary.UI_ACTIVITY_SOUND
	listen.add_theme_constant_override("icon_max_width", int(round(UIKit.px(28.0))))
	listen.add_theme_constant_override("h_separation", int(round(UIKit.px(8.0))))
	listen.pressed.connect(_on_listen_pressed)
	row.add_child(listen)
	var replay: Button = _pill_button("REPLAY", false, Vector2(176.0, 88.0))
	replay.name = "ReplayButton"
	replay.icon = ArtLibrary.UI_ACTIVITY_SOUND
	replay.add_theme_constant_override("icon_max_width", int(round(UIKit.px(28.0))))
	replay.add_theme_constant_override("h_separation", int(round(UIKit.px(8.0))))
	replay.pressed.connect(_on_listen_pressed)
	row.add_child(replay)
	var spacer: Control = Control.new()
	spacer.name = "ControlsSpacer"
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)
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


func _build_picture_clue() -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "PictureCluePanel"
	panel.custom_minimum_size = Vector2(0.0, UIKit.px(_lv(48.0, 44.0, 40.0)))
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
		20, true, false)
	caption.name = "PictureClueCaption"
	caption.custom_minimum_size = Vector2(UIKit.px(_lv(360.0, 290.0, 230.0)), 0.0)
	caption.add_theme_font_size_override("font_size", _fs(20, 20))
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
	var title: Label = UIKit.display_label(
		"THE SAFE ROAD WORD TRAIL COMPLETE!", 32, WQColors.GREEN_DEEP)
	title.name = "CompletionTitle"
	title.add_theme_font_size_override("font_size", _fs(32, 32))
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
	# Distinguishes eventual correctness (score) from first-try mastery.
	column.add_child(_body(
		"Mastered means right on the first try, every time. "
		+ "Review words were answered correctly too!",
		15, WQColors.INK_SOFT, "MasteryNote", true))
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
		var first_try_correct: int = 0
		var items: int = 0
		for index: int in TOTAL_ITEMS:
			if str(_item_at(index).get("target", "")) != word:
				continue
			items += 1
			attempts += int(item_attempts.get(index, 0))
			if bool(item_resolved.get(index, false)):
				resolved += 1
				if int(item_attempts.get(index, 0)) == 1:
					first_try_correct += 1
			if int(item_attempts.get(index, 0)) > 1:
				retries += 1
		result[word] = {
			"attempts": attempts, "resolved": resolved, "retries": retries,
			"first_try_correct": first_try_correct, "first_try_total": items,
			"items": items,
		}
	return result


func _on_discussion_listen(button: Button = null) -> void:
	# Stop first so rapid taps cannot stack two readings of the same sentence.
	if _demo_reading:
		return
	_demo_reading = true
	WordTrailAudio.stop()
	last_audio_request = GUIDED_DEMO_UTTERANCE
	last_audio_ok = _speak_sentence_female(last_audio_request)
	if button != null and is_instance_valid(button):
		button.text = "READING..."
		if button.has_theme_stylebox_override("normal"):
			button.add_theme_stylebox_override("normal", WQStyles.button("hint"))
	var status: Label = find_child("DiscussionAudioStatus", true, false) as Label
	if status != null and is_instance_valid(status):
		status.text = ("Reading the sentence and prompt..." if last_audio_ok
			else "No voice available - read the sentence yourself.")
	await get_tree().create_timer(1.2).timeout
	_demo_reading = false
	if button != null and is_instance_valid(button):
		button.text = "READ ALOUD"
		button.add_theme_stylebox_override("normal", WQStyles.button("secondary"))
	if status != null and is_instance_valid(status):
		status.text = GUIDED_OPEN_TEXT if guided_done \
			else "Tap LISTEN or READ ALOUD to hear the sentence."


## Guided-demo speaker: replays the SAME combined utterance as READ ALOUD
## ("We can help. Tap the word we.", female TTS; no clip exists) so the
## sentence is always heard before the target is named, whichever speaker
## is tapped first. Audio-only: never taps a word, enables START, or scores.
func _on_guided_listen() -> void:
	if _demo_reading:
		return
	_demo_reading = true
	WordTrailAudio.stop()
	last_audio_request = GUIDED_DEMO_UTTERANCE
	last_audio_ok = _speak_sentence_female(last_audio_request)
	if not last_audio_ok:
		var status: Label = find_child(
			"DiscussionAudioStatus", true, false) as Label
		if status != null and is_instance_valid(status):
			status.text = "No voice available - read the words yourself."
	await get_tree().create_timer(1.2).timeout
	_demo_reading = false


## Guided-demo word tap: separate handler/state from the scored choices.
## Touches ONLY guided_done, button paints, feedback text, and START's
## disabled state - never score, attempts, resolved, missed, or mastery.
func _on_guided_word(token: String, chosen: Button) -> void:
	if guided_done or phase != "intro":
		return
	WordTrailAudio.stop()
	if _normalise(token) == GUIDED_TARGET:
		guided_done = true
		_style_choice(chosen, "correct")
		for button: Button in _guided_buttons:
			if button != chosen:
				_style_choice(button, "disabled")
			button.disabled = true
		Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
		_show_guided_feedback(GUIDED_SUCCESS, true)
		var status: Label = find_child(
			"DiscussionAudioStatus", true, false) as Label
		if status != null and is_instance_valid(status):
			status.text = GUIDED_OPEN_TEXT
		var start: Button = find_child("StartButton", true, false) as Button
		if start != null:
			start.disabled = false
	else:
		# Unlimited, unpunished retries: every demo word stays enabled and
		# tappable; feedback carries the positional clue.
		Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
		_show_guided_feedback(GUIDED_RETRY, false)


func _show_guided_feedback(message: String, success: bool) -> void:
	# In-place swap only (never _rebuild: it would stop audio and lose state).
	var panel: PanelContainer = find_child(
		"GuidedFeedbackPanel", true, false) as PanelContainer
	if panel == null:
		return
	for child: Node in panel.get_children():
		panel.remove_child(child)
		child.queue_free()
	panel.add_theme_stylebox_override("panel",
		WQStyles.feedback(success) if success else StyleBoxEmpty.new())
	panel.add_child(_make_guided_feedback_label(message, success))


func _on_start_pressed() -> void:
	# Handler-level gate (signal emits bypass Button.disabled in tests/UI):
	# START only advances once the guided demo word has been tapped.
	if not guided_done:
		return
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	phase = "part1"
	item_index = 0
	_rebuild()


## Female-voice helpers, identical to Road EXPLORE/LEARN: the Zira SIMULATE
## recording bank first, otherwise platform TTS restricted to a verified
## female voice (fail-closed `false` instead of ever falling back to a
## male/default voice). The five target words all have Zira clips; the
## Part 2 sentences have no clips and are served by female TTS by design.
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


func _play_current() -> void:
	WordTrailAudio.stop()
	if _current_part() == 2:
		last_audio_request = str(_item()["sentence"])
		last_audio_ok = _speak_sentence_female(last_audio_request)
	else:
		last_audio_request = _target()
		last_audio_ok = _speak_word_female(last_audio_request)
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
	# Normalised lookup so the guided sentence's capitalised "We" shares the
	# "we" fill with the lowercase scored choices.
	var fill: Color = WORD_COLORS.get(_normalise(button.text), WQColors.CREAM)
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
	# No speaker icon on choices: tapping a choice is an answer, not audio.
	# EXPLORE choice signs carry no icon for the same reason.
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
	item_attempts[item_index] = int(item_attempts.get(item_index, 0)) + 1
	var correct: bool = _normalise(choice) == _normalise(_target())
	WordTrailAudio.stop()
	for button: Button in _choice_buttons:
		_style_choice(button, "normal")
	if correct:
		answered = true
		wrong_choice = ""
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
			button.disabled = true
		Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
		_show_feedback(SUCCESS, true)
		_refresh_next()
		_presentation_point(_target())
	else:
		_record_miss(_target())
		wrong_choice = choice
		_style_choice(chosen, "wrong")
		chosen.disabled = true
		Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
		_show_feedback(RETRY, false)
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
	# NEXT is always visible; it enables only after a correct answer, so the
	# controls row never shifts when feedback appears.
	var next: Button = find_child("NextButton", true, false) as Button
	if next != null:
		next.disabled = not answered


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
	wrong_choice = ""
	_rebuild()


func _on_continue_part2() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	phase = "part2"
	item_index = PART_SIZE
	answered = false
	wrong_choice = ""
	_rebuild()


func _finish() -> void:
	completed = true
	phase = "complete"
	if not completion_recorded:
		completion_recorded = true
		var performance: Dictionary = _word_performance()
		# One batched save for both writes (EXPLORE pattern): the canonical
		# recorder's own save_progress() no-ops while the batch is suspended,
		# and end_batch() persists the whole payload exactly once.
		GameState.begin_batch()
		var d: Dictionary = GameState.word_trail.duplicate(true)
		var prior_best: int = int((d.get(SAVE_KEY, {}) as Dictionary).get("best_score", 0))
		d[SAVE_KEY] = {
			"score": score,
			"best_score": maxi(prior_best, score),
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
		# Step completion never calls record_attempt(): no stars/unlock here.
		GameState.record_word_trail_step(
			"road", "step3", score, TOTAL_ITEMS, missed.duplicate())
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
		maxf(UIKit.px(min_size.y), UIKit.px(88.0)))
	node.add_theme_font_override("font", UIKit.font_display_face())
	node.add_theme_font_size_override("font_size", _fs(28, 28))
	var ink: Color = Color(1.0, 0.98, 0.92) if primary else WQColors.INK
	for state: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_focus_color", "font_disabled_color"]:
		node.add_theme_color_override(state, ink)
	var kind: String = "primary" if primary else "secondary"
	node.add_theme_stylebox_override("normal", WQStyles.button(kind))
	node.add_theme_stylebox_override("hover", WQStyles.button(kind, "hover"))
	node.add_theme_stylebox_override("focus", WQStyles.button(kind, "focus"))
	node.add_theme_stylebox_override("pressed", WQStyles.button(kind, "pressed"))
	node.add_theme_stylebox_override("hover_pressed", WQStyles.button(kind, "pressed"))
	node.add_theme_stylebox_override("disabled", WQStyles.button("disabled"))
	return node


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
