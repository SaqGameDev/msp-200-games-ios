extends "res://scripts/framework.gd"
# Weather Lab Forecaster — read the instruments, predict tomorrow, learn why!
const WEATHERS := [
	{"name": "Sunny", "color": Color("#ffb703"), "icon": "sun"}, {"name": "Rain", "color": Color("#4361ee"), "icon": "rain"},
	{"name": "Storm", "color": Color("#7b2cbf"), "icon": "storm"}, {"name": "Snow", "color": Color("#7fd4f7"), "icon": "snow"}, {"name": "Fog", "color": Color("#aebfd0"), "icon": "fog"},
]
const TEMP_BANDS := [
	{"name": "Freezing", "range": "below 0°", "color": Color("#38b6c9")}, {"name": "Cool", "range": "0° – 15°", "color": Color("#2a9d8f")}, {"name": "Warm", "range": "over 15°", "color": Color("#ff7b1c")},
]
const CLOUDS := ["Clear sky", "Wispy cirrus", "Fluffy cumulus", "Grey stratus", "Towering cumulonimbus", "Low fog bank"]
# instrument profiles per weather: [temp, pressure, humidity, wind, cloud_idx]
const PROFILES := [
	[24.0, 1024.0, 38.0, 10.0, 1], # sunny: warm, high pressure, dry, calm
	[13.0, 1002.0, 84.0, 22.0, 3], # rain: mild, low pressure, humid
	[19.0, 985.0, 78.0, 55.0, 4],  # storm: very low pressure, strong wind, towering clouds
	[-3.0, 1008.0, 72.0, 16.0, 3], # snow: freezing, humid
	[7.0, 1016.0, 96.0, 4.0, 5],   # fog: cool, saturated, calm
]
const EXPLAINS := [
	"High pressure pushes air down and clears clouds away. Dry air and wispy cirrus mean sunshine is on its way!", "Low pressure lets moist air rise and cool, so water condenses into grey stratus clouds — and falls as rain.",
	"Very low pressure plus towering cumulonimbus clouds and strong wind are the classic recipe for a thunderstorm!", "Freezing temperatures with humid air mean precipitation falls as snowflakes instead of raindrops.",
	"Calm air saturated with moisture cools overnight and condenses near the ground — that's fog. Drive carefully!",
]
const CLUES := [
	"High pressure + dry air + wispy clouds", "Low pressure + humid air + grey blanket cloud", "Very low pressure + towering clouds + strong wind", "Freezing + humid air",
	"Saturated air + almost no wind",
]
var round_idx: int = 0
var rounds_total: int = 8
var correct_weather: int = 0
var correct_temp: int = 0
var streak: int = 0
var best_streak: int = 0
var phase: int = 0 # 0 predict weather, 1 predict temp, 2 reveal
var truth: int = 0
var temp: float = 20.0
var pressure: float = 1015.0
var humidity: float = 50.0
var wind: float = 12.0
var cloud_idx: int = 0
var picked_weather: int = -1
var picked_temp: int = -1
var reveal_t: float = 0.0
var needle_wobble: float = 0.0
var elapsed: float = 0.0
var history: Array = [] # bool per round (weather correct)
func config() -> Dictionary:
	return {
		"title": "Weather Lab Forecaster",
		"tagline": "Read the instruments. Predict tomorrow's weather!",
		"howto": "Each round your weather lab shows five instruments: thermometer, barometer (air pressure), hygrometer (humidity), wind gauge and the sky itself.\n\nStudy the clues, then predict TOMORROW: first the weather (sunny, rain, storm, snow or fog), then the temperature band. The sky then reveals what really happened, with an explanation of why.\n\nQuick guide: high pressure + dry = sunny. Low pressure + humid = rain. Very low pressure + towering clouds + strong wind = storm. Freezing + humid = snow. Saturated + calm = fog.\n\nForecast most rounds correctly to earn your meteorologist badge. Higher levels make the instruments trickier and more ambiguous!",
		"seed": 10030, "sfx_base": 783.99,
		"music_notes": [783.99, 659.3, 587.3, 659.3, 783.99, 880.0],
		"palette": {"bg_top": Color("#1d4e89"), "bg_bottom": Color("#7fb8d8"), "accent": Color("#ffb703"), "accent2": Color("#38e1ff"), "panel": Color("#173d6b")},
		"over_demo": "The forecast said sunshine. It snowed. The lab needs more practice!",
	}
func game_start() -> void:
	round_idx = 0
	rounds_total = 7 + mini(5, level)
	correct_weather = 0
	correct_temp = 0
	streak = 0
	best_streak = 0
	history.clear()
	elapsed = 0.0
	_new_round()
	set_hint("Read the instruments, then predict tomorrow!")
