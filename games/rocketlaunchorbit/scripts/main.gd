extends "res://scripts/framework.gd"
# Rocket Launch Orbit — timed launch, gravity-turn steering, stage taps, orbit insertion burn.

var phase: int = 0 # 0 pad, 1 ascent, 2 orbit burn, 3 done
var alt: float = 0.0 # km
var vy: float = 0.0 # km/s up
var vx: float = 0.0 # km/s horizontal (orbital speed)
var angle: float = 0.0 # radians from vertical, + tilts right
var fuel: float = 100.0
var launch_t: float = 0.0
var stage_idx: int = 0 # next stage event
var stage_prompt: float = -1.0 # countdown while prompt open
var stage_quality: float = 0.0
var falling: Array = [] # {p,v,rot,kind}
var burning: bool = false
var held: Dictionary = {}
var keys_held: Dictionary = {}
var shake_rocket: float = 0.0
var deployed: bool = false

const STAGE_ALTS := [0.38, 0.74] # fraction of target altitude

func config() -> Dictionary:
	return {
		"title": "Rocket Launch Orbit",
		"tagline": "Thread the gravity turn and park the satellite in orbit!",
		"howto": "Tap LAUNCH when the needle crosses the green window.\n\nDuring ascent, steer with ◀ ▶ (or arrow keys) to follow the moving gravity-turn target arrow. When STAGE flashes, tap it while the bar is in the green.\n\nAt target altitude, hold BURN to build orbital speed, then release and tap INSERT inside the green speed band. Overshoot and you escape; undershoot and you fall back!",
		"seed": 6904, "sfx_base": 220.0,
		"music_notes": [196.0, 246.9, 293.7, 392.0, 493.9, 392.0],
		"palette": {"bg_top": Color("#060b26"), "bg_bottom": Color("#1c3a6e"), "accent": Color("#ff7847"), "accent2": Color("#ffd60a"), "panel": Color("#101d3d")},
	}

func target_alt() -> float:
	return 190.0 + level * 65.0

func target_speed() -> float:
	return 7.4 + minf(level, 6) * 0.18

func speed_band() -> float:
	return maxf(0.34, 0.62 - level * 0.045)

func target_angle() -> float:
	# gravity turn: vertical at liftoff, near-horizontal by orbit
	return lerpf(0.04, 1.32, clampf(alt / target_alt(), 0.0, 1.0))

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#0d1f45"))
	draw_arc(c + Vector2(0, r * 1.55), r * 1.45, PI * 1.15, PI * 1.85, 40, Color("#2a9d8f"), r * 0.30)
	draw_arc(c, r * 0.92, -2.6, -0.5, 32, Color(col("accent2"), 0.8), r * 0.045)
	_draw_rocket(c + Vector2(-r * 0.1, -r * 0.18), r * 0.52, 0.35, true)
	# satellite
	var sat := c + Vector2(r * 0.72, -r * 0.66)
	rr(Rect2(sat + Vector2(-r * 0.16, -r * 0.16), Vector2(r * 0.32, r * 0.32)), Color("#ffd60a"), r * 0.05)
	rr(Rect2(sat + Vector2(-r * 0.62, -r * 0.11), Vector2(r * 0.4, r * 0.22)), Color("#2a7fff"), r * 0.04)
	rr(Rect2(sat + Vector2(r * 0.22, -r * 0.11), Vector2(r * 0.4, r * 0.22)), Color("#2a7fff"), r * 0.04)

