extends "res://scripts/framework.gd"
# Cave Explorer Grapple — hook anchor rings, swing the pendulum, fling to the exit.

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
var platforms: Array = [] # Rect2 rock ledges
var anchors: Array = [] # Vector2 ring positions
var relics: Array = [] # {p, got}
var spikes: Array = [] # Rect2
var goal_x: float = 3000.0
var checkpoint := Vector2.ZERO
var relics_got: int = 0
var relics_total: int = 0
var hooked: bool = false
var hook_point := Vector2.ZERO
var rope_len: float = 0.0
var hook_fly: float = 0.0 # >0 while hook projectile travels
var hook_from := Vector2.ZERO
var held_left: bool = false
var held_right: bool = false
var held_jump: bool = false
var held_hook: bool = false
var aim_active: bool = false
var swing_t: float = 0.0

const PW: float = 34.0
const PH: float = 48.0
const HOOK_RANGE: float = 520.0

func config() -> Dictionary:
	return {
		"title": "Cave Explorer Grapple",
		"tagline": "Hook, swing and fling through the torch-lit deep!",
		"howto": "Hold ◀ ▶ to run, tap JUMP to hop. Press and HOLD anywhere in the cave (or hold HOOK) to fire your grapple at the nearest glowing anchor ring — then swing like a pendulum! Pump with ◀ ▶ to swing higher, and RELEASE at the top of the arc to fling yourself across pits.\n\nCollect golden relics, avoid the spike beds, and reach the sunlit exit arch. Three caverns, each deeper than the last.",
		"seed": 18888, "sfx_base": 392.0,
		"music_notes": [392.0, 466.2, 523.3, 466.2, 392.0, 349.2, 392.0, 293.7],
		"palette": {"bg_top": Color("#14100e"), "bg_bottom": Color("#2e2118"), "accent": Color("#ff9f1c"), "accent2": Color("#ffd166"), "panel": Color("#1f1712")},
		"over_demo": "The spikes got you in cavern 2. Release the rope at the arc's peak!",
	}

func _floor_y() -> float:
	return H - 92.0 * S

func _plat(x: float, y: float, w: float) -> void:
	platforms.append(Rect2(x * S, y * S, w * S, 30.0 * S))

func _anchor(x: float, y: float) -> void:
	anchors.append(Vector2(x * S, y * S))

func _relic(x: float, y: float) -> void:
	relics.append({"p": Vector2(x * S, y * S), "got": false})

func _spikes(x: float, y: float, w: float) -> void:
	spikes.append(Rect2(x * S, y * S, w * S, 24.0 * S))

func _build_level() -> void:
	platforms.clear()
	anchors.clear()
	relics.clear()
	spikes.clear()
	var fy: float = _floor_y() / S
	var lv: int = ((level - 1) % 3) + 1
	if lv == 1:
		world_w = 3000.0 * S
		_plat(-60, fy, 520)
		_plat(980, fy, 380)
		_plat(1560, fy - 110, 300)
		_plat(2060, fy, 420)
		_plat(2660, fy, 460)
		_anchor(700, 210)
		_anchor(1420, 190)
		_anchor(1920, 200)
		_anchor(2540, 210)
		_relic(700, 420)
		_relic(1170, fy - 130)
		_relic(1710, fy - 230)
		_relic(2270, fy - 140)
		_relic(2540, 430)
		_spikes(2160, fy - 24, 150)
	elif lv == 2:
		world_w = 3400.0 * S
		_plat(-60, fy, 440)
		_plat(900, fy - 90, 300)
		_plat(1420, fy, 340)
		_plat(1980, fy - 140, 280)
		_plat(2480, fy, 360)
		_plat(3040, fy - 80, 480)
		_anchor(640, 200)
		_anchor(1310, 180)
		_anchor(1870, 190)
		_anchor(2370, 180)
		_anchor(2940, 200)
		_relic(640, 410)
		_relic(1050, fy - 220)
		_relic(1590, fy - 150)
		_relic(2120, fy - 270)
		_relic(2940, 420)
		_relic(3260, fy - 210)
		_spikes(1500, fy - 24, 170)
		_spikes(2560, fy - 24, 160)
	else:
		world_w = 3700.0 * S
		_plat(-60, fy, 400)
		_plat(860, fy - 120, 260)
		_plat(1340, fy, 300)
		_plat(1860, fy - 150, 260)
		_plat(2340, fy, 320)
		_plat(2880, fy - 120, 280)
		_plat(3360, fy, 480)
		_anchor(600, 190)
		_anchor(1230, 175)
		_anchor(1750, 185)
		_anchor(2230, 175)
		_anchor(2770, 185)
		_anchor(3260, 195)
		_relic(600, 400)
		_relic(990, fy - 250)
		_relic(1490, fy - 150)
		_relic(1990, fy - 280)
		_relic(2770, 410)
		_relic(3020, fy - 250)
		_spikes(1400, fy - 24, 180)
		_spikes(2420, fy - 24, 170)
		_spikes(3440, fy - 24, 140)
	goal_x = world_w - 180.0 * S
	relics_total = relics.size()

