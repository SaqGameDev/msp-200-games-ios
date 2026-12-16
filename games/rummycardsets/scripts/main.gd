extends "res://scripts/framework.gd"
# Rummy Card Sets — gin-rummy style vs AI. Virtual points only, no wagering.
# Card = {"r": 1..13, "s": 0..3 spades/hearts/diamonds/clubs}. Ace is low.
# Deadwood is computed exactly: every legal meld is enumerated and a bitmask
# DP finds the arrangement leaving the fewest deadwood points.

var player_hand: Array = []
var ai_hand: Array = []
var stock: Array = []
var discard_pile: Array = []
var player_pts: int = 0
var ai_pts: int = 0
var hand_num: int = 1
var phase: String = "draw" # draw | discard | ai_draw | ai_discard | hand_over | match_over
var selected: int = -1
var timer: float = -1.0
var status_text: String = ""
var result_text: String = ""
var sort_by_suit: bool = false
var reveal_ai: bool = false
var drew_from_discard: bool = false

const RANKS: Array = ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]
const SUITS: Array = ["♠", "♥", "♦", "♣"]

func config() -> Dictionary:
	return {
		"title": "Rummy Card Sets",
		"tagline": "Meld sets and runs, knock low, go gin!",
		"howto": "You and the AI each hold 10 cards. On your turn tap the stock or the face-up discard to draw, then tap a card to select it and DISCARD it. Build melds: sets of 3-4 cards of one rank, or runs of 3+ in one suit (Ace is low). Cards outside melds are deadwood — face cards count 10, Aces 1. Gold-edged cards are already melded.\n\nWhen your deadwood after discarding would be 10 or less, the KNOCK button appears. Knock to end the hand: you score the difference in deadwood. Knock with zero deadwood for GIN and a 25-point bonus. But beware the undercut — if the defender's deadwood is equal or lower, they score the difference plus 25!\n\nFirst to the target takes the match. Higher levels raise the target and the AI knocks sharper and defends better. Virtual points only — no wagering, ever.",
		"seed": 15373, "sfx_base": 466.2,
		"music_notes": [466.2, 587.3, 698.5, 880.0, 698.5, 587.3],
		"palette": {"bg_top": Color("#5c1a1a"), "bg_bottom": Color("#7a2424"), "accent": Color("#f4b942"), "accent2": Color("#2ec4b6"), "panel": Color("#661e1e")},
		"over_demo": "The AI reached the target first — meld faster and knock sooner!",
	}

func target() -> int:
	return 100 + 50 * (level - 1)

func draw_emblem(c: Vector2, r: float) -> void:
	var specs: Array = [[-0.55, 0.1, 7, 1], [0.0, -0.16, 8, 1], [0.55, 0.1, 9, 1]]
	for sp in specs:
		var ctr: Vector2 = c + Vector2(float(sp[0]) * r, float(sp[1]) * r)
		_draw_card(Rect2(ctr - Vector2(r * 0.34, r * 0.48), Vector2(r * 0.68, r * 0.96)), {"r": int(sp[2]), "s": int(sp[3])}, false, false)

func _suit_color(s: int) -> Color:
	return Color("#c0392b") if s == 1 or s == 2 else Color("#22262e")

func _card_name(card: Dictionary) -> String:
	return str(RANKS[int(card["r"]) - 1]) + str(SUITS[int(card["s"])])

func _card_value(card: Dictionary) -> int:
	return mini(int(card["r"]), 10)

func game_start() -> void:
	player_pts = 0
	ai_pts = 0
	hand_num = 1
	score = 0
	_deal_hand()
	set_hint("Tap the stock or discard to draw a card")

func _deal_hand() -> void:
	var deck: Array = []
	for s in 4:
		for r in range(1, 14):
			deck.append({"r": r, "s": s})
	deck.shuffle()
	player_hand = deck.slice(0, 10)
	ai_hand = deck.slice(10, 20)
	discard_pile = [deck[20]]
	stock = deck.slice(21)
	selected = -1
	reveal_ai = false
	drew_from_discard = false
	result_text = ""
	_sort_hand(player_hand)
	phase = "draw"
	status_text = "Hand " + str(hand_num) + " — draw from the stock or take the " + _card_name(discard_pile[0]) + "."

