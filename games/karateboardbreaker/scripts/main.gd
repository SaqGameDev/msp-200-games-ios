extends "res://scripts/framework.gd"
# Karate Board Breaker — twin timing needles, stacked boards, combos, limited attempts.

var stacks_done: int = 0
var stacks_needed: int = 5
var boards: int = 3
var board_material: String = "Pine"
var attempts_left: int = 3
var combo: int = 0
var best_combo: int = 0
var phase: String = "aim" # aim, strike, result
var phase_t: float = 0.0
var power_phase: float = 0.0
var acc_phase: float = 1.7
var broken: int = 0
var last_power: float = 0.0
var last_acc: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var splinters: Array = []
var belt: String = "White"

func config() -> Dictionary:
	return {
		"title": "Karate Board Breaker",
		"tagline": "Time both needles, chop clean through the stack!",
		"howto": "Two needles sweep back and forth. Tap STRIKE (tap the boards, or press SPACE) when the POWER needle is in the green and the ACCURACY needle is dead centre.\n\nPower decides how many boards you smash; accuracy decides whether the chop lands clean. A perfect centre hit breaks the whole stack and builds your combo for bonus points. Miss the zones and boards survive — you only get 3 attempts per stack.\n\nBreak 5 stacks to earn your belt. Each level adds more boards, tougher materials (pine, oak, bamboo, brick!), faster needles and a narrower sweet spot. Hiyah!",
		"seed": 11434, "sfx_base": 392.0,
		"music_notes": [293.7, 349.2, 440.0, 349.2, 261.6, 392.0],
		"palette": {"bg_top": Color("#3a1c10"), "bg_bottom": Color("#5a2e18"), "accent": Color("#ff7043"), "accent2": Color("#ffe27a"), "panel": Color("#40200f")},
		"over_demo": "The boards won this round — breathe, focus, chop again!",
	}

func _material_for(stack: int) -> String:
	var mats := ["Pine", "Oak", "Bamboo", "Teak", "Brick"]
	return mats[clampi(stack + level - 1, 0, 4)]

func _belt_for() -> String:
	var belts := ["White", "Yellow", "Orange", "Green", "Blue", "Brown", "Black"]
	return belts[clampi(level - 1, 0, 6)]

func game_start() -> void:
	stacks_done = 0
	stacks_needed = 5
	combo = 0
	best_combo = 0
	belt = _belt_for()
	_setup_stack()
	set_hint("Tap STRIKE when both needles hit the green!")

func _setup_stack() -> void:
	boards = clampi(2 + level + stacks_done / 2, 2, 8)
	board_material = _material_for(stacks_done)
	attempts_left = 3
	broken = 0
	phase = "aim"
	splinters.clear()
	msg = board_material.to_upper() + " x " + str(boards)
	msg_t = 1.2

func _power() -> float:
	return 0.5 + 0.5 * sin(power_phase)

func _acc() -> float:
	return 0.5 + 0.5 * sin(acc_phase)

func _sweet() -> float:
	return clampf(0.16 - level * 0.012, 0.08, 0.16)

func _strike() -> void:
	if phase != "aim":
		return
	phase = "strike"
	phase_t = 0.55
	last_power = _power()
	last_acc = _acc()
	attempts_left -= 1
	play_sfx("shoot", 1.1)

