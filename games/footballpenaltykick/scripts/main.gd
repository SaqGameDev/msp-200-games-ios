extends "res://scripts/framework.gd"
# Football Penalty Kick — aim, swipe with power and curve, beat the keeper.

var kicks: int = 0
var goals: int = 0
var sudden_death: bool = false
var results: Array = [] # "goal" / "saved" / "miss" per kick
var phase: String = "aim" # aim, fly, settle
var phase_t: float = 0.0
var aim_pos: Vector2 = Vector2.ZERO
var press_pos: Vector2 = Vector2.ZERO
var drag_path: Array = []
var dragging: bool = false
var kick_target: Vector2 = Vector2.ZERO
var kick_power: float = 0.7
var kick_curve: float = 0.0
var ball_t: float = 0.0
var ball_pos: Vector2 = Vector2.ZERO
var ball_scale: float = 1.0
var ball_rot: float = 0.0
var keeper_pos: Vector2 = Vector2.ZERO # glove centre
var keeper_from: Vector2 = Vector2.ZERO
var keeper_to: Vector2 = Vector2.ZERO
var keeper_dive_t: float = 1.0
var keeper_lean: float = 0.0
var outcome: String = ""
var msg: String = ""
var msg_t: float = 0.0
var net_ripple_t: float = 0.0
var confetti_done: bool = false

func config() -> Dictionary:
	return {
		"title": "Football Penalty Kick",
		"tagline": "Pick your corner. Bend it past the keeper!",
		"howto": "Drag to place your aim target on the goal, then release to shoot — a longer swipe means more power, and swiping with a sideways hook bends the ball in flight with curve.\n\nThe golden corner zones pay bonus points but flirt with the post. Too much power lifts the ball over the bar, too little lets the keeper reach it. The keeper reads your aim better and dives faster every level.\n\nBest of five kicks: score 3 to win. Finish five kicks on exactly 2 goals and it goes to sudden death — score to win, miss and it's over!",
		"seed": 10838, "sfx_base": 329.6,
		"music_notes": [329.6, 392.0, 493.9, 587.3, 493.9, 392.0],
		"palette": {"bg_top": Color("#0d2b52"), "bg_bottom": Color("#1d7a3a"), "accent": Color("#2ee66b"), "accent2": Color("#ffd60a"), "panel": Color("#123a2a")},
		"over_demo": "The keeper read every kick — pick new corners!",
	}

func goal_rect() -> Rect2:
	return Rect2(W * 0.20, top_y() + 128.0 * S, W * 0.60, H * 0.44)

func ball_home() -> Vector2:
	return Vector2(W * 0.5, H * 0.86)

func keeper_home() -> Vector2:
	var g := goal_rect()
	return Vector2(g.get_center().x, g.position.y + g.size.y - 66.0 * S)

func game_start() -> void:
	kicks = 0
	goals = 0
	sudden_death = false
	results.clear()
	confetti_done = false
	_reset_kick()
	set_hint("Drag to aim — release to shoot with curve!")

func _reset_kick() -> void:
	phase = "aim"
	phase_t = 0.0
	dragging = false
	drag_path.clear()
	var g := goal_rect()
	aim_pos = Vector2(g.get_center().x + 140.0 * S, g.position.y + 70.0 * S)
	ball_pos = ball_home()
	ball_scale = 1.0
	ball_t = 0.0
	keeper_pos = keeper_home()
	keeper_from = keeper_pos
	keeper_to = keeper_pos
	keeper_dive_t = 1.0
	keeper_lean = 0.0
	outcome = ""

func game_press(pos: Vector2) -> void:
	if phase != "aim":
		return
	dragging = true
	press_pos = pos
	drag_path = [pos]
	aim_pos = _clamp_aim(pos)

func game_drag(pos: Vector2, _relative: Vector2) -> void:
	if not dragging or phase != "aim":
		return
	aim_pos = _clamp_aim(pos)
	drag_path.append(pos)
	if drag_path.size() > 24:
		drag_path.pop_front()

