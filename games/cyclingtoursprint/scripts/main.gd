extends "res://scripts/framework.gd"
# Cycling Tour Sprint — pedal rhythm, slipstreaming, peloton position, gels, final sprint.

const RIDER_COLS := ["#38b6ff", "#2ee66b", "#b388ff", "#ff8ac2", "#ffd60a", "#ff7043", "#4dd0e1", "#aed581"]
const RIDER_NAMES := ["REMY", "SARA", "IVAN", "LENA", "OMAR", "NINA", "PAUL", "TARA"]

var total_km: float = 10.0
var dist: float = 0.0
var speed: float = 0.0 # km per game second
var energy: float = 100.0
var row: int = 1 # 0 top .. 2 bottom of peloton
var gels: int = 2
var sprinting: bool = false
var cadence_t: float = 0.0 # marker phase 0..1 ping-pong
var pedal_phase: float = 0.0
var scroll: float = 0.0
var race_t: float = 0.0
var riders: Array = []
var finished: bool = false
var target_place: int = 3
var msg: String = ""
var msg_t: float = 0.0
var combo: int = 0
var slip: bool = false

func config() -> Dictionary:
	return {
		"title": "Cycling Tour Sprint",
		"tagline": "Hide in the slipstream, then launch your sprint!",
		"howto": "Tap PEDAL (or Space) when the cadence marker crosses the green zone to build speed. Perfect pedalling in a row builds a combo bonus; sloppy taps waste energy.\n\nMove UP and DOWN (or W / S) between rows of the peloton. Sit directly behind another rider to slipstream: you hold speed for far less energy. Riding out front in the wind is expensive.\n\nHills slow everyone and drain energy faster. Use an energy GEL (or G) when you are fading — you only carry two. In the final kilometre, hit SPRINT (or Shift) to spend whatever energy is left.\n\nFinish in the target position to win. Stages get longer, hillier and faster every level!",
		"seed": 11838, "sfx_base": 493.9,
		"music_notes": [493.9, 587.3, 739.99, 587.3, 659.3, 739.99],
		"palette": {"bg_top": Color("#7ec8f7"), "bg_bottom": Color("#3a9e5f"), "accent": Color("#ff7b1c"), "accent2": Color("#ffe45e"), "panel": Color("#1d4e3a")},
		"over_demo": "Dropped from the peloton — save energy in the slipstream!",
	}

func hill_at(d: float) -> float:
	# 0 flat .. 1 steep, deterministic stage profile.
	var t := d / total_km
	var h := 0.0
	h += 0.75 * exp(-pow((t - 0.38) / 0.10, 2.0))
	h += 0.95 * exp(-pow((t - 0.68) / 0.09, 2.0)) * (0.7 + 0.15 * float(level))
	return clampf(h, 0.0, 1.0)

func game_start() -> void:
	total_km = 10.0 + float(level - 1) * 1.5
	dist = 0.0
	speed = 0.16
	energy = 100.0
	row = 1
	gels = 2
	sprinting = false
	cadence_t = 0.0
	pedal_phase = 0.0
	race_t = 0.0
	finished = false
	combo = 0
	msg = ""
	msg_t = 0.0
	target_place = maxi(1, 4 - level)
	riders.clear()
	for i in 8:
		riders.append({
			"name": RIDER_NAMES[i], "dist": rng.randf_range(-0.06, 0.10),
			"base": 0.205 + float(i) * 0.0045 + float(level - 1) * 0.008 + rng.randf_range(-0.004, 0.004),
			"col": Color(RIDER_COLS[i]), "row": i % 3, "phase": rng.randf() * TAU,
			"kick": rng.randf_range(0.86, 0.94),
		})
	set_hint("Tap PEDAL in the green cadence zone!")

func place() -> int:
	var p := 1
	for r in riders:
		if float(r["dist"]) > dist:
			p += 1
	return p

func slipstreaming() -> bool:
	for r in riders:
		var gap := float(r["dist"]) - dist
		if int(r["row"]) == row and gap > 0.015 and gap < 0.22:
			return true
	return false

