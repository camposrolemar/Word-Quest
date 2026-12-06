class_name WordCornerSimulate
extends Control
## Session 1 - HOME / SIMULATE: Sentence Listening and Guided Word Identification.
##
## This is the third Session 1 activity. It teaches high-frequency words INSIDE meaningful
## sentences: the learner sees a picture, hears the sentence, follows the highlighted words,
## and taps the requested word in the displayed sentence. It is not a two-card matching
## game (EXPLORE) and not the five-card introduction (LEARN).
##
## It is hosted by ActivityOverlay3D over the live village and returns to the Session 1
## four-activity hub. Results are stored in the separate `home_word_corner["step3"]` record.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")

const HUB_SCENE: String = "res://scenes/ui/HomeWordCorner.tscn"
const ART_ROOM: Texture2D = preload("res://assets/art/word_corner/room_interior.svg")
const ART_GUIDE: Texture2D = preload("res://assets/art/word_corner/guide_girl.svg")
const ART_BAG: Texture2D = preload("res://assets/art/word_corner/bag_picture.svg")
const ART_BOOK: Texture2D = preload("res://assets/art/word_corner/clue_book.svg")
const ART_TOY: Texture2D = preload("res://assets/art/word_corner/toy_picture.svg")
const ART_RED_BAG: Texture2D = preload("res://assets/art/word_corner/red_bag_picture.svg")
const ART_BAG_HERE: Texture2D = preload("res://assets/art/word_corner/bag_here_picture.svg")
const ART_CHILD_ROOM: Texture2D = preload("res://assets/art/word_corner/child_room_picture.svg")
const ART_CHILD_DOOR: Texture2D = preload("res://assets/art/word_corner/child_door_picture.svg")
const ART_BOOK_HERE: Texture2D = preload("res://assets/art/word_corner/book_here_picture.svg")

## Picture key -> illustration. Every item gets a picture that matches its sentence.
const PICTURES: Dictionary = {
	"bag": ART_BAG,
	"toy": ART_TOY,
	"book": ART_BOOK,
	"red_bag": ART_RED_BAG,
	"bag_here": ART_BAG_HERE,
	"child_room": ART_CHILD_ROOM,
	"child_door": ART_CHILD_DOOR,
	"book_here": ART_BOOK_HERE,
}
const PICTURE_CAPTIONS: Dictionary = {
	"bag": "a bag",
	"toy": "a toy",
	"book": "a book",
	"red_bag": "a red bag",
	"bag_here": "the bag is here",
	"child_room": "going to the room",
	"child_door": "going to the door",
	"book_here": "the book is here",
}

const TARGET_WORDS: Array[String] = ["the", "a", "to", "is", "it"]
const ITEMS: Array = [
	{"sentence": "It is a bag.", "source": "Listen to \"It is a bag.\" Tap it.", "target": "IT", "prompt": "Listen to the sentence. Find and tap the word IT.", "answer": "it", "mode": "listen", "picture": "bag"},
	{"sentence": "It is a bag.", "source": "Listen to \"It is a bag.\" Tap is.", "target": "IS", "prompt": "Listen to the sentence. Find and tap the word IS.", "answer": "is", "mode": "listen", "picture": "bag"},
	{"sentence": "It is a bag.", "source": "Listen to \"It is a bag.\" Tap a.", "target": "A", "prompt": "Listen to the sentence. Find and tap the word A.", "answer": "a", "mode": "listen", "picture": "bag"},
	{"sentence": "The bag is here.", "source": "Listen to \"The bag is here.\" Tap the.", "target": "THE", "prompt": "Listen to the sentence. Find and tap the word THE.", "answer": "the", "mode": "listen", "picture": "bag_here"},
	{"sentence": "I go to the room.", "source": "Listen to \"I go to the room.\" Tap to.", "target": "TO", "prompt": "Listen to the sentence. Find and tap the word TO.", "answer": "to", "mode": "listen", "picture": "child_room"},
	{"sentence": "It is a toy.", "source": "Listen to \"It is a toy.\" Tap it.", "target": "IT", "prompt": "Listen to the sentence. Find and tap the word IT.", "answer": "it", "mode": "listen", "picture": "toy"},
	{"sentence": "It is a toy.", "source": "Listen to \"It is a toy.\" Tap is.", "target": "IS", "prompt": "Listen to the sentence. Find and tap the word IS.", "answer": "is", "mode": "listen", "picture": "toy"},
	{"sentence": "It is a book.", "source": "Listen to \"It is a book.\" Tap a.", "target": "A", "prompt": "Listen to the sentence. Find and tap the word A.", "answer": "a", "mode": "listen", "picture": "book"},
	{"sentence": "The bag is red.", "source": "Listen to \"The bag is red.\" Tap the.", "target": "THE", "prompt": "Listen to the sentence. Find and tap the word THE.", "answer": "the", "mode": "listen", "picture": "red_bag"},
	{"sentence": "I go to the door.", "source": "Listen to \"I go to the door.\" Tap to.", "target": "TO", "prompt": "Listen to the sentence. Find and tap the word TO.", "answer": "to", "mode": "listen", "picture": "child_door"},
	{"sentence": "It is a bag.", "source": "Look at \"It is a bag.\" Tap the first word.", "target": "IT", "prompt": "Look at the sentence. Find and tap the first word: IT.", "answer": "It", "mode": "look", "picture": "bag"},
	{"sentence": "It is a bag.", "source": "Look at \"It is a bag.\" Tap is.", "target": "IS", "prompt": "Look at the sentence. Find and tap the word IS.", "answer": "is", "mode": "look", "picture": "bag"},
	{"sentence": "It is a bag.", "source": "Look at \"It is a bag.\" Tap a.", "target": "A", "prompt": "Look at the sentence. Find and tap the word A.", "answer": "a", "mode": "look", "picture": "bag"},
	{"sentence": "The bag is red.", "source": "Look at \"The bag is red.\" Tap the first word.", "target": "THE", "prompt": "Look at the sentence. Find and tap the first word: THE.", "answer": "The", "mode": "look", "picture": "red_bag"},
	{"sentence": "The bag is red.", "source": "Look at \"The bag is red.\" Tap is.", "target": "IS", "prompt": "Look at the sentence. Find and tap the word IS.", "answer": "is", "mode": "look", "picture": "red_bag"},
	{"sentence": "I go to the room.", "source": "Look at \"I go to the room.\" Tap to.", "target": "TO", "prompt": "Look at the sentence. Find and tap the word TO.", "answer": "to", "mode": "look", "picture": "child_room"},
	{"sentence": "It is a toy.", "source": "Look at \"It is a toy.\" Tap the first word.", "target": "IT", "prompt": "Look at the sentence. Find and tap the first word: IT.", "answer": "It", "mode": "look", "picture": "toy"},
	{"sentence": "It is a toy.", "source": "Look at \"It is a toy.\" Tap a.", "target": "A", "prompt": "Look at the sentence. Find and tap the word A.", "answer": "a", "mode": "look", "picture": "toy"},
	{"sentence": "The book is here.", "source": "Look at \"The book is here.\" Tap the.", "target": "THE", "prompt": "Look at the sentence. Find and tap the word THE.", "answer": "the", "mode": "look", "picture": "book_here"},
	{"sentence": "I go to the door.", "source": "Look at \"I go to the door.\" Tap to.", "target": "TO", "prompt": "Look at the sentence. Find and tap the word TO.", "answer": "to", "mode": "look", "picture": "child_door"},
]

