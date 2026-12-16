extends "res://scripts/framework.gd"
# Sky Island Platformer — wind gusts, glide, fading cloud platforms, keys for the sky gate.

var player := Vector2.ZERO
var vel := Vector2.ZERO
var facing: float = 1.0
var on_ground: bool = false
var coyote: float = 0.0
var jump_buffer: float = 0.0
var lives: int = 3
var invuln: float = 0.0
var cam_x: float = 0.0
var world_w: float = 3200.0
var islands: Array = [] # Rect2 solid islands
var clouds: Array = [] # {rect, stand, gone, respawn}
var keys: Array = [] # {p, got}
var stars: Array = [] # {p, got}
var goal_x: float = 3000.0
var checkpoint := Vector2.ZERO
var keys_got: int = 0
var keys_total: int = 0
var stars_got: int = 0
var wind: float = 0.0 # current accel px/s^2 (signed)
var wind_next: float = 0.0
var wind_timer: float = 0.0 # counts down; last 1.6s = forecast warning
var gliding: bool = false
var held_left: bool = false
var held_right: bool = false
var held_jump: bool = false
var scarf_t: float = 0.0

const PW: float = 34.0
const PH: float = 48.0

func config() -> Dictionary:
	return {
		"title": "Sky Island Platformer",
		"tagline": "Ride the wind between floating islands!",
		"howto": "Hold ◀ ▶ to run, tap JUMP to leap. While falling, HOLD JUMP to spread your scarf and glide. Watch the wind arrow at the top: it flashes the next gust before it blows, and gusts shove you mid-jump — plan your leaps around them!\n\nCloud platforms are soft but fade away under your feet, then puff back. Collect every golden key to open the sky gate at the end of each isle chain. Three chains, wilder winds each time.",
		"seed": 18989, "sfx_base": 587.0,
		"music_notes": [587.3, 659.3, 784.0, 880.0, 784.0, 659.3, 587.3, 523.3],
		"palette": {"bg_top": Color("#2a6fbe"), "bg_bottom": Color("#9fd8f0"), "accent": Color("#ff8c42"), "accent2": Color("#ffd166"), "panel": Color("#1d4e7a")},
		"over_demo": "Blown off chain 2! Watch the flashing wind arrow before you leap.",
	}

func _isle(x: float, y: float, w: float) -> void:
	islands.append(Rect2(x * S, y * S, w * S, 34.0 * S))

func _cloud(x: float, y: float, w: float) -> void:
	clouds.append({"rect": Rect2(x * S, y * S, w * S, 26.0 * S), "stand": 0.0, "gone": false, "respawn": 0.0})

func _key(x: float, y: float) -> void:
	keys.append({"p": Vector2(x * S, y * S), "got": false})

func _star_row(cx: float, cy: float, n: int, dx: float) -> void:
	for i in n:
		stars.append({"p": Vector2((cx + (float(i) - float(n - 1) / 2.0) * dx) * S, cy * S), "got": false})

func _build_level() -> void:
	islands.clear()
	clouds.clear()
	keys.clear()
	stars.clear()
	var lv: int = ((level - 1) % 3) + 1
	if lv == 1:
		world_w = 3000.0 * S
		_isle(-60, 560, 460)
		_isle(560, 470, 280)
		_cloud(980, 420, 200)
		_isle(1330, 500, 300)
		_cloud(1780, 430, 200)
		_isle(2130, 520, 300)
		_cloud(2560, 460, 190)
		_isle(2860, 540, 360)
		_key(700, 380)
		_key(1480, 410)
		_key(2280, 430)
		_star_row(1080, 330, 3, 70)
		_star_row(1880, 340, 3, 70)
		_star_row(2655, 370, 3, 65)
	elif lv == 2:
		world_w = 3400.0 * S
		_isle(-60, 560, 420)
		_cloud(500, 480, 190)
		_isle(850, 420, 260)
		_cloud(1260, 470, 190)
		_isle(1600, 540, 300)
		_cloud(2040, 450, 190)
		_isle(2380, 400, 260)
		_cloud(2790, 470, 190)
		_isle(3120, 540, 420)
		_key(980, 330)
		_key(1750, 450)
		_key(2510, 310)
		_star_row(595, 390, 3, 65)
		_star_row(2135, 360, 3, 65)
		_star_row(2885, 380, 3, 65)
	else:
		world_w = 3700.0 * S
		_isle(-60, 570, 400)
		_cloud(480, 500, 180)
		_isle(810, 430, 240)
		_cloud(1200, 490, 180)
		_isle(1530, 550, 280)
		_cloud(1950, 460, 180)
		_isle(2280, 400, 240)
		_cloud(2670, 480, 180)
		_isle(3000, 540, 280)
		_cloud(3420, 480, 170)
		_isle(3680 - 320, 560, 420)
		_key(930, 340)
		_key(1670, 460)
		_key(2400, 310)
		_key(3140, 450)
		_star_row(570, 410, 3, 60)
		_star_row(2040, 370, 3, 60)
		_star_row(2760, 390, 3, 60)
	goal_x = world_w - 190.0 * S
	keys_total = keys.size()

