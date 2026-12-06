class_name WordCornerActivity
extends Control
## Session 1 - HOME / LEARN: Word Corner.
##
## This is the full lesson screen that opens when the learner taps LEARN on the Session 1
## HOME activity-selection grid. It is an introduction, not a quiz: five high-frequency
## words are shown one at a time with a picture clue and a replayable pronunciation button.
##
## The screen is a real 2D activity on an original illustrated home interior. The room,
## the waving schoolgirl guide and the five picture clues are original SVG assets in
## assets/art/word_corner/, rasterised at import time and safe under GL Compatibility.
## The guide is activity artwork only: the saved Boy/Girl character and 3D avatar are
## never read or changed. The carved title sign and foliage reuse the project's own
## vector art so the lesson stays in the game's established visual language.
##
## Names come from GameState.player_name (the profile the learner created on Character
## Select). No sample name is stored in code. Voice comes from Session1Audio.play_word(),
## the same registry the other Session 1 activities use, and a missing or muted recording
## is reported on screen instead of being faked.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")

## Original vector art authored for this screen (assets/art/word_corner/). All of it is
## plain SVG rasterised at import time, so it stays cheap under GL Compatibility.
const ART_ROOM: Texture2D = preload("res://assets/art/word_corner/room_interior.svg")
const ART_GUIDE: Texture2D = preload("res://assets/art/word_corner/guide_girl.svg")
const ART_CLUES: Dictionary = {
	"the": preload("res://assets/art/word_corner/clue_book.svg"),
	"a": preload("res://assets/art/word_corner/clue_apple.svg"),
	"to": preload("res://assets/art/word_corner/clue_arrow.svg"),
	"is": preload("res://assets/art/word_corner/clue_star.svg"),
	"it": preload("res://assets/art/word_corner/clue_cat.svg"),
}

## Return destination: the four-card Session 1 HOME activity-selection grid.
const HUB_SCENE: String = "res://scenes/ui/HomeWordCorner.tscn"

const TARGET_WORDS: Array[String] = ["the", "a", "to", "is", "it"]
const WELCOME_TEXT: String = "Hello, young learner! Tap a word to hear it. Look at the picture and say the word."
const DESTINATION_TEXT: String = "DESTINATION: HOME"
const HOME_TEXT: String = "HOME"
const FALLBACK_NAME: String = "Learner"

## Each card keeps its own colour, so a child can tell them apart without reading.
const CARD_COLORS: Array[Color] = [
	Color(0.99, 0.83, 0.55),  # the - warm gold
	Color(0.72, 0.90, 0.62),  # a   - apple green
	Color(0.60, 0.81, 0.96),  # to  - sky blue
	Color(0.94, 0.72, 0.85),  # is  - pink
	Color(0.78, 0.74, 0.95),  # it  - lilac
]
const CARD_BORDERS: Array[Color] = [
	Color(0.62, 0.39, 0.14),
	Color(0.28, 0.53, 0.24),
	Color(0.20, 0.44, 0.65),
	Color(0.60, 0.29, 0.47),
	Color(0.41, 0.35, 0.66),
]

## Exact six-step strip from the Word Corner reference.
const INSTRUCTIONS: Array[String] = [
	"Tap each word card.",
	"Listen to the word.",
	"Look at the picture clue.",
	"Repeat the word.",
	"Tap the speaker if you want to hear it again.",
	"When you are ready, find the words in a simple sentence.",
]
const BADGE_COLORS: Array[Color] = [
	Color(0.98, 0.55, 0.32),
	Color(0.98, 0.75, 0.25),
	Color(0.44, 0.72, 0.35),
	Color(0.30, 0.65, 0.86),
	Color(0.58, 0.50, 0.85),
	Color(0.88, 0.45, 0.64),
]

const INK: Color = Color(0.18, 0.12, 0.07)
const CREAM: Color = Color(1.0, 0.98, 0.92)
const WOOD: Color = Color(0.66, 0.44, 0.24)
const WOOD_DARK: Color = Color(0.27, 0.15, 0.07)
const LEAF: Color = Color(0.20, 0.55, 0.28)
const LEAF_DEEP: Color = Color(0.12, 0.36, 0.18)
const BLUE: Color = Color(0.17, 0.46, 0.82)

## A short introductory sentence used in Step 6. Only target words that actually appear in
## the sentence are required; "to" and "it" are taught in the word cards but not present here.
const SENTENCE_TEXT: String = "The cat is a pet."
const SENTENCE_TARGETS: Array[String] = ["the", "is", "a"]
const SENTENCE_TRANSITION: String = "Great job! You have explored all five words. Now, let's find them in a simple sentence!"
const SENTENCE_PROMPT: String = "Tap the target words you learned: the, a, to, is, it."
const SENTENCE_DONE_TEXT: String = "Great job! You found all the target words in the sentence!"
const COMPLETION_TEXT: String = "Activity 1 - Word Corner is completed! You explored all five words."

## Test hook. The navigation test needs to prove the HOME button was pressed without
## letting SceneRouter replace the scene inside a SubViewport (see UIKit.forced_viewport_size).
static var suppress_navigation: bool = false

var selected_word: String = ""
var home_press_count: int = 0
## Records the LAST pronunciation REQUEST, not proof that sound reached a speaker.
var last_spoken_word: String = ""
var last_play_ok: bool = false
## Step 1-5 exploration: every target word the learner has tapped at least once.
var explored_words: Array[String] = []
## Step 6 sentence stage. It appears only after all five words have been explored.
var sentence_stage: bool = false
var sentence_targets_found: Array[String] = []
var sentence_completed: bool = false
var activity_completed: bool = false

var _root_ui: Control = null
var _cards: Dictionary = {}
var _status_label: Label = null
var _title_label: Label = null
var _progress_label: Label = null
var _main_column: VBoxContainer = null
var _cards_row: Control = null
var _sentence_panel: Control = null
var _sentence_status_label: Label = null
var _sentence_word_buttons: Array[Button] = []
var _sentence_continue_button: Button = null


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	_rebuild()
	if not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)


func _layout_size() -> Vector2:
	var view: Vector2 = get_viewport().get_visible_rect().size
	if view.length_squared() <= 1.0:
		view = UIKit.DESIGN_SIZE
	return view


func _on_viewport_resized() -> void:
	_rebuild()


## Clears first: queue_free() alone leaves the previous page in the tree for one frame,
## which is exactly how a resize ends up drawing two copies of the lesson on top of each
## other. Rebuilding also re-reads UIKit.scale, so a window resize cannot leave the cards
## measured at the old scale.
func _rebuild() -> void:
	if not is_inside_tree():
		return
	_clear()
	var size: Vector2 = _layout_size()
	UIKit.begin(size)

	var room: TextureRect = TextureRect.new()
	room.name = "RoomBackdrop"
	room.texture = ART_ROOM
	room.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	room.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(room)
	add_child(room)
	# A very light warm wash keeps cream panels and dark ink readable over the artwork
	# without flattening the illustration.
	var wash: ColorRect = UIKit.rect(Color(1.0, 0.97, 0.90, 0.10))
	wash.name = "RoomWash"
	UIKit.full_rect(wash)
	add_child(wash)

	var page: MarginContainer = MarginContainer.new()
	page.name = "Page"
	UIKit.full_rect(page)
	var side: float = clampf(UIKit.safe_inset(size.x, true), 16.0, 40.0)
	var vertical: float = clampf(UIKit.safe_inset(size.y, false), 10.0, 18.0)
	page.add_theme_constant_override("margin_left", int(round(UIKit.px(side))))
	page.add_theme_constant_override("margin_right", int(round(UIKit.px(side))))
	page.add_theme_constant_override("margin_top", int(round(UIKit.px(vertical))))
	page.add_theme_constant_override("margin_bottom", int(round(UIKit.px(vertical))))
	add_child(page)
	# Anchored to the upper-right so it stays out of the title sign and the card row.
	add_child(_build_bubble())

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "PageColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	page.add_child(column)

	column.add_child(_build_top_row())
	column.add_child(_build_title_row())

	var main: HBoxContainer = HBoxContainer.new()
	main.name = "MainArea"
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	column.add_child(main)
	main.add_child(_build_guide())
	main.add_child(_build_main_column())

	column.add_child(_build_instructions())
	_root_ui = page
	_repaint_cards()


