class_name WordCornerPlay
extends Control
## Session 1 - HOME / Activity 4: PLAY (Home Word Hunt).
##
## Two parts of ten items each. Part 1 asks the learner to pick a requested target word from
## exactly two choices. Part 2 keeps the sentence "It is a bag." and asks the learner to find
## the requested word inside it; when that word is absent, the learner must use the separate
## word cards. All twenty items are supplied content and must not be reordered or reworded.
##
## This is a standalone production screen hosted by ActivityOverlay3D, mirroring the LEARN,
## EXPLORE and SIMULATE activities - including their live 3D HOME presentation
## (HomeWordCornerPresentation: the production Filipino house interior and Player3D girl
## in a dedicated SubViewport) dressed with PLAY-only Word Corner props (sign, bookshelf,
## framed bag picture, word-card stands). Results live in `home_word_corner["step4_play"]`
## so they never overwrite the legacy in-hub step4 record or the other three activities.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")

const HUB_SCENE: String = "res://scenes/ui/HomeWordCorner.tscn"
const HomePresentation = preload("res://scripts/ui/components/home_word_corner_presentation.gd")
const ART_BAG: Texture2D = preload("res://assets/art/word_corner/bag_picture.svg")
const ART_BAG_HERE: Texture2D = preload("res://assets/art/word_corner/bag_here_picture.svg")
const ART_CHILD_ROOM: Texture2D = preload("res://assets/art/word_corner/child_room_picture.svg")

const TARGETS: Array[String] = ["the", "a", "to", "is", "it"]

## Each picture clue illustrates an example sentence that really contains the requested
## word. "the" and "to" are absent from the fixed Part 2 sentence, so a bag alone would not
## help a learner find them; their clues use the approved example sentences instead.
const PICTURES: Dictionary = {
	"bag": ART_BAG,
	"bag_here": ART_BAG_HERE,
	"child_room": ART_CHILD_ROOM,
}
## Neutral picture labels: no caption may contain any of the five target words,
## or the printed caption would reveal the answer before the learner listens.
const PICTURE_CAPTIONS: Dictionary = {
	"bag": "school bag",
	"bag_here": "my bag",
	"child_room": "my room",
}
## PLAY-specific WordClue3D framing overrides [camera_pos, target, model_yaw]:
## bag shows its front pocket/buckle side (+Z local, yaw 0) at preset distance
## so the whole model fits; bag_here tightens on the backpack with the pin kept
## in frame; child_room reframes toward the boy and door. The shared
## WordClue3D presets used by LEARN/SIMULATE are untouched.
const CLUE_CAMERAS: Dictionary = {
	"bag": [Vector3(0.30, 0.32, 1.62), Vector3.ZERO, 0.0],
	"bag_here": [Vector3(0.26, 0.34, 1.55), Vector3(0.0, 0.02, 0.0), 0.0],
	"child_room": [Vector3(0.40, 0.26, 0.44), Vector3(0.22, -0.06, -0.20), 0.0],
}
const SENTENCE: String = "It is a bag."

## Exact client sequence. The answer is the requested target, never a button position.
const PART1: Array = [
	{"target": "the", "choices": ["the", "a"]},
	{"target": "a", "choices": ["to", "a"]},
	{"target": "to", "choices": ["to", "it"]},
	{"target": "is", "choices": ["the", "is"]},
	{"target": "it", "choices": ["it", "a"]},
	{"target": "the", "choices": ["to", "the"]},
	{"target": "is", "choices": ["is", "it"]},
	{"target": "a", "choices": ["a", "the"]},
	{"target": "it", "choices": ["to", "it"]},
	{"target": "to", "choices": ["to", "is"]},
]

const PART2: Array = [
	{"target": "it", "in_sentence": true},
	{"target": "is", "in_sentence": true},
	{"target": "a", "in_sentence": true},
	{"target": "the", "in_sentence": false},
	{"target": "to", "in_sentence": false},
	{"target": "it", "in_sentence": true},
	{"target": "a", "in_sentence": true},
	{"target": "is", "in_sentence": true},
	{"target": "the", "in_sentence": false},
	{"target": "to", "in_sentence": false},
]

const INTRO_STEPS: Array[String] = [
	"Welcome to Home Word Hunt!",
	"Listen carefully.",
	"Find the five special words.",
	"Look at the sentence and find the words.",
	"Do your best and have fun!",
]
const PART2_INSTRUCTION: String = (
	"Look at the sentence and tap the requested word. "
	+ "If the word is not in the sentence, find it on the separate word cards.")
const ABSENT_DIRECTION: String = (
	"This word is not in the sentence. Tap it on the word cards below.")

const DESTINATION_TEXT: String = "DESTINATION: HOME"
const HOME_TEXT: String = "BACK"
const WELCOME_TEXT: String = "Hello, Grade 3 learners! Let's play a word-matching game!"
const GUIDE_CORRECT_TEXT: String = "Great job! Well done!"
const GUIDE_WRONG_TEXT: String = "Good try! Listen again."
const FALLBACK_NAME: String = "Learner"

const INK: Color = Color(0.18, 0.12, 0.07)
const CREAM: Color = Color(1.0, 0.98, 0.92)
const WOOD: Color = Color(0.66, 0.44, 0.24)
const WOOD_DARK: Color = Color(0.27, 0.15, 0.07)
const BLUE: Color = Color(0.17, 0.46, 0.82)
const GREEN: Color = Color(0.20, 0.58, 0.30)
const RED: Color = Color(0.72, 0.26, 0.24)
const GOLD: Color = Color(1.0, 0.94, 0.72)
const GOLD_EDGE: Color = Color(0.82, 0.56, 0.12)
const CHOICE_COLOR: Color = Color(1.0, 0.96, 0.84)

## Test hooks: keep navigation inside the harness and make timing deterministic.
static var suppress_navigation: bool = false

## Public state for regression tests.
var item_index: int = 0
var score: int = 0
var missed: Array[String] = []
var answered: bool = false
var tried: bool = false
var completed: bool = false
var show_intro: bool = true
var hint_shown: bool = false
var completion_recorded: bool = false
var home_press_count: int = 0
var last_listen_request: String = ""
var last_listen_ok: bool = false
var last_tapped: String = ""
var next_press_count: int = 0
var completed_items: int = 0
var first_attempt_errors: int = 0
## Post-completion REVIEW / missed-only PRACTICE state. Practice never touches
## score, completed_items, first_attempt_errors, missed, or any saved record.
var _show_review: bool = false
var _practice_mode: bool = false
var _practice_words: Array[String] = []
var _practice_index: int = 0
var _practice_answered: bool = false
var _practice_done: bool = false

var _generation: int = 0
## Persistent live 3D HOME backdrop (shared with LEARN/EXPLORE/SIMULATE), built once
## in _ready and spared by every _rebuild; only the Word Corner props added to its
## home_root are PLAY-local scenery.
var _presentation: HomeWordCornerPresentation = null
var _corner_sign_label: Label3D = null
var _score_label: Label = null
var _status_label: Label = null
var _status_is_listening: bool = false
var _welcome_label: Label = null
var _feedback_label: Label = null
var _hint_panel: PanelContainer = null
var _choice_buttons: Array[Button] = []

## Score is written once per completed run, no matter how often NEXT or HOME is pressed.
func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	# Live 3D HOME backdrop, built ONCE as the first child behind the 2D page (same
	# contract as LEARN/EXPLORE/SIMULATE). _rebuild() on resize/item change spares it,
	# so the production house, girl rig and Word Corner props are never rebuilt in play.
	_presentation = HomePresentation.new()
	_presentation.name = "HomePresentation"
	add_child(_presentation)
	_presentation.build()
	_add_word_corner_props()
	_rebuild()
	call_deferred("_autoplay_intro")


# -----------------------------------------------------------------------------
# Word Corner props (PLAY-only scenery inside the shared presentation copy)
# -----------------------------------------------------------------------------
#
# Pure BoxMesh/Label3D dressing parented under the presentation's home_root in the
# SW sala band the camera sees (sofa 5.85,5.2 / coffee table 7.15,5.1, floor y=0.20).
# No colliders, no shadows, new materials only - the village house, the other HOME
# activities and navigation all keep their production state untouched.

func _add_word_corner_props() -> void:
	if _presentation == null or _presentation.home_root == null:
		return
	var props: Node3D = Node3D.new()
	props.name = "WordCornerProps"
	_presentation.home_root.add_child(props)
	_add_corner_sign(props)
	_add_bookshelf(props)
	_add_framed_bag(props)
	_add_word_stands(props)
	_add_target_wall_cards(props)
	_add_study_shelf(props)


func _prop_mat(colour: Color) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.roughness = 0.85
	return mat


func _prop_box(parent: Node, node_name: String, pos: Vector3, box_size: Vector3,
		colour: Color) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = box_size
	mi.mesh = mesh
	mi.material_override = _prop_mat(colour)
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _prop_label(parent: Node, node_name: String, text: String, pos: Vector3, rot_y: float,
		font_size: int, pixel_size: float) -> Label3D:
	var label: Label3D = Label3D.new()
	label.name = node_name
	label.text = text
	label.font_size = font_size
	label.pixel_size = pixel_size
	label.modulate = Color(1.0, 0.95, 0.80)
	label.outline_modulate = Color(0.30, 0.17, 0.06)
	label.outline_size = 10
	label.position = pos
	label.rotation.y = rot_y
	label.no_depth_test = false
	parent.add_child(label)
	return label


## Wooden "<Learner>'s Word Corner" sign on the west wall above the sofa back.
## Enlarged and shifted north so the framed bag picture clears it (no overlap).
func _add_corner_sign(parent: Node) -> void:
	_prop_box(parent, "CornerSignBoard", Vector3(5.30, 2.12, 5.15),
		Vector3(0.06, 0.40, 2.05), Color(0.55, 0.36, 0.20))
	_corner_sign_label = _prop_label(parent, "CornerSignText",
		"%s's Word Corner" % _learner_display_name(),
		Vector3(5.36, 2.06, 5.15), PI * 0.5, 96, 0.0015)


## Small bookshelf against the west wall (north section) with colourful book rows.
func _add_bookshelf(parent: Node) -> void:
	var shelf: Node3D = Node3D.new()
	shelf.name = "Bookshelf"
	parent.add_child(shelf)
	var wood: Color = Color(0.52, 0.34, 0.20)
	var wood_dark: Color = Color(0.40, 0.25, 0.14)
	var floor_y: float = 0.20
	_prop_box(shelf, "ShelfBack", Vector3(5.28, floor_y + 0.78, 2.55),
		Vector3(0.04, 1.56, 1.32), wood_dark)
	for side_z: float in [1.94, 3.16]:
		_prop_box(shelf, "ShelfSide", Vector3(5.44, floor_y + 0.78, side_z),
			Vector3(0.34, 1.56, 0.05), wood)
	var shelf_tops: Array[float] = [floor_y + 0.04, floor_y + 0.52, floor_y + 1.00, floor_y + 1.52]
	for top_y: float in shelf_tops:
		_prop_box(shelf, "ShelfBoard", Vector3(5.44, top_y - 0.02, 2.55),
			Vector3(0.30, 0.04, 1.26), wood)
	var book_colours: Array[Color] = [
		Color(0.78, 0.30, 0.24), Color(0.25, 0.48, 0.78), Color(0.30, 0.62, 0.34),
		Color(0.92, 0.70, 0.24), Color(0.84, 0.48, 0.24), Color(0.30, 0.64, 0.66),
	]
	var book_index: int = 0
	# Rows sit on the two upper boards - the lower boards hide behind the panels.
	for row: int in [2, 3]:
		var base_y: float = shelf_tops[row] + 0.0
		var z: float = 2.02
		while z < 3.02:
			var h: float = 0.30 + 0.03 * float((book_index * 7) % 3)
			var colour: Color = book_colours[book_index % book_colours.size()]
			_prop_box(shelf, "ShelfBook", Vector3(5.43, base_y + h * 0.5, z),
				Vector3(0.19, h, 0.045), colour)
			z += 0.058
			book_index += 1


