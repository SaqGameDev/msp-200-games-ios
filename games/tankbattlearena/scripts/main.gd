extends "res://scripts/framework.gd"
# Tank Battle Arena — drive with left stick, aim/fire right side, ricochet shells.

var player := Vector2.ZERO
var hull_angle: float = 0.0
var turret_angle: float = 0.0
var player_hp: float = 100.0
var enemies: Array = [] # {p, hp, maxhp, angle, turret, t, fire, wp}
var shells: Array = [] # {p, v, friendly, bounces}
var mines: Array = [] # {p, armed}
var walls: Array = [] # Rect2
var arena: int = 1
var fire_cd: float = 0.0
var invuln: float = 0.0
var left_origin := Vector2.ZERO
var left_cur := Vector2.ZERO
var left_active: bool = false
var right_cur := Vector2.ZERO
var right_active: bool = false

func config() -> Dictionary:
	return {
		"title": "Tank Battle Arena",
		"tagline": "Drive, aim, and bounce shells around corners!",
		"howto": "Left thumb drives your tank. Touch and hold the right side to aim the turret and fire — shells ricochet once off walls, so bank shots around corners!\n\nEnemy tanks patrol, chase and shoot back. Watch for mines: they pop any tank that rolls close, friend or foe.\n\nClear 4 maze arenas to win. Each arena rearranges the walls and adds tougher tanks.",
		"seed": 16363, "sfx_base": 294.0,
		"music_notes": [196.0, 261.6, 196.0, 293.7, 220.0, 196.0],
		"palette": {"bg_top": Color("#263238"), "bg_bottom": Color("#37474f"), "accent": Color("#ffb300"), "accent2": Color("#69f0ae"), "panel": Color("#1c262b")},
		"over_demo": "Your tank was popped in arena 3. Bank shells off walls!",
	}

func _arena_rect() -> Rect2:
	return Rect2(36.0 * S, top_y() + 70.0 * S, W - 72.0 * S, H - top_y() - 150.0 * S)

func draw_emblem(c: Vector2, r: float) -> void:
	rr(Rect2(c + Vector2(-r * 1.0, -r * 0.95), Vector2(r * 0.28, r * 0.9)), Color("#78909c"), r * 0.05)
	rr(Rect2(c + Vector2(r * 0.72, -r * 0.1), Vector2(r * 0.28, r * 0.95)), Color("#78909c"), r * 0.05)
	_draw_tank(c + Vector2(-r * 0.15, r * 0.3), r * 0.62, -0.5, -0.9, Color("#43a047"))
	_draw_tank(c + Vector2(r * 0.55, -r * 0.62), r * 0.42, 2.6, 2.4, Color("#e53935"))
	draw_line(c + Vector2(-r * 0.15, r * 0.05), c + Vector2(-r * 0.72, -r * 0.55), Color("#ffd60a"), r * 0.07)
	draw_line(c + Vector2(-r * 0.72, -r * 0.55), c + Vector2(r * 0.3, -r * 0.72), Color("#ffd60a"), r * 0.07)
	draw_circle(c + Vector2(-r * 0.72, -r * 0.55), r * 0.09, Color.WHITE)

