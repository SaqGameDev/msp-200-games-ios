extends "res://scripts/framework.gd"
# Zombie Highway Defense — lane barricade defense, magazine/reload, headshots.

var zombies: Array = [] # {p, hp, maxhp, kind, lane, t, spit}
var globs: Array = [] # spitter projectiles {p, v}
var aim := Vector2.ZERO
var barricade_hp: float = 100.0
var mag: int = 8
var mag_size: int = 8
var reloading: float = 0.0
var fire_cd: float = 0.0
var wave: int = 1
var to_spawn: int = 0
var spawn_timer: float = 0.0
var phase: String = "fight" # fight / repair
var muzzle: float = 0.0
var repair_points: int = 0

func config() -> Dictionary:
	return {
		"title": "Zombie Highway Defense",
		"tagline": "Hold the barricade! Headshots poof them instantly!",
		"howto": "Cartoon zombies shamble down 4 highway lanes toward your barricade. Drag to aim the crosshair, tap a zombie or press FIRE to shoot.\n\nHeadshots poof zombies instantly for bonus points. Watch your magazine — press RELOAD before it runs dry! Runners are fast, helmet tanks are tough, and spitters lob goo at the barricade from range.\n\nSurvive 6 waves. Between waves spend repair points on barricade repairs or a bigger magazine.",
		"seed": 16161, "sfx_base": 330.0,
		"music_notes": [196.0, 196.0, 233.1, 196.0, 174.6, 196.0],
		"palette": {"bg_top": Color("#1b2a1e"), "bg_bottom": Color("#2e4630"), "accent": Color("#8bc34a"), "accent2": Color("#ffd60a"), "panel": Color("#22301f")},
		"over_demo": "The barricade fell on wave 4. Reload earlier and aim for heads!",
	}

func _lane_x(lane: int) -> float:
	return W * (0.20 + 0.20 * float(lane))

func _barricade_y() -> float:
	return H - 128.0 * S

func draw_emblem(c: Vector2, r: float) -> void:
	_draw_zombie(c + Vector2(-r * 0.35, -r * 0.25), r * 0.55, "normal", 1.0)
	_draw_zombie(c + Vector2(r * 0.45, -r * 0.45), r * 0.45, "tank", 2.0)
	for i in 4:
		var x: float = c.x - r * 0.95 + float(i) * r * 0.5
		rr(Rect2(x, c.y + r * 0.42, r * 0.42, r * 0.3), Color("#c97b3f"), r * 0.05, Color("#7a4a21"), 2)
	draw_arc(c + Vector2(r * 0.1, -r * 0.3), r * 0.3, 0, TAU, 32, Color("#ffd60a"), r * 0.06)
	draw_line(c + Vector2(r * 0.1, -r * 0.72), c + Vector2(r * 0.1, -r * 0.48), Color("#ffd60a"), r * 0.06)
	draw_line(c + Vector2(r * 0.1, -r * 0.12), c + Vector2(r * 0.1, r * 0.12), Color("#ffd60a"), r * 0.06)
	draw_line(c + Vector2(-r * 0.32, -r * 0.3), c + Vector2(-r * 0.08, -r * 0.3), Color("#ffd60a"), r * 0.06)
	draw_line(c + Vector2(r * 0.28, -r * 0.3), c + Vector2(r * 0.52, -r * 0.3), Color("#ffd60a"), r * 0.06)

