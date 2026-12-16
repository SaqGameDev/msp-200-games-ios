extends "res://scripts/framework.gd"
# Haunted House Escape — gentle spooky room-by-room search, inventory and keys.
# Search hotspots, select an item, then tap its target. Mind the candle!

var room: int = 0
var inventory: Array = [] # item ids
var selected: String = ""
var searched: Dictionary = {} # "room:id" -> true
var flags: Dictionary = {}
var candle: float = 300.0
var candle_max: float = 300.0
var message: String = ""
var ghost_flash: float = 0.0
var anim_t: float = 0.0
var hotspot_rects: Array = [] # {rect, spot}
var inv_rects: Array = [] # {rect, item}

const ITEM_NAMES: Dictionary = {
	"brass": "Brass Key", "silver": "Silver Key", "crank": "Clock Crank",
	"iron": "Iron Key", "exit": "Exit Key", "charm": "Moon Charm",
}
const ROOMS: Array = [
	{"name": "The Foyer", "wall": "#3d3455", "floor": "#2a2340", "spots": [
		{"id": "drawer", "label": "Drawer", "fx": 0.06, "fy": 0.52, "fw": 0.3, "fh": 0.2, "kind": "item", "item": "brass",
			"text": "Inside the drawer: a Brass Key! Tap it in your bag, then tap the door."},
		{"id": "portrait", "label": "Portrait", "fx": 0.4, "fy": 0.08, "fw": 0.24, "fh": 0.3, "kind": "clue",
			"text": "Great-Aunt Hazel winks. A plaque reads: 'Keys hide where curious hands look.'"},
		{"id": "coat", "label": "Coat Stand", "fx": 0.7, "fy": 0.3, "fw": 0.16, "fh": 0.42, "kind": "ghost",
			"text": "BOO! A friendly ghost was napping in the coats. The candle sputters!"},
		{"id": "rug", "label": "Old Rug", "fx": 0.36, "fy": 0.78, "fw": 0.34, "fh": 0.14, "kind": "empty",
			"text": "Under the rug: dust bunnies having a tiny tea party."},
		{"id": "door", "label": "Locked Door", "fx": 0.84, "fy": 0.34, "fw": 0.14, "fh": 0.58, "kind": "door", "needs": "brass",
			"text": "Locked tight. It needs a brass key."},
	]},
	{"name": "The Library", "wall": "#2f4356", "floor": "#22303f", "spots": [
		{"id": "shelf", "label": "Bookshelf", "fx": 0.04, "fy": 0.1, "fw": 0.34, "fh": 0.52, "kind": "clue",
			"text": "A bookmarked page: 'The silver key sleeps inside the whole wide world.'"},
		{"id": "globe", "label": "Globe", "fx": 0.46, "fy": 0.42, "fw": 0.2, "fh": 0.3, "kind": "item", "item": "silver",
			"text": "The globe pops open — a Silver Key was hiding inside!"},
		{"id": "desk", "label": "Writing Desk", "fx": 0.39, "fy": 0.76, "fw": 0.32, "fh": 0.18, "kind": "item", "item": "crank",
			"text": "In the desk: a Clock Crank. Something tick-tocks in the next room..."},
		{"id": "fire", "label": "Fireplace", "fx": 0.72, "fy": 0.52, "fw": 0.24, "fh": 0.34, "kind": "ghost",
			"text": "A soot ghost sneezes out of the chimney. ACHOO! The candle flickers low."},
		{"id": "door", "label": "Locked Door", "fx": 0.84, "fy": 0.06, "fw": 0.14, "fh": 0.4, "kind": "door", "needs": "silver",
			"text": "A silver lock glints. It needs a silver key."},
	]},
	{"name": "The Clock Room", "wall": "#43304a", "floor": "#2e2133", "spots": [
		{"id": "clock", "label": "Grandfather Clock", "fx": 0.38, "fy": 0.06, "fw": 0.26, "fh": 0.66, "kind": "use", "needs": "crank", "gives": "iron",
			"text": "You fit the crank and wind... DING! A compartment opens: the Iron Key!"},
		{"id": "wardrobe", "label": "Wardrobe", "fx": 0.05, "fy": 0.24, "fw": 0.26, "fh": 0.52, "kind": "ghost",
			"text": "A ghost in a ballgown twirls out. 'Lovely evening!' The candle dips."},
		{"id": "plant", "label": "Plant Pot", "fx": 0.7, "fy": 0.62, "fw": 0.18, "fh": 0.3, "kind": "item", "item": "charm",
			"text": "Buried in the soil: a Moon Charm. It will shoo away one ghost!"},
		{"id": "note", "label": "Fallen Note", "fx": 0.42, "fy": 0.8, "fw": 0.24, "fh": 0.12, "kind": "clue", "flag": "trunk_code",
			"text": "The note reads: 'Attic trunk code is the year Hazel was born: 1873.' Remember it!"},
		{"id": "door", "label": "Locked Door", "fx": 0.84, "fy": 0.3, "fw": 0.14, "fh": 0.56, "kind": "door", "needs": "iron",
			"text": "A heavy iron lock. It needs an iron key."},
	]},
	{"name": "The Attic", "wall": "#38304f", "floor": "#272038", "spots": [
		{"id": "trunk", "label": "Old Trunk", "fx": 0.08, "fy": 0.58, "fw": 0.36, "fh": 0.3, "kind": "use", "needs_flag": "trunk_code", "gives": "exit",
			"text": "1-8-7-3... CLICK! Inside the trunk: the golden Exit Key!"},
		{"id": "boxes", "label": "Dusty Boxes", "fx": 0.52, "fy": 0.62, "fw": 0.28, "fh": 0.3, "kind": "ghost",
			"text": "A tiny ghost pops out of a hatbox, giggling. The candle wobbles!"},
		{"id": "window", "label": "Round Window", "fx": 0.4, "fy": 0.06, "fw": 0.24, "fh": 0.3, "kind": "clue",
			"text": "Moonlight spills in. You can see the garden gate — freedom is one door away!"},
		{"id": "rocker", "label": "Rocking Horse", "fx": 0.06, "fy": 0.2, "fw": 0.26, "fh": 0.3, "kind": "empty",
			"text": "The rocking horse rocks by itself... then stops. Probably the wind. Probably."},
		{"id": "door", "label": "Exit Door", "fx": 0.84, "fy": 0.3, "fw": 0.14, "fh": 0.62, "kind": "door", "needs": "exit", "final": true,
			"text": "The exit! It needs the golden Exit Key."},
	]},
]

