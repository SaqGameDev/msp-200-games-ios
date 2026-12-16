extends "res://scripts/framework.gd"
# Drum Beat Studio — 8 synthesized pads + 16-step sequencer, presets,
# BPM control, free play and a recreate-the-pattern challenge mode.

const TRACKS := ["KICK", "SNARE", "HAT", "CLAP", "TOM", "CRASH", "SHAKER", "COWBELL"]
const TRACK_COLS := [Color("#ff5d5d"), Color("#ffb703"), Color("#7fe7dc"), Color("#ff8ac2"),
	Color("#8b5cff"), Color("#ffd60a"), Color("#2ee66b"), Color("#38b6ff")]
const PRESET_NAMES := ["Backbeat Groove", "Funky Pocket", "Driving Rock", "Latin Carnival"]
const PRESETS := [
	["x.....x.x.......", "....x.......x...", "x.x.x.x.x.x.x.x.", "................",
		"..............x.", "x...............", "..x...x...x...x.", "................"],
	["x..x....x..x....", "....x.......x..x", "..x...x...x...x.", "............x...",
		"..........x.....", "................", "x.x.x.x.x.x.x.x.", "......x.......x."],
	["x.......x.......", "....x.......x...", "x.x.x.x.x.x.x.x.", "....x.......x...",
		"............xx..", "x...............", "................", "................"],
	["x..x..x...x..x..", "....x.......x...", "x.xxx.x.x.xxx.x.", "......x.......x.",
		"..x.......x.....", "x...............", "x.x.x.x.x.x.x.x.", "x...x...x...x..."],
]

var grid: Array = [] # [track][step] bool
var target: Array = []
var mode: String = "free" # free | challenge
var playing: bool = false
var hear_target: bool = false
var hear_bars: int = 0
var step_idx: int = 0
var step_timer: float = 0.0
var bpm: float = 112.0
var preset_idx: int = 0
var pad_flash: Array = []
var attempts: int = 3
var last_match: int = -1
var msg: String = ""
var msg_t: float = 0.0
var finished: bool = false
var drum_cache: Dictionary = {}

func config() -> Dictionary:
	return {
		"title": "Drum Beat Studio",
		"tagline": "Tap the pads, build the beat, nail the pattern!",
		"howto": "Eight real synthesized drums — kick, snare, hat, clap, tom, crash, shaker and cowbell. Tap the pads to play them live, then tap cells in the 16-step sequencer to build a looping beat. Press PLAY, twist the BPM, or load a preset groove to get started.\n\nIn CHALLENGE mode a target pattern appears as ghost rings in the grid. Recreate it by toggling cells, press HEAR IT to listen to the target loop, then CHECK MY BEAT. Match at least 80% to win — you get 3 checks, and higher levels hide busier patterns.\n\nFree play is endless: clear the grid and invent your own groove!",
		"seed": 13757, "sfx_base": 196.0,
		"music_notes": [196.0, 246.9, 293.7, 392.0, 293.7, 246.9],
		"palette": {"bg_top": Color("#10182e"), "bg_bottom": Color("#1d2b52"), "accent": Color("#ffb703"), "accent2": Color("#7fe7dc"), "panel": Color("#182540")},
		"over_demo": "That beat needs work — listen to the target again and check the ghost rings!",
	}

