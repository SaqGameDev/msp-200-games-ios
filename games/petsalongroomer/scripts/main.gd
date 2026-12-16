extends "res://scripts/framework.gd"
# Pet Salon Groomer — follow each pet's grooming sequence: pick the right tool, then scrub.

const TOOLS := ["SHOWER", "SHAMPOO", "BRUSH", "DRYER", "SCISSORS", "BOW"]
const TOOL_COLORS := [Color("#4cc9f0"), Color("#ff8fab"), Color("#ffd60a"), Color("#ff9f45"), Color("#b8b8ff"), Color("#ff5d8f")]
const PET_NAMES := ["Biscuit", "Mochi", "Pepper", "Clover", "Waffles", "Miso", "Pudding", "Beans", "Noodle", "Peanut", "Sundae", "Pickle"]
const PET_KINDS := ["dog", "cat", "rabbit", "dog", "cat", "bird"]
const PET_COLORS := [Color("#e8b06a"), Color("#b8b8d9"), Color("#f2f2f2"), Color("#a9744f"), Color("#f4a261"), Color("#8ecae6")]

var queue: Array = [] # upcoming pet dicts {kind,name,color}
var pet: Dictionary = {}
var sequence: Array = [] # tool indices
var step: int = 0
var scrub: float = 0.0 # 0..1 progress on current step
var selected_tool: int = -1
var patience: float = 45.0
var patience_max: float = 45.0
var groomed: int = 0
var quota: int = 4
var strikes: int = 0
var combo: int = 0
var total_score: int = 0
var finished: bool = false
var celebrate_t: float = 0.0
var scrub_fx_t: float = 0.0
var wrong_flash: float = 0.0
var pet_seed: int = 1

func config() -> Dictionary:
	return {
		"title": "Pet Salon Groomer",
		"tagline": "Wash, brush and style the cutest queue in town!",
		"howto": "Each pet wants a grooming routine shown as icons above the tub. Tap the matching tool, then drag back and forth over the pet to scrub that step clean.\n\nFinish the whole routine before the pet's patience bar runs out. The wrong tool costs patience, and if three pets leave unhappy the salon closes for the day.\n\nGroom the quota of pets to clear the level. Later levels bring longer routines and less patience. Keys 1-6 pick tools, Space scrubs.",
		"seed": 4111, "sfx_base": 587.3,
		"music_notes": [587.3, 659.3, 784.0, 880.0, 784.0, 659.3],
		"palette": {"bg_top": Color("#5b2a86"), "bg_bottom": Color("#c94f7c"), "accent": Color("#ff5d8f"), "accent2": Color("#ffd60a"), "panel": Color("#4a2166")},
	}

func draw_emblem(c: Vector2, r: float) -> void:
	draw_circle(c, r * 0.98, Color("#ffe5ec"))
	_draw_pet(c + Vector2(0, r * 0.08), r * 0.78, "dog", Color("#e8b06a"), true)
	for i in 7:
		var a := -2.6 + i * 0.42
		draw_circle(c + Vector2(cos(a), sin(a)) * r * 0.86, r * (0.10 + 0.03 * sin(time * 3.0 + i)), Color(1, 1, 1, 0.85))
	_draw_bow(c + Vector2(r * 0.42, -r * 0.62), r * 0.30, col("accent"))

func game_start() -> void:
	if level == 1:
		total_score = 0
	score = total_score
	quota = mini(4 + level, 10)
	groomed = 0
	strikes = 0
	combo = 0
	finished = false
	celebrate_t = 0.0
	queue.clear()
	for i in quota + 3:
		queue.append(_make_pet(i))
	_next_pet()
	set_hint("Pick the glowing tool, then scrub the pet!")

func setup_demo() -> void:
	total_score = 640
	score = 640
	groomed = 2
	combo = 3
	step = 1
	scrub = 0.55
	selected_tool = int(sequence[step]) if sequence.size() > step else 0
	patience = patience_max * 0.72
	hint_timer = 0.0

func _make_pet(i: int) -> Dictionary:
	var kind: String = PET_KINDS[(i + level) % PET_KINDS.size()]
	return {"kind": kind, "name": PET_NAMES[rng.randi_range(0, PET_NAMES.size() - 1)],
		"color": PET_COLORS[rng.randi_range(0, PET_COLORS.size() - 1)]}

