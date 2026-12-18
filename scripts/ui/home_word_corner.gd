class_name HomeWordCorner
extends Control
const UiKit = preload("res://scripts/ui/ui_kit.gd")
const ArtLibrary = preload("res://scripts/ui/art_library.gd")
## Session 1 - HOME: Word Corner.
##
## MODERN STORYBOOK ADVENTURE (2026-10-30 redesign).
##
## The previous passes wrapped six parchment cards in thick wooden frames and stacked them
## inside a village parallax. Every one of the reported defects came from that structure:
##
##  * `UIKit.padded_card(12, 8)` drew parchment_panel.svg, whose own painted contour sits
##    ~28px inside the texture. With 8px of padding the card titles landed ON that contour.
##  * Each card stacked a 28px icon row, a wrapping description and a 88px-tall
##    UIKit.button(), so a card needed ~200px. Three rows plus header, word chips, intro and
##    footer cannot fit 720px, which is what pushed the bottom row under the fold and put a
##    raw, unstyled scrollbar on screen.
##  * The hub's own chooser called `_render_hub()` (which rebuilt the page wrapper) and the
##    lesson callbacks called `_render_step1()` directly, appending a second copy of the
##    screen on top of the first instead of replacing it.
##
## So this screen no longer uses the wooden card look at all. It is built from one calm sky
## page, white rounded panels with real padding, and a two-column grid of flat white activity
## cards whose whole surface is the tap target. Sizes stay inside UIKit.px() so the same
## layout survives 1280x720, 1024x600 and 800x600; the scroll view is a designed fallback,
## not the primary layout.
##
## Presentation and Session 1 activity logic only. Progression still goes through GameState.

const MAP_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
## Daily Word Warm-Up is launched from the Player Hub, so its BACK returns there.
const PLAYER_HUB_SCENE: String = "res://scenes/ui/PlayerHub.tscn"
## Session 1 HOME / LEARN opens the illustrated Word Corner lesson as its own screen.
## The hub below keeps all four cards, titles and buttons; only LEARN's destination changes.
const WORD_CORNER_SCENE: String = "res://scenes/ui/WordCornerActivity.tscn"
## Session 1 HOME / EXPLORE opens its own production activity.
const EXPLORE_SCENE: String = "res://scenes/ui/WordCornerExplore.tscn"
## Session 1 HOME / SIMULATE opens the sentence-listening activity.
const SIMULATE_SCENE: String = "res://scenes/ui/WordCornerSimulate.tscn"
## Session 1 HOME / PLAY opens the two-part Home Word Hunt activity.
const PLAY_SCENE: String = "res://scenes/ui/WordCornerPlay.tscn"

const TARGET_WORDS: Array = ["the", "a", "to", "is", "it"]
## The one existing object illustration that matches this activity's content: the bag
## from "It is a bag.". The five target words are function words with no object of their
## own, so Part A deliberately shows no unrelated picture.
const ART_BAG_PICTURE: Texture2D = preload("res://assets/art/word_corner/bag_picture.svg")
## Household-object pictures that already ship with the project. They give the
## intro's "objects found at home" instruction something real to look at; no new
## asset is invented.
const ART_BOOK_PICTURE: Texture2D = preload("res://assets/art/word_corner/clue_book.svg")
const ART_TOY_PICTURE: Texture2D = preload("res://assets/art/word_corner/toy_picture.svg")

## Page padding. Deliberately wider than the old 16px so the sky stays visible around the
## content, which is what keeps the learning panels reading as a calm sheet on a backdrop.
const PAGE_MARGIN_H: float = 24.0
const PAGE_MARGIN_V: float = 14.0
const PAGE_GAP: float = 8.0

# --- palette (Session 1 local) ------------------------------------------------
# Sky blue surround, white learning surfaces, deep navy ink, leaf green actions, warm gold
# stars and a soft orange accent. Every ink/background pair below is dark-on-light or
# light-on-green, so nothing is set as dark text on a dark card.
const COLOR_NAVY: Color = Color(0.075, 0.145, 0.28)
const COLOR_NAVY_SOFT: Color = Color(0.30, 0.375, 0.49)
const COLOR_PANEL: Color = Color(0.995, 0.988, 0.968)
const COLOR_PANEL_EDGE: Color = Color(0.855, 0.885, 0.925)
const COLOR_CARD: Color = Color(1.0, 1.0, 1.0)
const COLOR_CARD_EDGE: Color = Color(0.875, 0.905, 0.94)
const COLOR_CHIP: Color = Color(1.0, 0.975, 0.91)
const COLOR_CHIP_EDGE: Color = Color(0.97, 0.83, 0.58)
const COLOR_LEAF: Color = Color(0.196, 0.588, 0.275)
const COLOR_LEAF_DEEP: Color = Color(0.129, 0.435, 0.196)
## Fill for the action pills. Deeper than COLOR_LEAF so white lettering on it clears 4.5:1
## contrast; the lighter green stays for hover washes and card borders.
const COLOR_ACTION: Color = Color(0.157, 0.486, 0.235)
const COLOR_STAR_SOFT: Color = Color(1.0, 0.945, 0.79)
const COLOR_SCRIM_EDGE: Color = Color(0.09, 0.20, 0.33)

var _view: String = "hub"
## View requested by the screen that navigates here (HomeActivitySelect picks the lesson or
## the activity hub on the Day 1 HOME screen). SceneRouter replaces the whole scene, so a
## script-level value is the only channel that survives the change. _ready() consumes it and
## puts it back to "hub", which keeps a plain navigation opening the hub.
static var entry_view: String = "hub"
var _container: VBoxContainer = null
## Views whose completion jingle has already played, so re-rendering a results screen
## cannot restart it.
var _completion_jingles: Dictionary = {}
## Captions that are navigation or narration controls rather than answer choices, so
## _answer_buttons() can never mark or disable a NEXT or PLAY button.
const NON_ANSWER_CAPTIONS: Array = [
	"NEXT", "TRY AGAIN", "BACK", "BACK TO VILLAGE", "CONTINUE TO STEP 2",
	"VIEW MY PROGRESS", "VILLAGE",
]

## Activity views that carry the shared top Back bar. The hub is a menu rather than an
## activity, and My Progress already ships BACK plus BACK TO VILLAGE at its foot,
## so neither of those gets a second control.
const ACTIVITY_VIEWS: Array = ["daily", "step1", "step2", "step3", "step4"]

## Control prefixes that belong to narration controls, never to an answer choice.
const NARRATION_PREFIXES: Array = ["PLAY", "REPLAY", "HEAR"]

var _daily_index: int = 0
var _daily_correct: int = 0
var _daily_missed: Array = []
var _daily_answered: bool = false
## True once this item has been answered wrongly: a later correct answer resolves the word
## but must not add a second point.
var _daily_tried: bool = false
## Daily gameplay state. `_daily_started` gates the intro; the two arrays keep one
## first-attempt result and one attempt count per official item, so first-attempt
## accuracy is never mixed with the eventual (always correct) result.
var _daily_started: bool = false
var _daily_first_attempt: Array = []
var _daily_attempts: Array = []
var _daily_final_correct: int = 0
## Existing production HOME presentation, built once for the daily view and spared
## by _clear() like the LEARN hosts spare theirs. Null until the daily view opens.
var _daily_presentation: HomeWordCornerPresentation = null


## The logical page width. The intro's instruction list uses two columns on the
## wide landscape canvas and one on a narrow one.
func _page_width() -> float:
	if not is_inside_tree():
		return UiKit.DESIGN_SIZE.x
	var width: float = get_viewport().get_visible_rect().size.x
	return width if width > 1.0 else UiKit.DESIGN_SIZE.x
var _step1_explored: Array = []
var _step1_word: String = ""
var _step2_index: int = 0
var _step2_correct: int = 0
var _step2_missed: Array = []
var _step2_answered: bool = false
var _step2_tried: bool = false
var _step3_index: int = 0
var _step3_correct: int = 0
var _step3_missed: Array = []
var _step3_answered: bool = false
var _step3_tried: bool = false
## Index of the Step 3 item whose sentence has already been narrated, so re-rendering the
## SAME question (retry, voice toggle) never restarts it. -1 means "nothing narrated yet".
var _step3_narrated_index: int = -1
var _step4_index: int = 0
var _step4_correct: int = 0
var _step4_missed: Array = []
var _step4_answered: bool = false
var _step4_tried: bool = false
## True when Step 4's first run of a session has just crossed into part 2, so the screen
## can explain the change of task instead of silently swapping the layout.
var _step4_intro_part2: bool = false
## Once-guards for finish recording (approved D7): a completed attempt is recorded
## exactly once per run, never on re-render.
var _daily_recorded: bool = false
var _step2_recorded: bool = false
var _step3_recorded: bool = false
var _step4_recorded: bool = false

const DAILY: Array = [
	{"kind": "listen", "spoken": "the", "choices": ["the", "a"], "answer": "the"},
	{"kind": "listen", "spoken": "a", "choices": ["to", "a"], "answer": "a"},
	{"kind": "listen", "spoken": "to", "choices": ["to", "is"], "answer": "to"},
	{"kind": "listen", "spoken": "is", "choices": ["it", "is"], "answer": "is"},
	{"kind": "listen", "spoken": "it", "choices": ["it", "the"], "answer": "it"},
	{"kind": "find", "sentence": "It is a bag.", "target": "it", "answer": "it"},
	{"kind": "find", "sentence": "It is a bag.", "target": "is", "answer": "is"},
	{"kind": "find", "sentence": "It is a bag.", "target": "a", "answer": "a"},
	{"kind": "cards", "cards": ["the", "a"], "target": "the", "answer": "the"},
	{"kind": "cards", "cards": ["to", "is"], "target": "to", "answer": "to"},
]

const STEP2: Array = [
	{"spoken": "the", "choices": ["the", "a"], "answer": "the"},
	{"spoken": "a", "choices": ["to", "a"], "answer": "a"},
	{"spoken": "to", "choices": ["to", "is"], "answer": "to"},
	{"spoken": "is", "choices": ["it", "is"], "answer": "is"},
	{"spoken": "it", "choices": ["it", "the"], "answer": "it"},
	{"spoken": "the", "choices": ["a", "the"], "answer": "the"},
	{"spoken": "to", "choices": ["is", "to"], "answer": "to"},
	{"spoken": "it", "choices": ["it", "a"], "answer": "it"},
	{"spoken": "is", "choices": ["is", "the"], "answer": "is"},
	{"spoken": "a", "choices": ["a", "it"], "answer": "a"},
]

const STEP3: Array = [
	{"sentence": "It is a bag.", "target": "it", "answer": "it"},
	{"sentence": "It is a bag.", "target": "is", "answer": "is"},
	{"sentence": "It is a bag.", "target": "a", "answer": "a"},
	{"sentence": "The bag is here.", "target": "the", "answer": "the"},
	{"sentence": "I go to the room.", "target": "to", "answer": "to"},
	{"sentence": "It is a toy.", "target": "it", "answer": "it"},
	{"sentence": "It is a toy.", "target": "is", "answer": "is"},
	{"sentence": "It is a book.", "target": "a", "answer": "a"},
	{"sentence": "The bag is red.", "target": "the", "answer": "the"},
	{"sentence": "I go to the door.", "target": "to", "answer": "to"},
	{"sentence": "It is a bag.", "target": "first", "answer": "It"},
	{"sentence": "It is a bag.", "target": "is", "answer": "is"},
	{"sentence": "It is a bag.", "target": "a", "answer": "a"},
	{"sentence": "The bag is red.", "target": "first", "answer": "The"},
	{"sentence": "The bag is red.", "target": "is", "answer": "is"},
	{"sentence": "I go to the room.", "target": "to", "answer": "to"},
	{"sentence": "It is a toy.", "target": "first", "answer": "It"},
	{"sentence": "It is a toy.", "target": "a", "answer": "a"},
	{"sentence": "The book is here.", "target": "the", "answer": "The"},
	{"sentence": "I go to the door.", "target": "to", "answer": "to"},
]

func _ready() -> void:
	UiKit.fill(self)
	UiKit.begin_for(self)
	_apply_entry_view()
	_render()


## Applies a view requested before the scene change (see `entry_view`) and resets the
## request, so the next plain arrival opens the hub instead of replaying this one.
func _apply_entry_view() -> void:
	var requested: String = entry_view
	entry_view = "hub"
	if requested.is_empty() or requested == "hub":
		return
	if not (ACTIVITY_VIEWS.has(requested) or requested == "progress"):
		push_warning("[HomeWordCorner] Unknown entry view '%s'; opening the hub." % requested)
		return
	_reset_view_state(requested)
	_view = requested

