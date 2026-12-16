extends "res://scripts/framework.gd"
# Hangman Word Guess — guess letters; each wrong guess adds a friendly
# scarecrow part in the pumpkin patch. Complete the scarecrow and the
# word escapes! (No hanging figure — Everyone friendly.)

const BANK := [
	["PUMPKIN", "In the Garden"], ["SUNFLOWER", "In the Garden"], ["TOMATO", "In the Garden"], ["CARROT", "In the Garden"],
	["STRAWBERRY", "In the Garden"], ["WATERING CAN", "In the Garden"], ["BUTTERFLY", "Animals"], ["ELEPHANT", "Animals"],
	["PENGUIN", "Animals"], ["GIRAFFE", "Animals"], ["OCTOPUS", "Animals"], ["KANGAROO", "Animals"], ["DOLPHIN", "Animals"],
	["RAINBOW", "Weather"], ["THUNDER", "Weather"], ["SNOWFLAKE", "Weather"], ["SUNSHINE", "Weather"], ["LIGHTNING", "Weather"],
	["BICYCLE", "Things That Go"], ["AIRPLANE", "Things That Go"], ["SAILBOAT", "Things That Go"], ["TRACTOR", "Things That Go"],
	["HELICOPTER", "Things That Go"], ["CHOCOLATE", "Yummy Food"], ["PANCAKES", "Yummy Food"], ["ICE CREAM", "Yummy Food"],
	["SPAGHETTI", "Yummy Food"], ["BLUEBERRY", "Yummy Food"], ["LIBRARY", "Places"], ["CASTLE", "Places"],
	["LIGHTHOUSE", "Places"], ["MOUNTAIN", "Places"], ["WATERFALL", "Places"], ["TREASURE", "Adventure"],
	["ADVENTURE", "Adventure"], ["TELESCOPE", "Adventure"], ["BACKPACK", "Adventure"], ["CAMPFIRE", "Adventure"],
	["XYLOPHONE", "Music"], ["TRUMPET", "Music"], ["GUITAR", "Music"], ["HARMONICA", "Music"],
]
const KB_ROWS := ["QWERTYUIOP", "ASDFGHJKL", "ZXCVBNM"]
const MAX_WRONG := 7

var deck: Array = []
var deck_at: int = 0
var word: String = ""
var category: String = ""
var guessed: Dictionary = {} # letter -> true
var wrong: int = 0
var solved: int = 0
var target: int = 4
var lives: int = 3
var hints_left: int = 2
var ended: bool = false
var reveal_timer: float = 0.0
var pending_next: bool = false

func config() -> Dictionary:
	return {
		"title": "Hangman Word Guess",
		"tagline": "Guess the word before the scarecrow is built!",
		"howto": "Tap letters to guess the hidden word. The category is your clue.\n\nEvery wrong guess adds a part to the friendly scarecrow — if he is finished (7 parts) the word escapes and you lose a heart. Solve the target number of words to win the set!",
		"seed": 12343, "sfx_base": 520.0,
		"music_notes": [440.0, 523.3, 659.3, 523.3, 587.3, 440.0],
		"palette": {"bg_top": Color("#134e4a"), "bg_bottom": Color("#0f766e"), "accent": Color("#fbbf24"), "accent2": Color("#fb7185"), "panel": Color("#042f2e")},
	}

func game_start() -> void:
	deck.clear()
	for i in BANK.size():
		deck.append(i)
	deck.shuffle()
	deck_at = 0
	solved = 0
	target = mini(3 + level, 7)
	lives = 3
	hints_left = 2
	ended = false
	reveal_timer = 0.0
	pending_next = false
	_next_word()
	set_hint("Tap a letter to guess the word!")

