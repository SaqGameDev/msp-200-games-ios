extends "res://scripts/framework.gd"
# Robot Arena Blaster — twin-stick arena, dash with i-frames, robot waves.

var player := Vector2.ZERO
var player_hp: float = 100.0
var aim_angle: float = 0.0
var enemies: Array = [] # {p, hp, maxhp, kind, t, fire, state, state_t, vel}
var bullets: Array = [] # {p, v, friendly}
var pickups: Array = [] # {p, kind, t}
var wave: int = 1
var to_spawn: int = 0
var spawn_timer: float = 0.0
var fire_cd: float = 0.0
var rapid_timer: float = 0.0
var spread_timer: float = 0.0
var dash_cd: float = 0.0
var dashing: float = 0.0
var dash_dir := Vector2.RIGHT
var invuln: float = 0.0
var left_origin := Vector2.ZERO
var left_cur := Vector2.ZERO
var left_active: bool = false
var right_origin := Vector2.ZERO
var right_cur := Vector2.ZERO
var right_active: bool = false

func config() -> Dictionary:
	return {
		"title": "Robot Arena Blaster",
		"tagline": "Twin sticks, a dash button, and waves of runaway robots!",
		"howto": "Left stick moves, right stick aims and fires — classic twin-stick blasting in a robot arena.\n\nTap DASH to zip through danger with brief invincibility. Chasers swarm, shooters keep their distance, chargers telegraph then rush, and spawners keep building minis until you pop them.\n\nGrab health, rapid-fire and spread-shot pickups. Clear 6 waves to win!",
		"seed": 16565, "sfx_base": 523.0,
		"music_notes": [392.0, 493.9, 587.3, 493.9, 440.0, 587.3],
		"palette": {"bg_top": Color("#101a2e"), "bg_bottom": Color("#1d2f4a"), "accent": Color("#00e5ff"), "accent2": Color("#ffea00"), "panel": Color("#16233a")},
		"over_demo": "Scrapped on wave 4. Dash through chargers, not into them!",
	}

func _arena_rect() -> Rect2:
	return Rect2(34.0 * S, top_y() + 68.0 * S, W - 68.0 * S, H - top_y() - 104.0 * S)

func draw_emblem(c: Vector2, r: float) -> void:
	_draw_robot(c + Vector2(-r * 0.25, r * 0.1), r * 0.62, "player", 1.0)
	_draw_robot(c + Vector2(r * 0.62, -r * 0.55), r * 0.4, "chaser", 2.0)
	_draw_robot(c + Vector2(-r * 0.78, -r * 0.68), r * 0.34, "shooter", 3.0)
	for i in 3:
		draw_circle(c + Vector2(r * (0.25 + float(i) * 0.28), -r * (0.28 + float(i) * 0.14)), r * 0.07, Color("#ffea00"))

