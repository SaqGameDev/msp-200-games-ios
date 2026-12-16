extends "res://scripts/framework.gd"
# Kart Balloon Battle — top-down arena: ram rivals to pop their balloons, guard your own.

var karts: Array = [] # {pos, ang, speed, balloons, color, name, player, shield, boost, invuln, ai_t, wander}
var pads: Array = [] # {pos, kind, t}
var obstacles: Array = [] # {pos, r}
var round_time: float = 120.0
var pops: int = 0
var steer_touch: float = 0.0
var brake_touch: bool = false
var steer_key: float = 0.0
var brake_key: bool = false
var honk_cd: float = 0.0
var skid: Array = []

const RIVAL_NAMES := ["ZIPPY", "MOMO", "TURBO"]
const RIVAL_COLORS := [Color("#2a9d8f"), Color("#9b5de5"), Color("#ff7b00")]
const BALLOON_COLORS := [Color("#ff2e63"), Color("#ffd60a"), Color("#00c2ff"), Color("#2ee66b")]

func config() -> Dictionary:
	return {
		"title": "Kart Balloon Battle",
		"tagline": "Pop every rival balloon. Keep yours flying!",
		"howto": "Hold the left or right side to steer — your kart accelerates by itself. Hold BRAKE for tight turns.\n\nRam rivals from the side or behind to pop a balloon. Grab pads for a speed boost, a shield, or an extra balloon. Last kart with balloons wins the round!",
		"seed": 6101, "sfx_base": 420.0,
		"music_notes": [392.0, 523.3, 659.3, 523.3, 587.3, 440.0],
		"palette": {"bg_top": Color("#123a6e"), "bg_bottom": Color("#0b7a6e"), "accent": Color("#ff2e63"), "accent2": Color("#ffd60a"), "panel": Color("#17365d")},
	}

func arena() -> Rect2:
	return Rect2(46.0 * S, top_y() + 76.0 * S, W - 92.0 * S, bottom_y() - top_y() - 212.0 * S)

func _ang_diff(a: float, b: float) -> float:
	return wrapf(a - b + PI, 0.0, TAU) - PI

func _make_kart(pos: Vector2, ang: float, color: Color, kart_name: String, player: bool) -> Dictionary:
	return {"pos": pos, "ang": ang, "speed": 0.0, "balloons": 3, "color": color, "name": kart_name,
		"player": player, "shield": false, "boost": 0.0, "invuln": 0.0, "ai_t": rng.randf_range(0.0, 2.0),
		"wander": ang, "spin": 0.0}

func game_start() -> void:
	var a := arena()
	karts.clear()
	karts.append(_make_kart(Vector2(W * 0.5, a.end.y - 80.0 * S), -PI / 2.0, Color("#e63946"), "YOU", true))
	var spots := [Vector2(a.position.x + 130.0 * S, a.position.y + 90.0 * S),
		Vector2(a.end.x - 130.0 * S, a.position.y + 90.0 * S),
		Vector2(W * 0.5, a.position.y + 80.0 * S)]
	for i in 3:
		karts.append(_make_kart(spots[i], PI / 2.0 + (i - 1) * 0.5, RIVAL_COLORS[i], RIVAL_NAMES[i], false))
	obstacles.clear()
	var n_obs := mini(2 + level, 6)
	for i in n_obs:
		obstacles.append({"pos": Vector2(W * (0.22 + 0.19 * i), a.position.y + a.size.y * (0.38 if i % 2 == 0 else 0.62)), "r": 34.0 * S})
	pads.clear()
	for i in 3:
		_spawn_pad(i)
	round_time = 120.0
	pops = 0
	steer_touch = 0.0
	brake_touch = false
	steer_key = 0.0
	brake_key = false
	honk_cd = 0.0
	skid.clear()
	set_hint("Steer with the arrows — ram rivals to pop balloons!")

func _spawn_pad(kind: int) -> void:
	var a := arena()
	for tries in 12:
		var p := Vector2(rng.randf_range(a.position.x + 90.0 * S, a.end.x - 90.0 * S),
			rng.randf_range(a.position.y + 70.0 * S, a.end.y - 70.0 * S))
		var ok := true
		for o in obstacles:
			if p.distance_to(Vector2(o["pos"])) < 110.0 * S:
				ok = false
		if ok:
			pads.append({"pos": p, "kind": kind, "t": 0.0})
			return

