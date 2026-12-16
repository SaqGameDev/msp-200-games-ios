extends "res://scripts/framework.gd"
# Dominoes Block Game — double-six block dominoes vs AI, all-fives scoring.
# Tile = [a, b]. Chain entries = {"a": left-facing value, "b": right-facing value}.
# A double at an open end counts both halves toward the all-fives total.

var player_hand: Array = []
var ai_hand: Array = []
var boneyard: Array = []
var chain: Array = []
var player_pts: int = 0
var ai_pts: int = 0
var round_num: int = 1
var phase: String = "play" # play | choose_end | ai | round_over | match_over
var selected: int = -1
var timer: float = -1.0
var status_text: String = ""
var result_text: String = ""
var passes_in_row: int = 0
var last_scored: int = 0

func config() -> Dictionary:
	return {
		"title": "Dominoes Block Game",
		"tagline": "Match the ends, make fives, block your rival!",
		"howto": "You and the AI each hold 7 dominoes from a double-six set. Tap one of your tiles, then tap the LEFT or RIGHT end of the chain if it fits both. A tile can only be placed where its number matches the open end. If nothing fits, tap DRAW to take from the boneyard until you can play, or PASS when it is empty.\n\nAll-fives scoring: after every placement, add the two open ends (a double at an end counts BOTH halves). If the total is a multiple of 5, you score that many points on the spot!\n\nEmpty your hand to win the round and score the pips left in the AI hand, rounded to the nearest 5. If the game blocks, the lower pip count wins the difference, rounded to the nearest 5. First to the target wins the match — higher levels raise the target and sharpen the AI.",
		"seed": 15171, "sfx_base": 392.0,
		"music_notes": [392.0, 493.9, 587.3, 659.3, 587.3, 493.9],
		"palette": {"bg_top": Color("#123524"), "bg_bottom": Color("#1d5c3a"), "accent": Color("#f4b942"), "accent2": Color("#e4572e"), "panel": Color("#17452e")},
		"over_demo": "The AI reached the target first — shuffle up and block them next time!",
	}

func target() -> int:
	return 100 + 50 * (level - 1)

func draw_emblem(c: Vector2, r: float) -> void:
	var specs: Array = [[-0.42, -0.1, 6, 5, -0.18], [0.38, 0.16, 5, 3, 0.22]]
	for sp in specs:
		var ctr: Vector2 = c + Vector2(float(sp[0]) * r, float(sp[1]) * r)
		var w: float = r * 1.05
		var h: float = r * 0.54
		rr(Rect2(ctr - Vector2(w, h) / 2.0, Vector2(w, h)), Color("#f7f3e8"), r * 0.1, Color(0, 0, 0, 0.3), 2)
		draw_line(ctr + Vector2(0, -h * 0.38), ctr + Vector2(0, h * 0.38), Color(0, 0, 0, 0.35), 3.0)
		_draw_pips(ctr + Vector2(-w * 0.25, 0), int(sp[2]), h * 0.8, Color("#1d3557"))
		_draw_pips(ctr + Vector2(w * 0.25, 0), int(sp[3]), h * 0.8, Color("#c0392b"))

func _pip_offsets(n: int) -> Array:
	match n:
		0: return []
		1: return [Vector2(0, 0)]
		2: return [Vector2(-0.28, -0.28), Vector2(0.28, 0.28)]
		3: return [Vector2(-0.3, -0.3), Vector2(0, 0), Vector2(0.3, 0.3)]
		4: return [Vector2(-0.28, -0.28), Vector2(0.28, -0.28), Vector2(-0.28, 0.28), Vector2(0.28, 0.28)]
		5: return [Vector2(-0.3, -0.3), Vector2(0.3, -0.3), Vector2(0, 0), Vector2(-0.3, 0.3), Vector2(0.3, 0.3)]
		6: return [Vector2(-0.28, -0.32), Vector2(0.28, -0.32), Vector2(-0.28, 0), Vector2(0.28, 0), Vector2(-0.28, 0.32), Vector2(0.28, 0.32)]
	return []

func _draw_pips(ctr: Vector2, n: int, box: float, color: Color) -> void:
	for off in _pip_offsets(n):
		var o: Vector2 = off
		draw_circle(ctr + o * box, box * 0.11, color)

func game_start() -> void:
	player_pts = 0
	ai_pts = 0
	round_num = 1
	score = 0
	_deal_round(true)
	set_hint("Tap a glowing tile to play it on a matching end")