func _new_round() -> void:
	truth = rng.randi_range(0, WEATHERS.size() - 1)
	var prof: Array = PROFILES[truth]
	# ambiguity grows with level: readings drift toward neighbouring profiles
	var noise := 0.55 + level * 0.16
	temp = float(prof[0]) + rng.randf_range(-4.5, 4.5) * noise
	pressure = float(prof[1]) + rng.randf_range(-9.0, 9.0) * noise
	humidity = clampf(float(prof[2]) + rng.randf_range(-13.0, 13.0) * noise, 5.0, 100.0)
	wind = maxf(0.0, float(prof[3]) + rng.randf_range(-9.0, 9.0) * noise)
	cloud_idx = int(prof[4])
	if level >= 3 and rng.randf() < 0.22:
		# occasionally a misleading sky
		cloud_idx = clampi(cloud_idx + rng.randi_range(-1, 1), 0, CLOUDS.size() - 1)
	# keep truth self-consistent for snow/sunny temperature bands
	if truth == 3:
		temp = minf(temp, -0.6)
	if truth == 0:
		temp = maxf(temp, 15.6)
	temp = snappedf(temp, 0.5)
	pressure = snappedf(pressure, 1.0)
	humidity = snappedf(humidity, 1.0)
	wind = snappedf(wind, 1.0)
	picked_weather = -1
	picked_temp = -1
	phase = 0
	reveal_t = 0.0
func _true_temp_band() -> int:
	if temp < 0.0:
		return 0
	if temp <= 15.0:
		return 1
	return 2
func _pick_weather(idx: int) -> void:
	if phase != 0:
		return
	picked_weather = idx
	phase = 1
	play_sfx("click", 1.2)
	set_hint("Now the temperature band for tomorrow?")
func _pick_temp(idx: int) -> void:
	if phase != 1:
		return
	picked_temp = idx
	phase = 2
	reveal_t = 0.0
	var w_ok := picked_weather == truth
	var t_ok := picked_temp == _true_temp_band()
	history.append(w_ok)
	if w_ok:
		correct_weather += 1
		streak += 1
		best_streak = maxi(best_streak, streak)
	else:
		streak = 0
	if t_ok:
		correct_temp += 1
	var pts := (150 if w_ok else 0) + (80 if t_ok else 0) + (streak * 15 if w_ok else 0)
	add_score(pts)
	if w_ok and t_ok:
		play_sfx("match", 1.2)
		burst(Vector2(W * 0.5, top_y() + 300.0 * S), col("accent"), 34, 340.0)
		floater(Vector2(W * 0.5, top_y() + 250.0 * S), "PERFECT FORECAST! +" + str(pts), col("accent"))
	elif w_ok or t_ok:
		play_sfx("coin", 1.1)
		floater(Vector2(W * 0.5, top_y() + 250.0 * S), "Partly right! +" + str(pts), col("accent2"))
	else:
		play_sfx("lose", 1.25)
		add_shake(6.0)
		floater(Vector2(W * 0.5, top_y() + 250.0 * S), "The sky had other plans...", Color("#ff8a8a"))
func _next_round() -> void:
	if phase != 2:
		return
	round_idx += 1
	if round_idx >= rounds_total:
		var need := int(ceil(float(rounds_total) * 0.55))
		if correct_weather >= need:
			finish_game(true, "Meteorologist badge earned! " + str(correct_weather) + "/" + str(rounds_total) +
				" weather forecasts and " + str(correct_temp) + " temperature bands correct. Best streak x" + str(best_streak) + ".")
		else:
			finish_game(false, "Only " + str(correct_weather) + "/" + str(rounds_total) + " forecasts correct — you needed " +
				str(need) + ". Study the clues and try again, forecaster!")
		return
	_new_round()
	set_hint("Round " + str(round_idx + 1) + " of " + str(rounds_total) + " — new instruments!")
func game_button(id: String) -> bool:
	if id.begins_with("weather_"):
		_pick_weather(int(id.trim_prefix("weather_")))
		return true
	if id.begins_with("temp_"):
		_pick_temp(int(id.trim_prefix("temp_")))
		return true
	if id == "next_round":
		_next_round()
		return true
	return false
func game_key(k: int, pressed: bool) -> void:
	if not pressed:
		return
	if phase == 0 and k >= KEY_1 and k <= KEY_5:
		_pick_weather(k - KEY_1)
	elif phase == 1 and k >= KEY_1 and k <= KEY_3:
		_pick_temp(k - KEY_1)
	elif phase == 2 and (k == KEY_SPACE or k == KEY_ENTER):
		_next_round()
func game_update(delta: float) -> void:
	elapsed += delta
	needle_wobble = sin(elapsed * 2.3) * 0.02
	if phase == 2:
		reveal_t = minf(1.0, reveal_t + delta * 0.9)
func setup_demo() -> void:
	score = 860
	round_idx = 3
	rounds_total = 8
	correct_weather = 3
	correct_temp = 2
	streak = 2
	best_streak = 3
	history = [true, true, false, true]
	truth = 2
	temp = 19.0
	pressure = 986.0
	humidity = 79.0
	wind = 54.0
	cloud_idx = 4
	picked_weather = 2
	picked_temp = 2
	phase = 2
	reveal_t = 0.85
