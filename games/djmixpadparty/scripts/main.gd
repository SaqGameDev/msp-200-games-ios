extends "res://scripts/framework.gd"
# DJ Mix Pad Party — toggle quantized loops, fire FX, ride the crossfader
# and match the crowd's vibe requests before the set timer runs out.

const LAYERS := ["DRUMS", "BASS", "MELODY", "ARP"]
const LAYER_COLS := [Color("#ff5d8f"), Color("#ffb703"), Color("#38b6ff"), Color("#8b5cff")]
const FX_NAMES := ["RISER", "SCRATCH", "HORN", "CHOP"]
const FX_COLS := [Color("#2ee66b"), Color("#ff8a3d"), Color("#ffd60a"), Color("#ff8ac2")]
# A minor groove patterns (16th steps).
const BASS_NOTES := [55.0, 0.0, 55.0, 0.0, 65.4, 0.0, 55.0, 0.0, 49.0, 0.0, 49.0, 0.0, 73.4, 0.0, 82.4, 0.0]
const MEL_NOTES := [440.0, 0.0, 0.0, 523.3, 0.0, 0.0, 659.3, 0.0, 587.3, 0.0, 523.3, 0.0, 440.0, 0.0, 392.0, 0.0]
const ARP_NOTES := [220.0, 261.6, 329.6, 440.0, 523.3, 440.0, 329.6, 261.6, 220.0, 261.6, 329.6, 440.0, 659.3, 523.3, 440.0, 329.6]
const PROMPTS := [
	{"id": "bass_fx", "text": "Add BASS + hit an FX!"},
	{"id": "drop_drums", "text": "Drop the DRUMS out!"},
	{"id": "mel_arp", "text": "MELODY + ARP together!"},
	{"id": "all_on", "text": "ALL layers ON — full send!"},
	{"id": "breakdown", "text": "Breakdown: only DRUMS + BASS!"},
	{"id": "right_arp", "text": "Crossfader RIGHT + ARP on!"},
	{"id": "left_drums", "text": "Crossfader LEFT + DRUMS on!"},
	{"id": "fx_party", "text": "FX party: hit 2 FX pads!"},
	{"id": "no_melody", "text": "Kill the MELODY, keep BASS!"},
	{"id": "arp_fx", "text": "ARP on + hit an FX!"},
]

var layers_on: Array = [true, false, false, false]
var layers_pending: Array = [true, false, false, false] # applied at bar line
var fx_flash: Array = [0.0, 0.0, 0.0, 0.0]
var fx_cool: Array = [0.0, 0.0, 0.0, 0.0]
var crossfader: float = 0.0 # -1 left .. 1 right
var dragging_fader: bool = false
var bpm: float = 124.0
var step_idx: int = 0
var step_timer: float = 0.0
var bar_pulse: float = 0.0
var crowd: float = 35.0
var crowd_peak: float = 35.0
var set_time: float = 90.0
var prompt_idx: int = 0
var prompt_t: float = 0.0
var prompt_limit: float = 14.0
var prompts_done: int = 0
var fx_since_prompt: int = 0
var msg: String = ""
var msg_t: float = 0.0
var finished: bool = false
var tone_cache: Dictionary = {}
var drum_cache: Dictionary = {}

func config() -> Dictionary:
	return {
		"title": "DJ Mix Pad Party",
		"tagline": "Drop the loops, ride the fader, move the crowd!",
		"howto": "You're live on stage! Tap the DRUMS, BASS, MELODY and ARP pads to toggle musical loops — changes lock in on the next bar, just like a real DJ rig, so they always stay in time. Fire RISER, SCRATCH, HORN and CHOP FX pads for instant crowd-pleasers, and drag the crossfader: left boosts drums and bass, right boosts melody and arp.\n\nThe crowd shouts requests — match each vibe before its timer runs out to pump the crowd meter up. Let requests expire and the energy drains away.\n\nYou have a 90-second set. Push the crowd meter past the target peak to win the night!",
		"seed": 13959, "sfx_base": 440.0,
		"music_notes": [440.0, 523.3, 659.3, 880.0, 659.3, 523.3],
		"palette": {"bg_top": Color("#12082e"), "bg_bottom": Color("#2e0a4a"), "accent": Color("#ff5d8f"), "accent2": Color("#38b6ff"), "panel": Color("#1e1140")},
		"over_demo": "The crowd drifted off — match their requests faster and keep the layers pumping!",
	}

