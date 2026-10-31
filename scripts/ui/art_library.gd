class_name ArtLibrary
extends RefCounted
## Single access point for the hand-authored artwork in assets/art/.
##
## Every SVG is preloaded here rather than scattered across screens, so a missing or
## renamed file fails in one obvious place instead of producing a silently blank panel in
## whichever screen happened to load it first. This is also the only place that knows how
## a texture turns into a 9-sliced StyleBoxTexture.
##
## The artwork is deliberately plain SVG with no runtime dependency: Godot's built-in
## importer rasterises it at build time, so the APK carries textures and never touches the
## network.

const THEME: Theme = preload("res://resources/wq_theme.tres")

const UI_AVATAR_FRAME: Texture2D = preload("res://assets/art/ui/avatar_frame.svg")
const UI_BTN_CREAM: Texture2D = preload("res://assets/art/ui/btn_cream.svg")
const UI_BTN_GREEN: Texture2D = preload("res://assets/art/ui/btn_green.svg")
const UI_BTN_TAN: Texture2D = preload("res://assets/art/ui/btn_tan.svg")
const UI_BTN_PLAY: Texture2D = preload("res://assets/art/ui/btn_play.svg")
const UI_TILE_DARK: Texture2D = preload("res://assets/art/ui/tile_dark.svg")
const UI_LOGO_SIGN: Texture2D = preload("res://assets/art/ui/logo_sign.svg")
const UI_SUBTITLE_PLAQUE: Texture2D = preload("res://assets/art/ui/subtitle_plaque.svg")
const UI_FOLIAGE: Texture2D = preload("res://assets/art/ui/foliage_sprig.svg")
const UI_HEART: Texture2D = preload("res://assets/art/ui/heart.svg")
const UI_ICON_MAP: Texture2D = preload("res://assets/art/ui/menu_icon_map.svg")
const UI_ICON_HOME: Texture2D = preload("res://assets/art/ui/menu_icon_home.svg")
const UI_ICON_CREDITS: Texture2D = preload("res://assets/art/ui/menu_icon_credits.svg")
const UI_ICON_PROGRESS: Texture2D = preload("res://assets/art/ui/menu_icon_progress.svg")
const UI_ICON_REWARD: Texture2D = preload("res://assets/art/ui/menu_icon_reward.svg")
const UI_ICON_SETTINGS: Texture2D = preload("res://assets/art/ui/menu_icon_settings.svg")
const UI_ICON_TASK: Texture2D = preload("res://assets/art/ui/menu_icon_task.svg")
## Word Corner activity badges that the menu set does not already cover: listening and
## reading-a-sentence. Authored to the same 128x128 disc-and-contour recipe as the
## menu_icon_* family, so the six activity cards share one icon weight.
const UI_ACTIVITY_SOUND: Texture2D = preload("res://assets/art/ui/activity_icon_sound.svg")
const UI_ACTIVITY_SENTENCE: Texture2D = preload("res://assets/art/ui/activity_icon_sentence.svg")
const UI_PADLOCK: Texture2D = preload("res://assets/art/ui/padlock.svg")
const UI_PARCHMENT: Texture2D = preload("res://assets/art/ui/parchment_panel.svg")
const UI_STAR: Texture2D = preload("res://assets/art/ui/star.svg")
const UI_STARBURST: Texture2D = preload("res://assets/art/ui/starburst.svg")
const UI_WOOD_PLANK: Texture2D = preload("res://assets/art/ui/wood_plank.svg")
const UI_WOOD_ROW: Texture2D = preload("res://assets/art/ui/wood_row.svg")
const UI_WOOD_SIGN: Texture2D = preload("res://assets/art/ui/wood_sign.svg")

## Compact controls for screens that cannot afford the 116px minimum that BUTTON_MARGIN
## implies. Authored silhouette-first (the dark outline fills the canvas) so a 40px slice
## never copies a transparent notch, unlike btn_cream/green/tan.svg which carry transparent
## padding inside their 58px margin.
const UI_BTN_COMPACT_CREAM: Texture2D = preload("res://assets/art/ui/btn_compact_cream.svg")
const UI_BTN_COMPACT_GREEN: Texture2D = preload("res://assets/art/ui/btn_compact_green.svg")
## Tall rounded character cards, same geometry in both states so selection changes the fill
## and never the shape.
const UI_CARD_CREAM: Texture2D = preload("res://assets/art/ui/card_cream.svg")
const UI_CARD_GREEN: Texture2D = preload("res://assets/art/ui/card_green.svg")

