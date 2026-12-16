extends "res://scripts/framework.gd"
# Stack Tower Balance — tap to drop the swinging block, trim overhangs, climb.

var blocks: Array = [] # {x, w, color} bottom first, world y = index * block_h
var moving_x: float = 0.0
var moving_dir: float = 1.0
var moving_w: float = 0.0
var falling: Dictionary = {}
var camera_y: float = 0.0
var perfect_streak: int = 0
var debris: Array = []

const BLOCK_COLORS := [Color("#ff6b6b"), Color("#ffa94d"), Color("#ffd43b"), Color("#69db7c"), Color("#38d9a9"), Color("#4dabf7"), Color("#9775fa"), Color("#f783ac")]

func config() -> Dictionary:
	return {
		"title": "Stack Tower Balance",
		"tagline": "Drop each block perfectly — build to the clouds!",
		"howto": "Tap anywhere to drop the swinging block.\n\nOverhang gets trimmed away, so the tower narrows. Land a perfect drop to earn bonus width back. Miss completely and the tower falls!",
		"seed": 909, "sfx_base": 480.0,
		"music_notes": [349.2, 440.0, 523.3, 698.5, 523.3, 440.0],
		"palette": {"bg_top": Color("#2a4d8f"), "bg_bottom": Color("#f7b267"), "accent": Color("#ff6b6b"), "accent2": Color("#ffd43b"), "panel": Color("#33415e")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	var widths := [1.5, 1.28, 1.42, 1.05, 0.85]
	for i in widths.size():
		var w: float = r * widths[i]
		rr(Rect2(c + Vector2(-w / 2.0 + (r * 0.09 if i % 2 == 0 else -r * 0.07), r * 0.78 - (i + 1) * r * 0.34), Vector2(w, r * 0.3)), BLOCK_COLORS[i % BLOCK_COLORS.size()], r * 0.06, Color(0, 0, 0, 0.18), 2)

func block_h() -> float:
	return 56.0 * S

func base_y() -> float:
	return bottom_y() - 60.0 * S

func _screen_y(world_y: float) -> float:
	return base_y() - (world_y - camera_y)

func game_start() -> void:
	blocks.clear()
	debris.clear()
	falling = {}
	camera_y = 0.0
	perfect_streak = 0
	blocks.append({"x": W / 2.0, "w": 340.0 * S, "color": BLOCK_COLORS[0]})
	_next_moving()
	set_hint("Tap to drop the block!")

func _next_moving() -> void:
	var top: Dictionary = blocks[blocks.size() - 1]
	moving_w = float(top["w"])
	moving_x = margin() + moving_w / 2.0
	moving_dir = 1.0

func _speed() -> float:
	return (300.0 + blocks.size() * 13.0) * S

func game_press(_pos: Vector2) -> void:
	if not falling.is_empty():
		return
	falling = {"x": moving_x, "w": moving_w, "y": _moving_world_y(), "vy": 0.0, "color": BLOCK_COLORS[blocks.size() % BLOCK_COLORS.size()]}
	play_sfx("splash", 1.6)

func game_key(k: int, pressed: bool) -> void:
	if pressed and k == KEY_SPACE:
		game_press(Vector2.ZERO)

func _moving_world_y() -> float:
	return blocks.size() * block_h() + 190.0 * S

func game_update(delta: float) -> void:
	# camera follows tower top
	var target_cam := maxf(0.0, blocks.size() * block_h() - H * 0.42)
	camera_y = lerpf(camera_y, target_cam, 1.0 - exp(-5.0 * delta))
	for d in debris:
		d["vy"] = float(d["vy"]) + 1500.0 * S * delta
		d["y"] = float(d["y"]) + float(d["vy"]) * delta
		d["rot"] = float(d["rot"]) + float(d["vr"]) * delta
	debris = debris.filter(func(d): return _screen_y(float(d["y"])) < H + 200.0 * S)
	if falling.is_empty():
		moving_x += moving_dir * _speed() * delta
		var min_x := moving_w / 2.0 + 12.0 * S
		var max_x := W - moving_w / 2.0 - 12.0 * S
		if moving_x > max_x:
			moving_x = max_x
			moving_dir = -1.0
		elif moving_x < min_x:
			moving_x = min_x
			moving_dir = 1.0
		return
	# falling block
	falling["vy"] = float(falling["vy"]) + 2600.0 * S * delta
	falling["y"] = float(falling["y"]) - float(falling["vy"]) * delta
	var land_y := blocks.size() * block_h()
	if float(falling["y"]) <= land_y:
		_land()

func _land() -> void:
	var top: Dictionary = blocks[blocks.size() - 1]
	var fx: float = falling["x"]
	var fw: float = falling["w"]
	var tx: float = top["x"]
	var tw: float = top["w"]
	var left := maxf(fx - fw / 2.0, tx - tw / 2.0)
	var right := minf(fx + fw / 2.0, tx + tw / 2.0)
	var overlap := right - left
	var color: Color = falling["color"]
	falling = {}
	if overlap <= 6.0 * S:
		add_shake(14.0)
		play_sfx("explode")
		finish_game(false, "The block missed the tower at height " + str(blocks.size() - 1) + "!")
		return
	var perfect := absf(fx - tx) < 9.0 * S
	if perfect:
		perfect_streak += 1
		overlap = minf(tw + 14.0 * S, 340.0 * S)
		left = tx - overlap / 2.0
		right = tx + overlap / 2.0
		add_score(25 + perfect_streak * 10)
		play_sfx("coin", 1.0 + perfect_streak * 0.08)
		floater(Vector2(tx, _screen_y(blocks.size() * block_h()) - 40.0 * S), "PERFECT x" + str(perfect_streak), col("accent2"))
		burst(Vector2(tx, _screen_y(blocks.size() * block_h())), col("accent2"), 16, 240.0)
	else:
		perfect_streak = 0
		# trimmed piece falls away
		var trim_w := fw - overlap
		var trim_x := (fx - fw / 2.0 + trim_w / 2.0) if fx < tx else (fx + fw / 2.0 - trim_w / 2.0)
		debris.append({"x": trim_x, "w": trim_w, "y": blocks.size() * block_h(), "vy": 60.0 * S, "rot": 0.0, "vr": (1.6 if fx > tx else -1.6), "color": color})
		play_sfx("hit", 0.9)
		add_shake(4.0)
	blocks.append({"x": (left + right) / 2.0, "w": overlap, "color": color})
	add_score(10)
	play_sfx("pop", 0.9)
	if (blocks.size() - 1) % 10 == 0 and blocks.size() > 1:
		floater(Vector2(W / 2.0, H * 0.3), "HEIGHT " + str(blocks.size() - 1) + "!", Color.WHITE)
		play_sfx("win", 1.3)
	_next_moving()

func setup_demo() -> void:
	score = 260
	blocks.clear()
	var widths := [340.0, 322.0, 330.0, 296.0, 300.0, 268.0, 272.0, 240.0, 246.0, 218.0, 224.0, 198.0]
	var x := W / 2.0
	for i in widths.size():
		x += sin(float(i) * 1.3) * 16.0 * S
		blocks.append({"x": x, "w": widths[i] * S, "color": BLOCK_COLORS[i % BLOCK_COLORS.size()]})
	camera_y = maxf(0.0, blocks.size() * block_h() - H * 0.42)
	_next_moving()
	moving_x = W * 0.66
	debris.append({"x": W * 0.78, "w": 70.0 * S, "y": blocks.size() * block_h() - 90.0 * S, "vy": 200.0 * S, "rot": 0.5, "vr": 1.8, "color": BLOCK_COLORS[3]})

func _draw_block(x: float, world_y: float, w: float, color: Color) -> void:
	var sy := _screen_y(world_y + block_h())
	var rect := Rect2(x - w / 2.0, sy, w, block_h() - 4.0 * S)
	rr(rect, color, 9.0 * S, Color(0, 0, 0, 0.28), 2)
	rr(Rect2(rect.position + Vector2(5, 4) * S, Vector2(rect.size.x - 10.0 * S, rect.size.y * 0.36)), Color(1, 1, 1, 0.3), 7.0 * S)
	# window dots like a building
	var n := int(w / (52.0 * S))
	for i in n:
		var wx := rect.position.x + (float(i) + 0.5) * rect.size.x / maxf(1.0, float(n))
		rr(Rect2(wx - 8.0 * S, rect.position.y + rect.size.y * 0.52, 16.0 * S, 15.0 * S), Color(1, 0.95, 0.65, 0.9), 3.0 * S)

func game_draw() -> void:
	# skyline silhouettes + clouds
	var r := RandomNumberGenerator.new()
	r.seed = 42
	for i in 8:
		var bw := r.randf_range(70.0, 130.0) * S
		var bh := r.randf_range(180.0, 420.0) * S
		var bx := float(i) * W / 7.0 - bw / 2.0
		draw_rect(Rect2(bx, H - bh, bw, bh), Color(0.12, 0.18, 0.34, 0.55))
	for i in 5:
		var cy := fmod(float(i) * 260.0 * S + camera_y * 0.35, H + 160.0 * S) - 80.0 * S
		var cx := W * (0.16 + 0.18 * float((i * 37) % 5))
		draw_circle(Vector2(cx, cy), 36.0 * S, Color(1, 1, 1, 0.5))
		draw_circle(Vector2(cx + 38.0 * S, cy + 8.0 * S), 27.0 * S, Color(1, 1, 1, 0.5))
		draw_circle(Vector2(cx - 38.0 * S, cy + 9.0 * S), 25.0 * S, Color(1, 1, 1, 0.5))
	# ground platform
	var gy := _screen_y(0.0)
	rr(Rect2(W * 0.08, gy, W * 0.84, 34.0 * S), Color("#5d4037"), 12.0 * S)
	rr(Rect2(W * 0.08, gy, W * 0.84, 12.0 * S), Color("#57a773"), 8.0 * S)
	for i in blocks.size():
		_draw_block(float(blocks[i]["x"]), i * block_h(), float(blocks[i]["w"]), Color(blocks[i]["color"]))
	for d in debris:
		var sy := _screen_y(float(d["y"]) + block_h())
		draw_set_transform(Vector2(float(d["x"]), sy + block_h() / 2.0), float(d["rot"]), Vector2.ONE)
		rr(Rect2(-float(d["w"]) / 2.0, -block_h() / 2.0, float(d["w"]), block_h() - 4.0 * S), Color(d["color"], 0.92), 9.0 * S)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	if not falling.is_empty():
		_draw_block(float(falling["x"]), float(falling["y"]), float(falling["w"]), Color(falling["color"]))
	else:
		# crane: cable + hook + swinging block
		var wy := _moving_world_y()
		var sy := _screen_y(wy + block_h())
		var sway := sin(time * 2.2) * 6.0 * S
		draw_line(Vector2(moving_x + sway, top_y() + 66.0 * S), Vector2(moving_x, sy - 8.0 * S), Color(0, 0, 0, 0.55), 4.0 * S)
		draw_circle(Vector2(moving_x, sy - 10.0 * S), 9.0 * S, Color("#333"))
		# guide lines to tower top
		var top: Dictionary = blocks[blocks.size() - 1]
		for sx in [-1.0, 1.0]:
			var gx: float = float(top["x"]) + sx * float(top["w"]) / 2.0
			var gy2 := _screen_y(blocks.size() * block_h())
			var yy := sy + block_h()
			while yy < gy2:
				draw_line(Vector2(gx, yy), Vector2(gx, minf(yy + 16.0 * S, gy2)), Color(1, 1, 1, 0.4), 3.0 * S)
				yy += 30.0 * S
		_draw_block(moving_x, wy, moving_w, BLOCK_COLORS[blocks.size() % BLOCK_COLORS.size()])
	hud("SCORE  " + str(score), "HEIGHT  " + str(blocks.size() - 1))
