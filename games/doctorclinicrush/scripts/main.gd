extends "res://scripts/framework.gd"
# Doctor Clinic Rush — match each patient's symptom to the right treatment before patience runs out.
# Light-hearted cartoon matching game; not medical advice.

# [symptom, treatment, icon kind]
const CASES := [
	["High fever", "Cool compress", "fever"],
	["Sneezing fits", "Allergy drops", "sneeze"],
	["Scraped knee", "Bandage", "bandage"],
	["Toothache", "Dental check", "tooth"],
	["Itchy eyes", "Eye drops", "eye"],
	["Earache", "Ear drops", "ear"],
	["Tummy rumbles", "Warm soup", "tummy"],
	["Sore throat", "Honey tea", "throat"],
	["Dizzy spells", "Sit & rest", "dizzy"],
	["Sunburn", "Aloe cream", "sun"],
	["Hiccups", "Glass of water", "hiccup"],
	["Stiff neck", "Warm towel", "neck"],
]
const NAMES := ["Alex", "Priya", "Sam", "Maya", "Leo", "Nina", "Omar", "Zoe", "Ben", "Ivy", "Max", "Luna"]
const SKIN := [Color("#f2c29b"), Color("#c68642"), Color("#8d5524"), Color("#ffdbac"), Color("#e0ac69")]
const HAIR := [Color("#3a2a20"), Color("#14100e"), Color("#8a5a2b"), Color("#d9d9d9"), Color("#b5502a")]
const SHIRTS := [Color("#ff8fab"), Color("#4cc9f0"), Color("#ffd60a"), Color("#95e06c"), Color("#b8b8ff"), Color("#ffa94d")]

var queue: Array = [] # patient dicts
var patient: Dictionary = {}
var options: Array = [] # treatment strings
var correct_idx: int = 0
var patience: float = 24.0
var patience_max: float = 24.0
var treated: int = 0
var quota: int = 8
var strikes: int = 0
var combo: int = 0
var total_score: int = 0
var finished: bool = false
var reveal_t: float = 0.0
var picked: int = -1
var was_correct: bool = false

