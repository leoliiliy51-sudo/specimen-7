extends Control
## One catalogue entry in the observation register: thumbnail mounted like a
## plate (an empty one is a blank glass slide), entry number, time, chapter,
## real-world date and a line excerpt.

signal activated(card: Control)
signal delete_requested(card: Control)
signal hovered(card: Control)

const SIZE := Vector2(690, 218)
const THUMB := Rect2(18, 28, 288, 162)
const TEXT_X := 334.0
const DEL_RADIUS := 15.0

const UI := preload("res://scenes/ui/common/amour_ui.gd")
const INK := Color(0.13, 0.12, 0.11)
const INK_SOFT := Color(0.34, 0.34, 0.30)
const RED_INK := Color(0.66, 0.15, 0.13)
const GILT := Color(0.66, 0.54, 0.32)
const PHOTO := Color(0.86, 0.84, 0.76)       ## card mount
const GLASS := Color(0.80, 0.86, 0.84)

var slot := ""
var index_label := ""           ## "No. 01", "AUTO", "QUICK"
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
	# Hover wash + red-ink accent bar in the margin.
	if h > 0.001:
		draw_rect(r.grow_individual(4, 2, 4, 2), Color(0.30, 0.44, 0.36, 0.10 * h))
		draw_rect(Rect2(-6, 14, 3, (SIZE.y - 28) * h), Color(RED_INK, 0.85 * h))
	# Register row rules.
	draw_line(Vector2(0, SIZE.y - 1), Vector2(SIZE.x, SIZE.y - 1), Color(INK, 0.22), 1.0)
	draw_line(Vector2(0, SIZE.y + 3), Vector2(SIZE.x, SIZE.y + 3), Color(INK, 0.10), 1.0)
	draw_line(Vector2(TEXT_X - 14, 18), Vector2(TEXT_X - 14, SIZE.y - 18), Color(RED_INK, 0.25), 1.0)

	# The plate: a card mount with a thin ink border, the image (or a blank glass slide) set in it.
	var lift := 2.0 * h
	var tr := Rect2(THUMB.position - Vector2(0, lift), THUMB.size)
	draw_rect(Rect2(tr.position + Vector2(4, 6 + lift), tr.size).grow(7), Color(0, 0, 0, 0.14 + 0.08 * h))
	draw_rect(tr.grow(8), PHOTO)
	draw_rect(tr.grow(5), Color(INK, 0.45), false, 1.0)
	if thumb and not info.is_empty():
		var tsz := thumb.get_size()
		var zoom := 1.0 - 0.045 * h
		var src := Rect2(tsz * (1.0 - zoom) * 0.5, tsz * zoom)
		draw_texture_rect_region(thumb, tr, src)
		if develop > 0.0:
			draw_rect(tr, Color(0.96, 0.95, 0.90, develop))
	elif not info.is_empty():
		# Saved without a picture (headless/tests): slate plate with the flask mark.
		draw_rect(tr, Color(0.07, 0.10, 0.10))
		UI.flask_icon(self, tr.get_center(), 30.0, Color(GILT, 0.8), 2.0, 0.6)
	else:
		_blank_slide(tr, h)
	# brass reticle brackets that close in on hover
	UI.corner_brackets(self, tr.grow(3.0 + 3.0 * (1.0 - h)), 22.0, Color(GILT, 0.55 + 0.45 * h), 2.0)

	# Delete mark.
	if deletable and not info.is_empty() and h > 0.01:
		var dc := _del_center()
		var col := RED_INK if _del_hover else Color(INK_SOFT, 0.7 * h)
		draw_arc(dc, DEL_RADIUS, 0, TAU, 32, col, 1.5, true)
		draw_line(dc + Vector2(-6, -6), dc + Vector2(6, 6), col, 2.0, true)
		draw_line(dc + Vector2(-6, 6), dc + Vector2(6, -6), col, 2.0, true)


## An empty glass microscope slide on the mount: pale glass, a paper label
## strip on the left, an empty cover-slip square and a faint scale.
func _blank_slide(tr: Rect2, h: float) -> void:
	draw_rect(tr, Color(0.82, 0.80, 0.72))
	var g := Rect2(tr.position + Vector2(10, tr.size.y * 0.27), Vector2(tr.size.x - 20, tr.size.y * 0.46))
	draw_rect(Rect2(g.position + Vector2(3, 4), g.size), Color(0, 0, 0, 0.10))
	draw_rect(g, Color(GLASS, 0.85))
	draw_rect(g, Color(INK, 0.30), false, 1.0)
	# glint
	draw_line(g.position + Vector2(g.size.x * 0.55, 4), g.position + Vector2(g.size.x * 0.42, g.size.y - 4), Color(1, 1, 1, 0.45), 3.0)
	# label strip
	var lab := Rect2(g.position + Vector2(6, 6), Vector2(g.size.x * 0.24, g.size.y - 12))
	draw_rect(lab, Color(0.95, 0.93, 0.86))
	for i in 3:
		var y := lab.position.y + 14.0 + i * 13.0
		if y < lab.end.y - 4.0:
			draw_line(Vector2(lab.position.x + 6, y), Vector2(lab.end.x - 6, y), Color(INK, 0.25), 1.0)
	# empty cover slip where a specimen would sit
	var cs := g.size.y - 18.0
	var cr := Rect2(Vector2(g.position.x + g.size.x * 0.62 - cs * 0.5, g.position.y + 9.0), Vector2(cs, cs))
	draw_rect(cr, Color(INK, 0.22 + 0.25 * h), false, 1.0)
	draw_line(cr.get_center() - Vector2(7, 0), cr.get_center() + Vector2(7, 0), Color(INK, 0.25 + 0.3 * h), 1.0)
	draw_line(cr.get_center() - Vector2(0, 7), cr.get_center() + Vector2(0, 7), Color(INK, 0.25 + 0.3 * h), 1.0)
