extends "res://scripts/framework.gd"
# Domino Chain Builder — place dominoes along the guides, then trigger the chain!

const REACH := 135.0
const DOM_H := 66.0
const DOM_W := 20.0
const DOM_COLORS := [Color("#ff4757"), Color("#ff8a3d"), Color("#ffd60a"), Color("#2ee66b"),
	Color("#38b6ff"), Color("#9b5de5"), Color("#f15bb5"), Color("#12c9a7")]

var segments: Array = [] # [Vector2, Vector2] in 1280x720 design coords
var slots: Array = [] # Vector2 design coords
var dominoes: Array = [] # {slot,pos,tilt,angle,state,fixed,checked}
var supply: int = 10
var par: int = 8
var attempts: int = 3
var phase: String = "edit" # edit / running / failed / won
var mode: String = "place" # place / rotate / erase
var ball_pos: Vector2 = Vector2.ZERO
var ball_home: Vector2 = Vector2.ZERO
var ball_vel: float = 0.0
var ball_rolling: bool = false
var flag_x: float = 0.0
var run_timer: float = 0.0
var fail_timer: float = 0.0
var toppled: int = 0
var hover_slot: int = -1

func config() -> Dictionary:
	return {
		"title": "Domino Chain Builder",
		"tagline": "Place them, lean them, topple the whole chain!",
		"howto": "Tap the dotted guides to place dominoes from your limited supply. A falling domino can knock the next one up to about two guide-spaces away, so you don't need to fill every dot — spacing them out saves dominoes!\n\nUse ROTATE to lean a domino forward for extra reach across gaps and drops, or ERASE to pick one back up. When your chain looks ready, press TRIGGER and watch it topple.\n\nKnock the ball into the flag to win. Beat the par domino count for a bonus. You have three trigger attempts per level — after a failed run you can edit and retry.",
		"seed": 10232, "sfx_base": 440.0,
		"music_notes": [440.0, 523.3, 659.3, 523.3, 587.3, 440.0],
		"palette": {"bg_top": Color("#2a1a3e"), "bg_bottom": Color("#4a2a63"), "accent": Color("#ff4757"), "accent2": Color("#ffd60a"), "panel": Color("#33204d")},
		"over_demo": "The chain stopped short of the ball.",
	}

func _level_segments() -> Array:
	var patterns := [
		[[Vector2(100, 500), Vector2(560, 500)], [Vector2(650, 500), Vector2(1080, 500)]],
		[[Vector2(90, 520), Vector2(430, 520)], [Vector2(430, 520), Vector2(700, 400)], [Vector2(790, 400), Vector2(1090, 400)]],
		[[Vector2(90, 300), Vector2(460, 300)], [Vector2(525, 415), Vector2(860, 415)], [Vector2(940, 530), Vector2(1090, 530)]],
		[[Vector2(90, 540), Vector2(380, 540)], [Vector2(465, 430), Vector2(750, 430)], [Vector2(835, 540), Vector2(1090, 540)]],
		[[Vector2(90, 260), Vector2(415, 260)], [Vector2(495, 380), Vector2(790, 380)], [Vector2(870, 500), Vector2(1090, 500)]],
	]
	return patterns[(level - 1) % patterns.size()]

func game_start() -> void:
	segments = _level_segments()
	slots.clear()
	for seg in segments:
		var a: Vector2 = seg[0]
		var b: Vector2 = seg[1]
		var length := a.distance_to(b)
		var steps := maxi(1, int(round(length / 54.0)))
		for i in steps + 1:
			var p := a.lerp(b, float(i) / float(steps))
			if slots.is_empty() or Vector2(slots[slots.size() - 1]).distance_to(p) > 30.0:
				slots.append(p)
	var last_seg: Array = segments[segments.size() - 1]
	var end_p: Vector2 = last_seg[1]
	ball_home = end_p + Vector2(62, -22)
	ball_pos = ball_home
	flag_x = end_p.x + 140.0
	ball_vel = 0.0
	ball_rolling = false
	par = int(ceil(float(slots.size() - 1) / 2.0)) + 1
	supply = par + maxi(1, 4 - mini(level, 3))
	attempts = 3
	phase = "edit"
	mode = "place"
	run_timer = 0.0
	toppled = 0
	dominoes.clear()
	dominoes.append({"slot": 0, "pos": Vector2(slots[0]), "tilt": 0.0, "angle": 0.0, "state": 0, "fixed": true, "checked": false})
	set_hint("Tap dotted guides to place dominoes, then TRIGGER!")

func _placed_count() -> int:
	var n := 0
	for d in dominoes:
		if not bool(d["fixed"]):
			n += 1
	return n

