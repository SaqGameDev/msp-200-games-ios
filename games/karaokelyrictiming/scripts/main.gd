extends "res://scripts/framework.gd"
# Karaoke Lyric Timing — original songs; tap each word exactly as the
# bouncing ball lands on it and the highlight sweeps through the line.

const SCALE := [0, 2, 4, 5, 7, 9, 11, 12] # C major semitones
const SONGS := [
	{"title": "Sunshine Parade", "lines": [
		{"s": "VERSE", "w": "Wake up little sunshine stretch and smile", "n": [2, 4, 5, 4, 2, 1, 2]},
		{"s": "VERSE", "w": "Birds are singing softly come outside and play", "n": [4, 4, 5, 4, 2, 2, 1, 2]},
		{"s": "VERSE", "w": "Put your shoes on quickly grab your hat today", "n": [2, 2, 4, 4, 5, 4, 2, 1, 2]},
		{"s": "VERSE", "w": "The whole wide world is waiting hip hooray", "n": [1, 2, 4, 5, 4, 2, 4, 7]},
		{"s": "CHORUS", "w": "Clap your hands and sing along now", "n": [7, 5, 4, 5, 7, 5, 4]},
		{"s": "CHORUS", "w": "Happy hearts are beating strong now", "n": [5, 4, 2, 4, 5, 4]},
		{"s": "CHORUS", "w": "Dance around the garden all day long", "n": [7, 5, 4, 5, 4, 2, 4]},
		{"s": "CHORUS", "w": "This is where we all belong", "n": [4, 2, 1, 2, 1, 0]},
	]},
	{"title": "Rocket to the Moon", "lines": [
		{"s": "VERSE", "w": "Count down from ten and hold on tight", "n": [0, 1, 2, 4, 4, 2, 1, 2]},
		{"s": "VERSE", "w": "Our cardboard rocket is ready for flight", "n": [2, 4, 5, 4, 2, 4, 7]},
		{"s": "VERSE", "w": "Stars are winking in the velvet blue", "n": [5, 4, 5, 4, 2, 1, 2]},
		{"s": "VERSE", "w": "The moon is smiling just for you", "n": [4, 5, 4, 2, 1, 2, 4]},
		{"s": "CHORUS", "w": "Zoom zoom zoom to the moon", "n": [7, 7, 7, 5, 4, 5]},
		{"s": "CHORUS", "w": "We will be there very soon", "n": [5, 4, 2, 4, 2, 1]},
		{"s": "CHORUS", "w": "Wave at the stars as we fly by", "n": [4, 5, 7, 5, 4, 2, 4, 5]},
		{"s": "CHORUS", "w": "Dancing comets in the sky", "n": [5, 4, 2, 1, 0]},
	]},
	{"title": "Puddle Parade", "lines": [
		{"s": "VERSE", "w": "Pitter patter raindrops on the window pane", "n": [4, 2, 4, 2, 1, 2, 4]},
		{"s": "VERSE", "w": "Yellow boots are splashing down the lane", "n": [4, 5, 4, 2, 2, 1, 2]},
		{"s": "VERSE", "w": "Every little puddle is a tiny sea", "n": [2, 4, 5, 4, 2, 4, 5]},
		{"s": "VERSE", "w": "Come and jump along with me", "n": [5, 4, 2, 4, 2, 1]},
		{"s": "CHORUS", "w": "Splash splash puddle parade today", "n": [7, 7, 5, 4, 5]},
		{"s": "CHORUS", "w": "We are marching on unafraid", "n": [5, 4, 2, 4, 5]},
		{"s": "CHORUS", "w": "Rainbow colours shining so bright", "n": [7, 5, 4, 5, 7]},
		{"s": "CHORUS", "w": "Everything will be all right", "n": [4, 2, 1, 2, 0]},
	]},
]

