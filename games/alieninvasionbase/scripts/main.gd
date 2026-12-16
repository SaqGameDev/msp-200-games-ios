extends "res://scripts/framework.gd"
# Alien Invasion Base — angle + charge artillery turret, splash, upgrades.

var aliens: Array = [] # {p, hp, maxhp, kind, t, shield, bomb}
var shells: Array = [] # {p, v}
var bombs: Array = [] # {p, v}
var base_hp: float = 100.0
var aim_angle: float = -0.7 # radians, 0 = right, negative = up
var charging: bool = false
var charge: float = 0.0
var fire_cd: float = 0.0
var wave: int = 1
var to_spawn: int = 0
var spawn_timer: float = 0.0
var phase: String = "fight" # fight / upgrade
var dmg: float = 2.0
var fire_rate: float = 0.55
var splash: float = 78.0
var recoil: float = 0.0

func config() -> Dictionary:
	return {
		"title": "Alien Invasion Base",
		"tagline": "Arc shells over the hills and pop the saucers!",
		"howto": "Drag to aim your base turret, hold to charge power, release to fire arcing shells at the descending aliens.\n\nShielded saucers soak extra hits, splitters burst into two minis, and bombers drop bombs on your base. Walkers stomp along the ground.\n\nClear a wave to pick an upgrade: damage, fire rate, splash or base repair. Survive 6 waves!",
		"seed": 16262, "sfx_base": 392.0,
		"music_notes": [261.6, 311.1, 392.0, 311.1, 349.2, 261.6],
		"palette": {"bg_top": Color("#12082e"), "bg_bottom": Color("#3b1d5e"), "accent": Color("#00e5ff"), "accent2": Color("#b2ff59"), "panel": Color("#221040")},
		"over_demo": "The base fell on wave 4. Charge longer for far saucers!",
	}

func _turret() -> Vector2:
	return Vector2(190.0 * S, H - 168.0 * S)

func _ground_y() -> float:
	return H - 96.0 * S

func draw_emblem(c: Vector2, r: float) -> void:
	_draw_alien(c + Vector2(r * 0.35, -r * 0.55), r * 0.5, "saucer", 1.0, false)
	_draw_alien(c + Vector2(-r * 0.55, -r * 0.8), r * 0.34, "mini", 2.0, false)
	# base dome + turret
	draw_arc(c + Vector2(-r * 0.3, r * 0.75), r * 0.62, PI, TAU, 28, Color("#4fc3f7"), r * 0.5)
	rr(Rect2(c + Vector2(-r * 0.95, r * 0.68), Vector2(r * 1.3, r * 0.24)), Color("#546e7a"), r * 0.06)
	var tp: Vector2 = c + Vector2(-r * 0.3, r * 0.18)
	draw_line(tp, tp + Vector2(r * 0.75, -r * 0.55), Color("#37474f"), r * 0.2)
	draw_circle(tp, r * 0.24, Color("#78909c"))
	for i in 5:
		var t: float = float(i) / 4.0
		draw_circle(tp + Vector2(r * (0.85 + t * 0.75), -r * (0.62 + t * 0.5) + t * t * r * 0.55), r * 0.055, Color("#ffd60a"))

