extends "res://scripts/framework.gd"
# Disc Golf Park — drag-back throws, wind, fade, trees and chain baskets.

var hole_num: int = 1
var hole_throws: int = 0
var total_throws: int = 0
var target_total: int = 13
var hole_scores: Array = []
var phase: String = "aim" # aim, fly, hole_done
var phase_t: float = 0.0
var disc_pos: Vector2 = Vector2.ZERO
var disc_vel: Vector2 = Vector2.ZERO
var lie_pos: Vector2 = Vector2.ZERO
var disc_spin: float = 0.0
var chain_cool: float = 0.0
var wind: Vector2 = Vector2.ZERO # acceleration px/s^2
var press_pos: Vector2 = Vector2.ZERO
var drag_pos: Vector2 = Vector2.ZERO
var dragging: bool = false
var msg: String = ""
var msg_t: float = 0.0
var tree_shake: Dictionary = {}

func config() -> Dictionary:
	return {
		"title": "Disc Golf Park",
		"tagline": "Ride the wind. Rattle the chains!",
		"howto": "Drag back from anywhere and release to throw — longer drag, more power. The dotted line previews your flight, including wind drift and the disc's natural fade as it slows down.\n\nTrees block and drop your disc, the pond costs a penalty throw, and flying out of the park does too. The basket's chains catch a gentle disc but a hot throw blows straight through, so feather your putts!\n\nThree holes per round, each with its own par. Finish at or under the target throw count to win. The wind blows stronger every level — check the wind arrow before every throw!",
		"seed": 11040, "sfx_base": 523.3,
		"music_notes": [523.3, 587.3, 659.3, 783.99, 659.3, 587.3],
		"palette": {"bg_top": Color("#7ec8f7"), "bg_bottom": Color("#2e9e5f"), "accent": Color("#ff7b1c"), "accent2": Color("#ffd60a"), "panel": Color("#1d5c3f")},
		"over_demo": "The wind won this round — read it and rip it again!",
	}

func play_rect() -> Rect2:
	return Rect2(margin(), top_y() + 104.0 * S, W - 2.0 * margin(), bottom_y() - top_y() - 196.0 * S)

func rel(fx: float, fy: float) -> Vector2:
	var r := play_rect()
	return r.position + Vector2(fx * r.size.x, fy * r.size.y)

func hole_data() -> Dictionary:
	var flip := 1.0 if level % 2 == 1 else -1.0
	match hole_num:
		1:
			return {"par": 3, "tee": Vector2(0.07, 0.55), "basket": Vector2(0.89, 0.42),
				"trees": [[0.34, 0.30, 44.0], [0.52, 0.68, 50.0], [0.68, 0.28, 40.0], [0.80, 0.66, 46.0]],
				"pond": Vector2(-1, -1), "flip": flip}
		2:
			return {"par": 3, "tee": Vector2(0.07, 0.80), "basket": Vector2(0.87, 0.20),
				"trees": [[0.30, 0.55, 42.0], [0.62, 0.62, 52.0], [0.72, 0.30, 40.0], [0.45, 0.18, 38.0]],
				"pond": Vector2(0.50, 0.42), "flip": flip}
		_:
			return {"par": 4, "tee": Vector2(0.06, 0.26), "basket": Vector2(0.90, 0.74),
				"trees": [[0.28, 0.52, 48.0], [0.44, 0.24, 42.0], [0.55, 0.58, 54.0], [0.70, 0.34, 44.0], [0.78, 0.82, 40.0], [0.36, 0.82, 40.0]],
				"pond": Vector2(0.66, 0.78), "flip": flip}

func tee_pos() -> Vector2:
	var d := hole_data()
	var t: Vector2 = d["tee"]
	return rel(t.x, 0.5 + (t.y - 0.5) * float(d["flip"]))

func basket_pos() -> Vector2:
	var d := hole_data()
	var b: Vector2 = d["basket"]
	return rel(b.x, 0.5 + (b.y - 0.5) * float(d["flip"]))

func par_total() -> int:
	return 10

func game_start() -> void:
	hole_num = 1
	total_throws = 0
	hole_scores.clear()
	target_total = par_total() + maxi(1, 4 - level)
	_start_hole()
	set_hint("Drag back and release to throw!")