func _deal_round(first: bool) -> void:
	var set_tiles: Array = []
	for a in 7:
		for b in range(a, 7):
			set_tiles.append([a, b])
	set_tiles.shuffle()
	player_hand = set_tiles.slice(0, 7)
	ai_hand = set_tiles.slice(7, 14)
	boneyard = set_tiles.slice(14)
	chain.clear()
	selected = -1
	passes_in_row = 0
	last_scored = 0
	result_text = ""
	# Opening tile: highest double in either hand leads, else highest pip tile.
	var opener: Array = _best_opener(player_hand)
	var ai_opener: Array = _best_opener(ai_hand)
	var player_leads: bool = int(opener[0]) >= int(ai_opener[0])
	if first:
		status_text = "Round 1 — first to " + str(target()) + " points"
	else:
		status_text = "Round " + str(round_num) + " — you " + str(player_pts) + " : " + str(ai_pts) + " AI"
	if player_leads:
		phase = "play"
		status_text += ". You hold the opening tile — play any tile to start."
	else:
		phase = "ai"
		timer = 0.9
		status_text += ". The AI opens the round."

func _best_opener(hand: Array) -> Array:
	var best_rank: int = -1
	var best_tile: Array = []
	for t in hand:
		var tile: Array = t
		var rank: int = int(tile[0]) + int(tile[1])
		if int(tile[0]) == int(tile[1]):
			rank += 100
		if rank > best_rank:
			best_rank = rank
			best_tile = tile
	return [best_rank, best_tile]

func setup_demo() -> void:
	player_pts = 45
	ai_pts = 35
	score = 45
	round_num = 3
	chain = [{"a": 6, "b": 5}, {"a": 5, "b": 5}, {"a": 5, "b": 2}, {"a": 2, "b": 6}, {"a": 6, "b": 6}, {"a": 6, "b": 3}, {"a": 3, "b": 1}, {"a": 1, "b": 4}]
	var used: Array = [[5, 6], [5, 5], [2, 5], [2, 6], [6, 6], [3, 6], [1, 3], [1, 4]]
	player_hand = [[4, 4], [0, 6], [2, 2], [3, 5], [0, 1]]
	ai_hand = [[0, 0], [1, 6], [2, 4], [3, 3]]
	boneyard.clear()
	for a in 7:
		for b in range(a, 7):
			var t: Array = [a, b]
			if not used.has(t) and not player_hand.has(t) and not ai_hand.has(t):
				boneyard.append(t)
	selected = 0
	phase = "play"
	status_text = "Open ends 6 and 4 — land a total that is a multiple of 5!"

func left_end() -> int:
	if chain.is_empty():
		return -1
	return int(chain[0]["a"])

func right_end() -> int:
	if chain.is_empty():
		return -1
	return int(chain[chain.size() - 1]["b"])

func open_total() -> int:
	if chain.is_empty():
		return 0
	if chain.size() == 1:
		var only: Dictionary = chain[0]
		return int(only["a"]) + int(only["b"])
	var l: Dictionary = chain[0]
	var r: Dictionary = chain[chain.size() - 1]
	var lt: int = int(l["a"]) + int(l["b"]) if int(l["a"]) == int(l["b"]) else int(l["a"])
	var rt: int = int(r["a"]) + int(r["b"]) if int(r["a"]) == int(r["b"]) else int(r["b"])
	return lt + rt

func _fits(tile: Array, end_val: int) -> bool:
	return int(tile[0]) == end_val or int(tile[1]) == end_val

func _playable(hand: Array) -> Array:
	var out: Array = []
	for i in hand.size():
		var tile: Array = hand[i]
		if chain.is_empty() or _fits(tile, left_end()) or _fits(tile, right_end()):
			out.append(i)
	return out

func _hand_pips(hand: Array) -> int:
	var total: int = 0
	for t in hand:
		var tile: Array = t
		total += int(tile[0]) + int(tile[1])
	return total

