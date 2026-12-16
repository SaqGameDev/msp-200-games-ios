extends "res://scripts/framework.gd"
# Marathon Runner Pace — pace zones, stamina, hydration, water stations, hills and rivals.

const TOTAL_KM := 42.195
const PACE_NAMES := ["EASY", "STEADY", "PUSH", "SPRINT"]
const PACE_SPEED := [0.52, 0.72, 0.92, 1.18] # km per game second
const PACE_DRAIN := [-1.15, 0.55, 1.85, 3.6] # stamina per second
const RIVAL_NAMES := ["KIP", "MARA", "JONAS", "ZOE", "ELI"]
const RIVAL_COLS := ["#38b6ff", "#2ee66b", "#b388ff", "#ff8ac2", "#ffd60a"]

var dist: float = 0.0
var pace: int = 1
var stamina: float = 100.0
var hydration: float = 100.0
var race_time: float = 0.0
var rivals: Array = [] # {name, dist, base, col, lane, phase}
var stations: Array = [10.0, 20.0, 30.0, 36.0]
var station_used: Array = []
var split_km: int = 0
var event_kind: String = "flat" # flat, hill, tailwind, headwind
var event_until: float = 5.0
var msg: String = ""
var msg_t: float = 0.0
var run_phase: float = 0.0
var scroll: float = 0.0
var finished: bool = false
var target_place: int = 3
var drank_flash: float = 0.0

func config() -> Dictionary:
	return {
		"title": "Marathon Runner Pace",
		"tagline": "Run smart for 42.2 km. Finish fast, not empty!",
		"howto": "Pick a pace zone with the four buttons (or keys 1-4). EASY recovers stamina, STEADY is efficient, PUSH is fast but draining, and SPRINT burns stamina quickly.\n\nWatch both bars: if stamina hits zero you blow up and have to stop. Hydration falls all race and low hydration makes stamina drain much faster. When a water station is close, tap DRINK (or Space) as you pass it to refill hydration.\n\nHills slow you down, headwinds cost extra, and tailwinds are free speed. Save something for the final kilometres, then sprint for the line. Finish in the target position to win — rivals get faster every level!",
		"seed": 11636, "sfx_base": 440.0,
		"music_notes": [440.0, 523.3, 659.3, 523.3, 587.3, 659.3],
		"palette": {"bg_top": Color("#ffb347"), "bg_bottom": Color("#2e7d6b"), "accent": Color("#ff4757"), "accent2": Color("#ffd60a"), "panel": Color("#173f35")},
		"over_demo": "The wall wins this time — pace it smarter next race!",
	}

func game_start() -> void:
	dist = 0.0
	pace = 1
	stamina = 100.0
	hydration = 100.0
	race_time = 0.0
	split_km = 0
	event_kind = "flat"
	event_until = 5.0
	msg = ""
	msg_t = 0.0
	finished = false
	drank_flash = 0.0
	target_place = maxi(1, 4 - level)
	station_used = [false, false, false, false]
	rivals.clear()
	for i in 5:
		rivals.append({
			"name": RIVAL_NAMES[i], "dist": 0.0,
			"base": 0.70 + float(i) * 0.018 + float(level - 1) * 0.022 + rng.randf_range(-0.012, 0.012),
			"col": Color(RIVAL_COLS[i]), "lane": i, "phase": rng.randf() * TAU,
			"kick": rng.randf_range(34.0, 39.0),
		})
	set_hint("Tap a pace zone. Save stamina for the finish!")

func place() -> int:
	var p := 1
	for r in rivals:
		if float(r["dist"]) > dist:
			p += 1
	return p

func station_near() -> int:
	for i in stations.size():
		if not bool(station_used[i]) and absf(dist - float(stations[i])) < 1.1:
			return i
	return -1

func next_station() -> float:
	for i in stations.size():
		if not bool(station_used[i]) and float(stations[i]) > dist - 1.1:
			return float(stations[i])
	return -1.0

func _set_pace(p: int) -> void:
	if finished or p == pace:
		return
	pace = clampi(p, 0, 3)
	play_sfx("click", 0.9 + float(pace) * 0.12)
	if pace == 3 and dist < 30.0:
		set_hint("Sprinting early burns stamina fast!")
	elif pace == 0:
		set_hint("Easy pace: stamina recovering.")

