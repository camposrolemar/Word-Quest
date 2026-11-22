extends Resource
## Central theme for WORD QUEST.
##
## Approved palette: warm cream surfaces, dark chocolate-brown ink and contours, fresh
## green primary actions, sky-blue and natural accents, restrained gold. Holds every
## colour, font and stylebox the screens share so the game reads as one design rather
## than a set of unrelated panels.
##
## Kept as plain constants + a builder rather than a .theme resource so the existing
## `UITheme.new()` + `_post_init()` usage in the reusable components keeps working.

class_name UITheme

# --- storybook palette -------------------------------------------------------
const COLOR_WOOD_DARKEST: Color = Color(0.13, 0.08, 0.04)
const COLOR_WOOD_DARK: Color = Color(0.24, 0.15, 0.08)
const COLOR_WOOD_MEDIUM: Color = Color(0.45, 0.30, 0.17)
const COLOR_WOOD_LIGHT: Color = Color(0.66, 0.47, 0.28)
const COLOR_WOOD_HIGHLIGHT: Color = Color(0.82, 0.64, 0.42)

const COLOR_PARCHMENT: Color = Color(0.97, 0.93, 0.82)
const COLOR_PARCHMENT_DARK: Color = Color(0.87, 0.80, 0.66)
const COLOR_PARCHMENT_SHADE: Color = Color(0.80, 0.73, 0.58)

const COLOR_GRASS_DEEP: Color = Color(0.20, 0.42, 0.22)
const COLOR_GRASS: Color = Color(0.34, 0.58, 0.30)
const COLOR_GRASS_LIGHT: Color = Color(0.47, 0.70, 0.38)

const COLOR_SKY: Color = Color(0.53, 0.79, 0.94)
const COLOR_SKY_DEEP: Color = Color(0.36, 0.66, 0.88)
const COLOR_WATER: Color = Color(0.33, 0.68, 0.80)
const COLOR_WATER_DEEP: Color = Color(0.22, 0.52, 0.66)

const COLOR_GOLD_STAR: Color = Color(1.0, 0.82, 0.20)
const COLOR_GOLD_DEEP: Color = Color(0.88, 0.65, 0.12)
const COLOR_ROAD: Color = Color(0.83, 0.75, 0.58)
const COLOR_ROAD_EDGE: Color = Color(0.63, 0.53, 0.37)

# --- action colours ----------------------------------------------------------
const COLOR_GREEN_PRIMARY: Color = Color(0.24, 0.58, 0.26)
const COLOR_GREEN_HOVER: Color = Color(0.31, 0.68, 0.32)
const COLOR_GREEN_PRESSED: Color = Color(0.17, 0.43, 0.19)
const COLOR_TAN_SECONDARY: Color = Color(0.90, 0.80, 0.60)
const COLOR_TAN_HOVER: Color = Color(0.96, 0.88, 0.70)
const COLOR_TAN_PRESSED: Color = Color(0.80, 0.70, 0.52)
const COLOR_TERRA_COTTA: Color = Color(0.78, 0.40, 0.28)

# --- surfaces ----------------------------------------------------------------
## The one approved panel surface. Every cream card in the game -- ArtLibrary's
## card_box()/sign_box()/banner_sign_box()/footer_hint_box(), the shared theme's default
## PanelContainer panel and the styleboxes built below -- is assembled from these three,
## which is what stops a screen drifting into a look of its own.
##
## These are the exact values the Player Hub's own _card_box() was approved with: a warm
## cream fill, a 2px dark-chocolate contour instead of a carved wood frame, and a soft
## brown shadow instead of a hard painted drop shadow.
const COLOR_CARD_FILL: Color = Color(1.0, 0.969, 0.902)
const COLOR_CARD_EDGE: Color = Color(0.224, 0.153, 0.098, 0.72)
const COLOR_CARD_SHADOW: Color = Color(0.12, 0.08, 0.04, 0.16)

