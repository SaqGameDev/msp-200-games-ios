extends "res://scripts/framework.gd"
# Blackjack Trainer 21 — virtual chips only. Learn basic strategy, beat the dealer to 21.

enum Phase { BET, PLAYER, DEALER, DONE }
var phase: int = Phase.BET
var balance: int = 500
var bet: int = 0
var pending_bet: int = 25
var player: Array = []
var dealer: Array = []
var shoe: Array = []
var message: String = ""
var hint_text_local: String = ""
var dealer_timer: float = 0.0
var rounds: int = 0
var wins: int = 0
var target: int = 1000

const RANK_NAMES := ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]

func config() -> Dictionary:
	return {
		"title": "Blackjack Trainer 21",
		"tagline": "Virtual chips, real basic strategy — reach the target!",
		"howto": "VIRTUAL CHIPS ONLY — no real money, ever. Chips cannot be bought or cashed out; this is a practice trainer.\n\nPick a bet (10/25/50/100) and tap DEAL. Get closer to 21 than the dealer without going bust. Blackjack pays 3 to 2. The dealer stands on all 17s. DOUBLE doubles your bet for exactly one more card.\n\nStuck? The STRATEGY button shows the basic-strategy play. Grow your 500 chips to the target to win the level — go broke and it's over. Keys: H hit, S stand, D double.",
		"seed": 2803, "sfx_base": 466.2,
		"music_notes": [466.2, 554.4, 698.5, 932.3, 698.5, 554.4],
		"palette": {"bg_top": Color("#123524"), "bg_bottom": Color("#1e5c3a"), "accent": Color("#e8b34b"), "accent2": Color("#ff6b6b"), "panel": Color("#17452e")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	_draw_card(Rect2(c + Vector2(-r * 0.95, -r * 0.7), Vector2(r * 0.95, r * 1.35)), {"r": 1, "s": 0}, false)
	_draw_card(Rect2(c + Vector2(r * 0.05, -r * 0.55), Vector2(r * 0.95, r * 1.35)), {"r": 13, "s": 1}, false)
	_draw_chip(c + Vector2(r * 0.55, r * 0.72), r * 0.34, 100)

func _suit_color(s: int) -> Color:
	return Color("#c0392b") if s == 1 or s == 2 else Color("#22262e")

func _new_shoe() -> void:
	shoe.clear()
	for deck_i in 4:
		for s in 4:
			for r in range(1, 14):
				shoe.append({"r": r, "s": s})
	shoe.shuffle()

func _draw_from_shoe() -> Dictionary:
	if shoe.size() < 15:
		_new_shoe()
		set_hint("Fresh shoe shuffled")
	return shoe.pop_back()

func game_start() -> void:
	balance = 500
	target = 1000 + (level - 1) * 500
	bet = 0
	pending_bet = 25
	player.clear()
	dealer.clear()
	phase = Phase.BET
	rounds = 0
	wins = 0
	message = "Place your bet — reach " + str(target) + " chips!"
	hint_text_local = ""
	_new_shoe()
	score = balance
	set_hint("Tap a chip value, then DEAL")

func setup_demo() -> void:
	balance = 640
	bet = 50
	pending_bet = 50
	player = [{"r": 13, "s": 0}, {"r": 9, "s": 1}]
	dealer = [{"r": 10, "s": 3}, {"r": 7, "s": 2}]
	phase = Phase.PLAYER
	rounds = 6
	wins = 4
	message = "You have 19. Dealer shows 10."
	score = balance + bet

func hand_value(hand: Array) -> int:
	var total := 0
	var aces := 0
	for c in hand:
		var r := int(c["r"])
		if r == 1:
			aces += 1
			total += 11
		else:
			total += mini(r, 10)
	while total > 21 and aces > 0:
		total -= 10
		aces -= 1
	return total

func is_soft(hand: Array) -> bool:
	var total := 0
	var aces := 0
	for c in hand:
		var r := int(c["r"])
		if r == 1:
			aces += 1
			total += 11
		else:
			total += mini(r, 10)
	while total > 21 and aces > 0:
		total -= 10
		aces -= 1
	return aces > 0

func _is_blackjack(hand: Array) -> bool:
	return hand.size() == 2 and hand_value(hand) == 21

func _deal() -> void:
	if pending_bet > balance:
		pending_bet = balance
	if pending_bet < 10:
		return
	bet = pending_bet
	balance -= bet
	player = [_draw_from_shoe(), _draw_from_shoe()]
	dealer = [_draw_from_shoe(), _draw_from_shoe()]
	rounds += 1
	hint_text_local = ""
	score = balance + bet
	play_sfx("pop", 1.2)
	if _is_blackjack(player) and _is_blackjack(dealer):
		_resolve("push", "Both blackjack — push. Bet returned.")
	elif _is_blackjack(player):
		var payout := bet + int(bet * 3 / 2)
		balance += payout
		wins += 1
		_resolve("win", "BLACKJACK! Pays 3 to 2: +" + str(payout - bet) + " chips")
	elif _is_blackjack(dealer):
		_resolve("lose", "Dealer blackjack. Tough luck!")
	else:
		phase = Phase.PLAYER
		message = "You have " + str(hand_value(player)) + ". Hit, stand or double?"

func _hit() -> void:
	if phase != Phase.PLAYER:
		return
	player.append(_draw_from_shoe())
	play_sfx("pop", 1.15)
	hint_text_local = ""
	var v := hand_value(player)
	if v > 21:
		_resolve("lose", "Bust with " + str(v) + "! Dealer wins.")
	elif v == 21:
		message = "21! Dealer plays..."
		_start_dealer()
	else:
		message = "You have " + str(v) + ". Hit or stand?"

func _stand() -> void:
	if phase != Phase.PLAYER:
		return
	play_sfx("click")
	message = "Standing on " + str(hand_value(player)) + ". Dealer plays..."
	_start_dealer()

func _double() -> void:
	if phase != Phase.PLAYER or player.size() != 2:
		return
	if balance < bet:
		set_hint("Not enough chips to double")
		play_sfx("hit", 0.8)
		return
	balance -= bet
	bet *= 2
	score = balance + bet
	player.append(_draw_from_shoe())
	play_sfx("coin", 1.0)
	var v := hand_value(player)
	if v > 21:
		_resolve("lose", "Doubled and bust with " + str(v) + "!")
	else:
		message = "Doubled to " + str(v) + ". Dealer plays..."
		_start_dealer()

func _start_dealer() -> void:
	phase = Phase.DEALER
	dealer_timer = 0.7

func _dealer_step() -> void:
	if hand_value(dealer) < 17:
		dealer.append(_draw_from_shoe())
		play_sfx("pop", 0.95)
		dealer_timer = 0.7
		return
	var pv := hand_value(player)
	var dv := hand_value(dealer)
	if dv > 21:
		balance += bet * 2
		wins += 1
		_resolve("win", "Dealer busts with " + str(dv) + "! You win " + str(bet) + " chips")
	elif pv > dv:
		balance += bet * 2
		wins += 1
		_resolve("win", str(pv) + " beats " + str(dv) + "! You win " + str(bet) + " chips")
	elif pv < dv:
		_resolve("lose", "Dealer " + str(dv) + " beats your " + str(pv) + ".")
	else:
		balance += bet
		_resolve("push", "Push at " + str(pv) + ". Bet returned.")

func _resolve(kind: String, msg: String) -> void:
	phase = Phase.DONE
	message = msg
	bet = 0
	score = balance
	if kind == "win":
		play_sfx("coin", 1.25)
		burst(Vector2(W / 2.0, H * 0.55), col("accent"), 24, 300.0)
	elif kind == "lose":
		play_sfx("hit", 0.75)
		add_shake(5.0)
	else:
		play_sfx("bounce", 1.0)
	if balance >= target:
		finish_game(true, "You grew 500 virtual chips to " + str(balance) + " in " + str(rounds) + " rounds (" + str(wins) + " wins). Basic strategy pays off!", "Target Reached!")
	elif balance < 10:
		finish_game(false, "Out of virtual chips after " + str(rounds) + " rounds. No real money lost — shuffle up and train again!", "Broke (Virtually)")

func _strategy() -> String:
	if phase != Phase.PLAYER or player.is_empty():
		return "Deal a hand first"
	var pv := hand_value(player)
	var soft := is_soft(player)
	var up := mini(int(dealer[0]["r"]), 10)
	if int(dealer[0]["r"]) == 1:
		up = 11
	var can_double := player.size() == 2 and balance >= bet
	if soft:
		if pv >= 19:
			return "STAND — soft " + str(pv) + " is strong"
		if pv == 18:
			if up >= 9:
				return "HIT — soft 18 vs " + str(up) + " needs improvement"
			if can_double and up >= 3 and up <= 6:
				return "DOUBLE — soft 18 vs weak " + str(up)
			return "STAND — soft 18 vs " + str(up)
		if can_double and up >= 5 and up <= 6:
			return "DOUBLE — soft " + str(pv) + " vs weak " + str(up)
		return "HIT — soft " + str(pv) + " can't bust"
	if pv >= 17:
		return "STAND — " + str(pv) + " is enough"
	if pv >= 13:
		return "STAND — dealer " + str(up) + " is weak, let them bust" if up <= 6 else "HIT — " + str(pv) + " vs " + str(up) + " must improve"
	if pv == 12:
		return "STAND — 12 vs " + str(up) + ", dealer likely busts" if up >= 4 and up <= 6 else "HIT — 12 vs " + str(up)
	if pv == 11:
		return "DOUBLE — 11 is the best doubling hand" if can_double else "HIT — 11, aim for 21"
	if pv == 10:
		return "DOUBLE — 10 vs " + str(up) if can_double and up <= 9 else "HIT — 10 vs " + str(up)
	if pv == 9:
		return "DOUBLE — 9 vs weak " + str(up) if can_double and up >= 3 and up <= 6 else "HIT — 9 vs " + str(up)
	return "HIT — " + str(pv) + " is too low to stand"

func game_button(id: String) -> bool:
	match id:
		"bet10", "bet25", "bet50", "bet100":
			if phase == Phase.BET or phase == Phase.DONE:
				pending_bet = int(id.substr(3))
				if pending_bet > balance:
					pending_bet = balance
				play_sfx("coin", 1.2)
			return true
		"deal":
			if phase == Phase.BET or phase == Phase.DONE:
				_deal()
			return true
		"hit":
			_hit()
			return true
		"stand":
			_stand()
			return true
		"double":
			_double()
			return true
		"strategy":
			hint_text_local = _strategy()
			set_hint(hint_text_local)
			play_sfx("pop", 1.3)
			return true
	return false

func game_key(keycode: int, pressed: bool) -> void:
	if not pressed:
		return
	match keycode:
		KEY_H:
			_hit()
		KEY_S:
			_stand()
		KEY_D:
			_double()
		KEY_SPACE, KEY_ENTER:
			if phase == Phase.BET or phase == Phase.DONE:
				_deal()

func game_update(delta: float) -> void:
	if phase == Phase.DEALER:
		dealer_timer -= delta
		if dealer_timer <= 0.0:
			_dealer_step()

# ---------- drawing ----------
func _draw_suit(c: Vector2, r: float, s: int) -> void:
	var color := _suit_color(s)
	match s:
		1:
			draw_circle(c + Vector2(-r * 0.42, -r * 0.3), r * 0.48, color)
			draw_circle(c + Vector2(r * 0.42, -r * 0.3), r * 0.48, color)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.88, -r * 0.05), c + Vector2(r * 0.88, -r * 0.05), c + Vector2(0, r * 1.0)]), color)
		2:
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.72, 0), c + Vector2(0, r), c + Vector2(-r * 0.72, 0)]), color)
		3:
			draw_circle(c + Vector2(0, -r * 0.48), r * 0.5, color)
			draw_circle(c + Vector2(-r * 0.52, r * 0.22), r * 0.5, color)
			draw_circle(c + Vector2(r * 0.52, r * 0.22), r * 0.5, color)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.2, r * 0.3), c + Vector2(r * 0.2, r * 0.3), c + Vector2(r * 0.42, r * 1.0), c + Vector2(-r * 0.42, r * 1.0)]), color)
		_:
			draw_circle(c + Vector2(-r * 0.42, r * 0.32), r * 0.48, color)
			draw_circle(c + Vector2(r * 0.42, r * 0.32), r * 0.48, color)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.88, r * 0.42), c + Vector2(r * 0.88, r * 0.42), c + Vector2(0, -r * 1.0)]), color)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.2, r * 0.55), c + Vector2(r * 0.2, r * 0.55), c + Vector2(r * 0.42, r * 1.05), c + Vector2(-r * 0.42, r * 1.05)]), color)

