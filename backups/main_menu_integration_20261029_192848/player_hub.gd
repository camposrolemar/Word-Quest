extends Control
## Player Hub: the menu between Character Select and the village.
##
## The screen is composed to read as the next page of the title illustration rather than as
## a dashboard: the school backdrop, one carved banner, a compact profile board and a
## storybook quest board holding the five destinations. On wider screens the selected
## character stands in the scene beside a real journey summary; on short or portrait
## screens the same controls collapse into one scrollable column instead of being squeezed.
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
const IN_PROGRESS_SCENE: String = "res://scenes/ui/InProgressScreen.tscn"
const SETTINGS_SCENE: String = "res://scenes/ui/SettingsScreen.tscn"

## Below this real window width the two-column composition stops leaving each column enough
## room for its content, so the hub switches to a single scrollable column. 1050 is the
## point where the quest board would start forcing its action labels to wrap.
const COMPACT_WIDTH: float = 1050.0
const MIN_TOUCH_SCALED: float = 56.0

var _wide_layout: bool = false
var _portrait_layout: bool = false
var _profile_panel: Control = null
var _menu_panel: Control = null
var _avatar_portrait: TextureRect = null
var _name_label: Label = null
var _level_label: Label = null
var _xp_fill: Panel = null
var _xp_label: Label = null
var _star_label: Label = null
var _heart_label: Label = null
var _journey_bar: ProgressBar = null
var _journey_percent: Label = null
var _journey_summary: Label = null
var _journey_next: Label = null
var _showcase_figure: TextureRect = null
## The illustrated school art: the hub's first frame, and its fallback if the live village
## behind it cannot be built.
var _backdrop_art: TextureRect = null
## The shared VillageWorld instance rendered behind the menu. Scenery only -- see the
## hub_mode contract in village_world.gd.
var _world_backdrop: Node3D = null
## Off-screen viewport holding the showcase figure's little 3D scene.
var _character_viewport: SubViewport = null
## Shared feathered alpha map for the showcase's grass patch.
static var _ground_patch_cache: ImageTexture = null
var _rewards_overlay: Control = null
var _loading_overlay: Control = null
var _loading_bar: ProgressBar = null
var _loading_status: Label = null
var _loading_percent: Label = null


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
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
	_schedule_village_prewarm()
	_start_village_backdrop()


## The real 3D village behind everything, with the school illustration kept as the first
## frame and as the fallback. The illustration paints while the hub's own UI comes up and
## dissolves once the live village is in the tree: 3D always renders behind 2D in the root
## viewport, so layering them costs no extra render target. The soft vignette stays because
## it keeps the centre bright while giving the cream boards contrast at the edges of
## whatever happens to be behind them.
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


## Builds the live village behind the menu, after this screen's own first frame has painted.
##
## Instantiating the world is roughly a second of main-thread work, so paying it inside
## _ready() would delay every arrival at the hub: from Character Select, from the title, and
## from each return out of the village. A one-shot Timer *child* rather than a scene-tree
## timer means leaving the hub inside that window frees the coroutine with it, exactly as the
## village prewarm above does.
func _start_village_backdrop() -> void:
	if DisplayServer.get_name() == "headless" or Engine.is_editor_hint():
		# Nothing renders headlessly, so a 3D backdrop would only add the world's full build
		# cost to every layout test that instantiates this screen.
		return
	var timer: Timer = Timer.new()
	timer.one_shot = true
	timer.wait_time = 0.05
	add_child(timer)
	timer.start()
	await timer.timeout
	if not is_inside_tree():
		return
	if SceneRouter.is_changing_scene():
		return
	_build_village_backdrop()


## Instances the shared VillageWorld scene as the hub's backdrop.
##
## This is the same scene the Adventure Map loads -- not a second village: the world is
## switched to its documented `hub_mode`, which builds the terrain, lighting, road,
## buildings, trees, props and NPCs while skipping the avatar, HUD, markers, activity
## overlay and input. The scene's own Player node is freed before the tree is entered, so
## its model is never constructed twice and the hub ends up holding exactly one live
## character: the showcase figure below.
func _build_village_backdrop() -> void:
	var packed: PackedScene = ResourceLoader.load(MAP_SCENE) as PackedScene
	if packed == null:
		push_warning("PlayerHub: '%s' failed to load; keeping the illustrated backdrop." % MAP_SCENE)
		return
	var world: Node = packed.instantiate()
	if world == null:
		push_warning("PlayerHub: '%s' failed to instantiate; keeping the illustrated backdrop." % MAP_SCENE)
		return
	if not (world is Node3D):
		push_warning("PlayerHub: '%s' is not a Node3D world; keeping the illustrated backdrop." % MAP_SCENE)
		world.free()
		return
	var avatar: Node = world.get_node_or_null("Player")
	if avatar != null:
		avatar.free()
	world.set("hub_mode", true)
	_world_backdrop = world as Node3D
	add_child(_world_backdrop)
	# The illustration was this screen's first frame; dissolve it over the village that is
	# now behind it so the background arrives rather than cuts.
	if _backdrop_art != null:
		var fade: Tween = create_tween()
		fade.tween_property(_backdrop_art, "modulate:a", 0.0, 0.4)
		fade.tween_callback(_backdrop_art.hide)