func _next_pet() -> void:
	if queue.is_empty():
		queue.append(_make_pet(groomed))
	pet = queue.pop_front()
	pet_seed = rng.randi_range(1, 9999)
	# Routine: shower/shampoo first, styling last, shuffled middle.
	var steps: int = mini(3 + level, 6)
	sequence = [0, 1]
	var middle := [2, 3, 4]
	middle.shuffle()
	for i in mini(steps - 3, 3):
		sequence.append(middle[i])
	sequence.append(5)
	step = 0
	scrub = 0.0
	selected_tool = -1
	patience_max = maxf(26.0, 48.0 - float(level) * 3.0)
	patience = patience_max

func game_update(delta: float) -> void:
	if finished:
		return
	if wrong_flash > 0.0:
		wrong_flash -= delta
	if celebrate_t > 0.0:
		celebrate_t -= delta
		if celebrate_t <= 0.0:
			if groomed >= quota:
				finished = true
				var bonus := (3 - strikes) * 100
				total_score += bonus
				score = total_score
				finish_game(true, "Every pet left looking fabulous (+" + str(bonus) + " salon bonus). The queue is already forming for tomorrow!", "Salon Star!")
			else:
				_next_pet()
		return
	patience -= delta
	if patience <= 0.0:
		strikes += 1
		combo = 0
		play_sfx("lose", 1.4)
		add_shake(6.0)
		floater(Vector2(W / 2.0, H * 0.34), str(pet.get("name", "Pet")) + " left unhappy!", Color("#ff8fab"))
		if strikes >= 3:
			finished = true
			finish_game(false, "Three pets left with soggy fur and hurt feelings. Groomed " + str(groomed) + " of " + str(quota) + " — the salon closes early today.", "Salon Closed")
		else:
			_next_pet()
			set_hint("Too slow! Watch the patience bar.")

func _pick_tool(idx: int) -> void:
	if finished or celebrate_t > 0.0 or idx < 0 or idx >= TOOLS.size():
		return
	selected_tool = idx
	if step < sequence.size() and idx == int(sequence[step]):
		play_sfx("pop", 1.25)
		set_hint("Now scrub " + str(pet.get("name", "the pet")) + " — drag back and forth!")
	else:
		combo = 0
		wrong_flash = 0.45
		patience = maxf(1.0, patience - 4.0)
		play_sfx("hit", 0.9)
		add_shake(4.0)
		set_hint("Not that one — check the routine icons!")

func _scrub_amount(amount: float) -> void:
	if finished or celebrate_t > 0.0 or step >= sequence.size():
		return
	if selected_tool != int(sequence[step]):
		return
	scrub += amount
	if scrub >= 1.0:
		scrub = 0.0
		step += 1
		selected_tool = -1
		combo += 1
		var gain := 40 + combo * 5
		total_score += gain
		score = total_score
		play_sfx("match", 1.0 + float(combo) * 0.04)
		var c := _pet_center()
		burst(c + Vector2(0, -60.0 * S), TOOL_COLORS[int(sequence[step - 1])], 16, 240.0)
		floater(c + Vector2(0, -190.0 * S), "+" + str(gain), col("accent2"))
		if step >= sequence.size():
			groomed += 1
			var bonus := 60 + int(patience) * 2
			total_score += bonus
			score = total_score
			celebrate_t = 1.4
			play_sfx("coin", 1.15)
			burst(c, col("accent"), 30, 340.0)
			floater(c + Vector2(0, -240.0 * S), str(pet.get("name", "Pet")) + " is fabulous! +" + str(bonus), Color.WHITE)
		else:
			set_hint("Lovely! Next: " + TOOLS[int(sequence[step])])

func game_button(id: String) -> bool:
	if id.begins_with("tool"):
		_pick_tool(int(id.substr(4)))
		return true
	return false

func game_drag(pos: Vector2, relative: Vector2) -> void:
	if pos.distance_to(_pet_center()) < 250.0 * S:
		_scrub_amount(relative.length() / (900.0 * S))
		scrub_fx_t -= relative.length()
		if scrub_fx_t <= 0.0 and selected_tool >= 0 and step < sequence.size() and selected_tool == int(sequence[step]):
			scrub_fx_t = 60.0 * S
			burst(pos, Color(1, 1, 1, 0.9), 3, 90.0)
			play_sfx("splash", rng.randf_range(1.1, 1.5))

