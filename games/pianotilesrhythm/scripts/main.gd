extends "res://scripts/framework.gd"
# Piano Tiles Rhythm — tap each falling tile as it crosses the hit line.
# Original generated melodies; the real note tone sounds when you hit it.

const LANE_COLS := [Color("#ff5d8f"), Color("#ffb703"), Color("#2ee66b"), Color("#38b6ff")]
const SCALE := [0, 2, 4, 7, 9, 12, 14, 16] # C major pentatonic-ish, semitones
const SONG_NAMES := ["Morning Meadow", "Bubble Parade", "Starlight Waltz", "Rainbow Picnic", "Moonbeam March", "Firefly Boogie"]

var notes: Array = [] # {lane, t (sec), freq, state: 0 pending 1 hit 2 missed}
var song_t: float = 0.0
var bpm: float = 96.0
var lives: int = 5
var combo: int = 0
var best_combo: int = 0
var perfects: int = 0
var goods: int = 0
var misses: int = 0
var judge_text: String = ""
var judge_col: Color = Color.WHITE
var judge_t: float = 0.0
var lane_flash: Array = [0.0, 0.0, 0.0, 0.0]
var lane_bad: Array = [0.0, 0.0, 0.0, 0.0]
var finished: bool = false
var tone_cache: Dictionary = {}

func config() -> Dictionary:
	return {
		"title": "Piano Tiles Rhythm",
		"tagline": "Tap the tiles on the line, play the melody!",
		"howto": "Notes fall down four lanes in time with an original melody. Tap a lane (or press D F J K) exactly as its tile crosses the glowing hit line — the real piano note sounds when you hit it.\n\nPERFECT timing scores most, GOOD still counts, and a MISS costs one of your 5 hearts and breaks your combo. Tapping an empty lane also breaks your combo, so stay on the beat!\n\nFinish the whole song with hearts to spare to win. Every level the tempo rises, the tiles fall faster and the melody gets busier.",
		"seed": 13656, "sfx_base": 523.3,
		"music_notes": [523.3, 587.3, 659.3, 784.0, 659.3, 587.3],
		"palette": {"bg_top": Color("#171233"), "bg_bottom": Color("#2b1454"), "accent": Color("#ff5d8f"), "accent2": Color("#ffd60a"), "panel": Color("#241a4a")},
		"over_demo": "The melody slipped away — watch the hit line and tap right on the beat!",
	}

func play_note(freq: float) -> void:
	if not sound_on:
		return
	var key := str(int(freq))
	if not tone_cache.has(key):
		tone_cache[key] = _tone(freq, freq * 0.998, 0.55, "sine", 0.55)
	for p in sfx_players:
		if not p.playing:
			p.stream = tone_cache[key]
			p.pitch_scale = 1.0
			p.volume_db = -3.0
			p.play()
			return

func game_start() -> void:
	bpm = minf(96.0 + float(level - 1) * 9.0, 152.0)
	lives = 5
	combo = 0
	best_combo = 0
	perfects = 0
	goods = 0
	misses = 0
	judge_text = ""
	judge_t = 0.0
	lane_flash = [0.0, 0.0, 0.0, 0.0]
	lane_bad = [0.0, 0.0, 0.0, 0.0]
	finished = false
	_generate_song()
	song_t = -2.0 * 60.0 / bpm # two-beat count-in
	set_hint("Tap each lane as its tile crosses the line!")

func _generate_song() -> void:
	notes.clear()
	var r := RandomNumberGenerator.new()
	r.seed = 13656 + level * 7919
	var beat := 60.0 / bpm
	var total_beats := 44 + mini(level, 6) * 4
	var idx := 3 # scale index, walks melodically
	var t_beat := 0.0
	var phrase := 0
	while t_beat < float(total_beats):
		# Melodic walk with phrase endings resolving toward the tonic area.
		var step := r.randi_range(-2, 2)
		if phrase >= 7:
			idx = clampi(idx + (1 if idx < 3 else -1), 0, 7)
			phrase = 0
		else:
			idx = clampi(idx + step, 0, 7)
			phrase += 1
		var semi: int = SCALE[idx]
		var freq := 261.63 * pow(2.0, float(semi) / 12.0)
		notes.append({"lane": idx / 2, "t": t_beat * beat, "freq": freq, "state": 0})
		# Rhythm: mostly quarter notes, eighth-note pairs appear as levels rise.
		var roll := r.randf()
		if level >= 2 and roll < 0.16 + float(level) * 0.02:
			t_beat += 0.5
		elif roll > 0.92:
			t_beat += 2.0 # breathing rest
		else:
			t_beat += 1.0

func hit_y() -> float:
	return H * 0.815