# ---------- page scaffolding ----------
## Replaces the old `_wrap()` + `_render_hub()` pair.
##
## The old pair rebuilt the page wrapper from inside the view builder, so opening the hub
## from an activity stacked a second backdrop, margin and scroll view on top of the first.
## There is now exactly one page builder; every view appends its content to `_container`.
func _render() -> void:
	_clear()
	# Every Session 1 view sits on the same calm sky page, hub and activities alike. The
	# activities used the illustrated parallax plate, which is authored 1920x720 and sized
	# from UIKit.scale rather than from the Control -- on any window taller than 16:9 it
	# stopped short and left the engine's clear colour (a grey band 24px tall at 1024x600,
	# 150px at 800x600) showing across the bottom. The calm page is drawn at `size`, so it
	# covers the viewport at every aspect ratio.
	# The Daily Warm-Up instead runs directly over the existing production HOME
	# presentation (full-screen room, no large panel); every other view keeps the
	# calm page exactly as before.
	if _view == "daily":
		_ensure_daily_presentation()
	else:
		if _daily_presentation != null and is_instance_valid(_daily_presentation):
			_daily_presentation.visible = false
		add_child(_calm_page_backdrop())

	var page: MarginContainer = MarginContainer.new()
	UiKit.fill(page)
	var view_size: Vector2 = get_viewport().get_visible_rect().size
	var side_margin: float = UiKit.safe_inset(view_size.x, true)
	var vertical_margin: float = UiKit.safe_inset(view_size.y, false)
	page.add_theme_constant_override("margin_left", int(UiKit.px(side_margin)))
	page.add_theme_constant_override("margin_right", int(UiKit.px(side_margin)))
	page.add_theme_constant_override("margin_top", int(UiKit.px(vertical_margin)))
	page.add_theme_constant_override("margin_bottom", int(UiKit.px(vertical_margin)))
	add_child(page)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(UiKit.px(PAGE_GAP)))
	page.add_child(column)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "PageScroll"
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll_style(scroll)
	column.add_child(scroll)

	var content: VBoxContainer = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", int(UiKit.px(PAGE_GAP)))
	scroll.add_child(content)
	_container = content
	# The scroll view only takes over when the content genuinely cannot fit. At 1280x720 the
	# column is stretched to the viewport so the activity grid can share out the spare height
	# instead of leaving a dead band above the footer.
	scroll.resized.connect(_match_page_height.bind(scroll, content))
	_match_page_height.call_deferred(scroll, content)

	if _view == "hub":
		_render_hub()
		column.add_child(_hub_footer())
	elif _view == "daily":
		# No activity shell: the learning content sits directly on the room, with
		# only small translucent backing where text needs it (see _render_daily).
		_container = content
		_render_activity()
	else:
		# Activity shell: one warm-white learning panel over the calm sky, so body copy,
		# feedback and results are always dark-on-light instead of floating on the
		# illustration. The shell is a container, not a fixed rect, so it follows the page
		# height at every resolution and scrolls on the short screens rather than clipping.
		var shell: PanelContainer = PanelContainer.new()
		shell.name = "ActivityShell"
		shell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		shell.add_theme_stylebox_override("panel", _panel_box(20.0, 16.0, 22.0))
		content.add_child(shell)
		var column_inner: VBoxContainer = VBoxContainer.new()
		column_inner.add_theme_constant_override("separation", int(UiKit.px(PAGE_GAP)))
		shell.add_child(column_inner)
		_container = column_inner
		_render_activity()

func _match_page_height(scroll: ScrollContainer, content: Control) -> void:
	if not is_instance_valid(scroll) or not is_instance_valid(content):
		return
	content.custom_minimum_size.y = maxf(0.0, scroll.size.y - 2.0)

## Immediate clear. queue_free() alone leaves the old tree in place until the end of the
## frame, which is how the previous screen and its replacement could be measured and drawn
## on top of each other.
func _clear() -> void:
	for child in get_children():
		# The daily presentation is built once and spared across rebuilds, exactly
		# like the LEARN hosts spare theirs; everything else is rebuilt per render.
		if child.name == "HomePresentation":
			continue
		remove_child(child)
		child.queue_free()

func _render_activity() -> void:
	if ACTIVITY_VIEWS.has(_view):
		_container.add_child(_activity_back_bar())
	match _view:
		"daily":
			_render_daily()
		"step1":
			_render_step1()
		"step2":
			_render_step2()
		"step3":
			_render_step3()
		"step4":
			_render_step4()
		"progress":
			_render_progress()


## One Back control for every activity view, in the same place: the top of the shell, above
## the activity heading. Regular activities return to the Word Corner hub; Daily Word Warm-Up
## is launched from the Player Hub, so its Back returns there. Results are rendered inside
## the same view, so they inherit this control instead of growing a second one lower down.
func _activity_back_bar() -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "ActivityBackBar"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var back: Button = _action_button("BACK", false, 220.0, 16)
	back.name = "BackToHub"
	if _view == "daily":
		back.tooltip_text = "Back to the Player Hub"
		back.pressed.connect(_back_from_daily)
	else:
		back.tooltip_text = "Back to the Word Corner hub"
		back.pressed.connect(_open_hub)
	row.add_child(back)
	# Pushes the control to the leading edge so it cannot drift over the centred heading.
	var spacer: Control = Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	return row

# ---------- HUB ----------
## The activity screen: the header, then exactly four activity cards in a 2x2 grid.
##
## Daily Word Warm-Up and My Progress no longer appear here. Both stay fully intact: each
## opens from its own Main Menu entry, and neither has a second implementation. The target
## words and the lesson introduction that used to sit above this grid are taught inside
## Meet Your Words (step1), which is where they belong.
func _render_hub() -> void:
	_container.add_child(_hub_header())
	var grid: GridContainer = _activity_grid()
	grid.name = "ActivityGrid"
	_container.add_child(grid)

## Compact header: back navigation, title, star readout.
##
## Everything sits inside one white panel and the three slots are laid out by an HBox, so
## the title can never drift under the nav control or the star chip at any aspect ratio.
func _hub_header() -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "HubHeader"
	panel.add_theme_stylebox_override("panel", _panel_box(18.0, 12.0, 20.0))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UiKit.px(14.0)))
	panel.add_child(row)

	var home_btn: Button = _nav_button("VILLAGE", ArtLibrary.UI_ICON_HOME, Vector2(150, 46))
	home_btn.name = "HeaderHomeButton"
	home_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	home_btn.tooltip_text = "Back to the village"
	home_btn.pressed.connect(_back_to_village)
	row.add_child(home_btn)

	# One line, centred in the panel: with the old subtitle removed there is nothing to stack
	# underneath, so the title itself is the middle slot and the header rebalances around it.
	var title: Label = _hub_title("WORD CORNER", 30)
	title.name = "HubTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(title)

	row.add_child(_star_readout())
	return panel

## Small gold star and the player's real saved star count, read through GameState.
func _star_readout() -> PanelContainer:
	var chip: PanelContainer = PanelContainer.new()
	var box: StyleBoxFlat = _flat_box(COLOR_STAR_SOFT, int(UiKit.px(16.0)))
	box.content_margin_left = UiKit.px(12.0)
	box.content_margin_right = UiKit.px(14.0)
	box.content_margin_top = UiKit.px(4.0)
	box.content_margin_bottom = UiKit.px(4.0)
	chip.add_theme_stylebox_override("panel", box)
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UiKit.px(6.0)))
	chip.add_child(row)
	row.add_child(ArtLibrary.sprite(ArtLibrary.UI_STAR, Vector2(UiKit.px(24.0), UiKit.px(24.0))))
	var count: Label = _hub_title(str(GameState.stars), 20)
	count.name = "StarCount"
	row.add_child(count)
	return chip

## The four activity cards, in a balanced two-column grid.
##
## Daily Word Warm-Up and My Progress used to be cards here. They are not activities of
## this lesson, so they now open from their designated Main Menu entries; their questions,
## scoring, feedback and saved data are untouched. The five target words and the lesson
## introduction that used to sit above this grid belong to Meet Your Words, which teaches
## them.
##
## Two equal columns at every landscape size and equal row heights: every card is built
## from the same structure and shares one minimum height. On a short screen the page
## scrolls -- the designed fallback -- instead of squeezing the cards below a readable
## size.
func _activity_grid() -> GridContainer:
	var grid: GridContainer = GridContainer.new()
	grid.name = "ActivityGrid"
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", int(UiKit.px(16.0)))
	grid.add_theme_constant_override("v_separation", int(UiKit.px(16.0)))

	var icon_map: Dictionary = {
		"step1": ArtLibrary.UI_ICON_CREDITS,
		"step2": ArtLibrary.UI_ACTIVITY_SOUND,
		"step3": ArtLibrary.UI_ACTIVITY_SENTENCE,
		"step4": ArtLibrary.UI_ICON_HOME,
	}
	var items: Array = [
		{"title": "Meet Your Words", "desc": "Learn five high-frequency words.", "btn": "LEARN", "view": "step1"},
		{"title": "Listen and Tap", "desc": "Listen and find the matching word.", "btn": "EXPLORE", "view": "step2"},
		{"title": "Sentence Practice", "desc": "Find the target word in a sentence.", "btn": "SIMULATE", "view": "step3"},
		{"title": "Home Word Hunt", "desc": "Find the correct word and earn points.", "btn": "PLAY", "view": "step4"},
	]
	for item: Dictionary in items:
		grid.add_child(_activity_card(item, icon_map))
	return grid


## One activity card.
##
## A centred column -- icon, name, action -- so all four cards read
## the same way and their icons line up down both columns. A PanelContainer sizes itself to
## its content, so no title can be clipped, and the shared minimum height keeps the two rows
## equal. The tap target is a transparent Button laid over the finished card: the WHOLE card
## opens the activity, which keeps the target far above the 88x88 floor even though the
## painted action pill inside is a quiet 42px tall.
func _activity_card(item: Dictionary, icon_map: Dictionary) -> PanelContainer:
	var card: PanelContainer = PanelContainer.new()
	card.name = "Card_" + str(item["view"])
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(0.0, UiKit.px(208.0))
	# No content margins on the card's own stylebox: the padding lives in the inner
	# MarginContainer, so the tap target covers the card edge to edge.
	card.add_theme_stylebox_override("panel", _card_box())

	var body: MarginContainer = MarginContainer.new()
	body.add_theme_constant_override("margin_left", int(UiKit.px(20.0)))
	body.add_theme_constant_override("margin_right", int(UiKit.px(20.0)))
	body.add_theme_constant_override("margin_top", int(UiKit.px(12.0)))
	body.add_theme_constant_override("margin_bottom", int(UiKit.px(12.0)))
	card.add_child(body)

	var column: VBoxContainer = VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", int(UiKit.px(6.0)))
	body.add_child(column)

	var icon_tex: Texture2D = icon_map.get(str(item["view"]), ArtLibrary.UI_STAR) as Texture2D
	var icon: TextureRect = ArtLibrary.sprite(icon_tex, Vector2(UiKit.px(60.0), UiKit.px(60.0)))
	icon.name = "Icon"
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(icon)

	var title: Label = _hub_title(str(item["title"]), 23)
	title.name = "CardTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)

	# The four descriptive subtitles are intentionally gone. Titles, icons, positions and
	# action buttons stay exactly where they were; only the sentence under each title was
	# removed, as specified for this hub.
	column.add_child(UiKit.spacer(6.0))
	column.add_child(_action_pill(str(item["btn"])))

	# Content must never eat the tap: the button sits on top of it.
	_ignore_mouse(body)

	var hit: Button = Button.new()
	hit.name = "Open" + str(item["view"]).capitalize()
	hit.text = ""
	hit.focus_mode = Control.FOCUS_NONE
	hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	# The visible caption belongs to the card, not to the hit target (whose text is empty),
	# so the tooltip is what names the action on a desktop hover.
	hit.tooltip_text = "%s - %s" % [str(item["title"]), str(item["desc"])]
	hit.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	hit.add_theme_stylebox_override("hover", _hit_box(0.06))
	hit.add_theme_stylebox_override("pressed", _hit_box(0.13))
	hit.add_theme_stylebox_override("hover_pressed", _hit_box(0.13))
	hit.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	# LEARN is the one card whose destination is the standalone Word Corner activity.
	# The other three keep their established in-screen views untouched.
	var view: String = str(item["view"])
	if view == "step1":
		hit.pressed.connect(_open_word_corner)
	elif view == "step2":
		hit.pressed.connect(_open_word_corner_explore)
	elif view == "step3":
		hit.pressed.connect(_open_word_corner_simulate)
	elif view == "step4":
		hit.pressed.connect(_open_word_corner_play)
	else:
		hit.pressed.connect(_make_opener(view))
	card.add_child(hit)
	return card


