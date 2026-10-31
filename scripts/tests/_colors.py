from PIL import Image
import numpy as np
from collections import Counter

img = Image.open("C:/Maglambing-Word-Quest/assets/models/characters/kenney/skaterMaleA.png").convert("RGB")
arr = np.array(img)
# quantize colors to find dominant ones
from PIL import Image as PILImage
q = img.quantize(colors=12, method=Image.Quantize.MEDIANCUT)
palette = q.getpalette()[:12*3]
print("dominant colors (RGB):")
for i in range(12):
    r,g,b = palette[i*3], palette[i*3+1], palette[i*3+2]
    # count pixels
    mask = (arr[:,:,0]==r)&(arr[:,:,1]==g)&(arr[:,:,2]==b)
    # approximate: count nearest
    print(f"  color {i}: ({r},{g},{b})")
# Just print unique-ish: sample 20x20 grid colors
print("\nsample grid (every 128px):")
for y in range(0, 1024, 128):
    row = []
    for x in range(0, 1024, 128):
        c = img.getpixel((x,y))
        row.append(f"{c[0]:3d},{c[1]:3d},{c[2]:3d}")
    print("  " + " | ".join(row))
