extends "res://scripts/framework.gd"
# Pirate Cannon Cove — drag to aim, topple crate towers, claim the golden chests.

var blocks: Array = [] # {p,v,ang,va,size,type,hp,active,down,scored,islet}
var islets: Array = [] # {x,w,top}
var balls_left: int = 5
var chests_total: int = 1
var chests_down: int = 0
var angle_deg: float = 38.0
var power: float = 0.66
var aiming: bool = false
var drag_dist: float = 0.0
var ball_active: bool = false
var ball_pos := Vector2.ZERO
var ball_vel := Vector2.ZERO
var settle_timer: float = 0.0
var shot_done: bool = true
var recoil: float = 0.0
var flash: float = 0.0
var ended: bool = false

func config() -> Dictionary:
	return {
		"title": "Pirate Cannon Cove",
		"tagline": "Aim the cannon, topple the towers, grab the gold!",
		"howto": "Drag anywhere to aim — the dotted arc shows your shot. Release (or tap FIRE) to shoot. Arrow keys aim, Space fires.\n\nTopple every golden chest before your cannonballs run out. Barrels explode! Crates and chests that fall score points, and leftover cannonballs earn a bonus.",
		"seed": 2121, "sfx_base": 300.0,
		"music_notes": [261.6, 329.6, 392.0, 329.6, 440.0, 392.0],
		"palette": {"bg_top": Color("#2e9fd8"), "bg_bottom": Color("#bfeaff"), "accent": Color("#e63946"), "accent2": Color("#ffd60a"), "panel": Color("#14506e")},
	}

func sea_y() -> float:
	return H * 0.84

func cannon_pos() -> Vector2:
	return Vector2(W * 0.125, sea_y() - 78.0 * S)

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r, Color("#8fd8f2"))
	draw_rect(Rect2(c + Vector2(-r, r * 0.35), Vector2(r * 2.0, r * 0.65)), Color("#1282b8"))
	_draw_island(c + Vector2(-r * 0.45, r * 0.42), r * 1.15)
	_draw_cannon(c + Vector2(-r * 0.45, r * 0.05), -0.65, r / 95.0)
	_draw_block_shape(c + Vector2(r * 0.52, r * 0.18), Vector2(r * 0.62, r * 0.48), "chest", 0.0)
	_draw_palm(c + Vector2(-r * 0.88, r * 0.42), r * 0.75, 1.0)

func game_start() -> void:
	blocks.clear()
	islets.clear()
	ball_active = false
	shot_done = true
	aiming = false
	ended = false
	angle_deg = 38.0
	power = 0.66
	recoil = 0.0
	var r := RandomNumberGenerator.new()
	r.seed = 5000 + level * 977
	# Layout grows: more islets, taller towers, more chests.
	var specs: Array = []
	match mini(level, 5):
		1: specs = [[0.66, 3, 1], [0.88, 2, 0]]
		2: specs = [[0.60, 3, 1], [0.82, 4, 1]]
		3: specs = [[0.56, 4, 1], [0.74, 3, 0], [0.90, 4, 1]]
		4: specs = [[0.54, 5, 1], [0.71, 4, 1], [0.88, 5, 1]]
		_: specs = [[0.52, 5, 1], [0.68, 6, 1], [0.84, 5, 1], [0.95, 4, 1]]
	var extra: int = maxi(0, level - 5)
	chests_total = 0
	for si in specs.size():
		var spec: Array = specs[si]
		var cx: float = W * float(spec[0])
		var height: int = int(spec[1]) + (extra if si == 0 else 0)
		var has_chest: bool = int(spec[2]) == 1
		var top: float = sea_y() - r.randf_range(6.0, 26.0) * S
		var iw: float = (190.0 if height >= 4 else 160.0) * S
		islets.append({"x": cx, "w": iw, "top": top})
		_build_tower(cx, top, height, has_chest, r, si)
	balls_left = chests_total + 3 + mini(level, 3)
	chests_down = 0
	set_hint("Drag to aim, release to fire!")

func _add_block(p: Vector2, size: Vector2, type: String, hp: int, islet_idx: int) -> void:
	blocks.append({"p": p, "v": Vector2.ZERO, "ang": 0.0, "va": 0.0, "size": size, "type": type, "hp": hp, "active": false, "down": false, "scored": false, "islet": islet_idx, "home_y": p.y})

