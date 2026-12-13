"""Paints TEMPORARY character art (faces, expressions, bodies) for Between Sips.

    python tools/paint_characters.py               paint every character
    python tools/paint_characters.py suzene mika   paint only these
    python tools/paint_characters.py --side-only   only the side-view sprites (seated + walk cycle)
    python tools/paint_characters.py --sheet       also write a contact sheet
                                                   to art_inbox/_previews/

What it makes, for each character in data/customers/customers.json and Suzanne:
  assets/characters/<id>/portrait_<expression>.png        800 x 1000 dialogue bust
  assets/characters/<id>/portrait_<expression>_blink.png  eyes closed
  assets/characters/<id>/portrait_<expression>_talk.png   mouth open
  assets/characters/<id>/standing.png (+ _blink, _happy)  600 x 900 café sprite
  assets/characters/<id>/seated.png (+ _blink, _happy, seated_low) guests only
  assets/characters/<id>/seated_side.png (+ _blink, _happy)  guests only: profile,
                                                   facing right, at a small table

These are drawn by code in a soft anime style (simple gentle faces, small
dark eyes, blush, thin warm-brown lines, soft painted shading) so the cast
has faces and expressions while the real illustrations are being made.
THEY ARE PLACEHOLDERS, NOT FINAL ARTWORK. Every file written is listed in
assets/characters/<id>/generated_art.json; tools/import_art.py replaces
listed files without needing --force, and tools/check_art.gd reports them
as "temporary". A file NOT in that list (real art) is never overwritten.

Needs Pillow and numpy (pip install pillow numpy). Prints ASCII only.
"""

import json
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CHAR_DIR = os.path.join(ROOT, "assets", "characters")
MANIFEST = "generated_art.json"
IMPORT_TEMPLATE = """[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://%s"

[params]

compress/mode=1
compress/lossy_quality=0.85
mipmaps/generate=true
process/fix_alpha_border=true
"""

LINE = (92, 56, 42)          # warm-brown line art
WARM = (255, 214, 160)       # lamplight
COOL = (170, 196, 232)       # window light (from the right)

GUEST_EXPRESSIONS = ["neutral", "happy", "sad", "surprised", "thoughtful", "embarrassed"]
SUZENE_EXPRESSIONS = ["neutral", "gentle_smile", "happy", "laughing", "sad", "worried",
                      "surprised", "embarrassed", "thoughtful", "nostalgic", "tired"]

# How each expression moves the face. eyes: open / smile / arc (^ ^) ;
# open = lid opening (1 normal); look = iris offset; brow = (raise, inner-up tilt, arch);
# mouth = (shape, curve/size); blush 0..1.
EXPR = {
    "neutral":      dict(eyes="open", open=1.0, look=(0, 0), brow=(0, 0.0, 0.4), mouth=("line", 0.25), blush=0.3),
    "gentle_smile": dict(eyes="smile", open=0.85, look=(0, 1), brow=(0, 0.15, 0.5), mouth=("line", 0.75), blush=0.4),
    "happy":        dict(eyes="smile", open=0.8, look=(0, 0), brow=(3, 0.1, 0.7), mouth=("open", 0.75), blush=0.5),
    "laughing":     dict(eyes="arc", open=1.0, look=(0, 0), brow=(5, 0.3, 0.8), mouth=("open", 1.1), blush=0.6),
    "sad":          dict(eyes="open", open=0.62, look=(0, 5), brow=(1, 0.9, 0.1), mouth=("line", -0.45), blush=0.2),
    "worried":      dict(eyes="open", open=0.95, look=(-2, 2), brow=(5, 1.0, 0.2), mouth=("wavy", 0.5), blush=0.25),
    "surprised":    dict(eyes="open", open=1.22, look=(0, 0), brow=(12, 0.25, 1.1), mouth=("o", 1.0), blush=0.35),
    "embarrassed":  dict(eyes="open", open=0.78, look=(-7, 4), brow=(2, 0.6, 0.3), mouth=("wavy", 0.8), blush=1.0, hatch=True),
    "thoughtful":   dict(eyes="open", open=0.78, look=(8, -2), brow=(-1, -0.35, 0.2), mouth=("side", 0.3), blush=0.25),
    "nostalgic":    dict(eyes="open", open=0.55, look=(0, 6), brow=(1, 0.55, 0.3), mouth=("line", 0.45), blush=0.35),
    "tired":        dict(eyes="open", open=0.48, look=(0, 3), brow=(-2, 0.2, 0.1), mouth=("line", 0.0), blush=0.15, bags=0.6),
}

# Per-character face and outfit details (colours come from the game's data files).
CAST = {
    "suzene": dict(sex="f", hair="bun_low", fringe="side", eye_w=1.0, eye_h=1.0, tilt=0.12, lash=1.0, freckles=True,
                   outfit="apron", pins=True, sprite_skirt=0.66, watch=True),
    "mika": dict(sex="f", hair="long_wavy", fringe="soft", eye_w=1.02, eye_h=1.05, tilt=-0.02, lash=1.0, clip=True,
                 outfit="sweater", sprite_skirt=0.52, pencil=True),
    "daniel": dict(sex="m", hair="short_neat", fringe="part", eye_w=0.92, eye_h=0.8, tilt=0.06, lash=0.45,
                   glasses="rect", stubble=0.35, grey_temples=True, outfit="suit"),
    "sora": dict(sex="f", hair="bob", fringe="soft_full", eye_w=1.06, eye_h=1.12, tilt=0.0, lash=0.9,
                 outfit="hoodie"),
    "eleanor": dict(sex="f", hair="bun_side", fringe="swept_back", eye_w=0.94, eye_h=0.85, tilt=0.14, lash=0.7,
                    glasses="round_chain", age=0.8, outfit="cardigan_brooch", sprite_skirt=0.7),
    "ren": dict(sex="m", hair="ponytail_low", fringe="loose", eye_w=0.95, eye_h=0.78, tilt=-0.05, lash=0.5,
                bags=0.35, outfit="work_jacket"),
    "yuna": dict(sex="f", hair="ponytail_high", fringe="soft", eye_w=0.98, eye_h=0.95, tilt=0.06, lash=0.9,
                 bags=0.3, outfit="scrubs"),
    "walter": dict(sex="m", hair="short_combed", fringe="none", eye_w=0.85, eye_h=0.72, tilt=0.12, lash=0.4,
                   glasses="round", age=1.0, moustache=True, outfit="tweed"),
    "hana": dict(sex="f", hair="bob_straight", fringe="blunt", eye_w=1.0, eye_h=0.95, tilt=-0.04, lash=1.0,
                 bags=0.2, outfit="blazer", sprite_skirt=0.6, tights=True),
    "theo": dict(sex="m", hair="messy", fringe="messy", eye_w=0.95, eye_h=0.85, tilt=0.12, lash=0.5,
                 stubble=0.25, outfit="cardigan_scarf"),
    # Visiting couples (no story chapters): Luna & Ethan, June & Harold.
    "mei": dict(sex="f", hair="ponytail_low", fringe="soft", eye_w=1.0, eye_h=1.05, tilt=-0.02, lash=1.0,
                outfit="sweater", sprite_skirt=0.62),
    "kai": dict(sex="m", hair="short_neat", fringe="soft", eye_w=0.95, eye_h=0.85, tilt=0.0, lash=0.5, outfit="hoodie"),
    "june": dict(sex="f", hair="bob", fringe="swept_back", eye_w=0.92, eye_h=0.82, tilt=0.14, lash=0.7, glasses="round",
                 age=0.85, outfit="cardigan_brooch", sprite_skirt=0.7),
    "harold": dict(sex="m", hair="short_combed", fringe="part", eye_w=0.85, eye_h=0.72, tilt=0.12, lash=0.4, age=1.0,
                   outfit="sweater"),
}


# ----------------------------------------------------------------------------
# Small helpers
# ----------------------------------------------------------------------------

def hexrgb(value):
    value = value.lstrip("#")
    return tuple(int(value[i:i + 2], 16) for i in (0, 2, 4))


