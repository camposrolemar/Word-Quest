p = r'C:\Maglambing-Word-Quest\scripts\gameplay\player\player_3d.gd'
s = open(p).read()
import re
old = '\t\tfor i in mi.get_surface_count():\n\t\t\tmi.set_surface_override_material(i, material)'
new = '\t\tvar surface_count: int = 0\n\t\tif mi.mesh != null:\n\t\t\tsurface_count = mi.mesh.get_surface_count()\n\t\tfor i in range(surface_count):\n\t\t\tmi.set_surface_override_material(i, material)'
assert old in s
s = s.replace(old,new)
open(p,'w').write(s)
print('done')