func _clear() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_cards.clear()
	_status_label = null
	_title_label = null
	_progress_label = null
	_main_column = null
	_cards_row = null
	_sentence_panel = null
	_sentence_status_label = null
	_sentence_word_buttons.clear()
	_sentence_continue_button = null


# -----------------------------------------------------------------------------
# Header: destination sign, dynamic title, HOME button
# -----------------------------------------------------------------------------

func _build_top_row() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "TopRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))

	var sign: PanelContainer = PanelContainer.new()
	sign.name = "DestinationSign"
	var wood_box: StyleBoxFlat = _flat_box(WOOD, 14.0)
	wood_box.set_border_width_all(maxi(3, int(round(UIKit.px(5.0)))))
	wood_box.border_color = WOOD_DARK
	wood_box.content_margin_left = UIKit.px(16.0)
	wood_box.content_margin_right = UIKit.px(16.0)
	wood_box.content_margin_top = UIKit.px(5.0)
	wood_box.content_margin_bottom = UIKit.px(6.0)
	wood_box.shadow_color = Color(0.10, 0.05, 0.02, 0.24)
	wood_box.shadow_size = int(round(UIKit.px(5.0)))
	wood_box.shadow_offset = Vector2(0.0, UIKit.px(3.0))
	sign.add_theme_stylebox_override("panel", wood_box)
	var sign_row: HBoxContainer = HBoxContainer.new()
	sign_row.add_theme_constant_override("separation", int(round(UIKit.px(7.0))))
	sign.add_child(sign_row)
	var house: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_ICON_HOME, Vector2(UIKit.px(24.0), UIKit.px(24.0)))
	house.modulate = Color(1.0, 0.92, 0.72)
	sign_row.add_child(house)
	var sign_label: Label = UIKit.display_label(DESTINATION_TEXT, 19, CREAM)
	sign_label.name = "DestinationLabel"
	sign_label.add_theme_color_override("font_outline_color", WOOD_DARK)
	sign_label.add_theme_constant_override("outline_size", maxi(2, int(round(UIKit.px(2.0)))))
	sign_row.add_child(sign_label)
	row.add_child(sign)

	var spacer: Control = Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)

	var home: Button = _pill_button(HOME_TEXT, true, Vector2(148.0, 68.0))
	home.name = "HomeButton"
	home.icon = ArtLibrary.UI_ICON_HOME
	home.add_theme_constant_override("icon_max_width", int(round(UIKit.px(26.0))))
	home.add_theme_constant_override("h_separation", int(round(UIKit.px(8.0))))
	home.pressed.connect(_on_home_pressed)
	row.add_child(home)
	return row


func _build_title_row() -> Control:
	var holder: CenterContainer = CenterContainer.new()
	holder.name = "TitleHolder"
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# The project's carved sign art already carries the wooden plank and green foliage.
	# Its lettering is intentionally absent, so the player's name stays live text.
	var sign_size: Vector2 = UIKit.svec(Vector2(360.0, 189.0))
	var sign: TextureRect = TextureRect.new()
	sign.name = "TitleSign"
	sign.texture = ArtLibrary.UI_LOGO_SIGN
	sign.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sign.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sign.custom_minimum_size = sign_size
	holder.add_child(sign)

	# The saved profile is authoritative. Preserve the learner's own capitalisation and
	# degrade gracefully to a neutral name when a save is missing or the field is empty.
	var profile_name: String = GameState.player_name.strip_edges()
	if profile_name.is_empty():
		profile_name = FALLBACK_NAME
	var text: String = "%s's Word Corner" % profile_name
	var inner: Rect2 = ArtLibrary.logo_inner_rect(Rect2(Vector2.ZERO, sign_size))
	var title: Label = UIKit.display_label(text, 30, Color(1.0, 0.95, 0.78))
	title.name = "PlayerTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_outline_color", Color(0.24, 0.11, 0.04))
	title.add_theme_constant_override("outline_size", maxi(3, int(round(UIKit.px(4.0)))))
	var face: Font = UIKit.font_display_face()
	if face != null:
		var fitted: int = ArtLibrary.fit_font_size(
			face, text, inner.size.x - UIKit.px(12.0), 38, 21)
		title.add_theme_font_size_override("font_size", fitted)
	title.position = inner.position
	title.size = inner.size
	_title_label = title
	holder.add_child(title)
	return holder


# -----------------------------------------------------------------------------
# Guide character, welcome bubble and word cards
# -----------------------------------------------------------------------------

func _build_guide() -> Control:
	var slot: Control = Control.new()
	slot.name = "GuideSlot"
	slot.custom_minimum_size = Vector2(UIKit.px(196.0), 0.0)
	slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var column: VBoxContainer = VBoxContainer.new()
	UIKit.full_rect(column)
	column.add_theme_constant_override("separation", 0)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(column)
	column.add_child(UIKit.spacer(0.0, true))
	# Original illustrated schoolgirl, not the player's saved avatar. Transparent SVG so
	# she stands in the room instead of sitting in a rectangular card.
	var figure: TextureRect = ArtLibrary.sprite(
		ART_GUIDE, Vector2(UIKit.px(184.0), UIKit.px(299.0)))
	figure.name = "GuideFigure"
	figure.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	figure.size_flags_vertical = Control.SIZE_SHRINK_END
	column.add_child(figure)
	# A little air under her feet keeps her clear of the first word card.
	column.add_child(UIKit.spacer(10.0))
	return slot


func _build_main_column() -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	column.name = "MainColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	_main_column = column

	# The welcome bubble is an anchored overlay in the upper-right (added in _rebuild),
	# so it does not consume vertical space that the cards and instruction strip need.
	var progress: Label = UIKit.body_medium_label(_progress_text(), 16, true, true)
	progress.name = "ProgressLine"
	progress.custom_minimum_size = Vector2(0.0, UIKit.px(18.0))
	progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	progress.add_theme_color_override("font_color", Color(0.18, 0.38, 0.16))
	progress.add_theme_constant_override("outline_size", 0)
	column.add_child(progress)
	_progress_label = progress

	var status: Label = UIKit.body_medium_label(_status_text(), 16, true, true)
	status.name = "StatusLine"
	status.custom_minimum_size = Vector2(0.0, UIKit.px(18.0))
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_color_override("font_color", Color(0.28, 0.16, 0.06))
	status.add_theme_constant_override("outline_size", 0)
	column.add_child(status)
	_status_label = status

	_cards_row = _build_cards()
	column.add_child(_cards_row)
	_sentence_panel = _build_sentence_panel()
	_sentence_panel.visible = sentence_stage
	_cards_row.visible = not sentence_stage
	column.add_child(_sentence_panel)
	_refresh_sentence_ui()
	return column


func _build_bubble() -> Control:
	var host: Control = Control.new()
	host.name = "BubbleHost"
	host.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	host.offset_left = -UIKit.px(446.0)
	host.offset_right = -UIKit.px(24.0)
	host.offset_top = UIKit.px(96.0)
	host.offset_bottom = UIKit.px(190.0)
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var bubble: PanelContainer = PanelContainer.new()
	bubble.name = "WelcomeBubble"
	UIKit.full_rect(bubble)
	var box: StyleBoxFlat = _flat_box(CREAM, 22.0)
	box.set_border_width_all(maxi(2, int(round(UIKit.px(4.0)))))
	box.border_color = Color(0.92, 0.66, 0.28)
	box.content_margin_left = UIKit.px(18.0)
	box.content_margin_right = UIKit.px(18.0)
	box.content_margin_top = UIKit.px(9.0)
	box.content_margin_bottom = UIKit.px(10.0)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.18)
	box.shadow_size = int(round(UIKit.px(5.0)))
	box.shadow_offset = Vector2(0.0, UIKit.px(3.0))
	bubble.add_theme_stylebox_override("panel", box)

	var label: Label = UIKit.body_medium_label(WELCOME_TEXT, 18, true, true)
	label.name = "WelcomeText"
	label.custom_minimum_size = Vector2(UIKit.px(390.0), 0.0)
	label.add_theme_color_override("font_color", INK)
	label.add_theme_constant_override("outline_size", 0)
	bubble.add_child(label)
	host.add_child(bubble)

	# The tail points down-left, towards the guide on the left of the screen.
	var tail: BubbleTail = BubbleTail.new()
	tail.name = "BubbleTail"
	tail.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	tail.offset_left = UIKit.px(34.0)
	tail.offset_right = UIKit.px(68.0)
	tail.offset_top = -UIKit.px(20.0)
	tail.offset_bottom = UIKit.px(2.0)
	host.add_child(tail)
	return host


