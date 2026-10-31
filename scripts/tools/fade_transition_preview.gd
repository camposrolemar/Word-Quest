extends Node

const OUT_DIR: String = "C:/Maglambing-Word-Quest-review/build/screenshots/fade_preview"

var _overlay: ColorRect
var _panel_a: ColorRect
var _panel_b: ColorRect
var _button: Button
var _showing_a: bool = true
var _busy: bool = false

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	# Two sample full-screen panels
	_panel_a = ColorRect.new()
	_panel_a.color = Color(0.92, 0.88, 0.78, 1)
	_panel_a.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_panel_a)
	var la: Label = Label.new()
	la.text = "PANEL A — TITLE"
	la.add_theme_font_size_override("font_size", 48)
	la.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	la.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	la.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel_a.add_child(la)

	_panel_b = ColorRect.new()
	_panel_b.color = Color(0.78, 0.88, 0.92, 1)
	_panel_b.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel_b.visible = false
	add_child(_panel_b)
	var lb: Label = Label.new()
	lb.text = "PANEL B — MENU"
	lb.add_theme_font_size_override("font_size", 48)
	lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lb.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel_b.add_child(lb)

	# Button
	_button = Button.new()
	_button.text = "FADE SWAP"
	_button.position = Vector2(500, 620)
	_button.custom_minimum_size = Vector2(280, 64)
	_button.pressed.connect(_on_pressed)
	add_child(_button)

	# Overlay on top
	_overlay = ColorRect.new()
	_overlay.color = Color(0, 0, 0, 0)
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_overlay)

	# Capture baseline (Panel A visible)
	for i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img0: Image = get_viewport().get_texture().get_image()
	if img0 != null:
		img0.save_png(OUT_DIR + "/fade_baseline_panel_a.png")
		print("saved fade_baseline_panel_a")
	# Auto-trigger the fade after a short delay so the animation runs without input.
	await get_tree().create_timer(1.0).timeout
	_on_pressed()
	# Keep window open briefly then quit.
	await get_tree().create_timer(1.0).timeout
	get_tree().quit()

func _on_pressed() -> void:
	if _busy:
		return
	_busy = true
	_button.disabled = true
	var tween: Tween = create_tween()
	# Fade to black
	tween.tween_property(_overlay, "color:a", 1.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	# Swap panels at peak
	tween.tween_callback(_swap_panels)
	# Capture at peak (fully opaque) — deferred
	tween.tween_callback(_capture_peak)
	# Fade back
	tween.tween_property(_overlay, "color:a", 0.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_finish)

func _swap_panels() -> void:
	_showing_a = not _showing_a
	_panel_a.visible = _showing_a
	_panel_b.visible = not _showing_a

func _capture_peak() -> void:
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	var img: Image = get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(OUT_DIR + "/fade_peak_opaque.png")
		print("saved fade_peak_opaque")

func _finish() -> void:
	_busy = false
	_button.disabled = false
	# capture final
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(OUT_DIR + "/fade_final_panel_b.png")
		print("saved fade_final_panel_b")
