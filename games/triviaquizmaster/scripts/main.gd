extends "res://scripts/framework.gd"
# Trivia Quiz Master — 10 questions, 15 seconds each, 3 lives, one 50:50 lifeline.

# [category, question, correct, wrong1, wrong2, wrong3]
const QUESTIONS := [
	["Science", "What is the chemical symbol for gold?", "Au", "Ag", "Gd", "Go"],
	["Science", "Which planet is known as the Red Planet?", "Mars", "Venus", "Jupiter", "Mercury"],
	["Science", "What gas do plants absorb from the air?", "Carbon dioxide", "Oxygen", "Nitrogen", "Helium"],
	["Science", "How many legs does a spider have?", "Eight", "Six", "Ten", "Four"],
	["Science", "What force keeps us on the ground?", "Gravity", "Magnetism", "Friction", "Inertia"],
	["Science", "At what temperature does water boil at sea level?", "100 C", "90 C", "80 C", "120 C"],
	["Geography", "What is the capital of Japan?", "Tokyo", "Kyoto", "Osaka", "Nagoya"],
	["Geography", "Which is the longest river in the world?", "The Nile", "The Amazon", "The Yangtze", "The Danube"],
	["Geography", "The Sahara is the world's largest hot what?", "Desert", "Rainforest", "Mountain range", "Lake"],
	["Geography", "Which country has the largest population?", "India", "China", "USA", "Indonesia"],
	["Geography", "Mount Everest sits on the border of Nepal and which other country?", "China", "India", "Bhutan", "Pakistan"],
	["Geography", "Which ocean is the smallest?", "Arctic Ocean", "Indian Ocean", "Atlantic Ocean", "Pacific Ocean"],
	["History", "In which year did humans first land on the Moon?", "1969", "1959", "1979", "1989"],
	["History", "The ancient Egyptians wrote in what script?", "Hieroglyphs", "Cuneiform", "Latin", "Runes"],
	["History", "Which wall fell in 1989, reuniting a European capital?", "The Berlin Wall", "Hadrian's Wall", "The Great Wall", "The Western Wall"],
	["History", "Who painted the Mona Lisa?", "Leonardo da Vinci", "Michelangelo", "Raphael", "Rembrandt"],
	["History", "The first Olympic Games were held in which country?", "Greece", "Italy", "France", "Egypt"],
	["History", "Which ship famously sank on its maiden voyage in 1912?", "Titanic", "Lusitania", "Queen Mary", "Mayflower"],
	["Arts", "How many strings does a standard guitar have?", "Six", "Four", "Five", "Seven"],
	["Arts", "Who wrote the play Romeo and Juliet?", "William Shakespeare", "Charles Dickens", "Jane Austen", "Oscar Wilde"],
	["Arts", "A group of musicians playing together is called an...?", "Orchestra", "Choir", "Quartet only", "Parade"],
	["Arts", "Which instrument has 88 keys?", "Piano", "Organ", "Harpsichord", "Accordion"],
	["Arts", "What do you call a painting of a person?", "A portrait", "A landscape", "A still life", "A mural"],
	["Sports", "How many players does a football (soccer) team field at once?", "11", "9", "10", "12"],
	["Sports", "In tennis, a score of zero is called what?", "Love", "Nil", "Duck", "Blank"],
	["Sports", "How often are the Summer Olympic Games held?", "Every 4 years", "Every 2 years", "Every 3 years", "Every 5 years"],
	["Sports", "Which sport uses a shuttlecock?", "Badminton", "Squash", "Table tennis", "Volleyball"],
	["Sports", "A marathon is approximately how many kilometres?", "42 km", "26 km", "32 km", "50 km"],
	["Nature", "What is a baby frog called?", "A tadpole", "A fry", "A cub", "A pup"],
	["Nature", "Which mammal can fly?", "The bat", "The flying squirrel", "The sugar glider", "The lemur"],
	["Nature", "How many hearts does an octopus have?", "Three", "One", "Two", "Four"],
	["Nature", "What is the fastest land animal?", "The cheetah", "The lion", "The horse", "The gazelle"],
	["Nature", "Which tree produces acorns?", "The oak", "The pine", "The birch", "The maple"],
	["Nature", "A group of wolves is called a...?", "Pack", "Herd", "Flock", "Swarm"],
	["Technology", "What does 'www' stand for in a web address?", "World Wide Web", "World Web Window", "Wide World Web", "Web World Wide"],
	["Technology", "How many bits are in a byte?", "Eight", "Four", "Sixteen", "Ten"],
	["Technology", "Which company makes the iPhone?", "Apple", "Samsung", "Google", "Nokia"],
	["Technology", "What does CPU stand for?", "Central Processing Unit", "Computer Personal Unit", "Central Program Utility", "Core Processing Utility"],
	["Food", "Sushi is a traditional dish from which country?", "Japan", "China", "Thailand", "Korea"],
	["Food", "What is the main ingredient in guacamole?", "Avocado", "Tomato", "Onion", "Pepper"],
	["Food", "Which fruit keeps the doctor away, in the saying?", "An apple", "A pear", "A banana", "An orange"],
	["Food", "What is the main ingredient in hummus?", "Chickpeas", "Lentils", "Potatoes", "Rice"],
	["General", "How many colours are in a rainbow?", "Seven", "Five", "Six", "Eight"],
	["General", "How many minutes are in two and a half hours?", "150", "130", "140", "160"],
	["General", "Which month has 28 days in a common year?", "February", "April", "June", "November"],
	["General", "What is the largest mammal in the world?", "Blue whale", "African elephant", "Giraffe", "Polar bear"],
]

