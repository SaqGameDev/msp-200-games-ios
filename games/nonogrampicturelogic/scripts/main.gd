extends "res://scripts/framework.gd"
# Nonogram Picture Logic — real row/column run clues, fill/cross/erase, picture reveal.

# Pre-designed pictures. '#' = filled cell. Clues are computed from these.
const PICTURES_5 := [
	{"name": "Heart", "color": "#e63946", "rows": [".#.#.", "#####", "#####", ".###.", "..#.."]},
	{"name": "Cottage", "color": "#f4842c", "rows": ["..#..", ".###.", "#####", ".#.#.", "#####"]},
	{"name": "Pine Tree", "color": "#2e9e6b", "rows": ["..#..", ".###.", "#####", "..#..", ".###."]},
	{"name": "Mushroom", "color": "#c65d7b", "rows": [".###.", "#####", "#.#.#", "..#..", ".###."]},
]
const PICTURES_8 := [
	{"name": "Cat", "color": "#f09a4a", "rows": [
		"#......#", "##....##", "########", "#.#..#.#",
		"########", ".######.", "..#..#..", ".##..##."]},
	{"name": "Rocket", "color": "#4cc9f0", "rows": [
		"...##...", "..####..", "..#..#..", "..####..",
		".######.", ".#.##.#.", "#......#", ".#....#."]},
	{"name": "Fish", "color": "#ffb703", "rows": [
		"...##...", "..####..", ".######.", "##.#####",
		"########", ".######.", "..####..", "...##..."]},
	{"name": "Sailboat", "color": "#2e7fa8", "rows": [
		"...#....", "...##...", "...###..", "...####.",
		".######.", "########", ".######.", "..####.."]},
]
const PICTURES_10 := [
	{"name": "Castle", "color": "#8b5cff", "rows": [
		"#..####..#", "#..#..#..#", "##########", "##.####.##",
		"##########", ".########.", ".##....##.", ".##.##.##.",
		".##.##.##.", "##########"]},
	{"name": "Owl", "color": "#b07a45", "rows": [
		".##....##.", "##########", "#..####..#", "##.#..#.##",
		"##########", ".########.", ".##.##.##.", ".########.",
		"..######..", "..#....#.."]},
	{"name": "Butterfly", "color": "#e56b8c", "rows": [
		"##......##", "####..####", ".########.", "..######..",
		"...####...", "...####...", "..######..", ".########.",
		"####..####", "##......##"]},
	{"name": "Tall Ship", "color": "#3a86c8", "rows": [
		"....#.....", "....##....", "....###...", "....####..",
		".########.", "....#.....", ".########.", "##########",
		".########.", "..######.."]},
]

var n: int = 5
var pic_name: String = ""
var pic_color: Color = Color.WHITE
var solution: Array = []   # n*n bools
var cells: Array = []      # n*n ints: 0 empty, 1 filled, 2 crossed
var scored: Array = []     # cells already awarded points
var row_clues: Array = []
var col_clues: Array = []
var mode: int = 1          # 1 fill, 2 cross, 0 erase
var auto_check: bool = false
var mistakes: int = 0
var elapsed: float = 0.0
var ended: bool = false
var revealed: bool = false
var paint_value: int = -1  # value being dragged across cells
var wrong_flash: Array = [] # cells flashing after CHECK
var flash_t: float = 0.0

func config() -> Dictionary:
	return {
		"title": "Nonogram Picture Logic",
		"tagline": "Numbers in, picture out. Pure logic.",
		"howto": "The numbers beside each row and column tell you the lengths of the filled runs in that line, in order, with at least one empty cell between runs.\n\nUse FILL to paint cells, CROSS to mark cells that must stay empty, and ERASE to clear. Drag to paint a whole run. CHECK highlights wrong fills; AUTO-CHECK rejects them but 3 mistakes end the game. Solve the grid to reveal the picture!",
		"seed": 14565, "sfx_base": 540.0,
		"music_notes": [349.2, 440.0, 523.3, 659.3, 523.3, 440.0],
		"palette": {"bg_top": Color("#1f3350"), "bg_bottom": Color("#122036"), "accent": Color("#2ec4b6"), "accent2": Color("#ffd166"), "panel": Color("#29456e")},
		"over_demo": "The picture emerges from pure logic!",
	}

func clue_w() -> float:
	return (92.0 if n <= 5 else (118.0 if n == 8 else 132.0)) * S

func clue_h() -> float:
	return (92.0 if n <= 5 else (118.0 if n == 8 else 132.0)) * S

func cell_px() -> float:
	var avail_w := W - 2.0 * margin() - clue_w()
	var avail_h := H - top_y() - 330.0 * S - clue_h()
	return minf(avail_w, avail_h) / float(n)

