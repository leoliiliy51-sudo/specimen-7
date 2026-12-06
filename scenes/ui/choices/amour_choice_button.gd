extends DialogicNode_ChoiceButton
## A choice drawn as a specimen tag: an aged catalogue-card label with a brass
## eyelet and a length of string, a typed observation code ("OBS. A") and a
## checkbox that gets a red ink tick on hover. The layer stacks the tags; the
## tag handles its own hover slide.

const TAG_SIZE := Vector2(900, 112)
const PAPER := Color(0.90, 0.87, 0.78)
const PAPER_EDGE := Color(0.74, 0.69, 0.57)
const INK := Color(0.13, 0.12, 0.11)
const RED := Color(0.70, 0.17, 0.15)
const BRASS := Color(0.78, 0.66, 0.43)
const LETTERS := ["A", "B", "C", "D"]

## Position in the stack (sets the letter in the code).
var index := 0
var base_position := Vector2.ZERO
## Layout scale set by the choice layer.
var base_scale := 1.0
var base_rotation := 0.0
var hover := 0.0:
	set(v):
		hover = v
		_apply_hover()
		queue_redraw()

var _label: Label
var _code_font: Font
var _hover_tween: Tween


func _init() -> void:
	flat = true
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = TAG_SIZE
	size = TAG_SIZE
	pivot_offset = Vector2(0, TAG_SIZE.y / 2.0)
	for s in [&"normal", &"hover", &"pressed", &"focus", &"disabled", &"hover_pressed"]:
		add_theme_stylebox_override(s, StyleBoxEmpty.new())
	_label = Label.new()
	_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_label.offset_left = 210
	_label.offset_right = -70
	_label.offset_top = 14
	_label.offset_bottom = -10
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_color_override(&"font_color", INK)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	text_node = _label


func _ready() -> void:
	super()
	mouse_entered.connect(_set_hover.bind(true))
	mouse_exited.connect(_set_hover.bind(false))
	focus_entered.connect(_set_hover.bind(true))
	focus_exited.connect(_set_hover.bind(false))
	mouse_entered.connect(func() -> void: Sound.ui("hover"))
	focus_entered.connect(func() -> void: Sound.ui("hover"))


func set_choice_text(new_text: String) -> void:
	var locale := get_node_or_null(^"/root/Locale")
	super(locale.keep_words(new_text) if locale else new_text)


func apply_fonts(font: Font, font_size: int, code_font: Font = null) -> void:
	_label.add_theme_font_override(&"font", font)
	_label.add_theme_font_size_override(&"font_size", font_size)
	_code_font = code_font if code_font else font
	queue_redraw()


