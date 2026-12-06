extends Control
## Title-screen laboratory overlay: a faint graph-paper grid over the right
## half, measuring scales along the edges, a microscope reticle that frames
## the observation glass, and a catalogue tag. Everything is drawn, so it
## stays crisp at any resolution.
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
	# graph paper on the right two-thirds, fading toward the logo side
	var steps := 5
	for i in steps:
		var x0 := 700.0 + i * 244.0
		UI.grid(self, Rect2(Vector2(x0, 60), Vector2(244, 960)), 24.0, Color(UI.FORMALIN, 0.018 * (i + 1) * a))
	# measuring scales: along the top and down the right edge
	UI.scale_bar(self, Vector2(760, 44), 1080.0 * a, Color(UI.GOLD, 0.35 * a), 1)
	_vertical_scale(Vector2(1876, 120), 840.0 * a, Color(UI.GOLD, 0.3 * a))
	_scale_numbers(a)
	# microscope reticle over the specimen glass
	_reticle(a)
	# catalogue tag pinned under the reticle
	_tag(Vector2(reticle_center.x + 70, reticle_center.y + reticle_radius + 46), a)


func _vertical_scale(at: Vector2, length: float, col: Color) -> void:
	draw_line(at, at + Vector2(0, length), col, 1.0, true)
	var n := int(length / 8.0)
	for i in n + 1:
		var w := 9.0 if i % 5 == 0 else 4.0
		var y := at.y + i * 8.0
		draw_line(Vector2(at.x, y), Vector2(at.x - w, y), col, 1.0, true)


func _scale_numbers(a: float) -> void:
	var f := UI.figures_font(2)
	for i in 10:
		var x := 760.0 + i * 120.0
		if x - 760.0 > 1080.0 * a:
			break
		draw_string(f, Vector2(x + 3, 72), "%d" % i, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(UI.GOLD, 0.35 * a))
	draw_string(f, Vector2(1650, 72), "mm × 10", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(UI.GOLD, 0.3 * a))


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
	# magnification note on the ring
	var f := UI.figures_font(3)
	draw_string(f, c + Vector2(r * 0.72, -r * 0.78), "×40", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(UI.GOLD, 0.55 * a))


func _tag(at: Vector2, a: float) -> void:
	var size := Vector2(330, 74)
	var rect := Rect2(at, size)
	var paper := Color(UI.PAPER, 0.88 * a)
	# string to a hole on the left, as if tied to the jar
	draw_line(at + Vector2(16, size.y / 2.0), at + Vector2(-60, -40), Color(UI.PAPER_DARK, 0.5 * a), 1.2, true)
	draw_set_transform(at + size / 2.0, -0.035, Vector2.ONE)
	var local := Rect2(-size / 2.0, size)
	draw_rect(local, paper)
	draw_rect(local.grow(-5.0), Color(UI.INK, 0.55 * a), false, 1.0)
	draw_circle(local.position + Vector2(16, size.y / 2.0), 4.5, Color(UI.MIDNIGHT, a))
	var f := UI.spaced(UI.display_font(), 3)
	f.opentype_features = UI.lining_figures()
	draw_string(f, local.position + Vector2(34, 30), "SPECIMEN  No. 7", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(UI.INK, 0.9 * a))
	draw_line(local.position + Vector2(34, 40), local.position + Vector2(size.x - 16, 40), Color(UI.INK, 0.35 * a), 1.0)
	draw_string(f, local.position + Vector2(34, 60), "ACC. 1891-07  ·  Homo ?", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(UI.INK, 0.75 * a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Close the reticle on its centre (new-game transition).
func focus_in(duration: float) -> Tween:
	var t := create_tween()
	t.tween_property(self, "focus", 1.0, duration).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN_OUT)
	return t
