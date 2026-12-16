extends "res://scripts/framework.gd"
# Hearts Card Trick — real Hearts vs 3 AI. Virtual points only, no wagering.
# Players: 0 you (bottom), 1 West, 2 North, 3 East.
# Card = {"r": 2..14 (11 J, 12 Q, 13 K, 14 A), "s": 0 spades 1 hearts 2 diamonds 3 clubs}

var hands: Array = [[], [], [], []]
var totals: Array = [0, 0, 0, 0]
var hand_points: Array = [0, 0, 0, 0]
var trick: Array = [] # [{"p": player, "card": {...}}] in play order
var leader: int = 0
var current: int = 0
var phase: String = "pass" # pass | play | trick_pause | hand_over | match_over
var pass_dir: int = 0 # 0 left, 1 right, 2 across, 3 hold
var hand_num: int = 1
var selected: Array = [] # indices into player hand chosen to pass
var hearts_broken: bool = false
var tricks_played: int = 0
var timer: float = -1.0
var status_text: String = ""
var result_text: String = ""
var last_trick_winner: int = -1

const RANKS: Array = ["2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"]
const SUITS: Array = ["♠", "♥", "♦", "♣"]
const NAMES: Array = ["You", "West", "North", "East"]

func config() -> Dictionary:
	return {
		"title": "Hearts Card Trick",
		"tagline": "Dodge the hearts, dump the Queen, shoot the moon!",
		"howto": "Four players, 13 cards each. Before each hand, tap 3 cards to pass — the direction rotates left, right, across, then a hold hand with no passing. The 2 of clubs leads the first trick.\n\nYou must follow the suit led if you can; the highest card of that suit takes the trick and leads next. Hearts cannot be led until a heart has been discarded on another suit (hearts are broken). No points may fall on the first trick.\n\nEach heart taken costs 1 point and the Queen of spades costs 13. Take ALL 26 points in one hand to shoot the moon: everyone else gets 26 instead! When someone reaches the target, the LOWEST score wins. Virtual points only — no wagering.",
		"seed": 15474, "sfx_base": 523.3,
		"music_notes": [523.3, 659.3, 783.99, 659.3, 587.3, 493.9],
		"palette": {"bg_top": Color("#4a1030"), "bg_bottom": Color("#701a44"), "accent": Color("#ff5d8f"), "accent2": Color("#ffd166"), "panel": Color("#57153a")},
		"over_demo": "Someone hit the target with a lower score — pass that Queen away!",
	}

func target() -> int:
	return [50, 75, 100][mini(level - 1, 2)]

func draw_emblem(c: Vector2, r: float) -> void:
	var specs: Array = [[-0.5, 0.14, 12, 0], [0.0, -0.18, 14, 1], [0.5, 0.14, 13, 1]]
	for sp in specs:
		var ctr: Vector2 = c + Vector2(float(sp[0]) * r, float(sp[1]) * r)
		_draw_card(Rect2(ctr - Vector2(r * 0.34, r * 0.48), Vector2(r * 0.68, r * 0.96)), {"r": int(sp[2]), "s": int(sp[3])}, false)

func _suit_color(s: int) -> Color:
	return Color("#c0392b") if s == 1 or s == 2 else Color("#22262e")

func _card_name(card: Dictionary) -> String:
	return str(RANKS[int(card["r"]) - 2]) + str(SUITS[int(card["s"])])

func _points_of(card: Dictionary) -> int:
	if int(card["s"]) == 1:
		return 1
	if int(card["s"]) == 0 and int(card["r"]) == 12:
		return 13
	return 0

func game_start() -> void:
	totals = [0, 0, 0, 0]
	hand_num = 1
	pass_dir = 0
	score = target() * 4
	_deal_hand()
	set_hint("Tap 3 cards to pass, then press PASS")

