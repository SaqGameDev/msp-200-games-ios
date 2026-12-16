extends "res://scripts/framework.gd"
# Block Drop Mania — falling block pieces, ghost preview, combos, rising speed.

const COLS := 10
const ROWS := 20
var grid: Array = [] # ROWS x COLS of int, -1 empty else piece type 0..6
var cur_type: int = 0
var next_type: int = 1
var cur_cells: Array = [] # Array[Vector2i] inside bounding box
var cur_box: int = 3
var cur_pos := Vector2i(3, -1)
var bag: Array = []
var fall_timer: float = 0.0
var lines_total: int = 0
var combo: int = 0
var pieces_dropped: int = 0
var press_pos := Vector2.ZERO
var press_time: float = 0.0
var drag_accum: float = 0.0
var hard_dropped: bool = false
var flash_rows: Array = []
var flash_timer: float = 0.0
var soft_held: bool = false

func config() -> Dictionary:
	return {
		"title": "Block Drop Mania",
		"tagline": "Stack the falling blocks and clear the lines!",
		"howto": "Guide each falling piece into the well. Fill a whole row to clear it — clear 4 at once for a huge bonus!\n\nSwipe left or right to move, tap to rotate, swipe down to slam a piece home. The on-screen buttons and arrow keys work too (Space = drop).\n\nThe ghost outline shows where your piece will land. Speed rises as you clear lines. If the stack reaches the top, the game ends!",
		"seed": 1616, "sfx_base": 460.0,
		"music_notes": [392.0, 493.9, 587.3, 783.99, 587.3, 493.9],
		"palette": {"bg_top": Color("#120a2e"), "bg_bottom": Color("#2a1454"), "accent": Color("#ffcf3f"), "accent2": Color("#00e5ff"), "panel": Color("#1e1240")},
	}

func piece_color(t: int) -> Color:
	return [Color("#00e5ff"), Color("#ffd60a"), Color("#c77dff"), Color("#2ee66b"), Color("#ff2e63"), Color("#4361ee"), Color("#ff8a3d")][t % 7]

func shape_def(t: int) -> Dictionary:
	match t:
		0: return {"box": 4, "cells": [Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1)]}
		1: return {"box": 2, "cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]}
		2: return {"box": 3, "cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, 1)]}
		3: return {"box": 3, "cells": [Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1)]}
		4: return {"box": 3, "cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(2, 1)]}
		5: return {"box": 3, "cells": [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)]}
		_: return {"box": 3, "cells": [Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)]}

func draw_emblem(c: Vector2, r: float) -> void:
	var s := r * 0.52
	var layout := [[0, 2, 4], [1, 2, 0], [2, 1, 3], [2, 2, 6], [0, 1, 2], [1, 1, 5], [2, 0, 1]]
	for item in layout:
		var p: Vector2 = c + Vector2((float(item[0]) - 1.0) * s - s / 2.0, (float(item[1]) - 1.0) * s - s / 2.0)
		_draw_block(Rect2(p, Vector2(s, s)), piece_color(int(item[2])), 1.0)

func _draw_block(rect: Rect2, color: Color, alpha: float) -> void:
	var inset := rect.size.x * 0.045
	var r := rect.grow(-inset)
	rr(r, Color(color.darkened(0.35), alpha), rect.size.x * 0.16)
	rr(r.grow(-rect.size.x * 0.07), Color(color, alpha), rect.size.x * 0.13)
	rr(Rect2(r.position + Vector2(rect.size.x * 0.14, rect.size.x * 0.10), Vector2(rect.size.x * 0.62, rect.size.x * 0.24)), Color(1, 1, 1, 0.38 * alpha), rect.size.x * 0.10)
	draw_circle(r.get_center() + Vector2(rect.size.x * 0.16, rect.size.x * 0.18), rect.size.x * 0.09, Color(0, 0, 0, 0.16 * alpha))

func well_rect() -> Rect2:
	var side_w := 158.0 * S
	var avail_h := bottom_y() - top_y() - 84.0 * S - 128.0 * S
	var cell := minf((W - 2.0 * margin() - side_w - 18.0 * S) / float(COLS), avail_h / float(ROWS))
	var w := cell * COLS
	var h := cell * ROWS
	return Rect2(margin(), top_y() + 84.0 * S, w, h)

func speed_level() -> int:
	return level + lines_total / 10

