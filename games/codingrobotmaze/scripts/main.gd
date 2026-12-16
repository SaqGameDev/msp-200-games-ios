extends "res://scripts/framework.gd"
# Coding Robot Maze — build a command program, press RUN, and guide the
# robot to the goal. Edit, retry, and beat par for bonus stars!

var grid: Array = []
var cols: int = 5
var rows: int = 5
var start_cell := Vector2.ZERO
var goal_cell := Vector2.ZERO
var robot_cell := Vector2.ZERO
var robot_dir: int = 1 # 0=N 1=E 2=S 3=W
var robot_vis := Vector2.ZERO
var robot_angle: float = PI / 2.0
var queue: Array = [] # {cmd, rep}
var mode: String = "edit" # edit / run / fail / done
var steps: Array = [] # flattened {cmd, src}
var step_idx: int = 0
var anim_t: float = 0.0
var anim_from := Vector2.ZERO
var anim_to := Vector2.ZERO
var anim_angle_from: float = 0.0
var anim_angle_to: float = 0.0
var fail_timer: float = 0.0
var attempts: int = 0
var status: String = ""
var total_score: int = 0
var finished: bool = false

const DIRS := [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]
const MAZES := [
	[".....", "..#..", "S.#.G", "..#..", "....."],
	["S.....", "#####.", "......", ".#####", "...P..", ".....G"],
	["S.......", "..##....", "..#..##.", "..#.#..G", "....#.##", ".####...", "....P.#.", ".######."],
	["S......", "######.", ".......", ".######", ".......", "....P..", "......G"],
	["S.......", "#######.", "........", ".#######", "........", "#######.", "...P....", ".......G"],
	["S........", "########.", ".........", ".########", ".........", "########.", ".........", "....P....", "........G"],
	["S.........", "#########.", "..........", ".#########", "..........", "#########.", "..........", "....P.....", "..........", ".........G"],
	["S.........", ".#########", "..........", "#########.", "..........", ".#########", ".....P....", "..........", ".####.####", ".........G"],
]
const PARS := [11, 14, 9, 16, 19, 21, 23, 24]
const CMD_LABEL := {"fwd": "FWD", "left": "LFT", "right": "RGT"}
const CMD_COL := {"fwd": Color("#06d6a0"), "left": Color("#118ab2"), "right": Color("#9b5de5")}

func config() -> Dictionary:
	return {
		"title": "Coding Robot Maze",
		"tagline": "Program the robot. Press RUN. Reach the goal!",
		"howto": "Build a program for your robot with FORWARD, TURN LEFT and TURN RIGHT, then press RUN and watch it follow your commands step by step.\n\nFrom level 2, REPEAT x2 (and x3 at level 3) makes the last command run multiple times — great for long corridors. Tap any command chip to delete it, or use UNDO and CLEAR.\n\nAvoid walls and pits! If the robot crashes, edit your program and try again. Reach the goal in par commands or fewer for a 3-star bonus. Mazes grow bigger every level.",
		"seed": 13555, "sfx_base": 493.88,
		"music_notes": [493.88, 587.33, 739.99, 987.77, 739.99, 587.33],
		"palette": {"bg_top": Color("#10182e"), "bg_bottom": Color("#1d3557"), "accent": Color("#06d6a0"), "accent2": Color("#ffd166"), "panel": Color("#1b2a4a")},
		"over_demo": "The robot is still lost in the maze — debug the program and run it again!",
	}

func maze_index() -> int:
	return (level - 1) % MAZES.size()

func par() -> int:
	return int(PARS[maze_index()])

func draw_emblem(c: Vector2, r: float) -> void:
	# mini maze with robot and goal
	var cell := r * 0.42
	var origin := c - Vector2(cell * 2.5, cell * 2.5)
	var mini := ["S..#G", ".#...", ".#.##", "...#.", "##..."]
	for yy in 5:
		for xx in 5:
			var rect := Rect2(origin + Vector2(xx, yy) * cell, Vector2(cell, cell)).grow(-2.0)
			var ch := str(mini[yy]).substr(xx, 1)
			if ch == "#":
				rr(rect, Color("#4361ee"), r * 0.05)
			else:
				rr(rect, Color(1, 1, 1, 0.16), r * 0.05)
	_draw_robot(origin + Vector2(cell * 0.5, cell * 0.5), cell * 0.42, PI / 2.0)
	_draw_star(origin + Vector2(cell * 4.5, cell * 0.5), cell * 0.36, col("accent2"))
	rr(Rect2(c.x - r * 0.72, c.y + r * 0.78, r * 1.44, r * 0.42), Color("#1b2a4a"), r * 0.14, col("accent"), 3)
	text_center("FWD > RUN", Vector2(c.x, c.y + r * 0.99), r * 0.3, Color.WHITE, r * 1.4)

