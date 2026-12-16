extends "res://scripts/framework.gd"
# Anagram Letter Mix — unscramble letter tiles against the clock.

const BANK := [
	["CAT", "Pet that purrs and chases mice"], ["DOG", "Loyal pet that barks"], ["SUN", "It lights and warms the Earth"],
	["EGG", "A chick hatches from this"], ["BUS", "Vehicle that carries many passengers"], ["MAP", "Drawing that shows where places are"],
	["FISH", "Animal that swims and has fins"], ["BIRD", "Feathered animal with wings"], ["CAKE", "Sweet baked treat for birthdays"],
	["RAIN", "Water falling from clouds"], ["BOOK", "Pages bound together to read"], ["TREE", "Tall plant with a trunk and leaves"],
	["MOON", "It shines in the night sky"], ["STAR", "Twinkling light far away in space"], ["FROG", "Green jumper that croaks"],
	["APPLE", "Crunchy fruit, red or green"], ["HOUSE", "Building where people live"], ["WATER", "You drink it every day"],
	["MUSIC", "Songs and melodies"], ["HAPPY", "Feeling joyful and glad"], ["TIGER", "Big striped wild cat"],
	["OCEAN", "Vast sea of salt water"], ["PIANO", "Instrument with 88 keys"], ["CLOUD", "Fluffy white shape in the sky"],
	["BANANA", "Long yellow curved fruit"], ["ORANGE", "Citrus fruit and also a colour"], ["GARDEN", "Place where flowers grow"],
	["ROCKET", "It blasts off into space"], ["CASTLE", "Fortress where kings once lived"], ["BRIDGE", "It crosses over a river"],
	["TURTLE", "Slow reptile with a shell"], ["PENCIL", "You write and draw with it"], ["WINTER", "Coldest season of the year"],
	["SUMMER", "Warmest season of the year"], ["RAINBOW", "Colourful arc after rain"], ["ELEPHANT", "Largest land animal, with a trunk"],
	["BUTTERFLY", "Insect with colourful wings"], ["CHOCOLATE", "Sweet treat made from cocoa"], ["ADVENTURE", "Exciting journey or quest"],
	["LIBRARY", "Place full of books to borrow"], ["MOUNTAIN", "Very tall rocky peak"], ["TREASURE", "Hidden gold and jewels"],
	["KEYBOARD", "You type letters on this"], ["UMBRELLA", "It keeps you dry in the rain"],
]

var deck: Array = []
var deck_at: int = 0
var word: String = ""
var clue: String = ""
var tiles: Array = [] # {letter, used}
var answer: Array = [] # tile indices in order
var solved: int = 0
var target: int = 6
var lives: int = 3
var streak: int = 0
var best_streak: int = 0
var hints_left: int = 3
var time_left: float = 45.0
var round_time: float = 45.0
var wrong_timer: float = 0.0
var ended: bool = false
var flash_good: float = 0.0

func config() -> Dictionary:
	return {
		"title": "Anagram Letter Mix",
		"tagline": "Unscramble the tiles before time runs out!",
		"howto": "Tap letter tiles in order to build the hidden word — the clue tells you what it means. Tap a placed letter to send it back.\n\nSHUFFLE rearranges the tiles, HINT places the next correct letter. Solve the target number of words to win; when a round timer empties you lose a heart. Streaks earn bonus points!",
		"seed": 12242, "sfx_base": 640.0,
		"music_notes": [523.3, 587.3, 659.3, 784.0, 659.3, 587.3],
		"palette": {"bg_top": Color("#2e1065"), "bg_bottom": Color("#581c87"), "accent": Color("#f472b6"), "accent2": Color("#facc15"), "panel": Color("#3b0764")},
	}

func game_start() -> void:
	deck.clear()
	for i in BANK.size():
		deck.append(i)
	deck.shuffle()
	deck_at = 0
	solved = 0
	target = mini(6 + level, 10)
	lives = 3
	streak = 0
	best_streak = 0
	hints_left = 3
	ended = false
	wrong_timer = 0.0
	flash_good = 0.0
	_next_word()
	set_hint("Tap tiles to spell the word from the clue!")

func _pick_word() -> Array:
	# Prefer words whose length suits the level and progress.
	var min_len := mini(3 + level + solved / 3, 7)
	var max_len := mini(5 + level + solved / 2, 9)
	for pass_i in 2:
		for step in deck.size():
			var idx: int = deck[(deck_at + step) % deck.size()]
			var w: String = BANK[idx][0]
			if pass_i == 1 or (w.length() >= min_len and w.length() <= max_len):
				deck_at = (deck_at + step + 1) % deck.size()
				return BANK[idx]
	return BANK[0]

