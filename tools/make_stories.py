"""Builds data/dialogues/stories.json (the customer story chapters).

Writing the stories in Python keeps them readable and lets this script check
that every branch points at a real node. Run from the project folder:

    python tools/make_stories.py

You can also edit data/dialogues/stories.json directly; this script is only a
convenient source. Speakers: "c" = the customer, "you" = the player,
"n" = narrator. A customer line can name a portrait expression as a third
item: ["c", "text", "happy"]. Expressions: neutral (default), happy, sad,
surprised, thoughtful, embarrassed (see CHARACTER_ART_BRIEF.md).
"""
import json
import os


def ch(id, title, theme, visits, journal, nodes, reward=None, requires=None, auto_start=False):
    """requires: extra conditions, e.g. {"weekday": "Sun", "min_friendship": 2.0}.
    auto_start: the guest starts this conversation by themselves after being served."""
    d = {"id": id, "title": title, "theme": theme, "requires": {"visits": visits}, "journal": journal, "nodes": nodes}
    if requires:
        d["requires"].update(requires)
    if auto_start:
        d["auto_start"] = True
    if reward:
        d["reward"] = reward
    return d


def opt(text, next="end", note="", flag="", friendship=None):
    """friendship: how much closer this choice brings Suzanne and the guest.
    Choices that set a flag are the ones a guest remembers, so by default
    they count as +0.5."""
    o = {"text": text, "next": next}
    if note:
        o["note"] = note
    if flag:
        o["flag"] = flag
    if friendship is None:
        friendship = 0.5 if flag else 0
    if friendship:
        o["friendship"] = friendship
    return o


S = {}
S["mika"] = [
    ch("mika_1", "Sketches of Rain", "dreams", 0,
       "Mika is a freelance illustrator. She pays the bills with client logos, but what she really loves is drawing rainy windows - including this café's.",
       {"start": {"say": [
           ["n", "Mika has her sketchbook open beside her cup. The page is full of tiny windows, each one a different shade of rain."],
           ["c", "Oh - you caught me. I draw this place when I'm supposed to be working.", "embarrassed"],
           ["c", "I have three client deadlines this week. Logos for a dental clinic, mostly. Very glamorous."],
           ["c", "But this... this is the stuff I actually want to make. Is that silly?", "thoughtful"]],
           "choices": [
               opt("It isn't silly. Those sketches are lovely.", "lovely", "You told her the sketches were lovely. She seemed surprised anyone would think so.", "mika_encouraged"),
               opt("Deadlines first, dreams after?", "practical", "You suggested balancing client work with her own. She liked having a plan."),
               opt("Which window is your favourite?", "favourite", "You asked about her favourite sketch: the corner booth, just as the lamps come on.")]},
        "lovely": {"say": [["c", "You think so? I never show anyone these. They feel too... honest.", "surprised"], ["c", "Maybe I'll keep going, then. Just for me.", "happy"]], "next": "end"},
        "practical": {"say": [["c", "Ha - you sound like my mum. But you're not wrong.", "happy"], ["c", "Pay the rent with the logos, keep the windows for myself. That's a plan I can live with.", "happy"]], "next": "end"},
        "favourite": {"say": [["c", "This one. The corner booth, right when the lamps come on.", "happy"], ["c", "It's the moment a place starts to feel like somewhere you belong.", "thoughtful"]], "next": "end"},
        "end": {"say": [["n", "She turns back to her page, and for a while the only sounds are her pencil and the rain."]]}}),
    ch("mika_2", "A Letter From a Gallery", "growth", 1,
       "A small gallery invited Mika to show six of her sketches. She was terrified, and thrilled, and said yes.",
       {"start": {"say": [
           ["c", "Okay. I need to tell someone or I'll explode.", "surprised"],
           ["c", "A tiny gallery near the river saw my sketches online. An artist dropped out of their group show, and they want six of mine. It opens tomorrow night!", "happy"],
           ["c", "Which is amazing. And also I've been staring at the reply button since breakfast.", "embarrassed"]],
           "branch": [{"flag": "mika_encouraged", "next": "yours"}], "next": "worry"},
        "yours": {"say": [["c", "You were the first person I showed them to, you know. So this is partly your fault.", "happy"]], "next": "worry"},
        "worry": {"say": [["c", "What if people look at them and just... shrug?", "sad"]],
                  "choices": [
                      opt("Then they shrug. You'll still have made them.", "shrug", "You reminded her the work matters even if strangers shrug."),
                      opt("Some people will love them. They're who it's for.", "love", "You told her the right people would stop and stay."),
                      opt("Reply now. I'll make you a celebration drink.", "now", "You talked her into replying right there at the table.", "mika_bold")]},
        "shrug": {"say": [["c", "...Huh. That's weirdly comforting. The drawings don't stop existing because a stranger shrugs.", "thoughtful"]], "next": "end"},
        "love": {"say": [["c", "The ones who stop and stay a bit. Yeah. I'd draw for them.", "happy"]], "next": "end"},
        "now": {"say": [["c", "Right now? Right now. Okay. Okay!", "surprised"], ["n", "She types fast, hits send, then hides her face in her scarf, laughing."]], "next": "end"},
        "end": {"say": [["c", "Thank you. Seriously. I'll let you know how it goes.", "happy"]]}}),
    ch("mika_3", "Opening Night", "happiness", 2,
       "Mika's first show went well - a stranger bought one of her sketches. She painted the café as a thank-you gift.",
       {"start": {"say": [
           ["n", "Mika arrives with paint on her sleeve and a flat package under her arm."],
           ["c", "The show opened last night! Somebody bought the corner booth one. An actual stranger, with actual money.", "happy"],
           ["c", "I cried in the gallery bathroom. Good crying.", "happy"],
           ["c", "I made something else, though. Not for the show. For here.", "embarrassed"],
           ["n", "She unwraps it: a small painting of this café at dusk, windows glowing, rain soft on the glass."]],
           "choices": [
               opt("It's beautiful. Are you sure?", "sure", "She painted the café at dusk and gave it to you."),
               opt("Only if you sign it.", "sign", "She signed the painting with a tiny coffee cup instead of her name.")]},
        "sure": {"say": [["c", "Completely sure. This is where I remembered that I like drawing. Hang it somewhere the lamps can reach it.", "happy"]], "next": "end"},
        "sign": {"say": [["c", "Ha! Fine, fine.", "happy"], ["n", "She signs the corner with a tiny coffee cup instead of her name."], ["c", "There. Now it's official.", "happy"]], "next": "end"},
        "end": {"say": [["c", "I'll still come by, you know. I have a lot more rainy windows to draw.", "happy"]]}},
       {"decor": "mika_painting", "message": "Mika gave you her painting of the café! Place it from Decorate > Gifts."}),
]