func _clamp_aim(pos: Vector2) -> Vector2:
	var g := goal_rect()
	return Vector2(clampf(pos.x, g.position.x - 90.0 * S, g.position.x + g.size.x + 90.0 * S),
		clampf(pos.y, g.position.y - 80.0 * S, g.position.y + g.size.y + 30.0 * S))

func game_release(_pos: Vector2) -> void:
	if not dragging or phase != "aim":
		dragging = false
		return
	dragging = false
	var swipe_len := 0.0
	for i in range(1, drag_path.size()):
		swipe_len += Vector2(drag_path[i]).distance_to(Vector2(drag_path[i - 1]))
	kick_power = clampf(0.35 + swipe_len / (620.0 * S), 0.35, 1.15)
	# curve from sideways hook: end of swipe vs its midpoint
	var mid: Vector2 = drag_path[drag_path.size() / 2] if drag_path.size() > 2 else press_pos
	var endp: Vector2 = drag_path[drag_path.size() - 1] if drag_path.size() > 0 else press_pos
	kick_curve = clampf((endp.x - mid.x) / (150.0 * S), -1.0, 1.0)
	kick_target = aim_pos
	# overpowered shots lift; weak shots drop toward keeper height
	if kick_power > 1.0:
		kick_target.y -= (kick_power - 1.0) * 520.0 * S
	elif kick_power < 0.5:
		kick_target.y += (0.5 - kick_power) * 160.0 * S
	_start_kick()

func game_key(k: int, pressed: bool) -> void:
	if not pressed or phase != "aim":
		return
	var step := 34.0 * S
	if k == KEY_LEFT or k == KEY_A:
		aim_pos = _clamp_aim(aim_pos + Vector2(-step, 0))
	elif k == KEY_RIGHT or k == KEY_D:
		aim_pos = _clamp_aim(aim_pos + Vector2(step, 0))
	elif k == KEY_UP or k == KEY_W:
		aim_pos = _clamp_aim(aim_pos + Vector2(0, -step))
	elif k == KEY_DOWN or k == KEY_S:
		aim_pos = _clamp_aim(aim_pos + Vector2(0, step))
	elif k == KEY_SPACE or k == KEY_ENTER:
		kick_power = 0.8
		kick_curve = 0.0
		kick_target = aim_pos
		_start_kick()

func _start_kick() -> void:
	phase = "fly"
	phase_t = 0.0
	ball_t = 0.0
	kicks += 1
	play_sfx("shoot", 0.7)
	burst(ball_home(), Color(1, 1, 1, 0.8), 10, 200.0)
	add_shake(3.0)
	# keeper decision: reads the aim with growing probability
	var g := goal_rect()
	var read_p := minf(0.22 + level * 0.09, 0.72)
	var dive_target: Vector2
	if rng.randf() < read_p:
		var err := rng.randf_range(30.0, 130.0) * S * maxf(0.35, 1.15 - level * 0.12)
		dive_target = kick_target + Vector2(rng.randf_range(-err, err), rng.randf_range(-err * 0.6, err * 0.6))
	else:
		var zones := [Vector2(0.12, 0.25), Vector2(0.88, 0.25), Vector2(0.12, 0.78), Vector2(0.88, 0.78), Vector2(0.5, 0.45)]
		var z: Vector2 = zones[rng.randi_range(0, zones.size() - 1)]
		dive_target = g.position + Vector2(z.x * g.size.x, z.y * g.size.y)
	keeper_from = keeper_home()
	keeper_to = Vector2(clampf(dive_target.x, g.position.x + 30.0 * S, g.position.x + g.size.x - 30.0 * S),
		clampf(dive_target.y, g.position.y + 40.0 * S, g.position.y + g.size.y - 30.0 * S))
	keeper_dive_t = 0.0
	keeper_lean = clampf((keeper_to.x - keeper_from.x) / (300.0 * S), -1.0, 1.0)