func _draw_rocket(c: Vector2, s: float, ang: float, flame: bool) -> void:
	draw_set_transform(c, ang, Vector2.ONE)
	if flame:
		var fl := s * (0.85 + 0.3 * sin(time * 31.0))
		draw_colored_polygon(PackedVector2Array([Vector2(-s * 0.26, s * 0.95), Vector2(s * 0.26, s * 0.95), Vector2(0, s * 0.95 + fl)]), Color(1.0, 0.5, 0.12, 0.95))
		draw_colored_polygon(PackedVector2Array([Vector2(-s * 0.15, s * 0.95), Vector2(s * 0.15, s * 0.95), Vector2(0, s * 0.95 + fl * 0.62)]), Color(1.0, 0.85, 0.3, 0.95))
	# fins
	for sx in [-1.0, 1.0]:
		draw_colored_polygon(PackedVector2Array([Vector2(sx * s * 0.30, s * 0.45), Vector2(sx * s * 0.72, s * 1.0), Vector2(sx * s * 0.30, s * 1.0)]), Color("#e63946"))
	# body
	rr(Rect2(Vector2(-s * 0.32, -s * 0.55), Vector2(s * 0.64, s * 1.5)), Color("#f4f7fa"), s * 0.30, Color(0, 0, 0, 0.3), 2)
	draw_colored_polygon(PackedVector2Array([Vector2(-s * 0.32, -s * 0.5), Vector2(0, -s * 1.25), Vector2(s * 0.32, -s * 0.5)]), Color("#ff7847"))
	rr(Rect2(Vector2(-s * 0.32, s * 0.28), Vector2(s * 0.64, s * 0.18)), Color("#2a7fff"), s * 0.06)
	draw_circle(Vector2(0, -s * 0.18), s * 0.17, Color("#16324a"))
	draw_circle(Vector2(0, -s * 0.18), s * 0.12, Color("#aee6ff"))
	rr(Rect2(Vector2(-s * 0.32, s * 0.78), Vector2(s * 0.64, s * 0.17)), Color("#37474f"), s * 0.05)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func game_start() -> void:
	phase = 0
	alt = 0.0
	vy = 0.0
	vx = 0.0
	angle = 0.0
	fuel = 100.0
	launch_t = 0.0
	stage_idx = 0
	stage_prompt = -1.0
	falling.clear()
	burning = false
	deployed = false
	held.clear()
	keys_held.clear()
	set_hint("Tap LAUNCH in the green window!")

func _launch() -> void:
	if phase != 0:
		return
	var needle := sin(launch_t * 2.1)
	var quality := 1.0 - absf(needle)
	var pts := int(quality * 300.0)
	add_score(pts)
	phase = 1
	play_sfx("explode", 0.8)
	add_shake(9.0)
	burst(rocket_pos() + Vector2(0, 90) * S, Color(1, 0.75, 0.4), 30, 340.0)
	floater(Vector2(W * 0.5, H * 0.36), ("PERFECT LAUNCH +" if quality > 0.8 else "LIFTOFF +") + str(pts), col("accent2"))
	set_hint("Steer to follow the target arrow!")

func _stage_tap() -> void:
	if stage_prompt < 0.0:
		return
	# prompt counts 2.2 -> 0; green zone is the middle
	var t := 1.0 - stage_prompt / 2.2
	var quality := clampf(1.0 - absf(t - 0.5) * 2.4, 0.0, 1.0)
	_separate(quality)

func _separate(quality: float) -> void:
	stage_prompt = -1.0
	stage_idx += 1
	var pts := int(quality * 260.0)
	add_score(pts)
	fuel = minf(100.0, fuel + quality * 7.0)
	play_sfx("pop", 0.8)
	add_shake(5.0)
	falling.append({"p": rocket_pos() + Vector2(-30, 80) * S, "v": Vector2(-70, 130) * S, "rot": angle, "kind": "stage"})
	floater(Vector2(W * 0.5, H * 0.34), ("CLEAN SEPARATION +" if quality > 0.65 else "STAGE AWAY +") + str(pts), col("accent2"))

func _insert() -> void:
	if phase != 2:
		return
	var err := vx - target_speed()
	if absf(err) <= speed_band():
		deployed = true
		var pts := 500 + int((1.0 - absf(err) / speed_band()) * 500.0) + int(fuel) * 3
		add_score(pts)
		phase = 3
		finish_game(true, "Satellite parked in a " + str(int(target_alt())) + " km orbit at " + str(snappedf(vx, 0.01)) + " km/s!")
	elif err > 0.0:
		phase = 3
		play_sfx("explode", 0.9)
		finish_game(false, "Too fast — the satellite escaped into deep space!")
	else:
		phase = 3
		play_sfx("explode", 0.9)
		finish_game(false, "Too slow — the satellite fell back and burned up!")

func game_button(id: String) -> bool:
	match id:
		"launch":
			_launch()
			return true
		"stage":
			_stage_tap()
			return true
		"insert":
			_insert()
			return true
	return false