## Settings controls. Godot's engine-default CheckBox tick is a flat grey square and its
## HSlider uses a plain grey grabber on an invisible track -- both read as foreign controls
## dropped onto a parchment card, so the tick pair and the slider rail are hand-authored to
## the same carved language as everything else.
const UI_CHECKBOX_OFF: Texture2D = preload("res://assets/art/ui/checkbox_off.svg")
const UI_CHECKBOX_ON: Texture2D = preload("res://assets/art/ui/checkbox_on.svg")
const UI_SLIDER_TRACK: Texture2D = preload("res://assets/art/ui/slider_track.svg")
const UI_SLIDER_FILL: Texture2D = preload("res://assets/art/ui/slider_fill.svg")
const UI_SLIDER_THUMB: Texture2D = preload("res://assets/art/ui/slider_thumb.svg")
## Header banner board, authored at a header-friendly aspect instead of stretching
## wood_sign.svg (1024x320) across a 9:1 panel.
const UI_SIGN_BOARD: Texture2D = preload("res://assets/art/ui/sign_board.svg")

## The activity footer's action plank: same carved language as sign_board.svg but authored
## at 7:1 to suit a wide, short band.
const UI_FOOTER_PLANK: Texture2D = preload("res://assets/art/ui/footer_plank.svg")

## The hub's profile board: a cream rounded panel with a thick carved contour and a soft
## drop shadow, matching the reference profile card instead of the thin dark wooden bar
## the hub used to carry.
const UI_HUB_PANEL: Texture2D = preload("res://assets/art/ui/hub_panel.svg")

## The hub's five menu rows. Same carved cream language as the profile board, but authored
## with a 30px slice instead of the 58px the general button art needs, so a row's minimum
## height stays small enough for five of them to fit under the profile board.
const UI_HUB_ROW: Texture2D = preload("res://assets/art/ui/hub_row.svg")

## The hub's redesigned action controls. The older row art has a heavy 8px contour on a
## 128px-tall face, which read as a thick dark band once five full-width rows filled the
## screen. These two faces keep the same carved language but use a 6px contour and a 28px
## 9-slice so the hero button, the daily row and the three utility tiles can share one
## lighter silhouette without any of them claiming a huge minimum height.
const UI_HUB_BUTTON_GREEN: Texture2D = preload("res://assets/art/ui/hub_button_green.svg")
const UI_HUB_BUTTON_CREAM: Texture2D = preload("res://assets/art/ui/hub_button_cream.svg")

## Soft edge darkening for the hub background. A flat scrim would dull the school scene;
## this keeps the middle bright while the cream boards keep their contrast at the edges.
const UI_HUB_VIGNETTE: Texture2D = preload("res://assets/art/ui/hub_vignette.svg")

const BG_FAR: Texture2D = preload("res://assets/art/backgrounds/village_far.svg")
const BG_NEAR: Texture2D = preload("res://assets/art/backgrounds/village_near.svg")
const BG_SKY: Texture2D = preload("res://assets/art/backgrounds/village_sky.svg")

## Full composed title scene: school building, palms and framing foliage.
const BG_SCHOOL: Texture2D = preload("res://assets/art/backgrounds/school_scene.svg")

## The generated title-screen illustration, used as the title screen's whole art layer.
##
## Authored 1672x941 = 1.7768:1, within 0.001 of 16:9, so KEEP_ASPECT_COVERED maps it onto
## the 1280x720 design viewport with a sub-pixel crop: the logo, both children, the school and
## all three painted boards survive intact at 1280x720 and at 854x480.
##
## Everything visual lives in this one image, including the PLAY, Settings and Credits
## boards and their lettering. The screen therefore draws NO text or button art of its own;
## it places three transparent hit targets over the painted boards instead, so the artwork is
## never covered or distorted by the controls.
const TITLE_ART: Texture2D = preload("res://assets/art/backgrounds/title_reference_art.png")

## Character Selection backdrop. Authored 16:9 (1600x900 SVG) and composed so the palm
## and the school both sit whole in the margins either side of the card row, instead of
## being sliced by a deliberately over-wide parallax layer.
const BG_CHAR_SELECT: Texture2D = preload("res://assets/art/backgrounds/char_select_bg.svg")

## Carved wooden header sign with the "CHOOSE YOUR CHARACTER" lettering painted in, cropped
## from the character-select illustration. The wording is fixed, so it is baked into the art
## exactly as the reference shows it rather than re-set as live text.
const CHAR_SELECT_HEADER: Texture2D = preload("res://assets/art/backgrounds/char_select_header.png")

## The two character cards, cropped from the illustration: the boy on his blue card and the
## girl on her pink card. Each is a complete card face (background, figure and outline), so a
## card is a TextureRect of one of these rather than a redrawn frame.
const CHAR_CARD_BOY: Texture2D = preload("res://assets/art/backgrounds/char_card_boy.png")
const CHAR_CARD_GIRL: Texture2D = preload("res://assets/art/backgrounds/char_card_girl.png")

## Wooden "What's your name?" plaque, lettering baked in to match the reference.
const CHAR_SELECT_PLAQUE: Texture2D = preload("res://assets/art/backgrounds/char_select_plaque.png")

## Green foliage "START MY JOURNEY" button, lettering baked in to match the reference.
const CHAR_SELECT_START: Texture2D = preload("res://assets/art/backgrounds/char_select_start.png")

