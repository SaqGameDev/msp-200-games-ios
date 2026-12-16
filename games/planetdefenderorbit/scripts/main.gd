extends "res://scripts/framework.gd"
# Planet Defender Orbit — orbit a shield-turret around the planet and blast spiralling asteroids.

var turret_a: float = -PI / 2.0
var target_a: float = -PI / 2.0
var firing: bool = false
var fire_cd: float = 0.0
var bullets: Array = [] # {p,v}
var rocks: Array = [] # {a,r,vr,va,size,hp,comet,seed}
var hp: float = 100.0
var shield_energy: float = 100.0
var kills: int = 0
var needed: int = 16
var spawned: int = 0
var spawn_t: float = 0.0
var combo: int = 0
var combo_t: float = 0.0
var best_combo: int = 0
var keys_held: Dictionary = {}
var planet_hit_flash: float = 0.0

func config() -> Dictionary:
	return {
		"title": "Planet Defender Orbit",
		"tagline": "One turret. One shield. A sky full of rocks!",
		"howto": "Drag around the planet (or use ◀ ▶ keys) to swing your shield-turret into position. Hold to fire outward — SPACE works too.\n\nAsteroids spiral in from every side. Your shield arc blocks debris, but it drains energy. Comets split into three when blasted!\n\nDestroy the wave quota before the planet's health hits zero. Consecutive hits build your combo multiplier.",
		"seed": 7005, "sfx_base": 392.0,
		"music_notes": [220.0, 261.6, 311.1, 392.0, 311.1, 261.6],
		"palette": {"bg_top": Color("#0a0620"), "bg_bottom": Color("#241254"), "accent": Color("#38e1ff"), "accent2": Color("#ffd60a"), "panel": Color("#1a0f3d")},
	}

func center() -> Vector2:
	return Vector2(W * 0.5, H * 0.47)

func planet_r() -> float:
	return 96.0 * S

func turret_pos() -> Vector2:
	return center() + Vector2(cos(turret_a), sin(turret_a)) * (planet_r() + 34.0 * S)

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#150b38"))
	_draw_planet(c, r * 0.58)
	draw_arc(c, r * 0.80, -2.5, -0.65, 36, Color(col("accent"), 0.9), r * 0.07)
	var tp := c + Vector2(cos(-1.57), sin(-1.57)) * r * 0.80
	_draw_turret(tp, -1.57, r * 0.30)
	for o in [Vector2(0.82, -0.72), Vector2(-0.88, -0.4), Vector2(0.9, 0.55)]:
		_draw_rock(c + o * r, r * 0.20, o.x * 7.0, false)
	draw_line(tp + Vector2(0, -r * 0.3), tp + Vector2(r * 0.1, -r * 0.78), Color(col("accent2")), r * 0.06)

func _draw_planet(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.10, Color(0.35, 0.75, 1.0, 0.22))
	draw_circle(c, r, Color("#1d7fc4"))
	# continents (seeded blobs, clipped by drawing inside radius)
	var blobs := [Vector2(-0.38, -0.30), Vector2(0.30, -0.48), Vector2(0.48, 0.18), Vector2(-0.18, 0.42), Vector2(-0.58, 0.22), Vector2(0.08, -0.05)]
	for i in blobs.size():
		var bp: Vector2 = c + blobs[i] * r
		draw_circle(bp, r * (0.30 - 0.03 * float(i % 3)), Color("#2a9d5f"))
		draw_circle(bp + Vector2(r * 0.16, r * 0.10), r * 0.18, Color("#35b96e"))
	# polar caps + clouds + terminator shading
	draw_circle(c + Vector2(0, -r * 0.88), r * 0.34, Color(1, 1, 1, 0.9))
	draw_circle(c + Vector2(0, r * 0.90), r * 0.30, Color(1, 1, 1, 0.85))
	for i in 5:
		var a := time * 0.05 + i * 1.35
		var cp := c + Vector2(cos(a) * 0.55, sin(a * 1.7) * 0.55) * r
		rr(Rect2(cp + Vector2(-r * 0.30, -r * 0.07), Vector2(r * 0.6, r * 0.14)), Color(1, 1, 1, 0.55), r * 0.07)
	draw_arc(c, r * 0.99, -0.9, 1.25, 40, Color(0.02, 0.05, 0.18, 0.35), r * 0.34)
	if planet_hit_flash > 0.0:
		draw_circle(c, r, Color(1.0, 0.3, 0.25, planet_hit_flash * 0.45))

