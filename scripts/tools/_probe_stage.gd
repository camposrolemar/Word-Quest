extends Node

var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("probe_stage")
	get_tree().current_scene = null
	WordCornerSimulate.suppress_navigation = true
	GameState.reset_progress()
	GameState.set_profile("AWD", "girl")
	await get_tree().process_frame
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var scene_path: String = "res://scenes/ui/WordCornerSimulate.tscn"
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--scene="):
			scene_path = argument.substr(8)
	var screen: Control = (load(scene_path) as PackedScene).instantiate() as Control
	viewport.add_child(screen)
	for frame: int in 8:
		await get_tree().process_frame
	var girl: Node3D = screen.find_child("WordCornerGuide", true, false) as Node3D
	var bag: Node3D = screen.find_child("BlueSchoolBag", true, false) as Node3D
	var cam: Camera3D = screen.find_child("HomeCamera", true, false) as Camera3D
	print("STAGE girl pos=%s rot_y=%.2f visible=%s" % [
		str(girl.position) if girl != null else "null",
		girl.rotation.y if girl != null else -1.0,
		str(girl.visible) if girl != null else "?"])
	print("STAGE bag pos=%s rot_y=%.2f scale=%s" % [
		str(bag.position) if bag != null else "null",
		bag.rotation.y if bag != null else -1.0,
		str(bag.scale) if bag != null else "?"])
	if cam != null:
		print("STAGE cam pos=%s rot=%s fov=%.1f current=%s" % [
			str(cam.global_position), str(cam.rotation), cam.fov, str(cam.current)])
		if girl != null:
			for label: String in ["feet", "head"]:
				var local: Vector3 = Vector3.ZERO if label == "feet" else Vector3(0, 1.45, 0)
				var world: Vector3 = girl.to_global(local)
				var proj: Vector2 = cam.unproject_position(world)
				print("STAGE proj %s world=%s screen=%s" % [label, str(world), str(proj)])
		if bag != null:
			var bworld: Vector3 = bag.to_global(Vector3(0, 0.2, 0))
			print("STAGE proj bag world=%s screen=%s" % [str(bworld), str(cam.unproject_position(bworld))])
	WordCornerSimulate.suppress_navigation = false
	_save.finish()
	get_tree().quit(0)
