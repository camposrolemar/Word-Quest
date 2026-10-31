extends Node

const OUT_DIR: String = "C:/Maglambing-Word-Quest-review/build/screenshots/ui_polish_preview"

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	# Baseline: current TitleScreen
	await _capture_title_baseline()
	# Preview: button variants with PressFeedback (already attached by UIKit.button)
	await _capture_button_preview()
	get_tree().quit()

func _capture_title_baseline() -> void:
	var packed: PackedScene = load("res://scenes/ui/TitleScreen.tscn") as PackedScene
	var screen: Node = packed.instantiate()
	add_child(screen)
	UiKit_begin(screen)
	for i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(OUT_DIR + "/title_baseline.png")
		print("saved title_baseline ", img.get_width(), "x", img.get_height())
	screen.queue_free()
	await get_tree().process_frame

func _capture_button_preview() -> void:
	# Build a simple column of buttons using UIKit.button (PressFeedback auto-attached)
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var bg: ColorRect = ColorRect.new()
	bg.color = Color(0.95, 0.93, 0.88, 1)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var col: VBoxContainer = VBoxContainer.new()
	col.position = Vector2(200, 120)
	col.add_theme_constant_override("separation", 24)
	root.add_child(col)
	for spec in [["GREEN PRIMARY", true], ["CREAM SECONDARY", false], ["TAN", false]]:
		var btn: Button = UIKit.button(str(spec[0]), bool(spec[1]), Vector2(320, 96), 22)
		col.add_child(btn)
	UiKit_begin(root)
	for i in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(OUT_DIR + "/button_variants_preview.png")
		print("saved button_variants_preview ", img.get_width(), "x", img.get_height())

func UiKit_begin(node: Node) -> void:
	if node is CanvasItem:
		UIKit.begin_for(node as CanvasItem)
