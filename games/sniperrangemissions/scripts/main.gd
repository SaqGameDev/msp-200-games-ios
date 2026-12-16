extends "res://scripts/framework.gd"
# Sniper Range Missions — target range only: paper/steel targets, balloons, robot dummies.

var targets: Array = [] # {p (world), kind, r, hit, num, phase, base_x}
var pan := Vector2.ZERO # world offset shown at screen center
var wind: float = 0.0 # -3..3
var shots_left: int = 8
var shots_used: int = 0
var hits: int = 0
var needed: int = 5
var mission_kind: String = "targets" # targets / balloons / robots
var next_num: int = 1
var breath: float = 1.0
var holding_breath: bool = false
var panning: bool = false
var last_shot := Vector2.ZERO
var shot_flash: float = 0.0
var message: String = ""
var message_t: float = 0.0

func config() -> Dictionary:
	return {
		"title": "Sniper Range Missions",
		"tagline": "Paper targets, balloons and robot dummies. Steady... fire!",
		"howto": "A friendly target range: paper bullseyes, steel plates, numbered balloons and moving robot dummies — nothing else in your scope.\n\nDrag to pan the zoomed scope. Hold the BREATH button to steady the sway (watch the breath meter), check the wind arrows — wind drifts your shot sideways — then press FIRE.\n\nComplete each mission objective before your shots run out to earn up to 3 stars. Later missions add wind, distance and movement.",
		"seed": 16464, "sfx_base": 440.0,
		"music_notes": [329.6, 392.0, 493.9, 392.0, 440.0, 329.6],
		"palette": {"bg_top": Color("#87b5d6"), "bg_bottom": Color("#cfe8c9"), "accent": Color("#e53935"), "accent2": Color("#ffd60a"), "panel": Color("#2e4a3a")},
		"over_demo": "Out of shots! Hold your breath and mind the wind drift.",
	}

func _scope_center() -> Vector2:
	return Vector2(W / 2.0, H * 0.52)

func _scope_r() -> float:
	return 252.0 * S

func _to_screen(world: Vector2) -> Vector2:
	return _scope_center() + (world - pan)

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 0.95, Color("#fdf6e3"))
	draw_circle(c, r * 0.72, Color("#e53935"))
	draw_circle(c, r * 0.5, Color("#fdf6e3"))
	draw_circle(c, r * 0.3, Color("#e53935"))
	draw_circle(c, r * 0.13, Color("#ffd60a"))
	draw_arc(c, r * 1.02, 0, TAU, 44, Color("#263238"), r * 0.09)
	draw_line(c + Vector2(0, -r * 1.18), c + Vector2(0, -r * 0.55), Color("#263238"), r * 0.07)
	draw_line(c + Vector2(0, r * 0.55), c + Vector2(0, r * 1.18), Color("#263238"), r * 0.07)
	draw_line(c + Vector2(-r * 1.18, 0), c + Vector2(-r * 0.55, 0), Color("#263238"), r * 0.07)
	draw_line(c + Vector2(r * 0.55, 0), c + Vector2(r * 1.18, 0), Color("#263238"), r * 0.07)
	# balloon
	draw_circle(c + Vector2(r * 0.82, -r * 0.78), r * 0.3, Color("#42a5f5"))
	text_center("1", c + Vector2(r * 0.82, -r * 0.78), r * 0.42, Color.WHITE, r * 0.6)

func game_start() -> void:
	_setup_mission()
	set_hint("Drag to pan scope • Hold BREATH to steady • FIRE!")

func _setup_mission() -> void:
	targets.clear()
	hits = 0
	shots_used = 0
	next_num = 1
	breath = 1.0
	holding_breath = false
	panning = false
	message = ""
	var kinds: Array = ["targets", "balloons", "robots"]
	mission_kind = str(kinds[(level - 1) % 3])
	var dist_scale: float = clampf(1.0 - float(level - 1) * 0.05, 0.62, 1.0)
	wind = 0.0
	if level >= 2:
		wind = float(rng.randi_range(-3, 3))
		if wind == 0.0:
			wind = 1.0
	if mission_kind == "targets":
		needed = 5
		shots_left = 8
		for i in 7:
			var wx: float = -560.0 + float(i) * 185.0
			var wy: float = -120.0 + float(i % 3) * 130.0
			targets.append({"p": Vector2(wx, wy) * S, "kind": "steel" if i % 3 == 2 else "paper",
				"r": 52.0 * S * dist_scale, "hit": false, "num": 0, "phase": float(i), "base_x": wx * S})
	elif mission_kind == "balloons":
		needed = 6
		shots_left = 9
		for i in 6:
			var wx2: float = -520.0 + float(i) * 205.0
			var wy2: float = -170.0 + float((i * 2) % 3) * 140.0
			targets.append({"p": Vector2(wx2, wy2) * S, "kind": "balloon",
				"r": 46.0 * S * dist_scale, "hit": false, "num": i + 1, "phase": float(i) * 1.3, "base_x": wx2 * S})
	else:
		needed = 4
		shots_left = 8
		for i in 5:
			var wx3: float = -480.0 + float(i) * 240.0
			targets.append({"p": Vector2(wx3, 60.0) * S, "kind": "robot",
				"r": 50.0 * S * dist_scale, "hit": false, "num": 0, "phase": float(i) * 1.7, "base_x": wx3 * S})
	pan = Vector2.ZERO
	floater(Vector2(W / 2.0, top_y() + 130.0 * S), _objective_text(), col("accent2"))

