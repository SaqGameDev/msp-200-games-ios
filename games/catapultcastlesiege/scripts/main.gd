extends "res://scripts/framework.gd"
# Catapult Castle Siege — drag-aim stone shots, topple castle towers, knock down every banner.

var blocks: Array = [] # {p,v,ang,va,size,type,hp,active,down,scored,home_y}
var stones_left: int = 6
var banners_total: int = 1
var banners_down: int = 0
var angle_deg: float = 42.0
var power: float = 0.68
var wind: float = 0.0 # px/s^2, + blows right
var aiming: bool = false
var drag_dist: float = 0.0
var stone_active: bool = false
var stone_pos := Vector2.ZERO
var stone_vel := Vector2.ZERO
var stone_spin: float = 0.0
var settle_timer: float = 0.0
var shot_done: bool = true
var arm_anim: float = 0.0 # 1 just fired -> 0 rest
var ended: bool = false
var total_score: int = 0

func config() -> Dictionary:
	return {
		"title": "Catapult Castle Siege",
		"tagline": "Topple the towers and bring every banner down!",
		"howto": "Drag anywhere to aim — the dotted arc shows your stone's flight. Release to launch, or set angle and power with the buttons and tap LAUNCH. Arrow keys aim, Space launches.\n\nKnock down every red banner before your stones run out. Aim for wooden supports and powder barrels to bring whole towers crashing down, and watch the wind flag: later castles are taller, tougher, and windier.\n\nToppled blocks score points, banners score big, and leftover stones earn a bonus. A friendly siege — nobody gets hurt, only masonry.",
		"seed": 3606, "sfx_base": 320.0,
		"music_notes": [293.7, 349.2, 440.0, 349.2, 523.3, 440.0],
		"palette": {"bg_top": Color("#7ec8e3"), "bg_bottom": Color("#f7e3b0"), "accent": Color("#e63946"), "accent2": Color("#ffd60a"), "panel": Color("#5b3a29")},
	}

func ground_y() -> float:
	return H * 0.86

func catapult_pos() -> Vector2:
	return Vector2(W * 0.13, ground_y() - 54.0 * S)

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r, Color("#a8dcf2"))
	draw_circle(c + Vector2(r * 0.55, -r * 0.55), r * 0.28, Color("#ffe873"))
	rr(Rect2(c + Vector2(-r, r * 0.55), Vector2(r * 2.0, r * 0.45)), Color("#7ab648"), r * 0.1)
	# castle tower right
	_draw_block_shape(c + Vector2(r * 0.58, r * 0.28), Vector2(r * 0.55, r * 0.55), "stone", 0.0)
	_draw_block_shape(c + Vector2(r * 0.58, -r * 0.27), Vector2(r * 0.55, r * 0.55), "stone", 0.0)
	_draw_block_shape(c + Vector2(r * 0.58, -r * 0.78), Vector2(r * 0.42, r * 0.5), "banner", 0.0)
	# catapult left
	_draw_catapult(c + Vector2(-r * 0.55, r * 0.42), -0.9, r / 105.0, true)
	draw_circle(c + Vector2(-r * 0.05, -r * 0.72), r * 0.16, Color("#6b6f76"))
	draw_circle(c + Vector2(-r * 0.1, -r * 0.78), r * 0.05, Color(1, 1, 1, 0.6))

func game_start() -> void:
	if level == 1:
		total_score = 0
	score = total_score
	blocks.clear()
	stone_active = false
	shot_done = true
	aiming = false
	ended = false
	angle_deg = 42.0
	power = 0.68
	arm_anim = 0.0
	var r := RandomNumberGenerator.new()
	r.seed = 3606 + level * 1313
	wind = 0.0
	if level >= 2:
		wind = r.randf_range(-1.0, 1.0) * (40.0 + float(mini(level, 8)) * 16.0) * S
	# Castle layouts grow: more towers, taller, tougher stone.
	var specs: Array = []
	match mini(level, 5):
		1: specs = [[0.68, 3], [0.88, 4]]
		2: specs = [[0.62, 4], [0.84, 4]]
		3: specs = [[0.56, 4], [0.74, 3], [0.90, 5]]
		4: specs = [[0.54, 5], [0.72, 4], [0.89, 5]]
		_: specs = [[0.52, 5], [0.67, 6], [0.82, 5], [0.94, 4]]
	banners_total = 0
	for si in specs.size():
		var spec: Array = specs[si]
		_build_tower(W * float(spec[0]), int(spec[1]), r)
	stones_left = banners_total + 4 + mini(level, 3)
	banners_down = 0
	set_hint("Drag to aim, release to launch — topple the banners!")

