class_name WordQuestStyles
extends RefCounted
## Global design-system facade. Loads the shared .tres StyleBoxFlat / StyleBoxTexture
## resources and returns duplicates so no caller can mutate a shared style by accident.

const Palette = preload("res://resources/ui/theme/WordQuestColors.gd")

const CARD_SOFT = preload("res://resources/ui/styles/card_soft.tres")
const CARD_ELEVATED = preload("res://resources/ui/styles/card_elevated.tres")
const PANEL_INSTRUCTION = preload("res://resources/ui/styles/panel_instruction.tres")
const FEEDBACK_SUCCESS = preload("res://resources/ui/styles/panel_feedback_success.tres")
const FEEDBACK_RETRY = preload("res://resources/ui/styles/panel_feedback_retry.tres")
const PANEL_WOODEN = preload("res://resources/ui/styles/panel_wooden.tres")
const SIGNPOST_WOOD = preload("res://resources/ui/styles/signpost_wood.tres")
const PRIMARY_NORMAL = preload("res://resources/ui/styles/button_primary_normal.tres")
const PRIMARY_HOVER = preload("res://resources/ui/styles/button_primary_hover.tres")
const PRIMARY_PRESSED = preload("res://resources/ui/styles/button_primary_pressed.tres")
const SECONDARY = preload("res://resources/ui/styles/button_secondary.tres")
const DISABLED = preload("res://resources/ui/styles/button_disabled.tres")
const HINT = preload("res://resources/ui/styles/button_hint.tres")
const WOODEN_SIGN = preload("res://resources/ui/styles/wooden_sign.tres")
const WOODEN_SIGN_COMPACT = preload("res://resources/ui/styles/wooden_sign_compact.tres")


static func duplicate(style: Resource) -> Resource:
	return style.duplicate()


static func flat(fill: Color, radius: float) -> StyleBoxFlat:
	var box: StyleBoxFlat = CARD_SOFT.duplicate() as StyleBoxFlat
	box.bg_color = fill
	var r: int = int(round(radius))
	box.corner_radius_top_left = r
	box.corner_radius_top_right = r
	box.corner_radius_bottom_left = r
	box.corner_radius_bottom_right = r
	return box


static func card_soft() -> StyleBoxFlat:
	return CARD_SOFT.duplicate() as StyleBoxFlat


static func card_elevated() -> StyleBoxFlat:
	return CARD_ELEVATED.duplicate() as StyleBoxFlat


static func instruction() -> StyleBoxFlat:
	return PANEL_INSTRUCTION.duplicate() as StyleBoxFlat


static func wooden() -> StyleBoxFlat:
	return PANEL_WOODEN.duplicate() as StyleBoxFlat


static func feedback(success: bool) -> StyleBoxFlat:
	return (FEEDBACK_SUCCESS if success else FEEDBACK_RETRY).duplicate() as StyleBoxFlat


## Shared button states. `kind` is "primary", "secondary", "hint" or "disabled".
static func button(kind: String = "secondary", state: String = "normal") -> StyleBoxFlat:
	var base: StyleBoxFlat
	match kind:
		"primary":
			base = (PRIMARY_PRESSED if state == "pressed" or state == "hover_pressed"
				else PRIMARY_HOVER if state == "hover" or state == "focus"
				else PRIMARY_NORMAL) as StyleBoxFlat
		"hint":
			base = HINT.duplicate() as StyleBoxFlat
			if state == "hover" or state == "focus":
				base.bg_color = base.bg_color.lightened(0.06)
			elif state == "pressed" or state == "hover_pressed":
				base.bg_color = base.bg_color.darkened(0.12)
			return base
		"disabled":
			base = DISABLED as StyleBoxFlat
		_:
			base = SECONDARY as StyleBoxFlat
			if state == "hover" or state == "focus":
				base = CARD_SOFT as StyleBoxFlat
	return base.duplicate() as StyleBoxFlat


## Wood-inspired signpost face with distinct state handling.
static func signpost(fill: Color, state: String = "normal") -> StyleBoxFlat:
	var box: StyleBoxFlat = SIGNPOST_WOOD.duplicate() as StyleBoxFlat
	var face: Color = fill
	match state:
		"hover", "focus":
			face = fill.lightened(0.07)
		"pressed", "hover_pressed":
			face = fill.darkened(0.14)
		"practiced", "correct":
			face = Palette.GREEN_LIGHT
			box.border_color = Palette.GREEN_DEEP
		"wrong":
			face = Palette.CORAL
			box.border_color = Palette.CORAL_EDGE
		"disabled":
			face = fill.lerp(Color(0.78, 0.78, 0.78), 0.35)
	box.bg_color = face
	return box


## Two-choice answer cards share the sign language with a slightly larger radius.
static func answer(fill: Color, edge: Color, state: String = "normal") -> StyleBoxFlat:
	var box: StyleBoxFlat = signpost(fill, state)
	box.corner_radius_top_left = 14
	box.corner_radius_top_right = 14
	box.corner_radius_bottom_left = 14
	box.corner_radius_bottom_right = 14
	box.border_color = edge
	if state == "correct" or state == "wrong":
		box.border_width_left = 4
		box.border_width_right = 4
	return box


static func marker(practiced: bool) -> StyleBoxFlat:
	var box: StyleBoxFlat = CARD_SOFT.duplicate() as StyleBoxFlat
	box.bg_color = Color(0.34, 0.68, 0.34) if practiced else Color(0.95, 0.90, 0.80)
	box.border_color = Color(0.38, 0.23, 0.10)
	box.corner_radius_top_left = 12
	box.corner_radius_top_right = 12
	box.corner_radius_bottom_left = 12
	box.corner_radius_bottom_right = 12
	box.content_margin_left = 6.0
	box.content_margin_right = 6.0
	box.content_margin_top = 2.0
	box.content_margin_bottom = 2.0
	return box


static func wooden_sign() -> StyleBoxTexture:
	return WOODEN_SIGN.duplicate() as StyleBoxTexture


## Smaller nine-patch margins for compact panels such as the ROAD hub hero.
static func wooden_sign_compact() -> StyleBoxTexture:
	return WOODEN_SIGN_COMPACT.duplicate() as StyleBoxTexture
