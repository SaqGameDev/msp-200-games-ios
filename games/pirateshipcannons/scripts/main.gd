extends "res://scripts/framework.gd"
# Pirate Ship Cannons — broadside duels: aim the arc, mind the wind, sink the rival.

var angle_deg: float = 38.0
var power: float = 0.62 # 0..1
var aiming: bool = false
var shells: Array = [] # {p, v, side, delay}
var player_hp: float = 100.0
var enemy_hp: float = 100.0
var player_max: float = 100.0
var enemy_max: float = 100.0
var reload: float = 0.0
var enemy_timer: float = 4.0
var wind: float = 0.0 # px/s^2 horizontal accel, + blows right
var enemy_y: float = 0.0
var enemy_phase: float = 0.0
var sink_t: float = -1.0 # >=0 sinking animation (enemy)
var sink_player_t: float = -1.0
var shots_fired: int = 0
var hits: int = 0
var splashes: Array = [] # {p, t}
var volley_active: bool = false

const GRAV: float = 560.0

func config() -> Dictionary:
	return {
		"title": "Pirate Ship Cannons",
		"tagline": "Aim the broadside, read the wind, sink the rival ship!",
		"howto": "Drag anywhere to aim your cannons — the dotted arc shows where shells will fly. Tap FIRE for a 3-shell broadside!\n\nWind pushes shells sideways, so check the wind arrow before firing. The enemy ship sails up and down and fires back. From level 2, rocky islands block low arcs.\n\nSink the rival before your hull gives out. Direct hits score big!",
		"seed": 16787, "sfx_base": 300.0,
		"music_notes": [196.0, 246.9, 293.7, 392.0, 329.6, 293.7],
		"palette": {"bg_top": Color("#7ec8e3"), "bg_bottom": Color("#14666b"), "accent": Color("#e63946"), "accent2": Color("#ffd60a"), "panel": Color("#123a4a")},
		"over_demo": "Your ship slipped beneath the waves. The sea keeps its secrets!",
	}

func water_y() -> float:
	return H - 118.0 * S

func player_pos() -> Vector2:
	return Vector2(205.0 * S, water_y() - 26.0 * S + sin(time * 1.4) * 5.0 * S)

func enemy_pos() -> Vector2:
	var bob := sin(time * 1.1 + 2.0) * 5.0 * S
	return Vector2(W - 215.0 * S, enemy_y + bob)

func cannon_pos() -> Vector2:
	return player_pos() + Vector2(88, -38) * S

func enemy_cannon_pos() -> Vector2:
	return enemy_pos() + Vector2(-88, -38) * S

func island_pos() -> Vector2:
	return Vector2(W * 0.52, water_y() - 6.0 * S)

func has_island() -> bool:
	return level >= 2

func game_start() -> void:
	shells.clear()
	splashes.clear()
	angle_deg = 38.0
	power = 0.62
	aiming = false
	player_max = 100.0
	enemy_max = 80.0 + 25.0 * float(level)
	player_hp = player_max
	enemy_hp = enemy_max
	reload = 0.0
	enemy_timer = 4.5
	enemy_phase = rng.randf_range(0.0, TAU)
	enemy_y = water_y() - 90.0 * S
	sink_t = -1.0
	sink_player_t = -1.0
	shots_fired = 0
	hits = 0
	volley_active = false
	_new_wind()
	set_hint("Drag to aim the arc, then tap FIRE! Watch the wind!")

func _new_wind() -> void:
	var max_wind := 26.0 + 16.0 * float(level)
	wind = rng.randf_range(-max_wind, max_wind)
	if absf(wind) < 8.0:
		wind = 8.0 * signf(wind if wind != 0.0 else 1.0)

func setup_demo() -> void:
	enemy_y = water_y() - 150.0 * S
	enemy_hp = enemy_max * 0.55
	player_hp = 78.0
	wind = 34.0
	angle_deg = 42.0
	power = 0.72
	aiming = true
	shells.append({"p": Vector2(W * 0.42, H * 0.3), "v": Vector2(420, -60) * S, "side": "player", "delay": 0.0})
	shells.append({"p": Vector2(W * 0.36, H * 0.38), "v": Vector2(430, 10) * S, "side": "player", "delay": 0.0})
	shells.append({"p": Vector2(W * 0.68, H * 0.34), "v": Vector2(-400, -20) * S, "side": "enemy", "delay": 0.0})
	splashes.append({"p": Vector2(W * 0.6, water_y()), "t": 0.15})

