extends "res://scripts/framework.gd"
# Word Connect Trails — swipe around a letter wheel to spell words.
# Every target/bonus word was validated against its wheel's letters.

const WHEELS := [
	{"letters": "CASTLE", "targets": ["CASTLE", "CAST", "LATE", "SALE", "SEAL", "LACE"],
		"bonus": ["TALE", "CASE", "LAST", "SALT", "EAST", "SEAT", "ACT", "CAT", "LET", "SET", "EAT", "TEA", "ACE"]},
	{"letters": "PLANET", "targets": ["PLANET", "PLANE", "PLANT", "PLATE", "PETAL", "LEANT"],
		"bonus": ["LANE", "PANE", "TALE", "LATE", "NEAT", "ANT", "PET", "TEN", "NET", "EAT", "TEA", "ATE", "PAN", "TAP", "PAT", "LET", "NAP", "PEN"]},
	{"letters": "GARDEN", "targets": ["GARDEN", "DANGER", "RANGE", "ANGER", "GRADE", "GRAND"],
		"bonus": ["DRAG", "DEAR", "GEAR", "READ", "NEAR", "EARN", "DARE", "AGED", "AND", "RED", "EAR", "AGE", "END", "DEN"]},
	{"letters": "WINTER", "targets": ["WINTER", "WINE", "TWIN", "WIRE", "TIRE", "RENT"],
		"bonus": ["TERN", "WREN", "RITE", "TIER", "WENT", "TIN", "WIN", "TEN", "NET", "WIT", "NEW", "IRE", "TINE"]},
	{"letters": "RAINBOW", "targets": ["RAINBOW", "BRAIN", "BROWN", "ROBIN", "BARN", "WARN"],
		"bonus": ["BOW", "ROW", "AIR", "RAIN", "BORN", "IRON", "WORN", "BAR", "RAN", "WIN", "RIB", "ORB", "WAR", "NOW"]},
	{"letters": "HARVEST", "targets": ["HARVEST", "HEARTS", "SHARE", "HEART", "EARTH", "HASTE"],
		"bonus": ["TEARS", "STARE", "VEST", "STAR", "RAVE", "SAVE", "HAVE", "HEAT", "SEAT", "EAST", "HATE", "RATE", "TEAR", "REST"]},
	{"letters": "PLANETS", "targets": ["PLANETS", "PLANET", "PLANTS", "PLANE", "PLANT", "PETAL"],
		"bonus": ["LEAST", "STEAL", "SLATE", "STALE", "PASTE", "LANE", "PANE", "TALE", "LATE", "NEAT", "SALE", "SEAL", "LAST", "SALT", "EAST", "SEAT"]},
	{"letters": "MOUNTAIN", "targets": ["MOUNTAIN", "NATION", "AMOUNT", "MOUNT", "UNION", "MOAT"],
		"bonus": ["MAIN", "MINT", "ANTI", "INTO", "ATOM", "UNIT", "AUNT", "MAN", "TAN", "ANT", "OUT", "TON", "NOT", "MOAN", "TUNA", "AUTO"]},
]

var wheel: Dictionary = {}
var letters: Array = [] # display order of wheel letters
var targets: Array = []
var found: Dictionary = {} # word -> true
var bonus_found: Array = []
var path: Array = [] # wheel indices in order
var dragging: bool = false
var dragged: bool = false
var hint_letters: Dictionary = {} # target word -> revealed count
var hints_left: int = 3
var time_left: float = 240.0
var ended: bool = false
var wrong_timer: float = 0.0

func config() -> Dictionary:
	return {
		"title": "Word Connect Trails",
		"tagline": "Swipe the letter wheel and fill every word slot!",
		"howto": "Drag across letters on the wheel to spell a word, then release. Or tap letters one by one and press SUBMIT.\n\nFill all the word slots before time runs out. Extra real words from the wheel earn bonus points. SHUFFLE spins the letters, HINT reveals a letter in a slot.",
		"seed": 12444, "sfx_base": 600.0,
		"music_notes": [392.0, 523.3, 587.3, 659.3, 587.3, 523.3],
		"palette": {"bg_top": Color("#082f49"), "bg_bottom": Color("#155e75"), "accent": Color("#22d3ee"), "accent2": Color("#a3e635"), "panel": Color("#0c2d3e")},
	}

