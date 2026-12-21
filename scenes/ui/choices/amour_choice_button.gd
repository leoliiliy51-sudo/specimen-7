extends DialogicNode_ChoiceButton
## A choice drawn as a sticky note stuck slightly askew: a pastel note with a
## glue strip, a lifted corner and a pen-written letter. On hover it straightens,
## lifts and gets a pen underline. The layer stacks the notes.

const TAG_SIZE := Vector2(920, 96)
const GLASS := Color(0.025, 0.040, 0.050, 0.90)
const CYAN := Color(0.62, 0.86, 0.93)
const TEAL := Color(0.33, 0.92, 0.74)
const IVORY := Color(0.92, 0.95, 0.97)
const INK := Color(0.10, 0.11, 0.13)  ## text colour on the note (also the layer's ghost)
const RED := Color(0.96, 0.27, 0.32)
const LETTERS := ["A", "B", "C", "D", "E", "F", "G", "H"]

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
	_label.offset_left = 120
	_label.offset_right = -60
	_label.offset_top = 14
	_label.offset_bottom = -6
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_color_override(&"font_color", INK)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	text_node = _label


func _ready() -> void:
	super()
	set_process(true)
	mouse_entered.connect(_set_hover.bind(true))
	mouse_exited.connect(_set_hover.bind(false))
	focus_entered.connect(_set_hover.bind(true))
	focus_exited.connect(_set_hover.bind(false))
	mouse_entered.connect(func() -> void: Sound.ui("hover"))
	focus_entered.connect(func() -> void: Sound.ui("hover"))


func set_choice_text(new_text: String) -> void:
	var locale := get_node_or_null(^"/root/Locale")
	super(locale.keep_words(new_text) if locale else new_text)
	_fit_text()


var _base_font_size := 32


func apply_fonts(font: Font, font_size: int, code_font: Font = null) -> void:
	_label.add_theme_font_override(&"font", font)
	_base_font_size = font_size
	_code_font = code_font if code_font else font
	_fit_text()
	queue_redraw()


## Long entries step the font down a little; if two lines still don't fit the
## note, the note grows taller instead (the layer stacks notes by their own height).
## Text is measured the way the Label lays it out (same wrapping and line spacing).
const MIN_FONT := 26
const MAX_HEIGHT := 170.0

func _text_height(_font: Font, fs: int, w: float) -> float:
	# measure with the Label itself, so wrapping (incl. the no-break joins keep_words adds)
	# and line spacing are exactly what will be drawn
	_label.add_theme_font_size_override(&"font_size", fs)
	_label.size.x = w
	var lines := maxi(_label.get_line_count(), 1)
	return lines * _label.get_line_height() + _label.get_theme_constant(&"line_spacing") * (lines - 1)


func _fit_text() -> void:
	var font: Font = _label.get_theme_font(&"font")
	var w := TAG_SIZE.x - 120.0 - 60.0
	var room := TAG_SIZE.y - 14.0 - 6.0 - 8.0
	var fs := _base_font_size
	var h := _text_height(font, fs, w)
	while h > room and fs > MIN_FONT:
		fs -= 2
		h = _text_height(font, fs, w)
	_label.add_theme_font_size_override(&"font_size", fs)
	var want := TAG_SIZE.y if h <= room else minf(MAX_HEIGHT, h + 14.0 + 6.0 + 18.0)
	custom_minimum_size = Vector2(TAG_SIZE.x, want)
	size = custom_minimum_size
	pivot_offset = Vector2(0, want / 2.0)
	# place the text block explicitly: centred below the glue strip, never past the edge
	_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_label.position = Vector2(120.0, 14.0 + maxf(0.0, (want - 14.0 - 6.0 - h) / 2.0) - 1.0)
	_label.size = Vector2(w, h + 2.0)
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
	position = base_position + Vector2(10.0 * hover, -6.0 * hover)
	rotation = lerp(base_rotation, 0.0, hover)


var _sweep := 0.0


func _process(delta: float) -> void:
	pass


func _draw() -> void:
	draw_tag(self, Rect2(Vector2.ZERO, size), index, hover, disabled, _code_font, false, _sweep)


## Sticky-note colours, one per entry (yellow, pink, mint, blue, lilac, peach).
const NOTE_COLORS := [Color(0.99, 0.91, 0.52), Color(0.98, 0.76, 0.80), Color(0.74, 0.93, 0.80),
		Color(0.72, 0.86, 0.97), Color(0.86, 0.80, 0.96), Color(0.99, 0.82, 0.63)]