S["daniel"] = [
    ch("daniel_1", "The Long Way Home", "midlife", 1,
       "Daniel has been an accountant for nineteen years. He's good at it, and lately he wonders whether that's enough.",
       {"start": {"say": [
           ["n", "Daniel loosens his tie and stares into his coffee as if it might contain answers."],
           ["c", "Do you ever do the same thing every day for so long that you forget you chose it?", "thoughtful"],
           ["c", "Nineteen years of spreadsheets. I'm good at it. That's the trouble, I think. Being good at something you never really wanted.", "sad"],
           ["c", "Sorry. That's a heavy thing to hand someone along with their coffee.", "embarrassed"]],
           "choices": [
               opt("It's alright. I don't mind listening.", "listen", "You just listened. He seemed grateful no one tried to fix it."),
               opt("What did you want, back then?", "music", "You asked what he once wanted. He played guitar in a band called Paper Lanterns.", "daniel_music"),
               opt("Being good at something still counts.", "counts", "You reminded him what his work has given his family.")]},
        "listen": {"say": [["c", "...Thank you. People usually say 'at least you've got a stable job'. Which is true. It's just not the whole picture.", "thoughtful"]], "next": "end"},
        "music": {"say": [["c", "Music, if you can believe it. I played guitar in a terrible band called Paper Lanterns.", "embarrassed"], ["c", "We were awful. I've rarely been happier.", "happy"]], "next": "end"},
        "counts": {"say": [["c", "It does. My daughter's at university because of those spreadsheets. I shouldn't forget that part.", "thoughtful"]], "next": "end"},
        "end": {"say": [["c", "Anyway. This is good coffee. I think I'll keep taking the long way home."]]}}),
    ch("daniel_2", "The Guitar in the Closet", "nostalgia", 2,
       "Daniel's daughter found his old guitar from his band days. He played for her on the stairs.",
       {"start": {"say": [
           ["c", "My daughter came home for the weekend. She went digging in the hall closet for an umbrella and found my old guitar.", "happy"],
           ["c", "Case covered in stickers. Strings dead as anything. She made me play something.", "happy"]],
           "branch": [{"flag": "daniel_music", "next": "band"}], "next": "stairs"},
        "band": {"say": [["c", "Remember the band I mentioned? Paper Lanterns? She'd never even heard of it. Nineteen years and I never told her.", "sad"]], "next": "stairs"},
        "stairs": {"say": [["c", "I could barely remember three chords. But she sat on the stairs and listened like it was a concert.", "happy"]],
                   "choices": [
                       opt("Sounds like a good weekend.", "weekend", "It turned into the best weekend he'd had in ages."),
                       opt("You should restring it.", "strings", "He'd already bought new strings. Forty-one and nervous about it.")]},
        "weekend": {"say": [["c", "The best in a long while. We ordered noodles and I butchered every song I used to know.", "happy"]], "next": "end"},
        "strings": {"say": [["c", "...I already bought strings on the way here. Felt ridiculous at the counter. Forty-one and nervous about guitar strings.", "embarrassed"]], "next": "end"},
        "end": {"say": [["c", "Funny. The spreadsheets don't feel quite as heavy this week.", "thoughtful"]]}}),
    ch("daniel_3", "Saturday Mornings", "family", 4,
       "Daniel kept his job but teaches beginner guitar on Saturdays now. He gave the café his desk plant - it needed more light.",
       {"start": {"say": [
           ["n", "Daniel looks different today. Same tie, loosened all the way, and calluses forming on his fingertips."],
           ["c", "I'm not quitting my job, before you ask. I like eating.", "happy"],
           ["c", "But on Saturdays I teach guitar at the community centre. Beginners. Mostly retirees, and one very determined nine-year-old.", "happy"],
           ["c", "I'm not changing my whole life. Just... making room in it.", "thoughtful"]],
           "choices": [
               opt("That sounds like the right size of change.", "size", "Not a revolution, he said. A window."),
               opt("The nine-year-old sounds like trouble.", "trouble", "His youngest student is pure trouble, and he can't wait.")]},
        "size": {"say": [["c", "That's exactly it. Not a revolution. A window.", "happy"]], "next": "end"},
        "trouble": {"say": [["c", "Pure trouble. She'll be better than me within a year. I can't wait.", "happy"]], "next": "end"},
        "end": {"say": [["c", "Oh - this is for you. The plant from my desk. It deserves more light than my office gets.", "happy"], ["c", "Put it somewhere bright. It'll be happier here. I know the feeling.", "happy"]]}},
       {"decor": "daniel_plant", "message": "Daniel gave you his desk plant! Place it from Decorate > Gifts."}),
]

S["sora"] = [
    ch("sora_1", "First Winter Alone", "loneliness", 1,
       "Sophie is a first-year student living alone for the first time. The quiet in her apartment is louder than she expected.",
       {"start": {"say": [
           ["n", "Sophie's notes are spread across the table, but she hasn't turned a page in a while."],
           ["c", "Sorry, I'm fine! It's just... my mum called. She asked if I'm eating properly and I said yes.", "embarrassed"],
           ["c", "I had instant noodles three times yesterday.", "embarrassed"],
           ["c", "It's weird. I wanted to live alone so badly. Now the apartment is so quiet I leave the TV on just to hear voices.", "sad"]],
           "choices": [
               opt("You can always study here. It's never too quiet.", "welcome", "You told her she can always study here. She looked relieved.", "sora_welcome"),
               opt("Have you told your mum how you feel?", "mum", "You suggested she talk honestly with her mum. She promised to call back."),
               opt("Instant noodles three times is a lifestyle.", "noodles", "You made her laugh about the noodles. Sometimes that's enough.")]},
        "welcome": {"say": [["c", "Really? Even if I stay ages and only order one hot chocolate?", "surprised"], ["c", "...Okay. I might take you up on that.", "thoughtful"]], "next": "end"},
        "mum": {"say": [["c", "No... she'd worry. But maybe worrying a little is her job.", "thoughtful"], ["c", "I'll call her back tonight. Properly, this time."]], "next": "end"},
        "noodles": {"say": [["c", "Ha! It IS a lifestyle. A sad, salty lifestyle.", "happy"], ["c", "Thank you. I needed to laugh about it instead of feeling bad.", "happy"]], "next": "end"},
        "end": {"say": [["n", "She picks up her pen again. This time, the page turns."]]}}),
    ch("sora_2", "The Study Group", "friendship", 2,
       "A classmate invited Sophie to a study group. She was scared of being the outsider, but she said yes.",
       {"start": {"say": [
           ["c", "So... a girl from my statistics class invited me to a study group. On Friday.", "embarrassed"],
           ["c", "I said maybe. Which in my language means 'I will panic about this for four days'.", "embarrassed"],
           ["c", "What if I don't know anything? What if they're already friends and I'm just... there?", "sad"]],
           "choices": [
               opt("Everyone there is a little nervous too.", "nervous", "You reminded her everyone is a bit nervous. She realised the other girl had been too."),
               opt("Bring cookies. Cookies make friends.", "cookies", "You suggested she bring cookies. A sound strategy.", "sora_cookies")]},
        "nervous": {"say": [["c", "You think? ...Actually, she did seem nervous when she asked. She dropped her whole pencil case.", "surprised"], ["c", "Maybe she was scared I'd say no.", "thoughtful"]], "next": "end"},
        "cookies": {"say": [["c", "Oh, that's devious. I love it. Can I get some to take with me on Friday?", "happy"], ["c", "Bribery-based friendship. My mum would be proud.", "happy"]], "next": "end"},
        "end": {"say": [["c", "Okay. I'm texting her 'yes' before I lose my nerve.", "surprised"], ["c", "...Sent!", "happy"]]}}),
    ch("sora_3", "Grandma's Recipe", "growth", 4,
       "Sophie found her people. She shared her grandmother's blueberry muffin recipe with the café.",
       {"start": {"say": [
           ["n", "Sophie arrives with two other students, all three laughing about something from class."],
           ["c", "These are my friends! From the study group! ...Wow, it's so strange to say that out loud.", "happy"]],
           "branch": [{"flag": "sora_cookies", "next": "cookies"}], "next": "recipe"},
        "cookies": {"say": [["c", "The cookies worked, by the way. Mostly they just liked me, I think. But the cookies didn't hurt.", "happy"]], "next": "recipe"},
        "recipe": {"say": [
            ["c", "I wanted to give you something. My grandma's muffin recipe. She baked them whenever I was homesick, before I even knew the word.", "thoughtful"],
            ["c", "I think this place should have them. It's kind of my home-away-from-home now.", "happy"]],
            "choices": [
                opt("I'd be honoured to bake them.", "bake", "Use real blueberries, she said. Grandma will know."),
                opt("Your grandma would be proud of you.", "proud", "You told her that her grandma would be proud. She agreed, a little teary.")]},
        "bake": {"say": [["c", "Use real blueberries. Grandma will know if you don't. Somehow.", "happy"]], "next": "end"},
        "proud": {"say": [["c", "...Don't make me cry in front of my new friends.", "embarrassed"], ["c", "But yeah. I think she would be.", "happy"]], "next": "end"},
        "end": {"say": [["n", "Her friends wave her back to the table. She goes, still smiling."]]}},
       {"unlock_recipe": "muffin", "ingredients": {"muffins": 6}, "message": "Sophie shared her grandmother's recipe - Muffins are on the menu (+6 servings)!"}),
]

