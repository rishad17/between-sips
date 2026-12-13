"""Paints the TEMPORARY family photo on the café wall (assets/props/family_photo.png).

    python tools/paint_family_photo.py            write the photo
    python tools/paint_family_photo.py --preview  also write a 4x preview to art_inbox/_previews/

The opening-day photo from Suzanne's story: Mum, Dad and sixteen-year-old
Suzanne in her school uniform, squinting at the camera in front of the
café door, with Dad's thumb in the corner (he set the timer wrong).

The faces are painted with the same code and style as the temporary cast
art (tools/paint_characters.py). THIS IS A PLACEHOLDER, NOT FINAL ARTWORK:
the file is listed in assets/props/generated_art.json, tools/check_art.gd
reports it as "temporary", and real art dropped into art_inbox/ as
prop__family_photo.png replaces it (tools/import_art.py).

Output:
  family_photo.png        150 x 190, a wooden frame hanging from a nail. The game
                          draws it with its bottom-centre at the Keepsake node.
  family_photo_large.png  600 x ~680, the same frame without the nail, shown
                          up close when the photo is clicked (PhotoViewer).
Needs Pillow and numpy. Prints ASCII only.
"""

import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import paint_characters as pc  # noqa: E402

ROOT = pc.ROOT
OUT_DIR = os.path.join(ROOT, "assets", "props")
OUT_NAME = "family_photo.png"
LARGE_NAME = "family_photo_large.png"
SIZE = (150, 190)      # Final size in the game.
SS = 4                 # Painted at 4x, then shrunk.

# Looks for the people in the photo (Mum and Dad only appear here).
# Mum dressed up for opening day: a dusty-rose floral dress with a white collar.
MUM_LOOK = {"skin": "#f4d9c6", "hair": "#6b4128", "eyes": "#7a5030", "outfit": "#c9787e", "accent": "#fbf6ee"}
# Dad wore his black suit for opening day (outfit = suit colour, accent = shirt).
DAD_LOOK = {"skin": "#ecccb2", "hair": "#3e2a1e", "eyes": "#4a3020", "outfit": "#22222a", "accent": "#f2efe8"}
MUM_CAST = dict(sex="f", hair="long_wavy", fringe="soft", eye_w=1.0, eye_h=0.95, tilt=0.1, lash=0.9, outfit="dress")
DAD_CAST = dict(sex="m", hair="short_neat", fringe="part", eye_w=0.92, eye_h=0.8, tilt=0.08, lash=0.45, stubble=0.4,
                outfit="suit")
# Sixteen-year-old Suzanne came straight from school: a sailor uniform.
TEEN_CAST = dict(sex="f", hair="ponytail_high", fringe="side", eye_w=1.04, eye_h=1.05, tilt=0.1, lash=1.0, freckles=True,
                 outfit="sailor")


def bust(cid, look, cast, expression):
    print("  painting %s (%s)..." % (cid, expression))
    return pc.Character(cid, look, cast).portrait(expression)


def place(photo, img, center_x, top, scale):
    w, h = int(img.width * scale), int(img.height * scale)
    small = img.resize((w, h), Image.LANCZOS)
    photo.alpha_composite(small, (int(center_x - w / 2), int(top)))


