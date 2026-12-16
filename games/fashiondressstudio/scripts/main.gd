extends "res://scripts/framework.gd"
# Fashion Dress Studio — build a themed outfit and impress the judges each round.

const THEMES := ["BEACH", "PARTY", "WINTER", "SPORT", "ROYAL", "GARDEN"]
const THEME_ICONS := ["☀", "★", "❄", "●", "♛", "❀"]
const THEME_COLORS := [Color("#ffb703"), Color("#ff4d8d"), Color("#74c0fc"), Color("#2ee66b"), Color("#9775fa"), Color("#69db7c")]
const CATEGORIES := ["TOP", "BOTTOM", "SHOES", "EXTRA"]
# Item names per category, indexed by theme.
const ITEMS := [
	["Sun Tee", "Sequin Top", "Cozy Knit", "Team Jersey", "Velvet Top", "Floral Shirt"],
	["Beach Shorts", "Party Skirt", "Warm Trousers", "Track Pants", "Silk Skirt", "Denim Skirt"],
	["Flip-Flops", "Sparkle Heels", "Snow Boots", "Trainers", "Gold Heels", "Garden Flats"],
	["Sunglasses", "Party Hat", "Wool Scarf", "Cap", "Tiara", "Flower Crown"],
]

var total_score: int = 0
var finished: bool = false
var round_idx: int = 0
var rounds_total: int = 3
var theme: int = 0
var options: Array = [] # per category: array of theme indices
var picked: Array = [-1, -1, -1, -1] # option index per category
var tab: int = 0
var phase: String = "dress" # dress | judge
var judge_t: float = 0.0
var round_score: int = 0
var show_score: int = 0 # sum of round scores this level
var time_left: float = 60.0
var time_max: float = 60.0
var skin_idx: int = 0
var hair_idx: int = 0
const SKIN := [Color("#f6cfae"), Color("#e8b088"), Color("#c68642"), Color("#8d5524")]
const HAIR := [Color("#2b2320"), Color("#7a4a2b"), Color("#f2c14e"), Color("#c0392b")]