S["eleanor"] = [
    ch("eleanor_1", "Rainy Afternoons", "love", 1,
       "Eleanor met her late husband Arthur under a dreadful little umbrella fifty years ago. Rain makes her remember him.",
       {"start": {"say": [
           ["c", "My Arthur and I met in weather just like this, you know. Fifty years ago this spring.", "thoughtful"],
           ["c", "He offered me half of his umbrella. A dreadful little umbrella. We were both soaked through by the corner.", "happy"],
           ["c", "He'd have liked this place. He always said a café is the only room in a city that belongs to everyone.", "thoughtful"]],
           "choices": [
               opt("Tell me more about him.", "more", "Arthur hummed off-key while he cooked, and couldn't tell a waltz from a march.", "eleanor_arthur"),
               opt("He sounds like he had good taste.", "taste", "Arthur had good taste in cafés, and in wives. His favourite joke.")]},
        "more": {"say": [["c", "He hummed when he cooked. Off-key, always. He couldn't tell a waltz from a march, and I was a piano teacher!", "happy"], ["c", "Forty-four years. Not one of them boring.", "happy"]], "next": "end"},
        "taste": {"say": [["c", "In cafés and in wives, he'd tell you.", "happy"], ["c", "Oh, he was terribly pleased with himself about that joke.", "happy"]], "next": "end"},
        "end": {"say": [["c", "Rain made me sad, for a while after he passed. Now it mostly makes me remember. That's better, I think.", "thoughtful"]]}}),
    ch("eleanor_2", "A Letter From Vienna", "nostalgia", 2,
       "A former student, now a concert pianist, invited Eleanor to her performance. Eleanor decided to go.",
       {"start": {"say": [
           ["c", "I received a letter this week. An actual letter, with a stamp."],
           ["c", "From a former student. Hana. She was seven when she came to me, and could not sit still for a single scale.", "happy"],
           ["c", "She's a concert pianist now, in Vienna. She wrote that she still hears me counting when she plays.", "happy"],
           ["c", "She's performing here next month, and asked if I would come. I haven't been to a concert since Arthur.", "thoughtful"],
           ["c", "I don't know that I can sit there alone.", "sad"]],
           "choices": [
               opt("You wouldn't be alone. Hana will be there.", "hana", "You reminded her Hana would be there. She decided she wouldn't be alone after all."),
               opt("Arthur would want you to go.", "arthur", "You said Arthur would want her to go. She'll go for both of them.")]},
        "hana": {"say": [["c", "...Hana will be there. At the piano, counting my old counts. That isn't alone at all, is it?", "surprised"]], "next": "end"},
        "arthur": {"say": [["c", "He'd have bought the tickets already, and pretended to enjoy the music.", "happy"], ["c", "Very well. I'll go. For both of us.", "happy"]], "next": "end"},
        "end": {"say": [["c", "Thank you, dear. Old women need a push now and then. So do young ones.", "happy"]]}}),
    ch("eleanor_3", "Encore", "happiness", 4,
       "Eleanor went to Hana's concert and was called up on stage. She plays every morning again, and gave the café her old sheet music.",
       {"start": {"say": [
           ["c", "The concert was wonderful. Hana played Schubert, and I cried in the second row like a schoolgirl.", "happy"],
           ["c", "And then she called me up on stage. In front of everyone. She said I taught her everything that matters.", "surprised"],
           ["c", "I've been playing again. Every morning, with the window open. The neighbours haven't complained yet.", "happy"]],
           "branch": [{"flag": "eleanor_arthur", "next": "hum"}], "next": "gift"},
        "hum": {"say": [["c", "Arthur would have hummed along. Off-key, naturally.", "happy"]], "next": "gift"},
        "gift": {"say": [
            ["n", "She slides a folder across the table. Inside is old sheet music, soft at the edges, covered in pencilled notes."],
            ["c", "These were my favourites to teach. I'd like them to live somewhere with people in it.", "thoughtful"]],
            "choices": [
                opt("I'll frame them where everyone can see.", "frame", "Music shouldn't hide in drawers, she said."),
                opt("Will you come and play one for me someday?", "play", "She promised to play for you someday - if you can find a piano.")]},
        "frame": {"say": [["c", "Lovely. Let them be looked at. Music shouldn't hide in drawers.", "happy"]], "next": "end"},
        "play": {"say": [["c", "My dear, I'd be delighted. Though you'll have to find me a piano.", "happy"]], "next": "end"},
        "end": {"say": [["n", "When she leaves, she is humming something under her breath. It sounds like spring."]]}},
       {"decor": "sheet_music", "message": "Eleanor gave you her framed sheet music! Place it from Decorate > Gifts."}),
]

