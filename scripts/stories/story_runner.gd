class_name StoryRunner
extends RefCounted
## Plays one story chapter in the dialogue box: shows each node's lines,
## offers choices, follows flag branches, and records the outcome in StoryDB.
##
## Story data (data/dialogues/stories.json, built by tools/make_stories.py):
##   chapter: {id, title, theme, journal, requires, nodes, reward}
##   node:    {"say": [[speaker, text, expression?], ...],
##             "set_flag": "flag",                     (optional)
##             "choices": [{text, next, note?, flag?, friendship?}],
##             or "branch": [{"flag" | "not_flag": ..., "next": id}], "next": id}
##   speakers: "c" the guest, "you" Suzanne, "n" narration.
##   A choice with "friendship": 0.5 brings Suzanne and the guest closer
##   (a small heart shows in the dialogue box).
##
## Usage (inside a coroutine):
##   var message: String = await StoryRunner.run(chapter, "mika", profile, dialogue_box)
## (Static, so nothing has to keep a runner object alive while the story plays.)

const MAX_NODES := 50  ## Safety net against accidental loops in the data.


static func run(chapter: Dictionary, customer_id: String, profile: Dictionary, dialogue) -> String:
	var nodes: Dictionary = chapter.get("nodes", {})
	var node_id := "start"
	var visited := 0
	var chapter_id: String = chapter.get("id", "")
	while not node_id.is_empty() and nodes.has(node_id) and visited < MAX_NODES:
		visited += 1
		var node: Dictionary = nodes[node_id]
		StoryDB.set_flag(node.get("set_flag", ""))
		var entries := _entries(node.get("say", []), profile)
		if not entries.is_empty():
			dialogue.play_entries(entries, true)
			await dialogue.lines_done

		if node.has("choices"):
			var options: Array = node.choices
			var texts := []
			for option in options:
				texts.append(option.text)
			var picked: int = await dialogue.ask(texts)
			var choice: Dictionary = options[picked]
			StoryDB.set_flag(choice.get("flag", ""))
			StoryDB.add_note(chapter_id, choice.get("note", ""))
			var closer := float(choice.get("friendship", 0.0))
			if closer > 0.0:
				var relationship := CustomerDB.get_relationship(customer_id)
				relationship.friendship = clampf(float(relationship.friendship) + closer, 0.0, 10.0)
				dialogue.show_heart(profile.get("short_name", profile.get("name", "")))
			node_id = choice.get("next", "")
			continue

		node_id = node.get("next", "")
		for branch in node.get("branch", []):
			var matches: bool = StoryDB.has_flag(branch.flag) if branch.has("flag") else not StoryDB.has_flag(branch.get("not_flag", ""))
			if matches:
				node_id = branch.next
				break
	dialogue.close()
	return StoryDB.complete_chapter(customer_id, chapter)


## Turns ["c", "text"] pairs into dialogue box entries.
static func _entries(lines: Array, profile: Dictionary) -> Array:
	var entries := []
	var name: String = profile.get("short_name", profile.get("name", ""))
	for line in lines:
		var speaker: String = line[0]
		var text: String = line[1]
		# Optional expression: ["c", "text", "happy"] or ["c:happy", "text"].
		var expression: String = str(line[2]) if line.size() > 2 else ""
		if ":" in speaker:
			expression = speaker.get_slice(":", 1)
			speaker = speaker.get_slice(":", 0)
		match speaker:
			"c":
				entries.append({"speaker": name, "text": text, "profile": profile, "expression": expression})
			"you":
				# The player speaks as Suzanne, the café owner.
				entries.append({"speaker": Protagonist.get_display_name(), "text": text, "profile": Protagonist.get_profile(),
					"expression": expression if not expression.is_empty() else "gentle_smile"})
			_:
				entries.append({"speaker": "", "text": text, "narrator": true})
	return entries