const INSTRUCTIONS: Array[String] = [
	"Listen carefully as the app reads the sentence.",
	"Look at the picture to understand what the sentence is about.",
	"When asked, tap the correct word: it, is, or a.",
	"Listen again and follow the highlighted words as the sentence is read aloud.",
	"Read the sentence aloud with the app and earn a star for each correct answer.",
]
const REMINDER: String = (
	"Listen carefully, look at the picture, and use the words in the sentence "
	+ "to help you understand its meaning. Have fun learning!"
)
const WELCOME_TEXT: String = "Listen to the sentence, then find the word in the sentence!"
const DESTINATION_TEXT: String = "DESTINATION: HOME"
const HOME_TEXT: String = "HOME"
const FALLBACK_NAME: String = "Learner"

## Strategy hints teach WHAT TO DO without naming the requested word. The prompt above
## already states the target, so the hint explains the action instead of repeating it.
const LISTEN_HINT: String = "Listen carefully. Find the same word in the sentence."
const LOOK_HINT: String = "Look closely at the sentence. Find the word being asked for."
const HINT_TITLE: String = "HINT"

## Short, encouraging reactions reuse the guide's existing speech bubble.
const GUIDE_CORRECT_TEXT: String = "Great job! Well done!"
const GUIDE_WRONG_TEXT: String = "Good try! Listen again."

const INK: Color = Color(0.18, 0.12, 0.07)
const CREAM: Color = Color(1.0, 0.98, 0.92)
const WOOD: Color = Color(0.66, 0.44, 0.24)
const WOOD_DARK: Color = Color(0.27, 0.15, 0.07)
const LEAF: Color = Color(0.20, 0.55, 0.28)
const LEAF_DEEP: Color = Color(0.12, 0.36, 0.18)
const BLUE: Color = Color(0.17, 0.46, 0.82)
const GREEN: Color = Color(0.20, 0.58, 0.30)
const RED: Color = Color(0.72, 0.26, 0.24)
const HINT_GOLD: Color = Color(1.0, 0.94, 0.72)
const HINT_EDGE: Color = Color(0.82, 0.56, 0.12)

## Answer-card colours describe only state, never the identity of the word. Every
## unanswered card is the same warm cream; feedback and read-along use distinct hues.
const WORD_NORMAL_COLOR: Color = Color(1.0, 0.96, 0.84)
const WORD_HOVER_COLOR: Color = Color(1.0, 0.99, 0.93)
const WORD_PRESSED_COLOR: Color = Color(0.94, 0.88, 0.72)
const WORD_READALONG_COLOR: Color = Color(1.0, 0.88, 0.55)
const WORD_CORRECT_COLOR: Color = Color(0.84, 0.96, 0.87)
const WORD_WRONG_COLOR: Color = Color(1.0, 0.82, 0.85)
const BADGE_COLORS: Array[Color] = [
	Color(0.95, 0.48, 0.66), Color(0.97, 0.66, 0.25), Color(0.36, 0.69, 0.38),
	Color(0.62, 0.44, 0.83), Color(0.27, 0.58, 0.86),
]

## Test hook: keeps the navigation test's SubViewport tree intact when HOME is pressed.
static var suppress_navigation: bool = false
## Test hook to shorten the word-following animation in automated tests.
static var highlight_seconds: float = 0.42

## Public state for regression tests.
var item_index: int = 0
var stars: int = 0
var missed: Array[String] = []
var answered: bool = false
var completed: bool = false
var home_press_count: int = 0
var last_sentence_request: String = ""
var last_sentence_play_ok: bool = false
var last_tapped_word: String = ""
var last_highlight_word: String = ""
var read_along_done: bool = false

var _generation: int = 0
var _correct_button: Button = null
var _feedback_label: Label = null
var _word_buttons: Array[Button] = []
var _word_tokens: Array[String] = []
var _status_label: Label = null
var _welcome_label: Label = null
var _star_label: Label = null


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


## Responsive font size in actual canvas pixels. UIKit's global scale alone makes Grade 3
## support text unreadably small on 800x600 windows, so supporting copy gets a mobile floor.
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
		base = (
			maxi(mobile, int(round(float(desktop) * 0.95))) if width >= 900.0
			else mobile)
	if _compact_landscape():
		# Scale supporting type with the available height, with a hard floor that keeps
		# Grade-3 text legible on an 800x450 landscape window.
		var ratio: float = clampf(view.y / 680.0, 0.66, 1.0)
		if _narrow_landscape():
			ratio *= 0.84
		return maxi(11, int(round(float(base) * ratio)))
	return base


func _mobile() -> bool:
	return _layout_size().x < 900.0


func _portrait() -> bool:
	var view: Vector2 = _layout_size()
	return view.y > view.x


## Landscape phones are short; a deliberately compact layout keeps the whole lesson on
## one screen instead of relying on vertical scrolling.
func _compact_landscape() -> bool:
	return not _portrait() and _layout_size().y <= 720.0


## Very narrow landscape windows need tighter type and spacing even though they are short.
func _narrow_landscape() -> bool:
	return _compact_landscape() and _layout_size().x <= 900.0


func _on_viewport_resized() -> void:
	_rebuild()