func _aim_from(pos: Vector2) -> void:
	var c := cannon_pos()
	var d := pos - c
	angle_deg = clampf(rad_to_deg(atan2(-d.y, maxf(d.x, 30.0 * S))), 6.0, 78.0)
	power = clampf(d.length() / (560.0 * S), 0.25, 1.0)

func game_press(pos: Vector2) -> void:
	aiming = true
	_aim_from(pos)

func game_drag(pos: Vector2, _relative: Vector2) -> void:
	aiming = true
	_aim_from(pos)

func game_release(_pos: Vector2) -> void:
	pass # keep the aim; FIRE button shoots

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	match k:
		KEY_UP, KEY_W:
			angle_deg = clampf(angle_deg + 2.0, 6.0, 78.0)
		KEY_DOWN, KEY_S:
			angle_deg = clampf(angle_deg - 2.0, 6.0, 78.0)
		KEY_RIGHT, KEY_D:
			power = clampf(power + 0.04, 0.25, 1.0)
		KEY_LEFT, KEY_A:
			power = clampf(power - 0.04, 0.25, 1.0)
		KEY_SPACE, KEY_ENTER:
			_fire()

func game_button(id: String) -> bool:
	if id == "fire":
		_fire()
		return true
	return false

func _muzzle_speed() -> float:
	return lerpf(430.0, 880.0, power) * S

func _fire() -> void:
	if reload > 0.0 or sink_t >= 0.0 or sink_player_t >= 0.0:
		return
	reload = 1.7
	volley_active = true
	shots_fired += 1
	play_sfx("explode", 1.15)
	add_shake(5.0)
	var c := cannon_pos()
	for i in 3:
		var a := deg_to_rad(angle_deg + rng.randf_range(-1.6, 1.6))
		var sp := _muzzle_speed() * rng.randf_range(0.97, 1.03)
		shells.append({
			"p": c + Vector2(0, float(i - 1) * 16.0 * S),
			"v": Vector2(cos(a), -sin(a)) * sp,
			"side": "player", "delay": float(i) * 0.13,
		})
	burst(c + Vector2(26, -8) * S, Color(1, 0.85, 0.5, 0.9), 12, 200.0)

func _enemy_fire() -> void:
	play_sfx("explode", 0.95)
	var c := enemy_cannon_pos()
	var target := player_pos() + Vector2(0, -20) * S
	# Solve a nice arc to the player, then add level-scaled error.
	var dist := c.x - target.x
	var flight := clampf(dist / (520.0 * S), 1.1, 2.0)
	var vx := -dist / flight
	var vy := (target.y - c.y - 0.5 * GRAV * S * flight * flight) / flight
	var err := maxf(0.03, 0.16 - 0.018 * float(level))
	for i in 3:
		var v := Vector2(vx, vy)
		v.x *= rng.randf_range(1.0 - err, 1.0 + err)
		v.y *= rng.randf_range(1.0 - err * 0.7, 1.0 + err * 0.7)
		# enemy shells ignore wind drift compensation: wind still applies in flight
		shells.append({
			"p": c + Vector2(0, float(i - 1) * 16.0 * S),
			"v": v, "side": "enemy", "delay": float(i) * 0.15,
		})
	burst(c + Vector2(-26, -8) * S, Color(1, 0.85, 0.5, 0.9), 10, 180.0)

func _ship_hit(p: Vector2, center: Vector2) -> bool:
	# hull + masts hitbox
	var hull := Rect2(center + Vector2(-118, -34) * S, Vector2(236, 62) * S)
	if hull.has_point(p):
		return true
	var sail := Rect2(center + Vector2(-62, -196) * S, Vector2(124, 150) * S)
	return sail.has_point(p) and rng.randf() < 0.55