## The painted action label. Presentation only: the card above it is the real target.
func _action_pill(text: String) -> PanelContainer:
	var pill: PanelContainer = PanelContainer.new()
	pill.name = "ActionPill"
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pill.custom_minimum_size = Vector2(UiKit.px(150.0), UiKit.px(42.0))
	var box: StyleBoxFlat = _flat_box(COLOR_ACTION, int(UiKit.px(20.0)))
	box.content_margin_left = UiKit.px(14.0)
	box.content_margin_right = UiKit.px(14.0)
	box.content_margin_top = UiKit.px(4.0)
	box.content_margin_bottom = UiKit.px(4.0)
	pill.add_theme_stylebox_override("panel", box)
	var label: Label = _hub_title(text, 16)
	label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	pill.add_child(label)
	return pill

## Pinned bottom bar. Outside the scroll view, so BACK TO VILLAGE is reachable at every
## resolution even when the activity grid scrolls.
func _hub_footer() -> HBoxContainer:
	var bar: HBoxContainer = HBoxContainer.new()
	bar.name = "HubFooter"
	bar.add_theme_constant_override("separation", int(UiKit.px(12.0)))

	var back: Button = _nav_button("BACK TO VILLAGE", null, Vector2(248, 52))
	back.name = "BackToVillageButton"
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(_back_to_village)
	bar.add_child(back)

	var hint: Label = _hub_text("Pick any activity to begin!", 15, COLOR_NAVY)
	hint.name = "FooterHint"
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bar.add_child(hint)
	bar.add_child(_audio_controls())
	return bar


## Grade-3-sized audio switches: two plain ON/OFF pills, green when on and cream when off,
## with the state spelled out in the caption so colour is never carrying it alone. The
## voice switch stops narration the moment it is switched off.
func _audio_controls() -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "AudioControls"
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_theme_constant_override("separation", int(UiKit.px(8.0)))

	var caption: Label = _hub_text("AUDIO", 14, COLOR_NAVY_SOFT)
	caption.name = "AudioCaption"
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(caption)

	var voice_btn: Button = _audio_toggle("VOICE", AudioManager.is_voice_enabled(), "voice")
	voice_btn.name = "VoiceToggle"
	row.add_child(voice_btn)

	var sfx_btn: Button = _audio_toggle("SOUND", AudioManager.is_sfx_enabled(), "sfx")
	sfx_btn.name = "SoundToggle"
	row.add_child(sfx_btn)
	return row


## Physical-pixel touch floor (Home-only): 88 design px is NOT 88 physical px on a
## small window under expand stretch, so convert via UiKit's helper.
func _touch_floor() -> float:
	var logical_height: float = get_viewport().get_visible_rect().size.y
	var converted: float
	if UiKit.forced_viewport_size.length_squared() > 1.0:
		converted = 88.0 * (logical_height / 720.0)
	else:
		var physical_height: float = float(DisplayServer.window_get_size().y)
		var raw: float = 88.0 * 720.0 / maxf(physical_height, 1.0)
		converted = clampf(raw, 88.0, 144.0) * (logical_height / 720.0)
		if physical_height > 0.0 and physical_height <= 540.0:
			converted = minf(converted, 140.0)
	return maxf(UiKit.px(88.0), converted)


## A single ON/OFF switch. Its state lives on the node as metadata rather than in a
## captured local: GDScript captures primitives by value, so a lambda holding `on` would
## repaint with the previous state every time it was pressed.
func _audio_toggle(label: String, start_on: bool, kind: String) -> Button:
	var node: Button = Button.new()
	node.focus_mode = Control.FOCUS_NONE
	node.clip_text = false
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.custom_minimum_size = Vector2(UiKit.px(150.0), maxf(UiKit.px(88.0), _touch_floor()))
	node.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	node.add_theme_font_override("font", UiKit.font_display_face())
	node.add_theme_font_size_override("font_size", UiKit.sfont(14))
	node.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	node.set_meta("audio_on", start_on)
	node.set_meta("audio_label", label)
	node.set_meta("audio_kind", kind)
	node.pressed.connect(_on_audio_toggle_pressed.bind(node))
	_paint_audio_toggle(node)
	PressFeedback.attach(node)
	return node


func _on_audio_toggle_pressed(node: Button) -> void:
	# Click first, so switching SOUND off still hears its own acknowledgement.
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	var enabled: bool = not bool(node.get_meta("audio_on"))
	node.set_meta("audio_on", enabled)
	if str(node.get_meta("audio_kind")) == "voice":
		AudioManager.set_voice_enabled(enabled)
	else:
		AudioManager.set_sfx_enabled(enabled)
	_paint_audio_toggle(node)


func _paint_audio_toggle(node: Button) -> void:
	var enabled: bool = bool(node.get_meta("audio_on"))
	node.text = "%s: %s" % [str(node.get_meta("audio_label")), "ON" if enabled else "OFF"]
	_apply_nav_styles(node, enabled)

func _back_to_village() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	Session1Audio.stop_voice()
	# The overlay's return-host path deliberately leaves the session id to the screen that is
	# leaving, because LevelComplete keeps it for PLAY AGAIN. A learner walking back to the
	# village has abandoned the session, so clear it here exactly as WordTrailSession and
	# ActivitySession do. Otherwise future screens inherit a stale "home" session.
	GameState.active_session_id = ""
	SceneRouter.goto_scene(MAP_SCENE)

func _make_opener(view: String) -> Callable:
	return func() -> void:
		_open_view(view)


## The LEARN card opens the production Word Corner lesson. SceneRouter is the project's
## single validated transition entry point, and HomeWordCorner itself is the hub the HOME
## button in that lesson returns to. The legacy in-screen step1 view stays available to
## the existing DISCUSSION route and tests; nothing about it is deleted or rewritten.
func _open_word_corner() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	Session1Audio.stop_voice()
	if not SceneRouter.goto_scene_faded(WORD_CORNER_SCENE):
		push_warning("[HomeWordCorner] Word Corner scene could not be opened: %s" % WORD_CORNER_SCENE)


## The EXPLORE card opens the production listening-and-tapping activity. The legacy
## in-screen step2 view is left intact for the existing audio tests and direct callers.
func _open_word_corner_explore() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	Session1Audio.stop_voice()
	if not SceneRouter.goto_scene_faded(EXPLORE_SCENE):
		push_warning("[HomeWordCorner] Explore scene could not be opened: %s" % EXPLORE_SCENE)


## The SIMULATE card opens the production sentence-listening activity. The legacy
## in-screen step3 view stays intact for direct callers and existing audio tests.
func _open_word_corner_simulate() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	Session1Audio.stop_voice()
	if not SceneRouter.goto_scene_faded(SIMULATE_SCENE):
		push_warning("[HomeWordCorner] Simulate scene could not be opened: %s" % SIMULATE_SCENE)


## The PLAY card opens the production two-part Home Word Hunt. The legacy in-screen step4
## view stays available to direct callers and existing tests, exactly like step1-3.
func _open_word_corner_play() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	Session1Audio.stop_voice()
	if not SceneRouter.goto_scene_faded(PLAY_SCENE):
		push_warning("[HomeWordCorner] Play scene could not be opened: %s" % PLAY_SCENE)


## Opens an activity from the hub (and from Step 1's CONTINUE, which really does start
## Step 2). Counters reset, the completion-jingle guard is dropped so a second playthrough
## can play it again, and anything already saved is restored rather than wiped.
func _open_view(view: String) -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	Session1Audio.stop_voice()
	_completion_jingles.erase(view)
	_reset_view_state(view)
	_view = view
	_render()


## Resets the counters a view owns. Shared by an in-screen tap (_open_view) and by an entry
## requested from another screen (_apply_entry_view), so both begin from the same clean
## state rather than one inheriting a previous run.
func _reset_view_state(view: String) -> void:
	if view == "daily":
		_daily_index = 0
		_daily_correct = 0
		_daily_missed.clear()
		_daily_answered = false
		_daily_tried = false
		_daily_recorded = false
		_daily_started = false
		_daily_final_correct = 0
		_daily_first_attempt = []
		_daily_first_attempt.resize(DAILY.size())
		_daily_first_attempt.fill(false)
		_daily_attempts = []
		_daily_attempts.resize(DAILY.size())
		_daily_attempts.fill(0)
	elif view == "step1":
		_step1_explored = _saved_step1_explored()
		_step1_word = ""
	elif view == "step2":
		_step2_index = 0
		_step2_correct = 0
		_step2_missed.clear()
		_step2_answered = false
		_step2_tried = false
		_step2_recorded = false
	elif view == "step3":
		_step3_index = 0
		_step3_correct = 0
		_step3_missed.clear()
		_step3_answered = false
		_step3_tried = false
		_step3_recorded = false
		# A fresh run of Step 3 narrates its first sentence again.
		_step3_narrated_index = -1
	elif view == "step4":
		_step4_index = 0
		_step4_correct = 0
		_step4_missed.clear()
		_step4_answered = false
		_step4_tried = false
		_step4_intro_part2 = false
		_step4_recorded = false


## Step 1's explored words, read back from GameState. The key and its shape
## (`{explored: [], completed: bool}`) are exactly what the old completion button wrote,
## so this is a read of an existing field, not a new save schema.
func _saved_step1_explored() -> Array:
	var out: Array = []
	var saved: Dictionary = GameState.home_word_corner
	if not saved.has("step1"):
		return out
	var stored: Variant = (saved["step1"] as Dictionary).get("explored", [])
	if typeof(stored) != TYPE_ARRAY:
		return out
	for word: Variant in (stored as Array):
		var text: String = str(word)
		if TARGET_WORDS.has(text) and not out.has(text):
			out.append(text)
	return out


## Writes Step 1's exploration. `completed` only flips to true when all five words have
## been explored, so leaving early can never record the step as finished.
func _save_step1_progress() -> void:
	var completed: bool = _step1_explored.size() >= TARGET_WORDS.size()
	var d: Dictionary = GameState.home_word_corner.duplicate(true)
	d["step1"] = {"explored": _step1_explored.duplicate(), "completed": completed}
	GameState.home_word_corner = d
	GameState.save_progress()

# ---------- style helpers ----------
func _flat_box(fill: Color, radius: int) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(radius)
	box.anti_aliasing = true
	return box

## White learning panel: hairline edge plus a soft, low drop shadow. No thick frame, no
## painted line inside the padding.
func _panel_box(pad_h: float, pad_v: float, radius: float) -> StyleBoxFlat:
	var box: StyleBoxFlat = _flat_box(COLOR_PANEL, int(UiKit.px(radius)))
	box.set_border_width_all(1)
	box.border_color = COLOR_PANEL_EDGE
	box.content_margin_left = UiKit.px(pad_h)
	box.content_margin_right = UiKit.px(pad_h)
	box.content_margin_top = UiKit.px(pad_v)
	box.content_margin_bottom = UiKit.px(pad_v)
	box.shadow_color = Color(COLOR_SCRIM_EDGE.r, COLOR_SCRIM_EDGE.g, COLOR_SCRIM_EDGE.b, 0.10)
	box.shadow_offset = Vector2(0.0, UiKit.px(3.0))
	box.shadow_size = int(UiKit.px(6.0))
	return box

## Activity card face. Content margins stay at 0 on purpose (see _activity_card).
func _card_box() -> StyleBoxFlat:
	var box: StyleBoxFlat = _flat_box(COLOR_CARD, int(UiKit.px(20.0)))
	box.set_border_width_all(1)
	box.border_color = COLOR_CARD_EDGE
	box.shadow_color = Color(COLOR_SCRIM_EDGE.r, COLOR_SCRIM_EDGE.g, COLOR_SCRIM_EDGE.b, 0.11)
	box.shadow_offset = Vector2(0.0, UiKit.px(3.0))
	box.shadow_size = int(UiKit.px(5.0))
	return box

## Hover / pressed wash for the card's hit target. Translucent, so the card's own content
## still reads through it; the outline is the only new mark.
func _hit_box(alpha: float) -> StyleBoxFlat:
	var box: StyleBoxFlat = _flat_box(Color(COLOR_LEAF.r, COLOR_LEAF.g, COLOR_LEAF.b, alpha), int(UiKit.px(20.0)))
	box.set_border_width_all(maxi(1, int(UiKit.px(2.0))))
	box.border_color = COLOR_LEAF_DEEP
	return box

