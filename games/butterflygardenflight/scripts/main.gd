extends "res://scripts/framework.gd"
# Butterfly Garden Flight — swipe-gust drift physics, nectar, sweeping nets.

var player := Vector2.ZERO
var vel := Vector2.ZERO
var nectar: Array = [] # {p, t, ph}
var spawn_t: float = 0.0
var hearts: int = 3
var invuln: float = 0.0
var quota: int = 13
var got: int = 0
var timer: float = 72.0
var flap_t: float = 0.0
var gust_t: float = 0.0
var thermals: Array = [] # x positions (float)
# net state machine: 0 idle, 1 warning, 2 sweeping, 3 retracting
var net_state: int = 0
var net_t: float = 0.0
var net_side: float = 1.0 # +1 enters from right, -1 from left
var net_y: float = 0.0
var net_x: float = 0.0

const FLOWER_COLS: Array = ["#ff6b9d", "#ffd166", "#b388ff", "#ff8a65", "#4db6e2", "#f48fb1"]

func config() -> Dictionary:
	return {
		"title": "Butterfly Garden Flight",
		"tagline": "Ride the breeze, sip the nectar, slip the nets!",
		"howto": "Your butterfly drifts and slowly sinks. SWIPE to send a gust that carries it, TAP to flap upward, and ride the shimmering thermals to climb for free.\n\nGather golden nectar drops to fill the quota before time runs out. Collector nets sweep in from either side — a red warning stripe shows where. Slip above or below the net!",
		"seed": 19292, "sfx_base": 659.0,
		"music_notes": [659.3, 784.0, 880.0, 784.0, 1046.5, 880.0, 784.0, 659.3],
		"palette": {"bg_top": Color("#7b6fd6"), "bg_bottom": Color("#ffd9ec"), "accent": Color("#ff7bac"), "accent2": Color("#ffd166"), "panel": Color("#5b4391")},
		"over_demo": "Netted on level 2! Watch the red stripe and gust away early.",
	}

func _field_top() -> float:
	return top_y() + 128.0 * S

func _ground_y() -> float:
	return bottom_y() - 92.0 * S

func game_start() -> void:
	hearts = 3
	invuln = 0.0
	got = 0
	quota = mini(10 + level * 3, 25)
	timer = maxf(52.0, 76.0 - float(level) * 3.0)
	player = Vector2(W * 0.5, H * 0.45)
	vel = Vector2(60.0, 0) * S
	nectar.clear()
	spawn_t = 0.4
	for i in 4:
		_spawn_nectar()
	thermals = [W * 0.26, W * 0.74]
	net_state = 0
	net_t = maxf(2.2, 4.6 - float(level) * 0.45)
	net_side = 1.0
	net_y = H * 0.45
	net_x = W + 200.0 * S
	set_hint("Swipe for a gust • Tap to flap • Dodge the nets!")

func _spawn_nectar() -> void:
	if nectar.size() >= 7:
		return
	nectar.append({
		"p": Vector2(rng.randf_range(0.12, 0.88) * W, rng.randf_range(0.26, 0.72) * H),
		"t": 0.0, "ph": rng.randf_range(0.0, TAU),
	})

func game_press(_pos: Vector2) -> void:
	# tap = flap
	vel.y = minf(vel.y, -270.0 * S)
	flap_t = 0.0
	play_sfx("bounce", 1.25)
	burst(player + Vector2(0, 26.0 * S), Color(1, 0.75, 0.9, 0.7), 5, 110.0)

func game_drag(_pos: Vector2, rel: Vector2) -> void:
	# swipe = gust impulse in the swipe direction
	vel += rel * 3.4
	vel.x = clampf(vel.x, -620.0 * S, 620.0 * S)
	vel.y = clampf(vel.y, -560.0 * S, 560.0 * S)
	gust_t = 0.35

func _caught() -> void:
	hearts -= 1
	invuln = 2.2
	add_shake(8.0)
	play_sfx("hit")
	burst(player, Color(1, 1, 1, 0.9), 20, 250.0)
	if hearts <= 0:
		finish_game(false, "Caught in the net! You sipped " + str(got) + " of " + str(quota) + " nectar drops.")
	else:
		floater(player + Vector2(0, -58.0 * S), "NETTED! ♥ " + str(hearts), Color("#ff5252"))
		player = Vector2(W * 0.5, H * 0.4)
		vel = Vector2.ZERO
		net_state = 0
		net_t = 3.2

