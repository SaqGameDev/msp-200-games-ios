extends "res://scripts/framework.gd"
# Western Saloon Shootout — pop-up gallery: tag bandits, spare townsfolk, mind your bullets.

var spots: Array = [] # {p, sc, cover, kind, rise, timer, state, hit_t, variant}
var bullets: int = 6
var reloading: float = 0.0
var lives: int = 3
var time_left: float = 50.0
var quota: int = 12
var tagged: int = 0
var shots: int = 0
var hits: int = 0
var streak: int = 0
var spawn_timer: float = 0.0
var flash_pos := Vector2.ZERO
var flash_t: float = 0.0
var escaped: int = 0

const MAX_BULLETS: int = 6

func config() -> Dictionary:
	return {
		"title": "Western Saloon Shootout",
		"tagline": "Tag the bandits, spare the townsfolk, beat the clock!",
		"howto": "Bandits pop up from saloon windows, the roof and barrels — tap them to tag them before they duck away. Their hats fly off and they surrender!\n\nTownsfolk pop up too: tagging one costs 150 points and a heart. Red dynamite barrels splash-tag every bandit nearby. Golden-hat bandits are worth 300!\n\nYou have 6 bullets — tap RELOAD (or press R) to refill. Tag the quota before time runs out!",
		"seed": 16888, "sfx_base": 380.0,
		"music_notes": [220.0, 261.6, 329.6, 261.6, 196.0, 220.0],
		"palette": {"bg_top": Color("#f4a259"), "bg_bottom": Color("#bc4b51"), "accent": Color("#8a3324"), "accent2": Color("#ffd60a"), "panel": Color("#4a2c20")},
		"over_demo": "The bandits slipped away at sundown. Holster up and try again, sheriff!",
	}

func _spot_defs() -> Array:
	# fx, fy (sill point), scale, cover type
	return [
		[0.29, 0.245, 0.85, "roof"], [0.50, 0.235, 0.85, "roof"], [0.71, 0.245, 0.85, "roof"],
		[0.20, 0.50, 0.95, "window"], [0.38, 0.50, 0.95, "window"], [0.62, 0.50, 0.95, "window"], [0.80, 0.50, 0.95, "window"],
		[0.24, 0.78, 1.05, "window"], [0.50, 0.79, 1.05, "door"], [0.76, 0.78, 1.05, "window"],
		[0.115, 0.905, 1.1, "barrel"], [0.885, 0.905, 1.1, "barrel"],
	]

func game_start() -> void:
	spots.clear()
	for d in _spot_defs():
		spots.append({
			"p": Vector2(float(d[0]) * W, float(d[1]) * H),
			"sc": float(d[2]), "cover": str(d[3]),
			"kind": "", "rise": 0.0, "timer": 0.0, "state": 0, "hit_t": 0.0, "variant": 0,
		})
	bullets = MAX_BULLETS
	reloading = 0.0
	lives = 3
	time_left = 50.0
	quota = 10 + level * 2
	tagged = 0
	shots = 0
	hits = 0
	streak = 0
	escaped = 0
	spawn_timer = 0.5
	flash_t = 0.0
	set_hint("Tap bandits to tag them — never the townsfolk!")

func setup_demo() -> void:
	tagged = 7
	streak = 4
	bullets = 4
	time_left = 31.0
	var demo := [[0, "bandit"], [4, "town"], [5, "gold"], [7, "bandit"], [8, "dynamite"], [10, "bandit"], [2, "town"]]
	for d in demo:
		var sp: Dictionary = spots[int(d[0])]
		sp["kind"] = str(d[1])
		sp["rise"] = 1.0
		sp["state"] = 2
		sp["timer"] = 1.4
		sp["variant"] = int(d[0]) % 3
	flash_pos = Vector2(W * 0.38, H * 0.42)
	flash_t = 0.12

func _visible_time(kind: String) -> float:
	var base := 1.75 - 0.09 * float(level)
	if kind == "gold":
		base *= 0.62
	elif kind == "town":
		base *= 1.05
	elif kind == "dynamite":
		base *= 1.25
	return clampf(base, 0.8, 2.2) * rng.randf_range(0.9, 1.15)

