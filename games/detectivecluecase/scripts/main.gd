extends "res://scripts/framework.gd"
# Detective Clue Case — interview suspects, collect evidence, accuse with motive.

var case_no: int = 0
var phase: String = "case" # case, interview, accuse
var stars: int = 3
var talking: int = -1
var answer: String = ""
var asked: Dictionary = {} # "suspect:q" -> true
var evidence_found: Array = [] # indices
var cleared: Array = [] # suspect indices cleared by evidence
var accused: int = -1
var motive_pick: int = -1
var message: String = ""
var anim_t: float = 0.0
var suspect_rects: Array = []

const QUESTIONS: Array = ["Where were you?", "What did you see?", "Any secrets?"]
const CASES: Array = [
	{"title": "Case 1: The Vanished Trophy",
		"intro": "The Golden Sprint Trophy vanished from the gym cabinet at 6pm. Four people were nearby.",
		"culprit": 1, "motive": 0,
		"motives": ["Wanted the trophy without winning", "Needed money for rent", "A prank gone wrong"],
		"suspects": [
			{"name": "Mia", "job": "Team Captain", "color": "#ff8fab", "lines": [
				"Training on the track until 6:30. Coach saw me.",
				"I heard the cabinet glass rattle around 6.",
				"I already won that trophy twice. No need to steal it."]},
			{"name": "Bruno", "job": "Rival Sprinter", "color": "#4cc9f0", "lines": [
				"Home alone, obviously. Nobody saw me.",
				"I saw nothing. I definitely wasn't near the gym.",
				"Mia always beats me by a nose. It isn't fair!"]},
			{"name": "Mr. Ortiz", "job": "Janitor", "color": "#ffd166", "lines": [
				"Mopping the hall. The camera by the door saw me.",
				"A tall kid in blue shoes ran past at 6:05.",
				"I polish that trophy every week. I'd never take it."]},
			{"name": "Priya", "job": "Photographer", "color": "#06d6a0", "lines": [
				"At the school paper office, editing photos.",
				"My 6pm photo shows the cabinet already empty.",
				"I only care about the story, not shiny cups."]},
		],
		"evidence": [
			{"name": "Muddy Print", "desc": "A muddy size-11 print by the cabinet. Bruno wears size 11; Mia wears 8.", "clears": 0},
			{"name": "Blue Fibre", "desc": "Blue tracksuit fibre snagged on the cabinet latch.", "clears": -1},
			{"name": "Hall Camera", "desc": "Footage shows Mr. Ortiz mopping far from the gym at 6pm.", "clears": 2},
		],
		"contra_suspect": 1, "contra_evidence": 0,
		"contra_text": "Bruno claimed he was never near the gym — but the muddy print matches his shoes!"},
	{"title": "Case 2: The Missing Recipe",
		"intro": "Chef Rosa's secret recipe card vanished before the bake-off final at noon.",
		"culprit": 2, "motive": 1,
		"motives": ["A hungry midnight snack", "To win the bake-off prize", "To feed a stray cat"],
		"suspects": [
			{"name": "Rosa", "job": "Head Chef", "color": "#ff8a5c", "lines": [
				"In my office writing menus all morning.",
				"I saw flour footprints leading to the pantry.",
				"That recipe is my grandmother's. I guard it fiercely."]},
			{"name": "Tom", "job": "Dishwasher", "color": "#90a4ae", "lines": [
				"Scrubbing pans. The sink camera proves it.",
				"Someone in a green apron slipped into the pantry.",
				"I can't even boil an egg. Recipes are useless to me."]},
			{"name": "Greta", "job": "Rival Baker", "color": "#7ed957", "lines": [
				"At the market buying lemons, all morning!",
				"I saw nothing at all. Nothing!",
				"Second place three years running. This was my year..."]},
			{"name": "Sam", "job": "Food Critic", "color": "#b8a9ff", "lines": [
				"Tasting at the cafe across the street until 1pm.",
				"I photographed every dish — check my timestamps.",
				"I write about food; I don't cook it."]},
		],
		"evidence": [
			{"name": "Flour Prints", "desc": "Flour footprints in a size-7 shoe. Greta wears size 7.", "clears": -1},
			{"name": "Market Receipt", "desc": "Greta's lemon receipt is timed 11:58 — two minutes before noon, next door.", "clears": -1},
			{"name": "Sink Camera", "desc": "Tom never left the sinks all morning.", "clears": 1},
		],
		"contra_suspect": 2, "contra_evidence": 1,
		"contra_text": "Greta said she was at the market all morning — her receipt proves she was back by noon!"},
	{"title": "Case 3: The Lighthouse Lamp",
		"intro": "The lighthouse lamp went dark at 9pm and a cargo boat nearly hit the rocks.",
		"culprit": 0, "motive": 2,
		"motives": ["To signal a friend at sea", "A faulty bulb, honestly", "To hide a smuggled cargo"],
		"suspects": [
			{"name": "Captain Hale", "job": "Harbour Master", "color": "#3a6ea5", "lines": [
				"In the harbour office, logging tides. Alone.",
				"I saw the lamp flicker twice before it died.",
				"Some cargo pays better uninspected. Hypothetically."]},
			{"name": "Wren", "job": "Lighthouse Keeper", "color": "#ffd60a", "lines": [
				"Climbing the tower stairs at 9 — my logbook shows it.",
				"The lamp room door was already open when I arrived.",
				"That lamp is my whole life. I'd never darken it."]},
			{"name": "Finn", "job": "Fisher", "color": "#06d6a0", "lines": [
				"Out at sea until 10. My crew can vouch.",
				"I saw a figure on the gallery rail at 9.",
				"I need that light more than anyone!"]},
			{"name": "Ada", "job": "Electrician", "color": "#ff8fab", "lines": [
				"Fixing the pier lights with two apprentices.",
				"The wiring was cut cleanly — no accident.",
				"I reported the old wiring last month. In writing."]},
		],
		"evidence": [
			{"name": "Cut Wires", "desc": "Wires cut with harbour-issue pliers, stamped 'H.M.' — Harbour Master.", "clears": -1},
			{"name": "Tower Log", "desc": "Wren's log and the stair sensor confirm she arrived after 9:05.", "clears": 1},
			{"name": "Cargo Manifest", "desc": "An unlisted crate was unloaded in the dark at 9:20.", "clears": -1},
		],
		"contra_suspect": 0, "contra_evidence": 0,
		"contra_text": "Hale's own stamped pliers cut the wires — he was in the lamp room!"},
	{"title": "Case 4: The Gallery Swap",
		"intro": "A priceless painting was swapped for a copy during the gala. The alarm never rang.",
		"culprit": 3, "motive": 0,
		"motives": ["To sell the original abroad", "An art student's prank", "Insurance money"],
		"suspects": [
			{"name": "Ms. Vane", "job": "Gallery Owner", "color": "#b8a9ff", "lines": [
				"Greeting guests at the door all evening.",
				"The frame looked dusty at 10pm. Odd.",
				"That painting built this gallery. Never."]},
			{"name": "Leo", "job": "Art Student", "color": "#7ed957", "lines": [
				"Sketching in the sculpture hall. Ask anyone.",
				"I saw the copy's paint was still tacky.",
				"I copy paintings to learn — I sign my own name!"]},
			{"name": "Guard Park", "job": "Night Guard", "color": "#90a4ae", "lines": [
				"On my rounds; the checkpoint stamps prove it.",
				"The alarm panel showed green all night.",
				"Twenty years without an incident. Until now."]},
			{"name": "Dario", "job": "Restorer", "color": "#e4572e", "lines": [
				"Home with a cold. No witnesses, sadly.",
				"I noticed nothing — I wasn't even there!",
				"Collectors abroad pay fortunes for that artist..."]},
		],
		"evidence": [
			{"name": "Tacky Paint", "desc": "The copy uses Dario's rare imported pigment, sold to one buyer in town.", "clears": -1},
			{"name": "Checkpoint Log", "desc": "Guard Park's rounds never went near the painting room.", "clears": 2},
			{"name": "Alarm Code", "desc": "The alarm was paused with the restorer's personal code at 9:40.", "clears": -1},
		],
		"contra_suspect": 3, "contra_evidence": 2,
		"contra_text": "Dario claimed he was home sick — but his personal alarm code paused the system!"},
	{"title": "Case 5: The Observatory Key",
		"intro": "The observatory's master key vanished on comet night. The telescope was moved!",
		"culprit": 1, "motive": 1,
		"motives": ["To photograph the comet first", "To claim the comet discovery", "A sleepwalking accident"],
		"suspects": [
			{"name": "Dr. Nova", "job": "Astronomer", "color": "#4cc9f0", "lines": [
				"On the roof terrace with 30 students.",
				"The telescope pointed at the wrong star at midnight.",
				"Discovery credit belongs to the whole team."]},
			{"name": "Professor Quill", "job": "Visiting Scholar", "color": "#ffd166", "lines": [
				"In the library, reading. Quite alone.",
				"I saw nobody near the dome. Nobody at all.",
				"A comet discovery would make my career."]},
			{"name": "Ivy", "job": "Intern", "color": "#06d6a0", "lines": [
				"Running the gift shop till midnight; till records prove it.",
				"I heard the dome motor hum at 11:30.",
				"I just want a good reference letter!"]},
			{"name": "Old Bram", "job": "Caretaker", "color": "#c9a86a", "lines": [
				"Locking the garden gates. The gate camera saw me.",
				"Fresh chalk marks by the dome door at dawn.",
				"Forty years I've kept those keys safe."]},
		],
		"evidence": [
			{"name": "Chalk Marks", "desc": "Astronomy chalk on the dome door — the kind only Quill uses for lectures.", "clears": -1},
			{"name": "Till Records", "desc": "Ivy rang up sales every few minutes until midnight.", "clears": 2},
			{"name": "Moved Telescope", "desc": "The telescope was aimed at the comet's true path — known only to Quill's private chart.", "clears": -1},
		],
		"contra_suspect": 1, "contra_evidence": 0,
		"contra_text": "Quill claimed he saw nobody near the dome — his own lecture chalk marks the door!"},
]

