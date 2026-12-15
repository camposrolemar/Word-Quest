class_name WordCornerExplore
extends Control
## Session 1 - HOME / EXPLORE: Word Corner "Listen and Tap".
##
## The production second activity. It opens from the Session 1 activity hub, is hosted by
## ActivityOverlay3D, and returns to the hub from HOME.
##
## Two printed word cards appear on screen; the app speaks one target word; the learner taps
## the matching card. A correct answer locks the pair, awards exactly one star and offers
## NEXT. A wrong answer keeps BOTH cards live, replays the word and invites another try.
## Exactly TEN questions, none scored twice, maximum ten stars.
##
## The backdrop is the ACTUAL production 3D Filipino HOME interior rendered live in a
## SubViewport (HomeWordCornerPresentation: FilipinoHouse + the production Player3D girl
## avatar), with the 2D learning interface above it. That presentation is built once and is
## deliberately spared by every 2D rebuild, so resizing cannot rebuild the room or the girl.
##
## The ten items, choice order and answer key are the approved Session 1 step-2 list. The
## score is stored in the existing `GameState.home_word_corner["step2"]` record; no other
## activity, session or location progression is touched.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")
const HomePresentation = preload("res://scripts/ui/components/home_word_corner_presentation.gd")

const HUB_SCENE: String = "res://scenes/ui/HomeWordCorner.tscn"

const TARGET_WORDS: Array[String] = ["the", "a", "to", "is", "it"]
## Official 10-item listen-and-match sequence. Spoken word, the two printed cards in their
## approved order, and the answer key. Never edit one field without the approved content.
const ITEMS: Array = [
	{"spoken": "the", "choices": ["the", "a"], "answer": "the"},
	{"spoken": "a", "choices": ["to", "a"], "answer": "a"},
	{"spoken": "to", "choices": ["to", "a"], "answer": "to"},
	{"spoken": "is", "choices": ["it", "is"], "answer": "is"},
	{"spoken": "it", "choices": ["it", "the"], "answer": "it"},
	{"spoken": "the", "choices": ["a", "the"], "answer": "the"},
	{"spoken": "to", "choices": ["is", "to"], "answer": "to"},
	{"spoken": "it", "choices": ["it", "a"], "answer": "it"},
	{"spoken": "is", "choices": ["is", "the"], "answer": "is"},
	{"spoken": "a", "choices": ["a", "it"], "answer": "a"},
]

const MAX_STARS: int = 10
const WELCOME_TEXT: String = "Hello, Grade 3 learners! Let's play a word-matching game!"
const CHALLENGE_TEXT: String = "Can you correctly identify all five target words: the, a, to, is, it? Listen carefully and do your best!"
const INSTRUCTIONS: Array[String] = [
	"Listen carefully to the word spoken by the app.",
	"Read the two word cards displayed on the screen.",
	"Tap the word that matches the word you heard.",
	"Get a star when you tap the right word first.",
	"If your answer is incorrect, listen again, check the choices, and try once more.",
]
const INSTRUCTION_TITLES: Array[String] = ["LISTEN", "READ", "TAP", "EARN", "TRY AGAIN"]
const DESTINATION_TEXT: String = "DESTINATION: HOME"
const HOME_TEXT: String = "BACK"
const FALLBACK_NAME: String = "Learner"

const INK: Color = Color(0.18, 0.12, 0.07)
const INK_SOFT: Color = Color(0.42, 0.30, 0.18)
const CREAM: Color = Color(1.0, 0.98, 0.92)
const CREAM_CARD: Color = Color(1.0, 0.99, 0.95)
const WOOD: Color = Color(0.66, 0.44, 0.24)
const WOOD_DARK: Color = Color(0.27, 0.15, 0.07)
const LEAF: Color = Color(0.20, 0.55, 0.28)
const LEAF_DEEP: Color = Color(0.12, 0.36, 0.18)
const BLUE: Color = Color(0.17, 0.46, 0.82)
const BLUE_DEEP: Color = Color(0.09, 0.25, 0.48)
const GREEN: Color = Color(0.20, 0.58, 0.30)
const GREEN_DEEP: Color = Color(0.10, 0.34, 0.15)
const CORAL: Color = Color(0.86, 0.35, 0.36)
const CORAL_DEEP: Color = Color(0.55, 0.14, 0.16)
const CORAL_SOFT: Color = Color(1.0, 0.88, 0.88)
const GREEN_SOFT: Color = Color(0.86, 0.97, 0.87)
const GOLD: Color = Color(0.96, 0.70, 0.16)
const PINK_TAB: Color = Color(0.88, 0.32, 0.48)

## Five distinct accent colours, one per instruction card, in the reference order:
## pink, orange, green, purple, blue.
const INSTRUCTION_FILLS: Array[Color] = [
	Color(1.0, 0.91, 0.93),
	Color(1.0, 0.95, 0.83),
	Color(0.88, 0.97, 0.89),
	Color(0.94, 0.89, 0.99),
	Color(0.87, 0.94, 1.0),
]
const INSTRUCTION_BADGES: Array[Color] = [
	Color(0.95, 0.48, 0.66),
	Color(0.97, 0.66, 0.25),
	Color(0.36, 0.69, 0.38),
	Color(0.62, 0.44, 0.83),
	Color(0.27, 0.58, 0.86),
]

## Test hook: lets the navigation test press HOME without replacing its SubViewport tree.
static var suppress_navigation: bool = false

## Public state for the regression tests.
var item_index: int = 0
var stars: int = 0
var missed: Array[String] = []
var answered: bool = false
var tried: bool = false
var completed: bool = false
var started: bool = false
var last_spoken_word: String = ""
var last_play_ok: bool = false
var home_press_count: int = 0
## Items that have already paid their star. A repeated tap can never score twice.
var scored_items: Dictionary = {}
var _finish_recorded: bool = false


## Test-only overrides. They let a headless harness drive the branches that only a
## real device would otherwise reach (the same injectable pattern ActivityReviewMode
## uses): 0 / -1 mean "ask the real environment". The tests always reset them.
static var test_physical_height: float = 0.0
static var test_mobile_override: int = -1


## Physical window height in pixels. DisplayServer reports 0 in a headless run, so
## the harness can substitute the device height it wants to prove.
func _physical_height() -> float:
	if test_physical_height > 0.0:
		return test_physical_height
	var height: float = float(DisplayServer.window_get_size().y)
	return height if height > 0.0 else _layout_size().y


func _is_mobile_platform() -> bool:
	if test_mobile_override != -1:
		return test_mobile_override == 1
	return OS.has_feature("mobile")


## The mobile landscape tier: a phone build of any physical height, or any window
## short enough that the physical touch floor has to inflate. Deliberately keyed
## off PHYSICAL height/platform: under canvas_items+expand the logical canvas stays
## 720+ tall, so a logical-height threshold could never fire on a real device.
func _mobile_tier() -> bool:
	return _is_mobile_platform() or _small_physical()


## Physical-pixel touch floor (Home-only): 88 design px is NOT 88 physical px on a
## small window under expand stretch, so convert through UIKit's physical helper.
func _touch_floor() -> float:
	var converted: float
	var physical_height: float = _physical_height()
	if test_physical_height <= 0.0 and UIKit.forced_viewport_size.length_squared() > 1.0:
		# Headless harness with no injected height: scale proportionally to the
		# logical canvas height (shipped expand windows are verified by captures).
		converted = 88.0 * (_layout_size().y / 720.0)
	else:
		# Uncapped conversion (UIKit caps at 140 = 87.5px @450p; need 140.8 for a
		# true 88 physical px there). Cap at 144 leaves layout headroom.
		var raw: float = 88.0 * 720.0 / maxf(physical_height, 1.0)
		converted = clampf(raw, 88.0, 144.0) * (_layout_size().y / 720.0)
		if physical_height <= 540.0:
			converted = minf(converted, 140.0)
	return maxf(UIKit.px(88.0), converted)


## Small-height mode: real (non-forced) windows at most 540 physical px tall, or
## the harness-injected equivalent.
func _small_physical() -> bool:
	if test_physical_height > 0.0:
		return test_physical_height <= 540.0
	return UIKit.forced_viewport_size.length_squared() <= 1.0 \
		and DisplayServer.window_get_size().y > 0 \
		and DisplayServer.window_get_size().y <= 540