func lane_rect(lane: int) -> Rect2:
	var play_w := minf(W - 2.0 * margin(), 640.0 * S)
	var x0 := W * 0.5 - play_w * 0.5
	var lw := play_w / 4.0
	return Rect2(x0 + lw * float(lane), top_y() + 128.0 * S, lw, hit_y() - top_y() - 128.0 * S + 92.0 * S)

func approach_time() -> float:
	return maxf(1.45, 2.35 - float(level - 1) * 0.13)

func game_update(delta: float) -> void:
	for i in 4:
		lane_flash[i] = maxf(0.0, float(lane_flash[i]) - delta * 3.2)
		lane_bad[i] = maxf(0.0, float(lane_bad[i]) - delta * 3.2)
	judge_t = maxf(0.0, judge_t - delta)
	if finished:
		return
	song_t += delta
	for n in notes:
		if int(n["state"]) == 0 and song_t > float(n["t"]) + 0.24:
			n["state"] = 2
			misses += 1
			combo = 0
			lives -= 1
			lane_bad[int(n["lane"])] = 1.0
			_show_judge("MISS", Color("#ff6b6b"))
			play_sfx("hit", 0.8)
			add_shake(5.0)
			if lives <= 0:
				finished = true
				finish_game(false, "Out of hearts at " + str(_progress_pct()) + "% of \"" + _song_name() + "\". Best combo x" + str(best_combo) + " — tap right as tiles touch the line.")
				return
	if notes.size() > 0 and song_t > float(notes[notes.size() - 1]["t"]) + 1.0:
		finished = true
		var total := maxi(1, perfects + goods + misses)
		var acc := int(round(100.0 * (float(perfects) + 0.6 * float(goods)) / float(total)))
		add_score(lives * 80 + best_combo * 5)
		finish_game(true, "Song complete! Accuracy " + str(acc) + "% (" + str(perfects) + " perfect, " + str(goods) + " good, " + str(misses) + " missed), best combo x" + str(best_combo) + ". Level " + str(level + 1) + " plays faster!")

func _song_name() -> String:
	return SONG_NAMES[(level - 1) % SONG_NAMES.size()]

func _progress_pct() -> int:
	if notes.is_empty():
		return 0
	return clampi(int(100.0 * song_t / maxf(0.01, float(notes[notes.size() - 1]["t"]))), 0, 100)

func _show_judge(t: String, c: Color) -> void:
	judge_text = t
	judge_col = c
	judge_t = 0.65

func tap_lane(lane: int) -> void:
	if finished or state != State.PLAY:
		return
	lane_flash[lane] = 1.0
	var best_n: Dictionary = {}
	var best_dt := 999.0
	for n in notes:
		if int(n["state"]) == 0 and int(n["lane"]) == lane:
			var dt := absf(song_t - float(n["t"]))
			if dt < best_dt:
				best_dt = dt
				best_n = n
	if best_n.is_empty() or best_dt > 0.24:
		# Empty tap: combo breaks, no heart lost.
		if combo >= 5:
			_show_judge("OFF BEAT", Color(1, 1, 1, 0.85))
		combo = 0
		play_sfx("click", 0.7)
		return
	best_n["state"] = 1
	combo += 1
	best_combo = maxi(best_combo, combo)
	play_note(float(best_n["freq"]))
	var lr := lane_rect(lane)
	var pos := Vector2(lr.get_center().x, hit_y())
	if best_dt <= 0.10:
		perfects += 1
		add_score(100 + mini(combo, 30) * 2)
		_show_judge("PERFECT", col("accent2"))
		burst(pos, LANE_COLS[lane], 16, 280.0)
	else:
		goods += 1
		add_score(50 + mini(combo, 30))
		_show_judge("GOOD", Color("#7fe7dc"))
		burst(pos, LANE_COLS[lane], 8, 200.0)
	if combo > 0 and combo % 20 == 0:
		floater(Vector2(W * 0.5, H * 0.42), str(combo) + " COMBO!", col("accent2"))
		play_sfx("coin", 1.2)

func game_press(pos: Vector2) -> void:
	for lane in 4:
		var lr := lane_rect(lane)
		if pos.x >= lr.position.x and pos.x < lr.position.x + lr.size.x and pos.y > top_y() + 90.0 * S:
			tap_lane(lane)
			return

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	match k:
		KEY_D, KEY_1: tap_lane(0)
		KEY_F, KEY_2: tap_lane(1)
		KEY_J, KEY_3: tap_lane(2)
		KEY_K, KEY_4: tap_lane(3)

