extends Control
## The activity engine: runs one session's items through their own mechanic.
##
## Presentation layer only. It renders whatever control set the mechanic declares and
## reports the outcome; progression, scoring and saving are GameState's job. Arriving
## here with a locked or unknown session is rejected before any item is shown.
##
## Layout is a fixed three-band frame so no mechanic can push another off screen:
##   header   - place, day, progress dots, running score, quit
##   body     - the mechanic's own stage (picture + clue for Day 1)
##   footer   - feedback strip with HINT and CHECK side by side
## The footer keeps a constant height, so feedback appearing never reflows the controls
## above it. Every size goes through UIKit's viewport scale, so the same frame holds at
## 1280x720 and at 854x480.

const MAP_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const COMPLETE_SCENE: String = "res://scenes/ui/LevelComplete.tscn"
const LEVEL_COMPLETE_SCRIPT := preload("res://scripts/ui/level_complete.gd")
const SESSION_DIR: String = "res://data/challenges/"

## One registry for all eight mechanics, so a new session is data, not new code.
const ACTIVITIES: Dictionary = {
	"picture_match": preload("res://scripts/gameplay/activities/picture_match.gd"),
	"sequence": preload("res://scripts/gameplay/activities/sequence.gd"),
	"sentence_challenge": preload("res://scripts/gameplay/activities/sentence_challenge.gd"),
	"meaning_match": preload("res://scripts/gameplay/activities/meaning_match.gd"),
	"word_hunt": preload("res://scripts/gameplay/activities/word_hunt.gd"),
	"odd_one_out": preload("res://scripts/gameplay/activities/odd_one_out.gd"),
	"cluster_sort": preload("res://scripts/gameplay/activities/cluster_sort.gd"),
	"sentence_build": preload("res://scripts/gameplay/activities/sentence_build.gd"),
	"mixed_review": preload("res://scripts/gameplay/activities/mixed_review.gd"),
}

var _session: ChallengeSession = null
var _activity: ActivityBase = null
var _entry: Location = null
var _index: int = 0
var _correct: int = 0
var _hint_used: Dictionary = {}

var _answered_current: bool = false
## The word the learner has tapped but not yet checked. Empty means nothing is picked.
var _selected: String = ""
var _chosen: PackedStringArray = PackedStringArray()
var _tray: PackedStringArray = PackedStringArray()
var _assignments: Array[Dictionary] = []
## Cluster sort only: the tray word currently picked up, waiting for a basket tap.
var _picked_word: String = ""

## Design width available inside the activity body card, used to size cluster tiles.
const CLUSTER_BODY_WIDTH: float = 1204.0

var _title_label: Label = null
var _subtitle_label: Label = null
var _prompt_label: Label = null
var _body: VBoxContainer = null
var _stage: VBoxContainer = null
var _dots_row: HBoxContainer = null
var _count_label: Label = null
var _score_label: Label = null
var _feedback: Label = null
var _submit_button: Button = null
var _hint_button: Button = null
var _next_button: Button = null
var _answer_buttons: Dictionary = {}
## True while this screen is showing the content-pending placeholder instead of an
## activity. The 3D overlay reads this to hide its prototype close strip over this screen.
var _content_pending: bool = false

# --- content-pending visuals --------------------------------------------------
# Soft, modern palette for the placeholder only. Deliberately local: the shared storybook
# theme and every other screen keep their existing wood-and-parchment surfaces.
const PLACEHOLDER_CARD: Color = Color(1.0, 0.992, 0.966)
const PLACEHOLDER_EYEBROW: Color = Color(0.29, 0.50, 0.55)
const PLACEHOLDER_BACKDROP_TOP: Color = Color(0.87, 0.95, 1.0)
const PLACEHOLDER_BACKDROP_BOTTOM: Color = Color(0.90, 0.97, 0.92)


func _ready() -> void:
	pass
	var progression: ProgressionService = GameState.progression()
	_entry = progression.find(GameState.active_session_id)
	pass

	UIKit.fill(self)
	UIKit.begin_for(self)
	add_child(UIKit.sky_backdrop())

	# Authoritative gate: a direct scene launch cannot start a locked session. Only these
	# failure paths build the storybook frame; the content-pending screen owns its layout.
	if _entry == null:
		_build_chrome()
		_fail_out("That place is not part of the village journey.")
		return
	if not progression.can_start_session(_entry.id, GameState.unlocked_locations):
		_build_chrome()
		_fail_out("LOCKED: %s" % progression.access_message(_entry.id, GameState.unlocked_locations))
		return

	_session = ChallengeSession.load_session(SESSION_DIR + "session_%d_%s.json" % [_entry.day_index, _entry.id])
	pass
	if not _session.is_valid():
		_build_chrome()
		for message: String in _session.errors:
			push_error("[ActivitySession] %s" % message)
		_fail_out("This mission's content could not be loaded.")
		return

	# A deliberately emptied location is a placeholder, not a failure. It keeps its place in
	# the journey (and its screen) while the replacement teaching content is written.
	if _session.is_awaiting_content():
		_content_pending = true
		_build_content_pending()
		return

	_build_chrome()
	_render_item()


## True while the content-pending placeholder is on screen. Read by ActivityOverlay3D.
func is_content_pending() -> bool:
	return _content_pending


# --- frame --------------------------------------------------------------------

