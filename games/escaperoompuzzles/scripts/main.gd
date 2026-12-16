extends "res://scripts/framework.gd"
# Escape Room Puzzles — 4 chapters, each a chain of 3 distinct mini-puzzles:
# keypad codes, symbol dials, memory pads, wire matching, safe combinations.

var chapter: int = 0
var puzzle_idx: int = 0
var timer: float = 600.0
var timer_max: float = 600.0
var message: String = ""
var hint_used: bool = false
var anim_t: float = 0.0
# keypad / safe
var code: Array = [] # ints
var entry: String = ""
var safe_dials: Array = [0, 0, 0]
var safe_clues: Array = []
# dial symbols
var dial_state: Array = [0, 0, 0, 0]
var dial_target: Array = []
# memory pads
var mem_seq: Array = []
var mem_input: Array = []
var mem_showing: bool = false
var mem_show_i: int = 0
var mem_show_t: float = 0.0
var mem_flash: int = -1
# wires
var wire_left: Array = [] # color idx order
var wire_right: Array = []
var wire_matched: Dictionary = {} # left idx -> right idx
var wire_selected: int = -1
var wire_rects_l: Array = []
var wire_rects_r: Array = []
var dial_rects: Array = []

const CHAPTERS: Array = [
	{"name": "Chapter 1: The Study", "puzzles": ["keypad", "dial", "wire"]},
	{"name": "Chapter 2: The Laboratory", "puzzles": ["memory", "safe", "keypad"]},
	{"name": "Chapter 3: The Observatory", "puzzles": ["wire", "memory", "dial"]},
	{"name": "Chapter 4: The Vault", "puzzles": ["safe", "keypad", "memory"]},
]
const PUZZLE_NAMES: Dictionary = {
	"keypad": "Keypad Code", "dial": "Symbol Dials", "memory": "Memory Pads",
	"wire": "Wire Connect", "safe": "Safe Combination",
}
const WIRE_COLORS: Array = ["#e63946", "#ffd60a", "#06d6a0", "#4cc9f0"]
const PAD_COLORS: Array = ["#e63946", "#ffd60a", "#06d6a0", "#9b5de5"]

func config() -> Dictionary:
	return {
		"title": "Escape Room Puzzles",
		"tagline": "Crack the chain of puzzles. Beat the clock!",
		"howto": "Four themed rooms, each locked by a chain of 3 mini-puzzles: count the clue icons for keypad codes, set symbol dials, repeat memory-pad sequences, reconnect coloured wires and work out safe combinations from maths clues.\n\nThe clock is ticking — wrong attempts cost 10 seconds. Stuck? The HINT button reveals a clue but costs 50 points.\n\nSolve all 12 puzzles to escape the vault!",
		"seed": 18080, "sfx_base": 466.2,
		"music_notes": [466.2, 554.4, 659.3, 554.4, 523.3, 466.2, 392.0, 466.2],
		"palette": {"bg_top": Color("#14202b"), "bg_bottom": Color("#1f3442"), "accent": Color("#06d6a0"), "accent2": Color("#ffd166"), "panel": Color("#1b2c3a")},
		"over_demo": "Time ran out in the Observatory. Hints cost points, not seconds!",
	}

