extends "res://scripts/framework.gd"
# Underwater Pearl Diver — buoyancy swim, currents, oxygen, pearls, treasure wreck.

var player := Vector2.ZERO
var vel := Vector2.ZERO
var facing: float = 1.0
var lives: int = 3
var invuln: float = 0.0
var cam_x: float = 0.0
var world_w: float = 3200.0
var rocks: Array = [] # Rect2 solid rock shelves / seabed blocks
var currents: Array = [] # {rect, dir, speed}
var pockets: Array = [] # {p, r} air pockets (refill oxygen)
var pearls: Array = [] # {p, got, open}
var jellies: Array = [] # {p, ph, amp}
var goal_x: float = 3000.0
var checkpoint := Vector2.ZERO
var pearls_got: int = 0
var pearls_total: int = 0
var oxygen: float = 100.0
var held_left: bool = false
var held_right: bool = false
var held_swim: bool = false
var held_down: bool = false
var kick_t: float = 0.0
var bubble_t: float = 0.0

const PW: float = 52.0
const PH: float = 34.0

func config() -> Dictionary:
	return {
		"title": "Underwater Pearl Diver",
		"tagline": "Swim the currents, mind your air, grab the pearls!",
		"howto": "Hold ◀ ▶ to swim sideways and HOLD SWIM to kick upward — let go and you gently sink. Tap ▼ to dive faster. Blue current streams push you sideways: ride the helpful ones, fight the rest!\n\nYour oxygen drains as you swim. Refill it in the shimmering air pockets and bubble vents. Pearls hide in shells that open as you near. Dodge the jellyfish and reach the treasure wreck. Three dives, deeper and darker each time.",
		"seed": 19090, "sfx_base": 440.0,
		"music_notes": [440.0, 523.3, 659.3, 523.3, 587.3, 440.0, 392.0, 440.0],
		"palette": {"bg_top": Color("#0b4f6c"), "bg_bottom": Color("#062a3d"), "accent": Color("#ffb703"), "accent2": Color("#8ecae6"), "panel": Color("#083a52")},
		"over_demo": "Out of air on dive 2! Top up at every air pocket you pass.",
	}

func _seabed_y() -> float:
	return H - 84.0 * S

func _rock(x: float, y: float, w: float, h: float) -> void:
	rocks.append(Rect2(x * S, y * S, w * S, h * S))

func _current(x: float, y: float, w: float, h: float, dir: float, speed: float) -> void:
	currents.append({"rect": Rect2(x * S, y * S, w * S, h * S), "dir": dir, "speed": speed})

func _pocket(x: float, y: float, r: float) -> void:
	pockets.append({"p": Vector2(x * S, y * S), "r": r * S})

func _pearl(x: float, y: float) -> void:
	pearls.append({"p": Vector2(x * S, y * S), "got": false, "open": 0.0})

func _jelly(x: float, y: float, amp: float) -> void:
	jellies.append({"p": Vector2(x * S, y * S), "ph": rng.randf_range(0.0, TAU), "amp": amp * S})