func cadence_pos() -> float:
	# Ping-pong 0..1, faster on hills / while sprinting.
	return absf(fmod(cadence_t, 2.0) - 1.0)

func _pedal() -> void:
	if finished:
		return
	var pos := cadence_pos()
	var quality := clampf(1.0 - absf(pos - 0.5) / 0.5, 0.0, 1.0)
	pedal_phase += PI * 0.5
	if quality > 0.78:
		combo += 1
		speed = minf(0.42, speed + 0.030 + (0.010 if combo >= 4 else 0.0))
		energy = maxf(0.0, energy - 0.35)
		play_sfx("pop", 1.1 + quality * 0.3)
		if combo > 0 and combo % 6 == 0:
			add_score(45)
			floater(Vector2(W * 0.38, H * 0.34), "CADENCE x" + str(combo) + " +45", col("accent2"))
	elif quality > 0.45:
		combo = 0
		speed = minf(0.40, speed + 0.016)
		energy = maxf(0.0, energy - 0.7)
		play_sfx("click", 1.0)
	else:
		combo = 0
		speed = maxf(0.08, speed - 0.012)
		energy = maxf(0.0, energy - 1.3)
		msg = "Off the beat — wait for green!"
		msg_t = 0.8
		play_sfx("hit", 0.85)

func _move_row(d: int) -> void:
	var nr := clampi(row + d, 0, 2)
	if nr != row:
		row = nr
		play_sfx("click", 1.2)

func _gel() -> void:
	if finished:
		return
	if gels <= 0:
		set_hint("No gels left!")
		play_sfx("hit", 0.8)
		return
	if energy > 88.0:
		set_hint("Energy is fine — save the gel!")
		return
	gels -= 1
	energy = minf(100.0, energy + 34.0)
	add_score(30)
	play_sfx("coin", 1.25)
	msg = "Energy gel! +" + "34 energy"
	msg_t = 1.1
	burst(Vector2(W * 0.38, H * 0.52), Color("#2ee66b"), 16, 220.0)

func _sprint() -> void:
	if finished or sprinting:
		return
	if dist < total_km - 1.2:
		set_hint("Save the sprint for the final kilometre!")
		play_sfx("hit", 0.85)
		return
	sprinting = true
	msg = "SPRINT! Empty the tank!"
	msg_t = 1.4
	play_sfx("shoot", 1.3)
	add_shake(3.0)

func game_button(id: String) -> bool:
	if state != State.PLAY:
		return false
	match id:
		"pedal": _pedal()
		"row_up": _move_row(-1)
		"row_down": _move_row(1)
		"gel": _gel()
		"sprint": _sprint()
		_: return false
	return true

func game_press(pos: Vector2) -> void:
	if pos.y > top_y() + 80.0 * S and pos.y < bottom_y() - 120.0 * S:
		_pedal()

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	match k:
		KEY_SPACE, KEY_RIGHT, KEY_D: _pedal()
		KEY_UP, KEY_W: _move_row(-1)
		KEY_DOWN, KEY_S: _move_row(1)
		KEY_G: _gel()
		KEY_SHIFT: _sprint()

