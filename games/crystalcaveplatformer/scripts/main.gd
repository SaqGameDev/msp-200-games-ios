extends "res://scripts/framework.gd"
# Crystal Cave Platformer — run/jump, moving platforms, switches open crystal gates.

var player_pos := Vector2(120, 400) # feet-center
var vel := Vector2.ZERO
var facing: float = 1.0
var on_ground: bool = false
var coyote: float = 0.0
var jump_buffer: float = 0.0
var ground_mover: Dictionary = {}
var lives: int = 3
var crystals_got: int = 0
var crystals_total: int = 0
var checkpoint := Vector2(120, 400)
var checkpoint_on: bool = false
var invuln: float = 0.0
var cam_x: float = 0.0
var world_w: float = 2600.0
var run_t: float = 0.0
var held: Dictionary = {} # zone -> bool (touch zones)
var solids: Array = [] # Rect2 static
var movers: Array = [] # {rect, axis, range, speed, phase, base:Vector2, delta:Vector2}
var gates: Array = [] # {rect, open:bool, id:int}
var switches: Array = [] # {p:Vector2, id:int, on:bool}
var crystals: Array = [] # {p:Vector2, got:bool, hue:int}
var spikes: Array = [] # Rect2
var bats: Array = [] # {base:Vector2, range:float, speed:float, phase:float, p:Vector2}
var exit_rect := Rect2()
var level_name: String = ""

const PW := 42.0
const PH := 58.0
const CRYSTAL_COLS: Array = [Color("#4cc9f0"), Color("#b388ff"), Color("#2ee66b"), Color("#ff8fb3")]

func config() -> Dictionary:
	return {
		"title": "Crystal Cave Platformer",
		"tagline": "Leap the chasms, flip switches, outrun the bats!",
		"howto": "Hold the ◀ ▶ buttons (or tap the left/right halves of the screen) to run, and tap JUMP to leap — you can steer mid-air. Keyboard arrows and space work too.\n\nRide moving crystal platforms over chasms. Stand on glowing floor switches to dissolve matching crystal gates. Collect crystals for points, light the checkpoint lantern halfway, and mind the spikes and cave bats: they cost a heart.\n\nReach the exit door in each of the 4 cave levels. Later caves chain switches, movers and bat patrols together.",
		"seed": 18585, "sfx_base": 440.0,
		"music_notes": [440.0, 523.3, 659.3, 523.3, 587.3, 659.3, 784.0, 659.3],
		"palette": {"bg_top": Color("#0e1230"), "bg_bottom": Color("#232a5e"), "accent": Color("#7c4dff"), "accent2": Color("#4cc9f0"), "panel": Color("#0b0e28")},
		"over_demo": "The cave bats got you! Time your jumps and use the checkpoint lantern.",
	}

func _ground_y() -> float:
	return H - 92.0 * S

func _add_solid(x: float, y: float, w: float, h: float) -> void:
	solids.append(Rect2(x * S, y * S, w * S, h * S))

func _add_mover(x: float, y: float, w: float, axis: Vector2, range_px: float, speed: float, phase: float) -> void:
	movers.append({"rect": Rect2(x * S, y * S, w * S, 26.0 * S), "base": Vector2(x, y) * S,
		"axis": axis, "range": range_px * S, "speed": speed, "phase": phase, "delta": Vector2.ZERO})

func _add_crystal(x: float, y: float) -> void:
	crystals.append({"p": Vector2(x, y) * S, "got": false, "hue": crystals.size() % 4})

func _add_bat(x: float, y: float, range_px: float, speed: float) -> void:
	bats.append({"base": Vector2(x, y) * S, "range": range_px * S, "speed": speed,
		"phase": rng.randf_range(0.0, TAU), "p": Vector2(x, y) * S})

