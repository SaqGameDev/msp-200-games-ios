extends "res://scripts/framework.gd"
# Killer Sudoku Pro — sudoku plus dashed cages: cage digits sum to the label,
# no repeat inside a cage. Cages partition the whole grid over a known solution,
# so every puzzle is solvable; winning is rule-based.

var solution: Array = []
var values: Array = []
var given: Array = []
var notes: Array = []
var cage_of: Array = [] # 81 cage ids
var cages: Array = [] # {cells, sum, label_cell}
var selected: int = 40
var notes_mode: bool = false
var hints_left: int = 3
var checks: int = 0
var elapsed: float = 0.0
var ended: bool = false
var bad_cells: Dictionary = {}
var check_flash: float = 0.0
var last_placed: int = -1

const CAGE_TINTS := ["#fdf6e3", "#e3f2fd", "#fde7ef", "#e6f7e3", "#fff3d6", "#ece7fb", "#e0f5f1", "#fdeee0"]

func config() -> Dictionary:
	return {
		"title": "Killer Sudoku Pro",
		"tagline": "Sudoku meets sum cages — almost no givens!",
		"howto": "Fill the grid so every row, column and 3x3 box holds 1-9 exactly once — the classic sudoku rule.\n\nThe twist: dashed cages. The small number in a cage's corner is the sum of its cells, and no digit may repeat inside a cage. There are few or no given digits: the cage sums are your clues!\n\nTap a cell, then a digit. NOTES pencils candidates, CHECK highlights rule breaks, HINT reveals a digit (3 per puzzle). Higher levels: fewer givens, bigger cages.",
		"seed": 14767, "sfx_base": 466.0,
		"music_notes": [261.6, 311.1, 392.0, 466.2, 392.0, 311.1],
		"palette": {"bg_top": Color("#241436"), "bg_bottom": Color("#3d1d5c"), "accent": Color("#ff5d8f"), "accent2": Color("#ffd60a"), "panel": Color("#2e1a47")},
		"over_demo": "The cages won this round — sum again and strike back!",
	}

func board_rect() -> Rect2:
	var side := minf(W - 2.0 * margin(), H - top_y() - 460.0 * S)
	return Rect2(W / 2.0 - side / 2.0, top_y() + 150.0 * S, side, side)

func cell_size() -> float:
	return board_rect().size.x / 9.0

func cell_center(i: int) -> Vector2:
	var br := board_rect()
	var cs := cell_size()
	return br.position + Vector2(((i % 9) + 0.5) * cs, ((i / 9) + 0.5) * cs)

