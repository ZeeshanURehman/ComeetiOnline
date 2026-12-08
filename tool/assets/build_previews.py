# Turns the PNGs written by `flutter test --tags preview` (build/previews)
# into the committed preview set in docs/zyvo-previews: half-size JPEGs of
# every screen, the splash GIF and contact sheet, and the illustration sheets.
# docs/zyvo-previews/index.html is kept as it is.
#
# Usage, from the repository root:
#   flutter test --tags preview
#   python tool/assets/build_previews.py
# Needs: pip install pillow
import glob
import os

from PIL import Image

SRC = "build/previews"
OUT = "docs/zyvo-previews"
# Milliseconds into the splash at which each frame was rendered
# (see test/previews/splash_preview_test.dart).
SPLASH_TIMES = [80, 300, 600, 900, 1300, 1600, 1900, 2100, 2350, 2600, 2950]

os.makedirs(OUT, exist_ok=True)

for path in sorted(glob.glob(f"{SRC}/screen_*.png")):
    im = Image.open(path).convert("RGB")
    im = im.resize((im.width // 2, im.height // 2), Image.LANCZOS)
    im.save(f"{OUT}/{os.path.basename(path).replace('.png', '.jpg')}", quality=84)

frames = [Image.open(f).convert("RGB") for f in sorted(glob.glob(f"{SRC}/splash_[0-9]*.png"))]
if frames:
    small = [f.resize((f.width // 2, f.height // 2), Image.LANCZOS) for f in frames]
    times = SPLASH_TIMES[: len(small)]
    hold = [max(120, times[i + 1] - times[i]) for i in range(len(times) - 1)] + [900]
    small[0].save(f"{OUT}/splash_frames.gif", save_all=True, append_images=small[1:], duration=hold, loop=0)
    w, h = small[0].size
    tw, th, cols = int(w * 0.8), int(h * 0.8), 6
    rows = (len(small) + cols - 1) // cols
    sheet = Image.new("RGB", (tw * cols + 6 * (cols - 1), th * rows + 6 * (rows - 1)), "#bbbbbb")
    for i, im in enumerate(small):
        sheet.paste(im.resize((tw, th), Image.LANCZOS), ((i % cols) * (tw + 6), (i // cols) * (th + 6)))
    sheet.save(f"{OUT}/splash_sheet.jpg", quality=85)

for name in ["prizes.png", "gift_states.png"]:
    if os.path.exists(f"{SRC}/{name}"):
        Image.open(f"{SRC}/{name}").convert("RGB").save(f"{OUT}/{name.replace('.png', '.jpg')}", quality=88)

for name in ["sample_cnic_front.jpg", "sample_cnic_back.jpg", "sample_avatar.jpg"]:
    if os.path.exists(f"{SRC}/{name}"):
        im = Image.open(f"{SRC}/{name}")
        im.thumbnail((800, 800))
        im.save(f"{OUT}/{name}", quality=85)

print(len(os.listdir(OUT)), "files in", OUT)