func game_start() -> void:
	wheel = WHEELS[(level - 1) % WHEELS.size()]
	targets = wheel["targets"]
	found.clear()
	bonus_found.clear()
	hint_letters.clear()
	path.clear()
	dragging = false
	dragged = false
	hints_left = maxi(1, 4 - level / 2)
	time_left = maxf(150.0, 270.0 - float(level) * 15.0)
	ended = false
	wrong_timer = 0.0
	letters.clear()
	var src: String = wheel["letters"]
	for i in src.length():
		letters.append(src[i])
	letters.shuffle()
	set_hint("Drag across letters to spell a word!")

func _wheel_center() -> Vector2:
	return Vector2(W / 2.0, H * 0.63)

func _wheel_radius() -> float:
	return minf(W * 0.30, 205.0 * S)

func _letter_pos(i: int) -> Vector2:
	var a := -PI / 2.0 + float(i) * TAU / float(letters.size())
	return _wheel_center() + Vector2(cos(a), sin(a)) * _wheel_radius()

func _letter_at(pos: Vector2) -> int:
	for i in letters.size():
		if pos.distance_to(_letter_pos(i)) <= 58.0 * S:
			return i
	return -1

func _path_word() -> String:
	var t := ""
	for i in path:
		t += str(letters[int(i)])
	return t

func game_press(pos: Vector2) -> void:
	if ended:
		return
	var i := _letter_at(pos)
	if i < 0:
		return
	dragging = true
	dragged = false
	if i in path:
		# Tapping the last letter again undoes it; tapping an earlier one trims.
		var at: int = path.find(i)
		path = path.slice(0, at)
		play_sfx("pop", 0.8)
	else:
		path.append(i)
		play_sfx("pop", 1.0 + float(path.size()) * 0.07)

func game_drag(pos: Vector2, _relative: Vector2) -> void:
	if ended or not dragging:
		return
	var i := _letter_at(pos)
	if i < 0:
		return
	if path.size() >= 2 and i == int(path[path.size() - 2]):
		path.remove_at(path.size() - 1)
		dragged = true
		play_sfx("pop", 0.85)
	elif i not in path:
		path.append(i)
		dragged = true
		play_sfx("pop", 1.0 + float(path.size()) * 0.07)

func game_release(_pos: Vector2) -> void:
	if dragging and dragged and path.size() >= 3:
		_submit()
	dragging = false
	dragged = false

func _submit() -> void:
	if ended or path.is_empty():
		return
	var w := _path_word()
	if w.length() < 3:
		set_hint("Words need at least 3 letters.")
		path.clear()
		return
	if w in targets and not found.has(w):
		found[w] = true
		var pts := w.length() * 25
		add_score(pts)
		play_sfx("match", 1.1)
		burst(_wheel_center(), col("accent2"), 20, 280.0)
		floater(_wheel_center() - Vector2(0, _wheel_radius() + 60.0 * S), w + " +" + str(pts), col("accent2"))
		path.clear()
		if found.size() >= targets.size():
			ended = true
			var bonus := int(time_left) + bonus_found.size() * 20
			add_score(bonus)
			finish_game(true, "Every slot filled! Time bonus and " + str(bonus_found.size()) + " bonus words added +" + str(bonus) + ".", "Trail Complete!")
		return
	if w in wheel["bonus"] and w not in bonus_found:
		bonus_found.append(w)
		var pts := w.length() * 10
		add_score(pts)
		play_sfx("coin", 1.1)
		floater(_wheel_center() - Vector2(0, _wheel_radius() + 60.0 * S), "Bonus " + w + " +" + str(pts), col("accent"))
		path.clear()
		return
	if found.has(w) or w in bonus_found:
		set_hint(w + " already found!")
		play_sfx("bounce", 0.9)
	else:
		set_hint(w + " is not on this trail.")
		play_sfx("hit", 0.85)
		add_shake(4.0)
		wrong_timer = 0.5
	path.clear()

func game_button(id: String) -> bool:
	if state != State.PLAY or ended:
		return false
	match id:
		"submit":
			_submit()
			return true
		"clear":
			path.clear()
			play_sfx("pop", 0.8)
			return true
		"shuffle":
			path.clear()
			letters.shuffle()
			play_sfx("bounce", 1.25)
			return true
		"hintbtn":
			_do_hint()
			return true
	return false