func draw_emblem(c: Vector2, r: float) -> void:
	# vault door with wheel, keypad and glowing exit sign
	rr(Rect2(c + Vector2(-r * 0.78, -r * 0.95), Vector2(r * 1.56, r * 1.95)), Color("#546e7a"), r * 0.14, Color("#37474f"), 4)
	rr(Rect2(c + Vector2(-r * 0.62, -r * 0.78), Vector2(r * 1.24, r * 1.62)), Color("#78909c"), r * 0.1)
	for i in 8:
		var a: float = float(i) / 8.0 * TAU
		draw_circle(c + Vector2(cos(a) * r * 0.68, sin(a) * r * 0.82 - r * 0.02), r * 0.05, Color("#37474f"))
	# wheel
	var wc: Vector2 = c + Vector2(-r * 0.12, -r * 0.05)
	draw_arc(wc, r * 0.42, 0, TAU, 36, Color("#ffd166"), r * 0.1)
	for i in 3:
		var a2: float = float(i) / 3.0 * TAU + 0.4
		draw_line(wc, wc + Vector2(cos(a2), sin(a2)) * r * 0.42, Color("#ffd166"), r * 0.08)
	draw_circle(wc, r * 0.13, Color("#e0a800"))
	# keypad
	var kp: Vector2 = c + Vector2(r * 0.44, r * 0.28)
	rr(Rect2(kp + Vector2(-r * 0.2, -r * 0.3), Vector2(r * 0.4, r * 0.62)), Color("#263238"), r * 0.06)
	for row in 3:
		for col_i in 3:
			draw_circle(kp + Vector2((float(col_i) - 1.0) * r * 0.12, (float(row) - 1.0) * r * 0.16 - r * 0.02),
				r * 0.045, Color("#06d6a0") if (row * 3 + col_i) % 3 == 0 else Color("#90a4ae"))
	# exit sign
	rr(Rect2(c + Vector2(-r * 0.42, -r * 1.18), Vector2(r * 0.84, r * 0.3)), Color("#06d6a0"), r * 0.08)
	text_center("EXIT →", c + Vector2(0, -r * 1.03), r * 0.24, Color("#06302a"), r * 0.84)
	# keyhole glow
	draw_circle(c + Vector2(-r * 0.12, r * 0.62), r * 0.09, Color("#263238"))
	rr(Rect2(c + Vector2(-r * 0.17, r * 0.64), Vector2(r * 0.1, r * 0.2)), Color("#263238"), r * 0.04)

func _puzzle_type() -> String:
	return str(CHAPTERS[chapter]["puzzles"][puzzle_idx])

func game_start() -> void:
	chapter = 0
	puzzle_idx = 0
	timer_max = maxf(360.0, 600.0 - float(level - 1) * 60.0)
	timer = timer_max
	_setup_puzzle()
	set_hint("Solve the puzzle chain to open the door!")

func _setup_puzzle() -> void:
	hint_used = false
	entry = ""
	wire_selected = -1
	wire_matched.clear()
	mem_input.clear()
	mem_flash = -1
	var t: String = _puzzle_type()
	var hard: int = chapter
	match t:
		"keypad":
			code.clear()
			for i in 4:
				code.append(rng.randi_range(1, 9))
			message = "Count the glowing icons in each row — that's the 4-digit code!"
		"dial":
			dial_target.clear()
			dial_state = [0, 0, 0, 0]
			for i in 4:
				dial_target.append(rng.randi_range(0, 3))
			if dial_target == dial_state:
				dial_target[0] = 1
			message = "Tap each dial to match the symbol strip above, then press CHECK."
		"memory":
			mem_seq.clear()
			var length: int = 4 + hard
			for i in length:
				mem_seq.append(rng.randi_range(0, 3))
			message = "Watch the pads flash, then repeat the sequence!"
			_start_memory_show()
		"wire":
			wire_left = [0, 1, 2, 3]
			wire_right = [0, 1, 2, 3]
			wire_right.shuffle()
			if wire_right == wire_left:
				wire_right = [1, 0, 3, 2]
			message = "Tap a left wire, then its matching colour on the right."
		"safe":
			code.clear()
			safe_clues.clear()
			safe_dials = [0, 0, 0]
			for i in 3:
				var d: int = rng.randi_range(1, 9)
				code.append(d)
				safe_clues.append(_maths_clue(d))
			message = "Work out each maths clue, set the dials, then press OPEN."

func _maths_clue(d: int) -> String:
	match rng.randi_range(0, 2):
		0:
			var a: int = rng.randi_range(1, maxi(1, d - 1)) if d > 1 else 0
			return str(a) + " + " + str(d - a)
		1:
			var b: int = rng.randi_range(1, 5)
			return str(d + b) + " − " + str(b)
		_:
			return str(d) + " × 1" if d % 2 == 1 else str(d / 2) + " × 2"

func _start_memory_show() -> void:
	mem_showing = true
	mem_show_i = 0
	mem_show_t = 0.0
	mem_flash = -1
	mem_input.clear()

