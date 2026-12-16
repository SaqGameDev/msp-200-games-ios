extends "res://scripts/framework.gd"
# Math Sprint Challenge — fast arithmetic, 12 questions, 3 lives, streak bonuses.

var question_text: String = ""
var answers: Array = []
var correct_idx: int = 0
var correct_value: int = 0
var picked: int = -1
var reveal_timer: float = 0.0
var time_left: float = 12.0
var time_total: float = 12.0
var q_index: int = 0
var total_q: int = 12
var lives: int = 3
var streak: int = 0
var best_streak: int = 0
var correct_count: int = 0
var total_score: int = 0
var finished: bool = false
var op_symbol: String = "+"
var floaters_bg: Array = []

const ANSWER_COLORS := [Color("#e74c3c"), Color("#3498db"), Color("#f39c12"), Color("#27ae60")]
const LETTERS := ["A", "B", "C", "D"]

func config() -> Dictionary:
	return {
		"title": "Math Sprint Challenge",
		"tagline": "12 questions. Beat the clock. Keep the streak alive!",
		"howto": "Solve each sum and tap the correct answer before the timer bar empties. Faster answers earn more points, and every answer in a streak adds a bonus.\n\nA wrong answer or a timeout costs one of your 3 lives. Survive all 12 questions to clear the level.\n\nHigher levels bring bigger numbers, multiplication, division and two-step sums with less time. Tap an answer, or press keys 1-4.",
		"seed": 3101, "sfx_base": 587.3,
		"music_notes": [587.3, 739.99, 880.0, 1174.7, 880.0, 739.99],
		"palette": {"bg_top": Color("#123a7a"), "bg_bottom": Color("#0b9bb5"), "accent": Color("#ffd60a"), "accent2": Color("#ff6b9d"), "panel": Color("#163a6e")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	rr(Rect2(c - Vector2(r * 0.78, r * 0.92), Vector2(r * 1.56, r * 1.84)), Color("#163a6e"), r * 0.22, col("accent"), 4)
	rr(Rect2(c + Vector2(-r * 0.58, -r * 0.72), Vector2(r * 1.16, r * 0.42)), Color("#b8fff1"), r * 0.1)
	text_center("7x8", c + Vector2(0, -r * 0.51), r * 0.42, Color("#163a6e"), r * 1.2)
	var keys := ["+", "-", "x", "÷", "=", "?"]
	var kcols := [Color("#e74c3c"), Color("#3498db"), Color("#f39c12"), Color("#27ae60"), col("accent"), col("accent2")]
	for i in 6:
		var kx := c.x - r * 0.52 + float(i % 3) * r * 0.52
		var ky := c.y + r * 0.02 + float(i / 3) * r * 0.48
		rr(Rect2(Vector2(kx, ky) - Vector2(r * 0.21, r * 0.19), Vector2(r * 0.42, r * 0.38)), kcols[i], r * 0.1)
		text_center(keys[i], Vector2(kx, ky), r * 0.4, Color.WHITE, r * 0.5)

func game_start() -> void:
	if level == 1:
		total_score = 0
	q_index = 0
	lives = 3
	streak = 0
	best_streak = 0
	correct_count = 0
	finished = false
	score = total_score
	floaters_bg.clear()
	var syms := ["+", "-", "x", "÷", "=", "7", "3", "9", "%", "π"]
	for i in 16:
		floaters_bg.append({"p": Vector2(rng.randf() * W, rng.randf() * H), "s": syms[i % syms.size()], "v": rng.randf_range(14.0, 38.0), "sz": rng.randf_range(30.0, 58.0)})
	_make_question()
	set_hint("Tap the right answer — speed earns bonus points!")

func setup_demo() -> void:
	total_score = 940
	score = 940
	q_index = 5
	streak = 4
	best_streak = 4
	correct_count = 5
	lives = 3
	question_text = "7 x 8 = ?"
	op_symbol = "x"
	correct_value = 56
	answers = [48, 56, 54, 63]
	correct_idx = 1
	picked = -1
	reveal_timer = 0.0
	time_total = 11.0
	time_left = 7.5

func _make_question() -> void:
	var a := 0
	var b := 0
	var ops: Array = ["+", "-"]
	if level >= 2:
		ops.append("x")
	if level >= 3:
		ops.append("÷")
	var op: String = ops[rng.randi_range(0, ops.size() - 1)]
	var two_step := level >= 4 and rng.randf() < 0.45
	match op:
		"+":
			var hi := 20 + level * 18
			a = rng.randi_range(3, hi)
			b = rng.randi_range(3, hi)
			correct_value = a + b
		"-":
			var hi2 := 25 + level * 20
			a = rng.randi_range(10, hi2)
			b = rng.randi_range(2, a - 1)
			correct_value = a - b
		"x":
			a = rng.randi_range(3, 6 + level * 2)
			b = rng.randi_range(3, 9 + level)
			correct_value = a * b
		"÷":
			b = rng.randi_range(3, 6 + level)
			correct_value = rng.randi_range(3, 9 + level)
			a = b * correct_value
	op_symbol = op
	question_text = str(a) + " " + op + " " + str(b) + " = ?"
	if two_step:
		var c := rng.randi_range(2, 15)
		if rng.randf() < 0.5:
			question_text = str(a) + " " + op + " " + str(b) + " + " + str(c) + " = ?"
			correct_value += c
		else:
			question_text = str(a) + " " + op + " " + str(b) + " - " + str(c) + " = ?"
			correct_value -= c
	# plausible wrong answers
	var wrongs: Array = []
	var candidates := [correct_value + 1, correct_value - 1, correct_value + 2, correct_value - 2,
		correct_value + 10, correct_value - 10, correct_value + a, correct_value - b,
		_swap_digits(correct_value), correct_value + rng.randi_range(3, 9), correct_value - rng.randi_range(3, 9)]
	candidates.shuffle()
	for cand in candidates:
		var v := int(cand)
		if v != correct_value and not wrongs.has(v) and v >= 0:
			wrongs.append(v)
		if wrongs.size() >= 3:
			break
	var extra := 3
	while wrongs.size() < 3:
		if not wrongs.has(correct_value + extra):
			wrongs.append(correct_value + extra)
		extra += 1
	answers = [correct_value, wrongs[0], wrongs[1], wrongs[2]]
	answers.shuffle()
	correct_idx = answers.find(correct_value)
	picked = -1
	reveal_timer = 0.0
	time_total = maxf(6.0, 13.0 - float(level) * 1.0)
	time_left = time_total

func _swap_digits(v: int) -> int:
	if v < 10 or v > 99:
		return v + 11
	return (v % 10) * 10 + v / 10

func game_update(delta: float) -> void:
	for f in floaters_bg:
		var p: Vector2 = f["p"]
		p.y -= float(f["v"]) * delta * S
		if p.y < -60.0 * S:
			p.y = H + 60.0 * S
			p.x = rng.randf() * W
		f["p"] = p
	if finished:
		return
	if picked >= 0:
		reveal_timer -= delta
		if reveal_timer <= 0.0:
			_next()
		return
	time_left -= delta
	if time_left <= 0.0:
		time_left = 0.0
		_answer(-1)

func _answer(idx: int) -> void:
	if picked >= 0 or finished:
		return
	picked = idx
	reveal_timer = 1.1
	if idx == correct_idx:
		streak += 1
		best_streak = maxi(best_streak, streak)
		correct_count += 1
		var gain := 80 + int(time_left * 12.0) + (streak - 1) * 30
		total_score += gain
		score = total_score
		play_sfx("match", 1.1 + float(streak) * 0.06)
		burst(Vector2(W / 2.0, H * 0.34), col("accent"), 24, 320.0)
		floater(Vector2(W / 2.0, H * 0.30), "+" + str(gain), col("accent"))
		if streak >= 3:
			set_hint(str(streak) + " in a row! Streak bonus growing!")
	else:
		streak = 0
		lives -= 1
		add_shake(9.0)
		play_sfx("hit", 0.8)
		if idx < 0:
			set_hint("Time's up! The answer was " + str(correct_value))
		else:
			set_hint("Not quite — it was " + str(correct_value))

func _next() -> void:
	if lives <= 0:
		finished = true
		finish_game(false, "Out of lives on question " + str(q_index + 1) + " with " + str(correct_count) + " correct and a best streak of " + str(best_streak) + ". Warm up those mental muscles and sprint again!", "Sprint Over")
		return
	q_index += 1
	if q_index >= total_q:
		finished = true
		var bonus := lives * 150 + best_streak * 25
		total_score += bonus
		score = total_score
		finish_game(true, str(correct_count) + " of " + str(total_q) + " correct, best streak " + str(best_streak) + ", " + str(lives) + " lives to spare (+" + str(bonus) + " bonus). Lightning maths!", "Level Cleared!")
		return
	_make_question()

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
		KEY_4:
			_answer(3)

func _draw_heart(c: Vector2, r: float, color: Color) -> void:
	draw_circle(c + Vector2(-r * 0.42, -r * 0.3), r * 0.48, color)
	draw_circle(c + Vector2(r * 0.42, -r * 0.3), r * 0.48, color)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.88, -r * 0.05), c + Vector2(r * 0.88, -r * 0.05), c + Vector2(0, r * 1.0)]), color)

