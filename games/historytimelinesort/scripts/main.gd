extends "res://scripts/framework.gd"
# History Timeline Sort (landscape) — drag event cards into chronological
# slots, oldest to newest. Three era sets per level (Ancient, Inventions,
# Exploration, Modern rotate), check reveals the true years, accuracy
# decides the win. 49 events with verified years; later levels use more
# cards with closer dates and less time.

const ERA_NAMES := ["Ancient World", "Great Inventions", "Exploration", "Modern Era"]
const ERA_COLORS := [Color("#e0a458"), Color("#38e1ff"), Color("#2ee66b"), Color("#ff7ad9")]
# [year, event] — negative year = BC. Each era sorted oldest first.
const ERAS := [
	[[-2560, "Great Pyramid of Giza completed"], [-776, "First Olympic Games in Greece"], [-753, "Rome founded (traditional date)"], [-551, "Confucius is born in China"], [-508, "Democratic reforms begin in Athens"], [-336, "Alexander the Great becomes king"], [-221, "Qin Shi Huang unifies China"], [-44, "Julius Caesar is assassinated"], [-27, "Augustus becomes first Roman emperor"], [79, "Vesuvius destroys Pompeii"], [476, "Western Roman Empire falls"], [537, "Hagia Sophia completed in Constantinople"]],
	[[105, "Paper-making described in China"], [1040, "Movable type printing in China"], [1440, "Gutenberg's printing press"], [1608, "First telescope patented"], [1712, "Newcomen steam engine built"], [1783, "First hot-air balloon flight"], [1825, "First public steam railway opens"], [1876, "Telephone patented by Bell"], [1879, "Edison's practical light bulb"], [1903, "Wright brothers' first powered flight"], [1928, "Fleming discovers penicillin"], [1947, "First transistor demonstrated"], [1989, "World Wide Web invented"]],
	[[1275, "Marco Polo reaches China"], [1492, "Columbus reaches the Americas"], [1498, "Vasco da Gama reaches India by sea"], [1522, "Magellan expedition completes world voyage"], [1607, "Jamestown colony founded"], [1770, "Cook charts Australia's east coast"], [1804, "Lewis and Clark expedition sets out"], [1869, "Suez Canal opens"], [1914, "Panama Canal opens"], [1953, "Everest first climbed"], [1961, "Gagarin becomes first human in space"], [1969, "First Moon landing"]],
	[[1912, "Titanic sinks on maiden voyage"], [1914, "First World War begins"], [1929, "Wall Street Crash starts Great Depression"], [1939, "Second World War begins"], [1945, "United Nations founded"], [1947, "India gains independence"], [1953, "DNA double helix described"], [1957, "Sputnik, first satellite, launched"], [1961, "Berlin Wall is built"], [1989, "Berlin Wall falls"], [2007, "First iPhone released"], [2015, "Paris climate agreement adopted"]],
]

const SETS := 3
var set_index: int = 0
var era_idx: int = 0
var cards: Array = [] # [year, label] in tray order
var slots: Array = [] # card index per slot, -1 empty
var selected: int = -1
var dragging: int = -1
var drag_pos := Vector2.ZERO
var press_pos := Vector2.ZERO
var drag_moved: bool = false
var phase: String = "place" # place -> reveal
var set_correct: int = 0
var total_correct: int = 0
var total_slots: int = 0
var time_left: float = 90.0
var time_total: float = 90.0
var total_score: int = 0
var finished: bool = false
var last_gain: int = 0