func _add_block(p: Vector2, size: Vector2, type: String, hp: int) -> void:
	blocks.append({"p": p, "v": Vector2.ZERO, "ang": 0.0, "va": 0.0, "size": size, "type": type, "hp": hp, "active": false, "down": false, "scored": false, "home_y": p.y})

func _build_tower(cx: float, height: int, r: RandomNumberGenerator) -> void:
	var bs := 52.0 * S
	var y := ground_y()
	var cols: Array = [-0.56, 0.56] if height >= 4 else [0.0]
	var tough: float = clampf(0.12 + float(level - 1) * 0.09, 0.12, 0.6)
	for row in height:
		var use_cols: Array = cols
		if row == height - 1 and cols.size() > 1:
			use_cols = [0.0]
			_add_block(Vector2(cx, y - 10.0 * S), Vector2(bs * 2.2, 20.0 * S), "plank", 1)
			y -= 20.0 * S
		for c in use_cols:
			var type := "stone"
			var size := Vector2(bs, bs)
			var hp := 2 if r.randf() < tough else 1
			if row == 0 and r.randf() < 0.5:
				type = "barrel"
				size = Vector2(44.0 * S, bs)
				hp = 1
			elif r.randf() < 0.2:
				type = "wood"
				hp = 1
			_add_block(Vector2(cx + float(c) * bs, y - size.y / 2.0), size, type, hp)
		y -= bs
	# banner crowns the tower
	_add_block(Vector2(cx, y - 30.0 * S), Vector2(40.0 * S, 60.0 * S), "banner", 1)
	banners_total += 1

func _launch_pos() -> Vector2:
	var a := deg_to_rad(angle_deg)
	return catapult_pos() + Vector2(cos(a), -sin(a)) * 92.0 * S + Vector2(0, -18.0 * S)

func _shot_velocity() -> Vector2:
	var a := deg_to_rad(angle_deg)
	var speed := lerpf(540.0, 1240.0, power) * S
	return Vector2(cos(a), -sin(a)) * speed

func fire() -> void:
	if stone_active or stones_left <= 0 or ended or state != State.PLAY:
		return
	stones_left -= 1
	stone_active = true
	shot_done = false
	stone_pos = _launch_pos()
	stone_vel = _shot_velocity()
	stone_spin = 0.0
	arm_anim = 1.0
	play_sfx("shoot", 0.75)
	play_sfx("bounce", 0.6)
	burst(catapult_pos() + Vector2(30.0 * S, 30.0 * S), Color("#d8c49a"), 10, 150.0)
	add_shake(2.5)

func game_button(id: String) -> bool:
	match id:
		"fire":
			fire()
			return true
		"ang_up":
			angle_deg = clampf(angle_deg + 3.0, 8.0, 78.0)
			play_sfx("click")
			return true
		"ang_dn":
			angle_deg = clampf(angle_deg - 3.0, 8.0, 78.0)
			play_sfx("click")
			return true
		"pow_up":
			power = clampf(power + 0.06, 0.25, 1.0)
			play_sfx("click")
			return true
		"pow_dn":
			power = clampf(power - 0.06, 0.25, 1.0)
			play_sfx("click")
			return true
	return false