func _build_level() -> void:
	rocks.clear()
	currents.clear()
	pockets.clear()
	pearls.clear()
	jellies.clear()
	var sb: float = _seabed_y() / S
	var lv: int = ((level - 1) % 3) + 1
	# seabed segments with gaps (deeper trenches) per level
	if lv == 1:
		world_w = 3000.0 * S
		_rock(-60, sb, 900, 140)
		_rock(980, sb + 30, 700, 140)
		_rock(1820, sb, 700, 140)
		_rock(2640, sb, 520, 140)
		_rock(620, sb - 190, 240, 44)
		_rock(1420, sb - 240, 260, 44)
		_rock(2180, sb - 190, 240, 44)
		_current(840, 300, 420, 200, 1.0, 240.0)
		_current(1900, 260, 420, 190, -1.0, 210.0)
		_pocket(420, 250, 74)
		_pocket(1250, 230, 74)
		_pocket(2050, 240, 74)
		_pocket(2620, 250, 74)
		_pearl(740, sb - 240)
		_pearl(1080, sb - 60)
		_pearl(1550, sb - 290)
		_pearl(2300, sb - 240)
		_pearl(2520, sb - 60)
		_jelly(1050, 380, 55)
		_jelly(1750, 340, 65)
		_jelly(2400, 390, 55)
	elif lv == 2:
		world_w = 3400.0 * S
		_rock(-60, sb, 760, 140)
		_rock(860, sb + 36, 620, 140)
		_rock(1640, sb, 620, 140)
		_rock(2420, sb + 36, 520, 140)
		_rock(3080, sb, 480, 140)
		_rock(520, sb - 210, 220, 44)
		_rock(1240, sb - 260, 240, 44)
		_rock(1980, sb - 210, 220, 44)
		_rock(2680, sb - 250, 240, 44)
		_current(700, 280, 460, 200, 1.0, 290.0)
		_current(1560, 240, 460, 190, -1.0, 260.0)
		_current(2380, 300, 440, 190, 1.0, 300.0)
		_pocket(380, 240, 72)
		_pocket(1120, 220, 72)
		_pocket(1900, 230, 72)
		_pocket(2620, 220, 72)
		_pocket(3160, 250, 72)
		_pearl(630, sb - 260)
		_pearl(980, sb - 40)
		_pearl(1360, sb - 310)
		_pearl(2090, sb - 260)
		_pearl(2800, sb - 300)
		_pearl(3000, sb - 50)
		_jelly(900, 360, 65)
		_jelly(1500, 330, 75)
		_jelly(2220, 380, 65)
		_jelly(2880, 350, 70)
	else:
		world_w = 3700.0 * S
		_rock(-60, sb, 680, 140)
		_rock(780, sb + 40, 560, 140)
		_rock(1500, sb, 560, 140)
		_rock(2220, sb + 40, 520, 140)
		_rock(2900, sb, 520, 140)
		_rock(3540, sb, 420, 140)
		_rock(460, sb - 220, 210, 44)
		_rock(1120, sb - 270, 230, 44)
		_rock(1820, sb - 220, 210, 44)
		_rock(2500, sb - 270, 230, 44)
		_rock(3160, sb - 220, 210, 44)
		_current(620, 270, 480, 200, 1.0, 330.0)
		_current(1420, 230, 480, 190, -1.0, 300.0)
		_current(2180, 290, 460, 190, 1.0, 340.0)
		_current(2920, 240, 420, 180, -1.0, 280.0)
		_pocket(340, 235, 70)
		_pocket(1010, 215, 70)
		_pocket(1720, 225, 70)
		_pocket(2420, 215, 70)
		_pocket(3100, 230, 70)
		_pearl(565, sb - 270)
		_pearl(900, sb - 30)
		_pearl(1235, sb - 320)
		_pearl(1925, sb - 270)
		_pearl(2615, sb - 320)
		_pearl(3265, sb - 270)
		_jelly(820, 350, 70)
		_jelly(1380, 320, 80)
		_jelly(2080, 370, 70)
		_jelly(2780, 340, 80)
		_jelly(3380, 380, 65)
	goal_x = world_w - 200.0 * S
	pearls_total = pearls.size()

func game_start() -> void:
	lives = 3
	invuln = 0.0
	pearls_got = 0
	oxygen = 100.0
	held_left = false
	held_right = false
	held_swim = false
	held_down = false
	_build_level()
	checkpoint = Vector2(150.0 * S, 300.0 * S)
	player = checkpoint
	vel = Vector2.ZERO
	cam_x = 0.0
	set_hint("Hold SWIM to rise • Refill air in the shimmering pockets!")

func _respawn() -> void:
	player = checkpoint
	vel = Vector2.ZERO
	oxygen = 100.0
	invuln = 1.8

func _hurt(why: String) -> void:
	if invuln > 0.0:
		return
	lives -= 1
	add_shake(8.0)
	play_sfx("splash")
	burst(player, Color(0.75, 0.92, 1.0, 0.9), 20, 240.0)
	if lives <= 0:
		finish_game(false, why + " You gathered " + str(pearls_got) + " pearls on dive " + str(level) + ".")
	else:
		floater(player + Vector2(0, -56.0 * S), "OUCH! ♥ " + str(lives), Color("#ff8fa3"))
		_respawn()

func _btn_rects() -> Dictionary:
	var by: float = bottom_y() - 118.0 * S
	return {
		"left": Rect2(margin(), by, 104.0 * S, 104.0 * S),
		"right": Rect2(margin() + 120.0 * S, by, 104.0 * S, 104.0 * S),
		"down": Rect2(W - margin() - 252.0 * S, by, 112.0 * S, 104.0 * S),
		"swim": Rect2(W - margin() - 124.0 * S, by - 14.0 * S, 124.0 * S, 118.0 * S),
	}

func game_press(pos: Vector2) -> void:
	var b: Dictionary = _btn_rects()
	if Rect2(b["left"]).has_point(pos):
		held_left = true
	elif Rect2(b["right"]).has_point(pos):
		held_right = true
	elif Rect2(b["down"]).has_point(pos):
		held_down = true
	elif Rect2(b["swim"]).has_point(pos):
		held_swim = true

func game_drag(pos: Vector2, _rel: Vector2) -> void:
	var b: Dictionary = _btn_rects()
	if pos.x < W * 0.42 and pos.y > bottom_y() - 170.0 * S:
		held_left = Rect2(b["left"]).grow(26.0 * S).has_point(pos)
		held_right = Rect2(b["right"]).grow(26.0 * S).has_point(pos)

