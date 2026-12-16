extends "res://scripts/framework.gd"
# Ski Slope Slalom — carve turns, red/blue gates on the correct side, tuck, trees.

var skier_x: float = 0.0
var heading: float = 0.0 # radians from straight downhill, -left +right
var target_heading: float = 0.0
var speed: float = 0.0 # downhill px/s
var dist: float = 0.0
var elapsed: float = 0.0
var penalty: float = 0.0
var gates_hit: int = 0
var gates_missed: int = 0
var hearts: int = 3
var invuln: float = 0.0
var gates: Array = [] # {d, x, red, done}
var trees: Array = [] # {d, x, r, hit}
var next_gate_d: float = 0.0
var next_tree_d: float = 0.0
var gate_red: bool = true
var goal_m: int = 900
var par_time: float = 60.0
var trail: Array = [] # {x, d}
var trail_timer: float = 0.0
var spray_timer: float = 0.0
var touch_tuck: bool = false
var key_tuck: bool = false
var key_dir: int = 0
var drag_active: bool = false
var finished: bool = false

func config() -> Dictionary:
	return {
		"title": "Ski Slope Slalom",
		"tagline": "Carve the gates, tuck the straights, dodge the pines!",
		"howto": "Drag left and right to carve your turns. Hold TUCK for speed — but you steer much less while tucked.\n\nPass each gate on its marked side: RED gates on the LEFT, BLUE gates on the RIGHT, close to the pole. Missing a gate adds a 3-second penalty. Crashing into a pine costs a heart — lose all three and your run ends!",
		"seed": 5505, "sfx_base": 380.0,
		"music_notes": [329.6, 392.0, 493.9, 587.3, 493.9, 392.0],
		"palette": {"bg_top": Color("#7db9e8"), "bg_bottom": Color("#eaf6ff"), "accent": Color("#e63946"), "accent2": Color("#1d6fe0"), "panel": Color("#1d4e79")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	var slope := PackedVector2Array([c + Vector2(-1.05, 0.35) * r, c + Vector2(1.05, -0.1) * r, c + Vector2(1.05, 1.05) * r, c + Vector2(-1.05, 1.05) * r])
	draw_colored_polygon(slope, Color(1, 1, 1, 0.92))
	for gx in [-0.62, 0.62]:
		var gp := c + Vector2(gx, 0.42 - gx * 0.2) * r
		draw_line(gp, gp + Vector2(0, -r * 0.52), Color("#37474f"), r * 0.06)
		draw_colored_polygon(PackedVector2Array([gp + Vector2(0, -r * 0.52), gp + Vector2(r * 0.34, -r * 0.4), gp + Vector2(0, -r * 0.28)]), Color("#e63946") if gx < 0.0 else Color("#1d6fe0"))
	_draw_skier(c + Vector2(0, -r * 0.22), r * 0.58, 0.42, false)
	draw_circle(c + Vector2(-r * 0.78, -r * 0.82), r * 0.14, Color(1, 1, 1, 0.9))
	draw_circle(c + Vector2(r * 0.82, -r * 0.66), r * 0.11, Color(1, 1, 1, 0.9))

func goal_d() -> float:
	return float(goal_m) * 36.0 * S

func dist_m() -> int:
	return maxi(0, int(dist / (36.0 * S)))

func skier_y() -> float:
	return H * 0.66

func _screen_y(d: float) -> float:
	return skier_y() - (d - dist)

func piste_half() -> float:
	return W * 0.44

func tuck_held() -> bool:
	return touch_tuck or key_tuck or press_id == "tuck"

func game_start() -> void:
	goal_m = 750 + level * 220
	par_time = 34.0 + float(goal_m) * 0.042
	dist = 0.0
	elapsed = 0.0
	penalty = 0.0
	speed = 380.0 * S
	heading = 0.0
	target_heading = 0.0
	skier_x = W / 2.0
	gates_hit = 0
	gates_missed = 0
	hearts = 3
	invuln = 0.0
	gate_red = true
	finished = false
	key_dir = 0
	key_tuck = false
	touch_tuck = false
	drag_active = false
	gates.clear()
	trees.clear()
	trail.clear()
	next_gate_d = 1300.0 * S
	next_tree_d = 900.0 * S
	_spawn_ahead()
	set_hint("Drag to carve — RED left, BLUE right!")

func _spawn_ahead() -> void:
	while next_gate_d < dist + H * 1.6 and next_gate_d < goal_d() - 500.0 * S:
		var gx := W / 2.0 + rng.randf_range(-0.62, 0.62) * piste_half()
		gates.append({"d": next_gate_d, "x": gx, "red": gate_red, "done": false})
		gate_red = not gate_red
		next_gate_d += maxf(560.0, 800.0 - float(level) * 34.0) * S
	while next_tree_d < dist + H * 1.6 and next_tree_d < goal_d() - 300.0 * S:
		var tx := W / 2.0 + rng.randf_range(-1.15, 1.15) * piste_half()
		trees.append({"d": next_tree_d, "x": tx, "r": rng.randf_range(34.0, 50.0) * S, "hit": false})
		next_tree_d += rng.randf_range(380.0, 640.0) * S / (1.0 + float(level) * 0.1)

func game_press(p: Vector2) -> void:
	if p.y < top_y() + 80.0 * S:
		return
	drag_active = true
	target_heading = clampf((p.x - skier_x) / (260.0 * S), -0.95, 0.95)

func game_drag(p: Vector2, _rel: Vector2) -> void:
	drag_active = true
	target_heading = clampf((p.x - skier_x) / (260.0 * S), -0.95, 0.95)

func game_release(_p: Vector2) -> void:
	drag_active = false
	target_heading = 0.0

func game_key(k: int, pressed: bool) -> void:
	if k in [KEY_LEFT, KEY_A]:
		key_dir = -1 if pressed else (0 if key_dir < 0 else key_dir)
	elif k in [KEY_RIGHT, KEY_D]:
		key_dir = 1 if pressed else (0 if key_dir > 0 else key_dir)
	elif k in [KEY_DOWN, KEY_S, KEY_SPACE]:
		key_tuck = pressed

func game_button(id: String) -> bool:
	return id == "tuck"

func game_update(delta: float) -> void:
	if finished:
		return
	elapsed += delta
	invuln = maxf(0.0, invuln - delta)
	var tuck := tuck_held()
	if key_dir != 0:
		target_heading = float(key_dir) * 0.85
	elif not drag_active:
		target_heading = 0.0
	# carving: heading chases target, tuck cuts steering
	var turn_rate := 1.15 if tuck else 2.6
	heading = move_toward(heading, target_heading, turn_rate * delta)
	# speed: tuck fast, hard carve scrubs speed
	var target_speed := (760.0 + float(level) * 30.0) * S if tuck else (520.0 + float(level) * 24.0) * S
	target_speed *= 1.0 - absf(heading) * 0.34
	speed = lerpf(speed, target_speed, 1.0 - exp(-1.7 * delta))
	var vx := sin(heading) * speed * 1.25
	skier_x += vx * delta
	dist += cos(heading) * speed * delta
	_spawn_ahead()
	# piste edges: deep snow slows and pushes back
	if absf(skier_x - W / 2.0) > piste_half():
		skier_x = W / 2.0 + signf(skier_x - W / 2.0) * piste_half()
		speed *= 1.0 - 1.8 * delta
		heading = move_toward(heading, 0.0, 2.0 * delta)
	# edge spray while carving
	spray_timer -= delta
	if absf(heading) > 0.38 and spray_timer <= 0.0:
		spray_timer = 0.05
		burst(Vector2(skier_x - signf(heading) * 30.0 * S, skier_y() + 44.0 * S), Color(1, 1, 1, 0.95), 3, 150.0)
		if rng.randf() < 0.3:
			play_sfx("splash", 1.9)
	# ski tracks
	trail_timer -= delta
	if trail_timer <= 0.0:
		trail_timer = 0.05
		trail.append({"x": skier_x, "d": dist, "h": heading})
		if trail.size() > 70:
			trail.pop_front()
	# gates: correct side, close to the pole
	for gt in gates:
		if not gt["done"] and float(gt["d"]) <= dist:
			gt["done"] = true
			var gx := float(gt["x"])
			var red: bool = gt["red"]
			var offset := skier_x - gx # negative = left of pole
			var correct := (offset < 0.0 and offset > -210.0 * S) if red else (offset > 0.0 and offset < 210.0 * S)
			if correct:
				gates_hit += 1
				var close_bonus := 40 if absf(offset) < 95.0 * S else 0
				add_score(80 + close_bonus)
				floater(Vector2(skier_x, skier_y() - 100.0 * S), ("PERFECT GATE +120" if close_bonus > 0 else "GATE +80"), col("accent2"))
				play_sfx("match", 1.15)
				burst(Vector2(gx, skier_y() - 30.0 * S), Color("#e63946") if red else Color("#1d6fe0"), 12, 200.0)
			else:
				gates_missed += 1
				penalty += 3.0
				floater(Vector2(skier_x, skier_y() - 100.0 * S), "MISSED! +3s", Color("#e63946"))
				play_sfx("hit", 0.9)
	gates = gates.filter(func(gt): return float(gt["d"]) > dist - 260.0 * S)
	# trees
	for tr in trees:
		var dy := float(tr["d"]) - dist
		if not tr["hit"] and invuln <= 0.0 and absf(dy) < 46.0 * S and absf(float(tr["x"]) - skier_x) < float(tr["r"]) * 0.72:
			tr["hit"] = true
			hearts -= 1
			invuln = 1.6
			speed *= 0.32
			penalty += 2.0
			heading = -heading * 0.6
			add_shake(12.0)
			play_sfx("explode", 1.2)
			burst(Vector2(skier_x, skier_y()), Color(1, 1, 1), 24, 300.0)
			floater(Vector2(skier_x, skier_y() - 110.0 * S), "CRASH! " + str(maxi(0, hearts)) + " ♥ left", Color("#e63946"))
			if hearts <= 0:
				finished = true
				finish_game(false, "Three pine crashes ended the run at " + str(dist_m()) + " m. Carve earlier!")
				return
	trees = trees.filter(func(tr): return float(tr["d"]) > dist - 260.0 * S)
	if dist >= goal_d():
		finished = true
		var total := elapsed + penalty
		var time_bonus := maxi(0, int(par_time - total)) * 14
		add_score(300 + time_bonus + hearts * 60)
		finish_game(true, "Time " + str(snappedf(total, 0.1)) + "s (incl. " + str(int(penalty)) + "s penalties), " + str(gates_hit) + " gates clean, " + str(gates_missed) + " missed!", "Slalom Champion!")

func setup_demo() -> void:
	goal_m = 750 + level * 220
	par_time = 34.0 + float(goal_m) * 0.042
	dist = goal_d() * 0.4
	elapsed = 26.0
	penalty = 3.0
	speed = 560.0 * S
	heading = 0.45
	target_heading = 0.45
	skier_x = W / 2.0 - 60.0 * S
	gates_hit = 7
	gates_missed = 1
	hearts = 3
	score = 920
	gates.clear()
	trees.clear()
	next_gate_d = dist + H * 1.8
	next_tree_d = dist + H * 1.8
	gates.append({"d": dist + 520.0 * S, "x": W / 2.0 + 90.0 * S, "red": true, "done": false})
	gates.append({"d": dist + 1080.0 * S, "x": W / 2.0 - 110.0 * S, "red": false, "done": false})
	trees.append({"d": dist + 340.0 * S, "x": W / 2.0 + piste_half() * 0.82, "r": 44.0 * S, "hit": false})
	trees.append({"d": dist + 800.0 * S, "x": W / 2.0 - piste_half() * 0.85, "r": 40.0 * S, "hit": false})
	trail.clear()
	for i in 16:
		trail.append({"x": skier_x - sin(0.45) * float(i) * 26.0 * S, "d": dist - float(i) * 34.0 * S, "h": 0.45})

func _draw_skier(c: Vector2, sc: float, rot: float, tuck: bool) -> void:
	draw_set_transform(c, rot, Vector2.ONE)
	draw_circle(Vector2(0, sc * 0.55), sc * 0.72, Color(0.2, 0.4, 0.7, 0.18))
	# skis pointing downhill (+y local), tips turned up
	for side in [-1.0, 1.0]:
		draw_line(Vector2(side * sc * 0.18, sc * 0.32), Vector2(side * sc * 0.27, sc * 0.92), Color("#e63946"), sc * 0.09)
		draw_line(Vector2(side * sc * 0.27, sc * 0.92), Vector2(side * sc * 0.3, sc * 1.06), Color("#ffd60a"), sc * 0.09)
	# bent legs: boots -> knees -> hip (crouch deeper when tucked)
	var hip := Vector2(0, sc * (0.14 if tuck else 0.0))
	for side in [-1.0, 1.0]:
		draw_line(Vector2(side * sc * 0.2, sc * 0.42), Vector2(side * sc * 0.26, sc * 0.2), Color("#1d3557"), sc * 0.15)
		draw_line(Vector2(side * sc * 0.26, sc * 0.2), hip + Vector2(side * sc * 0.1, 0), Color("#1d3557"), sc * 0.15)
	# torso leaned downhill when tucked
	var shoulder := Vector2(0, sc * (-0.24 if tuck else -0.44))
	draw_line(hip, shoulder, Color("#ff8a3d"), sc * 0.34)
	draw_line(hip, shoulder, Color("#ffb703"), sc * 0.18)
	# arms + poles planted behind
	for side in [-1.0, 1.0]:
		var hand := shoulder + Vector2(side * sc * 0.42, sc * 0.18)
		draw_line(shoulder, hand, Color("#ff8a3d"), sc * 0.12)
		draw_line(hand, hand + Vector2(side * sc * 0.1, sc * 0.55), Color("#607d8b"), sc * 0.05)
	# helmet + goggles on top
	var head := shoulder + Vector2(0, -sc * 0.26)
	draw_circle(head, sc * 0.23, Color("#e63946"))
	draw_arc(head + Vector2(0, sc * 0.04), sc * 0.16, 0.15 * PI, 0.85 * PI, 12, Color("#16324a"), sc * 0.12)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _draw_pine(p: Vector2, r: float) -> void:
	draw_circle(p + Vector2(0, r * 0.5), r * 0.8, Color(0.2, 0.4, 0.7, 0.16))
	draw_line(p + Vector2(0, r * 0.55), p + Vector2(0, r * 0.1), Color("#5d4037"), r * 0.16)
	for j in 3:
		var ww := r * (1.0 - j * 0.26)
		var yy := p.y + r * (0.42 - j * 0.42)
		draw_colored_polygon(PackedVector2Array([Vector2(p.x - ww, yy), Vector2(p.x + ww, yy), Vector2(p.x, yy - r * 0.72)]), Color("#14532d") if j % 2 == 0 else Color("#1e6b3a"))
		draw_colored_polygon(PackedVector2Array([Vector2(p.x - ww * 0.55, yy - r * 0.3), Vector2(p.x + ww * 0.55, yy - r * 0.3), Vector2(p.x, yy - r * 0.72)]), Color(1, 1, 1, 0.75))

func game_draw() -> void:
	# snowy slope with piste, side forest bands
	draw_rect(Rect2(0, 0, W, H), Color("#dcefff"))
	var strip := 40.0 * S
	var y := -strip
	while y < H + strip:
		var d := dist + (skier_y() - y)
		var shade := 0.5 + 0.5 * sin(d * 0.008)
		draw_rect(Rect2(W / 2.0 - piste_half(), y, piste_half() * 2.0, strip + 2.0), Color("#f4faff").lerp(Color("#e2f0ff"), shade * 0.6))
		y += strip
	# piste edge lines (scrolling dashes)
	for side in [-1.0, 1.0]:
		var ex: float = W / 2.0 + side * piste_half()
		var off := fmod(dist, 90.0 * S)
		var yy := -90.0 * S + off
		while yy < H + 40.0 * S:
			rr(Rect2(ex - 5.0 * S, yy, 10.0 * S, 52.0 * S), Color("#e63946") if side < 0.0 else Color("#1d6fe0"), 5.0 * S)
			yy += 90.0 * S
	# falling snow sparkles
	var r := RandomNumberGenerator.new()
	r.seed = 777
	for i in 36:
		var px := fmod(r.randf() * W + time * 26.0 * S, W)
		var py := fmod(r.randf() * H + time * 90.0 * S + dist * 0.15, H)
		draw_circle(Vector2(px, py), 3.0 * S, Color(1, 1, 1, 0.8))
	# ski tracks
	for i in range(1, trail.size()):
		var a: Dictionary = trail[i - 1]
		var b: Dictionary = trail[i]
		var pa := Vector2(float(a["x"]), _screen_y(float(a["d"])))
		var pb := Vector2(float(b["x"]), _screen_y(float(b["d"])))
		if pa.y > H + 30.0 * S:
			continue
		var fade := 0.35 * float(i) / float(trail.size())
		draw_line(pa + Vector2(-11, 30) * S, pb + Vector2(-11, 30) * S, Color(0.55, 0.75, 0.95, fade), 4.0 * S)
		draw_line(pa + Vector2(11, 30) * S, pb + Vector2(11, 30) * S, Color(0.55, 0.75, 0.95, fade), 4.0 * S)
	# gates with correct-side target zone
	for gt in gates:
		var gy := _screen_y(float(gt["d"]))
		if gy < -140.0 * S or gy > H + 140.0 * S:
			continue
		var gx := float(gt["x"])
		var red: bool = gt["red"]
		var gc := Color("#e63946") if red else Color("#1d6fe0")
		if not gt["done"]:
			var zx := gx - 210.0 * S if red else gx
			draw_rect(Rect2(zx, gy - 14.0 * S, 210.0 * S, 28.0 * S), Color(gc, 0.16))
			draw_line(Vector2(zx, gy), Vector2(zx + 210.0 * S, gy), Color(gc, 0.55), 4.0 * S)
			text_center("◀ PASS" if red else "PASS ▶", Vector2(gx + (-105.0 if red else 105.0) * S, gy - 40.0 * S), 23.0 * S, gc, 200.0 * S)
		# turning pole + flag + stubby outer pole
		draw_circle(Vector2(gx, gy + 8.0 * S), 15.0 * S, Color(0.2, 0.4, 0.7, 0.2))
		draw_line(Vector2(gx, gy + 6.0 * S), Vector2(gx, gy - 78.0 * S), gc, 10.0 * S)
		draw_colored_polygon(PackedVector2Array([Vector2(gx, gy - 78.0 * S), Vector2(gx + (52.0 if red else -52.0) * S, gy - 62.0 * S), Vector2(gx, gy - 44.0 * S)]), gc)
		var ox := gx + (210.0 if red else -210.0) * S
		draw_line(Vector2(ox, gy + 6.0 * S), Vector2(ox, gy - 44.0 * S), Color(gc, 0.6), 8.0 * S)
	# trees
	for tr in trees:
		var ty := _screen_y(float(tr["d"]))
		if ty < -130.0 * S or ty > H + 130.0 * S:
			continue
		_draw_pine(Vector2(float(tr["x"]), ty), float(tr["r"]))
	# finish banner
	var fy := _screen_y(goal_d())
	if fy > -220.0 * S and fy < H + 120.0 * S:
		for side in [-1.0, 1.0]:
			var px: float = W / 2.0 + side * piste_half() * 0.94
			draw_line(Vector2(px, fy + 26.0 * S), Vector2(px, fy - 150.0 * S), Color("#37474f"), 10.0 * S)
		rr(Rect2(W / 2.0 - 120.0 * S, fy - 198.0 * S, 240.0 * S, 50.0 * S), col("accent"), 14.0 * S, Color.WHITE, 2)
		text_center("FINISH", Vector2(W / 2.0, fy - 173.0 * S), 34.0 * S, Color.WHITE, 236.0 * S)
		for j in 10:
			var cx := W / 2.0 - piste_half() + piste_half() * 2.0 * float(j) / 10.0
			rr(Rect2(cx, fy - 9.0 * S, piste_half() * 0.2, 18.0 * S), Color.WHITE if j % 2 == 0 else Color("#263238"), 2.0 * S)
	# skier
	if invuln <= 0.0 or fmod(time * 10.0, 1.0) < 0.65:
		_draw_skier(Vector2(skier_x, skier_y()), 56.0 * S, heading, tuck_held())
	if tuck_held():
		text_center("TUCK!", Vector2(skier_x, skier_y() - 104.0 * S), 27.0 * S, col("accent"), 220.0 * S)
	# HUD (dark chips read well on snow)
	hud("SCORE  " + str(score), str(snappedf(elapsed + penalty, 0.1)) + "s")
	var hearts_str := ""
	for i in 3:
		hearts_str += "♥" if i < hearts else "♡"
	chip(Rect2(W - margin() - 196.0 * S, top_y(), 118.0 * S, 54.0 * S), hearts_str, 30.0)
	chip(Rect2(margin(), top_y() + 66.0 * S, 250.0 * S, 44.0 * S), "GATES " + str(gates_hit) + "  MISS " + str(gates_missed), 22.0)
	chip(Rect2(W - margin() - 220.0 * S, top_y() + 66.0 * S, 220.0 * S, 44.0 * S), str(dist_m()) + " / " + str(goal_m) + " m", 23.0)
	var pb := Rect2(W / 2.0 - 130.0 * S, top_y() + 66.0 * S, 260.0 * S, 16.0 * S)
	rr(pb, Color(0, 0, 0, 0.3), 8.0 * S)
	rr(Rect2(pb.position, Vector2(pb.size.x * clampf(dist / goal_d(), 0.0, 1.0), pb.size.y)), col("accent2"), 8.0 * S)
	# tuck button above hint bar + carve hint
	add_button("tuck", Rect2(W - margin() - 196.0 * S, bottom_y() - 214.0 * S, 196.0 * S, 88.0 * S), "TUCK ▼", Color(0.85, 0.16, 0.24, 0.92), Color.WHITE, 31.0)
	text_center("◀ drag to carve ▶", Vector2(W * 0.3, bottom_y() - 150.0 * S), 25.0 * S, Color(0.1, 0.3, 0.55, 0.85), 330.0 * S)
