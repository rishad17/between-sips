"""Imports finished illustrations into the game: removes a plain background,
crops, scales and places each picture on the exact canvas the game expects,
and names it so the game picks it up (no code changes needed).

Needs Python 3 with numpy and Pillow (pip install numpy pillow).

HOW TO USE
1. Put your images in the folder  art_inbox/  (next to project.godot), named

       <who>__<what>.png            (two underscores)

   Characters (<who> = suzene, mika, walter, hana, ...):
       suzene__standing.png              full body          -> standing.png
       suzene__seated.png                sitting            -> seated.png
       suzene__portrait_happy.png        one portrait       -> portrait_happy.png
       suzene__portrait_happy_blink.png  same, eyes closed  -> portrait_happy_blink.png
       suzene__sheet.png                 expression sheet   -> one portrait per expression
       suzene__sheet_4x3.png             ...cut as an exact 4 x 3 grid instead of
                                            finding the figures automatically
   Other pictures:
       cg__title_suzene.png              title screen art   -> assets/cg/title_suzene.png
       prop__hazel.png                   a prop             -> assets/props/hazel.png
                                            (family_photo, recipe_book, hazel, hazel_awake)

2. From the project folder, run:

       python tools/import_art.py              import everything in art_inbox/
       python tools/import_art.py --dry-run    only show what would happen (+ previews)
       python tools/import_art.py --force      also replace pictures that already exist
                                               (the old ones are backed up first)

3. Look at the previews in art_inbox/_previews/ (your picture over the
   placement guide), then run the game. Imported source files move to
   art_inbox/done/.

BACKGROUNDS: generate characters on a plain, flat background in one colour
that the character doesn't wear. A flat chroma-key green (#00B140) is the
safest; plain white or light grey works when the outfit isn't white or cream.
Pictures that already have a transparent background are used as they are.

EXPRESSION SHEETS are cut in reading order (left to right, top to bottom) and
named in this order unless the file name gives a grid with fewer cells:
    Suzanne: neutral, gentle_smile, happy, laughing, sad, worried, surprised,
            embarrassed, thoughtful, nostalgic, tired
    guests: neutral, happy, thoughtful, embarrassed, surprised, sad
(the same order as the prompts in CHARACTER_ART_BRIEF.md). All portraits from
one sheet get the same scale, so switching expressions in game doesn't jump.

TEMPORARY PAINTED ART: files listed in assets/characters/<id>/generated_art.json
were painted by tools/paint_characters.py. They are replaced without --force.
When a real portrait arrives, the character's other painted portraits (and
their blink/talk frames) are removed too, so styles never mix; the same goes
for the café sprites (standing/seated). Missing expressions then fall back to
portrait_neutral.

BLINK / TALK FRAMES and other variants (portrait_happy_blink, standing_happy...)
reuse the exact placement of their base picture when both source images have
the same size, so a blink never makes the face jump.
"""
import argparse
import datetime
import json
import os
import shutil
import sys

import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DEFAULT_INBOX = os.path.join(ROOT, "art_inbox")

# Must match scripts/characters/character_art.gd.
SPRITE_CANVAS = (600, 900)
PORTRAIT_CANVAS = (800, 1000)
FEET = (300, 860)          # standing: feet on this point
HEAD_TOP = 170             # standing: top of the head
SEATED_FEET_Y = 756        # seated: feet near this height
SEATED_HEAD_TOP = 210
PORTRAIT_TOP = 140         # portraits: top of the head; the bottom edge cuts the bust
PORTRAIT_MAX_W = 780

SHEET_ORDER = {
    "suzene": ["neutral", "gentle_smile", "happy", "laughing", "sad", "worried", "surprised",
               "embarrassed", "thoughtful", "nostalgic", "tired"],
    "_guest": ["neutral", "happy", "thoughtful", "embarrassed", "surprised", "sad"],
}
# Props: the largest size (w, h) they're shown at in the café.
PROP_BOX = {"family_photo": (150, 190), "recipe_book": (60, 75), "hazel": (140, 70), "hazel_awake": (140, 84)}
CG_SIZE = (1920, 1080)
IMAGE_EXTENSIONS = (".png", ".jpg", ".jpeg", ".webp")
VARIANT_SUFFIXES = ("_blink", "_talk")