func _draw_turret(p: Vector2, a: float, s: float) -> void:
	var dirv := Vector2(cos(a), sin(a))
	var side := Vector2(-dirv.y, dirv.x)
	# orbital sled
	rr(Rect2(p - Vector2(s, s * 0.55), Vector2(s * 2.0, s * 1.1)), Color("#546e7a"), s * 0.4, Color(0, 0, 0, 0.4), 2)
	draw_circle(p, s * 0.52, Color("#37474f"))
	draw_circle(p, s * 0.38, col("accent"))
	# twin barrels
	for o in [-0.28, 0.28]:
		var base: Vector2 = p + side * s * o + dirv * s * 0.2
		draw_line(base, base + dirv * s * 1.05, Color("#cfd8dc"), s * 0.20)
		draw_circle(base + dirv * s * 1.05, s * 0.13, Color("#263238"))
	if firing and fire_cd > 0.09:
		draw_circle(p + dirv * s * 1.45, s * 0.34, Color(1.0, 0.85, 0.3, 0.9))
		draw_circle(p + dirv * s * 1.45, s * 0.18, Color.WHITE)

func _draw_rock(p: Vector2, s: float, seedv: float, comet: bool) -> void:
	if comet:
		for i in 5:
			draw_circle(p - Vector2(cos(seedv), sin(seedv)) * s * (0.7 + i * 0.55), s * (0.55 - i * 0.09), Color(0.45, 0.85, 1.0, 0.30 - i * 0.05))
	var pts := PackedVector2Array()
	for i in 9:
		var a := seedv + i * TAU / 9.0
		var rad := s * (0.78 + 0.30 * absf(sin(seedv * 3.0 + i * 2.7)))
		pts.append(p + Vector2(cos(a), sin(a)) * rad)
	draw_colored_polygon(pts, Color("#8d7d6b") if not comet else Color("#bfe9ff"))
	var inner := PackedVector2Array()
	for i in 9:
		var a := seedv + 0.4 + i * TAU / 9.0
		inner.append(p + Vector2(cos(a), sin(a)) * s * 0.52)
	draw_colored_polygon(inner, Color("#6e5f4f") if not comet else Color("#7fd4f7"))
	draw_circle(p + Vector2(-s * 0.25, -s * 0.2), s * 0.17, Color(0, 0, 0, 0.28))
	draw_circle(p + Vector2(s * 0.3, s * 0.28), s * 0.13, Color(0, 0, 0, 0.28))

func game_start() -> void:
	needed = 13 + level * 4
	kills = 0
	spawned = 0
	hp = 100.0
	shield_energy = 100.0
	combo = 0
	combo_t = 0.0
	best_combo = 0
	turret_a = -PI / 2.0
	target_a = turret_a
	firing = false
	fire_cd = 0.0
	spawn_t = 0.7
	bullets.clear()
	rocks.clear()
	keys_held.clear()
	set_hint("Drag around the planet — hold to fire!")

func _spawn_rock() -> void:
	var comet := spawned > 5 and rng.randf() < 0.13 + level * 0.012
	var size := rng.randf_range(24.0, 44.0) * S
	if comet:
		size = 36.0 * S
	var start_r := maxf(W, H) * 0.62
	rocks.append({
		"a": rng.randf() * TAU, "r": start_r,
		"vr": -(34.0 + level * 5.0 + rng.randf_range(0.0, 22.0)) * S * (1.5 if comet else 1.0),
		"va": rng.randf_range(-0.16, 0.16) * (1.0 + level * 0.08),
		"size": size, "hp": 3 if size > 38.0 * S else (2 if size > 30.0 * S else 1),
		"comet": comet, "seed": rng.randf() * TAU,
	})
	spawned += 1