## Hero figures for the landing page. Deliberately separate from the legacy 2D
## avatars: these are read at ~300px tall on the title screen, so they carry far more
## costume and face detail than the in-game map sprites need.
const TITLE_BOY: Texture2D = preload("res://assets/art/characters/title_boy.svg")
const TITLE_GIRL: Texture2D = preload("res://assets/art/characters/title_girl.svg")

## Tiled across the scrolling map world so the meadow keeps real surface texture while
## staying a live 2D world rather than one static image.
const MAP_GRASS: Texture2D = preload("res://assets/art/map/ground_grass.svg")

const CHARACTERS: Dictionary = {
	"ana": preload("res://assets/art/characters/ana.svg"),
	"bino": preload("res://assets/art/characters/bino.svg"),
	"carlo": preload("res://assets/art/characters/carlo.svg"),
	"daisy": preload("res://assets/art/characters/daisy.svg"),
	# The two Character Select choices. These reuse the card art so the PlayerHub portrait
	# shows the character the learner actually picked instead of falling back to Ana.
	"boy": CHAR_CARD_BOY,
	"girl": CHAR_CARD_GIRL,
}

const LOCATIONS: Dictionary = {
	"home": preload("res://assets/art/locations/home.svg"),
	"road": preload("res://assets/art/locations/road.svg"),
	"church": preload("res://assets/art/locations/church.svg"),
	"sari_sari_store": preload("res://assets/art/locations/sari_sari_store.svg"),
	"farm": preload("res://assets/art/locations/farm.svg"),
	"gymnasium": preload("res://assets/art/locations/gymnasium.svg"),
	"libuacan_cold_spring": preload("res://assets/art/locations/libuacan_cold_spring.svg"),
	"school": preload("res://assets/art/locations/school.svg"),
}

## Day 1 picture-and-word art, keyed to the same words StoryPicture.art_for returns.
const WORDS: Dictionary = {
	"dam": preload("res://assets/art/words/dam.svg"),
	"village": preload("res://assets/art/words/villagers.svg"),
	"guardians": preload("res://assets/art/words/guardians.svg"),
	"preserve": preload("res://assets/art/words/preserve.svg"),
	"mythical": preload("res://assets/art/words/mythical.svg"),
	# Shown when a focus word has no artwork yet. Never a blank frame, because a blank
	# frame would hide a content bug behind a rendering bug.
	"unknown": preload("res://assets/art/words/mythical.svg"),
}

## 9-slice margins for the button art. The art is authored silhouette-first with a 24px
## corner radius, and 26 is the slice that lands on that arc.
##
## This was 58, the rounded cap of the OLD art. 58 is wider than the 88px-tall buttons the
## art is actually used on, so the top and bottom slices overlapped on every button and
## duplicated the painted drop shadow into a dark blob hanging off the bottom edge.
const BUTTON_MARGIN: float = 26.0
const ROW_MARGIN_H: float = 72.0
const ROW_MARGIN_V: float = 60.0
const CARD_MARGIN: float = 28.0
const SIGN_MARGIN: float = 90.0

## 9-slice margins for the compact art. Each of those files draws its dark silhouette edge to
## edge precisely so these values only ever capture painted pixels.
const COMPACT_MARGIN: float = 40.0
const CARD_ART_MARGIN: float = 44.0
const HEADER_SIGN_MARGIN: float = 50.0
## slider_track.svg / slider_fill.svg are authored 96x28 with their groove symmetric about
## y=14, so a 14px vertical slice gives a top cap, a ZERO-height middle band and a bottom
## cap that re-butt into the groove exactly as drawn. Slicing vertically any other amount
## would scale one cap and duplicate the groove into both.
const SLIDER_MARGIN_H: float = 28.0
const SLIDER_MARGIN_V: float = 14.0
## hub_panel.svg draws a 26px corner radius inside a 10px contour, so a 32px slice clears
## the curve on every corner without cutting into the drop shadow.
const HUB_PANEL_MARGIN: float = 32.0
## hub_row.svg draws a 24px corner radius inside an 8px contour; 30px clears it.
const HUB_ROW_MARGIN: float = 30.0
## hub_button_green/cream draw a 33px inner radius inside a 6px contour. A 28px slice
## clears the curve while keeping two slice margins (56px) below the 60px height the
## compact hub layout gives its smallest tile at 854x480.
const HUB_BUTTON_MARGIN: float = 28.0

## Logo sign geometry, in the source SVG's own pixels. The wordmark is live text laid over
## this plank, so the title screen needs to know exactly where the sign's usable inner face
## is in order to place and fit the lettering. Anything outside this rect is plank, rim or
## foliage, and text drawn there would look like it was escaping the sign.
##
## The face is deliberately narrower than the carved rim (84..716): the four corner bolts
## sit at x=112 and x=688 with a 20px radius, so fitting the wordmark to the rim ran the
## last letters straight into the right-hand bolts.
const LOGO_SOURCE_SIZE: Vector2 = Vector2(800, 420)
const LOGO_INNER: Rect2 = Rect2(144, 118, 512, 220)


