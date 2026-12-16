extends "res://scripts/framework.gd"
# Times Table Racer — multiplication answers boost your car past 3 AI rivals.
# Correct = boost, streak = turbo, wrong = stall. Finish on the podium!

var player_prog: float = 0.0
var boost_vel: float = 0.0
var stall_timer: float = 0.0
var ai: Array = [] # {name,prog,speed,color,lane,finished}
var race_len: float = 100.0
var question_text: String = ""
var answers: Array = []
var correct_idx: int = 0
var correct_value: int = 0
var picked: int = -1
var reveal_timer: float = 0.0
var streak: int = 0
var best_streak: int = 0
var correct_count: int = 0
var race_time: float = 0.0
var finished: bool = false
var countdown: float = 0.0
var total_score: int = 0
var scroll: float = 0.0

const AI_DEFS := [
	{"name": "RUBY", "color": Color("#e63946")},
	{"name": "BOLT", "color": Color("#4361ee")},
	{"name": "MINT", "color": Color("#2ec4b6")},
]

func config() -> Dictionary:
	return {
		"title": "Times Table Racer",
		"tagline": "Answer times tables to boost past the pack!",
		"howto": "Your yellow car races three rivals to the finish line. Tap the correct answer to each multiplication question and your car BOOSTS forward.\n\nThree correct answers in a row light the TURBO for a huge surge. A wrong answer stalls your engine for a moment, so don't guess wildly!\n\nFinish 1st or 2nd to reach the podium and clear the level. Every level the rival cars get faster and the times tables get trickier.",
		"seed": 13252, "sfx_base": 523.25,
		"music_notes": [523.25, 659.25, 783.99, 1046.5, 783.99, 659.25],
		"palette": {"bg_top": Color("#14213d"), "bg_bottom": Color("#3a506b"), "accent": Color("#ffd60a"), "accent2": Color("#ff8500"), "panel": Color("#1d2b4f")},
		"over_demo": "The pack pulled away — practise those tables and race again!",
	}

func draw_emblem(c: Vector2, r: float) -> void:
	# chequered flag backdrop + hero car
	var sq := r * 0.34
	for i in 5:
		for j in 2:
			if (i + j) % 2 == 0:
				draw_rect(Rect2(c.x - r * 0.85 + float(i) * sq, c.y - r * 1.0 + float(j) * sq, sq, sq), Color(1, 1, 1, 0.9))
			else:
				draw_rect(Rect2(c.x - r * 0.85 + float(i) * sq, c.y - r * 1.0 + float(j) * sq, sq, sq), Color("#14213d"))
	_draw_car(c + Vector2(-r * 0.45, r * 0.55), r * 0.62, Color("#4361ee"), "3", false)
	_draw_car(c + Vector2(r * 0.42, r * 0.28), r * 0.78, col("accent"), "7x8", true)
	for i in 3:
		draw_line(c + Vector2(-r * 0.95, r * (0.05 + float(i) * 0.3)), c + Vector2(-r * 0.55, r * (0.05 + float(i) * 0.3)), col("accent2"), r * 0.07)

func _ai_speed(i: int) -> float:
	return 2.35 + float(level) * 0.22 + float(i) * 0.16

func game_start() -> void:
	if level == 1:
		total_score = 0
	score = total_score
	player_prog = 0.0
	boost_vel = 0.0
	stall_timer = 0.0
	streak = 0
	best_streak = 0
	correct_count = 0
	race_time = 0.0
	finished = false
	scroll = 0.0
	countdown = 1.6
	ai.clear()
	var lanes := [0, 2, 3]
	for i in 3:
		ai.append({"name": AI_DEFS[i]["name"], "color": AI_DEFS[i]["color"], "lane": lanes[i],
			"prog": float(i) * 1.5, "speed": _ai_speed(i) * rng.randf_range(0.96, 1.04), "finished": false})
	_make_question()
	set_hint("Tap the right answer to BOOST!")

