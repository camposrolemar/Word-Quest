p = r'C:\Maglambing-Word-Quest\scripts\ui\CharacterSelect.gd'
s = open(p).read()
s = s.replace('\tname_input.add_theme_font_override("font", display_font)\n\tname_input.add_theme_color_override("font_color", Color(0.157, 0.090, 0.039))',
              '\tname_input.add_theme_font_override("font", display_font)\n\tname_input.add_theme_color_override("font_color", Color(0.157, 0.090, 0.039))\n\tname_input.add_theme_font_size_override("font_size", 18)')
open(p,'w').write(s)
print('done')
