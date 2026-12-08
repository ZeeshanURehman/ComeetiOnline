# Native Android splash images: the "zyvo." wordmark in maroon, matching the
# Flutter ZyvoWordmark (Plus Jakarta Sans ExtraBold, letter spacing -4%).
# Writes drawable-*/splash_logo.png and drawable-*/splash_icon.png.
#
# Usage: python tool/assets/make_splash_wordmark.py <path to repository root>
# Needs: pip install pillow
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

root = Path(sys.argv[1])
font_path = root / "assets/fonts/PlusJakartaSans-ExtraBold.ttf"
MAROON = (0x8C, 0x30, 0x48, 255)
SS = 4
BASE = 56  # logical font size used by the Flutter splash for its first frame

def wordmark(font_px):
    """Returns an RGBA image of 'zyvo.' tightly cropped, with the same
    per-letter spacing Flutter applies (-0.04 * font size)."""
    f = ImageFont.truetype(str(font_path), font_px * SS)
    spacing = -0.04 * font_px * SS
    w = int(sum(f.getlength(ch) for ch in "zyvo.") + 40 * SS)
    h = int(font_px * SS * 1.6)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    x = 10 * SS
    for ch in "zyvo.":
        d.text((x, font_px * SS * 0.2), ch, font=f, fill=MAROON)
        x += f.getlength(ch) + spacing
    img = img.crop(img.getbbox())
    return img.resize((max(1, img.width // SS), max(1, img.height // SS)), Image.LANCZOS)

res = root / "android/app/src/main/res"
for name, scale in [("mdpi", 1), ("hdpi", 1.5), ("xhdpi", 2), ("xxhdpi", 3), ("xxxhdpi", 4)]:
    wm = wordmark(int(BASE * scale))
    wm.save(res / f"drawable-{name}/splash_logo.png")
    # Android 12+: 288dp canvas, content must sit in the centre 192dp circle.
    canvas = int(288 * scale)
    icon = Image.new("RGBA", (canvas, canvas), (0, 0, 0, 0))
    target_w = int(160 * scale)
    k = target_w / wm.width
    small = wm.resize((target_w, int(wm.height * k)), Image.LANCZOS)
    icon.paste(small, ((canvas - small.width) // 2, (canvas - small.height) // 2), small)
    icon.save(res / f"drawable-{name}/splash_icon.png")
print(wordmark(BASE).size)
