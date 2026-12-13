# Between Sips: Development Log

A short, honest record of what is **actually implemented**. Newest entries at the top.
"Placeholder" always means *temporary, not final art*.

---

## Roadmap (master prompt, 2026-12-12)

| # | Milestone | Status |
|---|-----------|--------|
| 1 | Foundation and visual identity (Suzanne introduced) | ✅ done |
| 2 | Basic café interaction | ✅ done |
| 3 | Coffee and recipe system (incl. preparation minigames) | ✅ done |
| 4 | Visual novel system | ✅ done |
| 5 | First complete customer story (hybrid loop) | ✅ done |
| 6 | Suzanne's story and journal | ✅ done |
| 7 | Café customization | ✅ done |
| 8 | Atmosphere | ✅ done |
| 9 | Progression and polish | ✅ done |

**Existing work from the previous plan.** Before the story rework the project already had working systems: customers, ordering, brewing, serving, 15 recipes, inventory, 6 customer story arcs, a journal, decoration, weather, save slots and a Windows export. These systems still run. Each later milestone will **review and reshape** the matching system to fit the new direction rather than rebuild it from nothing. The log will say clearly what changed.

---

## 2026-12-13 · Time stands still during conversations

Requested: "at the time of dialogue delivery the time won't count. it will be freeze"
- **Before:** the clock only stopped for the opening scene and Suzanne's morning scenes. Orders, guests' stories, Walter's visits and evening scenes all let café time run while you read.
- **Now:** whenever the dialogue box is on screen, the clock is held.
  - New `GameState.hold_clock(reason, held)` / `is_clock_held()`. The dialogue box holds the clock while it is visible and always releases it when it closes or leaves the scene.
  - The hold is separate from `clock_running`, so a scene that stops and restarts the clock can't undo it.
- **Guests freeze too:** while time is held, guests' menu reading, waiting patience and eating timers stand still, and couples pause their chatter. A long story never costs you a tip. Walking and speech balloons still animate.
- **The clock shows it:** the time at the top dims while it's held.
- **Length:** each day is still 5 minutes of café time. Reading now comes on top of that instead of out of it, so the whole story runs a little over 30 minutes for a slow reader.
- **Tests:** new `tools/test_clock_hold.gd` checks:
  - the clock and a waiting guest's patience stop during dialogue and resume after;
  - stopping and restarting the clock mid-dialogue doesn't break the hold;
  - leaving the café mid-dialogue releases it.
  - All 17 tests pass.
- Screenshot: `screenshots/clock_paused_in_dialogue.png`.

## 2026-12-13 · Opening narration: the player's chosen lines

Requested: "8+A. don't use any em dash" (from the suggested opening lines)
- The opening scene's narration (`INTRO` in `scripts/cafe/cafe.gd`) now begins:
  - "The streetlamps flicker awake one by one, each wearing a little halo of rain."
  - "Inside, the lamps glow amber, the kettle murmurs to itself, and the whole room smells of fresh-ground coffee, like a promise someone has kept warm."
- The dash in the second line is now a comma. Neither line has a dash, and "tall windows" is gone.
- The dialogue box's editor placeholder matches the new first line.
- Screenshot: `screenshots/opening_narration.png` (replaces the earlier one). All tests pass.

## 2026-12-13 · A more poetic opening line

Requested: "rain taps softly against the tall windows. Instead of use any other lines poetic type"
- The first narration of the opening scene (`INTRO` in `scripts/cafe/cafe.gd`) was "Rain taps softly against the tall windows. Inside, the lamps hum and the air smells of fresh-ground coffee." It is now two softer lines:
  - "Evening settles over the street like a grey shawl. The rain writes long, slow letters on the tall windows, and the city beyond them melts into watercolour."
  - "Inside, the lamps glow amber, the kettle murmurs to itself, and the whole room smells of fresh-ground coffee - like a promise someone has kept warm."
- The second line leads straight into Suzanne's "Mum always said a café should smell like this...".
- The dialogue box's editor placeholder text and the itch.io pitch line ("Rain writes slow letters on the tall windows...") were updated to match.
- Both lines fit the dialogue box in two rows. Screenshot: `screenshots/opening_narration.png`. All tests pass.

## 2026-12-13 · Guests don't repeat yesterday's lines; brewing varies with guest requests

Requested: "if a customer comes to the next day, he/she wont use the same dialogue like the before day. also there will be more variations in the brew."

**Dialogue**
- `CustomerDB` now remembers which line each guest said and on which day (`said`, saved with the game). `pick_line` chooses as follows:
  - never a line said yesterday (or earlier today) if another is free;
  - otherwise, lines nobody has heard yet;
  - otherwise, the line said longest ago.
