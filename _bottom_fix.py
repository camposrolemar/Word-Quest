p = r'C:\Maglambing-Word-Quest\scenes\ui\CharacterSelect.tscn'
s = open(p).read()

# Boy/Girl buttons slightly up
s = s.replace('anchor_top = 0.72\nanchor_right = 0.325\nanchor_bottom = 0.80',
              'anchor_top = 0.70\nanchor_right = 0.325\nanchor_bottom = 0.78')
s = s.replace('anchor_top = 0.72\nanchor_right = 0.80\nanchor_bottom = 0.80',
              'anchor_top = 0.70\nanchor_right = 0.80\nanchor_bottom = 0.78')

# Name label
s = s.replace('anchor_top = 0.83\nanchor_right = 0.5\nanchor_bottom = 0.88',
              'anchor_top = 0.80\nanchor_right = 0.5\nanchor_bottom = 0.84')
# Name input
s = s.replace('anchor_top = 0.89\nanchor_right = 0.65\nanchor_bottom = 0.94',
              'anchor_top = 0.85\nanchor_right = 0.65\nanchor_bottom = 0.90')
# Start button
s = s.replace('anchor_top = 0.95\nanchor_right = 0.65\nanchor_bottom = 0.99',
              'anchor_top = 0.92\nanchor_right = 0.65\nanchor_bottom = 0.97')

open(p,'w').write(s)
print('done')