func _draw_alien(p: Vector2, r: float, kind: String, t: float, shielded: bool) -> void:
	if kind == "walker":
		var step: float = sin(t * 6.0) * r * 0.3
		draw_line(p + Vector2(-r * 0.3, r * 0.4), p + Vector2(-r * 0.45 + step, r * 1.25), Color("#7e57c2"), r * 0.26)
		draw_line(p + Vector2(r * 0.3, r * 0.4), p + Vector2(r * 0.45 - step, r * 1.25), Color("#7e57c2"), r * 0.26)
		draw_circle(p, r * 0.85, Color("#ab47bc"))
		draw_circle(p + Vector2(0, -r * 0.25), r * 0.55, Color("#ce93d8"))
		draw_circle(p + Vector2(-r * 0.35, -r * 0.35), r * 0.2, Color.WHITE)
		draw_circle(p + Vector2(-r * 0.4, -r * 0.32), r * 0.1, Color("#263238"))
		draw_arc(p + Vector2(0, r * 0.25), r * 0.32, 1.15 * PI, 1.85 * PI, 12, Color("#4a148c"), r * 0.09)
		draw_line(p + Vector2(0, -r * 0.8), p + Vector2(0, -r * 1.25), Color("#7e57c2"), r * 0.12)
		draw_circle(p + Vector2(0, -r * 1.32), r * 0.16, Color("#ffd60a"))
		return
	var body := Color("#69f0ae")
	var dome := Color("#b9f6ca")
	if kind == "shielded":
		body = Color("#40c4ff")
		dome = Color("#b3e5fc")
	elif kind == "splitter":
		body = Color("#ffab40")
		dome = Color("#ffe0b2")
	elif kind == "bomber":
		body = Color("#ff5252")
		dome = Color("#ffcdd2")
	elif kind == "mini":
		body = Color("#ffd740")
		dome = Color("#fff9c4")
	# dome + pilot
	draw_circle(p + Vector2(0, -r * 0.42), r * 0.52, dome)
	draw_circle(p + Vector2(0, -r * 0.5), r * 0.3, Color("#2ee66b"))
	draw_circle(p + Vector2(-r * 0.12, -r * 0.55), r * 0.1, Color.WHITE)
	draw_circle(p + Vector2(r * 0.12, -r * 0.55), r * 0.1, Color.WHITE)
	draw_circle(p + Vector2(-r * 0.12, -r * 0.52), r * 0.05, Color("#263238"))
	draw_circle(p + Vector2(r * 0.12, -r * 0.52), r * 0.05, Color("#263238"))
	# saucer disc
	var pts := PackedVector2Array()
	for i in 25:
		var a: float = float(i) / 24.0 * TAU
		pts.append(p + Vector2(cos(a) * r * 1.35, sin(a) * r * 0.4))
	draw_colored_polygon(pts, body)
	var pts2 := PackedVector2Array()
	for i in 25:
		var a2: float = float(i) / 24.0 * TAU
		pts2.append(p + Vector2(cos(a2) * r * 1.35, sin(a2) * r * 0.4 - r * 0.14))
	draw_colored_polygon(pts2, body.lightened(0.22))
	for i in 5:
		var lx: float = lerpf(-r * 1.0, r * 1.0, float(i) / 4.0)
		var blink: float = 0.5 + 0.5 * sin(t * 7.0 + float(i) * 1.4)
		draw_circle(p + Vector2(lx, r * 0.18), r * 0.11, Color(1, 0.9, 0.35, 0.45 + blink * 0.55))
	if kind == "bomber":
		draw_circle(p + Vector2(0, r * 0.55), r * 0.26, Color("#37474f"))
		draw_circle(p + Vector2(r * 0.1, r * 0.45), r * 0.09, Color("#ff5252"))
	if shielded:
		draw_arc(p, r * 1.55, 0, TAU, 40, Color(0.4, 0.9, 1.0, 0.75), r * 0.1)

func game_start() -> void:
	aliens.clear()
	shells.clear()
	bombs.clear()
	base_hp = 100.0
	aim_angle = -0.7
	charging = false
	charge = 0.0
	fire_cd = 0.0
	wave = 1
	dmg = 2.0
	fire_rate = 0.55
	splash = 78.0
	_start_wave()
	set_hint("Drag to aim • Hold to charge • Release to fire!")

func _start_wave() -> void:
	phase = "fight"
	to_spawn = 5 + wave * 3
	spawn_timer = 0.7
	floater(Vector2(W / 2.0, H * 0.28), "WAVE " + str(wave), col("accent2"))

func _spawn() -> void:
	var roll: float = rng.randf()
	var kind := "saucer"
	var hpv := 2.0
	var p := Vector2(W + 90.0 * S, rng.randf_range(H * 0.16, H * 0.45))
	if wave >= 2 and roll < 0.2:
		kind = "walker"
		hpv = 4.0
		p = Vector2(W + 80.0 * S, _ground_y() - 58.0 * S)
	elif wave >= 3 and roll < 0.38:
		kind = "shielded"
		hpv = 3.0
	elif wave >= 2 and roll < 0.56:
		kind = "splitter"
		hpv = 2.0
	elif wave >= 3 and roll < 0.72:
		kind = "bomber"
		hpv = 3.0
		p.y = rng.randf_range(H * 0.14, H * 0.3)
	aliens.append({"p": p, "hp": hpv, "maxhp": hpv, "kind": kind, "t": rng.randf_range(0.0, TAU),
		"shield": 2.0 if kind == "shielded" else 0.0, "bomb": rng.randf_range(1.6, 2.6),
		"speed": rng.randf_range(42.0, 62.0) * S * (1.0 + float(wave) * 0.07),
		"r": (40.0 if kind == "walker" else 44.0) * S})