func _objective_text() -> String:
	if mission_kind == "balloons":
		return "Pop balloons in order 1-" + str(needed) + "!"
	if mission_kind == "robots":
		return "Tag " + str(needed) + " moving robot dummies!"
	return "Hit " + str(needed) + " range targets!"

func _breath_rect() -> Rect2:
	return Rect2(margin(), bottom_y() - 96.0 * S, 250.0 * S, 88.0 * S)

func game_press(pos: Vector2) -> void:
	if _breath_rect().has_point(pos):
		holding_breath = true
	else:
		panning = true

func game_drag(pos: Vector2, rel: Vector2) -> void:
	if panning and not _breath_rect().has_point(pos):
		pan -= rel
		pan.x = clampf(pan.x, -720.0 * S, 720.0 * S)
		pan.y = clampf(pan.y, -320.0 * S, 320.0 * S)

func game_release(_pos: Vector2) -> void:
	holding_breath = false
	panning = false

func game_key(keycode: int, pressed: bool) -> void:
	if keycode == KEY_SHIFT:
		holding_breath = pressed
	if pressed and keycode == KEY_SPACE:
		_fire()

func game_button(id: String) -> bool:
	if id == "fire":
		_fire()
		return true
	return false

func _sway() -> Vector2:
	var amp: float = 26.0 * S
	if holding_breath and breath > 0.0:
		amp = 3.0 * S
	return Vector2(sin(time * 1.7) * amp, cos(time * 2.3) * amp * 0.7)

func _fire() -> void:
	if shots_left <= 0:
		return
	shots_left -= 1
	shots_used += 1
	shot_flash = 0.16
	add_shake(5.0)
	play_sfx("shoot", 0.55)
	var hit_world: Vector2 = pan + _sway() + Vector2(wind * 34.0 * S, 0)
	last_shot = hit_world
	# nearest unhit target within radius
	var best_t: Dictionary = {}
	var best_d: float = 1e9
	for t in targets:
		if bool(t["hit"]):
			continue
		var d: float = hit_world.distance_to(Vector2(t["p"]))
		if d < float(t["r"]) and d < best_d:
			best_d = d
			best_t = t
	if best_t.is_empty():
		message = "Miss! " + ("Wind pushed it " + ("right." if wind > 0.0 else "left.") if absf(wind) >= 1.0 else "Steady that sway.")
		message_t = 2.2
		burst(_to_screen(hit_world), Color("#d7ccc8"), 8, 150.0)
		play_sfx("splash", 0.8)
	else:
		var kind: String = str(best_t["kind"])
		if kind == "balloon" and int(best_t["num"]) != next_num:
			message = "Wrong order! Pop balloon " + str(next_num) + " next."
			message_t = 2.2
			play_sfx("hit", 0.8)
			burst(_to_screen(Vector2(best_t["p"])), Color("#90caf9"), 6, 140.0)
		else:
			best_t["hit"] = true
			hits += 1
			if kind == "balloon":
				next_num += 1
			var bullseye: bool = best_d < float(best_t["r"]) * 0.32
			var pts: int = 150 if bullseye else 100
			add_score(pts)
			var sp: Vector2 = _to_screen(Vector2(best_t["p"]))
			burst(sp, Color("#ffd60a"), 18, 280.0)
			if kind == "balloon":
				play_sfx("pop", 1.3)
				floater(sp, "POP! +" + str(pts), col("accent2"))
			elif kind == "steel":
				play_sfx("hit", 1.8)
				floater(sp, "CLANG! +" + str(pts), col("accent2"))
			elif kind == "robot":
				play_sfx("explode", 1.4)
				floater(sp, "TAGGED! +" + str(pts), col("accent2"))
			else:
				play_sfx("pop")
				floater(sp, ("BULLSEYE! +" if bullseye else "HIT! +") + str(pts), col("accent2"))
			message = "Hits " + str(hits) + "/" + str(needed)
			message_t = 1.6
	if hits >= needed:
		var stars: int = 1
		if shots_used <= needed + 1:
			stars = 3
		elif shots_used <= needed + 3:
			stars = 2
		add_score(stars * 100)
		var star_text: String = ""
		for i in 3:
			star_text += "★" if i < stars else "☆"
		finish_game(true, "Mission complete in " + str(shots_used) + " shots!  " + star_text + "  (" + str(stars) + " stars)", "Mission Complete!")
	elif shots_left <= 0:
		finish_game(false, "Out of shots with " + str(hits) + "/" + str(needed) + " hits. Hold BREATH and aim off for wind!")