func _load_maze(idx: int) -> void:
	grid = MAZES[idx]
	rows = grid.size()
	cols = str(grid[0]).length()
	for yy in rows:
		var row := str(grid[yy])
		for xx in cols:
			if row.substr(xx, 1) == "S":
				start_cell = Vector2(xx, yy)
			elif row.substr(xx, 1) == "G":
				goal_cell = Vector2(xx, yy)
	_reset_robot()

func _reset_robot() -> void:
	robot_cell = start_cell
	robot_dir = 1
	robot_vis = start_cell
	robot_angle = PI / 2.0

func game_start() -> void:
	if level == 1:
		total_score = 0
	score = total_score
	queue.clear()
	attempts = 0
	finished = false
	mode = "edit"
	_load_maze(maze_index())
	status = "Add commands, then press RUN!"
	set_hint("Program the robot to reach the star!")

func setup_demo() -> void:
	level = 3
	total_score = 650
	score = 650
	attempts = 1
	finished = false
	mode = "edit"
	_load_maze(2)
	robot_cell = Vector2(0, 4)
	robot_vis = robot_cell
	robot_dir = 1
	robot_angle = PI / 2.0
	queue = [
		{"cmd": "fwd", "rep": 3}, {"cmd": "right", "rep": 1}, {"cmd": "fwd", "rep": 2},
		{"cmd": "left", "rep": 1}, {"cmd": "fwd", "rep": 1}, {"cmd": "right", "rep": 1},
		{"cmd": "fwd", "rep": 2}, {"cmd": "left", "rep": 1},
	]
	status = "Program ready — press RUN!"

func _cell_at(cell: Vector2) -> String:
	var x := int(cell.x)
	var y := int(cell.y)
	if x < 0 or y < 0 or x >= cols or y >= rows:
		return "#"
	return str(grid[y]).substr(x, 1)

func _add_cmd(cmd: String) -> void:
	if mode != "edit" or finished:
		return
	if queue.size() >= 32:
		set_hint("Program full! Delete a command first.")
		return
	queue.append({"cmd": cmd, "rep": 1})
	play_sfx("click", 1.2)
	status = str(queue.size()) + " commands — par is " + str(par())

func _set_repeat(n: int) -> void:
	if mode != "edit" or finished:
		return
	if n == 2 and level < 2:
		set_hint("REPEAT x2 unlocks at level 2!")
		play_sfx("hit", 0.8)
		return
	if n == 3 and level < 3:
		set_hint("REPEAT x3 unlocks at level 3!")
		play_sfx("hit", 0.8)
		return
	if queue.is_empty():
		set_hint("Add a command first, then repeat it!")
		return
	queue[queue.size() - 1]["rep"] = n
	play_sfx("pop", 1.2)
	status = "Last command repeats x" + str(n)

func _run() -> void:
	if mode != "edit" or finished:
		return
	if queue.is_empty():
		set_hint("Add some commands first!")
		play_sfx("hit", 0.8)
		return
	_reset_robot()
	steps.clear()
	for i in queue.size():
		for k in int(queue[i]["rep"]):
			steps.append({"cmd": str(queue[i]["cmd"]), "src": i})
	attempts += 1
	step_idx = 0
	mode = "run"
	status = "Running..."
	play_sfx("shoot", 1.3)
	_begin_step()

func _begin_step() -> void:
	if step_idx >= steps.size():
		mode = "fail"
		fail_timer = 1.4
		status = "Program ended — goal not reached. Edit and retry!"
		play_sfx("hit", 0.8)
		return
	var cmd := str(steps[step_idx]["cmd"])
	anim_t = 0.0
	anim_from = robot_vis
	anim_angle_from = robot_angle
	if cmd == "left" or cmd == "right":
		robot_dir = (robot_dir + (3 if cmd == "left" else 1)) % 4
		anim_angle_to = anim_angle_from + (-PI / 2.0 if cmd == "left" else PI / 2.0)
		anim_to = robot_vis
		play_sfx("click", 0.9)
	else:
		anim_angle_to = anim_angle_from
		var next: Vector2 = robot_cell + Vector2(DIRS[robot_dir])
		var cell := _cell_at(next)
		if cell == "#":
			anim_to = robot_cell + DIRS[robot_dir] * 0.32
			steps[step_idx]["crash"] = true
		else:
			anim_to = next
			robot_cell = next
			steps[step_idx]["cell"] = cell

