extends "res://scripts/framework.gd"
# Spot the Difference Pictures — twin drawn scenes, a handful of sneaky changes.

const THEMES := ["Harbour Morning", "Garden Party", "City Rooftops", "Meadow Picnic"]
# Element kinds per theme (drawn by _draw_element).
const THEME_KINDS := [
	[0, 1, 2, 3, 4, 5, 6, 7],       # boat lighthouse sun cloud gull buoy house flag
	[8, 9, 10, 11, 3, 2, 12, 13],   # tree flower bench butterfly cloud sun kite mushroom
	[14, 15, 3, 2, 16, 17, 7, 4],   # building car cloud sun lamp balloon flag gull
	[8, 9, 11, 13, 3, 2, 12, 10],   # tree flower butterfly mushroom cloud sun kite bench
]
const EL_COLORS := ["#e63946", "#f4842c", "#ffd60a", "#2ee66b", "#00a8cc", "#8b5cff", "#ff5da2", "#f4f1de"]

var elements: Array = [] # {kind, x, y, s, ci} normalized panel coords
var diffs: Array = []    # {idx, type, found, x, y, ci2, dx, dy} type 0 color 1 missing 2 moved 3 extra
var time_left: float = 90.0
var found_count: int = 0
var ended: bool = false
var wrong_pos: Vector2 = Vector2.ZERO
var wrong_t: float = 0.0
var theme: int = 0

func config() -> Dictionary:
	return {
		"title": "Spot the Difference Pictures",
		"tagline": "Two pictures, a few sneaky changes. Spot them!",
		"howto": "The two pictures look identical — but a few details have been changed: a colour swapped, something missing, something moved, or something extra.\n\nTap a difference on EITHER picture to ring it on both. Wrong taps cost 5 seconds. Find them all before time runs out; later pictures hide more, subtler changes.",
		"seed": 14262, "sfx_base": 600.0,
		"music_notes": [329.6, 392.0, 493.9, 587.3, 493.9, 392.0],
		"palette": {"bg_top": Color("#173a5e"), "bg_bottom": Color("#0d2440"), "accent": Color("#ff8a3d"), "accent2": Color("#ffd60a"), "panel": Color("#1d4a73")},
		"over_demo": "Those last differences were well hidden!",
	}

func panel_rect(side: int) -> Rect2:
	var gap := 26.0 * S
	var w := (W - 2.0 * margin() - gap) / 2.0
	var y := top_y() + 86.0 * S
	return Rect2(margin() + float(side) * (w + gap), y, w, H - y - 104.0 * S)

func game_start() -> void:
	ended = false
	found_count = 0
	wrong_t = 0.0
	theme = (level - 1) % THEMES.size()
	var ndiff := mini(3 + level, 8)
	time_left = 55.0 + float(ndiff) * 11.0
	_build(ndiff)
	set_hint(THEMES[theme] + " — find " + str(ndiff) + " differences!")

