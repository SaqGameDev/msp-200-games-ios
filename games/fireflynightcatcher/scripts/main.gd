extends "res://scripts/framework.gd"
# Firefly Night Catcher — drag the jar, catch colours in pattern order.

var jar := Vector2.ZERO
var jar_target := Vector2.ZERO
var has_target: bool = false
var flies: Array = [] # {p, v, col, ph, cool}
var pattern: Array = [] # colour indices
var pat_idx: int = 0
var patterns_done: int = 0
var patterns_needed: int = 3
var timer: float = 80.0
var jar_lights: Array = [] # colour indices caught this pattern

const COLS: Array = ["#ffe66d", "#7bf1d3", "#ff8fab", "#8ecae6"]
const COL_NAMES: Array = ["GOLD", "MINT", "PINK", "BLUE"]

func config() -> Dictionary:
	return {
		"title": "Firefly Night Catcher",
		"tagline": "Catch the colours in order, light up the night!",
		"howto": "A glowing pattern of coloured fireflies is shown at the top. Drag to move your jar and catch them in exactly that order — the next colour you need pulses with a white ring.\n\nCatching the wrong colour startles the swarm and burns 4 seconds. Finish three patterns before the night timer ends. Patterns grow longer every level!",
		"seed": 19393, "sfx_base": 523.0,
		"music_notes": [523.3, 659.3, 784.0, 659.3, 587.3, 659.3, 523.3, 440.0],
		"palette": {"bg_top": Color("#101736"), "bg_bottom": Color("#1d2a5e"), "accent": Color("#ffe66d"), "accent2": Color("#7bf1d3"), "panel": Color("#1a2450")},
		"over_demo": "Dawn broke on pattern 2! Follow the pulsing ring, not the nearest glow.",
	}

func _field_top() -> float:
	return top_y() + 196.0 * S

func _ground_y() -> float:
	return bottom_y() - 70.0 * S

func _make_pattern() -> void:
	pattern.clear()
	var length: int = mini(4 + level, 9)
	var last: int = -1
	for i in length:
		var c: int = rng.randi_range(0, 3)
		while c == last:
			c = rng.randi_range(0, 3)
		pattern.append(c)
		last = c
	pat_idx = 0
	jar_lights.clear()

func _spawn_fly(col_idx: int) -> void:
	var a: float = rng.randf_range(0.0, TAU)
	var speed: float = rng.randf_range(46.0, 78.0 + float(level) * 9.0) * S
	flies.append({
		"p": Vector2(rng.randf_range(0.1, 0.9) * W, rng.randf_range(_field_top() + 50.0 * S, _ground_y() - 130.0 * S)),
		"v": Vector2(cos(a), sin(a)) * speed,
		"col": col_idx, "ph": rng.randf_range(0.0, TAU), "cool": 0.0,
	})

func game_start() -> void:
	patterns_done = 0
	patterns_needed = 3
	timer = maxf(58.0, 86.0 - float(level) * 4.0)
	jar = Vector2(W * 0.5, H * 0.72)
	jar_target = jar
	has_target = false
	_make_pattern()
	flies.clear()
	# balanced swarm: at least two of every colour
	var deck: Array = [0, 0, 1, 1, 2, 2, 3, 3, 0, 1, 2, 3]
	deck.shuffle()
	for c in deck:
		_spawn_fly(int(c))
	set_hint("Drag the jar • Catch the pulsing colour first!")

func game_press(pos: Vector2) -> void:
	jar_target = pos + Vector2(0, -120.0 * S)
	has_target = true

func game_drag(pos: Vector2, _rel: Vector2) -> void:
	jar_target = pos + Vector2(0, -120.0 * S)
	has_target = true

func game_release(_pos: Vector2) -> void:
	has_target = false

func _needed() -> int:
	return int(pattern[pat_idx]) if pat_idx < pattern.size() else -1

func _respawn_after_catch() -> void:
	# guarantee the next needed colour is always on screen
	var need: int = _needed()
	var have: int = 0
	for f in flies:
		if int(f["col"]) == need:
			have += 1
	_spawn_fly(need if have == 0 else rng.randi_range(0, 3))