func game_update(delta: float) -> void:
	anim_t += delta
	timer -= delta
	if timer <= 0.0:
		timer = 0.0
		add_score(chapter * 150 + puzzle_idx * 50)
		finish_game(false, "The clock hit zero in " + str(CHAPTERS[chapter]["name"]) + ". The doors stay locked... for now.", "Time's Up!")
		return
	if _puzzle_type() == "memory" and mem_showing:
		mem_show_t += delta
		var step: float = 0.62
		var idx: int = int(mem_show_t / step)
		if idx >= mem_seq.size():
			mem_showing = false
			mem_flash = -1
			message = "Your turn — repeat the " + str(mem_seq.size()) + " flashes!"
		else:
			var phase_t: float = fmod(mem_show_t, step)
			var new_flash: int = int(mem_seq[idx]) if phase_t < 0.42 else -1
			if new_flash != mem_flash:
				mem_flash = new_flash
				if mem_flash >= 0:
					play_sfx("pop", 0.8 + float(mem_flash) * 0.22)

func _wrong(msg: String) -> void:
	timer = maxf(1.0, timer - 10.0)
	message = msg + " (-10s)"
	play_sfx("lose", 1.3)
	add_shake(5.0)

func _solved() -> void:
	var bonus: int = 150 + chapter * 50
	add_score(bonus)
	play_sfx("match")
	burst(Vector2(W / 2.0, H * 0.42), col("accent"), 28, 320.0)
	floater(Vector2(W / 2.0, H * 0.36), "UNLOCKED! +" + str(bonus), col("accent"))
	puzzle_idx += 1
	if puzzle_idx >= 3:
		puzzle_idx = 0
		chapter += 1
		if chapter >= CHAPTERS.size():
			add_score(int(timer))
			finish_game(true, "The vault door swings open with " + str(int(timer)) + "s to spare. You escaped every room!", "You Escaped!")
			return
		floater(Vector2(W / 2.0, H * 0.3), str(CHAPTERS[chapter]["name"]).to_upper(), col("accent2"))
		play_sfx("win", 1.15)
	_setup_puzzle()

func _use_hint() -> void:
	if hint_used:
		set_hint("Hint already used on this puzzle")
		return
	hint_used = true
	add_score(-50)
	play_sfx("pop", 1.3)
	match _puzzle_type():
		"keypad":
			message = "Hint: the code starts with " + str(code[0]) + str(code[1]) + "... count the last two rows!"
		"dial":
			message = "Hint: dial 1 and 2 are " + _symbol_name(int(dial_target[0])) + " and " + _symbol_name(int(dial_target[1])) + "."
		"memory":
			message = "Hint: replaying the sequence for you..."
			_start_memory_show()
		"wire":
			var li: int = 0
			while wire_matched.has(li) and li < 3:
				li += 1
			message = "Hint: the top-left wire connects to row " + str(wire_right.find(wire_left[li]) + 1) + " on the right."
		"safe":
			message = "Hint: the first dial is " + str(code[0]) + "."

func _symbol_name(i: int) -> String:
	return ["triangle", "circle", "square", "star"][i]

func game_button(id: String) -> bool:
	if id == "hint":
		_use_hint()
		return true
	if id.begins_with("digit_"):
		var d: String = id.trim_prefix("digit_")
		if d == "clear":
			entry = ""
		elif d == "enter":
			if entry.length() < 4:
				set_hint("Enter 4 digits first")
			else:
				var want: String = ""
				for n in code:
					want += str(n)
				if entry == want:
					_solved()
				else:
					entry = ""
					_wrong("Buzz! Wrong code.")
		elif entry.length() < 4:
			entry += d
			play_sfx("pop", 1.0 + float(entry.length()) * 0.12)
		return true
	if id.begins_with("dial_"):
		var i: int = int(id.trim_prefix("dial_"))
		dial_state[i] = (int(dial_state[i]) + 1) % 4
		play_sfx("click", 0.9 + float(i) * 0.1)
		return true
	if id == "dial_check":
		if dial_state == dial_target:
			_solved()
		else:
			_wrong("The dials grind and reset a notch. Not quite!")
		return true
	if id.begins_with("pad_"):
		var p: int = int(id.trim_prefix("pad_"))
		if mem_showing:
			return true
		mem_flash = p
		play_sfx("pop", 0.8 + float(p) * 0.22)
		var expect: int = int(mem_seq[mem_input.size()])
		if p == expect:
			mem_input.append(p)
			if mem_input.size() >= mem_seq.size():
				_solved()
			else:
				message = "Good... " + str(mem_input.size()) + " of " + str(mem_seq.size())
		else:
			mem_input.clear()
			_wrong("Wrong pad! Sequence restarted.")
			_start_memory_show()
		return true
	if id == "mem_replay":
		if not mem_showing:
			_start_memory_show()
			message = "Watch again..."
		return true
	if id.begins_with("safe_"):
		var parts: PackedStringArray = id.split("_")
		var i2: int = int(parts[1])
		var dir: int = 1 if parts[2] == "up" else -1
		safe_dials[i2] = (int(safe_dials[i2]) + dir + 10) % 10
		play_sfx("click", 0.9 + float(i2) * 0.12)
		return true
	if id == "safe_open":
		if safe_dials == code:
			_solved()
		else:
			_wrong("The safe handle won't budge. Wrong combination!")
		return true
	return false

