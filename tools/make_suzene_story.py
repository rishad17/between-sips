"""Builds data/suzene/story.json: Suzanne's own story (Milestone 6).

Suzanne lost her parents two years ago: a car accident on a rainy night. She
has never said it out loud; she finally does on the last night of the main
story ("rainy_night", day 5 = GameState.STORY_DAYS), right before their letter.
The café was their dream; she has just reopened it. The whole main story fits
into five short days (about 30 minutes). Her story is told through:
  * events     - small scenes at the start or end of a day, or when a keepsake
                 in the café is clicked. "memory" events are flashbacks (her
                 parents speak; the screen turns warm sepia).
  * diary      - phrases for the journal entry she writes each night.
  * keepsakes  - what she thinks when you click the family photo or the book.
  * stages     - how she is doing, from 0 (raw grief) to 4 (at peace). The
                 stage is the number of memories she has faced (max 4).

Run from the project folder:  python tools/make_suzene_story.py

Speakers in "lines": "s" = Suzanne (third item = expression), "n" = narration,
"mum" / "dad" = her parents (text only - they have no portrait art).
Event fields:
  trigger  : "day_start" | "day_end" | "click:photo" | "click:book"
  requires : min_day, total_served, flags (all set), memories (how many
             memories already seen), min_friends (guests at Friend or closer)
  memory   : true = a flashback (counts towards her stage)
  rewards  : unlock_recipe, ingredients {id: amount}, flag
  diary    : a line for tonight's journal entry
"""
import json
import os

SUZENE_EXPRESSIONS = ("neutral", "gentle_smile", "happy", "sad", "surprised", "embarrassed",
                      "worried", "thoughtful", "nostalgic", "tired", "laughing")