func _draw_tank(p: Vector2, r: float, hull: float, turret: float, body: Color) -> void:
	var fwd := Vector2(cos(hull), sin(hull))
	var side := Vector2(-fwd.y, fwd.x)
	# tracks
	for sgn in [-1.0, 1.0]:
		var tc: Vector2 = p + side * sgn * r * 0.72
		var pts := PackedVector2Array([
			tc + fwd * r * 1.0 - side * r * 0.26, tc + fwd * r * 1.0 + side * r * 0.26,
			tc - fwd * r * 1.0 + side * r * 0.26, tc - fwd * r * 1.0 - side * r * 0.26])
		draw_colored_polygon(pts, Color("#263238"))
		for i in 4:
			var wp: Vector2 = tc + fwd * r * (-0.66 + float(i) * 0.44)
			draw_circle(wp, r * 0.17, Color("#546e7a"))
	# hull
	var hull_pts := PackedVector2Array([
		p + fwd * r * 1.05, p + fwd * r * 0.55 + side * r * 0.78,
		p - fwd * r * 0.85 + side * r * 0.78, p - fwd * r * 1.0,
		p - fwd * r * 0.85 - side * r * 0.78, p + fwd * r * 0.55 - side * r * 0.78])
	draw_colored_polygon(hull_pts, body)
	draw_circle(p + fwd * r * 0.55, r * 0.16, body.lightened(0.35))
	# turret + barrel
	var tdir := Vector2(cos(turret), sin(turret))
	draw_line(p, p + tdir * r * 1.55, Color("#37474f"), r * 0.34)
	draw_line(p + tdir * r * 0.9, p + tdir * r * 1.62, Color("#263238"), r * 0.22)
	draw_circle(p, r * 0.58, body.darkened(0.12))
	draw_circle(p, r * 0.4, body.lightened(0.12))
	draw_circle(p - tdir * r * 0.12, r * 0.18, body.darkened(0.25))

func game_start() -> void:
	arena = 1
	player_hp = 100.0
	_setup_arena()
	set_hint("Left thumb drives • Hold right side to aim + fire")

func _setup_arena() -> void:
	var ar: Rect2 = _arena_rect()
	player = Vector2(ar.position.x + 130.0 * S, ar.position.y + ar.size.y / 2.0)
	hull_angle = 0.0
	turret_angle = 0.0
	enemies.clear()
	shells.clear()
	mines.clear()
	walls.clear()
	fire_cd = 0.0
	left_active = false
	right_active = false
	var cx: float = ar.position.x + ar.size.x / 2.0
	var cy: float = ar.position.y + ar.size.y / 2.0
	var layout: int = (arena - 1) % 4
	if layout == 0:
		walls.append(Rect2(cx - 26.0 * S, ar.position.y + 40.0 * S, 52.0 * S, ar.size.y * 0.34))
		walls.append(Rect2(cx - 26.0 * S, ar.position.y + ar.size.y * 0.62, 52.0 * S, ar.size.y * 0.34))
		walls.append(Rect2(ar.position.x + ar.size.x * 0.24, cy - 24.0 * S, 190.0 * S, 48.0 * S))
		walls.append(Rect2(ar.position.x + ar.size.x * 0.66, cy - 24.0 * S, 190.0 * S, 48.0 * S))
	elif layout == 1:
		walls.append(Rect2(ar.position.x + ar.size.x * 0.3, ar.position.y + 30.0 * S, 48.0 * S, ar.size.y * 0.55))
		walls.append(Rect2(ar.position.x + ar.size.x * 0.62, ar.position.y + ar.size.y * 0.42, 48.0 * S, ar.size.y * 0.55))
		walls.append(Rect2(cx - 150.0 * S, cy - 24.0 * S, 300.0 * S, 48.0 * S))
	elif layout == 2:
		for i in 4:
			var wx: float = ar.position.x + ar.size.x * (0.22 + 0.19 * float(i))
			var wy: float = ar.position.y + (50.0 if i % 2 == 0 else ar.size.y - 190.0) * S
			walls.append(Rect2(wx, wy, 48.0 * S, 140.0 * S))
		walls.append(Rect2(cx - 110.0 * S, cy - 55.0 * S, 220.0 * S, 110.0 * S))
	else:
		walls.append(Rect2(ar.position.x + 180.0 * S, ar.position.y + 90.0 * S, 260.0 * S, 46.0 * S))
		walls.append(Rect2(ar.position.x + ar.size.x - 440.0 * S, ar.position.y + ar.size.y - 136.0 * S, 260.0 * S, 46.0 * S))
		walls.append(Rect2(cx - 23.0 * S, cy - 150.0 * S, 46.0 * S, 300.0 * S))
		walls.append(Rect2(ar.position.x + 180.0 * S, ar.position.y + ar.size.y - 136.0 * S, 160.0 * S, 46.0 * S))
		walls.append(Rect2(ar.position.x + ar.size.x - 340.0 * S, ar.position.y + 90.0 * S, 160.0 * S, 46.0 * S))
	var count: int = 2 + arena
	for i in count:
		var ex: float = ar.position.x + ar.size.x * (0.55 + 0.13 * float(i % 3))
		var ey: float = ar.position.y + ar.size.y * (0.22 + 0.28 * float(i % 3)) + float(i / 3) * 90.0 * S
		var hpv: float = 30.0 + float(arena) * 8.0
		enemies.append({"p": Vector2(ex, clampf(ey, ar.position.y + 70.0 * S, ar.position.y + ar.size.y - 70.0 * S)),
			"hp": hpv, "maxhp": hpv, "angle": PI, "turret": PI, "t": rng.randf_range(0.0, TAU),
			"fire": rng.randf_range(1.4, 2.6), "wp": Vector2(ex, ey), "wp_t": 0.0})
	for i in 3 + arena:
		mines.append({"p": Vector2(rng.randf_range(ar.position.x + 260.0 * S, ar.position.x + ar.size.x - 90.0 * S),
			rng.randf_range(ar.position.y + 70.0 * S, ar.position.y + ar.size.y - 70.0 * S)), "armed": true})
	floater(Vector2(W / 2.0, ar.position.y + 56.0 * S), "ARENA " + str(arena) + "!", col("accent"))