func game_update(delta: float) -> void:
	if finished:
		return
	race_t += delta
	msg_t = maxf(0.0, msg_t - delta)
	var hill := hill_at(dist)
	cadence_t += delta * (1.55 + hill * 0.35 + (0.55 if sprinting else 0.0))
	slip = slipstreaming()
	# Speed decays toward a cruise set by terrain, slipstream and sprint.
	var cruise := 0.205 - hill * 0.055
	if slip:
		cruise += 0.028
	if sprinting:
		cruise += 0.115 * clampf(energy / 45.0, 0.25, 1.0)
	if energy < 18.0:
		cruise *= 0.72
	speed = lerpf(speed, cruise, clampf(delta * 0.55, 0.0, 1.0))
	dist += speed * delta
	scroll += speed * delta * 1500.0 * S
	pedal_phase += delta * (4.0 + speed * 26.0)
	# Energy: front riding and hills cost, slipstream saves.
	var drain := 0.85 + hill * 1.5 + maxf(0.0, speed - 0.22) * 9.0
	if slip:
		drain *= 0.38
	if sprinting:
		drain += 5.2
	energy = clampf(energy - drain * delta, 0.0, 100.0)
	if slip and int(race_t * 2.0) != int((race_t - delta) * 2.0):
		add_score(2)
	# Riders.
	for r in riders:
		var rd: float = float(r["dist"])
		var rs: float = float(r["base"]) * (1.0 - hill_at(rd) * 0.24) * (1.0 + 0.03 * sin(race_t * 0.5 + float(r["phase"])))
		if rd > total_km * float(r["kick"]):
			rs *= 1.16
		r["dist"] = minf(total_km + 0.5, rd + rs * delta)
	if energy <= 0.0 and dist < total_km - 0.15:
		finished = true
		add_shake(7.0)
		finish_game(false, "You cracked at " + str(snappedf(dist, 0.1)) + " km and were dropped. Slipstream behind riders, pedal on the beat, and time your gels and sprint.")
		return
	if dist >= total_km:
		finished = true
		dist = total_km
		var p := place()
		add_score(maxi(0, (10 - p) * 130) + int(energy))
		if p <= target_place:
			finish_game(true, "Stage win contention: finished " + _ordinal(p) + " of 9 over " + str(snappedf(total_km, 0.1)) + " km with " + str(int(energy)) + "% energy left. Target was top " + str(target_place) + " — harder stage at level " + str(level + 1) + "!")
		else:
			finish_game(false, "Finished " + _ordinal(p) + " of 9, outside the top-" + str(target_place) + " target. Hide in the slipstream longer and launch the sprint later.")

func _ordinal(p: int) -> String:
	match p:
		1: return "1st"
		2: return "2nd"
		3: return "3rd"
		_: return str(p) + "th"

func setup_demo() -> void:
	score = 580
	total_km = 10.0
	dist = 6.4
	speed = 0.27
	energy = 56.0
	row = 1
	gels = 1
	sprinting = false
	cadence_t = 0.55
	pedal_phase = 1.3
	race_t = 28.0
	target_place = 3
	combo = 5
	var offs := [0.42, 0.14, 0.05, -0.18, -0.34, -0.52, -0.75, -1.0]
	var rows := [0, 1, 2, 1, 0, 2, 1, 0]
	for i in riders.size():
		riders[i]["dist"] = dist + offs[i]
		riders[i]["row"] = rows[i]

func road_y(row_i: int) -> float:
	return H * 0.44 + float(row_i) * H * 0.135