## Slim, rounded scrollbar in the page's own colours. A scroll view is a legitimate layout
## for short screens, but a raw engine scrollbar reads as a browser artefact, which is one
## of the reported defects. The bar is only ever visible when the content truly overflows.
##
## The width comes from the styleboxes' own content margins, not from
## `custom_minimum_size`. A StyleBoxFlat with zero margins has a ZERO minimum width, and
## the bar then reports visible with a size of 0x594 -- allocated, scrolling, and
## completely undrawn. Content margins are the only value the bar measures its width from.
func _scroll_style(scroll: ScrollContainer) -> void:
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	var pad: float = UiKit.px(5.0)

	var trough: StyleBoxFlat = _flat_box(Color(COLOR_SCRIM_EDGE.r, COLOR_SCRIM_EDGE.g, COLOR_SCRIM_EDGE.b, 0.10), int(UiKit.px(6.0)))
	trough.content_margin_left = pad
	trough.content_margin_right = pad
	bar.add_theme_stylebox_override("scroll", trough)
	bar.add_theme_stylebox_override("scroll_focus", StyleBoxEmpty.new())

	var thumb: StyleBoxFlat = _flat_box(Color(0.196, 0.42, 0.60, 0.65), int(UiKit.px(6.0)))
	thumb.content_margin_left = pad
	thumb.content_margin_right = pad
	bar.add_theme_stylebox_override("grabber", thumb)
	var hot: StyleBoxFlat = _flat_box(Color(0.196, 0.42, 0.60, 0.90), int(UiKit.px(6.0)))
	hot.content_margin_left = pad
	hot.content_margin_right = pad
	bar.add_theme_stylebox_override("grabber_highlight", hot)
	bar.add_theme_stylebox_override("grabber_pressed", hot)

## Navigation control in the hub's own language: a soft cream pill with a 2px warm edge,
## navy lettering and the shared press feedback.
##
## The project's carved cream button art carries an 8px dark contour and a painted inner
## highlight, which is exactly the "thick wooden frame" the redesign had to remove from this
## screen. These two controls are built from the same flat boxes as the cards instead, so the
## page has one button language; the minimum height still comes from the 88px touch floor.
func _nav_button(
	text: String,
	icon: Texture2D,
	min_size: Vector2,
	primary: bool = false,
	font_size: int = 16,
) -> Button:
	var node: Button = Button.new()
	node.text = text
	node.focus_mode = Control.FOCUS_NONE
	node.clip_text = false
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.custom_minimum_size = Vector2(
		maxf(UiKit.px(min_size.x), UiKit.px(UiKit.MIN_TOUCH.x)),
		maxf(UiKit.px(min_size.y), UiKit.px(UiKit.MIN_TOUCH.y)))
	node.add_theme_font_override("font", UiKit.font_display_face())
	node.add_theme_font_size_override("font_size", UiKit.sfont(font_size))
	if icon != null:
		node.icon = icon
		node.add_theme_constant_override("icon_max_width", int(UiKit.px(24.0)))
		node.add_theme_constant_override("h_separation", int(UiKit.px(8.0)))
	_apply_nav_styles(node, primary)
	PressFeedback.attach(node)
	return node


## Skin for a nav/action pill. Extracted so a toggle button (VOICE ON/OFF, SOUND ON/OFF)
## can repaint itself in place when its state flips, instead of being rebuilt.
func _apply_nav_styles(node: Button, primary: bool) -> void:
	var ink: Color = Color.WHITE if primary else COLOR_NAVY
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		node.add_theme_color_override(state, ink)

	var radius: int = int(UiKit.px(22.0))
	var rest: StyleBoxFlat
	if primary:
		# Leaf-green primary action. The fill is deep enough that white lettering clears
		# 4.5:1 contrast rather than sitting on a bright decorative green.
		rest = _flat_box(COLOR_ACTION, radius)
		rest.set_border_width_all(2)
		rest.border_color = COLOR_LEAF_DEEP
	else:
		rest = _flat_box(COLOR_CHIP, radius)
		rest.set_border_width_all(2)
		rest.border_color = COLOR_CHIP_EDGE
	rest.content_margin_left = UiKit.px(18.0)
	rest.content_margin_right = UiKit.px(18.0)
	rest.content_margin_top = UiKit.px(6.0)
	rest.content_margin_bottom = UiKit.px(6.0)
	node.add_theme_stylebox_override("normal", rest)

	var hover: StyleBoxFlat = rest.duplicate() as StyleBoxFlat
	if primary:
		hover.bg_color = Color(0.22, 0.60, 0.32)
		hover.border_color = COLOR_LEAF_DEEP
	else:
		hover.bg_color = Color(1.0, 0.99, 0.96)
		hover.border_color = COLOR_LEAF
	node.add_theme_stylebox_override("hover", hover)

	var pressed: StyleBoxFlat = rest.duplicate() as StyleBoxFlat
	if primary:
		pressed.bg_color = Color(0.12, 0.40, 0.19)
		pressed.border_color = COLOR_LEAF_DEEP
	else:
		pressed.bg_color = Color(0.96, 0.91, 0.81)
		pressed.border_color = COLOR_LEAF_DEEP
	node.add_theme_stylebox_override("pressed", pressed)
	node.add_theme_stylebox_override("hover_pressed", pressed.duplicate())
	node.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


## Deep navy display face for hub headings. UIKit.display_label() drops the carved outline
## automatically for dark ink, which is what keeps the letterforms clean on white panels.
func _hub_title(text: String, size: int) -> Label:
	var label: Label = UiKit.display_label(text, size, COLOR_NAVY)
	label.add_theme_constant_override("outline_size", 0)
	return label

## Body copy in the requested ink colour, at the readable medium weight.
func _hub_text(text: String, size: int, colour: Color, do_wrap: bool = false) -> Label:
	var label: Label = UiKit.body_medium_label(text, size, true, do_wrap)
	label.add_theme_color_override("font_color", colour)
	label.add_theme_constant_override("outline_size", 0)
	return label

func _ignore_mouse(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child: Node in node.get_children():
		_ignore_mouse(child)

# ---------- calm page backdrop ----------
## The calm page is now a shared component (scripts/ui/components/calm_page_backdrop.gd)
## so the screens that replaced their carved-wood surfaces render the same sky rather than
## each drawing a private copy. This helper only sizes it to the page.
func _calm_page_backdrop() -> Control:
	return UIKit.calm_backdrop()

# ---------- shared activity helpers ----------
## Scented-down action pill: sized to its caption and centred, never stretched across the
## page. The old activities placed bare Buttons inside a VBox, and a VBox makes every child
## full-width, which is how NEXT and BACK ended up 1232px wide.
func _action_button(text: String, primary: bool, min_width: float, font_size: int = 18) -> Button:
	var node: Button = _nav_button(text, null, Vector2(min_width, 56.0), primary, font_size)
	node.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return node


## Flat white answer card. Sized at the 88px touch floor (the old card was 83px) and
## styled so _mark_answer_card() can repaint it as correct, wrong or spent without losing
## the state it is showing.
func _answer_card(text: String, font_size: int) -> Button:
	var node: Button = Button.new()
	node.text = text
	node.focus_mode = Control.FOCUS_NONE
	node.clip_text = false
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.custom_minimum_size = Vector2(UiKit.px(140.0), UiKit.px(88.0))
	node.add_theme_font_override("font", UiKit.font_display_face())
	node.add_theme_font_size_override("font_size", UiKit.sfont(font_size))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		node.add_theme_color_override(state, COLOR_NAVY)
	node.add_theme_color_override("font_disabled_color", COLOR_NAVY)

	var rest: StyleBoxFlat = _flat_box(COLOR_CARD, int(UiKit.px(16.0)))
	rest.set_border_width_all(1)
	rest.border_color = COLOR_CARD_EDGE
	rest.shadow_color = Color(COLOR_SCRIM_EDGE.r, COLOR_SCRIM_EDGE.g, COLOR_SCRIM_EDGE.b, 0.11)
	rest.shadow_offset = Vector2(0.0, UiKit.px(3.0))
	rest.shadow_size = int(UiKit.px(5.0))
	for state: String in ["normal", "disabled"]:
		node.add_theme_stylebox_override(state, rest.duplicate())
	var hover: StyleBoxFlat = _flat_box(Color(0.96, 0.98, 1.0), int(UiKit.px(16.0)))
	hover.set_border_width_all(2)
	hover.border_color = COLOR_LEAF
	node.add_theme_stylebox_override("hover", hover)
	var pressed: StyleBoxFlat = _flat_box(Color(0.88, 0.94, 1.0), int(UiKit.px(16.0)))
	pressed.set_border_width_all(2)
	pressed.border_color = COLOR_LEAF_DEEP
	node.add_theme_stylebox_override("pressed", pressed)
	node.add_theme_stylebox_override("hover_pressed", pressed.duplicate())
	node.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	PressFeedback.attach(node, -1, false)
	return node


## Repaints an answer card once the result is known. Every visual state is overridden
## (including "disabled", which Godot repaints on its own) so the highlight cannot be
## wiped out by disabling the card. Color is never the only signal: the feedback line
## beside it names the word in words.
func _mark_answer_card(btn: Button, state: String) -> void:
	var fill: Color = Color(0.94, 0.95, 0.97)
	var border: Color = COLOR_CARD_EDGE
	var ink: Color = COLOR_NAVY_SOFT
	var width: int = 1
	if state == "correct":
		fill = Color(0.85, 0.96, 0.87)
		border = COLOR_LEAF_DEEP
		ink = COLOR_NAVY
		width = 3
	elif state == "wrong":
		fill = Color(1.0, 0.87, 0.87)
		border = Color(0.72, 0.25, 0.25)
		ink = Color(0.45, 0.12, 0.12)
		width = 3
	elif state == "seen":
		# Explored but not currently selected: warm gold, unmistakably different from the
		# green "chosen now" state so the selected word is never ambiguous.
		fill = COLOR_STAR_SOFT
		border = COLOR_CHIP_EDGE
		ink = COLOR_NAVY
		width = 2
	var box: StyleBoxFlat = _flat_box(fill, int(UiKit.px(16.0)))
	box.set_border_width_all(maxi(width, int(UiKit.px(1.0))))
	box.border_color = border
	box.shadow_color = Color(COLOR_SCRIM_EDGE.r, COLOR_SCRIM_EDGE.g, COLOR_SCRIM_EDGE.b, 0.11)
	box.shadow_offset = Vector2(0.0, UiKit.px(3.0))
	box.shadow_size = int(UiKit.px(5.0))
	for state_name: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		btn.add_theme_stylebox_override(state_name, box.duplicate())
	for color_state: String in [
		"font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"
	]:
		btn.add_theme_color_override(color_state, ink)


## Marks the answer row after a submission. Correct: correct card green, whole row
## spent/disabled. Wrong (approved fairness fix): ONLY the chosen card is painted
## wrong and disabled -- the correct answer is never revealed while the item is
## live, and the remaining cards stay tappable for a genuine retry.
func _resolve_answer_row(chosen: Button, answer: String, correct: bool) -> void:
	for button: Button in _answer_buttons():
		if correct:
			_mark_answer_card(button, "dim")
			if button.text.strip_edges().to_lower().replace(".", "") == answer.strip_edges().to_lower().replace(".", ""):
				_mark_answer_card(button, "correct")
			button.disabled = true
			button.mouse_filter = Control.MOUSE_FILTER_IGNORE
		elif button == chosen:
			_mark_answer_card(button, "wrong")
			button.disabled = true
			button.mouse_filter = Control.MOUSE_FILTER_IGNORE


## Answer buttons currently on screen: every button whose caption is content rather than
## navigation or a listening control.
func _answer_buttons() -> Array[Button]:
	var out: Array[Button] = []
	for button: Button in _all_buttons(self):
		if button.text.is_empty():
			continue
		if NON_ANSWER_CAPTIONS.has(button.text):
			continue
		var narration: bool = false
		for prefix: String in NARRATION_PREFIXES:
			if button.text.begins_with(prefix):
				narration = true
		if narration:
			continue
		out.append(button)
	return out


func _all_buttons(node: Node) -> Array[Button]:
	var out: Array[Button] = []
	for child: Node in node.get_children():
		if child is Button:
			out.append(child as Button)
		out.append_array(_all_buttons(child))
	return out


## Headline for an activity: title, then the instruction, centred and left-aligned copy
## that wraps rather than running off the panel.
func _activity_heading(title: String, instruction: String) -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(UiKit.px(4)))
	var heading: Label = UiKit.display_label(title, 28, COLOR_NAVY)
	heading.name = "ActivityTitle"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	var line: Label = _hub_text(instruction, 18, COLOR_NAVY, true)
	line.name = "Instruction"
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(line)
	return column


## "Item 3 of 10" (or an explicit caption) plus a slim progress bar, so progress is a shape
## and not only a number.
func _progress_line(current: int, total: int, caption: String = "") -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(UiKit.px(6)))
	var text: String = caption if not caption.is_empty() else "Item %d of %d" % [current, total]
	var counter: Label = _hub_text(text, 16, COLOR_NAVY_SOFT)
	counter.name = "ProgressText"
	counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(counter)

	var track: PanelContainer = PanelContainer.new()
	track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track.custom_minimum_size = Vector2(0.0, UiKit.px(14.0))
	var track_box: StyleBoxFlat = _flat_box(Color(COLOR_SCRIM_EDGE.r, COLOR_SCRIM_EDGE.g, COLOR_SCRIM_EDGE.b, 0.14), int(UiKit.px(7.0)))
	track.add_theme_stylebox_override("panel", track_box)
	column.add_child(track)

	var fraction: float = clampf(float(current) / float(maxi(total, 1)), 0.0, 1.0)
	var inner: MarginContainer = MarginContainer.new()
	inner.add_theme_constant_override("margin_left", int(UiKit.px(3.0)))
	inner.add_theme_constant_override("margin_right", int(UiKit.px(3.0)))
	inner.add_theme_constant_override("margin_top", int(UiKit.px(3.0)))
	inner.add_theme_constant_override("margin_bottom", int(UiKit.px(3.0)))
	track.add_child(inner)
	var bar: ProgressBar = ProgressBar.new()
	bar.max_value = 1.0
	bar.value = fraction
	bar.show_percentage = false
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var bar_fill: StyleBoxFlat = _flat_box(COLOR_ACTION, int(UiKit.px(5.0)))
	bar.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	bar.add_theme_stylebox_override("fill", bar_fill)
	inner.add_child(bar)
	return column