func fall_interval() -> float:
	return maxf(0.07, 0.78 - float(speed_level() - 1) * 0.065 - float(lines_total % 10) * 0.006)

func game_start() -> void:
	grid.clear()
	for y in ROWS:
		var row: Array = []
		for x in COLS:
			row.append(-1)
		grid.append(row)
	bag.clear()
	lines_total = 0
	combo = 0
	pieces_dropped = 0
	fall_timer = 0.0
	flash_rows.clear()
	flash_timer = 0.0
	soft_held = false
	next_type = _draw_from_bag()
	_spawn()
	set_hint("Swipe to move, tap to rotate!")

func _draw_from_bag() -> int:
	if bag.is_empty():
		bag = [0, 1, 2, 3, 4, 5, 6]
		bag.shuffle()
	return int(bag.pop_back())

func _spawn() -> void:
	cur_type = next_type
	next_type = _draw_from_bag()
	var def := shape_def(cur_type)
	cur_box = int(def["box"])
	cur_cells = (def["cells"] as Array).duplicate()
	cur_pos = Vector2i((COLS - cur_box) / 2, -1)
	fall_timer = 0.0
	if _collides(cur_cells, cur_pos):
		# Nudge up once; if still blocked the stack has topped out.
		cur_pos.y -= 1
		if _collides(cur_cells, cur_pos):
			add_shake(14.0)
			play_sfx("explode", 0.8)
			finish_game(false, "The stack reached the top! You cleared " + str(lines_total) + " lines with " + str(pieces_dropped) + " pieces.")

func _collides(cells: Array, pos: Vector2i) -> bool:
	for c in cells:
		var p: Vector2i = pos + Vector2i(c)
		if p.x < 0 or p.x >= COLS or p.y >= ROWS:
			return true
		if p.y >= 0 and int(grid[p.y][p.x]) >= 0:
			return true
	return false

func _try_move(dx: int, dy: int) -> bool:
	var np := cur_pos + Vector2i(dx, dy)
	if _collides(cur_cells, np):
		return false
	cur_pos = np
	return true

func _rotate() -> void:
	if cur_type == 1:
		return
	var rotated: Array = []
	for c in cur_cells:
		var v := Vector2i(c)
		rotated.append(Vector2i(cur_box - 1 - v.y, v.x))
	for kick in [0, -1, 1, -2, 2]:
		var np := cur_pos + Vector2i(kick, 0)
		if not _collides(rotated, np):
			cur_cells = rotated
			cur_pos = np
			play_sfx("click", 1.25)
			return
	play_sfx("hit", 0.7)

func _ghost_y() -> int:
	var y := cur_pos.y
	while not _collides(cur_cells, Vector2i(cur_pos.x, y + 1)):
		y += 1
	return y

func _hard_drop() -> void:
	var gy := _ghost_y()
	var dist := gy - cur_pos.y
	cur_pos.y = gy
	add_score(dist * 2)
	add_shake(4.0)
	play_sfx("hit", 1.1)
	_lock()

func _lock() -> void:
	pieces_dropped += 1
	var topped := false
	for c in cur_cells:
		var p: Vector2i = cur_pos + Vector2i(c)
		if p.y < 0:
			topped = true
		elif p.y < ROWS and p.x >= 0 and p.x < COLS:
			grid[p.y][p.x] = cur_type
	play_sfx("bounce", 0.8)
	_clear_lines()
	if topped:
		add_shake(14.0)
		finish_game(false, "The stack reached the top! You cleared " + str(lines_total) + " lines.")
		return
	_spawn()

func _clear_lines() -> void:
	var full: Array = []
	for y in ROWS:
		var complete := true
		for x in COLS:
			if int(grid[y][x]) < 0:
				complete = false
				break
		if complete:
			full.append(y)
	if full.is_empty():
		combo = 0
		return
	combo += 1
	lines_total += full.size()
	var base: int = [0, 100, 300, 500, 800][mini(full.size(), 4)]
	var pts: int = base * speed_level() + (combo - 1) * 50
	add_score(pts)
	var wr := well_rect()
	var cell := wr.size.x / COLS
	for y in full:
		flash_rows.append(y)
		for x in COLS:
			burst(wr.position + Vector2((x + 0.5) * cell, (float(y) + 0.5) * cell), piece_color(int(grid[y][x])), 3, 190.0)
	flash_timer = 0.22
	floater(Vector2(wr.get_center().x, wr.position.y + (float(full[0]) + 0.5) * cell), "+" + str(pts), col("accent"))
	if full.size() == 4:
		floater(Vector2(W / 2.0, H * 0.30), "BLOCK MANIA!", col("accent2"))
		play_sfx("explode", 1.2)
		add_shake(8.0)
	elif combo > 1:
		floater(Vector2(W / 2.0, H * 0.30), "COMBO x" + str(combo), col("accent"))
		play_sfx("match", 1.0 + combo * 0.12)
	else:
		play_sfx("match")
	# Remove full rows, pad the top with fresh empty rows.
	var kept: Array = []
	for y in ROWS:
		if not full.has(y):
			kept.append(grid[y])
	while kept.size() < ROWS:
		var row: Array = []
		for x in COLS:
			row.append(-1)
		kept.push_front(row)
	grid = kept