# --- Background removal ----------------------------------------------------------

def remove_background(img, notes, inner=22.0, outer=70.0):
    """Returns an RGBA image with the plain background made transparent.
    inner/outer: colour distance below which a pixel is fully / partly background."""
    rgba = img.convert("RGBA")
    arr = np.asarray(rgba).astype(np.float32)
    rgb, alpha = arr[..., :3], arr[..., 3] / 255.0
    border = np.concatenate([alpha[:3].ravel(), alpha[-3:].ravel(), alpha[:, :3].ravel(), alpha[:, -3:].ravel()])
    if np.mean(border < 0.9) > 0.5:
        notes.append("already transparent: background kept as it is")
        return rgba

    frame = np.concatenate([rgb[:3].reshape(-1, 3), rgb[-3:].reshape(-1, 3), rgb[:, :3].reshape(-1, 3), rgb[:, -3:].reshape(-1, 3)])
    bg = np.median(frame, axis=0)
    plain = np.mean(np.linalg.norm(frame - bg, axis=1) < outer)
    if plain < 0.9:
        notes.append("WARNING: the background isn't one plain colour (%.0f%% of the edge matches) - check the cut-out" % (plain * 100))
    dist = np.linalg.norm(rgb - bg, axis=2)

    # Background = pixels close to the background colour that touch the image edge
    # (so a cream blouse inside the outline is never removed).
    candidate = (dist < outer).astype(np.uint8) * 255
    # .copy(): an image made straight from a numpy array shares its read-only
    # memory, and flood fill would silently do nothing on it.
    padded = Image.fromarray(np.pad(candidate, 1, constant_values=255), "L").copy()
    ImageDraw.floodfill(padded, (0, 0), 128)
    region = np.asarray(padded)[1:-1, 1:-1] == 128

    # A saturated "key" colour (green screen) can't be part of the character,
    # so enclosed pockets of it (between an arm and the body) go too.
    keyed = (bg.max() - bg.min()) / 255.0 > 0.45
    if keyed:
        region |= dist < inner * 1.5
    new_alpha = np.ones_like(dist)
    edge = np.clip((dist - inner) / (outer - inner), 0.0, 1.0)
    new_alpha[region] = edge[region]

    # Remove the background colour that was mixed into soft edge pixels.
    soft = (new_alpha > 0.02) & (new_alpha < 0.98)
    a = new_alpha[soft][:, None]
    rgb[soft] = np.clip((rgb[soft] - bg * (1.0 - a)) / a, 0, 255)
    if keyed:
        # De-spill: edge pixels lose the key colour's tint.
        channel = int(np.argmax(bg))
        others = [c for c in range(3) if c != channel]
        near_edge = _grow(new_alpha < 0.98, 3) & (new_alpha > 0.02)
        cap = np.maximum(rgb[..., others[0]], rgb[..., others[1]])
        rgb[..., channel] = np.where(near_edge, np.minimum(rgb[..., channel], cap), rgb[..., channel])
    out = np.dstack([rgb, np.clip(new_alpha * alpha, 0, 1) * 255.0]).astype(np.uint8)
    notes.append("background removed (colour #%02x%02x%02x%s)" % (int(bg[0]), int(bg[1]), int(bg[2]), ", key colour" if keyed else ""))
    return Image.fromarray(out, "RGBA")


def _grow(mask, steps):
    out = mask.copy()
    for _ in range(steps):
        grown = out.copy()
        grown[1:] |= out[:-1]
        grown[:-1] |= out[1:]
        grown[:, 1:] |= out[:, :-1]
        grown[:, :-1] |= out[:, 1:]
        out = grown
    return out


GENERATED_LIST = "generated_art.json"


def read_generated(folder):
    """The list of temporary painted files in a character folder (or None)."""
    path = os.path.join(folder, GENERATED_LIST)
    if not os.path.exists(path):
        return path, None
    with open(path, encoding="utf-8") as f:
        return path, json.load(f)