# --- text --------------------------------------------------------------------
const COLOR_TEXT_DARK: Color = Color(0.18, 0.12, 0.06)
const COLOR_TEXT_LIGHT: Color = Color(0.99, 0.96, 0.91)
const COLOR_TEXT_MUTED: Color = Color(0.62, 0.56, 0.46)
const COLOR_DISABLED: Color = Color(0.55, 0.52, 0.48, 0.75)
const COLOR_LOCKED: Color = Color(0.45, 0.44, 0.48)
const COLOR_SUCCESS: Color = Color(0.24, 0.60, 0.30)
const COLOR_WARNING: Color = Color(0.86, 0.56, 0.16)

# --- judgement text on the activity footer ------------------------------------
# COLOR_SUCCESS and COLOR_WARNING are FILLS (progress badges, the cluster drop target),
# and they work as fills. As text they are too light, and they were originally rejected
# here because they failed against the carved wooden plank the footer used to be: sampling
# that render gave plank luminance 0.305-0.541, which puts COLOR_SUCCESS at 1.21:1 and
# COLOR_WARNING at 1.12:1 -- both effectively unreadable, and orange-on-amber-wood is the
# worst pairing on the board. These are the text-weight equivalents, sampled against the
# same plank and holding at least 4.3:1 across its whole grain range (4.68:1 / 7.79:1 dark
# to light for the good tone, 4.38:1 / 7.29:1 for the retry tone), while still reading as
# "went well" and "try again" rather than as two more shades of brown.
#
# The footer is now the flat cream card, whose luminance is far higher, so both tones sit
# well clear of the 4.3:1 floor there too; the values are unchanged because they are the
# ones that were measured and approved.
const COLOR_FEEDBACK_GOOD: Color = Color(0.039, 0.204, 0.094)
const COLOR_FEEDBACK_RETRY: Color = Color(0.376, 0.086, 0.071)

const FONT_TITLE_PATH: String = "res://assets/fonts/Fredoka-Variable.ttf"
const FONT_BODY_PATH: String = "res://assets/fonts/Nunito-Variable.ttf"

# --- fonts -------------------------------------------------------------------
var font_title: Font = null
var font_body: Font = null

# --- styleboxes --------------------------------------------------------------
var stylebox_wooden_panel: StyleBoxFlat
var stylebox_parchment_inset: StyleBoxFlat
var stylebox_plaque: StyleBoxFlat
var stylebox_chip: StyleBoxFlat
var stylebox_card: StyleBoxFlat
var stylebox_chunky_button_normal: StyleBoxFlat
var stylebox_chunky_button_hover: StyleBoxFlat
var stylebox_chunky_button_pressed: StyleBoxFlat
var stylebox_chunky_button_green_normal: StyleBoxFlat
var stylebox_chunky_button_green_hover: StyleBoxFlat
var stylebox_chunky_button_green_pressed: StyleBoxFlat
var stylebox_chunky_button_green_disabled: StyleBoxFlat
var stylebox_menu_plate: StyleBoxFlat
var stylebox_progress_bg: StyleBoxFlat
var stylebox_progress_fill: StyleBoxFlat
var stylebox_prompt: StyleBoxFlat


func _init() -> void:
	font_title = _load_font(FONT_TITLE_PATH)
	font_body = _load_font(FONT_BODY_PATH)
	_post_init()


func _load_font(path: String) -> Font:
	if ResourceLoader.exists(path):
		var loaded: Resource = ResourceLoader.load(path)
		if loaded is Font:
			return loaded
	return ThemeDB.get_fallback_font()


func _post_init() -> void:
	if stylebox_chunky_button_normal != null:
		return
	_build_wood()
	_build_parchment()
	_build_cards()
	_build_buttons()
	_build_bars()


func _rounded(box: StyleBoxFlat, radius: int) -> void:
	box.corner_radius_top_left = radius
	box.corner_radius_top_right = radius
	box.corner_radius_bottom_left = radius
	box.corner_radius_bottom_right = radius