# =============================================================================
# Header and navigation
# =============================================================================

func _build_header() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UIKit.px(14.0)))

	var home_size: float = maxf(UIKit.px(72.0), MIN_TOUCH_SCALED)
	row.custom_minimum_size = Vector2(0.0, maxf(home_size, maxf(UIKit.px(76.0), 58.0)))
	row.add_child(_build_home_button(home_size))

	var sign_panel: PanelContainer = PanelContainer.new()
	var sign_box: StyleBoxTexture = ArtLibrary.banner_sign_box()
	sign_box.content_margin_left = maxf(UIKit.px(52.0), 38.0)
	sign_box.content_margin_right = maxf(UIKit.px(52.0), 38.0)
	sign_box.content_margin_top = UIKit.px(4.0)
	sign_box.content_margin_bottom = UIKit.px(4.0)
	sign_panel.add_theme_stylebox_override("panel", sign_box)
	sign_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sign_panel.custom_minimum_size = Vector2(0.0, maxf(UIKit.px(76.0), 58.0))
	row.add_child(sign_panel)

	var content: HBoxContainer = HBoxContainer.new()
	content.add_theme_constant_override("separation", int(UIKit.px(10.0)))
	sign_panel.add_child(content)

	var left_sprig: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_FOLIAGE, Vector2(UIKit.px(62.0), UIKit.px(31.0)))
	left_sprig.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	content.add_child(left_sprig)

	var text: VBoxContainer = VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_theme_constant_override("separation", 0)
	content.add_child(text)

	var title: Label = UIKit.display_label(
		"ADVENTURE HUB", 26, UITheme.COLOR_TEXT_LIGHT)
	title.custom_minimum_size = Vector2(0.0, UIKit.px(30.0))
	text.add_child(title)

	var subtitle: Label = UIKit.body_medium_label(
		"Choose your next quest", 12, false)
	subtitle.custom_minimum_size = Vector2(0.0, UIKit.px(16.0))
	text.add_child(subtitle)

	var right_sprig: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_FOLIAGE, Vector2(UIKit.px(62.0), UIKit.px(31.0)))
	right_sprig.flip_h = true
	right_sprig.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	content.add_child(right_sprig)
	return row


## The reference hub's top-left house badge. Returns to the title screen, which is the
## project's main menu and the existing destination for "leave the adventure".
func _build_home_button(diameter: float) -> Button:
	var home: Button = Button.new()
	home.name = "HomeButton"
	home.custom_minimum_size = Vector2(diameter, diameter)
	home.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	home.focus_mode = Control.FOCUS_NONE
	home.icon = ArtLibrary.UI_ICON_HOME
	home.expand_icon = true
	home.add_theme_constant_override("icon_max_width", int(diameter * 0.74))
	home.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	# StyleBoxFlat rather than a 9-sliced plank: the shared button art carries a 58px
	# slice, which makes its stylebox minimum 136px square and far too large for a corner
	# badge. A flat rounded box has no slice minimum, so it hugs the icon exactly.
	var rest: StyleBoxFlat = _home_badge_box(Color(1.0, 0.97, 0.86))
	var sink: StyleBoxFlat = _home_badge_box(Color(0.88, 0.84, 0.74))
	sink.content_margin_top = UIKit.px(5.0)
	sink.content_margin_bottom = UIKit.px(2.0)
	home.add_theme_stylebox_override("normal", rest)
	home.add_theme_stylebox_override("hover", _home_badge_box(Color(1.0, 0.99, 0.92)))
	home.add_theme_stylebox_override("pressed", sink)
	home.add_theme_stylebox_override("hover_pressed", sink)
	home.add_theme_stylebox_override("disabled", rest)
	home.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	home.tooltip_text = "Back to the title screen"
	home.pressed.connect(_goto.bind(TITLE_SCENE))
	PressFeedback.attach(home, int(UIKit.px(20.0)))
	return home