func game_start() -> void:
	lives = 3
	invuln = 0.0
	keys_got = 0
	stars_got = 0
	gliding = false
	held_left = false
	held_right = false
	held_jump = false
	_build_level()
	checkpoint = Vector2(130.0 * S, 480.0 * S)
	player = checkpoint
	vel = Vector2.ZERO
	cam_x = 0.0
	wind = 0.0
	wind_next = _roll_wind()
	wind_timer = 5.0
	set_hint("Hold JUMP while falling to glide • Watch the wind arrow!")

func _roll_wind() -> float:
	var strength: float = (260.0 + float(level) * 90.0) * S
	var r: float = rng.randf()
	if r < 0.3:
		return 0.0
	return strength * rng.randf_range(0.55, 1.0) * (1.0 if rng.randf() < 0.55 else -1.0)

func _respawn() -> void:
	player = checkpoint
	vel = Vector2.ZERO
	invuln = 1.6
	for c in clouds:
		c["gone"] = false
		c["stand"] = 0.0

func _hurt(why: String) -> void:
	if invuln > 0.0:
		_respawn()
		return
	lives -= 1
	add_shake(8.0)
	play_sfx("splash", 1.3)
	if lives <= 0:
		finish_game(false, why + " You held " + str(keys_got) + " of " + str(keys_total) + " keys on chain " + str(level) + ".")
	else:
		floater(Vector2(W / 2.0, H * 0.4), "WHOOSH! ♥ " + str(lives), Color.WHITE)
		_respawn()

