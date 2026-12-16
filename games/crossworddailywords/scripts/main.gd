extends "res://scripts/framework.gd"
# Crossword Daily Words — hand-authored mini crosswords with interlocking
# across/down entries. Placements verified: every crossing letter matches
# (checked by constructing each grid from the entry list below).

# Each puzzle: name + entries [word, row, col, dir(0=across,1=down), clue]
const PUZZLES := [
	{"name": "Garden Day", "entries": [
		["GARDEN", 2, 0, 0, "Where flowers and vegetables grow"],
		["GROW", 2, 0, 1, "Get bigger, like a seedling"],
		["BIRD", 0, 2, 1, "Feathered friend that can fly"],
		["NEST", 2, 5, 1, "A bird's home for its eggs"],
		["WALNUT", 5, 0, 0, "Hard-shelled nut from a tree"],
	]},
	{"name": "Ocean Day", "entries": [
		["OCEAN", 2, 0, 0, "Vast sea covering most of Earth"],
		["ORCA", 2, 0, 1, "Black-and-white whale"],
		["PEARL", 1, 2, 1, "Gem found inside an oyster"],
		["NET", 2, 4, 1, "Mesh used to catch fish"],
		["CARAT", 4, 0, 0, "Unit for weighing gemstones"],
	]},
	{"name": "Space Day", "entries": [
		["PLANET", 2, 0, 0, "Earth is one of these"],
		["PILOT", 2, 0, 1, "Person who flies an aircraft"],
		["STAR", 0, 2, 1, "Glowing ball of gas in space"],
		["EAST", 2, 4, 1, "Direction of the sunrise"],
		["ORBIT", 5, 0, 0, "Curved path around a planet"],
		["SUN", 0, 2, 0, "The star at our system's centre"],
	]},
	{"name": "Kitchen Day", "entries": [
		["KITCHEN", 2, 0, 0, "Room where meals are cooked"],
		["KNIFE", 2, 0, 1, "Tool for slicing bread"],
		["STEAM", 1, 2, 1, "Vapour rising from a kettle"],
		["CHEF", 1, 4, 1, "Professional cook"],
		["NUT", 2, 6, 1, "Almond or hazel, for example"],
		["CUP", 0, 4, 0, "You drink tea from this"],
	]},
	{"name": "Music Day", "entries": [
		["GUITAR", 2, 0, 0, "Six-stringed instrument"],
		["GRAND", 2, 0, 1, "___ piano, the big concert kind"],
		["PIANO", 1, 2, 1, "Instrument with black and white keys"],
		["ALTO", 2, 4, 1, "Low female singing voice"],
		["ROCK", 2, 5, 1, "Loud guitar music genre"],
		["DRUMS", 6, 0, 0, "You hit these to keep the beat"],
	]},
	{"name": "Winter Day", "entries": [
		["WINTER", 2, 0, 0, "Coldest season of the year"],
		["WOOL", 2, 0, 1, "Warm yarn from sheep"],
		["SNOW", 1, 2, 1, "White flakes that fall in winter"],
		["TREE", 2, 3, 1, "A pine is one of these"],
		["ROBIN", 2, 5, 1, "Bird with a red breast"],
		["SKI", 1, 2, 0, "Glide downhill on these"],
	]},
]
const KB_ROWS := ["QWERTYUIOP", "ASDFGHJKL", "ZXCVBNM"]

var puzzle: Dictionary = {}
var entries: Array = []
var solution: Dictionary = {} # "r,c" -> letter
var filled: Dictionary = {} # "r,c" -> letter typed
var locked: Dictionary = {} # "r,c" -> true (checked correct / hinted)
var wrong_flash: Dictionary = {} # "r,c" -> timer
var completed: Dictionary = {} # entry index -> true
var rows: int = 6
var cols: int = 6
var sel_entry: int = 0
var sel_cell: Vector2i = Vector2i(0, 0)
var mistakes: int = 0
var max_mistakes: int = 5
var hints_left: int = 3
var checks_left: int = 6
var time_left: float = 300.0
var ended: bool = false