func _build(ndiff: int) -> void:
	elements.clear()
	diffs.clear()
	var local := RandomNumberGenerator.new()
	local.seed = 14262 + level * 1313
	# Slot grid keeps elements spread out and readable.
	var cols := 6
	var rows := 5
	var slots: Array = []
	for gy in rows:
		for gx in cols:
			slots.append(Vector2((float(gx) + 0.5) / float(cols), (float(gy) + 0.5) / float(rows)))
	slots.shuffle()
	var kinds: Array = THEME_KINDS[theme]
	var count := mini(24 + level, slots.size())
	for i in count:
		var p: Vector2 = slots[i]
		p += Vector2(local.randf_range(-0.035, 0.035), local.randf_range(-0.045, 0.045))
		elements.append({"kind": int(kinds[local.randi() % kinds.size()]),
			"x": clampf(p.x, 0.07, 0.93), "y": clampf(p.y, 0.10, 0.92),
			"s": local.randf_range(0.75, 1.15), "ci": local.randi() % EL_COLORS.size()})
	# Choose distinct elements to mutate; cycle the four difference types.
	var order: Array = []
	for i in elements.size():
		order.append(i)
	order.shuffle()
	var types := [0, 1, 2, 3]
	types.shuffle()
	for d in ndiff:
		var idx: int = int(order[d])
		var e: Dictionary = elements[idx]
		var t: int = int(types[d % types.size()])
		var diff := {"idx": idx, "type": t, "found": false,
			"x": float(e["x"]), "y": float(e["y"]),
			"ci2": (int(e["ci"]) + 1 + local.randi() % (EL_COLORS.size() - 1)) % EL_COLORS.size(),
			"dx": local.randf_range(0.10, 0.16) * (1.0 if local.randf() < 0.5 else -1.0),
			"dy": local.randf_range(-0.10, 0.10)}
		if t == 2: # moved: keep the new spot inside the panel
			diff["x"] = clampf(float(e["x"]) + float(diff["dx"]), 0.08, 0.92)
			diff["y"] = clampf(float(e["y"]) + float(diff["dy"]), 0.10, 0.90)
		if t == 3: # extra element appears only on the right
			diff["x"] = clampf(float(e["x"]) + float(diff["dx"]) * 0.9, 0.08, 0.92)
			diff["y"] = clampf(float(e["y"]) + 0.14, 0.10, 0.90)
		diffs.append(diff)

func game_update(delta: float) -> void:
	if ended:
		return
	time_left -= delta
	wrong_t = maxf(0.0, wrong_t - delta)
	if time_left <= 0.0:
		time_left = 0.0
		ended = true
		finish_game(false, "Time's up! You spotted " + str(found_count) + " of " + str(diffs.size()) + " differences in " + THEMES[theme] + ".")

func game_press(pos: Vector2) -> void:
	if ended:
		return
	for side in 2:
		var pr := panel_rect(side)
		if not pr.has_point(pos):
			continue
		var np := Vector2((pos.x - pr.position.x) / pr.size.x, (pos.y - pr.position.y) / pr.size.y)
		# A difference can be tapped at its left spot or its right spot.
		for d in diffs:
			if bool(d["found"]):
				continue
			var e: Dictionary = elements[int(d["idx"])]
			var left := Vector2(float(e["x"]), float(e["y"]))
			var right := Vector2(float(d["x"]), float(d["y"]))
			var tap_r := 52.0 * S
			var hit := false
			if side == 0 and int(d["type"]) != 3:
				hit = pos.distance_to(pr.position + Vector2(left.x * pr.size.x, left.y * pr.size.y)) < tap_r
			if side == 1 and int(d["type"]) != 1:
				hit = pos.distance_to(pr.position + Vector2(right.x * pr.size.x, right.y * pr.size.y)) < tap_r
			# Missing/extra: tapping the empty spot on the other panel also counts.
			if side == 1 and int(d["type"]) == 1:
				hit = pos.distance_to(pr.position + Vector2(left.x * pr.size.x, left.y * pr.size.y)) < tap_r
			if side == 0 and int(d["type"]) == 3:
				hit = pos.distance_to(pr.position + Vector2(right.x * pr.size.x, right.y * pr.size.y)) < tap_r
			if hit:
				d["found"] = true
				found_count += 1
				add_score(150)
				burst(pos, col("accent2"), 18, 230.0)
				floater(pos + Vector2(0, -36.0 * S), "+150", col("accent2"))
				play_sfx("match", 1.0 + 0.05 * float(found_count))
				if found_count >= diffs.size():
					ended = true
					var bonus := int(time_left) * 10
					add_score(bonus)
					finish_game(true, "Every difference spotted in " + THEMES[theme] + " with " + str(int(time_left)) + "s left! Time bonus +" + str(bonus) + ".")
				return
		# Tapped a panel but no difference there.
		time_left = maxf(0.0, time_left - 5.0)
		add_score(-25)
		wrong_pos = pos
		wrong_t = 0.7
		add_shake(4.0)
		floater(pos + Vector2(0, -28.0 * S), "-5s", Color("#ff8a8a"))
		play_sfx("hit", 0.75)
		return