S["ren"] = [
    ch("ren_1", "Double Shift", "career", 1,
       "Ren is a line cook working double shifts. He loves cooking - just not someone else's menu forever.",
       {"start": {"say": [
           ["n", "Ren sits down as if his bones were made of lead. There's a small burn on his wrist, already healing."],
           ["c", "Twelve hours. Two hundred covers. Chef threw a pan at the wall because the risotto was 'emotionally flat'.", "sad"],
           ["c", "Sorry. Kitchen talk. I swear I love my job. Mostly. Sixty percent.", "embarrassed"],
           ["c", "Thing is, I don't want to cook his food forever. I've got my own ideas. Notebooks full of them.", "thoughtful"]],
           "choices": [
               opt("What would you cook, if it were your place?", "dream", "You asked about his dream menu: honest comfort food, like his grandad made.", "ren_dream"),
               opt("Rest first. Dreams can wait one night.", "rest", "You told him to rest first. He admitted he needed it.")]},
        "dream": {"say": [["c", "Comfort food that doesn't apologise. Good bread, honest fillings. Stuff people eat with their hands at midnight.", "happy"], ["c", "The kind of food my grandad made after his shifts at the docks.", "thoughtful"]], "next": "end"},
        "rest": {"say": [["c", "...Yeah. You're right. Tonight the dream is sleeping eight hours straight.", "thoughtful"]], "next": "end"},
        "end": {"say": [["c", "This coffee, though. This is keeping me alive. Thank you.", "happy"]]}}),
    ch("ren_2", "Staff Meal", "dreams", 2,
       "Ren shared his grandad's late-night sandwich - the kind of food cooks make for each other - and gave the café the recipe.",
       {"start": {"say": [
           ["c", "Okay, don't laugh. I brought you something.", "embarrassed"],
           ["n", "He sets down a paper-wrapped sandwich. Toasted bread, soft cheese, bright greens, something tangy underneath."]],
           "branch": [{"flag": "ren_dream", "next": "grandad"}], "next": "staff"},
        "grandad": {"say": [["c", "Remember my grandad's midnight food? This is it. His recipe, my tweaks.", "happy"]], "next": "staff"},
        "staff": {"say": [
            ["c", "In kitchens we call it staff meal - what cooks make for each other. Never on the menu. Best food in the building.", "thoughtful"],
            ["c", "Be honest. Chefs say they want honesty, then cry in the walk-in fridge. I'll be fine."]],
            "choices": [
                opt("This is incredible. You should sell these.", "sell", "You told him the sandwich was incredible. He gave you the recipe to test on real guests.", "ren_confident"),
                opt("It needs a little more pepper.", "pepper", "You gave him honest feedback: more pepper. He laughed and agreed.")]},
        "sell": {"say": [["c", "You think? Like... actually sell them?", "surprised"], ["c", "Take the recipe. Put it on your menu. If people like it here, maybe I'll believe it.", "thoughtful"]], "next": "end"},
        "pepper": {"say": [["c", "HA. A real critic! You're right, I was scared of the pepper.", "happy"], ["c", "Take the recipe. Add your pepper. Tell me what people say.", "happy"]], "next": "end"},
        "end": {"say": [["n", "He looks happier than you've ever seen him, and he hasn't even had his coffee yet."]]}},
       {"unlock_recipe": "sandwich", "ingredients": {"bread": 6}, "message": "Ren gave you his sandwich recipe - Sandwiches are on the menu (+6 servings)!"}),
    ch("ren_3", "A Small Window", "dreams", 4,
       "Ren is opening a weekend takeaway window called Staff Meal. He's terrified, in the good way.",
       {"start": {"say": [
           ["c", "So. I did a thing.", "embarrassed"],
           ["c", "There's a tiny takeaway window on Harbour Street. Used to be a key-cutting shop. I'm renting it on weekends, starting next month.", "happy"],
           ["c", "Sandwiches, soup, whatever my grandad would've liked. No pans thrown at walls.", "happy"]],
           "branch": [{"flag": "ren_confident", "next": "data"}], "next": "scared"},
        "data": {"say": [["c", "Your guests kept ordering the sandwich. That's what did it. Data! Real data!", "happy"]], "next": "scared"},
        "scared": {"say": [["c", "I'm terrified. Deeply. But it's the good kind of terrified, I think.", "surprised"]],
                   "choices": [
                       opt("I'll be your first customer.", "first", "You promised to be his first customer. First sandwich is on the house."),
                       opt("What are you calling it?", "name", "He's calling it Staff Meal - the food you make for people you care about.")]},
        "first": {"say": [["c", "You'd better be. First sandwich is on the house. Second one, full price - I'm a businessman now.", "happy"]], "next": "end"},
        "name": {"say": [["c", "'Staff Meal'. Because it's the food we make for the people we care about.", "happy"], ["c", "...Is that too sappy? Don't answer that.", "embarrassed"]], "next": "end"},
        "end": {"say": [["c", "Thanks for listening to a tired cook complain all those nights. It helped. More than you'd think.", "thoughtful"]]}},
       {"ingredients": {"bread": 6, "coffee_beans": 10}, "message": "Ren dropped off fresh bread and beans from his supplier (+6 Bread, +10 Coffee Beans)."}),
]

S["yuna"] = [
    ch("yuna_1", "Quiet Hours", "happiness", 1,
       "Isabelle is a night-shift nurse. Her good days are small and quiet, and they end with a warm cup.",
       {"start": {"say": [
           ["c", "People always ask whether night shifts are hard. They are. But they're also... peaceful, in a strange way.", "thoughtful"],
           ["c", "Three in the morning, the ward is quiet. Someone needs water, someone can't sleep, someone just wants to talk.", "thoughtful"],
           ["c", "And afterwards, I come somewhere warm, have a drink, and watch the city wake up. That's a good day, for me.", "happy"]],
           "choices": [
               opt("That sounds like a lovely routine.", "routine", "Her idea of happiness fits in a cup."),
               opt("Who takes care of you, though?", "care", "You asked who looks after her. She said she's working on it.", "yuna_care")]},
        "routine": {"say": [["c", "It is. People think happiness has to be big. Mine fits in a cup.", "happy"]], "next": "end"},
        "care": {"say": [["c", "...That's a good question. Mostly me. Sometimes this cup.", "thoughtful"], ["c", "I'm working on the rest."]], "next": "end"},
        "end": {"say": [["n", "She closes her eyes for a moment, holding the warm cup in both hands."]]}}),
    ch("yuna_2", "Someone Kind", "love", 2,
       "A kind paramedic named Kenji asked Isabelle to breakfast. She is better at caring for others than at being cared for.",
       {"start": {"say": [
           ["c", "Can I tell you something slightly embarrassing?", "embarrassed"],
           ["c", "There's a paramedic who brings patients in on Tuesdays. Kenji. He always remembers everyone's names. Even the patients'.", "embarrassed"],
           ["c", "He asked if I wanted breakfast after shift sometime. I said 'I'll check my schedule'. The least romantic sentence ever spoken.", "embarrassed"]],
           "branch": [{"flag": "yuna_care", "next": "care"}], "next": "harder"},
        "care": {"say": [["c", "You asked me once who takes care of me. I keep thinking about that.", "thoughtful"]], "next": "harder"},
        "harder": {"say": [["c", "I'm good at caring for people. Letting someone care for me is... harder.", "sad"]],
                   "choices": [
                       opt("Breakfast is a small, safe start.", "small", "You suggested starting small - just breakfast."),
                       opt("You could bring him here.", "here", "You suggested she bring Kenji here. A test he'd better pass.", "yuna_here"),
                       opt("Take your time. There's no rush.", "slow", "You told her there's no rush. She was relieved to be allowed to go slowly.")]},
        "small": {"say": [["c", "Small and safe. Like a good latte. I can do small and safe.", "happy"]], "next": "end"},
        "here": {"say": [["c", "Here? ...Actually, yes. If he doesn't like this place, I'll know everything I need to know.", "surprised"]], "next": "end"},
        "slow": {"say": [["c", "Thank you. Everyone keeps saying 'just go for it'. It's nice to hear I'm allowed to be slow.", "happy"]], "next": "end"},
        "end": {"say": [["c", "Okay. I'm going to check my schedule. For real this time.", "happy"]]}}),
    ch("yuna_3", "Day Off", "love", 4,
       "Isabelle and Kenji are seeing each other. She brought the café matcha from a trip to the tea fields.",
       {"start": {"say": [["n", "For the first time, Isabelle comes in on her day off - hair down, no scrubs."]],
                  "branch": [{"flag": "yuna_here", "next": "visited"}], "next": "breakfast"},
        "visited": {"say": [["c", "So... he loved this place. Ordered two pastries and apologised to the cat for blocking her view. He passed.", "happy"]], "next": "kind"},
        "breakfast": {"say": [["c", "We had breakfast. And then lunch, somehow. Then we walked for so long my feet hurt.", "happy"]], "next": "kind"},
        "kind": {"say": [
            ["c", "He's kind. Not loud-kind. Quiet-kind. He noticed I always hold my cup with both hands, and now he does it too.", "embarrassed"],
            ["c", "We went to the tea fields up north. I brought you something back.", "happy"],
            ["n", "She sets a small tin of bright green matcha on the counter."]],
            "choices": [
                opt("I'm so happy for you.", "happy", "She didn't know she had room for this much happy."),
                opt("Both hands on the cup. That's a keeper.", "keeper", "Both hands on the cup - basically a proposal in her family, she says.")]},
        "happy": {"say": [["c", "Me too. It's strange. I didn't know I had room for this much happy.", "happy"]], "next": "end"},
        "keeper": {"say": [["c", "Right? I told him that's basically a proposal in my family. He went very red.", "happy"]], "next": "end"},
        "end": {"say": [["c", "Make yourself something warm sometime. You take care of everyone too, you know.", "happy"]]}},
       {"ingredients": {"matcha": 6}, "message": "Isabelle brought you matcha from the tea fields (+6 Matcha). Learn the Matcha Latte in the Recipe Book!"}),
]