func _build_cards() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "WordCards"
	row.add_theme_constant_override("separation", int(round(UIKit.px(9.0))))
	row.custom_minimum_size = Vector2(0.0, UIKit.px(176.0))
	for index: int in TARGET_WORDS.size():
		var word: String = TARGET_WORDS[index]
		row.add_child(_build_word_card(word, CARD_COLORS[index], CARD_BORDERS[index]))
	return row


func _build_word_card(word: String, fill: Color, border: Color) -> Control:
	var card: PanelContainer = PanelContainer.new()
	card.name = "Card_%s" % word
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	card.custom_minimum_size = Vector2(UIKit.px(150.0), UIKit.px(176.0))
	card.set_meta("fill", fill)
	card.set_meta("border", border)
	_cards[word] = card

	var body: MarginContainer = MarginContainer.new()
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_constant_override("margin_left", int(round(UIKit.px(6.0))))
	body.add_theme_constant_override("margin_right", int(round(UIKit.px(6.0))))
	body.add_theme_constant_override("margin_top", int(round(UIKit.px(2.0))))
	body.add_theme_constant_override("margin_bottom", int(round(UIKit.px(2.0))))
	card.add_child(body)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(round(UIKit.px(1.0))))
	body.add_child(column)

	# The whole upper face is the card tap target. It is a Control with gui_input rather
	# than a Button so the speaker button below stays a separate, independently tappable
	# control instead of being swallowed by an overlay.
	var tap: VBoxContainer = VBoxContainer.new()
	tap.name = "Tap_%s" % word
	tap.mouse_filter = Control.MOUSE_FILTER_STOP
	tap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tap.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	tap.gui_input.connect(_on_card_input.bind(word, card))
	tap.mouse_entered.connect(_on_card_hover.bind(card, true))
	tap.mouse_exited.connect(_on_card_hover.bind(card, false))
	column.add_child(tap)

	# A small cream picture window frames each original illustration so the five cards
	# read as one designed set instead of loose icons on coloured paper.
	var frame: PanelContainer = PanelContainer.new()
	frame.name = "ClueFrame_%s" % word
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var frame_box: StyleBoxFlat = _flat_box(Color(1.0, 0.98, 0.91, 0.92), int(round(UIKit.px(16.0))))
	frame_box.set_border_width_all(maxi(1, int(round(UIKit.px(2.0)))))
	frame_box.border_color = Color(1.0, 1.0, 1.0, 0.85)
	frame.add_theme_stylebox_override("panel", frame_box)
	tap.add_child(frame)
	var clue: TextureRect = ArtLibrary.sprite(
		ART_CLUES.get(word, ArtLibrary.UI_STAR) as Texture2D,
		Vector2(UIKit.px(52.0), UIKit.px(52.0)))
	clue.name = "Clue_%s" % word
	clue.custom_minimum_size = Vector2(UIKit.px(52.0), UIKit.px(52.0))
	frame.add_child(clue)

	var label: Label = UIKit.display_label(word, 26, INK)
	label.name = "Word_%s" % word
	label.add_theme_color_override("font_outline_color", Color(1.0, 1.0, 1.0, 0.6))
	label.add_theme_constant_override("outline_size", maxi(1, int(round(UIKit.px(2.0)))))
	label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tap.add_child(label)

	var speaker_row: HBoxContainer = HBoxContainer.new()
	speaker_row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(speaker_row)
	var speaker: Button = Button.new()
	speaker.name = "Speak_%s" % word
	speaker.text = ""
	speaker.focus_mode = Control.FOCUS_NONE
	speaker.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	speaker.custom_minimum_size = Vector2(
		maxf(UIKit.px(88.0), UIKit.px(UIKit.MIN_TOUCH.x)),
		maxf(UIKit.px(88.0), UIKit.px(UIKit.MIN_TOUCH.y)))
	speaker.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		speaker.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var glyph: SpeakerGlyph = SpeakerGlyph.new()
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(glyph)
	speaker.add_child(glyph)
	speaker.pressed.connect(_on_speaker_pressed.bind(word))
	speaker_row.add_child(speaker)
	return card


# -----------------------------------------------------------------------------
# Bottom instruction strip
# -----------------------------------------------------------------------------

func _build_instructions() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "InstructionsPanel"
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.97, 0.88), 18.0)
	box.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	box.border_color = Color(0.86, 0.62, 0.26)
	box.content_margin_left = UIKit.px(12.0)
	box.content_margin_right = UIKit.px(12.0)
	box.content_margin_top = UIKit.px(6.0)
	box.content_margin_bottom = UIKit.px(3.0)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.16)
	box.shadow_size = int(round(UIKit.px(4.0)))
	box.shadow_offset = Vector2(0.0, UIKit.px(2.0))
	panel.add_theme_stylebox_override("panel", box)

	# Rows of HBoxes rather than a GridContainer: GridContainer sizes each column to its
	# widest minimum and ignores spare width, so a wrapping instruction stayed pinned to
	# its 190px minimum and grew to four lines on small windows. HBox cells expand into
	# the space the strip actually has, which keeps every step to one or two lines.
	var shell: VBoxContainer = VBoxContainer.new()
	shell.name = "InstructionShell"
	shell.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	panel.add_child(shell)

	# One blue tab, nothing else competing with the six steps.
	var header: HBoxContainer = HBoxContainer.new()
	header.name = "InstructionHeader"
	shell.add_child(header)
	var tab: PanelContainer = PanelContainer.new()
	var tab_box: StyleBoxFlat = _flat_box(Color(0.18, 0.46, 0.78), int(round(UIKit.px(12.0))))
	tab_box.set_border_width_all(maxi(1, int(round(UIKit.px(2.0)))))
	tab_box.border_color = Color(0.10, 0.28, 0.52)
	tab_box.content_margin_left = UIKit.px(14.0)
	tab_box.content_margin_right = UIKit.px(14.0)
	tab_box.content_margin_top = UIKit.px(2.0)
	tab_box.content_margin_bottom = UIKit.px(3.0)
	tab.add_theme_stylebox_override("panel", tab_box)
	var tab_label: Label = UIKit.display_label("INSTRUCTIONS", 15, CREAM)
	tab_label.add_theme_color_override("font_outline_color", Color(0.08, 0.20, 0.38))
	tab_label.add_theme_constant_override("outline_size", maxi(1, int(round(UIKit.px(2.0)))))
	tab.add_child(tab_label)
	header.add_child(tab)

	# Always three columns by two rows. Each cell is badge + text only, with the badge
	# pinned to the top of its row so all three badges on a row share the same baseline.
	var grid: VBoxContainer = VBoxContainer.new()
	grid.name = "InstructionGrid"
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("separation", int(round(UIKit.px(9.0))))
	shell.add_child(grid)

	var row: HBoxContainer = null
	for index: int in INSTRUCTIONS.size():
		if index % 3 == 0:
			row = HBoxContainer.new()
			row.name = "InstructionRow_%d" % (index / 3 + 1)
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_theme_constant_override("separation", int(round(UIKit.px(16.0))))
			grid.add_child(row)
		var cell: HBoxContainer = HBoxContainer.new()
		cell.name = "Instruction_%d" % (index + 1)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", int(round(UIKit.px(9.0))))
		var badge: NumberBadge = NumberBadge.new()
		badge.number = index + 1
		badge.badge_color = BADGE_COLORS[index]
		badge.custom_minimum_size = Vector2(UIKit.px(28.0), UIKit.px(28.0))
		badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		cell.add_child(badge)
		var text: Label = UIKit.body_medium_label(INSTRUCTIONS[index], 17, true, true)
		text.name = "InstructionText_%d" % (index + 1)
		text.custom_minimum_size = Vector2(UIKit.px(100.0), 0.0)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.size_flags_vertical = Control.SIZE_EXPAND_FILL
		text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		text.add_theme_color_override("font_color", INK)
		text.add_theme_constant_override("outline_size", 0)
		text.add_theme_constant_override("line_spacing", int(round(UIKit.px(2.0))))
		cell.add_child(text)
		row.add_child(cell)
	return panel


