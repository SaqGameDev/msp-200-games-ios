extends "res://scripts/framework.gd"
# Memory Pairs Animals — flip cards, match animal pairs, beat your moves.

var cards: Array = [] # {symbol, up, matched, flip}
var cols: int = 4
var rows: int = 4
var first_pick: int = -1
var lock_timer: float = 0.0
var pending_pair: Array = []
var moves: int = 0
var matched_pairs: int = 0
var elapsed: float = 0.0

const SYMBOL_COLORS := [Color("#ff8fab"), Color("#ffb703"), Color("#2ee66b"), Color("#00b4d8"), Color("#9b5de5"), Color("#ff7b00"), Color("#43e8c8"), Color("#ef476f"), Color("#ffd60a"), Color("#7bf1d3"), Color("#f15bb5"), Color("#00f5d4"), Color("#fee440"), Color("#9bf00b"), Color("#ff9770")]

func config() -> Dictionary:
	return {
		"title": "Memory Pairs Animals",
		"tagline": "Flip, remember and match the animal pairs!",
		"howto": "Tap a card to flip it, then tap another.\n\nMatch two of the same animal to keep the pair. Clear the board in as few moves as you can — bigger boards await on later levels!",
		"seed": 808, "sfx_base": 620.0,
		"music_notes": [440.0, 523.3, 659.3, 880.0, 659.3, 523.3],
		"palette": {"bg_top": Color("#134e5e"), "bg_bottom": Color("#71b280"), "accent": Color("#ff8fab"), "accent2": Color("#ffd60a"), "panel": Color("#1d5c4d")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	rr(Rect2(c + Vector2(-r * 0.95, -r * 0.75), Vector2(r * 0.85, r * 1.15)), Color.WHITE, r * 0.14, Color(0, 0, 0, 0.2), 2)
	_draw_symbol(c + Vector2(-r * 0.52, -r * 0.18), r * 0.34, 0)
	rr(Rect2(c + Vector2(r * 0.12, -r * 0.5), Vector2(r * 0.85, r * 1.15)), Color("#ff8fab"), r * 0.14, Color(1, 1, 1, 0.6), 2)
	_draw_symbol(c + Vector2(r * 0.54, r * 0.08), r * 0.34, 3)

func _draw_symbol(c: Vector2, r: float, idx: int) -> void:
	var color: Color = SYMBOL_COLORS[idx % SYMBOL_COLORS.size()]
	match idx % 15:
		0: # paw
			draw_circle(c + Vector2(0, r * 0.3), r * 0.55, color)
			for a in [-0.9, -0.32, 0.32, 0.9]:
				draw_circle(c + Vector2(sin(a) * r * 0.85, -cos(a) * r * 0.72 + r * 0.1), r * 0.27, color)
		1: # fish
			var pts := PackedVector2Array([c + Vector2(-r, 0), c + Vector2(-r * 0.1, -r * 0.62), c + Vector2(r * 0.55, 0), c + Vector2(-r * 0.1, r * 0.62)])
			draw_colored_polygon(pts, color)
			draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.5, 0), c + Vector2(r * 1.05, -r * 0.6), c + Vector2(r * 1.05, r * 0.6)]), color.darkened(0.15))
			draw_circle(c + Vector2(-r * 0.45, -r * 0.12), r * 0.13, Color.WHITE)
		2: # frog
			draw_circle(c, r * 0.78, color)
			for sx in [-1.0, 1.0]:
				draw_circle(c + Vector2(sx * r * 0.45, -r * 0.72), r * 0.3, color)
				draw_circle(c + Vector2(sx * r * 0.45, -r * 0.72), r * 0.17, Color.WHITE)
				draw_circle(c + Vector2(sx * r * 0.45, -r * 0.72), r * 0.09, Color("#123"))
			draw_arc(c + Vector2(0, r * 0.05), r * 0.45, 0.15 * PI, 0.85 * PI, 18, Color("#123"), r * 0.09)
		3: # butterfly
			for sx in [-1.0, 1.0]:
				draw_circle(c + Vector2(sx * r * 0.55, -r * 0.35), r * 0.52, color)
				draw_circle(c + Vector2(sx * r * 0.5, r * 0.42), r * 0.42, color.lightened(0.2))
			rr(Rect2(c + Vector2(-r * 0.13, -r * 0.85), Vector2(r * 0.26, r * 1.7)), Color("#333"), r * 0.12)
		4: # cat
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.8, -r * 0.3), c + Vector2(-r * 0.72, -r * 1.0), c + Vector2(-r * 0.15, -r * 0.62)]), color)
			draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.8, -r * 0.3), c + Vector2(r * 0.72, -r * 1.0), c + Vector2(r * 0.15, -r * 0.62)]), color)
			draw_circle(c, r * 0.82, color)
			draw_circle(c + Vector2(-r * 0.3, -r * 0.08), r * 0.11, Color("#123"))
			draw_circle(c + Vector2(r * 0.3, -r * 0.08), r * 0.11, Color("#123"))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.13, r * 0.24), c + Vector2(r * 0.13, r * 0.24), c + Vector2(0, r * 0.42)]), Color("#ff5a7a"))
		5: # bird
			draw_circle(c, r * 0.75, color)
			draw_circle(c + Vector2(r * 0.45, -r * 0.55), r * 0.45, color.lightened(0.12))
			draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.82, -r * 0.62), c + Vector2(r * 1.25, -r * 0.42), c + Vector2(r * 0.8, -r * 0.28)]), Color("#ffb703"))
			draw_circle(c + Vector2(r * 0.52, -r * 0.66), r * 0.11, Color("#123"))
			draw_arc(c + Vector2(-r * 0.15, 0), r * 0.42, -0.4, 2.4, 18, color.darkened(0.2), r * 0.16)
		6: # turtle
			draw_circle(c, r * 0.8, color)
			draw_arc(c, r * 0.55, 0, TAU, 28, color.darkened(0.25), r * 0.1)
			draw_circle(c + Vector2(r * 0.92, -r * 0.25), r * 0.3, Color("#57a773"))
			draw_circle(c + Vector2(r * 1.0, -r * 0.34), r * 0.08, Color("#123"))
		7: # owl
			rr(Rect2(c - Vector2(r * 0.72, r * 0.9), Vector2(r * 1.44, r * 1.8)), color, r * 0.6)
			for sx in [-1.0, 1.0]:
				draw_circle(c + Vector2(sx * r * 0.34, -r * 0.3), r * 0.3, Color.WHITE)
				draw_circle(c + Vector2(sx * r * 0.34, -r * 0.3), r * 0.15, Color("#123"))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.16, r * 0.12), c + Vector2(r * 0.16, r * 0.12), c + Vector2(0, r * 0.4)]), Color("#ffb703"))
		8: # star
			var pts := PackedVector2Array()
			for i in 10:
				var a := -PI / 2.0 + i * PI / 5.0
				var rad := r if i % 2 == 0 else r * 0.45
				pts.append(c + Vector2(cos(a), sin(a)) * rad)
			draw_colored_polygon(pts, color)
		9: # heart
			draw_circle(c + Vector2(-r * 0.42, -r * 0.3), r * 0.48, color)
			draw_circle(c + Vector2(r * 0.42, -r * 0.3), r * 0.48, color)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.88, -r * 0.08), c + Vector2(r * 0.88, -r * 0.08), c + Vector2(0, r * 1.0)]), color)
		10: # flower
			for i in 6:
				var a := i * TAU / 6.0
				draw_circle(c + Vector2(cos(a), sin(a)) * r * 0.55, r * 0.42, color)
			draw_circle(c, r * 0.36, Color("#ffd60a"))
		11: # sun
			for i in 8:
				var a := i * TAU / 8.0
				draw_line(c + Vector2(cos(a), sin(a)) * r * 0.72, c + Vector2(cos(a), sin(a)) * r * 1.05, color, r * 0.16)
			draw_circle(c, r * 0.68, color)
		12: # moon
			draw_circle(c, r * 0.85, color)
			draw_circle(c + Vector2(r * 0.42, -r * 0.28), r * 0.72, Color.WHITE)
		13: # leaf
			var pts := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.8, -r * 0.1), c + Vector2(0, r), c + Vector2(-r * 0.8, -r * 0.1)])
			draw_colored_polygon(pts, color)
			draw_line(c + Vector2(0, -r * 0.85), c + Vector2(0, r * 0.95), color.darkened(0.3), r * 0.1)
		_: # shell
			for i in 5:
				var a := lerpf(PI, 0.0, float(i) / 4.0)
				draw_line(c + Vector2(0, r * 0.55), c + Vector2(cos(a), -sin(a)) * r * 0.95 + Vector2(0, r * 0.55), color, r * 0.22)
			draw_arc(c + Vector2(0, r * 0.55), r * 0.95, PI, TAU, 28, color.darkened(0.15), r * 0.14)