func _place(hand: Array, idx: int, on_left: bool, is_player: bool) -> void:
	var tile: Array = hand[idx]
	hand.remove_at(idx)
	var a: int = int(tile[0])
	var b: int = int(tile[1])
	if chain.is_empty():
		chain.append({"a": a, "b": b})
	elif on_left:
		var end_val: int = left_end()
		if b == end_val:
			chain.push_front({"a": a, "b": b})
		else:
			chain.push_front({"a": b, "b": a})
	else:
		var end_val2: int = right_end()
		if a == end_val2:
			chain.append({"a": a, "b": b})
		else:
			chain.append({"a": b, "b": a})
	passes_in_row = 0
	play_sfx("bounce", 0.9 + 0.05 * float(a + b))
	var total: int = open_total()
	last_scored = 0
	if total > 0 and total % 5 == 0:
		last_scored = total
		if is_player:
			player_pts += total
			score = player_pts
		else:
			ai_pts += total
		play_sfx("coin")
		floater(Vector2(W * 0.5, H * 0.42), ("+" + str(total) + "  ALL FIVES!") if is_player else ("AI +" + str(total)), col("accent") if is_player else col("accent2"))
		burst(Vector2(W * 0.5, H * 0.45), col("accent"), 16, 280.0)
	_after_move(is_player)

func _after_move(is_player: bool) -> void:
	if player_hand.is_empty() or ai_hand.is_empty():
		var player_out: bool = player_hand.is_empty()
		var pts: int = int(round(float(_hand_pips(ai_hand if player_out else player_hand)) / 5.0)) * 5
		if player_out:
			player_pts += pts
			score = player_pts
			result_text = "Domino! You emptied your hand and score " + str(pts) + " for the AI's leftover pips."
		else:
			ai_pts += pts
			result_text = "The AI dominoed and scores " + str(pts) + " for your leftover pips."
		_end_round()
		return
	if _check_match_end():
		return
	if is_player:
		phase = "ai"
		timer = 0.85
		status_text = "AI is thinking..."
	else:
		phase = "play"
		selected = -1
		if _playable(player_hand).is_empty():
			status_text = "No tile fits " + str(left_end()) + " or " + str(right_end()) + " — " + ("draw from the boneyard!" if not boneyard.is_empty() else "you must pass.")
		else:
			status_text = "Your turn — open ends are " + str(left_end()) + " and " + str(right_end()) + "."

func _end_round() -> void:
	if _check_match_end():
		return
	phase = "round_over"
	play_sfx("match")

func _check_match_end() -> bool:
	if player_pts >= target() and player_pts > ai_pts:
		phase = "match_over"
		finish_game(true, "You reached " + str(player_pts) + " points and take the match " + str(player_pts) + "–" + str(ai_pts) + "!", "Match Won!")
		return true
	if ai_pts >= target() and ai_pts > player_pts:
		phase = "match_over"
		finish_game(false, "The AI reached " + str(ai_pts) + " points. Final score " + str(player_pts) + "–" + str(ai_pts) + ".")
		return true
	return false

func _pass_turn(is_player: bool) -> void:
	passes_in_row += 1
	play_sfx("click", 0.7)
	if passes_in_row >= 2:
		var pp: int = _hand_pips(player_hand)
		var ap: int = _hand_pips(ai_hand)
		if pp < ap:
			var pts: int = int(round(float(ap - pp) / 5.0)) * 5
			player_pts += pts
			score = player_pts
			result_text = "Blocked! Your " + str(pp) + " pips beat the AI's " + str(ap) + " — you score " + str(pts) + "."
		elif ap < pp:
			var pts2: int = int(round(float(pp - ap) / 5.0)) * 5
			ai_pts += pts2
			result_text = "Blocked! The AI's " + str(ap) + " pips beat your " + str(pp) + " — AI scores " + str(pts2) + "."
		else:
			result_text = "Blocked with equal pips (" + str(pp) + " each) — nobody scores."
		_end_round()
		return
	if is_player:
		phase = "ai"
		timer = 0.85
		status_text = "You pass. AI to play..."
	else:
		phase = "play"
		selected = -1
		status_text = "AI passes! Open ends " + str(left_end()) + " and " + str(right_end()) + " — your move."

func game_update(delta: float) -> void:
	if phase == "ai" and timer > 0.0:
		timer -= delta
		if timer <= 0.0:
			_ai_turn()

