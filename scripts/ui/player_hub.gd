extends Control
## Player Hub: the menu between Character Select and the village.
##
## Composed around one obvious hierarchy (mobile-first redesign): a short cream header
## carrying the house emblem and the game title; a compact profile card; one tall green
## ADVENTURE MAP hero that spans the menu width; and the four secondary destinations as
## equal pastel tiles in a 2x2 grid (Daily Task, My Progress, My Rewards, Settings).
## The selected character stands cardless in the scene on wide screens, with a small
## speech bubble above it, and below the menu on short or portrait ones, which collapse
## into one scrollable column instead of being squeezed. Journey progress is shown
## exactly once (the XP block in the profile card).
##
## EVERY number on this screen is read from GameState at _ready(). Nothing is hardcoded and
## nothing is invented: a fresh save therefore shows Level 1, an empty experience bar,
## 0 stars and 3 hearts, and those values move only as the player actually plays. The save
## schema stays at v2.
##
## No coin currency. GameState has level, experience, stars and hearts but no coins, and
## adding one would mean a save schema v3 plus a migration for a cosmetic counter.

const TITLE_SCENE: String = "res://scenes/ui/TitleScreen.tscn"
const MAP_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const CHARACTER_SELECT_SCENE: String = "res://scenes/ui/CharacterSelect.tscn"
const PROGRESS_SCENE: String = "res://scenes/ui/MyProgressScreen.tscn"
## The Daily Word Warm-Up is an activity inside the Word Corner scene, not a screen of its
## own. The Main Menu opens that scene with its `entry_view` static set to `daily`, so the
## original DAILY items, voice prompts, scoring and saved record are reused exactly as they
## are -- there is no second warm-up implementation.
const DAILY_WARMUP_SCENE: String = "res://scenes/ui/HomeWordCorner.tscn"
const DAILY_WARMUP_VIEW: String = "daily"
## Road, Church and Sari-Sari Store open their own four-step Word Trail screen. The main menu
## hands it the destination and the `daily` view, so the same one Daily Task card can launch
## the correct warm-up without duplicating the warm-up implementation four times.
const WORD_TRAIL_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"
const SETTINGS_SCENE: String = "res://scenes/ui/SettingsScreen.tscn"

## Below this real window width the two-column composition stops leaving each column enough
## room for its content, so the hub switches to a single scrollable column. 900 keeps every
## landscape size from 960x540 upward on the wide composition -- the character still stands
## beside the menu there -- while 854x480 and the 4:3 800x600 collapse safely into the
## scroll instead of squeezing two narrow columns.
const COMPACT_WIDTH: float = 900.0
const MIN_TOUCH_SCALED: float = 56.0

## The dashboard palette. Kept local to the hub so the rest of the game is untouched:
## cream #FFF7E6 cards, dark brown #392719 ink, muted brown #88745C support copy,
## success #2F8F46 for real progress and coral #E85D52 for the one pending notice.
## The gold #F6C75B accent and the green #43A943 action come from the shared artwork
## (ArtLibrary.UI_STAR, hub_button_styles) rather than from a duplicated constant.
const COLOR_CARD: Color = Color(1.0, 0.969, 0.902)
const COLOR_CARD_EDGE: Color = Color(0.224, 0.153, 0.098, 0.72)
const COLOR_MUTED: Color = Color(0.36, 0.28, 0.18)
const COLOR_TASK_CARD: Color = Color(0.906, 0.968, 0.988)
const COLOR_TASK_EDGE: Color = Color(0.502, 0.788, 0.910, 0.70)
const COLOR_SUCCESS_GREEN: Color = Color(0.184, 0.561, 0.275)
const COLOR_CORAL: Color = Color(0.910, 0.365, 0.322)

## Pastel tile fills for the 2x2 secondary menu (mobile-first redesign): golden Daily
## Task, sky-blue My Progress, pink My Rewards, lavender Settings. Dark-brown ink and
## edge stay shared so every tile reads at Grade 3 sizes over the village.
const COLOR_TILE_DAILY: Color = Color(0.988, 0.890, 0.631)
const COLOR_TILE_PROGRESS: Color = Color(0.749, 0.890, 0.969)
const COLOR_TILE_REWARD: Color = Color(0.984, 0.827, 0.878)
const COLOR_TILE_SETTINGS: Color = Color(0.867, 0.839, 0.961)
const COLOR_TILE_EDGE: Color = Color(0.40, 0.28, 0.16, 0.55)

## My Rewards palette. The collection is part of the same dashboard family as the cards
## above it, so it borrows the hub's cream, brown edge and muted ink; the gold band and the
## pale green completed rows are the only additions, and both are tints of approved hues
## (UITheme.COLOR_GOLD_STAR and the success green).
const REWARD_GOLD_SOFT: Color = Color(1.0, 0.957, 0.804)
const REWARD_GOLD_EDGE: Color = Color(0.82, 0.62, 0.18, 0.55)
const REWARD_GOLD_INK: Color = Color(0.58, 0.41, 0.05)
const REWARD_ROW_FILL: Color = Color(1.0, 0.993, 0.973)
const REWARD_ROW_EDGE: Color = Color(0.78, 0.70, 0.57, 0.55)
const REWARD_ROW_DONE_FILL: Color = Color(0.952, 0.985, 0.943)
const REWARD_ROW_DONE_EDGE: Color = Color(0.36, 0.62, 0.33, 0.60)
const REWARD_DONE_INK: Color = Color(0.13, 0.40, 0.16)
const REWARD_MUTED_INK: Color = Color(0.46, 0.41, 0.34)

var _wide_layout: bool = false
var _portrait_layout: bool = false
var _profile_panel: Control = null
var _menu_panel: Control = null
var _profile_viewport: SubViewport = null
var _name_label: Label = null
var _level_label: Label = null
var _xp_fill: Panel = null
var _xp_label: Label = null
var _star_label: Label = null
var _heart_label: Label = null
var _mission_label: Label = null
var _showcase_figure: TextureRect = null
## The illustrated school art, kept dormant and revealed only if the live village behind
## the menu cannot be built. It is never shown during a successful normal transition.
var _backdrop_art: TextureRect = null
## The shared VillageWorld instance rendered behind the menu. Scenery only -- see the
## hub_mode contract in village_world.gd.
var _world_backdrop: Node3D = null
## Off-screen viewport holding the showcase figure's little 3D scene.
var _character_viewport: SubViewport = null
## Change-guarded update state for the two small hub viewports above: while a modal
## overlay covers the hub they switch to UPDATE_DISABLED. See _set_hub_viewports_active.
var _hub_viewports_active: bool = true
var _rewards_overlay: Control = null
## Live references so the popup always shows the saved state at the moment it is opened,
## even though it is built once with the hub. Each entry: id / row / icon / status /
## status_label / stars.
var _rewards_rows: Array = []
var _rewards_total_label: Label = null
var _rewards_places_label: Label = null
var _rewards_empty_note: Control = null
var _loading_overlay: Control = null
var _loading_bar: ProgressBar = null
var _loading_status: Label = null
var _loading_percent: Label = null
## Windowed builds defer the heavy avatar/backdrop construction past the first
## painted frame (see _ready); headless tests keep the synchronous path.
var _defer_heavy_builds: bool = false
var _portrait_char_id: String = "boy"


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	_defer_heavy_builds = DisplayServer.get_name() != "headless" and not Engine.is_editor_hint()
	add_child(_build_backdrop())

	if not GameState.has_profile():
		# Reached directly, or a save was wiped. The hub needs a player to show.
		SceneRouter.goto_scene(CHARACTER_SELECT_SCENE)
		return

	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	if viewport_size.length_squared() <= 1.0:
		viewport_size = UIKit.DESIGN_SIZE
	# Layout mode must follow the REAL window, not the logical canvas. canvas_items stretch
	# pins the logical viewport to 1280x720 for every 16:9 window, so a 854x480 window would
	# otherwise still be treated as a full-size desktop and keep the two-column layout that
	# only just fits there. The layout test supplies a forced size instead.
	var layout_size: Vector2 = UIKit.forced_viewport_size
	if layout_size.length_squared() <= 1.0:
		layout_size = Vector2(DisplayServer.window_get_size())
	if layout_size.length_squared() <= 1.0:
		layout_size = viewport_size
	_wide_layout = layout_size.x >= COMPACT_WIDTH \
		and layout_size.x > layout_size.y * 1.16
	_portrait_layout = layout_size.y > layout_size.x * 1.20

	# canvas_items stretch maps a 720-wide portrait window onto a 1280-wide canvas, so at
	# 1x the hub's 22px labels would land at roughly 12 physical pixels. Compensate for the
	# canvas scale on a real tall window; the layout test sets a forced viewport and keeps
	# the plain 1x geometry it measures.
	if _portrait_layout and UIKit.forced_viewport_size.length_squared() <= 1.0:
		var canvas_scale: float = maxf(minf(
			layout_size.x / maxf(viewport_size.x, 1.0),
			layout_size.y / maxf(viewport_size.y, 1.0)), 0.35)
		UIKit.scale = clampf(maxf(UIKit.scale, (1.0 / canvas_scale) * 0.82), 1.0, 1.6)

	var margin: MarginContainer = MarginContainer.new()
	UIKit.full_rect(margin)
	# Stay out of the outer 5% where possible. The upper bound keeps a desktop window from
	# wasting half the screen on margins, while the lower bound keeps the controls clear of
	# a small phone's rounded corners.
	var side_margin: float = clampf(UIKit.safe_inset(viewport_size.x, true), 20.0, 48.0)
	var vertical_margin: float = clampf(UIKit.safe_inset(viewport_size.y, false), 12.0, 30.0)
	margin.add_theme_constant_override("margin_left", int(side_margin))
	margin.add_theme_constant_override("margin_right", int(side_margin))
	margin.add_theme_constant_override("margin_top", int(vertical_margin))
	margin.add_theme_constant_override("margin_bottom", int(vertical_margin))
	add_child(margin)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(UIKit.px(12.0)))
	margin.add_child(column)

	column.add_child(_build_header())
	if _wide_layout:
		column.add_child(_build_wide_body())
	else:
		column.add_child(_build_compact_body())

	_rewards_overlay = _build_rewards_overlay()
	add_child(_rewards_overlay)

	# Built hidden so pressing Play never pays for constructing the loading card. It is
	# added last, and carries a high z-index, so it covers every other branch of the hub.
	_loading_overlay = _build_loading_overlay()
	add_child(_loading_overlay)

	SceneRouter.scene_change_failed.connect(_on_scene_change_failed)
	_refresh_profile()
	_animate_in()
	if _defer_heavy_builds:
		# Avatar models build on later frames so the hub itself paints first;
		# building them inside _ready froze the previous screen on Android.
		_build_portrait_avatar()
		_build_showcase_avatar()
	_schedule_village_prewarm()
	_start_village_backdrop()
	print("[WQ-PERF] stage=playerhub_ready t_ms=%d" % Time.get_ticks_msec())