func game_update(delta: float) -> void:
	reload = maxf(0.0, reload - delta)
	enemy_phase += delta * (0.32 + 0.05 * float(level))
	var mid_y := water_y() - 95.0 * S
	var amp := (58.0 + 7.0 * float(level)) * S
	enemy_y = mid_y + sin(enemy_phase) * amp
	if sink_t >= 0.0:
		sink_t += delta
		if sink_t > 2.0:
			var acc := int(round(100.0 * float(hits) / maxf(1.0, float(shots_fired * 3))))
			add_score(300 + int(player_hp) * 4 + acc * 2)
			finish_game(true, "Rival sunk! Hull %d%%, shell accuracy %d%%." % [int(player_hp), acc], "Victory at Sea!")
		return
	if sink_player_t >= 0.0:
		sink_player_t += delta
		if sink_player_t > 2.0:
			finish_game(false, "Your ship went down on level %d. Adjust for the wind!" % level)
		return
	enemy_timer -= delta
	if enemy_timer <= 0.0:
		_enemy_fire()
		enemy_timer = maxf(2.6, 5.2 - 0.3 * float(level)) * rng.randf_range(0.85, 1.15)
	# shells
	for i in range(shells.size() - 1, -1, -1):
		var sh: Dictionary = shells[i]
		if float(sh["delay"]) > 0.0:
			sh["delay"] = float(sh["delay"]) - delta
			continue
		var p: Vector2 = sh["p"]
		var v: Vector2 = sh["v"]
		v.y += GRAV * S * delta
		v.x += wind * S * delta
		p += v * delta
		sh["p"] = p
		sh["v"] = v
		var side := str(sh["side"])
		var dead := false
		# island blocks
		if has_island():
			var ip := island_pos()
			if p.distance_to(ip + Vector2(0, -34) * S) < 72.0 * S and p.y > ip.y - 120.0 * S:
				burst(p, Color("#c9a86a"), 14, 240.0)
				play_sfx("hit", 0.8)
				floater(p, "BLOCKED!", Color("#ffe8c2"))
				dead = true
		if not dead and side == "player" and _ship_hit(p, enemy_pos()):
			dead = true
			hits += 1
			var dmg := rng.randf_range(9.0, 15.0)
			enemy_hp -= dmg
			add_score(60)
			floater(p, "HIT +%d" % 60, Color("#ffd60a"))
			burst(p, Color("#ff9e00"), 18, 300.0)
			play_sfx("explode", 1.3)
			add_shake(4.0)
			if enemy_hp <= 0.0:
				enemy_hp = 0.0
				sink_t = 0.0
				add_score(250)
				burst(enemy_pos() + Vector2(0, -60) * S, Color("#ffd60a"), 34, 380.0)
				play_sfx("explode", 0.7)
				set_hint("She's going down!")
		elif not dead and side == "enemy" and _ship_hit(p, player_pos()):
			dead = true
			var dmg2 := rng.randf_range(7.0, 12.0) + float(level)
			player_hp -= dmg2
			floater(p, "HULL HIT!", Color("#ff6b6b"))
			burst(p, Color("#ff9e00"), 16, 300.0)
			play_sfx("explode", 1.1)
			add_shake(7.0)
			if player_hp <= 0.0:
				player_hp = 0.0
				sink_player_t = 0.0
				play_sfx("explode", 0.6)
		if not dead and p.y >= water_y() + 6.0 * S:
			dead = true
			splashes.append({"p": Vector2(p.x, water_y()), "t": 0.0})
			play_sfx("splash", 1.1)
			if side == "player":
				var near := absf(p.x - enemy_pos().x)
				if near < 170.0 * S:
					floater(Vector2(p.x, water_y() - 40.0 * S), "SO CLOSE!", Color.WHITE)
					add_score(10)
		if dead or p.x < -80.0 or p.x > W + 80.0:
			shells.remove_at(i)
	for i in range(splashes.size() - 1, -1, -1):
		splashes[i]["t"] = float(splashes[i]["t"]) + delta
		if float(splashes[i]["t"]) > 0.7:
			splashes.remove_at(i)
	# wind shifts once your whole volley has landed
	if volley_active:
		var any_player := false
		for sh in shells:
			if str(sh["side"]) == "player":
				any_player = true
		if not any_player and sink_t < 0.0:
			volley_active = false
			_new_wind()
			floater(Vector2(W * 0.5, top_y() + 140.0 * S), "Wind shifts!", Color.WHITE)