func _start_hole() -> void:
	hole_throws = 0
	phase = "aim"
	phase_t = 0.0
	disc_pos = tee_pos()
	lie_pos = disc_pos
	disc_vel = Vector2.ZERO
	dragging = false
	tree_shake.clear()
	var ang := rng.randf_range(0.0, TAU)
	var strength := minf(34.0 + level * 26.0, 200.0) * S
	wind = Vector2(cos(ang), sin(ang)) * strength
	var d := hole_data()
	set_hint("Hole " + str(hole_num) + " — par " + str(int(d["par"])) + ". Check the wind!")

func game_press(pos: Vector2) -> void:
	if phase != "aim":
		return
	dragging = true
	press_pos = pos
	drag_pos = pos

func game_drag(pos: Vector2, _relative: Vector2) -> void:
	if dragging and phase == "aim":
		drag_pos = pos

func _throw_velocity() -> Vector2:
	var vel := (press_pos - drag_pos) * 3.6
	if vel.length() > 1020.0 * S:
		vel = vel.normalized() * 1020.0 * S
	return vel

func game_release(_pos: Vector2) -> void:
	if not dragging or phase != "aim":
		dragging = false
		return
	dragging = false
	var vel := _throw_velocity()
	if vel.length() < 150.0 * S:
		set_hint("Drag back further for more power!")
		return
	_throw(vel)

func game_key(k: int, pressed: bool) -> void:
	if not pressed or phase != "aim":
		return
	var dir := (basket_pos() - disc_pos).normalized()
	if k == KEY_SPACE or k == KEY_ENTER:
		_throw(dir * 760.0 * S)
	elif k == KEY_LEFT or k == KEY_A:
		_throw(dir.rotated(-0.16) * 700.0 * S)
	elif k == KEY_RIGHT or k == KEY_D:
		_throw(dir.rotated(0.16) * 700.0 * S)

func _throw(vel: Vector2) -> void:
	phase = "fly"
	phase_t = 0.0
	lie_pos = disc_pos
	disc_vel = vel
	hole_throws += 1
	total_throws += 1
	chain_cool = 0.0
	play_sfx("shoot", 1.25)
	burst(disc_pos, Color(1, 1, 1, 0.7), 7, 150.0)

func game_update(delta: float) -> void:
	msg_t = maxf(0.0, msg_t - delta)
	chain_cool = maxf(0.0, chain_cool - delta)
	for k in tree_shake.keys():
		tree_shake[k] = maxf(0.0, float(tree_shake[k]) - delta)
	disc_spin += delta * (4.0 + disc_vel.length() * 0.012)
	if phase == "hole_done":
		phase_t += delta
		if phase_t > 1.25:
			if hole_num >= 3:
				_finish_round()
			else:
				hole_num += 1
				_start_hole()
		return
	if phase != "fly":
		return
	phase_t += delta
	var speed := disc_vel.length()
	# fade: as the disc slows it curves left (screen-left of travel)
	if speed > 30.0 * S:
		var fade := clampf(300.0 * S - speed * 0.30, 0.0, 215.0 * S)
		var perp := Vector2(disc_vel.y, -disc_vel.x).normalized()
		disc_vel += perp * fade * delta
	disc_vel += wind * delta
	disc_vel *= maxf(0.0, 1.0 - 0.52 * delta)
	disc_pos += disc_vel * delta
	_check_trees()
	_check_basket()
	if phase != "fly":
		return
	var r := play_rect().grow(26.0 * S)
	if not r.has_point(disc_pos):
		_penalty("Out of bounds! +1 throw")
		return
	if phase_t > 0.7 and disc_vel.length() < 30.0 * S:
		_disc_stopped()

func _check_trees() -> void:
	var d := hole_data()
	var flip := float(d["flip"])
	var trees: Array = d["trees"]
	for i in trees.size():
		var t: Array = trees[i]
		var c := rel(float(t[0]), 0.5 + (float(t[1]) - 0.5) * flip)
		var rad := float(t[2]) * S
		var dist := disc_pos.distance_to(c)
		if dist < rad + 14.0 * S and dist > 0.01:
			var n := (disc_pos - c) / dist
			disc_pos = c + n * (rad + 15.0 * S)
			var vn := disc_vel.dot(n)
			if vn < 0.0:
				disc_vel = (disc_vel - n * vn * 1.5) * 0.38
				tree_shake[i] = 0.45
				play_sfx("hit", 0.85)
				burst(disc_pos, Color("#2ee66b"), 14, 240.0)
				msg = "Timber! Tree trouble"
				msg_t = 1.0