func _resolve_strike() -> void:
	var acc_err := absf(last_acc - 0.5) * 2.0 # 0 perfect, 1 edge
	var power_ok := last_power > 0.62
	var perfect := acc_err < _sweet() * 2.0 and last_power > 0.80
	if not power_ok or acc_err > 0.72:
		combo = 0
		broken = 0
		msg = "TOO WEAK!" if not power_ok else "OFF CENTRE!"
		msg_t = 1.2
		play_sfx("hit", 0.7)
		add_shake(6.0)
		floater(Vector2(W * 0.5, H * 0.34), "OUCH!", Color("#ff8a8a"))
	else:
		var frac := clampf((last_power - 0.55) / 0.45, 0.15, 1.0) * (1.0 - acc_err * 0.55)
		broken = boards if perfect else clampi(int(round(float(boards) * frac)), 1, boards)
		combo = combo + 1 if perfect or broken == boards else 0
		best_combo = maxi(best_combo, combo)
		var pts := broken * 60 + combo * 50 + (150 if perfect else 0)
		add_score(pts)
		msg = ("PERFECT CHOP! +" if perfect else "SMASHED " + str(broken) + "/" + str(boards) + "  +") + str(pts)
		msg_t = 1.3
		play_sfx("explode" if broken >= 3 else "hit", 1.15)
		if perfect:
			play_sfx("match")
		add_shake(5.0 + broken * 1.6)
		for i in broken * 9:
			splinters.append({"p": Vector2(W * 0.5 + rng.randf_range(-190.0, 190.0) * S, H * 0.47 + rng.randf_range(-30.0, 30.0) * S), "v": Vector2(rng.randf_range(-320.0, 320.0), rng.randf_range(-420.0, -60.0)) * S, "a": rng.randf_range(0.0, TAU), "va": rng.randf_range(-9.0, 9.0), "t": 0.0})
		burst(Vector2(W * 0.5, H * 0.47), col("accent2"), 20, 340.0)
	phase = "result"
	phase_t = 1.25

func game_update(delta: float) -> void:
	msg_t = maxf(0.0, msg_t - delta)
	for sp in splinters:
		sp["t"] = float(sp["t"]) + delta
		sp["v"] = Vector2(sp["v"]) + Vector2(0, 1150.0 * S) * delta
		sp["p"] = Vector2(sp["p"]) + Vector2(sp["v"]) * delta
		sp["a"] = float(sp["a"]) + float(sp["va"]) * delta
	splinters = splinters.filter(func(sp): return float(sp["t"]) < 1.6)
	if phase == "aim":
		power_phase += delta * (2.5 + level * 0.38 + stacks_done * 0.16)
		acc_phase += delta * (3.6 + level * 0.5 + stacks_done * 0.2)
	elif phase == "strike":
		phase_t -= delta
		if phase_t <= 0.0:
			_resolve_strike()
	elif phase == "result":
		phase_t -= delta
		if phase_t <= 0.0:
			if broken >= boards:
				stacks_done += 1
				if stacks_done >= stacks_needed:
					add_score(500)
					finish_game(true, "All 5 stacks broken — " + belt + " belt earned! Best combo x" + str(best_combo) + ". Level " + str(level + 1) + " stacks tougher board_material.", "BELT EARNED!")
				else:
					_setup_stack()
			elif attempts_left <= 0:
				finish_game(false, "Out of attempts on the " + board_material + " stack (" + str(stacks_done) + "/5 stacks broken). Centre the accuracy needle and strike at full power!")
			else:
				boards = maxi(1, boards - broken)
				broken = 0
				phase = "aim"
				msg = str(boards) + " LEFT — " + str(attempts_left) + " ATTEMPTS"
				msg_t = 1.1

func game_press(_pos: Vector2) -> void:
	_strike()

func game_button(id: String) -> bool:
	if id == "strike":
		_strike()
		return true
	return false

func game_key(k: int, pressed: bool) -> void:
	if pressed and (k == KEY_SPACE or k == KEY_ENTER):
		_strike()

func setup_demo() -> void:
	score = 1380
	stacks_done = 2
	boards = 5
	board_material = "Bamboo"
	attempts_left = 2
	combo = 2
	best_combo = 3
	belt = _belt_for()
	phase = "aim"
	power_phase = 1.25 # near full power
	acc_phase = 1.45 # near centre
	broken = 0
	msg = ""
	msg_t = 0.0
	splinters.clear()
	for i in 12:
		splinters.append({"p": Vector2(W * (0.3 + 0.04 * i), H * (0.42 + 0.012 * (i % 4))), "v": Vector2.ZERO, "a": float(i) * 0.7, "va": 0.0, "t": 0.4})

