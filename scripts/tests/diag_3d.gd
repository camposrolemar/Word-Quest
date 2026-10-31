extends Node3D

func _ready() -> void:
	var viewport = get_viewport()
	if viewport == null:
		print("Diag: No viewport found")
		return
	
	print("Diag: Viewport size: ", viewport.size)
	
	var cam = Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0, 2, 5)
	cam.look_at(Vector3.ZERO)
	cam.current = true
	
	var light = DirectionalLight3D.new()
	add_child(light)
	light.rotation_degrees = Vector3(-45, 45, 0)
	
	var mesh_inst = MeshInstance3D.new()
	var box = BoxMesh.new()
	box.size = Vector3(1, 1, 1)
	mesh_inst.mesh = box
	
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color.RED
	mesh_inst.material_override = mat
	
	add_child(mesh_inst)
	print("Diag: Minimal 3D setup complete. Red box at (0,0,0), camera at (0,2,5)")
