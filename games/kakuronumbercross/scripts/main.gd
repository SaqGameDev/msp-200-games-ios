extends "res://scripts/framework.gd"
# Kakuro Number Cross — real kakuro: clue sums, digits 1-9, no repeat in a run.
# Puzzles are built from a designed solution grid; clue sums are computed from it,
# so every puzzle is guaranteed solvable. Winning is rule-based (all runs satisfied).

const LAYOUTS := [
	["######", "#....#", "#....#", "#....#", "#....#", "######"],
	["#######", "#.....#", "#.....#", "#..#..#", "#.....#", "#.....#", "#######"],
	["########", "#......#", "#......#", "#..#...#", "#...#..#", "#......#", "#......#", "########"],
	["#########", "#.......#", "#.......#", "#....#..#", "#.......#", "#..#....#", "#.......#", "#.......#", "#########"],
	["#########", "#.......#", "#.......#", "#.......#", "#...#...#", "#.......#", "#.......#", "#.......#", "#########"],
	["##########", "#........#", "#........#", "#.....#..#", "#........#", "#........#", "#..#..#..#", "#........#", "#........#", "##########"],
	["##########", "#........#", "#........#", "#..#.....#", "#........#", "#....#...#", "#........#", "#........#", "#........#", "##########"],
]
# Digit permutations applied to the base pattern (keeps runs repeat-free).
const PERMS := [
	[4, 1, 7, 2, 9, 3, 8, 5, 6], [2, 8, 5, 1, 6, 9, 3, 7, 4], [9, 3, 6, 8, 2, 5, 1, 4, 7],
	[5, 7, 1, 4, 8, 2, 9, 6, 3], [8, 2, 9, 6, 3, 7, 4, 1, 5], [3, 6, 4, 9, 1, 8, 5, 2, 7],
	[7, 5, 2, 3, 6, 4, 8, 9, 1],
]

var n: int = 6
var white: Array = [] # n*n bool
var solution: Array = [] # n*n int (0 on black)
var values: Array = []
var given: Array = []
var notes: Array = []
var runs: Array = [] # {cells:Array[int], clue:int, horiz:bool, clue_cell:int}
var cell_runs: Array = [] # per cell: [run_idx_h, run_idx_v] or -1
var selected: int = -1
var notes_mode: bool = false
var checks: int = 0
var elapsed: float = 0.0
var ended: bool = false
var bad_cells: Dictionary = {}
var good_runs: Dictionary = {}
var rewarded_runs: Dictionary = {}
var check_flash: float = 0.0

func config() -> Dictionary:
	return {
		"title": "Kakuro Number Cross",
		"tagline": "Crossword sums with digits 1 to 9!",
		"howto": "Fill every white cell with a digit 1-9. Each run of white cells must add up to the clue beside it: the number at the top-right of a black cell is the sum of the run to its RIGHT, the number at the bottom-left is the sum of the run BELOW.\n\nNo digit may repeat inside one run. Tap a cell, then a digit. Use NOTES to pencil candidates and CHECK to highlight mistakes. Early puzzles give a few starter digits; grids grow as you level up.",
		"seed": 14666, "sfx_base": 494.0,
		"music_notes": [293.7, 349.2, 440.0, 523.3, 440.0, 349.2],
		"palette": {"bg_top": Color("#1c2340"), "bg_bottom": Color("#2e3a67"), "accent": Color("#ffb703"), "accent2": Color("#4cc9f0"), "panel": Color("#232c4e")},
		"over_demo": "The sums did not add up this time — check the clues and cross again!",
	}

func board_rect() -> Rect2:
	var side := minf(W - 2.0 * margin(), H - top_y() - 460.0 * S)
	return Rect2(W / 2.0 - side / 2.0, top_y() + 150.0 * S, side, side)

func cell_size() -> float:
	return board_rect().size.x / float(n)

func cell_center(i: int) -> Vector2:
	var br := board_rect()
	var cs := cell_size()
	return br.position + Vector2(((i % n) + 0.5) * cs, ((i / n) + 0.5) * cs)

func game_start() -> void:
	checks = 0
	elapsed = 0.0
	ended = false
	notes_mode = false
	bad_cells.clear()
	good_runs.clear()
	rewarded_runs.clear()
	check_flash = 0.0
	_build_puzzle((level - 1) % LAYOUTS.size())
	selected = -1
	for i in n * n:
		if white[i] and not given[i]:
			selected = i
			break
	set_hint("Tap a white cell, then a digit")

