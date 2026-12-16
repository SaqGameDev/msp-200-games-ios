extends "res://scripts/framework.gd"
# Fishing Lake Catch — timing cast, steer the sinking hook, reel with a tension meter.

# name, colour, belly, value, size, speed factor, depth band (0 shallow .. 1 deep)
const SPECIES := [
	["Sunny Perch", Color("#ffb703"), Color("#ffe8a3"), 40, 0.8, 1.0, 0.25],
	["Bluegill", Color("#4dabf7"), Color("#cfeaff"), 55, 0.85, 1.1, 0.4],
	["Rainbow Trout", Color("#ff8fab"), Color("#ffe3ec"), 90, 1.05, 1.25, 0.55],
	["Fat Catfish", Color("#7a8b99"), Color("#d7dee5"), 130, 1.35, 0.8, 0.85],
	["Golden Koi", Color("#ffd60a"), Color("#fff3b0"), 300, 1.0, 1.6, 0.65],
]

var phase: String = "ready" # ready, casting, sinking, reeling, message
var fishes: Array = [] # {p,dir,species,phase}
var junks: Array = [] # {p,kind} boot / can / weed clump on the lake bed
var casts_left: int = 8
var quota: int = 4
var caught: int = 0
var time_left: float = 90.0
var cast_power: float = 0.5
var cast_dir: float = 1.0
var hook_pos := Vector2.ZERO
var hook_vel := Vector2.ZERO
var hooked: int = -1 # index into fishes, -2 = junk
var reel_progress: float = 0.0
var tension: float = 0.3
var struggle: float = 0.0
var msg_timer: float = 0.0
var msg_text: String = ""
var sink_time: float = 0.0
var ended: bool = false
var total_score: int = 0
var streak: int = 0

func config() -> Dictionary:
	return {
		"title": "Fishing Lake Catch",
		"tagline": "Cast, hook and reel in a full creel!",
		"howto": "Tap CAST when the power meter is where you want it — stronger casts land farther out, where the big fish swim. As the hook sinks, drag or use the arrows to steer it toward a fish's mouth.\n\nOnce hooked, tap REEL in rhythm: reeling pulls the fish in but raises line tension, and the fish's struggles spike it further. If tension hits the red, the line snaps! Ease off to let tension fall.\n\nFill your quota before your casts or time run out. Golden Koi are worth a fortune — but old boots and tin cans waste a cast. Every fish is released with a splash and a smile.",
		"seed": 3707, "sfx_base": 523.3,
		"music_notes": [392.0, 493.9, 587.3, 493.9, 659.3, 587.3],
		"palette": {"bg_top": Color("#aee7ff"), "bg_bottom": Color("#0b6fa4"), "accent": Color("#ff8a3d"), "accent2": Color("#ffd60a"), "panel": Color("#083b5c")},
	}

func water_y() -> float:
	return H * 0.30

func bed_y() -> float:
	return H * 0.90

func rod_tip() -> Vector2:
	return Vector2(W * 0.30, water_y() - 150.0 * S)

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r, Color("#bfeaff"))
	draw_rect(Rect2(c + Vector2(-r, r * 0.1), Vector2(r * 2.0, r * 0.9)), Color("#1282b8"))
	draw_rect(Rect2(c + Vector2(-r, r * 0.1), Vector2(r * 2.0, r * 0.08)), Color("#7fd4f2"))
	_draw_fish(c + Vector2(r * 0.15, r * 0.52), r * 0.62, 1.0, 4, 0.0)
	_draw_fish(c + Vector2(-r * 0.45, r * 0.78), r * 0.42, -1.0, 0, 2.0)
	# rod + line + bobber
	draw_line(c + Vector2(-r * 0.95, -r * 0.15), c + Vector2(r * 0.35, -r * 0.95), Color("#8a5a33"), r * 0.07)
	draw_line(c + Vector2(r * 0.35, -r * 0.95), c + Vector2(r * 0.35, r * 0.12), Color(1, 1, 1, 0.85), r * 0.03)
	draw_circle(c + Vector2(r * 0.35, r * 0.14), r * 0.13, Color("#e63946"))
	draw_circle(c + Vector2(r * 0.35, r * 0.08), r * 0.09, Color.WHITE)

