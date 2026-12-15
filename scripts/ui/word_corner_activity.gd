class_name WordCornerActivity
extends Control
## Session 1 - HOME / LEARN: Word Corner.
##
## This is the full lesson screen that opens when the learner taps LEARN on the Session 1
## HOME activity-selection grid. It is an introduction, not a quiz: the five high-frequency
## words are shown together, each on its own card with a picture clue and a replayable
## pronunciation button. Tapping a card body hears the word and marks it explored;
## the speaker button only plays the pronunciation (approved D6 split). Nothing is
## scored, timed, matched or advanced automatically.
##
## The backdrop is the ACTUAL production 3D Filipino HOME interior rendered live in a
## dedicated SubViewport (HomeWordCornerPresentation: FilipinoHouse + the production
## Player3D rig for the learner's selected character + blue school backpack), with
## the 2D learning interface above it. The five picture clues are real low-poly 3D
## models (WordClue3D: CC0 book/apple/cat GLBs plus code-built arrow/star prisms;
## see docs/HOME_LEARN_ASSET_MANIFEST.md). The title sign is a modern floating
## cream/teal panel built in code (no wooden board).
##
## Names come from GameState.player_name (the profile the learner created on Character
## Select). No sample name is stored in code. Voice comes from Session1Audio.play_word(),
## the same registry the other Session 1 activities use, and a missing or muted recording
## is reported on screen instead of being faked.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")
const HomePresentation = preload("res://scripts/ui/components/home_word_corner_presentation.gd")
const WordClue3DScript = preload("res://scripts/ui/components/word_clue_3d.gd")

## Return destination: the four-card Session 1 HOME activity-selection grid.
const HUB_SCENE: String = "res://scenes/ui/HomeWordCorner.tscn"

const TARGET_WORDS: Array[String] = ["the", "a", "to", "is", "it"]
const WELCOME_TEXT: String = "Hello, young learner! Tap a word to hear it. Look at the picture and say the word."
const DESTINATION_TEXT: String = "DESTINATION: HOME"
const HOME_TEXT: String = "BACK"
const FALLBACK_NAME: String = "Learner"

## Each card keeps its own colour, so a child can tell them apart without reading.
## Order follows the reference: the=blue, a=yellow, to=green, is=pink, it=purple.
const CARD_COLORS: Array[Color] = [
	Color(0.62, 0.82, 0.98),  # the - blue
	Color(0.99, 0.88, 0.55),  # a   - yellow
	Color(0.70, 0.91, 0.64),  # to  - green
	Color(0.96, 0.74, 0.86),  # is  - pink
	Color(0.82, 0.75, 0.97),  # it  - purple
]
const CARD_BORDERS: Array[Color] = [
	Color(0.20, 0.44, 0.65),
	Color(0.62, 0.45, 0.14),
	Color(0.28, 0.55, 0.26),
	Color(0.62, 0.30, 0.48),
	Color(0.43, 0.36, 0.68),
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
## Modern sign palette (replaces the old wooden board browns).
const TEAL: Color = Color(0.13, 0.55, 0.62)
const TEAL_DARK: Color = Color(0.08, 0.38, 0.45)
const CORAL: Color = Color(0.92, 0.38, 0.45)
const LEAF: Color = Color(0.20, 0.55, 0.28)
const LEAF_DEEP: Color = Color(0.12, 0.36, 0.18)
const BLUE: Color = Color(0.17, 0.46, 0.82)

## Shown once every word has been tapped at least once. Exploration only: no score,
## no stars, and the cards stay on screen so any word can be replayed freely.
const COMPLETION_TEXT: String = "Great job! You explored all five words. Tap any word to hear it again."

## Test hook. The navigation test needs to prove the HOME button was pressed without
## letting SceneRouter replace the scene inside a SubViewport (see UIKit.forced_viewport_size).
static var suppress_navigation: bool = false

var selected_word: String = ""
var home_press_count: int = 0
## Records the LAST pronunciation REQUEST, not proof that sound reached a speaker.
var last_spoken_word: String = ""
var last_play_ok: bool = false
## Exploration record: every target word the learner has tapped at least once.
var explored_words: Array[String] = []
## True once all five words have been tapped at least once (no score attached).
var activity_completed: bool = false

var _root_ui: Control = null
var _presentation: HomeWordCornerPresentation = null
var _cards: Dictionary = {}
var _status_label: Label = null
var _title_label: Label = null
var _progress_label: Label = null
var _main_column: VBoxContainer = null
var _cards_row: Control = null
var _card_tween: Tween = null
## Compact vertical budget for short windows (fonts floor at 20px physical in
## UIKit, so a scaled-down 1280x720 column overflows at 600px and below).
var _compact: bool = false


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	# Live 3D HOME backdrop, built ONCE as the first child behind the 2D page.
	# _rebuild() on resize deliberately spares it (see _clear), so the room and
	# the guide avatar are never rebuilt during UI refreshes. The modern
	# classroom shelf dressing is LEARN-only (Explore/Simulate/Play unchanged).
	_presentation = HomePresentation.new()
	_presentation.name = "HomePresentation"
	_presentation.classroom_dressing = true
	add_child(_presentation)
	_presentation.build()
	_rebuild()
	if not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)