func game_release(pos: Vector2) -> void:
	var b: Dictionary = _btn_rects()
	if Rect2(b["left"]).grow(30.0 * S).has_point(pos):
		held_left = false
	elif Rect2(b["right"]).grow(30.0 * S).has_point(pos):
		held_right = false
	elif Rect2(b["down"]).grow(30.0 * S).has_point(pos):
		held_down = false
	elif pos.x > W * 0.5:
		held_swim = false

func _player_rect() -> Rect2:
	return Rect2(player - Vector2(PW, PH) * 0.5 * S, Vector2(PW, PH) * S)

func game_update(delta: float) -> void:
	invuln = maxf(0.0, invuln - delta)
	kick_t += delta * (9.0 if held_swim else 5.0)
	bubble_t += delta
	var move: float = 0.0
	if held_left or Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		move -= 1.0
	if held_right or Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		move += 1.0
	var swim_up: bool = held_swim or Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W)
	var dive: bool = held_down or Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S)
	if move != 0.0:
		facing = move
	# currents
	var push: float = 0.0
	for c in currents:
		if Rect2(c["rect"]).has_point(player):
			push += float(c["dir"]) * float(c["speed"]) * S
			if rng.randf() < delta * 8.0:
				burst(player + Vector2(-float(c["dir"]) * 40.0 * S, rng.randf_range(-30.0, 30.0) * S), Color(0.7, 0.9, 1.0, 0.6), 1, 70.0)
	# horizontal swim + drag
	vel.x = move_toward(vel.x, move * 330.0 * S + push, 1500.0 * S * delta)
	# buoyancy: gentle sink, strong kick up, fast dive
	var target_vy: float = 95.0 * S
	if swim_up:
		target_vy = -300.0 * S
	elif dive:
		target_vy = 320.0 * S
	vel.y = move_toward(vel.y, target_vy, 1250.0 * S * delta)
	player.x += vel.x * delta
	player.y += vel.y * delta
	player.x = clampf(player.x, 40.0 * S, world_w - 40.0 * S)
	player.y = clampf(player.y, 120.0 * S, H - 40.0 * S)
	# rock collision (push out along smallest overlap)
	for p in rocks:
		var r: Rect2 = p
		if _player_rect().intersects(r):
			var overlap_top: float = (player.y + PH * 0.5 * S) - r.position.y
			var overlap_bot: float = (r.position.y + r.size.y) - (player.y - PH * 0.5 * S)
			var overlap_left: float = (player.x + PW * 0.5 * S) - r.position.x
			var overlap_right: float = (r.position.x + r.size.x) - (player.x - PW * 0.5 * S)
			var m: float = minf(minf(overlap_top, overlap_bot), minf(overlap_left, overlap_right))
			if m == overlap_top:
				player.y = r.position.y - PH * 0.5 * S
				vel.y = minf(vel.y, 0.0)
			elif m == overlap_bot:
				player.y = r.position.y + r.size.y + PH * 0.5 * S
				vel.y = maxf(vel.y, 0.0)
			elif m == overlap_left:
				player.x = r.position.x - PW * 0.5 * S
				vel.x = minf(vel.x, 0.0)
			else:
				player.x = r.position.x + r.size.x + PW * 0.5 * S
				vel.x = maxf(vel.x, 0.0)
	# oxygen
	var in_pocket: bool = false
	for pk in pockets:
		if player.distance_to(Vector2(pk["p"])) < float(pk["r"]):
			in_pocket = true
	if in_pocket:
		if oxygen < 99.0:
			play_sfx("splash", 1.4)
		oxygen = minf(100.0, oxygen + 55.0 * delta)
		if rng.randf() < delta * 10.0:
			burst(player + Vector2(rng.randf_range(-30.0, 30.0) * S, -26.0 * S), Color(0.85, 0.96, 1.0, 0.8), 2, 90.0)
	else:
		oxygen -= delta * (2.6 + float(level) * 0.55)
		if oxygen < 28.0 and fmod(time, 1.0) < delta:
			play_sfx("click", 1.6)
	if oxygen <= 0.0:
		oxygen = 0.0
		_hurt("You ran out of air!")
		return
	# breathing bubbles
	if bubble_t > 0.7:
		bubble_t = 0.0
		burst(player + Vector2(facing * 30.0 * S, -14.0 * S), Color(0.85, 0.96, 1.0, 0.7), 2, 55.0)
	# pearls in shells
	for pr in pearls:
		var pp: Vector2 = pr["p"]
		var near: float = player.distance_to(pp)
		pr["open"] = clampf(float(pr["open"]) + (delta * 2.2 if near < 190.0 * S else -delta * 1.4), 0.0, 1.0)
		if not bool(pr["got"]) and near < 58.0 * S:
			pr["got"] = true
			pearls_got += 1
			add_score(70)
			play_sfx("coin", 0.95)
			burst(pp, Color(1, 0.95, 0.9, 0.95), 16, 200.0)
			floater(pp + Vector2(0, -40.0 * S), "PEARL +70", Color.WHITE)
	# jellyfish
	for j in jellies:
		var jp: Vector2 = Vector2(j["p"]) + Vector2(sin(time * 0.7 + float(j["ph"])) * 34.0 * S, sin(time * 1.25 + float(j["ph"])) * float(j["amp"]))
		if player.distance_to(jp) < 56.0 * S:
			_hurt("Stung by a jellyfish!")
			return
	# checkpoints near air pockets
	if in_pocket:
		if player.x > world_w * 0.62 and checkpoint.x < world_w * 0.62:
			checkpoint = player
			floater(player + Vector2(0, -64.0 * S), "CHECKPOINT", col("accent2"))
		elif player.x > world_w * 0.34 and checkpoint.x < world_w * 0.34:
			checkpoint = player
			floater(player + Vector2(0, -64.0 * S), "CHECKPOINT", col("accent2"))
	# treasure wreck goal
	if player.x > goal_x:
		var bonus: int = 200 + lives * 50 + pearls_got * 10 + int(oxygen)
		add_score(bonus)
		burst(player + Vector2(0, -70.0 * S), col("accent"), 32, 340.0)
		if level >= 3:
			finish_game(true, "You reached the treasure wreck on all 3 dives with " + str(pearls_got) + " pearls. Riches from the deep!", "Treasure Found!")
		else:
			finish_game(true, "Dive " + str(level) + " complete! +" + str(bonus) + " bonus (air to spare!). Deeper next...", "Wreck Reached!")
		return
	cam_x = clampf(lerpf(cam_x, player.x - W * 0.38, 1.0 - exp(-6.0 * delta)), 0.0, maxf(0.0, world_w - W))