func _spawn() -> void:
	var active := 0
	var empty: Array = []
	for i in spots.size():
		if int(spots[i]["state"]) == 0:
			empty.append(i)
		else:
			active += 1
	var max_active := mini(3 + level / 2 + 1, 6)
	if empty.is_empty() or active >= max_active:
		return
	var idx: int = empty[rng.randi_range(0, empty.size() - 1)]
	var roll := rng.randf()
	var kind := "bandit"
	var town_chance := clampf(0.2 + 0.025 * float(level), 0.2, 0.38)
	if roll < town_chance:
		kind = "town"
	elif roll < town_chance + 0.08:
		kind = "dynamite"
	elif roll < town_chance + 0.15:
		kind = "gold"
	var sp: Dictionary = spots[idx]
	sp["kind"] = kind
	sp["state"] = 1
	sp["rise"] = 0.0
	sp["timer"] = _visible_time(kind)
	sp["hit_t"] = 0.0
	sp["variant"] = rng.randi_range(0, 2)
	play_sfx("pop", rng.randf_range(0.9, 1.2))

func game_press(pos: Vector2) -> void:
	_shoot(pos)

func game_key(k: int, pressed: bool) -> void:
	if pressed and k in [KEY_R, KEY_SPACE]:
		_reload()

func game_button(id: String) -> bool:
	if id == "reload":
		_reload()
		return true
	return false

func _reload() -> void:
	if reloading > 0.0 or bullets == MAX_BULLETS:
		return
	reloading = 1.1
	play_sfx("click", 0.7)
	set_hint("Reloading…")

func _head_pos(sp: Dictionary) -> Vector2:
	var p: Vector2 = sp["p"]
	var sc := float(sp["sc"]) * S
	var rise := float(sp["rise"])
	return p + Vector2(0, -(58.0 + 62.0 * rise) * sc)

func _shoot(pos: Vector2) -> void:
	if reloading > 0.0:
		return
	if bullets <= 0:
		play_sfx("click", 1.6)
		set_hint("Empty! Tap RELOAD!")
		_reload()
		return
	bullets -= 1
	shots += 1
	flash_pos = pos
	flash_t = 0.16
	play_sfx("shoot", 1.15)
	add_shake(2.5)
	# nearest hittable character
	var best_i := -1
	var best_d := 92.0 * S
	for i in spots.size():
		var sp: Dictionary = spots[i]
		if int(sp["state"]) in [1, 2] and float(sp["rise"]) > 0.4:
			var d := pos.distance_to(_head_pos(sp))
			var body_d := pos.distance_to(Vector2(sp["p"]) + Vector2(0, -34.0 * float(sp["sc"]) * S))
			d = minf(d, body_d + 18.0 * S)
			if d < best_d:
				best_d = d
				best_i = i
	if best_i < 0:
		streak = 0
		burst(pos, Color("#d9b382"), 8, 160.0)
		floater(pos + Vector2(0, -34) * S, "MISS", Color(1, 1, 1, 0.8))
		return
	hits += 1
	_tag(best_i, false)

func _tag(idx: int, splash: bool) -> void:
	var sp: Dictionary = spots[idx]
	var kind := str(sp["kind"])
	var hp := _head_pos(sp)
	sp["state"] = 4
	sp["hit_t"] = 0.0
	match kind:
		"bandit", "gold":
			tagged += 1
			streak += 1
			var pts := (300 if kind == "gold" else 100) + maxi(0, streak - 1) * 20
			add_score(pts)
			floater(hp + Vector2(0, -56) * S, "+%d ★" % pts, Color("#ffd60a"))
			if streak >= 3:
				floater(Vector2(clampf(hp.x, 170.0 * S, W - 170.0 * S), hp.y - 96.0 * S), "STREAK x%d" % streak, Color("#ff9e00"))
			burst(hp, Color("#ffd60a"), 14, 260.0)
			play_sfx("coin", 1.1)
			if tagged >= quota:
				var acc := int(round(100.0 * float(hits) / maxf(1.0, float(shots))))
				add_score(acc * 3 + int(time_left) * 10)
				finish_game(true, "Quota tagged! Accuracy %d%%, %ds to spare. The town is safe!" % [acc, int(time_left)], "Sheriff Wins!")
		"town":
			streak = 0
			lives -= 1
			add_score(-150)
			floater(hp + Vector2(0, -56) * S, "OH NO! -150", Color("#ff6b6b"))
			burst(hp, Color("#ff8fab"), 12, 220.0)
			play_sfx("lose", 1.3)
			add_shake(6.0)
			set_hint("That was a townsfolk! %d hearts left." % lives)
			if lives <= 0:
				finish_game(false, "The townsfolk have had enough, sheriff. Aim carefully!")
		"dynamite":
			add_score(50)
			floater(hp + Vector2(0, -56) * S, "BOOM! +50", Color("#ff9e00"))
			burst(Vector2(sp["p"]) + Vector2(0, -40) * S, Color("#ff9e00"), 30, 420.0)
			play_sfx("explode", 1.0)
			add_shake(8.0)
			if not splash:
				var center: Vector2 = sp["p"]
				for i in spots.size():
					if i == idx:
						continue
					var other: Dictionary = spots[i]
					if int(other["state"]) in [1, 2] and float(other["rise"]) > 0.4 and str(other["kind"]) in ["bandit", "gold"]:
						if center.distance_to(Vector2(other["p"])) < 300.0 * S:
							_tag(i, true)

