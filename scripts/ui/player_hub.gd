extends Control
## Player Hub: the screen between Character Select and the village.
##
## Composition follows the reference hub: a small home badge in the top-left corner, one
## large cream profile board carrying the portrait, the player's name, the level, a real
## experience bar and the star / heart counters, and five full-width menu rows beneath it.
##
## EVERY number on this screen is read from GameState at _ready(). Nothing is hardcoded
## and nothing is invented: a fresh save therefore shows Level 1, an empty experience bar,
## 0 stars and 3 hearts, and those values move only as the player actually plays. The save
## schema stays at v2.
##
## No coin currency. GameState has level, experience, stars and hearts but no coins, and
## adding one would mean a save schema v3 plus a migration for a cosmetic counter.

const TITLE_SCENE: String = "res://scenes/ui/TitleScreen.tscn"
const MAP_SCENE: String = "res://scenes/ui/VillageMap.tscn"
const CHARACTER_SELECT_SCENE: String = "res://scenes/ui/CharacterSelect.tscn"
const PROGRESS_SCENE: String = "res://scenes/ui/MyProgressScreen.tscn"
const IN_PROGRESS_SCENE: String = "res://scenes/ui/InProgressScreen.tscn"
const SETTINGS_SCENE: String = "res://scenes/ui/SettingsScreen.tscn"

const MENU: Array = [
	{"id": "map", "label": "Adventure Map", "icon": "map", "scene": MAP_SCENE},
	{"id": "task", "label": "Daily Task", "icon": "task", "scene": IN_PROGRESS_SCENE},
	{"id": "progress", "label": "My Progress", "icon": "progress", "scene": PROGRESS_SCENE},
	{"id": "reward", "label": "My Rewards", "icon": "reward", "scene": ""},
	{"id": "settings", "label": "Settings", "icon": "settings", "scene": SETTINGS_SCENE},
]

## Menu rows are the whole width of the board under the profile, so their height is driven
## by whatever space is left rather than by a fixed number of design pixels. The minimum is
## the 88px touch floor at 1280x720; at 854x480 UIKit.px scales it to ~59px, which still
## clears the 56px scaled floor the layout test enforces.
const MENU_ROW_MIN_HEIGHT: float = 88.0

var _avatar_portrait: TextureRect = null
var _profile_panel: Control = null
var _name_label: Label = null
var _level_label: Label = null
var _xp_fill: Panel = null
var _xp_label: Label = null
var _star_label: Label = null
var _heart_label: Label = null
var _rewards_card: Control = null


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	add_child(_build_backdrop())

	if not GameState.has_profile():
		# Reached directly, or a save was wiped. The hub needs a player to show.
		SceneRouter.goto_scene(CHARACTER_SELECT_SCENE)
		return

	var margin: MarginContainer = MarginContainer.new()
	UIKit.full_rect(margin)
	margin.add_theme_constant_override("margin_left", int(UIKit.px(24.0)))
	margin.add_theme_constant_override("margin_right", int(UIKit.px(24.0)))
	margin.add_theme_constant_override("margin_top", int(UIKit.px(12.0)))
	margin.add_theme_constant_override("margin_bottom", int(UIKit.px(12.0)))
	add_child(margin)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(UIKit.px(14.0)))
	margin.add_child(column)

	column.add_child(_build_top_row())
	column.add_child(_build_menu())

	# "My Rewards" has no screen of its own in the project, so it stays the in-place
	# reveal it has always been. It is parented to the screen root rather than to the
	# layout column so showing it cannot reflow the menu underneath it.
	_rewards_card = _build_rewards_card()
	add_child(_rewards_card)

	_refresh_profile()
	_animate_in()


## The hub reuses the Character Select village scene: palms, the school and the framing
## foliage are the closest approved art the project already has to the reference's
## colourful school/community backdrop, and reusing it keeps the two opening screens
## looking like one game world. Static rather than parallax, so the profile text always has
## a still background behind it.
func _build_backdrop() -> Control:
	var host: Control = Control.new()
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(host)

	var art: TextureRect = TextureRect.new()
	art.texture = ArtLibrary.BG_CHAR_SELECT
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	# COVERED, never stretched: the art is authored 16:9 and cropping a few pixels at the
	# edges beats squashing the palm trunks or the school roofline.
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(art)
	host.add_child(art)

	# A warm wash so the cream boards and their dark contours keep their contrast against
	# a busy illustration. Kept faint, matching the Character Select screen's haze.
	var haze: ColorRect = ColorRect.new()
	haze.color = Color(1.0, 0.97, 0.86, 0.14)
	haze.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(haze)
	host.add_child(haze)

	return host