func _btn(id: String, rect: Rect2, color: Color) -> void:
	if state == State.PLAY:
		add_button(id, rect, "", color, Color.WHITE, 24.0)
	else:
		rr(rect, color, 16.0 * S, Color(1, 1, 1, 0.3), 1)
# ---------- layout ----------
func _sky_rect() -> Rect2:
	return Rect2(margin(), top_y() + 150.0 * S, W - 2.0 * margin(), 252.0 * S)
func _gauge_rect(i: int) -> Rect2:
	# four gauges in a row under the sky
	var gap := 12.0 * S
	var w := (W - 2.0 * margin() - gap * 3.0) / 4.0
	return Rect2(margin() + i * (w + gap), top_y() + 416.0 * S, w, 196.0 * S)
func _weather_rect(i: int) -> Rect2:
	var gap := 10.0 * S
	var w := (W - 2.0 * margin() - gap * 4.0) / 5.0
	return Rect2(margin() + i * (w + gap), bottom_y() - 252.0 * S, w, 150.0 * S)
func _temp_rect(i: int) -> Rect2:
	var gap := 14.0 * S
	var w := (W - 2.0 * margin() - gap * 2.0) / 3.0
	return Rect2(margin() + i * (w + gap), bottom_y() - 252.0 * S, w, 150.0 * S)
# ---------- drawing ----------
func _draw_weather_icon(c: Vector2, s: float, icon: String, colr: Color) -> void:
	match icon:
		"sun":
			for i in 8:
				var a := i * TAU / 8.0 + time * 0.3
				draw_line(c + Vector2(cos(a), sin(a)) * s * 0.66, c + Vector2(cos(a), sin(a)) * s * 0.98, colr, s * 0.16)
			draw_circle(c, s * 0.55, colr)
			draw_circle(c + Vector2(-s * 0.17, -s * 0.17), s * 0.18, Color(1, 1, 1, 0.75))
			for ex in [-0.18, 0.18]:
				draw_circle(c + Vector2(ex * s, -s * 0.05), s * 0.07, Color("#8a5a00"))
			draw_arc(c + Vector2(0, s * 0.08), s * 0.24, 0.3, PI - 0.3, 12, Color("#8a5a00"), s * 0.08)
		"rain":
			_draw_cloud(c + Vector2(0, -s * 0.35), s * 0.95, Color("#e8eef2"))
			for i in 4:
				var rx := c.x + (float(i) - 1.5) * s * 0.42
				var fall := fmod(time * 1.6 + i * 0.27, 1.0)
				draw_line(Vector2(rx, c.y + s * (0.25 + fall * 0.55)),
					Vector2(rx - s * 0.12, c.y + s * (0.5 + fall * 0.55)), colr, s * 0.13)
		"storm":
			_draw_cloud(c + Vector2(0, -s * 0.4), s * 1.0, Color("#5b5f7a"))
			var flash := 0.75 + 0.25 * sin(time * 9.0)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(s * 0.18, -s * 0.05), c + Vector2(-s * 0.28, s * 0.55),
				c + Vector2(s * 0.02, s * 0.55), c + Vector2(-s * 0.22, s * 1.05),
				c + Vector2(s * 0.42, s * 0.38), c + Vector2(s * 0.1, s * 0.38)]),
				Color(1.0, 0.84, 0.1, flash))
		"snow":
			_draw_cloud(c + Vector2(0, -s * 0.4), s * 0.95, Color("#eef6fb"))
			for i in 5:
				var sx := c.x + (float(i) - 2.0) * s * 0.42
				var fall2 := fmod(time * 0.55 + i * 0.23, 1.0)
				_draw_snowflake(Vector2(sx + sin(time * 2.0 + i) * s * 0.08, c.y + s * (0.2 + fall2 * 0.7)),
					s * 0.17, Color.WHITE)
		"fog":
			_draw_cloud(c + Vector2(0, -s * 0.45), s * 0.9, Color("#dfe7ee"))
			for i in 3:
				var fy := c.y + s * (0.18 + i * 0.34)
				var drift := sin(time * 1.4 + i * 1.6) * s * 0.12
				rr(Rect2(c.x - s * 0.85 + drift, fy, s * 1.7, s * 0.2), Color(1, 1, 1, 0.75 - i * 0.16), s * 0.1)
func _draw_cloud(c: Vector2, s: float, colr: Color) -> void:
	draw_circle(c + Vector2(-s * 0.55, s * 0.12), s * 0.42, colr)
	draw_circle(c + Vector2(0, -s * 0.18), s * 0.58, colr)
	draw_circle(c + Vector2(s * 0.58, s * 0.1), s * 0.44, colr)
	rr(Rect2(c + Vector2(-s * 0.92, -s * 0.05), Vector2(s * 1.84, s * 0.52)), colr, s * 0.26)
	draw_circle(c + Vector2(-s * 0.2, -s * 0.42), s * 0.2, Color(1, 1, 1, 0.55))