func config() -> Dictionary:
	return {
		"title": "Crossword Daily Words",
		"tagline": "A fresh mini crossword to solve every day!",
		"howto": "Tap a square to select its word — tap again to switch between Across and Down. Type with the letter keyboard.\n\nCHECK locks correct letters but counts a mistake if any are wrong. HINT reveals one letter. Fill the whole grid before time or mistakes run out!",
		"seed": 12141, "sfx_base": 560.0,
		"music_notes": [392.0, 440.0, 523.3, 587.3, 523.3, 440.0],
		"palette": {"bg_top": Color("#172554"), "bg_bottom": Color("#1e3a5f"), "accent": Color("#f59e0b"), "accent2": Color("#38bdf8"), "panel": Color("#1e293b")},
	}

func _key(r: int, c: int) -> String:
	return str(r) + "," + str(c)

func game_start() -> void:
	puzzle = PUZZLES[(level - 1) % PUZZLES.size()]
	entries = puzzle["entries"]
	solution.clear()
	filled.clear()
	locked.clear()
	wrong_flash.clear()
	completed.clear()
	rows = 0
	cols = 0
	for e in entries:
		var w: String = e[0]
		for i in w.length():
			var r: int = int(e[1]) + (i if int(e[3]) == 1 else 0)
			var c: int = int(e[2]) + (i if int(e[3]) == 0 else 0)
			solution[_key(r, c)] = w[i]
			rows = maxi(rows, r + 1)
			cols = maxi(cols, c + 1)
	mistakes = 0
	max_mistakes = maxi(3, 6 - level)
	hints_left = maxi(1, 4 - level)
	checks_left = maxi(3, 7 - level)
	time_left = maxf(180.0, 360.0 - float(level) * 25.0)
	ended = false
	sel_entry = 0
	sel_cell = Vector2i(int(entries[0][2]), int(entries[0][1]))
	set_hint("Tap a square, then type the answer!")

func _entry_cells(idx: int) -> Array:
	var e: Array = entries[idx]
	var cells: Array = []
	for i in str(e[0]).length():
		var r: int = int(e[1]) + (i if int(e[3]) == 1 else 0)
		var c: int = int(e[2]) + (i if int(e[3]) == 0 else 0)
		cells.append(Vector2i(c, r))
	return cells

func _entry_number(idx: int) -> int:
	# Number entries in reading order of their start cell (shared starts share a number).
	var starts: Array = []
	for e in entries:
		var s := Vector2i(int(e[2]), int(e[1]))
		if s not in starts:
			starts.append(s)
	starts.sort_custom(func(a, b): return a.y < b.y or (a.y == b.y and a.x < b.x))
	var e: Array = entries[idx]
	return starts.find(Vector2i(int(e[2]), int(e[1]))) + 1

func _grid_rect() -> Rect2:
	var cell := minf((W - 2.0 * margin()) / float(cols), 468.0 * S / float(rows))
	var gw := cell * cols
	var gh := cell * rows
	return Rect2(W / 2.0 - gw / 2.0, top_y() + 196.0 * S + (468.0 * S - gh) / 2.0, gw, gh)

func _cell_size() -> float:
	return _grid_rect().size.x / float(cols)

func _cell_rect(cell: Vector2i) -> Rect2:
	var gr := _grid_rect()
	var cs := _cell_size()
	return Rect2(gr.position + Vector2(cell.x * cs, cell.y * cs), Vector2(cs, cs))

func game_press(pos: Vector2) -> void:
	if ended:
		return
	var gr := _grid_rect()
	if not gr.has_point(pos):
		return
	var cs := _cell_size()
	var cell := Vector2i(clampi(int((pos.x - gr.position.x) / cs), 0, cols - 1), clampi(int((pos.y - gr.position.y) / cs), 0, rows - 1))
	if not solution.has(_key(cell.y, cell.x)):
		return
	var containing: Array = []
	for i in entries.size():
		if cell in _entry_cells(i):
			containing.append(i)
	if containing.is_empty():
		return
	if cell == sel_cell and sel_entry in containing and containing.size() > 1:
		var at: int = containing.find(sel_entry)
		sel_entry = int(containing[(at + 1) % containing.size()])
	elif sel_entry not in containing:
		sel_entry = int(containing[0])
	sel_cell = cell
	play_sfx("pop", 1.15)

func _type_letter(ch: String) -> void:
	if ended:
		return
	var k := _key(sel_cell.y, sel_cell.x)
	if locked.has(k):
		_advance()
		return
	filled[k] = ch
	play_sfx("click", 1.1)
	_check_entry_complete()
	if _is_solved():
		_win()
		return
	_advance()

