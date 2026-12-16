extends "res://scripts/framework.gd"
# Mushroom Forest Jump — bounce on mushroom caps, gather spores, reach the elder tree.

var player := Vector2.ZERO
var vel := Vector2.ZERO
var facing: float = 1.0
var on_ground: bool = false
var coyote: float = 0.0
var jump_buffer: float = 0.0
var lives: int = 3
var invuln: float = 0.0
var cam_x: float = 0.0
var world_w: float = 2800.0
var platforms: Array = [] # Rect2 logs / ground
var mushrooms: Array = [] # {p:Vector2 base center, r, power, squash}
var spores: Array = [] # {p, got}
var thorns: Array = [] # Rect2 hazard patches
var fireflies: Array = [] # {p, ph}
var goal_x: float = 2600.0
var checkpoint := Vector2.ZERO
var spores_got: int = 0
var spores_total: int = 0
var bounce_chain: int = 0
var held_left: bool = false
var held_right: bool = false
var held_jump: bool = false
var squash_t: float = 0.0
var run_t: float = 0.0

const PW: float = 34.0
const PH: float = 46.0

func config() -> Dictionary:
	return {
		"title": "Mushroom Forest Jump",
		"tagline": "Boing through the glowing forest to the elder tree!",
		"howto": "Hold ◀ ▶ to run and tap JUMP to hop. Land on a mushroom cap to bounce high — keep JUMP held as you land for an even bigger bounce, and chain caps without touching the ground for combo points!\n\nGather golden spores floating in arcs, mind the purple thorn patches, and reach the great elder tree at the end of each grove. Falling or touching thorns costs a heart.\n\nThree groves to clear, each taller and thornier than the last.",
		"seed": 18686, "sfx_base": 523.0,
		"music_notes": [523.3, 587.3, 659.3, 784.0, 659.3, 587.3, 523.3, 440.0],
		"palette": {"bg_top": Color("#0d2b1d"), "bg_bottom": Color("#1d5c3a"), "accent": Color("#ff5d5d"), "accent2": Color("#ffd166"), "panel": Color("#123524")},
		"over_demo": "The thorns got you in grove 2. Hold JUMP on caps for bigger bounces!",
	}

func _ground_y() -> float:
	return H - 92.0 * S

func _add_plat(x: float, y: float, w: float) -> void:
	platforms.append(Rect2(x * S, y * S, w * S, 26.0 * S))

func _add_shroom(x: float, base_y: float, r: float, power: float) -> void:
	mushrooms.append({"p": Vector2(x * S, base_y * S), "r": r * S, "power": power, "squash": 0.0})

func _spore_arc(cx: float, cy: float, n: int, spread: float, rise: float) -> void:
	for i in n:
		var t: float = float(i) / maxf(1.0, float(n - 1))
		var x: float = cx + (t - 0.5) * spread
		var y: float = cy - sin(t * PI) * rise
		spores.append({"p": Vector2(x * S, y * S), "got": false})

