extends Control
## Shared shell for the full-screen menus (settings, plates, collection):
## blurred backdrop, slate laboratory panel with brass instrument frame, header (kicker / title / subtitle),
## footer with close hint and buttons, open/close motion, live relabel on
## language change. Follows the Menus contract (see autoload/menus.gd).
##
## Subclasses override `_build_content(area: Control)`, `_relabel_content()`
## and may call `track(label, key, font_kind, size)` for auto-relabelled text
## and `stagger(node)` to have a control cascade in on open.

signal close_requested

const UI := preload("res://scenes/ui/common/amour_ui.gd")
const BACKDROP_SHADER := preload("res://shaders/menu_backdrop.gdshader")
const STAGE := Vector2(1920, 1080)

var panel_size := Vector2(1280, 800)
var kicker_text := ""
var title_key := ""
var sub_key := ""

var _stage: Control
var _backdrop: ColorRect
var _backdrop_mat: ShaderMaterial
var _panel: Control
var _content: Control
var _kicker: Label
var _title: Label
var _sub: Label
var _hint: Label
var _footer_buttons: HBoxContainer
var _rule_t := 0.0
var _tracked: Array = []   # [label, key, kind, size]
var _staggered: Array[Control] = []
var _closing := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_base()
	_build_content(_content)
	_relabel()
	if has_node(^"/root/Locale"):
		Locale.locale_changed.connect(_on_locale_changed)
	resized.connect(_fit)
	_fit()


## Menus contract
func open_menu(_args: Dictionary) -> void:
	_play_open()


## Menus contract (awaited before the node is freed)
func close_menu() -> void:
	_closing = true
	var t := create_tween().set_parallel(true)
	t.tween_property(_panel, "modulate:a", 0.0, 0.22).set_trans(Tween.TRANS_SINE)
	t.tween_property(_panel, "scale", Vector2(0.982, 0.982), 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_property(_panel, "position:y", _panel_rest().y + 14.0, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_method(_set_backdrop, 1.0, 0.0, 0.3).set_delay(0.04)
	await t.finished


#region building

func _build_base() -> void:
	_backdrop = ColorRect.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop_mat = ShaderMaterial.new()
	_backdrop_mat.shader = BACKDROP_SHADER
	_backdrop_mat.set_shader_parameter("amount", 0.0)
	_backdrop.material = _backdrop_mat
	add_child(_backdrop)

	_stage = Control.new()
	_stage.size = STAGE
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)

	_panel = Control.new()
	_panel.name = "Panel"
	_panel.size = panel_size
	_panel.position = _panel_rest()
	_panel.pivot_offset = panel_size / 2.0
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.draw.connect(_draw_panel)
	_stage.add_child(_panel)

	_kicker = UI.label(kicker_text, UI.spaced(UI.display_font(), 7), 20, UI.GOLD, false)
	_kicker.position = Vector2(64, 40)
	_panel.add_child(_kicker)
	_title = UI.label("", UI.title_font(), 50, UI.IVORY)
	_title.position = Vector2(60, 66)
	_panel.add_child(_title)
	_sub = UI.label("", UI.body_font(), 24, Color(UI.MUTED, 0.95), false)
	_panel.add_child(_sub)

	_content = Control.new()
	_content.name = "Content"
	_content.position = Vector2(60, 186)
	_content.size = Vector2(panel_size.x - 120, panel_size.y - 186 - 110)
	_content.mouse_filter = Control.MOUSE_FILTER_PASS
	_panel.add_child(_content)

	_hint = UI.label("", UI.body_font(), 20, Color(UI.MUTED, 0.8), false)
	_hint.position = Vector2(64, panel_size.y - 70)
	_panel.add_child(_hint)

	_footer_buttons = HBoxContainer.new()
	_footer_buttons.add_theme_constant_override(&"separation", 18)
	_footer_buttons.alignment = BoxContainer.ALIGNMENT_END
	_footer_buttons.size = Vector2(700, 56)
	_footer_buttons.position = Vector2(panel_size.x - 60 - 700, panel_size.y - 84)
	_panel.add_child(_footer_buttons)
	add_footer_button("ui/menu/close", func() -> void: close_requested.emit(), true)


## Text button for the footer (Close, Restore Defaults, ...).
func add_footer_button(key: String, cb: Callable, primary := false) -> Button:
	var b := Button.new()
	var pad := StyleBoxEmpty.new()
	pad.content_margin_left = 30
	pad.content_margin_right = 30
	for s in [&"normal", &"hover", &"pressed", &"focus", &"disabled", &"hover_pressed"]:
		b.add_theme_stylebox_override(s, pad)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size = Vector2(150, 52)
	b.add_theme_color_override(&"font_color", UI.IVORY if primary else UI.IVORY_DIM)
	b.add_theme_color_override(&"font_hover_color", UI.GOLD_BRIGHT)
	b.add_theme_color_override(&"font_focus_color", UI.GOLD_BRIGHT)
	b.add_theme_color_override(&"font_pressed_color", UI.GOLD_BRIGHT)
	b.pressed.connect(cb)
	b.draw.connect(func() -> void:
		var hot := b.is_hovered() or b.has_focus()
		var r := Rect2(Vector2(2, 6), b.size - Vector2(4, 12))
		if hot:
			b.draw_rect(r, Color(UI.GOLD, 0.12))
		b.draw_rect(r, Color(UI.GOLD, 0.9 if hot else (0.55 if primary else 0.3)), false, 1.2)
		# brass rivets at the ends of the plate
		for x in [r.position.x + 8.0, r.end.x - 8.0]:
			b.draw_circle(Vector2(x, r.get_center().y), 2.0, Color(UI.GOLD, 0.8 if hot else 0.4)))
	b.mouse_entered.connect(b.queue_redraw)
	b.mouse_exited.connect(b.queue_redraw)
	b.focus_entered.connect(b.queue_redraw)
	b.focus_exited.connect(b.queue_redraw)
	_footer_buttons.add_child(b)
	track(b, key, "body", 28)
	return b


func track(node: Control, key: String, kind := "body", size_px := 30, keep_words := true) -> void:
	_tracked.append([node, key, kind, size_px, keep_words])


func stagger(node: Control) -> void:
	_staggered.append(node)


func _build_content(_area: Control) -> void:
	pass


func _relabel_content() -> void:
	pass

#endregion


func _on_locale_changed(_code: String) -> void:
	_relabel()


func _relabel() -> void:
	_title.text = tr(title_key)
	UI.set_font(_title, UI.title_font(), 50 if UI.code() != "en" else 56)
	_title.reset_size()
	_sub.text = tr(sub_key)
	UI.set_font(_sub, UI.body_font(), 24 if UI.code() != "en" else 27)
	_sub.reset_size()
	_sub.position = Vector2(_title.position.x + _title.size.x + 30.0, _title.position.y + _title.size.y - _sub.size.y - 8.0)
	_hint.text = tr("ui/menu/close_hint")
	UI.set_font(_hint, UI.body_font(), 20 if UI.code() != "en" else 23)
	for entry in _tracked:
		var node: Control = entry[0]
		if not is_instance_valid(node):
			continue
		var font: Font = UI.body_font()
		match entry[2]:
			"title": font = UI.title_font()
			"display": font = UI.display_font()
		var size_px: int = entry[3]
		if UI.code() == "en" and entry[2] == "body":
			size_px = int(round(size_px * 1.12))
		UI.set_font(node, font, size_px)
		var text: String = tr(entry[1])
		if entry[4]:
			text = UI.keep(text)
		node.set(&"text", text)
	_relabel_content()
	_panel.queue_redraw()


func _fit() -> void:
	var s := minf(size.x / STAGE.x, size.y / STAGE.y)
	if s <= 0.0:
		s = 1.0
	_stage.scale = Vector2(s, s)
	_stage.position = (size - STAGE * s) / 2.0


func _panel_rest() -> Vector2:
	return (STAGE - panel_size) / 2.0


func _set_backdrop(v: float) -> void:
	_backdrop_mat.set_shader_parameter("amount", v)


func _set_rule(t: float) -> void:
	_rule_t = t
	_panel.queue_redraw()


func _play_open() -> void:
	_panel.modulate.a = 0.0
	_panel.scale = Vector2(0.965, 0.965)
	_panel.position = _panel_rest() + Vector2(0, 26)
	_rule_t = 0.0
	for n in _staggered:
		n.modulate.a = 0.0
	var t := create_tween().set_parallel(true)
	t.tween_method(_set_backdrop, 0.0, 1.0, 0.35).set_trans(Tween.TRANS_SINE)
	t.tween_property(_panel, "modulate:a", 1.0, 0.3).set_delay(0.05)
	t.tween_property(_panel, "scale", Vector2.ONE, 0.55).set_delay(0.05).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	t.tween_property(_panel, "position", _panel_rest(), 0.55).set_delay(0.05).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	t.tween_method(_set_rule, 0.0, 1.0, 0.7).set_delay(0.18).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	for i in _staggered.size():
		var n := _staggered[i]
		var d := 0.18 + i * 0.045
		t.tween_property(n, "modulate:a", 1.0, 0.35).set_delay(d)
		t.tween_property(n, "position:x", n.position.x, 0.5).from(n.position.x + 26.0).set_delay(d).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)