func _exit_tree() -> void:
	Session1Audio.stop_voice()


## Physical-pixel touch floor (Home-only): 88 design px is NOT 88 physical px
## on a small window under expand stretch, so convert via UIKit's helper.
func _touch_floor() -> float:
	var converted: float
	if UIKit.forced_viewport_size.length_squared() > 1.0:
		converted = 88.0 * (_layout_size().y / 720.0)
	else:
		var physical_height: float = float(DisplayServer.window_get_size().y)
		var raw: float = 88.0 * 720.0 / maxf(physical_height, 1.0)
		converted = clampf(raw, 88.0, 144.0) * (_layout_size().y / 720.0)
		if physical_height > 0.0 and physical_height <= 540.0:
			converted = minf(converted, 140.0)
	return maxf(UIKit.px(88.0), converted)


## Small-height mode: real (non-forced) windows at most 540 physical px tall.
func _small_physical() -> bool:
	return UIKit.forced_viewport_size.length_squared() <= 1.0 \
		and DisplayServer.window_get_size().y > 0 \
		and DisplayServer.window_get_size().y <= 540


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
	_compact = size.y < 620.0
	if _presentation != null and is_instance_valid(_presentation) \
			and _presentation.guide_avatar != null \
			and is_instance_valid(_presentation.guide_avatar):
		_presentation.guide_avatar.visible = not (size.y > size.x * 1.05)

	# The backdrop itself is the live 3D HOME (HomePresentation, first child,
	# built once in _ready and spared by _clear). A very light warm wash over
	# it keeps cream panels and dark ink readable without flattening the room.
	var wash: ColorRect = UIKit.rect(Color(1.0, 0.97, 0.90, 0.03))
	wash.name = "RoomWash"
	UIKit.full_rect(wash)
	add_child(wash)

	var page: MarginContainer = MarginContainer.new()
	page.name = "Page"
	UIKit.full_rect(page)
	var side: float = UIKit.safe_inset(size.x, true)
	var vertical: float = UIKit.safe_inset(size.y, false)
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
	if _card_tween != null and _card_tween.is_valid():
		_card_tween.kill()
	_card_tween = null
	for child: Node in get_children():
		if child == _presentation:
			continue
		remove_child(child)
		child.queue_free()
	_cards.clear()
	_status_label = null
	_title_label = null
	_progress_label = null
	_main_column = null
	_cards_row = null


# -----------------------------------------------------------------------------
# Header: destination sign, dynamic title, HOME button
# -----------------------------------------------------------------------------

func _build_top_row() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "TopRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(16.0))))

	var home: Button = _pill_button(HOME_TEXT, false, Vector2(148.0, 68.0))
	if _small_physical():
		home.custom_minimum_size = Vector2(home.custom_minimum_size.x, UIKit.px(88.0))
	home.name = "HomeButton"
	home.pressed.connect(_on_home_pressed)
	row.add_child(home)

	var sign: PanelContainer = PanelContainer.new()
	sign.name = "DestinationSign"
	var teal_box: StyleBoxFlat = _flat_box(TEAL, 16.0)
	teal_box.set_border_width_all(maxi(3, int(round(UIKit.px(5.0)))))
	teal_box.border_color = TEAL_DARK
	teal_box.content_margin_left = UIKit.px(16.0)
	teal_box.content_margin_right = UIKit.px(16.0)
	teal_box.content_margin_top = UIKit.px(5.0)
	teal_box.content_margin_bottom = UIKit.px(6.0)
	teal_box.shadow_color = Color(0.05, 0.20, 0.24, 0.28)
	teal_box.shadow_size = int(round(UIKit.px(5.0)))
	teal_box.shadow_offset = Vector2(0.0, UIKit.px(3.0))
	sign.add_theme_stylebox_override("panel", teal_box)
	var sign_row: HBoxContainer = HBoxContainer.new()
	sign_row.add_theme_constant_override("separation", int(round(UIKit.px(7.0))))
	sign.add_child(sign_row)
	var house: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_ICON_HOME, Vector2(UIKit.px(24.0), UIKit.px(24.0)))
	house.modulate = Color(1.0, 0.92, 0.72)
	sign_row.add_child(house)
	var sign_label: Label = UIKit.display_label(DESTINATION_TEXT, 19, CREAM)
	sign_label.name = "DestinationLabel"
	sign_label.add_theme_color_override("font_outline_color", TEAL_DARK)
	sign_label.add_theme_constant_override("outline_size", maxi(2, int(round(UIKit.px(2.0)))))
	sign_row.add_child(sign_label)
	row.add_child(sign)

	var spacer: Control = Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)

	return row