func config() -> Dictionary:
	return {
		"title": "Fashion Dress Studio",
		"tagline": "Dress for the theme and wow the judges!",
		"howto": "Each round has a theme — Beach, Party, Winter, Sport, Royal or Garden. Tap a wardrobe tab (Top, Bottom, Shoes, Extra) and pick one item for each.\n\nEvery item secretly belongs to a theme. Items that match the round theme earn 25 points each from the judges, so a perfect outfit scores 100 plus a time bonus.\n\nFinish all rounds with an average of 60 or more to clear the level. Later levels add rounds, more choices and less time. Keys 1-4 pick an item, Q/E switch tabs, Enter sends the model out.",
		"seed": 4717, "sfx_base": 659.3,
		"music_notes": [659.3, 880.0, 784.0, 1046.5, 880.0, 739.99],
		"palette": {"bg_top": Color("#1d2a5e"), "bg_bottom": Color("#6d28a8"), "accent": Color("#ff4d8d"), "accent2": Color("#ffd60a"), "panel": Color("#2b2a6e")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 0.98, Color("#ffe3f1"))
	_draw_model(c + Vector2(0, -r * 0.78), r * 0.62, [1, 1, 1, 1], true)
	for i in 5:
		var a := -PI * 0.85 + float(i) * PI * 0.425
		text_center("★", c + Vector2(cos(a), sin(a)) * r * 0.88, r * 0.34, col("accent2"), r * 0.5)

func _ellipse(c: Vector2, rx: float, ry: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 36:
		var a := float(i) * TAU / 36.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, color)

func game_start() -> void:
	if level == 1:
		total_score = 0
	score = total_score
	finished = false
	round_idx = 0
	rounds_total = mini(3 + level - 1, 6)
	show_score = 0
	_new_round()
	set_hint("Pick an item for every tab, then SEND TO RUNWAY!")

func setup_demo() -> void:
	total_score = 540
	score = 540
	round_idx = 1
	rounds_total = 4
	show_score = 185
	theme = 1
	options = [[1, 0, 4, 2], [3, 1, 5, 0], [1, 2, 0, 4], [5, 3, 1, 2]]
	picked = [0, 1, 2, 2]
	tab = 2
	phase = "dress"
	time_max = 55.0
	time_left = 38.0
	skin_idx = 1
	hair_idx = 3

func _option_count() -> int:
	return 3 if level == 1 else 4

func _new_round() -> void:
	theme = rng.randi_range(0, THEMES.size() - 1)
	skin_idx = rng.randi_range(0, SKIN.size() - 1)
	hair_idx = rng.randi_range(0, HAIR.size() - 1)
	options.clear()
	var n := _option_count()
	for cat in 4:
		var pool: Array = []
		for t in THEMES.size():
			if t != theme:
				pool.append(t)
		pool.shuffle()
		var opts: Array = [theme]
		for i in n - 1:
			opts.append(int(pool[i]))
		opts.shuffle()
		options.append(opts)
	picked = [-1, -1, -1, -1]
	tab = 0
	phase = "dress"
	time_max = maxf(35.0, 62.0 - float(level) * 4.0)
	time_left = time_max

func _picked_theme(cat: int) -> int:
	if int(picked[cat]) < 0 or cat >= options.size():
		return -1
	var opts: Array = options[cat]
	if int(picked[cat]) >= opts.size():
		return -1
	return int(opts[int(picked[cat])])

func game_update(delta: float) -> void:
	if finished:
		return
	if phase == "judge":
		judge_t -= delta
		if judge_t <= 0.0:
			_after_judging()
		return
	time_left -= delta
	if time_left <= 0.0:
		time_left = 0.0
		set_hint("Time! The model walks as she is...")
		_submit()

func _submit() -> void:
	if finished or phase != "dress":
		return
	round_score = 0
	for cat in 4:
		if _picked_theme(cat) == theme:
			round_score += 25
	if round_score >= 100:
		round_score += int(time_left / 3.0)
	show_score += round_score
	total_score += round_score
	score = total_score
	phase = "judge"
	judge_t = 2.6
	if round_score >= 75:
		play_sfx("match", 1.2)
		burst(Vector2(W / 2.0, H * 0.34), col("accent2"), 28, 330.0)
		burst(Vector2(W / 2.0, H * 0.34), col("accent"), 20, 250.0)
	elif round_score >= 50:
		play_sfx("pop", 1.1)
	else:
		play_sfx("hit", 0.85)
		add_shake(6.0)

func _after_judging() -> void:
	round_idx += 1
	if round_idx >= rounds_total:
		finished = true
		var target := rounds_total * 60
		if show_score >= target:
			var bonus := 150
			total_score += bonus
			score = total_score
			finish_game(true, "The judges award " + str(show_score) + " points across " + str(rounds_total) + " looks (+" + str(bonus) + " trophy bonus). Fashion icon status: unlocked!", "Runway Star!")
		else:
			finish_game(false, "Only " + str(show_score) + " of " + str(target) + " judge points. Every item belongs to a theme — match the card in all four tabs!", "Out of Fashion")
	else:
		_new_round()
		set_hint("New theme: " + THEMES[theme] + "! Dress the model.")

func game_button(id: String) -> bool:
	if id == "submit":
		if phase == "dress":
			var missing := 0
			for cat in 4:
				if int(picked[cat]) < 0:
					missing += 1
			if missing > 0 and time_left > 0.0:
				play_sfx("hit", 0.9)
				set_hint("Still need: " + str(missing) + " more item(s) — check every tab!")
				return true
			_submit()
		return true
	if id.begins_with("tab_"):
		tab = clampi(int(id.trim_prefix("tab_")), 0, 3)
		play_sfx("click", 1.15)
		return true
	if id.begins_with("opt_"):
		var idx := int(id.trim_prefix("opt_"))
		if phase == "dress" and tab < options.size() and idx < (options[tab] as Array).size():
			picked[tab] = idx
			play_sfx("pop", 1.1 + float(tab) * 0.06)
			burst(Vector2(W / 2.0, H * 0.36), THEME_COLORS[_picked_theme(tab)], 10, 180.0)
			# hop to the next unfilled tab for flow
			for k in 4:
				var nxt := (tab + 1 + k) % 4
				if int(picked[nxt]) < 0:
					tab = nxt
					break
		return true
	return false

func game_key(keycode: int, pressed: bool) -> void:
	if not pressed:
		return
	match keycode:
		KEY_1, KEY_2, KEY_3, KEY_4:
			game_button("opt_" + str(keycode - KEY_1))
		KEY_Q:
			tab = (tab + 3) % 4
		KEY_E:
			tab = (tab + 1) % 4
		KEY_ENTER, KEY_SPACE:
			game_button("submit")

# ---------- drawing ----------
func _draw_item_icon(c: Vector2, sc: float, cat: int, theme_idx: int) -> void:
	var base: Color = THEME_COLORS[theme_idx] if theme_idx >= 0 else Color(1, 1, 1, 0.35)
	match cat:
		0: # top: torso + sleeves
			rr(Rect2(c + Vector2(-sc * 0.42, -sc * 0.5), Vector2(sc * 0.84, sc * 1.0)), base, sc * 0.18)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-sc * 0.42, -sc * 0.5), c + Vector2(-sc * 0.85, -sc * 0.05), c + Vector2(-sc * 0.42, sc * 0.08)]), base.darkened(0.12))
			draw_colored_polygon(PackedVector2Array([c + Vector2(sc * 0.42, -sc * 0.5), c + Vector2(sc * 0.85, -sc * 0.05), c + Vector2(sc * 0.42, sc * 0.08)]), base.darkened(0.12))
			draw_arc(c + Vector2(0, -sc * 0.5), sc * 0.24, 0, PI, 14, base.darkened(0.3), sc * 0.1)
			if theme_idx == 1:
				for o in [Vector2(-0.2, -0.15), Vector2(0.18, 0.05), Vector2(-0.05, 0.3)]:
					text_center("★", c + o * sc, sc * 0.34, Color.WHITE, sc * 0.5)
			elif theme_idx == 5:
				for o in [Vector2(-0.2, -0.1), Vector2(0.2, 0.18)]:
					draw_circle(c + o * sc, sc * 0.13, Color("#ff8fab"))
					draw_circle(c + o * sc, sc * 0.06, col("accent2"))
		1: # bottom: skirt for party/royal/garden, trousers otherwise
			if theme_idx in [1, 4, 5]:
				draw_colored_polygon(PackedVector2Array([c + Vector2(-sc * 0.34, -sc * 0.5), c + Vector2(sc * 0.34, -sc * 0.5), c + Vector2(sc * 0.72, sc * 0.55), c + Vector2(-sc * 0.72, sc * 0.55)]), base)
				rr(Rect2(c + Vector2(-sc * 0.36, -sc * 0.58), Vector2(sc * 0.72, sc * 0.16)), base.darkened(0.2), sc * 0.06)
			else:
				var leg_h := sc * 0.62 if theme_idx == 0 else sc * 1.05
				rr(Rect2(c + Vector2(-sc * 0.46, -sc * 0.52), Vector2(sc * 0.92, sc * 0.34)), base, sc * 0.08)
				rr(Rect2(c + Vector2(-sc * 0.44, -sc * 0.2), Vector2(sc * 0.38, leg_h)), base, sc * 0.1)
				rr(Rect2(c + Vector2(sc * 0.06, -sc * 0.2), Vector2(sc * 0.38, leg_h)), base.darkened(0.08), sc * 0.1)
		2: # shoes: pair
			for sx in [-1.0, 1.0]:
				var p := c + Vector2(sx * sc * 0.34, 0)
				if theme_idx in [1, 4]: # heels
					draw_colored_polygon(PackedVector2Array([p + Vector2(-sc * 0.3, sc * 0.26), p + Vector2(sc * 0.38, sc * 0.26), p + Vector2(sc * 0.38, sc * 0.08), p + Vector2(sc * 0.02, -sc * 0.04), p + Vector2(-sc * 0.16, -sc * 0.38), p + Vector2(-sc * 0.3, -sc * 0.38)]), base)
					rr(Rect2(p + Vector2(-sc * 0.3, sc * 0.24), Vector2(sc * 0.12, sc * 0.36)), base.darkened(0.25), sc * 0.04)
				elif theme_idx == 2: # boots
					rr(Rect2(p + Vector2(-sc * 0.2, -sc * 0.55), Vector2(sc * 0.4, sc * 0.8)), base, sc * 0.1)
					rr(Rect2(p + Vector2(-sc * 0.2, sc * 0.18), Vector2(sc * 0.55, sc * 0.24)), base.darkened(0.15), sc * 0.08)
					rr(Rect2(p + Vector2(-sc * 0.24, -sc * 0.62), Vector2(sc * 0.48, sc * 0.18)), Color.WHITE, sc * 0.07)
				else:
					rr(Rect2(p + Vector2(-sc * 0.3, sc * 0.05), Vector2(sc * 0.62, sc * 0.26)), base, sc * 0.12)
					rr(Rect2(p + Vector2(-sc * 0.3, sc * 0.26), Vector2(sc * 0.62, sc * 0.12)), Color.WHITE, sc * 0.05)
					if theme_idx == 0:
						draw_line(p + Vector2(sc * 0.16, sc * 0.06), p + Vector2(-sc * 0.14, -sc * 0.2), base.darkened(0.3), sc * 0.09)
						draw_line(p + Vector2(sc * 0.16, sc * 0.06), p + Vector2(sc * 0.3, -sc * 0.18), base.darkened(0.3), sc * 0.09)
		_: # extra
			match theme_idx:
				0: # sunglasses
					for sx in [-1.0, 1.0]:
						rr(Rect2(c + Vector2(sx * sc * 0.36 - sc * 0.3, -sc * 0.22), Vector2(sc * 0.6, sc * 0.44)), Color("#222831"), sc * 0.16)
					draw_line(c + Vector2(-sc * 0.1, -sc * 0.1), c + Vector2(sc * 0.1, -sc * 0.1), Color("#222831"), sc * 0.09)
				1: # party hat
					draw_colored_polygon(PackedVector2Array([c + Vector2(-sc * 0.42, sc * 0.45), c + Vector2(sc * 0.42, sc * 0.45), c + Vector2(0, -sc * 0.62)]), base)
					draw_circle(c + Vector2(0, -sc * 0.62), sc * 0.17, col("accent2"))
				2: # scarf
					draw_arc(c, sc * 0.42, PI * 0.05, PI * 0.95, 18, base, sc * 0.26)
					rr(Rect2(c + Vector2(sc * 0.16, sc * 0.1), Vector2(sc * 0.3, sc * 0.62)), base.darkened(0.1), sc * 0.1)
				3: # cap
					draw_arc(c + Vector2(0, sc * 0.12), sc * 0.48, PI, TAU, 18, base, sc * 0.42)
					rr(Rect2(c + Vector2(sc * 0.1, sc * 0.02), Vector2(sc * 0.72, sc * 0.16)), base.darkened(0.15), sc * 0.07)
				4: # tiara
					draw_arc(c + Vector2(0, sc * 0.25), sc * 0.5, PI * 1.1, PI * 1.9, 18, col("accent2"), sc * 0.13)
					for o in [Vector2(-0.34, -0.08), Vector2(0, -0.3), Vector2(0.34, -0.08)]:
						text_center("★", c + o * sc, sc * 0.4, col("accent2"), sc * 0.55)
				_: # flower crown
					for i in 7:
						var a := PI * (1.05 + float(i) * 0.15)
						var p := c + Vector2(cos(a) * sc * 0.52, sin(a) * sc * 0.4 + sc * 0.18)
						draw_circle(p, sc * 0.16, Color("#ff8fab") if i % 2 == 0 else Color("#ffd43b"))