func setup_demo() -> void:
	time_left = 64.0
	var marked := 0
	for d in diffs:
		if marked < 2:
			d["found"] = true
			marked += 1
	found_count = marked
	score = 300

# ---------- drawing ----------
func game_draw() -> void:
	hud("SCORE  " + str(score), "FOUND  " + str(found_count) + "/" + str(diffs.size()))
	chip(Rect2(W - margin() - 196.0 * S, top_y(), 120.0 * S, 54.0 * S), "TIME  " + str(int(ceil(time_left))), 26.0)
	for side in 2:
		_draw_panel(side)
	# Progress dots along the bottom.
	var y := H - 52.0 * S
	for i in diffs.size():
		var cx := W / 2.0 + (float(i) - float(diffs.size() - 1) / 2.0) * 44.0 * S
		if bool(diffs[i]["found"]):
			draw_circle(Vector2(cx, y), 13.0 * S, Color("#8fe388"))
			draw_line(Vector2(cx - 6.0 * S, y), Vector2(cx - 1.0 * S, y + 6.0 * S), Color("#173a5e"), 3.5 * S)
			draw_line(Vector2(cx - 1.0 * S, y + 6.0 * S), Vector2(cx + 7.0 * S, y - 6.0 * S), Color("#173a5e"), 3.5 * S)
		else:
			draw_arc(Vector2(cx, y), 13.0 * S, 0.0, TAU, 28, Color(1, 1, 1, 0.6), 3.0 * S)
	if wrong_t > 0.0:
		var a := clampf(wrong_t / 0.7, 0.0, 1.0)
		var r := 20.0 * S
		draw_line(wrong_pos + Vector2(-r, -r), wrong_pos + Vector2(r, r), Color(1, 0.35, 0.35, a), 5.0 * S)
		draw_line(wrong_pos + Vector2(r, -r), wrong_pos + Vector2(-r, r), Color(1, 0.35, 0.35, a), 5.0 * S)

func _draw_panel(side: int) -> void:
	var pr := panel_rect(side)
	rr(pr.grow(7.0 * S), Color("#f4f1de"), 14.0 * S)
	_draw_backdrop(pr)
	# Elements, with this side's mutations applied.
	var diff_by_idx := {}
	for d in diffs:
		diff_by_idx[int(d["idx"])] = d
	for i in elements.size():
		var e: Dictionary = elements[i]
		var p := pr.position + Vector2(float(e["x"]) * pr.size.x, float(e["y"]) * pr.size.y)
		var ci := int(e["ci"])
		if side == 1 and diff_by_idx.has(i):
			var d: Dictionary = diff_by_idx[i]
			match int(d["type"]):
				0:
					ci = int(d["ci2"])
				1:
					continue # missing on the right
				2:
					p = pr.position + Vector2(float(d["x"]) * pr.size.x, float(d["y"]) * pr.size.y)
				3:
					pass # original stays; extra drawn below
		_draw_element(int(e["kind"]), p, 34.0 * S * float(e["s"]), Color(EL_COLORS[ci]))
	if side == 1:
		for d in diffs:
			if int(d["type"]) == 3:
				var e: Dictionary = elements[int(d["idx"])]
				var p := pr.position + Vector2(float(d["x"]) * pr.size.x, float(d["y"]) * pr.size.y)
				_draw_element(int(e["kind"]), p, 34.0 * S * float(e["s"]), Color(EL_COLORS[int(d["ci2"])]))
	# Rings on found differences, mirrored on both panels.
	for d in diffs:
		if not bool(d["found"]):
			continue
		var e: Dictionary = elements[int(d["idx"])]
		var lp := pr.position + Vector2(float(e["x"]) * pr.size.x, float(e["y"]) * pr.size.y)
		var rp := pr.position + Vector2(float(d["x"]) * pr.size.x, float(d["y"]) * pr.size.y)
		var at := lp if side == 0 else rp
		if int(d["type"]) == 3 and side == 0:
			at = rp
		if int(d["type"]) == 1 and side == 1:
			at = lp
		draw_arc(at, 46.0 * S, 0.0, TAU, 44, Color("#2ee66b"), 5.0 * S)
		draw_arc(at, 46.0 * S, 0.0, TAU, 44, Color(1, 1, 1, 0.55), 2.0 * S)
	rr(pr, Color(0, 0, 0, 0), 10.0 * S, Color(0, 0, 0, 0.25), 2)