func crowd_target() -> float:
	return minf(68.0 + float(level - 1) * 5.0, 92.0)

func game_start() -> void:
	layers_on = [true, false, false, false]
	layers_pending = [true, false, false, false]
	fx_flash = [0.0, 0.0, 0.0, 0.0]
	fx_cool = [0.0, 0.0, 0.0, 0.0]
	crossfader = 0.0
	bpm = 120.0 + float(mini(level, 6)) * 2.0
	step_idx = 0
	step_timer = 0.0
	crowd = 35.0
	crowd_peak = 35.0
	set_time = 90.0
	prompts_done = 0
	finished = false
	msg = ""
	msg_t = 0.0
	prompt_idx = rng.randi_range(0, PROMPTS.size() - 1)
	_new_prompt(true)
	set_hint("Match the crowd request at the top!")

func _new_prompt(first: bool = false) -> void:
	fx_since_prompt = 0
	if not first:
		# Pick a request that is not already satisfied, so it always
		# asks the player to actually change something.
		for attempt in 24:
			var next := rng.randi_range(0, PROMPTS.size() - 1)
			if next == prompt_idx:
				continue
			prompt_idx = next
			if not _prompt_met():
				break
	prompt_t = 0.0
	prompt_limit = maxf(9.0, 15.0 - float(level - 1) * 0.8)

func _prompt_met() -> bool:
	var d: bool = layers_on[0]
	var b: bool = layers_on[1]
	var m: bool = layers_on[2]
	var a: bool = layers_on[3]
	match str(PROMPTS[prompt_idx]["id"]):
		"bass_fx": return b and fx_since_prompt >= 1
		"drop_drums": return not d
		"mel_arp": return m and a
		"all_on": return d and b and m and a
		"breakdown": return d and b and not m and not a
		"right_arp": return crossfader > 0.45 and a
		"left_drums": return crossfader < -0.45 and d
		"fx_party": return fx_since_prompt >= 2
		"no_melody": return not m and b
		"arp_fx": return a and fx_since_prompt >= 1
	return false

# ---------- audio ----------
func _play_stream(stream: AudioStreamWAV, vol_db: float) -> void:
	if not sound_on:
		return
	for p in sfx_players:
		if not p.playing:
			p.stream = stream
			p.pitch_scale = 1.0
			p.volume_db = vol_db
			p.play()
			return

func play_note(freq: float, kind: String, dur: float, vol_db: float) -> void:
	if not sound_on or freq <= 0.0:
		return
	var key := kind + str(int(freq))
	if not tone_cache.has(key):
		tone_cache[key] = _tone(freq, freq * 0.998, dur, kind, 0.5)
	_play_stream(tone_cache[key], vol_db)

func _drum(kind: String) -> AudioStreamWAV:
	if drum_cache.has(kind):
		return drum_cache[kind]
	var rate := 22050
	var dur := 0.30
	if kind == "hat":
		dur = 0.07
	elif kind == "clap":
		dur = 0.24
	var n := int(dur * rate)
	var s := PackedFloat32Array()
	s.resize(n)
	var r := RandomNumberGenerator.new()
	r.seed = 777
	var phase := 0.0
	var prev := 0.0
	for i in n:
		var t := float(i) / rate
		var noise := r.randf_range(-1.0, 1.0)
		var hp := noise - prev
		prev = noise
		var v := 0.0
		match kind:
			"kick":
				var f := 44.0 + 110.0 * exp(-t * 28.0)
				phase += TAU * f / rate
				v = sin(phase) * exp(-t * 11.0)
			"clap":
				v = hp * 0.55 * exp(-t * 16.0)
			"hat":
				v = hp * 0.5 * exp(-t * 90.0)
		s[i] = clampf(v, -1.0, 1.0) * 0.9
	var w := _make_wav(s, rate)
	drum_cache[kind] = w
	return w