func game_update(delta: float) -> void:
	shot_flash = maxf(0.0, shot_flash - delta)
	message_t = maxf(0.0, message_t - delta)
	if holding_breath and breath > 0.0:
		breath = maxf(0.0, breath - delta / 3.2)
	else:
		breath = minf(1.0, breath + delta / 2.4)
	# keyboard pan
	var kb := Vector2.ZERO
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		kb.x -= 1.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		kb.x += 1.0
	if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W):
		kb.y -= 1.0
	if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S):
		kb.y += 1.0
	if kb != Vector2.ZERO:
		pan = (pan + kb * 420.0 * S * delta).clamp(Vector2(-720, -320) * S, Vector2(720, 320) * S)
	for t in targets:
		var p: Vector2 = t["p"]
		if str(t["kind"]) == "robot" and not bool(t["hit"]):
			var speed: float = 60.0 + float(level) * 22.0
			p.x = float(t["base_x"]) + sin(time * speed / 130.0 + float(t["phase"])) * 150.0 * S
		elif str(t["kind"]) == "balloon" and not bool(t["hit"]):
			p.x = float(t["base_x"]) + sin(time * 0.9 + float(t["phase"])) * 26.0 * S
			p.y += sin(time * 1.6 + float(t["phase"])) * 12.0 * S * delta
		t["p"] = p

func setup_demo() -> void:
	score = 350
	hits = 2
	shots_left = 5
	shots_used = 3
	wind = 2.0
	breath = 0.7
	holding_breath = true
	pan = Vector2(-60.0 * S, -20.0 * S)
	for i in targets.size():
		if i < 2:
			targets[i]["hit"] = true

