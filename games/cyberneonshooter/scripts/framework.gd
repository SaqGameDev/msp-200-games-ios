# Shared framework for MST paid Godot Android games.
# Each game extends this file and overrides the game_* hooks + config().
# No ads, no IAP, no analytics, no network, no permissions. Offline only.
extends Node2D

enum State { MENU, PLAY, PAUSE, OVER, WIN, SETTINGS, HELP, PRIVACY }

var state: int = State.MENU
var prev_state: int = State.MENU
var cfg: Dictionary = {}
var W: float = 720.0
var H: float = 1280.0
var S: float = 1.0 # UI scale unit (min dimension / 720)
var safe: Rect2 = Rect2()
var time: float = 0.0
var score: int = 0
var best: int = 0
var level: int = 1
var best_level: int = 1
var new_best: bool = false
var end_title: String = "Game Over"
var end_message: String = ""
var hint_text: String = ""
var hint_timer: float = 0.0
var sound_on: bool = true
var music_on: bool = true
var buttons: Array = [] # {id, rect, label, color, text_color, font}
var hover_id: String = ""
var press_id: String = ""
var particles: Array = []
var floaters: Array = []
var shake: float = 0.0
var rng := RandomNumberGenerator.new()
var font: Font
var sfx_players: Array = []
var sfx_cache: Dictionary = {}
var music_player: AudioStreamPlayer
var shot_mode: String = ""
var shot_path: String = ""
var smoke_mode: bool = false
var screen_mode: String = ""
var started_once: bool = false
var privacy_scroll: float = 0.0

# ---------- game hooks (override) ----------
func config() -> Dictionary:
	return {}
func game_start() -> void:
	pass
func game_update(_delta: float) -> void:
	pass
func game_draw() -> void:
	pass
func game_press(_pos: Vector2) -> void:
	pass
func game_drag(_pos: Vector2, _relative: Vector2) -> void:
	pass
func game_release(_pos: Vector2) -> void:
	pass
func game_key(_keycode: int, _pressed: bool) -> void:
	pass
func game_button(_id: String) -> bool:
	return false
func draw_emblem(_center: Vector2, _r: float) -> void:
	draw_circle(_center, _r, col("accent"))
	draw_circle(_center, _r * 0.62, col("accent2"))
func setup_demo() -> void:
	pass
func next_level() -> void:
	level += 1
	start_run()

# ---------- helpers for games ----------
func col(key: String) -> Color:
	var pal: Dictionary = cfg.get("palette", {})
	return pal.get(key, Color.WHITE)
func title_text() -> String:
	return str(cfg.get("title", "Game"))
func add_score(n: int) -> void:
	score += n
func set_hint(t: String) -> void:
	hint_text = t
	hint_timer = 4.5
func burst(pos: Vector2, color: Color, count: int = 14, speed: float = 260.0) -> void:
	for i in count:
		var a := rng.randf_range(0.0, TAU)
		var v := Vector2(cos(a), sin(a)) * rng.randf_range(speed * 0.3, speed)
		particles.append({"p": pos, "v": v, "life": rng.randf_range(0.35, 0.8), "t": 0.0, "c": color, "r": rng.randf_range(3.0, 8.0) * S})
	if particles.size() > 240:
		particles = particles.slice(particles.size() - 240)
func floater(pos: Vector2, text: String, color: Color = Color.WHITE) -> void:
	floaters.append({"p": pos, "text": text, "t": 0.0, "c": color})
func add_shake(amount: float) -> void:
	shake = minf(shake + amount, 18.0)
func finish_game(won: bool, message: String = "", heading: String = "") -> void:
	end_message = message
	end_title = heading if heading != "" else ("You Win!" if won else "Game Over")
	new_best = score > best
	if new_best:
		best = score
	best_level = maxi(best_level, level)
	save_data()
	state = State.WIN if won else State.OVER
	play_sfx("win" if won else "lose")
	if won:
		for i in 5:
			burst(Vector2(W * (0.2 + 0.15 * i), H * 0.32), [col("accent"), col("accent2"), Color(1, 0.85, 0.3)][i % 3], 18, 320.0)

