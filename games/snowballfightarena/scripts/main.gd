extends "res://scripts/framework.gd"
# Snowball Fight Arena — aim/power arc throws, fort HP, duck the volleys.

var balls: Array = [] # {p, v, friendly}
var aiming: bool = false
var aim_pos := Vector2.ZERO
var ducking: bool = false
var cooldown: float = 0.0
var player_hp: float = 100.0
var enemy_hp: float = 115.0
var enemy_max: float = 115.0
var enemy_t: float = 3.0 # counts to telegraph, then volley
var enemy_phase: int = 0 # 0 waiting, 1 telegraph, 2 volleying
var volley_left: int = 0
var volley_t: float = 0.0
var wind: float = 0.0 # px/s^2 sideways accel
var throw_anim: float = 0.0
var enemy_anim: float = 0.0
var splats: Array = [] # {p, t}

const GRAV: float = 900.0

func config() -> Dictionary:
	return {
		"title": "Snowball Fight Arena",
		"tagline": "Arc it over, knock their fort flat, duck the volleys!",
		"howto": "Drag toward the rival fort to aim — the dotted arc previews your throw and longer drags throw harder. Release to launch!\n\nHits on the rival kid or fort chip away its health. Incoming volleys are telegraphed with a ! — hold DUCK to raise your shield board and block. Mind the wind arrow. Flatten their fort before yours crumbles!",
		"seed": 19494, "sfx_base": 440.0,
		"music_notes": [440.0, 523.3, 659.3, 523.3, 587.3, 659.3, 784.0, 659.3],
		"palette": {"bg_top": Color("#3d7ab8"), "bg_bottom": Color("#bfe3f7"), "accent": Color("#ffcf3f"), "accent2": Color("#ff6b6b"), "panel": Color("#24507a")},
		"over_demo": "Your fort crumbled on level 2! Duck every telegraphed volley.",
	}

func _ground_y() -> float:
	return bottom_y() - 64.0 * S

func _fort_rect(friendly: bool) -> Rect2:
	var gy: float = _ground_y()
	if friendly:
		return Rect2(76.0 * S, gy - 168.0 * S, 228.0 * S, 168.0 * S)
	return Rect2(W - 304.0 * S, gy - 168.0 * S, 228.0 * S, 168.0 * S)

func _kid_pos(friendly: bool) -> Vector2:
	var fr: Rect2 = _fort_rect(friendly)
	var duck_off: float = 34.0 * S if friendly and ducking else 0.0
	return Vector2(fr.get_center().x, fr.position.y - 34.0 * S + duck_off + sin(time * 2.2 + (0.0 if friendly else 2.0)) * 3.0 * S)

func _launch_pos() -> Vector2:
	return _kid_pos(true) + Vector2(46.0, -26.0) * S

func _duck_rect() -> Rect2:
	return Rect2(W * 0.5 - 150.0 * S, bottom_y() - 96.0 * S, 300.0 * S, 82.0 * S)

func _new_wind() -> void:
	wind = rng.randf_range(-1.0, 1.0) * (40.0 + float(level) * 16.0) * S

func game_start() -> void:
	balls.clear()
	splats.clear()
	aiming = false
	ducking = false
	cooldown = 0.0
	player_hp = 100.0
	enemy_max = 100.0 + float(level) * 18.0
	enemy_hp = enemy_max
	enemy_phase = 0
	enemy_t = 3.4
	volley_left = 0
	throw_anim = 0.0
	enemy_anim = 0.0
	_new_wind()
	set_hint("Drag to aim, release to throw • Hold DUCK vs volleys!")

func _aim_vel() -> Vector2:
	var v: Vector2 = (aim_pos - _launch_pos()) * 2.55
	if v.length() > 1040.0 * S:
		v = v.normalized() * 1040.0 * S
	return v

func game_press(pos: Vector2) -> void:
	if _duck_rect().has_point(pos):
		ducking = true
		play_sfx("click", 0.85)
	elif cooldown <= 0.0:
		aiming = true
		aim_pos = pos

func game_drag(pos: Vector2, _rel: Vector2) -> void:
	if ducking:
		ducking = _duck_rect().grow(40.0 * S).has_point(pos)
	elif aiming:
		aim_pos = pos