func game_start() -> void:
	lives = 3
	invuln = 0.0
	relics_got = 0
	hooked = false
	hook_fly = 0.0
	held_left = false
	held_right = false
	held_jump = false
	held_hook = false
	aim_active = false
	_build_level()
	checkpoint = Vector2(130.0 * S, _floor_y() - 60.0 * S)
	player = checkpoint
	vel = Vector2.ZERO
	cam_x = 0.0
	set_hint("Hold the cave (or HOOK) to grapple a ring — release to fling!")

func _respawn() -> void:
	player = checkpoint
	vel = Vector2.ZERO
	hooked = false
	invuln = 1.6

func _hurt(why: String) -> void:
	if invuln > 0.0:
		return
	lives -= 1
	add_shake(9.0)
	play_sfx("hit")
	burst(player, Color("#ff9f1c"), 16, 270.0)
	if lives <= 0:
		finish_game(false, why + " You found " + str(relics_got) + " relics in cavern " + str(level) + ".")
	else:
		floater(player + Vector2(0, -56.0 * S), "OUCH! ♥ " + str(lives), Color("#ff8fa3"))
		_respawn()

func _btn_rects() -> Dictionary:
	var by: float = bottom_y() - 118.0 * S
	return {
		"left": Rect2(margin(), by, 104.0 * S, 104.0 * S),
		"right": Rect2(margin() + 120.0 * S, by, 104.0 * S, 104.0 * S),
		"jump": Rect2(W - margin() - 252.0 * S, by, 112.0 * S, 104.0 * S),
		"hook": Rect2(W - margin() - 124.0 * S, by - 14.0 * S, 124.0 * S, 118.0 * S),
	}

func _fire_hook(aim_world: Vector2) -> void:
	# nearest anchor to the aim point that is within range of the player
	var best := Vector2.ZERO
	var best_d: float = 1e9
	for a in anchors:
		var ap: Vector2 = a
		if player.distance_to(ap) <= HOOK_RANGE * S and ap.y < player.y + 40.0 * S:
			var d: float = ap.distance_to(aim_world)
			if d < best_d:
				best_d = d
				best = ap
	if best_d < 1e8:
		hook_point = best
		hook_from = player
		hook_fly = 0.16
		play_sfx("shoot", 1.3)
	else:
		play_sfx("click", 0.7)
		floater(player + Vector2(0, -64.0 * S), "NO RING IN RANGE", Color(1, 1, 1, 0.85))

func _release_hook() -> void:
	if hooked:
		hooked = false
		# fling boost along current velocity
		if vel.length() > 200.0 * S:
			vel *= 1.12
		play_sfx("pop", 1.2)
		burst(player, Color("#ffd166"), 8, 150.0)
	hook_fly = 0.0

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
	elif Rect2(b["hook"]).has_point(pos):
		held_hook = true
		aim_active = true
		_fire_hook(player + Vector2(facing * 300.0 * S, -260.0 * S))
	elif pos.y < bottom_y() - 150.0 * S:
		aim_active = true
		held_hook = true
		_fire_hook(pos + Vector2(cam_x, 0))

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
	elif Rect2(b["jump"]).grow(30.0 * S).has_point(pos):
		held_jump = false
	elif aim_active:
		aim_active = false
		held_hook = false
		_release_hook()