# ---------- lifecycle ----------
func _ready() -> void:
	cfg = config()
	rng.randomize()
	font = ThemeDB.fallback_font
	load_data()
	_update_viewport()
	get_viewport().size_changed.connect(_update_viewport)
	for i in 10:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		sfx_players.append(p)
	music_player = AudioStreamPlayer.new()
	music_player.volume_db = -16.0
	add_child(music_player)
	_parse_args()
	if shot_mode != "" or smoke_mode:
		sound_on = false
		music_on = false
	if music_on:
		_start_music()
	if smoke_mode:
		call_deferred("_run_smoke")
	elif shot_mode != "":
		call_deferred("_run_shot")
	elif screen_mode != "":
		call_deferred("_run_screen")

func _parse_args() -> void:
	for a in OS.get_cmdline_args() + OS.get_cmdline_user_args():
		if a == "--smoke":
			smoke_mode = true
		elif a.begins_with("--shot="):
			shot_mode = a.trim_prefix("--shot=")
		elif a.begins_with("--screen="):
			screen_mode = a.trim_prefix("--screen=")
		elif a.begins_with("--shot-path="):
			shot_path = a.trim_prefix("--shot-path=")

func _run_screen() -> void:
	# Screenshot launch mode (iOS Simulator): enter state and stay there.
	sound_on = false
	music_on = false
	if screen_mode == "play":
		start_run()
		setup_demo()
		for i in 30:
			if state == State.PLAY:
				game_update(1.0 / 60.0)
	elif screen_mode == "settings":
		prev_state = State.MENU
		state = State.SETTINGS
	else:
		state = State.MENU
	hint_timer = 0.0
	queue_redraw()
	print("SCREEN_READY ", screen_mode, " title=", title_text())

func _run_smoke() -> void:
	# Exercise menu -> play -> simulated updates -> pause/settings/save paths.
	start_run()
	setup_demo()
	for i in 240:
		if state == State.PLAY:
			game_update(1.0 / 60.0)
		_update_fx(1.0 / 60.0)
	state = State.PAUSE
	state = State.SETTINGS
	state = State.PRIVACY
	save_data()
	load_data()
	print("SMOKE_OK title=", title_text(), " score=", score, " best=", best, " state=", state)
	get_tree().quit(0)

func _run_shot() -> void:
	if shot_mode == "play":
		start_run()
		setup_demo()
		for i in 30:
			if state == State.PLAY:
				game_update(1.0 / 60.0)
	elif shot_mode == "settings":
		prev_state = State.MENU
		state = State.SETTINGS
	elif shot_mode == "privacy":
		prev_state = State.SETTINGS
		state = State.PRIVACY
	elif shot_mode == "over":
		start_run()
		setup_demo()
		score = maxi(score, 120)
		finish_game(false, str(cfg.get("over_demo", "Great run!")))
	else:
		state = State.MENU
	hint_timer = 0.0
	queue_redraw()
	for i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null and shot_path != "":
		var err := img.save_png(shot_path)
		print("SHOT_SAVED ", shot_path, " err=", err, " size=", img.get_size())
	else:
		printerr("SHOT_FAILED img=", img)
	get_tree().quit(0)

func _update_viewport() -> void:
	var r := get_viewport_rect().size
	W = maxf(r.x, 320.0)
	H = maxf(r.y, 320.0)
	S = clampf(minf(W, H) / 720.0, 0.65, 1.8)
	# Safe area (notches / gesture bars), converted to viewport coords.
	safe = Rect2(0, 0, W, H)
	if OS.has_feature("android") or OS.has_feature("ios"):
		var sa := DisplayServer.get_display_safe_area()
		var win := DisplayServer.window_get_size()
		if win.x > 0 and win.y > 0 and sa.size.x > 0:
			var fx := W / float(win.x)
			var fy := H / float(win.y)
			safe = Rect2(sa.position.x * fx, sa.position.y * fy, sa.size.x * fx, sa.size.y * fy)
	queue_redraw()

func margin() -> float:
	return 30.0 * S
func top_y() -> float:
	return maxf(safe.position.y, 10.0 * S) + 14.0 * S
func bottom_y() -> float:
	return minf(safe.position.y + safe.size.y, H) - 14.0 * S

func _process(delta: float) -> void:
	time += delta
	if state == State.PLAY:
		game_update(delta)
		if hint_timer > 0.0:
			hint_timer -= delta
	if state != State.PAUSE:
		_update_fx(delta)
	if shake > 0.0:
		shake = maxf(0.0, shake - delta * 40.0)
	queue_redraw()