func game_press(pos: Vector2) -> void:
	if _puzzle_type() == "dial":
		for i in dial_rects.size():
			if Rect2(dial_rects[i]).has_point(pos):
				dial_state[i] = (int(dial_state[i]) + 1) % 4
				play_sfx("click", 0.9 + float(i) * 0.1)
				return
		return
	if _puzzle_type() != "wire":
		return
	for i in wire_rects_l.size():
		if Rect2(wire_rects_l[i]).has_point(pos) and not wire_matched.has(i):
			wire_selected = i
			play_sfx("click")
			return
	for j in wire_rects_r.size():
		if Rect2(wire_rects_r[j]).has_point(pos) and wire_selected >= 0:
			if int(wire_right[j]) == int(wire_left[wire_selected]):
				wire_matched[wire_selected] = j
				play_sfx("match")
				burst(Rect2(wire_rects_r[j]).get_center(), Color(WIRE_COLORS[int(wire_right[j])]), 12, 200.0)
				wire_selected = -1
				if wire_matched.size() >= 4:
					_solved()
				else:
					message = "Connected! " + str(wire_matched.size()) + " of 4 wires live."
			else:
				wire_selected = -1
				_wrong("Sparks! Wrong wire.")
			return

func setup_demo() -> void:
	score = 850
	chapter = 1
	puzzle_idx = 0
	timer = 438.0
	timer_max = 600.0
	_setup_puzzle()
	mem_show_t = 1.35 # mid-sequence flash for the screenshot
	message = "Watch the pads flash, then repeat the sequence!"

# ---------- drawing ----------
func _draw_symbol(i: int, c: Vector2, r: float, color: Color) -> void:
	match i:
		0:
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(0, -r), c + Vector2(r * 0.9, r * 0.75), c + Vector2(-r * 0.9, r * 0.75)]), color)
		1:
			draw_circle(c, r * 0.85, color)
		2:
			rr(Rect2(c - Vector2(r * 0.8, r * 0.8), Vector2(r * 1.6, r * 1.6)), color, r * 0.18)
		3:
			var pts := PackedVector2Array()
			for k in 10:
				var a: float = -PI / 2.0 + float(k) * PI / 5.0
				var rad: float = r if k % 2 == 0 else r * 0.45
				pts.append(c + Vector2(cos(a), sin(a)) * rad)
			draw_colored_polygon(pts, color)

