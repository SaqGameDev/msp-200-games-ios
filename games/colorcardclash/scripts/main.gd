extends "res://scripts/framework.gd"
# Color Card Clash — original colour/number shedding game vs 2 AI. Virtual points only.
# Card: {"c": 0..3 colour, 4 = wild, "k": 0..9 number, 10 skip, 11 reverse, 12 draw2, 13 wild, 14 wild+4}

var hands: Array = [[], [], []]
var deck: Array = []
var discard: Array = []
var current_color: int = 0
var turn: int = 0
var direction: int = 1
var drawn_this_turn: bool = false
var pass_streak: int = 0
var match_points: Array = [0, 0, 0]
var round_no: int = 1
var ai_timer: float = 0.0
var phase: String = "play" # play, pick, round_end
var pending_wild: int = -1
var message: String = ""
var phase_timer: float = 0.0
var call_who: int = -1 # player who reached 1 card and must call out
var call_timer: float = 0.0
var ai_call_at: float = 0.0

const COLOR_NAMES := ["Ruby", "Sun", "Leaf", "Sky"]
const COLOR_HEX := ["#e63946", "#f4b400", "#2a9d4a", "#2277dd"]
const NAMES := ["You", "Maya", "Leo"]

func config() -> Dictionary:
	return {
		"title": "Color Card Clash",
		"tagline": "Match the colour or number, zap rivals with action cards!",
		"howto": "Play a card matching the top card's colour, number or action. SKIP makes the next player miss a turn, REVERSE flips the direction, +2 and Wild +4 force the next player to draw and miss a turn. Wild cards let you choose the colour.\n\nNo playable card? Tap the deck to draw one, then play it or pass. When you reach ONE card, tap CLASH! fast or a rival may catch you for +2 cards. Tap CATCH when a rival forgets to call!\n\nEmpty your hand to win the round and score rivals' leftover cards. First to the match target wins. Points are virtual — just for fun.",
		"seed": 15777, "sfx_base": 554.4,
		"music_notes": [554.4, 659.3, 830.6, 659.3, 739.99, 554.4],
		"palette": {"bg_top": Color("#1e1b4b"), "bg_bottom": Color("#312e81"), "accent": Color("#f4b400"), "accent2": Color("#e63946"), "panel": Color("#3730a3")},
		"over_demo": "Maya reached the target first. Shuffle up and clash again!",
	}

func target_points() -> int:
	return 150 + (level - 1) * 50

func card_color(c: int) -> Color:
	if c >= 0 and c < 4:
		return Color(COLOR_HEX[c])
	return Color("#22262e")

func draw_emblem(c: Vector2, r: float) -> void:
	for i in 4:
		var off := Vector2((float(i) - 1.5) * r * 0.42, abs(float(i) - 1.5) * r * 0.18)
		rr(Rect2(c + off - Vector2(r * 0.34, r * 0.52), Vector2(r * 0.68, r * 1.04)), card_color(i), r * 0.12, Color.WHITE, 3)
		draw_circle(c + off, r * 0.24, Color.WHITE)
		text_center(str([7, 3, 9, 5][i]), c + off, r * 0.34, card_color(i), r * 0.6)

func game_start() -> void:
	match_points = [0, 0, 0]
	round_no = 1
	_deal()
	set_hint("Tap a glowing card, or tap the deck to draw")

func _build_deck() -> Array:
	var d: Array = []
	for c in 4:
		d.append({"c": c, "k": 0})
		for k in range(1, 10):
			d.append({"c": c, "k": k})
			d.append({"c": c, "k": k})
		for k in [10, 11, 12]:
			d.append({"c": c, "k": k})
			d.append({"c": c, "k": k})
	for i in 4:
		d.append({"c": 4, "k": 13})
		d.append({"c": 4, "k": 14})
	d.shuffle()
	return d

func _deal() -> void:
	deck = _build_deck()
	discard.clear()
	hands = [[], [], []]
	for p in 3:
		for i in 7:
			hands[p].append(deck.pop_back())
	_sort_hand(0)
	# Flip a plain number card to start.
	var start_card: Dictionary = {}
	for i in deck.size():
		if int(deck[i]["k"]) <= 9:
			start_card = deck[i]
			deck.remove_at(i)
			break
	discard.append(start_card)
	current_color = int(start_card["c"])
	turn = (round_no - 1) % 3
	direction = 1
	drawn_this_turn = false
	pass_streak = 0
	phase = "play"
	pending_wild = -1
	call_who = -1
	ai_timer = 1.0
	message = NAMES[turn] + (" start" if turn == 0 else " starts") + " — match " + COLOR_NAMES[current_color] + " or " + str(int(start_card["k"]))

