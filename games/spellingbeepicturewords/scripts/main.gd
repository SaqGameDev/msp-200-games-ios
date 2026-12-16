extends "res://scripts/framework.gd"
# Spelling Bee Picture Words — look at the picture, tap letters to spell it.
# 36 original procedurally-drawn picture subjects.

const BANK := [
	["CAT", "cat", "It purrs and says meow"], ["DOG", "dog", "It barks and wags its tail"],
	["FISH", "fish", "It swims in the water"], ["BIRD", "bird", "It flies with wings"],
	["FROG", "frog", "It hops and croaks"], ["BEAR", "bear", "Big furry animal that loves honey"],
	["BEE", "bee", "It buzzes and makes honey"], ["EGG", "egg", "A chick hatches from this"],
	["SUN", "sun", "It shines in the daytime sky"], ["MOON", "moon", "It glows in the night sky"],
	["STAR", "star", "It twinkles far away at night"], ["TREE", "tree", "It has leaves and branches"],
	["APPLE", "apple", "Crunchy red fruit"], ["CAKE", "cake", "Sweet treat with candles"],
	["BOAT", "boat", "It sails on the sea"], ["HOUSE", "house", "People live inside this"],
	["FLOWER", "flower", "Colourful plant that blooms"], ["BANANA", "banana", "Long yellow fruit monkeys love"],
	["TURTLE", "turtle", "Slow animal with a hard shell"], ["RABBIT", "rabbit", "It hops and has long ears"],
	["PENGUIN", "penguin", "Black-and-white bird that swims"], ["ELEPHANT", "elephant", "Huge animal with a long trunk"],
	["BUTTERFLY", "butterfly", "Insect with pretty wings"], ["PUMPKIN", "pumpkin", "Big orange autumn vegetable"],
	["MUSHROOM", "mushroom", "It grows in the forest with a cap"], ["SNOWMAN", "snowman", "Built from snow with a carrot nose"],
	["TRAIN", "train", "It travels along railway tracks"], ["PLANE", "plane", "It flies people through the sky"],
	["KITE", "kite", "It dances in the wind on a string"], ["BALL", "ball", "Round toy you bounce and kick"],
	["HAT", "hat", "You wear it on your head"], ["KEY", "key", "It unlocks a door"],
	["BELL", "bell", "It rings ding-dong"], ["DRUM", "drum", "You bang it to make music"],
	["SNAKE", "snake", "Long animal that slithers"], ["CAR", "car", "It drives on the road"],
]

var deck: Array = []
var deck_at: int = 0
var word: String = ""
var subject: String = "bee"
var clue: String = ""
var tiles: Array = [] # {letter, used, flash}
var placed: int = 0 # letters correctly placed
var solved: int = 0
var target: int = 6
var hearts: int = 3
var mistakes: int = 0
var streak: int = 0
var hints_left: int = 3
var hint_tile: int = -1
var ended: bool = false
var celebrate: float = 0.0
var pending_next: bool = false

func config() -> Dictionary:
	return {
		"title": "Spelling Bee Picture Words",
		"tagline": "Look at the picture and spell the word!",
		"howto": "Look at the picture and read Buzzy the bee's clue. Tap the letter tiles in order to spell the word.\n\nThree wrong taps in one word cost a heart. HINT makes the next correct tile glow. Spell the target number of picture words to win!",
		"seed": 12545, "sfx_base": 700.0,
		"music_notes": [523.3, 659.3, 784.0, 659.3, 587.3, 659.3],
		"palette": {"bg_top": Color("#166534"), "bg_bottom": Color("#65a30d"), "accent": Color("#facc15"), "accent2": Color("#fb923c"), "panel": Color("#14532d")},
	}

func game_start() -> void:
	deck.clear()
	for i in BANK.size():
		deck.append(i)
	deck.shuffle()
	deck_at = 0
	solved = 0
	target = mini(5 + level, 9)
	hearts = 3
	streak = 0
	hints_left = 3
	ended = false
	celebrate = 0.0
	pending_next = false
	_next_word()
	set_hint("Tap letters in order to spell the picture!")

func _next_word() -> void:
	var min_len := mini(3 + level + solved / 3, 7)
	var max_len := mini(5 + level + solved / 2, 9)
	var chosen: Array = BANK[deck[deck_at % deck.size()]]
	for pass_i in 2:
		var done := false
		for step in deck.size():
			var idx: int = deck[(deck_at + step) % deck.size()]
			var w: String = BANK[idx][0]
			if pass_i == 1 or (w.length() >= min_len and w.length() <= max_len):
				chosen = BANK[idx]
				deck_at = (deck_at + step + 1) % deck.size()
				done = true
				break
		if done:
			break
	_setup_word(chosen)

func _setup_word(entry: Array) -> void:
	word = entry[0]
	subject = entry[1]
	clue = entry[2]
	placed = 0
	mistakes = 0
	hint_tile = -1
	pending_next = false
	celebrate = 0.0
	var letters: Array = []
	for i in word.length():
		letters.append(word[i])
	var decoys := 2 + mini(level, 3)
	var alphabet := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
	var guard := 0
	while decoys > 0 and guard < 80:
		guard += 1
		var ch := alphabet[rng.randi_range(0, 25)]
		# Decoys avoid the word's letters so every tile has one clear job.
		if ch not in word:
			letters.append(ch)
			decoys -= 1
	letters.shuffle()
	tiles.clear()
	for ch in letters:
		tiles.append({"letter": ch, "used": false, "flash": 0.0})

func _tap_tile(i: int) -> void:
	if ended or pending_next or bool(tiles[i]["used"]):
		return
	var ch: String = tiles[i]["letter"]
	if placed < word.length() and ch == word[placed]:
		tiles[i]["used"] = true
		placed += 1
		hint_tile = -1
		add_score(10)
		play_sfx("pop", 1.0 + float(placed) * 0.08)
		burst(Vector2(W / 2.0, H * 0.47), col("accent"), 8, 180.0)
		if placed >= word.length():
			solved += 1
			streak += 1
			var pts := 60 + word.length() * 10 + streak * 5
			add_score(pts)
			play_sfx("match", 1.15)
			burst(Vector2(W / 2.0, H * 0.30), col("accent2"), 26, 300.0)
			floater(Vector2(W / 2.0, H * 0.42), word + " +" + str(pts), col("accent"))
			if solved >= target:
				ended = true
				var bonus := hearts * 100
				add_score(bonus)
				finish_game(true, "You spelled " + str(solved) + " picture words! Buzzy is buzzing with pride. Heart bonus +" + str(bonus) + ".", "Spelling Bee Star!")
			else:
				set_hint("Yes! That spells " + word + "!")
				celebrate = 1.3
				pending_next = true
	else:
		mistakes += 1
		streak = 0
		tiles[i]["flash"] = 0.6
		add_shake(5.0)
		play_sfx("hit", 0.85)
		if mistakes >= 3:
			hearts -= 1
			mistakes = 0
			play_sfx("explode", 0.65)
			if hearts <= 0:
				ended = true
				finish_game(false, "Out of hearts! The picture was " + word + ". You spelled " + str(solved) + " of " + str(target) + " words.", "Bee Back Soon!")
			else:
				set_hint("Three wrong taps cost a heart. Hearts left: " + str(hearts))
		else:
			set_hint("Not that letter — wrong taps " + str(mistakes) + "/3")