func setup_demo() -> void:
	player_pts = 65
	ai_pts = 40
	score = 65
	hand_num = 4
	player_hand = [
		{"r": 7, "s": 1}, {"r": 8, "s": 1}, {"r": 9, "s": 1},
		{"r": 4, "s": 0}, {"r": 4, "s": 2}, {"r": 4, "s": 3},
		{"r": 11, "s": 0}, {"r": 11, "s": 2}, {"r": 2, "s": 3}, {"r": 13, "s": 1}, {"r": 5, "s": 0}]
	ai_hand = [
		{"r": 3, "s": 0}, {"r": 3, "s": 1}, {"r": 10, "s": 2}, {"r": 12, "s": 3},
		{"r": 6, "s": 1}, {"r": 6, "s": 2}, {"r": 1, "s": 0}, {"r": 9, "s": 3},
		{"r": 13, "s": 0}, {"r": 8, "s": 2}]
	discard_pile = [{"r": 11, "s": 3}, {"r": 6, "s": 0}]
	stock.clear()
	var used: Array = []
	for c in player_hand + ai_hand + discard_pile:
		used.append(str(int(c["r"])) + "-" + str(int(c["s"])))
	for s in 4:
		for r in range(1, 14):
			if not used.has(str(r) + "-" + str(s)):
				stock.append({"r": r, "s": s})
	_sort_hand(player_hand)
	selected = player_hand.size() - 1
	phase = "discard"
	status_text = "Two melds made — deadwood is low. Knock or keep hunting gin?"

# ---------- deadwood engine ----------
func _meld_masks(hand: Array) -> Array:
	var masks: Array = []
	var n: int = hand.size()
	# Sets: same rank, 3 or 4 cards.
	for r in range(1, 14):
		var idxs: Array = []
		for i in n:
			if int(hand[i]["r"]) == r:
				idxs.append(i)
		if idxs.size() >= 3:
			var full: int = 0
			for i in idxs:
				full |= 1 << int(i)
			masks.append(full)
			if idxs.size() == 4:
				for i in idxs:
					masks.append(full & ~(1 << int(i)))
	# Runs: same suit, 3+ consecutive ranks (ace low).
	for s in 4:
		var by_rank: Dictionary = {}
		for i in n:
			if int(hand[i]["s"]) == s:
				by_rank[int(hand[i]["r"])] = i
		for start in range(1, 12):
			var mask: int = 0
			var length: int = 0
			for r in range(start, 14):
				if not by_rank.has(r):
					break
				mask |= 1 << int(by_rank[r])
				length += 1
				if length >= 3:
					masks.append(mask)
	return masks

func _deadwood(hand: Array) -> Array:
	# Returns [deadwood points, melded-card mask] for the best arrangement.
	var n: int = hand.size()
	var melds: Array = _meld_masks(hand)
	var memo: Dictionary = {}
	var result: Array = _dw_recurse(hand, melds, (1 << n) - 1, memo)
	return result

func _dw_recurse(hand: Array, melds: Array, mask: int, memo: Dictionary) -> Array:
	if mask == 0:
		return [0, 0]
	if memo.has(mask):
		return memo[mask]
	# Lowest set bit decides: leave it as deadwood, or cover it with a meld.
	var low: int = 0
	while (mask & (1 << low)) == 0:
		low += 1
	var rest: Array = _dw_recurse(hand, melds, mask & ~(1 << low), memo)
	var best_pts: int = int(rest[0]) + _card_value(hand[low])
	var best_melded: int = int(rest[1])
	for m in melds:
		var meld: int = int(m)
		if meld & (1 << low) != 0 and meld & mask == meld:
			var sub: Array = _dw_recurse(hand, melds, mask & ~meld, memo)
			if int(sub[0]) < best_pts:
				best_pts = int(sub[0])
				best_melded = int(sub[1]) | meld
	var out: Array = [best_pts, best_melded]
	memo[mask] = out
	return out