# ---------- synthesized drums ----------
func _drum_stream(kind: int) -> AudioStreamWAV:
	if drum_cache.has(kind):
		return drum_cache[kind]
	var rate := 22050
	var durs := [0.32, 0.22, 0.07, 0.28, 0.30, 0.80, 0.14, 0.30]
	var n := int(float(durs[kind]) * rate)
	var s := PackedFloat32Array()
	s.resize(n)
	var r := RandomNumberGenerator.new()
	r.seed = 4242 + kind * 131
	var phase := 0.0
	var prev_noise := 0.0
	for i in n:
		var t := float(i) / rate
		var frac := float(i) / float(n)
		var noise := r.randf_range(-1.0, 1.0)
		var hp := noise - prev_noise # crude high-pass for hats/crash
		prev_noise = noise
		var v := 0.0
		match kind:
			0: # kick: pitch drop 150 -> 44 Hz
				var f := 44.0 + 106.0 * exp(-t * 28.0)
				phase += TAU * f / rate
				v = sin(phase) * exp(-t * 11.0)
			1: # snare: noise snap + body tone
				phase += TAU * 185.0 / rate
				v = (noise * 0.65 + sin(phase) * 0.4) * exp(-t * 22.0)
			2: # hat: short bright tick
				v = hp * 0.55 * exp(-t * 90.0)
			3: # clap: three noise bursts + tail
				var burst_env := 0.0
				for b in [0.0, 0.018, 0.036]:
					if t >= b:
						burst_env = maxf(burst_env, exp(-(t - b) * 160.0))
				v = hp * 0.6 * maxf(burst_env, exp(-t * 14.0) * 0.7)
			4: # tom: pitch drop 190 -> 95 Hz
				var f2 := 95.0 + 95.0 * exp(-t * 16.0)
				phase += TAU * f2 / rate
				v = (sin(phase) + 0.3 * sin(phase * 2.0)) * exp(-t * 10.0) * 0.85
			5: # crash: long shimmering noise
				v = hp * 0.5 * exp(-t * 4.5) * minf(1.0, t * 220.0)
			6: # shaker: soft noise swell
				v = hp * 0.45 * sin(PI * clampf(frac, 0.0, 1.0))
			7: # cowbell: two inharmonic squares
				phase += TAU * 587.0 / rate
				v = (sign(sin(phase)) * 0.35 + sign(sin(phase * 1.44)) * 0.3) * exp(-t * 13.0)
		s[i] = clampf(v, -1.0, 1.0) * 0.9
	var w := _make_wav(s, rate)
	drum_cache[kind] = w
	return w

func play_drum(kind: int) -> void:
	pad_flash[kind] = 1.0
	if not sound_on:
		return
	for p in sfx_players:
		if not p.playing:
			p.stream = _drum_stream(kind)
			p.pitch_scale = 1.0
			p.volume_db = -2.0
			p.play()
			return

# ---------- state ----------
func _empty_grid() -> Array:
	var g: Array = []
	for t in 8:
		var row: Array = []
		for s in 16:
			row.append(false)
		g.append(row)
	return g

func _load_preset(idx: int) -> void:
	grid = _empty_grid()
	for t in 8:
		var pat: String = PRESETS[idx][t]
		for s in 16:
			grid[t][s] = pat[s] == "x"

func _make_target() -> void:
	target = _empty_grid()
	var r := RandomNumberGenerator.new()
	r.seed = 13757 + level * 104729 + rng.randi_range(0, 99999)
	# Musical skeleton: kick on beats, snare on 2 & 4, hats on 8ths.
	for s in [0, 8]:
		target[0][s] = true
	if r.randf() < 0.8:
		target[0][10] = true
	if level >= 2 and r.randf() < 0.7:
		target[0][6] = true
	for s in [4, 12]:
		target[1][s] = true
	for s in range(0, 16, 2):
		if r.randf() < 0.85:
			target[2][s] = true
	# Extra flavour grows with level.
	var extras := 3 + level * 2
	for i in extras:
		var t := r.randi_range(3, 7)
		var s := r.randi_range(0, 15)
		target[t][s] = true
	if r.randf() < 0.6:
		target[5][0] = true

func game_start() -> void:
	mode = "free"
	playing = false
	hear_target = false
	step_idx = 0
	step_timer = 0.0
	bpm = 108.0 + float(mini(level, 6)) * 4.0
	preset_idx = 0
	attempts = 3
	last_match = -1
	msg = ""
	msg_t = 0.0
	finished = false
	pad_flash = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	_load_preset(0)
	_make_target()
	set_hint("Tap pads, toggle steps, press PLAY!")

func _set_mode(m: String) -> void:
	mode = m
	finished = false
	if m == "challenge":
		attempts = 3
		last_match = -1
		_make_target()
		grid = _empty_grid()
		# Seed the obvious backbeat so the grid is not daunting.
		grid[1][4] = true
		grid[1][12] = true
		msg = "Recreate the ghost-ring pattern!"
	else:
		msg = "Free play — build any groove you like!"
	msg_t = 2.6
	play_sfx("pop", 1.1)

func _match_pct() -> int:
	var hits := 0
	var target_count := 0
	var extra := 0
	for t in 8:
		for s in 16:
			if bool(target[t][s]):
				target_count += 1
				if bool(grid[t][s]):
					hits += 1
			elif bool(grid[t][s]):
				extra += 1
	if target_count == 0:
		return 100
	return clampi(int(round(100.0 * float(hits) / float(target_count + extra))), 0, 100)