## Framed bag illustration on the west wall south of the sign (Part 2 picture, in 3D).
## Kept clear of the sign board (sign ends at z 6.18; frame spans z 6.19..6.75).
func _add_framed_bag(parent: Node) -> void:
	_prop_box(parent, "BagFrame", Vector3(5.28, 1.80, 6.47),
		Vector3(0.05, 0.56, 0.56), Color(0.45, 0.29, 0.16))
	var picture: MeshInstance3D = MeshInstance3D.new()
	picture.name = "BagPictureFrame"
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.44, 0.44)
	picture.mesh = quad
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.99, 0.95)
	mat.albedo_texture = ART_BAG
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	picture.material_override = mat
	picture.position = Vector3(5.32, 1.80, 6.47)
	picture.rotation.y = PI * 0.5
	picture.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(picture)


## Two tilted word-card stands on the sofa back ("the" / "a"), yawed to face the
## presentation camera so they read in the free strip above the activity panel.
func _add_word_stands(parent: Node) -> void:
	var stand_words: Array[String] = ["the", "a"]
	var stand_zs: Array[float] = [4.70, 5.30]
	var stand_yaws: Array[float] = [2.02, 2.09]
	for index: int in stand_words.size():
		var stand: Node3D = Node3D.new()
		stand.name = "WordStand_%s" % stand_words[index]
		stand.position = Vector3(5.52, 1.10, stand_zs[index])
		stand.rotation.y = stand_yaws[index]
		parent.add_child(stand)
		var tilt: Node3D = Node3D.new()
		tilt.name = "Tilt"
		tilt.rotation.x = -0.25
		stand.add_child(tilt)
		_prop_box(tilt, "StandBoard", Vector3(0.0, 0.22, 0.0),
			Vector3(0.30, 0.44, 0.02), Color(0.96, 0.90, 0.76))
		_prop_label(tilt, "StandWord", stand_words[index],
			Vector3(0.0, 0.22, 0.02), 0.0, 64, 0.0018)


## Five colourful target-word wall cards above the bookshelf (the a to is it).
func _add_target_wall_cards(parent: Node) -> void:
	var card_colours: Array[Color] = [
		Color(0.98, 0.71, 0.79), Color(1.0, 0.88, 0.44), Color(0.56, 0.82, 1.0),
		Color(0.62, 0.90, 0.62), Color(0.78, 0.67, 1.0),
	]
	var card_zs: Array[float] = [3.05, 2.75, 2.45, 2.15, 1.85]
	for index: int in TARGETS.size():
		var card: MeshInstance3D = _prop_box(parent, "TargetCard_%s" % TARGETS[index],
			Vector3(5.26, 2.28, card_zs[index]), Vector3(0.03, 0.34, 0.26),
			card_colours[index % card_colours.size()])
		card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_prop_label(parent, "TargetCardWord_%s" % TARGETS[index], TARGETS[index],
			Vector3(5.29, 2.28, card_zs[index]), PI * 0.5, 64, 0.0016)


## Small west-wall study shelf with a book stack and pencil cup beside the sofa.
func _add_study_shelf(parent: Node) -> void:
	_prop_box(parent, "StudyShelfBoard", Vector3(5.34, 1.48, 4.08),
		Vector3(0.28, 0.04, 1.10), Color(0.52, 0.34, 0.20))
	var stack_colours: Array[Color] = [
		Color(0.78, 0.30, 0.24), Color(0.25, 0.48, 0.78), Color(0.92, 0.70, 0.24)]
	for index: int in stack_colours.size():
		_prop_box(parent, "StudyBook", Vector3(5.36, 1.52 + float(index) * 0.037, 3.78),
			Vector3(0.20, 0.035, 0.26), stack_colours[index])
	var cup: MeshInstance3D = MeshInstance3D.new()
	cup.name = "PencilCup"
	var cup_mesh: CylinderMesh = CylinderMesh.new()
	cup_mesh.top_radius = 0.035
	cup_mesh.bottom_radius = 0.030
	cup_mesh.height = 0.09
	cup_mesh.radial_segments = 12
	cup.mesh = cup_mesh
	cup.material_override = _prop_mat(Color(0.30, 0.64, 0.66))
	cup.position = Vector3(5.38, 1.55, 4.42)
	cup.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(cup)
	# Open book: two thin page boxes angled up from a centre spine.
	for side: int in [-1, 1]:
		var page: MeshInstance3D = _prop_box(parent, "OpenBookPage",
			Vector3(5.38, 1.54, 4.08 + float(side) * 0.055),
			Vector3(0.20, 0.012, 0.13), Color(0.98, 0.96, 0.88))
		page.rotation.x = float(side) * 0.30
	if not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)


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
	# Full-size layout needs ~860 logical px of column height; anything at or
	# below 900 must use the compact stack or the panel bottom clips off-screen.
	return not _portrait() and _layout_size().y <= 900.0


func _narrow_landscape() -> bool:
	return _compact_landscape() and _layout_size().x <= 900.0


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


func _lv(normal: float, compact: float, narrow: float) -> float:
	if _narrow_landscape():
		return narrow
	if _compact_landscape():
		return compact
	return normal


func _fs(desktop: int, mobile: int) -> int:
	var view: Vector2 = _layout_size()
	var width: float = view.x
	var base: int = desktop
	if width < 1100.0:
		base = (maxi(mobile, int(round(float(desktop) * 0.95)))
			if width >= 900.0 else mobile)
	if _compact_landscape():
		var ratio: float = clampf(view.y / 680.0, 0.66, 1.0)
		if _narrow_landscape():
			ratio *= 0.84
		return maxi(14, int(round(float(base) * ratio)))
	return base


func _clear() -> void:
	_generation += 1
	Session1Audio.stop_voice()
	for child: Node in get_children():
		if child == _presentation:
			continue
		remove_child(child)
		child.queue_free()
	_score_label = null
	_status_label = null
	_status_is_listening = false
	_welcome_label = null
	_feedback_label = null
	_hint_panel = null
	_choice_buttons.clear()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	_clear()
	var size: Vector2 = _layout_size()
	UIKit.begin(size)
	if _corner_sign_label != null and is_instance_valid(_corner_sign_label):
		_corner_sign_label.text = "%s's Word Corner" % _learner_display_name()
	if _presentation != null and is_instance_valid(_presentation) \
			and _presentation.guide_avatar != null \
			and is_instance_valid(_presentation.guide_avatar):
		_presentation.guide_avatar.visible = not _portrait()

	# The live 3D HOME presentation (first child, built in _ready) is the room; this
	# faint wash only softens it behind the cream panels.
	var wash: ColorRect = UIKit.rect(Color(1.0, 0.97, 0.90, 0.12))
	wash.name = "RoomWash"
	UIKit.full_rect(wash)
	add_child(wash)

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
	var side: float = UIKit.safe_inset(size.x, true)
	var vertical: float = UIKit.safe_inset(size.y, false)
	if _compact_landscape():
		vertical = minf(vertical, 18.0)
	page.add_theme_constant_override("margin_left", int(round(UIKit.px(side))))
	page.add_theme_constant_override("margin_right", int(round(UIKit.px(side))))
	page.add_theme_constant_override("margin_top", int(round(UIKit.px(vertical))))
	page.add_theme_constant_override("margin_bottom", int(round(UIKit.px(vertical))))
	scroll.add_child(page)

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "PageColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = (Control.SIZE_EXPAND_FILL if not _portrait()
		else Control.SIZE_SHRINK_BEGIN)
	column.add_theme_constant_override("separation", int(round(UIKit.px(0.0))))
	page.add_child(column)

	column.add_child(_build_top_row())
	# Small-height mode: decorative header (title sign + welcome bubble) yields
	# so primary controls keep full 88-physical-px floors without clipping.
	if not _small_physical():
		column.add_child(_build_header())
	var header_balance: Control = UIKit.spacer(0.0, true)
	header_balance.name = "HeaderBalance"
	column.add_child(header_balance)
	# Body row with a transparent left rail (LEARN/EXPLORE/SIMULATE pattern): the 3D
	# girl stands in this reserved foreground strip, clear of every panel. In
	# portrait the rail collapses and the panel takes the full width.
	var body_row: HBoxContainer = HBoxContainer.new()
	body_row.name = "BodyRow"
	body_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	column.add_child(body_row)
	var rail: Control = Control.new()
	rail.name = "GuideRail"
	rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rail.custom_minimum_size = Vector2(UIKit.px(_lv(215.0, 175.0, 150.0)), 0.0)
	rail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rail.visible = not _portrait()
	body_row.add_child(rail)
	var body_panel: Control
	if show_intro:
		body_panel = _build_intro()
	elif _practice_mode:
		body_panel = _build_missed_practice()
	elif completed and _show_review:
		body_panel = _build_missed_review()
	elif completed:
		body_panel = _build_completion()
	else:
		body_panel = _build_activity()
	body_row.add_child(body_panel)
	var floor_balance: Control = UIKit.spacer(0.0, true)
	floor_balance.name = "FloorBalance"
	column.add_child(floor_balance)


# -----------------------------------------------------------------------------
# Header
# -----------------------------------------------------------------------------

## The active learner's registered name (GameState.player_name, set on CharacterSelect),
## or the neutral fallback when no profile name exists. Same pattern as the LEARN,
## EXPLORE and SIMULATE siblings.
func _learner_display_name() -> String:
	var profile_name: String = GameState.player_name.strip_edges()
	if profile_name.is_empty():
		return FALLBACK_NAME
	return profile_name