func _update_fx(delta: float) -> void:
	for p in particles:
		p["t"] = float(p["t"]) + delta
		p["p"] = Vector2(p["p"]) + Vector2(p["v"]) * delta
		p["v"] = Vector2(p["v"]) * (1.0 - 2.2 * delta) + Vector2(0, 300.0 * S) * delta
	particles = particles.filter(func(p): return float(p["t"]) < float(p["life"]))
	for f in floaters:
		f["t"] = float(f["t"]) + delta
		f["p"] = Vector2(f["p"]) + Vector2(0, -55.0 * S) * delta
	floaters = floaters.filter(func(f): return float(f["t"]) < 1.1)

# ---------- persistence ----------
func save_path() -> String:
	return "user://save.cfg"
func save_data() -> void:
	var c := ConfigFile.new()
	c.set_value("game", "best", best)
	c.set_value("game", "best_level", best_level)
	c.set_value("settings", "sound", sound_on)
	c.set_value("settings", "music", music_on)
	c.save(save_path())
func load_data() -> void:
	var c := ConfigFile.new()
	if c.load(save_path()) == OK:
		best = int(c.get_value("game", "best", 0))
		best_level = int(c.get_value("game", "best_level", 1))
		sound_on = bool(c.get_value("settings", "sound", true))
		music_on = bool(c.get_value("settings", "music", true))

# ---------- flow ----------
func start_run() -> void:
	score = 0
	new_best = false
	started_once = true
	state = State.PLAY
	game_start()
	if music_on and not music_player.playing:
		_start_music()

func handle_button(id: String) -> void:
	if game_button(id):
		return
	match id:
		"play":
			play_sfx("click")
			level = 1
			start_run()
		"resume":
			play_sfx("click")
			state = State.PLAY
			music_player.stream_paused = false
		"pause":
			play_sfx("click")
			state = State.PAUSE
			music_player.stream_paused = true
		"restart":
			play_sfx("click")
			music_player.stream_paused = false
			start_run()
		"next":
			play_sfx("click")
			next_level()
		"menu":
			play_sfx("click")
			music_player.stream_paused = false
			state = State.MENU
		"settings":
			play_sfx("click")
			prev_state = state
			state = State.SETTINGS
		"privacy":
			play_sfx("click")
			prev_state = State.SETTINGS
			privacy_scroll = 0.0
			state = State.PRIVACY
		"help":
			play_sfx("click")
			prev_state = state
			state = State.HELP
		"back":
			play_sfx("click")
			if state == State.PRIVACY:
				state = State.SETTINGS
			else:
				state = prev_state if prev_state in [State.MENU, State.PAUSE] else State.MENU
			if state == State.PAUSE:
				music_player.stream_paused = true
		"toggle_sound":
			sound_on = not sound_on
			save_data()
			play_sfx("click")
		"toggle_music":
			music_on = not music_on
			save_data()
			if music_on:
				_start_music()
			else:
				music_player.stop()
			play_sfx("click")
		"reset_best":
			best = 0
			best_level = 1
			save_data()
			play_sfx("pop")

func go_back() -> void:
	match state:
		State.PLAY:
			state = State.PAUSE
			music_player.stream_paused = true
		State.PAUSE:
			state = State.PLAY
			music_player.stream_paused = false
		State.SETTINGS, State.HELP, State.PRIVACY:
			handle_button("back")
		State.OVER, State.WIN:
			state = State.MENU
		State.MENU:
			get_tree().quit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		go_back()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.keycode
		if k == KEY_ESCAPE or k == KEY_BACK or k == KEY_P:
			go_back()
			get_viewport().set_input_as_handled()
			return
		if state == State.PLAY:
			game_key(k, true)
		elif k == KEY_SPACE or k == KEY_ENTER:
			if state == State.MENU:
				handle_button("play")
			elif state in [State.OVER, State.WIN]:
				handle_button("restart")
	if event is InputEventKey and not event.pressed and state == State.PLAY:
		game_key(event.keycode, false)

func _input(event: InputEvent) -> void:
	var pos := Vector2.ZERO
	var pressed := false
	var released := false
	var is_pointer := false
	if event is InputEventScreenTouch:
		pos = event.position
		pressed = event.pressed
		released = not event.pressed
		is_pointer = true
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		pos = event.position
		pressed = event.pressed
		released = not event.pressed
		is_pointer = true
	elif event is InputEventScreenDrag:
		if state == State.PRIVACY:
			privacy_scroll = maxf(0.0, privacy_scroll - event.relative.y)
		elif state == State.PLAY:
			game_drag(event.position, event.relative)
		return
	elif event is InputEventMouseMotion:
		hover_id = _button_at(event.position)
		if state == State.PRIVACY and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			privacy_scroll = maxf(0.0, privacy_scroll - event.relative.y)
		elif state == State.PLAY and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			game_drag(event.position, event.relative)
		return
	if not is_pointer:
		return
	if pressed:
		press_id = _button_at(pos)
		if press_id != "":
			return
		if state == State.PLAY:
			game_press(pos)
	elif released:
		var bid := _button_at(pos)
		if bid != "" and bid == press_id:
			handle_button(bid)
		elif state == State.PLAY:
			game_release(pos)
		press_id = ""

