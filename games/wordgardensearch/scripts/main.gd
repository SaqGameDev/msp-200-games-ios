extends "res://scripts/framework.gd"
# Word Garden Search — drag across letters to find the hidden garden words.

const WORD_POOL := ["ROSE", "TULIP", "DAISY", "SEED", "LEAF", "FERN", "MOSS", "VINE", "BLOOM", "PETAL", "HERB", "SOIL", "RAIN", "SUN", "BEE", "IVY", "LILY", "IRIS", "SAGE", "MINT", "POPPY", "ORCHID", "WILLOW", "GARDEN", "FLOWER", "MEADOW", "STREAM", "BUTTERFLY", "SUNFLOWER", "LAVENDER", "MARIGOLD", "DAFFODIL", "HONEYSUCKLE", "GREENHOUSE"]
const FILL := "EEEAAAIIIOOUNNRRTTLLSSGGDDCCMMPPBBHHFFYYWWKKVVXZJQ"
const WORD_COLORS := [Color("#ffb703"), Color("#ff8fab"), Color("#43e8c8"), Color("#ffd60a"), Color("#90e06a"), Color("#f15bb5"), Color("#4cc9f0"), Color("#ff9e5e"), Color("#c77dff"), Color("#2ee66b")]

var size: int = 8
var letters: Array = [] # rows of String
var words: Array = [] # {word, cells:Array[Vector2i], found, color}
var found_count: int = 0
var time_left: float = 180.0
var sel_start: Vector2i = Vector2i(-1, -1)
var sel_cells: Array = []
var selecting: bool = false
var cursor: Vector2i = Vector2i(0, 0)
var kb_anchor: Vector2i = Vector2i(-1, -1)
var ended: bool = false
var wrong_flash: float = 0.0

func config() -> Dictionary:
	return {
		"title": "Word Garden Search",
		"tagline": "Find the garden words hiding in the letters!",
		"howto": "Drag in a straight line across letters — across, down or diagonally — to select a word from the list. Release to check it.\n\nFind every hidden garden word before the timer runs out. Later levels grow bigger grids with more, longer words!",
		"seed": 1404, "sfx_base": 620.0,
		"music_notes": [440.0, 523.3, 587.3, 659.3, 587.3, 523.3],
		"palette": {"bg_top": Color("#1e4620"), "bg_bottom": Color("#4a7c2f"), "accent": Color("#ffb703"), "accent2": Color("#ff8fab"), "panel": Color("#24471f")},
	}

func grid_rect() -> Rect2:
	var w := W - 2.0 * margin()
	var y := top_y() + 150.0 * S
	var max_h := H - y - 330.0 * S
	var side := minf(w, max_h)
	return Rect2(W / 2.0 - side / 2.0, y, side, side)

func cell_size() -> float:
	return grid_rect().size.x / float(size)

func cell_center(cell: Vector2i) -> Vector2:
	var gr := grid_rect()
	var cs := cell_size()
	return gr.position + Vector2((cell.x + 0.5) * cs, (cell.y + 0.5) * cs)

func cell_at(pos: Vector2) -> Vector2i:
	var gr := grid_rect()
	if not gr.has_point(pos):
		return Vector2i(-1, -1)
	var cs := cell_size()
	var cx := clampi(int((pos.x - gr.position.x) / cs), 0, size - 1)
	var cy := clampi(int((pos.y - gr.position.y) / cs), 0, size - 1)
	return Vector2i(cx, cy)

func game_start() -> void:
	size = mini(7 + level, 11)
	var want := mini(5 + level, 10)
	time_left = 150.0 + want * 22.0
	found_count = 0
	sel_start = Vector2i(-1, -1)
	sel_cells.clear()
	selecting = false
	kb_anchor = Vector2i(-1, -1)
	cursor = Vector2i(0, 0)
	ended = false
	wrong_flash = 0.0
	_generate(want)
	set_hint("Drag across letters to find a word!")

func _generate(want: int) -> void:
	letters.clear()
	for y in size:
		var row: Array = []
		for x in size:
			row.append("")
		letters.append(row)
	words.clear()
	# candidate words that fit, longest first for reliable placement
	var pool: Array = []
	for w in WORD_POOL:
		if w.length() <= size and w.length() >= 3 + mini(level / 2, 2):
			pool.append(w)
	pool.shuffle()
	pool.sort_custom(func(a, b): return a.length() > b.length())
	var dirs := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1), Vector2i(1, -1)]
	for w in pool:
		if words.size() >= want:
			break
		if _try_place(w, dirs):
			words.append({"word": w, "cells": _last_cells.duplicate(), "found": false, "color": words.size() % WORD_COLORS.size()})
	# if placement fell short, top up with short words
	if words.size() < mini(want, 5):
		for w in ["ROSE", "SEED", "LEAF", "FERN", "MOSS", "VINE", "BEE", "IVY", "SUN"]:
			if words.size() >= want:
				break
			var already := false
			for e in words:
				if str(e["word"]) == w:
					already = true
			if not already and _try_place(w, dirs):
				words.append({"word": w, "cells": _last_cells.duplicate(), "found": false, "color": words.size() % WORD_COLORS.size()})
	for y in size:
		for x in size:
			if str(letters[y][x]) == "":
				letters[y][x] = FILL[rng.randi_range(0, FILL.length() - 1)]

