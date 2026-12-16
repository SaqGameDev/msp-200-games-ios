extends "res://scripts/framework.gd"
# Spades Partner Cards — real partnership Spades: you + North vs West + East.
# Virtual points only, no wagering.
# Players: 0 you, 1 West, 2 North (partner), 3 East. Teams: {0,2} vs {1,3}.
# Card = {"r": 2..14, "s": 0 spades(trump) 1 hearts 2 diamonds 3 clubs}

var hands: Array = [[], [], [], []]
var bids: Array = [-1, -1, -1, -1]
var tricks_won: Array = [0, 0, 0, 0]
var team_scores: Array = [0, 0] # [us, them]
var team_bags: Array = [0, 0]
var trick: Array = []
var leader: int = 0
var current: int = 0
var dealer: int = 3
var phase: String = "bid" # bid | play | trick_pause | hand_over | match_over
var hand_num: int = 1
var spades_broken: bool = false
var tricks_played: int = 0
var timer: float = -1.0
var status_text: String = ""
var result_text: String = ""

const RANKS: Array = ["2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"]
const SUITS: Array = ["♠", "♥", "♦", "♣"]
const NAMES: Array = ["You", "West", "North", "East"]

func config() -> Dictionary:
	return {
		"title": "Spades Partner Cards",
		"tagline": "Bid it, trump it, bag them — partnership Spades!",
		"howto": "You and your North partner face West and East. First, everyone bids how many of the 13 tricks they will take — tap your bid from 0 (NIL) to 13. A NIL bid is worth +100 if you take no tricks at all, but -100 if you take even one.\n\nFollow the suit led if you can. Spades are always trump and beat every other suit, but they cannot be led until a spade has been played on another suit (spades are broken). Highest card of the led suit — or the highest spade — takes the trick.\n\nMake your team's combined bid to score 10 points per bid trick, plus 1 point for each overtrick (a bag). Collect 10 bags and you lose 100 points! Miss your bid and you lose 10 per bid trick. First team to the target wins. Virtual points only — no wagering.",
		"seed": 15575, "sfx_base": 440.0,
		"music_notes": [440.0, 523.3, 659.3, 783.99, 659.3, 523.3],
		"palette": {"bg_top": Color("#10243e"), "bg_bottom": Color("#1b3a5f"), "accent": Color("#ffd166"), "accent2": Color("#4cc9f0"), "panel": Color("#16304f")},
		"over_demo": "West and East reached the target first — bid braver with your partner!",
	}

func target() -> int:
	return 200 + 50 * (level - 1)

func draw_emblem(c: Vector2, r: float) -> void:
	var specs: Array = [[-0.52, 0.14, 13, 0], [0.0, -0.18, 14, 0], [0.52, 0.14, 12, 0]]
	for sp in specs:
		var ctr: Vector2 = c + Vector2(float(sp[0]) * r, float(sp[1]) * r)
		_draw_card(Rect2(ctr - Vector2(r * 0.34, r * 0.48), Vector2(r * 0.68, r * 0.96)), {"r": int(sp[2]), "s": int(sp[3])}, false)

func _suit_color(s: int) -> Color:
	return Color("#c0392b") if s == 1 or s == 2 else Color("#22262e")

func _card_name(card: Dictionary) -> String:
	return str(RANKS[int(card["r"]) - 2]) + str(SUITS[int(card["s"])])

func game_start() -> void:
	team_scores = [0, 0]
	team_bags = [0, 0]
	hand_num = 1
	dealer = 3
	score = 500
	_deal_hand()
	set_hint("Count your sure tricks, then tap your bid")

func _deal_hand() -> void:
	var deck: Array = []
	for s in 4:
		for r in range(2, 15):
			deck.append({"r": r, "s": s})
	deck.shuffle()
	hands = [deck.slice(0, 13), deck.slice(13, 26), deck.slice(26, 39), deck.slice(39, 52)]
	for p in 4:
		_sort_hand(hands[p])
	bids = [-1, -1, -1, -1]
	tricks_won = [0, 0, 0, 0]
	trick.clear()
	spades_broken = false
	tricks_played = 0
	result_text = ""
	phase = "bid"
	current = (dealer + 1) % 4
	status_text = "Hand " + str(hand_num) + " — bidding. " + ("Your bid first!" if current == 0 else str(NAMES[current]) + " bids first.")
	if current != 0:
		timer = 0.7