func _build_tower(cx: float, top: float, height: int, has_chest: bool, r: RandomNumberGenerator, islet_idx: int) -> void:
	var bs := 54.0 * S
	var y := top
	# Two-column base for tall towers, single column otherwise.
	var cols: Array = [-0.55, 0.55] if height >= 4 else [0.0]
	for row in height:
		var use_cols: Array = cols
		if row == height - 1 and cols.size() > 1:
			use_cols = [0.0]
			# plank bridging the columns under the top block
			_add_block(Vector2(cx, y - 11.0 * S), Vector2(bs * 2.15, 22.0 * S), "plank", 1, islet_idx)
			y -= 22.0 * S
		for c in use_cols:
			var is_top: bool = row == height - 1
			var type := "crate"
			var size := Vector2(bs, bs)
			var hp := 1
			if is_top and has_chest and float(c) == 0.0:
				type = "chest"
				size = Vector2(66.0 * S, 50.0 * S)
				hp = 2
				chests_total += 1
			elif row == 0 and r.randf() < 0.55:
				type = "barrel"
				size = Vector2(46.0 * S, bs)
			elif r.randf() < 0.22:
				type = "barrel"
				size = Vector2(46.0 * S, bs)
			_add_block(Vector2(cx + float(c) * bs, y - size.y / 2.0), size, type, hp, islet_idx)
		y -= bs
	if has_chest and height < 4:
		pass # chest already placed on top

func _muzzle() -> Vector2:
	var a := deg_to_rad(angle_deg)
	return cannon_pos() + Vector2(cos(a), -sin(a)) * 74.0 * S

func _shot_velocity() -> Vector2:
	var a := deg_to_rad(angle_deg)
	var speed := lerpf(520.0, 1180.0, power) * S
	return Vector2(cos(a), -sin(a)) * speed

func fire() -> void:
	if ball_active or balls_left <= 0 or ended or state != State.PLAY:
		return
	balls_left -= 1
	ball_active = true
	shot_done = false
	ball_pos = _muzzle()
	ball_vel = _shot_velocity()
	recoil = 1.0
	flash = 0.14
	play_sfx("shoot", 0.8)
	play_sfx("explode", 1.5)
	burst(ball_pos, Color(1, 0.75, 0.3), 12, 200.0)
	burst(ball_pos, Color(1, 1, 1, 0.8), 8, 120.0)
	add_shake(3.0)

func game_button(id: String) -> bool:
	if id == "fire":
		fire()
		return true
	if id == "ang_up":
		angle_deg = clampf(angle_deg + 3.0, -5.0, 75.0)
		play_sfx("click")
		return true
	if id == "ang_dn":
		angle_deg = clampf(angle_deg - 3.0, -5.0, 75.0)
		play_sfx("click")
		return true
	if id == "pow_up":
		power = clampf(power + 0.06, 0.25, 1.0)
		play_sfx("click")
		return true
	if id == "pow_dn":
		power = clampf(power - 0.06, 0.25, 1.0)
		play_sfx("click")
		return true
	return false

func _aim_at(pos: Vector2) -> void:
	var d := pos - cannon_pos()
	if d.x < 20.0 * S:
		return
	angle_deg = clampf(rad_to_deg(atan2(-d.y, d.x)), -5.0, 75.0)
	power = clampf(d.length() / (560.0 * S), 0.25, 1.0)

func game_press(pos: Vector2) -> void:
	aiming = true
	drag_dist = 0.0
	_aim_at(pos)

func game_drag(pos: Vector2, relative: Vector2) -> void:
	if aiming:
		drag_dist += relative.length()
		_aim_at(pos)

func game_release(pos: Vector2) -> void:
	if aiming:
		_aim_at(pos)
		aiming = false
		if drag_dist > 26.0 * S:
			fire()

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	match k:
		KEY_LEFT, KEY_A: power = clampf(power - 0.04, 0.25, 1.0)
		KEY_RIGHT, KEY_D: power = clampf(power + 0.04, 0.25, 1.0)
		KEY_UP, KEY_W: angle_deg = clampf(angle_deg + 2.0, -5.0, 75.0)
		KEY_DOWN, KEY_S: angle_deg = clampf(angle_deg - 2.0, -5.0, 75.0)
		KEY_SPACE, KEY_ENTER: fire()

