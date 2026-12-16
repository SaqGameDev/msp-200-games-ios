extends "res://scripts/framework.gd"
# Turbo Lane Racer — swipe lanes, dodge traffic, grab coins, near-miss bonuses.

var lane: int = 1
var car_x: float = 0.0
var speed: float = 0.0
var distance: float = 0.0
var traffic: Array = [] # {lane, y, speed, color, passed}
var coins: Array = []
var spawn_timer: float = 0.0
var coin_timer: float = 0.0
var shield: bool = false
var invuln: float = 0.0
var road_offset: float = 0.0
var press_pos := Vector2.ZERO
var coins_got: int = 0
var bonus: int = 0

const LANES := 4
const CAR_COLORS := [Color("#e63946"), Color("#ffb703"), Color("#2a9d8f"), Color("#9b5de5"), Color("#f4f1de"), Color("#ff7b00")]

func config() -> Dictionary:
	return {
		"title": "Turbo Lane Racer",
		"tagline": "Weave through traffic at full turbo speed!",
		"howto": "Swipe or tap a side to change lanes.\n\nDodge traffic, grab coins and skim past cars for near-miss bonuses. Speed keeps rising — one crash ends the run unless you hold a shield!",
		"seed": 606, "sfx_base": 300.0,
		"music_notes": [164.8, 196.0, 246.9, 329.6, 246.9, 196.0],
		"palette": {"bg_top": Color("#0d1b2a"), "bg_bottom": Color("#1b3a5c"), "accent": Color("#ffcf3f"), "accent2": Color("#00e5ff"), "panel": Color("#14273d")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	_draw_car(c, r * 0.78, Color("#e63946"), true)
	for i in 3:
		draw_line(c + Vector2(-r * 0.95 + i * r * 0.95, -r * 1.0), c + Vector2(-r * 0.95 + i * r * 0.95, -r * 0.55), Color(1, 1, 1, 0.7), r * 0.09)

func road_rect() -> Rect2:
	var w := minf(W * 0.86, 620.0 * S)
	return Rect2(W / 2.0 - w / 2.0, 0, w, H)

func lane_x(i: int) -> float:
	var rr_ := road_rect()
	return rr_.position.x + rr_.size.x * (float(i) + 0.5) / LANES

func car_y() -> float:
	return bottom_y() - 170.0 * S

func _draw_car(c: Vector2, w: float, color: Color, player: bool = false) -> void:
	var h := w * 1.85
	# shadow
	rr(Rect2(c + Vector2(-w / 2.0 + 5.0 * S, -h / 2.0 + 10.0 * S), Vector2(w, h)), Color(0, 0, 0, 0.35), w * 0.28)
	# wheels
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			rr(Rect2(c + Vector2(sx * w * 0.5 - w * 0.09, sy * h * 0.34 - h * 0.11), Vector2(w * 0.18, h * 0.22)), Color("#14181d"), w * 0.07)
	# body
	rr(Rect2(c - Vector2(w, h) / 2.0, Vector2(w, h)), color, w * 0.30, Color(0, 0, 0, 0.35), 2)
	rr(Rect2(c + Vector2(-w * 0.36, -h * 0.46), Vector2(w * 0.72, h * 0.3)), color.lightened(0.18), w * 0.2)
	# cabin / windshield
	rr(Rect2(c + Vector2(-w * 0.34, -h * 0.16), Vector2(w * 0.68, h * 0.4)), Color("#16324a"), w * 0.18)
	rr(Rect2(c + Vector2(-w * 0.34, -h * 0.16), Vector2(w * 0.68, h * 0.14)), Color("#7fd4f7"), w * 0.12)
	# racing stripe + spoiler
	if player:
		rr(Rect2(c + Vector2(-w * 0.11, -h / 2.0), Vector2(w * 0.22, h)), Color.WHITE, w * 0.08)
		rr(Rect2(c + Vector2(-w * 0.52, h * 0.4), Vector2(w * 1.04, h * 0.1)), Color("#14181d"), w * 0.05)
	# headlights
	draw_circle(c + Vector2(-w * 0.3, -h * 0.46), w * 0.09, Color("#fff7ae"))
	draw_circle(c + Vector2(w * 0.3, -h * 0.46), w * 0.09, Color("#fff7ae"))
	draw_circle(c + Vector2(-w * 0.3, h * 0.46), w * 0.08, Color("#ff3b30"))
	draw_circle(c + Vector2(w * 0.3, h * 0.46), w * 0.08, Color("#ff3b30"))

func game_start() -> void:
	lane = 1
	car_x = lane_x(lane)
	speed = 520.0 * S
	distance = 0.0
	traffic.clear()
	coins.clear()
	spawn_timer = 0.9
	coin_timer = 1.4
	shield = false
	invuln = 0.0
	coins_got = 0
	bonus = 0
	set_hint("Swipe or tap sides to change lane")

func _change_lane(dir: int) -> void:
	var nl := clampi(lane + dir, 0, LANES - 1)
	if nl != lane:
		lane = nl
		play_sfx("splash", 1.5)

func game_press(pos: Vector2) -> void:
	press_pos = pos
	if pos.y > top_y() + 90.0 * S:
		_change_lane(-1 if pos.x < W / 2.0 else 1)

func game_drag(pos: Vector2, _rel: Vector2) -> void:
	if absf(pos.x - press_pos.x) > 55.0 * S:
		_change_lane(1 if pos.x > press_pos.x else -1)
		press_pos = pos

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	if k in [KEY_LEFT, KEY_A]:
		_change_lane(-1)
	elif k in [KEY_RIGHT, KEY_D]:
		_change_lane(1)

func game_update(delta: float) -> void:
	speed = minf(speed + 9.0 * S * delta, 1250.0 * S)
	distance += speed * delta
	road_offset = fmod(road_offset + speed * delta, 120.0 * S)
	car_x = lerpf(car_x, lane_x(lane), 1.0 - exp(-14.0 * delta))
	invuln = maxf(0.0, invuln - delta)
	spawn_timer -= delta
	if spawn_timer <= 0.0:
		spawn_timer = rng.randf_range(0.62, 1.05) * clampf(700.0 * S / speed, 0.55, 1.15)
		# never block all lanes at once
		var used := {}
		for t in traffic:
			if float(t["y"]) < 60.0 * S:
				used[int(t["lane"])] = true
		var free: Array = []
		for i in LANES:
			if not used.has(i):
				free.append(i)
		if free.size() > 1:
			var l: int = free[rng.randi_range(0, free.size() - 1)]
			traffic.append({"lane": l, "y": -190.0 * S, "speed": rng.randf_range(180.0, 330.0) * S, "color": CAR_COLORS[rng.randi_range(0, CAR_COLORS.size() - 1)], "passed": false})
	coin_timer -= delta
	if coin_timer <= 0.0:
		coin_timer = rng.randf_range(1.1, 2.2)
		var l := rng.randi_range(0, LANES - 1)
		for i in 4:
			coins.append({"lane": l, "y": -80.0 * S - i * 95.0 * S, "taken": false, "shield": false})
		if rng.randf() < 0.10:
			coins.append({"lane": rng.randi_range(0, LANES - 1), "y": -520.0 * S, "taken": false, "shield": true})
	var car_w := road_rect().size.x / LANES * 0.62
	for t in traffic:
		t["y"] = float(t["y"]) + (speed - float(t["speed"])) * delta
		var ty: float = t["y"]
		if not t["passed"] and ty > car_y() + 90.0 * S:
			t["passed"] = true
			bonus += 10
			if absi(int(t["lane"]) - lane) == 1 and absf(car_x - lane_x(lane)) < 30.0 * S:
				bonus += 25
				floater(Vector2(car_x, car_y() - 130.0 * S), "NEAR MISS +25", col("accent"))
				play_sfx("coin", 1.25)
		# collision
		if invuln <= 0.0 and absf(ty - car_y()) < 150.0 * S and absf(lane_x(int(t["lane"])) - car_x) < car_w * 0.82:
			if shield:
				shield = false
				invuln = 1.6
				t["y"] = ty - 320.0 * S
				add_shake(10.0)
				play_sfx("explode", 1.1)
				floater(Vector2(car_x, car_y() - 150.0 * S), "SHIELD SAVED YOU!", col("accent2"))
			else:
				add_shake(16.0)
				play_sfx("explode")
				burst(Vector2(car_x, car_y()), Color("#ffb703"), 30, 380.0)
				finish_game(false, "Crash after " + str(int(distance / (50.0 * S))) + " m and " + str(coins_got) + " coins!")
				return
	traffic = traffic.filter(func(t): return float(t["y"]) < H + 260.0 * S)
	for cn in coins:
		cn["y"] = float(cn["y"]) + speed * delta
		if not cn["taken"] and absf(float(cn["y"]) - car_y()) < 95.0 * S and absf(lane_x(int(cn["lane"])) - car_x) < car_w * 0.75:
			cn["taken"] = true
			if cn["shield"]:
				shield = true
				floater(Vector2(car_x, car_y() - 150.0 * S), "SHIELD!", col("accent2"))
				play_sfx("win", 1.4)
			else:
				coins_got += 1
				bonus += 0 # coins counted in score formula
				play_sfx("coin")
				burst(Vector2(lane_x(int(cn["lane"])), float(cn["y"])), col("accent"), 8, 150.0)
	coins = coins.filter(func(cn): return float(cn["y"]) < H + 140.0 * S and not cn["taken"])
	score = int(distance / (90.0 * S)) + coins_got * 20 + bonus

func setup_demo() -> void:
	speed = 860.0 * S
	distance = 42000.0 * S
	lane = 2
	car_x = lane_x(2)
	shield = true
	coins_got = 9
	score = 735
	traffic = [
		{"lane": 0, "y": H * 0.30, "speed": 240.0 * S, "color": CAR_COLORS[1], "passed": false},
		{"lane": 3, "y": H * 0.44, "speed": 260.0 * S, "color": CAR_COLORS[2], "passed": false},
		{"lane": 1, "y": H * 0.12, "speed": 220.0 * S, "color": CAR_COLORS[3], "passed": false},
	]
	coins.clear()
	for i in 4:
		coins.append({"lane": 2, "y": H * 0.52 - i * 95.0 * S, "taken": false, "shield": false})

func game_draw() -> void:
	var rr_ := road_rect()
	# grass / city sides
	draw_rect(Rect2(0, 0, rr_.position.x, H), Color("#14532d"))
	draw_rect(Rect2(rr_.end.x, 0, W - rr_.end.x, H), Color("#14532d"))
	for i in 9:
		var y := fmod(i * 170.0 * S + road_offset * 1.4, H + 170.0 * S) - 85.0 * S
		draw_circle(Vector2(rr_.position.x * 0.5, y), 34.0 * S, Color("#1e6b3a"))
		draw_circle(Vector2(W - rr_.position.x * 0.5, y + 80.0 * S), 30.0 * S, Color("#1e6b3a"))
	# asphalt + edges
	draw_rect(rr_, Color("#2b2f36"))
	draw_rect(Rect2(rr_.position.x, 0, 10.0 * S, H), Color("#ffcf3f"))
	draw_rect(Rect2(rr_.end.x - 10.0 * S, 0, 10.0 * S, H), Color("#ffcf3f"))
	# lane dashes
	for l in range(1, LANES):
		var x := rr_.position.x + rr_.size.x * float(l) / LANES
		var y := -120.0 * S + road_offset
		while y < H + 60.0 * S:
			rr(Rect2(x - 5.0 * S, y, 10.0 * S, 64.0 * S), Color(1, 1, 1, 0.75), 5.0 * S)
			y += 120.0 * S
	var car_w := rr_.size.x / LANES * 0.62
	for cn in coins:
		var p := Vector2(lane_x(int(cn["lane"])), float(cn["y"]))
		if cn["shield"]:
			draw_circle(p, 34.0 * S, Color(col("accent2"), 0.3))
			draw_arc(p, 28.0 * S, 0, TAU, 32, col("accent2"), 6.0 * S)
			text_center("S", p, 34.0 * S, Color.WHITE, 70.0 * S)
		else:
			var squish := absf(sin(time * 5.0 + float(cn["y"]) * 0.01))
			draw_circle(p, 24.0 * S, Color(col("accent"), 0.3))
			draw_set_transform(p, 0, Vector2(maxf(0.25, squish), 1.0))
			draw_circle(Vector2.ZERO, 20.0 * S, col("accent"))
			draw_circle(Vector2.ZERO, 13.0 * S, Color("#ffe27a"))
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	for t in traffic:
		_draw_car(Vector2(lane_x(int(t["lane"])), float(t["y"])), car_w, Color(t["color"]))
	# player (blink while invulnerable)
	if invuln <= 0.0 or fmod(time * 10.0, 1.0) < 0.65:
		# exhaust flames
		for sx in [-0.22, 0.22]:
			var fp := Vector2(car_x + sx * car_w, car_y() + car_w * 1.02)
			var fl := (26.0 + 14.0 * sin(time * 34.0 + sx * 20.0)) * S
			draw_colored_polygon(PackedVector2Array([fp + Vector2(-9, 0) * S, fp + Vector2(9, 0) * S, fp + Vector2(0, fl)]), Color(1, 0.55, 0.15, 0.9))
		_draw_car(Vector2(car_x, car_y()), car_w, Color("#e63946"), true)
		if shield:
			draw_arc(Vector2(car_x, car_y()), car_w * 0.95, 0, TAU, 44, Color(col("accent2"), 0.75), 5.0 * S)
	hud("SCORE  " + str(score), str(int(speed / S * 0.16)) + " km/h")
	chip(Rect2(W - margin() - 196.0 * S, top_y(), 118.0 * S, 54.0 * S), "● " + str(coins_got), 27.0)