func game_start() -> void:
	if level == 1:
		total_score = 0
	score = total_score
	phase = "ready"
	ended = false
	caught = 0
	streak = 0
	quota = 3 + mini(level, 6)
	casts_left = quota + 5
	time_left = 95.0
	hooked = -1
	cast_power = 0.5
	cast_dir = 1.0
	hook_pos = rod_tip() + Vector2(26.0 * S, 60.0 * S)
	var r := RandomNumberGenerator.new()
	r.seed = 3707 + level * 733
	fishes.clear()
	var n_fish := 7 + mini(level, 5)
	for i in n_fish:
		fishes.append(_make_fish(r, true))
	junks.clear()
	var n_junk := 2 + mini(level, 5)
	for i in n_junk:
		junks.append({"p": Vector2(r.randf_range(0.18, 0.94) * W, bed_y() - 16.0 * S), "kind": r.randi_range(0, 2)})
	set_hint("Tap CAST at the right power, then steer the hook!")

func _make_fish(r: RandomNumberGenerator, anywhere: bool) -> Dictionary:
	var roll := r.randf()
	var sp := 0
	var golden_chance := 0.05 + float(mini(level, 6)) * 0.012
	if roll < golden_chance:
		sp = 4
	elif roll < 0.22:
		sp = 3
	elif roll < 0.48:
		sp = 2
	elif roll < 0.74:
		sp = 1
	var depth: float = float(SPECIES[sp][6]) + r.randf_range(-0.12, 0.12)
	var y := lerpf(water_y() + 70.0 * S, bed_y() - 60.0 * S, clampf(depth, 0.05, 0.95))
	var dir := 1.0 if r.randf() < 0.5 else -1.0
	var x := r.randf_range(0.12, 0.95) * W if anywhere else (-70.0 * S if dir > 0.0 else W + 70.0 * S)
	return {"p": Vector2(x, y), "dir": dir, "species": sp, "phase": r.randf() * TAU, "base_y": y}

func _fish_speed(f: Dictionary) -> float:
	var sp: Array = SPECIES[int(f["species"])]
	return (52.0 + float(mini(level, 8)) * 7.0) * float(sp[5]) * S

func _cast() -> void:
	if phase != "ready" or ended or casts_left <= 0:
		return
	casts_left -= 1
	phase = "casting"
	var target_x := lerpf(W * 0.34, W * 0.94, cast_power)
	hook_pos = rod_tip()
	hook_vel = Vector2((target_x - rod_tip().x) * 1.55, -330.0 * S - cast_power * 160.0 * S)
	play_sfx("shoot", 1.3)

func _reel_tap() -> void:
	if phase != "reeling":
		return
	reel_progress += 0.075
	tension += 0.16
	play_sfx("click", 1.5)
	if tension >= 1.0:
		_line_snaps()

func game_button(id: String) -> bool:
	match id:
		"cast":
			_cast()
			return true
		"reel":
			_reel_tap()
			return true
		"left":
			_steer(-1.0)
			return true
		"right":
			_steer(1.0)
			return true
	return false

func _steer(dir: float) -> void:
	if phase == "sinking":
		hook_pos.x = clampf(hook_pos.x + dir * 46.0 * S, 30.0 * S, W - 30.0 * S)
		play_sfx("click", 0.9)

func game_press(pos: Vector2) -> void:
	if phase == "sinking":
		hook_pos.x = clampf(pos.x, 30.0 * S, W - 30.0 * S)

func game_drag(pos: Vector2, _relative: Vector2) -> void:
	if phase == "sinking":
		hook_pos.x = clampf(pos.x, 30.0 * S, W - 30.0 * S)

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	match k:
		KEY_SPACE, KEY_ENTER:
			if phase == "ready":
				_cast()
			elif phase == "reeling":
				_reel_tap()
		KEY_LEFT, KEY_A:
			_steer(-1.0)
		KEY_RIGHT, KEY_D:
			_steer(1.0)