# -----------------------------------------------------------------------------
# Progress and sentence helpers
# -----------------------------------------------------------------------------

func _progress_text() -> String:
	return "Words explored: %d/%d" % [explored_words.size(), TARGET_WORDS.size()]


func _status_text() -> String:
	if sentence_completed:
		return COMPLETION_TEXT
	if sentence_stage:
		if sentence_targets_found.is_empty():
			return SENTENCE_TRANSITION
		return SENTENCE_PROMPT
	if selected_word.is_empty():
		return ""
	if last_play_ok:
		return "You picked '%s'. Listen and say it aloud!" % selected_word
	return "No recording for '%s' is available right now. Read it with your teacher." % selected_word


func _mark_word_explored(word: String) -> void:
	var key: String = word.strip_edges().to_lower()
	if not TARGET_WORDS.has(key):
		return
	if explored_words.has(key):
		return
	explored_words.append(key)
	_refresh_progress_ui()
	if explored_words.size() >= TARGET_WORDS.size() and not sentence_stage:
		_enter_sentence_stage()


func _refresh_progress_ui() -> void:
	if _progress_label != null and is_instance_valid(_progress_label):
		_progress_label.text = _progress_text()


func _refresh_status_ui() -> void:
	if _status_label != null and is_instance_valid(_status_label):
		_status_label.text = _status_text()


func _enter_sentence_stage() -> void:
	sentence_stage = true
	sentence_targets_found.clear()
	sentence_completed = false
	activity_completed = false
	if _cards_row != null and is_instance_valid(_cards_row):
		_cards_row.visible = false
	if _sentence_panel != null and is_instance_valid(_sentence_panel):
		_sentence_panel.visible = true
	_refresh_sentence_ui()
	_refresh_progress_ui()
	if _status_label != null and is_instance_valid(_status_label):
		_status_label.text = SENTENCE_TRANSITION
	if _sentence_status_label != null and is_instance_valid(_sentence_status_label):
		_sentence_status_label.text = SENTENCE_PROMPT


func _sentence_token_word(token: String) -> String:
	var out: String = ""
	for ch: String in token.to_lower().split():
		pass
	# Simple punctuation trim.
	var cleaned: String = token.strip_edges().to_lower()
	for punct: String in [".", ",", "!", "?", "\"", "'", ":", ";"]:
		cleaned = cleaned.replace(punct, "")
	return cleaned


func _is_sentence_target(token: String) -> bool:
	var word: String = _sentence_token_word(token)
	return SENTENCE_TARGETS.has(word)


func _build_sentence_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "SentencePanel"
	panel.visible = false
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.custom_minimum_size = Vector2(0.0, UIKit.px(176.0))
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.97, 0.88, 0.96), int(round(UIKit.px(20.0))))
	box.set_border_width_all(maxi(2, int(round(UIKit.px(4.0)))))
	box.border_color = Color(0.86, 0.62, 0.26)
	box.content_margin_left = UIKit.px(18.0)
	box.content_margin_right = UIKit.px(18.0)
	box.content_margin_top = UIKit.px(12.0)
	box.content_margin_bottom = UIKit.px(12.0)
	panel.add_theme_stylebox_override("panel", box)

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "SentenceColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	panel.add_child(column)

	var heading: Label = UIKit.display_label("Find the Words in a Sentence", 24, INK)
	heading.name = "SentenceHeading"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_color_override("font_outline_color", Color(1.0, 1.0, 1.0, 0.4))
	heading.add_theme_constant_override("outline_size", maxi(1, int(round(UIKit.px(2.0)))))
	column.add_child(heading)

	var sentence_row: HFlowContainer = HFlowContainer.new()
	sentence_row.name = "SentenceRow"
	sentence_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sentence_row.alignment = FlowContainer.ALIGNMENT_CENTER
	sentence_row.add_theme_constant_override("h_separation", int(round(UIKit.px(8.0))))
	sentence_row.add_theme_constant_override("v_separation", int(round(UIKit.px(8.0))))
	column.add_child(sentence_row)

	_sentence_word_buttons.clear()
	for raw: String in SENTENCE_TEXT.split(" "):
		var token: String = raw.strip_edges()
		if token.is_empty():
			continue
		var btn: Button = Button.new()
		btn.name = "SentenceWord_%s_%d" % [_sentence_token_word(token), _sentence_word_buttons.size()]
		btn.text = token
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.custom_minimum_size = Vector2(UIKit.px(92.0), UIKit.px(72.0))
		btn.add_theme_font_override("font", UIKit.font_display_face())
		btn.add_theme_font_size_override("font_size", UIKit.sfont(28))
		_style_sentence_button(btn, "idle")
		btn.pressed.connect(_on_sentence_word_pressed.bind(token, btn))
		sentence_row.add_child(btn)
		_sentence_word_buttons.append(btn)

	var feedback: Label = UIKit.body_medium_label(SENTENCE_PROMPT, 17, true, true)
	feedback.name = "SentenceFeedback"
	feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	feedback.add_theme_color_override("font_color", Color(0.28, 0.16, 0.06))
	feedback.add_theme_constant_override("outline_size", 0)
	column.add_child(feedback)
	_sentence_status_label = feedback

	var action_row: HBoxContainer = HBoxContainer.new()
	action_row.name = "SentenceActions"
	action_row.alignment = BoxContainer.ALIGNMENT_CENTER
	action_row.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))
	column.add_child(action_row)

	var continue_btn: Button = _pill_button("CONTINUE", true, Vector2(180.0, 64.0))
	continue_btn.name = "SentenceContinue"
	continue_btn.visible = false
	continue_btn.pressed.connect(_on_sentence_continue_pressed)
	action_row.add_child(continue_btn)
	_sentence_continue_button = continue_btn

	return panel


func _style_sentence_button(btn: Button, state: String) -> void:
	var fill: Color = Color(1.0, 1.0, 1.0)
	var border: Color = Color(0.45, 0.30, 0.16)
	var text_color: Color = INK
	match state:
		"found":
			fill = Color(0.72, 0.93, 0.68)
			border = Color(0.22, 0.56, 0.26)
		"correct":
			fill = Color(0.62, 0.90, 0.58)
			border = Color(0.18, 0.52, 0.22)
		"wrong":
			fill = Color(1.0, 0.84, 0.74)
			border = Color(0.78, 0.34, 0.22)
		"disabled":
			fill = Color(0.94, 0.93, 0.90)
			border = Color(0.62, 0.56, 0.50)
			text_color = Color(0.30, 0.24, 0.20)
	var box: StyleBoxFlat = _flat_box(fill, int(round(UIKit.px(14.0))))
	box.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	box.border_color = border
	box.content_margin_left = UIKit.px(12.0)
	box.content_margin_right = UIKit.px(12.0)
	box.content_margin_top = UIKit.px(8.0)
	box.content_margin_bottom = UIKit.px(8.0)
	for style_name: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var s: StyleBoxFlat = box.duplicate() as StyleBoxFlat
		if style_name == "hover" and state == "idle":
			s.bg_color = fill.lightened(0.04)
		elif style_name in ["pressed", "hover_pressed"] and state == "idle":
			s.bg_color = fill.darkened(0.05)
		btn.add_theme_stylebox_override(style_name, s)
	for color_name: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		btn.add_theme_color_override(color_name, text_color)