func _aim_at(pos: Vector2) -> void:
	var d := pos - catapult_pos()
	if d.x < 24.0 * S:
		return
	angle_deg = clampf(rad_to_deg(atan2(-d.y, d.x)), 8.0, 78.0)
	power = clampf(d.length() / (600.0 * S), 0.25, 1.0)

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
		KEY_UP, KEY_W: angle_deg = clampf(angle_deg + 2.0, 8.0, 78.0)
		KEY_DOWN, KEY_S: angle_deg = clampf(angle_deg - 2.0, 8.0, 78.0)
		KEY_SPACE, KEY_ENTER: fire()

func _activate(b: Dictionary, vel: Vector2, spin: float) -> void:
	b["active"] = true
	b["v"] = Vector2(b["v"]) + vel
	b["va"] = float(b["va"]) + spin

func _mark_scored(b: Dictionary, pts: int) -> void:
	if bool(b["scored"]):
		return
	b["scored"] = true
	total_score += pts
	score = total_score
	floater(Vector2(b["p"]) + Vector2(0, -36.0 * S), "+" + str(pts), col("accent2"))
	if str(b["type"]) == "banner":
		banners_down += 1
		play_sfx("coin", 1.25)
		burst(Vector2(b["p"]), col("accent"), 24, 300.0)
		burst(Vector2(b["p"]), col("accent2"), 14, 220.0)
		set_hint("Banner down! " + str(banners_down) + "/" + str(banners_total))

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
		if d.length() < 195.0 * S and d.length() > 1.0:
			var push := d.normalized() * lerpf(480.0, 150.0, d.length() / (195.0 * S)) * S
			push.y -= 250.0 * S
			o["hp"] = int(o["hp"]) - 1
			_activate(o, push, rng.randf_range(-3.4, 3.4))

func _hit_block(b: Dictionary, impact: Vector2) -> void:
	if bool(b["down"]):
		return
	if str(b["type"]) == "barrel":
		_explode_barrel(b)
		return
	b["hp"] = int(b["hp"]) - 1
	play_sfx("hit", 0.85)
	burst(Vector2(b["p"]), Color("#b9bec7"), 12, 220.0)
	_activate(b, impact * 0.44 + Vector2(46.0 * S, -76.0 * S), rng.randf_range(-2.8, 2.8))
	for o in blocks:
		if o != b and not bool(o["down"]) and Vector2(o["p"]).distance_to(Vector2(b["p"])) < 108.0 * S:
			_activate(o, impact * 0.15, rng.randf_range(-1.3, 1.3))
	if int(b["hp"]) <= 0:
		b["down"] = true
		_mark_scored(b, 150 if str(b["type"]) == "banner" else 25)