func _draw_robot(p: Vector2, r: float, kind: String, t: float) -> void:
	var body := Color("#00b0ff")
	var trim := Color("#ffea00")
	if kind == "chaser":
		body = Color("#ef5350")
		trim = Color("#ffcdd2")
	elif kind == "shooter":
		body = Color("#ab47bc")
		trim = Color("#e1bee7")
	elif kind == "charger":
		body = Color("#fb8c00")
		trim = Color("#ffe0b2")
	elif kind == "spawner":
		body = Color("#26a69a")
		trim = Color("#b2dfdb")
	elif kind == "mini":
		body = Color("#ff7043")
		trim = Color("#ffccbc")
	var bob: float = sin(t * 6.0) * r * 0.06
	# legs / base
	draw_circle(p + Vector2(0, r * 0.95 + bob), r * 0.55, Color("#37474f"))
	draw_circle(p + Vector2(-r * 0.3, r * 1.0 + bob), r * 0.2, Color("#263238"))
	draw_circle(p + Vector2(r * 0.3, r * 1.0 + bob), r * 0.2, Color("#263238"))
	# arms
	var swing: float = sin(t * 6.0) * r * 0.18
	draw_line(p + Vector2(-r * 0.72, bob), p + Vector2(-r * 1.0, r * 0.45 + swing), body.darkened(0.2), r * 0.3)
	draw_line(p + Vector2(r * 0.72, bob), p + Vector2(r * 1.0, r * 0.45 - swing), body.darkened(0.2), r * 0.3)
	draw_circle(p + Vector2(-r * 1.0, r * 0.45 + swing), r * 0.2, trim)
	draw_circle(p + Vector2(r * 1.0, r * 0.45 - swing), r * 0.2, trim)
	# body
	rr(Rect2(p + Vector2(-r * 0.72, -r * 0.35 + bob), Vector2(r * 1.44, r * 1.15)), body, r * 0.3, body.darkened(0.3), 3)
	draw_circle(p + Vector2(0, r * 0.22 + bob), r * 0.34, trim)
	draw_circle(p + Vector2(0, r * 0.22 + bob), r * 0.18, Color.WHITE)
	# head
	rr(Rect2(p + Vector2(-r * 0.55, -r * 1.25 + bob), Vector2(r * 1.1, r * 0.85)), body.lightened(0.18), r * 0.28, body.darkened(0.3), 3)
	draw_circle(p + Vector2(-r * 0.24, -r * 0.85 + bob), r * 0.17, Color.WHITE)
	draw_circle(p + Vector2(r * 0.24, -r * 0.85 + bob), r * 0.17, Color.WHITE)
	draw_circle(p + Vector2(-r * 0.24, -r * 0.83 + bob), r * 0.09, Color("#263238"))
	draw_circle(p + Vector2(r * 0.24, -r * 0.83 + bob), r * 0.09, Color("#263238"))
	rr(Rect2(p + Vector2(-r * 0.26, -r * 0.58 + bob), Vector2(r * 0.52, r * 0.13)), Color("#263238"), r * 0.05)
	draw_line(p + Vector2(0, -r * 1.25 + bob), p + Vector2(0, -r * 1.62 + bob), Color("#90a4ae"), r * 0.1)
	draw_circle(p + Vector2(0, -r * 1.7 + bob), r * 0.16, trim)
	if kind == "charger":
		draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 0.55, -r * 1.2 + bob), p + Vector2(-r * 0.95, -r * 1.6 + bob), p + Vector2(-r * 0.2, -r * 1.25 + bob)]), trim)
		draw_colored_polygon(PackedVector2Array([p + Vector2(r * 0.55, -r * 1.2 + bob), p + Vector2(r * 0.95, -r * 1.6 + bob), p + Vector2(r * 0.2, -r * 1.25 + bob)]), trim)
	if kind == "spawner":
		draw_arc(p + Vector2(0, r * 0.22 + bob), r * 0.52, time * 2.0, time * 2.0 + PI * 1.4, 24, trim, r * 0.12)

func game_start() -> void:
	player = Vector2(W / 2.0, H * 0.55)
	player_hp = 100.0
	enemies.clear()
	bullets.clear()
	pickups.clear()
	wave = 1
	rapid_timer = 0.0
	spread_timer = 0.0
	dash_cd = 0.0
	dashing = 0.0
	invuln = 0.0
	left_active = false
	right_active = false
	_start_wave()
	set_hint("Left stick move • Right stick aim + fire • DASH!")

func _start_wave() -> void:
	to_spawn = 5 + wave * 3
	spawn_timer = 0.6
	floater(Vector2(W / 2.0, H * 0.3), "WAVE " + str(wave), col("accent2"))