func _home_badge_box(fill: Color) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.set_border_width_all(4)
	box.border_color = UITheme.COLOR_WOOD_DARK
	box.set_corner_radius_all(int(UIKit.px(20.0)))
	box.content_margin_top = UIKit.px(6.0)
	box.content_margin_bottom = UIKit.px(6.0)
	box.content_margin_left = UIKit.px(6.0)
	box.content_margin_right = UIKit.px(6.0)
	box.shadow_color = Color(0.10, 0.06, 0.02, 0.30)
	box.shadow_size = int(UIKit.px(5.0))
	box.shadow_offset = Vector2(0.0, UIKit.px(3.0))
	return box


# =============================================================================
# Composition
# =============================================================================

## Wide landscape: the quest board and profile on the left, the selected character and a
## real journey summary on the right. This is the composition that mirrors the title page.
func _build_wide_body() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", int(UIKit.px(18.0)))

	var left: VBoxContainer = VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.08
	left.add_theme_constant_override("separation", int(UIKit.px(12.0)))
	row.add_child(left)

	_profile_panel = _build_profile_panel()
	left.add_child(_profile_panel)
	_menu_panel = _build_menu_panel(true)
	left.add_child(_menu_panel)

	var right: VBoxContainer = VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 0.92
	right.add_theme_constant_override("separation", int(UIKit.px(12.0)))
	row.add_child(right)

	right.add_child(_build_journey_card())
	right.add_child(_build_showcase())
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
	if _portrait_layout:
		# A tall viewport would otherwise stop after the buttons and leave the lower half of
		# the screen empty. Reuse the same real journey card so the portrait page still reads
		# as the hub rather than a cropped desktop screen.
		stack.add_child(_build_journey_card())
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

func _build_profile_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", ArtLibrary.hub_panel_box())
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	panel.custom_minimum_size = Vector2(0.0, UIKit.px(150.0))

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UIKit.px(14.0)))
	panel.add_child(row)
	row.add_child(_build_portrait())

	var text: VBoxContainer = VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_theme_constant_override("separation", int(UIKit.px(4.0)))
	row.add_child(text)

	_name_label = UIKit.display_label("", 25, UITheme.COLOR_TEXT_DARK)
	_name_label.custom_minimum_size = Vector2(0.0, UIKit.px(30.0))
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	text.add_child(_name_label)

	var meta: HBoxContainer = HBoxContainer.new()
	meta.add_theme_constant_override("separation", int(UIKit.px(7.0)))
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

	text.add_child(_build_xp_bar())
	return panel


## Circular portrait in the project's blue avatar rim. Decorative only, so it can never
## intercept a tap meant for a menu control.
func _build_portrait() -> Control:
	var slot: Control = Control.new()
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var diameter: Vector2 = Vector2(UIKit.px(96.0), UIKit.px(96.0))
	slot.custom_minimum_size = diameter

	var frame: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_AVATAR_FRAME, diameter)
	slot.add_child(frame)

	var opening: float = diameter.x * 0.75
	_avatar_portrait = TextureRect.new()
	_avatar_portrait.texture = ArtLibrary.portrait(GameState.character_id)
	_avatar_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_avatar_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_avatar_portrait.position = Vector2(diameter.x * 0.125, diameter.y * 0.125)
	_avatar_portrait.size = Vector2(opening, opening)
	_avatar_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(_avatar_portrait)
	return slot


## Green level pill. The number is filled by _refresh_profile() from GameState.level.
func _level_chip() -> PanelContainer:
	var chip: PanelContainer = PanelContainer.new()
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = UITheme.COLOR_GREEN_PRIMARY
	box.set_border_width_all(3)
	box.border_color = UITheme.COLOR_WOOD_DARK
	box.set_corner_radius_all(int(UIKit.px(11.0)))
	box.content_margin_left = UIKit.px(9.0)
	box.content_margin_right = UIKit.px(10.0)
	box.content_margin_top = UIKit.px(2.0)
	box.content_margin_bottom = UIKit.px(3.0)
	box.shadow_color = Color(0.10, 0.06, 0.02, 0.22)
	box.shadow_size = int(UIKit.px(3.0))
	box.shadow_offset = Vector2(0.0, UIKit.px(2.0))
	chip.add_theme_stylebox_override("panel", box)
	chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var label: Label = UIKit.display_label("", 13, UITheme.COLOR_TEXT_LIGHT)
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
	box.set_border_width_all(3)
	box.border_color = UITheme.COLOR_WOOD_DARK
	box.set_corner_radius_all(int(UIKit.px(11.0)))
	box.content_margin_left = UIKit.px(7.0)
	box.content_margin_right = UIKit.px(10.0)
	box.content_margin_top = UIKit.px(2.0)
	box.content_margin_bottom = UIKit.px(3.0)
	chip.add_theme_stylebox_override("panel", box)
	chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UIKit.px(5.0)))
	chip.add_child(row)
	row.add_child(ArtLibrary.sprite(icon, Vector2(UIKit.px(20.0), UIKit.px(20.0))))

	var value: Label = UIKit.display_label("0", 15, UITheme.COLOR_TEXT_DARK)
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(value)
	chip.set_meta("value_label", value)
	return chip