func _board_color() -> Color:
	match board_material:
		"Oak":
			return Color("#a9743f")
		"Bamboo":
			return Color("#c9d66b")
		"Teak":
			return Color("#7a4a26")
		"Brick":
			return Color("#b5502f")
		_:
			return Color("#e3c07e")

func _draw_board(rect: Rect2, split: float) -> void:
	var c := _board_color()
	if split > 0.0:
		var drop := split * split * 190.0 * S
		var gap := split * 46.0 * S
		rr(Rect2(rect.position + Vector2(-gap, drop), Vector2(rect.size.x * 0.48, rect.size.y)), c.darkened(0.08), 7.0 * S, Color(0, 0, 0, 0.3), 2)
		rr(Rect2(rect.position + Vector2(rect.size.x * 0.52 + gap, drop * 1.15), Vector2(rect.size.x * 0.48, rect.size.y)), c, 7.0 * S, Color(0, 0, 0, 0.3), 2)
		return
	rr(rect, c, 7.0 * S, Color(0, 0, 0, 0.35), 2)
	rr(Rect2(rect.position + Vector2(6, 4) * S, Vector2(rect.size.x - 12.0 * S, rect.size.y * 0.34)), Color(1, 1, 1, 0.20), 5.0 * S)
	if board_material == "Brick":
		for i in 5:
			var bx := rect.position.x + rect.size.x * float(i) / 5.0
			draw_line(Vector2(bx, rect.position.y + 3.0 * S), Vector2(bx, rect.position.y + rect.size.y - 3.0 * S), Color(0, 0, 0, 0.28), 3.0 * S)
	elif board_material == "Bamboo":
		for i in 6:
			var bx2 := rect.position.x + rect.size.x * (float(i) + 0.5) / 6.0
			rr(Rect2(bx2 - 5.0 * S, rect.position.y + 2.0 * S, 10.0 * S, rect.size.y - 4.0 * S), Color(0.35, 0.5, 0.15, 0.55), 4.0 * S)
	else:
		var gr := RandomNumberGenerator.new()
		gr.seed = int(rect.position.y)
		for i in 4:
			var gy := rect.position.y + rect.size.y * (0.25 + 0.18 * float(i))
			draw_line(Vector2(rect.position.x + 14.0 * S, gy), Vector2(rect.position.x + rect.size.x - 14.0 * S, gy + gr.randf_range(-3.0, 3.0) * S), Color(0, 0, 0, 0.16), 3.0 * S)

func _needle_bar(rect: Rect2, value: float, label: String, green_from: float, green_to: float, sweet_half: float) -> void:
	text_left(label, Vector2(rect.position.x, rect.position.y - 24.0 * S), 26.0 * S, Color.WHITE)
	rr(rect, Color(0, 0, 0, 0.45), rect.size.y / 2.0, Color(1, 1, 1, 0.4), 2)
	# red / amber / green zones
	rr(Rect2(rect.position + Vector2(rect.size.x * green_from, 3.0 * S), Vector2(rect.size.x * (green_to - green_from), rect.size.y - 6.0 * S)), Color("#2ee66b"), 8.0 * S)
	rr(Rect2(rect.position + Vector2(rect.size.x * (0.5 - sweet_half), 3.0 * S), Vector2(rect.size.x * sweet_half * 2.0, rect.size.y - 6.0 * S)), col("accent2"), 8.0 * S)
	var nx := rect.position.x + rect.size.x * value
	draw_line(Vector2(nx, rect.position.y - 12.0 * S), Vector2(nx, rect.position.y + rect.size.y + 12.0 * S), Color.WHITE, 7.0 * S)
	draw_circle(Vector2(nx, rect.position.y - 16.0 * S), 11.0 * S, col("accent"))
	draw_circle(Vector2(nx, rect.position.y - 16.0 * S), 5.0 * S, Color.WHITE)