func _clear() -> void:
	_generation += 1
	Session1Audio.stop_voice()
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_feedback_label = null
	_word_buttons.clear()
	_word_tokens.clear()
	_status_label = null
	_welcome_label = null
	_star_label = null
	_correct_button = null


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
	var wash: ColorRect = UIKit.rect(Color(1.0, 0.97, 0.90, 0.12))
	wash.name = "RoomWash"
	UIKit.full_rect(wash)
	add_child(wash)

	# On short landscape windows the full teaching story cannot fit at Grade-3 font
	# sizes. A vertical page scroll keeps every instruction reachable instead of
	# shrinking the text until it is unreadable.
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "PageScroll"
	UIKit.full_rect(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# Landscape phones must show the whole activity at once. Only portrait keeps the
	# scroll fallback for narrow/tall devices.
	scroll.vertical_scroll_mode = (
		ScrollContainer.SCROLL_MODE_AUTO if _portrait()
		else ScrollContainer.SCROLL_MODE_DISABLED)
	var scroll_bar: VScrollBar = scroll.get_v_scroll_bar()
	var track: StyleBoxFlat = _flat_box(
		Color(0.95, 0.89, 0.76, 0.65), int(round(UIKit.px(6.0))))
	track.content_margin_left = UIKit.px(4.0)
	track.content_margin_right = UIKit.px(4.0)
	scroll_bar.add_theme_stylebox_override("scroll", track)
	var thumb: StyleBoxFlat = _flat_box(
		Color(0.70, 0.48, 0.22, 0.85), int(round(UIKit.px(6.0))))
	thumb.content_margin_left = UIKit.px(4.0)
	thumb.content_margin_right = UIKit.px(4.0)
	scroll_bar.add_theme_stylebox_override("grabber", thumb)
	scroll_bar.add_theme_stylebox_override("grabber_highlight", thumb.duplicate())
	add_child(scroll)

	var page: MarginContainer = MarginContainer.new()
	page.name = "Page"
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var side: float = clampf(UIKit.safe_inset(size.x, true), 14.0, 34.0)
	var vertical: float = (
		_lv(8.0, 2.0, 1.0) if _compact_landscape()
		else clampf(UIKit.safe_inset(size.y, false), 5.0, 8.0))
	page.add_theme_constant_override("margin_left", int(round(UIKit.px(side))))
	page.add_theme_constant_override("margin_right", int(round(UIKit.px(side))))
	page.add_theme_constant_override("margin_top", int(round(UIKit.px(vertical))))
	page.add_theme_constant_override("margin_bottom", int(round(UIKit.px(vertical))))
	scroll.add_child(page)

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "PageColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Landscape fills the viewport so the bottom balance spacer can anchor the guidance
	# to the lower edge. Portrait shrink-wraps so the ScrollContainer measures the real
	# height of every section, including the instructions.
	column.size_flags_vertical = (
		Control.SIZE_EXPAND_FILL if not _portrait() else Control.SIZE_SHRINK_BEGIN)
	column.add_theme_constant_override("separation", int(
		round(UIKit.px(_lv(4.0, 2.0, 0.0)))))
	page.add_child(column)

	column.add_child(_build_top_row())
	column.add_child(_build_header())
	# Three equal flexible gaps distribute spare landscape height instead of piling it
	# all into one large band above the instructions. They collapse to zero when the
	# compact layout already fills the viewport.
	var header_balance: Control = UIKit.spacer(0.0, true)
	header_balance.name = "HeaderBalance"
	column.add_child(header_balance)
	column.add_child(_build_teaching() if not completed else _build_completion())
	var bottom_balance: Control = UIKit.spacer(0.0, true)
	bottom_balance.name = "BottomBalance"
	column.add_child(bottom_balance)
	column.add_child(_build_instructions())
	var floor_balance: Control = UIKit.spacer(0.0, true)
	floor_balance.name = "FloorBalance"
	column.add_child(floor_balance)
	_start_item(false)


# -----------------------------------------------------------------------------
# Header
# -----------------------------------------------------------------------------

func _build_top_row() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "TopRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	var sign: PanelContainer = PanelContainer.new()
	sign.name = "DestinationSign"
	var wood: StyleBoxFlat = _flat_box(WOOD, 14.0)
	wood.set_border_width_all(maxi(3, int(round(UIKit.px(5.0)))))
	wood.border_color = WOOD_DARK
	wood.content_margin_left = UIKit.px(16.0)
	wood.content_margin_right = UIKit.px(16.0)
	wood.content_margin_top = UIKit.px(5.0)
	wood.content_margin_bottom = UIKit.px(6.0)
	wood.shadow_color = Color(0.10, 0.05, 0.02, 0.24)
	wood.shadow_size = int(round(UIKit.px(5.0)))
	wood.shadow_offset = Vector2(0.0, UIKit.px(3.0))
	sign.add_theme_stylebox_override("panel", wood)
	var sign_row: HBoxContainer = HBoxContainer.new()
	sign_row.add_theme_constant_override("separation", int(round(UIKit.px(7.0))))
	sign.add_child(sign_row)
	var house: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_ICON_HOME, Vector2(UIKit.px(24.0), UIKit.px(24.0)))
	house.modulate = Color(1.0, 0.92, 0.72)
	sign_row.add_child(house)
	var label: Label = UIKit.display_label(DESTINATION_TEXT, 19, CREAM)
	label.add_theme_font_size_override("font_size", _fs(18, 18))
	label.name = "DestinationLabel"
	label.add_theme_color_override("font_outline_color", WOOD_DARK)
	label.add_theme_constant_override("outline_size", maxi(2, int(round(UIKit.px(2.0)))))
	sign_row.add_child(label)
	row.add_child(sign)

	var spacer: Control = Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)

	var home_w: float = _lv(148.0, 120.0, 108.0)
	var home_h: float = _lv(68.0, 56.0, 48.0)
	var home: Button = _pill_button(HOME_TEXT, true, Vector2(home_w, home_h))
	if _compact_landscape():
		home.custom_minimum_size = Vector2(
			maxf(UIKit.px(home_w), 104.0), maxf(UIKit.px(home_h), 44.0))
	home.name = "HomeButton"
	home.icon = ArtLibrary.UI_ICON_HOME
	home.add_theme_constant_override("icon_max_width", int(round(UIKit.px(26.0))))
	home.add_theme_constant_override("h_separation", int(round(UIKit.px(8.0))))
	home.pressed.connect(_on_home_pressed)
	row.add_child(home)
	return row


func _build_header() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "HeaderRow"
	row.custom_minimum_size = Vector2(0.0, UIKit.px(_lv(162.0, 112.0, 92.0)))
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))

	var spacer: Control = Control.new()
	spacer.name = "HeaderLeftSpacer"
	spacer.custom_minimum_size = Vector2(UIKit.px(_lv(210.0, 150.0, 110.0)), 0.0)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)

	var centre: VBoxContainer = VBoxContainer.new()
	centre.name = "TitleCentre"
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centre.alignment = BoxContainer.ALIGNMENT_CENTER
	centre.add_theme_constant_override("separation", int(round(UIKit.px(3.0))))
	row.add_child(centre)

	var sign_size: Vector2 = UIKit.svec(Vector2(
		_lv(300.0, 230.0, 200.0), _lv(158.0, 108.0, 88.0)))
	var sign: TextureRect = TextureRect.new()
	sign.name = "TitleSign"
	sign.texture = ArtLibrary.UI_LOGO_SIGN
	sign.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sign.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sign.custom_minimum_size = sign_size
	sign.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	centre.add_child(sign)
	var profile_name: String = GameState.player_name.strip_edges()
	if profile_name.is_empty():
		profile_name = FALLBACK_NAME
	var text: String = "%s's Word Corner" % profile_name
	var inner: Rect2 = ArtLibrary.logo_inner_rect(Rect2(Vector2.ZERO, sign_size))
	# Keep the exact full string as hidden live text for tests and accessibility. Two
	# cream Fredoka lines keep the title at a readable 22px on every supported size.
	var title: Label = Label.new()
	title.name = "PlayerTitle"
	title.text = text
	title.visible = false
	sign.add_child(title)

	var name_line: Label = UIKit.display_label(
		"%s's" % profile_name, 22, Color(1.0, 0.95, 0.78))
	name_line.name = "TitleName"
	name_line.add_theme_color_override("font_outline_color", Color(0.24, 0.11, 0.04))
	name_line.add_theme_constant_override("outline_size", maxi(2, int(round(UIKit.px(3.0)))))
	name_line.add_theme_font_size_override("font_size", _fs(24, 22))
	name_line.position = Vector2(inner.position.x, inner.position.y)
	name_line.size = Vector2(inner.size.x, inner.size.y * 0.44)
	var word_line: Label = UIKit.display_label(
		"Word Corner", 22, Color(1.0, 0.95, 0.78))
	word_line.name = "TitleWords"
	word_line.add_theme_color_override("font_outline_color", Color(0.24, 0.11, 0.04))
	word_line.add_theme_constant_override("outline_size", maxi(2, int(round(UIKit.px(3.0)))))
	word_line.add_theme_font_size_override("font_size", _fs(24, 22))
	word_line.position = Vector2(inner.position.x, inner.position.y + inner.size.y * 0.48)
	word_line.size = Vector2(inner.size.x, inner.size.y * 0.46)
	sign.add_child(name_line)
	sign.add_child(word_line)

	var words: PanelContainer = PanelContainer.new()
	words.name = "TargetWords"
	words.custom_minimum_size = Vector2(
		UIKit.px(_lv(410.0, 340.0, 300.0)),
		UIKit.px(_lv(30.0, 22.0, 18.0)))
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
	word_row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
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

	var guide_slot: Control = Control.new()
	guide_slot.name = "GuideArea"
	guide_slot.custom_minimum_size = Vector2(
		UIKit.px(_lv(320.0, 250.0, 200.0)),
		UIKit.px(_lv(160.0, 112.0, 92.0)))
	guide_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(guide_slot)
	var guide_h: float = _lv(191.0, 125.0, 108.0)
	var guide_w: float = _lv(118.0, 78.0, 68.0)
	var figure: TextureRect = ArtLibrary.sprite(
		ART_GUIDE, Vector2(UIKit.px(guide_w), UIKit.px(guide_h)))
	figure.name = "GuideFigure"
	figure.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	figure.offset_left = -UIKit.px(guide_w + 14.0)
	figure.offset_right = -UIKit.px(4.0)
	figure.offset_top = -UIKit.px(guide_h)
	figure.offset_bottom = -UIKit.px(2.0)
	guide_slot.add_child(figure)
	var bubble: PanelContainer = PanelContainer.new()
	bubble.name = "WelcomeBubble"
	bubble.set_anchors_preset(Control.PRESET_TOP_LEFT)
	bubble.offset_left = UIKit.px(4.0)
	bubble.offset_right = UIKit.px(_lv(178.0, 140.0, 116.0))
	bubble.offset_top = UIKit.px(_lv(6.0, 4.0, 2.0))
	bubble.offset_bottom = UIKit.px(_lv(66.0, 52.0, 44.0))
	var bb: StyleBoxFlat = _flat_box(CREAM, 14.0)
	bb.set_border_width_all(maxi(2, int(round(UIKit.px(2.0)))))
	bb.border_color = Color(0.92, 0.66, 0.28)
	bb.content_margin_left = UIKit.px(8.0)
	bb.content_margin_right = UIKit.px(8.0)
	bb.content_margin_top = UIKit.px(4.0)
	bb.content_margin_bottom = UIKit.px(4.0)
	bubble.add_theme_stylebox_override("panel", bb)
	var bubble_text: Label = UIKit.body_medium_label(WELCOME_TEXT, 14, true, true)
	bubble_text.name = "WelcomeText"
	bubble_text.add_theme_font_size_override("font_size", _fs(14, 15))
	bubble_text.add_theme_color_override("font_color", INK)
	bubble_text.add_theme_constant_override("outline_size", 0)
	bubble.add_child(bubble_text)
	_welcome_label = bubble_text
	guide_slot.add_child(bubble)
	var tail: BubbleTail = BubbleTail.new()
	tail.name = "BubbleTail"
	tail.set_anchors_preset(Control.PRESET_TOP_LEFT)
	tail.offset_left = UIKit.px(_lv(144.0, 112.0, 92.0))
	tail.offset_right = UIKit.px(_lv(178.0, 140.0, 116.0))
	tail.offset_top = UIKit.px(_lv(66.0, 52.0, 44.0))
	tail.offset_bottom = UIKit.px(_lv(82.0, 64.0, 54.0))
	guide_slot.add_child(tail)
	return row