## Experience bar. A Panel track with an anchored fill keeps a real ratio at any size and
## avoids the engine's default ProgressBar chrome.
func _build_xp_bar() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UIKit.px(8.0)))

	var track: Panel = Panel.new()
	var track_box: StyleBoxFlat = StyleBoxFlat.new()
	track_box.bg_color = Color(0.99, 0.95, 0.86)
	track_box.set_border_width_all(3)
	track_box.border_color = UITheme.COLOR_WOOD_DARK
	track_box.set_corner_radius_all(int(UIKit.px(10.0)))
	track.add_theme_stylebox_override("panel", track_box)
	track.custom_minimum_size = Vector2(0.0, UIKit.px(18.0))
	track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(track)

	var fill_box: StyleBoxFlat = StyleBoxFlat.new()
	fill_box.bg_color = Color(0.24, 0.64, 0.28)
	fill_box.set_corner_radius_all(int(UIKit.px(7.0)))
	_xp_fill = Panel.new()
	_xp_fill.add_theme_stylebox_override("panel", fill_box)
	_xp_fill.anchor_left = 0.0
	_xp_fill.anchor_top = 0.0
	_xp_fill.anchor_right = 0.0
	_xp_fill.anchor_bottom = 1.0
	_xp_fill.offset_left = 2.0
	_xp_fill.offset_top = 2.0
	_xp_fill.offset_right = 0.0
	_xp_fill.offset_bottom = -2.0
	_xp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(_xp_fill)

	_xp_label = UIKit.body_medium_label("", 11, true)
	_xp_label.custom_minimum_size = Vector2(UIKit.px(108.0), 0.0)
	_xp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# Centre rather than right-align: at 1280 the right-aligned line's final glyph and its
	# outline landed on the profile board's painted contour. Centring keeps clear space on
	# both ends of the readout at every window size.
	_xp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(_xp_label)
	return row


# =============================================================================
# Quest board
# =============================================================================

func _build_menu_panel(expand_vertical: bool) -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "QuestBoard"
	var board: StyleBoxTexture = ArtLibrary.card_box().duplicate() as StyleBoxTexture
	# parchment_panel.svg draws its inner contour about 29px in. Padding below that put the
	# "WHERE TO NEXT?" icon and the footer hint on top of the painted frame at 1280 and 854.
	board.content_margin_left = 40.0
	board.content_margin_right = 40.0
	board.content_margin_top = 34.0
	board.content_margin_bottom = 34.0
	panel.add_theme_stylebox_override("panel", board)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL if expand_vertical else Control.SIZE_SHRINK_BEGIN

	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", int(UIKit.px(7.0)))
	panel.add_child(box)

	box.add_child(_menu_heading())

	var primary: Button = _build_action_button(
		"map", "Adventure Map", _map_subtitle(), ArtLibrary.UI_ICON_MAP,
		true, 88.0, false, _goto.bind(MAP_SCENE))
	box.add_child(primary)

	var pending: bool = not GameState.current_mission_id().is_empty()
	var task_subtitle: String = "1 mission waiting" if pending else "All caught up!"
	var task: Button = _build_action_button(
		"task", "Daily Task", task_subtitle, ArtLibrary.UI_ICON_TASK,
		false, 78.0, pending, _goto.bind(IN_PROGRESS_SCENE))
	box.add_child(task)

	box.add_child(_build_utility_row())

	if expand_vertical:
		# Keeps the hint at the foot of the board while the buttons stay grouped under the
		# heading, instead of stretching each row into a different height.
		var tail: Control = Control.new()
		tail.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(tail)

	var hint: Label = UIKit.body_regular_label(
		"New places unlock as you finish a mission.", 12, true)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hint.add_theme_color_override("font_color", UITheme.COLOR_WOOD_MEDIUM)
	box.add_child(hint)
	return panel


func _menu_heading() -> Control:
	var wrap: VBoxContainer = VBoxContainer.new()
	wrap.add_theme_constant_override("separation", int(UIKit.px(4.0)))

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UIKit.px(8.0)))
	wrap.add_child(row)

	var badge: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_ICON_MAP, Vector2(UIKit.px(22.0), UIKit.px(22.0)))
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(badge)

	var label: Label = UIKit.display_label(
		"WHERE TO NEXT?", 18, UITheme.COLOR_TEXT_DARK)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)

	var rule: ColorRect = ColorRect.new()
	rule.color = UITheme.COLOR_PARCHMENT_SHADE
	rule.custom_minimum_size = Vector2(0.0, UIKit.px(2.0))
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(rule)
	return wrap


