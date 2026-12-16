extends "res://scripts/framework.gd"
# Gold Rush Prospector — circular swirl to wash gravel, timed sieve on the glint.

var phase: String = "wash" # wash, glint
var swirl: float = 0.0 # 0..100 wash progress
var swirl_angle: float = 0.0
var splash: float = 0.0 # 0..100 risk
var nuggets_in_pan: int = 3
var nugget_grams: Array = [] # grams per nugget in pan
var collected: int = 0 # nuggets banked
var quota: int = 10
var grams_total: int = 0
var time_left: float = 90.0
var needle: float = 0.0 # 0..1 ping-pong
var needle_dir: float = 1.0
var sweet_center: float = 0.5
var sweet_width: float = 0.2
var gust_t: float = 0.0
var gust_active: float = 0.0
var last_drag_angle: float = -99.0
var dragging: bool = false
var pans_done: int = 0
var shake_t: float = 0.0
var warn_tick: float = 0.0

func config() -> Dictionary:
	return {
		"title": "Gold Rush Prospector",
		"tagline": "Swirl the pan, wash the gravel, sieve on the glint!",
		"howto": "Drag in circles around the pan to swirl river water through the gravel — or tap SHAKE for a gentler wash. Swirling fills the wash meter and uncovers gold nuggets, but whipping the pan too fast builds splash risk: max it out and a nugget flies into the river!\n\nWhen the gravel is washed away the nuggets glint and a timing needle sweeps. Tap SIEVE (or tap the pan) with the needle inside the gold zone to bank every nugget; near misses bank half.\n\nBank the day's nugget quota before sundown. River gusts shove your swirl back, and deeper claims hide bigger nuggets.",
		"seed": 18383, "sfx_base": 349.0,
		"music_notes": [349.2, 440.0, 523.3, 440.0, 392.0, 349.2, 293.7, 349.2],
		"palette": {"bg_top": Color("#0d3b4c"), "bg_bottom": Color("#14606e"), "accent": Color("#ffb703"), "accent2": Color("#ffd60a"), "panel": Color("#0a2e3c")},
		"over_demo": "Sundown came up short of quota. Swirl steady, sieve dead-centre on the glint!",
	}

func _pan_center() -> Vector2:
	return Vector2(W * 0.36, H * 0.54)

func _pan_radius() -> float:
	return minf(W, H) * 0.34

func _new_pan() -> void:
	phase = "wash"
	swirl = 0.0
	splash = maxf(0.0, splash - 35.0)
	nuggets_in_pan = rng.randi_range(2, 4) + (1 if level >= 3 and rng.randf() < 0.5 else 0)
	nugget_grams.clear()
	for i in nuggets_in_pan:
		nugget_grams.append(rng.randi_range(2, 5) + (level - 1) * 2 + rng.randi_range(0, 3))
	needle = 0.0
	needle_dir = 1.0

func game_start() -> void:
	quota = 9 + level * 2
	time_left = 90.0
	collected = 0
	grams_total = 0
	pans_done = 0
	splash = 0.0
	swirl_angle = 0.0
	gust_t = rng.randf_range(9.0, 14.0)
	gust_active = 0.0
	dragging = false
	last_drag_angle = -99.0
	_new_pan()
	set_hint("Drag in circles around the pan to swirl!")