func config() -> Dictionary:
	return {
		"title": "Haunted House Escape",
		"tagline": "Search the rooms, mind the candle, slip out!",
		"howto": "Tap furniture and curios to search each room. Keys and clues hide in drawers, globes and trunks.\n\nTo use an item, tap it in your bag at the bottom, then tap the door or object it fits.\n\nYour candle burns down as you explore, and startled ghosts make it sputter faster. Escape through all 4 rooms before the flame dies. Gentle spooks only — the ghosts are friendly!",
		"seed": 17878, "sfx_base": 329.6,
		"music_notes": [329.6, 392.0, 466.2, 392.0, 311.1, 329.6, 261.6, 329.6],
		"palette": {"bg_top": Color("#191430"), "bg_bottom": Color("#2a2148"), "accent": Color("#ffb703"), "accent2": Color("#b8a9ff"), "panel": Color("#241d42")},
		"over_demo": "The candle died in the Clock Room. Search fast, dodge ghosts!",
	}

func draw_emblem(c: Vector2, r: float) -> void:
	# crooked haunted house, moon, friendly ghost in the window
	draw_circle(c + Vector2(r * 0.68, -r * 0.68), r * 0.3, Color("#f4ead5"))
	draw_circle(c + Vector2(r * 0.8, -r * 0.76), r * 0.26, Color("#241d42"))
	rr(Rect2(c + Vector2(-r * 0.62, -r * 0.25), Vector2(r * 1.24, r * 1.2)), Color("#4a4066"), r * 0.06)
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-r * 0.78, -r * 0.22), c + Vector2(0, -r * 0.95), c + Vector2(r * 0.78, -r * 0.22)]),
		Color("#2e2748"))
	rr(Rect2(c + Vector2(r * 0.34, -r * 0.98), Vector2(r * 0.2, r * 0.42)), Color("#3a3257"), r * 0.04)
	# lit windows
	for wx in [-0.42, 0.24]:
		rr(Rect2(c + Vector2(wx * r, -r * 0.05), Vector2(r * 0.3, r * 0.38)), Color("#ffd60a"), r * 0.1)
		draw_line(c + Vector2((wx + 0.15) * r, -r * 0.05), c + Vector2((wx + 0.15) * r, r * 0.33), Color("#8a5a2b"), r * 0.04)
	# ghost peeking from left window
	var g: Vector2 = c + Vector2(-r * 0.27, r * 0.12)
	draw_circle(g + Vector2(0, -r * 0.08), r * 0.13, Color(1, 1, 1, 0.95))
	rr(Rect2(g + Vector2(-r * 0.13, -r * 0.08), Vector2(r * 0.26, r * 0.24)), Color(1, 1, 1, 0.95), r * 0.05)
	draw_circle(g + Vector2(-r * 0.05, -r * 0.1), r * 0.025, Color("#263238"))
	draw_circle(g + Vector2(r * 0.05, -r * 0.1), r * 0.025, Color("#263238"))
	# door + path
	rr(Rect2(c + Vector2(-r * 0.16, r * 0.42), Vector2(r * 0.32, r * 0.53)), Color("#5b3a29"), r * 0.14)
	draw_circle(c + Vector2(r * 0.08, r * 0.7), r * 0.04, Color("#ffd60a"))
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-r * 0.14, r * 0.95), c + Vector2(r * 0.14, r * 0.95),
		c + Vector2(r * 0.34, r * 1.12), c + Vector2(-r * 0.34, r * 1.12)]), Color("#6c6390"))
	# bare tree
	draw_line(c + Vector2(-r * 0.95, r * 0.95), c + Vector2(-r * 0.88, r * 0.1), Color("#1d1830"), r * 0.09)
	draw_line(c + Vector2(-r * 0.9, r * 0.35), c + Vector2(-r * 1.12, r * 0.02), Color("#1d1830"), r * 0.06)
	draw_line(c + Vector2(-r * 0.89, r * 0.2), c + Vector2(-r * 0.66, -r * 0.08), Color("#1d1830"), r * 0.06)

