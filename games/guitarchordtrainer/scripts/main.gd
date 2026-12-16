extends "res://scripts/framework.gd"
# Guitar Chord Trainer — read the fretboard diagram, name the chord,
# then strum the pattern on the beat as markers reach the strum line.

# frets/fingers: 6 strings low E -> high e; -1 muted, 0 open.
# tones: chord note frequencies for the strum sound.
const CHORDS := [
	{"name": "Em", "frets": [0, 2, 2, 0, 0, 0], "fingers": [0, 2, 3, 0, 0, 0], "tones": [164.8, 246.9, 329.6, 392.0]},
	{"name": "Am", "frets": [-1, 0, 2, 2, 1, 0], "fingers": [0, 0, 2, 3, 1, 0], "tones": [220.0, 261.6, 329.6, 440.0]},
	{"name": "C", "frets": [-1, 3, 2, 0, 1, 0], "fingers": [0, 3, 2, 0, 1, 0], "tones": [261.6, 329.6, 392.0, 523.3]},
	{"name": "G", "frets": [3, 2, 0, 0, 0, 3], "fingers": [2, 1, 0, 0, 0, 3], "tones": [196.0, 246.9, 392.0, 587.3]},
	{"name": "D", "frets": [-1, -1, 0, 2, 3, 2], "fingers": [0, 0, 0, 1, 3, 2], "tones": [293.7, 370.0, 440.0, 587.3]},
	{"name": "A", "frets": [-1, 0, 2, 2, 2, 0], "fingers": [0, 0, 1, 2, 3, 0], "tones": [220.0, 277.2, 329.6, 440.0]},
	{"name": "E", "frets": [0, 2, 2, 1, 0, 0], "fingers": [0, 2, 3, 1, 0, 0], "tones": [164.8, 207.7, 246.9, 329.6]},
	{"name": "Dm", "frets": [-1, -1, 0, 2, 3, 1], "fingers": [0, 0, 0, 2, 3, 1], "tones": [293.7, 349.2, 440.0, 587.3]},
	{"name": "F", "frets": [1, 3, 3, 2, 1, 1], "fingers": [1, 3, 4, 2, 1, 1], "tones": [174.6, 261.6, 349.2, 440.0]},
]
const STRING_NAMES := ["E", "A", "D", "G", "B", "e"]
const STRUM_BEATS := [0.0, 1.0, 2.0, 2.5, 3.0, 3.5] # down down down-up down-up
const STRUM_DIRS := ["D", "D", "D", "U", "D", "U"]

var pool: Array = [] # chord indices available this level
var progression: Array = [] # chord indices, one per round
var round_idx: int = 0
var total_rounds: int = 8
var phase: String = "identify" # identify | strum | feedback
var phase_t: float = 0.0
var options: Array = [] # chord indices shown as name buttons
var lives: int = 3
var streak: int = 0
var best_streak: int = 0
var identified: int = 0
var strums_hit: int = 0
var strums_total: int = 0
var strum_marks: Array = [] # {t (sec in phase), dir, state}
var bpm: float = 88.0
var msg: String = ""
var msg_col: Color = Color.WHITE
var msg_t: float = 0.0
var string_vibe: float = 0.0
var finished: bool = false
var tone_cache: Dictionary = {}

func config() -> Dictionary:
	return {
		"title": "Guitar Chord Trainer",
		"tagline": "Name the chord, strum it on the beat!",
		"howto": "A real chord diagram appears on the fretboard: dots show where your fingers go (the number is the finger), O means an open string and X means don't play that string.\n\nFirst, tap the correct chord name before the timer bar runs out. Then the strumming pattern scrolls in — tap STRUM (or anywhere on the track, or Space) exactly as each D (down) and U (up) marker crosses the strum line, and hear the chord ring out.\n\nWrong names and timeouts cost one of 3 hearts. Eight chords per song; higher levels add new chords like Dm and the F barre, and the strumming speeds up!",
		"seed": 13858, "sfx_base": 329.6,
		"music_notes": [329.6, 392.0, 440.0, 523.3, 440.0, 392.0],
		"palette": {"bg_top": Color("#2e1a0e"), "bg_bottom": Color("#54301a"), "accent": Color("#ff8a3d"), "accent2": Color("#ffd60a"), "panel": Color("#3d2413")},
		"over_demo": "Those chord shapes need practice — check the finger numbers and go again!",
	}