func board_rect() -> Rect2:
	var w := W - 2.0 * margin()
	var h := w * float(rows) / float(cols) * 1.08
	h = minf(h, H - top_y() - 300.0 * S)
	w = h * float(cols) / (float(rows) * 1.08)
	return Rect2(W / 2.0 - w / 2.0, top_y() + 150.0 * S, w, h)

func card_rect(i: int) -> Rect2:
	var br := board_rect()
	var cw := br.size.x / cols
	var ch := br.size.y / rows
	var x := i % cols
	var y := i / cols
	return Rect2(br.position + Vector2(x * cw, y * ch), Vector2(cw, ch)).grow(-7.0 * S)

func game_start() -> void:
	match level:
		1:
			cols = 4
			rows = 4
		2:
			cols = 5
			rows = 4
		_:
			cols = 5
			rows = 6
	var pairs := cols * rows / 2
	var deck: Array = []
	for i in pairs:
		deck.append(i)
		deck.append(i)
	deck.shuffle()
	cards.clear()
	for s in deck:
		cards.append({"symbol": s, "up": false, "matched": false, "flip": 0.0})
	first_pick = -1
	pending_pair.clear()
	lock_timer = 0.0
	moves = 0
	matched_pairs = 0
	elapsed = 0.0
	set_hint("Tap a card to flip it")

