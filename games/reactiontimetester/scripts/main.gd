extends "res://scripts/framework.gd"
# Reaction Time Tester — wait for green, choice reaction, moving-target timing.

var round_no: int = 1
var results: Array = [] # ms per round (int)
var phase: String = "wait" # wait, go, result
var phase_timer: float = 0.0
var go_elapsed: float = 0.0
var round_type: String = "wait" # wait, choice, moving
var lit_side: int = 0 # 0 left, 1 right (choice)
var orb_x: float = 0.0
var orb_dir: float = 1.0
var last_ms: int = -1
var last_note: String = ""
var false_starts: int = 0

const ROUNDS := 5

func config() -> Dictionary:
	return {
		"title": "Reaction Time Tester",
		"tagline": "Wait for green… then TAP! How fast are your reflexes?",
		"howto": "Each level has 5 rounds. The panel stays red for a random moment — tap the instant it turns green. Tap too early and it's a false start with a time penalty!\n\nFrom level 2, choice rounds light up only the LEFT or RIGHT side — tap the lit side. From level 4, moving-target rounds ask you to tap when the orb crosses the glowing zone.\n\nYour average must beat the level target to pass. Grades run from Sleepy to Lightning!",
		"seed": 15979, "sfx_base": 659.3,
		"music_notes": [659.3, 783.99, 987.77, 783.99, 659.3, 587.3],
		"palette": {"bg_top": Color("#0f172a"), "bg_bottom": Color("#164e63"), "accent": Color("#22c55e"), "accent2": Color("#facc15"), "panel": Color("#155e75")},
		"over_demo": "Average just over the target. Shake out your fingers and retry!",
	}

func target_avg() -> int:
	return maxi(215, 385 - (level - 1) * 28)

func draw_emblem(c: Vector2, r: float) -> void:
	# lightning bolt
	var pts := PackedVector2Array([
		c + Vector2(r * 0.18, -r * 1.0), c + Vector2(-r * 0.55, r * 0.18),
		c + Vector2(-r * 0.05, r * 0.18), c + Vector2(-r * 0.22, r * 1.0),
		c + Vector2(r * 0.58, -r * 0.22), c + Vector2(r * 0.05, -r * 0.22)])
	draw_colored_polygon(pts, Color("#facc15"))
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[4], pts[5], pts[0]]), Color.WHITE, r * 0.06)

func game_start() -> void:
	round_no = 1
	results.clear()
	false_starts = 0
	last_ms = -1
	last_note = ""
	_begin_round()
	set_hint("Wait for green… then tap as fast as you can!")

func _round_type_for(r: int) -> String:
	if level >= 4 and r == 3:
		return "moving"
	if level >= 2 and r >= 4:
		return "choice"
	if level >= 5 and r == 2:
		return "choice"
	return "wait"

func _begin_round() -> void:
	round_type = _round_type_for(round_no)
	phase = "wait"
	phase_timer = rng.randf_range(1.1, 3.2)
	go_elapsed = 0.0
	lit_side = rng.randi_range(0, 1)
	orb_x = panel_rect().position.x + 60.0 * S
	orb_dir = 1.0

func setup_demo() -> void:
	score = 620
	round_no = 3
	results = [248, 271]
	last_ms = 271
	last_note = "Sharp!"
	round_type = "wait"
	phase = "go"
	go_elapsed = 0.05

func panel_rect() -> Rect2:
	return Rect2(margin(), H * 0.24, W - 2.0 * margin(), H * 0.44)