func _build_level() -> void:
	platforms.clear()
	mushrooms.clear()
	spores.clear()
	thorns.clear()
	fireflies.clear()
	var gy: float = _ground_y() / S
	var lv: int = ((level - 1) % 3) + 1
	if lv == 1:
		world_w = 2700.0 * S
		_add_plat(-60, gy, 560)
		_add_plat(640, gy, 420)
		_add_plat(1180, gy - 120, 300)
		_add_plat(1620, gy, 460)
		_add_plat(2200, gy - 110, 280)
		_add_plat(2520, gy, 340)
		_add_shroom(575, gy + 26, 52, 980)
		_add_shroom(1120, gy + 26, 48, 1050)
		_add_shroom(1545, gy + 26, 54, 1120)
		_add_shroom(2135, gy + 26, 50, 1080)
		_add_shroom(2460, gy + 26, 46, 1000)
		_spore_arc(575, gy - 190, 5, 240, 90)
		_spore_arc(1330, gy - 260, 5, 220, 70)
		_spore_arc(1850, gy - 150, 6, 300, 80)
		_spore_arc(2340, gy - 250, 5, 200, 70)
		thorns.append(Rect2(820.0 * S, (gy - 22) * S, 110.0 * S, 22.0 * S))
		thorns.append(Rect2(1900.0 * S, (gy - 22) * S, 120.0 * S, 22.0 * S))
	elif lv == 2:
		world_w = 3200.0 * S
		_add_plat(-60, gy, 460)
		_add_plat(560, gy - 130, 260)
		_add_plat(980, gy - 250, 240)
		_add_plat(1380, gy - 130, 280)
		_add_plat(1820, gy, 420)
		_add_plat(2380, gy - 150, 260)
		_add_plat(2800, gy - 60, 300)
		_add_plat(3060, gy, 320)
		_add_shroom(480, gy + 26, 50, 1150)
		_add_shroom(900, gy - 104, 46, 1080)
		_add_shroom(1300, gy - 224, 48, 1050)
		_add_shroom(1735, gy + 26, 54, 1180)
		_add_shroom(2300, gy + 26, 50, 1220)
		_add_shroom(2715, gy - 34, 46, 1050)
		_spore_arc(480, gy - 260, 5, 220, 90)
		_spore_arc(1100, gy - 400, 5, 200, 70)
		_spore_arc(2030, gy - 170, 6, 300, 90)
		_spore_arc(2510, gy - 320, 5, 200, 70)
		thorns.append(Rect2(1960.0 * S, (gy - 22) * S, 150.0 * S, 22.0 * S))
		thorns.append(Rect2(1450.0 * S, (gy - 152) * S, 100.0 * S, 22.0 * S))
		thorns.append(Rect2(2880.0 * S, (gy - 82) * S, 110.0 * S, 22.0 * S))
	else:
		world_w = 3500.0 * S
		_add_plat(-60, gy, 400)
		_add_plat(500, gy - 110, 220)
		_add_plat(880, gy - 230, 220)
		_add_plat(1260, gy - 340, 240)
		_add_plat(1660, gy - 220, 240)
		_add_plat(2060, gy - 100, 260)
		_add_plat(2480, gy, 380)
		_add_plat(3000, gy - 140, 240)
		_add_plat(3280, gy, 360)
		_add_shroom(420, gy + 26, 48, 1120)
		_add_shroom(800, gy - 84, 46, 1100)
		_add_shroom(1180, gy - 204, 46, 1120)
		_add_shroom(1580, gy - 314, 50, 1000)
		_add_shroom(1980, gy - 74, 48, 1080)
		_add_shroom(2395, gy + 26, 54, 1200)
		_add_shroom(2920, gy + 26, 48, 1220)
		_spore_arc(420, gy - 250, 5, 200, 90)
		_spore_arc(1380, gy - 490, 6, 240, 70)
		_spore_arc(2670, gy - 180, 6, 280, 90)
		_spore_arc(3120, gy - 300, 5, 200, 70)
		thorns.append(Rect2(2560.0 * S, (gy - 22) * S, 160.0 * S, 22.0 * S))
		thorns.append(Rect2(920.0 * S, (gy - 252) * S, 100.0 * S, 22.0 * S))
		thorns.append(Rect2(2100.0 * S, (gy - 122) * S, 110.0 * S, 22.0 * S))
	goal_x = world_w - 150.0 * S
	spores_total = spores.size()
	var fr := RandomNumberGenerator.new()
	fr.seed = 18686 + lv * 77
	for i in 36:
		fireflies.append({"p": Vector2(fr.randf_range(0.0, world_w), fr.randf_range(H * 0.18, gy * S - 30.0 * S)), "ph": fr.randf_range(0.0, TAU)})

