extends "res://scripts/framework.gd"
# Marble Maze Tilt — drag to tilt the board and roll the marble to the cup.

const MAPS := [
	[
		"###########",
		"#S....#...#",
		"#.##..#.#.#",
		"#..#..o.#.#",
		"##.#.####.#",
		"#..#....#.#",
		"#.####.#..#",
		"#....#.#.##",
		"#.##o..#..#",
		"#..#.*...G#",
		"###########",
	],
	[
		"###########",
		"#S#...#..*#",
		"#.#.#.#.###",
		"#.#...#...#",
		"#.#####.#.#",
		"#.....#.#.#",
		"#.###.#...#",
		"#...#o###.#",
		"###.#.....#",
		"#*....###G#",
		"###########",
	],
	[
		"###########",
		"#....#...S#",
		"#.##.#.##.#",
		"#..#...#..#",
		"##.#####.##",
		"#..o...#.*#",
		"#.####.#.##",
		"#.#....#..#",
		"#.#.#######",
		"#...*....G#",
		"###########",
	],
	[
		"###########",
		"#S..#.*.#.#",
		"###.#.#.#.#",
		"#...#.#...#",
		"#.###.###.#",
		"#.#.....#.#",
		"#.#.#####.#",
		"#...#o....#",
		"#.#####.#.#",
		"#*......#G#",
		"###########",
	],
	[
		"###########",
		"#*..#....S#",
		"#.##.#.##.#",
		"#..#.#..#.#",
		"##.#.##.#.#",
		"#....o....#",
		"#.######.##",
		"#.#....#..#",
		"#.#.##.##.#",
		"#...#*...G#",
		"###########",
	],
]

var walls: Array = [] # Vector2i cells
var wall_set: Dictionary = {}
var holes: Array = [] # Vector2 cell-space centres
var stars: Array = [] # {p:Vector2, taken:bool}
var start_cell: Vector2 = Vector2(1.5, 1.5)
var goal_cell: Vector2 = Vector2(9.5, 9.5)
var marble: Vector2 = Vector2(1.5, 1.5) # cell-space position
var marble_vel: Vector2 = Vector2.ZERO # cells per second
var tilt: Vector2 = Vector2.ZERO
var tilt_target: Vector2 = Vector2.ZERO
var press_anchor: Vector2 = Vector2.ZERO
var dragging: bool = false
var keys_held: Dictionary = {}
var lives: int = 3
var stars_got: int = 0
var timer: float = 75.0
var timer_total: float = 75.0
var falling_t: float = 0.0
var fall_pos: Vector2 = Vector2.ZERO
var trail: Array = []
var roll_angle: float = 0.0

func config() -> Dictionary:
	return {
		"title": "Marble Maze Tilt",
		"tagline": "Tilt the board, dodge the holes, reach the cup!",
		"howto": "Drag anywhere to tilt the maze board — the marble rolls downhill in the direction you drag. Drag further for a steeper tilt, and let go to level the board. Arrow keys tilt too.\n\nRoll the marble to the golden cup before the timer runs out. Collect stars for bonus points, but watch out for the black holes: falling in costs a life and sends the marble back to the start.\n\nYou have three lives per maze. Later mazes are trickier and the timer gets tighter!",
		"seed": 10333, "sfx_base": 587.3,
		"music_notes": [587.3, 659.3, 783.99, 880.0, 783.99, 659.3],
		"palette": {"bg_top": Color("#0f2f4a"), "bg_bottom": Color("#14666b"), "accent": Color("#ffb703"), "accent2": Color("#2ee66b"), "panel": Color("#123c52")},
		"over_demo": "The marble vanished down a hole.",
	}

func board_rect() -> Rect2:
	var size := minf(W - 2.0 * margin(), H * 0.58)
	return Rect2(W * 0.5 - size * 0.5, top_y() + 186.0 * S, size, size)

func cell_size() -> float:
	return board_rect().size.x / 11.0

func to_screen(p: Vector2) -> Vector2:
	return board_rect().position + p * cell_size()