func _ai_turn() -> void:
	if phase != "ai":
		return
	var options: Array = _playable(ai_hand)
	while options.is_empty() and not boneyard.is_empty():
		ai_hand.append(boneyard.pop_back())
		play_sfx("pop", 0.8)
		options = _playable(ai_hand)
	if options.is_empty():
		status_text = "AI has no move and passes."
		_pass_turn(false)
		return
	# Score every legal placement: all-fives points first, then shed pips,
	# then leave ends the AI can still match. Lower levels play sloppily.
	var best_idx: int = int(options[0])
	var best_left: bool = true
	var best_value: float = -9999.0
	var sloppiness: float = maxf(0.0, 26.0 - 7.0 * float(level))
	for oi in options:
		var idx: int = int(oi)
		var tile: Array = ai_hand[idx]
		for side in 2:
			var on_left: bool = side == 0
			if not chain.is_empty():
				var end_val: int = left_end() if on_left else right_end()
				if not _fits(tile, end_val):
					continue
			var saved_chain: Array = chain.duplicate(true)
			var saved_hand: Array = ai_hand.duplicate()
			var a: int = int(tile[0])
			var b: int = int(tile[1])
			if chain.is_empty():
				chain.append({"a": a, "b": b})
			elif on_left:
				chain.push_front({"a": a, "b": b} if b == left_end() else {"a": b, "b": a})
			else:
				chain.append({"a": a, "b": b} if a == right_end() else {"a": b, "b": a})
			var total: int = open_total()
			var value: float = float(a + b) * 1.6
			if total > 0 and total % 5 == 0:
				value += float(total) * 6.0
			# Prefer keeping matching numbers for the new ends.
			var keep: int = 0
			for t2 in ai_hand:
				var other: Array = t2
				if other != tile and (_fits(other, left_end()) or _fits(other, right_end())):
					keep += 1
			value += float(keep) * 2.0
			if ai_hand.size() == 1:
				value += 500.0
			value += rng.randf_range(0.0, sloppiness)
			chain = saved_chain
			ai_hand = saved_hand
			if value > best_value:
				best_value = value
				best_idx = idx
				best_left = on_left
	var played: Array = ai_hand[best_idx]
	status_text = "AI plays " + str(int(played[0])) + "-" + str(int(played[1])) + "."
	_place(ai_hand, best_idx, best_left, false)

func game_button(id: String) -> bool:
	match id:
		"draw":
			if phase == "play" and _playable(player_hand).is_empty() and not boneyard.is_empty():
				player_hand.append(boneyard.pop_back())
				play_sfx("pop")
				if _playable(player_hand).is_empty():
					status_text = "Still nothing fits — draw again (" + str(boneyard.size()) + " left)."
				else:
					status_text = "That one plays! Tap your glowing tile."
			return true
		"pass":
			if phase == "play" and _playable(player_hand).is_empty() and boneyard.is_empty():
				status_text = "You pass."
				_pass_turn(true)
			return true
		"left_end":
			if phase == "choose_end" and selected >= 0:
				var idx: int = selected
				selected = -1
				_place(player_hand, idx, true, true)
			return true
		"right_end":
			if phase == "choose_end" and selected >= 0:
				var idx2: int = selected
				selected = -1
				_place(player_hand, idx2, false, true)
			return true
		"cancel_sel":
			if phase == "choose_end":
				phase = "play"
				selected = -1
			return true
		"next_round":
			if phase == "round_over":
				round_num += 1
				_deal_round(false)
			return true
	return false

func _hand_rects() -> Array:
	var rects: Array = []
	var n: int = player_hand.size()
	var tw: float = 62.0 * S
	var th: float = 118.0 * S
	var step: float = tw + 10.0 * S
	if n > 1:
		step = minf(step, (W - 340.0 * S - tw) / float(n - 1))
	var total_w: float = tw + step * float(maxi(0, n - 1))
	var x0: float = (W - 250.0 * S - total_w) / 2.0 + 10.0 * S
	var y: float = H - th - 26.0 * S
	for i in n:
		var lift: float = 22.0 * S if i == selected else 0.0
		rects.append(Rect2(x0 + step * float(i), y - lift, tw, th))
	return rects

func game_press(pos: Vector2) -> void:
	if phase != "play":
		return
	var rects: Array = _hand_rects()
	for i in range(rects.size() - 1, -1, -1):
		if Rect2(rects[i]).has_point(pos):
			var tile: Array = player_hand[i]
			var fit_l: bool = chain.is_empty() or _fits(tile, left_end())
			var fit_r: bool = chain.is_empty() or _fits(tile, right_end())
			if not fit_l and not fit_r:
				play_sfx("hit", 0.8)
				status_text = "That tile matches neither " + str(left_end()) + " nor " + str(right_end()) + "."
				add_shake(2.0)
				return
			selected = i
			play_sfx("click")
			if fit_l and fit_r and not chain.is_empty() and left_end() != right_end():
				phase = "choose_end"
				status_text = "Play " + str(int(tile[0])) + "-" + str(int(tile[1])) + " on the left (" + str(left_end()) + ") or right (" + str(right_end()) + ") end?"
			elif chain.is_empty():
				selected = -1
				_place(player_hand, i, false, true)
			else:
				selected = -1
				_place(player_hand, i, fit_l and not fit_r, true)
			return

