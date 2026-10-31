extends Node
## Rasterises the project's branded Android launcher icons from the landing-page
## logo plank (`assets/art/ui/logo_sign.svg`) and the Fredoka display face.
##
## The full lockup on the landing page does not survive at 48 px, so the installed
## icon uses a faithful square adaptation: the same carved wooden plank, tropical
## foliage, sky palette and heavy rounded lettering, with the initials "WQ".
##
## The adaptive foreground is deliberately scaled to 62% of its canvas. Android only
## guarantees the central 66% of an adaptive layer survives the launcher mask, so a
## full-bleed foreground would have its plank ends and foliage clipped on a circular
## launcher. The legacy 512/192 icons stay full-bleed because they are the unmasked
## square fallback.

const LOGO_SIGN: Texture2D = preload("res://assets/art/ui/logo_sign.svg")
const FREDOKA: FontFile = preload("res://assets/fonts/Fredoka-Variable.ttf")

const SKY_BLUE: Color = Color(0.23, 0.66, 0.94)
const INK_BLUE: Color = Color(0.12, 0.31, 0.55)
const OUTLINE: Color = Color(0.98, 0.95, 0.86)

## Fraction of the 432 px adaptive canvas the whole lockup may occupy.
const ADAPTIVE_SAFE_SCALE: float = 0.62

var _written: int = 0


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/art/ui")
	await _render_set(512, "full", "res://assets/art/ui/app_icon_512.png", 1.0)
	await _render_set(192, "full", "res://assets/art/ui/app_icon_192.png", 1.0)
	await _render_set(
		432, "foreground", "res://assets/art/ui/app_icon_foreground_432.png",
		ADAPTIVE_SAFE_SCALE
	)
	await _render_set(432, "background", "res://assets/art/ui/app_icon_background_432.png", 1.0)
	print("rasterize_branding_icons: wrote %d files." % _written)
	get_tree().quit(0)


func _render_set(size: int, mode: String, path: String, composition_scale: float) -> void:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(size, size)
	viewport.transparent_bg = (mode == "foreground")
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)

	var root: Control = Control.new()
	root.size = Vector2(size, size)
	viewport.add_child(root)

	if mode != "foreground":
		var background: ColorRect = ColorRect.new()
		background.color = SKY_BLUE
		background.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.add_child(background)

	if mode != "background":
		var composition_size: float = float(size) * composition_scale
		var composition: Control = Control.new()
		composition.size = Vector2(composition_size, composition_size)
		composition.position = Vector2(
			(float(size) - composition_size) * 0.5,
			(float(size) - composition_size) * 0.5
		)
		root.add_child(composition)

		var sign: TextureRect = TextureRect.new()
		sign.texture = LOGO_SIGN
		sign.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sign.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sign.set_anchors_preset(Control.PRESET_FULL_RECT)
		sign.offset_left = composition_size * 0.08
		sign.offset_top = composition_size * 0.16
		sign.offset_right = -composition_size * 0.08
		sign.offset_bottom = -composition_size * 0.16
		composition.add_child(sign)

		var label: Label = Label.new()
		label.text = "WQ"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.set_anchors_preset(Control.PRESET_FULL_RECT)
		label.add_theme_font_override("font", _display_face())
		label.add_theme_font_size_override("font_size", int(composition_size * 0.30))
		label.add_theme_color_override("font_color", INK_BLUE)
		label.add_theme_color_override("font_outline_color", OUTLINE)
		# The first pass used 1.6% of the canvas; at 48 px the cream outline swallowed
		# the blue fill and the monogram read as a pale smear. 0.8% leaves the heavy
		# Fredoka stroke dominant at every launcher size.
		label.add_theme_constant_override("outline_size", maxi(1, int(composition_size * 0.008)))
		composition.add_child(label)

	for _frame: int in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	if image != null and image.save_png(path) == OK:
		_written += 1
		print("rasterize_branding_icons: %s (%dx%d)" % [path, size, size])
	else:
		push_error("rasterize_branding_icons: could not write %s" % path)
	viewport.queue_free()
	await get_tree().process_frame


## Fredoka opens at its Light (300) default. The WQ monogram needs the same heavy
## display weight as the in-game headings or the wooden sign reads as thin and weak.
func _display_face() -> Font:
	var variation: FontVariation = FontVariation.new()
	variation.base_font = FREDOKA
	variation.variation_opentype = {2003265652: 700}
	variation.variation_embolden = 0.03
	return variation