func game_release(pos: Vector2) -> void:
	if ducking:
		ducking = false
		return
	if not aiming:
		return
	aiming = false
	aim_pos = pos
	var v: Vector2 = _aim_vel()
	if v.x < 180.0 * S or v.length() < 300.0 * S:
		floater(_launch_pos() + Vector2(30.0, -70.0) * S, "Drag further →", Color.WHITE)
		return
	balls.append({"p": _launch_pos(), "v": v, "friendly": true})
	cooldown = 1.05
	throw_anim = 0.45
	play_sfx("shoot", 1.15)
	_new_wind()

func _enemy_throw() -> void:
	var from: Vector2 = _kid_pos(false) + Vector2(-46.0, -26.0) * S
	var aim_at_kid: bool = rng.randf() < 0.62
	var target_p: Vector2 = _kid_pos(true) if aim_at_kid else _fort_rect(true).get_center() + Vector2(0, -30.0 * S)
	var err: float = maxf(26.0, 120.0 - float(level) * 14.0) * S
	target_p += Vector2(rng.randf_range(-err, err), rng.randf_range(-err, err) * 0.5)
	var flight: float = rng.randf_range(1.35, 1.65)
	var v := Vector2(
		(target_p.x - from.x - 0.5 * wind * flight * flight) / flight,
		(target_p.y - from.y - 0.5 * GRAV * S * flight * flight) / flight)
	balls.append({"p": from, "v": v, "friendly": false})
	enemy_anim = 0.45
	play_sfx("shoot", 0.8)

func _splat(p: Vector2, big: bool) -> void:
	splats.append({"p": p, "t": 0.0})
	burst(p, Color(1, 1, 1, 0.95), 22 if big else 13, 300.0 if big else 200.0)
	play_sfx("splash", 1.5)
	add_shake(4.0 if big else 2.0)

func _damage_enemy(amount: float, p: Vector2, label: String, pts: int) -> void:
	enemy_hp -= amount
	add_score(pts)
	_splat(p, amount >= 16.0)
	floater(p + Vector2(0, -52.0 * S), label + " +" + str(pts), Color("#ffe9a3"))
	if enemy_hp <= 0.0:
		enemy_hp = 0.0
		var bonus: int = int(player_hp)
		add_score(bonus)
		finish_game(true, "Rival fort flattened on level " + str(level) + "! +" + str(bonus) + " for your fort's remaining health.", "Fort Flattened!")

func _damage_player(amount: float, p: Vector2, label: String) -> void:
	player_hp -= amount
	_splat(p, amount >= 14.0)
	floater(p + Vector2(0, -52.0 * S), label, Color("#ff8fa3"))
	if player_hp <= 0.0:
		player_hp = 0.0
		finish_game(false, "Your fort crumbled with the rival fort at " + str(int(ceil(enemy_hp))) + " HP. Duck the telegraphed volleys!")

func game_update(delta: float) -> void:
	cooldown = maxf(0.0, cooldown - delta)
	throw_anim = maxf(0.0, throw_anim - delta)
	enemy_anim = maxf(0.0, enemy_anim - delta)
	if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_SPACE):
		ducking = true
	elif ducking and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		ducking = false
	# enemy volley cycle
	enemy_t -= delta
	match enemy_phase:
		0:
			if enemy_t <= 0.0:
				enemy_phase = 1
				enemy_t = 0.75
				play_sfx("click", 1.7)
		1:
			if enemy_t <= 0.0:
				enemy_phase = 2
				volley_left = mini(1 + level / 3, 3)
				volley_t = 0.0
		2:
			volley_t -= delta
			if volley_t <= 0.0 and volley_left > 0:
				_enemy_throw()
				volley_left -= 1
				volley_t = 0.3
			if volley_left <= 0:
				enemy_phase = 0
				enemy_t = maxf(2.3, 4.5 - float(level) * 0.38)
				_new_wind()
	# snowballs
	for i in range(balls.size() - 1, -1, -1):
		var b: Dictionary = balls[i]
		var v: Vector2 = Vector2(b["v"]) + Vector2(wind, GRAV * S) * delta
		var p: Vector2 = Vector2(b["p"]) + v * delta
		b["v"] = v
		b["p"] = p
		var friendly: bool = bool(b["friendly"])
		var hit: bool = false
		if friendly:
			if p.distance_to(_kid_pos(false)) < 46.0 * S:
				_damage_enemy(18.0, p, "BONK!", 90)
				hit = true
			elif _fort_rect(false).has_point(p):
				_damage_enemy(12.0, p, "FORT HIT!", 55)
				hit = true
		else:
			if p.distance_to(_kid_pos(true)) < 46.0 * S:
				if ducking:
					add_score(25)
					_splat(p, false)
					floater(p + Vector2(0, -56.0 * S), "BLOCKED! +25", Color("#7bf1d3"))
					player_hp = maxf(1.0, player_hp - 2.0)
				else:
					_damage_player(16.0, p, "SPLAT! -16")
				hit = true
			elif _fort_rect(true).has_point(p):
				_damage_player(11.0, p, "FORT HIT! -11")
				hit = true
		if not hit and p.y > _ground_y() - 6.0 * S:
			_splat(Vector2(p.x, _ground_y() - 4.0 * S), false)
			hit = true
		if hit or p.x < -80.0 * S or p.x > W + 80.0 * S:
			balls.remove_at(i)
			if state != State.PLAY:
				return
	for sp in splats:
		sp["t"] = float(sp["t"]) + delta
	splats = splats.filter(func(sp): return float(sp["t"]) < 0.8)

