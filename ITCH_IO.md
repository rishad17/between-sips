# itch.io page: draft and upload checklist

## Page fields
- **Title:** Between Sips
- **Short description / tagline:** Every cup has a story. Every person has a reason.
- **Classification:** Game · **Kind:** HTML (plays in the browser) · **Release status:** In development (until final art is in)
- **Genre:** Simulation · **Tags:** cozy, cafe, anime, relaxing, story-rich, slice-of-life, management, wholesome, singleplayer, atmospheric
- **Platform:** HTML5 (best on a computer) · **Input:** Mouse, Keyboard
- **AI Disclosure:** Yes - graphics, sound, text & dialogue, and code were made with AI help
- **Embed:** 1280 × 720, Fullscreen button on, Mobile friendly off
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
> - A relaxed economy: no game over and no angry customers. Miss a mini-game and a guest may be a little disappointed, that's all
> - Original music, rain ambience and café sounds with separate volume sliders
> - Multiple save slots and autosave
>
> Best played on a computer, with sound on. It runs slowly on many phones.
>
> **This is an early version, and I'd love your feedback**
> 1. Where did you get bored or confused?
> 2. Which character do you remember?
> 3. Would you keep playing? Why, or why not?
>
> **Made with AI help:** the code, the code-drawn art, the generated music and sounds, and the first draft of the story were created with generative AI. The current art is a placeholder.

## Upload checklist (browser version)
1. Export the Web preset, then run `python tools/make_itch_zip.py`. It writes `build/itch/BetweenSips_Web.zip` without the Vercel visitor log.
2. Upload the zip, tick **This file will be played in the browser**, and set the fields above.
3. Cover and screenshots are in `build/itch/`. Retake them when the final art is in.
4. Content notes: grief and bereavement (the death of a parent, a spouse), heartbreak, loneliness and career burnout, all handled gently; no violence.
5. Test the page while it is still a draft: sound, fullscreen, save, reload, Continue.
6. Credits: list the artists and composer once final assets arrive.
7. Windows download (optional): re-export first, since the last exe is older than the current game, then zip `build/windows`.