func _draw_backdrop(pr: Rect2) -> void:
	var sky_top: Color = [Color("#8fd0f2"), Color("#a8dcf0"), Color("#7fb2e0"), Color("#9fd8ef")][theme]
	var sky_bot: Color = [Color("#dff3fb"), Color("#e6f7e0"), Color("#f6d9b8"), Color("#eaf7d8")][theme]
	for i in 14:
		var c := sky_top.lerp(sky_bot, float(i) / 13.0)
		draw_rect(Rect2(pr.position.x, pr.position.y + pr.size.y * 0.62 * float(i) / 14.0, pr.size.x, pr.size.y * 0.62 / 14.0 + 1.0), c)
	match theme:
		0: # harbour: sea + distant headland + pier
			draw_colored_polygon(PackedVector2Array([pr.position + Vector2(0, pr.size.y * 0.52),
				pr.position + Vector2(pr.size.x * 0.34, pr.size.y * 0.38),
				pr.position + Vector2(pr.size.x * 0.55, pr.size.y * 0.52)]), Color("#7ba7a0"))
			draw_rect(Rect2(pr.position.x, pr.position.y + pr.size.y * 0.62, pr.size.x, pr.size.y * 0.38), Color("#2e7fa8"))
			for i in 7:
				var wy := pr.position.y + pr.size.y * (0.68 + 0.045 * float(i))
				for j in 5:
					var wx := pr.position.x + pr.size.x * (0.06 + 0.19 * float(j) + 0.03 * float(i % 2))
					draw_arc(Vector2(wx, wy), 16.0 * S, PI * 1.08, PI * 1.92, 16, Color(1, 1, 1, 0.55), 3.0 * S)
			draw_rect(Rect2(pr.position.x, pr.position.y + pr.size.y * 0.90, pr.size.x, pr.size.y * 0.10), Color("#8a6a4a"))
			for i in 8:
				var px := pr.position.x + pr.size.x * float(i) / 7.0
				draw_line(Vector2(px, pr.position.y + pr.size.y * 0.90), Vector2(px, pr.position.y + pr.size.y), Color(0, 0, 0, 0.25), 3.0 * S)
		1, 3: # garden / meadow: rolling grass + path
			draw_colored_polygon(PackedVector2Array([pr.position + Vector2(0, pr.size.y * 0.62),
				pr.position + Vector2(pr.size.x * 0.30, pr.size.y * 0.50),
				pr.position + Vector2(pr.size.x * 0.62, pr.size.y * 0.62),
				pr.position + Vector2(pr.size.x, pr.size.y * 0.54),
				pr.position + Vector2(pr.size.x, pr.size.y), pr.position + Vector2(0, pr.size.y)]), Color("#79b657"))
			draw_rect(Rect2(pr.position.x, pr.position.y + pr.size.y * 0.78, pr.size.x, pr.size.y * 0.22), Color("#8fce6a"))
			draw_colored_polygon(PackedVector2Array([pr.position + Vector2(pr.size.x * 0.44, pr.size.y * 0.66),
				pr.position + Vector2(pr.size.x * 0.56, pr.size.y * 0.66),
				pr.position + Vector2(pr.size.x * 0.68, pr.size.y),
				pr.position + Vector2(pr.size.x * 0.32, pr.size.y)]), Color("#e8d9ae"))
			var local := RandomNumberGenerator.new()
			local.seed = 99
			for i in 40:
				var p := pr.position + Vector2(local.randf() * pr.size.x, pr.size.y * local.randf_range(0.66, 0.98))
				draw_circle(p, 3.5 * S, Color(["#ffffff", "#ffd60a", "#ff9ecb"][i % 3], 0.85))
		2: # city: skyline silhouettes + street
			var local := RandomNumberGenerator.new()
			local.seed = 1234
			var bx := pr.position.x
			while bx < pr.position.x + pr.size.x - 20.0 * S:
				var bw := local.randf_range(52.0, 92.0) * S
				var bh := pr.size.y * local.randf_range(0.30, 0.55)
				rr(Rect2(bx, pr.position.y + pr.size.y * 0.78 - bh, bw, bh), Color("#5a6f96", 0.75), 4.0 * S)
				bx += bw + 8.0 * S
			draw_rect(Rect2(pr.position.x, pr.position.y + pr.size.y * 0.78, pr.size.x, pr.size.y * 0.22), Color("#4a4f5c"))
			for i in 6:
				var dx := pr.position.x + pr.size.x * (0.05 + 0.17 * float(i))
				rr(Rect2(dx, pr.position.y + pr.size.y * 0.875, pr.size.x * 0.09, 7.0 * S), Color("#ffd60a"), 3.0 * S)
			draw_rect(Rect2(pr.position.x, pr.position.y + pr.size.y * 0.76, pr.size.x, pr.size.y * 0.035), Color("#9aa3b2"))