func setup_demo() -> void:
	level = 2
	game_start()
	score = 610
	player_hp = 72.0
	enemy_hp = enemy_max * 0.55
	wind = 70.0 * S
	aiming = true
	aim_pos = _launch_pos() + Vector2(330.0, -190.0) * S
	balls.append({"p": Vector2(W * 0.52, H * 0.3), "v": Vector2(430.0, -60.0) * S, "friendly": true})
	balls.append({"p": Vector2(W * 0.68, H * 0.38), "v": Vector2(-390.0, 30.0) * S, "friendly": false})
	enemy_phase = 1
	enemy_t = 2.5

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#8ec9ee"))
	draw_circle(c + Vector2(0, r * 0.95), r * 0.72, Color("#f4faff"))
	_draw_fort(Rect2(c + Vector2(-r * 0.92, r * 0.06), Vector2(r * 0.72, r * 0.66)), Color("#ffcf3f"), 1.0, true)
	_draw_fort(Rect2(c + Vector2(r * 0.2, r * 0.06), Vector2(r * 0.72, r * 0.66)), Color("#ff6b6b"), 0.6, false)
	_draw_kid(c + Vector2(-r * 0.56, -r * 0.08), r * 0.34, Color("#ff6b6b"), 1.0, 0.0)
	_draw_kid(c + Vector2(r * 0.56, -r * 0.08), r * 0.34, Color("#4dabf7"), -1.0, 0.0)
	for i in 7:
		var t: float = float(i) / 6.0
		draw_circle(c + Vector2(lerpf(-0.42, 0.42, t) * r, (-0.3 - sin(t * PI) * 0.42) * r), r * 0.04, Color.WHITE)
	draw_circle(c + Vector2(0, -r * 0.76), r * 0.14, Color.WHITE)