def drop_generated(folder, manifest_path, manifest, written, notes):
    """Real art arrived: forget `written` and remove the painted files of the same
    group (portraits, or café sprites) so the two styles never mix."""
    group = "portrait" if written.startswith("portrait_") else "sprite"
    keep, removed = [], 0
    for name in manifest.get("files", []):
        same = ("portrait" if name.startswith("portrait_") else "sprite") == group
        if name == written:
            continue
        if same:
            for path in (os.path.join(folder, name), os.path.join(folder, name + ".import")):
                if os.path.exists(path):
                    os.remove(path)
            removed += 1
        else:
            keep.append(name)
    if removed:
        notes.append("removed %d temporary painted %s file(s) so styles don't mix" % (removed, group))
    if keep:
        manifest["files"] = keep
        with open(manifest_path, "w", encoding="utf-8") as f:
            json.dump(manifest, f, indent="\t")
    elif os.path.exists(manifest_path):
        os.remove(manifest_path)


def bbox(img):
    box = img.getchannel("A").point(lambda v: 255 if v > 10 else 0).getbbox()
    if box is None:
        raise ValueError("the picture is empty after removing the background")
    return box


# --- Placing on the game's canvases ---------------------------------------------------

def place(img, canvas_size, scale, offset):
    """Scales the whole (untrimmed) cut-out and pastes it with its top-left at offset."""
    w, h = img.size
    scaled = img.resize((max(1, round(w * scale)), max(1, round(h * scale))), Image.LANCZOS)
    canvas = Image.new("RGBA", canvas_size, (0, 0, 0, 0))
    # The canvas is empty, so a plain paste copies colour and alpha exactly
    # (and, unlike alpha_composite, accepts offsets that go off the edge).
    canvas.paste(scaled, (round(offset[0]), round(offset[1])))
    return canvas


def fit_transform(img, kind, notes, box=None):
    """Works out scale and offset so the figure lands on the game's anchor points."""
    left, top, right, bottom = box or bbox(img)
    w, h = right - left, bottom - top
    if kind == "standing":
        scale = min((FEET[1] - HEAD_TOP) / h, 560 / w)
        x = FEET[0] - (left + w / 2) * scale
        y = FEET[1] - bottom * scale
    elif kind == "seated":
        scale = min((SEATED_FEET_Y - SEATED_HEAD_TOP) / h, 560 / w)
        x = SPRITE_CANVAS[0] / 2 - (left + w / 2) * scale
        y = SEATED_FEET_Y - bottom * scale
        notes.append("seated: check in game that the hips sit on the chair; adjust \"seat\" in character.json if not")
    else:  # portrait
        scale = min((PORTRAIT_CANVAS[1] - PORTRAIT_TOP) / h, PORTRAIT_MAX_W / w)
        x = PORTRAIT_CANVAS[0] / 2 - (left + w / 2) * scale
        y = PORTRAIT_TOP - top * scale
    if scale > 1.5:
        notes.append("WARNING: enlarged %.1fx - it will look soft. A bigger source image is better." % scale)
    return {"scale": scale, "offset": [x, y], "src_size": list(img.size)}


# --- Targets ---------------------------------------------------------------------------

def kind_of(target):
    if target.startswith("portrait"):
        return "portrait"
    if target.startswith("seated"):
        return "seated"
    return "standing"  # standing, standing_happy, walk_0...


def base_of(target):
    """portrait_happy_blink -> portrait_happy; standing_happy -> standing."""
    for suffix in VARIANT_SUFFIXES:
        if target.endswith(suffix):
            return target[: -len(suffix)]
    if target.startswith(("standing_", "seated_")) and not target.startswith("seated_low"):
        return target.split("_")[0]
    return ""