func _check_basket() -> void:
	var bp := basket_pos()
	var dist := disc_pos.distance_to(bp)
	var speed := disc_vel.length()
	if dist < 48.0 * S:
		if speed < 450.0 * S:
			_hole_complete()
		elif chain_cool <= 0.0:
			chain_cool = 0.55
			disc_vel *= 0.40
			disc_vel += (bp - disc_pos).normalized() * 60.0 * S
			play_sfx("bounce", 1.9)
			burst(bp, Color("#c9d2da"), 12, 220.0)
			msg = "Chains rattle — too hot!"
			msg_t = 1.1

func _disc_stopped() -> void:
	var d := hole_data()
	var pond: Vector2 = d["pond"]
	if pond.x >= 0.0:
		var pc := rel(pond.x, 0.5 + (pond.y - 0.5) * float(d["flip"]))
		var relp := Vector2((disc_pos.x - pc.x) / (130.0 * S), (disc_pos.y - pc.y) / (62.0 * S))
		if relp.length() < 1.0:
			play_sfx("splash")
			burst(disc_pos, Color("#38b6ff"), 22, 280.0)
			_penalty("Splash! Pond penalty +1")
			return
	phase = "aim"
	disc_vel = Vector2.ZERO
	lie_pos = disc_pos
	if total_throws > target_total:
		_finish_round()
		return
	var left := int(d["par"]) - hole_throws
	set_hint("Throw " + str(hole_throws + 1) + " — " + ("on par pace" if left >= 0 else str(-left) + " over par") + ". Wind check!")

func _penalty(why: String) -> void:
	total_throws += 1
	hole_throws += 1
	msg = why
	msg_t = 1.4
	play_sfx("lose", 1.3)
	disc_pos = lie_pos
	disc_vel = Vector2.ZERO
	phase = "aim"
	if total_throws > target_total:
		_finish_round()

func _hole_complete() -> void:
	phase = "hole_done"
	phase_t = 0.0
	disc_pos = basket_pos()
	disc_vel = Vector2.ZERO
	var d := hole_data()
	var par := int(d["par"])
	hole_scores.append(hole_throws)
	var diff := par - hole_throws
	var pts := maxi(60, 300 + diff * 160)
	add_score(pts)
	var label := "Par"
	if diff >= 2:
		label = "EAGLE!"
	elif diff == 1:
		label = "Birdie!"
	elif diff == -1:
		label = "Bogey"
	elif diff <= -2:
		label = "Double bogey"
	msg = "Hole " + str(hole_num) + ": " + label + " +" + str(pts)
	msg_t = 1.5
	play_sfx("coin", 1.1)
	burst(basket_pos(), col("accent2"), 32, 360.0)
	floater(basket_pos() + Vector2(0, -80) * S, "+" + str(pts), col("accent2"))

func _finish_round() -> void:
	var card := ""
	for i in hole_scores.size():
		card += str(int(hole_scores[i])) + ("-" if i < hole_scores.size() - 1 else "")
	if total_throws <= target_total and hole_scores.size() >= 3:
		add_score(450)
		finish_game(true, "Round complete: " + str(total_throws) + " throws (card " + card + ") vs target " + str(target_total) + ", par " + str(par_total()) + ". Windier at level " + str(level + 1) + "!")
	else:
		finish_game(false, "Round over: " + str(total_throws) + " throws vs target " + str(target_total) + " (par " + str(par_total()) + "). Feather the putts and respect the wind!")

func setup_demo() -> void:
	score = 640
	hole_num = 2
	hole_throws = 1
	total_throws = 4
	target_total = 13
	hole_scores = [3]
	phase = "fly"
	phase_t = 0.5
	disc_pos = rel(0.46, 0.52)
	lie_pos = tee_pos()
	disc_vel = Vector2(430.0, -150.0) * S
	wind = Vector2(70.0, 40.0) * S
	disc_spin = 2.0