- This covers greetings, orders, "served", "thanks", small talk, closing-time lines, couples' conversations and Suzanne's own replies.
- A weather remark is said at most once in two days.
- **More lines:** all 13 regulars went from 2 to 6 lines for return visits, orders, being served and thanks. The four couple guests each have 2 more small-talk lines, and Mei and Kai and June and Harold have 5 more conversations between them (221 new lines in all, written in each character's voice). As a result, nobody repeats a line in the 5-day story.
- Two lines changed:
  - Daniel's "Strong, if you can" became "It's been one of those days", because a guest can now ask for something *light*.
  - **Bug fixed:** Theo's "...Yeah. {Order}." used to show the raw `{Order}`; it now repeats his order.

**Brewing variations: guest requests** (`"requests"` in `data/recipes/recipes.json`)
- About 45% of ordered items come with a small wish. There are 18 kinds, and all 21 recipes can get one:
  - coffees: *extra shot* (a second timed pull), *extra hot* (the golden zone moves late on the meter), *cinnamon on top*;
  - lattes: *a heart, leaf or tulip on top* (a different pattern to trace);
  - hot chocolates: *whipped cream*;
  - iced coffee: *lots of ice*;
  - teas: *nice and strong* or *nice and light* (+/- 1 minute of steeping), *a slice of lemon*;
  - pastries: *toasty* or *just lightly warmed* (a different oven target);
  - cookies *warmed up*, sandwich *toasted* (an extra oven step);
  - cakes: *a thin one* or *a big one* (the dotted line moves in the cake-cut game), *a little cream*.
- The guest says it when ordering ("a pot of black tea, nice and strong"). It shows on the order ticket ("Black Tea (strong)"), on the station's order list and as "asked for: ..." above the steps, and the step labels change ("Pour a leaf on top", "Cut a thin slice").
- The timing meter's needle also sweeps at a slightly different speed each time (0.85-1.2x), so no two shots feel the same.
- Code: `RecipeDB.build_recipe(recipe, request)` returns the changed recipe, which the brewing station uses. `CafeOrder` items have a `request`.

**Tools and checks**
- Dev flags: `--demo-order=requests` and `--minigame=thin|toasty|strong`.
- New `tools/test_variety.gd`. It checks:
  - no guest repeats yesterday's lines, and nobody repeats in six visits;
  - couples vary their conversations;
  - the line memory survives a save and load;
  - every request is valid;
  - a five-item order with five requests is brewed at the station with the right pattern, steep time, oven target and slice, all perfect.
- All 16 tests pass.
- Screenshots: `screenshots/guest_request_station.png`, `screenshots/guest_request_minigames.png`.

## 2026-12-13 · The chalk heart sits right after today's special

Requested: "today's special black tea, beside of that there is a love emoji, it should be beside the text"
- The small pink chalk heart used to be painted at a fixed spot on the board (in `cafe_interior.gd`), so it floated above and away from the special's text.
- It is now drawn by `scripts/cafe/chalkboard_menu.gd`, 8 px after the end of the special line and level with it. It moves with the text, whatever the special is ("black tea", "matcha latte", "fresh pastries every day").
- A long special now leaves room for the heart, so the heart never sticks out of the board.
- The outline is smoother (more points, thinner line).
- Screenshot: `screenshots/chalkboard_special_heart.png`. All tests pass.

## 2026-12-13 · Chalkboard and speech balloons fit their text; cake-cutting mini-game

Requested: "In the chalkboard the longer name get out from the chalkboard... the couple dialogue baloon... also add the mini game for cake cut"
- **Chalkboard** (`scripts/cafe/chalkboard_menu.gd`): each menu line is measured. A long name first gets a smaller font (down to 12 px), and only if it still doesn't fit is it shortened with "…". Prices are right-aligned inside the board. This works in both the one-column and two-column layouts, and for the daily special line.
- **Speech balloons** (`scripts/customers/customer.gd`):
  - The balloon is now measured with the same font it draws with. Before, it was measured with one font and drawn with another, so long lines spilled out.
  - It is drawn at screen scale, so the text is no longer squashed when a guest is drawn smaller.
  - It leans toward the guest's table, so two partners' balloons don't cover each other, and it stays inside the screen.
  - When one partner of a couple replies, the other's balloon closes quickly instead of overlapping.
- **Cake cutting** (new `scripts/minigames/cake_cut_game.gd`):
  - The "Cut a neat slice" step of cheesecake, chocolate cake and lemon drizzle is now a mini-game; before, it was the plain timing bar. A knife sweeps slowly back and forth. Click, or press Space, when it is on the dotted line.
  - Round cakes are cut into an eighth (±6°). The lemon loaf uses a slice thickness instead.
  - A neat cut counts as "perfect", like the other mini-games. A thin or thick slice is still served, with a friendly message.
  - All drawing is code (no new image files).
- **Dev flags:**
  - `--say=TEXT` (or `--say=long`) makes the guests speak a line;
  - `--unlock-recipes=all` fills the chalkboard;
  - `--minigame=cake|cheesecake|loaf` opens the cake cut.
- **Tests:** `test_minigames` now checks on-target, too-thin and too-thick cuts, and serves a cheesecake at the station. All 15 tests pass.
- Screenshots: `screenshots/chalkboard_long_names.png`, `speech_balloons_fit.png`, `cake_cut_chocolate.png`, `cake_cut_cheesecake_loaf.png`.

## 2026-12-13 · The protagonist is Suzanne; Programming removed from the credits

Requested: "Remove the Programming in credit. and the name is Suzanne. not suzene"
- **Name:** "Suzene" became **Suzanne** in every place players see it. That covers all dialogue and story text (guests' and her own), the interface (name tag, journal, day summary, recipe book, ending), the data files, the story generators, comments and docs. That is 244 replacements in 49 files, and the story data was regenerated from `tools/make_stories.py` and `tools/make_suzene_story.py`. Her parents still call her "Suzy".
  - This log was updated too, so older entries now also say Suzanne.
  - Internal ids that players never see keep the old spelling on purpose, so existing saves and art paths keep working: the `SuzeneStory` autoload, `SUZENE_EXPRESSIONS`, `data/characters/suzene.json`, `data/suzene/`, `assets/characters/suzene/`, the `suzene` journal tab id and the dev flags `--suzene-say` and `--suzene-event`.
  - Diary entries in old save files keep the spelling they were written with.
- **Credits:** the "Programming" entry was removed. The credits now list Game design & direction, Story writing, Art, music & sound, and Godot Engine.
- All 15 test scripts pass. Screenshot: `screenshots/credits.png`. The Windows build has been re-exported.

---

## 2026-12-13 · Credits

Requested: "In the game design and direction write the name Rishad Rahman. Story writing also by Rishad Rahman. Art, music and sound is AI generated."
- The credits panel (`scenes/ui/credits_panel.tscn`, opened from the title screen and from the ending screen) now reads:
  - Game design & direction: Rishad Rahman
  - Story writing: Rishad Rahman
  - Programming: Claude (Anthropic) (removed again in the next entry)
  - Art, music & sound: AI generated
  - Made with Godot Engine
- Screenshot: `screenshots/credits.png`. The Windows build has been re-exported.

---

## 2026-12-13 · A 30-minute main story with an ending

Requested: "I think it's better to make the game a bit shorter" and "the game should end within 30 mins".
Choices made with the user:
- five days of 5 minutes each;
- Walter, Mika and Theo carry the story;
- the other regulars' stories unlock after the ending;
- the ending reveals how Suzanne's parents died.

**Before:** a day lasted 15 real minutes. Seeing every story took about 3–3.5 hours (Suzanne's letter needed day 10, Walter's story three Sundays). There was no ending.

### Time
- **Clock speed:** `GameState.GAME_MINUTES_PER_SECOND` is now **3.0** (was 1.0). A day (8 AM–11 PM) lasts **5 real minutes**; the first evening (from 5:30 PM) lasts about 2.
- **Arrivals:** guests still arrive every 26–42 *real* seconds. `CustomerManager.ARRIVAL_GAP` is now in real seconds and converted with the clock speed.
- **Opening narration:** the clock now waits during it (the morning scenes already did).
- **Total:** 5 story days = 21.8 minutes of café time. With Suzanne's scenes, the day summaries and the ending, the main story takes about 30 minutes.

### Three regulars carry the story
- **The main three:** `StoryDB.MAIN_STORY_GUESTS` = Mika, Walter and Theo.
  - Each tells one chapter per visit (chapters at visits 0, 1 and 2; before: 0, 2 and 4).
  - They come in first each day (`MAIN_STORY_WEIGHT`).
  - Mika comes from day 1; Walter and Theo from day 2 (Theo was day 5).
- **The other six regulars** still visit and chat. Their chapters only start after the ending (`StoryDB.ENDING_FLAG`, `is_story_open`).
- **Walter** used to come only on Sundays, which can't fit in five days. He now comes **every afternoon at two**. His story text was adjusted to match: "Afternoons were ours", "Same time tomorrow", "Just the one today. I thought about it all night". His story itself is unchanged. Changes are in `tools/make_stories.py` and `data/customers/customers.json`.
- **Mika's timeline** was tightened: the gallery show now "opens tomorrow night", and in her last chapter it "opened last night". Theo's "on Tuesday" became "last night".

### Suzanne's story in five days
`tools/make_suzene_story.py` (then re-run):

| Day | Scene |
|---|---|
| Day 2 morning | First morning |
| Day 3 morning | Recipe book (after 3 guests) |
| Day 3 evening | Dad's watch (after 8 guests) |
| Day 4 morning | Mum's hairpins (no longer needs a "friend"; friendship grows too slowly for five days) |
| Any time | The photo memory (click the photo) |

- **New scene, "The Night It Rained"** (`rainy_night`, night of day 5): after the last guest leaves, Suzanne finally says out loud what happened two years ago. Her parents were driving home from a coffee roaster on the coast; a car came round a bend too fast on a wet road. She got the phone call at night. Hazel curls up at her feet, and she ends on the people who still "come in wet and leave warm". It is written gently, not graphically. It matches what she already tells Walter and Theo ("two years ago").
- **The letter** now follows straight after, the same night. Before, it needed day 10.
- **Day 5** is grey all day and starts raining at 5 PM, so the last night is always rainy (`GameState.STORY_DAYS`, `FINAL_RAIN_MINUTES`).

### The ending
- **New `scripts/ui/ending_screen.gd`** (EndingScreen), shown by `cafe.gd` after the last-night scenes:
  - the café fades to a warm dark, and a short epilogue appears line by line;
  - the epilogue mentions Walter, Mika and Theo only if their stories were finished;
  - then "Between Sips · The End · Thank you for spending these five days with Suzanne."
- **Buttons:**
  - **Keep the café open** leads to the night's summary, then day 6 in free play, where the other regulars' stories open.
  - **Credits** shows the existing credits panel.
  - **Back to the title** saves first.
- **Smaller touches:** the day toast says "Day 3 of 5" during the main story, and the day-4 summary button says "Open the café for the last day".
- **Dev flag:** `--ui=ending` shows the ending screen.

### Tested
- **New `tools/test_main_story.gd`:**
  - day lengths and total time;
  - the three main stories, one chapter per visit;
  - the other stories locked until the ending;
  - the main three coming in first;
  - the last day turning rainy;
  - in the real café: the rainy-night scene, then the letter, the ending screen, "Keep the café open", the day summary, and the other stories opening.
- **Updated for the new schedule:** `test_story`, `test_suzene_story`, `test_walter` (Walter every day instead of Sundays) and `test_progression` (Theo from day 2).
- **All 15 test scripts pass** with no script errors.
- **Screenshots:** `screenshots/ending.png` and `screenshots/rainy_night_reveal.png`. The reveal shot comes from the dev shortcut, so a guest is still seated; in the game the scene plays after closing.
- The Windows build has been re-exported.

### Not done / to watch
- No one has played the full 30 minutes in real time yet. The automated tests check the timing and the ending, but a real playthrough is the best check of the pace (for example, whether three chats on one 5-minute day feel rushed).
- All new story text (the rainy-night scene, the epilogue, Walter's new wording) is an AI-drafted first draft, like the rest of the writing.

---

## 2026-12-13 · Quieter rain, Mum's new dress, smooth shop pictures

Requested: "reduce the rain volume more. also change the dress of suzene's mom. and in the shop make them smooth edges too."

### Rain volume
- The rain ambience now plays at **-16 dB** (was -9 dB), about a sixth of the recording's loudness instead of a third (`scripts/autoload/audio_manager.gd`, `WEATHER_VOLUME_DB`). The Ambient slider in Settings still works on top of this. Thunder claps were not changed.

### Mum's dress in the family photo
- Mum no longer wears the café apron in the photo. She wears a **dusty-rose dress with small white flowers, a rounded white collar and little buttons**: dressed up for opening day, next to Dad's black suit.
- This is a new `"dress"` outfit in `tools/paint_characters.py`, used by `tools/paint_family_photo.py`. `family_photo.png` and `family_photo_large.png` were repainted. They are still temporary painted art.

### Smooth edges in the shop
- The Decorate shop is drawn on the UI layer, which the café's smoothing pass doesn't reach, so its pictures had stair-stepped edges.
- Each furniture picture and each wallpaper/floor/curtain swatch is now drawn **once at 4x size** in a small SubViewport, on the card's own colour, and shrunk back by averaging every 4x4 block (`shaders/downsample.gdshader`, `_smooth_picture` in `scripts/decor/decorate_mode.gd`). This is real supersampling, so the edges come out soft like the painted characters.
- The colours are unchanged; the card colours now live in `UITheme.CARD` and `UITheme.CARD_LOCKED`.
- Cost: the pictures render once when a tab opens, and nothing is redrawn per frame. Each picture uses about 1 MB of video memory while the shop is open.

### Tested
- All 14 test scripts pass with no script errors.
- Every shop tab was checked: tables, plants, counter, gifts (dimmed locked pictures) and styles.
- Screenshots:
  - `screenshots/shop_smooth.png`
  - `screenshots/shop_smooth_before_after.png` (top: before, bottom: after, 2x zoom)
  - `screenshots/family_photo_closeup.png` (Mum's dress)
- The Windows build has been re-exported.

---

## 2026-12-13 · Glass cake counter, and Dad in a black suit

Requested: "make suzene's table transparent type like glass. in there cakes will be there. also in the photo suzene's father is wearing black suit. on the table there will be no cake".

### Suzanne's counter is now a glass display case
- The wooden front panels are replaced by a **lit glass case** (`scripts/cafe/cafe_counter.gd`, `_draw_display_case`). The case has a warm back panel, a glass shelf and wooden posts, and a wooden plinth below it, where the action buttons sit.
- **Cakes inside** (temporary placeholder art, drawn in code). Top row: strawberry shortcake slice, chocolate cake, mont blanc, roll cake, fruit tart, cheesecake slice, matcha slice, whole strawberry cake and custard pudding. Bottom row: macarons, four cupcakes, lemon loaf slices, honey cake slice, cream puffs, chocolate slice, blueberry cake and a small tart. Small price cards are placed along both rows.
- **Glass shine:** a faint tint, a bright top edge and diagonal reflections. This is a separate node, `CounterGlass` (`scripts/cafe/counter_glass.gd`), drawn after the counter so the anime outline filter doesn't ink the reflections. It hides itself if a painted `counter.png` is added.
- **No cake on the worktop:** the cake dome is gone. A small retro cash register and a tip jar stand in its place. The croissant tray beside Suzanne stays; it is a pastry, not a cake.
- **Performance:** the cakes are hundreds of small shapes, and drawing them live cost about 3 FPS. The case interior is opaque, so it is drawn **once** into a small 956×142 texture (a SubViewport with "update once") and shown as a single image.
  - Sunny, 3 guests: about 43 FPS live, 45–48 FPS baked, about 46 with no case at all.
  - Rain, 6 guests: 47.7 FPS.
  - This laptop ran a little slower today than for the previous entry.
- The HUD's FPS line and hint moved down onto the plinth (`hud.tscn` BottomLeft) so they don't cover the cakes.

### Family photo
- Dad now wears a **black suit** with a white shirt and a burgundy tie (`tools/paint_family_photo.py`, `DAD_LOOK`). Both `family_photo.png` and `family_photo_large.png` were repainted. They are still temporary painted art.

### Tested
- All 14 test scripts pass with no script errors.
- Screenshots:
  - `screenshots/cafe_glass_counter.png` (sunny)
  - `screenshots/cafe_glass_counter_rain.png` (rainy evening)
  - `screenshots/glass_counter_closeup.png`
  - `screenshots/family_photo_closeup.png` (Dad in the black suit)
- The Windows build in `build/windows/` has been re-exported.

### Note
- The buyable "Cake Stand" decoration can still be placed on the counter by the player. It is a decoration choice, so it was left as is.

---

## 2026-12-13 · Smooth, anti-aliased edges in the café

Requested: "the characters look smooth, anime-like, but Hazel and the café don't: the coffee machine, the cookies. Make their edges smoother too."

### Why it looked rough
- Café props are drawn in code. Godot's Compatibility renderer does not anti-alias 2D shapes: 2D MSAA is "not yet supported for GLES3", which I tried and checked.
- So their edges were stair-stepped, and the outline filter made the steps darker. Hazel's painted art was also being outlined a second time.

### Changed
- **New edge-smoothing pass** `shaders/smooth_edges.gdshader` (FXAA): a `SmoothBackBuffer` + `SmoothEdges` node, drawn last in `cafe_environment.tscn`.
  - It blends along stair-stepped edges over the whole café: counter, coffee machine, pastries, tables, chairs, Hazel and the outlines.
  - The HUD text is on its own layer and stays sharp.
- **Softer anime outlines** (`anime_look.gdshader`):
  - lines fade in over a wide, soft ramp instead of snapping on;
  - they are a little thinner (1.3 px);
  - the cel banding is gentler (0.45), which removes the speckled dots on thin edges.
- **Hazel is no longer outlined twice:** `FurnitureBack` (with Hazel) now comes after the outline pass, so only her painted outline shows.

### Tested
- All 14 headless tests pass.
- Performance, heavy rain at night with 6+ guests: **48.5 fps** (was 50.5), so the smoothing costs about 2 fps. A sunny day with 3 guests also runs at about 48.5 fps.
- Screenshots: `screenshots/cafe_smooth.png` and `screenshots/smooth_edges_before_after.png` (zoomed in).

---

## 2026-12-13 · The café cat is now Hazel

Requested: "the cat's name will be Hazel, because she has hazelnut colour."

### Changed
- **Mochi is renamed Hazel** everywhere:
  - the opening scene, Suzanne's lines and her hover label;
  - the diary line ("Hazel approved");
  - the code: the node `FurnitureBack/Hazel`, `_on_hazel_clicked`, the line keys `hazel`/`hazel_rain`, the DevTools option `--hazel`;
  - the art files: `assets/props/hazel.png` and `hazel_awake.png`, and `prop__hazel.png` in the import tool;
  - the docs.
  - Older entries below still say Mochi; they are history.
- **New look**, at your follow-up request ("a mix of hazelnut and white, mostly white, an anime-looking cat"):
  - She is now **painted in the cast's anime style** by `tools/paint_cat.py` (temporary art, listed in `assets/props/generated_art.json`).
  - She is mostly white, with hazelnut patches on her back and hip, over her right eye and ear, and a hazelnut tail with a white tip.
  - She has pink blush and an "ω" cat mouth.
  - Asleep (`hazel.png`), her eyes are closed in soft arcs. Awake (`hazel_awake.png`), she lifts her head and shows big sparkly hazel eyes.
  - The code-drawn fallback uses the same colours.
  - At your request ("reduce the size of Hazel a bit"), she is drawn at **80 %** (`CafeCat.DRAW_SCALE`), shrinking toward her base so she still sits on the sill. Her click area, z's and heart shrink with her.
- New line for Suzanne when you click her: "Mum named you after your fur, you know. Hazelnut, like her favourite latte."
- Two old lines said she sleeps on the "bench"; they now say "sill", where she actually sleeps.

### Tested
- All 14 headless tests pass, including the cat checks in `test_atmosphere`.
- `check_art` lists both cat pictures as temporary painted.
- Screenshots: `screenshots/hazel.png` (asleep in the café) and `screenshots/hazel_closeup.png` (asleep and awake, enlarged).

---

## 2026-12-13 · Customer tables back to full size

Requested: "make the customers' table size like before".

### Changed
- The 4 two-person tables (and the guests at them) are back to their **original size**:
  - the back row is drawn at 80 %, the front row at 100 %;
  - table tops are 74 × 14 at full size;
  - walking guests are drawn at 92 % again.
- The shorter counter leaves room, so the tables are spread wider than originally: back row at x 1300 and 1700, front row at x 1112 and 1500 (`CafeLayout.TABLES`).
- `test_couples` now treats the back row as depth < 0.9.

### Tested
- All 14 headless tests pass.
- Screenshot: `screenshots/cafe_tables_full_size.png`.

---

## 2026-12-13 · Suzanne in her school uniform in the family photo

Requested: "in the photo Suzanne will be dressed another" (not the apron).

### Changed
- In the family photo, sixteen-year-old Suzanne now wears an anime-style **sailor school uniform**: a white top, a navy sailor collar with a white stripe, and a red ribbon. She stands a little higher so the whole uniform shows. Mum and Dad still wear their aprons.
- The painter (`tools/paint_characters.py`) has a new outfit, `"sailor"`. `tools/paint_family_photo.py` repainted both `family_photo.png` and `family_photo_large.png` (still temporary art).
- The photo memory now says "a sixteen-year-old Suzanne **still in her school uniform**, squinting at the camera" instead of "in an apron far too big", so the story matches the picture (`data/suzene/story.json`).

### Tested
- All 14 headless tests pass.
- Screenshot: `screenshots/family_photo_closeup.png` (retaken).

---

## 2026-12-13 · The family photo up close, softer rain

Requested: "show me the photo bigger when I click it" and "reduce the volume of the rain sound".

### Changed
- **Clicking the family photo shows it up close** (`scripts/ui/photo_viewer.gd`, `PhotoViewer`).
  - The photo appears large on a dim background, with a handwritten caption: "Opening day - Mum, Dad and me."
  - The game pauses while it is open.
  - Click anywhere or press Esc to close it. Then the memory scene plays (the first time) or Suzanne says one of her thoughts, as before.
  - The picture is `assets/props/family_photo_large.png`, 600 × 680, temporary painted by `tools/paint_family_photo.py` and listed in `generated_art.json`. If it is missing, the viewer shows the small photo enlarged.
  - `import_art.py` now writes both the small and the large photo from one `prop__family_photo.png`.
- **The rain is quieter.**
  - Light and heavy rain now play at -9 dB (`AudioManager.WEATHER_VOLUME_DB`), about a third as loud as before.
  - The Ambient slider in Settings still works on top of this.
- DevTools: `--ui=photo` opens the close-up, for screenshots.

### Tested
- `test_suzene_story` has 5 new checks:
  - the close-up opens and pauses the game;
  - it uses the large photo;
  - the memory waits until it closes;
  - the game resumes after closing;
  - the photo opens up close every time.
- All 14 headless tests pass.
- Screenshot: `screenshots/family_photo_closeup.png`.

---

## 2026-12-13 · Shorter counter, anime-style café, faces in the family photo

Requested: "reduce Suzanne's table size a bit", "in the photo album make the faces", and "the café decoration is still not anime type". For the anime look you chose **the anime art style** (restyle what's there), not new anime props.

### Changed
- **Suzanne's counter is shorter.**
  - It now ends at x 930 instead of 1110 (`CafeLayout.COUNTER_RIGHT`).
  - The floor in front of the window starts right after it, and the 4 tables spread over the wider floor.
  - The props were re-spaced, and the cup stack is gone.
  - Suzanne now stands behind the low pastry tray (x 700), so nothing tall covers her.
  - The kettle's spout now reaches over the dripper.
  - The action buttons are narrower (124 px) to fit along the shorter counter front.
  - Counter decorations saved further right are shown at the counter's end (`decor_spawner._shown_pos`); the save itself is not changed.
- **Anime art style** (all code, cheap on the iGPU):
  - `shaders/anime_look.gdshader` adds soft cel-shading, thin warm-brown outlines where shapes meet, and a warmer, brighter, more saturated grade.
    - It is applied to the background layers (the `AnimeLook` full-screen pass after `SillDecor`) and to the counter (the `CounterGroup` CanvasGroup, which also outlines its silhouette).
    - Inside the window panes it draws fewer lines and no cel bands.
    - Characters are not filtered.
  - The day sky is a clear anime blue, and big cel-shaded cumulus clouds appear on clear days; they fade out in grey weather and at night.
  - Street trees are green by day.
  - `LightSparkles` adds four-pointed star glints on the pendant bulbs, little stars that blink among the fairy lights, and dust motes drifting through the lamplight. They are stronger in the evening.
- **The family photo has faces.**
  - It is a temporary painted photo (`tools/paint_family_photo.py`, using the same painter as the cast): Mum and Dad in aprons, sixteen-year-old Suzanne in front squinting at the camera, opening-day bunting, the café door, and Dad's blurry thumb in the corner.
  - It is 150 × 190, in a cel-shaded wooden frame.
  - It is listed in `assets/props/generated_art.json`; `check_art` reports it as "temporary painted", and `import_art` replaces it with real art (the prop box is now 150 × 190).
- `ART_ASSETS.md` is updated: the counter position, floor line, the anime look and how to tune it, and the tables (the old `TableA`/`ChairLeft` rows were stale).

### Tested
- All 14 headless tests pass.
- `check_art` lists `family_photo.png` as temporary painted.
- Performance, heavy rain at night with 6+ guests (editor build, vsync off): **50.5 fps** average. The same scene with the filter off ran at 54–55 fps, so the anime look costs about 4 fps.
- Screenshots are in `screenshots/`: `cafe_anime_day.png`, `cafe_anime_rain.png` and `family_photo.png`.

---

## 2026-12-13 · Smaller tables, an open floor, guests walk in side view

Requested: "the cafe still looks the same; reduce the table size a bit so the café feels bigger; guests walk in side view too."

### Changed
- **The action buttons moved** from a column over the right side of the window to **a row along the counter front**, bottom left.
  - They are now narrower: 144 px wide instead of 236.
  - This uncovers the whole floor in front of the window, about 50 % more visible floor than before.
  - The FPS and control hint moved up to sit above the row.
- **Tables are smaller and spread out** across that floor (`CafeLayout.TABLES`).
  - The back row is now drawn at 60 % size (was 80 %) and the front row at 76 % (was 100 %).
  - The table tops are smaller too: 58×11 instead of 74×14 at full size.
  - Seated guests scale down with their row, so the room reads deeper and roomier.
- **Guests walk in side view.**
  - Every guest except Suzanne now has an 8-frame profile walk cycle (`walk_0…walk_7.png`, 13 frames per second).
  - The cycle is mirrored when they walk left.
  - Walkers are drawn at 80 % size (`WALK_SCALE`).
  - Guests stay in profile while they fade into a seat or stand up, so they no longer flash to the front-facing pose.
- **The walk cycles are temporary painted art**, made by `tools/paint_characters.py` (`side_walk_sprite`).
  - They are listed in each character's `generated_art.json`.
  - Real art dropped into `art_inbox/` replaces them.
- **DevTools:** `--walk-in=mei,theo` sends guests walking in, for checking the walk cycle.

### Tested
- All 14 headless tests pass.
- `test_couples` now checks that every seat lies between the counter and the window edge, instead of left of the old button column.
- I looked at screenshots with couples seated and guests mid-walk. They were saved in `screenshots/`, then replaced by the next entry's screenshots after the counter was shortened.

---

## 2026-12-13 · A deeper café, couples in side view, Suzanne's brown hair

Requested: a bigger or different café, couples (young and old) sitting face to face in side view, Suzanne with brown hair, and a more anime-like café. You chose **one screen with a new layout** and **visiting couples without story chapters**.

### Changed
- **Café floor** (`CafeLayout`):
  - The window bench is gone, and the floor is deeper: the wall now meets the floor at y = 836 instead of 880.
  - It holds **4 two-person tables in two rows**: the back row is drawn at 80 % size against the rainy window, the front row at full size.
  - That makes **8 seats** (was 4), plus any chairs placed while decorating.
  - Every seat is left of the HUD buttons. *(Superseded: see "Smaller tables, an open floor".)*
  - Seats are built by `CafeLayout.get_seats()`; `CafeLayout.SEATS` is gone.
- **Guests at these tables sit in profile, facing each other.**
  - They are scaled by the row's depth and the right-hand guest is mirrored.
  - Their order shows as a cup (and a plate) on the table, via `CafeTables.set_cup()`.
- **Mochi** now sleeps on the window sill.
- **Suzanne's hair** is now warm brown (#7A4B30) in `suzene.json` and the art brief, and she was repainted.
- `tools/test_decor.gd` counts seats from the layout. `tools/test_story.gd` lets couples have no chapters.

### Added
- **`scripts/cafe/cafe_tables.gd`**: anime-style tables and side-facing chairs drawn in code.
  - Warm-brown outlines, soft shading and a shine of window light on the table tops, with a little vase or candle on each table.
  - They are added to the y-sorted floor layer, so the back row hides behind the front tables.
- **Glossy floor**: soft reflections of the three window panes and pools of lamplight on the wood (`cafe_interior.gd`).
- **Two visiting couples** in `customers.json`:
  - **Mei & Kai** (young, Fri–Sun from day 2) and **June & Harold Bell** (married 49 years, Tue/Thu/Sat from day 4);
  - each has their own lines, small talk and `couple_talk` exchanges.
  - `CustomerManager`: a couple comes in together and needs a whole free table. Each orders and pays separately. Whoever finishes first waits at the table, and they leave together.
  - The lead now and then starts a little two-line conversation in speech bubbles.
  - Their journal page says they have no story to tell.
- **Side-view painting** in `tools/paint_characters.py`: `seated_side` (+ blink, happy) for every guest, and full sets for the four new guests (`--side-only` paints just the side poses).
- `CharacterSprite.side` and the `seated_side*.png` files in the art checklist.
- DevTools: `--couples=mei,june` and `--serve-all`.
- **`tools/test_couples.gd`** (new, 22 checks):
  - the layout and both couples;
  - a shared table, facing each other, side-view art and depth scale;
  - cups on the table, the couple's chat;
  - the first to finish waits, they leave together, and the cups are cleared.

### Temporary
- Tables, chairs and the floor are still **code-drawn placeholder art**. They're closer to an anime look now, but they aren't painted backgrounds.
- The side-view characters are painted by code like the other temporary art. They have no walk cycle: guests still walk in front-facing.

### Tested
- All 14 headless tests pass (13 old + `test_couples`), with no script errors.
- Exported exe: 123.3 MB. 72 FPS average in heavy rain with two couples and more guests.
- Screenshots from the exe in `screenshots/`:
  - `cafe_couples.png`: both couples face to face with cups, a speech bubble, the back row against the window;
  - `cafe_couples_closeup.png`;
  - `title_screen.png`: the same layout, with the new tables in the backdrop.

---

## 2026-12-13 · Faces for the whole cast (temporary painted art)

### Added
- **`tools/paint_characters.py`** paints every character in a simplified version of the soft anime style: a gentle face, small dark eyes with a soft highlight, blush, thin warm-brown lines and soft shading with a faint brush texture.
  - **Dialogue portraits (800×1000)** for every expression the stories use: Suzanne's 11 (neutral, gentle smile, happy, laughing, sad, worried, surprised, embarrassed, thoughtful, nostalgic, tired) and each guest's 6 (neutral, happy, sad, surprised, thoughtful, embarrassed).
  - Every portrait also has a **blink frame** and a **talk frame** (mouth open), so faces blink and talk while text types. Laughing has no blink frame because her eyes are already closed.
  - **Café sprites (600×900):** standing, plus a blink frame and a happy face. Guests also get seated poses (chair and the lower window bench).
  - Each character keeps their identifying details from the brief:
    - Suzanne: her mother's brass hairpins, her father's watch, freckles, the olive apron;
    - Mika: gold hair clip and rose scarf;
    - Daniel: rectangular glasses, loosened tie and greying temples;
    - Sora: hoodie and earbuds;
    - Eleanor: round glasses on a chain and a brooch;
    - Ren: low ponytail and bandana;
    - Yuna: scrubs, cardigan and lanyard;
    - Walter: round glasses, moustache and waistcoat;
    - Hana: blunt fringe and blazer;
    - Theo: messy hair and mustard scarf.
- `generated_art.json` in each character folder lists the painted files.

### Changed
- `tools/import_art.py`:
  - replaces painted files without `--force`;
  - when a character's first real portrait or sprite arrives, removes their other painted ones of the same kind, so the two styles never mix.
- `tools/check_art.gd` reports painted files as **temporary painted**, not as finished art.
- README, ART_ASSETS.md and CHARACTER_ART_BRIEF.md describe the temporary art.

### Temporary
- **All of this is placeholder art drawn by code, not the final illustrations.** The faces are deliberately simple and front-facing, and the sprites have no walk cycle. The final art still comes from the prompts in `CHARACTER_ART_BRIEF.md` §4.
- The title screen is unchanged, except that Suzanne behind the counter in its backdrop now has her painted face.

### Tested
- 245 painted files: Suzanne 36, each guest 27. In game they're imported as lossy WebP, so the exe grew only from 102.4 MB to 116.5 MB.
- `check_art`: every character reports "temporary painted", and none are counted as final art.
- The `import_art` test in a scratch folder: a real portrait replaced the painted one without `--force` and removed that character's other painted portraits. The painted sprite was kept.
- All 13 headless tests pass, with no script errors.
- Screenshots taken from the exported exe, saved in `screenshots/`:
  - guests seated with faces;
  - Walter's dialogue portrait (happy, moustache, glasses);
  - Suzanne's portrait in her "photo" scene;
  - Mika's embarrassed portrait.

---

## 2026-12-12 · Art pipeline: new style and an image importer

### Changed
- **Art style** in `CHARACTER_ART_BRIEF.md` / `ART_ASSETS.md`: from glossy cel-shaded anime to the **soft, painterly look** of your reference picture (gentle simple faces, thin warm-brown lines, painted shading, lamplight and rainy-window light).
- **New prompts**: a new style sentence, a background sentence (flat green, so the importer can cut figures out), guest full-body, seated and expression-sheet prompts, blink frames, and the title art.

### Added
- **`tools/import_art.py`**: drop images into `art_inbox/` as `<who>__<what>.png` and run it.
  - It removes a plain background, including enclosed gaps when the background is green, and cleans soft edges and green fringes.
  - It places each figure on the game's canvas at its anchor: 600×900 sprites with feet at (300, 860), 800×1000 portraits.
  - It cuts expression sheets into portraits with one shared scale, and lines up blink and talk frames exactly with their base picture.
  - It also handles the 1920×1080 title art and props, and writes previews over the placement guides.
  - It never overwrites existing art without `--force`, and backs the old file up when it does. It warns when a picture had to be enlarged a lot.
- `art_inbox/` has a `.gdignore`, so Godot never imports the raw source images.

### Tested
- On synthetic test images in a scratch folder (the project's assets were not touched):
  - a green-screen full body with a gap between arm and body, plus its blink frame: lined up exactly, only the eyes differ;
  - a white-background expression sheet with cream clothing: 6 portraits, clothing kept;
  - a grey-background portrait, a prop that was already transparent, and a badly named file (skipped);
  - your reference picture as title art (works, with an "enlarged 2.5×, will look soft" warning).
- Feet landed at y = 862 (target 860), the head top at 167 (target 170), portraits at y = 140; no green fringe left.
- Bug found while testing and fixed: Pillow's flood fill silently does nothing on an image made directly from a numpy array, so white and grey backgrounds weren't removed. The importer now copies the image first.

---

## 2026-12-12 · Milestone 9: Progression and polish

### Added: more guests and more story (6 chapters)
The six original guests stay, and two concepts from the master prompt join them:
- **Hana Mori (26)**, the young office worker, from day 3. A copywriter who has forgotten how to take a break.
  - *Five Minutes*, *Something Creamy* and *Lunch Break*.
  - Her last chapter lets Suzanne say whether the café is her parents' dream or her own (flag `suzene_chose_cafe`).
  - Gift: *Hana's Paper Cranes* (wall).
- **Theo Marsh (28)**, the heartbroken customer, from day 5. He keeps ordering his ex-partner's drinks.
  - *The Wrong Order*, *Unsent* and *His Own Cup*.
  - After his story he really does start ordering hot chocolate (new `"favorites_after"` in `customers.json`).
  - Gift: *Theo's Secondhand Books* (counter or shelf).
- New guest field `"first_day"`: a guest only starts visiting from that day.
- The roster is now 9 guests and 27 chapters.

### Added: special days (`CafeEvents` autoload, `data/events/events.json`)

| Special day | When | Effect |
|---|---|---|
| *Saturday Market* | Saturdays from day 5 | busier, +$1 tips, pastries featured |
| *Slow Sunday* | Sundays from day 6 | fewer guests, much more patient, +$1 tips |
| *Storm Shelter* | heavy rain from day 3 (also when a storm rolls in mid-day) | patient guests, warm drinks featured with a tip bonus |
| *First Snow* | the first snowy day, once | cocoa and chai featured |
| *Opening Day* | day 14, once: the café's anniversary | +$2 tips |

- On a special day Suzanne says a line, a toast explains the day, the day summary names it, and her diary gets a line about it.
- Saved in a new `"events"` save section (today's event and the one-time history).

### Added: recipes
- **Chai Latte** ($5): steeping mini-game, then steamed milk. Rainy and snowy favourite.
- **Cinnamon Roll** ($4): oven mini-game, drawn with icing.
- Two new ingredients. 21 recipes in all: 17 on the menu and 4 family recipes.

### Polish
- **Announcements queue** instead of wiping each other out (`hud.queue_toast`): new day, special day, new furniture.
- Economy review: recipe margins run $1.40–$4.00.
  - Chai's spice mix was made a little dearer, so it isn't the best buy on the menu.
  - A day takes about 14 real minutes and nets roughly $100–130, enough to buy something new most days.
- Docs updated: README (how to play, autoloads, layers, tests, milestones), ITCH_IO.md (new description and content notes), CHARACTER_ART_BRIEF.md (Walter, Hana, Theo, Mochi), ART_ASSETS.md (props, foods, music).
- `check_art.gd` now also lists the props.
- Credits say the story text is an AI first draft and the music is synthesised.
- Dev options `--event=<id>` and `--ui=credits`.
- Version 0.2.0.

### Fixed
- `test_economy` expected exactly 15 recipes. It now checks 21, including the 4 family recipes. (It had been out of date since the family recipes were added in Milestone 6.)

### Tested
- New `tools/test_progression.gd`: PASS. It checks:
  - when Hana and Theo start visiting;
  - Theo's change of taste after his story;
  - both gifts are given and draw;
  - the new recipes' mini-games;
  - every special day's conditions, priority and once-only rule, plus a mid-day storm and the effects;
  - featured pastries ordered more often on market day (117 vs 60 of 200);
  - the diary line;
  - a save file written to disk and loaded back;
  - queued toasts.
- **Full suite: all 13 test scripts pass**, with no script errors. Includes `test_save_load`, `test_decor` and `test_m7`, which hadn't been re-run since Milestone 2.
- Windows export: `build/windows/BetweenSips.exe` (102 MB). It starts cleanly, and a café screenshot was taken from the exported release build.

### Temporary
- Hana, Theo and their gifts use code-drawn placeholders like everyone else. Their design sheets are in `CHARACTER_ART_BRIEF.md`.
- **All new story text** (Hana, Theo, special days, Mochi lines) is an AI first draft.

---

## 2026-12-12 · Milestone 8: Atmosphere

Already in place from the previous plan: the day clock, five weathers that blend smoothly, rain and snow over the window, drops on the glass, lightning and thunder, lamp glow and flicker, steam, rain and café ambience. This milestone adds life and music on top.

### Added
- **People passing outside** (`scripts/cafe/street_life.gd`)
  - Soft silhouettes walk past the window in both directions, tinted by the light outside.
  - Umbrellas in rain (in seven muted colours), lowered when the rain stops. Hats and scarves in snow, a bag now and then.
  - Fewer people at night and in heavy rain; at most four at once. They also appear on the title screen.
- **Sunbeams** (`cafe_lighting.gd`): soft shafts of light through each window pane on clear days.
  - Golden and strongest around 7:30 and 17:30, faint at noon, none at night or in rain.
  - They slant one way in the morning and the other in the afternoon, following the sun.
- The fairy lights twinkle, each bulb at its own pace.
- **Mochi, the café cat** (`scripts/cafe/cafe_cat.gd`), now her own animated node:
  - she breathes, flicks her tail, twitches an ear, and little "z"s drift up while she sleeps;
  - clicking her makes her lift her head with a sleepy "mrrp", a heart floats up, and Suzanne says one of six new lines (`"mochi"` / `"mochi_rain"` in `suzene.json`);
  - she moved to the middle of the window bench, where the HUD buttons no longer cover her.
- **Music that follows the day.** Three new original loops, synthesised by `tools/make_audio.py`:
  - *Morning* (light piano): sunny mornings until 11:00;
  - *Evening* (slow electric piano): from 18:30, and on rainy or snowy days;
  - *Memory theme* (music box): plays during Suzanne's memories, then the café music fades back.

  The existing lo-fi loop plays in the afternoon. Changes crossfade over 3–4 s.
- `make_audio.py` can now write only chosen files (`python tools/make_audio.py cafe_morning ...`), so existing sounds are never regenerated by accident. The new sounds come last in the script, so a full run leaves every older file unchanged.
- New sound: `cat_mrrp`. Dev option `--mochi`.

### Tested
- New `tools/test_atmosphere.gd`: PASS. It checks:
  - the music choice for morning, afternoon, rain, snow and evening, in the café and when the weather changes;
  - the memory theme during a memory, and the café music after it;
  - passers-by walking, leaving the view, carrying umbrellas in rain and dressing warmly in snow;
  - sunbeam strength at golden hour, noon, in rain and at night;
  - Mochi waking, Suzanne answering with a Mochi line, and Mochi falling back asleep.
- Screenshots: sunny 8:00, golden 17:15, rainy 19:30, snowy 13:00, Mochi awake, and the title screen.
- Performance: **79 FPS on average** in heavy rain with three guests on the target laptop (Ryzen 5 5625U, Vega iGPU), the same as before.

### Temporary
- **Passers-by and Mochi are code-drawn placeholders.** Painted Mochi art is picked up from `assets/props/mochi.png` and `mochi_awake.png`.
- **The music** is synthesised, original and free to ship, but simple. Drop an `.ogg` with the same name into `assets/audio/music/` to replace any track.

---

## 2026-12-12 · Milestone 7: Café customization

The furniture shop, free placement, wallpaper/floor/curtain styles and upgrades already existed (previous plan). This milestone ties them to the new story and progress.

### Added
- **Unlockable furniture.** A piece can have `"requires"` in `data/furniture/furniture.json`, which accepts any of: `flag`, `day`, `reputation`, `stage` (Suzanne's memories faced).
  - `DecorState.is_item_unlocked(item)`; `buy_item` refuses locked pieces.
  - Locked cards in the shop hide the preview and show a short hint such as "Unlocks on day 4."
  - When something unlocks, a toast says "New in the Decorate shop: ..." once, after the morning scene or after one of Suzanne's memories. Which unlocks were already announced is saved.
- **Five new pieces**, all drawn in code like the rest of the furniture:
  - *Mum's Herb Pots* (after the recipe book memory);
  - *Opening-Day Bunting* (after the photo memory);
  - *Dad's Brass Desk Lamp*, with a warm glow (after the watch memory);
  - *Umbrella Stand* (day 4);
  - *Specials Easel*, which shows today's special (2 stars).
- New shop category **Little Extras**.
- **Two upgrades for the new mini-games**:
  - *Steady Milk Pitcher* ($80): more forgiving latte art;
  - *Brass Tea Timer* ($60): a wider steeping window and a chime at the right moment.
- Dev option `--demo-decor=extras` places the new pieces; `--tab=<id>` also works in the Decorate shop.

### Fixed
- The shop strip was 300 px high, and cards were taller than that, so their bottom edges were cut off. It is now 340 px high, and locked cards show their hint in place of the charm line.

### Tested
- New `tools/test_customization.gd`: PASS. It checks:
  - locked pieces start locked, can't be bought and explain themselves;
  - unlocking by flag, day and reputation;
  - each unlock is announced once, and that survives a save;
  - buying after unlocking;
  - both upgrades change their mini-game (latte art hit distance, tea window);
  - the new pieces build without errors, and the Decorate shop opens with them.
- `test_decor`, `test_m7` (older decoration tests): PASS.
- Screenshots: the Plants, Little Extras and Upgrades tabs, and the café with the new pieces placed.

### Temporary
- All five new pieces and the tea tin are **code-drawn placeholders**, like the existing furniture. Painted versions can replace them through the same `assets/furniture/` override as the other pieces.

---

## 2026-12-12 · Milestone 6: Suzanne's story and journal

### Added
- **`SuzeneStory` autoload** (`scripts/autoload/suzene_story.gd`): Suzanne's events, memories, stage and diary; saved in a new `"suzene"` save section.
  - The content lives in `data/suzene/story.json`, built and checked by `tools/make_suzene_story.py`.
- **Six scenes of her story**, each with its own trigger and conditions:
  1. *The First Morning*: day 2, before opening (not a memory).
  2. *Honey, Not Sugar*: day 3 and 5 guests served. She opens her parents' recipe book.
  3. *Hold It... Hold It...*: clicking the family photo.
  4. *Four Minutes Fast*: after closing, once 20 guests have been served and the book has been read. Her father's watch.
  5. *Expecting Good News*: a guest has become a Friend and 2 memories are faced. Her mother's hairpins.
  6. *For When Suzy Takes Over*: day 10 and 4 memories faced. A letter from her parents.
- **Flashbacks**
  - Memories tint the café a warm sepia (`dialogue.set_memory_mode`).
  - Mum and Dad speak as voices in warm quotes. They have no portrait, so no art is needed for them.
  - Day-start scenes pause the clock before opening.
- **Parents' recipe book: four family recipes** that can't be bought, only found through her story:
  - *Mum's Honey Latte* (tulip latte art);
  - *Dad's Rainy-Day Cocoa*;
  - *Mum's Lemon Drizzle* (new ingredient and cake drawing);
  - *Sit-a-While Tea*, Suzanne's own recipe, created after the letter.

  They have a "Family" tab in the Recipe Book, where locked pages stay folded, and short names for the chalkboard. New ingredients: Honey, Lemon Drizzle Cake.
- **Environmental storytelling** (`scripts/cafe/keepsake.gd`)
  - Two clickable keepsakes: the family photo on the brick wall (glows until she looks at it) and the recipe book on the shelf.
  - The first photo click plays its memory. Later clicks give a thought that changes with her stage, and the book opens the Family recipes.
- **Her development (stage 0–4 = memories faced)** changes:
  - her morning thought (a speech bubble when the café opens);
  - the closing line of her diary;
  - her keepsake thoughts;
  - the description on her journal page.
- **Suzanne's journal**
  - Every night she writes an entry from the day's weather, guests, the stories she heard and any memories. It opens the "Closing Time" summary.
  - The Journal has a **Suzanne** page: her state, memories faced, memory cards, and every diary entry.
- Overlay panels: `select_tab(id)`.
- Dev option `--suzene-event=<id>`.

### Fixed (bug found while testing)
- **The dialogue box could hide a new conversation.**
  - Cause: closing fades out over 0.25 s and then hides the box. A conversation started during that fade (e.g. a memory right after a morning scene) was hidden while the game waited for it: a softlock.
  - Fix: the fade is now cancelled when a new conversation starts, and `is_open()` no longer counts a fading box as open.

### Tested
- New `tools/test_suzene_story.gd`: PASS. It checks:
  - every event's trigger and conditions in order, rewards and stages;
  - the diary, including one entry per day;
  - the save round-trip;
  - in the café: the morning scene pausing the clock, the photo memory with tint and voices, the keepsake thought, the Family tab, the diary in the day summary and the journal page.
- `test_dialogue`, `test_walter`, `test_service`, `test_story`: PASS.

### Temporary
- **Photo and recipe book** are code-drawn placeholders. Painted versions are picked up automatically from `assets/props/family_photo.png` / `recipe_book.png`.
- **Mum and Dad** have no art by design (voices only).
- **All of Suzanne's story text** is written by Claude (AI) as a first draft for you to rewrite.

---

## 2026-12-12 · Milestone 5: First complete customer story (hybrid loop)

### Added: Walter Greene (76), the Sunday guest
- A retired clockmaker who orders two cups of tea: the second is for Margaret, his late wife.
- He only comes on Sundays: `"visit_days": ["Sun"]` in `customers.json`, with a 4× arrival weight on those days. He always orders his tea (`"favorite_chance": 1.0`).
- Three chapters written in `tools/make_stories.py`, each opening on its own after he is served (`auto_start`):
  - **Two Cups:** three responses (ask about her / silently keep her cup warm / tell him about your mum's cup for your dad). Each one changes his reaction.
  - **The Crossword:** opens differently depending on last Sunday's choice. If Suzanne mentioned her mum, Walter asks about her parents, and she admits they died and that the café was their dream (flag `suzene_told_walter`, used in M6).
  - **One Cup:** he orders a single cup and gives Suzanne **Margaret's Tea Tin**, a new placeable gift item drawn in code.

### The loop, step by step
1. Walter enters (Sunday) and Suzanne greets him.
2. He orders tea and Suzanne replies.
3. The tea is brewed with the steeping mini-game.
4. It is served by clicking the ticket.
5. He speaks up by himself after 2.5 s.
6. The visual novel box opens.
7. You pick a response.
8. He reacts, and friendship rises with a heart.
9. The flag, journal note and friendship are saved.
10. Next Sunday's chapter opens on a different line because of that choice.

### Fixed (pre-existing bug)
- Clicking a guest with the pink chat bubble did nothing: the click handler had no case for guests enjoying their order, so stories could only be started by dev tools and tests.
- Clicking now starts their story, and clicking a guest without a story gives a line of small talk (the small-talk data already existed but was unused).

### Tested
- New `tools/test_walter.gd` plays the whole loop twice with a real save to slot 3 and a load in between: PASS. It checks:
  - no Monday visits, and no chapter on Saturday;
  - the auto-started conversation;
  - the choice flag, journal note and friendship;
  - Walter's reaction;
  - progress restored after loading;
  - the second Sunday opening on the remembered branch.

---

## 2026-12-12 · Milestone 4: Visual novel system

Already existed and kept: the dialogue box with name tag, typewriter text, portraits (with expression crossfade and talking flag), choices, branching on flags, journal notes, friendship and chapter rewards.

### Added
- **Conversation log:** a Log button (or mouse wheel up) shows everything said this session, including your chosen answers.
- **Auto mode:** lines continue by themselves.
- **Text speed setting** (Slow / Normal / Fast / Instant), saved in `settings.cfg` and shown in the Settings panel.
- **Relationship feedback**
  - Choices can carry `"friendship"`: the guest grows closer and a small heart floats from the name tag. By default, every choice that sets a flag (the ones a guest remembers) counts +0.5.
  - Bond names (New face / Acquaintance / Regular / Friend / Close friend) appear in the journal.
  - Journal hearts now map the 0–10 friendship scale to 5 hearts.
- **Story data structure**
  - Chapter conditions: `weekday`, `min_day`, `min_friendship`, `weather`, `not_flags`.
  - Nodes: `set_flag`; branches: `not_flag`; chapter `auto_start`.
  - The builder checks Suzanne's 11 expressions on "you" lines.
  - Documented in `story_runner.gd`.
- `GameState.get_weekday_name()`.
- Dev option `--open-log`.

### Tested
- New `tools/test_dialogue.gd`: PASS. It checks:
  - text speed, history, the log panel and auto mode;
  - choices in the history, hearts and bond names;
  - every chapter condition;
  - clicking a chat bubble.

---

## 2026-12-12 · Milestone 3: Coffee and recipe system

Already existed and kept: 15 recipes (coffee, tea, snacks), ingredient inventory and restocking, the recipe book with unlocks, step-by-step preparation with the right tool, the timing meter (espresso shot, steamed milk, cake slicing) and serving.

### Added: new preparation mini-games (popup over the Brew station)
- **Latte art** (`scripts/minigames/latte_art_game.gd`)
  - Hold the mouse and trace a dotted pattern on the coffee to pour milk.
  - Patterns: heart (Latte) and rosetta leaf (Matcha Latte); a tulip pattern is ready for later recipes.
  - The score is coverage minus spill. A careful trace is "perfect" (tip bonus), a wobbly one is still a fine drink.
- **Tea steeping** (`scripts/minigames/watch_game.gd`, tea mode)
  - A glass teapot darkens minute by minute; lift the leaves inside the golden band.
  - Each tea has its own time in `recipes.json` (`steep_minutes`: Black Tea 4.0, Green Tea 2.5). Too early means light, too late means strong; both are still served.
- **Oven** (same script, oven mode): croissants and muffins warm from pale to golden to toasty; take them out when golden.
- Recipe data: new step type `latte_art`; the `steep` step became type `steep` and the `warm` step type `bake`; `visual.art_pattern`, `steep_minutes`, `steep_window`.
- The recipe book shows steep times and latte art patterns. The step list marks mini-game steps.
- Dev option `--minigame=latte_art|leaf|steep|bake` for screenshots.

### Tested
- New `tools/test_minigames.gd`: PASS. It checks:
  - scoring for all three patterns, and that a random scribble is not perfect;
  - tea early / on time / late, and the oven;
  - an auto-stop if forgotten;
  - a latte, a tea and a croissant made at the station through the popups.
- `test_service` (now passes through the mini-games) and `test_economy`: PASS.
- About 80 FPS while a mini-game runs.

### Temporary
- Cup, teapot and oven are drawn in code (placeholders for painted art).

---

## 2026-12-12 · Milestone 2: Basic café interaction

Builds on the existing service loop (guests arrive, sit, order, wait, enjoy, pay, leave), which already worked.

### Added
- **Suzanne takes part in service** (`suzene_behind_counter.gd`)
  - Arrival: a speech bubble welcomes the guest. The line depends on whether it's their first visit, they're a returning guest or a regular, and on rain or snow.
  - Order: she answers in the dialogue box with her portrait ("A latte, coming right up."). Regulars ordering a favourite get "Your usual?"
  - Serving: an "Enjoy!" bubble.
  - Payment: a goodbye bubble (rain / late-night variants) and a happy expression.
  - All her lines live in `data/characters/suzene.json` → `lines`, editable without code (`Protagonist.line()`).
- **Clickable order tickets** (HUD, top left)
  - Click a ticket to open the Brew station on that order, or to serve it when it's ready.
  - Each ticket has a patience bar. It shrinks after a long wait, which only lowers the tip; guests never leave upset.
- New CustomerManager signals `customer_arrived` and `order_served`; `serve_order(order)`; `BrewStation.open_for_order(order)`.
- Dev option `--suzene-say`.

### Tested
- `test_service` now also checks Suzanne's greeting, her order reply, serving by ticket and her goodbye: PASS.
- Screenshot: bubble above Suzanne, ticket with patience bar.

### Temporary
- Bubbles and tickets are code-drawn UI (final style may get painted frames).

---

## 2026-12-12 · Milestone 1: Foundation and visual identity

### Added
- **Suzanne as the protagonist**
  - `data/characters/suzene.json`: profile (age 24, personality, colour palette).
  - `scripts/characters/protagonist.gd`: `Protagonist.get_profile()` and `get_display_name()`.
  - `assets/characters/suzene/character.json`: her 11 expressions (neutral, gentle_smile, happy, sad, surprised, embarrassed, worried, thoughtful, nostalgic, tired, laughing).
- **Suzanne in the café**
  - `scripts/cafe/suzene_behind_counter.gd`: she stands behind the counter with a gentle smile.
  - `react(expression, seconds)` makes her smile happily for a few seconds whenever a guest pays.
  - In debug builds a small label marks her as a placeholder.
- **New opening scene** (`scripts/cafe/cafe.gd`): a 7-line intro with Suzanne speaking. She has expression tags, a portrait and a name tag. The intro hints at her mother, her parents' recipe book and her hesitation.
- **"You" lines in the old stories** now show as Suzanne: her name, portrait and expressions (`story_runner.gd`).
- **Title key-art slot**: if `assets/cg/title_suzene.png` exists, the main menu shows it full-screen behind the menu (`main_menu.gd`). The folder `assets/cg/` was created for CG illustrations.
- **Art workflow**
  - `CHARACTER_ART_BRIEF.md`: Suzanne's design reference (hair, eyes, freckles, outfit, her father's watch, her mother's hairpins) and ready-to-use image prompts.
  - `tools/check_art.gd` now lists Suzanne and the title CG.

### Changed
- Main menu: "Exit" became "Quit".
- README intro: now about Suzanne.

### Temporary / placeholder
- **All character art.** Suzanne is a faceless silhouette, and her portrait is a grey placeholder with a caption "Portrait needed: …".
- **Café background, furniture and UI art** are code-drawn placeholders.
- **No title key art yet.** The menu falls back to the blurred café.
- **Fonts** are Windows system fonts.

### Tested
- All 6 headless tests pass (service, economy, story, save/load, decor, m7).
- Screenshots checked: main menu, café, intro with Suzanne's name tag.
- Art checklist: 0 of 99 illustrations in place (Suzanne needs 13 required images).