func config() -> Dictionary:
	return {
		"title": "History Timeline Sort",
		"tagline": "Drag the events into order — oldest to newest!",
		"howto": "Drag each event card into a timeline slot, oldest on the left and newest on the right. You can also tap a card, then tap a slot. Tap a placed card to pick it back up.\n\nPress CHECK ORDER when every slot is filled — the true years are revealed and each correct slot scores. Clear 3 era sets with at least 60% accuracy to win.\n\nLater levels add a sixth card, closer dates and a shorter timer.",
		"seed": 13050, "sfx_base": 440.0,
		"music_notes": [440.0, 523.3, 587.3, 659.3, 587.3, 523.3],
		"palette": {"bg_top": Color("#2e1a0f"), "bg_bottom": Color("#5a3a1a"), "accent": Color("#e0a458"), "accent2": Color("#7fd4c1"), "panel": Color("#3d2817")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	# timeline with event cards on nodes + a small clock
	draw_line(c + Vector2(-r * 1.15, r * 0.35), c + Vector2(r * 1.15, r * 0.35), col("accent"), r * 0.07)
	draw_colored_polygon(PackedVector2Array([c + Vector2(r * 1.28, r * 0.35), c + Vector2(r * 1.02, r * 0.2), c + Vector2(r * 1.02, r * 0.5)]), col("accent"))
	var cols := [Color("#e0a458"), Color("#38e1ff"), Color("#2ee66b")]
	for i in 3:
		var nx := c.x + (float(i) - 1.0) * r * 0.78
		var lift := r * (0.62 if i == 1 else 0.42)
		var card := Rect2(nx - r * 0.3, c.y + r * 0.35 - lift - r * 0.52, r * 0.6, r * 0.52)
		rr(card, Color("#f7ead0"), r * 0.08, cols[i], 4)
		rr(Rect2(card.position, Vector2(card.size.x, r * 0.15)), cols[i], r * 0.06)
		for ln in 2:
			draw_line(card.position + Vector2(r * 0.09, r * (0.28 + ln * 0.13)), card.position + Vector2(r * (0.51 - ln * 0.12), r * (0.28 + ln * 0.13)), Color("#8a6d3b"), r * 0.045)
		draw_line(Vector2(nx, card.end.y), Vector2(nx, c.y + r * 0.35), Color(1, 1, 1, 0.6), r * 0.04)
		draw_circle(Vector2(nx, c.y + r * 0.35), r * 0.11, cols[i])
		draw_arc(Vector2(nx, c.y + r * 0.35), r * 0.11, 0, TAU, 20, Color.WHITE, r * 0.035)
	# clock
	var clock := c + Vector2(r * 0.82, r * 0.82)
	draw_circle(clock, r * 0.34, Color("#f7ead0"))
	draw_arc(clock, r * 0.34, 0, TAU, 28, col("accent"), r * 0.06)
	var ha := -PI / 2.0 + time * 0.5
	draw_line(clock, clock + Vector2(cos(ha), sin(ha)) * r * 0.2, Color("#3d2817"), r * 0.05)
	var ma := -PI / 2.0 + time * 3.0
	draw_line(clock, clock + Vector2(cos(ma), sin(ma)) * r * 0.27, Color("#3d2817"), r * 0.04)

func _card_count() -> int:
	return 5 if level <= 1 else 6

func game_start() -> void:
	if level == 1:
		total_score = 0
	score = total_score
	set_index = 0
	total_correct = 0
	total_slots = 0
	finished = false
	_load_set()
	set_hint("Drag the cards into order: oldest first!")

func setup_demo() -> void:
	total_score = 540
	score = 540
	set_index = 1
	era_idx = 1
	total_correct = 4
	total_slots = 5
	# Inventions set, three already placed correctly, one selected in tray
	cards = [[1876, "Telephone patented by Bell"], [1440, "Gutenberg's printing press"], [1903, "Wright brothers' first powered flight"], [1712, "Newcomen steam engine built"], [1879, "Edison's practical light bulb"]]
	slots = [1, 3, -1, -1, 2]
	selected = 0
	dragging = -1
	phase = "place"
	time_total = 90.0
	time_left = 64.0

func _load_set() -> void:
	era_idx = (level - 1 + set_index) % ERA_NAMES.size()
	var events: Array = ERAS[era_idx]
	var n := _card_count()
	var stride := 2 if (level <= 1 and set_index == 0) else 1
	var span := (n - 1) * stride
	var start := rng.randi_range(0, maxi(0, events.size() - 1 - span))
	cards.clear()
	for i in n:
		var e: Array = events[start + i * stride]
		cards.append([int(e[0]), str(e[1])])
	cards.shuffle()
	slots.clear()
	for i in n:
		slots.append(-1)
	selected = -1
	dragging = -1
	phase = "place"
	set_correct = 0
	last_gain = 0
	time_total = maxf(55.0, 100.0 - float(level) * 10.0)
	time_left = time_total

func game_update(delta: float) -> void:
	if finished or phase != "place":
		return
	time_left -= delta
	if time_left <= 0.0:
		time_left = 0.0
		_check(true)

func _placed_count() -> int:
	var n := 0
	for s in slots:
		if int(s) >= 0:
			n += 1
	return n

func _slot_of(card: int) -> int:
	return slots.find(card)

func _check(timed_out: bool = false) -> void:
	if phase != "place" or finished:
		return
	if not timed_out and _placed_count() < slots.size():
		set_hint("Fill every slot first — " + str(slots.size() - _placed_count()) + " card(s) still in the tray!")
		play_sfx("hit", 0.7)
		return
	phase = "reveal"
	selected = -1
	dragging = -1
	# true order = cards sorted by year
	var order: Array = []
	for i in cards.size():
		order.append(i)
	order.sort_custom(func(a, b): return int(cards[a][0]) < int(cards[b][0]))
	set_correct = 0
	for s in slots.size():
		if int(slots[s]) == int(order[s]):
			set_correct += 1
	total_correct += set_correct
	total_slots += slots.size()
	last_gain = set_correct * 100
	if set_correct == slots.size():
		last_gain += int(time_left) * 2
	total_score += last_gain
	score = total_score
	if set_correct == slots.size():
		play_sfx("match", 1.25)
		burst(Vector2(W / 2.0, H * 0.4), col("accent"), 26, 320.0)
		set_hint("Perfect timeline! +" + str(last_gain))
	elif set_correct >= slots.size() / 2:
		play_sfx("coin", 1.1)
		set_hint(str(set_correct) + " of " + str(slots.size()) + " correct. +" + str(last_gain))
	else:
		play_sfx("hit", 0.8)
		add_shake(6.0)
		set_hint("Only " + str(set_correct) + " of " + str(slots.size()) + " — study the years!")

func _next_set() -> void:
	if phase != "reveal" or finished:
		return
	set_index += 1
	if set_index >= SETS:
		finished = true
		var acc := float(total_correct) / float(maxi(1, total_slots))
		if acc >= 0.6:
			var bonus := int(acc * 300.0)
			total_score += bonus
			score = total_score
			finish_game(true, str(total_correct) + " of " + str(total_slots) + " events in place (" + str(int(acc * 100.0)) + "% accuracy), +" + str(bonus) + " accuracy bonus. History remembers you!", "Timeline Master!")
		else:
			finish_game(false, str(total_correct) + " of " + str(total_slots) + " events in place (" + str(int(acc * 100.0)) + "% — you needed 60%). The past is patient; try again!", "Lost in Time")
		return
	_load_set()
	set_hint("New era: " + ERA_NAMES[era_idx] + " — oldest first!")

func game_button(id: String) -> bool:
	if id == "check":
		_check()
		return true
	if id == "clear":
		if phase == "place":
			for i in slots.size():
				slots[i] = -1
			selected = -1
			play_sfx("pop", 0.8)
		return true
	if id == "nextset":
		_next_set()
		return true
	return false

func _card_w() -> float:
	var n := cards.size()
	var gap := 16.0 * S
	return minf(216.0 * S, (W - 2.0 * margin() - gap * float(n - 1)) / float(n))

func _row_x(i: int) -> float:
	var n := cards.size()
	var gap := 16.0 * S
	var total := _card_w() * n + gap * float(n - 1)
	return W / 2.0 - total / 2.0 + i * (_card_w() + gap)

func _slot_rect(i: int) -> Rect2:
	return Rect2(_row_x(i), top_y() + 168.0 * S, _card_w(), 172.0 * S)

func _tray_rect(i: int) -> Rect2:
	return Rect2(_row_x(i), top_y() + 432.0 * S, _card_w(), 172.0 * S)

func game_press(pos: Vector2) -> void:
	if finished or phase != "place":
		return
	press_pos = pos
	drag_moved = false
	# tap an empty (or filled) slot while a card is selected -> place / swap
	if selected >= 0:
		for s in slots.size():
			if _slot_rect(s).has_point(pos):
				_place(selected, s)
				return
	# pick up a tray card
	for i in cards.size():
		if _slot_of(i) < 0 and _tray_rect(i).has_point(pos):
			selected = i
			dragging = i
			drag_pos = pos
			play_sfx("pop", 1.05)
			return
	# pick a placed card back up
	for s in slots.size():
		var ci := int(slots[s])
		if ci >= 0 and _slot_rect(s).has_point(pos):
			slots[s] = -1
			selected = ci
			dragging = ci
			drag_pos = pos
			play_sfx("pop", 0.95)
			return
	selected = -1

func game_drag(pos: Vector2, _relative: Vector2) -> void:
	if dragging >= 0:
		drag_pos = pos
		if pos.distance_to(press_pos) > 14.0 * S:
			drag_moved = true

func game_release(pos: Vector2) -> void:
	if dragging < 0 or phase != "place":
		dragging = -1
		return
	var card := dragging
	dragging = -1
	if drag_moved:
		for s in slots.size():
			if _slot_rect(s).grow(12.0 * S).has_point(pos):
				_place(card, s)
				return
		# dropped elsewhere: card returns to tray, stays selected
		selected = card
	else:
		selected = card # simple tap: keep selected for tap-a-slot

func _place(card: int, slot: int) -> void:
	var occupant := int(slots[slot])
	var from := _slot_of(card)
	if from >= 0:
		slots[from] = occupant
	slots[slot] = card
	selected = -1
	dragging = -1
	play_sfx("bounce", 1.1)
	burst(_slot_rect(slot).get_center(), ERA_COLORS[era_idx], 8, 160.0)
	if _placed_count() == slots.size():
		set_hint("All placed — press CHECK ORDER!")

func _year_text(y: int) -> String:
	if y < 0:
		return str(-y) + " BC"
	if y < 1000:
		return "AD " + str(y)
	return str(y)

func game_draw() -> void:
	# parchment vignette bands
	for i in 6:
		draw_rect(Rect2(0, H * float(i) / 6.0, W, H / 6.0 + 2.0), Color(0, 0, 0, 0.05 * float(i % 2)))
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	var by := top_y() + 88.0 * S
	chip(Rect2(margin(), by - 26.0 * S, 300.0 * S, 52.0 * S), "SET " + str(mini(set_index + 1, SETS)) + "/" + str(SETS) + "  •  " + ERA_NAMES[era_idx].to_upper(), 24.0)
	var acc_text := "ACCURACY  —" if total_slots == 0 else "ACCURACY  " + str(int(100.0 * float(total_correct) / float(total_slots))) + "%"
	chip(Rect2(margin() + 316.0 * S, by - 26.0 * S, 240.0 * S, 52.0 * S), acc_text, 24.0)
	# timer pill right
	var tf := clampf(time_left / time_total, 0.0, 1.0)
	var tc := Color("#2ee66b") if tf > 0.4 else (col("accent") if tf > 0.2 else Color("#ff5964"))
	var tbar := Rect2(W - margin() - 150.0 * S, by - 26.0 * S, 150.0 * S, 52.0 * S)
	rr(tbar, Color(0, 0, 0, 0.4), 26.0 * S)
	if phase == "place":
		rr(Rect2(tbar.position, Vector2(tbar.size.x * tf, tbar.size.y)), tc, 26.0 * S)
	text_center(str(int(ceil(time_left))) + "s", tbar.get_center(), 27.0 * S, Color.WHITE, tbar.size.x)
	text_center("OLDEST", Vector2(_slot_rect(0).get_center().x, top_y() + 140.0 * S), 26.0 * S, ERA_COLORS[era_idx], 220.0 * S)
	text_center("NEWEST", Vector2(_slot_rect(slots.size() - 1).get_center().x, top_y() + 140.0 * S), 26.0 * S, ERA_COLORS[era_idx], 220.0 * S)
	# timeline line behind slots
	var line_y := _slot_rect(0).get_center().y
	draw_line(Vector2(margin() - 6.0 * S, line_y), Vector2(W - margin() + 6.0 * S, line_y), Color(col("accent"), 0.55), 6.0 * S)
	draw_colored_polygon(PackedVector2Array([Vector2(W - margin() + 26.0 * S, line_y), Vector2(W - margin() - 2.0 * S, line_y - 13.0 * S), Vector2(W - margin() - 2.0 * S, line_y + 13.0 * S)]), col("accent"))
	# slots
	var order: Array = []
	for i in cards.size():
		order.append(i)
	order.sort_custom(func(a, b): return int(cards[a][0]) < int(cards[b][0]))
	for s in slots.size():
		var rect := _slot_rect(s)
		var ci := int(slots[s])
		if ci < 0:
			rr(rect, Color(0, 0, 0, 0.28), 18.0 * S, Color(1, 1, 1, 0.35), 2)
			draw_circle(rect.get_center(), 26.0 * S, Color(1, 1, 1, 0.14))
			text_center(str(s + 1), rect.get_center(), 34.0 * S, Color(1, 1, 1, 0.55), 80.0 * S)
		elif ci != dragging:
			var verdict := -1
			if phase == "reveal":
				verdict = 1 if ci == int(order[s]) else 0
			_draw_card(rect, ci, verdict, phase == "reveal")
	# tray label + cards
	text_left("EVENT CARDS — drag or tap, then tap a slot", Vector2(margin(), top_y() + 408.0 * S), 25.0 * S, Color(1, 1, 1, 0.85))
	for i in cards.size():
		if _slot_of(i) >= 0 or i == dragging:
			continue
		var rect := _tray_rect(i)
		if i == selected:
			rect.position.y -= 12.0 * S
		_draw_card(rect, i, -1, false)
	# dragging card on top
	if dragging >= 0 and drag_moved:
		var rect := Rect2(drag_pos - Vector2(_card_w() / 2.0, 86.0 * S), Vector2(_card_w(), 172.0 * S))
		_draw_card(rect, dragging, -1, false)
	# bottom buttons
	var btn_y := bottom_y() - 72.0 * S
	if phase == "place":
		var ready := _placed_count() == slots.size()
		add_button("clear", Rect2(W / 2.0 - 400.0 * S, btn_y, 230.0 * S, 64.0 * S), "CLEAR", Color(1, 1, 1, 0.18), Color.WHITE, 30.0)
		add_button("check", Rect2(W / 2.0 - 150.0 * S, btn_y, 380.0 * S, 64.0 * S), "CHECK ORDER", Color("#2ee66b") if ready else Color(1, 1, 1, 0.25), Color("#063d16") if ready else Color(1, 1, 1, 0.75), 32.0)
		text_right(str(_placed_count()) + "/" + str(slots.size()) + " placed", Vector2(W - margin(), btn_y + 32.0 * S), 27.0 * S, Color.WHITE)
	else:
		text_center(str(set_correct) + " of " + str(slots.size()) + " in the right place  •  +" + str(last_gain), Vector2(W / 2.0 - 190.0 * S, btn_y + 32.0 * S), 30.0 * S, Color.WHITE, 640.0 * S)
		add_button("nextset", Rect2(W / 2.0 + 170.0 * S, btn_y, 330.0 * S, 64.0 * S), "NEXT SET  ▶" if set_index + 1 < SETS else "SEE RESULT  ▶", col("accent"), Color("#3d2400"), 32.0)

func _draw_card(rect: Rect2, ci: int, verdict: int, show_year: bool) -> void:
	var border: Color = ERA_COLORS[era_idx]
	var bw2 := 3
	if ci == selected or ci == dragging:
		border = Color.WHITE
		bw2 = 5
	if verdict == 1:
		border = Color("#2ee66b")
		bw2 = 6
	elif verdict == 0:
		border = Color("#ff5964")
		bw2 = 6
	rr(Rect2(rect.position + Vector2(4, 6) * S, rect.size), Color(0, 0, 0, 0.35), 18.0 * S)
	rr(rect, Color("#f7ead0"), 18.0 * S, border, bw2)
	rr(Rect2(rect.position, Vector2(rect.size.x, 40.0 * S)), ERA_COLORS[era_idx], 18.0 * S)
	rr(Rect2(rect.position + Vector2(0, 22.0 * S), Vector2(rect.size.x, 18.0 * S)), ERA_COLORS[era_idx], 3.0 * S)
	if show_year:
		text_center(_year_text(int(cards[ci][0])), Vector2(rect.get_center().x, rect.position.y + 21.0 * S), 30.0 * S, Color(0, 0, 0, 0.72), rect.size.x - 16.0 * S)
	else:
		text_center("?", Vector2(rect.get_center().x, rect.position.y + 21.0 * S), 30.0 * S, Color(0, 0, 0, 0.6), 60.0 * S)
	var lines := wrap_lines(str(cards[ci][1]), 26.0 * S, rect.size.x - 30.0 * S)
	var ly := rect.position.y + 82.0 * S
	if lines.size() >= 4:
		ly = rect.position.y + 68.0 * S
	for li in mini(lines.size(), 4):
		text_center(str(lines[li]), Vector2(rect.get_center().x, ly + li * 33.0 * S), 26.0 * S, Color("#3d2817"), rect.size.x - 14.0 * S)
	if verdict >= 0:
		var badge := rect.position + Vector2(rect.size.x - 26.0 * S, 62.0 * S)
		draw_circle(badge, 21.0 * S, Color("#2ee66b") if verdict == 1 else Color("#ff5964"))
		text_center("✓" if verdict == 1 else "✗", badge, 28.0 * S, Color.WHITE, 48.0 * S)
