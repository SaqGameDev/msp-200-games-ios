extends "res://scripts/framework.gd"
# Weightlifting Hero — rhythm-tap lift, then balance-needle overhead hold. 3 attempts.

var weight_kg: int = 80
var attempts_left: int = 3
var phase: String = "lift" # lift, hold, result
var phase_t: float = 0.0
var lift_prog: float = 0.0
var strain: float = 0.0
var marker_phase: float = 0.0
var perfects: int = 0
var balance: float = 0.0 # -1 .. 1
var balance_vel: float = 0.0
var hold_time: float = 0.0
var hold_need: float = 3.2
var crowd_cheer: float = 0.0
var msg: String = ""
var msg_t: float = 0.0
var won_lift: bool = false
var keys_held: Dictionary = {}

func config() -> Dictionary:
	return {
		"title": "Weightlifting Hero",
		"tagline": "Tap the cadence, hoist the bar, hold it steady!",
		"howto": "Phase 1 — THE LIFT: a marker sweeps the cadence bar. Tap LIFT (tap the screen, or SPACE) when it crosses the green zone to heave the barbell higher. Dead-centre taps are PERFECT and lift extra. Misses add strain — fill the strain bar and the lift fails.\n\nPhase 2 — THE HOLD: the bar is overhead and wobbling! Tap the left and right sides (or arrow keys) to nudge the balance needle and keep it in the green centre until the hold timer fills. Let it slam to either edge and the bar crashes down.\n\nYou get 3 attempts. The weight rises every level, the cadence quickens and the bar wobbles harder. The crowd is watching — be the hero!",
		"seed": 11535, "sfx_base": 262.0,
		"music_notes": [261.6, 329.6, 392.0, 523.3, 392.0, 329.6],
		"palette": {"bg_top": Color("#1a2340"), "bg_bottom": Color("#2c3e70"), "accent": Color("#ffd60a"), "accent2": Color("#ff6b6b"), "panel": Color("#1e2a4a")},
		"over_demo": "The bar won this time — chalk up and lift again!",
	}

func platform_y() -> float:
	return H * 0.72

func game_start() -> void:
	weight_kg = 60 + level * 20
	attempts_left = 3
	perfects = 0
	_start_attempt()
	set_hint("Tap LIFT in the green zone to heave the bar!")

func _start_attempt() -> void:
	phase = "lift"
	lift_prog = 0.0
	strain = 0.0
	marker_phase = 0.0
	balance = 0.0
	balance_vel = 0.0
	hold_time = 0.0
	hold_need = 3.0 + level * 0.25
	msg = str(weight_kg) + " KG — ATTEMPT " + str(4 - attempts_left)
	msg_t = 1.3

func _marker() -> float:
	return 0.5 + 0.5 * sin(marker_phase)

func _green_half() -> float:
	return clampf(0.17 - level * 0.014, 0.09, 0.17)

func _tap_lift() -> void:
	if phase != "lift":
		return
	var err := absf(_marker() - 0.5)
	if err <= 0.045:
		perfects += 1
		lift_prog += 0.20
		add_score(60)
		floater(Vector2(W * 0.5, H * 0.30), "PERFECT +60", col("accent"))
		play_sfx("match")
		crowd_cheer = 1.0
		burst(Vector2(W * 0.5, _bar_y()), col("accent"), 14, 260.0)
	elif err <= _green_half():
		lift_prog += 0.13
		add_score(30)
		floater(Vector2(W * 0.5, H * 0.30), "HEAVE +30", Color.WHITE)
		play_sfx("pop", 0.9)
	else:
		strain += 0.34
		lift_prog = maxf(0.0, lift_prog - 0.05)
		floater(Vector2(W * 0.5, H * 0.30), "STRAIN!", Color("#ff8a8a"))
		play_sfx("hit", 0.7)
		add_shake(5.0)
	if lift_prog >= 1.0:
		lift_prog = 1.0
		phase = "hold"
		balance = rng.randf_range(-0.15, 0.15)
		balance_vel = rng.randf_range(-0.2, 0.2)
		msg = "HOLD IT STEADY!"
		msg_t = 1.3
		play_sfx("coin")
		crowd_cheer = 1.0
	elif strain >= 1.0:
		_fail_attempt("Too much strain — the bar slipped!")

