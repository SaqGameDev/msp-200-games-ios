extends "res://scripts/framework.gd"
# Neon Brick Breaker — paddle + ball, patterned brick walls, lives, levels.

var paddle_x: float = 0.0
var paddle_w: float = 150.0
var ball_pos := Vector2.ZERO
var ball_vel := Vector2.ZERO
var ball_stuck: bool = true
var lives: int = 3
var bricks: Array = [] # {rect, hp, maxhp, color}
var trail: Array = []
var dragging: bool = false

const BRICK_COLORS := [Color("#ff2e88"), Color("#ff8a00"), Color("#ffd60a"), Color("#2ee66b"), Color("#00c2ff"), Color("#8b5cff")]

func config() -> Dictionary:
	return {
		"title": "Neon Brick Breaker",
		"tagline": "Smash glowing brick walls, level after level!",
		"howto": "Drag to move the paddle.\nTap to launch the ball.\n\nBreak every brick to clear the level. Tough bricks take extra hits. Don't let the ball fall — you have 3 lives!",
		"seed": 101, "sfx_base": 520.0,
		"music_notes": [220.0, 261.6, 329.6, 392.0, 329.6, 261.6],
		"palette": {"bg_top": Color("#0b0620"), "bg_bottom": Color("#1d0b3d"), "accent": Color("#ff2e88"), "accent2": Color("#00e5ff"), "panel": Color("#1a1038")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	for row in 3:
		for i in 4:
			var bw := r * 0.42
			var rect := Rect2(c + Vector2(-r * 0.92 + i * (bw + r * 0.06), -r * 0.85 + row * r * 0.34), Vector2(bw, r * 0.26))
			rr(rect, BRICK_COLORS[(row * 4 + i) % BRICK_COLORS.size()], r * 0.07)
	draw_circle(c + Vector2(r * 0.25, r * 0.35), r * 0.17, Color.WHITE)
	rr(Rect2(c + Vector2(-r * 0.62, r * 0.68), Vector2(r * 1.24, r * 0.2)), Color("#00e5ff"), r * 0.1)

func play_rect() -> Rect2:
	return Rect2(margin() * 0.6, top_y() + 122.0 * S, W - margin() * 1.2, bottom_y() - top_y() - 142.0 * S)

func game_start() -> void:
	lives = 3
	paddle_w = 150.0 * S
	paddle_x = W / 2.0
	_build_level()
	_reset_ball()
	set_hint("Drag to move  •  Tap to launch")

func _build_level() -> void:
	bricks.clear()
	var pr := play_rect()
	var cols := 8
	var rows := mini(5 + level, 9)
	var gap := 8.0 * S
	var bw := (pr.size.x - gap * (cols + 1)) / cols
	var bh := 34.0 * S
	var pattern := (level - 1) % 4
	for row in rows:
		for i in cols:
			var skip := false
			match pattern:
				1: skip = (row + i) % 5 == 0
				2: skip = absi(i - 3) + absi(row - 2) > 5
				3: skip = (i == row or i == cols - 1 - row) and row > 0
			if skip:
				continue
			var hp := 1
			if row < level - 1 and (i + row) % 3 == 0:
				hp = 2
			if level >= 4 and row == 0 and i % 3 == 1:
				hp = 3
			var rect := Rect2(pr.position + Vector2(gap + i * (bw + gap), 18.0 * S + row * (bh + gap)), Vector2(bw, bh))
			bricks.append({"rect": rect, "hp": hp, "maxhp": hp, "color": BRICK_COLORS[row % BRICK_COLORS.size()]})

func _reset_ball() -> void:
	ball_stuck = true
	ball_pos = Vector2(paddle_x, play_rect().end.y - 64.0 * S)
	ball_vel = Vector2.ZERO
	trail.clear()

func _launch() -> void:
	if not ball_stuck:
		return
	ball_stuck = false
	var speed := (560.0 + level * 36.0) * S
	var ang := deg_to_rad(rng.randf_range(-32.0, 32.0))
	ball_vel = Vector2(sin(ang), -cos(ang)) * speed
	play_sfx("pop")

func game_press(pos: Vector2) -> void:
	dragging = true
	paddle_x = clampf(pos.x, paddle_w / 2.0, W - paddle_w / 2.0)
	_launch()

func game_drag(pos: Vector2, _rel: Vector2) -> void:
	paddle_x = clampf(pos.x, paddle_w / 2.0, W - paddle_w / 2.0)

func game_release(_pos: Vector2) -> void:
	dragging = false

func game_key(k: int, pressed: bool) -> void:
	if pressed and k in [KEY_SPACE, KEY_UP]:
		_launch()

func game_update(delta: float) -> void:
	var pr := play_rect()
	# keyboard paddle
	var dir := 0.0
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		dir -= 1.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		dir += 1.0
	paddle_x = clampf(paddle_x + dir * 720.0 * S * delta, paddle_w / 2.0, W - paddle_w / 2.0)
	var paddle_y := pr.end.y - 34.0 * S
	if ball_stuck:
		ball_pos = Vector2(paddle_x, paddle_y - 26.0 * S)
		return
	var steps := 3
	var radius := 13.0 * S
	for s in steps:
		ball_pos += ball_vel * delta / steps
		if ball_pos.x < pr.position.x + radius:
			ball_pos.x = pr.position.x + radius
			ball_vel.x = absf(ball_vel.x)
			play_sfx("bounce", 0.9)
		if ball_pos.x > pr.end.x - radius:
			ball_pos.x = pr.end.x - radius
			ball_vel.x = -absf(ball_vel.x)
			play_sfx("bounce", 0.9)
		if ball_pos.y < pr.position.y + radius:
			ball_pos.y = pr.position.y + radius
			ball_vel.y = absf(ball_vel.y)
			play_sfx("bounce", 0.9)
		# paddle bounce: angle from hit position
		if ball_vel.y > 0.0 and ball_pos.y + radius >= paddle_y and ball_pos.y < paddle_y + 26.0 * S and absf(ball_pos.x - paddle_x) <= paddle_w / 2.0 + radius:
			var off := clampf((ball_pos.x - paddle_x) / (paddle_w / 2.0), -1.0, 1.0)
			var speed := ball_vel.length() * 1.012
			var ang := off * deg_to_rad(62.0)
			ball_vel = Vector2(sin(ang), -cos(ang)) * speed
			ball_pos.y = paddle_y - radius
			play_sfx("bounce", 1.15)
			burst(ball_pos, col("accent2"), 5, 130.0)
		# bricks
		for b in bricks:
			if int(b["hp"]) <= 0:
				continue
			var rect: Rect2 = b["rect"]
			if rect.grow(radius * 0.7).has_point(ball_pos):
				var prev := ball_pos - ball_vel * delta / steps
				if prev.y + radius <= rect.position.y or prev.y - radius >= rect.end.y:
					ball_vel.y = -ball_vel.y
				else:
					ball_vel.x = -ball_vel.x
				b["hp"] = int(b["hp"]) - 1
				add_score(10)
				play_sfx("hit", rng.randf_range(0.95, 1.25))
				burst(ball_pos, Color(b["color"]), 8, 190.0)
				if int(b["hp"]) <= 0:
					add_score(15)
					floater(rect.get_center(), "+25", Color(b["color"]))
				break
	trail.push_front(ball_pos)
	if trail.size() > 14:
		trail.pop_back()
	if bricks.all(func(b): return int(b["hp"]) <= 0):
		add_score(100 + lives * 50)
		finish_game(true, "Wall smashed! Bonus for spare lives added.", "Level Clear!")
		return
	if ball_pos.y > H + 40.0 * S:
		lives -= 1
		add_shake(10.0)
		play_sfx("explode")
		if lives <= 0:
			finish_game(false, "The last ball slipped away. The neon wall stands… this time.")
		else:
			_reset_ball()
			set_hint("Ball lost! Tap to launch again")

func setup_demo() -> void:
	for i in range(0, bricks.size(), 3):
		bricks[i]["hp"] = 0
	_launch()
	ball_pos = Vector2(W * 0.62, H * 0.52)
	ball_vel = Vector2(240.0, -430.0) * S
	paddle_x = W * 0.55
	score = 340

func game_draw() -> void:
	var pr := play_rect()
	rr(pr, Color(0, 0, 0, 0.28), 22.0 * S, Color(1, 1, 1, 0.16), 2)
	for b in bricks:
		if int(b["hp"]) <= 0:
			continue
		var rect: Rect2 = b["rect"]
		var c: Color = b["color"]
		var dim := 0.55 + 0.45 * float(b["hp"]) / float(b["maxhp"])
		rr(rect.grow(3.0 * S), Color(c, 0.22), 10.0 * S)
		rr(rect, Color(c, dim), 9.0 * S, Color(1, 1, 1, 0.5), 1)
		rr(Rect2(rect.position + Vector2(5, 4) * S, Vector2(rect.size.x - 10.0 * S, rect.size.y * 0.38)), Color(1, 1, 1, 0.28), 7.0 * S)
		if int(b["maxhp"]) > 1:
			text_center(str(b["hp"]), rect.get_center(), 22.0 * S, Color(0, 0, 0, 0.65), rect.size.x)
	# trail + ball
	for i in trail.size():
		var a := 0.35 * (1.0 - float(i) / 14.0)
		draw_circle(Vector2(trail[i]), 12.0 * S * (1.0 - float(i) / 22.0), Color(col("accent2"), a))
	draw_circle(ball_pos, 20.0 * S, Color(col("accent2"), 0.25))
	draw_circle(ball_pos, 13.0 * S, Color.WHITE)
	draw_circle(ball_pos + Vector2(-4, -4) * S, 5.0 * S, Color(col("accent2"), 0.9))
	# paddle
	var paddle_y := pr.end.y - 34.0 * S
	var prect := Rect2(paddle_x - paddle_w / 2.0, paddle_y, paddle_w, 22.0 * S)
	rr(prect.grow(4.0 * S), Color(col("accent"), 0.3), 14.0 * S)
	rr(prect, col("accent"), 11.0 * S, Color(1, 1, 1, 0.6), 2)
	rr(Rect2(prect.position + Vector2(8, 3) * S, Vector2(prect.size.x - 16.0 * S, 7.0 * S)), Color(1, 1, 1, 0.55), 5.0 * S)
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	# lives as balls
	for i in lives:
		draw_circle(Vector2(margin() + 18.0 * S + i * 38.0 * S, top_y() + 88.0 * S), 12.0 * S, Color.WHITE)
		draw_circle(Vector2(margin() + 14.0 * S + i * 38.0 * S, top_y() + 84.0 * S), 4.5 * S, col("accent2"))