# -----------------------------------------------------------------------------
# Teaching / gameplay
# -----------------------------------------------------------------------------

## A warm, self-contained HINT card sits directly above the sentence and word cards.
## Its lightbulb and label make the guidance unmistakable before the learner taps.
func _build_hint() -> Control:
	var listening: bool = str(_current_item().get("mode", "listen")) == "listen"
	var guidance: String = LISTEN_HINT if listening else LOOK_HINT
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "HintPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = _flat_box(HINT_GOLD, int(round(UIKit.px(14.0))))
	box.set_border_width_all(maxi(2, int(round(UIKit.px(2.0)))))
	box.border_color = HINT_EDGE
	box.content_margin_left = UIKit.px(8.0)
	box.content_margin_right = UIKit.px(8.0)
	box.content_margin_top = UIKit.px(3.0)
	box.content_margin_bottom = UIKit.px(3.0)
	box.shadow_color = Color(0.36, 0.24, 0.06, 0.20)
	box.shadow_size = int(round(UIKit.px(4.0)))
	box.shadow_offset = Vector2(0.0, UIKit.px(2.0))
	panel.add_theme_stylebox_override("panel", box)
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "HintRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	panel.add_child(row)

	var bulb_px: float = _lv(26.0, 22.0, 18.0)
	var bulb: HintBulb = HintBulb.new()
	bulb.name = "HintBulb"
	bulb.custom_minimum_size = Vector2(UIKit.px(bulb_px), UIKit.px(bulb_px))
	bulb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bulb)

	var tag: Label = UIKit.display_label(HINT_TITLE, 15, Color(0.50, 0.28, 0.04))
	tag.name = "HintLabel"
	tag.add_theme_font_size_override("font_size", _fs(15, 16))
	tag.add_theme_constant_override("outline_size", 0)
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(tag)

	var body: Label = UIKit.body_medium_label(guidance, 14, true, true)
	body.name = "HintText"
	body.add_theme_font_size_override("font_size", _fs(16, 18))
	body.add_theme_color_override("font_color", Color(0.36, 0.22, 0.07))
	body.add_theme_constant_override("outline_size", 0)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(body)
	return panel


