"""Generates Zynk's temporary launcher icons (Android + Windows).

Usage (needs Pillow): python tool/generate_icons.py .
"""
import os, sys
from PIL import Image, ImageDraw

ROOT = sys.argv[1]
C1 = (79, 91, 213)    # brand indigo
C2 = (138, 99, 210)   # lavender
WHITE = (255, 255, 255, 255)

def gradient(size):
    img = Image.new('RGBA', (size, size))
    px = img.load()
    for y in range(size):
        for x in range(size):
            t = (x + y) / (2 * (size - 1))
            px[x, y] = tuple(int(C1[i] + (C2[i] - C1[i]) * t) for i in range(3)) + (255,)
    return img

def draw_z(draw, size, box):
    # box = (x0, y0, side) area where the glyph lives
    x0, y0, s = box
    w = int(s * 0.11)
    pts = [(x0 + s * 0.3, y0 + s * 0.3), (x0 + s * 0.7, y0 + s * 0.3),
           (x0 + s * 0.3, y0 + s * 0.7), (x0 + s * 0.7, y0 + s * 0.7)]
    draw.line(pts, fill=WHITE, width=w, joint='curve')
    r = w / 2
    for p in pts[:3]:
        draw.ellipse([p[0] - r, p[1] - r, p[0] + r, p[1] + r], fill=WHITE)
    d = s * 0.075
    cx, cy = pts[3]
    draw.ellipse([cx - d, cy - d, cx + d, cy + d], fill=WHITE)

def full_icon(size, radius_ratio=0.28):
    S = 1024
    base = gradient(S)
    mask = Image.new('L', (S, S), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, S - 1, S - 1], radius=int(S * radius_ratio), fill=255)
    out = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    out.paste(base, (0, 0), mask)
    draw_z(ImageDraw.Draw(out), S, (0, 0, S))
    return out.resize((size, size), Image.LANCZOS)

def adaptive_foreground(size):
    # 108dp canvas; glyph inside the 66dp safe zone.
    S = 1080
    out = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    side = S * 72 / 108
    off = (S - side) / 2
    draw_z(ImageDraw.Draw(out), S, (off, off, side))
    return out.resize((size, size), Image.LANCZOS)

def adaptive_background(size):
    return gradient(256).resize((size, size), Image.LANCZOS)

res = os.path.join(ROOT, 'android/app/src/main/res')
for folder, px in {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}.items():
    full_icon(px).save(os.path.join(res, f'mipmap-{folder}', 'ic_launcher.png'))
    fg = int(px * 108 / 48)
    adaptive_foreground(fg).save(os.path.join(res, f'mipmap-{folder}', 'ic_launcher_foreground.png'))
    adaptive_background(fg).save(os.path.join(res, f'mipmap-{folder}', 'ic_launcher_background.png'))

anydpi = os.path.join(res, 'mipmap-anydpi-v26')
os.makedirs(anydpi, exist_ok=True)
with open(os.path.join(anydpi, 'ic_launcher.xml'), 'w') as f:
    f.write('''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@mipmap/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
    <monochrome android:drawable="@mipmap/ic_launcher_foreground"/>
</adaptive-icon>
''')

big = full_icon(256)
big.save(os.path.join(ROOT, 'windows/runner/resources/app_icon.ico'),
         sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
os.makedirs(os.path.join(ROOT, 'assets/branding'), exist_ok=True)
full_icon(1024).save(os.path.join(ROOT, 'assets/branding/zynk_icon_1024.png'))
print('done')


def notification_icon(size):
    # Status-bar icon: white glyph on transparent (Android tints it).
    S = 960
    out = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    draw_z(ImageDraw.Draw(out), S, (-S * 0.12, -S * 0.12, S * 1.24))
    return out.resize((size, size), Image.LANCZOS)

def splash_icon(size):
    # Android 12+ splash icon: the full rounded icon centred inside the
    # 2/3 circle mask safe zone.
    S = 1152
    out = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    inner = full_icon(int(S * 0.5))
    off = (S - inner.width) // 2
    out.paste(inner, (off, off), inner)
    return out.resize((size, size), Image.LANCZOS)

for folder, px in {'mdpi': 24, 'hdpi': 36, 'xhdpi': 48, 'xxhdpi': 72, 'xxxhdpi': 96}.items():
    d = os.path.join(res, f'drawable-{folder}')
    os.makedirs(d, exist_ok=True)
    notification_icon(px).save(os.path.join(d, 'ic_stat_zynk.png'))
    # Pre-12 splash logo (centred bitmap) and 12+ splash icon (288dp canvas).
    full_icon(int(px * 4)).save(os.path.join(d, 'splash_logo.png'))
    splash_icon(int(px * 12)).save(os.path.join(d, 'splash_icon.png'))
