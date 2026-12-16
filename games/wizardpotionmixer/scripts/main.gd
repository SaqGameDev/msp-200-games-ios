extends "res://scripts/framework.gd"
# Wizard Potion Mixer — read the recipe scroll, tap the jars in exact order, brew!

const INGREDIENTS := [
	{"name": "Mushroom", "color": Color("#e63946"), "shape": "mushroom"},
	{"name": "Moonpetal", "color": Color("#9b5de5"), "shape": "flower"},
	{"name": "Pepper", "color": Color("#ff7b1c"), "shape": "pepper"},
	{"name": "Crystal", "color": Color("#38e1ff"), "shape": "crystal"},
	{"name": "Anise", "color": Color("#ffd60a"), "shape": "star"},
	{"name": "Mint", "color": Color("#2ee66b"), "shape": "leaf"},
	{"name": "Berries", "color": Color("#f15bb5"), "shape": "berries"},
	{"name": "Feather", "color": Color("#7fd4f7"), "shape": "feather"},
	{"name": "Shell", "color": Color("#ffb3c6"), "shape": "shell"},
	{"name": "Acorn", "color": Color("#e6a817"), "shape": "acorn"},
	{"name": "Gem", "color": Color("#4a7fff"), "shape": "gem"},
	{"name": "Root", "color": Color("#6a4a9e"), "shape": "root"},
]
const POTION_NAMES := ["Fizzwhiz", "Moonmelt", "Dragonbreath", "Starbubble", "Frogfriend", "Emberglow", "Mistwalker", "Gigglejuice"]

var recipe: Array = []
var progress: int = 0
var brewed: int = 0
var quota: int = 5
var hearts: int = 3
var streak: int = 0
var best_streak: int = 0
var timer: float = 24.0
var timer_total: float = 24.0
var potion_name: String = "Fizzwhiz"
var brew_color: Color = Color("#38e1ff")
var drops: Array = [] # {idx,p,t}
var fizzle_t: float = 0.0
var celebrate_t: float = 0.0
var last_wrong: int = -1
var wrong_flash_t: float = 0.0

func config() -> Dictionary:
	return {
		"title": "Wizard Potion Mixer",
		"tagline": "Follow the recipe — tap the jars in order!",
		"howto": "The recipe scroll shows the ingredients for this potion, in order. Tap the jars on the shelf in exactly that sequence to drop each one into the cauldron.\n\nA wrong ingredient fizzles, costs a heart and burns 4 seconds. Running out of time also costs a heart. You have three hearts per brewing session.\n\nBrew the full quota of potions to win. Recipes grow longer, timers shrink, and look-alike ingredients join the shelf as levels rise. Streaks of correct taps earn bonus points!",
		"seed": 9020, "sfx_base": 659.3,
		"music_notes": [659.3, 587.3, 523.3, 587.3, 783.99, 659.3],
		"palette": {"bg_top": Color("#1d1040"), "bg_bottom": Color("#3d1a63"), "accent": Color("#9b5de5"), "accent2": Color("#00f5d4"), "panel": Color("#241245")},
		"over_demo": "The cauldron fizzled out in a puff of purple smoke.",
	}

func cauldron_pos() -> Vector2:
	return Vector2(W * 0.5, top_y() + 430.0 * S)

func game_start() -> void:
	brewed = 0
	quota = 4 + level
	hearts = 3
	streak = 0
	best_streak = 0
	drops.clear()
	fizzle_t = 0.0
	celebrate_t = 0.0
	_new_recipe()
	set_hint("Tap the jars in recipe order!")

func _new_recipe() -> void:
	var length := mini(7, 3 + level + brewed / 2)
	recipe.clear()
	var prev := -1
	for i in length:
		var idx := rng.randi_range(0, INGREDIENTS.size() - 1)
		while idx == prev:
			idx = rng.randi_range(0, INGREDIENTS.size() - 1)
		recipe.append(idx)
		prev = idx
	progress = 0
	potion_name = POTION_NAMES[rng.randi_range(0, POTION_NAMES.size() - 1)]
	timer_total = maxf(15.0, 20.0 + length * 2.2 - level * 1.4)
	timer = timer_total
	brew_color = Color("#2a6e8a")
	last_wrong = -1