## Maps LOGO_INNER from source pixels into a displayed sign rect, so the logo lays out
## correctly at any size instead of assuming the 1280x720 design scale.
static func logo_inner_rect(displayed: Rect2) -> Rect2:
	var unit: float = displayed.size.x / LOGO_SOURCE_SIZE.x
	if unit <= 0.0:
		return displayed
	var scaled: Rect2 = Rect2(
		LOGO_INNER.position * unit,
		LOGO_INNER.size * unit
	)
	return Rect2(displayed.position + scaled.position, scaled.size)


## Returns the artwork for a character id, falling back to Ana so a roster typo shows a
## character rather than an empty frame.
static func character(character_id: String) -> Texture2D:
	return CHARACTERS.get(character_id, CHARACTERS["ana"]) as Texture2D


## The figure to show inside a circular portrait frame.
##
## The two Character Select choices map to the full 369x600 CHARACTER CARD crops, because
## that is the art the learner picked. A card is opaque, portrait-shaped scenery, so
## dropping one straight into a round avatar frame squares it off and crops the figure's
## head. The title-screen hero figures are the same two children drawn as standalone
## figures on a transparent ground, which is what a circular portrait actually wants.
static func portrait(character_id: String) -> Texture2D:
	match character_id:
		"boy": return TITLE_BOY
		"girl": return TITLE_GIRL
		_:
			# Legacy profile ids resolve to a current playable character rather than an
			# unrelated old avatar, so the Hub portrait always matches the 3D village.
			return TITLE_GIRL if CharacterProfiles.normalize_id(character_id) == "girl" else TITLE_BOY


## Returns the landmark art for a location id, or null when a location has none yet.
static func location(location_id: String) -> Texture2D:
	return LOCATIONS.get(location_id, null) as Texture2D


## Returns the Day 1 illustration for a StoryPicture art key, falling back to "unknown".
static func word(art_key: String) -> Texture2D:
	return WORDS.get(art_key, WORDS["unknown"]) as Texture2D


## 9-sliced button box. `inset` shifts the top/bottom margins so a pressed state can sit
## two pixels lower without a second texture.
##
## texture_margin_* controls the 9-slice border, but Godot also reads those same margins as
## the stylebox CONTENT margin. With a 58px border that gave every button a ~140px minimum
## height and pushed the title screen's action row off the bottom of the screen, so the
## content margins are set separately and kept to real padding.
static func button_box(texture: Texture2D, margin: float = BUTTON_MARGIN, tint: Color = Color.WHITE, inset: float = 0.0) -> StyleBoxTexture:
	var box: StyleBoxTexture = StyleBoxTexture.new()
	box.texture = texture
	box.modulate_color = tint
	box.texture_margin_left = margin
	box.texture_margin_right = margin
	box.texture_margin_top = margin + inset
	box.texture_margin_bottom = margin + inset
	box.content_margin_left = 30.0
	box.content_margin_right = 30.0
	box.content_margin_top = 10.0
	box.content_margin_bottom = 10.0
	# No StyleBox shadow here: only StyleBoxFlat exposes shadow_size / shadow_color in this
	# engine build, and a painted offset shadow cannot survive being 9-sliced (it gets
	# sampled into the corner slices and drawn once per corner, which is what put a dark
	# blob under every button before). Depth comes from the art's thick dark contour and
	# its inner bottom shade, both of which slice cleanly.
	box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	return box


## Green primary, cream secondary, tan tertiary. Buttons pass a style name, not a texture,
## so the whole game can be recoloured from this one function.
static func button_styles(kind: String) -> Dictionary:
	var texture: Texture2D = UI_BTN_CREAM
	match kind:
		"primary": texture = UI_BTN_GREEN
		"tan": texture = UI_BTN_TAN
	return {
		"normal": button_box(texture),
		"hover": button_box(texture, BUTTON_MARGIN, Color(1.06, 1.06, 1.06)),
		"pressed": button_box(texture, BUTTON_MARGIN, Color(0.86, 0.86, 0.86), 4.0),
		# A held button that is still under the pointer is drawn from "hover_pressed",
		# not "pressed". Without this key Godot falls through to a default stylebox, so
		# every textured button flashed a grey engine box for the whole duration of a
		# tap that started while hovering -- which on a touchscreen is every tap.
		"hover_pressed": button_box(texture, BUTTON_MARGIN, Color(0.86, 0.86, 0.86), 4.0),
		"disabled": button_box(texture, BUTTON_MARGIN, Color(0.72, 0.70, 0.66, 0.8)),
		"focus": StyleBoxEmpty.new(),
	}


