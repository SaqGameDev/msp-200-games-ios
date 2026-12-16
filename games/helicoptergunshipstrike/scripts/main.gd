extends "res://scripts/framework.gd"
# Helicopter Gunship Strike — side-scrolling flight: guns, rockets, winch rescues.

var heli := Vector2.ZERO # screen pos
var heli_target := Vector2.ZERO
var heli_vel := Vector2.ZERO
var cam_x: float = 0.0
var world_len: float = 6000.0
var hp: float = 100.0
var fuel: float = 100.0
var rockets: int = 8
var rocket_cd: float = 0.0
var gun_timer: float = 0.0
var firing: bool = false
var flying_drag: bool = false
var targets: Array = [] # {wx, kind, hp, vx, shoot_t, alive, flash}
var pilots: Array = [] # {wx, state, progress} state 0 wait 1 winching 2 rescued
var drums: Array = [] # {wx, taken}
var bullets: Array = [] # world {p, v}
var shells: Array = [] # enemy world {p, v}
var rocket_list: Array = [] # world {p, v}
var destroyed: int = 0
var rescued: int = 0
var destroy_needed: int = 6
var rescue_needed: int = 2
var keys_held: Dictionary = {}
var rotor: float = 0.0
var crash_cd: float = 0.0

func config() -> Dictionary:
	return {
		"title": "Helicopter Gunship Strike",
		"tagline": "Blast the convoy, winch up stranded pilots, watch your fuel!",
		"howto": "Drag to fly your gunship — push right to speed up the scroll. Hold the GUNS button to fire, tap ROCKET for splash damage (limited ammo!).\n\nMission: destroy the target quota AND rescue the stranded pilots. To rescue, hover low and steady over a waving pilot while the winch lifts them up.\n\nTurrets and tanks shoot back, hills bite, and fuel always drains — grab red fuel drums by flying low over them!",
		"seed": 17090, "sfx_base": 340.0,
		"music_notes": [196.0, 196.0, 246.9, 293.7, 246.9, 220.0],
		"palette": {"bg_top": Color("#87b5d6"), "bg_bottom": Color("#e8d8a8"), "accent": Color("#386641"), "accent2": Color("#ff9e00"), "panel": Color("#24382a")},
		"over_demo": "The gunship limped home. The pilots are still counting on you!",
	}

func ground_y(wx: float) -> float:
	var h := sin(wx * 0.0011 / S) * 46.0 + sin(wx * 0.0027 / S + 1.7) * 30.0 + sin(wx * 0.00043 / S + 0.5) * 38.0
	return H * 0.86 - (h + 40.0) * S

func heli_world() -> Vector2:
	return Vector2(cam_x + heli.x, heli.y)

func guns_rect() -> Rect2:
	return Rect2(W - margin() - 196.0 * S, bottom_y() - 108.0 * S, 196.0 * S, 96.0 * S)

func rocket_rect() -> Rect2:
	return Rect2(W - margin() - 196.0 * S, bottom_y() - 224.0 * S, 196.0 * S, 96.0 * S)

func game_start() -> void:
	heli = Vector2(W * 0.34, H * 0.4)
	heli_target = heli
	heli_vel = Vector2.ZERO
	cam_x = 0.0
	world_len = (5600.0 + 650.0 * float(level)) * S
	hp = 100.0
	fuel = 100.0
	rockets = 7 + level
	rocket_cd = 0.0
	gun_timer = 0.0
	firing = false
	flying_drag = false
	bullets.clear()
	shells.clear()
	rocket_list.clear()
	destroyed = 0
	rescued = 0
	destroy_needed = 5 + level
	rescue_needed = 2 + level / 2
	crash_cd = 0.0
	keys_held.clear()
	# generate mission content spread over the world
	targets.clear()
	pilots.clear()
	drums.clear()
	var kinds := ["tank", "turret", "truck", "tank", "turret"]
	var n_targets := destroy_needed + 5
	for i in n_targets:
		var wx := lerpf(900.0 * S, world_len - 500.0 * S, float(i) / float(maxi(n_targets - 1, 1))) + rng.randf_range(-140.0, 140.0) * S
		var kind: String = kinds[i % kinds.size()]
		var thp := 3
		if kind == "turret":
			thp = 2
		elif kind == "truck":
			thp = 2
		targets.append({
			"wx": wx, "kind": kind, "hp": thp, "maxhp": thp,
			"vx": (55.0 if i % 2 == 0 else -45.0) * S if kind == "truck" else 0.0,
			"shoot_t": rng.randf_range(1.2, 2.6), "alive": true, "flash": 0.0,
		})
	var n_pilots := rescue_needed + 1
	for i in n_pilots:
		var wx2 := lerpf(1500.0 * S, world_len - 900.0 * S, float(i) / float(maxi(n_pilots - 1, 1))) + rng.randf_range(-120.0, 120.0) * S
		pilots.append({"wx": wx2, "state": 0, "progress": 0.0})
	for i in 4:
		var wx3 := lerpf(1200.0 * S, world_len - 700.0 * S, float(i) / 3.0)
		drums.append({"wx": wx3, "taken": false})
	set_hint("Destroy %d targets and rescue %d pilots!" % [destroy_needed, rescue_needed])