## One large action row with an illustrated icon, a title, a real status line and a chevron.
## The button owns the painted 9-slice face; the content is a MOUSE_FILTER_IGNORE child so
## the whole row stays one tap target.
func _build_action_button(id: String, title: String, subtitle: String, icon: Texture2D,
		primary: bool, height: float, show_badge: bool, action: Callable) -> Button:
	var button: Button = Button.new()
	button.name = "%sButton" % id.capitalize()
	button.custom_minimum_size = Vector2(0.0, maxf(UIKit.px(height), MIN_TOUCH_SCALED))
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.set_meta("menu_id", id)
	_apply_hub_button_styles(button, "primary" if primary else "secondary")

	var margin: MarginContainer = MarginContainer.new()
	UIKit.full_rect(margin)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", int(UIKit.px(28.0)))
	margin.add_theme_constant_override("margin_right", int(UIKit.px(24.0)))
	margin.add_theme_constant_override("margin_top", int(UIKit.px(6.0)))
	margin.add_theme_constant_override("margin_bottom", int(UIKit.px(6.0)))
	button.add_child(margin)

	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", int(UIKit.px(12.0)))
	margin.add_child(row)

	var icon_size: Vector2 = Vector2(UIKit.px(46.0), UIKit.px(46.0)) if primary \
		else Vector2(UIKit.px(40.0), UIKit.px(40.0))
	var glyph: TextureRect = ArtLibrary.sprite(icon, icon_size)
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(glyph)

	var text: VBoxContainer = VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_theme_constant_override("separation", 0)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text)

	var ink: Color = UITheme.COLOR_TEXT_LIGHT if primary else UITheme.COLOR_TEXT_DARK
	var title_label: Label = UIKit.display_label(title, 22, ink)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title_label.custom_minimum_size = Vector2(0.0, UIKit.px(26.0))
	text.add_child(title_label)

	var sub_label: Label = UIKit.body_medium_label(subtitle, 12, not primary)
	sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	sub_label.add_theme_color_override("font_color",
		Color(0.93, 1.0, 0.88) if primary else UITheme.COLOR_TEXT_MUTED)
	text.add_child(sub_label)
	if primary:
		# body_medium_label() adds a dark outline for light text; on the green face the warm
		# cream outline reads softer than the near-black one used over sky.
		sub_label.add_theme_color_override("font_outline_color", Color(0.16, 0.32, 0.10, 0.85))

	var chevron: Label = UIKit.display_label(">", 22, ink)
	chevron.custom_minimum_size = Vector2(UIKit.px(16.0), 0.0)
	chevron.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(chevron)

	if show_badge:
		button.add_child(_pending_notice())
	button.pressed.connect(action)
	PressFeedback.attach(button, int(UIKit.px(24.0)))
	return button


## Three compact utility destinations under the two primary rows. They are deliberately
## smaller than the action rows: Adventure Map is the one clear next step, while these are
## reference screens a learner dips into.
func _build_utility_row() -> Control:
	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", int(UIKit.px(9.0)))
	grid.add_theme_constant_override("v_separation", int(UIKit.px(8.0)))

	grid.add_child(_build_tile("progress", "My Progress", ArtLibrary.UI_ICON_PROGRESS,
		_goto.bind(PROGRESS_SCENE)))
	grid.add_child(_build_tile("reward", "My Rewards", ArtLibrary.UI_ICON_REWARD,
		_toggle_rewards))
	grid.add_child(_build_tile("settings", "Settings", ArtLibrary.UI_ICON_SETTINGS,
		_goto.bind(SETTINGS_SCENE)))
	return grid


func _build_tile(id: String, label_text: String, icon: Texture2D, action: Callable) -> Button:
	var button: Button = Button.new()
	button.name = "%sTile" % id.capitalize()
	button.custom_minimum_size = Vector2(0.0, maxf(UIKit.px(92.0), MIN_TOUCH_SCALED))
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
	margin.add_theme_constant_override("margin_top", int(UIKit.px(6.0)))
	margin.add_theme_constant_override("margin_bottom", int(UIKit.px(6.0)))
	button.add_child(margin)

	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", int(UIKit.px(2.0)))
	margin.add_child(column)

	var glyph: TextureRect = ArtLibrary.sprite(
		icon, Vector2(UIKit.px(36.0), UIKit.px(36.0)))
	glyph.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(glyph)

	var label: Label = UIKit.display_label(
		label_text, 15, UITheme.COLOR_TEXT_DARK)
	label.custom_minimum_size = Vector2(0.0, UIKit.px(18.0))
	column.add_child(label)

	button.pressed.connect(action)
	PressFeedback.attach(button, int(UIKit.px(20.0)))
	return button


