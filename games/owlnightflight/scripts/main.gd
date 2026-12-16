extends "res://scripts/framework.gd"
# Owl Night Flight — hold to flap-climb, release to glide, gather stars under the moon.

var oy: float = 340.0
var vy: float = 0.0
var holding: bool = false
var key_holding: bool = false
var distance: float = 0.0
var quota_m: float = 380.0
var stars: int = 0
var moths: int = 0
var hearts: int = 3
var invuln: float = 0.0
var ents: Array = [] # {p,kind,phase,hp}
var spawn_t: float = 0.0
var gust_t: float = 8.0
var gust_state: int = 0 # 0 calm, 1 warning, 2 gusting
var gust_dir: float = 1.0
var dash_t: float = 0.0
var dash_cd: float = 0.0
var wing_phase: float = 0.0
var scroll: float = 0.0

func config() -> Dictionary:
	return {
		"title": "Owl Night Flight",
		"tagline": "Glide the moonlit forest and gather the stars!",
		"howto": "Press and hold anywhere (or hold SPACE) to flap and climb. Release to glide and dive. Smooth and gentle wins the night.\n\nCollect stars and glowing moon moths, and fly the full distance to reach the roost tree. Branches and bats cost a heart — three hearts per flight.\n\nWatch for wind gusts: leaves swirl and a warning shows before the gust pushes you up or down. Tap DASH for a fast, safe burst through trouble.",
		"seed": 8818, "sfx_base": 440.0,
		"music_notes": [440.0, 523.3, 659.3, 587.3, 523.3, 392.0],
		"palette": {"bg_top": Color("#0a1030"), "bg_bottom": Color("#26356e"), "accent": Color("#ffb703"), "accent2": Color("#ffe27a"), "panel": Color("#141c42")},
		"over_demo": "The owl fluttered down into the ferns.",
	}

func owl_pos() -> Vector2:
	return Vector2(W * 0.24, oy)

func game_start() -> void:
	oy = H * 0.46
	vy = 0.0
	holding = false
	key_holding = false
	distance = 0.0
	quota_m = 340.0 + level * 70.0
	stars = 0
	moths = 0
	hearts = 3
	invuln = 0.0
	ents.clear()
	spawn_t = 0.8
	gust_t = rng.randf_range(7.0, 10.0)
	gust_state = 0
	dash_t = 0.0
	dash_cd = 0.0
	scroll = 0.0
	set_hint("Hold to flap — release to glide!")

func _spawn() -> void:
	var roll := rng.randf()
	var top_lim := top_y() + 150.0 * S
	var bot_lim := H - 170.0 * S
	if roll < 0.42:
		# arc of stars
		var cy := rng.randf_range(top_lim + 60.0 * S, bot_lim - 60.0 * S)
		for i in 5:
			ents.append({"p": Vector2(W + 70.0 * S + i * 64.0 * S, cy + sin(float(i) * 0.9) * 46.0 * S),
				"kind": "star", "phase": rng.randf() * TAU})
	elif roll < 0.58:
		ents.append({"p": Vector2(W + 80.0 * S, rng.randf_range(top_lim, bot_lim)),
			"kind": "moth", "phase": rng.randf() * TAU})
	elif roll < 0.82:
		var from_top := rng.randf() < 0.5
		var reach := rng.randf_range(150.0, 250.0) * S + level * 6.0 * S
		ents.append({"p": Vector2(W + 110.0 * S, top_lim - 60.0 * S + reach if from_top else bot_lim + 70.0 * S - reach),
			"kind": "branch_top" if from_top else "branch_bot", "phase": rng.randf() * TAU, "reach": reach})
	else:
		ents.append({"p": Vector2(W + 90.0 * S, rng.randf_range(top_lim + 40.0 * S, bot_lim - 40.0 * S)),
			"kind": "bat", "phase": rng.randf() * TAU})

func _hurt(at: Vector2, what: String) -> void:
	if invuln > 0.0 or dash_t > 0.0:
		return
	hearts -= 1
	invuln = 1.6
	vy = -260.0 * S
	add_shake(11.0)
	play_sfx("hit", 0.85)
	burst(at, Color("#c9b8ff"), 20, 300.0)
	floater(at + Vector2(0, -64) * S, what + " -1 ♥", Color("#ff8a8a"))