func _sort_hand(p: int) -> void:
	hands[p].sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["c"]) != int(b["c"]):
			return int(a["c"]) < int(b["c"])
		return int(a["k"]) < int(b["k"]))

func setup_demo() -> void:
	score = 120
	match_points = [120, 90, 65]
	round_no = 2
	turn = 0
	phase = "play"
	while hands[1].size() > 3:
		deck.append(hands[1].pop_back())
	while hands[2].size() > 5:
		deck.append(hands[2].pop_back())
	hands[0] = [{"c": 0, "k": 7}, {"c": 0, "k": 10}, {"c": 2, "k": 7}, {"c": 3, "k": 12}, {"c": 4, "k": 13}, {"c": 1, "k": 2}]
	discard = [{"c": 0, "k": 7}]
	current_color = 0
	direction = 1
	message = "Your turn — match Ruby or 7!"
	ai_timer = 99.0

func top_card() -> Dictionary:
	return discard[discard.size() - 1]

func playable(card: Dictionary) -> bool:
	if int(card["c"]) == 4:
		return true
	return int(card["c"]) == current_color or int(card["k"]) == int(top_card()["k"])

func card_points(card: Dictionary) -> int:
	var k: int = int(card["k"])
	if k >= 13:
		return 50
	if k >= 10:
		return 20
	return k

func hand_points(p: int) -> int:
	var total: int = 0
	for c in hands[p]:
		total += card_points(c)
	return total

func _ensure_deck() -> bool:
	if deck.size() > 0:
		return true
	if discard.size() <= 1:
		return false
	var top: Dictionary = discard.pop_back()
	deck = discard.duplicate()
	discard = [top]
	deck.shuffle()
	return true

func _draw_cards(p: int, n: int) -> int:
	var got: int = 0
	for i in n:
		if _ensure_deck():
			hands[p].append(deck.pop_back())
			got += 1
	if p == 0 and got > 0:
		_sort_hand(0)
	return got

func _next_player(from_p: int, steps: int) -> int:
	return ((from_p + direction * steps) % 3 + 3) % 3

func _play_card(p: int, idx: int, chosen_color: int) -> void:
	var card: Dictionary = hands[p][idx]
	hands[p].remove_at(idx)
	discard.append(card)
	pass_streak = 0
	var k: int = int(card["k"])
	current_color = chosen_color if int(card["c"]) == 4 else int(card["c"])
	play_sfx("pop", 1.05)
	if hands[p].is_empty():
		call_who = -1
		_end_round(p)
		return
	if hands[p].size() == 1:
		call_who = p
		call_timer = 4.0
		ai_call_at = rng.randf_range(0.5, 2.6 - clampf(0.25 * float(level - 1), 0.0, 1.6))
		if p == 0:
			message = "ONE CARD LEFT — tap CLASH! quick!"
			play_sfx("match", 1.3)
		else:
			message = NAMES[p] + " is down to one card…"
	var advance: int = 1
	match k:
		10:
			advance = 2
			message = NAMES[p] + " played SKIP — " + NAMES[_next_player(p, 1)] + " misses a turn!"
			play_sfx("bounce", 0.7)
		11:
			direction = -direction
			message = NAMES[p] + " played REVERSE — direction flips!"
			play_sfx("bounce", 1.3)
		12:
			var victim: int = _next_player(p, 1)
			_draw_cards(victim, 2)
			advance = 2
			message = NAMES[p] + " played +2 — " + NAMES[victim] + " draws 2 and misses a turn!"
			play_sfx("hit", 0.9)
			if victim == 0:
				add_shake(5.0)
		13:
			message = NAMES[p] + " played WILD — colour is now " + COLOR_NAMES[current_color] + "!"
			play_sfx("match", 1.15)
			burst(Vector2(W / 2.0, H * 0.36), card_color(current_color), 22, 300.0)
		14:
			var victim2: int = _next_player(p, 1)
			_draw_cards(victim2, 4)
			advance = 2
			message = NAMES[p] + " played WILD +4 — " + NAMES[victim2] + " draws 4! Colour: " + COLOR_NAMES[current_color]
			play_sfx("explode", 1.4)
			if victim2 == 0:
				add_shake(8.0)
		_:
			if hands[p].size() != 1:
				message = NAMES[p] + " played " + COLOR_NAMES[current_color] + " " + str(k)
	turn = _next_player(p, advance)
	drawn_this_turn = false
	ai_timer = rng.randf_range(0.8, 1.1)
	if turn == 0 and call_who != 0:
		message += "  •  Your turn!"