func game_update(delta: float) -> void:
	invuln = maxf(0.0, invuln - delta)
	flap_t += delta * (16.0 if vel.y < -60.0 * S else 9.0)
	gust_t = maxf(0.0, gust_t - delta)
	timer -= delta
	if timer <= 0.0:
		timer = 0.0
		finish_game(false, "Dusk fell with " + str(got) + " of " + str(quota) + " nectar drops sipped.")
		return
	# ambient breeze + gentle sink + air drag (drift physics)
	var breeze: float = sin(time * 0.55) * (36.0 + float(level) * 9.0) * S
	vel.x = move_toward(vel.x, breeze, 150.0 * S * delta)
	vel.y = move_toward(vel.y, 78.0 * S, 330.0 * S * delta)
	# thermals lift
	for tx in thermals:
		if absf(player.x - float(tx)) < 74.0 * S and player.y > _field_top():
			vel.y = move_toward(vel.y, -215.0 * S, 620.0 * S * delta)
			if rng.randf() < delta * 7.0:
				burst(player + Vector2(rng.randf_range(-46.0, 46.0), 44.0) * S, Color(1, 1, 1, 0.55), 1, 60.0)
	# keyboard fallback
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		vel.x -= 900.0 * S * delta
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		vel.x += 900.0 * S * delta
	if Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_UP):
		vel.y = move_toward(vel.y, -280.0 * S, 1400.0 * S * delta)
	player += vel * delta
	if player.x < 52.0 * S:
		player.x = 52.0 * S
		vel.x = absf(vel.x) * 0.55
	elif player.x > W - 52.0 * S:
		player.x = W - 52.0 * S
		vel.x = -absf(vel.x) * 0.55
	if player.y < _field_top() + 36.0 * S:
		player.y = _field_top() + 36.0 * S
		vel.y = maxf(vel.y, 0.0)
	elif player.y > _ground_y() - 30.0 * S:
		player.y = _ground_y() - 30.0 * S
		vel.y = minf(vel.y, -120.0 * S)
	# nectar
	spawn_t -= delta
	if spawn_t <= 0.0:
		spawn_t = 1.15
		_spawn_nectar()
	for i in range(nectar.size() - 1, -1, -1):
		var nd: Dictionary = nectar[i]
		nd["t"] = float(nd["t"]) + delta
		var np: Vector2 = Vector2(nd["p"]) + Vector2(sin(time * 1.6 + float(nd["ph"])) * 12.0 * S, cos(time * 2.1 + float(nd["ph"])) * 9.0 * S) * delta
		nd["p"] = np
		if float(nd["t"]) > 10.0:
			nectar.remove_at(i)
		elif player.distance_to(np) < 58.0 * S:
			nectar.remove_at(i)
			got += 1
			add_score(40)
			play_sfx("coin", 1.05)
			burst(np, Color("#ffd166"), 15, 200.0)
			floater(np + Vector2(0, -44.0 * S), "NECTAR +40", Color("#ffe9a3"))
			if got >= quota:
				var bonus: int = hearts * 50 + int(timer) * 2
				add_score(bonus)
				finish_game(true, "Garden " + str(level) + " quota sipped! +" + str(bonus) + " bonus. The nets get quicker...", "Sweet Flight!")
				return
	# net state machine
	net_t -= delta
	var sweep_speed: float = (300.0 + float(level) * 42.0) * S
	match net_state:
		0:
			if net_t <= 0.0:
				net_state = 1
				net_t = 1.05
				net_side = -net_side if rng.randf() < 0.75 else net_side
				net_y = clampf(player.y + rng.randf_range(-150.0, 150.0) * S, _field_top() + 90.0 * S, _ground_y() - 90.0 * S)
				play_sfx("click", 0.7)
		1:
			net_x = W + 170.0 * S if net_side > 0.0 else -170.0 * S
			if net_t <= 0.0:
				net_state = 2
				play_sfx("shoot", 0.8)
		2:
			net_x -= net_side * sweep_speed * delta
			if invuln <= 0.0 and player.distance_to(Vector2(net_x, net_y)) < 82.0 * S:
				_caught()
				return
			if (net_side > 0.0 and net_x < -190.0 * S) or (net_side < 0.0 and net_x > W + 190.0 * S):
				net_state = 0
				net_t = maxf(1.7, 4.2 - float(level) * 0.42)
		3:
			net_state = 0
			net_t = 3.0

func setup_demo() -> void:
	level = 2
	game_start()
	score = 520
	got = 9
	timer = 44.0
	invuln = 8.0
	player = Vector2(W * 0.42, H * 0.46)
	vel = Vector2(240.0, -130.0) * S
	net_state = 2
	net_side = 1.0
	net_x = W * 0.8
	net_y = H * 0.58

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#c9b8f5"))
	draw_circle(c + Vector2(-r * 0.6, r * 0.85), r * 0.52, Color("#8fce6a"))
	draw_circle(c + Vector2(r * 0.62, r * 0.88), r * 0.48, Color("#7cb85c"))
	for i in 3:
		_draw_flower(Vector2(c.x + (float(i) - 1.0) * r * 0.58, c.y + r * 0.68), r * 0.2, Color(FLOWER_COLS[i * 2]))
	_draw_butterfly(c + Vector2(-r * 0.12, -r * 0.28), r * 0.62)
	_draw_drop(c + Vector2(r * 0.62, -r * 0.62), r * 0.2)
	_draw_drop(c + Vector2(-r * 0.72, -r * 0.5), r * 0.15)