## The real 3D village behind everything, with the school illustration kept as a dormant
## fallback. The world is built inside _ready(), before this screen's first frame, so the
## illustration is never painted on a successful arrival. It is revealed only when that
## build fails, which is the one case where showing flat art beats showing nothing. The
## soft vignette stays because it keeps the centre bright while giving the cream boards
## contrast at the edges of whatever happens to be behind them.
func _build_backdrop() -> Control:
	var host: Control = Control.new()
	host.name = "Backdrop"
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(host)

	var art: TextureRect = TextureRect.new()
	art.texture = ArtLibrary.BG_SCHOOL
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(art)
	# Dormant until _start_village_backdrop() proves the 3D world could not be built.
	art.visible = false
	host.add_child(art)
	_backdrop_art = art

	var vignette: TextureRect = TextureRect.new()
	vignette.texture = ArtLibrary.UI_HUB_VIGNETTE
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(vignette)
	host.add_child(vignette)

	var wash: ColorRect = ColorRect.new()
	wash.color = Color(1.0, 0.97, 0.86, 0.05)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(wash)
	host.add_child(wash)
	return host


## Builds the live village behind the menu before this screen's first frame is shown.
##
## Instantiating the world is roughly a second of main-thread work, but doing it here is the
## only way to guarantee the 3D village is already attached when PlayerHub becomes visible:
## any deferred build leaves the flat illustration, or a blank frame, on screen first. The
## fallback art stays hidden unless this fails, so a failed load still has something to show.
func _start_village_backdrop() -> void:
	if DisplayServer.get_name() == "headless" or Engine.is_editor_hint():
		# Nothing renders headlessly, so a 3D backdrop would only add the world's full build
		# cost to every layout test that instantiates this screen.
		_show_backdrop_fallback()
		return
	# Windowed: show the illustrated fallback behind the freshly painted hub and
	# build the live village backdrop on later frames. Building it synchronously
	# here froze the previous screen (CharacterSelect) for the whole build on
	# low-end Android — the tap appeared to do nothing.
	_show_backdrop_fallback()
	call_deferred("_build_backdrop_deferred")


func _build_backdrop_deferred() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree():
		return
	# Let the threaded village prewarm (started in _ready) finish instead of
	# paying a synchronous ResourceLoader.load() on the main thread here: that
	# load froze the hub for seconds on low-end Android while it raced the
	# prewarm and lost. The illustrated fallback stays visible meanwhile, and
	# the wait ends immediately if the prewarm fails or was never started, so
	# the synchronous path below remains the fallback either way.
	var waited: int = 0
	while waited < 600 and not SceneRouter.is_scene_prewarmed(MAP_SCENE) \
			and SceneRouter.is_prewarm_in_progress(MAP_SCENE):
		await get_tree().process_frame
		waited += 1
		if not is_inside_tree():
			return
	if _build_village_backdrop():
		if _backdrop_art != null and is_instance_valid(_backdrop_art):
			_backdrop_art.visible = false


## Reveals the illustrated fallback at full opacity. Only reached when the live world could
## not be built; normal arrivals never show it.
func _show_backdrop_fallback() -> void:
	if _backdrop_art == null:
		return
	_backdrop_art.modulate.a = 1.0
	_backdrop_art.show()


## Instances the shared VillageWorld scene as the hub's backdrop.
##
## This is the same scene the Adventure Map loads -- not a second village: the world is
## switched to its documented `hub_mode`, which builds the terrain, lighting, road,
## buildings, trees, props and NPCs while skipping the avatar, HUD, markers, activity
## overlay and input. The scene's own Player node is freed before the tree is entered, so
## its model is never constructed twice and the hub ends up holding exactly one live
## character: the showcase figure below.
##
## Returns true once the world is in the tree. Every failure path returns false so the
## caller can reveal the fallback instead of leaving the hub backgroundless.
func _build_village_backdrop() -> bool:
	var packed: PackedScene = ResourceLoader.load(MAP_SCENE) as PackedScene
	if packed == null:
		push_warning("PlayerHub: '%s' failed to load; keeping the illustrated backdrop." % MAP_SCENE)
		return false
	var world: Node = packed.instantiate()
	if world == null:
		push_warning("PlayerHub: '%s' failed to instantiate; keeping the illustrated backdrop." % MAP_SCENE)
		return false
	if not (world is Node3D):
		push_warning("PlayerHub: '%s' is not a Node3D world; keeping the illustrated backdrop." % MAP_SCENE)
		world.free()
		return false
	var avatar: Node = world.get_node_or_null("Player")
	if avatar != null:
		avatar.free()
	world.set("hub_mode", true)
	_world_backdrop = world as Node3D
	add_child(_world_backdrop)
	return true


# =============================================================================
# Header and navigation
# =============================================================================

## One compact dashboard bar instead of a full-width carved banner: the existing house
## emblem doubles as the way home, the title sits directly on the cream card, and Adventure
## Map is the only control on the right. The card is deliberately short so the village and
## the character keep the upper half of the screen.
func _build_header() -> Control:
	var card: PanelContainer = PanelContainer.new()
	card.name = "HeaderCard"
	card.add_theme_stylebox_override("panel", _card_box(
		COLOR_CARD, 20.0, 14.0, 8.0, 0.16))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UIKit.px(12.0)))
	card.add_child(row)

	var home_size: float = maxf(UIKit.px(64.0), MIN_TOUCH_SCALED)
	row.add_child(_build_home_button(home_size))

	var text: VBoxContainer = VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_theme_constant_override("separation", 0)
	row.add_child(text)

	var title: Label = UIKit.display_label("WORD QUEST", 27, UITheme.COLOR_TEXT_DARK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.custom_minimum_size = Vector2(0.0, UIKit.px(31.0))
	text.add_child(title)

	var subtitle: Label = UIKit.body_medium_label(
		"Secret Sentence Mission", 14, true)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	subtitle.add_theme_color_override("font_color", COLOR_MUTED)
	subtitle.custom_minimum_size = Vector2(0.0, UIKit.px(18.0))
	text.add_child(subtitle)

	return card


## The existing house emblem in the header. It is the project's own icon, reads as the game
## badge, and returns to the title screen -- the same destination "leave the adventure" has
## always had. The icon's painted amber disc supplies the border, so the Button itself stays
## transparent and the emblem sits directly on the cream header card.
func _build_home_button(diameter: float) -> Button:
	var home: Button = Button.new()
	home.name = "HomeButton"
	home.custom_minimum_size = Vector2(diameter, diameter)
	home.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	home.focus_mode = Control.FOCUS_ALL
	home.flat = true
	home.icon = ArtLibrary.UI_ICON_HOME
	home.expand_icon = true
	home.add_theme_constant_override("icon_max_width", int(diameter))
	home.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		home.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	home.tooltip_text = "Back to the title screen"
	home.pressed.connect(_goto.bind(TITLE_SCENE))
	PressFeedback.attach(home, int(UIKit.px(18.0)))
	return home


# =============================================================================
# Composition
# =============================================================================

## Wide landscape: the profile card, the action card and the utility tiles on the left, the
## selected character standing cardless in the scene on the right.
func _build_wide_body() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(UIKit.px(18.0)))

	# The left column scrolls only when a short wide window cannot show it whole, so
	# nothing is ever clipped below the 720p design height. The scrollbar stays hidden
	# while the content fits.
	var left_scroll: ScrollContainer = ScrollContainer.new()
	left_scroll.name = "LeftScroll"
	left_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_scroll.size_flags_stretch_ratio = 1.08
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UIKit.style_scrollbar(left_scroll)
	row.add_child(left_scroll)

	var left: VBoxContainer = VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", int(UIKit.px(12.0)))
	left_scroll.add_child(left)

	_profile_panel = _build_profile_panel()
	left.add_child(_profile_panel)
	_menu_panel = _build_menu_panel(true)
	left.add_child(_menu_panel)

	var right: Control = _build_showcase()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 0.92
	row.add_child(right)
	return row


## Short or portrait: one column, inside a scroll view so nothing is ever squeezed below
## its touch minimum. The scrollbar only appears when the content genuinely needs it.
func _build_compact_body() -> Control:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	UIKit.style_scrollbar(scroll)

	var stack: VBoxContainer = VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation", int(UIKit.px(10.0)))
	scroll.add_child(stack)
	_profile_panel = _build_profile_panel()
	stack.add_child(_profile_panel)
	_menu_panel = _build_menu_panel(false)
	stack.add_child(_menu_panel)
	# The character belongs to every layout, not just the wide one: below the menu it is a
	# scroll away on a narrow screen instead of being dropped entirely.
	stack.add_child(_build_showcase())
	if _portrait_layout:
		scroll.resized.connect(_fit_tall_stack.bind(scroll, stack))
		call_deferred("_fit_tall_stack", scroll, stack)
	return scroll


## Gives the portrait stack the scroll viewport's height so its expandable character stage
## fills the lower half of the phone instead of leaving a bare strip of background. If the
## real content is taller than the viewport the VBox keeps its larger minimum and scrolls.
func _fit_tall_stack(scroll: ScrollContainer, stack: VBoxContainer) -> void:
	if not is_instance_valid(scroll) or not is_instance_valid(stack):
		return
	if scroll.size.y <= 0.0:
		return
	stack.custom_minimum_size = Vector2(0.0, scroll.size.y)


# =============================================================================
# Profile board
# =============================================================================

