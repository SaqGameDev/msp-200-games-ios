extends "res://scripts/framework.gd"
# Jewel Quest Match 3 — swap gems, cascades, target score in limited moves.

const N := 8
const GEM_COLORS := [Color("#ff2e63"), Color("#ffb703"), Color("#2ee66b"), Color("#00b4d8"), Color("#9b5de5"), Color("#ff7b00")]
var grid: Array = [] # grid[y][x] = color index, -1 empty
var selected := Vector2i(-1, -1)
var moves_left: int = 25
var target: int = 1500
var pop_timers: Dictionary = {}
var busy_timer: float = 0.0
var press_cell := Vector2i(-1, -1)

func config() -> Dictionary:
	return {
		"title": "Jewel Quest Match 3",
		"tagline": "Swap, match and cascade your way to the treasure!",
		"howto": "Tap a jewel, then tap a neighbour to swap (or swipe).\n\nMatch 3 or more of a colour to pop them. Chains and cascades score big. Reach the target score before your moves run out!",
		"seed": 505, "sfx_base": 660.0,
		"music_notes": [523.3, 587.3, 659.3, 783.99, 659.3, 587.3],
		"palette": {"bg_top": Color("#1b1035"), "bg_bottom": Color("#3d1d6e"), "accent": Color("#ff2e63"), "accent2": Color("#ffd60a"), "panel": Color("#2a1850")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	_draw_gem(c + Vector2(-r * 0.48, -r * 0.3), r * 0.52, 0)
	_draw_gem(c + Vector2(r * 0.5, -r * 0.34), r * 0.52, 3)
	_draw_gem(c + Vector2(0, r * 0.42), r * 0.6, 1)

func _draw_gem(c: Vector2, r: float, idx: int) -> void:
	var color: Color = GEM_COLORS[idx % GEM_COLORS.size()]
	draw_circle(c, r * 1.12, Color(color, 0.22))
	var pts := PackedVector2Array()
	match idx % 6:
		0: # diamond
			pts = PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.78, 0), c + Vector2(0, r), c + Vector2(-r * 0.78, 0)])
		1: # round
			draw_circle(c, r * 0.88, color)
			draw_circle(c + Vector2(-r * 0.3, -r * 0.34), r * 0.24, Color(1, 1, 1, 0.65))
			return
		2: # hexagon
			for i in 6:
				var a := i * TAU / 6.0 + PI / 6.0
				pts.append(c + Vector2(cos(a), sin(a)) * r * 0.92)
		3: # teardrop
			pts = PackedVector2Array([c + Vector2(0, -r * 1.02), c + Vector2(r * 0.72, r * 0.25), c + Vector2(r * 0.42, r * 0.9), c + Vector2(-r * 0.42, r * 0.9), c + Vector2(-r * 0.72, r * 0.25)])
		4: # pentagon
			for i in 5:
				var a := -PI / 2.0 + i * TAU / 5.0
				pts.append(c + Vector2(cos(a), sin(a)) * r * 0.95)
		5: # square gem
			rr(Rect2(c - Vector2(r, r) * 0.8, Vector2(r, r) * 1.6), color, r * 0.32, Color(1, 1, 1, 0.45), 2)
			draw_circle(c + Vector2(-r * 0.3, -r * 0.34), r * 0.2, Color(1, 1, 1, 0.6))
			return
	draw_colored_polygon(pts, color)
	# facet
	var facet := PackedVector2Array([c + Vector2(0, -r * 0.55), c + Vector2(r * 0.4, 0), c + Vector2(0, r * 0.55), c + Vector2(-r * 0.4, 0)])
	draw_colored_polygon(facet, Color(1, 1, 1, 0.28))
	draw_circle(c + Vector2(-r * 0.3, -r * 0.4), r * 0.16, Color(1, 1, 1, 0.8))

func board_rect() -> Rect2:
	var size := minf(W - 2.0 * margin(), H * 0.58)
	return Rect2(W / 2.0 - size / 2.0, top_y() + 190.0 * S, size, size)