EVENTS = [
    {
        "id": "first_morning", "title": "The First Morning", "trigger": "day_start",
        "requires": {"min_day": 2}, "memory": False,
        "lines": [
            ["n", "Morning light, thin and grey. Suzanne unlocks the door and turns the sign before she can think about it."],
            ["s", "Day two. Mum would be humming by now. Dad would be pretending he wasn't listening.", "tired"],
            ["n", "On the wall by the counter, the photo of the three of them catches the light. She doesn't look at it for long."],
            ["s", "Okay. Coffee first. Feelings later.", "gentle_smile"],
        ],
        "rewards": {"flag": "seen_first_morning"},
        "diary": "I opened on my own today. My hands knew what to do even when the rest of me didn't.",
    },
    {
        "id": "recipe_book", "title": "Honey, Not Sugar", "trigger": "day_start",
        "requires": {"min_day": 3, "total_served": 3}, "memory": True,
        "lines": [
            ["n", "Before opening, Suzanne takes the old recipe book down from the shelf. The spine creaks like it has been waiting."],
            ["s", "Mum's handwriting. Dad's coffee rings. They argued about every single page in here.", "nostalgic"],
            ["mum", "Honey, not sugar. Sugar makes it sweet. Honey makes it kind."],
            ["dad", "That is not a real cooking rule."],
            ["mum", "It is in this book."],
            ["s", "...It is in this book.", "laughing"],
            ["n", "Under the recipe, in Mum's looping hand: 'For slow mornings. Pour a tulip - it makes people sit up straight.'"],
            ["s", "Mum's Honey Latte. I think I can still make it the way she did.", "gentle_smile"],
        ],
        "rewards": {"unlock_recipe": "honey_latte", "ingredients": {"honey": 8}, "flag": "read_recipe_book"},
        "diary": "I finally opened their recipe book. Honey, not sugar. I laughed out loud in an empty café.",
    },
    {
        "id": "photo", "title": "Hold It... Hold It...", "trigger": "click:photo",
        "requires": {}, "memory": True,
        "lines": [
            ["n", "The photo by the counter: Mum, Dad, and a sixteen-year-old Suzanne in an apron far too big, squinting at the camera on the café's opening day."],
            ["s", "Dad set the timer wrong. We stood there smiling for a whole minute before it went off.", "nostalgic"],
            ["dad", "Hold it... hold it... it's definitely going to go any second now."],
            ["mum", "Raymond, my face is going to stay like this."],
            ["s", "It did, a bit. That's the face I remember.", "laughing"],
            ["s", "I used to walk past this photo with my eyes on the floor. Today I looked.", "gentle_smile"],
        ],
        "rewards": {"flag": "remembered_photo"},
        "diary": "I looked at the opening-day photo properly for the first time. Dad's thumb is in the corner. Of course it is.",
    },
    {
        "id": "dads_watch", "title": "Four Minutes Fast", "trigger": "day_end",
        "requires": {"min_day": 3, "total_served": 8, "flags": ["read_recipe_book"]}, "memory": True,
        "lines": [
            ["n", "Closing up, Suzanne winds her father's watch, the way he did every night at exactly this time."],
            ["s", "It runs four minutes fast. He set it that way on purpose. 'So we're never late for anyone who's waiting.'", "thoughtful"],
            ["dad", "Four minutes early is on time. On time is late. Late is -"],
            ["mum", "- a perfectly normal human being, Raymond."],
            ["s", "I never reset it. I don't think I ever will.", "nostalgic"],
            ["n", "Taped inside the recipe book's back cover, she finds Dad's card: 'Rainy-Day Cocoa. Extra foam. Do not tell your mother how much sugar.'"],
            ["s", "...Dad.", "laughing"],
        ],
        "rewards": {"unlock_recipe": "rainy_cocoa", "flag": "remembered_watch"},
        "diary": "Wound Dad's watch tonight. Four minutes fast, always. Found his cocoa card too - he really did use that much sugar.",
    },
    {
        "id": "hairpins", "title": "Expecting Good News", "trigger": "day_start",
        "requires": {"min_day": 4, "memories": 2}, "memory": True,
        "lines": [
            ["n", "In the mirror behind the counter, Suzanne pins up her hair with her mother's two brass hairpins."],
            ["s", "Mum wore these every single day. She said a café owner should always look like she's expecting good news.", "nostalgic"],
            ["mum", "And when the good news comes, you cut it a slice of lemon drizzle. That's how it knows it's welcome."],
            ["s", "Someone told me this place feels like home now. She'd have wanted to hear that more than anything.", "gentle_smile"],
            ["s", "Lemon drizzle, then. For the good news.", "happy"],
        ],
        "rewards": {"unlock_recipe": "lemon_drizzle", "ingredients": {"lemon_cake": 6}, "flag": "remembered_hairpins"},
        "diary": "Mum's hairpins today. A friend of the café made it feel like home, and I baked her lemon drizzle for the first time in two years.",
    },
    # The last night of the main story: Suzanne says what happened, for the first time.
    {
        "id": "rainy_night", "title": "The Night It Rained", "trigger": "day_end",
        "requires": {"min_day": 5}, "memory": False,
        "lines": [
            ["n", "The last guest has gone. Rain runs down the dark windows, steady and soft."],
            ["s", "It rained exactly like this, that night. Two years ago.", "sad"],
            ["s", "They'd driven out to the coast to collect beans from a little roaster Dad had found. He was so excited. He wanted them here for the weekend.", "nostalgic"],
            ["s", "On the way home, a car came round the bend too fast. The road was wet. That's all it took.", "sad"],
            ["s", "They said it was quick. People always tell you that, as if it's supposed to help.", "tired"],
            ["s", "I was half asleep at my flat when the phone rang. I remember thinking someone had the wrong number.", "thoughtful"],
            ["n", "Hazel pads down from the window sill and curls up against Suzanne's ankle."],
            ["s", "I've never said it out loud. Not to anyone. Not even in here.", "sad"],
            ["s", "Every rainy night since, I've kept the lights on late. I think part of me was still waiting for their car to pull up outside.", "nostalgic"],
            ["s", "...They're not coming back. I know that. I can say it now.", "sad"],
            ["s", "But people still come in out of the rain. Walter. Mika. Theo. They come in wet and leave warm.", "gentle_smile"],
            ["s", "Mum always said that's what a café is for.", "gentle_smile"],
        ],
        "rewards": {"flag": "told_the_truth"},
        "diary": "I said it out loud tonight. The rain, the road, the phone call. The café didn't fall down. Neither did I.",
    },
    {
        "id": "letter", "title": "For When Suzy Takes Over", "trigger": "day_end",
        "requires": {"min_day": 5, "flags": ["told_the_truth"]}, "memory": True,
        "lines": [
            ["n", "Later, wiping down the counter, Suzanne knocks the recipe book off the shelf. An envelope slips from the back cover. Mum's handwriting: 'For when Suzy takes over.'"],
            ["s", "...They wrote this before. When everything was fine. When it was just a someday.", "surprised"],
            ["mum", "Suzy - if you're reading this, the café is yours now, and we're probably somewhere arguing about the crossword."],
            ["mum", "Don't keep it the way we kept it. Keep it the way you need it. Move the tables. Change the cups. Learn people's names."],
            ["dad", "And wind the watch. - Dad"],
            ["mum", "The last recipe isn't written down. It's the one you make when someone sits at the counter alone. You'll know it when you make it."],
            ["s", "...", "sad"],
            ["n", "Suzanne sits on the floor behind the counter for a long time. The rain keeps her company."],
            ["s", "Black tea, honey, a little milk. Steeped a bit short, so it's gentle.", "thoughtful"],
            ["s", "Sit-a-While Tea. Okay, Mum. I'll keep it the way I need it.", "gentle_smile"],
        ],
        "rewards": {"unlock_recipe": "sit_a_while", "ingredients": {"honey": 6}, "flag": "read_letter"},
        "diary": "They left me a letter. 'Keep it the way you need it.' I cried, and then I made my own recipe. I think that was the point.",
    },
]