func setup_demo() -> void:
	score = 2450
	lives = 4
	combo = 18
	best_combo = 24
	perfects = 21
	goods = 6
	misses = 1
	if notes.size() > 30:
		# Pick a window with varied lanes; next tile ~1.1s from the line.
		var start_i := 24
		for i in range(10, notes.size() - 8):
			var lanes_seen := {}
			for j in range(i, i + 6):
				lanes_seen[int(notes[j]["lane"])] = true
			if lanes_seen.size() >= 3:
				start_i = i
				break
		song_t = float(notes[start_i]["t"]) - 1.65
		for i in notes.size():
			notes[i]["state"] = 1 if i < start_i else 0
	_show_judge("PERFECT", col("accent2"))
	judge_t = 0.6
	lane_flash = [0.0, 0.7, 0.0, 0.0]
	judge_t = 1.6

func _draw_heart(c: Vector2, r: float, filled: bool) -> void:
	var colr := Color("#ff5d8f") if filled else Color(1, 1, 1, 0.22)
	draw_circle(c + Vector2(-r * 0.45, -r * 0.25), r * 0.52, colr)
	draw_circle(c + Vector2(r * 0.45, -r * 0.25), r * 0.52, colr)
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-r * 0.92, -r * 0.05), c + Vector2(r * 0.92, -r * 0.05), c + Vector2(0, r * 1.0)]), colr)
	if filled:
		draw_circle(c + Vector2(-r * 0.42, -r * 0.42), r * 0.16, Color(1, 1, 1, 0.75))

func _draw_note_tile(c: Vector2, w: float, h: float, colr: Color, alpha: float) -> void:
	var rect := Rect2(c - Vector2(w, h) * 0.5, Vector2(w, h))
	rr(rect, Color(colr, alpha), 20.0 * S, Color(1, 1, 1, 0.55 * alpha), 2)
	rr(Rect2(rect.position + Vector2(7, 6) * S, Vector2(w - 14.0 * S, h * 0.36)), Color(1, 1, 1, 0.30 * alpha), 14.0 * S)
	# Note head + stem.
	var head := c + Vector2(-w * 0.10, h * 0.16)
	draw_circle(head, 15.0 * S, Color(1, 1, 1, 0.95 * alpha))
	draw_circle(head, 8.0 * S, Color(colr, alpha))
	draw_line(head + Vector2(13.0 * S, -4.0 * S), head + Vector2(13.0 * S, -h * 0.34), Color(1, 1, 1, 0.95 * alpha), 5.0 * S)
	draw_colored_polygon(PackedVector2Array([
		head + Vector2(13.0 * S, -h * 0.34), head + Vector2(34.0 * S, -h * 0.22),
		head + Vector2(13.0 * S, -h * 0.10)]), Color(1, 1, 1, 0.95 * alpha))

func draw_emblem(c: Vector2, r: float) -> void:
	# Piano keys with falling tiles.
	var kw := r * 1.7
	var kh := r * 1.15
	var x0 := c.x - kw * 0.5
	var y0 := c.y - kh * 0.28
	rr(Rect2(x0 - r * 0.08, y0 - r * 0.08, kw + r * 0.16, kh + r * 0.16), Color("#241a3d"), r * 0.12)
	for i in 7:
		var kx := x0 + kw * float(i) / 7.0
		rr(Rect2(kx + 2.0, y0, kw / 7.0 - 4.0, kh), Color("#f7f3ea"), r * 0.05)
	for i in [0, 1, 3, 4, 5]:
		var kx := x0 + kw * float(i + 1) / 7.0
		rr(Rect2(kx - kw * 0.035, y0, kw * 0.07, kh * 0.58), Color("#1c1c26"), r * 0.04)
	_draw_note_tile(c + Vector2(-r * 0.52, -r * 0.78), r * 0.44, r * 0.52, LANE_COLS[0], 1.0)
	_draw_note_tile(c + Vector2(r * 0.02, -r * 0.95), r * 0.44, r * 0.52, LANE_COLS[2], 1.0)
	_draw_note_tile(c + Vector2(r * 0.55, -r * 0.72), r * 0.44, r * 0.52, LANE_COLS[3], 1.0)