func _sort_hand(hand: Array) -> void:
	hand.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["s"]) != int(b["s"]):
			return int(a["s"]) < int(b["s"])
		return int(a["r"]) < int(b["r"]))

func setup_demo() -> void:
	team_scores = [140, 110]
	team_bags = [4, 7]
	score = 640
	hand_num = 5
	bids = [4, 3, 3, 3]
	phase = "play"
	leader = 1
	current = 1
	var guard: int = 0
	while tricks_played < 4 and guard < 60:
		guard += 1
		if phase == "trick_pause":
			_collect_trick()
		elif phase == "play":
			_play_card(current, _ai_choose(current))
	if phase == "trick_pause":
		_collect_trick()
	status_text = "Us " + str(int(team_scores[0])) + " — Them " + str(int(team_scores[1])) + ". Spades " + ("broken ♠" if spades_broken else "not broken yet") + "."

func _estimate_bid(p: int) -> int:
	var hand: Array = hands[p]
	var est: float = 0.0
	var spades: int = 0
	for s in 4:
		var suit_cards: Array = []
		for c in hand:
			if int(c["s"]) == s:
				suit_cards.append(int(c["r"]))
		if s == 0:
			spades = suit_cards.size()
		for r in suit_cards:
			if r == 14:
				est += 1.0
			elif r == 13:
				est += 0.75 if suit_cards.size() >= 2 else 0.35
			elif r == 12:
				est += 0.4 if suit_cards.size() >= 3 else 0.15
		if s != 0 and suit_cards.size() <= 1 and spades >= 3:
			est += 0.7 # ruffing value
	est += maxf(0.0, float(spades - 3)) * 0.8
	var bid: int = int(round(est))
	# Nil with a weak hand and no spade honours.
	if est < 1.2 and spades <= 2:
		var has_honour: bool = false
		for c in hand:
			if int(c["r"]) >= 13:
				has_honour = true
		if not has_honour and rng.randf() < 0.35 + 0.1 * float(level):
			return 0
	bid = clampi(bid, 1, 10)
	if level == 1 and rng.randf() < 0.3:
		bid = clampi(bid + rng.randi_range(-1, 1), 1, 10)
	return bid

func _place_bid(p: int, bid: int) -> void:
	bids[p] = bid
	play_sfx("pop", 0.9 + 0.05 * float(p))
	status_text = str(NAMES[p]) + " bid " + ("NIL!" if bid == 0 else str(bid)) + "."
	var next_p: int = (p + 1) % 4
	if bids[next_p] != -1:
		# Everyone has bid; player left of dealer leads.
		leader = (dealer + 1) % 4
		current = leader
		phase = "play"
		status_text = "Bids in: Us " + str(_team_bid(0)) + " vs Them " + str(_team_bid(1)) + ". " + str(NAMES[current]) + " leads."
		if current != 0:
			timer = 0.75
	else:
		current = next_p
		if current != 0:
			timer = 0.65

func _team_bid(team: int) -> int:
	var players: Array = [0, 2] if team == 0 else [1, 3]
	return int(bids[int(players[0])]) + int(bids[int(players[1])])

func _team_tricks(team: int) -> int:
	var players: Array = [0, 2] if team == 0 else [1, 3]
	return int(tricks_won[int(players[0])]) + int(tricks_won[int(players[1])])

func _legal_indices(p: int) -> Array:
	var hand: Array = hands[p]
	var legal: Array = []
	if trick.is_empty():
		for i in hand.size():
			if int(hand[i]["s"]) != 0 or spades_broken:
				legal.append(i)
		if legal.is_empty():
			for i in hand.size():
				legal.append(i)
		return legal
	var led_suit: int = int(trick[0]["card"]["s"])
	for i in hand.size():
		if int(hand[i]["s"]) == led_suit:
			legal.append(i)
	if legal.is_empty():
		for i in hand.size():
			legal.append(i)
	return legal