func config() -> Dictionary:
	return {
		"title": "Detective Clue Case",
		"tagline": "Interview, gather evidence, name the culprit!",
		"howto": "Five original cases. Tap a suspect to interview them — ask all 3 questions and watch for answers that clash with the evidence.\n\nTap the 3 evidence items to collect them; your notebook auto-notes who is cleared and any contradiction you spot.\n\nWhen ready, tap ACCUSE, pick the culprit AND their motive. A wrong accusation costs a star — lose all 3 and the case goes cold!",
		"seed": 17979, "sfx_base": 440.0,
		"music_notes": [440.0, 523.3, 466.2, 392.0, 440.0, 349.2, 392.0, 440.0],
		"palette": {"bg_top": Color("#1f2430"), "bg_bottom": Color("#343b4d"), "accent": Color("#ffd166"), "accent2": Color("#4cc9f0"), "panel": Color("#262c3a")},
		"over_demo": "The gallery case went cold. Collect all evidence before accusing!",
	}

func draw_emblem(c: Vector2, r: float) -> void:
	# magnifying glass over a case file with a suspect silhouette
	rr(Rect2(c + Vector2(-r * 0.85, -r * 0.95), Vector2(r * 1.5, r * 1.9)), Color("#f2e3c2"), r * 0.08, Color("#c9a86a"), 3)
	rr(Rect2(c + Vector2(-r * 0.85, -r * 0.95), Vector2(r * 1.5, r * 0.34)), Color("#c0392b"), r * 0.08)
	text_center("CASE", c + Vector2(-r * 0.1, -r * 0.78), r * 0.3, Color.WHITE, r * 1.4)
	# silhouette photo
	rr(Rect2(c + Vector2(-r * 0.62, -r * 0.42), Vector2(r * 0.72, r * 0.85)), Color("#dfe7ef"), r * 0.05)
	draw_circle(c + Vector2(-r * 0.26, -r * 0.12), r * 0.2, Color("#3a4356"))
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-r * 0.58, r * 0.4), c + Vector2(-r * 0.26, r * 0.08), c + Vector2(r * 0.06, r * 0.4)]),
		Color("#3a4356"))
	for i in 4:
		var ly: float = c.y + r * (0.58 + float(i) * 0.17)
		draw_line(Vector2(c.x - r * 0.62, ly), Vector2(c.x + r * 0.42, ly), Color("#8a7a5c"), r * 0.045)
	# magnifier
	var g: Vector2 = c + Vector2(r * 0.42, r * 0.28)
	draw_line(g + Vector2(r * 0.3, r * 0.3), g + Vector2(r * 0.72, r * 0.78), Color("#5b3a29"), r * 0.17)
	draw_circle(g, r * 0.46, Color(0.75, 0.9, 1.0, 0.4))
	draw_arc(g, r * 0.46, 0, TAU, 36, Color("#ffd166"), r * 0.09)
	draw_arc(g, r * 0.3, PI * 0.9, PI * 1.5, 14, Color(1, 1, 1, 0.8), r * 0.06)
	text_center("?", g, r * 0.62, Color("#c0392b"), r * 0.8)