func game_start() -> void:
	var map: Array = MAPS[(level - 1) % MAPS.size()]
	walls.clear()
	wall_set.clear()
	holes.clear()
	stars.clear()
	for y in 11:
		var row: String = str(map[y])
		for x in 11:
			var ch := row[x]
			match ch:
				"#":
					walls.append(Vector2i(x, y))
					wall_set[Vector2i(x, y)] = true
				"S":
					start_cell = Vector2(x + 0.5, y + 0.5)
				"G":
					goal_cell = Vector2(x + 0.5, y + 0.5)
				"*":
					stars.append({"p": Vector2(x + 0.5, y + 0.5), "taken": false})
				"o":
					holes.append(Vector2(x + 0.5, y + 0.5))
	lives = 3
	stars_got = 0
	timer_total = maxf(45.0, 82.0 - level * 4.0)
	timer = timer_total
	_reset_marble()
	tilt = Vector2.ZERO
	tilt_target = Vector2.ZERO
	dragging = false
	keys_held.clear()
	falling_t = 0.0
	set_hint("Drag to tilt — roll to the golden cup!")

func _reset_marble() -> void:
	marble = start_cell
	marble_vel = Vector2.ZERO
	trail.clear()

func game_press(pos: Vector2) -> void:
	press_anchor = pos
	dragging = true
	tilt_target = Vector2.ZERO

func game_drag(pos: Vector2, _relative: Vector2) -> void:
	if not dragging:
		press_anchor = pos
		dragging = true
	var offset := (pos - press_anchor) / (175.0 * S)
	if offset.length() > 1.0:
		offset = offset.normalized()
	tilt_target = offset

func game_release(_pos: Vector2) -> void:
	dragging = false
	tilt_target = Vector2.ZERO

func game_key(k: int, pressed: bool) -> void:
	if k in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_A, KEY_D, KEY_W, KEY_S]:
		keys_held[k] = pressed

func _key_tilt() -> Vector2:
	var v := Vector2.ZERO
	if bool(keys_held.get(KEY_LEFT, false)) or bool(keys_held.get(KEY_A, false)):
		v.x -= 1.0
	if bool(keys_held.get(KEY_RIGHT, false)) or bool(keys_held.get(KEY_D, false)):
		v.x += 1.0
	if bool(keys_held.get(KEY_UP, false)) or bool(keys_held.get(KEY_W, false)):
		v.y -= 1.0
	if bool(keys_held.get(KEY_DOWN, false)) or bool(keys_held.get(KEY_S, false)):
		v.y += 1.0
	return v.normalized() if v.length() > 1.0 else v

func game_update(delta: float) -> void:
	var d := minf(delta, 0.04)
	var kt := _key_tilt()
	var want := kt if kt != Vector2.ZERO else tilt_target
	tilt = tilt.lerp(want, clampf(d * 7.0, 0.0, 1.0))
	if falling_t > 0.0:
		falling_t -= d
		marble = marble.lerp(fall_pos, clampf(d * 10.0, 0.0, 1.0))
		if falling_t <= 0.0:
			if lives <= 0:
				finish_game(false, "The marble fell in three times with " + str(stars_got) + " stars collected. Gentler tilts near holes!")
			else:
				_reset_marble()
				set_hint("Back to the start — " + str(lives) + " lives left.")
		return
	timer -= d
	if timer <= 0.0:
		finish_game(false, "Time ran out in the maze with " + str(stars_got) + " of " + str(stars.size()) + " stars. Tilt boldly on the straights!")
		return
	# physics in substeps so the marble never tunnels through a wall
	var steps := 3
	var sd := d / float(steps)
	for s in steps:
		marble_vel += tilt * 10.5 * sd
		marble_vel *= exp(-1.15 * sd)
		if marble_vel.length() > 7.5:
			marble_vel = marble_vel.normalized() * 7.5
		marble += marble_vel * sd
		_collide_walls()
	roll_angle += marble_vel.length() * d * 2.4
	trail.append(marble)
	if trail.size() > 16:
		trail.remove_at(0)
	# holes
	for h in holes:
		if marble.distance_to(Vector2(h)) < 0.23:
			lives -= 1
			falling_t = 0.65
			fall_pos = Vector2(h)
			play_sfx("splash", 0.7)
			add_shake(7.0)
			floater(to_screen(marble) + Vector2(0, -50.0 * S), "Down the hole! -1 life", Color("#ff8a8a"))
			return
	# stars
	for st in stars:
		if not bool(st["taken"]) and marble.distance_to(Vector2(st["p"])) < 0.48:
			st["taken"] = true
			stars_got += 1
			add_score(150)
			play_sfx("coin", 1.0 + stars_got * 0.1)
			burst(to_screen(Vector2(st["p"])), Color("#ffd60a"), 16, 260.0)
			floater(to_screen(Vector2(st["p"])) + Vector2(0, -44.0 * S), "+150", Color("#ffd60a"))
	# goal
	if marble.distance_to(goal_cell) < 0.46:
		var bonus := 500 + int(timer) * 10 + lives * 100 + stars_got * 50
		add_score(bonus)
		burst(to_screen(goal_cell), col("accent"), 38, 400.0)
		finish_game(true, "Marble in the cup with " + str(int(timer)) + "s to spare, " + str(stars_got) + "/" + str(stars.size()) + " stars and " + str(lives) + " lives left! Bonus +" + str(bonus) + ".")