func _draw_element(kind: int, p: Vector2, r: float, c: Color) -> void:
	draw_circle(p + Vector2(2.0 * S, r * 0.88), r * 0.55, Color(0, 0, 0, 0.16))
	match kind:
		0: # sailboat
			draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 0.95, r * 0.45), p + Vector2(r * 0.95, r * 0.45),
				p + Vector2(r * 0.62, r * 0.90), p + Vector2(-r * 0.62, r * 0.90)]), c)
			draw_line(p + Vector2(0, r * 0.45), p + Vector2(0, -r * 1.05), Color("#6e4a2f"), 5.0 * S)
			draw_colored_polygon(PackedVector2Array([p + Vector2(r * 0.08, -r * 1.0), p + Vector2(r * 0.08, r * 0.35),
				p + Vector2(r * 0.78, r * 0.35)]), Color("#ffffff"))
			draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 0.08, -r * 0.82), p + Vector2(-r * 0.08, r * 0.35),
				p + Vector2(-r * 0.62, r * 0.35)]), c.lightened(0.35))
		1: # lighthouse
			draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 0.34, r * 0.95), p + Vector2(-r * 0.24, -r * 0.55),
				p + Vector2(r * 0.24, -r * 0.55), p + Vector2(r * 0.34, r * 0.95)]), Color("#f4f1de"))
			draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 0.30, r * 0.30), p + Vector2(r * 0.30, r * 0.30),
				p + Vector2(r * 0.27, -r * 0.08), p + Vector2(-r * 0.27, -r * 0.08)]), c)
			rr(Rect2(p + Vector2(-r * 0.30, -r * 0.92), Vector2(r * 0.60, r * 0.40)), Color("#37474f"), 4.0 * S)
			draw_circle(p + Vector2(0, -r * 0.72), r * 0.17, Color("#ffd60a"))
			draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 0.36, -r * 0.92), p + Vector2(0, -r * 1.25),
				p + Vector2(r * 0.36, -r * 0.92)]), c)
		2: # sun
			for i in 8:
				var a := float(i) * TAU / 8.0
				draw_line(p + Vector2(cos(a), sin(a)) * r * 0.62, p + Vector2(cos(a), sin(a)) * r * 0.92, c, 6.0 * S)
			draw_circle(p, r * 0.58, c)
			draw_circle(p + Vector2(-r * 0.18, -r * 0.10), r * 0.09, Color("#7a4a12"))
			draw_circle(p + Vector2(r * 0.18, -r * 0.10), r * 0.09, Color("#7a4a12"))
			draw_arc(p + Vector2(0, r * 0.05), r * 0.26, PI * 0.15, PI * 0.85, 20, Color("#7a4a12"), 4.0 * S)
		3: # cloud
			for off in [Vector2(-0.45, 0.12), Vector2(0.0, -0.18), Vector2(0.48, 0.10)]:
				draw_circle(p + off * r, r * 0.42, Color("#ffffff"))
			rr(Rect2(p + Vector2(-r * 0.85, -r * 0.05), Vector2(r * 1.70, r * 0.48)), Color("#ffffff"), r * 0.24)
			draw_circle(p + Vector2(-r * 0.30, -r * 0.28), r * 0.20, Color(1, 1, 1, 0.9))
		4: # gull
			draw_arc(p + Vector2(-r * 0.42, 0), r * 0.45, PI * 1.15, PI * 1.95, 20, Color("#37474f"), 5.0 * S)
			draw_arc(p + Vector2(r * 0.42, 0), r * 0.45, PI * 1.05, PI * 1.85, 20, Color("#37474f"), 5.0 * S)
			draw_circle(p, r * 0.16, c)
		5: # buoy
			draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 0.55, r * 0.75), p + Vector2(r * 0.55, r * 0.75),
				p + Vector2(r * 0.30, -r * 0.15), p + Vector2(-r * 0.30, -r * 0.15)]), c)
			rr(Rect2(p + Vector2(-r * 0.44, r * 0.22), Vector2(r * 0.88, r * 0.26)), Color("#ffffff"), 4.0 * S)
			draw_line(p + Vector2(0, -r * 0.15), p + Vector2(0, -r * 0.72), Color("#37474f"), 5.0 * S)
			draw_circle(p + Vector2(0, -r * 0.82), r * 0.17, Color("#ffd60a"))
		6: # cottage
			rr(Rect2(p + Vector2(-r * 0.62, -r * 0.05), Vector2(r * 1.24, r * 0.95)), Color("#f6ead2"), 4.0 * S)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 0.78, -r * 0.02), p + Vector2(0, -r * 0.85),
				p + Vector2(r * 0.78, -r * 0.02)]), c)
			rr(Rect2(p + Vector2(-r * 0.18, r * 0.38), Vector2(r * 0.36, r * 0.52)), Color("#6e4a2f"), 8.0 * S)
			rr(Rect2(p + Vector2(-r * 0.52, r * 0.16), Vector2(r * 0.28, r * 0.28)), Color("#ffe9a8"), 3.0 * S)
			rr(Rect2(p + Vector2(r * 0.26, r * 0.16), Vector2(r * 0.28, r * 0.28)), Color("#ffe9a8"), 3.0 * S)
		7: # flag
			draw_line(p + Vector2(-r * 0.35, r * 0.95), p + Vector2(-r * 0.35, -r * 0.95), Color("#6e4a2f"), 6.0 * S)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 0.35, -r * 0.95),
				p + Vector2(r * 0.85, -r * 0.68), p + Vector2(-r * 0.35, -r * 0.38)]), c)
			draw_circle(p + Vector2(-r * 0.35, -r * 1.02), r * 0.13, Color("#ffd60a"))
		8: # tree
			rr(Rect2(p + Vector2(-r * 0.13, r * 0.10), Vector2(r * 0.26, r * 0.85)), Color("#6e4a2f"), 5.0 * S)
			for off in [Vector2(0, -0.62), Vector2(-0.45, -0.18), Vector2(0.45, -0.18), Vector2(0, -0.10)]:
				draw_circle(p + off * r, r * 0.48, Color("#3f8a4e"))
			for off in [Vector2(-0.35, -0.45), Vector2(0.30, -0.62), Vector2(0.05, -0.15), Vector2(-0.55, -0.05)]:
				draw_circle(p + off * r, r * 0.13, c)
		9: # flower
			draw_line(p + Vector2(0, r * 0.95), p + Vector2(0, -r * 0.05), Color("#3f8a4e"), 6.0 * S)
			draw_circle(p + Vector2(-r * 0.30, r * 0.55), r * 0.24, Color("#57a05e"))
			for i in 6:
				var a := float(i) * TAU / 6.0
				draw_circle(p + Vector2(0, -r * 0.42) + Vector2(cos(a), sin(a)) * r * 0.34, r * 0.27, c)
			draw_circle(p + Vector2(0, -r * 0.42), r * 0.24, Color("#ffd60a"))
		10: # bench
			for i in 2:
				rr(Rect2(p + Vector2(-r * 0.85, -r * (0.52 - 0.30 * float(i))), Vector2(r * 1.70, r * 0.20)), c, 5.0 * S)
			rr(Rect2(p + Vector2(-r * 0.88, r * 0.18), Vector2(r * 1.76, r * 0.22)), c.darkened(0.12), 5.0 * S)
			for side in [-0.68, 0.68]:
				draw_line(p + Vector2(side * r, r * 0.38), p + Vector2(side * r, r * 0.92), Color("#37474f"), 7.0 * S)
		11: # butterfly
			for side in [-1.0, 1.0]:
				draw_circle(p + Vector2(side * r * 0.45, -r * 0.28), r * 0.42, c)
				draw_circle(p + Vector2(side * r * 0.40, r * 0.35), r * 0.34, c.lightened(0.3))
				draw_circle(p + Vector2(side * r * 0.45, -r * 0.28), r * 0.15, Color(1, 1, 1, 0.75))
			rr(Rect2(p + Vector2(-r * 0.11, -r * 0.55), Vector2(r * 0.22, r * 1.15)), Color("#33334a"), 8.0 * S)
		12: # kite
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r * 0.95), p + Vector2(r * 0.62, -r * 0.10),
				p + Vector2(0, r * 0.85), p + Vector2(-r * 0.62, -r * 0.10)]), c)
			draw_line(p + Vector2(0, -r * 0.95), p + Vector2(0, r * 0.85), Color(1, 1, 1, 0.6), 3.0 * S)
			draw_line(p + Vector2(-r * 0.62, -r * 0.10), p + Vector2(r * 0.62, -r * 0.10), Color(1, 1, 1, 0.6), 3.0 * S)
			for i in 3:
				var tp := p + Vector2(sin(float(i) * 1.7) * r * 0.22, r * (1.0 + 0.28 * float(i)))
				draw_colored_polygon(PackedVector2Array([tp + Vector2(-r * 0.16, 0), tp + Vector2(r * 0.16, 0),
					tp + Vector2(0, r * 0.20)]), Color(EL_COLORS[(i * 2 + 1) % EL_COLORS.size()]))
		13: # mushroom
			rr(Rect2(p + Vector2(-r * 0.26, -r * 0.05), Vector2(r * 0.52, r * 0.85)), Color("#f0e6d2"), 8.0 * S)
			draw_arc(p + Vector2(0, r * 0.02), r * 0.80, PI, TAU, 32, c, r * 0.68)
			for off in [Vector2(-0.42, -0.38), Vector2(0.05, -0.58), Vector2(0.45, -0.30)]:
				draw_circle(p + off * r, r * 0.13, Color(1, 1, 1, 0.9))
		14: # building
			rr(Rect2(p + Vector2(-r * 0.58, -r * 0.95), Vector2(r * 1.16, r * 1.90)), c, 5.0 * S)
			for row in 4:
				for col_i in 3:
					var wp := p + Vector2((float(col_i) - 1.0) * r * 0.36, -r * 0.68 + float(row) * r * 0.42)
					rr(Rect2(wp - Vector2(r * 0.11, r * 0.13), Vector2(r * 0.22, r * 0.26)),
						Color("#ffe9a8") if (row + col_i) % 2 == 0 else Color("#bfe3f2"), 2.0 * S)
			rr(Rect2(p + Vector2(-r * 0.66, -r * 1.08), Vector2(r * 1.32, r * 0.18)), c.darkened(0.25), 4.0 * S)
		15: # car
			rr(Rect2(p + Vector2(-r * 0.92, -r * 0.05), Vector2(r * 1.84, r * 0.52)), c, 14.0 * S)
			rr(Rect2(p + Vector2(-r * 0.55, -r * 0.52), Vector2(r * 1.05, r * 0.52)), c.lightened(0.12), 14.0 * S)
			rr(Rect2(p + Vector2(-r * 0.44, -r * 0.44), Vector2(r * 0.40, r * 0.34)), Color("#bfe3f2"), 5.0 * S)
			rr(Rect2(p + Vector2(r * 0.06, -r * 0.44), Vector2(r * 0.36, r * 0.34)), Color("#bfe3f2"), 5.0 * S)
			for side in [-0.58, 0.58]:
				draw_circle(p + Vector2(side * r, r * 0.48), r * 0.26, Color("#263238"))
				draw_circle(p + Vector2(side * r, r * 0.48), r * 0.12, Color("#cfd8dc"))
			draw_circle(p + Vector2(r * 0.86, r * 0.16), r * 0.11, Color("#ffe9a8"))
		16: # street lamp
			draw_line(p + Vector2(0, r * 0.95), p + Vector2(0, -r * 0.62), Color("#37474f"), 7.0 * S)
			draw_circle(p + Vector2(0, -r * 0.78), r * 0.55, Color(1.0, 0.85, 0.4, 0.22))
			draw_circle(p + Vector2(0, -r * 0.78), r * 0.27, c)
			draw_arc(p + Vector2(0, -r * 0.78), r * 0.34, PI, TAU, 24, Color("#37474f"), 6.0 * S)
			draw_line(p + Vector2(-r * 0.30, r * 0.95), p + Vector2(r * 0.30, r * 0.95), Color("#37474f"), 8.0 * S)
		_: # balloon
			draw_circle(p + Vector2(0, -r * 0.42), r * 0.62, c)
			draw_circle(p + Vector2(-r * 0.22, -r * 0.62), r * 0.18, Color(1, 1, 1, 0.55))
			draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 0.12, r * 0.16), p + Vector2(r * 0.12, r * 0.16),
				p + Vector2(0, r * 0.34)]), c.darkened(0.2))
			var pts := PackedVector2Array()
			for i in 9:
				var t := float(i) / 8.0
				pts.append(p + Vector2(sin(t * 5.0) * r * 0.14, lerpf(r * 0.34, r * 1.05, t)))
			draw_polyline(pts, Color("#6e4a2f"), 3.5 * S)