func _btn_rects() -> Dictionary:
	var by: float = bottom_y() - 118.0 * S
	return {
		"left": Rect2(margin(), by, 104.0 * S, 104.0 * S),
		"right": Rect2(margin() + 120.0 * S, by, 104.0 * S, 104.0 * S),
		"jump": Rect2(W - margin() - 140.0 * S, by - 14.0 * S, 140.0 * S, 118.0 * S),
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
	scarf_t += delta
	# wind cycle with forecast
	wind_timer -= delta
	if wind_timer <= 0.0:
		wind = wind_next
		wind_next = _roll_wind()
		wind_timer = rng.randf_range(4.5, 6.5)
		if absf(wind) > 60.0 * S:
			play_sfx("splash", 0.6)
	var move: float = 0.0
	if held_left or Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		move -= 1.0
	if held_right or Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		move += 1.0
	var jump_held: bool = held_jump or Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_UP)
	if move != 0.0:
		facing = move
	var accel: float = 2600.0 * S if on_ground else 1750.0 * S
	vel.x = move_toward(vel.x, move * 360.0 * S, accel * delta)
	# wind shoves you in the air (lightly on ground)
	vel.x += wind * delta * (1.0 if not on_ground else 0.25)
	vel.x = clampf(vel.x, -640.0 * S, 640.0 * S)
	# glide
	gliding = false
	if not on_ground and jump_held and vel.y > 40.0 * S:
		gliding = true
		vel.y = move_toward(vel.y, 130.0 * S, 1500.0 * S * delta)
		vel.x += facing * 240.0 * S * delta
		if rng.randf() < delta * 14.0:
			burst(player + Vector2(-facing * 26.0 * S, -18.0 * S), Color(1, 1, 1, 0.65), 1, 60.0)
	else:
		vel.y += 1600.0 * S * delta
	vel.y = minf(vel.y, 1150.0 * S)
	if jump_buffer > 0.0 and (on_ground or coyote > 0.0):
		vel.y = -810.0 * S
		on_ground = false
		coyote = 0.0
		jump_buffer = 0.0
		play_sfx("bounce", 1.2)
		burst(player + Vector2(0, PH * 0.5 * S), Color(1, 1, 1, 0.75), 7, 120.0)
	player.x += vel.x * delta
	player.x = clampf(player.x, 30.0 * S, world_w - 30.0 * S)
	for p in islands:
		var r: Rect2 = p
		if _player_rect().intersects(r):
			if vel.x > 0.0:
				player.x = r.position.x - PW * 0.5 * S
			elif vel.x < 0.0:
				player.x = r.position.x + r.size.x + PW * 0.5 * S
			vel.x = 0.0
	player.y += vel.y * delta
	on_ground = false
	var standing_cloud: Dictionary = {}
	for p in islands:
		var r: Rect2 = p
		if _player_rect().intersects(r):
			if vel.y >= 0.0 and player.y < r.position.y + 22.0 * S:
				player.y = r.position.y - PH * 0.5 * S
				vel.y = 0.0
				on_ground = true
			elif vel.y < 0.0:
				player.y = r.position.y + r.size.y + PH * 0.5 * S
				vel.y = 0.0
	for c in clouds:
		if bool(c["gone"]):
			c["respawn"] = float(c["respawn"]) - delta
			if float(c["respawn"]) <= 0.0:
				c["gone"] = false
				c["stand"] = 0.0
				burst(Rect2(c["rect"]).get_center(), Color(1, 1, 1, 0.8), 8, 110.0)
			continue
		var r2: Rect2 = c["rect"]
		# one-way soft platform: land from above only
		if vel.y >= 0.0 and player.x > r2.position.x - 8.0 * S and player.x < r2.position.x + r2.size.x + 8.0 * S:
			var feet: float = player.y + PH * 0.5 * S
			if feet >= r2.position.y and feet <= r2.position.y + 34.0 * S:
				player.y = r2.position.y - PH * 0.5 * S
				vel.y = 0.0
				on_ground = true
				standing_cloud = c
		if standing_cloud != c:
			c["stand"] = maxf(0.0, float(c["stand"]) - delta * 0.7)
	if not standing_cloud.is_empty():
		standing_cloud["stand"] = float(standing_cloud["stand"]) + delta
		if float(standing_cloud["stand"]) > 0.85:
			standing_cloud["gone"] = true
			standing_cloud["respawn"] = 2.6
			standing_cloud["stand"] = 0.0
			on_ground = false
			play_sfx("pop", 0.8)
			burst(Rect2(standing_cloud["rect"]).get_center(), Color(1, 1, 1, 0.85), 14, 160.0)
	if on_ground:
		coyote = 0.12
	# keys + stars
	for k in keys:
		if not bool(k["got"]) and player.distance_to(Vector2(k["p"])) < 54.0 * S:
			k["got"] = true
			keys_got += 1
			add_score(80)
			play_sfx("match", 1.1)
			burst(Vector2(k["p"]), Color("#ffd166"), 16, 220.0)
			floater(Vector2(k["p"]) + Vector2(0, -36.0 * S), "KEY " + str(keys_got) + "/" + str(keys_total) + " +80", col("accent2"))
			if keys_got >= keys_total:
				floater(player + Vector2(0, -80.0 * S), "SKY GATE OPEN!", Color.WHITE)
				play_sfx("win", 1.2)
	for st in stars:
		if not bool(st["got"]) and player.distance_to(Vector2(st["p"])) < 46.0 * S:
			st["got"] = true
			stars_got += 1
			add_score(25)
			play_sfx("coin", 1.15)
			burst(Vector2(st["p"]), Color("#fff3c4"), 9, 150.0)
	# checkpoints on solid islands
	if on_ground and standing_cloud.is_empty():
		if player.x > world_w * 0.62 and checkpoint.x < world_w * 0.62:
			checkpoint = Vector2(player.x, player.y)
			floater(player + Vector2(0, -70.0 * S), "CHECKPOINT", col("accent2"))
			play_sfx("match")
		elif player.x > world_w * 0.34 and checkpoint.x < world_w * 0.34:
			checkpoint = Vector2(player.x, player.y)
			floater(player + Vector2(0, -70.0 * S), "CHECKPOINT", col("accent2"))
			play_sfx("match")
	if player.y > H + 80.0 * S:
		_hurt("You tumbled into the clouds below!")
		return
	# sky gate
	if player.x > goal_x and on_ground:
		if keys_got >= keys_total:
			var bonus: int = 200 + lives * 50 + stars_got * 5
			add_score(bonus)
			burst(player + Vector2(0, -80.0 * S), col("accent2"), 32, 360.0)
			if level >= 3:
				finish_game(true, "Through all 3 sky gates with " + str(stars_got) + " stars. The wind bows to you!", "Sky Gate Master!")
			else:
				finish_game(true, "Chain " + str(level) + " crossed! +" + str(bonus) + " bonus. Wilder winds ahead...", "Chain Crossed!")
			return
		else:
			player.x = goal_x
			if invuln <= 0.0:
				floater(player + Vector2(0, -76.0 * S), "LOCKED — " + str(keys_total - keys_got) + " KEY(S) LEFT", Color.WHITE)
				play_sfx("hit", 0.8)
				invuln = 1.2
	cam_x = clampf(lerpf(cam_x, player.x - W * 0.38, 1.0 - exp(-6.0 * delta)), 0.0, maxf(0.0, world_w - W))