func _build_wood() -> void:
	# Historically a carved wooden board, hence the name. The approved surface is the
	# flat cream card now, so this builds the same fill, 2px contour, radius and shadow
	# as ArtLibrary._cream_card(). My Progress's summary board duplicates this stylebox
	# and only overrides its content margins, so it stays in step automatically.
	stylebox_wooden_panel = StyleBoxFlat.new()
	stylebox_wooden_panel.bg_color = COLOR_CARD_FILL
	_style_edge(stylebox_wooden_panel, 2, COLOR_CARD_EDGE)
	_rounded(stylebox_wooden_panel, 14)
	stylebox_wooden_panel.shadow_color = COLOR_CARD_SHADOW
	stylebox_wooden_panel.shadow_offset = Vector2(0, 3)
	stylebox_wooden_panel.shadow_size = 8


func _build_parchment() -> void:
	# Inset surface: the shared cream fill with a slightly deeper contour so a card
	# nested inside another card still reads as a separate plane.
	stylebox_parchment_inset = StyleBoxFlat.new()
	stylebox_parchment_inset.bg_color = COLOR_CARD_FILL
	_style_edge(stylebox_parchment_inset, 2, COLOR_CARD_EDGE)
	_rounded(stylebox_parchment_inset, 10)
	stylebox_parchment_inset.shadow_color = COLOR_CARD_SHADOW
	stylebox_parchment_inset.shadow_offset = Vector2(2, 2)
	stylebox_parchment_inset.shadow_size = 4


func _build_cards() -> void:
	# Small plaque used for the HUD (player name, next mission).
	stylebox_plaque = StyleBoxFlat.new()
	stylebox_plaque.bg_color = COLOR_CARD_FILL
	_style_edge(stylebox_plaque, 2, COLOR_CARD_EDGE)
	_rounded(stylebox_plaque, 12)
	stylebox_plaque.shadow_color = COLOR_CARD_SHADOW
	stylebox_plaque.shadow_offset = Vector2(2, 3)
	stylebox_plaque.shadow_size = 5
	stylebox_plaque.content_margin_left = 14
	stylebox_plaque.content_margin_right = 14
	stylebox_plaque.content_margin_top = 6
	stylebox_plaque.content_margin_bottom = 6

	# Compact rounded chip for compact HUD readouts (progress %, stars).
	stylebox_chip = StyleBoxFlat.new()
	stylebox_chip.bg_color = Color(0.13, 0.10, 0.06, 0.86)
	_style_edge(stylebox_chip, 3, COLOR_WOOD_HIGHLIGHT)
	_rounded(stylebox_chip, 14)
	stylebox_chip.content_margin_left = 12
	stylebox_chip.content_margin_right = 12
	stylebox_chip.content_margin_top = 4
	stylebox_chip.content_margin_bottom = 4

	# The larger content card used for mission bodies and result panels.
	stylebox_card = StyleBoxFlat.new()
	stylebox_card.bg_color = COLOR_CARD_FILL
	_style_edge(stylebox_card, 2, COLOR_CARD_EDGE)
	_rounded(stylebox_card, 14)
	stylebox_card.shadow_color = COLOR_CARD_SHADOW
	stylebox_card.shadow_offset = Vector2(0, 4)
	stylebox_card.shadow_size = 8
	stylebox_card.content_margin_left = 18
	stylebox_card.content_margin_right = 18
	stylebox_card.content_margin_top = 14
	stylebox_card.content_margin_bottom = 14

	# Vertical plate that backs a side menu. Cream with the shared contour, so a menu
	# reads as a panel of the same family rather than as a carved sign board.
	stylebox_menu_plate = StyleBoxFlat.new()
	stylebox_menu_plate.bg_color = COLOR_CARD_FILL
	_style_edge(stylebox_menu_plate, 2, COLOR_CARD_EDGE)
	_rounded(stylebox_menu_plate, 16)
	stylebox_menu_plate.shadow_color = COLOR_CARD_SHADOW
	stylebox_menu_plate.shadow_offset = Vector2(-2, 3)
	stylebox_menu_plate.shadow_size = 6
	stylebox_menu_plate.content_margin_left = 10
	stylebox_menu_plate.content_margin_right = 10
	stylebox_menu_plate.content_margin_top = 10
	stylebox_menu_plate.content_margin_bottom = 10

	stylebox_prompt = StyleBoxFlat.new()
	stylebox_prompt.bg_color = COLOR_CARD_FILL
	_style_edge(stylebox_prompt, 2, COLOR_CARD_EDGE)
	_rounded(stylebox_prompt, 16)
	stylebox_prompt.shadow_color = COLOR_CARD_SHADOW
	stylebox_prompt.shadow_offset = Vector2(0, 5)
	stylebox_prompt.shadow_size = 10
	stylebox_prompt.content_margin_left = 20
	stylebox_prompt.content_margin_right = 20
	stylebox_prompt.content_margin_top = 10
	stylebox_prompt.content_margin_bottom = 10


