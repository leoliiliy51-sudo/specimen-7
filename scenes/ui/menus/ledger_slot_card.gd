extends Control
## One recorded file in the observation archive: a CCTV still (scanlines,
## corner brackets, REC timestamp; an empty slot is a NO SIGNAL feed), the file
## number, time, chapter, real-world date and a line excerpt.

signal activated(card: Control)
signal delete_requested(card: Control)
signal hovered(card: Control)

const SIZE := Vector2(690, 218)
const THUMB := Rect2(18, 28, 288, 162)
const TEXT_X := 334.0
const DEL_RADIUS := 15.0

const UI := preload("res://scenes/ui/common/amour_ui.gd")
const LINE := Color(0.62, 0.86, 0.93)
const TEXT := Color(0.91, 0.95, 0.97)
const TEXT_SOFT := Color(0.56, 0.66, 0.72)
const TEAL := Color(0.33, 0.92, 0.74)
const ALARM := Color(0.96, 0.27, 0.32)

var slot := ""
var index_label := ""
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
var develop := 0.0:             ## 1 = just written: the still flashes white and settles
	set(v): develop = v; queue_redraw()

var _hover_t := 0.0:
	set(v): _hover_t = v; queue_redraw()
var _del_hover := false
var _hover_tween: Tween
var _labels := {}
var _noise_seed := 0


func _ready() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_PASS
	focus_mode = Control.FOCUS_NONE
	_noise_seed = randi()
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
	_labels.vacant.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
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
	var mono := UI.mono_font()
	_style("room", mono, 30, TEXT)
	_style("clock", mono, 22, TEAL)
	_style("chapter", body, body_size - 2, TEXT_SOFT)
	_style("date", mono, 19, Color(TEXT_SOFT, 0.85))
	_style("speaker", body, body_size - 4, TEXT)
	_style("excerpt", body, body_size - 3, Color(TEXT, 0.88))
	_style("vacant", body, body_size, Color(TEXT_SOFT, 0.75))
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
	_labels.clock.add_theme_font_size_override(&"font_size", 20 if texts.get("clock_small", false) else 22)
	_labels.clock.add_theme_font_override(&"font", _body if texts.get("clock_small", false) else UI.mono_font())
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
	# Row: hairline frame, selection wash + teal index bar on hover.
	if h > 0.001:
		draw_rect(r.grow_individual(4, 2, 4, 2), Color(LINE, 0.06 * h))
		draw_rect(Rect2(-6, 14, 3, (SIZE.y - 28) * h), Color(TEAL, 0.9 * h))
	draw_line(Vector2(0, SIZE.y - 1), Vector2(SIZE.x, SIZE.y - 1), Color(LINE, 0.16), 1.0)
	draw_line(Vector2(TEXT_X - 14, 18), Vector2(TEXT_X - 14, SIZE.y - 18), Color(LINE, 0.14), 1.0)

	# The still.
	var tr := THUMB
	draw_rect(tr.grow(4), Color(0.0, 0.0, 0.0, 0.6))
	if thumb and not info.is_empty():
		var tsz := thumb.get_size()
		var zoom := 1.0 - 0.045 * h
		var src := Rect2(tsz * (1.0 - zoom) * 0.5, tsz * zoom)
		draw_texture_rect_region(thumb, tr, src, Color(0.82, 0.95, 0.98))
		draw_rect(tr, Color(0.05, 0.18, 0.2, 0.18))
		if develop > 0.0:
			draw_rect(tr, Color(0.9, 1.0, 1.0, develop))
		_feed_overlay(tr, h)
	elif not info.is_empty():
		# Saved without a picture (headless/tests): dark feed with the eye mark.
		draw_rect(tr, Color(0.03, 0.06, 0.07))
		UI.eye_icon(self, tr.get_center(), 34.0, Color(LINE, 0.6), 1.6)
		_feed_overlay(tr, h)
	else:
		_no_signal(tr, h)
	UI.scanlines(self, tr, Color(0, 0, 0, 0.22), 3.0)
	draw_rect(tr, Color(LINE, 0.25 + 0.3 * h), false, 1.0)
	UI.corner_brackets(self, tr.grow(5.0 + 3.0 * (1.0 - h)), 18.0, Color(LINE, 0.5 + 0.5 * h), 1.6)

	# Delete mark.
	if deletable and not info.is_empty() and h > 0.01:
		var dc := _del_center()
		var col := ALARM if _del_hover else Color(TEXT_SOFT, 0.7 * h)
		var dr := Rect2(dc - Vector2(DEL_RADIUS, DEL_RADIUS), Vector2(DEL_RADIUS, DEL_RADIUS) * 2.0)
		draw_rect(dr, col, false, 1.4)
		draw_line(dc + Vector2(-6, -6), dc + Vector2(6, 6), col, 2.0, true)
		draw_line(dc + Vector2(-6, 6), dc + Vector2(6, -6), col, 2.0, true)


## REC dot and feed id over a recorded still.
func _feed_overlay(tr: Rect2, h: float) -> void:
	var f := UI.mono_font()
	draw_circle(tr.position + Vector2(12, 13), 4.0, Color(ALARM, 0.9))
	draw_string(f, tr.position + Vector2(22, 18), "REC", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(TEXT, 0.85))
	draw_string(f, tr.position + Vector2(8, tr.size.y - 8), "CAM-07", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(TEXT, 0.75))
	# centre reticle, stronger on hover
	var c := tr.get_center()
	var col := Color(LINE, 0.25 + 0.35 * h)
	draw_line(c - Vector2(10, 0), c - Vector2(4, 0), col, 1.0)
	draw_line(c + Vector2(4, 0), c + Vector2(10, 0), col, 1.0)
	draw_line(c - Vector2(0, 10), c - Vector2(0, 4), col, 1.0)
	draw_line(c + Vector2(0, 4), c + Vector2(0, 10), col, 1.0)


## Empty slot: a dead feed — dark static and "NO SIGNAL".
func _no_signal(tr: Rect2, h: float) -> void:
	draw_rect(tr, Color(0.025, 0.035, 0.042))
	var rng := RandomNumberGenerator.new()
	rng.seed = _noise_seed
	for i in 220:
		var p := tr.position + Vector2(rng.randf() * tr.size.x, rng.randf() * tr.size.y)
		draw_rect(Rect2(p, Vector2(rng.randf_range(1.0, 3.0), 1.0)), Color(LINE, rng.randf_range(0.03, 0.12)))
	var f := UI.mono_font()
	var t := "NO SIGNAL"
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	draw_string(f, tr.get_center() + Vector2(-w * 0.5, 7), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(LINE, 0.4 + 0.35 * h))
	draw_string(f, tr.position + Vector2(8, tr.size.y - 8), "CAM-07  --:--:--", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(LINE, 0.3))
