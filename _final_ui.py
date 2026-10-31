p = r'C:\Maglambing-Word-Quest\scripts\ui\CharacterSelect.gd'
s = open(p).read()

# NamePrompt contrast/size in _style_ui: add handling for header? NamePrompt is $UI_Layer/NamePrompt
s = s.replace('\theader.add_theme_font_size_override("font_size", 34)',
              '\theader.add_theme_font_size_override("font_size", 34)\n\tvar name_prompt: Label = $UI_Layer/NamePrompt\n\tname_prompt.add_theme_font_override("font", display_font)\n\tname_prompt.add_theme_font_size_override("font_size", 18)\n\tname_prompt.add_theme_color_override("font_color", Color(0.224, 0.153, 0.094))')

# Start disabled color more readable
s = s.replace('\tstart_button.text = "START MY JOURNEY"',
              '\tstart_button.text = "START MY JOURNEY"\n\tstart_button.add_theme_color_override("font_disabled_color", Color(0.45, 0.38, 0.30))')

# Update _refresh_selection_visuals to use checkmark indicator
old = '''func _refresh_selection_visuals() -> void:
	_selection_state["boy"] = (_selected_id == "boy")
	_selection_state["girl"] = (_selected_id == "girl")
	boy_button.modulate = Color.WHITE if _selected_id == "boy" else Color(0.7, 0.7, 0.7)
	girl_button.modulate = Color.WHITE if _selected_id == "girl" else Color(0.7, 0.7, 0.7)'''
new = '''func _refresh_selection_visuals() -> void:
	_selection_state["boy"] = (_selected_id == "boy")
	_selection_state["girl"] = (_selected_id == "girl")
	boy_button.text = "BOY  ✓" if _selected_id == "boy" else "BOY"
	girl_button.text = "GIRL  ✓" if _selected_id == "girl" else "GIRL"
	boy_button.modulate = Color.WHITE if _selected_id == "boy" else Color(0.78, 0.78, 0.78)
	girl_button.modulate = Color.WHITE if _selected_id == "girl" else Color(0.78, 0.78, 0.78)'''
assert old in s
s = s.replace(old,new)

open(p,'w').write(s)
print('done')