func _deadwood_after_discard(hand: Array, idx: int) -> int:
	var copy: Array = hand.duplicate()
	copy.remove_at(idx)
	return int(_deadwood(copy)[0])

func _best_discard(hand: Array) -> Array:
	# [index, resulting deadwood] — prefer shedding high deadwood cards.
	var best_idx: int = 0
	var best_dw: int = 999
	var best_shed: int = -1
	for i in hand.size():
		var dw: int = _deadwood_after_discard(hand, i)
		var shed: int = _card_value(hand[i])
		if dw < best_dw or (dw == best_dw and shed > best_shed):
			best_dw = dw
			best_idx = i
			best_shed = shed
	return [best_idx, best_dw]

func _sort_hand(hand: Array) -> void:
	if sort_by_suit:
		hand.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if int(a["s"]) != int(b["s"]):
				return int(a["s"]) < int(b["s"])
			return int(a["r"]) < int(b["r"]))
	else:
		hand.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if int(a["r"]) != int(b["r"]):
				return int(a["r"]) < int(b["r"])
			return int(a["s"]) < int(b["s"]))

# ---------- turn flow ----------
func _player_draw(from_discard: bool) -> void:
	if phase != "draw":
		return
	if from_discard:
		player_hand.append(discard_pile.pop_back())
		drew_from_discard = true
	else:
		if stock.is_empty():
			return
		player_hand.append(stock.pop_back())
		drew_from_discard = false
	play_sfx("pop")
	_sort_hand(player_hand)
	selected = -1
	phase = "discard"
	var dw: int = int(_deadwood(player_hand)[0])
	status_text = "Deadwood " + str(dw) + " — select a card to discard" + (" or KNOCK!" if _can_knock() else ".")

func _can_knock() -> bool:
	if player_hand.size() != 11:
		return false
	return int(_best_discard(player_hand)[1]) <= 10

func _player_discard(knock: bool) -> void:
	if phase != "discard" or selected < 0:
		return
	var dw_after: int = _deadwood_after_discard(player_hand, selected)
	if knock and dw_after > 10:
		status_text = "Too much deadwood to knock (" + str(dw_after) + ") — discard normally."
		play_sfx("hit", 0.8)
		return
	var card: Dictionary = player_hand[selected]
	player_hand.remove_at(selected)
	discard_pile.append(card)
	selected = -1
	play_sfx("bounce")
	if knock:
		_resolve_knock(true, dw_after)
		return
	if stock.size() <= 2:
		_void_hand()
		return
	phase = "ai_draw"
	timer = 0.8
	status_text = "You discard the " + _card_name(card) + ". AI to play..."

func _void_hand() -> void:
	result_text = "The stock ran low with no knock — the hand is void and redealt."
	reveal_ai = true
	phase = "hand_over"
	play_sfx("match")

func _resolve_knock(player_knocked: bool, knocker_dw: int) -> void:
	reveal_ai = true
	var defender_hand: Array = ai_hand if player_knocked else player_hand
	var defender_dw: int = int(_deadwood(defender_hand)[0])
	var gin: bool = knocker_dw == 0
	var who: String = "You" if player_knocked else "The AI"
	var other: String = "the AI" if player_knocked else "you"
	if gin:
		var pts: int = defender_dw + 25
		result_text = who + " went GIN! " + other.capitalize() + " held " + str(defender_dw) + " deadwood — " + who.to_lower() + " score " + str(pts) + " (incl. 25 gin bonus)."
		if player_knocked:
			player_pts += pts
		else:
			ai_pts += pts
	elif defender_dw > knocker_dw:
		var pts2: int = defender_dw - knocker_dw
		result_text = who + " knocked with " + str(knocker_dw) + " deadwood vs " + str(defender_dw) + " — " + who.to_lower() + " score " + str(pts2) + "."
		if player_knocked:
			player_pts += pts2
		else:
			ai_pts += pts2
	else:
		var pts3: int = knocker_dw - defender_dw + 25
		result_text = "UNDERCUT! " + who + " knocked with " + str(knocker_dw) + " but " + other + " held only " + str(defender_dw) + " — " + other + " score " + str(pts3) + " (incl. 25 bonus)."
		if player_knocked:
			ai_pts += pts3
		else:
			player_pts += pts3
	score = player_pts
	if player_pts >= target() and player_pts > ai_pts:
		phase = "match_over"
		finish_game(true, result_text + " Match: you " + str(player_pts) + "–" + str(ai_pts) + " AI.", "Match Won!")
	elif ai_pts >= target() and ai_pts > player_pts:
		phase = "match_over"
		finish_game(false, result_text + " Match: you " + str(player_pts) + "–" + str(ai_pts) + " AI.")
	else:
		phase = "hand_over"
		play_sfx("coin" if player_knocked else "match")