func game_start() -> void:
	case_no = 0
	_setup_case()
	set_hint("Tap a suspect to interview them")

func _setup_case() -> void:
	phase = "case"
	stars = 3
	talking = -1
	answer = ""
	asked.clear()
	evidence_found.clear()
	cleared.clear()
	accused = -1
	motive_pick = -1
	message = str(CASES[case_no]["intro"])

func _case() -> Dictionary:
	return CASES[clampi(case_no, 0, CASES.size() - 1)]

func game_update(delta: float) -> void:
	anim_t += delta

func game_press(pos: Vector2) -> void:
	if phase == "case":
		for entry in suspect_rects:
			if Rect2(entry["rect"]).has_point(pos):
				talking = int(entry["idx"])
				phase = "interview"
				answer = "Ask me anything, detective."
				play_sfx("click")
				return

func _ask(q: int) -> void:
	var suspect: Dictionary = _case()["suspects"][talking]
	answer = "\"" + str(suspect["lines"][q]) + "\""
	var key: String = str(talking) + ":" + str(q)
	if not asked.has(key):
		asked[key] = true
		add_score(10)
	play_sfx("pop", 0.9 + float(q) * 0.15)
	# contradiction check
	if talking == int(_case()["contra_suspect"]) and int(_case()["contra_evidence"]) in evidence_found:
		if not flags_contra():
			asked["contra"] = true
			add_score(80)
			floater(Vector2(W / 2.0, H * 0.3), "⚠ CONTRADICTION +80", Color("#ff8a5c"))
			play_sfx("match")

