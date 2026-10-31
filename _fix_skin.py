p = r'C:\Maglambing-Word-Quest\scripts\gameplay\player\player_3d.gd'
s = open(p).read()
old = """		for mesh_node: Node in ModelLibrary.collect_nodes_of_class(visual, "MeshInstance3D"):
		var mi = mesh_node as MeshInstance3D
		# Clear any existing material overrides to ensure the new one takes
		mi.material_override = null 
		mi.material_override = material
		# Also attempt to set surface materials for maximum compatibility
		for i in mi.get_surface_count():
			mi.set_surface_override_material(i, material)"""
new = """		for mesh_node: Node in ModelLibrary.collect_nodes_of_class(visual, "MeshInstance3D"):
		var mi = mesh_node as MeshInstance3D
		# Clear any existing material overrides to ensure the new one takes
		mi.material_override = null
		mi.material_override = material
		# Also attempt to set surface materials for maximum compatibility
		var surface_count: int = 0
		if mi.mesh != null:
			surface_count = mi.mesh.get_surface_count()
		for i in range(surface_count):
			mi.set_surface_override_material(i, material)"""
assert old in s, 'old not found'
s = s.replace(old,new)
open(p,'w').write(s)
print('done')