func _zone_rects() -> Dictionary:
	var y := bottom_y() - 118.0 * S
	return {"left": Rect2(margin(), y, 118.0 * S, 104.0 * S),
		"right": Rect2(margin() + 134.0 * S, y, 118.0 * S, 104.0 * S),
		"brake": Rect2(W - margin() - 150.0 * S, y, 150.0 * S, 104.0 * S)}

func game_press(pos: Vector2) -> void:
	var z := _zone_rects()
	if Rect2(z["left"]).has_point(pos):
		steer_touch = -1.0
	elif Rect2(z["right"]).has_point(pos):
		steer_touch = 1.0
	elif Rect2(z["brake"]).has_point(pos):
		brake_touch = true

func game_drag(pos: Vector2, _rel: Vector2) -> void:
	var z := _zone_rects()
	if Rect2(z["left"]).has_point(pos):
		steer_touch = -1.0
	elif Rect2(z["right"]).has_point(pos):
		steer_touch = 1.0
	brake_touch = Rect2(z["brake"]).has_point(pos) or brake_touch

func game_release(_pos: Vector2) -> void:
	steer_touch = 0.0
	brake_touch = false

func game_key(k: int, pressed: bool) -> void:
	if k in [KEY_LEFT, KEY_A]:
		steer_key = -1.0 if pressed else 0.0
	elif k in [KEY_RIGHT, KEY_D]:
		steer_key = 1.0 if pressed else 0.0
	elif k in [KEY_DOWN, KEY_S, KEY_SPACE]:
		brake_key = pressed

func game_button(id: String) -> bool:
	if id == "honk" and honk_cd <= 0.0:
		honk_cd = 2.5
		play_sfx("bounce", 0.7)
		var me: Dictionary = karts[0]
		floater(Vector2(me["pos"]) + Vector2(0, -64.0 * S), "BEEP!", col("accent2"))
		for i in range(1, karts.size()):
			var k: Dictionary = karts[i]
			if Vector2(k["pos"]).distance_to(Vector2(me["pos"])) < 230.0 * S and int(k["balloons"]) > 0:
				k["wander"] = float(k["ang"]) + rng.randf_range(-1.1, 1.1)
				k["ai_t"] = 0.7
		return true
	return false

func _max_speed(k: Dictionary) -> float:
	var base := (330.0 if bool(k["player"]) else 292.0 + level * 14.0) * S
	if float(k["boost"]) > 0.0:
		base *= 1.45
	return base

func _drive(k: Dictionary, steer: float, braking: bool, delta: float) -> void:
	if int(k["balloons"]) <= 0:
		k["speed"] = lerpf(float(k["speed"]), 0.0, 1.0 - exp(-2.0 * delta))
		k["ang"] = float(k["ang"]) + float(k["spin"]) * delta
		k["spin"] = lerpf(float(k["spin"]), 0.0, 1.0 - exp(-1.6 * delta))
	else:
		var target := _max_speed(k) * (0.34 if braking else 1.0)
		var rate := 1.15 if braking else 0.75
		k["speed"] = lerpf(float(k["speed"]), target, 1.0 - exp(-rate * 2.2 * delta))
		var grip := clampf(float(k["speed"]) / (300.0 * S), 0.25, 1.15)
		k["ang"] = float(k["ang"]) + steer * 2.55 * grip * delta * (1.25 if braking else 1.0)
	k["boost"] = maxf(0.0, float(k["boost"]) - delta)
	k["invuln"] = maxf(0.0, float(k["invuln"]) - delta)
	var dir := Vector2(cos(float(k["ang"])), sin(float(k["ang"])))
	var pos: Vector2 = Vector2(k["pos"]) + dir * float(k["speed"]) * delta
	var a := arena().grow(-34.0 * S)
	if pos.x < a.position.x or pos.x > a.end.x:
		pos.x = clampf(pos.x, a.position.x, a.end.x)
		k["ang"] = PI - float(k["ang"])
		k["speed"] = float(k["speed"]) * 0.62
		if bool(k["player"]):
			play_sfx("bounce", 0.8)
	if pos.y < a.position.y or pos.y > a.end.y:
		pos.y = clampf(pos.y, a.position.y, a.end.y)
		k["ang"] = -float(k["ang"])
		k["speed"] = float(k["speed"]) * 0.62
		if bool(k["player"]):
			play_sfx("bounce", 0.8)
	for o in obstacles:
		var op: Vector2 = o["pos"]
		var d := pos.distance_to(op)
		var min_d := float(o["r"]) + 30.0 * S
		if d < min_d and d > 0.01:
			pos = op + (pos - op) / d * min_d
			k["speed"] = float(k["speed"]) * 0.45
			k["ang"] = float(k["ang"]) + signf(_ang_diff((pos - op).angle(), float(k["ang"]))) * 0.7
	k["pos"] = pos