func _play_card(p: int, idx: int) -> void:
	var card: Dictionary = hands[p][idx]
	hands[p].remove_at(idx)
	var was_empty: bool = trick.is_empty()
	trick.append({"p": p, "card": card})
	if int(card["s"]) == 0 and not was_empty and int(trick[0]["card"]["s"]) != 0 and not spades_broken:
		spades_broken = true
		status_text = "Spades are broken! ♠"
	play_sfx("bounce", 0.9 + 0.04 * float(p))
	if trick.size() == 4:
		phase = "trick_pause"
		timer = 1.05
		status_text = str(NAMES[_trick_winner()]) + " takes the trick."
	else:
		current = (p + 1) % 4
		if current != 0:
			timer = 0.6

func _trick_winner() -> int:
	var led_suit: int = int(trick[0]["card"]["s"])
	var best_p: int = int(trick[0]["p"])
	var best_key: int = -1
	for entry in trick:
		var card: Dictionary = entry["card"]
		var key: int = -1
		if int(card["s"]) == 0:
			key = 100 + int(card["r"])
		elif int(card["s"]) == led_suit:
			key = int(card["r"])
		if key > best_key:
			best_key = key
			best_p = int(entry["p"])
	return best_p

func _collect_trick() -> void:
	var winner: int = _trick_winner()
	tricks_won[winner] = int(tricks_won[winner]) + 1
	trick.clear()
	tricks_played += 1
	if tricks_played >= 13:
		_end_hand()
		return
	leader = winner
	current = winner
	phase = "play"
	status_text = str(NAMES[current]) + " to lead. Tricks: Us " + str(_team_tricks(0)) + "/" + str(_team_bid(0)) + " • Them " + str(_team_tricks(1)) + "/" + str(_team_bid(1)) + "."
	if current != 0:
		timer = 0.6

func _score_team(team: int) -> String:
	var players: Array = [0, 2] if team == 0 else [1, 3]
	var contract: int = 0
	var contract_tricks: int = 0
	var nil_pts: int = 0
	var notes: Array = []
	for pp in players:
		var p: int = int(pp)
		if int(bids[p]) == 0:
			if int(tricks_won[p]) == 0:
				nil_pts += 100
				notes.append(str(NAMES[p]) + " NIL made +100")
			else:
				nil_pts -= 100
				notes.append(str(NAMES[p]) + " NIL broken -100")
				contract_tricks += int(tricks_won[p])
		else:
			contract += int(bids[p])
			contract_tricks += int(tricks_won[p])
	var pts: int = nil_pts
	if contract > 0:
		if contract_tricks >= contract:
			var bags: int = contract_tricks - contract
			pts += contract * 10 + bags
			team_bags[team] = int(team_bags[team]) + bags
			notes.append("bid " + str(contract) + " made, " + str(bags) + " bag(s)")
			while int(team_bags[team]) >= 10:
				team_bags[team] = int(team_bags[team]) - 10
				pts -= 100
				notes.append("10 bags: -100!")
		else:
			pts -= contract * 10
			notes.append("SET! bid " + str(contract) + ", took " + str(contract_tricks))
	team_scores[team] = int(team_scores[team]) + pts
	return ("Us" if team == 0 else "Them") + " " + ("+" if pts >= 0 else "") + str(pts) + " (" + ", ".join(notes) + ")"

func _end_hand() -> void:
	var line_us: String = _score_team(0)
	var line_them: String = _score_team(1)
	result_text = line_us + ".  " + line_them + ".  Score: Us " + str(int(team_scores[0])) + " — Them " + str(int(team_scores[1])) + " (bags " + str(int(team_bags[0])) + "–" + str(int(team_bags[1])) + ")."
	score = maxi(0, 500 + int(team_scores[0]))
	var us: int = int(team_scores[0])
	var them: int = int(team_scores[1])
	if (us >= target() or them >= target()) and us != them:
		phase = "match_over"
		if us > them:
			finish_game(true, result_text, "Partnership Wins!")
		else:
			finish_game(false, result_text)
	else:
		phase = "hand_over"
		play_sfx("coin")

