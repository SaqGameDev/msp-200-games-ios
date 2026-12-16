extends "res://scripts/framework.gd"
# Candy Drop Columns — falling candy pairs, match 3+ connected to pop, chain combos.

const COLS := 6
const ROWS := 12
const EMPTY := -1
const GARBAGE := 9
const CANDY_COLS: Array = [
	Color("#ff4d7e"), Color("#ffb703"), Color("#2ee66b"),
	Color("#00c2ff"), Color("#b388ff"), Color("#ff7b39"),
]
const CANDY_DARK: Array = [
	Color("#c2184f"), Color("#d98a00"), Color("#14a34a"),
	Color("#0086b8"), Color("#7e57c2"), Color("#d3541e"),
]

var grid: Array = [] # ROWS x COLS ints
var pair_a: int = 0
var pair_b: int = 1
var next_a: int = 2
var next_b: int = 3
var pair_col: int = 2
var pair_row: int = 1
var pair_dir: int = 0 # 0 up, 1 right, 2 down, 3 left (offset of second candy)
var has_pair: bool = false
var fall_timer: float = 0.0
var soft_drop: bool = false
var phase: String = "fall" # fall, pop
var pop_cells: Array = [] # Vector2i
var pop_timer: float = 0.0
var chain: int = 0
var level_points: int = 0
var target: int = 900
var pairs_placed: int = 0
var garbage_in: int = 12
var drag_acc: float = 0.0
var last_chain: int = 0
var popped_total: int = 0

func config() -> Dictionary:
	return {
		"title": "Candy Drop Columns",
		"tagline": "Drop the pairs, pop the sweets, chain the combos!",
		"howto": "Candy pairs fall into the well. Tap the left or right side (or the arrow buttons) to move, tap the pair itself or ROTATE to spin it, and DROP to slam it down. Dragging sideways works too.\n\nConnect 3 or more candies of the same colour (up, down, left, right) to pop them. Candies above fall, so set up chain combos for big points. Grey garbage candies clear when a pop touches them — and from level 2 a garbage row rises from the bottom every so often!\n\nReach the target score to clear the level. If the well fills to the top, the sweet shop closes.",
		"seed": 18181, "sfx_base": 659.0,
		"music_notes": [523.3, 659.3, 784.0, 659.3, 587.3, 784.0, 880.0, 784.0],
		"palette": {"bg_top": Color("#3d0c3f"), "bg_bottom": Color("#6d1668"), "accent": Color("#ff4d7e"), "accent2": Color("#ffd60a"), "panel": Color("#2a0830")},
		"over_demo": "The well overflowed with sweets! Leave room at the top and chase chain combos.",
	}

func _cell() -> float:
	return 64.0 * S

func _well_rect() -> Rect2:
	var c := _cell()
	return Rect2(34.0 * S, top_y() + 84.0 * S, c * COLS, c * ROWS)

func _cell_center(col: int, row: int) -> Vector2:
	var w := _well_rect()
	var c := _cell()
	return w.position + Vector2((float(col) + 0.5) * c, (float(row) + 0.5) * c)

func _colors_in_play() -> int:
	return clampi(4 + level / 2, 4, 6)

func _rand_candy() -> int:
	return rng.randi_range(0, _colors_in_play() - 1)

func _offset(dir: int) -> Vector2i:
	match dir:
		0: return Vector2i(0, -1)
		1: return Vector2i(1, 0)
		2: return Vector2i(0, 1)
		_: return Vector2i(-1, 0)

func _cells_free(col: int, row: int, dir: int) -> bool:
	var o := _offset(dir)
	for p in [Vector2i(col, row), Vector2i(col + o.x, row + o.y)]:
		if p.x < 0 or p.x >= COLS or p.y >= ROWS:
			return false
		if p.y >= 0 and int(grid[p.y][p.x]) != EMPTY:
			return false
	return true