var song: Dictionary = {}
var lines: Array = [] # {s, w, n} sequence actually performed
var words: Array = [] # {word, t, dur, line, freq, state: 0 pending 1 perfect 2 good 3 missed}
var song_t: float = 0.0
var bpm: float = 100.0
var tone_idx: int = 0
var combo: int = 0
var best_combo: int = 0
var perfects: int = 0
var goods: int = 0
var misses: int = 0
var judge_text: String = ""
var judge_col: Color = Color.WHITE
var judge_t: float = 0.0
var tap_pulse: float = 0.0
var finished: bool = false
var tone_cache: Dictionary = {}

func config() -> Dictionary:
	return {
		"title": "Karaoke Lyric Timing",
		"tagline": "Tap every word right as it lights up!",
		"howto": "Three cheerful original songs with verse and chorus. The lyrics light up word by word while a bouncing ball hops along the line and the melody plays.\n\nTap anywhere (or press Space) exactly as each word highlights. PERFECT taps score most and build your combo, GOOD taps still count, and words you let slip past are missed.\n\nFinish the song for your accuracy grade from D up to S. Higher levels sing faster, squeeze short words into half-beats, and even repeat the chorus!",
		"seed": 14060, "sfx_base": 587.3,
		"music_notes": [587.3, 659.3, 784.0, 880.0, 784.0, 659.3],
		"palette": {"bg_top": Color("#2a0a3d"), "bg_bottom": Color("#4a145e"), "accent": Color("#ff8ac2"), "accent2": Color("#ffd60a"), "panel": Color("#38104f")},
		"over_demo": "The words ran away from you — tap right as each one lights up!",
	}

func play_note(freq: float, vol_db: float = -4.0) -> void:
	if not sound_on:
		return
	var key := str(int(freq))
	if not tone_cache.has(key):
		tone_cache[key] = _tone(freq, freq * 0.998, 0.5, "triangle", 0.55)
	for p in sfx_players:
		if not p.playing:
			p.stream = tone_cache[key]
			p.pitch_scale = 1.0
			p.volume_db = vol_db
			p.play()
			return

func game_start() -> void:
	song = SONGS[(level - 1) % SONGS.size()]
	lines = (song["lines"] as Array).duplicate()
	if level >= 4:
		# Encore: repeat the chorus.
		for ln in song["lines"]:
			if str(ln["s"]) == "CHORUS":
				lines.append(ln)
	bpm = minf(96.0 + float(level - 1) * 7.0, 142.0)
	combo = 0
	best_combo = 0
	perfects = 0
	goods = 0
	misses = 0
	tone_idx = 0
	finished = false
	judge_text = ""
	judge_t = 0.0
	tap_pulse = 0.0
	_build_schedule()
	song_t = -2.0 * 60.0 / bpm
	set_hint("Tap each word as it lights up!")

func _build_schedule() -> void:
	words.clear()
	var beat := 60.0 / bpm
	var t := 0.0
	for li in lines.size():
		var ln: Dictionary = lines[li]
		var ws: PackedStringArray = str(ln["w"]).split(" ")
		var ns: Array = ln["n"]
		for wi in ws.size():
			var dur_beats := 1.0
			if level >= 3 and ws[wi].length() <= 3:
				dur_beats = 0.5 # short words squeeze into half-beats
			var semi: int = SCALE[int(ns[wi % ns.size()])]
			var freq := 261.63 * pow(2.0, float(semi) / 12.0)
			words.append({"word": ws[wi], "t": t, "dur": dur_beats * beat,
				"line": li, "freq": freq, "state": 0})
			t += dur_beats * beat
		t += 2.0 * beat # breathing gap between lines

func cur_line() -> int:
	# Line of the next unjudged / currently sounding word.
	for w in words:
		if song_t < float(w["t"]) + float(w["dur"]) + 0.3:
			return int(w["line"])
	return maxi(0, lines.size() - 1)

func accuracy() -> int:
	var total := maxi(1, perfects + goods + misses)
	return int(round(100.0 * (float(perfects) + 0.6 * float(goods)) / float(total)))

