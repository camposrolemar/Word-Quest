extends Node
## Windowed visual QA capture of the parish church cross at three distances.
##
##   Godot.exe --path <project> --resolution 1280x720 \
##       scenes/tools/capture_church_cross.tscn
##
## Uses the real production VillageWorld and its real ParishChurch geometry. Only the
## inspection camera moves; no church, material or cross is substituted.

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const OUT_DIR_SUFFIX: String = "church_cross"
const SITE: Vector3 = Vector3(-11.0, 0.0, -34.0)
## Local cross at (0, ~9.2, 3.725) -> world.
const CROSS_LOOK: Vector3 = Vector3(-11.0, 9.25, -30.275)

var _out_dir: String = ""
var _world: Node3D = null
var _cam: Camera3D = null
var _written: int = 0


func _ready() -> void:
	_out_dir = "%s/%s" % [ReviewPaths.build_screenshots(), OUT_DIR_SUFFIX]
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_world = (load(WORLD_SCENE) as PackedScene).instantiate() as Node3D
	if _world == null:
		push_error("capture_church_cross: VillageWorld did not instantiate")
		get_tree().quit(1)
		return
	_world.set("hub_mode", true)
	add_child(_world)
	_cam = Camera3D.new()
	_cam.name = "CrossInspectionCamera"
	_cam.fov = 50.0
	_cam.current = true
	_world.add_child(_cam)
	await _frames(30)
	await _shot("close", Vector3(SITE.x, 8.5, SITE.z + 12.0))
	await _shot("mid", Vector3(SITE.x + 3.0, 7.0, SITE.z + 20.0))
	await _shot("wide", Vector3(SITE.x + 8.0, 5.0, SITE.z + 28.0))
	print("capture_church_cross: %d written" % _written)
	get_tree().quit(0 if _written == 3 else 1)


func _shot(tag: String, position: Vector3) -> void:
	_cam.position = position
	_cam.look_at(CROSS_LOOK, Vector3.UP)
	await _frames(10)
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	if image == null:
		push_error("capture_church_cross: no image for %s" % tag)
		return
	var path: String = "%s/%s.png" % [_out_dir, tag]
	if image.save_png(path) != OK:
		push_error("capture_church_cross: could not write %s" % path)
		return
	_written += 1
	print("capture_church_cross: wrote %s" % path)


func _frames(count: int) -> void:
	for index: int in count:
		await get_tree().process_frame