func _draw_snowflake(c: Vector2, s: float, colr: Color) -> void:
	for i in 6:
		var a := i * TAU / 6.0
		var tip := c + Vector2(cos(a), sin(a)) * s
		draw_line(c, tip, colr, s * 0.18)
		for sx in [-0.6, 0.6]:
			var mid := c + Vector2(cos(a), sin(a)) * s * 0.62
			draw_line(mid, mid + Vector2(cos(a + sx), sin(a + sx)) * s * 0.34, colr, s * 0.13)
func _draw_sky_scene(rect: Rect2) -> void:
	# sky gradient depends on phase: instruments sky (clouds) or revealed weather
	var shown := truth if phase == 2 else -1
	var top_c := Color("#3a7bd5")
	var bot_c := Color("#aee2fa")
	if shown == 0:
		top_c = Color("#2f9be8"); bot_c = Color("#c9f1ff")
	elif shown == 1:
		top_c = Color("#4a5a72"); bot_c = Color("#8fa3b8")
	elif shown == 2:
		top_c = Color("#2e2a4a"); bot_c = Color("#5b5f7a")
	elif shown == 3:
		top_c = Color("#7fb8d8"); bot_c = Color("#eef6fb")
	elif shown == 4:
		top_c = Color("#9fb4c4"); bot_c = Color("#dfe7ee")
	elif cloud_idx >= 3:
		top_c = Color("#5a6d84"); bot_c = Color("#a8bccf")
	rr(rect, bot_c, 20.0 * S, Color(1, 1, 1, 0.5), 2)
	rr(Rect2(rect.position, Vector2(rect.size.x, rect.size.y * 0.62)), top_c, 20.0 * S)
	rr(Rect2(rect.position + Vector2(0, rect.size.y * 0.45), Vector2(rect.size.x, rect.size.y * 0.2)),
		top_c.lerp(bot_c, 0.55), 6.0 * S)
	var cx := rect.get_center().x
	# hills / ground
	draw_circle(Vector2(rect.position.x + rect.size.x * 0.18, rect.position.y + rect.size.y + 30.0 * S), 130.0 * S,
		Color("#ffffff") if shown == 3 else Color("#57a639"))
	draw_circle(Vector2(rect.position.x + rect.size.x * 0.82, rect.position.y + rect.size.y + 44.0 * S), 150.0 * S,
		Color("#eef6fb") if shown == 3 else Color("#3d7a28"))
	# little lab house with weather vane + anemometer
	var hx := rect.position.x + rect.size.x * 0.80
	var hy := rect.position.y + rect.size.y - 58.0 * S
	rr(Rect2(hx - 42.0 * S, hy - 52.0 * S, 84.0 * S, 58.0 * S), Color("#fff7ea"), 6.0 * S)
	draw_colored_polygon(PackedVector2Array([Vector2(hx - 52.0 * S, hy - 50.0 * S),
		Vector2(hx, hy - 92.0 * S), Vector2(hx + 52.0 * S, hy - 50.0 * S)]), Color("#c1123b"))
	rr(Rect2(hx - 14.0 * S, hy - 34.0 * S, 28.0 * S, 40.0 * S), Color("#8a5a2b"), 5.0 * S)
	rr(Rect2(hx - 34.0 * S, hy - 40.0 * S, 20.0 * S, 20.0 * S), Color("#ffe27a"), 4.0 * S)
	draw_line(Vector2(hx, hy - 92.0 * S), Vector2(hx, hy - 128.0 * S), Color("#334155"), 4.0 * S)
	for i in 3:
		var a := time * (1.0 + wind * 0.12) + i * TAU / 3.0
		var cup := Vector2(hx, hy - 132.0 * S) + Vector2(cos(a), sin(a)) * 17.0 * S
		draw_line(Vector2(hx, hy - 132.0 * S), cup, Color("#334155"), 3.0 * S)
		draw_circle(cup, 7.0 * S, Color("#e63946"))
	# tree bending with wind
	var tx := rect.position.x + rect.size.x * 0.14
	var ty := rect.position.y + rect.size.y - 16.0 * S
	var bend := clampf(wind, 0.0, 70.0) * 0.55 * S
	draw_line(Vector2(tx, ty), Vector2(tx + bend * 0.4, ty - 74.0 * S), Color("#6e4525"), 11.0 * S)
	for o in [Vector2(0, -96), Vector2(-30, -72), Vector2(30, -72)]:
		draw_circle(Vector2(tx + bend, ty) + o * S, 30.0 * S, Color("#ffffff") if shown == 3 else Color("#2a9d4f"))
	if phase < 2:
		# instrument sky: draw the observed clouds
		match cloud_idx:
			0:
				_draw_weather_icon(Vector2(cx, rect.position.y + 78.0 * S), 44.0 * S, "sun", Color("#ffb703"))
			1:
				_draw_weather_icon(Vector2(rect.position.x + 90.0 * S, rect.position.y + 62.0 * S), 34.0 * S, "sun", Color("#ffb703"))
				for i in 3:
					var wy := rect.position.y + (56.0 + i * 34.0) * S
					draw_arc(Vector2(cx + (float(i) - 1.0) * 90.0 * S, wy), 74.0 * S, PI * 1.08, PI * 1.72, 20,
						Color(1, 1, 1, 0.85), 7.0 * S)
			2:
				for i in 3:
					_draw_cloud(Vector2(rect.position.x + rect.size.x * (0.28 + i * 0.24),
						rect.position.y + (70.0 + (i % 2) * 36.0) * S), 44.0 * S, Color.WHITE)
			3:
				rr(Rect2(rect.position + Vector2(16, 26) * S, Vector2(rect.size.x - 32.0 * S, 74.0 * S)),
					Color("#8fa3b8"), 34.0 * S)
				for i in 4:
					draw_circle(Vector2(rect.position.x + rect.size.x * (0.2 + i * 0.2), rect.position.y + 96.0 * S),
						36.0 * S, Color("#8fa3b8"))
			4:
				_draw_cloud(Vector2(cx, rect.position.y + 128.0 * S), 58.0 * S, Color("#5b5f7a"))
				_draw_cloud(Vector2(cx, rect.position.y + 74.0 * S), 44.0 * S, Color("#6e7290"))
				_draw_cloud(Vector2(cx, rect.position.y + 36.0 * S), 52.0 * S, Color("#e8eef2"))
			5:
				for i in 4:
					var fy := rect.position.y + (66.0 + i * 40.0) * S
					rr(Rect2(rect.position.x + 24.0 * S + sin(time * 1.2 + i) * 12.0 * S, fy,
						rect.size.x - 48.0 * S, 26.0 * S), Color(1, 1, 1, 0.72 - i * 0.1), 13.0 * S)
		chip(Rect2(cx - 190.0 * S, rect.position.y + rect.size.y - 52.0 * S, 380.0 * S, 42.0 * S),
			"☁ Sky: " + CLOUDS[cloud_idx], 24.0)
	else:
		# revealed tomorrow, animated, scaling in with reveal_t
		var icon_c := Vector2(cx, rect.position.y + 104.0 * S)
		var sc := 62.0 * S * (0.4 + 0.6 * reveal_t)
		if truth == 1 or truth == 2:
			var drops := 26 if truth == 1 else 38
			var dr := RandomNumberGenerator.new()
			dr.seed = 99
			for i in drops:
				var rx := rect.position.x + dr.randf() * rect.size.x
				var ry := rect.position.y + fmod(dr.randf() * rect.size.y + time * 340.0 * S, rect.size.y)
				draw_line(Vector2(rx, ry), Vector2(rx - 7.0 * S, ry + 24.0 * S), Color(0.62, 0.85, 1.0, 0.8), 4.0 * S)
		if truth == 3:
			var sr := RandomNumberGenerator.new()
			sr.seed = 55
			for i in 30:
				var sx := rect.position.x + sr.randf() * rect.size.x + sin(time * 1.8 + i) * 12.0 * S
				var sy := rect.position.y + fmod(sr.randf() * rect.size.y + time * 62.0 * S, rect.size.y)
				_draw_snowflake(Vector2(sx, sy), 8.0 * S, Color(1, 1, 1, 0.95))
		if truth == 2 and fmod(time, 2.6) < 0.14:
			draw_rect(rect, Color(1, 1, 1, 0.35))
		if truth == 4:
			for i in 5:
				var fy2 := rect.position.y + (50.0 + i * 42.0) * S
				rr(Rect2(rect.position.x + 16.0 * S + sin(time * 1.1 + i * 1.4) * 16.0 * S, fy2,
					rect.size.x - 32.0 * S, 30.0 * S), Color(1, 1, 1, 0.66), 15.0 * S)
		_draw_weather_icon(icon_c, sc, str(WEATHERS[truth]["icon"]), Color(WEATHERS[truth]["color"]))
		chip(Rect2(cx - 210.0 * S, rect.position.y + rect.size.y - 52.0 * S, 420.0 * S, 42.0 * S),
			"TOMORROW: " + str(WEATHERS[truth]["name"]).to_upper() + "  •  " + str(temp) + "°C", 25.0)