func game_draw() -> void:
	# drifting maths symbols + finish-line chequers at the bottom
	for f in floaters_bg:
		text_center(str(f["s"]), Vector2(f["p"]), float(f["sz"]) * S, Color(1, 1, 1, 0.13), 90.0 * S)
	var sq := 36.0 * S
	var rows_y := H - 2.0 * sq
	for i in int(W / sq) + 1:
		for j in 2:
			if (i + j) % 2 == 0:
				draw_rect(Rect2(i * sq, rows_y + j * sq, sq, sq), Color(1, 1, 1, 0.16))
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	var y := top_y() + 92.0 * S
	for i in 3:
		_draw_heart(Vector2(margin() + 34.0 * S + i * 56.0 * S, y), 24.0 * S, Color("#ff4757") if i < lives else Color(1, 1, 1, 0.2))
	if streak >= 2:
		chip(Rect2(W / 2.0 - 118.0 * S, y - 27.0 * S, 236.0 * S, 54.0 * S), "STREAK x" + str(streak), 27.0)
	chip(Rect2(W - margin() - 236.0 * S, y - 27.0 * S, 236.0 * S, 54.0 * S), "SUM " + str(mini(q_index + 1, total_q)) + "/" + str(total_q), 26.0)
	for i in total_q:
		var c := Vector2(W / 2.0 - float(total_q - 1) * 17.0 * S + i * 34.0 * S, y + 58.0 * S)
		var dot_col := col("accent") if i < q_index else (Color.WHITE if i == q_index else Color(1, 1, 1, 0.25))
		draw_circle(c, 10.0 * S if i == q_index else 8.0 * S, dot_col)
	# question card
	var card := Rect2(margin() + 20.0 * S, y + 96.0 * S, W - 2.0 * margin() - 40.0 * S, 272.0 * S)
	rr(card, Color(col("panel"), 0.97), 28.0 * S, col("accent"), 3)
	chip(Rect2(W / 2.0 - 150.0 * S, card.position.y + 22.0 * S, 300.0 * S, 52.0 * S), "SOLVE IT FAST!", 26.0)
	var qsize := 92.0 * S if question_text.length() <= 11 else 72.0 * S
	text_center(question_text, Vector2(W / 2.0, card.position.y + 168.0 * S), qsize, Color.WHITE, card.size.x - 40.0 * S)
	# timer bar
	var frac := clampf(time_left / time_total, 0.0, 1.0)
	var bar := Rect2(card.position.x, card.end.y + 24.0 * S, card.size.x, 24.0 * S)
	rr(bar, Color(0, 0, 0, 0.4), 12.0 * S)
	var bar_col := Color("#2ee66b") if frac > 0.4 else (col("accent") if frac > 0.2 else Color("#ff4757"))
	if picked < 0 and frac > 0.01:
		rr(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), bar_col, 12.0 * S)
	text_center(str(int(ceil(time_left))) + "s", Vector2(W / 2.0, bar.end.y + 38.0 * S), 32.0 * S, bar_col, 200.0 * S)
	# answers 2x2
	var ay := bar.end.y + 72.0 * S
	var gap := 22.0 * S
	var bw := (card.size.x - gap) / 2.0
	var bh := 150.0 * S
	for i in 4:
		var rect := Rect2(card.position.x + float(i % 2) * (bw + gap), ay + float(i / 2) * (bh + gap), bw, bh)
		var btn_col: Color = ANSWER_COLORS[i]
		if picked >= 0:
			if i == correct_idx:
				btn_col = Color("#2ee66b")
			elif i == picked:
				btn_col = Color("#ff4757")
			else:
				btn_col = Color(ANSWER_COLORS[i], 0.45)
		var label: String = LETTERS[i] + "   " + str(int(answers[i])) if i < answers.size() else LETTERS[i]
		add_button("ans" + str(i), rect, label, btn_col, Color.WHITE, 52.0)
	var tip_y := ay + 2.0 * bh + gap + 44.0 * S
	if tip_y < bottom_y() - 120.0 * S:
		text_center("Streaks add +30 each step — don't break the chain!", Vector2(W / 2.0, tip_y), 26.0 * S, Color(1, 1, 1, 0.75), W - 80.0 * S)
