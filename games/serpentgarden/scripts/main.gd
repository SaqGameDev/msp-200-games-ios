extends "res://scripts/framework.gd"
# Serpent Garden — swipe-steer snake, apples, golden apples, rising speed.

const COLS := 15
const ROWS := 21
var snake: Array = [] # Array[Vector2i], head first
var dir := Vector2i(1, 0)
var next_dir := Vector2i(1, 0)
var apple := Vector2i(10, 10)
var golden := Vector2i(-1, -1)
var golden_timer: float = 0.0
var tick: float = 0.0
var apples_eaten: int = 0
var press_pos := Vector2.ZERO
var growth: int = 0

func config() -> Dictionary:
	return {
		"title": "Serpent Garden",
		"tagline": "Munch apples, grow long, mind your tail!",
		"howto": "Swipe to steer the serpent (arrow keys work too).\n\nEat apples to grow and score. Golden apples are worth 50 but vanish fast! Walls and your own tail end the run. Every 5 apples, you slither faster.",
		"seed": 707, "sfx_base": 540.0,
		"music_notes": [293.7, 349.2, 440.0, 587.3, 440.0, 349.2],
		"palette": {"bg_top": Color("#0f3d24"), "bg_bottom": Color("#1d6b3c"), "accent": Color("#ffd60a"), "accent2": Color("#ff5a5a"), "panel": Color("#17452a")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	var pts := PackedVector2Array()
	for i in 25:
		var t := float(i) / 24.0
		pts.append(c + Vector2(lerpf(-r * 0.95, r * 0.75, t), sin(t * PI * 2.2) * r * 0.42 + r * 0.25))
	draw_polyline(pts, Color("#2ee66b"), r * 0.34)
	draw_circle(pts[pts.size() - 1], r * 0.26, Color("#2ee66b"))
	draw_circle(pts[pts.size() - 1] + Vector2(r * 0.08, -r * 0.08), r * 0.07, Color("#123"))
	_draw_apple(c + Vector2(r * 0.55, -r * 0.62), r * 0.34, Color("#ff2e4d"))

func _draw_apple(c: Vector2, r: float, color: Color) -> void:
	draw_circle(c + Vector2(-r * 0.34, r * 0.12), r * 0.72, color)
	draw_circle(c + Vector2(r * 0.34, r * 0.12), r * 0.72, color)
	draw_circle(c + Vector2(-r * 0.36, -r * 0.22), r * 0.2, Color(1, 1, 1, 0.55))
	draw_line(c + Vector2(0, -r * 0.55), c + Vector2(r * 0.16, -r * 1.0), Color("#6b4226"), r * 0.14)
	var leaf := PackedVector2Array([c + Vector2(r * 0.14, -r * 0.98), c + Vector2(r * 0.78, -r * 1.12), c + Vector2(r * 0.62, -r * 0.6)])
	draw_colored_polygon(leaf, Color("#2e9e4f"))

func board_rect() -> Rect2:
	var w := minf(W - 2.0 * margin() * 0.8, (H - top_y() - 210.0 * S) * float(COLS) / float(ROWS))
	var h := w * float(ROWS) / float(COLS)
	return Rect2(W / 2.0 - w / 2.0, top_y() + 84.0 * S, w, h)

func cell_center(cell: Vector2i) -> Vector2:
	var br := board_rect()
	var cs := br.size.x / COLS
	return br.position + Vector2((cell.x + 0.5) * cs, (cell.y + 0.5) * cs)

func game_start() -> void:
	snake = [Vector2i(7, 10), Vector2i(6, 10), Vector2i(5, 10), Vector2i(4, 10)]
	dir = Vector2i(1, 0)
	next_dir = dir
	tick = 0.0
	apples_eaten = 0
	growth = 0
	golden = Vector2i(-1, -1)
	_place_apple()
	set_hint("Swipe to steer")

func _place_apple() -> void:
	while true:
		apple = Vector2i(rng.randi_range(0, COLS - 1), rng.randi_range(0, ROWS - 1))
		if not snake.has(apple) and apple != golden:
			return

func _place_golden() -> void:
	while true:
		golden = Vector2i(rng.randi_range(0, COLS - 1), rng.randi_range(0, ROWS - 1))
		if not snake.has(golden) and golden != apple:
			golden_timer = 6.0
			return

func _set_dir(d: Vector2i) -> void:
	if d != -dir and d != dir:
		next_dir = d

func game_press(pos: Vector2) -> void:
	press_pos = pos

func game_drag(pos: Vector2, _rel: Vector2) -> void:
	var delta := pos - press_pos
	if delta.length() > 42.0 * S:
		if absf(delta.x) > absf(delta.y):
			_set_dir(Vector2i(1 if delta.x > 0 else -1, 0))
		else:
			_set_dir(Vector2i(0, 1 if delta.y > 0 else -1))
		press_pos = pos

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	match k:
		KEY_LEFT, KEY_A: _set_dir(Vector2i(-1, 0))
		KEY_RIGHT, KEY_D: _set_dir(Vector2i(1, 0))
		KEY_UP, KEY_W: _set_dir(Vector2i(0, -1))
		KEY_DOWN, KEY_S: _set_dir(Vector2i(0, 1))

func game_update(delta: float) -> void:
	if golden.x >= 0:
		golden_timer -= delta
		if golden_timer <= 0.0:
			golden = Vector2i(-1, -1)
	tick += delta
	var interval := maxf(0.085, 0.21 - apples_eaten * 0.006)
	if tick < interval:
		return
	tick = 0.0
	dir = next_dir
	var head: Vector2i = snake[0] + dir
	if head.x < 0 or head.y < 0 or head.x >= COLS or head.y >= ROWS:
		_die("You bumped the garden wall!")
		return
	var eating := head == apple or head == golden
	var body_to_check := snake if (eating or growth > 0) else snake.slice(0, snake.size() - 1)
	if body_to_check.has(head):
		_die("You tied yourself in a knot!")
		return
	snake.push_front(head)
	if head == apple:
		apples_eaten += 1
		growth += 2
		add_score(10)
		play_sfx("pop", 1.1)
		burst(cell_center(head), Color("#ff5a5a"), 10, 170.0)
		floater(cell_center(head), "+10", Color("#ffb3b3"))
		_place_apple()
		if apples_eaten % 5 == 0:
			_place_golden()
			floater(Vector2(W / 2.0, H * 0.3), "GOLDEN APPLE!", col("accent"))
			play_sfx("coin")
	elif head == golden:
		golden = Vector2i(-1, -1)
		growth += 3
		add_score(50)
		play_sfx("coin", 1.3)
		burst(cell_center(head), col("accent"), 18, 240.0)
		floater(cell_center(head), "+50", col("accent"))
	if growth > 0:
		growth -= 1
	else:
		snake.pop_back()

func _die(msg: String) -> void:
	add_shake(12.0)
	play_sfx("explode", 0.9)
	burst(cell_center(snake[0]), Color("#2ee66b"), 24, 300.0)
	finish_game(false, msg + " Length " + str(snake.size()) + ", apples " + str(apples_eaten) + ".")

func setup_demo() -> void:
	score = 180
	apples_eaten = 12
	snake.clear()
	var pts := [Vector2i(11, 6), Vector2i(10, 6), Vector2i(9, 6), Vector2i(8, 6), Vector2i(8, 7), Vector2i(8, 8), Vector2i(7, 8), Vector2i(6, 8), Vector2i(5, 8), Vector2i(5, 9), Vector2i(5, 10), Vector2i(6, 10), Vector2i(7, 10), Vector2i(7, 11), Vector2i(7, 12), Vector2i(6, 12), Vector2i(5, 12), Vector2i(4, 12)]
	for p in pts:
		snake.append(p)
	dir = Vector2i(1, 0)
	apple = Vector2i(12, 4)
	golden = Vector2i(3, 15)
	golden_timer = 5.0

func game_draw() -> void:
	var br := board_rect()
	var cs := br.size.x / COLS
	rr(br.grow(12.0 * S), Color("#5d4037"), 20.0 * S, Color(0, 0, 0, 0.35), 2)
	for x in COLS:
		for y in ROWS:
			var c := cell_center(Vector2i(x, y))
			draw_rect(Rect2(c - Vector2(cs, cs) / 2.0, Vector2(cs, cs)), Color("#57a773") if (x + y) % 2 == 0 else Color("#4f9d68"))
	# flowers decor
	var r := RandomNumberGenerator.new()
	r.seed = 99
	for i in 26:
		var p := br.position + Vector2(r.randf() * br.size.x, r.randf() * br.size.y)
		draw_circle(p, 4.5 * S, [Color("#ffd6e8"), Color("#fff3b0"), Color.WHITE][i % 3])
	_draw_apple(cell_center(apple), cs * 0.40, Color("#ff2e4d"))
	if golden.x >= 0:
		var pulse := 1.0 + 0.12 * sin(time * 8.0)
		draw_circle(cell_center(golden), cs * 0.62 * pulse, Color(1, 0.84, 0.1, 0.3))
		_draw_apple(cell_center(golden), cs * 0.42 * pulse, Color("#ffd60a"))
	# snake body tail-to-head
	for i in range(snake.size() - 1, -1, -1):
		var c := cell_center(snake[i])
		var t := float(i) / maxf(1.0, float(snake.size() - 1))
		var radius := cs * lerpf(0.46, 0.30, t)
		var color := Color("#2ee66b").lerp(Color("#159947"), t)
		if i > 0:
			draw_line(cell_center(snake[i - 1]), c, color, radius * 1.7)
		draw_circle(c, radius, color)
		if i % 3 == 2:
			draw_circle(c, radius * 0.45, Color(1, 1, 1, 0.22))
	# head face
	var head_c := cell_center(snake[0])
	var fwd := Vector2(dir)
	var side := Vector2(-fwd.y, fwd.x)
	for sgn in [-1.0, 1.0]:
		var eye: Vector2 = head_c + fwd * cs * 0.14 + side * sgn * cs * 0.2
		draw_circle(eye, cs * 0.13, Color.WHITE)
		draw_circle(eye + fwd * cs * 0.05, cs * 0.065, Color("#123"))
	if fmod(time, 1.6) < 0.35:
		var tongue_base := head_c + fwd * cs * 0.46
		draw_line(tongue_base, tongue_base + fwd * cs * 0.3, Color("#ff2e63"), 4.0 * S)
		draw_line(tongue_base + fwd * cs * 0.3, tongue_base + fwd * cs * 0.42 + side * cs * 0.1, Color("#ff2e63"), 3.5 * S)
		draw_line(tongue_base + fwd * cs * 0.3, tongue_base + fwd * cs * 0.42 - side * cs * 0.1, Color("#ff2e63"), 3.5 * S)
	hud("SCORE  " + str(score), "LENGTH  " + str(snake.size()))
	_draw_apple(Vector2(W - margin() - 150.0 * S, top_y() + 27.0 * S), 17.0 * S, Color("#ff2e4d"))
	chip(Rect2(W - margin() - 126.0 * S, top_y(), 48.0 * S, 54.0 * S), str(apples_eaten), 26.0)