func _deal_hand() -> void:
	var deck: Array = []
	for s in 4:
		for r in range(2, 15):
			deck.append({"r": r, "s": s})
	deck.shuffle()
	hands = [deck.slice(0, 13), deck.slice(13, 26), deck.slice(26, 39), deck.slice(39, 52)]
	for p in 4:
		_sort_hand(hands[p])
	hand_points = [0, 0, 0, 0]
	trick.clear()
	hearts_broken = false
	tricks_played = 0
	selected.clear()
	last_trick_winner = -1
	result_text = ""
	if pass_dir == 3:
		status_text = "Hold hand — no passing. The 2♣ leads."
		_begin_play()
	else:
		phase = "pass"
		var dirs: Array = ["LEFT to West", "RIGHT to East", "ACROSS to North"]
		status_text = "Pass 3 cards " + str(dirs[pass_dir]) + "."

func _sort_hand(hand: Array) -> void:
	hand.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["s"]) != int(b["s"]):
			return int(a["s"]) < int(b["s"])
		return int(a["r"]) < int(b["r"]))

func setup_demo() -> void:
	totals = [12, 20, 8, 15]
	score = (target() - 12) * 4
	hand_num = 3
	# Auto-pass and auto-play a few tricks for an attractive mid-hand board.
	_ai_pass_all()
	_begin_play()
	var guard: int = 0
	while tricks_played < 4 and guard < 60:
		guard += 1
		if phase == "trick_pause":
			_collect_trick()
		elif phase == "play":
			_play_card(current, _ai_choose(current))
	if phase == "trick_pause":
		_collect_trick()
	status_text = "Hearts are " + ("broken" if hearts_broken else "still safe") + " — Q♠ is lurking somewhere!"

func _pass_target(p: int) -> int:
	match pass_dir:
		0: return (p + 1) % 4
		1: return (p + 3) % 4
		2: return (p + 2) % 4
	return p

func _ai_pass_cards(p: int) -> Array:
	var hand: Array = hands[p]
	var scored: Array = []
	for i in hand.size():
		var card: Dictionary = hand[i]
		var r: int = int(card["r"])
		var s: int = int(card["s"])
		var danger: float = 0.0
		if s == 0 and r == 12:
			danger = 100.0
		elif s == 0 and r >= 13:
			danger = 80.0 + float(r)
		elif s == 1:
			danger = 30.0 + float(r) * 2.0
		else:
			danger = float(r)
		# Short-suit bonus: voiding a suit lets you dump points later.
		var suit_count: int = 0
		for c in hand:
			if int(c["s"]) == s:
				suit_count += 1
		if suit_count <= 3 and s != 0:
			danger += 18.0
		danger += rng.randf_range(0.0, maxf(0.0, 14.0 - 4.0 * float(level)))
		scored.append([danger, i])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	return [int(scored[0][1]), int(scored[1][1]), int(scored[2][1])]

func _apply_passes(passes: Array) -> void:
	var moving: Array = [[], [], [], []]
	for p in 4:
		var idxs: Array = passes[p]
		idxs.sort()
		idxs.reverse()
		for i in idxs:
			moving[_pass_target(p)].append(hands[p][int(i)])
			hands[p].remove_at(int(i))
	for p in 4:
		hands[p].append_array(moving[p])
		_sort_hand(hands[p])

func _ai_pass_all() -> void:
	var passes: Array = [[], [], [], []]
	for p in 4:
		passes[p] = _ai_pass_cards(p)
	_apply_passes(passes)

func _begin_play() -> void:
	phase = "play"
	for p in 4:
		for c in hands[p]:
			if int(c["s"]) == 3 and int(c["r"]) == 2:
				leader = p
				current = p
	if current == 0:
		status_text = "You hold the 2♣ — tap it to lead the first trick."
	else:
		status_text = str(NAMES[current]) + " leads the 2♣."
		timer = 0.7