func _do_hint() -> void:
	if hints_left <= 0:
		set_hint("No hints left!")
		play_sfx("hit", 0.8)
		return
	for w in targets:
		if not found.has(w):
			var shown: int = int(hint_letters.get(w, 0))
			if shown < str(w).length():
				hint_letters[w] = shown + 1
				hints_left -= 1
				add_score(-25)
				play_sfx("coin", 0.95)
				set_hint("Hint revealed a letter (-25).")
				return
	set_hint("Nothing left to hint!")

func game_key(keycode: int, pressed: bool) -> void:
	if not pressed or ended:
		return
	if keycode >= KEY_A and keycode <= KEY_Z:
		var ch := char(keycode)
		for i in letters.size():
			if str(letters[i]) == ch and i not in path:
				path.append(i)
				play_sfx("pop", 1.05)
				return
	elif keycode == KEY_BACKSPACE and not path.is_empty():
		path.remove_at(path.size() - 1)
	elif keycode == KEY_ENTER or keycode == KEY_SPACE:
		_submit()

func game_update(delta: float) -> void:
	if wrong_timer > 0.0:
		wrong_timer -= delta
	if ended:
		return
	time_left -= delta
	if time_left <= 30.0 and time_left + delta > 30.0:
		set_hint("30 seconds left on the trail!")
		play_sfx("hit", 1.3)
	if time_left <= 0.0:
		time_left = 0.0
		ended = true
		finish_game(false, "Time up! You found " + str(found.size()) + " of " + str(targets.size()) + " words plus " + str(bonus_found.size()) + " bonus words.", "Trail Lost")

func setup_demo() -> void:
	score = 420
	time_left = 168.0
	bonus_found = ["TALE", "EAST"]
	for i in mini(3, targets.size()):
		found[str(targets[i])] = true
	if targets.size() > 3:
		hint_letters[str(targets[3])] = 1
	# Show a trail spelling the start of an unfound target.
	path.clear()
	var goal: String = str(targets[3]) if targets.size() > 3 else ""
	var used: Array = []
	for ci in mini(4, goal.length()):
		for i in letters.size():
			if str(letters[i]) == goal[ci] and i not in used:
				used.append(i)
				path.append(i)
				break
	dragging = true
	dragged = true

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 0.98, Color(0, 0, 0, 0.3))
	draw_arc(c, r * 0.98, 0, TAU, 48, col("accent"), r * 0.05)
	var word := "TRAIL"
	var pts: Array = []
	for i in 6:
		var a := -PI / 2.0 + i * TAU / 6.0
		var p := c + Vector2(cos(a), sin(a)) * r * 0.72
		pts.append(p)
		draw_circle(p, r * 0.27, Color("#e0f2fe") if i < 5 else Color(1, 1, 1, 0.35))
		if i < 5:
			text_center(word[i], p, r * 0.34, Color("#082f49"), r * 0.5)
	for i in 4:
		draw_line(pts[i], pts[i + 1], col("accent2"), r * 0.09)
	draw_circle(c, r * 0.2, col("accent2"))
	text_center("★", c, r * 0.28, Color("#082f49"), r * 0.4)