func game_key(keycode: int, pressed: bool) -> void:
	if pressed and (keycode == KEY_SPACE or keycode == KEY_UP or keycode == KEY_W):
		jump_buffer = 0.14
	if pressed and keycode == KEY_F:
		held_hook = true
		aim_active = true
		_fire_hook(player + Vector2(facing * 300.0 * S, -260.0 * S))
	if not pressed and keycode == KEY_F:
		held_hook = false
		aim_active = false
		_release_hook()

func _player_rect() -> Rect2:
	return Rect2(player - Vector2(PW, PH) * 0.5 * S, Vector2(PW, PH) * S)

func game_update(delta: float) -> void:
	invuln = maxf(0.0, invuln - delta)
	coyote = maxf(0.0, coyote - delta)
	jump_buffer = maxf(0.0, jump_buffer - delta)
	swing_t += delta
	var move: float = 0.0
	if held_left or Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		move -= 1.0
	if held_right or Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		move += 1.0
	if move != 0.0:
		facing = move
	# hook projectile arrives -> attach
	if hook_fly > 0.0:
		hook_fly -= delta
		if hook_fly <= 0.0 and held_hook:
			hooked = true
			rope_len = clampf(player.distance_to(hook_point), 130.0 * S, HOOK_RANGE * S)
			play_sfx("match", 1.2)
			burst(hook_point, Color("#ffd166"), 10, 160.0)
			add_score(5)
	if hooked:
		# pendulum: gravity + pump, then constrain to rope length
		vel.y += 1650.0 * S * delta
		var to_anchor: Vector2 = (hook_point - player).normalized()
		var tangent := Vector2(-to_anchor.y, to_anchor.x)
		if tangent.x * move < 0.0:
			tangent = -tangent
		if move != 0.0:
			vel += tangent * 950.0 * S * delta
		# reel in slowly for lift
		rope_len = maxf(120.0 * S, rope_len - 26.0 * S * delta)
		player += vel * delta
		var offset: Vector2 = player - hook_point
		if offset.length() > rope_len:
			offset = offset.normalized() * rope_len
			player = hook_point + offset
			var radial: Vector2 = offset.normalized()
			vel -= radial * vel.dot(radial)
		on_ground = false
	else:
		var accel: float = 2600.0 * S if on_ground else 1650.0 * S
		if on_ground or absf(vel.x) < 380.0 * S:
			vel.x = move_toward(vel.x, move * 360.0 * S, accel * delta)
		elif move != 0.0:
			vel.x += move * 500.0 * S * delta # air steer after a fling
		vel.y += 1650.0 * S * delta
		vel.y = minf(vel.y, 1180.0 * S)
		if jump_buffer > 0.0 and (on_ground or coyote > 0.0):
			vel.y = -800.0 * S
			on_ground = false
			coyote = 0.0
			jump_buffer = 0.0
			play_sfx("bounce", 1.05)
		player.x += vel.x * delta
		player.y += vel.y * delta
	player.x = clampf(player.x, 30.0 * S, world_w - 30.0 * S)
	# platform collision (axis resolve, works for swing landings too)
	var was_ground: bool = on_ground
	on_ground = false
	for p in platforms:
		var r: Rect2 = p
		if _player_rect().intersects(r):
			var overlap_top: float = (player.y + PH * 0.5 * S) - r.position.y
			var overlap_bot: float = (r.position.y + r.size.y) - (player.y - PH * 0.5 * S)
			var overlap_left: float = (player.x + PW * 0.5 * S) - r.position.x
			var overlap_right: float = (r.position.x + r.size.x) - (player.x - PW * 0.5 * S)
			var m: float = minf(minf(overlap_top, overlap_bot), minf(overlap_left, overlap_right))
			if m == overlap_top and vel.y >= -60.0 * S:
				player.y = r.position.y - PH * 0.5 * S
				vel.y = 0.0
				on_ground = true
				if hooked and absf(vel.x) < 90.0 * S:
					_release_hook()
			elif m == overlap_bot:
				player.y = r.position.y + r.size.y + PH * 0.5 * S
				vel.y = maxf(vel.y, 0.0)
			elif m == overlap_left:
				player.x = r.position.x - PW * 0.5 * S
				vel.x = minf(vel.x, 0.0)
			else:
				player.x = r.position.x + r.size.x + PW * 0.5 * S
				vel.x = maxf(vel.x, 0.0)
	if on_ground:
		coyote = 0.12
		if not was_ground:
			burst(player + Vector2(0, PH * 0.5 * S), Color(0.8, 0.7, 0.55, 0.7), 6, 110.0)
	# spikes
	for sp in spikes:
		if _player_rect().intersects(Rect2(sp).grow(-10.0 * S)):
			_hurt("Spiked in the dark!")
			return
	# relics
	for rl in relics:
		if not bool(rl["got"]) and player.distance_to(Vector2(rl["p"])) < 52.0 * S:
			rl["got"] = true
			relics_got += 1
			add_score(60)
			play_sfx("coin", 0.9)
			burst(Vector2(rl["p"]), Color("#ffd166"), 16, 220.0)
			floater(Vector2(rl["p"]) + Vector2(0, -34.0 * S), "RELIC +60", col("accent2"))
	# checkpoints on safe ground
	if on_ground:
		if player.x > world_w * 0.64 and checkpoint.x < world_w * 0.64:
			checkpoint = Vector2(player.x, player.y)
			floater(player + Vector2(0, -70.0 * S), "CHECKPOINT", col("accent2"))
			play_sfx("match")
		elif player.x > world_w * 0.36 and checkpoint.x < world_w * 0.36:
			checkpoint = Vector2(player.x, player.y)
			floater(player + Vector2(0, -70.0 * S), "CHECKPOINT", col("accent2"))
			play_sfx("match")
	if player.y > H + 90.0 * S:
		_hurt("You fell into the chasm!")
		return
	if player.x > goal_x and on_ground:
		var bonus: int = 200 + lives * 50 + relics_got * 10
		add_score(bonus)
		burst(player + Vector2(0, -80.0 * S), col("accent2"), 30, 340.0)
		if level >= 3:
			finish_game(true, "You escaped all 3 caverns with " + str(relics_got) + " relics. Daylight never looked so good!", "Escaped the Deep!")
		else:
			finish_game(true, "Cavern " + str(level) + " cleared! +" + str(bonus) + " bonus. The next cave is deeper...", "Cavern Clear!")
		return
	cam_x = clampf(lerpf(cam_x, player.x - W * 0.4, 1.0 - exp(-6.0 * delta)), 0.0, maxf(0.0, world_w - W))