func rocket_pos() -> Vector2:
	if phase == 0:
		return Vector2(W * 0.5, H * 0.66)
	return Vector2(W * 0.5 + sin(angle) * 40.0 * S, H * 0.46)

func game_update(delta: float) -> void:
	for f in falling:
		f["p"] = Vector2(f["p"]) + Vector2(f["v"]) * delta
		f["v"] = Vector2(f["v"]) + Vector2(0, 190.0 * S) * delta
		f["rot"] = float(f["rot"]) + delta * 1.4
	falling = falling.filter(func(f): return Vector2(f["p"]).y < H + 160.0 * S)
	if phase == 0:
		launch_t += delta
		return
	if phase == 3:
		return
	# steering
	var steer := 0.0
	if held.get("left", false) or keys_held.get(KEY_LEFT, false) or keys_held.get(KEY_A, false):
		steer -= 1.0
	if held.get("right", false) or keys_held.get(KEY_RIGHT, false) or keys_held.get(KEY_D, false):
		steer += 1.0
	angle = clampf(angle + steer * 0.85 * delta, -0.25, 1.62)
	shake_rocket = maxf(0.0, shake_rocket - delta)
	if phase == 1:
		# thrust along the rocket axis; gravity + drag fight it
		var thrust := 0.62 if fuel > 0.0 else 0.0
		fuel = maxf(0.0, fuel - delta * 2.55)
		vy += (thrust * cos(angle) - 0.30 - vy * 0.012) * delta * 3.2
		vx += thrust * sin(angle) * delta * 1.55
		vy = clampf(vy, -2.0, 13.0)
		alt += vy * delta * 2.6
		# steering accuracy drip-feeds score
		if absf(angle - target_angle()) < 0.16 and int(time * 2.0) != int((time - delta) * 2.0):
			add_score(6)
		# stage events
		if stage_idx < STAGE_ALTS.size() and stage_prompt < 0.0 and alt >= target_alt() * float(STAGE_ALTS[stage_idx]):
			stage_prompt = 2.2
			play_sfx("coin", 0.8)
			set_hint("Tap STAGE in the green!")
		if stage_prompt >= 0.0:
			stage_prompt -= delta
			if stage_prompt < 0.0:
				_separate(0.15)
				floater(Vector2(W * 0.5, H * 0.34), "LATE SEPARATION!", Color("#ff8a8a"))
		if alt >= target_alt():
			alt = target_alt()
			phase = 2
			angle = maxf(angle, 1.25)
			play_sfx("match")
			floater(Vector2(W * 0.5, H * 0.34), "TARGET ALTITUDE!", col("accent2"))
			set_hint("Hold BURN to " + str(snappedf(target_speed(), 0.1)) + " km/s, then INSERT!")
		elif fuel <= 0.0 and vy < 0.4:
			phase = 3
			play_sfx("explode")
			add_shake(14.0)
			finish_game(false, "Out of fuel at " + str(int(alt)) + " km — the rocket fell back!")
	elif phase == 2:
		burning = (held.get("burn", false) or keys_held.get(KEY_SPACE, false)) and fuel > 0.0
		if burning:
			fuel = maxf(0.0, fuel - delta * 4.6)
			vx += delta * 0.62
			if rng.randf() < delta * 22.0:
				burst(rocket_pos() + Vector2(-86, 26) * S, Color(1, 0.7, 0.35), 2, 170.0)
		# gentle orbital decay if far too slow for too long
		if vx < target_speed() - 2.6:
			alt -= delta * 3.2
		if vx > target_speed() + speed_band() + 0.85:
			phase = 3
			finish_game(false, "Overshot escape velocity — satellite lost to deep space!")
		elif fuel <= 0.0 and vx < target_speed() - speed_band():
			phase = 3
			finish_game(false, "Fuel exhausted below orbital speed — it fell back!")
		elif alt < target_alt() * 0.72:
			phase = 3
			finish_game(false, "The orbit decayed and the satellite burned up!")

func _zone_rects() -> Dictionary:
	var by := bottom_y() - 238.0 * S
	return {
		"left": Rect2(margin(), by, 104.0 * S, 104.0 * S),
		"right": Rect2(margin() + 118.0 * S, by, 104.0 * S, 104.0 * S),
		"burn": Rect2(W - margin() - 150.0 * S, by, 150.0 * S, 104.0 * S),
	}