func _draw_target(t: Dictionary) -> void:
	var p: Vector2 = _to_screen(Vector2(t["p"]))
	var r: float = float(t["r"])
	var kind: String = str(t["kind"])
	if p.distance_to(_scope_center()) > _scope_r() + r:
		return
	if kind == "paper" or kind == "steel":
		# stand
		draw_line(p + Vector2(-r * 0.5, r * 1.7), p + Vector2(0, r * 0.6), Color("#6d4c41"), 8.0 * S)
		draw_line(p + Vector2(r * 0.5, r * 1.7), p + Vector2(0, r * 0.6), Color("#6d4c41"), 8.0 * S)
		if kind == "paper":
			draw_circle(p, r, Color("#fdf6e3"))
			draw_circle(p, r * 0.74, Color("#e53935"))
			draw_circle(p, r * 0.5, Color("#fdf6e3"))
			draw_circle(p, r * 0.28, Color("#e53935"))
			draw_circle(p, r * 0.12, Color("#ffd60a"))
		else:
			draw_circle(p, r, Color("#90a4ae"))
			draw_circle(p, r * 0.78, Color("#b0bec5"))
			draw_circle(p, r * 0.4, Color("#78909c"))
			draw_circle(p, r * 0.16, Color("#ffd60a"))
		if bool(t["hit"]):
			draw_circle(p, r * 0.2, Color("#263238"))
			text_center("✓", p + Vector2(r * 0.75, -r * 0.75), 40.0 * S, Color("#43a047"), 70.0 * S)
	elif kind == "balloon":
		if bool(t["hit"]):
			return
		var cols: Array = [Color("#e53935"), Color("#fb8c00"), Color("#fdd835"), Color("#43a047"), Color("#1e88e5"), Color("#8e24aa")]
		var c: Color = cols[(int(t["num"]) - 1) % cols.size()]
		draw_line(p + Vector2(0, r * 1.05), p + Vector2(sin(time * 2.0 + float(t["phase"])) * 14.0 * S, r * 2.1), Color(0, 0, 0, 0.45), 3.0 * S)
		draw_circle(p, r, c)
		draw_circle(p + Vector2(-r * 0.34, -r * 0.36), r * 0.28, Color(1, 1, 1, 0.55))
		draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 0.16, r * 0.95), p + Vector2(r * 0.16, r * 0.95), p + Vector2(0, r * 1.2)]), c.darkened(0.2))
		text_center(str(int(t["num"])), p, r * 1.05, Color.WHITE, r * 1.6)
		if int(t["num"]) == next_num:
			draw_arc(p, r * 1.22 + sin(time * 4.0) * 4.0 * S, 0, TAU, 36, Color("#ffd60a"), 5.0 * S)
	else: # robot dummy on a rail
		draw_line(p + Vector2(-190.0 * S, r * 1.55), p + Vector2(190.0 * S, r * 1.55), Color("#546e7a"), 8.0 * S)
		var body := Color("#78909c") if not bool(t["hit"]) else Color("#a1887f")
		rr(Rect2(p + Vector2(-r * 0.62, -r * 0.1), Vector2(r * 1.24, r * 1.15)), body, r * 0.2, Color("#37474f"), 3)
		rr(Rect2(p + Vector2(-r * 0.5, -r * 1.05), Vector2(r * 1.0, r * 0.85)), body.lightened(0.15), r * 0.22, Color("#37474f"), 3)
		if bool(t["hit"]):
			for sx in [-1.0, 1.0]:
				var eye: Vector2 = p + Vector2(sx * r * 0.24, -r * 0.62)
				draw_line(eye + Vector2(-r * 0.13, -r * 0.13), eye + Vector2(r * 0.13, r * 0.13), Color("#263238"), 5.0 * S)
				draw_line(eye + Vector2(r * 0.13, -r * 0.13), eye + Vector2(-r * 0.13, r * 0.13), Color("#263238"), 5.0 * S)
			text_center("★", p + Vector2(0, -r * 1.45), 44.0 * S, Color("#ffd60a"), 80.0 * S)
		else:
			draw_circle(p + Vector2(-r * 0.24, -r * 0.62), r * 0.15, Color("#69f0ae"))
			draw_circle(p + Vector2(r * 0.24, -r * 0.62), r * 0.15, Color("#69f0ae"))
			rr(Rect2(p + Vector2(-r * 0.28, -r * 0.38), Vector2(r * 0.56, r * 0.12)), Color("#37474f"), r * 0.05)
		draw_circle(p + Vector2(0, r * 0.45), r * 0.3, Color("#e53935"))
		draw_circle(p + Vector2(0, r * 0.45), r * 0.15, Color("#ffd60a"))
		draw_line(p + Vector2(0, -r * 1.05), p + Vector2(0, -r * 1.4), Color("#37474f"), 5.0 * S)
		draw_circle(p + Vector2(0, -r * 1.48), r * 0.13, Color("#ffd60a"))
		draw_circle(p + Vector2(-r * 0.4, r * 1.3), r * 0.22, Color("#37474f"))
		draw_circle(p + Vector2(r * 0.4, r * 1.3), r * 0.22, Color("#37474f"))

