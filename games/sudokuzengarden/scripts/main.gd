extends "res://scripts/framework.gd"
# Sudoku Zen Garden — a calm 9x9 sudoku with notes, hints and three mistakes.

var solution: Array = [] # 81 ints 1-9
var values: Array = [] # 81 ints, 0 = empty
var given: Array = [] # 81 bools
var notes: Array = [] # 81 ints, bitmask of digits 1-9
var selected: int = 40
var notes_mode: bool = false
var mistakes: int = 0
var hints_left: int = 3
var elapsed: float = 0.0
var ended: bool = false
var wrong_flash: float = 0.0
var last_placed: int = -1

func config() -> Dictionary:
	return {
		"title": "Sudoku Zen Garden",
		"tagline": "Breathe in, breathe out, fill the grid.",
		"howto": "Tap a cell, then tap a number to fill it. Every row, column and 3x3 box must contain 1 to 9 exactly once.\n\nUse NOTES mode to pencil in candidates, ERASE to clear a cell, and HINT when you are stuck (3 per puzzle). Three mistakes end the game — stay zen!",
		"seed": 1505, "sfx_base": 520.0,
		"music_notes": [261.6, 329.6, 392.0, 440.0, 392.0, 329.6],
		"palette": {"bg_top": Color("#264653"), "bg_bottom": Color("#2a9d8f"), "accent": Color("#e9c46a"), "accent2": Color("#f4a261"), "panel": Color("#1d3557")},
	}

func board_rect() -> Rect2:
	var side := minf(W - 2.0 * margin(), H - top_y() - 470.0 * S)
	return Rect2(W / 2.0 - side / 2.0, top_y() + 138.0 * S, side, side)

func cell_size() -> float:
	return board_rect().size.x / 9.0

func cell_center(i: int) -> Vector2:
	var br := board_rect()
	var cs := cell_size()
	return br.position + Vector2(((i % 9) + 0.5) * cs, ((i / 9) + 0.5) * cs)

func game_start() -> void:
	mistakes = 0
	hints_left = 3
	elapsed = 0.0
	ended = false
	notes_mode = false
	wrong_flash = 0.0
	last_placed = -1
	_generate()
	# select the first empty cell
	selected = 40
	for i in 81:
		if int(values[i]) == 0:
			selected = i
			break
	set_hint("Tap a cell, then a number")

func _generate() -> void:
	# pattern-based solved grid with shuffled digits, bands, stacks, rows, cols
	var digits := [1, 2, 3, 4, 5, 6, 7, 8, 9]
	digits.shuffle()
	var row_order := _shuffled_bands()
	var col_order := _shuffled_bands()
	var transpose := rng.randf() < 0.5
	solution.clear()
	for r in 9:
		for c in 9:
			var sr: int = row_order[r]
			var sc: int = col_order[c]
			if transpose:
				var tmp := sr
				sr = sc
				sc = tmp
			var v := (sr * 3 + sr / 3 + sc) % 9
			solution.append(int(digits[v]))
	values = solution.duplicate()
	given.clear()
	notes.clear()
	for i in 81:
		given.append(true)
		notes.append(0)
	# remove cells down to the difficulty target (symmetric pairs look nicer)
	var keep := clampi(40 - level * 3, 24, 40)
	var order: Array = []
	for i in 81:
		order.append(i)
	order.shuffle()
	var remaining := 81
	for i in order:
		if remaining <= keep:
			break
		var mirror := 80 - int(i)
		if int(values[i]) != 0:
			values[i] = 0
			given[i] = false
			remaining -= 1
		if remaining > keep and mirror != int(i) and int(values[mirror]) != 0:
			values[mirror] = 0
			given[mirror] = false
			remaining -= 1

func _shuffled_bands() -> Array:
	var bands := [0, 1, 2]
	bands.shuffle()
	var out: Array = []
	for b in bands:
		var inner := [0, 1, 2]
		inner.shuffle()
		for k in inner:
			out.append(int(b) * 3 + int(k))
	return out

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
			_erase()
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
		KEY_LEFT, KEY_A:
			c = maxi(0, c - 1)
		KEY_RIGHT, KEY_D:
			c = mini(8, c + 1)
		KEY_UP, KEY_W:
			r = maxi(0, r - 1)
		KEY_DOWN, KEY_S:
			r = mini(8, r + 1)
		KEY_N:
			notes_mode = not notes_mode
		KEY_H:
			_use_hint()
		KEY_BACKSPACE, KEY_DELETE, KEY_0:
			_erase()
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9:
			_enter_digit(keycode - KEY_0)
	selected = r * 9 + c