func _draw_tile(rect: Rect2, a: int, b: int, vertical: bool, glow: bool, face_up: bool) -> void:
	if glow:
		rr(rect.grow(5.0 * S), Color(col("accent"), 0.55), 14.0 * S)
	rr(rect, Color("#f7f3e8") if face_up else Color("#274b73"), 12.0 * S, Color(0, 0, 0, 0.35), 2)
	if not face_up:
		rr(rect.grow(-8.0 * S), Color(1, 1, 1, 0.14), 9.0 * S, Color(1, 1, 1, 0.35), 2)
		draw_circle(rect.get_center(), 7.0 * S, col("accent"))
		return
	var ctr: Vector2 = rect.get_center()
	if vertical:
		draw_line(Vector2(rect.position.x + 8.0 * S, ctr.y), Vector2(rect.position.x + rect.size.x - 8.0 * S, ctr.y), Color(0, 0, 0, 0.3), 2.5)
		_draw_pips(Vector2(ctr.x, rect.position.y + rect.size.y * 0.25), a, rect.size.x * 0.82, Color("#1d3557"))
		_draw_pips(Vector2(ctr.x, rect.position.y + rect.size.y * 0.75), b, rect.size.x * 0.82, Color("#1d3557"))
	else:
		draw_line(Vector2(ctr.x, rect.position.y + 6.0 * S), Vector2(ctr.x, rect.position.y + rect.size.y - 6.0 * S), Color(0, 0, 0, 0.3), 2.5)
		_draw_pips(Vector2(rect.position.x + rect.size.x * 0.25, ctr.y), a, rect.size.y * 0.82, Color("#1d3557"))
		_draw_pips(Vector2(rect.position.x + rect.size.x * 0.75, ctr.y), b, rect.size.y * 0.82, Color("#1d3557"))