func _build_top_row() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "TopRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(16.0))))

	var home_w: float = _lv(148.0, 120.0, 108.0)
	var home_h: float = _lv(88.0, 88.0, 88.0)
	var home: Button = _pill_button(HOME_TEXT, false, Vector2(home_w, home_h))
	if _compact_landscape():
		home.custom_minimum_size = Vector2(
			maxf(UIKit.px(home_w), 104.0), maxf(UIKit.px(home_h), _touch_floor()))
	if _small_physical():
		home.custom_minimum_size = Vector2(
			home.custom_minimum_size.x, UIKit.px(88.0))
	home.name = "HomeButton"
	home.pressed.connect(_on_home_pressed)
	row.add_child(home)

	var sign: PanelContainer = PanelContainer.new()
	sign.name = "DestinationSign"
	var wood: StyleBoxFlat = _flat_box(WOOD, 14)
	wood.set_border_width_all(maxi(3, int(round(UIKit.px(5.0)))))
	wood.border_color = WOOD_DARK
	wood.content_margin_left = UIKit.px(16.0)
	wood.content_margin_right = UIKit.px(16.0)
	wood.content_margin_top = UIKit.px(5.0)
	wood.content_margin_bottom = UIKit.px(6.0)
	sign.add_theme_stylebox_override("panel", wood)
	var sign_row: HBoxContainer = HBoxContainer.new()
	sign.add_child(sign_row)
	var house: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_ICON_HOME, Vector2(UIKit.px(24.0), UIKit.px(24.0)))
	house.modulate = Color(1.0, 0.92, 0.72)
	sign_row.add_child(house)
	var label: Label = UIKit.display_label(DESTINATION_TEXT, 18, CREAM)
	label.name = "DestinationLabel"
	label.add_theme_font_size_override("font_size", _fs(18, 18))
	label.add_theme_color_override("font_outline_color", WOOD_DARK)
	label.add_theme_constant_override("outline_size", maxi(2, int(round(UIKit.px(2.0)))))
	sign_row.add_child(label)
	row.add_child(sign)

	var spacer: Control = Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)

	return row


func _build_header() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "HeaderRow"
	var guide_slot: Control = Control.new()
	guide_slot.name = "GuideArea"
	guide_slot.custom_minimum_size = Vector2(
		UIKit.px(_lv(320.0, 250.0, 200.0)), UIKit.px(_lv(160.0, 112.0, 92.0)))
	guide_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(guide_slot)

	var centre: VBoxContainer = VBoxContainer.new()
	centre.name = "TitleCentre"
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centre.alignment = BoxContainer.ALIGNMENT_CENTER
	centre.add_theme_constant_override("separation",
		int(round(UIKit.px(_lv(3.0, 1.0, 1.0)))))
	row.add_child(centre)

	var sign_size: Vector2 = UIKit.svec(Vector2(
		_lv(300.0, 190.0, 165.0), _lv(158.0, 72.0, 64.0)))
	var sign: TextureRect = TextureRect.new()
	sign.name = "TitleSign"
	sign.texture = ArtLibrary.UI_LOGO_SIGN
	sign.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sign.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sign.custom_minimum_size = sign_size
	sign.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	centre.add_child(sign)
	# Dynamic brand: the active learner's registered name (GameState.player_name),
	# following the LEARN/EXPLORE/SIMULATE sibling pattern - the 3D wall sign matches.
	var title_text: String = "%s's Word Corner" % _learner_display_name()
	var hidden_title: Label = Label.new()
	hidden_title.name = "PlayerTitle"
	hidden_title.text = title_text
	hidden_title.visible = false
	sign.add_child(hidden_title)
	var inner: Rect2 = ArtLibrary.logo_inner_rect(Rect2(Vector2.ZERO, sign_size))
	var first: Label = UIKit.display_label("%s's" % _learner_display_name(), 22, Color(1.0, 0.95, 0.78))
	first.name = "TitleName"
	first.add_theme_font_size_override("font_size", _fs(24, 22))
	first.add_theme_color_override("font_outline_color", Color(0.24, 0.11, 0.04))
	first.add_theme_constant_override("outline_size", maxi(2, int(round(UIKit.px(3.0)))))
	first.position = Vector2(inner.position.x, inner.position.y)
	first.size = Vector2(inner.size.x, inner.size.y * 0.44)
	sign.add_child(first)
	var second: Label = UIKit.display_label("Word Corner", 22, Color(1.0, 0.95, 0.78))
	second.name = "TitleWords"
	second.add_theme_font_size_override("font_size", _fs(24, 22))
	second.add_theme_color_override("font_outline_color", Color(0.24, 0.11, 0.04))
	second.add_theme_constant_override("outline_size", maxi(2, int(round(UIKit.px(3.0)))))
	second.position = Vector2(inner.position.x, inner.position.y + inner.size.y * 0.48)
	second.size = Vector2(inner.size.x, inner.size.y * 0.46)
	sign.add_child(second)

	var play_chip: PanelContainer = PanelContainer.new()
	play_chip.name = "PlayBadge"
	play_chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var chip_box: StyleBoxFlat = _flat_box(Color(0.86, 0.97, 0.88), int(round(UIKit.px(14.0))))
	chip_box.set_border_width_all(maxi(2, int(round(UIKit.px(2.0)))))
	chip_box.border_color = GREEN
	chip_box.content_margin_left = UIKit.px(18.0)
	chip_box.content_margin_right = UIKit.px(18.0)
	chip_box.content_margin_top = UIKit.px(2.0)
	chip_box.content_margin_bottom = UIKit.px(2.0)
	play_chip.add_theme_stylebox_override("panel", chip_box)
	var play_label: Label = UIKit.display_label("PLAY", 18, GREEN)
	play_label.name = "PlayIdentity"
	play_label.add_theme_font_size_override("font_size", _fs(18, 18))
	play_label.add_theme_constant_override("outline_size", 0)
	play_chip.add_child(play_label)
	centre.add_child(play_chip)

	var words: PanelContainer = PanelContainer.new()
	words.name = "TargetWords"
	words.visible = not _compact_landscape()
	words.custom_minimum_size = Vector2(
		UIKit.px(_lv(410.0, 340.0, 300.0)), UIKit.px(_lv(30.0, 22.0, 18.0)))
	words.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var wb: StyleBoxFlat = _flat_box(Color(1.0, 0.97, 0.88), int(round(UIKit.px(10.0))))
	wb.set_border_width_all(maxi(1, int(round(UIKit.px(2.0)))))
	wb.border_color = Color(0.88, 0.62, 0.26)
	wb.content_margin_left = UIKit.px(8.0)
	wb.content_margin_right = UIKit.px(8.0)
	wb.content_margin_top = UIKit.px(1.0)
	wb.content_margin_bottom = UIKit.px(1.0)
	words.add_theme_stylebox_override("panel", wb)
	var word_row: HBoxContainer = HBoxContainer.new()
	word_row.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_child(word_row)
	var caption: Label = UIKit.body_medium_label("Target words:", 14, true)
	caption.add_theme_font_size_override("font_size", _fs(15, 16))
	caption.add_theme_color_override("font_color", Color(0.55, 0.32, 0.12))
	caption.add_theme_constant_override("outline_size", 0)
	word_row.add_child(caption)
	var list: Label = UIKit.display_label("the   a   to   is   it", 19, Color(0.72, 0.20, 0.20))
	list.name = "TargetWordList"
	list.add_theme_font_size_override("font_size", _fs(21, 20))
	word_row.add_child(list)
	centre.add_child(words)

	# No 2D guide figure: the production Player3D girl stands in this reserved slot
	# (GuideArea) in the live 3D HOME behind the page. The bubble below stays anchored
	# to the slot so her greeting (and correct/wrong reactions) keep a fixed rect.
	# A plain Panel keeps its offsets exactly, so changing the message can never resize or
	# reposition the bubble between gameplay states. The label is centred inside that fixed
	# rect and wraps within it.
	var bubble_w: float = _lv(190.0, 160.0, 140.0)
	var bubble_h: float = _lv(92.0, 78.0, 68.0)
	var bubble_top: float = _lv(6.0, 4.0, 2.0)
	var bubble: Panel = Panel.new()
	bubble.name = "WelcomeBubble"
	bubble.set_anchors_preset(Control.PRESET_TOP_LEFT)
	bubble.offset_left = UIKit.px(4.0)
	bubble.offset_right = UIKit.px(4.0 + bubble_w)
	bubble.offset_top = UIKit.px(bubble_top)
	bubble.offset_bottom = UIKit.px(bubble_top + bubble_h)
	var bb: StyleBoxFlat = _flat_box(CREAM, int(round(UIKit.px(14.0))))
	bb.set_border_width_all(maxi(2, int(round(UIKit.px(2.0)))))
	bb.border_color = Color(0.92, 0.66, 0.28)
	bubble.add_theme_stylebox_override("panel", bb)
	var bubble_text: Label = UIKit.body_medium_label(WELCOME_TEXT, 14, true, true)
	bubble_text.name = "WelcomeText"
	bubble_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	bubble_text.offset_left = UIKit.px(8.0)
	bubble_text.offset_right = -UIKit.px(8.0)
	bubble_text.offset_top = UIKit.px(4.0)
	bubble_text.offset_bottom = -UIKit.px(4.0)
	bubble_text.add_theme_font_size_override("font_size", _fs(14, 15))
	bubble_text.add_theme_color_override("font_color", INK)
	bubble_text.add_theme_constant_override("outline_size", 0)
	bubble_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bubble_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bubble_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bubble_text.clip_text = true
	bubble.add_child(bubble_text)
	_welcome_label = bubble_text
	guide_slot.add_child(bubble)
	var tail: BubbleTail = BubbleTail.new()
	tail.name = "BubbleTail"
	tail.set_anchors_preset(Control.PRESET_TOP_LEFT)
	# Tail at the bubble's lower-left, pointing down toward the 3D girl's head below.
	tail.offset_left = UIKit.px(18.0)
	tail.offset_right = UIKit.px(18.0 + 34.0)
	tail.offset_top = UIKit.px(bubble_top + bubble_h)
	tail.offset_bottom = UIKit.px(bubble_top + bubble_h + 16.0)
	guide_slot.add_child(tail)
	return row


# -----------------------------------------------------------------------------
# Intro, activity and completion
# -----------------------------------------------------------------------------

func _build_intro() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "IntroPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var box: StyleBoxFlat = _flat_box(CREAM, int(round(UIKit.px(16.0))))
	box.set_border_width_all(maxi(2, int(round(UIKit.px(2.0)))))
	box.border_color = Color(0.84, 0.60, 0.28)
	box.content_margin_left = UIKit.px(14.0)
	box.content_margin_right = UIKit.px(14.0)
	box.content_margin_top = UIKit.px(8.0)
	box.content_margin_bottom = UIKit.px(8.0)
	panel.add_theme_stylebox_override("panel", box)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(round(UIKit.px(_lv(4.0, 2.0, 1.0)))))
	panel.add_child(column)

	var heading: Label = UIKit.display_label(
		"%s'S WORD CORNER - PLAY" % _learner_display_name().to_upper(), 26, Color(0.18, 0.42, 0.22))
	heading.name = "IntroTitle"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", _fs(26, 27))
	heading.add_theme_constant_override("outline_size", 0)
	column.add_child(heading)

	for step_index: int in INTRO_STEPS.size():
		var line: Label = UIKit.body_medium_label(INTRO_STEPS[step_index], 20, true, true)
		line.name = "IntroStep%d" % step_index
		line.add_theme_font_size_override("font_size", _fs(20, 20))
		line.add_theme_color_override("font_color", INK)
		line.add_theme_constant_override("outline_size", 0)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.add_child(line)

	var buttons_row: HBoxContainer = HBoxContainer.new()
	buttons_row.name = "IntroButtonsRow"
	buttons_row.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons_row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	column.add_child(buttons_row)
	if Session1Audio.has_intro_welcome():
		var listen_intro: Button = _pill_button("LISTEN", false, Vector2(150.0, 52.0))
		listen_intro.name = "IntroListenButton"
		listen_intro.icon = ArtLibrary.UI_ACTIVITY_SOUND
		listen_intro.tooltip_text = "Hear the welcome instructions"
		listen_intro.pressed.connect(_on_intro_listen_pressed)
		buttons_row.add_child(listen_intro)
	var start: Button = _pill_button("START PLAY", true, Vector2(180.0, 52.0))
	start.name = "StartButton"
	start.pressed.connect(_on_start_pressed)
	buttons_row.add_child(start)
	return panel