func _apply_hub_button_styles(button: Button, kind: String) -> void:
	var styles: Dictionary = ArtLibrary.hub_button_styles(kind)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		if styles.has(state):
			button.add_theme_stylebox_override(state, styles[state])
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


## Small red "!" badge inside the Daily Task row. MOUSE_FILTER_IGNORE so it can never eat
## the tap meant for the row behind it.
func _pending_notice() -> Panel:
	var badge: Panel = Panel.new()
	badge.name = "PendingNotice"
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	badge.offset_left = -UIKit.px(54.0)
	badge.offset_top = UIKit.px(7.0)
	badge.offset_right = -UIKit.px(14.0)
	badge.offset_bottom = UIKit.px(35.0)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.90, 0.24, 0.22)
	style.set_border_width_all(3)
	style.border_color = UITheme.COLOR_WOOD_DARKEST
	style.set_corner_radius_all(int(UIKit.px(12.0)))
	style.shadow_color = Color(0.10, 0.04, 0.02, 0.35)
	style.shadow_size = int(UIKit.px(3.0))
	style.shadow_offset = Vector2(0.0, UIKit.px(2.0))
	badge.add_theme_stylebox_override("panel", style)

	var mark: Label = UIKit.display_label("!", 17, UITheme.COLOR_TEXT_LIGHT)
	mark.set_anchors_preset(Control.PRESET_FULL_RECT)
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# The badge sits on top of the Daily Task button. Ignoring the mouse everywhere in the
	# badge keeps a tap on the "!" going through to the row underneath.
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(mark)
	return badge


# =============================================================================
# Journey summary and character showcase
# =============================================================================

func _build_journey_card() -> Control:
	var card: PanelContainer = UIKit.padded_card(38.0, 36.0)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	# The summary has four text rows. Without an explicit floor the right-hand column shrank
	# the card until the last line was cut through its bottom contour at 720p.
	card.custom_minimum_size = Vector2(0.0, UIKit.px(206.0))

	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", int(UIKit.px(4.0)))
	card.add_child(box)

	var heading: HBoxContainer = HBoxContainer.new()
	heading.add_theme_constant_override("separation", int(UIKit.px(8.0)))
	box.add_child(heading)
	var badge: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_ICON_PROGRESS, Vector2(UIKit.px(21.0), UIKit.px(21.0)))
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	heading.add_child(badge)
	var heading_label: Label = UIKit.display_label(
		"YOUR JOURNEY", 16, UITheme.COLOR_TEXT_DARK)
	heading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	heading_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(heading_label)

	var percent_row: HBoxContainer = HBoxContainer.new()
	percent_row.add_theme_constant_override("separation", int(UIKit.px(8.0)))
	box.add_child(percent_row)
	_journey_percent = UIKit.display_label("0%", 29, UITheme.COLOR_GREEN_PRIMARY)
	_journey_percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_journey_percent.custom_minimum_size = Vector2(0.0, UIKit.px(34.0))
	percent_row.add_child(_journey_percent)
	var complete: Label = UIKit.body_medium_label("complete", 12, true)
	complete.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	complete.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	complete.add_theme_color_override("font_color", UITheme.COLOR_TEXT_MUTED)
	percent_row.add_child(complete)

	var theme: UITheme = UITheme.new()
	_journey_bar = ProgressBar.new()
	_journey_bar.min_value = 0
	_journey_bar.max_value = 100
	_journey_bar.value = 0
	_journey_bar.show_percentage = false
	_journey_bar.custom_minimum_size = Vector2(0.0, UIKit.px(16.0))
	_journey_bar.add_theme_stylebox_override("background", theme.stylebox_progress_bg)
	_journey_bar.add_theme_stylebox_override("fill", theme.stylebox_progress_fill)
	_journey_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_journey_bar)

	_journey_summary = UIKit.body_medium_label("", 12, true)
	_journey_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(_journey_summary)

	_journey_next = UIKit.body_medium_label("", 13, true)
	_journey_next.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_journey_next.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_journey_next)
	return card