func _check_beat() -> void:
	if mode != "challenge" or finished:
		return
	last_match = _match_pct()
	if last_match >= 80:
		finished = true
		add_score(400 + last_match * 6 + attempts * 100)
		finish_game(true, "You recreated the pattern at " + str(last_match) + "% match with " + str(attempts) + " check(s) to spare. Level " + str(level + 1) + " hides a busier groove!")
		play_sfx("win")
		return
	attempts -= 1
	if attempts <= 0:
		finished = true
		add_score(last_match * 3)
		finish_game(false, "Best match " + str(last_match) + "% — the target needed 80%. Press HEAR IT, copy the ghost rings track by track, and try again.")
		return
	msg = str(last_match) + "% match — need 80%. " + str(attempts) + " check(s) left!"
	msg_t = 3.0
	play_sfx("hit", 0.9)
	add_shake(4.0)

func game_update(delta: float) -> void:
	msg_t = maxf(0.0, msg_t - delta)
	for i in 8:
		pad_flash[i] = maxf(0.0, float(pad_flash[i]) - delta * 4.0)
	if not playing or finished:
		return
	step_timer += delta
	var step_dur := 60.0 / bpm / 4.0
	while step_timer >= step_dur:
		step_timer -= step_dur
		_trigger_step(step_idx)
		step_idx += 1
		if step_idx >= 16:
			step_idx = 0
			if hear_target:
				hear_bars -= 1
				if hear_bars <= 0:
					hear_target = false
					msg = "Now build it in the grid!"
					msg_t = 2.2

func _trigger_step(s: int) -> void:
	var src: Array = target if hear_target else grid
	for t in 8:
		if bool(src[t][s]):
			play_drum(t)

# ---------- layout ----------
func pad_rect(i: int) -> Rect2:
	var area_w := W - 2.0 * margin()
	var pw := area_w / 8.0
	var y := top_y() + 64.0 * S
	return Rect2(margin() + pw * float(i) + 5.0 * S, y, pw - 10.0 * S, minf(104.0 * S, H * 0.17))

func grid_rect() -> Rect2:
	var y0 := pad_rect(0).position.y + pad_rect(0).size.y + 32.0 * S
	var y1 := bottom_y() - 92.0 * S
	return Rect2(margin(), y0, W - 2.0 * margin(), y1 - y0)

func cell_rect(t: int, s: int) -> Rect2:
	var g := grid_rect()
	var label_w := 114.0 * S
	var cw := (g.size.x - label_w) / 16.0
	var ch := g.size.y / 8.0
	return Rect2(g.position.x + label_w + cw * float(s) + 2.0 * S,
		g.position.y + ch * float(t) + 2.0 * S, cw - 4.0 * S, ch - 4.0 * S)

func game_press(pos: Vector2) -> void:
	if finished:
		return
	for i in 8:
		if pad_rect(i).has_point(pos):
			play_drum(i)
			add_score(1)
			return
	for t in 8:
		for s in 16:
			if cell_rect(t, s).has_point(pos):
				grid[t][s] = not bool(grid[t][s])
				if bool(grid[t][s]):
					play_drum(t)
				else:
					play_sfx("click", 0.8)
				last_match = -1
				return

func game_button(id: String) -> bool:
	if state != State.PLAY:
		return false
	match id:
		"playpause":
			playing = not playing
			hear_target = false
			if playing:
				step_idx = 0
				step_timer = 0.0
				_trigger_step(0)
				step_idx = 1
			play_sfx("click", 1.2)
			return true
		"bpm_down":
			bpm = maxf(70.0, bpm - 4.0)
			play_sfx("click", 0.9)
			return true
		"bpm_up":
			bpm = minf(170.0, bpm + 4.0)
			play_sfx("click", 1.15)
			return true
		"preset":
			preset_idx = (preset_idx + 1) % PRESETS.size()
			_load_preset(preset_idx)
			if mode == "challenge":
				mode = "free"
			msg = "Preset: " + PRESET_NAMES[preset_idx]
			msg_t = 2.2
			play_sfx("pop", 1.05)
			return true
		"mode":
			_set_mode("challenge" if mode == "free" else "free")
			return true
		"clear":
			grid = _empty_grid()
			play_sfx("pop", 0.8)
			return true
		"hear":
			if mode == "challenge":
				hear_target = true
				hear_bars = 2
				playing = true
				step_idx = 0
				step_timer = 0.0
				_trigger_step(0)
				step_idx = 1
				msg = "Listening to the target..."
				msg_t = 2.0
			return true
		"check":
			_check_beat()
			return true
	return false

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	if k >= KEY_1 and k <= KEY_8:
		play_drum(k - KEY_1)
	elif k == KEY_SPACE:
		game_button("playpause")