func game_update(delta: float) -> void:
	var flap := holding or key_holding
	wing_phase += delta * (16.0 if flap else 5.0)
	if flap:
		vy -= 1500.0 * S * delta
	else:
		vy += 1050.0 * S * delta
	# wind gusts
	gust_t -= delta
	if gust_state == 0 and gust_t <= 0.0:
		gust_state = 1
		gust_t = 1.3
		gust_dir = 1.0 if rng.randf() < 0.5 else -1.0
		play_sfx("splash", 0.6)
	elif gust_state == 1 and gust_t <= 0.0:
		gust_state = 2
		gust_t = 2.6
	elif gust_state == 2:
		vy += gust_dir * 620.0 * S * delta
		if rng.randf() < 0.5:
			burst(Vector2(W * rng.randf_range(0.5, 1.0), oy + rng.randf_range(-160.0, 160.0) * S),
				Color(0.65, 0.95, 0.7, 0.9), 2, 160.0)
		if gust_t <= 0.0:
			gust_state = 0
			gust_t = rng.randf_range(7.5, 11.0) - minf(2.5, level * 0.3)
	vy = clampf(vy, -430.0 * S, 520.0 * S)
	oy += vy * delta
	var min_y := top_y() + 128.0 * S
	var max_y := H - 132.0 * S
	if oy < min_y:
		oy = min_y
		vy = maxf(vy, 0.0)
	if oy > max_y:
		oy = max_y
		vy = minf(vy, 0.0)
	dash_t = maxf(0.0, dash_t - delta)
	dash_cd = maxf(0.0, dash_cd - delta)
	invuln = maxf(0.0, invuln - delta)
	var speed := (265.0 + level * 16.0 + distance * 0.05) * S
	if dash_t > 0.0:
		speed *= 1.9
		if rng.randf() < 0.8:
			burst(owl_pos() + Vector2(-46, rng.randf_range(-18, 18)) * S, Color(1, 1, 1, 0.8), 2, 120.0)
	scroll += speed * delta
	distance += speed * delta / (46.0 * S)
	spawn_t -= delta
	if spawn_t <= 0.0:
		spawn_t = maxf(0.85, 1.55 - level * 0.07) * rng.randf_range(0.8, 1.25)
		_spawn()
	var op := owl_pos()
	var dead: Array = []
	for e in ents:
		var p: Vector2 = e["p"]
		p.x -= speed * delta
		var kind := str(e["kind"])
		if kind == "bat":
			p.y += sin(time * 3.4 + float(e["phase"])) * 130.0 * S * delta
			p.x -= 55.0 * S * delta
		elif kind == "moth":
			p.y += sin(time * 4.2 + float(e["phase"])) * 60.0 * S * delta
		e["p"] = p
		if p.x < -180.0 * S:
			dead.append(e)
			continue
		var d := p.distance_to(op)
		if kind == "star" and d < 62.0 * S:
			dead.append(e)
			stars += 1
			add_score(60)
			play_sfx("coin", 1.15)
			burst(p, col("accent2"), 12, 220.0)
			floater(p + Vector2(0, -40) * S, "+60", col("accent2"))
		elif kind == "moth" and d < 66.0 * S:
			dead.append(e)
			moths += 1
			add_score(140)
			play_sfx("match", 1.25)
			burst(p, Color("#b8ffd8"), 18, 260.0)
			floater(p + Vector2(0, -44) * S, "Moon moth +140", Color("#b8ffd8"))
		elif kind == "bat" and d < 58.0 * S:
			_hurt(p, "Bat!")
			if invuln > 0.0:
				dead.append(e)
		elif kind.begins_with("branch"):
			# branch is a vertical trunk from the edge to p.y; test segment distance
			var edge_y := top_y() + 60.0 * S if kind == "branch_top" else H - 60.0 * S
			var seg_a := Vector2(p.x, edge_y)
			var seg_b := Vector2(p.x, p.y)
			var closest := Geometry2D.get_closest_point_to_segment(op, seg_a, seg_b)
			if op.distance_to(closest) < 52.0 * S:
				_hurt(closest, "Branch!")
	for e in dead:
		ents.erase(e)
	if hearts <= 0:
		finish_game(false, "The owl glided home early after " + str(int(distance)) + "m with " + str(stars) + " stars and " + str(moths) + " moths.")
		return
	if distance >= quota_m:
		var bonus := hearts * 120 + moths * 40
		add_score(bonus)
		finish_game(true, "Roost tree reached! " + str(stars) + " stars, " + str(moths) + " moon moths, " + str(hearts) + " hearts left. Bonus +" + str(bonus) + ".")