var _presentation: HomeWordCornerPresentation = null
var _game_host: VBoxContainer = null
var _game_panel: PanelContainer = null
var _game_overlay: Control = null
var _feedback_panel: PanelContainer = null
var _feedback: Label = null
var _progress_label: Label = null
var _progress_bar: ProgressBar = null
var _star_label: Label = null
var _choice_buttons: Array[Button] = []
var _next_row: HBoxContainer = null
var _star_tween: Tween = null
var _feedback_tween: Tween = null
var _compact: bool = false
var _portrait: bool = false
## True when the mobile landscape tier built the current page. The regression
## harness reads it to prove that branch actually ran, not just that the layout fits.
var mobile_layout_active: bool = false
## Height the decorative header may occupy, computed from the page budget.
var _header_budget: float = 0.0
## The flexible question area and its content column inside the game panel.
var _game_scroll: ScrollContainer = null
var _game_body: VBoxContainer = null


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	# Live 3D HOME backdrop, built ONCE as the first child behind the 2D page.
	# _rebuild() on resize deliberately spares it (see _clear), so the room and the
	# girl avatar are never rebuilt during UI refreshes.
	_presentation = HomePresentation.new()
	_presentation.name = "HomePresentation"
	add_child(_presentation)
	_presentation.build()
	_rebuild()
	if not get_viewport().size_changed.is_connected(_on_viewport_resized):
		get_viewport().size_changed.connect(_on_viewport_resized)


func _exit_tree() -> void:
	Session1Audio.stop_voice()


func _notification(what: int) -> void:
	# Speech must not keep playing over a paused app or a backgrounded window.
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		Session1Audio.stop_voice()


func _layout_size() -> Vector2:
	var view: Vector2 = get_viewport().get_visible_rect().size
	if view.length_squared() <= 1.0:
		view = UIKit.DESIGN_SIZE
	return view


func _on_viewport_resized() -> void:
	_rebuild()


## Rebuilds everything EXCEPT the 3D presentation. queue_free() alone leaves the previous
## page in the tree for one frame, which is how a resize ends up drawing two copies of the
## screen on top of each other.
func _clear() -> void:
	if _star_tween != null and _star_tween.is_valid():
		_star_tween.kill()
	_star_tween = null
	if _feedback_tween != null and _feedback_tween.is_valid():
		_feedback_tween.kill()
	_feedback_tween = null
	for child: Node in get_children():
		if child == _presentation:
			continue
		remove_child(child)
		child.queue_free()
	_game_host = null
	_game_panel = null
	_game_overlay = null
	_feedback_panel = null
	_feedback = null
	_progress_label = null
	_progress_bar = null
	_star_label = null
	_next_row = null
	_game_scroll = null
	_game_body = null
	_choice_buttons.clear()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	_clear()
	var size: Vector2 = _layout_size()
	UIKit.begin(size)
	_compact = size.y < 620.0
	_portrait = size.y > size.x * 1.05
	mobile_layout_active = _mobile_tier()
	if _presentation != null and is_instance_valid(_presentation) \
			and _presentation.guide_avatar != null \
			and is_instance_valid(_presentation.guide_avatar):
		_presentation.guide_avatar.visible = not _portrait

	# A very light warm wash keeps cream panels and dark ink readable over the live
	# room without flattening it.
	var wash: ColorRect = UIKit.rect(Color(1.0, 0.97, 0.90, 0.10))
	wash.name = "RoomWash"
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(wash)
	add_child(wash)

	var page: MarginContainer = MarginContainer.new()
	page.name = "Page"
	UIKit.full_rect(page)
	var side: float = UIKit.safe_inset(size.x, true)
	var vertical: float = UIKit.safe_inset(size.y, false)
	# safe_inset() already returns logical pixels; scaling it again would shrink
	# the required 5% margin at any scale below 1.
	page.add_theme_constant_override("margin_left", int(round(side)))
	page.add_theme_constant_override("margin_right", int(round(side)))
	page.add_theme_constant_override("margin_top", int(round(vertical)))
	page.add_theme_constant_override("margin_bottom", int(round(vertical)))
	add_child(page)
	_header_budget = _header_height_budget(size.y - vertical * 2.0)

	var outer: VBoxContainer = VBoxContainer.new()
	outer.name = "PageColumn"
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	page.add_child(outer)
	outer.add_child(_build_top_row())

	var main: HBoxContainer = HBoxContainer.new()
	main.name = "MainArea"
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	outer.add_child(main)
	if not _portrait:
		main.add_child(_build_guide_rail())

	var content: VBoxContainer = VBoxContainer.new()
	content.name = "ContentColumn"
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	main.add_child(content)

	# The decorative title/welcome header and the target strip yield in the mobile
	# tier; the header is also capped by the height budget on desktop so the
	# gameplay panel (and NEXT) always has room.
	if not mobile_layout_active:
		content.add_child(_build_header())
		content.add_child(_build_target_strip())
	if completed:
		content.add_child(_build_completion_panel())
	elif started:
		content.add_child(_build_game_panel())
	else:
		content.add_child(_build_intro_body())


# -----------------------------------------------------------------------------
# Header: destination sign, HOME button, title plaque, guide bubble, word chips
# -----------------------------------------------------------------------------

func _build_top_row() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "TopRow"
	row.add_theme_constant_override("separation", int(round(UIKit.px(16.0))))

	var home: Button = _pill_button(HOME_TEXT, false, Vector2(148.0, 60.0))
	# BACK keeps the full physical touch floor: an 88-logical cap would be ~59
	# physical px at 480p, below the project's own 88 px rule.
	home.name = "HomeButton"
	home.pressed.connect(_on_home_pressed)
	row.add_child(home)

	var sign: PanelContainer = PanelContainer.new()
	sign.name = "DestinationSign"
	var wood: StyleBoxFlat = _flat_box(WOOD, 14.0)
	wood.set_border_width_all(maxi(3, int(round(UIKit.px(5.0)))))
	wood.border_color = WOOD_DARK
	wood.content_margin_left = UIKit.px(14.0)
	wood.content_margin_right = UIKit.px(14.0)
	wood.content_margin_top = UIKit.px(4.0)
	wood.content_margin_bottom = UIKit.px(5.0)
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
	label.name = "DestinationLabel"
	label.add_theme_color_override("font_outline_color", WOOD_DARK)
	label.add_theme_constant_override("outline_size", maxi(2, int(round(UIKit.px(2.0)))))
	sign_row.add_child(label)
	row.add_child(sign)

	var spacer: Control = Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)

	return row


## Transparent column laid over the live 3D girl standing at the left of the HOME
## presentation. The interface starts to its right so her face and body are never covered.
func _build_guide_rail() -> Control:
	var rail: Control = Control.new()
	rail.name = "GuideSlot"
	# The girl's projected silhouette reaches roughly 21% of the screen width.
	# The rail reserves that band so no UI panel can ever sit on top of her.
	rail.custom_minimum_size = Vector2(UIKit.px(260.0), 0.0)
	rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rail


## Height the decorative header may take without squeezing the gameplay panel.
## Everything the learner must reach (BACK, target strip, HUD, speaker, both
## answer rows, feedback and NEXT) is reserved first; the header gets the rest.
func _header_height_budget(page_inner: float) -> float:
	if mobile_layout_active:
		return 0.0
	var top_row: float = maxf(UIKit.px(60.0), _touch_floor())
	var target: float = UIKit.px(30.0)
	var gaps: float = UIKit.px(4.0) * 3.0
	var leftover: float = page_inner - top_row - target - _game_panel_comfort_height() - gaps
	# The cushion absorbs font-metric differences between the estimate above and
	# the real controls, so no desktop size ends up with a scrollbar.
	return maxf(0.0, floorf(leftover - UIKit.px(8.0)))


## Smallest game panel that still shows the HUD, the speaker, both answer cards,
## the feedback line and NEXT at once: the height the desktop layout needs to
## require no scrolling inside the question area.
func _game_panel_comfort_height() -> float:
	var floor_px: float = _touch_floor()
	var pinned: float = UIKit.px(28.0) + UIKit.px(40.0) + floor_px
	var question: float = floor_px + UIKit.px(4.0) + floor_px
	var gaps: float = UIKit.px(4.0) * 3.0
	return pinned + question + gaps + UIKit.px(8.0)


## The plaque height the page can afford, capped to the 178 px design height.
func _header_sign_height() -> float:
	return minf(_header_budget, UIKit.px(178.0))


