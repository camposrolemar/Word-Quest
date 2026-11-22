extends Control
## Mission overview shown before a location's activity starts.
##
## Presentation layer. It reports what the learner is about to play and their existing
## best result, then hands off to the activity engine. The lock decision is delegated to
## ProgressionService, so arriving here with a forged session id cannot start a locked
## location.
##
## LAYOUT. Three bands inside one column, top to bottom:
##   1. a centred cream sign carrying the place name and its three earned stars,
##   2. the place's own illustration beside the mission briefing,
##   3. the two action buttons.
##
## The previous version stacked a full-bleed sign and a full-bleed briefing over a plain
## backdrop. Both were wider than they were tall, so the briefing's four lines of copy were
## stretched across 1200px with nothing separating them, and the sign was a thin plank whose
## 48px carved rim sat under a 42px title. Every panel here now uses the shared cream
## surface, whose content margins are the real padding rather than a clearance for painted
## art, and the briefing is a two-column block so the copy has a readable measure.

const MAP_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const ACTIVITY_SCENE: String = "res://scenes/gameplay/ActivitySession.tscn"
const WORD_TRAIL_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"

const ACTIVITY_LABELS: Dictionary = {
	"picture_match": "Picture and Word Matching",
	"sequence": "The Safe Road Word Trail",
	"sentence_challenge": "The Kindness Words at Church",
	"meaning_match": "Return-the-Purse Mission",
	"word_hunt": "Word Hunt",
	"odd_one_out": "Sorting and Odd One Out",
	"sentence_build": "Sentence Construction",
	"mixed_review": "Final Review",
}

## Size of the place illustration panel, in design pixels.
const ART_PANEL: float = 268.0

var _progression: ProgressionService = null
var _entry: Location = null
var _unlocked: bool = true


func _ready() -> void:
	_progression = GameState.progression()
	UIKit.fill(self)
	UIKit.begin_for(self)
	add_child(UIKit.scene_backdrop())

	var requested: String = GameState.active_session_id
	_entry = _progression.find(requested) if requested != "" else null
	if _entry == null:
		_build_unknown()
		return

	# Authoritative gate, repeated here because a session can be launched directly.
	_unlocked = _progression.can_start_session(_entry.id, GameState.unlocked_locations)

	var margin: MarginContainer = MarginContainer.new()
	UIKit.full_rect(margin)
	margin.add_theme_constant_override("margin_left", int(UIKit.px(26.0)))
	margin.add_theme_constant_override("margin_right", int(UIKit.px(26.0)))
	# A deeper bottom margin than the sides: the action row used to sit against the
	# screen edge, which read as "about to fall off".
	margin.add_theme_constant_override("margin_top", int(UIKit.px(18.0)))
	margin.add_theme_constant_override("margin_bottom", int(UIKit.px(26.0)))
	add_child(margin)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(UIKit.px(14.0)))
	scroll.add_child(column)

	column.add_child(UIKit.spacer(0.0, true))
	column.add_child(_build_sign())
	column.add_child(_build_body())
	column.add_child(UIKit.spacer(0.0, true))
	column.add_child(_build_actions())


# --- band 1: the name sign ------------------------------------------------------

## Centred sign panel: place name on the left, the three earned stars on the right.
##
## Centred in a shrinking HBox rather than stretched by the column, so the panel hugs its
## two short pieces of content instead of spanning the whole screen as a thin ribbon.
func _build_sign() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(UIKit.px(26.0)))

	var board: PanelContainer = PanelContainer.new()
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box: StyleBoxFlat = ArtLibrary.sign_box()
	# Roomier than sign_box()'s default: the 44pt name and the star row need a sign with
	# real presence, and these margins are the padding the old 9-slice rim used to fake.
	box.content_margin_left = UIKit.px(40.0)
	box.content_margin_right = UIKit.px(40.0)
	box.content_margin_top = UIKit.px(24.0)
	box.content_margin_bottom = UIKit.px(24.0)
	board.add_theme_stylebox_override("panel", box)
	board.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.add_child(board)

	var inner: HBoxContainer = HBoxContainer.new()
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_theme_constant_override("separation", int(UIKit.px(26.0)))
	inner.alignment = BoxContainer.ALIGNMENT_CENTER
	board.add_child(inner)

	var name_label: Label = UIKit.display_label(_entry.display_name.to_upper(), 44, UITheme.COLOR_TEXT_DARK)
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.custom_minimum_size = Vector2(0.0, UIKit.px(56.0))
	inner.add_child(name_label)

	# A thin upright divider, so the rating reads as its own field rather than trailing the
	# title. Decorative, and sized from the row rather than the sign.
	var rule: ColorRect = ColorRect.new()
	rule.color = Color(0.42, 0.28, 0.14, 0.55)
	rule.custom_minimum_size = Vector2(UIKit.px(4.0), UIKit.px(52.0))
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(rule)

	var rating: VBoxContainer = VBoxContainer.new()
	rating.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rating.add_theme_constant_override("separation", int(UIKit.px(2.0)))
	rating.alignment = BoxContainer.ALIGNMENT_CENTER
	rating.custom_minimum_size = Vector2(UIKit.px(150.0), 0.0)
	inner.add_child(rating)

	var caption: Label = UIKit.body_medium_label("BEST SCORE", 14, true)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rating.add_child(caption)
	rating.add_child(UIKit.star_row(GameState.best_stars(_entry.id), 3, 34))
	return row