func _build_puzzle(idx: int) -> void:
	var layout: Array = LAYOUTS[idx]
	n = layout.size()
	white.clear()
	solution.clear()
	values.clear()
	given.clear()
	notes.clear()
	var perm: Array = PERMS[idx]
	for r in n:
		var row: String = str(layout[r])
		for c in n:
			var is_w := row.substr(c, 1) == "."
			white.append(is_w)
			var base := (2 * r + 4 * c) % 9
			solution.append(int(perm[base]) if is_w else 0)
			values.append(0)
			given.append(false)
			notes.append(0)
	# derive runs + clues from the solution
	runs.clear()
	cell_runs.clear()
	for i in n * n:
		cell_runs.append([-1, -1])
	for r in n:
		var c := 0
		while c < n:
			if white[r * n + c]:
				var cells: Array = []
				var sum := 0
				while c < n and white[r * n + c]:
					cells.append(r * n + c)
					sum += int(solution[r * n + c])
					c += 1
				var ri := runs.size()
				runs.append({"cells": cells, "clue": sum, "horiz": true, "clue_cell": r * n + int(cells[0]) % n - 1})
				for cell in cells:
					cell_runs[cell][0] = ri
			else:
				c += 1
	for c in n:
		var r := 0
		while r < n:
			if white[r * n + c]:
				var cells: Array = []
				var sum := 0
				while r < n and white[r * n + c]:
					cells.append(r * n + c)
					sum += int(solution[r * n + c])
					r += 1
				var ri := runs.size()
				runs.append({"cells": cells, "clue": sum, "horiz": false, "clue_cell": (int(cells[0]) / n - 1) * n + c})
				for cell in cells:
					cell_runs[cell][1] = ri
			else:
				r += 1
	# starter digits on early puzzles, fading out as grids grow
	var starters := clampi(6 - idx, 0, 5)
	if starters > 0:
		var whites: Array = []
		for i in n * n:
			if white[i]:
				whites.append(i)
		for k in starters:
			var cell: int = int(whites[(k * whites.size()) / starters + k % 3])
			values[cell] = int(solution[cell])
			given[cell] = true

func _run_state(ri: int) -> Dictionary:
	# {filled, sum, dup_cells, complete, ok}
	var run: Dictionary = runs[ri]
	var seen: Dictionary = {}
	var dups: Array = []
	var filled := 0
	var sum := 0
	for cell in run["cells"]:
		var v := int(values[cell])
		if v > 0:
			filled += 1
			sum += v
			if seen.has(v):
				dups.append(cell)
				dups.append(int(seen[v]))
			else:
				seen[v] = cell
	var complete := filled == (run["cells"] as Array).size()
	return {"filled": filled, "sum": sum, "dups": dups, "complete": complete,
		"ok": complete and sum == int(run["clue"]) and dups.is_empty()}

func _all_solved() -> bool:
	for ri in runs.size():
		if not bool(_run_state(ri)["ok"]):
			return false
	return true

func _validate_solution() -> bool:
	# Logic self-check: the designed solution satisfies every run exactly.
	var saved := values.duplicate()
	values = solution.duplicate()
	var ok := _all_solved()
	values = saved
	return ok

func game_press(pos: Vector2) -> void:
	if ended:
		return
	var br := board_rect()
	if br.has_point(pos):
		var cs := cell_size()
		var cx := clampi(int((pos.x - br.position.x) / cs), 0, n - 1)
		var cy := clampi(int((pos.y - br.position.y) / cs), 0, n - 1)
		var i := cy * n + cx
		if white[i]:
			selected = i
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
				bad_cells.erase(selected)
				play_sfx("pop", 0.85)
			return true
		"check":
			_do_check()
			return true
	return false

func game_key(keycode: int, pressed: bool) -> void:
	if not pressed or ended or selected < 0:
		return
	var r := selected / n
	var c := selected % n
	match keycode:
		KEY_LEFT, KEY_A: c = maxi(0, c - 1)
		KEY_RIGHT, KEY_D: c = mini(n - 1, c + 1)
		KEY_UP, KEY_W: r = maxi(0, r - 1)
		KEY_DOWN, KEY_S: r = mini(n - 1, r + 1)
		KEY_N: notes_mode = not notes_mode
		KEY_C: _do_check()
		KEY_BACKSPACE, KEY_DELETE, KEY_0: game_button("erase")
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9:
			_enter_digit(keycode - KEY_0)
			return
	if white[r * n + c]:
		selected = r * n + c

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
	bad_cells.erase(selected)
	play_sfx("pop", 1.05)
	# reward newly completed correct runs
	for ri in cell_runs[selected]:
		if int(ri) >= 0 and not rewarded_runs.has(ri) and bool(_run_state(int(ri))["ok"]):
			rewarded_runs[ri] = true
			good_runs[ri] = true
			add_score(25)
			play_sfx("match", 1.1)
			burst(cell_center(selected), col("accent2"), 10, 150.0)
			floater(cell_center(selected) + Vector2(0, -30.0 * S), "Run +25", col("accent2"))
	if _all_solved():
		ended = true
		var bonus := maxi(100, 700 - int(elapsed) * 2 - checks * 40)
		add_score(bonus)
		finish_game(true, "Every run adds up! Solved in " + _time_str() + " with " + str(checks) + " check(s). Bonus +" + str(bonus) + "!", "Cross Complete")