func game_draw() -> void:
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	var mins := int(time_left) / 60
	var secs := int(time_left) % 60
	chip(Rect2(margin(), top_y() + 68.0 * S, 210.0 * S, 52.0 * S), "TIME  " + str(mins) + ":" + ("0" if secs < 10 else "") + str(secs), 25.0)
	chip(Rect2(W / 2.0 - 110.0 * S, top_y() + 68.0 * S, 220.0 * S, 52.0 * S), "WORDS  " + str(found.size()) + "/" + str(targets.size()), 25.0)
	chip(Rect2(W - margin() - 210.0 * S, top_y() + 68.0 * S, 210.0 * S, 52.0 * S), "BONUS  " + str(bonus_found.size()), 25.0)
	# target slots, two columns
	var slot_y := top_y() + 140.0 * S
	var col_w := (W - 2.0 * margin() - 16.0 * S) / 2.0
	for i in targets.size():
		var w: String = targets[i]
		var cx := margin() + (i % 2) * (col_w + 16.0 * S)
		var cy := slot_y + (i / 2) * 64.0 * S
		var rect := Rect2(cx, cy, col_w, 54.0 * S)
		var is_found := found.has(w)
		rr(rect, Color("#365314") if is_found else Color(0, 0, 0, 0.32), 14.0 * S, col("accent2") if is_found else Color(1, 1, 1, 0.3), 2)
		var shown := w.length() if is_found else int(hint_letters.get(w, 0))
		var display := ""
		for ci in w.length():
			display += (w[ci] if ci < shown else "_") + (" " if ci < w.length() - 1 else "")
		text_center(display, rect.get_center(), 30.0 * S, Color.WHITE if is_found else Color(1, 1, 1, 0.85), col_w - 12.0 * S)
		if is_found:
			text_center("★", Vector2(rect.end.x - 24.0 * S, rect.get_center().y), 24.0 * S, col("accent2"), 40.0 * S)
	# current word bubble
	var bubble_y := slot_y + 3.0 * 64.0 * S + 34.0 * S
	var cur := _path_word()
	if cur != "":
		var bw := maxf(190.0 * S, float(cur.length()) * 44.0 * S + 50.0 * S)
		var brect := Rect2(W / 2.0 - bw / 2.0, bubble_y - 32.0 * S, bw, 64.0 * S)
		rr(brect, Color("#fca5a5") if wrong_timer > 0.0 else col("accent"), 32.0 * S)
		text_center(cur, brect.get_center(), 38.0 * S, Color("#082f49"), bw)
	else:
		text_center("Swipe letters to spell a word", Vector2(W / 2.0, bubble_y), 27.0 * S, Color(1, 1, 1, 0.75), W - 2.0 * margin())
	# wheel
	var center := _wheel_center()
	var radius := _wheel_radius()
	draw_circle(center, radius + 74.0 * S, Color(0, 0, 0, 0.28))
	draw_arc(center, radius + 74.0 * S, 0, TAU, 64, Color(col("accent"), 0.55), 4.0 * S)
	draw_arc(center, radius, 0, TAU, 64, Color(1, 1, 1, 0.18), 3.0 * S)
	# trail line under letter discs
	for i in range(path.size() - 1):
		draw_line(_letter_pos(int(path[i])), _letter_pos(int(path[i + 1])), col("accent2"), 16.0 * S)
	for i in letters.size():
		var p := _letter_pos(i)
		var in_path := i in path
		var bob := 0.0 if in_path else sin(time * 2.2 + float(i) * 1.1) * 2.5 * S
		var pp := p + Vector2(0, bob)
		draw_circle(pp + Vector2(0, 5.0 * S), 52.0 * S, Color(0, 0, 0, 0.3))
		draw_circle(pp, 52.0 * S, col("accent2") if in_path else Color("#e0f2fe"))
		draw_arc(pp, 52.0 * S, 0, TAU, 40, Color.WHITE if in_path else col("accent"), 4.0 * S)
		text_center(str(letters[i]), pp, 48.0 * S, Color("#082f49"), 90.0 * S)
		if in_path:
			var order: int = path.find(i)
			draw_circle(pp + Vector2(36, -36) * S, 17.0 * S, col("accent"))
			text_center(str(order + 1), pp + Vector2(36, -36) * S, 22.0 * S, Color("#082f49"), 34.0 * S)
	draw_circle(center, 40.0 * S, Color(0, 0, 0, 0.3))
	text_center(str(found.size()) + "/" + str(targets.size()), center, 30.0 * S, Color.WHITE, 80.0 * S)
	# controls
	var cy := center.y + radius + 96.0 * S
	var bw2 := (W - 2.0 * margin() - 36.0 * S) / 4.0
	add_button("shuffle", Rect2(margin(), cy, bw2, 72.0 * S), "SHUFFLE", Color(1, 1, 1, 0.2), Color.WHITE, 24.0)
	add_button("clear", Rect2(margin() + bw2 + 12.0 * S, cy, bw2, 72.0 * S), "CLEAR", Color(1, 1, 1, 0.2), Color.WHITE, 24.0)
	add_button("hintbtn", Rect2(margin() + 2.0 * (bw2 + 12.0 * S), cy, bw2, 72.0 * S), "HINT (" + str(hints_left) + ")", col("accent"), Color("#082f49"), 24.0)
	add_button("submit", Rect2(margin() + 3.0 * (bw2 + 12.0 * S), cy, bw2, 72.0 * S), "SUBMIT", col("accent2"), Color("#1a2e05"), 24.0)