func _build_teaching() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "TeachingPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var box: StyleBoxFlat = _flat_box(CREAM, int(round(UIKit.px(16.0))))
	box.set_border_width_all(maxi(2, int(round(UIKit.px(2.0)))))
	box.border_color = Color(0.84, 0.60, 0.28)
	box.content_margin_left = UIKit.px(12.0)
	box.content_margin_right = UIKit.px(12.0)
	box.content_margin_top = UIKit.px(6.0)
	box.content_margin_bottom = UIKit.px(6.0)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.16)
	box.shadow_size = int(round(UIKit.px(5.0)))
	box.shadow_offset = Vector2(0.0, UIKit.px(3.0))
	panel.add_theme_stylebox_override("panel", box)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(
		round(UIKit.px(_lv(8.0, 4.0, 2.0)))))
	panel.add_child(column)

	var top: HBoxContainer = HBoxContainer.new()
	top.name = "ProgressRow"
	top.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	column.add_child(top)
	var progress: Label = UIKit.display_label(
		"Item %d of %d" % [item_index + 1, ITEMS.size()], 19, INK)
	progress.name = "ProgressText"
	progress.add_theme_font_size_override("font_size", _fs(19, 18))
	progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(progress)
	var star_row: HBoxContainer = HBoxContainer.new()
	star_row.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	top.add_child(star_row)
	star_row.add_child(ArtLibrary.sprite(
		ArtLibrary.UI_STAR, Vector2(UIKit.px(22.0), UIKit.px(22.0))))
	var star_label: Label = UIKit.display_label("Stars: %d / %d" % [stars, ITEMS.size()], 19,
		Color(0.48, 0.30, 0.08))
	star_label.name = "StarCount"
	star_label.add_theme_font_size_override("font_size", _fs(19, 18))
	star_row.add_child(star_label)
	_star_label = star_label

	var body: BoxContainer = (
		VBoxContainer.new() if _portrait() else HBoxContainer.new())
	body.name = "TeachingBody"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", int(
		round(UIKit.px(_lv(14.0, 8.0, 4.0)))))
	column.add_child(body)

	var picture: PanelContainer = PanelContainer.new()
	picture.name = "PicturePanel"
	picture.custom_minimum_size = Vector2(
		UIKit.px(_lv(170.0, 122.0, 100.0)),
		UIKit.px(_lv(184.0, 132.0, 108.0)))
	var pic_box: StyleBoxFlat = _flat_box(Color(1.0, 0.97, 0.88), int(round(UIKit.px(18.0))))
	pic_box.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	pic_box.border_color = Color(0.70, 0.50, 0.24)
	pic_box.shadow_color = Color(0.10, 0.05, 0.02, 0.14)
	pic_box.shadow_size = int(round(UIKit.px(4.0)))
	pic_box.shadow_offset = Vector2(0.0, UIKit.px(2.0))
	picture.add_theme_stylebox_override("panel", pic_box)
	var pic_col: VBoxContainer = VBoxContainer.new()
	pic_col.alignment = BoxContainer.ALIGNMENT_CENTER
	picture.add_child(pic_col)
	var picture_key: String = str(_current_item().get("picture", "bag"))
	var picture_texture: Texture2D = PICTURES.get(picture_key, ART_BAG) as Texture2D
	var picture_px: float = _lv(150.0, 104.0, 84.0)
	var bag: TextureRect = ArtLibrary.sprite(
		picture_texture, Vector2(UIKit.px(picture_px), UIKit.px(picture_px)))
	bag.name = "BagPicture"
	bag.set_meta("picture_key", picture_key)
	bag.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pic_col.add_child(bag)
	var pic_caption: Label = UIKit.body_medium_label(
		str(PICTURE_CAPTIONS.get(picture_key, "a bag")), 14, true)
	pic_caption.add_theme_font_size_override("font_size", _fs(16, 16))
	pic_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pic_caption.add_theme_color_override("font_color", INK)
	pic_caption.add_theme_constant_override("outline_size", 0)
	pic_col.add_child(pic_caption)
	body.add_child(picture)

	var right: VBoxContainer = VBoxContainer.new()
	right.name = "SentenceColumn"
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", int(
		round(UIKit.px(_lv(4.0, 2.0, 1.0)))))
	body.add_child(right)

	var prompt: Label = UIKit.body_medium_label(_current_item()["prompt"], 18, true, true)
	prompt.name = "PromptText"
	prompt.add_theme_font_size_override("font_size", _fs(18, 18))
	prompt.add_theme_color_override("font_color", Color(0.34, 0.18, 0.07))
	prompt.add_theme_constant_override("outline_size", 0)
	right.add_child(prompt)

	# One cream card holds the listening control and the sentence so they read as a
	# single teaching action rather than separate unrelated controls.
	var sentence_card: PanelContainer = PanelContainer.new()
	sentence_card.name = "SentenceCard"
	var card_box: StyleBoxFlat = _flat_box(Color(1.0, 0.99, 0.94), int(round(UIKit.px(18.0))))
	card_box.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	card_box.border_color = Color(0.80, 0.58, 0.28)
	card_box.shadow_color = Color(0.10, 0.05, 0.02, 0.14)
	card_box.shadow_size = int(round(UIKit.px(5.0)))
	card_box.shadow_offset = Vector2(0.0, UIKit.px(3.0))
	card_box.content_margin_left = UIKit.px(14.0)
	card_box.content_margin_right = UIKit.px(14.0)
	card_box.content_margin_top = UIKit.px(_lv(10.0, 8.0, 5.0))
	card_box.content_margin_bottom = UIKit.px(_lv(10.0, 8.0, 5.0))
	sentence_card.add_theme_stylebox_override("panel", card_box)
	var card_column: VBoxContainer = VBoxContainer.new()
	card_column.name = "SentenceCardColumn"
	card_column.add_theme_constant_override("separation", int(
		round(UIKit.px(_lv(4.0, 3.0, 1.0)))))
	sentence_card.add_child(card_column)
	right.add_child(sentence_card)

	var listen_row: HBoxContainer = HBoxContainer.new()
	listen_row.alignment = BoxContainer.ALIGNMENT_CENTER
	listen_row.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	card_column.add_child(listen_row)
	var listen: Button = _listen_button()
	listen.name = "ListenButton"
	listen.pressed.connect(_on_listen_pressed)
	listen_row.add_child(listen)
	_status_label = UIKit.body_medium_label("", 13, true, true)
	_status_label.name = "AudioStatus"
	_status_label.add_theme_font_size_override("font_size", _fs(13, 14))
	_status_label.add_theme_color_override("font_color", Color(0.40, 0.30, 0.18))
	_status_label.add_theme_constant_override("outline_size", 0)
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	listen_row.add_child(_status_label)

	# The strategy hint belongs with the listening/sentence action, not in a distant corner.
	card_column.add_child(_build_hint())

	# Sentence and answer cards share one tight group so they read as a single task.
	var group: VBoxContainer = VBoxContainer.new()
	group.name = "SentenceWordGroup"
	group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	group.add_theme_constant_override("separation", int(
		round(UIKit.px(_lv(3.0, 2.0, 1.0)))))
	card_column.add_child(group)

	var sentence: Label = UIKit.display_label(_current_item()["sentence"], 26, Color(0.18, 0.42, 0.22))
	sentence.name = "SentenceText"
	sentence.add_theme_font_size_override("font_size", _fs(26, 27))
	sentence.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sentence.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sentence.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	group.add_child(sentence)

	var words: HBoxContainer = HBoxContainer.new()
	words.name = "WordRow"
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", int(
		round(UIKit.px(_lv(8.0, 4.0, 2.0)))))
	group.add_child(words)
	_word_buttons.clear()
	_word_tokens.clear()
	for raw: Variant in str(_current_item()["sentence"]).split(" "):
		var token: String = str(raw).strip_edges().trim_suffix(".").trim_suffix(",")
		if token.is_empty():
			continue
		_word_tokens.append(token)
		var button: Button = _word_button(token, _word_buttons.size())
		button.pressed.connect(_on_word_pressed.bind(token, button))
		words.add_child(button)
		_word_buttons.append(button)

	# One fixed-height region reserves the feedback message and NEXT action slot so the
	# teaching panel, picture, word row and instructions never move between states.
	var action_region: HBoxContainer = HBoxContainer.new()
	action_region.name = "ActionRegion"
	action_region.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_region.custom_minimum_size = Vector2(
		0.0, maxf(UIKit.px(_lv(52.0, 44.0, 44.0)), 44.0))
	action_region.alignment = BoxContainer.ALIGNMENT_CENTER
	action_region.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	right.add_child(action_region)

	var feedback: PanelContainer = PanelContainer.new()
	feedback.name = "FeedbackPanel"
	feedback.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	feedback.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Initially transparent: the space is reserved, but no empty coloured strip shows.
	feedback.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_feedback_label = null
	action_region.add_child(feedback)

	var next: Button = _pill_button("NEXT", true, Vector2(120.0, 48.0))
	next.name = "NextButton"
	next.visible = false
	next.custom_minimum_size = Vector2(
		maxf(UIKit.px(120.0), 100.0),
		maxf(UIKit.px(_lv(52.0, 44.0, 44.0)), 44.0))
	next.pressed.connect(_on_next_pressed)
	action_region.add_child(next)
	return panel


func _build_completion() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "CompletionPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.96, 0.84), int(round(UIKit.px(16.0))))
	box.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	box.border_color = Color(0.86, 0.58, 0.22)
	panel.add_theme_stylebox_override("panel", box)
	var column: VBoxContainer = VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	panel.add_child(column)
	var trophy: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_ICON_REWARD, Vector2(UIKit.px(56.0), UIKit.px(56.0)))
	trophy.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(trophy)
	var heading: Label = UIKit.display_label("Activity Complete!", 28, Color(0.22, 0.48, 0.24))
	heading.name = "CompletionTitle"
	column.add_child(heading)
	var score: Label = UIKit.display_label(
		"Stars earned: %d / %d" % [stars, ITEMS.size()], 22, INK)
	score.name = "CompletionScore"
	column.add_child(score)
	var back: Button = _pill_button("BACK TO ACTIVITY HUB", true, Vector2(300.0, 60.0))
	back.name = "BackToHub"
	back.pressed.connect(_on_home_pressed)
	column.add_child(back)
	return panel