func _build_level(lv: int) -> void:
	solids.clear()
	movers.clear()
	gates.clear()
	switches.clear()
	crystals.clear()
	spikes.clear()
	bats.clear()
	var gy := _ground_y() / S # design units (S=1 at 1280x720)
	# invisible walls at world ends
	match ((lv - 1) % 4) + 1:
		1:
			level_name = "Glitter Grotto"
			world_w = 2500.0 * S
			_add_solid(0, gy, 620, 140)
			_add_solid(760, gy, 520, 140)
			_add_solid(1500, gy, 1000, 140)
			_add_solid(420, gy - 150, 190, 28)
			_add_solid(900, gy - 170, 200, 28)
			_add_solid(1700, gy - 160, 210, 28)
			_add_mover(620, gy - 60, 130, Vector2(1, 0), 55, 0.9, 0.0)
			_add_mover(1300, gy - 90, 130, Vector2(0, -1), 80, 0.8, 1.5)
			switches.append({"p": Vector2(1010, gy) * S, "id": 0, "on": false})
			gates.append({"rect": Rect2(1560 * S, (gy - 190) * S, 44 * S, 190 * S), "open": false, "id": 0})
			spikes.append(Rect2(1960 * S, (gy - 30) * S, 150 * S, 30 * S))
			_add_bat(1150, gy - 260, 130, 1.1)
			for p in [[300, gy - 70], [500, gy - 215], [690, gy - 150], [1000, gy - 235], [1365, gy - 230], [1800, gy - 225], [2035, gy - 110], [2250, gy - 70]]:
				_add_crystal(p[0], p[1])
			exit_rect = Rect2(2330 * S, (gy - 150) * S, 96 * S, 150 * S)
			checkpoint = Vector2(1350, gy) * S
		2:
			level_name = "Switchback Shaft"
			world_w = 2750.0 * S
			_add_solid(0, gy, 520, 140)
			_add_solid(700, gy - 40, 420, 180)
			_add_solid(1330, gy, 460, 140)
			_add_solid(2050, gy - 30, 700, 170)
			_add_solid(300, gy - 170, 180, 28)
			_add_solid(820, gy - 220, 190, 28)
			_add_solid(1500, gy - 180, 200, 28)
			_add_solid(2280, gy - 210, 200, 28)
			_add_mover(540, gy - 110, 125, Vector2(1, 0), 60, 1.05, 0.4)
			_add_mover(1140, gy - 130, 125, Vector2(0, -1), 95, 0.95, 2.0)
			_add_mover(1820, gy - 80, 125, Vector2(1, 0), 70, 1.1, 1.0)
			switches.append({"p": Vector2(915, gy - 220) * S, "id": 0, "on": false})
			switches.append({"p": Vector2(1600, gy - 180) * S, "id": 1, "on": false})
			gates.append({"rect": Rect2(1380 * S, (gy - 200) * S, 44 * S, 200 * S), "open": false, "id": 0})
			gates.append({"rect": Rect2(2120 * S, (gy - 220) * S, 44 * S, 190 * S), "open": false, "id": 1})
			spikes.append(Rect2(880 * S, (gy - 70) * S, 170 * S, 30 * S))
			spikes.append(Rect2(2400 * S, (gy - 60) * S, 160 * S, 30 * S))
			_add_bat(950, gy - 330, 150, 1.25)
			_add_bat(1950, gy - 280, 120, 1.4)
			for p in [[380, gy - 235], [600, gy - 200], [915, gy - 285], [1200, gy - 300], [1600, gy - 245], [1885, gy - 170], [2380, gy - 275], [2480, gy - 130]]:
				_add_crystal(p[0], p[1])
			exit_rect = Rect2(2580 * S, (gy - 180) * S, 96 * S, 150 * S)
			checkpoint = Vector2(1450, gy) * S
		3:
			level_name = "Batwing Hollow"
			world_w = 2900.0 * S
			_add_solid(0, gy, 460, 140)
			_add_solid(640, gy, 380, 140)
			_add_solid(1250, gy - 60, 400, 200)
			_add_solid(1900, gy, 420, 140)
			_add_solid(2550, gy - 40, 350, 180)
			_add_solid(240, gy - 160, 170, 28)
			_add_solid(760, gy - 190, 180, 28)
			_add_solid(1380, gy - 240, 190, 28)
			_add_solid(2030, gy - 180, 190, 28)
			_add_mover(470, gy - 70, 120, Vector2(1, 0), 55, 1.2, 0.0)
			_add_mover(1040, gy - 120, 120, Vector2(0, -1), 110, 1.05, 1.2)
			_add_mover(1670, gy - 90, 120, Vector2(1, 0), 70, 1.25, 2.4)
			_add_mover(2340, gy - 110, 120, Vector2(0, -1), 90, 1.15, 0.6)
			switches.append({"p": Vector2(850, gy - 190) * S, "id": 0, "on": false})
			switches.append({"p": Vector2(2125, gy - 180) * S, "id": 1, "on": false})
			gates.append({"rect": Rect2(1290 * S, (gy - 260) * S, 44 * S, 200 * S), "open": false, "id": 0})
			gates.append({"rect": Rect2(2590 * S, (gy - 240) * S, 44 * S, 200 * S), "open": false, "id": 1})
			spikes.append(Rect2(720 * S, (gy - 30) * S, 200 * S, 30 * S))
			spikes.append(Rect2(1980 * S, (gy - 30) * S, 220 * S, 30 * S))
			_add_bat(820, gy - 320, 170, 1.45)
			_add_bat(1500, gy - 340, 150, 1.5)
			_add_bat(2250, gy - 300, 140, 1.6)
			for p in [[320, gy - 225], [530, gy - 160], [850, gy - 255], [1100, gy - 300], [1475, gy - 305], [1740, gy - 180], [2125, gy - 245], [2400, gy - 260], [2700, gy - 120]]:
				_add_crystal(p[0], p[1])
			exit_rect = Rect2(2740 * S, (gy - 190) * S, 96 * S, 150 * S)
			checkpoint = Vector2(1450, gy - 60) * S
		_:
			level_name = "Heart of the Cave"
			world_w = 3050.0 * S
			_add_solid(0, gy, 440, 140)
			_add_solid(620, gy - 50, 360, 190)
			_add_solid(1220, gy, 400, 140)
			_add_solid(1880, gy - 70, 380, 210)
			_add_solid(2500, gy, 550, 140)
			_add_solid(220, gy - 180, 170, 28)
			_add_solid(720, gy - 240, 180, 28)
			_add_solid(1330, gy - 200, 190, 28)
			_add_solid(1980, gy - 260, 190, 28)
			_add_solid(2620, gy - 190, 200, 28)
			_add_mover(450, gy - 90, 118, Vector2(1, 0), 58, 1.3, 0.8)
			_add_mover(1000, gy - 130, 118, Vector2(0, -1), 115, 1.15, 0.0)
			_add_mover(1640, gy - 100, 118, Vector2(1, 0), 76, 1.35, 1.8)
			_add_mover(2280, gy - 120, 118, Vector2(0, -1), 100, 1.25, 2.8)
			switches.append({"p": Vector2(810, gy - 240) * S, "id": 0, "on": false})
			switches.append({"p": Vector2(1425, gy - 200) * S, "id": 1, "on": false})
			switches.append({"p": Vector2(2075, gy - 260) * S, "id": 2, "on": false})
			gates.append({"rect": Rect2(1260 * S, (gy - 210) * S, 44 * S, 210 * S), "open": false, "id": 0})
			gates.append({"rect": Rect2(1920 * S, (gy - 280) * S, 44 * S, 210 * S), "open": false, "id": 1})
			gates.append({"rect": Rect2(2540 * S, (gy - 210) * S, 44 * S, 210 * S), "open": false, "id": 2})
			spikes.append(Rect2(680 * S, (gy - 80) * S, 190 * S, 30 * S))
			spikes.append(Rect2(1300 * S, (gy - 30) * S, 210 * S, 30 * S))
			spikes.append(Rect2(2660 * S, (gy - 30) * S, 190 * S, 30 * S))
			_add_bat(800, gy - 350, 160, 1.55)
			_add_bat(1550, gy - 320, 170, 1.65)
			_add_bat(2350, gy - 330, 150, 1.7)
			for p in [[300, gy - 245], [510, gy - 180], [810, gy - 305], [1060, gy - 310], [1425, gy - 265], [1700, gy - 190], [2075, gy - 325], [2340, gy - 290], [2720, gy - 255], [2850, gy - 110]]:
				_add_crystal(p[0], p[1])
			exit_rect = Rect2(2900 * S, (gy - 150) * S, 96 * S, 150 * S)
			checkpoint = Vector2(1500, gy) * S
	crystals_total = crystals.size()