func _draw_zombie(p: Vector2, r: float, kind: String, t: float) -> void:
	var sway: float = sin(t * 5.0) * r * 0.08
	var skin := Color("#9ccc65")
	var shirt := Color("#7e57c2")
	if kind == "runner":
		skin = Color("#c0ca33")
		shirt = Color("#ef5350")
	elif kind == "tank":
		skin = Color("#7cb342")
		shirt = Color("#546e7a")
	elif kind == "spitter":
		skin = Color("#26a69a")
		shirt = Color("#ffb300")
	# legs shuffling
	var step: float = sin(t * 6.0) * r * 0.22
	rr(Rect2(p + Vector2(-r * 0.42 + step, r * 0.55), Vector2(r * 0.34, r * 0.62)), Color("#37474f"), r * 0.1)
	rr(Rect2(p + Vector2(r * 0.08 - step, r * 0.55), Vector2(r * 0.34, r * 0.62)), Color("#37474f"), r * 0.1)
	# body
	rr(Rect2(p + Vector2(-r * 0.62 + sway, -r * 0.15), Vector2(r * 1.24, r * 0.85)), shirt, r * 0.28)
	# arms reaching forward (down-screen)
	var reach: float = r * (0.95 + 0.12 * sin(t * 4.0))
	draw_line(p + Vector2(-r * 0.55 + sway, r * 0.1), p + Vector2(-r * 0.75, reach), skin, r * 0.3)
	draw_line(p + Vector2(r * 0.55 + sway, r * 0.1), p + Vector2(r * 0.75, reach), skin, r * 0.3)
	draw_circle(p + Vector2(-r * 0.75, reach), r * 0.19, skin)
	draw_circle(p + Vector2(r * 0.75, reach), r * 0.19, skin)
	# head
	var head: Vector2 = p + Vector2(sway, -r * 0.62)
	draw_circle(head, r * 0.52, skin)
	draw_circle(head + Vector2(-r * 0.2, -r * 0.05), r * 0.13, Color.WHITE)
	draw_circle(head + Vector2(r * 0.2, -r * 0.05), r * 0.13, Color.WHITE)
	draw_circle(head + Vector2(-r * 0.2, 0), r * 0.06, Color("#263238"))
	draw_circle(head + Vector2(r * 0.2, 0), r * 0.06, Color("#263238"))
	draw_arc(head + Vector2(0, r * 0.28), r * 0.2, 1.15 * PI, 1.85 * PI, 12, Color("#33691e"), r * 0.07)
	if kind == "spitter":
		draw_circle(head + Vector2(0, r * 0.3), r * 0.16, Color("#69f0ae"))
	if kind == "tank":
		draw_arc(head, r * 0.58, PI, TAU, 20, Color("#90a4ae"), r * 0.34)
		rr(Rect2(head + Vector2(-r * 0.62, -r * 0.12), Vector2(r * 1.24, r * 0.16)), Color("#78909c"), r * 0.06)
	if kind == "runner":
		rr(Rect2(head + Vector2(-r * 0.52, -r * 0.52), Vector2(r * 1.04, r * 0.2)), Color("#ffd60a"), r * 0.08)

func game_start() -> void:
	zombies.clear()
	globs.clear()
	barricade_hp = 100.0
	mag_size = 8
	mag = mag_size
	reloading = 0.0
	fire_cd = 0.0
	wave = 1
	repair_points = 0
	aim = Vector2(W / 2.0, H * 0.4)
	_start_wave()
	set_hint("Drag to aim • Tap a zombie or FIRE • Headshots poof!")

func _start_wave() -> void:
	phase = "fight"
	to_spawn = 6 + wave * 3
	spawn_timer = 0.8
	floater(Vector2(W / 2.0, H * 0.3), "WAVE " + str(wave), col("accent2"))

func _spawn() -> void:
	var lane: int = rng.randi_range(0, 3)
	var roll: float = rng.randf()
	var kind := "normal"
	var hpv := 2.0
	var speed: float = rng.randf_range(34.0, 48.0) + float(wave) * 5.0
	if wave >= 2 and roll < 0.22:
		kind = "runner"
		hpv = 1.0
		speed *= 2.1
	elif wave >= 3 and roll < 0.38:
		kind = "spitter"
		hpv = 3.0
		speed *= 0.8
	elif wave >= 2 and roll < 0.52:
		kind = "tank"
		hpv = 7.0 + float(wave)
		speed *= 0.55
	zombies.append({"p": Vector2(_lane_x(lane) + rng.randf_range(-30.0, 30.0) * S, -70.0 * S),
		"hp": hpv, "maxhp": hpv, "kind": kind, "lane": lane, "t": rng.randf_range(0.0, TAU),
		"speed": speed * S, "spit": rng.randf_range(1.5, 2.5), "r": (54.0 if kind == "tank" else 44.0) * S})