func game_press(pos: Vector2) -> void:
	if pos.x < W * 0.45:
		left_active = true
		left_origin = pos
		left_cur = pos
	else:
		right_active = true
		right_cur = pos

func game_drag(pos: Vector2, _rel: Vector2) -> void:
	if left_active and pos.x < W * 0.55:
		left_cur = pos
	elif right_active:
		right_cur = pos

func game_release(pos: Vector2) -> void:
	if pos.x < W * 0.45:
		left_active = false
	else:
		right_active = false

func game_key(keycode: int, pressed: bool) -> void:
	if pressed and keycode == KEY_SPACE:
		_fire(player, turret_angle, true)

func _fire(from: Vector2, angle: float, friendly: bool) -> void:
	var dir := Vector2(cos(angle), sin(angle))
	shells.append({"p": from + dir * 62.0 * S, "v": dir * 640.0 * S, "friendly": friendly, "bounces": 1})
	play_sfx("shoot", 0.8 if friendly else 0.6)
	if friendly:
		add_shake(2.0)

func _collide(p: Vector2, r: float) -> Vector2:
	var ar: Rect2 = _arena_rect()
	p.x = clampf(p.x, ar.position.x + r, ar.position.x + ar.size.x - r)
	p.y = clampf(p.y, ar.position.y + r, ar.position.y + ar.size.y - r)
	for w in walls:
		var rect: Rect2 = w
		var closest := Vector2(clampf(p.x, rect.position.x, rect.position.x + rect.size.x),
			clampf(p.y, rect.position.y, rect.position.y + rect.size.y))
		var d: Vector2 = p - closest
		if d.length() < r and d.length() > 0.01:
			p = closest + d.normalized() * r
		elif d.length() <= 0.01:
			p.y = rect.position.y - r
	return p