func game_update(delta: float) -> void:
	if flash_timer > 0.0:
		flash_timer -= delta
		if flash_timer <= 0.0:
			flash_rows.clear()
	fall_timer += delta
	var interval := fall_interval()
	if soft_held:
		interval = minf(interval, 0.045)
	while fall_timer >= interval:
		fall_timer -= interval
		if _try_move(0, 1):
			if soft_held:
				add_score(1)
		else:
			_lock()
			break
		if state != State.PLAY:
			break

func game_press(pos: Vector2) -> void:
	press_pos = pos
	press_time = time
	drag_accum = 0.0
	hard_dropped = false

func game_drag(pos: Vector2, relative: Vector2) -> void:
	if hard_dropped:
		return
	drag_accum += relative.x
	var step := well_rect().size.x / COLS * 0.8
	while drag_accum > step:
		drag_accum -= step
		if _try_move(1, 0):
			play_sfx("click", 0.9)
	while drag_accum < -step:
		drag_accum += step
		if _try_move(-1, 0):
			play_sfx("click", 0.9)
	if pos.y - press_pos.y > 130.0 * S and absf(pos.x - press_pos.x) < 90.0 * S:
		hard_dropped = true
		_hard_drop()

func game_release(pos: Vector2) -> void:
	if hard_dropped:
		return
	if pos.distance_to(press_pos) < 26.0 * S and time - press_time < 0.45:
		_rotate()

func game_key(k: int, pressed: bool) -> void:
	match k:
		KEY_LEFT, KEY_A:
			if pressed and _try_move(-1, 0):
				play_sfx("click", 0.9)
		KEY_RIGHT, KEY_D:
			if pressed and _try_move(1, 0):
				play_sfx("click", 0.9)
		KEY_UP, KEY_W, KEY_X:
			if pressed:
				_rotate()
		KEY_DOWN, KEY_S:
			soft_held = pressed
		KEY_SPACE, KEY_ENTER:
			if pressed:
				_hard_drop()

func game_button(id: String) -> bool:
	match id:
		"left":
			if _try_move(-1, 0):
				play_sfx("click", 0.9)
			return true
		"right":
			if _try_move(1, 0):
				play_sfx("click", 0.9)
			return true
		"rotate":
			_rotate()
			return true
		"drop":
			_hard_drop()
			return true
	return false

func setup_demo() -> void:
	score = 3450
	lines_total = 17
	combo = 2
	pieces_dropped = 58
	# A lively mid-game stack with a couple of tempting gaps.
	var pattern := [
		[4, 4, -1, 2, 2, 2, -1, 6, 6, 6],
		[4, 0, 0, 0, 0, 3, 3, -1, 6, 5],
		[1, 1, 5, 5, -1, 3, 2, 2, 5, 5],
		[1, 1, 5, 0, 0, 0, 2, 6, 6, -1],
		[3, 3, 4, 4, 4, 1, 1, 6, 0, 0],
		[3, 2, 2, 4, 1, 1, 5, 5, 0, 6],
	]
	for i in pattern.size():
		grid[ROWS - pattern.size() + i] = (pattern[i] as Array).duplicate()
	cur_type = 2
	var def := shape_def(cur_type)
	cur_box = int(def["box"])
	cur_cells = (def["cells"] as Array).duplicate()
	cur_pos = Vector2i(4, 6)
	next_type = 0