func _fx_stream(idx: int) -> AudioStreamWAV:
	var key := "fx" + str(idx)
	if drum_cache.has(key):
		return drum_cache[key]
	var rate := 22050
	var durs := [0.9, 0.55, 0.5, 0.45]
	var n := int(float(durs[idx]) * rate)
	var s := PackedFloat32Array()
	s.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / rate
		var frac := float(i) / float(n)
		var v := 0.0
		match idx:
			0: # riser: sweep up with tremolo
				var f := 220.0 * pow(4.0, frac)
				phase += TAU * f / rate
				v = sin(phase) * frac * (0.7 + 0.3 * sin(t * 40.0)) * 0.7
			1: # scratch: pitch wobble back and forth
				var f2 := 700.0 + 520.0 * sin(t * 26.0) * (1.0 - frac * 0.4)
				phase += TAU * f2 / rate
				v = sign(sin(phase)) * 0.32 * (1.0 - frac)
			2: # horn: brassy stab chord
				var env := minf(1.0, t * 60.0) * exp(-t * 5.0)
				v = (sign(sin(TAU * 466.2 * t)) * 0.22 + sign(sin(TAU * 587.3 * t)) * 0.18
					+ sign(sin(TAU * 698.5 * t)) * 0.15) * env
			3: # vocal chop: formant-ish blips
				var seg := int(t / 0.11)
				var f3: float = [523.3, 659.3, 587.3, 784.0][seg % 4]
				phase += TAU * f3 / rate
				v = (sin(phase) + 0.6 * sin(phase * 2.7)) * exp(-fmod(t, 0.11) * 18.0) * 0.45
		s[i] = clampf(v, -1.0, 1.0)
	var w := _make_wav(s, rate)
	drum_cache[key] = w
	return w

func _layer_vol_db(layer: int) -> float:
	# Crossfader: left favours drums/bass, right favours melody/arp.
	var leftness := clampf(-crossfader, 0.0, 1.0)
	var rightness := clampf(crossfader, 0.0, 1.0)
	if layer <= 1:
		return -3.0 - rightness * 13.0 + leftness * 2.0
	return -5.0 - leftness * 13.0 + rightness * 2.0

func _trigger_step(s: int) -> void:
	if s == 0:
		bar_pulse = 1.0
		layers_on = layers_pending.duplicate() # quantized changes land on the bar
	if bool(layers_on[0]):
		var v := _layer_vol_db(0)
		if s % 4 == 0:
			_play_stream(_drum("kick"), v)
		if s == 4 or s == 12:
			_play_stream(_drum("clap"), v - 2.0)
		if s % 2 == 0:
			_play_stream(_drum("hat"), v - 7.0)
	if bool(layers_on[1]):
		play_note(float(BASS_NOTES[s]), "triangle", 0.28, _layer_vol_db(1))
	if bool(layers_on[2]):
		play_note(float(MEL_NOTES[s]), "sine", 0.42, _layer_vol_db(2))
	if bool(layers_on[3]):
		play_note(float(ARP_NOTES[s]), "square", 0.16, _layer_vol_db(3) - 6.0)