func flags_contra() -> bool:
	return asked.has("contra")

func _collect_evidence(i: int) -> void:
	var ev: Dictionary = _case()["evidence"][i]
	if i in evidence_found:
		message = str(ev["name"]) + ": " + str(ev["desc"])
		play_sfx("click")
		return
	evidence_found.append(i)
	add_score(60)
	message = "Evidence — " + str(ev["name"]) + ": " + str(ev["desc"])
	play_sfx("coin", 1.1)
	burst(Vector2(W / 2.0, H * 0.55), col("accent"), 16, 240.0)
	var clears: int = int(ev["clears"])
	if clears >= 0 and not (clears in cleared):
		cleared.append(clears)
		var sname: String = str(_case()["suspects"][clears]["name"])
		floater(Vector2(W / 2.0, H * 0.48), sname + " CLEARED ✓", col("accent2"))

func _confirm_accusation() -> void:
	if accused < 0 or motive_pick < 0:
		set_hint("Pick a culprit AND a motive first!")
		play_sfx("lose", 1.4)
		return
	var c: Dictionary = _case()
	if accused == int(c["culprit"]) and motive_pick == int(c["motive"]):
		var bonus: int = 250 + stars * 100 + evidence_found.size() * 40
		add_score(bonus)
		play_sfx("win", 1.1)
		burst(Vector2(W / 2.0, H * 0.4), col("accent"), 32, 340.0)
		if case_no >= CASES.size() - 1:
			finish_game(true, "All 5 cases solved! The city sleeps safe thanks to you, detective.", "Master Detective!")
		else:
			case_no += 1
			_setup_case()
			floater(Vector2(W / 2.0, H * 0.36), "CASE SOLVED! +" + str(bonus), col("accent"))
			message = "Case solved! " + str(_case()["intro"])
	else:
		stars -= 1
		add_score(-60)
		play_sfx("lose", 1.1)
		add_shake(6.0)
		if stars <= 0:
			finish_game(false, "Three wrong accusations — " + str(c["title"]) + " went cold. Gather every clue first!", "Case Cold")
		else:
			phase = "case"
			var wrong_name: String = str(c["suspects"][accused]["name"])
			message = wrong_name + " has an airtight alibi for that motive! Stars left: " + str(stars) + ". Re-check your notebook."
			accused = -1
			motive_pick = -1