func game_update(delta: float) -> void:
	flash_t = maxf(0.0, flash_t - delta)
	if reloading > 0.0:
		reloading -= delta
		if reloading <= 0.0:
			bullets = MAX_BULLETS
			play_sfx("match", 1.2)
			set_hint("Loaded! Six shots ready.")
	time_left -= delta
	if time_left <= 0.0:
		time_left = 0.0
		finish_game(false, "Sundown! You tagged %d of %d bandits." % [tagged, quota])
		return
	spawn_timer -= delta
	if spawn_timer <= 0.0:
		_spawn()
		spawn_timer = clampf(1.0 - 0.06 * float(level), 0.42, 1.0) * rng.randf_range(0.75, 1.2)
	for sp in spots:
		var state: int = sp["state"]
		match state:
			1: # rising
				sp["rise"] = minf(1.0, float(sp["rise"]) + delta * 5.5)
				if float(sp["rise"]) >= 1.0:
					sp["state"] = 2
			2: # hold
				sp["timer"] = float(sp["timer"]) - delta
				if float(sp["timer"]) <= 0.0:
					sp["state"] = 3
					if str(sp["kind"]) in ["bandit", "gold"]:
						escaped += 1
						streak = 0
			3: # falling
				sp["rise"] = maxf(0.0, float(sp["rise"]) - delta * 6.5)
				if float(sp["rise"]) <= 0.0:
					sp["state"] = 0
					sp["kind"] = ""
			4: # hit / surrender anim, then duck
				sp["hit_t"] = float(sp["hit_t"]) + delta
				if float(sp["hit_t"]) > 0.85:
					sp["rise"] = maxf(0.0, float(sp["rise"]) - delta * 7.0)
					if float(sp["rise"]) <= 0.0:
						sp["state"] = 0
						sp["kind"] = ""