## Compact profile card: portrait, name, one information row and a full-width experience
## block. The XP readout now sits ABOVE its bar rather than beside it, so a long total such
## as "120 / 200 XP" can never reach the painted contour at a narrow width.
func _build_profile_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "ProfilePanel"
	panel.add_theme_stylebox_override("panel", _card_box(
		COLOR_CARD, 22.0, 18.0, 10.0, 0.15))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	panel.custom_minimum_size = Vector2(0.0, UIKit.px(112.0))

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UIKit.px(14.0)))
	panel.add_child(row)
	row.add_child(_build_portrait())

	var text: VBoxContainer = VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_theme_constant_override("separation", int(UIKit.px(3.0)))
	row.add_child(text)

	_name_label = UIKit.display_label("", 24, UITheme.COLOR_TEXT_DARK)
	_name_label.custom_minimum_size = Vector2(0.0, UIKit.px(27.0))
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	# A very long saved name is trimmed with an ellipsis inside its own card rather than
	# pushing the information row or the experience block out of the panel.
	_name_label.clip_text = true
	_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_child(_name_label)

	var meta: HBoxContainer = HBoxContainer.new()
	meta.add_theme_constant_override("separation", int(UIKit.px(6.0)))
	text.add_child(meta)

	var level_chip: PanelContainer = _level_chip()
	_level_label = level_chip.get_meta("value_label") as Label
	meta.add_child(level_chip)

	var stars: PanelContainer = _counter_chip(ArtLibrary.UI_STAR, "Stars")
	_star_label = stars.get_meta("value_label") as Label
	meta.add_child(stars)

	var hearts: PanelContainer = _counter_chip(ArtLibrary.UI_HEART, "Hearts")
	_heart_label = hearts.get_meta("value_label") as Label
	meta.add_child(hearts)

	var xp_head: HBoxContainer = HBoxContainer.new()
	xp_head.add_theme_constant_override("separation", int(UIKit.px(6.0)))
	text.add_child(xp_head)

	var xp_caption: Label = UIKit.body_medium_label("EXPERIENCE", 11, true)
	xp_caption.add_theme_color_override("font_color", COLOR_MUTED)
	xp_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xp_caption.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	xp_head.add_child(xp_caption)

	_xp_label = UIKit.body_medium_label("", 12, true)
	_xp_label.name = "XpLabel"
	_xp_label.custom_minimum_size = Vector2(UIKit.px(84.0), 0.0)
	_xp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_xp_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	xp_head.add_child(_xp_label)

	text.add_child(_build_xp_bar())
	return panel


## Circular portrait in the project's blue avatar rim. Decorative only, so it can never
## intercept a tap meant for a menu control.
func _build_portrait() -> Control:
	var slot: Control = Control.new()
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var diameter: Vector2 = Vector2(UIKit.px(76.0), UIKit.px(76.0))
	slot.custom_minimum_size = diameter

	var frame: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_AVATAR_FRAME, diameter)
	slot.add_child(frame)

	var opening: float = diameter.x * 0.75
	# Dedicated 3D portrait viewport (replaces the old 2D avatar icon).
	var container: SubViewportContainer = SubViewportContainer.new()
	container.custom_minimum_size = Vector2(opening, opening)
	container.size = Vector2(opening, opening)
	container.position = Vector2(diameter.x * 0.125, diameter.y * 0.125)
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(container)

	var viewport: SubViewport = SubViewport.new()
	viewport.name = "ProfilePortrait"
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.size = Vector2i(128, 128)
	container.add_child(viewport)
	_profile_viewport = viewport

	var ambient: Environment = Environment.new()
	ambient.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambient.ambient_light_color = Color(0.74, 0.81, 0.90)
	ambient.ambient_light_energy = 0.55
	var world_environment: WorldEnvironment = WorldEnvironment.new()
	world_environment.environment = ambient
	viewport.add_child(world_environment)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40.0, -30.0, 0.0)
	sun.light_energy = 0.85
	sun.light_color = Color(1.0, 0.97, 0.9)
	sun.shadow_enabled = false
	viewport.add_child(sun)

	# This portrait is built before the hub joins the tree, and look_at() refuses to run on a
	# node outside it. look_at_from_position() writes the same transform from the same pair of
	# points without that precondition, so the framing is identical and the warning is gone.
	var camera: Camera3D = Camera3D.new()
	camera.fov = 42.0
	camera.look_at_from_position(Vector3(0.0, 1.4, 2.0), Vector3(0.0, 1.2, 0.0), Vector3.UP)
	camera.current = true
	viewport.add_child(camera)

	var char_id: String = GameState.character_id.strip_edges()
	if char_id.is_empty():
		char_id = "boy"
	if _defer_heavy_builds:
		_portrait_char_id = char_id
	else:
		var avatar: Player3D = Player3D.new()
		VillageWorld.configure_avatar(avatar, char_id)
		avatar.control_enabled = false
		avatar.face_movement = false
		avatar.simulate_physics = false
		avatar.analyze_gait = false
		viewport.add_child(avatar)
		avatar.position = Vector3.ZERO
		avatar.rotation.y = 0.0
	return slot


## Deferred portrait avatar (windowed only): the model build runs after the hub's
## first frame instead of inside _ready's synchronous chain.
func _build_portrait_avatar() -> void:
	await get_tree().process_frame
	if not is_inside_tree() or _profile_viewport == null or not is_instance_valid(_profile_viewport):
		return
	var avatar: Player3D = Player3D.new()
	VillageWorld.configure_avatar(avatar, _portrait_char_id)
	avatar.control_enabled = false
	avatar.face_movement = false
	avatar.simulate_physics = false
	avatar.analyze_gait = false
	_profile_viewport.add_child(avatar)
	avatar.position = Vector3.ZERO
	avatar.rotation.y = 0.0


## Green level pill. The number is filled by _refresh_profile() from GameState.level.
func _level_chip() -> PanelContainer:
	var chip: PanelContainer = PanelContainer.new()
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = UITheme.COLOR_GREEN_PRIMARY
	box.set_border_width_all(2)
	box.border_color = UITheme.COLOR_WOOD_DARK
	box.set_corner_radius_all(int(UIKit.px(9.0)))
	box.content_margin_left = UIKit.px(8.0)
	box.content_margin_right = UIKit.px(9.0)
	box.content_margin_top = UIKit.px(2.0)
	box.content_margin_bottom = UIKit.px(3.0)
	box.shadow_color = Color(0.10, 0.06, 0.02, 0.18)
	box.shadow_size = int(UIKit.px(2.0))
	box.shadow_offset = Vector2(0.0, UIKit.px(1.0))
	chip.add_theme_stylebox_override("panel", box)
	chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var label: Label = UIKit.display_label("", 12, UITheme.COLOR_TEXT_LIGHT)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	chip.add_child(label)
	chip.set_meta("value_label", label)
	return chip


## Small cream chip with icon and number. The label is stored as "value_label" so
## _refresh_profile() can update it without a second tree lookup.
func _counter_chip(icon: Texture2D, kind: String) -> PanelContainer:
	var chip: PanelContainer = PanelContainer.new()
	chip.name = "%sChip" % kind
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = Color(1.0, 0.98, 0.90)
	box.set_border_width_all(2)
	box.border_color = UITheme.COLOR_WOOD_DARK
	box.set_corner_radius_all(int(UIKit.px(9.0)))
	box.content_margin_left = UIKit.px(6.0)
	box.content_margin_right = UIKit.px(8.0)
	box.content_margin_top = UIKit.px(2.0)
	box.content_margin_bottom = UIKit.px(3.0)
	chip.add_theme_stylebox_override("panel", box)
	chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UIKit.px(5.0)))
	chip.add_child(row)
	row.add_child(ArtLibrary.sprite(icon, Vector2(UIKit.px(20.0), UIKit.px(20.0))))

	var value: Label = UIKit.display_label("0", 14, UITheme.COLOR_TEXT_DARK)
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(value)
	chip.set_meta("value_label", value)
	return chip


## Full-width experience bar. A Panel track with an anchored fill keeps a real ratio at any
## size and avoids the engine's default ProgressBar chrome.
func _build_xp_bar() -> Control:
	var track: Panel = Panel.new()
	track.name = "XpTrack"
	var track_box: StyleBoxFlat = StyleBoxFlat.new()
	track_box.bg_color = Color(0.99, 0.95, 0.86)
	track_box.set_border_width_all(2)
	track_box.border_color = UITheme.COLOR_WOOD_DARK
	track_box.set_corner_radius_all(int(UIKit.px(8.0)))
	track.add_theme_stylebox_override("panel", track_box)
	track.custom_minimum_size = Vector2(0.0, UIKit.px(18.0))
	track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var fill_box: StyleBoxFlat = StyleBoxFlat.new()
	fill_box.bg_color = COLOR_SUCCESS_GREEN
	fill_box.set_corner_radius_all(int(UIKit.px(6.0)))
	_xp_fill = Panel.new()
	_xp_fill.add_theme_stylebox_override("panel", fill_box)
	_xp_fill.anchor_left = 0.0
	_xp_fill.anchor_top = 0.0
	_xp_fill.anchor_right = 0.0
	_xp_fill.anchor_bottom = 1.0
	_xp_fill.offset_left = 1.5
	_xp_fill.offset_top = 1.5
	_xp_fill.offset_right = 0.0
	_xp_fill.offset_bottom = -1.5
	_xp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(_xp_fill)
	return track


# =============================================================================
# Quest board
# =============================================================================

func _build_menu_panel(expand_vertical: bool) -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "MenuPanel"
	panel.add_theme_stylebox_override("panel", _card_box(
		COLOR_CARD, 22.0, 18.0, 12.0, 0.15))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", int(UIKit.px(16.0)))
	panel.add_child(box)

	# One obvious first action: the full-width green hero. The whole card is the
	# button, wired to the same village flow as before (_goto -> _open_village).
	box.add_child(_menu_row("AdventureMapButton", "PLAY",
		_journey_line(),
		ArtLibrary.UI_ICON_MAP, _goto.bind(MAP_SCENE), true))

	# The four secondary destinations in a 2x2 grid of equal pastel tiles. Same
	# node names and the same callbacks the old rows used; only the layout and
	# surfaces changed, so no destination can be lost in the redesign.
	var top_row: HBoxContainer = HBoxContainer.new()
	top_row.add_theme_constant_override("separation", int(UIKit.px(16.0)))
	top_row.add_child(_menu_tile("DailyTaskButton", "DAILY TASK",
		_daily_status_text(), ArtLibrary.UI_ICON_TASK, _open_daily_warmup,
		COLOR_TILE_DAILY))
	top_row.add_child(_menu_tile("ProgressButton", "MY PROGRESS", "",
		ArtLibrary.UI_ICON_PROGRESS, _goto.bind(PROGRESS_SCENE),
		COLOR_TILE_PROGRESS))
	box.add_child(top_row)

	var bottom_row: HBoxContainer = HBoxContainer.new()
	bottom_row.add_theme_constant_override("separation", int(UIKit.px(16.0)))
	bottom_row.add_child(_menu_tile("RewardsButton", "MY REWARDS", "",
		ArtLibrary.UI_ICON_REWARD, _toggle_rewards, COLOR_TILE_REWARD))
	bottom_row.add_child(_menu_tile("SettingsButton", "SETTINGS", "",
		ArtLibrary.UI_ICON_SETTINGS, _goto.bind(SETTINGS_SCENE),
		COLOR_TILE_SETTINGS))
	box.add_child(bottom_row)

	return panel