func game_update(delta: float) -> void:
	fire_cd = maxf(0.0, fire_cd - delta)
	invuln = maxf(0.0, invuln - delta)
	# drive
	var move := Vector2.ZERO
	if left_active:
		move = (left_cur - left_origin) / (70.0 * S)
		if move.length() > 1.0:
			move = move.normalized()
	var kb := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		kb.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		kb.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		kb.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		kb.y += 1.0
	if kb != Vector2.ZERO:
		move = kb.normalized()
	if move.length() > 0.15:
		var target_angle: float = atan2(move.y, move.x)
		hull_angle = lerp_angle(hull_angle, target_angle, 1.0 - exp(-7.0 * delta))
		player += move * 265.0 * S * delta
		player = _collide(player, 44.0 * S)
	# aim + fire
	if right_active:
		turret_angle = atan2(right_cur.y - player.y, right_cur.x - player.x)
		if fire_cd <= 0.0:
			fire_cd = 0.42
			_fire(player, turret_angle, true)
	# enemies AI
	for e in enemies:
		e["t"] = float(e["t"]) + delta
		var p: Vector2 = e["p"]
		var dist: float = p.distance_to(player)
		e["wp_t"] = float(e["wp_t"]) - delta
		if dist < 430.0 * S:
			e["wp"] = player
		elif float(e["wp_t"]) <= 0.0:
			e["wp_t"] = rng.randf_range(2.0, 3.5)
			var ar: Rect2 = _arena_rect()
			e["wp"] = Vector2(rng.randf_range(ar.position.x + 90.0 * S, ar.position.x + ar.size.x - 90.0 * S),
				rng.randf_range(ar.position.y + 80.0 * S, ar.position.y + ar.size.y - 80.0 * S))
		var to_wp: Vector2 = Vector2(e["wp"]) - p
		if to_wp.length() > (150.0 if dist < 430.0 * S else 40.0) * S:
			var want: float = atan2(to_wp.y, to_wp.x)
			e["angle"] = lerp_angle(float(e["angle"]), want, 1.0 - exp(-3.0 * delta))
			p += Vector2(cos(float(e["angle"])), sin(float(e["angle"]))) * (105.0 + float(arena) * 12.0) * S * delta
			p = _collide(p, 44.0 * S)
		e["p"] = p
		var aim_want: float = atan2(player.y - p.y, player.x - p.x)
		e["turret"] = lerp_angle(float(e["turret"]), aim_want, 1.0 - exp(-2.6 * delta))
		e["fire"] = float(e["fire"]) - delta
		if float(e["fire"]) <= 0.0 and dist < 620.0 * S:
			e["fire"] = maxf(1.3, 2.5 - float(arena) * 0.25) * rng.randf_range(0.85, 1.2)
			_fire(p, float(e["turret"]) + rng.randf_range(-0.09, 0.09), false)
	# shells with one ricochet
	for sh in shells:
		var p: Vector2 = sh["p"]
		var v: Vector2 = sh["v"]
		p += v * delta
		var ar: Rect2 = _arena_rect()
		var bounced := false
		if p.x < ar.position.x + 8.0 * S or p.x > ar.position.x + ar.size.x - 8.0 * S:
			v.x = -v.x
			bounced = true
		if p.y < ar.position.y + 8.0 * S or p.y > ar.position.y + ar.size.y - 8.0 * S:
			v.y = -v.y
			bounced = true
		for w in walls:
			var rect: Rect2 = w
			if rect.grow(6.0 * S).has_point(p):
				var left_d: float = absf(p.x - rect.position.x)
				var right_d: float = absf(p.x - (rect.position.x + rect.size.x))
				var top_d: float = absf(p.y - rect.position.y)
				var bot_d: float = absf(p.y - (rect.position.y + rect.size.y))
				var m: float = minf(minf(left_d, right_d), minf(top_d, bot_d))
				if m == left_d or m == right_d:
					v.x = -v.x
					p.x += signf(v.x) * 14.0 * S
				else:
					v.y = -v.y
					p.y += signf(v.y) * 14.0 * S
				bounced = true
				break
		if bounced:
			if int(sh["bounces"]) > 0:
				sh["bounces"] = int(sh["bounces"]) - 1
				play_sfx("bounce", 1.5)
				burst(p, Color("#ffd60a"), 5, 130.0)
				p += v * delta
			else:
				sh["dead"] = true
				burst(p, Color("#cfd8dc"), 6, 140.0)
		sh["p"] = p
		sh["v"] = v
		if sh.get("dead", false):
			continue
		if bool(sh["friendly"]):
			for e in enemies:
				if p.distance_to(Vector2(e["p"])) < 46.0 * S:
					sh["dead"] = true
					e["hp"] = float(e["hp"]) - 16.0
					burst(p, Color("#ffb300"), 10, 220.0)
					play_sfx("hit")
					if float(e["hp"]) <= 0.0:
						_kill_enemy(e)
					break
		else:
			if invuln <= 0.0 and p.distance_to(player) < 46.0 * S:
				sh["dead"] = true
				_damage_player(13.0)
	shells = shells.filter(func(sh): return not sh.get("dead", false))
	enemies = enemies.filter(func(e): return float(e["hp"]) > 0.0)
	# mines
	for m in mines:
		if not bool(m["armed"]):
			continue
		var mp: Vector2 = m["p"]
		var boom := false
		if mp.distance_to(player) < 58.0 * S:
			boom = true
			_damage_player(18.0)
		for e in enemies:
			if mp.distance_to(Vector2(e["p"])) < 58.0 * S:
				boom = true
				e["hp"] = float(e["hp"]) - 34.0
				if float(e["hp"]) <= 0.0:
					_kill_enemy(e)
		if boom:
			m["armed"] = false
			burst(mp, Color("#ff8a65"), 22, 340.0)
			play_sfx("explode")
			add_shake(7.0)
	enemies = enemies.filter(func(e): return float(e["hp"]) > 0.0)
	if enemies.is_empty() and player_hp > 0.0:
		if arena >= 4:
			finish_game(true, "All 4 arenas cleared! Ricochet champion of the tank league.", "Arena Champion!")
		else:
			add_score(200)
			player_hp = minf(100.0, player_hp + 30.0)
			arena += 1
			_setup_arena()
			floater(Vector2(W / 2.0, H * 0.4), "ARENA CLEAR +200  •  HULL +30", col("accent2"))
			play_sfx("win", 1.15)