func config() -> Dictionary:
	return {
		"title": "Doctor Clinic Rush",
		"tagline": "Match the symptom, treat the queue, beat the clock!",
		"howto": "Patients arrive with a symptom shown in the bubble above their head. Tap the treatment that matches it from the three options.\n\nCorrect treatments earn points and build your combo. A wrong pick costs precious patience, and if the patience bar empties the patient leaves — three departures and the clinic closes for the day.\n\nTreat the quota of patients to clear the level. The queue gets longer and patience shorter each level. Keys 1-3 pick a treatment. A light-hearted cartoon game, not medical advice.",
		"seed": 4515, "sfx_base": 659.3,
		"music_notes": [659.3, 587.3, 523.3, 587.3, 659.3, 784.0],
		"palette": {"bg_top": Color("#0f5e68"), "bg_bottom": Color("#39b5a8"), "accent": Color("#ff6b6b"), "accent2": Color("#ffd93d"), "panel": Color("#0c4a52")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 0.98, Color("#eafffa"))
	# medical cross badge
	rr(Rect2(c + Vector2(-r * 0.20, -r * 0.62), Vector2(r * 0.40, r * 1.24)), col("accent"), r * 0.10)
	rr(Rect2(c + Vector2(-r * 0.62, -r * 0.20), Vector2(r * 1.24, r * 0.40)), col("accent"), r * 0.10)
	# stethoscope curve
	draw_arc(c + Vector2(0, r * 0.18), r * 0.78, PI * 0.15, PI * 0.85, 28, Color("#0c4a52"), r * 0.09)
	draw_circle(c + Vector2(r * 0.72, r * 0.52), r * 0.20, Color("#0c4a52"))
	draw_circle(c + Vector2(r * 0.72, r * 0.52), r * 0.11, col("accent2"))
	draw_circle(c + Vector2(-r * 0.72, r * 0.52), r * 0.13, Color("#0c4a52"))

func game_start() -> void:
	if level == 1:
		total_score = 0
	score = total_score
	quota = 6 + level * 2
	treated = 0
	strikes = 0
	combo = 0
	finished = false
	reveal_t = 0.0
	queue.clear()
	for i in quota + 3:
		queue.append(_make_patient())
	_next_patient()
	set_hint("Match the symptom to the right treatment!")

func setup_demo() -> void:
	total_score = 820
	score = 820
	treated = 4
	combo = 4
	patience = patience_max * 0.68
	hint_timer = 0.0

func _make_patient() -> Dictionary:
	return {"case": rng.randi_range(0, CASES.size() - 1),
		"name": NAMES[rng.randi_range(0, NAMES.size() - 1)],
		"skin": SKIN[rng.randi_range(0, SKIN.size() - 1)],
		"hair": HAIR[rng.randi_range(0, HAIR.size() - 1)],
		"shirt": SHIRTS[rng.randi_range(0, SHIRTS.size() - 1)]}

func _next_patient() -> void:
	if queue.is_empty():
		queue.append(_make_patient())
	patient = queue.pop_front()
	var case_i := int(patient["case"])
	var wrong: Array = []
	for i in CASES.size():
		if i != case_i:
			wrong.append(i)
	wrong.shuffle()
	options = [CASES[case_i][1], CASES[int(wrong[0])][1], CASES[int(wrong[1])][1]]
	options.shuffle()
	correct_idx = options.find(CASES[case_i][1])
	picked = -1
	reveal_t = 0.0
	patience_max = maxf(13.0, 27.0 - float(level) * 2.0)
	patience = patience_max

func game_update(delta: float) -> void:
	if finished:
		return
	if reveal_t > 0.0:
		reveal_t -= delta
		if reveal_t <= 0.0:
			if treated >= quota:
				finished = true
				var bonus := (3 - strikes) * 120
				total_score += bonus
				score = total_score
				finish_game(true, str(treated) + " patients treated with a smile (+" + str(bonus) + " clinic bonus). Waiting room: empty!", "Clinic Cleared!")
			elif strikes >= 3:
				finished = true
				finish_game(false, "The waiting room gave up. Treated " + str(treated) + " of " + str(quota) + " — the clinic closes for the day.", "Clinic Closed")
			else:
				_next_patient()
		return
	patience -= delta
	if patience <= 0.0:
		strikes += 1
		combo = 0
		picked = -2
		was_correct = false
		reveal_t = 1.3
		play_sfx("lose", 1.5)
		add_shake(6.0)
		floater(Vector2(W / 2.0, H * 0.36), str(patient.get("name", "Patient")) + " left!", Color("#ff8fab"))
		set_hint("Too slow! Strikes: " + str(strikes) + "/3")

func _pick(idx: int) -> void:
	if finished or reveal_t > 0.0 or idx < 0 or idx >= options.size():
		return
	picked = idx
	if idx == correct_idx:
		was_correct = true
		treated += 1
		combo += 1
		var gain := 80 + int(patience) * 4 + (combo - 1) * 15
		total_score += gain
		score = total_score
		reveal_t = 1.1
		play_sfx("match", 1.05 + float(combo) * 0.04)
		burst(Vector2(W / 2.0, H * 0.40), Color("#2ee66b"), 22, 300.0)
		floater(Vector2(W / 2.0, H * 0.30), "+" + str(gain), col("accent2"))
		if combo >= 3:
			set_hint(str(combo) + " in a row — combo bonus!")
	else:
		was_correct = false
		combo = 0
		patience = maxf(1.5, patience - 6.0)
		picked = -1
		play_sfx("hit", 0.9)
		add_shake(5.0)
		set_hint("Not that one — patience dropping!")
		# mark the wrong option as used by greying via a sentinel list
		options[idx] = "✗ " + str(options[idx])

func game_button(id: String) -> bool:
	if id.begins_with("opt"):
		var idx := int(id.substr(3))
		if idx >= 0 and idx < options.size() and not str(options[idx]).begins_with("✗"):
			_pick(idx)
		return true
	return false

func game_key(keycode: int, pressed: bool) -> void:
	if not pressed:
		return
	if keycode >= KEY_1 and keycode <= KEY_3:
		game_button("opt" + str(keycode - KEY_1))

# ---------- drawing ----------
func _draw_person(c: Vector2, r: float, skin: Color, hair: Color, shirt: Color, happy: bool, sick: bool) -> void:
	# body
	rr(Rect2(c + Vector2(-r * 0.62, r * 0.42), Vector2(r * 1.24, r * 1.05)), shirt, r * 0.34)
	# head
	draw_circle(c, r * 0.62, skin)
	draw_arc(c + Vector2(0, -r * 0.14), r * 0.62, PI * 1.02, PI * 1.98, 24, hair, r * 0.34)
	for sx in [-1.0, 1.0]:
		var e := c + Vector2(sx * r * 0.23, -r * 0.02)
		if happy:
			draw_arc(e, r * 0.10, PI * 1.1, PI * 1.9, 10, Color("#2b2b33"), r * 0.045)
		elif sick:
			draw_line(e + Vector2(-r * 0.08, -r * 0.08), e + Vector2(r * 0.08, r * 0.08), Color("#2b2b33"), r * 0.04)
			draw_line(e + Vector2(-r * 0.08, r * 0.08), e + Vector2(r * 0.08, -r * 0.08), Color("#2b2b33"), r * 0.04)
		else:
			draw_circle(e, r * 0.07, Color("#2b2b33"))
		draw_circle(c + Vector2(sx * r * 0.40, r * 0.20), r * 0.11, Color(1, 0.55, 0.55, 0.5))
	if happy:
		draw_arc(c + Vector2(0, r * 0.16), r * 0.22, PI * 0.12, PI * 0.88, 14, Color("#8a4b3a"), r * 0.05)
	elif sick:
		draw_arc(c + Vector2(0, r * 0.44), r * 0.16, PI * 1.15, PI * 1.85, 12, Color("#8a4b3a"), r * 0.05)
	else:
		draw_line(c + Vector2(-r * 0.14, r * 0.30), c + Vector2(r * 0.14, r * 0.30), Color("#8a4b3a"), r * 0.05)

func _draw_symptom_icon(kind: String, c: Vector2, r: float) -> void:
	var ink := Color("#0c4a52")
	match kind:
		"fever":
			rr(Rect2(c + Vector2(-r * 0.16, -r * 0.85), Vector2(r * 0.32, r * 1.25)), Color.WHITE, r * 0.16, ink, 3)
			rr(Rect2(c + Vector2(-r * 0.07, -r * 0.25), Vector2(r * 0.14, r * 0.65)), col("accent"), r * 0.07)
			draw_circle(c + Vector2(0, r * 0.55), r * 0.30, col("accent"))
		"sneeze":
			for i in 6:
				var a := i * TAU / 6.0
				draw_line(c, c + Vector2(cos(a), sin(a)) * r * 0.8, Color("#4cc9f0"), r * 0.13)
				draw_line(c + Vector2(cos(a), sin(a)) * r * 0.55, c + Vector2(cos(a + 0.5), sin(a + 0.5)) * r * 0.8, Color("#4cc9f0"), r * 0.09)
			draw_circle(c, r * 0.18, Color("#bdeaff"))
		"bandage":
			draw_set_transform(c, -0.6, Vector2.ONE)
			rr(Rect2(Vector2(-r * 0.9, -r * 0.34), Vector2(r * 1.8, r * 0.68)), Color("#f2c99b"), r * 0.3, Color("#d9a05b"), 3)
			rr(Rect2(Vector2(-r * 0.32, -r * 0.34), Vector2(r * 0.64, r * 0.68)), Color("#ffe3c2"), r * 0.12)
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		"tooth":
			draw_circle(c + Vector2(-r * 0.32, -r * 0.28), r * 0.42, Color.WHITE)
			draw_circle(c + Vector2(r * 0.32, -r * 0.28), r * 0.42, Color.WHITE)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.62, -r * 0.2), c + Vector2(r * 0.62, -r * 0.2), c + Vector2(r * 0.36, r * 0.85), c + Vector2(0, r * 0.4), c + Vector2(-r * 0.36, r * 0.85)]), Color.WHITE)
			draw_circle(c + Vector2(r * 0.28, -r * 0.42), r * 0.13, col("accent"))
		"eye":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.9, 0), c + Vector2(0, -r * 0.62), c + Vector2(r * 0.9, 0), c + Vector2(0, r * 0.62)]), Color.WHITE)
			draw_circle(c, r * 0.36, Color("#4cc9f0"))
			draw_circle(c, r * 0.17, ink)
		"ear":
			draw_arc(c, r * 0.62, -PI * 0.55, PI * 0.95, 24, Color("#f2c29b"), r * 0.34)
			draw_arc(c, r * 0.30, -PI * 0.4, PI * 0.8, 18, Color("#d99a6c"), r * 0.16)
		"tummy":
			draw_circle(c, r * 0.72, Color("#ffd9b3"))
			draw_arc(c, r * 0.42, 0, TAU * 0.8, 24, Color("#d99a6c"), r * 0.11)
			draw_arc(c, r * 0.20, 0, TAU * 0.8, 18, Color("#d99a6c"), r * 0.10)
		"throat":
			draw_arc(c + Vector2(0, -r * 0.2), r * 0.55, PI * 0.1, PI * 0.9, 20, Color("#f2c29b"), r * 0.30)
			draw_circle(c + Vector2(0, r * 0.42), r * 0.30, col("accent"))
			draw_circle(c + Vector2(0, r * 0.42), r * 0.16, Color("#ff9d9d"))
		"dizzy":
			var pts := PackedVector2Array()
			for i in 41:
				var t := float(i) / 40.0
				var a := t * TAU * 2.2
				pts.append(c + Vector2(cos(a), sin(a)) * r * 0.85 * t)
			draw_polyline(pts, Color("#9b5de5"), r * 0.13)
		"sun":
			draw_circle(c, r * 0.48, col("accent2"))
			for i in 8:
				var a := i * TAU / 8.0
				draw_line(c + Vector2(cos(a), sin(a)) * r * 0.62, c + Vector2(cos(a), sin(a)) * r * 0.95, Color("#ff9f45"), r * 0.14)
		"hiccup":
			for i in 4:
				draw_circle(c + Vector2((i % 2) * r * 0.7 - r * 0.35, -r * 0.5 + i * r * 0.34), r * (0.30 - i * 0.04), Color(0.55, 0.88, 1.0, 0.8))
				draw_circle(c + Vector2((i % 2) * r * 0.7 - r * 0.45, -r * 0.6 + i * r * 0.34), r * 0.08, Color.WHITE)
		"neck":
			draw_line(c + Vector2(-r * 0.5, r * 0.85), c + Vector2(-r * 0.42, -r * 0.3), Color("#f2c29b"), r * 0.42)
			draw_line(c + Vector2(r * 0.5, r * 0.85), c + Vector2(r * 0.42, -r * 0.3), Color("#f2c29b"), r * 0.42)
			for i in 3:
				draw_line(c + Vector2(-r * 0.75, -r * 0.1 + i * r * 0.3), c + Vector2(-r * 0.95, -r * 0.32 + i * r * 0.3), col("accent"), r * 0.12)
				draw_line(c + Vector2(r * 0.75, -r * 0.1 + i * r * 0.3), c + Vector2(r * 0.95, -r * 0.32 + i * r * 0.3), col("accent"), r * 0.12)