var _last_cells: Array = []

func _try_place(word: String, dirs: Array) -> bool:
	for attempt in 220:
		var dir: Vector2i = dirs[rng.randi_range(0, dirs.size() - 1)]
		var sx := rng.randi_range(0, size - 1)
		var sy := rng.randi_range(0, size - 1)
		var ex := sx + dir.x * (word.length() - 1)
		var ey := sy + dir.y * (word.length() - 1)
		if ex < 0 or ex >= size or ey < 0 or ey >= size:
			continue
		var ok := true
		var cells: Array = []
		for i in word.length():
			var cx := sx + dir.x * i
			var cy := sy + dir.y * i
			var existing := str(letters[cy][cx])
			if existing != "" and existing != word[i]:
				ok = false
				break
			cells.append(Vector2i(cx, cy))
		if not ok:
			continue
		for i in word.length():
			letters[cells[i].y][cells[i].x] = word[i]
		_last_cells = cells
		return true
	return false

func _line_cells(a: Vector2i, b: Vector2i) -> Array:
	var d := b - a
	if d == Vector2i.ZERO:
		return [a]
	var step := Vector2i(signi(d.x), signi(d.y))
	# snap to the dominant of the 8 directions
	var ang := atan2(float(d.y), float(d.x))
	var snapped := roundf(ang / (PI / 4.0)) * PI / 4.0
	step = Vector2i(roundi(cos(snapped)), roundi(sin(snapped)))
	var length := maxi(absi(d.x), absi(d.y))
	if step.x == 0:
		length = absi(d.y)
	elif step.y == 0:
		length = absi(d.x)
	else:
		length = mini(absi(d.x), absi(d.y)) if absi(d.x) != absi(d.y) else absi(d.x)
		length = maxi(length, 1)
	var cells: Array = []
	var cur := a
	for i in length + 1:
		if cur.x < 0 or cur.x >= size or cur.y < 0 or cur.y >= size:
			break
		cells.append(cur)
		cur += step
	return cells

func signi(v: int) -> int:
	return 1 if v > 0 else (-1 if v < 0 else 0)

func game_press(pos: Vector2) -> void:
	if ended:
		return
	var cell := cell_at(pos)
	if cell.x < 0:
		return
	selecting = true
	sel_start = cell
	cursor = cell
	sel_cells = [cell]
	play_sfx("pop", 1.2)

func game_drag(pos: Vector2, _relative: Vector2) -> void:
	if not selecting:
		return
	var gr := grid_rect()
	var clamped := Vector2(clampf(pos.x, gr.position.x + 2.0, gr.end.x - 2.0), clampf(pos.y, gr.position.y + 2.0, gr.end.y - 2.0))
	var cell := cell_at(clamped)
	if cell.x >= 0:
		sel_cells = _line_cells(sel_start, cell)
		cursor = cell

func game_release(_pos: Vector2) -> void:
	if selecting:
		_check_selection()
	selecting = false
	sel_cells.clear()
	sel_start = Vector2i(-1, -1)

func game_key(keycode: int, pressed: bool) -> void:
	if not pressed or ended:
		return
	match keycode:
		KEY_LEFT, KEY_A:
			cursor.x = maxi(0, cursor.x - 1)
		KEY_RIGHT, KEY_D:
			cursor.x = mini(size - 1, cursor.x + 1)
		KEY_UP, KEY_W:
			cursor.y = maxi(0, cursor.y - 1)
		KEY_DOWN, KEY_S:
			cursor.y = mini(size - 1, cursor.y + 1)
		KEY_SPACE, KEY_ENTER:
			if kb_anchor.x < 0:
				kb_anchor = cursor
				sel_cells = [cursor]
				play_sfx("pop", 1.2)
			else:
				sel_cells = _line_cells(kb_anchor, cursor)
				_check_selection()
				kb_anchor = Vector2i(-1, -1)
				sel_cells.clear()
			return
	if kb_anchor.x >= 0:
		sel_cells = _line_cells(kb_anchor, cursor)

