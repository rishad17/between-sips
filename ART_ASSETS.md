# Art & Audio Assets Needed

Every picture in the game is still **placeholder art drawn in code**. It is there to set the layout, colours and mood, and it is not final artwork. This file lists what to create or license, and where each piece plugs in.

**Style target:** soft, painterly anime illustration, like a still from a hand-painted animated film: gentle simple faces, thin warm-brown line art, soft painted shading with a light brush texture, warm amber lamplight and fairy lights inside, cool blue rainy light outside, muted earthy colours, natural (not chibi) proportions. The full description and prompts are in `CHARACTER_ART_BRIEF.md`. Every asset should come from the same artist or tool and settings, so the look stays consistent.

**Importing:** characters, the title art and props can go through `tools/import_art.py` (drop them in `art_inbox/`; see `CHARACTER_ART_BRIEF.md` section 4b). It removes plain backgrounds and puts everything on the right canvas.
**Licensing:** use only original work, commissioned work, or assets whose licence allows commercial use on itch.io. Keep the licence files in the same folder as the assets.

---

## 1. Café environment layers (Priority 1)

All layers are **1920×1080 PNG**, drawn on the same canvas so they line up perfectly. **Name each file after its node in snake_case and put it in `assets/backgrounds/`** (e.g. `HangingDecor` → `hanging_decor.png`). It's loaded automatically. You can also assign it to the node's **Art Texture** in `scenes/cafe/cafe_environment.tscn`. `tools/check_art.gd` prints the exact file names.

| Node | File suggestion | Contents | Transparency |
|---|---|---|---|
| `OutsideView` | `assets/backgrounds/outside_view.png` (1060×670, Art Offset = 830, 90) | Street, buildings, sky seen through the window | Opaque |
| `Interior` | `assets/backgrounds/interior.png` | Walls, chalkboard, shelves, window frames, sill, floor | **Window glass area transparent** (x 830–1890, y 90–760) |
| `HangingDecor` | `assets/backgrounds/hanging_decor.png` | Pendant lamps, string lights, hanging plants | Transparent except the objects |
| `FurnitureBack` | `assets/backgrounds/furniture_back.png` | Shadow along the bottom of the window wall (Hazel sleeps on the sill) | Transparent except the objects |
| *(tables and chairs)* | not a layer yet | The 4 two-person tables are drawn by code (`scripts/cafe/cafe_tables.gd`) as separate pieces, so guests sort in front of or behind them | n/a |
| `Counter` (inside `CounterGroup`) | `assets/backgrounds/counter.png` | Suzanne's counter (x 0–930): glass display case of cakes in front, cash register, espresso machine, grinder, croissants, pour-over and kettle on top (no cake on the worktop). A painted counter hides the placeholder `CounterGlass` shine, so paint the glass into it | Transparent except the counter |
| `Foreground` | `assets/backgrounds/foreground.png` | Out-of-focus plant or leaves for depth | Mostly transparent |

Positions to respect (from `scripts/cafe/cafe_layout.gd`):
- Window opening: x 830–1890, y 90–760
- Counter top: y ≈ 772, right end x ≈ 930 (Suzanne stands at x 700, behind the pastry tray)
- Floor starts at y ≈ 836
- Pendant bulbs (glow centres): (560, 214), (1060, 236), (1420, 196), (1765, 244)

Optional variants for later: an outside view for **day**, **sunset** and **night**, and a **snowy** version. For now the code tints a single image.