func _tap_jar(idx: int) -> void:
	if idx < 0 or idx >= INGREDIENTS.size() or recipe.is_empty():
		return
	var jar := _jar_rect(idx).get_center()
	if idx == int(recipe[progress]):
		progress += 1
		streak += 1
		best_streak = maxi(best_streak, streak)
		var pts := 60 + streak * 6
		add_score(pts)
		play_sfx("pop", 1.0 + progress * 0.09)
		drops.append({"idx": idx, "p": jar, "t": 0.0})
		var ing_col: Color = INGREDIENTS[idx]["color"]
		brew_color = brew_color.lerp(ing_col, 0.55)
		floater(jar + Vector2(0, -64) * S, "+" + str(pts), col("accent2"))
		if progress >= recipe.size():
			brewed += 1
			celebrate_t = 1.2
			var bonus := 200 + int(timer) * 8 + streak * 5
			add_score(bonus)
			play_sfx("match", 1.15)
			burst(cauldron_pos() + Vector2(0, -60) * S, brew_color, 34, 360.0)
			floater(cauldron_pos() + Vector2(0, -170) * S, potion_name + " brewed! +" + str(bonus), col("accent2"))
			if brewed >= quota:
				finish_game(true, "All " + str(quota) + " potions brewed! Best streak x" + str(best_streak) + ", " + str(hearts) + " hearts left.")
				return
			_new_recipe()
			set_hint("Potion " + str(brewed + 1) + " of " + str(quota) + " — new recipe!")
	else:
		hearts -= 1
		streak = 0
		timer = maxf(0.5, timer - 4.0)
		fizzle_t = 1.0
		last_wrong = idx
		wrong_flash_t = 0.7
		add_shake(9.0)
		play_sfx("explode", 1.5)
		burst(cauldron_pos() + Vector2(0, -50) * S, Color("#9b5de5"), 24, 300.0)
		var want: String = str(INGREDIENTS[int(recipe[progress])]["name"])
		floater(cauldron_pos() + Vector2(0, -170) * S, "Fizzle! Needed " + want, Color("#ff8a8a"))
		if hearts <= 0:
			finish_game(false, "Three fizzles spoiled the brew after " + str(brewed) + " potions. Best streak x" + str(best_streak) + ".")

func game_update(delta: float) -> void:
	timer -= delta
	fizzle_t = maxf(0.0, fizzle_t - delta)
	celebrate_t = maxf(0.0, celebrate_t - delta)
	wrong_flash_t = maxf(0.0, wrong_flash_t - delta)
	var dead: Array = []
	for d in drops:
		d["t"] = float(d["t"]) + delta * 2.1
		if float(d["t"]) >= 1.0:
			dead.append(d)
			play_sfx("splash", 1.25)
			burst(cauldron_pos() + Vector2(0, -58) * S, brew_color, 12, 210.0)
	for d in dead:
		drops.erase(d)
	if timer <= 0.0:
		hearts -= 1
		streak = 0
		fizzle_t = 1.0
		add_shake(9.0)
		play_sfx("lose", 1.3)
		floater(cauldron_pos() + Vector2(0, -170) * S, "Time up! -1 ♥", Color("#ff8a8a"))
		if hearts <= 0:
			finish_game(false, "The brew went cold after " + str(brewed) + " potions. Best streak x" + str(best_streak) + ".")
			return
		_new_recipe()
		set_hint("Fresh recipe — watch the timer!")

func _jar_rect(idx: int) -> Rect2:
	var cols := 3
	var gap := 14.0 * S
	var w := (W - 2.0 * margin() - gap * (cols - 1)) / cols
	var h := 112.0 * S
	var x := margin() + (idx % cols) * (w + gap)
	var y := top_y() + 640.0 * S + (idx / cols) * (h + 12.0 * S)
	return Rect2(x, y, w, h)

func game_button(id: String) -> bool:
	if id.begins_with("jar_"):
		_tap_jar(int(id.trim_prefix("jar_")))
		return true
	return false

func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	var keys := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0, KEY_MINUS, KEY_EQUAL]
	for i in keys.size():
		if k == keys[i]:
			_tap_jar(i)
			return

func setup_demo() -> void:
	score = 980
	brewed = 2
	hearts = 3
	streak = 6
	best_streak = 6
	recipe = [0, 3, 5, 1, 4, 6]
	progress = 2
	potion_name = "Moonmelt"
	timer_total = 26.0
	timer = 17.0
	brew_color = Color("#3fae8a")
	celebrate_t = 0.4
	drops = [{"idx": 5, "p": _jar_rect(5).get_center(), "t": 0.45}]