func _check_selection() -> void:
	if sel_cells.size() < 2 or ended:
		return
	var text := ""
	for cell in sel_cells:
		text += str(letters[cell.y][cell.x])
	var reversed := ""
	for i in range(text.length() - 1, -1, -1):
		reversed += text[i]
	for e in words:
		if e["found"]:
			continue
		if str(e["word"]) == text or str(e["word"]) == reversed:
			e["found"] = true
			found_count += 1
			var pts := text.length() * 20
			add_score(pts)
			play_sfx("match", 1.1)
			var mid: Vector2i = sel_cells[sel_cells.size() / 2]
			burst(cell_center(mid), WORD_COLORS[int(e["color"])], 18, 240.0)
			floater(cell_center(mid), str(e["word"]) + " +" + str(pts), col("accent"))
			if found_count >= words.size():
				ended = true
				var bonus := int(time_left) * 2
				add_score(bonus)
				finish_game(true, "Every word found with " + str(int(time_left)) + "s to spare! Time bonus +" + str(bonus) + ".", "Garden Complete!")
			return
	wrong_flash = 0.45
	play_sfx("hit", 0.85)
	add_shake(3.0)

func game_update(delta: float) -> void:
	if wrong_flash > 0.0:
		wrong_flash -= delta
	if ended:
		return
	time_left -= delta
	if time_left <= 10.0 and time_left + delta > 10.0:
		set_hint("Only 10 seconds left!")
		play_sfx("hit", 1.4)
	if time_left <= 0.0:
		time_left = 0.0
		ended = true
		finish_game(false, "Time up! You found " + str(found_count) + " of " + str(words.size()) + " words. The garden keeps its secrets...", "Out of Time")

func setup_demo() -> void:
	score = 260
	time_left = 142.0
	for i in mini(3, words.size()):
		words[i]["found"] = true
	found_count = mini(3, words.size())
	if words.size() > 3:
		var cells: Array = words[3]["cells"]
		sel_cells = cells.slice(0, maxi(2, cells.size() - 1))
		selecting = true
		sel_start = cells[0]

# ---------- drawing ----------
func draw_emblem(c: Vector2, r: float) -> void:
	rr(Rect2(c - Vector2(r * 0.92, r * 0.92), Vector2(r * 1.84, r * 1.84)), Color("#fff8e7"), r * 0.16, Color("#2d5016"), 3)
	var sample := ["R", "O", "S", "E"]
	for i in 4:
		var p := c + Vector2(-r * 0.66 + i * r * 0.44, -r * 0.44)
		draw_circle(p, r * 0.21, WORD_COLORS[0])
		text_center(sample[i], p, r * 0.3, Color("#3a2a00"), r * 0.44)
	var rest := "GARDENBEE"
	for i in 9:
		var p := c + Vector2(-r * 0.66 + (i % 3) * r * 0.66, r * 0.05 + (i / 3) * r * 0.42)
		text_center(rest[i], p, r * 0.3, Color("#2d5016"), r * 0.5)
	_draw_flower(c + Vector2(r * 0.78, -r * 0.8), r * 0.3, Color("#ff8fab"))

func _draw_flower(p: Vector2, r: float, color: Color) -> void:
	for i in 6:
		var a := i * TAU / 6.0 + time * 0.3
		draw_circle(p + Vector2(cos(a), sin(a)) * r * 0.62, r * 0.48, color)
	draw_circle(p, r * 0.42, Color("#ffd60a"))

func _draw_decor() -> void:
	# soil strip + flowers along the bottom, leaves at the top corners
	draw_rect(Rect2(0, H - 74.0 * S, W, 74.0 * S), Color("#5b3a24"))
	draw_rect(Rect2(0, H - 74.0 * S, W, 10.0 * S), Color("#6f4a2f"))
	var r := RandomNumberGenerator.new()
	r.seed = 31415
	for i in 9:
		var x := W * (0.06 + 0.11 * i)
		var sway := sin(time * 1.8 + i * 1.4) * 5.0 * S
		draw_line(Vector2(x, H - 60.0 * S), Vector2(x + sway, H - 118.0 * S), Color("#2e9e57"), 6.0 * S)
		_draw_flower(Vector2(x + sway, H - 128.0 * S), 19.0 * S, WORD_COLORS[i % WORD_COLORS.size()])
	for i in 14:
		var p := Vector2(r.randf() * W, r.randf() * H * 0.16)
		draw_circle(p, r.randf_range(9.0, 20.0) * S, Color(0.2, 0.55, 0.25, 0.5))
	# drifting petals
	for i in 12:
		var px := fmod(r.randf() * W + time * 22.0 * S, W)
		var py := fmod(r.randf() * H + time * 34.0 * S, H)
		draw_circle(Vector2(px + sin(time * 2.0 + i) * 12.0 * S, py), 5.0 * S, Color(1, 0.75, 0.85, 0.55))