func setup_demo() -> void:
	cam_x = 1400.0 * S
	heli = Vector2(W * 0.42, H * 0.42)
	heli_target = heli
	destroyed = 3
	rescued = 1
	fuel = 68.0
	hp = 82.0
	rockets = 6
	firing = true
	# place a tank + turret + pilot in view
	targets[0]["wx"] = cam_x + W * 0.78
	targets[0]["kind"] = "tank"
	targets[1]["wx"] = cam_x + W * 0.62
	targets[1]["kind"] = "turret"
	pilots[0]["wx"] = cam_x + heli.x
	pilots[0]["state"] = 1
	pilots[0]["progress"] = 0.55
	drums[0]["wx"] = cam_x + W * 0.9
	var hw := heli_world()
	for i in 4:
		bullets.append({"p": hw + Vector2((90.0 + float(i) * 70.0) * S, (36.0 + float(i) * 16.0) * S), "v": Vector2(640, 200) * S})
	rocket_list.append({"p": hw + Vector2(240, 90) * S, "v": Vector2(460, 90) * S})
	shells.append({"p": Vector2(cam_x + W * 0.66, H * 0.6), "v": Vector2(-300, -180) * S})

func game_press(pos: Vector2) -> void:
	if guns_rect().has_point(pos):
		firing = true
		return
	if rocket_rect().has_point(pos):
		_fire_rocket()
		return
	flying_drag = true
	heli_target = pos + Vector2(0, -80) * S

func game_drag(pos: Vector2, _relative: Vector2) -> void:
	if guns_rect().has_point(pos):
		firing = true
		return
	if flying_drag:
		heli_target = pos + Vector2(0, -80) * S

func game_release(_pos: Vector2) -> void:
	firing = false
	flying_drag = false

func game_key(k: int, pressed: bool) -> void:
	keys_held[k] = pressed
	if pressed and k in [KEY_X, KEY_K]:
		_fire_rocket()
	firing = bool(keys_held.get(KEY_SPACE, false)) or bool(keys_held.get(KEY_J, false))

func _fire_rocket() -> void:
	if rocket_cd > 0.0:
		return
	if rockets <= 0:
		play_sfx("click", 1.5)
		set_hint("Out of rockets — guns only!")
		return
	rockets -= 1
	rocket_cd = 0.75
	play_sfx("shoot", 0.6)
	rocket_list.append({"p": heli_world() + Vector2(40, 34) * S, "v": Vector2(430, 70) * S})
	burst(heli + Vector2(40, 34) * S, Color(1, 0.8, 0.5, 0.9), 8, 180.0)

func _target_pos(t: Dictionary) -> Vector2:
	var wx := float(t["wx"])
	return Vector2(wx, ground_y(wx) - 30.0 * S)

func _damage_target(idx: int, dmg: int) -> void:
	var t: Dictionary = targets[idx]
	if not bool(t["alive"]):
		return
	t["hp"] = int(t["hp"]) - dmg
	t["flash"] = 0.15
	var sp := _target_pos(t) - Vector2(cam_x, 0)
	if int(t["hp"]) <= 0:
		t["alive"] = false
		destroyed += 1
		var pts := 200
		if str(t["kind"]) == "truck":
			pts = 150
		add_score(pts)
		floater(sp + Vector2(0, -60) * S, "POOF! +%d" % pts, Color("#ffd60a"))
		burst(sp, Color("#ff9e00"), 26, 360.0)
		burst(sp, Color(0.5, 0.5, 0.52, 0.9), 14, 200.0)
		play_sfx("explode", 1.05)
		add_shake(5.0)
		_check_win()
	else:
		play_sfx("hit", 1.2)

func _check_win() -> void:
	if destroyed >= destroy_needed and rescued >= rescue_needed:
		add_score(int(fuel) * 5 + int(hp) * 5)
		finish_game(true, "Mission complete! %d targets down, %d pilots home safe." % [destroyed, rescued], "Mission Complete!")

func _hurt(amount: float, why: String) -> void:
	hp -= amount
	add_shake(8.0)
	play_sfx("explode", 1.2)
	floater(heli + Vector2(0, -80) * S, why, Color("#ff6b6b"))
	if hp <= 0.0:
		hp = 0.0
		burst(heli, Color("#ff9e00"), 36, 420.0)
		finish_game(false, "Your gunship went down with %d/%d targets destroyed." % [destroyed, destroy_needed])