func game_start() -> void:
	room = 0
	inventory.clear()
	selected = ""
	searched.clear()
	flags.clear()
	candle_max = maxf(180.0, 300.0 - float(level - 1) * 30.0)
	candle = candle_max
	ghost_flash = 0.0
	message = "The front door clicked shut behind you. Search the foyer!"
	set_hint("Tap objects to search them")

func _scene_rect() -> Rect2:
	return Rect2(margin(), top_y() + 128.0 * S, W - 2.0 * margin(), H * 0.52)

func game_update(delta: float) -> void:
	anim_t += delta
	ghost_flash = maxf(0.0, ghost_flash - delta * 1.6)
	candle -= delta
	if candle <= 0.0:
		candle = 0.0
		add_score(room * 100)
		finish_game(false, "The candle sputtered out in " + str(ROOMS[room]["name"]) + ". The ghosts tuck you in for the night...", "Lights Out!")

func _spot_key(spot: Dictionary) -> String:
	return str(room) + ":" + str(spot["id"])

func game_press(pos: Vector2) -> void:
	for entry in inv_rects:
		if Rect2(entry["rect"]).has_point(pos):
			var item: String = str(entry["item"])
			selected = "" if selected == item else item
			play_sfx("click")
			if selected != "":
				set_hint(str(ITEM_NAMES[selected]) + " selected — tap its target")
			return
	for entry in hotspot_rects:
		if Rect2(entry["rect"]).has_point(pos):
			_tap_spot(entry["spot"])
			return