## The hero action card: a tall horizontal button with a large map icon on the left,
## the PLAY title and its one dynamic location line in the middle, and a chevron on
## the right. This is the first control a child should notice, so it is the only card
## at full menu width and the only green one. `primary` is kept in the signature
## for the existing call site; the hero is now its only caller. Title and location
## line are vertically centred as one block inside the unchanged card height.
func _menu_row(button_name: String, title: String, subtitle: String,
		icon: Texture2D, action: Callable, primary: bool) -> Button:
	var button: Button = Button.new()
	button.name = button_name
	button.custom_minimum_size = Vector2(0.0, maxf(UIKit.px(138.0), MIN_TOUCH_SCALED))
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_apply_card_styles(button, UITheme.COLOR_GREEN_PRIMARY, 22.0)

	var row: HBoxContainer = HBoxContainer.new()
	UIKit.full_rect(row)
	row.offset_left = UIKit.px(16.0)
	row.offset_right = -UIKit.px(16.0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(UIKit.px(14.0)))
	button.add_child(row)

	var glyph_size: float = maxf(UIKit.px(52.0), 18.0)
	var glyph: TextureRect = ArtLibrary.sprite(icon, Vector2(glyph_size, glyph_size))
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(glyph)

	var text_col: VBoxContainer = VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text_col.add_theme_constant_override("separation", int(UIKit.px(2.0)))
	row.add_child(text_col)

	var label: Label = UIKit.display_label(title, 32, UITheme.COLOR_TEXT_LIGHT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_color_override("font_outline_color", Color(0.12, 0.30, 0.14))
	label.add_theme_constant_override("outline_size", 2)
	text_col.add_child(label)
	if not subtitle.is_empty():
		var sub: Label = UIKit.body_medium_label(subtitle, 16, true)
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		sub.add_theme_color_override("font_color", UITheme.COLOR_TEXT_LIGHT)
		sub.clip_text = true
		sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text_col.add_child(sub)

	var chevron: Label = UIKit.display_label(">", 20, UITheme.COLOR_TEXT_LIGHT)
	chevron.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(chevron)

	button.pressed.connect(action)
	PressFeedback.attach(button, int(UIKit.px(22.0)))
	return button


## One secondary destination tile: icon over title (and the Daily status line when
## there is one), centred in a tall pastel card. The whole card is the button;
## every decorative child ignores the mouse so a tap anywhere lands on it.
func _menu_tile(button_name: String, title: String, subtitle: String,
		icon: Texture2D, action: Callable, fill: Color) -> Button:
	var button: Button = Button.new()
	button.name = button_name
	button.custom_minimum_size = Vector2(0.0, maxf(UIKit.px(110.0), MIN_TOUCH_SCALED))
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_apply_card_styles(button, fill, 20.0)

	var stack: VBoxContainer = VBoxContainer.new()
	UIKit.full_rect(stack)
	stack.offset_left = UIKit.px(10.0)
	stack.offset_right = -UIKit.px(10.0)
	stack.offset_top = UIKit.px(8.0)
	stack.offset_bottom = -UIKit.px(8.0)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", int(UIKit.px(4.0)))
	button.add_child(stack)

	var glyph_size: float = maxf(UIKit.px(42.0), 18.0)
	var glyph: TextureRect = ArtLibrary.sprite(icon, Vector2(glyph_size, glyph_size))
	glyph.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stack.add_child(glyph)

	var label: Label = UIKit.display_label(title, 20, UITheme.COLOR_TEXT_DARK)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_child(label)

	if not subtitle.is_empty():
		var sub: Label = UIKit.body_medium_label(subtitle, 12, true)
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.add_theme_color_override("font_color", COLOR_MUTED)
		sub.clip_text = true
		sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stack.add_child(sub)

	button.pressed.connect(action)
	PressFeedback.attach(button, int(UIKit.px(20.0)))
	return button


## Button states for the hero and tile cards, built locally so the shared hub
## styles (and every other screen using them) stay untouched. Hover lightens and
## pressed darkens with a smaller shadow; focus gets a thicker dark edge instead
## of the invisible empty focus box the text rows used.
func _apply_card_styles(button: Button, fill: Color, radius: float) -> void:
	var normal: StyleBoxFlat = StyleBoxFlat.new()
	normal.bg_color = fill
	normal.set_border_width_all(2)
	normal.border_color = COLOR_TILE_EDGE
	normal.set_corner_radius_all(int(UIKit.px(radius)))
	normal.content_margin_left = UIKit.px(14.0)
	normal.content_margin_right = UIKit.px(14.0)
	normal.content_margin_top = UIKit.px(10.0)
	normal.content_margin_bottom = UIKit.px(10.0)
	normal.shadow_color = Color(0.12, 0.08, 0.04, 0.18)
	normal.shadow_size = int(UIKit.px(6.0))
	normal.shadow_offset = Vector2(0.0, UIKit.px(3.0))

	var hover: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	hover.bg_color = fill.lightened(0.06)
	hover.shadow_size = int(UIKit.px(8.0))
	hover.shadow_offset = Vector2(0.0, UIKit.px(4.0))

	var pressed: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	pressed.bg_color = fill.darkened(0.10)
	pressed.shadow_size = int(UIKit.px(3.0))
	pressed.shadow_offset = Vector2(0.0, UIKit.px(1.0))

	var disabled: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	disabled.bg_color = fill.lerp(Color(0.85, 0.82, 0.75), 0.55)
	disabled.shadow_size = 0
	disabled.shadow_offset = Vector2.ZERO

	var focus: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	focus.set_border_width_all(3)
	focus.border_color = Color(0.224, 0.153, 0.098, 0.90)

	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover_pressed", pressed.duplicate())
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_stylebox_override("focus", focus)


func _daily_status_text() -> String:
	var target: String = _daily_target_location()
	if target == "home":
		return "Daily Word Warm-Up"
	if GameState.daily_completed(target):
		return "Completed - replay any time"
	if GameState.daily_requires_main(target) and not GameState.word_trail_completed(target):
		return "Finish the mission to unlock"
	return "Tap to play"


## The hero's one dynamic line, from the same progression reads the rest of the
## hub uses -- never a hardcoded destination. The completion message appears only
## when GameState.is_journey_complete() is genuinely true (final place finished);
## an empty current mission alone never implies completion. While the journey
## runs, the line names the real next place. Missing progression data degrades to
## no line at all, never to an invented place or an unearned completion claim.
func _journey_line() -> String:
	if GameState.is_journey_complete():
		return "ALL SESSIONS COMPLETED!"
	var progression: ProgressionService = GameState.progression()
	if progression == null:
		return ""
	var mission_id: String = GameState.current_mission_id()
	if not mission_id.is_empty():
		var entry: Location = progression.find(mission_id)
		if entry != null:
			return "Next destination: %s" % entry.display_name
	return ""


## Shared dashboard surface: warm cream, one 2px contour, one consistent rounded corner and
## one soft shadow. Lighter than the carved boards it replaces, so the 3D village still
## shows around it and the green action stays the strongest shape on screen.
func _card_box(fill: Color, radius: float, pad_h: float, pad_v: float,
		shadow_alpha: float) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = fill
	style.set_border_width_all(2)
	style.border_color = COLOR_CARD_EDGE
	style.set_corner_radius_all(int(UIKit.px(radius)))
	style.content_margin_left = UIKit.px(pad_h)
	style.content_margin_right = UIKit.px(pad_h)
	style.content_margin_top = UIKit.px(pad_v)
	style.content_margin_bottom = UIKit.px(pad_v)
	style.shadow_color = Color(0.12, 0.08, 0.04, shadow_alpha)
	style.shadow_size = int(UIKit.px(8.0))
	style.shadow_offset = Vector2(0.0, UIKit.px(3.0))
	return style


## The one obvious primary action. Green, the largest control on the screen, wired to the
## exact same village flow the Adventure Map button uses (prewarm, loading card, async
## load through SceneRouter).
func _build_continue_button() -> Button:
	var button: Button = Button.new()
	button.name = "ContinueAdventureButton"
	button.custom_minimum_size = Vector2(0.0, maxf(UIKit.px(88.0), MIN_TOUCH_SCALED))
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.set_meta("menu_id", "map")
	_apply_hub_button_styles(button, "primary")

	var center: CenterContainer = CenterContainer.new()
	UIKit.full_rect(center)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(center)
	var label: Label = UIKit.display_label(
		"ADVENTURE MAP", 23, UITheme.COLOR_TEXT_LIGHT)
	center.add_child(label)

	button.pressed.connect(_goto.bind(MAP_SCENE))
	PressFeedback.attach(button, int(UIKit.px(24.0)))
	return button


## The real next mission, centred directly beneath the main action. It is the single source
## for that line: GameState.current_mission_id() and the progression entry, or the completed
## journey message. No invented mission numbers.
func _build_mission_row() -> Control:
	var center: CenterContainer = CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UIKit.px(6.0)))
	center.add_child(row)
	var pin: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_ICON_MAP, Vector2(UIKit.px(19.0), UIKit.px(19.0)))
	pin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(pin)

	_mission_label = UIKit.body_medium_label("", 15, true)
	_mission_label.name = "MissionLabel"
	_mission_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_mission_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_mission_label.add_theme_color_override("font_color", COLOR_MUTED)
	row.add_child(_mission_label)
	return center