func game_update(delta: float) -> void:
	rotor += delta * 40.0
	rocket_cd = maxf(0.0, rocket_cd - delta)
	crash_cd = maxf(0.0, crash_cd - delta)
	# keyboard flight
	var kv := Vector2.ZERO
	if bool(keys_held.get(KEY_LEFT, false)) or bool(keys_held.get(KEY_A, false)):
		kv.x -= 1.0
	if bool(keys_held.get(KEY_RIGHT, false)) or bool(keys_held.get(KEY_D, false)):
		kv.x += 1.0
	if bool(keys_held.get(KEY_UP, false)) or bool(keys_held.get(KEY_W, false)):
		kv.y -= 1.0
	if bool(keys_held.get(KEY_DOWN, false)) or bool(keys_held.get(KEY_S, false)):
		kv.y += 1.0
	if kv != Vector2.ZERO:
		heli_target += kv * 520.0 * S * delta
	heli_target.x = clampf(heli_target.x, 90.0 * S, W - 90.0 * S)
	heli_target.y = clampf(heli_target.y, 120.0 * S, H - 90.0 * S)
	var prev := heli
	heli = heli.lerp(heli_target, clampf(delta * 5.5, 0.0, 1.0))
	heli_vel = (heli - prev) / maxf(delta, 0.001)
	# scroll: push right to go faster
	var scroll_speed := clampf(55.0 * S + (heli.x - W * 0.34) * 0.62, 0.0, 340.0 * S)
	cam_x += scroll_speed * delta
	fuel -= delta * (1.35 + scroll_speed / (340.0 * S) * 0.8)
	if fuel <= 0.0:
		fuel = 0.0
		finish_game(false, "Out of fuel! Grab red drums to stay airborne.")
		return
	if cam_x + W >= world_len:
		cam_x = world_len - W
		if destroyed < destroy_needed or rescued < rescue_needed:
			finish_game(false, "End of the mission zone: %d/%d targets, %d/%d pilots." % [destroyed, destroy_needed, rescued, rescue_needed])
			return
	# terrain collision
	var gy := ground_y(cam_x + heli.x)
	if heli.y > gy - 44.0 * S:
		heli.y = gy - 44.0 * S
		heli_target.y = minf(heli_target.y, heli.y)
		if crash_cd <= 0.0 and heli_vel.y > 130.0 * S:
			crash_cd = 1.0
			_hurt(12.0, "HARD LANDING!")
			if state != State.PLAY:
				return
	# guns
	gun_timer -= delta
	if firing and gun_timer <= 0.0:
		gun_timer = 0.11
		play_sfx("shoot", 1.45)
		bullets.append({
			"p": heli_world() + Vector2(52, 30) * S,
			"v": Vector2(660.0 + rng.randf_range(-30.0, 30.0), 215.0 + rng.randf_range(-45.0, 45.0)) * S,
		})
		if bullets.size() > 60:
			bullets.pop_front()
	# bullets
	for i in range(bullets.size() - 1, -1, -1):
		var b: Dictionary = bullets[i]
		var p: Vector2 = b["p"]
		var v: Vector2 = b["v"]
		v.y += 300.0 * S * delta
		p += v * delta
		b["p"] = p
		b["v"] = v
		var dead := p.y >= ground_y(p.x)
		if dead:
			burst(p - Vector2(cam_x, 0), Color("#d9b382"), 5, 140.0)
		if not dead:
			for j in targets.size():
				if bool(targets[j]["alive"]) and p.distance_to(_target_pos(targets[j])) < 52.0 * S:
					_damage_target(j, 1)
					dead = true
					break
		if dead or p.x < cam_x - 100.0 or p.x > cam_x + W + 200.0:
			bullets.remove_at(i)
	# rockets (splash)
	for i in range(rocket_list.size() - 1, -1, -1):
		var r: Dictionary = rocket_list[i]
		var p: Vector2 = r["p"]
		var v: Vector2 = r["v"]
		v.y += 300.0 * S * delta
		v.x += 260.0 * S * delta
		p += v * delta
		r["p"] = p
		r["v"] = v
		burst(p - Vector2(cam_x, 0), Color(1, 1, 1, 0.55), 1, 30.0)
		var boom := p.y >= ground_y(p.x)
		if not boom:
			for j in targets.size():
				if bool(targets[j]["alive"]) and p.distance_to(_target_pos(targets[j])) < 56.0 * S:
					boom = true
					break
		if boom:
			rocket_list.remove_at(i)
			burst(p - Vector2(cam_x, 0), Color("#ff9e00"), 30, 420.0)
			play_sfx("explode", 0.85)
			add_shake(7.0)
			for j in targets.size():
				if bool(targets[j]["alive"]) and p.distance_to(_target_pos(targets[j])) < 125.0 * S:
					_damage_target(j, 3)
		elif p.x > cam_x + W + 240.0:
			rocket_list.remove_at(i)
	# targets: trucks drive, guns shoot back
	for t in targets:
		if not bool(t["alive"]):
			continue
		t["flash"] = maxf(0.0, float(t["flash"]) - delta)
		if str(t["kind"]) == "truck":
			t["wx"] = float(t["wx"]) + float(t["vx"]) * delta
		var sx := float(t["wx"]) - cam_x
		if sx > 30.0 * S and sx < W - 30.0 * S and str(t["kind"]) != "truck":
			t["shoot_t"] = float(t["shoot_t"]) - delta
			if float(t["shoot_t"]) <= 0.0:
				t["shoot_t"] = clampf(2.6 - 0.14 * float(level), 1.5, 2.6) * rng.randf_range(0.85, 1.25)
				var from := _target_pos(t) + Vector2(0, -26) * S
				var aim := heli_world() + heli_vel * 0.35 + Vector2(rng.randf_range(-70.0, 70.0), rng.randf_range(-50.0, 50.0)) * S
				var dir := (aim - from).normalized()
				shells.append({"p": from, "v": dir * (395.0 + 14.0 * float(level)) * S})
				play_sfx("shoot", 0.75)
	# enemy shells
	for i in range(shells.size() - 1, -1, -1):
		var sh: Dictionary = shells[i]
		var p: Vector2 = sh["p"]
		p += Vector2(sh["v"]) * delta
		sh["p"] = p
		if p.distance_to(heli_world()) < 46.0 * S:
			shells.remove_at(i)
			burst(heli, Color("#ff9e00"), 16, 300.0)
			_hurt(9.0, "HIT!")
			if state != State.PLAY:
				return
		elif p.y >= ground_y(p.x) or p.x < cam_x - 120.0 or p.x > cam_x + W + 120.0 or p.y < -80.0:
			shells.remove_at(i)
	# pilots / winch rescue
	for pl in pilots:
		if int(pl["state"]) == 2:
			continue
		var sx := float(pl["wx"]) - cam_x
		var pgy := ground_y(float(pl["wx"]))
		var hovering := absf(sx - heli.x) < 64.0 * S and heli.y > pgy - 250.0 * S and heli.y < pgy - 60.0 * S
		if hovering:
			pl["state"] = 1
			pl["progress"] = float(pl["progress"]) + delta / 1.7
			if float(pl["progress"]) >= 1.0:
				pl["state"] = 2
				rescued += 1
				add_score(300)
				floater(heli + Vector2(0, -84) * S, "RESCUED! +300", Color("#2ee66b"))
				play_sfx("coin", 1.2)
				burst(heli, Color("#2ee66b"), 18, 280.0)
				_check_win()
				if state != State.PLAY:
					return
		else:
			if int(pl["state"]) == 1:
				pl["progress"] = maxf(0.0, float(pl["progress"]) - delta * 0.8)
				if float(pl["progress"]) <= 0.0:
					pl["state"] = 0
	# fuel drums
	for d in drums:
		if bool(d["taken"]):
			continue
		var sx := float(d["wx"]) - cam_x
		var dgy := ground_y(float(d["wx"]))
		if absf(sx - heli.x) < 62.0 * S and heli.y > dgy - 150.0 * S:
			d["taken"] = true
			fuel = minf(100.0, fuel + 48.0)
			floater(heli + Vector2(0, -84) * S, "+FUEL", Color("#ff9e00"))
			play_sfx("coin", 0.95)
			add_score(50)

