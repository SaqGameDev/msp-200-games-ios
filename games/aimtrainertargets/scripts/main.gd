extends "res://scripts/framework.gd"
# Aim Trainer Targets — timed target popping with decoys and moving targets. Landscape.

var targets: Array = [] # {p:Vector2, v:Vector2, r:float, max_r:float, age:float, life:float, decoy:bool}
var time_left: float = 30.0
var spawn_t: float = 0.0
var combo: int = 0
var best_combo: int = 0
var shots: int = 0
var hits: int = 0
var decoys_hit: int = 0
var expired: int = 0
var finished: bool = false
var crosshair: Vector2 = Vector2.ZERO
var flash_t: float = 0.0
var flash_pos: Vector2 = Vector2.ZERO
var flash_good: bool = true

func config() -> Dictionary:
	return {
		"title": "Aim Trainer Targets",
		"tagline": "Pop targets fast, dodge the red decoys, chain your combo!",
		"howto": "Tap targets before they shrink away. Faster pops and centre hits score more, and every hit builds your combo multiplier.\n\nRED decoy targets with an X must NOT be tapped — they cost 150 points and break your combo. Missing a tap or letting a target expire also breaks the combo.\n\nBeat the score target before time runs out. Higher levels spawn smaller, faster, moving targets with more decoys.",
		"seed": 16080, "sfx_base": 783.99,
		"music_notes": [783.99, 659.3, 880.0, 1046.5, 880.0, 659.3],
		"palette": {"bg_top": Color("#0b1e3a"), "bg_bottom": Color("#123a5e"), "accent": Color("#38bdf8"), "accent2": Color("#facc15"), "panel": Color("#16456e")},
		"over_demo": "Just short of the target. Keep the combo alive and retry!",
	}

func round_time() -> float:
	return minf(45.0, 30.0 + float(level - 1) * 2.0)

func pass_score() -> int:
	return 1100 + (level - 1) * 450

func max_targets() -> int:
	return mini(6, 3 + level)

func spawn_interval() -> float:
	return maxf(0.42, 0.95 - 0.08 * float(level - 1))

func draw_emblem(c: Vector2, r: float) -> void:
	for i in 3:
		var rad: float = r * (1.0 - 0.32 * float(i))
		draw_circle(c, rad, Color.WHITE if i % 2 == 0 else Color("#e63946"))
	draw_circle(c, r * 0.14, Color("#facc15"))
	for a in [0.0, PI / 2.0, PI, PI * 1.5]:
		var dir := Vector2(cos(a), sin(a))
		draw_line(c + dir * r * 0.55, c + dir * r * 1.18, Color("#38bdf8"), r * 0.09)

func game_start() -> void:
	targets.clear()
	time_left = round_time()
	spawn_t = 0.0
	combo = 0
	best_combo = 0
	shots = 0
	hits = 0
	decoys_hit = 0
	expired = 0
	finished = false
	crosshair = Vector2(W / 2.0, H / 2.0)
	for i in 3:
		_spawn()
	set_hint("Tap targets fast — never tap the red X decoys!")

func _spawn() -> void:
	var decoy: bool = level >= 2 and rng.randf() < minf(0.30, 0.14 + 0.03 * float(level - 2))
	var max_r: float = maxf(34.0, 58.0 - 3.0 * float(level - 1)) * S
	var pos := Vector2(rng.randf_range(90.0 * S, W - 90.0 * S), rng.randf_range(150.0 * S, H - 80.0 * S))
	var vel := Vector2.ZERO
	if level >= 3 and not decoy and rng.randf() < 0.55:
		var ang: float = rng.randf_range(0.0, TAU)
		var spd: float = rng.randf_range(90.0, 150.0 + 22.0 * float(level)) * S
		vel = Vector2(cos(ang), sin(ang)) * spd
	targets.append({
		"p": pos, "v": vel, "r": max_r * 0.3, "max_r": max_r,
		"age": 0.0, "life": maxf(1.5, 2.6 - 0.16 * float(level - 1)),
		"decoy": decoy})

func setup_demo() -> void:
	score = 1450
	time_left = 18.0
	combo = 7
	best_combo = 9
	shots = 16
	hits = 14
	targets.clear()
	var demo: Array = [
		{"p": Vector2(W * 0.24, H * 0.42), "v": Vector2.ZERO, "r": 52.0 * S, "max_r": 58.0 * S, "age": 0.5, "life": 2.6, "decoy": false},
		{"p": Vector2(W * 0.55, H * 0.62), "v": Vector2(60, -30) * S, "r": 44.0 * S, "max_r": 58.0 * S, "age": 1.1, "life": 2.6, "decoy": false},
		{"p": Vector2(W * 0.78, H * 0.38), "v": Vector2.ZERO, "r": 50.0 * S, "max_r": 58.0 * S, "age": 0.4, "life": 2.6, "decoy": true},
		{"p": Vector2(W * 0.42, H * 0.30), "v": Vector2(-50, 40) * S, "r": 36.0 * S, "max_r": 58.0 * S, "age": 1.7, "life": 2.6, "decoy": false},
	]
	targets = demo
	crosshair = Vector2(W * 0.55, H * 0.62)