func _build_chrome() -> void:
	var margin: MarginContainer = MarginContainer.new()
	UIKit.full_rect(margin)
	margin.add_theme_constant_override("margin_left", int(UIKit.px(20)))
	margin.add_theme_constant_override("margin_right", int(UIKit.px(20)))
	margin.add_theme_constant_override("margin_top", int(UIKit.px(4)))
	# Deeper at the bottom: HINT and CHECK sit in the footer board, and with only 12px they
	# ran to the very edge of the window.
	margin.add_theme_constant_override("margin_bottom", int(UIKit.px(6)))
	add_child(margin)

	var frame: VBoxContainer = VBoxContainer.new()
	frame.add_theme_constant_override("separation", int(UIKit.px(2)))
	margin.add_child(frame)

	_build_header(frame)

	# padded_card, not card(): card()'s 14px vertical padding sits inside the border line the
	# parchment art draws about 28.5px in, which put the sentence prompt, the clue line and
	# the answer grid straight onto the contour. 30px now clears it, which is what stopped the
	# answer cards from riding across the panel's own lower border.
	var card: PanelContainer = UIKit.padded_card(16.0, 16.0)
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_child(card)

	# The body can be taller than a short landscape phone allows, so it scrolls instead of
	# pushing HINT and CHECK off the bottom. Controls inside the scroller are exempt from
	# the viewport-bounds check, while the footer stays pinned below it.
	var scroller: ScrollContainer = ScrollContainer.new()
	scroller.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroller.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.add_child(scroller)

	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	# Centre the mechanic vertically. Several sessions have far less content than the card
	# is tall and used to sit against the top edge, leaving a large blank parchment half
	# below. Children that expand (the picture, the answer grid) absorb the slack first,
	# so this only moves the genuinely short ones.
	_body.alignment = BoxContainer.ALIGNMENT_CENTER
	_body.add_theme_constant_override("separation", int(UIKit.px(4)))
	scroller.add_child(_body)

	_build_footer(frame)


## Compact header, sized by its content so it can never grow to fill the screen. Every
## label is single-line: wrapping here is what previously stacked "QUESTION 1 of 5"
## one letter per line and inflated the header to ~330px.
func _build_header(frame: VBoxContainer) -> void:
	var board: PanelContainer = PanelContainer.new()
	# header_sign_box(), NOT UIKit.panel(false). sign_board.svg is authored 4:1 for exactly
	# this banner, whereas wood_sign.svg is also 4:1 but carries a carved rim and corner
	# bolts that a 1240x125 panel stretches into a smeared bar with the bolts pulled apart.
	board.add_theme_stylebox_override("panel", ArtLibrary.banner_sign_box())
	frame.add_child(board)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UIKit.px(14)))
	board.add_child(row)

	var names: VBoxContainer = VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.add_theme_constant_override("separation", int(UIKit.px(2)))
	row.add_child(names)
	# The bold display face, not UIKit.title_label(). title_label uses theme.font_title,
	# which Godot opens as "Fredoka Light" and then adds a 3px dark outline at this size --
	# on a brown plank the outline swallowed the letterforms and the text read as a dark
	# smear. Board text wants the pinned-to-700 display face, a light fill and only a hair
	# of contour to separate it from the grain.
	_title_label = _board_label("", 18, UIKit.font_display_face())
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	names.add_child(_title_label)

	_subtitle_label = _board_label("", 12, UIKit.font_body_medium())
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	names.add_child(_subtitle_label)

	var progress_group: VBoxContainer = VBoxContainer.new()
	progress_group.add_theme_constant_override("separation", int(UIKit.px(6)))
	progress_group.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(progress_group)

	_dots_row = HBoxContainer.new()
	_dots_row.alignment = BoxContainer.ALIGNMENT_END
	_dots_row.add_theme_constant_override("separation", int(UIKit.px(5)))
	progress_group.add_child(_dots_row)

	var meta: HBoxContainer = HBoxContainer.new()
	meta.alignment = BoxContainer.ALIGNMENT_END
	meta.add_theme_constant_override("separation", int(UIKit.px(14)))
	progress_group.add_child(meta)
	# 19, not 16. At 854x480 a 16pt readout scales to about 11px and the body face's
	# ExtraLight weight made it all but disappear against the plank. The medium weight
	# keeps it legible without enlarging the header or taking width from the question area.
	_count_label = _board_label("", 14, UIKit.font_body_medium())
	meta.add_child(_count_label)
	_score_label = _board_label("", 14, UIKit.font_body_medium())
	meta.add_child(_score_label)

	var quit: Button = UIKit.button("QUIT", false, Vector2(104, 60), 16)
	quit.pressed.connect(_on_quit)
	quit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(quit)


## A label for text sitting on a wooden board.
##
## The font is passed in rather than chosen here: headings use the bold display face and
## supporting text the medium body face. Both get a light fill with a thin dark contour,
## which is the readable combination on wood; the 3px outline the shared title_label
## applies is too heavy at these sizes and turns light text into a dark blob.
func _board_label(text: String, size: int, font: Font) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", UIKit.sfont(size))
	label.add_theme_color_override("font_color", UITheme.COLOR_TEXT_LIGHT)
	label.add_theme_color_override("font_outline_color", UITheme.COLOR_WOOD_DARKEST)
	label.add_theme_constant_override("outline_size", 2)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## The footer owns a constant height so showing feedback never reflows the activity above
