extends CanvasLayer
## Minimal pure-black loading overlay for WORD QUEST.
##
## Keeps the asynchronous loading, scene transition and fade behaviour intact; only
## the visual presentation is a plain black screen with centered text and a subtle
## animated indicator.

signal loading_finished

var destination: String = ""

var _root: Control = null
var _spinner: Label = null
var _stage_label: Label = null
var _progress_bar: ProgressBar = null
var _spin_tween: Tween = null

func _ready() -> void:
	_build()
	if _root != null:
		_root.modulate.a = 0.0
		var reveal: Tween = create_tween()
		reveal.tween_property(_root, "modulate:a", 1.0, 0.10).set_trans(Tween.TRANS_SINE)
	_start_animation()

func _build() -> void:
	_root = Control.new()
	_root.name = "LoadingRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	var bg: ColorRect = ColorRect.new()
	bg.color = Color(0.0, 0.0, 0.0, 1.0)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)

	var col: VBoxContainer = VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 12)
	col.set_anchors_preset(Control.PRESET_CENTER)
	col.offset_left = -220.0
	col.offset_right = 220.0
	col.offset_top = -84.0
	col.offset_bottom = 84.0
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(col)

	var title: Label = Label.new()
	title.text = "WORD QUEST"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", Color(1.0, 0.97, 0.90))
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(title)

	var msg: Label = Label.new()
	msg.text = "Preparing Your Adventure..."
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.add_theme_font_size_override("font_size", 18)
	msg.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85))
	msg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(msg)

	# Stage line: names the work the router is actually doing right now
	# (resources / village build / finalizing), set via set_stage_text().
	_stage_label = Label.new()
	_stage_label.text = ""
	_stage_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stage_label.add_theme_font_size_override("font_size", 20)
	_stage_label.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85))
	_stage_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_stage_label)

	# Subtle animated dots indicator.
	_spinner = Label.new()
	_spinner.text = "•"
	_spinner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_spinner.add_theme_font_size_override("font_size", 28)
	_spinner.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.85))
	_spinner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_spinner)

	_progress_bar = ProgressBar.new()
	_progress_bar.custom_minimum_size = Vector2(220.0, 8.0)
	_progress_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_progress_bar.visible = false
	_progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_progress_bar)

func _start_animation() -> void:
	if _spinner == null:
		return
	# Gentle dot-pulse: cycle through 1..3 dots.
	var tween: Tween = create_tween().set_loops()
	tween.tween_callback(func() -> void:
		if is_instance_valid(_spinner):
			var n: int = int(_spinner.text.length()) % 3 + 1
			_spinner.text = ".".repeat(n)
	)
	tween.tween_interval(0.4)

func set_stage_text(text: String) -> void:
	if _stage_label != null:
		_stage_label.text = text

func update_progress(ratio: float) -> void:
	if _progress_bar == null:
		return
	if ratio > 0.0:
		_progress_bar.visible = true
	_progress_bar.value = clampf(ratio * 100.0, 0.0, 100.0)

func fade_out() -> void:
	if _root != null and is_instance_valid(_root):
		var tween: Tween = create_tween()
		tween.tween_property(_root, "modulate:a", 0.0, 0.25).set_trans(Tween.TRANS_SINE)
		tween.tween_callback(func() -> void:
			loading_finished.emit()
			queue_free()
		)
	else:
		loading_finished.emit()
		queue_free()