func game_start() -> void:
	lives = 3
	crystals_got = 0
	checkpoint_on = false
	invuln = 0.0
	held.clear()
	_build_level(level)
	player_pos = Vector2(130.0 * S, _ground_y())
	checkpoint = player_pos
	vel = Vector2.ZERO
	facing = 1.0
	cam_x = 0.0
	set_hint(level_name + " — hold ▶ to run, JUMP to leap")

func _player_rect(at: Vector2) -> Rect2:
	return Rect2(at.x - PW * S / 2.0, at.y - PH * S, PW * S, PH * S)

func _all_solids() -> Array:
	var out: Array = []
	out.append_array(solids)
	for m in movers:
		out.append(m["rect"])
	for g in gates:
		if not bool(g["open"]):
			out.append(g["rect"])
	return out

func _input_dir() -> float:
	var d := 0.0
	if bool(held.get("left", false)) or Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		d -= 1.0
	if bool(held.get("right", false)) or Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		d += 1.0
	return d

func _want_jump() -> bool:
	return bool(held.get("jump", false)) or Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W)

func game_update(delta: float) -> void:
	invuln = maxf(0.0, invuln - delta)
	# moving platforms (carry rider)
	for m in movers:
		var rect: Rect2 = m["rect"]
		var off: Vector2 = Vector2(m["axis"]) * sin(time * float(m["speed"]) + float(m["phase"])) * float(m["range"])
		var new_pos: Vector2 = Vector2(m["base"]) + off
		m["delta"] = new_pos - rect.position
		rect.position = new_pos
		m["rect"] = rect
	if on_ground and not ground_mover.is_empty():
		player_pos += Vector2(ground_mover["delta"])
	# horizontal run
	var dir := _input_dir()
	var max_speed := 330.0 * S
	var accel := (2600.0 if on_ground else 1700.0) * S
	if dir != 0.0:
		vel.x = move_toward(vel.x, dir * max_speed, accel * delta)
		facing = dir
		run_t += delta * absf(vel.x) / (60.0 * S)
	else:
		vel.x = move_toward(vel.x, 0.0, (3000.0 if on_ground else 260.0) * S * delta)
	# jumping with coyote time + buffer
	coyote = 0.12 if on_ground else maxf(0.0, coyote - delta)
	jump_buffer = 0.14 if _want_jump() else maxf(0.0, jump_buffer - delta)
	if jump_buffer > 0.0 and coyote > 0.0:
		vel.y = -880.0 * S
		on_ground = false
		coyote = 0.0
		jump_buffer = 0.0
		ground_mover = {}
		play_sfx("bounce", 1.15)
		burst(player_pos, Color(1, 1, 1, 0.7), 6, 130.0)
	var gravity := 2100.0 * S
	if vel.y < 0.0 and not _want_jump():
		gravity *= 1.7 # short hop when released early
	vel.y = minf(vel.y + gravity * delta, 1150.0 * S)
	# integrate + collide axis by axis
	var solids_now := _all_solids()
	player_pos.x += vel.x * delta
	player_pos.x = clampf(player_pos.x, PW * S / 2.0 + 4.0 * S, world_w - PW * S / 2.0 - 4.0 * S)
	var rect := _player_rect(player_pos)
	for s in solids_now:
		var sr: Rect2 = s
		if rect.intersects(sr):
			if vel.x > 0.0:
				player_pos.x = sr.position.x - PW * S / 2.0 - 0.5
			elif vel.x < 0.0:
				player_pos.x = sr.position.x + sr.size.x + PW * S / 2.0 + 0.5
			vel.x = 0.0
			rect = _player_rect(player_pos)
	var was_ground := on_ground
	on_ground = false
	ground_mover = {}
	player_pos.y += vel.y * delta
	rect = _player_rect(player_pos)
	for s in solids_now:
		var sr: Rect2 = s
		if rect.intersects(sr):
			if vel.y >= 0.0 and rect.position.y + rect.size.y - sr.position.y < 46.0 * S:
				player_pos.y = sr.position.y
				if not was_ground and vel.y > 420.0 * S:
					burst(player_pos, Color(1, 1, 1, 0.6), 7, 140.0)
					play_sfx("bounce", 0.75)
				vel.y = 0.0
				on_ground = true
				for m in movers:
					if Rect2(m["rect"]) == sr:
						ground_mover = m
			elif vel.y < 0.0:
				player_pos.y = sr.position.y + sr.size.y + PH * S + 0.5
				vel.y = 0.0
			rect = _player_rect(player_pos)
	# fell in a chasm
	if player_pos.y > H + 160.0 * S:
		_hurt(true)
		return
	# bats
	for b in bats:
		var bp: Vector2 = Vector2(b["base"]) + Vector2(sin(time * float(b["speed"]) + float(b["phase"])) * float(b["range"]),
			sin(time * float(b["speed"]) * 2.3 + float(b["phase"])) * 34.0 * S)
		b["p"] = bp
		if invuln <= 0.0 and bp.distance_to(player_pos + Vector2(0, -PH * S / 2.0)) < 52.0 * S:
			_hurt(false)
			return
	# spikes
	rect = _player_rect(player_pos)
	for s in spikes:
		if rect.intersects(Rect2(s).grow(-8.0 * S)):
			if invuln <= 0.0:
				_hurt(false)
				return
	# crystals
	var center := player_pos + Vector2(0, -PH * S / 2.0)
	for cr in crystals:
		if not bool(cr["got"]) and center.distance_to(Vector2(cr["p"])) < 56.0 * S:
			cr["got"] = true
			crystals_got += 1
			add_score(60)
			burst(Vector2(cr["p"]), CRYSTAL_COLS[int(cr["hue"])], 14, 230.0)
			floater(Vector2(cr["p"]), "+60", CRYSTAL_COLS[int(cr["hue"])])
			play_sfx("coin", 1.1)
	# switches
	for sw in switches:
		if not bool(sw["on"]) and on_ground and absf(player_pos.x - Vector2(sw["p"]).x) < 52.0 * S \
				and absf(player_pos.y - Vector2(sw["p"]).y) < 30.0 * S:
			sw["on"] = true
			add_score(80)
			play_sfx("match", 1.1)
			floater(Vector2(sw["p"]) + Vector2(0, -70.0 * S), "GATE OPEN! +80", col("accent2"))
			for g in gates:
				if int(g["id"]) == int(sw["id"]) and not bool(g["open"]):
					g["open"] = true
					var gr: Rect2 = g["rect"]
					burst(gr.get_center(), col("accent2"), 26, 320.0)
			add_shake(3.0)
	# checkpoint lantern
	if not checkpoint_on and player_pos.x > checkpoint.x and absf(player_pos.y - checkpoint.y) < 130.0 * S:
		checkpoint_on = true
		add_score(50)
		floater(checkpoint + Vector2(0, -120.0 * S), "CHECKPOINT! +50", Color("#ffd60a"))
		play_sfx("match", 1.3)
		burst(checkpoint + Vector2(0, -80.0 * S), Color("#ffd60a"), 16, 220.0)
	# exit door
	if rect.intersects(exit_rect):
		var bonus := lives * 100 + crystals_got * 25
		add_score(bonus)
		if ((level - 1) % 4) + 1 >= 4 and level >= 4:
			finish_game(true, "You escaped the Heart of the Cave with " + str(crystals_got) + "/" + str(crystals_total) + " crystals and " + str(lives) + " hearts to spare. Bonus " + str(bonus) + "!", "Cave Conquered!")
		else:
			finish_game(true, level_name + " cleared with " + str(crystals_got) + "/" + str(crystals_total) + " crystals. Hearts + crystal bonus: " + str(bonus) + ". Deeper we go!", "Level Clear!")
		return
	cam_x = clampf(player_pos.x - W * 0.42, 0.0, maxf(0.0, world_w - W))

