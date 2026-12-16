extends "res://scripts/framework.gd"
# Robot Platform Factory — conveyors, cycling lasers, gravity-flip pads, reach the dock.

var player := Vector2.ZERO
var vel := Vector2.ZERO
var facing: float = 1.0
var on_ground: bool = false
var coyote: float = 0.0
var jump_buffer: float = 0.0
var grav_dir: float = 1.0 # +1 floor gravity, -1 ceiling gravity
var lives: int = 3
var invuln: float = 0.0
var cam_x: float = 0.0
var world_w: float = 3000.0
var platforms: Array = [] # Rect2 solid (floor/ceiling/crates/platforms)
var conveyors: Array = [] # {rect, dir, speed}
var lasers: Array = [] # {a, b, period, phase}
var pads: Array = [] # Rect2 gravity pads
var bolts: Array = [] # {p, got} collectible bolts
var goal_x: float = 2800.0
var checkpoint := Vector2.ZERO
var bolts_got: int = 0
var bolts_total: int = 0
var held_left: bool = false
var held_right: bool = false
var held_jump: bool = false
var pad_cd: float = 0.0
var belt_t: float = 0.0
var wheel_t: float = 0.0

const PW: float = 38.0
const PH: float = 48.0

func config() -> Dictionary:
	return {
		"title": "Robot Platform Factory",
		"tagline": "Ride the belts, dodge the lasers, flip gravity!",
		"howto": "Hold ◀ ▶ to roll and tap JUMP to hop. Conveyor belts shove you along — some help, some fight you. Red laser gates blink a warning, then switch on: time your dash through the off-cycle!\n\nStep on a glowing gravity pad to flip gravity and walk on the ceiling. Flip again to come back down. Grab golden bolts and reach the charging dock at the end of each line.\n\nThree factory lines, each with faster belts and trickier lasers.",
		"seed": 18787, "sfx_base": 349.0,
		"music_notes": [349.2, 349.2, 440.0, 523.3, 440.0, 392.0, 349.2, 293.7],
		"palette": {"bg_top": Color("#1a2332"), "bg_bottom": Color("#2b3a4a"), "accent": Color("#ffb300"), "accent2": Color("#4cc9f0"), "panel": Color("#141c28")},
		"over_demo": "Fried by a laser on line 2. Wait for the warning blink to end!",
	}

func _floor_y() -> float:
	return H - 96.0 * S

func _ceil_y() -> float:
	return 150.0 * S

func _plat(x: float, y: float, w: float, h: float = 26.0) -> void:
	platforms.append(Rect2(x * S, y * S, w * S, h * S))

func _belt(x: float, y: float, w: float, dir: float, speed: float) -> void:
	conveyors.append({"rect": Rect2(x * S, y * S, w * S, 26.0 * S), "dir": dir, "speed": speed})

func _laser(x: float, y0: float, y1: float, period: float, phase: float) -> void:
	lasers.append({"a": Vector2(x * S, y0 * S), "b": Vector2(x * S, y1 * S), "period": period, "phase": phase})

func _pad(x: float, y: float) -> void:
	pads.append(Rect2(x * S, y * S, 92.0 * S, 18.0 * S))

func _bolt_row(cx: float, cy: float, n: int, dx: float) -> void:
	for i in n:
		bolts.append({"p": Vector2((cx + (float(i) - float(n - 1) / 2.0) * dx) * S, cy * S), "got": false})