func game_button(id: String) -> bool:
	if state != State.PLAY or ended:
		return false
	if id.begins_with("tile_"):
		_tap_tile(int(id.substr(5)))
		return true
	if id == "hintbtn":
		_do_hint()
		return true
	return false

func _do_hint() -> void:
	if hints_left <= 0 or pending_next:
		set_hint("No hints left!")
		play_sfx("hit", 0.8)
		return
	if placed >= word.length():
		return
	for i in tiles.size():
		if not bool(tiles[i]["used"]) and str(tiles[i]["letter"]) == word[placed]:
			hints_left -= 1
			add_score(-15)
			hint_tile = i
			play_sfx("coin", 0.95)
			set_hint("The glowing tile is next! (-15)")
			return

func game_key(keycode: int, pressed: bool) -> void:
	if not pressed or ended:
		return
	if keycode >= KEY_A and keycode <= KEY_Z:
		var ch := char(keycode)
		for i in tiles.size():
			if not bool(tiles[i]["used"]) and str(tiles[i]["letter"]) == ch:
				_tap_tile(i)
				return

func game_update(delta: float) -> void:
	for t in tiles:
		if float(t["flash"]) > 0.0:
			t["flash"] = float(t["flash"]) - delta
	if pending_next and not ended:
		celebrate -= delta
		if celebrate <= 0.0:
			_next_word()

func setup_demo() -> void:
	_setup_word(["ELEPHANT", "elephant", "Huge animal with a long trunk"])
	solved = 3
	target = 6
	hearts = 3
	streak = 3
	score = 390
	hints_left = 2
	# Place E-L-E correctly.
	for want in ["E", "L", "E"]:
		for i in tiles.size():
			if not bool(tiles[i]["used"]) and str(tiles[i]["letter"]) == want:
				tiles[i]["used"] = true
				placed += 1
				break

func draw_emblem(c: Vector2, r: float) -> void:
	_draw_bee(c + Vector2(-r * 0.15, -r * 0.1), r * 0.72)
	var letters := "BEE"
	for i in 3:
		var p := c + Vector2((i - 1) * r * 0.55, r * 0.82)
		rr(Rect2(p - Vector2(r * 0.24, r * 0.24), Vector2(r * 0.48, r * 0.48)), Color("#fff8e7"), r * 0.08, col("accent2"), 3)
		text_center(letters[i], p, r * 0.34, Color("#713f12"), r * 0.48)
	for i in 5:
		var a := i * 2.4
		draw_circle(c + Vector2(cos(a) * r * 0.95, sin(a) * r * 0.8 - r * 0.25), r * 0.07, Color("#f9a8d4"))

func _draw_bee(c: Vector2, r: float) -> void:
	var bob := sin(time * 3.0) * r * 0.05
	c += Vector2(0, bob)
	# wings
	for sx in [-1.0, 1.0]:
		draw_circle(c + Vector2(sx * r * 0.42, -r * 0.52), r * 0.34, Color(0.85, 0.95, 1.0, 0.75))
	# body
	draw_circle(c, r * 0.62, Color("#facc15"))
	draw_arc(c, r * 0.62, 0, TAU, 40, Color("#713f12"), r * 0.05)
	for off in [-0.28, 0.05, 0.36]:
		var x: float = c.x + float(off) * r
		var half := sqrt(maxf(0.0, pow(r * 0.62, 2.0) - pow(off * r, 2.0))) * 0.92
		draw_line(Vector2(x, c.y - half), Vector2(x, c.y + half), Color("#713f12"), r * 0.16)
	# face
	for sx in [-1.0, 1.0]:
		draw_circle(c + Vector2(sx * r * 0.2, -r * 0.14), r * 0.09, Color("#1f2937"))
		draw_circle(c + Vector2(sx * r * 0.17, -r * 0.18), r * 0.03, Color.WHITE)
		draw_circle(c + Vector2(sx * r * 0.38, r * 0.06), r * 0.11, Color(0.98, 0.55, 0.55, 0.65))
	draw_arc(c + Vector2(0, r * 0.02), r * 0.2, PI * 0.15, PI * 0.85, 20, Color("#713f12"), r * 0.05)
	# antennae + stinger
	for sx in [-1.0, 1.0]:
		draw_line(c + Vector2(sx * r * 0.18, -r * 0.55), c + Vector2(sx * r * 0.4, -r * 0.85), Color("#713f12"), r * 0.05)
		draw_circle(c + Vector2(sx * r * 0.42, -r * 0.88), r * 0.09, Color("#fb923c"))
	draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.58, -r * 0.12), c + Vector2(r * 0.9, 0), c + Vector2(r * 0.58, r * 0.12)]), Color("#713f12"))

func _hearts(p: Vector2) -> void:
	for i in 3:
		var hp := p + Vector2(i * 48.0 * S, 0)
		var colr := Color("#fb7185") if i < hearts else Color(1, 1, 1, 0.22)
		draw_circle(hp + Vector2(-10, -4) * S, 12.0 * S, colr)
		draw_circle(hp + Vector2(10, -4) * S, 12.0 * S, colr)
		draw_colored_polygon(PackedVector2Array([hp + Vector2(-20, 2) * S, hp + Vector2(20, 2) * S, hp + Vector2(0, 26) * S]), colr)