func _draw_bike(c: Vector2, s: float, jersey: Color, phase: float, is_player: bool) -> void:
	var wr := 26.0 * s
	var rear := c + Vector2(-34.0 * s, 0)
	var front := c + Vector2(36.0 * s, 0)
	draw_circle(c + Vector2(4.0 * s, wr * 0.92), 42.0 * s, Color(0, 0, 0, 0.16))
	for hub in [rear, front]:
		draw_arc(hub, wr, 0, TAU, 28, Color("#22293a"), 6.0 * s)
		draw_arc(hub, wr * 0.82, 0, TAU, 24, Color(1, 1, 1, 0.55), 2.5 * s)
		for i in 4:
			var a := phase * 2.4 + float(i) * PI * 0.5
			draw_line(hub, hub + Vector2(cos(a), sin(a)) * wr * 0.9, Color(0.85, 0.9, 0.95, 0.8), 2.5 * s)
		draw_circle(hub, 5.0 * s, Color("#8d93a3"))
	var seat := c + Vector2(-14.0 * s, -34.0 * s)
	var bars := c + Vector2(28.0 * s, -36.0 * s)
	var crank := c + Vector2(-2.0 * s, -6.0 * s)
	# frame
	draw_line(rear, seat, jersey, 6.0 * s)
	draw_line(seat, bars, jersey, 6.0 * s)
	draw_line(bars, front, Color("#39424e"), 5.0 * s)
	draw_line(crank, bars, jersey, 6.0 * s)
	draw_line(crank, seat, jersey, 5.0 * s)
	draw_line(crank, rear, Color("#39424e"), 4.0 * s)
	draw_line(seat + Vector2(-10.0 * s, -3.0 * s), seat + Vector2(9.0 * s, -3.0 * s), Color("#22293a"), 7.0 * s)
	draw_arc(bars + Vector2(4.0 * s, 2.0 * s), 10.0 * s, -0.4, 2.2, 12, Color("#22293a"), 5.0 * s)
	draw_circle(crank, 9.0 * s, Color("#556270"))
	# rider: hips, leaning torso, arms to bars, pedalling legs
	var hip := seat + Vector2(-2.0 * s, -14.0 * s)
	var shoulder := c + Vector2(16.0 * s, -62.0 * s)
	for side in 2:
		var ph := phase + float(side) * PI
		var pedal := crank + Vector2(cos(ph) * 15.0 * s, sin(ph) * 15.0 * s)
		var knee := hip + Vector2(14.0 * s + cos(ph) * 8.0 * s, 22.0 * s + sin(ph) * 6.0 * s)
		var skin := Color("#c98a5a") if side == 0 else Color("#a96f42")
		draw_line(hip, knee, Color("#22293a"), 11.0 * s)
		draw_line(knee, pedal, skin, 8.0 * s)
		draw_line(pedal, pedal + Vector2(13.0 * s, 0), Color.WHITE, 6.0 * s)
	draw_line(hip, shoulder, jersey, 20.0 * s)
	draw_line(hip + Vector2(-3.0 * s, -6.0 * s), shoulder + Vector2(-4.0 * s, 2.0 * s), Color(1, 1, 1, 0.4), 6.0 * s)
	draw_line(shoulder, bars + Vector2(2.0 * s, -2.0 * s), Color("#c98a5a"), 8.0 * s)
	var head := shoulder + Vector2(12.0 * s, -13.0 * s)
	draw_circle(head, 12.5 * s, Color("#d99a63"))
	draw_arc(head, 12.5 * s, PI * 0.9, PI * 2.05, 16, jersey, 10.0 * s)
	draw_line(head + Vector2(4.0 * s, -3.0 * s), head + Vector2(13.0 * s, -2.0 * s), Color("#16324a"), 5.0 * s)
	if is_player:
		draw_arc(c + Vector2(0, -26.0 * s), 58.0 * s, 0, TAU, 32, Color(col("accent2"), 0.9), 3.5 * s)

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c + Vector2(-r * 0.62, -r * 0.62), r * 0.28, Color("#ffd60a"))
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 1.1, r * 0.45), c + Vector2(-r * 0.25, -r * 0.45), c + Vector2(r * 0.45, r * 0.45)]), Color("#2e9e5f"))
	draw_colored_polygon(PackedVector2Array([c + Vector2(0.0, r * 0.45), c + Vector2(r * 0.75, -r * 0.30), c + Vector2(r * 1.1, r * 0.45)]), Color("#3a9e5f"))
	rr(Rect2(c + Vector2(-r * 1.1, r * 0.42), Vector2(r * 2.2, r * 0.42)), Color("#3d4454"), 6.0)
	for i in 4:
		rr(Rect2(c + Vector2(-r * 0.95 + float(i) * r * 0.55, r * 0.60), Vector2(r * 0.30, r * 0.07)), Color.WHITE, 3.0)
	_draw_bike(c + Vector2(-r * 0.42, r * 0.36), r / 105.0, Color("#38b6ff"), 0.6, false)
	_draw_bike(c + Vector2(r * 0.30, r * 0.44), r / 88.0, col("accent"), 1.4, false)