func _build_level() -> void:
	platforms.clear()
	conveyors.clear()
	lasers.clear()
	pads.clear()
	bolts.clear()
	var fy: float = _floor_y() / S
	var cy: float = _ceil_y() / S
	var lv: int = ((level - 1) % 3) + 1
	# ceiling strip pieces are added per level where ceiling-walking is needed
	if lv == 1:
		world_w = 2900.0 * S
		_plat(-60, fy, 520)
		_belt(460, fy, 420, 1.0, 190.0)
		_plat(880, fy, 300)
		_plat(1030, fy - 130, 220) # crate stack top
		_plat(1060, fy - 104, 60, 104)
		_belt(1180, fy, 460, -1.0, 170.0)
		_plat(1640, fy, 380)
		_plat(1640, cy - 26, 900) # ceiling run
		_pad(1760, fy - 18)
		_pad(2380, cy)
		_plat(2020, fy, 300)
		_belt(2320, fy, 360, 1.0, 230.0)
		_plat(2680, fy, 380)
		_laser(980, fy - 210, fy, 2.6, 0.0)
		_laser(1460, fy - 210, fy, 2.6, 1.3)
		_laser(2140, cy, cy + 200, 2.8, 0.6)
		_bolt_row(670, fy - 90, 4, 80)
		_bolt_row(1140, fy - 200, 3, 70)
		_bolt_row(2100, cy + 90, 4, 90)
		_bolt_row(2500, fy - 90, 3, 80)
	elif lv == 2:
		world_w = 3300.0 * S
		_plat(-60, fy, 420)
		_belt(360, fy, 480, 1.0, 250.0)
		_plat(840, fy, 260)
		_plat(840, cy - 26, 1100)
		_pad(920, fy - 18)
		_pad(1780, cy)
		_plat(1100, fy, 700)
		_plat(1960, fy - 120, 200)
		_plat(1990, fy - 94, 56, 94)
		_belt(2160, fy, 520, -1.0, 230.0)
		_plat(2680, fy, 300)
		_plat(2680, cy - 26, 620)
		_pad(2760, fy - 18)
		_plat(2980, fy, 420)
		_laser(620, fy - 210, fy, 2.2, 0.4)
		_laser(1350, cy, cy + 200, 2.4, 0.0)
		_laser(1620, cy, cy + 200, 2.4, 1.2)
		_laser(2400, fy - 210, fy, 2.2, 0.8)
		_laser(2890, cy, cy + 190, 2.6, 0.3)
		_bolt_row(600, fy - 90, 4, 80)
		_bolt_row(1480, cy + 90, 4, 90)
		_bolt_row(2060, fy - 190, 3, 70)
		_bolt_row(2420, fy - 90, 4, 80)
	else:
		world_w = 3600.0 * S
		_plat(-60, fy, 380)
		_belt(320, fy, 420, -1.0, 210.0)
		_plat(740, fy, 280)
		_plat(740, cy - 26, 1300)
		_pad(820, fy - 18)
		_pad(1880, cy)
		_plat(1020, fy, 900)
		_belt(2040, fy, 480, 1.0, 290.0)
		_plat(2520, fy, 260)
		_plat(2520, cy - 26, 1080)
		_pad(2600, fy - 18)
		_pad(3380, cy)
		_plat(2780, fy, 560)
		_plat(3340, fy, 420)
		_laser(530, fy - 210, fy, 2.0, 0.2)
		_laser(1200, cy, cy + 200, 2.1, 0.0)
		_laser(1520, cy, cy + 200, 2.1, 1.05)
		_laser(2280, fy - 210, fy, 2.0, 0.6)
		_laser(2950, cy, cy + 190, 2.2, 0.5)
		_laser(3220, cy, cy + 190, 2.2, 1.6)
		_bolt_row(530, fy - 90, 4, 80)
		_bolt_row(1360, cy + 90, 5, 90)
		_bolt_row(2280, fy - 90, 4, 80)
		_bolt_row(3080, cy + 90, 4, 90)
	goal_x = world_w - 170.0 * S
	bolts_total = bolts.size()

func game_start() -> void:
	lives = 3
	invuln = 0.0
	bolts_got = 0
	grav_dir = 1.0
	pad_cd = 0.0
	held_left = false
	held_right = false
	held_jump = false
	_build_level()
	checkpoint = Vector2(130.0 * S, _floor_y() - 60.0 * S)
	player = checkpoint
	vel = Vector2.ZERO
	cam_x = 0.0
	set_hint("Belts push you • Lasers blink before firing • Pads flip gravity")

