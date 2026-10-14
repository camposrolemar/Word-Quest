extends Node
## DIAGNOSTIC TOOL - renders every hand-authored SVG so the art can be proof-read before
## it is wired into any screen. Writes one contact sheet per group.
##
## Not part of the game. Run it windowed (no --headless) so a real renderer is available:
##
##   & "C:\dev\godot\Godot.exe" --path "C:\Maglambing-Word-Quest" --quit-after 900 scenes/tools/art_sheet.tscn
##
## Exists because Godot rasterises SVG through ThorVG, which implements only a subset of
## SVG 1.1. Filters such as feTurbulence can silently vanish or turn solid black, and the
## only reliable way to know is to look at the real pixels.
##
## Renders into the ROOT window with content scaling disabled: the project uses
## canvas_items stretching, so the root viewport is otherwise pinned to the 1280x720
## design size and anything wider falls off the right edge. A SubViewport was tried first
## and its texture captured only the background, not the child controls.

const OUT_DIR: String = "res://build/screenshots/"

const SHEETS: Array = [
	{"name": "ui", "title": "UI", "dir": "res://assets/art/ui/"},
	{"name": "characters", "title": "CHARACTERS", "dir": "res://assets/art/characters/"},
	{"name": "locations", "title": "LOCATIONS", "dir": "res://assets/art/locations/"},
	{"name": "words", "title": "DAY 1 WORDS", "dir": "res://assets/art/words/"},
	{"name": "backgrounds", "title": "BACKDROPS", "dir": "res://assets/art/backgrounds/"},
]

const VIEW: Vector2 = Vector2(1280, 720)
const CELL: Vector2 = Vector2(190, 140)
const COLUMNS: int = 6
const GUTTER: float = 12.0
const MARGIN: float = 14.0


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))

	# 1:1 pixels, otherwise the design-size stretch scales the sheet and clips it.
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	get_window().size = Vector2i(int(VIEW.x), int(VIEW.y))

	var total: int = 0
	for sheet: Dictionary in SHEETS:
		total += _list(str(sheet["dir"])).size()
	print("ART SHEET %d textures across %d sheets" % [total, SHEETS.size()])

	# Warm-up. Switching content_scale_mode reallocates the root render target, and the
	# first grab after that returned only the background colour. Burn a throwaway capture
	# so every real sheet is taken from a settled viewport.
	var warm: ColorRect = ColorRect.new()
	warm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	warm.color = Color(0, 0, 0)
	get_tree().root.add_child(warm)
	for frame: int in 20:
		await get_tree().process_frame
	var warm_image: Image = get_tree().root.get_texture().get_image()
	print("ART SHEET warmup %dx%d" % [warm_image.get_width(), warm_image.get_height()])
	warm.queue_free()

	for sheet: Dictionary in SHEETS:
		await _render_sheet(sheet)

	print("ART SHEET DONE")
	get_tree().quit(0)


func _render_sheet(sheet: Dictionary) -> void:
	var names: PackedStringArray = _list(str(sheet["dir"]))

	var root: ColorRect = ColorRect.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.color = Color(0.14, 0.19, 0.16)
	get_tree().root.add_child(root)

	var caption: Label = Label.new()
	caption.text = "%s  (%d files)" % [str(sheet["title"]).to_upper(), names.size()]
	caption.position = Vector2(MARGIN, 10.0)
	caption.size = Vector2(VIEW.x - 40.0, 30.0)
	caption.add_theme_font_size_override("font_size", 22)
	caption.add_theme_color_override("font_color", Color(0.99, 0.82, 0.30))
	root.add_child(caption)

	var y: float = 50.0
	var x: float = MARGIN
	for file_name: String in names:
		var texture: Texture2D = load(str(sheet["dir"]) + file_name) as Texture2D
		if texture == null:
			push_warning("ART SHEET missing texture for %s" % file_name)

		# Checkerboard so transparent regions are obvious instead of guessed.
		var checker: CheckerPaint = CheckerPaint.new()
		checker.position = Vector2(x, y)
		checker.size = CELL
		root.add_child(checker)

		if texture != null:
			var sprite: TextureRect = TextureRect.new()
			sprite.texture = texture
			sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			sprite.position = Vector2(x, y)
			sprite.size = CELL
			root.add_child(sprite)

		var label_node: Label = Label.new()
		label_node.text = file_name.get_basename()
		label_node.position = Vector2(x, y + CELL.y + 2.0)
		label_node.size = Vector2(CELL.x, 18.0)
		label_node.add_theme_font_size_override("font_size", 13)
		label_node.add_theme_color_override("font_color", Color(0.93, 0.91, 0.86))
		root.add_child(label_node)

		x += CELL.x + GUTTER
		if (x + CELL.x) > (VIEW.x - MARGIN):
			x = MARGIN
			y += CELL.y + 34.0

	for frame: int in 8:
		await get_tree().process_frame

	var image: Image = get_tree().root.get_texture().get_image()
	if image == null:
		print("ART SHEET FAILED %s: no image" % str(sheet["name"]))
	else:
		var path: String = "%sart_%s.png" % [OUT_DIR, str(sheet["name"])]
		var error: int = image.save_png(path)
		print("ART SHEET %s -> %s (%dx%d err=%d)" % [
			str(sheet["name"]), path, image.get_width(), image.get_height(), error])

	root.queue_free()
	for frame: int in 3:
		await get_tree().process_frame


func _list(dir_path: String) -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	var directory: DirAccess = DirAccess.open(dir_path)
	if directory == null:
		push_warning("ART SHEET cannot open %s" % dir_path)
		return names
	for file_name: String in directory.get_files():
		if file_name.ends_with(".svg"):
			names.append(file_name)
	names.sort()
	return names