func _do_check() -> void:
	checks += 1
	bad_cells.clear()
	good_runs.clear()
	check_flash = 2.5
	var problems := 0
	for ri in runs.size():
		var st := _run_state(ri)
		if bool(st["ok"]):
			good_runs[ri] = true
		elif bool(st["complete"]):
			problems += 1
			for cell in runs[ri]["cells"]:
				if not given[cell]:
					bad_cells[cell] = true
		for cell in st["dups"]:
			bad_cells[cell] = true
			problems += 1
	if problems == 0:
		set_hint("No mistakes found — keep going!")
		play_sfx("coin", 1.1)
	else:
		set_hint("Highlighted cells break a run rule")
		play_sfx("hit", 0.85)
		add_shake(4.0)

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
	score = 175
	checks = 1
	elapsed = 142.0
	# fill about half the white cells with the solution, pencil notes in others
	var whites: Array = []
	for i in n * n:
		if white[i]:
			whites.append(i)
	for k in whites.size():
		var i: int = int(whites[k])
		if given[i]:
			continue
		if k % 2 == 0:
			values[i] = int(solution[i])
		elif k % 5 == 1:
			var mask := 0
			for d in [int(solution[i]), (int(solution[i]) % 9) + 1]:
				mask |= 1 << (d - 1)
			notes[i] = mask
	for ri in runs.size():
		if bool(_run_state(ri)["ok"]):
			good_runs[ri] = true
			rewarded_runs[ri] = true
	for i in whites:
		if int(values[i]) == 0:
			selected = int(i)
			break

# ---------- drawing ----------
func draw_emblem(c: Vector2, r: float) -> void:
	rr(Rect2(c - Vector2(r * 0.92, r * 0.92), Vector2(r * 1.84, r * 1.84)), Color("#fdf6e3"), r * 0.1, Color("#1c2340"), 3)
	var cs := r * 0.613
	var clues := [[0, 17], [11, 0]]
	var digits := [[8, 9], [3, 8]]
	for y in 3:
		for x in 3:
			var rect := Rect2(c + Vector2((x - 1.5) * cs, (y - 1.5) * cs), Vector2(cs, cs))
			if x == 0 or y == 0:
				draw_rect(rect, Color("#232c4e"))
				draw_line(rect.position, rect.end, Color(1, 1, 1, 0.5), 2.5)
				if x > 0:
					text_center(str(clues[0][x - 1]), rect.position + Vector2(cs * 0.68, cs * 0.3), r * 0.3, Color.WHITE, cs)
				if y > 0:
					text_center(str(clues[1][y - 1]), rect.position + Vector2(cs * 0.32, cs * 0.72), r * 0.3, col("accent"), cs)
			else:
				draw_rect(rect, Color("#fdf6e3"))
				text_center(str(digits[y - 1][x - 1]), rect.get_center(), r * 0.42, Color("#1c2340"), cs)
	draw_circle(c + Vector2(r * 0.86, -r * 0.86), r * 0.3, col("accent"))
	text_center("+", c + Vector2(r * 0.86, -r * 0.86), r * 0.42, Color("#1c2340"), r * 0.6)