func _spawn(kind_override: String = "", at: Vector2 = Vector2.ZERO) -> void:
	var ar: Rect2 = _arena_rect()
	var kind := kind_override
	if kind == "":
		var roll: float = rng.randf()
		kind = "chaser"
		if wave >= 3 and roll < 0.16:
			kind = "spawner"
		elif wave >= 2 and roll < 0.38:
			kind = "charger"
		elif wave >= 2 and roll < 0.62:
			kind = "shooter"
	var hpv := 3.0
	var r := 36.0
	if kind == "shooter":
		hpv = 3.0
	elif kind == "charger":
		hpv = 5.0
		r = 40.0
	elif kind == "spawner":
		hpv = 10.0 + float(wave)
		r = 50.0
	elif kind == "mini":
		hpv = 1.0
		r = 26.0
	var p: Vector2 = at
	if p == Vector2.ZERO:
		var edge: int = rng.randi_range(0, 3)
		if edge == 0:
			p = Vector2(rng.randf_range(ar.position.x + 70.0 * S, ar.position.x + ar.size.x - 70.0 * S), ar.position.y + 66.0 * S)
		elif edge == 1:
			p = Vector2(rng.randf_range(ar.position.x + 70.0 * S, ar.position.x + ar.size.x - 70.0 * S), ar.position.y + ar.size.y - 66.0 * S)
		elif edge == 2:
			p = Vector2(ar.position.x + 66.0 * S, rng.randf_range(ar.position.y + 80.0 * S, ar.position.y + ar.size.y - 80.0 * S))
		else:
			p = Vector2(ar.position.x + ar.size.x - 66.0 * S, rng.randf_range(ar.position.y + 80.0 * S, ar.position.y + ar.size.y - 80.0 * S))
		if p.distance_to(player) < 260.0 * S:
			p.x = ar.position.x + ar.size.x - (p.x - ar.position.x)
	enemies.append({"p": p, "hp": hpv, "maxhp": hpv, "kind": kind, "t": rng.randf_range(0.0, TAU),
		"fire": rng.randf_range(1.2, 2.4), "state": "chase", "state_t": 0.0, "vel": Vector2.ZERO, "r": r * S})

func _dash_rect() -> Rect2:
	return Rect2(W / 2.0 - 85.0 * S, bottom_y() - 92.0 * S, 170.0 * S, 80.0 * S)

func game_press(pos: Vector2) -> void:
	if pos.x < W / 2.0:
		left_active = true
		left_origin = pos
		left_cur = pos
	else:
		right_active = true
		right_origin = pos
		right_cur = pos

func game_drag(pos: Vector2, _rel: Vector2) -> void:
	if left_active and pos.x < W * 0.6:
		left_cur = pos
	elif right_active:
		right_cur = pos

func game_release(pos: Vector2) -> void:
	if pos.x < W / 2.0:
		left_active = false
	else:
		right_active = false

func game_key(keycode: int, pressed: bool) -> void:
	if pressed and (keycode == KEY_SPACE or keycode == KEY_SHIFT):
		_dash()

func game_button(id: String) -> bool:
	if id == "dash":
		_dash()
		return true
	return false

func _move_vec() -> Vector2:
	var move := Vector2.ZERO
	if left_active:
		move = (left_cur - left_origin) / (64.0 * S)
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
	return move

func _dash() -> void:
	if dash_cd > 0.0 or dashing > 0.0:
		return
	var move: Vector2 = _move_vec()
	dash_dir = move.normalized() if move.length() > 0.15 else Vector2(cos(aim_angle), sin(aim_angle))
	dashing = 0.18
	dash_cd = 1.6
	invuln = maxf(invuln, 0.3)
	play_sfx("splash", 1.6)
	burst(player, Color("#00e5ff"), 10, 200.0)

