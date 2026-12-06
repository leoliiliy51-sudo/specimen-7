class_name NightClock
extends Control
## Analog + digital night clock for the 00:00 → 06:00 shift.
## - the hands tick to the new time with an overshoot (feels mechanical)
## - one outer ring: a faint track that fills as the night runs out
## - after 05:30 that ring beats crimson like a heart (reset_danger() each new night)

const GOLD := Color(0.86, 0.69, 0.38)
const IVORY := Color(0.96, 0.93, 0.88)
const DANGER := Color(0.86, 0.14, 0.22)
const RADIUS := 78.0

var display_minute := 0.0:
	set(v):
		display_minute = v
		queue_redraw()
		_update_label()
## 0..1, rises after 05:30.
var danger := 0.0

var _beat := 0.0
var _time_label: Label
var _ampm_label: Label
var _move_tween: Tween


func _init() -> void:
	custom_minimum_size = Vector2(220, 250)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_time_label = Label.new()
	_time_label.position = Vector2(0, 2 * RADIUS + 34)
	_time_label.size = Vector2(size.x, 44)
	_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_time_label.add_theme_color_override(&"font_color", IVORY)
	_time_label.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0.7))
	_time_label.add_theme_constant_override(&"shadow_offset_y", 2)
	_time_label.add_theme_font_size_override(&"font_size", 40)
	add_child(_time_label)
	_ampm_label = Label.new()
	_ampm_label.text = "A.M."
	_ampm_label.position = Vector2(size.x / 2.0 + 58, 2 * RADIUS + 50)
	_ampm_label.add_theme_color_override(&"font_color", Color(GOLD, 0.85))
	_ampm_label.add_theme_font_size_override(&"font_size", 18)
	add_child(_ampm_label)
	var locale := get_node_or_null(^"/root/Locale")
	if locale:
		_time_label.add_theme_font_override(&"font", locale.display_font)
		_ampm_label.add_theme_font_override(&"font", locale.display_font)
	_update_label()


func set_minute(minute: int, animate := true) -> void:
	if _move_tween:
		_move_tween.kill()
	if not animate:
		display_minute = minute
		return
	_move_tween = create_tween()
	_move_tween.tween_property(self, "display_minute", float(minute), 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Back to the calm gold look (a new night starts).
func reset_danger() -> void:
	danger = 0.0
	_beat = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	if danger > 0.0:
		_beat += delta
		queue_redraw()


func _update_label() -> void:
	if _time_label:
		var m := int(round(display_minute)) - _late()
		m = posmod(m, 24 * 60)
		_time_label.text = "%02d:%02d" % [m / 60, m % 60]


func _heartbeat() -> float:
	# lub-dub: two quick pulses per 0.9 s
	var t := fmod(_beat, 0.9)
	return max(exp(-pow((t - 0.05) * 22.0, 2.0)), 0.7 * exp(-pow((t - 0.25) * 22.0, 2.0)))


func _draw() -> void:
	var c := Vector2(size.x / 2.0, RADIUS + 22)
	var beat := _heartbeat() * danger
	var ring := GOLD.lerp(DANGER, clamp(danger * 0.55 + beat * 0.45, 0.0, 1.0))
	draw_circle(c, RADIUS + 16, Color(0.01, 0.0, 0.03, 0.45))
	draw_circle(c, RADIUS, Color(0.04, 0.03, 0.09, 0.86))
	# a single ring: faint track + night progress, thickening on each heartbeat
	var frac := clampf(display_minute / 360.0, 0.0, 1.0)
	var ring_r := RADIUS + 6.0
	var width := 3.0 + beat * 2.5
	draw_arc(c, ring_r, 0, TAU, 96, Color(ring, 0.22), width, true)
	if frac > 0.0:
		draw_arc(c, ring_r, -PI / 2.0, -PI / 2.0 + TAU * frac, 96, Color(ring, 0.95), width, true)
	for i in 60:
		var a := i / 60.0 * TAU
		var dir := Vector2(sin(a), -cos(a))
		var long := i % 5 == 0
		var r0 := RADIUS - (19.0 if long else 12.0)
		draw_line(c + dir * r0, c + dir * (RADIUS - 8.0), Color(IVORY, 0.85 if long else 0.35), 2.0 if long else 1.0, true)
	# 6 o'clock marker = the deadline
	var dl := Vector2(0, 1)
	draw_circle(c + dl * (RADIUS - 26), 4.0, Color(DANGER, 0.6 + 0.4 * beat))
	var shown := display_minute - _late()
	var minute_a := fposmod(shown, 60.0) / 60.0 * TAU
	var hour_a := fposmod(shown / 60.0, 12.0) / 12.0 * TAU
	_hand(c, hour_a, RADIUS * 0.48, 5.0, IVORY)
	_hand(c, minute_a, RADIUS * 0.74, 3.0, ring.lerp(IVORY, 0.25))
	draw_circle(c, 6.5, ring)
	draw_circle(c, 2.5, Color(0.04, 0.03, 0.09))


func _hand(c: Vector2, angle: float, length: float, width: float, col: Color) -> void:
	var dir := Vector2(sin(angle), -cos(angle))
	draw_line(c - dir * length * 0.18, c + dir * length, Color(0, 0, 0, 0.4), width + 2.0, true)
	draw_line(c - dir * length * 0.18, c + dir * length, col, width, true)
	var tip := c + dir * length
	var side := dir.orthogonal() * width * 1.2
	draw_colored_polygon(PackedVector2Array([tip + dir * width * 2.2, tip + side, tip - side]), col)


## The White Rabbit set her watch on night 1: while {watch_late} is 1 the clock runs one minute behind
## (00:00 shows 23:59). Only the face/label lie; the real deadline (current_minute) is unchanged.
func _late() -> int:
	if not has_node(^"/root/Dialogic"):
		return 0
	var v: Variant = Dialogic.VAR.get_variable("watch_late", 0)
	return 1 if int(v) == 1 else 0