func _respawn() -> void:
	player = checkpoint
	vel = Vector2.ZERO
	grav_dir = 1.0
	invuln = 1.6

func _hurt(why: String) -> void:
	if invuln > 0.0:
		return
	lives -= 1
	add_shake(9.0)
	play_sfx("explode", 1.25)
	burst(player, Color("#ffb300"), 18, 300.0)
	burst(player, Color("#4cc9f0"), 10, 220.0)
	if lives <= 0:
		finish_game(false, why + " You collected " + str(bolts_got) + " bolts on line " + str(level) + ".")
	else:
		floater(player + Vector2(0, -56.0 * S), "CLANG! ♥ " + str(lives), Color("#ff8fa3"))
		_respawn()

func _laser_state(l: Dictionary) -> int:
	# 0 off, 1 warning blink, 2 on. Cycle: off 45%, warn 15%, on 40%.
	var t: float = fmod(time + float(l["phase"]), float(l["period"])) / float(l["period"])
	if t < 0.45:
		return 0
	if t < 0.6:
		return 1
	return 2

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

func _solids() -> Array:
	var out: Array = platforms.duplicate()
	for c in conveyors:
		out.append(c["rect"])
	return out

func game_update(delta: float) -> void:
	invuln = maxf(0.0, invuln - delta)
	coyote = maxf(0.0, coyote - delta)
	jump_buffer = maxf(0.0, jump_buffer - delta)
	pad_cd = maxf(0.0, pad_cd - delta)
	belt_t += delta
	var move: float = 0.0
	if held_left or Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		move -= 1.0
	if held_right or Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		move += 1.0
	if move != 0.0:
		facing = move
	# conveyor push when standing on one
	var belt_push: float = 0.0
	if on_ground:
		for c in conveyors:
			var r: Rect2 = c["rect"]
			var feet: float = player.y + grav_dir * PH * 0.5 * S
			if player.x > r.position.x and player.x < r.position.x + r.size.x and absf(feet - (r.position.y if grav_dir > 0.0 else r.position.y + r.size.y)) < 16.0 * S:
				belt_push = float(c["dir"]) * float(c["speed"]) * S
	var target_vx: float = move * 350.0 * S + belt_push
	var accel: float = 2800.0 * S if on_ground else 1800.0 * S
	vel.x = move_toward(vel.x, target_vx, accel * delta)
	wheel_t += vel.x * delta / (26.0 * S)
	vel.y += 1650.0 * S * grav_dir * delta
	vel.y = clampf(vel.y, -1150.0 * S, 1150.0 * S)
	if jump_buffer > 0.0 and (on_ground or coyote > 0.0):
		vel.y = -790.0 * S * grav_dir
		on_ground = false
		coyote = 0.0
		jump_buffer = 0.0
		play_sfx("bounce", 1.25)
		burst(player + Vector2(0, grav_dir * PH * 0.5 * S), Color(1, 1, 1, 0.6), 6, 110.0)
	var solids: Array = _solids()
	player.x += vel.x * delta
	player.x = clampf(player.x, 30.0 * S, world_w - 30.0 * S)
	for p in solids:
		var r: Rect2 = p
		if _player_rect().intersects(r):
			if vel.x > 0.0:
				player.x = r.position.x - PW * 0.5 * S
			elif vel.x < 0.0:
				player.x = r.position.x + r.size.x + PW * 0.5 * S
			vel.x = 0.0
	player.y += vel.y * delta
	on_ground = false
	for p in solids:
		var r: Rect2 = p
		if _player_rect().intersects(r):
			if grav_dir > 0.0:
				if vel.y >= 0.0 and player.y < r.position.y + 22.0 * S:
					player.y = r.position.y - PH * 0.5 * S
					vel.y = 0.0
					on_ground = true
				elif vel.y < 0.0:
					player.y = r.position.y + r.size.y + PH * 0.5 * S
					vel.y = 0.0
			else:
				if vel.y <= 0.0 and player.y > r.position.y + r.size.y - 22.0 * S:
					player.y = r.position.y + r.size.y + PH * 0.5 * S
					vel.y = 0.0
					on_ground = true
				elif vel.y > 0.0:
					player.y = r.position.y - PH * 0.5 * S
					vel.y = 0.0
	if on_ground:
		coyote = 0.12
	# gravity pads
	if pad_cd <= 0.0:
		for pd in pads:
			if _player_rect().intersects(Rect2(pd).grow(6.0 * S)):
				grav_dir = -grav_dir
				pad_cd = 0.9
				vel.y = 120.0 * S * grav_dir
				on_ground = false
				play_sfx("pop", 0.7 if grav_dir < 0.0 else 1.4)
				burst(player, col("accent2"), 18, 240.0)
				floater(player + Vector2(0, -60.0 * S), "GRAVITY " + ("UP!" if grav_dir < 0.0 else "DOWN!"), col("accent2"))
				break
	# lasers
	for l in lasers:
		if _laser_state(l) == 2:
			var a: Vector2 = l["a"]
			var b: Vector2 = l["b"]
			if absf(player.x - a.x) < PW * 0.42 * S and player.y > minf(a.y, b.y) - 10.0 * S and player.y < maxf(a.y, b.y) + 10.0 * S:
				_hurt("Zapped by a laser gate!")
				return
	# bolts
	for bt in bolts:
		if not bool(bt["got"]) and player.distance_to(Vector2(bt["p"])) < 48.0 * S:
			bt["got"] = true
			bolts_got += 1
			add_score(30)
			play_sfx("coin", 1.1)
			burst(Vector2(bt["p"]), Color("#ffd166"), 10, 170.0)
			floater(Vector2(bt["p"]) + Vector2(0, -28.0 * S), "+30", col("accent"))
	# checkpoints (only when safely grounded on the floor)
	if on_ground and grav_dir > 0.0:
		if player.x > world_w * 0.62 and checkpoint.x < world_w * 0.62:
			checkpoint = Vector2(player.x, _floor_y() - 60.0 * S)
			floater(player + Vector2(0, -70.0 * S), "CHECKPOINT", col("accent2"))
			play_sfx("match")
		elif player.x > world_w * 0.34 and checkpoint.x < world_w * 0.34:
			checkpoint = Vector2(player.x, _floor_y() - 60.0 * S)
			floater(player + Vector2(0, -70.0 * S), "CHECKPOINT", col("accent2"))
			play_sfx("match")
	if player.y > H + 90.0 * S or player.y < -160.0 * S:
		_hurt("You fell off the production line!")
		return
	if player.x > goal_x and on_ground and grav_dir > 0.0:
		var bonus: int = 200 + lives * 50 + bolts_got * 5
		add_score(bonus)
		burst(player + Vector2(0, -80.0 * S), col("accent2"), 30, 340.0)
		if level >= 3:
			finish_game(true, "All 3 lines cleared and fully charged, with " + str(bolts_got) + " bolts collected. Beep boop, champion!", "Fully Charged!")
		else:
			finish_game(true, "Line " + str(level) + " cleared! +" + str(bonus) + " bonus. Next line runs faster...", "Line Clear!")
		return
	cam_x = clampf(lerpf(cam_x, player.x - W * 0.38, 1.0 - exp(-6.0 * delta)), 0.0, maxf(0.0, world_w - W))