func _drink() -> void:
	var i := station_near()
	if i < 0:
		set_hint("No water station here — watch for the blue cups!")
		play_sfx("hit", 0.8)
		return
	station_used[i] = true
	hydration = minf(100.0, hydration + 58.0)
	stamina = minf(100.0, stamina + 6.0)
	drank_flash = 0.8
	add_score(60)
	play_sfx("splash", 1.2)
	burst(Vector2(W * 0.42, H * 0.46), Color("#38b6ff"), 20, 240.0)
	floater(Vector2(W * 0.42, H * 0.36), "HYDRATED +60", Color("#7fd4ff"))
	msg = "Water station: hydration restored!"
	msg_t = 1.4

func game_button(id: String) -> bool:
	if state != State.PLAY:
		return false
	if id.begins_with("pace"):
		_set_pace(int(id.substr(4)))
		return true
	if id == "drink":
		_drink()
		return true
	return false

func game_press(pos: Vector2) -> void:
	# Tapping the runner area grabs water when a station is near.
	if station_near() >= 0 and pos.y > H * 0.30 and pos.y < H * 0.68:
		_drink()

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	match k:
		KEY_1: _set_pace(0)
		KEY_2: _set_pace(1)
		KEY_3: _set_pace(2)
		KEY_4: _set_pace(3)
		KEY_LEFT, KEY_A: _set_pace(pace - 1)
		KEY_RIGHT, KEY_D: _set_pace(pace + 1)
		KEY_SPACE, KEY_ENTER: _drink()

func _roll_event() -> void:
	var roll := rng.randf()
	if roll < 0.30:
		event_kind = "hill"
	elif roll < 0.52:
		event_kind = "headwind"
	elif roll < 0.74:
		event_kind = "tailwind"
	else:
		event_kind = "flat"
	event_until = dist + rng.randf_range(3.5, 6.0)
	match event_kind:
		"hill":
			msg = "Hill ahead — ease off or pay for it!"
			msg_t = 1.6
		"headwind":
			msg = "Headwind! Drafting pace costs more."
			msg_t = 1.6
		"tailwind":
			msg = "Tailwind — free speed!"
			msg_t = 1.6

func game_update(delta: float) -> void:
	if finished:
		return
	race_time += delta
	msg_t = maxf(0.0, msg_t - delta)
	drank_flash = maxf(0.0, drank_flash - delta)
	if dist >= event_until and dist < TOTAL_KM - 2.0:
		_roll_event()
	var speed: float = PACE_SPEED[pace]
	var drain: float = PACE_DRAIN[pace]
	match event_kind:
		"hill":
			speed *= 0.82
			drain += 0.85
		"headwind":
			speed *= 0.90
			drain += 0.55
		"tailwind":
			speed *= 1.10
			drain -= 0.25
	# Low hydration and low stamina both slow the runner.
	if hydration < 30.0:
		drain += 1.5
		speed *= 0.92
	if stamina < 22.0:
		speed *= 0.82 + stamina / 22.0 * 0.18
	dist += speed * delta
	scroll += speed * delta * 260.0 * S
	run_phase += delta * (6.0 + speed * 7.0)
	stamina = clampf(stamina - drain * delta, 0.0, 100.0)
	hydration = clampf(hydration - delta * (1.05 + float(pace) * 0.28), 0.0, 100.0)
	# Rivals: steady with a late kick, slight surging.
	for r in rivals:
		var rs: float = float(r["base"]) * (1.0 + 0.05 * sin(race_time * 0.35 + float(r["phase"])))
		if float(r["dist"]) > float(r["kick"]):
			rs *= 1.10
		r["dist"] = minf(TOTAL_KM + 2.0, float(r["dist"]) + rs * delta)
	# Km splits.
	var km := int(dist)
	if km > split_km and km >= 1:
		split_km = km
		if km % 5 == 0 and km < 42:
			var pts := maxi(20, 90 - place() * 10)
			add_score(pts)
			msg = str(km) + " km split — position " + str(place()) + "  +" + str(pts)
			msg_t = 1.5
			play_sfx("coin", 1.0)
	# Missed a station?
	for i in stations.size():
		if not bool(station_used[i]) and dist > float(stations[i]) + 1.1:
			station_used[i] = true
			msg = "Missed the " + str(int(float(stations[i]))) + " km water station!"
			msg_t = 1.6
			play_sfx("hit", 0.9)
	if stamina <= 0.0 and dist < TOTAL_KM:
		finished = true
		add_shake(8.0)
		finish_game(false, "You blew up at " + str(snappedf(dist, 0.1)) + " km with an empty tank. Use EASY to recover, drink at every station, and save SPRINT for the last kilometres.")
		return
	if dist >= TOTAL_KM:
		finished = true
		dist = TOTAL_KM
		var p := place()
		var mins := int(race_time * 2.55)
		var clock := str(mins / 60) + ":" + "%02d" % (mins % 60)
		add_score(maxi(0, (7 - p) * 180) + int(stamina) * 2)
		if p <= target_place:
			finish_game(true, "Finished " + _ordinal(p) + " in " + clock + " with " + str(int(stamina)) + "% stamina left. Target was top " + str(target_place) + " — rivals speed up at level " + str(level + 1) + "!")
		else:
			finish_game(false, "Finished " + _ordinal(p) + " in " + clock + ", outside the top-" + str(target_place) + " target. Push earlier on tailwinds and protect your hydration.")