func game_update(delta: float) -> void:
	if timer > 0.0 and phase in ["ai_draw", "ai_discard"]:
		timer -= delta
		if timer <= 0.0:
			if phase == "ai_draw":
				_ai_draw()
			else:
				_ai_discard()

func _ai_draw() -> void:
	if phase != "ai_draw":
		return
	var top: Dictionary = discard_pile[discard_pile.size() - 1]
	var with_top: Array = ai_hand.duplicate()
	with_top.append(top)
	var dw_with: int = int(_best_discard(with_top)[1])
	var dw_now: int = int(_deadwood(ai_hand)[0])
	var threshold: int = 4 if level >= 3 else 7
	if dw_with <= dw_now - threshold or dw_with == 0:
		ai_hand.append(discard_pile.pop_back())
		status_text = "AI takes the " + _card_name(top) + " from the discard."
	else:
		if stock.is_empty():
			_void_hand()
			return
		ai_hand.append(stock.pop_back())
		status_text = "AI draws from the stock."
	play_sfx("pop", 0.85)
	phase = "ai_discard"
	timer = 0.8

func _ai_discard() -> void:
	if phase != "ai_discard":
		return
	var best: Array = _best_discard(ai_hand)
	var idx: int = int(best[0])
	var dw_after: int = int(best[1])
	# Defensive play at higher levels: avoid feeding the player's discards.
	if level >= 2 and dw_after > 10:
		var player_wants: Array = []
		for c in discard_pile.slice(maxi(0, discard_pile.size() - 4)):
			player_wants.append(int(c["r"]))
		var safe_idx: int = -1
		var safe_dw: int = 999
		for i in ai_hand.size():
			if player_wants.has(int(ai_hand[i]["r"])):
				continue
			var dw: int = _deadwood_after_discard(ai_hand, i)
			if dw < safe_dw:
				safe_dw = dw
				safe_idx = i
		if safe_idx >= 0 and safe_dw <= dw_after + 3:
			idx = safe_idx
			dw_after = safe_dw
	var card: Dictionary = ai_hand[idx]
	ai_hand.remove_at(idx)
	discard_pile.append(card)
	play_sfx("bounce", 0.9)
	var knock_limit: int = 10 if level >= 2 else 7
	if dw_after == 0 or (dw_after <= knock_limit and rng.randf() < 0.55 + 0.15 * float(level)):
		status_text = "AI discards the " + _card_name(card) + " and KNOCKS!"
		_resolve_knock(false, dw_after)
		return
	if stock.size() <= 2:
		_void_hand()
		return
	phase = "draw"
	status_text = "AI discards the " + _card_name(card) + ". Your draw — deadwood " + str(int(_deadwood(player_hand)[0])) + "."

func game_button(id: String) -> bool:
	match id:
		"discard_btn":
			_player_discard(false)
			return true
		"knock_btn":
			_player_discard(true)
			return true
		"sort_btn":
			sort_by_suit = not sort_by_suit
			var keep: Dictionary = {}
			if selected >= 0:
				keep = player_hand[selected]
			_sort_hand(player_hand)
			selected = player_hand.find(keep) if not keep.is_empty() else -1
			play_sfx("click")
			return true
		"next_hand":
			if phase == "hand_over":
				hand_num += 1
				_deal_hand()
			return true
	return false

# ---------- layout ----------
func _card_size() -> Vector2:
	return Vector2(94.0, 132.0) * S

