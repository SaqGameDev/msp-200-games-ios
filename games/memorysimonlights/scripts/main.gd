extends "res://scripts/framework.gd"
# Memory Simon Lights — watch the pads light up, repeat the sequence.

var sequence: Array = []
var phase: String = "wait" # wait, show, input, celebrate
var phase_timer: float = 0.0
var show_idx: int = -1
var show_t: float = 0.0
var input_idx: int = 0
var lit_pad: int = -1
var lit_t: float = 0.0
var hearts: int = 3
var best_streak: int = 0
var replays_left: int = 2
var message: String = ""

const PAD_HEX := ["#e63946", "#f4b400", "#2a9d4a", "#2277dd"]
const PAD_NAMES := ["Ruby", "Sun", "Leaf", "Sky"]
const PAD_PITCH := [0.72, 0.92, 1.15, 1.45]

func config() -> Dictionary:
	return {
		"title": "Memory Simon Lights",
		"tagline": "Watch the lights sing, then repeat the tune from memory!",
		"howto": "Four pads light up and sing in a sequence. Watch carefully, then tap the pads in the same order.\n\nEach round adds one more step. Reach the target length to clear the level. Early levels forgive mistakes (you have 3 hearts and can replay the sequence), but from level 3 STRICT mode begins: one wrong pad ends the run.\n\nHigher levels play back faster with longer target sequences. Score points for every correct pad.",
		"seed": 15878, "sfx_base": 440.0,
		"music_notes": [440.0, 523.3, 659.3, 880.0, 659.3, 523.3],
		"palette": {"bg_top": Color("#111827"), "bg_bottom": Color("#1f2937"), "accent": Color("#f4b400"), "accent2": Color("#e63946"), "panel": Color("#273549")},
		"over_demo": "The sequence slipped away. Watch once more and try again!",
	}

func target_len() -> int:
	return 6 + level

func strict() -> bool:
	return level >= 3

func step_time() -> float:
	return maxf(0.30, 0.68 - 0.06 * float(level - 1))

func draw_emblem(c: Vector2, r: float) -> void:
	var size: float = r * 0.86
	for i in 4:
		var off := Vector2((float(i % 2) - 0.5) * (size + r * 0.12), (float(i / 2) - 0.5) * (size + r * 0.12))
		rr(Rect2(c + off - Vector2(size, size) / 2.0, Vector2(size, size)), Color(PAD_HEX[i]), r * 0.18, Color.WHITE, 3)
		draw_circle(c + off, r * 0.16, Color(1, 1, 1, 0.85))

func game_start() -> void:
	sequence.clear()
	hearts = 3
	best_streak = 0
	replays_left = 2
	message = "Watch the pads…"
	_add_step()
	_begin_show(0.9)
	set_hint("Watch the sequence, then tap it back")

func _add_step() -> void:
	sequence.append(rng.randi_range(0, 3))

func _begin_show(delay: float) -> void:
	phase = "wait"
	phase_timer = delay
	show_idx = -1
	show_t = 0.0
	input_idx = 0
	lit_pad = -1

func setup_demo() -> void:
	score = 340
	sequence = [0, 2, 3, 1, 2, 0]
	best_streak = 5
	hearts = 3
	replays_left = 2
	phase = "show"
	show_idx = 2
	show_t = 0.1
	lit_pad = 3
	lit_t = 0.35
	message = "Watch the pads…"

func _light(pad: int, dur: float) -> void:
	lit_pad = pad
	lit_t = dur
	play_sfx("match", float(PAD_PITCH[pad]))

func game_update(delta: float) -> void:
	if lit_t > 0.0:
		lit_t -= delta
		if lit_t <= 0.0 and phase != "show":
			lit_pad = -1
	match phase:
		"wait":
			phase_timer -= delta
			if phase_timer <= 0.0:
				phase = "show"
				show_idx = -1
				show_t = 0.0
				message = "Watch the pads…"
		"show":
			show_t -= delta
			if show_t <= 0.0:
				show_idx += 1
				if show_idx >= sequence.size():
					phase = "input"
					input_idx = 0
					lit_pad = -1
					message = "Your turn — repeat " + str(sequence.size()) + " steps!"
					play_sfx("click", 1.4)
				else:
					_light(int(sequence[show_idx]), step_time() * 0.62)
					show_t = step_time()
		"celebrate":
			phase_timer -= delta
			if phase_timer <= 0.0:
				_add_step()
				_begin_show(0.55)

func pad_rect(i: int) -> Rect2:
	var size: float = minf(W - 2.0 * margin(), 600.0 * S) / 2.0 - 12.0 * S
	var total: float = size * 2.0 + 24.0 * S
	var x0: float = W / 2.0 - total / 2.0
	var y0: float = H * 0.24
	return Rect2(x0 + float(i % 2) * (size + 24.0 * S), y0 + float(i / 2) * (size + 24.0 * S), size, size)

func game_press(pos: Vector2) -> void:
	if phase != "input":
		return
	for i in 4:
		if pad_rect(i).has_point(pos):
			_tap_pad(i)
			return