func _next_word() -> void:
	# Later levels prefer longer words/phrases.
	var min_len := mini(5 + level, 9)
	var chosen: Array = BANK[deck[deck_at % deck.size()]]
	for step in deck.size():
		var idx: int = deck[(deck_at + step) % deck.size()]
		if str(BANK[idx][0]).replace(" ", "").length() >= min_len or step == deck.size() - 1:
			chosen = BANK[idx]
			deck_at = (deck_at + step + 1) % deck.size()
			break
	word = chosen[0]
	category = chosen[1]
	guessed.clear()
	wrong = 0
	reveal_timer = 0.0
	pending_next = false

func _letters_needed() -> int:
	var n := 0
	for i in word.length():
		if word[i] != " ":
			n += 1
	return n

func _revealed_count() -> int:
	var n := 0
	for i in word.length():
		if word[i] != " " and guessed.has(word[i]):
			n += 1
	return n

func _guess(ch: String) -> void:
	if ended or pending_next or guessed.has(ch):
		return
	guessed[ch] = true
	var hits := 0
	for i in word.length():
		if word[i] == ch:
			hits += 1
	if hits > 0:
		add_score(hits * 15)
		play_sfx("coin", 1.0 + hits * 0.08)
		floater(Vector2(W / 2.0, H * 0.44), ch + " x" + str(hits) + "  +" + str(hits * 15), col("accent"))
		if _revealed_count() >= _letters_needed():
			solved += 1
			var pts := 100 + (MAX_WRONG - wrong) * 25
			add_score(pts)
			play_sfx("match", 1.15)
			burst(Vector2(W / 2.0, H * 0.30), col("accent"), 24, 300.0)
			if solved >= target:
				ended = true
				var bonus := lives * 100
				add_score(bonus)
				finish_game(true, "You guessed " + str(solved) + " words and kept the scarecrow unfinished! Heart bonus +" + str(bonus) + ".", "Word Guess Champion!")
			else:
				set_hint("Solved: " + word + "  +" + str(pts))
				reveal_timer = 1.4
				pending_next = true
	else:
		wrong += 1
		add_shake(4.0)
		play_sfx("hit", 0.8 + wrong * 0.05)
		set_hint("No " + ch + " — scarecrow part " + str(wrong) + " of " + str(MAX_WRONG) + "!")
		if wrong >= MAX_WRONG:
			lives -= 1
			play_sfx("explode", 0.65)
			if lives <= 0:
				ended = true
				finish_game(false, "The scarecrow is complete! The word was " + word + ". You solved " + str(solved) + " of " + str(target) + " words.", "Scarecrow Built!")
			else:
				set_hint("Scarecrow complete! It was " + word + ". Hearts left: " + str(lives))
				reveal_timer = 1.8
				pending_next = true

func game_button(id: String) -> bool:
	if state != State.PLAY or ended:
		return false
	if id.begins_with("key_"):
		_guess(id.substr(4))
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
	var options: Array = []
	for i in word.length():
		if word[i] != " " and not guessed.has(word[i]) and word[i] not in options:
			options.append(word[i])
	if options.is_empty():
		return
	hints_left -= 1
	add_score(-30)
	var ch: String = options[rng.randi_range(0, options.size() - 1)]
	set_hint("Hint revealed the letter " + ch + " (-30).")
	play_sfx("coin", 0.9)
	_guess(ch)

func game_key(keycode: int, pressed: bool) -> void:
	if pressed and keycode >= KEY_A and keycode <= KEY_Z:
		_guess(char(keycode))

func game_update(delta: float) -> void:
	if pending_next and not ended:
		reveal_timer -= delta
		if reveal_timer <= 0.0:
			_next_word()

func setup_demo() -> void:
	word = "SUNFLOWER"
	category = "In the Garden"
	solved = 2
	target = 4
	lives = 3
	score = 385
	hints_left = 2
	guessed.clear()
	for ch in ["S", "U", "N", "L", "O", "X", "A", "T"]:
		guessed[ch] = true
	wrong = 3