func _advance() -> void:
	var cells := _entry_cells(sel_entry)
	var at: int = cells.find(sel_cell)
	# Move to next empty cell in the entry, else next cell.
	for step in range(1, cells.size() + 1):
		var nxt: Vector2i = cells[(at + step) % cells.size()]
		if not filled.has(_key(nxt.y, nxt.x)) and not locked.has(_key(nxt.y, nxt.x)):
			sel_cell = nxt
			return
	if at >= 0 and at < cells.size() - 1:
		sel_cell = cells[at + 1]

func _backspace() -> void:
	if ended:
		return
	var k := _key(sel_cell.y, sel_cell.x)
	if filled.has(k) and not locked.has(k):
		filled.erase(k)
		play_sfx("pop", 0.8)
		return
	var cells := _entry_cells(sel_entry)
	var at: int = cells.find(sel_cell)
	if at > 0:
		sel_cell = cells[at - 1]
		var k2 := _key(sel_cell.y, sel_cell.x)
		if filled.has(k2) and not locked.has(k2):
			filled.erase(k2)
	play_sfx("pop", 0.8)

func _is_solved() -> bool:
	for k in solution:
		if str(filled.get(k, "")) != str(solution[k]):
			return false
	return true

func _check_entry_complete() -> void:
	for i in entries.size():
		if completed.has(i):
			continue
		var ok := true
		for cell in _entry_cells(i):
			if str(filled.get(_key(cell.y, cell.x), "")) != str(solution[_key(cell.y, cell.x)]):
				ok = false
				break
		if ok:
			completed[i] = true
			var pts := str(entries[i][0]).length() * 15
			add_score(pts)
			play_sfx("match", 1.05)
			var cells := _entry_cells(i)
			var mid: Vector2i = cells[cells.size() / 2]
			floater(_cell_rect(mid).get_center() - Vector2(0, 30.0 * S), str(entries[i][0]) + " +" + str(pts), col("accent2"))
			burst(_cell_rect(mid).get_center(), col("accent"), 14, 220.0)

func _win() -> void:
	if ended:
		return
	ended = true
	var bonus := int(time_left) + maxi(0, (max_mistakes - mistakes)) * 40
	add_score(bonus)
	finish_game(true, str(puzzle["name"]) + " solved! Time and accuracy bonus +" + str(bonus) + ".", "Crossword Complete!")

func _lose(msg: String) -> void:
	if ended:
		return
	ended = true
	finish_game(false, msg, "Puzzle Over")

func game_button(id: String) -> bool:
	if state != State.PLAY or ended:
		return false
	if id.begins_with("key_"):
		_type_letter(id.substr(4))
		return true
	match id:
		"back":
			_backspace()
			return true
		"check":
			_do_check()
			return true
		"hintbtn":
			_do_hint()
			return true
		"clue_prev":
			sel_entry = (sel_entry - 1 + entries.size()) % entries.size()
			sel_cell = _entry_cells(sel_entry)[0]
			play_sfx("click")
			return true
		"clue_next":
			sel_entry = (sel_entry + 1) % entries.size()
			sel_cell = _entry_cells(sel_entry)[0]
			play_sfx("click")
			return true
	return false

func _do_check() -> void:
	if checks_left <= 0:
		set_hint("No checks left!")
		play_sfx("hit", 0.8)
		return
	checks_left -= 1
	var wrong := 0
	var right := 0
	for k in filled:
		if locked.has(k):
			continue
		if str(filled[k]) == str(solution[k]):
			locked[k] = true
			right += 1
		else:
			wrong += 1
			wrong_flash[k] = 0.9
	if wrong > 0:
		mistakes += 1
		add_shake(5.0)
		play_sfx("hit", 0.85)
		set_hint(str(wrong) + " wrong letter(s) cleared. Mistakes " + str(mistakes) + "/" + str(max_mistakes))
		# Clear wrong letters after flash via update timer storing keys.
		for k in wrong_flash:
			filled.erase(k)
		if mistakes >= max_mistakes:
			_lose("Too many mistakes on " + str(puzzle["name"]) + ". The answers are revealed in spirit — try the next puzzle!")
			return
	else:
		add_score(right * 5)
		play_sfx("coin")
		set_hint("All checked letters are correct!")
	_check_entry_complete()
	if _is_solved():
		_win()