func _draw_tree(c: Vector2, rad: float, idx: int) -> void:
	var shake := 0.0
	if tree_shake.has(idx):
		shake = sin(time * 30.0) * 4.0 * S * float(tree_shake[idx])
	var cc := c + Vector2(shake, 0)
	draw_circle(cc + Vector2(6, 10) * S, rad * 0.92, Color(0, 0, 0, 0.20))
	draw_circle(cc, rad, Color("#1d7a3a"))
	draw_circle(cc + Vector2(-rad * 0.34, -rad * 0.30), rad * 0.62, Color("#2e9e5f"))
	draw_circle(cc + Vector2(rad * 0.36, rad * 0.22), rad * 0.58, Color("#27a35c"))
	draw_circle(cc + Vector2(rad * 0.10, -rad * 0.44), rad * 0.44, Color("#3ecf7a"))
	var tr := RandomNumberGenerator.new()
	tr.seed = 500 + idx * 17 + hole_num * 131
	for i in 7:
		var a := tr.randf() * TAU
		var rr2 := tr.randf() * rad * 0.72
		draw_circle(cc + Vector2(cos(a), sin(a)) * rr2, rad * 0.10, Color(1, 1, 1, 0.14))
	draw_circle(cc, rad * 0.16, Color("#6a4a26"))
	draw_circle(cc, rad * 0.09, Color("#8a5a2b"))

func _draw_basket(c: Vector2) -> void:
	# shadow + pole
	draw_circle(c + Vector2(8, 34) * S, 40.0 * S, Color(0, 0, 0, 0.22))
	draw_line(c + Vector2(0, -58) * S, c + Vector2(0, 38) * S, Color("#556270"), 9.0 * S)
	# cage
	var cage := PackedVector2Array([c + Vector2(-40, 2) * S, c + Vector2(40, 2) * S, c + Vector2(30, 36) * S, c + Vector2(-30, 36) * S])
	draw_colored_polygon(cage, Color(0.55, 0.62, 0.70, 0.55))
	for i in 6:
		var fx := -40.0 + float(i) * 16.0
		draw_line(c + Vector2(fx, 2) * S, c + Vector2(fx * 0.75, 36) * S, Color("#8d93a3"), 3.5 * S)
	draw_line(c + Vector2(-40, 2) * S, c + Vector2(40, 2) * S, Color("#39424e"), 6.0 * S)
	# chains from top band to cage
	for i in 9:
		var fx := -42.0 + float(i) * 10.5
		var sway := sin(time * 3.0 + float(i) * 0.8) * 2.5 * S
		draw_line(c + Vector2(fx, -52) * S, c + Vector2(fx * 0.82 + sway / S, 0) * S, Color("#c9d2da"), 3.0 * S)
		draw_circle(c + Vector2(fx * 0.92, -26) * S, 3.2 * S, Color("#e8eef2"))
	# top band + flag
	rr(Rect2(c + Vector2(-46, -68) * S, Vector2(92, 20) * S), col("accent"), 8.0 * S)
	text_center(str(hole_num), c + Vector2(0, -58) * S, 24.0 * S, Color.WHITE, 60.0 * S)
	draw_line(c + Vector2(0, -68) * S, c + Vector2(0, -104) * S, Color("#39424e"), 5.0 * S)
	var wave := sin(time * 5.0) * 6.0 * S
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -104) * S, c + Vector2(38, -94) * S + Vector2(wave, 0), c + Vector2(0, -84) * S]), col("accent2"))
	# catch ring hint
	draw_arc(c, 48.0 * S, 0, TAU, 36, Color(1, 1, 1, 0.35 + 0.15 * sin(time * 4.0)), 3.0 * S)

