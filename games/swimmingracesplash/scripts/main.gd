extends "res://scripts/framework.gd"
# Swimming Race Splash — alternating stroke rhythm, breath windows, wall turns, AI lanes.

const LENGTH_M := 50.0
const LANE_COLS := ["#ff8ac2", "#38b6ff", "#2ee66b"]
const LANE_NAMES := ["MIA", "LEO", "ANA"]

var lengths: int = 4
var dist: float = 0.0 # total metres
var speed: float = 0.0 # m/s
var last_side: int = -1 # 0 left, 1 right
var last_stroke_t: float = -9.0
var race_t: float = 0.0
var stroke_phase: float = 0.0
var breath_cycle: float = 0.0 # seconds into cycle
var breath_done: bool = false
var breath_penalty: float = 0.0
var turn_done_for: int = 0 # length index already turned
var turn_flash: float = 0.0
var rivals: Array = []
var finished: bool = false
var target_place: int = 2
var msg: String = ""
var msg_t: float = 0.0
var combo: int = 0
var splash_t: float = 0.0

func config() -> Dictionary:
	return {
		"title": "Swimming Race Splash",
		"tagline": "Left, right, breathe, turn — splash to the wall!",
		"howto": "Alternate LEFT and RIGHT stroke taps (or A / D and arrow keys) in a steady rhythm — about two strokes a second. Tapping the same side twice, or mashing too fast, wastes power.\n\nWatch the BREATHE meter: when it turns green, tap BREATHE (or Space) inside the window. Miss it and you gulp water and slow down.\n\nNear each wall the TURN prompt lights up — tap TURN (or W / Up) right as you reach the wall for a fast flip turn and a big push-off. Too early or too late and the turn is slow.\n\nRace three rivals over every length. Finish in the target position to win; they get faster and the race gets longer every level!",
		"seed": 11737, "sfx_base": 587.3,
		"music_notes": [587.3, 659.3, 783.99, 659.3, 880.0, 783.99],
		"palette": {"bg_top": Color("#0b3d91"), "bg_bottom": Color("#00a8cc"), "accent": Color("#ffcf3f"), "accent2": Color("#ff6b9d"), "panel": Color("#073b5c")},
		"over_demo": "Out-touched at the wall — find your rhythm and go again!",
	}

func total_m() -> float:
	return LENGTH_M * float(lengths)

func game_start() -> void:
	lengths = mini(4 + (level - 1), 8)
	dist = 0.0
	speed = 1.2
	last_side = -1
	last_stroke_t = -9.0
	race_t = 0.0
	stroke_phase = 0.0
	breath_cycle = 0.0
	breath_done = false
	breath_penalty = 0.0
	turn_done_for = 0
	turn_flash = 0.0
	finished = false
	combo = 0
	msg = ""
	msg_t = 0.0
	target_place = maxi(1, 3 - level)
	rivals.clear()
	for i in 3:
		rivals.append({
			"name": LANE_NAMES[i], "dist": 0.0,
			"base": 2.55 + float(i) * 0.14 + float(level - 1) * 0.16 + rng.randf_range(-0.05, 0.05),
			"col": Color(LANE_COLS[i]), "phase": rng.randf() * TAU,
		})
	set_hint("Alternate LEFT and RIGHT taps to swim!")

func place() -> int:
	var p := 1
	for r in rivals:
		if float(r["dist"]) > dist:
			p += 1
	return p

func length_index() -> int:
	return mini(int(dist / LENGTH_M), lengths - 1)

func in_length() -> float:
	return dist - float(length_index()) * LENGTH_M

func breath_window() -> bool:
	return breath_cycle > 3.1 and breath_cycle < 4.5

func near_wall() -> bool:
	# Within the last 6 m of a length that is not the finish.
	return length_index() < lengths - 1 and in_length() > LENGTH_M - 6.0 and turn_done_for <= length_index()

func _stroke(side: int) -> void:
	if finished:
		return
	var dt := race_t - last_stroke_t
	last_stroke_t = race_t
	if side == last_side:
		combo = 0
		speed = maxf(0.6, speed - 0.25)
		msg = "Alternate sides!"
		msg_t = 0.8
		play_sfx("hit", 0.9)
		return
	last_side = side
	stroke_phase += PI
	# Rhythm quality: ideal gap ~0.48 s.
	var quality := clampf(1.0 - absf(dt - 0.48) / 0.55, 0.25, 1.0)
	if dt < 0.16:
		quality = 0.3
	combo = combo + 1 if quality > 0.72 else 0
	speed = minf(4.6, speed + 0.55 * quality + (0.12 if combo >= 4 else 0.0))
	play_sfx("splash", 0.9 + quality * 0.45)
	splash_t = 0.35
	var p := swimmer_pos(1, dist)
	burst(p + Vector2(0, -14.0 * S), Color(0.75, 0.95, 1.0), 8, 190.0)
	if combo > 0 and combo % 6 == 0:
		add_score(40)
		floater(p + Vector2(0, -64.0 * S), "RHYTHM x" + str(combo) + " +40", col("accent"))