# ---------- drawing ----------
func _draw_character(sp: Dictionary) -> void:
	var kind := str(sp["kind"])
	if kind == "":
		return
	var p: Vector2 = sp["p"]
	var sc := float(sp["sc"]) * S
	var rise := float(sp["rise"])
	var base := p + Vector2(0, (1.0 - rise) * 118.0 * sc)
	var hit := int(sp["state"]) == 4
	var hit_t := float(sp["hit_t"])
	if kind == "dynamite":
		var c := base + Vector2(0, -44) * sc
		for i in 3:
			var x := c.x + (float(i) - 1.0) * 24.0 * sc
			rr(Rect2(x - 11.0 * sc, c.y - 34.0 * sc, 22.0 * sc, 68.0 * sc), Color("#d90429"), 8.0 * sc)
			rr(Rect2(x - 11.0 * sc, c.y - 8.0 * sc, 22.0 * sc, 14.0 * sc), Color("#8d0801"), 4.0 * sc)
		draw_line(c + Vector2(0, -34) * sc, c + Vector2(14, -56) * sc, Color("#5e503f"), 4.0 * sc)
		var spark := 1.0 + 0.4 * sin(time * 18.0)
		draw_circle(c + Vector2(16, -58) * sc, 8.0 * sc * spark, Color("#ffd60a"))
		draw_circle(c + Vector2(16, -58) * sc, 4.0 * sc * spark, Color.WHITE)
		text_center("TNT", c + Vector2(0, 22) * sc, 20.0 * sc, Color.WHITE, 90.0 * sc)
		return
	var head := base + Vector2(0, -92) * sc
	var skin := Color("#f2c094")
	# body / clothes
	var clothes := Color("#3a3a4a")
	if kind == "town":
		clothes = [Color("#ef476f"), Color("#6a8eae"), Color("#2a9d4f")][int(sp["variant"]) % 3]
	elif kind == "gold":
		clothes = Color("#7f4f24")
	draw_colored_polygon(PackedVector2Array([
		base + Vector2(-40, 6) * sc, base + Vector2(-32, -58) * sc,
		base + Vector2(32, -58) * sc, base + Vector2(40, 6) * sc,
	]), clothes)
	if kind != "town":
		# vest + shirt triangle + sheriff-star badge on bandit? no: neckerchief
		draw_colored_polygon(PackedVector2Array([
			base + Vector2(-14, -58) * sc, base + Vector2(14, -58) * sc, base + Vector2(0, -22) * sc,
		]), Color("#e63946") if kind == "bandit" else Color("#ffd60a"))
	# arms: surrender hands-up when hit
	if hit and kind != "town":
		for sgn_i in [-1.0, 1.0]:
			var sgn: float = sgn_i
			draw_line(base + Vector2(sgn * 30, -52) * sc, base + Vector2(sgn * 52, -104) * sc, clothes, 15.0 * sc)
			draw_circle(base + Vector2(sgn * 54, -108) * sc, 11.0 * sc, skin)
	elif hit and kind == "town":
		for sgn_i in [-1.0, 1.0]:
			var sgn: float = sgn_i
			draw_line(base + Vector2(sgn * 30, -52) * sc, base + Vector2(sgn * 48, -88) * sc, clothes, 15.0 * sc)
			draw_circle(base + Vector2(sgn * 50, -92) * sc, 11.0 * sc, skin)
	# head
	draw_circle(head, 34.0 * sc, skin)
	if kind == "town":
		var variant: int = sp["variant"]
		if variant == 0:
			# bonnet
			draw_arc(head + Vector2(0, -6) * sc, 38.0 * sc, PI * 0.95, PI * 2.05, 20, Color("#ff8fab"), 16.0 * sc)
			draw_circle(head + Vector2(-36, -16) * sc, 10.0 * sc, Color("#ff8fab"))
			draw_circle(head + Vector2(36, -16) * sc, 10.0 * sc, Color("#ff8fab"))
		elif variant == 1:
			# old-timer beard + bowler
			draw_colored_polygon(PackedVector2Array([
				head + Vector2(-26, 8) * sc, head + Vector2(26, 8) * sc, head + Vector2(0, 58) * sc,
			]), Color("#e8e8e8"))
			draw_circle(head + Vector2(0, -30) * sc, 24.0 * sc, Color("#4a4a4a"))
			rr(Rect2(head + Vector2(-40, -36) * sc, Vector2(80, 10) * sc), Color("#4a4a4a"), 5.0 * sc)
		else:
			# kid cap
			draw_arc(head + Vector2(0, -8) * sc, 35.0 * sc, PI, TAU, 18, Color("#118ab2"), 18.0 * sc)
			rr(Rect2(head + Vector2(8, -22) * sc, Vector2(42, 9) * sc), Color("#118ab2"), 4.0 * sc)
		# friendly / startled face
		draw_circle(head + Vector2(-12, -4) * sc, 4.5 * sc, Color("#2b2b2b"))
		draw_circle(head + Vector2(12, -4) * sc, 4.5 * sc, Color("#2b2b2b"))
		if hit:
			draw_circle(head + Vector2(0, 16) * sc, 8.0 * sc, Color("#8a3324"))
		else:
			draw_arc(head + Vector2(0, 6) * sc, 15.0 * sc, 0.15 * PI, 0.85 * PI, 12, Color("#8a3324"), 4.0 * sc)
		draw_circle(head + Vector2(-20, 8) * sc, 7.0 * sc, Color(1, 0.6, 0.65, 0.6))
		draw_circle(head + Vector2(20, 8) * sc, 7.0 * sc, Color(1, 0.6, 0.65, 0.6))
	else:
		# bandit mask + grin
		rr(Rect2(head + Vector2(-34, -18) * sc, Vector2(68, 24) * sc), Color("#22223b"), 10.0 * sc)
		if hit:
			# dizzy X eyes above mask line
			for sgn_i in [-1.0, 1.0]:
				var sgn: float = sgn_i
				var e := head + Vector2(sgn * 13, -6) * sc
				draw_line(e + Vector2(-6, -6) * sc, e + Vector2(6, 6) * sc, Color.WHITE, 4.0 * sc)
				draw_line(e + Vector2(6, -6) * sc, e + Vector2(-6, 6) * sc, Color.WHITE, 4.0 * sc)
			# circling stars
			for k in 3:
				var a := time * 7.0 + float(k) * TAU / 3.0
				text_center("★", head + Vector2(cos(a) * 44.0, -46.0 + sin(a) * 10.0) * sc, 24.0 * sc, Color("#ffd60a"), 40.0 * sc)
		else:
			draw_circle(head + Vector2(-13, -6) * sc, 5.0 * sc, Color.WHITE)
			draw_circle(head + Vector2(13, -6) * sc, 5.0 * sc, Color.WHITE)
			draw_line(head + Vector2(-22, -26) * sc, head + Vector2(-5, -19) * sc, Color("#2b2b2b"), 5.0 * sc)
			draw_line(head + Vector2(22, -26) * sc, head + Vector2(5, -19) * sc, Color("#2b2b2b"), 5.0 * sc)
		draw_arc(head + Vector2(0, 12) * sc, 15.0 * sc, 0.1 * PI, 0.9 * PI, 12, Color("#8a3324"), 5.0 * sc)
		# hat (flies off when hit)
		var hat_off := Vector2.ZERO
		if hit:
			hat_off = Vector2(70.0 * hit_t, -120.0 * hit_t + 190.0 * hit_t * hit_t) * sc
		var hat_c := head + Vector2(0, -30) * sc + hat_off
		var hat_col := Color("#2b2b2b") if kind == "bandit" else Color("#ffb703")
		rr(Rect2(hat_c + Vector2(-52, -6) * sc, Vector2(104, 13) * sc), hat_col, 6.0 * sc)
		draw_colored_polygon(PackedVector2Array([
			hat_c + Vector2(-30, -4) * sc, hat_c + Vector2(-24, -40) * sc,
			hat_c + Vector2(24, -40) * sc, hat_c + Vector2(30, -4) * sc,
		]), hat_col)
		rr(Rect2(hat_c + Vector2(-29, -16) * sc, Vector2(58, 10) * sc), Color("#e63946") if kind == "bandit" else Color("#8a3324"), 4.0 * sc)