func _enter_digit(d: int) -> void:
	if selected < 0 or given[selected]:
		play_sfx("hit", 0.8)
		return
	if notes_mode:
		if int(values[selected]) != 0:
			return
		notes[selected] = int(notes[selected]) ^ (1 << (d - 1))
		play_sfx("pop", 1.3)
		return
	if int(values[selected]) == d:
		return
	values[selected] = d
	notes[selected] = 0
	last_placed = selected
	if d == int(solution[selected]):
		add_score(10)
		play_sfx("match", 1.05)
		burst(cell_center(selected), col("accent"), 8, 130.0)
		_clear_peer_notes(selected, d)
		_check_complete()
	else:
		mistakes += 1
		wrong_flash = 0.6
		add_shake(5.0)
		play_sfx("hit", 0.75)
		floater(cell_center(selected), "Mistake " + str(mistakes) + "/3", Color("#ff8a8a"))
		if mistakes >= 3:
			ended = true
			finish_game(false, "Three mistakes — the garden gate closes. Breathe, and try the puzzle again.", "Out of Balance")

func _clear_peer_notes(idx: int, d: int) -> void:
	var r := idx / 9
	var c := idx % 9
	for i in 81:
		var ir := i / 9
		var ic := i % 9
		if ir == r or ic == c or (ir / 3 == r / 3 and ic / 3 == c / 3):
			notes[i] = int(notes[i]) & ~(1 << (d - 1))

func _erase() -> void:
	if selected < 0 or given[selected]:
		return
	values[selected] = 0
	notes[selected] = 0
	play_sfx("pop", 0.85)

func _use_hint() -> void:
	if hints_left <= 0:
		set_hint("No hints left — trust the garden")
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
	burst(cell_center(target), col("accent2"), 14, 180.0)
	floater(cell_center(target), "Hint used", col("accent2"))
	_clear_peer_notes(target, int(solution[target]))
	_check_complete()

func _check_complete() -> void:
	for i in 81:
		if int(values[i]) != int(solution[i]):
			return
	ended = true
	var bonus := maxi(0, 600 - int(elapsed) * 2) + hints_left * 50 + (3 - mistakes) * 50
	add_score(bonus)
	finish_game(true, "Puzzle complete in " + _time_str() + " with " + str(mistakes) + " mistake(s). Bonus +" + str(bonus) + "!", "Zen Master")

func _time_str() -> String:
	var mins := int(elapsed) / 60
	var secs := int(elapsed) % 60
	return str(mins) + ":" + ("0" if secs < 10 else "") + str(secs)

func game_update(delta: float) -> void:
	if wrong_flash > 0.0:
		wrong_flash -= delta
	if not ended:
		elapsed += delta

func setup_demo() -> void:
	score = 140
	mistakes = 1
	hints_left = 2
	elapsed = 187.0
	# fill a scattering of correct cells so the board looks mid-game
	var filled := 0
	for i in 81:
		if int(values[i]) == 0 and i % 3 == 0 and filled < 14:
			values[i] = int(solution[i])
			filled += 1
	# pencil notes in a few empty cells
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
	rr(Rect2(c - Vector2(r * 0.9, r * 0.9), Vector2(r * 1.8, r * 1.8)), Color("#fdf6e3"), r * 0.12, Color("#264653"), 3)
	var sample := [[5, 3, 0], [0, 7, 0], [0, 0, 9]]
	var cs := r * 0.6
	for y in 3:
		for x in 3:
			var p := c + Vector2((x - 1) * cs, (y - 1) * cs)
			rr(Rect2(p - Vector2(cs, cs) / 2.0, Vector2(cs, cs)).grow(-2.0), Color("#fdf6e3"), 4.0, Color(0.15, 0.27, 0.33, 0.45), 2)
			if sample[y][x] > 0:
				text_center(str(sample[y][x]), p, r * 0.38, Color("#264653"), cs)
	draw_circle(c + Vector2(r * 0.82, -r * 0.82), r * 0.3, Color("#2a9d8f"))
	draw_circle(c + Vector2(r * 0.82, -r * 0.82), r * 0.17, Color("#57cc6a"))

func _draw_decor() -> void:
	# raked-sand rings behind the board
	var bc := board_rect().get_center()
	for i in 5:
		draw_arc(bc, board_rect().size.x * (0.62 + i * 0.09), 0, TAU, 64, Color(1, 1, 1, 0.07), 7.0 * S)
	# bamboo stalks at the edges
	for side in [-1.0, 1.0]:
		for k in 2:
			var x := (14.0 + k * 26.0) * S if side < 0.0 else W - (14.0 + k * 26.0) * S
			var sway := sin(time * 0.9 + k * 1.7 + side) * 5.0 * S
			var y := H
			while y > -80.0 * S:
				draw_rect(Rect2(x + sway * (H - y) / H - 8.0 * S, y - 118.0 * S, 16.0 * S, 112.0 * S), Color(0.18, 0.5, 0.32, 0.75))
				y -= 124.0 * S
			for i in 5:
				var ly := H * (0.12 + i * 0.2)
				var dir: float = -side
				draw_colored_polygon(PackedVector2Array([Vector2(x, ly), Vector2(x + dir * 58.0 * S, ly - 20.0 * S), Vector2(x + dir * 12.0 * S, ly + 8.0 * S)]), Color(0.24, 0.62, 0.38, 0.8))
	# stepping stones along the bottom
	for i in 5:
		var p := Vector2(W * (0.14 + i * 0.18), H - 34.0 * S)
		draw_circle(p, 30.0 * S, Color(0, 0, 0, 0.18))
		draw_circle(p + Vector2(0, -4) * S, 27.0 * S, Color("#8d99ae"))
		draw_circle(p + Vector2(-8, -12) * S, 12.0 * S, Color("#aeb8c6"))