func _rock_pos(rk: Dictionary) -> Vector2:
	return center() + Vector2(cos(float(rk["a"])), sin(float(rk["a"]))) * float(rk["r"])

func _destroy_rock(rk: Dictionary, by_shield: bool) -> void:
	var p := _rock_pos(rk)
	kills += 1
	combo += 1
	combo_t = 2.6
	best_combo = maxi(best_combo, combo)
	var pts := (90 if bool(rk["comet"]) else 60) + combo * 8
	if by_shield:
		pts = 40 + combo * 5
	add_score(pts)
	play_sfx("explode", rng.randf_range(1.15, 1.45))
	burst(p, Color("#ffb703") if not bool(rk["comet"]) else col("accent"), 20, 320.0)
	floater(p, "+" + str(pts) + ("  x" + str(combo) if combo >= 3 else ""), col("accent2"))
	if bool(rk["comet"]):
		for i in 3:
			rocks.append({
				"a": float(rk["a"]) + (i - 1) * 0.22, "r": float(rk["r"]) + 26.0 * S,
				"vr": float(rk["vr"]) * 0.82, "va": float(rk["va"]) + (i - 1) * 0.14,
				"size": 21.0 * S, "hp": 1, "comet": false, "seed": rng.randf() * TAU,
			})
		floater(p + Vector2(0, -44) * S, "COMET SPLIT!", col("accent"))

func game_update(delta: float) -> void:
	planet_hit_flash = maxf(0.0, planet_hit_flash - delta * 2.4)
	combo_t -= delta
	if combo_t <= 0.0:
		combo = 0
	shield_energy = minf(100.0, shield_energy + delta * 7.5)
	# turret movement: keys rotate, drag sets target
	var rot := 0.0
	if keys_held.get(KEY_LEFT, false) or keys_held.get(KEY_A, false):
		rot -= 1.0
	if keys_held.get(KEY_RIGHT, false) or keys_held.get(KEY_D, false):
		rot += 1.0
	if rot != 0.0:
		target_a += rot * 2.5 * delta
	var diff := wrapf(target_a - turret_a, -PI, PI)
	turret_a += clampf(diff, -4.6 * delta, 4.6 * delta)
	firing = firing or keys_held.get(KEY_SPACE, false)
	if not keys_held.get(KEY_SPACE, false) and not _touch_firing:
		firing = false
	fire_cd -= delta
	if firing and fire_cd <= 0.0:
		fire_cd = 0.17
		var dirv := Vector2(cos(turret_a), sin(turret_a))
		bullets.append({"p": turret_pos() + dirv * 52.0 * S, "v": dirv * 780.0 * S})
		play_sfx("shoot", rng.randf_range(1.05, 1.25))
	# spawning until quota + split extras can finish the wave
	spawn_t -= delta
	if spawn_t <= 0.0 and kills + rocks.size() < needed:
		spawn_t = maxf(0.55, 1.55 - level * 0.13) * rng.randf_range(0.75, 1.2)
		_spawn_rock()
	# bullets
	for b in bullets:
		b["p"] = Vector2(b["p"]) + Vector2(b["v"]) * delta
	bullets = bullets.filter(func(b): return Vector2(b["p"]).distance_to(center()) < maxf(W, H) * 0.75)
	# rocks spiral in
	var dead: Array = []
	for rk in rocks:
		rk["r"] = float(rk["r"]) + float(rk["vr"]) * delta
		rk["a"] = float(rk["a"]) + float(rk["va"]) * delta * (160.0 * S / maxf(float(rk["r"]), 90.0 * S))
		var p := _rock_pos(rk)
		# bullet hits
		for b in bullets:
			if Vector2(b["p"]).distance_to(p) < float(rk["size"]) + 12.0 * S:
				b["p"] = center() + Vector2(99999, 99999)
				rk["hp"] = int(rk["hp"]) - 1
				play_sfx("hit", 1.3)
				burst(p, Color("#ffd60a"), 7, 190.0)
				if int(rk["hp"]) <= 0 and not dead.has(rk):
					dead.append(rk)
					_destroy_rock(rk, false)
				break
		if dead.has(rk):
			continue
		# shield arc / planet impact
		var shield_r := planet_r() + 58.0 * S
		if float(rk["r"]) <= shield_r + float(rk["size"]) * 0.5:
			var ang_diff := absf(wrapf(float(rk["a"]) - turret_a, -PI, PI))
			if ang_diff < 0.62 and shield_energy > 4.0:
				shield_energy = maxf(0.0, shield_energy - 17.0)
				dead.append(rk)
				play_sfx("bounce", 0.8)
				burst(p, col("accent"), 16, 280.0)
				_destroy_rock(rk, true)
			elif float(rk["r"]) <= planet_r() + float(rk["size"]) * 0.45:
				dead.append(rk)
				var dmg := 9.0 + float(rk["size"]) / S * 0.22
				hp -= dmg
				combo = 0
				planet_hit_flash = 1.0
				add_shake(12.0)
				play_sfx("explode", 0.85)
				burst(p, Color("#ff7847"), 28, 380.0)
				floater(p, "PLANET HIT!", Color("#ff8a8a"))
	for rk in dead:
		rocks.erase(rk)
	bullets = bullets.filter(func(b): return Vector2(b["p"]).x < 9000.0)
	if hp <= 0.0:
		hp = 0.0
		add_shake(18.0)
		finish_game(false, "The planet's cities fell after " + str(kills) + " intercepts. Best combo x" + str(best_combo) + ".")
		return
	if kills >= needed:
		add_score(int(hp) * 4 + best_combo * 25)
		finish_game(true, "Wave cleared with planet health at " + str(int(hp)) + "% and a best combo of x" + str(best_combo) + "!")