func _refresh_sentence_ui() -> void:
	if _sentence_panel == null or not is_instance_valid(_sentence_panel):
		return
	_sentence_panel.visible = sentence_stage
	if _cards_row != null and is_instance_valid(_cards_row):
		_cards_row.visible = not sentence_stage
	if not sentence_stage:
		return
	for i: int in _sentence_word_buttons.size():
		var btn: Button = _sentence_word_buttons[i]
		if btn == null or not is_instance_valid(btn):
			continue
		var token: String = btn.text
		var word: String = _sentence_token_word(token)
		if SENTENCE_TARGETS.has(word) and sentence_targets_found.has(word):
			_style_sentence_button(btn, "found")
			btn.disabled = true
			btn.mouse_default_cursor_shape = Control.CURSOR_ARROW
		elif sentence_completed:
			_style_sentence_button(btn, "disabled")
			btn.disabled = true
			btn.mouse_default_cursor_shape = Control.CURSOR_ARROW
		else:
			_style_sentence_button(btn, "idle")
			btn.disabled = false
			btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if _sentence_status_label != null and is_instance_valid(_sentence_status_label):
		if sentence_completed:
			_sentence_status_label.text = SENTENCE_DONE_TEXT
		elif sentence_targets_found.is_empty():
			_sentence_status_label.text = SENTENCE_PROMPT
	if _sentence_continue_button != null and is_instance_valid(_sentence_continue_button):
		_sentence_continue_button.visible = sentence_completed
		_sentence_continue_button.text = "BACK TO HUB" if activity_completed else "CONTINUE"
	_refresh_progress_ui()
	_refresh_status_ui()


func _on_sentence_word_pressed(token: String, btn: Button) -> void:
	if not sentence_stage or sentence_completed:
		return
	var word: String = _sentence_token_word(token)
	if SENTENCE_TARGETS.has(word):
		if sentence_targets_found.has(word):
			return
		sentence_targets_found.append(word)
		Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
		_style_sentence_button(btn, "found")
		btn.disabled = true
		btn.mouse_default_cursor_shape = Control.CURSOR_ARROW
		var remaining: int = SENTENCE_TARGETS.size() - sentence_targets_found.size()
		if _sentence_status_label != null and is_instance_valid(_sentence_status_label):
			if remaining > 0:
				_sentence_status_label.text = "Great job! You found '%s'. %d word%s left to find." % [word, remaining, "" if remaining == 1 else "s"]
			else:
				_sentence_status_label.text = SENTENCE_DONE_TEXT
		if remaining <= 0:
			_complete_sentence_stage()
	else:
		Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
		_style_sentence_button(btn, "wrong")
		if _sentence_status_label != null and is_instance_valid(_sentence_status_label):
			_sentence_status_label.text = "Try again. Look for one of the words: the, a, to, is, it."
		# Restore idle style after a short moment? Keep simple: leave as wrong until next press? 
		# Better restore on next interaction; for now just visually mark wrong temporarily by repainting others.
		await get_tree().create_timer(0.7).timeout
		if is_instance_valid(btn) and not sentence_completed:
			var w2: String = _sentence_token_word(btn.text)
			if not (SENTENCE_TARGETS.has(w2) and sentence_targets_found.has(w2)):
				_style_sentence_button(btn, "idle")


func _complete_sentence_stage() -> void:
	if sentence_completed:
		return
	sentence_completed = true
	activity_completed = true
	Session1Audio.play_sfx(Session1Audio.KEY_COMPLETE)
	_save_step1_completion()
	_refresh_sentence_ui()
	_refresh_status_ui()


func _save_step1_completion() -> void:
	# Use the existing legitimate progression mechanism: GameState.home_word_corner["step1"].
	var d: Dictionary = GameState.home_word_corner.duplicate(true)
	var step1: Dictionary = {}
	var existing: Variant = d.get("step1", {})
	if typeof(existing) == TYPE_DICTIONARY:
		step1 = (existing as Dictionary).duplicate(true)
	var explored: Array = []
	for w: Variant in explored_words:
		var word: String = str(w).strip_edges().to_lower()
		if TARGET_WORDS.has(word) and not explored.has(word):
			explored.append(word)
	for w2: String in TARGET_WORDS:
		if not explored.has(w2):
			explored.append(w2)
	step1["explored"] = explored
	step1["completed"] = true
	d["step1"] = step1
	GameState.home_word_corner = d
	GameState.save_progress()


func _on_sentence_continue_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	Session1Audio.stop_voice()
	if suppress_navigation:
		return
	GameState.active_session_id = ""
	HomeWordCorner.entry_view = "hub"
	SceneRouter.goto_scene_faded(HUB_SCENE)


# -----------------------------------------------------------------------------
# Interaction
# -----------------------------------------------------------------------------

func _on_card_input(event: InputEvent, word: String, card: PanelContainer) -> void:
	if event is InputEventMouseButton:
		var mouse: InputEventMouseButton = event as InputEventMouseButton
		if mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
			_activate_word(word, card)


func _on_card_hover(card: PanelContainer, hovering: bool) -> void:
	if not is_instance_valid(card):
		return
	card.set_meta("hovered", hovering)
	_paint_card(card)


func _on_speaker_pressed(word: String) -> void:
	_activate_word(word, _cards.get(word, null) as PanelContainer)


## Selects a card and requests its pronunciation. Nothing here is scored: a second tap
## is simply another replay, which is exactly what an introduction activity needs.
func _activate_word(word: String, card: PanelContainer) -> void:
	if not TARGET_WORDS.has(word):
		return
	if sentence_stage:
		# Sentence stage replaces card exploration, but keep audio replay honest if triggered.
		last_spoken_word = word
		last_play_ok = Session1Audio.play_word(word)
		return
	selected_word = word
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	_repaint_cards()
	last_spoken_word = word
	var played: bool = Session1Audio.play_word(word)
	last_play_ok = played
	if _status_label != null and is_instance_valid(_status_label):
		if played:
			_status_label.text = "You picked '%s'. Listen and say it aloud!" % word
		else:
			_status_label.text = "No recording for '%s' is available right now. Read it with your teacher." % word
	_mark_word_explored(word)


func _repaint_cards() -> void:
	for word: String in _cards:
		var card: PanelContainer = _cards[word] as PanelContainer
		if card != null and is_instance_valid(card):
			_paint_card(card)


func _paint_card(card: PanelContainer) -> void:
	if card == null or not is_instance_valid(card):
		return
	var fill: Color = card.get_meta("fill") as Color
	var border: Color = card.get_meta("border") as Color
	var is_selected: bool = selected_word != "" and card.name == "Card_%s" % selected_word
	var is_hover: bool = bool(card.get_meta("hovered", false))
	if is_selected:
		fill = fill.lightened(0.14)
		border = Color(0.95, 0.62, 0.10)
	elif is_hover:
		fill = fill.lightened(0.07)
	var box: StyleBoxFlat = _flat_box(fill, int(round(UIKit.px(18.0))))
	var width: int = 5 if is_selected else 3
	box.set_border_width_all(maxi(width, int(round(UIKit.px(float(width))))))
	box.border_color = border
	box.content_margin_left = 0.0
	box.content_margin_right = 0.0
	box.content_margin_top = 0.0
	box.content_margin_bottom = 0.0
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.28 if is_selected else 0.16)
	box.shadow_size = int(round(UIKit.px(7.0 if is_selected else 5.0)))
	box.shadow_offset = Vector2(0.0, UIKit.px(4.0))
	card.add_theme_stylebox_override("panel", box)


func _on_home_pressed() -> void:
	home_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	Session1Audio.stop_voice()
	if suppress_navigation:
		return
	GameState.active_session_id = ""
	HomeWordCorner.entry_view = "hub"
	SceneRouter.goto_scene_faded(HUB_SCENE)


# -----------------------------------------------------------------------------
# Shared style helpers
# -----------------------------------------------------------------------------

func _flat_box(fill: Color, radius: int) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(radius)
	box.anti_aliasing = true
	return box