## The listening control row, wrapped with a recovery path when voice is switched off.
## A muted child cannot answer a listening item at all, and the switches live on the hub,
## so the activity itself has to offer the way back instead of leaving them guessing.
func _listen_row(word: String, with_context: bool = true) -> VBoxContainer:
	var block: VBoxContainer = VBoxContainer.new()
	block.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	block.add_theme_constant_override("separation", int(UiKit.px(6)))
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(UiKit.px(14)))
	block.add_child(row)
	# Home context, not a translation of a function word: the spoken word is still the
	# only thing being asked, and the picture never names an answer. Daily opts out now
	# that the full-screen room itself is the context; other callers keep it.
	if with_context:
		var context: TextureRect = ArtLibrary.sprite(
			ArtLibrary.UI_ICON_HOME, Vector2(UiKit.px(44.0), UiKit.px(44.0)))
		context.name = "PartAContextPicture"
		context.tooltip_text = "Things at home"
		context.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(context)
	if not Session1Audio.has_word(word):
		return block
	var play: Button = _action_button("PLAY THE WORD", true, 260.0)
	play.name = "PlayWord"
	play.pressed.connect(func():
		Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
		Session1Audio.play_word(word)
	)
	row.add_child(play)
	var replay: Button = _action_button("REPLAY", false, 170.0)
	replay.name = "ReplayWord"
	replay.pressed.connect(func():
		Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
		Session1Audio.play_word(word)
	)
	row.add_child(replay)

	if not AudioManager.is_voice_enabled():
		var notice: Label = _hub_text(
			"Voice is off, so you cannot hear the word yet.", 16, COLOR_NAVY_SOFT, true)
		notice.name = "VoiceOffNotice"
		notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		notice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		block.add_child(notice)
		var restore: Button = _action_button("TURN VOICE ON", true, 220.0, 16)
		restore.name = "TurnVoiceOn"
		restore.pressed.connect(func():
			Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
			AudioManager.set_voice_enabled(true)
			_render()
		)
		var restore_row: HBoxContainer = HBoxContainer.new()
		restore_row.alignment = BoxContainer.ALIGNMENT_CENTER
		restore_row.add_theme_constant_override("separation", int(UiKit.px(14)))
		restore_row.add_child(restore)
		block.add_child(restore_row)
	return block


## Step 3 listening control: one clearly labelled button that always plays the FULL sentence.
## It is deliberately separate from `_listen_row`, which speaks a single word -- reusing that
## helper here would have played the target word and re-created the word-matching behaviour
## the sentence activity exists to avoid. When no recording exists the control is replaced by
## an honest note rather than a button that could never sound (AGENTS.md section 8).
func _sentence_listen_row(sentence: String) -> VBoxContainer:
	var block: VBoxContainer = VBoxContainer.new()
	block.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	block.add_theme_constant_override("separation", int(UiKit.px(6)))
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(UiKit.px(14)))
	block.add_child(row)
	if not Session1Audio.has_sentence(sentence):
		var missing: Label = _hub_text(
			"There is no recording for this sentence yet. Read it aloud with your teacher.",
			16, COLOR_NAVY_SOFT, true)
		missing.name = "NoSentenceAudio"
		missing.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		missing.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		block.add_child(missing)
		return block
	var hear: Button = _action_button("HEAR THE SENTENCE", true, 320.0)
	hear.name = "PlaySentence"
	hear.pressed.connect(func():
		Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
		Session1Audio.play_sentence(sentence)
	)
	row.add_child(hear)
	if not AudioManager.is_voice_enabled():
		var notice: Label = _hub_text(
			"Voice is off, so you cannot hear the sentence yet.", 16, COLOR_NAVY_SOFT, true)
		notice.name = "VoiceOffNotice"
		notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		notice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		block.add_child(notice)
		var restore: Button = _action_button("TURN VOICE ON", true, 220.0, 16)
		restore.name = "TurnVoiceOn"
		restore.pressed.connect(func():
			Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
			AudioManager.set_voice_enabled(true)
			_render()
		)
		var restore_row: HBoxContainer = HBoxContainer.new()
		restore_row.alignment = BoxContainer.ALIGNMENT_CENTER
		restore_row.add_theme_constant_override("separation", int(UiKit.px(14)))
		restore_row.add_child(restore)
		block.add_child(restore_row)
	return block


## Speaks the current Step 3 sentence once, the first time its item is shown. Re-rendering the
## same item (retry, voice toggle, window resize) must not restart it: `_step3_narrated_index`
## remembers which item has already been read. Nothing is recorded as narrated unless a real
## recording was actually handed to the AudioManager, so a missing file or muted voice can
## never masquerade as played audio.
func _maybe_narrate_step3(sentence: String) -> void:
	if _step3_narrated_index == _step3_index:
		return
	if not AudioManager.is_voice_enabled():
		return
	if not Session1Audio.has_sentence(sentence):
		return
	if Session1Audio.play_sentence(sentence):
		_step3_narrated_index = _step3_index


## A sentence split into word chips, with the target word given a gold chip so the learner
## can see which word the card is teaching. Punctuation stays on the sentence line.
func _sentence_row(sentence: String, target: String) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(UiKit.px(8)))
	for raw: String in sentence.split(" "):
		var word: String = raw.strip_edges()
		if word.is_empty():
			continue
		var hit: bool = word.to_lower().replace(".", "") == target.to_lower()
		var chip: PanelContainer = PanelContainer.new()
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		chip.custom_minimum_size = Vector2(UiKit.px(56.0), UiKit.px(56.0))
		var box: StyleBoxFlat = _flat_box(COLOR_STAR_SOFT if hit else Color(1.0, 1.0, 1.0, 0.0), int(UiKit.px(14.0)))
		if hit:
			box.set_border_width_all(2)
			box.border_color = COLOR_CHIP_EDGE
		chip.add_theme_stylebox_override("panel", box)
		var label: Label = _hub_title(word, 24)
		label.name = "SentenceWord_%s" % word.to_lower().replace(".", "")
		chip.add_child(label)
		row.add_child(chip)
	return row


## Flat result card: white panel with real padding, so no line of text can land on a
## painted frame contour the way the old parchment cards did.
func _result_panel(title: String, score_lines: Array) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "ResultPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _panel_box(24.0, 20.0, 22.0))
	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(UiKit.px(8)))
	panel.add_child(column)
	var heading: Label = UiKit.display_label(title, 26, COLOR_NAVY)
	heading.name = "ResultTitle"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	for line: Variant in score_lines:
		var text: String = str(line)
		var label: Label = _hub_text(text, 18, COLOR_NAVY, true)
		label.name = "ResultLine"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(label)
	return panel


## Plays the completion jingle exactly once per completed activity. _finish_*() re-runs on
## every re-render of a results screen, which is how a second copy of the sound used to
## start over the first.
func _play_completion(view: String) -> void:
	if _completion_jingles.has(view):
		return
	_completion_jingles[view] = true
	Session1Audio.play_sfx(Session1Audio.KEY_COMPLETE)


# ---------- shared answer helpers ----------
## Case- and punctuation-insensitive comparison, matching the rule the sentence items
## already used. This is presentation logic only; no answer key is rewritten.
func _same_word(choice: String, answer: String) -> bool:
	return _normalise_word(choice) == _normalise_word(answer)


## Paints the whole answer row, records an unresolved word, and plays the right sound
## exactly once for this answer.
func _resolve_answer(
	chosen: Button,
	answer: String,
	correct: bool,
	missed: Array,
	missed_key: String = "",
) -> void:
	_resolve_answer_row(chosen, answer, correct)
	if correct:
		Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
	else:
		var key: String = missed_key if not missed_key.is_empty() else answer
		if not missed.has(key):
			missed.append(key)
		Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)


## The word as the practice lists store it: lower case, no trailing punctuation.
func _normalise_word(word: String) -> String:
	return word.strip_edges().to_lower().replace(".", "").replace(",", "")


## The feedback sentence always names the word in words, so colour is never carrying the
## message on its own.
func _feedback_text(correct: bool, answer: String) -> String:
	if correct:
		return "Great job! You found '%s'." % answer
	return "Not quite. Listen again, then tap the word you hear."


## Builds (once) and shows the existing production HOME presentation behind the
## Daily view: no classroom shelf, no guide avatar, static background. The viewport
## is parked after its first frames; a resize re-renders it once via the component's
## own _sync_camera (static_background), so no continuous rendering happens.
func _ensure_daily_presentation() -> void:
	if _daily_presentation != null and is_instance_valid(_daily_presentation):
		_daily_presentation.visible = true
		return
	var presentation: HomeWordCornerPresentation = HomeWordCornerPresentation.new()
	presentation.name = "HomePresentation"
	presentation.classroom_dressing = false
	presentation.guide_enabled = false
	presentation.static_background = true
	add_child(presentation)
	move_child(presentation, 0)
	_daily_presentation = presentation
	presentation.build()
	_park_daily_presentation()


func _park_daily_presentation() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(_daily_presentation) \
			and _daily_presentation.backdrop_viewport != null \
			and _daily_presentation.static_background:
		_daily_presentation.backdrop_viewport.render_target_update_mode = \
			SubViewport.UPDATE_DISABLED


## Small translucent backing for daily text that must stay readable over the room.
## Only the text blocks use it; questions and choices keep their opaque cards.
func _daily_translucent_panel() -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = _flat_box(
		Color(1.0, 0.98, 0.94, 0.84), int(UiKit.px(16.0)))
	style.set_border_width_all(1)
	style.border_color = COLOR_PANEL_EDGE
	style.content_margin_left = UiKit.px(14.0)
	style.content_margin_right = UiKit.px(14.0)
	style.content_margin_top = UiKit.px(8.0)
	style.content_margin_bottom = UiKit.px(8.0)
	panel.add_theme_stylebox_override("panel", style)
	return panel


## Cream halo behind dark daily text so it stays readable over the 3D room.
func _daily_outline(label: Label) -> void:
	label.add_theme_constant_override("outline_size", int(UiKit.px(6.0)))
	label.add_theme_color_override("font_outline_color", Color(1.0, 0.98, 0.92, 0.92))


## Daily Word Warm-Up is entered from the Player Hub, so its Back leaves this screen and
## returns there. The router guard stops a repeated tap from starting a second transition.
func _back_from_daily() -> void:
	if SceneRouter.is_changing_scene():
		return
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	Session1Audio.stop_voice()
	SceneRouter.goto_scene(PLAYER_HUB_SCENE)


func _open_hub() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	Session1Audio.stop_voice()
	_view = "hub"
	_render()