# --- band 2: place illustration + mission briefing ------------------------------

## Two columns: the place's own artwork, then the briefing. Keeping the copy in a
## column roughly half the screen width gives it a readable measure instead of one very
## long line, and the illustration gives the screen something to look at.
func _build_body() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", int(UIKit.px(16.0)))
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	row.add_child(_build_art_panel())

	var briefing: PanelContainer = PanelContainer.new()
	briefing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var card: StyleBoxFlat = ArtLibrary.card_box()
	# Roomier than card_box()'s default: this is the screen's main reading surface, and
	# the margins are the padding the old 28px painted contour used to fake.
	card.content_margin_left = UIKit.px(34.0)
	card.content_margin_right = UIKit.px(34.0)
	card.content_margin_top = UIKit.px(24.0)
	card.content_margin_bottom = UIKit.px(24.0)
	briefing.add_theme_stylebox_override("panel", card)
	briefing.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	briefing.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(briefing)

	var body: VBoxContainer = VBoxContainer.new()
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_constant_override("separation", int(UIKit.px(10.0)))
	briefing.add_child(body)

	# 1. A small mission label, in its own chip so it never competes with the title.
	body.add_child(_eyebrow("DAY %d MISSION" % _entry.day_index))

	# 2. The prominent mission title.
	var title: Label = UIKit.display_label(
		str(ACTIVITY_LABELS.get(_entry.activity_type, _entry.activity_type)),
		30, UITheme.COLOR_TEXT_DARK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size = Vector2(UIKit.px(320.0), UIKit.px(40.0))
	body.add_child(title)

	# 3. The readable description, on its own line of the hierarchy.
	var instruction: Label = UIKit.body_regular_label(_entry.instruction, 19, true)
	instruction.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	instruction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	instruction.custom_minimum_size = Vector2(UIKit.px(320.0), UIKit.px(52.0))
	body.add_child(instruction)

	# 4. A separate status area: its own dark chip, clear of the divider below.
	body.add_child(_build_status())
	return row


## Small uppercase label in a tinted chip, used for the "Day N mission" eyebrow.
func _eyebrow(text: String) -> Control:
	var chip: PanelContainer = PanelContainer.new()
	var chip_box: StyleBoxFlat = StyleBoxFlat.new()
	chip_box.bg_color = Color(0.93, 0.85, 0.66)
	chip_box.set_border_width_all(3)
	chip_box.border_color = UITheme.COLOR_WOOD_DARKEST
	chip_box.set_corner_radius_all(int(UIKit.px(12.0)))
	chip_box.content_margin_left = UIKit.px(16.0)
	chip_box.content_margin_right = UIKit.px(16.0)
	chip_box.content_margin_top = UIKit.px(4.0)
	chip_box.content_margin_bottom = UIKit.px(4.0)
	chip.add_theme_stylebox_override("panel", chip_box)
	chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

	var label: Label = UIKit.display_label(text, 16, UITheme.COLOR_TEXT_DARK)
	label.custom_minimum_size = Vector2(0.0, UIKit.px(24.0))
	chip.add_child(label)
	return chip


## Real recorded results, or an honest "not played yet". Never a synthesised score.
func _build_status() -> Control:
	var chip: PanelContainer = PanelContainer.new()
	var chip_box: StyleBoxFlat = StyleBoxFlat.new()
	chip_box.bg_color = Color(0.24, 0.18, 0.11, 0.92)
	chip_box.set_corner_radius_all(int(UIKit.px(14.0)))
	chip_box.content_margin_left = UIKit.px(16.0)
	chip_box.content_margin_right = UIKit.px(16.0)
	chip_box.content_margin_top = UIKit.px(8.0)
	chip_box.content_margin_bottom = UIKit.px(8.0)
	chip.add_theme_stylebox_override("panel", chip_box)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UIKit.px(10.0)))
	chip.add_child(row)

	var best_correct: int = GameState.best_correct(_entry.id)
	var best_total: int = GameState.best_total(_entry.id)
	var text: String = "Not played yet"
	if GameState.is_mission_completed(_entry.id):
		text = "Played %d time(s)  -  best %s" % [
			GameState.attempts_for(_entry.id),
			("%d of %d correct (%d%%)" % [best_correct, best_total, GameState.best_percent(_entry.id)]) \
				if best_total > 0 else "score not recorded in an older save",
		]

	var icon: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_STAR if GameState.is_mission_completed(_entry.id) else ArtLibrary.UI_PADLOCK,
		Vector2(UIKit.px(24.0), UIKit.px(24.0)))
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)

	var label: Label = UIKit.body_medium_label(text, 17, false)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# Left-aligned so a long score stays one tidy line next to its icon. The default is
	# centred, which wrapped "best 5 of 5 correct (100%)" into a ragged second line.
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	# EXPAND_FILL, not the default FILL: a BoxContainer only hands out its spare width to
	# children carrying the EXPAND bit, so without this the label stayed at its 300px
	# minimum and wrapped even though the chip had 800px of room.
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(UIKit.px(300.0), UIKit.px(28.0))
	row.add_child(label)
	return chip


