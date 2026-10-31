extends SceneTree
## ONE-OFF. Rasterizes the Girl skin SVG source into the PNG the game imports.

const SOURCE: String = "res://assets/models/characters/kenney/skaterFemaleGirl.svg"
const TARGET: String = "res://assets/models/characters/kenney/skaterFemaleGirl.png"


func _init() -> void:
	var svg: String = FileAccess.get_file_as_string(SOURCE)
	if svg.is_empty():
		push_error("rasterize_girl_skin: cannot read %s" % SOURCE)
		quit(1)
		return
	var image: Image = Image.new()
	var error: Error = image.load_svg_from_string(svg, 1.0)
	if error != OK:
		push_error("rasterize_girl_skin: SVG load failed (%d)." % error)
		quit(1)
		return
	if image.save_png(TARGET) != OK:
		push_error("rasterize_girl_skin: cannot write %s" % TARGET)
		quit(1)
		return
	print("rasterize_girl_skin: wrote %s (%dx%d)" % [TARGET, image.get_width(), image.get_height()])
	quit(0)
