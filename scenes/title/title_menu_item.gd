extends Button
## One title-menu entry: localized label + small Latin kicker. Highlights on
## hover or keyboard focus with a brass measuring line that draws in from the left.

signal highlighted(item: Button)

const UI := preload("res://scenes/ui/common/amour_ui.gd")

var key := ""
var kicker := ""
var _main: Label
var _sub: Label
var _hl := 0.0:
	set(v):
		_hl = v
		_apply_highlight()
var _tween: Tween


func _init(tr_key := "", kicker_text := "") -> void:
	key = tr_key
	kicker = kicker_text


func _ready() -> void:
	UI.flat_button(self)
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	custom_minimum_size = Vector2(620, 66)
	text = ""
	_main = UI.label("", UI.body_font(), 40, UI.IVORY)
	_main.position = Vector2(0, 6)
	add_child(_main)
	_sub = UI.label(kicker, UI.spaced(UI.display_font(), 5), 17, UI.GOLD_DIM, false)
	add_child(_sub)
	mouse_entered.connect(func() -> void:
		if not disabled:
			grab_focus())
	focus_entered.connect(func() -> void:
		_animate(1.0)
		highlighted.emit(self))
	focus_exited.connect(_animate.bind(0.0))
	relabel()


func relabel() -> void:
	var title_size := 40 if UI.code() != "en" else 44
	UI.set_font(_main, UI.title_font() if UI.code() != "en" else UI.body_font(), title_size)
	_main.text = UI.keep(tr(key))
	_main.reset_size()
	_sub.add_theme_font_override(&"font", UI.spaced(UI.display_font(), 5))
	_sub.reset_size()
	# the Latin kicker would only echo the label in English
	_sub.visible = UI.code() != "en"
	_layout()
	_apply_highlight()


func _layout() -> void:
	if _main == null:
		return
	var h := custom_minimum_size.y
	_main.position.y = (h - _main.size.y) / 2.0 - 4.0
	_sub.position = Vector2(_main.position.x + _main.size.x + 24.0, (h - _sub.size.y) / 2.0 - 1.0)


func _animate(to: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "_hl", to, 0.32 if to > 0.0 else 0.22).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)


func _apply_highlight() -> void:
	if _main == null:
		return
	var dim := 0.38 if disabled else 1.0
	_main.position.x = 18.0 * _hl
	_main.add_theme_color_override(&"font_color", Color(UI.IVORY.lerp(UI.GOLD_BRIGHT, _hl), dim))
	_sub.position.x = _main.position.x + _main.size.x + 24.0
	_sub.add_theme_color_override(&"font_color", Color(UI.GOLD, (0.42 + 0.5 * _hl) * dim))
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout()


func set_enabled(on: bool) -> void:
	disabled = not on
	focus_mode = Control.FOCUS_ALL if on else Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if on else Control.CURSOR_ARROW
	_apply_highlight()


func _draw() -> void:
	if _hl <= 0.001:
		return
	var h := size.y
	# soft glow band behind the text
	var right := (_sub.position.x + _sub.size.x) if _sub.visible else (_main.position.x + _main.size.x)
	var glow_w := (right + 40.0) * _hl
	draw_rect(Rect2(Vector2(-30, 8), Vector2(glow_w + 30, h - 16)), Color(UI.GOLD, 0.07 * _hl))
	# underline drawing in from the left
	var y := h - 6.0
	var w := (right - _main.position.x) * _hl
	draw_line(Vector2(_main.position.x, y), Vector2(_main.position.x + w, y), Color(UI.GOLD, 0.85 * _hl), 1.5, true)
	# millimetre ticks along the line, and a red ink tick at its end
	var x := _main.position.x
	while x <= _main.position.x + w:
		draw_line(Vector2(x, y), Vector2(x, y - 4.0), Color(UI.GOLD, 0.5 * _hl), 1.0, true)
		x += 10.0
	var e := Vector2(_main.position.x + w + 10.0, y - 6.0)
	draw_polyline(PackedVector2Array([e + Vector2(-5, 0), e + Vector2(-1, 5), e + Vector2(7, -8)]), Color(UI.CRIMSON, _hl), 2.2, true)