func game_update(delta: float) -> void:
	time_left -= delta
	shake_t = maxf(0.0, shake_t - delta)
	if time_left <= 10.0 and time_left > 0.0:
		warn_tick -= delta
		if warn_tick <= 0.0:
			warn_tick = 1.0
			play_sfx("hit", 1.5)
	if time_left <= 0.0:
		time_left = 0.0
		if collected >= quota:
			_win_day()
		else:
			finish_game(false, "Sundown! You banked " + str(collected) + " of " + str(quota) + " nuggets (" + str(grams_total) + "g). Swirl steady and sieve on the glint.")
		return
	# river gusts
	if gust_active > 0.0:
		gust_active -= delta
		if phase == "wash":
			swirl = maxf(0.0, swirl - 7.0 * delta)
		splash = minf(100.0, splash + 5.0 * delta)
	else:
		gust_t -= delta
		if gust_t <= 0.0:
			gust_t = clampf(rng.randf_range(10.0, 15.0) - float(level), 6.0, 15.0)
			gust_active = 2.4
			floater(Vector2(W * 0.36, top_y() + 120.0 * S), "RIVER GUST!", Color("#b3f2ff"))
			play_sfx("splash", 0.8)
	# splash risk slowly settles
	splash = maxf(0.0, splash - 9.0 * delta)
	if phase == "wash":
		swirl_angle += delta * (0.6 + swirl * 0.02)
		if swirl >= 100.0:
			phase = "glint"
			needle = 0.0
			needle_dir = 1.0
			sweet_center = rng.randf_range(0.3, 0.7)
			sweet_width = clampf(0.24 - float(level - 1) * 0.02, 0.13, 0.24)
			floater(_pan_center() + Vector2(0, -_pan_radius() - 30.0 * S), "NUGGETS GLINT — SIEVE!", col("accent2"))
			play_sfx("match", 1.2)
	else:
		var speed := 0.85 + float(level - 1) * 0.13 + (0.35 if gust_active > 0.0 else 0.0)
		needle += needle_dir * speed * delta
		if needle >= 1.0:
			needle = 1.0
			needle_dir = -1.0
		elif needle <= 0.0:
			needle = 0.0
			needle_dir = 1.0
		swirl_angle += delta * 2.6

func _add_swirl(amount: float, violence: float) -> void:
	if phase != "wash":
		return
	swirl = minf(100.0, swirl + amount)
	swirl_angle += amount * 0.09
	splash = minf(100.0, splash + violence)
	if splash >= 100.0:
		splash = 42.0
		add_shake(8.0)
		play_sfx("splash", 1.3)
		burst(_pan_center() + Vector2(_pan_radius() * 0.7, -_pan_radius() * 0.4), Color("#b3f2ff"), 20, 300.0)
		if nuggets_in_pan > 0:
			nuggets_in_pan -= 1
			nugget_grams.pop_back()
			floater(_pan_center(), "A NUGGET SPLASHED OUT!", Color("#ff8a80"))
			if nuggets_in_pan <= 0:
				floater(_pan_center() + Vector2(0, 44.0 * S), "Pan empty — fresh scoop!", Color.WHITE)
				_new_pan()
		else:
			floater(_pan_center(), "TOO ROUGH!", Color("#ff8a80"))

func _sieve() -> void:
	if phase != "glint":
		return
	var dist := absf(needle - sweet_center)
	var banked := 0
	var label := ""
	if dist <= sweet_width / 2.0:
		banked = nuggets_in_pan
		label = "PERFECT SIEVE!"
		play_sfx("coin", 1.15)
	elif dist <= sweet_width:
		banked = maxi(1, nuggets_in_pan / 2)
		label = "Half the gold banked"
		play_sfx("coin", 0.9)
	else:
		banked = 0
		label = "Sieve missed — gold washed away!"
		play_sfx("splash", 1.1)
		add_shake(5.0)
	var grams := 0
	for i in banked:
		if i < nugget_grams.size():
			grams += int(nugget_grams[i])
	collected += banked
	grams_total += grams
	pans_done += 1
	var pts := grams * 10 + (60 if banked == nuggets_in_pan and banked > 0 else 0)
	add_score(pts)
	floater(_pan_center() + Vector2(0, -40.0 * S),
		label + ("  +" + str(grams) + "g" if grams > 0 else ""), col("accent2"))
	burst(_pan_center(), col("accent2"), 18, 280.0)
	shake_t = 0.45
	if collected >= quota:
		_win_day()
		return
	_new_pan()
	set_hint("Fresh scoop! Swirl in circles again")

func _win_day() -> void:
	var bonus := int(time_left) * 4
	add_score(bonus)
	finish_game(true, "Quota banked: " + str(collected) + " nuggets, " + str(grams_total) + " grams of river gold, plus a " + str(bonus) + " point early finish. Tomorrow's claim runs deeper!", "Gold Rush!")

func game_press(pos: Vector2) -> void:
	dragging = true
	last_drag_angle = atan2(pos.y - _pan_center().y, pos.x - _pan_center().x)
	if phase == "glint" and pos.distance_to(_pan_center()) < _pan_radius() * 1.25:
		_sieve()