func game_update(delta: float) -> void:
	if finished:
		return
	if flash_t > 0.0:
		flash_t -= delta
	time_left -= delta
	if time_left <= 0.0:
		time_left = 0.0
		_finish_round()
		return
	spawn_t -= delta
	if spawn_t <= 0.0 and targets.size() < max_targets():
		_spawn()
		spawn_t = spawn_interval()
	var keep: Array = []
	for t in targets:
		var age: float = float(t["age"]) + delta
		t["age"] = age
		var life: float = float(t["life"])
		var max_r: float = float(t["max_r"])
		# grow quickly, then shrink away
		var frac: float = age / life
		if frac < 0.18:
			t["r"] = max_r * (0.3 + 0.7 * frac / 0.18)
		else:
			t["r"] = max_r * maxf(0.12, 1.0 - (frac - 0.18) / 0.82)
		var p: Vector2 = Vector2(t["p"]) + Vector2(t["v"]) * delta
		var v: Vector2 = Vector2(t["v"])
		if p.x < 70.0 * S or p.x > W - 70.0 * S:
			v.x = -v.x
			p.x = clampf(p.x, 70.0 * S, W - 70.0 * S)
		if p.y < 140.0 * S or p.y > H - 60.0 * S:
			v.y = -v.y
			p.y = clampf(p.y, 140.0 * S, H - 60.0 * S)
		t["p"] = p
		t["v"] = v
		if age >= life:
			if not bool(t["decoy"]):
				expired += 1
				if combo >= 4:
					floater(p, "COMBO LOST", Color("#f87171"))
				combo = 0
				play_sfx("bounce", 0.6)
		else:
			keep.append(t)
	targets = keep

func _accuracy() -> int:
	if shots <= 0:
		return 100
	return int(round(100.0 * float(hits) / float(shots)))

func _finish_round() -> void:
	finished = true
	var stats: String = "Score " + str(score) + " / " + str(pass_score()) + " • Accuracy " + str(_accuracy()) + "% • Best combo x" + str(best_combo) + " • Decoys hit " + str(decoys_hit)
	if score >= pass_score():
		finish_game(true, stats, "Sharpshooter!")
	else:
		finish_game(false, stats + ". Chain combos and avoid decoys!", "Target Missed")

func game_press(pos: Vector2) -> void:
	if finished:
		return
	crosshair = pos
	shots += 1
	# nearest target whose radius contains the tap (generous +10px)
	var best_i: int = -1
	var best_d: float = 1e9
	for i in targets.size():
		var t: Dictionary = targets[i]
		var d: float = pos.distance_to(Vector2(t["p"]))
		if d <= float(t["r"]) + 12.0 * S and d < best_d:
			best_d = d
			best_i = i
	if best_i < 0:
		combo = 0
		flash_t = 0.18
		flash_pos = pos
		flash_good = false
		play_sfx("shoot", 1.2)
		floater(pos + Vector2(0, -30.0 * S), "MISS", Color(1, 1, 1, 0.8))
		return
	var t2: Dictionary = targets[best_i]
	targets.remove_at(best_i)
	flash_t = 0.18
	flash_pos = Vector2(t2["p"])
	if bool(t2["decoy"]):
		decoys_hit += 1
		combo = 0
		add_score(-150)
		flash_good = false
		play_sfx("explode", 1.5)
		add_shake(7.0)
		burst(Vector2(t2["p"]), Color("#e63946"), 20, 300.0)
		floater(Vector2(t2["p"]) + Vector2(0, -50.0 * S), "-150 DECOY!", Color("#f87171"))
		return
	hits += 1
	combo += 1
	best_combo = maxi(best_combo, combo)
	var centre_bonus: int = 0
	if best_d <= float(t2["r"]) * 0.35:
		centre_bonus = 40
	var speed_bonus: int = int(60.0 * maxf(0.0, 1.0 - float(t2["age"]) / float(t2["life"])))
	var combo_bonus: int = mini(combo, 12) * 5
	var pts: int = 60 + centre_bonus + speed_bonus + combo_bonus
	add_score(pts)
	flash_good = true
	play_sfx("pop", 1.0 + minf(0.6, float(combo) * 0.05))
	burst(Vector2(t2["p"]), col("accent2") if centre_bonus > 0 else col("accent"), 16, 300.0)
	floater(Vector2(t2["p"]) + Vector2(0, -50.0 * S),
		("BULLSEYE +" if centre_bonus > 0 else "+") + str(pts), col("accent2"))
	spawn_t = minf(spawn_t, 0.25)

