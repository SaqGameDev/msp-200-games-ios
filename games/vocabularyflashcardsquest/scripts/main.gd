extends "res://scripts/framework.gd"
# Vocabulary Flashcards Quest — flip flashcards, then prove each word in a
# definition quiz. Missed words return later in the same session (spaced
# repetition). Master all 8 cards in a set to win; 3 wrong answers end it.
# Sets unlock harder word tiers as levels rise. 48 words in 3 tiers.

# [word, part of speech, definition, example sentence]  (tier = index / 16)
const WORDS := [
	["serene", "adjective", "Calm, peaceful and untroubled", "The serene lake reflected the morning sky."],
	["vivid", "adjective", "Bright, clear and full of life", "She painted a vivid picture of the market."],
	["brave", "adjective", "Ready to face danger or pain", "The brave firefighter entered the smoke."],
	["rapid", "adjective", "Happening in a short time; very fast", "The river made a rapid turn around the rocks."],
	["ancient", "adjective", "Very old; from a long time ago", "Ancient coins were found under the castle."],
	["curious", "adjective", "Eager to know or learn something", "The curious cat explored every corner."],
	["fragile", "adjective", "Easily broken or damaged", "Handle the fragile glass vase with care."],
	["generous", "adjective", "Happy to give more than is expected", "A generous neighbour shared her harvest."],
	["journey", "noun", "A long trip from one place to another", "Their journey across the desert took a week."],
	["harvest", "noun", "Gathering ripe crops from the fields", "Farmers celebrated a rich harvest of wheat."],
	["whisper", "verb", "To speak very quietly", "Please whisper in the library."],
	["discover", "verb", "To find something for the first time", "Scientists discover new species every year."],
	["enormous", "adjective", "Extremely large in size", "An enormous whale surfaced beside the boat."],
	["precious", "adjective", "Of great value; much loved", "The old photograph is precious to her."],
	["mystery", "noun", "Something difficult to explain or understand", "The locked door remained a mystery."],
	["victory", "noun", "Success in a battle, game or contest", "The team celebrated their victory loudly."],
	["abundant", "adjective", "Existing in large quantities; plentiful", "Rain made the valley abundant with flowers."],
	["reluctant", "adjective", "Unwilling and hesitant to do something", "He was reluctant to speak in public."],
	["transparent", "adjective", "Allowing light through so things are seen clearly", "The transparent bottle showed the water inside."],
	["inevitable", "adjective", "Certain to happen; impossible to avoid", "Change is inevitable as seasons turn."],
	["meticulous", "adjective", "Very careful and precise about details", "A meticulous editor checked every comma."],
	["resilient", "adjective", "Able to recover quickly from difficulties", "Resilient plants regrew after the fire."],
	["ambiguous", "adjective", "Open to more than one meaning; unclear", "His ambiguous answer left everyone guessing."],
	["diligent", "adjective", "Hard-working and careful in effort", "The diligent student revised every evening."],
	["eloquent", "adjective", "Fluent and persuasive in speaking or writing", "Her eloquent speech moved the audience."],
	["frugal", "adjective", "Careful with money; not wasteful", "A frugal cook wastes nothing."],
	["humble", "adjective", "Modest; not thinking oneself better than others", "Despite fame, he stayed humble and kind."],
	["innovative", "adjective", "Introducing new ideas or methods", "The innovative design saved half the energy."],
	["obscure", "adjective", "Not well known; hard to understand", "An obscure village appeared on no map."],
	["persistent", "adjective", "Continuing firmly despite difficulty", "Persistent rain flooded the footpath."],
	["scarce", "adjective", "In short supply; not enough of something", "Water became scarce during the drought."],
	["versatile", "adjective", "Able to adapt to many different uses", "A versatile tool can cut, grip and measure."],
	["ephemeral", "adjective", "Lasting for a very short time", "The ephemeral blossom fell within a day."],
	["ubiquitous", "adjective", "Found everywhere at the same time", "Mobile phones have become ubiquitous."],
	["serendipity", "noun", "Finding something good by happy chance", "By serendipity, she met her oldest friend abroad."],
	["magnanimous", "adjective", "Generous and forgiving, especially to a rival", "The magnanimous winner praised her opponent."],
	["juxtapose", "verb", "To place side by side to highlight contrast", "The artist juxtaposes light and shadow."],
	["quintessential", "adjective", "Representing the perfect example of a quality", "It was the quintessential seaside village."],
	["labyrinth", "noun", "A complicated maze of paths or passages", "They lost their way in the stone labyrinth."],
	["nostalgia", "noun", "A warm longing for the past", "Old songs filled him with nostalgia."],
	["paradox", "noun", "A statement that seems contradictory yet true", "Less is more is a famous paradox."],
	["rhetoric", "noun", "The art of persuasive speaking or writing", "His rhetoric swayed the whole assembly."],
	["solitude", "noun", "The state of being alone, often peacefully", "She enjoyed the solitude of the mountain cabin."],
	["tenacious", "adjective", "Holding firmly to a purpose; not giving up", "A tenacious climber reached the summit."],
	["venerable", "adjective", "Respected because of age or wisdom", "The venerable oak shaded the village green."],
	["whimsical", "adjective", "Playfully quaint or fanciful", "A whimsical clock chimed with birdsong."],
	["zealous", "adjective", "Full of passionate enthusiasm for a cause", "Zealous volunteers rebuilt the hall in a weekend."],
	["candid", "adjective", "Truthful and straightforward; frank", "Her candid feedback improved the design."],
]