func _legal_indices(p: int) -> Array:
	var hand: Array = hands[p]
	var legal: Array = []
	if tricks_played == 0 and trick.is_empty():
		for i in hand.size():
			if int(hand[i]["s"]) == 3 and int(hand[i]["r"]) == 2:
				return [i]
	if trick.is_empty():
		# Leading: no hearts until broken (unless only hearts remain).
		for i in hand.size():
			if int(hand[i]["s"]) != 1 or hearts_broken:
				legal.append(i)
		if legal.is_empty():
			for i in hand.size():
				legal.append(i)
		return legal
	var led_suit: int = int(trick[0]["card"]["s"])
	for i in hand.size():
		if int(hand[i]["s"]) == led_suit:
			legal.append(i)
	if not legal.is_empty():
		return legal
	# Void in led suit: anything goes, except no points on the first trick.
	for i in hand.size():
		if tricks_played == 0 and _points_of(hand[i]) > 0:
			continue
		legal.append(i)
	if legal.is_empty():
		for i in hand.size():
			legal.append(i)
	return legal

func _play_card(p: int, idx: int) -> void:
	var card: Dictionary = hands[p][idx]
	hands[p].remove_at(idx)
	trick.append({"p": p, "card": card})
	if int(card["s"]) == 1 and not trick.is_empty() and int(trick[0]["card"]["s"]) != 1:
		if not hearts_broken:
			hearts_broken = true
			status_text = "Hearts are broken!"
	play_sfx("bounce", 0.9 + 0.04 * float(p))
	if trick.size() == 4:
		phase = "trick_pause"
		timer = 1.05
		var winner: int = _trick_winner()
		var pts: int = 0
		for entry in trick:
			pts += _points_of(entry["card"])
		status_text = str(NAMES[winner]) + " takes the trick" + (" (+" + str(pts) + " pts)" if pts > 0 else "") + "."
		if pts >= 13:
			play_sfx("explode", 1.3)
			add_shake(4.0)
	else:
		current = (p + 1) % 4
		if current != 0:
			timer = 0.62

func _trick_winner() -> int:
	var led_suit: int = int(trick[0]["card"]["s"])
	var best_p: int = int(trick[0]["p"])
	var best_r: int = -1
	for entry in trick:
		var card: Dictionary = entry["card"]
		if int(card["s"]) == led_suit and int(card["r"]) > best_r:
			best_r = int(card["r"])
			best_p = int(entry["p"])
	return best_p

func _collect_trick() -> void:
	var winner: int = _trick_winner()
	var pts: int = 0
	for entry in trick:
		pts += _points_of(entry["card"])
	hand_points[winner] = int(hand_points[winner]) + pts
	last_trick_winner = winner
	trick.clear()
	tricks_played += 1
	if tricks_played >= 13:
		_end_hand()
		return
	leader = winner
	current = winner
	phase = "play"
	if current == 0:
		status_text = "Your lead — hearts " + ("are broken." if hearts_broken else "cannot be led yet.")
	else:
		status_text = str(NAMES[current]) + " leads."
		timer = 0.62

func _end_hand() -> void:
	var shooter: int = -1
	for p in 4:
		if int(hand_points[p]) == 26:
			shooter = p
	var lines: Array = []
	for p in 4:
		var gained: int = int(hand_points[p])
		if shooter >= 0:
			gained = 0 if p == shooter else 26
		totals[p] = int(totals[p]) + gained
		lines.append(str(NAMES[p]) + " +" + str(gained) + " → " + str(int(totals[p])))
	if shooter >= 0:
		result_text = str(NAMES[shooter]) + " SHOT THE MOON! " + "  •  ".join(lines)
		play_sfx("win", 1.2)
	else:
		result_text = "Hand " + str(hand_num) + " points: " + "  •  ".join(lines)
	score = maxi(0, (target() - int(totals[0])) * 4)
	var someone_done: bool = false
	for p in 4:
		if int(totals[p]) >= target():
			someone_done = true
	if someone_done:
		var best_p: int = 0
		for p in 4:
			if int(totals[p]) < int(totals[best_p]):
				best_p = p
		phase = "match_over"
		var summary: String = result_text + ". Final: You " + str(int(totals[0])) + ", West " + str(int(totals[1])) + ", North " + str(int(totals[2])) + ", East " + str(int(totals[3])) + "."
		if best_p == 0:
			finish_game(true, summary, "Lowest Score — You Win!")
		else:
			finish_game(false, summary + " " + str(NAMES[best_p]) + " wins with the lowest score.")
	else:
		phase = "hand_over"
		play_sfx("coin")