func game_start() -> void:
	lives = 3
	invuln = 0.0
	spores_got = 0
	bounce_chain = 0
	held_left = false
	held_right = false
	held_jump = false
	_build_level()
	checkpoint = Vector2(130.0 * S, _ground_y() - 60.0 * S)
	player = checkpoint
	vel = Vector2.ZERO
	cam_x = 0.0
	set_hint("Bounce on caps — hold JUMP as you land to fly higher!")

func _respawn() -> void:
	player = checkpoint
	vel = Vector2.ZERO
	invuln = 1.6
	bounce_chain = 0

func _hurt(why: String) -> void:
	if invuln > 0.0:
		return
	lives -= 1
	add_shake(9.0)
	play_sfx("hit")
	burst(player, Color("#c77dff"), 16, 260.0)
	if lives <= 0:
		finish_game(false, why + " You gathered " + str(spores_got) + " spores in grove " + str(level) + ".")
	else:
		floater(player + Vector2(0, -50.0 * S), "OUCH! ♥ " + str(lives), Color("#ff8fa3"))
		_respawn()

func _btn_rects() -> Dictionary:
	var by: float = bottom_y() - 118.0 * S
	return {
		"left": Rect2(margin(), by, 104.0 * S, 104.0 * S),
		"right": Rect2(margin() + 120.0 * S, by, 104.0 * S, 104.0 * S),
		"jump": Rect2(W - margin() - 124.0 * S, by - 14.0 * S, 124.0 * S, 118.0 * S),
	}

func game_press(pos: Vector2) -> void:
	var b: Dictionary = _btn_rects()
	if Rect2(b["left"]).has_point(pos):
		held_left = true
	elif Rect2(b["right"]).has_point(pos):
		held_right = true
	elif Rect2(b["jump"]).has_point(pos):
		if not held_jump:
			jump_buffer = 0.14
		held_jump = true

func game_drag(pos: Vector2, _rel: Vector2) -> void:
	var b: Dictionary = _btn_rects()
	if pos.x < W * 0.5:
		held_left = Rect2(b["left"]).grow(26.0 * S).has_point(pos)
		held_right = Rect2(b["right"]).grow(26.0 * S).has_point(pos)

func game_release(pos: Vector2) -> void:
	var b: Dictionary = _btn_rects()
	if Rect2(b["left"]).grow(30.0 * S).has_point(pos):
		held_left = false
	elif Rect2(b["right"]).grow(30.0 * S).has_point(pos):
		held_right = false
	elif pos.x > W * 0.5:
		held_jump = false

func game_key(keycode: int, pressed: bool) -> void:
	if pressed and (keycode == KEY_SPACE or keycode == KEY_UP or keycode == KEY_W):
		jump_buffer = 0.14

func _player_rect() -> Rect2:
	return Rect2(player - Vector2(PW, PH) * 0.5 * S, Vector2(PW, PH) * S)