func _build_header() -> Control:
	if _portrait:
		var stack: VBoxContainer = VBoxContainer.new()
		stack.name = "HeaderRow"
		stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stack.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
		stack.add_child(_build_title_centre())
		stack.add_child(_build_welcome_host())
		return stack

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "HeaderRow"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))
	# The 3D guide stands at the left of this page, so the bubble sits at the
	# left end of the header (mirroring the reference, where she is on the right)
	# instead of across the title, far away from the character it belongs to.
	row.add_child(_build_welcome_host())
	row.add_child(_build_title_centre())
	# Invisible mirror of the bubble: without it the title would be centred in
	# the leftover space to the bubble's right, i.e. visibly right of the
	# target-word strip. With equal flanks, plaque and chips share one axis.
	var mirror: Control = Control.new()
	mirror.name = "BubbleMirror"
	mirror.custom_minimum_size = Vector2(_welcome_width(), 0.0)
	mirror.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(mirror)
	return row


func _welcome_width() -> float:
	return UIKit.px(230.0) if _compact else UIKit.px(250.0)


func _build_title_centre() -> Control:
	var centre: VBoxContainer = VBoxContainer.new()
	centre.name = "TitleCentre"
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centre.alignment = BoxContainer.ALIGNMENT_CENTER
	centre.add_theme_constant_override("separation", int(round(UIKit.px(1.0))))

	# Decorative plaque: it yields to the gameplay budget instead of pushing the
	# answer panel (and NEXT) off the screen.
	var sign_height: float = _header_sign_height()
	if sign_height < UIKit.px(104.0):
		return centre
	# SIMULATE's proportion (300 x 158). The two-line cream inset needs a face
	# that can actually hold it, so the 56 px compact box is never used.
	var sign_size: Vector2 = Vector2(sign_height * 1.90, sign_height)
	var sign: TextureRect = TextureRect.new()
	sign.name = "TitleSign"
	sign.texture = ArtLibrary.UI_LOGO_SIGN
	sign.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sign.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sign.custom_minimum_size = sign_size
	sign.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	centre.add_child(sign)

	# The face is mapped through the rect the texture is ACTUALLY drawn in: the
	# TextureRect letterboxes when the control's aspect differs from the art's.
	var inner: Rect2 = _sign_inner_rect(Rect2(Vector2.ZERO, sign_size), sign.texture)
	var inset_rect: Rect2 = inner.grow(-UIKit.px(7.0))

	var profile_name: String = GameState.player_name.strip_edges()
	if profile_name.is_empty():
		profile_name = FALLBACK_NAME
	var full_text: String = "%s's Word Corner" % profile_name
	# Kept hidden exactly like SIMULATE's own PlayerTitle, so the whole title stays
	# in one node for the existing tests.
	var title: Label = Label.new()
	title.name = "PlayerTitle"
	title.text = full_text
	title.visible = false
	# Autowrap keeps the label's minimum width at one word, so assigning the inner
	# face is not clamped wider (which would shift the measured centre).
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.position = inner.position
	title.size = inner.size
	sign.add_child(title)

	var inset: PanelContainer = PanelContainer.new()
	inset.name = "TitleInset"
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var inset_box: StyleBoxFlat = _flat_box(CREAM, int(round(UIKit.px(10.0))))
	inset_box.set_border_width_all(maxi(1, int(round(UIKit.px(2.0)))))
	inset_box.border_color = WOOD_DARK
	inset_box.content_margin_left = UIKit.px(10.0)
	inset_box.content_margin_right = UIKit.px(10.0)
	inset_box.content_margin_top = UIKit.px(6.0)
	inset_box.content_margin_bottom = UIKit.px(6.0)
	inset.add_theme_stylebox_override("panel", inset_box)
	inset.position = inset_rect.position
	inset.size = inset_rect.size
	sign.add_child(inset)

	var lines: VBoxContainer = VBoxContainer.new()
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	inset.add_child(lines)

	var name_line: Label = UIKit.display_label(
		"%s's" % profile_name, 22, Color(0.92, 0.38, 0.58))
	name_line.name = "TitleName"
	name_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_line.add_theme_constant_override("outline_size", 0)
	lines.add_child(name_line)
	var word_line: Label = UIKit.display_label(
		"Word Corner", 22, Color(0.15, 0.40, 0.76))
	word_line.name = "TitleWords"
	word_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	word_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	word_line.add_theme_constant_override("outline_size", 0)
	lines.add_child(word_line)

	var face: Font = UIKit.font_display_face()
	if face != null:
		var max_line: Vector2 = Vector2(
			inset_rect.size.x - UIKit.px(32.0),
			inset_rect.size.y * 0.5 - UIKit.px(8.0))
		var fitted: int = mini(
			ArtLibrary.fit_font_size_box(face, "%s's" % profile_name, max_line, 44, 12),
			ArtLibrary.fit_font_size_box(face, "Word Corner", max_line, 44, 12))
		name_line.add_theme_font_size_override("font_size", fitted)
		word_line.add_theme_font_size_override("font_size", fitted)
	return centre


## The usable face of the wooden sign, mapped through the rect the texture is
## really drawn in (TextureRect letterboxes when the control's aspect differs).
func _sign_inner_rect(displayed: Rect2, texture: Texture2D) -> Rect2:
	if texture == null:
		return displayed
	var texture_size: Vector2 = texture.get_size()
	if texture_size.x <= 0.0 or texture_size.y <= 0.0:
		return displayed
	var unit: float = minf(
		displayed.size.x / texture_size.x, displayed.size.y / texture_size.y)
	var drawn: Rect2 = Rect2(
		displayed.position + (displayed.size - texture_size * unit) * 0.5,
		texture_size * unit)
	return ArtLibrary.logo_inner_rect(drawn)


func _build_welcome_host() -> Control:
	var host: Control = Control.new()
	host.name = "BubbleHost"
	host.custom_minimum_size = Vector2(
		_welcome_width(),
		UIKit.px(60.0) if _compact else UIKit.px(80.0))
	host.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var bubble: PanelContainer = PanelContainer.new()
	bubble.name = "WelcomeBubble"
	UIKit.full_rect(bubble)
	var box: StyleBoxFlat = _flat_box(CREAM, 16.0)
	box.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	box.border_color = Color(0.92, 0.66, 0.28)
	box.content_margin_left = UIKit.px(12.0)
	box.content_margin_right = UIKit.px(12.0)
	box.content_margin_top = UIKit.px(6.0)
	box.content_margin_bottom = UIKit.px(8.0)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.16)
	box.shadow_size = int(round(UIKit.px(4.0)))
	box.shadow_offset = Vector2(0.0, UIKit.px(2.0))
	bubble.add_theme_stylebox_override("panel", box)

	var text: Label = UIKit.body_medium_label(WELCOME_TEXT, 14, true, true)
	text.name = "WelcomeText"
	text.custom_minimum_size = Vector2(UIKit.px(210.0), 0.0)
	text.add_theme_color_override("font_color", INK)
	text.add_theme_constant_override("outline_size", 0)
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bubble.add_child(text)
	host.add_child(bubble)

	# The guide stands to the left of the page, so the tail points down-left toward her.
	# It starts just under the bubble's bottom edge so it can never cross the text.
	var tail: BubbleTail = BubbleTail.new()
	tail.name = "BubbleTail"
	tail.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	tail.offset_left = UIKit.px(16.0)
	tail.offset_right = UIKit.px(58.0)
	tail.offset_top = -UIKit.px(10.0)
	tail.offset_bottom = UIKit.px(2.0)
	host.add_child(tail)
	return host


func _build_target_strip() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "TargetWords"
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.97, 0.88), int(round(UIKit.px(12.0))))
	box.set_border_width_all(maxi(1, int(round(UIKit.px(2.0)))))
	box.border_color = Color(0.88, 0.62, 0.26)
	box.content_margin_left = UIKit.px(9.0)
	box.content_margin_right = UIKit.px(9.0)
	box.content_margin_top = UIKit.px(2.0)
	box.content_margin_bottom = UIKit.px(2.0)
	panel.add_theme_stylebox_override("panel", box)

	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	panel.add_child(row)
	var caption: Label = UIKit.body_medium_label("Target words:", 14, true)
	caption.add_theme_font_size_override("font_size", int(round(UIKit.px(20.0))))
	caption.add_theme_color_override("font_color", Color(0.55, 0.32, 0.12))
	caption.add_theme_constant_override("outline_size", 0)
	row.add_child(caption)
	for word: String in TARGET_WORDS:
		row.add_child(_target_chip(word))
	return panel