func _aim_at(pos: Vector2) -> void:
	var d: Vector2 = pos - _turret()
	aim_angle = clampf(atan2(d.y, d.x), -1.45, -0.05)

func game_press(pos: Vector2) -> void:
	if phase != "fight":
		return
	_aim_at(pos)
	charging = true
	charge = 0.0

func game_drag(pos: Vector2, _rel: Vector2) -> void:
	if charging:
		_aim_at(pos)

func game_release(_pos: Vector2) -> void:
	if charging:
		charging = false
		_fire()

func game_key(keycode: int, pressed: bool) -> void:
	if keycode == KEY_SPACE:
		if pressed and phase == "fight":
			charging = true
			charge = 0.0
		elif not pressed and charging:
			charging = false
			_fire()
	if pressed and keycode == KEY_LEFT:
		aim_angle = clampf(aim_angle - 0.06, -1.45, -0.05)
	if pressed and keycode == KEY_RIGHT:
		aim_angle = clampf(aim_angle + 0.06, -1.45, -0.05)

func game_button(id: String) -> bool:
	if phase != "upgrade":
		return false
	if id == "up_dmg":
		dmg += 1.0
	elif id == "up_rate":
		fire_rate = maxf(0.22, fire_rate * 0.78)
	elif id == "up_splash":
		splash += 30.0
	elif id == "up_repair":
		base_hp = minf(100.0, base_hp + 35.0)
	else:
		return false
	play_sfx("coin")
	wave += 1
	_start_wave()
	return true

func _fire() -> void:
	if fire_cd > 0.0 or phase != "fight":
		return
	fire_cd = fire_rate
	recoil = 1.0
	var power: float = lerpf(430.0, 980.0, charge) * S
	var dir := Vector2(cos(aim_angle), sin(aim_angle))
	shells.append({"p": _turret() + dir * 78.0 * S, "v": dir * power})
	play_sfx("shoot", 0.65)
	add_shake(3.0)
	charge = 0.0

func game_update(delta: float) -> void:
	fire_cd = maxf(0.0, fire_cd - delta)
	recoil = maxf(0.0, recoil - delta * 5.0)
	if charging:
		charge = minf(1.0, charge + delta / 0.95)
	if phase == "fight":
		if to_spawn > 0:
			spawn_timer -= delta
			if spawn_timer <= 0.0 and aliens.size() < 16:
				_spawn()
				to_spawn -= 1
				spawn_timer = maxf(0.6, 1.7 - float(wave) * 0.18)
		elif aliens.is_empty():
			if wave >= 6:
				finish_game(true, "Six waves repelled! The saucers retreat and your base stands proud.", "Base Saved!")
				return
			phase = "upgrade"
			add_score(120)
			floater(Vector2(W / 2.0, H * 0.32), "WAVE CLEAR +120", col("accent2"))
			play_sfx("win", 1.15)
	# aliens advance left / descend
	for a in aliens:
		a["t"] = float(a["t"]) + delta
		var p: Vector2 = a["p"]
		var kind: String = str(a["kind"])
		if kind == "walker":
			if p.x > 330.0 * S:
				p.x -= float(a["speed"]) * 0.8 * delta
			else:
				base_hp -= delta * 1.6
				if rng.randf() < delta * 2.0:
					add_shake(2.5)
					play_sfx("hit", 0.7)
					burst(Vector2(300.0 * S, _ground_y() - 30.0 * S), Color("#90a4ae"), 4, 120.0)
		else:
			p.x -= float(a["speed"]) * delta
			p.y += sin(float(a["t"]) * 2.0) * 26.0 * S * delta
			if p.x < 360.0 * S:
				p.x = 360.0 * S
				base_hp -= delta * 0.9
			if kind == "bomber" and p.x < W * 0.72:
				a["bomb"] = float(a["bomb"]) - delta
				if float(a["bomb"]) <= 0.0:
					a["bomb"] = rng.randf_range(2.4, 3.4)
					bombs.append({"p": p + Vector2(0, 34.0 * S), "v": Vector2(-130.0 * S, 40.0 * S)})
					play_sfx("bounce", 0.6)
		a["p"] = p
	# shells arc + splash
	for sh in shells:
		sh["v"] = Vector2(sh["v"]) + Vector2(0, 640.0 * S) * delta
		sh["p"] = Vector2(sh["p"]) + Vector2(sh["v"]) * delta
		var sp: Vector2 = sh["p"]
		var boom := false
		for a in aliens:
			if sp.distance_to(Vector2(a["p"])) < float(a["r"]) * 1.25:
				boom = true
				break
		if sp.y >= _ground_y() or sp.x > W + 60.0 * S or sp.y < -200.0 * S:
			boom = true
			sh["ground"] = true
		if boom:
			sh["dead"] = true
			_explode(sp)
	shells = shells.filter(func(sh): return not sh.get("dead", false))
	aliens = aliens.filter(func(a): return float(a["hp"]) > 0.0)
	for b in bombs:
		b["v"] = Vector2(b["v"]) + Vector2(0, 560.0 * S) * delta
		b["p"] = Vector2(b["p"]) + Vector2(b["v"]) * delta
		var bp: Vector2 = b["p"]
		if bp.y >= _ground_y():
			b["dead"] = true
			burst(bp, Color("#ffab40"), 14, 240.0)
			play_sfx("explode", 1.1)
			if bp.x < 380.0 * S:
				base_hp -= 6.0
				add_shake(6.0)
				floater(Vector2(220.0 * S, H * 0.55), "BASE HIT!", Color("#ff8a80"))
	bombs = bombs.filter(func(b): return not b.get("dead", false) and Vector2(b["p"]).x > -60.0 * S)
	if base_hp <= 0.0:
		base_hp = 0.0
		add_shake(14.0)
		finish_game(false, "Your base was overrun on wave " + str(wave) + ". Upgrade splash for crowds!")