func _draw_panel() -> void:
	var r := Rect2(Vector2.ZERO, panel_size)
	var top := Color(0.085, 0.105, 0.105, 0.97)
	var bot := Color(0.03, 0.04, 0.042, 0.98)
	_panel.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, 0), r.end, Vector2(0, r.end.y)]),
		PackedColorArray([top, top, bot, bot]))
	# faint graph-paper grid inside, like a dissection board
	UI.grid(_panel, r.grow(-14.0), 24.0, Color(UI.FORMALIN, 0.035))
	UI.frame(_panel, r, Color(UI.GOLD, 0.9), 22.0)
	# header and footer rules
	UI.rule(_panel, Vector2(panel_size.x / 2.0, 150), (panel_size.x - 120) / 2.0, Color(UI.GOLD, 0.7), _rule_t)
	var fy := panel_size.y - 100
	_panel.draw_line(Vector2(60, fy), Vector2(60 + (panel_size.x - 120) * _rule_t, fy), Color(UI.GOLD, 0.25), 1.0, true)
	# a flask emblem in a ring of graduation marks, top-right
	var c := Vector2(panel_size.x - 110, 92)
	_panel.draw_arc(c, 40.0, -PI / 2.0, -PI / 2.0 + TAU * _rule_t, 48, Color(UI.GOLD, 0.35), 1.2, true)
	for i in 24:
		var d := Vector2(0, -1).rotated(TAU * i / 24.0)
		_panel.draw_line(c + d * (33.0 if i % 6 == 0 else 36.0), c + d * 40.0, Color(UI.GOLD, 0.35 * _rule_t), 1.0, true)
	UI.flask_icon(_panel, c + Vector2(0, -3), 20.0, Color(UI.GOLD, 0.7 * _rule_t), 1.6, _rule_t)
