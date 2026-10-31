p = r'C:\Maglambing-Word-Quest\scripts\ui\CharacterSelect.gd'
s = open(p).read()
s = s.replace('@onready var boy_button: Button = $UI_Layer/CharacterRow/BoyButton',
              '@onready var boy_button: Button = $UI_Layer/BoyButton')
s = s.replace('@onready var girl_button: Button = $UI_Layer/CharacterRow/GirlButton',
              '@onready var girl_button: Button = $UI_Layer/GirlButton')

# move configure before add_child
s = s.replace('\t# Add to world before configuring\n\tvillage.add_child(player)\n\t\n\t# Configuration\n\tVillageWorld.configure_avatar(player, id)\n\tplayer.simulate_physics = false',
              '\t# Configure before adding so _ready() builds the correct model/skin/scale.\n\tVillageWorld.configure_avatar(player, id)\n\tplayer.simulate_physics = false\n\n\tvillage.add_child(player)')

# camera
s = s.replace('\tcam.position = Vector3(0.0, 2.0, 6.0)\n\tcam.rotation_degrees = Vector3(-12, 0, 0)\n\tcam.current = true',
              '\tcam.position = Vector3(0.0, 1.1, 4.6)\n\tcam.rotation_degrees = Vector3(-8, 0, 0)\n\tcam.fov = 55.0\n\tcam.current = true')

s = s.replace('header.add_theme_font_size_override("font_size", 48)','header.add_theme_font_size_override("font_size", 34)')
s = s.replace('btn.add_theme_font_size_override("font_size", 24)','btn.add_theme_font_size_override("font_size", 20)')

open(p,'w').write(s)
print('done')