func _draw_karateka() -> void:
	# stylised figure standing left of the stack, chopping arm animated
	var base := H * 0.615
	var x := W * 0.20
	draw_circle(Vector2(x, base + 8.0 * S), 46.0 * S, Color(0, 0, 0, 0.25))
	# gi trousers + stance
	draw_line(Vector2(x, base - 118.0 * S), Vector2(x - 52.0 * S, base - 4.0 * S), Color.WHITE, 26.0 * S)
	draw_line(Vector2(x, base - 118.0 * S), Vector2(x + 58.0 * S, base - 4.0 * S), Color("#eef1f4"), 26.0 * S)
	draw_circle(Vector2(x - 56.0 * S, base - 2.0 * S), 12.0 * S, Color("#f2c49b"))
	draw_circle(Vector2(x + 62.0 * S, base - 2.0 * S), 12.0 * S, Color("#f2c49b"))
	# gi top + belt
	rr(Rect2(x - 40.0 * S, base - 238.0 * S, 80.0 * S, 128.0 * S), Color.WHITE, 20.0 * S)
	var lapel := PackedVector2Array([Vector2(x - 38.0 * S, base - 238.0 * S), Vector2(x + 6.0 * S, base - 238.0 * S), Vector2(x - 14.0 * S, base - 150.0 * S)])
	draw_colored_polygon(lapel, Color("#dfe5ea"))
	var belt_col := col("accent") if belt != "Black" else Color("#22262e")
	rr(Rect2(x - 42.0 * S, base - 140.0 * S, 84.0 * S, 20.0 * S), belt_col, 8.0 * S)
	draw_line(Vector2(x + 18.0 * S, base - 122.0 * S), Vector2(x + 30.0 * S, base - 76.0 * S), belt_col, 11.0 * S)
	draw_line(Vector2(x + 34.0 * S, base - 122.0 * S), Vector2(x + 52.0 * S, base - 82.0 * S), belt_col, 11.0 * S)
	# head + headband
	var head := Vector2(x, base - 272.0 * S)
	draw_circle(head, 32.0 * S, Color("#f2c49b"))
	draw_arc(head, 33.0 * S, PI, TAU, 20, Color("#22262e"), 16.0 * S)
	rr(Rect2(head + Vector2(-34, -18) * S, Vector2(68, 15) * S), col("accent"), 7.0 * S)
	draw_line(head + Vector2(-32, -10) * S, head + Vector2(-58, 22) * S + Vector2(sin(time * 5.0) * 6.0 * S, 0), col("accent"), 9.0 * S)
	draw_circle(head + Vector2(13, 4) * S, 4.5 * S, Color("#263238"))
	draw_line(head + Vector2(4, -6) * S, head + Vector2(22, -2) * S, Color("#263238"), 5.0 * S)
	# guard arm
	draw_line(Vector2(x - 30.0 * S, base - 216.0 * S), Vector2(x - 66.0 * S, base - 168.0 * S), Color.WHITE, 22.0 * S)
	draw_circle(Vector2(x - 68.0 * S, base - 164.0 * S), 14.0 * S, Color("#f2c49b"))
	# chopping arm: raised while aiming, slams down on strike
	var shoulder := Vector2(x + 34.0 * S, base - 220.0 * S)
	var hand := Vector2(x + 96.0 * S, base - 330.0 * S)
	if phase == "strike":
		var t := 1.0 - phase_t / 0.55
		hand = hand.lerp(Vector2(W * 0.5, H * 0.455), clampf(t * 1.6, 0.0, 1.0))
	elif phase == "result":
		hand = Vector2(W * 0.5, H * 0.455)
	draw_line(shoulder, hand, Color.WHITE, 24.0 * S)
	# knife-hand
	var hd := (hand - shoulder).normalized()
	draw_line(hand, hand + hd * 40.0 * S, Color("#f2c49b"), 16.0 * S)
	draw_circle(hand, 15.0 * S, Color("#f2c49b"))
	if phase == "aim":
		for i in 3:
			var ay := hand.y - (26.0 + float(i) * 20.0) * S
			draw_line(Vector2(hand.x - 18.0 * S, ay), Vector2(hand.x + 18.0 * S, ay), Color(1, 1, 1, 0.45 - float(i) * 0.12), 5.0 * S)

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#5a2e18"))
	# dojo sun disc
	draw_circle(c + Vector2(0, -r * 0.18), r * 0.62, Color("#e63946"))
	draw_circle(c + Vector2(0, -r * 0.18), r * 0.52, Color("#f2543a"))
	# split boards
	for i in 3:
		var by := c.y + r * (0.08 + float(i) * 0.30)
		var drop := float(i) * r * 0.05
		rr(Rect2(c + Vector2(-r * 1.0, by + drop), Vector2(r * 0.92, r * 0.22)), Color("#e3c07e"), r * 0.05, Color(0, 0, 0, 0.3), 2)
		rr(Rect2(c + Vector2(r * 0.10, by + drop * 1.6), Vector2(r * 0.92, r * 0.22)), Color("#d9b26a"), r * 0.05, Color(0, 0, 0, 0.3), 2)
		for gx in [-0.7, -0.35, 0.4, 0.72]:
			draw_line(c + Vector2(gx * r, by + r * 0.11 + drop), c + Vector2(gx * r + r * 0.22, by + r * 0.11 + drop), Color(0, 0, 0, 0.18), r * 0.035)
	# chopping hand from top
	var hand := c + Vector2(r * 0.06, -r * 0.34)
	draw_line(c + Vector2(-r * 0.52, -r * 1.05), hand, Color.WHITE, r * 0.30)
	draw_line(hand, hand + Vector2(r * 0.30, r * 0.42), Color("#f2c49b"), r * 0.20)
	draw_circle(hand, r * 0.19, Color("#f2c49b"))
	for i in 6:
		var a := -0.4 + float(i) * 0.55
		draw_line(c + Vector2(cos(a), sin(a)) * r * 0.22, c + Vector2(cos(a), sin(a)) * r * 0.40, col("accent2"), r * 0.06)
	# belt knot
	rr(Rect2(c + Vector2(-r * 0.55, r * 0.94), Vector2(r * 1.1, r * 0.18)), col("accent"), r * 0.07)
	draw_circle(c + Vector2(0, r * 1.03), r * 0.13, col("accent").darkened(0.2))