func _activate(b: Dictionary, vel: Vector2, spin: float) -> void:
	b["active"] = true
	b["v"] = Vector2(b["v"]) + vel
	b["va"] = float(b["va"]) + spin

func _explode_barrel(b: Dictionary) -> void:
	var center: Vector2 = b["p"]
	play_sfx("explode", 1.0)
	add_shake(8.0)
	burst(center, Color("#ff8a3d"), 26, 380.0)
	burst(center, Color("#ffd60a"), 16, 300.0)
	floater(center, "BOOM!", Color("#ffb703"))
	b["hp"] = 0
	b["down"] = true
	_mark_scored(b, 30)
	for o in blocks:
		if o == b or bool(o["down"]):
			continue
		var d: Vector2 = Vector2(o["p"]) - center
		if d.length() < 190.0 * S:
			var push := d.normalized() * lerpf(460.0, 140.0, d.length() / (190.0 * S)) * S
			push.y -= 240.0 * S
			o["hp"] = int(o["hp"]) - 1
			_activate(o, push, rng.randf_range(-3.2, 3.2))

func _mark_scored(b: Dictionary, pts: int) -> void:
	if bool(b["scored"]):
		return
	b["scored"] = true
	add_score(pts)
	floater(Vector2(b["p"]) + Vector2(0, -34.0 * S), "+" + str(pts), col("accent2"))
	if str(b["type"]) == "chest":
		chests_down += 1
		play_sfx("coin", 1.2)
		burst(Vector2(b["p"]), col("accent2"), 22, 280.0)

func _hit_block(b: Dictionary, impact: Vector2) -> void:
	if bool(b["down"]):
		return
	if str(b["type"]) == "barrel":
		_explode_barrel(b)
		return
	b["hp"] = int(b["hp"]) - 1
	play_sfx("hit", 0.9)
	burst(Vector2(b["p"]), Color("#c98a4b"), 12, 220.0)
	_activate(b, impact * 0.42 + Vector2(40.0 * S, -70.0 * S), rng.randf_range(-2.6, 2.6))
	# Neighbours wobble awake too.
	for o in blocks:
		if o != b and not bool(o["down"]) and Vector2(o["p"]).distance_to(Vector2(b["p"])) < 105.0 * S:
			_activate(o, impact * 0.14, rng.randf_range(-1.2, 1.2))
	if int(b["hp"]) <= 0:
		b["down"] = true
		_mark_scored(b, 100 if str(b["type"]) == "chest" else 25)