func _pass_turn(p: int) -> void:
	message = NAMES[p] + " passes."
	pass_streak += 1
	if pass_streak >= 6:
		var winner: int = 0
		for q in 3:
			if hand_points(q) < hand_points(winner):
				winner = q
		call_who = -1
		_end_round(winner)
		return
	turn = _next_player(p, 1)
	drawn_this_turn = false
	ai_timer = rng.randf_range(0.8, 1.1)

func _end_round(winner: int) -> void:
	var gained: int = 0
	for q in 3:
		if q != winner:
			gained += hand_points(q)
	match_points[winner] = int(match_points[winner]) + gained
	if winner == 0:
		add_score(gained)
		play_sfx("coin", 1.2)
		burst(Vector2(W / 2.0, H * 0.4), col("accent"), 30, 360.0)
	message = NAMES[winner] + " win" + ("s" if winner != 0 else "") + " round " + str(round_no) + "  +" + str(gained) + " pts!"
	phase = "round_end"
	phase_timer = 2.6

func _finish_match() -> void:
	if int(match_points[0]) >= target_points():
		finish_game(true, "You reached " + str(match_points[0]) + " points and take the clash!", "Match Won!")
	else:
		var w: int = 1 if int(match_points[1]) >= int(match_points[2]) else 2
		finish_game(false, NAMES[w] + " reached " + str(match_points[w]) + " points first. Rematch?", "Match Lost")

func game_update(delta: float) -> void:
	# One-card call-out window runs in real time.
	if call_who >= 0 and phase == "play":
		call_timer -= delta
		if call_who != 0:
			ai_call_at -= delta
			if ai_call_at <= 0.0:
				message = NAMES[call_who] + " calls CLASH! Safe."
				play_sfx("match", 1.2)
				call_who = -1
		if call_who >= 0 and call_timer <= 0.0:
			var who: int = call_who
			call_who = -1
			if who == 0:
				_draw_cards(0, 2)
				message = "Caught! No CLASH call — you draw 2 cards."
				play_sfx("hit", 0.8)
				add_shake(5.0)
			else:
				message = NAMES[who] + " forgot to call — but nobody caught them!"
	if phase == "round_end":
		phase_timer -= delta
		if phase_timer <= 0.0:
			if int(match_points[0]) >= target_points() or int(match_points[1]) >= target_points() or int(match_points[2]) >= target_points():
				_finish_match()
			else:
				round_no += 1
				_deal()
		return
	if phase != "play" or turn == 0:
		return
	ai_timer -= delta
	if ai_timer <= 0.0:
		_ai_turn()
		ai_timer = rng.randf_range(0.55, 0.85)

func _ai_choose_color(p: int) -> int:
	var counts: Array = [0, 0, 0, 0]
	for c in hands[p]:
		if int(c["c"]) < 4:
			counts[int(c["c"])] = int(counts[int(c["c"])]) + 1
	var best_c: int = 0
	for c in 4:
		if int(counts[c]) > int(counts[best_c]):
			best_c = c
	return best_c