func setup_demo() -> void:
	level = 2
	game_start()
	score = 380
	lives = 5
	invuln = 8.0
	# mid-swing over the first chasm
	hook_point = Vector2(640.0 * S, 200.0 * S)
	hooked = true
	held_hook = true
	aim_active = true
	rope_len = 330.0 * S
	player = hook_point + Vector2(-190.0 * S, 268.0 * S)
	vel = Vector2(430.0 * S, 60.0 * S)
	relics_got = 2
	for i in mini(2, relics.size()):
		relics[i]["got"] = true
	held_right = true
	cam_x = clampf(player.x - W * 0.4, 0.0, maxf(0.0, world_w - W))

func draw_emblem(c: Vector2, r: float) -> void:
	# rock arch
	draw_arc(c, r * 0.95, PI, TAU, 32, Color("#5d4a36"), r * 0.22)
	for i in 5:
		var sx: float = c.x - r * 0.8 + float(i) * r * 0.4
		draw_colored_polygon(PackedVector2Array([
			Vector2(sx - r * 0.11, c.y - r * 0.72), Vector2(sx + r * 0.11, c.y - r * 0.72), Vector2(sx, c.y - r * 0.34)]), Color("#6e5840"))
	# anchor ring + rope + explorer swinging
	var ring := c + Vector2(r * 0.15, -r * 0.78)
	draw_arc(ring, r * 0.17, 0, TAU, 24, Color("#ffd166"), r * 0.07)
	var hand := c + Vector2(-r * 0.35, r * 0.05)
	draw_line(ring, hand, Color("#e8dcc3"), r * 0.05)
	_draw_explorer(c + Vector2(-r * 0.42, r * 0.32), r * 0.5, 1.0, true)
	# torch glow + relic
	draw_circle(c + Vector2(r * 0.72, r * 0.55), r * 0.3, Color(1, 0.62, 0.15, 0.3))
	_draw_relic(c + Vector2(r * 0.72, r * 0.62), r * 0.3)