func _domino_at_slot(slot: int) -> int:
	for i in dominoes.size():
		if int(dominoes[i]["slot"]) == slot:
			return i
	return -1

func _to_design(pos: Vector2) -> Vector2:
	return Vector2(pos.x / W * 1280.0, pos.y / H * 720.0)

func _to_screen(p: Vector2) -> Vector2:
	return Vector2(p.x / 1280.0 * W, p.y / 720.0 * H)

func game_press(pos: Vector2) -> void:
	if phase != "edit":
		return
	var dp := _to_design(pos)
	var best_slot := -1
	var best_dist := 52.0
	for i in slots.size():
		var dist := Vector2(slots[i]).distance_to(dp + Vector2(0, 26))
		if dist < best_dist:
			best_dist = dist
			best_slot = i
	if best_slot < 0:
		return
	var existing := _domino_at_slot(best_slot)
	if mode == "erase":
		if existing >= 0 and not bool(dominoes[existing]["fixed"]):
			dominoes.remove_at(existing)
			play_sfx("pop", 0.8)
		return
	if mode == "rotate":
		if existing >= 0 and not bool(dominoes[existing]["fixed"]):
			var t := float(dominoes[existing]["tilt"])
			dominoes[existing]["tilt"] = 12.0 if t == 0.0 else (-12.0 if t > 0.0 else 0.0)
			play_sfx("click", 1.2)
			set_hint("Leaning " + ("forward: extra reach!" if float(dominoes[existing]["tilt"]) > 0.0 else "back: shorter reach."))
		return
	# place mode
	if existing >= 0:
		# tapping a placed domino nudges its lean
		if not bool(dominoes[existing]["fixed"]):
			var t2 := float(dominoes[existing]["tilt"])
			dominoes[existing]["tilt"] = 0.0 if t2 != 0.0 else 12.0
			play_sfx("click", 1.1)
		return
	if _placed_count() >= supply:
		set_hint("Out of dominoes! Space them wider or erase some.")
		play_sfx("hit", 0.8)
		add_shake(4.0)
		return
	dominoes.append({"slot": best_slot, "pos": Vector2(slots[best_slot]), "tilt": 0.0, "angle": 0.0, "state": 0, "fixed": false, "checked": false})
	play_sfx("pop", 1.0 + _placed_count() * 0.03)
	burst(_to_screen(Vector2(slots[best_slot]) + Vector2(0, -30)), col("accent2"), 6, 130.0)

func trigger_chain() -> void:
	if phase != "edit":
		return
	if _placed_count() < 3:
		set_hint("Place a few more dominoes first!")
		play_sfx("hit", 0.8)
		return
	phase = "running"
	run_timer = 0.0
	toppled = 0
	for d in dominoes:
		d["angle"] = 0.0
		d["state"] = 0
		d["checked"] = false
	ball_pos = ball_home
	ball_vel = 0.0
	ball_rolling = false
	# starter falls first
	for d in dominoes:
		if bool(d["fixed"]):
			d["state"] = 1
	play_sfx("shoot", 0.9)
	set_hint("Chain reaction!")

func _stand_all_up() -> void:
	for d in dominoes:
		d["angle"] = 0.0
		d["state"] = 0
		d["checked"] = false
	ball_pos = ball_home
	ball_vel = 0.0
	ball_rolling = false
	phase = "edit"

func game_update(delta: float) -> void:
	var d := minf(delta, 0.04)
	if phase == "failed":
		fail_timer -= d
		if fail_timer <= 0.0:
			if attempts <= 0:
				finish_game(false, "The chain stopped short three times. Try wider spacing and lean dominoes forward over gaps!")
			else:
				_stand_all_up()
				set_hint("Edit your chain and trigger again — " + str(attempts) + " attempts left.")
		return
	if phase != "running":
		return
	run_timer += d
	var any_falling := false
	for dom in dominoes:
		if int(dom["state"]) == 1:
			any_falling = true
			var speed := 55.0 + float(dom["angle"]) * 2.6
			dom["angle"] = minf(82.0, float(dom["angle"]) + speed * d)
			if float(dom["angle"]) >= 36.0 and not bool(dom["checked"]):
				dom["checked"] = true
				_knock_next(dom)
			if float(dom["angle"]) >= 82.0:
				dom["state"] = 2
				toppled += 1
				add_score(20)
				play_sfx("hit", 1.1 + toppled * 0.04)
				burst(_to_screen(Vector2(dom["pos"]) + Vector2(52, -6)), Color(1, 1, 1, 0.8), 5, 110.0)
	if ball_rolling:
		ball_vel = minf(ball_vel + 320.0 * d, 340.0)
		ball_pos.x += ball_vel * d
		if ball_pos.x >= flag_x:
			phase = "won"
			var used := _placed_count()
			var bonus := 500 + attempts * 100
			if used <= par:
				bonus += 300 + (par - used) * 60
			add_score(bonus)
			burst(_to_screen(ball_pos), col("accent2"), 36, 380.0)
			finish_game(true, "The ball reached the flag! You used " + str(used) + " dominoes (par " + str(par) + "). Bonus +" + str(bonus) + ".")
			return
	elif not any_falling and run_timer > 0.6:
		attempts -= 1
		phase = "failed"
		fail_timer = 1.5
		play_sfx("lose", 1.25)
		add_shake(6.0)
		set_hint("The chain stopped! A gap was too wide.")