func _build_activity() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "ActivityPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var box: StyleBoxFlat = _flat_box(CREAM, int(round(UIKit.px(16.0))))
	box.set_border_width_all(maxi(2, int(round(UIKit.px(2.0)))))
	box.border_color = Color(0.84, 0.60, 0.28)
	box.content_margin_left = UIKit.px(12.0)
	box.content_margin_right = UIKit.px(12.0)
	box.content_margin_top = UIKit.px(_lv(6.0, 2.0, 2.0))
	box.content_margin_bottom = UIKit.px(_lv(6.0, 2.0, 2.0))
	panel.add_theme_stylebox_override("panel", box)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(
		round(UIKit.px(_lv(8.0, 4.0, 2.0)))))
	panel.add_child(column)

	var progress_row: HBoxContainer = HBoxContainer.new()
	progress_row.name = "ProgressRow"
	var part_label: Label = UIKit.display_label(
		"PART %d OF 2" % _current_part(), 19, INK)
	part_label.name = "PartLabel"
	part_label.add_theme_font_size_override("font_size", _fs(19, 18))
	part_label.add_theme_constant_override("outline_size", 0)
	part_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progress_row.add_child(part_label)
	var progress: Label = UIKit.display_label(_progress_text(), 19, INK)
	progress.name = "ProgressText"
	progress.add_theme_font_size_override("font_size", _fs(19, 18))
	progress.add_theme_constant_override("outline_size", 0)
	progress_row.add_child(progress)
	var star_row: HBoxContainer = HBoxContainer.new()
	star_row.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	star_row.add_child(ArtLibrary.sprite(
		ArtLibrary.UI_STAR, Vector2(UIKit.px(22.0), UIKit.px(22.0))))
	var score_label: Label = UIKit.display_label(
		"Score: %d / %d" % [score, PART1.size() + PART2.size()], 19, Color(0.48, 0.30, 0.08))
	score_label.name = "ScoreCount"
	score_label.add_theme_font_size_override("font_size", _fs(19, 18))
	score_label.add_theme_constant_override("outline_size", 0)
	star_row.add_child(score_label)
	_score_label = score_label
	progress_row.add_child(star_row)
	column.add_child(progress_row)

	var body: BoxContainer = (
		VBoxContainer.new() if _portrait() else HBoxContainer.new())
	body.name = "ActivityBody"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", int(
		round(UIKit.px(_lv(14.0, 8.0, 4.0)))))
	column.add_child(body)

	var picture: PanelContainer = PanelContainer.new()
	picture.name = "PicturePanel"
	picture.custom_minimum_size = Vector2(
		UIKit.px(_lv(170.0, 122.0, 100.0)), UIKit.px(_lv(184.0, 132.0, 108.0)))
	var pic_box: StyleBoxFlat = _flat_box(Color(1.0, 0.97, 0.88), int(round(UIKit.px(18.0))))
	pic_box.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	pic_box.border_color = Color(0.70, 0.50, 0.24)
	picture.add_theme_stylebox_override("panel", pic_box)
	var pic_col: VBoxContainer = VBoxContainer.new()
	pic_col.alignment = BoxContainer.ALIGNMENT_CENTER
	picture.add_child(pic_col)
	var pic_px: float = _lv(150.0, 104.0, 84.0)
	var picture_key: String = _picture_key()
	# Real 3D clue (WordClue3D render-once-then-park viewport, as in LEARN and
	# SIMULATE) when its GLB loads; the flat SVG stays as the fallback.
	var clue_model_path: String = str(WordClue3D.MODEL_PATHS.get(picture_key, ""))
	var clue_3d: WordClue3D = null
	if clue_model_path != "" and ResourceLoader.exists(clue_model_path) \
			and load(clue_model_path) is PackedScene:
		clue_3d = WordClue3D.new()
		clue_3d.name = "PictureClue"
		clue_3d.set_meta("picture_key", picture_key)
		clue_3d.custom_minimum_size = Vector2(UIKit.px(pic_px), UIKit.px(pic_px))
		clue_3d.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var cam_override: Array = CLUE_CAMERAS.get(picture_key, []) as Array
		var cam_pos: Vector3 = Vector3.INF
		var cam_target: Vector3 = Vector3.ZERO
		var cam_yaw: float = 0.0
		if cam_override.size() == 3:
			cam_pos = cam_override[0]
			cam_target = cam_override[1]
			cam_yaw = float(cam_override[2])
		var hide_nodes: Array[String] = []
		if picture_key == "bag_here":
			hide_nodes.append("_Node3D_10")
		clue_3d.setup(picture_key, 256, cam_pos, cam_target, cam_yaw, hide_nodes)
		pic_col.add_child(clue_3d)
	if clue_3d == null:
		var clue_texture: Texture2D = PICTURES.get(picture_key, ART_BAG) as Texture2D
		var bag: TextureRect = ArtLibrary.sprite(
			clue_texture, Vector2(UIKit.px(pic_px), UIKit.px(pic_px)))
		bag.name = "PictureClue"
		bag.set_meta("picture_key", picture_key)
		bag.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		pic_col.add_child(bag)
	var caption: Label = UIKit.body_medium_label(
		str(PICTURE_CAPTIONS.get(picture_key, "school bag")), 20, true)
	caption.name = "PictureCaption"
	caption.add_theme_font_size_override("font_size", _fs(20, 20))
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_color_override("font_color", INK)
	caption.add_theme_constant_override("outline_size", 0)
	pic_col.add_child(caption)
	body.add_child(picture)

	var right: VBoxContainer = VBoxContainer.new()
	right.name = "QuestionColumn"
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", int(
		round(UIKit.px(_lv(4.0, 1.0, 1.0)))))
	body.add_child(right)

	var request: Label = UIKit.display_label(
		("Find the word: %s" % str(_expected_answer()).to_lower()
			if _current_part() == 2 else "Find the word you hear."), 24,
		Color(0.34, 0.18, 0.07))
	request.name = "RequestedWord"
	request.add_theme_font_size_override("font_size", _fs(24, 25))
	request.add_theme_constant_override("outline_size", 0)
	request.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	request.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_child(request)

	var instruction: Label = UIKit.body_medium_label(
		PART2_INSTRUCTION if _current_part() == 2
		else "Listen to the word, then tap the matching word below.", 14, true, true)
	instruction.name = "InstructionText"
	if _small_physical():
		# The request line above already states the task; hiding the duplicate
		# instruction row at small heights keeps every primary control on-screen.
		instruction.visible = false
	instruction.add_theme_font_size_override("font_size", _fs(20, 20))
	instruction.add_theme_color_override("font_color", Color(0.40, 0.26, 0.12))
	instruction.add_theme_constant_override("outline_size", 0)
	instruction.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	instruction.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_child(instruction)

	var controls: HBoxContainer = HBoxContainer.new()
	controls.name = "ControlsRow"
	controls.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	right.add_child(controls)
	var listen: Button = _listen_button()
	listen.name = "ListenButton"
	listen.pressed.connect(_on_listen_pressed)
	controls.add_child(listen)
	var hint: Button = _hint_button()
	hint.name = "HintButton"
	hint.pressed.connect(_on_hint_pressed)
	controls.add_child(hint)
	_status_label = UIKit.body_medium_label("", 13, true, true)
	_status_label.name = "AudioStatus"
	_status_label.add_theme_font_size_override("font_size", _fs(20, 20))
	_status_label.add_theme_color_override("font_color", Color(0.40, 0.30, 0.18))
	_status_label.add_theme_constant_override("outline_size", 0)
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_child(_status_label)

	# A matching invisible slot holds the hint's height, so showing or hiding the hint
	# cannot move the sentence, choices, feedback or NEXT.
	var hint_reserve: Control = Control.new()
	hint_reserve.name = "HintReserve"
	hint_reserve.custom_minimum_size = Vector2(0.0, _hint_slot_height())
	hint_reserve.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_reserve.visible = not hint_shown
	right.add_child(hint_reserve)
	_hint_panel = _build_hint_panel()
	_hint_panel.visible = hint_shown
	right.add_child(_hint_panel)

	if _current_part() == 1:
		var choices: HBoxContainer = HBoxContainer.new()
		choices.name = "ChoiceRow"
		choices.alignment = BoxContainer.ALIGNMENT_CENTER
		choices.add_theme_constant_override("separation", int(
			round(UIKit.px(16.0))))
		right.add_child(choices)
		_choice_buttons.clear()
		for choice: String in (PART1[_item()]["choices"] as Array):
			var button: Button = _choice_card(choice)
			button.pressed.connect(_on_choice_pressed.bind(choice, button))
			choices.add_child(button)
			_choice_buttons.append(button)
	else:
		right.add_child(_build_sentence_area())

	var action_region: HBoxContainer = HBoxContainer.new()
	action_region.name = "ActionRegion"
	action_region.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_region.custom_minimum_size = Vector2(
		0.0, maxf(UIKit.px(88.0), _touch_floor()))
	action_region.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	right.add_child(action_region)
	var feedback: PanelContainer = PanelContainer.new()
	feedback.name = "FeedbackPanel"
	feedback.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	feedback.size_flags_vertical = Control.SIZE_EXPAND_FILL
	feedback.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	action_region.add_child(feedback)
	var next: Button = _pill_button("NEXT", true, Vector2(120.0, 48.0))
	next.name = "NextButton"
	next.visible = false
	next.custom_minimum_size = Vector2(
		maxf(UIKit.px(120.0), 100.0), maxf(UIKit.px(88.0), _touch_floor()))
	next.pressed.connect(_on_next_pressed)
	action_region.add_child(next)
	return panel