func _hurt(fell: bool) -> void:
	lives -= 1
	add_shake(9.0)
	play_sfx("explode", 1.1)
	burst(player_pos + Vector2(0, -30.0 * S), Color("#ff8a80"), 18, 280.0)
	if lives <= 0:
		finish_game(false, "Out of hearts in " + level_name + " with " + str(crystals_got) + "/" + str(crystals_total) + " crystals. Watch bat patrols and light the checkpoint!")
		return
	floater(player_pos + Vector2(0, -110.0 * S), "OUCH! " + str(lives) + " hearts left", Color("#ff8a80"))
	player_pos = checkpoint if checkpoint_on else Vector2(130.0 * S, _ground_y())
	vel = Vector2.ZERO
	invuln = 1.6
	cam_x = clampf(player_pos.x - W * 0.42, 0.0, maxf(0.0, world_w - W))
	if fell:
		set_hint("Mind the chasms — ride the crystal platforms")

func _zone_at(pos: Vector2) -> String:
	if pos.y > H - 190.0 * S:
		if pos.x < 190.0 * S:
			return "left"
		if pos.x < 380.0 * S:
			return "right"
		if pos.x > W - 230.0 * S:
			return "jump"
	# tap halves fallback
	if pos.x < W * 0.32:
		return "left"
	if pos.x > W * 0.68:
		return "right"
	return "jump"