func game_draw() -> void:
	var hill := hill_at(dist)
	# Hills / mountains parallax.
	for layer in 2:
		var base := H * (0.40 - float(layer) * 0.06)
		var pts := PackedVector2Array()
		pts.append(Vector2(0, H * 0.46))
		for i in 17:
			var fx := float(i) / 16.0
			var wy := base - (sin(fx * 9.0 + float(layer) * 2.0 + scroll * 0.0006 * (1.0 + float(layer))) * 0.5 + 0.5) * H * (0.10 + hill * 0.10)
			pts.append(Vector2(fx * W, wy))
		pts.append(Vector2(W, H * 0.46))
		draw_colored_polygon(pts, Color("#5da87a") if layer == 0 else Color("#2e7d4f"))
	draw_circle(Vector2(W * 0.88, H * 0.17), 40.0 * S, Color("#ffd60a"))
	draw_circle(Vector2(W * 0.88, H * 0.17), 54.0 * S, Color(1, 0.84, 0.04, 0.25))
	# Road.
	rr(Rect2(0, H * 0.40, W, H * 0.46), Color("#3d4454"), 0)
	for lane in 4:
		var ly := H * 0.40 + float(lane) * H * 0.135 + 34.0 * S
		for i in 10:
			var lx := fmod(float(i) * 160.0 * S - scroll, W + 160.0 * S) - 80.0 * S
			rr(Rect2(lx, ly, 84.0 * S, 7.0 * S), Color(1, 1, 1, 0.55), 3.0 * S)
	# Finish gantry when close.
	var remain := total_km - dist
	if remain < 1.4:
		var gx := W * 0.38 + remain / 1.4 * W * 0.52
		rr(Rect2(gx - 8.0 * S, H * 0.30, 16.0 * S, H * 0.56), Color("#22293a"), 6.0 * S)
		for i in 8:
			rr(Rect2(gx - 8.0 * S, H * 0.30 + float(i) * H * 0.07, 16.0 * S, H * 0.035),
				Color.WHITE if i % 2 == 0 else Color("#22293a"), 2.0 * S)
		rr(Rect2(gx - 90.0 * S, H * 0.22, 180.0 * S, 52.0 * S), col("accent"), 12.0 * S, Color.WHITE, 2)
		text_center("FINISH", Vector2(gx, H * 0.22 + 26.0 * S), 30.0 * S, Color.WHITE, 170.0 * S)
	# Slipstream wake behind the rider ahead.
	var player_pos := Vector2(W * 0.38, road_y(row) + 26.0 * S)
	if slip:
		for i in 3:
			var wy := player_pos.y - 44.0 * S + float(i) * 26.0 * S
			draw_line(Vector2(player_pos.x + 30.0 * S, wy), Vector2(player_pos.x + 150.0 * S, wy), Color(0.55, 0.9, 1.0, 0.65), 6.0 * S)
		text_center("SLIPSTREAM — ENERGY SAVED", Vector2(W * 0.5, H * 0.285), 27.0 * S, Color("#7fd4ff"), 560.0 * S)
	# Riders sorted far row first.
	for draw_row in 3:
		for r in riders:
			if int(r["row"]) != draw_row:
				continue
			var rel := float(r["dist"]) - dist
			if absf(rel) < 1.25:
				var rx := W * 0.38 + rel / 1.25 * W * 0.46
				_draw_bike(Vector2(rx, road_y(draw_row) + 26.0 * S), 0.86 * S, Color(r["col"]),
					pedal_phase * 0.9 + float(r["phase"]), false)
		if row == draw_row:
			_draw_bike(player_pos, 1.05 * S, col("accent"), pedal_phase, true)
	# Stage progress.
	var track := Rect2(margin(), top_y() + 70.0 * S, W - 2.0 * margin(), 30.0 * S)
	rr(track, Color(0, 0, 0, 0.42), 15.0 * S, Color(1, 1, 1, 0.35), 1)
	for r in riders:
		draw_circle(Vector2(track.position.x + clampf(float(r["dist"]) / total_km, 0.0, 1.0) * track.size.x, track.get_center().y), 8.0 * S, Color(r["col"]))
	draw_circle(Vector2(track.position.x + clampf(dist / total_km, 0.0, 1.0) * track.size.x, track.get_center().y), 12.0 * S, col("accent"))
	draw_arc(Vector2(track.position.x + clampf(dist / total_km, 0.0, 1.0) * track.size.x, track.get_center().y), 12.0 * S, 0, TAU, 22, Color.WHITE, 3.0 * S)
	text_center(str(snappedf(dist, 0.1)) + " / " + str(snappedf(total_km, 0.1)) + " km" + ("   •   HILL!" if hill > 0.45 else ""),
		Vector2(W * 0.5, track.position.y + track.size.y + 25.0 * S), 25.0 * S, Color.WHITE, 480.0 * S)
	# Energy bar + cadence meter.
	var eb := Rect2(margin(), bottom_y() - 148.0 * S, 355.0 * S, 38.0 * S)
	rr(eb, Color(0, 0, 0, 0.48), 19.0 * S, Color(1, 1, 1, 0.35), 1)
	rr(Rect2(eb.position + Vector2(3, 3) * S, Vector2((eb.size.x - 6.0 * S) * clampf(energy / 100.0, 0.0, 1.0), eb.size.y - 6.0 * S)),
		Color("#2ee66b") if energy > 28.0 else Color("#ff4757"), 15.0 * S)
	text_center("ENERGY " + str(int(energy)) + "%   GELS x" + str(gels), eb.get_center(), 23.0 * S, Color.WHITE, eb.size.x)
	var cm := Rect2(W * 0.5 - 230.0 * S, bottom_y() - 148.0 * S, 460.0 * S, 38.0 * S)
	rr(cm, Color(0, 0, 0, 0.48), 19.0 * S, Color(1, 1, 1, 0.35), 1)
	rr(Rect2(cm.position.x + cm.size.x * 0.36, cm.position.y + 3.0 * S, cm.size.x * 0.28, cm.size.y - 6.0 * S), Color("#2ee66b"), 13.0 * S)
	var mx := cm.position.x + cm.size.x * cadence_pos()
	draw_circle(Vector2(mx, cm.get_center().y), 15.0 * S, Color.WHITE)
	draw_arc(Vector2(mx, cm.get_center().y), 15.0 * S, 0, TAU, 20, Color("#16324a"), 3.0 * S)
	text_center("CADENCE", cm.get_center() + Vector2(0, -32.0 * S), 21.0 * S, Color(1, 1, 1, 0.9), 300.0 * S)
	if msg_t > 0.0 and not slip:
		text_center(msg, Vector2(W * 0.5, H * 0.285), 29.0 * S, col("accent2"), W - 200.0 * S)
	if state == State.PLAY:
		var by := bottom_y() - 96.0 * S
		add_button("row_up", Rect2(margin(), by, 150.0 * S, 86.0 * S), "▲ UP", Color(0, 0, 0, 0.45), Color.WHITE, 27.0)
		add_button("row_down", Rect2(margin() + 162.0 * S, by, 150.0 * S, 86.0 * S), "▼ DOWN", Color(0, 0, 0, 0.45), Color.WHITE, 27.0)
		add_button("gel", Rect2(W * 0.5 - 230.0 * S, by, 220.0 * S, 86.0 * S), "GEL x" + str(gels),
			Color("#1d9e57") if energy < 45.0 and gels > 0 else Color(0, 0, 0, 0.45), Color.WHITE, 29.0)
		add_button("sprint", Rect2(W * 0.5 + 10.0 * S, by, 220.0 * S, 86.0 * S), "SPRINT!",
			Color("#ff4757") if remain < 1.2 and not sprinting else Color(0, 0, 0, 0.45), Color.WHITE, 29.0)
		add_button("pedal", Rect2(W - margin() - 300.0 * S, by, 300.0 * S, 86.0 * S), "PEDAL",
			col("accent") if absf(cadence_pos() - 0.5) < 0.14 else Color(0.45, 0.22, 0.08, 0.85), Color.WHITE, 36.0)
		hud("SCORE  " + str(score), _ordinal(place()) + "  •  TOP " + str(target_place))
	else:
		chip(Rect2(margin(), top_y(), 232.0 * S, 54.0 * S), "SCORE  " + str(score), 26.0)
