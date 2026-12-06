extends Control
## Hotel-gold toggle: a slim pill whose diamond slides across and fills with
## light when on. Click, Space/Enter when focused.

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
	var h := 26.0
	var w := 84.0
	var r := Rect2(Vector2(4, (size.y - h) / 2.0), Vector2(w, h))
	var cy := r.get_center().y
	var fill := Color(UI.GOLD, 0.08 + 0.3 * e)
	var pts := UI.chamfer_points(r, h / 2.0)
	pts.remove_at(pts.size() - 1)
	draw_colored_polygon(pts, fill)
	draw_polyline(UI.chamfer_points(r, h / 2.0), Color(UI.GOLD.lerp(UI.GOLD_BRIGHT, _hover * 0.6), 0.55 + 0.35 * e), 1.5, true)
	var kx := lerpf(r.position.x + h / 2.0, r.end.x - h / 2.0, e)
	if _hover > 0.0:
		draw_circle(Vector2(kx, cy), 18.0, Color(UI.GOLD, 0.1 * _hover))
	UI.diamond(self, Vector2(kx, cy), 10.0, UI.MIDNIGHT.lerp(UI.GOLD_BRIGHT, e))
	UI.diamond(self, Vector2(kx, cy), 10.0, UI.GOLD_BRIGHT, false, 1.5)