var _touch_firing: bool = false

func game_press(p: Vector2) -> void:
	target_a = (p - center()).angle()
	_touch_firing = true
	firing = true

func game_drag(p: Vector2, _rel: Vector2) -> void:
	target_a = (p - center()).angle()
	_touch_firing = true
	firing = true

func game_release(_p: Vector2) -> void:
	_touch_firing = false
	if not keys_held.get(KEY_SPACE, false):
		firing = false

func game_key(k: int, pressed: bool) -> void:
	keys_held[k] = pressed

func setup_demo() -> void:
	score = 1180
	kills = 9
	spawned = 14
	hp = 82.0
	shield_energy = 68.0
	combo = 5
	combo_t = 2.4
	best_combo = 5
	turret_a = -1.15
	target_a = turret_a
	rocks = [
		{"a": -1.05, "r": 330.0 * S, "vr": -46.0 * S, "va": 0.05, "size": 38.0 * S, "hp": 2, "comet": false, "seed": 1.2},
		{"a": -2.25, "r": 430.0 * S, "vr": -52.0 * S, "va": -0.04, "size": 30.0 * S, "hp": 1, "comet": false, "seed": 3.4},
		{"a": 0.55, "r": 470.0 * S, "vr": -72.0 * S, "va": 0.03, "size": 36.0 * S, "hp": 2, "comet": true, "seed": 5.1},
		{"a": 2.35, "r": 390.0 * S, "vr": -44.0 * S, "va": 0.06, "size": 27.0 * S, "hp": 1, "comet": false, "seed": 2.2},
		{"a": -0.25, "r": 540.0 * S, "vr": -48.0 * S, "va": -0.05, "size": 42.0 * S, "hp": 3, "comet": false, "seed": 4.0},
	]
	bullets.clear()
	var dirv := Vector2(cos(turret_a), sin(turret_a))
	for i in 3:
		bullets.append({"p": turret_pos() + dirv * (90.0 + i * 74.0) * S, "v": dirv * 780.0 * S})