func _draw_ingredient(c: Vector2, s: float, idx: int) -> void:
	var ing: Dictionary = INGREDIENTS[idx]
	var colr: Color = ing["color"]
	match str(ing["shape"]):
		"mushroom":
			rr(Rect2(c + Vector2(-s * 0.28, -s * 0.05), Vector2(s * 0.56, s * 0.72)), Color("#fff3d6"), s * 0.2)
			draw_circle(c + Vector2(0, -s * 0.18), s * 0.78, colr)
			rr(Rect2(c + Vector2(-s * 0.78, -s * 0.22), Vector2(s * 1.56, s * 0.30)), colr, s * 0.14)
			for o in [Vector2(-0.38, -0.52), Vector2(0.05, -0.72), Vector2(0.42, -0.44)]:
				draw_circle(c + o * s, s * 0.15, Color.WHITE)
		"flower":
			for i in 6:
				var a := i * TAU / 6.0
				draw_circle(c + Vector2(cos(a), sin(a)) * s * 0.52, s * 0.40, colr)
			draw_circle(c, s * 0.38, Color("#ffe27a"))
			draw_circle(c, s * 0.18, Color("#e6a817"))
		"pepper":
			var pts := PackedVector2Array()
			for i in 13:
				var a := i * TAU / 12.0
				pts.append(c + Vector2(cos(a) * s * 0.55, sin(a) * s * 0.85 + cos(a) * s * 0.12))
			draw_colored_polygon(pts, colr)
			draw_arc(c + Vector2(-s * 0.18, 0), s * 0.5, -1.2, 1.2, 12, Color(1, 1, 1, 0.5), s * 0.12)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.4, -s * 0.78), c + Vector2(s * 0.4, -s * 0.78), c + Vector2(s * 0.1, -s * 0.45), c + Vector2(-s * 0.1, -s * 0.45)]), Color("#2e9e5f"))
			draw_line(c, c + Vector2(s * 0.25, -s * 1.05), Color("#2e9e5f"), s * 0.16)
		"crystal":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.55, -s * 0.25), c + Vector2(s * 0.38, s * 0.85), c + Vector2(-s * 0.38, s * 0.85), c + Vector2(-s * 0.55, -s * 0.25)]), colr)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.55, -s * 0.25), c + Vector2(0, s * 0.2)]), Color(1, 1, 1, 0.55))
			draw_line(c + Vector2(0, -s), c + Vector2(0, s * 0.85), Color(1, 1, 1, 0.7), s * 0.07)
		"star":
			var pts2 := PackedVector2Array()
			for i in 16:
				var a := -PI / 2.0 + i * PI / 8.0
				var rad := s * 0.95 if i % 2 == 0 else s * 0.48
				pts2.append(c + Vector2(cos(a), sin(a)) * rad)
			draw_colored_polygon(pts2, colr)
			draw_circle(c, s * 0.30, Color("#b97a1e"))
			draw_circle(c, s * 0.15, Color("#8a5a2b"))
		"leaf":
			var pts3 := PackedVector2Array()
			for i in 13:
				var a := i * TAU / 12.0
				pts3.append(c + Vector2(cos(a + 0.7) * s * 0.95, sin(a + 0.7) * s * 0.48))
			draw_colored_polygon(pts3, colr)
			draw_line(c + Vector2(-s * 0.72, s * 0.55), c + Vector2(s * 0.72, -s * 0.55), Color("#157347"), s * 0.10)
			for i in 3:
				var t := -0.4 + i * 0.4
				draw_line(c + Vector2(t * s, -t * s), c + Vector2(t * s + s * 0.3, -t * s - s * 0.05), Color("#157347"), s * 0.06)
		"berries":
			draw_line(c + Vector2(0, -s * 0.95), c + Vector2(0, -s * 0.3), Color("#2e9e5f"), s * 0.13)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s * 0.8), c + Vector2(s * 0.7, -s * 1.0), c + Vector2(s * 0.35, -s * 0.45)]), Color("#2ee66b"))
			for o in [Vector2(-0.42, -0.18), Vector2(0.42, -0.18), Vector2(0, 0.12), Vector2(-0.36, 0.45), Vector2(0.36, 0.45), Vector2(0, 0.72)]:
				draw_circle(c + o * s, s * 0.36, colr)
				draw_circle(c + o * s + Vector2(-s * 0.12, -s * 0.12), s * 0.11, Color(1, 1, 1, 0.8))
		"feather":
			var pts4 := PackedVector2Array()
			for i in 13:
				var a := i * TAU / 12.0
				pts4.append(c + Vector2(cos(a - 0.6) * s * 0.52, sin(a - 0.6) * s * 1.0))
			draw_colored_polygon(pts4, colr)
			draw_line(c + Vector2(-s * 0.55, s * 0.95), c + Vector2(s * 0.45, -s * 0.85), Color.WHITE, s * 0.10)
			for i in 4:
				var t := -0.5 + i * 0.34
				draw_line(c + Vector2(t * s * 0.8, -t * s), c + Vector2(t * s * 0.8 + s * 0.42, -t * s - s * 0.18), Color(1, 1, 1, 0.65), s * 0.06)
		"shell":
			draw_circle(c, s * 0.82, colr)
			for i in 4:
				draw_arc(c, s * (0.68 - i * 0.16), 0.4 + i * 0.5, 4.6 + i * 0.5, 24, Color("#e56b8c"), s * 0.10)
			draw_circle(c, s * 0.14, Color("#c94f78"))
		"acorn":
			draw_circle(c + Vector2(0, s * 0.28), s * 0.62, colr)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.55, s * 0.55), c + Vector2(s * 0.55, s * 0.55), c + Vector2(0, s * 1.05)]), colr)
			draw_circle(c + Vector2(0, -s * 0.22), s * 0.66, Color("#8a5a2b"))
			rr(Rect2(c + Vector2(-s * 0.66, -s * 0.28), Vector2(s * 1.32, s * 0.26)), Color("#8a5a2b"), s * 0.12)
			draw_line(c, c + Vector2(s * 0.22, -s * 0.95), Color("#5d3a17"), s * 0.14)
			draw_circle(c + Vector2(-s * 0.22, s * 0.2), s * 0.15, Color(1, 1, 1, 0.6))
		"gem":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.8, -s * 0.35), c + Vector2(-s * 0.4, -s * 0.8), c + Vector2(s * 0.4, -s * 0.8), c + Vector2(s * 0.8, -s * 0.35), c + Vector2(0, s * 0.95)]), colr)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.8, -s * 0.35), c + Vector2(s * 0.8, -s * 0.35), c + Vector2(0, s * 0.95)]), colr.lightened(0.25))
			draw_line(c + Vector2(-s * 0.8, -s * 0.35), c + Vector2(s * 0.8, -s * 0.35), Color.WHITE, s * 0.08)
			draw_circle(c + Vector2(-s * 0.3, -s * 0.55), s * 0.12, Color.WHITE)
		"root":
			for i in 5:
				var a := -0.9 + i * 0.45
				var tip := c + Vector2(sin(a) * s * 0.85, s * (0.55 + 0.35 * cos(a)))
				draw_line(c + Vector2(0, -s * 0.25), tip, colr, s * 0.20)
				draw_circle(tip, s * 0.13, colr.lightened(0.3))
			draw_circle(c + Vector2(0, -s * 0.45), s * 0.48, colr)
			draw_circle(c + Vector2(-s * 0.18, -s * 0.6), s * 0.13, Color("#c9b8ff"))
			draw_circle(c + Vector2(s * 0.2, -s * 0.35), s * 0.10, Color("#c9b8ff"))