func game_drag(pos: Vector2, _rel: Vector2) -> void:
	if not dragging:
		return
	var c := _pan_center()
	if pos.distance_to(c) < 40.0 * S:
		return
	var a := atan2(pos.y - c.y, pos.x - c.x)
	if last_drag_angle > -90.0:
		var d := wrapf(a - last_drag_angle, -PI, PI)
		var amount := absf(d) * 9.5
		var violence := maxf(0.0, absf(d) - 0.34) * 46.0
		_add_swirl(amount, violence)
		if absf(d) > 0.12 and rng.randf() < 0.3:
			play_sfx("splash", rng.randf_range(0.9, 1.25))
	last_drag_angle = a

func game_release(_pos: Vector2) -> void:
	dragging = false
	last_drag_angle = -99.0

func game_button(id: String) -> bool:
	match id:
		"shake":
			_add_swirl(11.0, 7.0)
			shake_t = 0.35
			play_sfx("splash", 1.0)
			return true
		"sieve":
			if phase == "glint":
				_sieve()
			else:
				set_hint("Wash the gravel first — swirl to 100%")
				play_sfx("hit", 1.2)
			return true
	return false

func game_key(keycode: int, pressed: bool) -> void:
	if not pressed:
		return
	if keycode == KEY_SPACE:
		if phase == "glint":
			_sieve()
		else:
			_add_swirl(11.0, 7.0)
			shake_t = 0.35

func _draw_nugget(p: Vector2, r: float, glint: bool) -> void:
	draw_circle(p + Vector2(0, r * 0.4), r * 0.9, Color(0, 0, 0, 0.22))
	for off in [Vector2(-0.4, 0.18), Vector2(0.08, -0.3), Vector2(0.44, 0.22), Vector2(0.0, 0.32)]:
		draw_circle(p + off * r, r * 0.54, Color("#e8a00c"))
		draw_circle(p + off * r + Vector2(-r * 0.15, -r * 0.17), r * 0.2, Color("#ffe082"))
	if glint:
		var tw := 0.6 + 0.4 * sin(time * 7.0 + p.x * 0.05)
		var sp := p + Vector2(r * 0.55, -r * 0.6)
		var sr := r * 0.55 * tw
		draw_line(sp + Vector2(-sr, 0), sp + Vector2(sr, 0), Color(1, 1, 1, 0.95), 3.5 * S)
		draw_line(sp + Vector2(0, -sr), sp + Vector2(0, sr), Color(1, 1, 1, 0.95), 3.5 * S)

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c + Vector2(0, r * 0.08), r * 0.95, Color("#5d4037"))
	draw_circle(c, r * 0.95, Color("#37474f"))
	draw_circle(c, r * 0.8, Color("#4fc3f7"))
	for i in 3:
		draw_arc(c, r * (0.34 + float(i) * 0.17), float(i) * 1.4, float(i) * 1.4 + PI * 1.25, 28,
			Color(1, 1, 1, 0.65), r * 0.07)
	_draw_nugget(c + Vector2(-r * 0.3, r * 0.22), r * 0.3, true)
	_draw_nugget(c + Vector2(r * 0.36, -r * 0.12), r * 0.24, true)
	_draw_nugget(c + Vector2(r * 0.1, r * 0.48), r * 0.2, false)
	draw_circle(c + Vector2(-r * 0.52, -r * 0.42), r * 0.13, Color("#8d8d99"))
	draw_circle(c + Vector2(r * 0.58, r * 0.42), r * 0.11, Color("#757575"))

func setup_demo() -> void:
	score = 520
	collected = 6
	quota = 13
	grams_total = 34
	time_left = 61.0
	pans_done = 4
	phase = "wash"
	swirl = 68.0
	splash = 30.0
	nuggets_in_pan = 4
	nugget_grams = [6, 4, 8, 5]
	swirl_angle = 2.2