var order: Array = []
var q_index: int = 0 # 0..9 within level
var answers: Array = [] # shuffled answer strings
var correct_idx: int = 0
var eliminated: Array = [false, false, false, false]
var picked: int = -1
var reveal_timer: float = 0.0
var time_left: float = 15.0
var time_total: float = 15.0
var lives: int = 3
var streak: int = 0
var correct_count: int = 0
var lifeline_used: bool = false
var total_score: int = 0
var finished: bool = false

const ANSWER_COLORS := [Color("#e74c3c"), Color("#3498db"), Color("#f39c12"), Color("#27ae60")]
const LETTERS := ["A", "B", "C", "D"]

func config() -> Dictionary:
	return {
		"title": "Trivia Quiz Master",
		"tagline": "10 questions. 15 seconds each. How sharp are you?",
		"howto": "Answer 10 questions to clear the level. You have 15 seconds per question (less on later levels) — faster correct answers earn more points, and streaks add bonuses.\n\nA wrong answer or a timeout costs one of your 3 lives. Lose all three and the show ends. The 50:50 lifeline removes two wrong answers, once per level.\n\nTap an answer, or press keys 1-4. F uses the lifeline.",
		"seed": 3005, "sfx_base": 659.3,
		"music_notes": [659.3, 784.0, 880.0, 1046.5, 880.0, 784.0],
		"palette": {"bg_top": Color("#1a1a4e"), "bg_bottom": Color("#3d1d6e"), "accent": Color("#ffd43b"), "accent2": Color("#ff6b9d"), "panel": Color("#2a2060")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 0.92, col("accent"))
	draw_circle(c, r * 0.78, Color("#2a2060"))
	text_center("?", c + Vector2(0, -r * 0.08), r * 1.25, col("accent"), r * 1.6)
	for i in 8:
		var a := i * TAU / 8.0 + time * 0.4
		draw_circle(c + Vector2(cos(a), sin(a)) * r * 1.05, r * 0.09, Color.WHITE)

func game_start() -> void:
	if level == 1:
		total_score = 0
	order.clear()
	for i in QUESTIONS.size():
		order.append(i)
	order.shuffle()
	q_index = 0
	lives = 3
	streak = 0
	correct_count = 0
	lifeline_used = false
	finished = false
	score = total_score
	_load_question()
	set_hint("Tap the correct answer — speed earns bonus points!")

func setup_demo() -> void:
	total_score = 850
	score = 850
	q_index = 3
	streak = 3
	correct_count = 3
	lives = 3
	time_left = 9.0
	_load_question()
	# eliminate one wrong answer visually via lifeline state
	lifeline_used = false

func _current() -> Array:
	return QUESTIONS[int(order[q_index % order.size()])]

func _load_question() -> void:
	var q := _current()
	answers = [q[2], q[3], q[4], q[5]]
	answers.shuffle()
	correct_idx = answers.find(q[2])
	eliminated = [false, false, false, false]
	picked = -1
	reveal_timer = 0.0
	time_total = maxf(10.0, 15.0 - float(level - 1))
	time_left = time_total

func game_update(delta: float) -> void:
	if finished:
		return
	if picked >= 0 or reveal_timer > 0.0:
		reveal_timer -= delta
		if reveal_timer <= 0.0:
			_next_question()
		return
	time_left -= delta
	if time_left <= 0.0:
		time_left = 0.0
		_answer(-1)

func _answer(idx: int) -> void:
	if picked >= 0 or finished:
		return
	picked = idx
	reveal_timer = 1.5
	if idx == correct_idx:
		streak += 1
		correct_count += 1
		var gain := 100 + int(time_left) * 10 + (streak - 1) * 25
		total_score += gain
		score = total_score
		play_sfx("match", 1.15 + float(streak) * 0.05)
		burst(Vector2(W / 2.0, H * 0.42), col("accent"), 22, 300.0)
		floater(Vector2(W / 2.0, H * 0.36), "+" + str(gain), col("accent"))
		if streak >= 3:
			set_hint(str(streak) + " in a row! Streak bonus!")
	else:
		streak = 0
		lives -= 1
		add_shake(8.0)
		play_sfx("hit", 0.8)
		if idx < 0:
			set_hint("Time's up! The answer was " + str(answers[correct_idx]))
		else:
			set_hint("Wrong — it was " + str(answers[correct_idx]))

func _next_question() -> void:
	if lives <= 0:
		finished = true
		finish_game(false, "Out of lives on question " + str(q_index + 1) + " with " + str(correct_count) + " correct. The studio audience applauds anyway!", "Show Over")
		return
	q_index += 1
	if q_index >= 10:
		finished = true
		var bonus := lives * 150
		total_score += bonus
		score = total_score
		finish_game(true, str(correct_count) + " of 10 correct with " + str(lives) + " lives to spare (+" + str(bonus) + " bonus). Quiz Master material!", "Level Cleared!")
		return
	_load_question()

func _use_lifeline() -> void:
	if lifeline_used or picked >= 0 or finished:
		return
	lifeline_used = true
	var wrong: Array = []
	for i in 4:
		if i != correct_idx:
			wrong.append(i)
	wrong.shuffle()
	eliminated[int(wrong[0])] = true
	eliminated[int(wrong[1])] = true
	play_sfx("pop", 1.35)
	set_hint("50:50 — two wrong answers removed")

func game_button(id: String) -> bool:
	if id.begins_with("ans"):
		var idx := int(id.substr(3))
		if idx >= 0 and idx < 4 and not bool(eliminated[idx]):
			_answer(idx)
		return true
	if id == "fifty":
		_use_lifeline()
		return true
	return false

func game_key(keycode: int, pressed: bool) -> void:
	if not pressed:
		return
	match keycode:
		KEY_1:
			game_button("ans0")
		KEY_2:
			game_button("ans1")
		KEY_3:
			game_button("ans2")
		KEY_4:
			game_button("ans3")
		KEY_F:
			_use_lifeline()

# ---------- drawing ----------
func _draw_heart(c: Vector2, r: float, color: Color) -> void:
	draw_circle(c + Vector2(-r * 0.42, -r * 0.3), r * 0.48, color)
	draw_circle(c + Vector2(r * 0.42, -r * 0.3), r * 0.48, color)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.88, -r * 0.05), c + Vector2(r * 0.88, -r * 0.05), c + Vector2(0, r * 1.0)]), color)