func game_draw() -> void:
	hud("YOU " + str(player_pts) + "  •  AI " + str(ai_pts), "FIRST TO " + str(target()))
	# AI hand (backs) top-left area
	text_left("AI  •  " + str(ai_hand.size()) + " tiles", Vector2(margin(), top_y() + 84.0 * S), 26.0 * S, Color(1, 1, 1, 0.85))
	var ai_step: float = minf(56.0 * S, 620.0 * S / float(maxi(1, ai_hand.size())))
	for i in ai_hand.size():
		_draw_tile(Rect2(margin() + float(i) * ai_step, top_y() + 100.0 * S, 46.0 * S, 74.0 * S), 0, 0, true, false, false)
	# Boneyard stack top-right area
	var bone_rect := Rect2(W - margin() - 190.0 * S, top_y() + 78.0 * S, 150.0 * S, 96.0 * S)
	rr(bone_rect, Color(0, 0, 0, 0.28), 16.0 * S, Color(1, 1, 1, 0.25), 1)
	text_center("BONEYARD", bone_rect.get_center() + Vector2(0, -24.0 * S), 22.0 * S, Color(1, 1, 1, 0.8), 150.0 * S)
	text_center(str(boneyard.size()), bone_rect.get_center() + Vector2(0, 14.0 * S), 40.0 * S, Color.WHITE, 150.0 * S)
	# Chain table
	var table := Rect2(margin(), 268.0 * S, W - 2.0 * margin(), 196.0 * S)
	rr(table, Color(0, 0, 0, 0.22), 22.0 * S, Color(1, 1, 1, 0.18), 1)
	if chain.is_empty():
		text_center("The chain starts here — play the opening tile!", table.get_center(), 30.0 * S, Color(1, 1, 1, 0.8), table.size.x - 40.0 * S)
	else:
		var per_row: int = 14
		var tw: float = 80.0 * S
		var th: float = 42.0 * S
		var gap: float = 5.0 * S
		var rows: int = int(ceil(float(chain.size()) / float(per_row)))
		for i in chain.size():
			var row: int = i / per_row
			var col_i: int = i % per_row
			var in_row: int = mini(per_row, chain.size() - row * per_row)
			var row_w: float = float(in_row) * tw + float(in_row - 1) * gap
			var x: float = table.get_center().x - row_w / 2.0 + float(col_i) * (tw + gap)
			var y: float = table.get_center().y - float(rows) * (th + 16.0 * S) / 2.0 + float(row) * (th + 16.0 * S) + 8.0 * S
			var entry: Dictionary = chain[i]
			var is_double: bool = int(entry["a"]) == int(entry["b"])
			var rect := Rect2(x, y, tw, th)
			if is_double:
				rect = Rect2(x + tw * 0.28, y - 12.0 * S, tw * 0.44, th + 24.0 * S)
			var is_end: bool = i == 0 or i == chain.size() - 1
			_draw_tile(rect, int(entry["a"]), int(entry["b"]), is_double, is_end and phase in ["play", "choose_end"], true)
			if i == 0:
				text_center("◀ " + str(left_end()), Vector2(x + tw / 2.0, y - 22.0 * S), 24.0 * S, col("accent"), 120.0 * S)
			if i == chain.size() - 1:
				text_center(str(right_end()) + " ▶", Vector2(x + tw / 2.0, y + th + 24.0 * S), 24.0 * S, col("accent"), 120.0 * S)
	# Status line
	text_center(status_text, Vector2(W / 2.0, 492.0 * S), 28.0 * S, Color.WHITE, W - 2.0 * margin())
	if not chain.is_empty():
		var total: int = open_total()
		var note: String = "Open total " + str(total)
		if total > 0 and total % 5 == 0:
			note += " — a multiple of 5!"
		text_center(note, Vector2(W / 2.0, 528.0 * S), 24.0 * S, Color(1, 1, 1, 0.75), W - 2.0 * margin())
	# Player hand
	var playable: Array = _playable(player_hand) if phase == "play" else []
	var rects: Array = _hand_rects()
	for i in player_hand.size():
		var tile: Array = player_hand[i]
		_draw_tile(Rect2(rects[i]), int(tile[0]), int(tile[1]), true, playable.has(i) or i == selected, true)
	text_left("YOUR TILES  •  " + str(_hand_pips(player_hand)) + " pips", Vector2(margin(), H - 168.0 * S), 24.0 * S, Color(1, 1, 1, 0.8))
	# Action buttons on the right
	var bx: float = W - margin() - 218.0 * S
	if phase == "play" and playable.is_empty():
		if not boneyard.is_empty():
			add_button("draw", Rect2(bx, H - 150.0 * S, 218.0 * S, 84.0 * S), "DRAW TILE", col("accent"), Color("#263238"), 32.0)
		else:
			add_button("pass", Rect2(bx, H - 150.0 * S, 218.0 * S, 84.0 * S), "PASS", col("accent2"), Color.WHITE, 34.0)
	elif phase == "choose_end":
		add_button("left_end", Rect2(bx, H - 238.0 * S, 218.0 * S, 76.0 * S), "◀ LEFT " + str(left_end()), col("accent"), Color("#263238"), 30.0)
		add_button("right_end", Rect2(bx, H - 150.0 * S, 218.0 * S, 76.0 * S), "RIGHT " + str(right_end()) + " ▶", col("accent"), Color("#263238"), 30.0)
	if phase == "round_over":
		var r := Rect2(W / 2.0 - 360.0 * S, H / 2.0 - 150.0 * S, 720.0 * S, 300.0 * S)
		panel(r)
		text_center("ROUND " + str(round_num) + " DONE", r.get_center() + Vector2(0, -104.0 * S), 40.0 * S, Color.WHITE, r.size.x)
		draw_wrapped(result_text, r.get_center().x, r.get_center().y - 52.0 * S, 29.0 * S, Color(1, 1, 1, 0.92), r.size.x - 70.0 * S, 1.25)
		text_center("You " + str(player_pts) + "  •  AI " + str(ai_pts) + "  •  first to " + str(target()), r.get_center() + Vector2(0, 38.0 * S), 30.0 * S, col("accent"), r.size.x)
		add_button("next_round", Rect2(r.get_center().x - 170.0 * S, r.get_center().y + 66.0 * S, 340.0 * S, 72.0 * S), "NEXT ROUND ▶", col("accent"), Color("#263238"), 32.0)