func _draw_cover(sp: Dictionary) -> void:
	var p: Vector2 = sp["p"]
	var sc := float(sp["sc"]) * S
	match str(sp["cover"]):
		"roof":
			rr(Rect2(p.x - 78.0 * sc, p.y - 6.0 * sc, 156.0 * sc, 34.0 * sc), Color("#8a5a33"), 6.0 * sc)
			rr(Rect2(p.x - 78.0 * sc, p.y - 6.0 * sc, 156.0 * sc, 10.0 * sc), Color("#a9713f"), 5.0 * sc)
		"window":
			rr(Rect2(p.x - 62.0 * sc, p.y - 4.0 * sc, 124.0 * sc, 20.0 * sc), Color("#6b4226"), 5.0 * sc)
			rr(Rect2(p.x - 56.0 * sc, p.y + 14.0 * sc, 112.0 * sc, 66.0 * sc), Color("#9c6642"), 4.0 * sc)
		"door":
			rr(Rect2(p.x - 66.0 * sc, p.y - 2.0 * sc, 132.0 * sc, 18.0 * sc), Color("#6b4226"), 5.0 * sc)
			rr(Rect2(p.x - 60.0 * sc, p.y + 14.0 * sc, 120.0 * sc, 60.0 * sc), Color("#7f4f24"), 4.0 * sc)
		"barrel":
			var top := p.y - 58.0 * sc
			draw_colored_polygon(PackedVector2Array([
				Vector2(p.x - 46.0 * sc, top), Vector2(p.x + 46.0 * sc, top),
				Vector2(p.x + 54.0 * sc, p.y + 26.0 * sc), Vector2(p.x - 54.0 * sc, p.y + 26.0 * sc),
			]), Color("#9c6642"))
			for i in 3:
				var yy := top + (18.0 + float(i) * 26.0) * sc
				draw_line(Vector2(p.x - 50.0 * sc, yy), Vector2(p.x + 50.0 * sc, yy), Color("#5e503f"), 6.0 * sc)
			var lid := PackedVector2Array()
			for i in 21:
				var a := TAU * float(i) / 20.0
				lid.append(Vector2(p.x + cos(a) * 46.0 * sc, top + sin(a) * 11.0 * sc))
			draw_colored_polygon(lid, Color("#b07d4f"))

