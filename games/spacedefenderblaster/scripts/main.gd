extends "res://scripts/framework.gd"
# Space Defender Blaster — drag ship, auto-fire, alien waves, boss, power-ups.

var ship := Vector2.ZERO
var ship_target := Vector2.ZERO
var hp: int = 3
var bullets: Array = []
var enemy_bullets: Array = []
var enemies: Array = [] # {p, hp, maxhp, kind, t, vx}
var powerups: Array = []
var fire_timer: float = 0.0
var spawn_timer: float = 0.0
var kills: int = 0
var kills_needed: int = 18
var boss_spawned: bool = false
var weapon_timer: float = 0.0
var shield_timer: float = 0.0
var invuln: float = 0.0
var star_scroll: float = 0.0
var dragging: bool = false

func config() -> Dictionary:
	return {
		"title": "Space Defender Blaster",
		"tagline": "Blast the alien waves and face the mothership!",
		"howto": "Drag to fly your ship — cannons fire automatically.\n\nDestroy the wave quota to summon the boss mothership. Grab power-ups for twin cannons and shields. You have 3 hull hearts!",
		"seed": 1010, "sfx_base": 440.0,
		"music_notes": [220.0, 220.0, 261.6, 329.6, 293.7, 246.9],
		"palette": {"bg_top": Color("#050816"), "bg_bottom": Color("#141b3d"), "accent": Color("#00e5ff"), "accent2": Color("#ffd60a"), "panel": Color("#131a38")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	_draw_ship(c + Vector2(0, r * 0.28), r * 0.72)
	_draw_alien(c + Vector2(-r * 0.68, -r * 0.66), r * 0.34, "drone")
	_draw_alien(c + Vector2(r * 0.68, -r * 0.66), r * 0.34, "drone")
	draw_line(c + Vector2(-r * 0.2, -r * 0.35), c + Vector2(-r * 0.55, -r * 0.95), Color("#7bf1d3"), r * 0.09)
	draw_line(c + Vector2(r * 0.2, -r * 0.35), c + Vector2(r * 0.55, -r * 0.95), Color("#7bf1d3"), r * 0.09)

func _draw_ship(c: Vector2, r: float) -> void:
	# wings
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.25, r * 0.1), c + Vector2(-r * 1.05, r * 0.85), c + Vector2(-r * 0.3, r * 0.8)]), Color("#e63946"))
	draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.25, r * 0.1), c + Vector2(r * 1.05, r * 0.85), c + Vector2(r * 0.3, r * 0.8)]), Color("#e63946"))
	# body
	var body := PackedVector2Array([c + Vector2(0, -r * 1.15), c + Vector2(r * 0.42, r * 0.35), c + Vector2(r * 0.3, r * 0.9), c + Vector2(-r * 0.3, r * 0.9), c + Vector2(-r * 0.42, r * 0.35)])
	draw_colored_polygon(body, Color("#e8f4ff"))
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 1.15), c + Vector2(r * 0.2, r * 0.2), c + Vector2(-r * 0.2, r * 0.2)]), Color("#00b4d8"))
	draw_circle(c + Vector2(0, -r * 0.18), r * 0.24, Color("#7fd4f7"))
	draw_circle(c + Vector2(-r * 0.08, -r * 0.28), r * 0.09, Color.WHITE)
	# engine flame
	var fl := r * (0.55 + 0.18 * sin(time * 30.0))
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.2, r * 0.9), c + Vector2(r * 0.2, r * 0.9), c + Vector2(0, r * 0.9 + fl)]), Color(1, 0.6, 0.15, 0.95))
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.1, r * 0.9), c + Vector2(r * 0.1, r * 0.9), c + Vector2(0, r * 0.9 + fl * 0.6)]), Color(1, 0.9, 0.4, 0.95))