func play_tone(freq: float, vol_db: float = -6.0) -> void:
	if not sound_on:
		return
	var key := str(int(freq))
	if not tone_cache.has(key):
		tone_cache[key] = _tone(freq, freq * 0.997, 0.7, "triangle", 0.5)
	for p in sfx_players:
		if not p.playing:
			p.stream = tone_cache[key]
			p.pitch_scale = 1.0
			p.volume_db = vol_db
			p.play()
			return

func play_chord(chord_idx: int, up: bool) -> void:
	var tones: Array = CHORDS[chord_idx]["tones"]
	var order := tones.duplicate()
	if up:
		order.reverse()
	for i in order.size():
		play_tone(float(order[i]), -7.0 + float(i) * 0.7)
	string_vibe = 1.0

func game_start() -> void:
	var pool_size := mini(4 + level, CHORDS.size())
	pool.clear()
	for i in pool_size:
		pool.append(i)
	bpm = minf(84.0 + float(level - 1) * 7.0, 132.0)
	total_rounds = 8
	lives = 3
	streak = 0
	best_streak = 0
	identified = 0
	strums_hit = 0
	strums_total = 0
	round_idx = 0
	finished = false
	msg = ""
	msg_t = 0.0
	# A musical progression: shuffle the pool, avoid immediate repeats.
	progression.clear()
	var last := -1
	for i in total_rounds:
		var c: int = pool[rng.randi_range(0, pool.size() - 1)]
		var guard := 0
		while c == last and guard < 8:
			c = pool[rng.randi_range(0, pool.size() - 1)]
			guard += 1
		progression.append(c)
		last = c
	_start_round()
	set_hint("Which chord is this? Tap its name!")

func cur_chord() -> int:
	if progression.is_empty():
		return 0
	return int(progression[clampi(round_idx, 0, progression.size() - 1)])

func identify_time() -> float:
	return maxf(3.2, 6.0 - float(level - 1) * 0.45)

func _start_round() -> void:
	phase = "identify"
	phase_t = 0.0
	# Options: the answer plus three distinct distractors from the pool.
	options = [cur_chord()]
	var guard := 0
	while options.size() < 4 and guard < 60:
		guard += 1
		var c: int = pool[rng.randi_range(0, pool.size() - 1)]
		if c not in options:
			options.append(c)
	options.shuffle()

func _begin_strum() -> void:
	phase = "strum"
	phase_t = 0.0
	strum_marks.clear()
	var beat := 60.0 / bpm
	for i in STRUM_BEATS.size():
		strum_marks.append({"t": 1.2 + float(STRUM_BEATS[i]) * beat, "dir": STRUM_DIRS[i], "state": 0})
		strums_total += 1

func _show_msg(t: String, c: Color) -> void:
	msg = t
	msg_col = c
	msg_t = 1.6

func _answer(opt_idx: int) -> void:
	if phase != "identify" or finished:
		return
	var chosen := int(options[opt_idx])
	if chosen == cur_chord():
		identified += 1
		streak += 1
		best_streak = maxi(best_streak, streak)
		var time_bonus := int(60.0 * clampf(1.0 - phase_t / identify_time(), 0.0, 1.0))
		add_score(120 + time_bonus + streak * 10)
		_show_msg("Yes! That's " + str(CHORDS[cur_chord()]["name"]) + " — now strum it!", Color("#2ee66b"))
		play_chord(cur_chord(), false)
		burst(Vector2(W * 0.5, H * 0.34), col("accent2"), 18, 280.0)
	else:
		lives -= 1
		streak = 0
		_show_msg("That was " + str(CHORDS[cur_chord()]["name"]) + ", not " + str(CHORDS[chosen]["name"]) + ".", Color("#ff6b6b"))
		play_sfx("hit", 0.85)
		add_shake(5.0)
		if lives <= 0:
			finished = true
			finish_game(false, "Out of hearts on chord " + str(round_idx + 1) + " of " + str(total_rounds) + ". You named " + str(identified) + " correctly — study the finger dots and try again.")
			return
	_begin_strum()