func game_update(delta: float) -> void:
	recoil = maxf(0.0, recoil - delta * 5.0)
	flash = maxf(0.0, flash - delta)
	# Cannonball
	if ball_active:
		ball_vel.y += 920.0 * S * delta
		ball_pos += ball_vel * delta
		var hit := false
		for b in blocks:
			if bool(b["down"]):
				continue
			var size: Vector2 = b["size"]
			var rect := Rect2(Vector2(b["p"]) - size / 2.0, size)
			var closest := Vector2(clampf(ball_pos.x, rect.position.x, rect.end.x), clampf(ball_pos.y, rect.position.y, rect.end.y))
			if ball_pos.distance_to(closest) < 17.0 * S:
				_hit_block(b, ball_vel)
				hit = true
				break
		if hit:
			ball_vel *= 0.32
			ball_vel.y = minf(ball_vel.y, 60.0 * S)
			if ball_vel.length() < 150.0 * S:
				ball_active = false
				settle_timer = 1.15
		elif ball_pos.y > sea_y() + 8.0 * S:
			play_sfx("splash")
			burst(ball_pos, Color("#bfeaff"), 16, 220.0)
			ball_active = false
			settle_timer = 1.15
		elif ball_pos.x > W + 60.0 * S or ball_pos.y > H + 60.0 * S:
			ball_active = false
			settle_timer = 1.15
	# Wake blocks whose support has gone.
	for b in blocks:
		if bool(b["active"]) or bool(b["down"]):
			continue
		var size: Vector2 = b["size"]
		var bottom: float = Vector2(b["p"]).y + size.y / 2.0
		var isl: Dictionary = islets[int(b["islet"])]
		if bottom >= float(isl["top"]) - 3.0 * S:
			continue
		var supported := false
		for o in blocks:
			if o == b or bool(o["down"]):
				continue
			var osize: Vector2 = o["size"]
			var otop: float = Vector2(o["p"]).y - osize.y / 2.0
			if absf(otop - bottom) < 8.0 * S and absf(Vector2(o["p"]).x - Vector2(b["p"]).x) < (size.x + osize.x) * 0.42:
				supported = true
				break
		if not supported:
			_activate(b, Vector2(rng.randf_range(-18.0, 42.0) * S, 0), rng.randf_range(-1.4, 1.4))
	# Block physics
	for b in blocks:
		if not bool(b["active"]) or bool(b["down"]):
			continue
		var v: Vector2 = b["v"]
		v.y += 980.0 * S * delta
		var p: Vector2 = Vector2(b["p"]) + v * delta
		var ang: float = float(b["ang"]) + float(b["va"]) * delta
		var size: Vector2 = b["size"]
		var isl: Dictionary = islets[int(b["islet"])]
		var on_islet: bool = absf(p.x - float(isl["x"])) < float(isl["w"]) * 0.5
		var floor_y: float = (float(isl["top"]) if on_islet else sea_y() + 26.0 * S) - size.y / 2.0
		if p.y >= floor_y:
			p.y = floor_y
			if absf(v.y) > 190.0 * S:
				play_sfx("bounce", 0.7)
				burst(p + Vector2(0, size.y / 2.0), Color("#e8d8a8"), 6, 130.0)
			v.y = -v.y * 0.22 if absf(v.y) > 160.0 * S else 0.0
			v.x *= 0.72
			b["va"] = float(b["va"]) * 0.55
			# Settle toward a tilted rest angle.
			var target := roundf(ang / (PI / 2.0)) * (PI / 2.0)
			if absf(float(b["va"])) < 0.7:
				ang = lerpf(ang, target, delta * 6.0)
			if v.length() < 26.0 * S and absf(float(b["va"])) < 0.5:
				b["active"] = false
				v = Vector2.ZERO
				b["va"] = 0.0
		b["p"] = p
		b["v"] = v
		b["ang"] = ang
		# Toppled?
		var dropped: float = p.y - float(b["home_y"])
		var tilted: bool = absf(sin(ang)) > 0.55
		if not bool(b["scored"]) and (tilted or dropped > 46.0 * S or p.y > sea_y() - 6.0 * S):
			if str(b["type"]) == "chest":
				_mark_scored(b, 100)
			elif str(b["type"]) == "barrel" and p.y > sea_y() - 6.0 * S:
				b["down"] = true
				_mark_scored(b, 20)
			elif str(b["type"]) != "plank":
				_mark_scored(b, 25)
	# End-of-shot resolution
	if not ball_active and not shot_done and not ended:
		settle_timer -= delta
		var any_active := false
		for b in blocks:
			if bool(b["active"]) and not bool(b["down"]):
				any_active = true
		if settle_timer <= 0.0 and not any_active:
			shot_done = true
			if chests_down >= chests_total:
				ended = true
				var bonus := balls_left * 40
				add_score(bonus)
				finish_game(true, "All golden chests toppled! Leftover cannonballs bonus +" + str(bonus) + ".", "Treasure Claimed!")
			elif balls_left <= 0:
				ended = true
				finish_game(false, "Out of cannonballs with " + str(chests_total - chests_down) + " chest(s) still standing. Aim for the barrels!", "The Cove Holds...")
			else:
				set_hint(str(chests_total - chests_down) + " chest(s) left, " + str(balls_left) + " cannonball(s)")

func setup_demo() -> void:
	score = 275
	balls_left = 3
	angle_deg = 42.0
	power = 0.72
	# Topple a few blocks and put a ball in flight for the screenshot.
	ball_active = false
	shot_done = true

# ---------- drawing ----------
func _draw_island(center_top: Vector2, w: float) -> void:
	var pts := PackedVector2Array([
		center_top + Vector2(-w / 2.0, 0), center_top + Vector2(w / 2.0, 0),
		center_top + Vector2(w * 0.34, 52.0 * S), center_top + Vector2(-w * 0.34, 52.0 * S)])
	draw_colored_polygon(pts, Color("#e8c97a"))
	draw_circle(center_top + Vector2(-w * 0.28, 2.0 * S), 17.0 * S, Color("#f2dc9e"))
	draw_circle(center_top + Vector2(w * 0.22, 2.0 * S), 20.0 * S, Color("#f2dc9e"))
	rr(Rect2(center_top + Vector2(-w / 2.0, -9.0 * S), Vector2(w, 16.0 * S)), Color("#57b368"), 8.0 * S)