func _kill_enemy(e: Dictionary) -> void:
	add_score(100)
	burst(Vector2(e["p"]), Color("#ffb300"), 24, 340.0)
	burst(Vector2(e["p"]), Color("#69f0ae"), 10, 220.0)
	floater(Vector2(e["p"]), "+100 POOF!", Color.WHITE)
	play_sfx("explode", 1.2)
	add_shake(4.0)

func _damage_player(amount: float) -> void:
	if invuln > 0.0:
		return
	player_hp -= amount
	invuln = 0.5
	add_shake(8.0)
	play_sfx("explode", 0.9)
	burst(player, Color("#ff8a65"), 16, 280.0)
	if player_hp <= 0.0:
		player_hp = 0.0
		finish_game(false, "Your tank was popped in arena " + str(arena) + ". Use walls and ricochets!")

func setup_demo() -> void:
	score = 500
	arena = 2
	player_hp = 74.0
	_setup_arena()
	player = Vector2(W * 0.3, H * 0.58)
	hull_angle = -0.4
	turret_angle = -0.85
	left_active = true
	left_origin = Vector2(150.0 * S, H - 130.0 * S)
	left_cur = left_origin + Vector2(38, -30) * S
	right_active = true
	right_cur = Vector2(W * 0.78, H * 0.3)
	shells.append({"p": Vector2(W * 0.48, H * 0.4), "v": Vector2(420, -300) * S, "friendly": true, "bounces": 1})
	shells.append({"p": Vector2(W * 0.66, H * 0.52), "v": Vector2(-460, 140) * S, "friendly": false, "bounces": 0})