## Daily Task as a compact card nested inside the quest card: a pale sky surface, the
## calendar icon, the real status line and a small OPEN button.
##
## OPEN launches the EXISTING Daily Word Warm-Up through _open_daily_warmup() -- the same
## entry the Daily Warm-Up menu button uses (HomeWordCorner entry_view "daily"). It used to
## jump to InProgressScreen, which is journey progression (Day 1 of 8, mission list), not
## the Daily Task; the warm-up inside Word Corner is the project's one Daily Task
## implementation (its 10 questions, audio, feedback, scoring and the
## GameState.home_word_corner["daily"] completion record all stay untouched).
##
## The status line reads that same completion record, so returning here after finishing the
## warm-up shows the updated state. The coral notice appears only while the day's task is
## still waiting to be done.
func _build_task_strip() -> Control:
	var card: PanelContainer = PanelContainer.new()
	card.name = "DailyTaskCard"
	var card_style: StyleBoxFlat = StyleBoxFlat.new()
	card_style.bg_color = COLOR_TASK_CARD
	card_style.set_border_width_all(2)
	card_style.border_color = COLOR_TASK_EDGE
	card_style.set_corner_radius_all(int(UIKit.px(16.0)))
	card_style.content_margin_left = UIKit.px(12.0)
	card_style.content_margin_right = UIKit.px(12.0)
	card_style.content_margin_top = UIKit.px(8.0)
	card_style.content_margin_bottom = UIKit.px(8.0)
	card_style.shadow_color = Color(0.10, 0.14, 0.16, 0.08)
	card_style.shadow_size = int(UIKit.px(3.0))
	card_style.shadow_offset = Vector2(0.0, UIKit.px(1.0))
	card.add_theme_stylebox_override("panel", card_style)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UIKit.px(10.0)))
	card.add_child(row)

	var glyph: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_ICON_TASK, Vector2(UIKit.px(30.0), UIKit.px(30.0)))
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(glyph)

	var text: VBoxContainer = VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_theme_constant_override("separation", 0)
	row.add_child(text)

	var title: Label = UIKit.display_label(
		"%s DAILY TASK" % _daily_target_name().to_upper(), 14, UITheme.COLOR_TEXT_DARK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	text.add_child(title)

	var waiting: bool = not _daily_completed()
	var status_text: String = "Ready to play"
	if not waiting:
		status_text = "Completed today - %d/10" % _daily_correct_score()
	# A compact completion summary keeps earlier tasks visible without adding a second row,
	# which would push the hub's bottom navigation off a 720px-tall screen. The records
	# themselves are never discarded; each task can still be replayed from its destination.
	var available: Array[String] = GameState.available_daily_locations()
	if available.size() > 1:
		var done_count: int = 0
		for location_id: String in available:
			if GameState.daily_completed(location_id):
				done_count += 1
		status_text += "  -  %d/%d tasks done" % [done_count, available.size()]
	var sub: Label = UIKit.body_medium_label(status_text, 13, true)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	sub.add_theme_color_override("font_color", COLOR_MUTED)
	text.add_child(sub)

	var open: Button = _hub_icon_button(
		"DailyTaskButton", "OPEN", ArtLibrary.UI_ICON_TASK,
		_open_daily_warmup, 58.0, 104.0, 13, 20.0)
	if waiting:
		open.add_child(_pending_notice())
	row.add_child(open)
	return card


## The destination whose warm-up the one Daily Task card describes: the first available,
## uncompleted task, or the most advanced available one when all are done.
func _daily_target_location() -> String:
	return GameState.next_daily_location()


func _daily_target_name() -> String:
	return _location_name(_daily_target_location())


func _location_name(location_id: String) -> String:
	var entry: Location = GameState.progression().find(location_id)
	return entry.display_name if entry != null else location_id.capitalize()


## True once the Daily Task the card currently points at has been finished and recorded. Read
## from the save, never cached, so a fresh hub build after the activity shows current state.
func _daily_completed() -> bool:
	return GameState.daily_completed(_daily_target_location())


## The recorded score of the Daily Task the card points at (0 when not played yet).
func _daily_correct_score() -> int:
	return GameState.daily_correct(_daily_target_location())


## Compact icon+caption button used by the header's Adventure Map and the task card's OPEN.
## One implementation so both look and behave identically.
func _hub_icon_button(button_name: String, caption: String, icon: Texture2D,
		action: Callable, height: float = 88.0, width: float = 220.0,
		font_size: int = 15, icon_size: float = 30.0) -> Button:
	var button: Button = Button.new()
	button.name = button_name
	button.custom_minimum_size = Vector2(
		maxf(UIKit.px(width), 96.0), maxf(UIKit.px(height), MIN_TOUCH_SCALED))
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_apply_hub_button_styles(button, "secondary")

	var row: HBoxContainer = HBoxContainer.new()
	UIKit.full_rect(row)
	row.offset_left = UIKit.px(8.0)
	row.offset_right = -UIKit.px(8.0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(UIKit.px(6.0)))
	button.add_child(row)

	var glyph_size: float = maxf(UIKit.px(icon_size), 18.0)
	var glyph: TextureRect = ArtLibrary.sprite(icon, Vector2(glyph_size, glyph_size))
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(glyph)
	var label: Label = UIKit.display_label(caption, font_size, UITheme.COLOR_TEXT_DARK)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(label)

	button.pressed.connect(action)
	PressFeedback.attach(button, int(UIKit.px(20.0)))
	return button


## Three evenly spaced reference destinations in their own row beneath the quest card.
## Deliberately shorter and lighter than the green action, with body-weight captions so
## they read as navigation rather than as competing primary buttons.
func _build_utility_row() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "UtilityRow"
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(UIKit.px(10.0)))

	row.add_child(_build_tile("progress", "My Progress", ArtLibrary.UI_ICON_PROGRESS,
		_goto.bind(PROGRESS_SCENE)))
	row.add_child(_build_tile("reward", "My Rewards", ArtLibrary.UI_ICON_REWARD,
		_toggle_rewards))
	row.add_child(_build_tile("settings", "Settings", ArtLibrary.UI_ICON_SETTINGS,
		_goto.bind(SETTINGS_SCENE)))
	return row


## The Daily Word Warm-Up, as its own Main Menu entry. Secondary weight, like the reference
## tiles above it, so it never competes with CONTINUE ADVENTURE. Its caption spells the
## activity out in full because this is the only place it can be started from now.
func _build_daily_warmup_button() -> Button:
	var button: Button = _hub_icon_button(
		"DailyWarmUpButton", "DAILY WORD WARM-UP", ArtLibrary.UI_ICON_TASK,
		_open_daily_warmup, 60.0, 220.0, 15, 24.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.tooltip_text = "Play the Daily Word Warm-Up: listen and choose the correct word."
	return button


func _build_adventure_map_button() -> Button:
	var button: Button = _hub_icon_button(
		"AdventureMapButton", "ADVENTURE MAP", ArtLibrary.UI_ICON_MAP,
		_goto.bind(MAP_SCENE), 60.0, 232.0, 14, 24.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.tooltip_text = "Open the Adventure Map and walk to a destination."
	return button


## Opens the existing warm-up for whichever destination the card currently names. Home keeps
## its original Word Corner implementation; Road, Church and Store use their Word Trail
## screen. `entry_view`/`entry_location` are statics because SceneRouter replaces the whole
## scene and the new instance reads them in _ready(). They are put back if the transition is
## refused, so a stale request cannot leak into a later plain arrival.
func _open_daily_warmup() -> void:
	if SceneRouter.is_changing_scene():
		return
	var target: String = _daily_target_location()
	if target == "home":
		HomeWordCorner.entry_view = DAILY_WARMUP_VIEW
		if not SceneRouter.goto_scene(DAILY_WARMUP_SCENE):
			HomeWordCorner.entry_view = "hub"
		return
	WordTrailSession.entry_location = target
	WordTrailSession.entry_view = DAILY_WARMUP_VIEW
	if not SceneRouter.goto_scene(WORD_TRAIL_SCENE):
		WordTrailSession.entry_location = ""
		WordTrailSession.entry_view = "hub"


func _build_tile(id: String, label_text: String, icon: Texture2D, action: Callable) -> Button:
	var button: Button = Button.new()
	button.name = "%sTile" % id.capitalize()
	button.custom_minimum_size = Vector2(0.0, maxf(UIKit.px(60.0), MIN_TOUCH_SCALED))
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.set_meta("menu_id", id)
	_apply_hub_button_styles(button, "secondary")

	var margin: MarginContainer = MarginContainer.new()
	UIKit.full_rect(margin)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", int(UIKit.px(8.0)))
	margin.add_theme_constant_override("margin_right", int(UIKit.px(8.0)))
	margin.add_theme_constant_override("margin_top", int(UIKit.px(4.0)))
	margin.add_theme_constant_override("margin_bottom", int(UIKit.px(4.0)))
	button.add_child(margin)

	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(UIKit.px(6.0)))
	margin.add_child(row)

	var glyph: TextureRect = ArtLibrary.sprite(
		icon, Vector2(UIKit.px(24.0), UIKit.px(24.0)))
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(glyph)

	var label: Label = UIKit.body_medium_label(
		label_text, 14, true, true)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)

	button.pressed.connect(action)
	PressFeedback.attach(button, int(UIKit.px(20.0)))
	return button


func _apply_hub_button_styles(button: Button, kind: String) -> void:
	var styles: Dictionary = ArtLibrary.hub_button_styles(kind)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		if styles.has(state):
			button.add_theme_stylebox_override(state, styles[state])
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


## Small coral "!" notice inside the Daily Task OPEN button. Only built while the day's
## warm-up is still waiting to be done, and MOUSE_FILTER_IGNORE so it can never eat the
## tap meant for OPEN.
func _pending_notice() -> Panel:
	var badge: Panel = Panel.new()
	badge.name = "PendingNotice"
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	# Centred on the OPEN button's top-right corner: the dot reads as a notice without
	# covering the caption or the icon.
	badge.offset_left = -UIKit.px(12.0)
	badge.offset_top = -UIKit.px(6.0)
	badge.offset_right = UIKit.px(12.0)
	badge.offset_bottom = UIKit.px(18.0)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = COLOR_CORAL
	style.set_border_width_all(2)
	style.border_color = UITheme.COLOR_WOOD_DARKEST
	style.set_corner_radius_all(int(UIKit.px(12.0)))
	style.shadow_color = Color(0.10, 0.04, 0.02, 0.30)
	style.shadow_size = int(UIKit.px(2.0))
	style.shadow_offset = Vector2(0.0, UIKit.px(1.0))
	badge.add_theme_stylebox_override("panel", style)

	var mark: Label = UIKit.display_label("!", 14, UITheme.COLOR_TEXT_LIGHT)
	mark.set_anchors_preset(Control.PRESET_FULL_RECT)
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# The badge sits on top of the OPEN button. Ignoring the mouse everywhere in the badge
	# keeps a tap on the "!" going through to the button underneath.
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(mark)
	return badge


# =============================================================================
# Character showcase
# =============================================================================

## The selected character standing in the scene, echoing the two children on the title
## page. Decorative only: no input, no progression. It is a live 3D figure rather than a
## sprite (see _build_character_stage()), it is deliberately cardless so it reads as part
## of the menu rather than as a second framed panel, and it appears in every layout, so a
## narrow screen still shows the Boy or Girl the learner actually chose.
func _build_showcase() -> Control:
	var stage: Control = Control.new()
	stage.name = "CharacterShowcase"
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.custom_minimum_size = Vector2(0.0, UIKit.px(360.0))
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var stack: VBoxContainer = VBoxContainer.new()
	UIKit.full_rect(stack)
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", int(UIKit.px(8.0)))
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(stack)

	# The speech bubble sits ABOVE the figure in the stack, never over it, so it
	# can invite the learner in without covering the character's face.
	var bubble: PanelContainer = PanelContainer.new()
	bubble.name = "SpeechBubble"
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var bubble_box: StyleBoxFlat = StyleBoxFlat.new()
	bubble_box.bg_color = Color(1.0, 0.985, 0.950)
	bubble_box.set_border_width_all(2)
	bubble_box.border_color = COLOR_CARD_EDGE
	bubble_box.set_corner_radius_all(int(UIKit.px(18.0)))
	bubble_box.content_margin_left = UIKit.px(16.0)
	bubble_box.content_margin_right = UIKit.px(16.0)
	bubble_box.content_margin_top = UIKit.px(10.0)
	bubble_box.content_margin_bottom = UIKit.px(10.0)
	bubble_box.shadow_color = Color(0.12, 0.08, 0.04, 0.16)
	bubble_box.shadow_size = int(UIKit.px(5.0))
	bubble_box.shadow_offset = Vector2(0.0, UIKit.px(2.0))
	bubble.add_theme_stylebox_override("panel", bubble_box)
	stack.add_child(bubble)

	var hint: Label = UIKit.body_medium_label(
		"Explore the village and find new words!", 16)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_color", UITheme.COLOR_TEXT_DARK)
	hint.custom_minimum_size = Vector2(UIKit.px(260.0), 0.0)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.add_child(hint)

	_showcase_figure = TextureRect.new()
	_showcase_figure.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_showcase_figure.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_showcase_figure.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_showcase_figure.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_showcase_figure.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(_showcase_figure)
	_build_character_stage()
	return stage