func _build_top_row() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UIKit.px(14.0)))
	row.add_child(_build_home_button())
	row.add_child(_build_profile_panel())
	return row


## The reference hub's top-left house badge. Returns to the title screen, which is the
## project's main menu and the existing destination for "leave the adventure".
func _build_home_button() -> Button:
	var home: Button = Button.new()
	var diameter: float = UIKit.px(72.0)
	home.custom_minimum_size = Vector2(diameter, diameter)
	home.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	home.focus_mode = Control.FOCUS_NONE
	home.icon = ArtLibrary.UI_ICON_HOME
	home.expand_icon = true
	home.add_theme_constant_override("icon_max_width", int(UIKit.px(58.0)))
	# StyleBoxFlat rather than a 9-sliced plank: the shared button art carries a 58px
	# slice, which makes its stylebox minimum 136px square and far too large for a corner
	# badge. A flat rounded box has no slice minimum, so it hugs the icon exactly.
	var rest: StyleBoxFlat = _home_badge_box(Color(1.0, 0.97, 0.86))
	var sink: StyleBoxFlat = _home_badge_box(Color(0.88, 0.84, 0.74))
	sink.content_margin_top = UIKit.px(6.0)
	sink.content_margin_bottom = UIKit.px(2.0)
	home.add_theme_stylebox_override("normal", rest)
	home.add_theme_stylebox_override("hover", _home_badge_box(Color(1.0, 0.99, 0.92)))
	home.add_theme_stylebox_override("pressed", sink)
	home.add_theme_stylebox_override("hover_pressed", sink)
	home.add_theme_stylebox_override("disabled", rest)
	home.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	home.tooltip_text = "Back to the title screen"
	home.pressed.connect(_goto.bind(TITLE_SCENE))
	PressFeedback.attach(home)
	return home


## The home badge's carved plate: cream face, dark-brown contour, generous corner radius so
## the plate reads as a rounded square behind the round house badge.
func _home_badge_box(fill: Color) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.set_border_width_all(5)
	box.border_color = UITheme.COLOR_WOOD_DARK
	box.set_corner_radius_all(int(UIKit.px(20.0)))
	box.content_margin_top = UIKit.px(6.0)
	box.content_margin_bottom = UIKit.px(6.0)
	box.content_margin_left = UIKit.px(6.0)
	box.content_margin_right = UIKit.px(6.0)
	return box


## The large cream profile board: portrait, name, level, experience bar and the two
## counters, laid out left to right exactly as the reference card is.
func _build_profile_panel() -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", ArtLibrary.hub_panel_box())
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	# The board is deliberately taller than its content minimum. StyleBoxTexture takes its
	# minimum from the CONTENT margins only -- the 9-slice texture margins do not count --
	# so without an explicit floor the panel collapses to exactly the portrait's height and
	# its own carved contour cuts through the portrait and the "0 / 200" readout.
	# 160 + 14 (separation) + 5x88 rows + 4x8 gaps + 24 screen margin = 670 of 720, which
	# leaves 18px of slack for the rows to grow into.
	panel.custom_minimum_size = Vector2(0.0, UIKit.px(160.0))
	_profile_panel = panel

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UIKit.px(18.0)))
	panel.add_child(row)
	row.add_child(_build_portrait())

	var text: VBoxContainer = VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_theme_constant_override("separation", int(UIKit.px(4.0)))
	row.add_child(text)

	_name_label = UIKit.title_label("", 28, UITheme.COLOR_TEXT_DARK)
	_name_label.custom_minimum_size = Vector2(0.0, UIKit.px(34.0))
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	text.add_child(_name_label)

	var level_row: HBoxContainer = HBoxContainer.new()
	level_row.add_theme_constant_override("separation", int(UIKit.px(8.0)))
	text.add_child(level_row)
	level_row.add_child(ArtLibrary.sprite(ArtLibrary.UI_STAR, Vector2(UIKit.px(24.0), UIKit.px(24.0))))
	_level_label = UIKit.title_label("", 20, UITheme.COLOR_TEXT_DARK)
	_level_label.custom_minimum_size = Vector2(0.0, UIKit.px(24.0))
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	level_row.add_child(_level_label)

	text.add_child(_build_xp_bar())
	row.add_child(_build_counters())
	return panel


