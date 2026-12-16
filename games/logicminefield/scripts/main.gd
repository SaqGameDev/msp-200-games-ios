extends "res://scripts/framework.gd"
# Logic Minefield — reveal tiles, read number clues, flag every mine.

var cols: int = 8
var rows: int = 10
var mine_total: int = 10
var mines: Array = [] # bool per cell
var revealed: Array = []
var flagged: Array = []
var counts: Array = []
var placed: bool = false
var flag_mode: bool = false
var finished: bool = false
var end_timer: float = -1.0
var end_won: bool = false
var elapsed: float = 0.0
var revealed_count: int = 0
var flag_count: int = 0
var total_score: int = 0
var exploded_idx: int = -1
var last_tap_idx: int = -1

const NUM_COLORS := [Color("#2e7cd6"), Color("#2e9e4f"), Color("#e63946"), Color("#7b2d8b"),
	Color("#e07b00"), Color("#00838f"), Color("#37474f"), Color("#8d6e63")]

func config() -> Dictionary:
	return {
		"title": "Logic Minefield",
		"tagline": "Read the clues. Flag the mines. Trust your logic!",
		"howto": "Tap a tile to reveal it. A number tells you exactly how many mines touch that tile, counting diagonals. Empty tiles open up whole safe areas.\n\nSwitch to FLAG mode (or press F) and tap tiles you believe hide mines. You win by revealing every safe tile, or by flagging every mine with no wrong flags. Tap a revealed number whose flags already match it to clear its other neighbours.\n\nYour first tap is always safe. Reveal a mine and the field blows! Grids and mine counts grow every level.",
		"seed": 3202, "sfx_base": 440.0,
		"music_notes": [440.0, 523.3, 659.3, 587.3, 523.3, 392.0],
		"palette": {"bg_top": Color("#1d3557"), "bg_bottom": Color("#2a6f4e"), "accent": Color("#ffb703"), "accent2": Color("#ff4757"), "panel": Color("#22334d")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	# little field of tiles with a mine and a flag
	var ts := r * 0.62
	for gy in 3:
		for gx in 3:
			var p := c + Vector2((float(gx) - 1.0) * ts, (float(gy) - 1.0) * ts)
			var tile_col := Color("#3f9e5f") if (gx + gy) % 2 == 0 else Color("#35854f")
			if gx == 1 and gy == 1:
				tile_col = Color("#e8dcc0")
			rr(Rect2(p - Vector2(ts, ts) * 0.47, Vector2(ts, ts) * 0.94), tile_col, r * 0.1)
	_draw_mine(c, r * 0.34, false)
	_draw_flag(c + Vector2(ts, -ts), r * 0.3)
	text_center("3", c + Vector2(-ts, ts + r * 0.02), r * 0.5, Color.WHITE, ts)
	text_center("2", c + Vector2(ts, ts + r * 0.02), r * 0.5, Color.WHITE, ts)

func _draw_mine(c: Vector2, r: float, hot: bool) -> void:
	for i in 8:
		var a := i * TAU / 8.0
		draw_line(c, c + Vector2(cos(a), sin(a)) * r * 1.35, Color("#263238"), r * 0.22)
		draw_circle(c + Vector2(cos(a), sin(a)) * r * 1.35, r * 0.2, Color("#263238"))
	draw_circle(c, r, Color("#e63946") if hot else Color("#37474f"))
	draw_circle(c + Vector2(-r * 0.32, -r * 0.36), r * 0.3, Color(1, 1, 1, 0.75))
	draw_circle(c + Vector2(r * 0.3, r * 0.28), r * 0.16, col("accent2"))

func _draw_flag(c: Vector2, r: float) -> void:
	draw_line(c + Vector2(-r * 0.25, r * 0.85), c + Vector2(-r * 0.25, -r * 0.9), Color("#5d4037"), r * 0.16)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.25, -r * 0.9), c + Vector2(r * 0.85, -r * 0.45), c + Vector2(-r * 0.25, 0.0)]), col("accent2"))
	draw_circle(c + Vector2(-r * 0.25, r * 0.85), r * 0.2, Color("#5d4037"))