func game_draw() -> void:
	var hy := hit_y()
	# Stage glow + lane columns.
	draw_circle(Vector2(W * 0.5, hy), W * 0.55, Color(col("accent"), 0.10))
	for lane in 4:
		var lr := lane_rect(lane)
		var base := Color(1, 1, 1, 0.055) if lane % 2 == 0 else Color(0, 0, 0, 0.16)
		rr(lr, base, 16.0 * S)
		if float(lane_flash[lane]) > 0.0:
			rr(lr, Color(LANE_COLS[lane], 0.30 * float(lane_flash[lane])), 16.0 * S)
		if float(lane_bad[lane]) > 0.0:
			rr(lr, Color(1, 0.25, 0.25, 0.28 * float(lane_bad[lane])), 16.0 * S)
		# Receptor ring on the hit line.
		var rc := Vector2(lr.get_center().x, hy)
		draw_arc(rc, 34.0 * S, 0, TAU, 36, Color(LANE_COLS[lane], 0.9), 5.0 * S)
		draw_circle(rc, 9.0 * S, Color(LANE_COLS[lane], 0.9))
		text_center(["D", "F", "J", "K"][lane], Vector2(rc.x, hy + 66.0 * S), 24.0 * S, Color(1, 1, 1, 0.55), lr.size.x)
	# Hit line.
	var play_w := minf(W - 2.0 * margin(), 640.0 * S)
	draw_line(Vector2(W * 0.5 - play_w * 0.5, hy), Vector2(W * 0.5 + play_w * 0.5, hy), Color(1, 1, 1, 0.85), 4.0 * S)
	draw_line(Vector2(W * 0.5 - play_w * 0.5, hy), Vector2(W * 0.5 + play_w * 0.5, hy), Color(col("accent2"), 0.35 + 0.2 * sin(time * 6.0)), 10.0 * S)
	# Falling tiles.
	var top := top_y() + 128.0 * S
	var speed := (hy - top) / approach_time()
	for n in notes:
		var dt := float(n["t"]) - song_t
		if dt > approach_time() or dt < -0.45:
			continue
		var lane := int(n["lane"])
		var lr := lane_rect(lane)
		var y := hy - dt * speed
		var st := int(n["state"])
		var alpha := 1.0
		if st == 1:
			alpha = clampf(1.0 + dt * 3.0, 0.0, 0.55)
		elif st == 2:
			alpha = 0.35
		if alpha <= 0.02:
			continue
		var colr: Color = LANE_COLS[lane] if st != 2 else Color("#6b6b7a")
		_draw_note_tile(Vector2(lr.get_center().x, y), lr.size.x * 0.80, 104.0 * S, colr, alpha)
	# Piano strip along the bottom.
	var strip_y := bottom_y() - 58.0 * S
	var kx0 := W * 0.5 - play_w * 0.5
	for i in 14:
		var kx := kx0 + play_w * float(i) / 14.0
		rr(Rect2(kx + 1.5, strip_y, play_w / 14.0 - 3.0, 52.0 * S), Color(0.97, 0.95, 0.91, 0.92), 5.0 * S)
	for i in 13:
		if i % 7 in [2, 6]:
			continue
		var kx := kx0 + play_w * float(i + 1) / 14.0
		rr(Rect2(kx - play_w * 0.016, strip_y, play_w * 0.032, 32.0 * S), Color("#1c1c26"), 4.0 * S)
	# Song progress + title.
	var bar := Rect2(margin(), top_y() + 70.0 * S, W - 2.0 * margin(), 16.0 * S)
	rr(bar, Color(0, 0, 0, 0.45), 8.0 * S)
	rr(Rect2(bar.position, Vector2(bar.size.x * float(_progress_pct()) / 100.0, bar.size.y)), col("accent2"), 8.0 * S)
	text_center("♪ " + _song_name(), Vector2(W * 0.5, top_y() + 112.0 * S), 27.0 * S, Color(1, 1, 1, 0.9), 340.0 * S)
	text_right(str(int(bpm)) + " BPM", Vector2(W - margin(), top_y() + 112.0 * S), 24.0 * S, Color(1, 1, 1, 0.75))
	# Hearts.
	for i in 5:
		_draw_heart(Vector2(margin() + 20.0 * S + float(i) * 40.0 * S, top_y() + 112.0 * S), 17.0 * S, i < lives)
	# Combo + judgement.
	if combo >= 2:
		text_center(str(combo) + " COMBO", Vector2(W * 0.5, H * 0.335), 40.0 * S, Color.WHITE, 420.0 * S)
	if judge_t > 0.0:
		var pop := 1.0 + judge_t * 0.55
		text_center(judge_text, Vector2(W * 0.5, H * 0.405), 54.0 * S * pop, Color(judge_col, clampf(judge_t / 0.35, 0.0, 1.0)), 520.0 * S)
	if song_t < 0.0:
		text_center("Ready...", Vector2(W * 0.5, H * 0.5), 46.0 * S, Color.WHITE, 420.0 * S)
	if state == State.PLAY:
		hud("SCORE  " + str(score), "LV " + str(level) + "  SONG")
	else:
		chip(Rect2(margin(), top_y(), 232.0 * S, 54.0 * S), "SCORE  " + str(score), 26.0)