func draw_emblem(c: Vector2, r: float) -> void:
	_draw_scarecrow(c + Vector2(0, r * 0.08), r * 0.95, 7)
	draw_circle(c + Vector2(-r * 0.85, -r * 0.8), r * 0.2, Color("#fbbf24"))
	for i in 8:
		var a := i * TAU / 8.0
		draw_line(c + Vector2(-r * 0.85, -r * 0.8) + Vector2(cos(a), sin(a)) * r * 0.24, c + Vector2(-r * 0.85, -r * 0.8) + Vector2(cos(a), sin(a)) * r * 0.34, Color("#fbbf24"), r * 0.05)

# parts: 1 hat, 2 head, 3 shirt, 4 left arm, 5 right arm, 6 pants, 7 boots+scarf
func _draw_scarecrow(c: Vector2, r: float, parts: int) -> void:
	# post + crossbar (always)
	draw_line(c + Vector2(0, -r * 0.72), c + Vector2(0, r * 1.02), Color("#8a5a2b"), r * 0.11)
	draw_line(c + Vector2(-r * 0.78, -r * 0.12), c + Vector2(r * 0.78, -r * 0.12), Color("#8a5a2b"), r * 0.09)
	if parts >= 4:
		draw_line(c + Vector2(-r * 0.18, -r * 0.1), c + Vector2(-r * 0.78, -r * 0.2), Color("#3b82f6"), r * 0.2)
		for i in 4:
			draw_line(c + Vector2(-r * 0.78, -r * 0.2), c + Vector2(-r * 0.98, -r * 0.34 + i * r * 0.1), Color("#facc15"), r * 0.045)
	if parts >= 5:
		draw_line(c + Vector2(r * 0.18, -r * 0.1), c + Vector2(r * 0.78, -r * 0.2), Color("#3b82f6"), r * 0.2)
		for i in 4:
			draw_line(c + Vector2(r * 0.78, -r * 0.2), c + Vector2(r * 0.98, -r * 0.34 + i * r * 0.1), Color("#facc15"), r * 0.045)
	if parts >= 6:
		draw_line(c + Vector2(-r * 0.1, r * 0.42), c + Vector2(-r * 0.34, r * 0.92), Color("#7c3aed"), r * 0.24)
		draw_line(c + Vector2(r * 0.1, r * 0.42), c + Vector2(r * 0.34, r * 0.92), Color("#7c3aed"), r * 0.24)
	if parts >= 7:
		rr(Rect2(c + Vector2(-r * 0.52, r * 0.86), Vector2(r * 0.4, r * 0.17)), Color("#78350f"), r * 0.05)
		rr(Rect2(c + Vector2(r * 0.12, r * 0.86), Vector2(r * 0.4, r * 0.17)), Color("#78350f"), r * 0.05)
	if parts >= 3:
		var shirt := PackedVector2Array([c + Vector2(-r * 0.34, -r * 0.26), c + Vector2(r * 0.34, -r * 0.26), c + Vector2(r * 0.27, r * 0.5), c + Vector2(-r * 0.27, r * 0.5)])
		draw_colored_polygon(shirt, Color("#ef4444"))
		for i in 3:
			draw_line(c + Vector2(-r * 0.31, -r * 0.05 + i * r * 0.2), c + Vector2(r * 0.31, -r * 0.05 + i * r * 0.2), Color("#fca5a5"), r * 0.06)
		draw_circle(c + Vector2(0, r * 0.12), r * 0.07, Color("#fbbf24"))
	if parts >= 2:
		draw_circle(c + Vector2(0, -r * 0.52), r * 0.3, Color("#fde68a"))
		for sx in [-1.0, 1.0]:
			draw_circle(c + Vector2(sx * r * 0.11, -r * 0.57), r * 0.045, Color("#1f2937"))
			draw_circle(c + Vector2(sx * r * 0.2, -r * 0.44), r * 0.07, Color(0.98, 0.45, 0.45, 0.6))
		draw_arc(c + Vector2(0, -r * 0.5), r * 0.14, PI * 0.15, PI * 0.85, 20, Color("#92400e"), r * 0.045)
		# straw hair
		for i in 5:
			var a := PI + i * PI / 4.0
			draw_line(c + Vector2(0, -r * 0.52) + Vector2(cos(a), sin(a)) * r * 0.28, c + Vector2(0, -r * 0.52) + Vector2(cos(a), sin(a)) * r * 0.4, Color("#facc15"), r * 0.04)
	if parts >= 7:
		rr(Rect2(c + Vector2(-r * 0.24, -r * 0.3), Vector2(r * 0.48, r * 0.13)), Color("#22c55e"), r * 0.05)
		rr(Rect2(c + Vector2(r * 0.1, -r * 0.2), Vector2(r * 0.15, r * 0.34)), Color("#16a34a"), r * 0.05)
	if parts >= 1:
		draw_circle(c + Vector2(0, -r * 0.78), r * 0.2, Color("#d97706"))
		rr(Rect2(c + Vector2(-r * 0.46, -r * 0.84), Vector2(r * 0.92, r * 0.13)), Color("#f59e0b"), r * 0.06)
		rr(Rect2(c + Vector2(-r * 0.22, -r * 1.08), Vector2(r * 0.44, r * 0.3)), Color("#f59e0b"), r * 0.06)
		rr(Rect2(c + Vector2(-r * 0.22, -r * 0.9), Vector2(r * 0.44, r * 0.1)), Color("#92400e"), r * 0.03)