func game_press(pos: Vector2) -> void:
	if pos.distance_to(_pet_center()) < 220.0 * S:
		_scrub_amount(0.06)

func game_key(keycode: int, pressed: bool) -> void:
	if not pressed:
		return
	if keycode >= KEY_1 and keycode <= KEY_6:
		_pick_tool(keycode - KEY_1)
	elif keycode == KEY_SPACE:
		_scrub_amount(0.16)

func _pet_center() -> Vector2:
	return Vector2(W / 2.0, H * 0.36)

# ---------- drawing ----------
func _draw_bow(c: Vector2, r: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([c, c + Vector2(-r, -r * 0.7), c + Vector2(-r, r * 0.7)]), color)
	draw_colored_polygon(PackedVector2Array([c, c + Vector2(r, -r * 0.7), c + Vector2(r, r * 0.7)]), color)
	draw_circle(c, r * 0.34, color.darkened(0.15))

func _draw_pet(c: Vector2, r: float, kind: String, body: Color, happy: bool) -> void:
	var bob := sin(time * 2.4 + float(pet_seed % 7)) * r * 0.03
	c += Vector2(0, bob)
	# ears / crest by kind
	match kind:
		"dog":
			for sx in [-1.0, 1.0]:
				draw_circle(c + Vector2(sx * r * 0.78, -r * 0.28), r * 0.34, body.darkened(0.22))
		"cat":
			for sx in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([c + Vector2(sx * r * 0.35, -r * 0.72), c + Vector2(sx * r * 0.85, -r * 1.02), c + Vector2(sx * r * 0.88, -r * 0.30)]), body)
				draw_colored_polygon(PackedVector2Array([c + Vector2(sx * r * 0.52, -r * 0.66), c + Vector2(sx * r * 0.78, -r * 0.88), c + Vector2(sx * r * 0.78, -r * 0.42)]), Color("#ffb3c6"))
		"rabbit":
			for sx in [-1.0, 1.0]:
				draw_circle(c + Vector2(sx * r * 0.38, -r * 1.05), r * 0.24, body)
				draw_circle(c + Vector2(sx * r * 0.38, -r * 1.02), r * 0.12, Color("#ffb3c6"))
		"bird":
			for i in 3:
				draw_circle(c + Vector2((i - 1) * r * 0.22, -r * 0.95), r * 0.16, body.darkened(0.15))
	# head + muzzle
	draw_circle(c, r * 0.86, body)
	draw_circle(c + Vector2(0, r * 0.34), r * 0.46, Color(1, 1, 1, 0.75))
	if kind == "bird":
		draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.20, r * 0.05), c + Vector2(r * 0.20, r * 0.05), c + Vector2(0, r * 0.42)]), Color("#ff9f45"))
	else:
		draw_circle(c + Vector2(0, r * 0.22), r * 0.14, Color("#59324a"))
	# eyes
	for sx in [-1.0, 1.0]:
		var e := c + Vector2(sx * r * 0.34, -r * 0.18)
		if happy:
			draw_arc(e, r * 0.13, PI * 1.08, PI * 1.92, 12, Color("#3a2432"), r * 0.055)
		else:
			draw_circle(e, r * 0.10, Color("#3a2432"))
			draw_circle(e + Vector2(r * 0.035, -r * 0.035), r * 0.035, Color.WHITE)
		draw_circle(c + Vector2(sx * r * 0.58, r * 0.18), r * 0.13, Color(1, 0.55, 0.65, 0.55))
	if kind != "bird":
		draw_arc(c + Vector2(0, r * 0.34), r * 0.20, PI * 0.15, PI * 0.85, 14, Color("#59324a"), r * 0.05)
	if kind == "cat":
		for sx in [-1.0, 1.0]:
			for i in 3:
				var y := r * (0.10 + i * 0.13)
				draw_line(c + Vector2(sx * r * 0.45, y), c + Vector2(sx * r * 0.95, y - r * 0.06), Color(1, 1, 1, 0.7), r * 0.03)

