extends Control
## A red rubber-stamp impression ("CHECKED IN" / 「宿泊」 / 체크인).
## `slam()` drops it onto the page: big and light -> hits -> ink ring spreads.

const INK := Color(0.66, 0.08, 0.13)
const RADIUS := 80.0

var text := "CHECKED IN"
var subtext := ""
var font: Font
var small_font: Font
var _splash := 0.0:
	set(v): _splash = v; queue_redraw()
var _rng := RandomNumberGenerator.new()
var _specks: Array[Vector3] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(RADIUS * 2.4, RADIUS * 2.4)
	pivot_offset = size * 0.5
	_rng.seed = 7741
	for i in 70:
		# worn spots where the stamp didn't take ink
		var a := _rng.randf() * TAU
		var d := sqrt(_rng.randf()) * RADIUS * 1.02
		_specks.append(Vector3(cos(a) * d, sin(a) * d, _rng.randf_range(1.0, 3.6)))


func slam(at: Vector2) -> void:
	position = at - size * 0.5
	scale = Vector2(2.3, 2.3)
	rotation = deg_to_rad(-4.0)
	modulate.a = 0.0
	var t := create_tween().set_parallel(true)
	t.tween_property(self, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	t.tween_property(self, "rotation", deg_to_rad(-13.0), 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(self, "modulate:a", 0.95, 0.12)
	t.chain().tween_property(self, "_splash", 1.0, 0.55).from(0.0).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	var c := size * 0.5
	var col := INK
	# ink spreading ring right after impact
	if _splash > 0.0 and _splash < 1.0:
		draw_arc(c, RADIUS * (1.0 + 0.35 * _splash), 0, TAU, 64, Color(col, 0.35 * (1.0 - _splash)), 6.0 * (1.0 - _splash) + 1.0, true)
	draw_arc(c, RADIUS, 0, TAU, 72, col, 6.0, true)
	draw_arc(c, RADIUS - 11.0, 0, TAU, 72, col, 2.0, true)
	draw_line(c + Vector2(-RADIUS * 0.8, -22), c + Vector2(RADIUS * 0.8, -22), col, 2.0)
	draw_line(c + Vector2(-RADIUS * 0.8, 28), c + Vector2(RADIUS * 0.8, 28), col, 2.0)
	for s in [-1.0, 1.0]:
		_star(c + Vector2(s * RADIUS * 0.66, -36), 5.0, col)
		_star(c + Vector2(s * RADIUS * 0.66, 44), 5.0, col)
	if font:
		var fs := 36
		while fs > 18 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > RADIUS * 1.5:
			fs -= 2
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, c + Vector2(-w * 0.5, fs * 0.36 + 4), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	if small_font and subtext != "":
		var w2 := small_font.get_string_size(subtext, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		draw_string(small_font, c + Vector2(-w2 * 0.5, 50), subtext, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, col)
		var w3 := small_font.get_string_size("HOTEL AMOUR", HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		draw_string(small_font, c + Vector2(-w3 * 0.5, -30), "HOTEL AMOUR", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, col)
	# worn texture: paper showing through
	for s in _specks:
		draw_circle(c + Vector2(s.x, s.y), s.z, Color(0.95, 0.91, 0.82, 0.55))


func _star(p: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI * 0.5 + i * PI / 5.0
		var rr := r if i % 2 == 0 else r * 0.45
		pts.append(p + Vector2(cos(a), sin(a)) * rr)
	draw_colored_polygon(pts, col)