func game_draw() -> void:
	var ar: Rect2 = _arena_rect()
	rr(ar, Color("#4e5d4a"), 18.0 * S, Color("#90a4ae"), 4)
	# ground texture dots + grid
	for i in 9:
		var x: float = ar.position.x + ar.size.x * float(i) / 8.0
		draw_line(Vector2(x, ar.position.y), Vector2(x, ar.position.y + ar.size.y), Color(1, 1, 1, 0.05), 2.0 * S)
	for i in 5:
		var y: float = ar.position.y + ar.size.y * float(i) / 4.0
		draw_line(Vector2(ar.position.x, y), Vector2(ar.position.x + ar.size.x, y), Color(1, 1, 1, 0.05), 2.0 * S)
	for m in mines:
		if not bool(m["armed"]):
			continue
		var mp: Vector2 = m["p"]
		var blink: float = 0.5 + 0.5 * sin(time * 5.0 + mp.x * 0.05)
		draw_circle(mp, 20.0 * S, Color("#37474f"))
		draw_circle(mp, 13.0 * S, Color("#546e7a"))
		draw_circle(mp, 6.0 * S, Color(1, 0.25, 0.25, 0.4 + blink * 0.6))
		for i in 6:
			var a: float = float(i) / 6.0 * TAU
			draw_line(mp + Vector2(cos(a), sin(a)) * 14.0 * S, mp + Vector2(cos(a), sin(a)) * 24.0 * S, Color("#37474f"), 5.0 * S)
	for w in walls:
		var rect: Rect2 = w
		rr(rect, Color("#78909c"), 8.0 * S, Color("#455a64"), 3)
		rr(Rect2(rect.position + Vector2(6, 6) * S, rect.size - Vector2(12, 12) * S), Color("#90a4ae"), 6.0 * S)
	for e in enemies:
		var p: Vector2 = e["p"]
		draw_circle(p + Vector2(0, 40.0 * S), 42.0 * S, Color(0, 0, 0, 0.22))
		_draw_tank(p, 42.0 * S, float(e["angle"]), float(e["turret"]), Color("#e53935"))
		var frac: float = clampf(float(e["hp"]) / float(e["maxhp"]), 0.0, 1.0)
		rr(Rect2(p + Vector2(-42, -72) * S, Vector2(84, 11) * S), Color(0, 0, 0, 0.55), 5.0 * S)
		rr(Rect2(p + Vector2(-42, -72) * S, Vector2(84.0 * frac, 11) * S), Color("#ef5350"), 5.0 * S)
	if invuln <= 0.0 or fmod(time * 10.0, 1.0) < 0.65:
		draw_circle(player + Vector2(0, 40.0 * S), 42.0 * S, Color(0, 0, 0, 0.22))
		_draw_tank(player, 42.0 * S, hull_angle, turret_angle, Color("#43a047"))
	for sh in shells:
		var p: Vector2 = sh["p"]
		var v: Vector2 = sh["v"]
		draw_line(p - v.normalized() * 30.0 * S, p, Color(1, 0.85, 0.3, 0.55), 7.0 * S)
		draw_circle(p, 8.0 * S, Color("#ffd60a") if bool(sh["friendly"]) else Color("#ff8a80"))
	# joysticks
	var stick_base: Vector2 = left_origin if left_active else Vector2(150.0 * S, H - 118.0 * S)
	draw_circle(stick_base, 72.0 * S, Color(1, 1, 1, 0.1))
	draw_arc(stick_base, 72.0 * S, 0, TAU, 40, Color(1, 1, 1, 0.35), 3.0 * S)
	var knob: Vector2 = stick_base
	if left_active:
		var off: Vector2 = left_cur - left_origin
		if off.length() > 56.0 * S:
			off = off.normalized() * 56.0 * S
		knob = stick_base + off
	draw_circle(knob, 34.0 * S, Color(1, 1, 1, 0.3))
	text_center("DRIVE", stick_base + Vector2(0, 96.0 * S), 22.0 * S, Color(1, 1, 1, 0.75), 180.0 * S)
	if right_active:
		draw_circle(right_cur, 52.0 * S, Color(1, 0.7, 0.2, 0.16))
		draw_arc(right_cur, 52.0 * S, 0, TAU, 36, Color("#ffb300"), 4.0 * S)
		draw_circle(right_cur, 6.0 * S, Color("#ffb300"))
	else:
		text_center("HOLD TO AIM + FIRE", Vector2(W - 230.0 * S, H - 58.0 * S), 24.0 * S, Color(1, 1, 1, 0.7), 420.0 * S)
	hud("SCORE  " + str(score), "ARENA  " + str(arena) + "/4")
	chip(Rect2(margin(), top_y() + 66.0 * S, 300.0 * S, 48.0 * S),
		"HULL  " + str(int(ceil(player_hp))) + "%   TANKS  " + str(enemies.size()), 23.0)
	var frac2: float = clampf(player_hp / 100.0, 0.0, 1.0)
	rr(Rect2(margin() + 14.0 * S, top_y() + 104.0 * S, 272.0 * S, 12.0 * S), Color(0, 0, 0, 0.5), 6.0 * S)
	rr(Rect2(margin() + 14.0 * S, top_y() + 104.0 * S, 272.0 * S * frac2, 12.0 * S), Color("#69f0ae") if frac2 > 0.3 else Color("#ef5350"), 6.0 * S)