## The showcase's live 3D figure.
##
## A second viewport, not a second world: it owns a tiny scene of its own -- one Player3D
## and one light -- so the character is framed exactly inside its panel at any window size
## while the village behind the menu still renders once, in the root viewport. `own_world_3d`
## is what stops that tiny scene drawing the village a second time, and `transparent_bg`
## lets the panel and the village show around the figure instead of a rectangle of sky. The
## figure is configured through the very function the village uses, so the cap, hair,
## backpack and colours are always the saved character choice.
func _build_character_stage() -> void:
	var viewport: SubViewport = SubViewport.new()
	viewport.name = "CharacterStage"
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	_character_viewport = viewport
	_showcase_figure.texture = viewport.get_texture()
	_showcase_figure.resized.connect(_layout_character_stage)

	var ambient: Environment = Environment.new()
	ambient.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambient.ambient_light_color = Color(0.74, 0.81, 0.90)
	ambient.ambient_light_energy = 0.55
	var world_environment: WorldEnvironment = WorldEnvironment.new()
	world_environment.environment = ambient
	viewport.add_child(world_environment)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	# The village's own key light and energy, so the figure reads as standing in the same
	# sunlight as the world behind it rather than as a differently lit cut-out.
	sun.rotation_degrees = Vector3(-52.0, -38.0, 0.0)
	sun.light_energy = 0.78
	sun.light_color = Color(1.0, 0.97, 0.9)
	# No shadow: this light exists only to shade the figure, and the ground plane that would
	# have received its cast shadow lives in the village, not in this transparent viewport.
	# A shadow here landed as an oversized smear to the figure's right.
	sun.shadow_enabled = false
	viewport.add_child(sun)

	var camera: Camera3D = Camera3D.new()
	camera.fov = 45.0
	camera.position = Vector3(0.0, 1.02, 2.95)
	camera.current = true
	viewport.add_child(camera)

	if not _defer_heavy_builds:
		# Synchronous path (headless tests): build the figure now.
		# Display figure, not a learner-controlled one: it idles in place exactly as the village's
		# NPCs do -- no steering, no gravity, no gait analysis -- so the idle clip keeps looping.
		var avatar: Player3D = Player3D.new()
		VillageWorld.configure_avatar(avatar, GameState.character_id)
		avatar.control_enabled = false
		avatar.face_movement = false
		avatar.simulate_physics = false
		avatar.analyze_gait = false
		viewport.add_child(avatar)
		avatar.position = Vector3.ZERO
		avatar.rotation.y = 0.0
	_layout_character_stage()


## Deferred showcase figure (windowed only): model build after the hub paints.
## Waits until two frame increments have passed — one more than the portrait's
## single yielded frame — so the two synchronous avatar builds never land in the
## same heavy frame (Phase 15A H2). A plain second `await process_frame` is not
## enough: back-to-back awaits can both resume inside one frame emission.
func _build_showcase_avatar() -> void:
	var target_frame: int = Engine.get_process_frames() + 2
	while Engine.get_process_frames() < target_frame:
		await get_tree().process_frame
	if not is_inside_tree() or _character_viewport == null or not is_instance_valid(_character_viewport):
		return
	var avatar: Player3D = Player3D.new()
	VillageWorld.configure_avatar(avatar, GameState.character_id)
	avatar.control_enabled = false
	avatar.face_movement = false
	avatar.simulate_physics = false
	avatar.analyze_gait = false
	_character_viewport.add_child(avatar)
	avatar.position = Vector3.ZERO
	avatar.rotation.y = 0.0
	_layout_character_stage()


## Sizes the stage viewport to the figure's real pixels. `get_screen_transform()` folds in the
## canvas stretch, so an 854x480 window renders the character at its physical size rather than
## at the logical canvas size the panel is laid out in. Capped so a 4K window cannot hand the
## figure a viewport larger than it needs to read, which is the one cost this screen adds to
## every frame.
func _layout_character_stage() -> void:
	if _character_viewport == null or _showcase_figure == null:
		return
	if _showcase_figure.size.x < 2.0 or _showcase_figure.size.y < 2.0:
		return
	var pixels: Rect2 = _showcase_figure.get_screen_transform() * _showcase_figure.get_global_rect()
	var wanted: Vector2 = pixels.size.abs()
	if wanted.x < 2.0 or wanted.y < 2.0:
		return
	var longest: float = maxf(wanted.x, wanted.y)
	if longest > 960.0:
		wanted *= 960.0 / longest
	_character_viewport.size = Vector2i(
		maxi(2, int(round(wanted.x))), maxi(2, int(round(wanted.y))))


# =============================================================================
# Rewards overlay
# =============================================================================

## Stars and per-place best ratings, both read from saved state. A scrim makes it clearly
## modal now that the controls behind it are denser than the old full-width rows.
##
## REBUILD (2026-11-07). The old popup was a narrow cream box with a plain centred list:
## a 130x64 CLOSE button dominated the header, every location name was centred with no
## artwork, the three stars were 14px specks, and eight single-line rows pushed School under
## the fold. This version keeps the same modal contract (same scrim, same `_toggle_rewards`,
## same data source) but replaces the body with a two-column collection: a gold total-stars
## band, an icon-and-status row per location and a scroll area that only scrolls when the
## content genuinely does not fit.
func _build_rewards_overlay() -> Control:
	var overlay: Control = Control.new()
	overlay.name = "RewardsOverlay"
	UIKit.full_rect(overlay)
	overlay.visible = false

	var scrim: ColorRect = ColorRect.new()
	scrim.color = Color(0.07, 0.04, 0.02, 0.46)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	scrim.gui_input.connect(_on_rewards_scrim_input)
	UIKit.full_rect(scrim)
	overlay.add_child(scrim)

	var center: CenterContainer = CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(center)
	overlay.add_child(center)

	var card: PanelContainer = PanelContainer.new()
	card.name = "RewardsCard"
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	# The same dashboard surface as the profile and quest cards, one step roomier because
	# this is a modal. 960px is wide enough for two balanced columns without touching the
	# 1280px safe margins; the content below is what actually sets the height.
	card.add_theme_stylebox_override("panel", _card_box(
		COLOR_CARD, 26.0, 26.0, 22.0, 0.30))
	card.custom_minimum_size = Vector2(UIKit.px(960.0), 0.0)
	center.add_child(card)

	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", int(UIKit.px(12.0)))
	card.add_child(box)

	box.add_child(_rewards_header())
	box.add_child(_rewards_summary())
	_rewards_empty_note = _rewards_empty_state()
	box.add_child(_rewards_empty_note)
	box.add_child(_rewards_collection())

	_refresh_rewards()
	return overlay


## Gold star emblem, title and subtitle on the left; a compact secondary-weight CLOSE on
## the right. The button is 104x56 like the hub's own tiles instead of the old 130x64
## primary-sized control, so it reads as a dismissal rather than a call to action.
func _rewards_header() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UIKit.px(12.0)))

	var emblem: PanelContainer = PanelContainer.new()
	var disc: StyleBoxFlat = StyleBoxFlat.new()
	disc.bg_color = REWARD_GOLD_SOFT
	disc.set_border_width_all(2)
	disc.border_color = REWARD_GOLD_EDGE
	disc.set_corner_radius_all(int(UIKit.px(27.0)))
	disc.content_margin_left = UIKit.px(8.0)
	disc.content_margin_right = UIKit.px(8.0)
	disc.content_margin_top = UIKit.px(8.0)
	disc.content_margin_bottom = UIKit.px(8.0)
	disc.shadow_color = Color(0.20, 0.13, 0.05, 0.16)
	disc.shadow_size = int(UIKit.px(5.0))
	disc.shadow_offset = Vector2(0.0, UIKit.px(2.0))
	emblem.add_theme_stylebox_override("panel", disc)
	emblem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(emblem)
	var emblem_star: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_STAR, Vector2(UIKit.px(36.0), UIKit.px(36.0)))
	emblem.add_child(emblem_star)

	var titles: VBoxContainer = VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	titles.add_theme_constant_override("separation", int(UIKit.px(1.0)))
	row.add_child(titles)

	var title: Label = UIKit.display_label("MY REWARDS", 28, UITheme.COLOR_TEXT_DARK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	titles.add_child(title)

	var subtitle: Label = UIKit.body_medium_label("Your learning achievements", 13, true)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	subtitle.add_theme_color_override("font_color", COLOR_MUTED)
	titles.add_child(subtitle)

	row.add_child(_rewards_close_button())
	return row


func _rewards_close_button() -> Button:
	var button: Button = Button.new()
	button.name = "RewardsCloseButton"
	button.text = "CLOSE"
	button.focus_mode = Control.FOCUS_ALL
	button.clip_text = false
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	# 104x56, floored at the hub's own minimum touch size like every other secondary
	# control here. Smaller than the old 130x64, and still comfortably tappable.
	button.custom_minimum_size = Vector2(
		maxf(UIKit.px(104.0), MIN_TOUCH_SCALED),
		maxf(UIKit.px(56.0), MIN_TOUCH_SCALED))
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_override("font", UIKit.font_display_face())
	button.add_theme_font_size_override("font_size", UIKit.sfont(15))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, UITheme.COLOR_TEXT_DARK)
	_apply_hub_button_styles(button, "secondary")
	button.pressed.connect(_toggle_rewards)
	PressFeedback.attach(button, int(UIKit.px(20.0)))
	return button


