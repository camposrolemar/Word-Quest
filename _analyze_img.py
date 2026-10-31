from PIL import Image
import os
path = r'C:\Maglambing-Word-Quest-review\build\screenshots\character_select_boy.png'
im = Image.open(path)
w,h = im.size
print('size',w,h)
# sample middle vertical band (characters) excluding top/bottom UI
# print average brightness of columns
for region in [('left', (0, int(h*0.2), w//2, int(h*0.85))),
               ('right', (w//2, int(h*0.2), w, int(h*0.85))),
               ('center', (w//3, int(h*0.2), 2*w//3, int(h*0.85)))]:
    crop = im.crop(region[1])
    # convert to RGB
    crop = crop.convert('RGB')
    pixels = list(crop.getdata())
    # compute average
    n = len(pixels)
    r = sum(p[0] for p in pixels)/n
    g = sum(p[1] for p in pixels)/n
    b = sum(p[2] for p in pixels)/n
    print(region[0], 'avg RGB', round(r,1), round(g,1), round(b,1))
# Check for non-background: count pixels with skin-ish tones (r>150,g>100,b>80)
skin = 0
for p in pixels:
    if p[0]>120 and p[1]>80 and p[2]>60 and p[0]>p[2]:
        skin+=1
print('skin-ish count in full image:', skin)
