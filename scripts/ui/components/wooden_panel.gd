extends PanelContainer
## Reusable wooden signpost/parchment panel.
## Outer wood frame with inner parchment inset.

@export var wood_margin: int = 8

func _ready() -> void:
	# Named ui_theme, not theme: a local `theme` shadows PanelContainer's inherited theme.
	var ui_theme: UITheme = UITheme.new()
	ui_theme._post_init()

	# Outer wood frame
	self.add_theme_stylebox_override("panel", ui_theme.stylebox_wooden_panel)

	# Inner parchment margin
	self.add_theme_constant_override("margin_top", ui_theme.stylebox_wooden_panel.border_width_top + wood_margin)
	self.add_theme_constant_override("margin_bottom", ui_theme.stylebox_wooden_panel.border_width_bottom + wood_margin)
	self.add_theme_constant_override("margin_left", ui_theme.stylebox_wooden_panel.border_width_left + wood_margin)
	self.add_theme_constant_override("margin_right", ui_theme.stylebox_wooden_panel.border_width_right + wood_margin)

	# Add inner parchment panel as child
	var parchment: PanelContainer = PanelContainer.new()
	parchment.name = "ParchmentInset"
	parchment.add_theme_stylebox_override("panel", ui_theme.stylebox_parchment_inset)
	# Purely decorative: the parchment is added last, so with the default STOP filter it
	# would sit over any content child and eat its taps. Children are hit-tested before
	# their parent, so IGNORE here costs nothing and keeps the inset from blocking them.
	parchment.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parchment.anchors_preset = Control.PRESET_FULL_RECT
	parchment.offset_left = 0
	parchment.offset_top = 0
	parchment.offset_right = 0
	parchment.offset_bottom = 0
	add_child(parchment)