func setup_demo() -> void:
	score = 1250
	mode = "challenge"
	attempts = 2
	last_match = 64
	playing = true
	step_idx = 9
	bpm = 120.0
	# Player grid: target mostly copied, a few cells still missing/wrong.
	for t in 8:
		for s in 16:
			grid[t][s] = bool(target[t][s])
	grid[2][6] = false
	grid[6][3] = false
	grid[0][14] = true
	pad_flash = [0.0, 0.9, 0.5, 0.0, 0.0, 0.0, 0.4, 0.0]
	msg = "64% match — need 80%. 2 checks left!"
	msg_t = 3.0

func draw_emblem(c: Vector2, r: float) -> void:
	# Drum kit: kick, snare, toms, cymbals, sticks.
	draw_line(c + Vector2(-r * 0.95, r * 0.55), c + Vector2(-r * 0.55, -r * 0.15), Color("#8d93a3"), r * 0.05)
	draw_line(c + Vector2(r * 0.95, r * 0.55), c + Vector2(r * 0.55, -r * 0.15), Color("#8d93a3"), r * 0.05)
	for side in [-1.0, 1.0]:
		var cy := c + Vector2(side * r * 0.72, -r * 0.62)
		draw_circle(cy + Vector2(0, r * 0.05), r * 0.34, Color(0, 0, 0, 0.25))
		# Cymbal as flattened ellipse via scaled arcs: draw polygon fan.
		var pts := PackedVector2Array()
		for i in 25:
			var a := TAU * float(i) / 24.0
			pts.append(cy + Vector2(cos(a) * r * 0.36, sin(a) * r * 0.13))
		draw_colored_polygon(pts, Color("#ffd60a"))
		draw_circle(cy, r * 0.09, Color("#e6a817"))
	for side in [-1.0, 1.0]:
		var tc := c + Vector2(side * r * 0.34, -r * 0.28)
		draw_circle(tc, r * 0.30, TRACK_COLS[4])
		draw_circle(tc, r * 0.24, Color("#f7f3ea"))
		draw_circle(tc + Vector2(-r * 0.07, -r * 0.07), r * 0.08, Color(1, 1, 1, 0.8))
	var sc := c + Vector2(-r * 0.68, r * 0.28)
	draw_circle(sc, r * 0.30, Color("#c9d2da"))
	draw_circle(sc, r * 0.25, Color("#f7f3ea"))
	draw_arc(sc, r * 0.30, 0, TAU, 32, Color("#8d93a3"), r * 0.045)
	var kc := c + Vector2(r * 0.18, r * 0.42)
	draw_circle(kc, r * 0.52, TRACK_COLS[0])
	draw_circle(kc, r * 0.44, Color("#f7f3ea"))
	draw_circle(kc, r * 0.20, TRACK_COLS[0])
	draw_circle(kc + Vector2(-r * 0.14, -r * 0.16), r * 0.10, Color(1, 1, 1, 0.7))
	# Sticks.
	draw_line(c + Vector2(-r * 0.95, -r * 0.95), sc + Vector2(r * 0.05, -r * 0.18), Color("#d9a05b"), r * 0.07)
	draw_circle(sc + Vector2(r * 0.05, -r * 0.18), r * 0.07, Color("#f2c49b"))
	draw_line(c + Vector2(r * 0.95, -r * 0.90), c + Vector2(r * 0.38, -r * 0.42), Color("#d9a05b"), r * 0.07)
	draw_circle(c + Vector2(r * 0.38, -r * 0.42), r * 0.07, Color("#f2c49b"))

