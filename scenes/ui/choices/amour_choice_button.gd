extends DialogicNode_ChoiceButton
## A choice drawn as an entry on the observation terminal: a dark glass bar
## with a mono entry code ("[A]  ENTRY 07-A"), a thin cyan bar on the left, and
## on hover a scanning sweep and a ▶ cursor. The layer stacks the entries; the
## entry handles its own hover slide.

const TAG_SIZE := Vector2(920, 96)
const GLASS := Color(0.025, 0.040, 0.050, 0.90)
const CYAN := Color(0.62, 0.86, 0.93)
const TEAL := Color(0.33, 0.92, 0.74)
const IVORY := Color(0.92, 0.95, 0.97)
const INK := IVORY  ## text colour (name kept for the layer's ghost)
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
	_label.offset_left = 250
	_label.offset_right = -60
	_label.offset_top = 6
	_label.offset_bottom = -6
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_color_override(&"font_color", IVORY)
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


## Long entries step the font down until they fit the tag (two lines at most).
func _fit_text() -> void:
	var font: Font = _label.get_theme_font(&"font")
	var w := TAG_SIZE.x - 250.0 - 60.0
	var room := TAG_SIZE.y - 22.0
	var fs := _base_font_size
	while fs > 22:
		var h := font.get_multiline_string_size(_label.text, HORIZONTAL_ALIGNMENT_LEFT, w, fs).y
		if h <= room:
			break
		fs -= 2
	_label.add_theme_font_size_override(&"font_size", fs)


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


var _sweep := 0.0


func _process(delta: float) -> void:
	if hover > 0.02:
		_sweep = fmod(_sweep + delta * 0.9, 1.0)
		queue_redraw()


func _draw() -> void:
	draw_tag(self, Rect2(Vector2.ZERO, size), index, hover, disabled, _code_font, false, _sweep)


## Shared entry painter (also used by the "logged" ghost that slides off).
static func draw_tag(ci: CanvasItem, rect: Rect2, idx: int, glow: float, is_disabled := false, code_font: Font = null, stamped := false, sweep := -1.0) -> void:
	var letter: String = LETTERS[idx % LETTERS.size()]
	var g := clampf(glow, 0.0, 1.0)
	# glass body
	ci.draw_rect(rect, Color(GLASS, GLASS.a * (0.85 + 0.15 * g)))
	if g > 0.0:
		ci.draw_rect(rect, Color(TEAL, 0.07 * g))
	# scanlines
	var y := rect.position.y + 3.0
	while y < rect.end.y:
		ci.draw_line(Vector2(rect.position.x, y), Vector2(rect.end.x, y), Color(CYAN, 0.025), 1.0)
		y += 4.0
	# hover sweep: a soft vertical band crossing left to right
	if sweep >= 0.0 and g > 0.05:
		var sx := rect.position.x + rect.size.x * sweep
		for k in 24:
			var a := (1.0 - k / 24.0) * 0.06 * g
			ci.draw_line(Vector2(sx - k * 3.0, rect.position.y + 1), Vector2(sx - k * 3.0, rect.end.y - 1), Color(TEAL, a), 3.0)
	# frame: hairline, brighter on hover; left bar
	ci.draw_rect(rect, Color(CYAN, 0.22 + 0.5 * g), false, 1.0)
	ci.draw_rect(Rect2(rect.position, Vector2(4.0 + 3.0 * g, rect.size.y)), Color(TEAL if g > 0.5 or stamped else CYAN, 0.55 + 0.45 * g))
	# corner ticks
	var L := 12.0
	var c := Color(CYAN, 0.5 + 0.5 * g)
	ci.draw_line(rect.end - Vector2(0, L), rect.end, c, 2.0)
	ci.draw_line(rect.end - Vector2(L, 0), rect.end, c, 2.0)
	ci.draw_line(Vector2(rect.end.x - L, rect.position.y), Vector2(rect.end.x, rect.position.y), c, 2.0)
	ci.draw_line(Vector2(rect.end.x, rect.position.y), Vector2(rect.end.x, rect.position.y + L), c, 2.0)
	# entry code column
	var cx := rect.position.x + 26.0
	var cy := rect.get_center().y
	if code_font:
		ci.draw_string(code_font, Vector2(cx, cy - 8), "[%s]" % letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(IVORY if g > 0.5 else CYAN, 0.9))
		ci.draw_string(code_font, Vector2(cx, cy + 22), "ENTRY 07-%s" % letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(CYAN, 0.5))
	ci.draw_line(Vector2(rect.position.x + 200, rect.position.y + 16), Vector2(rect.position.x + 200, rect.end.y - 16), Color(CYAN, 0.25), 1.0)
	# ▶ cursor
	if g > 0.02 or stamped:
		var a2 := 1.0 if stamped else g
		var px := rect.position.x + 214.0 + 4.0 * a2
		ci.draw_colored_polygon(PackedVector2Array([Vector2(px, cy - 9), Vector2(px + 14, cy), Vector2(px, cy + 9)]), Color(TEAL, a2))
	if stamped and code_font:
		ci.draw_string(code_font, Vector2(rect.end.x - 120, rect.position.y + 26), "LOGGED", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, TEAL)
	if is_disabled:
		ci.draw_line(Vector2(rect.position.x + 250, cy), Vector2(rect.end.x - 40, cy), Color(CYAN, 0.4), 1.5)


## Kept for older callers (the log): a small red ink tick instead of a card suit.
static func draw_suit(ci: CanvasItem, c: Vector2, r: float, _card_suit: int, col: Color, _rot := 0.0) -> void:
	ci.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.7, 0), c + Vector2(-r * 0.15, r * 0.6), c + Vector2(r * 0.8, -r * 0.7)]), col, 2.4, true)