func _end_step() -> void:
	var st: Dictionary = steps[step_idx]
	robot_vis = anim_to
	robot_angle = anim_angle_to
	if bool(st.get("crash", false)):
		mode = "fail"
		fail_timer = 1.4
		add_shake(10.0)
		play_sfx("explode", 1.1)
		burst(cell_center(robot_vis), Color("#ffd166"), 16, 280.0)
		status = "CRASH! Command " + str(int(st["src"]) + 1) + " hit a wall. Edit and retry!"
		return
	var cell := str(st.get("cell", ""))
	if cell == "P":
		mode = "fail"
		fail_timer = 1.4
		add_shake(8.0)
		play_sfx("splash", 0.8)
		status = "Splash! The robot fell in a pit. Edit and retry!"
		return
	if robot_cell == goal_cell:
		_win()
		return
	if str(st["cmd"]) == "fwd":
		play_sfx("bounce", 1.1)
	step_idx += 1
	_begin_step()

func _win() -> void:
	mode = "done"
	finished = true
	var used := queue.size()
	var stars := 3 if used <= par() else (2 if used <= par() + 6 else 1)
	var gain := maxi(150, 400 + stars * 150 - (attempts - 1) * 40)
	add_score(gain)
	total_score = score
	burst(cell_center(goal_cell), col("accent2"), 30, 360.0)
	var star_text := "★".repeat(stars) + "☆".repeat(3 - stars)
	finish_game(true, star_text + "  Goal reached with " + str(used) + " commands (par " + str(par()) + ") in " + str(attempts) + (" run" if attempts == 1 else " runs") + ". +" + str(gain) + " points. Clever coding!", "Maze Solved!")

func game_update(delta: float) -> void:
	if mode == "run":
		anim_t += delta / 0.38
		var t := clampf(anim_t, 0.0, 1.0)
		var e := t * t * (3.0 - 2.0 * t)
		robot_vis = anim_from.lerp(anim_to, e)
		robot_angle = lerpf(anim_angle_from, anim_angle_to, e)
		if anim_t >= 1.0:
			_end_step()
	elif mode == "fail":
		fail_timer -= delta
		if fail_timer <= 0.0:
			mode = "edit"
			_reset_robot()
			status = "Edit your program and press RUN again!"

func game_button(id: String) -> bool:
	if id.begins_with("del"):
		if mode == "edit" and not finished:
			var i := int(id.substr(3))
			if i >= 0 and i < queue.size():
				queue.remove_at(i)
				play_sfx("pop", 0.8)
				status = str(queue.size()) + " commands — par is " + str(par())
		return true
	match id:
		"cmd_fwd":
			_add_cmd("fwd")
			return true
		"cmd_left":
			_add_cmd("left")
			return true
		"cmd_right":
			_add_cmd("right")
			return true
		"rep2":
			_set_repeat(2)
			return true
		"rep3":
			_set_repeat(3)
			return true
		"undo":
			if mode == "edit" and not queue.is_empty():
				queue.pop_back()
				play_sfx("pop", 0.8)
			return true
		"clear":
			if mode == "edit":
				queue.clear()
				play_sfx("pop", 0.7)
				status = "Program cleared."
			return true
		"run":
			_run()
			return true
		"reset":
			if mode != "run":
				mode = "edit"
				_reset_robot()
				status = "Robot reset. Press RUN when ready!"
				play_sfx("click")
			return true
	return false

func game_key(keycode: int, pressed: bool) -> void:
	if not pressed:
		return
	match keycode:
		KEY_UP, KEY_W:
			_add_cmd("fwd")
		KEY_LEFT, KEY_A:
			_add_cmd("left")
		KEY_RIGHT, KEY_D:
			_add_cmd("right")
		KEY_SPACE, KEY_ENTER:
			_run()
		KEY_BACKSPACE:
			game_button("undo")

func cell_size() -> float:
	return minf((W - 2.0 * margin()) / float(cols), 460.0 * S / float(rows))

func grid_origin() -> Vector2:
	var cs := cell_size()
	return Vector2(W / 2.0 - cs * float(cols) / 2.0, top_y() + 116.0 * S + (460.0 * S - cs * float(rows)) / 2.0)

func cell_center(cell: Vector2) -> Vector2:
	var cs := cell_size()
	return grid_origin() + (cell + Vector2(0.5, 0.5)) * cs