func _draw_disc(c: Vector2, r: float) -> void:
	var hgt := clampf(disc_vel.length() / (700.0 * S), 0.0, 1.0)
	draw_circle(c + Vector2(10, 16) * S * (0.4 + hgt), r * 0.9, Color(0, 0, 0, 0.28 - hgt * 0.12))
	draw_circle(c, r, col("accent"))
	draw_circle(c, r * 0.78, Color("#ff9a4d"))
	draw_arc(c, r * 0.60, disc_spin, disc_spin + 2.2, 20, Color.WHITE, r * 0.14)
	draw_arc(c, r * 0.60, disc_spin + PI, disc_spin + PI + 2.2, 20, col("accent2"), r * 0.14)
	draw_circle(c, r * 0.20, Color.WHITE)
	draw_circle(c + Vector2(-r * 0.34, -r * 0.38), r * 0.16, Color(1, 1, 1, 0.85))

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#2e9e5f"))
	for i in 4:
		rr(Rect2(c + Vector2(-r + float(i) * r * 0.5, -r), Vector2(r * 0.25, r * 2.0)), Color(1, 1, 1, 0.07), 0)
	draw_circle(c + Vector2(-r * 0.72, -r * 0.72), r * 0.30, Color("#ffd60a"))
	# pond
	draw_circle(c + Vector2(-r * 0.45, r * 0.62), r * 0.34, Color("#38b6ff"))
	draw_circle(c + Vector2(-r * 0.58, r * 0.52), r * 0.12, Color(1, 1, 1, 0.6))
	# tree
	_draw_tree(c + Vector2(-r * 0.62, -r * 0.18), r * 0.40, 0)
	# flight arc + disc
	for i in 6:
		var t := float(i) / 6.0
		var bp := Vector2(lerpf(c.x - r * 0.85, c.x + r * 0.42, t), lerpf(c.y + r * 0.55, c.y - r * 0.30, t) - sin(t * PI) * r * 0.34)
		draw_circle(bp, r * (0.035 + t * 0.02), Color(1, 1, 1, 0.5 + t * 0.4))
	disc_vel = Vector2(400, -100)
	disc_spin = 1.4
	_draw_disc(c + Vector2(r * 0.08, -r * 0.52), r * 0.26)
	# basket right
	var bc := c + Vector2(r * 0.62, r * 0.18)
	draw_line(bc + Vector2(0, -r * 0.42), bc + Vector2(0, r * 0.55), Color("#556270"), r * 0.07)
	for i in 7:
		var fx := -0.30 + float(i) * 0.10
		draw_line(bc + Vector2(fx * r, -r * 0.34), bc + Vector2(fx * r * 0.8, r * 0.06), Color("#e8eef2"), r * 0.028)
	rr(Rect2(bc + Vector2(-r * 0.34, -r * 0.48), Vector2(r * 0.68, r * 0.16)), col("accent"), r * 0.06)
	var cage := PackedVector2Array([bc + Vector2(-r * 0.30, r * 0.06), bc + Vector2(r * 0.30, r * 0.06), bc + Vector2(r * 0.22, r * 0.36), bc + Vector2(-r * 0.22, r * 0.36)])
	draw_colored_polygon(cage, Color(0.55, 0.62, 0.70, 0.7))
	draw_colored_polygon(PackedVector2Array([bc + Vector2(0, -r * 0.78), bc + Vector2(r * 0.30, -r * 0.68), bc + Vector2(0, -r * 0.58)]), col("accent2"))
	draw_line(bc + Vector2(0, -r * 0.48), bc + Vector2(0, -r * 0.78), Color("#39424e"), r * 0.04)