def cafe_front(w, h):
    """Opening day outside the café: warm wall, the green door, an awning and bunting."""
    img = Image.new("RGBA", (w, h))
    d = ImageDraw.Draw(img)
    for y in range(h):  # Sunny cream wall.
        t = y / h
        d.line([(0, y), (w, y)], fill=(int(246 - 30 * t), int(226 - 34 * t), int(190 - 40 * t), 255))
    d.rectangle([w * 0.3, h * 0.12, w * 0.7, h], fill=(58, 92, 74, 255))          # Door.
    d.rectangle([w * 0.34, h * 0.17, w * 0.66, h * 0.48], fill=(196, 222, 226, 255))  # Door glass.
    d.rectangle([w * 0.3, h * 0.12, w * 0.7, h], outline=(40, 62, 50, 255), width=8)
    stripes = 9
    for i in range(stripes):  # Striped awning.
        x0 = i * w / stripes
        colour = (186, 84, 74, 255) if i % 2 == 0 else (246, 236, 220, 255)
        d.polygon([(x0, 0), (x0 + w / stripes, 0), (x0 + w / stripes - 6, h * 0.09), (x0 - 6, h * 0.09)], fill=colour)
    flags = [(232, 170, 80), (120, 168, 140), (214, 120, 110), (140, 160, 210)]
    for i in range(10):  # Opening-day bunting.
        x = 16 + i * (w - 32) / 9.0
        sag = 20 * (1 - ((i - 4.5) / 4.5) ** 2)
        y = h * 0.13 + sag
        d.polygon([(x - 18, y), (x + 18, y), (x, y + 34)], fill=flags[i % 4] + (255,))
    return img


def thumb(w, h):
    """Dad's thumb, out of focus in the top-left corner."""
    layer = Image.new("RGBA", (w, h))
    d = ImageDraw.Draw(layer)
    d.ellipse([-w * 0.16, -h * 0.12, w * 0.2, h * 0.24], fill=(222, 170, 150, 235))
    d.ellipse([-w * 0.1, -h * 0.08, w * 0.12, h * 0.12], fill=(236, 190, 170, 200))
    return layer.filter(ImageFilter.GaussianBlur(w * 0.03))


def age_photo(img, seed=5):
    """Soft, warm, slightly faded colours with grain and a vignette."""
    arr = np.asarray(img).astype(np.float32)
    rgb = arr[..., :3]
    lum = rgb @ np.array([0.299, 0.587, 0.114], np.float32)
    sepia = np.stack([lum * 1.07 + 18, lum * 0.95 + 10, lum * 0.78], axis=-1)
    rgb = rgb * 0.72 + sepia * 0.28
    rgb = rgb * 0.9 + 22  # Faded blacks.
    h, w = lum.shape
    ys, xs = np.mgrid[0:h, 0:w].astype(np.float32)
    dist = np.sqrt(((xs - w / 2) / (w / 2)) ** 2 + ((ys - h / 2) / (h / 2)) ** 2)
    rgb *= (1.0 - 0.22 * np.clip(dist - 0.55, 0, 1))[..., None]
    rng = np.random.default_rng(seed)
    rgb += rng.normal(0, 5, (h, w, 1)).astype(np.float32)
    arr[..., :3] = np.clip(rgb, 0, 255)
    return Image.fromarray(arr.astype(np.uint8), "RGBA")


def photo_image(w, h):
    photo = cafe_front(w, h)
    s = w / 560.0
    dad = bust("dad", DAD_LOOK, DAD_CAST, "happy")
    mum = bust("mum", MUM_LOOK, MUM_CAST, "happy")
    suz_look = dict(pc.load_cast()["suzene"])
    suz_look["outfit"] = "#f7f5ef"   # White uniform top...
    suz_look["accent"] = "#2f3e66"   # ...with a navy sailor collar.
    teen = bust("suzene_teen", suz_look, TEEN_CAST, "laughing")  # Squinting at the camera.
    place(photo, dad, 150 * s, 150 * s, 0.56 * s)
    place(photo, mum, 410 * s, 180 * s, 0.53 * s)
    place(photo, teen, 280 * s, 268 * s, 0.46 * s)  # In front, a head shorter.
    photo.alpha_composite(thumb(w, h))
    return age_photo(photo)