func game_press(p: Vector2) -> void:
	for id in _zone_rects():
		if Rect2(_zone_rects()[id]).has_point(p):
			held[id] = true

func game_drag(p: Vector2, _rel: Vector2) -> void:
	for id in _zone_rects():
		held[id] = Rect2(_zone_rects()[id]).has_point(p)

func game_release(_p: Vector2) -> void:
	held.clear()

func game_key(k: int, pressed: bool) -> void:
	keys_held[k] = pressed
	if not pressed:
		return
	if k == KEY_SPACE:
		if phase == 0:
			_launch()
		elif stage_prompt >= 0.0:
			_stage_tap()
		elif phase == 2:
			_insert()

func setup_demo() -> void:
	score = 640
	phase = 1
	alt = target_alt() * 0.52
	vy = 7.8
	vx = 3.4
	angle = 0.72
	fuel = 63.0
	stage_idx = 1
	stage_prompt = 1.25
	falling = [{"p": Vector2(W * 0.34, H * 0.68), "v": Vector2(-40, 90) * S, "rot": 0.7, "kind": "stage"}]

func _gauge(rect: Rect2, label: String, value: float, vmax: float, band_lo: float, band_hi: float, fmt: String) -> void:
	rr(rect, Color(0, 0, 0, 0.42), 14.0 * S, Color(1, 1, 1, 0.3), 1)
	var inner := Rect2(rect.position + Vector2(8, 30) * S, Vector2(rect.size.x - 16.0 * S, 18.0 * S))
	rr(inner, Color(1, 1, 1, 0.14), 9.0 * S)
	if band_hi > band_lo:
		var bx := inner.position.x + inner.size.x * clampf(band_lo / vmax, 0.0, 1.0)
		var bw := inner.size.x * clampf((band_hi - band_lo) / vmax, 0.0, 1.0)
		rr(Rect2(bx, inner.position.y, bw, inner.size.y), Color(0.18, 0.9, 0.4, 0.75), 8.0 * S)
	var fw := inner.size.x * clampf(value / vmax, 0.0, 1.0)
	rr(Rect2(inner.position, Vector2(maxf(fw, 6.0 * S), inner.size.y)), col("accent2"), 9.0 * S)
	text_left(label, rect.position + Vector2(14, 20) * S, 23.0 * S, Color.WHITE)
	text_right(fmt, Vector2(rect.end.x - 14.0 * S, rect.position.y + 20.0 * S), 23.0 * S, col("accent2"))