func _draw_card(rect: Rect2, card: Dictionary, face_down: bool) -> void:
	rr(Rect2(rect.position + Vector2(-2.0 * S, 3.0 * S), rect.size + Vector2(4.0 * S, 4.0 * S)), Color(0, 0, 0, 0.3), 14.0 * S)
	if face_down:
		rr(rect, Color("#7a1f2b"), 14.0 * S, Color.WHITE, 3)
		rr(rect.grow(-9.0 * S), Color("#96293a"), 10.0 * S, Color(col("accent"), 0.7), 2)
		draw_circle(rect.get_center(), rect.size.x * 0.26, Color(col("accent"), 0.35))
		text_center("21", rect.get_center(), 36.0 * S, Color.WHITE, rect.size.x)
		return
	var r := int(card["r"])
	var s := int(card["s"])
	var color := _suit_color(s)
	rr(rect, Color("#fffdf5"), 14.0 * S, Color(0, 0, 0, 0.3), 2)
	var rank: String = RANK_NAMES[r - 1]
	text_left(rank, rect.position + Vector2(9.0 * S, 24.0 * S), 34.0 * S, color)
	_draw_suit(rect.position + Vector2(26.0 * S, 58.0 * S), 14.0 * S, s)
	if r >= 11:
		var c := rect.get_center()
		var crown_col := col("accent") if r == 13 else (Color("#c9a4e8") if r == 12 else Color("#7fb3d5"))
		rr(Rect2(c - Vector2(40.0, 56.0) * S, Vector2(80.0, 112.0) * S), Color(crown_col, 0.3), 12.0 * S, crown_col, 2)
		for i in 3:
			var fx := lerpf(-0.5, 0.5, float(i) / 2.0)
			draw_colored_polygon(PackedVector2Array([c + Vector2(fx * 60.0 * S - 11.0 * S, -36.0 * S), c + Vector2(fx * 60.0 * S + 11.0 * S, -36.0 * S), c + Vector2(fx * 60.0 * S, -62.0 * S)]), crown_col)
		text_center(rank, c + Vector2(0, 10.0 * S), 66.0 * S, color, 96.0 * S)
		_draw_suit(c + Vector2(0, 44.0 * S), 17.0 * S, s)
	elif r == 1:
		_draw_suit(rect.get_center(), 44.0 * S, s)
	else:
		_draw_suit(rect.get_center() + Vector2(0, -20.0 * S), 28.0 * S, s)
		_draw_suit(rect.get_center() + Vector2(0, 38.0 * S), 22.0 * S, s)