func _hearts(p: Vector2) -> void:
	for i in 3:
		var hp := p + Vector2(i * 48.0 * S, 0)
		var colr := Color("#fb7185") if i < lives else Color(1, 1, 1, 0.22)
		draw_circle(hp + Vector2(-10, -4) * S, 12.0 * S, colr)
		draw_circle(hp + Vector2(10, -4) * S, 12.0 * S, colr)
		draw_colored_polygon(PackedVector2Array([hp + Vector2(-20, 2) * S, hp + Vector2(20, 2) * S, hp + Vector2(0, 26) * S]), colr)

func game_draw() -> void:
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	chip(Rect2(margin(), top_y() + 68.0 * S, 240.0 * S, 52.0 * S), "SOLVED  " + str(solved) + "/" + str(target), 25.0)
	chip(Rect2(W - margin() - 300.0 * S, top_y() + 68.0 * S, 300.0 * S, 52.0 * S), category.to_upper(), 24.0)
	# scene panel
	var scene := Rect2(margin(), top_y() + 136.0 * S, W - 2.0 * margin(), 372.0 * S)
	rr(scene, Color("#7dd3fc"), 26.0 * S, Color(1, 1, 1, 0.4), 2)
	# sun + clouds
	draw_circle(scene.position + Vector2(76, 66) * S, 34.0 * S, Color("#fde047"))
	for cx in [0.42, 0.72]:
		var cp := scene.position + Vector2(scene.size.x * cx, 58.0 * S)
		draw_circle(cp, 26.0 * S, Color.WHITE)
		draw_circle(cp + Vector2(30, 6) * S, 20.0 * S, Color.WHITE)
		draw_circle(cp + Vector2(-30, 8) * S, 19.0 * S, Color.WHITE)
	# field + pumpkins
	rr(Rect2(scene.position + Vector2(0, scene.size.y - 92.0 * S), Vector2(scene.size.x, 92.0 * S)), Color("#65a30d"), 20.0 * S)
	for i in 6:
		var px := scene.position.x + scene.size.x * (0.08 + 0.17 * i)
		var py := scene.end.y - 34.0 * S
		draw_circle(Vector2(px, py), 21.0 * S, Color("#f97316"))
		draw_line(Vector2(px, py - 20.0 * S), Vector2(px + 4.0 * S, py - 32.0 * S), Color("#166534"), 6.0 * S)
		draw_arc(Vector2(px, py), 13.0 * S, -PI / 2.0, PI / 2.0, 16, Color("#c2410c"), 3.0 * S)
	# crow on the crossbar
	var crow := scene.position + Vector2(scene.size.x * 0.78, 150.0 * S)
	draw_circle(crow, 17.0 * S, Color("#1f2937"))
	draw_circle(crow + Vector2(16, -12) * S, 11.0 * S, Color("#1f2937"))
	draw_colored_polygon(PackedVector2Array([crow + Vector2(24, -14) * S, crow + Vector2(40, -9) * S, crow + Vector2(24, -5) * S]), Color("#f59e0b"))
	draw_circle(crow + Vector2(19, -14) * S, 3.0 * S, Color.WHITE)
	_draw_scarecrow(Vector2(W / 2.0, scene.position.y + 196.0 * S), 138.0 * S, wrong)
	_hearts(Vector2(scene.position.x + 40.0 * S, scene.position.y + 44.0 * S))
	chip(Rect2(scene.end.x - 196.0 * S, scene.position.y + 18.0 * S, 178.0 * S, 50.0 * S), "PARTS " + str(wrong) + "/" + str(MAX_WRONG), 24.0)
	# word slots (wrap by words for phrases)
	var slot_y := scene.end.y + 44.0 * S
	var words := word.split(" ")
	var longest := 0
	for w in words:
		longest = maxi(longest, w.length())
	var slot := minf(62.0 * S, (W - 2.0 * margin()) / float(maxi(1, longest)) - 8.0 * S)
	slot = maxf(slot, 40.0 * S)
	for wi in words.size():
		var w: String = words[wi]
		var total := w.length() * slot + (w.length() - 1) * 8.0 * S
		var sx := W / 2.0 - total / 2.0
		var y := slot_y + wi * (slot + 18.0 * S)
		for i in w.length():
			var rect := Rect2(sx + i * (slot + 8.0 * S), y, slot, slot * 1.1)
			var shown := guessed.has(w[i]) or pending_next
			rr(rect, Color("#fff8e7") if shown else Color(0, 0, 0, 0.3), 12.0 * S, Color(1, 1, 1, 0.5), 2)
			if shown:
				text_center(w[i], rect.get_center(), slot * 0.62, Color("#134e4a"), slot)
			else:
				text_center("_", rect.get_center() + Vector2(0, 8.0 * S), slot * 0.55, Color(1, 1, 1, 0.7), slot)
	var kb_y := slot_y + words.size() * (slot + 18.0 * S) + 30.0 * S
	# hint button row
	add_button("hintbtn", Rect2(W / 2.0 - 150.0 * S, kb_y, 300.0 * S, 68.0 * S), "HINT (" + str(hints_left) + ")", col("accent"), Color("#451a03"), 28.0)
	kb_y += 84.0 * S
	var key_w := 64.0 * S
	var key_h := 74.0 * S
	var gap := 4.0 * S
	for row_i in KB_ROWS.size():
		var row: String = KB_ROWS[row_i]
		var total_w := row.length() * key_w + (row.length() - 1) * gap
		var x := W / 2.0 - total_w / 2.0
		var y := kb_y + row_i * (key_h + 8.0 * S)
		for i in row.length():
			var ch := row[i]
			var rect := Rect2(x + i * (key_w + gap), y, key_w, key_h)
			if guessed.has(ch):
				var good := ch in word
				rr(rect, Color("#22c55e") if good else Color(0, 0, 0, 0.35), 14.0 * S)
				text_center(ch, rect.get_center(), 32.0 * S, Color.WHITE if good else Color(1, 1, 1, 0.4), key_w)
				if not good:
					draw_line(rect.position + Vector2(12, 12) * S, rect.end - Vector2(12, 12) * S, Color("#fb7185"), 5.0 * S)
			else:
				add_button("key_" + ch, rect, ch, Color(1, 1, 1, 0.92), Color("#134e4a"), 32.0)
