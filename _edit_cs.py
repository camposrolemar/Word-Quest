p = r'C:\Maglambing-Word-Quest\scripts\ui\CharacterSelect.gd'
s = open(p).read()
s = s.replace('@onready var boy_button: Button = $UI_Layer/CharacterRow/BoyButton',
              '@onready var boy_button: Button = $UI_Layer/BoyButton')
s = s.replace('@onready var girl_button: Button = $UI_Layer/CharacterRow/GirlButton',
              '@onready var girl_button: Button = $UI_Layer/GirlButton')
old = """	player = CharacterBody3D.new()
	player.set_script(player_script)
	player.name = "Preview" + id.capitalize()
	player.position = pos

	# Add to world before configuring
	village.add_child(player)

	# Configuration
	VillageWorld.configure_avatar(player, id)
	player.simulate_physics = false"""
new = """	player = CharacterBody3D.new()
	player.set_script(player_script)
	player.name = "Preview" + id.capitalize()
	player.position = pos

	# Configure before adding so _ready() builds the correct model/skin/scale.
	VillageWorld.configure_avatar(player, id)
	player.simulate_physics = false

	village.add_child(player)"""
assert old in s, 'old block not found'
s = s.replace(old,new)
old2 = """	var cam = Camera3D.new()
	cam.name = "SelectionCamera"
	cam.position = Vector3(0.0, 2.0, 6.0)
	cam.rotation_degrees = Vector3(-12, 0, 0)
	cam.current = true
	village.add_child(cam)"""
new2 = """	var cam = Camera3D.new()
	cam.name = "SelectionCamera"
	cam.position = Vector3(0.0, 1.1, 4.6)
	cam.rotation_degrees = Vector3(-8, 0, 0)
	cam.fov = 55.0
	cam.current = true
	village.add_child(cam)"""
assert old2 in s, 'old2 block not found'
s = s.replace(old2,new2)
s = s.replace('header.add_theme_font_size_override("font_size", 48)','header.add_theme_font_size_override("font_size", 34)')
s = s.replace('btn.add_theme_font_size_override("font_size", 24)','btn.add_theme_font_size_override("font_size", 20)')
open(p,'w').write(s)
print('done')