## Parchment content card. Same split as button_box: the 46px slice border is not also
## the padding, or every card would claim a 92px minimum in each direction.
##
## The content margins MUST clear the parchment's own drawn inset. parchment_panel.svg
## draws its wood frame at x/y=4 and its parchment inset at x/y=26 with a 5px contour, so
## the visible border line sits about 28.5px in. The old margins were 20px horizontal and
## 14px vertical -- inside the border -- which is why every label on My Progress, In
## Progress and Level Complete had a line drawn straight through it.
static func card_box() -> StyleBoxTexture:
	var box: StyleBoxTexture = StyleBoxTexture.new()
	box.texture = UI_PARCHMENT
	box.texture_margin_left = CARD_MARGIN
	box.texture_margin_right = CARD_MARGIN
	box.texture_margin_top = CARD_MARGIN
	box.texture_margin_bottom = CARD_MARGIN
	box.content_margin_left = 20.0
	box.content_margin_right = 20.0
	box.content_margin_top = 14.0
	box.content_margin_bottom = 14.0
	box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	return box


## Carved wooden signboard, for banners and headers. `margin` is the 9-slice border; a
## smaller value lets a board hug its text instead of reserving a fixed 90px frame.
##
## Content margins clear the plank's own carved rim (wood_sign.svg draws its inner rim
## about 31px in). Padding less than that put the lettering on top of the rim.
static func sign_box(margin: float = SIGN_MARGIN) -> StyleBoxTexture:
	var box: StyleBoxTexture = StyleBoxTexture.new()
	box.texture = UI_WOOD_SIGN
	box.texture_margin_left = margin
	box.texture_margin_right = margin
	box.texture_margin_top = margin
	box.texture_margin_bottom = margin
	box.content_margin_left = 34.0
	box.content_margin_right = 34.0
	box.content_margin_top = 16.0
	box.content_margin_bottom = 16.0
	box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	return box


## Compact action button, for controls that cannot reach the 116px that BUTTON_MARGIN's 58px
## slice needs. 40px slice on silhouette-first art, so the drawn minimum is 80x80.
static func compact_button_styles(kind: String, tint: Color = Color.WHITE) -> Dictionary:
	var texture: Texture2D = UI_BTN_COMPACT_GREEN if kind == "primary" else UI_BTN_COMPACT_CREAM
	return {
		"normal": _slice(texture, COMPACT_MARGIN, COMPACT_MARGIN, 26.0, 26.0, 6.0, 6.0, tint),
		"hover": _slice(texture, COMPACT_MARGIN, COMPACT_MARGIN, 26.0, 26.0, 6.0, 6.0, Color(1.08, 1.08, 1.06)),
		"pressed": _slice(texture, COMPACT_MARGIN, COMPACT_MARGIN + 4.0, 26.0, 26.0, 6.0, 10.0, Color(0.84, 0.84, 0.82)),
		# See the note in button_styles(): without hover_pressed a held-and-hovered
		# button draws a default stylebox instead of its own pressed art.
		"hover_pressed": _slice(texture, COMPACT_MARGIN, COMPACT_MARGIN + 4.0, 26.0, 26.0, 6.0, 10.0, Color(0.84, 0.84, 0.82)),
		"disabled": _slice(texture, COMPACT_MARGIN, COMPACT_MARGIN, 26.0, 26.0, 6.0, 6.0, Color(0.70, 0.68, 0.64, 0.85)),
		"focus": StyleBoxEmpty.new(),
	}


## Theme icon pair for a CheckBox: carved parchment well, empty or carrying a bold green
## tick. Applied as CheckBox/icons/unchecked and CheckBox/icons/checked.
##
## The surrounding stylebox is cleared separately (see SettingsScreen) so the parchment card
## shows through and these two icons are the only marks the control draws. That is what the
## engine default could not do: it paints its own grey rounded rectangle and then its own
## grey tick on top, so both had to be replaced rather than just one.
static func checkbox_icon(checked: bool) -> Texture2D:
	return UI_CHECKBOX_ON if checked else UI_CHECKBOX_OFF


## Carved rail and green fill for an HSlider, plus the knob icon.
##
## Returns the track and fill StyleBoxes and sets the three grabber icons on `slider`, so a
## caller gets a fully dressed slider from one call. The track and the fill are the same
## authored geometry, so they line up to the pixel however wide the control is.
static func style_slider(slider: HSlider) -> void:
	var track: StyleBoxTexture = _slice(
		UI_SLIDER_TRACK, SLIDER_MARGIN_H, SLIDER_MARGIN_V, 0.0, 0.0, SLIDER_MARGIN_V, SLIDER_MARGIN_V)
	# The vertical content margins MUST repeat the 14px slice margin. StyleBoxTexture's
	# minimum height is texture_margin_top + content_margin_top, and HSlider draws the rail
	# at exactly that minimum. Left at 0 the minimum was 14px while the margins totalled 28,
	# so the box was smaller than its own caps and Godot drew nothing at all -- the rail was
	# invisible and only the knob appeared. Horizontally they stay 0: there the slice margin
	# alone supplies the correct minimum without inflating the track's width.
	slider.add_theme_stylebox_override("slider", track)

	var fill: StyleBoxTexture = _slice(
		UI_SLIDER_FILL, SLIDER_MARGIN_H, SLIDER_MARGIN_V, 0.0, 0.0, SLIDER_MARGIN_V, SLIDER_MARGIN_V)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill)

	# Icons rather than grabber styleboxes: a knob is a disc, and 9-slicing a disc to build
	# one produces the same smeared blob the button art originally had.
	slider.add_theme_icon_override("grabber", UI_SLIDER_THUMB)
	slider.add_theme_icon_override("grabber_highlight", UI_SLIDER_THUMB)
	slider.add_theme_icon_override("grabber_pressed", UI_SLIDER_THUMB)
	slider.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	# The rail is 28px tall and the knob 30px, so Godot's default grabber offset would centre
	# a 30px knob on a 28px rail and clip it by 1px top and bottom.
	slider.add_theme_constant_override("grabber_offset", 0)