func _ai_turn() -> void:
	var p: int = turn
	var options: Array = []
	for i in hands[p].size():
		if playable(hands[p][i]):
			options.append(i)
	if options.is_empty():
		if not drawn_this_turn:
			_draw_cards(p, 1)
			drawn_this_turn = true
			message = NAMES[p] + " draws a card…"
			play_sfx("pop", 1.2)
			# Play the drawn card if it fits (AI checks after a beat via next timer tick).
			if hands[p].size() > 0 and playable(hands[p][hands[p].size() - 1]):
				var idx: int = hands[p].size() - 1
				var card: Dictionary = hands[p][idx]
				var cc: int = _ai_choose_color(p) if int(card["c"]) == 4 else int(card["c"])
				_play_card(p, idx, cc)
			else:
				_pass_turn(p)
			return
		_pass_turn(p)
		return
	var skill: float = clampf(0.25 + 0.18 * float(level - 1), 0.25, 0.95)
	var choice: int = int(options[rng.randi_range(0, options.size() - 1)])
	if rng.randf() < skill:
		var best_val: int = -1
		var next_p: int = _next_player(p, 1)
		for i in options:
			var c: Dictionary = hands[p][int(i)]
			var k: int = int(c["k"])
			var v: int = card_points(c)
			if k == 14 and hands[p].size() > 2:
				v = 6 # save the big wild
			if (k == 10 or k == 12 or k == 14) and hands[next_p].size() <= 2:
				v += 60 # zap a rival who is about to go out
			if options.size() == 1:
				v = 999
			if v > best_val:
				best_val = v
				choice = int(i)
	var card2: Dictionary = hands[p][choice]
	var chosen: int = _ai_choose_color(p) if int(card2["c"]) == 4 else int(card2["c"])
	_play_card(p, choice, chosen)

# ---------- layout ----------
func card_w() -> float:
	return 112.0 * S

func card_h() -> float:
	return 156.0 * S

func hand_rect(i: int) -> Rect2:
	var n: int = maxi(1, hands[0].size())
	var avail: float = W - 2.0 * margin()
	var step: float = card_w() + 10.0 * S
	if n > 1:
		step = minf(step, (avail - card_w()) / float(n - 1))
	var total: float = card_w() + step * float(n - 1)
	var x: float = W / 2.0 - total / 2.0 + step * float(i)
	var lift: float = 0.0
	if turn == 0 and phase == "play" and i < hands[0].size() and playable(hands[0][i]):
		lift = -18.0 * S
	return Rect2(x, H - 345.0 * S + lift, card_w(), card_h())

func deck_rect() -> Rect2:
	return Rect2(W / 2.0 - card_w() - 26.0 * S, H * 0.30, card_w(), card_h())

func discard_rect() -> Rect2:
	return Rect2(W / 2.0 + 26.0 * S, H * 0.30, card_w(), card_h())

func card_label(card: Dictionary) -> String:
	var k: int = int(card["k"])
	match k:
		10: return "SKIP"
		11: return "REV"
		12: return "+2"
		13: return "WILD"
		14: return "+4"
		_: return str(k)

func _draw_card_face(rect: Rect2, card: Dictionary, glow: bool) -> void:
	var c: int = int(card["c"])
	var k: int = int(card["k"])
	rr(Rect2(rect.position + Vector2(0, 4.0 * S), rect.size), Color(0, 0, 0, 0.3), 14.0 * S)
	if c == 4:
		rr(rect, Color("#22262e"), 14.0 * S, col("accent") if glow else Color.WHITE, 5 if glow else 3)
		for q in 4:
			var px: float = rect.position.x + rect.size.x * (0.28 + 0.44 * float(q % 2))
			var py: float = rect.position.y + rect.size.y * (0.24 + 0.30 * float(q / 2))
			draw_circle(Vector2(px, py), 17.0 * S, card_color(q))
		text_center(card_label(card), rect.get_center() + Vector2(0, rect.size.y * 0.30), 34.0 * S, Color.WHITE, rect.size.x)
	else:
		rr(rect, card_color(c), 14.0 * S, col("accent") if glow else Color.WHITE, 5 if glow else 3)
		# white oval
		var ctr: Vector2 = rect.get_center()
		for i in 24:
			var a0: float = TAU * float(i) / 24.0
			var a1: float = TAU * float(i + 1) / 24.0
			draw_colored_polygon(PackedVector2Array([ctr,
				ctr + Vector2(cos(a0) * rect.size.x * 0.40, sin(a0) * rect.size.y * 0.34),
				ctr + Vector2(cos(a1) * rect.size.x * 0.40, sin(a1) * rect.size.y * 0.34)]), Color.WHITE)
		var fs: float = 52.0 * S if k <= 9 or k == 12 else 30.0 * S
		text_center(card_label(card), ctr, fs, card_color(c), rect.size.x)
		text_left(card_label(card), rect.position + Vector2(8.0 * S, 22.0 * S), 24.0 * S, Color.WHITE)