# ---------- DAILY ----------
func _render_daily() -> void:
	if _daily_index >= DAILY.size():
		_finish_daily()
		return
	if not _daily_started:
		_render_daily_intro()
		return
	var item: Dictionary = DAILY[_daily_index]
	var kind: String = str(item["kind"])
	var instruction: String = "Tap the word you hear."
	if kind == "find":
		instruction = "Find '%s' in the sentence." % str(item["target"])
	elif kind == "cards":
		instruction = "Tap '%s'." % str(item["target"])
	# One small translucent block carries every heading line over the room; the
	# questions and choices below keep their own opaque cards.
	var top: PanelContainer = _daily_translucent_panel()
	top.name = "DailyTop"
	var top_box: VBoxContainer = VBoxContainer.new()
	top_box.add_theme_constant_override("separation", int(UiKit.px(4)))
	top.add_child(top_box)
	_container.add_child(top)
	# Part B starts after the five listening items, with a one-line hand-off.
	if _daily_index == 5:
		var cheer: Label = _hub_text("Great listening! Now let's find the words!", 24, COLOR_LEAF)
		cheer.name = "PartTransition"
		cheer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cheer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_box.add_child(cheer)
	top_box.add_child(_activity_heading("MY DAILY WORD WARM-UP", instruction))
	var part_title: String = "PART A - LISTEN AND CHOOSE"
	if _daily_index >= 5:
		part_title = "PART B - LOOK AND FIND"
	var part: Label = _hub_text(part_title, 24, COLOR_NAVY)
	part.name = "PartHeading"
	part.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	part.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_box.add_child(part)
	top_box.add_child(_progress_line(_daily_index + 1, DAILY.size()))
	if kind == "listen":
		# The prompt names no word: the old "LISTEN: THE" button printed the answer above a
		# choice set containing THE, which made a listening task into a matching task.
		var spoken: String = str(item["spoken"])
		_container.add_child(_listen_row(spoken, false))
		Session1Audio.play_word(spoken)
		_container.add_child(_choice_row(item["choices"] as Array, str(item["answer"]), _on_daily_choice))
	elif kind == "find":
		# The bag illustration matches the official sentence exactly. It sits BESIDE the
		# word row instead of above it: stacked, it pushed the feedback and NEXT/TRY
		# AGAIN below the fold and the page scrolled. Beside the words it costs no
		# vertical space, so every sentence item fits without scrolling.
		var sentence_row: HBoxContainer = HBoxContainer.new()
		sentence_row.name = "SentenceWithPicture"
		sentence_row.alignment = BoxContainer.ALIGNMENT_CENTER
		sentence_row.add_theme_constant_override("separation", int(UiKit.px(12)))
		var bag: TextureRect = ArtLibrary.sprite(
			ART_BAG_PICTURE, Vector2(UiKit.px(72.0), UiKit.px(72.0)))
		bag.name = "BagPicture"
		bag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sentence_row.add_child(bag)
		sentence_row.add_child(_sentence_choice_row(
			str(item["sentence"]), str(item["answer"]), _on_daily_choice, true))
		_container.add_child(sentence_row)
	else:
		_container.add_child(_choice_row(item["cards"] as Array, str(item["answer"]), _on_daily_choice))
	var fb: Label = _hub_text("", 18, COLOR_NAVY, true)
	fb.name = "Feedback"
	fb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_container.add_child(fb)
	var retry: Button = _action_button("TRY AGAIN", false, 190.0, 16)
	retry.name = "Retry"
	retry.visible = false
	retry.pressed.connect(func():
		Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
		_daily_answered = false
		_render()
	)
	_container.add_child(retry)


## The intro: the official instructions, the five target words, the destination and one
## START. START is guarded by `_daily_started` and the button is rebuilt away, so a double
## tap cannot start the activity twice.
func _render_daily_intro() -> void:
	# Heading and target words share one small translucent block over the room;
	# the object pictures below stay unbacked so the room shows around them.
	var top: PanelContainer = _daily_translucent_panel()
	top.name = "DailyTop"
	var top_box: VBoxContainer = VBoxContainer.new()
	top_box.add_theme_constant_override("separation", int(UiKit.px(4)))
	top.add_child(top_box)
	_container.add_child(top)
	top_box.add_child(_activity_heading(
		"MY DAILY WORD WARM-UP", "HOME - 5 MINUTES"))

	var words: Label = _hub_text("the   a   to   is   it", 32, COLOR_NAVY)
	words.name = "TargetWords"
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_box.add_child(words)

	_container.add_child(_intro_pictures())

	# Two columns on the wide canvas so the five official steps and START fit
	# without scrolling; one column when the viewport is genuinely narrow.
	var steps: Array[String] = [
		"1. Look at the pictures of objects found at home.",
		"2. Listen to the word spoken by the app.",
		"3. Choose the correct word from the two choices.",
		"4. Read the selected word aloud.",
		"5. Try again if your answer is incorrect.",
	]
	var steps_panel: PanelContainer = _daily_translucent_panel()
	steps_panel.name = "IntroStepsPanel"
	_container.add_child(steps_panel)
	var steps_grid: GridContainer = GridContainer.new()
	steps_grid.name = "IntroSteps"
	steps_grid.columns = 2 if _page_width() >= 960.0 else 1
	steps_grid.add_theme_constant_override("h_separation", int(UiKit.px(18)))
	steps_grid.add_theme_constant_override("v_separation", int(UiKit.px(4)))
	steps_panel.add_child(steps_grid)
	for step_index: int in steps.size():
		var line: Label = _hub_text(steps[step_index], 20, COLOR_NAVY, true)
		line.name = "IntroStep%d" % (step_index + 1)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		steps_grid.add_child(line)

	var start: Button = _action_button("START", true, 260.0, 24)
	start.name = "StartDaily"
	start.pressed.connect(_start_daily)
	_container.add_child(start)


func _start_daily() -> void:
	if _daily_started:
		return
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	_daily_started = true
	_render()


## The household objects the official instruction asks the learner to look at,
## drawn from art the project already ships: Home, Bag, Book and Toy.
func _intro_pictures() -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "IntroPictures"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(UiKit.px(18)))
	for spec: Dictionary in [
		{"art": ArtLibrary.LOCATIONS["home"], "label": "Home"},
		{"art": ART_BAG_PICTURE, "label": "Bag"},
		{"art": ART_BOOK_PICTURE, "label": "Book"},
		{"art": ART_TOY_PICTURE, "label": "Toy"},
	]:
		var cell: VBoxContainer = VBoxContainer.new()
		cell.alignment = BoxContainer.ALIGNMENT_CENTER
		var picture: TextureRect = ArtLibrary.sprite(
			spec["art"] as Texture2D, Vector2(UiKit.px(64.0), UiKit.px(64.0)))
		picture.name = "IntroPicture_%s" % str(spec["label"])
		picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cell.add_child(picture)
		var caption: Label = _hub_text(str(spec["label"]), 18, COLOR_NAVY)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(caption)
		row.add_child(cell)
	return row


## Row of flat answer cards. The card node itself is handed to the handler so the result
## can be painted onto the card the pupil actually pressed.
func _choice_row(choices: Array, answer: String, handler: Callable) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(UiKit.px(16)))
	for choice: Variant in choices:
		var word: String = str(choice)
		var btn: Button = _answer_card(word, 28)
		btn.pressed.connect(func():
			handler.call(btn, word, answer)
		)
		row.add_child(btn)
	return row


## Sentence items: one card per word, in order. The value handed to the answer check is
## always normalised, so punctuation never breaks hit detection.
##
## `keep_punctuation` keeps the official mark on screen ("bag.") for the Daily Warm-Up,
## whose specification requires correct punctuation. Other callers keep the original
## trimmed display, so no unrelated activity changes.
func _sentence_choice_row(sentence: String, answer: String, handler: Callable,
		keep_punctuation: bool = false) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "SentenceRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(UiKit.px(10)))
	for raw: String in sentence.split(" "):
		var word: String = raw.strip_edges()
		if word.is_empty():
			continue
		var shown: String = word if keep_punctuation else word.trim_suffix(".").trim_suffix(",")
		var btn: Button = _answer_card(shown, 24)
		btn.name = "SentenceWord_%s" % word.to_lower().replace(".", "").replace(",", "")
		btn.pressed.connect(func():
			handler.call(btn, word.to_lower().replace(".", "").replace(",", ""), answer)
		)
		row.add_child(btn)
	return row


func _on_daily_choice(chosen: Button, choice: String, answer: String) -> void:
	if _daily_answered:
		return
	if _daily_index < 0 or _daily_index >= DAILY.size():
		return
	_daily_answered = true
	_daily_attempts[_daily_index] = int(_daily_attempts[_daily_index]) + 1
	var correct: bool = _same_word(choice, answer)
	# Only the FIRST attempt decides recognition; a later retry never rewrites it.
	if int(_daily_attempts[_daily_index]) == 1:
		_daily_first_attempt[_daily_index] = correct
	_resolve_answer(chosen, answer, correct, _daily_missed)
	if correct:
		_daily_final_correct += 1
		if bool(_daily_first_attempt[_daily_index]):
			_daily_correct += 1
		# Missed stays ever-missed (approved D7 semantics): recovering the word
		# completes the item but does not erase it from the practice list.
	else:
		_daily_tried = true
	var fb: Label = _find_child("Feedback") as Label
	if fb != null:
		fb.text = _feedback_text(correct, answer)
	var retry: Button = _find_child("Retry") as Button
	if not correct and retry != null:
		retry.visible = true
	if correct:
		# The official instruction asks the learner to read the word aloud. This is a
		# prompt only: no speech recognition exists, so it never blocks progression.
		var read_prompt: Label = _hub_text("Read the word aloud!", 24, COLOR_LEAF)
		read_prompt.name = "ReadPrompt"
		read_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		read_prompt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_daily_outline(read_prompt)
		_container.add_child(read_prompt)
		var nxt: Button = _action_button("NEXT", correct, 160.0, 16)
		nxt.name = "NextButton"
		nxt.pressed.connect(_next_daily_item)
		_container.add_child(nxt)


func _next_daily_item() -> void:
	# Guarded so a double tap advances one item, never two.
	if not _daily_answered or _daily_index >= DAILY.size():
		return
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	_daily_index += 1
	_daily_answered = false
	_daily_tried = false
	_render()


func _finish_daily() -> void:
	if _daily_recorded:
		return
	_daily_recorded = true
	_play_completion("daily")
	var practice: Array[String] = []
	for word: Variant in TARGET_WORDS:
		if not _daily_word_recognized(str(word)):
			practice.append(str(word))
	# The official objective: at least four of the five words recognized independently.
	var ready: bool = (TARGET_WORDS.size() - practice.size()) >= 4
	# Two labels for two different numbers: the first-attempt score and the items
	# eventually completed. Neither is called "the score" on its own.
	var lines: Array = [
		"First-attempt correct: %d / 10" % _daily_correct,
		"Completed items: %d / 10" % mini(_daily_final_correct, DAILY.size()),
	]
	lines.append("YOUR WORD PROGRESS")
	# One wrapped line rather than five: the results must still fit 1280x720
	# without scrolling, and every word keeps its own status.
	var statuses: Array[String] = []
	for word: Variant in TARGET_WORDS:
		var mark: String = "Recognized" if _daily_word_recognized(str(word)) else "Needs practice"
		statuses.append("%s - %s" % [str(word), mark])
	lines.append("   ".join(statuses))
	lines.append("Words to practice: %s" % (", ".join(practice) if not practice.is_empty() else "none"))
	lines.append("Step 1 - LEARN: %s" % ("READY" if ready else "NEEDS PRACTICE"))
	if ready:
		# The official encouragement is shown verbatim only when the result really is READY.
		lines.append("Great job! Listen carefully, read each word, and keep trying. You are ready to begin your Word Corner adventure!")
	else:
		# Needs practice is feedback, never a lock: CONTINUE is still offered. The
		# official encouragement's "you are ready" would contradict the result here.
		lines.append("Great job! Listen carefully, read each word, and keep trying. Let's practice the words that still need work. You can do it!")
	_container.add_child(_result_panel("Daily Task Complete!", lines))

	var actions: HBoxContainer = HBoxContainer.new()
	actions.name = "DailyResultActions"
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", int(UiKit.px(12)))
	var again: Button = _action_button("PRACTICE AGAIN", false, 240.0, 20)
	again.name = "PracticeAgain"
	again.pressed.connect(_practice_daily_again)
	actions.add_child(again)
	var cont: Button = _action_button("CONTINUE", true, 200.0, 20)
	cont.name = "ContinueButton"
	cont.pressed.connect(_continue_daily)
	actions.add_child(cont)
	_container.add_child(actions)
	# Approved D7: route through the existing record_daily() pathway (max-merge
	# best correct + attempts, writes home_word_corner["daily"], saves once).
	# Previously this overwrote the record latest-wins and dropped attempts.
	# "correct" stays the FIRST-ATTEMPT score, as before; the results show both that
	# and the eventual result.
	#
	# The details ride the same dictionary: additive keys in an existing saved field,
	# so no schema change is needed and older saves simply lack them.
	var recognized: Dictionary = {}
	for word: Variant in TARGET_WORDS:
		recognized[str(word)] = _daily_word_recognized(str(word))
	var details: Dictionary = {
		"first_attempt_correct": _daily_correct,
		"final_correct": _daily_final_correct,
		"first_attempt_results": _daily_first_attempt.duplicate(),
		"item_attempts": _daily_attempts.duplicate(),
		"recognized_words": recognized,
		"recognized_count": TARGET_WORDS.size() - practice.size(),
		"ready": ready,
	}
	GameState.record_daily("home", _daily_correct, 10, _daily_missed, details)


## CONTINUE opens the real Step 1 - LEARN entry point: the same Word Corner scene the
## hub's LEARN card opens. It invents no new route and bypasses no unlock (Home is the
## always-unlocked entry point). BACK still returns to the Player Hub.
func _continue_daily() -> void:
	if SceneRouter.is_changing_scene():
		return
	_open_word_corner()


## True only when BOTH official items for this word were right on their first attempt.
## That is the independent-recognition rule; eventual success is reported separately.
func _daily_word_recognized(word: String) -> bool:
	var items: Array = _daily_items_for_word(word)
	if items.size() < 2:
		return false
	for index: Variant in items:
		if not bool(_daily_first_attempt[int(index)]):
			return false
	return true