func _button_at(pos: Vector2) -> String:
	for i in range(buttons.size() - 1, -1, -1):
		if Rect2(buttons[i]["rect"]).has_point(pos):
			return str(buttons[i]["id"])
	return ""

# ---------- audio: procedural SFX + music ----------
func _make_wav(samples: PackedFloat32Array, mix_rate: int = 22050) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		var v := int(clampf(samples[i], -1.0, 1.0) * 30000.0)
		data.encode_s16(i * 2, v)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = mix_rate
	w.stereo = false
	w.data = data
	return w

func _tone(freq0: float, freq1: float, dur: float, kind: String, vol: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(dur * rate)
	var s := PackedFloat32Array()
	s.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / rate
		var f := lerpf(freq0, freq1, float(i) / maxf(1.0, float(n)))
		phase += TAU * f / rate
		var env := 1.0 - float(i) / float(n)
		env = env * env
		var v := 0.0
		match kind:
			"square":
				v = sign(sin(phase)) * 0.55
			"triangle":
				v = asin(sin(phase)) * 0.9
			"noise":
				v = rng.randf_range(-1.0, 1.0)
			_:
				v = sin(phase) + 0.25 * sin(phase * 2.0)
		s[i] = v * env * vol * minf(1.0, t * 90.0)
	return _make_wav(s, rate)

func play_sfx(name: String, pitch: float = 1.0) -> void:
	if not sound_on:
		return
	if not sfx_cache.has(name):
		var base: float = float(cfg.get("sfx_base", 440.0))
		match name:
			"click": sfx_cache[name] = _tone(base * 1.5, base * 1.1, 0.07, "triangle", 0.5)
			"pop": sfx_cache[name] = _tone(base * 0.9, base * 1.8, 0.11, "sine", 0.65)
			"coin": sfx_cache[name] = _tone(base * 2.0, base * 3.0, 0.16, "triangle", 0.55)
			"hit": sfx_cache[name] = _tone(base * 0.55, base * 0.3, 0.14, "square", 0.4)
			"bounce": sfx_cache[name] = _tone(base * 0.8, base * 1.3, 0.09, "sine", 0.55)
			"shoot": sfx_cache[name] = _tone(base * 2.4, base * 0.7, 0.12, "square", 0.3)
			"explode": sfx_cache[name] = _tone(160.0, 45.0, 0.45, "noise", 0.8)
			"match": sfx_cache[name] = _tone(base * 1.25, base * 2.0, 0.2, "triangle", 0.6)
			"lose": sfx_cache[name] = _tone(base * 0.9, base * 0.42, 0.55, "triangle", 0.6)
			"win": sfx_cache[name] = _tone(base, base * 2.0, 0.5, "triangle", 0.6)
			"splash": sfx_cache[name] = _tone(900.0, 300.0, 0.25, "noise", 0.35)
			_: sfx_cache[name] = _tone(base, base, 0.1, "sine", 0.5)
	for p in sfx_players:
		if not p.playing:
			p.stream = sfx_cache[name]
			p.pitch_scale = pitch * rng.randf_range(0.97, 1.03)
			p.volume_db = -4.0
			p.play()
			return

func _start_music() -> void:
	if music_player == null or not music_on:
		return
	if music_player.stream == null:
		var notes: Array = cfg.get("music_notes", [261.6, 329.6, 392.0, 523.3, 392.0, 329.6])
		var rate := 22050
		var step := 0.42
		var total := int(step * notes.size() * 2 * rate)
		var s := PackedFloat32Array()
		s.resize(total)
		for i in total:
			var t := float(i) / rate
			var idx := int(t / step) % notes.size()
			var f: float = float(notes[idx])
			var lt := fmod(t, step)
			var env := exp(-lt * 3.2)
			var bass_f: float = float(notes[0]) * 0.5
			s[i] = (sin(TAU * f * t) * 0.32 + sin(TAU * f * 2.0 * t) * 0.1) * env + sin(TAU * bass_f * t) * 0.16
		var w := _make_wav(s, rate)
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = total
		music_player.stream = w
	music_player.stream_paused = false
	if not music_player.playing:
		music_player.play()

# ---------- drawing primitives ----------
func rr(rect: Rect2, color: Color, radius: float = 18.0, border: Color = Color(0, 0, 0, 0), border_w: int = 0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.corner_radius_top_left = int(radius)
	sb.corner_radius_top_right = int(radius)
	sb.corner_radius_bottom_left = int(radius)
	sb.corner_radius_bottom_right = int(radius)
	if border_w > 0:
		sb.border_color = border
		sb.set_border_width_all(border_w)
	sb.shadow_color = Color(0, 0, 0, 0.22)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 3)
	draw_style_box(sb, rect)

func text_center(t: String, center: Vector2, size: float, color: Color, width: float = -1.0) -> void:
	var w := width if width > 0.0 else W
	draw_string(font, Vector2(center.x - w / 2.0, center.y + size * 0.36), t, HORIZONTAL_ALIGNMENT_CENTER, w, int(size), color)

func text_left(t: String, pos: Vector2, size: float, color: Color) -> void:
	draw_string(font, pos + Vector2(0, size * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size), color)

func text_right(t: String, pos: Vector2, size: float, color: Color) -> void:
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size)).x
	draw_string(font, Vector2(pos.x - w, pos.y + size * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size), color)