func _build_instructions() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "InstructionsPanel"
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	panel.custom_minimum_size = Vector2(
		0.0, UIKit.px(_lv(96.0, 66.0, 50.0)))
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.97, 0.88), int(round(UIKit.px(12.0))))
	box.set_border_width_all(maxi(1, int(round(UIKit.px(2.0)))))
	box.border_color = Color(0.86, 0.64, 0.32)
	box.content_margin_left = UIKit.px(10.0)
	box.content_margin_right = UIKit.px(10.0)
	box.content_margin_top = UIKit.px(4.0)
	box.content_margin_bottom = UIKit.px(4.0)
	panel.add_theme_stylebox_override("panel", box)
	var shell: VBoxContainer = VBoxContainer.new()
	shell.name = "InstructionShell"
	shell.add_theme_constant_override("separation", int(
		round(UIKit.px(_lv(5.0, 2.0, 1.0)))))
	panel.add_child(shell)

	# Landscape uses two balanced columns. Portrait stacks them so the wider text never
	# collapses into narrow strips; the instruction wording is unchanged either way.
	var left: VBoxContainer = VBoxContainer.new()
	left.name = "InstructionColumnLeft"
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", int(
		round(UIKit.px(_lv(4.0, 2.0, 1.0)))))
	var right: VBoxContainer = VBoxContainer.new()
	right.name = "InstructionColumnRight"
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", int(
		round(UIKit.px(_lv(4.0, 2.0, 1.0)))))
	if _portrait():
		shell.add_child(left)
		shell.add_child(right)
	else:
		var columns: HBoxContainer = HBoxContainer.new()
		columns.name = "InstructionColumns"
		columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		columns.add_theme_constant_override("separation", int(
			round(UIKit.px(_lv(14.0, 8.0, 5.0)))))
		shell.add_child(columns)
		columns.add_child(left)
		columns.add_child(right)

	var tile_pastels: Array[Color] = [
		Color(1.0, 0.93, 0.94), Color(1.0, 0.96, 0.86), Color(0.89, 0.97, 0.90),
		Color(0.94, 0.91, 0.99), Color(0.89, 0.95, 1.0)]
	for index: int in INSTRUCTIONS.size():
		var tile: PanelContainer = PanelContainer.new()
		tile.name = "InstructionTile_%d" % (index + 1)
		tile.custom_minimum_size = Vector2(
			0.0, UIKit.px(_lv(58.0, 38.0, 28.0)))
		var tile_box: StyleBoxFlat = _flat_box(tile_pastels[index], int(round(UIKit.px(12.0))))
		tile_box.set_border_width_all(maxi(1, int(round(UIKit.px(2.0)))))
		tile_box.border_color = Color(0.78, 0.56, 0.30)
		var tile_pad: float = _lv(8.0, 4.0, 2.0)
		var tile_pad_v: float = _lv(5.0, 2.0, 1.0)
		tile_box.content_margin_left = UIKit.px(tile_pad)
		tile_box.content_margin_right = UIKit.px(tile_pad)
		tile_box.content_margin_top = UIKit.px(tile_pad_v)
		tile_box.content_margin_bottom = UIKit.px(tile_pad_v)
		tile.add_theme_stylebox_override("panel", tile_box)
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", int(
			round(UIKit.px(_lv(8.0, 4.0, 2.0)))))
		tile.add_child(row)
		var badge: NumberBadge = NumberBadge.new()
		badge.number = index + 1
		badge.badge_color = BADGE_COLORS[index]
		var badge_px: float = _lv(24.0, 18.0, 16.0)
		badge.custom_minimum_size = Vector2(UIKit.px(badge_px), UIKit.px(badge_px))
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(badge)
		var text: Label = UIKit.body_medium_label(INSTRUCTIONS[index], 16, true, true)
		text.name = "InstructionText_%d" % (index + 1)
		text.add_theme_font_size_override("font_size", _fs(16, 17))
		text.custom_minimum_size = Vector2(
			UIKit.px(_lv(120.0, 80.0, 60.0)), 0.0)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.size_flags_vertical = Control.SIZE_EXPAND_FILL
		text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		text.add_theme_color_override("font_color", INK)
		text.add_theme_constant_override("outline_size", 0)
		row.add_child(text)
		if index < 3:
			left.add_child(tile)
		else:
			right.add_child(tile)

	var reminder_panel: PanelContainer = PanelContainer.new()
	reminder_panel.name = "RememberPanel"
	var reminder_box: StyleBoxFlat = _flat_box(Color(1.0, 0.93, 0.76), int(round(UIKit.px(12.0))))
	reminder_box.set_border_width_all(maxi(1, int(round(UIKit.px(2.0)))))
	reminder_box.border_color = Color(0.84, 0.54, 0.18)
	var remember_pad: float = _lv(10.0, 5.0, 3.0)
	var remember_pad_v: float = _lv(5.0, 2.0, 1.0)
	reminder_box.content_margin_left = UIKit.px(remember_pad)
	reminder_box.content_margin_right = UIKit.px(remember_pad)
	reminder_box.content_margin_top = UIKit.px(remember_pad_v)
	reminder_box.content_margin_bottom = UIKit.px(remember_pad_v)
	reminder_panel.add_theme_stylebox_override("panel", reminder_box)
	var reminder_row: HBoxContainer = HBoxContainer.new()
	reminder_row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	reminder_panel.add_child(reminder_row)
	var remember: Label = UIKit.display_label("REMEMBER", 16, Color(0.58, 0.26, 0.08))
	remember.add_theme_font_size_override("font_size", _fs(16, 16))
	remember.add_theme_constant_override("outline_size", 0)
	remember.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	reminder_row.add_child(remember)
	var reminder: Label = UIKit.body_medium_label(REMINDER, 15, true, true)
	reminder.name = "ReminderText"
	reminder.add_theme_font_size_override("font_size", _fs(15, 16))
	reminder.add_theme_color_override("font_color", Color(0.45, 0.24, 0.10))
	reminder.add_theme_constant_override("outline_size", 0)
	reminder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reminder_row.add_child(reminder)
	shell.add_child(reminder_panel)
	return panel


# -----------------------------------------------------------------------------
# Gameplay
# -----------------------------------------------------------------------------

func _current_item() -> Dictionary:
	return ITEMS[clampi(item_index, 0, ITEMS.size() - 1)] as Dictionary


func _start_item(autoplay: bool) -> void:
	_generation += 1
	answered = false
	_correct_button = null
	last_highlight_word = ""
	read_along_done = false
	_clear_feedback()
	if autoplay:
		_on_listen_pressed()


func _on_listen_pressed() -> void:
	if completed:
		return
	_generation += 1
	var generation: int = _generation
	Session1Audio.stop_voice()
	var sentence: String = str(_current_item()["sentence"])
	last_sentence_request = sentence
	last_sentence_play_ok = false
	if Session1Audio.has_sentence(sentence):
		last_sentence_play_ok = Session1Audio.play_sentence(sentence)
		if _status_label != null and is_instance_valid(_status_label):
			_status_label.text = "Listening—follow the highlighted words."
	else:
		if _status_label != null and is_instance_valid(_status_label):
			_status_label.text = "No full recording yet—read along as the words light up."
	_follow_words(generation, answered)