func _draw_card_back(rect: Rect2) -> void:
	rr(Rect2(rect.position + Vector2(0, 4.0 * S), rect.size), Color(0, 0, 0, 0.3), 14.0 * S)
	rr(rect, Color("#22262e"), 14.0 * S, Color.WHITE, 3)
	for q in 4:
		var px: float = rect.position.x + rect.size.x * (0.30 + 0.40 * float(q % 2))
		var py: float = rect.position.y + rect.size.y * (0.32 + 0.36 * float(q / 2))
		draw_circle(Vector2(px, py), rect.size.x * 0.16, card_color(q))

func _draw_opponent(p: int, cx: float) -> void:
	var y: float = top_y() + 78.0 * S
	var active: bool = turn == p and phase == "play"
	rr(Rect2(cx - 150.0 * S, y, 300.0 * S, 196.0 * S), Color(0, 0, 0, 0.30), 22.0 * S, col("accent") if active else Color(1, 1, 1, 0.2), 4 if active else 2)
	text_center(NAMES[p] + "   " + str(match_points[p]) + " pts", Vector2(cx, y + 30.0 * S), 27.0 * S, Color.WHITE, 300.0 * S)
	var n: int = hands[p].size()
	var shown: int = mini(n, 7)
	for i in shown:
		var x: float = cx - float(shown - 1) * 21.0 * S + float(i) * 42.0 * S
		_draw_card_back(Rect2(x - 30.0 * S, y + 52.0 * S, 60.0 * S, 84.0 * S))
	var label: String = str(n) + " cards"
	if n == 1:
		label = "1 CARD!"
	chip(Rect2(cx - 80.0 * S, y + 146.0 * S, 160.0 * S, 40.0 * S), label, 22.0)

func game_draw() -> void:
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	draw_circle(Vector2(W / 2.0, H * 0.40), W * 0.44, Color(1, 1, 1, 0.05))
	draw_arc(Vector2(W / 2.0, H * 0.40), W * 0.44, 0, TAU, 64, Color(card_color(current_color), 0.55), 4.0 * S)
	_draw_opponent(1, W * 0.27)
	_draw_opponent(2, W * 0.73)
	# direction arrow
	text_center("▶" if direction > 0 else "◀", Vector2(W / 2.0, H * 0.30 + card_h() / 2.0), 40.0 * S, Color(1, 1, 1, 0.85), 60.0 * S)
	if deck.size() > 0:
		_draw_card_back(deck_rect())
		chip(Rect2(deck_rect().position.x + 8.0 * S, deck_rect().end.y - 44.0 * S, card_w() - 16.0 * S, 36.0 * S), str(deck.size()) + " left", 20.0)
	else:
		rr(deck_rect(), Color(0, 0, 0, 0.25), 14.0 * S, Color(1, 1, 1, 0.4), 2)
		text_center("DECK", deck_rect().get_center(), 24.0 * S, Color(1, 1, 1, 0.7), card_w())
	if discard.size() > 0:
		_draw_card_face(discard_rect(), top_card(), false)
	text_center("DRAW", deck_rect().get_center() + Vector2(0, card_h() / 2.0 + 22.0 * S), 21.0 * S, Color(1, 1, 1, 0.8), card_w() + 30.0 * S)
	text_center("PILE", discard_rect().get_center() + Vector2(0, card_h() / 2.0 + 22.0 * S), 21.0 * S, Color(1, 1, 1, 0.8), card_w() + 30.0 * S)
	var status_y: float = H * 0.30 + card_h() + 74.0 * S
	chip(Rect2(W / 2.0 - 260.0 * S, status_y - 26.0 * S, 520.0 * S, 52.0 * S),
		"Round " + str(round_no) + "  •  Colour: " + COLOR_NAMES[current_color] + "  •  Target " + str(target_points()), 24.0)
	draw_circle(Vector2(W / 2.0 - 238.0 * S, status_y), 13.0 * S, card_color(current_color))
	draw_wrapped(message, W / 2.0, status_y + 52.0 * S, 28.0 * S, Color.WHITE, W - 2.0 * margin())
	text_center("YOUR HAND   " + str(match_points[0]) + " pts", Vector2(W / 2.0, H - 377.0 * S), 26.0 * S, Color(1, 1, 1, 0.9), W - 60.0 * S)
	for i in hands[0].size():
		var glow: bool = turn == 0 and phase == "play" and playable(hands[0][i])
		_draw_card_face(hand_rect(i), hands[0][i], glow)
	# buttons
	var by: float = H - 165.0 * S
	if phase == "pick":
		text_center("Choose the colour:", Vector2(W / 2.0, by - 34.0 * S), 28.0 * S, Color.WHITE, W - 60.0 * S)
		for c in 4:
			var bx: float = W / 2.0 + float(c - 2) * 128.0 * S + 8.0 * S
			add_button("color" + str(c), Rect2(bx, by, 120.0 * S, 76.0 * S), COLOR_NAMES[c], card_color(c), Color.WHITE, 27.0)
	elif call_who == 0:
		var pulse: float = 1.0 + 0.04 * sin(time * 10.0)
		add_button("clash", Rect2(W / 2.0 - 210.0 * S * pulse, by, 420.0 * S * pulse, 80.0 * S),
			"CLASH!  (" + str(maxi(0, int(ceil(call_timer)))) + ")", col("accent2"), Color.WHITE, 40.0)
	elif call_who > 0:
		add_button("catch", Rect2(W / 2.0 - 210.0 * S, by, 420.0 * S, 80.0 * S),
			"CATCH " + NAMES[call_who].to_upper() + "!", col("accent"), Color("#1a2e05"), 34.0)
	elif turn == 0 and phase == "play":
		add_button("draw", Rect2(W / 2.0 - 300.0 * S, by, 290.0 * S, 76.0 * S),
			"DRAW CARD" if not drawn_this_turn else "DRAWN", col("accent"), Color("#1a2e05"), 30.0)
		add_button("pass", Rect2(W / 2.0 + 10.0 * S, by, 290.0 * S, 76.0 * S),
			"PASS" if drawn_this_turn else "PASS (draw first)",
			col("accent2") if drawn_this_turn else Color(1, 1, 1, 0.18), Color.WHITE, 28.0)