func game_update(delta: float) -> void:
	match phase:
		"wait":
			phase_timer -= delta
			if phase_timer <= 0.0:
				phase = "go"
				go_elapsed = 0.0
				play_sfx("match", 1.5)
		"go":
			go_elapsed += delta
			if round_type == "moving":
				var rect: Rect2 = panel_rect()
				var speed: float = (420.0 + 45.0 * float(level)) * S
				orb_x += orb_dir * speed * delta
				if orb_x > rect.end.x - 50.0 * S:
					orb_x = rect.end.x - 50.0 * S
					orb_dir = -1.0
				elif orb_x < rect.position.x + 50.0 * S:
					orb_x = rect.position.x + 50.0 * S
					orb_dir = 1.0
			if go_elapsed > 6.0:
				_record(800, "Too slow — timed out!")
		"result":
			phase_timer -= delta
			if phase_timer <= 0.0:
				if round_no >= ROUNDS:
					_finish_level()
				else:
					round_no += 1
					_begin_round()

func _grade(ms: int) -> String:
	if ms < 200:
		return "LIGHTNING!"
	if ms < 260:
		return "Sharp!"
	if ms < 330:
		return "Quick"
	if ms < 430:
		return "Steady"
	return "Sleepy…"

func _record(ms: int, note: String) -> void:
	ms = clampi(ms, 80, 900)
	results.append(ms)
	last_ms = ms
	last_note = note
	var pts: int = maxi(10, 520 - ms)
	add_score(pts)
	phase = "result"
	phase_timer = 1.5
	floater(Vector2(W / 2.0, H * 0.20), "+" + str(pts), col("accent2"))

func _false_start() -> void:
	false_starts += 1
	play_sfx("hit", 0.7)
	add_shake(6.0)
	_record(target_avg() + 220, "FALSE START! Penalty time recorded.")

func game_press(pos: Vector2) -> void:
	if phase == "result":
		return
	if not panel_rect().has_point(pos):
		return
	if phase == "wait":
		_false_start()
		return
	# phase == go
	var ms: int = int(round(go_elapsed * 1000.0))
	match round_type:
		"choice":
			var side: int = 0 if pos.x < W / 2.0 else 1
			if side == lit_side:
				play_sfx("coin", 1.3)
				burst(pos, col("accent"), 18, 300.0)
				_record(ms, _grade(ms))
			else:
				play_sfx("hit", 0.8)
				add_shake(5.0)
				_record(ms + 200, "Wrong side! +200 ms penalty.")
		"moving":
			var rect: Rect2 = panel_rect()
			var err: float = absf(orb_x - W / 2.0) / S
			var zone_half: float = 70.0
			var equiv: int = int(165.0 + err * 1.1)
			if err <= zone_half:
				play_sfx("coin", 1.35)
				burst(Vector2(orb_x, rect.get_center().y), col("accent"), 22, 320.0)
				_record(equiv, "In the zone! " + _grade(equiv))
			else:
				play_sfx("bounce", 0.8)
				_record(equiv + 120, "Missed the zone by " + str(int(err - zone_half)) + " px.")
		_:
			play_sfx("coin", 1.3)
			burst(pos, col("accent"), 18, 300.0)
			_record(ms, _grade(ms))

func _average() -> int:
	if results.is_empty():
		return 0
	var total: int = 0
	for r in results:
		total += int(r)
	return int(round(float(total) / float(results.size())))

func _best() -> int:
	var b: int = 9999
	for r in results:
		b = mini(b, int(r))
	return b if b != 9999 else 0

func _finish_level() -> void:
	var avg: int = _average()
	var msg: String = "Average " + str(avg) + " ms • Best " + str(_best()) + " ms • Target " + str(target_avg()) + " ms. Grade: " + _grade(avg)
	if false_starts > 0:
		msg += " (" + str(false_starts) + " false start" + ("s" if false_starts > 1 else "") + ")"
	if avg <= target_avg():
		add_score(300)
		finish_game(true, msg, "Reflexes Pass!")
	else:
		finish_game(false, msg + " — just over. Try again!", "Too Slow")