func game_button(id: String) -> bool:
	if id.begins_with("q_"):
		_ask(int(id.trim_prefix("q_")))
		return true
	if id.begins_with("ev_"):
		_collect_evidence(int(id.trim_prefix("ev_")))
		return true
	if id.begins_with("acc_"):
		accused = int(id.trim_prefix("acc_"))
		play_sfx("click")
		return true
	if id.begins_with("mot_"):
		motive_pick = int(id.trim_prefix("mot_"))
		play_sfx("click")
		return true
	match id:
		"back_case":
			phase = "case"
			play_sfx("click")
			return true
		"accuse":
			phase = "accuse"
			play_sfx("click")
			return true
		"confirm":
			_confirm_accusation()
			return true
	return false

func setup_demo() -> void:
	score = 780
	case_no = 1
	_setup_case()
	evidence_found = [0, 2]
	cleared = [1]
	asked = {"2:0": true, "2:1": true, "0:0": true}
	message = "Evidence — Flour Prints: Flour footprints in a size-7 shoe. Greta wears size 7."

# ---------- drawing ----------
func _draw_person(c: Vector2, r: float, body: Color, seedv: int) -> void:
	draw_circle(c + Vector2(0, r * 0.92), r * 0.52, Color(0, 0, 0, 0.22))
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-r * 0.62, r * 0.95), c + Vector2(-r * 0.4, r * 0.18),
		c + Vector2(r * 0.4, r * 0.18), c + Vector2(r * 0.62, r * 0.95)]), body)
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-r * 0.16, r * 0.2), c + Vector2(r * 0.16, r * 0.2), c + Vector2(0, r * 0.62)]),
		Color(1, 1, 1, 0.85))
	var skin: Color = [Color("#f2c79b"), Color("#c68642"), Color("#8d5524"), Color("#ffdbac")][seedv % 4]
	draw_circle(c + Vector2(0, -r * 0.28), r * 0.42, skin)
	var hair: Color = [Color("#3a2a1a"), Color("#14100c"), Color("#8a8d91"), Color("#b5651d")][seedv % 4]
	draw_arc(c + Vector2(0, -r * 0.3), r * 0.43, PI * 0.95, PI * 2.05, 20, hair, r * 0.24)
	if seedv % 2 == 0:
		rr(Rect2(c + Vector2(-r * 0.46, -r * 0.62), Vector2(r * 0.92, r * 0.16)), hair, r * 0.07)
	draw_circle(c + Vector2(-r * 0.15, -r * 0.26), r * 0.05, Color("#263238"))
	draw_circle(c + Vector2(r * 0.15, -r * 0.26), r * 0.05, Color("#263238"))
	draw_arc(c + Vector2(0, -r * 0.08), r * 0.14, 0.15 * PI, 0.85 * PI, 12, Color("#8a5a2b"), r * 0.045)
	# detective-style glasses on one
	if seedv == 1:
		draw_arc(c + Vector2(-r * 0.16, -r * 0.26), r * 0.13, 0, TAU, 18, Color("#263238"), r * 0.04)
		draw_arc(c + Vector2(r * 0.16, -r * 0.26), r * 0.13, 0, TAU, 18, Color("#263238"), r * 0.04)