## it, and HINT and CHECK sit together as a single control pair.
func _build_footer(frame: VBoxContainer) -> void:
	var board: PanelContainer = PanelContainer.new()
	# sign_box(34), not UIKit.panel(false)'s 48 and not the tileable plank. The plank tiles,
	# so its grain never stretches, but it carries no carved rim or corner bolts and the
	# footer ended up looking like a flat board unrelated to the rest of the game. wood_sign
	# is now full-bleed (its old transparent padding is what used to smear it), and 34 is
	# wide enough to keep the rim and bolts inside the corner slices while still leaving a
	# middle band to stretch across a full-width footer.
	# Its own asset. A 4:1 sign 9-sliced into a ~10:1 footer squashes the middle band
	# vertically and stretches it horizontally at the same time, which flattened the grain;
	# the tileable plank fixed the grain but has no carved rim or bolts. footer_plank.svg is
	# authored at 7:1 with the same silhouette, rim and bolts as the header, so the two bands
	# still read as a matched pair.
	board.add_theme_stylebox_override("panel", ArtLibrary.footer_hint_box(UIKit.px(92.0), UIKit.px(68.0), UIKit.px(10.0)))
	frame.add_child(board)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UIKit.px(12)))
	# 84, not 96. The footer's height is a floor the whole column is budgeted against, and
	# 96 here was a large part of the total minimum that pushed HINT and CHECK off-screen.
	# The buttons themselves are 80 tall, so 84 still clears their own painted faces.
	# The band also has to hold a two-line hint: measured against the real font at 22px, the
	# longest message the curriculum can produce here is the 85-character gymnasium sort
	# retry line, which wraps to two lines of ~32px leading -- 63px inside an 84px band.
	row.custom_minimum_size = Vector2(0, UIKit.px(56.0))
	board.add_child(row)

	# This label carries the hint and every answer judgement, so it is the one piece of body
	# copy a child actually has to read. It used to be UIKit.body_label(..., 19), which is the
	# plain body face at Nunito's default ExtraLight instance: hairline strokes at 19px on the
	# mid-tone plank, thinner and smaller than the answer cards it sits directly beneath.
	# font_body_medium() pins wght 600, and 22 is readable at the 1280x720 base without
	# pushing CHECK off the reserved right-hand side.
	_feedback = UIKit.body_label("", 22, true)
	# Medium weight still needs a real width to lay out against; without a minimum the label
	# reports the whole sentence as its own minimum width and fights the buttons for room.
	_feedback.add_theme_font_override("font", UIKit.font_body_medium())
	_feedback.add_theme_font_size_override("font_size", UIKit.sfont(22))
	# No outline: body_label only outlines its light-on-dark form, and a dark outline on
	# dark-brown text over wood fills the counters in and reads as mud.
	_feedback.add_theme_color_override("font_color", UITheme.COLOR_TEXT_DARK)
	_feedback.remove_theme_constant_override("outline_size")
	_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_feedback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # wrapped on purpose; has an explicit minimum width below
	_feedback.clip_text = false
	_feedback.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_feedback.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# SHRINK_CENTER inside the row's 84px band is what keeps the message optically centred
	# whether it is one line or two. The minimum width is the text column's floor -- narrower
	# than the room the buttons leave -- so long hints wrap instead of being cut off.
	_feedback.custom_minimum_size = Vector2(UIKit.px(160.0), 0)
	row.add_child(_feedback)

	_hint_button = UIKit.button("HINT", false, Vector2(150, 72), 18)
	_hint_button.pressed.connect(_on_hint)
	row.add_child(_hint_button)

	_submit_button = UIKit.button("CHECK", true, Vector2(176, 72), 20)
	_submit_button.pressed.connect(_on_submit)
	row.add_child(_submit_button)


## Placeholder shown for a location whose old teaching content was removed and whose
## replacement has not been authored yet.
##
## A clean, self-contained card rather than the activity frame: no wood, no parchment, no
## header/footer planks, no item counter and no score. It states the situation plainly and
## offers one prominent way back to the village; it records nothing in progression.
func _build_content_pending() -> void:
	# A soft two-tone wash covers the illustrated village backdrop, so the card reads as a
	# calm, modern surface rather than a wooden board floating over scenery.
	var wash: TextureRect = TextureRect.new()
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wash.texture = _placeholder_backdrop_texture()
	wash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wash.stretch_mode = TextureRect.STRETCH_SCALE
	UIKit.full_rect(wash)
	add_child(wash)

	# Safe margins from the project rule: never place content in the outer 5% of the viewport.
	var canvas: Vector2 = get_viewport_rect().size
	var edge_x: float = maxf(UIKit.px(24.0), UIKit.safe_inset(canvas.x, true))
	var edge_y: float = maxf(UIKit.px(20.0), UIKit.safe_inset(canvas.y, false))
	var margin: MarginContainer = MarginContainer.new()
	UIKit.full_rect(margin)
	margin.add_theme_constant_override("margin_left", int(edge_x))
	margin.add_theme_constant_override("margin_right", int(edge_x))
	margin.add_theme_constant_override("margin_top", int(edge_y))
	margin.add_theme_constant_override("margin_bottom", int(edge_y))
	add_child(margin)

	var centre: CenterContainer = CenterContainer.new()
	margin.add_child(centre)

	var panel: PanelContainer = PanelContainer.new()
	# Min width only: the card's height follows its content, so a narrow landscape phone
	# grows it downward instead of forcing text out of the bottom.
	panel.custom_minimum_size = Vector2(UIKit.px(820.0), 0.0)
	panel.add_theme_stylebox_override("panel", _placeholder_card_style())
	centre.add_child(panel)

	var column: VBoxContainer = VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", int(UIKit.px(6.0)))
	panel.add_child(column)

	var eyebrow: Label = UIKit.display_label(
		"DAY %d  ·  %s" % [_entry.day_index, _entry.display_name.to_upper()],
		20, PLACEHOLDER_EYEBROW)
	eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(eyebrow)

	var message: Label = UIKit.display_label(
		"New learning activities coming soon!",
		40, UITheme.COLOR_TEXT_DARK, true)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.custom_minimum_size = Vector2(UIKit.px(560.0), 0.0)
	column.add_child(message)

	var gap: Control = Control.new()
	gap.custom_minimum_size = Vector2(0.0, UIKit.px(26.0))
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(gap)

	var actions: HBoxContainer = HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(actions)
	actions.add_child(_placeholder_back_button())


## Vertical gradient for the placeholder backdrop. No new asset: a two-stop texture, which
## costs nothing and stays crisp at any viewport size.
func _placeholder_backdrop_texture() -> GradientTexture2D:
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, PLACEHOLDER_BACKDROP_TOP)
	gradient.set_color(1, PLACEHOLDER_BACKDROP_BOTTOM)
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 8
	texture.height = 256
	texture.fill_from = Vector2(0.0, 0.0)
	texture.fill_to = Vector2(0.0, 1.0)
	return texture