func _ai_choose(p: int) -> int:
	var legal: Array = _legal_indices(p)
	var hand: Array = hands[p]
	var partner: int = (p + 2) % 4
	var team: int = 0 if p == 0 or p == 2 else 1
	var need_tricks: bool = _team_tricks(team) < _team_bid(team)
	var sloppy: float = maxf(0.0, 0.3 - 0.09 * float(level))
	if p != 0 and rng.randf() < sloppy:
		return int(legal[rng.randi_range(0, legal.size() - 1)])
	if trick.is_empty():
		# Cover a nil partner by leading low; otherwise lead an ace or low.
		if int(bids[partner]) == 0 and int(tricks_won[partner]) == 0:
			return _lowest(legal, hand)
		for oi in legal:
			var i: int = int(oi)
			if int(hand[i]["r"]) == 14 and int(hand[i]["s"]) != 0:
				return i
		if need_tricks and spades_broken:
			for oi in legal:
				var i2: int = int(oi)
				if int(hand[i2]["s"]) == 0 and int(hand[i2]["r"]) >= 13:
					return i2
		# Lead low from the longest non-spade suit.
		var best: int = int(legal[0])
		var best_key: float = 999.0
		for oi in legal:
			var i3: int = int(oi)
			var key: float = float(int(hand[i3]["r"])) + (30.0 if int(hand[i3]["s"]) == 0 else 0.0)
			if key < best_key:
				best_key = key
				best = i3
		return best
	var winner_now: int = _trick_winner()
	var partner_winning: bool = winner_now == partner
	var led_suit: int = int(trick[0]["card"]["s"])
	var following: bool = int(hand[int(legal[0])]["s"]) == led_suit
	# Nil bidder ducks everything.
	if int(bids[p]) == 0 and int(tricks_won[p]) == 0:
		if following:
			var duck: int = _highest_below(legal, hand, _winning_rank_in_suit(led_suit))
			return duck if duck >= 0 else _lowest(legal, hand)
		return _highest_non_spade(legal, hand)
	if partner_winning:
		# Don't overtake partner; shed low (or a bag-avoiding high card late).
		if following:
			return _lowest(legal, hand)
		return _highest_non_spade(legal, hand)
	# Try to win cheaply if the team still needs tricks.
	var win_idx: int = _cheapest_win(legal, hand)
	if win_idx >= 0 and (need_tricks or trick.size() == 3):
		return win_idx
	if following:
		return _lowest(legal, hand)
	return _highest_non_spade(legal, hand)

func _winning_rank_in_suit(suit: int) -> int:
	var best: int = -1
	for entry in trick:
		var card: Dictionary = entry["card"]
		if int(card["s"]) == suit:
			best = maxi(best, int(card["r"]))
	return best

func _lowest(legal: Array, hand: Array) -> int:
	var best: int = int(legal[0])
	for oi in legal:
		var i: int = int(oi)
		var key: int = int(hand[i]["r"]) + (100 if int(hand[i]["s"]) == 0 else 0)
		var best_key: int = int(hand[best]["r"]) + (100 if int(hand[best]["s"]) == 0 else 0)
		if key < best_key:
			best = i
	return best

func _highest_non_spade(legal: Array, hand: Array) -> int:
	var best: int = -1
	for oi in legal:
		var i: int = int(oi)
		if int(hand[i]["s"]) != 0 and (best < 0 or int(hand[i]["r"]) > int(hand[best]["r"])):
			best = i
	return best if best >= 0 else _lowest(legal, hand)

func _highest_below(legal: Array, hand: Array, rank_cap: int) -> int:
	var best: int = -1
	for oi in legal:
		var i: int = int(oi)
		if int(hand[i]["r"]) < rank_cap and (best < 0 or int(hand[i]["r"]) > int(hand[best]["r"])):
			best = i
	return best

func _cheapest_win(legal: Array, hand: Array) -> int:
	var led_suit: int = int(trick[0]["card"]["s"])
	var spade_in_trick: int = _winning_rank_in_suit(0)
	var best: int = -1
	var best_key: int = 999
	for oi in legal:
		var i: int = int(oi)
		var card: Dictionary = hand[i]
		var key: int = -1
		if int(card["s"]) == 0 and int(card["r"]) > spade_in_trick:
			key = 100 + int(card["r"])
		elif int(card["s"]) == led_suit and spade_in_trick < 0 and int(card["r"]) > _winning_rank_in_suit(led_suit):
			key = int(card["r"])
		if key >= 0 and key < best_key:
			best_key = key
			best = i
	return best