func _draw_alien(c: Vector2, r: float, kind: String) -> void:
	if kind == "boss":
		# mothership saucer
		draw_circle(c + Vector2(0, -r * 0.32), r * 0.52, Color("#9b5de5"))
		draw_circle(c + Vector2(0, -r * 0.45), r * 0.3, Color("#c8a7ff"))
		var pts := PackedVector2Array()
		for i in 25:
			var a := float(i) / 24.0 * TAU
			pts.append(c + Vector2(cos(a) * r * 1.45, sin(a) * r * 0.42))
		draw_colored_polygon(pts, Color("#5a189a"))
		for i in 7:
			var lx := lerpf(-r * 1.15, r * 1.15, float(i) / 6.0)
			var blink := 0.5 + 0.5 * sin(time * 6.0 + i * 1.3)
			draw_circle(c + Vector2(lx, r * 0.16), r * 0.11, Color(1, 0.85, 0.3, 0.4 + blink * 0.6))
		draw_circle(c + Vector2(0, -r * 0.5), r * 0.14, Color("#ff2e63"))
		return
	var body := Color("#2ee66b") if kind == "drone" else (Color("#ff7b00") if kind == "weaver" else Color("#ef476f"))
	# saucer / bug body
	draw_circle(c, r * 0.78, body)
	draw_circle(c + Vector2(0, -r * 0.42), r * 0.48, body.lightened(0.25))
	# eyes
	for sx in [-1.0, 1.0]:
		draw_line(c + Vector2(sx * r * 0.3, -r * 0.8), c + Vector2(sx * r * 0.55, -r * 1.2), body.darkened(0.2), r * 0.12)
		draw_circle(c + Vector2(sx * r * 0.58, -r * 1.24), r * 0.17, Color("#ffd60a"))
		draw_circle(c + Vector2(sx * r * 0.34, -r * 0.18), r * 0.2, Color.WHITE)
		draw_circle(c + Vector2(sx * r * 0.34, -r * 0.14), r * 0.1, Color("#14181d"))
	draw_arc(c + Vector2(0, r * 0.34), r * 0.32, 1.15 * PI, 1.85 * PI, 14, Color("#14181d"), r * 0.1)
	if kind == "tank":
		rr(Rect2(c + Vector2(-r * 0.95, r * 0.42), Vector2(r * 1.9, r * 0.34)), Color("#8d6e63"), r * 0.14)

func game_start() -> void:
	ship = Vector2(W / 2.0, H * 0.8)
	ship_target = ship
	hp = 3
	bullets.clear()
	enemy_bullets.clear()
	enemies.clear()
	powerups.clear()
	fire_timer = 0.0
	spawn_timer = 0.6
	kills = 0
	kills_needed = 14 + level * 5
	boss_spawned = false
	weapon_timer = 0.0
	shield_timer = 0.0
	invuln = 0.0
	set_hint("Drag to fly  •  Cannons fire automatically")

func game_press(pos: Vector2) -> void:
	dragging = true
	ship_target = pos + Vector2(0, -70.0 * S)

func game_drag(pos: Vector2, _rel: Vector2) -> void:
	ship_target = pos + Vector2(0, -70.0 * S)

func game_release(_pos: Vector2) -> void:
	dragging = false

func _spawn_enemy() -> void:
	var kind := "drone"
	var roll := rng.randf()
	if roll < 0.2:
		kind = "tank"
	elif roll < 0.5:
		kind = "weaver"
	var hpv := 2.0 + level * 0.6
	if kind == "tank":
		hpv *= 4.0
	enemies.append({
		"p": Vector2(rng.randf_range(70.0 * S, W - 70.0 * S), -70.0 * S),
		"hp": hpv, "maxhp": hpv, "kind": kind, "t": rng.randf_range(0.0, TAU),
		"vy": rng.randf_range(95.0, 150.0) * S * (0.7 if kind == "tank" else 1.0),
		"shoot": rng.randf_range(1.2, 2.6),
	})

func _spawn_boss() -> void:
	boss_spawned = true
	var hpv := 90.0 + level * 45.0
	enemies.append({"p": Vector2(W / 2.0, -120.0 * S), "hp": hpv, "maxhp": hpv, "kind": "boss", "t": 0.0, "vy": 55.0 * S, "shoot": 1.4})
	floater(Vector2(W / 2.0, H * 0.3), "MOTHERSHIP INCOMING!", Color("#ff8fab"))
	play_sfx("lose", 0.7)
	add_shake(8.0)