## Cream/green navigation pill. The carved outline stays, but every size is scaled so
## the target clears the project's 88x88 floor at the design resolution.
func _pill_button(text: String, primary: bool, min_size: Vector2) -> Button:
	var node: Button = Button.new()
	node.text = text
	node.focus_mode = Control.FOCUS_NONE
	node.clip_text = false
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.custom_minimum_size = Vector2(
		maxf(UIKit.px(min_size.x), UIKit.px(UIKit.MIN_TOUCH.x)),
		maxf(UIKit.px(min_size.y), UIKit.px(UIKit.MIN_TOUCH.y)))
	node.add_theme_font_override("font", UIKit.font_display_face())
	node.add_theme_font_size_override("font_size", UIKit.sfont(18))
	node.add_theme_color_override("font_color", CREAM if primary else INK)
	node.add_theme_color_override("font_hover_color", CREAM if primary else INK)
	node.add_theme_color_override("font_pressed_color", CREAM if primary else INK)
	node.add_theme_color_override("font_focus_color", CREAM if primary else INK)
	var fill: Color = LEAF if primary else CREAM
	var edge: Color = LEAF_DEEP if primary else WOOD_DARK
	var radius: int = int(round(UIKit.px(22.0)))
	var normal: StyleBoxFlat = _flat_box(fill, radius)
	normal.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	normal.border_color = edge
	normal.content_margin_left = UIKit.px(14.0)
	normal.content_margin_right = UIKit.px(14.0)
	normal.content_margin_top = UIKit.px(4.0)
	normal.content_margin_bottom = UIKit.px(4.0)
	node.add_theme_stylebox_override("normal", normal)
	var hover: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	hover.bg_color = fill.lightened(0.10)
	node.add_theme_stylebox_override("hover", hover)
	var pressed: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	pressed.bg_color = fill.darkened(0.10)
	node.add_theme_stylebox_override("pressed", pressed)
	node.add_theme_stylebox_override("hover_pressed", pressed.duplicate())
	node.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return node


# =============================================================================
# Illustrated home interior. Flat shapes only: no shaders, no Vulkan features.
# =============================================================================

class RoomBackdrop extends Control:
	const WALL_TOP: Color = Color(1.0, 0.94, 0.82)
	const WALL_LOW: Color = Color(0.99, 0.86, 0.68)
	const FLOOR: Color = Color(0.83, 0.62, 0.40)
	const FLOOR_DARK: Color = Color(0.69, 0.48, 0.29)
	const INK: Color = Color(0.28, 0.16, 0.08)
	const SKY: Color = Color(0.58, 0.83, 0.96)
	const HILL: Color = Color(0.42, 0.68, 0.38)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 1.0 or h <= 1.0:
			return
		var horizon: float = h * 0.76
		var bands: int = 22
		for index: int in bands:
			var t: float = float(index) / float(bands - 1)
			draw_rect(Rect2(0.0, horizon * float(index) / float(bands), w, horizon / float(bands) + 1.0),
				WALL_TOP.lerp(WALL_LOW, t), true)

		# Wainscoting and the wooden floor, with perspective planks.
		draw_rect(Rect2(0.0, horizon - h * 0.055, w, h * 0.055), Color(0.86, 0.78, 0.56), true)
		draw_rect(Rect2(0.0, horizon - h * 0.055, w, maxf(2.0, UIKit.px(4.0))), INK, true)
		draw_rect(Rect2(0.0, horizon, w, h - horizon), FLOOR, true)
		for index: int in 9:
			var x: float = float(index) * w / 8.0
			draw_line(Vector2(w * 0.5 + (x - w * 0.5) * 0.55, horizon),
				Vector2(x, h), FLOOR_DARK, maxf(1.0, UIKit.px(2.0)), true)
		for index: int in 4:
			var y: float = horizon + (h - horizon) * float(index + 1) / 5.0
			draw_line(Vector2(0.0, y), Vector2(w, y), Color(0.74, 0.53, 0.33, 0.55), maxf(1.0, UIKit.px(2.0)), true)

		# Window with sky, hills, clouds, frame and curtains.
		_window(w * 0.045, h * 0.12, w * 0.20, h * 0.29)
		# A framed picture and a round clock make the room feel lived in.
		draw_rect(Rect2(w * 0.30, h * 0.14, w * 0.09, h * 0.13), Color(0.94, 0.77, 0.48), true)
		draw_rect(Rect2(w * 0.30, h * 0.14, w * 0.09, h * 0.13), INK, false, maxf(2.0, UIKit.px(4.0)))
		draw_circle(Vector2(w * 0.345, h * 0.205), h * 0.035, Color(0.53, 0.76, 0.63))
		draw_circle(Vector2(w * 0.325, h * 0.22), h * 0.018, Color(0.98, 0.84, 0.45))
		draw_circle(Vector2(w * 0.555, h * 0.14), h * 0.042, Color(1.0, 0.98, 0.90))
		draw_circle(Vector2(w * 0.555, h * 0.14), h * 0.042, INK, false, maxf(2.0, UIKit.px(3.0)))
		draw_line(Vector2(w * 0.555, h * 0.14), Vector2(w * 0.555, h * 0.11), INK, maxf(2.0, UIKit.px(3.0)), true)
		draw_line(Vector2(w * 0.555, h * 0.14), Vector2(w * 0.578, h * 0.152), INK, maxf(2.0, UIKit.px(2.0)), true)

		# Door on the right, with two raised panels and a brass knob.
		_door(w * 0.86, h * 0.10, w * 0.10, h * 0.66)
		# Sofa, low table and the blue school bag with its gold star.
		_sofa(w * 0.02, horizon - h * 0.25, w * 0.20, h * 0.25)
		_table(w * 0.28, horizon - h * 0.16, w * 0.15, h * 0.16)
		# The bag sits above the card row, between the window and the framed picture, so
		# its blue body and gold star stay visible instead of being hidden by the cards.
		_school_bag(w * 0.25, h * 0.28, w * 0.062, h * 0.13)

		# A soft rug anchors the middle of the room.
		_ellipse(Rect2(w * 0.36, h * 0.80, w * 0.42, h * 0.13), Color(0.94, 0.65, 0.45, 0.55))
		_ellipse(Rect2(w * 0.39, h * 0.815, w * 0.36, h * 0.09), Color(1.0, 0.86, 0.62, 0.65))
		# Bunting across the top of the room.
		_bunting(w, h)

	## Flat filled ellipse; built from a polygon because this engine build's draw_ellipse()
	## takes a centre/radius argument list rather than a Rect2.
	func _ellipse(rect: Rect2, colour: Color) -> void:
		var points: PackedVector2Array = PackedVector2Array()
		var centre: Vector2 = rect.get_center()
		for index: int in 24:
			var angle: float = TAU * float(index) / 24.0
			points.append(centre + Vector2(
				cos(angle) * rect.size.x * 0.5, sin(angle) * rect.size.y * 0.5))
		draw_colored_polygon(points, colour)

	func _window(x: float, y: float, width: float, height: float) -> void:
		draw_rect(Rect2(x - UIKit.px(7.0), y - UIKit.px(7.0), width + UIKit.px(14.0), height + UIKit.px(14.0)),
			Color(0.96, 0.88, 0.70), true)
		draw_rect(Rect2(x, y, width, height), SKY, true)
		draw_circle(Vector2(x + width * 0.76, y + height * 0.22), height * 0.10, Color(1.0, 0.95, 0.68))
		_cloud(x + width * 0.28, y + height * 0.24, width * 0.10)
		draw_colored_polygon(PackedVector2Array([
			Vector2(x, y + height * 0.72), Vector2(x + width * 0.28, y + height * 0.52),
			Vector2(x + width * 0.58, y + height * 0.72),
			Vector2(x + width, y + height * 0.58), Vector2(x + width, y + height),
			Vector2(x, y + height)]), HILL)
		draw_rect(Rect2(x, y + height * 0.86, width, height * 0.14), Color(0.53, 0.76, 0.40), true)
		draw_line(Vector2(x + width * 0.5, y), Vector2(x + width * 0.5, y + height),
			Color(0.96, 0.88, 0.70), maxf(3.0, UIKit.px(7.0)), true)
		draw_line(Vector2(x, y + height * 0.52), Vector2(x + width, y + height * 0.52),
			Color(0.96, 0.88, 0.70), maxf(3.0, UIKit.px(7.0)), true)
		draw_rect(Rect2(x, y, width, height), INK, false, maxf(2.0, UIKit.px(4.0)))
		draw_rect(Rect2(x - UIKit.px(12.0), y - UIKit.px(9.0), UIKit.px(17.0), height + UIKit.px(18.0)),
			Color(0.86, 0.40, 0.38), true)
		draw_rect(Rect2(x + width - UIKit.px(5.0), y - UIKit.px(9.0), UIKit.px(17.0), height + UIKit.px(18.0)),
			Color(0.86, 0.40, 0.38), true)

	func _cloud(cx: float, cy: float, radius: float) -> void:
		var white: Color = Color(1.0, 1.0, 1.0, 0.88)
		draw_circle(Vector2(cx, cy), radius, white)
		draw_circle(Vector2(cx + radius * 0.9, cy + radius * 0.22), radius * 0.7, white)
		draw_circle(Vector2(cx - radius * 0.85, cy + radius * 0.25), radius * 0.62, white)

	func _door(x: float, y: float, width: float, height: float) -> void:
		draw_rect(Rect2(x, y, width, height), Color(0.55, 0.34, 0.19), true)
		draw_rect(Rect2(x + UIKit.px(5.0), y + UIKit.px(4.0), width - UIKit.px(10.0), height - UIKit.px(4.0)),
			Color(0.78, 0.51, 0.28), true)
		for inset: float in [0.18, 0.56]:
			var panel: Rect2 = Rect2(x + width * 0.18, y + height * inset, width * 0.64, height * 0.30)
			draw_rect(panel, Color(0.86, 0.61, 0.35), true)
			draw_rect(panel, INK, false, maxf(2.0, UIKit.px(3.0)))
		draw_circle(Vector2(x + width * 0.82, y + height * 0.50), maxf(4.0, UIKit.px(7.0)), Color(1.0, 0.85, 0.38))
		draw_rect(Rect2(x, y, width, height), INK, false, maxf(2.0, UIKit.px(5.0)))

	func _sofa(x: float, y: float, width: float, height: float) -> void:
		_ellipse(Rect2(x, y + height * 0.82, width * 1.04, height * 0.20), Color(0.10, 0.06, 0.02, 0.20))
		draw_rect(Rect2(x, y + height * 0.30, width, height * 0.66), Color(0.36, 0.59, 0.63), true)
		draw_rect(Rect2(x, y + height * 0.30, width, height * 0.66), INK, false, maxf(2.0, UIKit.px(4.0)))
		draw_rect(Rect2(x - width * 0.10, y + height * 0.16, width * 0.20, height * 0.80), Color(0.29, 0.51, 0.56), true)
		draw_rect(Rect2(x + width * 0.90, y + height * 0.16, width * 0.20, height * 0.80), Color(0.29, 0.51, 0.56), true)
		draw_rect(Rect2(x + width * 0.06, y + height * 0.38, width * 0.40, height * 0.26), Color(0.98, 0.78, 0.54), true)
		draw_rect(Rect2(x + width * 0.52, y + height * 0.38, width * 0.38, height * 0.26), Color(0.98, 0.88, 0.60), true)

	func _table(x: float, y: float, width: float, height: float) -> void:
		draw_rect(Rect2(x + width * 0.08, y + height * 0.24, width * 0.84, height * 0.12), Color(0.72, 0.47, 0.26), true)
		draw_rect(Rect2(x + width * 0.14, y + height * 0.36, width * 0.10, height * 0.64), Color(0.59, 0.38, 0.21), true)
		draw_rect(Rect2(x + width * 0.76, y + height * 0.36, width * 0.10, height * 0.64), Color(0.59, 0.38, 0.21), true)
		# A little potted plant and two stacked books.
		draw_rect(Rect2(x + width * 0.18, y + height * 0.08, width * 0.18, height * 0.16), Color(0.88, 0.46, 0.34), true)
		draw_circle(Vector2(x + width * 0.27, y + height * 0.02), height * 0.13, Color(0.32, 0.62, 0.30))
		draw_rect(Rect2(x + width * 0.50, y + height * 0.14, width * 0.34, height * 0.10), Color(0.30, 0.58, 0.74), true)
		draw_rect(Rect2(x + width * 0.52, y + height * 0.05, width * 0.30, height * 0.09), Color(0.94, 0.62, 0.36), true)

	func _school_bag(x: float, y: float, width: float, height: float) -> void:
		# Blue school bag with a yellow star, sitting beside the table.
		_ellipse(Rect2(x - width * 0.06, y + height * 0.88, width * 1.12, height * 0.16), Color(0.10, 0.06, 0.02, 0.22))
		draw_colored_polygon(PackedVector2Array([
			Vector2(x + width * 0.18, y + height * 0.20),
			Vector2(x + width * 0.82, y + height * 0.20),
			Vector2(x + width * 0.98, y + height), Vector2(x, y + height)]), Color(0.20, 0.43, 0.80))
		var bag_outline: PackedVector2Array = PackedVector2Array([
			Vector2(x + width * 0.18, y + height * 0.20),
			Vector2(x + width * 0.82, y + height * 0.20),
			Vector2(x + width * 0.98, y + height), Vector2(x, y + height),
			Vector2(x + width * 0.18, y + height * 0.20)])
		draw_polyline(bag_outline, INK, maxf(2.0, UIKit.px(3.0)), true)
		draw_arc(Vector2(x + width * 0.5, y + height * 0.24), width * 0.32, PI, TAU, 16,
			Color(0.14, 0.32, 0.64), maxf(3.0, UIKit.px(6.0)), true)
		draw_rect(Rect2(x + width * 0.14, y + height * 0.52, width * 0.72, height * 0.24), Color(0.15, 0.36, 0.70), true)
		_star(Vector2(x + width * 0.5, y + height * 0.62), width * 0.16)

	func _star(centre: Vector2, radius: float) -> void:
		var points: PackedVector2Array = PackedVector2Array()
		for index: int in 10:
			var angle: float = -PI * 0.5 + float(index) * PI / 5.0
			var r: float = radius if index % 2 == 0 else radius * 0.46
			points.append(centre + Vector2(cos(angle), sin(angle)) * r)
		draw_colored_polygon(points, Color(1.0, 0.86, 0.30))

	func _bunting(w: float, h: float) -> void:
		var colours: Array[Color] = [
			Color(0.94, 0.44, 0.38), Color(1.0, 0.75, 0.31), Color(0.43, 0.68, 0.40),
			Color(0.32, 0.62, 0.82), Color(0.81, 0.51, 0.76)]
		for index: int in 10:
			var cx: float = w * (0.07 + float(index) * 0.096)
			var cy: float = h * 0.045 + sin(float(index) * 0.9) * h * 0.012
			var r: float = maxf(5.0, h * 0.018)
			draw_colored_polygon(PackedVector2Array([
				Vector2(cx - r, cy), Vector2(cx + r, cy), Vector2(cx, cy + r * 1.6)]),
				colours[index % colours.size()])


