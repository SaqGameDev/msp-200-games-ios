extends "res://scripts/framework.gd"
# Crazy Eights Cards — classic shedding game vs 2 AI rivals. Virtual points only.

var hands: Array = [[], [], []]
var deck: Array = []
var discard: Array = []
var current_suit: int = 0
var turn: int = 0
var draws_this_turn: int = 0
var pass_streak: int = 0
var match_points: Array = [0, 0, 0]
var round_no: int = 1
var ai_timer: float = 0.0
var phase: String = "play" # play, pick, round_end
var pending_eight: int = -1
var message: String = ""
var phase_timer: float = 0.0
var last_played_by: int = -1

const SUITS := ["♠", "♥", "♦", "♣"]
const SUIT_NAMES := ["Spades", "Hearts", "Diamonds", "Clubs"]
const RANKS := ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]
const NAMES := ["You", "Ruby", "Felix"]

func config() -> Dictionary:
	return {
		"title": "Crazy Eights Cards",
		"tagline": "Match suit or rank — eights are wild! Outsmart Ruby and Felix.",
		"howto": "Play a card that matches the top card's suit or rank. Eights are wild: play one any time and choose the next suit.\n\nNo playable card? Tap the deck to draw, up to 3 cards, then you may pass. First to empty their hand wins the round and scores the points left in rivals' hands (8 = 50, face cards = 10, Ace = 1).\n\nFirst to the match target wins the level. Higher levels raise the target and sharpen the AI. Points are virtual — just for fun.",
		"seed": 15676, "sfx_base": 493.9,
		"music_notes": [493.9, 587.3, 739.99, 587.3, 659.3, 493.9],
		"palette": {"bg_top": Color("#14532d"), "bg_bottom": Color("#052e16"), "accent": Color("#f59e0b"), "accent2": Color("#ef4444"), "panel": Color("#166534")},
		"over_demo": "Ruby reached the target first. Shuffle up and go again!",
	}

func target_points() -> int:
	return 100 + (level - 1) * 50

func draw_emblem(c: Vector2, r: float) -> void:
	for i in 3:
		var off := Vector2((i - 1) * r * 0.52, abs(i - 1) * r * 0.16)
		rr(Rect2(c + off - Vector2(r * 0.40, r * 0.58), Vector2(r * 0.80, r * 1.16)), Color.WHITE, r * 0.12, Color(0, 0, 0, 0.3), 2)
		var colr := Color("#c0392b") if i == 1 else Color("#22262e")
		text_center("8", c + off + Vector2(0, -r * 0.18), r * 0.62, colr, r * 0.8)
		text_center(SUITS[[0, 1, 3][i]], c + off + Vector2(0, r * 0.34), r * 0.5, colr, r * 0.8)

func game_start() -> void:
	match_points = [0, 0, 0]
	round_no = 1
	_deal()
	set_hint("Tap a glowing card, or tap the deck to draw")

func _deal() -> void:
	deck.clear()
	discard.clear()
	hands = [[], [], []]
	for s in 4:
		for r in range(1, 14):
			deck.append({"r": r, "s": s})
	deck.shuffle()
	for p in 3:
		for i in 7:
			hands[p].append(deck.pop_back())
	_sort_hand(0)
	var top: Dictionary = deck.pop_back()
	discard.append(top)
	current_suit = int(top["s"])
	turn = (round_no - 1) % 3
	draws_this_turn = 0
	pass_streak = 0
	phase = "play"
	pending_eight = -1
	last_played_by = -1
	ai_timer = 1.0
	message = NAMES[turn] + (" start — match " if turn == 0 else " starts — match ") + SUIT_NAMES[current_suit] + " or " + RANKS[int(top["r"]) - 1]

func _sort_hand(p: int) -> void:
	hands[p].sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["s"]) != int(b["s"]):
			return int(a["s"]) < int(b["s"])
		return int(a["r"]) < int(b["r"]))

func setup_demo() -> void:
	score = 85
	match_points = [85, 60, 40]
	round_no = 3
	turn = 0
	phase = "play"
	# Trim AI hands for a mid-round look and give the player a playable eight.
	while hands[1].size() > 4:
		deck.append(hands[1].pop_back())
	while hands[2].size() > 5:
		deck.append(hands[2].pop_back())
	hands[0] = [{"r": 8, "s": 1}, {"r": 5, "s": 1}, {"r": 12, "s": 0}, {"r": 3, "s": 3}, {"r": 11, "s": 2}, {"r": 8, "s": 3}]
	discard = [{"r": 5, "s": 2}]
	current_suit = 2
	message = "Your turn — match Diamonds or 5, or play an 8!"
	ai_timer = 99.0

func top_card() -> Dictionary:
	return discard[discard.size() - 1]

func playable(card: Dictionary) -> bool:
	return int(card["r"]) == 8 or int(card["s"]) == current_suit or int(card["r"]) == int(top_card()["r"])

func pip_value(card: Dictionary) -> int:
	var r: int = int(card["r"])
	if r == 8:
		return 50
	if r >= 11:
		return 10
	return r