func _knock_next(dom: Dictionary) -> void:
	var from: Vector2 = dom["pos"]
	var reach := REACH + float(dom["tilt"]) * 1.6
	var best_i := -1
	var best_dist := reach
	for i in dominoes.size():
		var other: Dictionary = dominoes[i]
		if int(other["state"]) != 0:
			continue
		var p: Vector2 = other["pos"]
		if p.x <= from.x + 8.0:
			continue
		var dist := from.distance_to(p)
		if dist < best_dist:
			best_dist = dist
			best_i = i
	if best_i >= 0:
		dominoes[best_i]["state"] = 1
		return
	# no domino in reach — maybe the ball?
	if not ball_rolling and from.distance_to(ball_home + Vector2(0, 22)) <= reach + 26.0:
		ball_rolling = true
		ball_vel = 130.0
		play_sfx("bounce", 1.2)
		floater(_to_screen(ball_pos) + Vector2(0, -56.0 * S), "BALL AWAY!", col("accent2"))

func game_button(id: String) -> bool:
	match id:
		"mode_place":
			mode = "place"
			play_sfx("click")
			return true
		"mode_rotate":
			mode = "rotate"
			play_sfx("click")
			set_hint("Tap a placed domino to change its lean.")
			return true
		"mode_erase":
			mode = "erase"
			play_sfx("click")
			set_hint("Tap a domino to pick it back up.")
			return true
		"trigger":
			trigger_chain()
			return true
		"clear":
			if phase == "edit":
				var keep: Array = []
				for dom in dominoes:
					if bool(dom["fixed"]):
						keep.append(dom)
				dominoes = keep
				play_sfx("pop", 0.7)
			return true
	return false

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	match k:
		KEY_SPACE, KEY_ENTER:
			trigger_chain()
		KEY_1:
			mode = "place"
		KEY_2:
			mode = "rotate"
		KEY_3:
			mode = "erase"

func setup_demo() -> void:
	score = 640
	# place a working chain on every other slot and start it toppling
	dominoes.clear()
	dominoes.append({"slot": 0, "pos": Vector2(slots[0]), "tilt": 0.0, "angle": 24.0, "state": 1, "fixed": true, "checked": false})
	var i := 2
	while i < slots.size():
		dominoes.append({"slot": i, "pos": Vector2(slots[i]), "tilt": 12.0 if i % 6 == 0 else 0.0, "angle": 0.0, "state": 0, "fixed": false, "checked": false})
		i += 2
	if _domino_at_slot(slots.size() - 1) < 0:
		dominoes.append({"slot": slots.size() - 1, "pos": Vector2(slots[slots.size() - 1]), "tilt": 12.0, "angle": 0.0, "state": 0, "fixed": false, "checked": false})
	phase = "running"
	run_timer = 0.3
	attempts = 3