func _build_title_row() -> Control:
	var holder: CenterContainer = CenterContainer.new()
	holder.name = "TitleHolder"
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Modern floating sign (no wooden board): a cream rounded panel with a
	# teal border and soft shadow, carrying the two live-text lines -- coral
	# learner name over teal-navy "Word Corner", with a short coral underline.
	# The saved profile is authoritative for the name; a neutral fallback is
	# used when a save is missing or the field is empty (see
	# _learner_display_name). Node names TitleSign/PlayerTitle/TitleName/
	# TitleWords are unchanged for routing and tests.
	var sign_size: Vector2 = UIKit.svec(Vector2(300.0, 118.0) if _compact else Vector2(384.0, 138.0))
	var sign: PanelContainer = PanelContainer.new()
	sign.name = "TitleSign"
	sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sign.custom_minimum_size = sign_size
	var sign_box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.95), int(round(UIKit.px(26.0))))
	sign_box.set_border_width_all(maxi(2, int(round(UIKit.px(4.0)))))
	sign_box.border_color = TEAL
	sign_box.content_margin_left = UIKit.px(22.0)
	sign_box.content_margin_right = UIKit.px(22.0)
	sign_box.content_margin_top = UIKit.px(10.0)
	sign_box.content_margin_bottom = UIKit.px(12.0)
	sign_box.shadow_color = Color(0.08, 0.32, 0.38, 0.28)
	sign_box.shadow_size = int(round(UIKit.px(10.0)))
	sign_box.shadow_offset = Vector2(0.0, UIKit.px(5.0))
	sign.add_theme_stylebox_override("panel", sign_box)
	holder.add_child(sign)

	var profile_name: String = _learner_display_name()
	var text: String = "%s's Word Corner" % profile_name
	# Hidden full-text label: the established Simulate/Play pattern. Routing and
	# name tests read PlayerTitle.text verbatim; the visible lines below carry
	# the same name in coral/teal treatment.
	var title: Label = UIKit.display_label(text, 30, Color(1.0, 0.95, 0.78))
	title.name = "PlayerTitle"
	title.visible = false
	_title_label = title
	sign.add_child(title)

	var lines: VBoxContainer = VBoxContainer.new()
	lines.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sign.add_child(lines)
	var name_label: Label = UIKit.display_label("%s's" % profile_name, 30, CORAL)
	name_label.name = "TitleName"
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.add_theme_constant_override("outline_size", 0)
	var words_label: Label = UIKit.display_label("Word Corner", 30, Color(0.10, 0.45, 0.62))
	words_label.name = "TitleWords"
	words_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words_label.add_theme_constant_override("outline_size", 0)
	lines.add_child(name_label)
	var underline_row: HBoxContainer = HBoxContainer.new()
	underline_row.alignment = BoxContainer.ALIGNMENT_CENTER
	underline_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var underline: ColorRect = ColorRect.new()
	underline.name = "TitleUnderline"
	underline.color = CORAL
	underline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	underline.custom_minimum_size = Vector2(UIKit.px(130.0), UIKit.px(4.0))
	underline_row.add_child(underline)
	lines.add_child(underline_row)
	lines.add_child(words_label)
	var face: Font = UIKit.font_display_face()
	if face != null:
		var max_line: Vector2 = Vector2(
			sign_size.x - UIKit.px(56.0),
			(sign_size.y - UIKit.px(44.0)) * 0.38)
		var fitted: int = mini(
			ArtLibrary.fit_font_size_box(face, "%s's" % profile_name, max_line, 44, 16),
			ArtLibrary.fit_font_size_box(face, "Word Corner", max_line, 44, 16))
		name_label.add_theme_font_size_override("font_size", fitted)
		words_label.add_theme_font_size_override("font_size", fitted)
	return holder