func _ai_steer(k: Dictionary, delta: float) -> float:
	k["ai_t"] = float(k["ai_t"]) - delta
	var pos: Vector2 = k["pos"]
	# Pick the weakest living opponent, favouring the player as levels rise.
	var target_pos := Vector2.ZERO
	var best_rank := 1e9
	for other in karts:
		if other == k or int(other["balloons"]) <= 0:
			continue
		var rank := pos.distance_to(Vector2(other["pos"])) + int(other["balloons"]) * 130.0 * S
		if bool(other["player"]):
			rank -= level * 45.0 * S
		if rank < best_rank:
			best_rank = rank
			target_pos = Vector2(other["pos"])
	if float(k["ai_t"]) <= 0.0:
		k["ai_t"] = rng.randf_range(0.8, 1.8)
		k["wander"] = (target_pos - pos).angle() + rng.randf_range(-0.55, 0.55)
	var desired: float = float(k["wander"])
	# Steer away from walls and tire stacks.
	var a := arena()
	var ahead := pos + Vector2(cos(float(k["ang"])), sin(float(k["ang"]))) * 120.0 * S
	if not a.grow(-56.0 * S).has_point(ahead):
		desired = (a.get_center() - pos).angle()
	for o in obstacles:
		if ahead.distance_to(Vector2(o["pos"])) < 92.0 * S:
			desired = float(k["ang"]) + (0.9 if _ang_diff((Vector2(o["pos"]) - pos).angle(), float(k["ang"])) < 0.0 else -0.9)
	return clampf(_ang_diff(desired, float(k["ang"])) * 2.2, -1.0, 1.0)

func _pop_balloon(victim: Dictionary, attacker: Dictionary) -> void:
	if bool(victim["shield"]):
		victim["shield"] = false
		victim["invuln"] = 1.4
		floater(Vector2(victim["pos"]) + Vector2(0, -58.0 * S), "SHIELD!", col("accent2"))
		play_sfx("bounce", 1.3)
		return
	victim["balloons"] = int(victim["balloons"]) - 1
	victim["invuln"] = 1.5
	victim["speed"] = float(victim["speed"]) * 0.4
	burst(Vector2(victim["pos"]) - Vector2(cos(float(victim["ang"])), sin(float(victim["ang"]))) * 52.0 * S,
		BALLOON_COLORS[maxi(0, int(victim["balloons"])) % 4], 22, 300.0)
	play_sfx("pop", 1.25)
	add_shake(7.0)
	if bool(attacker["player"]):
		pops += 1
		add_score(150)
		floater(Vector2(victim["pos"]) + Vector2(0, -62.0 * S), "POP! +150", col("accent2"))
	elif bool(victim["player"]):
		floater(Vector2(victim["pos"]) + Vector2(0, -62.0 * S), "BALLOON LOST!", Color("#ff6b6b"))
	if int(victim["balloons"]) <= 0:
		victim["spin"] = rng.randf_range(4.0, 7.0) * (1.0 if rng.randf() < 0.5 else -1.0)
		floater(Vector2(victim["pos"]) + Vector2(0, -86.0 * S), str(victim["name"]) + " OUT!", Color.WHITE)
		play_sfx("explode", 1.2)
		if bool(attacker["player"]):
			add_score(200)

func _check_end() -> bool:
	var me: Dictionary = karts[0]
	var rivals_alive := 0
	for i in range(1, karts.size()):
		if int(karts[i]["balloons"]) > 0:
			rivals_alive += 1
	if int(me["balloons"]) <= 0:
		finish_game(false, "Your last balloon popped! You scored " + str(pops) + " pops.", "Out of Balloons")
		return true
	if rivals_alive == 0:
		var bonus := int(me["balloons"]) * 100 + int(round_time) * 2
		add_score(bonus)
		finish_game(true, "Last kart flying with " + str(int(me["balloons"])) + " balloons! Bonus +" + str(bonus), "Battle Won!")
		return true
	if round_time <= 0.0:
		var best_rival := 0
		for i in range(1, karts.size()):
			best_rival = maxi(best_rival, int(karts[i]["balloons"]))
		if int(me["balloons"]) > best_rival:
			add_score(200)
			finish_game(true, "Time! You kept the most balloons (" + str(int(me["balloons"])) + ").", "Battle Won!")
		else:
			finish_game(false, "Time! A rival kept " + str(best_rival) + " balloons to your " + str(int(me["balloons"])) + ".")
		return true
	return false