func _target_chip(word: String) -> Control:
	var chip: PanelContainer = PanelContainer.new()
	chip.name = "TargetChip_%s" % word
	var box: StyleBoxFlat = _flat_box(Color(1.0, 1.0, 1.0), int(round(UIKit.px(8.0))))
	box.set_border_width_all(maxi(1, int(round(UIKit.px(2.0)))))
	box.border_color = Color(0.86, 0.40, 0.36)
	box.content_margin_left = UIKit.px(7.0)
	box.content_margin_right = UIKit.px(7.0)
	box.content_margin_top = 0.0
	box.content_margin_bottom = 0.0
	chip.add_theme_stylebox_override("panel", box)
	var label: Label = UIKit.display_label(word, 15, Color(0.72, 0.20, 0.20))
	label.name = "TargetChipLabel_%s" % word
	chip.add_child(label)
	return chip


# -----------------------------------------------------------------------------
# Introduction: five instruction cards, challenge, START
# -----------------------------------------------------------------------------

func _build_intro_body() -> Control:
	# START is pinned below the scroll: on a short screen the five cards and the
	# challenge can scroll, but the one action that begins the activity never leaves
	# the viewport.
	var host: VBoxContainer = VBoxContainer.new()
	host.name = "IntroHost"
	host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	host.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "IntroScroll"
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll_style(scroll)
	host.add_child(scroll)

	var body: VBoxContainer = VBoxContainer.new()
	body.name = "IntroBody"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Fill the scroll viewport and centre the instruction + challenge block, so
	# removing the demonstration panels leaves balanced breathing room instead
	# of a dead band under the challenge.
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))
	scroll.add_child(body)
	# No static demonstration panels on START: listen / choose / correct /
	# incorrect exist only as live feedback while the learner plays.
	body.add_child(_build_instructions())
	body.add_child(_build_challenge_banner())
	host.add_child(_build_start_row())
	return host


func _build_instructions() -> Control:
	var host: VBoxContainer = VBoxContainer.new()
	host.name = "InstructionCards"
	host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))

	var tab: PanelContainer = PanelContainer.new()
	tab.name = "InstructionsTab"
	tab.custom_minimum_size = Vector2(UIKit.px(200.0), UIKit.px(25.0))
	tab.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var tab_box: StyleBoxFlat = _flat_box(Color(0.10, 0.44, 0.80), int(round(UIKit.px(8.0))))
	tab_box.set_border_width_all(maxi(1, int(round(UIKit.px(2.0)))))
	tab_box.border_color = Color(0.06, 0.27, 0.52)
	tab_box.content_margin_left = UIKit.px(10.0)
	tab_box.content_margin_right = UIKit.px(10.0)
	tab_box.content_margin_top = UIKit.px(0.0)
	tab_box.content_margin_bottom = UIKit.px(1.0)
	tab.add_theme_stylebox_override("panel", tab_box)
	var tab_label: Label = UIKit.display_label("INSTRUCTIONS:", 17, CREAM)
	tab_label.add_theme_color_override("font_outline_color", Color(0.05, 0.20, 0.40))
	tab_label.add_theme_constant_override("outline_size", maxi(1, int(round(UIKit.px(2.0)))))
	tab.add_child(tab_label)
	host.add_child(tab)

	var columns: int = _instruction_columns()
	var row: HBoxContainer = null
	for index: int in INSTRUCTIONS.size():
		if index % columns == 0:
			row = HBoxContainer.new()
			row.name = "InstructionRow_%d" % (index / columns + 1)
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
			host.add_child(row)
		row.add_child(_instruction_card(index))
	# Fill the remainder of the last row with invisible cells so cards keep the same
	# width as the rows above instead of stretching across the gap.
	for _pad: int in range(INSTRUCTIONS.size() % columns, columns):
		if INSTRUCTIONS.size() % columns == 0:
			break
		var filler: Control = Control.new()
		filler.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		filler.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(filler)
	return host


func _instruction_columns() -> int:
	if _portrait:
		return 2
	# Raw viewport width, not the scaled design width: what matters is how much
	# physical room one card's sentence gets. More columns only once the text can
	# stay readable (five columns on a 854-wide phone squeezes it to a sliver).
	var width: float = _layout_size().x
	if width >= 1150.0:
		return 5
	if width >= 900.0:
		return 4
	if width >= 650.0:
		return 3
	return 2


func _instruction_card(index: int) -> Control:
	var card: PanelContainer = PanelContainer.new()
	card.name = "InstructionCard_%d" % (index + 1)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(UIKit.px(150.0), UIKit.px(64.0))
	var box: StyleBoxFlat = _flat_box(INSTRUCTION_FILLS[index], int(round(UIKit.px(11.0))))
	box.set_border_width_all(maxi(1, int(round(UIKit.px(2.0)))))
	box.border_color = Color(0.74, 0.52, 0.30)
	box.content_margin_left = UIKit.px(7.0)
	box.content_margin_right = UIKit.px(7.0)
	box.content_margin_top = UIKit.px(5.0)
	box.content_margin_bottom = UIKit.px(5.0)
	card.add_theme_stylebox_override("panel", box)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	card.add_child(column)

	var head: HBoxContainer = HBoxContainer.new()
	head.add_theme_constant_override("separation", int(round(UIKit.px(6.0))))
	column.add_child(head)
	var badge: InstructionBadge = InstructionBadge.new()
	badge.number = index + 1
	badge.badge_color = INSTRUCTION_BADGES[index]
	badge.custom_minimum_size = Vector2(UIKit.px(21.0), UIKit.px(21.0))
	badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	head.add_child(badge)
	var title: Label = UIKit.display_label(INSTRUCTION_TITLES[index], 14, INK)
	title.add_theme_constant_override("outline_size", 0)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(title)

	var text: Label = UIKit.body_medium_label(INSTRUCTIONS[index], 14, true, true)
	text.name = "InstructionText_%d" % (index + 1)
	text.add_theme_font_size_override("font_size", int(round(UIKit.px(20.0))))
	text.add_theme_color_override("font_color", INK)
	text.add_theme_constant_override("outline_size", 0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(text)
	return card


func _build_challenge_banner() -> Control:
	var banner: PanelContainer = PanelContainer.new()
	banner.name = "ChallengeBanner"
	banner.custom_minimum_size = Vector2(0.0, UIKit.px(48.0))
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.90, 0.92), int(round(UIKit.px(14.0))))
	box.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	box.border_color = Color(0.88, 0.42, 0.52)
	box.content_margin_left = UIKit.px(10.0)
	box.content_margin_right = UIKit.px(10.0)
	box.content_margin_top = UIKit.px(4.0)
	box.content_margin_bottom = UIKit.px(4.0)
	banner.add_theme_stylebox_override("panel", box)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(round(UIKit.px(7.0))))
	banner.add_child(row)
	var trophy: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_ICON_REWARD, Vector2(UIKit.px(30.0), UIKit.px(30.0)))
	trophy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(trophy)

	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 0)
	row.add_child(column)
	var heading: Label = UIKit.display_label("CHALLENGE:", 15, PINK_TAB)
	heading.add_theme_constant_override("outline_size", 0)
	column.add_child(heading)
	var text: Label = UIKit.body_medium_label(CHALLENGE_TEXT, 13, true, true)
	text.name = "ChallengeText"
	text.add_theme_font_size_override("font_size", int(round(UIKit.px(20.0))))
	text.add_theme_color_override("font_color", INK)
	text.add_theme_constant_override("outline_size", 0)
	column.add_child(text)

	if not _compact:
		for _index: int in 3:
			var star: TextureRect = ArtLibrary.sprite(
				ArtLibrary.UI_STAR, Vector2(UIKit.px(15.0), UIKit.px(15.0)))
			star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(star)
	return banner


func _build_start_row() -> Control:
	# A soft cream dock lifts the primary action off the 3D floor and the
	# foreground furniture, so START never competes with the room behind it.
	var dock: PanelContainer = PanelContainer.new()
	dock.name = "StartDock"
	var dock_box: StyleBoxFlat = _flat_box(Color(1.0, 0.98, 0.92, 0.90), int(round(UIKit.px(16.0))))
	dock_box.set_border_width_all(maxi(1, int(round(UIKit.px(2.0)))))
	dock_box.border_color = Color(0.88, 0.66, 0.34)
	dock_box.content_margin_left = UIKit.px(10.0)
	dock_box.content_margin_right = UIKit.px(10.0)
	dock_box.content_margin_top = UIKit.px(3.0)
	dock_box.content_margin_bottom = UIKit.px(3.0)
	dock_box.shadow_color = Color(0.10, 0.05, 0.02, 0.14)
	dock_box.shadow_size = int(round(UIKit.px(4.0)))
	dock_box.shadow_offset = Vector2(0.0, UIKit.px(2.0))
	dock.add_theme_stylebox_override("panel", dock_box)

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "StartRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))
	dock.add_child(row)
	var start: Button = _pill_button("START", true, Vector2(220.0, 66.0))
	start.name = "StartButton"
	start.pressed.connect(_start_game)
	row.add_child(start)
	var hint: Label = UIKit.body_medium_label("Tap START to hear the first word.", 15, true)
	hint.add_theme_color_override("font_color", INK)
	hint.add_theme_constant_override("outline_size", 0)
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(hint)
	return dock