func _breathe() -> void:
	if finished or breath_done:
		return
	if breath_window():
		breath_done = true
		speed = minf(4.6, speed + 0.35)
		add_score(25)
		play_sfx("pop", 1.35)
		msg = "Clean breath! +25"
		msg_t = 0.9
		burst(swimmer_pos(1, dist) + Vector2(26.0 * S, -20.0 * S), Color.WHITE, 10, 150.0)
	else:
		speed = maxf(0.6, speed - 0.45)
		play_sfx("splash", 0.65)
		msg = "Too early — wait for green!"
		msg_t = 0.9

func _turn() -> void:
	if finished:
		return
	if not near_wall():
		set_hint("Turn only works right at the wall!")
		return
	var gap := LENGTH_M - in_length() # metres to wall
	turn_done_for = length_index() + 1
	turn_flash = 0.7
	if gap < 2.2:
		speed = minf(5.0, speed + 1.15)
		add_score(90)
		msg = "Perfect flip turn! +90"
		play_sfx("coin", 1.15)
	elif gap < 4.2:
		speed = minf(4.8, speed + 0.55)
		add_score(40)
		msg = "Good turn +40"
		play_sfx("bounce", 1.2)
	else:
		speed = maxf(0.8, speed - 0.5)
		msg = "Turned too early!"
		play_sfx("hit", 0.9)
	msg_t = 1.2
	burst(swimmer_pos(1, dist), Color(0.8, 0.97, 1.0), 26, 300.0)

func game_button(id: String) -> bool:
	if state != State.PLAY:
		return false
	match id:
		"stroke_l": _stroke(0)
		"stroke_r": _stroke(1)
		"breathe": _breathe()
		"turn": _turn()
		_: return false
	return true

func game_press(pos: Vector2) -> void:
	# Tap left / right half of the pool to stroke that side.
	if pos.y > top_y() + 70.0 * S and pos.y < bottom_y() - 110.0 * S:
		_stroke(0 if pos.x < W * 0.5 else 1)

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	match k:
		KEY_LEFT, KEY_A: _stroke(0)
		KEY_RIGHT, KEY_D: _stroke(1)
		KEY_SPACE, KEY_DOWN, KEY_S: _breathe()
		KEY_UP, KEY_W, KEY_ENTER: _turn()

func game_update(delta: float) -> void:
	if finished:
		return
	race_t += delta
	msg_t = maxf(0.0, msg_t - delta)
	turn_flash = maxf(0.0, turn_flash - delta)
	splash_t = maxf(0.0, splash_t - delta)
	breath_penalty = maxf(0.0, breath_penalty - delta)
	# Breath cycle: window 3.1-4.5 s, miss after that.
	breath_cycle += delta
	if breath_cycle >= 4.5:
		if not breath_done:
			breath_penalty = 1.6
			speed = maxf(0.6, speed - 0.9)
			combo = 0
			msg = "Missed breath — gulped water!"
			msg_t = 1.2
			play_sfx("splash", 0.55)
			add_shake(4.0)
		breath_cycle = 0.0
		breath_done = false
	# Drag towards a cruising speed; strokes push above it.
	var cruise := 1.55 if breath_penalty > 0.0 else 2.05
	speed = lerpf(speed, cruise, clampf(delta * 0.85, 0.0, 1.0))
	dist += speed * delta
	# Auto slow turn if the wall is reached without turning.
	var li := length_index()
	if li > turn_done_for and li < lengths:
		turn_done_for = li
		if li > 0:
			speed = maxf(0.8, speed - 0.85)
			msg = "Slow wall turn — tap TURN at the wall!"
			msg_t = 1.2
			play_sfx("hit", 0.85)
	for r in rivals:
		var rs: float = float(r["base"]) * (1.0 + 0.06 * sin(race_t * 1.7 + float(r["phase"])))
		# Rivals also lose a little at each wall.
		var frac := fmod(float(r["dist"]), LENGTH_M)
		if frac > LENGTH_M - 2.0:
			rs *= 0.82
		r["dist"] = minf(total_m() + 4.0, float(r["dist"]) + rs * delta)
	if dist >= total_m():
		finished = true
		dist = total_m()
		var p := place()
		add_score(maxi(0, (5 - p) * 220))
		var tstr := str(snappedf(race_t, 0.1)) + "s"
		if p <= target_place:
			finish_game(true, "Touched " + _ordinal(p) + " in " + tstr + " over " + str(lengths) + " lengths. Target was top " + str(target_place) + " — longer, faster races at level " + str(level + 1) + "!")
		else:
			finish_game(false, "Touched " + _ordinal(p) + " in " + tstr + ", outside the top-" + str(target_place) + " target. Keep the stroke rhythm and nail the flip turns.")

