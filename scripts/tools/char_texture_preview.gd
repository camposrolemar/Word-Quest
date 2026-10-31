extends Node3D

const MODEL_PATH: String = "res://assets/models/characters/kenney/characterMedium.fbx"
const BOY_TEX: String = "C:/Maglambing-Word-Quest-review/build/screenshots/uv_reference/schoolboy_corrected.png"
const GIRL_TEX: String = "C:/Maglambing-Word-Quest-review/build/screenshots/uv_reference/schoolgirl_corrected.png"
const OUT_DIR: String = "C:/Maglambing-Word-Quest-review/build/screenshots/char_preview_corrected"

var _model: Node3D = null
var _cam: Camera3D = null

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	# Camera
	_cam = Camera3D.new()
	_cam.fov = 30.0
	_cam.position = Vector3(0, 1.0, 2.2)
	add_child(_cam)
	# Light
	var light: DirectionalLight3D = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-30, 40, 0)
	add_child(light)
	# Render boy
	await _render_one(BOY_TEX, "boy")
	# Render girl
	await _render_one(GIRL_TEX, "girl")
	get_tree().quit()

func _render_one(tex_path: String, label: String) -> void:
	# remove previous model
	if _model != null and is_instance_valid(_model):
		_model.queue_free()
		await get_tree().process_frame
	var packed: PackedScene = load(MODEL_PATH) as PackedScene
	_model = packed.instantiate() as Node3D
	# apply texture
	var meshes: Array = []
	_collect_meshes(_model, meshes)
	if meshes.size() > 0:
		var mi: MeshInstance3D = meshes[0] as MeshInstance3D
		var img: Image = Image.load_from_file(tex_path)
		var tex: ImageTexture = ImageTexture.create_from_image(img)
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_texture = tex
		mat.roughness = 0.9
		mat.metallic = 0.0
		mi.material_override = mat
	_model.scale = Vector3.ONE * 1.0
	add_child(_model)
	# center model: move down so camera frames it
	_model.position = Vector3(0, 0, 0)
	# capture 3 angles
	var angles: Array = [0.0, 90.0, 180.0]
	var names: Array = ["front", "side", "back"]
	for i in 3:
		_model.rotation_degrees = Vector3(0, angles[i], 0)
		_cam.look_at_from_position(_cam.position, Vector3(0, 0.9, 0))
		for f in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image: Image = get_viewport().get_texture().get_image()
		if image != null:
			image.save_png("%s/%s_%s.png" % [OUT_DIR, label, names[i]])
			print("saved ", label, " ", names[i], " ", image.get_width(), "x", image.get_height())
		else:
			push_error("no viewport image for " + label + " " + names[i])

func _collect_meshes(node: Node, out: Array) -> void:
	if node is MeshInstance3D:
		out.append(node)
	for c in node.get_children():
		_collect_meshes(c, out)