def framed(photo_w, photo_h):
    """The photo in a wooden frame hanging from a nail, at SS x size."""
    W, H = SIZE[0] * SS, SIZE[1] * SS
    img = Image.new("RGBA", (W, H))
    d = ImageDraw.Draw(img)
    top = 26 * SS
    frame = [6 * SS, top, W - 10 * SS, H - 8 * SS]
    # Soft shadow on the wall.
    shadow = Image.new("RGBA", (W, H))
    ImageDraw.Draw(shadow).rectangle([frame[0] + 5 * SS, frame[1] + 6 * SS, frame[2] + 5 * SS, frame[3] + 6 * SS],
                                     fill=(0, 0, 0, 90))
    img.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(4 * SS)))
    # String and nail.
    nail = (W // 2 - 2 * SS, 6 * SS)
    for corner in ((frame[0] + 24 * SS, top + 2 * SS), (frame[2] - 24 * SS, top + 2 * SS)):
        d.line([nail, corner], fill=(70, 50, 36, 220), width=int(1.4 * SS))
    d.ellipse([nail[0] - 3 * SS, nail[1] - 3 * SS, nail[0] + 3 * SS, nail[1] + 3 * SS], fill=(150, 120, 90, 255),
              outline=(70, 50, 36, 255), width=SS)
    # Wooden frame: cel-shaded bevel (lit top-left, shaded bottom-right) and a dark outline.
    line = (62, 38, 26, 255)
    d.rectangle(frame, fill=(122, 80, 50, 255))
    t = 11 * SS
    d.polygon([(frame[0], frame[1]), (frame[2], frame[1]), (frame[2] - t, frame[1] + t), (frame[0] + t, frame[1] + t),
               (frame[0] + t, frame[3] - t), (frame[0], frame[3])], fill=(160, 112, 72, 255))
    d.rectangle(frame, outline=line, width=int(1.6 * SS))
    inner = [frame[0] + t, frame[1] + t, frame[2] - t, frame[3] - t]
    d.rectangle(inner, fill=(240, 230, 210, 255), outline=line, width=SS)  # Cream mat.
    m = 5 * SS
    hole = (inner[0] + m, inner[1] + m, inner[2] - m, inner[3] - m)
    picture = photo_image(int(hole[2] - hole[0]), int(hole[3] - hole[1]))
    img.alpha_composite(picture, (int(hole[0]), int(hole[1])))
    d.rectangle(hole, outline=(120, 96, 76, 255), width=SS)
    # Glass shine across the corner.
    shine = Image.new("RGBA", (W, H))
    ImageDraw.Draw(shine).polygon([(hole[0], hole[1] + 40 * SS), (hole[0] + 40 * SS, hole[1]), (hole[0] + 58 * SS, hole[1]),
                                   (hole[0], hole[1] + 58 * SS)], fill=(255, 255, 255, 46))
    img.alpha_composite(shine)
    return img


def main(argv):
    os.makedirs(OUT_DIR, exist_ok=True)
    dest = os.path.join(OUT_DIR, OUT_NAME)
    manifest_path = os.path.join(OUT_DIR, pc.MANIFEST)
    manifest = {"files": []}
    if os.path.exists(manifest_path):
        with open(manifest_path, encoding="utf-8") as f:
            manifest = json.load(f)
    if os.path.exists(dest) and OUT_NAME not in manifest.get("files", []):
        print("skip: %s is real art (not listed in %s)" % (OUT_NAME, pc.MANIFEST))
        return
    big = framed(SIZE[0] * SS, SIZE[1] * SS)
    if "--preview" in argv:
        preview_dir = os.path.join(ROOT, "art_inbox", "_previews")
        os.makedirs(preview_dir, exist_ok=True)
        big.save(os.path.join(preview_dir, "family_photo_4x.png"))
    big.resize(SIZE, Image.LANCZOS).save(dest)
    # The close-up: the full 4x painting, cropped below the nail and string.
    big.crop((0, 20 * SS, big.width, big.height)).save(os.path.join(OUT_DIR, LARGE_NAME))
    for name in (OUT_NAME, LARGE_NAME):
        if name not in manifest["files"]:
            manifest["files"].append(name)
    manifest["_comment"] = ("TEMPORARY painted art (tools/paint_family_photo.py). Real art replaces these files; "
                            "see ART_ASSETS.md.")
    with open(manifest_path, "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent="\t")
    print("wrote assets/props/%s (%dx%d) and %s (temporary painted)" % (OUT_NAME, SIZE[0], SIZE[1], LARGE_NAME))


if __name__ == "__main__":
    main(sys.argv[1:])