func _follow_words(generation: int, restore_correct: bool = false) -> void:
	for index: int in _word_tokens.size():
		if generation != _generation:
			return
		last_highlight_word = _word_tokens[index]
		_paint_word(index, true)
		await get_tree().create_timer(maxf(0.01, highlight_seconds)).timeout
		if generation != _generation:
			return
		_paint_word(index, false)
	if generation != _generation:
		return
	if restore_correct:
		_style_answer_button(_correct_button, "correct")
		read_along_done = true
		_reveal_next()
	if _status_label != null and is_instance_valid(_status_label):
		# Keep the status line for listening / read-along only. The main prompt already
		# tells the learner what to tap, so no second tapping instruction is repeated.
		_status_label.text = (
			"Now read the sentence aloud with the app!" if restore_correct else "")


func _reveal_next() -> void:
	var next: Button = find_child("NextButton", true, false) as Button
	if next != null:
		next.visible = true


## Short visual acknowledgement only. Every tween is created on its target node so it
## dies with that node on rebuild; none of these transforms affect layout or scoring.
func _animate_word_feedback(button: Button, correct: bool) -> void:
	if button == null or not is_instance_valid(button):
		return
	button.pivot_offset = button.size * 0.5
	var tween: Tween = button.create_tween()
	if correct:
		tween.tween_property(button, "scale", Vector2(1.08, 1.08), 0.09) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_property(button, "scale", Vector2.ONE, 0.15) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		var origin: float = button.position.x
		var shake: float = UIKit.px(5.0)
		tween.tween_property(button, "position:x", origin + shake, 0.06)
		tween.tween_property(button, "position:x", origin - shake, 0.10)
		tween.tween_property(button, "position:x", origin, 0.08)


func _animate_reward(star: Control) -> void:
	if star == null or not is_instance_valid(star):
		return
	star.pivot_offset = star.size * 0.5
	star.scale = Vector2(0.55, 0.55)
	var tween: Tween = star.create_tween()
	tween.tween_property(star, "scale", Vector2(1.16, 1.16), 0.15) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(star, "scale", Vector2.ONE, 0.12) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _animate_feedback_panel(panel: Control) -> void:
	if panel == null or not is_instance_valid(panel):
		return
	panel.modulate.a = 0.55
	var tween: Tween = panel.create_tween()
	tween.tween_property(panel, "modulate:a", 1.0, 0.20) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _set_guide_reaction(message: String) -> void:
	if _welcome_label != null and is_instance_valid(_welcome_label):
		_welcome_label.text = message


## The counter is built once per item, so it must be refreshed the moment a star is
## awarded. Without this the visible label lags one answer behind the stored score.
func _refresh_star_count() -> void:
	if _star_label != null and is_instance_valid(_star_label):
		_star_label.text = "Stars: %d / %d" % [stars, ITEMS.size()]


func _read_sentence_again() -> void:
	_generation += 1
	read_along_done = false
	var generation: int = _generation
	Session1Audio.stop_voice()
	var sentence: String = str(_current_item()["sentence"])
	last_sentence_request = sentence
	last_sentence_play_ok = false
	if Session1Audio.has_sentence(sentence):
		last_sentence_play_ok = Session1Audio.play_sentence(sentence)
	if _status_label != null and is_instance_valid(_status_label):
		_status_label.text = "Listen again and read along: \"%s\"." % sentence
	_follow_words(generation, true)


func _word_style(fill: Color, edge: Color, border_px: float = 3.0) -> StyleBoxFlat:
	var box: StyleBoxFlat = _flat_box(fill, int(round(UIKit.px(18.0))))
	box.set_border_width_all(maxi(2, int(round(UIKit.px(border_px)))))
	box.border_color = edge
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.14)
	box.shadow_size = int(round(UIKit.px(4.0)))
	box.shadow_offset = Vector2(0.0, UIKit.px(2.0))
	return box


## One place defines every answer-card state: normal, hover, pressed, read-along
## selection ("highlight"), correct and incorrect. Pressed always darkens immediately.
func _apply_word_style(button: Button, state: String) -> void:
	if button == null or not is_instance_valid(button):
		return
	var fill: Color = button.get_meta("base_fill", WORD_NORMAL_COLOR) as Color
	var hover_fill: Color = WORD_HOVER_COLOR
	var pressed_fill: Color = WORD_PRESSED_COLOR
	var edge: Color = Color(0.72, 0.48, 0.22)
	var border: float = 3.0
	if state == "highlight":
		# Read-along is a soft gold cue, deliberately unlike the pink retry colour.
		fill = WORD_READALONG_COLOR
		hover_fill = Color(1.0, 0.91, 0.65)
		pressed_fill = Color(0.96, 0.82, 0.48)
		edge = Color(0.78, 0.46, 0.08)
		border = 4.0
	elif state == "correct":
		fill = WORD_CORRECT_COLOR
		hover_fill = fill.lightened(0.05)
		pressed_fill = fill.darkened(0.10)
		edge = Color(0.24, 0.58, 0.28)
		border = 4.0
	elif state == "wrong":
		fill = WORD_WRONG_COLOR
		hover_fill = fill.lightened(0.05)
		pressed_fill = fill.darkened(0.10)
		edge = Color(0.74, 0.28, 0.34)
		border = 4.0
	button.add_theme_stylebox_override("normal", _word_style(fill, edge, border))
	button.add_theme_stylebox_override("hover", _word_style(hover_fill, edge, border))
	button.add_theme_stylebox_override(
		"pressed", _word_style(pressed_fill, edge.darkened(0.12), border))
	button.add_theme_stylebox_override(
		"hover_pressed", _word_style(pressed_fill, edge.darkened(0.12), border))
	button.add_theme_stylebox_override("disabled", _word_style(fill, edge, border))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _style_answer_button(button: Button, state: String) -> void:
	_apply_word_style(button, state)


func _paint_word(index: int, active: bool) -> void:
	if index < 0 or index >= _word_buttons.size():
		return
	_apply_word_style(_word_buttons[index], "highlight" if active else "normal")


func _normalise_word(value: String) -> String:
	# Displayed tokens keep sentence capitalization ("It", "The") while the approved
	# answer keys use the target-word form ("it", "the"). Compare the WORD, not the
	# rendered spelling: strip surrounding punctuation and case-fold both sides.
	return value.strip_edges().to_lower().trim_suffix(".").trim_suffix(",") \
		.trim_suffix("!").trim_suffix("?")


func _on_word_pressed(word: String, chosen: Button) -> void:
	if answered:
		return
	last_tapped_word = word
	var answer: String = str(_current_item()["answer"])
	var correct: bool = _normalise_word(word) == _normalise_word(answer)
	answered = true
	_generation += 1
	Session1Audio.stop_voice()
	for button: Button in _word_buttons:
		_style_answer_button(button, "neutral")
	if correct:
		stars += 1
		_refresh_star_count()
		_correct_button = chosen
		_style_answer_button(chosen, "correct")
		Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
	else:
		if not missed.has(answer):
			missed.append(answer)
		_style_answer_button(chosen, "wrong")
		Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
	_set_guide_reaction(GUIDE_CORRECT_TEXT if correct else GUIDE_WRONG_TEXT)
	_show_feedback(correct, answer)
	_animate_word_feedback(chosen, correct)
	for button: Button in _word_buttons:
		if is_instance_valid(button):
			button.disabled = correct
	if correct:
		# NEXT is revealed only after the required second reading / read-along finishes.
		_read_sentence_again()
	else:
		answered = false


func _clear_feedback() -> void:
	var panel: PanelContainer = find_child("FeedbackPanel", true, false) as PanelContainer
	if panel == null:
		return
	for child: Node in panel.get_children():
		panel.remove_child(child)
		child.queue_free()
	_feedback_label = null
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())