func game_update(delta: float) -> void:
	msg_t = maxf(0.0, msg_t - delta)
	bar_pulse = maxf(0.0, bar_pulse - delta * 3.0)
	for i in 4:
		fx_flash[i] = maxf(0.0, float(fx_flash[i]) - delta * 3.0)
		fx_cool[i] = maxf(0.0, float(fx_cool[i]) - delta)
	if finished:
		return
	# Beat scheduler.
	step_timer += delta
	var step_dur := 60.0 / bpm / 4.0
	while step_timer >= step_dur:
		step_timer -= step_dur
		_trigger_step(step_idx)
		step_idx = (step_idx + 1) % 16
	# Crowd dynamics: fuller mix sustains energy, silence drains it.
	var on_count := 0
	for l in layers_on:
		if bool(l):
			on_count += 1
	crowd += (float(on_count) * 0.55 - 1.15) * delta
	crowd = clampf(crowd, 0.0, 100.0)
	crowd_peak = maxf(crowd_peak, crowd)
	# Prompt logic.
	prompt_t += delta
	if _prompt_met():
		prompts_done += 1
		var bonus := int(14.0 + 10.0 * clampf(1.0 - prompt_t / prompt_limit, 0.0, 1.0))
		crowd = clampf(crowd + float(bonus), 0.0, 100.0)
		add_score(150 + bonus * 8)
		msg = "Crowd loves it! +" + str(bonus) + " energy"
		msg_t = 1.8
		play_sfx("coin", 1.15)
		burst(Vector2(W * 0.5, H * 0.30), col("accent2"), 22, 320.0)
		_new_prompt()
	elif prompt_t >= prompt_limit:
		crowd = clampf(crowd - 12.0, 0.0, 100.0)
		msg = "Request expired — crowd cools off..."
		msg_t = 1.8
		play_sfx("hit", 0.8)
		_new_prompt()
	# Set timer / win check.
	set_time -= delta
	if crowd >= 99.5:
		finished = true
		add_score(600 + int(set_time) * 8)
		finish_game(true, "The crowd hit MAXIMUM energy with " + str(int(set_time)) + "s left on the set! " + str(prompts_done) + " requests nailed. Headliner status: unlocked.")
		return
	if set_time <= 0.0:
		finished = true
		if crowd_peak >= crowd_target():
			add_score(int(crowd_peak) * 6 + prompts_done * 60)
			finish_game(true, "Set complete! Crowd peaked at " + str(int(crowd_peak)) + "% (target " + str(int(crowd_target())) + "%) with " + str(prompts_done) + " requests matched. What a night!")
		else:
			add_score(int(crowd_peak) * 3)
			finish_game(false, "Set over — crowd peaked at " + str(int(crowd_peak)) + "%, short of the " + str(int(crowd_target())) + "% target. Match requests faster and keep at least two layers running.")

# ---------- layout / input ----------
func layer_rect(i: int) -> Rect2:
	var w := minf(W * 0.155, 210.0 * S)
	var gap := 14.0 * S
	var total := w * 4.0 + gap * 3.0
	var x0 := W * 0.5 - total * 0.5
	return Rect2(x0 + float(i) * (w + gap), H * 0.545, w, H * 0.135)

func fx_rect(i: int) -> Rect2:
	var lr := layer_rect(i)
	return Rect2(lr.position.x, H * 0.705, lr.size.x, H * 0.105)

func fader_rect() -> Rect2:
	return Rect2(W * 0.30, H * 0.855, W * 0.40, 44.0 * S)

func game_press(pos: Vector2) -> void:
	if finished:
		return
	for i in 4:
		if layer_rect(i).has_point(pos):
			layers_pending[i] = not bool(layers_pending[i])
			play_sfx("pop", 1.0 + float(i) * 0.12)
			if bool(layers_pending[i]) != bool(layers_on[i]):
				msg = LAYERS[i] + (" drops in" if bool(layers_pending[i]) else " drops out") + " next bar..."
				msg_t = 1.2
			return
		if fx_rect(i).has_point(pos):
			_fire_fx(i)
			return
	if fader_rect().grow(18.0 * S).has_point(pos):
		dragging_fader = true
		_set_fader(pos.x)

func _fire_fx(i: int) -> void:
	if float(fx_cool[i]) > 0.0 or finished:
		return
	fx_cool[i] = 1.6
	fx_flash[i] = 1.0
	fx_since_prompt += 1
	crowd = clampf(crowd + 1.6, 0.0, 100.0)
	add_score(15)
	_play_stream(_fx_stream(i), -4.0)
	burst(fx_rect(i).get_center(), FX_COLS[i], 14, 260.0)

func _set_fader(x: float) -> void:
	var fr := fader_rect()
	crossfader = clampf((x - fr.get_center().x) / (fr.size.x * 0.5), -1.0, 1.0)

func game_drag(pos: Vector2, _relative: Vector2) -> void:
	if dragging_fader:
		_set_fader(pos.x)

func game_release(_pos: Vector2) -> void:
	dragging_fader = false