func _draw_relic(p: Vector2, r: float) -> void:
	var bob: float = sin(time * 2.6 + p.x * 0.02) * r * 0.12
	var c: Vector2 = p + Vector2(0, bob)
	draw_circle(c, r * 1.25, Color(1, 0.82, 0.3, 0.22))
	# golden idol: head + body
	draw_circle(c + Vector2(0, -r * 0.55), r * 0.42, Color("#ffd166"))
	rr(Rect2(c + Vector2(-r * 0.45, -r * 0.2), Vector2(r * 0.9, r * 0.95)), Color("#f4b942"), r * 0.25)
	draw_circle(c + Vector2(-r * 0.16, -r * 0.6), r * 0.09, Color("#7a4a12"))
	draw_circle(c + Vector2(r * 0.16, -r * 0.6), r * 0.09, Color("#7a4a12"))
	draw_circle(c + Vector2(0, r * 0.22), r * 0.17, Color("#ff5d5d"))
	draw_arc(c + Vector2(0, -r * 0.42), r * 0.2, 0.15 * PI, 0.85 * PI, 12, Color("#7a4a12"), r * 0.07)

func _draw_explorer(p: Vector2, r: float, face: float, swinging: bool) -> void:
	var lean: float = clampf(vel.x / 1600.0, -0.35, 0.35) if swinging else 0.0
	draw_circle(p + Vector2(0, r * 1.05), r * 0.7, Color(0, 0, 0, 0.25))
	# legs (trailing when swinging)
	var leg_back: Vector2 = p + Vector2(-face * r * 0.55 - lean * r, r * 1.15)
	var leg_fwd: Vector2 = p + Vector2(face * r * 0.35 - lean * r * 0.5, r * 1.2)
	draw_line(p + Vector2(-r * 0.22, r * 0.55), leg_back, Color("#5d4a36"), r * 0.26)
	draw_line(p + Vector2(r * 0.22, r * 0.55), leg_fwd, Color("#6e5840"), r * 0.26)
	draw_circle(leg_back, r * 0.17, Color("#3e2f22"))
	draw_circle(leg_fwd, r * 0.17, Color("#3e2f22"))
	# body + backpack
	rr(Rect2(p + Vector2(-r * 0.52, -r * 0.45), Vector2(r * 1.04, r * 1.05)), Color("#c96f2e"), r * 0.3)
	rr(Rect2(p + Vector2(-face * r * 0.85 - r * 0.22, -r * 0.35), Vector2(r * 0.45, r * 0.8)), Color("#7a8b3d"), r * 0.16)
	draw_line(p + Vector2(-r * 0.5, r * 0.1), p + Vector2(r * 0.5, r * 0.1), Color("#8a4f1d"), r * 0.14)
	# arm up to rope / forward
	var hand: Vector2 = p + Vector2(face * r * 0.55, -r * 1.05) if swinging else p + Vector2(face * r * 0.8, r * 0.1)
	draw_line(p + Vector2(face * r * 0.4, -r * 0.3), hand, Color("#c96f2e"), r * 0.24)
	draw_circle(hand, r * 0.16, Color("#ffe0bd"))
	# head + helmet with lamp
	draw_circle(p + Vector2(0, -r * 0.85), r * 0.52, Color("#ffe0bd"))
	var helm := PackedVector2Array()
	for i in 13:
		var a: float = PI + float(i) / 12.0 * PI
		helm.append(p + Vector2(cos(a) * r * 0.6, -r * 0.9 + sin(a) * r * 0.48))
	draw_colored_polygon(helm, Color("#ffb300"))
	rr(Rect2(p + Vector2(-r * 0.66, -r * 0.98), Vector2(r * 1.32, r * 0.16)), Color("#e09a00"), r * 0.07)
	var lamp: Vector2 = p + Vector2(face * r * 0.45, -r * 1.18)
	draw_circle(lamp, r * 0.3, Color(1, 0.9, 0.5, 0.35))
	draw_circle(lamp, r * 0.14, Color("#fff3c4"))
	draw_circle(p + Vector2(face * r * 0.28, -r * 0.82), r * 0.09, Color("#263238"))
	draw_arc(p + Vector2(face * r * 0.2, -r * 0.64), r * 0.16, 0.15 * PI, 0.85 * PI, 12, Color("#8a5a2b"), r * 0.07)