func setup_demo() -> void:
	level = 2
	game_start()
	score = 490
	lives = 5
	invuln = 8.0
	# mid-swim in a helpful current, near an opening shell
	player = Vector2(1010.0 * S, 360.0 * S)
	vel = Vector2(330.0 * S, -120.0 * S)
	held_right = true
	held_swim = true
	oxygen = 72.0
	pearls_got = 3
	for i in mini(3, pearls.size()):
		pearls[i]["got"] = true
	if pearls.size() > 3:
		pearls[3]["open"] = 0.8
	cam_x = clampf(player.x - W * 0.38, 0.0, maxf(0.0, world_w - W))

func draw_emblem(c: Vector2, r: float) -> void:
	# water disc + light rays
	draw_circle(c, r * 1.02, Color("#0e6a94"))
	for i in 3:
		var rx: float = c.x - r * 0.6 + float(i) * r * 0.55
		draw_colored_polygon(PackedVector2Array([
			Vector2(rx, c.y - r * 1.0), Vector2(rx + r * 0.3, c.y - r * 1.0),
			Vector2(rx + r * 0.55, c.y + r * 0.9), Vector2(rx + r * 0.1, c.y + r * 0.9)]), Color(1, 1, 1, 0.1))
	_draw_diver(c + Vector2(-r * 0.12, -r * 0.25), r * 0.58, 1.0)
	_draw_shell(c + Vector2(r * 0.45, r * 0.72), r * 0.42, 1.0, false)
	for i in 6:
		var bp: Vector2 = c + Vector2(r * (0.35 + 0.09 * float(i % 3)), -r * (0.15 + 0.16 * float(i)))
		draw_arc(bp, r * (0.05 + 0.012 * float(i)), 0, TAU, 16, Color(1, 1, 1, 0.75), r * 0.025)
	# seabed + coral
	draw_rect(Rect2(c + Vector2(-r * 1.02, r * 0.82), Vector2(r * 2.04, r * 0.22)), Color("#d9b878"))
	_draw_coral(c + Vector2(-r * 0.78, r * 0.85), r * 0.34, Color("#ff7b9c"))

func _draw_coral(base: Vector2, r: float, colr: Color) -> void:
	for i in 5:
		var a: float = -PI / 2.0 + (float(i) - 2.0) * 0.42
		var tip: Vector2 = base + Vector2(cos(a), sin(a)) * r * (0.75 + 0.12 * float(i % 3))
		draw_line(base, tip, colr, r * 0.2)
		draw_circle(tip, r * 0.14, colr.lightened(0.25))
		var mid: Vector2 = base.lerp(tip, 0.55)
		draw_line(mid, mid + Vector2(cos(a + 0.7), sin(a + 0.7)) * r * 0.34, colr, r * 0.13)