func _build_sentence_area() -> Control:
	var holder: VBoxContainer = VBoxContainer.new()
	holder.name = "SentenceArea"
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.add_theme_constant_override("separation",
		int(round(UIKit.px(_lv(4.0, 2.0, 2.0)))))
	var in_sentence: bool = bool(PART2[_item() - PART1.size()].get("in_sentence", false))
	if _item() == PART1.size():
		var part2_intro: Label = UIKit.body_medium_label(
			"Now find the words in the sentence. Some words are on the cards below the sentence.",
			14, true, true)
		part2_intro.name = "Part2IntroDirection"
		part2_intro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		part2_intro.add_theme_font_size_override("font_size", _fs(20, 20))
		part2_intro.add_theme_color_override("font_color", Color(0.52, 0.26, 0.08))
		part2_intro.add_theme_constant_override("outline_size", 0)
		part2_intro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		holder.add_child(part2_intro)
	var tokens: Array[String] = []
	for raw: Variant in SENTENCE.split(" "):
		tokens.append(str(raw).strip_edges().trim_suffix(".").trim_suffix(","))
	if in_sentence:
		var sentence_row: HBoxContainer = HBoxContainer.new()
		sentence_row.name = "SentenceWordRow"
		sentence_row.alignment = BoxContainer.ALIGNMENT_CENTER
		sentence_row.add_theme_constant_override("separation", int(
			round(UIKit.px(16.0))))
		holder.add_child(sentence_row)
		_choice_buttons.clear()
		for token: String in tokens:
			var button: Button = _choice_card(token)
			button.pressed.connect(_on_choice_pressed.bind(token, button))
			sentence_row.add_child(button)
			_choice_buttons.append(button)
	else:
		var plain: Label = UIKit.display_label(SENTENCE, 24, Color(0.18, 0.42, 0.22))
		plain.name = "SentenceText"
		plain.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		plain.add_theme_font_size_override("font_size", _fs(24, 25))
		plain.add_theme_constant_override("outline_size", 0)
		holder.add_child(plain)
		var direction: Label = UIKit.body_medium_label(ABSENT_DIRECTION, 14, true, true)
		direction.name = "AbsentDirection"
		direction.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		direction.add_theme_font_size_override("font_size", _fs(20, 20))
		direction.add_theme_color_override("font_color", Color(0.52, 0.26, 0.08))
		direction.add_theme_constant_override("outline_size", 0)
		direction.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		holder.add_child(direction)
		var cards: HBoxContainer = HBoxContainer.new()
		cards.name = "WordCardRow"
		cards.alignment = BoxContainer.ALIGNMENT_CENTER
		cards.add_theme_constant_override("separation", int(
			round(UIKit.px(16.0))))
		holder.add_child(cards)
		# Absent-word items use exactly two cards (client pairing: the vs a, to vs it).
		# The distractor pairing is an implementation decision - the source specifies
		# two choices but not the Part 2 pairs; both words stay within the five targets.
		_choice_buttons.clear()
		var absent_words: Array[String] = [_expected_answer()]
		absent_words.append("a" if _expected_answer() == "the" else "it")
		for word: String in absent_words:
			var button: Button = _choice_card(word)
			button.pressed.connect(_on_choice_pressed.bind(word, button))
			cards.add_child(button)
			_choice_buttons.append(button)
	return holder


func _build_hint_panel() -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "HintPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(0.0, _hint_slot_height())
	var box: StyleBoxFlat = _flat_box(GOLD, int(round(UIKit.px(12.0))))
	box.set_border_width_all(maxi(2, int(round(UIKit.px(2.0)))))
	box.border_color = GOLD_EDGE
	box.content_margin_left = UIKit.px(8.0)
	box.content_margin_right = UIKit.px(8.0)
	box.content_margin_top = UIKit.px(2.0)
	box.content_margin_bottom = UIKit.px(2.0)
	box.shadow_color = Color(0.36, 0.24, 0.06, 0.18)
	box.shadow_size = int(round(UIKit.px(4.0)))
	panel.add_theme_stylebox_override("panel", box)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	panel.add_child(row)
	var bulb: HintBulb = HintBulb.new()
	bulb.name = "HintBulb"
	var bulb_px: float = _lv(24.0, 20.0, 16.0)
	bulb.custom_minimum_size = Vector2(UIKit.px(bulb_px), UIKit.px(bulb_px))
	bulb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bulb)
	var title: Label = UIKit.display_label("HINT", 14, Color(0.50, 0.28, 0.04))
	title.name = "HintLabel"
	title.add_theme_font_size_override("font_size", _fs(14, 15))
	title.add_theme_constant_override("outline_size", 0)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(title)
	var text: Label = UIKit.body_medium_label(_hint_text(), 14, true, true)
	text.name = "HintText"
	text.add_theme_font_size_override("font_size", _fs(14, 15))
	text.add_theme_color_override("font_color", Color(0.36, 0.22, 0.07))
	text.add_theme_constant_override("outline_size", 0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(text)
	return panel


func _hint_text() -> String:
	if _current_part() == 2:
		if bool(PART2[_item() - PART1.size()].get("in_sentence", false)):
			return "Look for this word inside the sentence. Tap it there."
		return ABSENT_DIRECTION
	return "Listen to the word. Look at the picture. Tap the word you hear."


# -----------------------------------------------------------------------------
# Missed-word REVIEW and PRACTICE (post-completion only; assessment state untouched)
# -----------------------------------------------------------------------------

func _make_info_panel(panel_name: String) -> Array:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = panel_name
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var box: StyleBoxFlat = _flat_box(CREAM, int(round(UIKit.px(16.0))))
	box.set_border_width_all(maxi(2, int(round(UIKit.px(2.0)))))
	box.border_color = Color(0.84, 0.60, 0.28)
	panel.add_theme_stylebox_override("panel", box)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(round(UIKit.px(_lv(8.0, 5.0, 4.0)))))
	panel.add_child(column)
	return [panel, column]


func _on_review_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	_show_review = true
	_rebuild()


func _on_back_to_results_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	Session1Audio.stop_voice()
	_show_review = false
	_practice_mode = false
	_rebuild()


func _on_review_word_pressed(word: String) -> void:
	last_listen_request = word
	last_listen_ok = Session1Audio.play_word(word)
	var status: Label = find_child("ReviewStatus", true, false) as Label
	if status != null:
		status.text = "Listening to the word." if last_listen_ok else "No recording yet."


func _build_missed_review() -> Control:
	var built: Array = _make_info_panel("CompletionReviewPanel")
	var panel: PanelContainer = built[0] as PanelContainer
	var column: VBoxContainer = built[1] as VBoxContainer
	var heading: Label = UIKit.display_label("Words to Practice", 24, Color(0.18, 0.42, 0.22))
	heading.name = "ReviewTitle"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", _fs(24, 25))
	heading.add_theme_constant_override("outline_size", 0)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(heading)
	if missed.is_empty():
		var perfect: Label = UIKit.body_medium_label(
			"Perfect! No words to practice.", 20, true, true)
		perfect.name = "ReviewEmpty"
		perfect.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		perfect.add_theme_font_size_override("font_size", _fs(20, 20))
		perfect.add_theme_constant_override("outline_size", 0)
		perfect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.add_child(perfect)
	else:
		var hint: Label = UIKit.body_medium_label(
			"Tap LISTEN to hear each word. Then practice them!", 16, true, true)
		hint.name = "ReviewHint"
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint.add_theme_font_size_override("font_size", _fs(16, 17))
		hint.add_theme_constant_override("outline_size", 0)
		hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.add_child(hint)
		var grid: GridContainer = GridContainer.new()
		grid.name = "ReviewGrid"
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", int(round(UIKit.px(12.0))))
		grid.add_theme_constant_override("v_separation", int(round(UIKit.px(10.0))))
		column.add_child(grid)
		for word: String in missed:
			var cell: HBoxContainer = HBoxContainer.new()
			cell.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
			grid.add_child(cell)
			var card: PanelContainer = PanelContainer.new()
			card.name = "ReviewCard_%s" % word
			card.custom_minimum_size = Vector2(
				UIKit.px(150.0), maxf(UIKit.px(88.0), _touch_floor()))
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			card.add_theme_stylebox_override("panel",
				_choice_box(CHOICE_COLOR, Color(0.72, 0.48, 0.22), 3.0))
			var card_label: Label = UIKit.display_label(word, 26, INK)
			card_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			card_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			card_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			card_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
			card.add_child(card_label)
			cell.add_child(card)
			var speaker: Button = _pill_button("LISTEN", false, Vector2(130.0, 52.0))
			speaker.name = "ReviewWord_%s" % word
			speaker.icon = ArtLibrary.UI_ACTIVITY_SOUND
			speaker.pressed.connect(_on_review_word_pressed.bind(word))
			cell.add_child(speaker)
	var status: Label = UIKit.body_medium_label("", 16, true, true)
	status.name = "ReviewStatus"
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_font_size_override("font_size", _fs(16, 17))
	status.add_theme_constant_override("outline_size", 0)
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(status)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.name = "ReviewButtons"
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	column.add_child(buttons)
	if not missed.is_empty():
		var practice: Button = _pill_button("PRACTICE MISSED WORDS", true, Vector2(280.0, 52.0))
		practice.name = "PracticeMissedButton"
		practice.pressed.connect(_on_practice_missed_pressed)
		buttons.add_child(practice)
	var back: Button = _pill_button("BACK TO RESULTS", false, Vector2(240.0, 52.0))
	back.name = "BackToResultsButton"
	back.pressed.connect(_on_back_to_results_pressed)
	buttons.add_child(back)
	return panel


func _on_practice_missed_pressed() -> void:
	if missed.is_empty():
		return
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	_practice_words.clear()
	for word: String in missed:
		_practice_words.append(word)
	_practice_index = 0
	_practice_answered = false
	_practice_done = false
	_practice_mode = true
	_show_review = false
	_rebuild()
	call_deferred("_autoplay_practice")


func _autoplay_practice() -> void:
	if _practice_mode and not _practice_done:
		_on_practice_listen_pressed()


func _practice_current_word() -> String:
	if _practice_words.is_empty():
		return ""
	return _practice_words[clampi(_practice_index, 0, _practice_words.size() - 1)]


## Two choices for one practice word: the word plus a deterministic distractor
## from the five targets, alternating side by item so position never telegraphs it.
func _practice_choices_for(word: String) -> Array[String]:
	var distractor: String = word
	for target: String in TARGETS:
		if target != word:
			distractor = target
			break
	if _practice_index % 2 == 0:
		return [word, distractor]
	return [distractor, word]