func _explode(sp: Vector2) -> void:
	play_sfx("explode", 1.25)
	burst(sp, Color("#ffd60a"), 16, 300.0)
	burst(sp, Color("#ff8a65"), 10, 210.0)
	add_shake(2.0)
	var newborns: Array = []
	for a in aliens:
		var d: float = sp.distance_to(Vector2(a["p"]))
		if d < splash * S + float(a["r"]):
			var hit: float = dmg
			if float(a["shield"]) > 0.0:
				var absorbed: float = minf(float(a["shield"]), hit)
				a["shield"] = float(a["shield"]) - absorbed
				hit -= absorbed
				floater(Vector2(a["p"]), "SHIELD!", Color("#81d4fa"))
				play_sfx("hit", 1.7)
			a["hp"] = float(a["hp"]) - hit
			if float(a["hp"]) <= 0.0:
				_kill(a, newborns)
	for n in newborns:
		aliens.append(n)

func _kill(a: Dictionary, newborns: Array) -> void:
	var p: Vector2 = a["p"]
	var kind: String = str(a["kind"])
	var pts: int = 25
	if kind == "shielded":
		pts = 50
	elif kind == "bomber":
		pts = 55
	elif kind == "splitter":
		pts = 35
	elif kind == "walker":
		pts = 40
	elif kind == "mini":
		pts = 15
	add_score(pts)
	burst(p, Color("#b2ff59"), 16, 280.0)
	burst(p, Color("#ffd60a"), 8, 190.0)
	floater(p, "+" + str(pts), Color.WHITE)
	if kind == "splitter":
		for i in 2:
			newborns.append({"p": p + Vector2((float(i) - 0.5) * 90.0 * S, -30.0 * S), "hp": 1.0, "maxhp": 1.0,
				"kind": "mini", "t": float(i), "shield": 0.0, "bomb": 9.0,
				"speed": 95.0 * S, "r": 30.0 * S})