func _show_feedback(correct: bool, answer: String) -> void:
	_clear_feedback()
	var panel: PanelContainer = find_child("FeedbackPanel", true, false) as PanelContainer
	if panel == null:
		return
	var box: StyleBoxFlat = _flat_box(
		Color(0.86, 0.97, 0.88) if correct else Color(1.0, 0.86, 0.88), int(round(UIKit.px(12.0))))
	box.set_border_width_all(maxi(2, int(round(UIKit.px(2.0)))))
	box.border_color = Color(0.30, 0.62, 0.32) if correct else Color(0.78, 0.36, 0.40)
	panel.add_theme_stylebox_override("panel", box)
	panel.visible = true
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	var reward: TextureRect = null
	if correct:
		reward = ArtLibrary.sprite(
			ArtLibrary.UI_STAR, Vector2(UIKit.px(26.0), UIKit.px(26.0)))
		reward.name = "RewardStar"
		row.add_child(reward)
	var label: Label = UIKit.body_medium_label(
		"Great job! You found the word!" if correct
		else "Try again! Listen to the sentence once more.", 16, true, true)
	label.name = "Feedback"
	label.add_theme_font_size_override("font_size", _fs(18, 18))
	label.add_theme_color_override("font_color", GREEN if correct else RED)
	label.add_theme_constant_override("outline_size", 0)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	panel.add_child(row)
	_feedback_label = label
	_animate_feedback_panel(panel)
	if reward != null:
		_animate_reward(reward)


func _on_next_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	item_index += 1
	if item_index >= ITEMS.size():
		_finish()
		return
	_rebuild()


func _finish() -> void:
	completed = true
	Session1Audio.play_sfx(Session1Audio.KEY_COMPLETE)
	var data: Dictionary = GameState.home_word_corner.duplicate(true)
	data["step3"] = {
		"correct": stars,
		"total": ITEMS.size(),
		"missed": missed.duplicate(),
		"completed": true,
	}
	GameState.home_word_corner = data
	GameState.save_progress()
	_rebuild()


func _on_home_pressed() -> void:
	home_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	Session1Audio.stop_voice()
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
	node.add_theme_font_size_override("font_size", _fs(18, 18))
	var ink: Color = CREAM if primary else INK
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		node.add_theme_color_override(state, ink)
	var fill: Color = LEAF if primary else CREAM
	var edge: Color = LEAF_DEEP if primary else WOOD_DARK
	var radius: int = int(round(UIKit.px(20.0)))
	var normal: StyleBoxFlat = _flat_box(fill, radius)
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
	pressed.bg_color = fill.darkened(0.10)
	node.add_theme_stylebox_override("pressed", pressed)
	node.add_theme_stylebox_override("hover_pressed", pressed.duplicate())
	node.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return node


## Blue, speaker-tagged action button used for sentence playback and replay.
func _listen_button() -> Button:
	var node: Button = Button.new()
	node.text = "LISTEN"
	node.focus_mode = Control.FOCUS_NONE
	node.clip_text = false
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.icon = ArtLibrary.UI_ACTIVITY_SOUND
	node.add_theme_constant_override("icon_max_width", int(round(UIKit.px(26.0))))
	node.add_theme_constant_override("h_separation", int(round(UIKit.px(8.0))))
	var listen_w: float = _lv(150.0, 118.0, 104.0)
	var listen_h: float = _lv(58.0, 48.0, 44.0)
	node.custom_minimum_size = Vector2(
		maxf(UIKit.px(listen_w), _lv(120.0, 112.0, 104.0)),
		maxf(UIKit.px(listen_h), 44.0))
	node.add_theme_font_override("font", UIKit.font_display_face())
	node.add_theme_font_size_override("font_size", _fs(20, 20))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		node.add_theme_color_override(state, CREAM)
	var normal: StyleBoxFlat = _flat_box(BLUE, int(round(UIKit.px(22.0))))
	normal.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	normal.border_color = Color(0.10, 0.28, 0.55)
	normal.content_margin_left = UIKit.px(14.0)
	normal.content_margin_right = UIKit.px(14.0)
	normal.content_margin_top = UIKit.px(5.0)
	normal.content_margin_bottom = UIKit.px(5.0)
	normal.shadow_color = Color(0.08, 0.18, 0.36, 0.30)
	normal.shadow_size = int(round(UIKit.px(5.0)))
	normal.shadow_offset = Vector2(0.0, UIKit.px(3.0))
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


func _word_button(text: String, index: int = 0) -> Button:
	var node: Button = Button.new()
	node.name = "Word_%d_%s" % [index, text]
	node.set_meta("base_fill", WORD_NORMAL_COLOR)
	node.text = text
	node.focus_mode = Control.FOCUS_NONE
	node.clip_text = false
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var word_w: float = _lv(104.0, 86.0, 78.0)
	var word_h: float = _lv(72.0, 50.0, 44.0)
	node.custom_minimum_size = Vector2(
		maxf(UIKit.px(word_w), _lv(100.0, 88.0, 80.0)),
		maxf(UIKit.px(word_h), 44.0))
	node.add_theme_font_override("font", UIKit.font_display_face())
	node.add_theme_font_size_override("font_size", _fs(28, 28))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		node.add_theme_color_override(state, INK)
	_paint_word_button(node, false)
	return node


func _paint_word_button(node: Button, _active: bool) -> void:
	_apply_word_style(node, "normal")


## Hand-drawn lightbulb that reads clearly at every supported landscape size.
## Drawing it in code avoids adding a new asset and keeps the warm wood/gold palette.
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
		var ray_colour: Color = Color(0.90, 0.60, 0.10)
		for index: int in 8:
			var angle: float = TAU * float(index) / 8.0
			var direction: Vector2 = Vector2(cos(angle), sin(angle))
			draw_line(centre + direction * radius * 1.24,
				centre + direction * radius * 1.58, ray_colour, ray_width, true)
		draw_circle(centre, radius, Color(1.0, 0.85, 0.28))
		draw_arc(centre, radius, 0.0, TAU, 24, Color(0.62, 0.38, 0.06),
			maxf(1.5, UIKit.px(2.0)), true)
		var filament: float = maxf(1.5, UIKit.px(2.0))
		var tip: Vector2 = centre + Vector2(0.0, -radius * 0.32)
		var foot: float = radius * 0.36
		draw_line(centre + Vector2(-foot, foot), tip, Color(0.76, 0.40, 0.08), filament, true)
		draw_line(tip, centre + Vector2(foot, foot), Color(0.76, 0.40, 0.08), filament, true)
		var base_y: float = centre.y + radius * 0.86
		var base_h: float = r.size.y * 0.13
		var base_w: float = radius * 0.52
		var base: PackedVector2Array = PackedVector2Array([
			Vector2(centre.x - base_w, base_y), Vector2(centre.x + base_w, base_y),
			Vector2(centre.x + base_w * 0.72, base_y + base_h),
			Vector2(centre.x - base_w * 0.72, base_y + base_h)])
		draw_colored_polygon(base, Color(0.70, 0.44, 0.14))
		draw_line(Vector2(base[0].x, base_y + base_h * 0.5),
			Vector2(base[1].x, base_y + base_h * 0.5),
			Color(0.42, 0.24, 0.06), filament, true)


## Small tail connecting the guide's speech bubble to her illustration.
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


## Numbered badge for the teaching instructions.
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
		draw_arc(centre, radius, 0.0, TAU, 20, Color(0.30, 0.16, 0.06), maxf(1.0, UIKit.px(1.5)), true)
		var font: Font = UIKit.font_display_face()
		if font == null:
			return
		var font_size: int = 14
		var text: String = str(number)
		var measured: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
		draw_string(font, centre - Vector2(measured.x * 0.5, -font_size * 0.32), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Color.WHITE)