func game_draw() -> void:
	var c := _pan_center()
	var pr := _pan_radius()
	# river flow bands
	for i in 6:
		var y := H * (0.16 + float(i) * 0.15)
		var off := fmod(time * (46.0 + float(i) * 9.0) + float(i) * 170.0, 340.0 * S)
		for k in 5:
			var x := -80.0 * S + float(k) * 340.0 * S + off
			draw_line(Vector2(x, y), Vector2(x + 130.0 * S, y), Color(1, 1, 1, 0.13), 7.0 * S)
	# gravel banks top and bottom
	var sr := RandomNumberGenerator.new()
	sr.seed = 18383
	for i in 70:
		var top := i % 2 == 0
		var p := Vector2(sr.randf() * W, sr.randf_range(0.0, 54.0 * S) if top else H - sr.randf_range(0.0, 54.0 * S))
		draw_circle(p, sr.randf_range(7.0, 17.0) * S, Color("#6d5a4a") if i % 3 else Color("#85705c"))
	# prospector at left bank
	var man := Vector2(W * 0.085, H * 0.5)
	draw_circle(man + Vector2(0, 108.0 * S), 62.0 * S, Color(0, 0, 0, 0.2))
	rr(Rect2(man + Vector2(-34, 6) * S, Vector2(68, 104) * S), Color("#795548"), 16.0 * S)
	rr(Rect2(man + Vector2(-34, 62) * S, Vector2(68, 20) * S), Color("#4e342e"), 6.0 * S)
	draw_circle(man + Vector2(0, -30.0 * S), 34.0 * S, Color("#ffcc99"))
	draw_arc(man + Vector2(0, -18.0 * S), 30.0 * S, 0.15, PI - 0.15, 20, Color("#d7ccc8"), 22.0 * S)
	draw_circle(man + Vector2(-12.0 * S, -36.0 * S), 4.5 * S, Color("#263238"))
	draw_circle(man + Vector2(12.0 * S, -36.0 * S), 4.5 * S, Color("#263238"))
	rr(Rect2(man + Vector2(-58, -72) * S, Vector2(116, 18) * S), Color("#8d6e63"), 9.0 * S)
	rr(Rect2(man + Vector2(-36, -104) * S, Vector2(72, 38) * S), Color("#a1887f"), 12.0 * S)
	var arm_end := c + Vector2(-pr * 0.92, pr * 0.25) + Vector2(0, sin(time * 3.0) * 6.0 * S)
	draw_line(man + Vector2(30.0 * S, 30.0 * S), arm_end, Color("#795548"), 20.0 * S)
	draw_circle(arm_end, 15.0 * S, Color("#ffcc99"))
	# the pan (shakes when sieving/shaking)
	var shake_off := Vector2.ZERO
	if shake_t > 0.0:
		shake_off = Vector2(sin(time * 46.0), cos(time * 39.0)) * 7.0 * S * shake_t
	var pc := c + shake_off
	draw_circle(pc + Vector2(0, 18.0 * S), pr * 1.02, Color(0, 0, 0, 0.28))
	draw_circle(pc, pr, Color("#263238"))
	draw_circle(pc, pr * 0.94, Color("#546e7a"))
	draw_circle(pc, pr * 0.86, Color("#29b6f6"))
	draw_circle(pc, pr * 0.86, Color(0.1, 0.55, 0.75, 0.45))
	# swirling water arcs
	for i in 4:
		var rad := pr * (0.3 + float(i) * 0.17)
		var a0 := swirl_angle + float(i) * 1.55
		draw_arc(pc, rad, a0, a0 + PI * 1.3, 36, Color(1, 1, 1, 0.5), 7.0 * S)
	# gravel that washes away
	var gravel_frac := 1.0 - swirl / 100.0
	var gr := RandomNumberGenerator.new()
	gr.seed = 777
	var gravel_n := int(46.0 * gravel_frac)
	for i in 46:
		var a := gr.randf() * TAU
		var rad := sqrt(gr.randf()) * pr * 0.72
		var p := pc + Vector2(cos(a), sin(a)) * rad
		var sz := gr.randf_range(9.0, 20.0) * S
		if i < gravel_n:
			draw_circle(p, sz, Color("#7a6a58") if i % 3 else Color("#94826c"))
			draw_circle(p + Vector2(-sz * 0.3, -sz * 0.3), sz * 0.35, Color(1, 1, 1, 0.18))
	# nuggets revealed as gravel clears
	var reveal := clampf((swirl - 25.0) / 60.0, 0.0, 1.0)
	if phase == "glint":
		reveal = 1.0
	var nr := RandomNumberGenerator.new()
	nr.seed = 4242
	for i in nuggets_in_pan:
		var a := nr.randf() * TAU
		var rad := nr.randf_range(0.18, 0.58) * pr
		var p := pc + Vector2(cos(a), sin(a)) * rad
		var grams := int(nugget_grams[i]) if i < nugget_grams.size() else 3
		var sz := (17.0 + float(grams) * 2.4) * S * reveal
		if sz > 4.0 * S:
			_draw_nugget(p, sz, phase == "glint")
	# glint timing needle bar under pan
	if phase == "glint":
		var bar := Rect2(c.x - pr, c.y + pr + 26.0 * S, pr * 2.0, 34.0 * S)
		rr(bar, Color(0, 0, 0, 0.55), 17.0 * S, Color(1, 1, 1, 0.4), 2)
		var sweet := Rect2(bar.position.x + (sweet_center - sweet_width / 2.0) * bar.size.x, bar.position.y,
			sweet_width * bar.size.x, bar.size.y)
		rr(sweet, col("accent2"), 14.0 * S)
		var near := Rect2(bar.position.x + (sweet_center - sweet_width) * bar.size.x, bar.position.y + 6.0 * S,
			sweet_width * 2.0 * bar.size.x, bar.size.y - 12.0 * S)
		rr(near, Color(1, 0.84, 0.1, 0.35), 10.0 * S)
		var nx := bar.position.x + needle * bar.size.x
		draw_line(Vector2(nx, bar.position.y - 10.0 * S), Vector2(nx, bar.position.y + bar.size.y + 10.0 * S), Color.WHITE, 7.0 * S)
		draw_circle(Vector2(nx, bar.position.y - 14.0 * S), 11.0 * S, Color.WHITE)
	# right control panel
	var px := W * 0.665
	var pw := W - px - margin()
	var py := top_y() + 84.0 * S
	rr(Rect2(px, py, pw, 300.0 * S), Color(0, 0, 0, 0.34), 22.0 * S, Color(1, 1, 1, 0.3), 2)
	text_center("DAY QUOTA", Vector2(px + pw / 2.0, py + 42.0 * S), 27.0 * S, Color(1, 1, 1, 0.85), pw)
	text_center(str(collected) + " / " + str(quota), Vector2(px + pw / 2.0, py + 102.0 * S), 52.0 * S, col("accent2"), pw)
	text_center("nuggets • " + str(grams_total) + "g banked", Vector2(px + pw / 2.0, py + 146.0 * S), 25.0 * S, Color.WHITE, pw)
	# wash meter
	text_left("WASH", Vector2(px + 24.0 * S, py + 196.0 * S), 24.0 * S, Color.WHITE)
	rr(Rect2(px + 110.0 * S, py + 182.0 * S, pw - 134.0 * S, 24.0 * S), Color(0, 0, 0, 0.55), 12.0 * S)
	rr(Rect2(px + 110.0 * S, py + 182.0 * S, (pw - 134.0 * S) * swirl / 100.0, 24.0 * S), Color("#4fc3f7"), 12.0 * S)
	text_left("SPLASH", Vector2(px + 24.0 * S, py + 246.0 * S), 24.0 * S, Color.WHITE)
	var splash_col := Color("#ef5350") if splash > 70.0 else Color("#ffb74d")
	rr(Rect2(px + 110.0 * S, py + 232.0 * S, pw - 134.0 * S, 24.0 * S), Color(0, 0, 0, 0.55), 12.0 * S)
	rr(Rect2(px + 110.0 * S, py + 232.0 * S, (pw - 134.0 * S) * splash / 100.0, 24.0 * S), splash_col, 12.0 * S)
	if gust_active > 0.0:
		text_center("~ GUST PUSHING ~", Vector2(px + pw / 2.0, py + 282.0 * S), 24.0 * S, Color("#b3f2ff"), pw)
	else:
		text_center("In pan: " + str(nuggets_in_pan) + " nuggets", Vector2(px + pw / 2.0, py + 282.0 * S), 24.0 * S, Color(1, 1, 1, 0.85), pw)
	var by := py + 326.0 * S
	add_button("shake", Rect2(px, by, pw, 86.0 * S), "SHAKE PAN", Color(1, 1, 1, 0.2), Color.WHITE, 34.0)
	var sieve_col: Color = col("accent") if phase == "glint" else Color(1, 1, 1, 0.16)
	add_button("sieve", Rect2(px, by + 102.0 * S, pw, 96.0 * S),
		"★ SIEVE ★" if phase == "glint" else "SIEVE", sieve_col, Color("#263238") if phase == "glint" else Color.WHITE, 40.0)
	hud("SCORE  " + str(score), "DAY  " + str(level))
	chip(Rect2(W - margin() - 300.0 * S, top_y(), 300.0 * S, 54.0 * S),
		"SUNDOWN  " + str(int(ceil(time_left))) + "s", 26.0)
