extends Control
## Confirmation slip: a punched catalogue card in the register's style (예 / 아니요).
## Usage: var slip := PaperSlip.new(); add_child(slip); slip.ask(msg, yes, no)
##        var yes: bool = await slip.answered

signal answered(yes: bool)

const SIZE := Vector2(620, 300)
const PAPER := Color(0.92, 0.90, 0.82)
const INK := Color(0.13, 0.12, 0.11)
const INK_SOFT := Color(0.34, 0.34, 0.30)
const RED_INK := Color(0.66, 0.15, 0.13)
const GILT := Color(0.78, 0.66, 0.43)
const RULE := Color(0.30, 0.44, 0.36, 0.22)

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
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.02, 0.02, 0.42))
	var r := _slip_rect()
	for i in 5:
		draw_rect(Rect2(r.position + Vector2(8, 12), r.size).grow(float(i) * 4.0), Color(0, 0, 0, 0.07))
	draw_rect(r, PAPER)
	# catalogue-card rules: red header line, faint green margin rule
	draw_line(Vector2(r.position.x + 22, r.position.y + 30), Vector2(r.end.x - 22, r.position.y + 30), Color(RED_INK, 0.75), 2.0)
	draw_line(Vector2(r.position.x + 22, r.position.y + 35), Vector2(r.end.x - 22, r.position.y + 35), Color(RED_INK, 0.4), 1.0)
	draw_line(Vector2(r.position.x + 44, r.position.y + 40), Vector2(r.position.x + 44, r.end.y - 14), RULE, 1.0)
	draw_rect(r.grow(-6), Color(INK, 0.35), false, 1.0)
	# filing-drawer punch hole at the bottom centre
	draw_circle(Vector2(r.get_center().x, r.end.y - 18), 9.0, Color(0.01, 0.02, 0.02, 0.85))
	draw_arc(Vector2(r.get_center().x, r.end.y - 18), 9.0, 0, TAU, 24, Color(INK, 0.4), 1.0, true)
	# answer divider
	var sep_y := r.position.y + r.size.y * 0.62
	var x := r.position.x + 26
	while x < r.end.x - 26:
		draw_line(Vector2(x, sep_y), Vector2(x + 8, sep_y), Color(INK, 0.3), 1.5)
		x += 16
	# the chosen answer: underlined and ticked in red ink
	var orr := _opt_rect(choice)
	draw_line(Vector2(orr.position.x + 40, orr.end.y - 6), Vector2(orr.end.x - 40, orr.end.y - 6), RED_INK, 2.0)
	_tick(Vector2(orr.position.x + 24, orr.get_center().y + 2), RED_INK)


func _tick(c: Vector2, col: Color) -> void:
	draw_rect(Rect2(c - Vector2(9, 9), Vector2(18, 18)), Color(INK, 0.55), false, 1.2)
	draw_polyline(PackedVector2Array([c + Vector2(-6, 0), c + Vector2(-1, 6), c + Vector2(9, -9)]), col, 2.5, true)