**Anime look (code, not art).** `shaders/anime_look.gdshader` gives the café a cel-shaded anime finish. It adds soft light bands, thin warm outlines where shapes meet, and a brighter, warmer grade.
- It runs once over the background layers, through the `AnimeLook` node after `SillDecor`, and once over the counter, through the `CounterGroup` CanvasGroup.
- Characters are never filtered.
- `scripts/cafe/light_sparkles.gd` adds star glints and dust motes to the lights.
- `shaders/smooth_edges.gdshader` (the `SmoothEdges` node, drawn last) is an FXAA pass that softens every stair-stepped edge in the café, so code-drawn shapes look as smooth as the painted characters. The Compatibility renderer has no 2D MSAA, so this replaces it. The HUD is not affected.
- Hazel (in `FurnitureBack`) is drawn after the outline pass, because her painted art already has its own soft outline.
- To tune the look, change the shader parameters on the two materials in `cafe_environment.tscn` (`line_strength`, `cel_amount`, `saturation`, …). To turn it off, hide `AnimeLook` and change `CounterGroup` to a plain Node2D.
- Painted layers pass through the same filter, so keep painted art fairly clean-edged, or lower `line_strength` once real art arrives.

## 2. Characters (highest priority)
**The full specification is in `CHARACTER_ART_BRIEF.md`:** style, canvases, file names, expressions, and a design sheet for Suzanne and each of the 9 guests.

Short version: each guest gets a folder `assets/characters/<id>/` with
- in-café sprites on a 600×900 canvas (`standing.png`, `seated.png`, optional walk cycle, blink, sipping and expression variants), and
- dialogue portraits on an 800×1000 canvas (`portrait_neutral/happy/thoughtful/embarrassed/surprised/sad.png`, optional `_blink` and `_talk` frames).

Guide sheets are in `assets/characters/_template/`. Until the real art exists, every character uses **temporary painted art** from `tools/paint_characters.py` (faces, expressions, blink/talk frames, café sprites), listed in each folder's `generated_art.json`. Imported art replaces it automatically. A character with no art at all falls back to a faceless silhouette labelled "art needed". **Hazel the café cat** has her own node now (`scripts/cafe/cafe_cat.gd`): paint `assets/props/hazel.png` (asleep) and optionally `hazel_awake.png`.

## 2a. Props (Suzanne's keepsakes)
Picked up automatically from `assets/props/`, drawn with their bottom-centre at the prop's position:
- `family_photo.png`: the opening-day photo of Suzanne and her parents in front of the café. It is about 150 × 190, framed, and hangs on the brick wall. A **temporary painted** version (made by `tools/paint_family_photo.py`) is in place for now. Clicking the photo shows `family_photo_large.png` up close (about 600 × 760). `import_art.py` writes both files from one `prop__family_photo.png`, so give it a big source picture.
- `recipe_book.png`: her parents' worn leather recipe book standing on the shelf (about 60 × 75).
- `hazel.png` / `hazel_awake.png`: see above.

Passers-by outside the window are code-drawn silhouettes (`street_life.gd`). They're small and dark on purpose, so they can stay as they are or be replaced with painted sprites later.

## 2b. Decorations (furniture shop)
Each of the 34 pieces (28 shop items and 6 gifts from guests and the story) in `data/furniture/furniture.json` can use a painted PNG instead of its code drawing. Add an `"art"` path to the item:
```json
{"id": "armchair", ..., "art": "res://assets/furniture/armchair.png"}
```
The picture is drawn with its **bottom-centre at the item's position** (feet on the floor, base on the shelf or counter, the hanging point for wall pieces at the bottom). Use the item's `size` [width, height] as the canvas size; it also sets the placement footprint. Wallpapers, floors and curtains are drawn as patterns in `cafe_interior.gd` and `curtains.gd`. To paint them, give each style its own `Interior` art variant.

## 3. Food & drink (Milestone 2–3)
About 256×256 PNG icons, plus a larger version (about 512×512) for the brewing screen:
Espresso, Americano, Cappuccino, Latte, Iced Coffee, Matcha Latte, Hot Chocolate, Black Tea, Green Tea, Chai Latte, Croissant, Chocolate Cake, Cheesecake, Cookies, Sandwich, Muffin, Cinnamon Roll, and the four family recipes: Mum's Honey Latte, Dad's Rainy-Day Cocoa, Mum's Lemon Drizzle, Sit-a-While Tea.

## 4. UI (optional upgrades)
The UI is already styled with code (rounded panels, vector icons). If you want painted UI later:
- Icon set at 64×64: calendar, clock, weather (sun, moon, cloud, rain, heavy rain, snow), coin, star, heart, cup, tray, book, box, lamp, journal, gear
- A paper texture for the cream panels and a wood texture for the HUD panels (9-slice)

