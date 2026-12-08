# Generates the Zyvo launcher icons (legacy and adaptive foreground) and
# assets/images/zyvo_mark.png from the bundled font.
# The native splash wordmark comes from make_splash_wordmark.py.
#
# Usage: python tool/assets/make_launcher_icons.py <path to repository root>
# Needs: pip install pillow
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

root = Path(sys.argv[1])
font_path = root / "assets/fonts/PlusJakartaSans-ExtraBold.ttf"
MAROON = (0x8C, 0x30, 0x48, 255)
SAGE = (0xDF, 0xEB, 0xE0, 255)
WHITE = (255, 255, 255, 255)
SS = 4  # supersampling for smooth edges

def glyph(draw, box, size_px, color):
    """Draw a centred lowercase z (optically centred on its x-height)."""
    font = ImageFont.truetype(str(font_path), size_px)
    l, t, r, b = draw.textbbox((0, 0), "z", font=font)
    x0, y0, x1, y1 = box
    draw.text(((x0 + x1 - (r - l)) / 2 - l, (y0 + y1 - (b - t)) / 2 - t), "z", font=font, fill=color)

def dot(draw, cx, cy, r, color):
    draw.ellipse((cx - r, cy - r, cx + r, cy + r), fill=color)

def badge(px, radius_frac=0.24, glyph_frac=0.62, transparent_margin=0.0):
    """Maroon rounded square with a white z and a sage 'bow' dot."""
    s = px * SS
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    m = s * transparent_margin
    d.rounded_rectangle((m, m, s - m, s - m), radius=(s - 2 * m) * radius_frac, fill=MAROON)
    inner = s - 2 * m
    glyph(d, (m, m, s - m, s - m), int(inner * glyph_frac), WHITE)
    dot(d, m + inner * 0.76, m + inner * 0.25, inner * 0.065, SAGE)
    return img.resize((px, px), Image.LANCZOS)

def foreground(px):
    """Adaptive icon foreground (108dp canvas, art inside the 66dp safe zone)."""
    s = px * SS
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    safe = s * 66 / 108
    o = (s - safe) / 2
    glyph(d, (o, o, o + safe, o + safe), int(safe * 0.78), WHITE)
    dot(d, o + safe * 0.80, o + safe * 0.20, safe * 0.075, SAGE)
    return img.resize((px, px), Image.LANCZOS)

res = root / "android/app/src/main/res"
for name, legacy, fg in [
    ("mdpi", 48, 108), ("hdpi", 72, 162), ("xhdpi", 96, 216),
    ("xxhdpi", 144, 324), ("xxxhdpi", 192, 432),
]:
    (res / f"mipmap-{name}").mkdir(exist_ok=True)
    badge(legacy).save(res / f"mipmap-{name}/ic_launcher.png")
    foreground(fg).save(res / f"mipmap-{name}/ic_launcher_foreground.png")

(root / "assets/images").mkdir(exist_ok=True)
badge(384).save(root / "assets/images/zyvo_mark.png")
print("ok")