func game_update(delta: float) -> void:
	invuln = maxf(0.0, invuln - delta)
	coyote = maxf(0.0, coyote - delta)
	jump_buffer = maxf(0.0, jump_buffer - delta)
	squash_t = maxf(0.0, squash_t - delta * 5.0)
	var move: float = 0.0
	if held_left or Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		move -= 1.0
	if held_right or Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		move += 1.0
	var jump_held: bool = held_jump or Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_UP)
	if move != 0.0:
		facing = move
		run_t += delta * 11.0
	var accel: float = 2600.0 * S if on_ground else 1700.0 * S
	vel.x = move_toward(vel.x, move * 360.0 * S, accel * delta)
	vel.y += 1650.0 * S * delta
	if vel.y > 1150.0 * S:
		vel.y = 1150.0 * S
	if jump_buffer > 0.0 and (on_ground or coyote > 0.0):
		vel.y = -800.0 * S
		on_ground = false
		coyote = 0.0
		jump_buffer = 0.0
		squash_t = 0.6
		play_sfx("bounce", 1.1)
		burst(player + Vector2(0, PH * 0.5 * S), Color(1, 1, 1, 0.7), 6, 120.0)
	if not jump_held and vel.y < -330.0 * S and bounce_chain == 0:
		vel.y = move_toward(vel.y, -330.0 * S, 2600.0 * S * delta)
	var was_ground: bool = on_ground
	# horizontal move + resolve
	player.x += vel.x * delta
	player.x = clampf(player.x, 30.0 * S, world_w - 30.0 * S)
	for p in platforms:
		var r: Rect2 = p
		if _player_rect().intersects(r):
			if vel.x > 0.0:
				player.x = r.position.x - PW * 0.5 * S
			elif vel.x < 0.0:
				player.x = r.position.x + r.size.x + PW * 0.5 * S
			vel.x = 0.0
	# vertical move + resolve
	player.y += vel.y * delta
	on_ground = false
	for p in platforms:
		var r: Rect2 = p
		if _player_rect().intersects(r):
			if vel.y >= 0.0 and player.y < r.position.y + 20.0 * S:
				player.y = r.position.y - PH * 0.5 * S
				vel.y = 0.0
				on_ground = true
			elif vel.y < 0.0:
				player.y = r.position.y + r.size.y + PH * 0.5 * S
				vel.y = 0.0
	if on_ground:
		coyote = 0.12
		if not was_ground:
			squash_t = 0.8
			if bounce_chain > 0:
				bounce_chain = 0
	# mushroom bounce
	if vel.y > 60.0 * S:
		for m in mushrooms:
			var base: Vector2 = m["p"]
			var cap_c := Vector2(base.x, base.y - float(m["r"]) * 1.05)
			if absf(player.x - cap_c.x) < float(m["r"]) * 0.95 and absf((player.y + PH * 0.5 * S) - cap_c.y) < 34.0 * S:
				var boost: float = 1.38 if jump_held else 1.0
				vel.y = -float(m["power"]) * boost * S
				m["squash"] = 1.0
				bounce_chain += 1
				var pts: int = 10 * bounce_chain
				add_score(pts)
				play_sfx("bounce", 0.9 + 0.12 * float(mini(bounce_chain, 5)))
				burst(cap_c, Color("#ffd166"), 12, 200.0)
				if bounce_chain >= 2:
					floater(player + Vector2(0, -56.0 * S), "CHAIN x" + str(bounce_chain) + " +" + str(pts), col("accent2"))
				break
	for m in mushrooms:
		m["squash"] = maxf(0.0, float(m["squash"]) - delta * 4.0)
	# spores
	for sp in spores:
		if not bool(sp["got"]) and player.distance_to(Vector2(sp["p"])) < 46.0 * S:
			sp["got"] = true
			spores_got += 1
			add_score(25)
			play_sfx("coin", 1.0 + 0.03 * float(spores_got % 8))
			burst(Vector2(sp["p"]), Color("#ffd166"), 10, 170.0)
			floater(Vector2(sp["p"]) + Vector2(0, -26.0 * S), "+25", col("accent2"))
	# thorns
	for t in thorns:
		if _player_rect().intersects(Rect2(t).grow(-8.0 * S)):
			_hurt("The thorn patches pricked you out!")
			return
	# checkpoints at thirds (only on safe ground)
	if on_ground and player.x > world_w * 0.66 and checkpoint.x < world_w * 0.66:
		checkpoint = Vector2(player.x, _ground_y() - 80.0 * S)
		floater(player + Vector2(0, -70.0 * S), "CHECKPOINT", col("accent2"))
		play_sfx("match")
	elif on_ground and player.x > world_w * 0.36 and checkpoint.x < world_w * 0.36:
		checkpoint = Vector2(player.x, _ground_y() - 80.0 * S)
		floater(player + Vector2(0, -70.0 * S), "CHECKPOINT", col("accent2"))
		play_sfx("match")
	# fall
	if player.y > H + 90.0 * S:
		_hurt("You tumbled into the undergrowth!")
		return
	# goal: elder tree
	if player.x > goal_x and on_ground:
		var bonus: int = 200 + lives * 50 + spores_got * 5
		add_score(bonus)
		burst(player + Vector2(0, -80.0 * S), col("accent2"), 30, 340.0)
		if level >= 3:
			finish_game(true, "You reached the elder tree through all 3 groves with " + str(spores_got) + " spores. The forest glows for you!", "Elder Tree Reached!")
		else:
			finish_game(true, "Grove " + str(level) + " cleared! +" + str(bonus) + " bonus. The next grove grows taller...", "Grove Clear!")
		return
	cam_x = clampf(lerpf(cam_x, player.x - W * 0.38, 1.0 - exp(-6.0 * delta)), 0.0, maxf(0.0, world_w - W))