func game_draw() -> void:
	var r := play_rect()
	var d := hole_data()
	var flip := float(d["flip"])
	# park grass with mow stripes
	rr(r.grow(14.0 * S), Color("#1d7a3a"), 26.0 * S)
	for i in 10:
		if i % 2 == 0:
			rr(Rect2(r.position.x + r.size.x * float(i) / 10.0, r.position.y, r.size.x / 10.0, r.size.y), Color(1, 1, 1, 0.06), 0)
	rr(r, Color(0, 0, 0, 0), 20.0 * S, Color(1, 1, 1, 0.5), 3)
	# fairway
	var tp := tee_pos()
	var bp := basket_pos()
	var mid := (tp + bp) * 0.5 + Vector2(0, (bp.y - tp.y) * 0.18)
	draw_line(tp, mid, Color("#57c96e"), 74.0 * S)
	draw_line(mid, bp, Color("#57c96e"), 74.0 * S)
	draw_circle(tp, 37.0 * S, Color("#57c96e"))
	draw_circle(bp, 52.0 * S, Color("#57c96e"))
	# pond
	var pond: Vector2 = d["pond"]
	if pond.x >= 0.0:
		var pc := rel(pond.x, 0.5 + (pond.y - 0.5) * flip)
		var pts := PackedVector2Array()
		for i in 25:
			var a := float(i) * TAU / 24.0
			pts.append(pc + Vector2(cos(a) * 130.0, sin(a) * 62.0) * S)
		draw_colored_polygon(pts, Color("#2f9be8"))
		for i in 3:
			var rp := pc + Vector2(-50.0 + float(i) * 48.0, sin(time * 2.0 + float(i) * 2.0) * 8.0) * S
			draw_arc(rp, (16.0 + 5.0 * sin(time * 2.4 + float(i))) * S, 0.2, PI - 0.2, 16, Color(1, 1, 1, 0.65), 3.5 * S)
		text_center("POND +1", pc + Vector2(0, 40) * S, 21.0 * S, Color(1, 1, 1, 0.9), 160.0 * S)
	# tee pad
	rr(Rect2(tp + Vector2(-34, -22) * S, Vector2(68, 44) * S), Color("#c9d2da"), 10.0 * S, Color(1, 1, 1, 0.7), 2)
	text_center("TEE", tp + Vector2(0, 34) * S, 20.0 * S, Color.WHITE, 90.0 * S)
	# trees
	var trees: Array = d["trees"]
	for i in trees.size():
		var t: Array = trees[i]
		_draw_tree(rel(float(t[0]), 0.5 + (float(t[1]) - 0.5) * flip), float(t[2]) * S, i)
	# aim preview with wind + fade simulation
	if dragging and phase == "aim":
		var p := disc_pos
		var v := _throw_velocity()
		for i in 20:
			var dt := 0.07
			var sp := v.length()
			if sp > 30.0 * S:
				var fade := clampf(300.0 * S - sp * 0.30, 0.0, 215.0 * S)
				v += Vector2(v.y, -v.x).normalized() * fade * dt
			v += wind * dt
			v *= maxf(0.0, 1.0 - 0.52 * dt)
			p += v * dt
			if i % 2 == 0:
				draw_circle(p, (8.0 - float(i) * 0.26) * S, Color(col("accent2"), 0.9 - float(i) * 0.035))
		var power := clampf(_throw_velocity().length() / (1020.0 * S), 0.0, 1.0)
		var mb := Rect2(W * 0.5 - 170.0 * S, bottom_y() - 128.0 * S, 340.0 * S, 30.0 * S)
		rr(mb, Color(0, 0, 0, 0.5), 15.0 * S)
		rr(Rect2(mb.position + Vector2(4, 4) * S, Vector2((mb.size.x - 8.0 * S) * power, mb.size.y - 8.0 * S)),
			Color("#2ee66b") if power < 0.75 else Color("#ff4757"), 11.0 * S)
		text_center("POWER", mb.get_center() + Vector2(0, -30) * S, 22.0 * S, Color.WHITE, 200.0 * S)
	_draw_basket(bp)
	_draw_disc(disc_pos, 24.0 * S)
	# wind indicator
	var wc := Vector2(W - margin() - 86.0 * S, top_y() + 128.0 * S)
	rr(Rect2(wc - Vector2(78, 40) * S, Vector2(156, 80) * S), Color(0, 0, 0, 0.42), 16.0 * S, Color(1, 1, 1, 0.3), 1)
	text_center("WIND", wc + Vector2(0, -22) * S, 20.0 * S, Color(1, 1, 1, 0.85), 140.0 * S)
	var wdir := wind.normalized() if wind.length() > 1.0 else Vector2.RIGHT
	var wlen := clampf(wind.length() / (200.0 * S), 0.15, 1.0) * 44.0 * S
	var wbase := wc + Vector2(0, 12) * S
	draw_line(wbase - wdir * wlen * 0.5, wbase + wdir * wlen * 0.5, col("accent2"), 6.0 * S)
	var tip := wbase + wdir * wlen * 0.5
	draw_colored_polygon(PackedVector2Array([tip + wdir * 16.0 * S, tip + wdir.rotated(2.5) * 13.0 * S, tip + wdir.rotated(-2.5) * 13.0 * S]), col("accent2"))
	# hole info chips
	var par := int(d["par"])
	chip(Rect2(margin(), top_y() + 66.0 * S, 300.0 * S, 50.0 * S),
		"HOLE " + str(hole_num) + "/3  PAR " + str(par) + "  THROWS " + str(hole_throws), 23.0)
	chip(Rect2(W * 0.5 - 170.0 * S, top_y() + 66.0 * S, 340.0 * S, 50.0 * S),
		"TOTAL " + str(total_throws) + " / TARGET " + str(target_total), 23.0)
	if msg_t > 0.0:
		text_center(msg, Vector2(W * 0.5, H * 0.30), 48.0 * S, col("accent2"), W - 140.0 * S)
	if state == State.PLAY:
		hud("SCORE  " + str(score), "LV " + str(level) + "  DISC GOLF")
	else:
		chip(Rect2(margin(), top_y(), 232.0 * S, 54.0 * S), "SCORE  " + str(score), 26.0)