# Walter (76) comes in every afternoon at two. His chapters start by themselves
# after he is served (auto_start) - the Milestone 5 example of the full loop:
# order -> brew -> serve -> he speaks up -> choice -> he remembers it tomorrow.
S["walter"] = [
    ch("walter_1", "Two Cups", "grief", 0,
       "Walter comes in every afternoon and orders two cups of tea. The second is for Margaret, his wife of fifty-one years. She died last autumn.",
       {"start": {"say": [
           ["n", "Walter sets the second cup across the table from himself and turns its handle to the left. He doesn't drink from it."],
           ["c", "Don't mind me. Old habits. My wife took her tea with the handle to the left.", "thoughtful"],
           ["c", "Fifty-one years, and I never once saw her turn it round.", "happy"],
           ["n", "He looks at the empty chair the way some people look out of windows."]],
           "choices": [
               opt("Is someone joining you today?", "asked", "Walter's wife Margaret died last autumn. Two o'clock was their tea time.", "walter_asked"),
               opt("(Say nothing. Quietly top up the second cup.)", "quiet", "You kept Margaret's cup warm without a word. Walter noticed.", "walter_quiet"),
               opt("My mum used to set a cup out for my dad when he worked late.", "shared", "You told Walter about your mum's cup for your dad. You hadn't said it out loud before.", "walter_shared")]},
        "asked": {"say": [
            ["c", "Not anymore, I'm afraid. Margaret passed in the autumn.", "sad"],
            ["c", "Afternoons were ours. Tea at two, a walk if it was dry, an argument about the crossword either way.", "happy"],
            ["c", "I suppose I'm not ready to stop pouring for two.", "thoughtful"],
            ["you", "Then don't. There will always be a cup here for her.", "gentle_smile"]], "next": "end"},
        "quiet": {"say": [
            ["n", "You top up the second cup without a word. Steam curls up from it - for no one, for someone."],
            ["c", "...Thank you. Most people ask, and then they don't know where to put their faces.", "surprised"],
            ["c", "Margaret. My wife. Last autumn. She'd have liked that you didn't make a fuss.", "thoughtful"]], "next": "end"},
        "shared": {"say": [
            ["c", "Did she now.", "surprised"],
            ["c", "Then you know. It isn't really for them, is it? It's so the table doesn't forget.", "thoughtful"],
            ["you", "...Yes. I think that's exactly it.", "nostalgic"],
            ["c", "Margaret, her name was. Last autumn.", "sad"]], "next": "end"},
        "end": {"say": [
            ["c", "Well. The tea is very good. She would have said so first, and then complained about the biscuits.", "happy"],
            ["n", "He stays until the second cup has gone cold, then pays for both."]]}},
       auto_start=True),
    ch("walter_2", "The Crossword", "grief", 1,
       "Margaret did the newspaper crossword in pen. Walter still does it every day - in pencil, because he doesn't trust himself.",
       {"start": {"say": [
           ["n", "Walter arrives with a folded newspaper and a pencil worn down to a stub."]],
           "branch": [{"flag": "walter_shared", "next": "shared"}, {"flag": "walter_quiet", "next": "quiet"}], "next": "asked"},
        "asked": {"say": [
            ["c", "You asked about her yesterday. Do you know, hardly anybody does anymore?", "thoughtful"],
            ["c", "As if saying her name might break something. It doesn't. It mends something, a little.", "happy"]], "next": "puzzle"},
        "quiet": {"say": [
            ["c", "You kept her cup warm yesterday. I thought about that all evening.", "happy"]], "next": "puzzle"},
        "shared": {"say": [
            ["c", "I've been thinking about your mother's cup. For your father. I hope you don't mind an old man asking - are they well?", "thoughtful"],
            ["you", "They... they passed. Two years ago. This was their café. Their dream, really.", "sad"],
            ["c", "Ah.", "sad"],
            ["c", "Then we're both pouring for people who aren't coming, aren't we. And we both keep the lights on anyway.", "thoughtful"]], "set_flag": "suzene_told_walter", "next": "puzzle"},
        "puzzle": {"say": [
            ["c", "Margaret did this every day. In pen. I've been stuck on one clue since breakfast.", "embarrassed"],
            ["c", "Seven letters. 'What stays when the guests have gone.'", "thoughtful"]],
            "choices": [
                opt("Silence?", "silence", "'What stays when the guests have gone' - you guessed silence. Margaret would have said 'washing up'."),
                opt("Something that stays... a remnant?", "remnant", "You solved Walter's crossword clue: 'remnant'. He wrote it in pen.", "walter_remnant"),
                opt("Can I help you finish the rest?", "help", "You and Walter finished Margaret's crossword together.", "walter_help")]},
        "silence": {"say": [
            ["c", "Silence! Ha. Margaret would have said 'washing up'.", "happy"],
            ["c", "Neither fits, mind you. I'll keep at it.", "happy"]], "next": "end"},
        "remnant": {"say": [
            ["c", "R-E-M-N-A-N-T. Seven!", "surprised"],
            ["n", "He hesitates, then fishes a pen from his coat pocket and writes it in."],
            ["c", "Some things you ought to commit to.", "happy"]], "next": "end"},
        "help": {"say": [
            ["n", "You pull up a chair. Together you work through the last five clues. Walter lets you write the final word."],
            ["c", "Margaret never let me hold the pen. Don't tell her.", "happy"]], "next": "end"},
        "end": {"say": [["c", "Same time tomorrow, Suzanne.", "happy"]]}},
       auto_start=True),
    ch("walter_3", "One Cup", "healing", 2,
       "Walter ordered only one cup today. He gave you Margaret's old blue tea tin, so it can live where people still drink tea.",
       {"start": {"say": [
           ["n", "Today, Walter orders just one cup."],
           ["c", "Just the one today. I thought about it all night.", "thoughtful"]],
           "branch": [{"flag": "walter_help", "next": "pen"}, {"flag": "walter_remnant", "next": "pen"}], "next": "plain"},
        "pen": {"say": [["c", "I did this morning's crossword on my own. In pen. Made three mistakes and left them there.", "happy"]], "next": "plain"},
        "plain": {"say": [
            ["c", "I'm not stopping, mind. Thinking of her. I just think she'd want me to drink my own tea while it's hot, for once.", "happy"],
            ["c", "I brought you something. It was hers.", "thoughtful"],
            ["n", "He sets down a small dented tea tin, painted with faded blue flowers."],
            ["c", "Forty years she kept her loose leaf in this. It ought to be somewhere people still drink tea."]],
            "branch": [{"flag": "suzene_told_walter", "next": "parents"}], "next": "choice"},
        "parents": {"say": [["c", "And I thought - your mother would have understood a tin like this. A café needs its keepsakes.", "thoughtful"]], "next": "choice"},
        "choice": {"say": [],
            "choices": [
                opt("I'll keep it on the shelf, where everyone can see it.", "shelf", "Walter gave you Margaret's blue tea tin. It belongs on a shelf where people still drink tea."),
                opt("Are you sure? It was hers.", "sure", "'It was hers. Now it's here. That's not the same as gone,' Walter said.", friendship=0.5)]},
        "shelf": {"say": [["c", "Good. Good. Then she'll still be part of the afternoons.", "happy"]], "next": "end"},
        "sure": {"say": [
            ["c", "It was hers. Now it's here. That's not the same as gone.", "thoughtful"],
            ["you", "...No. It isn't.", "nostalgic"]], "next": "end"},
        "end": {"say": [["n", "Walter drinks his tea while it's hot. For a while neither of you says anything, and it is comfortable."]]}},
       {"decor": "margaret_tea_tin", "message": "Walter gave you Margaret's Tea Tin. Place it on the counter or a shelf from Decorate (Gifts)."},
       auto_start=True),
]


