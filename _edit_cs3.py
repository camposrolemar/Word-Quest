p = r'C:\Maglambing-Word-Quest\scripts\ui\CharacterSelect.gd'
s = open(p).read()

# scale up preview models before add_child: insert after configure_avatar line in _create_preview
s = s.replace('\tVillageWorld.configure_avatar(player, id)\n\tplayer.simulate_physics = false',
              '\tVillageWorld.configure_avatar(player, id)\n\tplayer.model_scale = 0.62\n\tplayer.simulate_physics = false')

# camera adjust
s = s.replace('\tcam.position = Vector3(0.0, 1.1, 4.6)\n\tcam.rotation_degrees = Vector3(-8, 0, 0)\n\tcam.fov = 55.0',
              '\tcam.position = Vector3(0.0, 1.05, 3.9)\n\tcam.rotation_degrees = Vector3(-7, 0, 0)\n\tcam.fov = 52.0')

open(p,'w').write(s)
print('done')