func game_update(delta: float) -> void:
	arm_anim = maxf(0.0, arm_anim - delta * 3.2)
	if stone_active:
		stone_vel.y += 940.0 * S * delta
		stone_vel.x += wind * delta
		stone_pos += stone_vel * delta
		stone_spin += delta * 7.0
		var hit := false
		for b in blocks:
			if bool(b["down"]):
				continue
			var size: Vector2 = b["size"]
			var rect := Rect2(Vector2(b["p"]) - size / 2.0, size)
			var closest := Vector2(clampf(stone_pos.x, rect.position.x, rect.end.x), clampf(stone_pos.y, rect.position.y, rect.end.y))
			if stone_pos.distance_to(closest) < 18.0 * S:
				_hit_block(b, stone_vel)
				hit = true
				break
		if hit:
			stone_vel *= 0.3
			stone_vel.y = minf(stone_vel.y, 60.0 * S)
			if stone_vel.length() < 160.0 * S:
				stone_active = false
				settle_timer = 1.2
		elif stone_pos.y > ground_y() + 6.0 * S:
			play_sfx("hit", 0.55)
			burst(stone_pos, Color("#c9b183"), 14, 200.0)
			add_shake(3.0)
			stone_active = false
			settle_timer = 1.2
		elif stone_pos.x > W + 70.0 * S or stone_pos.y > H + 70.0 * S:
			stone_active = false
			settle_timer = 1.2
	# Wake blocks whose support has gone.
	for b in blocks:
		if bool(b["active"]) or bool(b["down"]):
			continue
		var size: Vector2 = b["size"]
		var bottom: float = Vector2(b["p"]).y + size.y / 2.0
		if bottom >= ground_y() - 3.0 * S:
			continue
		var supported := false
		for o in blocks:
			if o == b or bool(o["down"]):
				continue
			var osize: Vector2 = o["size"]
			var otop: float = Vector2(o["p"]).y - osize.y / 2.0
			if absf(otop - bottom) < 9.0 * S and absf(Vector2(o["p"]).x - Vector2(b["p"]).x) < (size.x + osize.x) * 0.42:
				supported = true
				break
		if not supported:
			_activate(b, Vector2(rng.randf_range(-16.0, 46.0) * S, 0), rng.randf_range(-1.5, 1.5))
	# Block physics
	for b in blocks:
		if not bool(b["active"]) or bool(b["down"]):
			continue
		var v: Vector2 = b["v"]
		v.y += 990.0 * S * delta
		var p: Vector2 = Vector2(b["p"]) + v * delta
		var ang: float = float(b["ang"]) + float(b["va"]) * delta
		var size: Vector2 = b["size"]
		var floor_y: float = ground_y() - size.y / 2.0
		if p.y >= floor_y:
			p.y = floor_y
			if absf(v.y) > 200.0 * S:
				play_sfx("bounce", 0.65)
				burst(p + Vector2(0, size.y / 2.0), Color("#d8c49a"), 6, 130.0)
			v.y = -v.y * 0.2 if absf(v.y) > 170.0 * S else 0.0
			v.x *= 0.7
			b["va"] = float(b["va"]) * 0.55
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
		var dropped: float = p.y - float(b["home_y"])
		var tilted: bool = absf(sin(ang)) > 0.55
		if not bool(b["scored"]) and (tilted or dropped > 48.0 * S):
			if str(b["type"]) == "banner":
				_mark_scored(b, 150)
			elif str(b["type"]) != "plank":
				_mark_scored(b, 25)
	if not stone_active and not shot_done and not ended:
		settle_timer -= delta
		var any_active := false
		for b in blocks:
			if bool(b["active"]) and not bool(b["down"]):
				any_active = true
		if settle_timer <= 0.0 and not any_active:
			shot_done = true
			if banners_down >= banners_total:
				ended = true
				var bonus := stones_left * 40
				total_score += bonus
				score = total_score
				finish_game(true, "Every banner is down and the castle is a friendly pile of rubble! Leftover stones bonus +" + str(bonus) + ".", "Castle Toppled!")
			elif stones_left <= 0:
				ended = true
				finish_game(false, "Out of stones with " + str(banners_total - banners_down) + " banner(s) still flying. Aim low at barrels and wooden supports!", "The Castle Holds...")
			else:
				set_hint(str(banners_total - banners_down) + " banner(s) left, " + str(stones_left) + " stone(s)")

func setup_demo() -> void:
	total_score = 325
	score = 325
	stones_left = 4
	angle_deg = 44.0
	power = 0.74
	wind = 60.0 * S
	arm_anim = 0.55
	stone_active = true
	shot_done = true
	stone_pos = Vector2(W * 0.34, H * 0.32)
	stone_vel = Vector2(310.0 * S, -270.0 * S)
	# Tilt one mid block so the siege looks alive.
	for b in blocks:
		if str(b["type"]) == "wood":
			b["ang"] = 0.16
			break