func _style_edge(box: StyleBoxFlat, width: int, color: Color = COLOR_WOOD_DARK) -> void:
	box.border_width_top = width
	box.border_width_bottom = width
	box.border_width_left = width
	box.border_width_right = width
	box.border_color = color


func _build_buttons() -> void:
	stylebox_chunky_button_normal = StyleBoxFlat.new()
	stylebox_chunky_button_normal.bg_color = COLOR_TAN_SECONDARY
	_style_edge(stylebox_chunky_button_normal, 4, COLOR_WOOD_DARK)
	_rounded(stylebox_chunky_button_normal, 16)
	stylebox_chunky_button_normal.shadow_color = Color(0, 0, 0, 0.30)
	stylebox_chunky_button_normal.shadow_offset = Vector2(0, 4)
	stylebox_chunky_button_normal.shadow_size = 0
	stylebox_chunky_button_normal.content_margin_top = 10
	stylebox_chunky_button_normal.content_margin_bottom = 10
	stylebox_chunky_button_normal.content_margin_left = 18
	stylebox_chunky_button_normal.content_margin_right = 18

	stylebox_chunky_button_hover = stylebox_chunky_button_normal.duplicate() as StyleBoxFlat
	stylebox_chunky_button_hover.bg_color = COLOR_TAN_HOVER

	stylebox_chunky_button_pressed = stylebox_chunky_button_normal.duplicate() as StyleBoxFlat
	stylebox_chunky_button_pressed.bg_color = COLOR_TAN_PRESSED
	stylebox_chunky_button_pressed.shadow_offset = Vector2(0, 1)

	stylebox_chunky_button_green_normal = stylebox_chunky_button_normal.duplicate() as StyleBoxFlat
	stylebox_chunky_button_green_normal.bg_color = COLOR_GREEN_PRIMARY
	
	# Disabled state: light, desaturated mint green for high contrast with dark text.
	var style_disabled = stylebox_chunky_button_green_normal.duplicate() as StyleBoxFlat
	style_disabled.bg_color = Color(0.78, 0.92, 0.82)
	style_disabled.border_color = COLOR_WOOD_DARK
	stylebox_chunky_button_green_disabled = style_disabled

	stylebox_chunky_button_green_hover = stylebox_chunky_button_green_normal.duplicate() as StyleBoxFlat
	stylebox_chunky_button_green_hover.bg_color = COLOR_GREEN_HOVER

	stylebox_chunky_button_green_pressed = stylebox_chunky_button_green_normal.duplicate() as StyleBoxFlat
	stylebox_chunky_button_green_pressed.bg_color = COLOR_GREEN_PRESSED
	stylebox_chunky_button_green_pressed.shadow_offset = Vector2(0, 1)


func _build_bars() -> void:
	stylebox_progress_bg = StyleBoxFlat.new()
	stylebox_progress_bg.bg_color = Color(0.86, 0.79, 0.64)
	_style_edge(stylebox_progress_bg, 3, COLOR_WOOD_DARK)
	_rounded(stylebox_progress_bg, 10)

	stylebox_progress_fill = StyleBoxFlat.new()
	stylebox_progress_fill.bg_color = COLOR_GREEN_PRIMARY
	_rounded(stylebox_progress_fill, 8)