## The official item indices that assess one word, read from DAILY itself (each target
## word appears exactly twice: once in Part A, once in Part B).
func _daily_items_for_word(word: String) -> Array:
	var out: Array = []
	for index: int in DAILY.size():
		var item: Dictionary = DAILY[index]
		var item_word: String = str(item.get("spoken", item.get("target", "")))
		if item_word == word:
			out.append(index)
	return out


## A fresh attempt with the same ten official questions. The previous attempt's saved
## record is kept: record_daily() merges max-best and increments attempts.
func _practice_daily_again() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	_completion_jingles.erase("daily")
	_reset_view_state("daily")
	_daily_started = true
	_render()

# ---------- STEP 1 ----------
func _render_step1() -> void:
	_container.add_child(_activity_heading(
		"WORD CORNER - LEARN",
		"Tap a word card to hear the word and see it used in a sentence."))
	_container.add_child(_progress_line(
		_step1_explored.size(), TARGET_WORDS.size(), "Words explored: %d of %d" % [_step1_explored.size(), TARGET_WORDS.size()]))
	var grid: GridContainer = GridContainer.new()
	grid.name = "WordGrid"
	grid.columns = 5
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", int(UiKit.px(12)))
	grid.add_theme_constant_override("v_separation", int(UiKit.px(12)))
	_container.add_child(grid)
	for w: Variant in TARGET_WORDS:
		var word: String = str(w)
		# The card IS the speaker control: tapping it plays the real recording (the icon is
		# only shown when that recording exists, so a missing file cannot leave a dead
		# speaker on screen).
		var btn: Button = _answer_card(word.to_upper(), 30)
		btn.name = "Word_%s" % word
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if Session1Audio.has_word(word):
			btn.icon = ArtLibrary.UI_ACTIVITY_SOUND
			btn.add_theme_constant_override("icon_max_width", int(UiKit.px(28.0)))
			btn.add_theme_constant_override("h_separation", int(UiKit.px(8.0)))
		if _step1_word == word:
			_mark_answer_card(btn, "correct")
		elif _step1_explored.has(word):
			_mark_answer_card(btn, "seen")
		btn.pressed.connect(_on_step1_word.bind(word))
		grid.add_child(btn)
	if _step1_word != "":
		_container.add_child(_step1_detail_panel(_step1_word))
	# One bottom bar for the forward action only: BACK now lives in the shared top
	# bar every activity view carries. Stacking a result card above a separate button row
	# cost ~150px and pushed the whole completed state past the bottom of the design size.
	var footer: HBoxContainer = HBoxContainer.new()
	footer.name = "Step1Footer"
	footer.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	footer.add_theme_constant_override("separation", int(UiKit.px(12.0)))
	if _step1_explored.size() >= TARGET_WORDS.size():
		var done_line: Label = _hub_text("All five words explored! Next: Step 2 - Explore.", 18, COLOR_NAVY, true)
		done_line.name = "Step1DoneLine"
		done_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		done_line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		footer.add_child(done_line)
		var cb: Button = _action_button("CONTINUE TO STEP 2", true, 280.0)
		cb.name = "ContinueToStep2"
		cb.pressed.connect(func():
			_save_step1_progress()
			_open_view("step2")
		)
		footer.add_child(cb)
	_container.add_child(footer)


## The learning card for the selected word: the word, a sentence that really contains it
## with that word chip highlighted, and the two real audio controls.
##
## The vertical padding and inner gap are deliberately tight: this card is the tallest
## part of Step 1's busiest state (all five words explored plus a selected word), and the
## shared BACK bar above the heading needs that room at 1280x720. Nothing in the
## card is removed or reordered; only 16px of empty space is reclaimed.
func _step1_detail_panel(word: String) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "WordDetail"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _panel_box(20.0, 4.0, 22.0))
	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(UiKit.px(2)))
	panel.add_child(column)

	var word_label: Label = _hub_title(word.to_upper(), 30)
	word_label.name = "DetailWord"
	word_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(word_label)

	var sentence: String = str(Session1Audio.SENTENCE_BY_WORD.get(word, ""))
	if not sentence.is_empty():
		var row: HBoxContainer = _sentence_row(sentence, word)
		row.name = "SentenceRow"
		column.add_child(row)

	# One row of audio controls. Splitting HEAR THE SENTENCE onto its own line cost a whole
	# 88px row, which is what pushed the completed Step 1 state off the bottom of the screen.
	var controls: HBoxContainer = HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	controls.add_theme_constant_override("separation", int(UiKit.px(12.0)))
	if Session1Audio.has_word(word):
		var hear_word: Button = _action_button("PLAY THE WORD", true, 230.0, 16)
		hear_word.name = "PlayWord"
		hear_word.pressed.connect(func():
			Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
			Session1Audio.play_word(word)
		)
		controls.add_child(hear_word)
	if not sentence.is_empty() and Session1Audio.has_sentence(sentence):
		var hear_sentence: Button = _action_button("HEAR THE SENTENCE", false, 260.0, 16)
		hear_sentence.name = "PlaySentence"
		hear_sentence.pressed.connect(func():
			Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
			Session1Audio.play_sentence(sentence)
		)
		controls.add_child(hear_sentence)
	if controls.get_child_count() > 0:
		column.add_child(controls)
	return panel

## Rebuilds the WHOLE page rather than appending another copy of Step 1 to the existing
## container, which is how the old version stacked two sets of word cards on top of each
## other after the first tap.
func _on_step1_word(w: String) -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	_step1_word = w
	if not _step1_explored.has(w):
		_step1_explored.append(w)
		_save_step1_progress()
	_render()
	Session1Audio.play_word(w)

# ---------- STEP 2 ----------
func _render_step2() -> void:
	if _step2_index >= STEP2.size():
		_finish_step2()
		return
	var item: Dictionary = STEP2[_step2_index]
	_container.add_child(_activity_heading(
		"WORD CORNER - EXPLORE", "Tap the word you hear, then press PLAY THE WORD to hear it again."))
	_container.add_child(_progress_line(_step2_index + 1, STEP2.size()))
	var spoken: String = str(item["spoken"])
	_container.add_child(_listen_row(spoken))
	# The prompt never names the word: showing "LISTEN: THE" above a THE/A choice set
	# printed the answer. The recording is the question and it starts automatically.
	Session1Audio.play_word(spoken)
	_container.add_child(_choice_row(item["choices"] as Array, str(item["answer"]), _on_step2_choice))
	var fb: Label = _hub_text("", 18, COLOR_NAVY, true)
	fb.name = "Feedback"
	fb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_container.add_child(fb)
	var retry: Button = _action_button("TRY AGAIN", false, 190.0, 16)
	retry.name = "Retry"
	retry.visible = false
	retry.pressed.connect(func():
		Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
		_step2_answered = false
		_render()
	)
	_container.add_child(retry)

func _on_step2_choice(chosen: Button, choice: String, answer: String) -> void:
	if _step2_answered:
		return
	_step2_answered = true
	var correct: bool = _same_word(choice, answer)
	_resolve_answer(chosen, answer, correct, _step2_missed)
	if correct:
		if not _step2_tried:
			_step2_correct += 1
		# Missed stays ever-missed (approved D7 semantics).
	else:
		_step2_tried = true
	var fb: Label = _find_child("Feedback") as Label
	if fb != null:
		fb.text = _feedback_text(correct, answer)
	var retry: Button = _find_child("Retry") as Button
	if not correct and retry != null:
		retry.visible = true
	if correct:
		var nxt: Button = _action_button("NEXT", correct, 160.0, 16)
		nxt.name = "NextButton"
		nxt.pressed.connect(_next_step2_item)
		_container.add_child(nxt)

func _next_step2_item() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	_step2_index += 1
	_step2_answered = false
	_step2_tried = false
	_render()

func _finish_step2() -> void:
	if _step2_recorded:
		return
	_step2_recorded = true
	_play_completion("step2")
	var missed_str: String = ", ".join(_step2_missed) if not _step2_missed.is_empty() else "none"
	_container.add_child(_result_panel("Step 2 Complete!", [
		"Score: %d / 10" % _step2_correct,
		"Words to practise: %s" % missed_str,
	]))
	var d: Dictionary = GameState.home_word_corner.duplicate(true)
	var prev2: Dictionary = {}
	var prev2_variant: Variant = d.get("step2", {})
	if typeof(prev2_variant) == TYPE_DICTIONARY:
		prev2 = (prev2_variant as Dictionary).duplicate(true)
	d["step2"] = {
		"correct": maxi(int(prev2.get("correct", 0)), _step2_correct),
		"total": 10,
		"attempts": int(prev2.get("attempts", 0)) + 1,
		"missed": _step2_missed.duplicate(),
		"completed": true,
	}
	GameState.home_word_corner = d
	GameState.save_progress()

# ---------- STEP 3 ----------
func _render_step3() -> void:
	if _step3_index >= STEP3.size():
		_finish_step3()
		return
	var item: Dictionary = STEP3[_step3_index]
	var sentence: String = str(item["sentence"])
	var target: String = str(item["target"])
	var instr: String = "Tap '%s'." % target
	if target == "first":
		instr = "Tap the first word of the sentence."
	# The heading renamed from the stray "JELIAN'S WORD CORNER" to match the hub's card
	# ("Sentence Practice") and the rest of the step naming.
	_container.add_child(_activity_heading("WORD CORNER - PRACTISE", instr))
	_container.add_child(_progress_line(_step3_index + 1, STEP3.size()))
	var sentence_box: PanelContainer = PanelContainer.new()
	sentence_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sentence_style: StyleBoxFlat = _flat_box(Color(1.0, 0.975, 0.91), int(UiKit.px(16.0)))
	sentence_style.set_border_width_all(1)
	sentence_style.border_color = COLOR_CHIP_EDGE
	sentence_style.content_margin_left = UiKit.px(14.0)
	sentence_style.content_margin_right = UiKit.px(14.0)
	sentence_style.content_margin_top = UiKit.px(6.0)
	sentence_style.content_margin_bottom = UiKit.px(6.0)
	sentence_box.add_theme_stylebox_override("panel", sentence_style)
	var sentence_label: Label = _hub_text(sentence, 24, COLOR_NAVY)
	sentence_label.name = "Sentence"
	sentence_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sentence_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sentence_box.add_child(sentence_label)
	_container.add_child(sentence_box)
	# The research activity reads the sentence aloud and asks for one word inside it, so the
	# whole sentence is offered as audio -- never the target word alone, which would turn the
	# task back into a word-matching drill.
	_container.add_child(_sentence_listen_row(sentence))
	_maybe_narrate_step3(sentence)
	_container.add_child(_sentence_choice_row(sentence, str(item["answer"]), _on_step3_choice))
	var fb: Label = _hub_text("", 18, COLOR_NAVY, true)
	fb.name = "Feedback"
	fb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_container.add_child(fb)
	var retry: Button = _action_button("TRY AGAIN", false, 190.0, 16)
	retry.name = "Retry"
	retry.visible = false
	retry.pressed.connect(func():
		Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
		_step3_answered = false
		_render()
	)
	_container.add_child(retry)

func _on_step3_choice(chosen: Button, choice: String, answer: String) -> void:
	if _step3_answered:
		return
	_step3_answered = true
	var correct: bool = _same_word(choice, answer)
	_resolve_answer(chosen, answer, correct, _step3_missed)
	if correct:
		if not _step3_tried:
			_step3_correct += 1
		# Missed stays ever-missed (approved D7 semantics).
	else:
		_step3_tried = true
	var fb: Label = _find_child("Feedback") as Label
	if fb != null:
		fb.text = _feedback_text(correct, answer)
	var retry: Button = _find_child("Retry") as Button
	if not correct and retry != null:
		retry.visible = true
	if correct:
		var nxt: Button = _action_button("NEXT", correct, 160.0, 16)
		nxt.name = "NextButton"
		nxt.pressed.connect(_next_step3_item)
		_container.add_child(nxt)

func _next_step3_item() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	_step3_index += 1
	_step3_answered = false
	_step3_tried = false
	_render()

func _finish_step3() -> void:
	if _step3_recorded:
		return
	_step3_recorded = true
	_play_completion("step3")
	var missed_str: String = ", ".join(_step3_missed) if not _step3_missed.is_empty() else "none"
	_container.add_child(_result_panel("Step 3 Complete!", [
		"Score: %d / 20" % _step3_correct,
		"Words to practise: %s" % missed_str,
	]))
	var d: Dictionary = GameState.home_word_corner.duplicate(true)
	var prev3: Dictionary = {}
	var prev3_variant: Variant = d.get("step3", {})
	if typeof(prev3_variant) == TYPE_DICTIONARY:
		prev3 = (prev3_variant as Dictionary).duplicate(true)
	d["step3"] = {
		"correct": maxi(int(prev3.get("correct", 0)), _step3_correct),
		"total": 20,
		"attempts": int(prev3.get("attempts", 0)) + 1,
		"missed": _step3_missed.duplicate(),
		"completed": true,
	}
	GameState.home_word_corner = d
	GameState.save_progress()