## 5. Fonts
The game currently uses fonts installed with Windows (Gabriola, Georgia, Segoe UI, Segoe Print). The export doesn't include these font files. The game asks Windows for them at runtime (`SystemFont`), so every Windows player sees the intended look and nothing is redistributed. For a consistent look on every system, or a future Mac/Linux/web build, bundle open-licence (OFL) fonts in `assets/fonts/`, for example:
- Title: *Cormorant Garamond* or *Playfair Display*
- Body: *Nunito* or *Quicksand*
- Chalkboard: *Caveat* or *Patrick Hand*

Then point `FONT_STACKS` in `scripts/ui/ui_theme.gd` at them and regenerate the theme.

**Web build (done 2026-12-14):** where the Windows fonts don't exist (the browser build, Mac, Linux), `UITheme.BUNDLED_FONTS` swaps in OFL look-alikes from `assets/fonts/`: Selawik (Segoe UI), Gelasio (Georgia), Cormorant Garamond (Gabriola, drawn 85% size), Patrick Hand (Segoe Print), plus Noto Music / Noto Sans Symbols 2 for ♪ and ♥. Windows still uses the system fonts. The vertical metrics of Gelasio, Cormorant, Patrick Hand and the two Noto fonts were edited to match the Windows fonts' line heights (allowed by the OFL; none has a Reserved Font Name). Selawik is unmodified. Licences are next to the fonts. Preview on Windows with `Godot.exe --path . -- --bundled-fonts`; `tools/font_metrics_check.gd` compares line heights.

## 6. Audio
Every sound in the game is **original audio generated by `tools/make_audio.py`** (Python + numpy, no samples or third-party recordings). The files are saved as WAV in `assets/audio/` and can be used commercially. They're decent stand-ins, but a composer and a sound designer will do better.

**To replace a sound, no code changes are needed.** Put an `.ogg` file with the same name next to the `.wav` (for example `assets/audio/music/cafe_lofi.ogg`). `AudioManager` prefers `.ogg` over `.wav`. Ids are defined in `scripts/autoload/audio_manager.gd`. Loops: Godot loops OGG files when **Loop** is ticked in the Import tab. The generated WAVs carry their own loop points.

| File (in `assets/audio/`) | Use |
|---|---|
| `music/menu_piano` | Title screen: soft piano (58 s loop) |
| `music/cafe_lofi` | Café, afternoons: relaxing lo-fi (48 s loop) |
| `music/cafe_morning` | Café, sunny mornings until 11:00: light piano (42 s loop) |
| `music/cafe_evening` | Café, from 18:30 and on rainy/snowy days: slow electric piano (57 s loop) |
| `music/memory_theme` | Suzanne's memories: music box (32 s loop) |
| `ambience/rain_light`, `ambience/rain_heavy` | Weather loops (heavy rain also gets distant thunder) |
| `ambience/cafe_murmur` | Quiet room tone and soft chatter under the weather layer |
| `sfx/ui_click`, `ui_hover`, `ui_open`, `ui_close` | Interface |
| `sfx/doorbell` | A guest walks in |
| `sfx/grinder`, `coffee_machine`, `steam`, `pour`, `ice`, `oven` | Brewing steps |
| `sfx/cup_place`, `plate_place`, `coins` | Serving and payment |
| `sfx/chat_pop`, `story_chime` | A guest wants to talk; a journal entry is written |
| `sfx/thunder` | Lightning in heavy rain |
| `sfx/cat_mrrp` | Hazel wakes up when clicked |

Use only original, CC0 or commercially licensed audio. Do not use copyrighted commercial music.

## 7. Store page art (itch.io)
- Cover image: 630×500 (shown on itch.io listings)
- Banner: 960×200 or wider
- Screenshots: 1920×1080. `build/press/` holds placeholder-art captures for testing the page layout. Replace them once real art is in.