func game_key(k: int, pressed: bool) -> void:
	if not pressed or finished:
		return
	if k >= KEY_1 and k <= KEY_4:
		layers_pending[k - KEY_1] = not bool(layers_pending[k - KEY_1])
	elif k >= KEY_5 and k <= KEY_8:
		_fire_fx(k - KEY_5)
	elif k == KEY_LEFT:
		crossfader = clampf(crossfader - 0.2, -1.0, 1.0)
	elif k == KEY_RIGHT:
		crossfader = clampf(crossfader + 0.2, -1.0, 1.0)

func setup_demo() -> void:
	score = 2140
	layers_on = [true, true, true, false]
	layers_pending = [true, true, true, true]
	crowd = 74.0
	crowd_peak = 81.0
	set_time = 47.0
	step_idx = 6
	crossfader = 0.35
	fx_flash = [0.0, 0.8, 0.0, 0.5]
	prompts_done = 5
	prompt_idx = 2 # MELODY + ARP together (arp pending!)
	prompt_t = 4.0
	msg = "Crowd loves it! +21 energy"
	msg_t = 1.6

# ---------- drawing ----------
func _draw_deck(c: Vector2, r: float, spin: float, colr: Color) -> void:
	rr(Rect2(c - Vector2(r * 1.22, r * 1.22), Vector2(r * 2.44, r * 2.44)), Color(0, 0, 0, 0.42), 22.0 * S, Color(1, 1, 1, 0.16), 1)
	draw_circle(c, r, Color("#14141f"))
	draw_arc(c, r, 0, TAU, 48, Color(1, 1, 1, 0.28), 3.0 * S)
	for i in 4:
		draw_arc(c, r * (0.82 - float(i) * 0.13), 0, TAU, 48, Color(1, 1, 1, 0.10), 2.0 * S)
	draw_circle(c, r * 0.34, colr)
	draw_circle(c, r * 0.34, Color(0, 0, 0, 0.18))
	draw_circle(c, r * 0.10, Color("#e8e2d4"))
	# Spinning label marker + tonearm.
	var mp := c + Vector2(cos(spin), sin(spin)) * r * 0.24
	draw_circle(mp, r * 0.07, Color.WHITE)
	var arm_base := c + Vector2(r * 1.02, -r * 1.02)
	draw_circle(arm_base, r * 0.14, Color("#8d93a3"))
	draw_line(arm_base, c + Vector2(r * 0.52, -r * 0.40), Color("#c9d2da"), 5.0 * S)
	draw_circle(c + Vector2(r * 0.52, -r * 0.40), r * 0.07, colr)

func draw_emblem(c: Vector2, r: float) -> void:
	_draw_deck(c + Vector2(-r * 0.34, r * 0.18), r * 0.62, 0.7, col("accent"))
	# Headphones over the deck.
	draw_arc(c + Vector2(0, -r * 0.10), r * 0.86, PI * 1.02, PI * 1.98, 36, Color("#ffd60a"), r * 0.11)
	for side in [-1.0, 1.0]:
		var ep := c + Vector2(side * r * 0.86, -r * 0.08)
		rr(Rect2(ep - Vector2(r * 0.15, r * 0.26), Vector2(r * 0.30, r * 0.52)), col("accent2"), r * 0.12)
		rr(Rect2(ep - Vector2(r * 0.08, r * 0.18), Vector2(r * 0.16, r * 0.36)), Color(0, 0, 0, 0.35), r * 0.08)
	# Mini pads.
	for i in 4:
		var px := c.x + r * (0.34 + float(i % 2) * 0.42)
		var py := c.y + r * (0.42 + float(i / 2) * 0.42)
		rr(Rect2(px, py, r * 0.36, r * 0.36), LAYER_COLS[i], r * 0.08)
		rr(Rect2(px + r * 0.04, py + r * 0.03, r * 0.28, r * 0.12), Color(1, 1, 1, 0.4), r * 0.05)