## The selected character standing in the scene, echoing the two children on the title
## page. Decorative only: no input, no progression. It is a live 3D figure rather than a
## sprite (see _build_character_stage()), and it now appears in every layout, so a narrow
## screen still shows the Boy or Girl the learner actually chose.
func _build_showcase() -> Control:
	var stage: Control = Control.new()
	stage.name = "CharacterShowcase"
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.custom_minimum_size = Vector2(0.0, UIKit.px(340.0))
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var left_sprig: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_FOLIAGE, Vector2(UIKit.px(150.0), UIKit.px(75.0)))
	left_sprig.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	left_sprig.offset_left = -UIKit.px(16.0)
	left_sprig.offset_top = -UIKit.px(58.0)
	left_sprig.offset_right = UIKit.px(134.0)
	left_sprig.offset_bottom = UIKit.px(17.0)
	stage.add_child(left_sprig)

	var right_sprig: TextureRect = ArtLibrary.sprite(
		ArtLibrary.UI_FOLIAGE, Vector2(UIKit.px(150.0), UIKit.px(75.0)))
	right_sprig.flip_h = true
	right_sprig.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	right_sprig.offset_left = -UIKit.px(134.0)
	right_sprig.offset_top = -UIKit.px(58.0)
	right_sprig.offset_right = UIKit.px(16.0)
	right_sprig.offset_bottom = UIKit.px(17.0)
	stage.add_child(right_sprig)

	_showcase_figure = TextureRect.new()
	_showcase_figure.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_showcase_figure.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_showcase_figure.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_showcase_figure.anchor_left = 0.10
	_showcase_figure.anchor_top = 0.0
	_showcase_figure.anchor_right = 0.90
	_showcase_figure.anchor_bottom = 1.0
	_showcase_figure.offset_left = 0.0
	_showcase_figure.offset_top = 0.0
	_showcase_figure.offset_right = 0.0
	_showcase_figure.offset_bottom = 0.0
	stage.add_child(_showcase_figure)
	_build_character_stage()
	return stage


## The showcase's live 3D figure.
##
## A second viewport, not a second world: it owns a tiny scene of its own -- one Player3D,
## one patch of village grass, one light -- so the character is framed exactly inside its
## panel at any window size while the village behind the menu still renders once, in the root
## viewport. `own_world_3d` is what stops that tiny scene drawing the village a second time,
## and `transparent_bg` lets the panel and the village show around the figure instead of a
## rectangle of sky. The figure is configured through the very function the village uses, so
## the cap, hair, backpack and colours are always the saved character choice.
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
	# The village's own key light, pose and energy for the same reason as the grass colour:
	# a figure lit differently from the world behind it reads as pasted on rather than as
	# standing in it.
	sun.rotation_degrees = Vector3(-52.0, -38.0, 0.0)
	sun.light_energy = 0.78
	sun.light_color = Color(1.0, 0.97, 0.9)
	sun.shadow_enabled = true
	viewport.add_child(sun)

	# A patch of the village's own grass colour, so the figure stands on ground instead of in
	# mid-air and the sun has somewhere to put its contact shadow. One small lit patch in one
	# small viewport is well inside the "shadows sparingly" rule.
	var ground: MeshInstance3D = MeshInstance3D.new()
	var disc: CylinderMesh = CylinderMesh.new()
	disc.top_radius = 2.1
	disc.bottom_radius = 2.1
	disc.height = 0.1
	disc.radial_segments = 40
	ground.mesh = disc
	var grass: StandardMaterial3D = StandardMaterial3D.new()
	grass.albedo_color = Color(0.23, 0.41, 0.185)
	grass.albedo_texture = _ground_patch_texture()
	grass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	grass.roughness = 0.95
	grass.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	ground.material_override = grass
	ground.position = Vector3(0.0, -0.05, 0.0)
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	viewport.add_child(ground)

	var camera: Camera3D = Camera3D.new()
	camera.fov = 45.0
	camera.position = Vector3(0.0, 1.02, 2.95)
	camera.current = true
	viewport.add_child(camera)

	var avatar: Player3D = Player3D.new()
	VillageWorld.configure_avatar(avatar, GameState.character_id)
	# Display figure, not a learner-controlled one: it idles in place exactly as the village's
	# NPCs do -- no steering, no gravity, no gait analysis -- so the idle clip keeps looping.
	avatar.control_enabled = false
	avatar.face_movement = false
	avatar.simulate_physics = false
	avatar.analyze_gait = false
	viewport.add_child(avatar)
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


## Radial alpha ramp for the grass patch, generated rather than shipped.
##
## A plain cylinder rim reads as a podium sitting on top of the scene; feathering the outer
## quarter of the disc lets the patch dissolve into whatever the village shows behind it.
## Built once and cached, because the hub is re-entered far more often than it changes.
static func _ground_patch_texture() -> ImageTexture:
	if _ground_patch_cache != null:
		return _ground_patch_cache
	const SIZE: int = 128
	var image: Image = Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y: int in SIZE:
		for x: int in SIZE:
			var offset: Vector2 = Vector2(
				(x + 0.5) / float(SIZE) - 0.5, (y + 0.5) / float(SIZE) - 0.5) * 2.0
			var radius: float = offset.length()
			var alpha: float = 1.0 - smoothstep(0.66, 1.0, radius)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	_ground_patch_cache = ImageTexture.create_from_image(image)
	return _ground_patch_cache