func setup_demo() -> void:
	level = 2
	game_start()
	score = 460
	lives = 5
	invuln = 8.0
	# mid-glide between islands with a tailwind and streaks
	player = Vector2(1180.0 * S, 360.0 * S)
	vel = Vector2(380.0 * S, 120.0 * S)
	held_jump = true
	held_right = true
	wind = 320.0 * S
	wind_next = -300.0 * S
	wind_timer = 1.2 # forecast arrow flashing
	keys_got = 1
	if keys.size() > 0:
		keys[0]["got"] = true
	stars_got = 4
	for i in mini(4, stars.size()):
		stars[i]["got"] = true
	cam_x = clampf(player.x - W * 0.38, 0.0, maxf(0.0, world_w - W))

func draw_emblem(c: Vector2, r: float) -> void:
	_draw_island(Rect2(c + Vector2(-r * 0.95, r * 0.45), Vector2(r * 1.1, r * 0.3)))
	_draw_island(Rect2(c + Vector2(r * 0.35, r * 0.05), Vector2(r * 0.85, r * 0.26)))
	_draw_cloud_shape(c + Vector2(-r * 0.1, -r * 0.15), r * 0.55, 1.0)
	_draw_kid(c + Vector2(r * 0.1, -r * 0.62), r * 0.44, 1.0, true)
	# wind streaks
	for i in 3:
		var wy: float = c.y - r * 0.75 + float(i) * r * 0.34
		draw_line(Vector2(c.x - r * 1.05, wy), Vector2(c.x - r * 0.45, wy), Color(1, 1, 1, 0.75), r * 0.07)
		draw_line(Vector2(c.x + r * 0.55, wy + r * 0.1), Vector2(c.x + r * 1.05, wy + r * 0.1), Color(1, 1, 1, 0.6), r * 0.07)
	_draw_key(c + Vector2(r * 0.78, -r * 0.62), r * 0.3)