func game_press(pos: Vector2) -> void:
	aim = pos
	# tapping directly on a zombie shoots it
	for z in zombies:
		if pos.distance_to(Vector2(z["p"])) < float(z["r"]) * 1.5:
			_shoot()
			return

func game_drag(pos: Vector2, _rel: Vector2) -> void:
	aim = pos

func game_key(keycode: int, pressed: bool) -> void:
	if not pressed:
		return
	if keycode == KEY_SPACE:
		_shoot()
	elif keycode == KEY_R:
		_reload()

func game_button(id: String) -> bool:
	if id == "fire":
		_shoot()
		return true
	if id == "reload":
		_reload()
		return true
	if id == "repair" and phase == "repair":
		barricade_hp = minf(100.0, barricade_hp + 35.0)
		play_sfx("coin")
		_next_wave()
		return true
	if id == "ammo" and phase == "repair":
		mag_size += 2
		mag = mag_size
		play_sfx("coin")
		_next_wave()
		return true
	return false

func _next_wave() -> void:
	wave += 1
	_start_wave()

func _reload() -> void:
	if reloading > 0.0 or mag == mag_size:
		return
	reloading = 1.15
	play_sfx("bounce", 0.8)

func _shoot() -> void:
	if phase != "fight" or fire_cd > 0.0:
		return
	if reloading > 0.0:
		return
	if mag <= 0:
		play_sfx("click", 0.7)
		_reload()
		return
	mag -= 1
	fire_cd = 0.22
	muzzle = 0.08
	play_sfx("shoot", 1.1)
	if mag == 0:
		_reload()
	# find zombie under crosshair (closest)
	var best_z: Dictionary = {}
	var best_d: float = 1e9
	for z in zombies:
		var d: float = aim.distance_to(Vector2(z["p"]) + Vector2(0, -float(z["r"]) * 0.2))
		if d < float(z["r"]) * 1.45 and d < best_d:
			best_d = d
			best_z = z
	if best_z.is_empty():
		burst(aim, Color(1, 1, 1, 0.7), 4, 90.0)
		return
	var p: Vector2 = best_z["p"]
	var r: float = float(best_z["r"])
	var head: Vector2 = p + Vector2(0, -r * 0.62)
	var kind: String = str(best_z["kind"])
	if aim.distance_to(head) < r * 0.55:
		if kind == "tank":
			best_z["hp"] = float(best_z["hp"]) - 3.0
			floater(head, "HELMET CLANG!", Color("#cfd8dc"))
			play_sfx("hit", 1.6)
			burst(head, Color("#ffd60a"), 10, 220.0)
		else:
			best_z["hp"] = 0.0
			add_score(50)
			floater(head, "HEADSHOT +50", col("accent2"))
			play_sfx("pop", 1.4)
	else:
		best_z["hp"] = float(best_z["hp"]) - 1.0
		play_sfx("hit")
		burst(aim, Color("#aed581"), 6, 160.0)
	if float(best_z["hp"]) <= 0.0:
		_poosh(best_z)

func _poosh(z: Dictionary) -> void:
	var p: Vector2 = z["p"]
	var kind: String = str(z["kind"])
	var pts: int = 20
	if kind == "runner":
		pts = 30
	elif kind == "tank":
		pts = 80
	elif kind == "spitter":
		pts = 45
	add_score(pts)
	burst(p, Color("#9ccc65"), 18, 280.0)
	burst(p, Color("#ffd60a"), 8, 200.0)
	floater(p, "+" + str(pts), Color.WHITE)
	play_sfx("explode", 1.5)

