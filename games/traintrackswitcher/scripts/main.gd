extends "res://scripts/framework.gd"
# Train Track Switcher — flip two junctions to route colour-coded trains to their stations.

const STATION_NAMES := ["ROSEWOOD", "SUNNYVALE", "LAGOON"]
const STATION_COLORS := [Color("#ef476f"), Color("#ffd166"), Color("#118ab2")]

var trains: Array = [] # {p,pts,target,speed,trail,stage}
var switch_up: bool = false # junction 1: true = branch up to station 0
var switch_down: bool = false # junction 2: true = branch down to station 2
var delivered: int = 0
var quota: int = 8
var strikes: int = 0
var spawn_t: float = 0.0
var spawn_interval: float = 5.0
var train_speed: float = 120.0
var total_score: int = 0
var finished: bool = false
var flash_j: int = -1
var flash_t: float = 0.0

func config() -> Dictionary:
	return {
		"title": "Train Track Switcher",
		"tagline": "Flip the junctions. Every train to its station!",
		"howto": "Trains roll in from the left, each painted for one of the three stations on the right. Tap a junction lever to flip where the track leads, and route every train to the station that matches its colour.\n\nJunction 1 sends trains up to Rosewood or straight on. Junction 2 sends them straight to Sunnyvale or down to Lagoon. A train arriving at the wrong station costs a strike — three strikes and the line closes.\n\nDeliver the quota to clear the level. Trains arrive faster and more often each level. Keys 1 and 2 flip the junctions.",
		"seed": 4313, "sfx_base": 392.0,
		"music_notes": [392.0, 440.0, 523.3, 440.0, 392.0, 329.6],
		"palette": {"bg_top": Color("#1d4e3a"), "bg_bottom": Color("#57a773"), "accent": Color("#ffd60a"), "accent2": Color("#ef476f"), "panel": Color("#173d2e")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 0.98, Color("#dff3e4"))
	# tracks converging
	for off in [-0.62, 0.0, 0.62]:
		draw_line(c + Vector2(-r * 0.95, off * r), c + Vector2(r * 0.1, 0), Color("#6b4f35"), r * 0.09)
	draw_line(c + Vector2(r * 0.1, 0), c + Vector2(r * 0.95, 0), Color("#6b4f35"), r * 0.09)
	_draw_loco(c + Vector2(r * 0.28, -r * 0.12), 0.0, r * 0.62, col("accent2"))
	draw_circle(c + Vector2(r * 0.1, r * 0.42), r * 0.16, col("accent"))
	draw_arc(c + Vector2(r * 0.1, r * 0.42), r * 0.16, 0, TAU, 24, Color("#333333"), r * 0.04)

func game_start() -> void:
	if level == 1:
		total_score = 0
	score = total_score
	trains.clear()
	delivered = 0
	quota = 6 + level * 2
	strikes = 0
	switch_up = false
	switch_down = false
	finished = false
	spawn_interval = maxf(3.0, 6.4 - float(level) * 0.55)
	train_speed = (105.0 + float(level) * 13.0) * S
	spawn_t = 2.2
	_spawn_train()
	set_hint("Tap the levers to route trains by colour!")

func setup_demo() -> void:
	total_score = 580
	score = 580
	delivered = 3
	switch_up = true
	switch_down = true
	trains.clear()
	_add_demo_train(_pt(0.14, 0.52), 0, 0)
	_add_demo_train(_pt(0.44, 0.52), 2, 1)
	_add_demo_train(_pt(0.70, 0.70), 2, 2)
	hint_timer = 0.0

func _add_demo_train(p: Vector2, target: int, stage: int) -> void:
	var pts := _route_from(stage, target)
	trains.append({"p": p, "pts": pts, "target": target, "speed": train_speed, "trail": [p], "stage": stage})

# Track geometry in normalised coords, mapped into the play area.
func _pt(fx: float, fy: float) -> Vector2:
	return Vector2(fx * W, (150.0 + fy * 430.0) * S + (H - 720.0 * S) * 0.5)

func _j1() -> Vector2:
	return _pt(0.30, 0.52)

func _j2() -> Vector2:
	return _pt(0.58, 0.52)

func _station_pos(i: int) -> Vector2:
	return _pt(0.885, [0.14, 0.52, 0.90][i])

func _route_from(stage: int, _target: int) -> Array:
	# Remaining waypoints given current switches; stage 0=before J1, 1=before J2, 2=final leg.
	if stage == 0:
		return [_j1()]
	if stage == 1:
		return [_j2()]
	return []

func _next_leg(tr: Dictionary) -> void:
	var stage := int(tr["stage"])
	if stage == 0:
		if switch_up:
			tr["pts"] = [_pt(0.44, 0.34), _pt(0.62, 0.18), _station_pos(0) + Vector2(-70.0 * S, 0), _station_pos(0) + Vector2(60.0 * S, 0)]
			tr["stage"] = 3
			tr["arrive"] = 0
		else:
			tr["pts"] = [_j2()]
			tr["stage"] = 1
	elif stage == 1:
		if switch_down:
			tr["pts"] = [_pt(0.72, 0.74), _pt(0.82, 0.88), _station_pos(2) + Vector2(-70.0 * S, 0), _station_pos(2) + Vector2(60.0 * S, 0)]
			tr["arrive"] = 2
		else:
			tr["pts"] = [_station_pos(1) + Vector2(-70.0 * S, 0), _station_pos(1) + Vector2(60.0 * S, 0)]
			tr["arrive"] = 1
		tr["stage"] = 3

func _spawn_train() -> void:
	if finished or delivered + trains.size() >= quota + 2:
		return
	var entry := _pt(-0.07, 0.52)
	for tr in trains:
		if Vector2(tr["p"]).distance_to(entry) < 210.0 * S:
			return
	var target := rng.randi_range(0, 2)
	trains.append({"p": entry, "pts": [_j1()], "target": target,
		"speed": train_speed * rng.randf_range(0.92, 1.06), "trail": [entry], "stage": 0, "arrive": -1})
	play_sfx("bounce", 0.7)

func game_update(delta: float) -> void:
	if finished:
		return
	if flash_t > 0.0:
		flash_t -= delta
	spawn_t -= delta
	if spawn_t <= 0.0:
		spawn_t = spawn_interval * rng.randf_range(0.85, 1.15)
		_spawn_train()
	var remove: Array = []
	for tr in trains:
		var p: Vector2 = tr["p"]
		var pts: Array = tr["pts"]
		if pts.is_empty():
			_next_leg(tr)
			pts = tr["pts"]
		if pts.is_empty():
			continue
		var wp: Vector2 = pts[0]
		var dir := (wp - p).normalized()
		# brake for a train ahead
		var speed := float(tr["speed"])
		for other in trains:
			if other == tr:
				continue
			var rel: Vector2 = Vector2(other["p"]) - p
			if rel.length() < 130.0 * S and rel.normalized().dot(dir) > 0.75:
				speed = minf(speed, float(other["speed"]) * clampf((rel.length() - 78.0 * S) / 60.0, 0.0, 1.0))
		var step := speed * delta
		if p.distance_to(wp) <= step:
			p = wp
			pts.pop_front()
			tr["pts"] = pts
			if pts.is_empty() and int(tr["stage"]) == 3:
				remove.append(tr)
				_arrive(tr)
			elif pts.is_empty():
				_next_leg(tr)
		else:
			p += dir * step
		tr["p"] = p
		tr["dir"] = dir
		var trail: Array = tr["trail"]
		if trail.is_empty() or Vector2(trail[0]).distance_to(p) > 7.0 * S:
			trail.push_front(p)
			if trail.size() > 60:
				trail.pop_back()
			tr["trail"] = trail
	for tr in remove:
		trains.erase(tr)
	if not finished and delivered >= quota:
		finished = true
		var bonus := (3 - strikes) * 150
		total_score += bonus
		score = total_score
		finish_game(true, str(delivered) + " trains delivered on time (+" + str(bonus) + " signal bonus). The timetable is a work of art!", "Line Cleared!")

func _arrive(tr: Dictionary) -> void:
	var at := int(tr.get("arrive", -1))
	var target := int(tr["target"])
	if at == target:
		delivered += 1
		var gain := 110
		total_score += gain
		score = total_score
		play_sfx("coin", 1.05)
		burst(_station_pos(at), STATION_COLORS[at], 20, 280.0)
		floater(_station_pos(at) + Vector2(-40.0 * S, -70.0 * S), "+" + str(gain), STATION_COLORS[at])
	else:
		strikes += 1
		play_sfx("hit", 0.8)
		add_shake(7.0)
		var msg: String = "Wrong station! That train wanted " + str(STATION_NAMES[target])
		floater(_station_pos(maxi(at, 0)) + Vector2(-60.0 * S, -70.0 * S), "WRONG!", Color("#ff4757"))
		set_hint(msg + "  Strikes: " + str(strikes) + "/3")
		if strikes >= 3:
			finished = true
			finish_game(false, msg + ". Delivered " + str(delivered) + " of " + str(quota) + " before the line was closed for retraining.", "Line Closed")

func _flip(j: int) -> void:
	if finished:
		return
	if j == 0:
		switch_up = not switch_up
	else:
		switch_down = not switch_down
	flash_j = j
	flash_t = 0.4
	play_sfx("click", 0.8)
	burst((_j1() if j == 0 else _j2()) + Vector2(0, 44.0 * S), col("accent"), 8, 160.0)

func game_press(pos: Vector2) -> void:
	if pos.distance_to(_j1() + Vector2(0, 52.0 * S)) < 85.0 * S or pos.distance_to(_j1()) < 70.0 * S:
		_flip(0)
	elif pos.distance_to(_j2() + Vector2(0, 52.0 * S)) < 85.0 * S or pos.distance_to(_j2()) < 70.0 * S:
		_flip(1)

func game_button(id: String) -> bool:
	if id == "j1":
		_flip(0)
		return true
	if id == "j2":
		_flip(1)
		return true
	return false

func game_key(keycode: int, pressed: bool) -> void:
	if not pressed:
		return
	if keycode == KEY_1:
		_flip(0)
	elif keycode == KEY_2:
		_flip(1)

# ---------- drawing ----------
func _draw_track(pts: Array, active: bool) -> void:
	var ink := Color("#8a6a48") if active else Color(0.45, 0.36, 0.26, 0.55)
	var rail := Color("#e8eef2") if active else Color(1, 1, 1, 0.30)
	for i in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var dir := (b - a).normalized()
		var perp := Vector2(-dir.y, dir.x)
		# sleepers
		var n := maxi(1, int(a.distance_to(b) / (30.0 * S)))
		for k in n + 1:
			var c := a.lerp(b, float(k) / float(n))
			draw_line(c - perp * 17.0 * S, c + perp * 17.0 * S, ink, 7.0 * S)
		draw_line(a - perp * 10.0 * S, b - perp * 10.0 * S, rail, 4.0 * S)
		draw_line(a + perp * 10.0 * S, b + perp * 10.0 * S, rail, 4.0 * S)

func _draw_loco(c: Vector2, ang: float, r: float, body: Color) -> void:
	draw_set_transform(c, ang, Vector2.ONE)
	rr(Rect2(-r * 0.85, -r * 0.42, r * 1.55, r * 0.84), body, r * 0.22)
	rr(Rect2(-r * 0.85, -r * 0.42, r * 0.55, r * 0.84), body.darkened(0.18), r * 0.2)
	rr(Rect2(-r * 0.72, -r * 0.30, r * 0.34, r * 0.60), Color("#bdeaff"), r * 0.1)
	rr(Rect2(r * 0.28, -r * 0.62, r * 0.30, r * 0.30), Color("#3a3a44"), r * 0.08)
	draw_circle(Vector2(r * 0.78, 0), r * 0.16, Color("#fff3b0"))
	for wx in [-0.55, 0.0, 0.55]:
		draw_circle(Vector2(wx * r, r * 0.48), r * 0.17, Color("#2b2b33"))
		draw_circle(Vector2(wx * r, r * 0.48), r * 0.07, Color("#cfd8dc"))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _draw_wagon(c: Vector2, ang: float, r: float, body: Color) -> void:
	draw_set_transform(c, ang, Vector2.ONE)
	rr(Rect2(-r * 0.8, -r * 0.40, r * 1.6, r * 0.80), body.lightened(0.12), r * 0.18)
	for i in 3:
		rr(Rect2(-r * 0.62 + i * r * 0.48, -r * 0.24, r * 0.34, r * 0.48), Color("#eaf6ff"), r * 0.08)
	for wx in [-0.5, 0.5]:
		draw_circle(Vector2(wx * r, r * 0.46), r * 0.16, Color("#2b2b33"))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _trail_point(trail: Array, dist: float) -> Vector2:
	var acc := 0.0
	for i in range(trail.size() - 1):
		var a: Vector2 = trail[i]
		var b: Vector2 = trail[i + 1]
		var seg := a.distance_to(b)
		if acc + seg >= dist:
			return a.lerp(b, (dist - acc) / maxf(1.0, seg))
		acc += seg
	return trail[trail.size() - 1] if not trail.is_empty() else Vector2.ZERO

func _draw_lever(c: Vector2, flipped: bool, label: String, flash: bool) -> void:
	var base := c + Vector2(0, 52.0 * S)
	draw_circle(base, 40.0 * S, Color(col("panel"), 0.95))
	draw_arc(base, 40.0 * S, 0, TAU, 32, col("accent") if flash else Color(1, 1, 1, 0.5), 4.0 * S)
	var tip := base + Vector2((26.0 if flipped else -26.0), -34.0) * S
	draw_line(base, tip, Color("#e8eef2"), 8.0 * S)
	draw_circle(tip, 15.0 * S, Color("#ff4757") if flipped else Color("#2ee66b"))
	text_center(label, base + Vector2(0, 62.0 * S), 23.0 * S, Color.WHITE, 220.0 * S)

func game_draw() -> void:
	# hills + trees
	for i in 4:
		draw_circle(Vector2(W * (0.12 + i * 0.27), H * 0.94), (170.0 + (i % 2) * 60.0) * S, Color(0, 0, 0, 0.10))
	for i in 9:
		var tx := W * (0.05 + i * 0.115)
		var ty := (118.0 + float(i % 3) * 26.0) * S
		draw_rect(Rect2(tx - 4.0 * S, ty, 8.0 * S, 26.0 * S), Color("#6b4f35"))
		draw_circle(Vector2(tx, ty - 14.0 * S), 24.0 * S, Color("#2e7d4f"))
		draw_circle(Vector2(tx - 16.0 * S, ty - 2.0 * S), 16.0 * S, Color("#35965f"))
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	var y := top_y() + 92.0 * S
	chip(Rect2(margin(), y - 27.0 * S, 292.0 * S, 54.0 * S), "DELIVERED " + str(delivered) + "/" + str(quota), 26.0)
	for i in 3:
		var c := Vector2(W - margin() - 150.0 * S + i * 52.0 * S, y)
		draw_circle(c, 20.0 * S, Color("#ff4757") if i < 3 - strikes else Color(1, 1, 1, 0.22))
		text_center("!", c, 28.0 * S, Color.WHITE, 40.0 * S)
	# tracks: inactive branches first, then active route highlights
	var entry := _pt(-0.05, 0.52)
	var up_leg := [_j1(), _pt(0.44, 0.34), _pt(0.62, 0.18), _station_pos(0) + Vector2(60.0 * S, 0)]
	var mid_leg := [_j2(), _station_pos(1) + Vector2(60.0 * S, 0)]
	var down_leg := [_j2(), _pt(0.72, 0.74), _pt(0.82, 0.88), _station_pos(2) + Vector2(60.0 * S, 0)]
	_draw_track(up_leg, switch_up)
	_draw_track(mid_leg, not switch_down)
	_draw_track(down_leg, switch_down)
	_draw_track([entry, _j1()], true)
	_draw_track([_j1(), _j2()], not switch_up)
	# stations
	for i in 3:
		var sp := _station_pos(i)
		var rect := Rect2(sp + Vector2(-58, -86) * S, Vector2(150, 74) * S)
		rr(rect, Color("#f4f1e8"), 10.0 * S, STATION_COLORS[i], 4)
		draw_colored_polygon(PackedVector2Array([rect.position + Vector2(-10, 4) * S, rect.position + Vector2(rect.size.x + 10.0 * S, 4.0 * S), rect.position + Vector2(rect.size.x / 2.0, -40.0 * S)]), STATION_COLORS[i])
		rr(Rect2(sp + Vector2(-16, -52) * S, Vector2(34, 40) * S), Color("#6b4f35"), 5.0 * S)
		chip(Rect2(sp + Vector2(-88, 30) * S, Vector2(176, 44) * S), STATION_NAMES[i], 22.0)
		draw_circle(sp + Vector2(-78, -52) * S, 17.0 * S, STATION_COLORS[i])
	# entry sign
	chip(Rect2(14.0 * S, _pt(0, 0.52).y - 84.0 * S, 170.0 * S, 46.0 * S), "TRAINS IN →", 23.0)
	# trains (wagons behind loco along trail)
	for tr in trains:
		var p: Vector2 = tr["p"]
		var trail: Array = tr["trail"]
		var body: Color = STATION_COLORS[int(tr["target"])]
		for w in range(2, 0, -1):
			var wp := _trail_point(trail, float(w) * 92.0 * S)
			var ahead := _trail_point(trail, float(w) * 92.0 * S - 30.0 * S)
			_draw_wagon(wp, (ahead - wp).angle(), 40.0 * S, body)
		var dir: Vector2 = tr.get("dir", Vector2.RIGHT)
		_draw_loco(p, dir.angle(), 46.0 * S, body)
		# destination bubble
		var bc := p + Vector2(0, -72.0 * S)
		draw_circle(bc, 24.0 * S, Color.WHITE)
		draw_colored_polygon(PackedVector2Array([bc + Vector2(-9, 18) * S, bc + Vector2(9, 18) * S, bc + Vector2(0, 34) * S]), Color.WHITE)
		draw_circle(bc, 15.0 * S, body)
	# junction levers (real buttons underneath for reliable taps)
	add_button("j1", Rect2(_j1() + Vector2(-46, 6) * S, Vector2(92, 92) * S), "", Color(col("panel"), 0.85))
	add_button("j2", Rect2(_j2() + Vector2(-46, 6) * S, Vector2(92, 92) * S), "", Color(col("panel"), 0.85))
	_draw_lever(_j1(), switch_up, "J1: " + ("UP ↑" if switch_up else "STRAIGHT →"), flash_j == 0 and flash_t > 0.0)
	_draw_lever(_j2(), switch_down, "J2: " + ("DOWN ↓" if switch_down else "STRAIGHT →"), flash_j == 1 and flash_t > 0.0)
