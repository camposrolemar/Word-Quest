p = r'C:\Maglambing-Word-Quest\scenes\ui\CharacterSelect.tscn'
s = open(p).read()

# Make BoyButton chunky with custom min size
s = s.replace('''[node name="BoyButton" type="Button" parent="UI_Layer"]
anchor_left = 0.20
anchor_top = 0.70
anchor_right = 0.325
anchor_bottom = 0.78
grow_horizontal = 2
grow_vertical = 2
custom_minimum_size = Vector2(120, 56)
text = "BOY"''',
'''[node name="BoyButton" type="Button" parent="UI_Layer"]
anchor_left = 0.20
anchor_top = 0.70
anchor_right = 0.325
anchor_bottom = 0.78
grow_horizontal = 2
grow_vertical = 2
custom_minimum_size = Vector2(150, 64)
script = ExtResource("2_chunky")
text = "BOY"''')

s = s.replace('''[node name="GirlButton" type="Button" parent="UI_Layer"]
anchor_left = 0.675
anchor_top = 0.70
anchor_right = 0.80
anchor_bottom = 0.78
grow_horizontal = 2
grow_vertical = 2
custom_minimum_size = Vector2(120, 56)
text = "GIRL"''',
'''[node name="GirlButton" type="Button" parent="UI_Layer"]
anchor_left = 0.675
anchor_top = 0.70
anchor_right = 0.80
anchor_bottom = 0.78
grow_horizontal = 2
grow_vertical = 2
custom_minimum_size = Vector2(150, 64)
script = ExtResource("2_chunky")
text = "GIRL"''')

open(p,'w').write(s)
print('done')