func _do_hint() -> void:
	if hints_left <= 0:
		set_hint("No hints left!")
		play_sfx("hit", 0.8)
		return
	# Reveal selected cell if needed, else first unsolved cell of entry.
	var target := sel_cell
	if str(filled.get(_key(target.y, target.x), "")) == str(solution[_key(target.y, target.x)]):
		for cell in _entry_cells(sel_entry):
			if str(filled.get(_key(cell.y, cell.x), "")) != str(solution[_key(cell.y, cell.x)]):
				target = cell
				break
	hints_left -= 1
	var k := _key(target.y, target.x)
	filled[k] = solution[k]
	locked[k] = true
	sel_cell = target
	add_score(-25)
	play_sfx("coin", 0.9)
	burst(_cell_rect(target).get_center(), col("accent2"), 12, 200.0)
	set_hint("Hint revealed a letter (-25).")
	_check_entry_complete()
	if _is_solved():
		_win()
	else:
		_advance()

func game_key(keycode: int, pressed: bool) -> void:
	if not pressed or ended:
		return
	if keycode >= KEY_A and keycode <= KEY_Z:
		_type_letter(char(keycode))
	elif keycode == KEY_BACKSPACE:
		_backspace()
	elif keycode == KEY_TAB:
		sel_entry = (sel_entry + 1) % entries.size()
		sel_cell = _entry_cells(sel_entry)[0]

func game_update(delta: float) -> void:
	for k in wrong_flash.keys():
		wrong_flash[k] = float(wrong_flash[k]) - delta
		if float(wrong_flash[k]) <= 0.0:
			wrong_flash.erase(k)
	if ended:
		return
	time_left -= delta
	if time_left <= 30.0 and time_left + delta > 30.0:
		set_hint("30 seconds left!")
		play_sfx("hit", 1.3)
	if time_left <= 0.0:
		time_left = 0.0
		_lose("Time up on " + str(puzzle["name"]) + "! You completed " + str(completed.size()) + " of " + str(entries.size()) + " words.")

func setup_demo() -> void:
	score = 240
	time_left = 214.0
	mistakes = 1
	# Fill the first two entries correctly plus part of the third.
	for i in mini(2, entries.size()):
		for cell in _entry_cells(i):
			filled[_key(cell.y, cell.x)] = solution[_key(cell.y, cell.x)]
		completed[i] = true
	if entries.size() > 2:
		var cells := _entry_cells(2)
		for j in maxi(1, cells.size() - 2):
			var cell: Vector2i = cells[j]
			filled[_key(cell.y, cell.x)] = solution[_key(cell.y, cell.x)]
		sel_entry = 2
		sel_cell = cells[cells.size() - 2]

func draw_emblem(c: Vector2, r: float) -> void:
	var cs := r * 0.46
	var origin := c - Vector2(cs * 2.0, cs * 2.0)
	var letters := "WORDGAMECROSSDAY"
	var blacks := [5, 10, 15]
	for i in 16:
		var rect := Rect2(origin + Vector2((i % 4) * cs, (i / 4) * cs), Vector2(cs, cs)).grow(-2.0)
		if i in blacks:
			rr(rect, Color("#1e293b"), r * 0.05)
		else:
			rr(rect, Color("#fff8e7"), r * 0.05, Color("#94a3b8"), 2)
			text_center(letters[i], rect.get_center(), cs * 0.58, Color("#1e293b"), cs)
	# pencil
	var p1 := c + Vector2(r * 0.55, r * 0.95)
	var p2 := c + Vector2(r * 1.05, r * 0.45)
	draw_line(p1, p2, Color("#f59e0b"), r * 0.17)
	draw_line(p1, p1 + Vector2(-r * 0.14, r * 0.14), Color("#334155"), r * 0.1)
	draw_circle(c + Vector2(-r * 0.85, -r * 0.85), r * 0.2, col("accent2"))
	text_center("?", c + Vector2(-r * 0.85, -r * 0.85), r * 0.3, Color.WHITE, r * 0.4)