func _trajectory_points() -> Array:
	var pts: Array = []
	var p := cannon_pos()
	var a := deg_to_rad(angle_deg)
	var v := Vector2(cos(a), -sin(a)) * _muzzle_speed()
	var dt := 0.09
	for i in 26:
		v.y += GRAV * S * dt
		v.x += wind * S * dt
		p += v * dt
		if p.y > water_y():
			break
		pts.append(p)
	return pts

# ---------- drawing ----------
func _draw_ship(c: Vector2, flip: float, hull_col: Color, sail_col: Color, flag_col: Color, sink: float, hp_frac: float) -> void:
	var tilt := 0.0
	var drop := 0.0
	if sink >= 0.0:
		tilt = clampf(sink * 0.16, 0.0, 0.42) * flip
		drop = sink * 42.0 * S
	var cc := c + Vector2(0, drop)
	var cs := cos(tilt)
	var sn := sin(tilt)
	var tr := func(v: Vector2) -> Vector2:
		var local := Vector2(v.x * flip, v.y) * S
		return cc + Vector2(local.x * cs - local.y * sn, local.x * sn + local.y * cs)
	# hull
	var hull := PackedVector2Array()
	for v in [Vector2(-118, -30), Vector2(118, -30), Vector2(92, 30), Vector2(-84, 30)]:
		hull.append(tr.call(v))
	draw_colored_polygon(hull, hull_col)
	var stripe := PackedVector2Array()
	for v in [Vector2(-118, -30), Vector2(118, -30), Vector2(112, -12), Vector2(-112, -12)]:
		stripe.append(tr.call(v))
	draw_colored_polygon(stripe, hull_col.lightened(0.28))
	# stern castle + bow
	var castle := PackedVector2Array()
	for v in [Vector2(-118, -30), Vector2(-118, -74), Vector2(-72, -74), Vector2(-66, -30)]:
		castle.append(tr.call(v))
	draw_colored_polygon(castle, hull_col.darkened(0.12))
	# cannon ports
	for i in 4:
		var port: Vector2 = tr.call(Vector2(-46 + i * 38, -2))
		draw_circle(port, 9.0 * S, Color("#2b1a10"))
		var muzzle: Vector2 = tr.call(Vector2(-46 + i * 38 + 16, -2))
		draw_line(port, muzzle, Color("#3a3a3a"), 7.0 * S)
	# masts + sails
	for mast in [[-38.0, 168.0], [34.0, 196.0]]:
		var mx: float = mast[0]
		var mh: float = mast[1]
		draw_line(tr.call(Vector2(mx, -30)), tr.call(Vector2(mx, -30 - mh)), Color("#6b4226"), 8.0 * S)
		for row in 2:
			var top_y := -30.0 - mh + 14.0 + float(row) * mh * 0.42
			var sw := 52.0 - float(row) * 8.0
			var sail := PackedVector2Array()
			for v in [Vector2(mx - sw, top_y), Vector2(mx + sw, top_y), Vector2(mx + sw * 0.82, top_y + mh * 0.36), Vector2(mx - sw * 0.82, top_y + mh * 0.36)]:
				sail.append(tr.call(v))
			draw_colored_polygon(sail, sail_col)
			draw_polyline(PackedVector2Array([sail[0], sail[1], sail[2], sail[3], sail[0]]), sail_col.darkened(0.25), 3.0 * S)
	# flag
	var flag_top: Vector2 = tr.call(Vector2(34, -226))
	var wave := sin(time * 6.0) * 6.0 * S
	draw_colored_polygon(PackedVector2Array([
		flag_top,
		flag_top + Vector2(flip * 52.0 * S, 10.0 * S + wave),
		flag_top + Vector2(0, 26.0 * S),
	]), flag_col)
	draw_circle(flag_top + Vector2(flip * 18.0 * S, 11.0 * S), 7.0 * S, Color.WHITE)
	# damage smoke when hurt
	if hp_frac < 0.45 and sink < 0.0:
		for i in 3:
			var sp: Vector2 = tr.call(Vector2(-20 + i * 26, -60 - i * 8))
			var rise := fmod(time * 34.0 * S + float(i) * 26.0 * S, 70.0 * S)
			draw_circle(sp + Vector2(sin(time * 2.0 + float(i)) * 8.0 * S, -rise), (10.0 + rise * 0.22) * S, Color(0.25, 0.25, 0.28, 0.35 * (1.0 - rise / (70.0 * S))))