func game_update(delta: float) -> void:
	star_scroll += 130.0 * S * delta
	# keyboard steering
	var kb := Vector2.ZERO
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		kb.x -= 1.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		kb.x += 1.0
	if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W):
		kb.y -= 1.0
	if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S):
		kb.y += 1.0
	if kb != Vector2.ZERO:
		ship_target = ship + kb * 420.0 * S * delta * 3.0
	ship = ship.lerp(ship_target, 1.0 - exp(-16.0 * delta))
	ship.x = clampf(ship.x, 46.0 * S, W - 46.0 * S)
	ship.y = clampf(ship.y, H * 0.3, bottom_y() - 70.0 * S)
	weapon_timer = maxf(0.0, weapon_timer - delta)
	shield_timer = maxf(0.0, shield_timer - delta)
	invuln = maxf(0.0, invuln - delta)
	# auto fire
	fire_timer -= delta
	if fire_timer <= 0.0:
		fire_timer = 0.17
		if weapon_timer > 0.0:
			bullets.append({"p": ship + Vector2(-24, -34) * S, "v": Vector2(-70, -880) * S})
			bullets.append({"p": ship + Vector2(24, -34) * S, "v": Vector2(70, -880) * S})
			bullets.append({"p": ship + Vector2(0, -52) * S, "v": Vector2(0, -940) * S})
		else:
			bullets.append({"p": ship + Vector2(0, -52) * S, "v": Vector2(0, -920) * S})
		play_sfx("shoot", 1.5)
	# spawning
	if not boss_spawned:
		spawn_timer -= delta
		if spawn_timer <= 0.0 and kills + enemies.size() < kills_needed:
			_spawn_enemy()
			spawn_timer = maxf(0.5, 1.15 - level * 0.07)
		if kills >= kills_needed:
			_spawn_boss()
	for b in bullets:
		b["p"] = Vector2(b["p"]) + Vector2(b["v"]) * delta
	bullets = bullets.filter(func(b): return Vector2(b["p"]).y > -60.0 * S)
	for e in enemies:
		e["t"] = float(e["t"]) + delta
		var p: Vector2 = e["p"]
		if e["kind"] == "boss":
			p.y = minf(p.y + float(e["vy"]) * delta, top_y() + 210.0 * S)
			p.x = W / 2.0 + sin(float(e["t"]) * 0.55) * W * 0.26
			e["shoot"] = float(e["shoot"]) - delta
			if float(e["shoot"]) <= 0.0 and p.y > 60.0 * S:
				e["shoot"] = maxf(0.85, 1.7 - level * 0.1)
				for a in [-0.42, -0.21, 0.0, 0.21, 0.42]:
					enemy_bullets.append({"p": p + Vector2(0, 40.0 * S), "v": Vector2(sin(a), cos(a)) * 330.0 * S})
				play_sfx("shoot", 0.7)
		else:
			p.y += float(e["vy"]) * delta
			if e["kind"] == "weaver":
				p.x += sin(float(e["t"]) * 3.4) * 210.0 * S * delta
			e["shoot"] = float(e["shoot"]) - delta
			if float(e["shoot"]) <= 0.0 and p.y > 40.0 * S and p.y < ship.y - 120.0 * S:
				e["shoot"] = rng.randf_range(1.8, 3.0)
				var dir := (ship - p).normalized()
				enemy_bullets.append({"p": p + Vector2(0, 30.0 * S), "v": dir * 300.0 * S})
		e["p"] = p
		# ram player
		var er := (120.0 if e["kind"] == "boss" else 44.0) * S
		if invuln <= 0.0 and p.distance_to(ship) < er + 36.0 * S:
			_damage_player()
			if e["kind"] != "boss":
				e["hp"] = 0.0
	enemies = enemies.filter(func(e): return Vector2(e["p"]).y < H + 130.0 * S)
	# bullets vs enemies
	for b in bullets:
		for e in enemies:
			if float(e["hp"]) <= 0.0:
				continue
			var er := (125.0 if e["kind"] == "boss" else 46.0) * S
			if Vector2(b["p"]).distance_to(Vector2(e["p"])) < er:
				b["dead"] = true
				e["hp"] = float(e["hp"]) - 1.0
				burst(Vector2(b["p"]), Color("#7bf1d3"), 4, 130.0)
				if float(e["hp"]) <= 0.0:
					_kill_enemy(e)
				break
	bullets = bullets.filter(func(b): return not b.get("dead", false))
	enemies = enemies.filter(func(e): return float(e["hp"]) > 0.0)
	for b in enemy_bullets:
		b["p"] = Vector2(b["p"]) + Vector2(b["v"]) * delta
		if invuln <= 0.0 and Vector2(b["p"]).distance_to(ship) < 40.0 * S:
			b["dead"] = true
			_damage_player()
	enemy_bullets = enemy_bullets.filter(func(b): return not b.get("dead", false) and Vector2(b["p"]).y < H + 60.0 * S and Vector2(b["p"]).x > -60.0 * S and Vector2(b["p"]).x < W + 60.0 * S)
	for pu in powerups:
		pu["p"] = Vector2(pu["p"]) + Vector2(0, 165.0 * S) * delta
		if Vector2(pu["p"]).distance_to(ship) < 62.0 * S:
			pu["dead"] = true
			if pu["kind"] == "weapon":
				weapon_timer = 9.0
				floater(ship + Vector2(0, -90.0 * S), "TRIPLE CANNONS!", col("accent2"))
			else:
				shield_timer = 8.0
				floater(ship + Vector2(0, -90.0 * S), "SHIELD UP!", col("accent"))
			play_sfx("win", 1.35)
	powerups = powerups.filter(func(pu): return not pu.get("dead", false) and Vector2(pu["p"]).y < H + 80.0 * S)