# -----------------------------------------------------------------------------
# Guide character, welcome bubble and word cards
# -----------------------------------------------------------------------------

## Reserved transparent space on the left where the live 3D guide (the
## learner's selected character) stands in the HOME backdrop (part of
## HomeWordCornerPresentation, not a 2D figure). The slot guarantees the
## cards never cover the guide's face/torso; in a portrait window it
## collapses so the cards keep the full width.
func _build_guide() -> Control:
	var slot: Control = Control.new()
	slot.name = "GuideSlot"
	var view: Vector2 = _layout_size()
	if view.y > view.x:
		slot.custom_minimum_size = Vector2.ZERO
		slot.visible = false
	else:
		slot.custom_minimum_size = Vector2(UIKit.px(190.0), 0.0)
	slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return slot


## The learner's saved name, or the neutral fallback when no profile name exists.
func _learner_display_name() -> String:
	var profile_name: String = GameState.player_name.strip_edges()
	if profile_name.is_empty():
		return FALLBACK_NAME
	return profile_name


## Greeting bubble text: dynamic learner name when a profile exists, the
## generic young-learner greeting otherwise.
func _welcome_text() -> String:
	var profile_name: String = GameState.player_name.strip_edges()
	var who: String = profile_name if not profile_name.is_empty() else "young learner"
	return "Hello, %s! Tap a word to hear it. Look at the picture and say the word." % who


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
	progress.add_theme_color_override("font_outline_color", Color(1.0, 0.99, 0.94, 0.9))
	progress.add_theme_constant_override("outline_size", maxi(2, int(round(UIKit.px(4.0)))))
	# Hidden in the flow (reference has no progress line; the spacer below
	# spends these 30px pushing the cards down so more room stays visible).
	# The label still exists and its text updates for tests/tools.
	progress.visible = false
	column.add_child(progress)
	_progress_label = progress

	var status: Label = UIKit.body_medium_label(_status_text(), 16, true, true)
	status.name = "StatusLine"
	status.custom_minimum_size = Vector2(0.0, UIKit.px(18.0))
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_color_override("font_color", Color(0.28, 0.16, 0.06))
	status.add_theme_color_override("font_outline_color", Color(1.0, 0.99, 0.94, 0.9))
	status.add_theme_constant_override("outline_size", maxi(2, int(round(UIKit.px(4.0)))))
	column.add_child(status)
	_status_label = status

	# Expand spacer bottom-anchors the card row above the instruction strip
	# (lower-middle of the screen, as in the reference) so the 3D room stays
	# visible in the band above the cards. Absorbs all slack; collapses to
	# zero when the column is hostage to a short window.
	var spacer: Control = UIKit.spacer(0.0, true)
	spacer.name = "CardsSpacer"
	column.add_child(spacer)

	_cards_row = _build_cards()
	column.add_child(_cards_row)
	return column


