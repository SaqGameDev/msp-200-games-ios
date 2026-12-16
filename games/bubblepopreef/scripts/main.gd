extends "res://scripts/framework.gd"
# Bubble Pop Reef — aim the bubble cannon, match 3+ colours, drop the floaters.

const COLS := 10
const MAX_ROWS := 16
const COLORS := [Color("#ff5a7a"), Color("#ffb703"), Color("#2ee66b"), Color("#00b4d8"), Color("#9b5de5"), Color("#ff7b00"), Color("#43e8c8")]

var grid: Array = [] # rows of ints, -1 empty
var parity_base: int = 0
var descend: float = 0.0 # pixels the ceiling has crept down
var push_timer: float = 0.0
var shots_since_push: int = 0
var aim_angle: float = 0.0 # radians from straight up, + = right
var aiming: bool = false
var flying: bool = false
var fly_pos: Vector2 = Vector2.ZERO
var fly_vel: Vector2 = Vector2.ZERO
var fly_color: int = 0
var current_color: int = 0
var next_color: int = 1
var falling: Array = [] # {p, v, c}
var popped_total: int = 0
var ended: bool = false

func config() -> Dictionary:
	return {
		"title": "Bubble Pop Reef",
		"tagline": "Pop matching bubbles and save the reef!",
		"howto": "Drag to aim the bubble cannon, release to shoot.\n\nMatch 3 or more bubbles of the same colour to pop them. Bubbles left floating will drop for bonus points.\n\nNew rows push down from the top — clear every bubble to win, but do not let them cross the dashed line!",
		"seed": 1101, "sfx_base": 560.0,
		"music_notes": [392.0, 494.0, 587.3, 784.0, 587.3, 494.0],
		"palette": {"bg_top": Color("#063a5e"), "bg_bottom": Color("#0a7ea4"), "accent": Color("#ff8fab"), "accent2": Color("#ffd60a"), "panel": Color("#073b5c")},
	}

func color_count() -> int:
	return mini(3 + level, COLORS.size())

func cell_d() -> float:
	return (W - 2.0 * margin()) / (float(COLS) + 0.5)

func row_h() -> float:
	return cell_d() * 0.87

func grid_top() -> float:
	return top_y() + 96.0 * S + descend

func danger_y() -> float:
	return H - 330.0 * S

func cannon_pos() -> Vector2:
	return Vector2(W / 2.0, H - 190.0 * S)

func cell_center(r: int, c: int) -> Vector2:
	var d := cell_d()
	var off := d * 0.5 if (r + parity_base) % 2 == 1 else 0.0
	return Vector2(margin() + d * 0.5 + c * d + off, grid_top() + d * 0.5 + r * row_h())

func in_grid(r: int, c: int) -> bool:
	return r >= 0 and r < MAX_ROWS and c >= 0 and c < COLS

func neighbors(r: int, c: int) -> Array:
	var out: Array = []
	var odd := (r + parity_base) % 2 == 1
	var dirs: Array = [[0, -1], [0, 1]]
	if odd:
		dirs.append_array([[-1, 0], [-1, 1], [1, 0], [1, 1]])
	else:
		dirs.append_array([[-1, -1], [-1, 0], [1, -1], [1, 0]])
	for d in dirs:
		var nr: int = r + int(d[0])
		var nc: int = c + int(d[1])
		if in_grid(nr, nc):
			out.append(Vector2i(nr, nc))
	return out

func game_start() -> void:
	grid.clear()
	parity_base = 0
	descend = 0.0
	push_timer = 0.0
	shots_since_push = 0
	aim_angle = 0.0
	aiming = false
	flying = false
	falling.clear()
	popped_total = 0
	ended = false
	var start_rows := mini(4 + level, 8)
	for r in MAX_ROWS:
		var row: Array = []
		for c in COLS:
			if r < start_rows:
				# bias toward the left neighbour so clusters form
				if c > 0 and rng.randf() < 0.42:
					row.append(int(row[c - 1]))
				else:
					row.append(rng.randi_range(0, color_count() - 1))
			else:
				row.append(-1)
		grid.append(row)
	current_color = _pick_color()
	next_color = _pick_color()
	set_hint("Drag to aim, release to shoot!")

func _colors_present() -> Array:
	var seen: Array = []
	for r in MAX_ROWS:
		for c in COLS:
			var v := int(grid[r][c])
			if v >= 0 and not seen.has(v):
				seen.append(v)
	return seen