func game_draw() -> void:
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	chip(Rect2(margin(), top_y() + 68.0 * S, 230.0 * S, 52.0 * S), "WORDS  " + str(solved) + "/" + str(target), 25.0)
	chip(Rect2(W - margin() - 230.0 * S, top_y() + 68.0 * S, 230.0 * S, 52.0 * S), "STREAK  x" + str(streak), 25.0)
	# picture panel
	var pic := Rect2(margin(), top_y() + 136.0 * S, W - 2.0 * margin(), 348.0 * S)
	rr(pic, Color("#bae6fd"), 28.0 * S, Color.WHITE, 3)
	# ground + sun + clouds inside picture
	draw_circle(pic.position + Vector2(64, 58) * S, 30.0 * S, Color("#fde047"))
	for cx in [0.38, 0.78]:
		var cp := pic.position + Vector2(pic.size.x * cx, 52.0 * S)
		draw_circle(cp, 24.0 * S, Color.WHITE)
		draw_circle(cp + Vector2(28, 6) * S, 18.0 * S, Color.WHITE)
		draw_circle(cp + Vector2(-28, 8) * S, 17.0 * S, Color.WHITE)
	rr(Rect2(pic.position + Vector2(0, pic.size.y - 64.0 * S), Vector2(pic.size.x, 64.0 * S)), Color("#86efac"), 20.0 * S)
	for i in 7:
		var fx := pic.position.x + pic.size.x * (0.07 + 0.145 * i)
		draw_circle(Vector2(fx, pic.end.y - 26.0 * S), 8.0 * S, [Color("#f9a8d4"), Color("#fde047"), Color.WHITE][i % 3])
	_draw_subject(subject, Vector2(W / 2.0 - 40.0 * S, pic.position.y + 178.0 * S), 118.0 * S)
	_draw_bee(Vector2(pic.end.x - 92.0 * S, pic.position.y + 128.0 * S), 62.0 * S)
	_hearts(Vector2(pic.position.x + 38.0 * S, pic.position.y + 40.0 * S))
	# clue speech bar
	var clue_rect := Rect2(margin(), pic.end.y + 18.0 * S, W - 2.0 * margin(), 62.0 * S)
	rr(clue_rect, Color(0, 0, 0, 0.32), 20.0 * S, Color(1, 1, 1, 0.3), 2)
	text_center("Buzzy says: " + clue, clue_rect.get_center(), 28.0 * S, Color.WHITE, clue_rect.size.x - 32.0 * S)
	# answer slots
	var n := word.length()
	var slot := minf(72.0 * S, (W - 2.0 * margin()) / float(n) - 8.0 * S)
	var total := n * slot + (n - 1) * 8.0 * S
	var sx := W / 2.0 - total / 2.0
	var sy := clue_rect.end.y + 28.0 * S
	for i in n:
		var rect := Rect2(sx + i * (slot + 8.0 * S), sy, slot, slot * 1.08)
		var bg := Color(1, 1, 1, 0.16)
		if i < placed:
			bg = Color("#bbf7d0")
		elif i == placed:
			bg = Color("#fef08a")
		rr(rect, bg, 13.0 * S, Color.WHITE, 2)
		if i < placed:
			text_center(word[i], rect.get_center(), slot * 0.6, Color("#14532d"), slot)
		else:
			text_center("_", rect.get_center() + Vector2(0, 8.0 * S), slot * 0.52, Color(1, 1, 1, 0.75), slot)
	# letter tiles
	var m := tiles.size()
	var per_row := 5 if m > 5 else m
	var tile := 92.0 * S
	var rows_n := int(ceil(float(m) / float(per_row)))
	var ty := sy + slot * 1.08 + 40.0 * S
	for i in m:
		var row_i := i / per_row
		var col_i := i % per_row
		var in_row := mini(per_row, m - row_i * per_row)
		var row_w := in_row * tile + (in_row - 1) * 14.0 * S
		var x := W / 2.0 - row_w / 2.0 + col_i * (tile + 14.0 * S)
		var y := ty + row_i * (tile + 16.0 * S)
		var rect := Rect2(x, y, tile, tile)
		if bool(tiles[i]["used"]):
			rr(rect, Color(1, 1, 1, 0.10), 18.0 * S, Color(1, 1, 1, 0.18), 2)
			text_center(str(tiles[i]["letter"]), rect.get_center(), 44.0 * S, Color(1, 1, 1, 0.28), tile)
		else:
			var bg := Color("#fff8e7")
			if float(tiles[i]["flash"]) > 0.0:
				bg = Color("#fca5a5")
			elif i == hint_tile:
				var pulse := 0.5 + 0.5 * sin(time * 7.0)
				bg = Color("#fef08a").lerp(Color("#facc15"), pulse)
				draw_circle(rect.get_center(), tile * 0.68, Color(1, 0.9, 0.3, 0.35))
			add_button("tile_" + str(i), rect, str(tiles[i]["letter"]), bg, Color("#713f12"), 46.0)
	# controls + progress
	var cy := ty + rows_n * (tile + 16.0 * S) + 22.0 * S
	add_button("hintbtn", Rect2(W / 2.0 - 170.0 * S, cy, 340.0 * S, 72.0 * S), "HINT (" + str(hints_left) + ")", col("accent"), Color("#451a03"), 29.0)
	var dy := cy + 108.0 * S
	for i in target:
		var p := Vector2(W / 2.0 + (float(i) - float(target - 1) / 2.0) * 42.0 * S, dy)
		draw_circle(p, 14.0 * S, col("accent") if i < solved else Color(1, 1, 1, 0.25))
		if i < solved:
			text_center("★", p, 19.0 * S, Color("#713f12"), 30.0 * S)

# ---------- procedural picture subjects (c = centre, r = size) ----------
func _eye(p: Vector2, r: float) -> void:
	draw_circle(p, r, Color.WHITE)
	draw_circle(p, r * 0.55, Color("#1f2937"))
	draw_circle(p + Vector2(r * 0.2, -r * 0.2), r * 0.18, Color.WHITE)

func _smile(c: Vector2, r: float, colr: Color = Color("#1f2937")) -> void:
	draw_arc(c, r, PI * 0.15, PI * 0.85, 20, colr, maxf(3.0, r * 0.22))