func _show_message(t: String) -> void:
	msg_text = t
	msg_timer = 1.6
	phase = "message"

func _line_snaps() -> void:
	play_sfx("hit", 1.6)
	add_shake(5.0)
	streak = 0
	if hooked >= 0 and hooked < fishes.size():
		var f: Dictionary = fishes[hooked]
		burst(Vector2(f["p"]), Color("#bfeaff"), 16, 220.0)
		f["dir"] = -float(f["dir"])
	hooked = -1
	_show_message("The line snapped! Reel more gently...")
	set_hint("Ease off when tension climbs into the red")

func _land_catch() -> void:
	if hooked == -2:
		play_sfx("splash", 0.8)
		streak = 0
		var penalty := 25
		total_score = maxi(0, total_score - penalty)
		score = total_score
		_show_message("Just old junk... -" + str(penalty))
		set_hint("Avoid boots and cans on the lake bed!")
		hooked = -1
		return
	if hooked < 0 or hooked >= fishes.size():
		hooked = -1
		phase = "ready"
		return
	var f: Dictionary = fishes[hooked]
	var sp: Array = SPECIES[int(f["species"])]
	streak += 1
	var gain := int(sp[3]) + (streak - 1) * 15
	total_score += gain
	score = total_score
	caught += 1
	play_sfx("coin", 1.1)
	play_sfx("splash", 1.2)
	burst(Vector2(W * 0.24, water_y() - 40.0 * S), col("accent2"), 22, 280.0)
	floater(Vector2(W * 0.3, water_y() - 110.0 * S), "+" + str(gain), col("accent2"))
	_show_message(str(sp[0]) + " caught! " + str(caught) + "/" + str(quota))
	# replace the caught fish with a fresh one swimming in
	var r := RandomNumberGenerator.new()
	r.seed = int(time * 1000.0) + caught * 31 + level
	fishes[hooked] = _make_fish(r, false)
	hooked = -1

func _check_end() -> void:
	if ended:
		return
	if caught >= quota:
		ended = true
		var bonus := casts_left * 30 + int(time_left) * 2
		total_score += bonus
		score = total_score
		finish_game(true, "Creel full with " + str(caught) + " fish! Spare casts and time bonus +" + str(bonus) + ". Every fish swims free again.", "Quota Caught!")
	elif casts_left <= 0 or time_left <= 0.0:
		ended = true
		var why := "Out of casts" if casts_left <= 0 else "The sun has set"
		finish_game(false, why + " with " + str(caught) + " of " + str(quota) + " fish. Steer the hook to a mouth, then reel in gentle rhythm.", "The Lake Wins...")