func _pick_color() -> int:
	var present := _colors_present()
	if present.is_empty():
		return rng.randi_range(0, color_count() - 1)
	return int(present[rng.randi_range(0, present.size() - 1)])

func _aim_at(pos: Vector2) -> void:
	var d := pos - cannon_pos()
	if d.length() < 8.0 * S:
		return
	aim_angle = clampf(atan2(d.x, -d.y), -1.25, 1.25)

func game_press(pos: Vector2) -> void:
	if flying or ended:
		return
	aiming = true
	_aim_at(pos)

func game_drag(pos: Vector2, _relative: Vector2) -> void:
	if aiming:
		_aim_at(pos)

func game_release(_pos: Vector2) -> void:
	if aiming and not flying and not ended:
		_shoot()
	aiming = false

func game_key(keycode: int, pressed: bool) -> void:
	if not pressed or ended:
		return
	match keycode:
		KEY_LEFT, KEY_A:
			aim_angle = clampf(aim_angle - 0.09, -1.25, 1.25)
		KEY_RIGHT, KEY_D:
			aim_angle = clampf(aim_angle + 0.09, -1.25, 1.25)
		KEY_SPACE, KEY_ENTER, KEY_UP, KEY_W:
			if not flying:
				_shoot()

func _shoot() -> void:
	flying = true
	fly_color = current_color
	fly_pos = cannon_pos() + Vector2(sin(aim_angle), -cos(aim_angle)) * cell_d() * 0.75
	fly_vel = Vector2(sin(aim_angle), -cos(aim_angle)) * 1150.0 * S
	current_color = next_color
	next_color = _pick_color()
	play_sfx("shoot", 1.25)

func game_update(delta: float) -> void:
	# falling dropped bubbles
	for f in falling:
		f["v"] = Vector2(f["v"]) + Vector2(0, 1500.0 * S) * delta
		f["p"] = Vector2(f["p"]) + Vector2(f["v"]) * delta
	falling = falling.filter(func(f): return Vector2(f["p"]).y < H + 60.0 * S)
	if ended:
		return
	# ceiling slowly descends; a fresh row pushes in on a timer
	var push_interval := maxf(16.0, 34.0 - level * 2.5)
	push_timer += delta
	descend = row_h() * clampf(push_timer / push_interval, 0.0, 1.0)
	if push_timer >= push_interval:
		push_timer = 0.0
		descend = 0.0
		_push_row()
		if ended:
			return
	if flying:
		_update_flying(delta)

func _push_row() -> void:
	# game over if the bottom occupied row would be pushed off the grid
	for c in COLS:
		if int(grid[MAX_ROWS - 1][c]) >= 0:
			_game_over()
			return
	grid.pop_back()
	parity_base = 1 - parity_base
	var row: Array = []
	for c in COLS:
		if c > 0 and rng.randf() < 0.4:
			row.append(int(row[c - 1]))
		else:
			row.append(rng.randi_range(0, color_count() - 1))
	grid.push_front(row)
	play_sfx("splash", 0.8)
	_check_danger()

func _update_flying(delta: float) -> void:
	var d := cell_d()
	var steps := 4
	for i in steps:
		fly_pos += fly_vel * delta / steps
		if fly_pos.x < margin() + d * 0.5:
			fly_pos.x = margin() + d * 0.5
			fly_vel.x = absf(fly_vel.x)
			play_sfx("bounce", 1.3)
		elif fly_pos.x > W - margin() - d * 0.5:
			fly_pos.x = W - margin() - d * 0.5
			fly_vel.x = -absf(fly_vel.x)
			play_sfx("bounce", 1.3)
		if fly_pos.y <= grid_top() + d * 0.5:
			_land()
			return
		for r in MAX_ROWS:
			for c in COLS:
				if int(grid[r][c]) >= 0 and fly_pos.distance_to(cell_center(r, c)) < d * 0.88:
					_land()
					return