func game_update(delta: float) -> void:
	fire_cd = maxf(0.0, fire_cd - delta)
	dash_cd = maxf(0.0, dash_cd - delta)
	invuln = maxf(0.0, invuln - delta)
	rapid_timer = maxf(0.0, rapid_timer - delta)
	spread_timer = maxf(0.0, spread_timer - delta)
	var ar: Rect2 = _arena_rect()
	# player movement / dash
	if dashing > 0.0:
		dashing -= delta
		player += dash_dir * 1150.0 * S * delta
		burst(player, Color(0, 0.9, 1, 0.6), 2, 60.0)
	else:
		player += _move_vec() * 330.0 * S * delta
	player.x = clampf(player.x, ar.position.x + 46.0 * S, ar.position.x + ar.size.x - 46.0 * S)
	player.y = clampf(player.y, ar.position.y + 58.0 * S, ar.position.y + ar.size.y - 46.0 * S)
	# aim + fire
	var aim_vec := Vector2.ZERO
	if right_active:
		aim_vec = right_cur - right_origin
	if Input.is_key_pressed(KEY_J):
		aim_vec = Vector2(-1, 0)
	if Input.is_key_pressed(KEY_L):
		aim_vec = Vector2(1, 0)
	if Input.is_key_pressed(KEY_I):
		aim_vec = Vector2(0, -1)
	if Input.is_key_pressed(KEY_K):
		aim_vec = Vector2(0, 1)
	if aim_vec.length() > 22.0 * S or (aim_vec != Vector2.ZERO and not right_active):
		aim_angle = atan2(aim_vec.y, aim_vec.x)
		if fire_cd <= 0.0:
			fire_cd = 0.11 if rapid_timer > 0.0 else 0.2
			var angles: Array = [aim_angle]
			if spread_timer > 0.0:
				angles = [aim_angle - 0.24, aim_angle, aim_angle + 0.24]
			for a in angles:
				var dir := Vector2(cos(float(a)), sin(float(a)))
				bullets.append({"p": player + dir * 52.0 * S + Vector2(0, -18.0 * S), "v": dir * 780.0 * S, "friendly": true})
			play_sfx("shoot", 1.45)
	# spawning / wave flow
	if to_spawn > 0:
		spawn_timer -= delta
		if spawn_timer <= 0.0 and enemies.size() < 18:
			_spawn()
			to_spawn -= 1
			spawn_timer = maxf(0.5, 1.35 - float(wave) * 0.13)
	elif enemies.is_empty():
		if wave >= 6:
			finish_game(true, "Six waves scrapped! The arena champion robot takes a bow.", "Arena Champion!")
			return
		add_score(150)
		player_hp = minf(100.0, player_hp + 20.0)
		wave += 1
		_start_wave()
		floater(Vector2(W / 2.0, H * 0.42), "WAVE CLEAR +150  •  +20 HP", col("accent2"))
		play_sfx("win", 1.2)
	# enemies
	var newborns: Array = []
	for e in enemies:
		e["t"] = float(e["t"]) + delta
		var p: Vector2 = e["p"]
		var kind: String = str(e["kind"])
		var to_player: Vector2 = player - p
		var dist: float = to_player.length()
		var dir: Vector2 = to_player.normalized() if dist > 1.0 else Vector2.RIGHT
		if kind == "chaser" or kind == "mini":
			var speed: float = (150.0 if kind == "mini" else 128.0) + float(wave) * 9.0
			p += dir * speed * S * delta
		elif kind == "shooter":
			if dist > 380.0 * S:
				p += dir * 105.0 * S * delta
			elif dist < 280.0 * S:
				p -= dir * 95.0 * S * delta
			else:
				p += Vector2(-dir.y, dir.x) * sin(float(e["t"]) * 1.6) * 80.0 * S * delta
			e["fire"] = float(e["fire"]) - delta
			if float(e["fire"]) <= 0.0 and dist < 560.0 * S:
				e["fire"] = maxf(1.4, 2.4 - float(wave) * 0.14) * rng.randf_range(0.85, 1.2)
				bullets.append({"p": p + Vector2(0, -18.0 * S), "v": dir * 380.0 * S, "friendly": false})
				play_sfx("shoot", 0.75)
		elif kind == "charger":
			e["state_t"] = float(e["state_t"]) - delta
			var st: String = str(e["state"])
			if st == "chase":
				p += dir * 100.0 * S * delta
				if dist < 420.0 * S and float(e["state_t"]) <= 0.0:
					e["state"] = "aim"
					e["state_t"] = 0.65
			elif st == "aim":
				e["vel"] = dir
				if float(e["state_t"]) <= 0.0:
					e["state"] = "rush"
					e["state_t"] = 0.55
					play_sfx("bounce", 0.6)
			elif st == "rush":
				p += Vector2(e["vel"]) * 620.0 * S * delta
				if float(e["state_t"]) <= 0.0:
					e["state"] = "chase"
					e["state_t"] = 1.1
		elif kind == "spawner":
			p += dir * 42.0 * S * delta
			e["fire"] = float(e["fire"]) - delta
			if float(e["fire"]) <= 0.0 and enemies.size() + newborns.size() < 20:
				e["fire"] = 3.2
				newborns.append(p + Vector2(rng.randf_range(-50, 50), 40) * S)
				burst(p, Color("#26a69a"), 8, 150.0)
				play_sfx("pop", 0.8)
		p.x = clampf(p.x, ar.position.x + 44.0 * S, ar.position.x + ar.size.x - 44.0 * S)
		p.y = clampf(p.y, ar.position.y + 56.0 * S, ar.position.y + ar.size.y - 44.0 * S)
		e["p"] = p
		# contact damage
		if invuln <= 0.0 and dashing <= 0.0 and p.distance_to(player) < float(e["r"]) + 40.0 * S:
			_damage_player(12.0 if kind == "charger" and str(e["state"]) == "rush" else 8.0)
			p -= dir * 60.0 * S
			e["p"] = p
	for np in newborns:
		_spawn("mini", np)
	# bullets
	for b in bullets:
		b["p"] = Vector2(b["p"]) + Vector2(b["v"]) * delta
		var bp: Vector2 = b["p"]
		if not ar.grow(30.0 * S).has_point(bp):
			b["dead"] = true
			continue
		if bool(b["friendly"]):
			for e in enemies:
				if bp.distance_to(Vector2(e["p"])) < float(e["r"]) + 10.0 * S:
					b["dead"] = true
					e["hp"] = float(e["hp"]) - 1.0
					burst(bp, Color("#ffea00"), 5, 160.0)
					play_sfx("hit", 1.3)
					if float(e["hp"]) <= 0.0:
						_kill(e)
					break
		else:
			if invuln <= 0.0 and dashing <= 0.0 and bp.distance_to(player) < 42.0 * S:
				b["dead"] = true
				_damage_player(9.0)
	bullets = bullets.filter(func(b): return not b.get("dead", false))
	enemies = enemies.filter(func(e): return float(e["hp"]) > 0.0)
	# pickups
	for pu in pickups:
		pu["t"] = float(pu["t"]) + delta
		if Vector2(pu["p"]).distance_to(player) < 58.0 * S:
			pu["dead"] = true
			var kind2: String = str(pu["kind"])
			if kind2 == "health":
				player_hp = minf(100.0, player_hp + 30.0)
				floater(player + Vector2(0, -80.0 * S), "+30 HP", Color("#69f0ae"))
			elif kind2 == "rapid":
				rapid_timer = 8.0
				floater(player + Vector2(0, -80.0 * S), "RAPID FIRE!", col("accent2"))
			else:
				spread_timer = 9.0
				floater(player + Vector2(0, -80.0 * S), "SPREAD SHOT!", col("accent"))
			play_sfx("coin")
	pickups = pickups.filter(func(pu): return not pu.get("dead", false) and float(pu["t"]) < 12.0)