func _draw_shell(p: Vector2, r: float, open_amt: float, got: bool) -> void:
	# bottom shell
	var bot := PackedVector2Array()
	for i in 15:
		var a: float = float(i) / 14.0 * PI
		bot.append(p + Vector2(cos(a) * r, sin(a) * r * 0.55))
	draw_colored_polygon(bot, Color("#e8a2bf"))
	# top shell rotated open around hinge at left
	var hinge: Vector2 = p + Vector2(-r, 0)
	var top := PackedVector2Array()
	var open_a: float = -open_amt * 0.85
	for i in 15:
		var a2: float = PI + float(i) / 14.0 * PI
		var local := Vector2(cos(a2) * r + r, sin(a2) * r * 0.62)
		top.append(hinge + local.rotated(open_a))
	draw_colored_polygon(top, Color("#f4c2d8"))
	for i in 5:
		var a3: float = PI + (float(i) + 0.5) / 5.0 * PI
		var local2 := Vector2(cos(a3) * r + r, sin(a3) * r * 0.62)
		draw_line(hinge, hinge + local2.rotated(open_a), Color("#d97ba6"), r * 0.06)
	# pearl
	if not got and open_amt > 0.25:
		var pp: Vector2 = p + Vector2(0, -r * 0.18)
		draw_circle(pp, r * 0.42, Color(1, 0.97, 0.92, 0.35))
		draw_circle(pp, r * 0.3, Color("#fffaf0"))
		draw_circle(pp + Vector2(-r * 0.1, -r * 0.1), r * 0.1, Color.WHITE)
		draw_arc(pp, r * 0.3, 0.3, 2.4, 18, Color("#f2c9d8"), r * 0.07)

func _draw_jelly(p: Vector2, r: float, ph: float) -> void:
	var pulse: float = 1.0 + 0.1 * sin(time * 3.4 + ph)
	draw_circle(p, r * 1.25, Color(1, 0.55, 0.85, 0.16))
	var dome := PackedVector2Array()
	for i in 17:
		var a: float = PI + float(i) / 16.0 * PI
		dome.append(p + Vector2(cos(a) * r * pulse, sin(a) * r * 0.85 / pulse))
	dome.append(p + Vector2(r * pulse, r * 0.12))
	dome.append(p + Vector2(-r * pulse, r * 0.12))
	draw_colored_polygon(dome, Color(1, 0.55, 0.85, 0.82))
	draw_circle(p + Vector2(-r * 0.3, -r * 0.42), r * 0.2, Color(1, 1, 1, 0.5))
	draw_circle(p + Vector2(-r * 0.24, -r * 0.1), r * 0.09, Color("#5b2144"))
	draw_circle(p + Vector2(r * 0.24, -r * 0.1), r * 0.09, Color("#5b2144"))
	# tentacles
	for i in 5:
		var tx: float = p.x + (float(i) - 2.0) * r * 0.36
		var prev := Vector2(tx, p.y + r * 0.1)
		for k in 4:
			var nxt: Vector2 = prev + Vector2(sin(time * 4.2 + ph + float(i) * 1.3 + float(k) * 1.1) * r * 0.16, r * 0.34)
			draw_line(prev, nxt, Color(1, 0.65, 0.9, 0.8), r * 0.11)
			prev = nxt