func _build_bubble() -> Control:
	var host: Control = Control.new()
	host.name = "BubbleHost"
	host.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	if _compact:
		host.offset_left = -UIKit.px(446.0)
		host.offset_right = -UIKit.px(24.0)
		host.offset_top = UIKit.px(96.0)
		host.offset_bottom = UIKit.px(190.0)
	else:
		# Taller bubble clear of the enlarged sign (ends x~832) and the HOME pill.
		host.offset_left = -UIKit.px(404.0)
		host.offset_right = -UIKit.px(24.0)
		host.offset_top = UIKit.px(116.0)
		host.offset_bottom = UIKit.px(234.0)
	if _small_physical():
		# Drop the bubble below the (capped) HOME pill so they never overlap.
		host.offset_top = UIKit.px(190.0)
		host.offset_bottom = UIKit.px(284.0)
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var bubble: PanelContainer = PanelContainer.new()
	bubble.name = "WelcomeBubble"
	UIKit.full_rect(bubble)
	var box: StyleBoxFlat = _flat_box(CREAM, 22.0)
	box.set_border_width_all(maxi(2, int(round(UIKit.px(4.0)))))
	box.border_color = TEAL
	box.content_margin_left = UIKit.px(18.0 if _compact else 22.0)
	box.content_margin_right = UIKit.px(18.0 if _compact else 22.0)
	box.content_margin_top = UIKit.px(9.0 if _compact else 12.0)
	box.content_margin_bottom = UIKit.px(10.0 if _compact else 12.0)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.18)
	box.shadow_size = int(round(UIKit.px(5.0)))
	box.shadow_offset = Vector2(0.0, UIKit.px(3.0))
	bubble.add_theme_stylebox_override("panel", box)

	var label: Label = UIKit.body_medium_label(_welcome_text(), 18, true, true)
	label.name = "WelcomeText"
	label.custom_minimum_size = Vector2(UIKit.px(390.0 if _compact else 320.0), 0.0)
	label.add_theme_color_override("font_color", INK)
	label.add_theme_constant_override("outline_size", 0)
	bubble.add_child(label)
	host.add_child(bubble)

	# The tail points down-left, towards the guide on the left of the screen.
	var tail: BubbleTail = BubbleTail.new()
	tail.name = "BubbleTail"
	if not _compact:
		tail.apex_fraction = 0.08
	tail.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	tail.offset_left = UIKit.px(34.0 if _compact else 28.0)
	tail.offset_right = UIKit.px(68.0 if _compact else 88.0)
	tail.offset_top = -UIKit.px(20.0 if _compact else 22.0)
	tail.offset_bottom = UIKit.px(2.0 if _compact else 4.0)
	host.add_child(tail)
	return host


func _build_cards() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "WordCards"
	row.add_theme_constant_override("separation", int(round(UIKit.px(16.0))))
	row.custom_minimum_size = Vector2(0.0, UIKit.px(176.0 if _compact else 185.0))
	for index: int in TARGET_WORDS.size():
		var word: String = TARGET_WORDS[index]
		row.add_child(_build_word_card(word, CARD_COLORS[index], CARD_BORDERS[index]))
	return row


func _build_word_card(word: String, fill: Color, border: Color) -> Control:
	var card: PanelContainer = PanelContainer.new()
	card.name = "Card_%s" % word
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	card.custom_minimum_size = Vector2(UIKit.px(150.0), UIKit.px(176.0 if _compact else 185.0))
	card.set_meta("fill", fill)
	card.set_meta("border", border)
	_cards[word] = card

	var body: MarginContainer = MarginContainer.new()
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_constant_override("margin_left", int(round(UIKit.px(6.0))))
	body.add_theme_constant_override("margin_right", int(round(UIKit.px(6.0))))
	body.add_theme_constant_override("margin_top", int(round(UIKit.px(4.0))))
	body.add_theme_constant_override("margin_bottom", int(round(UIKit.px(4.0))))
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
	tap.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	tap.gui_input.connect(_on_card_input.bind(word, card))
	tap.mouse_entered.connect(_on_card_hover.bind(card, true))
	tap.mouse_exited.connect(_on_card_hover.bind(card, false))
	column.add_child(tap)

	# Reference order: the word itself first (most prominent), then its picture
	# clue in a small cream window, then the speaker at the bottom.
	var label: Label = UIKit.display_label(word, 36 if _compact else 42, INK)
	label.name = "Word_%s" % word
	label.add_theme_color_override("font_outline_color", Color(1.0, 1.0, 1.0, 0.6))
	label.add_theme_constant_override("outline_size", maxi(1, int(round(UIKit.px(2.0)))))
	label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tap.add_child(label)

	var frame: PanelContainer = PanelContainer.new()
	frame.name = "ClueFrame_%s" % word
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var frame_box: StyleBoxFlat = _flat_box(Color(1.0, 0.98, 0.91, 0.92), int(round(UIKit.px(14.0))))
	frame_box.set_border_width_all(maxi(1, int(round(UIKit.px(2.0)))))
	frame_box.border_color = Color(1.0, 1.0, 1.0, 0.85)
	frame.add_theme_stylebox_override("panel", frame_box)
	tap.add_child(frame)
	# Real 3D learning object (WordClue3D: tiny render-once viewport), same
	# display size and node name as the old SVG clue so layout/taps are intact.
	var clue_px: float = UIKit.px(48.0 if _compact else 60.0)
	var clue: Control = WordClue3DScript.new() as Control
	clue.name = "Clue_%s" % word
	clue.custom_minimum_size = Vector2(clue_px, clue_px)
	clue.call("setup", word)
	frame.add_child(clue)

	# Reserve only the speaker glyph's height in the flow; the button itself is
	# a bottom-centre overlay (below) so its full touch target survives without
	# forcing the card tall. The reserve keeps the clue clear of the glyph.
	var reserve: Control = Control.new()
	reserve.name = "SpeakerReserve_%s" % word
	reserve.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reserve.custom_minimum_size = Vector2(0.0, UIKit.px(72.0))
	column.add_child(reserve)

	var overlay: Control = Control.new()
	overlay.name = "SpeakerOverlay_%s" % word
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(overlay)
	var hit_design: float = 88.0
	var hit_px: float = maxf(UIKit.px(hit_design), _touch_floor())
	var speaker: Button = Button.new()
	speaker.name = "Speak_%s" % word
	speaker.text = ""
	speaker.focus_mode = Control.FOCUS_NONE
	speaker.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	speaker.custom_minimum_size = Vector2(hit_px, hit_px)
	speaker.anchor_left = 0.5
	speaker.anchor_right = 0.5
	speaker.anchor_top = 1.0
	speaker.anchor_bottom = 1.0
	speaker.offset_left = -hit_px * 0.5
	speaker.offset_right = hit_px * 0.5
	speaker.offset_top = -hit_px - UIKit.px(4.0)
	speaker.offset_bottom = -UIKit.px(4.0)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		speaker.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var glyph: SpeakerGlyph = SpeakerGlyph.new()
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(glyph)
	speaker.add_child(glyph)
	speaker.pressed.connect(_on_speaker_pressed.bind(word))
	overlay.add_child(speaker)
	return card