func grid_rect() -> Rect2:
	var cs := cell_px()
	var total_w := clue_w() + cs * float(n)
	var x := W / 2.0 - total_w / 2.0 + clue_w()
	return Rect2(x, top_y() + 92.0 * S + clue_h(), cs * float(n), cs * float(n))

func game_start() -> void:
	ended = false
	revealed = false
	elapsed = 0.0
	mistakes = 0
	mode = 1
	paint_value = -1
	flash_t = 0.0
	wrong_flash.clear()
	if level <= 1:
		n = 5
	elif level <= 3:
		n = 8
	else:
		n = 10
	var bank: Array = PICTURES_5 if n == 5 else (PICTURES_8 if n == 8 else PICTURES_10)
	var pic: Dictionary = bank[(level - 1) % bank.size()]
	pic_name = str(pic["name"])
	pic_color = Color(str(pic["color"]))
	solution.clear()
	cells.clear()
	scored.clear()
	for row in pic["rows"]:
		for ch in str(row):
			solution.append(ch == "#")
			cells.append(0)
			scored.append(false)
	_compute_clues()
	set_hint(str(n) + "x" + str(n) + " puzzle — use the run clues!")

func _runs(line: Array) -> Array:
	var out: Array = []
	var run := 0
	for v in line:
		if bool(v):
			run += 1
		elif run > 0:
			out.append(run)
			run = 0
	if run > 0:
		out.append(run)
	if out.is_empty():
		out.append(0)
	return out

func _compute_clues() -> void:
	row_clues.clear()
	col_clues.clear()
	for r in n:
		var line: Array = []
		for c in n:
			line.append(solution[r * n + c])
		row_clues.append(_runs(line))
	for c in n:
		var line: Array = []
		for r in n:
			line.append(solution[r * n + c])
		col_clues.append(_runs(line))

func game_update(delta: float) -> void:
	if not ended:
		elapsed += delta
	flash_t = maxf(0.0, flash_t - delta)

func _time_str() -> String:
	var t := int(elapsed)
	return str(t / 60) + ":" + "%02d" % (t % 60)

func game_button(id: String) -> bool:
	if state != State.PLAY:
		return false
	match id:
		"mode_fill":
			mode = 1
			play_sfx("click")
			return true
		"mode_cross":
			mode = 2
			play_sfx("click")
			return true
		"mode_erase":
			mode = 0
			play_sfx("click")
			return true
		"check":
			if ended:
				return true
			wrong_flash.clear()
			for i in n * n:
				if int(cells[i]) == 1 and not bool(solution[i]):
					wrong_flash.append(i)
			flash_t = 2.2
			if wrong_flash.is_empty():
				set_hint("No wrong fills. Beautiful logic!")
				play_sfx("coin")
			else:
				add_score(-30)
				set_hint(str(wrong_flash.size()) + " wrong fill(s) flashing red. -30 pts")
				play_sfx("hit", 0.85)
			return true
		"auto":
			auto_check = not auto_check
			play_sfx("pop")
			set_hint("Auto-check " + ("ON: wrong fills are rejected, 3 mistakes end the game." if auto_check else "OFF: solve freely, use CHECK when unsure."))
			return true
	return false

func _cell_at(pos: Vector2) -> int:
	var gr := grid_rect()
	if not gr.has_point(pos):
		return -1
	var cs := cell_px()
	var c := int((pos.x - gr.position.x) / cs)
	var r := int((pos.y - gr.position.y) / cs)
	if c < 0 or c >= n or r < 0 or r >= n:
		return -1
	return r * n + c

func game_press(pos: Vector2) -> void:
	if ended:
		return
	var i := _cell_at(pos)
	if i < 0:
		return
	# Tapping a cell already in the mode's state toggles it back to empty;
	# dragging then paints that resulting value across the run.
	paint_value = 0 if int(cells[i]) == mode else mode
	_paint(i)

func game_drag(pos: Vector2, _relative: Vector2) -> void:
	if ended or paint_value < 0:
		return
	var i := _cell_at(pos)
	if i >= 0 and int(cells[i]) != paint_value:
		_paint(i)

func game_release(_pos: Vector2) -> void:
	paint_value = -1

func _paint(i: int) -> void:
	if paint_value == 1 and auto_check and not bool(solution[i]):
		mistakes += 1
		wrong_flash = [i]
		flash_t = 1.4
		add_shake(4.0)
		play_sfx("hit", 0.8)
		if mistakes >= 3:
			ended = true
			revealed = true
			finish_game(false, "Three mistakes — the picture was a " + pic_name + ". Logic will win next time!")
		else:
			set_hint("Wrong cell! Mistake " + str(mistakes) + " of 3.")
		paint_value = -1
		return
	cells[i] = paint_value
	play_sfx("pop", 0.9 + 0.1 * float(paint_value))
	if paint_value == 1 and bool(solution[i]) and not bool(scored[i]):
		scored[i] = true
		add_score(20)
	_check_solved()

