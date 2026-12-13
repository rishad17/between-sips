"""Paints TEMPORARY art for Hazel, the café cat (assets/props/hazel.png and hazel_awake.png).

    python tools/paint_cat.py             write both pictures
    python tools/paint_cat.py --preview   also write 4x previews to art_inbox/_previews/

Hazel is a mostly WHITE cat with hazelnut-brown patches (her name comes from
them), drawn in the same soft anime style as the cast (tools/paint_characters.py):
thin warm-brown lines, soft painted shading, pink blush, an "w"-shaped cat mouth.
  hazel.png        asleep, curled up on the window sill, eyes closed
  hazel_awake.png  the same pose with her head lifted and big sparkly hazel eyes

THESE ARE PLACEHOLDERS, NOT FINAL ARTWORK. Both files are listed in
assets/props/generated_art.json: tools/check_art.gd reports them as
"temporary" and real art imported as prop__hazel.png / prop__hazel_awake.png
replaces them (tools/import_art.py). The game draws each picture with its
bottom-centre at the Hazel node + (0, 24) and adds a slow breathing motion
(scripts/cafe/cafe_cat.gd). Needs Pillow and numpy. Prints ASCII only.
"""

import json
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import paint_characters as pc  # noqa: E402
from paint_characters import Painter, dark, light, spline, ellipse_pts  # noqa: E402

OUT_DIR = os.path.join(pc.ROOT, "assets", "props")
W, H = 150, 86            # Canvas; the sill is at y = 82.
SS = 6

WHITE = (250, 246, 240)
HAZEL = (176, 120, 70)    # Hazelnut brown.
HAZEL_DARK = (128, 82, 46)
PINK = (238, 160, 160)
EYE = (138, 140, 58)      # Hazel eyes (green-brown).
LINE = (92, 60, 44)


def fur(p, mask, colour, shadow=0.28):
    p.shade(mask, colour, LINE, shadow=shadow, shadow_shift=(-3, -2.5), soft=1.4, rim=0.0, line_w=0.9)