func game_press(pos: Vector2) -> void:
	held[_zone_at(pos)] = true

func game_drag(pos: Vector2, _rel: Vector2) -> void:
	var z := _zone_at(pos)
	if z == "left" or z == "right":
		held["left"] = z == "left"
		held["right"] = z == "right"

func game_release(pos: Vector2) -> void:
	held[_zone_at(pos)] = false
	if pos.y > H - 190.0 * S:
		held["jump"] = false

func game_key(keycode: int, pressed: bool) -> void:
	if keycode == KEY_SPACE or keycode == KEY_UP or keycode == KEY_W:
		held["jump"] = pressed

func _draw_crystal_shape(p: Vector2, r: float, base: Color) -> void:
	var pts := PackedVector2Array([
		p + Vector2(0, -r * 1.25), p + Vector2(r * 0.62, -r * 0.25),
		p + Vector2(r * 0.4, r * 0.95), p + Vector2(-r * 0.4, r * 0.95),
		p + Vector2(-r * 0.62, -r * 0.25)])
	draw_colored_polygon(pts, base)
	draw_line(p + Vector2(0, -r * 1.25), p + Vector2(0, r * 0.95), Color(1, 1, 1, 0.5), r * 0.14)
	draw_line(p + Vector2(-r * 0.62, -r * 0.25), p + Vector2(r * 0.62, -r * 0.25), Color(1, 1, 1, 0.35), r * 0.1)
	draw_circle(p + Vector2(-r * 0.2, -r * 0.55), r * 0.16, Color(1, 1, 1, 0.8))

func draw_emblem(c: Vector2, r: float) -> void:
	rr(Rect2(c + Vector2(-r * 1.05, r * 0.55), Vector2(r * 1.15, r * 0.34)), Color("#3a3f6e"), r * 0.08)
	rr(Rect2(c + Vector2(r * 0.28, r * 0.55), Vector2(r * 0.85, r * 0.34)), Color("#3a3f6e"), r * 0.08)
	_draw_crystal_shape(c + Vector2(-r * 0.72, r * 0.1), r * 0.42, CRYSTAL_COLS[0])
	_draw_crystal_shape(c + Vector2(r * 0.78, -r * 0.05), r * 0.5, CRYSTAL_COLS[1])
	_draw_crystal_shape(c + Vector2(r * 0.35, r * 0.28), r * 0.3, CRYSTAL_COLS[2])
	# little explorer mid-jump
	var p := c + Vector2(-r * 0.05, -r * 0.28)
	draw_circle(p + Vector2(0, -r * 0.3), r * 0.2, Color("#ffcc99"))
	draw_arc(p + Vector2(0, -r * 0.34), r * 0.23, PI, TAU, 18, Color("#ffb703"), r * 0.13)
	rr(Rect2(p + Vector2(-r * 0.16, -r * 0.12), Vector2(r * 0.32, r * 0.42)), Color("#e64a19"), r * 0.08)
	draw_line(p + Vector2(-r * 0.08, r * 0.3), p + Vector2(-r * 0.3, r * 0.58), Color("#263238"), r * 0.11)
	draw_line(p + Vector2(r * 0.08, r * 0.3), p + Vector2(r * 0.34, r * 0.5), Color("#263238"), r * 0.11)
	draw_arc(c + Vector2(r * 0.62, -r * 0.78), r * 0.2, 0.2, PI - 0.2, 14, Color("#5e35b1"), r * 0.09)

