extends "res://scripts/framework.gd"
# Bingo Night Hall — the caller draws balls, you daub your card, shout BINGO!

var card: Array = [] # 25 numbers, row-major; centre (12) is FREE = 0
var marked: Array = [] # 25 bools
var called: Array = [] # numbers in call order
var call_pool: Array = []
var call_timer: float = 0.0
var call_interval: float = 4.5
var strikes: int = 0
var bingo_lock: float = 0.0
var grace_timer: float = -1.0
var total_score: int = 0
var pattern_name: String = "Any line"
var last_ball_pop: float = 0.0

const LETTERS := ["B", "I", "N", "G", "O"]
const COL_COLORS := [Color("#ff6b6b"), Color("#ffa94d"), Color("#ffd43b"), Color("#69db7c"), Color("#4dabf7")]

func config() -> Dictionary:
	return {
		"title": "Bingo Night Hall",
		"tagline": "Eyes down! Daub your numbers and shout BINGO!",
		"howto": "The caller draws a new ball every few seconds. Tap a number on your card to daub it — but only numbers that have been called will stick!\n\nComplete the goal pattern (shown at the top), then press the big BINGO button before the balls run out. A false BINGO earns a strike — three strikes and you're out.\n\nHigher levels call faster and change the pattern: lines, four corners, then a full house! Keyboard: B = BINGO.",
		"seed": 2904, "sfx_base": 587.3,
		"music_notes": [587.3, 659.3, 784.0, 880.0, 784.0, 659.3],
		"palette": {"bg_top": Color("#3d0c4e"), "bg_bottom": Color("#6d1b7b"), "accent": Color("#ffd43b"), "accent2": Color("#ff6b9d"), "panel": Color("#4e1466")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	for i in 5:
		var bc := c + Vector2((i - 2) * r * 0.42, sin(float(i) * 1.4) * r * 0.3)
		_draw_ball(bc, r * 0.34, [7, 22, 38, 51, 69][i])
	text_center("BINGO", c + Vector2(0, r * 0.78), r * 0.5, col("accent"), r * 2.2)

func _pattern_for_level() -> String:
	if level >= 6:
		return "Full house"
	if level >= 4:
		return "Four corners"
	return "Any line"

func game_start() -> void:
	if level == 1:
		total_score = 0
	card.clear()
	marked.clear()
	# columns B 1-15, I 16-30, N 31-45, G 46-60, O 61-75
	var columns: Array = []
	for col in 5:
		var nums: Array = []
		for n in range(col * 15 + 1, col * 15 + 16):
			nums.append(n)
		nums.shuffle()
		columns.append(nums.slice(0, 5))
	for row in 5:
		for col in 5:
			if row == 2 and col == 2:
				card.append(0)
				marked.append(true)
			else:
				card.append(columns[col][row])
				marked.append(false)
	call_pool.clear()
	for n in range(1, 76):
		call_pool.append(n)
	call_pool.shuffle()
	called.clear()
	call_interval = maxf(2.1, 4.6 - float(level - 1) * 0.45)
	call_timer = 1.2
	strikes = 0
	bingo_lock = 0.0
	grace_timer = -1.0
	pattern_name = _pattern_for_level()
	score = total_score
	set_hint("Goal: " + pattern_name + " — tap called numbers to daub them")

func setup_demo() -> void:
	total_score = 320
	score = 320
	# Call 20 balls and daub every match so the card looks mid-game.
	for i in 20:
		if call_pool.size() > 0:
			called.append(call_pool.pop_back())
	for i in 25:
		if int(card[i]) != 0 and int(card[i]) in called:
			marked[i] = true
	last_ball_pop = 0.4

func _letter_for(n: int) -> String:
	return LETTERS[clampi((n - 1) / 15, 0, 4)]

func _ball_color(n: int) -> Color:
	return COL_COLORS[clampi((n - 1) / 15, 0, 4)]

func _call_next() -> void:
	if call_pool.is_empty():
		if grace_timer < 0.0:
			grace_timer = 8.0
			set_hint("Last ball called! Press BINGO if you have it")
		return
	var n: int = call_pool.pop_back()
	called.append(n)
	last_ball_pop = 1.0
	play_sfx("pop", 1.1)
	if n in card:
		play_sfx("coin", 1.2)
		set_hint(_letter_for(n) + " " + str(n) + " — that's on your card!")
	if call_pool.is_empty() and grace_timer < 0.0:
		grace_timer = 8.0

func game_update(delta: float) -> void:
	if last_ball_pop > 0.0:
		last_ball_pop = maxf(0.0, last_ball_pop - delta * 2.2)
	if bingo_lock > 0.0:
		bingo_lock -= delta
	if grace_timer > 0.0:
		grace_timer -= delta
		if grace_timer <= 0.0:
			finish_game(false, "All 75 balls called and no BINGO claimed. The hall goes quiet... this time.", "No Bingo")
			return
	call_timer -= delta
	if call_timer <= 0.0:
		call_timer = call_interval
		_call_next()

func _pattern_complete() -> bool:
	if pattern_name == "Full house":
		for i in 25:
			if not bool(marked[i]):
				return false
		return true
	if pattern_name == "Four corners":
		return bool(marked[0]) and bool(marked[4]) and bool(marked[20]) and bool(marked[24])
	# any line: rows, cols, diagonals
	for row in 5:
		var ok := true
		for col in 5:
			if not bool(marked[row * 5 + col]):
				ok = false
		if ok:
			return true
	for col in 5:
		var ok := true
		for row in 5:
			if not bool(marked[row * 5 + col]):
				ok = false
		if ok:
			return true
	var diag1 := true
	var diag2 := true
	for i in 5:
		if not bool(marked[i * 5 + i]):
			diag1 = false
		if not bool(marked[i * 5 + (4 - i)]):
			diag2 = false
	return diag1 or diag2

func _shout_bingo() -> void:
	if bingo_lock > 0.0:
		return
	if _pattern_complete():
		var bonus := 400 + call_pool.size() * 15 + (3 - strikes) * 100
		total_score += bonus
		score = total_score
		play_sfx("win", 1.15)
		for i in 6:
			burst(Vector2(W * (0.15 + 0.14 * i), H * 0.3), COL_COLORS[i % 5], 18, 320.0)
		finish_game(true, pattern_name + " complete with " + str(call_pool.size()) + " balls to spare! The hall erupts!", "BINGO!")
	else:
		strikes += 1
		bingo_lock = 4.0
		add_shake(10.0)
		play_sfx("hit", 0.75)
		if strikes >= 3:
			finish_game(false, "Three false BINGOs! The caller shakes her head. Check your pattern: " + pattern_name + ".", "False Bingo!")
		else:
			set_hint("Not yet! Strike " + str(strikes) + " of 3 — goal is " + pattern_name)

func card_rect() -> Rect2:
	var size := minf(W - 2.0 * margin(), 640.0 * S)
	return Rect2(W / 2.0 - size / 2.0, top_y() + 410.0 * S, size, size)

func game_press(pos: Vector2) -> void:
	var cr := card_rect()
	if not cr.has_point(pos):
		return
	var cell := cr.size.x / 5.0
	var col := clampi(int((pos.x - cr.position.x) / cell), 0, 4)
	var row := clampi(int((pos.y - cr.position.y) / cell), 0, 4)
	var idx := row * 5 + col
	var n := int(card[idx])
	if n == 0:
		play_sfx("pop", 1.3)
		return
	if bool(marked[idx]):
		play_sfx("click", 0.9)
		return
	if n in called:
		marked[idx] = true
		total_score += 10
		score = total_score
		play_sfx("match", 1.2)
		var c := cr.position + Vector2((col + 0.5) * cell, (row + 0.5) * cell)
		burst(c, _ball_color(n), 10, 180.0)
		floater(c + Vector2(0, -cell * 0.4), "+10", col("accent"))
		if _pattern_complete():
			set_hint("Pattern complete — press BINGO!")
			play_sfx("coin", 1.4)
	else:
		add_shake(4.0)
		play_sfx("hit", 0.85)
		set_hint(str(n) + " hasn't been called yet")

func game_button(id: String) -> bool:
	if id == "bingo":
		_shout_bingo()
		return true
	return false

func game_key(keycode: int, pressed: bool) -> void:
	if pressed and (keycode == KEY_B or keycode == KEY_SPACE):
		_shout_bingo()

# ---------- drawing ----------
func _draw_ball(c: Vector2, r: float, n: int) -> void:
	draw_circle(c + Vector2(0, r * 0.14), r, Color(0, 0, 0, 0.3))
	draw_circle(c, r, _ball_color(n))
	draw_circle(c + Vector2(-r * 0.32, -r * 0.36), r * 0.3, Color(1, 1, 1, 0.45))
	draw_circle(c, r * 0.62, Color.WHITE)
	text_center(str(n), c, r * 0.72, Color("#2b2430"), r * 1.3)
	text_center(_letter_for(n), c + Vector2(0, -r * 0.82), r * 0.42, Color.WHITE, r * 1.2)

func game_draw() -> void:
	# hall marquee lights
	for i in 12:
		var x := W * (float(i) + 0.5) / 12.0
		var on := int(time * 2.4 + float(i)) % 2 == 0
		draw_circle(Vector2(x, top_y() + 66.0 * S), 9.0 * S, col("accent") if on else Color(1, 1, 1, 0.25))
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	chip(Rect2(margin(), top_y() + 84.0 * S, 330.0 * S, 54.0 * S), "GOAL: " + pattern_name.to_upper(), 25.0)
	chip(Rect2(W - margin() - 300.0 * S, top_y() + 84.0 * S, 300.0 * S, 54.0 * S), "BALLS LEFT  " + str(call_pool.size()), 25.0)
	# strikes
	for i in 3:
		var c := Vector2(W / 2.0 - 52.0 * S + i * 52.0 * S, top_y() + 111.0 * S)
		draw_circle(c, 19.0 * S, Color("#ff4757") if i < strikes else Color(1, 1, 1, 0.18))
		if i < strikes:
			text_center("X", c, 26.0 * S, Color.WHITE, 40.0 * S)
	# ball machine cage (left) + current ball (centre) + caller progress
	var machine_c := Vector2(margin() + 92.0 * S, top_y() + 252.0 * S)
	draw_circle(machine_c, 88.0 * S, Color(1, 1, 1, 0.1))
	draw_arc(machine_c, 88.0 * S, 0, TAU, 48, Color(col("accent"), 0.8), 5.0 * S)
	for i in 7:
		var a := time * 0.9 + float(i) * TAU / 7.0
		var p := machine_c + Vector2(cos(a), sin(a) * 0.72 + 0.18) * 58.0 * S
		var n := 1 + ((i * 11 + called.size() * 7) % 75)
		_draw_ball(p, 21.0 * S, n)
	rr(Rect2(machine_c + Vector2(-52.0, 82.0) * S, Vector2(104.0, 26.0) * S), Color("#2b2430"), 10.0 * S)
	if called.size() > 0:
		var pop := 1.0 + 0.22 * last_ball_pop
		_draw_ball(Vector2(W / 2.0, top_y() + 252.0 * S), 74.0 * S * pop, int(called[called.size() - 1]))
		text_center("NOW CALLING", Vector2(W / 2.0, top_y() + 164.0 * S), 24.0 * S, Color(1, 1, 1, 0.8), 320.0 * S)
	else:
		text_center("First ball coming...", Vector2(W / 2.0, top_y() + 252.0 * S), 30.0 * S, Color.WHITE, 420.0 * S)
	# recent balls row (right of machine, under current)
	var recent := called.slice(maxi(0, called.size() - 6), maxi(0, called.size() - 1))
	for i in recent.size():
		var p := Vector2(W - margin() - 44.0 * S - float(recent.size() - 1 - i) * 76.0 * S, top_y() + 252.0 * S)
		_draw_ball(p, 33.0 * S, int(recent[i]))
	if recent.size() > 0:
		text_center("RECENT", Vector2(W - margin() - 44.0 * S - float(recent.size() - 1) * 38.0 * S, top_y() + 196.0 * S), 20.0 * S, Color(1, 1, 1, 0.7), 300.0 * S)
	# call timer bar
	var frac := clampf(1.0 - call_timer / call_interval, 0.0, 1.0)
	var bar := Rect2(margin(), top_y() + 338.0 * S, W - 2.0 * margin(), 14.0 * S)
	rr(bar, Color(0, 0, 0, 0.35), 7.0 * S)
	rr(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), col("accent2"), 7.0 * S)
	# card
	var cr := card_rect()
	var cell := cr.size.x / 5.0
	rr(cr.grow(12.0 * S), Color("#fff8ec"), 22.0 * S, col("accent"), 3)
	for col in 5:
		var hdr := Rect2(cr.position + Vector2(col * cell, -64.0 * S), Vector2(cell, 56.0 * S))
		rr(hdr.grow(-4.0 * S), COL_COLORS[col], 14.0 * S)
		text_center(LETTERS[col], hdr.get_center(), 40.0 * S, Color.WHITE, cell)
	for row in 5:
		for col in 5:
			var idx := row * 5 + col
			var rect := Rect2(cr.position + Vector2(col * cell, row * cell), Vector2(cell, cell)).grow(-4.0 * S)
			var n := int(card[idx])
			var is_marked := bool(marked[idx])
			var bg := Color("#ffe9f3") if is_marked else Color.WHITE
			rr(rect, bg, 16.0 * S, COL_COLORS[col] if is_marked else Color(0, 0, 0, 0.14), 3 if is_marked else 2)
			if n == 0:
				draw_circle(rect.get_center(), cell * 0.34, col("accent2"))
				text_center("FREE", rect.get_center(), 27.0 * S, Color.WHITE, cell)
			else:
				var called_hint := n in called and not is_marked
				text_center(str(n), rect.get_center(), 46.0 * S, Color("#2b2430"), cell)
				if called_hint:
					var pulse := 0.5 + 0.4 * sin(time * 6.0)
					draw_arc(rect.get_center(), cell * 0.4, 0, TAU, 36, Color(col("accent2"), pulse), 5.0 * S)
				if is_marked:
					# dauber splodge
					draw_circle(rect.get_center(), cell * 0.37, Color(COL_COLORS[col], 0.45))
					draw_circle(rect.get_center() + Vector2(-cell * 0.1, -cell * 0.12), cell * 0.16, Color(1, 1, 1, 0.35))
					text_center(str(n), rect.get_center(), 46.0 * S, Color("#2b2430"), cell)
	# BINGO button
	var ready := _pattern_complete()
	var bw := minf(460.0 * S, W - 2.0 * margin())
	var by := cr.end.y + 34.0 * S
	var btn_col := Color("#2ee66b") if ready else col("accent2")
	if bingo_lock > 0.0:
		btn_col = Color(1, 1, 1, 0.25)
	var pulse2 := 1.0 + (0.03 * sin(time * 7.0) if ready else 0.0)
	add_button("bingo", Rect2(W / 2.0 - bw * pulse2 / 2.0, by, bw * pulse2, 92.0 * S), "BINGO!" if bingo_lock <= 0.0 else "LOCKED " + str(int(ceil(bingo_lock))), btn_col, Color.WHITE, 46.0)
	text_center("Called: " + str(called.size()) + " of 75", Vector2(W / 2.0, by + 126.0 * S), 25.0 * S, Color(1, 1, 1, 0.8), 400.0 * S)