func _draw_star(c: Vector2, r: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + TAU * float(i) / 10.0
		var rr2 := r if i % 2 == 0 else r * 0.48
		pts.append(c + Vector2(cos(a), sin(a)) * rr2)
	draw_colored_polygon(pts, color)
	var outline := PackedVector2Array(pts)
	outline.append(pts[0])
	draw_polyline(outline, color.darkened(0.3), 3.0 * S)

func _draw_robot(c: Vector2, r: float, angle: float) -> void:
	var fwd := Vector2(sin(angle), -cos(angle))
	var side := Vector2(fwd.y, -fwd.x)
	# shadow + wheels
	draw_circle(c + Vector2(0, r * 0.55), r * 0.85, Color(0, 0, 0, 0.25))
	for sgn in [-1.0, 1.0]:
		draw_circle(c + side * sgn * r * 0.92, r * 0.34, Color("#263238"))
		draw_circle(c + side * sgn * r * 0.92, r * 0.16, Color("#90a4ae"))
	# body
	draw_circle(c, r, Color("#eceff1"))
	draw_circle(c, r, Color(0, 0, 0, 0))
	draw_arc(c, r, 0, TAU, 36, Color("#78909c"), r * 0.1)
	draw_circle(c - fwd * r * 0.18, r * 0.78, Color("#cfd8dc"))
	# face visor toward heading
	var face := c + fwd * r * 0.34
	draw_circle(face, r * 0.56, Color("#14213d"))
	for sgn in [-1.0, 1.0]:
		var eye: Vector2 = face + side * float(sgn) * r * 0.26 + fwd * r * 0.08
		draw_circle(eye, r * 0.15, Color("#06d6a0"))
		draw_circle(eye + Vector2(-r * 0.04, -r * 0.04), r * 0.05, Color.WHITE)
	# nose pointer + antenna
	draw_colored_polygon(PackedVector2Array([c + fwd * r * 1.28, c + fwd * r * 0.92 + side * r * 0.24, c + fwd * r * 0.92 - side * r * 0.24]), col("accent2"))
	var ant_base := c - fwd * r * 0.55
	draw_line(ant_base, ant_base - Vector2(0, r * 0.62), Color("#78909c"), r * 0.09)
	draw_circle(ant_base - Vector2(0, r * 0.72), r * 0.17, Color("#ff6b6b") if mode != "run" or int(time * 4.0) % 2 == 0 else col("accent"))

func game_draw() -> void:
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	var y := top_y() + 78.0 * S
	chip(Rect2(margin(), y - 26.0 * S, 250.0 * S, 52.0 * S), "MAZE " + str(maze_index() + 1) + " / 8", 26.0)
	chip(Rect2(W / 2.0 - 110.0 * S, y - 26.0 * S, 220.0 * S, 52.0 * S), "PAR  " + str(par()), 26.0)
	chip(Rect2(W - margin() - 230.0 * S, y - 26.0 * S, 230.0 * S, 52.0 * S), "RUNS  " + str(attempts), 26.0)
	# maze panel
	var panel_rect := Rect2(margin(), top_y() + 108.0 * S, W - 2.0 * margin(), 476.0 * S)
	rr(panel_rect, Color("#16233f"), 22.0 * S, Color(1, 1, 1, 0.25), 2)
	var cs := cell_size()
	var origin := grid_origin()
	for yy in rows:
		for xx in cols:
			var cell := Vector2(xx, yy)
			var rect := Rect2(origin + cell * cs, Vector2(cs, cs)).grow(-2.0 * S)
			var ch := _cell_at(cell)
			if ch == "#":
				rr(rect, Color("#4361ee"), cs * 0.16, Color("#2b3f9e"), 2)
				rr(Rect2(rect.position + Vector2(cs * 0.14, cs * 0.1), Vector2(cs * 0.72, cs * 0.3)), Color(1, 1, 1, 0.2), cs * 0.12)
			else:
				rr(rect, Color("#22355c") if (xx + yy) % 2 == 0 else Color("#1d2f52"), cs * 0.14)
			if ch == "P":
				var pc := rect.get_center()
				draw_circle(pc, cs * 0.36, Color("#05070f"))
				draw_arc(pc, cs * 0.36, 0, TAU, 24, Color("#ffd166"), 3.5 * S)
				for k in 4:
					var a := float(k) * PI / 2.0 + PI / 4.0
					draw_line(pc + Vector2(cos(a), sin(a)) * cs * 0.4, pc + Vector2(cos(a), sin(a)) * cs * 0.48, Color("#ffd166"), 4.0 * S)
			elif ch == "S":
				draw_arc(rect.get_center(), cs * 0.34, 0, TAU, 24, Color(1, 1, 1, 0.4), 3.0 * S)
				text_center("S", rect.get_center(), cs * 0.44, Color(1, 1, 1, 0.55), cs)
			elif ch == "G":
				var gc := rect.get_center()
				draw_circle(gc, cs * 0.44, Color(col("accent2"), 0.25 + 0.1 * sin(time * 4.0)))
				_draw_star(gc, cs * 0.36, col("accent2"))
	_draw_robot(cell_center(robot_vis), cs * 0.4, robot_angle)
	# status
	var sy := panel_rect.end.y + 34.0 * S
	text_center(status, Vector2(W / 2.0, sy), 28.0 * S, Color.WHITE, W - 60.0 * S)
	# program queue chips (tap to delete)
	var qy := sy + 28.0 * S
	text_left("PROGRAM " + str(queue.size()) + "/" + str(par()) + ":", Vector2(margin(), qy + 20.0 * S), 25.0 * S, Color(1, 1, 1, 0.85))
	if queue.is_empty():
		text_center("(empty — add commands below)", Vector2(W / 2.0, qy + 58.0 * S), 25.0 * S, Color(1, 1, 1, 0.5), W - 80.0 * S)
	var chip_w := 76.0 * S
	var chip_gap := 6.0 * S
	var per_row := 8
	var active_src := -1
	if mode == "run" and step_idx < steps.size():
		active_src = int(steps[step_idx]["src"])
	for i in queue.size():
		var cx := margin() + float(i % per_row) * (chip_w + chip_gap)
		var cyy := qy + 40.0 * S + float(i / per_row) * 46.0 * S
		var cmd := str(queue[i]["cmd"])
		var label := str(CMD_LABEL[cmd])
		if int(queue[i]["rep"]) > 1:
			label += " x" + str(int(queue[i]["rep"]))
		var c: Color = CMD_COL[cmd]
		if i == active_src:
			c = col("accent2")
		elif mode == "run":
			c = Color(c, 0.55)
		add_button("del" + str(i), Rect2(cx, cyy, chip_w, 40.0 * S), label, c, Color.WHITE, 21.0)
	# command buttons (fixed position below 4 chip rows)
	var by := qy + 40.0 * S + 4.0 * 46.0 * S + 14.0 * S
	var gap := 14.0 * S
	var bw := (W - 2.0 * margin() - 2.0 * gap) / 3.0
	add_button("cmd_fwd", Rect2(margin(), by, bw, 76.0 * S), "FORWARD", CMD_COL["fwd"], Color.WHITE, 28.0)
	add_button("cmd_left", Rect2(margin() + bw + gap, by, bw, 76.0 * S), "TURN LEFT", CMD_COL["left"], Color.WHITE, 28.0)
	add_button("cmd_right", Rect2(margin() + 2.0 * (bw + gap), by, bw, 76.0 * S), "TURN RIGHT", CMD_COL["right"], Color.WHITE, 28.0)
	var by2 := by + 90.0 * S
	var bw2 := (W - 2.0 * margin() - 3.0 * gap) / 4.0
	var rep2_c: Color = Color("#f15bb5") if level >= 2 else Color(1, 1, 1, 0.16)
	var rep3_c: Color = Color("#f15bb5") if level >= 3 else Color(1, 1, 1, 0.16)
	add_button("rep2", Rect2(margin(), by2, bw2, 66.0 * S), "REPEAT x2", rep2_c, Color.WHITE, 24.0)
	add_button("rep3", Rect2(margin() + bw2 + gap, by2, bw2, 66.0 * S), "REPEAT x3", rep3_c, Color.WHITE, 24.0)
	add_button("undo", Rect2(margin() + 2.0 * (bw2 + gap), by2, bw2, 66.0 * S), "UNDO", Color(1, 1, 1, 0.2), Color.WHITE, 26.0)
	add_button("clear", Rect2(margin() + 3.0 * (bw2 + gap), by2, bw2, 66.0 * S), "CLEAR", Color(1, 1, 1, 0.2), Color.WHITE, 26.0)
	var by3 := by2 + 80.0 * S
	add_button("run", Rect2(margin(), by3, W - 2.0 * margin() - 226.0 * S, 88.0 * S), "▶  RUN PROGRAM", Color("#27ae60") if mode == "edit" else Color(1, 1, 1, 0.2), Color.WHITE, 36.0)
	add_button("reset", Rect2(W - margin() - 212.0 * S, by3, 212.0 * S, 88.0 * S), "RESET", Color(1, 1, 1, 0.2), Color.WHITE, 30.0)