func _ai_choose(p: int) -> int:
	var legal: Array = _legal_indices(p)
	var hand: Array = hands[p]
	var sloppy: float = maxf(0.0, 0.35 - 0.1 * float(level))
	if rng.randf() < sloppy:
		return int(legal[rng.randi_range(0, legal.size() - 1)])
	var has_queen: bool = false
	for c in hand:
		if int(c["s"]) == 0 and int(c["r"]) == 12:
			has_queen = true
	if trick.is_empty():
		# Lead low from a safe suit; never lead spades holding A/K without Q
		# unless spades are long. Lead hearts low only if broken and safe.
		var best: int = int(legal[0])
		var best_score: float = 999.0
		for oi in legal:
			var i: int = int(oi)
			var card: Dictionary = hand[i]
			var s: float = float(int(card["r"]))
			if int(card["s"]) == 0 and int(card["r"]) >= 13 and not has_queen:
				s += 60.0
			if int(card["s"]) == 0 and int(card["r"]) == 12:
				s += 40.0
			if int(card["s"]) == 1:
				s += 12.0
			if s < best_score:
				best_score = s
				best = i
		return best
	var led_suit: int = int(trick[0]["card"]["s"])
	var following: bool = int(hand[int(legal[0])]["s"]) == led_suit
	if following:
		var winning_r: int = -1
		var trick_pts: int = 0
		for entry in trick:
			var card2: Dictionary = entry["card"]
			trick_pts += _points_of(card2)
			if int(card2["s"]) == led_suit:
				winning_r = maxi(winning_r, int(card2["r"]))
		# Dump A/K of spades under the queen, or the queen on A/K.
		if led_suit == 0:
			for oi in legal:
				var i2: int = int(oi)
				if int(hand[i2]["r"]) == 12 and winning_r >= 13:
					return i2
			if not has_queen:
				var sorted_legal: Array = legal.duplicate()
				sorted_legal.sort_custom(func(a: int, b: int) -> bool: return int(hand[a]["r"]) > int(hand[b]["r"]))
				if int(hand[int(sorted_legal[0])]["r"]) >= 13:
					return int(sorted_legal[0])
		# Duck under the current winner if possible (highest safe card),
		# otherwise shed the highest card.
		var duck: int = -1
		var duck_r: int = -1
		var shed: int = int(legal[0])
		var shed_r: int = -1
		for oi in legal:
			var i3: int = int(oi)
			var r: int = int(hand[i3]["r"])
			if r < winning_r and r > duck_r:
				duck_r = r
				duck = i3
			if r > shed_r:
				shed_r = r
				shed = i3
		var last_to_play: bool = trick.size() == 3
		if duck >= 0 and (trick_pts > 0 or not last_to_play or led_suit == 1):
			return duck
		if last_to_play and trick_pts == 0:
			return shed
		return duck if duck >= 0 else shed
	# Void: dump the queen, then high hearts, then high spades, then highest.
	var dump_order: Array = []
	for oi in legal:
		var i4: int = int(oi)
		var card3: Dictionary = hand[i4]
		var rank_score: float = float(int(card3["r"]))
		if int(card3["s"]) == 0 and int(card3["r"]) == 12:
			rank_score = 200.0
		elif int(card3["s"]) == 1:
			rank_score = 100.0 + float(int(card3["r"]))
		elif int(card3["s"]) == 0 and int(card3["r"]) >= 13:
			rank_score = 80.0 + float(int(card3["r"]))
		dump_order.append([rank_score, i4])
	dump_order.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	return int(dump_order[0][1])

func game_update(delta: float) -> void:
	if timer > 0.0:
		timer -= delta
		if timer <= 0.0:
			if phase == "trick_pause":
				_collect_trick()
			elif phase == "play" and current != 0:
				_play_card(current, _ai_choose(current))

func game_button(id: String) -> bool:
	if id == "pass_btn" and phase == "pass" and selected.size() == 3:
		var passes: Array = [selected.duplicate(), _ai_pass_cards(1), _ai_pass_cards(2), _ai_pass_cards(3)]
		_apply_passes(passes)
		selected.clear()
		play_sfx("splash")
		status_text = "Cards passed!"
		_begin_play()
		return true
	if id == "next_hand" and phase == "hand_over":
		hand_num += 1
		pass_dir = (pass_dir + 1) % 4
		_deal_hand()
		return true
	return false