# Emilia (26), the young office worker (master prompt concept). From day 3.
# Theme: burnout, and letting yourself rest. Her arc also lets Suzanne say
# whether the café is her parents' dream, or hers.
S["hana"] = [
    ch("hana_1", "Five Minutes", "burnout", 0,
       "Emilia is a junior copywriter at an advertising agency. She orders to go, drinks it here, and calls it a five-minute break. It is never five minutes, and it is never a break.",
       {"start": {"say": [
           ["n", "Emilia's laptop is open before her coat is off. Her phone buzzes against the table, then buzzes again."],
           ["c", "Sorry, sorry. Five minutes. I just need to answer... eleven emails.", "embarrassed"],
           ["c", "It's a yoghurt campaign. Everybody is very, very passionate about the yoghurt.", "thoughtful"],
           ["n", "She takes a sip, and for half a second her shoulders forget to be up by her ears."]],
           "choices": [
               opt("Five minutes is a whole break, if you let it be one.", "break", "You told Emilia five minutes can be a real break. She closed the laptop. Halfway.", "hana_break"),
               opt("Yoghurt? What do you actually write?", "work", "Emilia writes slogans for a living. She used to write poems, before the deadlines.", "hana_work"),
               opt("Want me to keep your phone behind the counter?", "phone", "You offered to guard Emilia's phone. She laughed - and then actually handed it over.", "hana_phone")]},
        "break": {"say": [
            ["c", "If I let it be one.", "thoughtful"],
            ["n", "She looks at the laptop. Then, slowly, she pushes the lid down until only a sliver of light shows."],
            ["c", "Halfway. That's a start, right?", "embarrassed"]], "next": "end"},
        "work": {"say": [
            ["c", "Slogans. 'Wake up to something creamy.' That one's mine. I'm not proud.", "embarrassed"],
            ["c", "I used to write poems, actually. At uni. Little ones, about buses and laundromats.", "thoughtful"],
            ["c", "I don't know when I stopped. There wasn't a day. It just... got quieter.", "sad"]], "next": "end"},
        "phone": {"say": [
            ["c", "Ha! You're joking.", "surprised"],
            ["n", "You aren't. After a long moment, she places the phone in your hand like it might bite."],
            ["c", "If my manager calls, I've been kidnapped. By a very nice café.", "happy"]], "next": "end"},
        "end": {"say": [["n", "Her five minutes become eleven. She leaves a little lighter, and nearly forgets her coat."]]}}),
    ch("hana_2", "Something Creamy", "rediscovery", 2,
       "Emilia was stuck on a slogan, so you looked at the chalkboard together. Suzanne's mum used to write it every morning: 'a good sign is a small poem.'",
       {"start": {"say": [
           ["n", "Emilia arrives with a notebook instead of a laptop. Every line on the open page is crossed out."]],
           "branch": [{"flag": "hana_work", "next": "poems"}, {"flag": "hana_phone", "next": "phone"}], "next": "plain"},
        "poems": {"say": [["c", "You asked what I actually write, last time. Nobody's asked me that in about three years. I went home and found my old poems.", "thoughtful"]], "next": "stuck"},
        "phone": {"say": [["c", "My phone's in my bag. On silent. On purpose! I'm practising.", "happy"]], "next": "stuck"},
        "plain": {"say": [["c", "Hi. Don't look at the page. It's a crime scene.", "embarrassed"]], "next": "stuck"},
        "stuck": {"say": [
            ["c", "The yoghurt people hated all eleven slogans. I have until tomorrow.", "sad"],
            ["c", "How do you do it? Your chalkboard is different every day, and it's always... nice. It makes me want to come in.", "thoughtful"],
            ["you", "That's my mum's rule, really. She wrote it every morning. She said a good sign is a small poem.", "nostalgic"]],
            "choices": [
                opt("Write it like a poem, then. Not about yoghurt - about mornings.", "poem", "You told Emilia to write the slogan like a small poem. She filled a whole page.", "hana_poem"),
                opt("Maybe step away from it. The words come back when you stop chasing them.", "rest", "You told Emilia to stop chasing the words. She ordered a muffin and didn't write anything at all.", "hana_rest"),
                opt("Mum used to say the best signs sound like someone talking to you.", "mum", "Your mum's chalkboard rule helped Emilia with her slogan. It felt good to say her words out loud.", friendship=1.0)]},
        "poem": {"say": [
            ["c", "About mornings...", "thoughtful"],
            ["n", "She writes. Crosses nothing out. Writes again."],
            ["c", "'The first quiet thing you do all day.' Oh. Oh, that's not bad.", "surprised"]], "next": "end"},
        "rest": {"say": [
            ["c", "Stop chasing them. You make it sound easy.", "thoughtful"],
            ["n", "She closes the notebook. She watches the rain for a while instead. Twenty minutes later, she opens it and writes one line without stopping."],
            ["c", "...Huh.", "surprised"]], "next": "end"},
        "mum": {"say": [
            ["c", "Like someone talking to you. Not shouting at you.", "thoughtful"],
            ["c", "Your mum sounds like she'd have been a terrifying copywriter.", "happy"],
            ["you", "She'd have hated it. She'd have written about the weather on every single ad.", "laughing"]], "next": "end"},
        "end": {"say": [["c", "Thank you, Suzanne. Really. And tell your chalkboard it's my favourite writer in town.", "happy"]]}}),
    ch("hana_3", "Lunch Break", "healing", 4,
       "Emilia took a real lunch break - a whole hour, no laptop. She asked what Suzanne would do if she didn't run the café. She left a string of paper cranes, folded from old receipts.",
       {"start": {"say": [
           ["n", "It's lunchtime. Emilia sits down with no laptop, no notebook - just a pile of old receipts she is folding into tiny paper cranes."],
           ["c", "I took a lunch break. A whole one. Sixty minutes. My team thinks I'm sick.", "happy"]],
           "branch": [{"flag": "hana_poem", "next": "slogan"}, {"flag": "hana_rest", "next": "slogan"}], "next": "ask"},
        "slogan": {"say": [["c", "Oh - and the yoghurt people loved the new line. My manager asked where it came from. I said, 'a café'.", "happy"]], "next": "ask"},
        "ask": {"say": [
            ["c", "Can I ask you something? You're always here. Every time I come in, you're here.", "thoughtful"],
            ["c", "If you weren't running the café... what would you be doing?", "thoughtful"]],
            "choices": [
                opt("This. I think I'd still choose this.", "choose", "Emilia asked what you'd do if you didn't run the café. You said you'd still choose it. You meant it.", "suzene_chose_cafe"),
                opt("I honestly don't know yet. I'm still finding out.", "unsure", "Emilia asked what you'd do without the café. You said you're still finding out. That's allowed too.", friendship=0.5)]},
        "choose": {"say": [
            ["you", "It was my parents' dream first. For a long time I thought I was just... keeping it warm for them.", "thoughtful"],
            ["you", "But I like the mornings. I like the rain on the window. I like it when people stay longer than they meant to.", "gentle_smile"],
            ["c", "Then it's yours too. You're allowed to have a dream that started with someone else.", "happy"]], "next": "gift"},
        "unsure": {"say": [
            ["you", "It was my parents' dream. Some days it feels like mine. Some days I'm just keeping the lights on.", "tired"],
            ["c", "Keeping the lights on counts. Ask anyone who walks in from the rain.", "thoughtful"]], "next": "gift"},
        "gift": {"say": [
            ["c", "Here. I made these. My gran taught me - she said you fold a crane when you're waiting for something to get better.", "embarrassed"],
            ["n", "She holds out a string of paper cranes, folded from receipts. One still says 'ICED AMERICANO' on its wing."],
            ["c", "I think it did get better. So they should live somewhere nice.", "happy"]], "next": "end"},
        "end": {"say": [["n", "Emilia stays the whole hour. When she leaves, she walks, instead of running."]]}},
       {"decor": "hana_paper_cranes", "message": "Emilia gave you a string of Paper Cranes. Hang them on the wall from Decorate (Gifts)."}),
]