func _collide_walls() -> void:
	var radius := 0.27
	marble.x = clampf(marble.x, 1.0 + radius, 10.0 - radius)
	marble.y = clampf(marble.y, 1.0 + radius, 10.0 - radius)
	var cx := int(floor(marble.x))
	var cy := int(floor(marble.y))
	for gy in range(cy - 1, cy + 2):
		for gx in range(cx - 1, cx + 2):
			if not wall_set.has(Vector2i(gx, gy)):
				continue
			var closest := Vector2(clampf(marble.x, float(gx), float(gx + 1)), clampf(marble.y, float(gy), float(gy + 1)))
			var diff := marble - closest
			var dist := diff.length()
			if dist < radius and dist > 0.0001:
				var normal := diff / dist
				marble = closest + normal * radius
				var vn := marble_vel.dot(normal)
				if vn < 0.0:
					marble_vel -= normal * vn * 1.45
					if vn < -1.6:
						play_sfx("bounce", 0.85)
			elif dist <= 0.0001:
				# centre inside a wall cell: push out along smallest penetration
				var pens := [marble.x - gx, gx + 1.0 - marble.x, marble.y - gy, gy + 1.0 - marble.y]
				var mi := 0
				for i in 4:
					if pens[i] < pens[mi]:
						mi = i
				match mi:
					0:
						marble.x = gx - radius
					1:
						marble.x = gx + 1.0 + radius
					2:
						marble.y = gy - radius
					3:
						marble.y = gy + 1.0 + radius

func setup_demo() -> void:
	score = 450
	lives = 3
	stars_got = 1
	timer = 52.0
	timer_total = 78.0
	marble = Vector2(5.5, 3.5)
	marble_vel = Vector2(1.6, 0.7)
	tilt = Vector2(0.45, 0.25)
	tilt_target = tilt
	trail = [Vector2(4.6, 3.4), Vector2(5.0, 3.45), Vector2(5.3, 3.48)]

func _draw_star(c: Vector2, r: float, filled: bool) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + i * PI / 5.0
		var rad := r if i % 2 == 0 else r * 0.46
		pts.append(c + Vector2(cos(a), sin(a)) * rad)
	draw_colored_polygon(pts, Color("#ffd60a") if filled else Color(1, 1, 1, 0.22))
	if filled:
		draw_polyline(pts + PackedVector2Array([pts[0]]), Color("#e6a817"), 2.5 * S)

func _draw_cup(c: Vector2, s: float) -> void:
	# golden goal cup
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-s * 0.85, -s * 0.75), c + Vector2(s * 0.85, -s * 0.75),
		c + Vector2(s * 0.45, s * 0.25), c + Vector2(-s * 0.45, s * 0.25)]), Color("#ffd60a"))
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-s * 0.85, -s * 0.75), c + Vector2(-s * 0.25, -s * 0.75),
		c + Vector2(-s * 0.18, s * 0.25), c + Vector2(-s * 0.45, s * 0.25)]), Color("#ffe27a"))
	rr(Rect2(c + Vector2(-s * 0.95, -s * 0.92), Vector2(s * 1.9, s * 0.24)), Color("#e6a817"), s * 0.11)
	draw_arc(c + Vector2(-s * 0.95, -s * 0.42), s * 0.34, PI * 0.5, PI * 1.55, 14, Color("#e6a817"), s * 0.13)
	draw_arc(c + Vector2(s * 0.95, -s * 0.42), s * 0.34, -PI * 0.55, PI * 0.5, 14, Color("#e6a817"), s * 0.13)
	rr(Rect2(c + Vector2(-s * 0.16, s * 0.25), Vector2(s * 0.32, s * 0.42)), Color("#e6a817"), s * 0.08)
	rr(Rect2(c + Vector2(-s * 0.55, s * 0.62), Vector2(s * 1.1, s * 0.22)), Color("#b97a1e"), s * 0.09)
	_draw_star(c + Vector2(0, -s * 0.28), s * 0.30, true)

