extends "res://scripts/framework.gd"
# Science Lab Quiz — 53 accurate questions across physics, chemistry,
# biology and space, each with a drawn lab diagram (atom, beaker, circuit,
# planet, cell...). Every third round is a hands-on lab tap: pick the right
# beaker or element tile. 12 rounds, 3 lives, streaks, fact after each answer.

# [field, diagram, question, correct, wrong1, wrong2, wrong3, fact]
const QUESTIONS := [
	["Physics", "magnet", "What force pulls objects toward the Earth?", "Gravity", "Magnetism", "Friction", "Inertia", "Gravity pulls every mass toward every other mass."],
	["Physics", "circuit", "What is the unit of electric current?", "Ampere", "Volt", "Ohm", "Watt", "Current is measured in amperes; volts measure push, ohms resistance."],
	["Physics", "wave", "About how fast does light travel in a vacuum?", "300,000 km/s", "300 km/s", "30,000 km/s", "3,000,000 km/s", "Light speed is about 300,000 kilometres per second."],
	["Physics", "wave", "Sound travels fastest through which of these?", "Steel", "Air", "Water", "A vacuum", "Sound needs matter; tightly packed solids carry it fastest."],
	["Physics", "bulb", "Energy stored in a stretched spring is called...?", "Elastic potential energy", "Kinetic energy", "Heat energy", "Sound energy", "Stretching stores elastic potential energy, released when it snaps back."],
	["Physics", "wave", "A rainbow forms when sunlight is...?", "Refracted inside raindrops", "Reflected off the Moon", "Blocked by clouds", "Heated by lightning", "Raindrops bend and split sunlight into its colours."],
	["Physics", "magnet", "What happens when two north poles of magnets meet?", "They repel each other", "They attract", "They stick forever", "Nothing at all", "Like poles repel; opposite poles attract."],
	["Physics", "circuit", "Which component stores electric charge?", "Capacitor", "Resistor", "Switch", "Fuse", "A capacitor stores charge and can release it in a burst."],
	["Physics", "thermometer", "In a liquid thermometer, heating makes the liquid...?", "Expand and rise", "Shrink and fall", "Turn to gas instantly", "Change colour", "Most liquids expand as they warm, pushing up the tube."],
	["Physics", "wave", "The distance between two wave crests is the...?", "Wavelength", "Amplitude", "Frequency", "Period", "Wavelength is crest-to-crest distance; amplitude is wave height."],
	["Physics", "bulb", "Which of these is a renewable energy source?", "Solar power", "Coal", "Natural gas", "Diesel", "Sunlight will not run out on human timescales."],
	["Chemistry", "beaker", "How many hydrogen atoms are in one water molecule?", "Two", "One", "Three", "Four", "Water is H2O: two hydrogen atoms and one oxygen atom."],
	["Chemistry", "beaker", "A neutral solution has a pH of...?", "7", "1", "14", "0", "pH 7 is neutral; below is acidic, above is alkaline."],
	["Chemistry", "plant", "Which gas do plants absorb for photosynthesis?", "Carbon dioxide", "Oxygen", "Nitrogen", "Helium", "Plants take in carbon dioxide and release oxygen."],
	["Chemistry", "beaker", "Which gas makes up most of the air we breathe?", "Nitrogen", "Oxygen", "Carbon dioxide", "Argon", "Air is about 78% nitrogen and 21% oxygen."],
	["Chemistry", "beaker", "An acid mixed with an alkali produces...?", "A salt and water", "Only bubbles", "A metal", "Pure oxygen", "Neutralisation makes a salt plus water."],
	["Chemistry", "atom", "The periodic table is ordered by...?", "Atomic number", "Alphabetical order", "Colour", "Discovery date", "Elements are ordered by their number of protons."],
	["Chemistry", "beaker", "Which metal is liquid at room temperature?", "Mercury", "Iron", "Copper", "Aluminium", "Mercury melts at about -39 C, so it flows at room temperature."],
	["Chemistry", "beaker", "Rusting of iron needs oxygen and...?", "Water", "Sunlight", "Salt only", "Carbon dioxide", "Iron + oxygen + water forms rust (hydrated iron oxide)."],
	["Chemistry", "beaker", "Which gas gives fizzy drinks their bubbles?", "Carbon dioxide", "Oxygen", "Hydrogen", "Nitrogen", "CO2 dissolved under pressure escapes as bubbles."],
	["Chemistry", "atom", "The centre of an atom is called the...?", "Nucleus", "Electron", "Shell", "Orbit", "Protons and neutrons sit in the tiny, dense nucleus."],
	["Biology", "cell", "Which part of the cell releases energy from food?", "Mitochondria", "Nucleus", "Ribosome", "Cell wall", "Mitochondria are often called the powerhouse of the cell."],
	["Biology", "plant", "Photosynthesis releases which gas?", "Oxygen", "Carbon dioxide", "Nitrogen", "Methane", "Plants release oxygen as a by-product of making glucose."],
	["Biology", "dna", "How many bones are in a typical adult human body?", "206", "186", "226", "256", "Babies have more; many bones fuse as we grow, leaving 206."],
	["Biology", "cell", "What is the largest organ of the human body?", "The skin", "The liver", "The heart", "The lungs", "Skin covers about two square metres in an adult."],
	["Biology", "dna", "DNA is famously shaped like a...?", "Double helix", "Flat ladder", "Perfect circle", "Cube", "Two strands twist around each other like a spiral staircase."],
	["Biology", "cell", "Red blood cells mainly carry...?", "Oxygen", "Hormones", "Bacteria", "Sugar only", "Haemoglobin in red cells binds and delivers oxygen."],
	["Biology", "plant", "A baby frog is called a...?", "Tadpole", "Fry", "Cub", "Pup", "Tadpoles breathe with gills before growing legs and lungs."],
	["Biology", "cell", "Which mammal can truly fly?", "The bat", "The flying squirrel", "The sugar glider", "The lemur", "Bats are the only mammals capable of powered flight."],
	["Biology", "plant", "Which part of a plant absorbs water from soil?", "The roots", "The petals", "The stem tip", "The leaves only", "Root hairs give a huge surface for absorbing water and minerals."],
	["Biology", "cell", "How many chambers does a human heart have?", "Four", "Two", "Three", "Five", "Two atria and two ventricles keep blood flowing one way."],
	["Biology", "cell", "How many legs does a spider have?", "Eight", "Six", "Ten", "Four", "Spiders are arachnids with eight legs; insects have six."],
	["Space", "planet", "Which planet is known as the Red Planet?", "Mars", "Venus", "Jupiter", "Mercury", "Iron-rich dust gives Mars its rusty red colour."],
	["Space", "planet", "What is the closest star to Earth?", "The Sun", "Proxima Centauri", "Sirius", "Polaris", "The Sun is about 150 million kilometres away."],
	["Space", "planet", "Which is the largest planet in our solar system?", "Jupiter", "Saturn", "Neptune", "Earth", "Jupiter is more than 11 times wider than Earth."],
	["Space", "rocket", "In which year did humans first land on the Moon?", "1969", "1959", "1979", "1989", "Apollo 11 landed on 20 July 1969."],
	["Space", "planet", "Our home galaxy is called the...?", "Milky Way", "Andromeda", "Triangulum", "Whirlpool", "The Milky Way holds hundreds of billions of stars."],
	["Space", "planet", "Which planet is famous for its wide bright rings?", "Saturn", "Mars", "Venus", "Mercury", "Saturn's rings are mostly water-ice particles."],
	["Space", "planet", "Earth takes about how long to orbit the Sun?", "365 days", "30 days", "24 hours", "10 years", "One orbit takes about 365.25 days — hence leap years."],
	["Space", "rocket", "Who was the first human in space, in 1961?", "Yuri Gagarin", "Neil Armstrong", "Buzz Aldrin", "Valentina Tereshkova", "Gagarin orbited Earth once aboard Vostok 1."],
	["Space", "planet", "Which is the hottest planet in our solar system?", "Venus", "Mercury", "Mars", "Jupiter", "Venus's thick CO2 atmosphere traps heat like a blanket."],
	["Space", "planet", "Which of these is classified as a dwarf planet?", "Pluto", "Mars", "Venus", "Mercury", "Pluto was reclassified as a dwarf planet in 2006."],
	["Space", "rocket", "The International Space Station orbits...?", "The Earth", "The Moon", "Mars", "The Sun", "The ISS circles Earth about every 93 minutes."],
]
# Hands-on lab taps: diagram "beakers" or "elements"
const TAP_QUESTIONS := [
	["Chemistry", "elements", "Tap the element symbol for IRON", "Fe", "Pb", "Au", "Ag", "Fe comes from ferrum, the Latin word for iron."],
	["Chemistry", "elements", "Tap the element symbol for GOLD", "Au", "Ag", "Fe", "Cu", "Au comes from aurum, Latin for gold."],
	["Chemistry", "elements", "Tap the element symbol for OXYGEN", "O", "He", "H", "N", "Oxygen's symbol is simply O; H is hydrogen."],
	["Chemistry", "elements", "Tap the element symbol for SODIUM", "Na", "S", "N", "So", "Na comes from natrium, sodium's Latin name."],
	["Chemistry", "elements", "Tap the element symbol for LEAD", "Pb", "Fe", "Ld", "Le", "Pb comes from plumbum — the origin of the word plumbing."],
	["Chemistry", "elements", "Tap the element symbol for POTASSIUM", "K", "P", "Po", "Ca", "K comes from kalium; P is phosphorus."],
	["Chemistry", "beakers", "Tap the beaker that contains an ACID", "Vinegar", "Pure water", "Soap solution", "Salt water", "Vinegar contains acetic acid; soap solution is alkaline."],
	["Chemistry", "beakers", "Tap the beaker with a NEUTRAL liquid (pH 7)", "Pure water", "Lemon juice", "Vinegar", "Soap solution", "Pure water is neutral at pH 7."],
	["Chemistry", "beakers", "Tap the beaker that would turn blue litmus RED", "Lemon juice", "Soap solution", "Pure water", "Salt water", "Acids turn blue litmus red; lemon juice is acidic."],
	["Chemistry", "beakers", "Tap the beaker containing an ALKALI", "Soap solution", "Vinegar", "Lemon juice", "Pure water", "Soap solutions are alkaline, with a pH above 7."],
]

