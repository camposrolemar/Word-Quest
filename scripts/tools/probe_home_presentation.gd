extends Node
## QA probe: where does the production HOME girl land on screen?
## Windowed only. Prints the projected head/torso/feet for several camera
## variants and saves one screenshot per variant.

const HomePresentation = preload("res://scripts/ui/components/home_word_corner_presentation.gd")

var _out_dir: String = ReviewPaths.build_screenshots() + "/session_1_home/explore_flow"
var _guard: TestSaveGuard = null


func _ready() -> void:
	_guard = TestSaveGuard.new("probe_home_presentation")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	var host: Control = Control.new()
	host.size = Vector2(1280, 720)
	add_child(host)
	var presentation: HomePresentation = HomePresentation.new()
	host.add_child(presentation)
	presentation.build()
	var camera: Camera3D = presentation.find_child("HomeCamera", true, false) as Camera3D
	var girl: Node3D = presentation.find_child("WordCornerGuide", true, false) as Node3D
	if camera == null or girl == null:
		print("PROBE FAILED: camera=%s girl=%s" % [camera, girl])
		get_tree().quit(1)
		return

	var base_pos: Vector3 = camera.global_position
	var base_look: Vector3 = base_pos + (-camera.global_transform.basis.z) * 5.0
	var variants: Array = [
		{"tag": "A_default", "pos": base_pos, "look": base_look},
		{"tag": "B_x_plus_1", "pos": base_pos + Vector3(1.0, 0.0, 0.0), "look": base_look},
		{"tag": "C_x_plus_2", "pos": base_pos + Vector3(2.0, 0.0, 0.0), "look": base_look},
		{"tag": "D_x_plus_1_z_minus_1", "pos": base_pos + Vector3(1.0, 0.0, -1.0), "look": base_look},
		{"tag": "E_x_plus_2_look_right", "pos": base_pos + Vector3(2.0, 0.0, 0.0),
			"look": base_look + Vector3(1.0, 0.0, 0.0)},
	]
	for variant: Dictionary in variants:
		camera.look_at_from_position(variant["pos"] as Vector3, variant["look"] as Vector3, Vector3.UP)
		for _frame: int in 4:
			await get_tree().process_frame
		_report(str(variant["tag"]), camera, girl)
		await RenderingServer.frame_post_draw
		var image: Image = get_tree().root.get_texture().get_image()
		if image != null:
			var path: String = "%s/probe_%s_%dx%d.png" % [
				_out_dir, str(variant["tag"]), image.get_width(), image.get_height()]
			if image.save_png(path) == OK:
				print("CAPTURE OK   %s" % path)

	# Leave the default camera in place for any later capture.
	camera.look_at_from_position(base_pos, base_look, Vector3.UP)
	if not _guard.finish():
		get_tree().quit(1)
		return
	get_tree().quit(0)


func _report(tag: String, camera: Camera3D, girl: Node3D) -> void:
	var feet: Vector2 = camera.unproject_position(girl.global_position)
	var torso: Vector2 = camera.unproject_position(girl.global_position + Vector3(0, 0.75, 0))
	var head: Vector2 = camera.unproject_position(girl.global_position + Vector3(0, 1.35, 0))
	print("PROBE %s: feet=(%.0f, %.0f) torso=(%.0f, %.0f) head=(%.0f, %.0f) viewport=%s" % [
		tag, feet.x, feet.y, torso.x, torso.y, head.x, head.y,
		str(get_viewport().get_visible_rect().size)])