func game_draw() -> void:
	# dojo: wall panels, sun disc, tatami floor
	rr(Rect2(0, H * 0.10, W, H * 0.52), Color("#7a4a2b"), 0)
	for i in 6:
		draw_line(Vector2(W * float(i) / 5.0, H * 0.10), Vector2(W * float(i) / 5.0, H * 0.62), Color(0, 0, 0, 0.20), 5.0 * S)
	draw_line(Vector2(0, H * 0.36), Vector2(W, H * 0.36), Color(0, 0, 0, 0.20), 5.0 * S)
	draw_circle(Vector2(W * 0.72, H * 0.24), 86.0 * S, Color("#e63946"))
	draw_circle(Vector2(W * 0.72, H * 0.24), 70.0 * S, Color("#f2543a"))
	rr(Rect2(0, H * 0.615, W, H * 0.385), Color("#c9b458"), 0)
	for i in 4:
		var tx := W * float(i) / 4.0
		rr(Rect2(tx + 4.0 * S, H * 0.625, W / 4.0 - 8.0 * S, H * 0.16), Color("#d6c268") if i % 2 == 0 else Color("#bfa94e"), 8.0 * S, Color("#5a6b35"), 3)
	# board stands
	var stack_cx := W * 0.56
	var board_w := W * 0.62
	var board_h := 34.0 * S
	var stack_top := H * 0.47 - float(boards) * board_h * 0.5
	for sx in [-0.42, 0.42]:
		var px: float = stack_cx + sx * board_w
		rr(Rect2(px - 17.0 * S, stack_top + float(boards) * board_h, 34.0 * S, H * 0.615 - stack_top - float(boards) * board_h), Color("#5a3a1a"), 7.0 * S)
		rr(Rect2(px - 52.0 * S, H * 0.60, 104.0 * S, 18.0 * S), Color("#4a2e12"), 7.0 * S)
	# boards (top 'broken' ones split away in result phase)
	var split := 0.0
	if phase == "result":
		split = clampf(1.25 - phase_t, 0.0, 1.0)
	for i in boards:
		var by := stack_top + float(i) * (board_h + 5.0 * S)
		var is_broken := phase == "result" and i < broken
		_draw_board(Rect2(stack_cx - board_w / 2.0, by, board_w, board_h), split if is_broken else 0.0)
	# centre aim line
	if phase == "aim":
		draw_line(Vector2(stack_cx, stack_top - 44.0 * S), Vector2(stack_cx, stack_top + float(boards) * (board_h + 5.0 * S) + 16.0 * S), Color(col("accent2"), 0.55 + 0.3 * sin(time * 6.0)), 4.0 * S)
	_draw_karateka()
	# splinters
	for sp in splinters:
		var p: Vector2 = sp["p"]
		var a: float = sp["a"]
		draw_line(p - Vector2(cos(a), sin(a)) * 20.0 * S, p + Vector2(cos(a), sin(a)) * 20.0 * S, Color("#e3c07e"), 8.0 * S)
	# needles
	var bar_w := W - 2.0 * margin() - 40.0 * S
	_needle_bar(Rect2(margin() + 20.0 * S, H * 0.695, bar_w, 34.0 * S), _power(), "POWER", 0.62, 1.0, 0.10)
	_needle_bar(Rect2(margin() + 20.0 * S, H * 0.775, bar_w, 34.0 * S), _acc(), "ACCURACY — centre it!", 0.5 - _sweet() * 2.2, 0.5 + _sweet() * 2.2, _sweet())
	# status chips
	chip(Rect2(margin(), top_y() + 62.0 * S, 250.0 * S, 48.0 * S), "STACK " + str(mini(stacks_done + 1, stacks_needed)) + " / " + str(stacks_needed), 24.0)
	chip(Rect2(W - margin() - 250.0 * S, top_y() + 62.0 * S, 250.0 * S, 48.0 * S), belt.to_upper() + " BELT LV" + str(level), 24.0)
	for i in 3:
		var pip := Vector2(W * 0.5 + (float(i) - 1.0) * 52.0 * S, top_y() + 86.0 * S)
		draw_circle(pip, 17.0 * S, col("accent2") if i < attempts_left else Color(0, 0, 0, 0.4))
		draw_circle(pip, 17.0 * S, Color(0, 0, 0, 0))
		draw_arc(pip, 17.0 * S, 0, TAU, 22, Color.WHITE, 3.0 * S)
	text_center("ATTEMPTS", Vector2(W * 0.5, top_y() + 128.0 * S), 21.0 * S, Color(1, 1, 1, 0.85), 220.0 * S)
	if combo >= 2:
		chip(Rect2(W * 0.5 - 105.0 * S, H * 0.155, 210.0 * S, 44.0 * S), "COMBO x" + str(combo), 24.0)
	if msg_t > 0.0:
		text_center(msg, Vector2(W * 0.5, H * 0.335), 44.0 * S, col("accent2"), W - 90.0 * S)
	if state == State.PLAY:
		hud("SCORE  " + str(score), board_material.to_upper() + " x" + str(boards))
		add_button("strike", Rect2(W * 0.5 - 170.0 * S, bottom_y() - 88.0 * S, 340.0 * S, 76.0 * S), "STRIKE!", col("accent"), Color.WHITE, 42.0)
	else:
		chip(Rect2(margin(), top_y(), 232.0 * S, 54.0 * S), "SCORE  " + str(score), 26.0)