# Theo (28), the heartbroken customer (master prompt concept). From day 5.
# Theme: heartbreak, and the habits a person leaves behind. His arc mirrors
# Suzanne's grief from the other side: someone gone who is still alive.
S["theo"] = [
    ch("theo_1", "The Wrong Order", "heartbreak", 0,
       "Theo works at the secondhand bookshop down the road. He keeps ordering Iris's drinks - milky, pale, green - and doesn't like any of them. Iris moved abroad in the spring, and that was the end of them.",
       {"start": {"say": [
           ["n", "Theo looks at his cup the way you'd look at a letter you're not ready to open."],
           ["c", "I ordered her drink. Again. I don't even like it. Isn't that stupid?", "embarrassed"],
           ["c", "Six years of ordering for two. Matcha, lattes, anything milky. My mouth still does it on its own.", "sad"]],
           "choices": [
               opt("Want me to make you something you actually like?", "new", "Theo orders Iris's drinks out of habit. You offered to make him something of his own.", "theo_new_order"),
               opt("Who's it for?", "who", "Theo's partner Iris moved abroad in the spring and ended things over the phone. Six years.", "theo_asked"),
               opt("(Let him drink it in peace.)", "peace", "You let Theo sit with his cup in peace. He drank all of it, slowly.")]},
        "new": {"say": [
            ["c", "Something I like.", "thoughtful"],
            ["c", "I genuinely don't know what that is. Isn't that worse?", "sad"],
            ["you", "Then we'll find out. One cup at a time.", "gentle_smile"]], "next": "end"},
        "who": {"say": [
            ["c", "Iris. Six years. She got a job in Lisbon in March. We were going to make it work.", "thoughtful"],
            ["c", "Then she called in May and said we weren't. Very kindly. She's always kind.", "sad"],
            ["c", "It's not like anyone died. I keep telling myself that. It still feels like someone did.", "sad"],
            ["you", "...Missing someone who's still out there somewhere is its own kind of hard.", "worried"]], "next": "end"},
        "peace": {"say": [
            ["n", "You leave him be. He drinks it anyway, all of it, slowly, like a ritual he isn't ready to stop."]], "next": "end"},
        "end": {"say": [["c", "Thanks. For not making it weird.", "thoughtful"]]}}),
    ch("theo_2", "Unsent", "heartbreak", 1,
       "Theo writes letters to Iris in a notebook and never sends them. Fourteen so far. You talked about who those letters are really for.",
       {"start": {"say": [
           ["n", "Theo has a notebook open. The page starts 'Dear Iris,' and stops there."]],
           "branch": [{"flag": "theo_new_order", "next": "tried"}, {"flag": "theo_asked", "next": "asked"}], "next": "plain"},
        "tried": {"say": [["c", "I tried a hot chocolate last night. At home. Terrible. I'll trust a professional next time.", "embarrassed"]], "next": "letters"},
        "asked": {"say": [["c", "You asked who my drink was for. I've been thinking about how good it felt to just say her name.", "thoughtful"]], "next": "letters"},
        "plain": {"say": [["c", "Hi. Don't mind the notebook. It's... a long story. Short, actually. Embarrassing.", "embarrassed"]], "next": "letters"},
        "letters": {"say": [
            ["c", "I write to her. Letters. I never send them. This is number fifteen.", "sad"],
            ["c", "I tell her about the shop, and the weather, and which customers are weird. All the things I'd have told her at dinner.", "thoughtful"]],
            "choices": [
                opt("Maybe they aren't for her. Maybe they're for you.", "foryou", "You told Theo his unsent letters might be for himself. He wrote 'Dear Theo' at the top of a new page.", "theo_for_himself"),
                opt("Do you want to send them?", "send", "You asked Theo if he wants to send the letters. 'No,' he said. 'I want to want to.'", "theo_send_question"),
                opt("I talk to my parents sometimes. Out loud, when the café's closed.", "parents", "You told Theo you talk to your parents when the café is closed. He didn't think it was strange at all.", "theo_knows_parents")]},
        "foryou": {"say": [
            ["c", "For me.", "surprised"],
            ["n", "He turns to a fresh page. After a long moment he writes 'Dear Theo,' and then laughs - surprised by it."],
            ["c", "That's absurd. That's... actually a little bit better.", "happy"]], "next": "end"},
        "send": {"say": [
            ["c", "No. God, no. She's happy. I'm glad she's happy. I really am.", "sad"],
            ["c", "I think I want to want to send them. Does that make sense?", "thoughtful"],
            ["you", "It does. Wanting to want something is the first step of wanting it.", "gentle_smile"]], "next": "end"},
        "parents": {"say": [
            ["c", "Your parents?", "surprised"],
            ["you", "They passed, two years ago. This was their café. Sometimes I tell them how the day went. It helps more than it should.", "nostalgic"],
            ["c", "...Then you know. It's not about anyone answering.", "thoughtful"],
            ["c", "Thank you for telling me. I'm sorry. I've been going on about a breakup, and you...", "embarrassed"],
            ["you", "It isn't a contest. Missing someone is missing someone.", "gentle_smile"]], "next": "end"},
        "end": {"say": [["n", "When he leaves, the notebook stays closed in his bag. His cup is only half finished."]]}}),
    ch("theo_3", "His Own Cup", "healing", 2,
       "Theo has decided what he actually likes (hot chocolate). He brought a stack of secondhand books for the café, for people who come in alone and need some company.",
       {"start": {"say": [
           ["n", "Theo comes in carrying a cardboard box, and sets it down carefully."],
           ["c", "I've worked it out, by the way. What I actually like. Hot chocolate. I'm a grown man and I've decided.", "happy"]],
           "branch": [{"flag": "theo_for_himself", "next": "dear"}, {"flag": "theo_knows_parents", "next": "parents"}], "next": "box"},
        "dear": {"say": [["c", "I've been writing to myself. 'Dear Theo.' It's mostly complaints. It's very therapeutic.", "happy"]], "next": "box"},
        "parents": {"say": [["c", "I've been thinking about you talking to your parents after closing. I hope they hear about the good days too.", "thoughtful"]], "next": "box"},
        "box": {"say": [
            ["c", "This is for the café. If you want it.", "embarrassed"],
            ["n", "Inside are a dozen secondhand books: poems, a mystery, a cookbook from the seventies, a field guide to clouds."],
            ["c", "For people who come in on their own. I used to come in on my own and stare at my phone. A book is better company."]],
            "choices": [
                opt("I'll put them by the window. Thank you, Theo.", "window", "Theo gave the café a stack of books, for people who come in alone.", friendship=0.5),
                opt("You don't come in on your own anymore, you know. You come in to see us.", "friends", "You told Theo he doesn't come in alone anymore. He had to look at the rain for a minute.", "theo_friend")]},
        "window": {"say": [["c", "By the window. Perfect. Iris would've... no. I would have put them there too. Me.", "happy"]], "next": "end"},
        "friends": {"say": [
            ["n", "Theo looks at the rain for a moment, very hard."],
            ["c", "...Yeah. Yeah, I suppose I do.", "happy"]], "next": "end"},
        "end": {"say": [["n", "He drinks his cup while it's hot, reading the cloud guide. He finishes every drop."]]}},
       {"decor": "theo_book_stack", "message": "Theo gave the café a stack of secondhand books. Place them from Decorate (Gifts)."}),
]