func wrap_lines(t: String, size: float, max_w: float) -> Array:
	var lines: Array = []
	for para in t.split("\n"):
		var cur := ""
		for word in para.split(" "):
			var trial := word if cur == "" else cur + " " + word
			if font.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size)).x > max_w and cur != "":
				lines.append(cur)
				cur = word
			else:
				cur = trial
		lines.append(cur)
	return lines

func draw_wrapped(t: String, center_x: float, y: float, size: float, color: Color, max_w: float, line_h: float = 1.25) -> float:
	var lines := wrap_lines(t, size, max_w)
	for i in lines.size():
		text_center(str(lines[i]), Vector2(center_x, y + i * size * line_h), size, color, max_w + 40.0)
	return y + lines.size() * size * line_h

func add_button(id: String, rect: Rect2, label: String, color: Color, text_color: Color = Color.WHITE, font_size: float = 34.0) -> void:
	buttons.append({"id": id, "rect": rect, "label": label, "color": color, "tc": text_color, "fs": font_size})
	var r := rect
	if press_id == id:
		r = rect.grow(-3.0 * S)
	elif hover_id == id:
		r = rect.grow(2.0 * S)
	rr(r, color, 20.0 * S, Color(1, 1, 1, 0.35), 2)
	# glossy top highlight
	rr(Rect2(r.position + Vector2(6, 5) * S, Vector2(r.size.x - 12.0 * S, r.size.y * 0.42)), Color(1, 1, 1, 0.16), 16.0 * S)
	text_center(label, r.get_center(), font_size * S, text_color, r.size.x)

func chip(rect: Rect2, label: String, size: float = 28.0) -> void:
	rr(rect, Color(0, 0, 0, 0.30), rect.size.y / 2.0, Color(1, 1, 1, 0.25), 1)
	text_center(label, rect.get_center(), size * S, Color.WHITE, rect.size.x)

func draw_bg() -> void:
	var top := col("bg_top")
	var bot := col("bg_bottom")
	var strips := 28
	for i in strips:
		var c := top.lerp(bot, float(i) / float(strips - 1))
		draw_rect(Rect2(0, H * i / strips, W, H / strips + 2.0), c)
	# soft decorative orbs / stars (seeded, stable)
	var r := RandomNumberGenerator.new()
	r.seed = int(cfg.get("seed", 12345))
	for i in 42:
		var p := Vector2(r.randf() * W, r.randf() * H)
		var rad := r.randf_range(2.0, 5.0) * S
		var tw := 0.35 + 0.3 * sin(time * 1.6 + float(i) * 1.7)
		draw_circle(p, rad, Color(1, 1, 1, 0.16 * tw + 0.08))
	for i in 5:
		var p := Vector2(r.randf() * W, r.randf() * H)
		draw_circle(p, r.randf_range(70.0, 150.0) * S, Color(col("accent"), 0.07))

func panel(rect: Rect2) -> void:
	rr(rect, Color(col("panel"), 0.96), 28.0 * S, Color(1, 1, 1, 0.28), 2)