func _build_missed_practice() -> Control:
	var built: Array = _make_info_panel("MissedPracticePanel")
	var panel: PanelContainer = built[0] as PanelContainer
	var column: VBoxContainer = built[1] as VBoxContainer
	if _practice_done:
		var done_title: Label = UIKit.display_label(
			"Great Practice!", 24, Color(0.18, 0.42, 0.22))
		done_title.name = "PracticeDoneTitle"
		done_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		done_title.add_theme_font_size_override("font_size", _fs(24, 25))
		done_title.add_theme_constant_override("outline_size", 0)
		done_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.add_child(done_title)
		var done_message: Label = UIKit.body_medium_label(
			"You finished practising your missed words!", 16, true, true)
		done_message.name = "PracticeDoneMessage"
		done_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		done_message.add_theme_font_size_override("font_size", _fs(16, 17))
		done_message.add_theme_constant_override("outline_size", 0)
		done_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.add_child(done_message)
		var done_buttons: HBoxContainer = HBoxContainer.new()
		done_buttons.name = "PracticeDoneButtons"
		done_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
		done_buttons.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
		column.add_child(done_buttons)
		var again_missed: Button = _pill_button(
			"PRACTICE MISSED AGAIN", false, Vector2(280.0, 52.0))
		again_missed.name = "PracticeAgainMissedButton"
		again_missed.pressed.connect(_on_practice_again_missed_pressed)
		done_buttons.add_child(again_missed)
		var done_back: Button = _pill_button("BACK TO RESULTS", true, Vector2(240.0, 52.0))
		done_back.name = "BackToResultsButton"
		done_back.pressed.connect(_on_back_to_results_pressed)
		done_buttons.add_child(done_back)
		return panel
	var current: String = _practice_current_word()
	var heading: Label = UIKit.display_label("Practice Your Words", 24, Color(0.18, 0.42, 0.22))
	heading.name = "PracticeTitle"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", _fs(24, 25))
	heading.add_theme_constant_override("outline_size", 0)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(heading)
	var progress: Label = UIKit.body_medium_label(
		"Practice word %d of %d" % [_practice_index + 1, _practice_words.size()], 16, true)
	progress.name = "PracticeProgress"
	progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	progress.add_theme_font_size_override("font_size", _fs(16, 17))
	progress.add_theme_constant_override("outline_size", 0)
	progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(progress)
	var request: Label = UIKit.display_label("Find the word you hear.", 24, Color(0.34, 0.18, 0.07))
	request.name = "PracticeRequested"
	request.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	request.add_theme_font_size_override("font_size", _fs(24, 25))
	request.add_theme_constant_override("outline_size", 0)
	request.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(request)
	var controls: HBoxContainer = HBoxContainer.new()
	controls.name = "PracticeControlsRow"
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	controls.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	column.add_child(controls)
	var listen: Button = _pill_button("LISTEN", true, Vector2(150.0, 52.0))
	listen.name = "PracticeListenButton"
	listen.icon = ArtLibrary.UI_ACTIVITY_SOUND
	listen.pressed.connect(_on_practice_listen_pressed)
	controls.add_child(listen)
	var status: Label = UIKit.body_medium_label("", 16, true, true)
	status.name = "PracticeStatus"
	status.add_theme_font_size_override("font_size", _fs(16, 17))
	status.add_theme_constant_override("outline_size", 0)
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_child(status)
	var choices: HBoxContainer = HBoxContainer.new()
	choices.name = "PracticeChoiceRow"
	choices.alignment = BoxContainer.ALIGNMENT_CENTER
	choices.add_theme_constant_override("separation", int(round(UIKit.px(16.0))))
	column.add_child(choices)
	_choice_buttons.clear()
	for choice: String in _practice_choices_for(current):
		var button: Button = _choice_card(choice)
		button.pressed.connect(_on_practice_choice_pressed.bind(choice, button))
		choices.add_child(button)
		_choice_buttons.append(button)
	var action_region: HBoxContainer = HBoxContainer.new()
	action_region.name = "PracticeActionRegion"
	action_region.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_region.custom_minimum_size = Vector2(0.0, maxf(UIKit.px(88.0), _touch_floor()))
	action_region.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	column.add_child(action_region)
	var feedback: PanelContainer = PanelContainer.new()
	feedback.name = "PracticeFeedbackPanel"
	feedback.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	feedback.size_flags_vertical = Control.SIZE_EXPAND_FILL
	feedback.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	action_region.add_child(feedback)
	var next: Button = _pill_button("NEXT", true, Vector2(120.0, 52.0))
	next.name = "PracticeNextButton"
	next.visible = false
	next.pressed.connect(_on_practice_next_pressed)
	action_region.add_child(next)
	var back_results: Button = _pill_button("BACK TO RESULTS", false, Vector2(220.0, 52.0))
	back_results.name = "PracticeBackButton"
	back_results.pressed.connect(_on_back_to_results_pressed)
	action_region.add_child(back_results)
	return panel


func _on_practice_listen_pressed() -> void:
	if _practice_words.is_empty() or _practice_done:
		return
	_generation += 1
	var ok: bool = _play_tap_cue(_practice_current_word())
	var status: Label = find_child("PracticeStatus", true, false) as Label
	if status != null:
		status.text = ("Listening to the word." if ok
			else "No recording yet - use the picture and the hint.")


func _on_practice_choice_pressed(chosen_text: String, chosen: Button) -> void:
	if _practice_answered or _practice_words.is_empty() or _practice_done:
		return
	var current: String = _practice_current_word()
	Session1Audio.stop_voice()
	for button: Button in _choice_buttons:
		_set_choice_style(button, "normal")
	if _normalise_word(chosen_text) == _normalise_word(current):
		_practice_answered = true
		_set_choice_style(chosen, "correct")
		Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
		_show_practice_feedback("Great job! You found '%s'!" % current, true)
		var next: Button = find_child("PracticeNextButton", true, false) as Button
		if next != null:
			next.visible = true
	else:
		_set_choice_style(chosen, "wrong")
		Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
		_show_practice_feedback("Try again! Listen to the word once more.", false)
		_play_tap_cue(current)


func _on_practice_next_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	_practice_index += 1
	_practice_answered = false
	if _practice_index >= _practice_words.size():
		_practice_done = true
		_rebuild()
		return
	_rebuild()
	call_deferred("_autoplay_practice")


func _on_practice_again_missed_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	_practice_index = 0
	_practice_answered = false
	_practice_done = false
	_rebuild()
	call_deferred("_autoplay_practice")


func _show_practice_feedback(message: String, success: bool) -> void:
	var panel: PanelContainer = find_child("PracticeFeedbackPanel", true, false) as PanelContainer
	if panel == null:
		return
	for child: Node in panel.get_children():
		panel.remove_child(child)
		child.queue_free()
	var box: StyleBoxFlat = _flat_box(
		Color(0.86, 0.97, 0.88) if success else Color(1.0, 0.86, 0.88),
		int(round(UIKit.px(12.0))))
	box.set_border_width_all(maxi(2, int(round(UIKit.px(2.0)))))
	box.border_color = Color(0.30, 0.62, 0.32) if success else Color(0.78, 0.36, 0.40)
	panel.add_theme_stylebox_override("panel", box)
	var label: Label = UIKit.body_medium_label(message, 16, true, true)
	label.name = "PracticeFeedback"
	label.add_theme_font_size_override("font_size", _fs(20, 20))
	label.add_theme_color_override("font_color", GREEN if success else RED)
	label.add_theme_constant_override("outline_size", 0)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(label)


func _build_completion() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "CompletionPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.96, 0.84), int(round(UIKit.px(16.0))))
	box.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	box.border_color = Color(0.86, 0.58, 0.22)
	panel.add_theme_stylebox_override("panel", box)
	var column: VBoxContainer = VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	panel.add_child(column)

	var trophy: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_ICON_REWARD, Vector2(UIKit.px(40.0), UIKit.px(40.0)))
	trophy.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(trophy)
	var heading: Label = UIKit.display_label(
		"%s's Word Corner Complete!" % _learner_display_name(), 26, Color(0.22, 0.48, 0.24))
	heading.name = "CompletionTitle"
	heading.add_theme_font_size_override("font_size", _fs(26, 27))
	heading.add_theme_constant_override("outline_size", 0)
	column.add_child(heading)

	# Results values are distinct run facts, never conflated: first-attempt correct
	# (score) is NOT completed items (every item finished, retries included);
	# incorrect first attempts + first-attempt correct always total the item count.
	# Progression stars stay the separate journey reward recorded by record_attempt.
	var total_items: int = PART1.size() + PART2.size()
	var accuracy: int = int(round(100.0 * float(score) / float(total_items)))
	var activity_label: Label = UIKit.body_medium_label("Activity: Home Word Hunt", 16, true)
	activity_label.name = "CompletionActivity"
	activity_label.add_theme_font_size_override("font_size", _fs(16, 17))
	activity_label.add_theme_constant_override("outline_size", 0)
	column.add_child(activity_label)
	var learner_label: Label = UIKit.body_medium_label(
		"Learner: %s" % _learner_display_name(), 16, true)
	learner_label.name = "CompletionLearner"
	learner_label.add_theme_font_size_override("font_size", _fs(16, 17))
	learner_label.add_theme_constant_override("outline_size", 0)
	column.add_child(learner_label)
	var first_try_label: Label = UIKit.display_label(
		"First-attempt correct: %d / %d" % [score, total_items], 22, INK)
	first_try_label.name = "CompletionFirstTry"
	first_try_label.add_theme_font_size_override("font_size", _fs(22, 22))
	first_try_label.add_theme_constant_override("outline_size", 0)
	column.add_child(first_try_label)
	var summary_label: Label = UIKit.body_medium_label(
		"Completed: %d / %d · Incorrect first attempts: %d · Accuracy: %d%%"
		% [completed_items, total_items, first_attempt_errors, accuracy], 16, true, true)
	summary_label.name = "CompletionSummary"
	summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary_label.add_theme_font_size_override("font_size", _fs(16, 17))
	summary_label.add_theme_constant_override("outline_size", 0)
	column.add_child(summary_label)
	var earned_stars: int = GameState.best_stars("home")
	var star_row: HBoxContainer = HBoxContainer.new()
	star_row.name = "CompletionStarRow"
	star_row.alignment = BoxContainer.ALIGNMENT_CENTER
	star_row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	column.add_child(star_row)
	for star_index: int in 3:
		var star: TextureRect = ArtLibrary.sprite(
			ArtLibrary.UI_STAR, Vector2(UIKit.px(38.0), UIKit.px(38.0)))
		star.name = "CompletionStar%d" % (star_index + 1)
		star.modulate = Color.WHITE if star_index < earned_stars else Color(0.62, 0.60, 0.56)
		star_row.add_child(star)
	var stars_earned: Label = UIKit.body_medium_label(
		"Progression Stars: %d / 3" % earned_stars, 16, true)
	stars_earned.name = "CompletionStars"
	stars_earned.add_theme_font_size_override("font_size", _fs(16, 17))
	stars_earned.add_theme_color_override("font_color", Color(0.62, 0.42, 0.06))
	stars_earned.add_theme_constant_override("outline_size", 0)
	column.add_child(stars_earned)
	var missed_text: String = ", ".join(missed) if not missed.is_empty() else "none"
	var practice: Label = UIKit.body_medium_label(
		"Words to Practice: %d (%s)" % [missed.size(), missed_text],
		16, true, true)
	practice.name = "MissedReview"
	practice.add_theme_font_size_override("font_size", _fs(16, 17))
	practice.add_theme_color_override("font_color", Color(0.45, 0.24, 0.10))
	practice.add_theme_constant_override("outline_size", 0)
	practice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(practice)
	var cheer_text: String = (
		"Perfect! You found every word on the first try!"
		if first_attempt_errors == 0
		else "Great job! You completed all 20 questions. Some words needed retries - keep practising!")
	var cheer: Label = UIKit.body_medium_label(cheer_text, 16, true, true)
	cheer.name = "CompletionMessage"
	cheer.add_theme_font_size_override("font_size", _fs(16, 17))
	cheer.add_theme_constant_override("outline_size", 0)
	column.add_child(cheer)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.name = "CompletionButtons"
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	column.add_child(buttons)
	var review: Button = _pill_button("REVIEW", false, Vector2(150.0, 52.0))
	review.name = "ReviewButton"
	review.pressed.connect(_on_review_pressed)
	buttons.add_child(review)
	var again: Button = _pill_button("PRACTICE AGAIN", false, Vector2(210.0, 52.0))
	again.name = "PracticeAgainButton"
	again.pressed.connect(_on_practice_again_pressed)
	buttons.add_child(again)
	var back: Button = _pill_button("BACK TO ACTIVITY HUB", true, Vector2(280.0, 52.0))
	back.name = "BackToHub"
	back.pressed.connect(_on_home_pressed)
	buttons.add_child(back)
	return panel