func game_start() -> void:
	grid.clear()
	for r in ROWS:
		var row: Array = []
		for c in COLS:
			row.append(EMPTY)
		grid.append(row)
	target = 900 + (level - 1) * 700
	level_points = 0
	pairs_placed = 0
	popped_total = 0
	last_chain = 0
	chain = 0
	phase = "fall"
	pop_cells.clear()
	soft_drop = false
	garbage_in = maxi(7, 13 - level)
	next_a = _rand_candy()
	next_b = _rand_candy()
	_spawn_pair()
	set_hint("Tap sides to move • Tap pair to rotate")

func _spawn_pair() -> void:
	pair_a = next_a
	pair_b = next_b
	next_a = _rand_candy()
	next_b = _rand_candy()
	pair_col = 2
	pair_row = 1
	pair_dir = 0
	fall_timer = 0.0
	has_pair = true
	phase = "fall"
	if not _cells_free(pair_col, pair_row, pair_dir):
		has_pair = false
		finish_game(false, "The well overflowed on level " + str(level) + " with " + str(level_points) + " of " + str(target) + " points. Pop lower and leave headroom!")

func _fall_interval() -> float:
	var base := clampf(0.72 - float(level - 1) * 0.07, 0.30, 0.72)
	return 0.045 if soft_drop else base

func game_update(delta: float) -> void:
	if phase == "pop":
		pop_timer -= delta
		if pop_timer <= 0.0:
			_finish_pop()
		return
	if not has_pair:
		return
	fall_timer += delta
	var interval := _fall_interval()
	while fall_timer >= interval and has_pair and phase == "fall":
		fall_timer -= interval
		if _cells_free(pair_col, pair_row + 1, pair_dir):
			pair_row += 1
		else:
			_lock_pair()
			break

func _lock_pair() -> void:
	var o := _offset(pair_dir)
	var cells := [Vector2i(pair_col, pair_row), Vector2i(pair_col + o.x, pair_row + o.y)]
	var vals := [pair_a, pair_b]
	for i in 2:
		var p: Vector2i = cells[i]
		if p.y < 0:
			has_pair = false
			finish_game(false, "The candies stacked past the top of the well! Clear groups earlier to keep the column low.")
			return
		grid[p.y][p.x] = vals[i]
		burst(_cell_center(p.x, p.y), CANDY_COLS[vals[i]], 5, 120.0)
	has_pair = false
	pairs_placed += 1
	play_sfx("bounce", 0.9)
	chain = 0
	_resolve_or_spawn()

func _find_groups() -> Array:
	var seen: Dictionary = {}
	var groups: Array = []
	for r in ROWS:
		for c in COLS:
			var v := int(grid[r][c])
			if v == EMPTY or v == GARBAGE or seen.has(Vector2i(c, r)):
				continue
			var stack: Array = [Vector2i(c, r)]
			var group: Array = []
			seen[Vector2i(c, r)] = true
			while not stack.is_empty():
				var p: Vector2i = stack.pop_back()
				group.append(p)
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var q: Vector2i = p + d
					if q.x < 0 or q.x >= COLS or q.y < 0 or q.y >= ROWS:
						continue
					if seen.has(q) or int(grid[q.y][q.x]) != v:
						continue
					seen[q] = true
					stack.append(q)
			if group.size() >= 3:
				groups.append(group)
	return groups

func _resolve_or_spawn() -> void:
	var groups := _find_groups()
	if groups.is_empty():
		chain = 0
		_maybe_garbage_rise()
		if state == State.PLAY:
			_spawn_pair()
		return
	chain += 1
	last_chain = maxi(last_chain, chain)
	pop_cells.clear()
	var garbage_hit: Dictionary = {}
	for g in groups:
		for p in g:
			pop_cells.append(p)
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = p + d
				if q.x >= 0 and q.x < COLS and q.y >= 0 and q.y < ROWS and int(grid[q.y][q.x]) == GARBAGE:
					garbage_hit[q] = true
	for q in garbage_hit.keys():
		pop_cells.append(q)
	var pts := (pop_cells.size() * 10 + maxi(0, pop_cells.size() - 3) * 5) * chain
	add_score(pts)
	level_points += pts
	popped_total += pop_cells.size()
	var mid: Vector2i = pop_cells[pop_cells.size() / 2]
	floater(_cell_center(mid.x, mid.y), "+" + str(pts) + ("  CHAIN x" + str(chain) + "!" if chain > 1 else ""), col("accent2"))
	play_sfx("match", 1.0 + float(chain - 1) * 0.18)
	if chain >= 2:
		add_shake(3.0 + float(chain))
	phase = "pop"
	pop_timer = 0.34

