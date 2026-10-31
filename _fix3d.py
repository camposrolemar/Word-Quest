p = r'C:\Maglambing-Word-Quest\scripts\ui\CharacterSelect.gd'
s = open(p, encoding='utf-8').read()

old = '''	var world_scene = load(VILLAGE_WORLD_SCENE)
	village = world_scene.instantiate()
	village.hub_mode = true
	viewport.add_child(village)
	
	# --- CRITICAL: Remove gameplay entities from presentation ---
	# Hide the default gameplay player that comes with VillageWorld.tscn
	var default_player = village.get_node_or_null("Player")
	if default_player:
		default_player.visible = false
		default_player.process_mode = Node.PROCESS_MODE_DISABLED
	
	# Hide any NPCs that might have spawned
	for child in village.get_children():
		if "NPC" in child.name or (child is Player3D and child != boy_preview and child != girl_preview):
			child.visible = false
			child.process_mode = Node.PROCESS_MODE_DISABLED
	# -----------------------------------------------------------
	
	# 2. Configure lighting and environment
	village._setup_sun()
	village._setup_hub_camera()
	
	# 3. Create Previews
	boy_preview = _create_preview("boy", Vector3(-1.7, 0.0, 0.0))
	girl_preview = _create_preview("girl", Vector3(1.7, 0.0, 0.0))'''

new = '''	var world_scene = load(VILLAGE_WORLD_SCENE)
	village = world_scene.instantiate()
	# Free the default gameplay player before entering the tree, so hub_mode is
	# already true when _enter_tree runs (mirrors PlayerHub._build_village_backdrop).
	var default_player = village.get_node_or_null("Player")
	if default_player != null:
		default_player.free()
	village.hub_mode = true
	viewport.add_child(village)
	
	# Hide any NPCs that might have spawned.
	for child in village.get_children():
		if "NPC" in child.name:
			child.visible = false
			child.process_mode = Node.PROCESS_MODE_DISABLED
	
	# Create Previews
	boy_preview = _create_preview("boy", Vector3(-1.7, 0.0, 0.0))
	girl_preview = _create_preview("girl", Vector3(1.7, 0.0, 0.0))'''

assert old in s
s = s.replace(old,new)

open(p,'w',encoding='utf-8').write(s)
print('done')