# ---------- layout ----------
func _card_size() -> Vector2:
	return Vector2(88.0, 124.0) * S

func _hand_rects() -> Array:
	var rects: Array = []
	var n: int = hands[0].size()
	var cs: Vector2 = _card_size()
	var step: float = cs.x + 6.0 * S
	if n > 1:
		step = minf(step, (W - 2.0 * margin() - cs.x) / float(n - 1))
	var total_w: float = cs.x + step * float(maxi(0, n - 1))
	var x0: float = (W - total_w) / 2.0
	var y: float = H - cs.y - 118.0 * S
	for i in n:
		var lift: float = 30.0 * S if selected.has(i) else 0.0
		rects.append(Rect2(x0 + step * float(i), y - lift, cs.x, cs.y))
	return rects

func game_press(pos: Vector2) -> void:
	var rects: Array = _hand_rects()
	for i in range(rects.size() - 1, -1, -1):
		if Rect2(rects[i]).has_point(pos):
			if phase == "pass":
				if selected.has(i):
					selected.erase(i)
					play_sfx("click", 0.9)
				elif selected.size() < 3:
					selected.append(i)
					play_sfx("click")
				else:
					status_text = "Already 3 chosen — tap one to un-pick it."
					play_sfx("hit", 0.8)
				return
			if phase == "play" and current == 0:
				var legal: Array = _legal_indices(0)
				if legal.has(i):
					_play_card(0, i)
				else:
					play_sfx("hit", 0.8)
					add_shake(2.0)
					if tricks_played == 0 and trick.is_empty():
						status_text = "The 2♣ must lead the first trick."
					elif not trick.is_empty():
						status_text = "You must follow suit if you can!"
					else:
						status_text = "Hearts can't be led until they're broken."
				return
			return

func _draw_card(rect: Rect2, card: Dictionary, glow: bool) -> void:
	if glow:
		rr(rect.grow(4.0 * S), Color(col("accent2"), 0.85), 13.0 * S)
	rr(rect, Color("#fdfcf7"), 11.0 * S, Color(0, 0, 0, 0.35), 2)
	var c: Color = _suit_color(int(card["s"]))
	text_left(str(RANKS[int(card["r"]) - 2]), rect.position + Vector2(7.0 * S, 16.0 * S), 29.0 * S, c)
	text_left(str(SUITS[int(card["s"])]), rect.position + Vector2(7.0 * S, 44.0 * S), 25.0 * S, c)
	text_center(str(SUITS[int(card["s"])]), rect.get_center() + Vector2(0, 15.0 * S), 50.0 * S, c, rect.size.x)
	if int(card["s"]) == 0 and int(card["r"]) == 12:
		text_center("13 PTS!", rect.get_center() + Vector2(0, rect.size.y * 0.36), 19.0 * S, Color("#c0392b"), rect.size.x)

func _draw_back(rect: Rect2) -> void:
	rr(rect, Color("#5b2a6e"), 9.0 * S, Color(0, 0, 0, 0.35), 2)
	rr(rect.grow(-6.0 * S), Color(1, 1, 1, 0.13), 7.0 * S, Color(1, 1, 1, 0.4), 1)
	draw_circle(rect.get_center(), 6.0 * S, col("accent"))

func _seat_label(p: int, pos: Vector2) -> void:
	var label: String = str(NAMES[p]) + "  " + str(int(totals[p])) + " pts"
	if int(hand_points[p]) > 0:
		label += "  (+" + str(int(hand_points[p])) + ")"
	var active: bool = phase == "play" and current == p
	chip(Rect2(pos.x - 105.0 * S, pos.y - 24.0 * S, 210.0 * S, 48.0 * S), ("▶ " if active else "") + label, 24.0)