# -----------------------------------------------------------------------------
# Gameplay
# -----------------------------------------------------------------------------

func _build_game_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "GamePanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Take exactly the height the page has left: the question area inside can
	# then shrink (and scroll, only if it must) instead of pushing NEXT off screen.
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _panel_box(10.0, 5.0, 16.0))
	_game_panel = panel

	var host: VBoxContainer = VBoxContainer.new()
	host.name = "GameHost"
	host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	host.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	panel.add_child(host)
	_game_host = host

	# Plain Control sibling: unlike the PanelContainer, it honours anchored children.
	var overlay: Control = Control.new()
	overlay.name = "GameOverlay"
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(overlay)
	panel.add_child(overlay)
	_game_overlay = overlay
	_fill_game()
	return panel


## Rebuilds the inside of the game panel for the current item, in place. Keeping the panel
## itself alive is what lets a wrong answer repaint one card without losing the room around it.
func _fill_game() -> void:
	if _game_host == null or not is_instance_valid(_game_host):
		return
	for child: Node in _game_host.get_children():
		_game_host.remove_child(child)
		child.queue_free()
	_choice_buttons.clear()
	_feedback_panel = null
	_feedback = null
	_progress_label = null
	_progress_bar = null
	_star_label = null
	_next_row = null
	_game_scroll = null
	_game_body = null

	var item: Dictionary = ITEMS[item_index]

	# Progress + stars, each in its own chip so the row reads as a game HUD
	# rather than a settings header.
	var top: HBoxContainer = HBoxContainer.new()
	top.name = "ProgressRow"
	top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	_game_host.add_child(top)
	_progress_label = UIKit.display_label(
		"Item %d of %d" % [item_index + 1, ITEMS.size()], 18, INK)
	_progress_label.name = "ProgressText"
	_progress_label.add_theme_color_override("font_color", Color(0.55, 0.13, 0.23))
	_progress_label.add_theme_constant_override("outline_size", 0)
	var progress_chip: PanelContainer = PanelContainer.new()
	progress_chip.name = "ProgressChip"
	var progress_box: StyleBoxFlat = _flat_box(
		Color(1.0, 0.91, 0.94), int(round(UIKit.px(11.0))))
	progress_box.set_border_width_all(maxi(1, int(round(UIKit.px(2.0)))))
	progress_box.border_color = PINK_TAB
	progress_box.content_margin_left = UIKit.px(8.0)
	progress_box.content_margin_right = UIKit.px(8.0)
	progress_box.content_margin_top = 0.0
	progress_box.content_margin_bottom = 0.0
	progress_chip.add_theme_stylebox_override("panel", progress_box)
	progress_chip.add_child(_progress_label)
	top.add_child(progress_chip)

	var bar_holder: MarginContainer = MarginContainer.new()
	bar_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar_holder.add_theme_constant_override("margin_left", int(round(UIKit.px(4.0))))
	bar_holder.add_theme_constant_override("margin_right", int(round(UIKit.px(4.0))))
	top.add_child(bar_holder)
	_progress_bar = ProgressBar.new()
	_progress_bar.name = "QuestionProgress"
	_progress_bar.max_value = float(ITEMS.size())
	_progress_bar.value = float(item_index)
	_progress_bar.show_percentage = false
	_progress_bar.custom_minimum_size = Vector2(0.0, UIKit.px(16.0))
	var track: StyleBoxFlat = _flat_box(
		Color(1.0, 0.97, 0.88), int(round(UIKit.px(8.0))))
	track.set_border_width_all(maxi(1, int(round(UIKit.px(2.0)))))
	track.border_color = Color(0.82, 0.60, 0.30)
	_progress_bar.add_theme_stylebox_override("background", track)
	_progress_bar.add_theme_stylebox_override("fill", _flat_box(
		GOLD, int(round(UIKit.px(8.0)))))
	bar_holder.add_child(_progress_bar)

	var star_chip: PanelContainer = PanelContainer.new()
	star_chip.name = "StarChip"
	var star_box: StyleBoxFlat = _flat_box(
		Color(1.0, 0.96, 0.80), int(round(UIKit.px(11.0))))
	star_box.set_border_width_all(maxi(1, int(round(UIKit.px(2.0)))))
	star_box.border_color = GOLD
	star_box.content_margin_left = UIKit.px(7.0)
	star_box.content_margin_right = UIKit.px(9.0)
	star_box.content_margin_top = 0.0
	star_box.content_margin_bottom = 0.0
	star_chip.add_theme_stylebox_override("panel", star_box)
	top.add_child(star_chip)
	var star_row: HBoxContainer = HBoxContainer.new()
	star_row.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	star_chip.add_child(star_row)
	star_row.add_child(ArtLibrary.sprite(
		ArtLibrary.UI_STAR, Vector2(UIKit.px(24.0), UIKit.px(24.0))))
	_star_label = UIKit.display_label("Stars: %d / %d" % [stars, MAX_STARS], 18, Color(0.48, 0.30, 0.08))
	_star_label.name = "StarCount"
	_star_label.add_theme_color_override("font_color", Color(0.48, 0.30, 0.08))
	_star_label.add_theme_constant_override("outline_size", 0)
	star_row.add_child(_star_label)

	# The question area is the only flexible part: on a short screen it scrolls
	# while the HUD above and the feedback + NEXT below stay pinned and reachable.
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "QuestionScroll"
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll_style(scroll)
	_game_host.add_child(scroll)
	_game_scroll = scroll
	var body: VBoxContainer = VBoxContainer.new()
	body.name = "QuestionBody"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", int(round(UIKit.px(4.0))))
	scroll.add_child(body)
	_game_body = body

	# Listening prompt: a big blue circular speaker plus a short hint, on its own
	# warm card. The spoken word is never printed, or the item would stop being a
	# listening task.
	var prompt: PanelContainer = PanelContainer.new()
	prompt.name = "ListenCard"
	prompt.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var prompt_box: StyleBoxFlat = _flat_box(
		Color(1.0, 0.995, 0.97), int(round(UIKit.px(18.0))))
	prompt_box.set_border_width_all(maxi(1, int(round(UIKit.px(2.0)))))
	prompt_box.border_color = Color(0.90, 0.72, 0.44)
	prompt_box.content_margin_left = UIKit.px(12.0)
	prompt_box.content_margin_right = UIKit.px(12.0)
	prompt_box.content_margin_top = UIKit.px(2.0)
	prompt_box.content_margin_bottom = UIKit.px(2.0)
	prompt_box.shadow_color = Color(0.10, 0.05, 0.02, 0.12)
	prompt_box.shadow_size = int(round(UIKit.px(4.0)))
	prompt_box.shadow_offset = Vector2(0.0, UIKit.px(2.0))
	prompt.add_theme_stylebox_override("panel", prompt_box)
	_game_body.add_child(prompt)
	var listen: HBoxContainer = HBoxContainer.new()
	listen.name = "ListenRow"
	listen.alignment = BoxContainer.ALIGNMENT_CENTER
	listen.add_theme_constant_override("separation", int(round(UIKit.px(12.0))))
	prompt.add_child(listen)
	var speaker: Button = _speaker_button()
	listen.add_child(speaker)
	var hint_text: String = "Listen to the word, then tap the matching card."
	if mobile_layout_active:
		# The target strip yields on the mobile tier, so the words it carried
		# move here, in one compact line.
		hint_text = "Listen, then tap: %s" % ", ".join(TARGET_WORDS)
	var hint: Label = UIKit.body_medium_label(hint_text, 16, true)
	hint.add_theme_color_override("font_color", INK_SOFT)
	hint.add_theme_constant_override("outline_size", 0)
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	listen.add_child(hint)

	# Exactly two printed word cards.
	var choices: HBoxContainer = HBoxContainer.new()
	choices.name = "ChoiceRow"
	choices.alignment = BoxContainer.ALIGNMENT_CENTER
	choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choices.add_theme_constant_override("separation", int(round(UIKit.px(28.0))))
	_game_body.add_child(choices)
	for choice: Variant in item["choices"] as Array:
		var word: String = str(choice)
		var button: Button = _answer_button(word)
		button.name = "Choice_%s" % word
		button.pressed.connect(_on_choice_pressed.bind(word, button))
		choices.add_child(button)
		_choice_buttons.append(button)

	# One feedback panel: neutral before an answer, then exactly ONE result.
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "FeedbackPanel"
	panel.custom_minimum_size = Vector2(0.0, UIKit.px(40.0))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var panel_box: StyleBoxFlat = _flat_box(Color(1.0, 0.98, 0.92), int(round(UIKit.px(13.0))))
	panel_box.set_border_width_all(maxi(1, int(round(UIKit.px(2.0)))))
	panel_box.border_color = Color(0.88, 0.68, 0.36)
	panel.add_theme_stylebox_override("panel", panel_box)
	var neutral: Label = UIKit.body_medium_label(
		"Tap a card to answer. You can tap the speaker to hear the word again.",
		14 if _compact else 15, true, true)
	neutral.name = "FeedbackHint"
	neutral.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	neutral.add_theme_color_override("font_color", INK_SOFT)
	neutral.add_theme_constant_override("outline_size", 0)
	panel.add_child(neutral)
	_game_host.add_child(panel)
	_feedback_panel = panel

	# A resize (or any rebuild) in the middle of an item must not undo what the learner
	# already earned: repaint the resolved pair, restore the result line and re-offer NEXT.
	if answered:
		for button: Button in _choice_buttons:
			if button.text == str(item["answer"]):
				_style_answer(button, GREEN_SOFT, true)
			else:
				_style_answer(button, CREAM_CARD, true)
		_show_result(true, str(item["answer"]))
		_add_next_row()
	elif tried:
		_show_result(false, str(item["answer"]))