func setup_demo() -> void:
	level = 2
	score = 340
	game_start()
	score = 340
	lives = 5
	invuln = 8.0
	player = Vector2(430.0 * S, _ground_y() - 300.0 * S)
	vel = Vector2(240.0 * S, 260.0 * S)
	bounce_chain = 2
	spores_got = 6
	for i in mini(6, spores.size()):
		spores[i]["got"] = true
	held_right = true
	held_jump = true
	cam_x = clampf(player.x - W * 0.38, 0.0, maxf(0.0, world_w - W))

func draw_emblem(c: Vector2, r: float) -> void:
	_draw_shroom(c + Vector2(-r * 0.35, r * 0.85), r * 0.72, 0.0, Color("#ff5d5d"))
	_draw_shroom(c + Vector2(r * 0.55, r * 0.9), r * 0.45, 0.0, Color("#c77dff"))
	_draw_sprite(c + Vector2(r * 0.28, -r * 0.55), r * 0.42, 1.0, true)
	for i in 5:
		var a: float = float(i) * 1.35
		var p: Vector2 = c + Vector2(cos(a) * r * 0.85, sin(a) * r * 0.8 - r * 0.15)
		draw_circle(p, r * 0.09, Color(1, 0.85, 0.35, 0.35))
		draw_circle(p, r * 0.045, Color("#ffe9a3"))

func _draw_shroom(base: Vector2, r: float, squash: float, cap: Color) -> void:
	var sy: float = 1.0 - squash * 0.35
	var sx: float = 1.0 + squash * 0.3
	# stem
	var stem := PackedVector2Array([
		base + Vector2(-r * 0.34, 0), base + Vector2(-r * 0.24, -r * 0.95 * sy),
		base + Vector2(r * 0.24, -r * 0.95 * sy), base + Vector2(r * 0.34, 0)])
	draw_colored_polygon(stem, Color("#f3e5cf"))
	draw_circle(base + Vector2(0, -r * 0.45 * sy), r * 0.1, Color("#e3cfa8"))
	# cap (half-disc)
	var cap_c := base + Vector2(0, -r * 0.95 * sy)
	var pts := PackedVector2Array()
	for i in 17:
		var a: float = PI + float(i) / 16.0 * PI
		pts.append(cap_c + Vector2(cos(a) * r * sx, sin(a) * r * 0.78 * sy))
	pts.append(cap_c + Vector2(r * sx, r * 0.08))
	pts.append(cap_c + Vector2(-r * sx, r * 0.08))
	draw_colored_polygon(pts, cap)
	draw_circle(cap_c + Vector2(-r * 0.45 * sx, -r * 0.38 * sy), r * 0.16, Color(1, 1, 1, 0.9))
	draw_circle(cap_c + Vector2(r * 0.3 * sx, -r * 0.55 * sy), r * 0.13, Color(1, 1, 1, 0.9))
	draw_circle(cap_c + Vector2(r * 0.62 * sx, -r * 0.2 * sy), r * 0.1, Color(1, 1, 1, 0.85))
	draw_circle(cap_c + Vector2(-r * 0.05, -r * 0.25 * sy), r * 0.09, Color(1, 1, 1, 0.8))