## Character card face. `selected` only swaps the texture, so the selected card keeps the
## exact outline, corner radius and shadow of the other three.
static func character_card_box(selected: bool) -> StyleBoxTexture:
	return _slice(UI_CARD_GREEN if selected else UI_CARD_CREAM, CARD_ART_MARGIN, CARD_ART_MARGIN, 16.0, 16.0, 12.0, 12.0)


## Screen-header banner board.
static func header_sign_box() -> StyleBoxTexture:
	return _slice(UI_SIGN_BOARD, HEADER_SIGN_MARGIN, HEADER_SIGN_MARGIN, 30.0, 30.0, 8.0, 8.0)


## The header board for a banner that is only about 100px tall.
##
## header_sign_box() slices sign_board.svg at 50px, which is right for its carved corners
## but means a 100px banner has 2 x 50 = the whole height: the middle band collapses to
## zero and the top and bottom corner slices butt against each other, which shows as a dark
## seam and a smeared end. Slicing at 30 leaves a real middle band to stretch, so the
## gradient stays continuous across the full width.
static func banner_sign_box() -> StyleBoxTexture:
	return _slice(UI_SIGN_BOARD, 38.0, 38.0, 40.0, 40.0, 6.0, 6.0)


## Wide, short footer plank for the activity action bar.
##
## Its own asset rather than a stretched sign: the signs are 4:1, the footer is about 10:1,
## and 9-slicing a 4:1 texture into a 10:1 slot squashes the middle band vertically and
## stretches it horizontally at the same time, which flattens the grain. footer_plank.svg is
## authored at 7:1 so the distortion is small, and it carries the same carved silhouette,
## rim and corner bolts so header and footer still read as a matched pair.
const FOOTER_PLANK_MARGIN: float = 34.0

static func footer_plank_box(pad_h: float = 30.0, pad_v: float = 10.0) -> StyleBoxTexture:
	return _slice(UI_FOOTER_PLANK, FOOTER_PLANK_MARGIN, FOOTER_PLANK_MARGIN, pad_h, pad_h, pad_v, pad_v)


## Footer plank sized so the hint message clears the painted bolts.
##
## footer_plank.svg is 1006px wide with its bolts at cx 52 / cx 972, r 12 and a 5px stroke, so
## each bolt's painted outer edge sits 37.5px from its end of the art. The activity frame is
## 1240px wide (1280 less the 20px page margins), which scales that art by ~1.233 and puts the
## left bolt's outer edge at x~82 and the right bolt's at x~1180. footer_plank_box()'s flat 30px
## padding therefore started the hint text at x=30 -- underneath the left bolt, which is what
## made the message look like it was falling off the edge of the board.
##
## 92 clears the left bolt with ~10px to spare; 68 clears the right one, so CHECK still sits
## inside the carved rim rather than straddling the bolt.
static func footer_hint_box(pad_left: float = 92.0, pad_right: float = 68.0, pad_v: float = 10.0) -> StyleBoxTexture:
	return _slice(UI_FOOTER_PLANK, FOOTER_PLANK_MARGIN, FOOTER_PLANK_MARGIN, pad_left, pad_right, pad_v, pad_v)


## Wide footer plank whose grain NEVER stretches.
##
## wood_sign.svg is 4:1, so 9-slicing it across a full-width footer squashed the middle band
## vertically and stretched it horizontally at the same time -- the grain came out smeared
## and the corner bolts pulled apart. wood_plank.svg is authored tileable and used through
## AXIS_STRETCH_MODE_TILE, so the middle repeats instead of scaling, which keeps the grain
## the same size whatever width the footer is.
static func plank_box(pad_h: float = 30.0, pad_v: float = 10.0) -> StyleBoxTexture:
	var box: StyleBoxTexture = _slice(UI_WOOD_PLANK, 40.0, 40.0, pad_h, pad_h, pad_v, pad_v)
	box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	return box


## The hub's cream profile board. Padded generously because it holds a portrait, three
## text rows and two counters, none of which can afford to touch the carved contour.
## Horizontal padding was raised from 14 to 20 after the XP readout ran into the painted
## contour at 1280x720: the label was correctly sized, but its right edge sat exactly on
## the frame line.
static func hub_panel_box() -> StyleBoxTexture:
	return _slice(UI_HUB_PANEL, HUB_PANEL_MARGIN, HUB_PANEL_MARGIN, 20.0, 20.0, 12.0, 12.0)