func game_update(delta: float) -> void:
	msg_t = maxf(0.0, msg_t - delta)
	net_ripple_t = maxf(0.0, net_ripple_t - delta)
	if phase == "aim":
		keeper_pos = keeper_home() + Vector2(sin(time * 2.2) * 26.0 * S, absf(sin(time * 4.4)) * -6.0 * S)
		ball_pos = ball_home()
		ball_rot += delta * 0.4
		return
	if keeper_dive_t < 1.0:
		var dive_speed := 1.55 + level * 0.22
		keeper_dive_t = minf(1.0, keeper_dive_t + delta * dive_speed)
		var e := 1.0 - pow(1.0 - keeper_dive_t, 2.2)
		keeper_pos = keeper_from.lerp(keeper_to, e)
	if phase == "fly":
		phase_t += delta
		var dur := lerpf(0.85, 0.42, clampf(kick_power, 0.0, 1.1) / 1.1)
		ball_t = clampf(phase_t / dur, 0.0, 1.0)
		var bend := sin(ball_t * PI) * kick_curve * 110.0 * S
		ball_pos = ball_home().lerp(kick_target, ball_t) + Vector2(bend, -sin(ball_t * PI) * 26.0 * S)
		ball_scale = lerpf(1.0, 0.34, ball_t)
		ball_rot += delta * (6.0 + kick_curve * 9.0)
		if ball_t >= 1.0:
			_resolve_kick()
	elif phase == "settle":
		phase_t += delta
		if outcome == "goal":
			ball_pos += Vector2(kick_curve * 30.0, 46.0) * S * delta
		elif outcome == "saved":
			ball_pos += Vector2(signf(ball_pos.x - keeper_pos.x) * 260.0, 190.0) * S * delta
			ball_scale = minf(0.8, ball_scale + delta * 0.5)
		elif outcome == "post":
			ball_pos += Vector2(-signf(kick_target.x - W * 0.5) * 200.0, 240.0) * S * delta
			ball_scale = minf(0.85, ball_scale + delta * 0.6)
		if phase_t > 1.35:
			_after_kick()

func _resolve_kick() -> void:
	phase = "settle"
	phase_t = 0.0
	var g := goal_rect()
	var inside := g.has_point(kick_target)
	var near_post := inside and (kick_target.x < g.position.x + 22.0 * S or kick_target.x > g.position.x + g.size.x - 22.0 * S or kick_target.y < g.position.y + 20.0 * S)
	var glove_r := (64.0 + level * 5.0) * S * (1.25 - kick_power * 0.45)
	var saved := inside and keeper_pos.distance_to(kick_target) < glove_r
	if not inside:
		outcome = "miss"
		results.append("miss")
		msg = "Wide of the post!" if kick_target.y <= g.position.y + g.size.y else "Dragged it wide!"
		if kick_target.y < g.position.y:
			msg = "Over the bar!"
		play_sfx("hit", 0.7)
	elif near_post and rng.randf() < 0.45:
		outcome = "post"
		results.append("miss")
		msg = "Off the woodwork!"
		play_sfx("bounce", 1.9)
		add_shake(7.0)
		burst(kick_target, col("accent2"), 14, 260.0)
	elif saved:
		outcome = "saved"
		results.append("saved")
		msg = "Saved by the keeper!"
		play_sfx("hit", 1.1)
		burst(kick_target, Color("#7fd4f7"), 16, 300.0)
	else:
		outcome = "goal"
		results.append("goal")
		goals += 1
		net_ripple_t = 0.8
		var corner := _in_corner(kick_target)
		var pts := 200 + (150 if corner else 0) + int(absf(kick_curve) * 60.0)
		add_score(pts)
		msg = ("TOP BIN! +" if corner else "GOAL! +") + str(pts)
		play_sfx("coin", 1.15)
		burst(kick_target, col("accent2"), 30, 380.0)
		floater(kick_target + Vector2(0, -70) * S, "+" + str(pts), col("accent2"))
	msg_t = 1.5

