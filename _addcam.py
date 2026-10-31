p = r'C:\Maglambing-Word-Quest\scripts\ui\CharacterSelect.gd'
s = open(p, encoding='utf-8').read()
old = '\tgirl_preview = _create_preview("girl", Vector3(1.7, 0.0, 0.0))\n'
new = old + '''
	# Setup Selection Camera
	var cam = Camera3D.new()
	cam.name = "SelectionCamera"
	cam.position = Vector3(0.0, 1.0, 4.6)
	cam.rotation_degrees = Vector3(-6, 0, 0)
	cam.fov = 50.0
	cam.current = true
	village.add_child(cam)
'''
assert old in s
s = s.replace(old,new,1)
open(p,'w',encoding='utf-8').write(s)
print('done')