func _nudge(dir: float) -> void:
	if phase != "hold":
		return
	balance_vel += dir * 0.85
	play_sfx("click", 1.1)

func _fail_attempt(why: String) -> void:
	attempts_left -= 1
	phase = "result"
	phase_t = 1.5
	won_lift = false
	msg = why
	msg_t = 1.5
	play_sfx("explode", 0.8)
	add_shake(11.0)
	burst(Vector2(W * 0.5, platform_y() - 30.0 * S), Color("#c9d6df"), 24, 360.0)

func _succeed() -> void:
	phase = "result"
	phase_t = 1.6
	won_lift = true
	var pts := weight_kg * 4 + perfects * 40 + attempts_left * 100
	add_score(pts)
	msg = "GOOD LIFT! +" + str(pts)
	msg_t = 1.6
	play_sfx("win")
	crowd_cheer = 1.6
	for i in 4:
		burst(Vector2(W * (0.25 + 0.17 * i), H * 0.28), [col("accent"), col("accent2"), Color("#7fe7dc")][i % 3], 18, 320.0)

func game_update(delta: float) -> void:
	msg_t = maxf(0.0, msg_t - delta)
	crowd_cheer = maxf(0.0, crowd_cheer - delta)
	if phase == "lift":
		marker_phase += delta * (3.1 + level * 0.42)
		strain = maxf(0.0, strain - delta * 0.045)
		lift_prog = maxf(0.0, lift_prog - delta * 0.012) # gravity creeps back
	elif phase == "hold":
		# wobble physics: unstable equilibrium + crowd-noise gusts
		var instability := 1.15 + level * 0.30
		balance_vel += balance * instability * delta
		balance_vel += rng.randf_range(-1.0, 1.0) * (0.55 + level * 0.10) * delta
		if keys_held.get(KEY_LEFT, false) or keys_held.get(KEY_A, false):
			balance_vel -= 2.6 * delta
		if keys_held.get(KEY_RIGHT, false) or keys_held.get(KEY_D, false):
			balance_vel += 2.6 * delta
		balance_vel *= exp(-1.1 * delta)
		balance += balance_vel * delta
		if absf(balance) <= 0.30:
			hold_time += delta
			if int(hold_time * 2.0) != int((hold_time - delta) * 2.0):
				add_score(15)
				play_sfx("pop", 1.25)
		if absf(balance) >= 1.0:
			_fail_attempt("It tipped over — bar down!")
		elif hold_time >= hold_need:
			_succeed()
	elif phase == "result":
		phase_t -= delta
		if phase_t <= 0.0:
			if won_lift:
				finish_game(true, str(weight_kg) + " kg held overhead with " + str(perfects) + " perfect heaves! Level " + str(level + 1) + " loads " + str(60 + (level + 1) * 20) + " kg on the bar.", "CHAMPION LIFT!")
			elif attempts_left <= 0:
				finish_game(false, "Three attempts gone at " + str(weight_kg) + " kg. Tap dead-centre for perfect heaves, then feather the balance needle in the green.")
			else:
				_start_attempt()

func _bar_y() -> float:
	# bar travels from platform (prog 0) to overhead (prog 1)
	return lerpf(platform_y() - 46.0 * S, H * 0.335, lift_prog)

func game_press(pos: Vector2) -> void:
	if phase == "lift":
		_tap_lift()
	elif phase == "hold":
		_nudge(-1.0 if pos.x < W * 0.5 else 1.0)

func game_button(id: String) -> bool:
	match id:
		"lift":
			_tap_lift()
			return true
		"left":
			_nudge(-1.0)
			return true
		"right":
			_nudge(1.0)
			return true
	return false

func game_key(k: int, pressed: bool) -> void:
	keys_held[k] = pressed
	if not pressed:
		return
	if k == KEY_SPACE or k == KEY_ENTER or k == KEY_UP or k == KEY_W:
		_tap_lift()
	elif k == KEY_LEFT or k == KEY_A:
		_nudge(-1.0)
	elif k == KEY_RIGHT or k == KEY_D:
		_nudge(1.0)