SMALL_TALK = {
    "mika": ["Do you mind if I sketch your espresso machine? It has such a good face.", "The light in here changes every hour. I could draw it forever.", "I'm meant to be working. I'm drawing the rain instead. Again."],
    "daniel": ["Quiet in here tonight. I like that.", "My daughter says I should 'touch grass'. I'm touching coffee. Close enough.", "This is the only part of my day nobody needs anything from me."],
    "sora": ["I've read this paragraph six times. It's a very cozy paragraph, at least.", "Is it weird that I study better with people around? Even strangers?", "My mum says hi. She says to make sure I eat something."],
    "eleanor": ["This cup is just the right size. So few cups are, these days.", "Listen to that. Like brushes on a snare drum.", "Arthur would have had three of these. And complained about the sugar."],
    "ren": ["Somebody else cooking for me? Give me a minute to appreciate that.", "Clean knife work on that cake slice, by the way. I noticed.", "My feet are begging me never to stand up again."],
    "yuna": ["This is my favourite part of the day. Right here.", "The city looks gentle from this window. It isn't always.", "Both hands on the cup. Best way to drink anything."],
    "hana": ["I've stopped checking my phone at the table. Mostly. Twice is mostly, right?", "Your chalkboard today made me laugh. Who writes those? ...You? Of course.", "My spreadsheet can wait. This muffin cannot."],
    "theo": ["A customer tried to sell me back a book I'd sold him. We both pretended not to notice.", "This chair has good reading light. I've done a scientific study.", "The rain sounds different in here. Less lonely."],
    "walter": ["Margaret liked this window. She said the rain looked friendlier through old glass.", "Clockmakers notice things. Your wall clock is four minutes fast. I like it that way.", "Afternoons used to be loud. Now they're... gentle. That's not nothing."],
    "generic": ["This is lovely, thank you.", "I could stay here all evening.", "Mm. Just right."],
}


EXPRESSIONS = ("neutral", "happy", "sad", "surprised", "thoughtful", "embarrassed")
# Suzanne ("you" lines) has more expressions (assets/characters/suzene/character.json).
SUZENE_EXPRESSIONS = EXPRESSIONS + ("gentle_smile", "worried", "nostalgic", "tired", "laughing")


def validate():
    count = 0
    for customer, chapters in S.items():
        for chapter in chapters:
            count += 1
            nodes = chapter["nodes"]
            assert "start" in nodes and "end" in nodes, chapter["id"]
            for node_id, node in nodes.items():
                refs = [node.get("next")] + [o["next"] for o in node.get("choices", [])] + [b["next"] for b in node.get("branch", [])]
                for b in node.get("branch", []):
                    assert "flag" in b or "not_flag" in b, (chapter["id"], node_id)
                for ref in refs:
                    if ref:
                        assert ref in nodes, (chapter["id"], node_id, ref)
                for line in node.get("say", []):
                    assert line[0] in ("c", "you", "n"), (chapter["id"], line)
                    if len(line) > 2:
                        allowed = SUZENE_EXPRESSIONS if line[0] == "you" else EXPRESSIONS
                        assert line[2] in allowed, (chapter["id"], line)
    return count


if __name__ == "__main__":
    total = validate()
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    path = os.path.join(root, "data", "dialogues", "stories.json")
    data = {
        "_comment": "Generated by tools/make_stories.py. Speakers: c = customer, you = player, n = narrator. An optional third item on a customer line is the portrait expression. Each node shows its 'say' lines, then offers 'choices', follows the first matching 'branch' flag, or goes to 'next'. A chapter becomes available once the guest has completed requires.visits visits and the previous chapter happened on an earlier day. Optional requires: weekday, min_day, min_friendship, weather, not_flags. auto_start: the guest begins the conversation after being served. A choice's friendship value brings the guest closer to Suzanne.",
        "chapters": S,
        "small_talk": SMALL_TALK,
    }
    with open(path, "w", encoding="utf-8") as f:
        json.dump(data, f, indent="\t", ensure_ascii=False)
    print("Wrote %d chapters to %s" % (total, path))