func _tap_spot(spot: Dictionary) -> void:
	var kind: String = str(spot["kind"])
	var key: String = _spot_key(spot)
	if kind == "door":
		if selected == str(spot["needs"]):
			inventory.erase(selected)
			selected = ""
			add_score(200)
			play_sfx("match")
			burst(Vector2(W * 0.88, H * 0.45), col("accent"), 24, 300.0)
			if bool(spot.get("final", false)):
				add_score(int(candle) * 2)
				finish_game(true, "You slip into the moonlit garden as the ghosts wave goodbye. Escaped with " + str(int(candle)) + "s of candle left!", "You Escaped!")
			else:
				room += 1
				message = "The key turns... Welcome to " + str(ROOMS[room]["name"]) + "."
				floater(Vector2(W / 2.0, H * 0.36), str(ROOMS[room]["name"]).to_upper(), col("accent2"))
		elif selected == "":
			message = str(spot["text"]) + " (Select the key in your bag first.)"
			play_sfx("bounce", 0.7)
		else:
			message = "The " + str(ITEM_NAMES[selected]) + " doesn't fit this lock."
			play_sfx("hit", 1.3)
		return
	if kind == "use":
		if searched.has(key):
			message = "Nothing more to find here."
			return
		var needs_flag: String = str(spot.get("needs_flag", ""))
		var needs_item: String = str(spot.get("needs", ""))
		if needs_flag != "" and not flags.has(needs_flag):
			message = "A 4-digit code lock. You need to find the code first..."
			play_sfx("bounce", 0.7)
			return
		if needs_item != "" and selected != needs_item:
			message = "It needs a " + str(ITEM_NAMES[needs_item]) + ". Select it in your bag, then tap here."
			play_sfx("bounce", 0.7)
			return
		searched[key] = true
		if needs_item != "":
			inventory.erase(needs_item)
			selected = ""
		var gives: String = str(spot["gives"])
		inventory.append(gives)
		add_score(150)
		message = str(spot["text"])
		play_sfx("coin")
		burst(Vector2(W / 2.0, H * 0.42), col("accent"), 22, 280.0)
		return
	if searched.has(key):
		message = "Already searched — nothing new."
		play_sfx("bounce", 0.8)
		return
	searched[key] = true
	message = str(spot["text"])
	match kind:
		"item":
			inventory.append(str(spot["item"]))
			add_score(120)
			play_sfx("coin")
			burst(Vector2(W / 2.0, H * 0.45), col("accent"), 18, 260.0)
			floater(Vector2(W / 2.0, H * 0.4), str(ITEM_NAMES[str(spot["item"])]) + "!", col("accent"))
		"clue":
			add_score(60)
			play_sfx("pop")
			if str(spot.get("flag", "")) != "":
				flags[str(spot["flag"])] = true
		"ghost":
			ghost_flash = 1.0
			add_shake(6.0)
			if "charm" in inventory:
				inventory.erase("charm")
				if selected == "charm":
					selected = ""
				message += " Your Moon Charm glows and shoos it away — no time lost!"
				play_sfx("match")
			else:
				var penalty: float = 20.0 + float(level - 1) * 5.0
				candle = maxf(1.0, candle - penalty)
				message += " (-" + str(int(penalty)) + "s candle)"
				play_sfx("explode", 1.5)
			burst(Vector2(W / 2.0, H * 0.42), Color(1, 1, 1, 0.9), 16, 220.0)
		"empty":
			add_score(15)
			play_sfx("pop", 0.8)

func setup_demo() -> void:
	score = 520
	room = 1
	inventory = ["brass", "crank"]
	selected = "crank"
	searched = {"0:drawer": true, "0:portrait": true, "1:shelf": true, "1:desk": true}
	candle = 214.0
	candle_max = 300.0
	message = "A bookmarked page: 'The silver key sleeps inside the whole wide world.'"