const ROUNDS := 12
const LETTERS := ["A", "B", "C", "D"]
var rounds: Array = [] # [is_tap, index]
var q_index: int = 0
var answers: Array = []
var correct_idx: int = 0
var picked: int = -1
var phase: String = "ask"
var reveal_timer: float = 0.0
var time_left: float = 18.0
var time_total: float = 18.0
var lives: int = 3
var streak: int = 0
var correct_count: int = 0
var total_score: int = 0
var finished: bool = false

func config() -> Dictionary:
	return {
		"title": "Science Lab Quiz",
		"tagline": "Physics, chemistry, biology and space — mind the beakers!",
		"howto": "Answer 12 lab questions across physics, chemistry, biology and space. Each comes with a diagram — and every third round you tap the correct beaker or element tile yourself.\n\nA wrong answer costs one of 3 lives. After each answer the lab notebook shows a fact, so you learn as you play.\n\nLater levels shorten the timer. Keys 1-4 answer.",
		"seed": 12949, "sfx_base": 554.4,
		"music_notes": [554.4, 659.3, 739.99, 880.0, 739.99, 659.3],
		"palette": {"bg_top": Color("#160f33"), "bg_bottom": Color("#0f4c5c"), "accent": Color("#00e5c7"), "accent2": Color("#ff7ad9"), "panel": Color("#1d2a52")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	# Erlenmeyer flask with bubbling liquid + atom orbits behind
	for i in 3:
		var pts := PackedVector2Array()
		for k in 33:
			var a := k * TAU / 32.0
			var p := Vector2(cos(a) * r * 0.95, sin(a) * r * 0.38)
			var rot := i * PI / 3.0 + time * 0.3
			pts.append(c + Vector2(p.x * cos(rot) - p.y * sin(rot), p.x * sin(rot) + p.y * cos(rot)))
		draw_polyline(pts, Color(col("accent"), 0.65), r * 0.04)
		var ea := time * 1.4 + i * TAU / 3.0
		var ep := Vector2(cos(ea) * r * 0.95, sin(ea) * r * 0.38)
		var rot2 := i * PI / 3.0 + time * 0.3
		draw_circle(c + Vector2(ep.x * cos(rot2) - ep.y * sin(rot2), ep.x * sin(rot2) + ep.y * cos(rot2)), r * 0.09, col("accent2"))
	var top := c + Vector2(0, -r * 0.78)
	draw_rect(Rect2(top + Vector2(-r * 0.2, 0), Vector2(r * 0.4, r * 0.12)), Color("#d8f4ff"))
	var body := PackedVector2Array([top + Vector2(-r * 0.16, r * 0.1), top + Vector2(r * 0.16, r * 0.1), c + Vector2(r * 0.62, r * 0.85), c + Vector2(-r * 0.62, r * 0.85)])
	draw_colored_polygon(body, Color(0.85, 0.96, 1.0, 0.35))
	var liquid := PackedVector2Array([c + Vector2(-r * 0.38, r * 0.28), c + Vector2(r * 0.38, r * 0.28), c + Vector2(r * 0.62, r * 0.85), c + Vector2(-r * 0.62, r * 0.85)])
	draw_colored_polygon(liquid, Color("#00c853"))
	for b in [Vector2(-0.25, 0.62), Vector2(0.05, 0.45), Vector2(0.3, 0.68), Vector2(-0.05, 0.75)]:
		draw_circle(c + Vector2(b.x, b.y) * r, r * 0.07, Color(1, 1, 1, 0.75))
	var outline := body.duplicate()
	outline.append(body[0])
	draw_polyline(outline, Color.WHITE, r * 0.05)

func _is_tap_round(i: int) -> bool:
	return i % 3 == 2

func game_start() -> void:
	if level == 1:
		total_score = 0
	score = total_score
	var normal: Array = []
	for i in QUESTIONS.size():
		normal.append(i)
	normal.shuffle()
	var taps: Array = []
	for i in TAP_QUESTIONS.size():
		taps.append(i)
	taps.shuffle()
	rounds.clear()
	var ni := 0
	var ti := 0
	for i in ROUNDS:
		if _is_tap_round(i):
			rounds.append([true, int(taps[ti % taps.size()])])
			ti += 1
		else:
			rounds.append([false, int(normal[ni % normal.size()])])
			ni += 1
	q_index = 0
	lives = 3
	streak = 0
	correct_count = 0
	finished = false
	_load_round()
	set_hint("Read the diagram, then answer!")

func setup_demo() -> void:
	total_score = 660
	score = 660
	q_index = 4
	streak = 2
	correct_count = 4
	lives = 3
	rounds = [[false, 0], [false, 12], [true, 0], [false, 22], [false, 32], [true, 6], [false, 5], [false, 35], [true, 1], [false, 15], [false, 27], [true, 7]]
	_load_round()
	time_left = 13.0

func _current() -> Array:
	var r: Array = rounds[q_index % rounds.size()]
	return TAP_QUESTIONS[int(r[1])] if bool(r[0]) else QUESTIONS[int(r[1])]

func _is_tap() -> bool:
	return bool(rounds[q_index % rounds.size()][0])

func _load_round() -> void:
	var q := _current()
	answers = [q[3], q[4], q[5], q[6]]
	answers.shuffle()
	correct_idx = answers.find(q[3])
	picked = -1
	phase = "ask"
	time_total = maxf(10.0, 19.0 - float(level))
	time_left = time_total

func game_update(delta: float) -> void:
	if finished:
		return
	if phase == "reveal":
		reveal_timer -= delta
		if reveal_timer <= 0.0:
			_next_round()
	elif phase == "ask":
		time_left -= delta
		if time_left <= 0.0:
			time_left = 0.0
			_answer(-1)

func _answer(idx: int) -> void:
	if phase != "ask" or finished:
		return
	picked = idx
	phase = "reveal"
	reveal_timer = 2.6
	var q := _current()
	if idx == correct_idx:
		streak += 1
		correct_count += 1
		var gain := 100 + int(time_left) * 5 + (streak - 1) * 20
		total_score += gain
		score = total_score
		play_sfx("match", 1.1 + float(streak) * 0.04)
		burst(Vector2(W / 2.0, H * 0.36), col("accent"), 20, 300.0)
		floater(Vector2(W / 2.0, H * 0.29), "+" + str(gain), col("accent"))
	else:
		streak = 0
		lives -= 1
		add_shake(7.0)
		play_sfx("hit", 0.85)

func _next_round() -> void:
	if lives <= 0:
		finished = true
		finish_game(false, "The experiment fizzled on round " + str(q_index + 1) + " with " + str(correct_count) + " correct. Every scientist retries!", "Experiment Over")
		return
	q_index += 1
	if q_index >= ROUNDS:
		finished = true
		var bonus := lives * 120
		total_score += bonus
		score = total_score
		finish_game(true, str(correct_count) + " of " + str(ROUNDS) + " correct, +" + str(bonus) + " lives bonus. Nobel-worthy work, professor!", "Lab Master!")
		return
	_load_round()
	set_hint("Hands-on round: tap the right one!" if _is_tap() else "Read the diagram, then answer!")

func _tap_rect(i: int) -> Rect2:
	var gw := (W - 2.0 * margin() - 24.0 * S) / 2.0
	var gh := 250.0 * S
	var x := margin() + (i % 2) * (gw + 24.0 * S)
	var y := top_y() + 500.0 * S + (i / 2) * (gh + 26.0 * S)
	return Rect2(x, y, gw, gh)

func game_press(pos: Vector2) -> void:
	if finished or phase != "ask" or not _is_tap():
		return
	for i in 4:
		if _tap_rect(i).grow(8.0 * S).has_point(pos):
			_answer(i)
			return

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
	# lab bench + shelf of bottles along the bottom
	rr(Rect2(0, H - 64.0 * S, W, 64.0 * S), Color("#2a1e3f", 0.9), 4.0 * S)
	for i in 9:
		var bx := 30.0 * S + i * (W - 60.0 * S) / 8.0
		var bh := (44.0 + float((i * 29) % 30)) * S
		var cols := [Color("#00e5c7", 0.5), Color("#ff7ad9", 0.5), Color("#ffd60a", 0.5), Color("#38e1ff", 0.5)]
		rr(Rect2(bx - 13.0 * S, H - 64.0 * S - bh, 26.0 * S, bh), cols[i % 4], 7.0 * S)
		draw_rect(Rect2(bx - 5.0 * S, H - 64.0 * S - bh - 12.0 * S, 10.0 * S, 14.0 * S), cols[i % 4])
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	var y := top_y() + 92.0 * S
	for i in 3:
		_draw_heart(Vector2(margin() + 30.0 * S + i * 52.0 * S, y), 22.0 * S, Color("#ff5964") if i < lives else Color(1, 1, 1, 0.2))
	if streak >= 2:
		chip(Rect2(W / 2.0 - 105.0 * S, y - 26.0 * S, 210.0 * S, 52.0 * S), "STREAK x" + str(streak), 26.0)
	chip(Rect2(W - margin() - 232.0 * S, y - 26.0 * S, 232.0 * S, 52.0 * S), "ROUND " + str(mini(q_index + 1, ROUNDS)) + "/" + str(ROUNDS), 25.0)
	var q := _current()
	# question card with diagram
	var card := Rect2(margin(), top_y() + 148.0 * S, W - 2.0 * margin(), 318.0 * S)
	rr(card, Color(col("panel"), 0.97), 28.0 * S, col("accent"), 3)
	chip(Rect2(W / 2.0 - 140.0 * S, card.position.y + 18.0 * S, 280.0 * S, 50.0 * S), str(q[0]).to_upper() + ("  •  LAB TAP" if _is_tap() else ""), 24.0)
	if _is_tap():
		draw_diagram(str(q[1]), Vector2(W / 2.0, card.position.y + 138.0 * S), 52.0 * S)
		draw_wrapped(str(q[2]), W / 2.0, card.position.y + 232.0 * S, 38.0 * S, Color.WHITE, card.size.x - 70.0 * S, 1.22)
	else:
		draw_diagram(str(q[1]), Vector2(W / 2.0, card.position.y + 150.0 * S), 62.0 * S)
		draw_wrapped(str(q[2]), W / 2.0, card.position.y + 248.0 * S, 36.0 * S, Color.WHITE, card.size.x - 70.0 * S, 1.22)
	# timer bar
	var tbar := Rect2(margin(), card.end.y + 16.0 * S, W - 2.0 * margin(), 16.0 * S)
	rr(tbar, Color(0, 0, 0, 0.4), 8.0 * S)
	var tf := clampf(time_left / time_total, 0.0, 1.0)
	var tc := Color("#2ee66b") if tf > 0.4 else (col("accent2") if tf > 0.2 else Color("#ff5964"))
	if phase == "ask":
		rr(Rect2(tbar.position, Vector2(tbar.size.x * tf, tbar.size.y)), tc, 8.0 * S)
	if _is_tap():
		for i in 4:
			_draw_tap_option(i, str(q[1]))
	else:
		var oy := tbar.end.y + 30.0 * S
		var ow := W - 2.0 * margin()
		var oh := 92.0 * S
		var cols := [Color("#e8873a"), Color("#2a9d8f"), Color("#7b6fd0"), Color("#d65d8f")]
		for i in 4:
			var rect := Rect2(margin(), oy + i * (oh + 16.0 * S), ow, oh)
			var c: Color = cols[i]
			if phase == "reveal":
				if i == correct_idx:
					c = Color("#2ee66b")
				elif i == picked:
					c = Color("#ff5964")
				else:
					c = Color(cols[i], 0.4)
			add_button("ans" + str(i), rect, LETTERS[i] + "   " + str(answers[i]), c, Color.WHITE, 34.0)
	# lab notebook fact on reveal
	if phase == "reveal":
		var fy := bottom_y() - 196.0 * S
		var frect := Rect2(margin(), fy, W - 2.0 * margin(), 118.0 * S)
		rr(frect, Color("#fff6e0", 0.97), 20.0 * S, col("accent2"), 3)
		var verdict := "Correct!  " if picked == correct_idx else "Answer: " + str(q[3]) + ".  "
		draw_wrapped(verdict + str(q[7]), W / 2.0, fy + 42.0 * S, 28.0 * S, Color("#2a2440"), frect.size.x - 56.0 * S, 1.22)

func _draw_tap_option(i: int, kind: String) -> void:
	var rect := _tap_rect(i)
	var border := Color(1, 1, 1, 0.4)
	var bw2 := 2
	if phase == "reveal":
		if i == correct_idx:
			border = Color("#2ee66b")
			bw2 = 7
		elif i == picked:
			border = Color("#ff5964")
			bw2 = 7
	rr(rect, Color(col("panel"), 0.92), 24.0 * S, border, bw2)
	draw_circle(rect.position + Vector2(36.0, 36.0) * S, 26.0 * S, Color(0, 0, 0, 0.5))
	text_center(LETTERS[i], rect.position + Vector2(36.0, 36.0) * S, 30.0 * S, Color.WHITE, 56.0 * S)
	var ctr := rect.get_center()
	if kind == "elements":
		var tile := Rect2(ctr - Vector2(74.0, 92.0) * S, Vector2(148.0, 164.0) * S)
		var tcols := [Color("#e8873a"), Color("#2a9d8f"), Color("#7b6fd0"), Color("#d65d8f")]
		rr(tile, tcols[i], 16.0 * S, Color.WHITE, 3)
		draw_circle(tile.position + Vector2(26.0, 26.0) * S, 7.0 * S, Color(1, 1, 1, 0.8))
		text_center(str(answers[i]), tile.get_center() + Vector2(0, -8.0 * S), 74.0 * S, Color.WHITE, tile.size.x)
		for b in 3:
			draw_line(tile.position + Vector2(28.0, 128.0 + b * 14.0) * S, tile.position + Vector2(120.0 - b * 22.0, 128.0 + b * 14.0) * S, Color(1, 1, 1, 0.65), 5.0 * S)
	else:
		# beaker with coloured liquid + label
		var lcols := [Color("#ffd60a"), Color("#38e1ff"), Color("#ff7ad9"), Color("#2ee66b")]
		var top_y2 := ctr.y - 88.0 * S
		var body := PackedVector2Array([ctr + Vector2(-52.0, -88.0) * S, ctr + Vector2(52.0, -88.0) * S, ctr + Vector2(66.0, 52.0) * S, ctr + Vector2(-66.0, 52.0) * S])
		draw_colored_polygon(body, Color(0.85, 0.96, 1.0, 0.28))
		var wob := sin(time * 3.0 + float(i) * 1.7) * 4.0 * S
		var liquid := PackedVector2Array([ctr + Vector2(-58.0, -18.0) * S + Vector2(0, wob), ctr + Vector2(58.0, -18.0) * S - Vector2(0, wob), ctr + Vector2(66.0, 52.0) * S, ctr + Vector2(-66.0, 52.0) * S])
		draw_colored_polygon(liquid, Color(lcols[i], 0.9))
		for b in 4:
			var bx := ctr.x + float((b * 37 + i * 13) % 80 - 40) * S
			var by := ctr.y + 34.0 * S - fmod(time * 26.0 * S + float(b) * 17.0 * S, 44.0 * S)
			draw_circle(Vector2(bx, by), 5.0 * S, Color(1, 1, 1, 0.7))
		var outline := body.duplicate()
		outline.append(body[0])
		draw_polyline(outline, Color.WHITE, 4.0 * S)
		draw_line(ctr + Vector2(-62.0, -96.0) * S, ctr + Vector2(62.0, -96.0) * S, Color.WHITE, 5.0 * S)
		for m in 3:
			draw_line(ctr + Vector2(38.0, -50.0 + m * 34.0) * S, ctr + Vector2(56.0, -50.0 + m * 34.0) * S, Color(1, 1, 1, 0.6), 3.0 * S)
		text_center(str(answers[i]), Vector2(ctr.x, rect.end.y - 34.0 * S), 30.0 * S, Color.WHITE, rect.size.x - 16.0 * S)

# ---------- simple lab diagrams ----------
func draw_diagram(kind: String, c: Vector2, r: float) -> void:
	match kind:
		"atom", "elements":
			for i in 3:
				var pts := PackedVector2Array()
				for k in 33:
					var a := k * TAU / 32.0
					var p := Vector2(cos(a) * r, sin(a) * r * 0.4)
					var rot := i * PI / 3.0 + time * 0.5
					pts.append(c + Vector2(p.x * cos(rot) - p.y * sin(rot), p.x * sin(rot) + p.y * cos(rot)))
				draw_polyline(pts, Color(col("accent"), 0.8), 3.0 * S)
				var ea := time * 2.0 + i * TAU / 3.0
				var ep := Vector2(cos(ea) * r, sin(ea) * r * 0.4)
				var rot2 := i * PI / 3.0 + time * 0.5
				draw_circle(c + Vector2(ep.x * cos(rot2) - ep.y * sin(rot2), ep.x * sin(rot2) + ep.y * cos(rot2)), r * 0.11, col("accent2"))
			draw_circle(c, r * 0.3, Color("#ffd60a"))
			draw_circle(c + Vector2(-r * 0.12, -r * 0.1), r * 0.13, Color("#ff5964"))
			draw_circle(c + Vector2(r * 0.13, r * 0.1), r * 0.13, Color("#38e1ff"))
		"beaker", "beakers":
			var body := PackedVector2Array([c + Vector2(-r * 0.55, -r * 0.85), c + Vector2(r * 0.55, -r * 0.85), c + Vector2(r * 0.7, r * 0.8), c + Vector2(-r * 0.7, r * 0.8)])
			draw_colored_polygon(body, Color(0.85, 0.96, 1.0, 0.3))
			var liquid := PackedVector2Array([c + Vector2(-r * 0.62, -r * 0.05), c + Vector2(r * 0.62, -r * 0.05), c + Vector2(r * 0.7, r * 0.8), c + Vector2(-r * 0.7, r * 0.8)])
			draw_colored_polygon(liquid, Color("#00c853", 0.92))
			for b in 5:
				var bx := c.x + float((b * 29) % 70 - 35) / 100.0 * r
				var by := c.y + r * 0.62 - fmod(time * r * 0.5 + float(b) * r * 0.18, r * 0.55)
				draw_circle(Vector2(bx, by), r * 0.07, Color(1, 1, 1, 0.75))
			var outline := body.duplicate()
			outline.append(body[0])
			draw_polyline(outline, Color.WHITE, 4.0 * S)
			draw_line(c + Vector2(-r * 0.66, -r * 0.95), c + Vector2(r * 0.66, -r * 0.95), Color.WHITE, 5.0 * S)
		"circuit":
			var w2 := r * 1.5
			var h2 := r * 1.05
			var tl := c + Vector2(-w2 / 2.0, -h2 / 2.0)
			draw_rect(Rect2(tl, Vector2(w2, h2)), Color(0, 0, 0, 0))
			var wire := Color("#ffd60a")
			draw_line(tl, tl + Vector2(w2 * 0.32, 0), wire, 5.0 * S)
			draw_line(tl + Vector2(w2 * 0.68, 0), tl + Vector2(w2, 0), wire, 5.0 * S)
			draw_line(tl + Vector2(w2, 0), tl + Vector2(w2, h2), wire, 5.0 * S)
			draw_line(tl + Vector2(w2, h2), tl + Vector2(0, h2), wire, 5.0 * S)
			draw_line(tl + Vector2(0, h2), tl, wire, 5.0 * S)
			# bulb on top wire
			var bulb_c := tl + Vector2(w2 * 0.5, 0)
			var glow := 0.75 + 0.25 * sin(time * 5.0)
			draw_circle(bulb_c, r * 0.42, Color(1, 0.85, 0.3, 0.3 * glow))
			draw_circle(bulb_c, r * 0.26, Color("#ffe27a"))
			draw_arc(bulb_c, r * 0.26, 0, TAU, 24, Color.WHITE, 3.0 * S)
			# battery on bottom wire
			var bat := tl + Vector2(w2 * 0.5, h2)
			draw_rect(Rect2(bat + Vector2(-r * 0.34, -r * 0.2), Vector2(r * 0.68, r * 0.4)), Color("#2a9d8f"))
			draw_rect(Rect2(bat + Vector2(r * 0.34, -r * 0.08), Vector2(r * 0.12, r * 0.16)), Color("#d8dee9"))
			text_center("+", bat + Vector2(-r * 0.14, 0), r * 0.42, Color.WHITE, r * 0.5)
			# switch on right wire
			var sw := tl + Vector2(w2, h2 * 0.5)
			draw_circle(sw + Vector2(0, -r * 0.22), r * 0.07, Color.WHITE)
			draw_circle(sw + Vector2(0, r * 0.22), r * 0.07, Color.WHITE)
			draw_line(sw + Vector2(0, r * 0.22), sw + Vector2(r * 0.3, -r * 0.3), Color.WHITE, 5.0 * S)
		"planet":
			draw_circle(c, r * 0.72, Color("#e8873a"))
			draw_circle(c + Vector2(-r * 0.25, -r * 0.2), r * 0.16, Color("#c96a28"))
			draw_circle(c + Vector2(r * 0.3, r * 0.28), r * 0.12, Color("#c96a28"))
			draw_circle(c + Vector2(r * 0.18, -r * 0.42), r * 0.09, Color("#c96a28"))
			var ring := PackedVector2Array()
			for k in 33:
				var a := k * TAU / 32.0
				ring.append(c + Vector2(cos(a) * r * 1.25, sin(a) * r * 0.34))
			draw_polyline(ring, Color("#ffd60a"), r * 0.09)
			for s in [Vector2(-1.35, -0.8), Vector2(1.3, -0.65), Vector2(1.15, 0.75), Vector2(-1.2, 0.7)]:
				var sp: Vector2 = c + Vector2(s) * r
				draw_line(sp + Vector2(-r * 0.11, 0), sp + Vector2(r * 0.11, 0), Color.WHITE, 3.0 * S)
				draw_line(sp + Vector2(0, -r * 0.11), sp + Vector2(0, r * 0.11), Color.WHITE, 3.0 * S)
		"cell":
			var pts := PackedVector2Array()
			for k in 25:
				var a := k * TAU / 24.0
				var wob := 1.0 + 0.07 * sin(a * 3.0 + time * 1.6)
				pts.append(c + Vector2(cos(a) * r * 1.15 * wob, sin(a) * r * 0.82 * wob))
			draw_colored_polygon(pts, Color("#ff9ecb", 0.85))
			var out2 := pts.duplicate()
			out2.append(pts[0])
			draw_polyline(out2, Color("#ff7ad9"), 5.0 * S)
			draw_circle(c + Vector2(-r * 0.18, 0), r * 0.34, Color("#7b4fd0"))
			draw_circle(c + Vector2(-r * 0.18, 0), r * 0.17, Color("#5a34a8"))
			for m in [Vector2(0.55, -0.35), Vector2(0.62, 0.3), Vector2(-0.72, 0.42)]:
				var mp: Vector2 = c + Vector2(m) * r
				draw_circle(mp, r * 0.17, Color("#e8873a"))
				draw_arc(mp, r * 0.1, 0, PI, 12, Color("#a85a1e"), 3.0 * S)
			for d in [Vector2(0.15, -0.5), Vector2(-0.6, -0.45), Vector2(0.3, 0.52)]:
				draw_circle(c + d * r, r * 0.06, Color(1, 1, 1, 0.8))
		"magnet":
			# horseshoe magnet + field arcs + iron filings dots
			var mw := r * 0.95
			draw_arc(c + Vector2(0, -r * 0.1), mw * 0.62, PI, TAU, 28, Color("#d63a3a"), r * 0.42)
			draw_rect(Rect2(c + Vector2(-mw * 0.62 - r * 0.21, -r * 0.1), Vector2(r * 0.42, r * 0.85)), Color("#d63a3a"))
			draw_rect(Rect2(c + Vector2(mw * 0.62 - r * 0.21, -r * 0.1), Vector2(r * 0.42, r * 0.85)), Color("#d63a3a"))
			draw_rect(Rect2(c + Vector2(-mw * 0.62 - r * 0.21, r * 0.48), Vector2(r * 0.42, r * 0.27)), Color("#e8edf2"))
			draw_rect(Rect2(c + Vector2(mw * 0.62 - r * 0.21, r * 0.48), Vector2(r * 0.42, r * 0.27)), Color("#e8edf2"))
			text_center("N", c + Vector2(-mw * 0.62, r * 0.62), r * 0.34, Color("#333a45"), r * 0.5)
			text_center("S", c + Vector2(mw * 0.62, r * 0.62), r * 0.34, Color("#333a45"), r * 0.5)
			for i in 7:
				var fx := c.x + (float(i) - 3.0) * r * 0.3
				draw_circle(Vector2(fx, c.y + r * 1.0 + sin(time * 4.0 + float(i)) * r * 0.04), r * 0.045, Color(1, 1, 1, 0.75))
		"plant":
			draw_line(c + Vector2(0, r * 0.95), c + Vector2(0, -r * 0.35), Color("#2e9d4f"), r * 0.11)
			for side in [-1.0, 1.0]:
				for lv in 3:
					var base := c + Vector2(0, r * (0.55 - lv * 0.42))
					var tip := base + Vector2(side * r * (0.95 - lv * 0.16), -r * 0.42)
					var mid := base + Vector2(side * r * 0.5, -r * 0.05)
					draw_colored_polygon(PackedVector2Array([base, mid + Vector2(0, -r * 0.2), tip, mid + Vector2(0, r * 0.14)]), Color("#3fae5a") if lv % 2 == 0 else Color("#57c96a"))
			draw_circle(c + Vector2(0, -r * 0.62), r * 0.3, Color("#ffd60a"))
			for i in 8:
				var a := i * TAU / 8.0 + time * 0.4
				draw_circle(c + Vector2(cos(a), sin(a)) * r * 0.42 + Vector2(0, -r * 0.62), r * 0.17, Color("#ff7ad9"))
			draw_circle(c + Vector2(0, -r * 0.62), r * 0.24, Color("#ffb703"))
			# roots
			for i in 5:
				var a := PI * (0.25 + 0.125 * i)
				draw_line(c + Vector2(0, r * 0.95), c + Vector2(cos(a), sin(a)) * r * 0.55 + Vector2(0, r * 0.8), Color("#c9a86a"), 3.5 * S)
		"rocket":
			var bob := sin(time * 3.0) * r * 0.06
			var rc := c + Vector2(0, bob)
			draw_colored_polygon(PackedVector2Array([rc + Vector2(0, -r * 1.05), rc + Vector2(r * 0.36, -r * 0.25), rc + Vector2(r * 0.36, r * 0.55), rc + Vector2(-r * 0.36, r * 0.55), rc + Vector2(-r * 0.36, -r * 0.25)]), Color("#e8edf2"))
			draw_colored_polygon(PackedVector2Array([rc + Vector2(0, -r * 1.05), rc + Vector2(r * 0.36, -r * 0.25), rc + Vector2(-r * 0.36, -r * 0.25)]), Color("#ff5964"))
			draw_circle(rc + Vector2(0, r * 0.05), r * 0.19, Color("#38e1ff"))
			draw_arc(rc + Vector2(0, r * 0.05), r * 0.19, 0, TAU, 20, Color("#8a97a5"), 4.0 * S)
			for side in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([rc + Vector2(side * r * 0.36, r * 0.1), rc + Vector2(side * r * 0.72, r * 0.72), rc + Vector2(side * r * 0.36, r * 0.62)]), Color("#ff5964"))
			var flame := r * (0.5 + 0.14 * sin(time * 14.0))
			draw_colored_polygon(PackedVector2Array([rc + Vector2(-r * 0.24, r * 0.58), rc + Vector2(r * 0.24, r * 0.58), rc + Vector2(0, r * 0.58 + flame)]), Color("#ff8a3d"))
			draw_colored_polygon(PackedVector2Array([rc + Vector2(-r * 0.12, r * 0.58), rc + Vector2(r * 0.12, r * 0.58), rc + Vector2(0, r * 0.58 + flame * 0.62)]), Color("#ffd60a"))
			for s in [Vector2(-1.25, -0.7), Vector2(1.2, -0.4), Vector2(1.05, 0.55)]:
				draw_circle(c + s * r, r * 0.05, Color.WHITE)
		"dna":
			for k in 21:
				var t := float(k) / 20.0
				var yy := c.y - r * 0.95 + t * r * 1.9
				var ph := t * TAU * 1.6 + time * 1.2
				var x1 := c.x + sin(ph) * r * 0.55
				var x2 := c.x - sin(ph) * r * 0.55
				if k % 2 == 0:
					draw_line(Vector2(x1, yy), Vector2(x2, yy), Color(1, 1, 1, 0.55), 4.0 * S)
				draw_circle(Vector2(x1, yy), r * 0.11, Color("#38e1ff"))
				draw_circle(Vector2(x2, yy), r * 0.11, Color("#ff7ad9"))
		"thermometer":
			var tube := Rect2(c + Vector2(-r * 0.16, -r * 0.95), Vector2(r * 0.32, r * 1.55))
			rr(tube, Color(0.85, 0.96, 1.0, 0.4), r * 0.16, Color.WHITE, 3)
			var fill_h := r * (0.85 + 0.18 * sin(time * 1.8))
			rr(Rect2(c + Vector2(-r * 0.09, r * 0.6 - fill_h), Vector2(r * 0.18, fill_h)), Color("#ff5964"), r * 0.09)
			draw_circle(c + Vector2(0, r * 0.72), r * 0.34, Color("#ff5964"))
			draw_arc(c + Vector2(0, r * 0.72), r * 0.34, 0, TAU, 24, Color.WHITE, 3.0 * S)
			for m in 5:
				var my := c.y - r * 0.8 + m * r * 0.32
				draw_line(Vector2(c.x + r * 0.2, my), Vector2(c.x + r * (0.42 if m % 2 == 0 else 0.33), my), Color.WHITE, 3.5 * S)
		"wave":
			for layer in 2:
				var pts := PackedVector2Array()
				for k in 41:
					var t := float(k) / 40.0
					pts.append(Vector2(c.x - r * 1.35 + t * r * 2.7, c.y + sin(t * TAU * 2.0 - time * 4.0 + layer * 0.9) * r * (0.5 - layer * 0.16) + (layer - 0.5) * r * 0.55))
				draw_polyline(pts, col("accent") if layer == 0 else col("accent2"), 5.0 * S)
			draw_line(c + Vector2(-r * 1.35, 0), c + Vector2(r * 1.35, 0), Color(1, 1, 1, 0.3), 2.5 * S)
		"bulb":
			var glow := 0.7 + 0.3 * sin(time * 4.0)
			draw_circle(c + Vector2(0, -r * 0.18), r * 0.85, Color(1, 0.85, 0.3, 0.22 * glow))
			draw_circle(c + Vector2(0, -r * 0.18), r * 0.55, Color("#ffe27a"))
			draw_arc(c + Vector2(0, -r * 0.18), r * 0.55, 0, TAU, 28, Color.WHITE, 4.0 * S)
			var fil := PackedVector2Array()
			for k in 7:
				fil.append(c + Vector2((float(k) - 3.0) * r * 0.11, -r * 0.18 + (r * 0.14 if k % 2 == 0 else -r * 0.14)))
			draw_polyline(fil, Color("#e8873a"), 4.0 * S)
			for b in 3:
				draw_rect(Rect2(c + Vector2(-r * 0.26, r * 0.38 + b * r * 0.17), Vector2(r * 0.52, r * 0.12)), Color("#8a97a5"))
			for i in 8:
				var a := i * TAU / 8.0
				if sin(a) > 0.75:
					continue
				draw_line(c + Vector2(cos(a), sin(a)) * r * 0.78 + Vector2(0, -r * 0.18), c + Vector2(cos(a), sin(a)) * r * 0.98 + Vector2(0, -r * 0.18), Color("#ffd60a"), 5.0 * S)
		_:
			draw_circle(c, r * 0.6, col("accent"))