func _draw_key(p: Vector2, r: float) -> void:
	var bob: float = sin(time * 2.8 + p.x * 0.02) * r * 0.14
	var c: Vector2 = p + Vector2(0, bob)
	draw_circle(c, r * 1.35, Color(1, 0.82, 0.3, 0.25))
	draw_arc(c + Vector2(-r * 0.45, 0), r * 0.5, 0, TAU, 24, Color("#ffd166"), r * 0.3)
	draw_line(c + Vector2(-r * 0.05, 0), c + Vector2(r * 1.0, 0), Color("#ffd166"), r * 0.3)
	draw_line(c + Vector2(r * 0.65, 0), c + Vector2(r * 0.65, r * 0.45), Color("#ffd166"), r * 0.26)
	draw_line(c + Vector2(r * 1.0, 0), c + Vector2(r * 1.0, r * 0.55), Color("#f4b942"), r * 0.26)

func _draw_cloud_shape(c: Vector2, w: float, alpha: float) -> void:
	var colr := Color(1, 1, 1, alpha)
	draw_circle(c + Vector2(-w * 0.32, w * 0.06), w * 0.3, colr)
	draw_circle(c + Vector2(0, -w * 0.14), w * 0.4, colr)
	draw_circle(c + Vector2(w * 0.34, w * 0.05), w * 0.31, colr)
	rr(Rect2(c + Vector2(-w * 0.58, -w * 0.02), Vector2(w * 1.16, w * 0.34)), colr, w * 0.17)

func _draw_island(r: Rect2) -> void:
	# tapered rock underside
	var rock := PackedVector2Array([
		r.position + Vector2(6.0 * S, r.size.y * 0.5),
		r.position + Vector2(r.size.x - 6.0 * S, r.size.y * 0.5),
		r.position + Vector2(r.size.x * 0.72, r.size.y + 74.0 * S),
		r.position + Vector2(r.size.x * 0.5, r.size.y + 118.0 * S),
		r.position + Vector2(r.size.x * 0.28, r.size.y + 70.0 * S)])
	draw_colored_polygon(rock, Color("#8a6d55"))
	draw_colored_polygon(PackedVector2Array([
		r.position + Vector2(r.size.x * 0.5, r.size.y * 0.5),
		r.position + Vector2(r.size.x - 6.0 * S, r.size.y * 0.5),
		r.position + Vector2(r.size.x * 0.72, r.size.y + 74.0 * S),
		r.position + Vector2(r.size.x * 0.5, r.size.y + 118.0 * S)]), Color("#75593f"))
	rr(r, Color("#7a5c40"), 14.0 * S)
	rr(Rect2(r.position, Vector2(r.size.x, 16.0 * S)), Color("#4caf50"), 8.0 * S)
	rr(Rect2(r.position, Vector2(r.size.x, 8.0 * S)), Color("#66cc6a"), 5.0 * S)
	# grass tufts + flowers
	var gx: float = r.position.x + 30.0 * S
	var idx: int = 0
	while gx < r.position.x + r.size.x - 20.0 * S:
		draw_line(Vector2(gx, r.position.y + 2.0 * S), Vector2(gx - 5.0 * S, r.position.y - 13.0 * S), Color("#57cc7a"), 3.5 * S)
		draw_line(Vector2(gx + 9.0 * S, r.position.y + 2.0 * S), Vector2(gx + 14.0 * S, r.position.y - 11.0 * S), Color("#57cc7a"), 3.5 * S)
		if idx % 3 == 1:
			draw_circle(Vector2(gx + 22.0 * S, r.position.y - 6.0 * S), 6.0 * S, Color("#ff8fb3"))
			draw_circle(Vector2(gx + 22.0 * S, r.position.y - 6.0 * S), 2.6 * S, Color("#fff3c4"))
		gx += 82.0 * S
		idx += 1