class Importer:
    def __init__(self, inbox, out_root, force, dry_run):
        self.inbox = inbox
        self.out_root = out_root
        self.force = force
        self.dry_run = dry_run
        self.log_path = os.path.join(inbox, "done", "_placements.json")
        self.placements = {}
        if os.path.exists(self.log_path):
            with open(self.log_path, encoding="utf-8") as f:
                self.placements = json.load(f)
        self.stamp = datetime.datetime.now().strftime("%Y%m%d_%H%M%S")
        self.written = 0
        self.skipped = 0

    # Output -------------------------------------------------------------------
    def save(self, img, rel_path, notes, guide=None):
        dest = os.path.join(self.out_root, rel_path)
        preview_dir = os.path.join(self.inbox, "_previews")
        os.makedirs(preview_dir, exist_ok=True)
        preview = img.copy()
        if guide and os.path.exists(guide):
            under = Image.open(guide).convert("RGBA")
            under.putalpha(under.getchannel("A").point(lambda v: v * 0.45))
            preview = Image.new("RGBA", img.size, (236, 228, 214, 255))
            preview.alpha_composite(under.resize(img.size))
            preview.alpha_composite(img)
        preview.save(os.path.join(preview_dir, rel_path.replace("/", "__").replace("\\", "__")))
        folder, file_name = os.path.split(dest)
        manifest_path, manifest = read_generated(folder)
        generated = manifest is not None and file_name in manifest.get("files", [])
        if os.path.exists(dest) and not self.force and not generated:
            notes.append("SKIPPED: %s already exists (use --force to replace it; the old file is backed up)" % rel_path)
            self.skipped += 1
            return False
        if self.dry_run:
            notes.append("would write %s (%dx%d)%s" % (rel_path, *img.size, " over temporary painted art" if generated else ""))
            return True
        if generated and os.path.exists(dest + ".import"):
            os.remove(dest + ".import")  # Painted art was imported lossy; real art uses the defaults.
        if os.path.exists(dest) and not generated:
            backup = os.path.join(self.inbox, "_replaced", self.stamp, rel_path)
            os.makedirs(os.path.dirname(backup), exist_ok=True)
            shutil.copy2(dest, backup)
            notes.append("old %s backed up to art_inbox/_replaced/%s/" % (os.path.basename(dest), self.stamp))
        os.makedirs(os.path.dirname(dest), exist_ok=True)
        img.save(dest)
        notes.append("wrote %s (%dx%d)" % (rel_path, *img.size))
        if manifest is not None:
            drop_generated(folder, manifest_path, manifest, file_name, notes)
        self.written += 1
        return True

    def update_character_json(self, who, values, notes):
        path = os.path.join(self.out_root, "assets", "characters", who, "character.json")
        data = {}
        if os.path.exists(path):
            with open(path, encoding="utf-8") as f:
                data = json.load(f)
        if all(data.get(k) == v for k, v in values.items()):
            return
        data.update(values)
        notes.append("character.json: %s" % ", ".join("%s = %s" % kv for kv in values.items()))
        if not self.dry_run:
            os.makedirs(os.path.dirname(path), exist_ok=True)
            with open(path, "w", encoding="utf-8") as f:
                json.dump(data, f, indent="\t", ensure_ascii=False)
                f.write("\n")

    # Kinds of input ---------------------------------------------------------------
    def character(self, who, target, img, notes):
        kind = kind_of(target)
        cut = remove_background(img, notes)
        key = "%s/%s" % (who, target)
        base = self.placements.get("%s/%s" % (who, base_of(target))) if base_of(target) else None
        if base and base["src_size"] == list(cut.size):
            transform = base
            notes.append("same placement as %s (so it lines up exactly)" % base_of(target))
        else:
            if base_of(target) and not base:
                notes.append("note: import %s first so this variant lines up with it exactly" % base_of(target))
            transform = fit_transform(cut, kind, notes)
        canvas = SPRITE_CANVAS if kind != "portrait" else PORTRAIT_CANVAS
        out = place(cut, canvas, transform["scale"], transform["offset"])
        guide = os.path.join(ROOT, "assets", "characters", "_template",
                             {"standing": "guide_standing_600x900.png", "seated": "guide_seated_600x900.png",
                              "portrait": "guide_portrait_800x1000.png"}[kind])
        if self.save(out, "assets/characters/%s/%s.png" % (who, target), notes, guide):
            self.placements[key] = transform
            if target == "standing":
                head_top = round(bbox(out)[1])
                if abs(head_top - HEAD_TOP) > 12:
                    self.update_character_json(who, {"head_top": head_top}, notes)

    def sheet(self, who, img, grid, notes):
        names = SHEET_ORDER.get(who, SHEET_ORDER["_guest"])
        cut = remove_background(img, notes)
        if grid:
            cols, rows = grid
            cw, ch = cut.width / cols, cut.height / rows
            cells = [(round(c * cw), round(r * ch), round((c + 1) * cw), round((r + 1) * ch)) for r in range(rows) for c in range(cols)]
        else:
            cells = find_figures(cut)
        crops = []
        for cell in cells:
            crop = cut.crop(cell)
            try:
                crops.append((crop, bbox(crop)))
            except ValueError:
                continue  # an empty grid cell
        if len(crops) != len(names):
            notes.append("ERROR: found %d figures but expected %d (%s). Name the file %s__sheet_<cols>x<rows>.png to cut it as a grid, or check the background."
                         % (len(crops), len(names), ", ".join(names), who))
            return False
        # One scale for the whole sheet; every figure keeps its bottom edge and centre.
        max_h = max(b[3] - b[1] for _, b in crops)
        max_w = max(b[2] - b[0] for _, b in crops)
        scale = min((PORTRAIT_CANVAS[1] - PORTRAIT_TOP) / max_h, PORTRAIT_MAX_W / max_w)
        if scale > 1.5:
            notes.append("WARNING: enlarged %.1fx - portraits will look soft. Generate the sheet bigger if you can." % scale)
        guide = os.path.join(ROOT, "assets", "characters", "_template", "guide_portrait_800x1000.png")
        for name, (crop, (left, top, right, bottom)) in zip(names, crops):
            x = PORTRAIT_CANVAS[0] / 2 - (left + (right - left) / 2) * scale
            y = PORTRAIT_TOP + max_h * scale - bottom * scale
            out = place(crop, PORTRAIT_CANVAS, scale, (x, y))
            target = "portrait_%s" % name
            if self.save(out, "assets/characters/%s/%s.png" % (who, target), notes, guide):
                self.placements["%s/%s" % (who, target)] = {"scale": scale, "offset": [x, y], "src_size": list(crop.size)}
        return True

    def cg(self, name, img, notes):
        img = img.convert("RGBA")
        scale = max(CG_SIZE[0] / img.width, CG_SIZE[1] / img.height)
        if scale > 1.3:
            notes.append("WARNING: enlarged %.1fx to fill 1920x1080 - it will look soft. A 1920x1080 (or bigger) source is best." % scale)
        resized = img.resize((round(img.width * scale), round(img.height * scale)), Image.LANCZOS)
        left = (resized.width - CG_SIZE[0]) // 2
        top = (resized.height - CG_SIZE[1]) // 2
        if resized.width - CG_SIZE[0] > 4 or resized.height - CG_SIZE[1] > 4:
            notes.append("cropped to 16:9 (centre)")
        self.save(resized.crop((left, top, left + CG_SIZE[0], top + CG_SIZE[1])), "assets/cg/%s.png" % name, notes)

    def prop(self, name, img, notes):
        if name not in PROP_BOX:
            notes.append("ERROR: unknown prop '%s' (known: %s)" % (name, ", ".join(PROP_BOX)))
            return False
        cut = remove_background(img, notes)
        cut = cut.crop(bbox(cut))
        box_w, box_h = PROP_BOX[name]
        scale = min(box_w / cut.width, box_h / cut.height)
        if scale > 1.5:
            notes.append("WARNING: enlarged %.1fx" % scale)
        out = cut.resize((max(1, round(cut.width * scale)), max(1, round(cut.height * scale))), Image.LANCZOS)
        self.save(out, "assets/props/%s.png" % name, notes)
        if name == "family_photo":
            # The close-up shown when the photo is clicked (never enlarged past the source).
            big = min(1.0, 600 / cut.width, 760 / cut.height)
            large = cut.resize((max(1, round(cut.width * big)), max(1, round(cut.height * big))), Image.LANCZOS)
            self.save(large, "assets/props/family_photo_large.png", notes)
        return True

    # One inbox file -------------------------------------------------------------------
    def run_file(self, path, name=None):
        stem = name or os.path.splitext(os.path.basename(path))[0]
        notes = []
        ok = True
        if "__" not in stem:
            print("?? %s: skipped - name it <who>__<what>.png (e.g. suzene__portrait_happy.png)" % os.path.basename(path))
            return
        who, what = stem.split("__", 1)
        who, what = who.lower(), what.lower()
        try:
            img = Image.open(path)
            img.load()
            if who == "cg":
                self.cg(what, img, notes)
            elif who == "prop":
                ok = self.prop(what, img, notes)
            elif what.startswith("sheet"):
                grid = None
                if "_" in what:
                    cols, rows = what.split("_", 1)[1].split("x")
                    grid = (int(cols), int(rows))
                ok = self.sheet(who, img, grid, notes)
            elif what in ("standing", "seated", "seated_low", "seated_drinking") or what.startswith(("portrait_", "standing_", "seated_", "walk_")):
                self.character(who, what, img, notes)
            else:
                notes.append("ERROR: don't know what '%s' is (standing, seated, portrait_<expression>, sheet...)" % what)
                ok = False
        except Exception as error:  # Report and carry on with the next file.
            notes.append("ERROR: %s" % error)
            ok = False
        print("%s %s" % ("OK" if ok and not any(n.startswith(("ERROR", "SKIPPED")) for n in notes) else "!!", os.path.basename(path)))
        for note in notes:
            print("    " + note)
        if ok and not self.dry_run and path.startswith(self.inbox) and not any(n.startswith(("ERROR", "SKIPPED")) for n in notes):
            done = os.path.join(self.inbox, "done")
            os.makedirs(done, exist_ok=True)
            shutil.move(path, os.path.join(done, os.path.basename(path)))

    def finish(self):
        if not self.dry_run:
            os.makedirs(os.path.dirname(self.log_path), exist_ok=True)
            with open(self.log_path, "w", encoding="utf-8") as f:
                json.dump(self.placements, f, indent=1)