func game_update(delta: float) -> void:
	round_time -= delta
	honk_cd = maxf(0.0, honk_cd - delta)
	var steer := clampf(steer_touch + steer_key, -1.0, 1.0)
	_drive(karts[0], steer, brake_touch or brake_key, delta)
	for i in range(1, karts.size()):
		var k: Dictionary = karts[i]
		var braking := absf(_ang_diff(float(k["wander"]), float(k["ang"]))) > 1.9
		_drive(k, _ai_steer(k, delta), braking, delta)
	# Skid marks behind fast karts.
	for k in karts:
		if float(k["speed"]) > 300.0 * S and rng.randf() < 0.5:
			skid.append({"p": Vector2(k["pos"]), "t": 0.0})
	for s in skid:
		s["t"] = float(s["t"]) + delta
	skid = skid.filter(func(s): return float(s["t"]) < 1.4)
	# Kart-to-kart rams: whoever is driving into the other pops a balloon.
	for i in karts.size():
		for j in range(i + 1, karts.size()):
			var a: Dictionary = karts[i]
			var b: Dictionary = karts[j]
			if int(a["balloons"]) <= 0 or int(b["balloons"]) <= 0:
				continue
			var pa: Vector2 = a["pos"]
			var pb: Vector2 = b["pos"]
			var d := pa.distance_to(pb)
			if d < 62.0 * S and d > 0.01:
				var push := (pa - pb) / d * (62.0 * S - d) * 0.5
				a["pos"] = pa + push
				b["pos"] = pb - push
				var a_into := Vector2(cos(float(a["ang"])), sin(float(a["ang"]))).dot((pb - pa) / d) * float(a["speed"])
				var b_into := Vector2(cos(float(b["ang"])), sin(float(b["ang"]))).dot((pa - pb) / d) * float(b["speed"])
				if a_into > b_into + 60.0 * S and float(b["invuln"]) <= 0.0:
					_pop_balloon(b, a)
					a["speed"] = float(a["speed"]) * 0.72
				elif b_into > a_into + 60.0 * S and float(a["invuln"]) <= 0.0:
					_pop_balloon(a, b)
					b["speed"] = float(b["speed"]) * 0.72
				else:
					play_sfx("hit", 0.9)
	# Item pads.
	for pad in pads:
		pad["t"] = float(pad["t"]) + delta
	var taken: Array = []
	for pad in pads:
		for k in karts:
			if int(k["balloons"]) > 0 and Vector2(k["pos"]).distance_to(Vector2(pad["pos"])) < 46.0 * S:
				taken.append(pad)
				match int(pad["kind"]):
					0:
						k["boost"] = 3.2
						if bool(k["player"]):
							floater(Vector2(k["pos"]) + Vector2(0, -58.0 * S), "BOOST!", col("accent2"))
							play_sfx("shoot", 1.2)
					1:
						k["shield"] = true
						if bool(k["player"]):
							floater(Vector2(k["pos"]) + Vector2(0, -58.0 * S), "SHIELD!", col("accent2"))
							play_sfx("match")
					2:
						k["balloons"] = mini(4, int(k["balloons"]) + 1)
						if bool(k["player"]):
							floater(Vector2(k["pos"]) + Vector2(0, -58.0 * S), "+1 BALLOON", col("accent2"))
							play_sfx("coin")
				burst(Vector2(pad["pos"]), col("accent2"), 12, 190.0)
				break
	for pad in taken:
		pads.erase(pad)
		_spawn_pad(rng.randi_range(0, 2))
	_check_end()

func setup_demo() -> void:
	var a := arena()
	score = 450
	pops = 3
	round_time = 74.0
	karts[0]["pos"] = Vector2(W * 0.42, a.position.y + a.size.y * 0.62)
	karts[0]["ang"] = -0.5
	karts[0]["speed"] = 170.0 * S
	karts[0]["balloons"] = 3
	karts[0]["shield"] = true
	karts[1]["pos"] = Vector2(W * 0.62, a.position.y + a.size.y * 0.4)
	karts[1]["ang"] = 2.6
	karts[1]["balloons"] = 2
	karts[2]["pos"] = Vector2(W * 0.78, a.position.y + a.size.y * 0.68)
	karts[2]["ang"] = -2.2
	karts[2]["balloons"] = 1
	karts[3]["pos"] = Vector2(W * 0.24, a.position.y + a.size.y * 0.3)
	karts[3]["ang"] = 0.7
	karts[3]["balloons"] = 3
	karts[3]["boost"] = 2.0
	for k in karts:
		k["invuln"] = 4.0
		if float(k["speed"]) == 0.0:
			k["speed"] = 150.0 * S

