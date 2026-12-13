"""Copy tools/web_head.html into the Web export preset's html/head_include.

    python tools/set_web_head.py
"""
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parent.parent
html = (ROOT / "tools" / "web_head.html").read_text(encoding="utf-8")
html = re.sub(r"<!--.*?-->", "", html, flags=re.S)
html = "\n".join(line.strip() for line in html.splitlines() if line.strip())
if '"' in html or "\\" in html:
    raise SystemExit("web_head.html must not contain double quotes or backslashes")
html = html.replace("\n", "\\n")

presets = ROOT / "export_presets.cfg"
cfg = presets.read_text(encoding="utf-8")
cfg, n = re.subn(r'^html/head_include=".*"$', lambda m: f'html/head_include="{html}"', cfg, flags=re.M)
if n != 1:
    raise SystemExit(f"expected one head_include line, found {n}")
presets.write_text(cfg, encoding="utf-8", newline="\n")
print("head_include updated:", len(html), "characters")