## The five picture clues, drawn large and flat so even a small Android screen reads them.
class ClueIcon extends Control:
	var kind: String = "the"

	func setup(value: String) -> void:
		kind = value.to_lower()
		queue_redraw()

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		if r.size.x <= 1.0 or r.size.y <= 1.0:
			return
		var line: float = maxf(2.0, UIKit.px(3.0))
		var ink: Color = Color(0.26, 0.16, 0.09)
		match kind:
			"the":
				# An open book: two tall pages hinged at the spine, not two small triangles.
				var cx: float = r.get_center().x
				var left: PackedVector2Array = PackedVector2Array([
					Vector2(cx, r.position.y + r.size.y * 0.18),
					Vector2(r.position.x + r.size.x * 0.06, r.position.y + r.size.y * 0.10),
					Vector2(r.position.x + r.size.x * 0.10, r.position.y + r.size.y * 0.88),
					Vector2(cx, r.position.y + r.size.y * 0.80)])
				var right: PackedVector2Array = PackedVector2Array([
					Vector2(cx, r.position.y + r.size.y * 0.18),
					Vector2(r.end.x - r.size.x * 0.06, r.position.y + r.size.y * 0.10),
					Vector2(r.end.x - r.size.x * 0.10, r.position.y + r.size.y * 0.88),
					Vector2(cx, r.position.y + r.size.y * 0.80)])
				draw_colored_polygon(left, Color(1.0, 0.97, 0.87))
				draw_colored_polygon(right, Color(1.0, 0.99, 0.93))
				var left_edge: PackedVector2Array = left.duplicate()
				left_edge.append(left[0])
				var right_edge: PackedVector2Array = right.duplicate()
				right_edge.append(right[0])
				draw_polyline(left_edge, ink, line, true)
				draw_polyline(right_edge, ink, line, true)
				for index: int in 2:
					var y: float = r.position.y + r.size.y * (0.42 + float(index) * 0.16)
					draw_line(Vector2(r.position.x + r.size.x * 0.19, y),
						Vector2(r.get_center().x - r.size.x * 0.05, y), Color(0.57, 0.44, 0.30), line * 0.7, true)
					draw_line(Vector2(r.get_center().x + r.size.x * 0.05, y),
						Vector2(r.end.x - r.size.x * 0.19, y), Color(0.57, 0.44, 0.30), line * 0.7, true)
			"a":
				# A red apple with a leaf and a shine.
				var centre: Vector2 = r.get_center() + Vector2(0.0, r.size.y * 0.06)
				draw_circle(centre + Vector2(-r.size.x * 0.13, 0.0), r.size.y * 0.28, Color(0.86, 0.20, 0.20))
				draw_circle(centre + Vector2(r.size.x * 0.13, 0.0), r.size.y * 0.28, Color(0.94, 0.27, 0.24))
				draw_line(centre, centre + Vector2(0.0, -r.size.y * 0.37), Color(0.45, 0.30, 0.15), line * 1.6, true)
				draw_colored_polygon(PackedVector2Array([
					centre + Vector2(r.size.x * 0.02, -r.size.y * 0.30),
					centre + Vector2(r.size.x * 0.34, -r.size.y * 0.42),
					centre + Vector2(r.size.x * 0.20, -r.size.y * 0.16)]), Color(0.34, 0.66, 0.29))
				draw_circle(centre + Vector2(-r.size.x * 0.16, -r.size.y * 0.08), r.size.y * 0.055,
					Color(1.0, 1.0, 1.0, 0.70))
			"to":
				# A right-pointing arrow.
				var y: float = r.get_center().y
				draw_rect(Rect2(r.position.x + r.size.x * 0.08, y - r.size.y * 0.16,
					r.size.x * 0.50, r.size.y * 0.32), Color(0.22, 0.56, 0.78), true)
				draw_colored_polygon(PackedVector2Array([
					Vector2(r.position.x + r.size.x * 0.50, y - r.size.y * 0.40),
					Vector2(r.end.x - r.size.x * 0.06, y),
					Vector2(r.position.x + r.size.x * 0.50, y + r.size.y * 0.40)]),
					Color(0.16, 0.43, 0.72))
				draw_rect(Rect2(r.position.x + r.size.x * 0.08, y - r.size.y * 0.16,
					r.size.x * 0.50, r.size.y * 0.32), ink, false, line * 0.6)
			"is":
				_star(r.get_center(), minf(r.size.x, r.size.y) * 0.42, Color(1.0, 0.79, 0.16), ink, line)
			"it":
				# A cute cat: ears, round face, eyes, nose and whiskers.
				var head: Vector2 = r.get_center() + Vector2(0.0, r.size.y * 0.05)
				var rad: float = minf(r.size.x, r.size.y) * 0.32
				draw_colored_polygon(PackedVector2Array([
					head + Vector2(-rad * 0.85, -rad * 0.55), head + Vector2(-rad * 0.55, -rad * 1.45),
					head + Vector2(-rad * 0.10, -rad * 0.72)]), Color(0.92, 0.63, 0.38))
				draw_colored_polygon(PackedVector2Array([
					head + Vector2(rad * 0.10, -rad * 0.72), head + Vector2(rad * 0.55, -rad * 1.45),
					head + Vector2(rad * 0.85, -rad * 0.55)]), Color(0.92, 0.63, 0.38))
				draw_circle(head, rad, Color(0.96, 0.70, 0.44))
				draw_circle(head, rad, ink, false, line * 0.7)
				draw_circle(head + Vector2(-rad * 0.38, -rad * 0.10), rad * 0.10, ink)
				draw_circle(head + Vector2(rad * 0.38, -rad * 0.10), rad * 0.10, ink)
				draw_colored_polygon(PackedVector2Array([
					head + Vector2(-rad * 0.12, rad * 0.22), head + Vector2(rad * 0.12, rad * 0.22),
					head + Vector2(0.0, rad * 0.36)]), Color(0.86, 0.38, 0.43))
				for side: float in [-1.0, 1.0]:
					for offset: float in [-0.10, 0.10]:
						draw_line(head + Vector2(side * rad * 0.35, rad * 0.26 + offset * rad),
							head + Vector2(side * rad * 1.25, rad * 0.18 + offset * rad * 1.6),
							ink, line * 0.5, true)
			_:
				draw_circle(r.get_center(), minf(r.size.x, r.size.y) * 0.25, Color(0.90, 0.87, 0.80))

	func _star(centre: Vector2, radius: float, fill: Color, edge: Color, line: float) -> void:
		var points: PackedVector2Array = PackedVector2Array()
		for index: int in 10:
			var angle: float = -PI * 0.5 + float(index) * PI / 5.0
			var r: float = radius if index % 2 == 0 else radius * 0.45
			points.append(centre + Vector2(cos(angle), sin(angle)) * r)
		draw_colored_polygon(points, fill)
		points.append(points[0])
		draw_polyline(points, edge, line * 0.7, true)