func game_update(delta: float) -> void:
	if ended:
		return
	time_left = maxf(0.0, time_left - delta)
	# fish swim
	for i in fishes.size():
		var f: Dictionary = fishes[i]
		if i == hooked and phase == "reeling":
			continue
		var p: Vector2 = f["p"]
		p.x += float(f["dir"]) * _fish_speed(f) * delta
		p.y = float(f["base_y"]) + sin(time * 1.7 + float(f["phase"])) * 12.0 * S
		if p.x < -90.0 * S:
			p.x = W + 80.0 * S
		elif p.x > W + 90.0 * S:
			p.x = -80.0 * S
		f["p"] = p
	match phase:
		"ready":
			cast_power += cast_dir * delta * (0.85 + float(mini(level, 6)) * 0.07)
			if cast_power > 1.0:
				cast_power = 1.0
				cast_dir = -1.0
			elif cast_power < 0.05:
				cast_power = 0.05
				cast_dir = 1.0
			hook_pos = rod_tip() + Vector2(26.0 * S, 60.0 * S + sin(time * 2.4) * 5.0 * S)
		"casting":
			hook_vel.y += 780.0 * S * delta
			hook_pos += hook_vel * delta
			if hook_pos.y >= water_y() + 6.0 * S and hook_vel.y > 0.0:
				hook_pos.y = water_y() + 8.0 * S
				phase = "sinking"
				sink_time = 0.0
				play_sfx("splash")
				burst(hook_pos, Color("#dff6ff"), 14, 180.0)
		"sinking":
			sink_time += delta
			hook_pos.y += (86.0 + float(mini(level, 6)) * 5.0) * S * delta
			hook_pos.x += sin(time * 2.2) * 9.0 * S * delta
			# bite check: near a fish mouth
			for i in fishes.size():
				var f: Dictionary = fishes[i]
				var mouth: Vector2 = Vector2(f["p"]) + Vector2(float(f["dir"]) * 34.0 * S * float(SPECIES[int(f["species"])][4]), 0)
				if hook_pos.distance_to(mouth) < 34.0 * S:
					hooked = i
					phase = "reeling"
					reel_progress = 0.0
					tension = 0.3
					struggle = rng.randf_range(0.6, 1.4)
					play_sfx("pop", 1.4)
					burst(hook_pos, Color("#ffffff"), 12, 170.0)
					set_hint("Hooked! Tap REEL gently — watch the tension!")
					break
			if phase == "sinking":
				for j in junks:
					if hook_pos.distance_to(Vector2(j["p"])) < 36.0 * S:
						hooked = -2
						phase = "reeling"
						reel_progress = 0.0
						tension = 0.25
						play_sfx("hit", 0.7)
						set_hint("Something heavy... reel it in?")
						break
			if phase == "sinking" and hook_pos.y >= bed_y() - 14.0 * S:
				play_sfx("splash", 0.7)
				streak = 0
				_show_message("Nothing biting down there...")
		"reeling":
			# tension eases off, struggles spike it
			tension = maxf(0.08, tension - delta * 0.42)
			struggle -= delta
			if struggle <= 0.0:
				struggle = rng.randf_range(0.8, 1.9)
				if hooked >= 0:
					var sp: Array = SPECIES[int(fishes[hooked]["species"])]
					tension += 0.13 * float(sp[5]) + float(mini(level, 6)) * 0.012
					play_sfx("splash", 1.5)
					if tension >= 1.0:
						_line_snaps()
			if phase == "reeling":
				reel_progress = maxf(0.0, reel_progress - delta * 0.012)
				var anchor := Vector2(W * 0.24, water_y() - 30.0 * S)
				if hooked >= 0 and hooked < fishes.size():
					var f: Dictionary = fishes[hooked]
					var start_p: Vector2 = f["p"]
					# fish is pulled toward the dock as progress grows; darting sideways
					var dart := sin(time * 5.0 + float(f["phase"])) * 46.0 * S * (1.0 - reel_progress)
					var target := anchor + Vector2(dart, 60.0 * S)
					f["p"] = start_p.lerp(target, clampf(delta * (0.35 + reel_progress * 1.6), 0.0, 1.0))
					hook_pos = Vector2(f["p"]) + Vector2(float(f["dir"]) * 30.0 * S, 0)
				elif hooked == -2:
					hook_pos = hook_pos.lerp(anchor + Vector2(0, 50.0 * S), clampf(delta * (0.3 + reel_progress * 1.4), 0.0, 1.0))
				if reel_progress >= 1.0:
					_land_catch()
		"message":
			msg_timer -= delta
			hook_pos = rod_tip() + Vector2(26.0 * S, 60.0 * S)
			if msg_timer <= 0.0:
				phase = "ready"
				_check_end()
	if phase == "ready":
		_check_end()

func setup_demo() -> void:
	total_score = 460
	score = 460
	caught = 2
	casts_left = 5
	time_left = 64.0
	# Put a trout on the hook mid-reel, tension in the safe zone.
	var best_i := 0
	for i in fishes.size():
		if int(fishes[i]["species"]) == 2:
			best_i = i
			break
	hooked = best_i
	phase = "reeling"
	reel_progress = 0.45
	tension = 0.52
	struggle = 2.5
	var f: Dictionary = fishes[best_i]
	f["p"] = Vector2(W * 0.64, H * 0.62)
	f["dir"] = -1.0
	hook_pos = Vector2(f["p"]) + Vector2(-30.0 * S, 0)

