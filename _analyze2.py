from PIL import Image
path = r'C:\Maglambing-Word-Quest-review\build\screenshots\character_select_boy.png'
im = Image.open(path).convert('RGB')
w,h = im.size
# vertical strips: count pixels darker than background? Just print avg color per horizontal band
for band in range(0,10):
    y0 = int(h*band/10); y1 = int(h*(band+1)/10)
    crop = im.crop((0,y0,w,y1))
    px = list(crop.getdata())
    n=len(px)
    r=sum(p[0] for p in px)/n; g=sum(p[1] for p in px)/n; b=sum(p[2] for p in px)/n
    print(f'band {band} y{y0}-{y1}: avg {r:.0f},{g:.0f},{b:.0f}')