func _land() -> void:
	flying = false
	# nearest empty cell that touches the cluster (or the ceiling row)
	var best := Vector2i(-1, -1)
	var best_dist := 1e9
	for r in MAX_ROWS:
		for c in COLS:
			if int(grid[r][c]) >= 0:
				continue
			var touches := r == 0
			if not touches:
				for n in neighbors(r, c):
					if int(grid[n.x][n.y]) >= 0:
						touches = true
						break
			if not touches:
				continue
			var dist := fly_pos.distance_to(cell_center(r, c))
			if dist < best_dist:
				best_dist = dist
				best = Vector2i(r, c)
	if best.x < 0:
		_game_over()
		return
	grid[best.x][best.y] = fly_color
	play_sfx("pop", 0.95)
	_resolve(best.x, best.y)
	if ended:
		return
	shots_since_push += 1
	if _colors_present().is_empty():
		ended = true
		var bonus := 300 + level * 100
		add_score(bonus)
		finish_game(true, "The reef is clear! Bonus +" + str(bonus) + ". Bubbles popped: " + str(popped_total) + ".", "Reef Saved!")
		return
	_check_danger()

func _resolve(r: int, c: int) -> void:
	var color := int(grid[r][c])
	# flood fill same colour
	var cluster: Array = []
	var seen := {}
	var stack: Array = [Vector2i(r, c)]
	seen[Vector2i(r, c)] = true
	while not stack.is_empty():
		var cur: Vector2i = stack.pop_back()
		cluster.append(cur)
		for n in neighbors(cur.x, cur.y):
			if not seen.has(n) and int(grid[n.x][n.y]) == color:
				seen[n] = true
				stack.append(n)
	if cluster.size() < 3:
		return
	for cell in cluster:
		burst(cell_center(cell.x, cell.y), COLORS[color], 10, 220.0)
		grid[cell.x][cell.y] = -1
	popped_total += cluster.size()
	add_score(cluster.size() * 10)
	floater(cell_center(r, c), "+" + str(cluster.size() * 10), col("accent2"))
	play_sfx("match", 1.0 + cluster.size() * 0.04)
	# drop bubbles no longer connected to the ceiling
	var anchored := {}
	var queue: Array = []
	for cc in COLS:
		if int(grid[0][cc]) >= 0:
			anchored[Vector2i(0, cc)] = true
			queue.append(Vector2i(0, cc))
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_back()
		for n in neighbors(cur.x, cur.y):
			if not anchored.has(n) and int(grid[n.x][n.y]) >= 0:
				anchored[n] = true
				queue.append(n)
	var dropped := 0
	for rr in MAX_ROWS:
		for cc in COLS:
			var v := int(grid[rr][cc])
			if v >= 0 and not anchored.has(Vector2i(rr, cc)):
				falling.append({"p": cell_center(rr, cc), "v": Vector2(rng.randf_range(-40.0, 40.0) * S, rng.randf_range(-30.0, 60.0) * S), "c": v})
				grid[rr][cc] = -1
				dropped += 1
	if dropped > 0:
		add_score(dropped * 20)
		popped_total += dropped
		floater(Vector2(W / 2.0, danger_y() - 40.0 * S), "DROP BONUS +" + str(dropped * 20), col("accent2"))
		play_sfx("coin", 1.1)

func _check_danger() -> void:
	if ended:
		return
	for r in MAX_ROWS:
		for c in COLS:
			if int(grid[r][c]) >= 0 and cell_center(r, c).y > danger_y():
				_game_over()
				return

func _game_over() -> void:
	if ended:
		return
	ended = true
	add_shake(8.0)
	finish_game(false, "The bubbles crossed the line! You popped " + str(popped_total) + " bubbles on level " + str(level) + ".", "Reef Overrun")

func setup_demo() -> void:
	score = 420
	popped_total = 31
	aim_angle = -0.38
	aiming = true
	# clear a pocket so the board looks mid-game, add falling bubbles
	for r in range(3, 6):
		for c in range(4, 7):
			grid[r][c] = -1
	for i in 4:
		falling.append({"p": Vector2(W * (0.35 + 0.1 * i), H * (0.52 + 0.04 * i)), "v": Vector2(0, 120.0 * S), "c": i % color_count()})

# ---------- drawing ----------
func draw_emblem(c: Vector2, r: float) -> void:
	_draw_bubble(c + Vector2(-r * 0.42, -r * 0.42), r * 0.42, 0)
	_draw_bubble(c + Vector2(r * 0.42, -r * 0.42), r * 0.42, 3)
	_draw_bubble(c + Vector2(0, r * 0.05), r * 0.42, 1)
	_draw_bubble(c + Vector2(-r * 0.3, r * 0.62), r * 0.3, 2)
	_draw_bubble(c + Vector2(r * 0.45, r * 0.6), r * 0.26, 4)

