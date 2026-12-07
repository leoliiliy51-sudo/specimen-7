extends Control
## Terminal toggle: an OFF | ON switch whose block slides over and lights teal.
## Click, Space/Enter when focused.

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
	var h := 30.0
	var w := 96.0
	var r := Rect2(Vector2(4, (size.y - h) / 2.0), Vector2(w, h))
	var line := UI.GOLD.lerp(UI.GOLD_BRIGHT, _hover * 0.6)
	draw_rect(r, Color(0.015, 0.025, 0.032, 0.85))
	draw_rect(r, Color(line, 0.35 + 0.35 * e), false, 1.0)
	# sliding block: left = OFF, right = ON (teal)
	var half := Rect2(r.position + Vector2(3, 3), Vector2(w / 2.0 - 3, h - 6))
	half.position.x += (w / 2.0 - 3) * e
	draw_rect(half, Color(UI.MUTED, 0.35).lerp(Color(UI.FORMALIN, 0.85), e))
	var f := UI.mono_font()
	var off_col := Color(UI.IVORY, 0.85 * (1.0 - e) + 0.25 * e)
	var on_col := Color(UI.IVORY if e > 0.5 else UI.MUTED, 0.9 if e > 0.5 else 0.5)
	draw_string(f, Vector2(r.position.x + 10, r.get_center().y + 6), "OFF", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, off_col if e < 0.5 else Color(UI.MUTED, 0.5))
	draw_string(f, Vector2(r.position.x + w / 2.0 + 14, r.get_center().y + 6), "ON", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, on_col if e > 0.5 else Color(UI.MUTED, 0.5))
	if _hover > 0.0:
		draw_rect(r.grow(3), Color(UI.FORMALIN, 0.25 * _hover), false, 1.0)