# ---------- drawing ----------
func _draw_spot_art(spot: Dictionary, rect: Rect2) -> void:
	var c: Vector2 = rect.get_center()
	var id: String = str(spot["id"])
	var done: bool = searched.has(_spot_key(spot))
	var wood := Color("#5d4232")
	var wood2 := Color("#75543d")
	match id:
		"drawer", "desk":
			rr(rect, wood, 10.0 * S, wood2, 3)
			for i in 2:
				var dr := Rect2(rect.position + Vector2(12, 12 + i * (rect.size.y / 2.0)) * S,
					Vector2(rect.size.x - 24.0 * S, rect.size.y / 2.0 - 20.0 * S))
				rr(dr, wood2, 8.0 * S)
				draw_circle(dr.get_center(), 7.0 * S, Color("#ffd60a"))
		"portrait":
			rr(rect, Color("#8a5a2b"), 8.0 * S)
			rr(rect.grow(-10.0 * S), Color("#6b7fa3"), 6.0 * S)
			draw_circle(c + Vector2(0, -rect.size.y * 0.12), rect.size.x * 0.2, Color("#f2c79b"))
			draw_arc(c + Vector2(0, -rect.size.y * 0.14), rect.size.x * 0.24, PI, TAU, 18, Color("#e8e3d3"), rect.size.x * 0.14)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-rect.size.x * 0.3, rect.size.y * 0.42), c + Vector2(0, rect.size.y * 0.05),
				c + Vector2(rect.size.x * 0.3, rect.size.y * 0.42)]), Color("#7a2e4d"))
		"coat":
			draw_line(Vector2(c.x, rect.position.y + 8.0 * S), Vector2(c.x, rect.position.y + rect.size.y - 6.0 * S), wood, 9.0 * S)
			for i in 3:
				var hy: float = rect.position.y + rect.size.y * (0.12 + float(i) * 0.16)
				draw_line(Vector2(c.x, hy), Vector2(c.x - rect.size.x * 0.36, hy - 14.0 * S), wood2, 7.0 * S)
				draw_line(Vector2(c.x, hy), Vector2(c.x + rect.size.x * 0.36, hy - 14.0 * S), wood2, 7.0 * S)
			rr(Rect2(c + Vector2(-rect.size.x * 0.34, -rect.size.y * 0.18), Vector2(rect.size.x * 0.68, rect.size.y * 0.44)), Color("#3a6ea5"), 14.0 * S)
		"rug":
			rr(rect, Color("#7a2e4d"), 16.0 * S, Color("#c9a86a"), 3)
			rr(rect.grow(-12.0 * S), Color("#93405f"), 12.0 * S)
		"shelf":
			rr(rect, wood, 8.0 * S)
			var book_cols: Array = ["#c0392b", "#2471a3", "#1e8449", "#b7950b", "#6c3483", "#ca6f1e"]
			for row in 3:
				var sy: float = rect.position.y + rect.size.y * (0.08 + float(row) * 0.32)
				for i in 6:
					var bx: float = rect.position.x + 12.0 * S + float(i) * (rect.size.x - 24.0 * S) / 6.0
					rr(Rect2(bx, sy, (rect.size.x - 36.0 * S) / 6.0, rect.size.y * 0.24),
						Color(book_cols[(row * 6 + i) % 6]), 3.0 * S)
		"globe":
			draw_circle(c + Vector2(0, -rect.size.y * 0.1), rect.size.x * 0.42, Color("#2e86c1"))
			draw_circle(c + Vector2(-rect.size.x * 0.14, -rect.size.y * 0.2), rect.size.x * 0.16, Color("#2e9e4f"))
			draw_circle(c + Vector2(rect.size.x * 0.16, -rect.size.y * 0.02), rect.size.x * 0.13, Color("#2e9e4f"))
			draw_arc(c + Vector2(0, -rect.size.y * 0.1), rect.size.x * 0.46, -0.4 * PI, 0.55 * PI, 22, Color("#c9a86a"), 5.0 * S)
			draw_line(c + Vector2(0, rect.size.y * 0.3), c + Vector2(0, rect.size.y * 0.46), wood, 8.0 * S)
		"fire":
			rr(rect, Color("#6e4a3a"), 10.0 * S)
			rr(Rect2(rect.position + Vector2(rect.size.x * 0.18, rect.size.y * 0.3), Vector2(rect.size.x * 0.64, rect.size.y * 0.62)), Color("#1d1420"), 30.0 * S)
			var fl: float = 0.85 + 0.15 * sin(anim_t * 9.0)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(0, rect.size.y * 0.42 - rect.size.y * 0.34 * fl),
				c + Vector2(rect.size.x * 0.2, rect.size.y * 0.42), c + Vector2(-rect.size.x * 0.2, rect.size.y * 0.42)]),
				Color("#ff8a3c"))
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(0, rect.size.y * 0.42 - rect.size.y * 0.2 * fl),
				c + Vector2(rect.size.x * 0.11, rect.size.y * 0.42), c + Vector2(-rect.size.x * 0.11, rect.size.y * 0.42)]),
				Color("#ffd60a"))
		"clock":
			rr(rect, wood, 14.0 * S, wood2, 3)
			draw_circle(c + Vector2(0, -rect.size.y * 0.3), rect.size.x * 0.36, Color("#f4ead5"))
			draw_arc(c + Vector2(0, -rect.size.y * 0.3), rect.size.x * 0.36, 0, TAU, 30, Color("#8a5a2b"), 5.0 * S)
			var cc: Vector2 = c + Vector2(0, -rect.size.y * 0.3)
			draw_line(cc, cc + Vector2(sin(anim_t * 0.5), -cos(anim_t * 0.5)) * rect.size.x * 0.26, Color("#263238"), 5.0 * S)
			draw_line(cc, cc + Vector2(0.7, 0.5) * rect.size.x * 0.2, Color("#263238"), 6.0 * S)
			var swing: float = sin(anim_t * 2.2) * rect.size.x * 0.16
			draw_line(c + Vector2(0, -rect.size.y * 0.05), c + Vector2(swing, rect.size.y * 0.34), Color("#c9a86a"), 5.0 * S)
			draw_circle(c + Vector2(swing, rect.size.y * 0.38), rect.size.x * 0.13, Color("#ffd60a"))
		"wardrobe":
			rr(rect, wood, 10.0 * S, wood2, 3)
			draw_line(Vector2(c.x, rect.position.y + 8.0 * S), Vector2(c.x, rect.position.y + rect.size.y - 8.0 * S), Color(0, 0, 0, 0.35), 4.0 * S)
			draw_circle(c + Vector2(-14, 0) * S, 7.0 * S, Color("#ffd60a"))
			draw_circle(c + Vector2(14, 0) * S, 7.0 * S, Color("#ffd60a"))
		"plant":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-rect.size.x * 0.3, rect.size.y * 0.05), c + Vector2(rect.size.x * 0.3, rect.size.y * 0.05),
				c + Vector2(rect.size.x * 0.22, rect.size.y * 0.46), c + Vector2(-rect.size.x * 0.22, rect.size.y * 0.46)]),
				Color("#b5651d"))
			for i in 5:
				var a: float = -PI / 2.0 + (float(i) - 2.0) * 0.45
				draw_line(c + Vector2(0, rect.size.y * 0.05), c + Vector2(cos(a), sin(a)) * rect.size.y * 0.42, Color("#2e9e4f"), 8.0 * S)
		"note":
			rr(rect, Color("#f4ead5"), 6.0 * S)
			for i in 3:
				var ly: float = rect.position.y + rect.size.y * (0.3 + float(i) * 0.22)
				draw_line(Vector2(rect.position.x + 14.0 * S, ly), Vector2(rect.position.x + rect.size.x - 14.0 * S, ly), Color("#8a7a5c"), 3.0 * S)
		"trunk":
			rr(Rect2(rect.position + Vector2(0, rect.size.y * 0.3), Vector2(rect.size.x, rect.size.y * 0.7)), wood, 12.0 * S)
			draw_arc(Vector2(c.x, rect.position.y + rect.size.y * 0.32), rect.size.x * 0.5, PI, TAU, 24, wood2, rect.size.y * 0.3)
			rr(Rect2(c + Vector2(-16, -6) * S, Vector2(32, 44) * S), Color("#ffd60a"), 7.0 * S)
			draw_circle(c + Vector2(0, 14.0 * S), 7.0 * S, Color("#8a5a2b"))
		"boxes":
			rr(Rect2(rect.position + Vector2(0, rect.size.y * 0.42), Vector2(rect.size.x * 0.62, rect.size.y * 0.58)), Color("#a97f45"), 6.0 * S)
			rr(Rect2(rect.position + Vector2(rect.size.x * 0.34, rect.size.y * 0.08), Vector2(rect.size.x * 0.6, rect.size.y * 0.5)), Color("#c09a5c"), 6.0 * S)
			draw_line(rect.position + Vector2(rect.size.x * 0.64, rect.size.y * 0.08),
				rect.position + Vector2(rect.size.x * 0.64, rect.size.y * 0.58), Color(0, 0, 0, 0.25), 4.0 * S)
		"window":
			draw_circle(c, rect.size.x * 0.46, Color("#8a5a2b"))
			draw_circle(c, rect.size.x * 0.4, Color("#1b2a4a"))
			draw_circle(c + Vector2(rect.size.x * 0.14, -rect.size.y * 0.12), rect.size.x * 0.13, Color("#f4ead5"))
			draw_line(c + Vector2(-rect.size.x * 0.4, 0), c + Vector2(rect.size.x * 0.4, 0), Color("#8a5a2b"), 5.0 * S)
			draw_line(c + Vector2(0, -rect.size.y * 0.42), c + Vector2(0, rect.size.y * 0.42), Color("#8a5a2b"), 5.0 * S)
		"rocker":
			draw_arc(c + Vector2(0, rect.size.y * 0.28), rect.size.x * 0.44, 0.15 * PI, 0.85 * PI, 20, wood2, 8.0 * S)
			rr(Rect2(c + Vector2(-rect.size.x * 0.34, -rect.size.y * 0.08), Vector2(rect.size.x * 0.6, rect.size.y * 0.3)), Color("#c9a86a"), 16.0 * S)
			draw_circle(c + Vector2(rect.size.x * 0.34, -rect.size.y * 0.24), rect.size.x * 0.17, Color("#c9a86a"))
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(rect.size.x * 0.2, -rect.size.y * 0.36), c + Vector2(rect.size.x * 0.3, -rect.size.y * 0.52),
				c + Vector2(rect.size.x * 0.36, -rect.size.y * 0.34)]), Color("#8a5a2b"))
		"door":
			rr(rect, Color("#4a3428"), 12.0 * S, Color("#8a5a2b"), 4)
			rr(rect.grow(-12.0 * S), Color("#5d4232"), 10.0 * S)
			draw_circle(c + Vector2(-rect.size.x * 0.26, 0), 9.0 * S, Color("#ffd60a"))
			rr(Rect2(c + Vector2(-17, -52) * S, Vector2(34, 42) * S), Color("#ffd60a"), 8.0 * S)
			draw_arc(c + Vector2(0, -52.0 * S), 15.0 * S, PI, TAU, 16, Color("#c0c8d4"), 6.0 * S)
			draw_circle(c + Vector2(0, -34.0 * S), 6.0 * S, Color("#8a5a2b"))
		_:
			rr(rect, wood2, 10.0 * S)
	if done:
		draw_circle(rect.position + Vector2(rect.size.x - 16.0 * S, 16.0 * S), 15.0 * S, Color("#06d6a0"))
		text_center("✓", rect.position + Vector2(rect.size.x - 16.0 * S, 16.0 * S), 22.0 * S, Color.WHITE, 30.0 * S)