func game_start() -> void:
	if level == 1:
		total_score = 0
	cols = mini(7 + level, 11)
	rows = mini(9 + level, 13)
	mine_total = mini(8 + level * 3, 34)
	var n := cols * rows
	mines.clear()
	revealed.clear()
	flagged.clear()
	counts.clear()
	for i in n:
		mines.append(false)
		revealed.append(false)
		flagged.append(false)
		counts.append(0)
	placed = false
	flag_mode = false
	finished = false
	end_timer = -1.0
	elapsed = 0.0
	revealed_count = 0
	flag_count = 0
	exploded_idx = -1
	last_tap_idx = -1
	score = total_score
	set_hint("Tap any tile to start — the first tap is always safe!")

func setup_demo() -> void:
	_reveal_cell(cols * (rows / 2) + cols / 2)
	# Reveal only known-safe cells so the demo never explodes a mine.
	var extra := 0
	for i in mines.size():
		if extra >= 2:
			break
		if not bool(mines[i]) and not bool(revealed[i]) and int(counts[i]) > 0 and i % cols > 0 and i % cols < cols - 1:
			_reveal_cell(i)
			extra += 1
	var flags_placed := 0
	for i in mines.size():
		if bool(mines[i]) and not bool(revealed[i]) and flags_placed < 3:
			flagged[i] = true
			flag_count += 1
			flags_placed += 1
	total_score = 620
	score = 620
	elapsed = 74.0
	flag_mode = false

func _idx(x: int, y: int) -> int:
	return y * cols + x

func _neighbors(i: int) -> Array:
	var x := i % cols
	var y := i / cols
	var out: Array = []
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if dx == 0 and dy == 0:
				continue
			var nx := x + dx
			var ny := y + dy
			if nx >= 0 and nx < cols and ny >= 0 and ny < rows:
				out.append(_idx(nx, ny))
	return out

func _place_mines(safe_idx: int) -> void:
	var safe := {safe_idx: true}
	for nb in _neighbors(safe_idx):
		safe[int(nb)] = true
	var spots: Array = []
	for i in cols * rows:
		if not safe.has(i):
			spots.append(i)
	spots.shuffle()
	for k in mini(mine_total, spots.size()):
		mines[int(spots[k])] = true
	for i in cols * rows:
		var c := 0
		for nb in _neighbors(i):
			if bool(mines[int(nb)]):
				c += 1
		counts[i] = c
	placed = true

func _reveal_cell(i: int) -> void:
	if i < 0 or i >= cols * rows or bool(revealed[i]) or bool(flagged[i]):
		return
	if not placed:
		_place_mines(i)
	if bool(mines[i]):
		_explode(i)
		return
	# flood reveal
	var stack: Array = [i]
	var opened := 0
	while stack.size() > 0:
		var cur: int = int(stack.pop_back())
		if bool(revealed[cur]) or bool(flagged[cur]) or bool(mines[cur]):
			continue
		revealed[cur] = true
		revealed_count += 1
		opened += 1
		if int(counts[cur]) == 0:
			for nb in _neighbors(cur):
				if not bool(revealed[int(nb)]):
					stack.append(int(nb))
	if opened > 0:
		var gain := opened * 10
		total_score += gain
		score = total_score
		play_sfx("pop", 1.0 + minf(0.5, float(opened) * 0.03))
		if opened >= 8:
			floater(_cell_center(i), "+" + str(gain), col("accent"))
	_check_win()

func _explode(i: int) -> void:
	exploded_idx = i
	revealed[i] = true
	for k in mines.size():
		if bool(mines[k]):
			revealed[k] = true
	add_shake(16.0)
	play_sfx("explode")
	burst(_cell_center(i), Color("#ff8a3d"), 34, 420.0)
	burst(_cell_center(i), Color("#37474f"), 20, 300.0)
	finished = true
	end_won = false
	end_timer = 1.6
	set_hint("Boom! That tile hid a mine.")