## The place's own illustration in a cream frame: approved artwork that tells the learner
## where they are before they commit to the activity.
func _build_art_panel() -> Control:
	var frame: PanelContainer = UIKit.picture_frame()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.custom_minimum_size = Vector2(UIKit.px(ART_PANEL), UIKit.px(ART_PANEL))

	var art: Texture2D = ArtLibrary.location(_entry.id)
	if art == null:
		# Never a blank frame: an empty panel would hide a content bug behind a
		# rendering bug. The chip stands in and says which place is missing.
		var missing: Label = UIKit.body_label(_entry.display_name.to_upper(), 18, true)
		missing.custom_minimum_size = Vector2(UIKit.px(ART_PANEL - 40.0), UIKit.px(ART_PANEL - 40.0))
		missing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		frame.add_child(missing)
		return frame

	var picture: TextureRect = TextureRect.new()
	picture.texture = art
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	# KEEP_ASPECT_CENTERED, never STRETCH: the location art is drawn at its own proportions
	# and squashing it would distort the building and the characters in it.
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(UIKit.px(ART_PANEL - 40.0), UIKit.px(ART_PANEL - 40.0))
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(picture)
	return frame


# --- band 3: actions -----------------------------------------------------------

func _build_actions() -> Control:
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", int(UIKit.px(20.0)))

	var back: Button = UIKit.button("BACK TO MAP", false, Vector2(268, 88), 21)
	back.pressed.connect(func() -> void: SceneRouter.goto_scene(MAP_SCENE))
	buttons.add_child(back)

	if _unlocked:
		var play: Button = UIKit.button("PLAY MISSION", true, Vector2(300, 88), 22)
		play.pressed.connect(_on_play)
		buttons.add_child(play)
	else:
		var locked_row: HBoxContainer = HBoxContainer.new()
		locked_row.add_theme_constant_override("separation", int(UIKit.px(10.0)))
		var padlock: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_PADLOCK, Vector2(UIKit.px(30.0), UIKit.px(30.0)))
		padlock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		locked_row.add_child(padlock)
		# Directly over the illustrated backdrop, not on a cream card: light ink with the
		# dark contour title_label gives it, which stays legible over any part of the art.
		var why: Label = UIKit.body_medium_label(_progression.access_message(_entry.id, GameState.unlocked_locations), 17, false)
		why.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		why.custom_minimum_size = Vector2(UIKit.px(260.0), UIKit.px(60.0))
		locked_row.add_child(why)
		buttons.add_child(locked_row)
	return buttons


func _build_unknown() -> void:
	var column: VBoxContainer = VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	UIKit.full_rect(column)
	column.add_theme_constant_override("separation", int(UIKit.px(16.0)))
	add_child(column)

	# Directly over the illustrated backdrop: light ink with a dark contour, as on the
	# approved TitleScreen, rather than the flat dark ink used on cream cards.
	column.add_child(UIKit.display_label("NO MISSION SELECTED", 40))
	column.add_child(UIKit.body_regular_label("Head back to the village map and walk to a place.", 20))
	var back: Button = UIKit.button("BACK TO MAP", true, Vector2(280, 88), 20)
	back.pressed.connect(func() -> void: SceneRouter.goto_scene(MAP_SCENE))
	column.add_child(back)


func _on_play() -> void:
	if _entry == null or not _unlocked:
		return
	if _entry.id == "home":
		SceneRouter.goto_scene("res://scenes/ui/HomeWordCorner.tscn")
		return
	# Road, Church and Sari-Sari Store are the four-step Word Trail sessions. The destination
	# is handed over through the screen's documented static entry contract, because
	# SceneRouter replaces the whole scene.
	if WordTrailContent.has_content(_entry.id):
		WordTrailSession.entry_location = _entry.id
		WordTrailSession.entry_view = "hub"
		if not SceneRouter.goto_scene(WORD_TRAIL_SCENE):
			WordTrailSession.entry_location = ""
			WordTrailSession.entry_view = "hub"
		return
	SceneRouter.goto_scene(ACTIVITY_SCENE)