func game_draw() -> void:
	# Pads.
	for i in 8:
		var pr := pad_rect(i)
		var flash := float(pad_flash[i])
		var base: Color = TRACK_COLS[i]
		rr(pr, Color(base, 0.28 + 0.55 * flash), 16.0 * S, Color(base, 0.95), 3)
		rr(Rect2(pr.position + Vector2(6, 5) * S, Vector2(pr.size.x - 12.0 * S, pr.size.y * 0.36)), Color(1, 1, 1, 0.16 + 0.25 * flash), 12.0 * S)
		# Drum-head circle.
		var hc := Vector2(pr.get_center().x, pr.position.y + pr.size.y * 0.38)
		draw_circle(hc, minf(pr.size.x, pr.size.y) * (0.20 + 0.05 * flash), Color(1, 1, 1, 0.9))
		draw_circle(hc, minf(pr.size.x, pr.size.y) * 0.11, base)
		text_center(TRACKS[i], Vector2(pr.get_center().x, pr.position.y + pr.size.y * 0.80), 21.0 * S, Color.WHITE, pr.size.x)
	# Sequencer panel.
	var g := grid_rect()
	rr(g.grow(8.0 * S), Color(0, 0, 0, 0.35), 18.0 * S, Color(1, 1, 1, 0.18), 1)
	for t in 8:
		var row_y := g.position.y + g.size.y / 8.0 * (float(t) + 0.5)
		text_right(TRACKS[t], Vector2(g.position.x + 106.0 * S, row_y), 19.0 * S, TRACK_COLS[t])
		for s in 16:
			var cr := cell_rect(t, s)
			var beat_col := s % 4 == 0
			var cell_base := Color(1, 1, 1, 0.13) if beat_col else Color(1, 1, 1, 0.05)
			if playing and s == (step_idx + 15) % 16:
				cell_base = Color(1, 1, 1, 0.22)
			rr(cr, cell_base, 7.0 * S)
			if mode == "challenge" and bool(target[t][s]):
				# Ghost ring = target cell to recreate.
				draw_arc(cr.get_center(), minf(cr.size.x, cr.size.y) * 0.34, 0, TAU, 24, Color(1, 1, 1, 0.85), 3.0 * S)
			if bool(grid[t][s]):
				var on_col: Color = TRACK_COLS[t]
				rr(cr.grow(-2.0 * S), on_col, 7.0 * S)
				rr(Rect2(cr.position + Vector2(4, 3) * S, Vector2(cr.size.x - 8.0 * S, cr.size.y * 0.34)), Color(1, 1, 1, 0.35), 5.0 * S)
	# Playhead.
	if playing:
		var cur := (step_idx + 15) % 16
		var cr := cell_rect(0, cur)
		draw_line(Vector2(cr.get_center().x, g.position.y - 4.0 * S), Vector2(cr.get_center().x, g.position.y + g.size.y + 4.0 * S),
			Color(col("accent2"), 0.75), 3.5 * S)
	# Message line above pads right side / mode chip.
	var mode_label := "CHALLENGE" if mode == "challenge" else "FREE PLAY"
	if hear_target:
		mode_label = "♪ TARGET ♪"
	chip(Rect2(W * 0.5 - 150.0 * S, top_y(), 300.0 * S, 54.0 * S), mode_label, 25.0)
	if msg_t > 0.0:
		text_center(msg, Vector2(W * 0.5, grid_rect().position.y - 16.0 * S), 23.0 * S, col("accent2"), W - 160.0 * S)
	# Controls row.
	if state == State.PLAY:
		var by := bottom_y() - 78.0 * S
		var bh := 68.0 * S
		var x := margin()
		var defs: Array = []
		defs.append(["playpause", "❚❚ STOP" if playing else "▶ PLAY", col("accent")])
		defs.append(["bpm_down", "BPM −", Color(1, 1, 1, 0.18)])
		defs.append(["bpm_up", str(int(bpm)) + " +", Color(1, 1, 1, 0.18)])
		defs.append(["preset", "PRESET", Color(1, 1, 1, 0.18)])
		defs.append(["mode", "FREE" if mode == "challenge" else "CHALLENGE", Color("#8b5cff")])
		if mode == "challenge":
			defs.append(["hear", "♪ HEAR IT", Color("#38b6ff")])
			defs.append(["check", "CHECK ✓", Color("#2ee66b")])
		defs.append(["clear", "CLEAR", Color(1, 1, 1, 0.18)])
		var bw := (W - 2.0 * margin() - float(defs.size() - 1) * 10.0 * S) / float(defs.size())
		for d in defs:
			add_button(str(d[0]), Rect2(x, by, bw, bh), str(d[1]), d[2], Color.WHITE, 24.0)
			x += bw + 10.0 * S
		hud("SCORE  " + str(score), "")
	else:
		chip(Rect2(margin(), top_y(), 232.0 * S, 54.0 * S), "SCORE  " + str(score), 26.0)