func _in_corner(p: Vector2) -> bool:
	var g := goal_rect()
	var cw := g.size.x * 0.20
	var ch := g.size.y * 0.30
	var left := p.x < g.position.x + cw
	var right := p.x > g.position.x + g.size.x - cw
	var top := p.y < g.position.y + ch
	var bottom := p.y > g.position.y + g.size.y - ch
	return (left or right) and (top or bottom)

func _after_kick() -> void:
	if sudden_death:
		if outcome == "goal":
			add_score(500)
			finish_game(true, "Sudden-death winner! " + str(goals) + " goals from " + str(kicks) + " kicks. Ice in your veins!")
		else:
			finish_game(false, "Sudden death heartbreak — " + str(goals) + " goals from " + str(kicks) + " kicks. The keeper guessed right.")
		return
	if goals >= 3:
		add_score(500)
		finish_game(true, "Shootout won with " + str(goals) + " goals from " + str(kicks) + " kicks! The keeper only gets sharper at level " + str(level + 1) + ".")
		return
	var remaining := 5 - kicks
	if kicks >= 5:
		if goals == 2:
			sudden_death = true
			_reset_kick()
			set_hint("SUDDEN DEATH — score to win!")
			msg = "SUDDEN DEATH!"
			msg_t = 1.6
			play_sfx("match", 0.8)
		else:
			finish_game(false, "Only " + str(goals) + " goals from 5 kicks — you needed 3. Aim for the golden corners!")
		return
	if goals + remaining < 2:
		finish_game(false, "Out of reach with " + str(goals) + " goals. Bend it into the corners next time!")
		return
	_reset_kick()
	set_hint("Kick " + str(kicks + 1) + " of 5 — " + str(goals) + " scored")

func setup_demo() -> void:
	score = 850
	kicks = 3
	goals = 2
	results = ["goal", "saved", "goal"]
	phase = "fly"
	phase_t = 0.30
	ball_t = 0.62
	kick_power = 0.85
	kick_curve = 0.7
	var g := goal_rect()
	kick_target = Vector2(g.position.x + g.size.x * 0.90, g.position.y + 52.0 * S)
	aim_pos = kick_target
	var bend := sin(ball_t * PI) * kick_curve * 110.0 * S
	ball_pos = ball_home().lerp(kick_target, ball_t) + Vector2(bend, -sin(ball_t * PI) * 26.0 * S)
	ball_scale = lerpf(1.0, 0.34, ball_t)
	ball_rot = 2.4
	keeper_from = keeper_home()
	keeper_to = Vector2(g.position.x + g.size.x * 0.22, g.position.y + g.size.y * 0.55)
	keeper_dive_t = 0.55
	keeper_pos = keeper_from.lerp(keeper_to, 0.8)
	keeper_lean = -0.9
	msg = ""
	msg_t = 0.0

func _draw_ball(c: Vector2, r: float, rot: float) -> void:
	draw_circle(c + Vector2(0, r * 0.15), r, Color(0, 0, 0, 0.28))
	draw_circle(c, r, Color.WHITE)
	var pent := PackedVector2Array()
	for i in 5:
		var a := rot + float(i) * TAU / 5.0
		pent.append(c + Vector2(cos(a), sin(a)) * r * 0.42)
	draw_colored_polygon(pent, Color("#22262e"))
	for i in 5:
		var a := rot + float(i) * TAU / 5.0 + 0.63
		var p := c + Vector2(cos(a), sin(a)) * r * 0.82
		var pp := PackedVector2Array()
		for j in 5:
			var a2 := rot + float(j) * TAU / 5.0
			pp.append(p + Vector2(cos(a2), sin(a2)) * r * 0.24)
		draw_colored_polygon(pp, Color("#22262e"))
		draw_line(c + Vector2(cos(a - 0.63), sin(a - 0.63)) * r * 0.42, p, Color("#9aa3ad"), r * 0.05)
	draw_arc(c, r * 0.98, 0, TAU, 36, Color("#c9d2da"), r * 0.05)
	draw_circle(c + Vector2(-r * 0.36, -r * 0.4), r * 0.15, Color(1, 1, 1, 0.8))