func game_update(delta: float) -> void:
	fire_cd = maxf(0.0, fire_cd - delta)
	muzzle = maxf(0.0, muzzle - delta)
	if reloading > 0.0:
		reloading -= delta
		if reloading <= 0.0:
			mag = mag_size
			play_sfx("bounce", 1.3)
	if phase == "fight":
		if to_spawn > 0:
			spawn_timer -= delta
			if spawn_timer <= 0.0 and zombies.size() < 22:
				_spawn()
				to_spawn -= 1
				spawn_timer = maxf(0.45, 1.5 - float(wave) * 0.16)
		elif zombies.is_empty():
			if wave >= 6:
				finish_game(true, "All 6 waves poofed! The highway is clear and the barricade still stands.", "Highway Saved!")
				return
			repair_points += 1
			phase = "repair"
			add_score(100)
			floater(Vector2(W / 2.0, H * 0.35), "WAVE CLEAR +100", col("accent2"))
			play_sfx("win", 1.2)
	for z in zombies:
		z["t"] = float(z["t"]) + delta
		var p: Vector2 = z["p"]
		var kind: String = str(z["kind"])
		var stop_y: float = _barricade_y() - 40.0 * S
		if kind == "spitter":
			stop_y = H * 0.42
		if p.y < stop_y:
			p.y += float(z["speed"]) * delta
			p.x += sin(float(z["t"]) * 2.2) * 14.0 * S * delta
		else:
			# attacking
			if kind == "spitter":
				z["spit"] = float(z["spit"]) - delta
				if float(z["spit"]) <= 0.0:
					z["spit"] = rng.randf_range(2.2, 3.2)
					var target := Vector2(p.x + rng.randf_range(-60.0, 60.0) * S, _barricade_y())
					globs.append({"p": p + Vector2(0, -20.0 * S), "v": (target - p) * 0.85 + Vector2(0, -160.0 * S)})
					play_sfx("splash", 1.3)
			else:
				barricade_hp -= delta * (2.2 if kind == "tank" else 1.1)
				if rng.randf() < delta * 2.0:
					burst(Vector2(p.x, _barricade_y()), Color("#c97b3f"), 4, 120.0)
					play_sfx("hit", 0.7)
					add_shake(2.5)
		z["p"] = p
	zombies = zombies.filter(func(z): return float(z["hp"]) > 0.0)
	for g in globs:
		g["v"] = Vector2(g["v"]) + Vector2(0, 520.0 * S) * delta
		g["p"] = Vector2(g["p"]) + Vector2(g["v"]) * delta
		if Vector2(g["p"]).y >= _barricade_y():
			g["dead"] = true
			barricade_hp -= 4.0
			burst(Vector2(g["p"]), Color("#69f0ae"), 12, 200.0)
			play_sfx("splash")
			add_shake(3.0)
	globs = globs.filter(func(g): return not g.get("dead", false))
	if barricade_hp <= 0.0:
		barricade_hp = 0.0
		add_shake(14.0)
		finish_game(false, "The barricade crumbled on wave " + str(wave) + ". Aim for heads and reload early!")

func setup_demo() -> void:
	score = 640
	wave = 3
	barricade_hp = 72.0
	mag = 5
	to_spawn = 9
	var kinds: Array = ["normal", "runner", "tank", "spitter", "normal", "normal"]
	for i in kinds.size():
		var kind: String = str(kinds[i])
		var hpv: float = 8.0 if kind == "tank" else 2.0
		zombies.append({"p": Vector2(_lane_x(i % 4), H * (0.22 + 0.13 * float(i % 3))), "hp": hpv, "maxhp": hpv,
			"kind": kind, "lane": i % 4, "t": float(i) * 1.3, "speed": 40.0 * S, "spit": 2.0,
			"r": (54.0 if kind == "tank" else 44.0) * S})
	aim = Vector2(_lane_x(2), H * 0.3)
	globs.append({"p": Vector2(W * 0.62, H * 0.55), "v": Vector2(30, 120) * S})