func _ordinal(p: int) -> String:
	match p:
		1: return "1st"
		2: return "2nd"
		3: return "3rd"
		_: return str(p) + "th"

func setup_demo() -> void:
	score = 520
	dist = 28.75
	pace = 2
	stamina = 58.0
	hydration = 44.0
	race_time = 36.0
	split_km = 28
	event_kind = "tailwind"
	event_until = 31.0
	target_place = 3
	station_used = [true, true, false, false]
	var offs := [0.55, 0.22, -0.35, -0.8, -1.4]
	var lanes := [0, 2, 1, 0, 2]
	for i in rivals.size():
		rivals[i]["dist"] = dist + offs[i]
		rivals[i]["lane"] = lanes[i]

func _bar(rect: Rect2, frac: float, color: Color, label: String) -> void:
	rr(rect, Color(0, 0, 0, 0.45), rect.size.y / 2.0, Color(1, 1, 1, 0.35), 1)
	var f := clampf(frac, 0.0, 1.0)
	if f > 0.02:
		rr(Rect2(rect.position + Vector2(3, 3) * S, Vector2((rect.size.x - 6.0 * S) * f, rect.size.y - 6.0 * S)), color, rect.size.y / 2.0)
	text_center(label, rect.get_center(), 23.0 * S, Color.WHITE, rect.size.x)