func _shuffle(arr: Array, lrng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := lrng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp

func _shuffled_bands(lrng: RandomNumberGenerator) -> Array:
	var bands := [0, 1, 2]
	_shuffle(bands, lrng)
	var out: Array = []
	for b in bands:
		var inner := [0, 1, 2]
		_shuffle(inner, lrng)
		for k in inner:
			out.append(int(b) * 3 + int(k))
	return out

func game_start() -> void:
	hints_left = 3
	checks = 0
	elapsed = 0.0
	ended = false
	notes_mode = false
	bad_cells.clear()
	check_flash = 0.0
	last_placed = -1
	_generate()
	selected = 40
	for i in 81:
		if int(values[i]) == 0:
			selected = i
			break
	set_hint("Cage sums are your clues — tap a cell")

func _generate() -> void:
	var lrng := RandomNumberGenerator.new()
	lrng.seed = 14767 + level * 101
	var digits := [1, 2, 3, 4, 5, 6, 7, 8, 9]
	_shuffle(digits, lrng)
	var row_order := _shuffled_bands(lrng)
	var col_order := _shuffled_bands(lrng)
	var transpose := lrng.randf() < 0.5
	solution.clear()
	for r in 9:
		for c in 9:
			var sr: int = int(row_order[r])
			var sc: int = int(col_order[c])
			if transpose:
				var tmp := sr
				sr = sc
				sc = tmp
			solution.append(int(digits[(sr * 3 + sr / 3 + sc) % 9]))
	_build_cages(lrng)
	values.clear()
	given.clear()
	notes.clear()
	for i in 81:
		values.append(0)
		given.append(false)
		notes.append(0)
	# givens fade out with level: 14 -> 0
	var givens := clampi(16 - level * 2, 0, 14)
	if givens > 0:
		var order: Array = []
		for i in 81:
			order.append(i)
		_shuffle(order, lrng)
		for k in givens:
			var i: int = int(order[k])
			values[i] = int(solution[i])
			given[i] = true

func _build_cages(lrng: RandomNumberGenerator) -> void:
	cage_of.clear()
	for i in 81:
		cage_of.append(-1)
	var raw: Array = []
	var order: Array = []
	for i in 81:
		order.append(i)
	_shuffle(order, lrng)
	var max_size := 3 if level <= 2 else 4
	for start_v in order:
		var start: int = int(start_v)
		if int(cage_of[start]) != -1:
			continue
		var target := lrng.randi_range(2, max_size)
		var cells: Array = [start]
		cage_of[start] = raw.size()
		var frontier: Array = [start]
		while cells.size() < target and not frontier.is_empty():
			var cur: int = int(frontier[lrng.randi_range(0, frontier.size() - 1)])
			frontier.erase(cur)
			var r := cur / 9
			var c := cur % 9
			var nbs: Array = []
			for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
				var nr: int = r + int(d[0])
				var nc: int = c + int(d[1])
				if nr >= 0 and nr < 9 and nc >= 0 and nc < 9:
					var i := nr * 9 + nc
					if int(cage_of[i]) == -1 and not _cage_has_digit(cells, int(solution[i])):
						nbs.append(i)
			_shuffle(nbs, lrng)
			for i_v in nbs:
				var i: int = int(i_v)
				if cells.size() >= target:
					break
				if int(cage_of[i]) == -1 and not _cage_has_digit(cells, int(solution[i])):
					cage_of[i] = raw.size()
					cells.append(i)
					frontier.append(i)
		raw.append(cells)
	# merge any stranded single cells into a neighbouring cage (digit must stay unique)
	for si in raw.size():
		if (raw[si] as Array).size() != 1:
			continue
		var cell: int = int(raw[si][0])
		var r := cell / 9
		var c := cell % 9
		var best := -1
		for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
			var nr: int = r + int(d[0])
			var nc: int = c + int(d[1])
			if nr >= 0 and nr < 9 and nc >= 0 and nc < 9:
				var ci: int = int(cage_of[nr * 9 + nc])
				if ci != si and not _cage_has_digit(raw[ci], int(solution[cell])):
					if best == -1 or (raw[ci] as Array).size() < (raw[best] as Array).size():
						best = ci
		if best != -1:
			raw[best].append(cell)
			cage_of[cell] = best
			raw[si] = []
	cages.clear()
	for cells_v in raw:
		var cells: Array = cells_v
		if cells.is_empty():
			continue
		var id := cages.size()
		var sum := 0
		var label: int = int(cells[0])
		for cell_v in cells:
			var cell: int = int(cell_v)
			cage_of[cell] = id
			sum += int(solution[cell])
			if cell < label:
				label = cell
		cages.append({"cells": cells, "sum": sum, "label": label})

func _cage_has_digit(cells: Array, digit: int) -> bool:
	for cell in cells:
		if int(solution[int(cell)]) == digit:
			return true
	return false

func _conflicts() -> Dictionary:
	# cells breaking a rule right now: row/col/box/cage duplicates, cage sum breaks
	var bad: Dictionary = {}
	var groups: Array = []
	for r in 9:
		var g: Array = []
		for c in 9:
			g.append(r * 9 + c)
		groups.append(g)
	for c in 9:
		var g: Array = []
		for r in 9:
			g.append(r * 9 + c)
		groups.append(g)
	for br in 3:
		for bc in 3:
			var g: Array = []
			for dr in 3:
				for dc in 3:
					g.append((br * 3 + dr) * 9 + bc * 3 + dc)
			groups.append(g)
	for cage in cages:
		groups.append(cage["cells"])
	for g in groups:
		var seen: Dictionary = {}
		for cell_v in g:
			var cell: int = int(cell_v)
			var v := int(values[cell])
			if v > 0:
				if seen.has(v):
					bad[cell] = true
					bad[int(seen[v])] = true
				else:
					seen[v] = cell
	for cage in cages:
		var filled := 0
		var sum := 0
		for cell_v in cage["cells"]:
			var v := int(values[int(cell_v)])
			if v > 0:
				filled += 1
				sum += v
		if sum > int(cage["sum"]) or (filled == (cage["cells"] as Array).size() and sum != int(cage["sum"])):
			for cell_v in cage["cells"]:
				if int(values[int(cell_v)]) > 0:
					bad[int(cell_v)] = true
	return bad

func _all_solved() -> bool:
	for i in 81:
		if int(values[i]) == 0:
			return false
	return _conflicts().is_empty()

func _validate_solution() -> bool:
	var saved := values.duplicate()
	values = solution.duplicate()
	var ok := _all_solved()
	# cages must partition the grid
	var seen: Dictionary = {}
	for cage in cages:
		for cell in cage["cells"]:
			if seen.has(int(cell)):
				ok = false
			seen[int(cell)] = true
	if seen.size() != 81:
		ok = false
	values = saved
	return ok

func game_press(pos: Vector2) -> void:
	if ended:
		return
	var br := board_rect()
	if br.has_point(pos):
		var cs := cell_size()
		var cx := clampi(int((pos.x - br.position.x) / cs), 0, 8)
		var cy := clampi(int((pos.y - br.position.y) / cs), 0, 8)
		selected = cy * 9 + cx
		play_sfx("click", 1.2)

func game_button(id: String) -> bool:
	if ended:
		return false
	if id.begins_with("num"):
		_enter_digit(int(id.substr(3)))
		return true
	match id:
		"notes":
			notes_mode = not notes_mode
			play_sfx("click", 1.1)
			return true
		"erase":
			if selected >= 0 and not given[selected]:
				values[selected] = 0
				notes[selected] = 0
				play_sfx("pop", 0.85)
			return true
		"check":
			checks += 1
			bad_cells = _conflicts()
			check_flash = 2.5
			if bad_cells.is_empty():
				set_hint("No rule breaks — the cages approve!")
				play_sfx("coin", 1.1)
			else:
				set_hint("Highlighted cells break a rule")
				play_sfx("hit", 0.85)
				add_shake(4.0)
			return true
		"hint":
			_use_hint()
			return true
	return false

func game_key(keycode: int, pressed: bool) -> void:
	if not pressed or ended:
		return
	var r := selected / 9
	var c := selected % 9
	match keycode:
		KEY_LEFT, KEY_A: c = maxi(0, c - 1)
		KEY_RIGHT, KEY_D: c = mini(8, c + 1)
		KEY_UP, KEY_W: r = maxi(0, r - 1)
		KEY_DOWN, KEY_S: r = mini(8, r + 1)
		KEY_N: notes_mode = not notes_mode
		KEY_H: _use_hint()
		KEY_C: game_button("check")
		KEY_BACKSPACE, KEY_DELETE, KEY_0: game_button("erase")
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9:
			_enter_digit(keycode - KEY_0)
			return
	selected = r * 9 + c

func _enter_digit(d: int) -> void:
	if selected < 0 or given[selected]:
		play_sfx("hit", 0.8)
		return
	if notes_mode:
		if int(values[selected]) == 0:
			notes[selected] = int(notes[selected]) ^ (1 << (d - 1))
			play_sfx("pop", 1.3)
		return
	values[selected] = d
	notes[selected] = 0
	last_placed = selected
	if d == int(solution[selected]):
		add_score(10)
		play_sfx("match", 1.05)
		burst(cell_center(selected), col("accent2"), 7, 120.0)
	else:
		play_sfx("pop", 0.9)
	_check_win()

func _use_hint() -> void:
	if hints_left <= 0:
		set_hint("No hints left — trust the sums")
		play_sfx("hit", 0.9)
		return
	var target := selected
	if target < 0 or given[target] or int(values[target]) == int(solution[target]):
		target = -1
		for i in 81:
			if int(values[i]) != int(solution[i]):
				target = i
				break
	if target < 0:
		return
	hints_left -= 1
	selected = target
	values[target] = int(solution[target])
	notes[target] = 0
	last_placed = target
	play_sfx("coin", 1.15)
	burst(cell_center(target), col("accent"), 12, 170.0)
	floater(cell_center(target) + Vector2(0, -28.0 * S), "Hint used", col("accent2"))
	_check_win()

func _check_win() -> void:
	if _all_solved():
		ended = true
		var bonus := maxi(100, 800 - int(elapsed) * 2 - checks * 40) + hints_left * 50
		add_score(bonus)
		finish_game(true, "Every cage sums up! Solved in " + _time_str() + " with " + str(checks) + " check(s). Bonus +" + str(bonus) + "!", "Killer Solved")

func _time_str() -> String:
	var mins := int(elapsed) / 60
	var secs := int(elapsed) % 60
	return str(mins) + ":" + ("0" if secs < 10 else "") + str(secs)

func game_update(delta: float) -> void:
	if not ended:
		elapsed += delta
	if check_flash > 0.0:
		check_flash -= delta

func setup_demo() -> void:
	score = 230
	hints_left = 2
	checks = 1
	elapsed = 214.0
	var filled := 0
	for i in 81:
		if int(values[i]) == 0 and i % 3 == 0 and filled < 16:
			values[i] = int(solution[i])
			filled += 1
	var noted := 0
	for i in 81:
		if int(values[i]) == 0 and noted < 5:
			var mask := 0
			for d in [int(solution[i]), (int(solution[i]) % 9) + 1, ((int(solution[i]) + 3) % 9) + 1]:
				mask |= 1 << (d - 1)
			notes[i] = mask
			noted += 1
	for i in 81:
		if int(values[i]) == 0:
			selected = i
			break

# ---------- drawing ----------
func draw_emblem(c: Vector2, r: float) -> void:
	rr(Rect2(c - Vector2(r * 0.92, r * 0.92), Vector2(r * 1.84, r * 1.84)), Color("#fdf6e3"), r * 0.1, Color("#241436"), 3)
	var cs := r * 0.613
	var digits := [[5, 3, 8], [0, 7, 0], [9, 0, 4]]
	for y in 3:
		for x in 3:
			var rect := Rect2(c + Vector2((x - 1.5) * cs, (y - 1.5) * cs), Vector2(cs, cs))
			draw_rect(rect, Color(CAGE_TINTS[(x + y * 2) % CAGE_TINTS.size()]))
			# dashed cage border
			var inset := rect.grow(-r * 0.045)
			for seg in 4:
				var a := inset.position + Vector2(inset.size.x * seg / 4.0, 0)
				draw_line(a, a + Vector2(inset.size.x * 0.13, 0), Color("#7a4a8c"), 2.5)
				var b := inset.position + Vector2(0, inset.size.y * seg / 4.0)
				draw_line(b, b + Vector2(0, inset.size.y * 0.13), Color("#7a4a8c"), 2.5)
			if digits[y][x] > 0:
				text_center(str(digits[y][x]), rect.get_center() + Vector2(0, r * 0.05), r * 0.4, Color("#241436"), cs)
	text_left("13", c + Vector2(-r * 0.86, -r * 0.72), r * 0.26, col("accent"))
	text_left("17", c + Vector2(r * 0.34, -r * 0.1), r * 0.26, col("accent"))
	draw_circle(c + Vector2(r * 0.88, -r * 0.88), r * 0.29, col("accent"))
	text_center("Σ", c + Vector2(r * 0.88, -r * 0.88), r * 0.4, Color.WHITE, r * 0.58)

func game_draw() -> void:
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	chip(Rect2(margin(), top_y() + 70.0 * S, 200.0 * S, 54.0 * S), "TIME  " + _time_str(), 26.0)
	var cage: Dictionary = cages[int(cage_of[selected])] if selected >= 0 else {"sum": 0, "cells": []}
	chip(Rect2(W - margin() - 270.0 * S, top_y() + 70.0 * S, 270.0 * S, 54.0 * S),
		"CAGE SUM  " + str(int(cage["sum"])) + "  (" + str((cage["cells"] as Array).size()) + " cells)", 23.0)
	var br := board_rect()
	var cs := cell_size()
	rr(br.grow(12.0 * S), Color("#fdf6e3"), 20.0 * S, Color(0, 0, 0, 0.3), 2)
	var sel_r := selected / 9
	var sel_c := selected % 9
	var sel_cage := int(cage_of[selected]) if selected >= 0 else -1
	var sel_val := int(values[selected]) if selected >= 0 else 0
	var live_bad := _conflicts()
	for i in 81:
		var r := i / 9
		var c := i % 9
		var rect := Rect2(br.position + Vector2(c * cs, r * cs), Vector2(cs, cs))
		var bg := Color(CAGE_TINTS[int(cage_of[i]) % CAGE_TINTS.size()])
		if r == sel_r or c == sel_c or (r / 3 == sel_r / 3 and c / 3 == sel_c / 3):
			bg = bg.lerp(Color("#cfe8d8"), 0.55)
		if int(cage_of[i]) == sel_cage:
			bg = bg.lerp(Color("#ffe3a3"), 0.65)
		if sel_val > 0 and int(values[i]) == sel_val:
			bg = Color("#ffe3a3")
		if i == selected:
			bg = Color("#ffd166")
		draw_rect(rect, bg)
	# thin grid + thick box lines
	for k in 10:
		var thick := k % 3 == 0
		var w := (4.5 if thick else 1.4) * S
		var colr := Color("#241436") if thick else Color(0.15, 0.1, 0.25, 0.3)
		draw_line(br.position + Vector2(k * cs, 0), br.position + Vector2(k * cs, br.size.y), colr, w)
		draw_line(br.position + Vector2(0, k * cs), br.position + Vector2(br.size.x, k * cs), colr, w)
	# dashed cage borders (inset segments where neighbour cage differs)
	var dash_col := Color("#8e44ad")
	for i in 81:
		var r := i / 9
		var c := i % 9
		var rect := Rect2(br.position + Vector2(c * cs, r * cs), Vector2(cs, cs)).grow(-4.5 * S)
		var id := int(cage_of[i])
		var sides := [
			[Vector2(0, -1), rect.position, Vector2(rect.end.x, rect.position.y)],
			[Vector2(0, 1), Vector2(rect.position.x, rect.end.y), rect.end],
			[Vector2(-1, 0), rect.position, Vector2(rect.position.x, rect.end.y)],
			[Vector2(1, 0), Vector2(rect.end.x, rect.position.y), rect.end],
		]
		for side in sides:
			var d: Vector2 = side[0]
			var nr := r + int(d.y)
			var nc := c + int(d.x)
			if nr < 0 or nr > 8 or nc < 0 or nc > 8 or int(cage_of[nr * 9 + nc]) != id:
				var a: Vector2 = side[1]
				var b: Vector2 = side[2]
				for seg in 4:
					var p0 := a.lerp(b, seg / 4.0 + 0.04)
					var p1 := a.lerp(b, seg / 4.0 + 0.19)
					draw_line(p0, p1, dash_col, 2.6 * S)
	# cage sum labels + digits + notes
	for cage_v in cages:
		var label: int = int(cage_v["label"])
		var rect := Rect2(br.position + Vector2((label % 9) * cs, (label / 9) * cs), Vector2(cs, cs))
		text_left(str(int(cage_v["sum"])), rect.position + Vector2(7.0 * S, 13.0 * S), cs * 0.3, Color("#8e44ad"))
	for i in 81:
		var p := cell_center(i)
		var v := int(values[i])
		if v > 0:
			var colr := Color("#241436") if given[i] else Color("#1b6e8c")
			if live_bad.has(i) or (bad_cells.has(i) and check_flash > 0.0):
				colr = Color("#d90429")
			text_center(str(v), p + Vector2(0, cs * 0.06), cs * 0.58, colr, cs)
		elif int(notes[i]) > 0:
			for d in range(1, 10):
				if int(notes[i]) & (1 << (d - 1)) != 0:
					var np := p + Vector2(((d - 1) % 3 - 1) * cs * 0.29, (((d - 1) / 3) - 1) * cs * 0.29 + cs * 0.05)
					text_center(str(d), np, cs * 0.24, Color(0.3, 0.2, 0.4, 0.75), cs * 0.32)
	# controls: notes / erase / check / hint
	var cy := br.end.y + 30.0 * S
	var bw := (W - 2.0 * margin() - 36.0 * S) / 4.0
	add_button("notes", Rect2(margin(), cy, bw, 68.0 * S), "NOTES " + ("ON" if notes_mode else "OFF"), col("accent") if notes_mode else Color(1, 1, 1, 0.2), Color.WHITE, 24.0)
	add_button("erase", Rect2(margin() + (bw + 12.0 * S), cy, bw, 68.0 * S), "ERASE", Color(1, 1, 1, 0.2), Color.WHITE, 24.0)
	add_button("check", Rect2(margin() + (bw + 12.0 * S) * 2.0, cy, bw, 68.0 * S), "CHECK", col("accent2"), Color("#2a2000"), 24.0)
	add_button("hint", Rect2(margin() + (bw + 12.0 * S) * 3.0, cy, bw, 68.0 * S), "HINT x" + str(hints_left), Color(1, 1, 1, 0.2) if hints_left > 0 else Color(0, 0, 0, 0.3), Color.WHITE, 24.0)
	var pad_y := cy + 92.0 * S
	var btn := (W - 2.0 * margin() - 8.0 * 10.0 * S) / 9.0
	var placed: Array = []
	for d in 10:
		placed.append(0)
	for i in 81:
		if int(values[i]) == int(solution[i]) and int(values[i]) > 0:
			placed[int(values[i])] += 1
	for d in range(1, 10):
		var x := margin() + (d - 1) * (btn + 10.0 * S)
		var done := int(placed[d]) >= 9
		add_button("num" + str(d), Rect2(x, pad_y, btn, 92.0 * S), str(d), Color(0, 0, 0, 0.35) if done else col("accent"), Color(1, 1, 1, 0.45) if done else Color.WHITE, 40.0)
		if not done:
			text_center(str(9 - int(placed[d])) + " left", Vector2(x + btn / 2.0, pad_y + 112.0 * S), 20.0 * S, Color(1, 1, 1, 0.85), btn + 16.0 * S)