func draw_emblem(c: Vector2, r: float) -> void:
	# mini ship on waves (drawn in local coords via ship painter scaled by S trick: use r)
	var save_s := S
	S = r / 150.0
	_draw_ship(c + Vector2(0, r * 0.42), 1.0, Color("#8a5a33"), Color("#fff6e5"), Color("#222222"), -1.0, 1.0)
	S = save_s
	for i in 3:
		draw_arc(c + Vector2((float(i) - 1.0) * r * 0.62, r * 0.78), r * 0.3, PI, TAU, 14, Color("#4cc9f0"), r * 0.07)
	draw_circle(c + Vector2(r * 0.85, -r * 0.75), r * 0.13, Color("#2b2b2b"))
	draw_circle(c + Vector2(r * 0.62, -r * 0.55), r * 0.09, Color(1, 1, 1, 0.5))

func game_draw() -> void:
	# sun + clouds
	draw_circle(Vector2(W * 0.5, 108.0 * S), 44.0 * S, Color(1, 0.92, 0.55, 0.9))
	draw_circle(Vector2(W * 0.5, 108.0 * S), 58.0 * S, Color(1, 0.92, 0.55, 0.25))
	for i in 4:
		var cx := fmod(float(i) * 360.0 * S + time * (10.0 + wind * 0.25) * S, W + 260.0 * S) - 130.0 * S
		var cy := (74.0 + float(i % 2) * 52.0) * S
		for k in 3:
			draw_circle(Vector2(cx + (float(k) - 1.0) * 38.0 * S, cy + (6.0 if k == 1 else 12.0) * S), (30.0 - absf(float(k) - 1.0) * 7.0) * S, Color(1, 1, 1, 0.85))
	# sea
	var wy := water_y()
	draw_rect(Rect2(0, wy, W, H - wy), Color("#0e7c86"))
	draw_rect(Rect2(0, wy, W, 10.0 * S), Color("#39c2c9"))
	for i in 16:
		var wx := fmod(float(i) * 97.0 * S + time * 42.0 * S, W + 80.0 * S) - 40.0 * S
		var wyy := wy + (26.0 + float(i % 3) * 26.0) * S
		draw_arc(Vector2(wx, wyy), 26.0 * S, PI * 1.08, PI * 1.92, 12, Color(1, 1, 1, 0.35), 4.0 * S)
	# island
	if has_island():
		var ip := island_pos()
		var mound := PackedVector2Array()
		for i in 17:
			var a := PI * float(i) / 16.0
			mound.append(ip + Vector2(cos(a) * 105.0 * S, -sin(a) * 74.0 * S + 8.0 * S))
		draw_colored_polygon(mound, Color("#c9a86a"))
		draw_circle(ip + Vector2(-30, -52) * S, 26.0 * S, Color("#a98a52"))
		draw_circle(ip + Vector2(38, -40) * S, 20.0 * S, Color("#b5945c"))
		# palm
		var trunk_top := ip + Vector2(14, -128) * S
		draw_line(ip + Vector2(0, -58) * S, trunk_top, Color("#7f4f24"), 10.0 * S)
		for k in 5:
			var a := -PI * 0.92 + float(k) * PI * 0.21
			var tip := trunk_top + Vector2(cos(a) * 58.0, sin(a) * 34.0 + 18.0) * S
			draw_line(trunk_top, tip, Color("#2a9d4f"), 8.0 * S)
	# trajectory dots
	if sink_t < 0.0 and sink_player_t < 0.0:
		var pts := _trajectory_points()
		for i in pts.size():
			var p: Vector2 = pts[i]
			var a := 0.95 - float(i) / float(maxi(pts.size(), 1)) * 0.55
			draw_circle(p, (6.5 - float(i) * 0.12) * S, Color(1, 1, 1, a))
	# ships
	_draw_ship(player_pos(), 1.0, Color("#8a5a33"), Color("#fff6e5"), Color("#e63946"), sink_player_t, player_hp / player_max)
	_draw_ship(enemy_pos(), -1.0, Color("#5e503f"), Color("#3a3a4a"), Color("#222222"), sink_t, enemy_hp / enemy_max)
	# shells + splashes
	for sh in shells:
		if float(sh["delay"]) > 0.0:
			continue
		var p: Vector2 = sh["p"]
		draw_circle(p, 11.0 * S, Color("#2b2b2b"))
		draw_circle(p + Vector2(-3.5, -3.5) * S, 3.6 * S, Color(1, 1, 1, 0.75))
	for sp in splashes:
		var p: Vector2 = sp["p"]
		var t := float(sp["t"])
		for k in 5:
			var dx := (float(k) - 2.0) * 13.0 * S
			var hgt := sin(clampf(t / 0.7, 0.0, 1.0) * PI) * (44.0 - absf(float(k) - 2.0) * 9.0) * S
			draw_circle(p + Vector2(dx, -hgt), 6.0 * S, Color(0.85, 0.97, 1.0, 0.9 - t))
		draw_arc(p, (16.0 + t * 60.0) * S, PI, TAU, 16, Color(1, 1, 1, 0.6 - t * 0.7), 4.0 * S)
	# HUD
	hud("SCORE %d" % score, "LEVEL %d" % level)
	# wind indicator center-top below hud
	var wind_txt := "WIND %s %d" % ["→" if wind > 0.0 else "←", int(absf(wind))]
	chip(Rect2(W / 2.0 - 105.0 * S, top_y() + 64.0 * S, 210.0 * S, 48.0 * S), wind_txt, 25.0)
	# hull bars
	_hull_bar(Rect2(margin(), top_y() + 64.0 * S, 250.0 * S, 30.0 * S), player_hp / player_max, "YOUR HULL")
	_hull_bar(Rect2(W - margin() - 250.0 * S, top_y() + 64.0 * S, 250.0 * S, 30.0 * S), enemy_hp / enemy_max, "RIVAL HULL")
	# aim readout + FIRE button
	var aim_txt := "ANGLE %d°  POWER %d%%" % [int(angle_deg), int(power * 100.0)]
	chip(Rect2(margin(), bottom_y() - 58.0 * S, 300.0 * S, 50.0 * S), aim_txt, 24.0)
	var fire_rect := Rect2(W - margin() - 230.0 * S, bottom_y() - 96.0 * S, 230.0 * S, 88.0 * S)
	if reload > 0.0:
		add_button("fire", fire_rect, "RELOADING…", Color(0.45, 0.45, 0.5, 0.9), Color.WHITE, 27.0)
		rr(Rect2(fire_rect.position, Vector2(fire_rect.size.x * (1.0 - reload / 1.7), 10.0 * S)), Color("#ffd60a"), 5.0 * S)
	else:
		add_button("fire", fire_rect, "FIRE!", col("accent"), Color.WHITE, 42.0)

func _hull_bar(rect: Rect2, frac: float, label: String) -> void:
	rr(rect, Color(0, 0, 0, 0.45), 15.0 * S, Color(1, 1, 1, 0.35), 1)
	var c := Color("#2ee66b") if frac > 0.5 else (Color("#ffd60a") if frac > 0.25 else Color("#ff6b6b"))
	rr(Rect2(rect.position + Vector2(3, 3) * S, Vector2((rect.size.x - 6.0 * S) * clampf(frac, 0.0, 1.0), rect.size.y - 6.0 * S)), c, 12.0 * S)
	text_center(label, rect.get_center(), 20.0 * S, Color.WHITE, rect.size.x)