func game_draw() -> void:
	hud("SCORE  " + str(score), "ROOM  " + str(chapter + 1) + "/4")
	var y: float = top_y() + 76.0 * S
	text_center(str(CHAPTERS[chapter]["name"]), Vector2(W / 2.0, y), 32.0 * S, Color.WHITE, W - 2.0 * margin())
	# puzzle chain pips
	for i in 3:
		var px: float = W / 2.0 + (float(i) - 1.0) * 120.0 * S
		var done: bool = i < puzzle_idx
		var cur: bool = i == puzzle_idx
		rr(Rect2(px - 52.0 * S, y + 24.0 * S, 104.0 * S, 44.0 * S),
			col("accent") if cur else (Color("#06d6a0") if done else Color(1, 1, 1, 0.16)), 22.0 * S)
		text_center(("✓ " if done else "🔒 ") + str(i + 1), Vector2(px, y + 46.0 * S), 24.0 * S,
			Color("#06302a") if cur or done else Color.WHITE, 104.0 * S)
	y += 86.0 * S
	# timer bar
	var frac: float = clampf(timer / timer_max, 0.0, 1.0)
	rr(Rect2(margin(), y, W - 2.0 * margin(), 38.0 * S), Color(0, 0, 0, 0.5), 19.0 * S)
	rr(Rect2(margin(), y, maxf(38.0 * S, (W - 2.0 * margin()) * frac), 38.0 * S),
		col("accent") if frac > 0.2 else Color("#ef5350"), 19.0 * S)
	text_center("⏱ " + str(int(timer) / 60) + ":" + "%02d" % (int(timer) % 60),
		Vector2(W / 2.0, y + 19.0 * S), 25.0 * S, Color("#06302a") if frac > 0.2 else Color.WHITE, W - 2.0 * margin())
	y += 62.0 * S
	text_center(str(PUZZLE_NAMES[_puzzle_type()]), Vector2(W / 2.0, y + 20.0 * S), 34.0 * S, col("accent2"), W - 2.0 * margin())
	y += 52.0 * S
	var area := Rect2(margin(), y, W - 2.0 * margin(), bottom_y() - y - 210.0 * S)
	panel(area)
	match _puzzle_type():
		"keypad":
			_draw_keypad(area)
		"dial":
			_draw_dials(area)
		"memory":
			_draw_memory(area)
		"wire":
			_draw_wires(area)
		"safe":
			_draw_safe(area)
	# message + hint
	var my: float = area.position.y + area.size.y + 16.0 * S
	draw_wrapped(message, W / 2.0, my + 26.0 * S, 26.0 * S, Color.WHITE, W - 3.0 * margin(), 1.2)
	add_button("hint", Rect2(W / 2.0 - 170.0 * S, bottom_y() - 96.0 * S, 340.0 * S, 82.0 * S),
		"💡 HINT  (-50)" if not hint_used else "💡 HINT USED",
		col("accent2") if not hint_used else Color(1, 1, 1, 0.18),
		Color("#3a2a00") if not hint_used else Color.WHITE, 29.0)

func _draw_keypad(area: Rect2) -> void:
	# clue rows: icon groups to count
	var icons: Array = ["★", "●", "◆", "♥"]
	var icon_cols: Array = ["#ffd166", "#4cc9f0", "#06d6a0", "#ff8fab"]
	var ry: float = area.position.y + 44.0 * S
	for row in 4:
		var n: int = int(code[row])
		text_center("Row " + str(row + 1) + ":", Vector2(area.position.x + 92.0 * S, ry), 25.0 * S,
			Color(1, 1, 1, 0.8), 150.0 * S)
		for i in n:
			var ix: float = area.position.x + 190.0 * S + float(i) * 44.0 * S
			text_center(icons[row], Vector2(ix, ry), 34.0 * S, Color(icon_cols[row]), 44.0 * S)
		ry += 50.0 * S
	# entry display
	var disp := Rect2(W / 2.0 - 170.0 * S, ry + 6.0 * S, 340.0 * S, 76.0 * S)
	rr(disp, Color("#0d1b24"), 16.0 * S, col("accent"), 3)
	var shown: String = ""
	for i in 4:
		shown += (entry[i] if i < entry.length() else "–") + ("  " if i < 3 else "")
	text_center(shown, disp.get_center(), 46.0 * S, col("accent"), disp.size.x)
	# digit pad
	var pad_y: float = disp.position.y + disp.size.y + 22.0 * S
	var bw: float = 118.0 * S
	var bh: float = 78.0 * S
	var digits: Array = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "clear", "0", "enter"]
	for i in 12:
		var d: String = str(digits[i])
		var rect := Rect2(W / 2.0 + (float(i % 3) - 1.0) * (bw + 16.0 * S) - bw / 2.0,
			pad_y + float(i / 3) * (bh + 14.0 * S), bw, bh)
		var label: String = "⌫" if d == "clear" else ("ENTER" if d == "enter" else d)
		add_button("digit_" + d, rect, label,
			Color("#06d6a0") if d == "enter" else (Color("#e4572e") if d == "clear" else Color(1, 1, 1, 0.2)),
			Color.WHITE, 30.0 if d == "enter" else 36.0)