func _set_hover(on: bool) -> void:
	if disabled:
		return
	if _hover_tween:
		_hover_tween.kill()
	_hover_tween = create_tween()
	_hover_tween.tween_property(self, "hover", 1.0 if on else 0.0, 0.2 if on else 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## While the layer plays the entrance animation it owns position/rotation.
var intro_lock := false


func _apply_hover() -> void:
	scale = Vector2.ONE * base_scale
	z_index = 10 if hover > 0.5 else 0
	if intro_lock:
		return
	position = base_position + Vector2(22.0 * hover, 0)
	rotation = lerp(base_rotation, 0.0, hover)


func _draw() -> void:
	draw_tag(self, Rect2(Vector2.ZERO, size), index, hover, disabled, _code_font)


## Outline of a specimen tag: the left end is clipped like a luggage label.
static func tag_points(r: Rect2) -> PackedVector2Array:
	var p := r.position
	var e := r.end
	var cut := r.size.y * 0.32
	return PackedVector2Array([
		Vector2(p.x + cut, p.y), Vector2(e.x, p.y), e, Vector2(p.x + cut, e.y),
		Vector2(p.x, e.y - cut), Vector2(p.x, p.y + cut)])


## Shared tag painter (also used by the "recorded" ghost that flies off).
static func draw_tag(ci: CanvasItem, rect: Rect2, idx: int, glow: float, is_disabled := false, code_font: Font = null, stamped := false) -> void:
	var pts := tag_points(rect)
	# string looping off the eyelet to the left
	var eye := rect.position + Vector2(rect.size.y * 0.42, rect.size.y * 0.5)
	var string_col := Color(0.82, 0.78, 0.68, 0.75)
	var curve := PackedVector2Array()
	for i in 17:
		var t := i / 16.0
		curve.append(eye + Vector2(-t * 150.0, sin(t * PI) * 26.0 - t * 18.0))
	ci.draw_polyline(curve, string_col, 1.6, true)
	# drop shadow
	var sh := PackedVector2Array()
	for p in pts:
		sh.append(p + Vector2(6, 8 + 4 * glow))
	ci.draw_colored_polygon(sh, Color(0, 0, 0, 0.35 + 0.15 * glow))
	# paper, a little foxed toward the edges
	var paper := PAPER if not is_disabled else PAPER.darkened(0.35)
	var cols := PackedColorArray()
	for p in pts:
		var edge := absf(p.y - rect.get_center().y) / (rect.size.y * 0.5)
		cols.append(paper.lerp(PAPER_EDGE, 0.25 * edge + 0.1))
	ci.draw_polygon(pts, cols)
	var outline := pts.duplicate()
	outline.append(pts[0])
	ci.draw_polyline(outline, Color(PAPER_EDGE.darkened(0.3), 0.9), 1.2, true)
	# museum-label double rule inside
	var inner := Rect2(rect.position + Vector2(rect.size.y * 0.75, 9), rect.size - Vector2(rect.size.y * 0.75 + 10, 18))
	ci.draw_rect(inner, Color(INK, 0.55), false, 1.4)
	ci.draw_rect(inner.grow(-4), Color(INK, 0.25), false, 1.0)
	# red margin rule after the code column
	var mx := inner.position.x + 118.0
	ci.draw_line(Vector2(mx, inner.position.y + 4), Vector2(mx, inner.end.y - 4), Color(RED, 0.55 + 0.35 * glow), 1.4, true)
	# brass eyelet
	ci.draw_circle(eye, 11.0, BRASS.darkened(0.25))
	ci.draw_circle(eye, 8.0, BRASS)
	ci.draw_circle(eye, 4.5, Color(0.08, 0.07, 0.06))
	# typed observation code and checkbox
	var letter: String = LETTERS[idx % LETTERS.size()]
	if code_font:
		ci.draw_string(code_font, Vector2(inner.position.x + 14, inner.position.y + 30), "OBS.", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(INK, 0.6))
		ci.draw_string(code_font, Vector2(inner.position.x + 14, inner.end.y - 14), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(INK, 0.85))
	var box := Rect2(Vector2(inner.position.x + 66, inner.get_center().y - 13), Vector2(26, 26))
	ci.draw_rect(box, Color(INK, 0.7), false, 1.6)
	if glow > 0.02 or stamped:
		var g := 1.0 if stamped else clampf(glow, 0.0, 1.0)
		var a := box.position + Vector2(4, 14)
		var b := box.position + Vector2(11, 22)
		var c := box.position + Vector2(30, -4)
		ci.draw_line(a, a.lerp(b, minf(g * 2.0, 1.0)), RED, 3.2, true)
		if g > 0.5:
			ci.draw_line(b, b.lerp(c, (g - 0.5) * 2.0), RED, 3.2, true)
	# measurement ticks along the bottom edge
	for i in 40:
		var x := inner.position.x + 130.0 + i * 16.0
		if x > inner.end.x - 10:
			break
		ci.draw_line(Vector2(x, inner.end.y), Vector2(x, inner.end.y - (6.0 if i % 5 == 0 else 3.0)), Color(INK, 0.22), 1.0)
	if is_disabled:
		ci.draw_line(Vector2(mx + 20, rect.get_center().y), Vector2(inner.end.x - 20, rect.get_center().y), Color(INK, 0.5), 1.5)


## Kept for older callers (the log): a small red ink tick instead of a card suit.
static func draw_suit(ci: CanvasItem, c: Vector2, r: float, _card_suit: int, col: Color, _rot := 0.0) -> void:
	ci.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.7, 0), c + Vector2(-r * 0.15, r * 0.6), c + Vector2(r * 0.8, -r * 0.7)]), col, 2.4, true)
