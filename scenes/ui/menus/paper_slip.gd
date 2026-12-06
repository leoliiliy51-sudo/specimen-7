extends Control
## Confirmation slip in the register's paper style (예 / 아니요).
## Usage: var slip := PaperSlip.new(); add_child(slip); slip.ask(msg, yes, no)
##        var yes: bool = await slip.answered

signal answered(yes: bool)

const SIZE := Vector2(620, 300)
const PAPER := Color(0.97, 0.94, 0.86)
const INK := Color(0.17, 0.12, 0.10)
const INK_SOFT := Color(0.40, 0.32, 0.27)
const RED_INK := Color(0.62, 0.11, 0.16)
const GILT := Color(0.80, 0.62, 0.32)

var choice := 1:          ## 0 = yes, 1 = no (default to the safe answer)
	set(v): choice = v; queue_redraw()
var body_font: Font
var body_size := 34

var _msg: Label
var _opts: Array[Label] = []
var _hover := -1
var _done := false


func _ready() -> void:
	position = Vector2.ZERO
	size = get_viewport_rect().size
	mouse_filter = Control.MOUSE_FILTER_STOP
	_msg = Label.new()
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_msg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_msg)
	for i in 2:
		var l := Label.new()
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(l)
		_opts.append(l)


func _slip_rect() -> Rect2:
	return Rect2((size - SIZE) * 0.5 + Vector2(0, -20), SIZE)


func _opt_rect(i: int) -> Rect2:
	var r := _slip_rect()
	return Rect2(r.position + Vector2(70 + i * 260, SIZE.y - 96), Vector2(220, 64))


func ask(message: String, yes_text: String, no_text: String) -> void:
	var r := _slip_rect()
	# size before text: an autowrapped label sized at width 0 grows very tall
	_msg.position = r.position + Vector2(48, 34)
	_msg.custom_minimum_size = Vector2(SIZE.x - 96, 0)
	_msg.size = Vector2(SIZE.x - 96, SIZE.y - 150)
	_msg.text = message
	_msg.add_theme_font_override(&"font", body_font)
	_msg.add_theme_font_size_override(&"font_size", body_size)
	_msg.add_theme_color_override(&"font_color", INK)
	for i in 2:
		var l := _opts[i]
		l.text = yes_text if i == 0 else no_text
		var orr := _opt_rect(i)
		l.position = orr.position
		l.size = orr.size
		l.add_theme_font_override(&"font", body_font)
		l.add_theme_font_size_override(&"font_size", body_size)
	_recolor()
	modulate.a = 0.0
	scale = Vector2(0.96, 0.96)
	pivot_offset = size * 0.5
	var t := create_tween().set_parallel(true)
	t.tween_property(self, "modulate:a", 1.0, 0.18)
	t.tween_property(self, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func finish(yes: bool) -> void:
	if _done:
		return
	_done = true
	var t := create_tween().set_parallel(true)
	t.tween_property(self, "modulate:a", 0.0, 0.14)
	t.tween_property(self, "scale", Vector2(0.97, 0.97), 0.14)
	answered.emit(yes)
	await t.finished
	queue_free()


func _recolor() -> void:
	for i in 2:
		var on := i == choice
		_opts[i].add_theme_color_override(&"font_color", RED_INK if on else INK_SOFT)
	queue_redraw()


func handle_key(event: InputEvent) -> bool:
	if _done:
		return true
	if event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_right"):
		choice = 1 - choice
		_recolor()
	elif event.is_action_pressed(&"ui_accept"):
		finish(choice == 0)
	elif event.is_action_pressed(&"ui_cancel"):
		finish(false)
	else:
		return false
	return true


func _gui_input(event: InputEvent) -> void:
	if _done:
		return
	if event is InputEventMouseMotion:
		var h := -1
		for i in 2:
			if _opt_rect(i).grow(8).has_point(event.position):
				h = i
		if h != _hover:
			_hover = h
			if h >= 0:
				choice = h
				_recolor()
	elif event is InputEventMouseButton and event.pressed:
		accept_event()
		if event.button_index == MOUSE_BUTTON_RIGHT:
			finish(false)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			for i in 2:
				if _opt_rect(i).grow(8).has_point(event.position):
					finish(i == 0)
					return
			if not _slip_rect().has_point(event.position):
				finish(false)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.02, 0.04, 0.38))
	var r := _slip_rect()
	for i in 5:
		draw_rect(Rect2(r.position + Vector2(8, 12), r.size).grow(float(i) * 4.0), Color(0, 0, 0, 0.07))
	draw_rect(r, PAPER)
	draw_rect(r.grow(-12), Color(RED_INK, 0.8), false, 2.0)
	draw_rect(r.grow(-18), Color(RED_INK, 0.45), false, 1.0)
	# torn-ticket notches
	for s in [0.0, 1.0]:
		draw_circle(Vector2(r.position.x + s * r.size.x, r.position.y + r.size.y * 0.62), 14.0, Color(0.05, 0.02, 0.04, 0.9))
	var sep_y := r.position.y + r.size.y * 0.62
	var x := r.position.x + 26
	while x < r.end.x - 26:
		draw_line(Vector2(x, sep_y), Vector2(x + 8, sep_y), Color(INK, 0.3), 1.5)
		x += 16
	var orr := _opt_rect(choice)
	draw_line(Vector2(orr.position.x + 40, orr.end.y - 6), Vector2(orr.end.x - 40, orr.end.y - 6), RED_INK, 2.0)
	_diamond(Vector2(orr.position.x + 26, orr.get_center().y + 2), 7.0, RED_INK)


func _diamond(c: Vector2, s: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.7, 0), c + Vector2(0, s), c + Vector2(-s * 0.7, 0)]), col)