func _draw_dials(area: Rect2) -> void:
	text_center("— THE PAINTING SHOWS —", Vector2(W / 2.0, area.position.y + 48.0 * S), 24.0 * S,
		Color(1, 1, 1, 0.75), area.size.x)
	var strip := Rect2(W / 2.0 - 260.0 * S, area.position.y + 76.0 * S, 520.0 * S, 110.0 * S)
	rr(strip, Color("#f2e3c2"), 14.0 * S, Color("#c9a86a"), 3)
	for i in 4:
		var cx: float = strip.position.x + strip.size.x * (float(i) + 0.5) / 4.0
		_draw_symbol(int(dial_target[i]), Vector2(cx, strip.get_center().y), 36.0 * S, Color("#3a4356"))
	# dials
	var dy: float = area.position.y + 300.0 * S
	dial_rects.clear()
	for i in 4:
		var cx2: float = W / 2.0 + (float(i) - 1.5) * 150.0 * S
		draw_circle(Vector2(cx2, dy), 64.0 * S, Color("#263238"))
		draw_arc(Vector2(cx2, dy), 64.0 * S, 0, TAU, 36, col("accent2"), 5.0 * S)
		_draw_symbol(int(dial_state[i]), Vector2(cx2, dy), 38.0 * S, col("accent"))
		text_center("TAP", Vector2(cx2, dy + 92.0 * S), 21.0 * S, Color(1, 1, 1, 0.65), 120.0 * S)
		dial_rects.append(Rect2(cx2 - 66.0 * S, dy - 66.0 * S, 132.0 * S, 132.0 * S))
	add_button("dial_check", Rect2(W / 2.0 - 190.0 * S, dy + 140.0 * S, 380.0 * S, 88.0 * S),
		"CHECK DIALS", col("accent"), Color("#06302a"), 32.0)

func _draw_memory(area: Rect2) -> void:
	text_center("SEQUENCE: " + str(mem_seq.size()) + " FLASHES" + ("  •  WATCH..." if mem_showing else "  •  YOUR TURN " + str(mem_input.size()) + "/" + str(mem_seq.size())),
		Vector2(W / 2.0, area.position.y + 50.0 * S), 26.0 * S, Color(1, 1, 1, 0.85), area.size.x)
	var size: float = 218.0 * S
	var gx: float = W / 2.0 - size - 14.0 * S
	var gy: float = area.position.y + 96.0 * S
	for i in 4:
		var rect := Rect2(gx + float(i % 2) * (size + 28.0 * S), gy + float(i / 2) * (size + 28.0 * S), size, size)
		var lit: bool = mem_flash == i
		var base: Color = Color(PAD_COLORS[i])
		add_button("pad_" + str(i), rect, _symbol_name(i).to_upper(),
			base.lightened(0.45) if lit else base.darkened(0.35), Color.WHITE, 27.0)
		_draw_symbol(i, rect.get_center() + Vector2(0, -44.0 * S), 40.0 * S,
			Color.WHITE if lit else Color(1, 1, 1, 0.55))
	if not mem_showing:
		add_button("mem_replay", Rect2(W / 2.0 - 170.0 * S, gy + 2.0 * size + 56.0 * S, 340.0 * S, 76.0 * S),
			"↻  REPLAY SEQUENCE", Color(1, 1, 1, 0.18), Color.WHITE, 27.0)