func game_draw() -> void:
	# clinic backdrop: wall cross + floor
	draw_rect(Rect2(0, H * 0.66, W, H * 0.34), Color(0, 0, 0, 0.13))
	var cross_c := Vector2(W * 0.86, H * 0.20)
	rr(Rect2(cross_c + Vector2(-17, -52) * S, Vector2(34, 104) * S), Color(1, 1, 1, 0.20), 8.0 * S)
	rr(Rect2(cross_c + Vector2(-52, -17) * S, Vector2(104, 34) * S), Color(1, 1, 1, 0.20), 8.0 * S)
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	var y := top_y() + 92.0 * S
	chip(Rect2(margin(), y - 27.0 * S, 268.0 * S, 54.0 * S), "TREATED " + str(treated) + "/" + str(quota), 26.0)
	for i in 3:
		var c := Vector2(W - margin() - 150.0 * S + i * 52.0 * S, y)
		draw_circle(c, 20.0 * S, Color("#ff4757") if i < 3 - strikes else Color(1, 1, 1, 0.22))
		draw_circle(c + Vector2(-7, -7) * S, 6.0 * S, Color(1, 1, 1, 0.7))
	if combo >= 3:
		chip(Rect2(W / 2.0 - 100.0 * S, y - 27.0 * S, 200.0 * S, 54.0 * S), "COMBO x" + str(combo), 26.0)
	# waiting queue
	var qy := y + 86.0 * S
	text_left("WAITING:", Vector2(margin(), qy), 25.0 * S, Color(1, 1, 1, 0.85))
	for i in mini(4, queue.size()):
		var qp: Dictionary = queue[i]
		var c := Vector2(margin() + 150.0 * S + i * 104.0 * S, qy + 6.0 * S)
		draw_circle(c, 42.0 * S, Color(1, 1, 1, 0.16))
		_draw_person(c + Vector2(0, -16.0 * S), 44.0 * S, qp["skin"], qp["hair"], qp["shirt"], false, true)
		var qc: Array = CASES[int(qp["case"])]
		draw_circle(c + Vector2(34, -40) * S, 21.0 * S, Color.WHITE)
		_draw_symptom_icon(str(qc[2]), c + Vector2(34, -40) * S, 15.0 * S)
	# current patient card
	var case_i := int(patient.get("case", 0))
	var case_data: Array = CASES[case_i]
	var card := Rect2(margin() + 26.0 * S, qy + 74.0 * S, W - 2.0 * margin() - 52.0 * S, 430.0 * S)
	rr(card, Color(col("panel"), 0.96), 30.0 * S, Color(1, 1, 1, 0.35), 2)
	var pc := Vector2(W / 2.0 - 110.0 * S, card.position.y + 196.0 * S)
	var happy := reveal_t > 0.0 and was_correct
	var sick := not happy
	_draw_person(pc, 128.0 * S, patient.get("skin", SKIN[0]), patient.get("hair", HAIR[0]), patient.get("shirt", SHIRTS[0]), happy, sick)
	text_center(str(patient.get("name", "")), pc + Vector2(0, 218.0 * S), 36.0 * S, Color.WHITE, 320.0 * S)
	# symptom bubble
	var bc := Vector2(W / 2.0 + 150.0 * S, card.position.y + 150.0 * S)
	draw_circle(bc, 104.0 * S, Color.WHITE)
	draw_colored_polygon(PackedVector2Array([bc + Vector2(-88, 52) * S, bc + Vector2(-52, 88) * S, bc + Vector2(-118, 96) * S]), Color.WHITE)
	_draw_symptom_icon(str(case_data[2]), bc + Vector2(0, -26) * S, 52.0 * S)
	draw_wrapped(str(case_data[0]), bc.x, bc.y + 58.0 * S, 30.0 * S, Color("#0c4a52"), 186.0 * S, 1.15)
	# doctor hint figure
	var dc := Vector2(card.end.x - 78.0 * S, card.end.y - 92.0 * S)
	_draw_person(dc, 62.0 * S, SKIN[0], HAIR[0], Color.WHITE, true, false)
	rr(Rect2(dc + Vector2(-9, 34) * S, Vector2(18, 52) * S), col("accent"), 5.0 * S)
	rr(Rect2(dc + Vector2(-26, 51) * S, Vector2(52, 18) * S), col("accent"), 5.0 * S)
	# patience bar
	var frac := clampf(patience / maxf(1.0, patience_max), 0.0, 1.0)
	var bar := Rect2(card.position.x, card.end.y + 26.0 * S, card.size.x, 24.0 * S)
	rr(bar, Color(0, 0, 0, 0.4), 12.0 * S)
	var pcol := Color("#2ee66b") if frac > 0.4 else (col("accent2") if frac > 0.2 else Color("#ff4757"))
	rr(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), pcol, 12.0 * S)
	text_right("PATIENCE  " + str(int(ceil(patience))) + "s", Vector2(card.end.x, bar.position.y - 20.0 * S), 24.0 * S, Color(1, 1, 1, 0.85))
	# treatment options
	var bw := card.size.x
	var bh := 104.0 * S
	var oy := bar.end.y + 30.0 * S
	var opt_colors := [Color("#118ab2"), Color("#9b5de5"), Color("#ef8354")]
	for i in options.size():
		var rect := Rect2(card.position.x, oy + i * (bh + 18.0 * S), bw, bh)
		var label := str(options[i])
		var bcol: Color = opt_colors[i % 3]
		if label.begins_with("✗"):
			bcol = Color(1, 1, 1, 0.16)
		elif reveal_t > 0.0 and i == correct_idx:
			bcol = Color("#2ee66b")
		add_button("opt" + str(i), rect, str(i + 1) + "   " + label, bcol, Color.WHITE, 36.0)