func setup_demo() -> void:
	score = 1150
	weight_kg = 60 + level * 20
	attempts_left = 2
	perfects = 3
	phase = "hold"
	lift_prog = 1.0
	strain = 0.25
	balance = 0.14
	balance_vel = 0.05
	hold_time = 1.7
	hold_need = 9.0 # stays mid-hold for the screenshot / smoke run
	crowd_cheer = 1.0
	msg = ""
	msg_t = 0.0

func _plates() -> int:
	return clampi(2 + (weight_kg - 60) / 20, 2, 6)

func _draw_barbell(cy: float, tilt: float) -> void:
	var cx := W * 0.5
	var half := W * 0.40
	var dir := Vector2(cos(tilt), sin(tilt))
	var a := Vector2(cx, cy) - dir * half
	var b := Vector2(cx, cy) + dir * half
	draw_line(a, b, Color("#8d93a3"), 13.0 * S)
	draw_line(a, b - Vector2(0, 4.0 * S), Color("#c9d6df"), 5.0 * S)
	var plate_cols := [Color("#e63946"), Color("#1d6fb8"), Color("#ffd60a"), Color("#2ee66b"), Color("#7b2d8b"), Color("#ff8a3d")]
	for side in [-1.0, 1.0]:
		for i in _plates():
			var px: float = cx + side * (half - 26.0 * S - float(i) * 30.0 * S)
			var py: float = cy + tan(tilt) * (px - cx)
			var pr := (64.0 - float(i) * 7.0) * S
			draw_circle(Vector2(px, py), pr, plate_cols[i % plate_cols.size()])
			draw_circle(Vector2(px, py), pr * 0.78, plate_cols[i % plate_cols.size()].darkened(0.18))
			draw_circle(Vector2(px, py), 13.0 * S, Color("#37474f"))
			draw_arc(Vector2(px, py), pr * 0.9, -2.2, -0.9, 14, Color(1, 1, 1, 0.45), 6.0 * S)
		var collar_x: float = cx + side * (half - 8.0 * S)
		draw_circle(Vector2(collar_x, cy + tan(tilt) * (collar_x - cx)), 17.0 * S, Color("#263238"))

func _draw_lifter() -> void:
	var base := platform_y()
	var cx := W * 0.5
	var crouch := (1.0 - lift_prog) * 34.0 * S if phase == "lift" else 0.0
	var hip := Vector2(cx, base - 128.0 * S + crouch)
	draw_circle(Vector2(cx, base + 10.0 * S), 58.0 * S, Color(0, 0, 0, 0.28))
	# legs, shoes
	draw_line(hip, Vector2(cx - 52.0 * S, base - 56.0 * S), Color("#f2c49b"), 24.0 * S)
	draw_line(Vector2(cx - 52.0 * S, base - 56.0 * S), Vector2(cx - 58.0 * S, base - 6.0 * S), Color("#f2c49b"), 21.0 * S)
	draw_line(hip, Vector2(cx + 52.0 * S, base - 56.0 * S), Color("#f2c49b"), 24.0 * S)
	draw_line(Vector2(cx + 52.0 * S, base - 56.0 * S), Vector2(cx + 58.0 * S, base - 6.0 * S), Color("#f2c49b"), 21.0 * S)
	rr(Rect2(cx - 84.0 * S, base - 20.0 * S, 54.0 * S, 19.0 * S), col("accent2"), 8.0 * S)
	rr(Rect2(cx + 30.0 * S, base - 20.0 * S, 54.0 * S, 19.0 * S), col("accent2"), 8.0 * S)
	# singlet + belt
	rr(Rect2(cx - 44.0 * S, hip.y - 108.0 * S, 88.0 * S, 122.0 * S), Color("#1d6fb8"), 24.0 * S)
	rr(Rect2(cx - 44.0 * S, hip.y - 34.0 * S, 88.0 * S, 24.0 * S), Color("#5a3a1a"), 9.0 * S)
	rr(Rect2(cx - 16.0 * S, hip.y - 32.0 * S, 32.0 * S, 20.0 * S), col("accent"), 6.0 * S)
	# head, straining face
	var head := Vector2(cx, hip.y - 148.0 * S)
	draw_circle(head, 33.0 * S, Color("#f2c49b"))
	draw_arc(head, 34.0 * S, PI, TAU, 20, Color("#22262e"), 17.0 * S)
	rr(Rect2(head + Vector2(-35, -20) * S, Vector2(70, 15) * S), col("accent2"), 7.0 * S)
	for ex in [-13.0, 13.0]:
		draw_line(head + Vector2(ex - 7.0, 2.0) * S, head + Vector2(ex + 7.0, 6.0) * S, Color("#263238"), 5.0 * S)
	draw_arc(head + Vector2(0, 22.0 * S), 11.0 * S, PI + 0.4, TAU - 0.4, 10, Color("#8a5a3a"), 5.0 * S)
	# arms to the bar
	var by := _bar_y()
	var tilt := balance * 0.16 if phase == "hold" else 0.0
	for side in [-1.0, 1.0]:
		var shoulder := Vector2(cx + side * 38.0 * S, hip.y - 88.0 * S)
		var grip := Vector2(cx + side * W * 0.185, by + tan(tilt) * side * W * 0.185)
		draw_line(shoulder, grip, Color("#f2c49b"), 21.0 * S)
		draw_circle(grip, 15.0 * S, Color("#f2c49b"))
		rr(Rect2(shoulder.x - 15.0 * S, shoulder.y - 15.0 * S, 30.0 * S, 30.0 * S), Color("#1d6fb8"), 10.0 * S)