func _draw_domino(dom: Dictionary, idx: int) -> void:
	var base := _to_screen(Vector2(dom["pos"]))
	var u := W / 1280.0
	var ang := deg_to_rad(float(dom["angle"]) + float(dom["tilt"]))
	var up := Vector2(sin(ang), -cos(ang))
	var side := Vector2(cos(ang), sin(ang))
	var h := DOM_H * u
	var w := DOM_W * u
	var p1 := base - side * w * 0.5
	var p2 := base + side * w * 0.5
	var p3 := p2 + up * h
	var p4 := p1 + up * h
	# shadow
	draw_colored_polygon(PackedVector2Array([p1 + Vector2(4, 3) * u, p2 + Vector2(4, 3) * u, p3 + Vector2(4, 3) * u, p4 + Vector2(4, 3) * u]), Color(0, 0, 0, 0.30))
	var c: Color = Color("#ffd60a") if bool(dom["fixed"]) else DOM_COLORS[idx % DOM_COLORS.size()]
	draw_colored_polygon(PackedVector2Array([p1, p2, p3, p4]), c)
	draw_polyline(PackedVector2Array([p1, p2, p3, p4, p1]), Color(1, 1, 1, 0.85), 2.5 * u)
	# centre line + pips
	var mid := base + up * h * 0.5
	draw_line(mid - side * w * 0.42, mid + side * w * 0.42, Color(1, 1, 1, 0.8), 2.5 * u)
	var pips_top := 1 + (idx % 3)
	var pips_bot := 1 + ((idx + 1) % 3)
	for j in pips_top:
		var pp := base + up * h * (0.68 + 0.11 * float(j - 1))
		draw_circle(pp, 3.6 * u, Color.WHITE)
	for j in pips_bot:
		var pp2 := base + up * h * (0.20 + 0.11 * float(j - 1))
		draw_circle(pp2, 3.6 * u, Color.WHITE)
	if float(dom["tilt"]) != 0.0 and phase == "edit":
		var dir_sign := 1.0 if float(dom["tilt"]) > 0.0 else -1.0
		text_center("›" if dir_sign > 0.0 else "‹", base + Vector2(dir_sign * 26.0 * u, -h - 14.0 * u), 30.0 * S, col("accent2"), 40.0 * S)