const SET_SIZE := 8
var queue: Array = [] # word indices still to master (missed ones rejoin)
var current: int = -1
var phase: String = "front" # front -> back -> quiz -> reveal
var flip_t: float = 0.0 # 0 front, 1 back
var flipping: bool = false
var options: Array = [] # definition strings
var correct_idx: int = 0
var picked: int = -1
var reveal_timer: float = 0.0
var mastered: int = 0
var hearts: int = 3
var streak: int = 0
var best_streak: int = 0
var seen_count: int = 0
var time_left: float = 20.0
var time_total: float = 20.0
var total_score: int = 0
var finished: bool = false
var returns: int = 0 # how many times missed cards came back

const LETTERS := ["A", "B", "C", "D"]
const OPT_COLORS := [Color("#e8873a"), Color("#2a9d8f"), Color("#7b6fd0"), Color("#d65d8f")]

func config() -> Dictionary:
	return {
		"title": "Vocabulary Flashcards Quest",
		"tagline": "Flip the cards, master the words, grow your word power!",
		"howto": "Tap a flashcard to flip it and read the definition and example. Then tap TEST ME and choose the correct definition from four options.\n\nWords you miss come back later in the same set, so you keep meeting them until they stick. Master all 8 cards to clear the set — but three wrong answers end the quest.\n\nHigher levels unlock harder word tiers. Keys: Space flips / tests, 1-4 answer.",
		"seed": 12646, "sfx_base": 587.3,
		"music_notes": [587.3, 659.3, 784.0, 880.0, 784.0, 659.3],
		"palette": {"bg_top": Color("#0b2e3f"), "bg_bottom": Color("#14635d"), "accent": Color("#ffb703"), "accent2": Color("#ff7a9e"), "panel": Color("#123f4d")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	# stacked flashcards, front card with a big letter
	for i in 3:
		var off := Vector2((i - 1) * r * 0.22, (1 - i) * r * 0.16)
		var rect := Rect2(c + off - Vector2(r * 0.78, r * 0.58), Vector2(r * 1.56, r * 1.16))
		rr(rect, [Color("#2a9d8f"), Color("#ff7a9e"), Color("#fff6e0")][i], r * 0.16, Color(0, 0, 0, 0.18), 2)
	text_center("Aa", c + Vector2(r * 0.22, -r * 0.22), r * 0.85, Color("#0b2e3f"), r * 1.5)
	for i in 3:
		var y := c.y + r * (0.22 + i * 0.2)
		draw_line(c + Vector2(-r * 0.28, y), c + Vector2(r * (0.72 - i * 0.14), y), Color("#9db8a6"), r * 0.07)
	draw_circle(c + Vector2(r * 0.95, -r * 0.78), r * 0.3, col("accent"))
	text_center("★", c + Vector2(r * 0.95, -r * 0.78), r * 0.42, Color("#7a5200"), r * 0.6)

func _pool() -> Array:
	# level 1: tier 0; level 2: tiers 0-1; level 3+: tiers 1-2 (harder)
	var tiers: Array = [0] if level <= 1 else ([0, 1] if level == 2 else [1, 2])
	var out: Array = []
	for t in tiers:
		for i in 16:
			out.append(int(t) * 16 + i)
	return out

func game_start() -> void:
	if level == 1:
		total_score = 0
	score = total_score
	hearts = 3
	streak = 0
	best_streak = 0
	mastered = 0
	seen_count = 0
	returns = 0
	finished = false
	var pool := _pool()
	pool.shuffle()
	queue = pool.slice(0, SET_SIZE)
	_next_card()
	set_hint("Tap the card to flip it and learn the word!")

func setup_demo() -> void:
	total_score = 640
	score = 640
	mastered = 4
	hearts = 3
	streak = 3
	best_streak = 3
	seen_count = 5
	queue = [16, 20, 24] # three still to go after this one
	current = 0 # serene
	_load_options()
	phase = "quiz"
	flip_t = 1.0
	flipping = false
	picked = -1
	time_total = 20.0
	time_left = 14.0

func _next_card() -> void:
	if queue.is_empty():
		_finish_set()
		return
	current = int(queue[0])
	phase = "front"
	flip_t = 0.0
	flipping = false
	picked = -1
	seen_count += 1

func _load_options() -> void:
	var pool := _pool()
	pool.erase(current)
	pool.shuffle()
	options = [str(WORDS[current][2])]
	for i in 3:
		options.append(str(WORDS[int(pool[i])][2]))
	options.shuffle()
	correct_idx = options.find(str(WORDS[current][2]))

func _start_quiz() -> void:
	_load_options()
	phase = "quiz"
	picked = -1
	time_total = maxf(12.0, 21.0 - float(level))
	time_left = time_total
	play_sfx("pop", 1.2)

func game_update(delta: float) -> void:
	if finished:
		return
	if flipping:
		flip_t = clampf(flip_t + delta * 3.2, 0.0, 1.0)
		if flip_t >= 1.0:
			flipping = false
	if phase == "reveal":
		reveal_timer -= delta
		if reveal_timer <= 0.0:
			_advance()
	elif phase == "quiz" and picked < 0:
		time_left -= delta
		if time_left <= 0.0:
			time_left = 0.0
			_answer(-1)

func _answer(idx: int) -> void:
	if phase != "quiz" or picked >= 0 or finished:
		return
	picked = idx
	phase = "reveal"
	reveal_timer = 1.7
	if idx == correct_idx:
		streak += 1
		best_streak = maxi(best_streak, streak)
		mastered += 1
		var gain := 100 + int(time_left) * 5 + (streak - 1) * 20
		total_score += gain
		score = total_score
		play_sfx("match", 1.1 + float(streak) * 0.04)
		burst(Vector2(W / 2.0, H * 0.34), col("accent"), 20, 300.0)
		floater(Vector2(W / 2.0, H * 0.28), "+" + str(gain), col("accent"))
		set_hint("Mastered: " + str(WORDS[current][0]) + "!")
	else:
		streak = 0
		hearts -= 1
		add_shake(7.0)
		play_sfx("hit", 0.85)
		set_hint("It means: " + str(WORDS[current][2]) + " — it will return!")

func _advance() -> void:
	if hearts <= 0:
		finished = true
		finish_game(false, "You mastered " + str(mastered) + " of " + str(SET_SIZE) + " words. The missed cards will be waiting for a rematch!", "Quest Paused")
		return
	queue.remove_at(0)
	if picked != correct_idx:
		# spaced repetition: the missed card rejoins a few cards later
		returns += 1
		var at := mini(queue.size(), 3)
		queue.insert(at, current)
	if queue.is_empty():
		_finish_set()
		return
	_next_card()

func _finish_set() -> void:
	finished = true
	var bonus := hearts * 100
	total_score += bonus
	score = total_score
	var tier_name := "Starter" if level <= 1 else ("Explorer" if level == 2 else "Scholar")
	finish_game(true, "All " + str(SET_SIZE) + " " + tier_name + " words mastered, best streak " + str(best_streak) + ", +" + str(bonus) + " heart bonus. Next set unlocks harder words!", "Set Mastered!")

func _card_rect() -> Rect2:
	var w := W - 2.0 * margin() - 30.0 * S
	return Rect2(W / 2.0 - w / 2.0, top_y() + 210.0 * S, w, 400.0 * S)

func game_press(pos: Vector2) -> void:
	if finished:
		return
	if phase == "front" and _card_rect().has_point(pos):
		_flip()
	elif phase == "back" and _card_rect().has_point(pos):
		_start_quiz()

func _flip() -> void:
	if phase != "front":
		return
	phase = "back"
	flipping = true
	play_sfx("pop", 0.95)

func game_button(id: String) -> bool:
	if id == "flip":
		_flip()
		return true
	if id == "test":
		if phase == "back":
			_start_quiz()
		return true
	if id.begins_with("ans"):
		_answer(int(id.substr(3)))
		return true
	return false

func game_key(keycode: int, pressed: bool) -> void:
	if not pressed:
		return
	match keycode:
		KEY_SPACE, KEY_ENTER:
			if phase == "front":
				_flip()
			elif phase == "back":
				_start_quiz()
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
	# bookshelf silhouettes along the bottom
	for i in 12:
		var bw := W / 12.0
		var bh := (70.0 + float((i * 37) % 50)) * S
		var cols := [Color("#7b3f2a", 0.55), Color("#2a5d8f", 0.55), Color("#8f2a4d", 0.55), Color("#2a8f5d", 0.55)]
		rr(Rect2(i * bw + 4.0 * S, H - bh, bw - 8.0 * S, bh), cols[i % 4], 6.0 * S)
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	var y := top_y() + 92.0 * S
	for i in 3:
		_draw_heart(Vector2(margin() + 30.0 * S + i * 52.0 * S, y), 22.0 * S, Color("#ff5964") if i < hearts else Color(1, 1, 1, 0.2))
	if streak >= 2:
		chip(Rect2(W / 2.0 - 105.0 * S, y - 26.0 * S, 210.0 * S, 52.0 * S), "STREAK x" + str(streak), 26.0)
	chip(Rect2(W - margin() - 238.0 * S, y - 26.0 * S, 238.0 * S, 52.0 * S), "CARD " + str(mini(seen_count, 99)) + "  •  " + str(queue.size()) + " LEFT", 24.0)
	# mastery meter
	var my := y + 52.0 * S
	text_left("MASTERY", Vector2(margin() + 6.0 * S, my), 24.0 * S, Color(1, 1, 1, 0.85))
	var bar := Rect2(margin() + 150.0 * S, my - 15.0 * S, W - 2.0 * margin() - 230.0 * S, 30.0 * S)
	rr(bar, Color(0, 0, 0, 0.4), 15.0 * S)
	var frac := float(mastered) / float(SET_SIZE)
	if frac > 0.0:
		rr(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), Color("#2ee66b"), 15.0 * S)
	for i in SET_SIZE:
		var sx := bar.position.x + bar.size.x * (float(i) + 0.5) / float(SET_SIZE)
		draw_circle(Vector2(sx, bar.get_center().y), 7.0 * S, Color.WHITE if i < mastered else Color(1, 1, 1, 0.3))
	text_right(str(mastered) + "/" + str(SET_SIZE), Vector2(W - margin() - 4.0 * S, my), 26.0 * S, Color.WHITE)
	_draw_card()
	# phase area under the card
	var ay := _card_rect().end.y + 34.0 * S
	if phase == "front":
		var bw2 := minf(440.0 * S, W - 2.0 * margin())
		add_button("flip", Rect2(W / 2.0 - bw2 / 2.0, ay, bw2, 92.0 * S), "FLIP CARD", col("accent"), Color("#4a3200"), 38.0)
		text_center("Say the meaning in your head first!", Vector2(W / 2.0, ay + 140.0 * S), 27.0 * S, Color(1, 1, 1, 0.85), W - 80.0 * S)
	elif phase == "back":
		var bw2 := minf(440.0 * S, W - 2.0 * margin())
		add_button("test", Rect2(W / 2.0 - bw2 / 2.0, ay, bw2, 92.0 * S), "TEST ME", Color("#2ee66b"), Color("#063d16"), 38.0)
		text_center("Now prove it — pick the right definition.", Vector2(W / 2.0, ay + 140.0 * S), 27.0 * S, Color(1, 1, 1, 0.85), W - 80.0 * S)
	else:
		# quiz timer
		var tbar := Rect2(_card_rect().position.x, ay - 8.0 * S, _card_rect().size.x, 18.0 * S)
		rr(tbar, Color(0, 0, 0, 0.4), 9.0 * S)
		var tf := clampf(time_left / time_total, 0.0, 1.0)
		var tc := Color("#2ee66b") if tf > 0.4 else (col("accent") if tf > 0.2 else Color("#ff5964"))
		if phase == "quiz":
			rr(Rect2(tbar.position, Vector2(tbar.size.x * tf, tbar.size.y)), tc, 9.0 * S)
		var oy := ay + 30.0 * S
		var ow := _card_rect().size.x
		var oh := 104.0 * S
		for i in 4:
			var rect := Rect2(_card_rect().position.x, oy + i * (oh + 18.0 * S), ow, oh)
			var c: Color = OPT_COLORS[i]
			if phase == "reveal":
				if i == correct_idx:
					c = Color("#2ee66b")
				elif i == picked:
					c = Color("#ff5964")
				else:
					c = Color(OPT_COLORS[i], 0.4)
			# definition options can be long: draw wrapped text on a panel-button
			rr(rect, c, 20.0 * S, Color(1, 1, 1, 0.4), 2)
			draw_circle(rect.position + Vector2(42.0, oh / (2.0 * S)) * S, 27.0 * S, Color(0, 0, 0, 0.3))
			text_center(LETTERS[i], rect.position + Vector2(42.0, oh / (2.0 * S)) * S, 32.0 * S, Color.WHITE, 60.0 * S)
			var lines := wrap_lines(str(options[i]), 29.0 * S, ow - 130.0 * S)
			var ly := rect.get_center().y - float(lines.size() - 1) * 19.0 * S
			for li in lines.size():
				text_left(str(lines[li]), Vector2(rect.position.x + 88.0 * S, ly + li * 38.0 * S), 29.0 * S, Color.WHITE)
			buttons.append({"id": "ans" + str(i), "rect": rect, "label": "", "color": c, "tc": Color.WHITE, "fs": 30.0})

func _draw_card() -> void:
	var rect := _card_rect()
	# stacked cards behind, one per remaining queue card (max 3 shown)
	for i in range(mini(3, queue.size()), 0, -1):
		var off := Vector2(i * 10.0, -i * 12.0) * S
		rr(Rect2(rect.position + off, rect.size), Color("#1d6a63", 0.85), 30.0 * S, Color(1, 1, 1, 0.2), 2)
	var squeeze := absf(1.0 - 2.0 * flip_t) if phase == "back" else 1.0
	var w := rect.size.x * maxf(squeeze, 0.06)
	var r := Rect2(W / 2.0 - w / 2.0, rect.position.y, w, rect.size.y)
	# definition visible while studying and on reveal; hidden during the quiz
	var show_back := (phase == "back" and flip_t > 0.5) or phase == "reveal"
	var face := Color("#fff6e0") if show_back else Color("#fdfdf8")
	rr(r, face, 30.0 * S, col("accent"), 4)
	rr(Rect2(r.position, Vector2(r.size.x, 64.0 * S)), col("accent2") if show_back else col("accent"), 30.0 * S)
	rr(Rect2(r.position + Vector2(0, 34.0 * S), Vector2(r.size.x, 30.0 * S)), col("accent2") if show_back else col("accent"), 4.0 * S)
	if squeeze < 0.25:
		return
	var word: Array = WORDS[current]
	var tier_name: String = ["STARTER WORD", "EXPLORER WORD", "SCHOLAR WORD"][current / 16]
	text_center(tier_name, Vector2(W / 2.0, r.position.y + 33.0 * S), 26.0 * S, Color(0, 0, 0, 0.65), r.size.x - 30.0 * S)
	if not show_back:
		text_center(str(word[0]), Vector2(W / 2.0, r.position.y + 185.0 * S), 84.0 * S, Color("#0b2e3f"), r.size.x - 40.0 * S)
		chip(Rect2(W / 2.0 - 120.0 * S, r.position.y + 240.0 * S, 240.0 * S, 50.0 * S), str(word[1]), 26.0)
		text_center("which definition fits?" if phase == "quiz" else "tap to flip", Vector2(W / 2.0, r.end.y - 52.0 * S), 28.0 * S, Color("#7a8a7a"), r.size.x - 40.0 * S)
		# corner sparkle
		draw_circle(r.position + Vector2(r.size.x - 52.0 * S, 112.0 * S), 16.0 * S, col("accent"))
		text_center("★", r.position + Vector2(r.size.x - 52.0 * S, 112.0 * S), 24.0 * S, Color("#7a5200"), 40.0 * S)
	else:
		text_center(str(word[0]) + "  •  " + str(word[1]), Vector2(W / 2.0, r.position.y + 118.0 * S), 40.0 * S, Color("#0b2e3f"), r.size.x - 40.0 * S)
		var ey := draw_wrapped(str(word[2]), W / 2.0, r.position.y + 185.0 * S, 38.0 * S, Color("#14532d"), r.size.x - 80.0 * S, 1.25)
		draw_line(Vector2(W / 2.0 - 90.0 * S, ey + 12.0 * S), Vector2(W / 2.0 + 90.0 * S, ey + 12.0 * S), col("accent"), 4.0 * S)
		draw_wrapped("\"" + str(word[3]) + "\"", W / 2.0, ey + 58.0 * S, 30.0 * S, Color("#4a5a52"), r.size.x - 90.0 * S, 1.25)