func game_draw() -> void:
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	chip(Rect2(margin(), top_y() + 70.0 * S, 200.0 * S, 54.0 * S), "TIME  " + _time_str(), 26.0)
	var filled := 0
	var total := 0
	for i in n * n:
		if white[i]:
			total += 1
			if int(values[i]) > 0:
				filled += 1
	chip(Rect2(W - margin() - 240.0 * S, top_y() + 70.0 * S, 240.0 * S, 54.0 * S), "FILLED  " + str(filled) + "/" + str(total), 25.0)
	var br := board_rect()
	var cs := cell_size()
	rr(br.grow(12.0 * S), Color("#141a30"), 20.0 * S, Color(1, 1, 1, 0.3), 2)
	# selected cell's runs highlighted
	var sel_runs: Array = cell_runs[selected] if selected >= 0 else [-1, -1]
	var in_sel_run: Dictionary = {}
	for ri in sel_runs:
		if int(ri) >= 0:
			for cell in runs[int(ri)]["cells"]:
				in_sel_run[cell] = true
	# clue lookup per black cell: [right_clue, down_clue, right_run, down_run]
	var clue_of: Dictionary = {}
	for ri in runs.size():
		var cc: int = int(runs[ri]["clue_cell"])
		if not clue_of.has(cc):
			clue_of[cc] = [-1, -1, -1, -1]
		if bool(runs[ri]["horiz"]):
			clue_of[cc][0] = int(runs[ri]["clue"])
			clue_of[cc][2] = ri
		else:
			clue_of[cc][1] = int(runs[ri]["clue"])
			clue_of[cc][3] = ri
	for i in n * n:
		var r := i / n
		var c := i % n
		var rect := Rect2(br.position + Vector2(c * cs, r * cs), Vector2(cs, cs))
		if not white[i]:
			draw_rect(rect, Color("#232c4e"))
			if clue_of.has(i):
				var cl: Array = clue_of[i]
				draw_line(rect.position + Vector2(2, 2), rect.end - Vector2(2, 2), Color(1, 1, 1, 0.45), 2.0 * S)
				if int(cl[0]) >= 0:
					var colr := Color("#7be495") if good_runs.has(int(cl[2])) else Color.WHITE
					text_center(str(cl[0]), rect.position + Vector2(cs * 0.7, cs * 0.27), cs * 0.34, colr, cs * 0.62)
				if int(cl[1]) >= 0:
					var colr2 := Color("#7be495") if good_runs.has(int(cl[3])) else col("accent")
					text_center(str(cl[1]), rect.position + Vector2(cs * 0.3, cs * 0.75), cs * 0.34, colr2, cs * 0.62)
		else:
			var bg := Color("#fdf6e3")
			if in_sel_run.has(i):
				bg = Color("#d7ecff")
			if bad_cells.has(i) and check_flash > 0.0:
				bg = Color("#ffb3b3")
			if i == selected:
				bg = Color("#ffd166")
			draw_rect(rect, bg)
			var v := int(values[i])
			if v > 0:
				var colr := Color("#5a4a1a") if given[i] else Color("#1c4ed8")
				if bad_cells.has(i) and check_flash > 0.0:
					colr = Color("#c0392b")
				text_center(str(v), rect.get_center(), cs * 0.58, colr, cs)
				if given[i]:
					draw_circle(rect.position + Vector2(cs * 0.14, cs * 0.14), cs * 0.055, Color("#5a4a1a", 0.7))
			elif int(notes[i]) > 0:
				for d in range(1, 10):
					if int(notes[i]) & (1 << (d - 1)) != 0:
						var np := rect.get_center() + Vector2(((d - 1) % 3 - 1) * cs * 0.29, (((d - 1) / 3) - 1) * cs * 0.29)
						text_center(str(d), np, cs * 0.24, Color(0.25, 0.3, 0.45, 0.8), cs * 0.32)
	# grid lines
	for k in n + 1:
		draw_line(br.position + Vector2(k * cs, 0), br.position + Vector2(k * cs, br.size.y), Color(0.08, 0.1, 0.2, 0.55), 1.8 * S)
		draw_line(br.position + Vector2(0, k * cs), br.position + Vector2(br.size.x, k * cs), Color(0.08, 0.1, 0.2, 0.55), 1.8 * S)
	# controls
	var cy := br.end.y + 30.0 * S
	var bw := (W - 2.0 * margin() - 24.0 * S) / 3.0
	add_button("notes", Rect2(margin(), cy, bw, 68.0 * S), "NOTES " + ("ON" if notes_mode else "OFF"), col("accent2") if notes_mode else Color(1, 1, 1, 0.2), Color.WHITE if notes_mode else Color.WHITE, 27.0)
	add_button("erase", Rect2(margin() + bw + 12.0 * S, cy, bw, 68.0 * S), "ERASE", Color(1, 1, 1, 0.2), Color.WHITE, 27.0)
	add_button("check", Rect2(margin() + (bw + 12.0 * S) * 2.0, cy, bw, 68.0 * S), "CHECK", col("accent"), Color("#2a1e00"), 27.0)
	var pad_y := cy + 92.0 * S
	var btn := (W - 2.0 * margin() - 8.0 * 10.0 * S) / 9.0
	for d in range(1, 10):
		var x := margin() + (d - 1) * (btn + 10.0 * S)
		add_button("num" + str(d), Rect2(x, pad_y, btn, 92.0 * S), str(d), col("accent2") if notes_mode else col("accent"), Color("#10222e") if notes_mode else Color("#2a1e00"), 40.0)
	text_center("Right clue = run to the right   •   Bottom clue = run below", Vector2(W / 2.0, pad_y + 126.0 * S), 23.0 * S, Color(1, 1, 1, 0.8), W - 40.0 * S)