func _finish_pop() -> void:
	for p in pop_cells:
		var v := int(grid[p.y][p.x])
		if v != EMPTY:
			var cc: Color = Color("#9e9e9e") if v == GARBAGE else CANDY_COLS[v]
			burst(_cell_center(p.x, p.y), cc, 9, 210.0)
		grid[p.y][p.x] = EMPTY
	pop_cells.clear()
	play_sfx("pop", 1.1)
	# gravity per column
	for c in COLS:
		var write := ROWS - 1
		for r in range(ROWS - 1, -1, -1):
			var v := int(grid[r][c])
			if v != EMPTY:
				grid[write][c] = v
				if write != r:
					grid[r][c] = EMPTY
				write -= 1
	if level_points >= target:
		add_score(150)
		finish_game(true, "Target smashed with " + str(popped_total) + " candies popped and a best chain of x" + str(maxi(1, last_chain)) + "! The next level falls faster.", "Sweet Level Clear!")
		return
	_resolve_or_spawn()

func _maybe_garbage_rise() -> void:
	if level < 2:
		return
	garbage_in -= 1
	if garbage_in > 0:
		return
	garbage_in = maxi(7, 13 - level)
	# if top row occupied, the rise would overflow: game over
	for c in COLS:
		if int(grid[0][c]) != EMPTY:
			finish_game(false, "A garbage row rose and pushed the candies out of the well! Keep the top rows clear.")
			return
	for r in range(0, ROWS - 1):
		for c in COLS:
			grid[r][c] = grid[r + 1][c]
	var gaps := [rng.randi_range(0, COLS - 1), rng.randi_range(0, COLS - 1)]
	for c in COLS:
		grid[ROWS - 1][c] = EMPTY if c in gaps else GARBAGE
	floater(Vector2(_well_rect().get_center().x, _well_rect().position.y + 60.0 * S), "GARBAGE RISES!", Color("#cfd8dc"))
	play_sfx("hit", 0.8)
	add_shake(6.0)
	burst(Vector2(_well_rect().get_center().x, _well_rect().position.y + _well_rect().size.y), Color("#9e9e9e"), 16, 220.0)

func _move(dc: int) -> void:
	if phase != "fall" or not has_pair:
		return
	if _cells_free(pair_col + dc, pair_row, pair_dir):
		pair_col += dc
		play_sfx("click", 1.3)

func _rotate() -> void:
	if phase != "fall" or not has_pair:
		return
	var nd := (pair_dir + 1) % 4
	if _cells_free(pair_col, pair_row, nd):
		pair_dir = nd
		play_sfx("pop", 1.25)
	elif _cells_free(pair_col - 1, pair_row, nd):
		pair_col -= 1
		pair_dir = nd
		play_sfx("pop", 1.25)
	elif _cells_free(pair_col + 1, pair_row, nd):
		pair_col += 1
		pair_dir = nd
		play_sfx("pop", 1.25)

func _hard_drop() -> void:
	if phase != "fall" or not has_pair:
		return
	var dist := 0
	while _cells_free(pair_col, pair_row + 1, pair_dir):
		pair_row += 1
		dist += 1
	add_score(dist)
	level_points += dist
	play_sfx("splash", 1.2)
	_lock_pair()

func game_press(pos: Vector2) -> void:
	if phase != "fall" or not has_pair:
		return
	var pair_pos := _cell_center(pair_col, pair_row)
	if pos.distance_to(pair_pos) < 110.0 * S:
		_rotate()
	elif pos.x < W * 0.5:
		_move(-1)
	else:
		_move(1)

