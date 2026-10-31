p = r'C:\Maglambing-Word-Quest\scenes\ui\CharacterSelect.tscn'
s = open(p).read()

# BoyButton anchors
old_boy = '''[node name="BoyButton" type="Button" parent="UI_Layer"]
anchor_left = 0.18
anchor_top = 0.70
anchor_right = 0.38
anchor_bottom = 0.78'''
new_boy = '''[node name="BoyButton" type="Button" parent="UI_Layer"]
anchor_left = 0.20
anchor_top = 0.72
anchor_right = 0.325
anchor_bottom = 0.80'''
assert old_boy in s
s = s.replace(old_boy,new_boy)

old_girl = '''[node name="GirlButton" type="Button" parent="UI_Layer"]
anchor_left = 0.62
anchor_top = 0.70
anchor_right = 0.82
anchor_bottom = 0.78'''
new_girl = '''[node name="GirlButton" type="Button" parent="UI_Layer"]
anchor_left = 0.675
anchor_top = 0.72
anchor_right = 0.80
anchor_bottom = 0.80'''
assert old_girl in s
s = s.replace(old_girl,new_girl)

# NamePrompt / NameInput / StartButton anchors: shift down
s = s.replace('anchor_top = 0.79\nanchor_right = 0.5\nanchor_bottom = 0.84',
              'anchor_top = 0.83\nanchor_right = 0.5\nanchor_bottom = 0.88')
s = s.replace('anchor_top = 0.85\nanchor_right = 0.65\nanchor_bottom = 0.91',
              'anchor_top = 0.89\nanchor_right = 0.65\nanchor_bottom = 0.94')
s = s.replace('anchor_top = 0.92\nanchor_right = 0.65\nanchor_bottom = 0.98',
              'anchor_top = 0.95\nanchor_right = 0.65\nanchor_bottom = 0.99')

open(p,'w').write(s)
print('done')