# -----------------------------------------------------------------------------
# Gameplay
# -----------------------------------------------------------------------------

func _item() -> int:
	return clampi(item_index, 0, PART1.size() + PART2.size() - 1)


func _current_part() -> int:
	return 1 if item_index < PART1.size() else 2


func _expected_answer() -> String:
	return str(PART1[_item()]["target"]) if _current_part() == 1 \
		else str(PART2[_item() - PART1.size()]["target"])


## Part 2 always illustrates the fixed sentence; Part 1 uses the word's example sentence.
func _picture_key() -> String:
	if _current_part() == 2:
		return "bag"
	var target: String = _expected_answer()
	if target == "the":
		return "bag_here"
	if target == "to":
		return "child_room"
	return "bag"


## Fixed slot height for the revealable hint. The reserve and the panel share this exact
## value so toggling the hint never changes the height of the question column.
func _hint_slot_height() -> float:
	var small_physical: bool = UIKit.forced_viewport_size.length_squared() <= 1.0 \
		and DisplayServer.window_get_size().y > 0 \
		and DisplayServer.window_get_size().y <= 540
	if small_physical:
		return 14.0
	return maxf(UIKit.px(_lv(34.0, 28.0, 28.0)), 26.0)


func _progress_text() -> String:
	if _current_part() == 1:
		return "Item %d of %d" % [item_index + 1, PART1.size()]
	return "Item %d of %d" % [item_index - PART1.size() + 1, PART2.size()]


func _normalise_word(value: String) -> String:
	return value.strip_edges().to_lower().trim_suffix(".").trim_suffix(",") \
		.trim_suffix("!").trim_suffix("?")


func _exit_tree() -> void:
	_generation += 1
	Session1Audio.stop_voice()


## Android can background the app with the activity still in the tree; stop the voice
## player explicitly because no _exit_tree runs in that case.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		Session1Audio.stop_voice()


func _on_intro_listen_pressed() -> void:
	last_listen_request = "intro_welcome"
	last_listen_ok = Session1Audio.play_intro_welcome()


## Speaks the welcome once when the intro first appears (only if recorded).
func _autoplay_intro() -> void:
	if show_intro:
		_on_intro_listen_pressed()


func _on_start_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	show_intro = false
	_show_review = false
	_practice_mode = false
	_practice_done = false
	_rebuild()
	call_deferred("_autoplay_listen")


## Speaks the current item once when it first appears (Part 1 target word, Part 2
## sentence). Manual rebuilds (resize, harness jumps) never autoplay; only START/NEXT
## transitions call this, matching the SIMULATE sibling's _start_item(autoplay) pattern.
func _autoplay_listen() -> void:
	if completed or show_intro:
		return
	_on_listen_pressed()


func _process(_delta: float) -> void:
	# A "Listening..." label must never outlive the sound it describes.
	if _status_is_listening and not AudioManager.is_voice_playing():
		_clear_listening_status()


func _clear_listening_status() -> void:
	_status_is_listening = false
	if _status_label != null and is_instance_valid(_status_label):
		_status_label.text = ""


func _part2_in_sentence() -> bool:
	return bool(PART2[_item() - PART1.size()].get("in_sentence", false))


## Plays the spoken instruction clip for (kind, word) when one is recorded in the
## Joanna bank ("Tap the word the." / "Find the word the."); otherwise falls back
## to the isolated word clip. Sets the listen test hooks either way. Until the
## instruction clips are recorded this is exactly the old word-cue behaviour.
func _play_instruction_or_word(kind: String, word: String) -> bool:
	if Session1Audio.play_instruction(kind, word):
		last_listen_request = "%s_%s" % [kind, word]
		return true
	last_listen_request = word
	return Session1Audio.play_word(word)


## Part 1 teacher cue: "Tap the word" <400 ms pause> "<word>" using the prefix
## clip when recorded; otherwise the Phase-3 instruction/word fallback.
func _play_tap_cue(word: String) -> bool:
	if Session1Audio.has_tap_prefix() and Session1Audio.has_word(word):
		last_listen_request = "tap_sequence_" + word
		return Session1Audio.play_tap_sequence(word)
	return _play_instruction_or_word("tap_the_word", word)


func _on_listen_pressed() -> void:
	if completed or show_intro:
		return
	_generation += 1
	_clear_listening_status()
	if _current_part() == 2:
		# Preferred: one complete teacher instruction recording ("Find 'the' in
		# 'It is a bag.'") with natural phrase pauses; plays once, then waits.
		var target_p2: String = str(_expected_answer())
		if Session1Audio.has_find_in_sentence(target_p2):
			last_listen_request = "find_in_sentence_" + target_p2
			last_listen_ok = Session1Audio.play_find_in_sentence(target_p2)
		elif _part2_in_sentence():
			# Type A fallback: "Find the word" <pause> "<target>" <sentence>.
			if Session1Audio.has_find_prefix() and Session1Audio.has_word(target_p2):
				last_listen_request = "find_sequence_" + target_p2
				last_listen_ok = Session1Audio.play_find_sequence(target_p2, SENTENCE)
			elif Session1Audio.has_instruction("find_the_word", target_p2):
				last_listen_request = "find_the_word_" + target_p2
				last_listen_ok = Session1Audio.play_instruction_then_sentence(
					"find_the_word", target_p2, SENTENCE)
			else:
				last_listen_request = SENTENCE
				last_listen_ok = Session1Audio.play_sentence(SENTENCE)
		else:
			# Type B fallback: same separated cue without the sentence - the
			# requested word is not in the sentence, so the learner picks it
			# from the separate cards below.
			if Session1Audio.has_find_prefix() and Session1Audio.has_word(target_p2):
				last_listen_request = "find_sequence_" + target_p2
				last_listen_ok = Session1Audio.play_find_sequence(target_p2, "")
			else:
				last_listen_ok = _play_instruction_or_word("find_the_word", target_p2)
	else:
		last_listen_ok = _play_tap_cue(str(_expected_answer()))
	if last_listen_ok:
		_status_is_listening = true
		if _status_label != null and is_instance_valid(_status_label):
			_status_label.text = (
				"Listening to the sentence."
				if _current_part() == 2 and _part2_in_sentence()
				else "Listening to the word.")
	elif _status_label != null and is_instance_valid(_status_label):
		_status_label.text = "No recording yet - use the picture and the hint."


func _on_hint_pressed() -> void:
	if completed or show_intro:
		return
	hint_shown = not hint_shown
	if _hint_panel != null and is_instance_valid(_hint_panel):
		_hint_panel.visible = hint_shown
	var reserve: Control = find_child("HintReserve", true, false) as Control
	if reserve != null:
		reserve.visible = not hint_shown


func _record_miss(word: String) -> void:
	var normalised: String = _normalise_word(word)
	for existing: String in missed:
		if _normalise_word(existing) == normalised:
			return
	missed.append(normalised)


func _set_choice_style(button: Button, state: String) -> void:
	if button == null or not is_instance_valid(button):
		return
	var fill: Color = CHOICE_COLOR
	var edge: Color = Color(0.72, 0.48, 0.22)
	var border: float = 3.0
	if state == "correct":
		fill = Color(0.84, 0.96, 0.87)
		edge = Color(0.24, 0.58, 0.28)
		border = 4.0
	elif state == "wrong":
		fill = Color(1.0, 0.82, 0.85)
		edge = Color(0.74, 0.28, 0.34)
		border = 4.0
	button.add_theme_stylebox_override("normal", _choice_box(fill, edge, border))
	button.add_theme_stylebox_override("hover", _choice_box(
		Color(1.0, 0.99, 0.93), edge, border))
	button.add_theme_stylebox_override("pressed", _choice_box(
		fill.darkened(0.12), edge.darkened(0.10), border))
	button.add_theme_stylebox_override("hover_pressed", _choice_box(
		fill.darkened(0.12), edge.darkened(0.10), border))
	button.add_theme_stylebox_override("disabled", _choice_box(fill, edge, border))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _on_choice_pressed(chosen_text: String, chosen: Button) -> void:
	if answered or completed or show_intro:
		return
	last_tapped = chosen_text
	var correct: bool = _normalise_word(chosen_text) == _normalise_word(_expected_answer())
	_generation += 1
	Session1Audio.stop_voice()
	_clear_listening_status()
	for button: Button in _choice_buttons:
		_set_choice_style(button, "normal")
	if correct:
		answered = true
		completed_items += 1
		# First-try scoring (approved D2): only a correct FIRST submitted answer
		# for this item earns a point; retries complete the item without a point.
		if not tried:
			score += 1
		if _score_label != null and is_instance_valid(_score_label):
			_score_label.text = "Score: %d / %d" % [score, PART1.size() + PART2.size()]
		_set_choice_style(chosen, "correct")
		Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
		_set_guide_reaction(GUIDE_CORRECT_TEXT)
		_show_feedback("Great job! You found '%s'!" % str(_expected_answer()).to_lower(), true)
		_reveal_next()
	else:
		if not tried:
			first_attempt_errors += 1
		tried = true
		_record_miss(_expected_answer())
		_set_choice_style(chosen, "wrong")
		Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
		_set_guide_reaction(GUIDE_WRONG_TEXT)
		if _current_part() == 2:
			_show_feedback("Try again! Listen to the sentence once more.", false)
			Session1Audio.play_sentence(SENTENCE)
		else:
			_show_feedback("Try again! Listen to the word once more.", false)
			_play_tap_cue(str(_expected_answer()))
		for button: Button in _choice_buttons:
			if button != chosen and is_instance_valid(button):
				button.disabled = false


func _show_feedback(message: String, success: bool) -> void:
	var panel: PanelContainer = find_child("FeedbackPanel", true, false) as PanelContainer
	if panel == null:
		return
	for child: Node in panel.get_children():
		panel.remove_child(child)
		child.queue_free()
	var box: StyleBoxFlat = _flat_box(
		Color(0.86, 0.97, 0.88) if success else Color(1.0, 0.86, 0.88),
		int(round(UIKit.px(12.0))))
	box.set_border_width_all(maxi(2, int(round(UIKit.px(2.0)))))
	box.border_color = Color(0.30, 0.62, 0.32) if success else Color(0.78, 0.36, 0.40)
	panel.add_theme_stylebox_override("panel", box)
	var label: Label = UIKit.body_medium_label(message, 16, true, true)
	label.name = "Feedback"
	label.add_theme_font_size_override("font_size", _fs(20, 20))
	label.add_theme_color_override("font_color", GREEN if success else RED)
	label.add_theme_constant_override("outline_size", 0)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(label)
	_feedback_label = label


