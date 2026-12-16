"""Packs build/web into build/itch/BetweenSips_Web.zip for itch.io.

Run after exporting the Web preset:  python tools/make_itch_zip.py
Only the game's own files go in, and the visitor log script (which needs the
Vercel site's /api/track) is removed from the page.
"""
import os
import re
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WEB = os.path.join(ROOT, "build", "web")
OUT = os.path.join(ROOT, "build", "itch", "BetweenSips_Web.zip")

with open(os.path.join(WEB, "index.html"), encoding="utf-8") as f:
    html = f.read()
blocks = [b for b in re.findall(r"<script>.*?</script>", html, flags=re.S) if "/api/track" in b]
assert len(blocks) == 1, "expected exactly one visitor log script, found %d" % len(blocks)
html = html.replace(blocks[0], "")
assert "/api/track" not in html and "tap-start" in html and "GODOT_CONFIG" in html

os.makedirs(os.path.dirname(OUT), exist_ok=True)
names = []
with zipfile.ZipFile(OUT, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
    z.writestr("index.html", html)
    for name in sorted(os.listdir(WEB)):
        path = os.path.join(WEB, name)
        if name.startswith("index.") and name != "index.html" and not name.endswith(".import") and os.path.isfile(path):
            z.write(path, name)
            names.append(name)
print("%s: %d files, %.1f MB" % (OUT, len(names) + 1, os.path.getsize(OUT) / 1e6))