func _draw_keeper() -> void:
	var c := keeper_pos
	var s := S
	var lean := keeper_lean * keeper_dive_t
	# legs trailing opposite the dive
	var hip := c + Vector2(-lean * 70.0, 56.0) * s
	for sgn in [-1.0, 1.0]:
		var foot := hip + Vector2(-lean * 46.0 + sgn * 26.0, 74.0) * s
		draw_line(hip, foot, Color("#22262e"), 17.0 * s)
		draw_circle(foot, 11.0 * s, Color("#11151c"))
	# torso (bright keeper jersey)
	draw_line(hip, c + Vector2(0, 6.0) * s, Color("#ff8a00"), 46.0 * s)
	draw_line(hip, c + Vector2(0, 6.0) * s, Color("#ffb36b"), 30.0 * s)
	# arms reaching to gloves at keeper_pos
	var shoulder := c + Vector2(-lean * 26.0, 18.0) * s
	for sgn in [-1.0, 1.0]:
		var glove := c + Vector2(sgn * 30.0, -8.0) * s
		draw_line(shoulder, glove, Color("#ff8a00"), 16.0 * s)
		draw_circle(glove, 17.0 * s, Color("#ffd60a"))
		draw_circle(glove + Vector2(-5, -5) * s, 6.0 * s, Color(1, 1, 1, 0.7))
	# head
	var head := c + Vector2(-lean * 44.0, 30.0) * s
	draw_circle(head, 24.0 * s, Color("#f2c49b"))
	draw_arc(head + Vector2(0, -4.0) * s, 23.0 * s, PI, TAU, 18, Color("#3a2a1a"), 13.0 * s)
	for ex in [-8.0, 8.0]:
		draw_circle(head + Vector2(ex, 2.0) * s, 3.4 * s, Color("#22262e"))

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#0d3a24"))
	# goal frame + net
	var g := Rect2(c + Vector2(-r * 0.92, -r * 0.78), Vector2(r * 1.84, r * 1.06))
	rr(g, Color(1, 1, 1, 0.14), r * 0.04)
	for i in 7:
		var nx := g.position.x + g.size.x * float(i) / 6.0
		draw_line(Vector2(nx, g.position.y), Vector2(nx, g.position.y + g.size.y), Color(1, 1, 1, 0.4), r * 0.022)
	for i in 5:
		var ny := g.position.y + g.size.y * float(i) / 4.0
		draw_line(Vector2(g.position.x, ny), Vector2(g.position.x + g.size.x, ny), Color(1, 1, 1, 0.4), r * 0.022)
	rr(Rect2(g.position - Vector2(r * 0.05, r * 0.05), Vector2(g.size.x + r * 0.1, r * 0.09)), Color.WHITE, r * 0.04)
	rr(Rect2(g.position - Vector2(r * 0.05, 0), Vector2(r * 0.09, g.size.y)), Color.WHITE, r * 0.04)
	rr(Rect2(Vector2(g.position.x + g.size.x - r * 0.04, g.position.y), Vector2(r * 0.09, g.size.y)), Color.WHITE, r * 0.04)
	# corner target
	draw_arc(c + Vector2(r * 0.66, -r * 0.52), r * 0.20, 0, TAU, 24, col("accent2"), r * 0.05)
	draw_circle(c + Vector2(r * 0.66, -r * 0.52), r * 0.06, col("accent2"))
	# keeper diving left
	var kc := c + Vector2(-r * 0.42, -r * 0.05)
	draw_line(kc + Vector2(r * 0.34, r * 0.3), kc + Vector2(r * 0.02, r * 0.08), Color("#ff8a00"), r * 0.24)
	draw_circle(kc + Vector2(r * 0.42, r * 0.36), r * 0.13, Color("#f2c49b"))
	draw_circle(kc, r * 0.11, Color("#ffd60a"))
	draw_circle(kc + Vector2(-r * 0.2, -r * 0.14), r * 0.11, Color("#ffd60a"))
	# ball + curve trail
	for i in 4:
		var t := float(i) / 4.0
		var bp := Vector2(lerpf(c.x - r * 0.1, c.x + r * 0.6, t), lerpf(c.y + r * 0.82, c.y - r * 0.44, t) - sin(t * PI) * r * 0.22)
		draw_circle(bp, r * (0.05 + t * 0.03), Color(1, 1, 1, 0.4 + t * 0.4))
	_draw_ball(c + Vector2(r * 0.66, -r * 0.52) + Vector2(0, r * 0.02), r * 0.20, 0.8)
	_draw_ball(c + Vector2(-r * 0.28, r * 0.78), r * 0.30, 0.3)