## Soft cream card: generous rounded corners and a wide, low-opacity shadow. No border, so
## the card reads as a clean surface rather than a framed plaque.
func _placeholder_card_style() -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = PLACEHOLDER_CARD
	box.set_corner_radius_all(int(UIKit.px(32.0)))
	box.shadow_color = Color(0.12, 0.20, 0.30, 0.18)
	box.shadow_size = int(UIKit.px(26.0))
	box.shadow_offset = Vector2(0.0, UIKit.px(14.0))
	box.content_margin_left = UIKit.px(52.0)
	box.content_margin_right = UIKit.px(52.0)
	box.content_margin_top = UIKit.px(44.0)
	box.content_margin_bottom = UIKit.px(44.0)
	return box


## The screen's single action: a flat, rounded green button with a soft shadow. Sized well
## above the touch floor at every supported resolution.
func _placeholder_back_button() -> Button:
	var button: Button = Button.new()
	button.text = "BACK TO VILLAGE"
	button.focus_mode = Control.FOCUS_NONE
	button.clip_text = false
	button.custom_minimum_size = Vector2(UIKit.px(400.0), UIKit.px(96.0))
	# The display face's word space is tight enough that "BACK TO VILLAGE" read as
	# "BACK TOVILLAGE" at button size. One FontVariation pins the heavy weight (a nested
	# variation would drop back to Fredoka Light) and widens only the space glyph.
	var label_font: FontVariation = FontVariation.new()
	label_font.base_font = UIKit.font_title_face()
	label_font.variation_opentype = {2003265652: 700}
	label_font.variation_embolden = 0.04
	label_font.spacing_space = int(round(UIKit.px(4.0)))
	button.add_theme_font_override("font", label_font)
	button.add_theme_font_size_override("font_size", UIKit.sfont(24))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, UITheme.COLOR_TEXT_LIGHT)
	button.add_theme_stylebox_override("normal", _placeholder_button_style(UITheme.COLOR_GREEN_PRIMARY, 6.0))
	button.add_theme_stylebox_override("hover", _placeholder_button_style(UITheme.COLOR_GREEN_HOVER, 8.0))
	button.add_theme_stylebox_override("pressed", _placeholder_button_style(UITheme.COLOR_GREEN_PRESSED, 2.0))
	button.add_theme_stylebox_override("hover_pressed", _placeholder_button_style(UITheme.COLOR_GREEN_PRESSED, 2.0))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.pressed.connect(_on_quit)
	PressFeedback.attach(button)
	return button


func _placeholder_button_style(fill: Color, shadow_drop: float) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(int(UIKit.px(26.0)))
	box.content_margin_left = UIKit.px(36.0)
	box.content_margin_right = UIKit.px(36.0)
	box.content_margin_top = UIKit.px(14.0)
	box.content_margin_bottom = UIKit.px(14.0)
	box.shadow_color = Color(0.06, 0.25, 0.13, 0.30)
	box.shadow_size = int(UIKit.px(8.0))
	box.shadow_offset = Vector2(0.0, UIKit.px(shadow_drop))
	return box


func _fail_out(message: String) -> void:
	_subtitle_label.text = ""
	_count_label.text = ""
	_score_label.text = ""
	_prompt_label = UIKit.title_label("", 24, UITheme.COLOR_TEXT_DARK)
	_body.add_child(_prompt_label)
	_body.add_child(UIKit.body_label(message, 20, true))
	_hint_button.visible = false
	_submit_button.visible = false
	var back: Button = UIKit.button("BACK TO MAP", true, Vector2(260, 82), 20)
	back.pressed.connect(_on_quit)
	_body.add_child(back)


func _current_item() -> Dictionary:
	return _session.items[_index]


# --- item rendering -----------------------------------------------------------

func _render_progress_dots() -> void:
	for child: Node in _dots_row.get_children():
		_dots_row.remove_child(child)
		child.queue_free()
	for index: int in _session.item_count():
		var dot: Panel = Panel.new()
		# Purely decorative progress dot; default STOP would block taps in the header band.
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.custom_minimum_size = Vector2(UIKit.px(11.0), UIKit.px(11.0))
		var box: StyleBoxFlat = StyleBoxFlat.new()
		box.corner_radius_top_left = 6
		box.corner_radius_top_right = 6
		box.corner_radius_bottom_left = 6
		box.corner_radius_bottom_right = 6
		if index < _index:
			box.bg_color = UITheme.COLOR_SUCCESS
		elif index == _index:
			box.bg_color = UITheme.COLOR_GOLD_STAR
		else:
			box.bg_color = Color(0.74, 0.68, 0.56)
		dot.add_theme_stylebox_override("panel", box)
		_dots_row.add_child(dot)
	_count_label.text = "Question %d of %d" % [_index + 1, _session.item_count()]
	_score_label.text = "Score %d" % _correct


func _render_item() -> void:
	_answered_current = false
	_selected = ""
	_chosen = PackedStringArray()
	_assignments.clear()
	_answer_buttons.clear()
	_clear_body()

	var kind: String = str(_current_item().get("kind", ""))
	pass
	var script: Script = ACTIVITIES.get(kind, ACTIVITIES["mixed_review"])
	_activity = script.new() as ActivityBase

	# The header names the place and the day exactly as the roadmap labels the session.
	_title_label.text = "%s  Ã‚Â·  DAY %d" % [_entry.display_name.to_upper(), _entry.day_index]
	_subtitle_label.text = _activity.title()
	_render_progress_dots()

	_feedback.text = ""
	_feedback.add_theme_color_override("font_color", UITheme.COLOR_TEXT_DARK)
	_submit_button.text = "CHECK"
	_submit_button.visible = true
	_submit_button.disabled = false
	_hint_button.visible = not bool(_hint_used.get(str(_current_item().get("id", "")), false))

	if kind == "picture_match":
		_render_picture_match()
	elif _activity is ClusterSortActivity:
		_render_cluster_sort()
	elif _activity.is_choice_based():
		_render_choices()
	else:
		_render_ordering()