func game_draw() -> void:
	hud("YOU " + str(int(totals[0])) + " PTS", "TARGET " + str(target()))
	# North (top) backs
	_seat_label(2, Vector2(W / 2.0, top_y() + 96.0 * S))
	var n: int = hands[2].size()
	var step_n: float = minf(40.0 * S, 430.0 * S / float(maxi(1, n)))
	for i in n:
		_draw_back(Rect2(W / 2.0 - step_n * float(n) / 2.0 + float(i) * step_n, top_y() + 128.0 * S, 52.0 * S, 74.0 * S))
	# West / East backs (vertical stacks)
	_seat_label(1, Vector2(118.0 * S, 470.0 * S))
	_seat_label(3, Vector2(W - 118.0 * S, 470.0 * S))
	for p in [1, 3]:
		var cnt: int = hands[p].size()
		var step_v: float = minf(34.0 * S, 380.0 * S / float(maxi(1, cnt)))
		var x: float = 52.0 * S if p == 1 else W - 104.0 * S
		for i in cnt:
			_draw_back(Rect2(x, 510.0 * S + float(i) * step_v, 52.0 * S, 74.0 * S))
	# Trick area
	var ctr := Vector2(W / 2.0, 640.0 * S)
	rr(Rect2(ctr - Vector2(190.0, 190.0) * S, Vector2(380.0, 380.0) * S), Color(0, 0, 0, 0.2), 90.0 * S, Color(1, 1, 1, 0.15), 1)
	var offsets: Array = [Vector2(0, 92), Vector2(-104, 0), Vector2(0, -92), Vector2(104, 0)]
	for entry in trick:
		var p2: int = int(entry["p"])
		var cpos: Vector2 = ctr + Vector2(offsets[p2]) * S
		_draw_card(Rect2(cpos - _card_size() / 2.0, _card_size()), entry["card"], false)
	if trick.is_empty() and phase == "play":
		text_center("Trick " + str(tricks_played + 1) + " of 13", ctr, 27.0 * S, Color(1, 1, 1, 0.6), 340.0 * S)
	text_center(status_text, Vector2(W / 2.0, 900.0 * S), 28.0 * S, Color.WHITE, W - 2.0 * margin())
	_seat_label(0, Vector2(W / 2.0, 948.0 * S))
	# Player hand
	var legal: Array = _legal_indices(0) if phase == "play" and current == 0 else []
	var rects: Array = _hand_rects()
	for i in hands[0].size():
		_draw_card(Rect2(rects[i]), hands[0][i], legal.has(i) or selected.has(i))
	if phase == "pass":
		var label: String = "PASS 3 CARDS (" + str(selected.size()) + "/3)"
		add_button("pass_btn", Rect2(W / 2.0 - 190.0 * S, H - 96.0 * S, 380.0 * S, 76.0 * S), label, col("accent") if selected.size() == 3 else Color(1, 1, 1, 0.25), Color.WHITE, 32.0)
	else:
		text_center("Hearts " + ("BROKEN ♥" if hearts_broken else "not broken") + "  •  Hand " + str(hand_num) + "  •  Lowest score wins", Vector2(W / 2.0, H - 52.0 * S), 25.0 * S, Color(1, 1, 1, 0.8), W - 2.0 * margin())
	if phase == "hand_over":
		var r := Rect2(W / 2.0 - 320.0 * S, H / 2.0 - 190.0 * S, 640.0 * S, 380.0 * S)
		panel(r)
		text_center("HAND " + str(hand_num) + " DONE", r.get_center() + Vector2(0, -132.0 * S), 40.0 * S, Color.WHITE, r.size.x)
		draw_wrapped(result_text, r.get_center().x, r.get_center().y - 72.0 * S, 29.0 * S, Color(1, 1, 1, 0.92), r.size.x - 64.0 * S, 1.3)
		text_center("Target " + str(target()) + " — lowest score wins", r.get_center() + Vector2(0, 66.0 * S), 28.0 * S, col("accent2"), r.size.x)
		add_button("next_hand", Rect2(r.get_center().x - 170.0 * S, r.get_center().y + 96.0 * S, 340.0 * S, 72.0 * S), "NEXT HAND ▶", col("accent"), Color.WHITE, 32.0)