func game_drag(pos: Vector2, _relative: Vector2) -> void:
	crosshair = pos

func _draw_target(t: Dictionary) -> void:
	var p: Vector2 = Vector2(t["p"])
	var r: float = float(t["r"])
	var decoy: bool = bool(t["decoy"])
	# lifetime ring
	var frac: float = clampf(float(t["age"]) / float(t["life"]), 0.0, 1.0)
	draw_arc(p, float(t["max_r"]) + 10.0 * S, -PI / 2.0, -PI / 2.0 + TAU * (1.0 - frac), 40,
		Color("#f87171") if frac > 0.7 else Color(1, 1, 1, 0.55), 4.0 * S)
	if decoy:
		draw_circle(p, r, Color("#7f1d1d"))
		draw_circle(p, r * 0.82, Color("#e63946"))
		var o: float = r * 0.45
		draw_line(p + Vector2(-o, -o), p + Vector2(o, o), Color.WHITE, 9.0 * S)
		draw_line(p + Vector2(-o, o), p + Vector2(o, -o), Color.WHITE, 9.0 * S)
	else:
		draw_circle(p + Vector2(0, 4.0 * S), r, Color(0, 0, 0, 0.3))
		draw_circle(p, r, Color.WHITE)
		draw_circle(p, r * 0.68, Color("#2277dd"))
		draw_circle(p, r * 0.40, Color.WHITE)
		draw_circle(p, r * 0.20, Color("#e63946"))
		draw_circle(p + Vector2(-r * 0.3, -r * 0.35), r * 0.16, Color(1, 1, 1, 0.55))

func game_draw() -> void:
	# range backdrop: lane stripes + distance rings
	for i in 6:
		var x: float = W * float(i) / 6.0
		draw_rect(Rect2(x, 0, W / 12.0, H), Color(1, 1, 1, 0.03))
	draw_circle(Vector2(W / 2.0, H * 0.58), H * 0.42, Color(1, 1, 1, 0.04))
	draw_arc(Vector2(W / 2.0, H * 0.58), H * 0.42, 0, TAU, 64, Color(col("accent"), 0.22), 3.0 * S)
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	# time + goal bars under hud
	var bar_x: float = margin()
	var bar_w: float = W - 2.0 * margin()
	var ty: float = top_y() + 68.0 * S
	rr(Rect2(bar_x, ty, bar_w, 20.0 * S), Color(0, 0, 0, 0.4), 10.0 * S)
	var tfrac: float = clampf(time_left / round_time(), 0.0, 1.0)
	rr(Rect2(bar_x, ty, bar_w * tfrac, 20.0 * S), Color("#f87171") if time_left < 6.0 else col("accent"), 10.0 * S)
	text_center(str(int(ceil(time_left))) + "s", Vector2(W / 2.0, ty + 10.0 * S), 19.0 * S, Color.WHITE, 120.0 * S)
	var gy: float = ty + 28.0 * S
	rr(Rect2(bar_x, gy, bar_w, 14.0 * S), Color(0, 0, 0, 0.4), 7.0 * S)
	var gfrac: float = clampf(float(score) / float(pass_score()), 0.0, 1.0)
	rr(Rect2(bar_x, gy, bar_w * gfrac, 14.0 * S), col("accent2"), 7.0 * S)
	text_left("GOAL " + str(pass_score()), Vector2(bar_x, gy + 26.0 * S), 19.0 * S, Color(1, 1, 1, 0.8))
	# stats chips right of centre (clear of pause button)
	chip(Rect2(W - margin() - 500.0 * S, top_y(), 196.0 * S, 54.0 * S), "COMBO x" + str(combo), 25.0)
	chip(Rect2(W - margin() - 292.0 * S, top_y(), 214.0 * S, 54.0 * S), "ACC " + str(_accuracy()) + "%", 25.0)
	for t in targets:
		_draw_target(t)
	# hit flash
	if flash_t > 0.0:
		draw_arc(flash_pos, 46.0 * S * (1.2 - flash_t), 0, TAU, 32,
			Color(col("accent2") if flash_good else Color("#f87171"), clampf(flash_t / 0.18, 0.0, 1.0)), 5.0 * S)
	# crosshair
	var ch: Color = Color(col("accent"), 0.85)
	draw_arc(crosshair, 26.0 * S, 0, TAU, 32, ch, 3.0 * S)
	for a in [0.0, PI / 2.0, PI, PI * 1.5]:
		var dir := Vector2(cos(a), sin(a))
		draw_line(crosshair + dir * 14.0 * S, crosshair + dir * 38.0 * S, ch, 3.0 * S)
	draw_circle(crosshair, 3.5 * S, ch)
	if combo >= 5:
		text_center("COMBO x" + str(combo) + "!", Vector2(W / 2.0, H - 36.0 * S), 34.0 * S, col("accent2"), 400.0 * S)