# Opening line of each night's journal entry, by weather.
DIARY = {
    "weather": {
        "sunny": ["Sunshine all day. The café was full of long bright squares of light.", "A sunny day. Mum would have propped the door open."],
        "cloudy": ["Grey and soft outside today. Good weather for staying in.", "Clouds all day, the kind that can't decide."],
        "rainy": ["It rained, and the windows did their trick of making everything look kinder.", "Rain again. I'm starting to think the café likes it."],
        "heavy_rain": ["A proper storm today. People came in dripping and left warm.", "The rain was so loud I could barely hear the grinder."],
        "snowy": ["Snow! Everyone who came in stamped their boots and smiled.", "Snow on the sill. The café felt like the inside of a mitten."],
    },
    "guests_none": ["Nobody came in today. I sat with a cup and listened to the café hum."],
    "guests_one": ["{name} stopped by.", "Only {name} today, but that was enough."],
    "guests_many": ["{count} guests today, {names} among them.", "{count} people came in today. I'm learning how {name} likes their cup."],
    "story": ["{name} told me a little more about their life today. I wrote it down so I won't forget.", "I listened to {name} for a while. Some days that's the whole job."],
    "closing": [
        ["The café is quiet now. I keep waiting to hear Mum singing in the back.", "I turned the lights off one by one. I still say goodnight to the room."],
        ["It still hurts. But today it hurt in a softer place.", "I caught myself humming while I cleaned the milk jug."],
        ["Some of the regulars wave before they even open the door now.", "I think Dad would have liked today. He liked busy days with quiet ends."],
        ["I moved a chair today without asking anyone's permission. It felt like a small, brave thing.", "The café sounds different lately. Fuller."],
        ["I think the café is starting to feel like mine. Like ours, all three of us.", "Tomorrow I'll open the door and I won't need to take a breath first."],
    ],
}

# What Suzanne thinks when you click a keepsake, by stage (0..4), after its event.
KEEPSAKES = {
    "photo": [
        "I can't look at it for long yet.",
        "Opening day. Dad's thumb is in the corner.",
        "Mum's face really did stay like that.",
        "Hi, you two. Busy day today.",
        "I think you'd like what the café's becoming.",
    ],
    "book": [
        "Their recipe book. Not yet.",
        "Mum's handwriting. Dad's coffee rings.",
        "There are more notes in the margins than recipes.",
        "I've started adding my own notes. In pencil, for now.",
        "One day I'll add a page of my own. Maybe I already have.",
    ],
}

# Suzanne's state, shown in the journal (by stage).
STAGES = [
    "Suzanne keeps her parents' café running on muscle memory. She avoids the photo on the wall and hasn't opened their recipe book.",
    "She's begun to let the memories in, one at a time. It still hurts, but more gently.",
    "The café is starting to sound like her parents again - and a little like her.",
    "She talks about her mum and dad out loud now, sometimes even to the guests.",
    "She keeps the café the way she needs it. Her parents are part of it, not a weight on it.",
]

# A short thought when the café opens each morning (speech bubble), by stage.
MORNING = [
    ["Okay. Doors open.", "Another day. One cup at a time."],
    ["Morning, café. Morning, Mum and Dad.", "Let's see who comes in today."],
    ["I hope it rains a little. The regulars like the rain.", "Fresh beans, warm cups. Ready."],
    ["Good morning! ...I said that to an empty room. That's fine.", "Today feels like a honey latte kind of day."],
    ["Open the door, Suzy. Someone might be waiting.", "Four minutes early. Just like Dad."],
]


def validate():
    ids = set()
    for e in EVENTS:
        assert e["id"] not in ids, e["id"]
        ids.add(e["id"])
        assert e["trigger"] in ("day_start", "day_end", "click:photo", "click:book"), e
        for line in e["lines"]:
            assert line[0] in ("s", "n", "mum", "dad"), (e["id"], line)
            if line[0] == "s":
                assert len(line) == 3 and line[2] in SUZENE_EXPRESSIONS, (e["id"], line)
    assert len(STAGES) == 5 and len(MORNING) == 5 and len(DIARY["closing"]) == 5
    for k, v in KEEPSAKES.items():
        assert len(v) == 5, k


if __name__ == "__main__":
    validate()
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    path = os.path.join(root, "data", "suzene", "story.json")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    data = {
        "_comment": "Generated by tools/make_suzene_story.py - Suzanne's own story (events, memories, diary, keepsakes). Edit the Python file and run it again.",
        "events": EVENTS, "diary": DIARY, "keepsakes": KEEPSAKES, "stages": STAGES, "morning": MORNING,
    }
    with open(path, "w", encoding="utf-8") as f:
        json.dump(data, f, indent="\t", ensure_ascii=False)
    print("Wrote %d events to %s" % (len(EVENTS), path))