func _draw_heart(c: Vector2, s: float, filled: bool) -> void:
	var colr := Color("#ff4757") if filled else Color(1, 1, 1, 0.28)
	draw_circle(c + Vector2(-s * 0.38, -s * 0.18), s * 0.42, colr)
	draw_circle(c + Vector2(s * 0.38, -s * 0.18), s * 0.42, colr)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.74, -s * 0.02), c + Vector2(s * 0.74, -s * 0.02), c + Vector2(0, s * 0.85)]), colr)

func _draw_cauldron(c: Vector2, s: float) -> void:
	# fire beneath
	for i in 5:
		var fx := c.x + (float(i) - 2.0) * s * 0.34
		var fh := s * (0.42 + 0.16 * sin(time * 9.0 + i * 1.7))
		draw_colored_polygon(PackedVector2Array([
			Vector2(fx - s * 0.20, c.y + s * 1.02), Vector2(fx, c.y + s * 1.02 - fh),
			Vector2(fx + s * 0.20, c.y + s * 1.02)]),
			Color("#ff7b1c") if i % 2 == 0 else Color("#ffd60a"))
	for a in [-0.5, 0.5]:
		draw_line(c + Vector2(-s * 0.55, s * 1.0), c + Vector2(s * 0.55, s * 0.92) + Vector2(a * s * 0.2, 0), Color("#5d3a17"), s * 0.13)
	# legs + pot body
	for fx in [-0.62, 0.62]:
		draw_line(c + Vector2(fx * s, s * 0.62), c + Vector2(fx * s * 1.12, s * 1.0), Color("#241a30"), s * 0.16)
	draw_circle(c + Vector2(0, s * 0.22), s * 0.98, Color("#33244a"))
	draw_circle(c + Vector2(-s * 0.34, s * 0.05), s * 0.55, Color("#453361"))
	# rim + brew surface
	rr(Rect2(c + Vector2(-s * 1.02, -s * 0.52), Vector2(s * 2.04, s * 0.34)), Color("#241a30"), s * 0.16)
	var surf := Rect2(c + Vector2(-s * 0.88, -s * 0.50), Vector2(s * 1.76, s * 0.30))
	rr(surf, brew_color, s * 0.15)
	rr(Rect2(surf.position + Vector2(s * 0.12, s * 0.04), Vector2(s * 0.7, s * 0.10)), Color(1, 1, 1, 0.45), s * 0.05)
	# bubbles
	var bub := RandomNumberGenerator.new()
	bub.seed = 1234
	for i in 9:
		var bx := c.x + bub.randf_range(-0.75, 0.75) * s
		var phase := bub.randf()
		var rise := fmod(time * 0.55 + phase, 1.0)
		var by := c.y - s * 0.42 - rise * s * (0.55 if celebrate_t > 0.0 else 0.30)
		draw_circle(Vector2(bx + sin(time * 3.0 + i) * 4.0 * S, by), s * (0.07 + rise * 0.09),
			Color(brew_color.lightened(0.35), 0.85 - rise * 0.5))
	if fizzle_t > 0.0:
		for i in 6:
			var a := time * 2.0 + i * 1.1
			draw_circle(c + Vector2(cos(a) * s * 0.55, -s * 0.85 - fmod(time * 0.8 + i * 0.17, 1.0) * s * 0.7),
				s * 0.20, Color(0.62, 0.42, 0.92, 0.45 * fizzle_t))
	# handles + rivets
	draw_arc(c + Vector2(-s * 1.0, -s * 0.1), s * 0.24, PI * 0.5, PI * 1.5, 16, Color("#8d93a3"), s * 0.08)
	draw_arc(c + Vector2(s * 1.0, -s * 0.1), s * 0.24, -PI * 0.5, PI * 0.5, 16, Color("#8d93a3"), s * 0.08)
	for i in 5:
		draw_circle(c + Vector2((float(i) - 2.0) * s * 0.36, s * 0.48), s * 0.055, Color("#8d93a3"))