func _clear_body() -> void:
	for child: Node in _body.get_children():
		_body.remove_child(child)
		child.queue_free()


# --- Day 1: picture and word matching -----------------------------------------

## Two columns: the illustration on the left, the clue on the right, then a row of large
## answer cards underneath. The illustration is chosen from the item's own correct answer,
## so no curriculum data has to change to show a picture.
func _render_picture_match() -> void:
	var top: HBoxContainer = HBoxContainer.new()
	top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top.add_theme_constant_override("separation", int(UIKit.px(16)))
	_body.add_child(top)

	var frame: PanelContainer = UIKit.picture_frame()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Even 1:1 against the clue column, not 1.35. The picture was taking over a third more
	# width than the question it supports, which left the clue half empty and stretched the
	# frame wide enough that the art's own aspect showed dark bars down both sides.
	frame.size_flags_stretch_ratio = 1.0
	# 240, not 290. This is the single largest term in the column's minimum height, and it
	# was what pushed the footer past the bottom of the window.
	frame.custom_minimum_size = Vector2(UIKit.px(300.0), UIKit.px(100.0))
	top.add_child(frame)

	var picture: StoryPicture = StoryPicture.new()
	picture.custom_minimum_size = Vector2(UIKit.px(280.0), UIKit.px(95.0))
	picture.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	picture.setup(str(_activity.answer(_current_item())))
	frame.add_child(picture)

	var clue_box: VBoxContainer = VBoxContainer.new()
	clue_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clue_box.size_flags_stretch_ratio = 1.0
	clue_box.alignment = BoxContainer.ALIGNMENT_CENTER
	clue_box.add_theme_constant_override("separation", int(UIKit.px(10)))
	top.add_child(clue_box)

	clue_box.add_child(UIKit.title_label("Which word is this?", 22, UITheme.COLOR_TEXT_DARK))
	_prompt_label = UIKit.title_label(_activity.prompt(_current_item()), 28, UITheme.COLOR_TEXT_DARK, true)
	_prompt_label.custom_minimum_size = Vector2(UIKit.px(300.0), 0)
	clue_box.add_child(_prompt_label)
	clue_box.add_child(UIKit.body_label("Tap a word, then press CHECK.", 16, true))

	_build_answer_row()


## A single row of large, evenly spaced answer cards. Every option is always built, so no
## choice can ever be hidden behind a scroll.
func _build_answer_row() -> void:
	var caption: Label = UIKit.title_label("Choose the matching word", 19, UITheme.COLOR_TEXT_DARK)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.add_child(caption)

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "AnswerRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(UIKit.px(14)))
	_body.add_child(row)

	var options: Array[String] = _activity.options(_current_item())
	options.append(_activity.answer(_current_item()))
	pass
	options.shuffle()
	for option: String in options:
		var card: Button = UIKit.answer_card(option, false, 26)
		card.pressed.connect(_on_select.bind(option))
		row.add_child(card)
		_answer_buttons[option] = card

	pass

func _on_select(option: String) -> void:
	if _answered_current:
		return
	_selected = option
	# Selection is carried entirely by _style_answer's green fill and thicker green rim. The
	# card's text is deliberately NOT rewritten: it used to be replaced with _decorate(),
	# which prepended a literal "v  " to the chosen word and made a selected answer read as
	# "v  preserve" instead of "preserve" -- a Grade 3 reader could not tell whether the "v"
	# was part of the word. Nothing downstream depends on the old value: CHECK submits
	# _selected, never card.text, so the prefix was pure visual damage.
	for key: String in _answer_buttons:
		var card: Button = _answer_buttons[key]
		_style_answer(card, key == _selected)
	_feedback.text = ""
	_feedback.add_theme_color_override("font_color", UITheme.COLOR_TEXT_DARK)


## Re-applies the card stylebox for the selected state, since a Button cannot restyle
## itself after creation without rebuilding the override.
func _style_answer(card: Button, selected: bool) -> void:
	# Named ui_theme, not theme: a local `theme` shadows Control.theme.
	var ui_theme: UITheme = UITheme.new()
	var normal: StyleBoxFlat = ui_theme.stylebox_chunky_button_normal.duplicate() as StyleBoxFlat
	normal.bg_color = UITheme.COLOR_GREEN_PRIMARY if selected else UITheme.COLOR_TAN_SECONDARY
	normal.border_color = UITheme.COLOR_GREEN_PRESSED if selected else UITheme.COLOR_WOOD_DARK
	var width: int = 6 if selected else 4
	normal.border_width_top = width
	normal.border_width_bottom = width
	normal.border_width_left = width
	normal.border_width_right = width
	normal.content_margin_top = 14
	normal.content_margin_bottom = 14
	normal.content_margin_left = 20
	normal.content_margin_right = 20
	card.add_theme_stylebox_override("normal", normal)
	var hover: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	hover.bg_color = UITheme.COLOR_GREEN_HOVER if selected else UITheme.COLOR_TAN_HOVER
	card.add_theme_stylebox_override("hover", hover)
	var pressed: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	pressed.bg_color = UITheme.COLOR_GREEN_PRESSED if selected else UITheme.COLOR_TAN_PRESSED
	card.add_theme_stylebox_override("pressed", pressed)
	# A held card under the pointer is drawn from "hover_pressed", not "pressed".
	card.add_theme_stylebox_override("hover_pressed", pressed)


# --- other choice-based mechanics ---------------------------------------------