func cell_center(cell: Vector2i) -> Vector2:
	var br := board_rect()
	var cs := br.size.x / N
	return br.position + Vector2((cell.x + 0.5) * cs, (cell.y + 0.5) * cs)

func cell_at(pos: Vector2) -> Vector2i:
	var br := board_rect()
	if not br.has_point(pos):
		return Vector2i(-1, -1)
	var cs := br.size.x / N
	return Vector2i(int((pos.x - br.position.x) / cs), int((pos.y - br.position.y) / cs))

func game_start() -> void:
	moves_left = 24 + mini(level, 6)
	target = 1200 + level * 450
	selected = Vector2i(-1, -1)
	_new_board()
	set_hint("Tap two neighbours to swap")

func _new_board() -> void:
	while true:
		grid.clear()
		for y in N:
			var row: Array = []
			for x in N:
				var v := rng.randi_range(0, 5)
				while (x >= 2 and row[x - 1] == v and row[x - 2] == v) or (y >= 2 and grid[y - 1][x] == v and grid[y - 2][x] == v):
					v = rng.randi_range(0, 5)
				row.append(v)
			grid.append(row)
		if _has_move():
			return

func _find_matches() -> Dictionary:
	var matched := {}
	for y in N:
		var run := 1
		for x in range(1, N + 1):
			if x < N and grid[y][x] == grid[y][x - 1] and grid[y][x] >= 0:
				run += 1
			else:
				if run >= 3:
					for k in run:
						matched[Vector2i(x - 1 - k, y)] = true
				run = 1
	for x in N:
		var run := 1
		for y in range(1, N + 1):
			if y < N and grid[y][x] == grid[y - 1][x] and grid[y][x] >= 0:
				run += 1
			else:
				if run >= 3:
					for k in run:
						matched[Vector2i(x, y - 1 - k)] = true
				run = 1
	return matched

func _has_move() -> bool:
	for y in N:
		for x in N:
			for d in [Vector2i(1, 0), Vector2i(0, 1)]:
				var nx: int = x + d.x
				var ny: int = y + d.y
				if nx >= N or ny >= N:
					continue
				var tmp = grid[y][x]
				grid[y][x] = grid[ny][nx]
				grid[ny][nx] = tmp
				var ok := not _find_matches().is_empty()
				tmp = grid[y][x]
				grid[y][x] = grid[ny][nx]
				grid[ny][nx] = tmp
				if ok:
					return true
	return false

func _resolve() -> void:
	var combo := 0
	while true:
		var matched := _find_matches()
		if matched.is_empty():
			break
		combo += 1
		var pts := matched.size() * 30 * combo + (60 if matched.size() >= 4 else 0) + (120 if matched.size() >= 5 else 0)
		add_score(pts)
		play_sfx("match", 0.9 + combo * 0.14)
		var center := Vector2.ZERO
		for cell in matched.keys():
			center += cell_center(cell)
			burst(cell_center(cell), GEM_COLORS[int(grid[cell.y][cell.x])], 7, 170.0)
			grid[cell.y][cell.x] = -1
			pop_timers[cell] = 0.25
		floater(center / matched.size(), "+" + str(pts) + ("  COMBO x" + str(combo) if combo > 1 else ""), col("accent2"))
		# gravity + refill
		for x in N:
			var write := N - 1
			for y in range(N - 1, -1, -1):
				if grid[y][x] >= 0:
					var v = grid[y][x]
					grid[y][x] = -1
					grid[write][x] = v
					write -= 1
			while write >= 0:
				grid[write][x] = rng.randi_range(0, 5)
				write -= 1
	if not _has_move():
		_new_board()
		floater(Vector2(W / 2.0, board_rect().position.y - 40.0 * S), "No moves — board shuffled!", Color.WHITE)
		play_sfx("pop")
	if score >= target:
		add_score(moves_left * 25)
		finish_game(true, "Target smashed with " + str(moves_left) + " moves to spare!", "Treasure Found!")
	elif moves_left <= 0:
		finish_game(false, "Out of moves at " + str(score) + " / " + str(target) + ". One more quest?")