func game_drag(pos: Vector2, rel: Vector2) -> void:
	drag_acc += rel.x
	var step := 52.0 * S
	while drag_acc > step:
		drag_acc -= step
		_move(1)
	while drag_acc < -step:
		drag_acc += step
		_move(-1)
	soft_drop = rel.y > 6.0 * S

func game_release(_pos: Vector2) -> void:
	soft_drop = false
	drag_acc = 0.0

func game_key(keycode: int, pressed: bool) -> void:
	if not pressed:
		if keycode == KEY_DOWN or keycode == KEY_S:
			soft_drop = false
		return
	match keycode:
		KEY_LEFT, KEY_A: _move(-1)
		KEY_RIGHT, KEY_D: _move(1)
		KEY_UP, KEY_W, KEY_SPACE: _rotate()
		KEY_DOWN, KEY_S: soft_drop = true
		KEY_ENTER: _hard_drop()

func game_button(id: String) -> bool:
	match id:
		"left":
			_move(-1)
			return true
		"right":
			_move(1)
			return true
		"rotate":
			_rotate()
			return true
		"drop":
			_hard_drop()
			return true
	return false

func _draw_candy(center: Vector2, radius: float, v: int, alpha: float = 1.0, wobble: float = 0.0) -> void:
	if v == GARBAGE:
		var pts := PackedVector2Array()
		for i in 8:
			var a := float(i) / 8.0 * TAU + 0.3
			var rr2 := radius * (0.92 if i % 2 == 0 else 0.74)
			pts.append(center + Vector2(cos(a), sin(a)) * rr2)
		draw_colored_polygon(pts, Color(Color("#757575"), alpha))
		draw_circle(center + Vector2(-radius * 0.25, -radius * 0.3), radius * 0.16, Color(1, 1, 1, 0.35 * alpha))
		draw_line(center + Vector2(-radius * 0.35, -radius * 0.35), center + Vector2(radius * 0.35, radius * 0.35), Color(Color("#424242"), alpha), radius * 0.14)
		draw_line(center + Vector2(radius * 0.35, -radius * 0.35), center + Vector2(-radius * 0.35, radius * 0.35), Color(Color("#424242"), alpha), radius * 0.14)
		return
	var base: Color = CANDY_COLS[v]
	var dark: Color = CANDY_DARK[v]
	var squash := 1.0 + sin(wobble) * 0.05
	# wrapper twists
	for sgn in [-1.0, 1.0]:
		var tip := center + Vector2(sgn * radius * 1.28, 0)
		var pts := PackedVector2Array([
			center + Vector2(sgn * radius * 0.72, -radius * 0.42),
			tip,
			center + Vector2(sgn * radius * 0.72, radius * 0.42)])
		draw_colored_polygon(pts, Color(dark.lightened(0.25), alpha))
	draw_circle(center + Vector2(0, radius * 0.1), radius * squash, Color(0, 0, 0, 0.18 * alpha))
	draw_circle(center, radius * squash, Color(base, alpha))
	draw_arc(center, radius * 0.66, wobble * 0.4, wobble * 0.4 + PI * 1.25, 24, Color(1, 1, 1, 0.55 * alpha), radius * 0.2)
	draw_arc(center, radius * 0.36, wobble * 0.4 + PI, wobble * 0.4 + PI * 2.2, 20, Color(dark, 0.65 * alpha), radius * 0.16)
	draw_circle(center, radius * 0.17, Color(1, 1, 1, 0.85 * alpha))
	draw_circle(center + Vector2(-radius * 0.38, -radius * 0.42), radius * 0.2, Color(1, 1, 1, 0.75 * alpha))