# =============================================================================
# Rewards overlay
# =============================================================================

## Stars and per-place best scores, both read from saved state. A scrim makes it clearly
## modal now that the controls behind it are denser than the old full-width rows.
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
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	var card_style: StyleBoxTexture = ArtLibrary.hub_panel_box().duplicate() as StyleBoxTexture
	card_style.content_margin_left = UIKit.px(26.0)
	card_style.content_margin_right = UIKit.px(26.0)
	card_style.content_margin_top = UIKit.px(20.0)
	card_style.content_margin_bottom = UIKit.px(18.0)
	card.add_theme_stylebox_override("panel", card_style)
	card.custom_minimum_size = Vector2(UIKit.px(500.0), 0.0)
	center.add_child(card)

	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", int(UIKit.px(4.0)))
	card.add_child(box)

	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", int(UIKit.px(10.0)))
	box.add_child(header)
	var heading: Label = UIKit.display_label(
		"MY REWARDS", 22, UITheme.COLOR_TEXT_DARK)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	var close: Button = UIKit.button("CLOSE", false, Vector2(130.0, 64.0), 16)
	close.pressed.connect(_toggle_rewards)
	header.add_child(close)

	var stars_row: HBoxContainer = HBoxContainer.new()
	stars_row.add_theme_constant_override("separation", int(UIKit.px(8.0)))
	box.add_child(stars_row)
	stars_row.add_child(ArtLibrary.sprite(
		ArtLibrary.UI_STAR, Vector2(UIKit.px(30.0), UIKit.px(30.0))))
	var star_label: Label = UIKit.body_medium_label(
		"%d stars earned" % GameState.stars, 16, true)
	star_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	stars_row.add_child(star_label)

	for entry: Location in GameState.progression().ordered_locations():
		var line: HBoxContainer = HBoxContainer.new()
		line.add_theme_constant_override("separation", int(UIKit.px(7.0)))
		box.add_child(line)
		var name_label: Label = UIKit.body_medium_label(entry.display_name, 13, true)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(name_label)
		line.add_child(UIKit.star_row(GameState.best_stars(entry.id), 3, 14))
	return overlay


func _on_rewards_scrim_input(event: InputEvent) -> void:
	var mouse: InputEventMouseButton = event as InputEventMouseButton
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	var released: bool = (mouse != null and not mouse.pressed \
		and mouse.button_index == MOUSE_BUTTON_LEFT) \
		or (touch != null and not touch.pressed)
	if released:
		_toggle_rewards()


func _toggle_rewards() -> void:
	if _rewards_overlay == null:
		return
	_rewards_overlay.visible = not _rewards_overlay.visible
	if not _rewards_overlay.visible:
		return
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

	_name_label.text = GameState.player_name.to_upper()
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

	if _journey_bar != null:
		var percent: int = GameState.overall_progress_percent()
		_journey_bar.value = percent
		_journey_percent.text = "%d%%" % percent
		_journey_summary.text = "Locations finished: %d of %d" % [
			GameState.completed_count(), maxi(GameState.location_count(), 1)]
		var mission_id: String = GameState.current_mission_id()
		if mission_id.is_empty():
			_journey_next.text = "All eight places are finished!"
		else:
			var entry: Location = GameState.progression().find(mission_id)
			if entry == null:
				_journey_next.text = "Next: an open adventure"
			else:
				_journey_next.text = "NEXT  -  %s" % entry.display_name


## Adventure Map's subtitle is the real next destination, not a decorative status line.
func _map_subtitle() -> String:
	var mission_id: String = GameState.current_mission_id()
	if mission_id.is_empty():
		return "All eight places are finished!"
	var entry: Location = GameState.progression().find(mission_id)
	if entry == null:
		return "Choose where to explore"
	return "Day %d  -  %s" % [entry.day_index, entry.display_name]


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
	var percent: int = clampi(int(round(ratio * 100.0)), 4, 100)
	_loading_bar.value = percent
	if _loading_percent != null:
		_loading_percent.text = "%d%%" % percent
	if _loading_status != null:
		if percent >= 100:
			_loading_status.text = "Opening the gate..."
		elif percent >= 65:
			_loading_status.text = "Waking the village..."
		else:
			_loading_status.text = "Packing your adventure..."


func _on_scene_change_failed(path: String) -> void:
	if path == MAP_SCENE:
		_set_loading_visible(false)


func _set_loading_visible(is_visible: bool) -> void:
	if _loading_overlay == null:
		return
	_loading_overlay.visible = is_visible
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