func _stars_text() -> String:
	var t: String = ""
	for i in 3:
		t += "★" if i < stars else "☆"
	return t

func game_draw() -> void:
	hud("SCORE  " + str(score), "CASE  " + str(case_no + 1) + "/5")
	var c: Dictionary = _case()
	var y: float = top_y() + 78.0 * S
	text_center(str(c["title"]), Vector2(W / 2.0, y), 34.0 * S, col("accent"), W - 2.0 * margin())
	text_center(_stars_text(), Vector2(W - margin() - 52.0 * S, y), 30.0 * S, col("accent"), 110.0 * S)
	y += 34.0 * S
	if phase == "case":
		y = draw_wrapped(str(c["intro"]), W / 2.0, y + 12.0 * S, 25.0 * S, Color(1, 1, 1, 0.88), W - 3.0 * margin(), 1.18)
		y += 14.0 * S
		# suspect cards 2x2
		suspect_rects.clear()
		var cw: float = (W - 2.0 * margin() - 18.0 * S) / 2.0
		var chh: float = 218.0 * S
		for i in 4:
			var s: Dictionary = c["suspects"][i]
			var rect := Rect2(margin() + float(i % 2) * (cw + 18.0 * S), y + float(i / 2) * (chh + 16.0 * S), cw, chh)
			panel(rect)
			_draw_person(rect.get_center() + Vector2(0, -34.0 * S), 58.0 * S, Color(str(s["color"])), i + case_no)
			text_center(str(s["name"]), rect.get_center() + Vector2(0, 52.0 * S), 29.0 * S, Color.WHITE, cw - 16.0 * S)
			text_center(str(s["job"]), rect.get_center() + Vector2(0, 84.0 * S), 22.0 * S, Color(1, 1, 1, 0.7), cw - 16.0 * S)
			if i in cleared:
				rr(Rect2(rect.position + Vector2(10, 10) * S, Vector2(118, 40) * S), Color("#06d6a0"), 20.0 * S)
				text_center("CLEARED ✓", rect.position + Vector2(69, 30) * S, 21.0 * S, Color.WHITE, 118.0 * S)
			var asked_count: int = 0
			for q in 3:
				if asked.has(str(i) + ":" + str(q)):
					asked_count += 1
			if asked_count > 0:
				text_center("Asked " + str(asked_count) + "/3", rect.position + Vector2(rect.size.x - 58.0 * S, 30.0 * S),
					21.0 * S, col("accent2"), 116.0 * S)
			suspect_rects.append({"rect": rect, "idx": i})
		y += 2.0 * (chh + 16.0 * S) + 8.0 * S
		# evidence row
		text_left("EVIDENCE:", Vector2(margin(), y + 22.0 * S), 24.0 * S, Color(1, 1, 1, 0.85))
		var ew: float = (W - 2.0 * margin() - 36.0 * S) / 3.0
		for i in 3:
			var ev: Dictionary = c["evidence"][i]
			var got: bool = i in evidence_found
			add_button("ev_" + str(i), Rect2(margin() + float(i) * (ew + 18.0 * S), y + 44.0 * S, ew, 76.0 * S),
				("🔎 " if got else "❓ ") + str(ev["name"]),
				Color("#06d6a0") if got else Color(1, 1, 1, 0.18), Color.WHITE, 23.0)
		y += 140.0 * S
		# notebook / message
		var nr := Rect2(margin(), y, W - 2.0 * margin(), 118.0 * S)
		panel(nr)
		var note: String = message
		if flags_contra():
			note = "⚠ " + str(c["contra_text"])
		draw_wrapped("📓 " + note, W / 2.0, nr.position.y + 36.0 * S, 24.0 * S, Color.WHITE, nr.size.x - 52.0 * S, 1.2)
		add_button("accuse", Rect2(margin() + 40.0 * S, bottom_y() - 100.0 * S, W - 2.0 * margin() - 80.0 * S, 88.0 * S),
			"⚖  ACCUSE THE CULPRIT", Color("#c0392b"), Color.WHITE, 31.0)
	elif phase == "interview":
		var s2: Dictionary = c["suspects"][talking]
		_draw_person(Vector2(W / 2.0, y + 150.0 * S), 104.0 * S, Color(str(s2["color"])), talking + case_no)
		text_center(str(s2["name"]) + " — " + str(s2["job"]), Vector2(W / 2.0, y + 282.0 * S), 33.0 * S, Color.WHITE, W - 2.0 * margin())
		if talking in cleared:
			chip(Rect2(W / 2.0 - 90.0 * S, y + 306.0 * S, 180.0 * S, 44.0 * S), "CLEARED ✓", 23.0)
		var ar := Rect2(margin(), y + 372.0 * S, W - 2.0 * margin(), 150.0 * S)
		panel(ar)
		var shown: String = answer
		if talking == int(c["contra_suspect"]) and flags_contra():
			shown += "\n⚠ That clashes with the evidence!"
		draw_wrapped(shown, W / 2.0, ar.position.y + 44.0 * S, 27.0 * S, Color.WHITE, ar.size.x - 56.0 * S, 1.25)
		var by: float = ar.position.y + ar.size.y + 24.0 * S
		for q in 3:
			var done_q: bool = asked.has(str(talking) + ":" + str(q))
			add_button("q_" + str(q), Rect2(margin() + 24.0 * S, by, W - 2.0 * margin() - 48.0 * S, 78.0 * S),
				("✓ " if done_q else "💬 ") + QUESTIONS[q],
				Color(1, 1, 1, 0.2) if done_q else col("accent2"), Color.WHITE if done_q else Color("#07304a"), 29.0)
			by += 94.0 * S
		add_button("back_case", Rect2(margin() + 24.0 * S, bottom_y() - 96.0 * S, W - 2.0 * margin() - 48.0 * S, 84.0 * S),
			"←  BACK TO CASE FILE", Color(1, 1, 1, 0.18), Color.WHITE, 29.0)
	else: # accuse
		text_center("Who did it — and why?", Vector2(W / 2.0, y + 26.0 * S), 34.0 * S, Color.WHITE, W - 2.0 * margin())
		var by2: float = y + 66.0 * S
		var cw2: float = (W - 2.0 * margin() - 18.0 * S) / 2.0
		for i in 4:
			var s3: Dictionary = c["suspects"][i]
			var rect2 := Rect2(margin() + float(i % 2) * (cw2 + 18.0 * S), by2 + float(i / 2) * 158.0 * S, cw2, 144.0 * S)
			add_button("acc_" + str(i), rect2, str(s3["name"]),
				Color("#c0392b") if accused == i else Color(str(s3["color"])), Color.WHITE, 30.0)
			_draw_person(rect2.get_center() + Vector2(0, -18.0 * S), 42.0 * S, Color(1, 1, 1, 0.25), i + case_no)
		by2 += 2.0 * 158.0 * S + 18.0 * S
		text_center("MOTIVE:", Vector2(W / 2.0, by2 + 18.0 * S), 26.0 * S, Color(1, 1, 1, 0.85), W - 60.0 * S)
		by2 += 44.0 * S
		for i in 3:
			add_button("mot_" + str(i), Rect2(margin() + 16.0 * S, by2, W - 2.0 * margin() - 32.0 * S, 72.0 * S),
				str(c["motives"][i]), col("accent") if motive_pick == i else Color(1, 1, 1, 0.18),
				Color("#3a2a00") if motive_pick == i else Color.WHITE, 26.0)
			by2 += 86.0 * S
		add_button("confirm", Rect2(margin() + 16.0 * S, bottom_y() - 196.0 * S, W - 2.0 * margin() - 32.0 * S, 88.0 * S),
			"⚖  CONFIRM ACCUSATION", Color("#c0392b"), Color.WHITE, 30.0)
		add_button("back_case", Rect2(margin() + 16.0 * S, bottom_y() - 94.0 * S, W - 2.0 * margin() - 32.0 * S, 80.0 * S),
			"←  NOT YET — KEEP DIGGING", Color(1, 1, 1, 0.18), Color.WHITE, 27.0)