func _draw_wires(area: Rect2) -> void:
	wire_rects_l.clear()
	wire_rects_r.clear()
	var top: float = area.position.y + 90.0 * S
	var gap: float = 128.0 * S
	var lx: float = area.position.x + 70.0 * S
	var rx: float = area.position.x + area.size.x - 70.0 * S
	for i in 4:
		var ly: float = top + float(i) * gap
		var ry2: float = top + float(i) * gap
		wire_rects_l.append(Rect2(lx - 52.0 * S, ly - 52.0 * S, 104.0 * S, 104.0 * S))
		wire_rects_r.append(Rect2(rx - 52.0 * S, ry2 - 52.0 * S, 104.0 * S, 104.0 * S))
	# connected / selected wires first
	for li in wire_matched.keys():
		var a := Vector2(lx + 40.0 * S, top + float(li) * gap)
		var b := Vector2(rx - 40.0 * S, top + float(wire_matched[li]) * gap)
		draw_line(a, b, Color(WIRE_COLORS[int(wire_left[li])]), 13.0 * S)
		draw_line(a, b, Color(1, 1, 1, 0.35), 4.0 * S)
	if wire_selected >= 0:
		var a2 := Vector2(lx + 40.0 * S, top + float(wire_selected) * gap)
		var mid := Vector2(W / 2.0, a2.y + sin(anim_t * 6.0) * 18.0 * S)
		draw_line(a2, mid, Color(WIRE_COLORS[int(wire_left[wire_selected])], 0.8), 10.0 * S)
		draw_circle(mid, 12.0 * S, Color(WIRE_COLORS[int(wire_left[wire_selected])]))
	for i in 4:
		var ly2: float = top + float(i) * gap
		var lcol: Color = Color(WIRE_COLORS[int(wire_left[i])])
		draw_circle(Vector2(lx, ly2), 46.0 * S, Color("#263238"))
		draw_arc(Vector2(lx, ly2), 46.0 * S, 0, TAU, 30, lcol, 7.0 * S)
		draw_circle(Vector2(lx, ly2), 26.0 * S, lcol)
		if wire_selected == i:
			draw_arc(Vector2(lx, ly2), 56.0 * S, 0, TAU, 30, Color.WHITE, 4.0 * S)
		if wire_matched.has(i):
			text_center("✓", Vector2(lx, ly2), 36.0 * S, Color.WHITE, 60.0 * S)
		var rcol: Color = Color(WIRE_COLORS[int(wire_right[i])])
		draw_circle(Vector2(rx, ly2), 46.0 * S, Color("#263238"))
		draw_arc(Vector2(rx, ly2), 46.0 * S, 0, TAU, 30, rcol, 7.0 * S)
		draw_circle(Vector2(rx, ly2), 26.0 * S, rcol)
	text_center("POWER →", Vector2(lx, top - 74.0 * S), 24.0 * S, Color(1, 1, 1, 0.8), 180.0 * S)
	text_center("← DOOR", Vector2(rx, top - 74.0 * S), 24.0 * S, Color(1, 1, 1, 0.8), 180.0 * S)

func _draw_safe(area: Rect2) -> void:
	# safe body
	var body := Rect2(W / 2.0 - 280.0 * S, area.position.y + 60.0 * S, 560.0 * S, 430.0 * S)
	rr(body, Color("#37474f"), 26.0 * S, Color("#90a4ae"), 4)
	rr(body.grow(-22.0 * S), Color("#455a64"), 20.0 * S)
	for i in 3:
		var cx: float = W / 2.0 + (float(i) - 1.0) * 176.0 * S
		text_center(str(safe_clues[i]) + " = ?", Vector2(cx, body.position.y + 72.0 * S), 32.0 * S, col("accent2"), 176.0 * S)
		add_button("safe_" + str(i) + "_up", Rect2(cx - 56.0 * S, body.position.y + 104.0 * S, 112.0 * S, 72.0 * S),
			"▲", Color(1, 1, 1, 0.2), Color.WHITE, 34.0)
		draw_circle(Vector2(cx, body.position.y + 262.0 * S), 66.0 * S, Color("#263238"))
		draw_arc(Vector2(cx, body.position.y + 262.0 * S), 66.0 * S, 0, TAU, 36, col("accent2"), 5.0 * S)
		text_center(str(safe_dials[i]), Vector2(cx, body.position.y + 262.0 * S), 62.0 * S, Color.WHITE, 120.0 * S)
		add_button("safe_" + str(i) + "_down", Rect2(cx - 56.0 * S, body.position.y + 348.0 * S, 112.0 * S, 72.0 * S),
			"▼", Color(1, 1, 1, 0.2), Color.WHITE, 34.0)
	add_button("safe_open", Rect2(W / 2.0 - 190.0 * S, body.position.y + body.size.y + 30.0 * S, 380.0 * S, 88.0 * S),
		"OPEN SAFE", col("accent"), Color("#06302a"), 33.0)
