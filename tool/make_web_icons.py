"""Regenerates web/favicon.png and web/icons/* (PakPOS: white star on brand green).

Run from the project root:  python tool/make_web_icons.py
"""
import math
from PIL import Image, ImageDraw

GREEN = (15, 107, 54, 255)  # AppColors.primary
WHITE = (255, 255, 255, 255)
SS = 4  # supersampling for clean edges


def star_points(cx, cy, r_outer, r_inner=None):
    r_inner = r_inner or r_outer * 0.5
    pts = []
    for i in range(10):
        ang = -math.pi / 2 + i * math.pi / 5
        r = r_outer if i % 2 == 0 else r_inner
        pts.append((cx + r * math.cos(ang), cy + r * math.sin(ang)))
    return pts


def render(size, *, maskable):
    s = size * SS
    img = Image.new('RGBA', (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    if maskable:
        d.rectangle([0, 0, s, s], fill=GREEN)  # full bleed, OS applies the mask
        star_r = s * 0.27  # inside the 80% safe zone
    else:
        d.rounded_rectangle([0, 0, s - 1, s - 1], radius=int(s * 0.22), fill=GREEN)
        star_r = s * 0.33
    d.polygon(star_points(s / 2, s / 2 + s * 0.015, star_r), fill=WHITE)
    return img.resize((size, size), Image.LANCZOS)


for size in (192, 512):
    render(size, maskable=False).save(f'web/icons/Icon-{size}.png')
    render(size, maskable=True).save(f'web/icons/Icon-maskable-{size}.png')
render(48, maskable=False).save('web/favicon.png')
print('icons written')