func game_draw() -> void:
	var c := center()
	# orbit guide rings
	for rr_ in [planet_r() + 58.0 * S, planet_r() + 150.0 * S, planet_r() + 250.0 * S]:
		draw_arc(c, rr_, 0, TAU, 72, Color(1, 1, 1, 0.10), 2.5 * S)
	# warning chevrons toward nearest rocks
	for rk in rocks:
		if float(rk["r"]) > planet_r() + 300.0 * S:
			var p := c + Vector2(cos(float(rk["a"])), sin(float(rk["a"]))) * (planet_r() + 196.0 * S)
			draw_circle(p, 7.0 * S, Color(1.0, 0.45, 0.4, 0.45 + 0.35 * sin(time * 5.0)))
	_draw_planet(c, planet_r())
	# shield arc (centred on turret)
	var shield_a := 0.25 + 0.55 * shield_energy / 100.0
	draw_arc(c, planet_r() + 58.0 * S, turret_a - 0.62, turret_a + 0.62, 40, Color(col("accent"), shield_a), 11.0 * S)
	draw_arc(c, planet_r() + 58.0 * S, turret_a - 0.62, turret_a + 0.62, 40, Color(1, 1, 1, shield_a * 0.55), 4.0 * S)
	# rocks + bullets + turret
	for rk in rocks:
		_draw_rock(_rock_pos(rk), float(rk["size"]), float(rk["seed"]) + time * 0.25, bool(rk["comet"]))
		if int(rk["hp"]) > 1:
			var p := _rock_pos(rk)
			for i in int(rk["hp"]):
				draw_circle(p + Vector2((i - 1) * 16.0, -float(rk["size"]) - 16.0) * S, 6.0 * S, col("accent2"))
	for b in bullets:
		var bp: Vector2 = b["p"]
		var bv: Vector2 = b["v"]
		draw_line(bp - bv.normalized() * 26.0 * S, bp, col("accent2"), 7.0 * S)
		draw_circle(bp, 8.0 * S, Color.WHITE)
	_draw_turret(turret_pos(), turret_a, 30.0 * S)
	# HUD
	hud("SCORE  " + str(score), "WAVE " + str(kills) + "/" + str(needed))
	if combo >= 2:
		chip(Rect2(W - margin() - 196.0 * S, top_y(), 118.0 * S, 54.0 * S), "COMBO x" + str(combo), 24.0)
	var bw := W - 2.0 * margin()
	var hb := Rect2(margin(), top_y() + 68.0 * S, bw, 30.0 * S)
	rr(hb, Color(0, 0, 0, 0.45), 15.0 * S)
	var hc := Color("#2ee66b") if hp > 45.0 else (Color("#ffb703") if hp > 22.0 else Color("#ff4757"))
	rr(Rect2(hb.position + Vector2(3, 3) * S, Vector2((hb.size.x - 6.0 * S) * hp / 100.0, hb.size.y - 6.0 * S)), hc, 12.0 * S)
	text_center("PLANET HEALTH " + str(int(hp)) + "%", hb.get_center(), 22.0 * S, Color.WHITE, hb.size.x)
	var sb := Rect2(margin(), top_y() + 106.0 * S, bw, 22.0 * S)
	rr(sb, Color(0, 0, 0, 0.45), 11.0 * S)
	rr(Rect2(sb.position + Vector2(3, 3) * S, Vector2((sb.size.x - 6.0 * S) * shield_energy / 100.0, sb.size.y - 6.0 * S)), col("accent"), 9.0 * S)
	text_center("SHIELD", sb.get_center(), 18.0 * S, Color.WHITE, sb.size.x)
	text_center("Drag to orbit  •  hold to fire", Vector2(W * 0.5, bottom_y() - 136.0 * S), 26.0 * S, Color(1, 1, 1, 0.75), W - 60.0 * S)