func game_update(delta: float) -> void:
	if timer > 0.0:
		timer -= delta
		if timer <= 0.0:
			if phase == "bid" and current != 0:
				_place_bid(current, _estimate_bid(current))
			elif phase == "trick_pause":
				_collect_trick()
			elif phase == "play" and current != 0:
				_play_card(current, _ai_choose(current))

func game_button(id: String) -> bool:
	if id.begins_with("bid_") and phase == "bid" and current == 0:
		_place_bid(0, int(id.trim_prefix("bid_")))
		return true
	if id == "next_hand" and phase == "hand_over":
		hand_num += 1
		dealer = (dealer + 1) % 4
		_deal_hand()
		return true
	return false

# ---------- layout ----------
func _card_size() -> Vector2:
	return Vector2(92.0, 130.0) * S

func _hand_rects() -> Array:
	var rects: Array = []
	var n: int = hands[0].size()
	var cs: Vector2 = _card_size()
	var step: float = cs.x + 6.0 * S
	if n > 1:
		step = minf(step, (W - 2.0 * margin() - cs.x) / float(n - 1))
	var total_w: float = cs.x + step * float(maxi(0, n - 1))
	var x0: float = (W - total_w) / 2.0
	var y: float = H - cs.y - 24.0 * S
	for i in n:
		rects.append(Rect2(x0 + step * float(i), y, cs.x, cs.y))
	return rects

func game_press(pos: Vector2) -> void:
	if phase != "play" or current != 0:
		return
	var rects: Array = _hand_rects()
	for i in range(rects.size() - 1, -1, -1):
		if Rect2(rects[i]).has_point(pos):
			var legal: Array = _legal_indices(0)
			if legal.has(i):
				_play_card(0, i)
			else:
				play_sfx("hit", 0.8)
				add_shake(2.0)
				status_text = "You must follow suit!" if not trick.is_empty() else "Spades can't be led until they're broken."
			return

func _draw_card(rect: Rect2, card: Dictionary, glow: bool) -> void:
	if glow:
		rr(rect.grow(4.0 * S), Color(col("accent"), 0.85), 13.0 * S)
	rr(rect, Color("#fdfcf7"), 11.0 * S, Color(0, 0, 0, 0.35), 2)
	var c: Color = _suit_color(int(card["s"]))
	text_left(str(RANKS[int(card["r"]) - 2]), rect.position + Vector2(7.0 * S, 16.0 * S), 29.0 * S, c)
	text_left(str(SUITS[int(card["s"])]), rect.position + Vector2(7.0 * S, 44.0 * S), 25.0 * S, c)
	text_center(str(SUITS[int(card["s"])]), rect.get_center() + Vector2(0, 15.0 * S), 50.0 * S, c, rect.size.x)

func _draw_back(rect: Rect2) -> void:
	rr(rect, Color("#274b73"), 9.0 * S, Color(0, 0, 0, 0.35), 2)
	rr(rect.grow(-6.0 * S), Color(1, 1, 1, 0.13), 7.0 * S, Color(1, 1, 1, 0.4), 1)
	draw_circle(rect.get_center(), 6.0 * S, col("accent"))

func _seat_label(p: int, pos: Vector2) -> void:
	var label: String = str(NAMES[p])
	if int(bids[p]) >= 0:
		label += "  bid " + ("NIL" if int(bids[p]) == 0 else str(int(bids[p]))) + "  •  " + str(int(tricks_won[p])) + " tricks"
	var active: bool = (phase in ["bid", "play"]) and current == p
	chip(Rect2(pos.x - 128.0 * S, pos.y - 23.0 * S, 256.0 * S, 46.0 * S), ("▶ " if active else "") + label, 23.0)