func _draw_chip(c: Vector2, r: float, value: int) -> void:
	var colors := {10: Color("#3d8bfd"), 25: Color("#2ee66b"), 50: Color("#ff6b6b"), 100: Color("#2b2430")}
	var base: Color = colors.get(value, col("accent"))
	draw_circle(c + Vector2(0, 4.0 * S), r, Color(0, 0, 0, 0.3))
	draw_circle(c, r, base)
	for i in 8:
		var a := i * TAU / 8.0
		draw_circle(c + Vector2(cos(a), sin(a)) * r * 0.86, r * 0.17, Color.WHITE)
	draw_circle(c, r * 0.68, base.lightened(0.18))
	draw_arc(c, r * 0.68, 0, TAU, 32, Color(1, 1, 1, 0.7), 2.5 * S)
	text_center(str(value), c, r * 0.62, Color.WHITE, r * 1.5)

func _draw_hand(hand: Array, center: Vector2, hide_second: bool) -> void:
	if hand.is_empty():
		return
	var cw := 118.0 * S
	var ch := 166.0 * S
	var step := 76.0 * S
	var total_w := cw + step * float(hand.size() - 1)
	var x := center.x - total_w / 2.0
	for i in hand.size():
		_draw_card(Rect2(x + i * step, center.y - ch / 2.0, cw, ch), hand[i], hide_second and i == 1)