def find_figures(img):
    """Finds separate figures on a sheet: rows split by empty horizontal bands,
    then each row split by empty vertical bands. Returns boxes in reading order."""
    mask = np.asarray(img.getchannel("A")) > 24
    boxes = []
    for top, bottom in _runs(mask.sum(axis=1) > mask.shape[1] * 0.002, img.height * 0.015):
        band = mask[top:bottom]
        for left, right in _runs(band.sum(axis=0) > band.shape[0] * 0.002, img.width * 0.015):
            boxes.append((left, top, right, bottom))
    if not boxes:
        return []
    areas = [(b[2] - b[0]) * (b[3] - b[1]) for b in boxes]
    biggest = max(areas)
    return [b for b, a in zip(boxes, areas) if a > biggest * 0.15]  # drop stray specks and text


def _runs(filled, min_gap):
    """Spans of True, merging spans separated by gaps shorter than min_gap."""
    runs = []
    start = None
    for i, value in enumerate(list(filled) + [False]):
        if value and start is None:
            start = i
        elif not value and start is not None:
            runs.append([start, i])
            start = None
    merged = []
    for run in runs:
        if merged and run[0] - merged[-1][1] < min_gap:
            merged[-1][1] = run[1]
        else:
            merged.append(run)
    return [tuple(r) for r in merged]