func game_draw() -> void:
	_draw_decor()
	var gr := grid_rect()
	var cs := cell_size()
	rr(gr.grow(14.0 * S), Color("#fff8e7"), 24.0 * S, Color(0, 0, 0, 0.25), 2)
	# found word highlights (rounded strokes through cells)
	for e in words:
		if e["found"]:
			var cells: Array = e["cells"]
			var color: Color = WORD_COLORS[int(e["color"])]
			for cell in cells:
				draw_circle(cell_center(cell), cs * 0.42, Color(color, 0.55))
			if cells.size() > 1:
				draw_line(cell_center(cells[0]), cell_center(cells[cells.size() - 1]), Color(color, 0.55), cs * 0.8)
	# selection highlight
	if not sel_cells.is_empty():
		var scol := Color(1, 0.35, 0.35, 0.65) if wrong_flash > 0.0 else Color(col("accent"), 0.75)
		for cell in sel_cells:
			draw_circle(cell_center(cell), cs * 0.42, scol)
		if sel_cells.size() > 1:
			draw_line(cell_center(sel_cells[0]), cell_center(sel_cells[sel_cells.size() - 1]), scol, cs * 0.8)
	# letters
	var font_size := cs * 0.56
	for y in size:
		for x in size:
			var p := cell_center(Vector2i(x, y))
			if (x + y) % 2 == 0:
				rr(Rect2(p - Vector2(cs, cs) / 2.0, Vector2(cs, cs)).grow(-2.0 * S), Color(0.16, 0.35, 0.16, 0.07), 8.0 * S)
			text_center(str(letters[y][x]), p, font_size, Color("#24471f"), cs)
	# keyboard cursor
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	# timer bar
	var mins := int(time_left) / 60
	var secs := int(time_left) % 60
	var tlabel := "TIME  " + str(mins) + ":" + ("0" if secs < 10 else "") + str(secs)
	chip(Rect2(margin(), top_y() + 70.0 * S, 230.0 * S, 54.0 * S), tlabel, 26.0)
	chip(Rect2(W - margin() - 230.0 * S, top_y() + 70.0 * S, 230.0 * S, 54.0 * S), "FOUND  " + str(found_count) + "/" + str(words.size()), 26.0)
	var bar := Rect2(W / 2.0 - 110.0 * S, top_y() + 92.0 * S, 220.0 * S, 12.0 * S)
	rr(bar, Color(0, 0, 0, 0.35), 6.0 * S)
	var frac := clampf(time_left / 300.0, 0.0, 1.0)
	rr(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), Color("#ff5a5a") if time_left < 20.0 else col("accent"), 6.0 * S)
	# word list panel
	var list_y := gr.end.y + 34.0 * S
	var cols := 3 if words.size() > 6 else 2
	var col_w := (W - 2.0 * margin()) / cols
	var rows := int(ceil(float(words.size()) / float(cols)))
	rr(Rect2(margin() - 6.0 * S, list_y - 12.0 * S, W - 2.0 * margin() + 12.0 * S, rows * 52.0 * S + 20.0 * S), Color(0, 0, 0, 0.28), 20.0 * S, Color(1, 1, 1, 0.22), 2)
	for i in words.size():
		var e: Dictionary = words[i]
		var cx := margin() + col_w * (i % cols) + col_w / 2.0
		var cy := list_y + 22.0 * S + (i / cols) * 52.0 * S
		var w := str(e["word"])
		if e["found"]:
			draw_circle(Vector2(cx - col_w / 2.0 + 26.0 * S, cy), 13.0 * S, WORD_COLORS[int(e["color"])])
			text_center("★", Vector2(cx - col_w / 2.0 + 26.0 * S, cy), 20.0 * S, Color.WHITE, 30.0 * S)
			text_center(w, Vector2(cx + 12.0 * S, cy), 28.0 * S, Color(1, 1, 1, 0.55), col_w - 50.0 * S)
			var tw := font.get_string_size(w, HORIZONTAL_ALIGNMENT_LEFT, -1, int(28.0 * S)).x
			draw_line(Vector2(cx + 12.0 * S - tw / 2.0, cy), Vector2(cx + 12.0 * S + tw / 2.0, cy), Color(1, 1, 1, 0.6), 3.0 * S)
		else:
			text_center(w, Vector2(cx + 12.0 * S, cy), 28.0 * S, Color.WHITE, col_w - 50.0 * S)