# -----------------------------------------------------------------------------
# Bottom instruction strip
# -----------------------------------------------------------------------------

func _build_instructions() -> Control:
	# Wide windows get ONE row of six columns (the reference strip); short or
	# narrow windows keep the proven 3x2 grid so text never has to shrink
	# illegibly. The blue tab overlaps the surface's top edge via a negative
	# VBox separation, so the strip's height is container-computed at any size.
	var view: Vector2 = _layout_size()
	var one_row: bool = view.x >= 1180.0 and view.y >= 660.0
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "InstructionsPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	panel.add_theme_constant_override("margin_left", 0)
	panel.add_theme_constant_override("margin_right", 0)
	panel.add_theme_constant_override("margin_top", 0)
	panel.add_theme_constant_override("margin_bottom", 0)

	var shell: VBoxContainer = VBoxContainer.new()
	shell.name = "InstructionShell"
	shell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shell.add_theme_constant_override("separation", -int(round(UIKit.px(22.0))))
	panel.add_child(shell)

	var tab_row: HBoxContainer = HBoxContainer.new()
	tab_row.name = "InstructionTabRow"
	tab_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Drawn EXPRESSLY in front of the surface added after it in the shell, so
	# the tab overlaps the strip's top edge instead of hiding behind it.
	tab_row.z_index = 10
	shell.add_child(tab_row)
	var tab: PanelContainer = PanelContainer.new()
	tab.name = "InstructionTab"
	tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tab_box: StyleBoxFlat = _flat_box(Color(0.18, 0.46, 0.78), int(round(UIKit.px(12.0))))
	tab_box.set_border_width_all(maxi(1, int(round(UIKit.px(2.0)))))
	tab_box.border_color = Color(0.10, 0.28, 0.52)
	tab_box.content_margin_left = UIKit.px(14.0)
	tab_box.content_margin_right = UIKit.px(14.0)
	tab_box.content_margin_top = UIKit.px(2.0)
	tab_box.content_margin_bottom = UIKit.px(3.0)
	tab.add_theme_stylebox_override("panel", tab_box)
	var tab_label: Label = UIKit.display_label("Instructions:", 15, CREAM)
	tab_label.name = "InstructionTabLabel"
	tab_label.add_theme_color_override("font_outline_color", Color(0.08, 0.20, 0.38))
	tab_label.add_theme_constant_override("outline_size", maxi(1, int(round(UIKit.px(2.0)))))
	tab_label.add_theme_font_size_override("font_size", int(round(20.0 * UIKit.scale)))
	tab.add_child(tab_label)
	tab_row.add_theme_constant_override("separation", 0)
	var lead: Control = Control.new()
	lead.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lead.custom_minimum_size = Vector2(UIKit.px(18.0), 0.0)
	tab_row.add_child(lead)
	tab_row.add_child(tab)

	var surface: PanelContainer = PanelContainer.new()
	surface.name = "InstructionSurface"
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box: StyleBoxFlat = _flat_box(Color(0.995, 0.99, 0.97), 18.0)
	box.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	box.border_color = TEAL
	box.content_margin_left = UIKit.px(10.0)
	box.content_margin_right = UIKit.px(10.0)
	box.content_margin_top = UIKit.px(26.0)
	box.content_margin_bottom = UIKit.px(8.0)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.16)
	box.shadow_size = int(round(UIKit.px(4.0)))
	box.shadow_offset = Vector2(0.0, UIKit.px(2.0))
	surface.add_theme_stylebox_override("panel", box)
	shell.add_child(surface)

	var grid: VBoxContainer = VBoxContainer.new()
	grid.name = "InstructionGrid"
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("separation", int(round(UIKit.px(9.0))))
	surface.add_child(grid)

	var columns: int = 6 if one_row else 3
	var row: HBoxContainer = null
	for index: int in INSTRUCTIONS.size():
		if index % columns == 0:
			row = HBoxContainer.new()
			row.name = "InstructionRow_%d" % (index / columns + 1)
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_theme_constant_override("separation", int(round(UIKit.px(6.0 if one_row else 16.0))))
			grid.add_child(row)
		elif one_row:
			row.add_child(_instruction_separator())
		var cell: HBoxContainer = HBoxContainer.new()
		cell.name = "Instruction_%d" % (index + 1)
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", int(round(UIKit.px(9.0))))
		var badge: NumberBadge = NumberBadge.new()
		badge.number = index + 1
		badge.badge_color = BADGE_COLORS[index]
		badge.custom_minimum_size = Vector2(UIKit.px(28.0), UIKit.px(28.0))
		badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(badge)
		var text: Label = UIKit.body_medium_label(INSTRUCTIONS[index], 17, true, true)
		text.name = "InstructionText_%d" % (index + 1)
		text.custom_minimum_size = Vector2(UIKit.px(100.0), 0.0)
		if one_row:
			# Localised exception to the 20px sfont floor: six readable columns in
			# one row are impossible at 20px (each cell wraps to 4+ lines), and
			# the one-row layout only engages on wide/tall windows. 16 design px
			# keeps three lines worst-case; every other size keeps the floor.
			text.add_theme_font_size_override("font_size", maxi(14, int(round(16.0 * UIKit.scale))))
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.size_flags_vertical = Control.SIZE_EXPAND_FILL
		text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		text.add_theme_color_override("font_color", INK)
		text.add_theme_constant_override("outline_size", 0)
		text.add_theme_constant_override("line_spacing", int(round(UIKit.px(2.0))))
		cell.add_child(text)
		row.add_child(cell)
	return panel