func setup_demo() -> void:
	score = 640
	lives = 3
	crystals_got = 3
	checkpoint_on = true
	# stand on the raised platform near the first switch, gate already open
	player_pos = Vector2(1080.0 * S, _ground_y())
	vel = Vector2.ZERO
	facing = 1.0
	on_ground = true
	for i in mini(3, crystals.size()):
		crystals[i]["got"] = true
	for sw in switches:
		sw["on"] = true
	for g in gates:
		g["open"] = true
	cam_x = clampf(player_pos.x - W * 0.42, 0.0, maxf(0.0, world_w - W))

func _w2s(p: Vector2) -> Vector2:
	return p - Vector2(cam_x, 0)

func game_draw() -> void:
	# parallax cave backdrop: stalactites + distant crystals
	var pr := RandomNumberGenerator.new()
	pr.seed = 18585
	for i in 26:
		var wx := pr.randf_range(0.0, 3400.0) * S
		var x := wx - cam_x * 0.45
		if x < -160.0 * S or x > W + 160.0 * S:
			continue
		var len_px := pr.randf_range(70.0, 210.0) * S
		var wid := pr.randf_range(34.0, 74.0) * S
		var pts := PackedVector2Array([Vector2(x - wid / 2.0, 0), Vector2(x + wid / 2.0, 0), Vector2(x, len_px)])
		draw_colored_polygon(pts, Color(0.22, 0.24, 0.52, 0.9))
	for i in 18:
		var wx2 := pr.randf_range(0.0, 3400.0) * S
		var x2 := wx2 - cam_x * 0.65
		if x2 < -120.0 * S or x2 > W + 120.0 * S:
			continue
		var base_y := _ground_y() + 6.0 * S
		_draw_crystal_shape(Vector2(x2, base_y - pr.randf_range(20.0, 70.0) * S),
			pr.randf_range(22.0, 46.0) * S, Color(CRYSTAL_COLS[i % 4], 0.5))
	# exit door
	var er := Rect2(_w2s(exit_rect.position), exit_rect.size)
	draw_circle(er.get_center(), er.size.x * 0.95, Color(0.5, 0.95, 0.8, 0.16 + 0.07 * sin(time * 3.0)))
	rr(er, Color("#123b2e"), 16.0 * S, Color("#69f0ae"), 4)
	rr(er.grow(-14.0 * S), Color("#1b5e46"), 12.0 * S)
	_draw_crystal_shape(er.get_center() + Vector2(0, -18.0 * S), 30.0 * S, Color("#69f0ae"))
	text_center("EXIT", er.get_center() + Vector2(0, 44.0 * S), 30.0 * S, Color.WHITE, er.size.x + 40.0 * S)
	# checkpoint lantern
	var cp := _w2s(checkpoint)
	draw_line(cp, cp + Vector2(0, -104.0 * S), Color("#6d4c41"), 9.0 * S)
	var lamp_col := Color("#ffd60a") if checkpoint_on else Color("#78909c")
	if checkpoint_on:
		draw_circle(cp + Vector2(0, -118.0 * S), 44.0 * S, Color(1, 0.84, 0.1, 0.2 + 0.06 * sin(time * 4.0)))
	rr(Rect2(cp + Vector2(-17, -140) * S, Vector2(34, 42) * S), Color("#37474f"), 8.0 * S)
	draw_circle(cp + Vector2(0, -119.0 * S), 12.0 * S, lamp_col)
	# solids
	for s in solids:
		var r := Rect2(_w2s(Rect2(s).position), Rect2(s).size)
		if r.position.x + r.size.x < -40.0 or r.position.x > W + 40.0:
			continue
		rr(r, Color("#3a4178"), 10.0 * S)
		rr(Rect2(r.position, Vector2(r.size.x, minf(20.0 * S, r.size.y))), Color("#5f6ac0"), 9.0 * S)
		var step := 92.0 * S
		var n := int(r.size.x / step)
		for i in n:
			var x := r.position.x + float(i) * step + 30.0 * S
			draw_circle(Vector2(x, r.position.y + 44.0 * S), 5.0 * S, Color(1, 1, 1, 0.14))
			if i % 3 == 1 and r.size.y > 60.0 * S:
				_draw_crystal_shape(Vector2(x + 26.0 * S, r.position.y + 66.0 * S), 15.0 * S,
					Color(CRYSTAL_COLS[i % 4], 0.55))
	# moving platforms
	for m in movers:
		var r := Rect2(_w2s(Rect2(m["rect"]).position), Rect2(m["rect"]).size)
		# guide rail
		var base := _w2s(Vector2(m["base"]))
		var axis: Vector2 = m["axis"]
		var range_px: float = float(m["range"])
		draw_line(base + r.size / 2.0 - axis * range_px, base + r.size / 2.0 + axis * range_px,
			Color(1, 1, 1, 0.18), 4.0 * S)
		rr(r, Color("#5e35b1"), 12.0 * S, Color("#b388ff"), 3)
		rr(Rect2(r.position + Vector2(6, 4) * S, Vector2(r.size.x - 12.0 * S, 9.0 * S)), Color("#d1c4e9"), 5.0 * S)
		_draw_crystal_shape(r.get_center() + Vector2(0, 16.0 * S), 14.0 * S, CRYSTAL_COLS[1])
	# gates (crystal bars; open gates leave a faint shimmer)
	for g in gates:
		var r := Rect2(_w2s(Rect2(g["rect"]).position), Rect2(g["rect"]).size)
		if bool(g["open"]):
			rr(r, Color(0.3, 0.8, 1.0, 0.08), 10.0 * S)
			continue
		rr(r, Color(0.15, 0.45, 0.75, 0.4), 10.0 * S)
		var bars := 3
		for i in bars:
			var x := r.position.x + r.size.x * (float(i) + 0.5) / float(bars)
			var pts := PackedVector2Array([
				Vector2(x, r.position.y - 14.0 * S), Vector2(x + 11.0 * S, r.position.y + 26.0 * S),
				Vector2(x + 8.0 * S, r.position.y + r.size.y), Vector2(x - 8.0 * S, r.position.y + r.size.y),
				Vector2(x - 11.0 * S, r.position.y + 26.0 * S)])
			draw_colored_polygon(pts, Color("#4cc9f0", 0.92))
			draw_line(Vector2(x, r.position.y), Vector2(x, r.position.y + r.size.y), Color(1, 1, 1, 0.55), 3.0 * S)
	# switches
	for sw in switches:
		var p := _w2s(Vector2(sw["p"]))
		var on := bool(sw["on"])
		if not on:
			draw_circle(p + Vector2(0, -8.0 * S), 40.0 * S, Color(0.3, 0.8, 1.0, 0.18 + 0.08 * sin(time * 4.5)))
		rr(Rect2(p + Vector2(-44, -16) * S, Vector2(88, 16) * S), Color("#37474f"), 8.0 * S)
		var press := 7.0 * S if on else 0.0
		rr(Rect2(p + Vector2(-36, -30) * S + Vector2(0, press), Vector2(72, 16) * S),
			Color("#69f0ae") if on else col("accent2"), 8.0 * S)
		text_center("ON" if on else "STEP", p + Vector2(0, -52.0 * S), 21.0 * S,
			Color("#69f0ae") if on else Color.WHITE, 120.0 * S)
	# spikes
	for s in spikes:
		var r := Rect2(_w2s(Rect2(s).position), Rect2(s).size)
		var n := int(r.size.x / (30.0 * S))
		for i in n:
			var x := r.position.x + float(i) * 30.0 * S
			var pts := PackedVector2Array([
				Vector2(x, r.position.y + r.size.y), Vector2(x + 15.0 * S, r.position.y),
				Vector2(x + 30.0 * S, r.position.y + r.size.y)])
			draw_colored_polygon(pts, Color("#cfd8dc"))
			draw_line(Vector2(x + 15.0 * S, r.position.y), Vector2(x + 15.0 * S, r.position.y + r.size.y),
				Color(0, 0, 0, 0.2), 3.0 * S)
	# crystals
	for cr in crystals:
		if bool(cr["got"]):
			continue
		var p := _w2s(Vector2(cr["p"])) + Vector2(0, sin(time * 3.0 + Vector2(cr["p"]).x * 0.02) * 6.0 * S)
		draw_circle(p, 34.0 * S, Color(CRYSTAL_COLS[int(cr["hue"])], 0.16))
		_draw_crystal_shape(p, 21.0 * S, CRYSTAL_COLS[int(cr["hue"])])
	# bats
	for b in bats:
		var p := _w2s(Vector2(b["p"]))
		var flap := sin(time * 16.0 + float(b["phase"])) * 0.55
		for sgn in [-1.0, 1.0]:
			var wing_tip := p + Vector2(sgn * 46.0 * S, (-16.0 - flap * 26.0) * S)
			var wing_low := p + Vector2(sgn * 34.0 * S, 8.0 * S)
			var wing_in := p + Vector2(sgn * 14.0 * S, 2.0 * S)
			draw_colored_polygon(PackedVector2Array([p, wing_tip, wing_low]), Color("#4a2a6e"))
			draw_colored_polygon(PackedVector2Array([p, wing_low, wing_in]), Color("#4a2a6e"))
		draw_circle(p, 19.0 * S, Color("#5e35b1"))
		draw_circle(p + Vector2(-7.0 * S, -3.0 * S), 4.0 * S, Color("#ff5252"))
		draw_circle(p + Vector2(7.0 * S, -3.0 * S), 4.0 * S, Color("#ff5252"))
		var fang := PackedVector2Array([p + Vector2(-6, 8) * S, p + Vector2(-1, 8) * S, p + Vector2(-3.5, 17) * S])
		draw_colored_polygon(fang, Color.WHITE)
		var fang2 := PackedVector2Array([p + Vector2(1, 8) * S, p + Vector2(6, 8) * S, p + Vector2(3.5, 17) * S])
		draw_colored_polygon(fang2, Color.WHITE)
		for sgn2 in [-1.0, 1.0]:
			var ear := PackedVector2Array([p + Vector2(sgn2 * 12.0 * S, -12.0 * S),
				p + Vector2(sgn2 * 6.0 * S, -26.0 * S), p + Vector2(sgn2 * 2.0 * S, -12.0 * S)])
			draw_colored_polygon(ear, Color("#5e35b1"))
	_draw_player()
	_draw_touch_controls()
	hud("SCORE  " + str(score), "CAVE  " + str(((level - 1) % 4) + 1) + "/4")
	var hearts := ""
	for i in 3:
		hearts += "♥" if i < lives else "♡"
	chip(Rect2(W - margin() - 372.0 * S, top_y(), 300.0 * S, 54.0 * S),
		hearts + "   ◆ " + str(crystals_got) + "/" + str(crystals_total), 27.0)
	text_center(level_name, Vector2(W / 2.0, top_y() + 92.0 * S), 25.0 * S, Color(1, 1, 1, 0.75), 460.0 * S)