## Hub menu-row states. The pressed states both darken AND sink by 3px, which is the depth
## cue the reference plank gives; `hover_pressed` is present for the same reason it is on
## button_styles(): Godot prefers it when a held row is still under the pointer, which on a
## touchscreen is every tap.
static func hub_row_styles() -> Dictionary:
	var rest: StyleBoxTexture = _slice(UI_HUB_ROW, HUB_ROW_MARGIN, HUB_ROW_MARGIN, 34.0, 34.0, 8.0, 8.0)
	var lift: StyleBoxTexture = _slice(UI_HUB_ROW, HUB_ROW_MARGIN, HUB_ROW_MARGIN, 34.0, 34.0, 8.0, 8.0,
		Color(1.07, 1.07, 1.05))
	var sink: StyleBoxTexture = _slice(UI_HUB_ROW, HUB_ROW_MARGIN, HUB_ROW_MARGIN + 3.0, 34.0, 34.0, 11.0, 11.0,
		Color(0.86, 0.84, 0.80))
	var muted: StyleBoxTexture = _slice(UI_HUB_ROW, HUB_ROW_MARGIN, HUB_ROW_MARGIN, 34.0, 34.0, 8.0, 8.0,
		Color(0.72, 0.70, 0.66, 0.85))
	return {
		"normal": rest,
		"hover": lift,
		"pressed": sink,
		"hover_pressed": sink,
		"disabled": muted,
		"focus": StyleBoxEmpty.new(),
	}


## Hub action-button states. `kind` is "primary" (green) or "secondary" (parchment cream).
## Content margins are deliberately separate from the 28px slice: the hero row carries an
## icon and two lines, while a utility tile sets its own fuller padding in screen code.
static func hub_button_styles(kind: String = "secondary") -> Dictionary:
	var texture: Texture2D = UI_HUB_BUTTON_GREEN if kind == "primary" else UI_HUB_BUTTON_CREAM
	return {
		"normal": _slice(texture, HUB_BUTTON_MARGIN, HUB_BUTTON_MARGIN, 22.0, 22.0, 8.0, 8.0),
		"hover": _slice(texture, HUB_BUTTON_MARGIN, HUB_BUTTON_MARGIN, 22.0, 22.0, 8.0, 8.0,
			Color(1.06, 1.06, 1.04)),
		"pressed": _slice(texture, HUB_BUTTON_MARGIN, HUB_BUTTON_MARGIN + 3.0, 22.0, 22.0, 11.0, 11.0,
			Color(0.88, 0.87, 0.83)),
		"hover_pressed": _slice(texture, HUB_BUTTON_MARGIN, HUB_BUTTON_MARGIN + 3.0, 22.0, 22.0, 11.0, 11.0,
			Color(0.88, 0.87, 0.83)),
		"disabled": _slice(texture, HUB_BUTTON_MARGIN, HUB_BUTTON_MARGIN, 22.0, 22.0, 8.0, 8.0,
			Color(0.73, 0.71, 0.67, 0.85)),
		"focus": StyleBoxEmpty.new(),
	}


## Horizontal plank, for the hub menu rows.
static func row_box() -> StyleBoxTexture:
	return _slice(UI_WOOD_ROW, ROW_MARGIN_H, ROW_MARGIN_V, 30.0, 30.0, 10.0, 10.0)


## The hero PLAY button plank. 54px border, generous content padding so the word has room.
static func play_button_box(tint: Color = Color.WHITE, inset: float = 0.0) -> StyleBoxTexture:
	return _slice(UI_BTN_PLAY, 54.0, 54.0 + inset, 40.0, 40.0, 16.0, 16.0 + inset, tint)


## Dark rounded tile behind the corner icon buttons.
static func tile_box() -> StyleBoxTexture:
	return _slice(UI_TILE_DARK, 44.0, 44.0, 22.0, 22.0, 8.0, 8.0)


## Generic 9-slice builder: texture margins slice the art, content margins are the real
## padding. Godot reads texture_margin_* as the stylebox content margin too, so these must
## always be set separately or every control inflates to the size of its border.
static func _slice(texture: Texture2D, margin_h: float, margin_v: float, pad_h: float, pad_h2: float, pad_v: float, pad_v2: float, tint: Color = Color.WHITE) -> StyleBoxTexture:
	var box: StyleBoxTexture = StyleBoxTexture.new()
	box.texture = texture
	box.modulate_color = tint
	box.texture_margin_left = margin_h
	box.texture_margin_right = margin_h
	box.texture_margin_top = margin_v
	box.texture_margin_bottom = margin_v
	box.content_margin_left = pad_h
	box.content_margin_right = pad_h2
	box.content_margin_top = pad_v
	box.content_margin_bottom = pad_v2
	box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	return box