func game_press(pos: Vector2) -> void:
	if phase != "play" or turn != 0:
		return
	if deck_rect().has_point(pos):
		_player_draw()
		return
	for i in range(hands[0].size() - 1, -1, -1):
		if hand_rect(i).has_point(pos):
			var card: Dictionary = hands[0][i]
			if not playable(card):
				play_sfx("hit", 0.8)
				set_hint("Match " + COLOR_NAMES[current_color] + " or the top card — or play a Wild")
				add_shake(3.0)
				return
			if int(card["c"]) == 4 and hands[0].size() > 1:
				pending_wild = i
				phase = "pick"
				play_sfx("click", 1.2)
				return
			_play_card(0, i, int(card["c"]) if int(card["c"]) < 4 else current_color)
			return

func _player_draw() -> void:
	if drawn_this_turn:
		set_hint("You already drew — play a card or PASS")
		play_sfx("hit", 0.8)
		return
	if _draw_cards(0, 1) > 0:
		drawn_this_turn = true
		message = "You drew a card. Play it if it fits, or pass."
		play_sfx("pop", 1.2)
	else:
		drawn_this_turn = true
		message = "No cards left to draw — PASS when ready."

func game_button(id: String) -> bool:
	if id.begins_with("color") and phase == "pick":
		var c: int = int(id.substr(5))
		var idx: int = pending_wild
		pending_wild = -1
		phase = "play"
		if idx >= 0 and idx < hands[0].size():
			_play_card(0, idx, c)
		return true
	if id == "clash" and call_who == 0:
		call_who = -1
		add_score(25)
		message = "CLASH! Called in time  +25"
		floater(Vector2(W / 2.0, H - 210.0 * S), "+25", col("accent"))
		play_sfx("coin", 1.3)
		return true
	if id == "catch" and call_who > 0:
		var who: int = call_who
		call_who = -1
		_draw_cards(who, 2)
		add_score(25)
		message = "Caught " + NAMES[who] + "! They draw 2.  +25"
		play_sfx("coin", 1.2)
		return true
	if id == "draw" and turn == 0 and phase == "play":
		_player_draw()
		return true
	if id == "pass" and turn == 0 and phase == "play":
		if drawn_this_turn:
			_pass_turn(0)
		else:
			set_hint("Draw a card before passing")
			play_sfx("hit", 0.8)
		return true
	return false