func _draw_sprite(p: Vector2, r: float, face: float, airborne: bool) -> void:
	var stretch: float = 1.0 + clampf(-vel.y / 2400.0, -0.18, 0.22) - squash_t * 0.16
	var bw: float = r * (2.0 - stretch) * 0.92
	var bh: float = r * stretch
	draw_circle(p + Vector2(0, bh * 0.92), bw * 0.8, Color(0, 0, 0, 0.2))
	# leaf cape
	var cape := PackedVector2Array([
		p + Vector2(-face * bw * 0.5, -bh * 0.3), p + Vector2(-face * bw * 1.25, bh * 0.45),
		p + Vector2(-face * bw * 0.35, bh * 0.75)])
	draw_colored_polygon(cape, Color("#2ec4b6"))
	# body
	draw_circle(p + Vector2(0, bh * 0.25), bw * 0.72, Color("#43aa8b"))
	rr(Rect2(p + Vector2(-bw * 0.62, bh * 0.05), Vector2(bw * 1.24, bh * 0.85)), Color("#43aa8b"), bw * 0.5)
	# head
	draw_circle(p + Vector2(0, -bh * 0.55), bw * 0.66, Color("#ffe0bd"))
	# acorn cap hat
	var hat := PackedVector2Array()
	for i in 13:
		var a: float = PI + float(i) / 12.0 * PI
		hat.append(p + Vector2(cos(a) * bw * 0.72, -bh * 0.62 + sin(a) * bw * 0.55))
	draw_colored_polygon(hat, Color("#b5651d"))
	draw_line(p + Vector2(0, -bh * 1.18), p + Vector2(face * bw * 0.2, -bh * 1.38), Color("#7a4a12"), r * 0.1)
	# eyes + smile
	draw_circle(p + Vector2(face * bw * 0.22, -bh * 0.55), bw * 0.1, Color("#263238"))
	draw_circle(p + Vector2(face * bw * 0.55, -bh * 0.55), bw * 0.1, Color("#263238"))
	draw_arc(p + Vector2(face * bw * 0.38, -bh * 0.38), bw * 0.18, 0.15 * PI, 0.85 * PI, 12, Color("#8a5a2b"), r * 0.07)
	draw_circle(p + Vector2(face * bw * 0.62, -bh * 0.36), bw * 0.13, Color(1, 0.6, 0.6, 0.55))
	# legs
	var leg_swing: float = sin(run_t) * bw * 0.4 if not airborne else bw * 0.3
	draw_line(p + Vector2(-bw * 0.3, bh * 0.85), p + Vector2(-bw * 0.3 + leg_swing, bh * 1.25), Color("#2b6a4f"), r * 0.22)
	draw_line(p + Vector2(bw * 0.3, bh * 0.85), p + Vector2(bw * 0.3 - leg_swing, bh * 1.25), Color("#2b6a4f"), r * 0.22)