func _draw_fort(rect: Rect2, flag: Color, hp_frac: float, friendly: bool) -> void:
	# crumbling: battlements drop away as HP falls
	var crumble: float = (1.0 - hp_frac) * 26.0 * S
	rr(Rect2(rect.position + Vector2(0, crumble * 0.4), rect.size - Vector2(0, crumble * 0.4)),
		Color("#eef7fd"), 12.0 * S, Color("#bcd9ea"), 3)
	for k in 3:
		var bx: float = rect.position.x + rect.size.x * (0.04 + 0.34 * float(k))
		var bh: float = (30.0 - crumble * (0.5 + 0.3 * float(k % 2))) * S
		if bh > 6.0 * S:
			rr(Rect2(bx, rect.position.y - bh + crumble * 0.4, rect.size.x * 0.24, bh), Color("#eef7fd"), 7.0 * S, Color("#bcd9ea"), 3)
	for k in 3:
		var yy: float = rect.position.y + rect.size.y * (0.32 + 0.24 * float(k))
		draw_line(Vector2(rect.position.x + 16.0 * S, yy), Vector2(rect.position.x + rect.size.x - 16.0 * S, yy), Color("#cfe6f4"), 5.0 * S)
	# cracks when hurt
	if hp_frac < 0.65:
		var cx0: float = rect.get_center().x
		draw_polyline(PackedVector2Array([
			Vector2(cx0 - 30.0 * S, rect.position.y + 24.0 * S), Vector2(cx0 - 8.0 * S, rect.position.y + 70.0 * S),
			Vector2(cx0 - 34.0 * S, rect.position.y + 116.0 * S)]), Color("#9fc3d9"), 4.0 * S)
	if hp_frac < 0.35:
		var cx1: float = rect.get_center().x + 56.0 * S
		draw_polyline(PackedVector2Array([
			Vector2(cx1, rect.position.y + 18.0 * S), Vector2(cx1 - 22.0 * S, rect.position.y + 76.0 * S),
			Vector2(cx1 + 6.0 * S, rect.position.y + 128.0 * S)]), Color("#9fc3d9"), 4.0 * S)
	# flag
	var pole_x: float = rect.get_center().x
	var pole_top: float = rect.position.y - 74.0 * S
	draw_line(Vector2(pole_x, rect.position.y), Vector2(pole_x, pole_top), Color("#8a5a2b"), 6.0 * S)
	var wave: float = sin(time * 4.0 + pole_x * 0.02) * 6.0 * S
	var dir: float = 1.0 if friendly else -1.0
	draw_colored_polygon(PackedVector2Array([
		Vector2(pole_x, pole_top), Vector2(pole_x + dir * 52.0 * S, pole_top + 15.0 * S + wave),
		Vector2(pole_x, pole_top + 32.0 * S)]), flag)
	# snowball pile at base
	for k in 4:
		var pp: Vector2 = Vector2(rect.position.x + rect.size.x * (0.16 + 0.22 * float(k)), rect.position.y + rect.size.y - 8.0 * S)
		draw_circle(pp, 17.0 * S, Color.WHITE)
		draw_arc(pp, 17.0 * S, 0.4, 2.6, 14, Color("#cfe6f4"), 3.0 * S)

func _draw_kid(p: Vector2, r: float, hat: Color, face: float, arm_up: float) -> void:
	# coat body
	draw_colored_polygon(PackedVector2Array([
		p + Vector2(-r * 0.72, r * 1.25), p + Vector2(r * 0.72, r * 1.25),
		p + Vector2(r * 0.46, r * 0.34), p + Vector2(-r * 0.46, r * 0.34)]), hat.darkened(0.18))
	# throwing arm
	var shoulder: Vector2 = p + Vector2(face * r * 0.42, r * 0.52)
	var hand: Vector2 = shoulder + Vector2(face * r * (0.75 - arm_up * 0.3), -r * (0.25 + arm_up * 0.85))
	draw_line(shoulder, hand, hat.darkened(0.18), r * 0.34)
	draw_circle(hand, r * 0.2, Color("#ffd9a0"))
	if arm_up > 0.4:
		draw_circle(hand + Vector2(0, -r * 0.22), r * 0.26, Color.WHITE)
	# head, bobble hat, scarf, face
	draw_circle(p, r * 0.62, Color("#ffd9a0"))
	var dome := PackedVector2Array()
	for i in 15:
		var a: float = PI + float(i) / 14.0 * PI
		dome.append(p + Vector2(cos(a) * r * 0.66, sin(a) * r * 0.6 - r * 0.08))
	dome.append(p + Vector2(r * 0.66, -r * 0.08))
	dome.append(p + Vector2(-r * 0.66, -r * 0.08))
	draw_colored_polygon(dome, hat)
	rr(Rect2(p + Vector2(-r * 0.68, -r * 0.2), Vector2(r * 1.36, r * 0.26)), hat.lightened(0.25), r * 0.12)
	draw_circle(p + Vector2(0, -r * 0.78), r * 0.22, Color.WHITE)
	draw_circle(p + Vector2(face * r * 0.24, r * 0.1), r * 0.09, Color("#263238"))
	draw_circle(p + Vector2(-face * r * 0.22, r * 0.1), r * 0.09, Color("#263238"))
	draw_circle(p + Vector2(face * r * 0.42, r * 0.3), r * 0.14, Color(1, 0.6, 0.65, 0.7))
	draw_arc(p + Vector2(face * r * 0.08, r * 0.2), r * 0.24, 0.3, 2.6, 12, Color("#7a4a21"), r * 0.08)
	rr(Rect2(p + Vector2(-r * 0.58, r * 0.44), Vector2(r * 1.16, r * 0.3)), Color("#ffd60a") if face > 0.0 else Color("#69f0ae"), r * 0.14)