func _try_swap(a: Vector2i, b: Vector2i) -> void:
	if a.x < 0 or b.x < 0 or b.x >= N or b.y >= N:
		return
	if absi(a.x - b.x) + absi(a.y - b.y) != 1:
		selected = b
		play_sfx("click")
		return
	var tmp = grid[a.y][a.x]
	grid[a.y][a.x] = grid[b.y][b.x]
	grid[b.y][b.x] = tmp
	if _find_matches().is_empty():
		tmp = grid[a.y][a.x]
		grid[a.y][a.x] = grid[b.y][b.x]
		grid[b.y][b.x] = tmp
		add_shake(4.0)
		play_sfx("hit", 0.85)
		selected = Vector2i(-1, -1)
		return
	moves_left -= 1
	selected = Vector2i(-1, -1)
	play_sfx("pop", 1.1)
	_resolve()

func game_press(pos: Vector2) -> void:
	press_cell = cell_at(pos)
	if press_cell.x < 0:
		return
	if selected.x >= 0 and selected != press_cell:
		_try_swap(selected, press_cell)
	else:
		selected = press_cell
		play_sfx("click", 1.2)

func game_drag(pos: Vector2, _rel: Vector2) -> void:
	if press_cell.x < 0:
		return
	var cell := cell_at(pos)
	if cell.x >= 0 and cell != press_cell and absi(cell.x - press_cell.x) + absi(cell.y - press_cell.y) == 1:
		_try_swap(press_cell, cell)
		press_cell = Vector2i(-1, -1)

func game_release(_pos: Vector2) -> void:
	press_cell = Vector2i(-1, -1)

func game_update(delta: float) -> void:
	for cell in pop_timers.keys():
		pop_timers[cell] = float(pop_timers[cell]) - delta
		if pop_timers[cell] <= 0.0:
			pop_timers.erase(cell)

func setup_demo() -> void:
	score = 980
	moves_left = 14
	selected = Vector2i(3, 4)
	# force a visible near-match
	grid[4][2] = 0
	grid[4][3] = 0
	grid[4][5] = 0
	grid[3][4] = 0

func game_draw() -> void:
	var br := board_rect()
	rr(br.grow(14.0 * S), Color(0, 0, 0, 0.38), 26.0 * S, Color(1, 1, 1, 0.22), 2)
	var cs := br.size.x / N
	for y in N:
		for x in N:
			var c := cell_center(Vector2i(x, y))
			rr(Rect2(c - Vector2(cs, cs) * 0.46, Vector2(cs, cs) * 0.92), Color(1, 1, 1, 0.07), cs * 0.18)
			var v := int(grid[y][x])
			if v >= 0:
				var scale := 1.0
				if pop_timers.has(Vector2i(x, y)):
					scale = 1.0 + float(pop_timers[Vector2i(x, y)]) * 0.9
				if selected == Vector2i(x, y):
					var pulse := 1.0 + 0.07 * sin(time * 7.0)
					draw_arc(c, cs * 0.48 * pulse, 0, TAU, 40, Color.WHITE, 4.5 * S)
					scale *= pulse
				_draw_gem(c, cs * 0.40 * scale, v)
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	# target progress + moves
	var y := top_y() + 84.0 * S
	chip(Rect2(margin(), y, 300.0 * S, 56.0 * S), "TARGET  " + str(target), 27.0)
	chip(Rect2(W - margin() - 300.0 * S, y, 300.0 * S, 56.0 * S), "MOVES  " + str(moves_left), 27.0)
	var frac := clampf(float(score) / float(target), 0.0, 1.0)
	rr(Rect2(margin(), y + 72.0 * S, W - 2.0 * margin(), 18.0 * S), Color(0, 0, 0, 0.4), 9.0 * S)
	rr(Rect2(margin(), y + 72.0 * S, (W - 2.0 * margin()) * frac, 18.0 * S), col("accent2"), 9.0 * S)
	text_center("Reach the target before moves run out!", Vector2(W / 2.0, br.end.y + 58.0 * S), 28.0 * S, Color(1, 1, 1, 0.85), W - 60.0 * S)