func _draw_kart(k: Dictionary) -> void:
	var pos: Vector2 = k["pos"]
	var ang: float = k["ang"]
	var alive := int(k["balloons"]) > 0
	var body: Color = Color(k["color"]) if alive else Color("#5a626c")
	# Balloons trail behind on strings.
	var back := Vector2(cos(ang), sin(ang)) * -1.0
	var side := Vector2(-back.y, back.x)
	for i in int(k["balloons"]):
		var off := back * (58.0 + i * 10.0) * S + side * (i - (int(k["balloons"]) - 1) / 2.0) * 30.0 * S
		off.y += sin(time * 3.4 + i * 1.6 + pos.x * 0.01) * 5.0 * S
		var bp := pos + off
		draw_line(pos + back * 26.0 * S, bp, Color(1, 1, 1, 0.65), 2.0 * S)
		draw_circle(bp + Vector2(3, 5) * S, 17.0 * S, Color(0, 0, 0, 0.25))
		draw_circle(bp, 17.0 * S, BALLOON_COLORS[i % 4])
		draw_circle(bp + Vector2(-6, -6) * S, 6.0 * S, Color(1, 1, 1, 0.75))
	draw_set_transform(pos, ang, Vector2.ONE)
	# shadow, wheels, body (forward = +x)
	rr(Rect2(-34.0 * S, -20.0 * S + 6.0 * S, 72.0 * S, 44.0 * S), Color(0, 0, 0, 0.32), 16.0 * S)
	for sx in [-24.0, 24.0]:
		for sy in [-26.0, 26.0]:
			rr(Rect2((sx - 11.0) * S, (sy - 7.0) * S, 22.0 * S, 14.0 * S), Color("#14181d"), 6.0 * S)
	rr(Rect2(-36.0 * S, -23.0 * S, 74.0 * S, 46.0 * S), body, 18.0 * S, Color(0, 0, 0, 0.35), 2)
	rr(Rect2(8.0 * S, -19.0 * S, 28.0 * S, 38.0 * S), body.lightened(0.22), 14.0 * S)
	rr(Rect2(-22.0 * S, -16.0 * S, 30.0 * S, 32.0 * S), Color("#22303f"), 12.0 * S)
	draw_circle(Vector2(-7.0, 0) * S, 11.0 * S, Color("#ffd9a0")) # driver helmet
	rr(Rect2(-18.0 * S, -11.0 * S, 22.0 * S, 22.0 * S), Color(0, 0, 0, 0), 8.0 * S)
	draw_arc(Vector2(-7.0, 0) * S, 11.0 * S, -1.1, 1.1, 12, body.darkened(0.15), 5.0 * S)
	rr(Rect2(-40.0 * S, -26.0 * S, 10.0 * S, 52.0 * S), Color("#14181d"), 4.0 * S) # spoiler
	draw_circle(Vector2(36.0, -13.0) * S, 5.0 * S, Color("#fff7ae"))
	draw_circle(Vector2(36.0, 13.0) * S, 5.0 * S, Color("#fff7ae"))
	if float(k["boost"]) > 0.0 and alive:
		var fl := (30.0 + 12.0 * sin(time * 36.0)) * S
		draw_colored_polygon(PackedVector2Array([Vector2(-38.0, -9.0) * S, Vector2(-38.0, 9.0) * S, Vector2(-38.0 * S - fl, 0)]), Color(1, 0.55, 0.15, 0.9))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	if bool(k["shield"]) and alive:
		draw_arc(pos, 52.0 * S, time * 2.0, time * 2.0 + TAU * 0.82, 36, Color(col("accent2"), 0.85), 5.0 * S)
	if float(k["invuln"]) > 0.0 and alive:
		draw_arc(pos, 46.0 * S, 0, TAU, 32, Color(1, 1, 1, 0.35), 3.0 * S)
	text_center(str(k["name"]), pos + Vector2(0, -52.0 * S), 21.0 * S, Color(1, 1, 1, 0.92), 150.0 * S)

func draw_emblem(c: Vector2, r: float) -> void:
	var k := {"pos": c + Vector2(0, -r * 0.22), "ang": -PI / 2.0, "balloons": 3, "color": Color("#e63946"),
		"name": "", "shield": false, "boost": 0.0, "invuln": 0.0}
	var save_s := S
	S = r / 66.0
	_draw_kart(k)
	S = save_s