func _render_choices() -> void:
	_prompt_label = UIKit.title_label(_activity.prompt(_current_item()), 24, UITheme.COLOR_TEXT_DARK, true)
	_prompt_label.custom_minimum_size = Vector2(UIKit.px(420.0), 0)
	_body.add_child(_prompt_label)

	var options: Array[String] = _activity.options(_current_item())
	options.append(_activity.answer(_current_item()))
	pass
	options.shuffle()

	var grid: GridContainer = GridContainer.new()
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.columns = 2 if _is_wide() else 1
	grid.add_theme_constant_override("h_separation", int(UIKit.px(12)))
	grid.add_theme_constant_override("v_separation", int(UIKit.px(10)))
	_body.add_child(grid)

	for option: String in options:
		var card: Button = UIKit.answer_card(option, false, 22)
		# Without this the columns shrink to the 230px minimum and the grid sits in the
		# left half of a 1204px card, leaving a large blank strip on the right.
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.pressed.connect(_on_select.bind(option))
		grid.add_child(card)
		_answer_buttons[option] = card


func _is_wide() -> bool:
	return UIKit.scale > 0.8


# --- ordering and building ----------------------------------------------------

## Word-tile ordering / building. Every action is a tap: tap a tray tile to place it,
## tap a placed tile to remove it. No drag-only interaction.
func _render_ordering() -> void:
	_tray = _activity.tokens(_current_item())

	_prompt_label = UIKit.title_label(_activity.prompt(_current_item()), 22, UITheme.COLOR_TEXT_DARK, true)
	_prompt_label.custom_minimum_size = Vector2(UIKit.px(420.0), 0)
	_body.add_child(_prompt_label)

	var answer_caption: Label = UIKit.title_label("Your sentence", 17, UITheme.COLOR_TEXT_DARK)
	answer_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.add_child(answer_caption)

	# Both rows wrap. Day 7 supplies eight tokens; at the shared 230px answer-card width
	# that is 1882px of tiles in a 1204px card, so the centred HBoxContainer overflowed to
	# the right, dragged the whole body off-centre and pushed the footer off the screen.
	var answer_row: HFlowContainer = HFlowContainer.new()
	answer_row.name = "AnswerRow"
	answer_row.alignment = FlowContainer.ALIGNMENT_CENTER
	answer_row.add_theme_constant_override("h_separation", int(UIKit.px(6)))
	answer_row.add_theme_constant_override("v_separation", int(UIKit.px(6)))
	_body.add_child(answer_row)
	_refresh_answer_row(answer_row)
	pass

	var tray_caption: Label = UIKit.title_label("Tap a word to add it", 17, UITheme.COLOR_TEXT_DARK)
	tray_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.add_child(tray_caption)

	var tray_row: HFlowContainer = HFlowContainer.new()
	tray_row.name = "TrayRow"
	tray_row.alignment = FlowContainer.ALIGNMENT_CENTER
	tray_row.add_theme_constant_override("h_separation", int(UIKit.px(6)))
	tray_row.add_theme_constant_override("v_separation", int(UIKit.px(6)))
	_body.add_child(tray_row)
	_refresh_tray(tray_row)

	var clear_row: HBoxContainer = HBoxContainer.new()
	clear_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_body.add_child(clear_row)
	var clear: Button = UIKit.button("CLEAR WORDS", false, Vector2(190, 68), 18)
	clear.pressed.connect(_on_clear_tokens)
	clear_row.add_child(clear)


func _refresh_answer_row(row: HFlowContainer) -> void:
	for child: Node in row.get_children():
		row.remove_child(child)
		child.queue_free()
	if _chosen.is_empty():
		# One blank per word still to place. A bare "..." gave a child no idea how many
		# words the sentence needs; a row of blanks reads as "fill these in".
		for slot: int in _activity.tokens(_current_item()).size():
			var blank: Label = UIKit.body_label("____", 22, true)
			blank.custom_minimum_size = Vector2(UIKit.px(88.0), UIKit.px(56.0))
			blank.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			blank.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(blank)
		return
	for position: int in _chosen.size():
		var tile: Button = _token_tile(_chosen[position], true, 21)
		tile.pressed.connect(_on_remove_token.bind(position))
		row.add_child(tile)


func _refresh_tray(row: HFlowContainer) -> void:
	for child: Node in row.get_children():
		row.remove_child(child)
		child.queue_free()
	var available: PackedStringArray = PackedStringArray()
	for token: String in _tray:
		if not _chosen.has(token):
			available.append(token)
	for token: String in available:
		var tile: Button = _token_tile(token, false, 20)
		tile.pressed.connect(_on_add_token.bind(token))
		row.add_child(tile)


## Sentence words are short, so the shared 230px answer card is far wider than needed and
## stops eight of them fitting on a row. These are sized so the longest token list in the
## shipped content (Day 7, eight words) still fits on one row at 1280x720.
func _token_tile(word: String, placed: bool, font_size: int) -> Button:
	var tile: Button = UIKit.answer_card(word, placed, font_size)
	tile.custom_minimum_size = Vector2(UIKit.px(126.0), UIKit.px(72.0))
	tile.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return tile


func _on_add_token(token: String) -> void:
	if _answered_current:
		return
	_chosen.append(token)
	_refresh_token_rows()


func _on_remove_token(position: int) -> void:
	if _answered_current:
		return
	if position < 0 or position >= _chosen.size():
		return
	_chosen.remove_at(position)
	_refresh_token_rows()


func _refresh_token_rows() -> void:
	var answer_row: HFlowContainer = _body.get_node_or_null("AnswerRow") as HFlowContainer
	var tray_row: HFlowContainer = _body.get_node_or_null("TrayRow") as HFlowContainer
	if answer_row != null:
		_refresh_answer_row(answer_row)
	if tray_row != null:
		_refresh_tray(tray_row)


func _on_clear_tokens() -> void:
	if _answered_current:
		return
	_chosen = PackedStringArray()
	_render_ordering()


# --- cluster sort -------------------------------------------------------------

