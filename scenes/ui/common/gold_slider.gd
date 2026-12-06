extends Control
## Brass instrument slider: a ruler scale with an index needle riding a slot.
## Mouse drag / click, wheel, and ←/→ when focused. The knob eases toward
## the value so keyboard steps glide instead of jumping.

signal value_changed(value: float)

const UI := preload("res://scenes/ui/common/amour_ui.gd")

var min_value := 0.0
var max_value := 1.0
var step := 0.05
var value := 0.5:
	set(v):
		v = clampf(snappedf(v, step) if step > 0.0 else v, min_value, max_value)
		if is_equal_approx(v, value):
			return
		value = v
		if not _silent:
			value_changed.emit(value)
		queue_redraw()

var _silent := false
var _shown := -1.0
var _hover := 0.0
var _dragging := false


func _init(lo := 0.0, hi := 1.0, step_size := 0.05, initial := 0.5) -> void:
	min_value = lo
	max_value = hi
	step = step_size
	value = initial
	_shown = _ratio()
	custom_minimum_size = Vector2(320, 44)
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func set_value_no_signal(v: float) -> void:
	_silent = true
	value = v
	_silent = false
	_shown = _ratio()
	queue_redraw()


func _ratio() -> float:
	return 0.0 if max_value <= min_value else (value - min_value) / (max_value - min_value)


func _track() -> Rect2:
	return Rect2(Vector2(14, size.y / 2.0), Vector2(size.x - 28, 0))


func _process(delta: float) -> void:
	var target := _ratio()
	var hov := 1.0 if (_dragging or has_focus() or get_global_rect().has_point(get_global_mouse_position())) else 0.0
	if absf(_shown - target) > 0.0005 or absf(_hover - hov) > 0.001:
		_shown = lerpf(_shown, target, clampf(delta * 16.0, 0.0, 1.0))
		_hover = move_toward(_hover, hov, delta * 6.0)
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
			if mb.pressed:
				grab_focus()
				_set_from_x(mb.position.x)
			accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			value += _nudge()
			accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			value -= _nudge()
			accept_event()
	elif event is InputEventMouseMotion and _dragging:
		_set_from_x((event as InputEventMouseMotion).position.x)
		accept_event()
	elif event.is_action_pressed(&"ui_right", true):
		value += _nudge()
		accept_event()
	elif event.is_action_pressed(&"ui_left", true):
		value -= _nudge()
		accept_event()


func _nudge() -> float:
	return maxf(step, (max_value - min_value) / 20.0)


func _set_from_x(x: float) -> void:
	var t := _track()
	var r := clampf((x - t.position.x) / t.size.x, 0.0, 1.0)
	value = min_value + r * (max_value - min_value)


func _draw() -> void:
	var t := _track()
	var y := t.position.y
	var x0 := t.position.x
	var x1 := t.position.x + t.size.x
	var xk := lerpf(x0, x1, clampf(_shown, 0.0, 1.0))
	var brass := UI.GOLD.lerp(UI.GOLD_BRIGHT, _hover * 0.6)
	# ruler graduations below the slot: every 2 %, longer every 10 %
	for i in 51:
		var x := lerpf(x0, x1, i / 50.0)
		var h := 9.0 if i % 25 == 0 else (6.0 if i % 5 == 0 else 3.0)
		draw_line(Vector2(x, y + 6), Vector2(x, y + 6 + h), Color(UI.GOLD, 0.32 if i % 5 == 0 else 0.18), 1.0)
	# slot (recessed groove) and the measured part filled with formalin
	draw_rect(Rect2(Vector2(x0, y - 3), Vector2(x1 - x0, 6)), Color(0, 0, 0, 0.55))
	draw_rect(Rect2(Vector2(x0, y - 3), Vector2(x1 - x0, 6)), Color(UI.GOLD, 0.35), false, 1.0)
	if xk > x0 + 1.0:
		draw_rect(Rect2(Vector2(x0 + 1, y - 2), Vector2(xk - x0 - 1, 4)), Color(UI.FORMALIN, 0.55 + 0.25 * _hover))
	# end stops
	for x in [x0, x1]:
		draw_line(Vector2(x, y - 8), Vector2(x, y + 4), Color(UI.GOLD, 0.6), 1.4)
	# index needle: brass block with a hairline pointer
	if _hover > 0.0:
		draw_rect(Rect2(Vector2(xk - 12, y - 16), Vector2(24, 32)), Color(UI.GOLD, 0.08 * _hover))
	var block := Rect2(Vector2(xk - 6, y - 13), Vector2(12, 18))
	draw_rect(block, UI.MIDNIGHT)
	draw_rect(block, brass, false, 1.6)
	draw_line(Vector2(xk, y - 17), Vector2(xk, y + 15), UI.CRIMSON.lerp(Color(1, 0.5, 0.45), _hover * 0.4), 1.6)
	draw_circle(Vector2(xk, y - 7), 1.8, brass)