func hud(left_label: String, center_label: String = "") -> void:
	var y := top_y()
	chip(Rect2(margin(), y, 232.0 * S, 54.0 * S), left_label, 26.0)
	if center_label != "":
		chip(Rect2(W / 2.0 - 102.0 * S, y, 204.0 * S, 54.0 * S), center_label, 26.0)
	# pause button top-right
	add_button("pause", Rect2(W - margin() - 58.0 * S, y - 2.0 * S, 58.0 * S, 58.0 * S), "II", Color(0, 0, 0, 0.35), Color.WHITE, 26.0)

func draw_hint() -> void:
	if hint_timer > 0.0 and hint_text != "" and state == State.PLAY:
		var a := clampf(hint_timer / 0.8, 0.0, 1.0)
		var w := minf(W - 2.0 * margin(), 640.0 * S)
		var rect := Rect2(W / 2.0 - w / 2.0, bottom_y() - 92.0 * S, w, 64.0 * S)
		rr(rect, Color(0, 0, 0, 0.55 * a), 18.0 * S)
		text_center(hint_text, rect.get_center(), 27.0 * S, Color(1, 1, 1, a), w - 20.0 * S)

func _draw() -> void:
	buttons.clear()
	if shake > 0.0:
		draw_set_transform(Vector2(rng.randf_range(-shake, shake), rng.randf_range(-shake, shake)) * S, 0, Vector2.ONE)
	draw_bg()
	match state:
		State.MENU:
			_draw_menu()
		State.PLAY:
			game_draw()
			draw_hint()
		State.PAUSE:
			game_draw()
			_draw_overlay_pause()
		State.OVER, State.WIN:
			game_draw()
			_draw_overlay_end()
		State.SETTINGS:
			_draw_settings()
		State.HELP:
			_draw_help()
		State.PRIVACY:
			_draw_privacy()
	# particles + floaters
	for p in particles:
		var a := 1.0 - float(p["t"]) / float(p["life"])
		draw_circle(Vector2(p["p"]), float(p["r"]) * a + 1.0, Color(Color(p["c"]), a))
	for f in floaters:
		var a := 1.0 - float(f["t"]) / 1.1
		text_center(str(f["text"]), Vector2(f["p"]), 34.0 * S, Color(Color(f["c"]), a), 300.0 * S)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _draw_menu() -> void:
	var cx := W / 2.0
	var landscape := W > H
	var emblem_r := (86.0 if landscape else 112.0) * S
	var ey := top_y() + (118.0 if landscape else 210.0) * S
	# glow + emblem disc
	draw_circle(Vector2(cx, ey), emblem_r * 1.28, Color(col("accent"), 0.18))
	draw_circle(Vector2(cx, ey), emblem_r * 1.08, Color(1, 1, 1, 0.14))
	draw_emblem(Vector2(cx, ey), emblem_r)
	var ty := ey + emblem_r + 62.0 * S
	var title_size := (54.0 if landscape else 64.0) * S
	ty = draw_wrapped(title_text().to_upper(), cx, ty, title_size, Color.WHITE, W - 2.0 * margin(), 1.08)
	ty += 8.0 * S
	ty = draw_wrapped(str(cfg.get("tagline", "")), cx, ty, 29.0 * S, Color(1, 1, 1, 0.88), W - 3.0 * margin(), 1.2)
	ty += 18.0 * S
	if best > 0:
		chip(Rect2(cx - 150.0 * S, ty - 26.0 * S, 300.0 * S, 52.0 * S), "BEST  " + str(best), 27.0)
		ty += 62.0 * S
	var bw := minf(430.0 * S, W - 2.0 * margin())
	var bh := 92.0 * S
	var pulse := 1.0 + 0.02 * sin(time * 3.2)
	add_button("play", Rect2(cx - bw * pulse / 2.0, ty, bw * pulse, bh), "▶  PLAY", col("accent"), Color.WHITE, 42.0)
	ty += bh + 22.0 * S
	var bw2 := (bw - 18.0 * S) / 2.0
	add_button("help", Rect2(cx - bw / 2.0, ty, bw2, 72.0 * S), "HOW TO PLAY", Color(1, 1, 1, 0.18), Color.WHITE, 26.0)
	add_button("settings", Rect2(cx - bw / 2.0 + bw2 + 18.0 * S, ty, bw2, 72.0 * S), "SETTINGS", Color(1, 1, 1, 0.18), Color.WHITE, 26.0)
	text_center("No ads  •  Plays offline  •  No account needed", Vector2(cx, bottom_y() - 24.0 * S), 24.0 * S, Color(1, 1, 1, 0.65), W - 40.0 * S)