## Cluster sort.
##
## Laid out as "pick a word, then tap its basket". The original version repeated every
## tray word inside every basket row, which built a 6x6 button matrix that overflowed the
## card horizontally and pushed the last baskets below the fold. This version shows the
## unplaced words once and fills the baskets as they are assigned, so the mechanic stays
## fully tap-to-place and fits without scrolling at both target resolutions.
func _render_cluster_sort() -> void:
	var sorter := _activity as ClusterSortActivity
	var buckets: PackedStringArray = sorter.buckets(_current_item())
	_tray = sorter.tokens(_current_item())
	_picked_word = ""

	_prompt_label = UIKit.title_label(_activity.prompt(_current_item()), 22, UITheme.COLOR_TEXT_DARK)
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.add_child(_prompt_label)

	var how: Label = UIKit.body_label("TAP A WORD, THEN TAP ITS SOUND BASKET", 15, true)
	how.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.add_child(how)

	var loose: Array[String] = []
	for word: String in _tray:
		if _assigned_bucket(word) == "":
			loose.append(word)

	if loose.is_empty():
		var done_row: HBoxContainer = HBoxContainer.new()
		done_row.alignment = BoxContainer.ALIGNMENT_CENTER
		_body.add_child(done_row)
		var done: Label = UIKit.body_label("Every word is in a basket. Tap CHECK when you are ready.", 17, true)
		done.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		done_row.add_child(done)
	else:
		var tray_row: HBoxContainer = HBoxContainer.new()
		tray_row.alignment = BoxContainer.ALIGNMENT_CENTER
		tray_row.add_theme_constant_override("separation", int(UIKit.px(6)))
		_body.add_child(tray_row)
		var slot: float = (CLUSTER_BODY_WIDTH - UIKit.px(6.0) * float(loose.size() - 1)) / float(loose.size())
		for word: String in loose:
			var tile: Button = _cluster_tile(word, _picked_word == word, slot, UIKit.px(66.0), 22)
			tile.pressed.connect(_on_pick_cluster_word.bind(word))
			tray_row.add_child(tile)

	# Three columns keeps six baskets at two rows. At two columns the basket block was
	# 232px tall, which pushed the whole body past the card and shoved the HINT/CHECK
	# footer off the bottom of a 720px screen.
	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", int(UIKit.px(8)))
	grid.add_theme_constant_override("v_separation", int(UIKit.px(8)))
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(grid)

	for bucket: String in buckets:
		grid.add_child(_cluster_basket(bucket))

	var controls: HBoxContainer = HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	_body.add_child(controls)
	var reset: Button = UIKit.button("RESET SORTS", false, Vector2(170, 56), 16)
	reset.pressed.connect(_on_render_cluster_sort)
	controls.add_child(reset)


## One basket: its sound label plus the words already filed under it.
##
## The cell is a Button rather than a PanelContainer so the whole basket is a tap target.
## It is inert until a word is picked up, which is what keeps a stray tap from being
## silently scored as a wrong answer.
func _cluster_basket(bucket: String) -> Button:
	# Named ui_theme, not theme: a local `theme` shadows Control.theme.
	var ui_theme: UITheme = UITheme.new()
	var cell: Button = Button.new()
	cell.focus_mode = Control.FOCUS_NONE
	cell.clip_text = false
	cell.custom_minimum_size = Vector2(0.0, UIKit.px(72.0))
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var normal: StyleBoxFlat = ui_theme.stylebox_chip.duplicate() as StyleBoxFlat
	var hover: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	hover.bg_color = normal.bg_color.lightened(0.14)
	var pressed: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	pressed.bg_color = normal.bg_color.darkened(0.16)
	var armed: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	armed.border_color = UITheme.COLOR_TAN_SECONDARY
	armed.border_width_left = 3
	armed.border_width_right = 3
	armed.border_width_top = 3
	armed.border_width_bottom = 3
	cell.add_theme_stylebox_override("normal", normal)
	cell.add_theme_stylebox_override("hover", hover)
	cell.add_theme_stylebox_override("pressed", pressed)
	# A held basket is both hovered and pressed; without this override the engine default
	# box painted itself over the chip for the whole tap.
	cell.add_theme_stylebox_override("hover_pressed", pressed)
	cell.add_theme_stylebox_override("focus", armed if _picked_word != "" else normal)
	cell.add_theme_stylebox_override("disabled", normal)
	if _picked_word != "":
		cell.add_theme_stylebox_override("normal", armed)
	cell.pressed.connect(_on_file_cluster_word.bind(bucket))
	# Press scale and hover ring only. No keyboard focus ring: a basket is a touch-first
	# target inside a mechanic that already marks the armed state with its own border.
	PressFeedback.attach(cell, -1, false)

	var box: VBoxContainer = VBoxContainer.new()
	UIKit.full_rect(box)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", int(UIKit.px(2)))
	cell.add_child(box)

	var tag: Label = UIKit.title_label(bucket, 20, UITheme.COLOR_TEXT_LIGHT)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(tag)

	var placed: Array[String] = []
	for word: String in _tray:
		if _assigned_bucket(word) == bucket:
			placed.append(word)

	var slot: float = (CLUSTER_BODY_WIDTH - UIKit.px(16.0)) / 3.0 - UIKit.px(24.0)
	var chip_w: float = minf(UIKit.px(104.0), slot)
	if placed.is_empty():
		# Light text: the basket is a dark chip, and body_label(dark) here was
		# near-invisible grey-on-brown.
		var empty: Label = UIKit.body_label("empty", 14, false)
		empty.add_theme_color_override("font_color", UITheme.COLOR_TEXT_MUTED)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(empty)
	else:
		var flow: HFlowContainer = HFlowContainer.new()
		flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		flow.add_theme_constant_override("h_separation", int(UIKit.px(4)))
		flow.add_theme_constant_override("v_separation", int(UIKit.px(4)))
		box.add_child(flow)
		for word: String in placed:
			var chip: Button = _cluster_tile(word, false, chip_w, UIKit.px(30.0), 14)
			chip.tooltip_text = "Tap to send %s back to the tray" % word
			chip.pressed.connect(_on_unassign_cluster_word.bind(word))
			flow.add_child(chip)
	return cell