func _draw_ghost(c: Vector2, r: float, alpha: float) -> void:
	var col := Color(1, 1, 1, alpha)
	draw_circle(c + Vector2(0, -r * 0.3), r * 0.55, col)
	var pts := PackedVector2Array()
	pts.append(c + Vector2(-r * 0.55, -r * 0.3))
	pts.append(c + Vector2(r * 0.55, -r * 0.3))
	pts.append(c + Vector2(r * 0.55, r * 0.75))
	for i in 4:
		var fx: float = r * 0.55 - float(i) * r * 0.275
		pts.append(c + Vector2(fx - r * 0.14, r * 0.55))
		pts.append(c + Vector2(fx - r * 0.275, r * 0.75))
	draw_colored_polygon(pts, col)
	draw_circle(c + Vector2(-r * 0.2, -r * 0.35), r * 0.09, Color("#263238", alpha))
	draw_circle(c + Vector2(r * 0.2, -r * 0.35), r * 0.09, Color("#263238", alpha))
	draw_arc(c + Vector2(0, -r * 0.12), r * 0.14, 0.1 * PI, 0.9 * PI, 12, Color("#263238", alpha), r * 0.05)

func game_draw() -> void:
	hud("SCORE  " + str(score), "ROOM  " + str(room + 1) + "/4")
	# candle bar
	var cy: float = top_y() + 72.0 * S
	var frac: float = clampf(candle / candle_max, 0.0, 1.0)
	rr(Rect2(margin(), cy, W - 2.0 * margin(), 40.0 * S), Color(0, 0, 0, 0.5), 20.0 * S)
	rr(Rect2(margin(), cy, maxf(40.0 * S, (W - 2.0 * margin()) * frac), 40.0 * S),
		Color("#ffb703") if frac > 0.25 else Color("#ef5350"), 20.0 * S)
	text_center("🕯 CANDLE  " + str(int(ceil(candle))) + "s", Vector2(W / 2.0, cy + 20.0 * S), 25.0 * S, Color("#3a2a00"), W - 2.0 * margin())
	var sr: Rect2 = _scene_rect()
	var room_data: Dictionary = ROOMS[room]
	rr(sr, Color(str(room_data["wall"])), 22.0 * S, Color(1, 1, 1, 0.25), 2)
	# floor boards
	var floor_y: float = sr.position.y + sr.size.y * 0.8
	rr(Rect2(sr.position.x, floor_y, sr.size.x, sr.size.y * 0.2), Color(str(room_data["floor"])), 18.0 * S)
	for i in 7:
		var fx: float = sr.position.x + sr.size.x * float(i) / 6.0
		draw_line(Vector2(fx, floor_y), Vector2(fx - 24.0 * S, sr.position.y + sr.size.y), Color(0, 0, 0, 0.3), 3.0 * S)
	# wallpaper dots
	for i in 24:
		var dx: float = sr.position.x + fmod(float(i) * 137.0, sr.size.x)
		var dy: float = sr.position.y + fmod(float(i) * 89.0, sr.size.y * 0.78)
		draw_circle(Vector2(dx, dy), 4.0 * S, Color(1, 1, 1, 0.07))
	text_center(str(room_data["name"]), Vector2(W / 2.0, sr.position.y + 30.0 * S), 32.0 * S, Color(1, 1, 1, 0.92), sr.size.x)
	hotspot_rects.clear()
	for spot in room_data["spots"]:
		var rect := Rect2(
			sr.position.x + float(spot["fx"]) * sr.size.x,
			sr.position.y + 44.0 * S + float(spot["fy"]) * (sr.size.y - 70.0 * S),
			float(spot["fw"]) * sr.size.x,
			float(spot["fh"]) * (sr.size.y - 70.0 * S))
		_draw_spot_art(spot, rect)
		var label_x: float = clampf(rect.get_center().x, sr.position.x + 80.0 * S, sr.position.x + sr.size.x - 80.0 * S)
		text_center(str(spot["label"]), Vector2(label_x, rect.position.y + rect.size.y + 17.0 * S),
			21.0 * S, Color(1, 1, 1, 0.85), rect.size.x + 70.0 * S)
		hotspot_rects.append({"rect": rect.grow(8.0 * S), "spot": spot})
	# candle glow flicker + ghost flash
	var flick: float = 0.05 + 0.025 * sin(anim_t * 11.0) + 0.02 * sin(anim_t * 23.0)
	draw_circle(Vector2(W / 2.0, sr.position.y + sr.size.y * 0.55), sr.size.x * 0.52, Color(1, 0.75, 0.3, flick))
	if ghost_flash > 0.0:
		_draw_ghost(Vector2(W / 2.0, sr.position.y + sr.size.y * 0.42), 110.0 * S, ghost_flash * 0.92)
		text_center("BOO!", Vector2(W / 2.0, sr.position.y + sr.size.y * 0.42 - 150.0 * S), 54.0 * S,
			Color(1, 1, 1, ghost_flash), 300.0 * S)
	# message panel
	var my: float = sr.position.y + sr.size.y + 20.0 * S
	var mr := Rect2(margin(), my, W - 2.0 * margin(), 132.0 * S)
	panel(mr)
	draw_wrapped(message, W / 2.0, mr.position.y + 40.0 * S, 27.0 * S, Color.WHITE, mr.size.x - 56.0 * S, 1.25)
	# inventory bar
	var iy: float = mr.position.y + mr.size.y + 18.0 * S
	text_left("BAG:", Vector2(margin(), iy + 34.0 * S), 26.0 * S, Color(1, 1, 1, 0.85))
	inv_rects.clear()
	if inventory.is_empty():
		text_left("(empty — search the room!)", Vector2(margin() + 92.0 * S, iy + 34.0 * S), 25.0 * S, Color(1, 1, 1, 0.6))
	var ix: float = margin() + 92.0 * S
	for item in inventory:
		var label: String = str(ITEM_NAMES[str(item)])
		var bw: float = 66.0 * S + float(label.length()) * 13.5 * S
		if ix + bw > W - margin():
			ix = margin() + 92.0 * S
			iy += 82.0 * S
		var rect2 := Rect2(ix, iy, bw, 68.0 * S)
		var is_sel: bool = selected == str(item)
		rr(rect2, col("accent") if is_sel else Color(1, 1, 1, 0.16), 18.0 * S,
			Color.WHITE if is_sel else Color(1, 1, 1, 0.3), 3 if is_sel else 1)
		text_center(("🔑 " if str(item).ends_with("key") or item in ["brass", "silver", "iron", "exit"] else "✦ ") + label,
			rect2.get_center(), 24.0 * S, Color("#3a2a00") if is_sel else Color.WHITE, bw)
		inv_rects.append({"rect": rect2, "item": str(item)})
		ix += bw + 14.0 * S
	if selected != "":
		text_center(str(ITEM_NAMES[selected]) + " selected — tap its target", Vector2(W / 2.0, bottom_y() - 22.0 * S),
			24.0 * S, col("accent"), W - 60.0 * S)