## Shrinks a font size until `text` fits `max_width`, for art-backed surfaces where the
## lettering must never spill past the plank it sits on.
##
## Returns the largest size in [min_size, start_size] whose measured width fits. Used by
## the title logo, where the wordmark is drawn as live text over a painted sign and both
## lines have to share the sign's inner face.
static func fit_font_size(font: Font, text: String, max_width: float, start_size: int, min_size: int) -> int:
	return fit_font_size_box(font, text, Vector2(max_width, INF), start_size, min_size)


## As above, but also constrained by height. The logo lettering sits on a painted plank
## whose inner face has a fixed aspect, so fitting on width alone let a wide word like
## "WORD QUEST" grow tall enough to spill over the bottom rim. Both axes are checked here.
static func fit_font_size_box(font: Font, text: String, max_size: Vector2, start_size: int, min_size: int) -> int:
	if font == null or text.is_empty() or max_size.x <= 0.0:
		return start_size
	var size: int = start_size
	while size > min_size:
		var measured: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size)
		# font.get_height() rather than measured.y: Fredoka's ascender and descender push
		# the rendered line well past the glyph bounding box, which is why the wordmark
		# still cleared the plank's bottom rim when only the ink box was measured.
		var line_height: float = font.get_height(size)
		if measured.x <= max_size.x and (max_size.y <= 0.0 or line_height <= max_size.y):
			return size
		size -= 1
	return min_size


## A texture scaled into a TextureRect that keeps its aspect and ignores the source size,
## so one helper covers avatars, icons and word art at any box size.
static func sprite(texture: Texture2D, box: Vector2) -> TextureRect:
	var rect: TextureRect = TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = box
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## Self-check used by the test suite: every asset the library claims to expose must be a
## real texture with non-zero dimensions. Catches an SVG that imported to nothing.
static func verify() -> Dictionary:
	var problems: PackedStringArray = PackedStringArray()
	var groups: Dictionary = {
		"characters": CHARACTERS,
		"locations": LOCATIONS,
		"words": WORDS,
	}
	for key: String in groups:
		var table: Dictionary = groups[key]
		for id: String in table:
			var texture: Texture2D = table[id] as Texture2D
			if texture == null:
				problems.append("%s/%s is not a texture" % [key, id])
			elif texture.get_width() < 8 or texture.get_height() < 8:
				problems.append("%s/%s is %dx%d" % [key, id, texture.get_width(), texture.get_height()])
	var singles: Dictionary = {
		"theme": THEME,
		"avatar_frame": UI_AVATAR_FRAME,
		"btn_cream": UI_BTN_CREAM,
		"btn_green": UI_BTN_GREEN,
		"btn_tan": UI_BTN_TAN,
		"foliage": UI_FOLIAGE,
		"heart": UI_HEART,
		"padlock": UI_PADLOCK,
		"parchment": UI_PARCHMENT,
		"star": UI_STAR,
		"starburst": UI_STARBURST,
		"wood_plank": UI_WOOD_PLANK,
		"wood_row": UI_WOOD_ROW,
		"wood_sign": UI_WOOD_SIGN,
		"btn_compact_cream": UI_BTN_COMPACT_CREAM,
		"btn_compact_green": UI_BTN_COMPACT_GREEN,
		"card_cream": UI_CARD_CREAM,
		"card_green": UI_CARD_GREEN,
		"checkbox_off": UI_CHECKBOX_OFF,
		"checkbox_on": UI_CHECKBOX_ON,
		"slider_track": UI_SLIDER_TRACK,
		"slider_fill": UI_SLIDER_FILL,
		"slider_thumb": UI_SLIDER_THUMB,
		"sign_board": UI_SIGN_BOARD,
		"hub_panel": UI_HUB_PANEL,
		"hub_row": UI_HUB_ROW,
		"hub_button_green": UI_HUB_BUTTON_GREEN,
		"hub_button_cream": UI_HUB_BUTTON_CREAM,
		"activity_icon_sound": UI_ACTIVITY_SOUND,
		"activity_icon_sentence": UI_ACTIVITY_SENTENCE,
		"hub_vignette": UI_HUB_VIGNETTE,
		"bg_char_select": BG_CHAR_SELECT,
		"title_art": TITLE_ART,
		"char_select_header": CHAR_SELECT_HEADER,
		"char_card_boy": CHAR_CARD_BOY,
		"char_card_girl": CHAR_CARD_GIRL,
		"char_select_plaque": CHAR_SELECT_PLAQUE,
		"char_select_start": CHAR_SELECT_START,
		"bg_far": BG_FAR,
		"bg_near": BG_NEAR,
		"bg_sky": BG_SKY,
	}
	for key: String in singles:
		if singles[key] == null:
			problems.append("%s is missing" % key)
	return {
		"problems": problems,
		"characters": CHARACTERS.size(),
		"locations": LOCATIONS.size(),
		"words": WORDS.size(),
		"single_textures": singles.size(),
	}