# ---------- drawing ----------
func _rot_pts(center: Vector2, size: Vector2, ang: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for c in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
		pts.append(center + (c * size).rotated(ang))
	return pts

func _draw_block_shape(center: Vector2, size: Vector2, type: String, ang: float) -> void:
	var pts := _rot_pts(center, size, ang)
	match type:
		"stone":
			draw_colored_polygon(pts, Color("#9aa1ab"))
			draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color("#6e757f"), 4.0 * S)
			var a1: Vector2 = center + (Vector2(-0.5, -0.08) * size).rotated(ang)
			var b1: Vector2 = center + (Vector2(0.5, -0.08) * size).rotated(ang)
			draw_line(a1, b1, Color("#7d848e"), 3.0 * S)
			var a2: Vector2 = center + (Vector2(0.05, -0.5) * size).rotated(ang)
			var b2: Vector2 = center + (Vector2(0.05, -0.08) * size).rotated(ang)
			draw_line(a2, b2, Color("#7d848e"), 3.0 * S)
			var hl := _rot_pts(center + Vector2(0, -size.y * 0.36).rotated(ang), Vector2(size.x * 0.92, size.y * 0.2), ang)
			draw_colored_polygon(hl, Color(1, 1, 1, 0.18))
		"wood", "plank":
			draw_colored_polygon(pts, Color("#b57f47"))
			draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color("#7a4c2a"), 4.0 * S)
			draw_line(pts[0], pts[2], Color("#96663a"), 4.0 * S)
			draw_line(pts[1], pts[3], Color("#96663a"), 4.0 * S)
		"barrel":
			draw_colored_polygon(pts, Color("#96663a"))
			for t in [-0.32, 0.0, 0.32]:
				var a: Vector2 = center + (Vector2(-0.5, t) * size).rotated(ang)
				var b: Vector2 = center + (Vector2(0.5, t) * size).rotated(ang)
				draw_line(a, b, Color("#3d434c"), 6.0 * S)
			text_center("!", center, 30.0 * S, Color("#ffd60a"), size.x)
		"banner":
			# pole + waving red flag with gold star
			var base: Vector2 = center + (Vector2(0, 0.5) * size).rotated(ang)
			var top: Vector2 = center + (Vector2(0, -0.5) * size).rotated(ang)
			draw_line(base, top, Color("#5d3a1f"), 7.0 * S)
			var wave := sin(time * 6.0 + center.x * 0.01) * 5.0 * S
			var f1: Vector2 = top
			var f2: Vector2 = top + Vector2(size.x * 1.35, size.y * 0.16 + wave).rotated(ang)
			var f3: Vector2 = top + Vector2(size.x * 0.95, size.y * 0.34).rotated(ang)
			var f4: Vector2 = top + Vector2(0, size.y * 0.42).rotated(ang)
			draw_colored_polygon(PackedVector2Array([f1, f2, f3, f4]), col("accent"))
			draw_circle(top + Vector2(size.x * 0.42, size.y * 0.2).rotated(ang), 7.0 * S, col("accent2"))
			draw_circle(top, 6.0 * S, col("accent2"))
			var glow := 0.5 + 0.3 * sin(time * 4.0)
			draw_arc(center + Vector2(size.x * 0.4, -size.y * 0.2).rotated(ang), size.x * 0.95, 0, TAU, 26, Color(1, 0.3, 0.35, 0.4 * glow), 3.0 * S)

func _draw_catapult(pivot: Vector2, arm_ang: float, sc: float, loaded: bool) -> void:
	# frame, wheels, counterweight
	for wx in [-44.0, 40.0]:
		draw_circle(pivot + Vector2(wx, 46) * S * sc, 21.0 * S * sc, Color("#5d3a1f"))
		draw_circle(pivot + Vector2(wx, 46) * S * sc, 9.0 * S * sc, Color("#c98a4b"))
	rr(Rect2(pivot + Vector2(-62, 14) * S * sc, Vector2(128, 26) * S * sc), Color("#7a4c2a"), 8.0 * S * sc)
	draw_line(pivot + Vector2(-52, 20) * S * sc, pivot + Vector2(0, -34) * S * sc, Color("#96663a"), 13.0 * S * sc)
	draw_line(pivot + Vector2(52, 20) * S * sc, pivot + Vector2(0, -34) * S * sc, Color("#96663a"), 13.0 * S * sc)
	draw_line(pivot + Vector2(-52, 20) * S * sc, pivot + Vector2(52, 20) * S * sc, Color("#8a5a33"), 9.0 * S * sc)
	# throwing arm with spoon
	var dir := Vector2(cos(arm_ang), sin(arm_ang))
	var tip := pivot + Vector2(0, -30) * S * sc + dir * 104.0 * S * sc
	var butt := pivot + Vector2(0, -30) * S * sc - dir * 40.0 * S * sc
	draw_line(butt, tip, Color("#a8743f"), 15.0 * S * sc)
	draw_circle(butt, 17.0 * S * sc, Color("#6e757f"))
	draw_arc(tip, 20.0 * S * sc, arm_ang + PI * 0.15, arm_ang + PI * 1.15, 14, Color("#5d3a1f"), 8.0 * S * sc)
	if loaded:
		draw_circle(tip + Vector2(0, -8) * S * sc, 18.0 * S * sc, Color("#6b6f76"))
		draw_circle(tip + Vector2(-6, -14) * S * sc, 5.5 * S * sc, Color(1, 1, 1, 0.55))
	draw_circle(pivot + Vector2(0, -30) * S * sc, 10.0 * S * sc, Color("#3d434c"))