func _draw_kid(p: Vector2, r: float, face: float, gliding_now: bool) -> void:
	# scarf (wings when gliding)
	var flap: float = sin(scarf_t * 9.0) * r * 0.16
	if gliding_now:
		var wing_l := PackedVector2Array([
			p + Vector2(-r * 0.2, -r * 0.55), p + Vector2(-r * 1.7, -r * 0.95 + flap), p + Vector2(-r * 1.45, -r * 0.25 + flap)])
		var wing_r := PackedVector2Array([
			p + Vector2(r * 0.2, -r * 0.55), p + Vector2(r * 1.7, -r * 0.95 - flap), p + Vector2(r * 1.45, -r * 0.25 - flap)])
		draw_colored_polygon(wing_l, Color("#ff8c42"))
		draw_colored_polygon(wing_r, Color("#ff9e57"))
	else:
		var tail := PackedVector2Array([
			p + Vector2(-face * r * 0.3, -r * 0.6),
			p + Vector2(-face * r * 1.25, -r * 0.35 + flap),
			p + Vector2(-face * r * 0.35, -r * 0.15)])
		draw_colored_polygon(tail, Color("#ff8c42"))
	# legs
	var kick: float = sin(scarf_t * 10.0) * r * 0.22
	draw_line(p + Vector2(-r * 0.24, r * 0.55), p + Vector2(-r * 0.3 + kick, r * 1.18), Color("#3d5a80"), r * 0.27)
	draw_line(p + Vector2(r * 0.24, r * 0.55), p + Vector2(r * 0.3 - kick, r * 1.18), Color("#46688f"), r * 0.27)
	draw_circle(p + Vector2(-r * 0.3 + kick, r * 1.22), r * 0.17, Color("#e4572e"))
	draw_circle(p + Vector2(r * 0.3 - kick, r * 1.22), r * 0.17, Color("#e4572e"))
	# body
	rr(Rect2(p + Vector2(-r * 0.52, -r * 0.5), Vector2(r * 1.04, r * 1.1)), Color("#2ec4b6"), r * 0.32)
	draw_line(p + Vector2(-r * 0.5, r * 0.05), p + Vector2(r * 0.5, r * 0.05), Color("#25a396"), r * 0.16)
	# arms
	var arm_y: float = -r * 0.75 if gliding_now else r * 0.25
	draw_line(p + Vector2(-r * 0.45, -r * 0.3), p + Vector2(-r * 0.95, arm_y), Color("#2ec4b6"), r * 0.24)
	draw_line(p + Vector2(r * 0.45, -r * 0.3), p + Vector2(r * 0.95, arm_y), Color("#2ec4b6"), r * 0.24)
	# head + cap + goggles
	draw_circle(p + Vector2(0, -r * 0.92), r * 0.54, Color("#ffe0bd"))
	var cap := PackedVector2Array()
	for i in 13:
		var a: float = PI + float(i) / 12.0 * PI
		cap.append(p + Vector2(cos(a) * r * 0.58, -r * 0.98 + sin(a) * r * 0.46))
	draw_colored_polygon(cap, Color("#e4572e"))
	draw_line(p + Vector2(face * r * 0.4, -r * 1.02), p + Vector2(face * r * 0.95, -r * 0.94), Color("#c94a24"), r * 0.16)
	draw_circle(p + Vector2(face * r * 0.24, -r * 0.9), r * 0.2, Color("#bfeaff"))
	draw_arc(p + Vector2(face * r * 0.24, -r * 0.9), r * 0.2, 0, TAU, 20, Color("#37474f"), r * 0.08)
	draw_circle(p + Vector2(face * r * 0.24, -r * 0.9), r * 0.08, Color("#263238"))
	draw_arc(p + Vector2(face * r * 0.18, -r * 0.66), r * 0.17, 0.15 * PI, 0.85 * PI, 12, Color("#8a5a2b"), r * 0.07)
	draw_circle(p + Vector2(face * r * 0.48, -r * 0.7), r * 0.13, Color(1, 0.6, 0.6, 0.55))