func _next_word() -> void:
	var entry := _pick_word()
	word = entry[0]
	clue = entry[1]
	answer.clear()
	var letters: Array = []
	for i in word.length():
		letters.append(word[i])
	for attempt in 24:
		letters.shuffle()
		var joined := ""
		for ch in letters:
			joined += ch
		if joined != word:
			break
	tiles.clear()
	for ch in letters:
		tiles.append({"letter": ch, "used": false})
	round_time = clampf(52.0 - float(level) * 3.0 - float(word.length()) * 1.5, 24.0, 52.0)
	time_left = round_time
	wrong_timer = 0.0

func _answer_text() -> String:
	var t := ""
	for ti in answer:
		t += str(tiles[int(ti)]["letter"])
	return t

func _tap_tile(i: int) -> void:
	if ended or wrong_timer > 0.0:
		return
	if bool(tiles[i]["used"]):
		return
	tiles[i]["used"] = true
	answer.append(i)
	play_sfx("pop", 1.0 + float(answer.size()) * 0.06)
	if answer.size() == word.length():
		_submit()

func _tap_answer(slot: int) -> void:
	if ended or wrong_timer > 0.0 or slot >= answer.size():
		return
	var ti: int = answer[slot]
	tiles[ti]["used"] = false
	answer.remove_at(slot)
	play_sfx("pop", 0.8)

func _submit() -> void:
	if _answer_text() == word:
		streak += 1
		best_streak = maxi(best_streak, streak)
		solved += 1
		var pts := word.length() * 20 + int(time_left) * 2 + streak * 10
		add_score(pts)
		flash_good = 0.7
		play_sfx("match", 1.1)
		burst(Vector2(W / 2.0, H * 0.36), col("accent2"), 20, 280.0)
		floater(Vector2(W / 2.0, H * 0.30), word + " +" + str(pts), col("accent2"))
		if solved >= target:
			ended = true
			var bonus := lives * 100 + hints_left * 30
			add_score(bonus)
			finish_game(true, "You unscrambled " + str(solved) + " words! Best streak " + str(best_streak) + ". Heart bonus +" + str(bonus) + ".", "Word Mix Master!")
		else:
			_next_word()
	else:
		streak = 0
		wrong_timer = 0.85
		time_left = maxf(1.0, time_left - 4.0)
		add_shake(6.0)
		play_sfx("hit", 0.85)
		set_hint("Not quite — tiles returned, -4 seconds!")

func game_button(id: String) -> bool:
	if state != State.PLAY or ended:
		return false
	if id.begins_with("tile_"):
		_tap_tile(int(id.substr(5)))
		return true
	if id.begins_with("slot_"):
		_tap_answer(int(id.substr(5)))
		return true
	match id:
		"shuffle":
			_shuffle_tiles()
			return true
		"clear":
			for ti in answer:
				tiles[int(ti)]["used"] = false
			answer.clear()
			play_sfx("pop", 0.8)
			return true
		"hintbtn":
			_do_hint()
			return true
	return false

func _shuffle_tiles() -> void:
	var free_letters: Array = []
	for t in tiles:
		if not bool(t["used"]):
			free_letters.append(str(t["letter"]))
	free_letters.shuffle()
	var at := 0
	for t in tiles:
		if not bool(t["used"]):
			t["letter"] = free_letters[at]
			at += 1
	play_sfx("bounce", 1.2)

func _do_hint() -> void:
	if hints_left <= 0:
		set_hint("No hints left!")
		play_sfx("hit", 0.8)
		return
	if answer.size() >= word.length():
		return
	var need := word[answer.size()]
	for i in tiles.size():
		if not bool(tiles[i]["used"]) and str(tiles[i]["letter"]) == need:
			hints_left -= 1
			add_score(-20)
			play_sfx("coin", 0.95)
			set_hint("Hint placed the next letter (-20).")
			_tap_tile(i)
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
	elif keycode == KEY_BACKSPACE and not answer.is_empty():
		_tap_answer(answer.size() - 1)