func game_draw() -> void:
	var rp := rocket_pos()
	# Earth: big arc that shrinks/flattens with altitude
	var alt_frac := clampf(alt / target_alt(), 0.0, 1.15)
	var earth_r := lerpf(W * 1.5, W * 0.92, alt_frac)
	var earth_c := Vector2(W * 0.5, H * 0.66 + earth_r - lerpf(60.0, 210.0, alt_frac) * S)
	draw_circle(earth_c, earth_r, Color("#1d6fb8"))
	draw_circle(earth_c, earth_r, Color(0.4, 0.8, 1.0, 0.18))
	# continents + clouds on the limb
	var erng := RandomNumberGenerator.new()
	erng.seed = 4242
	for i in 14:
		var a := -PI / 2.0 + erng.randf_range(-0.62, 0.62)
		var d := earth_r * erng.randf_range(0.86, 0.995)
		var p := earth_c + Vector2(cos(a), sin(a)) * d
		draw_circle(p, erng.randf_range(16.0, 44.0) * S, Color("#2a9d5f", 0.85) if i % 3 != 0 else Color(1, 1, 1, 0.75))
	draw_arc(earth_c, earth_r, PI * 1.08, PI * 1.92, 64, Color(0.55, 0.85, 1.0, 0.9), 6.0 * S)
	# target orbit ring
	var orbit_r := earth_r + lerpf(46.0, 118.0, alt_frac) * S
	var ring_col := Color(0.2, 0.95, 0.45, 0.9) if phase >= 2 else Color(col("accent2"), 0.55)
	var dash := 0.0
	while dash < 1.0:
		draw_arc(earth_c, orbit_r, PI * (1.12 + dash * 0.76), PI * (1.12 + dash * 0.76 + 0.035), 8, ring_col, 5.0 * S)
		dash += 0.07
	text_center("TARGET ORBIT " + str(int(target_alt())) + " km", Vector2(W * 0.5, earth_c.y - orbit_r - 24.0 * S), 24.0 * S, ring_col, 420.0 * S)
	# launch pad + tower
	if phase == 0:
		var gy := H * 0.80
		draw_rect(Rect2(0, gy, W, H - gy), Color("#2e4a3a"))
		rr(Rect2(W * 0.5 - 110.0 * S, gy - 16.0 * S, 220.0 * S, 18.0 * S), Color("#546e7a"), 6.0 * S)
		var tx := W * 0.5 - 118.0 * S
		draw_line(Vector2(tx, gy), Vector2(tx, gy - 300.0 * S), Color("#90a4ae"), 10.0 * S)
		for i in 6:
			draw_line(Vector2(tx, gy - i * 52.0 * S), Vector2(tx + 44.0 * S, gy - i * 52.0 * S - 26.0 * S), Color("#78909c"), 5.0 * S)
		draw_line(Vector2(tx, gy - 268.0 * S), Vector2(W * 0.5 - 26.0 * S, gy - 268.0 * S), Color("#90a4ae"), 7.0 * S)
		draw_circle(Vector2(tx, gy - 316.0 * S), 9.0 * S, Color("#ff3b30", 0.5 + 0.5 * sin(time * 4.0)))
		for i in 7:
			var fx := W * 0.12 + i * W * 0.13
			draw_colored_polygon(PackedVector2Array([Vector2(fx, gy), Vector2(fx + 26.0 * S, gy), Vector2(fx + 13.0 * S, gy - 54.0 * S)]), Color("#1e5c3a"))
	# falling stages
	for f in falling:
		_draw_rocket(Vector2(f["p"]), 34.0 * S, float(f["rot"]), false)
	# target-angle arrow during ascent
	if phase == 1:
		var ta := target_angle()
		var dirv := Vector2(sin(ta), -cos(ta))
		var tip := rp + dirv * 168.0 * S
		draw_line(rp + dirv * 108.0 * S, tip, Color(0.2, 0.95, 0.45, 0.9), 7.0 * S)
		draw_colored_polygon(PackedVector2Array([tip + dirv * 26.0 * S, tip + Vector2(dirv.y, -dirv.x) * 15.0 * S, tip - Vector2(dirv.y, -dirv.x) * 15.0 * S]), Color(0.2, 0.95, 0.45))
		text_center("TARGET", tip + Vector2(0, -30) * S, 22.0 * S, Color(0.2, 0.95, 0.45), 140.0 * S)
	# rocket (+ deployed satellite)
	var jitter := Vector2(rng.randf_range(-2.0, 2.0), rng.randf_range(-2.0, 2.0)) * S if phase == 1 else Vector2.ZERO
	_draw_rocket(rp + jitter, 62.0 * S, angle, phase == 1 or (phase == 2 and burning))
	if deployed or phase == 2:
		var sat := rp + Vector2(120, -64) * S + Vector2(0, sin(time * 2.0) * 6.0 * S)
		rr(Rect2(sat + Vector2(-18, -18) * S, Vector2(36, 36) * S), Color("#ffd60a"), 6.0 * S)
		rr(Rect2(sat + Vector2(-78, -13) * S, Vector2(52, 26) * S), Color("#2a7fff"), 5.0 * S)
		rr(Rect2(sat + Vector2(26, -13) * S, Vector2(52, 26) * S), Color("#2a7fff"), 5.0 * S)
		draw_arc(sat, 34.0 * S, -0.6, 0.6, 16, Color(col("accent2"), 0.7), 4.0 * S)
	# HUD
	hud("SCORE  " + str(score), "LEVEL " + str(level))
	var gw := W - 2.0 * margin()
	_gauge(Rect2(margin(), top_y() + 66.0 * S, gw, 62.0 * S), "ALTITUDE", alt, target_alt() * 1.12, target_alt() * 0.97, target_alt() * 1.03, str(int(alt)) + " / " + str(int(target_alt())) + " km")
	_gauge(Rect2(margin(), top_y() + 138.0 * S, gw, 62.0 * S), "ORBITAL SPEED", vx, target_speed() + 2.2, target_speed() - speed_band(), target_speed() + speed_band(), str(snappedf(vx, 0.01)) + " / " + str(snappedf(target_speed(), 0.1)) + " km/s")
	var fb := Rect2(margin(), top_y() + 210.0 * S, gw, 30.0 * S)
	rr(fb, Color(0, 0, 0, 0.42), 15.0 * S)
	var fc := col("accent") if fuel > 26.0 else Color("#ff4757")
	rr(Rect2(fb.position + Vector2(3, 3) * S, Vector2((fb.size.x - 6.0 * S) * fuel / 100.0, fb.size.y - 6.0 * S)), fc, 12.0 * S)
	text_center("FUEL " + str(int(fuel)) + "%", fb.get_center(), 22.0 * S, Color.WHITE, fb.size.x)
	# phase controls
	var by := bottom_y() - 238.0 * S
	if phase == 0:
		# launch window needle
		var bar := Rect2(W * 0.5 - 230.0 * S, by - 118.0 * S, 460.0 * S, 40.0 * S)
		rr(bar, Color(0, 0, 0, 0.45), 16.0 * S, Color(1, 1, 1, 0.35), 2)
		rr(Rect2(bar.get_center().x - 46.0 * S, bar.position.y + 4.0 * S, 92.0 * S, bar.size.y - 8.0 * S), Color(0.18, 0.9, 0.4, 0.8), 12.0 * S)
		var nx := bar.get_center().x + sin(launch_t * 2.1) * (bar.size.x * 0.46)
		draw_line(Vector2(nx, bar.position.y - 8.0 * S), Vector2(nx, bar.end.y + 8.0 * S), Color.WHITE, 6.0 * S)
		text_center("LAUNCH WINDOW", Vector2(W * 0.5, bar.position.y - 28.0 * S), 24.0 * S, Color.WHITE, 320.0 * S)
		add_button("launch", Rect2(W * 0.5 - 170.0 * S, by, 340.0 * S, 104.0 * S), "LAUNCH", col("accent"), Color.WHITE, 40.0)
	else:
		var zones := _zone_rects()
		var labels := {"left": "◀", "right": "▶", "burn": "BURN"}
		for id in zones:
			if id == "burn" and phase != 2:
				continue
			var r: Rect2 = zones[id]
			var on: bool = held.get(id, false)
			rr(r, Color(col("accent"), 0.95) if on else Color(0, 0, 0, 0.42), 24.0 * S, Color(1, 1, 1, 0.5), 2)
			text_center(str(labels[id]), r.get_center(), (42.0 if id != "burn" else 30.0) * S, Color.WHITE, r.size.x)
		if stage_prompt >= 0.0:
			var t := 1.0 - stage_prompt / 2.2
			var bar := Rect2(W * 0.5 - 210.0 * S, by - 104.0 * S, 420.0 * S, 36.0 * S)
			rr(bar, Color(0, 0, 0, 0.5), 14.0 * S, Color(1, 1, 1, 0.4), 2)
			rr(Rect2(bar.position.x + bar.size.x * 0.34, bar.position.y + 4.0 * S, bar.size.x * 0.32, bar.size.y - 8.0 * S), Color(0.18, 0.9, 0.4, 0.85), 10.0 * S)
			var mx := bar.position.x + bar.size.x * t
			draw_line(Vector2(mx, bar.position.y - 7.0 * S), Vector2(mx, bar.end.y + 7.0 * S), Color.WHITE, 6.0 * S)
			add_button("stage", Rect2(W * 0.5 - 150.0 * S, by, 300.0 * S, 104.0 * S), "STAGE!", col("accent2"), Color("#263238"), 38.0)
		elif phase == 2:
			var in_band := absf(vx - target_speed()) <= speed_band()
			add_button("insert", Rect2(W * 0.5 - 150.0 * S, by, 300.0 * S, 104.0 * S), "INSERT ORBIT", Color(0.16, 0.78, 0.36) if in_band else Color(0, 0, 0, 0.45), Color.WHITE, 32.0)
