extends "res://scripts/framework.gd"
# Solitaire Classic Cards — Klondike. Tap a card/stack, then tap where it goes.

# Card: {"r": 1..13, "s": 0..3 (spades, hearts, diamonds, clubs), "up": bool}
var stock: Array = []
var waste: Array = []
var foundations: Array = [[], [], [], []]
var tableau: Array = [[], [], [], [], [], [], []]
var sel_type: String = "" # "waste", "tab", "found"
var sel_pile: int = -1
var sel_index: int = -1
var moves: int = 0
var elapsed: float = 0.0
var undo_stack: Array = []
var redeals: int = 0
var last_tap_msec: int = 0
var last_tap_key: String = ""
var won: bool = false

const SUIT_NAMES := ["Spades", "Hearts", "Diamonds", "Clubs"]
const RANK_NAMES := ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]

func config() -> Dictionary:
	return {
		"title": "Solitaire Classic Cards",
		"tagline": "The timeless Klondike card game, beautifully dealt!",
		"howto": "Build the four foundations up by suit from Ace to King.\n\nTap the stock to draw. Tap a card or stack to select it, then tap a destination. Tableau piles build DOWN in alternating colours; only a King can fill an empty column. Tap a selected top card again to send it to its foundation.\n\nUNDO takes back a move. AUTO sends every safe card home. Keys: Space = draw, U = undo, A = auto.",
		"seed": 2702, "sfx_base": 523.3,
		"music_notes": [523.3, 587.3, 659.3, 784.0, 659.3, 587.3],
		"palette": {"bg_top": Color("#0d4d2e"), "bg_bottom": Color("#177245"), "accent": Color("#e8b34b"), "accent2": Color("#ff6b6b"), "panel": Color("#0f5c38")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	for i in 3:
		var off := Vector2((i - 1) * r * 0.55, abs(i - 1) * r * 0.14)
		rr(Rect2(c + off - Vector2(r * 0.42, r * 0.62), Vector2(r * 0.84, r * 1.24)), Color.WHITE, r * 0.12, Color(0, 0, 0, 0.25), 2)
		_draw_suit(c + off, r * 0.34, i)
		text_center(RANK_NAMES[[0, 12, 11][i]], c + off + Vector2(0, -r * 0.42), r * 0.34, _suit_color(i), r * 0.8)

func _suit_color(s: int) -> Color:
	return Color("#c0392b") if s == 1 or s == 2 else Color("#22262e")

func _is_red(card: Dictionary) -> bool:
	return int(card["s"]) == 1 or int(card["s"]) == 2

func game_start() -> void:
	var deck: Array = []
	for s in 4:
		for r in range(1, 14):
			deck.append({"r": r, "s": s, "up": false})
	deck.shuffle()
	stock.clear()
	waste.clear()
	foundations = [[], [], [], []]
	tableau = [[], [], [], [], [], [], []]
	for col in 7:
		for row in range(col + 1):
			var card: Dictionary = deck.pop_back()
			card["up"] = row == col
			tableau[col].append(card)
	stock = deck
	_clear_sel()
	moves = 0
	elapsed = 0.0
	redeals = 0
	undo_stack.clear()
	won = false
	set_hint("Tap the stock to draw, tap a card then its destination")

func setup_demo() -> void:
	score = 265
	moves = 23
	elapsed = 148.0
	# Send any aces/twos we can find to foundations and turn a few cards up.
	for s in 4:
		for r in [1, 2]:
			var found := _find_and_remove(r, s)
			if not found.is_empty():
				found["up"] = true
				foundations[s].append(found)
	for col in 7:
		var pile: Array = tableau[col]
		if pile.size() > 1:
			pile[pile.size() - 2]["up"] = true
	if stock.size() > 3:
		for i in 3:
			var c: Dictionary = stock.pop_back()
			c["up"] = true
			waste.append(c)
	sel_type = "tab"
	sel_pile = 2
	sel_index = maxi(0, tableau[2].size() - 1)

func _find_and_remove(r: int, s: int) -> Dictionary:
	for pile in [stock, waste]:
		for i in pile.size():
			if int(pile[i]["r"]) == r and int(pile[i]["s"]) == s:
				var c: Dictionary = pile[i]
				pile.remove_at(i)
				return c
	for col in 7:
		var pile: Array = tableau[col]
		for i in pile.size():
			if int(pile[i]["r"]) == r and int(pile[i]["s"]) == s and bool(pile[i]["up"]):
				var c: Dictionary = pile[i]
				pile.remove_at(i)
				if pile.size() > 0:
					pile[pile.size() - 1]["up"] = true
				return c
	return {}

# ---------- layout ----------
func card_w() -> float:
	return 124.0 * S

func card_h() -> float:
	return 174.0 * S

func col_x(i: int) -> float:
	var total := 7.0 * card_w() + 6.0 * 24.0 * S
	return W / 2.0 - total / 2.0 + i * (card_w() + 24.0 * S)

func top_row_y() -> float:
	return top_y() + 72.0 * S

func tab_y() -> float:
	return top_row_y() + card_h() + 26.0 * S

func stock_rect() -> Rect2:
	return Rect2(col_x(0), top_row_y(), card_w(), card_h())

func waste_rect() -> Rect2:
	return Rect2(col_x(1), top_row_y(), card_w(), card_h())

func found_rect(i: int) -> Rect2:
	return Rect2(col_x(3 + i), top_row_y(), card_w(), card_h())

func tab_offset(col: int) -> float:
	var n: int = tableau[col].size()
	if n <= 1:
		return 32.0 * S
	var avail := bottom_y() - 84.0 * S - tab_y() - card_h()
	return clampf(avail / float(n - 1), 15.0 * S, 34.0 * S)

func tab_card_rect(col: int, idx: int) -> Rect2:
	return Rect2(col_x(col), tab_y() + idx * tab_offset(col), card_w(), card_h())

# ---------- rules ----------
func _clear_sel() -> void:
	sel_type = ""
	sel_pile = -1
	sel_index = -1

func _snapshot() -> void:
	undo_stack.append({
		"stock": stock.duplicate(true), "waste": waste.duplicate(true),
		"foundations": foundations.duplicate(true), "tableau": tableau.duplicate(true),
		"moves": moves, "score": score, "redeals": redeals})
	if undo_stack.size() > 120:
		undo_stack.pop_front()

func _undo() -> void:
	if undo_stack.is_empty():
		set_hint("Nothing to undo")
		play_sfx("hit", 0.8)
		return
	var snap: Dictionary = undo_stack.pop_back()
	stock = snap["stock"]
	waste = snap["waste"]
	foundations = snap["foundations"]
	tableau = snap["tableau"]
	moves = int(snap["moves"])
	score = int(snap["score"])
	redeals = int(snap["redeals"])
	_clear_sel()
	play_sfx("pop", 0.8)

func _can_found(card: Dictionary, f: int) -> bool:
	if int(card["s"]) != f:
		return false
	var pile: Array = foundations[f]
	if pile.is_empty():
		return int(card["r"]) == 1
	return int(card["r"]) == int(pile[pile.size() - 1]["r"]) + 1

func _can_tab(card: Dictionary, col: int) -> bool:
	var pile: Array = tableau[col]
	if pile.is_empty():
		return int(card["r"]) == 13
	var top: Dictionary = pile[pile.size() - 1]
	return bool(top["up"]) and int(card["r"]) == int(top["r"]) - 1 and _is_red(card) != _is_red(top)

func _selected_cards() -> Array:
	if sel_type == "waste" and waste.size() > 0:
		return [waste[waste.size() - 1]]
	if sel_type == "found" and foundations[sel_pile].size() > 0:
		return [foundations[sel_pile][foundations[sel_pile].size() - 1]]
	if sel_type == "tab" and sel_index >= 0 and sel_index < tableau[sel_pile].size():
		return tableau[sel_pile].slice(sel_index)
	return []

func _remove_selected() -> void:
	if sel_type == "waste":
		waste.pop_back()
	elif sel_type == "found":
		foundations[sel_pile].pop_back()
	elif sel_type == "tab":
		var pile: Array = tableau[sel_pile]
		while pile.size() > sel_index:
			pile.pop_back()
		if pile.size() > 0 and not bool(pile[pile.size() - 1]["up"]):
			pile[pile.size() - 1]["up"] = true
			add_score(5)
			play_sfx("pop", 1.4)

func _after_move(points: int, pos: Vector2) -> void:
	moves += 1
	add_score(points)
	if points > 0:
		floater(pos, "+" + str(points), col("accent"))
	_clear_sel()
	var total := 0
	for f in 4:
		total += foundations[f].size()
	if total >= 52 and not won:
		won = true
		var bonus := maxi(0, 1500 - int(elapsed) * 2) + maxi(0, 800 - moves * 4)
		add_score(bonus)
		burst(Vector2(W / 2.0, H * 0.4), col("accent"), 36, 380.0)
		finish_game(true, "All 52 cards home in " + str(moves) + " moves and " + _time_text() + "!", "Solitaire Solved!")

func _move_to_found(f: int) -> bool:
	var cards := _selected_cards()
	if cards.size() != 1 or not _can_found(cards[0], f):
		return false
	_snapshot()
	var pts := 15 if sel_type != "found" else 0
	_remove_selected()
	foundations[f].append(cards[0])
	play_sfx("coin", 1.1)
	burst(found_rect(f).get_center(), col("accent"), 12, 200.0)
	_after_move(pts, found_rect(f).get_center() + Vector2(0, -card_h() * 0.4))
	return true

func _move_to_tab(col: int) -> bool:
	var cards := _selected_cards()
	if cards.is_empty() or (sel_type == "tab" and sel_pile == col):
		return false
	if not _can_tab(cards[0], col):
		return false
	_snapshot()
	var pts := 5 if sel_type == "waste" else (3 if sel_type == "tab" else -15)
	_remove_selected()
	for c in cards:
		tableau[col].append(c)
	play_sfx("pop", 1.1)
	_after_move(pts, Vector2(col_x(col) + card_w() / 2.0, tab_y() - 16.0 * S))
	return true

func _try_auto_found() -> bool:
	# Send the selected single card home, if legal.
	var cards := _selected_cards()
	if cards.size() == 1:
		return _move_to_found(int(cards[0]["s"]))
	return false

func _auto_all() -> void:
	var moved := 0
	var again := true
	while again and moved < 52:
		again = false
		# waste top
		if waste.size() > 0 and _can_found(waste[waste.size() - 1], int(waste[waste.size() - 1]["s"])):
			sel_type = "waste"
			if _move_to_found(int(waste[waste.size() - 1]["s"])):
				moved += 1
				again = true
				continue
		for col in 7:
			var pile: Array = tableau[col]
			if pile.size() > 0 and bool(pile[pile.size() - 1]["up"]):
				var top: Dictionary = pile[pile.size() - 1]
				if _can_found(top, int(top["s"])):
					sel_type = "tab"
					sel_pile = col
					sel_index = pile.size() - 1
					if _move_to_found(int(top["s"])):
						moved += 1
						again = true
						break
	_clear_sel()
	if moved == 0:
		set_hint("No card can go to a foundation yet")
		play_sfx("hit", 0.8)
	else:
		set_hint(str(moved) + " card(s) sent home")

func _draw_stock() -> void:
	if stock.size() > 0:
		_snapshot()
		var draw_n := 3 if level >= 3 else 1
		for i in mini(draw_n, stock.size()):
			var c: Dictionary = stock.pop_back()
			c["up"] = true
			waste.append(c)
		moves += 1
		_clear_sel()
		play_sfx("pop", 1.25)
	elif waste.size() > 0:
		_snapshot()
		while waste.size() > 0:
			var c: Dictionary = waste.pop_back()
			c["up"] = false
			stock.append(c)
		redeals += 1
		moves += 1
		add_score(-20)
		_clear_sel()
		play_sfx("bounce", 0.9)
		set_hint("Stock recycled (-20)")
	else:
		set_hint("Stock is empty")

# ---------- interaction ----------
func game_press(pos: Vector2) -> void:
	if won:
		return
	var now := Time.get_ticks_msec()
	# Stock
	if stock_rect().has_point(pos):
		_draw_stock()
		return
	# Foundations as destination / selection
	for f in 4:
		if found_rect(f).has_point(pos):
			if sel_type != "" and _move_to_found(f):
				return
			if foundations[f].size() > 0:
				sel_type = "found"
				sel_pile = f
				sel_index = foundations[f].size() - 1
				play_sfx("click", 1.2)
			else:
				_clear_sel()
			return
	# Waste
	if waste_rect().has_point(pos) and waste.size() > 0:
		var key := "waste"
		if sel_type == "waste" and now - last_tap_msec < 450 and last_tap_key == key:
			_try_auto_found()
			return
		sel_type = "waste"
		sel_pile = -1
		sel_index = waste.size() - 1
		last_tap_msec = now
		last_tap_key = key
		play_sfx("click", 1.2)
		return
	# Tableau columns (topmost card first)
	for col in 7:
		var pile: Array = tableau[col]
		var hit := -1
		for idx in range(pile.size() - 1, -1, -1):
			if tab_card_rect(col, idx).has_point(pos):
				hit = idx
				break
		if hit < 0 and pile.is_empty():
			var slot := Rect2(col_x(col), tab_y(), card_w(), card_h())
			if slot.has_point(pos):
				hit = -2
		if hit == -1:
			continue
		if sel_type != "" and not (sel_type == "tab" and sel_pile == col and hit >= sel_index):
			if _move_to_tab(col):
				return
		if hit >= 0:
			var card: Dictionary = pile[hit]
			if not bool(card["up"]):
				if hit == pile.size() - 1:
					_snapshot()
					card["up"] = true
					add_score(5)
					moves += 1
					play_sfx("pop", 1.4)
				return
			var key := "tab" + str(col) + ":" + str(hit)
			if sel_type == "tab" and sel_pile == col and sel_index == hit and hit == pile.size() - 1 and now - last_tap_msec < 450 and last_tap_key == key:
				_try_auto_found()
				return
			sel_type = "tab"
			sel_pile = col
			sel_index = hit
			last_tap_msec = now
			last_tap_key = key
			play_sfx("click", 1.2)
			return
		return
	_clear_sel()

func game_key(keycode: int, pressed: bool) -> void:
	if not pressed:
		return
	match keycode:
		KEY_SPACE:
			_draw_stock()
		KEY_U:
			_undo()
		KEY_A:
			_auto_all()

func game_button(id: String) -> bool:
	match id:
		"undo":
			_undo()
			return true
		"auto":
			_auto_all()
			return true
		"newdeal":
			play_sfx("click")
			start_run()
			return true
	return false

func game_update(delta: float) -> void:
	if not won:
		elapsed += delta

func _time_text() -> String:
	var t := int(elapsed)
	return str(t / 60) + ":" + ("0" if t % 60 < 10 else "") + str(t % 60)

# ---------- drawing ----------
func _draw_suit(c: Vector2, r: float, s: int) -> void:
	var color := _suit_color(s)
	match s:
		1: # hearts
			draw_circle(c + Vector2(-r * 0.42, -r * 0.3), r * 0.48, color)
			draw_circle(c + Vector2(r * 0.42, -r * 0.3), r * 0.48, color)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.88, -r * 0.05), c + Vector2(r * 0.88, -r * 0.05), c + Vector2(0, r * 1.0)]), color)
		2: # diamonds
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.72, 0), c + Vector2(0, r), c + Vector2(-r * 0.72, 0)]), color)
		3: # clubs
			draw_circle(c + Vector2(0, -r * 0.48), r * 0.5, color)
			draw_circle(c + Vector2(-r * 0.52, r * 0.22), r * 0.5, color)
			draw_circle(c + Vector2(r * 0.52, r * 0.22), r * 0.5, color)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.2, r * 0.3), c + Vector2(r * 0.2, r * 0.3), c + Vector2(r * 0.42, r * 1.0), c + Vector2(-r * 0.42, r * 1.0)]), color)
		_: # spades
			draw_circle(c + Vector2(-r * 0.42, r * 0.32), r * 0.48, color)
			draw_circle(c + Vector2(r * 0.42, r * 0.32), r * 0.48, color)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.88, r * 0.42), c + Vector2(r * 0.88, r * 0.42), c + Vector2(0, -r * 1.0)]), color)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.2, r * 0.55), c + Vector2(r * 0.2, r * 0.55), c + Vector2(r * 0.42, r * 1.05), c + Vector2(-r * 0.42, r * 1.05)]), color)