func game_draw() -> void:
	# stage curtains + spotlights
	for side in [-1.0, 1.0]:
		var x0 := 0.0 if side < 0.0 else W
		for i in 5:
			var w := (64.0 - i * 9.0) * S
			var rect := Rect2(x0 + (i * 13.0 * S if side < 0.0 else -w - i * 13.0 * S), 0, w, H)
			draw_rect(rect, Color("#8e1f3c", 0.85 - i * 0.13))
	for i in 3:
		var sx := W * (0.25 + 0.25 * i)
		var sway := sin(time * 0.7 + float(i) * 2.1) * 60.0 * S
		draw_colored_polygon(PackedVector2Array([Vector2(sx, 0), Vector2(W / 2.0 + sway - 130.0 * S, H * 0.62), Vector2(W / 2.0 + sway + 130.0 * S, H * 0.62)]), Color(1, 0.95, 0.7, 0.07))
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	# lives + streak + lifeline state row
	var y := top_y() + 92.0 * S
	for i in 3:
		_draw_heart(Vector2(margin() + 34.0 * S + i * 56.0 * S, y), 24.0 * S, Color("#ff4757") if i < lives else Color(1, 1, 1, 0.2))
	if streak >= 2:
		chip(Rect2(W / 2.0 - 110.0 * S, y - 27.0 * S, 220.0 * S, 54.0 * S), "STREAK x" + str(streak), 27.0)
	chip(Rect2(W - margin() - 250.0 * S, y - 27.0 * S, 250.0 * S, 54.0 * S), "QUESTION " + str(mini(q_index + 1, 10)) + "/10", 26.0)
	# progress dots
	for i in 10:
		var c := Vector2(W / 2.0 - 135.0 * S + i * 30.0 * S, y + 58.0 * S)
		var colr := col("accent") if i < q_index else (Color.WHITE if i == q_index else Color(1, 1, 1, 0.25))
		draw_circle(c, 10.0 * S if i == q_index else 8.0 * S, colr)
	# question card
	var q := _current()
	var card_rect := Rect2(margin() + 26.0 * S, y + 96.0 * S, W - 2.0 * margin() - 52.0 * S, 300.0 * S)
	rr(card_rect, Color(col("panel"), 0.97), 28.0 * S, col("accent"), 3)
	chip(Rect2(W / 2.0 - 130.0 * S, card_rect.position.y + 22.0 * S, 260.0 * S, 52.0 * S), str(q[0]).to_upper(), 26.0)
	draw_wrapped(str(q[1]), W / 2.0, card_rect.position.y + 140.0 * S, 40.0 * S, Color.WHITE, card_rect.size.x - 70.0 * S, 1.25)
	# timer bar + countdown
	var frac := clampf(time_left / time_total, 0.0, 1.0)
	var bar := Rect2(card_rect.position.x, card_rect.end.y + 22.0 * S, card_rect.size.x, 22.0 * S)
	rr(bar, Color(0, 0, 0, 0.4), 11.0 * S)
	var bar_col := Color("#2ee66b") if frac > 0.4 else (col("accent") if frac > 0.2 else Color("#ff4757"))
	if picked < 0:
		rr(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), bar_col, 11.0 * S)
	text_center(str(int(ceil(time_left))) + "s", Vector2(W / 2.0, bar.end.y + 36.0 * S), 30.0 * S, bar_col, 200.0 * S)
	# answers
	var ay := bar.end.y + 66.0 * S
	var bw := card_rect.size.x
	var bh := 104.0 * S
	for i in 4:
		var rect := Rect2(card_rect.position.x, ay + i * (bh + 20.0 * S), bw, bh)
		if bool(eliminated[i]):
			rr(rect, Color(1, 1, 1, 0.08), 20.0 * S, Color(1, 1, 1, 0.15), 2)
			text_center("—", rect.get_center(), 34.0 * S, Color(1, 1, 1, 0.3), bw)
			continue
		var btn_col: Color = ANSWER_COLORS[i]
		if picked >= 0:
			if i == correct_idx:
				btn_col = Color("#2ee66b")
			elif i == picked:
				btn_col = Color("#ff4757")
			else:
				btn_col = Color(ANSWER_COLORS[i], 0.45)
		add_button("ans" + str(i), rect, LETTERS[i] + "   " + str(answers[i]), btn_col, Color.WHITE, 34.0)
	# lifeline button
	var ly := ay + 4.0 * (bh + 20.0 * S) + 8.0 * S
	var lw := minf(380.0 * S, bw)
	if lifeline_used:
		chip(Rect2(W / 2.0 - lw / 2.0, ly, lw, 64.0 * S), "50:50 USED", 28.0)
	else:
		add_button("fifty", Rect2(W / 2.0 - lw / 2.0, ly, lw, 64.0 * S), "50:50 LIFELINE", col("accent2"), Color.WHITE, 30.0)