func game_draw() -> void:
	# highway: asphalt + 4 lanes
	var road_l: float = W * 0.08
	var road_r: float = W * 0.92
	draw_rect(Rect2(road_l, 0, road_r - road_l, H), Color("#3d444b"))
	draw_rect(Rect2(0, 0, road_l, H), Color("#2e5d33"))
	draw_rect(Rect2(road_r, 0, W - road_r, H), Color("#2e5d33"))
	for lane in 5:
		var x: float = road_l + (road_r - road_l) * float(lane) / 4.0
		var colr := Color("#ffd60a") if lane == 0 or lane == 4 else Color(1, 1, 1, 0.75)
		for i in 9:
			var y: float = fmod(float(i) * 96.0 * S, H)
			draw_rect(Rect2(x - 4.0 * S, y, 8.0 * S, 52.0 * S), colr)
	# wrecked cartoon cars at sides
	for i in 3:
		var cp := Vector2(W * (0.045 if i % 2 == 0 else 0.955), H * (0.25 + 0.28 * float(i)))
		rr(Rect2(cp - Vector2(30, 52) * S, Vector2(60, 104) * S), [Color("#ef5350"), Color("#42a5f5"), Color("#ffa726")][i], 14.0 * S)
		rr(Rect2(cp - Vector2(22, 26) * S, Vector2(44, 48) * S), Color("#b3e5fc"), 8.0 * S)
	# zombies sorted by y
	var sorted: Array = zombies.duplicate()
	sorted.sort_custom(func(a, b): return Vector2(a["p"]).y < Vector2(b["p"]).y)
	for z in sorted:
		var p: Vector2 = z["p"]
		var r: float = float(z["r"])
		draw_circle(p + Vector2(0, r * 1.15), r * 0.75, Color(0, 0, 0, 0.25))
		_draw_zombie(p, r, str(z["kind"]), float(z["t"]))
		if float(z["maxhp"]) > 2.0:
			var frac: float = clampf(float(z["hp"]) / float(z["maxhp"]), 0.0, 1.0)
			rr(Rect2(p + Vector2(-r * 0.7, -r * 1.5), Vector2(r * 1.4, 10.0 * S)), Color(0, 0, 0, 0.55), 5.0 * S)
			rr(Rect2(p + Vector2(-r * 0.7, -r * 1.5), Vector2(r * 1.4 * frac, 10.0 * S)), Color("#8bc34a"), 5.0 * S)
	for g in globs:
		draw_circle(Vector2(g["p"]), 15.0 * S, Color("#69f0ae"))
		draw_circle(Vector2(g["p"]) + Vector2(-4, -4) * S, 6.0 * S, Color.WHITE)
	# barricade
	var by: float = _barricade_y()
	for i in 10:
		var x: float = road_l + float(i) * (road_r - road_l) / 10.0
		var shade := Color("#c97b3f") if i % 2 == 0 else Color("#b06a30")
		rr(Rect2(x + 3.0 * S, by, (road_r - road_l) / 10.0 - 6.0 * S, 62.0 * S), shade, 8.0 * S, Color("#7a4a21"), 2)
		draw_line(Vector2(x + 8.0 * S, by + 8.0 * S), Vector2(x + (road_r - road_l) / 10.0 - 8.0 * S, by + 54.0 * S), Color("#7a4a21"), 5.0 * S)
	# defender blaster at bottom center pointing at aim
	var gun := Vector2(W / 2.0, H - 34.0 * S)
	var dir: Vector2 = (aim - gun).normalized()
	draw_line(gun, gun + dir * 74.0 * S, Color("#263238"), 20.0 * S)
	draw_line(gun + dir * 50.0 * S, gun + dir * 84.0 * S, Color("#546e7a"), 12.0 * S)
	if muzzle > 0.0:
		draw_circle(gun + dir * 96.0 * S, 22.0 * S, Color(1, 0.8, 0.25, 0.9))
		draw_circle(gun + dir * 96.0 * S, 11.0 * S, Color.WHITE)
	draw_circle(gun, 30.0 * S, Color("#37474f"))
	draw_circle(gun + Vector2(0, -16.0 * S), 17.0 * S, Color("#ffcc80"))
	rr(Rect2(gun + Vector2(-19, -36) * S, Vector2(38, 14) * S), Color("#8bc34a"), 6.0 * S)
	# crosshair
	if phase == "fight":
		draw_arc(aim, 30.0 * S, 0, TAU, 36, Color("#ffd60a"), 4.0 * S)
		draw_circle(aim, 4.0 * S, Color("#ffd60a"))
		for d in [Vector2(0, -1), Vector2(0, 1), Vector2(-1, 0), Vector2(1, 0)]:
			draw_line(aim + d * 36.0 * S, aim + d * 50.0 * S, Color("#ffd60a"), 4.0 * S)
	hud("SCORE  " + str(score), "WAVE  " + str(wave) + "/6")
	# barricade HP + magazine chips
	chip(Rect2(margin(), top_y() + 66.0 * S, 300.0 * S, 48.0 * S), "BARRICADE  " + str(int(ceil(barricade_hp))) + "%", 24.0)
	var hp_frac: float = clampf(barricade_hp / 100.0, 0.0, 1.0)
	rr(Rect2(margin() + 14.0 * S, top_y() + 104.0 * S, 272.0 * S, 12.0 * S), Color(0, 0, 0, 0.5), 6.0 * S)
	rr(Rect2(margin() + 14.0 * S, top_y() + 104.0 * S, 272.0 * S * hp_frac, 12.0 * S), Color("#8bc34a") if hp_frac > 0.3 else Color("#ef5350"), 6.0 * S)
	var mag_text: String = "RELOADING..." if reloading > 0.0 else "AMMO  " + str(mag) + "/" + str(mag_size)
	chip(Rect2(W - margin() - 308.0 * S, top_y() + 66.0 * S, 240.0 * S, 48.0 * S), mag_text, 24.0)
	for i in mag_size:
		var bx: float = W - margin() - 292.0 * S + float(i) * 26.0 * S
		if bx < W - margin() - 80.0 * S:
			rr(Rect2(bx, top_y() + 120.0 * S, 16.0 * S, 30.0 * S), Color("#ffd60a") if i < mag else Color(1, 1, 1, 0.25), 4.0 * S)
	if phase == "repair":
		var pw: float = 640.0 * S
		panel(Rect2(W / 2.0 - pw / 2.0, H * 0.3, pw, 240.0 * S))
		text_center("WAVE CLEAR!", Vector2(W / 2.0, H * 0.3 + 52.0 * S), 42.0 * S, Color.WHITE, pw)
		text_center("Spend your repair point:", Vector2(W / 2.0, H * 0.3 + 100.0 * S), 27.0 * S, Color(1, 1, 1, 0.9), pw)
		add_button("repair", Rect2(W / 2.0 - pw / 2.0 + 30.0 * S, H * 0.3 + 132.0 * S, 275.0 * S, 78.0 * S), "REPAIR +35%", Color("#8bc34a"), Color.WHITE, 27.0)
		add_button("ammo", Rect2(W / 2.0 + 15.0 * S, H * 0.3 + 132.0 * S, 275.0 * S, 78.0 * S), "MAGAZINE +2", Color("#fb8c00"), Color.WHITE, 27.0)
	else:
		add_button("reload", Rect2(margin(), bottom_y() - 84.0 * S, 210.0 * S, 78.0 * S), "RELOAD", Color("#546e7a"), Color.WHITE, 30.0)
		add_button("fire", Rect2(W - margin() - 230.0 * S, bottom_y() - 96.0 * S, 230.0 * S, 90.0 * S), "FIRE!", Color("#e53935"), Color.WHITE, 40.0)