func _draw_palm(base: Vector2, h: float, lean: float) -> void:
	var top := base + Vector2(lean * h * 0.28, -h)
	var mid := base + Vector2(lean * h * 0.08, -h * 0.55)
	draw_line(base, mid, Color("#8a5a33"), 13.0 * S)
	draw_line(mid, top, Color("#96663a"), 10.0 * S)
	for i in 6:
		var a := -PI * 0.95 + float(i) * PI * 0.19
		var end := top + Vector2(cos(a), sin(a)) * h * 0.52 + Vector2(0, h * 0.16)
		var ctrl := top + Vector2(cos(a), sin(a)) * h * 0.34
		draw_line(top, ctrl, Color("#2e9e4f"), 7.0 * S)
		draw_line(ctrl, end, Color("#37b75c"), 5.0 * S)
	draw_circle(top + Vector2(-8.0 * S, 8.0 * S), 9.0 * S, Color("#6b4226"))
	draw_circle(top + Vector2(9.0 * S, 10.0 * S), 8.0 * S, Color("#7a4c2a"))

func _draw_cannon(pivot: Vector2, ang_rad: float, sc: float) -> void:
	# carriage + wheels
	rr(Rect2(pivot + Vector2(-46, 6) * S * sc, Vector2(92, 30) * S * sc), Color("#7a4c2a"), 8.0 * S * sc)
	for wx in [-30.0, 28.0]:
		draw_circle(pivot + Vector2(wx, 42) * S * sc, 19.0 * S * sc, Color("#5d3a1f"))
		draw_circle(pivot + Vector2(wx, 42) * S * sc, 8.0 * S * sc, Color("#c98a4b"))
	var dir := Vector2(cos(ang_rad), sin(ang_rad))
	var back := pivot - dir * 34.0 * S * sc
	var front := pivot + dir * 78.0 * S * sc
	draw_line(back, front, Color("#2b2f36"), 40.0 * S * sc)
	draw_line(back, front, Color("#454c57"), 26.0 * S * sc)
	draw_line(pivot + dir * 46.0 * S * sc, pivot + dir * 52.0 * S * sc, Color("#c9a227"), 44.0 * S * sc)
	draw_circle(front, 15.0 * S * sc, Color("#171a1f"))
	draw_circle(back, 15.0 * S * sc, Color("#2b2f36"))

func _rot_pts(center: Vector2, size: Vector2, ang: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for c in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
		pts.append(center + (c * size).rotated(ang))
	return pts

func _draw_block_shape(center: Vector2, size: Vector2, type: String, ang: float) -> void:
	var pts := _rot_pts(center, size, ang)
	match type:
		"crate":
			draw_colored_polygon(pts, Color("#c98a4b"))
			draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color("#8a5a33"), 4.0 * S)
			draw_line(pts[0], pts[2], Color("#a06a38"), 5.0 * S)
			draw_line(pts[1], pts[3], Color("#a06a38"), 5.0 * S)
		"plank":
			draw_colored_polygon(pts, Color("#a8743f"))
			draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color("#7a4c2a"), 3.0 * S)
		"barrel":
			draw_colored_polygon(pts, Color("#96663a"))
			for t in [-0.32, 0.0, 0.32]:
				var a: Vector2 = center + (Vector2(-0.5, t) * size).rotated(ang)
				var b: Vector2 = center + (Vector2(0.5, t) * size).rotated(ang)
				draw_line(a, b, Color("#3d434c"), 6.0 * S)
			var top_c: Vector2 = center + (Vector2(0, -0.5) * size).rotated(ang)
			draw_circle(top_c, size.x * 0.34, Color("#b57f47"))
			text_center("!", center, 30.0 * S, Color("#ffd60a"), size.x)
		"chest":
			draw_colored_polygon(pts, Color("#7a4c2a"))
			var lid := _rot_pts(center + Vector2(0, -size.y * 0.28).rotated(ang), Vector2(size.x, size.y * 0.44), ang)
			draw_colored_polygon(lid, Color("#96663a"))
			for sx in [-0.36, 0.36]:
				var a: Vector2 = center + (Vector2(sx, -0.5) * size).rotated(ang)
				var b: Vector2 = center + (Vector2(sx, 0.5) * size).rotated(ang)
				draw_line(a, b, Color("#ffd60a"), 7.0 * S)
			draw_circle(center, 11.0 * S, Color("#ffd60a"))
			draw_circle(center, 5.0 * S, Color("#8a6d00"))
			var glow := 0.5 + 0.3 * sin(time * 4.0)
			draw_arc(center, size.x * 0.72, 0, TAU, 28, Color(1, 0.84, 0.1, 0.35 * glow), 3.0 * S)

