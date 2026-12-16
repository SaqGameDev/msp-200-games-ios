extends "res://scripts/framework.gd"
# Maze Escape Labyrinth — DFS maze, collect keys, unlock the exit before time runs out.

var cols: int = 11
var rows: int = 17
var walls: Array = [] # rows x cols of [N,E,S,W] bools
var ball_cell := Vector2i(0, 16)
var ball_pos := Vector2.ZERO # pixel position, smoothed
var target_cell := Vector2i(0, 16)
var moving: bool = false
var queued_dir := Vector2i.ZERO
var exit_cell := Vector2i(10, 0)
var key_cells: Array = []
var coin_cells: Array = []
var keys_needed: int = 1
var keys_have: int = 0
var coins_got: int = 0
var time_left: float = 90.0
var time_total: float = 90.0
var last_tick_second: int = -1
var press_pos := Vector2.ZERO
var trail: Array = []
var door_hint_cooldown: float = 0.0

func config() -> Dictionary:
	return {
		"title": "Maze Escape Labyrinth",
		"tagline": "Find the keys, unlock the door, beat the clock!",
		"howto": "Swipe to roll the golden ball through the labyrinth (arrow keys work too, or tap the side of the ball you want to roll toward).\n\nCollect every glowing key to unlock the exit door, and grab coins for bonus points. Reach the door before the timer runs out!\n\nEach level the labyrinth grows larger, with more keys to find.",
		"seed": 1919, "sfx_base": 430.0,
		"music_notes": [220.0, 261.6, 329.6, 440.0, 329.6, 261.6],
		"palette": {"bg_top": Color("#14102e"), "bg_bottom": Color("#2c2350"), "accent": Color("#ffd60a"), "accent2": Color("#ff8a3d"), "panel": Color("#241b45")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	var s := r * 1.7
	var rect := Rect2(c - Vector2(s, s) / 2.0, Vector2(s, s))
	rr(rect, Color("#3a2f63"), r * 0.14, Color("#ffd60a"), 3)
	var wcol := Color("#c9b8ff")
	var u := s / 4.0
	# Stylized maze walls
	draw_line(rect.position + Vector2(u, 0), rect.position + Vector2(u, u * 2.0), wcol, r * 0.09)
	draw_line(rect.position + Vector2(u, u * 2.0), rect.position + Vector2(u * 3.0, u * 2.0), wcol, r * 0.09)
	draw_line(rect.position + Vector2(u * 3.0, u * 2.0), rect.position + Vector2(u * 3.0, u), wcol, r * 0.09)
	draw_line(rect.position + Vector2(u * 2.0, u), rect.position + Vector2(u * 2.0, u * 3.0), wcol, r * 0.09)
	draw_line(rect.position + Vector2(u * 2.0, u * 3.0), rect.position + Vector2(u * 4.0, u * 3.0), wcol, r * 0.09)
	draw_circle(rect.position + Vector2(u * 0.5, u * 3.5), r * 0.17, Color("#ffd60a"))
	draw_circle(rect.position + Vector2(u * 0.44, u * 3.44), r * 0.06, Color(1, 1, 1, 0.8))
	_draw_key(rect.position + Vector2(u * 3.5, u * 0.5), r * 0.30)

func _draw_key(c: Vector2, r: float) -> void:
	draw_arc(c + Vector2(-r * 0.45, 0), r * 0.42, 0, TAU, 24, Color("#ffd60a"), r * 0.20)
	draw_line(c + Vector2(-r * 0.1, 0), c + Vector2(r * 0.95, 0), Color("#ffd60a"), r * 0.20)
	draw_line(c + Vector2(r * 0.62, 0), c + Vector2(r * 0.62, r * 0.42), Color("#ffd60a"), r * 0.18)
	draw_line(c + Vector2(r * 0.95, 0), c + Vector2(r * 0.95, r * 0.52), Color("#ffd60a"), r * 0.18)
	draw_circle(c + Vector2(-r * 0.58, -r * 0.14), r * 0.10, Color(1, 1, 1, 0.75))

func game_start() -> void:
	cols = mini(9 + level * 2, 15)
	rows = cols + 6
	keys_needed = mini(level, 3)
	keys_have = 0
	coins_got = 0
	moving = false
	queued_dir = Vector2i.ZERO
	trail.clear()
	door_hint_cooldown = 0.0
	_generate()
	ball_cell = Vector2i(0, rows - 1)
	target_cell = ball_cell
	ball_pos = cell_center(ball_cell)
	time_total = 40.0 + float(cols * rows) * 0.28 + float(keys_needed) * 12.0
	time_left = time_total
	last_tick_second = -1
	set_hint("Find " + str(keys_needed) + (" key!" if keys_needed == 1 else " keys!"))

func _generate() -> void:
	walls.clear()
	for y in rows:
		var row: Array = []
		for x in cols:
			row.append([true, true, true, true])
		walls.append(row)
	# Iterative DFS carving.
	var visited: Dictionary = {}
	var start := Vector2i(0, rows - 1)
	visited[str(start.x) + "," + str(start.y)] = true
	var stack: Array = [start]
	var dirs := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
	while not stack.is_empty():
		var cur: Vector2i = stack[stack.size() - 1]
		var options: Array = []
		for d in 4:
			var n: Vector2i = cur + dirs[d]
			if n.x >= 0 and n.y >= 0 and n.x < cols and n.y < rows and not visited.has(str(n.x) + "," + str(n.y)):
				options.append(d)
		if options.is_empty():
			stack.pop_back()
			continue
		var d: int = int(options[rng.randi_range(0, options.size() - 1)])
		var nxt: Vector2i = cur + dirs[d]
		walls[cur.y][cur.x][d] = false
		walls[nxt.y][nxt.x][(d + 2) % 4] = false
		visited[str(nxt.x) + "," + str(nxt.y)] = true
		stack.append(nxt)
	# A few extra loops so the maze is forgiving to explore.
	for i in cols:
		var x := rng.randi_range(0, cols - 2)
		var y := rng.randi_range(0, rows - 1)
		walls[y][x][1] = false
		walls[y][x + 1][3] = false
	# Exit = farthest cell from start (BFS). Keys at far, spread-out cells.
	var dist := _bfs(start)
	var farthest := start
	var best_d := -1
	var cells_by_dist: Array = []
	for y in rows:
		for x in cols:
			var d := int(dist.get(str(x) + "," + str(y), 0))
			cells_by_dist.append([d, Vector2i(x, y)])
			if d > best_d:
				best_d = d
				farthest = Vector2i(x, y)
	exit_cell = farthest
	cells_by_dist.sort_custom(func(a, b): return int(a[0]) > int(b[0]))
	key_cells.clear()
	for item in cells_by_dist:
		if key_cells.size() >= keys_needed:
			break
		var cell: Vector2i = item[1]
		if cell == exit_cell or cell == start:
			continue
		var ok := true
		for k in key_cells:
			if absi(cell.x - Vector2i(k).x) + absi(cell.y - Vector2i(k).y) < 5:
				ok = false
		if ok:
			key_cells.append(cell)
	while key_cells.size() < keys_needed:
		key_cells.append(Vector2i(rng.randi_range(0, cols - 1), rng.randi_range(0, rows - 1)))
	# Coins sprinkled on random free cells.
	coin_cells.clear()
	var coin_target := 10 + level * 2
	var guard := 0
	while coin_cells.size() < coin_target and guard < 300:
		guard += 1
		var cell := Vector2i(rng.randi_range(0, cols - 1), rng.randi_range(0, rows - 1))
		if cell != start and cell != exit_cell and not key_cells.has(cell) and not coin_cells.has(cell):
			coin_cells.append(cell)

func _bfs(start: Vector2i) -> Dictionary:
	var dist: Dictionary = {str(start.x) + "," + str(start.y): 0}
	var queue: Array = [start]
	var dirs := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		for d in 4:
			if walls[cur.y][cur.x][d]:
				continue
			var n: Vector2i = cur + dirs[d]
			if n.x < 0 or n.y < 0 or n.x >= cols or n.y >= rows:
				continue
			var key := str(n.x) + "," + str(n.y)
			if not dist.has(key):
				dist[key] = int(dist[str(cur.x) + "," + str(cur.y)]) + 1
				queue.append(n)
	return dist

func maze_rect() -> Rect2:
	var avail_w := W - 2.0 * margin() * 0.7
	var avail_h := bottom_y() - top_y() - 164.0 * S
	var cell := minf(avail_w / float(cols), avail_h / float(rows))
	return Rect2(W / 2.0 - cell * cols / 2.0, top_y() + 150.0 * S, cell * cols, cell * rows)

func cell_center(cell: Vector2i) -> Vector2:
	var mr := maze_rect()
	var cs := mr.size.x / cols
	return mr.position + Vector2((cell.x + 0.5) * cs, (cell.y + 0.5) * cs)

func _can_go(from: Vector2i, dir: Vector2i) -> bool:
	var d := 0
	if dir == Vector2i(1, 0): d = 1
	elif dir == Vector2i(0, 1): d = 2
	elif dir == Vector2i(-1, 0): d = 3
	return not walls[from.y][from.x][d]

func _try_step(dir: Vector2i) -> void:
	if moving:
		queued_dir = dir
		return
	if _can_go(ball_cell, dir):
		target_cell = ball_cell + dir
		moving = true
		play_sfx("bounce", 0.7)
	else:
		add_shake(2.5)
		play_sfx("hit", 0.65)

func game_press(pos: Vector2) -> void:
	press_pos = pos

func game_drag(pos: Vector2, _rel: Vector2) -> void:
	var delta := pos - press_pos
	if delta.length() > 38.0 * S:
		if absf(delta.x) > absf(delta.y):
			_try_step(Vector2i(1 if delta.x > 0 else -1, 0))
		else:
			_try_step(Vector2i(0, 1 if delta.y > 0 else -1))
		press_pos = pos

func game_release(pos: Vector2) -> void:
	if pos.distance_to(press_pos) < 24.0 * S:
		# Tap toward a direction relative to the ball.
		var delta := pos - ball_pos
		if delta.length() > 30.0 * S:
			if absf(delta.x) > absf(delta.y):
				_try_step(Vector2i(1 if delta.x > 0 else -1, 0))
			else:
				_try_step(Vector2i(0, 1 if delta.y > 0 else -1))

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	match k:
		KEY_LEFT, KEY_A: _try_step(Vector2i(-1, 0))
		KEY_RIGHT, KEY_D: _try_step(Vector2i(1, 0))
		KEY_UP, KEY_W: _try_step(Vector2i(0, -1))
		KEY_DOWN, KEY_S: _try_step(Vector2i(0, 1))

func game_update(delta: float) -> void:
	door_hint_cooldown = maxf(0.0, door_hint_cooldown - delta)
	time_left -= delta
	if time_left <= 10.5 and time_left > 0.0:
		var sec := int(ceil(time_left))
		if sec != last_tick_second:
			last_tick_second = sec
			play_sfx("click", 1.6)
	if time_left <= 0.0:
		time_left = 0.0
		add_shake(10.0)
		finish_game(false, "Time ran out in the labyrinth! You found " + str(keys_have) + " of " + str(keys_needed) + " keys and " + str(coins_got) + " coins.")
		return
	if moving:
		var dest := cell_center(target_cell)
		var cs := maze_rect().size.x / cols
		ball_pos = ball_pos.move_toward(dest, cs * 6.5 * delta)
		trail.append(ball_pos)
		if trail.size() > 14:
			trail.pop_front()
		if ball_pos.distance_to(dest) < 1.5:
			ball_pos = dest
			ball_cell = target_cell
			moving = false
			_on_enter_cell()
			if state != State.PLAY:
				return
			if queued_dir != Vector2i.ZERO:
				var q := queued_dir
				queued_dir = Vector2i.ZERO
				if _can_go(ball_cell, q):
					target_cell = ball_cell + q
					moving = true

func _on_enter_cell() -> void:
	if coin_cells.has(ball_cell):
		coin_cells.erase(ball_cell)
		coins_got += 1
		add_score(25)
		play_sfx("coin", 1.2)
		burst(ball_pos, col("accent"), 8, 150.0)
		floater(ball_pos + Vector2(0, -34.0 * S), "+25", col("accent"))
	if key_cells.has(ball_cell):
		key_cells.erase(ball_cell)
		keys_have += 1
		add_score(100)
		play_sfx("match", 1.25)
		burst(ball_pos, col("accent2"), 20, 260.0)
		if keys_have >= keys_needed:
			floater(ball_pos + Vector2(0, -44.0 * S), "DOOR UNLOCKED!", col("accent2"))
			set_hint("The exit door is open — go!")
		else:
			floater(ball_pos + Vector2(0, -44.0 * S), "KEY " + str(keys_have) + "/" + str(keys_needed), col("accent2"))
	if ball_cell == exit_cell:
		if keys_have >= keys_needed:
			var bonus := int(time_left) * 5
			add_score(bonus)
			burst(ball_pos, col("accent"), 30, 340.0)
			finish_game(true, "You escaped with " + str(int(time_left)) + "s to spare and " + str(coins_got) + " coins! Time bonus +" + str(bonus) + ".")
		elif door_hint_cooldown <= 0.0:
			door_hint_cooldown = 2.5
			play_sfx("hit", 0.8)
			add_shake(4.0)
			set_hint("Locked! Find " + str(keys_needed - keys_have) + " more key(s).")

func setup_demo() -> void:
	score = 425
	coins_got = 7
	keys_have = keys_needed
	# Park the ball mid-maze with a few coins already collected.
	ball_cell = Vector2i(cols / 2, rows / 2)
	target_cell = ball_cell
	ball_pos = cell_center(ball_cell)
	moving = false
	if coin_cells.size() > 4:
		coin_cells = coin_cells.slice(4)
	time_left = time_total * 0.62

func game_draw() -> void:
	var mr := maze_rect()
	var cs := mr.size.x / cols
	rr(mr.grow(14.0 * S), Color("#1d1738"), 20.0 * S, Color(col("accent"), 0.4), 2)
	# Stone floor
	for y in rows:
		for x in cols:
			var rect := Rect2(mr.position + Vector2(x * cs, y * cs), Vector2(cs, cs))
			draw_rect(rect, Color("#3d3470") if (x + y) % 2 == 0 else Color("#372e63"))
			var r := RandomNumberGenerator.new()
			r.seed = 300 + x * 17 + y * 41
			draw_circle(rect.position + Vector2(r.randf() * cs, r.randf() * cs), 2.6 * S, Color(1, 1, 1, 0.10))
	# Exit door
	var ec := cell_center(exit_cell)
	var door := Rect2(ec - Vector2(cs * 0.34, cs * 0.42), Vector2(cs * 0.68, cs * 0.84))
	var unlocked := keys_have >= keys_needed
	draw_circle(ec, cs * 0.62, Color(0.2, 1.0, 0.5, 0.22) if unlocked else Color(1.0, 0.35, 0.3, 0.16))
	rr(door, Color("#7c4a21") if not unlocked else Color("#2e9e4f"), cs * 0.30)
	rr(door.grow(-cs * 0.07), Color("#96602c") if not unlocked else Color("#3fbf63"), cs * 0.24)
	draw_line(ec + Vector2(0, -cs * 0.36), ec + Vector2(0, cs * 0.36), Color(0, 0, 0, 0.3), 3.0 * S)
	if unlocked:
		text_center("★", ec, cs * 0.55, Color.WHITE, cs)
	else:
		draw_circle(ec + Vector2(0, -cs * 0.08), cs * 0.13, Color("#ffd60a"))
		rr(Rect2(ec - Vector2(cs * 0.13, 0), Vector2(cs * 0.26, cs * 0.24)), Color("#ffd60a"), cs * 0.05)
		draw_circle(ec + Vector2(0, cs * 0.10), cs * 0.045, Color("#5b4300"))
	# Coins
	for cell in coin_cells:
		var cc := cell_center(cell)
		var squash := absf(cos(time * 3.4 + float(cell.x * 3 + cell.y)))
		var rw := cs * 0.20 * maxf(0.25, squash)
		draw_circle(cc + Vector2(0, cs * 0.06), cs * 0.20, Color(0, 0, 0, 0.25))
		var pts := PackedVector2Array()
		for i in 20:
			var a := i * TAU / 20.0
			pts.append(cc + Vector2(cos(a) * rw, sin(a) * cs * 0.20))
		draw_colored_polygon(pts, Color("#ffd60a"))
		draw_arc(cc, cs * 0.13, 0, TAU, 20, Color("#e0a800"), 2.5 * S)
	# Keys
	for cell in key_cells:
		var kc := cell_center(cell) + Vector2(0, sin(time * 3.0 + float(cell.x + cell.y)) * 4.0 * S)
		draw_circle(kc, cs * 0.44, Color(1.0, 0.84, 0.1, 0.20 + 0.08 * sin(time * 5.0)))
		_draw_key(kc, cs * 0.34)
	# Walls (draw each segment once: north + west per cell, plus far edges)
	var wall_w := maxf(5.0 * S, cs * 0.13)
	for y in rows:
		for x in cols:
			var tl := mr.position + Vector2(x * cs, y * cs)
			var w: Array = walls[y][x]
			if w[0]:
				_draw_wall(tl, tl + Vector2(cs, 0), wall_w)
			if w[3]:
				_draw_wall(tl, tl + Vector2(0, cs), wall_w)
			if y == rows - 1 and w[2]:
				_draw_wall(tl + Vector2(0, cs), tl + Vector2(cs, cs), wall_w)
			if x == cols - 1 and w[1]:
				_draw_wall(tl + Vector2(cs, 0), tl + Vector2(cs, cs), wall_w)
	# Torch darkness + glow around the ball
	draw_rect(mr, Color(0.02, 0.01, 0.08, 0.34))
	for i in range(6, 0, -1):
		draw_circle(ball_pos, cs * 0.85 * float(i), Color(1.0, 0.78, 0.35, 0.045))
	draw_circle(ball_pos, cs * 1.15, Color(1.0, 0.85, 0.45, 0.13))
	# Trail + ball
	for i in trail.size():
		var a := float(i) / maxf(1.0, float(trail.size()))
		draw_circle(Vector2(trail[i]), cs * 0.30 * a, Color(1.0, 0.84, 0.1, 0.20 * a))
	var br := cs * 0.32
	draw_circle(ball_pos + Vector2(0, br * 0.55), br * 0.9, Color(0, 0, 0, 0.35))
	draw_circle(ball_pos, br, Color("#e0a800"))
	draw_circle(ball_pos + Vector2(-br * 0.18, -br * 0.18), br * 0.82, Color("#ffd60a"))
	draw_circle(ball_pos + Vector2(-br * 0.34, -br * 0.38), br * 0.30, Color(1, 1, 1, 0.85))
	draw_arc(ball_pos, br * 0.72, 0.5, 2.4, 20, Color("#b8860b"), 3.0 * S)
	# HUD: score, timer bar, keys
	hud("SCORE  " + str(score), "")
	var frac := clampf(time_left / maxf(1.0, time_total), 0.0, 1.0)
	var bar := Rect2(W / 2.0 - 130.0 * S, top_y(), 260.0 * S, 54.0 * S)
	rr(bar, Color(0, 0, 0, 0.35), 27.0 * S, Color(1, 1, 1, 0.25), 1)
	var fill_col := Color("#2ee66b") if frac > 0.35 else (Color("#ffd60a") if frac > 0.18 else Color("#ff2e63"))
	if time_left <= 10.5:
		fill_col = Color("#ff2e63") if fmod(time, 0.6) < 0.3 else Color.WHITE
	rr(Rect2(bar.position + Vector2(4, 4) * S, Vector2((bar.size.x - 8.0 * S) * frac, bar.size.y - 8.0 * S)), fill_col, 22.0 * S)
	text_center(str(int(ceil(time_left))) + "s", bar.get_center(), 28.0 * S, Color("#14102e"), bar.size.x)
	# Key pips
	for i in keys_needed:
		var kc := Vector2(W - margin() - 120.0 * S + i * 52.0 * S, top_y() + 92.0 * S)
		draw_circle(kc, 24.0 * S, Color(0, 0, 0, 0.35))
		if i < keys_have:
			_draw_key(kc, 17.0 * S)
		else:
			draw_arc(kc, 10.0 * S, 0, TAU, 18, Color(1, 1, 1, 0.4), 3.0 * S)
	chip(Rect2(margin(), top_y() + 68.0 * S, 190.0 * S, 50.0 * S), "LV " + str(level) + "   COINS " + str(coins_got), 24.0)

func _draw_wall(a: Vector2, b: Vector2, w: float) -> void:
	draw_line(a + Vector2(0, w * 0.35), b + Vector2(0, w * 0.35), Color(0, 0, 0, 0.35), w)
	draw_line(a, b, Color("#8f7fd6"), w)
	draw_line(a - Vector2(0, w * 0.22), b - Vector2(0, w * 0.22), Color("#c9b8ff"), w * 0.4)
	draw_circle(a, w * 0.52, Color("#8f7fd6"))
	draw_circle(b, w * 0.52, Color("#8f7fd6"))