func _draw_player() -> void:
	if invuln > 0.0 and fmod(time * 12.0, 1.0) < 0.45:
		return
	var p := _w2s(player_pos)
	draw_circle(p + Vector2(0, 4.0 * S), 30.0 * S, Color(0, 0, 0, 0.3))
	var moving := absf(vel.x) > 30.0 * S and on_ground
	var leg_swing := sin(run_t * 9.0) * 16.0 * S if moving else 0.0
	var air_tuck := 0.0 if on_ground else 10.0 * S
	# legs + boots
	draw_line(p + Vector2(-7.0 * S, -24.0 * S), p + Vector2(-7.0 * S + leg_swing, -air_tuck), Color("#263238"), 12.0 * S)
	draw_line(p + Vector2(7.0 * S, -24.0 * S), p + Vector2(7.0 * S - leg_swing, -air_tuck * 0.4), Color("#263238"), 12.0 * S)
	draw_circle(p + Vector2(-7.0 * S + leg_swing, -air_tuck), 8.0 * S, Color("#4e342e"))
	draw_circle(p + Vector2(7.0 * S - leg_swing, -air_tuck * 0.4), 8.0 * S, Color("#4e342e"))
	# backpack + body
	rr(Rect2(p + Vector2(-facing * 26.0 * S - 11.0 * S, -56.0 * S), Vector2(22, 34) * S), Color("#2e7d6b"), 8.0 * S)
	rr(Rect2(p + Vector2(-17, -58) * S, Vector2(34, 38) * S), Color("#e64a19"), 11.0 * S)
	rr(Rect2(p + Vector2(-17, -34) * S, Vector2(34, 9) * S), Color("#bf360c"), 4.0 * S)
	# arms
	var arm_swing := -leg_swing * 0.8
	draw_line(p + Vector2(facing * 12.0 * S, -50.0 * S),
		p + Vector2(facing * 24.0 * S + arm_swing, -26.0 * S), Color("#ffcc99"), 11.0 * S)
	# head + helmet lamp
	var head := p + Vector2(facing * 3.0 * S, -74.0 * S)
	draw_circle(head, 19.0 * S, Color("#ffcc99"))
	draw_arc(head + Vector2(0, -3.0 * S), 21.0 * S, PI, TAU, 20, Color("#ffb703"), 15.0 * S)
	rr(Rect2(head + Vector2(-23, -10) * S, Vector2(46, 8) * S), Color("#f59e0b"), 4.0 * S)
	var lamp := head + Vector2(facing * 16.0 * S, -14.0 * S)
	draw_circle(lamp, 26.0 * S, Color(1, 0.95, 0.6, 0.2))
	draw_circle(lamp, 8.0 * S, Color("#fff9c4"))
	draw_circle(head + Vector2(facing * 9.0 * S, 1.0 * S), 3.6 * S, Color("#263238"))
	draw_arc(head + Vector2(facing * 6.0 * S, 6.0 * S), 7.0 * S, 0.2, PI - 0.6, 12, Color("#263238"), 3.0 * S)

func _draw_touch_controls() -> void:
	var by := H - 168.0 * S
	var specs := [["left", margin(), "◀"], ["right", margin() + 168.0 * S, "▶"]]
	for spec in specs:
		var active := bool(held.get(str(spec[0]), false))
		var rect := Rect2(float(spec[1]), by, 148.0 * S, 128.0 * S)
		rr(rect, Color(1, 1, 1, 0.3 if active else 0.14), 26.0 * S, Color(1, 1, 1, 0.45), 2)
		text_center(str(spec[2]), rect.get_center(), 54.0 * S, Color.WHITE, rect.size.x)
	var jrect := Rect2(W - margin() - 190.0 * S, by, 190.0 * S, 128.0 * S)
	var jactive := bool(held.get("jump", false))
	rr(jrect, Color(col("accent"), 0.95 if jactive else 0.72), 26.0 * S, Color(1, 1, 1, 0.5), 2)
	text_center("JUMP", jrect.get_center() + Vector2(0, -14.0 * S), 38.0 * S, Color.WHITE, jrect.size.x)
	text_center("▲", jrect.get_center() + Vector2(0, 34.0 * S), 34.0 * S, Color.WHITE, jrect.size.x)