func _draw_bubble(p: Vector2, rad: float, color_idx: int) -> void:
	var base: Color = COLORS[color_idx % COLORS.size()]
	draw_circle(p + Vector2(0, rad * 0.12), rad, Color(0, 0, 0, 0.18))
	draw_circle(p, rad, base)
	draw_circle(p, rad * 0.82, base.lightened(0.18))
	draw_arc(p, rad * 0.94, 0, TAU, 32, base.darkened(0.22), maxf(2.0, rad * 0.09))
	draw_circle(p + Vector2(-rad * 0.36, -rad * 0.4), rad * 0.24, Color(1, 1, 1, 0.85))
	draw_circle(p + Vector2(rad * 0.3, rad * 0.42), rad * 0.12, Color(1, 1, 1, 0.4))

func _draw_decor() -> void:
	# god rays
	for i in 4:
		var x := W * (0.12 + 0.24 * i) + sin(time * 0.4 + i) * 14.0 * S
		draw_colored_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + 70.0 * S, 0), Vector2(x + 190.0 * S, H * 0.72), Vector2(x + 40.0 * S, H * 0.72)]), Color(1, 1, 1, 0.05))
	# rising micro-bubbles
	var r := RandomNumberGenerator.new()
	r.seed = 777
	for i in 26:
		var bx := r.randf() * W
		var speed := r.randf_range(24.0, 60.0)
		var by := H - fmod(r.randf() * H + time * speed * S, H)
		draw_arc(Vector2(bx + sin(time * 2.0 + i) * 6.0 * S, by), r.randf_range(3.0, 8.0) * S, 0, TAU, 14, Color(1, 1, 1, 0.35), 1.6)
	# fish
	for i in 3:
		var dir := 1.0 if i % 2 == 0 else -1.0
		var fx := fmod(time * (36.0 + i * 13.0) * S * dir + i * W * 0.4, W + 160.0 * S)
		if dir < 0.0:
			fx = W - fx
		var fy := H * (0.58 + 0.11 * i) + sin(time * 2.2 + i * 2.0) * 12.0 * S
		_draw_fish(Vector2(fx - 80.0 * S, fy), 30.0 * S, dir, [Color("#ffb703"), Color("#ff8fab"), Color("#43e8c8")][i])
	# sandy floor
	draw_rect(Rect2(0, H - 96.0 * S, W, 96.0 * S), Color("#e8d29a"))
	draw_rect(Rect2(0, H - 96.0 * S, W, 12.0 * S), Color("#f4e3b2"))
	# seaweed
	for i in 7:
		var sx := W * (0.05 + 0.15 * i)
		var sway := sin(time * 1.7 + i * 1.3) * 16.0 * S
		var pts := PackedVector2Array()
		for k in 7:
			var t := float(k) / 6.0
			pts.append(Vector2(sx + sway * t * t, H - 70.0 * S - t * (120.0 + (i % 3) * 45.0) * S))
		draw_polyline(pts, Color("#1e9e6a"), 11.0 * S)
	# coral
	_draw_coral(Vector2(W * 0.1, H - 78.0 * S), 62.0 * S, Color("#ff7b9c"))
	_draw_coral(Vector2(W * 0.9, H - 78.0 * S), 76.0 * S, Color("#ff9e5e"))
	_draw_coral(Vector2(W * 0.78, H - 70.0 * S), 44.0 * S, Color("#c77dff"))

func _draw_fish(p: Vector2, size: float, dir: float, color: Color) -> void:
	var pts := PackedVector2Array([p + Vector2(-size, 0) * Vector2(dir, 1), p + Vector2(-size * 0.1, -size * 0.55) * Vector2(dir, 1), p + Vector2(size * 0.7, 0) * Vector2(dir, 1), p + Vector2(-size * 0.1, size * 0.55) * Vector2(dir, 1)])
	draw_colored_polygon(pts, color)
	draw_colored_polygon(PackedVector2Array([p + Vector2(size * 0.62, 0) * Vector2(dir, 1), p + Vector2(size * 1.25, -size * 0.55) * Vector2(dir, 1), p + Vector2(size * 1.25, size * 0.55) * Vector2(dir, 1)]), color.darkened(0.18))
	draw_circle(p + Vector2(-size * 0.55 * dir, -size * 0.12), size * 0.11, Color("#123"))