func game_draw() -> void:
	# casino felt table
	var table_c := Vector2(W / 2.0, H * 0.52)
	for i in 5:
		var rad := (560.0 - i * 26.0) * S
		draw_arc(table_c, rad, 0.12 * PI, 0.88 * PI, 64, Color(1, 1, 1, 0.05), 22.0 * S)
	draw_arc(table_c, 560.0 * S, 0, TAU, 72, Color(col("accent"), 0.35), 4.0 * S)
	text_center("BLACKJACK PAYS 3 TO 2  •  DEALER STANDS ON 17", Vector2(W / 2.0, H * 0.435), 24.0 * S, Color(1, 1, 1, 0.4), W - 200.0 * S)
	text_center("VIRTUAL CHIPS ONLY", Vector2(W / 2.0, H * 0.435 + 34.0 * S), 20.0 * S, Color(1, 1, 1, 0.32), W - 200.0 * S)
	hud("CHIPS  " + str(balance + bet), "TARGET  " + str(target))
	chip(Rect2(W / 2.0 + 130.0 * S, top_y(), 300.0 * S, 54.0 * S), "LEVEL " + str(level) + "   WINS " + str(wins) + "/" + str(rounds), 25.0)
	# dealer
	var dealer_y := top_y() + 168.0 * S
	var hide := phase == Phase.PLAYER
	var d_label := "DEALER"
	if dealer.size() > 0:
		d_label += "  •  " + (str(mini(int(dealer[0]["r"]), 10) if int(dealer[0]["r"]) != 1 else 11) + " + ?" if hide else str(hand_value(dealer)))
	text_center(d_label, Vector2(W / 2.0, dealer_y - 108.0 * S), 30.0 * S, Color.WHITE, 500.0 * S)
	_draw_hand(dealer, Vector2(W / 2.0, dealer_y), hide)
	# chip stack visual left, shoe right
	var stack_n := clampi(balance / 100 + 1, 1, 8)
	for i in stack_n:
		_draw_chip(Vector2(margin() + 70.0 * S, H * 0.62 - i * 13.0 * S), 42.0 * S, 100)
	text_center(str(balance), Vector2(margin() + 70.0 * S, H * 0.62 + 66.0 * S), 28.0 * S, Color.WHITE, 160.0 * S)
	_draw_card(Rect2(W - margin() - 150.0 * S, top_y() + 84.0 * S, 118.0 * S, 166.0 * S), {"r": 1, "s": 0}, true)
	text_center("SHOE " + str(shoe.size()), Vector2(W - margin() - 91.0 * S, top_y() + 272.0 * S), 21.0 * S, Color(1, 1, 1, 0.75), 180.0 * S)
	# player
	var player_y := H - 248.0 * S
	var p_label := "YOU"
	if player.size() > 0:
		p_label += "  •  " + str(hand_value(player)) + (" (soft)" if is_soft(player) and hand_value(player) < 21 else "")
		if bet > 0:
			p_label += "   BET " + str(bet)
	text_center(p_label, Vector2(W / 2.0, player_y - 108.0 * S), 30.0 * S, col("accent"), 600.0 * S)
	_draw_hand(player, Vector2(W / 2.0, player_y), false)
	if bet > 0:
		_draw_chip(Vector2(W / 2.0 + 250.0 * S, player_y), 44.0 * S, 100 if bet >= 100 else (50 if bet >= 50 else (25 if bet >= 25 else 10)))
	# message
	text_center(message, Vector2(W / 2.0, H - 128.0 * S), 31.0 * S, Color.WHITE, W - 160.0 * S)
	if hint_text_local != "":
		text_center(hint_text_local, Vector2(W / 2.0, H - 92.0 * S), 27.0 * S, col("accent2"), W - 160.0 * S)
	# controls
	var by := bottom_y() - 66.0 * S
	if phase == Phase.BET or phase == Phase.DONE:
		var values := [10, 25, 50, 100]
		for i in 4:
			var v: int = values[i]
			var bx := W / 2.0 - 430.0 * S + i * 150.0 * S
			add_button("bet" + str(v), Rect2(bx, by, 134.0 * S, 62.0 * S), str(v), col("accent") if pending_bet == v else Color(1, 1, 1, 0.2), Color("#123524") if pending_bet == v else Color.WHITE, 30.0)
		add_button("deal", Rect2(W / 2.0 + 190.0 * S, by, 240.0 * S, 62.0 * S), "DEAL  " + str(pending_bet), Color("#2ee66b"), Color("#0d3d24"), 32.0)
	elif phase == Phase.PLAYER:
		add_button("hit", Rect2(W / 2.0 - 430.0 * S, by, 200.0 * S, 62.0 * S), "HIT", Color("#2ee66b"), Color("#0d3d24"), 32.0)
		add_button("stand", Rect2(W / 2.0 - 214.0 * S, by, 200.0 * S, 62.0 * S), "STAND", Color("#ff6b6b"), Color.WHITE, 32.0)
		var dbl_col := col("accent") if player.size() == 2 and balance >= bet else Color(1, 1, 1, 0.15)
		add_button("double", Rect2(W / 2.0 + 2.0 * S, by, 200.0 * S, 62.0 * S), "DOUBLE", dbl_col, Color("#123524"), 32.0)
		add_button("strategy", Rect2(W / 2.0 + 218.0 * S, by, 212.0 * S, 62.0 * S), "STRATEGY", Color(1, 1, 1, 0.2), Color.WHITE, 29.0)
	else:
		text_center("Dealer is playing...", Vector2(W / 2.0, by + 31.0 * S), 29.0 * S, Color(1, 1, 1, 0.8), 500.0 * S)