func draw_emblem(c: Vector2, r: float) -> void:
	rr(Rect2(c + Vector2(-r * 0.72, -r * 0.25), Vector2(r * 1.44, r * 1.2)), Color(1, 1, 1, 0.16), r * 0.12, Color(1, 1, 1, 0.5), 3)
	_draw_candy(c + Vector2(-r * 0.36, r * 0.62), r * 0.3, 0)
	_draw_candy(c + Vector2(r * 0.36, r * 0.62), r * 0.3, 0)
	_draw_candy(c + Vector2(-r * 0.36, r * 0.05), r * 0.3, 3)
	_draw_candy(c + Vector2(r * 0.36, r * 0.05), r * 0.3, 1)
	_draw_candy(c + Vector2(-r * 0.3, -r * 0.78), r * 0.32, 2, 1.0, 1.2)
	_draw_candy(c + Vector2(r * 0.34, -r * 0.78), r * 0.32, 4, 1.0, 2.4)
	draw_line(c + Vector2(0, -r * 1.05), c + Vector2(0, -r * 0.45), Color(1, 1, 1, 0.6), r * 0.05)

func setup_demo() -> void:
	score = 640
	level_points = 430
	target = 1600
	popped_total = 38
	last_chain = 2
	var rows_data: Array = [
		[0, 0, 1, 3, 3, 2],
		[0, 1, 1, 3, 2, 2],
		[4, 4, 2, 1, 1, 3],
		[4, 2, 2, 0, 3, 3],
		[1, 1, 4, 0, 0, 2],
	]
	for i in rows_data.size():
		var r := ROWS - 1 - i
		for c in COLS:
			grid[r][c] = int(rows_data[i][c])
	grid[ROWS - 2][5] = GARBAGE
	pair_a = 0
	pair_b = 0
	pair_col = 1
	pair_row = 4
	pair_dir = 1
	has_pair = true
	phase = "fall"
	next_a = 3
	next_b = 2
	garbage_in = 5