func _draw_tool_icon(idx: int, c: Vector2, r: float) -> void:
	var ink := Color.WHITE
	match idx:
		0: # shower
			draw_line(c + Vector2(r * 0.5, -r * 0.8), c + Vector2(-r * 0.1, -r * 0.35), ink, r * 0.18)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.75, -r * 0.05), c + Vector2(r * 0.45, -r * 0.55), c + Vector2(r * 0.45, -r * 0.05)]), ink)
			for i in 4:
				var x := -r * 0.55 + i * r * 0.32
				draw_line(c + Vector2(x, r * 0.15), c + Vector2(x - r * 0.12, r * 0.75), Color("#bdeaff"), r * 0.11)
		1: # shampoo bottle
			rr(Rect2(c - Vector2(r * 0.42, r * 0.35), Vector2(r * 0.84, r * 1.15)), ink, r * 0.22)
			rr(Rect2(c + Vector2(-r * 0.16, -r * 0.78), Vector2(r * 0.32, r * 0.45)), ink, r * 0.1)
			draw_circle(c + Vector2(0, r * 0.25), r * 0.24, TOOL_COLORS[1])
		2: # brush
			rr(Rect2(c - Vector2(r * 0.75, r * 0.45), Vector2(r * 1.5, r * 0.55)), ink, r * 0.25)
			for i in 5:
				var x := -r * 0.6 + i * r * 0.3
				draw_line(c + Vector2(x, r * 0.12), c + Vector2(x, r * 0.72), ink, r * 0.12)
		3: # dryer
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.8, -r * 0.55), c + Vector2(r * 0.35, -r * 0.35), c + Vector2(r * 0.35, r * 0.25), c + Vector2(-r * 0.8, r * 0.35)]), ink)
			rr(Rect2(c + Vector2(r * 0.05, r * 0.1), Vector2(r * 0.34, r * 0.75)), ink, r * 0.12)
			for i in 3:
				draw_arc(c + Vector2(-r * 0.95, -r * 0.3 + i * r * 0.3), r * 0.22, -0.7, 0.7, 8, Color("#ffe3b3"), r * 0.1)
		4: # scissors
			for sx in [-1.0, 1.0]:
				draw_line(c + Vector2(sx * r * 0.45, r * 0.55), c + Vector2(-sx * r * 0.55, -r * 0.8), ink, r * 0.13)
				draw_arc(c + Vector2(sx * r * 0.5, r * 0.68), r * 0.24, 0, TAU, 18, ink, r * 0.11)
		5:
			_draw_bow(c, r * 0.85, ink)