func game_draw() -> void:
	var center: Vector2 = _scope_center()
	var sr: float = _scope_r()
	# range scenery (seen through scope, panned)
	var horizon: float = center.y + 150.0 * S - pan.y * 0.35
	draw_rect(Rect2(0, 0, W, horizon), Color("#a8d4f0"))
	draw_rect(Rect2(0, horizon, W, H - horizon), Color("#7cb668"))
	# distant hills + flags showing wind
	for i in 5:
		var hx: float = fmod(float(i) * 340.0 * S - pan.x * 0.4, W + 340.0 * S) - 170.0 * S
		draw_circle(Vector2(hx, horizon + 30.0 * S), 150.0 * S, Color("#8fbf7f"))
	for i in 4:
		var fx: float = fmod(float(i) * 420.0 * S - pan.x * 0.8, W + 420.0 * S) - 210.0 * S
		var fy: float = horizon - 60.0 * S
		draw_line(Vector2(fx, fy + 90.0 * S), Vector2(fx, fy), Color("#6d4c41"), 6.0 * S)
		var flap: float = wind * 16.0 * S + sin(time * 6.0 + float(i)) * 6.0 * S
		draw_colored_polygon(PackedVector2Array([Vector2(fx, fy), Vector2(fx + 54.0 * S + flap, fy + 16.0 * S), Vector2(fx, fy + 34.0 * S)]), Color("#e53935"))
	draw_circle(Vector2(W * 0.85 - pan.x * 0.2, H * 0.16), 44.0 * S, Color("#fff59d"))
	for t in targets:
		_draw_target(t)
	# scope mask: dark outside circle
	var dark := Color(0.04, 0.06, 0.05, 0.97)
	draw_rect(Rect2(0, 0, center.x - sr, H), dark)
	draw_rect(Rect2(center.x + sr, 0, W - center.x - sr, H), dark)
	draw_rect(Rect2(center.x - sr, 0, sr * 2.0, center.y - sr), dark)
	draw_rect(Rect2(center.x - sr, center.y + sr, sr * 2.0, H - center.y - sr), dark)
	# corner wedges approximated with thick arc ring
	draw_arc(center, sr + 46.0 * S, 0, TAU, 64, dark, 96.0 * S)
	draw_arc(center, sr, 0, TAU, 64, Color("#263238"), 14.0 * S)
	draw_arc(center, sr - 10.0 * S, 0, TAU, 64, Color(1, 1, 1, 0.25), 3.0 * S)
	# crosshair with sway
	var cross: Vector2 = center + _sway()
	var cc := Color("#263238")
	draw_line(Vector2(center.x - sr + 16.0 * S, cross.y), Vector2(cross.x - 34.0 * S, cross.y), cc, 3.5 * S)
	draw_line(Vector2(cross.x + 34.0 * S, cross.y), Vector2(center.x + sr - 16.0 * S, cross.y), cc, 3.5 * S)
	draw_line(Vector2(cross.x, center.y - sr + 16.0 * S), Vector2(cross.x, cross.y - 34.0 * S), cc, 3.5 * S)
	draw_line(Vector2(cross.x, cross.y + 34.0 * S), Vector2(cross.x, center.y + sr - 16.0 * S), cc, 3.5 * S)
	draw_arc(cross, 30.0 * S, 0, TAU, 36, cc, 3.0 * S)
	draw_circle(cross, 4.0 * S, Color("#e53935"))
	for i in 4:
		var off: float = float(i + 1) * 52.0 * S
		draw_circle(cross + Vector2(off, 0), 4.0 * S, cc)
		draw_circle(cross - Vector2(off, 0), 4.0 * S, cc)
		draw_circle(cross + Vector2(0, off), 4.0 * S, cc)
		draw_circle(cross - Vector2(0, off), 4.0 * S, cc)
	if shot_flash > 0.0:
		draw_circle(center, sr, Color(1, 1, 1, shot_flash * 1.6))
	hud("SCORE  " + str(score), "MISSION  " + str(level))
	# objective + wind + shots (left column, clear of scope)
	chip(Rect2(margin(), top_y() + 66.0 * S, 320.0 * S, 50.0 * S), _objective_text(), 21.0)
	var wind_text: String = "WIND  calm"
	if wind > 0.0:
		wind_text = "WIND  " + ">".repeat(int(wind)) + "  " + str(int(wind))
	elif wind < 0.0:
		wind_text = "WIND  " + "<".repeat(int(-wind)) + "  " + str(int(-wind))
	chip(Rect2(margin(), top_y() + 126.0 * S, 240.0 * S, 50.0 * S), wind_text, 24.0)
	chip(Rect2(W - margin() - 308.0 * S, top_y() + 66.0 * S, 240.0 * S, 50.0 * S),
		"HITS " + str(hits) + "/" + str(needed) + "  SHOTS " + str(shots_left), 23.0)
	if message_t > 0.0 and message != "":
		chip(Rect2(W / 2.0 - 260.0 * S, top_y() + 66.0 * S, 520.0 * S, 50.0 * S), message, 24.0)
	# BREATH hold button (custom, press-and-hold)
	var br: Rect2 = _breath_rect()
	var breath_col := Color("#1e88e5") if holding_breath and breath > 0.0 else Color(0.1, 0.25, 0.4, 0.9)
	rr(br, breath_col, 20.0 * S, Color(1, 1, 1, 0.4), 2)
	text_center("HOLD: BREATH", br.get_center() + Vector2(0, -14.0 * S), 27.0 * S, Color.WHITE, br.size.x)
	rr(Rect2(br.position + Vector2(18, 56) * S, Vector2(br.size.x - 36.0 * S, 14.0 * S)), Color(0, 0, 0, 0.5), 7.0 * S)
	rr(Rect2(br.position + Vector2(18, 56) * S, Vector2((br.size.x - 36.0 * S) * breath, 14.0 * S)),
		Color("#69f0ae") if breath > 0.25 else Color("#ef5350"), 7.0 * S)
	add_button("fire", Rect2(W - margin() - 250.0 * S, bottom_y() - 96.0 * S, 250.0 * S, 88.0 * S), "FIRE!", Color("#e53935"), Color.WHITE, 40.0)
