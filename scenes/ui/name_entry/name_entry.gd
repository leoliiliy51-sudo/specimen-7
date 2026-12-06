class_name NameEntry
extends Control
## The heroine's name, written on the staff register on her first night.
## Created by ScreenFX.ask_name(); `run()` resolves to the confirmed name.
##
## Empty input falls back to the localized default (ui/name_default).
## In automated runs (auto-advance forced) it confirms the default at once.

signal confirmed(name: String)

const MAX_LEN := 12
const GOLD := Color(1.0, 0.86, 0.55)
const IVORY := Color(0.96, 0.93, 0.88)
const INK_BG := Color(0.03, 0.02, 0.06, 0.82)

var _edit: LineEdit
var _done := false


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	var font: Font = null
	var locale := get_node_or_null(^"/root/Locale")
	if locale:
		font = locale.body_font
	var dim := ColorRect.new()
	dim.color = INK_BG
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(760, 0)
	box.position = Vector2(-380, -150)
	box.add_theme_constant_override(&"separation", 26)
	add_child(box)

	var prompt := _label(tr("ui/name_prompt"), 38, GOLD, font)
	box.add_child(prompt)

	_edit = LineEdit.new()
	_edit.max_length = MAX_LEN
	_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_edit.placeholder_text = tr("ui/name_default")
	_edit.text = tr("ui/name_default")
	_edit.custom_minimum_size = Vector2(760, 84)
	_edit.add_theme_font_size_override(&"font_size", 44)
	# the field is a line on a catalogue card in the researchers' register
	_edit.add_theme_color_override(&"font_color", Color(0.13, 0.12, 0.11))
	_edit.add_theme_color_override(&"font_placeholder_color", Color(0.13, 0.12, 0.11, 0.35))
	_edit.add_theme_color_override(&"caret_color", Color(0.70, 0.17, 0.15))
	_edit.add_theme_color_override(&"selection_color", Color(0.70, 0.17, 0.15, 0.25))
	_edit.add_theme_color_override(&"font_selected_color", Color(0.13, 0.12, 0.11))
	if font:
		_edit.add_theme_font_override(&"font", font)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.90, 0.87, 0.78, 0.97)
	sb.border_color = Color(0.70, 0.17, 0.15, 0.8)
	sb.set_border_width_all(0)
	sb.border_width_bottom = 2
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	_edit.add_theme_stylebox_override(&"normal", sb)
	_edit.add_theme_stylebox_override(&"focus", sb)
	_edit.text_submitted.connect(func(_t: String) -> void: _confirm())
	box.add_child(_edit)

	var hint := _label(tr("ui/name_hint"), 24, Color(IVORY, 0.6), font)
	box.add_child(hint)

	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.35)


func _label(text: String, size: int, col: Color, font: Font) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", col)
	if font:
		l.add_theme_font_override(&"font", font)
	return l


## Shows the register and waits for a name. `auto` confirms the default at once.
func run(auto := false) -> String:
	if auto:
		_confirm()
	else:
		await get_tree().process_frame
		_edit.grab_focus()
		_edit.select_all()
	var result: String = await confirmed
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.3)
	t.tween_callback(queue_free)
	return result


func _confirm() -> void:
	if _done:
		return
	_done = true
	var n := _edit.text.strip_edges()
	if n.is_empty():
		n = tr("ui/name_default")
	# emit next frame so `run()` is already awaiting
	(func() -> void: confirmed.emit(n)).call_deferred()