func game_update(delta: float) -> void:
	timer -= delta
	if timer <= 0.0:
		timer = 0.0
		finish_game(false, "Dawn broke! You finished " + str(patterns_done) + " of " + str(patterns_needed) + " patterns.")
		return
	# jar glides toward finger (offset above it so you can see it)
	var goal: Vector2 = jar_target if has_target else jar
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		goal.x -= 420.0 * S * delta * 4.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		goal.x += 420.0 * S * delta * 4.0
	if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W):
		goal.y -= 420.0 * S * delta * 4.0
	if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S):
		goal.y += 420.0 * S * delta * 4.0
	jar = jar.move_toward(goal, 1150.0 * S * delta)
	jar.x = clampf(jar.x, 70.0 * S, W - 70.0 * S)
	jar.y = clampf(jar.y, _field_top() + 60.0 * S, _ground_y() - 56.0 * S)
	jar_target = jar if not has_target else jar_target
	# fireflies wander and bounce inside the field
	for i in range(flies.size() - 1, -1, -1):
		var f: Dictionary = flies[i]
		f["cool"] = maxf(0.0, float(f["cool"]) - delta)
		var v: Vector2 = f["v"]
		v += Vector2(sin(time * 1.7 + float(f["ph"])), cos(time * 1.3 + float(f["ph"]) * 1.7)) * 60.0 * S * delta
		var max_sp: float = (96.0 + float(level) * 12.0) * S
		if v.length() > max_sp:
			v = v.normalized() * max_sp
		var p: Vector2 = Vector2(f["p"]) + v * delta
		if p.x < 46.0 * S or p.x > W - 46.0 * S:
			v.x = -v.x
			p.x = clampf(p.x, 46.0 * S, W - 46.0 * S)
		if p.y < _field_top() + 36.0 * S or p.y > _ground_y() - 90.0 * S:
			v.y = -v.y
			p.y = clampf(p.y, _field_top() + 36.0 * S, _ground_y() - 90.0 * S)
		f["v"] = v
		f["p"] = p
		# jar mouth catch check
		if p.distance_to(jar + Vector2(0, -18.0 * S)) < 66.0 * S and float(f["cool"]) <= 0.0:
			if int(f["col"]) == _needed():
				var caught_col: int = int(f["col"])
				flies.remove_at(i)
				jar_lights.append(caught_col)
				pat_idx += 1
				add_score(60)
				play_sfx("coin", 0.9 + float(pat_idx) * 0.07)
				burst(p, Color(COLS[caught_col]), 16, 200.0)
				floater(jar + Vector2(0, -104.0 * S), COL_NAMES[caught_col] + " +60", Color(COLS[caught_col]))
				if pat_idx >= pattern.size():
					patterns_done += 1
					add_score(150)
					play_sfx("match")
					burst(jar + Vector2(0, -60.0 * S), col("accent"), 30, 320.0)
					if patterns_done >= patterns_needed:
						var bonus: int = int(timer) * 2
						add_score(bonus)
						finish_game(true, "Three patterns lit on night " + str(level) + "! +" + str(bonus) + " dawn bonus. Every firefly is released.", "Night Aglow!")
						return
					floater(jar + Vector2(0, -140.0 * S), "PATTERN DONE +150!", Color.WHITE)
					_make_pattern()
				_respawn_after_catch()
			else:
				f["cool"] = 1.4
				f["v"] = (p - jar).normalized() * 300.0 * S
				timer = maxf(0.0, timer - 4.0)
				add_shake(5.0)
				play_sfx("hit", 1.3)
				floater(jar + Vector2(0, -104.0 * S), "WRONG COLOUR! -4s", Color("#ff8fab"))

