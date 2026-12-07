extends "res://scenes/ui/menus/amour_menu_base.gd"
## The researcher's private journal, reread from the quick menu: the pages the
## player has written so far in this playthrough (Dialogic variables journal.*).

const PAGE := preload("res://scenes/ui/journal/journal_page.gd")

var _days: Array = []
var _index := 0
var _holder: Control
var _empty: Label
var _prev: Button
var _next: Button


func _init() -> void:
	panel_size = Vector2(1100, 1030)
	kicker_text = "PRIVATE JOURNAL"
	title_key = "ui/journal/title"
	sub_key = "ui/journal/sub"


func _build_content(area: Control) -> void:
	if has_node(^"/root/Journal"):
		_days = Journal.written_days()
	_holder = Control.new()
	_holder.size = area.size
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.add_child(_holder)
	_empty = UI.label("", UI.body_font(), 28, UI.IVORY_DIM, false)
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty.size = Vector2(area.size.x, 40)
	_empty.position = Vector2(0, area.size.y / 2.0 - 20)
	area.add_child(_empty)
	_prev = _arrow("◀", area, Vector2(0, area.size.y / 2.0 - 32))
	_prev.pressed.connect(func() -> void: _turn(-1))
	_next = _arrow("▶", area, Vector2(area.size.x - 64, area.size.y / 2.0 - 32))
	_next.pressed.connect(func() -> void: _turn(1))
	_index = maxi(0, _days.size() - 1)
	_show()


func _arrow(t: String, area: Control, pos: Vector2) -> Button:
	var b := Button.new()
	UI.flat_button(b)
	b.text = t
	b.custom_minimum_size = Vector2(64, 64)
	b.position = pos
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_color_override(&"font_color", UI.GOLD)
	b.add_theme_color_override(&"font_hover_color", UI.GOLD_BRIGHT)
	area.add_child(b)
	return b


func _turn(step: int) -> void:
	_index = clampi(_index + step, 0, maxi(0, _days.size() - 1))
	_show()


func _show() -> void:
	for c in _holder.get_children():
		c.queue_free()
	_prev.visible = _days.size() > 1 and _index > 0
	_next.visible = _days.size() > 1 and _index < _days.size() - 1
	_empty.visible = _days.is_empty()
	if _days.is_empty():
		return
	var day: int = _days[_index]
	var page: Control = PAGE.new()
	page.day = day
	page.entries = Journal.entries(day)
	page.position = (_holder.size - page.size) / 2.0
	_holder.add_child(page)


func _relabel_content() -> void:
	_empty.text = tr("ui/journal/empty")
	UI.set_font(_empty, UI.body_font(), 28)