func game_press(_p: Vector2) -> void:
	holding = true

func game_release(_p: Vector2) -> void:
	holding = false

func game_key(k: int, pressed: bool) -> void:
	if k == KEY_SPACE or k == KEY_UP or k == KEY_W:
		key_holding = pressed
	if pressed and (k == KEY_X or k == KEY_SHIFT):
		_dash()

func _dash() -> void:
	if dash_cd <= 0.0:
		dash_t = 0.85
		dash_cd = 5.0
		vy = minf(vy, -60.0 * S)
		play_sfx("shoot", 0.7)
		floater(owl_pos() + Vector2(30, -70) * S, "DASH!", col("accent2"))

func game_button(id: String) -> bool:
	if id == "dash":
		_dash()
		return true
	return false

func setup_demo() -> void:
	score = 1240
	stars = 14
	moths = 3
	distance = quota_m * 0.55
	oy = H * 0.30
	vy = -260.0 * S
	holding = false
	ents = [
		{"p": Vector2(W * 0.52, H * 0.40), "kind": "star", "phase": 0.5},
		{"p": Vector2(W * 0.60, H * 0.34), "kind": "star", "phase": 1.4},
		{"p": Vector2(W * 0.68, H * 0.36), "kind": "star", "phase": 2.2},
		{"p": Vector2(W * 0.82, H * 0.52), "kind": "moth", "phase": 0.9},
		{"p": Vector2(W * 0.66, H * 0.72), "kind": "bat", "phase": 2.0},
		{"p": Vector2(W * 0.90, top_y() + 210.0 * S), "kind": "branch_top", "phase": 0.0, "reach": 190.0 * S},
		{"p": Vector2(W * 0.60, H - 210.0 * S), "kind": "branch_bot", "phase": 0.0, "reach": 170.0 * S},
	]

func _draw_star(c: Vector2, s: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + i * PI / 5.0
		var rad := s if i % 2 == 0 else s * 0.45
		pts.append(c + Vector2(cos(a), sin(a)) * rad)
	draw_circle(c, s * 1.25, Color(color, 0.20))
	draw_colored_polygon(pts, color)
	draw_circle(c, s * 0.22, Color.WHITE)

func _draw_heart(c: Vector2, s: float, filled: bool) -> void:
	var colr := Color("#ff4757") if filled else Color(1, 1, 1, 0.28)
	draw_circle(c + Vector2(-s * 0.38, -s * 0.18), s * 0.42, colr)
	draw_circle(c + Vector2(s * 0.38, -s * 0.18), s * 0.42, colr)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.74, -s * 0.02), c + Vector2(s * 0.74, -s * 0.02), c + Vector2(0, s * 0.85)]), colr)