func _hp_bar(rect: Rect2, frac: float, label: String, bar_col: Color) -> void:
	rr(rect, Color(0, 0, 0, 0.42), rect.size.y / 2.0, Color(1, 1, 1, 0.35), 2)
	var inner: Rect2 = rect.grow(-5.0 * S)
	if frac > 0.01:
		rr(Rect2(inner.position, Vector2(inner.size.x * clampf(frac, 0.0, 1.0), inner.size.y)), bar_col, inner.size.y / 2.0)
	rr(Rect2(rect.get_center() - Vector2(118.0, 17.0) * S, Vector2(236.0, 34.0) * S), Color(0, 0, 0, 0.55), 17.0 * S)
	text_center(label, rect.get_center(), 23.0 * S, Color.WHITE, 236.0 * S)

func game_draw() -> void:
	var gy: float = _ground_y()
	# pines + falling snow + ground
	for tx in [0.3, 0.5, 0.7]:
		var base := Vector2(W * tx, gy + 8.0 * S)
		draw_line(base, base + Vector2(0, -60.0 * S), Color("#6d4c2f"), 13.0 * S)
		for k in 3:
			var ww: float = (92.0 - float(k) * 24.0) * S
			var yy: float = gy - (44.0 + float(k) * 62.0) * S
			draw_colored_polygon(PackedVector2Array([
				Vector2(base.x - ww, yy), Vector2(base.x + ww, yy), Vector2(base.x, yy - 96.0 * S)]), Color("#2e7d6b"))
		draw_circle(Vector2(base.x, gy - 252.0 * S), 15.0 * S, Color.WHITE)
	draw_rect(Rect2(0, gy, W, H - gy), Color("#f4faff"))
	draw_circle(Vector2(W * 0.5, gy + 130.0 * S), W * 0.42, Color("#e3f1fb"))
	for i in 46:
		var sx: float = fmod(float(i) * 137.0 * S + time * (26.0 + wind * 0.35), W + 40.0 * S) - 20.0 * S
		var sy: float = fmod(float(i) * 89.0 * S + time * 74.0 * S, gy)
		draw_circle(Vector2(sx, sy), 3.4 * S, Color(1, 1, 1, 0.85))
	# kids behind forts (shield board when ducking)
	_draw_kid(_kid_pos(true), 46.0 * S, Color("#ff6b6b"), 1.0, 1.0 if aiming or throw_anim > 0.0 else 0.0)
	_draw_kid(_kid_pos(false), 46.0 * S, Color("#4dabf7"), -1.0, 1.0 if enemy_phase == 1 or enemy_anim > 0.0 else 0.0)
	_draw_fort(_fort_rect(true), Color("#ffcf3f"), player_hp / 100.0, true)
	_draw_fort(_fort_rect(false), Color("#ff6b6b"), enemy_hp / enemy_max, false)
	if ducking:
		var kp: Vector2 = _kid_pos(true)
		rr(Rect2(kp + Vector2(-8.0, -78.0) * S, Vector2(96.0, 118.0) * S), Color("#c98a4b"), 14.0 * S, Color("#8a5a2b"), 4)
		for k in 3:
			draw_line(kp + Vector2(14.0 + float(k) * 26.0, -70.0) * S, kp + Vector2(14.0 + float(k) * 26.0, 32.0) * S, Color("#a06a33"), 5.0 * S)
		text_center("BLOCK!", kp + Vector2(40.0, -104.0) * S, 26.0 * S, Color("#7bf1d3"), 200.0 * S)
	# enemy telegraph
	if enemy_phase == 1:
		var ep: Vector2 = _kid_pos(false) + Vector2(0, -118.0 * S + sin(time * 10.0) * 6.0 * S)
		draw_circle(ep, 27.0 * S, Color("#ff5252"))
		text_center("!", ep, 40.0 * S, Color.WHITE, 60.0 * S)
	# aim arc preview + power
	if aiming:
		var v: Vector2 = _aim_vel()
		var p: Vector2 = _launch_pos()
		var vv: Vector2 = v
		for i in 20:
			var dt: float = 0.09
			vv += Vector2(wind, GRAV * S) * dt
			p += vv * dt
			if p.y > gy:
				break
			draw_circle(p, (7.0 - float(i) * 0.18) * S, Color(1, 1, 1, 0.9 - float(i) * 0.032))
		var power: float = clampf(v.length() / (1040.0 * S), 0.0, 1.0)
		var lp: Vector2 = _launch_pos()
		rr(Rect2(lp + Vector2(-66.0, -118.0) * S, Vector2(132.0, 20.0) * S), Color(0, 0, 0, 0.45), 10.0 * S)
		rr(Rect2(lp + Vector2(-62.0, -114.0) * S, Vector2(124.0 * power, 12.0) * S),
			Color("#69f0ae") if power < 0.65 else Color("#ffcf3f"), 6.0 * S)
		text_center("POWER", lp + Vector2(0, -134.0) * S, 20.0 * S, Color.WHITE, 160.0 * S)
	# balls + splats
	for b in balls:
		var bp: Vector2 = b["p"]
		draw_ellipse_shadow(bp, gy)
		draw_circle(bp, 17.0 * S, Color.WHITE)
		draw_arc(bp, 17.0 * S, 0.4, 2.8, 16, Color("#bcd9ea"), 3.5 * S)
		draw_circle(bp + Vector2(-6.0, -6.0) * S, 5.0 * S, Color("#eef7fd"))
	for sp in splats:
		var sp_p: Vector2 = sp["p"]
		var a: float = 1.0 - float(sp["t"]) / 0.8
		for k in 7:
			var ang: float = float(k) * TAU / 7.0
			draw_circle(sp_p + Vector2(cos(ang), sin(ang)) * 30.0 * S * (1.0 - a * 0.4), 9.0 * S * a, Color(1, 1, 1, a * 0.9))
	# reload indicator
	if cooldown > 0.0 and not aiming:
		text_center("packing snowball…", _launch_pos() + Vector2(56.0, -84.0) * S, 22.0 * S, Color.WHITE, 300.0 * S)
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	_hp_bar(Rect2(margin(), top_y() + 66.0 * S, 370.0 * S, 44.0 * S), player_hp / 100.0,
		"YOUR FORT  " + str(int(ceil(player_hp))), Color("#69f0ae"))
	_hp_bar(Rect2(W - margin() - 370.0 * S, top_y() + 66.0 * S, 370.0 * S, 44.0 * S), enemy_hp / enemy_max,
		"RIVAL FORT  " + str(int(ceil(enemy_hp))), Color("#ff8a80"))
	var wind_txt: String = "WIND  calm" if absf(wind) < 26.0 * S else ("WIND  " + ("→→" if wind > 60.0 * S else ("→" if wind > 0.0 else ("←←" if wind < -60.0 * S else "←"))))
	chip(Rect2(W * 0.5 - 104.0 * S, top_y() + 66.0 * S, 208.0 * S, 44.0 * S), wind_txt, 23.0)
	# duck button (custom, handled in press/drag/release)
	var dr: Rect2 = _duck_rect()
	rr(dr, Color("#2e9e6b") if ducking else Color(0, 0, 0, 0.42), 20.0 * S, Color(1, 1, 1, 0.5), 2)
	text_center("HOLD TO DUCK", dr.get_center(), 25.0 * S, Color.WHITE, dr.size.x - 16.0 * S)

func draw_ellipse_shadow(p: Vector2, gy: float) -> void:
	var h_frac: float = clampf(1.0 - (gy - p.y) / (520.0 * S), 0.15, 1.0)
	var pts := PackedVector2Array()
	for i in 17:
		var a: float = float(i) / 16.0 * TAU
		pts.append(Vector2(p.x + cos(a) * 26.0 * S * h_frac, gy - 4.0 * S + sin(a) * 7.0 * S * h_frac))
	draw_colored_polygon(pts, Color(0.35, 0.55, 0.75, 0.3 * h_frac))