func _check_solved() -> void:
	for i in n * n:
		if bool(solution[i]) != (int(cells[i]) == 1):
			return
	ended = true
	revealed = true
	var bonus := maxi(0, 500 - int(elapsed) * 2 - mistakes * 60)
	add_score(bonus)
	var gr := grid_rect()
	for k in 5:
		burst(gr.position + Vector2(gr.size.x * (0.2 + 0.15 * float(k)), gr.size.y * 0.4),
			[pic_color, col("accent2"), col("accent")][k % 3], 16, 260.0)
	finish_game(true, "It's a " + pic_name + "! Solved in " + _time_str() + ". Bonus +" + str(bonus) + ".")

func setup_demo() -> void:
	elapsed = 83.0
	# Fill about 60% of the true cells plus a few honest crosses.
	var total := 0
	for i in n * n:
		if bool(solution[i]):
			total += 1
	var want := int(float(total) * 0.6)
	var done := 0
	for i in n * n:
		if bool(solution[i]) and done < want and (i * 7 + 3) % 5 != 0:
			cells[i] = 1
			scored[i] = true
			done += 1
	var crosses := 0
	for i in n * n:
		if not bool(solution[i]) and crosses < 6 and i % 9 == 4:
			cells[i] = 2
			crosses += 1
	score = done * 20

# ---------- drawing ----------
func game_draw() -> void:
	hud("SCORE  " + str(score), _time_str())
	chip(Rect2(W - margin() - 196.0 * S, top_y(), 120.0 * S, 54.0 * S),
		"ERR " + str(mistakes) + "/3" if auto_check else str(n) + "x" + str(n), 25.0)
	var gr := grid_rect()
	var cs := cell_px()
	# Board card including clue gutters.
	var card := Rect2(gr.position - Vector2(clue_w(), clue_h()), gr.size + Vector2(clue_w(), clue_h()))
	rr(card.grow(12.0 * S), Color("#f7f3e8"), 18.0 * S)
	_draw_clues(gr, cs)
	# Cells.
	for r in n:
		for c in n:
			var i := r * n + c
			var rect := Rect2(gr.position + Vector2(float(c) * cs, float(r) * cs), Vector2(cs, cs))
			var base := Color("#ffffff") if (r + c) % 2 == 0 else Color("#f0ead8")
			draw_rect(rect, base)
			if revealed and bool(solution[i]):
				rr(rect.grow(-2.0 * S), pic_color, 6.0 * S)
				rr(Rect2(rect.position + Vector2(3, 3) * S, Vector2(cs - 6.0 * S, cs * 0.34)), Color(1, 1, 1, 0.25), 5.0 * S)
			elif int(cells[i]) == 1:
				rr(rect.grow(-2.5 * S), Color("#29456e"), 6.0 * S)
				rr(Rect2(rect.position + Vector2(4, 4) * S, Vector2(cs - 8.0 * S, cs * 0.32)), Color(1, 1, 1, 0.22), 5.0 * S)
			elif int(cells[i]) == 2:
				var m := cs * 0.28
				draw_line(rect.position + Vector2(m, m), rect.position + Vector2(cs - m, cs - m), Color("#b0a58e"), 4.0 * S)
				draw_line(rect.position + Vector2(cs - m, m), rect.position + Vector2(m, cs - m), Color("#b0a58e"), 4.0 * S)
			if flash_t > 0.0 and wrong_flash.has(i):
				var a := 0.45 + 0.4 * sin(time * 10.0)
				rr(rect.grow(-2.0 * S), Color(1.0, 0.25, 0.25, a), 6.0 * S)
	# Grid lines, heavier every 5.
	for i in n + 1:
		var heavy := i % 5 == 0 or i == n
		var lc := Color("#8a7f63") if heavy else Color("#d8cfb4")
		var lw := (3.5 if heavy else 1.8) * S
		draw_line(gr.position + Vector2(float(i) * cs, 0), gr.position + Vector2(float(i) * cs, gr.size.y), lc, lw)
		draw_line(gr.position + Vector2(0, float(i) * cs), gr.position + Vector2(gr.size.x, float(i) * cs), lc, lw)
	if revealed:
		text_center("It's a " + pic_name + "!", Vector2(W / 2.0, card.position.y - 26.0 * S),
			34.0 * S, col("accent2"), W - 80.0 * S)
	# Controls under the board.
	var by := card.position.y + card.size.y + 34.0 * S
	var bw := (W - 2.0 * margin() - 2.0 * 14.0 * S) / 3.0
	var modes := [["mode_fill", "■ FILL", 1], ["mode_cross", "✕ CROSS", 2], ["mode_erase", "⌫ ERASE", 0]]
	for i in 3:
		add_button(modes[i][0], Rect2(margin() + float(i) * (bw + 14.0 * S), by, bw, 76.0 * S),
			modes[i][1], col("accent") if mode == int(modes[i][2]) else Color(1, 1, 1, 0.18), Color.WHITE, 29.0)
	var bw2 := (W - 2.0 * margin() - 14.0 * S) / 2.0
	add_button("check", Rect2(margin(), by + 92.0 * S, bw2, 68.0 * S), "CHECK", Color(1, 1, 1, 0.18), Color.WHITE, 28.0)
	add_button("auto", Rect2(margin() + bw2 + 14.0 * S, by + 92.0 * S, bw2, 68.0 * S),
		"AUTO-CHECK: ON" if auto_check else "AUTO-CHECK: OFF",
		col("accent") if auto_check else Color(1, 1, 1, 0.18), Color.WHITE, 26.0)