func setup_demo() -> void:
	level = 2
	game_start()
	score = 420
	lives = 5
	invuln = 8.0
	# mid ceiling-walk: gravity flipped, rolling along the ceiling run
	grav_dir = -1.0
	player = Vector2(1420.0 * S, _ceil_y() + 40.0 * S)
	vel = Vector2(260.0 * S, 0)
	on_ground = true
	bolts_got = 5
	for i in mini(5, bolts.size()):
		bolts[i]["got"] = true
	held_right = true
	cam_x = clampf(player.x - W * 0.38, 0.0, maxf(0.0, world_w - W))

func draw_emblem(c: Vector2, r: float) -> void:
	# belt
	rr(Rect2(c + Vector2(-r * 1.05, r * 0.62), Vector2(r * 2.1, r * 0.3)), Color("#37474f"), r * 0.12)
	for i in 5:
		var bx: float = c.x - r * 0.85 + float(i) * r * 0.42
		draw_circle(Vector2(bx, c.y + r * 0.77), r * 0.09, Color("#90a4ae"))
	_draw_robot(c + Vector2(-r * 0.25, r * 0.05), r * 0.62, 1.0, 1.0)
	# laser gate right
	draw_rect(Rect2(c + Vector2(r * 0.78, -r * 1.0), Vector2(r * 0.16, r * 0.22)), Color("#546e7a"))
	draw_line(c + Vector2(r * 0.86, -r * 0.78), c + Vector2(r * 0.86, r * 0.62), Color(1, 0.25, 0.25, 0.35), r * 0.16)
	draw_line(c + Vector2(r * 0.86, -r * 0.78), c + Vector2(r * 0.86, r * 0.62), Color("#ff3b30"), r * 0.06)
	# gravity arrows
	for sx in [-0.85, 0.35]:
		var ap: Vector2 = c + Vector2(sx * r, -r * 0.85)
		draw_line(ap + Vector2(0, r * 0.22), ap - Vector2(0, r * 0.22), col("accent2"), r * 0.09)
		draw_colored_polygon(PackedVector2Array([ap - Vector2(0, r * 0.34), ap + Vector2(-r * 0.13, -r * 0.12), ap + Vector2(r * 0.13, -r * 0.12)]), col("accent2"))