func _draw_owl(c: Vector2, s: float) -> void:
	var tilt := clampf(vy / (520.0 * S), -0.5, 0.65) * 0.55
	var dirv := Vector2(cos(tilt), sin(tilt))
	var side := Vector2(-dirv.y, dirv.x)
	var blink := invuln > 0.0 and int(time * 10.0) % 2 == 0
	var body_col := Color(0.62, 0.48, 0.36, 0.45) if blink else Color("#8a6844")
	var wing_col := Color(0.45, 0.33, 0.24, 0.45) if blink else Color("#6e5133")
	var flap := sin(wing_phase) * 0.85
	# far wing
	var fw := c - side * s * 0.25
	draw_colored_polygon(PackedVector2Array([
		fw, fw - dirv * s * 0.95 - side * s * (0.75 + flap * 0.55),
		fw - dirv * s * 0.35 - side * s * 0.30]), wing_col.darkened(0.18))
	# tail feathers
	for i in 3:
		var off := (float(i) - 1.0) * 0.22
		draw_colored_polygon(PackedVector2Array([
			c - dirv * s * 0.72 + side * s * off,
			c - dirv * s * 1.28 + side * s * (off * 1.7),
			c - dirv * s * 0.72 + side * s * (off + 0.20)]), wing_col)
	# body + belly
	draw_circle(c, s * 0.78, body_col)
	draw_circle(c + dirv * s * 0.18 + side * s * 0.16, s * 0.52, Color("#e8d5b5"))
	for i in 4:
		draw_arc(c + dirv * s * (0.02 + i * 0.16) + side * s * 0.22, s * 0.20, 0.3, 2.6, 10, Color("#b08d5f"), s * 0.055)
	# near wing (big, sweeping)
	var nw := c + side * s * 0.10
	var tip := nw - dirv * s * 1.05 - side * s * (0.95 + flap * 0.70)
	draw_colored_polygon(PackedVector2Array([
		nw + dirv * s * 0.38, tip, nw - dirv * s * 0.62 + side * s * 0.18]), wing_col)
	for i in 3:
		var f := float(i) / 3.0
		draw_line(nw.lerp(tip, 0.25 + f * 0.2), tip + dirv * s * f * 0.35, wing_col.darkened(0.25), s * 0.06)
	# head with ear tufts + face discs
	var head := c + dirv * s * 0.72 - side * s * 0.22
	for fx in [-0.42, 0.42]:
		draw_colored_polygon(PackedVector2Array([
			head + side * s * fx - dirv * s * 0.1,
			head + side * s * (fx * 1.25) - side * s * 0.62,
			head + dirv * s * 0.30 + side * s * fx * 0.4]), body_col)
	draw_circle(head, s * 0.56, body_col)
	for ex in [-0.24, 0.24]:
		var eye: Vector2 = head + dirv * s * 0.20 + side * s * ex
		draw_circle(eye, s * 0.27, Color("#f2e3c6"))
		draw_circle(eye + dirv * s * 0.05, s * 0.16, Color("#ffb703"))
		draw_circle(eye + dirv * s * 0.07, s * 0.09, Color("#1a1208"))
		draw_circle(eye + dirv * s * 0.10 - side * s * 0.05, s * 0.035, Color.WHITE)
	draw_colored_polygon(PackedVector2Array([
		head + dirv * s * 0.38 - side * s * 0.12,
		head + dirv * s * 0.38 + side * s * 0.12,
		head + dirv * s * 0.62]), Color("#ff8a3d"))
	# talons tucked
	for fx in [-0.2, 0.25]:
		draw_arc(c + dirv * s * fx + side * s * 0.72, s * 0.13, 0.2, 2.8, 8, Color("#ffb703"), s * 0.06)

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#141c42"))
	draw_circle(c + Vector2(r * 0.52, -r * 0.52), r * 0.34, Color("#ffeeb0"))
	draw_circle(c + Vector2(r * 0.40, -r * 0.60), r * 0.30, Color("#141c42"))
	for o in [Vector2(-0.78, -0.62), Vector2(-0.35, -0.85), Vector2(0.75, 0.05), Vector2(-0.88, 0.15)]:
		_draw_star(c + o * r, r * 0.13, col("accent2"))
	# pine silhouettes
	for i in 5:
		var bx := c.x + (float(i) - 2.0) * r * 0.44
		var bh := r * (0.55 + 0.14 * float(i % 2))
		draw_colored_polygon(PackedVector2Array([Vector2(bx - r * 0.20, c.y + r * 0.95), Vector2(bx, c.y + r * 0.95 - bh), Vector2(bx + r * 0.20, c.y + r * 0.95)]), Color("#0d2b26"))
	vy = -160.0
	_draw_owl(c + Vector2(-r * 0.08, r * 0.05), r * 0.52)

