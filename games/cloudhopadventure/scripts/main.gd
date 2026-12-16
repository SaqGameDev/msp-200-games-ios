extends "res://scripts/framework.gd"
# Cloud Hop Adventure — bounce ever higher on clouds, springs and stars.

var player := Vector2.ZERO
var vel := Vector2.ZERO
var clouds: Array = [] # {p:Vector2 (world), w, kind, phase}
var stars: Array = []
var camera_y: float = 0.0 # world y at screen bottom area
var max_height: float = 0.0
var drag_x: float = -1.0
var squash: float = 0.0

func config() -> Dictionary:
	return {
		"title": "Cloud Hop Adventure",
		"tagline": "Bounce into the sky — how high can you hop?",
		"howto": "Drag left and right (or tap a side) to steer.\n\nYou bounce automatically. Land on clouds, grab stars, use springs for a mega-boost — and avoid grey storm clouds, they crumble!",
		"seed": 202, "sfx_base": 600.0,
		"music_notes": [392.0, 493.9, 587.3, 783.99, 587.3, 493.9],
		"palette": {"bg_top": Color("#3aa7e8"), "bg_bottom": Color("#bfeaff"), "accent": Color("#ff8a3d"), "accent2": Color("#ffd60a"), "panel": Color("#1d5f8a")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	_draw_cloud(c + Vector2(0, r * 0.42), r * 1.15, Color.WHITE)
	_draw_cloud(c + Vector2(-r * 0.55, r * 0.72), r * 0.7, Color(1, 1, 1, 0.85))
	_draw_bunny(c + Vector2(0, -r * 0.28), r * 0.52)

func _draw_cloud(c: Vector2, w: float, color: Color) -> void:
	draw_circle(c + Vector2(-w * 0.32, w * 0.06), w * 0.30, color)
	draw_circle(c + Vector2(0, -w * 0.10), w * 0.40, color)
	draw_circle(c + Vector2(w * 0.34, w * 0.05), w * 0.28, color)
	rr(Rect2(c + Vector2(-w * 0.58, -w * 0.05), Vector2(w * 1.16, w * 0.34)), color, w * 0.16)

func _draw_bunny(c: Vector2, r: float) -> void:
	# ears
	for side in [-1.0, 1.0]:
		var ear := PackedVector2Array([c + Vector2(side * r * 0.42, -r * 0.55), c + Vector2(side * r * 0.72, -r * 1.55), c + Vector2(side * r * 0.10, -r * 0.95)])
		draw_colored_polygon(ear, Color.WHITE)
		var inner := PackedVector2Array([c + Vector2(side * r * 0.40, -r * 0.70), c + Vector2(side * r * 0.60, -r * 1.32), c + Vector2(side * r * 0.22, -r * 0.90)])
		draw_colored_polygon(inner, Color("#ffb3c8"))
	draw_circle(c, r, Color.WHITE)
	draw_circle(c + Vector2(-r * 0.34, -r * 0.08), r * 0.11, Color("#223"))
	draw_circle(c + Vector2(r * 0.34, -r * 0.08), r * 0.11, Color("#223"))
	draw_circle(c + Vector2(-r * 0.58, r * 0.28), r * 0.17, Color(1, 0.65, 0.75, 0.8))
	draw_circle(c + Vector2(r * 0.58, r * 0.28), r * 0.17, Color(1, 0.65, 0.75, 0.8))
	draw_arc(c + Vector2(0, r * 0.22), r * 0.3, 0.15 * PI, 0.85 * PI, 16, Color("#223"), 3.0 * S)
	# scarf
	rr(Rect2(c + Vector2(-r * 0.72, r * 0.62), Vector2(r * 1.44, r * 0.34)), col("accent"), r * 0.16)

func game_start() -> void:
	camera_y = 0.0
	max_height = 0.0
	_stars_collected = 0
	player = Vector2(W / 2.0, 160.0 * S)
	vel = Vector2(0, 980.0 * S)
	clouds.clear()
	stars.clear()
	clouds.append({"p": Vector2(W / 2.0, 90.0 * S), "w": 190.0 * S, "kind": "normal", "phase": 0.0})
	var y := 90.0 * S
	for i in 26:
		y += rng.randf_range(105.0, 150.0) * S
		_spawn_cloud(y)
	set_hint("Drag to steer  •  Bounce on clouds!")

func _spawn_cloud(y: float) -> void:
	var diff := clampf(y / (9000.0 * S), 0.0, 1.0)
	var kind := "normal"
	var roll := rng.randf()
	if roll < 0.10:
		kind = "spring"
	elif roll < 0.10 + diff * 0.22:
		kind = "storm"
	elif roll < 0.32 + diff * 0.2:
		kind = "moving"
	var w := lerpf(175.0, 118.0, diff) * S
	clouds.append({"p": Vector2(rng.randf_range(w * 0.6, W - w * 0.6), y), "w": w, "kind": kind, "phase": rng.randf_range(0.0, TAU)})
	if rng.randf() < 0.4:
		stars.append({"p": Vector2(rng.randf_range(60.0 * S, W - 60.0 * S), y + 70.0 * S), "taken": false})

func _screen(p: Vector2) -> Vector2:
	return Vector2(p.x, H - (p.y - camera_y))

func game_press(pos: Vector2) -> void:
	drag_x = pos.x

func game_drag(pos: Vector2, _rel: Vector2) -> void:
	drag_x = pos.x

func game_release(_pos: Vector2) -> void:
	drag_x = -1.0

func game_update(delta: float) -> void:
	# steering
	var target_vx := 0.0
	if drag_x >= 0.0:
		target_vx = clampf((drag_x - player.x) * 9.0, -620.0 * S, 620.0 * S)
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		target_vx = -560.0 * S
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		target_vx = 560.0 * S
	vel.x = lerpf(vel.x, target_vx, 1.0 - exp(-10.0 * delta))
	vel.y -= 1750.0 * S * delta
	player += vel * delta
	# wrap horizontally
	if player.x < -30.0 * S:
		player.x = W + 30.0 * S
	if player.x > W + 30.0 * S:
		player.x = -30.0 * S
	squash = maxf(0.0, squash - delta * 5.0)
	# bounce on clouds while falling
	if vel.y < 0.0:
		for c in clouds:
			var p: Vector2 = c["p"]
			var w: float = c["w"]
			var cx := p.x + (sin(time * 1.4 + float(c["phase"])) * 70.0 * S if c["kind"] == "moving" else 0.0)
			if absf(player.x - cx) < w * 0.58 and player.y - 34.0 * S <= p.y + 16.0 * S and player.y - 34.0 * S >= p.y - 46.0 * S:
				if c["kind"] == "storm":
					c["kind"] = "gone"
					burst(_screen(p), Color(0.75, 0.78, 0.85), 12, 180.0)
					play_sfx("splash", 0.8)
					continue
				var power := 1560.0 * S if c["kind"] == "spring" else 1010.0 * S
				vel.y = power
				squash = 1.0
				play_sfx("bounce", 1.35 if c["kind"] == "spring" else rng.randf_range(0.95, 1.15))
				burst(_screen(Vector2(player.x, p.y)), Color.WHITE, 7, 130.0)
				break
	for st in stars:
		if not st["taken"] and Vector2(st["p"]).distance_to(player) < 58.0 * S:
			st["taken"] = true
			_stars_collected += 1
			play_sfx("coin")
			floater(_screen(Vector2(st["p"])), "+25", col("accent2"))
			burst(_screen(Vector2(st["p"])), col("accent2"), 10, 170.0)
	max_height = maxf(max_height, player.y)
	score = int(max_height / (28.0 * S)) + _star_bonus()
	camera_y = maxf(camera_y, player.y - H * 0.42)
	# recycle clouds above
	var top_needed := camera_y + H + 240.0 * S
	var highest := 0.0
	for c in clouds:
		highest = maxf(highest, Vector2(c["p"]).y)
	while highest < top_needed:
		highest += rng.randf_range(105.0, 150.0) * S
		_spawn_cloud(highest)
	clouds = clouds.filter(func(c): return Vector2(c["p"]).y > camera_y - 220.0 * S and c["kind"] != "gone")
	stars = stars.filter(func(st): return Vector2(st["p"]).y > camera_y - 220.0 * S)
	if player.y < camera_y - 90.0 * S:
		finish_game(false, "You hopped " + str(int(max_height / (28.0 * S))) + " metres into the sky!")

var _stars_collected: int = 0
func _star_bonus() -> int:
	return _stars_collected * 25

func setup_demo() -> void:
	camera_y = 2600.0 * S
	max_height = 3300.0 * S
	_stars_collected = 4
	player = Vector2(W * 0.46, camera_y + H * 0.55)
	vel = Vector2(120.0 * S, 620.0 * S)
	clouds.clear()
	stars.clear()
	var ys := [0.08, 0.24, 0.4, 0.56, 0.72, 0.88, 1.04]
	for i in ys.size():
		var kind := "normal"
		if i == 2:
			kind = "spring"
		elif i == 5:
			kind = "storm"
		elif i == 3:
			kind = "moving"
		clouds.append({"p": Vector2(W * (0.28 + 0.13 * float((i * 37) % 5)), camera_y + H * ys[i]), "w": 160.0 * S, "kind": kind, "phase": float(i)})
		stars.append({"p": Vector2(W * (0.2 + 0.15 * i), camera_y + H * (ys[i] + 0.09)), "taken": false})

func game_draw() -> void:
	# sun + distant hills of cloud
	draw_circle(Vector2(W * 0.84, top_y() + 120.0 * S), 52.0 * S, Color(1, 0.9, 0.45, 0.95))
	draw_circle(Vector2(W * 0.84, top_y() + 120.0 * S), 72.0 * S, Color(1, 0.9, 0.45, 0.25))
	for c in clouds:
		var p: Vector2 = c["p"]
		var cx := p.x + (sin(time * 1.4 + float(c["phase"])) * 70.0 * S if c["kind"] == "moving" else 0.0)
		var sp := _screen(Vector2(cx, p.y))
		if sp.y < -120.0 * S or sp.y > H + 120.0 * S:
			continue
		var color := Color.WHITE
		if c["kind"] == "storm":
			color = Color("#8d99ae")
		_draw_cloud(sp + Vector2(0, 10.0 * S), float(c["w"]) * 0.62, Color(0.35, 0.6, 0.85, 0.35))
		_draw_cloud(sp, float(c["w"]) * 0.62, color)
		if c["kind"] == "spring":
			rr(Rect2(sp + Vector2(-26, -34) * S, Vector2(52, 16) * S), Color("#ff2e63"), 8.0 * S)
			draw_line(sp + Vector2(-16, -18) * S, sp + Vector2(16, -6) * S, Color("#39424e"), 5.0 * S)
			draw_line(sp + Vector2(16, -18) * S, sp + Vector2(-16, -6) * S, Color("#39424e"), 5.0 * S)
		if c["kind"] == "storm":
			var bolt := PackedVector2Array([sp + Vector2(2, 6) * S, sp + Vector2(-12, 34) * S, sp + Vector2(0, 34) * S, sp + Vector2(-6, 58) * S, sp + Vector2(16, 26) * S, sp + Vector2(3, 26) * S])
			draw_colored_polygon(bolt, Color("#ffd60a"))
	for st in stars:
		if st["taken"]:
			continue
		var sp := _screen(Vector2(st["p"]))
		_draw_star(sp, 24.0 * S, col("accent2"))
	# player with squash & tilt
	var pp := _screen(player)
	var tilt := clampf(vel.x / (1400.0 * S), -0.35, 0.35)
	draw_set_transform(pp, tilt, Vector2(1.0 + squash * 0.18, 1.0 - squash * 0.16))
	_draw_bunny(Vector2.ZERO, 42.0 * S)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	hud("HEIGHT  " + str(int(max_height / (28.0 * S))) + "m", "SCORE  " + str(score))

func _draw_star(c: Vector2, r: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var ang := -PI / 2.0 + i * PI / 5.0
		var rad := r if i % 2 == 0 else r * 0.45
		pts.append(c + Vector2(cos(ang), sin(ang)) * rad)
	draw_circle(c, r * 1.25, Color(color, 0.25))
	draw_colored_polygon(pts, color)