func game_draw() -> void:
	var off := Vector2(-cam_x, 0)
	# sun + distant islands + clouds (parallax)
	draw_circle(Vector2(150.0 * S, 118.0 * S), 52.0 * S, Color(1, 0.9, 0.5, 0.95))
	draw_circle(Vector2(150.0 * S, 118.0 * S), 78.0 * S, Color(1, 0.9, 0.5, 0.22))
	var pr := RandomNumberGenerator.new()
	pr.seed = 31337
	for i in 9:
		var ix: float = fmod(float(i) * 460.0 * S - cam_x * 0.25, W + 500.0 * S) - 250.0 * S
		var iy: float = (300.0 + pr.randf() * 260.0) * S
		_draw_island(Rect2(ix, iy, 190.0 * S, 24.0 * S))
	for i in 7:
		var cx2: float = fmod(float(i) * 380.0 * S - cam_x * 0.45 + time * (14.0 + wind * 0.05) * S, W + 420.0 * S) - 210.0 * S
		var cy2: float = (140.0 + pr.randf() * 200.0) * S
		_draw_cloud_shape(Vector2(cx2, cy2), 90.0 * S, 0.55)
	# wind streaks (visible gust direction)
	if absf(wind) > 40.0 * S:
		var dir: float = signf(wind)
		var speed: float = absf(wind) * 1.6
		for i in 14:
			var sx: float = fmod(float(i) * 197.0 * S + time * speed * dir, W + 260.0 * S) - 130.0 * S
			var sy: float = 130.0 * S + fmod(float(i) * 89.0 * S, H - 300.0 * S)
			var ln: float = (46.0 + absf(wind) * 0.12) * S
			draw_line(Vector2(sx, sy), Vector2(sx + dir * ln, sy), Color(1, 1, 1, 0.5), 4.0 * S)
			draw_line(Vector2(sx + dir * ln, sy), Vector2(sx + dir * (ln - 12.0 * S), sy - 7.0 * S), Color(1, 1, 1, 0.5), 4.0 * S)
	# sky gate goal
	var gate := Vector2(goal_x + 70.0 * S, 548.0 * S) + off
	var open_gate: bool = keys_got >= keys_total
	for sx in [-64.0, 64.0]:
		rr(Rect2(gate + Vector2(sx - 16.0, -250.0) * S, Vector2(32, 250) * S), Color("#f7f3e8"), 12.0 * S, Color("#d8c9a3"), 2)
		draw_circle(gate + Vector2(sx, -262) * S, 22.0 * S, Color("#ffd166"))
	rr(Rect2(gate + Vector2(-88, -300) * S, Vector2(176, 44) * S), Color("#f7f3e8"), 16.0 * S, Color("#d8c9a3"), 2)
	if open_gate:
		var glow: float = 0.3 + 0.14 * sin(time * 3.2)
		rr(Rect2(gate + Vector2(-48, -256) * S, Vector2(96, 256) * S), Color(1, 0.9, 0.45, glow), 20.0 * S)
	else:
		for i in 4:
			var bx: float = gate.x - 36.0 * S + float(i) * 24.0 * S
			draw_line(Vector2(bx, gate.y - 256.0 * S), Vector2(bx, gate.y), Color("#8a7355"), 8.0 * S)
		draw_circle(gate + Vector2(0, -140) * S, 30.0 * S, Color("#546e7a"))
		draw_circle(gate + Vector2(0, -150) * S, 11.0 * S, Color("#263238"))
		rr(Rect2(gate + Vector2(-6, -150) * S, Vector2(12, 30) * S), Color("#263238"), 5.0 * S)
	text_center("SKY GATE" if open_gate else "SKY GATE 🔒", gate + Vector2(0, -326) * S, 26.0 * S, Color.WHITE, 320.0 * S)
	# islands
	for p in islands:
		var r: Rect2 = p
		var dr := Rect2(r.position + off, r.size)
		if dr.position.x + dr.size.x < -60.0 or dr.position.x > W + 60.0:
			continue
		_draw_island(dr)
	# cloud platforms (fade as you stand)
	for c in clouds:
		var r2: Rect2 = c["rect"]
		var dr2 := Rect2(r2.position + off, r2.size)
		if dr2.position.x + dr2.size.x < -60.0 or dr2.position.x > W + 60.0:
			continue
		if bool(c["gone"]):
			var a: float = 0.16 + 0.1 * sin(time * 5.0)
			_draw_cloud_shape(dr2.get_center(), dr2.size.x * 0.52, a)
		else:
			var fade: float = 1.0 - float(c["stand"]) / 0.85 * 0.55
			var wob: float = sin(time * 2.4 + r2.position.x * 0.01) * 3.0 * S
			_draw_cloud_shape(dr2.get_center() + Vector2(0, wob), dr2.size.x * 0.52, 0.96 * fade)
	# keys + stars
	for k in keys:
		if bool(k["got"]):
			continue
		var kp: Vector2 = Vector2(k["p"]) + off
		if kp.x < -70.0 or kp.x > W + 70.0:
			continue
		_draw_key(kp, 26.0 * S)
	for st in stars:
		if bool(st["got"]):
			continue
		var sp: Vector2 = Vector2(st["p"]) + off + Vector2(0, sin(time * 3.0 + Vector2(st["p"]).x * 0.02) * 5.0 * S)
		if sp.x < -50.0 or sp.x > W + 50.0:
			continue
		var pts := PackedVector2Array()
		for i in 10:
			var a: float = -PI / 2.0 + float(i) * PI / 5.0 + sin(time * 2.0) * 0.15
			var rad: float = (17.0 if i % 2 == 0 else 8.0) * S
			pts.append(sp + Vector2(cos(a), sin(a)) * rad)
		draw_colored_polygon(pts, Color("#ffd60a"))
	# player
	if invuln <= 0.0 or fmod(time * 9.0, 1.0) < 0.65:
		_draw_kid(player + off, 29.0 * S, facing, gliding)
	hud("SCORE  " + str(score), "CHAIN  " + str(level) + "/3")
	var hearts: String = ""
	for i in maxi(lives, 0):
		hearts += "♥ "
	chip(Rect2(margin(), top_y() + 66.0 * S, 330.0 * S, 48.0 * S),
		hearts + " KEYS " + str(keys_got) + "/" + str(keys_total) + "  ★" + str(stars_got), 23.0)
	_draw_wind_arrow()
	_draw_controls()