func _draw_runner(c: Vector2, s: float, shirt: Color, phase: float, is_player: bool) -> void:
	var bob := absf(sin(phase)) * 7.0 * s
	var hip := c + Vector2(0, -34.0 * s - bob)
	var shoulder := hip + Vector2(10.0 * s, -34.0 * s)
	# shadow
	draw_circle(c + Vector2(4.0 * s, 6.0 * s), 30.0 * s, Color(0, 0, 0, 0.22))
	# legs (two-segment, opposite phases)
	for side in 2:
		var ph := phase + float(side) * PI
		var knee := hip + Vector2(sin(ph) * 26.0 * s, 24.0 * s - maxf(0.0, cos(ph)) * 10.0 * s)
		var foot := knee + Vector2(sin(ph + 0.7) * 24.0 * s, 26.0 * s - maxf(0.0, sin(ph)) * 14.0 * s)
		var skin := Color("#c98a5a") if side == 0 else Color("#a96f42")
		draw_line(hip, knee, skin, 11.0 * s)
		draw_line(knee, foot, skin, 9.0 * s)
		draw_line(foot, foot + Vector2(15.0 * s, 2.0 * s), Color.WHITE, 8.0 * s)
		draw_line(foot + Vector2(2.0 * s, 3.0 * s), foot + Vector2(16.0 * s, 4.0 * s), shirt, 4.0 * s)
	# shorts + torso leaning forward
	draw_line(hip + Vector2(-4.0 * s, -4.0 * s), hip + Vector2(8.0 * s, 8.0 * s), Color("#22293a"), 20.0 * s)
	draw_line(hip, shoulder, shirt, 21.0 * s)
	draw_line(hip + Vector2(-2.0 * s, -8.0 * s), shoulder + Vector2(-3.0 * s, 4.0 * s), Color(1, 1, 1, 0.35), 6.0 * s)
	# arms pumping
	for side in 2:
		var ph := phase + float(side) * PI + PI
		var elbow := shoulder + Vector2(sin(ph) * 18.0 * s, 20.0 * s)
		var hand := elbow + Vector2(14.0 * s + cos(ph) * 8.0 * s, -8.0 * s)
		var skin2 := Color("#c98a5a") if side == 0 else Color("#a96f42")
		draw_line(shoulder, elbow, skin2, 9.0 * s)
		draw_line(elbow, hand, skin2, 8.0 * s)
		draw_circle(hand, 5.5 * s, skin2)
	# head + cap
	var head := shoulder + Vector2(9.0 * s, -15.0 * s)
	draw_circle(head, 13.5 * s, Color("#d99a63"))
	draw_arc(head, 13.5 * s, PI * 0.95, PI * 2.05, 16, shirt, 9.0 * s)
	draw_line(head + Vector2(8.0 * s, -7.0 * s), head + Vector2(24.0 * s, -5.0 * s), shirt, 6.0 * s)
	draw_circle(head + Vector2(6.0 * s, -1.0 * s), 2.2 * s, Color("#22293a"))
	if is_player:
		# race bib
		rr(Rect2(shoulder + Vector2(-4.0 * s, 2.0 * s), Vector2(20.0 * s, 16.0 * s)), Color.WHITE, 3.0 * s)
		text_center("42", shoulder + Vector2(6.0 * s, 10.0 * s), 13.0 * s, Color("#22293a"), 24.0 * s)

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#ffcf87"))
	draw_circle(c + Vector2(-r * 0.62, -r * 0.62), r * 0.30, Color("#ffd60a"))
	for i in 4:
		var bx := c.x - r + float(i) * r * 0.52
		rr(Rect2(bx, c.y - r * 0.28 - float(i % 2) * r * 0.22, r * 0.42, r * 0.72), Color("#5b7a8c"), 4.0)
	rr(Rect2(c + Vector2(-r * 1.02, r * 0.42), Vector2(r * 2.04, r * 0.60)), Color("#3d4454"), 6.0)
	for i in 5:
		rr(Rect2(c + Vector2(-r * 0.92 + float(i) * r * 0.42, r * 0.68), Vector2(r * 0.24, r * 0.07)), Color.WHITE, 3.0)
	_draw_runner(c + Vector2(-r * 0.12, r * 0.42), r / 95.0, col("accent"), 1.2, true)
	# water cup
	var cup := c + Vector2(r * 0.62, r * 0.10)
	draw_colored_polygon(PackedVector2Array([cup + Vector2(-r * 0.16, -r * 0.20), cup + Vector2(r * 0.16, -r * 0.20), cup + Vector2(r * 0.11, r * 0.22), cup + Vector2(-r * 0.11, r * 0.22)]), Color("#38b6ff"))
	draw_line(cup + Vector2(-r * 0.16, -r * 0.08), cup + Vector2(r * 0.16, -r * 0.08), Color(1, 1, 1, 0.8), r * 0.045)