func game_update(delta: float) -> void:
	if flash_good > 0.0:
		flash_good -= delta
	if wrong_timer > 0.0:
		wrong_timer -= delta
		if wrong_timer <= 0.0:
			for ti in answer:
				tiles[int(ti)]["used"] = false
			answer.clear()
	if ended:
		return
	time_left -= delta
	if time_left <= 8.0 and time_left + delta > 8.0:
		set_hint("Hurry — 8 seconds left!")
		play_sfx("hit", 1.35)
	if time_left <= 0.0:
		lives -= 1
		streak = 0
		play_sfx("explode", 0.7)
		add_shake(8.0)
		if lives <= 0:
			ended = true
			finish_game(false, "Out of hearts! The word was " + word + ". You solved " + str(solved) + " of " + str(target) + " words.", "Mixed Up!")
		else:
			set_hint("Time up! It was " + word + ". Hearts left: " + str(lives))
			_next_word()

func setup_demo() -> void:
	# Force an attractive mid-round: RAINBOW with three letters placed.
	word = "RAINBOW"
	clue = "Colourful arc after rain"
	solved = 3
	target = 7
	streak = 3
	best_streak = 3
	lives = 3
	score = 460
	time_left = 31.0
	round_time = 44.0
	tiles.clear()
	for ch in ["B", "R", "O", "A", "W", "I", "N"]:
		tiles.append({"letter": ch, "used": false})
	answer.clear()
	for want in ["R", "A", "I"]:
		for i in tiles.size():
			if not bool(tiles[i]["used"]) and str(tiles[i]["letter"]) == want:
				tiles[i]["used"] = true
				answer.append(i)
				break

func draw_emblem(c: Vector2, r: float) -> void:
	var letters := ["M", "I", "X"]
	var cols := [col("accent"), col("accent2"), Color("#38bdf8")]
	for i in 3:
		var p := c + Vector2((i - 1) * r * 0.62, sin(float(i) * 2.1) * r * 0.16)
		var rect := Rect2(p - Vector2(r * 0.3, r * 0.3), Vector2(r * 0.6, r * 0.6))
		rr(rect, cols[i], r * 0.12, Color.WHITE, 3)
		text_center(letters[i], p, r * 0.42, Color("#2e1065"), r * 0.6)
	# shuffle arrows
	draw_arc(c + Vector2(0, -r * 0.72), r * 0.42, PI * 1.05, PI * 1.85, 24, Color.WHITE, r * 0.07)
	draw_arc(c + Vector2(0, r * 0.72), r * 0.42, PI * 0.05, PI * 0.85, 24, Color.WHITE, r * 0.07)
	for sx in [-1.0, 1.0]:
		draw_circle(c + Vector2(sx * r * 0.88, -r * 0.55), r * 0.09, col("accent2"))
		draw_circle(c + Vector2(sx * r * 0.95, r * 0.4), r * 0.07, col("accent"))

func _hearts(y: float) -> void:
	for i in 3:
		var p := Vector2(W / 2.0 + (i - 1) * 52.0 * S, y)
		var colr := Color("#fb7185") if i < lives else Color(1, 1, 1, 0.22)
		draw_circle(p + Vector2(-11, -4) * S, 13.0 * S, colr)
		draw_circle(p + Vector2(11, -4) * S, 13.0 * S, colr)
		draw_colored_polygon(PackedVector2Array([p + Vector2(-22, 2) * S, p + Vector2(22, 2) * S, p + Vector2(0, 28) * S]), colr)