func _speaker_button() -> Button:
	var node: Button = Button.new()
	node.name = "ReplayWord"
	node.text = ""
	node.focus_mode = Control.FOCUS_NONE
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.custom_minimum_size = Vector2(
		maxf(UIKit.px(64.0), _touch_floor()),
		maxf(UIKit.px(64.0), _touch_floor()))
	var radius: int = int(round(UIKit.px(44.0)))
	var normal: StyleBoxFlat = _flat_box(BLUE, radius)
	normal.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	normal.border_color = BLUE_DEEP
	node.add_theme_stylebox_override("normal", normal)
	var hover: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	hover.bg_color = BLUE.lightened(0.12)
	node.add_theme_stylebox_override("hover", hover)
	var pressed: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	pressed.bg_color = BLUE.darkened(0.12)
	node.add_theme_stylebox_override("pressed", pressed)
	node.add_theme_stylebox_override("hover_pressed", pressed.duplicate())
	node.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var glyph: SpeakerGlyph = SpeakerGlyph.new()
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(glyph)
	node.add_child(glyph)
	node.pressed.connect(_on_replay_pressed)
	return node


func _answer_button(word: String) -> Button:
	var node: Button = Button.new()
	node.text = word
	node.focus_mode = Control.FOCUS_NONE
	node.clip_text = false
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.custom_minimum_size = Vector2(
		maxf(UIKit.px(160.0) if _compact else UIKit.px(215.0), UIKit.px(UIKit.MIN_TOUCH.x)),
		_touch_floor())
	node.add_theme_font_override("font", UIKit.font_display_face())
	node.add_theme_font_size_override("font_size", UIKit.sfont(32) if _compact else UIKit.sfont(42))
	for state: String in [
		"font_color", "font_hover_color", "font_pressed_color",
		"font_focus_color", "font_disabled_color",
	]:
		node.add_theme_color_override(state, INK)
	_style_answer(node, CREAM_CARD, false)
	return node


func _style_answer(node: Button, tint: Color, locked: bool) -> void:
	var radius: int = int(round(UIKit.px(20.0)))
	var edge: Color = _answer_edge(tint)
	var normal: StyleBoxFlat = _flat_box(tint, radius)
	normal.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	normal.border_width_bottom = maxi(3, int(round(UIKit.px(6.0))))
	normal.border_color = edge
	normal.content_margin_top = UIKit.px(4.0)
	normal.content_margin_bottom = UIKit.px(4.0)
	normal.shadow_color = Color(0.10, 0.05, 0.02, 0.20)
	normal.shadow_size = int(round(UIKit.px(6.0)))
	normal.shadow_offset = Vector2(0.0, UIKit.px(4.0))
	for state: String in ["normal", "disabled"]:
		node.add_theme_stylebox_override(state, normal.duplicate())
	var hover: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	hover.bg_color = tint.lightened(0.08)
	hover.border_color = PINK_TAB if edge == Color(0.72, 0.48, 0.22) else edge.lightened(0.10)
	node.add_theme_stylebox_override("hover", hover)
	var pressed: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	pressed.bg_color = tint.darkened(0.08)
	pressed.shadow_offset = Vector2(0.0, UIKit.px(1.0))
	pressed.shadow_size = int(round(UIKit.px(2.0)))
	node.add_theme_stylebox_override("pressed", pressed)
	node.add_theme_stylebox_override("hover_pressed", pressed.duplicate())
	node.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	node.disabled = locked


## Border that matches the answer state instead of one flat brown for every card.
func _answer_edge(tint: Color) -> Color:
	if tint == GREEN_SOFT:
		return GREEN_DEEP
	if tint == CORAL_SOFT:
		return CORAL_DEEP
	return Color(0.72, 0.48, 0.22)


func _paint_choices(chosen: Button, answer: String, correct: bool) -> void:
	for button: Button in _choice_buttons:
		if not is_instance_valid(button):
			continue
		if correct and button.text == answer:
			_style_answer(button, GREEN_SOFT, true)
		elif not correct and button == chosen:
			_style_answer(button, CORAL_SOFT, false)
		else:
			_style_answer(button, CREAM_CARD, false)


func _show_result(correct: bool, answer: String) -> void:
	if _feedback_panel == null or not is_instance_valid(_feedback_panel):
		return
	var fill: Color = GREEN_SOFT if correct else CORAL_SOFT
	var edge: Color = GREEN_DEEP if correct else CORAL_DEEP
	var box: StyleBoxFlat = _flat_box(fill, int(round(UIKit.px(13.0))))
	box.set_border_width_all(maxi(2, int(round(UIKit.px(2.0)))))
	box.border_color = edge
	_feedback_panel.add_theme_stylebox_override("panel", box)
	if correct:
		_set_feedback_message(
			"Great job! You found '%s'." % answer, GREEN_DEEP, ArtLibrary.UI_STAR)
	else:
		_set_feedback_message(
			"Try again! Listen to the word once more.", CORAL_DEEP,
			ArtLibrary.UI_ACTIVITY_SOUND)


func _clear_feedback_panel() -> void:
	if _feedback_panel == null or not is_instance_valid(_feedback_panel):
		return
	for child: Node in _feedback_panel.get_children():
		_feedback_panel.remove_child(child)
		child.queue_free()
	_feedback = null


func _set_feedback_message(message: String, colour: Color, icon: Texture2D = null) -> void:
	_clear_feedback_panel()
	if _feedback_panel == null or not is_instance_valid(_feedback_panel):
		return
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(round(UIKit.px(8.0))))
	if icon != null:
		var glyph: TextureRect = ArtLibrary.sprite(
			icon, Vector2(UIKit.px(26.0), UIKit.px(26.0)))
		glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(glyph)
	var label: Label = UIKit.body_medium_label(message, 16, true, true)
	label.name = "Feedback"
	label.add_theme_font_size_override("font_size", int(round(UIKit.px(20.0))))
	label.add_theme_color_override("font_color", colour)
	label.add_theme_constant_override("outline_size", 0)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	_feedback_panel.add_child(row)
	_feedback = label