func setup_demo() -> void:
	level = 2
	game_start()
	score = 570
	timer = 52.0
	patterns_done = 1
	pat_idx = 2
	jar_lights = [int(pattern[0]), int(pattern[1])]
	jar = Vector2(W * 0.44, H * 0.62)
	jar_target = jar
	# park a needed firefly just above the jar mouth
	for f in flies:
		if int(f["col"]) == _needed():
			f["p"] = jar + Vector2(90.0, -150.0) * S
			break

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#16204a"))
	draw_circle(c + Vector2(r * 0.66, -r * 0.68), r * 0.24, Color("#ffe9a3"))
	draw_circle(c + Vector2(r * 0.78, -r * 0.76), r * 0.2, Color("#16204a"))
	for i in 4:
		draw_circle(c + Vector2((float(i) - 1.5) * r * 0.42, -r * 0.8), r * 0.11, Color(COLS[i]))
	_draw_jar(c + Vector2(0, r * 0.3), r * 0.58, [0, 1, 2])
	_draw_fly(c + Vector2(-r * 0.7, -r * 0.3), r * 0.2, 1, true)
	_draw_fly(c + Vector2(r * 0.72, -r * 0.18), r * 0.18, 2, false)

func _draw_fly(p: Vector2, r: float, col_idx: int, needed: bool) -> void:
	var c: Color = Color(COLS[col_idx])
	var glow: float = 0.75 + 0.25 * sin(time * 4.0 + p.x * 0.05)
	draw_circle(p, r * 2.1 * glow, Color(c, 0.2))
	draw_circle(p, r * 1.35 * glow, Color(c, 0.28))
	if needed:
		draw_arc(p, r * (1.85 + 0.22 * sin(time * 5.0)), 0, TAU, 32, Color.WHITE, 3.5 * S)
	# wings
	var flap: float = 0.6 + 0.4 * absf(sin(time * 18.0 + p.y * 0.08))
	draw_circle(p + Vector2(-r * 0.55, -r * 0.55), r * 0.52 * flap, Color(1, 1, 1, 0.55))
	draw_circle(p + Vector2(r * 0.55, -r * 0.55), r * 0.52 * flap, Color(1, 1, 1, 0.55))
	draw_circle(p, r * 0.72, Color("#3a3a4a"))
	draw_circle(p + Vector2(0, r * 0.34), r * 0.52, c)
	draw_circle(p + Vector2(-r * 0.24, -r * 0.3), r * 0.13, Color.WHITE)
	draw_circle(p + Vector2(r * 0.24, -r * 0.3), r * 0.13, Color.WHITE)
	draw_circle(p + Vector2(-r * 0.24, -r * 0.28), r * 0.07, Color("#14142a"))
	draw_circle(p + Vector2(r * 0.24, -r * 0.28), r * 0.07, Color("#14142a"))

func _draw_jar(p: Vector2, r: float, lights: Array) -> void:
	draw_circle(p, r * 1.5, Color(1, 0.9, 0.45, 0.13))
	var body := Rect2(p - Vector2(r * 0.82, r * 0.92), Vector2(r * 1.64, r * 1.95))
	rr(body, Color(0.75, 0.88, 1.0, 0.16), r * 0.3, Color(0.88, 0.95, 1.0, 0.95), 4)
	# caught lights bobbing inside
	for i in lights.size():
		var lp: Vector2 = p + Vector2(
			sin(float(i) * 2.4 + time * 1.6) * r * 0.42,
			r * 0.62 - float(i % 3) * r * 0.42 + cos(time * 2.0 + float(i)) * r * 0.08)
		var c: Color = Color(COLS[int(lights[i])])
		draw_circle(lp, r * 0.3, Color(c, 0.35))
		draw_circle(lp, r * 0.17, c)
	# glass shine + lid
	draw_line(p + Vector2(-r * 0.52, -r * 0.62), p + Vector2(-r * 0.52, r * 0.6), Color(1, 1, 1, 0.5), r * 0.11)
	rr(Rect2(p - Vector2(r * 0.9, r * 1.28), Vector2(r * 1.8, r * 0.42)), Color("#c98a4b"), r * 0.14, Color("#8a5a2b"), 3)
	for i in 4:
		draw_circle(p + Vector2((float(i) - 1.5) * r * 0.4, -r * 1.07), r * 0.07, Color("#6d4c2f"))
	draw_arc(p + Vector2(0, -r * 1.24), r * 0.52, PI, TAU, 24, Color("#d9b878"), r * 0.09)