func _draw_subject(kind: String, c: Vector2, r: float) -> void:
	match kind:
		"cat":
			for sx in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([c + Vector2(sx * r * 0.62, -r * 0.42), c + Vector2(sx * r * 0.78, -r * 1.0), c + Vector2(sx * r * 0.18, -r * 0.72)]), Color("#fb923c"))
				draw_colored_polygon(PackedVector2Array([c + Vector2(sx * r * 0.58, -r * 0.55), c + Vector2(sx * r * 0.68, -r * 0.86), c + Vector2(sx * r * 0.32, -r * 0.68)]), Color("#f9a8d4"))
			draw_circle(c, r * 0.78, Color("#fb923c"))
			for i in 3:
				draw_line(c + Vector2((i - 1) * r * 0.3, -r * 0.74), c + Vector2((i - 1) * r * 0.3, -r * 0.48), Color("#c2410c"), r * 0.09)
			_eye(c + Vector2(-r * 0.3, -r * 0.12), r * 0.14)
			_eye(c + Vector2(r * 0.3, -r * 0.12), r * 0.14)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.11, r * 0.14), c + Vector2(r * 0.11, r * 0.14), c + Vector2(0, r * 0.3)]), Color("#ec4899"))
			_smile(c + Vector2(0, r * 0.3), r * 0.2)
			for sx in [-1.0, 1.0]:
				for i in 3:
					draw_line(c + Vector2(sx * r * 0.42, r * (0.12 + i * 0.13)), c + Vector2(sx * r * 0.95, r * (0.02 + i * 0.16)), Color.WHITE, r * 0.04)
		"dog":
			for sx in [-1.0, 1.0]:
				draw_circle(c + Vector2(sx * r * 0.72, -r * 0.18), r * 0.34, Color("#92400e"))
			draw_circle(c, r * 0.76, Color("#d6a05a"))
			draw_circle(c + Vector2(r * 0.34, -r * 0.34), r * 0.3, Color("#92400e"))
			_eye(c + Vector2(-r * 0.3, -r * 0.18), r * 0.14)
			_eye(c + Vector2(r * 0.3, -r * 0.18), r * 0.14)
			draw_circle(c + Vector2(0, r * 0.34), r * 0.38, Color("#f5deb3"))
			draw_circle(c + Vector2(0, r * 0.18), r * 0.16, Color("#1f2937"))
			_smile(c + Vector2(0, r * 0.36), r * 0.22)
			rr(Rect2(c + Vector2(-r * 0.13, r * 0.52), Vector2(r * 0.26, r * 0.34)), Color("#f472b6"), r * 0.12)
		"fish":
			draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.45, 0), c + Vector2(r * 1.05, -r * 0.55), c + Vector2(r * 1.05, r * 0.55)]), Color("#f97316"))
			draw_circle(c - Vector2(r * 0.12, 0), r * 0.62, Color("#38bdf8"))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.1, -r * 0.5), c + Vector2(r * 0.25, -r * 0.85), c + Vector2(r * 0.35, -r * 0.42)]), Color("#f97316"))
			for i in 3:
				draw_arc(c + Vector2(r * (0.02 + i * 0.2), 0), r * 0.4, -PI / 2.4, PI / 2.4, 18, Color("#0284c7"), r * 0.06)
			_eye(c + Vector2(-r * 0.42, -r * 0.16), r * 0.15)
			draw_arc(c + Vector2(-r * 0.62, r * 0.16), r * 0.16, PI * 0.1, PI * 0.8, 16, Color("#075985"), r * 0.06)
			for i in 3:
				draw_arc(c + Vector2(-r * (0.75 + i * 0.22), -r * (0.55 + i * 0.24)), r * 0.11, 0, TAU, 20, Color(1, 1, 1, 0.8), r * 0.04)
		"bird":
			draw_circle(c + Vector2(0, r * 0.08), r * 0.68, Color("#38bdf8"))
			draw_circle(c + Vector2(r * 0.34, -r * 0.48), r * 0.42, Color("#38bdf8"))
			draw_circle(c + Vector2(r * 0.08, r * 0.3), r * 0.42, Color("#e0f2fe"))
			draw_circle(c + Vector2(-r * 0.34, r * 0.02), r * 0.36, Color("#0284c7"))
			draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.68, -r * 0.56), c + Vector2(r * 1.08, -r * 0.4), c + Vector2(r * 0.68, -r * 0.28)]), Color("#f59e0b"))
			_eye(c + Vector2(r * 0.44, -r * 0.56), r * 0.13)
			for i in 3:
				draw_line(c + Vector2(r * 0.3, -r * 0.84), c + Vector2(r * (0.12 + i * 0.18), -r * 1.12), Color("#0284c7"), r * 0.07)
			for sx in [-1.0, 1.0]:
				draw_line(c + Vector2(sx * r * 0.18, r * 0.72), c + Vector2(sx * r * 0.18, r * 0.98), Color("#f59e0b"), r * 0.07)
		"frog":
			for sx in [-1.0, 1.0]:
				draw_circle(c + Vector2(sx * r * 0.42, -r * 0.62), r * 0.27, Color("#22c55e"))
				_eye(c + Vector2(sx * r * 0.42, -r * 0.66), r * 0.18)
				draw_circle(c + Vector2(sx * r * 0.78, r * 0.62), r * 0.3, Color("#16a34a"))
			draw_circle(c, r * 0.74, Color("#4ade80"))
			draw_circle(c + Vector2(0, r * 0.34), r * 0.44, Color("#dcfce7"))
			_smile(c + Vector2(0, -r * 0.12), r * 0.42, Color("#166534"))
			for sx in [-1.0, 1.0]:
				draw_circle(c + Vector2(sx * r * 0.56, r * 0.1), r * 0.13, Color(0.98, 0.55, 0.55, 0.7))
		"bear":
			for sx in [-1.0, 1.0]:
				draw_circle(c + Vector2(sx * r * 0.58, -r * 0.6), r * 0.3, Color("#92400e"))
				draw_circle(c + Vector2(sx * r * 0.58, -r * 0.6), r * 0.16, Color("#d6a05a"))
			draw_circle(c, r * 0.78, Color("#b45309"))
			_eye(c + Vector2(-r * 0.3, -r * 0.2), r * 0.13)
			_eye(c + Vector2(r * 0.3, -r * 0.2), r * 0.13)
			draw_circle(c + Vector2(0, r * 0.3), r * 0.4, Color("#f5deb3"))
			draw_circle(c + Vector2(0, r * 0.14), r * 0.17, Color("#1f2937"))
			_smile(c + Vector2(0, r * 0.34), r * 0.22)
		"bee":
			_draw_bee(c, r * 1.05)
		"egg":
			draw_circle(c + Vector2(0, r * 0.22), r * 0.66, Color("#fff7ed"))
			draw_circle(c + Vector2(0, -r * 0.34), r * 0.48, Color("#fff7ed"))
			draw_arc(c + Vector2(0, r * 0.1), r * 0.62, 0, TAU, 40, Color("#d6c7b2"), r * 0.05)
			# chick peeking
			draw_circle(c + Vector2(0, -r * 0.52), r * 0.34, Color("#fde047"))
			_eye(c + Vector2(-r * 0.14, -r * 0.58), r * 0.09)
			_eye(c + Vector2(r * 0.14, -r * 0.58), r * 0.09)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.1, -r * 0.42), c + Vector2(r * 0.1, -r * 0.42), c + Vector2(0, -r * 0.26)]), Color("#f97316"))
			var crack := PackedVector2Array()
			for i in 7:
				crack.append(c + Vector2(-r * 0.6 + i * r * 0.2, -r * 0.18 + (r * 0.14 if i % 2 == 0 else -r * 0.05)))
			draw_polyline(crack, Color("#d6c7b2"), r * 0.05)
		"sun":
			for i in 12:
				var a := i * TAU / 12.0 + time * 0.15
				draw_line(c + Vector2(cos(a), sin(a)) * r * 0.72, c + Vector2(cos(a), sin(a)) * r * 1.02, Color("#f59e0b"), r * 0.13)
			draw_circle(c, r * 0.7, Color("#fde047"))
			draw_circle(c, r * 0.56, Color("#fef08a"))
			_eye(c + Vector2(-r * 0.22, -r * 0.1), r * 0.11)
			_eye(c + Vector2(r * 0.22, -r * 0.1), r * 0.11)
			_smile(c + Vector2(0, r * 0.08), r * 0.3, Color("#b45309"))
			for sx in [-1.0, 1.0]:
				draw_circle(c + Vector2(sx * r * 0.4, r * 0.14), r * 0.11, Color(0.98, 0.55, 0.55, 0.7))
		"moon":
			draw_circle(c, r * 0.8, Color("#fde68a"))
			draw_circle(c + Vector2(r * 0.42, -r * 0.22), r * 0.66, Color("#bae6fd"))
			for p in [Vector2(-0.42, -0.3), Vector2(-0.55, 0.22), Vector2(-0.18, 0.48)]:
				draw_circle(c + p * r, r * 0.13, Color("#f59e0b"))
			_eye(c + Vector2(-r * 0.34, -r * 0.05), r * 0.1)
			_smile(c + Vector2(-r * 0.3, r * 0.18), r * 0.16, Color("#b45309"))
			for p in [Vector2(0.75, -0.75), Vector2(0.95, 0.1), Vector2(0.6, 0.8)]:
				var sp: Vector2 = c + Vector2(p) * r
				draw_colored_polygon(PackedVector2Array([sp + Vector2(0, -r * 0.16), sp + Vector2(r * 0.05, -r * 0.05), sp + Vector2(r * 0.16, 0), sp + Vector2(r * 0.05, r * 0.05), sp + Vector2(0, r * 0.16), sp + Vector2(-r * 0.05, r * 0.05), sp + Vector2(-r * 0.16, 0), sp + Vector2(-r * 0.05, -r * 0.05)]), Color("#facc15"))
		"star":
			var pts := PackedVector2Array()
			for i in 10:
				var a := -PI / 2.0 + i * PI / 5.0
				var rad := r * 0.95 if i % 2 == 0 else r * 0.45
				pts.append(c + Vector2(cos(a), sin(a)) * rad)
			draw_colored_polygon(pts, Color("#facc15"))
			_eye(c + Vector2(-r * 0.18, -r * 0.08), r * 0.1)
			_eye(c + Vector2(r * 0.18, -r * 0.08), r * 0.1)
			_smile(c + Vector2(0, r * 0.1), r * 0.22, Color("#b45309"))
		"tree":
			rr(Rect2(c + Vector2(-r * 0.14, r * 0.2), Vector2(r * 0.28, r * 0.8)), Color("#92400e"), r * 0.06)
			for p in [Vector2(0, -0.62), Vector2(-0.48, -0.18), Vector2(0.48, -0.18), Vector2(0, -0.05)]:
				draw_circle(c + p * r, r * 0.46, Color("#22c55e"))
			for p in [Vector2(-0.4, -0.5), Vector2(0.35, -0.72), Vector2(0.05, -0.2), Vector2(-0.55, 0.05), Vector2(0.55, 0.02)]:
				draw_circle(c + p * r, r * 0.11, Color("#ef4444"))
				draw_circle(c + p * r + Vector2(-r * 0.04, -r * 0.04), r * 0.035, Color.WHITE)
		"apple":
			draw_circle(c + Vector2(-r * 0.34, r * 0.12), r * 0.52, Color("#ef4444"))
			draw_circle(c + Vector2(r * 0.34, r * 0.12), r * 0.52, Color("#ef4444"))
			draw_circle(c + Vector2(0, r * 0.34), r * 0.52, Color("#ef4444"))
			draw_line(c + Vector2(0, -r * 0.32), c + Vector2(r * 0.12, -r * 0.72), Color("#92400e"), r * 0.1)
			draw_circle(c + Vector2(r * 0.42, -r * 0.66), r * 0.26, Color("#22c55e"))
			draw_circle(c + Vector2(-r * 0.42, -r * 0.12), r * 0.16, Color(1, 1, 1, 0.55))
			_eye(c + Vector2(-r * 0.22, r * 0.12), r * 0.1)
			_eye(c + Vector2(r * 0.22, r * 0.12), r * 0.1)
			_smile(c + Vector2(0, r * 0.3), r * 0.2, Color("#7f1d1d"))
		"cake":
			rr(Rect2(c + Vector2(-r * 0.85, r * 0.72), Vector2(r * 1.7, r * 0.14)), Color("#cbd5e1"), r * 0.06)
			rr(Rect2(c + Vector2(-r * 0.72, r * 0.08), Vector2(r * 1.44, r * 0.66)), Color("#fbcfe8"), r * 0.08)
			rr(Rect2(c + Vector2(-r * 0.72, r * 0.08), Vector2(r * 1.44, r * 0.24)), Color("#ec4899"), r * 0.08)
			for i in 6:
				draw_circle(c + Vector2(-r * 0.6 + i * r * 0.24, r * 0.34), r * 0.11, Color("#ec4899"))
			rr(Rect2(c + Vector2(-r * 0.5, -r * 0.42), Vector2(r * 1.0, r * 0.52)), Color("#fef3c7"), r * 0.08)
			rr(Rect2(c + Vector2(-r * 0.5, -r * 0.42), Vector2(r * 1.0, r * 0.2)), Color("#f472b6"), r * 0.08)
			for i in 3:
				var x := c.x + (i - 1) * r * 0.34
				rr(Rect2(Vector2(x - r * 0.06, c.y - r * 0.86), Vector2(r * 0.12, r * 0.44)), Color("#38bdf8"), r * 0.04)
				draw_circle(Vector2(x, c.y - r * 0.98), r * 0.11, Color("#f97316"))
				draw_circle(Vector2(x, c.y - r * 0.98), r * 0.055, Color("#fde047"))
			for p in [Vector2(-0.45, 0.52), Vector2(0.0, 0.58), Vector2(0.45, 0.52)]:
				draw_circle(c + p * r, r * 0.09, Color("#ef4444"))
		"boat":
			draw_line(c + Vector2(0, -r * 0.95), c + Vector2(0, r * 0.42), Color("#92400e"), r * 0.09)
			draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.06, -r * 0.92), c + Vector2(r * 0.06, r * 0.3), c + Vector2(r * 0.78, r * 0.3)]), Color.WHITE)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.06, -r * 0.72), c + Vector2(-r * 0.06, r * 0.3), c + Vector2(-r * 0.62, r * 0.3)]), Color("#fda4af"))
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 0.95), c + Vector2(r * 0.42, -r * 0.84), c + Vector2(0, -r * 0.72)]), Color("#ef4444"))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.95, r * 0.42), c + Vector2(r * 0.95, r * 0.42), c + Vector2(r * 0.62, r * 0.88), c + Vector2(-r * 0.62, r * 0.88)]), Color("#b45309"))
			rr(Rect2(c + Vector2(-r * 0.95, r * 0.42), Vector2(r * 1.9, r * 0.16)), Color("#92400e"), r * 0.05)
			for i in 4:
				draw_arc(c + Vector2(-r * 0.75 + i * r * 0.5, r * 1.02), r * 0.24, PI, TAU, 18, Color("#0284c7"), r * 0.08)
		"house":
			rr(Rect2(c + Vector2(-r * 0.68, -r * 0.08), Vector2(r * 1.36, r * 0.95)), Color("#fef3c7"), r * 0.05)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.88, -r * 0.05), c + Vector2(0, -r * 0.92), c + Vector2(r * 0.88, -r * 0.05)]), Color("#dc2626"))
			rr(Rect2(c + Vector2(r * 0.38, -r * 0.82), Vector2(r * 0.26, r * 0.44)), Color("#9ca3af"), r * 0.04)
			rr(Rect2(c + Vector2(-r * 0.2, r * 0.22), Vector2(r * 0.4, r * 0.65)), Color("#92400e"), r * 0.14)
			draw_circle(c + Vector2(r * 0.1, r * 0.56), r * 0.05, Color("#facc15"))
			for sx in [-1.0, 1.0]:
				rr(Rect2(c + Vector2(sx * r * 0.52 - r * 0.17, r * 0.12), Vector2(r * 0.34, r * 0.34)), Color("#7dd3fc"), r * 0.04)
				draw_line(c + Vector2(sx * r * 0.52, r * 0.12), c + Vector2(sx * r * 0.52, r * 0.46), Color.WHITE, r * 0.05)
			draw_circle(c + Vector2(0, -r * 0.34), r * 0.17, Color("#7dd3fc"))
		"flower":
			draw_line(c + Vector2(0, r * 0.1), c + Vector2(0, r * 1.0), Color("#16a34a"), r * 0.11)
			draw_circle(c + Vector2(-r * 0.34, r * 0.58), r * 0.24, Color("#22c55e"))
			draw_circle(c + Vector2(r * 0.34, r * 0.76), r * 0.24, Color("#22c55e"))
			for i in 8:
				var a := i * TAU / 8.0 + sin(time * 1.5) * 0.05
				draw_circle(c + Vector2(0, -r * 0.42) + Vector2(cos(a), sin(a)) * r * 0.42, r * 0.3, Color("#f472b6"))
			draw_circle(c + Vector2(0, -r * 0.42), r * 0.34, Color("#facc15"))
			_eye(c + Vector2(-r * 0.13, -r * 0.5), r * 0.08)
			_eye(c + Vector2(r * 0.13, -r * 0.5), r * 0.08)
			_smile(c + Vector2(0, -r * 0.38), r * 0.16, Color("#b45309"))
		"banana":
			draw_arc(c + Vector2(-r * 0.1, -r * 0.55), r * 0.95, PI * 0.08, PI * 0.92, 36, Color("#facc15"), r * 0.42)
			draw_arc(c + Vector2(-r * 0.1, -r * 0.55), r * 0.95, PI * 0.14, PI * 0.86, 36, Color("#fde047"), r * 0.2)
			draw_line(c + Vector2(r * 0.78, -r * 0.38), c + Vector2(r * 0.95, -r * 0.72), Color("#65a30d"), r * 0.14)
			_eye(c + Vector2(-r * 0.28, r * 0.3), r * 0.09)
			_eye(c + Vector2(r * 0.08, r * 0.38), r * 0.09)
			_smile(c + Vector2(-r * 0.1, r * 0.42), r * 0.16, Color("#a16207"))
		"turtle":
			for p in [Vector2(-0.72, 0.52), Vector2(0.62, 0.52), Vector2(-0.78, -0.05)]:
				draw_circle(c + p * r, r * 0.24, Color("#4ade80"))
			draw_circle(c + Vector2(r * 0.88, -r * 0.18), r * 0.3, Color("#4ade80"))
			_eye(c + Vector2(r * 0.96, -r * 0.26), r * 0.1)
			_smile(c + Vector2(r * 0.92, -r * 0.1), r * 0.13, Color("#166534"))
			draw_circle(c + Vector2(-r * 0.08, 0), r * 0.74, Color("#16a34a"))
			draw_circle(c + Vector2(-r * 0.08, -r * 0.08), r * 0.56, Color("#65a30d"))
			for p in [Vector2(-0.08, -0.08), Vector2(-0.48, 0.18), Vector2(0.32, 0.18), Vector2(-0.42, -0.42), Vector2(0.28, -0.42)]:
				draw_circle(c + p * r, r * 0.19, Color("#a3e635"))
		"rabbit":
			for sx in [-1.0, 1.0]:
				draw_circle(c + Vector2(sx * r * 0.3, -r * 0.86), r * 0.22, Color("#e5e7eb"))
				draw_circle(c + Vector2(sx * r * 0.3, -r * 0.86), r * 0.11, Color("#f9a8d4"))
			draw_circle(c + Vector2(0, r * 0.18), r * 0.68, Color("#f3f4f6"))
			_eye(c + Vector2(-r * 0.26, r * 0.02), r * 0.12)
			_eye(c + Vector2(r * 0.26, r * 0.02), r * 0.12)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.1, r * 0.28), c + Vector2(r * 0.1, r * 0.28), c + Vector2(0, r * 0.42)]), Color("#ec4899"))
			rr(Rect2(c + Vector2(-r * 0.11, r * 0.46), Vector2(r * 0.22, r * 0.26)), Color.WHITE, r * 0.04)
			draw_line(c + Vector2(0, r * 0.46), c + Vector2(0, r * 0.72), Color("#d1d5db"), r * 0.04)
			for sx in [-1.0, 1.0]:
				draw_circle(c + Vector2(sx * r * 0.46, r * 0.34), r * 0.12, Color(0.98, 0.55, 0.55, 0.65))
		"penguin":
			draw_circle(c + Vector2(0, r * 0.08), r * 0.72, Color("#1f2937"))
			draw_circle(c + Vector2(0, r * 0.3), r * 0.48, Color.WHITE)
			for sx in [-1.0, 1.0]:
				draw_line(c + Vector2(sx * r * 0.62, -r * 0.05), c + Vector2(sx * r * 0.92, r * 0.42), Color("#1f2937"), r * 0.24)
				rr(Rect2(c + Vector2(sx * r * 0.42 - r * 0.2, r * 0.78), Vector2(r * 0.4, r * 0.16)), Color("#f97316"), r * 0.07)
			_eye(c + Vector2(-r * 0.24, -r * 0.34), r * 0.12)
			_eye(c + Vector2(r * 0.24, -r * 0.34), r * 0.12)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.14, -r * 0.14), c + Vector2(r * 0.14, -r * 0.14), c + Vector2(0, r * 0.06)]), Color("#f97316"))
			rr(Rect2(c + Vector2(-r * 0.34, -r * 0.02), Vector2(r * 0.68, r * 0.16)), Color("#ef4444"), r * 0.07)
		"elephant":
			draw_circle(c + Vector2(-r * 0.52, -r * 0.05), r * 0.52, Color("#94a3b8"))
			draw_circle(c + Vector2(-r * 0.52, -r * 0.05), r * 0.36, Color("#cbd5e1"))
			draw_circle(c + Vector2(r * 0.08, 0), r * 0.72, Color("#a8b8cc"))
			# trunk
			var trunk := PackedVector2Array()
			for i in 9:
				var t := float(i) / 8.0
				trunk.append(c + Vector2(r * (0.62 + 0.3 * sin(t * PI * 0.8)), r * (-0.05 + t * 0.95)))
			draw_polyline(trunk, Color("#a8b8cc"), r * 0.3)
			draw_circle(trunk[trunk.size() - 1], r * 0.15, Color("#94a3b8"))
			_eye(c + Vector2(r * 0.28, -r * 0.28), r * 0.13)
			draw_arc(c + Vector2(r * 0.42, r * 0.28), r * 0.3, PI * 0.1, PI * 0.75, 18, Color.WHITE, r * 0.11)
			for sx in [-0.42, 0.34]:
				rr(Rect2(c + Vector2(sx * r - r * 0.17, r * 0.52), Vector2(r * 0.34, r * 0.44)), Color("#94a3b8"), r * 0.08)
		"butterfly":
			for sx in [-1.0, 1.0]:
				draw_circle(c + Vector2(sx * r * 0.52, -r * 0.34), r * 0.46, Color("#c084fc"))
				draw_circle(c + Vector2(sx * r * 0.48, r * 0.3), r * 0.38, Color("#f472b6"))
				draw_circle(c + Vector2(sx * r * 0.58, -r * 0.4), r * 0.15, Color("#facc15"))
				draw_circle(c + Vector2(sx * r * 0.5, r * 0.3), r * 0.11, Color("#38bdf8"))
				draw_line(c + Vector2(sx * r * 0.08, -r * 0.62), c + Vector2(sx * r * 0.42, -r * 1.0), Color("#4c1d95"), r * 0.05)
				draw_circle(c + Vector2(sx * r * 0.44, -r * 1.02), r * 0.08, Color("#facc15"))
			rr(Rect2(c + Vector2(-r * 0.14, -r * 0.62), Vector2(r * 0.28, r * 1.3)), Color("#4c1d95"), r * 0.13)
			_eye(c + Vector2(-r * 0.07, -r * 0.5), r * 0.06)
			_eye(c + Vector2(r * 0.07, -r * 0.5), r * 0.06)
		"pumpkin":
			for off in [-0.52, -0.26, 0.0, 0.26, 0.52]:
				draw_circle(c + Vector2(off * r, r * 0.14), r * 0.56, Color("#f97316") if int(absf(off) * 10.0) % 2 == 0 else Color("#ea580c"))
			draw_line(c + Vector2(0, -r * 0.42), c + Vector2(r * 0.14, -r * 0.82), Color("#166534"), r * 0.16)
			draw_circle(c + Vector2(r * 0.42, -r * 0.72), r * 0.2, Color("#22c55e"))
			for sx in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([c + Vector2(sx * r * 0.42, -r * 0.08), c + Vector2(sx * r * 0.16, -r * 0.08), c + Vector2(sx * r * 0.29, r * 0.16)]), Color("#451a03"))
			var mouth := PackedVector2Array()
			for i in 7:
				mouth.append(c + Vector2(-r * 0.54 + i * r * 0.18, r * 0.42 + (r * 0.16 if i % 2 == 0 else -r * 0.04)))
			draw_polyline(mouth, Color("#451a03"), r * 0.1)
		"mushroom":
			rr(Rect2(c + Vector2(-r * 0.3, -r * 0.05), Vector2(r * 0.6, r * 0.95)), Color("#fef3c7"), r * 0.2)
			draw_circle(c + Vector2(0, -r * 0.22), r * 0.82, Color("#ef4444"))
			rr(Rect2(c + Vector2(-r * 0.82, -r * 0.24), Vector2(r * 1.64, r * 0.3)), Color("#ef4444"), r * 0.14)
			for p in [Vector2(-0.45, -0.55), Vector2(0.1, -0.78), Vector2(0.52, -0.42), Vector2(-0.08, -0.34)]:
				draw_circle(c + p * r, r * 0.14, Color.WHITE)
			_eye(c + Vector2(-r * 0.14, r * 0.34), r * 0.08)
			_eye(c + Vector2(r * 0.14, r * 0.34), r * 0.08)
			_smile(c + Vector2(0, r * 0.46), r * 0.14, Color("#92400e"))
		"snowman":
			draw_circle(c + Vector2(0, r * 0.52), r * 0.56, Color.WHITE)
			draw_circle(c + Vector2(0, -r * 0.28), r * 0.42, Color.WHITE)
			draw_arc(c + Vector2(0, r * 0.52), r * 0.56, 0, TAU, 36, Color("#bae6fd"), r * 0.05)
			rr(Rect2(c + Vector2(-r * 0.42, -r * 0.78), Vector2(r * 0.84, r * 0.13)), Color("#1f2937"), r * 0.05)
			rr(Rect2(c + Vector2(-r * 0.27, -r * 1.14), Vector2(r * 0.54, r * 0.4)), Color("#1f2937"), r * 0.05)
			_eye(c + Vector2(-r * 0.16, -r * 0.38), r * 0.07)
			_eye(c + Vector2(r * 0.16, -r * 0.38), r * 0.07)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 0.3), c + Vector2(r * 0.52, -r * 0.2), c + Vector2(0, -r * 0.14)]), Color("#f97316"))
			rr(Rect2(c + Vector2(-r * 0.36, r * 0.02), Vector2(r * 0.72, r * 0.18)), Color("#ef4444"), r * 0.08)
			for i in 3:
				draw_circle(c + Vector2(0, r * (0.36 + i * 0.24)), r * 0.06, Color("#1f2937"))
			for sx in [-1.0, 1.0]:
				draw_line(c + Vector2(sx * r * 0.44, r * 0.34), c + Vector2(sx * r * 0.92, r * 0.02), Color("#92400e"), r * 0.08)
		"train":
			rr(Rect2(c + Vector2(-r * 0.9, -r * 0.28), Vector2(r * 1.25, r * 0.78)), Color("#ef4444"), r * 0.1)
			rr(Rect2(c + Vector2(r * 0.28, -r * 0.72), Vector2(r * 0.62, r * 1.22)), Color("#2563eb"), r * 0.1)
			rr(Rect2(c + Vector2(r * 0.4, -r * 0.58), Vector2(r * 0.38, r * 0.38)), Color("#bae6fd"), r * 0.05)
			rr(Rect2(c + Vector2(-r * 0.78, -r * 0.72), Vector2(r * 0.3, r * 0.46)), Color("#374151"), r * 0.05)
			for i in 3:
				draw_circle(c + Vector2(-r * 0.63 + i * r * 0.16, -r * (0.92 + i * 0.14)), r * (0.13 + i * 0.04), Color(1, 1, 1, 0.85))
			rr(Rect2(c + Vector2(-r * 0.98, r * 0.5), Vector2(r * 1.96, r * 0.16)), Color("#374151"), r * 0.05)
			for x in [-0.62, -0.05, 0.58]:
				draw_circle(c + Vector2(x * r, r * 0.78), r * 0.24, Color("#1f2937"))
				draw_circle(c + Vector2(x * r, r * 0.78), r * 0.1, Color("#9ca3af"))
			draw_line(c + Vector2(-r * 1.05, r * 1.04), c + Vector2(r * 1.05, r * 1.04), Color("#92400e"), r * 0.08)
		"plane":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.15, r * 0.05), c + Vector2(r * 0.25, -r * 0.72), c + Vector2(r * 0.62, -r * 0.72), c + Vector2(r * 0.42, r * 0.05)]), Color("#38bdf8"))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.05, r * 0.18), c + Vector2(r * 0.3, r * 0.82), c + Vector2(r * 0.62, r * 0.82), c + Vector2(r * 0.4, r * 0.18)]), Color("#0284c7"))
			rr(Rect2(c + Vector2(-r * 1.0, -r * 0.24), Vector2(r * 2.0, r * 0.52)), Color("#f1f5f9"), r * 0.26)
			draw_circle(c + Vector2(r * 0.92, r * 0.02), r * 0.27, Color("#f1f5f9"))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.92, -r * 0.2), c + Vector2(-r * 1.08, -r * 0.78), c + Vector2(-r * 0.62, -r * 0.78), c + Vector2(-r * 0.55, -r * 0.2)]), Color("#ef4444"))
			for i in 5:
				draw_circle(c + Vector2(-r * 0.45 + i * r * 0.3, -r * 0.02), r * 0.09, Color("#7dd3fc"))
			draw_line(c + Vector2(-r * 0.95, r * 0.16), c + Vector2(r * 0.85, r * 0.16), Color("#ef4444"), r * 0.09)
		"kite":
			var sway := sin(time * 2.0) * r * 0.06
			var k := c + Vector2(sway, -r * 0.3)
			draw_colored_polygon(PackedVector2Array([k + Vector2(0, -r * 0.72), k + Vector2(r * 0.52, 0), k + Vector2(0, r * 0.78), k + Vector2(-r * 0.52, 0)]), Color("#ef4444"))
			draw_colored_polygon(PackedVector2Array([k + Vector2(0, -r * 0.72), k + Vector2(r * 0.52, 0), k, k + Vector2(-r * 0.52, 0)]), Color("#facc15"))
			draw_colored_polygon(PackedVector2Array([k, k + Vector2(r * 0.52, 0), k + Vector2(0, r * 0.78)]), Color("#38bdf8"))
			var tail := PackedVector2Array()
			for i in 9:
				var t := float(i) / 8.0
				tail.append(k + Vector2(sin(t * 5.0 + time * 2.0) * r * 0.3 - t * r * 0.5, r * 0.78 + t * r * 0.95))
			draw_polyline(tail, Color("#374151"), r * 0.04)
			for i in range(1, 9, 2):
				draw_circle(tail[i], r * 0.09, [Color("#f472b6"), Color("#a3e635"), Color("#38bdf8"), Color("#facc15")][(i / 2) % 4])
		"ball":
			draw_circle(c, r * 0.82, Color.WHITE)
			draw_arc(c, r * 0.82, 0, TAU, 44, Color("#9ca3af"), r * 0.04)
			var pts := PackedVector2Array()
			for i in 5:
				var a := -PI / 2.0 + i * TAU / 5.0
				pts.append(c + Vector2(cos(a), sin(a)) * r * 0.34)
			draw_colored_polygon(pts, Color("#1f2937"))
			for i in 5:
				var a := -PI / 2.0 + i * TAU / 5.0
				draw_line(c + Vector2(cos(a), sin(a)) * r * 0.34, c + Vector2(cos(a), sin(a)) * r * 0.8, Color("#1f2937"), r * 0.05)
				var a2 := a + PI / 5.0
				draw_circle(c + Vector2(cos(a2), sin(a2)) * r * 0.72, r * 0.16, Color("#ef4444"))
		"hat":
			draw_circle(c + Vector2(0, r * 0.42), r * 0.92, Color("#f59e0b"))
			draw_circle(c + Vector2(0, r * 0.3), r * 0.62, Color("#d97706"))
			rr(Rect2(c + Vector2(-r * 0.62, -r * 0.62), Vector2(r * 1.24, r * 1.0)), Color("#fbbf24"), r * 0.3)
			rr(Rect2(c + Vector2(-r * 0.62, r * 0.08), Vector2(r * 1.24, r * 0.3)), Color("#dc2626"), r * 0.1)
			draw_circle(c + Vector2(0, r * 0.23), r * 0.14, Color("#facc15"))
			for sx in [-1.0, 1.0]:
				draw_circle(c + Vector2(sx * r * 0.62, r * 0.23), r * 0.09, Color.WHITE)
		"key":
			draw_arc(c + Vector2(-r * 0.48, 0), r * 0.42, 0, TAU, 36, Color("#f59e0b"), r * 0.22)
			draw_line(c + Vector2(-r * 0.12, 0), c + Vector2(r * 0.92, 0), Color("#f59e0b"), r * 0.22)
			draw_line(c + Vector2(r * 0.58, 0), c + Vector2(r * 0.58, r * 0.42), Color("#f59e0b"), r * 0.2)
			draw_line(c + Vector2(r * 0.9, 0), c + Vector2(r * 0.9, r * 0.56), Color("#f59e0b"), r * 0.2)
			draw_arc(c + Vector2(-r * 0.48, 0), r * 0.42, PI * 0.7, PI * 1.5, 20, Color("#fde68a"), r * 0.08)
		"bell":
			draw_circle(c + Vector2(0, -r * 0.82), r * 0.16, Color("#b45309"))
			draw_circle(c + Vector2(0, -r * 0.18), r * 0.62, Color("#facc15"))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.62, -r * 0.18), c + Vector2(r * 0.62, -r * 0.18), c + Vector2(r * 0.88, r * 0.62), c + Vector2(-r * 0.88, r * 0.62)]), Color("#facc15"))
			rr(Rect2(c + Vector2(-r * 0.92, r * 0.56), Vector2(r * 1.84, r * 0.2)), Color("#f59e0b"), r * 0.09)
			draw_circle(c + Vector2(0, r * 0.92), r * 0.2, Color("#b45309"))
			draw_circle(c + Vector2(-r * 0.34, -r * 0.34), r * 0.16, Color(1, 1, 1, 0.6))
			for sx in [-1.0, 1.0]:
				draw_arc(c + Vector2(sx * r * 0.95, -r * 0.3), r * 0.3, -PI / 3.0 if sx > 0 else PI * 0.66, PI / 3.0 if sx > 0 else PI * 1.34, 18, Color("#38bdf8"), r * 0.07)
		"drum":
			rr(Rect2(c + Vector2(-r * 0.78, -r * 0.42), Vector2(r * 1.56, r * 1.05)), Color("#dc2626"), r * 0.12)
			draw_circle(c + Vector2(0, -r * 0.42), r * 0.78, Color("#fef3c7"))
			draw_arc(c + Vector2(0, -r * 0.42), r * 0.78, 0, TAU, 40, Color("#b45309"), r * 0.07)
			var zig := PackedVector2Array()
			for i in 9:
				zig.append(c + Vector2(-r * 0.72 + i * r * 0.18, r * (0.02 if i % 2 == 0 else 0.42)))
			draw_polyline(zig, Color("#facc15"), r * 0.09)
			for sx in [-1.0, 1.0]:
				draw_line(c + Vector2(sx * r * 0.28, -r * 0.52), c + Vector2(sx * r * 0.95, -r * 1.05), Color("#d6a05a"), r * 0.11)
				draw_circle(c + Vector2(sx * r * 0.98, -r * 1.08), r * 0.15, Color("#f5deb3"))
		"snake":
			var pts := PackedVector2Array()
			for i in 25:
				var t := float(i) / 24.0
				pts.append(c + Vector2(-r * 0.95 + t * r * 1.7, sin(t * PI * 2.2) * r * 0.42 + r * 0.25))
			draw_polyline(pts, Color("#22c55e"), r * 0.34)
			for i in range(2, 24, 3):
				draw_circle(pts[i], r * 0.1, Color("#a3e635"))
			var head := pts[24] + Vector2(r * 0.12, -r * 0.18)
			draw_circle(head, r * 0.34, Color("#4ade80"))
			_eye(head + Vector2(r * 0.1, -r * 0.12), r * 0.11)
			draw_line(head + Vector2(r * 0.32, r * 0.05), head + Vector2(r * 0.62, r * 0.05), Color("#ef4444"), r * 0.06)
			draw_line(head + Vector2(r * 0.62, r * 0.05), head + Vector2(r * 0.78, -r * 0.08), Color("#ef4444"), r * 0.05)
			draw_line(head + Vector2(r * 0.62, r * 0.05), head + Vector2(r * 0.78, r * 0.18), Color("#ef4444"), r * 0.05)
		"car":
			rr(Rect2(c + Vector2(-r * 0.55, -r * 0.62), Vector2(r * 1.1, r * 0.62)), Color("#38bdf8"), r * 0.24)
			rr(Rect2(c + Vector2(-r * 0.42, -r * 0.52), Vector2(r * 0.36, r * 0.42)), Color("#bae6fd"), r * 0.08)
			rr(Rect2(c + Vector2(r * 0.06, -r * 0.52), Vector2(r * 0.36, r * 0.42)), Color("#bae6fd"), r * 0.08)
			rr(Rect2(c + Vector2(-r * 1.0, -r * 0.08), Vector2(r * 2.0, r * 0.62)), Color("#ef4444"), r * 0.22)
			draw_circle(c + Vector2(r * 0.88, r * 0.2), r * 0.12, Color("#fde047"))
			draw_circle(c + Vector2(-r * 0.88, r * 0.2), r * 0.1, Color("#fca5a5"))
			for sx in [-0.58, 0.58]:
				draw_circle(c + Vector2(sx * r, r * 0.56), r * 0.3, Color("#1f2937"))
				draw_circle(c + Vector2(sx * r, r * 0.56), r * 0.15, Color("#d1d5db"))
			draw_line(c + Vector2(-r * 1.05, r * 0.9), c + Vector2(r * 1.05, r * 0.9), Color("#6b7280"), r * 0.09)
		_:
			_draw_bee(c, r)