func _strum() -> void:
	if phase != "strum" or finished:
		return
	var best_i := -1
	var best_dt := 999.0
	for i in strum_marks.size():
		if int(strum_marks[i]["state"]) == 0:
			var dt := absf(phase_t - float(strum_marks[i]["t"]))
			if dt < best_dt:
				best_dt = dt
				best_i = i
	if best_i < 0 or best_dt > 0.30:
		_show_msg("Off the beat...", Color(1, 1, 1, 0.85))
		play_sfx("click", 0.7)
		return
	strum_marks[best_i]["state"] = 1
	strums_hit += 1
	var up := str(strum_marks[best_i]["dir"]) == "U"
	play_chord(cur_chord(), up)
	if best_dt <= 0.13:
		add_score(60)
		_show_msg("PERFECT strum!", col("accent2"))
		burst(Vector2(strum_line_x(), track_y()), col("accent2"), 14, 260.0)
	else:
		add_score(30)
		_show_msg("Good strum", Color("#7fe7dc"))

func game_update(delta: float) -> void:
	msg_t = maxf(0.0, msg_t - delta)
	string_vibe = maxf(0.0, string_vibe - delta * 2.4)
	if finished:
		return
	phase_t += delta
	if phase == "identify":
		if phase_t >= identify_time():
			lives -= 1
			streak = 0
			_show_msg("Too slow — that was " + str(CHORDS[cur_chord()]["name"]) + "!", Color("#ff6b6b"))
			play_sfx("hit", 0.85)
			add_shake(5.0)
			if lives <= 0:
				finished = true
				finish_game(false, "Out of hearts on chord " + str(round_idx + 1) + " of " + str(total_rounds) + ". Faster fingers next time — the shapes repeat, so learn them!")
				return
			_begin_strum()
	elif phase == "strum":
		for m in strum_marks:
			if int(m["state"]) == 0 and phase_t > float(m["t"]) + 0.30:
				m["state"] = 2
				_show_msg("Missed a strum", Color("#ff6b6b"))
				play_sfx("click", 0.6)
		var last_t := float(strum_marks[strum_marks.size() - 1]["t"]) if not strum_marks.is_empty() else 0.0
		if phase_t > last_t + 0.85:
			_next_round()

func _next_round() -> void:
	round_idx += 1
	if round_idx >= total_rounds:
		finished = true
		var strum_acc := int(round(100.0 * float(strums_hit) / float(maxi(1, strums_total))))
		add_score(lives * 100 + identified * 40)
		finish_game(true, "Song complete! Named " + str(identified) + "/" + str(total_rounds) + " chords, strummed " + str(strum_acc) + "% on the beat, best streak x" + str(best_streak) + ". Level " + str(level + 1) + " adds chords and tempo!")
		return
	_start_round()
	set_hint("Chord " + str(round_idx + 1) + " of " + str(total_rounds) + " — name it!")

func strum_line_x() -> float:
	return W * 0.20

func track_y() -> float:
	return H * 0.665

func game_press(pos: Vector2) -> void:
	if phase == "strum" and pos.y > H * 0.56 and pos.y < H * 0.78:
		_strum()

func game_button(id: String) -> bool:
	if state != State.PLAY:
		return false
	if id.begins_with("opt"):
		_answer(int(id.trim_prefix("opt")))
		return true
	if id == "strum":
		_strum()
		return true
	return false

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	if phase == "identify" and k >= KEY_1 and k <= KEY_4:
		_answer(k - KEY_1)
	elif k == KEY_SPACE:
		_strum()

func setup_demo() -> void:
	score = 1680
	lives = 3
	streak = 4
	best_streak = 5
	identified = 4
	round_idx = 4
	# Force a photogenic strum phase on the G chord.
	progression[round_idx] = 3
	_begin_strum()
	phase_t = float(strum_marks[2]["t"]) - 0.85
	strum_marks[0]["state"] = 1
	strum_marks[1]["state"] = 1
	strums_hit = 17
	strums_total = 24
	string_vibe = 0.8
	_show_msg("PERFECT strum!", col("accent2"))
	msg_t = 1.4

