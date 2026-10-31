p = r'C:\Maglambing-Word-Quest\scripts\ui\CharacterSelect.gd'
s = open(p, encoding='utf-8').read()

# onready paths
s = s.replace('@onready var boy_button: Button = $UI_Layer/CharacterRow/BoyButton',
              '@onready var boy_button: Button = $UI_Layer/BoyButton')
s = s.replace('@onready var girl_button: Button = $UI_Layer/CharacterRow/GirlButton',
              '@onready var girl_button: Button = $UI_Layer/GirlButton')

# configure before add
s = s.replace('\t# Add to world before configuring\n\tvillage.add_child(player)\n\t\n\t# Configuration\n\tVillageWorld.configure_avatar(player, id)\n\tplayer.simulate_physics = false',
              '\tVillageWorld.configure_avatar(player, id)\n\tplayer.model_scale = 0.45\n\tplayer.simulate_physics = false\n\n\tvillage.add_child(player)')

# camera
s = s.replace('\tcam.position = Vector3(0.0, 2.0, 6.0)\n\tcam.rotation_degrees = Vector3(-12, 0, 0)\n\tcam.current = true',
              '\tcam.position = Vector3(0.0, 1.0, 4.6)\n\tcam.rotation_degrees = Vector3(-6, 0, 0)\n\tcam.fov = 50.0\n\tcam.current = true')

# preview positions
s = s.replace('boy_preview = _create_preview("boy", Vector3(-2.0, 0.0, 0.0))',
              'boy_preview = _create_preview("boy", Vector3(-1.7, 0.0, 0.0))')
s = s.replace('girl_preview = _create_preview("girl", Vector3(2.0, 0.0, 0.0))',
              'girl_preview = _create_preview("girl", Vector3(1.7, 0.0, 0.0))')

# header font size
s = s.replace('header.add_theme_font_size_override("font_size", 48)',
              'header.add_theme_font_size_override("font_size", 34)')

# name input font size
s = s.replace('\tname_input.add_theme_color_override("font_color", Color(0.157, 0.090, 0.039))',
              '\tname_input.add_theme_color_override("font_color", Color(0.157, 0.090, 0.039))\n\tname_input.add_theme_font_size_override("font_size", 18)')

open(p,'w',encoding='utf-8').write(s)
print('done')