func _meter(rect: Rect2, frac: float, fill: Color, label: String) -> void:
	rr(rect, Color(0, 0, 0, 0.45), rect.size.y / 2.0, Color(1, 1, 1, 0.4), 2)
	var inner := Rect2(rect.position + Vector2(3, 3) * S, Vector2(maxf(0.0, (rect.size.x - 6.0 * S) * clampf(frac, 0.0, 1.0)), rect.size.y - 6.0 * S))
	if inner.size.x > 4.0:
		rr(inner, fill, inner.size.y / 2.0)
	text_center(label, rect.get_center(), 22.0 * S, Color.WHITE, rect.size.x)

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#2c3e70"))
	rr(Rect2(c + Vector2(-r * 1.0, r * 0.78), Vector2(r * 2.0, r * 0.24)), Color("#8a5a2b"), r * 0.06)
	# lifter silhouette
	draw_circle(c + Vector2(0, -r * 0.06), r * 0.24, Color("#f2c49b"))
	rr(Rect2(c + Vector2(-r * 0.30, r * 0.14), Vector2(r * 0.60, r * 0.52)), Color("#1d6fb8"), r * 0.14)
	rr(Rect2(c + Vector2(-r * 0.30, r * 0.52), Vector2(r * 0.60, r * 0.14)), Color("#5a3a1a"), r * 0.05)
	for side in [-1.0, 1.0]:
		draw_line(c + Vector2(side * r * 0.24, r * 0.24), c + Vector2(side * r * 0.52, -r * 0.52), Color("#f2c49b"), r * 0.17)
		draw_line(c + Vector2(side * r * 0.16, r * 0.66), c + Vector2(side * r * 0.40, r * 0.80), Color("#f2c49b"), r * 0.18)
	# barbell overhead
	draw_line(c + Vector2(-r * 1.05, -r * 0.58), c + Vector2(r * 1.05, -r * 0.58), Color("#c9d6df"), r * 0.09)
	var cols := [Color("#e63946"), Color("#ffd60a"), Color("#2ee66b")]
	for side in [-1.0, 1.0]:
		for i in 3:
			var px: float = c.x + side * r * (0.98 - float(i) * 0.17)
			var pr := r * (0.40 - float(i) * 0.06)
			draw_circle(Vector2(px, c.y - r * 0.58), pr, cols[i])
			draw_circle(Vector2(px, c.y - r * 0.58), pr * 0.76, cols[i].darkened(0.18))
			draw_circle(Vector2(px, c.y - r * 0.58), r * 0.08, Color("#37474f"))
	for i in 5:
		var a := -PI / 2.0 + (float(i) - 2.0) * 0.5
		draw_line(c + Vector2(cos(a), sin(a)) * r * 0.86, c + Vector2(cos(a), sin(a)) * r * 1.0, col("accent"), r * 0.06)

