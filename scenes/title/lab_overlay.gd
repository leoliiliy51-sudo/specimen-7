extends Control
## Title-screen observation-feed overlay: the right side of the title reads as
## the B2 ward's camera feed — faint grid and scanlines, tick scales, a
## targeting reticle over the containment glass, "CAM-07 ● REC" with a running
## 2XXX timestamp, and a SUBJECT-07 vitals readout with a slow ECG trace.
## Everything is drawn, so it stays crisp at any resolution.
##   reveal  0..1  draws the instruments in (intro)
##   focus   0..1  the reticle closes in on its centre (new game)

const UI := preload("res://scenes/ui/common/amour_ui.gd")

## Where the reticle sits on the 1920×1080 stage (over the painted glass tank).
var reticle_center := Vector2(1380, 470)
var reticle_radius := 250.0

var reveal := 0.0:
	set(v):
		reveal = v
		queue_redraw()
var focus := 0.0:
	set(v):
		focus = v
		queue_redraw()

var _time := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	if reveal <= 0.001:
		return
	var a := reveal
	# feed area: faint grid fading toward the logo side, and scanlines
	var steps := 5
	for i in steps:
		var x0 := 700.0 + i * 244.0
		UI.grid(self, Rect2(Vector2(x0, 60), Vector2(244, 960)), 24.0, Color(UI.GOLD, 0.012 * (i + 1) * a))
	UI.scanlines(self, Rect2(Vector2(820, 40), Vector2(1080, 1000)), Color(UI.GOLD, 0.025 * a), 4.0)
	# tick scales: along the top and down the right edge
	UI.scale_bar(self, Vector2(760, 44), 1080.0 * a, Color(UI.GOLD, 0.3 * a), 1)
	_vertical_scale(Vector2(1876, 120), 840.0 * a, Color(UI.GOLD, 0.26 * a))
	_scale_numbers(a)
	# targeting reticle over the containment glass
	_reticle(a)
	# camera-feed overlay and the vitals readout
	_feed_header(Vector2(790, 214), a)   # clear of the logo
	_vitals(Vector2(470, 862), a)


func _vertical_scale(at: Vector2, length: float, col: Color) -> void:
	draw_line(at, at + Vector2(0, length), col, 1.0, true)
	var n := int(length / 8.0)
	for i in n + 1:
		var w := 9.0 if i % 5 == 0 else 4.0
		var y := at.y + i * 8.0
		draw_line(Vector2(at.x, y), Vector2(at.x - w, y), col, 1.0, true)


func _scale_numbers(a: float) -> void:
	var f := UI.mono_font()
	for i in 10:
		var x := 760.0 + i * 120.0
		if x - 760.0 > 1080.0 * a:
			break
		draw_string(f, Vector2(x + 3, 72), "%d" % i, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(UI.GOLD, 0.35 * a))
	draw_string(UI.mono_font(), Vector2(1700, 72), "SEC B2-07", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(UI.GOLD, 0.3 * a))


func _reticle(a: float) -> void:
	var c := reticle_center
	var r := reticle_radius * (1.0 - 0.55 * focus)
	var col := Color(UI.IVORY, 0.22 * a + 0.4 * focus)
	var breathe := 0.5 + 0.5 * sin(_time * 0.9)
	# outer ring drawn in, with graduation ticks
	draw_arc(c, r, -PI / 2.0, -PI / 2.0 + TAU * a, 96, col, 1.2, true)
	draw_arc(c, r - 10.0, 0.0, TAU, 96, Color(col, col.a * 0.35), 1.0, true)
	for i in 72:
		var t := float(i) / 72.0
		if t > a:
			break
		var d := Vector2(0, -1).rotated(TAU * t)
		var inner := r - (14.0 if i % 6 == 0 else 6.0)
		draw_line(c + d * inner, c + d * r, Color(col, col.a * (1.0 if i % 6 == 0 else 0.6)), 1.0, true)
	# crosshair with a gap at the centre
	var gap := 22.0 * (1.0 - 0.6 * focus)
	for d in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		draw_line(c + d * gap, c + d * (r - 18.0) * a, Color(col, col.a * 0.8), 1.0, true)
	# tiny centre ring that breathes like a pupil
	draw_arc(c, 5.0 + 2.0 * breathe, 0.0, TAU, 20, Color(UI.CRIMSON, (0.5 + 0.3 * breathe) * a + 0.4 * focus), 1.4, true)
	# corner brackets of the slide mount
	var box := Rect2(c - Vector2(r, r) * 1.12, Vector2(r, r) * 2.24)
	UI.corner_brackets(self, box, 34.0, Color(UI.GOLD, 0.45 * a + 0.4 * focus), 1.6)
	# zoom / lock readout on the ring
	var f := UI.mono_font()
	draw_string(f, c + Vector2(r * 0.72, -r * 0.78), "ZOOM ×4.0", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(UI.GOLD, 0.55 * a))
	draw_string(f, c + Vector2(-r * 1.08, r * 0.92), "TRACKING · SUBJECT-07", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(UI.FORMALIN, 0.5 * a + 0.3 * focus))