## Circular portrait in the project's blue avatar rim. Decorative only, so it can never
## intercept a click meant for a menu row.
func _build_portrait() -> Control:
	var slot: Control = Control.new()
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var diameter: Vector2 = Vector2(UIKit.px(92.0), UIKit.px(92.0))
	slot.custom_minimum_size = diameter

	var frame: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_AVATAR_FRAME, diameter)
	slot.add_child(frame)

	# The rim art's inner opening is 0.75 of the disc, so the figure is laid out at that
	# size, centred. KEEP_ASPECT_CENTERED matters: the hero figures are tall and
	# transparent, and any other stretch mode would either squash them or push their feet
	# outside the circle onto the menu behind.
	var opening: float = diameter.x * 0.75
	_avatar_portrait = TextureRect.new()
	_avatar_portrait.texture = ArtLibrary.portrait(GameState.character_id)
	_avatar_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_avatar_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_avatar_portrait.position = Vector2(UIKit.px(11.5), UIKit.px(11.5))
	_avatar_portrait.size = Vector2(opening, opening)
	_avatar_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(_avatar_portrait)
	return slot


## Experience bar. The track is a Panel rather than a ProgressBar so the fill can be a
## plain anchored child: a real ratio of the track, clipped by the track's rounded corners,
## with no theme default and no stretch artefacts at any viewport size.
func _build_xp_bar() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UIKit.px(10.0)))

	var track: Panel = Panel.new()
	var track_box: StyleBoxFlat = StyleBoxFlat.new()
	track_box.bg_color = Color(0.99, 0.95, 0.86)
	track_box.set_border_width_all(4)
	track_box.border_color = UITheme.COLOR_WOOD_DARK
	track_box.set_corner_radius_all(int(UIKit.px(13.0)))
	track.add_theme_stylebox_override("panel", track_box)
	track.custom_minimum_size = Vector2(0.0, UIKit.px(22.0))
	track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(track)

	var fill_box: StyleBoxFlat = StyleBoxFlat.new()
	fill_box.bg_color = Color(0.24, 0.64, 0.28)
	fill_box.set_corner_radius_all(int(UIKit.px(9.0)))
	_xp_fill = Panel.new()
	_xp_fill.add_theme_stylebox_override("panel", fill_box)
	# Anchors carry the ratio, so the fill follows the track at any size instead of being
	# resized by hand on a resize signal.
	_xp_fill.anchor_left = 0.0
	_xp_fill.anchor_top = 0.0
	_xp_fill.anchor_right = 0.0
	_xp_fill.anchor_bottom = 1.0
	_xp_fill.offset_left = 3.0
	_xp_fill.offset_top = 3.0
	_xp_fill.offset_right = 0.0
	_xp_fill.offset_bottom = -3.0
	_xp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(_xp_fill)

	_xp_label = UIKit.body_label("", 15, true)
	_xp_label.custom_minimum_size = Vector2(UIKit.px(82.0), 0.0)
	_xp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_xp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_xp_label)
	return row


## Star and heart counters, stacked on the right of the board exactly as in the reference.
## Each chip hugs its own content instead of stretching, so the pair reads as a tidy corner
## block.
func _build_counters() -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	column.add_theme_constant_override("separation", int(UIKit.px(6.0)))

	var stars: PanelContainer = _counter_chip(ArtLibrary.UI_STAR)
	_star_label = stars.get_meta("value_label") as Label
	column.add_child(stars)

	var hearts: PanelContainer = _counter_chip(ArtLibrary.UI_HEART)
	_heart_label = hearts.get_meta("value_label") as Label
	column.add_child(hearts)
	return column


