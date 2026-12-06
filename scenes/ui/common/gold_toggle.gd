extends Control
## Laboratory toggle: a brass knife switch on a slate plate — the lever
## swings from OFF to ON and a red ink tick appears. Click, Space/Enter when focused.

signal toggled(on: bool)

const UI := preload("res://scenes/ui/common/amour_ui.gd")

var on := false:
	set(v):
		if v == on:
			return
		on = v
		if not _silent:
			toggled.emit(on)
		queue_redraw()

var _silent := false
var _t := 0.0
var _hover := 0.0


func _init(initial := false) -> void:
	_silent = true
	on = initial
	_silent = false
	_t = 1.0 if initial else 0.0
	custom_minimum_size = Vector2(104, 44)
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func set_on_no_signal(v: bool) -> void:
	_silent = true
	on = v
	_silent = false


func _process(delta: float) -> void:
	var target := 1.0 if on else 0.0
	var hov := 1.0 if (has_focus() or get_global_rect().has_point(get_global_mouse_position())) else 0.0
	if absf(_t - target) > 0.001 or absf(_hover - hov) > 0.001:
		_t = move_toward(_t, target, delta * 5.0)
		_hover = move_toward(_hover, hov, delta * 6.0)
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		grab_focus()
		on = not on
		accept_event()
	elif event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"ui_select"):
		on = not on
		accept_event()


func _draw() -> void:
	var e := ease(_t, -2.2)
	var h := 28.0
	var w := 84.0
	var r := Rect2(Vector2(4, (size.y - h) / 2.0), Vector2(w, h))
	var cy := r.get_center().y
	var brass := UI.GOLD.lerp(UI.GOLD_BRIGHT, _hover * 0.6)
	# base plate with rivets
	draw_rect(r, Color(0, 0, 0, 0.45))
	draw_rect(r, Color(brass, 0.45 + 0.35 * e), false, 1.2)
	draw_circle(r.position + Vector2(6, 6), 1.6, Color(brass, 0.6))
	draw_circle(Vector2(r.end.x - 6, r.end.y - 6), 1.6, Color(brass, 0.6))
	# contact: a formalin lamp that lights when on
	var lamp := Vector2(r.end.x - 16, cy)
	draw_circle(lamp, 6.0, Color(UI.FORMALIN, 0.12 + 0.7 * e))
	draw_arc(lamp, 6.0, 0.0, TAU, 20, Color(brass, 0.7), 1.2, true)
	if e > 0.0:
		draw_circle(lamp, 12.0, Color(UI.FORMALIN, 0.12 * e))
	# lever pivots at the left and swings up toward the contact
	var pivot := Vector2(r.position.x + 14, cy)
	var ang := lerpf(-0.95, 0.0, e)
	var tip := pivot + Vector2(cos(ang), sin(ang)) * (w - 38.0)
	if _hover > 0.0:
		draw_line(pivot, tip, Color(UI.GOLD, 0.15 * _hover), 7.0, true)
	draw_line(pivot, tip, brass, 2.6, true)
	draw_circle(tip, 3.2, brass)
	draw_circle(pivot, 4.5, UI.MIDNIGHT)
	draw_arc(pivot, 4.5, 0.0, TAU, 20, brass, 1.5, true)