func setup_demo() -> void:
	total_score = 860
	score = 860
	player_prog = 46.0
	boost_vel = 2.6
	stall_timer = 0.0
	streak = 3
	best_streak = 4
	correct_count = 11
	race_time = 21.0
	countdown = 0.0
	scroll = 46.0
	ai = [
		{"name": "RUBY", "color": Color("#e63946"), "lane": 0, "prog": 51.0, "speed": 2.7, "finished": false},
		{"name": "BOLT", "color": Color("#4361ee"), "lane": 2, "prog": 42.0, "speed": 2.9, "finished": false},
		{"name": "MINT", "color": Color("#2ec4b6"), "lane": 3, "prog": 38.0, "speed": 3.0, "finished": false},
	]
	question_text = "7 x 8 = ?"
	correct_value = 56
	answers = [54, 56, 63]
	correct_idx = 1
	picked = -1

func _make_question() -> void:
	var lo := 2
	var hi := 5
	if level == 2:
		lo = 3
		hi = 7
	elif level == 3:
		lo = 4
		hi = 9
	elif level >= 4:
		lo = 6
		hi = 12
	var a := rng.randi_range(lo, hi)
	var b := rng.randi_range(3, 9 + mini(level, 3))
	correct_value = a * b
	question_text = str(a) + " x " + str(b) + " = ?"
	var wrongs: Array = []
	var cands := [a * (b + 1), a * (b - 1), (a + 1) * b, (a - 1) * b, correct_value + 10, correct_value - 10, correct_value + a + b]
	cands.shuffle()
	for cand in cands:
		var v := int(cand)
		if v != correct_value and v > 0 and not wrongs.has(v):
			wrongs.append(v)
		if wrongs.size() >= 2:
			break
	var extra := 2
	while wrongs.size() < 2:
		if not wrongs.has(correct_value + extra):
			wrongs.append(correct_value + extra)
		extra += 1
	answers = [correct_value, wrongs[0], wrongs[1]]
	answers.shuffle()
	correct_idx = answers.find(correct_value)
	picked = -1

func _position() -> int:
	var pos := 1
	for car in ai:
		if float(car["prog"]) > player_prog:
			pos += 1
	return pos

func _answer(idx: int) -> void:
	if picked >= 0 or finished or countdown > 0.0:
		return
	picked = idx
	reveal_timer = 0.45
	if idx == correct_idx:
		streak += 1
		best_streak = maxi(best_streak, streak)
		correct_count += 1
		var turbo := streak >= 3
		boost_vel += 4.4 if turbo else 3.0
		stall_timer = 0.0
		var gain := 60 + (streak - 1) * 25 + (80 if turbo else 0)
		add_score(gain)
		total_score = score
		play_sfx("shoot", 1.5 if turbo else 1.15)
		floater(Vector2(W * 0.375, track_y() + 60.0 * S), "TURBO!" if turbo else "BOOST!", col("accent2") if turbo else col("accent"))
		burst(Vector2(W * 0.375, player_screen_y() + 80.0 * S), col("accent2"), 16, 260.0)
	else:
		streak = 0
		boost_vel = 0.0
		stall_timer = 1.2
		add_shake(7.0)
		play_sfx("hit", 0.7)
		set_hint("Stalled! " + question_text.replace("?", str(correct_value)))

func _finish_race() -> void:
	if finished:
		return
	finished = true
	var pos := _position()
	var place_names := ["1st", "2nd", "3rd", "4th"]
	if pos <= 2:
		var bonus := 600 if pos == 1 else 300
		add_score(bonus + best_streak * 30)
		total_score = score
		finish_game(true, "You finished " + place_names[pos - 1] + " in " + str(int(race_time)) + " seconds with " + str(correct_count) + " correct answers and a best streak of " + str(best_streak) + ". Podium power!", "Champion!" if pos == 1 else "Podium Finish!")
	else:
		finish_game(false, "You finished " + place_names[pos - 1] + " with " + str(correct_count) + " correct answers. Build streaks for TURBO boosts and take the podium next race!", "Race Over")