func _draw_robot(p: Vector2, r: float, face: float, gdir: float) -> void:
	var up: float = -gdir # screen direction of robot's head
	draw_circle(p + Vector2(0, gdir * r * 1.05), r * 0.75, Color(0, 0, 0, 0.2))
	# wheel base
	var wy: float = p.y + gdir * r * 0.78
	draw_circle(Vector2(p.x, wy), r * 0.42, Color("#263238"))
	draw_circle(Vector2(p.x, wy), r * 0.3, Color("#546e7a"))
	for i in 3:
		var a: float = wheel_t + float(i) * TAU / 3.0
		draw_line(Vector2(p.x, wy), Vector2(p.x + cos(a) * r * 0.28, wy + sin(a) * r * 0.28), Color("#cfd8dc"), r * 0.09)
	# body
	var body := Rect2(p + Vector2(-r * 0.62, minf(up * r * 0.55, gdir * r * 0.5)), Vector2(r * 1.24, r * 1.05))
	rr(body, Color("#ffb300"), r * 0.22, Color("#b97e00"), 3)
	rr(Rect2(body.position + Vector2(r * 0.12, r * 0.1), Vector2(r * 1.0, r * 0.3)), Color(1, 1, 1, 0.35), r * 0.14)
	# chest light + gauge
	var chest := Vector2(p.x, p.y + up * r * 0.05)
	draw_circle(chest, r * 0.2, Color("#37474f"))
	var blink: float = 0.6 + 0.4 * sin(time * 5.0)
	draw_circle(chest, r * 0.13, Color(0.3, 1.0, 0.55, blink))
	# arms
	var swing: float = sin(wheel_t * 2.0) * r * 0.16
	draw_line(p + Vector2(-r * 0.6, up * r * 0.3), p + Vector2(-r * 0.95, up * r * 0.3 + gdir * r * 0.45 + swing), Color("#90a4ae"), r * 0.2)
	draw_line(p + Vector2(r * 0.6, up * r * 0.3), p + Vector2(r * 0.95, up * r * 0.3 + gdir * r * 0.45 - swing), Color("#90a4ae"), r * 0.2)
	draw_circle(p + Vector2(-r * 0.95, up * r * 0.3 + gdir * r * 0.45 + swing), r * 0.16, Color("#546e7a"))
	draw_circle(p + Vector2(r * 0.95, up * r * 0.3 + gdir * r * 0.45 - swing), r * 0.16, Color("#546e7a"))
	# head
	var head_c := Vector2(p.x, p.y + up * r * 0.95)
	rr(Rect2(head_c - Vector2(r * 0.55, r * 0.42), Vector2(r * 1.1, r * 0.84)), Color("#eceff1"), r * 0.24, Color("#90a4ae"), 3)
	rr(Rect2(head_c - Vector2(r * 0.44, r * 0.3), Vector2(r * 0.88, r * 0.6)), Color("#10222e"), r * 0.18)
	var eye_off: float = face * r * 0.1
	draw_circle(head_c + Vector2(-r * 0.2 + eye_off, -r * 0.05), r * 0.11, Color("#4cc9f0"))
	draw_circle(head_c + Vector2(r * 0.2 + eye_off, -r * 0.05), r * 0.11, Color("#4cc9f0"))
	draw_arc(head_c + Vector2(eye_off, r * 0.08), r * 0.16, 0.15 * PI, 0.85 * PI, 12, Color("#4cc9f0"), r * 0.06)
	# antenna
	draw_line(head_c + Vector2(0, up * r * 0.42), head_c + Vector2(0, up * r * 0.78), Color("#90a4ae"), r * 0.08)
	draw_circle(head_c + Vector2(0, up * r * 0.86), r * 0.12, Color("#ff5d5d") if fmod(time * 1.6, 1.0) < 0.6 else Color("#7a2b2b"))