func game_draw() -> void:
	hud("SCORE  " + str(score), "LEVEL " + str(level))
	# status row: lives, stars, timer
	var row_y := top_y() + 72.0 * S
	for i in 3:
		var lc := Vector2(margin() + 26.0 * S + i * 52.0 * S, row_y + 26.0 * S)
		draw_circle(lc, 19.0 * S, Color("#38b6ff") if i < lives else Color(1, 1, 1, 0.20))
		draw_circle(lc + Vector2(-6, -7) * S, 6.0 * S, Color(1, 1, 1, 0.85 if i < lives else 0.3))
	chip(Rect2(margin() + 168.0 * S, row_y, 168.0 * S, 52.0 * S), "★ " + str(stars_got) + "/" + str(stars.size()), 26.0)
	var tb := Rect2(margin() + 352.0 * S, row_y + 6.0 * S, W - 2.0 * margin() - 352.0 * S, 40.0 * S)
	rr(tb, Color(0, 0, 0, 0.42), 20.0 * S)
	var frac := clampf(timer / maxf(timer_total, 1.0), 0.0, 1.0)
	rr(Rect2(tb.position + Vector2(3, 3) * S, Vector2((tb.size.x - 6.0 * S) * frac, tb.size.y - 6.0 * S)),
		Color("#2ee66b") if frac > 0.3 else Color("#ff4757"), 17.0 * S)
	text_center(str(int(ceil(timer))) + "s", tb.get_center(), 24.0 * S, Color.WHITE, tb.size.x)
	# board frame (tilts visually a touch with the tilt vector)
	var b := board_rect()
	var lean := tilt * 7.0 * S
	rr(Rect2(b.position + lean + Vector2(0, 10.0 * S), b.size).grow(14.0 * S), Color(0, 0, 0, 0.35), 30.0 * S)
	rr(Rect2(b.position + lean, b.size).grow(14.0 * S), Color("#6e4520"), 30.0 * S, Color("#a9743f"), 3)
	rr(Rect2(b.position + lean, b.size).grow(4.0 * S), Color("#8a5a2b"), 24.0 * S)
	var cs := cell_size()
	var origin := b.position + lean
	# floor checker
	for y in 11:
		for x in 11:
			var cell_rect := Rect2(origin + Vector2(x, y) * cs, Vector2(cs, cs))
			draw_rect(cell_rect, Color("#f2e3c6") if (x + y) % 2 == 0 else Color("#e8d5ae"))
	# start pad
	draw_circle(origin + start_cell * cs, cs * 0.40, Color("#2ee66b", 0.45))
	draw_arc(origin + start_cell * cs, cs * 0.40, 0, TAU, 24, Color("#157347"), 3.0 * S)
	text_center("S", origin + start_cell * cs, 26.0 * S, Color("#157347"), cs)
	# holes
	for h in holes:
		var hc := origin + Vector2(h) * cs
		draw_circle(hc, cs * 0.34, Color("#3a2a1a"))
		draw_circle(hc, cs * 0.29, Color("#0a0a12"))
		draw_arc(hc, cs * 0.34, PI * 0.9, PI * 1.9, 16, Color(1, 1, 1, 0.55), 3.0 * S)
	# stars + goal
	for st in stars:
		if not bool(st["taken"]):
			var sc := origin + Vector2(st["p"]) * cs
			var bob := sin(time * 3.4 + sc.x * 0.02) * 3.0 * S
			draw_circle(sc + Vector2(0, bob), cs * 0.40, Color(1, 0.84, 0.1, 0.25))
			_draw_star(sc + Vector2(0, bob), cs * 0.34, true)
	_draw_cup(origin + goal_cell * cs + Vector2(0, -2.0 * S), cs * 0.42)
	# walls (raised blocks)
	for wcell in walls:
		var wr := Rect2(origin + Vector2(wcell) * cs, Vector2(cs, cs))
		draw_rect(Rect2(wr.position + Vector2(0, 4.0 * S), wr.size), Color("#0d4a5c"))
		rr(wr.grow(-1.5 * S), Color("#17708c"), 7.0 * S, Color("#0d4a5c"), 1)
		rr(Rect2(wr.position + Vector2(4, 4) * S, Vector2(cs - 8.0 * S, cs * 0.34)), Color(1, 1, 1, 0.20), 6.0 * S)
	# marble trail + marble
	for i in trail.size():
		var tp := origin + Vector2(trail[i]) * cs
		draw_circle(tp, cs * 0.27 * float(i + 1) / float(trail.size()) * 0.8, Color(0.22, 0.71, 1.0, 0.10 + 0.14 * float(i) / float(maxi(trail.size(), 1))))
	var mp := origin + marble * cs
	var mr := cs * 0.27
	if falling_t > 0.0:
		mr *= clampf(falling_t / 0.65, 0.05, 1.0)
	draw_circle(mp + Vector2(3, 5) * S, mr, Color(0, 0, 0, 0.28))
	draw_circle(mp, mr, Color("#38b6ff"))
	draw_arc(mp, mr * 0.72, roll_angle, roll_angle + PI * 1.2, 18, Color("#1a6fd4"), 4.0 * S)
	draw_arc(mp, mr * 0.45, roll_angle + 2.2, roll_angle + 2.2 + PI, 14, Color.WHITE, 3.5 * S)
	draw_circle(mp + Vector2(-mr * 0.36, -mr * 0.40), mr * 0.30, Color(1, 1, 1, 0.9))
	# tilt bubble indicator + instructions
	var iy := b.position.y + b.size.y + 52.0 * S
	var bubble_c := Vector2(W * 0.5, iy + 34.0 * S)
	draw_circle(bubble_c, 40.0 * S, Color(0, 0, 0, 0.35))
	draw_arc(bubble_c, 40.0 * S, 0, TAU, 32, Color(1, 1, 1, 0.4), 2.0 * S)
	draw_line(bubble_c + Vector2(-40, 0) * S, bubble_c + Vector2(40, 0) * S, Color(1, 1, 1, 0.25), 1.5 * S)
	draw_line(bubble_c + Vector2(0, -40) * S, bubble_c + Vector2(0, 40) * S, Color(1, 1, 1, 0.25), 1.5 * S)
	draw_circle(bubble_c + tilt * 30.0 * S, 13.0 * S, col("accent"))
	draw_circle(bubble_c + tilt * 30.0 * S + Vector2(-4, -5) * S, 4.5 * S, Color.WHITE)
	text_center("◀ drag to tilt ▶", Vector2(W * 0.5, iy + 112.0 * S), 26.0 * S, Color(1, 1, 1, 0.80), W - 80.0 * S)
	text_left("Avoid the holes!", Vector2(margin(), iy + 34.0 * S), 25.0 * S, Color(1, 1, 1, 0.75))
	text_right("Stars = +150", Vector2(W - margin(), iy + 34.0 * S), 25.0 * S, Color("#ffd60a"))

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#123c52"))
	# mini maze
	var cell := r * 0.34
	var origin := c - Vector2(cell * 2.5, cell * 2.5)
	var mini := ["#####", "#S..#", "#.#.#", "#..G#", "#####"]
	for y in 5:
		for x in 5:
			var rect := Rect2(origin + Vector2(x, y) * cell, Vector2(cell, cell))
			if mini[y][x] == "#":
				rr(rect.grow(-r * 0.015), Color("#17708c"), r * 0.05)
			else:
				draw_rect(rect, Color("#f2e3c6") if (x + y) % 2 == 0 else Color("#e8d5ae"))
	draw_circle(origin + Vector2(2.5, 2.5) * cell, cell * 0.30, Color("#0a0a12"))
	_draw_star(origin + Vector2(3.5, 1.5) * cell, cell * 0.34, true)
	_draw_cup(origin + Vector2(3.5, 3.5) * cell, cell * 0.40)
	var mp := origin + Vector2(1.5, 1.5) * cell
	draw_circle(mp, cell * 0.32, Color("#38b6ff"))
	draw_circle(mp + Vector2(-cell * 0.11, -cell * 0.13), cell * 0.10, Color.WHITE)
	# tilt arrows
	for dir_sign in [-1.0, 1.0]:
		var ap := c + Vector2(dir_sign * r * 1.0, r * 0.55)
		draw_colored_polygon(PackedVector2Array([
			ap + Vector2(dir_sign * r * 0.16, 0), ap + Vector2(-dir_sign * r * 0.05, -r * 0.13),
			ap + Vector2(-dir_sign * r * 0.05, r * 0.13)]), col("accent"))