func _kill(e: Dictionary) -> void:
	var p: Vector2 = e["p"]
	var kind: String = str(e["kind"])
	var pts: int = 25
	if kind == "shooter":
		pts = 40
	elif kind == "charger":
		pts = 50
	elif kind == "spawner":
		pts = 120
	elif kind == "mini":
		pts = 10
	add_score(pts)
	burst(p, Color("#ffea00"), 18, 300.0)
	burst(p, Color("#00e5ff"), 10, 210.0)
	floater(p, "+" + str(pts), Color.WHITE)
	play_sfx("explode", 1.35)
	if rng.randf() < 0.16:
		var kinds: Array = ["health", "rapid", "spread"]
		pickups.append({"p": p, "kind": str(kinds[rng.randi_range(0, 2)]), "t": 0.0})

func _damage_player(amount: float) -> void:
	if invuln > 0.0:
		return
	player_hp -= amount
	invuln = 0.7
	add_shake(8.0)
	play_sfx("explode", 0.95)
	burst(player, Color("#ff8a80"), 16, 280.0)
	if player_hp <= 0.0:
		player_hp = 0.0
		finish_game(false, "Your robot was scrapped on wave " + str(wave) + ". Dash through the rush!")

func setup_demo() -> void:
	score = 920
	wave = 3
	player_hp = 78.0
	rapid_timer = 5.0
	spread_timer = 6.0
	player = Vector2(W * 0.44, H * 0.58)
	aim_angle = -0.5
	left_active = true
	left_origin = Vector2(150.0 * S, H - 140.0 * S)
	left_cur = left_origin + Vector2(36, -26) * S
	right_active = true
	right_origin = Vector2(W - 170.0 * S, H - 140.0 * S)
	right_cur = right_origin + Vector2(44, -38) * S
	to_spawn = 8
	var kinds: Array = ["chaser", "shooter", "charger", "spawner", "mini", "chaser"]
	for i in kinds.size():
		_spawn(str(kinds[i]), Vector2(W * (0.58 + 0.09 * float(i % 4)), H * (0.3 + 0.16 * float(i % 3))))
	for i in 5:
		var dir := Vector2(cos(aim_angle + (float(i % 3) - 1.0) * 0.24), sin(aim_angle + (float(i % 3) - 1.0) * 0.24))
		bullets.append({"p": player + dir * (110.0 + float(i) * 80.0) * S, "v": dir * 780.0 * S, "friendly": true})
	bullets.append({"p": Vector2(W * 0.68, H * 0.44), "v": Vector2(-320, 120) * S, "friendly": false})
	pickups.append({"p": Vector2(W * 0.3, H * 0.38), "kind": "rapid", "t": 1.0})
	pickups.append({"p": Vector2(W * 0.62, H * 0.74), "kind": "health", "t": 2.0})