# ---------- drawing ----------
func _draw_fretboard(c: Vector2, w: float, h: float, chord_idx: int, show_name: bool) -> void:
	var chord: Dictionary = CHORDS[chord_idx]
	var frets: Array = chord["frets"]
	var fingers: Array = chord["fingers"]
	var x0 := c.x - w * 0.5
	var y0 := c.y - h * 0.5
	# Wooden neck.
	rr(Rect2(x0 - 16.0 * S, y0 - 52.0 * S, w + 32.0 * S, h + 104.0 * S), Color("#6b4423"), 24.0 * S, Color(0, 0, 0, 0.35), 2)
	rr(Rect2(x0 - 16.0 * S, y0 - 52.0 * S, w + 32.0 * S, 40.0 * S), Color(1, 1, 1, 0.10), 20.0 * S)
	# Fret rows (4 frets shown) + nut.
	var rows := 4
	for f in rows + 1:
		var fy := y0 + h * float(f) / float(rows)
		var lw := 9.0 * S if f == 0 else 4.0 * S
		draw_line(Vector2(x0 - 8.0 * S, fy), Vector2(x0 + w + 8.0 * S, fy),
			Color("#f7f3ea") if f == 0 else Color("#c9a86a"), lw)
	for f in rows:
		text_right(str(f + 1), Vector2(x0 - 26.0 * S, y0 + h * (float(f) + 0.5) / float(rows)), 24.0 * S, Color(1, 1, 1, 0.75))
	# Barre (F chord): thick bar across fret 1.
	if str(chord["name"]) == "F":
		var by := y0 + h * 0.5 / float(rows)
		rr(Rect2(x0 - 4.0 * S, by - 17.0 * S, w + 8.0 * S, 34.0 * S), Color(col("accent"), 0.85), 17.0 * S)
	# Strings + markers.
	for s in 6:
		var sx := x0 + w * float(s) / 5.0
		var vibe := sin(time * 46.0 + float(s) * 1.7) * 3.2 * S * string_vibe
		draw_line(Vector2(sx, y0 - 34.0 * S), Vector2(sx + vibe, y0 + h * 0.5), Color("#e8e2d4"), (4.5 - float(s) * 0.45) * S)
		draw_line(Vector2(sx + vibe, y0 + h * 0.5), Vector2(sx, y0 + h + 34.0 * S), Color("#e8e2d4"), (4.5 - float(s) * 0.45) * S)
		text_center(STRING_NAMES[s], Vector2(sx, y0 + h + 62.0 * S), 23.0 * S, Color(1, 1, 1, 0.8), 48.0 * S)
		var fret := int(frets[s])
		if fret == -1:
			var mp := Vector2(sx, y0 - 34.0 * S)
			draw_line(mp + Vector2(-10, -10) * S, mp + Vector2(10, 10) * S, Color("#ff6b6b"), 5.0 * S)
			draw_line(mp + Vector2(10, -10) * S, mp + Vector2(-10, 10) * S, Color("#ff6b6b"), 5.0 * S)
		elif fret == 0:
			draw_arc(Vector2(sx, y0 - 34.0 * S), 11.0 * S, 0, TAU, 24, Color("#2ee66b"), 4.0 * S)
		else:
			var fy := y0 + h * (float(fret) - 0.5) / float(rows)
			draw_circle(Vector2(sx, fy + 3.0 * S), 25.0 * S, Color(0, 0, 0, 0.35))
			draw_circle(Vector2(sx, fy), 25.0 * S, col("accent"))
			draw_arc(Vector2(sx, fy), 25.0 * S, 0, TAU, 28, Color(1, 1, 1, 0.85), 3.0 * S)
			text_center(str(int(fingers[s])), Vector2(sx, fy), 28.0 * S, Color.WHITE, 52.0 * S)
	if show_name:
		text_center(str(chord["name"]), Vector2(c.x, y0 - 92.0 * S), 58.0 * S, col("accent2"), 300.0 * S)