func _overlay_panel(h_frac: float = 0.62) -> Rect2:
	draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.45))
	var w := minf(560.0 * S, W - 2.0 * margin())
	var h := minf(H * h_frac, 760.0 * S)
	var rect := Rect2(W / 2.0 - w / 2.0, H / 2.0 - h / 2.0, w, h)
	panel(rect)
	return rect

func _draw_overlay_pause() -> void:
	var r := _overlay_panel(0.66)
	var cx := W / 2.0
	var y := r.position.y + 74.0 * S
	text_center("PAUSED", Vector2(cx, y), 52.0 * S, Color.WHITE, r.size.x)
	y += 52.0 * S
	text_center("Score  " + str(score), Vector2(cx, y), 30.0 * S, Color(1, 1, 1, 0.85), r.size.x)
	var bw := r.size.x - 72.0 * S
	y += 44.0 * S
	add_button("resume", Rect2(cx - bw / 2.0, y, bw, 84.0 * S), "▶  RESUME", col("accent"), Color.WHITE, 36.0)
	y += 104.0 * S
	add_button("restart", Rect2(cx - bw / 2.0, y, bw, 72.0 * S), "RESTART", Color(1, 1, 1, 0.18), Color.WHITE, 30.0)
	y += 90.0 * S
	add_button("settings", Rect2(cx - bw / 2.0, y, bw, 72.0 * S), "SETTINGS", Color(1, 1, 1, 0.18), Color.WHITE, 30.0)
	y += 90.0 * S
	add_button("menu", Rect2(cx - bw / 2.0, y, bw, 72.0 * S), "MAIN MENU", Color(1, 1, 1, 0.18), Color.WHITE, 30.0)

func _draw_overlay_end() -> void:
	var r := _overlay_panel(0.70)
	var cx := W / 2.0
	var y := r.position.y + 80.0 * S
	text_center(end_title.to_upper(), Vector2(cx, y), 54.0 * S, Color.WHITE, r.size.x)
	y += 58.0 * S
	if new_best and score > 0:
		chip(Rect2(cx - 140.0 * S, y - 26.0 * S, 280.0 * S, 52.0 * S), "★ NEW BEST ★", 27.0)
		y += 58.0 * S
	text_center(str(score), Vector2(cx, y + 22.0 * S), 84.0 * S, col("accent2"), r.size.x)
	y += 92.0 * S
	text_center("Best  " + str(best) + "    Level  " + str(level), Vector2(cx, y), 29.0 * S, Color(1, 1, 1, 0.85), r.size.x)
	y += 40.0 * S
	y = draw_wrapped(end_message, cx, y, 28.0 * S, Color(1, 1, 1, 0.9), r.size.x - 70.0 * S, 1.2)
	var bw := r.size.x - 72.0 * S
	y += 22.0 * S
	if state == State.WIN:
		add_button("next", Rect2(cx - bw / 2.0, y, bw, 84.0 * S), "NEXT LEVEL  ▶", col("accent"), Color.WHITE, 36.0)
	else:
		add_button("restart", Rect2(cx - bw / 2.0, y, bw, 84.0 * S), "↻  PLAY AGAIN", col("accent"), Color.WHITE, 36.0)
	y += 104.0 * S
	add_button("menu", Rect2(cx - bw / 2.0, y, bw, 72.0 * S), "MAIN MENU", Color(1, 1, 1, 0.18), Color.WHITE, 30.0)

func _draw_settings() -> void:
	var r := _overlay_panel(0.86)
	var cx := W / 2.0
	var compact := r.size.y < 700.0 * S
	var bh := (60.0 if compact else 78.0) * S
	var gap := (14.0 if compact else 20.0) * S
	var y := r.position.y + (52.0 if compact else 76.0) * S
	text_center("SETTINGS", Vector2(cx, y), (42.0 if compact else 50.0) * S, Color.WHITE, r.size.x)
	var bw := r.size.x - 72.0 * S
	y += (44.0 if compact else 62.0) * S
	add_button("toggle_sound", Rect2(cx - bw / 2.0, y, bw, bh), "SOUND FX:  " + ("ON" if sound_on else "OFF"), col("accent") if sound_on else Color(1, 1, 1, 0.18), Color.WHITE, 31.0)
	y += bh + gap
	add_button("toggle_music", Rect2(cx - bw / 2.0, y, bw, bh), "MUSIC:  " + ("ON" if music_on else "OFF"), col("accent") if music_on else Color(1, 1, 1, 0.18), Color.WHITE, 31.0)
	y += bh + gap
	add_button("reset_best", Rect2(cx - bw / 2.0, y, bw, bh), "RESET BEST SCORE", Color(1, 1, 1, 0.18), Color.WHITE, 28.0)
	y += bh + gap
	add_button("privacy", Rect2(cx - bw / 2.0, y, bw, bh), "PRIVACY POLICY", Color(1, 1, 1, 0.18), Color.WHITE, 28.0)
	add_button("back", Rect2(cx - bw / 2.0, r.position.y + r.size.y - (84.0 if compact else 104.0) * S, bw, (64.0 if compact else 76.0) * S), "←  BACK", col("accent"), Color.WHITE, 33.0)