func _draw_diver(p: Vector2, r: float, face: float) -> void:
	var tilt: float = clampf(vel.y / 900.0, -0.4, 0.4) * face
	var body_dir := Vector2(face, tilt).normalized()
	var side := Vector2(-body_dir.y, body_dir.x)
	# tank
	var tank_c: Vector2 = p - side * r * 0.42 - body_dir * r * 0.1
	draw_line(tank_c - body_dir * r * 0.55, tank_c + body_dir * r * 0.55, Color("#cfd8dc"), r * 0.42)
	draw_line(tank_c - body_dir * r * 0.55, tank_c + body_dir * r * 0.55, Color("#ffb703"), r * 0.2)
	# legs + fins (kicking)
	var kick: float = sin(kick_t) * r * 0.4
	for sgn in [-1.0, 1.0]:
		var hip: Vector2 = p - body_dir * r * 0.75 + side * sgn * r * 0.22
		var foot: Vector2 = hip - body_dir * r * 0.95 + side * (sgn * r * 0.3 + kick * sgn)
		draw_line(hip, foot, Color("#14476b"), r * 0.3)
		var fin := PackedVector2Array([
			foot, foot - body_dir * r * 0.62 + side * (sgn * r * 0.34 + kick * sgn),
			foot - body_dir * r * 0.5 - side * sgn * r * 0.1])
		draw_colored_polygon(fin, Color("#ffb703"))
	# body (wetsuit)
	draw_line(p - body_dir * r * 0.85, p + body_dir * r * 0.75, Color("#1b6ca8"), r * 0.78)
	draw_line(p - body_dir * r * 0.2, p + body_dir * r * 0.75, Color("#2196c9"), r * 0.55)
	# arm reaching forward
	var shoulder: Vector2 = p + body_dir * r * 0.55 + side * r * 0.3
	var hand: Vector2 = shoulder + body_dir * r * 0.85 + side * sin(kick_t * 0.8) * r * 0.25
	draw_line(shoulder, hand, Color("#1b6ca8"), r * 0.26)
	draw_circle(hand, r * 0.17, Color("#ffe0bd"))
	# head + mask + snorkel
	var head: Vector2 = p + body_dir * r * 1.15
	draw_circle(head, r * 0.46, Color("#ffe0bd"))
	var hair := PackedVector2Array()
	for i in 11:
		var a: float = PI * 0.7 + float(i) / 10.0 * PI * 0.9
		hair.append(head + Vector2(cos(a), sin(a)) * r * 0.48)
	draw_colored_polygon(hair, Color("#5d3a1a"))
	rr(Rect2(head + body_dir * r * 0.12 - Vector2(r * 0.34, r * 0.24), Vector2(r * 0.68, r * 0.48)), Color("#8ecae6"), r * 0.2, Color("#ffb703"), 3)
	draw_circle(head + body_dir * r * 0.3, r * 0.1, Color("#10222e"))