func game_draw() -> void:
	var u := W / 1280.0
	# workshop backdrop: shelves with spare dominoes and jars
	for shelf_y in [168.0, 636.0]:
		var sy: float = float(shelf_y) / 720.0 * H
		rr(Rect2(30.0 * u, sy, W - 60.0 * u, 12.0 * u), Color("#5d3a17"), 5.0 * u)
		var deco_rng := RandomNumberGenerator.new()
		deco_rng.seed = 777 + int(shelf_y)
		for i in 16:
			var dx := (70.0 + i * 74.0 + deco_rng.randf_range(-8.0, 8.0)) * u
			var dc: Color = DOM_COLORS[i % DOM_COLORS.size()]
			rr(Rect2(dx, sy - 34.0 * u, 15.0 * u, 34.0 * u), Color(dc, 0.55), 4.0 * u)
	hud("SCORE  " + str(score), "LEVEL " + str(level))
	# status chips
	var left := supply - _placed_count()
	chip(Rect2(margin(), top_y() + 66.0 * S, 300.0 * S, 48.0 * S), "DOMINOES LEFT  " + str(left) + "   PAR " + str(par), 23.0)
	chip(Rect2(W - margin() - 300.0 * S, top_y() + 66.0 * S, 300.0 * S, 48.0 * S), "ATTEMPTS  " + "●".repeat(maxi(attempts, 0)) + "○".repeat(maxi(3 - attempts, 0)), 23.0)
	# platforms
	for seg in segments:
		var a := _to_screen(Vector2(seg[0]))
		var b := _to_screen(Vector2(seg[1]))
		# supports
		for t in [0.06, 0.5, 0.94]:
			var sp := a.lerp(b, t)
			draw_line(sp + Vector2(0, 8.0 * u), sp + Vector2(-16.0 * u, 92.0 * u), Color("#4a2c14"), 10.0 * u)
			draw_line(sp + Vector2(0, 8.0 * u), sp + Vector2(16.0 * u, 92.0 * u), Color("#4a2c14"), 10.0 * u)
		draw_line(a + Vector2(-26.0 * u, 7.0 * u), b + Vector2(26.0 * u, 7.0 * u), Color("#6e4520"), 17.0 * u)
		draw_line(a + Vector2(-26.0 * u, 0), b + Vector2(26.0 * u, 0), Color("#a9743f"), 13.0 * u)
		draw_line(a + Vector2(-26.0 * u, -5.0 * u), b + Vector2(26.0 * u, -5.0 * u), Color("#c98d54"), 4.0 * u)
	# dotted guides
	if phase == "edit":
		for i in slots.size():
			if _domino_at_slot(i) >= 0:
				continue
			var p := _to_screen(Vector2(slots[i]))
			var pulse := 0.55 + 0.3 * sin(time * 3.4 + float(i) * 0.7)
			draw_arc(p + Vector2(0, -DOM_H * 0.5 * u), 15.0 * u, 0, TAU, 20, Color(1, 1, 1, pulse), 2.5 * u)
			draw_circle(p, 4.0 * u, Color(1, 1, 1, pulse))
	# flag + ball
	var flag_base := _to_screen(Vector2(flag_x, ball_home.y + 22.0))
	draw_line(flag_base, flag_base + Vector2(0, -96.0 * u), Color("#e8eef2"), 5.0 * u)
	var wave := sin(time * 6.0) * 5.0 * u
	draw_colored_polygon(PackedVector2Array([
		flag_base + Vector2(0, -96.0 * u), flag_base + Vector2(52.0 * u, -82.0 * u + wave),
		flag_base + Vector2(0, -66.0 * u)]), col("accent"))
	text_center("★", flag_base + Vector2(17.0 * u, -81.0 * u), 22.0 * S, Color.WHITE, 40.0 * S)
	var bp := _to_screen(ball_pos)
	draw_circle(bp + Vector2(3, 20) * u, 17.0 * u, Color(0, 0, 0, 0.30))
	draw_circle(bp, 22.0 * u, Color("#f15bb5"))
	draw_arc(bp, 22.0 * u, 0, TAU, 28, Color.WHITE, 3.0 * u)
	var roll_a := ball_pos.x * 0.045
	for i in 3:
		var a := roll_a + i * TAU / 3.0
		draw_line(bp, bp + Vector2(cos(a), sin(a)) * 20.0 * u, Color.WHITE, 4.0 * u)
	draw_circle(bp + Vector2(-7, -8) * u, 6.0 * u, Color(1, 1, 1, 0.85))
	# dominoes (starter label)
	for i in dominoes.size():
		_draw_domino(dominoes[i], i)
	if phase == "edit" and not dominoes.is_empty():
		var sp2 := _to_screen(Vector2(dominoes[0]["pos"]))
		text_center("START", sp2 + Vector2(0, -DOM_H * u - 24.0 * u), 21.0 * S, col("accent2"), 110.0 * S)
		text_center("▼", sp2 + Vector2(0, -DOM_H * u - 2.0 * u), 20.0 * S, col("accent2"), 40.0 * S)
	# controls
	if state == State.PLAY:
		var by := bottom_y() - 86.0 * S
		var modes := [["mode_place", "✋ PLACE"], ["mode_rotate", "↻ LEAN"], ["mode_erase", "⌫ ERASE"]]
		for i in 3:
			var active := mode == str(modes[i][0]).trim_prefix("mode_")
			add_button(str(modes[i][0]), Rect2(margin() + i * 196.0 * S, by, 182.0 * S, 72.0 * S), str(modes[i][1]),
				col("accent") if active else Color(1, 1, 1, 0.18), Color.WHITE, 27.0)
		add_button("clear", Rect2(margin() + 3 * 196.0 * S, by, 150.0 * S, 72.0 * S), "CLEAR", Color(1, 1, 1, 0.18), Color.WHITE, 27.0)
		var trig_col := Color("#2ee66b") if phase == "edit" else Color(1, 1, 1, 0.16)
		add_button("trigger", Rect2(W - margin() - 272.0 * S, by, 272.0 * S, 72.0 * S), "▶ TRIGGER!", trig_col, Color.WHITE, 34.0)

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#33204d"))
	# shelf
	rr(Rect2(c + Vector2(-1.05, 0.62) * r, Vector2(2.1, 0.13) * r), Color("#a9743f"), r * 0.05)
	var angles := [72.0, 48.0, 22.0, 0.0, 0.0]
	for i in 5:
		var base := c + Vector2(-0.78 + i * 0.39, 0.62) * r
		var ang := deg_to_rad(angles[i])
		var up := Vector2(sin(ang), -cos(ang))
		var side := Vector2(cos(ang), sin(ang))
		var h := r * 1.05
		var w := r * 0.30
		var p1 := base - side * w * 0.5
		var p2 := base + side * w * 0.5
		draw_colored_polygon(PackedVector2Array([p1, p2, p2 + up * h, p1 + up * h]), DOM_COLORS[i])
		draw_polyline(PackedVector2Array([p1, p2, p2 + up * h, p1 + up * h, p1]), Color.WHITE, r * 0.035)
		draw_circle(base + up * h * 0.72, r * 0.055, Color.WHITE)
		draw_circle(base + up * h * 0.28, r * 0.055, Color.WHITE)
	# ball + flag
	draw_circle(c + Vector2(0.92, 0.40) * r, r * 0.21, Color("#f15bb5"))
	draw_arc(c + Vector2(0.92, 0.40) * r, r * 0.21, 0, TAU, 24, Color.WHITE, r * 0.04)
	draw_line(c + Vector2(1.08, 0.62) * r, c + Vector2(1.08, -0.35) * r, Color.WHITE, r * 0.05)
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(1.08, -0.35) * r, c + Vector2(0.68, -0.22) * r, c + Vector2(1.08, -0.08) * r]), col("accent"))