const PEN := Color(0.10, 0.11, 0.13)
const BLUE_PEN := Color(0.16, 0.22, 0.42)
const RED_PEN := Color(0.78, 0.18, 0.22)


## Shared painter (also used by the "chosen" note that slides off): a sticky
## note with a darker glue strip on top, a lifted bottom-right corner and a
## handwritten-looking letter. Hover lifts it (bigger shadow, pen underline).
static func draw_tag(ci: CanvasItem, rect: Rect2, idx: int, glow: float, is_disabled := false, code_font: Font = null, stamped := false, _sweep := -1.0) -> void:
	var letter: String = LETTERS[idx % LETTERS.size()]
	var g := clampf(glow, 0.0, 1.0)
	var base: Color = NOTE_COLORS[idx % NOTE_COLORS.size()]
	if is_disabled:
		base = base.lerp(Color(0.80, 0.80, 0.78), 0.6)
	var p := rect.position
	var w := rect.size.x
	var h := rect.size.y
	var curl := 22.0
	# shadow: soft, longer under the lifted corner and when hovered
	var lift := 4.0 + 6.0 * g
	for k in 3:
		var o := lift * (k + 1) / 3.0
		ci.draw_colored_polygon(PackedVector2Array([p + Vector2(o * 0.6, o), p + Vector2(w + o * 0.4, o), p + Vector2(w + o * 0.9, h + o * 1.4), p + Vector2(o * 0.5, h + o)]), Color(0, 0, 0, 0.09))
	# note body (bottom-right corner turned up)
	var body := PackedVector2Array([p, p + Vector2(w, 0), p + Vector2(w, h - curl), p + Vector2(w - curl * 1.6, h), p + Vector2(0, h)])
	var lo := base.darkened(0.06)
	ci.draw_polygon(body, PackedColorArray([base, base, lo, lo, lo]))
	# glue strip along the top
	ci.draw_rect(Rect2(p, Vector2(w, 14)), Color(base.darkened(0.10), 0.9))
	ci.draw_line(p + Vector2(0, 14), p + Vector2(w, 14), Color(0, 0, 0, 0.04), 1.0)
	# the lifted corner's underside
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(w, h - curl), p + Vector2(w - curl * 1.6, h), p + Vector2(w - curl * 1.25, h - curl * 0.75)]), base.darkened(0.18))
	# letter, as if written with a pen
	var cy := rect.get_center().y + 7.0
	if code_font:
		ci.draw_string(code_font, Vector2(p.x + 34, cy + 12), letter + ".", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(BLUE_PEN, 0.85))
	# pencil margin line
	ci.draw_line(p + Vector2(96, 24), p + Vector2(96, h - 12), Color(PEN, 0.14), 1.0)
	# hover: a quick pen underline under the text
	if g > 0.02 and not stamped:
		var x0 := p.x + 120.0
		var x1 := x0 + (w - 200.0) * g
		ci.draw_line(Vector2(x0, p.y + h - 16), Vector2(x1, p.y + h - 18), Color(BLUE_PEN, 0.6 * g), 2.0, true)
	# chosen: a red pen circle round the letter and a tick
	if stamped:
		ci.draw_arc(Vector2(p.x + 50, cy), 30.0, 0.3, TAU + 0.6, 40, Color(RED_PEN, 0.85), 2.4, true)
		var t := Vector2(w - 70, h / 2.0) + p
		ci.draw_polyline(PackedVector2Array([t + Vector2(-14, 0), t + Vector2(-4, 11), t + Vector2(16, -14)]), Color(RED_PEN, 0.9), 3.0, true)
	if is_disabled:
		ci.draw_line(Vector2(p.x + 120, cy - 7), Vector2(p.x + w - 60, cy - 9), Color(PEN, 0.5), 2.0)


## Kept for older callers (the log): a small red ink tick instead of a card suit.
static func draw_suit(ci: CanvasItem, c: Vector2, r: float, _card_suit: int, col: Color, _rot := 0.0) -> void:
	ci.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.7, 0), c + Vector2(-r * 0.15, r * 0.6), c + Vector2(r * 0.8, -r * 0.7)]), col, 2.4, true)