# ---------- drawing ----------
func _draw_fish(c: Vector2, size: float, dir: float, species: int, ph: float) -> void:
	var sp: Array = SPECIES[species]
	var body: Color = sp[1]
	var belly: Color = sp[2]
	var wag := sin(time * 7.0 + ph) * 0.16
	# tail
	var tail_base := c + Vector2(-dir * size * 0.52, 0)
	draw_colored_polygon(PackedVector2Array([
		tail_base,
		c + Vector2(-dir * size * 0.95, -size * (0.34 + wag)),
		c + Vector2(-dir * size * 0.88, size * (0.34 - wag))]), Color(body, 0.85))
	# body: layered ellipses via circles along spine
	for t in [0.0, 0.22, 0.44, 0.64]:
		var xoff := lerpf(-0.34, 0.38, t) * size * dir
		var rad := size * (0.30 + 0.16 * sin(t * PI))
		draw_circle(c + Vector2(xoff, 0), rad, body)
	draw_circle(c + Vector2(dir * size * 0.08, size * 0.16), size * 0.30, belly)
	draw_circle(c + Vector2(dir * size * 0.34, size * 0.10), size * 0.22, belly)
	# dorsal fin + stripes for trout/perch
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-dir * size * 0.18, -size * 0.34),
		c + Vector2(dir * size * 0.12, -size * 0.58),
		c + Vector2(dir * size * 0.30, -size * 0.30)]), Color(body, 0.8))
	if species == 0 or species == 2:
		for i in 3:
			var sx := c.x + dir * size * (-0.18 + float(i) * 0.2)
			draw_line(Vector2(sx, c.y - size * 0.3), Vector2(sx + dir * size * 0.05, c.y + size * 0.3), Color(0, 0, 0, 0.18), size * 0.09)
	if species == 4:
		draw_arc(c, size * 0.62, 0, TAU, 26, Color(1, 0.84, 0.1, 0.55 + 0.3 * sin(time * 4.0)), 3.0 * S)
	# eye + mouth
	draw_circle(c + Vector2(dir * size * 0.42, -size * 0.12), size * 0.10, Color.WHITE)
	draw_circle(c + Vector2(dir * size * 0.45, -size * 0.12), size * 0.055, Color("#1d2733"))
	draw_arc(c + Vector2(dir * size * 0.52, size * 0.08), size * 0.11, -0.9, 0.9, 10, Color(0, 0, 0, 0.35), 3.0 * S)

func _draw_junk(c: Vector2, kind: int) -> void:
	match kind:
		0: # old boot
			rr(Rect2(c + Vector2(-16, -42) * S, Vector2(30, 44) * S), Color("#6b4a2f"), 6.0 * S)
			rr(Rect2(c + Vector2(-16, -6) * S, Vector2(52, 20) * S), Color("#7a5638"), 8.0 * S)
			rr(Rect2(c + Vector2(-18, 10) * S, Vector2(58, 9) * S), Color("#4c3421"), 4.0 * S)
			draw_circle(c + Vector2(2, -30) * S, 6.0 * S, Color("#8fae6b"))
		1: # tin can
			rr(Rect2(c + Vector2(-17, -34) * S, Vector2(34, 42) * S), Color("#b9c4cc"), 5.0 * S)
			rr(Rect2(c + Vector2(-17, -22) * S, Vector2(34, 16) * S), Color("#e63946"), 3.0 * S)
			draw_arc(c + Vector2(0, -34) * S, 15.0 * S, PI, TAU, 12, Color("#8d99a3"), 4.0 * S)
		_: # weed tangle
			for i in 5:
				var bx := c.x + float(i - 2) * 13.0 * S
				var sway := sin(time * 1.8 + float(i)) * 7.0 * S
				draw_line(Vector2(bx, c.y + 14.0 * S), Vector2(bx + sway, c.y - 44.0 * S), Color("#2e7d4f"), 7.0 * S)