## Blue replay button drawn on top of a transparent Button, so the speaker is clearly
## blue and does not depend on an external font or emoji glyph.
class SpeakerGlyph extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		if r.size.x <= 1.0 or r.size.y <= 1.0:
			return
		var radius: float = minf(r.size.x, r.size.y) * 0.46
		var centre: Vector2 = r.get_center()
		var ink: Color = Color(0.10, 0.22, 0.40)
		draw_circle(centre, radius, Color(0.12, 0.37, 0.74))
		draw_arc(centre, radius, 0.0, TAU, 32, ink, maxf(2.0, UIKit.px(3.0)), true)
		draw_arc(centre, radius * 0.78, 0.0, TAU, 32, Color(1.0, 1.0, 1.0, 0.16), maxf(2.0, UIKit.px(3.0)), true)
		var s: float = radius * 0.55
		var speaker: PackedVector2Array = PackedVector2Array([
			centre + Vector2(-s * 1.15, -s * 0.42), centre + Vector2(-s * 0.50, -s * 0.42),
			centre + Vector2(s * 0.25, -s), centre + Vector2(s * 0.25, s),
			centre + Vector2(-s * 0.50, s * 0.42), centre + Vector2(-s * 1.15, s * 0.42)])
		speaker.append(speaker[0])
		draw_colored_polygon(speaker, CREAM)
		draw_polyline(speaker, ink, maxf(1.0, UIKit.px(1.5)), true)
		draw_arc(centre + Vector2(s * 0.18, 0.0), s * 0.62, -0.9, 0.9, 12, CREAM,
			maxf(2.0, UIKit.px(4.0)), true)
		draw_arc(centre + Vector2(s * 0.18, 0.0), s * 1.02, -0.8, 0.8, 12, CREAM,
			maxf(2.0, UIKit.px(4.0)), true)


## Speech-bubble tail. A flat triangle with the bubble's own cream fill and gold contour.
class BubbleTail extends Control:
	const BUBBLE_FILL: Color = Color(1.0, 0.98, 0.92)
	const BUBBLE_EDGE: Color = Color(0.92, 0.66, 0.28)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		if r.size.x <= 1.0 or r.size.y <= 1.0:
			return
		var points: PackedVector2Array = PackedVector2Array([
			Vector2(0.0, 0.0), Vector2(r.size.x, 0.0),
			Vector2(r.size.x * 0.18, r.size.y)])
		draw_colored_polygon(points, BUBBLE_FILL)
		points.append(points[0])
		draw_polyline(points, BUBBLE_EDGE, maxf(2.0, UIKit.px(3.0)), true)


## Coloured numbered circle used by the bottom instruction strip.
class NumberBadge extends Control:
	var number: int = 1
	var badge_color: Color = Color(0.94, 0.55, 0.30)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		if r.size.x <= 1.0 or r.size.y <= 1.0:
			return
		var centre: Vector2 = r.get_center()
		var radius: float = minf(r.size.x, r.size.y) * 0.47
		draw_circle(centre, radius, badge_color)
		draw_arc(centre, radius, 0.0, TAU, 24, Color(0.30, 0.16, 0.06), maxf(1.5, UIKit.px(2.0)), true)
		var font: Font = UIKit.font_display_face()
		if font == null:
			return
		var font_size: int = UIKit.sfont(15)
		var text: String = str(number)
		var measured: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
		draw_string(font, centre - Vector2(measured.x * 0.5, -font_size * 0.34), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Color.WHITE)