func _hand_rects() -> Array:
	var rects: Array = []
	var n: int = player_hand.size()
	var cs: Vector2 = _card_size()
	var step: float = cs.x + 8.0 * S
	if n > 1:
		step = minf(step, (W - 300.0 * S - cs.x) / float(n - 1))
	var total_w: float = cs.x + step * float(maxi(0, n - 1))
	var x0: float = (W - 260.0 * S - total_w) / 2.0 + 14.0 * S
	var y: float = H - cs.y - 30.0 * S
	for i in n:
		var lift: float = 26.0 * S if i == selected else 0.0
		rects.append(Rect2(x0 + step * float(i), y - lift, cs.x, cs.y))
	return rects

func _stock_rect() -> Rect2:
	var cs: Vector2 = _card_size()
	return Rect2(W / 2.0 - cs.x - 26.0 * S, 252.0 * S, cs.x, cs.y)

func _discard_rect() -> Rect2:
	var cs: Vector2 = _card_size()
	return Rect2(W / 2.0 + 26.0 * S, 252.0 * S, cs.x, cs.y)

func game_press(pos: Vector2) -> void:
	if phase == "draw":
		if _stock_rect().has_point(pos):
			_player_draw(false)
		elif _discard_rect().has_point(pos):
			_player_draw(true)
		return
	if phase == "discard":
		var rects: Array = _hand_rects()
		for i in range(rects.size() - 1, -1, -1):
			if Rect2(rects[i]).has_point(pos):
				if selected == i:
					_player_discard(false)
				else:
					selected = i
					play_sfx("click")
					var dw: int = _deadwood_after_discard(player_hand, i)
					status_text = "Discard the " + _card_name(player_hand[i]) + " → deadwood " + str(dw) + (" — KNOCK is live!" if dw <= 10 else ".")
				return

func _draw_card(rect: Rect2, card: Dictionary, melded: bool, dim: bool) -> void:
	if melded:
		rr(rect.grow(4.0 * S), Color(col("accent"), 0.8), 13.0 * S)
	rr(rect, Color("#fdfcf7"), 11.0 * S, Color(0, 0, 0, 0.35), 2)
	var c: Color = _suit_color(int(card["s"]))
	var rank: String = str(RANKS[int(card["r"]) - 1])
	var suit: String = str(SUITS[int(card["s"])])
	text_left(rank, rect.position + Vector2(8.0 * S, 17.0 * S), 30.0 * S, c)
	text_left(suit, rect.position + Vector2(8.0 * S, 46.0 * S), 26.0 * S, c)
	text_center(suit, rect.get_center() + Vector2(0, 16.0 * S), 52.0 * S, c, rect.size.x)
	if dim:
		rr(rect, Color(0, 0, 0, 0.18), 11.0 * S)

func _draw_back(rect: Rect2) -> void:
	rr(rect, Color("#274b73"), 11.0 * S, Color(0, 0, 0, 0.35), 2)
	rr(rect.grow(-8.0 * S), Color(1, 1, 1, 0.13), 8.0 * S, Color(1, 1, 1, 0.4), 2)
	draw_circle(rect.get_center(), 9.0 * S, col("accent"))