func game_draw() -> void:
	# sky, sun, hills, trees
	draw_circle(Vector2(W * 0.82, H * 0.13), 42.0 * S, Color("#ffe873"))
	draw_circle(Vector2(W * 0.82, H * 0.13), 58.0 * S, Color(1, 0.9, 0.4, 0.3))
	for i in 3:
		var cx := W * (0.2 + 0.3 * float(i)) + sin(time * 0.3 + float(i) * 2.0) * 12.0 * S
		for o in [Vector2(0, 0), Vector2(38, 7), Vector2(-38, 9)]:
			draw_circle(Vector2(cx, H * 0.11) + o * S, 21.0 * S, Color(1, 1, 1, 0.85))
	draw_circle(Vector2(W * 0.95, water_y() + 30.0 * S), 150.0 * S, Color("#6aa84f"))
	draw_circle(Vector2(W * 0.55, water_y() + 55.0 * S), 130.0 * S, Color("#7ab648"))
	for tx in [0.62, 0.78, 0.92]:
		var base := Vector2(W * tx, water_y() - 6.0 * S)
		draw_rect(Rect2(base + Vector2(-6, -44) * S, Vector2(12, 46) * S), Color("#7a4c2a"))
		draw_circle(base + Vector2(0, -66) * S, 34.0 * S, Color("#3d8b4f"))
		draw_circle(base + Vector2(-24, -48) * S, 24.0 * S, Color("#4da35e"))
		draw_circle(base + Vector2(24, -48) * S, 24.0 * S, Color("#357a44"))
	# water body with depth bands
	var bands := 9
	for i in bands:
		var y0 := lerpf(water_y(), bed_y() + 40.0 * S, float(i) / float(bands))
		var y1 := lerpf(water_y(), bed_y() + 40.0 * S, float(i + 1) / float(bands))
		draw_rect(Rect2(0, y0, W, y1 - y0 + 2.0), Color("#2ea3d8").lerp(Color("#083b5c"), float(i) / float(bands - 1)))
	draw_rect(Rect2(0, water_y() - 4.0 * S, W, 9.0 * S), Color("#aee7ff"))
	for i in 10:
		var wx: float = fmod(float(i) * 113.0 * S + time * 30.0 * S, W)
		draw_arc(Vector2(wx, water_y() + 16.0 * S + float(i % 3) * 12.0 * S), 16.0 * S, PI * 1.1, PI * 1.9, 12, Color(1, 1, 1, 0.45), 3.0 * S)
	# light rays + bubbles + bed
	for i in 4:
		var rx := W * (0.18 + 0.22 * float(i))
		draw_colored_polygon(PackedVector2Array([Vector2(rx, water_y()), Vector2(rx + 46.0 * S, water_y()), Vector2(rx + 110.0 * S, bed_y()), Vector2(rx + 30.0 * S, bed_y())]), Color(1, 1, 1, 0.05))
	draw_rect(Rect2(0, bed_y(), W, H - bed_y()), Color("#c9b183"))
	draw_rect(Rect2(0, bed_y(), W, 10.0 * S), Color("#e0cb9e"))
	var br := RandomNumberGenerator.new()
	br.seed = 99
	for i in 26:
		var bx := br.randf() * W
		var by := bed_y() + 40.0 * S - fmod(br.randf() * 500.0 * S + time * (14.0 + br.randf() * 22.0) * S, bed_y() - water_y())
		if by > water_y() + 20.0 * S:
			draw_arc(Vector2(bx, by), br.randf_range(3.0, 7.0) * S, 0, TAU, 12, Color(1, 1, 1, 0.4), 2.0 * S)
	for i in 9:
		var wx2 := W * (0.06 + 0.11 * float(i))
		var sway := sin(time * 1.6 + float(i) * 1.3) * 9.0 * S
		draw_line(Vector2(wx2, bed_y() + 6.0 * S), Vector2(wx2 + sway, bed_y() - (52.0 + float(i % 3) * 22.0) * S), Color("#2e7d4f", 0.8), 7.0 * S)
	for j in junks:
		_draw_junk(Vector2(j["p"]), int(j["kind"]))
	# fish
	for i in fishes.size():
		var f: Dictionary = fishes[i]
		var sp: Array = SPECIES[int(f["species"])]
		_draw_fish(Vector2(f["p"]), 52.0 * S * float(sp[4]), float(f["dir"]), int(f["species"]), float(f["phase"]))
	# dock + fisher silhouette + rod
	var dock_y := water_y() - 26.0 * S
	rr(Rect2(-10.0 * S, dock_y, W * 0.34, 20.0 * S), Color("#8a5a33"), 6.0 * S)
	for i in 4:
		draw_rect(Rect2(float(i) * W * 0.085, dock_y, 4.0 * S, 20.0 * S), Color("#6e4525"))
	for px in [0.05, 0.28]:
		draw_rect(Rect2(W * px, dock_y + 14.0 * S, 14.0 * S, 70.0 * S), Color("#6e4525"))
	var fisher := Vector2(W * 0.17, dock_y)
	draw_circle(fisher + Vector2(0, -118) * S, 21.0 * S, Color("#f2c79b"))
	rr(Rect2(fisher + Vector2(-27, -146) * S, Vector2(54, 14) * S), Color("#e8c97a"), 7.0 * S)
	rr(Rect2(fisher + Vector2(-19, -152) * S, Vector2(38, 18) * S), Color("#d9b45f"), 8.0 * S)
	rr(Rect2(fisher + Vector2(-20, -98) * S, Vector2(40, 62) * S), Color("#e63946"), 12.0 * S)
	draw_line(fisher + Vector2(-8, -36) * S, fisher + Vector2(-16, 0) * S, Color("#34506e"), 15.0 * S)
	draw_line(fisher + Vector2(12, -36) * S, fisher + Vector2(26, -2) * S, Color("#34506e"), 15.0 * S)
	draw_line(fisher + Vector2(14, -84) * S, fisher + Vector2(52, -62) * S, Color("#f2c79b"), 12.0 * S)
	var bend := 0.0
	if phase == "reeling":
		bend = tension * 34.0 * S
	var tip := rod_tip() + Vector2(0, bend)
	draw_line(fisher + Vector2(40, -66) * S, tip, Color("#6e4525"), 6.0 * S)
	# creel bucket with caught fish tails
	var bucket := Vector2(W * 0.055, dock_y - 6.0 * S)
	draw_colored_polygon(PackedVector2Array([bucket + Vector2(-30, -34) * S, bucket + Vector2(30, -34) * S, bucket + Vector2(23, 4) * S, bucket + Vector2(-23, 4) * S]), Color("#4dabf7"))
	rr(Rect2(bucket + Vector2(-32, -40) * S, Vector2(64, 12) * S), Color("#2b7fb8"), 6.0 * S)
	for i in mini(caught, 4):
		draw_colored_polygon(PackedVector2Array([bucket + Vector2(-18 + i * 12, -38) * S, bucket + Vector2(-24 + i * 12, -58) * S, bucket + Vector2(-8 + i * 12, -56) * S]), Color("#ffb703"))
	# line + bobber + hook
	var line_col := Color(1, 1, 1, 0.85)
	if phase == "reeling" and tension > 0.75:
		line_col = Color("#ff4757")
	var mid := (tip + hook_pos) / 2.0 + Vector2(0, (26.0 if phase != "reeling" else 4.0) * S)
	draw_line(tip, mid, line_col, 2.5 * S)
	draw_line(mid, hook_pos, line_col, 2.5 * S)
	if phase in ["ready", "casting"]:
		draw_circle(hook_pos, 11.0 * S, Color("#e63946"))
		draw_circle(hook_pos + Vector2(0, -5) * S, 7.0 * S, Color.WHITE)
	else:
		draw_arc(hook_pos + Vector2(0, 6) * S, 10.0 * S, PI * 0.9, PI * 2.15, 12, Color("#d7dee5"), 4.0 * S)
		draw_circle(hook_pos + Vector2(0, -8) * S, 6.0 * S, Color("#ff8fab"))
	if phase == "sinking":
		draw_arc(hook_pos, 30.0 * S + sin(time * 6.0) * 5.0 * S, 0, TAU, 24, Color(1, 1, 1, 0.35), 3.0 * S)
	# HUD
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	chip(Rect2(margin(), top_y() + 76.0 * S, 300.0 * S, 52.0 * S), "FISH " + str(caught) + "/" + str(quota) + "   CASTS " + str(casts_left), 25.0)
	var tcol := Color.WHITE if time_left > 20.0 else Color("#ff8a8a")
	chip(Rect2(W - margin() - 190.0 * S, top_y() + 76.0 * S, 190.0 * S, 52.0 * S), "TIME " + str(int(ceil(time_left))), 25.0)
	if streak >= 2:
		chip(Rect2(W / 2.0 - 105.0 * S, top_y() + 76.0 * S, 210.0 * S, 52.0 * S), "STREAK x" + str(streak), 25.0)
	# phase UI
	var btn_y := bottom_y() - 118.0 * S
	if phase == "ready":
		var meter := Rect2(W / 2.0 - 220.0 * S, btn_y - 64.0 * S, 440.0 * S, 30.0 * S)
		rr(meter, Color(0, 0, 0, 0.4), 15.0 * S)
		rr(Rect2(meter.position, Vector2(meter.size.x * cast_power, meter.size.y)), Color("#2ee66b").lerp(Color("#e63946"), cast_power), 15.0 * S)
		text_center("CAST POWER", Vector2(W / 2.0, meter.position.y - 24.0 * S), 26.0 * S, Color.WHITE, 300.0 * S)
		add_button("cast", Rect2(W / 2.0 - 170.0 * S, btn_y, 340.0 * S, 92.0 * S), "CAST!", col("accent"), Color.WHITE, 42.0)
	elif phase == "sinking":
		text_center("Steer the hook to a fish's mouth!", Vector2(W / 2.0, btn_y - 36.0 * S), 29.0 * S, Color.WHITE, W - 60.0 * S)
		add_button("left", Rect2(margin(), btn_y, 150.0 * S, 92.0 * S), "< LEFT", Color(0, 0, 0, 0.45), Color.WHITE, 30.0)
		add_button("right", Rect2(W - margin() - 150.0 * S, btn_y, 150.0 * S, 92.0 * S), "RIGHT >", Color(0, 0, 0, 0.45), Color.WHITE, 30.0)
	elif phase == "reeling":
		var tbar := Rect2(W / 2.0 - 240.0 * S, btn_y - 96.0 * S, 480.0 * S, 30.0 * S)
		rr(tbar, Color(0, 0, 0, 0.45), 15.0 * S)
		rr(Rect2(tbar.position + Vector2(tbar.size.x * 0.75, 0), Vector2(tbar.size.x * 0.25, tbar.size.y)), Color("#e63946", 0.75), 15.0 * S)
		var tfill := Color("#2ee66b") if tension < 0.55 else (Color("#ffd60a") if tension < 0.8 else Color("#ff4757"))
		rr(Rect2(tbar.position, Vector2(tbar.size.x * clampf(tension, 0.0, 1.0), tbar.size.y)), tfill, 15.0 * S)
		text_center("LINE TENSION", Vector2(W / 2.0, tbar.position.y - 24.0 * S), 26.0 * S, Color.WHITE, 340.0 * S)
		var pbar := Rect2(W / 2.0 - 240.0 * S, btn_y - 52.0 * S, 480.0 * S, 22.0 * S)
		rr(pbar, Color(0, 0, 0, 0.45), 11.0 * S)
		rr(Rect2(pbar.position, Vector2(pbar.size.x * clampf(reel_progress, 0.0, 1.0), pbar.size.y)), col("accent2"), 11.0 * S)
		add_button("reel", Rect2(W / 2.0 - 170.0 * S, btn_y, 340.0 * S, 92.0 * S), "REEL!", col("accent"), Color.WHITE, 42.0)
	elif phase == "message":
		var mrect := Rect2(W / 2.0 - 300.0 * S, btn_y - 30.0 * S, 600.0 * S, 84.0 * S)
		rr(mrect, Color(0, 0, 0, 0.55), 22.0 * S, Color(1, 1, 1, 0.3), 2)
		text_center(msg_text, mrect.get_center(), 33.0 * S, Color.WHITE, 560.0 * S)