func _draw_wizard(c: Vector2, s: float) -> void:
	# beard + face
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-s * 0.55, -s * 0.1), c + Vector2(s * 0.55, -s * 0.1),
		c + Vector2(s * 0.28, s * 1.05), c + Vector2(0, s * 1.3), c + Vector2(-s * 0.28, s * 1.05)]), Color("#e8eef2"))
	draw_circle(c, s * 0.52, Color("#f2c49b"))
	draw_circle(c + Vector2(0, s * 0.18), s * 0.16, Color("#e0a878"))
	for ex in [-0.20, 0.20]:
		draw_circle(c + Vector2(ex * s, -s * 0.08), s * 0.09, Color("#241a30"))
		rr(Rect2(c + Vector2(ex * s - s * 0.16, -s * 0.30), Vector2(s * 0.32, s * 0.11)), Color.WHITE, s * 0.05)
	draw_arc(c + Vector2(0, s * 0.30), s * 0.22, 0.3, PI - 0.3, 12, Color("#8a5a2b"), s * 0.07)
	# tall hat with stars
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-s * 0.62, -s * 0.38), c + Vector2(s * 0.62, -s * 0.38),
		c + Vector2(s * 0.30, -s * 1.75), c + Vector2(s * 0.72, -s * 2.05),
		c + Vector2(-s * 0.05, -s * 1.55)]), Color("#4a2a8a"))
	rr(Rect2(c + Vector2(-s * 0.88, -s * 0.52), Vector2(s * 1.76, s * 0.30)), Color("#3d1a63"), s * 0.14)
	rr(Rect2(c + Vector2(-s * 0.60, -s * 0.72), Vector2(s * 1.2, s * 0.22)), Color("#ffd60a"), s * 0.10)
	for o in [Vector2(-0.25, -1.05), Vector2(0.22, -1.35), Vector2(0.0, -0.85)]:
		var sc: Vector2 = c + o * s
		var pts := PackedVector2Array()
		for i in 10:
			var a := -PI / 2.0 + i * PI / 5.0
			var rad := s * 0.14 if i % 2 == 0 else s * 0.06
			pts.append(sc + Vector2(cos(a), sin(a)) * rad)
		draw_colored_polygon(pts, Color("#ffe27a"))

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 1.02, Color("#2a1650"))
	for o in [Vector2(-0.85, -0.7), Vector2(0.8, -0.85), Vector2(0.9, 0.3)]:
		draw_circle(c + o * r, r * 0.06, Color("#ffe27a"))
	_draw_wizard(c + Vector2(-r * 0.52, -r * 0.05), r * 0.42)
	brew_color = Color("#00c9a7")
	_draw_cauldron(c + Vector2(r * 0.28, r * 0.38), r * 0.52)
	_draw_ingredient(c + Vector2(r * 0.72, -r * 0.62), r * 0.22, 0)
	_draw_ingredient(c + Vector2(-r * 0.05, -r * 0.82), r * 0.20, 3)