func _kill_enemy(e: Dictionary) -> void:
	var p: Vector2 = e["p"]
	if e["kind"] == "boss":
		add_score(500)
		add_shake(16.0)
		play_sfx("explode", 0.75)
		for i in 6:
			burst(p + Vector2(rng.randf_range(-110, 110), rng.randf_range(-40, 40)) * S, [Color("#ff8fab"), col("accent2"), col("accent")][i % 3], 22, 360.0)
		finish_game(true, "Mothership destroyed! The sector is safe… until the next wave.", "Sector Saved!")
		return
	kills += 1
	var pts := 30 if e["kind"] == "tank" else 15
	add_score(pts)
	play_sfx("explode", 1.35)
	burst(p, Color("#ffb703"), 16, 300.0)
	floater(p, "+" + str(pts), col("accent2"))
	if rng.randf() < 0.13:
		powerups.append({"p": p, "kind": "weapon" if rng.randf() < 0.6 else "shield"})

func _damage_player() -> void:
	if shield_timer > 0.0:
		shield_timer = 0.0
		invuln = 1.4
		play_sfx("hit", 1.3)
		floater(ship + Vector2(0, -90.0 * S), "SHIELD DOWN!", col("accent"))
		return
	hp -= 1
	invuln = 1.6
	add_shake(13.0)
	play_sfx("explode", 1.0)
	burst(ship, Color("#ff6b6b"), 24, 340.0)
	if hp <= 0:
		finish_game(false, "Your ship was blasted after " + str(kills) + " kills. The aliens advance…")