func _show_judge(t: String, c: Color) -> void:
	judge_text = t
	judge_col = c
	judge_t = 0.6

func game_update(delta: float) -> void:
	judge_t = maxf(0.0, judge_t - delta)
	tap_pulse = maxf(0.0, tap_pulse - delta * 3.5)
	if finished:
		return
	song_t += delta
	# Melody tones sound as each word's moment arrives.
	while tone_idx < words.size() and song_t >= float(words[tone_idx]["t"]):
		play_note(float(words[tone_idx]["freq"]))
		# Soft root note at the start of each line.
		if tone_idx == 0 or int(words[tone_idx]["line"]) != int(words[tone_idx - 1]["line"]):
			play_note(130.8, -12.0)
		tone_idx += 1
	for w in words:
		if int(w["state"]) == 0 and song_t > float(w["t"]) + 0.30:
			w["state"] = 3
			misses += 1
			combo = 0
			_show_judge("MISS", Color("#ff6b6b"))
			play_sfx("click", 0.6)
	if not words.is_empty() and song_t > float(words[words.size() - 1]["t"]) + 1.3:
		finished = true
		var acc := accuracy()
		var grade := "D"
		if acc >= 90:
			grade = "S"
		elif acc >= 80:
			grade = "A"
		elif acc >= 65:
			grade = "B"
		elif acc >= 50:
			grade = "C"
		add_score(acc * 6 + best_combo * 8)
		var msg := "Grade " + grade + " — " + str(acc) + "% accuracy on \"" + str(song["title"]) + "\" (" + str(perfects) + " perfect, " + str(goods) + " good, " + str(misses) + " missed), best combo x" + str(best_combo) + "."
		if acc >= 55:
			finish_game(true, msg + " The crowd sings along! Next level is faster.")
		else:
			finish_game(false, msg + " Tap right as each word lights up to raise your grade.")

func tap_word() -> void:
	if finished or state != State.PLAY:
		return
	tap_pulse = 1.0
	var best_w: Dictionary = {}
	var best_dt := 999.0
	for w in words:
		if int(w["state"]) == 0:
			var dt := absf(song_t - float(w["t"]))
			if dt < best_dt:
				best_dt = dt
				best_w = w
	if best_w.is_empty() or best_dt > 0.30:
		if combo >= 5:
			_show_judge("OFF BEAT", Color(1, 1, 1, 0.85))
		combo = 0
		play_sfx("click", 0.75)
		return
	combo += 1
	best_combo = maxi(best_combo, combo)
	if best_dt <= 0.13:
		best_w["state"] = 1
		perfects += 1
		add_score(100 + mini(combo, 30) * 2)
		_show_judge("PERFECT", col("accent2"))
	else:
		best_w["state"] = 2
		goods += 1
		add_score(50 + mini(combo, 30))
		_show_judge("GOOD", Color("#7fe7dc"))
	play_sfx("pop", 1.15)
	if combo > 0 and combo % 16 == 0:
		floater(Vector2(W * 0.5, H * 0.62), str(combo) + " COMBO!", col("accent2"))
		play_sfx("coin", 1.2)

func game_press(_pos: Vector2) -> void:
	tap_word()

func game_key(k: int, pressed: bool) -> void:
	if pressed and k == KEY_SPACE:
		tap_word()

func setup_demo() -> void:
	score = 3240
	combo = 14
	best_combo = 19
	# Land mid-chorus: first word of line 5 just lit up.
	var target_i := 0
	for i in words.size():
		if int(words[i]["line"]) == 5:
			target_i = i
			break
	song_t = float(words[target_i]["t"]) - 1.0
	tone_idx = target_i
	perfects = 0
	goods = 0
	misses = 0
	for i in words.size():
		if i < target_i:
			if i % 9 == 4:
				words[i]["state"] = 2
				goods += 1
			else:
				words[i]["state"] = 1
				perfects += 1
		else:
			words[i]["state"] = 0
	_show_judge("PERFECT", col("accent2"))
	judge_t = 1.4
	tap_pulse = 0.7