func _draw_gauge(i: int) -> void:
	var rect := _gauge_rect(i)
	rr(rect, Color(1, 1, 1, 0.94), 18.0 * S, Color(1, 1, 1, 0.6), 2)
	var c := rect.get_center() + Vector2(0, -22) * S
	match i:
		0: # thermometer
			text_center("TEMP", rect.position + Vector2(rect.size.x * 0.5, 24.0 * S), 21.0 * S, Color("#5d6d7e"), rect.size.x)
			var tube := Rect2(c.x - 11.0 * S, rect.position.y + 44.0 * S, 22.0 * S, 96.0 * S)
			rr(tube, Color("#dfe7ee"), 11.0 * S, Color("#aebfd0"), 2)
			var frac := clampf((temp + 10.0) / 45.0, 0.0, 1.0)
			var mercury := Color("#e63946") if temp > 15.0 else (Color("#ffb703") if temp >= 0.0 else Color("#38b6c9"))
			rr(Rect2(tube.position.x + 4.0 * S, tube.position.y + tube.size.y * (1.0 - frac),
				tube.size.x - 8.0 * S, tube.size.y * frac), mercury, 7.0 * S)
			draw_circle(Vector2(c.x, tube.position.y + tube.size.y + 8.0 * S), 19.0 * S, mercury)
			for t_i in 5:
				var ty := tube.position.y + tube.size.y * float(t_i) / 4.0
				draw_line(Vector2(tube.position.x + tube.size.x + 3.0 * S, ty),
					Vector2(tube.position.x + tube.size.x + 13.0 * S, ty), Color("#8d93a3"), 2.5 * S)
			text_center(str(temp) + "°C", rect.position + Vector2(rect.size.x * 0.5, rect.size.y - 24.0 * S),
				27.0 * S, mercury.darkened(0.12), rect.size.x)
		1: # barometer
			text_center("PRESSURE", rect.position + Vector2(rect.size.x * 0.5, 24.0 * S), 20.0 * S, Color("#5d6d7e"), rect.size.x)
			_draw_dial(c, 52.0 * S, clampf((pressure - 970.0) / 70.0, 0.0, 1.0),
				[Color("#7b2cbf"), Color("#4361ee"), Color("#2a9d8f"), Color("#ffb703")])
			text_center(str(int(pressure)) + " hPa", rect.position + Vector2(rect.size.x * 0.5, rect.size.y - 24.0 * S),
				25.0 * S, Color("#334155"), rect.size.x)
			text_center("LOW" if pressure < 1005.0 else ("HIGH" if pressure > 1018.0 else "STEADY"),
				c + Vector2(0, 40) * S, 18.0 * S, Color("#e63946") if pressure < 1005.0 else Color("#2a9d8f"), rect.size.x)
		2: # hygrometer
			text_center("HUMIDITY", rect.position + Vector2(rect.size.x * 0.5, 24.0 * S), 20.0 * S, Color("#5d6d7e"), rect.size.x)
			_draw_dial(c, 52.0 * S, humidity / 100.0,
				[Color("#ffb703"), Color("#2ee66b"), Color("#38b6c9"), Color("#4361ee")])
			# droplet
			var dc := c + Vector2(0, 34) * S
			draw_colored_polygon(PackedVector2Array([dc + Vector2(0, -15) * S, dc + Vector2(11, 4) * S, dc + Vector2(-11, 4) * S]), Color("#38b6c9"))
			draw_circle(dc + Vector2(0, 5) * S, 11.0 * S, Color("#38b6c9"))
			text_center(str(int(humidity)) + "%", rect.position + Vector2(rect.size.x * 0.5, rect.size.y - 24.0 * S),
				27.0 * S, Color("#1d6e8a"), rect.size.x)
		3: # wind
			text_center("WIND", rect.position + Vector2(rect.size.x * 0.5, 24.0 * S), 21.0 * S, Color("#5d6d7e"), rect.size.x)
			# windsock
			var pole_x := c.x - 34.0 * S
			draw_line(Vector2(pole_x, rect.position.y + 44.0 * S), Vector2(pole_x, rect.position.y + 140.0 * S), Color("#5d6d7e"), 6.0 * S)
			var droop := clampf(1.0 - wind / 55.0, 0.0, 1.0)
			var sock_len := 78.0 * S
			var tip := Vector2(pole_x + sock_len * (1.0 - droop * 0.45),
				rect.position.y + 52.0 * S + droop * 62.0 * S + sin(time * (2.0 + wind * 0.15)) * 4.0 * S)
			var base := Vector2(pole_x, rect.position.y + 52.0 * S)
			for seg in 4:
				var t0 := float(seg) / 4.0
				var t1 := float(seg + 1) / 4.0
				var p0 := base.lerp(tip, t0) + Vector2(0, sin(t0 * PI) * droop * 14.0 * S)
				var p1 := base.lerp(tip, t1) + Vector2(0, sin(t1 * PI) * droop * 14.0 * S)
				var w0 := (17.0 - seg * 3.2) * S
				var w1 := (17.0 - (seg + 1) * 3.2) * S
				draw_colored_polygon(PackedVector2Array([
					p0 + Vector2(0, -w0), p1 + Vector2(0, -w1), p1 + Vector2(0, w1), p0 + Vector2(0, w0)]),
					Color("#ff7b1c") if seg % 2 == 0 else Color.WHITE)
			text_center(str(int(wind)) + " km/h", rect.position + Vector2(rect.size.x * 0.5, rect.size.y - 24.0 * S),
				25.0 * S, Color("#334155"), rect.size.x)
			text_center("CALM" if wind < 10.0 else ("BREEZY" if wind < 32.0 else "STRONG!"),
				rect.position + Vector2(rect.size.x * 0.5, rect.size.y - 52.0 * S), 18.0 * S,
				Color("#e63946") if wind >= 32.0 else Color("#2a9d8f"), rect.size.x)