func game_draw() -> void:
	var off := Vector2(-cam_x, 0)
	# cave backdrop: stalactites + rock strata (parallax)
	var pr := RandomNumberGenerator.new()
	pr.seed = 777
	for i in 16:
		var sx: float = fmod(float(i) * 230.0 * S - cam_x * 0.4, W + 460.0 * S) - 230.0 * S
		var sl: float = (70.0 + pr.randf() * 130.0) * S
		draw_colored_polygon(PackedVector2Array([
			Vector2(sx - 34.0 * S, 0), Vector2(sx + 34.0 * S, 0), Vector2(sx, sl)]), Color(0, 0, 0, 0.3))
	for i in 4:
		var yy: float = H * (0.3 + 0.18 * float(i))
		draw_line(Vector2(0, yy), Vector2(W, yy + 26.0 * S), Color(1, 1, 1, 0.035), 22.0 * S)
	# exit arch with daylight
	var exit_p := Vector2(goal_x + 80.0 * S, _floor_y()) + off
	draw_circle(exit_p + Vector2(0, -150) * S, 150.0 * S, Color(1, 0.95, 0.7, 0.16))
	rr(Rect2(exit_p + Vector2(-62, -250) * S, Vector2(124, 250) * S), Color("#fff3c4"), 58.0 * S)
	rr(Rect2(exit_p + Vector2(-46, -234) * S, Vector2(92, 234) * S), Color("#ffe9a3"), 44.0 * S)
	draw_arc(exit_p + Vector2(0, -188) * S, 62.0 * S, PI, TAU, 28, Color("#8a6d4a"), 16.0 * S)
	text_center("EXIT", exit_p + Vector2(0, -278) * S, 28.0 * S, Color("#ffe9a3"), 220.0 * S)
	for k in 6:
		var a: float = -0.5 + float(k) * 0.2 + sin(time * 1.4) * 0.02
		draw_line(exit_p + Vector2(0, -170) * S, exit_p + Vector2(sin(a) * 190.0, -170.0 - cos(a) * 150.0) * S, Color(1, 0.95, 0.7, 0.18), 7.0 * S)
	# platforms (rock ledges with torch posts)
	for i in platforms.size():
		var r: Rect2 = platforms[i]
		var dr := Rect2(r.position + off, r.size)
		if dr.position.x + dr.size.x < -40.0 or dr.position.x > W + 40.0:
			continue
		var rock := PackedVector2Array([
			dr.position, dr.position + Vector2(dr.size.x, 0),
			dr.position + Vector2(dr.size.x - 26.0 * S, dr.size.y + 66.0 * S),
			dr.position + Vector2(dr.size.x * 0.55, dr.size.y + 96.0 * S),
			dr.position + Vector2(30.0 * S, dr.size.y + 60.0 * S)])
		draw_colored_polygon(rock, Color("#4a3826"))
		rr(dr, Color("#6e5840"), 10.0 * S)
		rr(Rect2(dr.position, Vector2(dr.size.x, 11.0 * S)), Color("#8a7355"), 6.0 * S)
		if i % 2 == 0:
			var torch_p := Vector2(dr.position.x + dr.size.x - 34.0 * S, dr.position.y)
			draw_line(torch_p, torch_p + Vector2(0, -44.0 * S), Color("#5d4a36"), 7.0 * S)
			var fl: float = 1.0 + 0.18 * sin(time * 11.0 + float(i) * 2.3)
			draw_circle(torch_p + Vector2(0, -58.0 * S), 44.0 * S * fl, Color(1, 0.62, 0.15, 0.2))
			draw_circle(torch_p + Vector2(0, -56.0 * S), 15.0 * S * fl, Color("#ff9f1c"))
			draw_circle(torch_p + Vector2(0, -60.0 * S), 8.0 * S * fl, Color("#ffe9a3"))
	# spikes
	for sp in spikes:
		var r2: Rect2 = sp
		var base_y: float = r2.position.y + r2.size.y
		var tx: float = r2.position.x + off.x
		while tx < r2.position.x + off.x + r2.size.x:
			draw_colored_polygon(PackedVector2Array([
				Vector2(tx, base_y), Vector2(tx + 14.0 * S, base_y - 40.0 * S), Vector2(tx + 28.0 * S, base_y)]), Color("#b0bec5"))
			draw_line(Vector2(tx + 14.0 * S, base_y - 40.0 * S), Vector2(tx + 14.0 * S, base_y - 8.0 * S), Color("#eceff1"), 3.0 * S)
			tx += 28.0 * S
	# anchors
	for a in anchors:
		var ap: Vector2 = Vector2(a) + off
		if ap.x < -80.0 or ap.x > W + 80.0:
			continue
		var in_range: bool = player.distance_to(Vector2(a)) <= HOOK_RANGE * S
		var pulse: float = 0.6 + 0.4 * sin(time * 3.4 + Vector2(a).x * 0.01)
		draw_line(ap + Vector2(0, -90.0 * S), ap, Color("#5d4a36"), 6.0 * S)
		draw_circle(ap, 30.0 * S, Color(1, 0.82, 0.3, 0.18 * pulse + (0.14 if in_range else 0.0)))
		draw_arc(ap, 20.0 * S, 0, TAU, 28, Color("#ffd166") if in_range else Color("#9a8256"), 7.0 * S)
		draw_circle(ap, 6.0 * S, Color("#ffd166") if in_range else Color("#9a8256"))
	# relics
	for rl in relics:
		if bool(rl["got"]):
			continue
		var rp: Vector2 = Vector2(rl["p"]) + off
		if rp.x < -70.0 or rp.x > W + 70.0:
			continue
		_draw_relic(rp, 26.0 * S)
	# rope
	var hand_p: Vector2 = player + off + Vector2(facing * 15.0 * S, -30.0 * S)
	if hooked:
		var hp: Vector2 = hook_point + off
		var sag: Vector2 = (hand_p + hp) * 0.5 + Vector2(0, 6.0 * S)
		draw_line(hand_p, sag, Color("#e8dcc3"), 4.5 * S)
		draw_line(sag, hp, Color("#e8dcc3"), 4.5 * S)
		draw_arc(hp, 13.0 * S, 0, TAU, 20, Color.WHITE, 4.0 * S)
	elif hook_fly > 0.0:
		var t: float = 1.0 - hook_fly / 0.16
		var tip: Vector2 = (hook_from + off).lerp(hook_point + off, t)
		draw_line(hand_p, tip, Color("#e8dcc3"), 4.0 * S)
		draw_circle(tip, 8.0 * S, Color("#ffd166"))
	# player + lamp glow
	draw_circle(player + off + Vector2(facing * 30.0 * S, -34.0 * S), 120.0 * S, Color(1, 0.85, 0.45, 0.1))
	if invuln <= 0.0 or fmod(time * 9.0, 1.0) < 0.65:
		_draw_explorer(player + off, 29.0 * S, facing, hooked or not on_ground)
	var prog: float = clampf(player.x / goal_x, 0.0, 1.0)
	rr(Rect2(W / 2.0 - 170.0 * S, top_y() + 64.0 * S, 340.0 * S, 14.0 * S), Color(0, 0, 0, 0.45), 7.0 * S)
	rr(Rect2(W / 2.0 - 170.0 * S, top_y() + 64.0 * S, 340.0 * S * prog, 14.0 * S), col("accent2"), 7.0 * S)
	hud("SCORE  " + str(score), "CAVE  " + str(level) + "/3")
	var hearts: String = ""
	for i in maxi(lives, 0):
		hearts += "♥ "
	chip(Rect2(margin(), top_y() + 66.0 * S, 320.0 * S, 48.0 * S), hearts + " RELICS " + str(relics_got) + "/" + str(relics_total), 23.0)
	_draw_controls()

func _draw_controls() -> void:
	var b: Dictionary = _btn_rects()
	var specs: Array = [["left", "◀", held_left], ["right", "▶", held_right], ["jump", "JUMP", held_jump], ["hook", "HOOK", held_hook]]
	for sp in specs:
		var r: Rect2 = b[sp[0]]
		var on: bool = bool(sp[2])
		draw_circle(r.get_center(), r.size.x * 0.5, Color(col("accent"), 0.8) if on else Color(0, 0, 0, 0.42))
		draw_arc(r.get_center(), r.size.x * 0.5, 0, TAU, 40, Color(1, 1, 1, 0.55), 3.0 * S)
		text_center(str(sp[1]), r.get_center(), (25.0 if str(sp[1]).length() > 1 else 40.0) * S, Color.WHITE, r.size.x)