func game_draw() -> void:
	# tower window + shelves backdrop
	var win := Rect2(W - margin() - 150.0 * S, top_y() + 120.0 * S, 120.0 * S, 170.0 * S)
	rr(win, Color("#141c42"), 50.0 * S, Color(1, 1, 1, 0.3), 2)
	draw_circle(win.get_center() + Vector2(22, -42) * S, 24.0 * S, Color("#ffeeb0"))
	draw_line(win.get_center() + Vector2(0, -85) * S, win.get_center() + Vector2(0, 85) * S, Color(0, 0, 0, 0.4), 5.0 * S)
	draw_line(win.get_center() + Vector2(-60, 0) * S, win.get_center() + Vector2(60, 0) * S, Color(0, 0, 0, 0.4), 5.0 * S)
	hud("SCORE  " + str(score), "BREWED " + str(brewed) + "/" + str(quota))
	# recipe scroll
	var scroll_rect := Rect2(margin(), top_y() + 68.0 * S, W - 2.0 * margin(), 128.0 * S)
	rr(scroll_rect, Color("#f7ead0"), 18.0 * S, Color("#c9a86a"), 3)
	for fx in [0.0, 1.0]:
		rr(Rect2(scroll_rect.position + Vector2(fx * (scroll_rect.size.x - 26.0 * S), -8.0 * S), Vector2(26, 144) * S), Color("#e6d3a8"), 13.0 * S, Color("#c9a86a"), 2)
	text_center("✦ " + potion_name + " Potion ✦", Vector2(W * 0.5, scroll_rect.position.y + 30.0 * S), 28.0 * S, Color("#5d3a17"), scroll_rect.size.x - 60.0 * S)
	var n := recipe.size()
	var slot := minf(82.0 * S, (scroll_rect.size.x - 90.0 * S) / maxf(1.0, float(n)))
	var start_x := W * 0.5 - slot * float(n) * 0.5
	for i in n:
		var ctr := Vector2(start_x + slot * (float(i) + 0.5), scroll_rect.position.y + 82.0 * S)
		var done := i < progress
		var current := i == progress
		var bg := Color("#b8f0d8") if done else (Color("#ffe27a") if current else Color(1, 1, 1, 0.65))
		draw_circle(ctr, slot * 0.44, bg)
		if current:
			draw_arc(ctr, slot * 0.44 + sin(time * 5.0) * 3.0 * S, 0, TAU, 28, col("accent"), 4.0 * S)
		_draw_ingredient(ctr, slot * 0.30, int(recipe[i]))
		if done:
			text_center("✓", ctr + Vector2(slot * 0.30, -slot * 0.30), 30.0 * S, Color("#157347"), 44.0 * S)
		if i < n - 1:
			text_center("›", ctr + Vector2(slot * 0.5, 0), 30.0 * S, Color("#8a6d3b"), 30.0 * S)
	# hearts + timer + streak row
	for i in 3:
		_draw_heart(Vector2(margin() + 26.0 * S + i * 44.0 * S, top_y() + 232.0 * S), 18.0 * S, i < hearts)
	var tb := Rect2(margin() + 150.0 * S, top_y() + 216.0 * S, W - 2.0 * margin() - 150.0 * S, 32.0 * S)
	rr(tb, Color(0, 0, 0, 0.42), 16.0 * S)
	var frac := clampf(timer / maxf(timer_total, 1.0), 0.0, 1.0)
	rr(Rect2(tb.position + Vector2(3, 3) * S, Vector2((tb.size.x - 6.0 * S) * frac, tb.size.y - 6.0 * S)),
		Color("#00f5d4") if frac > 0.3 else Color("#ff4757"), 13.0 * S)
	text_center(str(int(ceil(timer))) + "s", tb.get_center(), 22.0 * S, Color.WHITE, tb.size.x)
	if streak >= 3:
		chip(Rect2(W - margin() - 200.0 * S, top_y() + 258.0 * S, 200.0 * S, 46.0 * S), "STREAK x" + str(streak), 24.0)
	# wizard + cauldron
	_draw_wizard(Vector2(margin() + 92.0 * S, cauldron_pos().y - 96.0 * S), 62.0 * S)
	# stirring spoon
	var spoon_top := cauldron_pos() + Vector2(120.0 + sin(time * 2.2) * 26.0, -190.0) * S
	draw_line(spoon_top, cauldron_pos() + Vector2(sin(time * 2.2) * 40.0, -40.0) * S, Color("#8a5a2b"), 11.0 * S)
	draw_circle(spoon_top, 15.0 * S, Color("#a9743f"))
	_draw_cauldron(cauldron_pos(), 118.0 * S)
	# falling drops
	for d in drops:
		var t := float(d["t"])
		var from: Vector2 = d["p"]
		var to := cauldron_pos() + Vector2(0, -56) * S
		var pos := from.lerp(to, t)
		pos.y -= sin(t * PI) * 130.0 * S
		_draw_ingredient(pos, 30.0 * S * (1.0 - t * 0.3), int(d["idx"]))
	# shelf
	var shelf_y := top_y() + 622.0 * S
	rr(Rect2(margin() - 10.0 * S, shelf_y - 14.0 * S, W - 2.0 * margin() + 20.0 * S, 4.0 * 124.0 * S + 26.0 * S),
		Color(0.16, 0.09, 0.30, 0.72), 20.0 * S, Color(1, 1, 1, 0.18), 1)
	text_center("INGREDIENT SHELF — tap in order!", Vector2(W * 0.5, shelf_y - 34.0 * S), 25.0 * S, Color(1, 1, 1, 0.85), W - 60.0 * S)
	for idx in INGREDIENTS.size():
		var rect := _jar_rect(idx)
		var ing: Dictionary = INGREDIENTS[idx]
		var ing_col: Color = ing["color"]
		var is_wrong := idx == last_wrong and wrong_flash_t > 0.0
		var bg2 := Color(1.0, 0.25, 0.25, 0.55) if is_wrong else Color(ing_col, 0.30)
		add_button("jar_" + str(idx), rect, "", bg2, Color.WHITE, 24.0)
		# glass jar
		var jar := Rect2(rect.position + Vector2(14, 16) * S, Vector2(74, 74) * S)
		rr(jar, Color(0.85, 0.95, 1.0, 0.30), 16.0 * S, Color(1, 1, 1, 0.65), 2)
		rr(Rect2(jar.position + Vector2(10, -9) * S, Vector2(54, 16) * S), Color("#8a5a2b"), 7.0 * S)
		rr(Rect2(jar.position + Vector2(7, 7) * S, Vector2(16, 52) * S), Color(1, 1, 1, 0.45), 8.0 * S)
		_draw_ingredient(jar.get_center() + Vector2(0, 4) * S, 27.0 * S, idx)
		# name + key hint
		var key_labels := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "="]
		text_left(str(ing["name"]), rect.position + Vector2(100, 34) * S, 23.0 * S, Color.WHITE)
		text_left("key " + key_labels[idx], rect.position + Vector2(100, 64) * S, 19.0 * S, Color(1, 1, 1, 0.55))
		if is_wrong:
			text_center("✗", rect.get_center(), 56.0 * S, Color("#ff4757"), 80.0 * S)