func game_draw() -> void:
	# sky: sun, clouds, hills, distant castle silhouette
	draw_circle(Vector2(W * 0.34, H * 0.15), 48.0 * S, Color(1, 0.9, 0.4, 0.32))
	draw_circle(Vector2(W * 0.34, H * 0.15), 35.0 * S, Color("#ffe873"))
	var r := RandomNumberGenerator.new()
	r.seed = 77
	for i in 5:
		var cx: float = fmod(r.randf() * W + time * (7.0 + i * 2.0) * S, W + 260.0 * S) - 130.0 * S
		var cy: float = (52.0 + r.randf() * 105.0) * S
		for o in [Vector2(0, 0), Vector2(42, 8), Vector2(-42, 10), Vector2(80, 15), Vector2(-80, 16)]:
			draw_circle(Vector2(cx, cy) + o * S, 23.0 * S, Color(1, 1, 1, 0.75))
	for i in 4:
		var hx := W * (0.08 + 0.3 * float(i))
		draw_circle(Vector2(hx, ground_y() + 60.0 * S), (190.0 + float(i % 2) * 70.0) * S, Color("#8fbf6a", 0.55))
	# ground
	draw_rect(Rect2(0, ground_y(), W, H - ground_y()), Color("#7ab648"))
	draw_rect(Rect2(0, ground_y(), W, 12.0 * S), Color("#93cc5e"))
	for i in 22:
		var gx: float = fmod(float(i) * 83.0 * S, W)
		draw_line(Vector2(gx, ground_y() + 26.0 * S), Vector2(gx + 5.0 * S, ground_y() + 12.0 * S), Color("#5e9638"), 3.0 * S)
	# wind flag on a pole mid-field
	var flag_base := Vector2(W * 0.36, ground_y())
	draw_line(flag_base, flag_base + Vector2(0, -92) * S, Color("#5d3a1f"), 6.0 * S)
	var wdir := 1.0 if wind >= 0.0 else -1.0
	var wlen := clampf(absf(wind) / S, 8.0, 64.0) * S
	var fwave := sin(time * 7.0) * 4.0 * S
	draw_colored_polygon(PackedVector2Array([flag_base + Vector2(0, -92) * S, flag_base + Vector2(wdir * (18.0 * S + wlen), -80.0 * S + fwave), flag_base + Vector2(0, -64) * S]), Color("#4dabf7"))
	# trajectory preview (includes wind)
	if not stone_active and stones_left > 0 and not ended:
		var p := _launch_pos()
		var v := _shot_velocity()
		for i in 46:
			var dt := 0.045
			v.y += 940.0 * S * dt
			v.x += wind * dt
			p += v * dt
			if p.y > ground_y():
				break
			if i % 2 == 0:
				draw_circle(p, (6.5 - float(i) * 0.07) * S, Color(1, 1, 1, 0.9 - float(i) * 0.016))
	# block shadows + blocks
	for b in blocks:
		if bool(b["down"]):
			continue
		var size: Vector2 = b["size"]
		draw_circle(Vector2(Vector2(b["p"]).x, ground_y() - 3.0 * S), size.x * 0.44, Color(0, 0, 0, 0.13))
	for b in blocks:
		if bool(b["down"]):
			continue
		_draw_block_shape(Vector2(b["p"]), Vector2(b["size"]), str(b["type"]), float(b["ang"]))
		if str(b["type"]) == "stone" and int(b["hp"]) >= 2:
			draw_circle(Vector2(b["p"]) + Vector2(14, -14) * S, 5.0 * S, Color("#ffd60a"))
	# spare stones pile + catapult
	for i in mini(stones_left, 6):
		var sp := catapult_pos() + Vector2(-96.0 + float(i % 3) * 34.0, 58.0 - float(i / 3) * 30.0) * S
		draw_circle(sp, 16.0 * S, Color("#6b6f76"))
		draw_circle(sp + Vector2(-5, -5) * S, 5.0 * S, Color(1, 1, 1, 0.5))
	var rest_ang := deg_to_rad(-angle_deg) - 0.55
	var fired_ang := -1.95
	var arm_ang := lerpf(rest_ang, fired_ang, arm_anim * arm_anim)
	_draw_catapult(catapult_pos(), arm_ang, 1.0, not stone_active and stones_left > 0)
	if stone_active:
		draw_circle(stone_pos, 18.0 * S, Color("#6b6f76"))
		draw_circle(stone_pos + Vector2(cos(stone_spin), sin(stone_spin)) * 8.0 * S, 5.0 * S, Color("#4c5057"))
		draw_circle(stone_pos + Vector2(-6, -6) * S, 5.5 * S, Color(1, 1, 1, 0.55))
	# HUD + controls
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	var wind_txt := "CALM"
	if absf(wind) > 12.0 * S:
		wind_txt = ("WIND>>" if wind > 0.0 else "WIND<<") + str(int(absf(wind) / S / 10.0))
	chip(Rect2(W - margin() - 438.0 * S, top_y(), 360.0 * S, 54.0 * S), "BANNERS " + str(banners_down) + "/" + str(banners_total) + " STONES " + str(stones_left) + " " + wind_txt, 22.0)
	var meter := Rect2(W / 2.0 - 130.0 * S, bottom_y() - 56.0 * S, 260.0 * S, 26.0 * S)
	rr(meter, Color(0, 0, 0, 0.35), 13.0 * S)
	rr(Rect2(meter.position, Vector2(meter.size.x * power, meter.size.y)), Color("#ffd60a").lerp(Color("#e63946"), power), 13.0 * S)
	text_center("POWER " + str(int(power * 100.0)) + "%   ANGLE " + str(int(angle_deg)) + "°", Vector2(W / 2.0, meter.position.y - 22.0 * S), 25.0 * S, Color.WHITE, 360.0 * S)
	add_button("ang_dn", Rect2(margin(), bottom_y() - 106.0 * S, 72.0 * S, 62.0 * S), "ANG-", Color(0, 0, 0, 0.4), Color.WHITE, 24.0)
	add_button("ang_up", Rect2(margin() + 82.0 * S, bottom_y() - 106.0 * S, 72.0 * S, 62.0 * S), "ANG+", Color(0, 0, 0, 0.4), Color.WHITE, 24.0)
	add_button("pow_dn", Rect2(margin() + 164.0 * S, bottom_y() - 106.0 * S, 72.0 * S, 62.0 * S), "POW-", Color(0, 0, 0, 0.4), Color.WHITE, 24.0)
	add_button("pow_up", Rect2(margin() + 246.0 * S, bottom_y() - 106.0 * S, 72.0 * S, 62.0 * S), "POW+", Color(0, 0, 0, 0.4), Color.WHITE, 24.0)
	if not stone_active and stones_left > 0 and not ended:
		add_button("fire", Rect2(W - margin() - 230.0 * S, bottom_y() - 116.0 * S, 230.0 * S, 86.0 * S), "LAUNCH!", col("accent"), Color.WHITE, 38.0)