func game_draw() -> void:
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	chip(Rect2(margin(), top_y() + 68.0 * S, 220.0 * S, 52.0 * S), "SOLVED  " + str(solved) + "/" + str(target), 25.0)
	chip(Rect2(W - margin() - 220.0 * S, top_y() + 68.0 * S, 220.0 * S, 52.0 * S), "STREAK  x" + str(streak), 25.0)
	_hearts(top_y() + 150.0 * S)
	# clue panel
	var clue_rect := Rect2(margin(), top_y() + 192.0 * S, W - 2.0 * margin(), 128.0 * S)
	rr(clue_rect, Color(0, 0, 0, 0.32), 24.0 * S, Color(1, 1, 1, 0.28), 2)
	text_center("CLUE  •  " + str(word.length()) + " LETTERS", Vector2(W / 2.0, clue_rect.position.y + 30.0 * S), 24.0 * S, col("accent2"), clue_rect.size.x)
	draw_wrapped(clue, W / 2.0, clue_rect.position.y + 72.0 * S, 34.0 * S, Color.WHITE, clue_rect.size.x - 48.0 * S, 1.2)
	# timer bar
	var bar := Rect2(margin(), clue_rect.end.y + 24.0 * S, W - 2.0 * margin(), 20.0 * S)
	rr(bar, Color(0, 0, 0, 0.4), 10.0 * S)
	var frac := clampf(time_left / maxf(1.0, round_time), 0.0, 1.0)
	rr(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), Color("#fb7185") if time_left < 10.0 else col("accent2"), 10.0 * S)
	text_center(str(int(ceil(time_left))) + "s", Vector2(W / 2.0, bar.end.y + 30.0 * S), 28.0 * S, Color.WHITE, 200.0 * S)
	# answer slots
	var n := word.length()
	var slot := minf(78.0 * S, (W - 2.0 * margin()) / float(n) - 8.0 * S)
	var total := n * slot + (n - 1) * 8.0 * S
	var sx := W / 2.0 - total / 2.0
	var sy := bar.end.y + 66.0 * S
	for i in n:
		var rect := Rect2(sx + i * (slot + 8.0 * S), sy, slot, slot * 1.08)
		var bg := Color(1, 1, 1, 0.14)
		if i < answer.size():
			bg = Color("#fca5a5") if wrong_timer > 0.0 else Color("#bbf7d0")
		rr(rect, bg, 14.0 * S, Color(1, 1, 1, 0.5), 2)
		if i < answer.size():
			text_center(str(tiles[int(answer[i])]["letter"]), rect.get_center(), slot * 0.58, Color("#2e1065"), slot)
			# invisible-ish tap target via button overlay (label blank, drawn after)
			buttons.append({"id": "slot_" + str(i), "rect": rect, "label": "", "color": Color.TRANSPARENT, "tc": Color.TRANSPARENT, "fs": 1.0})
		else:
			text_center("_", rect.get_center() + Vector2(0, 8.0 * S), slot * 0.5, Color(1, 1, 1, 0.55), slot)
	# letter tiles (wrap into rows of up to 5)
	var per_row := 5 if n > 5 else n
	var tile := 92.0 * S
	var rows_n := int(ceil(float(n) / float(per_row)))
	var ty := sy + slot * 1.08 + 52.0 * S
	for i in tiles.size():
		var row_i := i / per_row
		var col_i := i % per_row
		var in_row := mini(per_row, n - row_i * per_row)
		var row_w := in_row * tile + (in_row - 1) * 14.0 * S
		var x := W / 2.0 - row_w / 2.0 + col_i * (tile + 14.0 * S)
		var y := ty + row_i * (tile + 16.0 * S)
		var bob := sin(time * 2.4 + float(i) * 1.3) * 3.0 * S
		var rect := Rect2(x, y + bob, tile, tile)
		if bool(tiles[i]["used"]):
			rr(rect, Color(1, 1, 1, 0.10), 18.0 * S, Color(1, 1, 1, 0.18), 2)
			text_center(str(tiles[i]["letter"]), rect.get_center(), 44.0 * S, Color(1, 1, 1, 0.28), tile)
		else:
			var cols := [col("accent"), col("accent2"), Color("#38bdf8"), Color("#a3e635")]
			add_button("tile_" + str(i), rect, str(tiles[i]["letter"]), cols[i % cols.size()], Color("#2e1065"), 46.0)
	# controls
	var cy := ty + rows_n * (tile + 16.0 * S) + 26.0 * S
	var bw := (W - 2.0 * margin() - 24.0 * S) / 3.0
	add_button("shuffle", Rect2(margin(), cy, bw, 76.0 * S), "SHUFFLE", Color(1, 1, 1, 0.2), Color.WHITE, 27.0)
	add_button("clear", Rect2(margin() + bw + 12.0 * S, cy, bw, 76.0 * S), "CLEAR", Color(1, 1, 1, 0.2), Color.WHITE, 27.0)
	add_button("hintbtn", Rect2(margin() + 2.0 * (bw + 12.0 * S), cy, bw, 76.0 * S), "HINT (" + str(hints_left) + ")", col("accent"), Color.WHITE, 27.0)
	# progress dots
	var dy := cy + 116.0 * S
	for i in target:
		var p := Vector2(W / 2.0 + (float(i) - float(target - 1) / 2.0) * 40.0 * S, dy)
		draw_circle(p, 13.0 * S, col("accent2") if i < solved else Color(1, 1, 1, 0.25))
		if i < solved:
			text_center("★", p, 18.0 * S, Color("#2e1065"), 28.0 * S)