func _toggle_flag(i: int) -> void:
	if bool(revealed[i]):
		return
	flagged[i] = not bool(flagged[i])
	flag_count += 1 if bool(flagged[i]) else -1
	play_sfx("click", 1.3 if bool(flagged[i]) else 0.9)
	if bool(flagged[i]):
		burst(_cell_center(i), col("accent2"), 6, 140.0)
	_check_win()

func _chord(i: int) -> void:
	if not bool(revealed[i]) or int(counts[i]) == 0:
		return
	var flags := 0
	for nb in _neighbors(i):
		if bool(flagged[int(nb)]):
			flags += 1
	if flags != int(counts[i]):
		set_hint("That " + str(int(counts[i])) + " needs " + str(int(counts[i])) + " flags around it first.")
		play_sfx("hit", 0.7)
		return
	for nb in _neighbors(i):
		if finished:
			return
		_reveal_cell(int(nb))

func _check_win() -> void:
	if finished or not placed:
		return
	var safe_total := cols * rows - mine_total
	var all_flagged := flag_count == mine_total
	if all_flagged:
		for i in mines.size():
			if bool(flagged[i]) != bool(mines[i]):
				all_flagged = false
				break
	if revealed_count >= safe_total or all_flagged:
		finished = true
		end_won = true
		end_timer = 1.0
		var time_bonus := maxi(0, 600 - int(elapsed) * 2)
		var gain := 400 + level * 100 + time_bonus + mine_total * 10
		total_score += gain
		score = total_score
		play_sfx("match", 1.3)
		burst(Vector2(W / 2.0, H * 0.4), col("accent"), 30, 360.0)
		floater(Vector2(W / 2.0, H * 0.34), "+" + str(gain), col("accent"))
		set_hint("Field cleared! Every mine accounted for.")

func game_update(delta: float) -> void:
	if not finished:
		elapsed += delta
	if end_timer > 0.0:
		end_timer -= delta
		if end_timer <= 0.0:
			end_timer = -1.0
			if end_won:
				finish_game(true, "Cleared a " + str(cols) + "x" + str(rows) + " field with " + str(mine_total) + " mines in " + _time_str() + ". Pure logic, zero luck needed!", "Field Cleared!")
			else:
				finish_game(false, "A mine went off after " + _time_str() + " with " + str(revealed_count) + " safe tiles revealed. Study the numbers and try again!", "Boom!")

func _time_str() -> String:
	var t := int(elapsed)
	return str(t / 60) + ":" + ("0" if t % 60 < 10 else "") + str(t % 60)

func _board_rect() -> Rect2:
	var top := top_y() + 150.0 * S
	var avail_h := bottom_y() - 170.0 * S - top
	var avail_w := W - 2.0 * margin()
	var cell := minf(avail_w / float(cols), avail_h / float(rows))
	var bw := cell * cols
	var bh := cell * rows
	return Rect2(W / 2.0 - bw / 2.0, top + (avail_h - bh) / 2.0, bw, bh)

func _cell_center(i: int) -> Vector2:
	var br := _board_rect()
	var cell := br.size.x / float(cols)
	return br.position + Vector2((float(i % cols) + 0.5) * cell, (float(i / cols) + 0.5) * cell)

func _cell_at(pos: Vector2) -> int:
	var br := _board_rect()
	if not br.has_point(pos):
		return -1
	var cell := br.size.x / float(cols)
	var x := int((pos.x - br.position.x) / cell)
	var y := int((pos.y - br.position.y) / cell)
	if x < 0 or x >= cols or y < 0 or y >= rows:
		return -1
	return _idx(x, y)

func game_press(pos: Vector2) -> void:
	if finished:
		return
	var i := _cell_at(pos)
	if i < 0:
		return
	last_tap_idx = i
	if flag_mode:
		_toggle_flag(i)
	elif bool(revealed[i]):
		_chord(i)
	elif bool(flagged[i]):
		set_hint("That tile is flagged. Switch to FLAG mode to unflag it.")
		play_sfx("hit", 0.7)
	else:
		_reveal_cell(i)

