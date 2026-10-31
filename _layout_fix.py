p = r'C:\Maglambing-Word-Quest\scripts\ui\CharacterSelect.gd'
s = open(p).read()
s = s.replace('boy_preview = _create_preview("boy", Vector3(-2.0, 0.0, 0.0))',
              'boy_preview = _create_preview("boy", Vector3(-1.7, 0.0, 0.0))')
s = s.replace('girl_preview = _create_preview("girl", Vector3(2.0, 0.0, 0.0))',
              'girl_preview = _create_preview("girl", Vector3(1.7, 0.0, 0.0))')
s = s.replace('\tplayer.model_scale = 0.62\n', '\tplayer.model_scale = 0.45\n')
s = s.replace('\tcam.position = Vector3(0.0, 1.05, 3.9)\n\tcam.rotation_degrees = Vector3(-7, 0, 0)\n\tcam.fov = 52.0',
              '\tcam.position = Vector3(0.0, 1.0, 4.6)\n\tcam.rotation_degrees = Vector3(-6, 0, 0)\n\tcam.fov = 50.0')
open(p,'w').write(s)
print('done')