# ---------- drawing ----------
func panel_rect() -> Rect2:
	return Rect2(margin(), H * 0.245, W - 2.0 * margin(), H * 0.325)

func _layout_line(line_idx: int) -> Array:
	# Returns [{wi, center, w}] for words of the line, wrapped & centred.
	var pr := panel_rect()
	var font_size := 43.0 * S
	var max_w := pr.size.x - 64.0 * S
	var space_w := 16.0 * S
	var rows: Array = []
	var row: Array = []
	var row_w := 0.0
	for wi in words.size():
		if int(words[wi]["line"]) != line_idx:
			continue
		var ww := font.get_string_size(str(words[wi]["word"]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(font_size)).x
		var add := ww if row.is_empty() else ww + space_w
		if row_w + add > max_w and not row.is_empty():
			rows.append({"items": row, "w": row_w})
			row = []
			row_w = 0.0
			add = ww
		row.append({"wi": wi, "w": ww})
		row_w += add
	if not row.is_empty():
		rows.append({"items": row, "w": row_w})
	var out: Array = []
	var row_h := 72.0 * S
	var y0 := pr.get_center().y - row_h * float(rows.size() - 1) * 0.5
	for ri in rows.size():
		var items: Array = rows[ri]["items"]
		var x := W * 0.5 - float(rows[ri]["w"]) * 0.5
		for it in items:
			var ww := float(it["w"])
			out.append({"wi": int(it["wi"]), "center": Vector2(x + ww * 0.5, y0 + row_h * float(ri)), "w": ww})
			x += ww + space_w
	return out

func _draw_mic(c: Vector2, sc: float) -> void:
	# Microphone on a stand.
	draw_line(c + Vector2(0, 30.0 * sc), c + Vector2(0, 190.0 * sc), Color("#8d93a3"), 9.0 * sc)
	draw_line(c + Vector2(-52.0 * sc, 196.0 * sc), c + Vector2(52.0 * sc, 196.0 * sc), Color("#8d93a3"), 10.0 * sc)
	var head := c + Vector2(0, -52.0 * sc)
	draw_circle(head, 62.0 * sc, Color("#2b2b3a"))
	draw_arc(head, 62.0 * sc, 0, TAU, 40, col("accent2"), 6.0 * sc)
	for i in 5:
		var yy := head.y + (float(i) - 2.0) * 21.0 * sc
		var half := sqrt(maxf(0.0, pow(58.0 * sc, 2.0) - pow(yy - head.y, 2.0)))
		draw_line(Vector2(head.x - half, yy), Vector2(head.x + half, yy), Color(1, 1, 1, 0.35), 4.0 * sc)
	for i in 3:
		var xx := head.x + (float(i) - 1.0) * 30.0 * sc
		var half2 := sqrt(maxf(0.0, pow(58.0 * sc, 2.0) - pow(xx - head.x, 2.0)))
		draw_line(Vector2(xx, head.y - half2), Vector2(xx, head.y + half2), Color(1, 1, 1, 0.22), 4.0 * sc)
	rr(Rect2(c.x - 17.0 * sc, c.y - 6.0 * sc, 34.0 * sc, 58.0 * sc), col("accent"), 12.0 * sc)

func draw_emblem(c: Vector2, r: float) -> void:
	_draw_mic(c + Vector2(-r * 0.28, -r * 0.30), r / 150.0)
	# Music notes + star.
	for spec in [[0.52, -0.72, "#ffd60a"], [0.86, -0.28, "#38b6ff"], [0.40, 0.06, "#ff8ac2"]]:
		var np := c + Vector2(float(spec[0]) * r, float(spec[1]) * r)
		var ncol := Color(str(spec[2]))
		draw_circle(np, r * 0.13, ncol)
		draw_line(np + Vector2(r * 0.11, 0), np + Vector2(r * 0.11, -r * 0.42), ncol, r * 0.055)
		draw_colored_polygon(PackedVector2Array([
			np + Vector2(r * 0.11, -r * 0.42), np + Vector2(r * 0.34, -r * 0.30),
			np + Vector2(r * 0.11, -r * 0.16)]), ncol)
	var sp := c + Vector2(r * 0.72, r * 0.62)
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI * 0.5 + float(i) * PI / 5.0
		var rad := r * 0.30 if i % 2 == 0 else r * 0.135
		pts.append(sp + Vector2(cos(a), sin(a)) * rad)
	draw_colored_polygon(pts, Color("#ffd60a"))

func game_draw() -> void:
	# Stage curtains.
	for side in [0.0, 1.0]:
		var x0 := 0.0 if side == 0.0 else W - 54.0 * S
		for i in 4:
			var fx := x0 + float(i) * 14.0 * S
			rr(Rect2(fx, 0, 15.0 * S, H * 0.72), Color("#7a1030") if i % 2 == 0 else Color("#5e0c26"), 7.0 * S)
	rr(Rect2(0, 0, W, 34.0 * S), Color("#7a1030"), 0)
	for i in 9:
		draw_circle(Vector2(W * (float(i) + 0.5) / 9.0, 34.0 * S), 26.0 * S, Color("#7a1030"))
	# Spotlight cone.
	draw_colored_polygon(PackedVector2Array([
		Vector2(W * 0.5 - 60.0 * S, 30.0 * S), Vector2(W * 0.5 + 60.0 * S, 30.0 * S),
		Vector2(W * 0.5 + W * 0.34, H * 0.66), Vector2(W * 0.5 - W * 0.34, H * 0.66)]),
		Color(1, 0.95, 0.75, 0.10))
	# Song title / section / progress.
	var li := cur_line()
	text_center("♪ " + str(song["title"]) + " ♪", Vector2(W * 0.5, top_y() + 92.0 * S), 34.0 * S, Color.WHITE, W - 140.0 * S)
	var section := str(lines[li]["s"]) if li < lines.size() else ""
	var sec_col := col("accent2") if section == "CHORUS" else Color("#7fe7dc")
	chip(Rect2(W * 0.5 - 110.0 * S, top_y() + 118.0 * S, 220.0 * S, 48.0 * S), section, 25.0)
	var bar := Rect2(margin() + 40.0 * S, top_y() + 182.0 * S, W - 2.0 * margin() - 80.0 * S, 14.0 * S)
	rr(bar, Color(0, 0, 0, 0.45), 7.0 * S)
	var total_t := float(words[words.size() - 1]["t"]) if not words.is_empty() else 1.0
	rr(Rect2(bar.position, Vector2(bar.size.x * clampf(song_t / total_t, 0.0, 1.0), bar.size.y)), sec_col, 7.0 * S)
	# Previous line (faded).
	if li > 0:
		text_center(str(lines[li - 1]["w"]), Vector2(W * 0.5, panel_rect().position.y - 26.0 * S), 25.0 * S,
			Color(1, 1, 1, 0.38), W - 130.0 * S)
	# Lyric panel + words.
	var pr := panel_rect()
	panel(pr)
	var layout := _layout_line(li)
	var ball_pos := Vector2.ZERO
	var have_ball := false
	for item in layout:
		var wi := int(item["wi"])
		var w: Dictionary = words[wi]
		var center: Vector2 = item["center"]
		var ww := float(item["w"])
		var st := int(w["state"])
		var is_cur := song_t >= float(w["t"]) - 0.05 and song_t < float(w["t"]) + float(w["dur"])
		var is_next := st == 0 and song_t < float(w["t"]) and not have_ball
		if is_cur or is_next:
			# Bouncing ball hops toward this word.
			var frac := clampf((song_t - (float(w["t"]) - float(w["dur"]))) / float(w["dur"]), 0.0, 1.0)
			if is_cur:
				frac = clampf((song_t - float(w["t"])) / float(w["dur"]), 0.0, 1.0)
			var bounce := sin(frac * PI) * 34.0 * S
			ball_pos = Vector2(center.x, center.y - 58.0 * S - bounce + frac * 16.0 * S)
			have_ball = true
		if is_cur:
			var chip_r := Rect2(center - Vector2(ww * 0.5 + 13.0 * S, 34.0 * S), Vector2(ww + 26.0 * S, 68.0 * S))
			rr(chip_r, Color(col("accent"), 0.92), 18.0 * S, Color(1, 1, 1, 0.8), 2)
			# Sweep underline showing word progress.
			var pfrac := clampf((song_t - float(w["t"])) / float(w["dur"]), 0.0, 1.0)
			rr(Rect2(chip_r.position.x + 8.0 * S, chip_r.position.y + chip_r.size.y - 11.0 * S,
				(chip_r.size.x - 16.0 * S) * pfrac, 6.0 * S), col("accent2"), 3.0 * S)
		var wcol := Color.WHITE
		if st == 1:
			wcol = col("accent2")
		elif st == 2:
			wcol = Color("#7fe7dc")
		elif st == 3:
			wcol = Color(1, 0.45, 0.45, 0.75)
		elif song_t >= float(w["t"]):
			wcol = Color(1, 1, 1, 0.55)
		text_center(str(w["word"]), center, 43.0 * S, wcol, ww + 30.0 * S)
	if have_ball and state == State.PLAY:
		draw_circle(ball_pos + Vector2(0, 5.0 * S), 15.0 * S, Color(0, 0, 0, 0.3))
		draw_circle(ball_pos, 15.0 * S, col("accent2"))
		draw_circle(ball_pos + Vector2(-5, -5) * S, 5.0 * S, Color(1, 1, 1, 0.9))
	# Next line preview.
	if li + 1 < lines.size():
		text_center(str(lines[li + 1]["w"]), Vector2(W * 0.5, pr.position.y + pr.size.y + 38.0 * S), 27.0 * S,
			Color(1, 1, 1, 0.62), W - 130.0 * S)
	# Combo / accuracy / judgement.
	if combo >= 2:
		text_center(str(combo) + " COMBO", Vector2(W * 0.5, H * 0.655), 38.0 * S, Color.WHITE, 420.0 * S)
	text_center("ACCURACY " + str(accuracy()) + "%", Vector2(W * 0.5, H * 0.700), 26.0 * S, Color(1, 1, 1, 0.85), 420.0 * S)
	if judge_t > 0.0:
		var pop := 1.0 + judge_t * 0.5
		text_center(judge_text, Vector2(W * 0.5, H * 0.755), 52.0 * S * pop,
			Color(judge_col, clampf(judge_t / 0.35, 0.0, 1.0)), 520.0 * S)
	if song_t < 0.0:
		text_center("Ready to sing...", Vector2(W * 0.5, H * 0.755), 40.0 * S, Color.WHITE, 520.0 * S)
	# Mic + tap target.
	_draw_mic(Vector2(W * 0.17, H * 0.80), 0.88 * S)
	var tap_c := Vector2(W * 0.58, H * 0.885)
	var pulse := 1.0 + 0.06 * sin(time * 5.0) + tap_pulse * 0.18
	draw_circle(tap_c, 86.0 * S * pulse, Color(col("accent"), 0.20 + tap_pulse * 0.3))
	draw_arc(tap_c, 72.0 * S * pulse, 0, TAU, 44, col("accent"), 6.0 * S)
	draw_circle(tap_c, 58.0 * S, Color(col("accent"), 0.9))
	text_center("TAP!", tap_c, 36.0 * S, Color.WHITE, 150.0 * S)
	text_center("on every word", tap_c + Vector2(0, 104.0 * S), 24.0 * S, Color(1, 1, 1, 0.8), 300.0 * S)
	if state == State.PLAY:
		hud("SCORE  " + str(score), "LV " + str(level) + "  SONG")
	else:
		chip(Rect2(margin(), top_y(), 232.0 * S, 54.0 * S), "SCORE  " + str(score), 26.0)