func game_draw() -> void:
	_draw_decor()
	var br := board_rect()
	var cs := cell_size()
	rr(br.grow(12.0 * S), Color("#fdf6e3"), 20.0 * S, Color(0, 0, 0, 0.3), 2)
	var sel_r := selected / 9
	var sel_c := selected % 9
	var sel_val := int(values[selected]) if selected >= 0 else 0
	# cell backgrounds: row/col/box + same-number highlights
	for i in 81:
		var r := i / 9
		var c := i % 9
		var rect := Rect2(br.position + Vector2(c * cs, r * cs), Vector2(cs, cs))
		var bg := Color("#fdf6e3")
		if (r / 3 + c / 3) % 2 == 1:
			bg = Color("#f3e9cf")
		if r == sel_r or c == sel_c or (r / 3 == sel_r / 3 and c / 3 == sel_c / 3):
			bg = Color("#d9ecdd")
		if sel_val > 0 and int(values[i]) == sel_val:
			bg = Color("#ffe3a3")
		if i == selected:
			bg = Color("#ffd166") if wrong_flash <= 0.0 else Color("#ff9e9e")
		draw_rect(rect, bg)
	# grid lines
	for k in 10:
		var thick := k % 3 == 0
		var w := (4.5 if thick else 1.6) * S
		var colr := Color("#264653") if thick else Color(0.15, 0.27, 0.33, 0.35)
		draw_line(br.position + Vector2(k * cs, 0), br.position + Vector2(k * cs, br.size.y), colr, w)
		draw_line(br.position + Vector2(0, k * cs), br.position + Vector2(br.size.x, k * cs), colr, w)
	# digits + notes
	for i in 81:
		var p := cell_center(i)
		var v := int(values[i])
		if v > 0:
			var colr := Color("#1d3557") if given[i] else Color("#1b7a6e")
			if v != int(solution[i]):
				colr = Color("#d90429")
			text_center(str(v), p, cs * 0.62, colr, cs)
		elif int(notes[i]) > 0:
			for d in range(1, 10):
				if int(notes[i]) & (1 << (d - 1)) != 0:
					var np := p + Vector2(((d - 1) % 3 - 1) * cs * 0.3, (((d - 1) / 3) - 1) * cs * 0.3)
					text_center(str(d), np, cs * 0.26, Color(0.2, 0.35, 0.4, 0.75), cs * 0.34)
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	chip(Rect2(margin(), top_y() + 70.0 * S, 210.0 * S, 54.0 * S), "TIME  " + _time_str(), 26.0)
	chip(Rect2(W - margin() - 250.0 * S, top_y() + 70.0 * S, 250.0 * S, 54.0 * S), "MISTAKES  " + str(mistakes) + "/3", 25.0)
	# controls: notes / erase / hint
	var cy := br.end.y + 30.0 * S
	var bw := (W - 2.0 * margin() - 24.0 * S) / 3.0
	add_button("notes", Rect2(margin(), cy, bw, 68.0 * S), "NOTES " + ("ON" if notes_mode else "OFF"), col("accent2") if notes_mode else Color(1, 1, 1, 0.2), Color.WHITE, 27.0)
	add_button("erase", Rect2(margin() + bw + 12.0 * S, cy, bw, 68.0 * S), "ERASE", Color(1, 1, 1, 0.2), Color.WHITE, 27.0)
	add_button("hint", Rect2(margin() + (bw + 12.0 * S) * 2.0, cy, bw, 68.0 * S), "HINT x" + str(hints_left), Color(1, 1, 1, 0.2) if hints_left > 0 else Color(0, 0, 0, 0.3), Color.WHITE, 27.0)
	# number pad
	var pad_y := cy + 92.0 * S
	var pad_w := W - 2.0 * margin()
	var btn := (pad_w - 8.0 * 10.0 * S) / 9.0
	# remaining counts
	var placed: Array = []
	for d in 10:
		placed.append(0)
	for i in 81:
		if int(values[i]) == int(solution[i]) and int(values[i]) > 0:
			placed[int(values[i])] += 1
	for d in range(1, 10):
		var x := margin() + (d - 1) * (btn + 10.0 * S)
		var done := int(placed[d]) >= 9
		add_button("num" + str(d), Rect2(x, pad_y, btn, 92.0 * S), str(d), Color(0, 0, 0, 0.35) if done else col("accent"), Color(1, 1, 1, 0.45) if done else Color("#3a2a00"), 40.0)
		if not done:
			text_center(str(9 - int(placed[d])) + " left", Vector2(x + btn / 2.0, pad_y + 112.0 * S), 20.0 * S, Color(1, 1, 1, 0.85), btn + 16.0 * S)