func draw_emblem(c: Vector2, r: float) -> void:
	# sheriff star badge + hat
	var star := PackedVector2Array()
	for i in 11:
		var a := -PI / 2.0 + float(i) * PI / 5.0
		var rad := r * (0.92 if i % 2 == 0 else 0.42)
		star.append(c + Vector2(cos(a), sin(a)) * rad)
	draw_colored_polygon(star, Color("#ffd60a"))
	draw_circle(c, r * 0.3, Color("#ffb703"))
	text_center("★", c, r * 0.4, Color("#8a3324"), r)
	rr(Rect2(c + Vector2(-r * 0.95, -r * 1.02), Vector2(r * 1.9, r * 0.2)), Color("#2b2b2b"), r * 0.09)
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-r * 0.52, -r * 0.95), c + Vector2(-r * 0.4, -r * 1.45),
		c + Vector2(r * 0.4, -r * 1.45), c + Vector2(r * 0.52, -r * 0.95),
	]), Color("#2b2b2b"))

func game_draw() -> void:
	# desert backdrop: mesas, sun, ground
	draw_circle(Vector2(W * 0.93, H * 0.16), 46.0 * S, Color(1, 0.85, 0.45, 0.95))
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, H * 0.62), Vector2(0, H * 0.4), Vector2(W * 0.07, H * 0.4),
		Vector2(W * 0.11, H * 0.62),
	]), Color("#a44a3f"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(W, H * 0.62), Vector2(W, H * 0.36), Vector2(W * 0.94, H * 0.36),
		Vector2(W * 0.9, H * 0.62),
	]), Color("#a44a3f"))
	draw_rect(Rect2(0, H * 0.82, W, H * 0.18), Color("#d9a05b"))
	draw_rect(Rect2(0, H * 0.82, W, 8.0 * S), Color("#b07d4f"))
	for i in 12:
		draw_circle(Vector2(fmod(float(i) * 173.0 * S, W), H * (0.88 + 0.03 * float(i % 3))), 5.0 * S, Color(0, 0, 0, 0.12))
	# saloon building
	var bx := W * 0.1
	var bw := W * 0.8
	var by := H * 0.2
	var bh := H * 0.62
	rr(Rect2(bx, by, bw, bh), Color("#c08552"), 10.0 * S)
	for i in 9:
		draw_line(Vector2(bx, by + float(i) * bh / 8.0), Vector2(bx + bw, by + float(i) * bh / 8.0), Color(0, 0, 0, 0.1), 3.0 * S)
	# false-front top + sign
	rr(Rect2(bx - 14.0 * S, by - 34.0 * S, bw + 28.0 * S, 44.0 * S), Color("#8a5a33"), 8.0 * S)
	rr(Rect2(W * 0.5 - 190.0 * S, by - 30.0 * S, 380.0 * S, 58.0 * S), Color("#5e3a1e"), 10.0 * S, Color("#ffd60a"), 3)
	text_center("★ SALOON ★", Vector2(W * 0.5, by - 1.0 * S), 40.0 * S, Color("#ffd60a"), 380.0 * S)
	# window holes + door hole
	for sp in spots:
		var p: Vector2 = sp["p"]
		var sc := float(sp["sc"]) * S
		match str(sp["cover"]):
			"window":
				rr(Rect2(p.x - 56.0 * sc, p.y - 128.0 * sc, 112.0 * sc, 132.0 * sc), Color("#2e1c12"), 8.0 * sc, Color("#6b4226"), 5)
				draw_line(Vector2(p.x, p.y - 128.0 * sc), Vector2(p.x, p.y + 4.0 * sc), Color("#6b4226"), 6.0 * sc)
			"door":
				rr(Rect2(p.x - 60.0 * sc, p.y - 150.0 * sc, 120.0 * sc, 154.0 * sc), Color("#2e1c12"), 8.0 * sc, Color("#6b4226"), 5)
	# porch awning between floors
	rr(Rect2(bx - 20.0 * S, H * 0.555, bw + 40.0 * S, 26.0 * S), Color("#8a3324"), 8.0 * S)
	for i in 10:
		var px := bx + float(i) * bw / 9.0
		draw_circle(Vector2(px, H * 0.555 + 26.0 * S), 13.0 * S, Color("#8a3324"))
	for px_i in [0.12, 0.88]:
		var px: float = px_i
		rr(Rect2(W * px - 9.0 * S, H * 0.58, 18.0 * S, H * 0.24), Color("#6b4226"), 6.0 * S)
	# characters then covers (sorted back-to-front by sill y)
	var order: Array = []
	for i in spots.size():
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		return Vector2(spots[a]["p"]).y < Vector2(spots[b]["p"]).y)
	for oi in order:
		_draw_character(spots[int(oi)])
	for oi in order:
		_draw_cover(spots[int(oi)])
	# cacti
	for cx_i in [0.045, 0.955]:
		var cx: float = cx_i
		var base := Vector2(W * cx, H * 0.9)
		rr(Rect2(base + Vector2(-13, -110) * S, Vector2(26, 110) * S), Color("#2a9d4f"), 13.0 * S)
		rr(Rect2(base + Vector2(-44, -84) * S, Vector2(20, 52) * S), Color("#2a9d4f"), 10.0 * S)
		rr(Rect2(base + Vector2(24, -70) * S, Vector2(20, 44) * S), Color("#2a9d4f"), 10.0 * S)
		draw_circle(base + Vector2(0, -116) * S, 9.0 * S, Color("#ff8fab"))
	# shot flash starburst
	if flash_t > 0.0:
		var star := PackedVector2Array()
		for i in 13:
			var a := float(i) * TAU / 12.0
			var rad := (34.0 if i % 2 == 0 else 13.0) * S
			star.append(flash_pos + Vector2(cos(a), sin(a)) * rad)
		draw_colored_polygon(star, Color(1, 0.9, 0.4, clampf(flash_t / 0.16, 0.0, 1.0)))
		draw_circle(flash_pos, 7.0 * S, Color.WHITE)
	# HUD
	hud("SCORE %d" % score, "BANDITS %d/%d" % [tagged, quota])
	# timer bar
	var tbar := Rect2(W * 0.5 - 190.0 * S, top_y() + 64.0 * S, 380.0 * S, 26.0 * S)
	rr(tbar, Color(0, 0, 0, 0.45), 13.0 * S, Color(1, 1, 1, 0.35), 1)
	var tfrac := clampf(time_left / 50.0, 0.0, 1.0)
	rr(Rect2(tbar.position + Vector2(3, 3) * S, Vector2((tbar.size.x - 6.0 * S) * tfrac, tbar.size.y - 6.0 * S)), Color("#ffd60a") if time_left > 10.0 else Color("#ff6b6b"), 10.0 * S)
	text_center("%ds" % int(ceil(time_left)), tbar.get_center(), 20.0 * S, Color("#4a2c20"), tbar.size.x)
	# hearts + streak
	var hearts_txt := ""
	for i in 3:
		hearts_txt += "♥" if i < lives else "♡"
	text_left(hearts_txt, Vector2(margin(), top_y() + 92.0 * S), 36.0 * S, Color("#ff8fab"))
	if streak >= 2:
		text_right("STREAK x%d" % streak, Vector2(W - margin(), top_y() + 92.0 * S), 28.0 * S, Color("#ffd60a"))
	# bullets bottom-left
	for i in MAX_BULLETS:
		var bp := Vector2(margin() + 18.0 * S + float(i) * 34.0 * S, bottom_y() - 30.0 * S)
		var loaded := i < bullets
		rr(Rect2(bp + Vector2(-9, -24) * S, Vector2(18, 34) * S), Color("#ffb703") if loaded else Color(1, 1, 1, 0.22), 7.0 * S)
		draw_colored_polygon(PackedVector2Array([
			bp + Vector2(-9, -24) * S, bp + Vector2(9, -24) * S, bp + Vector2(0, -40) * S,
		]), Color("#e8e8e8") if loaded else Color(1, 1, 1, 0.22))
	if reloading > 0.0:
		text_left("RELOADING…", Vector2(margin() + 230.0 * S, bottom_y() - 30.0 * S), 26.0 * S, Color.WHITE)
	# reload button
	var rrect_btn := Rect2(W - margin() - 220.0 * S, bottom_y() - 84.0 * S, 220.0 * S, 76.0 * S)
	add_button("reload", rrect_btn, "RELOAD" if bullets < MAX_BULLETS else "LOADED", col("accent") if bullets < MAX_BULLETS else Color(0.45, 0.45, 0.5, 0.85), Color.WHITE, 32.0)