func game_draw() -> void:
	# salon backdrop: awning stripes + floor
	for i in 8:
		var x := W * float(i) / 8.0
		draw_colored_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + W / 8.0, 0), Vector2(x + W / 8.0 - 18.0 * S, 92.0 * S), Vector2(x + 18.0 * S, 92.0 * S)]), Color(1, 1, 1, 0.10) if i % 2 == 0 else Color(0, 0, 0, 0.08))
	draw_rect(Rect2(0, H * 0.62, W, H * 0.38), Color(0, 0, 0, 0.14))
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	# status row: groomed quota, strikes, combo
	var y := top_y() + 92.0 * S
	chip(Rect2(margin(), y - 27.0 * S, 252.0 * S, 54.0 * S), "GROOMED " + str(groomed) + "/" + str(quota), 26.0)
	for i in 3:
		var c := Vector2(W - margin() - 150.0 * S + i * 52.0 * S, y)
		draw_circle(c, 20.0 * S, Color("#ff4757") if i < 3 - strikes else Color(1, 1, 1, 0.22))
		draw_circle(c + Vector2(-7, -7) * S, 6.0 * S, Color(1, 1, 1, 0.7))
	if combo >= 3:
		chip(Rect2(W / 2.0 - 100.0 * S, y - 27.0 * S, 200.0 * S, 54.0 * S), "COMBO x" + str(combo), 26.0)
	# queue preview
	var qy := y + 78.0 * S
	text_left("NEXT:", Vector2(margin(), qy), 25.0 * S, Color(1, 1, 1, 0.85))
	for i in mini(4, queue.size()):
		var qp: Dictionary = queue[i]
		var c := Vector2(margin() + 118.0 * S + i * 92.0 * S, qy)
		draw_circle(c, 38.0 * S, Color(1, 1, 1, 0.16))
		_draw_pet(c, 34.0 * S, str(qp["kind"]), qp["color"], false)
	# tub + pet
	var pc := _pet_center()
	rr(Rect2(pc + Vector2(-265, 78) * S, Vector2(530, 150) * S), Color("#eaf6ff"), 60.0 * S, Color("#9fd8f0"), 4)
	rr(Rect2(pc + Vector2(-265, 78) * S, Vector2(530, 52) * S), Color("#bdeaff"), 26.0 * S)
	for i in 9:
		var bx := pc.x - 220.0 * S + i * 55.0 * S
		draw_circle(Vector2(bx, pc.y + 92.0 * S + sin(time * 2.6 + i * 1.4) * 6.0 * S), (20.0 + (i % 3) * 7.0) * S, Color(1, 1, 1, 0.9))
	var happy := celebrate_t > 0.0 or scrub > 0.45
	_draw_pet(pc, 150.0 * S, str(pet.get("kind", "dog")), pet.get("color", Color("#e8b06a")), happy)
	if celebrate_t > 0.0:
		_draw_bow(pc + Vector2(92, -128) * S, 42.0 * S, col("accent"))
	# floating bubbles while scrubbing
	if selected_tool >= 0 and step < sequence.size() and selected_tool == int(sequence[step]):
		for i in 6:
			var a := time * 1.8 + i * TAU / 6.0
			draw_circle(pc + Vector2(cos(a) * 185.0, sin(a) * 150.0 - 30.0) * S, 13.0 * S, Color(1, 1, 1, 0.55))
	text_center(str(pet.get("name", "")), pc + Vector2(0, 268) * S, 38.0 * S, Color.WHITE, 400.0 * S)
	# patience bar
	var frac := clampf(patience / maxf(1.0, patience_max), 0.0, 1.0)
	var bar := Rect2(margin() + 40.0 * S, pc.y + 292.0 * S, W - 2.0 * margin() - 80.0 * S, 24.0 * S)
	rr(bar, Color(0, 0, 0, 0.4), 12.0 * S)
	var pcol := Color("#2ee66b") if frac > 0.4 else (col("accent2") if frac > 0.2 else Color("#ff4757"))
	rr(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), pcol, 12.0 * S)
	text_center("PATIENCE", bar.get_center() + Vector2(0, -30.0 * S), 22.0 * S, Color(1, 1, 1, 0.8), 260.0 * S)
	# routine sequence icons
	var sy := bar.end.y + 64.0 * S
	var n := sequence.size()
	for i in n:
		var c := Vector2(W / 2.0 + (float(i) - float(n - 1) / 2.0) * 96.0 * S, sy)
		var done := i < step
		var current := i == step
		var ring := col("accent2") if current else (Color("#2ee66b") if done else Color(1, 1, 1, 0.35))
		var rad := (44.0 if current else 38.0) * S * (1.0 + (0.06 * sin(time * 5.0) if current else 0.0))
		draw_circle(c, rad, Color(col("panel"), 0.95))
		draw_arc(c, rad, 0, TAU, 36, ring, 5.0 * S)
		if done:
			text_center("✓", c, 44.0 * S, Color("#2ee66b"), 80.0 * S)
		else:
			_draw_tool_icon(int(sequence[i]), c, 26.0 * S)
		if current and scrub > 0.0:
			draw_arc(c, rad + 8.0 * S, -PI / 2.0, -PI / 2.0 + TAU * scrub, 36, col("accent"), 7.0 * S)
	# tool buttons 3x2
	var bw := (W - 2.0 * margin() - 32.0 * S) / 3.0
	var bh := 118.0 * S
	var ty := sy + 76.0 * S
	for i in 6:
		var rect := Rect2(margin() + (i % 3) * (bw + 16.0 * S), ty + (i / 3) * (bh + 16.0 * S), bw, bh)
		var is_needed := step < sequence.size() and i == int(sequence[step])
		var bcol: Color = TOOL_COLORS[i]
		if selected_tool == i:
			bcol = bcol.lightened(0.18)
		elif wrong_flash > 0.0 and selected_tool == i:
			bcol = Color("#ff4757")
		add_button("tool" + str(i), rect, "", bcol)
		if is_needed:
			rr(rect.grow(5.0 * S), Color(0, 0, 0, 0), 24.0 * S, Color(1, 1, 1, 0.55 + 0.35 * sin(time * 5.0)), 4)
		_draw_tool_icon(i, rect.get_center() + Vector2(0, -22) * S, 30.0 * S)
		text_center(TOOLS[i], rect.get_center() + Vector2(0, 38) * S, 25.0 * S, Color.WHITE, bw)
