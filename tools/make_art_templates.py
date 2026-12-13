"""Draws the artist guide sheets in assets/characters/_template/.

These are layout guides, not artwork: transparent canvases with the feet,
seat and head lines that the game expects (see scripts/characters/character_art.gd).
Artists can put them on a layer under their drawing and hide it before exporting.

    python tools/make_art_templates.py
"""
import os
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "characters", "_template")

GUIDE = (60, 160, 255, 255)
SOFT = (60, 160, 255, 90)
RED = (235, 70, 70, 255)
GREEN = (40, 190, 110, 255)


def font(size):
    for name in ("segoeui.ttf", "arial.ttf"):
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            pass
    return ImageFont.load_default()


def base(w, h):
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, w - 1, h - 1], outline=GUIDE, width=3)
    d.line([(w // 2, 0), (w // 2, h)], fill=SOFT, width=1)
    return img, d


def marker(d, x, y, color, label, f):
    d.ellipse([x - 9, y - 9, x + 9, y + 9], outline=color, width=3)
    d.line([(x - 18, y), (x + 18, y)], fill=color, width=2)
    d.line([(x, y - 18), (x, y + 18)], fill=color, width=2)
    d.text((x + 24, y - 12), label, fill=color, font=f)


def standing():
    img, d = base(600, 900)
    f, small = font(22), font(16)
    head_top, feet = 170, 860
    head = (feet - head_top) / 7.0
    for i in range(8):
        y = head_top + i * head
        d.line([(20, y), (110, y)], fill=SOFT, width=2)
        d.text((24, y + 4), "%d head%s" % (i, "" if i == 1 else "s"), fill=SOFT, font=small)
    d.line([(0, head_top), (600, head_top)], fill=GREEN, width=2)
    d.text((340, head_top - 30), "top of head (y=170)", fill=GREEN, font=f)
    d.line([(0, feet), (600, feet)], fill=RED, width=2)
    marker(d, 300, feet, RED, "FEET (300, 860)", f)
    d.text((14, 10), "STANDING / WALK  600x900  - shown at 50%", fill=GUIDE, font=f)
    d.text((14, 38), "Face the viewer or 3/4 to the RIGHT. Transparent background.", fill=GUIDE, font=small)
    img.save(os.path.join(OUT, "guide_standing_600x900.png"))


def seated():
    img, d = base(600, 900)
    f, small = font(22), font(16)
    d.line([(0, 210), (600, 210)], fill=GREEN, width=2)
    d.text((300, 180), "top of head (y=210)", fill=GREEN, font=f)
    d.line([(0, 560), (600, 560)], fill=RED, width=2)
    marker(d, 300, 560, RED, "SEAT / HIPS (300, 560)", f)
    d.line([(0, 756), (600, 756)], fill=SOFT, width=2)
    d.text((14, 730), "floor for chairs (y~756) - seated.png", fill=GUIDE, font=small)
    d.line([(0, 684), (600, 684)], fill=SOFT, width=2)
    d.text((14, 660), "floor for the window bench (y~684) - seated_low.png", fill=GUIDE, font=small)
    d.text((14, 10), "SEATED  600x900  - shown at 50%", fill=GUIDE, font=f)
    d.text((14, 38), "Sitting on an (unseen) chair, facing the viewer / 3/4 right.", fill=GUIDE, font=small)
    d.text((14, 60), "Cup/plate poses: seated_drinking.png, same canvas.", fill=GUIDE, font=small)
    img.save(os.path.join(OUT, "guide_seated_600x900.png"))


def portrait():
    img, d = base(800, 1000)
    f, small = font(26), font(18)
    d.ellipse([270, 220, 530, 560], outline=SOFT, width=3)
    d.text((540, 230), "head area", fill=GUIDE, font=small)
    d.line([(0, 390), (800, 390)], fill=GREEN, width=2)
    d.text((14, 362), "eye line (~y=390)", fill=GREEN, font=small)
    d.line([(0, 640), (800, 640)], fill=SOFT, width=2)
    d.text((14, 612), "shoulders (~y=640)", fill=GUIDE, font=small)
    d.text((14, 10), "PORTRAIT  800x1000  - shown at 60% beside the dialogue box", fill=GUIDE, font=f)
    d.text((14, 44), "Waist-up bust, bottom edge cut by the canvas. Keep hair inside the frame.", fill=GUIDE, font=small)
    d.text((14, 70), "Same pose for every expression; only the face/hands change.", fill=GUIDE, font=small)
    d.text((14, 96), "_blink = eyes closed, _talk = mouth open (same canvas, full image).", fill=GUIDE, font=small)
    img.save(os.path.join(OUT, "guide_portrait_800x1000.png"))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    standing()
    seated()
    portrait()
    print("Wrote guide sheets to", OUT)