func game_draw() -> void:
	# Stage lights sweeping.
	for i in 5:
		var lx := W * (0.12 + float(i) * 0.19)
		var sway := sin(time * 0.9 + float(i) * 1.9) * W * 0.10
		var beam_col: Color = LAYER_COLS[i % 4]
		draw_colored_polygon(PackedVector2Array([
			Vector2(lx, 0), Vector2(lx + sway - W * 0.055, H * 0.55), Vector2(lx + sway + W * 0.055, H * 0.55)]),
			Color(beam_col, 0.10 + 0.05 * bar_pulse))
		draw_circle(Vector2(lx, 8.0 * S), 11.0 * S, beam_col)
	# Decks.
	var deck_r := minf(H * 0.185, W * 0.115)
	var spin := time * (bpm / 60.0) * PI
	_draw_deck(Vector2(W * 0.135, H * 0.335), deck_r, spin, col("accent"))
	_draw_deck(Vector2(W * 0.865, H * 0.335), deck_r, -spin * 0.92, col("accent2"))
	# Centre mixer: EQ bars bouncing with the beat.
	var mx := W * 0.5
	for i in 12:
		var bx := mx + (float(i) - 5.5) * 30.0 * S
		var hgt := (26.0 + 58.0 * absf(sin(time * 7.0 + float(i) * 1.35)) * (0.35 + crowd / 130.0)) * S
		var ecol: Color = LAYER_COLS[i % 4]
		rr(Rect2(bx - 10.0 * S, H * 0.435 - hgt, 20.0 * S, hgt), Color(ecol, 0.85), 6.0 * S)
	text_center("DJ MIX PAD", Vector2(mx, H * 0.472), 30.0 * S, Color(1, 1, 1, 0.92), 420.0 * S)
	# Crowd meter.
	var meter := Rect2(W * 0.335, H * 0.175, W * 0.33, 26.0 * S)
	rr(meter, Color(0, 0, 0, 0.5), 13.0 * S, Color(1, 1, 1, 0.3), 1)
	var fill_col := Color("#ff5d5d") if crowd < 35.0 else (Color("#ffb703") if crowd < 65.0 else Color("#2ee66b"))
	rr(Rect2(meter.position, Vector2(meter.size.x * crowd / 100.0, meter.size.y)), fill_col, 13.0 * S)
	var tx := meter.position.x + meter.size.x * crowd_target() / 100.0
	draw_line(Vector2(tx, meter.position.y - 6.0 * S), Vector2(tx, meter.position.y + meter.size.y + 6.0 * S), Color.WHITE, 4.0 * S)
	text_center("CROWD " + str(int(crowd)) + "%  •  PEAK " + str(int(crowd_peak)) + "%  •  TARGET " + str(int(crowd_target())) + "%",
		Vector2(mx, H * 0.155), 23.0 * S, Color.WHITE, W * 0.5)
	# Prompt banner.
	var banner := Rect2(W * 0.29, H * 0.225, W * 0.42, 62.0 * S)
	var urgent := prompt_t > prompt_limit * 0.72
	rr(banner, Color(0, 0, 0, 0.55), 18.0 * S, Color("#ff5d5d") if urgent else col("accent2"), 3)
	text_center("CROWD WANTS: " + str(PROMPTS[prompt_idx]["text"]), banner.get_center() + Vector2(0, -8.0 * S), 26.0 * S, Color.WHITE, banner.size.x - 16.0 * S)
	var pfrac := clampf(1.0 - prompt_t / prompt_limit, 0.0, 1.0)
	rr(Rect2(banner.position.x + 14.0 * S, banner.position.y + banner.size.y - 15.0 * S, (banner.size.x - 28.0 * S) * pfrac, 7.0 * S),
		Color("#ff5d5d") if urgent else col("accent2"), 4.0 * S)
	# Layer pads.
	for i in 4:
		var pr := layer_rect(i)
		var on: bool = layers_on[i]
		var pending: bool = layers_pending[i]
		var base: Color = LAYER_COLS[i]
		rr(pr, Color(base, 0.85 if on else 0.16), 18.0 * S, Color(base, 0.95), 3)
		if on:
			rr(Rect2(pr.position + Vector2(7, 6) * S, Vector2(pr.size.x - 14.0 * S, pr.size.y * 0.34)), Color(1, 1, 1, 0.28), 12.0 * S)
			# Beat dots.
			for s in 4:
				var dp := Vector2(pr.position.x + pr.size.x * (0.2 + float(s) * 0.2), pr.position.y + pr.size.y * 0.78)
				draw_circle(dp, 7.0 * S, Color(1, 1, 1, 0.95) if step_idx / 4 == s else Color(1, 1, 1, 0.35))
		text_center(LAYERS[i], Vector2(pr.get_center().x, pr.position.y + pr.size.y * 0.34), 30.0 * S,
			Color.WHITE if on else Color(1, 1, 1, 0.65), pr.size.x)
		var status := "ON" if on else "OFF"
		if pending != on:
			status = ("▶ ON" if pending else "▶ OFF") + " next bar"
			if int(time * 4.0) % 2 == 0:
				rr(pr, Color(1, 1, 1, 0.18), 18.0 * S)
		text_center(status, Vector2(pr.get_center().x, pr.position.y + pr.size.y * 0.60), 21.0 * S,
			Color.WHITE if on else Color(1, 1, 1, 0.55), pr.size.x)
	# FX pads.
	for i in 4:
		var pr := fx_rect(i)
		var base2: Color = FX_COLS[i]
		var flash := float(fx_flash[i])
		var ready := float(fx_cool[i]) <= 0.0
		rr(pr, Color(base2, 0.30 + 0.6 * flash) if ready else Color(base2, 0.12), 16.0 * S, Color(base2, 0.9), 2)
		text_center("FX  " + FX_NAMES[i], pr.get_center(), 25.0 * S, Color.WHITE if ready else Color(1, 1, 1, 0.45), pr.size.x)
	# Crossfader.
	var fr := fader_rect()
	text_right("DRUMS+BASS", Vector2(fr.position.x - 16.0 * S, fr.get_center().y), 21.0 * S, Color(1, 1, 1, 0.75))
	text_left("MELODY+ARP", Vector2(fr.position.x + fr.size.x + 16.0 * S, fr.get_center().y), 21.0 * S, Color(1, 1, 1, 0.75))
	rr(Rect2(fr.position.x, fr.get_center().y - 7.0 * S, fr.size.x, 14.0 * S), Color(0, 0, 0, 0.55), 7.0 * S, Color(1, 1, 1, 0.3), 1)
	draw_line(Vector2(fr.get_center().x, fr.get_center().y - 16.0 * S), Vector2(fr.get_center().x, fr.get_center().y + 16.0 * S), Color(1, 1, 1, 0.6), 3.0 * S)
	var knob_x := fr.get_center().x + crossfader * fr.size.x * 0.5
	rr(Rect2(knob_x - 17.0 * S, fr.get_center().y - 26.0 * S, 34.0 * S, 52.0 * S), col("accent2"), 9.0 * S, Color.WHITE, 2)
	draw_line(Vector2(knob_x, fr.get_center().y - 18.0 * S), Vector2(knob_x, fr.get_center().y + 18.0 * S), Color(0, 0, 0, 0.45), 4.0 * S)
	# Crowd silhouettes bouncing along the bottom.
	var bounce := crowd / 100.0
	for i in 26:
		var hx := W * (float(i) + 0.5) / 26.0
		var bob := absf(sin(time * (3.0 + bounce * 5.0) + float(i) * 1.31)) * 16.0 * S * (0.25 + bounce)
		var hy := H - 26.0 * S - bob
		draw_circle(Vector2(hx, hy), 17.0 * S, Color(0.05, 0.03, 0.12, 0.92))
		draw_circle(Vector2(hx, hy + 30.0 * S), 24.0 * S, Color(0.05, 0.03, 0.12, 0.92))
		if bounce > 0.55 and i % 3 == 0:
			draw_line(Vector2(hx + 14.0 * S, hy + 18.0 * S), Vector2(hx + 26.0 * S, hy - 22.0 * S - bob), Color(0.05, 0.03, 0.12, 0.92), 8.0 * S)
	if msg_t > 0.0:
		text_center(msg, Vector2(W * 0.5, H * 0.518), 26.0 * S, Color(col("accent2"), clampf(msg_t / 0.5, 0.0, 1.0)), W * 0.7)
	if state == State.PLAY:
		hud("SCORE  " + str(score), "SET " + str(maxi(0, int(ceil(set_time)))) + "s")
	else:
		chip(Rect2(margin(), top_y(), 232.0 * S, 54.0 * S), "SCORE  " + str(score), 26.0)