func hand_pips(p: int) -> int:
	var total: int = 0
	for c in hands[p]:
		total += pip_value(c)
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
	message = "Deck reshuffled!"
	return true

func _draw_card(p: int) -> bool:
	if not _ensure_deck():
		return false
	hands[p].append(deck.pop_back())
	if p == 0:
		_sort_hand(0)
	play_sfx("pop", 1.2)
	return true

func _play_card(p: int, idx: int, chosen_suit: int) -> void:
	var card: Dictionary = hands[p][idx]
	hands[p].remove_at(idx)
	discard.append(card)
	last_played_by = p
	pass_streak = 0
	if int(card["r"]) == 8:
		current_suit = chosen_suit
		message = NAMES[p] + " played a wild 8 — now " + SUIT_NAMES[current_suit] + "!"
		play_sfx("match", 1.15)
		burst(Vector2(W / 2.0, H * 0.36), col("accent"), 20, 300.0)
	else:
		current_suit = int(card["s"])
		message = NAMES[p] + " played " + RANKS[int(card["r"]) - 1] + SUITS[int(card["s"])]
		play_sfx("pop", 1.0)
	if hands[p].is_empty():
		_end_round(p)
		return
	_advance_turn()

func _advance_turn() -> void:
	turn = (turn + 1) % 3
	draws_this_turn = 0
	ai_timer = rng.randf_range(0.75, 1.05)
	if turn == 0:
		message += "  •  Your turn!"

func _pass_turn(p: int) -> void:
	message = NAMES[p] + " passes."
	play_sfx("bounce", 0.8)
	pass_streak += 1
	if pass_streak >= 6:
		# Stalemate: lowest pip hand wins the round.
		var winner: int = 0
		for q in 3:
			if hand_pips(q) < hand_pips(winner):
				winner = q
		_end_round(winner)
		return
	_advance_turn()

func _end_round(winner: int) -> void:
	var gained: int = 0
	for q in 3:
		if q != winner:
			gained += hand_pips(q)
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
		finish_game(true, "You reached " + str(match_points[0]) + " points and take the match!", "Match Won!")
	else:
		var w: int = 1 if int(match_points[1]) >= int(match_points[2]) else 2
		finish_game(false, NAMES[w] + " reached " + str(match_points[w]) + " points first. Rematch?", "Match Lost")

func game_update(delta: float) -> void:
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
		ai_timer = rng.randf_range(0.55, 0.8)

func _ai_choose_suit(p: int) -> int:
	var counts: Array = [0, 0, 0, 0]
	for c in hands[p]:
		if int(c["r"]) != 8:
			counts[int(c["s"])] = int(counts[int(c["s"])]) + 1
	var best_s: int = 0
	for s in 4:
		if int(counts[s]) > int(counts[best_s]):
			best_s = s
	return best_s

func _ai_turn() -> void:
	var p: int = turn
	var options: Array = []
	for i in hands[p].size():
		if playable(hands[p][i]):
			options.append(i)
	if options.is_empty():
		if draws_this_turn < 3 and _draw_card(p):
			draws_this_turn += 1
			message = NAMES[p] + " draws a card…"
			return
		_pass_turn(p)
		return
	# Skill: higher levels shed big pips and save eights; low levels play randomly.
	var skill: float = clampf(0.25 + 0.18 * float(level - 1), 0.25, 0.95)
	var choice: int = int(options[rng.randi_range(0, options.size() - 1)])
	if rng.randf() < skill:
		var best_val: int = -1
		for i in options:
			var c: Dictionary = hands[p][int(i)]
			var v: int = pip_value(c)
			if int(c["r"]) == 8 and hands[p].size() > 2:
				v = 4 # save the wild unless it finishes or nothing else
			if options.size() == 1:
				v = 999
			if v > best_val:
				best_val = v
				choice = int(i)
	var card: Dictionary = hands[p][choice]
	var suit: int = _ai_choose_suit(p) if int(card["r"]) == 8 else int(card["s"])
	_play_card(p, choice, suit)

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

func suit_color(s: int) -> Color:
	return Color("#c0392b") if s == 1 or s == 2 else Color("#22262e")

func _draw_card_face(rect: Rect2, card: Dictionary, glow: bool) -> void:
	rr(Rect2(rect.position + Vector2(0, 4.0 * S), rect.size), Color(0, 0, 0, 0.3), 14.0 * S)
	rr(rect, Color("#fffdf5"), 14.0 * S, col("accent") if glow else Color(0, 0, 0, 0.35), 5 if glow else 2)
	var r: int = int(card["r"])
	var s: int = int(card["s"])
	var c: Color = suit_color(s)
	text_left(RANKS[r - 1], rect.position + Vector2(9.0 * S, 24.0 * S), 32.0 * S, c)
	text_left(SUITS[s], rect.position + Vector2(9.0 * S, 56.0 * S), 30.0 * S, c)
	text_center(SUITS[s], rect.get_center() + Vector2(0, 6.0 * S), 64.0 * S, c, rect.size.x)
	if r == 8:
		chip(Rect2(rect.position.x + 14.0 * S, rect.end.y - 40.0 * S, rect.size.x - 28.0 * S, 32.0 * S), "WILD", 20.0)