func _draw_wind_arrow() -> void:
	# forecast: flashing arrow = next gust; solid = current wind
	var forecasting: bool = wind_timer < 1.6
	var shown: float = wind_next if forecasting else wind
	var cx: float = W / 2.0
	var cy: float = top_y() + 92.0 * S
	chip(Rect2(cx - 150.0 * S, cy - 26.0 * S, 300.0 * S, 52.0 * S), "", 24.0)
	var label: String = "WIND NEXT" if forecasting else "WIND"
	text_left(label, Vector2(cx - 138.0 * S, cy), 21.0 * S, Color(1, 1, 1, 0.9))
	if absf(shown) < 40.0 * S:
		text_center("CALM", Vector2(cx + 62.0 * S, cy), 24.0 * S, Color("#bfeaff"), 170.0 * S)
	else:
		var dir: float = signf(shown)
		var strong: bool = absf(shown) > 330.0 * S
		var colr: Color = Color("#ff8c42") if forecasting and fmod(time * 6.0, 1.0) < 0.6 else Color.WHITE
		var ax: float = cx + 30.0 * S
		var ln: float = (64.0 if strong else 44.0) * S
		draw_line(Vector2(ax, cy), Vector2(ax + dir * ln, cy), colr, 8.0 * S)
		draw_colored_polygon(PackedVector2Array([
			Vector2(ax + dir * (ln + 20.0 * S), cy),
			Vector2(ax + dir * ln, cy - 13.0 * S),
			Vector2(ax + dir * ln, cy + 13.0 * S)]), colr)
		if strong:
			text_center("!", Vector2(ax + dir * (ln + 38.0 * S), cy), 30.0 * S, colr, 40.0 * S)

func _draw_controls() -> void:
	var b: Dictionary = _btn_rects()
	var specs: Array = [["left", "◀", held_left], ["right", "▶", held_right], ["jump", "JUMP/GLIDE", held_jump]]
	for sp in specs:
		var r: Rect2 = b[sp[0]]
		var on: bool = bool(sp[2])
		draw_circle(r.get_center(), r.size.x * 0.5, Color(col("accent"), 0.8) if on else Color(0, 0, 0, 0.34))
		draw_arc(r.get_center(), r.size.x * 0.5, 0, TAU, 40, Color(1, 1, 1, 0.6), 3.0 * S)
		text_center(str(sp[1]), r.get_center(), (21.0 if sp[0] == "jump" else 40.0) * S, Color.WHITE, r.size.x + 30.0 * S)