func game_draw() -> void:
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	var mins := int(time_left) / 60
	var secs := int(time_left) % 60
	chip(Rect2(margin(), top_y() + 68.0 * S, 196.0 * S, 52.0 * S), "TIME  " + str(mins) + ":" + ("0" if secs < 10 else "") + str(secs), 25.0)
	chip(Rect2(W / 2.0 - 118.0 * S, top_y() + 68.0 * S, 236.0 * S, 52.0 * S), str(puzzle["name"]).to_upper(), 24.0)
	chip(Rect2(W - margin() - 196.0 * S, top_y() + 68.0 * S, 196.0 * S, 52.0 * S), "MISS  " + str(mistakes) + "/" + str(max_mistakes), 25.0)
	# clue bar
	var clue_rect := Rect2(margin(), top_y() + 124.0 * S, W - 2.0 * margin(), 68.0 * S)
	rr(clue_rect, Color(0, 0, 0, 0.35), 16.0 * S, Color(1, 1, 1, 0.25), 2)
	var e: Array = entries[sel_entry]
	var dir_label := "Across" if int(e[3]) == 0 else "Down"
	var clue_text := str(_entry_number(sel_entry)) + " " + dir_label + " (" + str(str(e[0]).length()) + "): " + str(e[4])
	text_center(clue_text, clue_rect.get_center(), 25.0 * S, Color.WHITE, clue_rect.size.x - 150.0 * S)
	add_button("clue_prev", Rect2(clue_rect.position + Vector2(2, 2) * S, Vector2(64, 64) * S), "<", Color(1, 1, 1, 0.18), Color.WHITE, 28.0)
	add_button("clue_next", Rect2(Vector2(clue_rect.end.x - 66.0 * S, clue_rect.position.y + 2.0 * S), Vector2(64, 64) * S), ">", Color(1, 1, 1, 0.18), Color.WHITE, 28.0)
	# grid
	var gr := _grid_rect()
	rr(gr.grow(14.0 * S), Color("#0f172a"), 22.0 * S, Color(1, 1, 1, 0.3), 2)
	var cs := _cell_size()
	var sel_cells := _entry_cells(sel_entry)
	for r in rows:
		for c in cols:
			var rect := _cell_rect(Vector2i(c, r)).grow(-2.0 * S)
			var k := _key(r, c)
			if not solution.has(k):
				rr(rect, Color("#0f172a"), 8.0 * S)
				continue
			var bg := Color("#fff8e7")
			if Vector2i(c, r) in sel_cells:
				bg = Color("#fde68a")
			if Vector2i(c, r) == sel_cell:
				bg = col("accent")
			if wrong_flash.has(k):
				bg = Color("#fca5a5")
			if locked.has(k):
				bg = Color("#bbf7d0")
			rr(rect, bg, 8.0 * S, Color("#64748b"), 2)
			# entry number in corner
			for i in entries.size():
				if int(entries[i][1]) == r and int(entries[i][2]) == c:
					text_left(str(_entry_number(i)), rect.position + Vector2(5.0 * S, 11.0 * S), 17.0 * S, Color("#64748b"))
					break
			if filled.has(k):
				text_center(str(filled[k]), rect.get_center() + Vector2(0, 3.0 * S), cs * 0.56, Color("#1e293b"), cs)
	# controls
	var cy := gr.end.y + 30.0 * S
	var bw := (W - 2.0 * margin() - 24.0 * S) / 3.0
	add_button("check", Rect2(margin(), cy, bw, 72.0 * S), "CHECK (" + str(checks_left) + ")", col("accent2"), Color.WHITE, 27.0)
	add_button("hintbtn", Rect2(margin() + bw + 12.0 * S, cy, bw, 72.0 * S), "HINT (" + str(hints_left) + ")", col("accent"), Color.WHITE, 27.0)
	chip(Rect2(margin() + 2.0 * (bw + 12.0 * S), cy + 8.0 * S, bw, 56.0 * S), "WORDS " + str(completed.size()) + "/" + str(entries.size()), 25.0)
	# keyboard
	var kb_y := cy + 92.0 * S
	var key_w := 64.0 * S
	var key_h := 78.0 * S
	var gap := 4.0 * S
	for row_i in KB_ROWS.size():
		var row: String = KB_ROWS[row_i]
		var total_w := row.length() * key_w + (row.length() - 1) * gap
		if row_i == 2:
			total_w += 2.0 * key_w + gap # backspace key
		var x := W / 2.0 - total_w / 2.0
		var y := kb_y + row_i * (key_h + 8.0 * S)
		for i in row.length():
			add_button("key_" + row[i], Rect2(x + i * (key_w + gap), y, key_w, key_h), row[i], Color(1, 1, 1, 0.92), Color("#1e293b"), 32.0)
		if row_i == 2:
			add_button("back", Rect2(x + row.length() * (key_w + gap), y, key_w * 2.0 + gap, key_h), "DEL", Color("#fca5a5"), Color("#7f1d1d"), 28.0)