func game_press(pos: Vector2) -> void:
	if lock_timer > 0.0:
		return
	for i in cards.size():
		if card_rect(i).has_point(pos):
			_pick(i)
			return

func _pick(i: int) -> void:
	var card: Dictionary = cards[i]
	if card["up"] or card["matched"]:
		return
	card["up"] = true
	play_sfx("pop", 1.15)
	if first_pick < 0:
		first_pick = i
		return
	moves += 1
	var a: Dictionary = cards[first_pick]
	if int(a["symbol"]) == int(card["symbol"]):
		a["matched"] = true
		card["matched"] = true
		matched_pairs += 1
		add_score(100)
		play_sfx("match", 1.15)
		burst(card_rect(i).get_center(), SYMBOL_COLORS[int(card["symbol"]) % 15], 14, 200.0)
		burst(card_rect(first_pick).get_center(), SYMBOL_COLORS[int(card["symbol"]) % 15], 14, 200.0)
		floater(card_rect(i).get_center(), "+100", col("accent2"))
		first_pick = -1
		if matched_pairs >= cards.size() / 2:
			var bonus := maxi(0, 900 - moves * 25) + maxi(0, 600 - int(elapsed) * 6)
			add_score(bonus)
			finish_game(true, "All pairs found in " + str(moves) + " moves and " + str(int(elapsed)) + " seconds!", "Perfect Memory!")
	else:
		pending_pair = [first_pick, i]
		lock_timer = 0.85
		first_pick = -1
		play_sfx("hit", 0.9)

func game_update(delta: float) -> void:
	elapsed += delta
	for card in cards:
		var target_flip := 1.0 if (card["up"] or card["matched"]) else 0.0
		card["flip"] = move_toward(float(card["flip"]), target_flip, delta * 5.5)
	if lock_timer > 0.0:
		lock_timer -= delta
		if lock_timer <= 0.0:
			for i in pending_pair:
				cards[i]["up"] = false
			pending_pair.clear()

func setup_demo() -> void:
	score = 400
	moves = 9
	elapsed = 42.0
	matched_pairs = 3
	var ups := [1, 6, 10]
	for i in cards.size():
		if i in [0, 5, 2, 9, 4, 14]:
			cards[i]["matched"] = true
			cards[i]["up"] = true
			cards[i]["flip"] = 1.0
	# make matched pairs actually match visually
	cards[5]["symbol"] = cards[0]["symbol"]
	cards[9]["symbol"] = cards[2]["symbol"]
	cards[14]["symbol"] = cards[4]["symbol"]
	for i in ups:
		cards[i]["up"] = true
		cards[i]["flip"] = 1.0

func game_draw() -> void:
	for i in cards.size():
		var card: Dictionary = cards[i]
		var rect := card_rect(i)
		var flip := float(card["flip"])
		var squish := absf(flip * 2.0 - 1.0)
		var draw_rect_card := Rect2(rect.get_center() - Vector2(rect.size.x * maxf(0.08, squish), rect.size.y) / 2.0, Vector2(rect.size.x * maxf(0.08, squish), rect.size.y))
		if flip < 0.5:
			# card back
			rr(draw_rect_card, col("accent"), 16.0 * S, Color(1, 1, 1, 0.65), 3)
			if squish > 0.45:
				rr(draw_rect_card.grow(-9.0 * S), Color(1, 1, 1, 0.22), 12.0 * S)
				text_center("?", draw_rect_card.get_center(), 52.0 * S, Color.WHITE, draw_rect_card.size.x)
		else:
			var bg := Color("#eafff2") if card["matched"] else Color.WHITE
			rr(draw_rect_card, bg, 16.0 * S, col("accent2") if card["matched"] else Color(0, 0, 0, 0.18), 3 if card["matched"] else 2)
			if squish > 0.4:
				_draw_symbol(draw_rect_card.get_center(), minf(draw_rect_card.size.x, draw_rect_card.size.y) * 0.30, int(card["symbol"]))
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	var y := top_y() + 84.0 * S
	chip(Rect2(margin(), y, 280.0 * S, 56.0 * S), "MOVES  " + str(moves), 27.0)
	chip(Rect2(W - margin() - 280.0 * S, y, 280.0 * S, 56.0 * S), "PAIRS  " + str(matched_pairs) + "/" + str(cards.size() / 2), 27.0)
	text_center("Time  " + str(int(elapsed)) + "s", Vector2(W / 2.0, board_rect().end.y + 54.0 * S), 28.0 * S, Color(1, 1, 1, 0.9), 400.0 * S)
