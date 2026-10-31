p = r'C:\Maglambing-Word-Quest\scripts\ui\CharacterSelect.gd'
s = open(p, encoding='utf-8').read()
old = '''	_refresh_selection_visuals()
	_refresh_start_button()
	
	# Sync viewport size
	var viewport = $ViewportContainer/SubViewport
	viewport.size = get_viewport().get_visible_rect().size
	resized.connect(func(): viewport.size = get_viewport().get_visible_rect().size)'''
new = '''	_refresh_selection_visuals()
	_refresh_start_button()'''
assert old in s
s = s.replace(old,new)
open(p,'w',encoding='utf-8').write(s)
print('done')