# ---------- drawing ----------
func _draw_heli(c: Vector2, r: float, tilt: float) -> void:
	var cs := cos(tilt)
	var sn := sin(tilt)
	var tr := func(v: Vector2) -> Vector2:
		var local := v * r
		return c + Vector2(local.x * cs - local.y * sn, local.x * sn + local.y * cs)
	# tail boom + fin
	draw_line(tr.call(Vector2(-0.5, -0.08)), tr.call(Vector2(-1.85, -0.34)), Color("#386641"), r * 0.2)
	draw_colored_polygon(PackedVector2Array([tr.call(Vector2(-1.95, -0.34)), tr.call(Vector2(-1.72, -0.78)), tr.call(Vector2(-1.6, -0.3))]), Color("#2d5233"))
	# tail rotor
	var trc: Vector2 = tr.call(Vector2(-1.86, -0.42))
	var ta := rotor * 2.3
	draw_line(trc + Vector2(cos(ta), sin(ta)) * r * 0.3, trc - Vector2(cos(ta), sin(ta)) * r * 0.3, Color("#222222"), r * 0.07)
	# body
	var body := PackedVector2Array()
	for i in 21:
		var a := TAU * float(i) / 20.0
		body.append(tr.call(Vector2(cos(a) * 0.95, sin(a) * 0.52)))
	draw_colored_polygon(body, Color("#40916c"))
	draw_colored_polygon(PackedVector2Array([
		tr.call(Vector2(-0.95, 0.12)), tr.call(Vector2(0.95, 0.12)),
		tr.call(Vector2(0.8, 0.42)), tr.call(Vector2(-0.8, 0.42)),
	]), Color("#2d6a4f"))
	# cockpit glass
	var glass := PackedVector2Array()
	for i in 13:
		var a := -PI * 0.55 + PI * 0.85 * float(i) / 12.0
		glass.append(tr.call(Vector2(0.38 + cos(a) * 0.5, -0.08 + sin(a) * 0.4)))
	draw_colored_polygon(glass, Color("#a8e6ff"))
	draw_circle(tr.call(Vector2(0.62, -0.24)), r * 0.1, Color(1, 1, 1, 0.85))
	# stripe + star
	rr(Rect2(tr.call(Vector2(-0.72, -0.06)) - Vector2(r * 0.3, r * 0.09), Vector2(r * 0.6, r * 0.18)), Color("#ffd60a"), r * 0.08)
	text_center("★", tr.call(Vector2(-0.72, -0.06)), r * 0.34, Color("#386641"), r * 0.6)
	# gun + rocket pod
	draw_line(tr.call(Vector2(0.55, 0.42)), tr.call(Vector2(1.05, 0.52)), Color("#222222"), r * 0.12)
	rr(Rect2(tr.call(Vector2(-0.15, 0.48)) - Vector2(r * 0.34, r * 0.13), Vector2(r * 0.68, r * 0.26)), Color("#555555"), r * 0.1)
	for i in 3:
		draw_circle(tr.call(Vector2(0.16, 0.42 + float(i) * 0.12)), r * 0.055, Color("#222222"))
	# skids
	for sgn_i in [-1.0, 1.0]:
		var sgn: float = sgn_i
		draw_line(tr.call(Vector2(sgn * 0.4, 0.45)), tr.call(Vector2(sgn * 0.55, 0.82)), Color("#333333"), r * 0.08)
	draw_line(tr.call(Vector2(-0.85, 0.86)), tr.call(Vector2(0.9, 0.86)), Color("#333333"), r * 0.09)
	# mast + main rotor (spinning ellipse)
	draw_line(tr.call(Vector2(0, -0.48)), tr.call(Vector2(0, -0.72)), Color("#333333"), r * 0.12)
	var hub: Vector2 = tr.call(Vector2(0, -0.74))
	var rw := r * (1.75 + 0.25 * sin(rotor))
	draw_line(hub + Vector2(-rw, sin(rotor) * r * 0.06), hub + Vector2(rw, -sin(rotor) * r * 0.06), Color(0.15, 0.15, 0.18, 0.9), r * 0.09)
	draw_circle(hub, r * 0.13, Color("#222222"))