func game_draw() -> void:
	# Skyline + crowd + road scene.
	var road_y := H * 0.60
	var horizon := H * 0.34
	for i in 7:
		var bx := fmod(float(i) * 150.0 * S - scroll * 0.25, W + 160.0 * S) - 80.0 * S
		var bh := (90.0 + float((i * 37) % 70)) * S
		rr(Rect2(bx, horizon - bh, 104.0 * S, bh), Color(0.25, 0.38, 0.46, 0.75), 6.0 * S)
		for wy in 3:
			for wx in 3:
				rr(Rect2(bx + (14.0 + float(wx) * 30.0) * S, horizon - bh + (14.0 + float(wy) * 30.0) * S, 16.0 * S, 18.0 * S), Color(1, 0.9, 0.55, 0.75), 3.0 * S)
	draw_circle(Vector2(W * 0.84, H * 0.20), 44.0 * S, Color("#ffd60a"))
	draw_circle(Vector2(W * 0.84, H * 0.20), 58.0 * S, Color(1, 0.84, 0.04, 0.25))
	# Event scenery cue.
	if event_kind == "hill":
		draw_colored_polygon(PackedVector2Array([Vector2(0, road_y), Vector2(W * 0.45, horizon + 30.0 * S), Vector2(W, road_y)]), Color(0.16, 0.45, 0.30, 0.55))
	elif event_kind == "headwind" or event_kind == "tailwind":
		var dir := -1.0 if event_kind == "headwind" else 1.0
		for i in 4:
			var wy := H * (0.30 + float(i) * 0.055)
			var wx := fmod(time * 320.0 * S * dir + float(i) * 190.0 * S, W + 160.0 * S)
			if wx < 0.0:
				wx += W + 160.0 * S
			draw_line(Vector2(wx - 80.0 * S, wy), Vector2(wx, wy), Color(1, 1, 1, 0.55), 5.0 * S)
			draw_colored_polygon(PackedVector2Array([Vector2(wx, wy), Vector2(wx - dir * 18.0 * S, wy - 9.0 * S), Vector2(wx - dir * 18.0 * S, wy + 9.0 * S)]), Color(1, 1, 1, 0.7))
	# Crowd strip.
	rr(Rect2(0, horizon, W, road_y - horizon), Color(0.13, 0.35, 0.30, 0.55), 0)
	var crowd_rng := RandomNumberGenerator.new()
	crowd_rng.seed = 777
	for i in 46:
		var cxp := fmod(crowd_rng.randf() * (W + 80.0 * S) - scroll * 0.55, W + 80.0 * S) - 40.0 * S
		var cyp := horizon + 26.0 * S + crowd_rng.randf() * (road_y - horizon - 52.0 * S)
		var cc: Color = [Color("#ff8ac2"), Color("#38b6ff"), Color("#ffd60a"), Color("#2ee66b"), Color.WHITE][i % 5]
		draw_circle(Vector2(cxp, cyp), 9.0 * S, Color("#d99a63"))
		rr(Rect2(cxp - 10.0 * S, cyp + 8.0 * S, 20.0 * S, 22.0 * S), cc, 7.0 * S)
	# Road with lane lines scrolling.
	rr(Rect2(0, road_y, W, H * 0.20), Color("#3d4454"), 0)
	for lane in 3:
		var ly := road_y + (34.0 + float(lane) * 62.0) * S
		for i in 8:
			var lx := fmod(float(i) * 130.0 * S - scroll, W + 130.0 * S) - 65.0 * S
			rr(Rect2(lx, ly, 66.0 * S, 7.0 * S), Color(1, 1, 1, 0.65), 3.0 * S)
	# Water station ahead marker.
	var ns := next_station()
	if ns > 0.0 and ns - dist < 3.0:
		var sx := W * 0.42 + (ns - dist) / 3.0 * W * 0.52
		rr(Rect2(sx - 8.0 * S, road_y - 92.0 * S, 16.0 * S, 92.0 * S), Color("#2266aa"), 6.0 * S)
		rr(Rect2(sx - 62.0 * S, road_y - 140.0 * S, 124.0 * S, 52.0 * S), Color("#38b6ff"), 12.0 * S, Color.WHITE, 2)
		text_center("WATER", Vector2(sx, road_y - 114.0 * S), 27.0 * S, Color.WHITE, 120.0 * S)
		for i in 3:
			var cup := Vector2(sx - 34.0 * S + float(i) * 34.0 * S, road_y - 26.0 * S)
			draw_colored_polygon(PackedVector2Array([cup + Vector2(-11, -16) * S, cup + Vector2(11, -16) * S, cup + Vector2(8, 14) * S, cup + Vector2(-8, 14) * S]), Color("#bfeaff"))
	# Rivals near the player, then the player.
	for r in rivals:
		var rel := float(r["dist"]) - dist
		if absf(rel) < 1.6:
			var rx := W * 0.42 + rel / 1.6 * W * 0.44
			var ry := road_y + (52.0 + float(int(r["lane"]) % 3) * 58.0) * S
			_draw_runner(Vector2(rx, ry), 0.82 * S, Color(r["col"]), run_phase * 0.92 + float(r["phase"]), false)
			text_center(str(r["name"]), Vector2(rx, ry - 118.0 * S), 20.0 * S, Color(1, 1, 1, 0.9), 100.0 * S)
	_draw_runner(Vector2(W * 0.42, road_y + 118.0 * S), 1.18 * S, col("accent"), run_phase, true)
	if drank_flash > 0.0:
		draw_arc(Vector2(W * 0.42, road_y + 40.0 * S), 74.0 * S, 0, TAU, 32, Color(0.22, 0.71, 1.0, drank_flash), 6.0 * S)
	# Progress track with all runners.
	var track := Rect2(margin(), top_y() + 72.0 * S, W - 2.0 * margin(), 34.0 * S)
	rr(track, Color(0, 0, 0, 0.42), 17.0 * S, Color(1, 1, 1, 0.35), 1)
	for i in stations.size():
		var sx2 := track.position.x + float(stations[i]) / TOTAL_KM * track.size.x
		draw_circle(Vector2(sx2, track.get_center().y), 7.0 * S, Color("#38b6ff") if not bool(station_used[i]) else Color(1, 1, 1, 0.35))
	for r in rivals:
		var rx2 := track.position.x + clampf(float(r["dist"]) / TOTAL_KM, 0.0, 1.0) * track.size.x
		draw_circle(Vector2(rx2, track.get_center().y), 9.0 * S, Color(r["col"]))
	var px := track.position.x + clampf(dist / TOTAL_KM, 0.0, 1.0) * track.size.x
	draw_circle(Vector2(px, track.get_center().y), 13.0 * S, col("accent"))
	draw_circle(Vector2(px, track.get_center().y), 13.0 * S, Color(0, 0, 0, 0))
	draw_arc(Vector2(px, track.get_center().y), 13.0 * S, 0, TAU, 24, Color.WHITE, 3.0 * S)
	text_center(str(snappedf(dist, 0.1)) + " / 42.2 km", Vector2(W * 0.5, track.position.y + track.size.y + 26.0 * S), 25.0 * S, Color.WHITE, 320.0 * S)
	# Bars.
	var bw := W - 2.0 * margin()
	_bar(Rect2(margin(), H * 0.815, bw, 40.0 * S), stamina / 100.0,
		Color("#2ee66b") if stamina > 30.0 else Color("#ff4757"), "STAMINA  " + str(int(stamina)) + "%")
	_bar(Rect2(margin(), H * 0.815 + 50.0 * S, bw, 40.0 * S), hydration / 100.0,
		Color("#38b6ff") if hydration > 30.0 else Color("#ff8a3d"), "HYDRATION  " + str(int(hydration)) + "%")
	if msg_t > 0.0:
		text_center(msg, Vector2(W * 0.5, H * 0.255), 31.0 * S, col("accent2"), W - 80.0 * S)
	# Pace + drink buttons.
	if state == State.PLAY:
		var by := bottom_y() - 92.0 * S
		var gap := 12.0 * S
		var pw := (bw - gap * 3.0) / 4.0
		var pace_cols := [Color("#2e9e5f"), Color("#38b6ff"), Color("#ff8a3d"), Color("#ff4757")]
		for i in 4:
			var rect := Rect2(margin() + float(i) * (pw + gap), by, pw, 84.0 * S)
			add_button("pace" + str(i), rect, PACE_NAMES[i], pace_cols[i] if i == pace else Color(0, 0, 0, 0.45), Color.WHITE, 25.0)
			if i == pace:
				draw_arc(rect.get_center(), pw * 0.30, 0, TAU, 28, Color.WHITE, 3.0 * S)
		if station_near() >= 0:
			var pulse := 1.0 + 0.05 * sin(time * 8.0)
			add_button("drink", Rect2(W * 0.5 - 130.0 * S * pulse, H * 0.705, 260.0 * S * pulse, 76.0 * S), "DRINK!", Color("#1d8fe8"), Color.WHITE, 34.0)
		hud("SCORE  " + str(score), _ordinal(place()) + "  •  TOP " + str(target_place))
	else:
		chip(Rect2(margin(), top_y(), 232.0 * S, 54.0 * S), "SCORE  " + str(score), 26.0)