func _draw_card(rect: Rect2, card: Dictionary, selected: bool) -> void:
	# shadow
	rr(Rect2(rect.position + Vector2(-2.0 * S, 3.0 * S), rect.size + Vector2(4.0 * S, 4.0 * S)), Color(0, 0, 0, 0.28), 14.0 * S)
	if not bool(card["up"]):
		rr(rect, Color("#8e2f4f"), 14.0 * S, Color.WHITE, 3)
		rr(rect.grow(-9.0 * S), Color("#a83a5e"), 10.0 * S, Color(1, 1, 1, 0.5), 2)
		for i in 4:
			for j in 6:
				var p := rect.position + Vector2(rect.size.x * (0.22 + i * 0.19), rect.size.y * (0.14 + j * 0.145))
				draw_circle(p, 4.5 * S, Color(1, 1, 1, 0.35))
		draw_circle(rect.get_center(), 20.0 * S, Color(1, 1, 1, 0.2))
		text_center("S", rect.get_center(), 34.0 * S, Color.WHITE, 60.0 * S)
	else:
		var r := int(card["r"])
		var s := int(card["s"])
		var color := _suit_color(s)
		rr(rect, Color("#fffdf5"), 14.0 * S, col("accent") if selected else Color(0, 0, 0, 0.3), 5 if selected else 2)
		if selected:
			rr(rect.grow(5.0 * S), Color(col("accent"), 0.25), 16.0 * S)
		var rank: String = RANK_NAMES[r - 1]
		text_left(rank, rect.position + Vector2(9.0 * S, 22.0 * S), 30.0 * S, color)
		_draw_suit(rect.position + Vector2(24.0 * S, 52.0 * S), 13.0 * S, s)
		text_right(rank, rect.end - Vector2(9.0 * S, 22.0 * S), 30.0 * S, color)
		_draw_suit(rect.end - Vector2(24.0 * S, 52.0 * S), 13.0 * S, s)
		if r >= 11:
			# face card: crown + big initial
			var c := rect.get_center()
			var crown_col := col("accent") if r == 13 else (Color("#c9a4e8") if r == 12 else Color("#7fb3d5"))
			rr(Rect2(c - Vector2(38.0, 52.0) * S, Vector2(76.0, 104.0) * S), Color(crown_col, 0.3), 12.0 * S, crown_col, 2)
			for i in 3:
				var fx := lerpf(-0.5, 0.5, float(i) / 2.0)
				draw_colored_polygon(PackedVector2Array([c + Vector2(fx * 56.0 * S - 10.0 * S, -34.0 * S), c + Vector2(fx * 56.0 * S + 10.0 * S, -34.0 * S), c + Vector2(fx * 56.0 * S, -58.0 * S)]), crown_col)
			text_center(rank, c + Vector2(0, 8.0 * S), 62.0 * S, color, 90.0 * S)
			_draw_suit(c + Vector2(0, 40.0 * S), 16.0 * S, s)
		elif r == 1:
			_draw_suit(rect.get_center(), 40.0 * S, s)
		else:
			_draw_suit(rect.get_center() + Vector2(0, -18.0 * S), 26.0 * S, s)
			_draw_suit(rect.get_center() + Vector2(0, 34.0 * S), 20.0 * S, s)