func _line_satisfied(clues: Array, line_cells: Array) -> bool:
	# Grey out clues once the line's filled runs already match them.
	var runs: Array = []
	var run := 0
	for v in line_cells:
		if int(v) == 1:
			run += 1
		elif run > 0:
			runs.append(run)
			run = 0
	if run > 0:
		runs.append(run)
	if runs.is_empty():
		runs.append(0)
	return runs == clues

func _draw_clues(gr: Rect2, cs: float) -> void:
	var fs := clampf(cs * 0.52, 19.0 * S, 34.0 * S)
	for r in n:
		var line: Array = []
		for c in n:
			line.append(cells[r * n + c])
		var done := _line_satisfied(row_clues[r], line)
		var ccol := Color("#b7ab8d") if done else Color("#29456e")
		if r % 2 == 1:
			draw_rect(Rect2(gr.position.x - clue_w(), gr.position.y + float(r) * cs, clue_w(), cs), Color(0, 0, 0, 0.05))
		var clues: Array = row_clues[r]
		for k in clues.size():
			var x := gr.position.x - 16.0 * S - float(clues.size() - 1 - k) * fs * 0.78
			text_center(str(int(clues[k])), Vector2(x, gr.position.y + (float(r) + 0.5) * cs), fs, ccol, fs)
	for c in n:
		var line: Array = []
		for r in n:
			line.append(cells[r * n + c])
		var done := _line_satisfied(col_clues[c], line)
		var ccol := Color("#b7ab8d") if done else Color("#29456e")
		if c % 2 == 1:
			draw_rect(Rect2(gr.position.x + float(c) * cs, gr.position.y - clue_h(), cs, clue_h()), Color(0, 0, 0, 0.05))
		var clues: Array = col_clues[c]
		for k in clues.size():
			var y := gr.position.y - 16.0 * S - float(clues.size() - 1 - k) * fs * 0.92
			text_center(str(int(clues[k])), Vector2(gr.position.x + (float(c) + 0.5) * cs, y), fs, ccol, cs)

func draw_emblem(center: Vector2, r: float) -> void:
	# Mini nonogram grid revealing a heart, clues along the edges.
	draw_circle(center, r, Color("#29456e"))
	var heart := [".#.#.", "#####", "#####", ".###.", "..#.."]
	var cs := r * 0.30
	var origin := center - Vector2(cs * 2.5, cs * 2.5) + Vector2(r * 0.10, r * 0.10)
	rr(Rect2(origin - Vector2(cs * 0.85, cs * 0.85), Vector2(cs * 5.95, cs * 5.95)), Color("#f7f3e8"), r * 0.08)
	for row in 5:
		for col_i in 5:
			var rect := Rect2(origin + Vector2(float(col_i) * cs, float(row) * cs), Vector2(cs, cs))
			draw_rect(rect, Color("#ffffff") if (row + col_i) % 2 == 0 else Color("#f0ead8"))
			if heart[row][col_i] == "#":
				rr(rect.grow(-2.0), Color("#e63946"), 4.0)
	for i in 6:
		draw_line(origin + Vector2(float(i) * cs, 0), origin + Vector2(float(i) * cs, cs * 5.0), Color("#d8cfb4"), 2.0)
		draw_line(origin + Vector2(0, float(i) * cs), origin + Vector2(cs * 5.0, float(i) * cs), Color("#d8cfb4"), 2.0)
	var clue_fs := r * 0.20
	for i in 5:
		text_center(str([1, 5, 5, 3, 1][i]), origin + Vector2(-cs * 0.45, (float(i) + 0.5) * cs), clue_fs, Color("#29456e"), cs)
		text_center(str([2, 4, 4, 4, 2][i]), origin + Vector2((float(i) + 0.5) * cs, -cs * 0.45), clue_fs, Color("#29456e"), cs)