func _draw_dial(c: Vector2, r: float, frac: float, zone_colors: Array) -> void:
	draw_circle(c, r, Color("#eef3f7"))
	draw_arc(c, r, 0, TAU, 36, Color("#aebfd0"), 3.0 * S)
	for i in 4:
		var a0 := PI * 0.75 + i * PI * 1.5 / 4.0
		draw_arc(c, r * 0.82, a0, a0 + PI * 1.5 / 4.0 - 0.06, 14, Color(zone_colors[i]), r * 0.2)
	for i in 9:
		var a := PI * 0.75 + i * PI * 1.5 / 8.0
		draw_line(c + Vector2(cos(a), sin(a)) * r * 0.62, c + Vector2(cos(a), sin(a)) * r * 0.72,
			Color("#5d6d7e"), 2.5 * S)
	var na := PI * 0.75 + clampf(frac, 0.0, 1.0) * PI * 1.5 + needle_wobble
	draw_line(c, c + Vector2(cos(na), sin(na)) * r * 0.78, Color("#e63946"), 5.0 * S)
	draw_circle(c, r * 0.13, Color("#334155"))
func draw_emblem(c: Vector2, r: float) -> void:
	# sun + cloud + rain + snow + thermometer collage
	_draw_weather_icon(c + Vector2(-r * 0.52, -r * 0.52), r * 0.42, "sun", Color("#ffb703"))
	_draw_cloud(c + Vector2(r * 0.38, -r * 0.42), r * 0.52, Color.WHITE)
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(r * 0.5, -r * 0.02), c + Vector2(r * 0.16, r * 0.48),
		c + Vector2(r * 0.4, r * 0.48), c + Vector2(r * 0.24, r * 0.92),
		c + Vector2(r * 0.72, r * 0.36), c + Vector2(r * 0.46, r * 0.36)]), Color("#ffd60a"))
	for i in 3:
		var rx := c.x + r * (0.08 + i * 0.3)
		draw_line(Vector2(rx, c.y + r * 0.06), Vector2(rx - r * 0.08, c.y + r * 0.34), Color("#4361ee"), r * 0.07)
	_draw_snowflake(c + Vector2(-r * 0.78, r * 0.42), r * 0.24, Color.WHITE)
	_draw_snowflake(c + Vector2(-r * 0.3, r * 0.78), r * 0.18, Color("#c9f1ff"))
	# thermometer
	var tx := c.x - r * 0.52
	rr(Rect2(tx - r * 0.11, c.y + r * 0.08, r * 0.22, r * 0.72), Color.WHITE, r * 0.11, Color("#aebfd0"), 2)
	rr(Rect2(tx - r * 0.055, c.y + r * 0.34, r * 0.11, r * 0.46), Color("#e63946"), r * 0.05)
	draw_circle(Vector2(tx, c.y + r * 0.88), r * 0.19, Color("#e63946"))
	# barometer dial
	_draw_dial(c + Vector2(r * 0.72, r * 0.72), r * 0.34, 0.72,
		[Color("#7b2cbf"), Color("#4361ee"), Color("#2a9d8f"), Color("#ffb703")])
	# fog lines
	for i in 2:
		rr(Rect2(c.x - r * 1.05, c.y + r * (0.98 + i * 0.17), r * 1.15, r * 0.11), Color(1, 1, 1, 0.8 - i * 0.25), r * 0.055)