func draw_emblem(center: Vector2, r: float) -> void:
	# Twin picture cards, one detail ringed.
	draw_circle(center, r, Color("#1d4a73"))
	for side in [-1.0, 1.0]:
		var card := Rect2(center + Vector2(side * r * 0.52 - r * 0.44, -r * 0.58), Vector2(r * 0.88, r * 1.16))
		rr(card, Color("#f4f1de"), r * 0.08)
		rr(Rect2(card.position + Vector2(r * 0.07, r * 0.07), card.size - Vector2(r * 0.14, r * 0.14)), Color("#a8dcf0"), r * 0.05)
		var inner := Rect2(card.position + Vector2(r * 0.07, r * 0.07), card.size - Vector2(r * 0.14, r * 0.14))
		draw_circle(inner.position + Vector2(inner.size.x * 0.74, inner.size.y * 0.24), r * 0.13, Color("#ffd60a"))
		draw_colored_polygon(PackedVector2Array([inner.position + Vector2(0, inner.size.y),
			inner.position + Vector2(inner.size.x * 0.5, inner.size.y * 0.45),
			inner.position + Vector2(inner.size.x, inner.size.y)]), Color("#79b657"))
		draw_circle(inner.position + Vector2(inner.size.x * 0.30, inner.size.y * 0.62), r * 0.12, Color("#3f8a4e"))
		rr(Rect2(inner.position + Vector2(inner.size.x * 0.26, inner.size.y * 0.66), Vector2(r * 0.08, r * 0.20)), Color("#6e4a2f"), r * 0.03)
		if side > 0.0:
			draw_circle(inner.position + Vector2(inner.size.x * 0.74, inner.size.y * 0.24), r * 0.13, Color("#ff8a3d"))
			draw_arc(inner.position + Vector2(inner.size.x * 0.74, inner.size.y * 0.24), r * 0.21, 0.0, TAU, 36, Color("#e63946"), r * 0.055)