func game_draw() -> void:
	# moon, tree silhouettes, grassy hill
	draw_circle(Vector2(W * 0.86, _field_top() - 66.0 * S), 52.0 * S, Color(1, 0.92, 0.65, 0.22))
	draw_circle(Vector2(W * 0.86, _field_top() - 66.0 * S), 38.0 * S, Color("#ffe9a3"))
	draw_circle(Vector2(W * 0.86 + 22.0 * S, _field_top() - 80.0 * S), 32.0 * S, col("bg_top"))
	for tx in [0.06, 0.94]:
		var base := Vector2(W * tx, _ground_y() + 40.0 * S)
		draw_line(base, base + Vector2(0, -190.0 * S), Color("#0d1f18"), 20.0 * S)
		draw_circle(base + Vector2(0, -240.0 * S), 78.0 * S, Color("#12291f"))
		draw_circle(base + Vector2(-52.0 * S, -190.0 * S), 54.0 * S, Color("#12291f"))
		draw_circle(base + Vector2(52.0 * S, -190.0 * S), 54.0 * S, Color("#16301f"))
	draw_circle(Vector2(W * 0.5, H + 180.0 * S), W * 0.85, Color("#1d3a2e"))
	var gr := RandomNumberGenerator.new()
	gr.seed = 31337
	for i in 40:
		var gx: float = gr.randf() * W
		var gy: float = H - gr.randf_range(6.0, 76.0) * S
		draw_line(Vector2(gx, gy), Vector2(gx + sin(time * 1.6 + gx * 0.04) * 6.0 * S, gy - 34.0 * S), Color("#2e6b4f"), 4.0 * S)
	# fireflies (needed colour ringed)
	for f in flies:
		_draw_fly(Vector2(f["p"]), 24.0 * S, int(f["col"]), int(f["col"]) == _needed())
	# jar
	_draw_jar(jar, 62.0 * S, jar_lights)
	hud("SCORE  " + str(score))
	chip(Rect2(margin(), top_y() + 66.0 * S, 330.0 * S, 50.0 * S),
		"PATTERNS " + str(patterns_done) + "/" + str(patterns_needed) + "  LV " + str(level), 23.0)
	chip(Rect2(W - margin() - 168.0 * S, top_y() + 66.0 * S, 168.0 * S, 50.0 * S),
		"☾ " + str(int(ceil(timer))) + "s", 25.0)
	# pattern panel: dots with ticks for caught, ring on current
	var n: int = pattern.size()
	var dot_gap: float = 62.0 * S
	var panel_w: float = float(n) * dot_gap + 36.0 * S
	var panel_rect := Rect2(W * 0.5 - panel_w / 2.0, top_y() + 128.0 * S, panel_w, 62.0 * S)
	rr(panel_rect, Color(0, 0, 0, 0.42), 31.0 * S, Color(1, 1, 1, 0.3), 2)
	for i in n:
		var dp: Vector2 = Vector2(panel_rect.position.x + 18.0 * S + dot_gap * (float(i) + 0.5), panel_rect.get_center().y)
		var c: Color = Color(COLS[int(pattern[i])])
		if i < pat_idx:
			draw_circle(dp, 19.0 * S, Color(c, 0.45))
			text_center("✓", dp, 30.0 * S, Color.WHITE, 60.0 * S)
		elif i == pat_idx:
			draw_circle(dp, 24.0 * S, Color(c, 0.35))
			draw_circle(dp, 18.0 * S, c)
			draw_arc(dp, 27.0 * S + sin(time * 5.0) * 3.0 * S, 0, TAU, 28, Color.WHITE, 3.5 * S)
		else:
			draw_circle(dp, 18.0 * S, c)
	text_center("CATCH IN ORDER", Vector2(W * 0.5, top_y() + 128.0 * S - 16.0 * S), 20.0 * S, Color(1, 1, 1, 0.8), 320.0 * S)