func game_update(delta: float) -> void:
	if finished:
		return
	if countdown > 0.0:
		countdown -= delta
		return
	race_time += delta
	if picked >= 0:
		reveal_timer -= delta
		if reveal_timer <= 0.0:
			_make_question()
	# player physics: cruise + decaying boost, stall kills both
	var cruise := 1.15
	if stall_timer > 0.0:
		stall_timer -= delta
		cruise = 0.0
	boost_vel *= exp(-0.72 * delta)
	player_prog += (cruise + boost_vel) * delta
	scroll = player_prog
	# AI pace with a touch of rubber-banding so races stay close
	var ai_finished := 0
	for car in ai:
		if bool(car["finished"]):
			ai_finished += 1
			continue
		var gap := float(car["prog"]) - player_prog
		var sp := float(car["speed"]) * (1.0 - clampf(gap * 0.006, -0.08, 0.10))
		car["prog"] = float(car["prog"]) + sp * delta
		if float(car["prog"]) >= race_len:
			car["prog"] = race_len
			car["finished"] = true
			ai_finished += 1
	if player_prog >= race_len:
		player_prog = race_len
		_finish_race()
	elif ai_finished >= 3:
		_finish_race()

func game_button(id: String) -> bool:
	if id.begins_with("ans"):
		_answer(int(id.substr(3)))
		return true
	return false

func game_key(keycode: int, pressed: bool) -> void:
	if not pressed:
		return
	match keycode:
		KEY_1:
			_answer(0)
		KEY_2:
			_answer(1)
		KEY_3:
			_answer(2)

func track_y() -> float:
	return top_y() + 118.0 * S

func track_h() -> float:
	return 500.0 * S

func lane_x(lane: int) -> float:
	var tw := W - 2.0 * margin()
	return margin() + tw * (float(lane) + 0.5) / 4.0

func player_screen_y() -> float:
	return track_y() + track_h() * 0.68

func prog_to_y(prog: float) -> float:
	return player_screen_y() - (prog - player_prog) * 26.0 * S

func _draw_car(c: Vector2, s: float, color: Color, label: String, is_player: bool) -> void:
	# top-down car, nose pointing up; s = half-length
	var w := s * 0.58
	# wheels
	for sx in [-1.0, 1.0]:
		for sy in [-0.62, 0.62]:
			rr(Rect2(c + Vector2(sx * w - s * 0.13, sy * s - s * 0.2), Vector2(s * 0.26, s * 0.4)), Color("#1a1a22"), s * 0.08)
	# body
	rr(Rect2(c - Vector2(w, s), Vector2(w * 2.0, s * 2.0)), color, s * 0.34, color.darkened(0.3), 3)
	rr(Rect2(c - Vector2(w * 0.82, s * 0.96), Vector2(w * 1.64, s * 0.5)), color.lightened(0.18), s * 0.24)
	# cabin + windscreen
	rr(Rect2(c - Vector2(w * 0.72, s * 0.34), Vector2(w * 1.44, s * 0.78)), Color("#bde0fe"), s * 0.2, Color("#5a7a99"), 2)
	rr(Rect2(c - Vector2(w * 0.72, s * 0.34), Vector2(w * 1.44, s * 0.26)), Color("#8ecae6"), s * 0.14)
	# racing stripes + spoiler
	draw_rect(Rect2(c.x - w * 0.3, c.y - s * 0.98, w * 0.22, s * 1.5), Color(1, 1, 1, 0.85))
	draw_rect(Rect2(c.x + w * 0.08, c.y - s * 0.98, w * 0.22, s * 1.5), Color(1, 1, 1, 0.85))
	rr(Rect2(c - Vector2(w * 1.05, -s * 0.82), Vector2(w * 2.1, s * 0.24)), color.darkened(0.35), s * 0.08)
	# headlights
	draw_circle(c + Vector2(-w * 0.55, -s * 0.9), s * 0.13, Color("#fff3b0"))
	draw_circle(c + Vector2(w * 0.55, -s * 0.9), s * 0.13, Color("#fff3b0"))
	if label != "":
		text_center(label, c + Vector2(0, s * 0.68), s * 0.42, Color.WHITE, w * 2.4)
	if is_player:
		draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.3, -s * 1.55), c + Vector2(s * 0.3, -s * 1.55), c + Vector2(0, -s * 1.22)]), col("accent2"))