def paint(awake):
    p = Painter(W, H, SS)
    lift = 11 if awake else 0             # The head rises when she wakes.

    # Soft contact shadow on the sill.
    p.fill(p.blur(p.ellipse((80, 82), (62, 4)), 2), (40, 24, 16), 0.3)

    # Body: a round loaf, mostly white, with a big hazelnut patch on her back.
    body = p.poly(spline([(40, 68), (50, 50), (72, 39), (100, 36), (122, 42), (134, 58), (132, 78), (60, 83), (42, 79)], True, 10))
    fur(p, body, WHITE)
    back_patch = p.inter(p.poly(spline([(84, 37), (106, 36), (124, 44), (122, 52), (106, 50), (90, 47)], True, 8)), body)
    fur(p, back_patch, HAZEL, shadow=0.3)
    hip_patch = p.inter(p.ellipse((124, 68), (7, 6)), body)
    p.fill(hip_patch, HAZEL)
    p.outline(body, LINE, 0.9)

    # Tail: hazelnut, wrapped around the front, with a white tip.
    tail = list(reversed(spline([(70, 80), (100, 81), (124, 79), (136, 68)], False, 10)))
    p.fill(p.stroke_mask(tail, 9, taper=(0.0, 0.25)), HAZEL)
    p.fill(p.stroke_mask(tail[-6:], 8, taper=(0.0, 0.6)), WHITE)
    p.outline(p.stroke_mask(tail, 9, taper=(0.0, 0.25)), LINE, 0.8)

    # Chest (only seen when she lifts her head) and front paws.
    if awake:
        chest = p.ellipse((44, 66), (16, 15))
        fur(p, chest, WHITE, shadow=0.2)
    for x in (40, 55):
        paw = p.ellipse((x, 79), (9, 5))
        fur(p, paw, WHITE, shadow=0.18)
        for t in (-3, 0, 3):  # Toe lines.
            p.stroke([(x + t, 77), (x + t, 80)], 0.6, LINE, 0.5, taper=(0, 0))

    # Head: round anime cat head with fluffy cheeks.
    hx, hy = 38, 61 - lift
    head = p.poly(spline([(hx - 22, hy + 2), (hx - 19, hy - 9), (hx - 8, hy - 15), (hx + 8, hy - 15), (hx + 19, hy - 9),
                          (hx + 23, hy + 2), (hx + 19, hy + 9), (hx + 22, hy + 11), (hx + 9, hy + 15), (hx - 9, hy + 15),
                          (hx - 22, hy + 11), (hx - 19, hy + 9)], True, 8))
    # Ears: the left one white, the right one hazelnut (pink inside).
    ears = []
    for side, colour in ((-1, WHITE), (1, HAZEL)):
        base_out, tip, base_in = (hx + side * 19, hy - 6), (hx + side * 17, hy - 26), (hx + side * 5, hy - 14)
        ear = p.poly(spline([base_out, (hx + side * 20, hy - 18), tip, (hx + side * 11, hy - 20), base_in], True, 6))
        fur(p, ear, colour, shadow=0.2)
        inner = p.poly(spline([(hx + side * 16, hy - 9), (hx + side * 16.5, hy - 21), (hx + side * 9, hy - 14)], True, 5))
        p.fill(inner, PINK, 0.85)
        ears.append(ear)
    fur(p, head, WHITE, shadow=0.24)
    # Hazelnut patch over the right eye and the top of her head.
    cap = p.inter(p.poly(spline([(hx - 2, hy - 16), (hx + 14, hy - 16), (hx + 24, hy - 4), (hx + 16, hy + 2), (hx + 6, hy - 3),
                                 (hx, hy - 8)], True, 8)), head)
    fur(p, cap, HAZEL, shadow=0.22)
    p.outline(head, LINE, 0.9)

    ey = hy + 1
    eyes_x = (hx - 8, hx + 8)
    if awake:
        # Big anime eyes: dark rim, hazel iris, large pupil, two sparkles.
        for ex in eyes_x:
            p.fill(p.ellipse((ex, ey), (4.6, 5.2)), (52, 36, 28))
            p.gradient_fill(p.ellipse((ex, ey + 0.3), (3.8, 4.5)), light(EYE, 0.25), dark(EYE, 0.6), ey - 4.5, ey + 4.5)
            p.fill(p.ellipse((ex, ey + 0.6), (2.0, 3.0)), (36, 26, 22))
            p.fill(p.ellipse((ex - 1.4, ey - 2.0), (1.4, 1.4)), (255, 255, 255))
            p.fill(p.ellipse((ex + 1.6, ey + 2.2), (0.7, 0.7)), (255, 255, 255), 0.9)
            p.stroke([(ex - 5.2, ey - 3.2), (ex, ey - 5.6), (ex + 5.2, ey - 3.2)], 0.9, LINE, 0.9, taper=(0.3, 0.3))
    else:
        # Peacefully closed eyes: soft downward arcs with little lashes.
        for ex in eyes_x:
            arc = ellipse_pts((ex, ey - 1.5), (4.2, 2.6), 12, 0.15, 3.0)
            p.stroke(arc, 1.1, LINE, 0.95, taper=(0.25, 0.25))
            side = -1 if ex < hx else 1
            p.stroke([(ex + side * 4.0, ey - 1.0), (ex + side * 5.4, ey - 0.2)], 0.7, LINE, 0.8, taper=(0, 0.5))
    # Blush, nose and the "w" cat mouth.
    for ex in eyes_x:
        p.fill(p.blur(p.ellipse((ex + (-2 if ex < hx else 2), ey + 5.5), (4.2, 2.2)), 0.8), PINK, 0.55)
    p.fill(p.poly([(hx - 1.6, ey + 4.2), (hx + 1.6, ey + 4.2), (hx, ey + 6.0)]), (214, 118, 120))
    mouth = ellipse_pts((hx - 1.6, ey + 6.4), (1.6, 1.4), 8, 0.0, 3.14) + ellipse_pts((hx + 1.6, ey + 6.4), (1.6, 1.4), 8, 0.0, 3.14)
    p.stroke(mouth, 0.7, LINE, 0.9, taper=(0, 0))
    # Whiskers.
    for side in (-1, 1):
        for k, dy in enumerate((-0.6, 1.2, 3.0)):
            start = (hx + side * 13, ey + 4 + dy * 0.6)
            p.stroke([start, (hx + side * (24 + k), ey + 2 + dy * 1.4)], 0.5, LINE, 0.45, taper=(0, 0.6))
    return p.finish(7 if awake else 5)


def main(argv):
    manifest_path = os.path.join(OUT_DIR, pc.MANIFEST)
    manifest = {"files": []}
    if os.path.exists(manifest_path):
        with open(manifest_path, encoding="utf-8") as f:
            manifest = json.load(f)
    for name, awake in (("hazel.png", False), ("hazel_awake.png", True)):
        dest = os.path.join(OUT_DIR, name)
        if os.path.exists(dest) and name not in manifest.get("files", []):
            print("skip: %s is real art (not listed in %s)" % (name, pc.MANIFEST))
            continue
        img = paint(awake)
        img.save(dest)
        if "--preview" in argv:
            preview_dir = os.path.join(pc.ROOT, "art_inbox", "_previews")
            os.makedirs(preview_dir, exist_ok=True)
            img.resize((W * 4, H * 4), Image.LANCZOS).save(os.path.join(preview_dir, name.replace(".png", "_4x.png")))
        if name not in manifest["files"]:
            manifest["files"].append(name)
        print("wrote assets/props/%s (%dx%d, temporary painted)" % (name, W, H))
    manifest["_comment"] = "TEMPORARY painted art (tools/paint_family_photo.py, tools/paint_cat.py). Real art replaces these files; see ART_ASSETS.md."
    with open(manifest_path, "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent="\t")


if __name__ == "__main__":
    main(sys.argv[1:])