def main():
    parser = argparse.ArgumentParser(description="Import illustrations into Between Sips (see the top of this file).")
    parser.add_argument("files", nargs="*", help="images to import (default: everything in art_inbox/)")
    parser.add_argument("--as", dest="target", help="treat a single file as <who>__<what>, e.g. suzene__portrait_happy")
    parser.add_argument("--inbox", default=DEFAULT_INBOX, help="inbox folder (default: art_inbox/)")
    parser.add_argument("--out", default=ROOT, help="project folder to write into (default: this project)")
    parser.add_argument("--force", action="store_true", help="replace existing pictures (old ones are backed up)")
    parser.add_argument("--dry-run", action="store_true", help="write nothing except previews")
    args = parser.parse_args()

    inbox = os.path.abspath(args.inbox)
    os.makedirs(inbox, exist_ok=True)
    # Keep Godot from importing the raw source images.
    open(os.path.join(inbox, ".gdignore"), "a").close()
    importer = Importer(inbox, os.path.abspath(args.out), args.force, args.dry_run)
    files = [os.path.abspath(f) for f in args.files] or sorted(
        os.path.join(inbox, f) for f in os.listdir(inbox) if f.lower().endswith(IMAGE_EXTENSIONS))
    if not files:
        print("Nothing to import. Put images in %s, named like suzene__portrait_happy.png." % inbox)
        return
    if args.target and len(files) != 1:
        sys.exit("--as works with exactly one file")
    for path in files:
        importer.run_file(path, args.target)
    importer.finish()
    print("\n%d picture(s) written, %d skipped. Previews: %s" % (importer.written, importer.skipped, os.path.join(inbox, "_previews")))
    if importer.written:
        print("Next: open Godot once (it imports the new PNGs), then run the game or tools/check_art.gd.")


if __name__ == "__main__":
    main()