func _draw_slot(rect: Rect2, label: String, suit: int = -1) -> void:
	rr(rect, Color(0, 0, 0, 0.22), 14.0 * S, Color(1, 1, 1, 0.4), 2)
	if suit >= 0:
		_draw_suit(rect.get_center(), 30.0 * S, suit)
		# ghost effect: overlay felt tint
		rr(rect, Color(0.05, 0.3, 0.18, 0.55), 14.0 * S)
	elif label != "":
		text_center(label, rect.get_center(), 30.0 * S, Color(1, 1, 1, 0.55), rect.size.x)

func game_draw() -> void:
	# felt table oval
	draw_circle(Vector2(W / 2.0, H * 0.62), W * 0.46, Color(1, 1, 1, 0.05))
	draw_arc(Vector2(W / 2.0, H * 0.62), W * 0.46, 0, TAU, 64, Color(col("accent"), 0.25), 3.0 * S)
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	chip(Rect2(W / 2.0 + 130.0 * S, top_y(), 330.0 * S, 54.0 * S), "MOVES " + str(moves) + "   TIME " + _time_text(), 25.0)
	# stock + waste
	if stock.size() > 0:
		_draw_card(stock_rect(), {"r": 1, "s": 0, "up": false}, false)
		chip(Rect2(stock_rect().position + Vector2(14.0 * S, card_h() - 20.0 * S), Vector2(96.0 * S, 40.0 * S)), str(stock.size()) + " left", 22.0)
	else:
		_draw_slot(stock_rect(), "REDEAL" if waste.size() > 0 else "")
	if waste.size() > 0:
		# fan last up-to-3 waste cards slightly
		var start := maxi(0, waste.size() - 3)
		for i in range(start, waste.size()):
			var off := Vector2(float(i - start) * 16.0 * S, 0)
			_draw_card(Rect2(waste_rect().position + off, waste_rect().size), waste[i], sel_type == "waste" and i == waste.size() - 1)
	else:
		_draw_slot(waste_rect(), "")
	text_center("STOCK", stock_rect().get_center() + Vector2(0, card_h() / 2.0 + 20.0 * S), 20.0 * S, Color(1, 1, 1, 0.75), card_w() + 40.0 * S)
	# foundations
	for f in 4:
		var rect := found_rect(f)
		if foundations[f].size() > 0:
			_draw_card(rect, foundations[f][foundations[f].size() - 1], sel_type == "found" and sel_pile == f)
		else:
			_draw_slot(rect, "", f)
	# tableau
	for col in 7:
		var pile: Array = tableau[col]
		if pile.is_empty():
			_draw_slot(Rect2(col_x(col), tab_y(), card_w(), card_h()), "K")
		for idx in pile.size():
			var is_sel := sel_type == "tab" and sel_pile == col and idx >= sel_index
			_draw_card(tab_card_rect(col, idx), pile[idx], is_sel)
	# buttons bottom centre
	var bw := 190.0 * S
	var by := bottom_y() - 68.0 * S
	add_button("undo", Rect2(W / 2.0 - bw * 1.5 - 16.0 * S, by, bw, 62.0 * S), "UNDO", Color(1, 1, 1, 0.2), Color.WHITE, 29.0)
	add_button("auto", Rect2(W / 2.0 - bw / 2.0, by, bw, 62.0 * S), "AUTO HOME", col("accent"), Color("#123524"), 29.0)
	add_button("newdeal", Rect2(W / 2.0 + bw / 2.0 + 16.0 * S, by, bw, 62.0 * S), "NEW DEAL", Color(1, 1, 1, 0.2), Color.WHITE, 29.0)