func _feed_header(at: Vector2, a: float) -> void:
	var f := UI.mono_font()
	var blink := 1.0 if fmod(_time, 1.2) < 0.8 else 0.25
	draw_circle(at + Vector2(6, -6), 5.0, Color(UI.CRIMSON, 0.85 * a * blink))
	draw_string(f, at + Vector2(20, 0), "REC", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(UI.CRIMSON, 0.85 * a))
	draw_string(f, at + Vector2(78, 0), "CAM-07  ·  B2 OBSERVATION WARD", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(UI.GOLD, 0.7 * a))
	# running timestamp; the year itself is never shown
	var secs := 40 * 60 + 12 + int(_time)
	var stamp := "2XXX.10.03  23:%02d:%02d" % [(secs / 60) % 60, secs % 60]
	draw_string(f, at + Vector2(20, 26), stamp, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(UI.GOLD, 0.55 * a))


func _vitals(at: Vector2, a: float) -> void:
	var size := Vector2(520, 118)
	var r := Rect2(at, size)
	draw_rect(r, Color(UI.PLUM, 0.55 * a))
	UI.corner_brackets(self, r, 12.0, Color(UI.GOLD, 0.6 * a), 1.4)
	var f := UI.mono_font()
	draw_string(f, at + Vector2(16, 26), "SUBJECT-07", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(UI.IVORY, 0.85 * a))
	draw_string(f, at + Vector2(150, 26), "STATUS: CONTAINED", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(UI.FORMALIN, 0.75 * a))
	draw_string(f, at + Vector2(16, 104), "HR 041  ·  TEMP 34.8  ·  RESP 06", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(UI.GOLD, 0.55 * a))
	# slow ECG trace scrolling left; a bright head and a fading tail
	var x0 := at.x + 16.0
	var w := size.x - 32.0
	var base_y := at.y + 64.0
	var pts := PackedVector2Array()
	var n := 160
	for i in n:
		var t := float(i) / float(n - 1)
		var phase := fmod(t * 2.4 + _time * 0.35, 1.0)
		pts.append(Vector2(x0 + t * w, base_y + _ecg(phase) * 22.0))
	for i in n - 1:
		var k := float(i) / float(n - 1)
		draw_line(pts[i], pts[i + 1], Color(UI.FORMALIN, (0.12 + 0.6 * k) * a), 1.4, true)
	draw_circle(pts[n - 1], 2.5, Color(UI.FORMALIN, 0.9 * a))


## One heartbeat over phase 0..1 (negative is up): flat, P bump, QRS spike, T bump.
func _ecg(p: float) -> float:
	if p < 0.30:
		return 0.0
	if p < 0.38:
		return -0.15 * sin((p - 0.30) / 0.08 * PI)
	if p < 0.42:
		return 0.0
	if p < 0.44:
		return 0.25 * (p - 0.42) / 0.02
	if p < 0.47:
		return lerpf(0.25, -1.0, (p - 0.44) / 0.03)
	if p < 0.50:
		return lerpf(-1.0, 0.35, (p - 0.47) / 0.03)
	if p < 0.52:
		return lerpf(0.35, 0.0, (p - 0.50) / 0.02)
	if p < 0.64:
		return 0.0
	if p < 0.76:
		return -0.25 * sin((p - 0.64) / 0.12 * PI)
	return 0.0


## Close the reticle on its centre (new-game transition).
func focus_in(duration: float) -> Tween:
	var t := create_tween()
	t.tween_property(self, "focus", 1.0, duration).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN_OUT)
	return t