func game_draw() -> void:
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	var info_y: float = top_y() + 92.0 * S
	chip(Rect2(W / 2.0 - 290.0 * S, info_y - 26.0 * S, 580.0 * S, 52.0 * S),
		"Round " + str(mini(round_no, ROUNDS)) + "/" + str(ROUNDS) + "   •   Target avg ≤ " + str(target_avg()) + " ms", 25.0)
	# round dots with times
	for i in ROUNDS:
		var cx: float = W / 2.0 + float(i - 2) * 118.0 * S
		var done: bool = i < results.size()
		draw_circle(Vector2(cx, info_y + 58.0 * S), 26.0 * S, col("accent") if done else Color(1, 1, 1, 0.18))
		var label: String = str(int(results[i])) if done else str(i + 1)
		text_center(label, Vector2(cx, info_y + 58.0 * S), 21.0 * S, Color.WHITE, 90.0 * S)
	# main panel
	var rect: Rect2 = panel_rect()
	var body: Color = Color("#7f1d1d")
	var big: String = "WAIT…"
	var sub: String = "Tap the instant it turns green"
	if phase == "go":
		body = Color("#15803d")
		big = "TAP!"
		sub = ""
		if round_type == "choice":
			big = "◀ TAP LEFT" if lit_side == 0 else "TAP RIGHT ▶"
			sub = "Only the lit side counts!"
		elif round_type == "moving":
			big = "TAP IN THE ZONE"
			sub = "Stop the orb inside the glowing band"
	elif phase == "result":
		body = Color("#155e75")
		big = str(last_ms) + " ms"
		sub = last_note
	rr(Rect2(rect.position + Vector2(0, 6.0 * S), rect.size), Color(0, 0, 0, 0.35), 36.0 * S)
	rr(rect, body, 36.0 * S, Color(1, 1, 1, 0.4), 3)
	if phase == "go" and round_type == "choice":
		var half: Rect2 = Rect2(rect.position.x + (rect.size.x / 2.0 if lit_side == 1 else 0.0), rect.position.y, rect.size.x / 2.0, rect.size.y)
		rr(half.grow(-10.0 * S), Color(1, 1, 1, 0.28), 30.0 * S)
		draw_line(Vector2(W / 2.0, rect.position.y + 16.0 * S), Vector2(W / 2.0, rect.end.y - 16.0 * S), Color(1, 1, 1, 0.6), 3.0 * S)
	if round_type == "moving" and phase != "result":
		var cy: float = rect.get_center().y + 60.0 * S
		rr(Rect2(W / 2.0 - 70.0 * S, cy - 74.0 * S, 140.0 * S, 148.0 * S), Color(col("accent2"), 0.35), 18.0 * S, col("accent2"), 3)
		draw_line(Vector2(rect.position.x + 40.0 * S, cy), Vector2(rect.end.x - 40.0 * S, cy), Color(1, 1, 1, 0.35), 4.0 * S)
		if phase == "go":
			draw_circle(Vector2(orb_x, cy), 42.0 * S, Color.WHITE)
			draw_circle(Vector2(orb_x, cy), 30.0 * S, col("accent2"))
	text_center(big, rect.get_center() + Vector2(0, -30.0 * S), 76.0 * S, Color.WHITE, rect.size.x - 30.0 * S)
	if sub != "":
		text_center(sub, rect.get_center() + Vector2(0, 44.0 * S), 28.0 * S, Color(1, 1, 1, 0.9), rect.size.x - 40.0 * S)
	# stats below
	var sy: float = rect.end.y + 58.0 * S
	if results.size() > 0:
		text_center("Average " + str(_average()) + " ms   •   Best " + str(_best()) + " ms   •   " + _grade(_average()),
			Vector2(W / 2.0, sy), 30.0 * S, Color.WHITE, W - 2.0 * margin())
	else:
		text_center("False starts add a penalty time — patience pays!", Vector2(W / 2.0, sy), 27.0 * S, Color(1, 1, 1, 0.85), W - 2.0 * margin())
	var hint2: String = "Round type: " + ("Choice reaction" if round_type == "choice" else ("Moving target" if round_type == "moving" else "Wait for green"))
	chip(Rect2(W / 2.0 - 200.0 * S, sy + 36.0 * S, 400.0 * S, 50.0 * S), hint2, 24.0)