# ---------- STEP 4 ----------
func _render_step4() -> void:
	if _step4_index >= 20:
		_finish_step4()
		return
	if _step4_index < 10:
		_render_step4_part1()
	else:
		_render_step4_part2()


## The two halves of the hunt get an explicit part badge, so the change of task at item 11
## is announced instead of the screen silently swapping its layout.
func _part_badge(part: int) -> PanelContainer:
	var chip: PanelContainer = PanelContainer.new()
	chip.name = "PartBadge"
	chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var box: StyleBoxFlat = _flat_box(COLOR_CHIP, int(UiKit.px(16.0)))
	box.set_border_width_all(1)
	box.border_color = COLOR_CHIP_EDGE
	box.content_margin_left = UiKit.px(16.0)
	box.content_margin_right = UiKit.px(16.0)
	box.content_margin_top = UiKit.px(4.0)
	box.content_margin_bottom = UiKit.px(4.0)
	chip.add_theme_stylebox_override("panel", box)
	chip.add_child(_hub_title("PART %d OF 2" % part, 16))
	return chip


func _render_step4_part1() -> void:
	var items: Array[Dictionary] = [
		{"target": "the", "choices": ["the", "a"], "answer": "the"},
		{"target": "a", "choices": ["to", "a"], "answer": "a"},
		{"target": "to", "choices": ["to", "it"], "answer": "to"},
		{"target": "is", "choices": ["the", "is"], "answer": "is"},
		{"target": "it", "choices": ["it", "a"], "answer": "it"},
		{"target": "the", "choices": ["to", "the"], "answer": "the"},
		{"target": "is", "choices": ["is", "it"], "answer": "is"},
		{"target": "a", "choices": ["a", "the"], "answer": "a"},
		{"target": "it", "choices": ["to", "it"], "answer": "it"},
		{"target": "to", "choices": ["to", "is"], "answer": "to"},
	]
	var item: Dictionary = items[_step4_index]
	_container.add_child(_activity_heading(
		"HOME WORD HUNT", "Part 1: two words are shown. Tap the word '%s'." % str(item["target"])))
	_container.add_child(_part_badge(1))
	_container.add_child(_progress_line(_step4_index + 1, 20))
	_container.add_child(_choice_row(item["choices"] as Array, str(item["answer"]), _on_step4_choice))
	_add_step4_feedback()

func _render_step4_part2() -> void:
	var idx: int = _step4_index - 10
	var items_part2: Array[Dictionary] = [
		{"target": "it", "answer": "It", "in_sentence": true},
		{"target": "is", "answer": "is", "in_sentence": true},
		{"target": "a", "answer": "a", "in_sentence": true},
		{"target": "the", "answer": "the", "in_sentence": false},
		{"target": "to", "answer": "to", "in_sentence": false},
		{"target": "it", "answer": "It", "in_sentence": true},
		{"target": "a", "answer": "a", "in_sentence": true},
		{"target": "is", "answer": "is", "in_sentence": true},
		{"target": "the", "answer": "the", "in_sentence": false},
		{"target": "to", "answer": "to", "in_sentence": false},
	]
	var item: Dictionary = items_part2[idx]
	_container.add_child(_activity_heading(
		"HOME WORD HUNT", "Part 2: find the word '%s' in the sentence." % str(item["target"])))
	_container.add_child(_part_badge(2))
	_container.add_child(_progress_line(_step4_index + 1, 20))
	var sentence: String = "It is a bag."
	if bool(item["in_sentence"]):
		_container.add_child(_sentence_choice_row(sentence, str(item["answer"]), _on_step4_choice))
	else:
		# This item's word is not in the sentence: the sentence is shown as plain text and
		# the two candidate words are offered as cards beneath it.
		var row: HBoxContainer = HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", int(UiKit.px(8)))
		for w: String in sentence.split(" "):
			row.add_child(_hub_title(w, 24))
		_container.add_child(row)
		_container.add_child(_choice_row(["the", "to"], str(item["answer"]), _on_step4_choice))
	_add_step4_feedback()


func _add_step4_feedback() -> void:
	var fb: Label = _hub_text("", 18, COLOR_NAVY, true)
	fb.name = "Feedback"
	fb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_container.add_child(fb)
	var retry: Button = _action_button("TRY AGAIN", false, 190.0, 16)
	retry.name = "Retry"
	retry.visible = false
	retry.pressed.connect(func():
		Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
		_step4_answered = false
		_render()
	)
	_container.add_child(retry)

func _on_step4_choice(chosen: Button, choice: String, answer: String) -> void:
	if _step4_answered:
		return
	_step4_answered = true
	var correct: bool = _same_word(choice, answer)
	_resolve_answer(chosen, answer, correct, _step4_missed, _normalise_word(answer))
	if correct:
		if not _step4_tried:
			_step4_correct += 1
		# Missed stays ever-missed (approved D7 semantics).
	else:
		_step4_tried = true
	var fb: Label = _find_child("Feedback") as Label
	if fb != null:
		fb.text = _feedback_text(correct, answer)
	var retry: Button = _find_child("Retry") as Button
	if not correct and retry != null:
		retry.visible = true
	if correct:
		var nxt: Button = _action_button("NEXT", correct, 160.0, 16)
		nxt.name = "NextButton"
		nxt.pressed.connect(_next_step4_item)
		_container.add_child(nxt)

func _next_step4_item() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	_step4_index += 1
	_step4_answered = false
	_step4_tried = false
	_render()

func _finish_step4() -> void:
	if _step4_recorded:
		return
	_step4_recorded = true
	var missed_str: String = ", ".join(_step4_missed) if not _step4_missed.is_empty() else "none"
	# Step 4 owns the Home journey record. It is the activity whose score this screen shows
	# ("Score: N / 20"), so the saved result and competency use its own 20 items. Steps 2 and
	# 3 keep their own results in `home_word_corner`; summing them here used to inflate a
	# Step 4-only run (and to under-credit a direct one, since their counters are not reset
	# when Step 4 opens). Neither step contributes to this number any more.
	# Stars are only sounded for a genuine increase: GameState derives them from the best
	# recorded attempt, so an unchanged total means nothing was earned.
	var stars_before: int = GameState.stars
	var d: Dictionary = GameState.home_word_corner.duplicate(true)
	var prev4: Dictionary = {}
	var prev4_variant: Variant = d.get("step4", {})
	if typeof(prev4_variant) == TYPE_DICTIONARY:
		prev4 = (prev4_variant as Dictionary).duplicate(true)
	d["step4"] = {
		"correct": maxi(int(prev4.get("correct", 0)), _step4_correct),
		"total": 20,
		"attempts": int(prev4.get("attempts", 0)) + 1,
		"missed": _step4_missed.duplicate(),
		"completed": true,
	}
	GameState.home_word_corner = d
	GameState.record_attempt("home", _step4_correct, 20)
	GameState.record_competency("EN3VWK-I-1", float(_step4_correct) / 20.0)
	GameState.save_progress()
	var stars_after: int = GameState.stars

	_container.add_child(_result_panel("Home Word Hunt Complete!", [
		"Score: %d / 20" % _step4_correct,
		"Words to practise: %s" % missed_str,
		"Stars earned for Word Corner: %d" % stars_after,
	]))
	_play_completion("step4")
	if stars_after > stars_before:
		# Let the completion jingle finish before the reward sparkle, and play it once.
		get_tree().create_timer(0.8).timeout.connect(func():
			Session1Audio.play_sfx(Session1Audio.KEY_STAR)
		)
	# The caption matches the destination: it really does open My Progress.
	var b: Button = _action_button("VIEW MY PROGRESS", true, 280.0)
	b.name = "ViewMyProgress"
	b.pressed.connect(func():
		Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
		_view = "progress"
		_render()
	)
	_container.add_child(b)

# ---------- PROGRESS ----------
func _render_progress() -> void:
	_container.add_child(UiKit.title_label("MY PROGRESS", 32))
	var d: Dictionary = GameState.home_word_corner
	# Home PLAY stores its result in `step4_play`, while the older in-screen hunt wrote
	# `step4`. This view is presentation only: fold the production record in under `step4`
	# (never writing it back) so a finished PLAY shows its score instead of "Not started".
	var play_record: Variant = d.get("step4_play", {})
	if typeof(play_record) == TYPE_DICTIONARY \
			and bool((play_record as Dictionary).get("completed", false)):
		var legacy_record: Variant = d.get("step4", {})
		var legacy_correct: int = (
			int((legacy_record as Dictionary).get("correct", 0))
			if typeof(legacy_record) == TYPE_DICTIONARY else 0
		)
		if int((play_record as Dictionary).get("correct", 0)) >= legacy_correct:
			var merged: Dictionary = d.duplicate(true)
			merged["step4"] = play_record
			d = merged
	var daily_score: String = "Not started"
	if d.has("daily"):
		daily_score = "%d / 10" % int((d["daily"] as Dictionary).get("correct", 0))
	var step1: String = "Not started"
	if d.has("step1"):
		# An in-progress Step 1 now saves its explored words without marking itself done,
		# so only a genuinely finished step may say "Completed".
		if bool((d["step1"] as Dictionary).get("completed", false)):
			step1 = "Completed"
		else:
			var seen: Variant = (d["step1"] as Dictionary).get("explored", [])
			var count: int = (seen as Array).size() if typeof(seen) == TYPE_ARRAY else 0
			step1 = "In progress (%d of %d words)" % [count, TARGET_WORDS.size()]
	var step2: String = "Not started"
	if d.has("step2"):
		step2 = "%d / 10" % int((d["step2"] as Dictionary).get("correct", 0))
	var step3: String = "Not started"
	if d.has("step3"):
		step3 = "%d / 20" % int((d["step3"] as Dictionary).get("correct", 0))
	var step4: String = "Not started"
	if d.has("step4"):
		step4 = "%d / 20" % int((d["step4"] as Dictionary).get("correct", 0))
	var total: int = 0
	if d.has("daily"):
		total += int((d["daily"] as Dictionary).get("correct", 0))
	if d.has("step2"):
		total += int((d["step2"] as Dictionary).get("correct", 0))
	if d.has("step3"):
		total += int((d["step3"] as Dictionary).get("correct", 0))
	if d.has("step4"):
		total += int((d["step4"] as Dictionary).get("correct", 0))
	var missed: Array = []
	for key in ["daily", "step2", "step3", "step4"]:
		if d.has(key):
			var m: Variant = (d[key] as Dictionary).get("missed", [])
			if typeof(m) == TYPE_ARRAY:
				for w in (m as Array):
					var ws: String = str(w)
					if not missed.has(ws) and not ws.is_empty():
						missed.append(ws)
	var missed_str: String = ", ".join(missed) if not missed.is_empty() else "none"
	var status: String = "Not started"
	if d.has("step4"):
		status = "Completed"
	var box: PanelContainer = PanelContainer.new()
	box.name = "ProgressPanel"
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_stylebox_override("panel", _panel_box(24.0, 20.0, 22.0))
	_container.add_child(box)
	var v: VBoxContainer = VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", int(UiKit.px(6)))
	box.add_child(v)
	for line: String in [
		"Daily Word Warm-Up: " + daily_score,
		"Step 1 - Learn: " + step1,
		"Step 2 - Explore: " + step2,
		"Step 3 - Practise: " + step3,
		"Step 4 - Play: " + step4,
		"Total correct: %d" % total,
		"Stars earned: %d" % GameState.stars,
		"Words to practise: " + missed_str,
		"Session completion: " + status,
	]:
		var label: Label = _hub_text(line, 18, COLOR_NAVY, true)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(label)
	var back: Button = _action_button("BACK", true, 220.0)
	back.name = "BackToHub"
	back.pressed.connect(_open_hub)
	_container.add_child(back)
	var village: Button = _action_button("BACK TO VILLAGE", false, 240.0, 16)
	village.name = "BackToVillage"
	village.pressed.connect(func():
		Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
		Session1Audio.stop_voice()
		GameState.active_session_id = ""
		SceneRouter.goto_scene(MAP_SCENE)
	)
	_container.add_child(village)

# ---------- helpers ----------
func _find_child(name: String) -> Node:
	for child in get_children():
		if child.name == name:
			return child
		var n: Node = _find_in(child, name)
		if n != null:
			return n
	return null

func _find_in(node: Node, name: String) -> Node:
	for child in node.get_children():
		if child.name == name:
			return child
		var n: Node = _find_in(child, name)
		if n != null:
			return n
	return null

func _stars_for(correct: int, total: int) -> int:
	if total <= 0:
		return 0
	var ratio: float = float(correct) / float(total)
	if ratio >= 0.9:
		return 3
	if ratio >= 0.7:
		return 2
	if ratio >= 0.5:
		return 1
	return 0