func _ordinal(p: int) -> String:
	match p:
		1: return "1st"
		2: return "2nd"
		3: return "3rd"
		_: return str(p) + "th"

func pool_rect() -> Rect2:
	return Rect2(margin() + 46.0 * S, top_y() + 86.0 * S, W - 2.0 * margin() - 92.0 * S, H - top_y() - 262.0 * S)

func swimmer_pos(lane: int, d: float) -> Vector2:
	var r := pool_rect()
	var lane_h := r.size.y / 4.0
	var li := clampi(int(d / LENGTH_M), 0, lengths - 1)
	var frac := clampf((d - float(li) * LENGTH_M) / LENGTH_M, 0.0, 1.0)
	var fx := frac if li % 2 == 0 else 1.0 - frac
	return Vector2(r.position.x + 40.0 * S + fx * (r.size.x - 80.0 * S),
		r.position.y + lane_h * (float(lane) + 0.5))

func facing(d: float) -> float:
	var li := clampi(int(d / LENGTH_M), 0, lengths - 1)
	return 1.0 if li % 2 == 0 else -1.0

func setup_demo() -> void:
	score = 640
	lengths = 4
	dist = 68.0
	speed = 3.6
	race_t = 21.0
	stroke_phase = 2.4
	breath_cycle = 2.55
	breath_done = false
	turn_done_for = 1
	target_place = 2
	combo = 6
	var offs := [2.5, -1.8, -4.5]
	for i in rivals.size():
		rivals[i]["dist"] = dist + offs[i]

func _draw_swimmer(c: Vector2, dir: float, cap: Color, phase: float, is_player: bool) -> void:
	var s := S
	# wake
	for i in 3:
		var wp := c - Vector2(dir * (34.0 + float(i) * 22.0) * s, 0)
		draw_arc(wp, (13.0 + float(i) * 6.0) * s, 0.3, PI - 0.3, 14, Color(1, 1, 1, 0.35 - float(i) * 0.09), 3.5 * s)
	# body
	draw_circle(c + Vector2(dir * 6.0 * s, 5.0 * s), 24.0 * s, Color(0, 0, 0, 0.18))
	var body := PackedVector2Array()
	for i in 17:
		var a := float(i) * TAU / 16.0
		body.append(c + Vector2(cos(a) * 34.0 * s * dir, sin(a) * 13.0 * s))
	draw_colored_polygon(body, Color("#d99a63"))
	# swimsuit
	var suit := PackedVector2Array()
	for i in 17:
		var a := float(i) * TAU / 16.0
		suit.append(c + Vector2((cos(a) * 20.0 - 8.0) * s * dir, sin(a) * 12.0 * s))
	draw_colored_polygon(suit, cap)
	# kicking legs
	for side in 2:
		var kick := sin(phase * 2.2 + float(side) * PI) * 9.0 * s
		var foot := c + Vector2(dir * -48.0 * s, (float(side) * 12.0 - 6.0) * s + kick)
		draw_line(c + Vector2(dir * -26.0 * s, (float(side) * 8.0 - 4.0) * s), foot, Color("#d99a63"), 8.0 * s)
		draw_circle(foot, 5.0 * s, Color("#c98a5a"))
	# stroking arms (alternating reach)
	for side in 2:
		var ph := phase + float(side) * PI
		var reach := cos(ph)
		var hand := c + Vector2(dir * (22.0 + reach * 26.0) * s, (float(side) * 22.0 - 11.0) * s - maxf(0.0, sin(ph)) * 16.0 * s)
		var shoulder := c + Vector2(dir * 20.0 * s, (float(side) * 12.0 - 6.0) * s)
		draw_line(shoulder, (shoulder + hand) * 0.5 + Vector2(0, -8.0 * s), Color("#d99a63"), 8.0 * s)
		draw_line((shoulder + hand) * 0.5 + Vector2(0, -8.0 * s), hand, Color("#d99a63"), 7.0 * s)
		draw_circle(hand, 5.5 * s, Color("#e8b07a"))
		if reach > 0.75:
			draw_circle(hand + Vector2(dir * 8.0 * s, 4.0 * s), 7.0 * s, Color(1, 1, 1, 0.75))
	# head + cap + goggles
	var head := c + Vector2(dir * 34.0 * s, -2.0 * s)
	draw_circle(head, 12.5 * s, Color("#e8b07a"))
	draw_arc(head, 12.5 * s, PI * 0.8, PI * 2.1, 16, cap, 10.0 * s)
	draw_line(head + Vector2(dir * 2.0 * s, -3.0 * s), head + Vector2(dir * 12.0 * s, -2.0 * s), Color("#16324a"), 5.0 * s)
	if is_player:
		draw_arc(c, 46.0 * s, 0, TAU, 30, Color(col("accent"), 0.85), 3.5 * s)