## Compact chunky button used for tray words and filed chips.
func _cluster_tile(word: String, active: bool, width: float, height: float, font_size: int) -> Button:
	var tile: Button = UIKit.answer_card(word, active, font_size)
	tile.custom_minimum_size = Vector2(width, height)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		if not tile.has_theme_stylebox_override(state):
			continue
		var box: StyleBoxFlat = tile.get_theme_stylebox(state) as StyleBoxFlat
		if box == null:
			continue
		var slim: StyleBoxFlat = box.duplicate() as StyleBoxFlat
		slim.content_margin_top = 4
		slim.content_margin_bottom = 4
		slim.content_margin_left = 6
		slim.content_margin_right = 6
		tile.add_theme_stylebox_override(state, slim)
	return tile


func _on_render_cluster_sort() -> void:
	_assignments.clear()
	_picked_word = ""
	_render_cluster_sort()


func _on_pick_cluster_word(word: String) -> void:
	if _answered_current:
		return
	_picked_word = "" if _picked_word == word else word
	_render_cluster_sort()


func _on_unassign_cluster_word(word: String) -> void:
	if _answered_current:
		return
	for entry: Dictionary in _assignments:
		if str(entry.get("word", "")) == word:
			_assignments.erase(entry)
			break
	_render_cluster_sort()


## Filing a word needs both a picked word and a basket, so an accidental tap on a
## basket with nothing held is a no-op rather than a silent wrong answer.
func _on_file_cluster_word(bucket: String) -> void:
	if _answered_current or _picked_word == "":
		return
	_on_assign(_picked_word, bucket)


func _on_assign(word: String, bucket: String) -> void:
	if _answered_current:
		return
	for entry: Dictionary in _assignments:
		if str(entry.get("word", "")) == word:
			_assignments.erase(entry)
			break
	_assignments.append({"word": word, "bucket": bucket})
	_picked_word = ""
	_render_cluster_sort()


func _assigned_bucket(word: String) -> String:
	for entry: Dictionary in _assignments:
		if str(entry.get("word", "")) == word:
			return str(entry.get("bucket", ""))
	return ""


# --- answering ----------------------------------------------------------------

func _on_submit() -> void:
	if _answered_current:
		return

	# Choice-based mechanics now confirm with CHECK, matching the picture-matching flow.
	if not _answer_buttons.is_empty():
		if _selected.is_empty():
			_feedback.text = "Tap a word first, then press CHECK."
			_feedback.add_theme_color_override("font_color", UITheme.COLOR_FEEDBACK_RETRY)
			return
		_submit(_selected)
		return

	var submission: Variant = _assignments if _activity is ClusterSortActivity else _chosen
	if typeof(submission) == TYPE_PACKED_STRING_ARRAY and (submission as PackedStringArray).is_empty():
		_feedback.text = "Tap the word cards first, then press CHECK."
		return
	if typeof(submission) == TYPE_ARRAY and (submission as Array).is_empty():
		_feedback.text = "Put each word into a basket first."
		return
	_submit(submission)


func _submit(submission: Variant) -> void:
	if _answered_current:
		return
	var item: Dictionary = _current_item()
	var correct: bool = _activity.check(item, submission)
	if correct:
		_answered_current = true
		_correct += 1
		_score_label.text = "Score %d" % _correct
		_feedback.text = _activity.success_feedback(item)
		_feedback.add_theme_color_override("font_color", UITheme.COLOR_FEEDBACK_GOOD)
		_lock_stage(true)
		_submit_button.visible = false
		_hint_button.visible = false
		_next_button = UIKit.button("NEXT", true, Vector2(200, 80), 22)
		_next_button.pressed.connect(_advance)
		_submit_button.get_parent().add_child(_next_button)
	else:
		# Gentle retry: the question and its controls all stay on screen and nothing is
		# deducted, so a wrong tap is never a punishment.
		_feedback.text = _activity.retry_feedback(item)
		_feedback.add_theme_color_override("font_color", UITheme.COLOR_FEEDBACK_RETRY)


func _lock_stage(locked: bool) -> void:
	for child: Node in _body.get_children():
		_lock_buttons(child, locked)


func _lock_buttons(node: Node, locked: bool) -> void:
	if node is Button:
		(node as Button).disabled = locked
	for child: Node in node.get_children():
		_lock_buttons(child, locked)


func _on_hint() -> void:
	if _answered_current:
		return
	_hint_used[str(_current_item().get("id", ""))] = true
	_hint_button.visible = false
	_feedback.text = _activity.hint(_current_item())
	_feedback.add_theme_color_override("font_color", UITheme.COLOR_TEXT_DARK)


func _advance() -> void:
	if _next_button != null:
		_next_button.queue_free()
		_next_button = null
	if _index + 1 < _session.item_count():
		_index += 1
		_render_item()
		return
	_finish()


func _finish() -> void:
	var total: int = _session.item_count()
	var merged: Dictionary = GameState.record_attempt(_entry.id, _correct, total)
	var placeholders: int = _session.placeholder_count()
	var notice: String = ""
	if placeholders > 0:
		notice = "Teacher note: %d item(s) here are placeholder content awaiting review." % placeholders

	LEVEL_COMPLETE_SCRIPT.last_result = {
		"location_id": _entry.id,
		"correct": _correct,
		"total": total,
		"stars": int(merged.get("best_stars", 0)),
		"journey_complete": GameState.is_journey_complete(),
		"placeholder_notice": notice,
	}
	SceneRouter.goto_scene(COMPLETE_SCENE)


func _on_quit() -> void:
	# Quitting mid-mission records nothing, so a half-played session can never unlock a
	# location or inflate a best score.
	GameState.active_session_id = ""
	SceneRouter.goto_scene(MAP_SCENE)
