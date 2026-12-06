extends Control
## One register row in the guest register: thumbnail "photo", room number,
## night clock, chapter, real-world date and a line excerpt.

signal activated(card: Control)
signal delete_requested(card: Control)
signal hovered(card: Control)

const SIZE := Vector2(690, 218)
const THUMB := Rect2(18, 28, 288, 162)
const TEXT_X := 334.0
const DEL_RADIUS := 15.0

const INK := Color(0.17, 0.12, 0.10)
const INK_SOFT := Color(0.40, 0.32, 0.27)
const RED_INK := Color(0.62, 0.11, 0.16)
const GILT := Color(0.80, 0.62, 0.32)
const PHOTO := Color(0.99, 0.97, 0.93)

var slot := ""
var index_label := ""           ## "ROOM 01", "AUTO", "QUICK"
var info: Dictionary = {}
var thumb: Texture2D
var enabled := true
var deletable := true
var focused := false:
	set(v):
		if v == focused:
			return
		focused = v
		_animate_hover()
var develop := 0.0:             ## 1 = freshly saved photo still white, fades to 0
	set(v): develop = v; queue_redraw()

var _hover_t := 0.0:
	set(v): _hover_t = v; queue_redraw()
var _del_hover := false
var _hover_tween: Tween
var _labels := {}


func _ready() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_PASS
	focus_mode = Control.FOCUS_NONE
	mouse_entered.connect(func() -> void: hovered.emit(self))
	mouse_exited.connect(func() -> void: _del_hover = false; queue_redraw())
	for key in ["room", "clock", "chapter", "date", "speaker", "excerpt", "vacant"]:
		var l := Label.new()
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		add_child(l)
		_labels[key] = l
	var w := SIZE.x - TEXT_X - 22
	_place("room", Vector2(TEXT_X, 18), Vector2(w * 0.55, 40))
	_place("clock", Vector2(TEXT_X + 118, 20), Vector2(w - 118 - 30, 40))
	_labels.clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place("chapter", Vector2(TEXT_X, 62), Vector2(w, 32))
	_place("date", Vector2(TEXT_X, 94), Vector2(w, 28))
	_place("speaker", Vector2(TEXT_X, 128), Vector2(w, 28))
	_place("excerpt", Vector2(TEXT_X, 154), Vector2(w, 60))
	_labels.excerpt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_labels.excerpt.max_lines_visible = 2
	_labels.excerpt.clip_text = true
	_place("vacant", Vector2(TEXT_X, 70), Vector2(w, 90))
	_labels.vacant.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_labels.vacant.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_labels.vacant.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func index_room() -> String:
	return _labels.room.text


func _place(key: String, pos: Vector2, sz: Vector2) -> void:
	var l: Label = _labels[key]
	l.position = pos
	l.size = sz


var _body: Font
var _display: Font


func apply_fonts(body: Font, display: Font, body_size: int) -> void:
	_body = body
	_display = display
	_style("room", display, 31, INK)
	_style("clock", display, 29, RED_INK)
	_style("chapter", body, body_size - 2, INK_SOFT)
	_style("date", display, 22, Color(INK_SOFT, 0.85))
	_style("speaker", body, body_size - 4, INK)
	_style("excerpt", body, body_size - 3, INK)
	_style("vacant", body, body_size, Color(INK_SOFT, 0.75))
	_labels.excerpt.add_theme_constant_override(&"line_spacing", -2)


func _style(key: String, font: Font, sz: int, col: Color) -> void:
	var l: Label = _labels[key]
	l.add_theme_font_override(&"font", font)
	l.add_theme_font_size_override(&"font_size", sz)
	l.add_theme_color_override(&"font_color", col)


## Fill the row. `texts` = {room, clock, chapter, date, speaker, speaker_color, excerpt, vacant}
func set_content(texts: Dictionary) -> void:
	var has_data := not info.is_empty()
	for key in ["room", "clock", "chapter", "date", "speaker", "excerpt"]:
		_labels[key].text = str(texts.get(key, ""))
		_labels[key].visible = has_data or key == "room"
	_labels.clock.add_theme_font_size_override(&"font_size", 22 if texts.get("clock_small", false) else 29)
	_labels.clock.add_theme_font_override(&"font", _body if texts.get("clock_small", false) else _display)
	if texts.has("speaker_color"):
		_labels.speaker.add_theme_color_override(&"font_color", texts.speaker_color)
	_labels.vacant.text = str(texts.get("vacant", ""))
	_labels.vacant.visible = not has_data
	modulate.a = 1.0 if enabled else 0.42
	queue_redraw()