func _draw_target(t: Dictionary) -> void:
	var wx := float(t["wx"])
	var sx := wx - cam_x
	if sx < -140.0 * S or sx > W + 140.0 * S:
		return
	var gy := ground_y(wx)
	var c := Vector2(sx, gy)
	var kind := str(t["kind"])
	var flash := float(t["flash"]) > 0.0
	if not bool(t["alive"]):
		# cartoon wreck: tilted hull + smoke curls
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(-52, 0) * S, c + Vector2(-40, -26) * S,
			c + Vector2(38, -34) * S, c + Vector2(54, -6) * S,
		]), Color("#6c757d"))
		for i in 2:
			var rise := fmod(time * 26.0 * S + float(i) * 34.0 * S, 64.0 * S)
			draw_circle(c + Vector2(sin(time * 2.0 + float(i) * 2.0) * 8.0 * S, -40.0 * S - rise), (9.0 + rise * 0.2) * S, Color(0.35, 0.35, 0.38, 0.4 * (1.0 - rise / (64.0 * S))))
		return
	if kind == "tank":
		var body := Color("#6a994e") if not flash else Color.WHITE
		rr(Rect2(c + Vector2(-58, -30) * S, Vector2(116, 30) * S), Color("#3a3a3a"), 14.0 * S)
		for i in 5:
			draw_circle(c + Vector2(-42 + i * 21, -15) * S, 9.0 * S, Color("#555555"))
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(-56, -28) * S, c + Vector2(-44, -52) * S,
			c + Vector2(48, -52) * S, c + Vector2(60, -28) * S,
		]), body)
		rr(Rect2(c + Vector2(-30, -78) * S, Vector2(58, 30) * S), body.darkened(0.15), 12.0 * S)
		var aim := (heli - (c + Vector2(0, -66) * S)).angle()
		aim = clampf(aim, -2.6, -0.35) if heli.x < sx else clampf(aim, -2.79, -0.55)
		var muzzle := c + Vector2(0, -66) * S + Vector2(cos(aim), sin(aim)) * 74.0 * S
		draw_line(c + Vector2(0, -66) * S, muzzle, Color("#2d3a24"), 11.0 * S)
		draw_circle(c + Vector2(-2, -66) * S, 13.0 * S, body.darkened(0.3))
		text_center("★", c + Vector2(6, -40) * S, 24.0 * S, Color("#ffd60a"), 40.0 * S)
	elif kind == "turret":
		var body2 := Color("#7f5539") if not flash else Color.WHITE
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(-48, 0) * S, c + Vector2(-34, -44) * S,
			c + Vector2(34, -44) * S, c + Vector2(48, 0) * S,
		]), Color("#9c6642"))
		for i in 4:
			rr(Rect2(c + Vector2(-46 + i * 25, -14) * S, Vector2(20, 14) * S), Color("#b07d4f"), 4.0 * S)
		draw_circle(c + Vector2(0, -52) * S, 30.0 * S, body2)
		draw_arc(c + Vector2(0, -52) * S, 30.0 * S, PI, TAU, 18, Color("#5e503f"), 8.0 * S)
		var aim2 := (heli - (c + Vector2(0, -56) * S)).angle()
		var muzzle2 := c + Vector2(0, -56) * S + Vector2(cos(aim2), sin(aim2)) * 62.0 * S
		draw_line(c + Vector2(0, -56) * S, muzzle2, Color("#333333"), 12.0 * S)
		draw_circle(c + Vector2(0, -56) * S, 11.0 * S, Color("#222222"))
	else: # truck
		var dir := signf(float(t["vx"])) if float(t["vx"]) != 0.0 else 1.0
		var body3 := Color("#bc6c25") if not flash else Color.WHITE
		rr(Rect2(c + Vector2(-62, -64) * S, Vector2(84, 48) * S), body3, 8.0 * S)
		rr(Rect2(c + Vector2(-58, -58) * S, Vector2(76, 14) * S), body3.darkened(0.2), 6.0 * S)
		var cab_x := 22.0 * dir
		rr(Rect2(c + Vector2(cab_x - 22.0, -58) * S, Vector2(46, 42) * S), Color("#dda15e") if not flash else Color.WHITE, 9.0 * S)
		rr(Rect2(c + Vector2(cab_x - 14.0 + 8.0 * dir, -52) * S, Vector2(26, 20) * S), Color("#a8e6ff"), 5.0 * S)
		for wxo in [-40.0, 34.0]:
			var wo: float = wxo
			draw_circle(c + Vector2(wo, -12) * S, 15.0 * S, Color("#222222"))
			draw_circle(c + Vector2(wo, -12) * S, 7.0 * S, Color("#adb5bd"))
	# hp pips
	if int(t["hp"]) < int(t["maxhp"]):
		for i in int(t["maxhp"]):
			draw_circle(c + Vector2((float(i) - float(int(t["maxhp"]) - 1) / 2.0) * 18.0, -96) * S, 6.0 * S, Color("#ff6b6b") if i < int(t["hp"]) else Color(1, 1, 1, 0.3))

