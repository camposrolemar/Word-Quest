extends SceneTree
## Reports the production HUD's laid-out labels and whether any two of them overlap.
##
##   Godot.exe --headless --path <project> --script res://scripts/tools/verify_hud.gd
##
## The village's HUD is built in code, so a control that was never given its own vertical band
## draws straight over its neighbour and the result is unreadable text with no error and no
## warning. That was the case for the movement legend, which sat in the same full-width top rect
## as the screen title; this tool measures the laid-out rectangles and names the pairs that
## collide instead of leaving it to be noticed in a screenshot.
##
## Exits non-zero when two visible controls carrying text overlap, so the check can gate a change.

const SCENE_PATH: String = "res://scenes/gameplay/VillageWorld.tscn"


func _initialize() -> void:
	var packed: PackedScene = load(SCENE_PATH)
	if packed == null:
		push_error("verify_hud: cannot load %s" % SCENE_PATH)
		quit(1)
		return
	var world: Node = packed.instantiate()
	root.add_child(world)
	var frames: int = 0
	while frames < 12:
		await process_frame
		frames += 1
	var root_control: Control = null
	var layer: Node = world.get_node_or_null("HUD")
	if layer != null:
		root_control = layer.get_node_or_null("HUDRoot") as Control
	if root_control == null:
		push_error("verify_hud: no HUD/HUDRoot node")
		quit(1)
		return
	quit(_report(root_control))


func _report(hud: Control) -> int:
	print("")
	print("=== HUD controls (rect in the HUD's own space) ===")
	var labelled: Array[Control] = []
	for child: Node in hud.get_children():
		var control: Control = child as Control
		if control == null:
			continue
		var text: String = ""
		if control is Label:
			text = (control as Label).text
		elif control is Button:
			text = (control as Button).text
		var font_size: int = control.get_theme_font_size("font_size")
		print("  %-12s %-6s visible=%-5s rect=(%7.1f, %6.1f, %7.1f x %5.1f)  font=%d" % [
			control.name, control.get_class(), str(control.visible),
			control.global_position.x, control.global_position.y,
			control.size.x, control.size.y, font_size,
		])
		print("               text=%s" % ("\"%s\"" % text if text != "" else "(none)"))
		if control.visible and text != "":
			labelled.append(control)

	print("")
	print("=== Overlapping visible text controls ===")
	var overlaps: int = 0
	for a: int in labelled.size():
		for b: int in range(a + 1, labelled.size()):
			var first: Control = labelled[a]
			var second: Control = labelled[b]
			var shared: Rect2 = Rect2(first.global_position, first.size).intersection(
				Rect2(second.global_position, second.size)
			)
			if shared.size.x <= 0.0 or shared.size.y <= 0.0:
				continue
			overlaps += 1
			print("  %s  +  %s  ->  %0.1f x %0.1f px of shared area" % [
				first.name, second.name, shared.size.x, shared.size.y,
			])
	if overlaps == 0:
		print("  (none)")
	return 0 if overlaps == 0 else 1