func game_draw() -> void:
	# moon + glow
	var moon := Vector2(W * 0.84, top_y() + 118.0 * S)
	draw_circle(moon, 86.0 * S, Color(1.0, 0.95, 0.75, 0.14))
	draw_circle(moon, 56.0 * S, Color("#ffeeb0"))
	draw_circle(moon + Vector2(-18, -10) * S, 11.0 * S, Color("#ecd28e"))
	draw_circle(moon + Vector2(14, 16) * S, 8.0 * S, Color("#ecd28e"))
	draw_circle(moon + Vector2(22, -20) * S, 6.0 * S, Color("#ecd28e"))
	# parallax hill + pine layers
	for layer in 2:
		var base_y := H - (86.0 + layer * 52.0) * S
		var off := fmod(scroll * (0.18 + layer * 0.22), 340.0 * S)
		var hill_col := Color("#1c2a5e") if layer == 0 else Color("#12224a")
		var pts := PackedVector2Array([Vector2(-40, H + 10)])
		for i in 9:
			var hx := -40.0 + i * (W + 80.0) / 8.0
			pts.append(Vector2(hx, base_y - (sin(float(i) * 1.7 + layer * 2.0) * 0.5 + 0.5) * 90.0 * S))
		pts.append(Vector2(W + 40, H + 10))
		draw_colored_polygon(pts, hill_col)
		var pine_col := Color("#0f3329") if layer == 1 else Color("#16324a")
		for i in 7:
			var bx := fmod(float(i) * 340.0 * S - off + 340.0 * S, W + 340.0 * S) - 120.0 * S
			var bh := (120.0 + layer * 46.0 + float((i * 37) % 50)) * S
			draw_rect(Rect2(bx - 6.0 * S, base_y - bh * 0.25, 12.0 * S, bh * 0.3), Color("#2a1c10"))
			for tier in 3:
				var tw := (64.0 - tier * 15.0 + layer * 8.0) * S
				var ty := base_y - bh * (0.22 + tier * 0.26)
				draw_colored_polygon(PackedVector2Array([
					Vector2(bx - tw, ty), Vector2(bx, ty - bh * 0.42), Vector2(bx + tw, ty)]), pine_col)
	# fireflies
	var ff := RandomNumberGenerator.new()
	ff.seed = 4242
	for i in 16:
		var fx := fmod(ff.randf() * W - scroll * 0.35, W)
		if fx < 0.0:
			fx += W
		var fy := H * 0.35 + ff.randf() * H * 0.5 + sin(time * 1.8 + i * 2.1) * 12.0 * S
		draw_circle(Vector2(fx, fy), 3.5 * S, Color(0.75, 1.0, 0.6, 0.35 + 0.3 * sin(time * 2.6 + i)))
	hud("SCORE  " + str(score), "★ " + str(stars) + "   " + str(int(distance)) + "m")
	for i in 3:
		_draw_heart(Vector2(W - margin() - 150.0 * S + i * 42.0 * S, top_y() + 27.0 * S), 17.0 * S, i < hearts)
	# progress to roost
	var pb := Rect2(margin(), top_y() + 68.0 * S, W - 2.0 * margin(), 26.0 * S)
	rr(pb, Color(0, 0, 0, 0.42), 13.0 * S)
	var frac := clampf(distance / quota_m, 0.0, 1.0)
	rr(Rect2(pb.position + Vector2(3, 3) * S, Vector2((pb.size.x - 6.0 * S) * frac, pb.size.y - 6.0 * S)), col("accent"), 10.0 * S)
	text_center("ROOST  " + str(int(distance)) + " / " + str(int(quota_m)) + "m", pb.get_center(), 20.0 * S, Color.WHITE, pb.size.x)
	_draw_star(Vector2(pb.position.x + pb.size.x * frac, pb.get_center().y), 15.0 * S, col("accent2"))
	if gust_state > 0:
		var warn := "⚠ WIND GUST " + ("↓ DOWN" if gust_dir > 0.0 else "↑ UP") + (" COMING…" if gust_state == 1 else "!")
		chip(Rect2(W * 0.5 - 170.0 * S, top_y() + 104.0 * S, 340.0 * S, 48.0 * S), warn, 25.0)
	# entities
	for e in ents:
		var p: Vector2 = e["p"]
		var kind := str(e["kind"])
		if kind == "star":
			var tw := 1.0 + sin(time * 5.0 + float(e["phase"])) * 0.16
			_draw_star(p, 24.0 * S * tw, col("accent2"))
		elif kind == "moth":
			var flap := sin(time * 18.0 + float(e["phase"])) * 0.7
			draw_circle(p, 34.0 * S, Color(0.72, 1.0, 0.85, 0.22))
			for fx in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([
					p, p + Vector2(fx * 38.0 * S, (-24.0 - flap * 16.0) * S),
					p + Vector2(fx * 30.0 * S, 14.0 * S)]), Color("#d8ffe9"))
				draw_circle(p + Vector2(fx * 24.0 * S, -8.0 * S), 6.0 * S, Color("#7fd8a8"))
			draw_circle(p, 11.0 * S, Color("#eafff2"))
			draw_line(p + Vector2(-6, -10) * S, p + Vector2(-16, -26) * S, Color.WHITE, 3.0 * S)
			draw_line(p + Vector2(6, -10) * S, p + Vector2(16, -26) * S, Color.WHITE, 3.0 * S)
		elif kind == "bat":
			var bflap := sin(time * 14.0 + float(e["phase"])) * 20.0 * S
			for fx in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([
					p, p + Vector2(fx * 52.0 * S, -18.0 * S - bflap),
					p + Vector2(fx * 40.0 * S, 8.0 * S), p + Vector2(fx * 20.0 * S, -2.0 * S)]), Color("#3a2a5e"))
			draw_circle(p, 19.0 * S, Color("#4a3673"))
			for fx in [-0.4, 0.4]:
				draw_colored_polygon(PackedVector2Array([
					p + Vector2(fx * 22.0 * S - 6.0 * S, -14.0 * S),
					p + Vector2(fx * 22.0 * S, -34.0 * S),
					p + Vector2(fx * 22.0 * S + 6.0 * S, -14.0 * S)]), Color("#4a3673"))
				draw_circle(p + Vector2(fx * 18.0 * S, -4.0 * S), 4.5 * S, Color("#ff5a5a"))
			draw_colored_polygon(PackedVector2Array([p + Vector2(-6, 8) * S, p + Vector2(0, 8) * S, p + Vector2(-3, 16) * S]), Color.WHITE)
			draw_colored_polygon(PackedVector2Array([p + Vector2(6, 8) * S, p + Vector2(0, 8) * S, p + Vector2(3, 16) * S]), Color.WHITE)
		else:
			var edge_y := top_y() + 60.0 * S if kind == "branch_top" else H - 60.0 * S
			var dir_y := 1.0 if kind == "branch_top" else -1.0
			draw_line(Vector2(p.x, edge_y), p, Color("#4a3220"), 34.0 * S)
			draw_line(Vector2(p.x - 7.0 * S, edge_y), p + Vector2(-7, 0) * S, Color("#63452a"), 12.0 * S)
			var br := RandomNumberGenerator.new()
			br.seed = int(absf(p.x) + float(e["phase"]) * 100.0)
			for i in 5:
				var t := 0.25 + i * 0.17
				var bp2 := Vector2(p.x, lerpf(edge_y, p.y, t))
				var sgn := 1.0 if i % 2 == 0 else -1.0
				var tip := bp2 + Vector2(sgn * br.randf_range(52.0, 92.0) * S, dir_y * br.randf_range(18.0, 46.0) * S)
				draw_line(bp2, tip, Color("#4a3220"), 13.0 * S)
				for j in 4:
					draw_circle(tip + Vector2(br.randf_range(-24.0, 24.0), br.randf_range(-18.0, 18.0)) * S,
						br.randf_range(15.0, 25.0) * S, Color("#1d5c3f"))
			for j in 5:
				draw_circle(p + Vector2(br.randf_range(-30.0, 30.0), br.randf_range(-16.0, 16.0)) * S,
					br.randf_range(17.0, 27.0) * S, Color("#23704c"))
	_draw_owl(owl_pos(), 52.0 * S)
	var dash_label := "DASH ▶" if dash_cd <= 0.0 else "DASH " + str(int(ceil(dash_cd))) + "s"
	add_button("dash", Rect2(W - margin() - 220.0 * S, bottom_y() - 176.0 * S, 220.0 * S, 72.0 * S),
		dash_label, col("accent") if dash_cd <= 0.0 else Color(1, 1, 1, 0.22), Color.WHITE, 30.0)
	text_center("Hold anywhere to flap", Vector2(margin() + 150.0 * S, bottom_y() - 140.0 * S), 24.0 * S, Color(1, 1, 1, 0.75), 320.0 * S)