func draw_emblem(c: Vector2, r: float) -> void:
	# Acoustic guitar body + neck with a chord shape.
	draw_circle(c + Vector2(-r * 0.18, r * 0.42), r * 0.62, Color("#c97b3f"))
	draw_circle(c + Vector2(-r * 0.18, r * 0.42), r * 0.54, Color("#e09a52"))
	draw_circle(c + Vector2(-r * 0.05, r * 0.10), r * 0.44, Color("#e09a52"))
	draw_circle(c + Vector2(-r * 0.08, r * 0.28), r * 0.24, Color("#3a2412"))
	draw_arc(c + Vector2(-r * 0.08, r * 0.28), r * 0.27, 0, TAU, 32, Color("#ffd60a"), r * 0.045)
	var neck_a := c + Vector2(r * 0.18, -r * 0.05)
	var neck_b := c + Vector2(r * 0.92, -r * 0.88)
	var dir := (neck_b - neck_a).normalized()
	var perp := Vector2(-dir.y, dir.x)
	draw_colored_polygon(PackedVector2Array([
		neck_a + perp * r * 0.17, neck_a - perp * r * 0.17,
		neck_b - perp * r * 0.13, neck_b + perp * r * 0.13]), Color("#6b4423"))
	for i in 4:
		var fp := neck_a.lerp(neck_b, 0.25 + float(i) * 0.2)
		draw_line(fp + perp * r * 0.16, fp - perp * r * 0.16, Color("#c9a86a"), r * 0.035)
	for i in 3:
		var off := perp * r * (float(i) - 1.0) * 0.09
		draw_line(c + Vector2(-r * 0.08, r * 0.28) + off, neck_b + off * 0.7, Color("#f7f3ea"), r * 0.022)
	for i in 3:
		var dp := neck_a.lerp(neck_b, 0.35 + float(i) * 0.22) + perp * r * (float(i) - 1.0) * 0.08
		draw_circle(dp, r * 0.085, col("accent"))
		draw_arc(dp, r * 0.085, 0, TAU, 20, Color.WHITE, r * 0.025)
	draw_colored_polygon(PackedVector2Array([
		neck_b + perp * r * 0.16, neck_b - perp * r * 0.16,
		neck_b + dir * r * 0.34 - perp * r * 0.10, neck_b + dir * r * 0.34 + perp * r * 0.10]), Color("#54301a"))
	for i in 3:
		var tp := neck_b + dir * r * (0.08 + float(i) * 0.11)
		draw_circle(tp + perp * r * 0.20, r * 0.05, Color("#c9d2da"))
		draw_circle(tp - perp * r * 0.20, r * 0.05, Color("#c9d2da"))
	# Sound waves.
	for i in 3:
		draw_arc(c + Vector2(-r * 0.08, r * 0.28), r * (0.42 + float(i) * 0.17), PI * 0.72, PI * 1.28, 24,
			Color(col("accent2"), 0.75 - float(i) * 0.2), r * 0.05)

func _draw_hearts() -> void:
	for i in 3:
		var c := Vector2(W - margin() - 26.0 * S - float(2 - i) * 46.0 * S, top_y() + 96.0 * S)
		var colr := Color("#ff5d8f") if i < lives else Color(1, 1, 1, 0.22)
		draw_circle(c + Vector2(-8, -4) * S, 9.0 * S, colr)
		draw_circle(c + Vector2(8, -4) * S, 9.0 * S, colr)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-16, -1) * S, c + Vector2(16, -1) * S, c + Vector2(0, 17) * S]), colr)