func game_draw() -> void:
	hud("YOU " + str(player_pts) + "  •  AI " + str(ai_pts), "FIRST TO " + str(target()))
	# AI hand across the top
	text_left("AI  •  " + str(ai_hand.size()) + " cards", Vector2(margin(), top_y() + 84.0 * S), 26.0 * S, Color(1, 1, 1, 0.85))
	var ai_cs := Vector2(64.0, 90.0) * S
	var ai_step: float = minf(72.0 * S, 700.0 * S / float(maxi(1, ai_hand.size())))
	var ai_melded: int = int(_deadwood(ai_hand)[1]) if reveal_ai else 0
	for i in ai_hand.size():
		var rect := Rect2(margin() + float(i) * ai_step, top_y() + 100.0 * S, ai_cs.x, ai_cs.y)
		if reveal_ai:
			_draw_card(rect, ai_hand[i], ai_melded & (1 << i) != 0, false)
		else:
			_draw_back(rect)
	if reveal_ai:
		text_left("AI deadwood " + str(int(_deadwood(ai_hand)[0])), Vector2(margin() + float(ai_hand.size()) * ai_step + 18.0 * S, top_y() + 140.0 * S), 26.0 * S, col("accent"))
	# Stock and discard
	var srect: Rect2 = _stock_rect()
	if stock.is_empty():
		rr(srect, Color(0, 0, 0, 0.25), 11.0 * S, Color(1, 1, 1, 0.3), 1)
	else:
		_draw_back(srect)
		if phase == "draw":
			rr(srect.grow(5.0 * S), Color(col("accent"), 0.45 + 0.2 * sin(time * 5.0)), 14.0 * S)
	text_center("STOCK " + str(stock.size()), srect.get_center() + Vector2(0, srect.size.y / 2.0 + 24.0 * S), 24.0 * S, Color(1, 1, 1, 0.85), 200.0 * S)
	var drect: Rect2 = _discard_rect()
	if not discard_pile.is_empty():
		if phase == "draw":
			rr(drect.grow(5.0 * S), Color(col("accent2"), 0.45 + 0.2 * sin(time * 5.0)), 14.0 * S)
		_draw_card(drect, discard_pile[discard_pile.size() - 1], false, false)
	text_center("DISCARD", drect.get_center() + Vector2(0, drect.size.y / 2.0 + 24.0 * S), 24.0 * S, Color(1, 1, 1, 0.85), 200.0 * S)
	# Status + deadwood readout
	text_center(status_text, Vector2(W / 2.0, 462.0 * S), 28.0 * S, Color.WHITE, W - 2.0 * margin())
	var dw_info: Array = _deadwood(player_hand)
	var melded_mask: int = int(dw_info[1])
	# Player hand
	var rects: Array = _hand_rects()
	for i in player_hand.size():
		_draw_card(Rect2(rects[i]), player_hand[i], melded_mask & (1 << i) != 0, false)
	text_left("YOUR HAND  •  deadwood " + str(int(dw_info[0])) + ("" if player_hand.size() == 10 else " (before discard)"), Vector2(margin(), H - 196.0 * S), 25.0 * S, Color(1, 1, 1, 0.85))
	# Action buttons right
	var bx: float = W - margin() - 222.0 * S
	if phase == "discard":
		var can_knock_sel: bool = selected >= 0 and _deadwood_after_discard(player_hand, selected) <= 10
		if can_knock_sel:
			add_button("knock_btn", Rect2(bx, H - 252.0 * S, 222.0 * S, 78.0 * S), "KNOCK!", col("accent2"), Color("#0b2e2a"), 36.0)
		add_button("discard_btn", Rect2(bx, H - 162.0 * S, 222.0 * S, 78.0 * S), "DISCARD", col("accent") if selected >= 0 else Color(1, 1, 1, 0.25), Color("#263238"), 32.0)
	add_button("sort_btn", Rect2(bx, H - 74.0 * S, 222.0 * S, 58.0 * S), "SORT: " + ("SUIT" if sort_by_suit else "RANK"), Color(1, 1, 1, 0.2), Color.WHITE, 26.0)
	if phase == "hand_over":
		var r := Rect2(W / 2.0 - 380.0 * S, H / 2.0 - 158.0 * S, 760.0 * S, 316.0 * S)
		panel(r)
		text_center("HAND " + str(hand_num) + " DONE", r.get_center() + Vector2(0, -112.0 * S), 40.0 * S, Color.WHITE, r.size.x)
		draw_wrapped(result_text, r.get_center().x, r.get_center().y - 58.0 * S, 28.0 * S, Color(1, 1, 1, 0.92), r.size.x - 70.0 * S, 1.25)
		text_center("You " + str(player_pts) + "  •  AI " + str(ai_pts) + "  •  first to " + str(target()), r.get_center() + Vector2(0, 42.0 * S), 30.0 * S, col("accent"), r.size.x)
		add_button("next_hand", Rect2(r.get_center().x - 170.0 * S, r.get_center().y + 72.0 * S, 340.0 * S, 72.0 * S), "NEXT HAND ▶", col("accent"), Color("#263238"), 32.0)