func game_draw() -> void:
	var g := goal_rect()
	# stands + floodlights
	rr(Rect2(0, top_y() + 60.0 * S, W, 66.0 * S), Color(0, 0, 0, 0.30), 0)
	var cr := RandomNumberGenerator.new()
	cr.seed = 9182
	for i in 110:
		var px := cr.randf() * W
		var py := top_y() + 68.0 * S + cr.randf() * 50.0 * S
		var cols := [Color("#ffd60a"), Color("#ff8ac2"), Color("#7fd4f7"), Color("#b8f0d8"), Color("#e8eef2")]
		draw_circle(Vector2(px, py + sin(time * 3.0 + float(i)) * 2.5 * S), 6.5 * S, Color(cols[i % 5], 0.55))
	for fx in [0.06, 0.94]:
		var fp := Vector2(W * fx, top_y() + 92.0 * S)
		draw_line(fp + Vector2(0, 120) * S, fp, Color("#39424e"), 9.0 * S)
		rr(Rect2(fp + Vector2(-34, -26) * S, Vector2(68, 40) * S), Color("#22262e"), 8.0 * S)
		for lx in [-18.0, 0.0, 18.0]:
			draw_circle(fp + Vector2(lx, -6) * S, 8.0 * S, Color("#fff6c9"))
		draw_circle(fp + Vector2(0, -6) * S, 52.0 * S, Color(1, 0.98, 0.8, 0.13))
	# pitch stripes + box lines
	var pitch_y := g.position.y + g.size.y
	for i in 8:
		var sx := W * float(i) / 8.0
		rr(Rect2(sx, pitch_y, W / 8.0, H - pitch_y), Color(1, 1, 1, 0.05) if i % 2 == 0 else Color(0, 0, 0, 0.05), 0)
	draw_line(Vector2(W * 0.08, pitch_y + 54.0 * S), Vector2(W * 0.92, pitch_y + 54.0 * S), Color(1, 1, 1, 0.8), 5.0 * S)
	draw_line(Vector2(W * 0.08, pitch_y + 54.0 * S), Vector2(W * 0.02, H), Color(1, 1, 1, 0.8), 5.0 * S)
	draw_line(Vector2(W * 0.92, pitch_y + 54.0 * S), Vector2(W * 0.98, H), Color(1, 1, 1, 0.8), 5.0 * S)
	draw_circle(ball_home() + Vector2(0, 34) * S, 8.0 * S, Color.WHITE)
	# goal net with ripple
	var rip := sin(time * 22.0) * 7.0 * S * net_ripple_t
	rr(g, Color(1, 1, 1, 0.10), 4.0 * S)
	for i in 13:
		var nx := g.position.x + g.size.x * float(i) / 12.0
		draw_line(Vector2(nx, g.position.y), Vector2(nx + rip * sin(float(i)), g.position.y + g.size.y), Color(1, 1, 1, 0.38), 2.5 * S)
	for i in 8:
		var ny := g.position.y + g.size.y * float(i) / 7.0
		draw_line(Vector2(g.position.x, ny), Vector2(g.position.x + g.size.x, ny + rip * 0.4), Color(1, 1, 1, 0.38), 2.5 * S)
	# golden corner zones
	var cw := g.size.x * 0.20
	var ch := g.size.y * 0.30
	for cxo in [g.position.x, g.position.x + g.size.x - cw]:
		for cyo in [g.position.y, g.position.y + g.size.y - ch]:
			rr(Rect2(cxo, cyo, cw, ch), Color(col("accent2"), 0.20 + 0.08 * sin(time * 4.0)), 6.0 * S, Color(col("accent2"), 0.65), 2)
	# posts + bar
	rr(Rect2(g.position - Vector2(9, 9) * S, Vector2(g.size.x + 18.0 * S, 16.0 * S)), Color.WHITE, 7.0 * S)
	rr(Rect2(g.position - Vector2(9, 0) * S, Vector2(16, g.size.y) * S), Color.WHITE, 7.0 * S)
	rr(Rect2(Vector2(g.position.x + g.size.x - 7.0 * S, g.position.y), Vector2(16, g.size.y) * S), Color.WHITE, 7.0 * S)
	_draw_keeper()
	# aim target + predicted bend
	if phase == "aim":
		var pulse := 1.0 + 0.14 * sin(time * 6.0)
		draw_arc(aim_pos, 34.0 * S * pulse, 0, TAU, 32, col("accent2"), 5.0 * S)
		draw_arc(aim_pos, 18.0 * S * pulse, 0, TAU, 24, Color.WHITE, 3.5 * S)
		draw_circle(aim_pos, 5.0 * S, col("accent2"))
		for a in [0.0, PI * 0.5, PI, PI * 1.5]:
			var dir := Vector2(cos(a), sin(a))
			draw_line(aim_pos + dir * 40.0 * S, aim_pos + dir * 56.0 * S, col("accent2"), 5.0 * S)
		if dragging:
			for i in 9:
				var t := float(i) / 8.0
				var pp := ball_home().lerp(aim_pos, t)
				pp.y -= sin(t * PI) * 20.0 * S
				draw_circle(pp, (5.0 + t * 3.0) * S, Color(1, 1, 1, 0.25 + t * 0.5))
	_draw_ball(ball_pos, 46.0 * S * ball_scale, ball_rot)
	# kick pips
	var pip_y := pitch_y + 96.0 * S
	var total_pips := maxi(5, results.size())
	var pip_x := W * 0.5 - float(total_pips) * 30.0 * S
	for i in total_pips:
		var ctr := Vector2(pip_x + float(i) * 60.0 * S + 30.0 * S, pip_y)
		if i < results.size():
			var r := str(results[i])
			var cc := Color("#2ee66b") if r == "goal" else (Color("#ffd60a") if r == "saved" else Color("#ff4757"))
			draw_circle(ctr, 20.0 * S, cc)
			text_center("✓" if r == "goal" else "✗", ctr, 26.0 * S, Color(0, 0, 0, 0.65), 44.0 * S)
		else:
			draw_arc(ctr, 20.0 * S, 0, TAU, 24, Color(1, 1, 1, 0.6), 3.5 * S)
	if sudden_death:
		chip(Rect2(W * 0.5 - 150.0 * S, pip_y + 34.0 * S, 300.0 * S, 48.0 * S), "⚡ SUDDEN DEATH ⚡", 25.0)
	if msg_t > 0.0:
		text_center(msg, Vector2(W * 0.5, H * 0.66), 54.0 * S, col("accent2"), W - 100.0 * S)
	if state == State.PLAY:
		hud("SCORE  " + str(score), "GOALS " + str(goals) + "/3")
	else:
		chip(Rect2(margin(), top_y(), 232.0 * S, 54.0 * S), "SCORE  " + str(score), 26.0)
