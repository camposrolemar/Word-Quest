class_name CheckerPaint
extends Control
## Small helper for the art contact sheet: draws a checkerboard so transparent regions in
## an SVG are obvious instead of being indistinguishable from the tile background.

const SQUARE: float = 16.0


func _draw() -> void:
	var light: Color = Color(0.34, 0.36, 0.34)
	var dark: Color = Color(0.28, 0.30, 0.28)
	var columns: int = int(ceil(size.x / SQUARE))
	var rows: int = int(ceil(size.y / SQUARE))
	for row: int in rows:
		for column: int in columns:
			var shade: Color = light if (row + column) % 2 == 0 else dark
			draw_rect(Rect2(column * SQUARE, row * SQUARE, SQUARE, SQUARE), shade, true)
