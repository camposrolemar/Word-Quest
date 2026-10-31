p = r'C:\Maglambing-Word-Quest\scenes\ui\CharacterSelect.tscn'
s = open(p).read()

old = '''[node name="CharacterRow" type="HBoxContainer" parent="UI_Layer"]
anchors_preset = 8
anchor_left = 0.5
anchor_top = 0.3
anchor_right = 0.5
anchor_bottom = 0.6
grow_horizontal = 2
grow_vertical = 2
alignment = 1
theme_override_constants/separation = 100

[node name="BoyButton" type="Button" parent="UI_Layer/CharacterRow"]
custom_minimum_size = Vector2(200, 80)
text = "BOY"

[node name="GirlButton" type="Button" parent="UI_Layer/CharacterRow"]
custom_minimum_size = Vector2(200, 80)
text = "GIRL"
'''

new = '''[node name="BoyButton" type="Button" parent="UI_Layer"]
anchor_left = 0.18
anchor_top = 0.70
anchor_right = 0.38
anchor_bottom = 0.78
grow_horizontal = 2
grow_vertical = 2
custom_minimum_size = Vector2(120, 56)
text = "BOY"

[node name="GirlButton" type="Button" parent="UI_Layer"]
anchor_left = 0.62
anchor_top = 0.70
anchor_right = 0.82
anchor_bottom = 0.78
grow_horizontal = 2
grow_vertical = 2
custom_minimum_size = Vector2(120, 56)
text = "GIRL"
'''

assert old in s, 'old scene block not found'
s = s.replace(old,new)

# Header reduce height
s = s.replace('''[node name="Header" type="Label" parent="UI_Layer"]
anchors_preset = 5
anchor_left = 0.5
anchor_top = 0.05
anchor_right = 0.5
anchor_bottom = 0.15''',
'''[node name="Header" type="Label" parent="UI_Layer"]
anchors_preset = 5
anchor_left = 0.5
anchor_top = 0.02
anchor_right = 0.5
anchor_bottom = 0.10''')

# NamePrompt
s = s.replace('''anchor_top = 0.65
anchor_right = 0.5
anchor_bottom = 0.7''',
'''anchor_top = 0.79
anchor_right = 0.5
anchor_bottom = 0.84''')

# NameInput
s = s.replace('''anchor_top = 0.72
anchor_right = 0.65
anchor_bottom = 0.8''',
'''anchor_top = 0.85
anchor_right = 0.65
anchor_bottom = 0.91''')

# StartButton
s = s.replace('''anchor_top = 0.85
anchor_right = 0.65
anchor_bottom = 0.95''',
'''anchor_top = 0.92
anchor_right = 0.65
anchor_bottom = 0.98''')

open(p,'w').write(s)
print('done')
