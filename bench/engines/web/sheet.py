# All pictures that run.js took (PIX=folder) on one sheet: python3 sheet.py folder
import os, sys
from PIL import Image, ImageDraw
d = sys.argv[1]; kinds = ['turn', 'wave', 'groups', 'look', 'glass', 'make']; eng = [e + '-' + w for e in ['cesium', 'sprout', 'three', 'babylon', 'playcanvas', 'filament', 'deckgl'] for w in '01']
eng = [e for e in eng if any(os.path.exists(f'{d}/{k}-{e}.png') for k in kinds)]; w, h = 180, 120
im = Image.new('RGB', (w * len(eng), (h + 12) * len(kinds)), (40, 40, 40)); dr = ImageDraw.Draw(im)
for y, k in enumerate(kinds):
    for x, e in enumerate(eng):
        f = f'{d}/{k}-{e}.png'; dr.text((x * w + 3, y * (h + 12)), k + ' ' + e, (255, 255, 0))
        if os.path.exists(f): im.paste(Image.open(f).convert('RGB').resize((w, h)), (x * w, y * (h + 12) + 12))
im.save(d + '/all.png')