func _on_choice_pressed(word: String, button: Button) -> void:
	if answered or completed:
		return
	var item: Dictionary = ITEMS[item_index]
	var answer: String = str(item["answer"])
	var correct: bool = word == answer
	if correct:
		answered = true
		# First-try scoring (approved D2): a star is earned only when the FIRST
		# submitted answer for this item is correct. A retry after a wrong tap
		# still completes the item but earns no star retroactively.
		var earned_star: bool = not tried and not scored_items.has(item_index)
		if earned_star:
			scored_items[item_index] = true
			stars = mini(stars + 1, MAX_STARS)
		if _star_label != null and is_instance_valid(_star_label):
			_star_label.text = "Stars: %d / %d" % [stars, MAX_STARS]
		_paint_choices(button, answer, true)
		_show_result(true, answer)
		_pulse_feedback(Color(1.0, 0.96, 0.70))
		if earned_star:
			Session1Audio.play_sfx(Session1Audio.KEY_STAR)
			_play_star_pop()
		else:
			Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
		_add_next_row()
	else:
		tried = true
		if not missed.has(answer):
			missed.append(answer)
		_paint_choices(button, answer, false)
		_show_result(false, answer)
		_pulse_feedback(Color(1.0, 0.76, 0.76))
		Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
		# The item stays open: both cards remain tappable and the word is spoken again.
		_speak()


func _add_next_row() -> void:
	if _game_host == null or not is_instance_valid(_game_host):
		return
	if _next_row != null and is_instance_valid(_next_row):
		return
	_next_row = HBoxContainer.new()
	_next_row.name = "NextRow"
	_next_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_game_host.add_child(_next_row)
	var next: Button = _pill_button("NEXT", true, Vector2(180.0, 58.0))
	next.name = "NextButton"
	next.pressed.connect(_on_next_pressed)
	_next_row.add_child(next)


## A short colour flash on the feedback panel: warm for a star, gentle pink for a
## retry. Only the panel's modulate changes, so no container geometry jumps.
func _pulse_feedback(flash: Color) -> void:
	if _feedback_panel == null or not is_instance_valid(_feedback_panel):
		return
	if _feedback_tween != null and _feedback_tween.is_valid():
		_feedback_tween.kill()
	_feedback_panel.modulate = Color.WHITE
	_feedback_tween = create_tween()
	_feedback_tween.tween_property(_feedback_panel, "modulate", flash, 0.08)
	_feedback_tween.tween_property(_feedback_panel, "modulate", Color.WHITE, 0.22)


func _on_next_pressed() -> void:
	if not answered:
		return
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	item_index += 1
	if item_index >= ITEMS.size():
		_finish()
		return
	answered = false
	tried = false
	_render_game(true)


## Public entry point used by NEXT, START and the regression tests. Rebuilds the game area
## for the current item, then (optionally) speaks the target word automatically.
func _render_game(autoplay: bool) -> void:
	if not is_inside_tree():
		return
	if completed:
		_rebuild()
		return
	if not started or _game_host == null:
		started = true
		_rebuild()
	else:
		_fill_game()
	if autoplay:
		_speak()


func _start_game() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	started = true
	answered = false
	tried = false
	_rebuild()
	_speak()


func _on_replay_pressed() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	_speak()


## Requests the current target word. AudioManager stops any previous voice before starting
## the new stream, so a fast double-tap can never overlap two pronunciations.
func _speak() -> void:
	if completed or item_index >= ITEMS.size():
		return
	Session1Audio.stop_voice()
	last_spoken_word = str((ITEMS[item_index] as Dictionary)["spoken"])
	last_play_ok = Session1Audio.play_word(last_spoken_word)
	if not last_play_ok:
		_set_feedback_message(
			"No recording for '%s' is available right now." % last_spoken_word, CORAL_DEEP)


func _play_star_pop() -> void:
	if _game_overlay == null or not is_instance_valid(_game_overlay):
		return
	# Remove the previous pop immediately. queue_free() alone keeps it in the tree for
	# the rest of the frame, so Godot would rename the new node and the reward would
	# alternate between "StarPop" and a generated name.
	for child: Node in _game_overlay.get_children():
		if str(child.name).begins_with("StarPop"):
			_game_overlay.remove_child(child)
			child.queue_free()

	# A prominent burst over the feedback area, not a stamp in the corner: the star is
	# the reward for the item, so it has to read from across the room.
	var burst: Control = Control.new()
	burst.name = "StarPop"
	burst.mouse_filter = Control.MOUSE_FILTER_IGNORE
	burst.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	burst.offset_left = -UIKit.px(60.0)
	burst.offset_right = UIKit.px(60.0)
	# Sit ABOVE the NEXT row (which occupies the bottom ~100 px) so the burst
	# celebrates over the feedback area without ever covering the NEXT label.
	burst.offset_top = -UIKit.px(216.0)
	burst.offset_bottom = -UIKit.px(120.0)
	_game_overlay.add_child(burst)

	var star: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_STAR, Vector2(UIKit.px(96.0), UIKit.px(96.0)))
	star.name = "StarPopIcon"
	star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	UIKit.full_rect(star)
	burst.add_child(star)

	burst.pivot_offset = Vector2(UIKit.px(60.0), UIKit.px(48.0))
	burst.scale = Vector2(0.35, 0.35)
	burst.rotation = -0.18
	if _star_tween != null and _star_tween.is_valid():
		_star_tween.kill()
	_star_tween = create_tween()
	_star_tween.set_parallel(true)
	_star_tween.tween_property(burst, "scale", Vector2.ONE, 0.32) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_star_tween.tween_property(burst, "rotation", 0.0, 0.32) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_star_tween.tween_property(burst, "modulate:a", 0.0, 0.45).set_delay(0.55)


# -----------------------------------------------------------------------------
# Completion
# -----------------------------------------------------------------------------

func _finish() -> void:
	if _finish_recorded:
		return
	_finish_recorded = true
	completed = true
	started = true
	Session1Audio.play_sfx(Session1Audio.KEY_COMPLETE)
	# Step-2 record (approved D7): existing keys preserved, correct is max-merged
	# so a weaker replay never lowers the stored best, attempts increments once.
	# No stars/unlocks/session attempt here -- those belong to PLAY (step 4).
	var d: Dictionary = GameState.home_word_corner.duplicate(true)
	var existing: Dictionary = {}
	var previous: Variant = d.get("step2", {})
	if typeof(previous) == TYPE_DICTIONARY:
		existing = (previous as Dictionary).duplicate(true)
	d["step2"] = {
		"correct": maxi(int(existing.get("correct", 0)), stars),
		"total": ITEMS.size(),
		"attempts": int(existing.get("attempts", 0)) + 1,
		"missed": missed.duplicate(),
		"completed": true,
	}
	GameState.home_word_corner = d
	GameState.save_progress()
	_rebuild()