func _reveal_next() -> void:
	var next: Button = find_child("NextButton", true, false) as Button
	if next != null:
		next.visible = true


func _set_guide_reaction(message: String) -> void:
	if _welcome_label != null and is_instance_valid(_welcome_label):
		_welcome_label.text = message


func _on_next_pressed() -> void:
	next_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	item_index += 1
	if item_index >= PART1.size() + PART2.size():
		_finish()
		return
	answered = false
	tried = false
	hint_shown = false
	_rebuild()
	call_deferred("_autoplay_listen")


func _finish() -> void:
	completed = true
	_show_review = false
	_practice_mode = false
	_practice_done = false
	if not completion_recorded:
		completion_recorded = true
		# Step-4 record (approved D7): existing keys preserved, correct max-merged
		# so a weaker replay never lowers the stored best; attempts increments once
		# here AND in record_attempt() below (session_results), each exactly once.
		var d: Dictionary = GameState.home_word_corner.duplicate(true)
		var existing: Dictionary = {}
		var previous: Variant = d.get("step4_play", {})
		if typeof(previous) == TYPE_DICTIONARY:
			existing = (previous as Dictionary).duplicate(true)
		d["step4_play"] = {
			"correct": maxi(int(existing.get("correct", 0)), score),
			"total": PART1.size() + PART2.size(),
			"attempts": int(existing.get("attempts", 0)) + 1,
			"missed": missed.duplicate(),
			"completed": true,
		}
		GameState.home_word_corner = d
		GameState.record_attempt("home", score, PART1.size() + PART2.size())
		GameState.record_competency("EN3VWK-I-1",
			float(score) / float(PART1.size() + PART2.size()))
		GameState.save_progress()
		Session1Audio.play_sfx(Session1Audio.KEY_COMPLETE)
	_rebuild()


## Restarts both parts from item 1 (skipping the introduction). The next finish
## records through the same guarded _finish(), so replay attempts accumulate exactly
## like every other activity's PRACTICE AGAIN.
func _on_practice_again_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	Session1Audio.stop_voice()
	_generation += 1
	item_index = 0
	score = 0
	completed_items = 0
	first_attempt_errors = 0
	missed.clear()
	_show_review = false
	_practice_mode = false
	_practice_done = false
	_practice_words.clear()
	_practice_index = 0
	_practice_answered = false
	answered = false
	tried = false
	hint_shown = false
	completed = false
	completion_recorded = false
	show_intro = false
	last_listen_request = ""
	last_listen_ok = false
	last_tapped = ""
	_rebuild()
	call_deferred("_autoplay_listen")


func _on_home_pressed() -> void:
	home_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	Session1Audio.stop_voice()
	_clear_listening_status()
	_generation += 1
	if suppress_navigation:
		return
	GameState.active_session_id = ""
	SceneRouter.goto_scene_faded(HUB_SCENE)


# -----------------------------------------------------------------------------
# Style helpers
# -----------------------------------------------------------------------------

func _flat_box(fill: Color, radius: int) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(radius)
	box.anti_aliasing = true
	return box


func _choice_box(fill: Color, edge: Color, border: float) -> StyleBoxFlat:
	var box: StyleBoxFlat = _flat_box(fill, int(round(UIKit.px(16.0))))
	box.set_border_width_all(maxi(2, int(round(UIKit.px(border)))))
	box.border_color = edge
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.14)
	box.shadow_size = int(round(UIKit.px(4.0)))
	box.shadow_offset = Vector2(0.0, UIKit.px(2.0))
	return box


func _choice_card(text: String) -> Button:
	var node: Button = Button.new()
	node.name = "Choice_%s" % text
	node.text = text
	node.focus_mode = Control.FOCUS_NONE
	node.clip_text = false
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var w: float = _lv(148.0, 112.0, 92.0)
	var h: float = _lv(88.0, 88.0, 88.0)
	node.custom_minimum_size = Vector2(
		maxf(UIKit.px(w), _touch_floor()), maxf(UIKit.px(h), _touch_floor()))
	node.add_theme_font_override("font", UIKit.font_display_face())
	node.add_theme_font_size_override("font_size", _fs(26, 26))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_focus_color", "font_disabled_color"]:
		node.add_theme_color_override(state, INK)
	_set_choice_style(node, "normal")
	return node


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
	node.add_theme_font_size_override("font_size", _fs(18, 18))
	var ink: Color = CREAM if primary else INK
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		node.add_theme_color_override(state, ink)
	var fill: Color = GREEN if primary else CREAM
	var edge: Color = Color(0.12, 0.36, 0.18) if primary else WOOD_DARK
	var normal: StyleBoxFlat = _flat_box(fill, int(round(UIKit.px(20.0))))
	normal.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	normal.border_color = edge
	normal.content_margin_left = UIKit.px(12.0)
	normal.content_margin_right = UIKit.px(12.0)
	normal.content_margin_top = UIKit.px(4.0)
	normal.content_margin_bottom = UIKit.px(4.0)
	node.add_theme_stylebox_override("normal", normal)
	var hover: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	hover.bg_color = fill.lightened(0.10)
	node.add_theme_stylebox_override("hover", hover)
	var pressed: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	pressed.bg_color = fill.darkened(0.12)
	node.add_theme_stylebox_override("pressed", pressed)
	node.add_theme_stylebox_override("hover_pressed", pressed.duplicate())
	node.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return node


func _listen_button() -> Button:
	var node: Button = Button.new()
	node.text = "LISTEN"
	node.focus_mode = Control.FOCUS_NONE
	node.clip_text = false
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.icon = ArtLibrary.UI_ACTIVITY_SOUND
	node.add_theme_constant_override("icon_max_width", int(round(UIKit.px(24.0))))
	node.add_theme_constant_override("h_separation", int(round(UIKit.px(6.0))))
	var w: float = _lv(150.0, 118.0, 104.0)
	var h: float = _lv(88.0, 88.0, 88.0)
	node.custom_minimum_size = Vector2(
		maxf(UIKit.px(w), _touch_floor()), maxf(UIKit.px(h), _touch_floor()))
	node.add_theme_font_override("font", UIKit.font_display_face())
	node.add_theme_font_size_override("font_size", _fs(18, 18))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		node.add_theme_color_override(state, CREAM)
	var normal: StyleBoxFlat = _flat_box(BLUE, int(round(UIKit.px(20.0))))
	normal.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	normal.border_color = Color(0.10, 0.28, 0.55)
	normal.content_margin_left = UIKit.px(12.0)
	normal.content_margin_right = UIKit.px(12.0)
	normal.content_margin_top = UIKit.px(4.0)
	normal.content_margin_bottom = UIKit.px(4.0)
	node.add_theme_stylebox_override("normal", normal)
	var hover: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	hover.bg_color = BLUE.lightened(0.12)
	node.add_theme_stylebox_override("hover", hover)
	var pressed: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	pressed.bg_color = BLUE.darkened(0.20)
	pressed.border_color = Color(0.06, 0.18, 0.38)
	node.add_theme_stylebox_override("pressed", pressed)
	node.add_theme_stylebox_override("hover_pressed", pressed.duplicate())
	node.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return node


func _hint_button() -> Button:
	var node: Button = Button.new()
	node.text = "HINT"
	node.focus_mode = Control.FOCUS_NONE
	node.clip_text = false
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var w: float = _lv(150.0, 118.0, 104.0)
	var h: float = _lv(88.0, 88.0, 88.0)
	node.custom_minimum_size = Vector2(
		maxf(UIKit.px(w), _touch_floor()), maxf(UIKit.px(h), _touch_floor()))
	node.add_theme_font_override("font", UIKit.font_display_face())
	node.add_theme_font_size_override("font_size", _fs(18, 18))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		node.add_theme_color_override(state, Color(0.42, 0.24, 0.04))
	var normal: StyleBoxFlat = _flat_box(GOLD, int(round(UIKit.px(20.0))))
	normal.set_border_width_all(maxi(3, int(round(UIKit.px(3.0)))))
	normal.border_color = GOLD_EDGE
	normal.content_margin_left = UIKit.px(12.0)
	normal.content_margin_right = UIKit.px(12.0)
	normal.content_margin_top = UIKit.px(4.0)
	normal.content_margin_bottom = UIKit.px(4.0)
	normal.shadow_color = Color(0.36, 0.24, 0.06, 0.24)
	normal.shadow_size = int(round(UIKit.px(4.0)))
	normal.shadow_offset = Vector2(0.0, UIKit.px(2.0))
	node.add_theme_stylebox_override("normal", normal)
	var hover: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(1.0, 0.99, 0.86)
	node.add_theme_stylebox_override("hover", hover)
	var pressed: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.96, 0.87, 0.58)
	node.add_theme_stylebox_override("pressed", pressed)
	node.add_theme_stylebox_override("hover_pressed", pressed.duplicate())
	node.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return node


## Small hand-drawn bulb: recognisable at every landscape size without a new asset.
class HintBulb extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		if r.size.x <= 1.0 or r.size.y <= 1.0:
			return
		var centre: Vector2 = Vector2(r.size.x * 0.5, r.size.y * 0.48)
		var radius: float = minf(r.size.x, r.size.y) * 0.26
		var ray_width: float = maxf(1.5, UIKit.px(2.0))
		for index: int in 8:
			var angle: float = TAU * float(index) / 8.0
			var direction: Vector2 = Vector2(cos(angle), sin(angle))
			draw_line(centre + direction * radius * 1.24,
				centre + direction * radius * 1.58, GOLD_EDGE, ray_width, true)
		draw_circle(centre, radius, Color(1.0, 0.85, 0.28))
		draw_arc(centre, radius, 0.0, TAU, 24, Color(0.62, 0.38, 0.06),
			maxf(1.5, UIKit.px(2.0)), true)
		var base_y: float = centre.y + radius * 0.86
		var base_h: float = r.size.y * 0.13
		var base_w: float = radius * 0.52
		var base: PackedVector2Array = PackedVector2Array([
			Vector2(centre.x - base_w, base_y), Vector2(centre.x + base_w, base_y),
			Vector2(centre.x + base_w * 0.72, base_y + base_h),
			Vector2(centre.x - base_w * 0.72, base_y + base_h)])
		draw_colored_polygon(base, Color(0.70, 0.44, 0.14))


class BubbleTail extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		if r.size.x <= 1.0 or r.size.y <= 1.0:
			return
		var points: PackedVector2Array = PackedVector2Array([
			Vector2(0.0, 0.0), Vector2(r.size.x, 0.0), Vector2(r.size.x * 0.35, r.size.y)])
		draw_colored_polygon(points, CREAM)
		points.append(points[0])
		draw_polyline(points, Color(0.92, 0.66, 0.28), maxf(1.0, UIKit.px(2.0)), true)