func _draw_pilot(pl: Dictionary) -> void:
	if int(pl["state"]) == 2:
		return
	var wx := float(pl["wx"])
	var sx := wx - cam_x
	if sx < -80.0 * S or sx > W + 80.0 * S:
		return
	var gy := ground_y(wx)
	var progress := float(pl["progress"])
	var lift := 0.0
	if int(pl["state"]) == 1:
		lift = progress * maxf(0.0, (gy - 30.0 * S) - (heli.y + 46.0 * S))
	var feet := Vector2(sx, gy - lift)
	# winch cable
	if int(pl["state"]) == 1:
		draw_line(heli + Vector2(0, 40) * S, feet + Vector2(0, -64) * S, Color("#333333"), 3.5 * S)
	# parachute canopy behind
	draw_arc(feet + Vector2(0, -58) * S, 34.0 * S, PI * 1.05, PI * 1.95, 16, Color("#ff9e00"), 12.0 * S)
	# body: orange flight suit, waving arm
	draw_line(feet + Vector2(0, -34) * S, feet + Vector2(-12, 0) * S, Color("#e76f51"), 11.0 * S)
	draw_line(feet + Vector2(0, -34) * S, feet + Vector2(12, 0) * S, Color("#e76f51"), 11.0 * S)
	rr(Rect2(feet + Vector2(-15, -66) * S, Vector2(30, 38) * S), Color("#f4a259"), 10.0 * S)
	var wave := sin(time * 7.0) * 0.5
	draw_line(feet + Vector2(13, -58) * S, feet + Vector2(30 + wave * 12.0, -88) * S, Color("#f4a259"), 10.0 * S)
	draw_circle(feet + Vector2(32 + wave * 12.0, -90) * S, 8.0 * S, Color("#f2c094"))
	draw_line(feet + Vector2(-13, -58) * S, feet + Vector2(-26, -34) * S, Color("#f4a259"), 10.0 * S)
	draw_circle(feet + Vector2(0, -80) * S, 16.0 * S, Color("#f2c094"))
	draw_arc(feet + Vector2(0, -84) * S, 16.0 * S, PI, TAU, 14, Color("#386641"), 9.0 * S)
	draw_circle(feet + Vector2(-6, -80) * S, 2.6 * S, Color("#222222"))
	draw_circle(feet + Vector2(6, -80) * S, 2.6 * S, Color("#222222"))
	if int(pl["state"]) == 0:
		# SOS marker bobbing
		var bob := sin(time * 3.5) * 6.0 * S
		chip(Rect2(sx - 42.0 * S, gy - 152.0 * S + bob, 84.0 * S, 38.0 * S), "SOS!", 24.0)
	else:
		# winch progress ring
		draw_arc(feet + Vector2(0, -52) * S, 46.0 * S, -PI / 2.0, -PI / 2.0 + TAU * progress, 28, Color("#2ee66b"), 7.0 * S)

func draw_emblem(c: Vector2, r: float) -> void:
	_draw_heli(c + Vector2(r * 0.18, -r * 0.38), r * 0.62, -0.04)
	draw_line(c + Vector2(r * 0.18, r * 0.12), c + Vector2(r * 0.18, r * 0.62), Color("#333333"), r * 0.045)
	draw_circle(c + Vector2(r * 0.18, r * 0.72), r * 0.15, Color("#f2c094"))
	rr(Rect2(c + Vector2(r * 0.02, r * 0.84), Vector2(r * 0.32, r * 0.34)), Color("#f4a259"), r * 0.09)
	for i in 3:
		draw_arc(c + Vector2((float(i) - 1.0) * r * 0.66, r * 1.12), r * 0.3, PI, TAU, 12, Color("#386641"), r * 0.07)