func game_draw() -> void:
	var w := _well_rect()
	var c := _cell()
	# candy-shop backdrop stripes behind well
	for i in 7:
		var x := w.position.x - 14.0 * S + float(i) * (w.size.x + 28.0 * S) / 7.0
		draw_rect(Rect2(x, w.position.y - 16.0 * S, (w.size.x + 28.0 * S) / 14.0, w.size.y + 32.0 * S),
			Color(1, 1, 1, 0.05))
	rr(w.grow(12.0 * S), Color("#2a0830"), 22.0 * S, Color("#ff8fb3"), 4)
	rr(w, Color(0, 0, 0, 0.34), 14.0 * S)
	for col_i in COLS + 1:
		var x := w.position.x + float(col_i) * c
		draw_line(Vector2(x, w.position.y), Vector2(x, w.position.y + w.size.y), Color(1, 1, 1, 0.07), 2.0 * S)
	for row_i in ROWS + 1:
		var y := w.position.y + float(row_i) * c
		draw_line(Vector2(w.position.x, y), Vector2(w.position.x + w.size.x, y), Color(1, 1, 1, 0.05), 2.0 * S)
	# danger line near top
	var danger_y := w.position.y + c * 2.0
	draw_line(Vector2(w.position.x, danger_y), Vector2(w.position.x + w.size.x, danger_y),
		Color(1, 0.35, 0.35, 0.35 + 0.2 * sin(time * 4.0)), 3.0 * S)
	var popping: Dictionary = {}
	for p in pop_cells:
		popping[p] = true
	for r in ROWS:
		for col_i in COLS:
			var v := int(grid[r][col_i])
			if v == EMPTY:
				continue
			var center := _cell_center(col_i, r)
			if popping.has(Vector2i(col_i, r)):
				var t := clampf(pop_timer / 0.34, 0.0, 1.0)
				_draw_candy(center, c * 0.42 * (0.6 + 0.55 * t), v, t, time * 9.0)
			else:
				_draw_candy(center, c * 0.4, v, 1.0, time * 2.0 + float(col_i * 3 + r))
	# falling pair + ghost landing spots
	if has_pair and phase == "fall":
		var ghost_row := pair_row
		while _cells_free(pair_col, ghost_row + 1, pair_dir):
			ghost_row += 1
		var o := _offset(pair_dir)
		if ghost_row != pair_row:
			_draw_candy(_cell_center(pair_col, ghost_row), c * 0.38, pair_a, 0.22)
			_draw_candy(_cell_center(pair_col + o.x, ghost_row + o.y), c * 0.38, pair_b, 0.22)
		var frac := clampf(fall_timer / _fall_interval(), 0.0, 1.0)
		var can_fall := _cells_free(pair_col, pair_row + 1, pair_dir)
		var dy := frac * c * 0.55 if can_fall else 0.0
		_draw_candy(_cell_center(pair_col, pair_row) + Vector2(0, dy), c * 0.43, pair_a, 1.0, time * 5.0)
		_draw_candy(_cell_center(pair_col + o.x, pair_row + o.y) + Vector2(0, dy), c * 0.43, pair_b, 1.0, time * 5.0 + 1.5)
	# side panel: next pair, target, stats
	var px := w.position.x + w.size.x + 34.0 * S
	var pw := W - px - margin()
	rr(Rect2(px, w.position.y, pw, 250.0 * S), Color(0, 0, 0, 0.32), 20.0 * S, Color(1, 1, 1, 0.3), 2)
	text_center("NEXT", Vector2(px + pw / 2.0, w.position.y + 42.0 * S), 30.0 * S, Color.WHITE, pw)
	_draw_candy(Vector2(px + pw / 2.0, w.position.y + 112.0 * S), 34.0 * S, next_b, 1.0, time * 3.0)
	_draw_candy(Vector2(px + pw / 2.0, w.position.y + 188.0 * S), 34.0 * S, next_a, 1.0, time * 3.0 + 1.0)
	var ty := w.position.y + 292.0 * S
	rr(Rect2(px, ty, pw, 300.0 * S), Color(0, 0, 0, 0.32), 20.0 * S, Color(1, 1, 1, 0.3), 2)
	text_center("TARGET", Vector2(px + pw / 2.0, ty + 44.0 * S), 27.0 * S, Color(1, 1, 1, 0.85), pw)
	text_center(str(level_points), Vector2(px + pw / 2.0, ty + 104.0 * S), 46.0 * S, col("accent2"), pw)
	text_center("/ " + str(target), Vector2(px + pw / 2.0, ty + 150.0 * S), 30.0 * S, Color.WHITE, pw)
	var frac2 := clampf(float(level_points) / float(maxi(1, target)), 0.0, 1.0)
	rr(Rect2(px + 18.0 * S, ty + 182.0 * S, pw - 36.0 * S, 20.0 * S), Color(0, 0, 0, 0.55), 10.0 * S)
	rr(Rect2(px + 18.0 * S, ty + 182.0 * S, (pw - 36.0 * S) * frac2, 20.0 * S), col("accent2"), 10.0 * S)
	text_center("POPPED " + str(popped_total), Vector2(px + pw / 2.0, ty + 240.0 * S), 25.0 * S, Color.WHITE, pw)
	if level >= 2:
		var warn := Color("#ff8a80") if garbage_in <= 2 else Color(1, 1, 1, 0.8)
		text_center("GARBAGE IN " + str(garbage_in), Vector2(px + pw / 2.0, ty + 276.0 * S), 23.0 * S, warn, pw)
	else:
		text_center("CHAIN x" + str(maxi(1, last_chain)), Vector2(px + pw / 2.0, ty + 276.0 * S), 25.0 * S, Color.WHITE, pw)
	# control buttons
	var by := w.position.y + w.size.y + 34.0 * S
	var bw := (W - 2.0 * margin() - 3.0 * 16.0 * S) / 4.0
	var labels := [["left", "◀"], ["rotate", "↻ SPIN"], ["right", "▶"], ["drop", "▼ DROP"]]
	for i in 4:
		var bc: Color = col("accent") if i == 3 else Color(1, 1, 1, 0.2)
		add_button(str(labels[i][0]), Rect2(margin() + float(i) * (bw + 16.0 * S), by, bw, 104.0 * S),
			str(labels[i][1]), bc, Color.WHITE, 34.0)
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