func game_draw() -> void:
	var off := Vector2(-cam_x, 0)
	# factory backdrop: girders, windows, hanging lamps (parallax)
	for i in 8:
		var gx: float = fmod(float(i) * 420.0 * S - cam_x * 0.3, W + 420.0 * S) - 210.0 * S
		draw_rect(Rect2(gx, 0, 26.0 * S, H), Color(0, 0, 0, 0.18))
		rr(Rect2(gx + 70.0 * S, 120.0 * S, 190.0 * S, 130.0 * S), Color(0.55, 0.8, 1.0, 0.1), 10.0 * S, Color(1, 1, 1, 0.14), 2)
		draw_line(Vector2(gx + 165.0 * S, 0), Vector2(gx + 165.0 * S, 64.0 * S), Color(0, 0, 0, 0.4), 4.0 * S)
		draw_colored_polygon(PackedVector2Array([
			Vector2(gx + 135.0 * S, 92.0 * S), Vector2(gx + 195.0 * S, 92.0 * S), Vector2(gx + 178.0 * S, 62.0 * S), Vector2(gx + 152.0 * S, 62.0 * S)]), Color("#546e7a"))
		draw_circle(Vector2(gx + 165.0 * S, 104.0 * S), 42.0 * S, Color(1, 0.9, 0.55, 0.13))
	# charging dock goal
	var dock := Vector2(goal_x + 70.0 * S, _floor_y()) + off
	rr(Rect2(dock + Vector2(-58, -210) * S, Vector2(116, 210) * S), Color("#2e7d6b"), 16.0 * S, col("accent2"), 3)
	rr(Rect2(dock + Vector2(-42, -194) * S, Vector2(84, 120) * S), Color("#123a33"), 12.0 * S)
	var bolt_pts := PackedVector2Array([
		dock + Vector2(8, -188) * S, dock + Vector2(-20, -128) * S, dock + Vector2(-2, -128) * S,
		dock + Vector2(-8, -84) * S, dock + Vector2(22, -146) * S, dock + Vector2(2, -146) * S])
	draw_colored_polygon(bolt_pts, Color("#ffd60a"))
	for i in 4:
		var lit: bool = fmod(time * 2.0 + float(i) * 0.25, 1.0) < 0.7
		draw_circle(dock + Vector2(-36.0 + float(i) * 24.0, -44) * S, 8.0 * S, Color("#69f0ae") if lit else Color("#1d4a3a"))
	text_center("CHARGE DOCK", dock + Vector2(0, -232) * S, 24.0 * S, Color.WHITE, 300.0 * S)
	# platforms / crates
	for p in platforms:
		var r: Rect2 = p
		var dr := Rect2(r.position + off, r.size)
		if dr.position.x + dr.size.x < -40.0 or dr.position.x > W + 40.0:
			continue
		var is_crate: bool = r.size.y > 40.0 * S
		rr(dr, Color("#8d6e63") if is_crate else Color("#455a64"), 8.0 * S, Color("#263238"), 3)
		rr(Rect2(dr.position, Vector2(dr.size.x, 10.0 * S)), Color("#ffb300") if not is_crate else Color("#a1887f"), 5.0 * S)
		if is_crate:
			draw_line(dr.position, dr.position + dr.size, Color("#6d4c41"), 5.0 * S)
			draw_line(dr.position + Vector2(dr.size.x, 0), dr.position + Vector2(0, dr.size.y), Color("#6d4c41"), 5.0 * S)
		else:
			var rx: float = dr.position.x + 30.0 * S
			while rx < dr.position.x + dr.size.x - 14.0 * S:
				draw_circle(Vector2(rx, dr.position.y + dr.size.y * 0.62), 4.5 * S, Color("#90a4ae"))
				rx += 64.0 * S
	# conveyors
	for c in conveyors:
		var r2: Rect2 = c["rect"]
		var dr2 := Rect2(r2.position + off, r2.size)
		if dr2.position.x + dr2.size.x < -40.0 or dr2.position.x > W + 40.0:
			continue
		rr(dr2, Color("#263238"), 10.0 * S, Color("#546e7a"), 3)
		var dir: float = float(c["dir"])
		var phase: float = fmod(belt_t * float(c["speed"]) * dir, 56.0 * S)
		var bx: float = dr2.position.x + 18.0 * S + phase
		while bx < dr2.position.x + dr2.size.x - 10.0 * S:
			if bx > dr2.position.x + 8.0 * S:
				var chev := PackedVector2Array([
					Vector2(bx - dir * 10.0 * S, dr2.position.y + 5.0 * S),
					Vector2(bx + dir * 8.0 * S, dr2.position.y + dr2.size.y * 0.5),
					Vector2(bx - dir * 10.0 * S, dr2.position.y + dr2.size.y - 5.0 * S)])
				draw_polyline(chev, Color("#ffd60a"), 5.0 * S)
			bx += 56.0 * S
		for ex in [dr2.position.x + 16.0 * S, dr2.position.x + dr2.size.x - 16.0 * S]:
			draw_circle(Vector2(ex, dr2.position.y + dr2.size.y * 0.5), 10.0 * S, Color("#78909c"))
			draw_circle(Vector2(ex, dr2.position.y + dr2.size.y * 0.5), 4.0 * S, Color("#263238"))
	# gravity pads
	for pd in pads:
		var r3: Rect2 = pd
		var dr3 := Rect2(r3.position + off, r3.size)
		if dr3.position.x + dr3.size.x < -40.0 or dr3.position.x > W + 40.0:
			continue
		var pulse: float = 0.65 + 0.35 * sin(time * 4.0 + r3.position.x * 0.01)
		rr(dr3, Color(col("accent2"), pulse), 8.0 * S, Color.WHITE, 2)
		var mid: Vector2 = dr3.get_center()
		var flip_up: bool = r3.position.y > H * 0.5
		for k in 2:
			var ay: float = mid.y + (float(k) - 0.5) * 0.0
			var tip: float = ay + (-16.0 if flip_up else 16.0) * S
			draw_colored_polygon(PackedVector2Array([
				Vector2(mid.x, tip), Vector2(mid.x - 13.0 * S, ay + (6.0 if flip_up else -6.0) * S),
				Vector2(mid.x + 13.0 * S, ay + (6.0 if flip_up else -6.0) * S)]), Color.WHITE)
	# lasers
	for l in lasers:
		var a: Vector2 = Vector2(l["a"]) + off
		var b2: Vector2 = Vector2(l["b"]) + off
		if a.x < -60.0 or a.x > W + 60.0:
			continue
		rr(Rect2(a + Vector2(-17, -26) * S, Vector2(34, 30) * S), Color("#546e7a"), 7.0 * S, Color("#263238"), 2)
		rr(Rect2(b2 + Vector2(-17, -4) * S, Vector2(34, 30) * S), Color("#546e7a"), 7.0 * S, Color("#263238"), 2)
		var st: int = _laser_state(l)
		if st == 2:
			draw_line(a, b2, Color(1, 0.2, 0.2, 0.3), 17.0 * S)
			draw_line(a, b2, Color("#ff3b30"), 7.0 * S)
			draw_line(a, b2, Color.WHITE, 2.5 * S)
			for k in 4:
				var sp: Vector2 = a.lerp(b2, fmod(time * 1.7 + float(k) * 0.27, 1.0))
				draw_circle(sp, 5.0 * S, Color(1, 0.6, 0.4, 0.8))
		elif st == 1 and fmod(time * 9.0, 1.0) < 0.55:
			draw_line(a, b2, Color(1, 0.35, 0.3, 0.55), 3.5 * S)
			draw_circle(a + Vector2(0, -11) * S, 6.0 * S, Color("#ff3b30"))
		else:
			draw_circle(a + Vector2(0, -11) * S, 6.0 * S, Color("#69f0ae"))
	# bolts
	for bt in bolts:
		if bool(bt["got"]):
			continue
		var p3: Vector2 = Vector2(bt["p"]) + off + Vector2(0, sin(time * 3.2 + Vector2(bt["p"]).x * 0.02) * 5.0 * S)
		if p3.x < -50.0 or p3.x > W + 50.0:
			continue
		draw_circle(p3, 19.0 * S, Color(1, 0.82, 0.3, 0.28))
		var hex := PackedVector2Array()
		for k in 6:
			var a3: float = float(k) / 6.0 * TAU + time * 1.5
			hex.append(p3 + Vector2(cos(a3), sin(a3)) * 14.0 * S)
		draw_colored_polygon(hex, Color("#ffd166"))
		draw_circle(p3, 6.5 * S, Color("#8a6d1f"))
	# player
	if invuln <= 0.0 or fmod(time * 9.0, 1.0) < 0.65:
		_draw_robot(player + off, 30.0 * S, facing, grav_dir)
	var prog: float = clampf(player.x / goal_x, 0.0, 1.0)
	rr(Rect2(W / 2.0 - 170.0 * S, top_y() + 64.0 * S, 340.0 * S, 14.0 * S), Color(0, 0, 0, 0.45), 7.0 * S)
	rr(Rect2(W / 2.0 - 170.0 * S, top_y() + 64.0 * S, 340.0 * S * prog, 14.0 * S), col("accent2"), 7.0 * S)
	hud("SCORE  " + str(score), "LINE  " + str(level) + "/3")
	var hearts: String = ""
	for i in maxi(lives, 0):
		hearts += "♥ "
	chip(Rect2(margin(), top_y() + 66.0 * S, 340.0 * S, 48.0 * S),
		hearts + "BOLTS " + str(bolts_got) + "/" + str(bolts_total) + ("  ▲" if grav_dir < 0.0 else "  ▼"), 22.0)
	_draw_controls()

func _draw_controls() -> void:
	var b: Dictionary = _btn_rects()
	var specs: Array = [["left", "◀", held_left], ["right", "▶", held_right], ["jump", "JUMP", held_jump]]
	for sp in specs:
		var r: Rect2 = b[sp[0]]
		var on: bool = bool(sp[2])
		draw_circle(r.get_center(), r.size.x * 0.5, Color(col("accent"), 0.8) if on else Color(0, 0, 0, 0.4))
		draw_arc(r.get_center(), r.size.x * 0.5, 0, TAU, 40, Color(1, 1, 1, 0.55), 3.0 * S)
		text_center(str(sp[1]), r.get_center(), (26.0 if sp[0] == "jump" else 40.0) * S, Color.WHITE, r.size.x)