func _draw_help() -> void:
	var r := _overlay_panel(0.80)
	var cx := W / 2.0
	var y := r.position.y + 72.0 * S
	text_center("HOW TO PLAY", Vector2(cx, y), 48.0 * S, Color.WHITE, r.size.x)
	y += 66.0 * S
	y = draw_wrapped(str(cfg.get("howto", "")), cx, y, 30.0 * S, Color(1, 1, 1, 0.94), r.size.x - 76.0 * S, 1.32)
	var bw := r.size.x - 72.0 * S
	add_button("back", Rect2(cx - bw / 2.0, r.position.y + r.size.y - 104.0 * S, bw, 76.0 * S), "←  BACK", col("accent"), Color.WHITE, 33.0)

func privacy_text() -> String:
	return ("Privacy Policy — " + title_text() + "\n\n"
		+ "Data we collect: none. " + title_text() + " does not collect, store, "
		+ "share or transmit any personal data or user data of any kind.\n\n"
		+ "No advertising, no in-app purchases, no analytics and no tracking. "
		+ "The game contains no third-party SDKs that collect data, requests no "
		+ "Android permissions, and works fully offline — it never connects to "
		+ "the internet.\n\n"
		+ "Data stored on your device: game progress, high scores and settings "
		+ "are stored only in the game's private storage on your device. This "
		+ "data never leaves your device, is not accessible to us, and is "
		+ "deleted when you uninstall the game or clear its storage.\n\n"
		+ "Purchases: this paid game is sold through Google Play. Payment is "
		+ "processed by Google; we do not receive or store your payment "
		+ "details.\n\n"
		+ "Children: this is a general-audience game and does not knowingly "
		+ "collect data from anyone, including children.\n\n"
		+ "Contact: questions about this privacy policy — [SUPPORT EMAIL]\n\n"
		+ "If this policy changes, the updated version will be posted at the "
		+ "privacy policy URL on the game's Google Play listing and in the game.")

func _draw_privacy() -> void:
	draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.45))
	var pw := minf(560.0 * S, W - 2.0 * margin())
	var ph := minf(H * 0.94, 1120.0 * S)
	var r := Rect2(W / 2.0 - pw / 2.0, H / 2.0 - ph / 2.0, pw, ph)
	panel(r)
	var cx := W / 2.0
	var y := r.position.y + 64.0 * S
	text_center("PRIVACY POLICY", Vector2(cx, y), 44.0 * S, Color.WHITE, r.size.x)
	var bw := r.size.x - 72.0 * S
	var body_top := y + 52.0 * S
	var body_bottom := r.position.y + r.size.y - 176.0 * S
	var size := 26.0 * S
	var lines := wrap_lines(privacy_text(), size, bw)
	var line_h := size * 1.28
	var content_h := lines.size() * line_h
	var max_scroll := maxf(0.0, content_h - (body_bottom - body_top))
	privacy_scroll = clampf(privacy_scroll, 0.0, max_scroll)
	for i in lines.size():
		var ly := body_top + i * line_h - privacy_scroll
		if ly < body_top - line_h * 0.5 or ly > body_bottom:
			continue
		text_center(str(lines[i]), Vector2(cx, ly), size, Color(1, 1, 1, 0.94), bw + 40.0 * S)
	if max_scroll > 0.0:
		text_center("Drag to scroll", Vector2(cx, body_bottom + 30.0 * S), 22.0 * S, Color(1, 1, 1, 0.6), bw)
	add_button("back", Rect2(cx - bw / 2.0, r.position.y + r.size.y - 104.0 * S, bw, 76.0 * S), "←  BACK", col("accent"), Color.WHITE, 33.0)