## A small cream chip with an icon and its number. The number label is stashed as the
## "value_label" meta so _refresh_profile can reach it without a second tree lookup.
func _counter_chip(icon: Texture2D) -> PanelContainer:
	var chip: PanelContainer = PanelContainer.new()
	var chip_box: StyleBoxFlat = StyleBoxFlat.new()
	chip_box.bg_color = Color(1.0, 0.98, 0.90)
	chip_box.set_border_width_all(4)
	chip_box.border_color = UITheme.COLOR_WOOD_DARK
	chip_box.set_corner_radius_all(int(UIKit.px(14.0)))
	chip_box.content_margin_left = UIKit.px(12.0)
	chip_box.content_margin_right = UIKit.px(14.0)
	chip_box.content_margin_top = UIKit.px(4.0)
	chip_box.content_margin_bottom = UIKit.px(4.0)
	chip.add_theme_stylebox_override("panel", chip_box)
	chip.size_flags_horizontal = Control.SIZE_SHRINK_END

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UIKit.px(8.0)))
	chip.add_child(row)
	row.add_child(ArtLibrary.sprite(icon, Vector2(UIKit.px(26.0), UIKit.px(26.0))))

	var value: Label = UIKit.title_label("0", 19, UITheme.COLOR_TEXT_DARK)
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(value)
	chip.set_meta("value_label", value)
	return chip


func _build_menu() -> Control:
	var menu: VBoxContainer = VBoxContainer.new()
	menu.add_theme_constant_override("separation", int(UIKit.px(8.0)))
	menu.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var pending_mission: bool = not GameState.current_mission_id().is_empty()
	for entry: Dictionary in MENU:
		var id: String = str(entry["id"])
		var row: Button = _menu_row(str(entry["label"]), _icon_for(str(entry["icon"])))
		# The reference marks Daily Task with a red badge. It is shown only while a mission
		# is genuinely outstanding, so it tracks real progression instead of being decoration.
		if id == "task" and pending_mission:
			row.add_child(_pending_notice())
		var scene_path: String = str(entry["scene"])
		if scene_path.is_empty():
			row.pressed.connect(_toggle_rewards)
		else:
			row.pressed.connect(_goto.bind(scene_path))
		menu.add_child(row)
	return menu


## One full-width golden plank row: illustrated icon badge on the left, label after it.
func _menu_row(label: String, icon: Texture2D) -> Button:
	var row: Button = Button.new()
	row.text = label
	row.alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.focus_mode = Control.FOCUS_NONE
	# EXPAND_FILL makes the five rows share whatever height is left under the board, which
	# is what keeps them filling the screen at 854x480 instead of overflowing it.
	row.custom_minimum_size = Vector2(0.0, UIKit.px(MENU_ROW_MIN_HEIGHT))
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.icon = icon
	row.expand_icon = true
	row.add_theme_constant_override("icon_max_width", int(UIKit.px(56.0)))
	row.add_theme_constant_override("h_separation", int(UIKit.px(20.0)))
	var styles: Dictionary = ArtLibrary.hub_row_styles()
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		if styles.has(state):
			row.add_theme_stylebox_override(state, styles[state])
	row.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	# Named ui_theme, not theme: a local `theme` shadows Control.theme.
	var ui_theme: UITheme = UITheme.new()
	ui_theme._post_init()
	row.add_theme_font_override("font", ui_theme.font_title)
	row.add_theme_font_size_override("font_size", UIKit.sfont(23))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		row.add_theme_color_override(state, UITheme.COLOR_TEXT_DARK)
	PressFeedback.attach(row)
	return row


## Red exclamation badge pinned to the Daily Task row's top-right, like the reference.
## MOUSE_FILTER_IGNORE so it can never eat the tap meant for the row behind it.
func _pending_notice() -> Panel:
	var badge: Panel = Panel.new()
	badge.name = "PendingNotice"
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	# Fully INSIDE the plank. Hanging it off the top-right corner put it over the row's
	# rounded end, where it read as clipped, and at 854x480 it ran into the screen edge.
	badge.offset_left = -UIKit.px(56.0)
	badge.offset_top = UIKit.px(8.0)
	badge.offset_right = -UIKit.px(20.0)
	badge.offset_bottom = UIKit.px(40.0)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.90, 0.24, 0.22)
	style.set_border_width_all(4)
	style.border_color = UITheme.COLOR_WOOD_DARKEST
	style.set_corner_radius_all(int(UIKit.px(13.0)))
	badge.add_theme_stylebox_override("panel", style)

	var mark: Label = UIKit.title_label("!", 18, UITheme.COLOR_TEXT_LIGHT)
	mark.set_anchors_preset(Control.PRESET_FULL_RECT)
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_child(mark)
	return badge