func game_draw() -> void:
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	var y := top_y() + 78.0 * S
	var pos := _position()
	chip(Rect2(margin(), y - 26.0 * S, 220.0 * S, 52.0 * S), "POSITION  " + str(pos) + "/4", 27.0)
	var speed_kmh := int(((0.0 if stall_timer > 0.0 else 1.15) + boost_vel) * 32.0)
	chip(Rect2(W - margin() - 240.0 * S, y - 26.0 * S, 240.0 * S, 52.0 * S), str(speed_kmh) + " km/h", 27.0)
	if streak >= 2:
		chip(Rect2(W / 2.0 - 120.0 * S, y - 26.0 * S, 240.0 * S, 52.0 * S), "STREAK x" + str(streak), 27.0)
	# track
	var ty := track_y()
	var th := track_h()
	var track := Rect2(margin(), ty, W - 2.0 * margin(), th)
	rr(track, Color("#2b2d42"), 22.0 * S, Color(1, 1, 1, 0.3), 2)
	# grass verges with chequers
	for side in [0, 1]:
		var vx := margin() + (0.0 if side == 0 else track.size.x - 22.0 * S)
		for i in 14:
			var cyy := ty + float(i) * th / 14.0
			draw_rect(Rect2(vx, cyy, 22.0 * S, th / 14.0), Color("#e63946") if i % 2 == 0 else Color.WHITE)
	# lane dashes scrolling with player progress
	for div in 3:
		var dx := margin() + track.size.x * float(div + 1) / 4.0
		var off := fmod(scroll * 26.0 * S, 72.0 * S)
		for i in 9:
			var dy := ty + float(i) * 72.0 * S + off - 72.0 * S
			if dy > ty - 40.0 * S and dy < ty + th:
				rr(Rect2(dx - 5.0 * S, maxf(dy, ty + 6.0 * S), 10.0 * S, 40.0 * S), Color(1, 1, 1, 0.55), 5.0 * S)
	# start + finish lines when in view
	for mark in [[0.0, "START"], [race_len, "FINISH"]]:
		var my := prog_to_y(float(mark[0]))
		if my > ty - 30.0 * S and my < ty + th + 30.0 * S:
			var sq := 24.0 * S
			for i in int(track.size.x / sq):
				for j in 2:
					draw_rect(Rect2(margin() + float(i) * sq, my + float(j) * sq - sq, sq, sq), Color.WHITE if (i + j) % 2 == 0 else Color("#1a1a22"))
			text_center(str(mark[1]), Vector2(W / 2.0, my - 34.0 * S), 30.0 * S, Color.WHITE, 300.0 * S)
	# AI cars then player
	for car in ai:
		var cy := prog_to_y(float(car["prog"]))
		if cy > ty - 90.0 * S and cy < ty + th + 90.0 * S:
			_draw_car(Vector2(lane_x(int(car["lane"])), cy), 62.0 * S, Color(car["color"]), str(car["name"]), false)
	var py := player_screen_y()
	if boost_vel > 1.6:
		for i in 3:
			var fx := lane_x(1) + (float(i) - 1.0) * 26.0 * S
			var fl := (34.0 + boost_vel * 12.0) * S * (0.8 + 0.25 * sin(time * 30.0 + float(i) * 2.0))
			draw_colored_polygon(PackedVector2Array([Vector2(fx - 11.0 * S, py + 62.0 * S), Vector2(fx + 11.0 * S, py + 62.0 * S), Vector2(fx, py + 62.0 * S + fl)]), Color("#ff8500", 0.9))
			draw_colored_polygon(PackedVector2Array([Vector2(fx - 6.0 * S, py + 62.0 * S), Vector2(fx + 6.0 * S, py + 62.0 * S), Vector2(fx, py + 62.0 * S + fl * 0.6)]), Color("#ffd60a"))
	if stall_timer > 0.0:
		for i in 3:
			draw_circle(Vector2(lane_x(1) + (float(i) - 1.0) * 30.0 * S, py - 78.0 * S - float(i) * 8.0 * S), 13.0 * S, Color(0.75, 0.75, 0.8, 0.75))
		text_center("STALLED!", Vector2(lane_x(1), py - 118.0 * S), 30.0 * S, Color("#ff6b6b"), 260.0 * S)
	_draw_car(Vector2(lane_x(1), py), 66.0 * S, col("accent"), "YOU", true)
	if countdown > 0.0:
		var n := int(ceil(countdown / 0.53))
		rr(Rect2(W / 2.0 - 170.0 * S, ty + th * 0.36, 340.0 * S, 110.0 * S), Color(0, 0, 0, 0.55), 24.0 * S)
		text_center("READY... " + str(clampi(n, 1, 3)), Vector2(W / 2.0, ty + th * 0.36 + 55.0 * S), 48.0 * S, Color.WHITE, 330.0 * S)
	# race progress bar with car markers
	var by := ty + th + 26.0 * S
	rr(Rect2(margin(), by, W - 2.0 * margin(), 20.0 * S), Color(0, 0, 0, 0.4), 10.0 * S)
	rr(Rect2(margin(), by, (W - 2.0 * margin()) * clampf(player_prog / race_len, 0.0, 1.0), 20.0 * S), col("accent"), 10.0 * S)
	for car in ai:
		var mx := margin() + (W - 2.0 * margin()) * clampf(float(car["prog"]) / race_len, 0.0, 1.0)
		draw_circle(Vector2(mx, by + 10.0 * S), 11.0 * S, Color(car["color"]))
	draw_circle(Vector2(margin() + (W - 2.0 * margin()) * clampf(player_prog / race_len, 0.0, 1.0), by + 10.0 * S), 13.0 * S, col("accent"))
	# question panel
	var qy := by + 44.0 * S
	var qpanel := Rect2(margin(), qy, W - 2.0 * margin(), 112.0 * S)
	rr(qpanel, Color(col("panel"), 0.97), 24.0 * S, col("accent"), 3)
	text_center("SOLVE TO BOOST!", Vector2(W / 2.0, qy + 28.0 * S), 25.0 * S, Color(1, 1, 1, 0.8), qpanel.size.x - 30.0 * S)
	text_center(question_text, Vector2(W / 2.0, qy + 78.0 * S), 56.0 * S, Color.WHITE, qpanel.size.x - 30.0 * S)
	var ay := qy + 130.0 * S
	var gap := 18.0 * S
	var bw := (W - 2.0 * margin() - 2.0 * gap) / 3.0
	for i in 3:
		var btn_col: Color = [Color("#e74c3c"), Color("#3498db"), Color("#27ae60")][i]
		if picked >= 0:
			if i == correct_idx:
				btn_col = Color("#2ee66b")
			elif i == picked:
				btn_col = Color("#ff4757")
			else:
				btn_col = Color(btn_col, 0.45)
		var label := str(int(answers[i])) if i < answers.size() else "?"
		add_button("ans" + str(i), Rect2(margin() + float(i) * (bw + gap), ay, bw, 108.0 * S), label, btn_col, Color.WHITE, 52.0)
	text_center("3 in a row = TURBO   •   Wrong answer = stall", Vector2(W / 2.0, ay + 146.0 * S), 25.0 * S, Color(1, 1, 1, 0.75), W - 60.0 * S)