func _instruction_separator() -> Control:
	var sep: VSeparator = VSeparator.new()
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sep_box: StyleBoxFlat = StyleBoxFlat.new()
	sep_box.bg_color = Color(0.86, 0.62, 0.26, 0.45)
	sep_box.content_margin_left = 1.0
	sep_box.content_margin_right = 1.0
	sep.add_theme_stylebox_override("separator", sep_box)
	sep.custom_minimum_size = Vector2(UIKit.px(3.0), 0.0)
	sep.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return sep


# -----------------------------------------------------------------------------
# Progress helpers (exploration only -- nothing here is scored)
# -----------------------------------------------------------------------------

func _progress_text() -> String:
	return "Words explored: %d/%d" % [explored_words.size(), TARGET_WORDS.size()]


func _status_text() -> String:
	if selected_word.is_empty():
		return ""
	if not last_play_ok:
		return "No recording for '%s' is available right now. Read it with your teacher." % selected_word
	if activity_completed:
		return COMPLETION_TEXT
	return "You picked '%s'. Listen and say it aloud!" % selected_word


func _mark_word_explored(word: String) -> void:
	var key: String = word.strip_edges().to_lower()
	if not TARGET_WORDS.has(key):
		return
	if not explored_words.has(key):
		explored_words.append(key)
	if explored_words.size() >= TARGET_WORDS.size():
		activity_completed = true
	_refresh_progress_ui()
	_save_step1_progress()


func _refresh_progress_ui() -> void:
	if _progress_label != null and is_instance_valid(_progress_label):
		_progress_label.text = _progress_text()


func _refresh_status_ui() -> void:
	if _status_label != null and is_instance_valid(_status_label):
		_status_label.text = _status_text()