func _draw_coral(base: Vector2, size: float, color: Color) -> void:
	for i in 5:
		var a := -PI / 2.0 + (i - 2) * 0.42
		var tip := base + Vector2(cos(a), sin(a)) * size * (0.7 + 0.14 * (i % 3))
		draw_line(base, tip, color, size * 0.2)
		draw_circle(tip, size * 0.13, color.lightened(0.25))
		draw_line(tip, tip + Vector2(cos(a - 0.6), sin(a - 0.6)) * size * 0.34, color, size * 0.12)
		draw_circle(tip + Vector2(cos(a - 0.6), sin(a - 0.6)) * size * 0.34, size * 0.09, color.lightened(0.3))

func game_draw() -> void:
	_draw_decor()
	var d := cell_d()
	# playfield frame + ceiling
	var frame := Rect2(margin() - 8.0 * S, top_y() + 88.0 * S, W - 2.0 * margin() + 16.0 * S, danger_y() - top_y() - 60.0 * S)
	rr(frame, Color(0, 0, 0, 0.14), 18.0 * S, Color(1, 1, 1, 0.22), 2)
	draw_rect(Rect2(frame.position.x, grid_top() - 14.0 * S, frame.size.x, 12.0 * S), Color("#8a5a3b"))
	# danger line
	var dx := frame.position.x + 8.0 * S
	while dx < frame.end.x - 26.0 * S:
		draw_line(Vector2(dx, danger_y()), Vector2(dx + 22.0 * S, danger_y()), Color(1, 0.35, 0.35, 0.8), 4.0 * S)
		dx += 38.0 * S
	# grid bubbles
	for r in MAX_ROWS:
		for c in COLS:
			var v := int(grid[r][c])
			if v >= 0:
				_draw_bubble(cell_center(r, c), d * 0.48, v)
	for f in falling:
		_draw_bubble(Vector2(f["p"]), d * 0.48, int(f["c"]))
	# aim guide with one wall bounce
	if not flying and not ended:
		var p := cannon_pos() + Vector2(sin(aim_angle), -cos(aim_angle)) * d * 0.8
		var v := Vector2(sin(aim_angle), -cos(aim_angle))
		for i in 16:
			p += v * 34.0 * S
			if p.x < margin() + d * 0.5 or p.x > W - margin() - d * 0.5:
				v.x = -v.x
				p.x = clampf(p.x, margin() + d * 0.5, W - margin() - d * 0.5)
			if p.y < grid_top() + d * 0.5:
				break
			draw_circle(p, (6.5 - i * 0.22) * S, Color(1, 1, 1, 0.75 - i * 0.035))
	if flying:
		_draw_bubble(fly_pos, d * 0.48, fly_color)
	# cannon
	var cp := cannon_pos()
	var dirv := Vector2(sin(aim_angle), -cos(aim_angle))
	var perp := Vector2(dirv.y, -dirv.x)
	draw_colored_polygon(PackedVector2Array([cp + perp * 30.0 * S, cp - perp * 30.0 * S, cp + dirv * 86.0 * S - perp * 19.0 * S, cp + dirv * 86.0 * S + perp * 19.0 * S]), Color("#5b4a8a"))
	draw_circle(cp, 46.0 * S, Color("#7a63b8"))
	draw_arc(cp, 46.0 * S, 0, TAU, 36, Color("#4a3a75"), 5.0 * S)
	draw_circle(cp + Vector2(-14, -16) * S, 13.0 * S, Color(1, 1, 1, 0.35))
	_draw_bubble(cp + dirv * 58.0 * S, d * 0.46, current_color)
	# next bubble preview
	var np := Vector2(W - margin() - 52.0 * S, H - 190.0 * S)
	rr(Rect2(np - Vector2(52, 66) * S, Vector2(104, 132) * S), Color(0, 0, 0, 0.3), 18.0 * S, Color(1, 1, 1, 0.3), 2)
	text_center("NEXT", np + Vector2(0, -40) * S, 24.0 * S, Color.WHITE, 104.0 * S)
	_draw_bubble(np + Vector2(0, 14) * S, d * 0.4, next_color)
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	# push-down progress
	var pw := 300.0 * S
	var frac := clampf(push_timer / maxf(16.0, 34.0 - level * 2.5), 0.0, 1.0)
	rr(Rect2(W / 2.0 - pw / 2.0, top_y() + 66.0 * S, pw, 12.0 * S), Color(0, 0, 0, 0.35), 6.0 * S)
	rr(Rect2(W / 2.0 - pw / 2.0, top_y() + 66.0 * S, pw * frac, 12.0 * S), Color("#ff5a5a") if frac > 0.75 else col("accent2"), 6.0 * S)