func setup_demo() -> void:
	score = 780
	wave = 3
	base_hp = 76.0
	dmg = 3.0
	aim_angle = -0.75
	charging = true
	charge = 0.62
	to_spawn = 7
	var kinds: Array = ["saucer", "shielded", "splitter", "bomber", "walker"]
	for i in kinds.size():
		var kind: String = str(kinds[i])
		var p := Vector2(W * (0.52 + 0.11 * float(i)), H * (0.2 + 0.09 * float(i % 3)))
		if kind == "walker":
			p = Vector2(W * 0.78, _ground_y() - 58.0 * S)
		aliens.append({"p": p, "hp": 3.0, "maxhp": 3.0, "kind": kind, "t": float(i) * 1.2,
			"shield": 2.0 if kind == "shielded" else 0.0, "bomb": 2.0, "speed": 55.0 * S, "r": 44.0 * S})
	shells.append({"p": Vector2(W * 0.36, H * 0.34), "v": Vector2(520, -260) * S})
	bombs.append({"p": Vector2(W * 0.66, H * 0.48), "v": Vector2(-120, 160) * S})

func game_draw() -> void:
	# planet + hills
	draw_circle(Vector2(W * 0.86, H * 0.16), 62.0 * S, Color("#7e57c2"))
	draw_circle(Vector2(W * 0.84, H * 0.14), 50.0 * S, Color("#9575cd"))
	draw_arc(Vector2(W * 0.86, H * 0.16), 88.0 * S, 0.25, PI - 0.25, 30, Color(1, 0.85, 0.4, 0.7), 9.0 * S)
	var hill := PackedVector2Array()
	for i in 17:
		var x: float = W * float(i) / 16.0
		hill.append(Vector2(x, _ground_y() - 46.0 * S - sin(float(i) * 0.9) * 34.0 * S))
	hill.append(Vector2(W, H))
	hill.append(Vector2(0, H))
	draw_colored_polygon(hill, Color("#2c1650"))
	draw_rect(Rect2(0, _ground_y(), W, H - _ground_y()), Color("#3d2166"))
	for i in 12:
		var x: float = float(i) * W / 11.0
		draw_circle(Vector2(x + 30.0 * S, _ground_y() + 34.0 * S), 7.0 * S, Color("#b2ff59", 0.5))
	# base: dome, tower, flag
	var gy: float = _ground_y()
	draw_arc(Vector2(190.0 * S, gy), 150.0 * S, PI, TAU, 40, Color(0.35, 0.75, 1.0, 0.35), 130.0 * S)
	rr(Rect2(52.0 * S, gy - 58.0 * S, 276.0 * S, 58.0 * S), Color("#546e7a"), 12.0 * S, Color("#37474f"), 3)
	for i in 4:
		rr(Rect2((78.0 + float(i) * 62.0) * S, gy - 44.0 * S, 38.0 * S, 26.0 * S), Color("#fff59d"), 5.0 * S)
	draw_line(Vector2(96.0 * S, gy - 58.0 * S), Vector2(96.0 * S, gy - 150.0 * S), Color("#cfd8dc"), 6.0 * S)
	draw_colored_polygon(PackedVector2Array([Vector2(96.0 * S, gy - 150.0 * S), Vector2(148.0 * S, gy - 136.0 * S), Vector2(96.0 * S, gy - 122.0 * S)]), Color("#00e5ff"))
	# turret
	var tp: Vector2 = _turret()
	rr(Rect2(tp + Vector2(-52, 6) * S, Vector2(104, 52) * S), Color("#455a64"), 12.0 * S)
	var dir := Vector2(cos(aim_angle), sin(aim_angle))
	var barrel_end: Vector2 = tp + dir * (86.0 - recoil * 14.0) * S
	draw_line(tp, barrel_end, Color("#263238"), 26.0 * S)
	draw_line(tp + dir * 40.0 * S, barrel_end, Color("#78909c"), 15.0 * S)
	draw_circle(tp, 34.0 * S, Color("#607d8b"))
	draw_circle(tp, 20.0 * S, Color("#90a4ae"))
	draw_circle(tp + Vector2(-6, -6) * S, 7.0 * S, Color.WHITE)
	# trajectory preview while charging
	if charging:
		var power: float = lerpf(430.0, 980.0, charge) * S
		var pos: Vector2 = tp + dir * 78.0 * S
		var vel: Vector2 = dir * power
		for i in 22:
			vel += Vector2(0, 640.0 * S) * 0.07
			pos += vel * 0.07
			if pos.y > gy:
				break
			draw_circle(pos, (6.0 - float(i) * 0.16) * S, Color(1, 0.85, 0.3, 0.85 - float(i) * 0.03))
	# aliens
	for a in aliens:
		var p: Vector2 = a["p"]
		var r: float = float(a["r"])
		_draw_alien(p, r, str(a["kind"]), float(a["t"]), float(a["shield"]) > 0.0)
		if float(a["maxhp"]) > 2.0:
			var frac: float = clampf(float(a["hp"]) / float(a["maxhp"]), 0.0, 1.0)
			rr(Rect2(p + Vector2(-r * 0.8, -r * 1.75), Vector2(r * 1.6, 10.0 * S)), Color(0, 0, 0, 0.55), 5.0 * S)
			rr(Rect2(p + Vector2(-r * 0.8, -r * 1.75), Vector2(r * 1.6 * frac, 10.0 * S)), Color("#b2ff59"), 5.0 * S)
	for sh in shells:
		var p: Vector2 = sh["p"]
		draw_circle(p, 13.0 * S, Color("#ffd60a"))
		draw_circle(p, 7.0 * S, Color.WHITE)
		burst_trail(p)
	for b in bombs:
		var p: Vector2 = b["p"]
		draw_circle(p, 17.0 * S, Color("#37474f"))
		draw_circle(p + Vector2(6, -6) * S, 6.0 * S, Color("#ff5252"))
		draw_line(p + Vector2(0, -16.0 * S), p + Vector2(8.0 * S, -30.0 * S), Color("#ffb300"), 4.0 * S)
	hud("SCORE  " + str(score), "WAVE  " + str(wave) + "/6")
	chip(Rect2(margin(), top_y() + 66.0 * S, 290.0 * S, 48.0 * S), "BASE  " + str(int(ceil(base_hp))) + "%", 24.0)
	var frac2: float = clampf(base_hp / 100.0, 0.0, 1.0)
	rr(Rect2(margin() + 14.0 * S, top_y() + 104.0 * S, 262.0 * S, 12.0 * S), Color(0, 0, 0, 0.5), 6.0 * S)
	rr(Rect2(margin() + 14.0 * S, top_y() + 104.0 * S, 262.0 * S * frac2, 12.0 * S), Color("#00e5ff") if frac2 > 0.3 else Color("#ef5350"), 6.0 * S)
	chip(Rect2(W - margin() - 340.0 * S, top_y() + 66.0 * S, 272.0 * S, 48.0 * S),
		"DMG " + str(int(dmg)) + "  SPLASH " + str(int(splash)), 23.0)
	# charge meter
	if charging or charge > 0.0:
		var mw: float = 420.0 * S
		rr(Rect2(W / 2.0 - mw / 2.0, bottom_y() - 52.0 * S, mw, 30.0 * S), Color(0, 0, 0, 0.55), 15.0 * S)
		rr(Rect2(W / 2.0 - mw / 2.0, bottom_y() - 52.0 * S, mw * charge, 30.0 * S),
			Color("#b2ff59").lerp(Color("#ff5252"), charge), 15.0 * S)
		text_center("POWER", Vector2(W / 2.0, bottom_y() - 37.0 * S), 22.0 * S, Color.WHITE, mw)
	if phase == "upgrade":
		var pw: float = 760.0 * S
		panel(Rect2(W / 2.0 - pw / 2.0, H * 0.24, pw, 300.0 * S))
		text_center("WAVE CLEAR! CHOOSE UPGRADE", Vector2(W / 2.0, H * 0.24 + 54.0 * S), 38.0 * S, Color.WHITE, pw)
		var labels: Array = ["DAMAGE +1", "FIRE RATE +", "SPLASH +", "REPAIR +35%"]
		var ids: Array = ["up_dmg", "up_rate", "up_splash", "up_repair"]
		var cols: Array = [Color("#e53935"), Color("#fb8c00"), Color("#8e24aa"), Color("#43a047")]
		for i in 4:
			var bx: float = W / 2.0 - pw / 2.0 + 28.0 * S + float(i % 2) * (pw / 2.0 - 14.0 * S)
			var by: float = H * 0.24 + (96.0 + float(i / 2) * 96.0) * S
			add_button(str(ids[i]), Rect2(bx, by, pw / 2.0 - 42.0 * S, 80.0 * S), str(labels[i]), cols[i], Color.WHITE, 30.0)

func burst_trail(p: Vector2) -> void:
	draw_circle(p + Vector2(-14, 8) * S, 6.0 * S, Color(1, 0.7, 0.3, 0.4))