## Stars and per-place best scores, both read from saved state. Shown and hidden in place
## so the hub stays a single screen rather than growing a second route.
func _build_rewards_card() -> Control:
	# Centred over the menu by a full-rect CenterContainer rather than by centring anchors,
	# so revealing rewards cannot reflow the five rows a learner is aiming at. The carrier
	# is IGNORE and only the card itself takes input, so tapping beside the card still
	# reaches the menu underneath.
	var carrier: CenterContainer = CenterContainer.new()
	carrier.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(carrier)

	var card: PanelContainer = UIKit.card()
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.custom_minimum_size = Vector2(UIKit.px(460.0), 0.0)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", int(UIKit.px(2.0)))
	card.add_child(box)

	var heading: Label = UIKit.title_label("My Rewards", 22, UITheme.COLOR_TEXT_DARK)
	box.add_child(heading)

	var stars_row: HBoxContainer = HBoxContainer.new()
	stars_row.add_theme_constant_override("separation", int(UIKit.px(8.0)))
	box.add_child(stars_row)
	stars_row.add_child(ArtLibrary.sprite(ArtLibrary.UI_STAR, Vector2(UIKit.px(34.0), UIKit.px(34.0))))
	var star_label: Label = UIKit.title_label("%d stars earned" % GameState.stars, 19, UITheme.COLOR_TEXT_DARK)
	star_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	stars_row.add_child(star_label)

	for entry: Location in GameState.progression().ordered_locations():
		var line: HBoxContainer = HBoxContainer.new()
		line.add_theme_constant_override("separation", int(UIKit.px(6.0)))
		box.add_child(line)
		var name_label: Label = UIKit.body_label(entry.display_name, 14, true)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(name_label)
		line.add_child(UIKit.star_row(GameState.best_stars(entry.id), 3, 16))

	# Centred over the menu rather than laid out beside it, so revealing rewards cannot
	# reflow the five rows a learner is aiming at.
	carrier.add_child(card)
	card.visible = false
	return carrier


func _toggle_rewards() -> void:
	_rewards_card.visible = not _rewards_card.visible
	if _rewards_card.visible:
		_rewards_card.modulate.a = 0.0
		var pop: Tween = create_tween()
		pop.tween_property(_rewards_card, "modulate:a", 1.0, 0.18)


## Reads every displayed value from GameState. Called once at _ready(); the hub has no other
## source of truth, so the board can never show a level or a counter the player has not
## actually earned.
func _refresh_profile() -> void:
	if _name_label == null:
		return
	_name_label.text = GameState.player_name.to_upper()
	_level_label.text = "Level %d" % GameState.level

	var target: int = maxi(GameState.experience_to_next_level, 1)
	var ratio: float = clampf(float(GameState.experience) / float(target), 0.0, 1.0)
	_xp_fill.anchor_right = ratio
	# A player who has earned any experience always sees a sliver of fill, so the bar never
	# looks broken next to the "3 / 200" text beside it.
	if GameState.experience > 0:
		_xp_fill.anchor_right = maxf(ratio, 0.03)
	_xp_label.text = "%d / %d" % [GameState.experience, target]

	_star_label.text = str(GameState.stars)
	_heart_label.text = str(GameState.hearts)


func _goto(scene_path: String) -> void:
	SceneRouter.goto_scene(scene_path)


func _icon_for(icon_id: String) -> Texture2D:
	match icon_id:
		"map": return ArtLibrary.UI_ICON_MAP
		"task": return ArtLibrary.UI_ICON_TASK
		"progress": return ArtLibrary.UI_ICON_PROGRESS
		"reward": return ArtLibrary.UI_ICON_REWARD
		_: return ArtLibrary.UI_ICON_SETTINGS


## The board fades up once so arriving from Character Select feels like turning a page.
func _animate_in() -> void:
	if _profile_panel == null:
		return
	_profile_panel.modulate.a = 0.0
	var fade: Tween = create_tween()
	fade.tween_property(_profile_panel, "modulate:a", 1.0, 0.22)