func _draw_flower(p: Vector2, r: float, petal: Color) -> void:
	for i in 5:
		var a: float = float(i) * TAU / 5.0 - PI / 2.0
		draw_circle(p + Vector2(cos(a), sin(a)) * r * 0.72, r * 0.55, petal)
	draw_circle(p, r * 0.45, Color("#fff3d6"))

func _draw_drop(p: Vector2, r: float) -> void:
	draw_circle(p, r * 1.7, Color(1, 0.82, 0.4, 0.25))
	draw_colored_polygon(PackedVector2Array([
		p + Vector2(0, -r * 1.35), p + Vector2(-r * 0.82, r * 0.35), p + Vector2(r * 0.82, r * 0.35)]), Color("#ffd166"))
	draw_circle(p + Vector2(0, r * 0.35), r * 0.82, Color("#ffd166"))
	draw_circle(p + Vector2(-r * 0.28, r * 0.3), r * 0.3, Color(1, 1, 1, 0.85))

func _draw_butterfly(p: Vector2, r: float) -> void:
	var spread: float = 0.45 + 0.55 * absf(sin(flap_t))
	var tilt: float = clampf(vel.x / 1600.0, -0.35, 0.35)
	for sgn in [-1.0, 1.0]:
		var wing_c: Vector2 = p + Vector2(sgn * r * 0.62 * spread, -r * 0.3 + tilt * r * sgn)
		var pts := PackedVector2Array()
		for i in 17:
			var a: float = float(i) / 16.0 * TAU
			pts.append(wing_c + Vector2(cos(a) * r * 0.66 * spread, sin(a) * r * 0.52))
		draw_colored_polygon(pts, Color("#ff7bac"))
		var pts2 := PackedVector2Array()
		for i in 17:
			var a2: float = float(i) / 16.0 * TAU
			pts2.append(wing_c + Vector2(cos(a2) * r * 0.42 * spread, sin(a2) * r * 0.32))
		draw_colored_polygon(pts2, Color("#ffb3cd"))
		var low_c: Vector2 = p + Vector2(sgn * r * 0.46 * spread, r * 0.34)
		var pts3 := PackedVector2Array()
		for i in 17:
			var a3: float = float(i) / 16.0 * TAU
			pts3.append(low_c + Vector2(cos(a3) * r * 0.48 * spread, sin(a3) * r * 0.4))
		draw_colored_polygon(pts3, Color("#b388ff"))
		draw_circle(wing_c + Vector2(sgn * r * 0.2, -r * 0.12), r * 0.13, Color.WHITE)
		draw_circle(low_c, r * 0.1, Color.WHITE)
	draw_line(p + Vector2(0, -r * 0.42), p + Vector2(0, r * 0.52), Color("#5d3a6e"), r * 0.3)
	draw_circle(p + Vector2(0, -r * 0.56), r * 0.27, Color("#5d3a6e"))
	for sgn in [-1.0, 1.0]:
		var tip: Vector2 = p + Vector2(sgn * r * 0.52, -r * 1.02)
		draw_line(p + Vector2(sgn * r * 0.08, -r * 0.74), tip, Color("#5d3a6e"), r * 0.07)
		draw_circle(tip, r * 0.11, Color("#ffd166"))
		draw_circle(p + Vector2(sgn * r * 0.11, -r * 0.6), r * 0.07, Color.WHITE)
	draw_arc(p + Vector2(0, -r * 0.5), r * 0.15, 0.3, 2.8, 12, Color.WHITE, r * 0.06)