func game_draw() -> void:
	var gy: float = _ground_y()
	# parallax tree silhouettes
	var pr := RandomNumberGenerator.new()
	pr.seed = 4242
	for i in 14:
		var tx: float = fmod(float(i) * 340.0 * S - cam_x * 0.35, W + 300.0 * S) - 150.0 * S
		var th: float = (240.0 + pr.randf() * 160.0) * S
		draw_rect(Rect2(tx - 14.0 * S, gy - th, 28.0 * S, th), Color(0, 0, 0, 0.22))
		draw_circle(Vector2(tx, gy - th), 86.0 * S, Color(0, 0, 0, 0.2))
		draw_circle(Vector2(tx - 60.0 * S, gy - th + 44.0 * S), 58.0 * S, Color(0, 0, 0, 0.18))
		draw_circle(Vector2(tx + 60.0 * S, gy - th + 44.0 * S), 58.0 * S, Color(0, 0, 0, 0.18))
	# moon
	draw_circle(Vector2(W - 170.0 * S, 120.0 * S), 44.0 * S, Color(1, 0.95, 0.8, 0.9))
	draw_circle(Vector2(W - 152.0 * S, 108.0 * S), 38.0 * S, col("bg_top"))
	var off := Vector2(-cam_x, 0)
	# elder tree goal
	var tree_p := Vector2(goal_x + 60.0 * S, gy) + off
	draw_rect(Rect2(tree_p + Vector2(-34, -330) * S, Vector2(68, 330) * S), Color("#6d4c2f"))
	draw_rect(Rect2(tree_p + Vector2(-34, -330) * S, Vector2(18, 330) * S), Color("#7d5a38"))
	for k in 5:
		var a: float = float(k) / 5.0 * TAU + sin(time * 0.7) * 0.03
		draw_circle(tree_p + Vector2(cos(a) * 95.0, -380.0 + sin(a) * 55.0) * S, 88.0 * S, Color("#2f9e5f"))
	draw_circle(tree_p + Vector2(0, -395) * S, 100.0 * S, Color("#37b56b"))
	for k in 9:
		var a2: float = float(k) * 2.4
		var lp: Vector2 = tree_p + Vector2(cos(a2) * 110.0, -385.0 + sin(a2) * 70.0) * S
		var tw: float = 0.5 + 0.5 * sin(time * 3.0 + float(k) * 1.7)
		draw_circle(lp, (5.0 + tw * 4.0) * S, Color(1, 0.85, 0.35, 0.5 + tw * 0.5))
	# door glow + sign
	rr(Rect2(tree_p + Vector2(-26, -92) * S, Vector2(52, 92) * S), Color("#ffd166"), 24.0 * S)
	rr(Rect2(tree_p + Vector2(-19, -85) * S, Vector2(38, 85) * S), Color("#fff3c4"), 18.0 * S)
	text_center("ELDER TREE", tree_p + Vector2(0, -120) * S, 24.0 * S, Color.WHITE, 260.0 * S)
	# platforms (mossy logs)
	for p in platforms:
		var r: Rect2 = p
		var dr := Rect2(r.position + off, r.size)
		if dr.position.x + dr.size.x < -40.0 or dr.position.x > W + 40.0:
			continue
		rr(Rect2(dr.position + Vector2(0, 8.0 * S), dr.size + Vector2(0, 60.0 * S)), Color("#4a3421"), 12.0 * S)
		rr(dr, Color("#6d4c2f"), 12.0 * S)
		rr(Rect2(dr.position, Vector2(dr.size.x, 13.0 * S)), Color("#3fae62"), 7.0 * S)
		var gx: float = dr.position.x + 26.0 * S
		while gx < dr.position.x + dr.size.x - 16.0 * S:
			draw_line(Vector2(gx, dr.position.y + 2.0 * S), Vector2(gx - 5.0 * S, dr.position.y - 12.0 * S), Color("#57cc7a"), 3.5 * S)
			draw_line(Vector2(gx + 8.0 * S, dr.position.y + 2.0 * S), Vector2(gx + 13.0 * S, dr.position.y - 10.0 * S), Color("#57cc7a"), 3.5 * S)
			gx += 74.0 * S
	# thorns
	for t in thorns:
		var r2: Rect2 = t
		var base_y: float = r2.position.y + r2.size.y
		var tx2: float = r2.position.x + off.x
		while tx2 < r2.position.x + off.x + r2.size.x:
			var spike := PackedVector2Array([
				Vector2(tx2, base_y), Vector2(tx2 + 13.0 * S, base_y - 34.0 * S), Vector2(tx2 + 26.0 * S, base_y)])
			draw_colored_polygon(spike, Color("#7b2d8b"))
			draw_line(Vector2(tx2 + 13.0 * S, base_y - 34.0 * S), Vector2(tx2 + 13.0 * S, base_y - 6.0 * S), Color("#c77dff"), 3.0 * S)
			tx2 += 26.0 * S
	# mushrooms
	var cap_cols: Array = [Color("#ff5d5d"), Color("#c77dff"), Color("#ff9f1c"), Color("#2ec4b6")]
	for i in mushrooms.size():
		var m: Dictionary = mushrooms[i]
		var base: Vector2 = Vector2(m["p"]) + off
		if base.x < -140.0 * S or base.x > W + 140.0 * S:
			continue
		var bob: float = sin(time * 2.2 + float(i) * 1.9) * 2.0 * S
		_draw_shroom(base + Vector2(0, bob), float(m["r"]), float(m["squash"]), cap_cols[i % cap_cols.size()])
	# spores
	for sp in spores:
		if bool(sp["got"]):
			continue
		var p2: Vector2 = Vector2(sp["p"]) + off + Vector2(0, sin(time * 3.0 + Vector2(sp["p"]).x * 0.02) * 5.0 * S)
		if p2.x < -50.0 or p2.x > W + 50.0:
			continue
		draw_circle(p2, 17.0 * S, Color(1, 0.82, 0.3, 0.3))
		draw_circle(p2, 10.0 * S, Color("#ffd166"))
		draw_circle(p2 + Vector2(-3, -3) * S, 4.0 * S, Color.WHITE)
	# fireflies
	for f in fireflies:
		var fp: Vector2 = Vector2(f["p"]) + off + Vector2(sin(time * 0.9 + float(f["ph"])) * 26.0 * S, cos(time * 1.3 + float(f["ph"])) * 16.0 * S)
		if fp.x < -30.0 or fp.x > W + 30.0:
			continue
		var tw2: float = 0.5 + 0.5 * sin(time * 2.6 + float(f["ph"]) * 3.0)
		draw_circle(fp, (4.0 + tw2 * 5.0) * S, Color(1, 0.9, 0.45, 0.25 + tw2 * 0.45))
		draw_circle(fp, 3.0 * S, Color("#fff7c0"))
	# player
	if invuln <= 0.0 or fmod(time * 9.0, 1.0) < 0.65:
		_draw_sprite(player + off, 27.0 * S, facing, not on_ground)
	# progress bar
	var prog: float = clampf(player.x / goal_x, 0.0, 1.0)
	rr(Rect2(W / 2.0 - 170.0 * S, top_y() + 64.0 * S, 340.0 * S, 14.0 * S), Color(0, 0, 0, 0.45), 7.0 * S)
	rr(Rect2(W / 2.0 - 170.0 * S, top_y() + 64.0 * S, 340.0 * S * prog, 14.0 * S), col("accent2"), 7.0 * S)
	draw_circle(Vector2(W / 2.0 + 170.0 * S, top_y() + 71.0 * S), 11.0 * S, Color("#37b56b"))
	hud("SCORE  " + str(score), "GROVE  " + str(level) + "/3")
	var hearts: String = ""
	for i in maxi(lives, 0):
		hearts += "♥ "
	chip(Rect2(margin(), top_y() + 66.0 * S, 300.0 * S, 48.0 * S), hearts + " SPORES " + str(spores_got) + "/" + str(spores_total), 23.0)
	_draw_controls()

func _draw_controls() -> void:
	var b: Dictionary = _btn_rects()
	var specs: Array = [["left", "◀", held_left], ["right", "▶", held_right], ["jump", "JUMP", held_jump]]
	for sp in specs:
		var r: Rect2 = b[sp[0]]
		var on: bool = bool(sp[2])
		draw_circle(r.get_center(), r.size.x * 0.5, Color(col("accent"), 0.75) if on else Color(0, 0, 0, 0.38))
		draw_arc(r.get_center(), r.size.x * 0.5, 0, TAU, 40, Color(1, 1, 1, 0.55), 3.0 * S)
		text_center(str(sp[1]), r.get_center(), (26.0 if sp[0] == "jump" else 40.0) * S, Color.WHITE, r.size.x)