func _tap_pad(i: int) -> void:
	_light(i, 0.32)
	if i == int(sequence[input_idx]):
		input_idx += 1
		add_score(10)
		burst(pad_rect(i).get_center(), Color(PAD_HEX[i]), 10, 220.0)
		if input_idx >= sequence.size():
			_sequence_complete()
	else:
		_wrong_pad(i)

func _sequence_complete() -> void:
	var done_len: int = sequence.size()
	best_streak = maxi(best_streak, done_len)
	add_score(40 + done_len * 5)
	play_sfx("coin", 1.25)
	burst(Vector2(W / 2.0, H * 0.42), col("accent"), 26, 340.0)
	floater(Vector2(W / 2.0, H * 0.20), "+" + str(40 + done_len * 5), col("accent"))
	if done_len >= target_len():
		finish_game(true, "You repeated a " + str(done_len) + "-step sequence flawlessly!", "Memory Master!")
		return
	message = "Perfect! Now " + str(done_len + 1) + " steps…"
	phase = "celebrate"
	phase_timer = 0.9

func _wrong_pad(i: int) -> void:
	play_sfx("hit", 0.7)
	add_shake(6.0)
	if strict():
		finish_game(false, "Strict mode: one wrong pad at step " + str(input_idx + 1) + " of " + str(sequence.size()) + ". Best streak " + str(best_streak) + ".", "Sequence Broken")
		return
	hearts -= 1
	if hearts <= 0:
		finish_game(false, "Out of hearts at a " + str(sequence.size()) + "-step sequence. Best streak " + str(best_streak) + ".", "Out of Hearts")
		return
	message = "Oops — that was " + PAD_NAMES[i] + ". Watch it again! (" + str(hearts) + " hearts left)"
	_begin_show(1.1)

func game_button(id: String) -> bool:
	if id == "replay" and phase == "input":
		if replays_left > 0:
			replays_left -= 1
			message = "Replaying the sequence…"
			_begin_show(0.5)
		else:
			set_hint("No replays left this level")
			play_sfx("hit", 0.8)
		return true
	return false

func game_draw() -> void:
	hud("SCORE  " + str(score), "LEVEL  " + str(level))
	var info_y: float = top_y() + 92.0 * S
	var mode: String = "STRICT — one mistake ends it!" if strict() else "Hearts: " + "♥".repeat(maxi(0, hearts))
	chip(Rect2(W / 2.0 - 280.0 * S, info_y - 26.0 * S, 560.0 * S, 52.0 * S),
		"Sequence " + str(sequence.size()) + " / " + str(target_len()) + "   •   " + mode, 25.0)
	text_center(message, Vector2(W / 2.0, info_y + 52.0 * S), 30.0 * S, Color.WHITE, W - 2.0 * margin())
	# progress dots
	var n: int = target_len()
	var dot_step: float = minf(34.0 * S, (W - 2.0 * margin()) / float(maxi(1, n)))
	var x0: float = W / 2.0 - dot_step * float(n - 1) / 2.0
	for i in n:
		var filled: bool = i < sequence.size()
		var c: Color = col("accent") if filled else Color(1, 1, 1, 0.22)
		draw_circle(Vector2(x0 + dot_step * float(i), info_y + 92.0 * S), 9.0 * S, c)
	# pads
	for i in 4:
		var rect: Rect2 = pad_rect(i)
		var base: Color = Color(PAD_HEX[i])
		var is_lit: bool = lit_pad == i and lit_t > 0.0
		var body: Color = base.lightened(0.45) if is_lit else base.darkened(0.25)
		if is_lit:
			draw_circle(rect.get_center(), rect.size.x * 0.62, Color(base, 0.30))
		rr(Rect2(rect.position + Vector2(0, 6.0 * S), rect.size), Color(0, 0, 0, 0.35), 34.0 * S)
		rr(rect, body, 34.0 * S, Color.WHITE if is_lit else Color(1, 1, 1, 0.25), 5 if is_lit else 2)
		rr(Rect2(rect.position + Vector2(14.0 * S, 12.0 * S), Vector2(rect.size.x - 28.0 * S, rect.size.y * 0.34)), Color(1, 1, 1, 0.20 if is_lit else 0.10), 26.0 * S)
		draw_circle(rect.get_center(), rect.size.x * 0.17, Color(1, 1, 1, 0.95 if is_lit else 0.55))
		text_center(PAD_NAMES[i].to_upper(), rect.get_center() + Vector2(0, rect.size.y * 0.34), 26.0 * S, Color(1, 1, 1, 0.9), rect.size.x)
	# input progress + replay button
	var by: float = pad_rect(3).end.y + 44.0 * S
	if phase == "input":
		text_center("Step " + str(input_idx + 1) + " of " + str(sequence.size()), Vector2(W / 2.0, by), 28.0 * S, Color(1, 1, 1, 0.9), W - 60.0 * S)
		add_button("replay", Rect2(W / 2.0 - 190.0 * S, by + 34.0 * S, 380.0 * S, 72.0 * S),
			"REPLAY (" + str(replays_left) + " left)", Color(1, 1, 1, 0.18), Color.WHITE, 29.0)
	else:
		text_center("Best streak: " + str(best_streak), Vector2(W / 2.0, by), 28.0 * S, Color(1, 1, 1, 0.85), W - 60.0 * S)