func _build_completion_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "CompletionPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var box: StyleBoxFlat = _flat_box(Color(1.0, 0.96, 0.84), int(round(UIKit.px(20.0))))
	box.set_border_width_all(maxi(2, int(round(UIKit.px(3.0)))))
	box.border_color = Color(0.86, 0.58, 0.22)
	box.content_margin_left = UIKit.px(12.0)
	box.content_margin_right = UIKit.px(12.0)
	box.content_margin_top = UIKit.px(8.0)
	box.content_margin_bottom = UIKit.px(8.0)
	panel.add_theme_stylebox_override("panel", box)

	var column: VBoxContainer = VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", int(round(UIKit.px(5.0))))
	panel.add_child(column)

	var reward: Control = Control.new()
	reward.name = "CompletionReward"
	reward.custom_minimum_size = Vector2(0.0, UIKit.px(80.0))
	column.add_child(reward)
	var halo: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_STARBURST, Vector2(UIKit.px(150.0), UIKit.px(80.0)))
	halo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	halo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	halo.modulate = Color(1.0, 0.88, 0.30, 0.92)
	halo.set_anchors_preset(Control.PRESET_CENTER)
	halo.offset_left = -UIKit.px(75.0)
	halo.offset_top = -UIKit.px(40.0)
	halo.offset_right = UIKit.px(75.0)
	halo.offset_bottom = UIKit.px(40.0)
	reward.add_child(halo)
	var trophy: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_ICON_REWARD, Vector2(UIKit.px(58.0), UIKit.px(58.0)))
	trophy.set_anchors_preset(Control.PRESET_CENTER)
	trophy.offset_left = -UIKit.px(29.0)
	trophy.offset_top = -UIKit.px(29.0)
	trophy.offset_right = UIKit.px(29.0)
	trophy.offset_bottom = UIKit.px(29.0)
	reward.add_child(trophy)

	var heading: Label = UIKit.display_label("Congratulations!", 30, GREEN_DEEP)
	heading.name = "CompletionTitle"
	column.add_child(heading)

	var subtitle: Label = UIKit.display_label(
		"You completed Word Corner!", 20, INK)
	subtitle.name = "CompletionSubtitle"
	column.add_child(subtitle)

	var score: Label = UIKit.display_label(
		"Stars earned: %d / %d" % [stars, ITEMS.size()], 22, INK)
	score.name = "CompletionScore"
	var score_chip: PanelContainer = PanelContainer.new()
	score_chip.name = "ScoreChip"
	score_chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var score_box: StyleBoxFlat = _flat_box(
		Color(1.0, 0.95, 0.76), int(round(UIKit.px(14.0))))
	score_box.set_border_width_all(maxi(1, int(round(UIKit.px(2.0)))))
	score_box.border_color = GOLD
	score_box.content_margin_left = UIKit.px(14.0)
	score_box.content_margin_right = UIKit.px(14.0)
	score_box.content_margin_top = UIKit.px(2.0)
	score_box.content_margin_bottom = UIKit.px(2.0)
	score_chip.add_theme_stylebox_override("panel", score_box)
	score_chip.add_child(score)
	column.add_child(score_chip)

	var star_row: HBoxContainer = HBoxContainer.new()
	star_row.name = "CompletionStars"
	star_row.alignment = BoxContainer.ALIGNMENT_CENTER
	star_row.add_theme_constant_override("separation", int(round(UIKit.px(2.0))))
	column.add_child(star_row)
	for index: int in ITEMS.size():
		var earned: bool = index < stars
		var star: TextureRect = ArtLibrary.sprite(
			ArtLibrary.UI_STAR, Vector2(UIKit.px(26.0), UIKit.px(26.0)))
		star.name = "EarnedStar_%d" % (index + 1)
		star.modulate = Color(1.0, 1.0, 1.0, 1.0) if earned else Color(0.55, 0.55, 0.55, 0.45)
		star_row.add_child(star)
		if earned:
			# A staggered pop-in so the earned stars read as a celebration, not a
			# static tally. The tween is owned by the star, so a rebuild kills it.
			star.modulate.a = 0.0
			var pop: Tween = star.create_tween()
			pop.tween_property(star, "modulate:a", 1.0, 0.24).set_delay(0.07 * float(index))

	var praise: Label = UIKit.body_medium_label(_praise_text(), 16, true, true)
	praise.name = "CompletionMessage"
	praise.add_theme_color_override("font_color", INK)
	praise.add_theme_constant_override("outline_size", 0)
	column.add_child(praise)

	if not missed.is_empty():
		var missed_label: Label = UIKit.body_medium_label(
			"Words to practice: %s" % ", ".join(missed), 16, true, true)
		missed_label.name = "CompletionMissed"
		missed_label.add_theme_color_override("font_color", INK)
		missed_label.add_theme_constant_override("outline_size", 0)
		column.add_child(missed_label)

	var actions: HBoxContainer = HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", int(round(UIKit.px(10.0))))
	column.add_child(actions)
	var again: Button = _pill_button("PRACTICE AGAIN", false, Vector2(210.0, 62.0))
	again.name = "PracticeAgain"
	again.pressed.connect(_practice_again)
	actions.add_child(again)
	var back: Button = _pill_button("BACK TO WORD CORNER", true, Vector2(240.0, 62.0))
	back.name = "BackToHub"
	back.pressed.connect(_on_home_pressed)
	actions.add_child(back)
	return panel


func _praise_text() -> String:
	if stars >= MAX_STARS:
		return "Perfect listening! You matched every word. Keep up the great work!"
	if stars >= 7:
		return "Great listening! You matched most of the words. Practice again to earn every star."
	if stars >= 4:
		return "Nice effort! Listen carefully and try again to earn more stars."
	return "Keep going! Listen to each word and try again. You can do it!"


func _practice_again() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	item_index = 0
	stars = 0
	missed.clear()
	answered = false
	tried = false
	completed = false
	_finish_recorded = false
	started = true
	scored_items.clear()
	_rebuild()
	_speak()


func _on_home_pressed() -> void:
	home_press_count += 1
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	Session1Audio.stop_voice()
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


func _panel_box(pad_h: float, pad_v: float, radius: float) -> StyleBoxFlat:
	var box: StyleBoxFlat = _flat_box(CREAM, int(round(UIKit.px(radius))))
	box.set_border_width_all(maxi(1, int(round(UIKit.px(2.0)))))
	box.border_color = Color(0.86, 0.66, 0.34)
	box.content_margin_left = UIKit.px(pad_h)
	box.content_margin_right = UIKit.px(pad_h)
	box.content_margin_top = UIKit.px(pad_v)
	box.content_margin_bottom = UIKit.px(pad_v)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.14)
	box.shadow_size = int(round(UIKit.px(5.0)))
	box.shadow_offset = Vector2(0.0, UIKit.px(3.0))
	return box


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
	node.add_theme_font_size_override("font_size", UIKit.sfont(17))
	var ink: Color = CREAM if primary else INK
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		node.add_theme_color_override(state, ink)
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


func _scroll_style(scroll: ScrollContainer) -> void:
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	var pad: float = UIKit.px(4.0)
	var trough: StyleBoxFlat = _flat_box(Color(0.10, 0.05, 0.02, 0.08), int(round(UIKit.px(6.0))))
	trough.content_margin_left = pad
	trough.content_margin_right = pad
	bar.add_theme_stylebox_override("scroll", trough)
	bar.add_theme_stylebox_override("scroll_focus", StyleBoxEmpty.new())
	var thumb: StyleBoxFlat = _flat_box(Color(0.45, 0.28, 0.14, 0.55), int(round(UIKit.px(6.0))))
	thumb.content_margin_left = pad
	thumb.content_margin_right = pad
	bar.add_theme_stylebox_override("grabber", thumb)
	var hot: StyleBoxFlat = _flat_box(Color(0.45, 0.28, 0.14, 0.85), int(round(UIKit.px(6.0))))
	hot.content_margin_left = pad
	hot.content_margin_right = pad
	bar.add_theme_stylebox_override("grabber_highlight", hot)
	bar.add_theme_stylebox_override("grabber_pressed", hot)


# =============================================================================
# Custom-drawn glyphs (no shaders, no Vulkan features).
# =============================================================================

## Big blue speaker drawn on a transparent Button, so the control reads as the
## reference's circular speaker without depending on an emoji font.
class SpeakerGlyph extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		if r.size.x <= 1.0 or r.size.y <= 1.0:
			return
		var centre: Vector2 = r.get_center()
		var s: float = minf(r.size.x, r.size.y) * 0.24
		var speaker: PackedVector2Array = PackedVector2Array([
			centre + Vector2(-s * 1.15, -s * 0.42), centre + Vector2(-s * 0.50, -s * 0.42),
			centre + Vector2(s * 0.25, -s), centre + Vector2(s * 0.25, s),
			centre + Vector2(-s * 0.50, s * 0.42), centre + Vector2(-s * 1.15, s * 0.42)])
		speaker.append(speaker[0])
		draw_colored_polygon(speaker, Color.WHITE)
		draw_polyline(speaker, Color(0.05, 0.18, 0.38), maxf(1.0, UIKit.px(2.0)), true)
		draw_arc(centre + Vector2(s * 0.18, 0.0), s * 0.62, -0.9, 0.9, 12, Color.WHITE,
			maxf(2.0, UIKit.px(4.0)), true)
		draw_arc(centre + Vector2(s * 0.18, 0.0), s * 1.02, -0.8, 0.8, 12, Color.WHITE,
			maxf(2.0, UIKit.px(4.0)), true)


## Speech-bubble tail. Flat triangle in the bubble's cream with its gold contour.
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
			Vector2(0.0, r.size.y * 0.9)])
		draw_colored_polygon(points, BUBBLE_FILL)
		points.append(points[0])
		draw_polyline(points, BUBBLE_EDGE, maxf(1.0, UIKit.px(2.0)), true)


## Numbered circle used by the five instruction cards.
class InstructionBadge extends Control:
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
		draw_arc(centre, radius, 0.0, TAU, 24, Color(0.30, 0.16, 0.06),
			maxf(1.5, UIKit.px(2.0)), true)
		var font: Font = UIKit.font_display_face()
		if font == null:
			return
		var font_size: int = UIKit.sfont(13)
		var text: String = str(number)
		var measured: Vector2 = font.get_string_size(
			text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
		draw_string(font, centre - Vector2(measured.x * 0.5, -font_size * 0.34), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Color.WHITE)





