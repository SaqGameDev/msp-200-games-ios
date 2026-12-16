extends "res://scripts/framework.gd"
# Airport Landing Control — drag flight paths to the runway, keep planes safely apart.

const PLANE_COLORS := [Color("#ff6b6b"), Color("#ffd93d"), Color("#6bcbff"), Color("#95e06c"), Color("#ff9ff3"), Color("#ffa94d"), Color("#c3fae8")]

var planes: Array = [] # {p,dir,speed,color,path,mode,entered,id}
var landed: int = 0
var quota: int = 7
var strikes: int = 0
var spawn_t: float = 0.0
var spawn_interval: float = 4.5
var plane_speed: float = 95.0
var selected: int = -1 # plane id being routed / steered
var drawing: Array = []
var next_id: int = 1
var total_score: int = 0
var finished: bool = false
var warn_t: float = 0.0

func config() -> Dictionary:
	return {
		"title": "Airport Landing Control",
		"tagline": "Draw the paths. Land them all. Keep them apart!",
		"howto": "Planes enter your airspace from every side. Drag from a plane to draw its flight path, and finish the line at the glowing runway threshold on the left end of the runway. The plane will follow your line and land.\n\nKeep planes apart: when two get close they flash a warning, and a collision costs a strike. A plane that flies off the edge unlanded also costs a strike. Three strikes and the tower closes.\n\nLand the quota to clear the level. Traffic gets faster and busier each level. Keys: Tab selects a plane, arrow keys steer it.",
		"seed": 4212, "sfx_base": 440.0,
		"music_notes": [440.0, 523.3, 659.3, 587.3, 523.3, 392.0],
		"palette": {"bg_top": Color("#0b2a4a"), "bg_bottom": Color("#14608f"), "accent": Color("#ffb703"), "accent2": Color("#2ee6a8"), "panel": Color("#0e3557")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 0.98, Color("#0e3557"))
	for i in 3:
		draw_arc(c, r * (0.38 + i * 0.26), 0, TAU, 40, Color(0.4, 0.9, 0.75, 0.55), r * 0.035)
	var a := time * 0.9
	draw_line(c, c + Vector2(cos(a), sin(a)) * r * 0.9, Color(0.4, 0.95, 0.75, 0.8), r * 0.05)
	_draw_plane(c + Vector2(-r * 0.28, -r * 0.22), -0.5, r * 0.62, col("accent"))
	rr(Rect2(c + Vector2(-r * 0.85, r * 0.62), Vector2(r * 1.7, r * 0.24)), Color("#2b3440"), r * 0.05)
	for i in 5:
		draw_rect(Rect2(c + Vector2(-r * 0.72 + i * r * 0.34, r * 0.71), Vector2(r * 0.18, r * 0.06)), Color.WHITE)

func game_start() -> void:
	if level == 1:
		total_score = 0
	score = total_score
	planes.clear()
	landed = 0
	quota = 5 + level * 2
	strikes = 0
	selected = -1
	drawing.clear()
	finished = false
	spawn_interval = maxf(2.4, 5.2 - float(level) * 0.45)
	plane_speed = (82.0 + float(level) * 9.0) * S
	spawn_t = 1.2
	_spawn_plane()
	_spawn_plane()
	set_hint("Drag from a plane to the glowing runway end!")

func setup_demo() -> void:
	total_score = 720
	score = 720
	landed = 3
	planes.clear()
	var th := _threshold()
	_add_demo_plane(Vector2(W * 0.16, H * 0.30), 0.5, [Vector2(W * 0.34, H * 0.42), Vector2(W * 0.36, H * 0.66), th], 0)
	_add_demo_plane(Vector2(W * 0.78, H * 0.24), 2.6, [Vector2(W * 0.62, H * 0.36), Vector2(W * 0.50, H * 0.60), th], 1)
	_add_demo_plane(Vector2(W * 0.88, H * 0.58), 3.0, [], 2)
	_add_demo_plane(Vector2(W * 0.30, H * 0.86) + Vector2(0, -52.0 * S), 0.0, [], 3)
	planes[3]["mode"] = "land"
	selected = int(planes[0]["id"])
	hint_timer = 0.0

func _add_demo_plane(p: Vector2, ang: float, path: Array, ci: int) -> void:
	planes.append({"p": p, "dir": Vector2(cos(ang), sin(ang)), "speed": plane_speed,
		"color": PLANE_COLORS[ci % PLANE_COLORS.size()], "path": path, "mode": "fly", "entered": true, "id": next_id})
	next_id += 1

func _runway_rect() -> Rect2:
	return Rect2(W / 2.0 - 300.0 * S, H - 118.0 * S, 600.0 * S, 62.0 * S)

func _threshold() -> Vector2:
	var r := _runway_rect()
	return Vector2(r.position.x + 26.0 * S, r.get_center().y)

func _spawn_plane() -> void:
	if finished or landed + planes.size() >= quota + 2:
		return
	var side := rng.randi_range(0, 3)
	var p := Vector2.ZERO
	match side:
		0: p = Vector2(rng.randf_range(W * 0.15, W * 0.85), -50.0 * S)
		1: p = Vector2(-60.0 * S, rng.randf_range(H * 0.18, H * 0.62))
		2: p = Vector2(W + 60.0 * S, rng.randf_range(H * 0.18, H * 0.62))
		_: p = Vector2(rng.randf_range(W * 0.1, W * 0.9), H * 0.16)
	for pl in planes:
		if Vector2(pl["p"]).distance_to(p) < 170.0 * S:
			return
	var target := Vector2(W * rng.randf_range(0.3, 0.7), H * rng.randf_range(0.32, 0.58))
	var dir := (target - p).normalized()
	planes.append({"p": p, "dir": dir, "speed": plane_speed * rng.randf_range(0.88, 1.12),
		"color": PLANE_COLORS[rng.randi_range(0, PLANE_COLORS.size() - 1)], "path": [], "mode": "fly",
		"entered": false, "id": next_id})
	next_id += 1

func _plane_by_id(id: int) -> Dictionary:
	for pl in planes:
		if int(pl["id"]) == id:
			return pl
	return {}

func game_update(delta: float) -> void:
	if finished:
		return
	spawn_t -= delta
	if spawn_t <= 0.0:
		spawn_t = spawn_interval * rng.randf_range(0.8, 1.2)
		if planes.size() < mini(3 + level, 7):
			_spawn_plane()
	var th := _threshold()
	var remove: Array = []
	for pl in planes:
		var p: Vector2 = pl["p"]
		var path: Array = pl["path"]
		if str(pl["mode"]) == "land":
			pl["speed"] = maxf(38.0 * S, float(pl["speed"]) - 90.0 * S * delta)
			p += Vector2.RIGHT * float(pl["speed"]) * delta
			pl["p"] = p
			if p.x > _runway_rect().end.x - 70.0 * S:
				remove.append(pl)
				landed += 1
				var gain := 120
				total_score += gain
				score = total_score
				play_sfx("coin", 1.1)
				burst(p, col("accent2"), 18, 260.0)
				floater(p + Vector2(0, -56.0 * S), "LANDED +" + str(gain), col("accent2"))
			continue
		if not path.is_empty():
			var wp: Vector2 = path[0]
			var to := wp - p
			if to.length() < 16.0 * S:
				path.pop_front()
				pl["path"] = path
				if path.is_empty() and wp.distance_to(th) < 60.0 * S:
					pl["mode"] = "land"
					pl["p"] = Vector2(th.x, th.y)
					continue
			else:
				var want := to.normalized()
				var cur: Vector2 = pl["dir"]
				pl["dir"] = cur.lerp(want, clampf(delta * 2.6, 0.0, 1.0)).normalized()
		p += Vector2(pl["dir"]) * float(pl["speed"]) * delta
		pl["p"] = p
		if p.x > 30.0 * S and p.x < W - 30.0 * S and p.y > 120.0 * S and p.y < H - 40.0 * S:
			pl["entered"] = true
		# manual landing: near threshold heading east
		if bool(pl["entered"]) and p.distance_to(th) < 52.0 * S and Vector2(pl["dir"]).dot(Vector2.RIGHT) > 0.72:
			pl["mode"] = "land"
			pl["path"] = []
			pl["p"] = Vector2(th.x, th.y)
			continue
		if bool(pl["entered"]) and (p.x < -90.0 * S or p.x > W + 90.0 * S or p.y < -90.0 * S or p.y > H + 60.0 * S):
			remove.append(pl)
			_strike("A plane left your airspace!")
	for pl in remove:
		planes.erase(pl)
	# proximity warnings + collisions
	var crashed: Array = []
	var any_warn := false
	for i in planes.size():
		for j in range(i + 1, planes.size()):
			var a: Dictionary = planes[i]
			var b: Dictionary = planes[j]
			if str(a["mode"]) == "land" or str(b["mode"]) == "land":
				continue
			var d := Vector2(a["p"]).distance_to(Vector2(b["p"]))
			if d < 46.0 * S:
				crashed.append(a)
				crashed.append(b)
				burst((Vector2(a["p"]) + Vector2(b["p"])) / 2.0, Color("#ffb703"), 30, 360.0)
			elif d < 128.0 * S:
				any_warn = true
				a["warn"] = true
				b["warn"] = true
	if any_warn:
		warn_t -= delta
		if warn_t <= 0.0:
			warn_t = 0.7
			play_sfx("hit", 1.9)
	for pl in planes:
		if not any_warn:
			pl["warn"] = false
	if not crashed.is_empty():
		for pl in crashed:
			planes.erase(pl)
		add_shake(10.0)
		play_sfx("explode", 0.8)
		_strike("Mid-air collision! Keep them apart.")
	if not finished and landed >= quota:
		finished = true
		var bonus := (3 - strikes) * 150
		total_score += bonus
		score = total_score
		finish_game(true, str(landed) + " safe landings (+" + str(bonus) + " tower bonus). The passengers applaud the smooth flying!", "All Landed!")

func _strike(msg: String) -> void:
	if finished:
		return
	strikes += 1
	play_sfx("hit", 0.75)
	set_hint(msg + "  Strikes: " + str(strikes) + "/3")
	if strikes >= 3:
		finished = true
		finish_game(false, msg + " Landed " + str(landed) + " of " + str(quota) + " before the tower was closed for retraining.", "Tower Closed")

func game_press(pos: Vector2) -> void:
	var best_d := 95.0 * S
	selected = -1
	drawing.clear()
	for pl in planes:
		if str(pl["mode"]) == "land":
			continue
		var d := pos.distance_to(Vector2(pl["p"]))
		if d < best_d:
			best_d = d
			selected = int(pl["id"])
	if selected >= 0:
		var pl := _plane_by_id(selected)
		drawing = [Vector2(pl["p"])]
		play_sfx("click", 1.3)

func game_drag(pos: Vector2, _relative: Vector2) -> void:
	if selected < 0 or drawing.is_empty():
		return
	if pos.distance_to(Vector2(drawing[drawing.size() - 1])) > 26.0 * S:
		drawing.append(pos)

func game_release(_pos: Vector2) -> void:
	if selected < 0:
		return
	var pl := _plane_by_id(selected)
	if not pl.is_empty() and drawing.size() >= 2:
		var path: Array = drawing.slice(1)
		var last: Vector2 = path[path.size() - 1]
		if last.distance_to(_threshold()) < 120.0 * S:
			path.append(_threshold())
			play_sfx("match", 1.2)
			set_hint("Cleared to land!")
		else:
			play_sfx("pop", 1.0)
		pl["path"] = path
	drawing.clear()

func game_key(keycode: int, pressed: bool) -> void:
	if not pressed:
		return
	if keycode == KEY_TAB:
		var ids: Array = []
		for pl in planes:
			if str(pl["mode"]) != "land":
				ids.append(int(pl["id"]))
		if not ids.is_empty():
			var idx := ids.find(selected)
			selected = int(ids[(idx + 1) % ids.size()])
			play_sfx("click", 1.2)
	elif keycode == KEY_LEFT or keycode == KEY_RIGHT:
		var pl := _plane_by_id(selected)
		if not pl.is_empty():
			var turn := -0.28 if keycode == KEY_LEFT else 0.28
			pl["dir"] = Vector2(pl["dir"]).rotated(turn)
			pl["path"] = []

# ---------- drawing ----------
func _draw_plane(c: Vector2, ang: float, r: float, body: Color) -> void:
	draw_set_transform(c, ang, Vector2.ONE)
	# wings + tail
	draw_colored_polygon(PackedVector2Array([Vector2(r * 0.05, 0), Vector2(-r * 0.42, -r * 0.78), Vector2(-r * 0.62, -r * 0.78), Vector2(-r * 0.28, 0)]), body.darkened(0.12))
	draw_colored_polygon(PackedVector2Array([Vector2(r * 0.05, 0), Vector2(-r * 0.42, r * 0.78), Vector2(-r * 0.62, r * 0.78), Vector2(-r * 0.28, 0)]), body.darkened(0.12))
	draw_colored_polygon(PackedVector2Array([Vector2(-r * 0.72, 0), Vector2(-r * 1.02, -r * 0.42), Vector2(-r * 1.08, 0), Vector2(-r * 1.02, r * 0.42)]), body.darkened(0.2))
	# fuselage
	draw_colored_polygon(PackedVector2Array([Vector2(r * 1.05, 0), Vector2(r * 0.55, -r * 0.24), Vector2(-r * 0.85, -r * 0.20), Vector2(-r * 0.95, 0), Vector2(-r * 0.85, r * 0.20), Vector2(r * 0.55, r * 0.24)]), Color("#f4f7fa"))
	draw_circle(Vector2(r * 0.62, 0), r * 0.17, Color("#22384f"))
	for i in 4:
		draw_circle(Vector2(r * (0.28 - i * 0.26), 0), r * 0.085, body)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func game_draw() -> void:
	# radar rings + sweep
	var rc := Vector2(W * 0.5, H * 0.46)
	for i in 4:
		draw_arc(rc, (110.0 + i * 105.0) * S, 0, TAU, 56, Color(0.45, 0.95, 0.8, 0.13), 2.0 * S)
	var sa := time * 0.55
	draw_colored_polygon(PackedVector2Array([rc, rc + Vector2(cos(sa), sin(sa)) * 430.0 * S, rc + Vector2(cos(sa - 0.35), sin(sa - 0.35)) * 430.0 * S]), Color(0.45, 0.95, 0.8, 0.06))
	# clouds
	for i in 5:
		var cx := fmod(float(i) * 330.0 * S + time * 14.0 * S, W + 260.0 * S) - 130.0 * S
		var cy := (150.0 + float(i % 3) * 95.0) * S
		for k in 3:
			draw_circle(Vector2(cx + (k - 1) * 44.0 * S, cy + (k % 2) * 12.0 * S), (34.0 - k * 5.0) * S, Color(1, 1, 1, 0.10))
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	var y := top_y() + 92.0 * S
	chip(Rect2(margin(), y - 27.0 * S, 268.0 * S, 54.0 * S), "LANDED " + str(landed) + "/" + str(quota), 26.0)
	for i in 3:
		var c := Vector2(W - margin() - 150.0 * S + i * 52.0 * S, y)
		draw_circle(c, 20.0 * S, Color("#ff4757") if i < 3 - strikes else Color(1, 1, 1, 0.22))
		text_center("!", c, 28.0 * S, Color.WHITE, 40.0 * S)
	# ground + runway + tower
	draw_rect(Rect2(0, H - 128.0 * S, W, 128.0 * S), Color("#1d5c46"))
	var rw := _runway_rect()
	rr(rw, Color("#2b3440"), 10.0 * S, Color(1, 1, 1, 0.35), 2)
	for i in 8:
		draw_rect(Rect2(rw.position.x + 40.0 * S + i * 72.0 * S, rw.get_center().y - 4.0 * S, 42.0 * S, 8.0 * S), Color.WHITE)
	for i in 4:
		draw_rect(Rect2(rw.position.x + 8.0 * S, rw.position.y + 8.0 * S + i * 14.0 * S, 26.0 * S, 7.0 * S), Color.WHITE)
	var th := _threshold()
	var pulse := 1.0 + 0.18 * sin(time * 5.0)
	draw_arc(th, 44.0 * S * pulse, 0, TAU, 36, col("accent2"), 5.0 * S)
	text_center("LAND HERE", th + Vector2(30.0 * S, -62.0 * S), 24.0 * S, col("accent2"), 220.0 * S)
	# control tower
	var tx := W - 120.0 * S
	rr(Rect2(tx - 16.0 * S, H - 238.0 * S, 32.0 * S, 112.0 * S), Color("#dfe7ee"), 6.0 * S)
	rr(Rect2(tx - 42.0 * S, H - 292.0 * S, 84.0 * S, 58.0 * S), Color("#22384f"), 10.0 * S, col("accent"), 3)
	draw_rect(Rect2(tx - 34.0 * S, H - 282.0 * S, 68.0 * S, 26.0 * S), Color("#9fdcff"))
	# assigned paths
	for pl in planes:
		var path: Array = pl["path"]
		if path.is_empty():
			continue
		var pts: Array = [Vector2(pl["p"])]
		pts.append_array(path)
		for i in range(pts.size() - 1):
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var segs := maxi(1, int(a.distance_to(b) / (26.0 * S)))
			for k in segs:
				if k % 2 == 0:
					draw_circle(a.lerp(b, float(k) / float(segs)), 4.5 * S, Color(pl["color"], 0.75))
	# drawing path
	if drawing.size() >= 2:
		for i in range(drawing.size() - 1):
			draw_line(Vector2(drawing[i]), Vector2(drawing[i + 1]), col("accent"), 6.0 * S)
		draw_circle(Vector2(drawing[drawing.size() - 1]), 11.0 * S, col("accent"))
	# planes
	for pl in planes:
		var p: Vector2 = pl["p"]
		var ang := Vector2(pl["dir"]).angle()
		if str(pl["mode"]) == "land":
			ang = 0.0
		draw_circle(p + Vector2(10, 16) * S, 30.0 * S, Color(0, 0, 0, 0.18))
		_draw_plane(p, ang, 42.0 * S, pl["color"])
		if int(pl["id"]) == selected:
			draw_arc(p, 58.0 * S, 0, TAU, 36, col("accent"), 4.0 * S)
		if bool(pl.get("warn", false)) and sin(time * 10.0) > -0.2:
			draw_arc(p, 66.0 * S, 0, TAU, 36, Color("#ff4757"), 5.0 * S)
			text_center("!", p + Vector2(0, -76.0 * S), 40.0 * S, Color("#ff4757"), 60.0 * S)