func game_draw() -> void:
	hud("SCORE  " + str(score), "ROUND " + str(mini(round_idx + 1, rounds_total)) + "/" + str(rounds_total))
	# progress dots + streak
	for i in rounds_total:
		var dc := Vector2(W * 0.5 + (float(i) - float(rounds_total - 1) / 2.0) * 34.0 * S, top_y() + 92.0 * S)
		var dc_col := Color(1, 1, 1, 0.3)
		if i < history.size():
			dc_col = Color("#2ee66b") if bool(history[i]) else Color("#ff4757")
		elif i == round_idx:
			dc_col = col("accent")
		draw_circle(dc, 12.0 * S, dc_col)
		if i < history.size():
			text_center("✓" if bool(history[i]) else "✗", dc, 17.0 * S, Color.WHITE, 30.0 * S)
	if streak >= 2:
		chip(Rect2(W - margin() - 200.0 * S, top_y() + 112.0 * S, 200.0 * S, 42.0 * S), "STREAK x" + str(streak), 23.0)
	text_center("🔬 TODAY'S INSTRUMENTS", Vector2(margin() + 170.0 * S, top_y() + 128.0 * S),
		24.0 * S, Color.WHITE, 360.0 * S)
	_draw_sky_scene(_sky_rect())
	for i in 4:
		_draw_gauge(i)
	# clue strip
	var clue := Rect2(margin(), top_y() + 626.0 * S, W - 2.0 * margin(), 50.0 * S)
	rr(clue, Color(0, 0, 0, 0.4), 15.0 * S, Color(1, 1, 1, 0.3), 1)
	if phase < 2:
		text_center("💡 Clue pattern: " + ("??? — trust the instruments!" if level >= 2 else CLUES[truth]),
			clue.get_center(), 24.0 * S, Color(1, 1, 1, 0.92), clue.size.x - 20.0 * S)
	else:
		text_center("Clue pattern was: " + CLUES[truth], clue.get_center(), 24.0 * S, col("accent2"), clue.size.x - 20.0 * S)
	if phase == 0:
		text_center("TOMORROW WILL BE...?  (tap one)", Vector2(W * 0.5, bottom_y() - 282.0 * S),
			28.0 * S, Color.WHITE, W - 60.0 * S)
		for i in WEATHERS.size():
			var rect := _weather_rect(i)
			var wc: Color = WEATHERS[i]["color"]
			_btn("weather_" + str(i), rect, Color(1, 1, 1, 0.92))
			rr(Rect2(rect.position, Vector2(rect.size.x, 12.0 * S)), wc, 6.0 * S)
			_draw_weather_icon(rect.get_center() + Vector2(0, -22) * S, 38.0 * S, str(WEATHERS[i]["icon"]), wc)
			text_center(str(i + 1) + " " + str(WEATHERS[i]["name"]), rect.get_center() + Vector2(0, 52) * S,
				24.0 * S, Color("#334155"), rect.size.x + 18.0 * S)
	elif phase == 1:
		text_center("You picked " + str(WEATHERS[picked_weather]["name"]) + ". Temperature tomorrow?",
			Vector2(W * 0.5, bottom_y() - 282.0 * S), 28.0 * S, Color.WHITE, W - 60.0 * S)
		for i in TEMP_BANDS.size():
			var rect := _temp_rect(i)
			var tc: Color = TEMP_BANDS[i]["color"]
			_btn("temp_" + str(i), rect, Color(1, 1, 1, 0.92))
			rr(Rect2(rect.position, Vector2(rect.size.x, 12.0 * S)), tc, 6.0 * S)
			var mc := rect.get_center() + Vector2(0, -28) * S
			rr(Rect2(mc.x - 9.0 * S, mc.y - 40.0 * S, 18.0 * S, 66.0 * S), Color("#dfe7ee"), 9.0 * S, Color("#aebfd0"), 2)
			var fill_frac: float = [0.18, 0.52, 0.88][i]
			rr(Rect2(mc.x - 5.0 * S, mc.y + 26.0 * S - 66.0 * S * fill_frac, 10.0 * S, 66.0 * S * fill_frac), tc, 5.0 * S)
			draw_circle(Vector2(mc.x, mc.y + 34.0 * S), 15.0 * S, tc)
			text_center(str(i + 1) + " " + str(TEMP_BANDS[i]["name"]), rect.get_center() + Vector2(0, 52) * S,
				26.0 * S, Color("#334155"), rect.size.x)
			text_center(str(TEMP_BANDS[i]["range"]), rect.get_center() + Vector2(0, 82) * S,
				21.0 * S, Color("#5d6d7e"), rect.size.x)
	else:
		var w_ok := picked_weather == truth
		var t_ok := picked_temp == _true_temp_band()
		var verdict := "🎉 Perfect forecast!" if (w_ok and t_ok) else ("👍 Partly right!" if (w_ok or t_ok) else "🌧 Not this time!")
		text_center(verdict + "  You said " + str(WEATHERS[picked_weather]["name"]) + " / " + str(TEMP_BANDS[picked_temp]["name"]),
			Vector2(W * 0.5, bottom_y() - 282.0 * S), 27.0 * S, Color.WHITE, W - 50.0 * S)
		var why := Rect2(margin(), bottom_y() - 262.0 * S, W - 2.0 * margin(), 118.0 * S)
		rr(why, Color(1, 1, 1, 0.94), 18.0 * S, col("accent"), 2)
		text_left("📚 WHY?", why.position + Vector2(20, 28) * S, 24.0 * S, Color("#8a5a00"))
		draw_wrapped(EXPLAINS[truth], W * 0.5, why.position.y + 62.0 * S, 24.0 * S,
			Color("#334155"), why.size.x - 44.0 * S, 1.22)
		if state == State.PLAY:
			add_button("next_round", Rect2(W * 0.5 - 200.0 * S, bottom_y() - 128.0 * S, 400.0 * S, 76.0 * S),
				"SEE RESULT ▶" if round_idx + 1 >= rounds_total else "NEXT DAY ▶", col("accent"), Color.WHITE, 32.0)