## Persists the words ACTUALLY tapped (canonical order), nothing fabricated,
## merged with any words saved by an earlier visit so a short replay can
## never downgrade earlier exploration. `completed` only means all five were
## explored; it carries no score or stars and never unlocks anything (see
## GameState.home_word_corner readers in the hub).
func _save_step1_progress() -> void:
	var d: Dictionary = GameState.home_word_corner.duplicate(true)
	var step1: Dictionary = {}
	var existing: Variant = d.get("step1", {})
	if typeof(existing) == TYPE_DICTIONARY:
		step1 = (existing as Dictionary).duplicate(true)
	var previously: Array = step1.get("explored", []) as Array
	var explored: Array = []
	for w: String in TARGET_WORDS:
		if explored_words.has(w) or previously.has(w):
			explored.append(w)
	step1["explored"] = explored
	step1["completed"] = explored.size() >= TARGET_WORDS.size()
	d["step1"] = step1
	GameState.home_word_corner = d
	GameState.save_progress()

# -----------------------------------------------------------------------------
# Interaction
# -----------------------------------------------------------------------------

func _on_card_input(event: InputEvent, word: String, card: PanelContainer) -> void:
	if event is InputEventMouseButton:
		var mouse: InputEventMouseButton = event as InputEventMouseButton
		if mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
			_activate_word(word, card)
	elif event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		if touch.pressed:
			_activate_word(word, card)


func _on_card_hover(card: PanelContainer, hovering: bool) -> void:
	if not is_instance_valid(card):
		return
	card.set_meta("hovered", hovering)
	_paint_card(card)


func _on_speaker_pressed(word: String) -> void:
	# Audio-only (approved D6): plays the pronunciation and nothing else. It must
	# not select the card, mark the word explored, or save progress -- exploring
	# is what tapping the card body does. AudioManager stops any previous voice
	# before starting, so rapid presses still leave exactly one narration.
	if not TARGET_WORDS.has(word):
		return
	last_spoken_word = word
	last_play_ok = Session1Audio.play_word(word)
	if _status_label != null and is_instance_valid(_status_label):
		_status_label.text = (
			"Listening to '%s'." % word if last_play_ok
			else "No recording for '%s' is available right now." % word)


## Selects a card and requests its pronunciation. Nothing here is scored: a second tap
## is simply another replay, which is exactly what an introduction activity needs.
func _activate_word(word: String, card: PanelContainer) -> void:
	if not TARGET_WORDS.has(word):
		return
	selected_word = word
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	_repaint_cards()
	_punch_card(card)
	last_spoken_word = word
	var played: bool = Session1Audio.play_word(word)
	last_play_ok = played
	_refresh_status_ui()
	_mark_word_explored(word)
	_refresh_status_ui()


## Clear tap feedback: a quick scale punch on the tapped card. Purely visual;
## the card stays selected and tappable again immediately.
func _punch_card(card: PanelContainer) -> void:
	if card == null or not is_instance_valid(card):
		return
	if _card_tween != null and _card_tween.is_valid():
		_card_tween.kill()
	card.pivot_offset = card.size * 0.5
	card.scale = Vector2.ONE * 0.94
	_card_tween = create_tween()
	_card_tween.tween_property(card, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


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
		maxf(UIKit.px(min_size.y), _touch_floor()))
	node.add_theme_font_override("font", UIKit.font_display_face())
	node.add_theme_font_size_override("font_size", UIKit.sfont(18))
	node.add_theme_color_override("font_color", CREAM if primary else INK)
	node.add_theme_color_override("font_hover_color", CREAM if primary else INK)
	node.add_theme_color_override("font_pressed_color", CREAM if primary else INK)
	node.add_theme_color_override("font_focus_color", CREAM if primary else INK)
	var fill: Color = LEAF if primary else CREAM
	var edge: Color = LEAF_DEEP if primary else TEAL_DARK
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
# Custom-drawn glyphs (no shaders, no Vulkan features).
# =============================================================================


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
		# The drawn disc fills most of the full 88px touch target so the visible
		# speaker matches the tappable area (approved D6/D8).
		var radius: float = minf(r.size.x, r.size.y) * 0.40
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
	const BUBBLE_EDGE: Color = Color(0.13, 0.55, 0.62)
	## Apex x as a fraction of the tail width (host sets 0.08 for a pronounced
	## down-left point toward the guide; default keeps the compact shape).
	var apex_fraction: float = 0.18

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
			Vector2(r.size.x * apex_fraction, r.size.y)])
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