func game_draw() -> void:
	# arena crowd (bounces when cheering)
	for row in 3:
		var y := top_y() + (152.0 + row * 36.0) * S
		rr(Rect2(margin() * 0.5, y, W - margin(), 34.0 * S), Color(0, 0, 0, 0.22), 12.0 * S)
		var cr := RandomNumberGenerator.new()
		cr.seed = 900 + row
		for i in 40:
			var px := margin() * 0.7 + cr.randf() * (W - margin() * 1.4)
			var bounce := sin(time * (3.0 + crowd_cheer * 6.0) + float(i) * 1.4) * (2.0 + crowd_cheer * 6.0) * S
			draw_circle(Vector2(px, y + 17.0 * S + bounce), 8.0 * S, Color([Color("#ffd60a"), Color("#ff8ac2"), Color("#7fd4f7"), Color("#b8f0d8")][i % 4], 0.55))
	# spotlight + platform
	var spot := PackedVector2Array([Vector2(W * 0.40, 0), Vector2(W * 0.60, 0), Vector2(W * 0.92, platform_y()), Vector2(W * 0.08, platform_y())])
	draw_colored_polygon(spot, Color(1, 0.96, 0.82, 0.09))
	rr(Rect2(W * 0.07, platform_y(), W * 0.86, 30.0 * S), Color("#a9743f"), 8.0 * S)
	rr(Rect2(W * 0.07, platform_y(), W * 0.86, 9.0 * S), Color("#c08a4f"), 4.0 * S)
	for i in 7:
		draw_line(Vector2(W * 0.07 + W * 0.86 * float(i) / 6.0, platform_y() + 4.0 * S), Vector2(W * 0.07 + W * 0.86 * float(i) / 6.0, platform_y() + 28.0 * S), Color(0, 0, 0, 0.18), 4.0 * S)
	rr(Rect2(W * 0.07, platform_y() + 30.0 * S, W * 0.86, 44.0 * S), Color("#1e2a4a"), 8.0 * S)
	text_center(str(weight_kg) + " KG", Vector2(W * 0.5, platform_y() + 52.0 * S), 32.0 * S, col("accent"), 300.0 * S)
	# lifter + bar (bar in front when low, behind hands when overhead: draw lifter, then bar, grips redrawn by bar overlap)
	_draw_lifter()
	var tilt := balance * 0.16 if phase == "hold" else (0.05 * sin(time * 9.0) * lift_prog if phase == "lift" else 0.0)
	_draw_barbell(_bar_y(), tilt)
	# attempt pips + weight chip
	for i in 3:
		var pip := Vector2(W * 0.5 + (float(i) - 1.0) * 54.0 * S, top_y() + 86.0 * S)
		draw_circle(pip, 18.0 * S, col("accent") if i < attempts_left else Color(0, 0, 0, 0.4))
		draw_arc(pip, 18.0 * S, 0, TAU, 22, Color.WHITE, 3.0 * S)
		text_center("KG", pip, 17.0 * S, Color("#4a2c00") if i < attempts_left else Color(1, 1, 1, 0.5), 44.0 * S)
	text_center("ATTEMPTS LEFT", Vector2(W * 0.5, top_y() + 130.0 * S), 21.0 * S, Color(1, 1, 1, 0.85), 280.0 * S)
	if msg_t > 0.0:
		text_center(msg, Vector2(W * 0.5, H * 0.205), 42.0 * S, col("accent"), W - 90.0 * S)
	# phase UI
	var bar_w := W - 2.0 * margin() - 30.0 * S
	if phase == "lift":
		var rect := Rect2(margin() + 15.0 * S, H * 0.815, bar_w, 38.0 * S)
		text_left("CADENCE — tap in the green!", Vector2(rect.position.x, rect.position.y - 26.0 * S), 26.0 * S, Color.WHITE)
		rr(rect, Color(0, 0, 0, 0.45), 19.0 * S, Color(1, 1, 1, 0.4), 2)
		var gh := _green_half()
		rr(Rect2(rect.position + Vector2(rect.size.x * (0.5 - gh), 3.0 * S), Vector2(rect.size.x * gh * 2.0, rect.size.y - 6.0 * S)), Color("#2ee66b"), 9.0 * S)
		rr(Rect2(rect.position + Vector2(rect.size.x * 0.455, 3.0 * S), Vector2(rect.size.x * 0.09, rect.size.y - 6.0 * S)), col("accent"), 9.0 * S)
		var nx := rect.position.x + rect.size.x * _marker()
		draw_line(Vector2(nx, rect.position.y - 13.0 * S), Vector2(nx, rect.position.y + rect.size.y + 13.0 * S), Color.WHITE, 8.0 * S)
		draw_circle(Vector2(nx, rect.position.y - 18.0 * S), 12.0 * S, col("accent2"))
		_meter(Rect2(margin() + 15.0 * S, H * 0.885, bar_w * 0.58, 28.0 * S), lift_prog, Color("#2ee66b"), "LIFT " + str(int(lift_prog * 100.0)) + "%")
		_meter(Rect2(margin() + 15.0 * S + bar_w * 0.62, H * 0.885, bar_w * 0.38, 28.0 * S), strain, col("accent2"), "STRAIN")
	elif phase == "hold":
		var rect2 := Rect2(margin() + 15.0 * S, H * 0.815, bar_w, 38.0 * S)
		text_left("BALANCE — keep the needle centred!", Vector2(rect2.position.x, rect2.position.y - 26.0 * S), 26.0 * S, Color.WHITE)
		rr(rect2, Color(0, 0, 0, 0.45), 19.0 * S, Color(1, 1, 1, 0.4), 2)
		rr(Rect2(rect2.position + Vector2(rect2.size.x * 0.35, 3.0 * S), Vector2(rect2.size.x * 0.30, rect2.size.y - 6.0 * S)), Color("#2ee66b"), 9.0 * S)
		rr(Rect2(rect2.position + Vector2(3.0 * S, 3.0 * S), Vector2(rect2.size.x * 0.07, rect2.size.y - 6.0 * S)), col("accent2"), 9.0 * S)
		rr(Rect2(rect2.position + Vector2(rect2.size.x * 0.93 - 3.0 * S, 3.0 * S), Vector2(rect2.size.x * 0.07, rect2.size.y - 6.0 * S)), col("accent2"), 9.0 * S)
		var nx2 := rect2.position.x + rect2.size.x * (0.5 + balance * 0.5)
		draw_line(Vector2(nx2, rect2.position.y - 13.0 * S), Vector2(nx2, rect2.position.y + rect2.size.y + 13.0 * S), Color.WHITE, 8.0 * S)
		draw_circle(Vector2(nx2, rect2.position.y - 18.0 * S), 12.0 * S, col("accent") if absf(balance) <= 0.30 else col("accent2"))
		_meter(Rect2(margin() + 15.0 * S, H * 0.885, bar_w, 28.0 * S), hold_time / hold_need, col("accent"), "HOLD " + str(snappedf(hold_time, 0.1)) + "s")
	if state == State.PLAY:
		hud("SCORE  " + str(score), str(weight_kg) + " KG  LV" + str(level))
		if phase == "lift":
			add_button("lift", Rect2(W * 0.5 - 170.0 * S, bottom_y() - 86.0 * S, 340.0 * S, 74.0 * S), "LIFT!", col("accent"), Color("#4a2c00"), 42.0)
		elif phase == "hold":
			add_button("left", Rect2(margin(), bottom_y() - 86.0 * S, 240.0 * S, 74.0 * S), "<  LEFT", Color("#1d6fb8"), Color.WHITE, 36.0)
			add_button("right", Rect2(W - margin() - 240.0 * S, bottom_y() - 86.0 * S, 240.0 * S, 74.0 * S), "RIGHT  >", Color("#1d6fb8"), Color.WHITE, 36.0)
	else:
		chip(Rect2(margin(), top_y(), 232.0 * S, 54.0 * S), "SCORE  " + str(score), 26.0)