func game_draw() -> void:
	var wr := well_rect()
	var cell := wr.size.x / COLS
	# Cabinet frame + well interior
	rr(wr.grow(14.0 * S), Color("#241047"), 22.0 * S, Color(col("accent2"), 0.55), 3)
	rr(wr, Color(0.02, 0.01, 0.08, 0.88), 10.0 * S)
	for x in COLS:
		for y in ROWS:
			var rect := Rect2(wr.position + Vector2(x * cell, y * cell), Vector2(cell, cell))
			if (x + y) % 2 == 0:
				draw_rect(rect, Color(1, 1, 1, 0.035))
			var v := int(grid[y][x])
			if v >= 0:
				_draw_block(rect, piece_color(v), 1.0)
	for y in flash_rows:
		draw_rect(Rect2(wr.position + Vector2(0, float(y) * cell), Vector2(wr.size.x, cell)), Color(1, 1, 1, 0.55))
	# Ghost piece
	var gy := _ghost_y()
	if gy != cur_pos.y:
		for c in cur_cells:
			var p: Vector2i = Vector2i(cur_pos.x, gy) + Vector2i(c)
			if p.y >= 0:
				var rect := Rect2(wr.position + Vector2(p.x * cell, p.y * cell), Vector2(cell, cell)).grow(-cell * 0.08)
				rr(rect, Color(piece_color(cur_type), 0.16), cell * 0.14, Color(piece_color(cur_type), 0.65), 2)
	# Falling piece
	for c in cur_cells:
		var p: Vector2i = cur_pos + Vector2i(c)
		if p.y >= 0:
			_draw_block(Rect2(wr.position + Vector2(p.x * cell, p.y * cell), Vector2(cell, cell)), piece_color(cur_type), 1.0)
	# Side panel: next piece, lines, level, combo
	var px := wr.position.x + wr.size.x + 24.0 * S
	var pw := W - margin() - px
	var panel_rect := Rect2(px, wr.position.y, pw, 274.0 * S)
	rr(panel_rect, Color(col("panel"), 0.92), 20.0 * S, Color(1, 1, 1, 0.25), 2)
	text_center("NEXT", Vector2(px + pw / 2.0, wr.position.y + 38.0 * S), 27.0 * S, Color(1, 1, 1, 0.85), pw)
	var ndef := shape_def(next_type)
	var nbox := int(ndef["box"])
	var ncell := minf((pw - 28.0 * S) / float(nbox), 40.0 * S)
	var origin := Vector2(px + pw / 2.0 - nbox * ncell / 2.0, wr.position.y + 66.0 * S)
	for c in ndef["cells"]:
		var v := Vector2i(c)
		_draw_block(Rect2(origin + Vector2(v.x * ncell, v.y * ncell), Vector2(ncell, ncell)), piece_color(next_type), 1.0)
	text_center("LINES", Vector2(px + pw / 2.0, wr.position.y + 208.0 * S), 24.0 * S, Color(1, 1, 1, 0.75), pw)
	text_center(str(lines_total), Vector2(px + pw / 2.0, wr.position.y + 244.0 * S), 38.0 * S, col("accent"), pw)
	var info_y := wr.position.y + 292.0 * S
	chip(Rect2(px, info_y, pw, 56.0 * S), "LV " + str(speed_level()), 27.0)
	if combo > 1:
		chip(Rect2(px, info_y + 70.0 * S, pw, 56.0 * S), "COMBO x" + str(combo), 24.0)
	# Decorative mini blocks down the side
	var r := RandomNumberGenerator.new()
	r.seed = 4242
	for i in 7:
		var bp := Vector2(px + r.randf() * (pw - 34.0 * S), wr.position.y + wr.size.y - 60.0 * S - i * 52.0 * S)
		_draw_block(Rect2(bp, Vector2(34, 34) * S), Color(piece_color(i), 0.35), 0.35)
	hud("SCORE  " + str(score), "LV " + str(speed_level()))
	# Control buttons
	var by := wr.position.y + wr.size.y + 26.0 * S
	var bh := minf(96.0 * S, bottom_y() - by)
	var gap := 14.0 * S
	var bw := (W - 2.0 * margin() - 3.0 * gap) / 4.0
	var labels := [["left", "<"], ["rotate", "↻"], ["right", ">"], ["drop", "DROP"]]
	for i in 4:
		var rect := Rect2(margin() + i * (bw + gap), by, bw, bh)
		var c := col("accent") if i == 3 else Color(1, 1, 1, 0.16)
		add_button(str(labels[i][0]), rect, str(labels[i][1]), c, Color("#241047") if i == 3 else Color.WHITE, 40.0 if i != 3 else 30.0)
