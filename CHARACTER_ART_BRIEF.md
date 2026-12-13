# Between Sips: Character Art Brief

This brief is for the illustrator (or for you, if you make the art yourself). The game is fully wired for these illustrations. Drop correctly named PNGs into the folders below and they appear in game, with no code changes.

> **Status:** no final character illustrations exist yet. Until they do, the game uses **temporary painted art** made by `tools/paint_characters.py`: every character has a face, all their portrait expressions (with blink and talk frames) and café sprites, drawn by code in a simplified version of the style below. **It is placeholder art, not the final look.** Each folder's `generated_art.json` lists those files. Real pictures imported with `tools/import_art.py` replace them automatically (see 4b).
> Run `tools/check_art.gd` (see the end of this file) to see what's still missing.

---

## 1. Style

**Target (chosen 2026-12-12 from your reference picture):** a **soft, painterly anime illustration**, the look of a still from a hand-painted animated film. Gentle and quiet rather than glossy. Mature and warm, not chibi and not flat vector.

| Aspect | Direction |
|---|---|
| Proportions | Natural adults, **about 6.5–7 heads tall**. Eleanor (67), Walter (76) and Daniel (41) must read their age. |
| Faces | **Simple and gentle.** Small dark eyes with one soft highlight, a few lashes, a small line for the nose, a soft pink blush on the cheeks. Expressions come from brows, eyelids and mouth. Avoid big shiny anime eyes. |
| Hair | Soft, solid shapes with a few loose strands and one simple highlight. A little untidy, never spiky. |
| Clothing | Simple, real clothes: rolled sleeves, aprons, knitwear and soft folds. Few details, all readable. |
| Line art | Thin, warm dark-brown lines that look hand-drawn, slightly uneven, never pure black. |
| Shading | Soft painted shading with gentle gradients and a light brush or paper texture. Mostly soft edges; only a few small hard shadows. |
| Lighting | **Warm amber lamplight and fairy-light glow** inside (about #FFC27A); **cool blue light from the rainy window** (about #8FA8E0) on the window side. Soft bokeh dots in backgrounds. |
| Palette | Muted, earthy and cozy: creams, warm browns, sage and olive greens, denim blues, rain-blue outside. No saturated primaries. Each character keeps their signature colours (below). |
| Consistency | One tool or artist, one set of settings, for everything. Portraits and sprites of the same character must match (hair, outfit, accessories). |

Mood reference: your picture of a young woman pouring coffee from a gooseneck kettle by a rainy window, steam curling up, warm fairy lights, jars on wooden shelves. Gentle, tired, hopeful, human.

## 2. Files and canvases

Put everything in `assets/characters/<id>/` as **PNG, RGBA, sRGB, transparent background, straight (not premultiplied) alpha**. If you use `tools/import_art.py` (section 4b), it produces exactly this from a picture on a plain background.
Guide sheets showing the anchor points are in `assets/characters/_template/`. Put one on a layer under your drawing and hide it before exporting.

### In-café sprites: canvas **600 × 900**, shown at 50 %
| File | Required | Notes |
|---|---|---|
| `standing.png` | ✅ | Full body, feet on **(300, 860)**, top of head near y = 170. Facing the viewer or ¾ to the **right**. Hands relaxed. |
| `seated.png` | ✅ | Sitting on an invisible chair, hips on **(300, 560)**, feet on the floor near y = 756. Facing ¾ right. Hands near the lap or table height. |
| `seated_side.png` | ✅ for guests | **Side view (profile) facing RIGHT**, sitting at a small table: hips on **(300, 560)**, knees forward, feet on the floor near y = 760, forearms resting forward at table height (y ≈ 445). Used at the two-person tables, where guests face each other; the game mirrors it for the guest on the right. Optional `seated_side_happy.png` and `seated_side_blink.png` / `seated_side_happy_blink.png`. |
| `seated_low.png` | optional | Same as `seated`, for a lower seat (feet near y = 684). |
| `seated_drinking.png` | optional | Holding a cup near the lips. Shown now and then while they enjoy their order. |
| `seated_happy.png`, `standing_happy.png` | optional | Same pose with a smile. Shown after being served. |
| `standing_blink.png`, `seated_blink.png` | optional | Identical image with the eyes closed. Used for blinking. |
| `walk_0.png` … `walk_7.png` | optional | **Side-view (profile)** walk cycle facing right, 4–8 frames. It is mirrored for walking left. Set the speed with `walk_fps` in character.json (the temporary painted cycles use 8 frames at 13 fps). Without these, the standing image glides with a soft bob. |

### Dialogue portraits: canvas **800 × 1000**, shown at 60 % beside the dialogue box
Waist-up bust, head in the upper half (eye line about y = 390, shoulders about y = 640), cut off by the bottom edge. **Keep the same pose and framing across all expressions** so switching between them is seamless. Only the face, eyebrows and maybe the hands change.

| File | Required | Used when |
|---|---|---|
| `portrait_neutral.png` | ✅ | Default. |
| `portrait_happy.png` | ✅ | Ordering, good news, laughing softly. **The most-used expression.** |
| `portrait_thoughtful.png` | ✅ | Looking aside or down, a slight frown: reflecting, unsure. |
| `portrait_embarrassed.png` | ✅ | Blush, awkward smile, eyes away: shy confessions, being caught. |
| `portrait_surprised.png` | ✅ | Eyebrows up, eyes wide, mouth slightly open. |
| `portrait_sad.png` | ✅ | Soft sadness, not crying: lowered eyes and brows tilted up. |
| `portrait_<expression>_blink.png` | optional | Same image, eyes closed (blinks every few seconds). |
| `portrait_<expression>_talk.png` | optional | Same image, mouth open. Alternates with the base image while text types. |

Priority order if the budget is limited: **portraits (neutral, happy) → standing + seated → remaining portraits → blink/talk frames → walk cycle → extras.**

Optional per-character tweaks go in `assets/characters/<id>/character.json`, e.g. `{"sprite_scale": 0.5, "feet": [300, 860], "seat": [300, 560], "head_top": 170}`. Use it if an illustration was drawn on a slightly different canvas.

## 3. The cast

How often each guest expression is used in the stories (9 guests, 27 chapters): happy 97 lines, thoughtful 58, embarrassed 30, surprised 19, sad 19, neutral 8 (plus every order conversation).

### ★ Suzanne (24): protagonist and café owner, `assets/characters/suzene/`
*Gentle, quiet and observant. A natural listener who remembers everyone's usual order, and who finds it easier to ask about others than to talk about herself.* She opened the café after losing her parents; it was their dream. Her grief is never spelled out on her face. It shows in small, quiet moments.

**Character reference (keep it identical in every image):**
| | |
|---|---|
| Hair | Warm **brown** (#7A4B30, soft chestnut, lighter where the lamplight catches it), long, worn in a **loose low messy bun** at the nape with soft strands framing both sides of her face and a light side-swept fringe. **Two small brass hairpins** on the left side: they were her mother's. |
| Eyes | Warm **amber-hazel** (#8A5A32), slightly downturned and calm, long lower lashes, two soft highlights. |
| Face | Soft oval face, gentle brows, small mouth that rests in a faint, kind smile. Light freckles across the nose (subtle). |
| Build | Average height, slim, natural proportions (about 7 heads). Relaxed shoulders, a slightly reserved posture. |
| Outfit | **Cream button-up blouse** (#F3EAD9) with sleeves rolled to the elbow; **muted olive-green linen apron** (#6F7F5A) tied at the waist, with a small embroidered coffee cup on the chest pocket; **dark brown midi skirt** (#4A3328); dark brown flat shoes. |
| Keepsake | Her **father's old leather wristwatch**, a little too big for her wrist (left hand). It matters for later story moments, so it must always be visible. |
| Palette | Cream, olive green, warm brown, amber. Warm, never saturated. |
| Body language | Holds cups with care, tucks hair behind her ear when shy, looks at people's hands and cups rather than straight at their eyes when listening. |

**Expressions (portraits):** neutral, gentle_smile *(her default)*, happy, laughing, sad, worried, surprised, embarrassed, thoughtful, nostalgic *(soft eyes, faint sad smile, looking slightly down)*, tired.
**Sprites:** `standing.png`, shown **behind the counter** (only the upper body is visible above the counter, so the hands and apron matter most), plus optional `standing_happy.png` (shown when a guest pays) and `standing_blink.png`.
**Main-menu key art (CG):** `assets/cg/title_suzene.png`, 1920×1080. Suzanne behind the counter on a rainy evening, pouring coffee from a gooseneck kettle, soft smile, warm lamps, rainy window on the right. Leave the **left third calm and darker** for the title text.

### Mika Aoyama (24): `assets/characters/mika/`
*Cheerful freelance illustrator who sketches the rain from the window seat.* Her story: drawing for herself again, a first gallery show. Themes: dreams, growth.
- **Look:** long dark-brown hair (#3B2620), loose and slightly wavy, with a small gold hair clip on one side; warm brown eyes (#6B3A26); fair skin.
- **Outfit:** oversized cream knit sweater (#EFE3CF) with a dusty-rose accent (#D9918A) on the collar or a scarf; dark plum pleated skirt (#3E3A4A); brown ankle boots. Pencil behind the ear or a sketchbook under her arm.
- **Body language:** animated, leans in when talking, touches her hair when embarrassed.
- **Expressions to nail:** happy (bright, eyes nearly closed), embarrassed (caught sketching).

### Daniel Hart (41): `assets/characters/daniel/`
*A tired accountant quietly wondering whether he chose the right life.* His story: rediscovering his old guitar, teaching beginners on Saturdays. Themes: midlife, career, family.
- **Look:** short, neat near-black hair (#2A2522) with a little grey at the temples; dark eyes; thin rectangular glasses; light stubble at the end of the day.
- **Outfit:** navy suit jacket (#33405A) over an off-white shirt (#D8D2C4), tie loosened; charcoal trousers; dark leather shoes. Briefcase or loosened lanyard.
- **Body language:** shoulders slightly slumped, a dry half-smile. He relaxes as the story goes on.
- **Expressions to nail:** thoughtful (looking into his coffee), a rare genuine happy smile.

### Sophie Laurent (19): `assets/characters/sora/`
*First-year university student, nervous about exams and living alone for the first time.* Her story: homesickness, a first study group, her grandmother's muffin recipe. Themes: loneliness, friendship.
- **Look:** chin-length chestnut bob (#7A4A2C) with a soft fringe; green eyes (#4A6A3A); youthful face, still clearly an adult.
- **Outfit:** sage-green hoodie (#A9C19F) with a cream T-shirt underneath (#F2EFE6); slate-blue jeans (#4A5068); white sneakers. Tote bag full of textbooks, earbuds around her neck.
- **Body language:** hands in sleeves, shoulders a little raised, big reactions.
- **Expressions to nail:** embarrassed, surprised, happy (proud of her new friends).

### Eleanor Price (67): `assets/characters/eleanor/`
*A retired piano teacher with endless stories and a soft spot for rainy afternoons.* Her story: memories of her late husband Arthur, a former student's concert. Themes: nostalgia, grief turning into remembrance.
- **Look:** silver-grey hair (#CFC8C2) in a neat low bun; blue-grey eyes (#4F6A8A); round reading glasses on a chain; gentle laugh lines. Elegant and dignified.
- **Outfit:** dusty-rose cardigan (#C98F8F) over a cream blouse (#EFE3CF) with a brooch; plum midi skirt (#5A4A5A); low heeled shoes. Small handbag, maybe a folded umbrella.
- **Body language:** upright posture, hands folded, a warm knowing smile.
- **Expressions to nail:** happy (soft, wistful), thoughtful (remembering), surprised (the letter).

### Ren Takeda (29): `assets/characters/ren/`
*A line cook working double shifts and secretly dreaming of opening his own restaurant.* His story: kitchen burnout, his grandfather's "staff meal" sandwich, opening a tiny takeaway window. Themes: dreams, career.
- **Look:** dark navy-black hair (#1E2233), shoulder length and tied in a low ponytail with loose strands; dark eyes; tanned skin (#E2B894); a small burn scar on one forearm; tired eyes.
- **Outfit:** charcoal work jacket or hoodie (#3A3633) over a T-shirt, with a tan bandana or apron strap (#D8B07A); black trousers; off-white kitchen clogs or sneakers.
- **Body language:** leans on things, rolls his shoulders, fast talker. Big grin when excited.
- **Expressions to nail:** happy (grin), embarrassed ("don't laugh"), surprised.

### Isabelle Rose (33): `assets/characters/yuna/`
*A night-shift nurse who finds her calm in small, quiet routines.* Her story: quiet happiness, a slow and gentle romance with a paramedic. Themes: happiness, love.
- **Look:** dark plum-brown hair (#4A2E3A) in a practical high ponytail with soft side strands; warm brown eyes; light skin, slight under-eye tiredness.
- **Outfit:** light-blue scrubs (#9DB4D6) under a long cream cardigan (#F4EDE3); navy trousers; white nurse clogs. A lanyard with an ID card tucked away.
- **Body language:** calm, holds her cup with **both hands** (mentioned in the story).
- **Expressions to nail:** happy (quiet contentment), embarrassed (talking about Kenji), thoughtful.

### Walter Greene (76): `assets/characters/walter/`
*A retired clockmaker who comes in every afternoon at two, always to the same table, always ordering two cups of tea.* His story: his wife Margaret died last autumn; the second cup, her crossword, her blue tea tin. Themes: grief, healing. (Milestone 5)
- **Look:** short, neatly combed silver-white hair (#D9D4CE); pale blue-grey eyes (#5A6A7A) behind round wire glasses; fair, lined skin (#ECC9B0); a tidy white moustache is optional.
- **Outfit:** brown tweed jacket (#6B5A48) over a cream knitted waistcoat (#C9B48A), shirt and tie; dark grey trousers (#3E3A36); old polished brown shoes. A pocket watch chain.
- **Body language:** sits very straight, moves slowly and carefully, turns the cup handle to the left. Dry humour, kind eyes.
- **Expressions to nail:** thoughtful (looking at the empty chair), happy (a small, warm smile), sad (quiet, not tearful), surprised.

### Emilia Rose (26): `assets/characters/hana/`
*A junior copywriter at an advertising agency who lives on iced coffee and deadlines, and hasn't taken a real lunch break in a year.* Her story: burnout, the poems she used to write, a real lunch break, paper cranes folded from receipts. Themes: burnout, rediscovery. (Milestone 9: the "young office worker")
- **Look:** a sleek black chin-length bob (#2B2028) with a straight fringe; dark brown eyes (#4A3A30); light skin (#F1D2BB); slightly tired eyes that brighten fast.
- **Outfit:** off-white blouse (#E6E1D6) under a navy blazer, a navy pencil skirt (#3D4B66), dark tights, black flats. An office lanyard, a phone that is always in her hand, sometimes a laptop.
- **Body language:** fast, a bit frazzled, shoulders up by her ears at first; by her last chapter she sits back and lets her shoulders drop.
- **Expressions to nail:** embarrassed ("sorry, sorry"), happy, surprised, thoughtful.

### Theo Marsh (28): `assets/characters/theo/`
*A quiet bookshop clerk. His partner of six years moved abroad and ended things over the phone. He still orders her drink out of habit.* His story: unsent letters, deciding what he actually likes, a box of secondhand books for the café. Themes: heartbreak, healing. (Milestone 9: the "heartbroken customer")
- **Look:** slightly messy, wavy brown hair (#6B4A32) that needs a cut; green-grey eyes (#3E5A4A); warm skin (#D9AB8A); light stubble.
- **Outfit:** sage-green cardigan (#5E6B5A) over a plain T-shirt, a mustard knitted scarf (#C9A66B), dark jeans (#2E3340), worn brown boots. A paperback or a notebook in his pocket.
- **Body language:** hunched, hands around his cup, avoids eye contact at first; a shy, crooked smile later.
- **Expressions to nail:** sad (the key one), thoughtful, embarrassed, happy (small and surprised by itself).

### Visiting couples (no story chapters): `mei`, `kai`, `june`, `harold`
They come in together on some days, sit facing each other at a two-person table (side view), order, chat in little bubbles and leave together.
- **Luna Sinclair (25)** and **Ethan Carter (26)**: a young couple on weekend dates.
  - Luna: auburn hair (#5A2C24) in a low ponytail, oatmeal knit sweater (#E8CFB0) with a terracotta scarf (#C07A62), brown skirt.
  - Ethan: short black hair, mustard hoodie (#C98A4A) over a white T-shirt, jeans, white sneakers.
- **June (72)** and **Harold Bell (74)**: married 49 years.
  - June: soft white-lilac bob (#DDD6DF), round glasses, blue cardigan (#8FA7C4) with a brooch, grey skirt.
  - Harold: short combed white hair, sage knitted sweater (#7A8A6A) with a cream scarf, brown trousers.
- **Sprites:** `standing.png`, and especially `seated_side.png` (they always sit at two-person tables).
- **Portraits:** for ordering. Mostly `portrait_happy.png`.

### Hazel (the café cat): `assets/props/hazel.png`
Not a character sheet: a small prop. A **mostly white** cat with **hazelnut-brown patches** (that's where her name comes from): patches on her back and hip, over her right eye and ear, and a hazelnut tail with a white tip. She is drawn in the same soft anime style as the cast, with pink blush and an "ω" mouth, curled up asleep on the window sill, about 140 × 70 px in the café. Temporary painted versions from `tools/paint_cat.py` are in place. Optional `hazel_awake.png` is the same pose with her head lifted and sleepy hazel (green-brown) eyes. Both are drawn with their bottom-centre on the sill (see `scripts/cafe/cafe_cat.gd`).

## 4. Ready-to-use image prompts
These prompts are for image tools. If you use AI-generated images, remember the itch.io disclosure ("Graphics"). Keep the style sentence identical in every prompt, and use the same tool and settings throughout, so everything matches.

**Style sentence (paste at the start of every prompt):**
> Soft painterly anime illustration, like a still from a hand-painted animated film. Gentle simple face with small dark eyes, one soft highlight and a light blush on the cheeks. Thin warm-brown hand-drawn line art, soft painted shading with a subtle brush texture. Warm amber lamplight with a cool blue light from one side. Muted, cozy, earthy colours. Natural adult proportions, not chibi.

**Character background sentence (paste at the end of every character prompt):**
> Plain flat solid green background (#00B140), evenly lit, with no shadow on the ground and no other objects. The whole figure is visible with empty space around it. High resolution. No text.

*Why green:* `tools/import_art.py` cuts the character out automatically, and pure green is a colour nobody in the cast wears. If your tool won't do green, plain white works for characters who don't wear white or cream. Suzanne, Mika and Isabelle do, so use green for them.

**Suzanne, full body (the reference image; do this first and reuse it for every later image):**
> [style sentence] Full-body character reference of Suzanne, a 24-year-old café owner. Very dark chocolate-brown long hair in a loose low messy bun with soft strands framing her face and a side-swept fringe, two small brass hairpins on the left side. Warm amber-hazel calm eyes, light freckles, faint kind smile. Cream button-up blouse with sleeves rolled to the elbows, muted olive-green linen apron with a small embroidered coffee cup on the pocket, dark brown midi skirt, dark brown flat shoes, an old leather wristwatch slightly too big on her left wrist. Standing, turned slightly to the right, hands loosely together in front of the apron. [background sentence]

**Suzanne, expression sheet (give the tool the full-body image as a reference):**
> [style sentence] Expression sheet of this exact same character, waist-up, identical outfit, hair, framing and lighting in every panel, with clear empty space between the panels, 4 columns × 3 rows, in this order from top-left: neutral, gentle smile, happy, laughing, sad, worried, surprised, embarrassed (blushing, tucking hair behind ear), thoughtful (looking aside), nostalgic (soft eyes, faint sad smile, looking down), tired. The last panel stays empty. [background sentence] No labels.

**Any guest, full body** (fill in from their section in part 3):
> [style sentence] Full-body character reference of <name>, <age>, <one-line description>. <Look>. <Outfit>. Standing, turned slightly to the right, relaxed. [background sentence]

**Any guest, seated:**
> [style sentence] The same character sitting on an invisible chair, turned three-quarters to the right, hands resting on the lap, feet on the floor. Same outfit and lighting. [background sentence]

**Any guest, expression sheet:**
> [style sentence] Expression sheet of this exact same character, waist-up, identical outfit, hair, framing and lighting in every panel, with clear empty space between the panels, 3 columns × 2 rows, in this order from top-left: neutral, happy, thoughtful (looking aside), embarrassed (blushing, awkward smile), surprised, sad (lowered eyes, not crying). [background sentence] No labels.

**Blink frame:** take a finished portrait or standing image back into the tool and ask for *"the exact same image with the eyes gently closed; change nothing else."* Keep the image size the same.

**Main-menu key art (CG)** (your reference picture is already very close to this):
> [style sentence] Wide 16:9 cinematic illustration, at least 1920×1080. Suzanne (same character) behind the wooden counter of her small cozy café on a rainy evening, pouring coffee from a black gooseneck kettle into a pour-over dripper, steam curling up, soft smile. Warm fairy lights and hanging lamps, wooden shelves with jars and mugs, plants; a large rainy window on the right showing a blue city street with glowing lights. The left third of the image is calmer and darker (space for a title). No text, no UI.

**Empty café (gameplay background):**
> [style sentence] Wide 16:9 background art of a cozy small café interior on a rainy evening: chalkboard menu and wooden shelves on the left, a wooden counter along the lower left whose front is a lit glass display case full of cakes (shortcake, chocolate cake, roll cake, fruit tarts, cupcakes, macarons), with a cash register, espresso machine, grinder, pour-over and kettle on the worktop, large windows on the right with a rainy blue city street, two rows of small round two-person wooden tables with side-facing chairs on the right (a deep wooden floor), warm hanging lamps and fairy lights, plants. No people, no animals, no text, no UI.
(Splitting a painted café into the game's layers is described in `ART_ASSETS.md`.)

### 4b. Putting the pictures into the game
You don't need to crop, resize or erase backgrounds by hand. `tools/import_art.py` does it:

1. Save the images into the **`art_inbox`** folder next to `project.godot`, named `<who>__<what>.png` (two underscores):

   | File name | Becomes |
   |---|---|
   | `suzene__standing.png` | `assets/characters/suzene/standing.png` (feet on the anchor, head at the guide line) |
   | `suzene__seated.png` | `seated.png` |
   | `suzene__portrait_happy.png` | `portrait_happy.png` (any expression name) |
   | `suzene__portrait_happy_blink.png` | its blink frame, placed exactly like `portrait_happy` |
   | `suzene__sheet.png` | one `portrait_<expression>.png` per panel, in the order of the prompts above |
   | `hana__sheet_3x2.png` | the same, cut as an exact 3 × 2 grid (use this if the panels touch) |
   | `cg__title_suzene.png` | the title-screen art, resized and cropped to 1920×1080 |
   | `prop__hazel.png` | a prop: `family_photo`, `recipe_book`, `hazel`, `hazel_awake` |

2. In a terminal in the project folder: `python tools/import_art.py`. It needs Python with `numpy` and `pillow`. Use `--dry-run` to only look first.
3. Check `art_inbox/_previews/`, which shows each picture over its placement guide. Then open Godot once so it imports the new files, and run the game.

What it does for you:
- removes a plain background and cleans the green fringe from the edges;
- puts every figure on the right canvas at the right anchor;
- gives all portraits from one sheet the same scale, so expressions don't jump when they change;
- never overwrites an existing picture unless you add `--force` (the old one is backed up first). **Exception:** temporary painted files (listed in `generated_art.json`) are always replaced. When a character's first real portrait arrives, their other painted portraits are removed, so the two styles never mix (missing expressions then show `portrait_neutral`). The same goes for the café sprites;
- warns when a picture had to be enlarged a lot, which makes it look soft. **Generate big:** at least 1500 px tall for characters, 1920×1080 or more for the title art.

## 5. Adding a new character later
1. Add them to `data/customers/customers.json` (id, name, look colours, favourites, lines).
2. Create `assets/characters/<id>/` with at least `standing.png`, `seated.png` and `portrait_neutral.png` (or drop `<id>__standing.png` etc. into `art_inbox/` and run `tools/import_art.py`).
3. Optional: story chapters in `tools/make_stories.py` → `python tools/make_stories.py`.
No code changes are needed. The character system finds everything by file name (`scripts/characters/character_art.gd`).

## 6. Checking progress
```
"D:\Godot_v4.4-stable_win64.exe\Godot_v4.4-stable_win64_console.exe" --headless --path . -s res://tools/check_art.gd
```
This lists every required file per character, the props (family photo, recipe book, Hazel), the environment layers and the furniture, with what's in place and what's missing.

## 7. If you use AI image tools
That's your call. Check the tool's licence allows commercial use on itch.io, and disclose AI graphics on the store page. Describe the look in words (as the style sentence does) rather than asking for a named studio's or artist's style. Keep the style consistent across all characters (same tool and settings, and always pass the character's reference image). Expect to fix some results by hand: hands, clothing details and matching poses across expressions usually need it.