func draw_emblem(c: Vector2, r: float) -> void:
	rr(Rect2(c - Vector2(r * 1.05, r * 0.78), Vector2(r * 2.1, r * 1.56)), Color("#0e7fb8"), r * 0.16)
	for lane in 3:
		var ly := c.y - r * 0.52 + float(lane) * r * 0.52
		for i in 6:
			draw_circle(Vector2(c.x - r * 0.88 + float(i) * r * 0.35, ly), r * 0.055, Color(1, 1, 1, 0.8) if i % 2 == 0 else col("accent2"))
		for i in 3:
			draw_arc(Vector2(c.x - r * 0.6 + float(i) * r * 0.6, ly + r * 0.24), r * 0.13, 0.25, PI - 0.25, 12, Color(1, 1, 1, 0.55), r * 0.035)
	var save_len := lengths
	lengths = 4
	stroke_phase = 1.1
	_draw_swimmer(c + Vector2(-r * 0.05, 0), 1.0, col("accent"), 1.1, false)
	lengths = save_len
	for i in 5:
		draw_circle(c + Vector2(r * (0.45 + float(i) * 0.13), -r * (0.18 + 0.1 * sin(float(i) * 1.8))), r * 0.05, Color(1, 1, 1, 0.9))

func game_draw() -> void:
	var r := pool_rect()
	# Pool deck + water.
	rr(r.grow(30.0 * S), Color("#d8e6ee"), 22.0 * S)
	rr(r, Color("#0e7fb8"), 14.0 * S)
	var lane_h := r.size.y / 4.0
	for lane in 4:
		var ly := r.position.y + lane_h * float(lane)
		if lane % 2 == 0:
			rr(Rect2(r.position.x, ly, r.size.x, lane_h), Color(1, 1, 1, 0.06), 0)
		# lane rope
		if lane > 0:
			for i in 26:
				var fx := r.position.x + 14.0 * S + float(i) * (r.size.x - 28.0 * S) / 25.0
				var bob := sin(time * 3.0 + float(i) * 0.7 + float(lane)) * 2.0 * S
				draw_circle(Vector2(fx, ly + bob), 6.0 * S, Color.WHITE if i % 2 == 0 else Color("#e63946"))
		# water shimmer
		for i in 5:
			var wx := r.position.x + fmod(float(i) * 230.0 * S + time * 36.0 * S + float(lane) * 90.0 * S, r.size.x)
			draw_arc(Vector2(wx, ly + lane_h * 0.72), 20.0 * S, 0.3, PI - 0.3, 12, Color(1, 1, 1, 0.30), 3.0 * S)
	# Walls with target crosses + backstroke flags.
	for side in 2:
		var wx := r.position.x + (6.0 * S if side == 0 else r.size.x - 6.0 * S)
		rr(Rect2(wx - 7.0 * S, r.position.y, 14.0 * S, r.size.y), Color("#f4f8fb"), 5.0 * S)
		for lane in 4:
			var cy := r.position.y + lane_h * (float(lane) + 0.5)
			draw_line(Vector2(wx - 12.0 * S, cy), Vector2(wx + 12.0 * S, cy), Color("#16324a"), 5.0 * S)
			draw_line(Vector2(wx, cy - 12.0 * S), Vector2(wx, cy + 12.0 * S), Color("#16324a"), 5.0 * S)
		var fx2 := r.position.x + (r.size.x * 0.14 if side == 0 else r.size.x * 0.86)
		draw_line(Vector2(fx2, r.position.y - 34.0 * S), Vector2(fx2, r.position.y + r.size.y + 10.0 * S), Color(1, 1, 1, 0.5), 3.0 * S)
		for i in 7:
			var fy := r.position.y - 26.0 * S + float(i) * (r.size.y + 30.0 * S) / 6.0
			draw_colored_polygon(PackedVector2Array([Vector2(fx2, fy), Vector2(fx2 + 22.0 * S, fy + 8.0 * S), Vector2(fx2, fy + 16.0 * S)]),
				[Color("#e63946"), Color("#ffd60a"), Color("#38b6ff")][i % 3])
	# Lane labels.
	var labels := ["MIA", "YOU", "LEO", "ANA"]
	for lane in 4:
		text_center(labels[lane], Vector2(r.position.x - 42.0 * S, r.position.y + lane_h * (float(lane) + 0.5)), 21.0 * S,
			col("accent") if lane == 1 else Color(1, 1, 1, 0.85), 64.0 * S)
	# Swimmers: rivals lanes 0,2,3; player lane 1.
	var rival_lanes := [0, 2, 3]
	for i in rivals.size():
		var rv: Dictionary = rivals[i]
		_draw_swimmer(swimmer_pos(rival_lanes[i], float(rv["dist"])), facing(float(rv["dist"])),
			Color(rv["col"]), race_t * 6.5 + float(rv["phase"]), false)
	_draw_swimmer(swimmer_pos(1, dist), facing(dist), col("accent"), stroke_phase, true)
	if turn_flash > 0.0:
		draw_arc(swimmer_pos(1, dist), 62.0 * S, 0, TAU, 32, Color(1, 1, 1, turn_flash), 6.0 * S)
	# Breath meter.
	var bm := Rect2(W * 0.5 - 210.0 * S, top_y() + 64.0 * S, 420.0 * S, 30.0 * S)
	# (pool starts below this in landscape via pool_rect offset)
	rr(bm, Color(0, 0, 0, 0.45), 15.0 * S, Color(1, 1, 1, 0.35), 1)
	var win_x := bm.position.x + bm.size.x * (3.1 / 4.5)
	var win_w := bm.size.x * (1.4 / 4.5)
	rr(Rect2(win_x, bm.position.y + 3.0 * S, win_w, bm.size.y - 6.0 * S), Color("#2ee66b"), 10.0 * S)
	var marker_x := bm.position.x + bm.size.x * clampf(breath_cycle / 4.5, 0.0, 1.0)
	draw_circle(Vector2(marker_x, bm.get_center().y), 13.0 * S, Color.WHITE)
	draw_arc(Vector2(marker_x, bm.get_center().y), 13.0 * S, 0, TAU, 20, Color("#16324a"), 3.0 * S)
	text_center("BREATHE IN THE GREEN!" if breath_window() and not breath_done else "BREATH", bm.get_center() + Vector2(-70.0 * S, 0), 21.0 * S,
		Color("#2ee66b") if breath_window() and not breath_done else Color(1, 1, 1, 0.9), 280.0 * S)
	if msg_t > 0.0:
		text_center(msg, Vector2(W * 0.5, r.position.y + r.size.y + 30.0 * S), 29.0 * S, col("accent"), W - 160.0 * S)
	chip(Rect2(margin(), top_y() + 62.0 * S, 300.0 * S, 46.0 * S),
		"LENGTH " + str(length_index() + 1) + "/" + str(lengths) + "  •  " + str(int(dist)) + "m", 23.0)
	if state == State.PLAY:
		var by := bottom_y() - 96.0 * S
		var next_side := 1 - last_side
		add_button("stroke_l", Rect2(margin(), by, 250.0 * S, 86.0 * S), "◀ LEFT",
			col("accent2") if next_side == 0 else Color(0, 0, 0, 0.45), Color.WHITE, 32.0)
		add_button("stroke_r", Rect2(W - margin() - 250.0 * S, by, 250.0 * S, 86.0 * S), "RIGHT ▶",
			col("accent2") if next_side == 1 else Color(0, 0, 0, 0.45), Color.WHITE, 32.0)
		add_button("breathe", Rect2(W * 0.5 - 265.0 * S, by, 250.0 * S, 86.0 * S), "BREATHE",
			Color("#1d9e57") if breath_window() and not breath_done else Color(0, 0, 0, 0.45), Color.WHITE, 30.0)
		add_button("turn", Rect2(W * 0.5 + 15.0 * S, by, 250.0 * S, 86.0 * S), "TURN!",
			Color("#ff7b1c") if near_wall() else Color(0, 0, 0, 0.45), Color.WHITE, 32.0)
		hud("SCORE  " + str(score), _ordinal(place()) + "  •  TOP " + str(target_place))
	else:
		chip(Rect2(margin(), top_y(), 232.0 * S, 54.0 * S), "SCORE  " + str(score), 26.0)