## The one loud number on the screen: the real saved star total from GameState.stars, in a
## soft gold band. "of 24 possible" is location_count x 3, and the right-hand figure is the
## real completed-location count, so the summary cannot flatter the profile.
func _rewards_summary() -> Control:
	var band: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = REWARD_GOLD_SOFT
	style.set_border_width_all(2)
	style.border_color = REWARD_GOLD_EDGE
	style.set_corner_radius_all(int(UIKit.px(18.0)))
	style.content_margin_left = UIKit.px(18.0)
	style.content_margin_right = UIKit.px(18.0)
	style.content_margin_top = UIKit.px(12.0)
	style.content_margin_bottom = UIKit.px(12.0)
	band.add_theme_stylebox_override("panel", style)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UIKit.px(12.0)))
	band.add_child(row)

	var star: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_STAR, Vector2(UIKit.px(54.0), UIKit.px(54.0)))
	star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(star)

	var numbers: VBoxContainer = VBoxContainer.new()
	numbers.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	numbers.add_theme_constant_override("separation", 0)
	row.add_child(numbers)

	var caption: Label = UIKit.display_label("TOTAL STARS", 12, REWARD_GOLD_INK)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	numbers.add_child(caption)

	var count_row: HBoxContainer = HBoxContainer.new()
	count_row.add_theme_constant_override("separation", int(UIKit.px(6.0)))
	numbers.add_child(count_row)
	_rewards_total_label = UIKit.display_label("0", 38, UITheme.COLOR_TEXT_DARK)
	_rewards_total_label.name = "RewardsTotalStars"
	_rewards_total_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	count_row.add_child(_rewards_total_label)
	var possible: Label = UIKit.body_medium_label(
		"of %d possible" % (GameState.location_count() * 3), 14, true)
	possible.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	possible.add_theme_color_override("font_color", COLOR_MUTED)
	count_row.add_child(possible)

	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)

	_rewards_places_label = UIKit.body_medium_label("", 14, true)
	_rewards_places_label.name = "RewardsPlaces"
	_rewards_places_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_rewards_places_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_rewards_places_label.add_theme_color_override("font_color", COLOR_MUTED)
	row.add_child(_rewards_places_label)
	return band


## Friendly zero-star state. Shown only when the saved total is 0, above the collection so
## the locations are still visible; the muted stars below tell the same truth.
func _rewards_empty_state() -> Control:
	var note: PanelContainer = PanelContainer.new()
	note.name = "RewardsEmptyState"
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.933, 0.968, 0.995)
	style.set_border_width_all(2)
	style.border_color = Color(0.55, 0.75, 0.90, 0.55)
	style.set_corner_radius_all(int(UIKit.px(14.0)))
	style.content_margin_left = UIKit.px(16.0)
	style.content_margin_right = UIKit.px(16.0)
	style.content_margin_top = UIKit.px(10.0)
	style.content_margin_bottom = UIKit.px(10.0)
	note.add_theme_stylebox_override("panel", style)
	note.visible = false

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UIKit.px(10.0)))
	note.add_child(row)

	var star: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_STAR, Vector2(UIKit.px(24.0), UIKit.px(24.0)))
	star.modulate = Color(1.0, 1.0, 1.0, 0.45)
	star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(star)

	var message: Label = UIKit.body_medium_label(
		"Your adventure is just beginning! Complete activities to earn stars.", 14, true)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(message)
	return note


## Two journey-ordered columns of four, inside a scroll area that keeps the popup inside a
## short landscape window. The scrollbar is styled to the flat palette rather than the
## retired wooden grabber.
func _rewards_collection() -> Control:
	var wrap: VBoxContainer = VBoxContainer.new()
	wrap.add_theme_constant_override("separation", int(UIKit.px(8.0)))

	var caption: Label = UIKit.display_label("LOCATION ACHIEVEMENTS", 12, COLOR_MUTED)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	wrap.add_child(caption)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "RewardsScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.custom_minimum_size = Vector2(0.0, UIKit.px(344.0))
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rewards_scrollbar(scroll)
	wrap.add_child(scroll)

	var columns: HBoxContainer = HBoxContainer.new()
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", int(UIKit.px(12.0)))
	scroll.add_child(columns)

	var left: VBoxContainer = _rewards_column()
	var right: VBoxContainer = _rewards_column()
	columns.add_child(left)
	columns.add_child(right)

	var entries: Array = GameState.progression().ordered_locations()
	var half: int = int(ceil(float(entries.size()) / 2.0))
	for index: int in entries.size():
		var entry: Location = entries[index] as Location
		if index < half:
			left.add_child(_rewards_row(entry))
		else:
			right.add_child(_rewards_row(entry))
	return wrap


func _rewards_column() -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(UIKit.px(9.0)))
	return column


## One location: artwork well, name and status on the left, the three-star rating on the
## right. Values are placeholders here; _refresh_rewards() fills them from saved state.
func _rewards_row(entry: Location) -> Control:
	var row: PanelContainer = PanelContainer.new()
	row.name = "Reward_%s" % entry.id
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var body: HBoxContainer = HBoxContainer.new()
	body.add_theme_constant_override("separation", int(UIKit.px(10.0)))
	row.add_child(body)

	var well: PanelContainer = PanelContainer.new()
	var well_style: StyleBoxFlat = StyleBoxFlat.new()
	well_style.bg_color = Color(1.0, 0.98, 0.94)
	well_style.set_border_width_all(1)
	well_style.border_color = Color(0.80, 0.72, 0.60, 0.55)
	well_style.set_corner_radius_all(int(UIKit.px(11.0)))
	well_style.content_margin_left = UIKit.px(5.0)
	well_style.content_margin_right = UIKit.px(5.0)
	well_style.content_margin_top = UIKit.px(5.0)
	well_style.content_margin_bottom = UIKit.px(5.0)
	well.add_theme_stylebox_override("panel", well_style)
	well.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	body.add_child(well)

	var icon: TextureRect = ArtLibrary.sprite(
		ArtLibrary.LOCATIONS.get(entry.id, ArtLibrary.UI_STAR) as Texture2D,
		Vector2(UIKit.px(36.0), UIKit.px(36.0)))
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	well.add_child(icon)

	var text: VBoxContainer = VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_theme_constant_override("separation", int(UIKit.px(2.0)))
	body.add_child(text)

	var name_label: Label = UIKit.body_medium_label(entry.display_name, 15, true)
	name_label.name = "Name"
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Never clipped: a long name such as "Libuacan Cold Spring" must read in full. The
	# column is measured to fit it, and this label is allowed to report its true width.
	name_label.clip_text = false
	text.add_child(name_label)

	var status: PanelContainer = PanelContainer.new()
	status.name = "Status"
	status.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(status)
	var status_label: Label = UIKit.display_label("", 10, UITheme.COLOR_TEXT_DARK)
	status_label.name = "StatusText"
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.custom_minimum_size = Vector2(UIKit.px(86.0), 0.0)
	status.add_child(status_label)

	var stars: HBoxContainer = HBoxContainer.new()
	stars.name = "Stars"
	stars.custom_minimum_size = Vector2(UIKit.px(70.0), 0.0)
	stars.alignment = BoxContainer.ALIGNMENT_CENTER
	stars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	body.add_child(stars)

	_rewards_rows.append({
		"id": entry.id,
		"row": row,
		"icon": icon,
		"status": status,
		"status_label": status_label,
		"stars": stars,
	})
	return row


## Flat, quiet scrollbar for the collection. The shared style_scrollbar() is deliberately
## wooden (it is used by screens still on that palette); this popup is not.
func _rewards_scrollbar(scroll: ScrollContainer) -> void:
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	var trough: StyleBoxFlat = StyleBoxFlat.new()
	trough.bg_color = Color(0.85, 0.79, 0.68, 0.35)
	trough.set_corner_radius_all(int(UIKit.px(5.0)))
	bar.add_theme_stylebox_override("scroll", trough)

	var thumb: StyleBoxFlat = StyleBoxFlat.new()
	thumb.bg_color = Color(0.62, 0.55, 0.44)
	thumb.set_corner_radius_all(int(UIKit.px(5.0)))
	bar.add_theme_stylebox_override("grabber", thumb)
	bar.add_theme_stylebox_override("scroll_focus", StyleBoxEmpty.new())

	var hot: StyleBoxFlat = thumb.duplicate() as StyleBoxFlat
	hot.bg_color = Color(0.48, 0.42, 0.33)
	bar.add_theme_stylebox_override("grabber_highlight", hot)
	bar.add_theme_stylebox_override("grabber_pressed", hot)


## Fills every live value from GameState: the star total, the completed-place count, the
## zero-star note, each row's surface, status chip, artwork tint and three-star rating.
## Called after building and again every time the popup opens.
func _refresh_rewards() -> void:
	if _rewards_total_label == null:
		return

	var total: int = GameState.stars
	_rewards_total_label.text = str(total)
	_rewards_places_label.text = "Places completed: %d of %d" % [
		GameState.completed_count(), maxi(GameState.location_count(), 1)]
	if _rewards_empty_note != null:
		_rewards_empty_note.visible = total <= 0

	for record: Dictionary in _rewards_rows:
		var location_id: String = str(record["id"])
		var earned: int = GameState.best_stars(location_id)
		var completed: bool = GameState.is_mission_completed(location_id)

		var row: PanelContainer = record["row"] as PanelContainer
		row.add_theme_stylebox_override("panel", _rewards_row_style(completed))

		var status: PanelContainer = record["status"] as PanelContainer
		status.add_theme_stylebox_override("panel", _rewards_status_style(completed, earned))
		var status_label: Label = record["status_label"] as Label
		# Three truthful states. A session that was finished but scored below the one-star
		# threshold is genuinely completed, yet must never be presented as an earned
		# achievement, so it gets its own plain "NO STARS YET" label instead of COMPLETED.
		if not completed:
			status_label.text = "NOT YET"
			status_label.add_theme_color_override("font_color", REWARD_MUTED_INK)
		elif earned <= 0:
			status_label.text = "NO STARS YET"
			status_label.add_theme_color_override("font_color", REWARD_MUTED_INK)
		else:
			status_label.text = "COMPLETED"
			status_label.add_theme_color_override("font_color", REWARD_DONE_INK)

		# Unplayed artwork recedes but stays identifiable; it is never hidden.
		var icon: TextureRect = record["icon"] as TextureRect
		icon.modulate = Color(1.0, 1.0, 1.0, 1.0) if completed \
			else Color(1.0, 1.0, 1.0, 0.62)

		# Rebuilt rather than recoloured so the exact filled/empty split is always the
		# rating UIKit.star_row() draws everywhere else in the game.
		var host: HBoxContainer = record["stars"] as HBoxContainer
		for child: Node in host.get_children():
			host.remove_child(child)
			child.queue_free()
		host.add_child(UIKit.star_row(earned, 3, 20))


func _rewards_row_style(completed: bool) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = REWARD_ROW_DONE_FILL if completed else REWARD_ROW_FILL
	style.set_border_width_all(1)
	style.border_color = REWARD_ROW_DONE_EDGE if completed else REWARD_ROW_EDGE
	style.set_corner_radius_all(int(UIKit.px(13.0)))
	style.content_margin_left = UIKit.px(10.0)
	style.content_margin_right = UIKit.px(10.0)
	style.content_margin_top = UIKit.px(9.0)
	style.content_margin_bottom = UIKit.px(9.0)
	return style