func game_draw() -> void:
	# dawn sun + hills + flower beds
	draw_circle(Vector2(W * 0.14, _field_top() - 4.0 * S), 46.0 * S, Color(1, 0.9, 0.65, 0.4))
	draw_circle(Vector2(W * 0.14, _field_top() - 4.0 * S), 33.0 * S, Color("#ffe9a3"))
	draw_circle(Vector2(W * 0.05, H + 70.0 * S), W * 0.6, Color("#7cb85c"))
	draw_circle(Vector2(W * 0.98, H + 100.0 * S), W * 0.58, Color("#8fce6a"))
	# thermals (shimmering rising columns)
	for tx in thermals:
		var fx: float = float(tx)
		rr(Rect2(fx - 66.0 * S, _field_top() + 20.0 * S, 132.0 * S, _ground_y() - _field_top() - 20.0 * S),
			Color(1, 1, 1, 0.1), 60.0 * S)
		for k in 5:
			var yy: float = _ground_y() - fmod(time * 130.0 * S + float(k) * 170.0 * S, _ground_y() - _field_top() - 60.0 * S)
			draw_arc(Vector2(fx, yy), 34.0 * S, PI * 1.12, PI * 1.88, 16, Color(1, 1, 1, 0.55), 4.0 * S)
		text_center("THERMAL", Vector2(fx, _ground_y() + 34.0 * S), 20.0 * S, Color(1, 1, 1, 0.85), 170.0 * S)
	# flower bed rows
	var fr := RandomNumberGenerator.new()
	fr.seed = 4242
	for i in 15:
		var fx2: float = (float(i) + 0.5) / 15.0 * W + fr.randf_range(-12.0, 12.0) * S
		var fy: float = _ground_y() + fr.randf_range(6.0, 52.0) * S
		draw_line(Vector2(fx2, H - 14.0 * S), Vector2(fx2, fy), Color("#43a047"), 5.0 * S)
		_draw_flower(Vector2(fx2, fy), fr.randf_range(17.0, 25.0) * S, Color(FLOWER_COLS[i % FLOWER_COLS.size()]))
	# drifting petals
	for i in 12:
		var px: float = fmod(float(i) * 173.0 * S + time * 42.0 * S, W + 80.0 * S) - 40.0 * S
		var py: float = _field_top() + 60.0 * S + fmod(float(i) * 211.0 * S + time * 30.0 * S, H * 0.55)
		draw_circle(Vector2(px, py), 6.0 * S, Color(1, 0.72, 0.85, 0.65))
	# nectar drops (fade near expiry)
	for nd in nectar:
		var np: Vector2 = nd["p"]
		var blink: bool = float(nd["t"]) < 8.0 or fmod(time * 6.0, 1.0) < 0.65
		if blink:
			_draw_drop(np + Vector2(0, sin(time * 2.4 + float(nd["ph"])) * 7.0 * S), 21.0 * S)
	# net warning stripe
	if net_state == 1:
		var flash: float = 0.35 + 0.3 * absf(sin(time * 9.0))
		rr(Rect2(0, net_y - 88.0 * S, W, 176.0 * S), Color(1, 0.25, 0.25, flash * 0.4), 0.0)
		var arrow_x: float = W - 64.0 * S if net_side > 0.0 else 64.0 * S
		text_center("◀ NET!" if net_side > 0.0 else "NET! ▶", Vector2(arrow_x, net_y), 30.0 * S, Color.WHITE, 170.0 * S)
	# sweeping net on its pole
	if net_state == 2:
		var np2 := Vector2(net_x, net_y)
		var pole_end := Vector2(W + 60.0 * S if net_side > 0.0 else -60.0 * S, net_y + 150.0 * S)
		draw_line(np2, pole_end, Color("#8a5a2b"), 11.0 * S)
		draw_circle(np2, 92.0 * S, Color(1, 1, 1, 0.14))
		for k in range(-3, 4):
			var off: float = float(k) * 26.0 * S
			var half: float = sqrt(maxf(0.0, 92.0 * 92.0 - pow(float(k) * 26.0, 2.0))) * S
			draw_line(np2 + Vector2(off, -half), np2 + Vector2(off, half), Color(1, 1, 1, 0.45), 3.0 * S)
			draw_line(np2 + Vector2(-half, off), np2 + Vector2(half, off), Color(1, 1, 1, 0.45), 3.0 * S)
		draw_arc(np2, 92.0 * S, 0, TAU, 44, Color("#eceff1"), 8.0 * S)
	# gust streaks
	if gust_t > 0.0:
		for k in 4:
			var gp: Vector2 = player - vel.normalized() * (70.0 + float(k) * 34.0) * S + Vector2(0, (float(k) - 1.5) * 26.0 * S)
			draw_line(gp, gp - vel.normalized() * 44.0 * S, Color(1, 1, 1, gust_t * 1.8), 5.0 * S)
	if invuln <= 0.0 or fmod(time * 9.0, 1.0) < 0.65:
		_draw_butterfly(player, 52.0 * S)
	hud("SCORE  " + str(score))
	var hearts_str: String = ""
	for i in maxi(hearts, 0):
		hearts_str += "♥ "
	chip(Rect2(margin(), top_y() + 66.0 * S, 330.0 * S, 50.0 * S),
		hearts_str + " NECTAR " + str(got) + "/" + str(quota) + "  LV " + str(level), 23.0)
	chip(Rect2(W - margin() - 168.0 * S, top_y() + 66.0 * S, 168.0 * S, 50.0 * S),
		"◷ " + str(int(ceil(timer))) + "s", 25.0)
