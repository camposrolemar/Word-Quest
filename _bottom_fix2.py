p = r'C:\Maglambing-Word-Quest\scenes\ui\CharacterSelect.tscn'
s = open(p).read()

# NamePrompt
s = s.replace('anchor_top = 0.80\nanchor_right = 0.5\nanchor_bottom = 0.84',
              'anchor_top = 0.78\nanchor_right = 0.5\nanchor_bottom = 0.82')
# NameInput
s = s.replace('anchor_top = 0.85\nanchor_right = 0.65\nanchor_bottom = 0.90',
              'anchor_top = 0.83\nanchor_right = 0.65\nanchor_bottom = 0.89')
# StartButton
s = s.replace('anchor_top = 0.92\nanchor_right = 0.65\nanchor_bottom = 0.97',
              'anchor_top = 0.91\nanchor_right = 0.65\nanchor_bottom = 0.985')

# Add custom_minimum_size to StartButton and BackButton lines
s = s.replace('script = ExtResource("2_chunky")\ntext = "BACK"',
              'script = ExtResource("2_chunky")\ncustom_minimum_size = Vector2(0, 48)\ntext = "BACK"')
s = s.replace('script = ExtResource("2_chunky")\ntext = "START MY JOURNEY"',
              'script = ExtResource("2_chunky")\ncustom_minimum_size = Vector2(0, 54)\ntext = "START MY JOURNEY"')

open(p,'w').write(s)
print('done')