func _rewards_status_style(completed: bool, earned: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	if completed and earned > 0:
		style.bg_color = Color(0.855, 0.951, 0.855)
		style.border_color = Color(0.30, 0.58, 0.31, 0.65)
	elif completed:
		# Finished but unstarred: a warm neutral, never the success green.
		style.bg_color = Color(0.965, 0.929, 0.836)
		style.border_color = Color(0.72, 0.58, 0.30, 0.55)
	else:
		style.bg_color = Color(0.945, 0.925, 0.878)
		style.border_color = Color(0.66, 0.58, 0.47, 0.50)
	style.set_border_width_all(1)
	style.set_corner_radius_all(int(UIKit.px(7.0)))
	style.content_margin_left = UIKit.px(7.0)
	style.content_margin_right = UIKit.px(7.0)
	style.content_margin_top = UIKit.px(1.0)
	style.content_margin_bottom = UIKit.px(1.0)
	return style


func _on_rewards_scrim_input(event: InputEvent) -> void:
	var mouse: InputEventMouseButton = event as InputEventMouseButton
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	var released: bool = (mouse != null and not mouse.pressed \
		and mouse.button_index == MOUSE_BUTTON_LEFT) \
		or (touch != null and not touch.pressed)
	if released:
		_toggle_rewards()


## Change-guarded SubViewport update toggle for the hub's two small viewports (profile
## portrait + character stage). While a modal overlay (rewards or loading) covers the hub
## those viewports are invisible but would keep rendering their idle figures every frame;
## disable their updates until the overlay closes. Node processing continues while
## disabled, so the next drawn frame after reactivation is current; both viewports are
## idle-animated, so reactivation goes straight back to UPDATE_ALWAYS (never UPDATE_ONCE).
func _set_hub_viewports_active(active: bool) -> void:
	if _hub_viewports_active == active:
		return
	_hub_viewports_active = active
	var target: int = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	for viewport: SubViewport in [_profile_viewport, _character_viewport]:
		if viewport != null and is_instance_valid(viewport):
			viewport.render_target_update_mode = target


## True when no modal overlay is covering the hub's small viewports.
func _hub_viewports_should_be_active() -> bool:
	if _rewards_overlay != null and _rewards_overlay.visible:
		return false
	if _loading_overlay != null and _loading_overlay.visible:
		return false
	return true


func _toggle_rewards() -> void:
	if _rewards_overlay == null:
		return
	_rewards_overlay.visible = not _rewards_overlay.visible
	_set_hub_viewports_active(_hub_viewports_should_be_active())
	if not _rewards_overlay.visible:
		return
	# The hub can be re-entered after a session, but the overlay is built once; refresh on
	# every open so the stars and statuses are always the save's current values.
	_refresh_rewards()
	_rewards_overlay.modulate.a = 0.0
	var pop: Tween = create_tween()
	pop.tween_property(_rewards_overlay, "modulate:a", 1.0, 0.16)


# =============================================================================
# Data
# =============================================================================

## Reads every displayed value from GameState. Called once at _ready(); the hub has no other
## source of truth, so the board can never show a level or a counter the player has not
## actually earned.
func _refresh_profile() -> void:
	if _name_label == null:
		return

	# The stored name is shown as saved; only an EMPTY name falls back to a friendly
	# default, so a missing profile never renders as a bare initial or a blank gap.
	var stored_name: String = GameState.player_name.strip_edges()
	_name_label.text = stored_name if not stored_name.is_empty() else "Young Explorer"
	_level_label.text = "LEVEL %d" % GameState.level

	var target: int = maxi(GameState.experience_to_next_level, 1)
	var ratio: float = clampf(float(GameState.experience) / float(target), 0.0, 1.0)
	_xp_fill.anchor_right = ratio
	# A player who has earned any experience always sees a sliver of fill, so the bar never
	# looks broken next to the "3 / 200 XP" text beside it.
	if GameState.experience > 0:
		_xp_fill.anchor_right = maxf(ratio, 0.03)
	_xp_label.text = "%d / %d XP" % [GameState.experience, target]

	_star_label.text = str(GameState.stars)
	_heart_label.text = str(GameState.hearts)

	# The single source for the line under CONTINUE ADVENTURE: the real next mission from
	# the progression service, or the journey-complete message. Overall progress is NOT
	# repeated anywhere else on this screen -- the XP bar above is the only progress readout.
	if _mission_label != null:
		var mission_id: String = GameState.current_mission_id()
		if mission_id.is_empty():
			_mission_label.text = "All eight places are finished!"
		else:
			var entry: Location = GameState.progression().find(mission_id)
			if entry == null:
				_mission_label.text = "Your next adventure is ready!"
			else:
				_mission_label.text = "Day %d: %s" % [entry.day_index, entry.display_name]


# =============================================================================
# Behaviour
# =============================================================================

func _goto(scene_path: String) -> void:
	if scene_path == MAP_SCENE:
		_open_village()
		return
	SceneRouter.goto_scene(scene_path)


## The village needs a cold scene load, two model/resources libraries and a material
## batch before its first frame. Start that work while the learner is still reading the
## hub, so the primary Play action does not have to pay for it on the main thread. A short
## delay lets the hub paint its own first frame and start its fade-in first.
func _schedule_village_prewarm() -> void:
	if DisplayServer.get_name() == "headless" or Engine.is_editor_hint():
		return
	# A Timer child, not SceneTree.create_timer(): if the learner leaves the hub before
	# this fires, the timer is freed with the hub and the coroutine never resumes on a
	# dead node.
	var timer: Timer = Timer.new()
	timer.one_shot = true
	timer.wait_time = 0.2
	add_child(timer)
	timer.start()
	await timer.timeout
	if not is_inside_tree() or get_tree().current_scene != self:
		return
	if SceneRouter.is_changing_scene():
		return
	SceneRouter.prewarm_scene(MAP_SCENE)


func _open_village() -> void:
	if SceneRouter.is_changing_scene():
		return
	var already_ready: bool = SceneRouter.is_scene_prewarmed(MAP_SCENE)
	if not already_ready:
		_set_loading_visible(true)
	if SceneRouter.goto_scene_async(MAP_SCENE, _on_village_load_progress):
		return
	# The threaded loader is the fast path. If it cannot start at all, keep the button
	# working with the original synchronous router rather than leaving a dead screen.
	if not SceneRouter.goto_scene(MAP_SCENE):
		_set_loading_visible(false)


func _on_village_load_progress(ratio: float) -> void:
	if _loading_bar == null:
		return
	var percent: int = clampi(int(round(ratio * 100.0)), 0, 100)
	_loading_bar.value = percent
	if _loading_percent != null:
		_loading_percent.text = "%d%%" % percent
	if _loading_status != null:
		# Stage bands mirror SceneRouter's weights (resources 0-40, activation
		# to 50, destination build to 90, first frames to 100).
		if percent >= 100:
			_loading_status.text = "Opening the gate..."
		elif percent >= 85:
			_loading_status.text = "Finalizing your world..."
		elif percent >= 40:
			_loading_status.text = "Preparing your village..."
		else:
			_loading_status.text = "Loading game resources..."


func _on_scene_change_failed(path: String) -> void:
	if path == MAP_SCENE:
		_set_loading_visible(false)


func _set_loading_visible(is_visible: bool) -> void:
	if _loading_overlay == null:
		return
	_loading_overlay.visible = is_visible
	_set_hub_viewports_active(_hub_viewports_should_be_active())
	if not is_visible:
		return
	_loading_overlay.move_to_front()
	if _loading_bar != null:
		_loading_bar.value = 4
	if _loading_percent != null:
		_loading_percent.text = "4%"
	if _loading_status != null:
		_loading_status.text = "Packing your adventure..."


## Parchment loading card in the same illustrated language as the rest of the hub. It is
## deliberately built once and hidden: constructing it on the Play press would add layout
## work to the exact frame this change is trying to make cheaper.
func _build_loading_overlay() -> Control:
	var overlay: Control = Control.new()
	overlay.name = "VillageLoadingOverlay"
	overlay.visible = false
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.z_index = 100
	UIKit.full_rect(overlay)

	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.06, 0.04, 0.02, 0.58)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(dim)
	overlay.add_child(dim)

	var center: CenterContainer = CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(center)
	overlay.add_child(center)

	var panel: PanelContainer = UIKit.panel(true)
	panel.name = "LoadingCard"
	panel.custom_minimum_size = Vector2(UIKit.px(560.0), UIKit.px(300.0))
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(panel)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", int(UIKit.px(36.0)))
	margin.add_theme_constant_override("margin_right", int(UIKit.px(36.0)))
	margin.add_theme_constant_override("margin_top", int(UIKit.px(30.0)))
	margin.add_theme_constant_override("margin_bottom", int(UIKit.px(30.0)))
	panel.add_child(margin)

	var column: VBoxContainer = VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", int(UIKit.px(14.0)))
	margin.add_child(column)

	var title: Label = UIKit.display_label(
		"OPENING THE VILLAGE", 32, UITheme.COLOR_TEXT_DARK, true)
	title.custom_minimum_size = Vector2(UIKit.px(480.0), 0.0)
	column.add_child(title)

	_loading_status = UIKit.body_medium_label(
		"Packing your adventure...", 22, true, true)
	_loading_status.custom_minimum_size = Vector2(UIKit.px(480.0), 0.0)
	column.add_child(_loading_status)

	var theme: UITheme = UITheme.new()
	_loading_bar = ProgressBar.new()
	_loading_bar.name = "LoadProgress"
	_loading_bar.min_value = 0
	_loading_bar.max_value = 100
	_loading_bar.value = 4
	_loading_bar.show_percentage = false
	_loading_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loading_bar.custom_minimum_size = Vector2(0.0, UIKit.px(28.0))
	_loading_bar.add_theme_stylebox_override("background", theme.stylebox_progress_bg)
	_loading_bar.add_theme_stylebox_override("fill", theme.stylebox_progress_fill)
	column.add_child(_loading_bar)

	_loading_percent = UIKit.body_medium_label("4%", 20, true)
	column.add_child(_loading_percent)
	return overlay


## The page fades up once so arriving from Character Select feels like turning a page.
func _animate_in() -> void:
	if _profile_panel == null:
		return
	for node: Control in [_profile_panel, _menu_panel]:
		if node == null:
			continue
		node.modulate.a = 0.0
		var fade: Tween = create_tween()
		fade.tween_property(node, "modulate:a", 1.0, 0.22)
	if _showcase_figure != null:
		_showcase_figure.modulate.a = 0.0
		var rise: Tween = create_tween()
		rise.tween_property(_showcase_figure, "modulate:a", 1.0, 0.32)