func game_draw() -> void:
	var off := Vector2(-cam_x, 0)
	# light rays + distant reef silhouettes
	for i in 6:
		var rx: float = fmod(float(i) * 360.0 * S - cam_x * 0.2, W + 420.0 * S) - 210.0 * S
		draw_colored_polygon(PackedVector2Array([
			Vector2(rx, 0), Vector2(rx + 90.0 * S, 0), Vector2(rx + 210.0 * S, H), Vector2(rx + 60.0 * S, H)]), Color(1, 1, 1, 0.05))
	var pr := RandomNumberGenerator.new()
	pr.seed = 555
	for i in 8:
		var bx: float = fmod(float(i) * 420.0 * S - cam_x * 0.35, W + 460.0 * S) - 230.0 * S
		draw_circle(Vector2(bx, H - 60.0 * S), (90.0 + pr.randf() * 70.0) * S, Color(0, 0, 0, 0.16))
	# surface shimmer
	for i in 22:
		var sx: float = fmod(float(i) * 130.0 * S - cam_x * 0.6 + time * 26.0 * S, W + 160.0 * S) - 80.0 * S
		draw_line(Vector2(sx, 96.0 * S), Vector2(sx + 54.0 * S, 96.0 * S), Color(1, 1, 1, 0.35), 4.0 * S)
	# currents (streaming chevrons)
	for c in currents:
		var r: Rect2 = c["rect"]
		var dr := Rect2(r.position + off, r.size)
		if dr.position.x + dr.size.x < -40.0 or dr.position.x > W + 40.0:
			continue
		rr(dr, Color(0.45, 0.8, 1.0, 0.1), 26.0 * S)
		var dir: float = float(c["dir"])
		for row in 3:
			var yy: float = dr.position.y + dr.size.y * (0.25 + 0.25 * float(row))
			var phase: float = fmod(time * float(c["speed"]) * dir + float(row) * 60.0 * S, 120.0 * S)
			var bx2: float = dr.position.x + 30.0 * S + phase
			while bx2 < dr.position.x + dr.size.x - 16.0 * S:
				if bx2 > dr.position.x + 12.0 * S:
					draw_polyline(PackedVector2Array([
						Vector2(bx2 - dir * 13.0 * S, yy - 13.0 * S),
						Vector2(bx2 + dir * 10.0 * S, yy),
						Vector2(bx2 - dir * 13.0 * S, yy + 13.0 * S)]), Color(0.75, 0.93, 1.0, 0.65), 5.0 * S)
				bx2 += 120.0 * S
	# air pockets
	for pk in pockets:
		var pp: Vector2 = Vector2(pk["p"]) + off
		var rad: float = float(pk["r"])
		if pp.x < -160.0 or pp.x > W + 160.0:
			continue
		var wob: float = 1.0 + 0.04 * sin(time * 2.6 + pp.x * 0.02)
		draw_circle(pp, rad * wob, Color(0.8, 0.95, 1.0, 0.16))
		draw_arc(pp, rad * wob, 0, TAU, 40, Color(0.85, 0.97, 1.0, 0.55), 3.5 * S)
		draw_arc(pp, rad * 0.72 * wob, time * 0.7, time * 0.7 + 4.2, 32, Color(1, 1, 1, 0.4), 3.0 * S)
		for k in 5:
			var ba: float = float(k) * 1.7 + time * 1.3
			var bp: Vector2 = pp + Vector2(cos(ba) * rad * 0.55, fmod(time * 46.0 * S + float(k) * 37.0 * S, rad * 1.5) - rad * 0.75)
			draw_arc(bp, (5.0 + float(k % 3) * 2.5) * S, 0, TAU, 14, Color(1, 1, 1, 0.7), 2.5 * S)
		text_center("AIR", pp + Vector2(0, -rad - 16.0 * S), 22.0 * S, Color(0.85, 0.97, 1.0, 0.9), 120.0 * S)
	# treasure wreck goal
	var wreck := Vector2(goal_x + 90.0 * S, _seabed_y()) + off
	draw_colored_polygon(PackedVector2Array([
		wreck + Vector2(-130, 0) * S, wreck + Vector2(130, 0) * S,
		wreck + Vector2(88, -86) * S, wreck + Vector2(-96, -86) * S]), Color("#6d4c2f"))
	draw_colored_polygon(PackedVector2Array([
		wreck + Vector2(-96, -86) * S, wreck + Vector2(88, -86) * S,
		wreck + Vector2(70, -112) * S, wreck + Vector2(-80, -112) * S]), Color("#7d5a38"))
	draw_line(wreck + Vector2(-20, -112) * S, wreck + Vector2(-44, -300) * S, Color("#5d4a36"), 13.0 * S)
	draw_line(wreck + Vector2(-44, -300) * S, wreck + Vector2(46, -252) * S, Color("#5d4a36"), 9.0 * S)
	var sail := PackedVector2Array([
		wreck + Vector2(-40, -292) * S, wreck + Vector2(40, -248) * S,
		wreck + Vector2(6, -196) * S, wreck + Vector2(-34, -216) * S])
	draw_colored_polygon(sail, Color(0.92, 0.88, 0.78, 0.85))
	for i in 3:
		draw_circle(wreck + Vector2(-58.0 + float(i) * 58.0, -52) * S, 17.0 * S, Color("#2e2118"))
		draw_arc(wreck + Vector2(-58.0 + float(i) * 58.0, -52) * S, 17.0 * S, 0, TAU, 22, Color("#ffb703"), 4.0 * S)
	# treasure chest spilling gold
	var chest: Vector2 = wreck + Vector2(96, -6) * S
	rr(Rect2(chest + Vector2(-44, -44) * S, Vector2(88, 44) * S), Color("#8a5a2b"), 9.0 * S, Color("#ffb703"), 3)
	rr(Rect2(chest + Vector2(-44, -66) * S, Vector2(88, 28) * S), Color("#a06a33"), 12.0 * S, Color("#ffb703"), 3)
	for k in 7:
		var gp: Vector2 = chest + Vector2(-34.0 + float(k) * 12.0, -70.0 - float(k % 3) * 7.0) * S
		draw_circle(gp, 8.0 * S, Color("#ffd60a"))
	draw_circle(chest + Vector2(0, -34) * S, 10.0 * S, Color("#ffd60a"))
	text_center("TREASURE WRECK", wreck + Vector2(0, -336) * S, 26.0 * S, Color("#ffe9a3"), 360.0 * S)
	# rocks / seabed with coral + seaweed
	for i in rocks.size():
		var r2: Rect2 = rocks[i]
		var dr2 := Rect2(r2.position + off, r2.size)
		if dr2.position.x + dr2.size.x < -40.0 or dr2.position.x > W + 40.0:
			continue
		var is_shelf: bool = r2.size.y < 80.0 * S
		rr(dr2, Color("#5d6d7e") if is_shelf else Color("#c9a86a"), 16.0 * S)
		rr(Rect2(dr2.position, Vector2(dr2.size.x, 15.0 * S)), Color("#7d93a8") if is_shelf else Color("#e3c98f"), 8.0 * S)
		var gx: float = dr2.position.x + 44.0 * S
		var idx: int = 0
		while gx < dr2.position.x + dr2.size.x - 30.0 * S:
			if idx % 3 == 0:
				_draw_coral(Vector2(gx, dr2.position.y + 4.0 * S), 30.0 * S, [Color("#ff7b9c"), Color("#ffa26b"), Color("#c77dff")][(i + idx) % 3])
			elif idx % 3 == 1:
				for blade in 3:
					var sway: float = sin(time * 1.8 + gx * 0.02 + float(blade)) * 10.0 * S
					draw_line(Vector2(gx + float(blade) * 9.0 * S, dr2.position.y + 4.0 * S),
						Vector2(gx + float(blade) * 9.0 * S + sway, dr2.position.y - 52.0 * S), Color("#2e9e6b"), 6.0 * S)
			else:
				draw_circle(Vector2(gx, dr2.position.y - 6.0 * S), 11.0 * S, Color("#ff9f68"))
				for leg in 5:
					var la: float = float(leg) / 5.0 * TAU
					draw_line(Vector2(gx, dr2.position.y - 6.0 * S),
						Vector2(gx + cos(la) * 20.0 * S, dr2.position.y - 6.0 * S + absf(sin(la)) * 12.0 * S), Color("#ff9f68"), 6.0 * S)
			gx += 128.0 * S
			idx += 1
	# pearl shells
	for prl in pearls:
		var pp2: Vector2 = Vector2(prl["p"]) + off
		if pp2.x < -90.0 or pp2.x > W + 90.0:
			continue
		_draw_shell(pp2, 40.0 * S, float(prl["open"]), bool(prl["got"]))
	# jellyfish
	for j in jellies:
		var jp: Vector2 = Vector2(j["p"]) + Vector2(sin(time * 0.7 + float(j["ph"])) * 34.0 * S, sin(time * 1.25 + float(j["ph"])) * float(j["amp"])) + off
		if jp.x < -90.0 or jp.x > W + 90.0:
			continue
		_draw_jelly(jp, 34.0 * S, float(j["ph"]))
	# little fish school
	for i in 7:
		var fx: float = fmod(float(i) * 90.0 * S + time * 60.0 * S - cam_x * 0.5, W + 300.0 * S) - 150.0 * S
		var fy2: float = 210.0 * S + sin(time * 2.2 + float(i) * 1.4) * 22.0 * S + float(i % 3) * 26.0 * S
		draw_colored_polygon(PackedVector2Array([
			Vector2(fx + 20.0 * S, fy2), Vector2(fx - 12.0 * S, fy2 - 10.0 * S),
			Vector2(fx - 22.0 * S, fy2 - 16.0 * S), Vector2(fx - 18.0 * S, fy2),
			Vector2(fx - 22.0 * S, fy2 + 16.0 * S), Vector2(fx - 12.0 * S, fy2 + 10.0 * S)]), Color(1, 0.75, 0.35, 0.85))
		draw_circle(Vector2(fx + 10.0 * S, fy2 - 3.0 * S), 3.2 * S, Color("#10222e"))
	# player
	if invuln <= 0.0 or fmod(time * 9.0, 1.0) < 0.65:
		_draw_diver(player + off, 34.0 * S, facing)
	hud("SCORE  " + str(score), "DIVE  " + str(level) + "/3")
	var hearts: String = ""
	for i in maxi(lives, 0):
		hearts += "♥ "
	chip(Rect2(margin(), top_y() + 66.0 * S, 320.0 * S, 48.0 * S), hearts + " PEARLS " + str(pearls_got) + "/" + str(pearls_total), 23.0)
	# oxygen bar
	var ow: float = 340.0 * S
	var ox: float = W / 2.0 - ow / 2.0
	var oy: float = top_y() + 66.0 * S
	rr(Rect2(ox - 8.0 * S, oy - 6.0 * S, ow + 16.0 * S, 46.0 * S), Color(0, 0, 0, 0.4), 14.0 * S)
	text_left("AIR", Vector2(ox, oy + 17.0 * S), 22.0 * S, Color.WHITE)
	var frac: float = clampf(oxygen / 100.0, 0.0, 1.0)
	rr(Rect2(ox + 52.0 * S, oy + 4.0 * S, ow - 60.0 * S, 26.0 * S), Color(0, 0, 0, 0.55), 13.0 * S)
	var air_col: Color = Color("#69f0ae") if frac > 0.45 else (Color("#ffd60a") if frac > 0.25 else Color("#ff5252"))
	if frac > 0.01:
		rr(Rect2(ox + 52.0 * S, oy + 4.0 * S, (ow - 60.0 * S) * frac, 26.0 * S), air_col, 13.0 * S)
	_draw_controls()

func _draw_controls() -> void:
	var b: Dictionary = _btn_rects()
	var specs: Array = [["left", "◀", held_left], ["right", "▶", held_right], ["down", "▼ DIVE", held_down], ["swim", "SWIM ▲", held_swim]]
	for sp in specs:
		var r: Rect2 = b[sp[0]]
		var on: bool = bool(sp[2])
		draw_circle(r.get_center(), r.size.x * 0.5, Color(col("accent"), 0.8) if on else Color(0, 0, 0, 0.38))
		draw_arc(r.get_center(), r.size.x * 0.5, 0, TAU, 40, Color(1, 1, 1, 0.55), 3.0 * S)
		text_center(str(sp[1]), r.get_center(), (23.0 if str(sp[1]).length() > 1 else 40.0) * S, Color.WHITE, r.size.x + 24.0 * S)