func game_draw() -> void:
	# Progress pips.
	for i in total_rounds:
		var p := Vector2(W * 0.5 + (float(i) - float(total_rounds - 1) * 0.5) * 44.0 * S, top_y() + 96.0 * S)
		var done := i < round_idx
		var cur := i == round_idx
		draw_circle(p, 15.0 * S if cur else 11.0 * S,
			col("accent2") if cur else (Color("#2ee66b") if done else Color(1, 1, 1, 0.25)))
		if done:
			text_center("✓", p, 20.0 * S, Color("#12351f"), 32.0 * S)
	_draw_hearts()
	if streak >= 2:
		text_left("STREAK x" + str(streak), Vector2(margin(), top_y() + 96.0 * S), 26.0 * S, col("accent2"))
	# Fretboard.
	var board_c := Vector2(W * 0.5, H * 0.36)
	_draw_fretboard(board_c, minf(W * 0.62, 430.0 * S), H * 0.26, cur_chord(), phase == "strum")
	if phase == "identify":
		text_center("Which chord is this?", Vector2(W * 0.5, H * 0.135), 36.0 * S, Color.WHITE, W - 80.0 * S)
		# Timer bar.
		var frac := clampf(1.0 - phase_t / identify_time(), 0.0, 1.0)
		var bar := Rect2(margin(), H * 0.575, W - 2.0 * margin(), 15.0 * S)
		rr(bar, Color(0, 0, 0, 0.45), 8.0 * S)
		rr(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)),
			Color("#2ee66b") if frac > 0.35 else Color("#ff6b6b"), 8.0 * S)
		if state == State.PLAY:
			var bw := (W - 2.0 * margin() - 18.0 * S) * 0.5
			for i in 4:
				var bx := margin() + float(i % 2) * (bw + 18.0 * S)
				var by := H * 0.615 + float(i / 2) * 118.0 * S
				add_button("opt" + str(i), Rect2(bx, by, bw, 100.0 * S),
					str(CHORDS[int(options[i])]["name"]), col("accent"), Color.WHITE, 44.0)
	elif phase == "strum":
		# Strum track with scrolling D/U markers.
		var ty := track_y()
		rr(Rect2(margin(), ty - 52.0 * S, W - 2.0 * margin(), 104.0 * S), Color(0, 0, 0, 0.38), 20.0 * S, Color(1, 1, 1, 0.2), 1)
		draw_line(Vector2(margin() + 14.0 * S, ty), Vector2(W - margin() - 14.0 * S, ty), Color(1, 1, 1, 0.35), 3.0 * S)
		var lx := strum_line_x()
		draw_line(Vector2(lx, ty - 52.0 * S), Vector2(lx, ty + 52.0 * S), col("accent2"), 5.0 * S)
		draw_circle(Vector2(lx, ty), 10.0 * S, col("accent2"))
		text_center("STRUM LINE", Vector2(lx, ty + 76.0 * S), 20.0 * S, Color(1, 1, 1, 0.7), 180.0 * S)
		var px_per_sec := W * 0.42
		for m in strum_marks:
			var dt := float(m["t"]) - phase_t
			var x := lx + dt * px_per_sec
			if x < margin() - 20.0 * S or x > W - margin() + 20.0 * S:
				continue
			var st := int(m["state"])
			var up := str(m["dir"]) == "U"
			var mcol := Color("#38b6ff") if up else col("accent")
			if st == 1:
				mcol = Color("#2ee66b")
			elif st == 2:
				mcol = Color(0.45, 0.45, 0.5, 0.7)
			draw_circle(Vector2(x, ty), 34.0 * S, mcol)
			draw_arc(Vector2(x, ty), 34.0 * S, 0, TAU, 30, Color(1, 1, 1, 0.85), 3.0 * S)
			# Arrow: down triangle for D, up for U.
			var sgn := -1.0 if up else 1.0
			draw_colored_polygon(PackedVector2Array([
				Vector2(x - 13.0 * S, ty - sgn * 10.0 * S),
				Vector2(x + 13.0 * S, ty - sgn * 10.0 * S),
				Vector2(x, ty + sgn * 16.0 * S)]), Color.WHITE)
			text_center(str(m["dir"]), Vector2(x, ty - 52.0 * S), 22.0 * S, Color(1, 1, 1, 0.85), 48.0 * S)
		text_center("Tap as each marker crosses the line!", Vector2(W * 0.5, H * 0.575), 27.0 * S, Color(1, 1, 1, 0.9), W - 80.0 * S)
		if state == State.PLAY:
			add_button("strum", Rect2(W * 0.5 - 210.0 * S, bottom_y() - 122.0 * S, 420.0 * S, 104.0 * S),
				"STRUM!", col("accent"), Color.WHITE, 42.0)
	if msg_t > 0.0:
		text_center(msg, Vector2(W * 0.5, H * 0.815 if phase == "identify" else H * 0.775), 32.0 * S,
			Color(msg_col, clampf(msg_t / 0.5, 0.0, 1.0)), W - 70.0 * S)
	if state == State.PLAY:
		hud("SCORE  " + str(score), "CHORD " + str(mini(round_idx + 1, total_rounds)) + "/" + str(total_rounds))
	else:
		chip(Rect2(margin(), top_y(), 232.0 * S, 54.0 * S), "SCORE  " + str(score), 26.0)