func game_draw() -> void:
	var a := arena()
	# Grass surround + checkered arena border + asphalt.
	draw_rect(Rect2(0, top_y() + 62.0 * S, W, H), Color("#1e6b3a"))
	rr(a.grow(14.0 * S), Color("#f4f1de"), 26.0 * S)
	rr(a, Color("#333a44"), 20.0 * S)
	var cell := 44.0 * S
	var cx := a.position.x
	while cx < a.end.x - cell:
		var cy := a.position.y
		var row := 0
		while cy < a.end.y - cell:
			if (int(cx / cell) + row) % 2 == 0:
				draw_rect(Rect2(cx, cy, cell, cell), Color(1, 1, 1, 0.045))
			cy += cell
			row += 1
		cx += cell
	draw_arc(a.get_center(), 92.0 * S, 0, TAU, 48, Color(1, 1, 1, 0.28), 6.0 * S)
	text_center("★", a.get_center(), 54.0 * S, Color(1, 1, 1, 0.3), 120.0 * S)
	for s in skid:
		draw_circle(Vector2(s["p"]), 7.0 * S, Color(0, 0, 0, 0.3 * (1.0 - float(s["t"]) / 1.4)))
	# Tire stacks.
	for o in obstacles:
		var p: Vector2 = o["pos"]
		var r: float = o["r"]
		draw_circle(p + Vector2(4, 6) * S, r, Color(0, 0, 0, 0.3))
		draw_circle(p, r, Color("#22262d"))
		draw_circle(p, r * 0.72, Color("#e63946"))
		draw_circle(p, r * 0.46, Color("#f4f1de"))
		draw_circle(p, r * 0.24, Color("#22262d"))
	# Item pads.
	var pad_labels := ["»", "⛨", "●"]
	var pad_colors := [Color("#ff8a3d"), Color("#00c2ff"), Color("#ff2e63")]
	for pad in pads:
		var p: Vector2 = pad["pos"]
		var kind: int = pad["kind"]
		var pulse := 1.0 + 0.1 * sin(time * 4.0 + float(pad["t"]))
		draw_circle(p, 34.0 * S * pulse, Color(pad_colors[kind], 0.3))
		draw_circle(p, 27.0 * S * pulse, pad_colors[kind])
		draw_arc(p, 27.0 * S * pulse, 0, TAU, 32, Color.WHITE, 3.0 * S)
		text_center(pad_labels[kind], p, 30.0 * S, Color.WHITE, 70.0 * S)
	for k in karts:
		_draw_kart(k)
	# Controls (held zones) + honk button clear of the hint bar.
	var z := _zone_rects()
	var steer := clampf(steer_touch + steer_key, -1.0, 1.0)
	rr(Rect2(z["left"]), Color(0, 0, 0, 0.55 if steer < 0.0 else 0.35), 22.0 * S, Color(1, 1, 1, 0.4), 2)
	text_center("◀", Rect2(z["left"]).get_center(), 52.0 * S, Color.WHITE, 118.0 * S)
	rr(Rect2(z["right"]), Color(0, 0, 0, 0.55 if steer > 0.0 else 0.35), 22.0 * S, Color(1, 1, 1, 0.4), 2)
	text_center("▶", Rect2(z["right"]).get_center(), 52.0 * S, Color.WHITE, 118.0 * S)
	var braking := brake_touch or brake_key
	rr(Rect2(z["brake"]), Color("#c1121f", 0.85 if braking else 0.55), 22.0 * S, Color(1, 1, 1, 0.4), 2)
	text_center("BRAKE", Rect2(z["brake"]).get_center(), 34.0 * S, Color.WHITE, 150.0 * S)
	add_button("honk", Rect2(W / 2.0 - 80.0 * S, bottom_y() - 196.0 * S, 160.0 * S, 58.0 * S), "📯 HONK", Color(0, 0, 0, 0.4), Color.WHITE, 27.0)
	hud("SCORE  " + str(score), "⏱ " + str(maxi(0, int(ceil(round_time)))) + "s")
	var me: Dictionary = karts[0]
	var balloons_txt := ""
	for i in int(me["balloons"]):
		balloons_txt += "●"
	chip(Rect2(W - margin() - 196.0 * S, top_y(), 118.0 * S, 54.0 * S), balloons_txt if balloons_txt != "" else "—", 26.0)