func game_button(id: String) -> bool:
	if id == "mode_reveal":
		flag_mode = false
		play_sfx("click")
		return true
	if id == "mode_flag":
		flag_mode = true
		play_sfx("click", 1.2)
		set_hint("FLAG mode: tap tiles you think hide mines.")
		return true
	return false

func game_key(keycode: int, pressed: bool) -> void:
	if not pressed:
		return
	if keycode == KEY_F:
		game_button("mode_flag" if not flag_mode else "mode_reveal")

func game_draw() -> void:
	# grassy field backdrop
	draw_rect(Rect2(0, H * 0.78, W, H * 0.22), Color("#1e5631", 0.55))
	for i in 26:
		var gx := fmod(float(i) * 97.0, W)
		var gy := H * 0.8 + fmod(float(i) * 53.0, H * 0.17)
		draw_line(Vector2(gx, gy), Vector2(gx - 5.0 * S, gy - 16.0 * S), Color("#3f9e5f", 0.7), 3.0 * S)
		draw_line(Vector2(gx, gy), Vector2(gx + 5.0 * S, gy - 19.0 * S), Color("#57b874", 0.7), 3.0 * S)
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	var y := top_y() + 92.0 * S
	chip(Rect2(margin(), y - 27.0 * S, 250.0 * S, 54.0 * S), "MINES LEFT  " + str(maxi(0, mine_total - flag_count)), 26.0)
	chip(Rect2(W - margin() - 210.0 * S, y - 27.0 * S, 210.0 * S, 54.0 * S), "TIME  " + _time_str(), 26.0)
	# board
	var br := _board_rect()
	var cell := br.size.x / float(cols)
	rr(br.grow(10.0 * S), Color(0, 0, 0, 0.35), 18.0 * S)
	for yy in rows:
		for xx in cols:
			var i := _idx(xx, yy)
			var rect := Rect2(br.position + Vector2(xx * cell, yy * cell), Vector2(cell, cell)).grow(-2.0 * S)
			var center := rect.get_center()
			if bool(revealed[i]):
				var base := Color("#e8dcc0") if (xx + yy) % 2 == 0 else Color("#ddcdaa")
				if i == exploded_idx:
					base = Color("#ff6b5e")
				rr(rect, base, cell * 0.14)
				if bool(mines[i]):
					_draw_mine(center, cell * 0.26, i == exploded_idx)
				elif int(counts[i]) > 0:
					text_center(str(int(counts[i])), center, cell * 0.62, NUM_COLORS[(int(counts[i]) - 1) % 8], cell)
			else:
				var base2 := Color("#3f9e5f") if (xx + yy) % 2 == 0 else Color("#35854f")
				rr(rect, base2, cell * 0.14, Color(1, 1, 1, 0.22), 1)
				rr(Rect2(rect.position + Vector2(3, 3) * S, Vector2(rect.size.x - 6.0 * S, rect.size.y * 0.36)), Color(1, 1, 1, 0.14), cell * 0.12)
				if bool(flagged[i]):
					_draw_flag(center, cell * 0.34)
			if i == last_tap_idx and not finished:
				rr(rect, Color(0, 0, 0, 0), cell * 0.14, col("accent"), 3)
	# mode toggle buttons
	var by := bottom_y() - 150.0 * S
	var bw := (W - 2.0 * margin() - 20.0 * S) / 2.0
	add_button("mode_reveal", Rect2(margin(), by, bw, 84.0 * S), "REVEAL", col("accent") if not flag_mode else Color(1, 1, 1, 0.18), Color("#22334d") if not flag_mode else Color.WHITE, 34.0)
	add_button("mode_flag", Rect2(margin() + bw + 20.0 * S, by, bw, 84.0 * S), "FLAG", col("accent2") if flag_mode else Color(1, 1, 1, 0.18), Color.WHITE, 34.0)
	text_center("Numbers count mines in all 8 touching tiles.", Vector2(W / 2.0, by + 112.0 * S), 25.0 * S, Color(1, 1, 1, 0.75), W - 60.0 * S)