def mix(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def dark(c, t):
    """Darker and a little warmer/redder (painted shadows are never grey)."""
    return mix(c, (int(c[0] * 0.55), int(c[1] * 0.42), int(c[2] * 0.48)), t)


def light(c, t):
    return mix(c, (255, 248, 236), t)


def spline(points, closed=True, steps=10):
    """Catmull-Rom curve through the points."""
    pts = list(points)
    n = len(pts)
    if n < 3:
        return pts
    out = []
    count = n if closed else n - 1
    for i in range(count):
        p0 = pts[(i - 1) % n] if closed else pts[max(i - 1, 0)]
        p1 = pts[i]
        p2 = pts[(i + 1) % n] if closed else pts[min(i + 1, n - 1)]
        p3 = pts[(i + 2) % n] if closed else pts[min(i + 2, n - 1)]
        for k in range(steps):
            t = k / steps
            t2, t3 = t * t, t * t * t
            out.append(tuple(0.5 * ((2 * p1[j]) + (-p0[j] + p2[j]) * t + (2 * p0[j] - 5 * p1[j] + 4 * p2[j] - p3[j]) * t2
                                    + (-p0[j] + 3 * p1[j] - 3 * p2[j] + p3[j]) * t3) for j in (0, 1)))
    if not closed:
        out.append(pts[-1])
    return out


def bezier(p0, p1, p2, steps=24):
    out = []
    for k in range(steps + 1):
        t = k / steps
        a, b, c = (1 - t) ** 2, 2 * (1 - t) * t, t * t
        out.append((a * p0[0] + b * p1[0] + c * p2[0], a * p0[1] + b * p1[1] + c * p2[1]))
    return out


def ellipse_pts(c, r, steps=48, start=0.0, end=2 * math.pi):
    return [(c[0] + math.cos(start + (end - start) * k / steps) * r[0],
             c[1] + math.sin(start + (end - start) * k / steps) * r[1]) for k in range(steps + 1)]


# ----------------------------------------------------------------------------
# The painter: draws at SS x resolution and shrinks at the end (smooth edges)
# ----------------------------------------------------------------------------

class Painter:
    def __init__(self, w, h, ss=2):
        self.w, self.h, self.ss = w, h, ss
        self.size = (w * ss, h * ss)
        self.img = Image.new("RGBA", self.size, (0, 0, 0, 0))

    def copy(self):
        other = Painter.__new__(Painter)
        other.w, other.h, other.ss, other.size = self.w, self.h, self.ss, self.size
        other.img = self.img.copy()
        return other

    # Masks ------------------------------------------------------------------
    def _p(self, pts):
        s = self.ss
        return [(x * s, y * s) for x, y in pts]

    def poly(self, pts):
        m = Image.new("L", self.size, 0)
        if len(pts) >= 3:
            ImageDraw.Draw(m).polygon(self._p(pts), fill=255)
        return m

    def ellipse(self, c, r):
        m = Image.new("L", self.size, 0)
        s = self.ss
        ImageDraw.Draw(m).ellipse([(c[0] - r[0]) * s, (c[1] - r[1]) * s, (c[0] + r[0]) * s, (c[1] + r[1]) * s], fill=255)
        return m

    def stroke_mask(self, pts, width, taper=(0.15, 0.15), profile=None):
        """A brush stroke along a polyline, thinner at the ends."""
        m = Image.new("L", self.size, 0)
        n = len(pts)
        if n < 2:
            return m
        # Length-based parameter so the taper is even.
        lengths = [0.0]
        for i in range(1, n):
            lengths.append(lengths[-1] + math.dist(pts[i - 1], pts[i]))
        total = max(lengths[-1], 0.001)
        left, right = [], []
        for i in range(n):
            t = lengths[i] / total
            if profile is not None:
                w = width * profile(t)
            else:
                w = width
                if taper[0] > 0 and t < taper[0]:
                    w *= 0.15 + 0.85 * (t / taper[0])
                if taper[1] > 0 and t > 1 - taper[1]:
                    w *= 0.15 + 0.85 * ((1 - t) / taper[1])
            a = pts[max(i - 1, 0)]
            b = pts[min(i + 1, n - 1)]
            dx, dy = b[0] - a[0], b[1] - a[1]
            d = math.hypot(dx, dy) or 1.0
            nx, ny = -dy / d, dx / d
            left.append((pts[i][0] + nx * w / 2, pts[i][1] + ny * w / 2))
            right.append((pts[i][0] - nx * w / 2, pts[i][1] - ny * w / 2))
        ImageDraw.Draw(m).polygon(self._p(left + right[::-1]), fill=255)
        return m

    @staticmethod
    def union(*masks):
        out = masks[0]
        for m in masks[1:]:
            out = ImageChops.lighter(out, m)
        return out

    @staticmethod
    def inter(a, b):
        return ImageChops.multiply(a, b)

    @staticmethod
    def minus(a, b):
        return ImageChops.subtract(a, b)

    def shift(self, m, dx, dy):
        out = Image.new("L", self.size, 0)
        out.paste(m, (int(round(dx * self.ss)), int(round(dy * self.ss))))
        return out

    def blur(self, m, r):
        return m.filter(ImageFilter.GaussianBlur(r * self.ss)) if r > 0 else m

    def erode(self, m, r):
        out = m
        k = max(1, int(round(r * self.ss)))
        for dx, dy in ((k, 0), (-k, 0), (0, k), (0, -k), (k * 0.7, k * 0.7), (-k * 0.7, k * 0.7), (k * 0.7, -k * 0.7), (-k * 0.7, -k * 0.7)):
            out = ImageChops.darker(out, ImageChops.offset(m, int(dx), int(dy)))
        return out

    # Painting ---------------------------------------------------------------
    def fill(self, mask, color, alpha=1.0, clip=None):
        if clip is not None:
            mask = ImageChops.multiply(mask, clip)
        if alpha < 1.0:
            mask = mask.point(lambda v: int(v * alpha))
        box = mask.getbbox()
        if box is None:
            return
        region = mask.crop(box)
        layer = Image.new("RGBA", region.size, tuple(color) + (255,))
        layer.putalpha(region)
        self.img.alpha_composite(layer, dest=box[:2])

    def gradient_fill(self, mask, top, bottom, y0, y1, alpha=1.0, clip=None):
        """Vertical gradient (canvas units y0..y1) through a mask."""
        if clip is not None:
            mask = ImageChops.multiply(mask, clip)
        if alpha < 1.0:
            mask = mask.point(lambda v: int(v * alpha))
        box = mask.getbbox()
        if box is None:
            return
        h = box[3] - box[1]
        ys = (np.arange(box[1], box[3]) / self.ss - y0) / max(y1 - y0, 1)
        t = np.clip(ys, 0, 1)[:, None]
        col = np.array(top, float)[None, :] * (1 - t) + np.array(bottom, float)[None, :] * t
        arr = np.repeat(col[:, None, :], box[2] - box[0], axis=1).astype(np.uint8)
        layer = Image.fromarray(arr, "RGB").convert("RGBA")
        layer.putalpha(mask.crop(box))
        self.img.alpha_composite(layer, dest=box[:2])
        _ = h

    def stroke(self, pts, width, color, alpha=1.0, taper=(0.15, 0.15), clip=None, soft=0.0, profile=None):
        m = self.stroke_mask(pts, width, taper, profile)
        if soft > 0:
            m = self.blur(m, soft)
        self.fill(m, color, alpha, clip)

    def shade(self, mask, base, line=None, shadow=0.35, shadow_shift=(-14, -10), soft=2.0, rim=0.0,
              rim_shift=6.0, line_w=2.2, light_spot=0.0, gradient=None):
        """A painted part: base colour, soft shadow on the side away from the lamp,
        a cool rim light from the window side, and a thin outline."""
        if gradient:
            self.gradient_fill(mask, gradient[0], gradient[1], gradient[2], gradient[3])
        else:
            self.fill(mask, base)
        if shadow > 0:
            band = self.minus(mask, self.shift(mask, *shadow_shift))
            band = self.inter(self.blur(band, soft), mask)
            self.fill(band, dark(base, 1.0), shadow)
        if light_spot > 0:
            band = self.minus(mask, self.shift(mask, -shadow_shift[0] * 0.6, -shadow_shift[1] * 0.6))
            band = self.inter(self.blur(band, soft * 2), mask)
            self.fill(band, light(base, 0.5), light_spot)
        if rim > 0:
            band = self.minus(mask, self.shift(mask, -rim_shift, 0))
            band = self.inter(self.blur(band, 1.0), mask)
            self.fill(band, COOL, rim)
        if line is not None and line_w > 0:
            edge = self.minus(mask, self.erode(mask, line_w))
            self.fill(edge, line, 0.85)

    def outline(self, mask, color, width, alpha=0.85):
        self.fill(self.minus(mask, self.erode(mask, width)), color, alpha)

    def finish(self, texture_seed=0):
        """Shrinks to the final size and adds a faint brush texture."""
        img = self.img.resize((self.w, self.h), Image.LANCZOS)
        arr = np.asarray(img).astype(np.float32)
        rng = np.random.default_rng(texture_seed)
        noise = np.zeros((self.h, self.w), np.float32)
        for cell, amount in ((48, 0.022), (14, 0.012), (5, 0.006)):
            small = rng.random((self.h // cell + 2, self.w // cell + 2)).astype(np.float32)
            big = Image.fromarray((small * 255).astype(np.uint8), "L").resize(
                ((self.w // cell + 2) * cell, (self.h // cell + 2) * cell), Image.BICUBIC)
            noise += (np.asarray(big)[:self.h, :self.w].astype(np.float32) / 255.0 - 0.5) * 2 * amount
        # Warm lamplight from the left, cool window light from the right.
        xs = np.linspace(0, 1, self.w, dtype=np.float32)[None, :]
        grade = np.stack([1.025 - 0.045 * xs, 1.0 + 0.0 * xs, 0.965 + 0.05 * xs], axis=-1)
        arr[..., :3] = np.clip(arr[..., :3] * (1 + noise[..., None]) * grade, 0, 255)
        return Image.fromarray(arr.astype(np.uint8), "RGBA")


# ----------------------------------------------------------------------------
# The head (shared by portraits and sprites). Units: portrait pixels, scaled by s.
# ----------------------------------------------------------------------------

class Head:
    def __init__(self, painter, cid, look, cast, cx, ey, s, feature_boost=1.0):
        self.p = painter
        self.id = cid
        self.look = look
        self.c = cast
        self.cx, self.ey, self.s = cx, ey, s
        self.fb = feature_boost
        self.male = cast["sex"] == "m"
        self.skin = hexrgb(look.get("skin", "#f1d5c4"))
        self.hair = hexrgb(look.get("hair", "#3b2620"))
        self.eye = hexrgb(look.get("eyes", "#5a3a2a"))
        self.rng = random.Random(cid)
        self.face_mask = None
        self.bang_mask = None

    def P(self, x, y):
        return (self.cx + x * self.s, self.ey + y * self.s)

    def pts(self, rel):
        return [self.P(x, y) for x, y in rel]

    def W(self, w):
        return w * self.s * self.fb

    # Face -------------------------------------------------------------------
    def face_points(self):
        jaw = 1.08 if self.male else 1.0
        chin = 168 if self.male else 160
        rel = [(-116, -150), (-124, -60), (-120, 10), (-110 * jaw, 62), (-86 * jaw, 110), (-46 * jaw, 146),
               (0, chin), (46 * jaw, 146), (86 * jaw, 110), (110 * jaw, 62), (120, 10), (124, -60), (116, -150),
               (62, -198), (0, -210), (-62, -198)]
        return spline(self.pts(rel), True, 8)

    def draw_ears(self):
        p = self.p
        for side in (-1, 1):
            c = self.P(side * 124, 22)
            m = p.ellipse(c, (17 * self.s, 31 * self.s))
            p.shade(m, self.skin, dark(self.skin, 0.6), shadow=0.45, shadow_shift=(-side * 6 * self.s, -4 * self.s),
                    soft=2 * self.s, line_w=1.6 * self.s * self.fb)
            p.stroke(bezier(self.P(side * 120, 6), self.P(side * 132, 22), self.P(side * 122, 42)), self.W(3),
                     dark(self.skin, 0.7), 0.5)

    def draw_face(self):
        p = self.p
        mask = p.poly(self.face_points())
        self.face_mask = mask
        skin_light = light(self.skin, 0.12)
        p.shade(mask, self.skin, None, shadow=0.0, gradient=(skin_light, mix(self.skin, (236, 170, 150), 0.18),
                                                             self.ey - 200 * self.s, self.ey + 170 * self.s))
        # Soft shadow on the window side of the face and under the cheekbone.
        band = p.minus(mask, p.shift(mask, -26 * self.s, -6 * self.s))
        p.fill(p.inter(p.blur(band, 8 * self.s), mask), dark(self.skin, 0.75), 0.28)
        # Warm cheeks (always a little).
        for side in (-1, 1):
            p.fill(p.blur(p.ellipse(self.P(side * 70, 58), (40 * self.s, 22 * self.s)), 12 * self.s),
                   (240, 150, 130), 0.10, clip=mask)
        # Light on the forehead / nose bridge.
        p.fill(p.blur(p.ellipse(self.P(-20, -60), (60 * self.s, 70 * self.s)), 18 * self.s), (255, 246, 232), 0.22, clip=mask)
        age = self.c.get("age", 0.0)
        if self.c.get("stubble"):
            jaw = p.inter(p.blur(p.poly(self.pts([(-120, 70), (-60, 100), (0, 118), (60, 100), (120, 70), (110, 120),
                                                  (60, 160), (0, 180), (-60, 160), (-110, 120)])), 8 * self.s), mask)
            p.fill(jaw, (110, 110, 125), 0.22 * self.c["stubble"] / 0.35)
        p.outline(mask, dark(self.skin, 0.9), 2.0 * self.s * self.fb if self.s > 0.5 else 1.6 * self.fb * max(self.s, 0.3) * 2.2, 0.8)
        if age > 0:
            for side in (-1, 1):  # Smile lines and a soft line under the eyes.
                p.stroke(bezier(self.P(side * 44, 70), self.P(side * 52, 96), self.P(side * 40, 118)), self.W(2.4),
                         dark(self.skin, 0.7), 0.35 * age)
        if self.c.get("freckles"):
            for x, y in ((-30, 50), (-40, 44), (-20, 46), (24, 46), (34, 50), (42, 44)):
                p.fill(p.ellipse(self.P(x, y), (1.4 * self.s * self.fb, 1.2 * self.s * self.fb)), (200, 136, 110), 0.28)

    def draw_neck(self, bottom):
        p = self.p
        w = 46 if self.male else 40
        rel = [(-w, 80), (w, 80), (w + 4, bottom), (-w - 4, bottom)]
        m = p.poly(self.pts(rel))
        p.shade(m, dark(self.skin, 0.12), dark(self.skin, 0.9), shadow=0.3, shadow_shift=(-10 * self.s, 0), soft=4 * self.s,
                line_w=1.8 * max(self.s, 0.5))
        return m

    def chin_shadow(self, under_mask):
        p = self.p
        face = self.face_mask if self.face_mask is not None else p.poly(self.face_points())
        cast = p.inter(p.shift(face, 4 * self.s, 26 * self.s), under_mask)
        cast = p.minus(cast, face)
        p.fill(p.blur(cast, 5 * self.s), dark(self.skin, 1.0), 0.55)

    # Features ---------------------------------------------------------------
    def eye_geo(self, side):
        ew = 54 * self.c["eye_w"] * (0.9 if self.male else 1.0)
        eh = 44 * self.c["eye_h"]
        ex, ey = 60 * side, 6
        return ew, eh, ex, ey

    def lid_curves(self, side, open_amount, mode):
        ew, eh, ex, ey = self.eye_geo(side)
        tilt = self.c["tilt"] * eh
        top, bot = [], []
        for k in range(25):
            u = -1 + 2 * k / 24  # -1 inner corner -> +1 outer corner
            x = ex + side * u * ew / 2
            corner_y = ey + (u + 1) / 2 * tilt
            arch = (1 - u * u) ** 0.75
            ty = corner_y - eh * 0.62 * open_amount * arch * (1.0 + 0.12 * u)
            low = 0.32 * eh * (1 - u * u) ** 0.9
            by = corner_y + low
            if mode == "smile":  # Cheeks push the lower lid up.
                by = corner_y + low * 0.15 - eh * 0.12 * (1 - u * u)
            top.append((x, ty))
            bot.append((x, by))
        return top, bot

    def draw_eye(self, side, e, blink):
        p = self.p
        ew, eh, ex, ey = self.eye_geo(side)
        lash_w = (5.0 if not self.male else 3.6) * (0.75 + 0.35 * self.c["lash"])
        line_col = mix(LINE, (40, 26, 24), 0.6)
        mode = e["eyes"]
        if blink or mode == "arc":
            # Closed eye: curve down (blink) or up (a laughing ^).
            up = mode == "arc"
            pts = []
            for k in range(21):
                u = -1 + 2 * k / 20
                x = ex + side * u * ew / 2
                y = ey + 6 + (u + 1) / 2 * self.c["tilt"] * eh
                y += (-1 if up else 1) * eh * 0.22 * (1 - u * u)
                pts.append(self.P(x, y - (6 if up else 0)))
            p.stroke(pts, self.W(lash_w), line_col, 0.95, taper=(0.25, 0.1))
            if not up and not self.male:  # A few lashes on the closed lid.
                end = pts[-1]
                p.stroke([end, (end[0] + side * self.W(7), end[1] + self.W(5))], self.W(2.5), line_col, 0.85)
            return
        open_amount = e["open"]
        top, bot = self.lid_curves(side, open_amount, mode)
        sclera_pts = self.pts(top + bot[::-1])
        sclera = p.poly(sclera_pts)
        p.fill(sclera, (250, 244, 238))
        # Iris: small and dark, mostly filling the eye height.
        lx, ly = e["look"]
        ir = (ew * 0.27, eh * 0.43)
        ic = (ex + lx * 0.9 + side * ew * 0.02, ey - eh * 0.06 + ly * 0.7)
        iris = p.inter(p.ellipse(self.P(*ic), (ir[0] * self.s * self.fb ** 0, ir[1] * self.s)), sclera)
        deep = dark(self.eye, 0.85)
        p.gradient_fill(iris, mix(deep, (20, 14, 12), 0.5), light(self.eye, 0.15),
                        self.ey + (ic[1] - ir[1]) * self.s, self.ey + (ic[1] + ir[1]) * self.s)
        pupil = p.inter(p.ellipse(self.P(ic[0], ic[1] + 1), (ir[0] * 0.48 * self.s, ir[1] * 0.55 * self.s)), sclera)
        p.fill(pupil, (28, 18, 16), 0.85)
        # Shadow of the upper lid across the top of the eye.
        lid_shadow = p.inter(p.blur(p.shift(p.stroke_mask(self.pts(top), self.W(10), (0, 0)), 0, 4 * self.s), 3 * self.s), sclera)
        p.fill(lid_shadow, (120, 90, 90), 0.45)
        # Highlights (the window is on the right).
        hl = (ic[0] + ir[0] * 0.38, ic[1] - ir[1] * 0.38)
        p.fill(p.inter(p.ellipse(self.P(*hl), (self.W(5.2), self.W(5.6))), sclera), (255, 255, 255), 0.95)
        p.fill(p.inter(p.ellipse(self.P(ic[0] - ir[0] * 0.35, ic[1] + ir[1] * 0.45), (self.W(2.6), self.W(2.4))), sclera),
               (255, 250, 240), 0.7)
        # Upper lid line: thick, heavier at the outer corner, with a small flick.
        prof = lambda t: 0.35 + 0.65 * min(1.0, t * 1.6) * (1.0 if t < 0.92 else (1 - t) / 0.08 * 0.8 + 0.2)
        top_line = self.pts(top)
        p.stroke(top_line, self.W(lash_w), line_col, 0.95, profile=prof)
        if not self.male:
            end = top_line[-1]
            p.stroke([top_line[-3], end, (end[0] + side * self.W(7 * self.c["lash"]), end[1] - self.W(3))],
                     self.W(2.6), line_col, 0.9, taper=(0.0, 0.7))
        # Lower lash: short and soft at the outer half.
        lower = self.pts(bot[13:])
        p.stroke(lower, self.W(2.2), line_col, 0.55, taper=(0.6, 0.2))
        # Double-eyelid crease.
        crease = self.pts([(x, y - eh * 0.2 - 3) for x, y in top[5:22]])
        p.stroke(crease, self.W(1.8), dark(self.skin, 0.75), 0.4, taper=(0.4, 0.4))

    def draw_eye_extras(self, e):
        p = self.p
        bags = max(e.get("bags", 0.0), self.c.get("bags", 0.0))
        for side in (-1, 1):
            ew, eh, ex, ey = self.eye_geo(side)
            if bags > 0:
                p.stroke(self.pts(bezier((ex - side * ew * 0.25, ey + eh * 0.5), (ex + side * ew * 0.05, ey + eh * 0.72),
                                         (ex + side * ew * 0.4, ey + eh * 0.5), 10)),
                         self.W(6), (170, 120, 135), 0.22 * bags, soft=2 * self.s)
            if self.c.get("age"):
                for k in (-1, 0, 1):  # Crow's feet.
                    sx = ex + side * (ew * 0.62)
                    p.stroke([self.P(sx, ey + k * 7), self.P(sx + side * 10, ey + k * 10 - 2)], self.W(1.6),
                             dark(self.skin, 0.7), 0.3 * self.c["age"])

    def draw_brows(self, e):
        p = self.p
        raise_, tilt, arch = e["brow"]
        width = 7.5 if self.male else 5.2
        col = dark(self.hair, 0.25) if sum(self.hair) < 450 else mix(self.hair, (120, 110, 105), 0.45)
        for side in (-1, 1):
            ew, eh, ex, ey = self.eye_geo(side)
            by = ey - eh * 0.62 - 30 - raise_
            pts = []
            for k in range(13):
                u = -0.95 + 2.05 * k / 12
                x = ex + side * u * ew * 0.55 + side * 2
                y = by - arch * 7 * (1 - u * u) - tilt * 8 * (-u) + (u + 1) * 1.5
                pts.append(self.P(x, y))
            prof = lambda t: (0.55 + 0.45 * min(1, t * 4)) * (1.0 - 0.7 * t)
            p.stroke(pts, self.W(width), col, 0.92, profile=prof)

    def draw_nose(self):
        p = self.p
        p.stroke(self.pts(bezier((6, 44), (10, 58), (2, 64), 8)), self.W(2.6), dark(self.skin, 0.85), 0.55, taper=(0.5, 0.3))
        p.fill(p.blur(p.ellipse(self.P(12, 52), (self.W(6), self.W(12))), 3 * self.s), dark(self.skin, 0.6), 0.25)
        p.fill(p.ellipse(self.P(-2, 48), (self.W(2.4), self.W(3.2))), (255, 250, 242), 0.5)

    def draw_mouth(self, e, talk):
        p = self.p
        shape, amount = e["mouth"]
        my = 102 if not self.male else 106
        mw = 34 if not self.male else 38
        line_col = (120, 62, 54)
        inside = (132, 56, 54)
        tongue = (222, 128, 124)
        if self.c.get("moustache"):
            my += 4
        if talk:
            if shape == "open":
                amount *= 0.55
            elif shape == "o":
                amount *= 1.35
            else:
                shape, amount = "open", 0.42 + max(0.0, amount) * 0.25
        if shape in ("line", "side"):
            pts = []
            shift = 6 if shape == "side" else 0
            for k in range(13):
                u = -1 + 2 * k / 12
                x = u * mw / 2 * (0.9 + 0.2 * max(amount, 0)) + shift
                y = my - amount * 7 * u * u + (3 * u if shape == "side" else 0)
                pts.append(self.P(x, y))
            p.stroke(pts, self.W(3.4), line_col, 0.9, taper=(0.3, 0.3))
            if amount > 0.4:  # Lower lip hint.
                p.stroke(self.pts([(-6, my + 9), (0, my + 10), (6, my + 9)]), self.W(2.2), dark(self.skin, 0.6), 0.35)
        elif shape == "wavy":
            pts = [self.P(-mw * 0.45 + k * mw * 0.9 / 16, my + 2.6 * math.sin(k / 16 * math.pi * 3) - amount * 2) for k in range(17)]
            p.stroke(pts, self.W(3.0), line_col, 0.9, taper=(0.3, 0.3))
        elif shape == "o":
            r = (7 * amount, 9 * amount)
            m = p.ellipse(self.P(0, my + 4), (self.W(r[0]), self.W(r[1])))
            p.fill(m, inside)
            p.fill(p.inter(p.ellipse(self.P(0, my + 4 + r[1] * 0.6), (self.W(r[0] * 0.8), self.W(r[1] * 0.5))), m), tongue, 0.8)
            p.outline(m, line_col, self.W(1.8))
        elif shape == "open":
            depth = 7 + 12 * amount
            width = mw * (0.9 + 0.3 * amount)
            top, bottom = [], []
            for k in range(17):
                u = -1 + 2 * k / 16
                x = u * width / 2
                ty = my - 6 * u * u - 2
                top.append((x, ty))
                bottom.append((x, ty + depth * (1 - u * u) ** 0.8))
            m = p.poly(self.pts(top + bottom[::-1]))
            p.fill(m, inside)
            p.fill(p.inter(p.ellipse(self.P(0, my + depth * 0.95), (self.W(width * 0.28), self.W(depth * 0.4))), m), tongue, 0.8)
            p.fill(p.inter(p.stroke_mask(self.pts(top), self.W(4), (0, 0)), m), (252, 246, 240), 0.7)  # teeth
            p.outline(m, line_col, self.W(1.8))
        # Moustache sits over the mouth.
        if self.c.get("moustache"):
            col = light(self.hair, 0.05)
            for side in (-1, 1):
                m = p.poly(spline(self.pts([(0, 80), (side * 22, 80), (side * 34, 92), (side * 26, 96), (0, 90)]), True, 6))
                p.shade(m, col, dark(col, 0.5), shadow=0.25, shadow_shift=(-3 * self.s, -3 * self.s), soft=1.5 * self.s,
                        line_w=1.2 * self.s)

    def draw_blush(self, e):
        p = self.p
        amount = e.get("blush", 0.3)
        for side in (-1, 1):
            c = self.P(side * 66, 58)
            m = p.blur(p.ellipse(c, (self.W(30), self.W(11))), 8 * self.s)
            p.fill(m, (236, 130, 118), 0.24 * amount + 0.04, clip=self.face_mask)
            if e.get("hatch"):
                for k in range(3):
                    x = side * 68 - 14 + k * 11
                    p.stroke([self.P(x + 4, 50), self.P(x - 2, 62)], self.W(2.2), (214, 96, 90), 0.6)

    def draw_glasses(self):
        p = self.p
        kind = self.c.get("glasses")
        if not kind:
            return
        frame = (70, 52, 44) if kind == "rect" else (176, 146, 96)
        width = 3.6 if kind == "rect" else 2.8
        for side in (-1, 1):
            ew, eh, ex, ey = self.eye_geo(side)
            if kind == "rect":
                rel = [(ex - 40, ey - 26), (ex + 40, ey - 26), (ex + 38, ey + 24), (ex - 38, ey + 24)]
                rim = spline(self.pts(rel), True, 6)
            else:
                rim = ellipse_pts(self.P(ex, ey + 2), (self.W(39), self.W(35)), 40)
            lens = p.poly(rim)
            p.fill(lens, (230, 240, 250), 0.10)
            glare = p.inter(p.stroke_mask([self.P(ex + 6, ey - 26), self.P(ex + 30, ey - 2)], self.W(9), (0.3, 0.3)), lens)
            p.fill(glare, (255, 255, 255), 0.30)
            p.stroke(rim + [rim[0]], self.W(width), frame, 0.95, taper=(0, 0))
            p.stroke([self.P(ex + side * 40, ey - 8), self.P(ex + side * 64, ey - 12)], self.W(width), frame, 0.9, taper=(0, 0))
        p.stroke(self.pts(bezier((-22, -2), (0, -10), (22, -2), 8)), self.W(width), frame, 0.95, taper=(0, 0))

    def draw_features(self, e, blink=False, talk=False):
        for side in (-1, 1):
            self.draw_eye(side, e, blink)
        self.draw_eye_extras(e)
        self.draw_nose()
        self.draw_mouth(e, talk)
        self.draw_blush(e)
        self.draw_glasses()


# ----------------------------------------------------------------------------
# Hair. Each style is: a back layer (behind the head), and a front layer
# (fringe and face-framing locks) drawn after the face.
# ----------------------------------------------------------------------------

def lock(h, root, tip, width, bend=0.0, root_w=None):
    """A tapered lock of hair from root to a pointed tip (head-relative units)."""
    rx, ry = root
    tx, ty = tip
    mx, my = (rx + tx) / 2 + bend, (ry + ty) / 2
    dx, dy = tx - rx, ty - ry
    d = math.hypot(dx, dy) or 1
    nx, ny = -dy / d, dx / d
    w = width / 2
    rw = (root_w or width) / 2
    left = bezier((rx + nx * rw, ry + ny * rw), (mx + nx * w * 0.8, my + ny * w * 0.8), (tx, ty), 14)
    right = bezier((tx, ty), (mx - nx * w * 0.8, my - ny * w * 0.8), (rx - nx * rw, ry - ny * rw), 14)
    return h.p.poly(h.pts(left + right))


def hair_cap_points(h, wide=1.0, low=0.0):
    rel = [(-150 * wide, -20 + low), (-158 * wide, -100), (-128, -175), (-70, -214), (0, -226), (70, -214), (128, -175),
           (158 * wide, -100), (150 * wide, -20 + low), (120, -110), (0, -150), (-120, -110)]
    return spline(h.pts(rel), True, 8)


class Hair:
    def __init__(self, head):
        self.h = head
        self.p = head.p
        self.col = head.hair
        self.style = head.c["hair"]
        self.fringe = head.c.get("fringe", "soft")
        self.rng = random.Random(head.id + "hair")

    def paint_mass(self, mask, strands=None, ring=True, rim=0.35):
        h, p = self.h, self.p
        base = self.col
        shade_col = dark(base, 0.9)
        p.gradient_fill(mask, light(base, 0.06), dark(base, 0.35), h.ey - 230 * h.s, h.ey + 300 * h.s)
        band = p.minus(mask, p.shift(mask, -18 * h.s, -12 * h.s))
        p.fill(p.inter(p.blur(band, 3 * h.s), mask), shade_col, 0.55)
        if ring:  # Soft shine band.
            ring_m = p.stroke_mask(h.pts(bezier((-120, -150), (0, -205), (120, -150), 30)), h.W(18), (0.3, 0.3))
            p.fill(p.inter(p.blur(ring_m, 3 * h.s), mask), light(base, 0.35), 0.38)
        for pts, w, a in strands or []:
            p.stroke(h.pts(pts), h.W(w), dark(base, 0.8), a, taper=(0.3, 0.4), clip=mask)
        band = p.minus(mask, p.shift(mask, -6 * h.s, 0))
        p.fill(p.inter(p.blur(band, 1.2 * h.s), mask), mix(COOL, light(base, 0.4), 0.4), rim)
        p.outline(mask, mix(base, LINE, 0.55) if sum(base) > 450 else (dark(base, 1.0) if sum(base) > 300 else mix(dark(base, 1.0), (20, 12, 12), 0.5)),
                  max(1.4, 2.2 * h.s * 2 if h.s < 0.5 else 2.4 * h.s), 0.8)

    # Back layer (before body and face) ---------------------------------------
    def back(self):
        h, p = self.h, self.p
        st = self.style
        if st == "long_wavy":
            rel = [(-150, -40), (-176, 80), (-196, 230), (-214, 360), (-186, 470), (-200, 560), (-120, 600), (0, 560),
                   (120, 600), (200, 560), (186, 470), (214, 360), (196, 230), (176, 80), (150, -40), (0, -150)]
            m = p.poly(spline(h.pts(rel), True, 10))
            strands = [(bezier((-140, 40), (-180, 250), (-160, 520), 16), 3, 0.5),
                       (bezier((150, 40), (190, 280), (170, 540), 16), 3, 0.5),
                       (bezier((-100, 120), (-150, 330), (-120, 560), 16), 2.4, 0.4)]
            self.paint_mass(m, strands, ring=False)
        elif st in ("bob", "bob_straight"):
            rel = [(-152, -40), (-170, 50), (-166, 140), (-130, 150), (0, 120), (130, 150), (166, 140), (170, 50), (152, -40),
                   (0, -150)]
            m = p.poly(spline(h.pts(rel), True, 10))
            self.paint_mass(m, ring=False)
        elif st == "ponytail_high":
            m = lock(h, (90, -170), (230, 260), 120, bend=110, root_w=90)
            self.paint_mass(m, [(bezier((100, -150), (230, -20), (215, 240), 16), 3, 0.5)], ring=False)
        elif st == "ponytail_low":
            m = lock(h, (110, 70), (190, 380), 90, bend=40, root_w=70)
            self.paint_mass(m, [(bezier((120, 90), (180, 220), (180, 360), 14), 2.6, 0.5)], ring=False)
        elif st == "bun_low":
            m = p.union(p.ellipse(h.P(-118, 70), (h.W(56) / h.fb, h.W(52) / h.fb)),
                        lock(h, (-140, 90), (-176, 170), 34, bend=-14),
                        lock(h, (-96, 104), (-110, 176), 26, bend=10))
            self.paint_mass(m, [(bezier((-160, 60), (-118, 30), (-80, 70), 12), 2.6, 0.6),
                                (bezier((-150, 95), (-110, 120), (-76, 92), 12), 2.4, 0.55)], ring=False)
        elif st == "bun_side":
            m = p.ellipse(h.P(130, 40), (h.W(54) / h.fb, h.W(52) / h.fb))
            self.paint_mass(m, [(bezier((92, 30), (130, -4), (170, 34), 12), 2.6, 0.6),
                                (bezier((96, 60), (134, 86), (172, 54), 12), 2.4, 0.5)], ring=False)

    # Cap + front layer (after the face) ---------------------------------------
    def front(self):
        h, p = self.h, self.p
        st = self.style
        wide = 1.04 if st in ("long_wavy", "bob", "bob_straight", "messy") else 1.0
        cap = p.poly(hair_cap_points(h, wide))
        parts = [cap]
        r = self.rng
        fr = self.fringe

        # Fringe ---------------------------------------------------------------
        if fr == "side":  # Suzanne: light side-swept fringe, parting on her right.
            parts += [lock(h, (40, -200), (-70, -46), 70, bend=-30), lock(h, (10, -196), (-112, -30), 56, bend=-20),
                      lock(h, (60, -190), (26, -62), 40, bend=10), lock(h, (96, -180), (92, -40), 46, bend=6),
                      lock(h, (-60, -186), (-128, -60), 50, bend=-6)]
        elif fr in ("soft", "soft_full"):
            n = 7 if fr == "soft_full" else 6
            for k in range(n):
                x = -120 + k * 240 / (n - 1)
                tip_y = (-30 if fr == "soft_full" else -46) + r.uniform(-10, 12)
                parts.append(lock(h, (x * 0.8, -196), (x + r.uniform(-14, 14), tip_y), 58 + r.uniform(-6, 10),
                                  bend=r.uniform(-12, 12)))
        elif fr == "blunt":  # Emilia: straight fringe with a slightly uneven edge.
            rel = [(-128, -150), (-130, -36), (-90, -30), (-60, -34), (-30, -28), (0, -32), (30, -27), (60, -33), (90, -29),
                   (130, -36), (128, -150), (0, -200)]
            parts.append(p.poly(spline(h.pts(rel), True, 6)))
        elif fr == "part":  # Daniel: neat side part, combed across.
            parts += [lock(h, (-40, -190), (124, -92), 90, bend=-20), lock(h, (-20, -186), (84, -108), 70, bend=-10),
                      lock(h, (-60, -184), (-136, -90), 60, bend=6)]
        elif fr == "swept_back":  # Eleanor: soft waves swept back from the face.
            parts += [lock(h, (-10, -200), (-134, -84), 70, bend=-26), lock(h, (10, -200), (134, -84), 70, bend=26),
                      lock(h, (-6, -196), (-74, -124), 96, bend=-26), lock(h, (6, -196), (84, -120), 96, bend=24),
                      lock(h, (-60, -180), (-128, -98), 60, bend=-14)]
        elif fr == "loose":  # Ren: loose strands falling from a centre part.
            parts += [lock(h, (-10, -206), (-96, -40), 50, bend=-24), lock(h, (10, -206), (90, -30), 46, bend=20),
                      lock(h, (-40, -200), (-130, -10), 40, bend=-10), lock(h, (0, -210), (-30, -70), 34, bend=-8)]
        elif fr == "messy":  # Theo: wavy, overgrown.
            for k in range(7):
                x = -126 + k * 42
                parts.append(lock(h, (x * 0.7, -206), (x + r.uniform(-22, 22), -40 + r.uniform(-18, 16)),
                                  54 + r.uniform(-4, 12), bend=r.uniform(-24, 24)))
        elif fr == "none":  # Walter: neatly combed with a side part.
            parts += [lock(h, (-40, -196), (-150, -96), 110, bend=-24), lock(h, (-30, -196), (146, -112), 120, bend=24),
                      lock(h, (40, -190), (150, -70), 60, bend=10), lock(h, (-20, -192), (-96, -122), 84, bend=-22),
                      lock(h, (0, -192), (64, -128), 74, bend=20)]

        # Face-framing locks and side hair --------------------------------------
        if st == "bun_low":
            parts += [lock(h, (-124, -110), (-112, 112), 36, bend=-14), lock(h, (126, -110), (118, 92), 34, bend=16)]
        elif st == "long_wavy":
            parts += [lock(h, (-140, -120), (-150, 300), 60, bend=-26, root_w=50),
                      lock(h, (140, -120), (156, 330), 64, bend=28, root_w=50),
                      lock(h, (-126, -80), (-118, 130), 36, bend=-12)]
        elif st in ("bob", "bob_straight"):
            curve = 10 if st == "bob" else 0
            for side in (-1, 1):
                parts += [lock(h, (side * 138, -110), (side * (104 + curve), 146), 62, bend=side * -20, root_w=56),
                          lock(h, (side * 150, -70), (side * 152, 150), 50, bend=side * 16, root_w=40),
                          lock(h, (side * 124, -120), (side * 120, 96), 40, bend=side * -10)]
        elif st in ("ponytail_high", "ponytail_low"):
            parts += [lock(h, (-124, -110), (-118, 70 if st == "ponytail_high" else 110), 30, bend=-10),
                      lock(h, (124, -110), (114, 60), 28, bend=10)]
        elif st == "bun_side":
            parts += [lock(h, (-130, -120), (-128, 10), 34, bend=-10)]
        elif st in ("short_neat", "short_combed"):
            parts += [lock(h, (-140, -110), (-136, 20), 26, bend=-4), lock(h, (140, -110), (136, 20), 26, bend=4)]
        elif st == "messy":
            parts += [lock(h, (-140, -110), (-142, 50), 40, bend=-14), lock(h, (140, -110), (146, 46), 40, bend=14)]

        # Locks may not poke out above the head's outline.
        allowed = Painter.union(p.poly(hair_cap_points(h, wide * 1.02)), p.poly(h.pts([(-400, -150), (400, -150), (400, 900), (-400, 900)])))
        mask = Painter.union(cap, *[Painter.inter(m, allowed) for m in parts[1:]])
        h.bang_mask = mask
        # Shadow the hair casts on the forehead.
        cast = p.inter(p.shift(mask, 6 * h.s, 14 * h.s), h.face_mask)
        cast = p.minus(cast, mask)
        p.fill(p.blur(cast, 5 * h.s), dark(h.skin, 0.95), 0.5)

        strands = []
        for k in range(6):
            x = -110 + k * 44 + r.uniform(-8, 8)
            strands.append((bezier((x * 0.5, -196), (x * 0.9, -140), (x * 1.05 + r.uniform(-10, 10), -60), 14), 2.6, 0.45))
        if st == "short_combed" or self.fringe == "swept_back":
            strands = [(bezier((x * 0.4 - 20, -200), (x * 1.0, -170), (x * 1.5, -100), 12), 2.4, 0.4) for x in (-90, -60, -30, 30, 60, 90)]
        self.paint_mass(mask, strands)

        # Grey temples, clips and pins.
        if h.c.get("grey_temples"):
            for side in (-1, 1):
                p.fill(p.blur(p.ellipse(h.P(side * 140, -30), (h.W(10), h.W(26))), 6 * h.s), (150, 146, 142), 0.35, clip=mask)
        if h.c.get("pins"):  # Suzanne's two brass hairpins (her mother's), on her left (viewer's right).
            for k in range(2):
                a = h.P(78 + k * 16, -158 + k * 10)
                b = h.P(126 + k * 12, -118 + k * 14)
                p.stroke([a, b], h.W(6), (196, 150, 74), 1.0, taper=(0.1, 0.1))
                p.stroke([a, b], h.W(2), (250, 216, 140), 0.8, taper=(0.3, 0.3))
        if h.c.get("clip"):  # Mika's small gold clip.
            m = p.poly(h.pts([(96, -150), (134, -128), (128, -116), (90, -138)]))
            p.shade(m, (214, 176, 92), (120, 86, 40), shadow=0.3, shadow_shift=(-2 * h.s, -2 * h.s), soft=h.s, line_w=1.4 * h.s)


# ----------------------------------------------------------------------------
# Clothes and bodies
# ----------------------------------------------------------------------------

class Outfit:
    """Torso clothing, drawn for both the bust and the full body.
    geo: dict with shoulder_y, chest/waist/hip y and widths, all in canvas pixels."""

    def __init__(self, painter, cid, look, cast, scale):
        self.p = painter
        self.id = cid
        self.look = look
        self.c = cast
        self.s = scale
        self.main = hexrgb(look.get("outfit", "#8a7a6a"))
        self.accent = hexrgb(look.get("accent", "#d8d2c4"))
        self.skin = hexrgb(look.get("skin", "#f1d5c4"))

    def part(self, pts, color, shadow=0.4, smooth=True, line=True, rim=0.25, steps=6):
        p = self.p
        m = p.poly(spline(pts, True, steps) if smooth else pts)
        p.shade(m, color, dark(color, 1.0) if line else None, shadow=shadow, shadow_shift=(-22 * self.s, -6 * self.s),
                soft=6 * self.s, rim=rim, rim_shift=8 * self.s, line_w=max(1.3, 2.4 * self.s))
        return m

    def fold(self, pts, color, alpha=0.35, width=3.0, clip=None):
        self.p.stroke(pts, max(1.0, width * self.s), dark(color, 1.0), alpha, taper=(0.4, 0.4), clip=clip)


def torso_shape(cx, top, sw, waist_y, ww, bottom, bw, s):
    """Shoulders -> waist -> bottom, as points (canvas pixels)."""
    return [(cx - sw * 0.42, top - 8 * s), (cx - sw * 0.86, top + 10 * s), (cx - sw, top + 46 * s),
            (cx - ww * 1.02, waist_y), (cx - bw, bottom), (cx + bw, bottom), (cx + ww * 1.02, waist_y),
            (cx + sw, top + 46 * s), (cx + sw * 0.86, top + 10 * s), (cx + sw * 0.42, top - 8 * s), (cx, top - 2 * s)]


def draw_clothes(o, cx, top, sw, waist_y, ww, bottom, bw, neck_w, body_pts=None):
    """Upper-body clothes for every outfit. Coordinates are canvas pixels; s = size factor."""
    p, s, kind = o.p, o.s, o.c["outfit"]
    main, acc = o.main, o.accent
    body_pts = body_pts or torso_shape(cx, top, sw, waist_y, ww, bottom, bw, s)
    neck_l, neck_r = cx - neck_w, cx + neck_w

    def v_neck(depth, width_k=1.0):
        return [(neck_l - 4 * s * width_k, top - 6 * s), (cx, top + depth), (neck_r + 4 * s * width_k, top - 6 * s)]

    if kind == "apron":
        body = o.part(body_pts, main)
        # Blouse collar.
        for side in (-1, 1):
            o.part([(cx, top + 34 * s), (cx + side * neck_w * 1.25, top - 10 * s), (cx + side * neck_w * 2.1, top + 12 * s),
                    (cx + side * 16 * s, top + 44 * s)], light(main, 0.25), shadow=0.25, smooth=False)
        p.fill(p.ellipse((cx, top + 58 * s), (3.5 * s, 3.5 * s)), dark(main, 0.5), 0.8)
        # Apron bib with straps.
        bib_top = top + 92 * s
        o.part([(cx - sw * 0.52, bib_top), (cx + sw * 0.52, bib_top), (cx + ww * 0.95, waist_y),
                (cx + bw * 1.02, bottom), (cx - bw * 1.02, bottom), (cx - ww * 0.95, waist_y)], acc, smooth=False, shadow=0.45)
        for side in (-1, 1):
            p.stroke([(cx + side * sw * 0.48, bib_top + 2 * s), (cx + side * neck_w * 1.5, top - 4 * s)], 10 * s, dark(acc, 0.1), 1.0,
                     taper=(0, 0))
        # Pocket with a little cup.
        pk = (cx + sw * 0.18, bib_top + 52 * s)
        o.part([(pk[0] - 30 * s, pk[1] - 18 * s), (pk[0] + 30 * s, pk[1] - 18 * s), (pk[0] + 28 * s, pk[1] + 24 * s),
                (pk[0] - 28 * s, pk[1] + 24 * s)], dark(acc, 0.12), shadow=0.2, smooth=False, rim=0)
        p.stroke([(pk[0] - 7 * s, pk[1] - 4 * s), (pk[0] - 6 * s, pk[1] + 8 * s), (pk[0] + 6 * s, pk[1] + 8 * s),
                  (pk[0] + 7 * s, pk[1] - 4 * s)], max(1.0, 2.2 * s), (236, 226, 200), 0.9, taper=(0, 0))
        if waist_y < bottom - 10 * s:
            p.stroke([(cx - ww, waist_y), (cx + ww, waist_y)], 9 * s, dark(acc, 0.25), 0.9, taper=(0, 0))
        return body
    if kind == "dress":  # Dressed up for opening day (Mum in the family photo): floral dress, round collar.
        body = o.part(body_pts, main, shadow=0.3)
        # Tiny white flowers scattered over the dress.
        row = 0
        y = top + 70 * s
        while y < bottom - 12 * s:
            x = cx - ww * 0.85 + (row % 2) * 22 * s
            while x < cx + ww * 0.85:
                if abs(x - cx) > 26 * s or y > top + 130 * s:
                    for k in range(5):
                        a = k * math.tau / 5
                        p.fill(p.ellipse((x + math.cos(a) * 4.2 * s, y + math.sin(a) * 4.2 * s), (2.6 * s, 2.6 * s)),
                               light(main, 0.75), 0.85)
                    p.fill(p.ellipse((x, y), (1.8 * s, 1.8 * s)), (236, 196, 110), 0.9)
                x += 44 * s
            y += 40 * s
            row += 1
        # Rounded white collar.
        for side in (-1, 1):
            o.part([(cx, top + 30 * s), (cx + side * neck_w * 1.1, top - 8 * s), (cx + side * neck_w * 2.3, top + 6 * s),
                    (cx + side * neck_w * 2.4, top + 34 * s), (cx + side * 30 * s, top + 52 * s), (cx + side * 6 * s, top + 44 * s)],
                   acc, shadow=0.25, rim=0.2)
        # Little buttons down the front.
        for i in range(3):
            by = top + 66 * s + i * 30 * s
            p.fill(p.ellipse((cx, by), (4 * s, 4 * s)), light(acc, 0.1), 0.95)
            p.fill(p.ellipse((cx - 1 * s, by - 1 * s), (1.5 * s, 1.5 * s)), (255, 255, 255), 0.7)
        return body
    if kind == "sailor":  # School sailor uniform (teen Suzanne in the family photo).
        body = o.part(body_pts, main, shadow=0.3)
        for side in (-1, 1):
            # Navy sailor collar: over the shoulder and down to a V on the chest.
            o.part([(cx + side * neck_w, top - 8 * s), (cx + side * sw * 0.95, top + 24 * s), (cx + side * sw * 0.72, top + 92 * s),
                    (cx + side * 10 * s, top + 178 * s), (cx, top + 172 * s), (cx, top + 128 * s)], acc, shadow=0.35, smooth=False)
            # White stripe along its edge.
            p.stroke([(cx + side * sw * 0.86, top + 30 * s), (cx + side * sw * 0.65, top + 90 * s), (cx + side * 14 * s, top + 162 * s)],
                     max(1.0, 4 * s), (246, 244, 238), 0.95, taper=(0, 0))
        # Red ribbon tied at the V.
        ribbon = (192, 69, 63)
        for side in (-1, 1):
            o.part([(cx + side * 4 * s, top + 152 * s), (cx + side * 24 * s, top + 232 * s), (cx + side * 8 * s, top + 222 * s),
                    (cx, top + 158 * s)], dark(ribbon, 0.1), shadow=0.3, smooth=False, rim=0)
            o.part([(cx, top + 148 * s), (cx + side * 40 * s, top + 132 * s), (cx + side * 44 * s, top + 160 * s),
                    (cx + side * 4 * s, top + 156 * s)], ribbon, shadow=0.3, rim=0.2)
        p.fill(p.ellipse((cx, top + 150 * s), (10 * s, 9 * s)), dark(ribbon, 0.25))
        return body
    if kind == "sweater":
        body = o.part(body_pts, main, shadow=0.35)
        for k in range(-3, 4):  # Knit ribs.
            x = cx + k * sw * 0.24
            o.fold([(x, top + 60 * s), (x + k * 3 * s, bottom - 4 * s)], main, 0.18, 2.4)
        # Dusty-rose scarf collar.
        o.part([(neck_l - 22 * s, top - 14 * s), (neck_r + 22 * s, top - 14 * s), (neck_r + 34 * s, top + 22 * s),
                (cx, top + 44 * s), (neck_l - 34 * s, top + 22 * s)], acc, shadow=0.4)
        o.part([(cx + 18 * s, top + 26 * s), (cx + 44 * s, top + 30 * s), (cx + 40 * s, top + 120 * s), (cx + 20 * s, top + 116 * s)],
               dark(acc, 0.1), shadow=0.3, smooth=False)
        return body
    if kind in ("suit", "tweed", "blazer"):
        shirt = (236, 232, 222) if kind != "suit" else acc
        if kind == "blazer":
            shirt = main
            main = hexrgb(o.look.get("bottom_color", "#3d4b66"))
        body = o.part(body_pts, main)
        inner = [(neck_l - 6 * s, top - 6 * s), (neck_r + 6 * s, top - 6 * s), (cx + sw * 0.34, top + 70 * s),
                 (cx, top + 210 * s), (cx - sw * 0.34, top + 70 * s)]
        o.part(inner, shirt, shadow=0.3, smooth=False)
        if kind == "tweed":  # Knitted waistcoat.
            o.part([(cx - sw * 0.3, top + 70 * s), (cx, top + 168 * s), (cx + sw * 0.3, top + 70 * s), (cx + sw * 0.4, top + 230 * s),
                    (cx - sw * 0.4, top + 230 * s)], acc, shadow=0.35, smooth=False)
            for k in range(3):
                p.fill(p.ellipse((cx, top + (180 + k * 22) * s), (3 * s, 3 * s)), dark(acc, 0.7), 0.9)
        # Collar points.
        for side in (-1, 1):
            o.part([(cx + side * neck_w * 0.9, top - 8 * s), (cx + side * 2 * s, top + 30 * s), (cx + side * neck_w * 1.6, top + 30 * s)],
                   light(shirt, 0.1), shadow=0.2, smooth=False)
        if kind in ("suit", "tweed"):  # Tie (loosened for Daniel).
            tie = (122, 64, 62) if kind == "suit" else (74, 92, 70)
            off = 6 * s if kind == "suit" else 0
            o.part([(cx - 9 * s + off, top + 22 * s), (cx + 9 * s + off, top + 22 * s), (cx + 16 * s + off, top + 150 * s),
                    (cx + off, top + 172 * s), (cx - 16 * s + off, top + 150 * s)], tie, shadow=0.35, smooth=False)
        # Lapels.
        for side in (-1, 1):
            o.part([(cx + side * neck_w * 1.2, top - 8 * s), (cx + side * sw * 0.5, top + 8 * s), (cx + side * sw * 0.46, top + 74 * s),
                    (cx + side * sw * 0.3, top + 84 * s), (cx + side * 4 * s, top + 214 * s)], dark(main, 0.12) if kind != "tweed" else light(main, 0.05),
                   shadow=0.35, smooth=False)
        if kind == "tweed":
            for k in range(24):  # Tweed flecks.
                rx = cx + (random.Random(k).random() - 0.5) * sw * 1.8
                ry = top + random.Random(k + 99).random() * (bottom - top)
                p.fill(p.ellipse((rx, ry), (1.6 * s, 1.6 * s)), light(main, 0.3), 0.35, clip=body)
        if kind == "blazer" or o.c.get("lanyard"):
            pass
        return body
    if kind == "hoodie":
        body = o.part(body_pts, main)
        # Hood bunched behind the neck.
        o.part([(neck_l - 40 * s, top - 6 * s), (neck_r + 40 * s, top - 6 * s), (neck_r + 30 * s, top + 26 * s), (cx, top + 40 * s),
                (neck_l - 30 * s, top + 26 * s)], dark(main, 0.15), shadow=0.35)
        p.fill(p.poly([(neck_l, top - 2 * s), (neck_r, top - 2 * s), (cx + 10 * s, top + 26 * s), (cx - 10 * s, top + 26 * s)]), acc)
        for side in (-1, 1):  # Drawstrings.
            p.stroke([(cx + side * 16 * s, top + 34 * s), (cx + side * 19 * s, top + 120 * s)], max(1.0, 3 * s), (246, 242, 232), 0.95,
                     taper=(0, 0.2))
        # Earbuds cord.
        p.stroke(spline([(cx - neck_w * 1.4, top - 2 * s), (cx - 10 * s, top + 54 * s), (cx + neck_w * 1.4, top - 2 * s)], False, 8),
                 max(1.0, 1.8 * s), (250, 250, 250), 0.9, taper=(0, 0))
        p.stroke([(cx - sw * 0.6, waist_y + 30 * s), (cx + sw * 0.6, waist_y + 30 * s)], 2.2 * s, dark(main, 1.0), 0.3)
        return body
    if kind == "cardigan_brooch":
        body = o.part(body_pts, main)
        o.part([(neck_l - 8 * s, top - 8 * s), (neck_r + 8 * s, top - 8 * s), (cx + sw * 0.32, top + 60 * s), (cx + sw * 0.18, bottom),
                (cx - sw * 0.18, bottom), (cx - sw * 0.32, top + 60 * s)], acc, shadow=0.3, smooth=False)
        p.fill(p.ellipse((cx, top + 26 * s), (9 * s, 9 * s)), (206, 168, 92))
        p.fill(p.ellipse((cx - 2 * s, top + 24 * s), (3.4 * s, 3.4 * s)), (255, 236, 190), 0.9)
        for side in (-1, 1):
            o.fold([(cx + side * sw * 0.22, top + 60 * s), (cx + side * sw * 0.2, bottom)], main, 0.4, 4)
        return body
    if kind == "work_jacket":
        body = o.part(body_pts, main)
        p.fill(p.poly([(neck_l, top - 4 * s), (neck_r, top - 4 * s), (cx + 6 * s, top + 40 * s), (cx - 6 * s, top + 40 * s)]),
               (60, 58, 56))
        # Tan bandana knotted at the neck.
        o.part([(neck_l - 14 * s, top - 12 * s), (neck_r + 14 * s, top - 12 * s), (cx + 20 * s, top + 26 * s), (cx, top + 60 * s),
                (cx - 20 * s, top + 26 * s)], acc, shadow=0.35, smooth=False)
        o.fold([(cx, top + 40 * s), (cx, bottom)], main, 0.4, 3)
        p.stroke([(cx - 2 * s, top + 44 * s), (cx - 2 * s, bottom)], max(1.0, 2.2 * s), light(main, 0.2), 0.5)
        return body
    if kind == "scrubs":
        body = o.part(body_pts, main)
        p.fill(p.poly(v_neck(70 * s)), main)
        p.fill(p.poly([(neck_l + 2 * s, top - 4 * s), (cx, top + 64 * s), (neck_r - 2 * s, top - 4 * s)]), dark(o.skin, 0.12))
        p.stroke([(neck_l - 4 * s, top - 4 * s), (cx, top + 70 * s), (neck_r + 4 * s, top - 4 * s)], max(1.0, 3 * s), dark(main, 0.6), 0.6)
        # Long cream cardigan, open.
        for side in (-1, 1):
            o.part([(cx + side * neck_w * 1.3, top - 10 * s), (cx + side * sw, top + 40 * s), (cx + side * bw * 1.04, bottom),
                    (cx + side * sw * 0.32, bottom), (cx + side * sw * 0.36, top + 70 * s)], acc, shadow=0.35, smooth=False)
        # Lanyard.
        p.stroke(spline([(cx - neck_w * 1.2, top - 4 * s), (cx - 6 * s, top + 120 * s), (cx + neck_w * 1.2, top - 4 * s)], False, 8),
                 max(1.0, 3 * s), (70, 90, 140), 0.9, taper=(0, 0))
        return body
    if kind == "blazer":
        return o.part(body_pts, main)
    if kind == "cardigan_scarf":
        body = o.part(body_pts, main)
        o.part([(neck_l - 6 * s, top - 6 * s), (neck_r + 6 * s, top - 6 * s), (cx + sw * 0.3, top + 60 * s), (cx + sw * 0.2, bottom),
                (cx - sw * 0.2, bottom), (cx - sw * 0.3, top + 60 * s)], (214, 208, 196), shadow=0.3, smooth=False)
        for k in range(3):
            p.fill(p.ellipse((cx - sw * 0.24, top + (110 + k * 46) * s), (3.4 * s, 3.4 * s)), dark(main, 0.6), 0.9)
        # Mustard scarf, wrapped.
        o.part([(neck_l - 26 * s, top - 26 * s), (neck_r + 26 * s, top - 26 * s), (neck_r + 36 * s, top + 16 * s), (cx, top + 34 * s),
                (neck_l - 36 * s, top + 16 * s)], acc, shadow=0.4)
        o.part([(cx - 30 * s, top + 16 * s), (cx - 6 * s, top + 20 * s), (cx - 10 * s, top + 140 * s), (cx - 34 * s, top + 136 * s)],
               dark(acc, 0.1), shadow=0.3, smooth=False)
        for k in range(4):
            o.fold([(cx - 32 * s + k * 7 * s, top + 128 * s), (cx - 32 * s + k * 7 * s, top + 142 * s)], acc, 0.5, 2)
        return body
    return o.part(body_pts, main)


def hand(p, c, skin, s, side=1):
    m = p.union(p.ellipse(c, (14 * s, 17 * s)), p.ellipse((c[0] - side * 6 * s, c[1] - 6 * s), (8 * s, 9 * s)))
    p.shade(m, skin, dark(skin, 0.8), shadow=0.35, shadow_shift=(-5 * s, -3 * s), soft=2 * s, line_w=max(1.0, 1.6 * s))
    for k in range(3):
        p.stroke([(c[0] - 6 * s + k * 6 * s, c[1] + 8 * s), (c[0] - 6 * s + k * 6 * s, c[1] + 15 * s)], max(0.8, 1.4 * s),
                 dark(skin, 0.7), 0.4)


# ----------------------------------------------------------------------------
# Character: portraits and sprites
# ----------------------------------------------------------------------------

class Character:
    def __init__(self, cid, look, cast):
        self.id = cid
        self.look = look
        self.c = cast

    # Dialogue bust (800 x 1000): eye line y=390, shoulders ~640 -------------
    def portrait_base(self):
        p = Painter(800, 1000, 2)
        h = Head(p, self.id, self.look, self.c, 400, 392, 1.0)
        hair = Hair(h)
        hair.back()
        top = 604
        neck = h.draw_neck(top - 392 + 30)
        o = Outfit(p, self.id, self.look, self.c, 1.0)
        male = self.c["sex"] == "m"
        sw = 236 if male else 212
        nw = 46 if male else 40
        cx = 400
        bust = [(cx - nw - 4, top - 14), (cx - 118, top + 6), (cx - sw * 0.9, top + 28), (cx - sw * 1.02, top + 78),
                (cx - sw * 1.07, top + 220), (cx - sw * 1.1, 1100), (cx + sw * 1.1, 1100), (cx + sw * 1.07, top + 220),
                (cx + sw * 1.02, top + 78), (cx + sw * 0.9, top + 28), (cx + 118, top + 6), (cx + nw + 4, top - 14), (cx, top - 8)]
        body = draw_clothes(o, cx, top, sw, 900, sw * 0.86, 1100, sw * 0.9, nw, body_pts=bust)
        # Arms resting at her sides: a shadowed crease where each arm meets the body.
        arm_col = o.main
        if self.c["outfit"] == "blazer":
            arm_col = hexrgb(self.look.get("bottom_color", "#3d4b66"))
        if self.c["outfit"] in ("scrubs",):
            arm_col = o.accent
        for side in (-1, 1):
            arm = p.poly(spline([(cx + side * sw * 0.74, top + 110), (cx + side * sw * 1.02, top + 70), (cx + side * sw * 1.09, top + 220),
                                 (cx + side * sw * 1.12, 1100), (cx + side * sw * 0.8, 1100)], True, 6))
            p.shade(arm, arm_col, dark(arm_col, 1.0), shadow=0.35, shadow_shift=(-side * 16, -4), soft=6, rim=0.25 if side > 0 else 0,
                    line_w=2.2)
            p.stroke([(cx + side * sw * 0.78, top + 150), (cx + side * sw * 0.8, 1100)], 3, dark(arm_col, 1.0), 0.5, taper=(0.5, 0))
        if self.id == "suzene":  # Rolled sleeve cuffs are below the frame; show the apron strap tie instead.
            pass
        h.chin_shadow(p.union(neck, body))
        h.draw_ears()
        h.draw_face()
        hair_layer_start = p.copy()
        _ = hair_layer_start
        if self.c.get("glasses") == "round_chain":  # Eleanor's chain.
            p.stroke(spline([(266, 400), (250, 560), (300, 700), (360, 760)], False, 8), 2.4, (200, 170, 110), 0.9, taper=(0, 0))
            p.stroke(spline([(534, 400), (550, 560), (500, 700), (440, 760)], False, 8), 2.4, (200, 170, 110), 0.9, taper=(0, 0))
        if self.c.get("pencil"):  # Mika's pencil behind the ear.
            pass
        return p, h

    def portrait(self, expression, variant=""):
        """Returns the finished portrait image (variant: "", "blink", "talk")."""
        e = EXPR[expression]
        p, h = self._portrait_cache()
        p = p.copy()
        h = self._rebind(h, p)
        h.draw_features(e, blink=variant == "blink", talk=variant == "talk")
        Hair(h).front()
        h.draw_brows(e)
        if self.c.get("glasses") and h.bang_mask is not None:
            pass
        return p.finish(abs(hash(self.id)) % 1000)

    _cache = None

    def _portrait_cache(self):
        if self._cache is None:
            self._cache = self.portrait_base()
        return self._cache

    @staticmethod
    def _rebind(h, p):
        nh = Head.__new__(Head)
        nh.__dict__.update(h.__dict__)
        nh.p = p
        nh.rng = random.Random(h.id)
        return nh

    # Café sprite (600 x 900): feet (300, 860), seat (300, 560) ------------------
    def sprite(self, pose="standing", expression="neutral", blink=False, leg=196):
        e = EXPR[expression]
        p = Painter(600, 900, 3)
        male = self.c["sex"] == "m"
        s = 0.3
        seated = pose != "standing"
        drop = 44 if seated else 0  # puts the hips on the seat point (300, 560)
        cx = 300
        ey = 226 + drop
        h = Head(p, self.id, self.look, self.c, cx, ey, s, feature_boost=1.3)
        o = Outfit(p, self.id, self.look, self.c, s)
        top = ey + 76  # shoulders
        sw = 72 if male else 64
        waist_y = top + 142
        hip_y = top + 214
        bottom_col = hexrgb(self.look.get("bottom_color", "#3a3a44"))
        shoes = hexrgb(self.look.get("shoes", "#3a2a20"))
        skin = h.skin

        if not seated:
            p.fill(p.blur(p.ellipse((300, 862), (88, 14)), 4), (0, 0, 0), 0.25)
        hair = Hair(h)
        hair.back()

        # Legs / skirt -----------------------------------------------------------
        skirt = self.look.get("bottom", "pants") == "skirt"
        legs_col = (60, 52, 58) if self.c.get("tights") else light(skin, 0.0)
        if not seated:
            hem = 300 + (860 - 300) * self.c.get("sprite_skirt", 0.6) if skirt else hip_y
            for side in (-1, 1):
                x = cx + side * (20 if not male else 24)
                if skirt:
                    m = p.poly(spline([(x - 16, hem - 20), (x + 16, hem - 20), (x + 15, hem + 50), (x + 10, 842), (x - 10, 842),
                                       (x - 15, hem + 50)], True, 5))
                    p.shade(m, legs_col, dark(legs_col, 0.8), shadow=0.35, shadow_shift=(-6, 0), soft=2, line_w=1.2)
                else:
                    m = p.poly([(x - 26, hip_y - 10), (x + 26, hip_y - 10), (x + 18, 844), (x - 18, 844)])
                    p.shade(m, bottom_col, dark(bottom_col, 1.0), shadow=0.4, shadow_shift=(-10, 0), soft=3, line_w=1.4, rim=0.2)
                shoe = p.union(p.ellipse((x + side * 4, 850), (22, 11)), p.poly([(x - 14, 836), (x + 14, 836), (x + 20, 850), (x - 20, 850)]))
                p.shade(shoe, shoes, dark(shoes, 1.0), shadow=0.3, shadow_shift=(-3, -2), soft=1, line_w=1.2)
            if skirt:
                hem_pts = [(cx + 84 - k * 168 / 12, hem + 6 * math.sin(k / 12 * math.pi)) for k in range(13)]
                m = p.poly([(cx - 54, waist_y), (cx + 54, waist_y), (cx + 70, (waist_y + hem) / 2)] + hem_pts + [(cx - 70, (waist_y + hem) / 2)])
                p.shade(m, bottom_col, dark(bottom_col, 1.0), shadow=0.4, shadow_shift=(-14, -4), soft=4, line_w=1.4, rim=0.2)
                for k in (-2, -1, 0, 1, 2):
                    p.stroke([(cx + k * 14, waist_y + 20), (cx + k * 26, hem - 4)], 1.6, dark(bottom_col, 1.0), 0.35)
        else:
            knee_y = hip_y + 36
            foot_y = knee_y + leg - 30
            # Thighs come toward us: a short wide band, then the shins hang down.
            spread = 70 if skirt else 62
            lap = p.union(p.poly([(cx - 60, hip_y - 26), (cx + 60, hip_y - 26), (cx + spread, knee_y + 4), (cx - spread, knee_y + 4)]),
                          p.ellipse((cx - 30, knee_y + 4), (spread - 30, 16)), p.ellipse((cx + 30, knee_y + 4), (spread - 30, 16)))
            for side in (-1, 1):
                x = cx + side * 30
                col = legs_col if skirt else bottom_col
                m = p.poly([(x - 20, knee_y), (x + 20, knee_y), (x + 15, foot_y), (x - 15, foot_y)])
                p.shade(m, col, dark(col, 1.0), shadow=0.35, shadow_shift=(-6, 0), soft=2, line_w=1.3)
                shoe = p.union(p.ellipse((x + side * 3, foot_y + 6), (21, 11)), p.poly([(x - 14, foot_y - 6), (x + 14, foot_y - 6),
                                                                                          (x + 19, foot_y + 6), (x - 19, foot_y + 6)]))
                p.shade(shoe, shoes, dark(shoes, 1.0), shadow=0.3, shadow_shift=(-3, -2), soft=1, line_w=1.2)
            p.shade(lap, bottom_col, dark(bottom_col, 1.0), shadow=0.35, shadow_shift=(-12, -8), soft=4, line_w=1.4, rim=0.2)
            p.stroke([(cx, hip_y - 10), (cx, knee_y + 4)], 1.6, dark(bottom_col, 1.0), 0.4)

        neck = h.draw_neck(top + 14 / s * 0.3 if False else (top - ey) / s + 12)
        draw_clothes(o, cx, top, sw, waist_y, sw * 0.8, hip_y + (0 if not seated else 6), sw * 0.86, 13 if male else 12)
        # Arms (over the torso sides) ----------------------------------------------------
        arm_col = o.main
        if self.c["outfit"] == "blazer":
            arm_col = hexrgb(self.look.get("bottom_color", "#3d4b66"))
        if self.c["outfit"] == "scrubs":
            arm_col = o.accent
        hands = []
        for side in (-1, 1):
            sx = cx + side * (sw - 6)
            if seated:
                elbow = (cx + side * (sw + 8), top + 120)
                hnd = (cx + side * 24, hip_y + 8)
            else:
                elbow = (cx + side * (sw + 14), top + 116)
                hnd = (cx + side * (sw + 12), hip_y - 6)
            sleeve_end = elbow if (self.id == "suzene") else ((elbow[0] + hnd[0]) / 2 + (hnd[0] - elbow[0]) * 0.36,
                                                                 (elbow[1] + hnd[1]) / 2 + (hnd[1] - elbow[1]) * 0.36)
            p.stroke([(sx, top + 14), elbow, hnd], 22, skin, 1.0, taper=(0, 0))  # forearm skin underneath
            p.outline(p.stroke_mask([(sx, top + 14), elbow, hnd], 22, (0, 0)), dark(skin, 0.8), 0.6, 0.6)
            sleeve = p.stroke_mask([(sx, top + 8), elbow, sleeve_end], 30, (0, 0))
            p.shade(sleeve, arm_col, dark(arm_col, 1.0), shadow=0.4, shadow_shift=(-side * 8, -2), soft=2, line_w=1.3, rim=0.2)
            hands.append((hnd, side))

        h.chin_shadow(neck)
        for hnd, side in hands:
            hand(p, hnd, skin, 0.62, side)
        if self.c.get("watch"):  # Dad's watch, a little big, on her left wrist (viewer's right).
            wh, _ = hands[1]
            p.stroke([(wh[0] - 4, wh[1] - 20), (wh[0] + 7, wh[1] - 18)], 6, (110, 70, 44), 1.0, taper=(0, 0))
            p.fill(p.ellipse((wh[0] + 1, wh[1] - 19), (4, 4)), (220, 196, 140))
        h.draw_ears()
        h.draw_face()
        h.draw_features(e, blink=blink)
        Hair(h).front()
        h.draw_brows(e)
        return p.finish(abs(hash(self.id + pose)) % 1000)

    def sprite_head_top(self, seated):
        return int(226 + (44 if seated else 0) - 226 * 0.3)


# ----------------------------------------------------------------------------
# Side view (profile, facing RIGHT) for guests sitting at two-person tables.
# The game mirrors the sprite for guests who face left.
# ----------------------------------------------------------------------------

class SideHead(Head):
    """Profile head. x > 0 is the direction the face looks (right)."""

    def face_points(self):
        m = 1.04 if self.male else 1.0
        rel = [(-24, -208), (54, -190), (96, -136), (110, -70), (114, -34), (108, -4), (114, 22), (130 * m, 46),
               (114, 62), (112, 78), (117, 88), (103, 98), (110, 108), (98, 140 * m), (60, 160 * m), (8, 160),
               (-44, 112), (-92, 60), (-132, 0), (-142, -80), (-112, -160), (-66, -198)]
        return spline(self.pts(rel), True, 8)

    def draw_ears(self):
        p = self.p
        m = p.ellipse(self.P(-22, 20), (self.W(19) / self.fb, self.W(32) / self.fb))
        p.shade(m, self.skin, dark(self.skin, 0.6), shadow=0.4, shadow_shift=(4 * self.s, -4 * self.s), soft=2 * self.s,
                line_w=1.4 * self.s * self.fb)
        p.stroke(self.pts(bezier((-28, 4), (-12, 18), (-26, 38), 8)), self.W(3), dark(self.skin, 0.7), 0.5)

    def draw_face(self):
        p = self.p
        mask = p.poly(self.face_points())
        self.face_mask = mask
        p.gradient_fill(mask, light(self.skin, 0.12), mix(self.skin, (236, 170, 150), 0.18),
                        self.ey - 200 * self.s, self.ey + 170 * self.s)
        # Shadow toward the back of the head and under the jaw.
        band = p.minus(mask, p.shift(mask, 24 * self.s, -10 * self.s))
        p.fill(p.inter(p.blur(band, 8 * self.s), mask), dark(self.skin, 0.75), 0.3)
        p.fill(p.blur(p.ellipse(self.P(70, -40), (50 * self.s, 70 * self.s)), 16 * self.s), (255, 246, 232), 0.22, clip=mask)
        if self.c.get("stubble"):
            jaw = p.inter(p.blur(p.poly(self.pts([(0, 100), (90, 110), (110, 150), (40, 170), (-30, 130)])), 8 * self.s), mask)
            p.fill(jaw, (110, 110, 125), 0.22 * self.c["stubble"] / 0.35)
        if self.c.get("age"):
            p.stroke(self.pts(bezier((70, 70), (80, 96), (74, 116), 8)), self.W(2.4), dark(self.skin, 0.7), 0.35 * self.c["age"])
        p.outline(mask, dark(self.skin, 0.9), 1.6 * self.fb * max(self.s, 0.3) * 2.2, 0.85)

    def draw_neck(self, bottom):
        p = self.p
        m = p.poly(self.pts([(-56, 70), (40, 110), (46, bottom), (-62, bottom)]))
        p.shade(m, dark(self.skin, 0.12), dark(self.skin, 0.9), shadow=0.35, shadow_shift=(10 * self.s, 0), soft=4 * self.s,
                line_w=1.8 * max(self.s, 0.5))
        return m

    def chin_shadow(self, under_mask):
        p = self.p
        face = self.face_mask if self.face_mask is not None else p.poly(self.face_points())
        cast = p.minus(p.inter(p.shift(face, -6 * self.s, 22 * self.s), under_mask), face)
        p.fill(p.blur(cast, 5 * self.s), dark(self.skin, 1.0), 0.5)

    def draw_eye_side(self, e, blink):
        p = self.p
        line_col = mix(LINE, (40, 26, 24), 0.6)
        lash_w = (5.0 if not self.male else 3.8) * (0.75 + 0.35 * self.c["lash"])
        mode = e["eyes"]
        ex, ey = 82, 6
        h = 30 * self.c["eye_h"]
        if blink or mode == "arc":
            up = mode == "arc"
            pts = [self.P(ex - 20 + k * 2.2, ey + 4 + (-1 if up else 1) * 7 * math.sin(k / 16 * math.pi)) for k in range(17)]
            p.stroke(pts, self.W(lash_w), line_col, 0.95, taper=(0.1, 0.3))
            return
        open_amount = e["open"]
        top = [(ex - 18 + k * 2.0, ey - h * 0.5 * open_amount * math.sin(min(1.0, k / 14) * math.pi * 0.62) - (k / 16) * 2)
               for k in range(17)]
        if mode == "smile":
            bottom_y = ey + h * 0.18
        else:
            bottom_y = ey + h * 0.36
        bottom = [(ex + 14 - k * 2.0, bottom_y - (k / 16) * h * 0.1) for k in range(17)]
        sclera = p.poly(self.pts(top + bottom))
        p.fill(sclera, (250, 244, 238))
        lx, ly = e["look"]
        ic = (ex + 6 + max(-4, min(2, lx * 0.3)), ey + ly * 0.4)
        iris = p.inter(p.ellipse(self.P(*ic), (self.W(8) / self.fb * 1.1, self.W(15) / self.fb * 1.1)), sclera)
        p.gradient_fill(iris, mix(dark(self.eye, 0.85), (20, 14, 12), 0.5), light(self.eye, 0.15),
                        self.ey + (ic[1] - 15) * self.s, self.ey + (ic[1] + 15) * self.s)
        p.fill(p.inter(p.ellipse(self.P(ic[0] + 2, ic[1] - 5), (self.W(3.2), self.W(3.6))), sclera), (255, 255, 255), 0.95)
        p.fill(p.inter(p.blur(p.shift(p.stroke_mask(self.pts(top), self.W(8), (0, 0)), 0, 3 * self.s), 2 * self.s), sclera),
               (120, 90, 90), 0.4)
        top_line = self.pts(top)
        p.stroke(top_line, self.W(lash_w), line_col, 0.95, profile=lambda t: 0.9 - 0.5 * t)
        if not self.male:  # Lashes flick back toward the ear.
            start = top_line[0]
            p.stroke([top_line[2], start, (start[0] - self.W(8), start[1] - self.W(4))], self.W(2.6), line_col, 0.9, taper=(0, 0.7))
        p.stroke(self.pts(bottom[8:]), self.W(2.0), line_col, 0.5, taper=(0.3, 0.3))

    def draw_features(self, e, blink=False, talk=False):
        p = self.p
        self.draw_eye_side(e, blink)
        raise_, tilt, arch = e["brow"]
        width = 7.0 if self.male else 5.0
        col = dark(self.hair, 0.25) if sum(self.hair) < 450 else mix(self.hair, (120, 110, 105), 0.45)
        by = -44 - raise_
        pts = [self.P(56 + k * 4.2, by - arch * 6 * math.sin(k / 12 * math.pi) - tilt * 4 * (1 - k / 12)) for k in range(13)]
        p.stroke(pts, self.W(width), col, 0.9, profile=lambda t: (0.6 + 0.4 * min(1, t * 4)) * (1.0 - 0.6 * t))
        shape, amount = e["mouth"]
        line_col = (120, 62, 54)
        my = 98 if not self.male else 102
        if self.c.get("moustache"):
            m = p.poly(spline(self.pts([(84, 76), (110, 78), (114, 90), (90, 92)]), True, 6))
            p.shade(m, light(self.hair, 0.05), dark(self.hair, 0.5), shadow=0.2, shadow_shift=(2 * self.s, -2 * self.s),
                    soft=self.s, line_w=1.2 * self.s)
        if shape == "open" or talk:
            m = p.poly(self.pts([(92, my - 4), (110, my - 6), (104, my + 8)]))
            p.fill(m, (132, 56, 54))
            p.outline(m, line_col, self.W(1.6))
        else:
            curve = amount * 6
            p.stroke(self.pts([(92, my + 1 - curve * 0.6), (100, my + 2), (108, my + 1)]), self.W(3.0), line_col, 0.85, taper=(0.5, 0.2))
        blush = e.get("blush", 0.3)
        p.fill(p.blur(p.ellipse(self.P(58, 56), (self.W(26), self.W(11))), 7 * self.s), (236, 130, 118), 0.24 * blush + 0.04,
               clip=self.face_mask)
        kind = self.c.get("glasses")
        if kind:
            frame = (70, 52, 44) if kind == "rect" else (176, 146, 96)
            lens = [self.P(x, y) for x, y in ([(74, -18), (112, -16), (112, 24), (76, 26)] if kind == "rect"
                                               else ellipse_pts((95, 4), (17, 22), 24))]
            p.fill(p.poly(lens), (230, 240, 250), 0.1)
            p.stroke(lens + [lens[0]], self.W(3.0), frame, 0.95, taper=(0, 0))
            p.stroke([self.P(76, -6), self.P(-16, 4)], self.W(3.0), frame, 0.9, taper=(0, 0))


class SideHair:
    def __init__(self, head):
        self.h = head
        self.p = head.p
        self.col = head.hair
        self.style = head.c["hair"]
        self.rng = random.Random(head.id + "side")

    def paint(self, mask, strands=()):
        Hair.paint_mass(self, mask, list(strands), ring=False, rim=0.25)
        h, p = self.h, self.p
        ring_m = p.stroke_mask(h.pts(bezier((-110, -150), (-20, -215), (70, -170), 20)), h.W(16), (0.3, 0.3))
        p.fill(p.inter(p.blur(ring_m, 3 * h.s), mask), light(self.col, 0.35), 0.35)

    def back(self):
        h, p, st = self.h, self.p, self.style
        if st == "long_wavy":
            m = p.poly(spline(h.pts([(-60, -150), (-150, -60), (-170, 100), (-176, 300), (-150, 420), (-90, 430),
                                     (-60, 300), (-40, 100), (-20, -40)]), True, 8))
            self.paint(m, [(bezier((-130, 0), (-160, 200), (-130, 400), 14), 3, 0.5)])
        elif st in ("bob", "bob_straight"):
            m = p.poly(spline(h.pts([(-60, -150), (-150, -60), (-160, 80), (-140, 150), (-60, 140), (-40, 0)]), True, 8))
            self.paint(m)
        elif st == "ponytail_low":
            m = lock(h, (-120, 50), (-150, 380), 80, bend=-30, root_w=60)
            self.paint(m, [(bezier((-120, 70), (-150, 220), (-148, 360), 12), 2.6, 0.5)])
        elif st == "ponytail_high":
            m = lock(h, (-110, -170), (-220, 160), 110, bend=-90, root_w=80)
            self.paint(m, [(bezier((-120, -150), (-230, -20), (-210, 140), 14), 3, 0.5)])
        elif st in ("bun_side", "bun_low"):
            m = p.ellipse(h.P(-150, 10 if st == "bun_side" else 60), (h.W(54) / h.fb, h.W(52) / h.fb))
            self.paint(m, [(bezier((-190, 0), (-150, -30), (-110, 10), 10), 2.6, 0.55)])

    def front(self):
        h, p, st = self.h, self.p, self.style
        r = self.rng
        cap_rel = [(100, -110), (96, -160), (50, -214), (-20, -232), (-100, -200), (-150, -120), (-156, -20), (-130, 50),
                   (-80, 70), (-60, 0), (-20, -60), (10, -100), (60, -96)]
        if st in ("short_neat", "short_combed", "messy"):
            cap_rel = [(100, -110), (96, -160), (50, -212), (-20, -230), (-100, -198), (-148, -120), (-150, -30), (-128, 30),
                       (-70, 20), (-40, -30), (0, -80), (40, -90), (70, -96)]
        parts = [p.poly(spline(h.pts(cap_rel), True, 8))]
        fringe = h.c.get("fringe", "soft")
        if fringe in ("soft", "soft_full", "side", "loose", "messy"):
            for k in range(4):
                root = (40 - k * 30, -200 + k * 6)
                tip = (108 + r.uniform(-8, 6) - k * 10, -60 + r.uniform(-14, 14) - k * 6)
                parts.append(lock(h, root, tip, 56, bend=20 + r.uniform(-10, 10)))
        elif fringe == "blunt":
            parts.append(p.poly(h.pts([(0, -200), (104, -130), (112, -40), (40, -40), (-10, -120)])))
        elif fringe == "part":
            parts.append(lock(h, (-30, -214), (108, -100), 80, bend=30))
        elif fringe in ("none", "swept_back"):
            parts.append(lock(h, (-60, -214), (100, -120), 70, bend=40))
        # Locks in front of the ear.
        if st in ("long_wavy", "bob", "bob_straight", "ponytail_high", "ponytail_low", "bun_low"):
            parts.append(lock(h, (0, -120), (24 if st != "long_wavy" else 6, 150 if st in ("bob", "bob_straight") else 110),
                              42, bend=14))
        elif st in ("short_neat", "short_combed", "messy"):
            parts.append(lock(h, (10, -110), (14, 0), 26, bend=6))
        mask = Painter.union(*parts)
        cast = p.minus(p.inter(p.shift(mask, 4 * h.s, 12 * h.s), h.face_mask), mask)
        p.fill(p.blur(cast, 5 * h.s), dark(h.skin, 0.95), 0.45)
        strands = [(bezier((x, -210), (x + 50, -160), (x + 90, -90), 12), 2.4, 0.4) for x in (-90, -50, -10)]
        self.paint(mask, strands)
        if h.c.get("grey_temples"):
            p.fill(p.blur(p.ellipse(h.P(-10, -40), (h.W(14), h.W(30))), 5 * h.s), (150, 146, 142), 0.35, clip=mask)
        if h.c.get("clip"):
            m = p.poly(h.pts([(20, -170), (60, -160), (58, -148), (18, -158)]))
            p.shade(m, (214, 176, 92), (120, 86, 40), shadow=0.3, shadow_shift=(-2 * h.s, -2 * h.s), soft=h.s, line_w=1.4 * h.s)


def side_sprite(ch, expression="neutral", blink=False, leg=196):
    """Seated in profile at a small table, facing right. Hips on (300, 560)."""
    e = EXPR[expression]
    p = Painter(600, 900, 3)
    male = ch.c["sex"] == "m"
    s = 0.3
    hip = (300, 560)
    sx = 306                    # shoulder x
    top = 346                   # shoulder y
    ey = 270
    h = SideHead(p, ch.id, ch.look, ch.c, 312, ey, s, feature_boost=1.3)
    o = Outfit(p, ch.id, ch.look, ch.c, s)
    skin = h.skin
    main = o.main
    arm_col = main
    if ch.c["outfit"] == "blazer":
        arm_col = hexrgb(ch.look.get("bottom_color", "#3d4b66"))
    if ch.c["outfit"] == "scrubs":
        arm_col = o.accent
    bottom_col = hexrgb(ch.look.get("bottom_color", "#3a3a44"))
    shoes = hexrgb(ch.look.get("shoes", "#3a2a20"))
    skirt = ch.look.get("bottom", "pants") == "skirt"
    legs_col = (60, 52, 58) if ch.c.get("tights") else skin
    chest = 34 if male else 30

    SideHair(h).back()
    knee = (hip[0] + 96, hip[1] - 2)
    ankle = (knee[0] - 4, knee[1] + leg - 22)

    def leg_shape(offset, shade_k):
        dx, dy = offset
        col = (legs_col if skirt else bottom_col)
        col = dark(col, shade_k) if shade_k else col
        shin = p.stroke_mask([(knee[0] + dx, knee[1] + dy), (knee[0] + dx - 3, (knee[1] + ankle[1]) / 2 + dy), (ankle[0] + dx, ankle[1] + dy)],
                             30 if not skirt else 24, (0, 0), profile=lambda t: 1.0 - 0.25 * t)
        p.shade(shin, col, dark(col, 1.0), shadow=0.3, shadow_shift=(6, 0), soft=2, line_w=1.3)
        shoe = p.union(p.ellipse((ankle[0] + dx + 16, ankle[1] + dy + 10), (30, 11)),
                       p.poly([(ankle[0] + dx - 14, ankle[1] + dy - 6), (ankle[0] + dx + 14, ankle[1] + dy - 6),
                               (ankle[0] + dx + 20, ankle[1] + dy + 12), (ankle[0] + dx - 14, ankle[1] + dy + 14)]))
        p.shade(shoe, dark(shoes, shade_k) if shade_k else shoes, dark(shoes, 1.0), shadow=0.3, shadow_shift=(3, -2), soft=1,
                line_w=1.2)
        thigh_col = bottom_col if not skirt else bottom_col
        thigh = p.union(p.stroke_mask([(hip[0] - 10 + dx, hip[1] - 6 + dy), (knee[0] + dx, knee[1] + dy)], 50, (0, 0)),
                        p.ellipse((knee[0] + dx, knee[1] + dy + 1), (22, 25)), p.ellipse((hip[0] - 12 + dx, hip[1] - 4 + dy), (30, 27)))
        p.shade(thigh, dark(thigh_col, shade_k) if shade_k else thigh_col, dark(thigh_col, 1.0), shadow=0.35,
                shadow_shift=(0, -8), soft=3, line_w=1.4, rim=0.15)

    # Far leg and far arm first (a little darker), then the near ones.
    leg_shape((10, -6), 0.25)
    far_hand = (sx + 96, 446)
    p.stroke([(sx + 4, top + 22), (sx + 18, 462), far_hand], 26, dark(arm_col, 0.3), 1.0, taper=(0, 0))
    hand(p, (far_hand[0] + 8, far_hand[1]), dark(skin, 0.2), 0.62, -1)

    neck = h.draw_neck((top + 10 - ey) / s)
    # Torso in profile.
    body = [(hip[0] - 34, hip[1] + 8), (hip[0] - 36, 470), (sx - 34, 400), (sx - 30, top + 6), (sx - 12, top - 14),
            (sx + 16, top - 10), (sx + chest, top + 26), (sx + chest + 4, top + 74), (sx + chest - 4, 470),
            (hip[0] + 30, hip[1] - 20), (hip[0] + 24, hip[1] + 8)]
    o.part(body, main, shadow=0.4)
    kind = ch.c["outfit"]
    if kind in ("sweater", "cardigan_scarf", "work_jacket"):  # scarf / bandana / collar in the accent colour
        o.part([(sx - 24, top - 16), (sx + 22, top - 14), (sx + 30, top + 14), (sx - 20, top + 16)], o.accent, shadow=0.3)
        if kind == "cardigan_scarf":
            o.part([(sx + 14, top + 8), (sx + 34, top + 10), (sx + 36, top + 110), (sx + 18, top + 106)], dark(o.accent, 0.1),
                   shadow=0.3, smooth=False)
    elif kind in ("suit", "tweed", "blazer", "cardigan_brooch", "scrubs", "hoodie"):
        shirt = o.accent if kind in ("suit", "cardigan_brooch", "scrubs") else (236, 232, 222)
        if kind == "blazer":
            shirt = main
        if kind == "hoodie":
            o.part([(sx - 40, top - 10), (sx - 4, top - 18), (sx + 2, top + 30), (sx - 34, top + 40)], dark(main, 0.15), shadow=0.3)
        else:
            o.part([(sx + 6, top - 12), (sx + chest - 2, top + 20), (sx + chest + 2, top + 70), (sx + 18, top + 40)], shirt,
                   shadow=0.25, smooth=False)
        if kind in ("suit", "tweed", "blazer"):
            p.stroke([(sx + 14, top - 6), (sx + chest - 2, top + 120)], 2.0, dark(main, 1.0), 0.6)
    if skirt:  # Skirt over the thighs.
        sk = p.poly(spline([(hip[0] - 36, hip[1] - 34), (hip[0] + 30, hip[1] - 34), (knee[0] + 14, knee[1] - 24),
                            (knee[0] + 18, knee[1] + 26), (hip[0] - 30, hip[1] + 20)], True, 6))
        p.shade(sk, bottom_col, dark(bottom_col, 1.0), shadow=0.35, shadow_shift=(0, -8), soft=3, line_w=1.4, rim=0.15)
    leg_shape((0, 0), 0)

    h.chin_shadow(p.union(neck, p.poly(body)))
    # Near arm: shoulder -> elbow -> hand resting on the table.
    near_hand = (sx + 86, 452)
    sleeve_to = near_hand if ch.id != "suzene" else (sx + 40, 470)
    p.stroke([(sx - 4, top + 18), (sx + 6, 466), near_hand], 24, skin, 1.0, taper=(0, 0))
    sleeve = p.stroke_mask([(sx - 4, top + 14), (sx + 6, 466), ((sx + 6 + near_hand[0]) / 2 + 12, (466 + near_hand[1]) / 2)], 32, (0, 0))
    _ = sleeve_to
    p.shade(sleeve, arm_col, dark(arm_col, 1.0), shadow=0.4, shadow_shift=(8, -2), soft=2, line_w=1.3, rim=0.2)
    hand(p, (near_hand[0] + 6, near_hand[1] + 2), skin, 0.62, -1)
    h.draw_ears()
    h.draw_face()
    h.draw_features(e, blink=blink)
    SideHair(h).front()
    return p.finish(abs(hash(ch.id + "side")) % 1000)


WALK_FRAMES = 8


def side_walk_sprite(ch, frame):
    """One frame of a walk cycle in profile, facing right. Feet on (300, 860)."""
    e = EXPR["neutral"]
    p = Painter(600, 900, 3)
    male = ch.c["sex"] == "m"
    s = 0.3
    t = frame / WALK_FRAMES * 2 * math.pi
    bob = -5 * abs(math.cos(t))           # up a little while passing, down on contact
    hip = (296, 516 + bob)
    sx, top, ey = 304, 302 + bob, 226 + bob
    h = SideHead(p, ch.id, ch.look, ch.c, 310, ey, s, feature_boost=1.3)
    o = Outfit(p, ch.id, ch.look, ch.c, s)
    skin = h.skin
    main = o.main
    arm_col = main
    if ch.c["outfit"] == "blazer":
        arm_col = hexrgb(ch.look.get("bottom_color", "#3d4b66"))
    if ch.c["outfit"] == "scrubs":
        arm_col = o.accent
    bottom_col = hexrgb(ch.look.get("bottom_color", "#3a3a44"))
    shoes = hexrgb(ch.look.get("shoes", "#3a2a20"))
    skirt = ch.look.get("bottom", "pants") == "skirt"
    legs_col = (60, 52, 58) if ch.c.get("tights") else skin
    chest = 34 if male else 30
    thigh_len, shin_len = 168, 172

    p.fill(p.blur(p.ellipse((300, 862), (70, 11)), 4), (0, 0, 0), 0.22)
    SideHair(h).back()

    def leg(phase, shade_k):
        swing = 0.42 * math.sin(phase)                    # + = forward
        bend = 0.5 * max(0.0, math.cos(phase)) * (1 if math.sin(phase) > -0.3 else 0.4)
        knee = (hip[0] + math.sin(swing) * thigh_len, hip[1] + math.cos(swing) * thigh_len)
        shin_angle = swing - bend
        ankle = (knee[0] + math.sin(shin_angle) * shin_len, knee[1] + math.cos(shin_angle) * shin_len)
        col = legs_col if skirt else bottom_col
        col = dark(col, shade_k) if shade_k else col
        sh = p.stroke_mask([knee, ankle], 26 if not skirt else 22, (0, 0), profile=lambda u: 1.0 - 0.25 * u)
        p.shade(sh, col, dark(col, 1.0), shadow=0.3, shadow_shift=(6, 0), soft=2, line_w=1.3)
        toe = (ankle[0] + 34 * math.cos(shin_angle - swing * 0.3), ankle[1] + 10 - 20 * math.sin(max(0.0, bend - 0.3)))
        shoe = p.union(p.ellipse(((ankle[0] + toe[0]) / 2 + 4, (ankle[1] + toe[1]) / 2 + 6), (26, 10)),
                       p.ellipse((ankle[0], ankle[1] + 2), (13, 11)))
        p.shade(shoe, dark(shoes, shade_k) if shade_k else shoes, dark(shoes, 1.0), shadow=0.3, shadow_shift=(3, -2), soft=1, line_w=1.2)
        if not skirt or ch.c.get("sprite_skirt", 0.6) < 0.6:
            th_col = bottom_col if not skirt else legs_col
            th = p.union(p.stroke_mask([hip, knee], 40 if not skirt else 30, (0, 0), profile=lambda u: 1.0 - 0.25 * u),
                         p.ellipse(knee, (16, 18) if not skirt else (11, 12)))
            p.shade(th, dark(th_col, shade_k) if shade_k else th_col, dark(th_col, 1.0), shadow=0.35, shadow_shift=(8, 0), soft=3,
                    line_w=1.4, rim=0.15)

    def arm(phase, shade_k):
        swing = -0.38 * math.sin(phase)
        elbow = (sx + math.sin(swing) * 112, top + 14 + math.cos(swing) * 112)
        fore = swing + 0.25 + 0.2 * max(0.0, math.sin(-phase))
        hand_at = (elbow[0] + math.sin(fore) * 100, elbow[1] + math.cos(fore) * 100)
        col = dark(arm_col, shade_k) if shade_k else arm_col
        sk = dark(skin, shade_k) if shade_k else skin
        p.stroke([(sx, top + 14), elbow, hand_at], 22, sk, 1.0, taper=(0, 0))
        sleeve_end = elbow if ch.id == "suzene" else ((elbow[0] * 0.3 + hand_at[0] * 0.7), (elbow[1] * 0.3 + hand_at[1] * 0.7))
        sl = p.stroke_mask([(sx, top + 8), elbow, sleeve_end], 30, (0, 0))
        p.shade(sl, col, dark(arm_col, 1.0), shadow=0.4, shadow_shift=(8, -2), soft=2, line_w=1.3, rim=0.2)
        hand(p, hand_at, sk, 0.62, -1)

    leg(t + math.pi, 0.25)
    arm(t, 0.25)  # far arm swings opposite the far leg
    neck = h.draw_neck((top + 10 - ey) / s)
    body = [(hip[0] - 34, hip[1] + 14), (hip[0] - 38, hip[1] - 60), (sx - 34, top + 90), (sx - 30, top + 6), (sx - 12, top - 14),
            (sx + 16, top - 10), (sx + chest, top + 26), (sx + chest + 4, top + 74), (sx + chest - 2, top + 150),
            (hip[0] + 30, hip[1] - 30), (hip[0] + 28, hip[1] + 14)]
    if not skirt:
        p.shade(p.poly(spline([(hip[0] - 36, hip[1] - 40), (hip[0] + 30, hip[1] - 40), (hip[0] + 26, hip[1] + 24),
                               (hip[0] - 32, hip[1] + 24)], True, 6)), bottom_col, dark(bottom_col, 1.0), shadow=0.35,
                shadow_shift=(8, 0), soft=3, line_w=1.4)
    o.part(body, main, shadow=0.4)
    kind = ch.c["outfit"]
    if kind in ("sweater", "cardigan_scarf", "work_jacket"):
        o.part([(sx - 24, top - 16), (sx + 22, top - 14), (sx + 30, top + 14), (sx - 20, top + 16)], o.accent, shadow=0.3)
    elif kind in ("suit", "tweed", "blazer", "cardigan_brooch", "scrubs"):
        shirt = o.accent if kind in ("suit", "cardigan_brooch", "scrubs") else (236, 232, 222)
        if kind == "blazer":
            shirt = main
        o.part([(sx + 6, top - 12), (sx + chest - 2, top + 20), (sx + chest + 2, top + 70), (sx + 18, top + 40)], shirt,
               shadow=0.25, smooth=False)
    elif kind == "hoodie":
        o.part([(sx - 40, top - 10), (sx - 4, top - 18), (sx + 2, top + 30), (sx - 34, top + 40)], dark(main, 0.15), shadow=0.3)
    if skirt:
        hem_len = 860 * ch.c.get("sprite_skirt", 0.6) - 300 * ch.c.get("sprite_skirt", 0.6) + 300 - hip[1]
        sway = 10 * math.sin(t)
        sk = p.poly(spline([(hip[0] - 36, hip[1] - 50), (hip[0] + 30, hip[1] - 50), (hip[0] + 50 + sway, hip[1] + hem_len),
                            (hip[0] - 4 + sway, hip[1] + hem_len + 8), (hip[0] - 54 + sway, hip[1] + hem_len)], True, 6))
        p.shade(sk, bottom_col, dark(bottom_col, 1.0), shadow=0.35, shadow_shift=(10, 0), soft=3, line_w=1.4, rim=0.15)
    leg(t, 0)
    h.chin_shadow(p.union(neck, p.poly(body)))
    arm(t + math.pi, 0)
    h.draw_ears()
    h.draw_face()
    h.draw_features(e)
    SideHair(h).front()
    return p.finish(abs(hash(ch.id + "walk")) % 1000)


# ----------------------------------------------------------------------------
# Writing files
# ----------------------------------------------------------------------------

def load_cast():
    with open(os.path.join(ROOT, "data", "customers", "customers.json"), encoding="utf-8") as f:
        data = json.load(f)
    customers = data["customers"] if isinstance(data, dict) else data
    looks = {c["id"]: c.get("look", {}) for c in customers}
    with open(os.path.join(ROOT, "data", "characters", "suzene.json"), encoding="utf-8") as f:
        looks["suzene"] = json.load(f).get("look", {})
    return looks


class Writer:
    def __init__(self, cid):
        self.dir = os.path.join(CHAR_DIR, cid)
        os.makedirs(self.dir, exist_ok=True)
        self.manifest_path = os.path.join(self.dir, MANIFEST)
        self.generated = []
        if os.path.exists(self.manifest_path):
            with open(self.manifest_path, encoding="utf-8") as f:
                self.generated = json.load(f).get("files", [])
        self.written = 0
        self.kept = 0

    def save(self, img, name):
        file_name = name + ".png"
        path = os.path.join(self.dir, file_name)
        if os.path.exists(path) and file_name not in self.generated:
            self.kept += 1  # Real art: never overwrite it.
            return
        img.save(path)
        # Painted art is soft, so lossy WebP inside the game is ~4.5x smaller and looks the same.
        # (Only written if Godot hasn't imported the file yet; import_art.py deletes it again
        # when real art replaces the file, so real art gets the project's default settings.)
        if not os.path.exists(path + ".import"):
            with open(path + ".import", "w", encoding="utf-8") as f:
                f.write(IMPORT_TEMPLATE % os.path.relpath(path, ROOT).replace(os.sep, "/"))
        if file_name not in self.generated:
            self.generated.append(file_name)
        self.written += 1

    def close(self):
        with open(self.manifest_path, "w", encoding="utf-8") as f:
            json.dump({"_comment": "TEMPORARY art painted by tools/paint_characters.py. tools/import_art.py replaces "
                                   "these files without --force. Delete this file and the PNGs it lists to go back "
                                   "to the plain silhouettes.", "files": sorted(self.generated)}, f, indent="\t")


def update_character_json(cid, values):
    path = os.path.join(CHAR_DIR, cid, "character.json")
    data = {}
    if os.path.exists(path):
        with open(path, encoding="utf-8") as f:
            data = json.load(f)
    changed = False
    for k, v in values.items():
        if k not in data:
            data[k] = v
            changed = True
    if changed:
        with open(path, "w", encoding="utf-8") as f:
            json.dump(data, f, indent="\t", ensure_ascii=False)


def paint(cid, look, sheet_tiles, side_only=False):
    cast = CAST[cid]
    ch = Character(cid, look, cast)
    w = Writer(cid)
    if cid != "suzene":  # Side view, for the two-person tables (the game mirrors it to face left).
        w.save(side_sprite(ch, "neutral"), "seated_side")
        w.save(side_sprite(ch, "neutral", blink=True), "seated_side_blink")
        w.save(side_sprite(ch, "happy"), "seated_side_happy")
        w.save(side_sprite(ch, "happy", blink=True), "seated_side_happy_blink")
        for i in range(WALK_FRAMES):  # Walk cycle in profile (mirrored when walking left).
            w.save(side_walk_sprite(ch, i), "walk_%d" % i)
    if side_only:
        w.close()
        update_character_json(cid, {"walk_fps": 13})
        print("OK  %-8s wrote %d side-view files" % (cid, w.written))
        return
    expressions = SUZENE_EXPRESSIONS if cid == "suzene" else GUEST_EXPRESSIONS
    for ex in expressions:
        base = ch.portrait(ex)
        w.save(base, "portrait_" + ex)
        sheet_tiles.append((cid + " " + ex, base))
        if EXPR[ex]["eyes"] != "arc":
            w.save(ch.portrait(ex, "blink"), "portrait_%s_blink" % ex)
        w.save(ch.portrait(ex, "talk"), "portrait_%s_talk" % ex)
    standing_face = "gentle_smile" if cid == "suzene" else "neutral"
    w.save(ch.sprite("standing", standing_face), "standing")
    w.save(ch.sprite("standing", standing_face, blink=True), "standing_blink")
    w.save(ch.sprite("standing", "happy"), "standing_happy")
    w.save(ch.sprite("standing", "happy", blink=True), "standing_happy_blink")
    if cid != "suzene":
        w.save(ch.sprite("seated", "neutral"), "seated")
        w.save(ch.sprite("seated", "neutral", blink=True), "seated_blink")
        w.save(ch.sprite("seated", "happy"), "seated_happy")
        w.save(ch.sprite("seated", "happy", blink=True), "seated_happy_blink")
        w.save(ch.sprite("seated", "neutral", leg=126), "seated_low")
    w.close()
    update_character_json(cid, {"head_top": ch.sprite_head_top(False), "seated_head_top": ch.sprite_head_top(True),
                                **({"walk_fps": 13} if cid != "suzene" else {})})
    print("OK  %-8s wrote %d files%s" % (cid, w.written, (", kept %d real pictures" % w.kept) if w.kept else ""))


def contact_sheet(tiles, path):
    cols = 6
    tw, th = 200, 250
    rows = (len(tiles) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * tw, rows * th), (58, 44, 38))
    for i, (_, img) in enumerate(tiles):
        sheet.paste(img.resize((tw, th), Image.LANCZOS), ((i % cols) * tw, (i // cols) * th), img.resize((tw, th), Image.LANCZOS))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    sheet.save(path)
    print("OK  contact sheet: %s" % os.path.relpath(path, ROOT))


def main(argv):
    looks = load_cast()
    wanted = [a for a in argv if not a.startswith("--")] or list(CAST.keys())
    tiles = []
    for cid in wanted:
        if cid not in CAST or cid not in looks:
            print("!!  unknown character: %s" % cid)
            continue
        paint(cid, looks[cid], tiles, side_only="--side-only" in argv)
    if "--sheet" in argv:
        contact_sheet(tiles, os.path.join(ROOT, "art_inbox", "_previews", "painted_faces.png"))


if __name__ == "__main__":
    main(sys.argv[1:])