func game_draw() -> void:
	hud("US " + str(int(team_scores[0])) + "  •  THEM " + str(int(team_scores[1])), "FIRST TO " + str(target()))
	# North partner backs (top centre)
	_seat_label(2, Vector2(W / 2.0, top_y() + 88.0 * S))
	var n: int = hands[2].size()
	var step_n: float = minf(42.0 * S, 470.0 * S / float(maxi(1, n)))
	for i in n:
		_draw_back(Rect2(W / 2.0 - step_n * float(n) / 2.0 + float(i) * step_n, top_y() + 116.0 * S, 54.0 * S, 76.0 * S))
	# West / East
	_seat_label(1, Vector2(150.0 * S, 252.0 * S))
	_seat_label(3, Vector2(W - 150.0 * S, 252.0 * S))
	for p in [1, 3]:
		var cnt: int = hands[p].size()
		var step_v: float = minf(17.0 * S, 200.0 * S / float(maxi(1, cnt)))
		var x: float = 66.0 * S if p == 1 else W - 120.0 * S
		for i in cnt:
			_draw_back(Rect2(x, 284.0 * S + float(i) * step_v, 54.0 * S, 76.0 * S))
	# Trick area
	var ctr := Vector2(W / 2.0, 408.0 * S)
	rr(Rect2(ctr - Vector2(210.0, 150.0) * S, Vector2(420.0, 300.0) * S), Color(0, 0, 0, 0.2), 60.0 * S, Color(1, 1, 1, 0.15), 1)
	var offsets: Array = [Vector2(0, 66), Vector2(-118, 0), Vector2(0, -66), Vector2(118, 0)]
	for entry in trick:
		var p2: int = int(entry["p"])
		var cpos: Vector2 = ctr + Vector2(offsets[p2]) * S
		_draw_card(Rect2(cpos - _card_size() / 2.0, _card_size()), entry["card"], false)
	if trick.is_empty() and phase == "play":
		text_center("Trick " + str(tricks_played + 1) + " of 13", ctr, 27.0 * S, Color(1, 1, 1, 0.6), 380.0 * S)
	text_center(status_text, Vector2(W / 2.0, 234.0 * S), 27.0 * S, Color.WHITE, 760.0 * S)
	_seat_label(0, Vector2(150.0 * S, H - 196.0 * S))
	text_right("Bags Us " + str(int(team_bags[0])) + " • Them " + str(int(team_bags[1])) + "  •  Spades " + ("BROKEN ♠" if spades_broken else "not broken"), Vector2(W - margin(), H - 196.0 * S), 24.0 * S, Color(1, 1, 1, 0.8))
	# Player hand
	var legal: Array = _legal_indices(0) if phase == "play" and current == 0 else []
	var rects: Array = _hand_rects()
	for i in hands[0].size():
		_draw_card(Rect2(rects[i]), hands[0][i], legal.has(i))
	if phase == "bid" and current == 0:
		var r := Rect2(W / 2.0 - 340.0 * S, 252.0 * S, 680.0 * S, 238.0 * S)
		panel(r)
		text_center("YOUR BID — tricks you will take", r.get_center() + Vector2(0, -88.0 * S), 30.0 * S, Color.WHITE, r.size.x)
		var bw: float = 82.0 * S
		for b in 14:
			var row: int = b / 7
			var col_i: int = b % 7
			var bx: float = r.get_center().x - 3.5 * (bw + 8.0 * S) + float(col_i) * (bw + 8.0 * S)
			var by: float = r.get_center().y - 58.0 * S + float(row) * 88.0 * S
			var label: String = "NIL" if b == 0 else str(b)
			add_button("bid_" + str(b), Rect2(bx, by, bw, 76.0 * S), label, col("accent2") if b == 0 else col("accent"), Color("#10243e"), 30.0)
	if phase == "hand_over":
		var r2 := Rect2(W / 2.0 - 400.0 * S, H / 2.0 - 168.0 * S, 800.0 * S, 336.0 * S)
		panel(r2)
		text_center("HAND " + str(hand_num) + " DONE", r2.get_center() + Vector2(0, -122.0 * S), 40.0 * S, Color.WHITE, r2.size.x)
		draw_wrapped(result_text, r2.get_center().x, r2.get_center().y - 68.0 * S, 28.0 * S, Color(1, 1, 1, 0.92), r2.size.x - 70.0 * S, 1.3)
		add_button("next_hand", Rect2(r2.get_center().x - 170.0 * S, r2.get_center().y + 84.0 * S, 340.0 * S, 72.0 * S), "NEXT HAND ▶", col("accent"), Color("#10243e"), 32.0)