func _draw_card_back(rect: Rect2) -> void:
	rr(Rect2(rect.position + Vector2(0, 4.0 * S), rect.size), Color(0, 0, 0, 0.3), 14.0 * S)
	rr(rect, Color("#7c2d12"), 14.0 * S, Color.WHITE, 3)
	rr(rect.grow(-9.0 * S), Color("#9a3412"), 10.0 * S, Color(1, 1, 1, 0.5), 2)
	text_center("8", rect.get_center(), 52.0 * S, Color(1, 1, 1, 0.85), rect.size.x)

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
	chip(Rect2(cx - 70.0 * S, y + 146.0 * S, 140.0 * S, 40.0 * S), str(n) + " cards", 22.0)

func game_draw() -> void:
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	draw_circle(Vector2(W / 2.0, H * 0.40), W * 0.44, Color(1, 1, 1, 0.05))
	draw_arc(Vector2(W / 2.0, H * 0.40), W * 0.44, 0, TAU, 64, Color(col("accent"), 0.3), 3.0 * S)
	_draw_opponent(1, W * 0.27)
	_draw_opponent(2, W * 0.73)
	# deck + discard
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
	# status line
	var status_y: float = H * 0.30 + card_h() + 74.0 * S
	chip(Rect2(W / 2.0 - 250.0 * S, status_y - 26.0 * S, 500.0 * S, 52.0 * S),
		"Round " + str(round_no) + "  •  Suit: " + SUITS[current_suit] + " " + SUIT_NAMES[current_suit] + "  •  Target " + str(target_points()), 24.0)
	draw_wrapped(message, W / 2.0, status_y + 52.0 * S, 28.0 * S, Color.WHITE, W - 2.0 * margin())
	# player info + hand
	text_center("YOUR HAND   " + str(match_points[0]) + " pts", Vector2(W / 2.0, H - 377.0 * S), 26.0 * S, Color(1, 1, 1, 0.9), W - 60.0 * S)
	for i in hands[0].size():
		var glow: bool = turn == 0 and phase == "play" and playable(hands[0][i])
		_draw_card_face(hand_rect(i), hands[0][i], glow)
	# action buttons
	var by: float = H - 165.0 * S
	if phase == "pick":
		text_center("Choose the next suit:", Vector2(W / 2.0, by - 34.0 * S), 28.0 * S, Color.WHITE, W - 60.0 * S)
		for s in 4:
			var bx: float = W / 2.0 + float(s - 2) * 128.0 * S + 8.0 * S
			add_button("suit" + str(s), Rect2(bx, by, 120.0 * S, 76.0 * S), SUITS[s], Color.WHITE, suit_color(s), 44.0)
	elif turn == 0 and phase == "play":
		var can_pass: bool = draws_this_turn >= 3
		add_button("draw", Rect2(W / 2.0 - 300.0 * S, by, 290.0 * S, 76.0 * S),
			"DRAW (" + str(draws_this_turn) + "/3)", col("accent"), Color("#1a2e05"), 30.0)
		add_button("pass", Rect2(W / 2.0 + 10.0 * S, by, 290.0 * S, 76.0 * S),
			"PASS" if can_pass else "PASS (draw 3 first)",
			col("accent2") if can_pass else Color(1, 1, 1, 0.18), Color.WHITE, 28.0)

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
				set_hint("Match " + SUIT_NAMES[current_suit] + " or " + RANKS[int(top_card()["r"]) - 1] + " — or play an 8")
				add_shake(3.0)
				return
			if int(card["r"]) == 8 and hands[0].size() > 1:
				pending_eight = i
				phase = "pick"
				play_sfx("click", 1.2)
				return
			_play_card(0, i, int(card["s"]))
			return

func _player_draw() -> void:
	if draws_this_turn >= 3:
		set_hint("You have drawn 3 — play a card or PASS")
		play_sfx("hit", 0.8)
		return
	if _draw_card(0):
		draws_this_turn += 1
		message = "You drew a card (" + str(draws_this_turn) + "/3)."
	else:
		message = "No cards left to draw — PASS when ready."
		draws_this_turn = 3

func game_button(id: String) -> bool:
	if id.begins_with("suit") and phase == "pick":
		var s: int = int(id.substr(4))
		var idx: int = pending_eight
		pending_eight = -1
		phase = "play"
		if idx >= 0 and idx < hands[0].size():
			_play_card(0, idx, s)
		return true
	if id == "draw" and turn == 0 and phase == "play":
		_player_draw()
		return true
	if id == "pass" and turn == 0 and phase == "play":
		if draws_this_turn >= 3:
			_pass_turn(0)
		else:
			set_hint("Draw up to 3 cards before passing")
			play_sfx("hit", 0.8)
		return true
	return false