func game_draw() -> void:
	# sun + parallax mountains + clouds
	draw_circle(Vector2(W * 0.88, 96.0 * S), 42.0 * S, Color(1, 0.9, 0.55, 0.95))
	var m_off := fmod(cam_x * 0.3, 460.0 * S)
	for i in 5:
		var mx := float(i) * 460.0 * S - m_off - 200.0 * S
		draw_colored_polygon(PackedVector2Array([
			Vector2(mx, H * 0.78), Vector2(mx + 230.0 * S, H * 0.34), Vector2(mx + 460.0 * S, H * 0.78),
		]), Color(0.45, 0.55, 0.62, 0.55))
		draw_colored_polygon(PackedVector2Array([
			Vector2(mx + 188.0 * S, H * 0.45), Vector2(mx + 230.0 * S, H * 0.34), Vector2(mx + 272.0 * S, H * 0.45),
			Vector2(mx + 244.0 * S, H * 0.42), Vector2(mx + 230.0 * S, H * 0.47), Vector2(mx + 214.0 * S, H * 0.42),
		]), Color(1, 1, 1, 0.8))
	for i in 4:
		var cx := fmod(float(i) * 420.0 * S - cam_x * 0.18, W + 300.0 * S)
		if cx < -150.0 * S:
			cx += W + 300.0 * S
		var cy := (80.0 + float(i % 2) * 56.0) * S
		for k in 3:
			draw_circle(Vector2(cx + (float(k) - 1.0) * 36.0 * S, cy + (5.0 if k == 1 else 11.0) * S), (28.0 - absf(float(k) - 1.0) * 6.0) * S, Color(1, 1, 1, 0.85))
	# terrain
	var terr := PackedVector2Array()
	var step := 36.0 * S
	var x := -step
	while x <= W + step:
		terr.append(Vector2(x, ground_y(cam_x + x)))
		x += step
	var terr_fill := PackedVector2Array(terr)
	terr_fill.append(Vector2(W + step, H + 10.0))
	terr_fill.append(Vector2(-step, H + 10.0))
	draw_colored_polygon(terr_fill, Color("#8a9a5b"))
	draw_polyline(terr, Color("#5b7a3a"), 10.0 * S)
	# trees + rocks (deterministic per world segment)
	var seg := 260.0 * S
	var first := int(cam_x / seg)
	for i in range(first, first + int(W / seg) + 2):
		var hash_v := fmod(sin(float(i) * 127.1) * 43758.5453, 1.0)
		var wx := float(i) * seg + absf(hash_v) * seg * 0.7
		var sx := wx - cam_x
		var gy := ground_y(wx)
		if absf(hash_v) > 0.42:
			# pine tree
			draw_line(Vector2(sx, gy), Vector2(sx, gy - 34.0 * S), Color("#6b4226"), 9.0 * S)
			for k in 3:
				var tw := (44.0 - float(k) * 11.0) * S
				var ty := gy - (30.0 + float(k) * 30.0) * S
				draw_colored_polygon(PackedVector2Array([
					Vector2(sx - tw, ty), Vector2(sx + tw, ty), Vector2(sx, ty - 42.0 * S),
				]), Color("#2d6a4f"))
		else:
			draw_circle(Vector2(sx, gy - 8.0 * S), 17.0 * S, Color("#9aa0a6"))
			draw_circle(Vector2(sx + 16.0 * S, gy - 5.0 * S), 11.0 * S, Color("#868e96"))
	# fuel drums
	for d in drums:
		if bool(d["taken"]):
			continue
		var sx := float(d["wx"]) - cam_x
		if sx < -60.0 * S or sx > W + 60.0 * S:
			continue
		var gy := ground_y(float(d["wx"]))
		var bob := sin(time * 3.0) * 3.0 * S
		rr(Rect2(sx - 20.0 * S, gy - 52.0 * S + bob, 40.0 * S, 52.0 * S), Color("#d90429"), 8.0 * S, Color("#8d0801"), 3)
		draw_line(Vector2(sx - 20.0 * S, gy - 38.0 * S + bob), Vector2(sx + 20.0 * S, gy - 38.0 * S + bob), Color("#8d0801"), 5.0 * S)
		draw_line(Vector2(sx - 20.0 * S, gy - 16.0 * S + bob), Vector2(sx + 20.0 * S, gy - 16.0 * S + bob), Color("#8d0801"), 5.0 * S)
		text_center("FUEL", Vector2(sx, gy - 66.0 * S + bob), 20.0 * S, Color("#d90429"), 90.0 * S)
	# targets, pilots
	for t in targets:
		_draw_target(t)
	for pl in pilots:
		_draw_pilot(pl)
	# projectiles
	for b in bullets:
		var p: Vector2 = b["p"] - Vector2(cam_x, 0)
		draw_circle(p, 6.0 * S, Color("#ffe66d"))
		draw_line(p - Vector2(b["v"]).normalized() * 18.0 * S, p, Color(1, 0.85, 0.3, 0.7), 4.0 * S)
	for sh in shells:
		var p2: Vector2 = sh["p"] - Vector2(cam_x, 0)
		draw_circle(p2, 10.0 * S, Color("#e63946"))
		draw_circle(p2, 5.0 * S, Color("#ffd60a"))
	for r in rocket_list:
		var p3: Vector2 = r["p"] - Vector2(cam_x, 0)
		var ang := Vector2(r["v"]).angle()
		var dir := Vector2(cos(ang), sin(ang))
		var perp := Vector2(-dir.y, dir.x)
		draw_colored_polygon(PackedVector2Array([
			p3 + dir * 26.0 * S, p3 + perp * 9.0 * S - dir * 14.0 * S, p3 - perp * 9.0 * S - dir * 14.0 * S,
		]), Color("#e8e8e8"))
		draw_colored_polygon(PackedVector2Array([
			p3 + dir * 26.0 * S, p3 + perp * 9.0 * S + dir * 6.0 * S, p3 - perp * 9.0 * S + dir * 6.0 * S,
		]), Color("#e63946"))
		draw_circle(p3 - dir * 20.0 * S, 9.0 * S, Color(1, 0.65, 0.2, 0.9))
	# heli
	var tilt := clampf(heli_vel.x * 0.00035, -0.16, 0.22)
	_draw_heli(heli, 58.0 * S, tilt)
	if firing:
		var mp := heli + Vector2(62, 32) * S
		var star := PackedVector2Array()
		for i in 9:
			var a := float(i) * TAU / 8.0 + time * 9.0
			var rad := (22.0 if i % 2 == 0 else 9.0) * S
			star.append(mp + Vector2(cos(a), sin(a)) * rad)
		draw_colored_polygon(star, Color(1, 0.88, 0.4, 0.95))
	# HUD
	hud("SCORE %d" % score, "LEVEL %d" % level)
	chip(Rect2(margin(), top_y() + 64.0 * S, 300.0 * S, 48.0 * S), "TARGETS %d/%d" % [destroyed, destroy_needed], 25.0)
	chip(Rect2(margin() + 312.0 * S, top_y() + 64.0 * S, 260.0 * S, 48.0 * S), "PILOTS %d/%d" % [rescued, rescue_needed], 25.0)
	# mission progress bar
	var prog := clampf(cam_x / maxf(world_len - W, 1.0), 0.0, 1.0)
	var pbar := Rect2(W * 0.5 - 170.0 * S, top_y() + 124.0 * S, 340.0 * S, 20.0 * S)
	rr(pbar, Color(0, 0, 0, 0.4), 10.0 * S)
	rr(Rect2(pbar.position, Vector2(pbar.size.x * prog, pbar.size.y)), Color("#ffd60a"), 10.0 * S)
	draw_circle(Vector2(pbar.position.x + pbar.size.x * prog, pbar.get_center().y), 13.0 * S, Color("#386641"))
	draw_circle(Vector2(pbar.position.x + pbar.size.x * prog, pbar.get_center().y), 6.0 * S, Color.WHITE)
	# fuel + hull bars bottom-left
	_bar(Rect2(margin(), bottom_y() - 96.0 * S, 270.0 * S, 34.0 * S), fuel / 100.0, "FUEL", Color("#ff9e00"))
	_bar(Rect2(margin(), bottom_y() - 52.0 * S, 270.0 * S, 34.0 * S), hp / 100.0, "HULL", Color("#2ee66b"))
	# weapon buttons (custom: hold-to-fire)
	_weapon_button(guns_rect(), "GUNS", firing, Color("#386641"))
	_weapon_button(rocket_rect(), "ROCKET x%d" % rockets, rocket_cd > 0.0, Color("#bc4749") if rockets > 0 else Color(0.45, 0.45, 0.48, 0.9))

func _bar(rect: Rect2, frac: float, label: String, c: Color) -> void:
	rr(rect, Color(0, 0, 0, 0.45), 17.0 * S, Color(1, 1, 1, 0.35), 1)
	var cc := c if frac > 0.25 else Color("#ff6b6b")
	rr(Rect2(rect.position + Vector2(3, 3) * S, Vector2((rect.size.x - 6.0 * S) * clampf(frac, 0.0, 1.0), rect.size.y - 6.0 * S)), cc, 14.0 * S)
	text_center("%s %d%%" % [label, int(frac * 100.0)], rect.get_center(), 21.0 * S, Color.WHITE, rect.size.x)

func _weapon_button(rect: Rect2, label: String, active: bool, c: Color) -> void:
	var r := rect.grow(-4.0 * S) if active else rect
	rr(r, c, 22.0 * S, Color(1, 1, 1, 0.5), 2)
	rr(Rect2(r.position + Vector2(6, 5) * S, Vector2(r.size.x - 12.0 * S, r.size.y * 0.42)), Color(1, 1, 1, 0.16), 16.0 * S)
	text_center(label, r.get_center(), 34.0 * S, Color.WHITE, r.size.x)