func _draw_model(head_c: Vector2, sc: float, worn: Array, emblem: bool = false) -> void:
	# worn: theme index per category, -1 = plain. sc ~ head radius * 1.4
	var skin: Color = SKIN[skin_idx] if not emblem else Color("#f6cfae")
	var hair_c: Color = HAIR[hair_idx] if not emblem else Color("#7a4a2b")
	var bob := sin(time * 2.4) * sc * 0.03 if not emblem else 0.0
	var c := head_c + Vector2(0, bob)
	# legs
	var hip_y := c.y + sc * 2.15
	for sx in [-1.0, 1.0]:
		draw_line(Vector2(c.x + sx * sc * 0.28, hip_y), Vector2(c.x + sx * sc * 0.34, c.y + sc * 3.55), skin, sc * 0.34)
	# bottom
	var bt: int = int(worn[1])
	if bt >= 0:
		_draw_item_icon(Vector2(c.x, hip_y + sc * 0.28), sc * 0.95, 1, bt)
	else:
		rr(Rect2(c + Vector2(-sc * 0.52, sc * 1.85), Vector2(sc * 1.04, sc * 0.62)), Color(1, 1, 1, 0.4), sc * 0.14)
	# arms
	for sx in [-1.0, 1.0]:
		draw_line(c + Vector2(sx * sc * 0.62, sc * 0.95), c + Vector2(sx * sc * 1.05, sc * 1.95), skin, sc * 0.3)
		draw_circle(c + Vector2(sx * sc * 1.05, sc * 1.98), sc * 0.17, skin)
	# top
	var tt: int = int(worn[0])
	if tt >= 0:
		_draw_item_icon(c + Vector2(0, sc * 1.42), sc * 1.05, 0, tt)
	else:
		rr(Rect2(c + Vector2(-sc * 0.55, sc * 0.85), Vector2(sc * 1.1, sc * 1.15)), Color(1, 1, 1, 0.4), sc * 0.2)
	# shoes
	var st: int = int(worn[2])
	if st >= 0:
		_draw_item_icon(Vector2(c.x, c.y + sc * 3.72), sc * 0.72, 2, st)
	# hair back + head + face
	rr(Rect2(c + Vector2(-sc * 0.72, -sc * 0.72), Vector2(sc * 1.44, sc * 1.9)), hair_c, sc * 0.62)
	_ellipse(c, sc * 0.58, sc * 0.68, skin)
	_ellipse(c + Vector2(-sc * 0.1, -sc * 0.52), sc * 0.56, sc * 0.34, hair_c.lightened(0.08))
	for sx in [-1.0, 1.0]:
		draw_circle(c + Vector2(sx * sc * 0.24, -sc * 0.02), sc * 0.07, Color("#33231d"))
		draw_circle(c + Vector2(sx * sc * 0.4, sc * 0.24), sc * 0.12, Color(1, 0.55, 0.65, 0.55))
	draw_arc(c + Vector2(0, sc * 0.2), sc * 0.2, PI * 0.15, PI * 0.85, 14, Color("#b23a5e"), sc * 0.07)
	# extra on head/neck
	var et: int = int(worn[3])
	if et >= 0:
		var ep := c + Vector2(0, -sc * 0.72)
		if et == 0:
			ep = c + Vector2(0, -sc * 0.02)
		elif et == 2:
			ep = c + Vector2(0, sc * 0.62)
		_draw_item_icon(ep, sc * 0.72, 3, et)

