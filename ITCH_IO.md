# itch.io page: draft and upload checklist

## Page fields
- **Title:** Between Sips
- **Short description / tagline:** Every cup has a story. Every person has a reason.
- **Classification:** Game · **Kind:** Downloadable · **Release status:** In development (until final art is in)
- **Genre:** Simulation · **Tags:** cozy, cafe, anime, relaxing, story-rich, slice-of-life, management, wholesome, singleplayer, atmospheric
- **Platform:** Windows · **Input:** Mouse, Keyboard
- **Average session:** A few hours · **Languages:** English
- **Pricing:** your choice. "No payments" or "Name your own price" suits a demo.

## Description (paste into the page)

> *Every cup has a story. Every person has a reason.*
>
> Rain writes slow letters on the tall windows of a small café on a city street. Suzanne makes the coffee. Her guests bring the stories.
>
> **Between Sips** is a cozy café game about grief, healing and the quiet moments between orders. Suzanne, 24, runs the little café her late parents always dreamed of. Brew espresso, pour latte art, steep tea and warm pastries for a small cast of regulars: an illustrator chasing a dream, a widower who still orders two cups every afternoon, a young copywriter who has forgotten how to take a break, a heartbroken bookseller. Visit by visit, they open up about love, work, family, loneliness and loss. And slowly, through old photos, her mother's recipe book and her father's watch, Suzanne finds her way through her own grief.
>
> You can't fix everyone's life, and you don't have to. Sometimes listening is enough.
>
> **Features**
> - 21 drinks and pastries, made step by step, with gentle mini-games: latte art, tea steeping, oven timing, cake cutting - and guests who ask for it their way (extra hot, a leaf on top, a thin slice...)
> - A complete story in about 30 minutes: five days, three regulars, and an ending. Then keep the café open for six more regulars' stories (27 chapters in all)
> - Dialogue choices that guests remember, and a journal
> - Suzanne's own story: memories of her parents, family recipes to rediscover, and a diary she writes every night
> - Visual-novel style dialogue with text speed, auto mode and a conversation log
> - Decorate freely: furniture, wallpapers, floors and curtains, pieces that unlock through the story, and gifts from your guests
> - Living atmosphere: weather that changes through the day, passers-by with umbrellas, sunbeams at golden hour, a sleepy café cat, and music that follows the time of day
> - Special days: a Saturday market, storms, the first snow, the café's opening day
> - A relaxed economy: no failing, no angry customers, no timers to lose to
> - Original music, rain ambience and café sounds with separate volume sliders
> - Multiple save slots and autosave
>
> Runs well on integrated graphics (about 80 FPS on a Ryzen 5 laptop with Vega graphics).

## Upload checklist
1. Install the Godot 4.4 Windows export templates (Editor → Manage Export Templates), then export (see README → *Exporting*).
2. Test the exported `BetweenSips.exe` on its own: start a new game, play to closing time, save to a slot, quit, Load Game.
3. Zip the `build/windows` folder as `BetweenSips_Windows_v0.2.0.zip`. Upload it and tick **Windows**.
4. Cover image 630×500, screenshots at 1920×1080. `build/press/` holds placeholder-art captures. Replace them once the final art is in, so the page doesn't present placeholders as final artwork.
5. Content notes: grief and bereavement (the death of a parent, a spouse), heartbreak, loneliness and career burnout, all handled gently; no violence.
6. Credits: list the artists and composer once the final assets arrive (licences go next to the files in `assets/`). The story text is currently an AI-drafted first draft: rewrite it, or say so, before release.
7. Optional: install the itch.io app's `butler` tool for one-line updates:
   `butler push build/windows <your-account>/between-sips:windows --userversion 0.2.0`