func game_draw() -> void:
	var ar: Rect2 = _arena_rect()
	rr(ar, Color("#22344f"), 22.0 * S, Color("#00e5ff"), 3)
	for i in 10:
		var x: float = ar.position.x + ar.size.x * float(i) / 9.0
		draw_line(Vector2(x, ar.position.y), Vector2(x, ar.position.y + ar.size.y), Color(0, 0.9, 1, 0.07), 2.0 * S)
	for i in 6:
		var y: float = ar.position.y + ar.size.y * float(i) / 5.0
		draw_line(Vector2(ar.position.x, y), Vector2(ar.position.x + ar.size.x, y), Color(0, 0.9, 1, 0.07), 2.0 * S)
	draw_arc(ar.get_center(), 120.0 * S, 0, TAU, 48, Color(1, 0.92, 0, 0.18), 5.0 * S)
	for pu in pickups:
		var p: Vector2 = pu["p"] + Vector2(0, sin(float(pu["t"]) * 3.0) * 7.0 * S)
		var kind: String = str(pu["kind"])
		var c := Color("#69f0ae") if kind == "health" else (Color("#ffea00") if kind == "rapid" else Color("#00e5ff"))
		draw_circle(p, 36.0 * S, Color(c, 0.25))
		rr(Rect2(p - Vector2(25, 25) * S, Vector2(50, 50) * S), Color(0, 0, 0, 0.6), 13.0 * S, c, 3)
		text_center("+" if kind == "health" else ("R" if kind == "rapid" else "S"), p, 34.0 * S, c, 60.0 * S)
	for e in enemies:
		var p: Vector2 = e["p"]
		var r: float = float(e["r"])
		if str(e["kind"]) == "charger" and str(e["state"]) == "aim":
			var dir: Vector2 = Vector2(e["vel"])
			draw_line(p, p + dir * 330.0 * S, Color(1, 0.4, 0.2, 0.45), 10.0 * S)
			text_center("!", p + Vector2(0, -r * 2.1), 44.0 * S, Color("#ff7043"), 60.0 * S)
		draw_circle(p + Vector2(0, r * 1.05), r * 0.8, Color(0, 0, 0, 0.25))
		_draw_robot(p, r, str(e["kind"]), float(e["t"]))
		if float(e["maxhp"]) > 3.0:
			var frac: float = clampf(float(e["hp"]) / float(e["maxhp"]), 0.0, 1.0)
			rr(Rect2(p + Vector2(-r, -r * 2.0), Vector2(r * 2.0, 10.0 * S)), Color(0, 0, 0, 0.55), 5.0 * S)
			rr(Rect2(p + Vector2(-r, -r * 2.0), Vector2(r * 2.0 * frac, 10.0 * S)), Color("#ef5350"), 5.0 * S)
	# player + gun
	if invuln <= 0.0 or dashing > 0.0 or fmod(time * 10.0, 1.0) < 0.65:
		draw_circle(player + Vector2(0, 42.0 * S), 40.0 * S, Color(0, 0, 0, 0.25))
		var gun_dir := Vector2(cos(aim_angle), sin(aim_angle))
		draw_line(player + Vector2(0, -14.0 * S), player + Vector2(0, -14.0 * S) + gun_dir * 66.0 * S, Color("#37474f"), 17.0 * S)
		draw_line(player + Vector2(0, -14.0 * S) + gun_dir * 42.0 * S, player + Vector2(0, -14.0 * S) + gun_dir * 72.0 * S, Color("#ffea00"), 9.0 * S)
		_draw_robot(player, 40.0 * S, "player", time)
		if dashing > 0.0:
			draw_arc(player, 66.0 * S, 0, TAU, 40, Color(0, 0.9, 1, 0.8), 5.0 * S)
	for b in bullets:
		var p: Vector2 = b["p"]
		var v: Vector2 = b["v"]
		var c := Color("#ffea00") if bool(b["friendly"]) else Color("#ff5a7a")
		draw_line(p - v.normalized() * 26.0 * S, p, Color(c, 0.5), 7.0 * S)
		draw_circle(p, 7.0 * S, c)
	# twin sticks
	_draw_stick(left_origin if left_active else Vector2(150.0 * S, H - 132.0 * S),
		left_cur if left_active else Vector2(150.0 * S, H - 132.0 * S), left_active, "MOVE")
	_draw_stick(right_origin if right_active else Vector2(W - 170.0 * S, H - 132.0 * S),
		right_cur if right_active else Vector2(W - 170.0 * S, H - 132.0 * S), right_active, "FIRE")
	hud("SCORE  " + str(score), "WAVE  " + str(wave) + "/6")
	chip(Rect2(margin(), top_y() + 66.0 * S, 320.0 * S, 48.0 * S),
		"HP  " + str(int(ceil(player_hp))) + "%   ROBOTS  " + str(enemies.size() + to_spawn), 23.0)
	var frac2: float = clampf(player_hp / 100.0, 0.0, 1.0)
	rr(Rect2(margin() + 14.0 * S, top_y() + 104.0 * S, 292.0 * S, 12.0 * S), Color(0, 0, 0, 0.5), 6.0 * S)
	rr(Rect2(margin() + 14.0 * S, top_y() + 104.0 * S, 292.0 * S * frac2, 12.0 * S), Color("#69f0ae") if frac2 > 0.3 else Color("#ef5350"), 6.0 * S)
	var power_text: String = ""
	if rapid_timer > 0.0:
		power_text += "RAPID " + str(int(ceil(rapid_timer))) + "s  "
	if spread_timer > 0.0:
		power_text += "SPREAD " + str(int(ceil(spread_timer))) + "s"
	if power_text != "":
		chip(Rect2(W - margin() - 368.0 * S, top_y() + 66.0 * S, 300.0 * S, 48.0 * S), power_text, 23.0)
	var dash_label: String = "DASH!" if dash_cd <= 0.0 else "DASH " + str(snappedf(dash_cd, 0.1))
	add_button("dash", _dash_rect(), dash_label, Color("#00b0ff") if dash_cd <= 0.0 else Color(0.25, 0.35, 0.45, 0.9), Color.WHITE, 34.0)

func _draw_stick(base: Vector2, cur: Vector2, active: bool, label: String) -> void:
	draw_circle(base, 74.0 * S, Color(1, 1, 1, 0.09))
	draw_arc(base, 74.0 * S, 0, TAU, 40, Color(1, 1, 1, 0.35), 3.0 * S)
	var knob: Vector2 = base
	if active:
		var off: Vector2 = cur - base
		if off.length() > 58.0 * S:
			off = off.normalized() * 58.0 * S
		knob = base + off
	draw_circle(knob, 35.0 * S, Color(1, 1, 1, 0.32))
	text_center(label, base + Vector2(0, 98.0 * S), 22.0 * S, Color(1, 1, 1, 0.75), 180.0 * S)