func game_draw() -> void:
	# Runway backdrop: curtains, spotlights, catwalk.
	for side in [-1.0, 1.0]:
		var x0 := 0.0 if side < 0.0 else W
		for i in 4:
			var w := (58.0 - i * 9.0) * S
			draw_rect(Rect2(x0 + (i * 12.0 * S if side < 0.0 else -w - i * 12.0 * S), 0, w, H * 0.62), Color("#7a1f5c", 0.8 - i * 0.14))
	for i in 3:
		var sx := W * (0.22 + 0.28 * i)
		var sway := sin(time * 0.8 + float(i) * 2.0) * 70.0 * S
		draw_colored_polygon(PackedVector2Array([Vector2(sx, 0), Vector2(W / 2.0 + sway - 120.0 * S, H * 0.58), Vector2(W / 2.0 + sway + 120.0 * S, H * 0.58)]), Color(1, 0.95, 0.75, 0.08))
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	# Theme card
	var card := Rect2(margin() + 40.0 * S, top_y() + 76.0 * S, W - 2.0 * margin() - 80.0 * S, 112.0 * S)
	rr(card, Color(col("panel"), 0.97), 24.0 * S, THEME_COLORS[theme], 4)
	text_center(THEME_ICONS[theme] + "  THEME: " + THEMES[theme] + "  " + THEME_ICONS[theme], card.get_center() + Vector2(0, -22) * S, 40.0 * S, Color.WHITE, card.size.x)
	text_center("Round " + str(mini(round_idx + 1, rounds_total)) + "/" + str(rounds_total) + "   •   Judges: " + str(show_score) + " pts   •   " + str(int(ceil(time_left))) + "s", card.get_center() + Vector2(0, 30) * S, 27.0 * S, Color(1, 1, 1, 0.88), card.size.x)
	# Catwalk + model
	var walk_y := card.end.y + 428.0 * S
	draw_colored_polygon(PackedVector2Array([Vector2(W / 2.0 - 105.0 * S, card.end.y + 10.0 * S), Vector2(W / 2.0 + 105.0 * S, card.end.y + 10.0 * S), Vector2(W / 2.0 + 235.0 * S, walk_y + 26.0 * S), Vector2(W / 2.0 - 235.0 * S, walk_y + 26.0 * S)]), Color(1, 1, 1, 0.16))
	for i in 5:
		var fy := card.end.y + 40.0 * S + float(i) * 66.0 * S
		var fw := lerpf(120.0, 215.0, float(i) / 4.0) * S
		draw_line(Vector2(W / 2.0 - fw, fy), Vector2(W / 2.0 + fw, fy), Color(1, 1, 1, 0.22), 3.0 * S)
	_ellipse(Vector2(W / 2.0, walk_y + 18.0 * S), 120.0 * S, 20.0 * S, Color(0, 0, 0, 0.3))
	var worn := [_picked_theme(0), _picked_theme(1), _picked_theme(2), _picked_theme(3)]
	_draw_model(Vector2(W / 2.0, card.end.y + 92.0 * S), 84.0 * S, worn)
	# camera flashes
	var fr := RandomNumberGenerator.new()
	fr.seed = int(time * 2.0) + 99
	for i in 3:
		if fr.randf() > 0.55:
			var fp := Vector2(fr.randf_range(0.08, 0.92) * W, card.end.y + fr.randf_range(20.0, 300.0) * S)
			text_center("✦", fp, 34.0 * S, Color(1, 1, 1, 0.85), 60.0 * S)
	# Wardrobe tabs
	var ty := walk_y + 44.0 * S
	var tab_w := (W - 2.0 * margin() - 30.0 * S) / 4.0
	for i in 4:
		var rect := Rect2(margin() + float(i) * (tab_w + 10.0 * S), ty, tab_w, 64.0 * S)
		var label: String = str(CATEGORIES[i]) + (" ✓" if int(picked[i]) >= 0 else "")
		add_button("tab_" + str(i), rect, label, col("accent") if i == tab else Color(col("panel"), 0.95), Color.WHITE, 27.0)
		if i == tab:
			rr(rect.grow(4.0 * S), Color(0, 0, 0, 0), 22.0 * S, col("accent2"), 4)
	# Options grid 2x2
	var oy := ty + 78.0 * S
	var cell_w := (W - 2.0 * margin() - 16.0 * S) / 2.0
	var cell_h := 138.0 * S
	var opts: Array = options[tab] if tab < options.size() else []
	for i in opts.size():
		var rect := Rect2(margin() + float(i % 2) * (cell_w + 16.0 * S), oy + float(i / 2) * (cell_h + 14.0 * S), cell_w, cell_h)
		var t_idx := int(opts[i])
		var selected: bool = int(picked[tab]) == i
		add_button("opt_" + str(i), rect, "", Color(THEME_COLORS[t_idx], 0.9) if selected else Color(col("panel"), 0.96), Color.WHITE, 24.0)
		if selected:
			rr(rect.grow(4.0 * S), Color(0, 0, 0, 0), 24.0 * S, col("accent2"), 5)
		_draw_item_icon(rect.get_center() + Vector2(0, -18) * S, 52.0 * S, tab, t_idx)
		text_center(str(ITEMS[tab][t_idx]), rect.get_center() + Vector2(0, 42) * S, 26.0 * S, Color.WHITE, rect.size.x - 16.0 * S)
	var rows_used := int(ceil(float(maxi(opts.size(), 1)) / 2.0))
	var sy := oy + float(rows_used) * (cell_h + 14.0 * S) + 4.0 * S
	add_button("submit", Rect2(margin() + 70.0 * S, sy, W - 2.0 * margin() - 140.0 * S, 78.0 * S), "SEND TO RUNWAY  ★", col("accent"), Color.WHITE, 33.0)
	# Judge reveal panel
	if phase == "judge":
		var panel_rect := Rect2(margin() + 30.0 * S, H * 0.3, W - 2.0 * margin() - 60.0 * S, 330.0 * S)
		rr(panel_rect, Color(col("panel"), 0.98), 28.0 * S, col("accent2"), 4)
		text_center("THE JUDGES SAY", panel_rect.get_center() + Vector2(0, -128) * S, 32.0 * S, Color(1, 1, 1, 0.85), panel_rect.size.x)
		var stars := clampi(int(round(float(round_score) / 25.0)), 0, 4)
		var star_text := ""
		for i in 4:
			star_text += "★ " if i < stars else "☆ "
		text_center(star_text, panel_rect.get_center() + Vector2(0, -72) * S, 54.0 * S, col("accent2"), panel_rect.size.x)
		text_center(str(round_score) + " POINTS", panel_rect.get_center() + Vector2(0, -8) * S, 46.0 * S, Color.WHITE, panel_rect.size.x)
		for cat in 4:
			var ok: bool = _picked_theme(cat) == theme
			var line: String = str(CATEGORIES[cat]) + ": " + ("—" if int(picked[cat]) < 0 else str(ITEMS[cat][_picked_theme(cat)])) + ("  ✓" if ok else "  ✗")
			text_center(line, panel_rect.get_center() + Vector2(0, 42.0 * S + float(cat) * 36.0 * S), 26.0 * S, Color("#7bf1a8") if ok else Color("#ff8787"), panel_rect.size.x)