func _animate_hover() -> void:
	if _hover_tween:
		_hover_tween.kill()
	_hover_tween = create_tween()
	_hover_tween.tween_property(self, "_hover_t", 1.0 if focused else 0.0, 0.22 if focused else 0.3) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _del_center() -> Vector2:
	return Vector2(SIZE.x - 20, 22)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var over: bool = deletable and not info.is_empty() and event.position.distance_to(_del_center()) < DEL_RADIUS + 6
		if over != _del_hover:
			_del_hover = over
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if _del_hover:
			delete_requested.emit(self)
		else:
			activated.emit(self)


func _draw() -> void:
	var h := _hover_t
	var r := Rect2(Vector2.ZERO, SIZE)
	# Hover wash + gilt accent bar.
	if h > 0.001:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.78, 0.60, 0.33, 0.13 * h)
		sb.set_corner_radius_all(8)
		draw_style_box(sb, r.grow_individual(4, 2, 4, 2))
		draw_rect(Rect2(-6, 14, 4, (SIZE.y - 28) * h), Color(GILT, h))
	# Register row rules.
	draw_line(Vector2(0, SIZE.y - 1), Vector2(SIZE.x, SIZE.y - 1), Color(INK, 0.22), 1.0)
	draw_line(Vector2(0, SIZE.y + 3), Vector2(SIZE.x, SIZE.y + 3), Color(INK, 0.10), 1.0)
	draw_line(Vector2(TEXT_X - 14, 18), Vector2(TEXT_X - 14, SIZE.y - 18), Color(0.62, 0.11, 0.16, 0.25), 1.0)

	# The "photo": white border, shadow, gold corners.
	var lift := 2.0 * h
	var tr := Rect2(THUMB.position - Vector2(0, lift), THUMB.size)
	draw_rect(Rect2(tr.position + Vector2(5, 7 + lift), tr.size).grow(6), Color(0, 0, 0, 0.16 + 0.08 * h))
	draw_rect(tr.grow(7), PHOTO)
	if thumb and not info.is_empty():
		var tsz := thumb.get_size()
		var zoom := 1.0 - 0.045 * h
		var src := Rect2(tsz * (1.0 - zoom) * 0.5, tsz * zoom)
		draw_texture_rect_region(thumb, tr, src)
		if develop > 0.0:
			draw_rect(tr, Color(1, 0.98, 0.94, develop))
	elif not info.is_empty():
		# Saved without a picture (headless/tests): night-blue placeholder.
		draw_rect(tr, Color(0.10, 0.08, 0.18))
		_moon(tr.get_center(), 26.0, Color(0.86, 0.69, 0.38, 0.8))
	else:
		draw_rect(tr, Color(0.90, 0.86, 0.77))
		var x := tr.position.x - tr.size.y
		while x < tr.end.x:
			var a := Vector2(maxf(x, tr.position.x), tr.position.y + maxf(0.0, tr.position.x - x))
			var b := Vector2(minf(x + tr.size.y, tr.end.x), tr.position.y + minf(tr.size.y, tr.end.x - x))
			if a.x < b.x:
				draw_line(a, b, Color(INK, 0.06), 1.0)
			x += 14.0
		_keyhole(tr.get_center(), 22.0, Color(INK_SOFT, 0.35 + 0.3 * h))
	for c in [tr.position, Vector2(tr.end.x, tr.position.y), tr.end, Vector2(tr.position.x, tr.end.y)]:
		var sx: float = 1.0 if c.x <= tr.position.x + 1 else -1.0
		var sy: float = 1.0 if c.y <= tr.position.y + 1 else -1.0
		var o: Vector2 = c + Vector2(-7 * sx, -7 * sy)
		draw_colored_polygon(PackedVector2Array([o, o + Vector2(30 * sx, 0), o + Vector2(0, 30 * sy)]), Color(GILT, 0.9))

	# Delete mark.
	if deletable and not info.is_empty() and h > 0.01:
		var dc := _del_center()
		var col := RED_INK if _del_hover else Color(INK_SOFT, 0.7 * h)
		draw_arc(dc, DEL_RADIUS, 0, TAU, 32, col, 1.5, true)
		draw_line(dc + Vector2(-6, -6), dc + Vector2(6, 6), col, 2.0, true)
		draw_line(dc + Vector2(-6, 6), dc + Vector2(6, -6), col, 2.0, true)


func _keyhole(c: Vector2, r: float, col: Color) -> void:
	draw_circle(c + Vector2(0, -r * 0.3), r * 0.45, col)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.24, -r * 0.05), c + Vector2(r * 0.24, -r * 0.05), c + Vector2(r * 0.4, r * 0.95), c + Vector2(-r * 0.4, r * 0.95)]), col)


func _moon(c: Vector2, r: float, col: Color) -> void:
	draw_circle(c, r, col)
	draw_circle(c + Vector2(r * 0.42, -r * 0.18), r * 0.88, Color(0.10, 0.08, 0.18))