func game_draw() -> void:
	# Sun, clouds, distant ship
	draw_circle(Vector2(W * 0.70, H * 0.15), 46.0 * S, Color(1, 0.9, 0.4, 0.35))
	draw_circle(Vector2(W * 0.70, H * 0.15), 34.0 * S, Color("#ffe873"))
	var r := RandomNumberGenerator.new()
	r.seed = 42
	for i in 5:
		var cx: float = fmod(r.randf() * W + time * (6.0 + i * 2.0) * S, W + 240.0 * S) - 120.0 * S
		var cy: float = (46.0 + r.randf() * 110.0) * S
		for o in [Vector2(0, 0), Vector2(40, 7), Vector2(-40, 9), Vector2(78, 13), Vector2(-78, 14)]:
			draw_circle(Vector2(cx, cy) + o * S, 22.0 * S, Color(1, 1, 1, 0.72))
	var ship := Vector2(W * 0.40, sea_y() - 26.0 * S)
	draw_colored_polygon(PackedVector2Array([ship + Vector2(-52, 0) * S, ship + Vector2(52, 0) * S, ship + Vector2(34, 24) * S, ship + Vector2(-34, 24) * S]), Color("#6b4226"))
	draw_line(ship, ship + Vector2(0, -86) * S, Color("#5d3a1f"), 6.0 * S)
	draw_colored_polygon(PackedVector2Array([ship + Vector2(4, -84) * S, ship + Vector2(4, -18) * S, ship + Vector2(44, -18) * S]), Color(1, 1, 1, 0.92))
	draw_colored_polygon(PackedVector2Array([ship + Vector2(-4, -70) * S, ship + Vector2(-4, -18) * S, ship + Vector2(-36, -18) * S]), Color(1, 1, 1, 0.8))
	# Sea
	draw_rect(Rect2(0, sea_y(), W, H - sea_y()), Color("#1282b8"))
	draw_rect(Rect2(0, sea_y(), W, 10.0 * S), Color("#3db6e8"))
	for i in 16:
		var wx: float = fmod(float(i) * 97.0 * S + time * 34.0 * S, W)
		var wy: float = sea_y() + (22.0 + float(i % 4) * 20.0) * S
		draw_arc(Vector2(wx, wy), 17.0 * S, PI * 1.08, PI * 1.92, 14, Color(1, 1, 1, 0.5), 3.0 * S)
	# Home island + palms + flag
	_draw_island(Vector2(W * 0.125, sea_y() - 16.0 * S), 330.0 * S)
	_draw_palm(Vector2(W * 0.045, sea_y() - 22.0 * S), 128.0 * S, 1.0)
	var flag_base := Vector2(W * 0.205, sea_y() - 24.0 * S)
	draw_line(flag_base, flag_base + Vector2(0, -104) * S, Color("#5d3a1f"), 6.0 * S)
	var wave := sin(time * 5.0) * 5.0 * S
	draw_colored_polygon(PackedVector2Array([flag_base + Vector2(0, -104) * S, flag_base + Vector2(58, -92) * S + Vector2(0, wave), flag_base + Vector2(0, -74) * S]), Color("#20242b"))
	draw_circle(flag_base + Vector2(20, -90) * S, 8.0 * S, Color.WHITE)
	# Target islets
	for isl in islets:
		_draw_island(Vector2(float(isl["x"]), float(isl["top"]) + 8.0 * S), float(isl["w"]))
	# Trajectory preview
	if not ball_active and balls_left > 0 and not ended:
		var p := _muzzle()
		var v := _shot_velocity()
		for i in 44:
			var dt := 0.045
			v.y += 920.0 * S * dt
			p += v * dt
			if p.y > sea_y():
				break
			if i % 2 == 0:
				var a := 0.9 - float(i) * 0.016
				draw_circle(p, (6.5 - float(i) * 0.07) * S, Color(1, 1, 1, a))
	# Blocks (shadows first)
	for b in blocks:
		if bool(b["down"]):
			continue
		var size: Vector2 = b["size"]
		draw_circle(Vector2(Vector2(b["p"]).x, sea_y() - 4.0 * S), size.x * 0.42, Color(0, 0, 0, 0.13))
	for b in blocks:
		if bool(b["down"]):
			continue
		_draw_block_shape(Vector2(b["p"]), Vector2(b["size"]), str(b["type"]), float(b["ang"]))
	# Cannonball pile + cannon
	for i in mini(balls_left, 6):
		draw_circle(cannon_pos() + Vector2(-72.0 + float(i % 3) * 30.0, 52.0 - float(i / 3) * 26.0) * S, 14.0 * S, Color("#2b2f36"))
		draw_circle(cannon_pos() + Vector2(-76.0 + float(i % 3) * 30.0, 47.0 - float(i / 3) * 26.0) * S, 4.5 * S, Color(1, 1, 1, 0.55))
	var pivot := cannon_pos() - Vector2(cos(deg_to_rad(angle_deg)), -sin(deg_to_rad(angle_deg))) * recoil * 12.0 * S
	_draw_cannon(pivot, -deg_to_rad(angle_deg), 1.0)
	if flash > 0.0:
		var m := _muzzle()
		draw_circle(m, 34.0 * S * (flash / 0.14), Color(1, 0.72, 0.25, 0.8))
		draw_circle(m, 18.0 * S * (flash / 0.14), Color(1, 0.95, 0.7, 0.9))
	if ball_active:
		draw_circle(ball_pos, 17.0 * S, Color("#2b2f36"))
		draw_circle(ball_pos + Vector2(-6, -6) * S, 5.5 * S, Color(1, 1, 1, 0.6))
	# HUD + controls
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	chip(Rect2(W - margin() - 344.0 * S, top_y(), 266.0 * S, 54.0 * S), "CHESTS " + str(chests_down) + "/" + str(chests_total) + "  BALLS " + str(balls_left), 23.0)
	# Power meter
	var meter := Rect2(W / 2.0 - 130.0 * S, bottom_y() - 58.0 * S, 260.0 * S, 26.0 * S)
	rr(meter, Color(0, 0, 0, 0.35), 13.0 * S)
	rr(Rect2(meter.position, Vector2(meter.size.x * power, meter.size.y)), Color("#ffd60a").lerp(Color("#e63946"), power), 13.0 * S)
	text_center("POWER " + str(int(power * 100.0)) + "%   ANGLE " + str(int(angle_deg)) + "°", Vector2(W / 2.0, meter.position.y - 22.0 * S), 25.0 * S, Color.WHITE, 340.0 * S)
	add_button("ang_dn", Rect2(margin(), bottom_y() - 108.0 * S, 72.0 * S, 62.0 * S), "ANG-", Color(0, 0, 0, 0.4), Color.WHITE, 24.0)
	add_button("ang_up", Rect2(margin() + 82.0 * S, bottom_y() - 108.0 * S, 72.0 * S, 62.0 * S), "ANG+", Color(0, 0, 0, 0.4), Color.WHITE, 24.0)
	add_button("pow_dn", Rect2(margin() + 164.0 * S, bottom_y() - 108.0 * S, 72.0 * S, 62.0 * S), "POW-", Color(0, 0, 0, 0.4), Color.WHITE, 24.0)
	add_button("pow_up", Rect2(margin() + 246.0 * S, bottom_y() - 108.0 * S, 72.0 * S, 62.0 * S), "POW+", Color(0, 0, 0, 0.4), Color.WHITE, 24.0)
	if not ball_active and balls_left > 0 and not ended:
		add_button("fire", Rect2(W - margin() - 218.0 * S, bottom_y() - 118.0 * S, 218.0 * S, 86.0 * S), "FIRE!", col("accent"), Color.WHITE, 40.0)