func setup_demo() -> void:
	score = 460
	kills = 11
	hp = 3
	weapon_timer = 6.0
	shield_timer = 5.0
	ship = Vector2(W * 0.5, H * 0.78)
	ship_target = ship
	var kinds := ["drone", "weaver", "tank", "drone", "weaver", "drone"]
	for i in kinds.size():
		enemies.append({"p": Vector2(W * (0.16 + 0.14 * i), H * (0.2 + 0.07 * float(i % 3))), "hp": 3.0, "maxhp": 5.0, "kind": kinds[i], "t": float(i), "vy": 110.0 * S, "shoot": 2.0})
	for i in 6:
		bullets.append({"p": ship + Vector2((i % 3 - 1) * 26.0 * S, -90.0 * S - i * 74.0 * S), "v": Vector2(0, -900) * S})
	enemy_bullets.append({"p": Vector2(W * 0.34, H * 0.52), "v": Vector2(40, 300) * S})
	enemy_bullets.append({"p": Vector2(W * 0.68, H * 0.46), "v": Vector2(-30, 300) * S})
	powerups.append({"p": Vector2(W * 0.74, H * 0.62), "kind": "weapon"})

func game_draw() -> void:
	# scrolling starfield + nebula
	draw_circle(Vector2(W * 0.22, H * 0.24), 170.0 * S, Color(0.45, 0.2, 0.8, 0.16))
	draw_circle(Vector2(W * 0.82, H * 0.58), 200.0 * S, Color(0.1, 0.5, 0.8, 0.14))
	var r := RandomNumberGenerator.new()
	r.seed = 777
	for i in 90:
		var x := r.randf() * W
		var y := fmod(r.randf() * H + star_scroll * r.randf_range(0.4, 1.3), H)
		var rad := r.randf_range(1.2, 3.2) * S
		draw_circle(Vector2(x, y), rad, Color(1, 1, 1, r.randf_range(0.35, 0.95)))
	for pu in powerups:
		var p: Vector2 = pu["p"]
		var c := col("accent2") if pu["kind"] == "weapon" else col("accent")
		draw_circle(p, 34.0 * S, Color(c, 0.28))
		rr(Rect2(p - Vector2(24, 24) * S, Vector2(48, 48) * S), Color(0, 0, 0, 0.55), 12.0 * S, c, 3)
		text_center("W" if pu["kind"] == "weapon" else "S", p, 32.0 * S, c, 60.0 * S)
	for e in enemies:
		var p: Vector2 = e["p"]
		var rad := (118.0 if e["kind"] == "boss" else 46.0) * S
		_draw_alien(p, rad * 0.82, str(e["kind"]))
		if e["kind"] == "boss" or e["kind"] == "tank":
			var frac := clampf(float(e["hp"]) / float(e["maxhp"]), 0.0, 1.0)
			var bw := rad * 1.7
			rr(Rect2(p + Vector2(-bw / 2.0, -rad * 1.25), Vector2(bw, 11.0 * S)), Color(0, 0, 0, 0.55), 5.0 * S)
			rr(Rect2(p + Vector2(-bw / 2.0, -rad * 1.25), Vector2(bw * frac, 11.0 * S)), Color("#ff2e63"), 5.0 * S)
	for b in bullets:
		var p: Vector2 = b["p"]
		draw_line(p + Vector2(0, 22.0 * S), p, Color(0.48, 0.95, 0.83, 0.5), 9.0 * S)
		draw_line(p + Vector2(0, 18.0 * S), p, Color.WHITE, 4.5 * S)
	for b in enemy_bullets:
		var p: Vector2 = b["p"]
		draw_circle(p, 13.0 * S, Color(1, 0.25, 0.4, 0.35))
		draw_circle(p, 7.5 * S, Color("#ff5a7a"))
	if invuln <= 0.0 or fmod(time * 10.0, 1.0) < 0.65:
		_draw_ship(ship, 52.0 * S)
		if shield_timer > 0.0:
			draw_arc(ship, 78.0 * S, 0, TAU, 44, Color(col("accent"), 0.8), 5.0 * S)
	hud("SCORE  " + str(score), "KILLS  " + str(mini(kills, kills_needed)) + "/" + str(kills_needed) if not boss_spawned else "BOSS!")
	for i in hp:
		_draw_ship(Vector2(margin() + 30.0 * S + i * 56.0 * S, top_y() + 102.0 * S), 20.0 * S)
