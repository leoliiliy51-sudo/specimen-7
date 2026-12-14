@tool
extends DialogicLayoutLayer
## In-game quick menu: a slim row (Auto · Skip · Log · Journal · Save · Load · Settings)
## resting on the textbox panel's teal hairline, right-aligned.
##
## - follows the textbox: rises/fades in with it, folds away while choices
##   are on screen or the textbox hides
## - Auto/Skip show an active state (bright label, underline, pulsing pip);
##   Auto also draws the auto-advance countdown as a ring round its icon
## - buttons never take keyboard focus, so Space/Enter keep advancing text

const UI := preload("res://scenes/ui/common/amour_ui.gd")
const ITEMS := [
	["auto", "ui/menu/qm_auto"],
	["skip", "ui/menu/qm_skip"],
	["log", "ui/menu/qm_log"],
	["journal", "ui/menu/qm_journal"],
	["save", "ui/menu/qm_save"],
	["load", "ui/menu/qm_load"],
	["settings", "ui/menu/qm_settings"],
]
## Right end aligns with the textbox hairline; y sits just above it.
const RIGHT_X := 1920.0 - 196.0
const BAR_Y_FROM_BOTTOM := 300.0 - 72.0 + 46.0 + 36.0   ## sits just above the notebook page
const ITEM_H := 38.0

var _bar: Control
var _buttons := {}
var _text_shown := false
var _choices_open := false
var _shown := 0.0
var _tween: Tween


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	_build()
	var d: Node = DialogicUtil.autoload()
	d.Text.animation_textbox_show.connect(func() -> void:
		_text_shown = true
		_update_visibility())
	d.Text.animation_textbox_hide.connect(func() -> void:
		_text_shown = false
		_update_visibility())
	d.Text.about_to_show_text.connect(func(_i: Dictionary) -> void:
		if not _text_shown:
			_text_shown = true
			_update_visibility())
	d.Choices.question_shown.connect(func(_i: Dictionary) -> void:
		_choices_open = true
		_update_visibility())
	d.Choices.choice_selected.connect(func(_i: Dictionary) -> void:
		_choices_open = false
		_update_visibility())
	d.timeline_ended.connect(func() -> void:
		_text_shown = false
		_update_visibility())
	if has_node(^"/root/Locale"):
		Locale.locale_changed.connect(_on_locale_changed)
	_relabel()
	_bar.modulate.a = 0.0
	_bar.visible = false


func _build() -> void:
	var root := self as Node
	_bar = Control.new()
	_bar.name = "QuickBar"
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# bottom-anchored like the textbox band; x uses the same 1920-wide layout
	_bar.anchor_top = 1.0
	_bar.anchor_bottom = 1.0
	root.add_child(_bar)
	# faint dark glass strip so the labels stay legible over bright lab backgrounds
	_bar.draw.connect(func() -> void:
		var r := Rect2(Vector2(-18, -4), _bar.size + Vector2(30, 8))
		_bar.draw_rect(r, Color(0.02, 0.03, 0.04, 0.55))
		_bar.draw_line(r.position, Vector2(r.end.x, r.position.y), Color(0.62, 0.86, 0.93, 0.25), 1.0))
	for it in ITEMS:
		var b := QuickButton.new()
		b.id = it[0]
		b.key = it[1]
		b.pressed.connect(_on_pressed.bind(it[0]))
		_bar.add_child(b)
		_buttons[it[0]] = b


func _on_locale_changed(_code: String) -> void:
	_relabel()


func _relabel() -> void:
	var x := 0.0
	var widths := []
	for it in ITEMS:
		var b: QuickButton = _buttons[it[0]]
		b.relabel()
		widths.append(b.size.x)
	var total := 0.0
	for w in widths:
		total += w
	total += (ITEMS.size() - 1) * 14.0
	_bar.size = Vector2(total, ITEM_H)
	_bar.offset_left = RIGHT_X - total
	_bar.offset_right = RIGHT_X
	_bar.offset_top = -BAR_Y_FROM_BOTTOM
	_bar.offset_bottom = -BAR_Y_FROM_BOTTOM + ITEM_H
	for i in ITEMS.size():
		var b: QuickButton = _buttons[ITEMS[i][0]]
		b.position = Vector2(x, 0)
		x += b.size.x + 14.0
		b.separator = i < ITEMS.size() - 1


func _update_visibility() -> void:
	var want := _text_shown and not _choices_open
	var target := 1.0 if want else 0.0
	if is_equal_approx(_shown, target) and _bar.visible == want:
		return
	_shown = target
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel(true)
	if want:
		_bar.visible = true
		_tween.tween_property(_bar, "modulate:a", 1.0, 0.35).set_delay(0.15)
		_tween.tween_property(_bar, "position:y", _bar.position.y, 0.45).from(_bar.position.y + 14.0).set_delay(0.15).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	else:
		_tween.tween_property(_bar, "modulate:a", 0.0, 0.2)
		_tween.chain().tween_callback(func() -> void: _bar.visible = _shown > 0.5)


func _on_pressed(id: String) -> void:
	var d: Node = DialogicUtil.autoload()
	match id:
		"auto":
			var aa = d.Inputs.auto_advance
			var on: bool = not (aa.enabled_until_user_input or aa.enabled_forced)
			aa.enabled_until_user_input = on
			if on:
				d.Inputs.auto_skip.enabled = false
		"skip":
			d.Inputs.auto_skip.enabled = not d.Inputs.auto_skip.enabled
			if d.Inputs.auto_skip.enabled:
				d.Inputs.auto_advance.enabled_until_user_input = false
		"log":
			_open(&"backlog")
		"journal":
			_open(&"journal")
		"save":
			_open(&"save")
		"load":
			_open(&"load")
		"settings":
			_open(&"settings")


func _open(menu: StringName) -> void:
	var menus := get_node_or_null(^"/root/Menus")
	if menus:
		menus.open(menu)


func _process(_delta: float) -> void:
	if Engine.is_editor_hint() or _bar == null or not _bar.visible:
		return
	var d: Node = DialogicUtil.autoload()
	var aa = d.Inputs.auto_advance
	var auto_b: QuickButton = _buttons["auto"]
	auto_b.active = aa.enabled_until_user_input or aa.enabled_forced
	auto_b.progress = aa.get_progress() if auto_b.active and aa.is_advancing() else -1.0
	(_buttons["skip"] as QuickButton).active = d.Inputs.auto_skip.enabled


## One quick-menu entry: drawn icon + small label.
class QuickButton extends Button:
	const UIx := preload("res://scenes/ui/common/amour_ui.gd")
	var id := ""
	var key := ""
	var separator := false
	var active := false:
		set(v):
			if v != active:
				active = v
				queue_redraw()
				_restyle()
	var progress := -1.0:
		set(v):
			if not is_equal_approx(v, progress):
				progress = v
				queue_redraw()
	var _hot := 0.0
	var _label: Label
	var _t := 0.0

	func _init() -> void:
		UIx.flat_button(self)
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_filter = Control.MOUSE_FILTER_STOP
		_label = UIx.label("", UIx.body_font(), 21, UIx.IVORY_DIM)
		_label.position = Vector2(30, 4)
		add_child(_label)
		mouse_entered.connect(func() -> void: _restyle())
		mouse_exited.connect(func() -> void: _restyle())

	func relabel() -> void:
		var en := (UIx.code() in ["en", "pt"])
		UIx.set_font(_label, UIx.spaced(UIx.mono_font(), 1) if en else UIx.body_font(), 21 if en else 22)
		_label.text = tr(key).to_upper() if en else tr(key)
		_label.reset_size()
		size = Vector2(30 + _label.size.x + 4, 38)
		_label.position.y = (size.y - _label.size.y) / 2.0
		_restyle()

	func _restyle() -> void:
		if _label == null:
			return
		var hot := is_hovered()
		var col := UIx.GOLD_BRIGHT if hot else (UIx.IVORY if active else Color(UIx.IVORY_DIM, 0.82))
		_label.add_theme_color_override(&"font_color", col)
		queue_redraw()

	func _process(delta: float) -> void:
		_t += delta
		if active:
			queue_redraw()

	func _draw() -> void:
		var hot := is_hovered()
		var col := UIx.GOLD_BRIGHT if hot else (UIx.GOLD if active else Color(UIx.GOLD, 0.7))
		var c := Vector2(12, size.y / 2.0)
		match id:
			"auto":
				draw_colored_polygon(PackedVector2Array([c + Vector2(-4, -6), c + Vector2(6, 0), c + Vector2(-4, 6)]), col)
				if progress >= 0.0:
					draw_arc(c, 10.5, -PI / 2.0, -PI / 2.0 + TAU * progress, 32, Color(UIx.GOLD_BRIGHT, 0.9), 1.6, true)
				else:
					draw_arc(c, 10.5, 0, TAU, 32, Color(col, 0.35), 1.0, true)
			"skip":
				for dx in [-5.0, 2.0]:
					draw_colored_polygon(PackedVector2Array([c + Vector2(dx - 2, -6), c + Vector2(dx + 6, 0), c + Vector2(dx - 2, 6)]), col)
			"log":
				for dy in [-5.0, 0.0, 5.0]:
					draw_line(c + Vector2(-7, dy), c + Vector2(7 if dy < 5.0 else 3, dy), col, 1.6, true)
			"journal":
				draw_rect(Rect2(c + Vector2(-7, -8), Vector2(14, 16)), col, false, 1.4)
				draw_line(c + Vector2(-4, -8), c + Vector2(-4, 8), col, 1.4, true)
				for dy in [-3.0, 1.0]:
					draw_line(c + Vector2(-1, dy), c + Vector2(4, dy), col, 1.2, true)
			"save":
				draw_line(c + Vector2(0, -8), c + Vector2(0, 3), col, 1.6, true)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-4, 0), c + Vector2(4, 0), c + Vector2(0, 5)]), col)
				draw_polyline(PackedVector2Array([c + Vector2(-8, 3), c + Vector2(-8, 8), c + Vector2(8, 8), c + Vector2(8, 3)]), col, 1.4, true)
			"load":
				draw_line(c + Vector2(0, 4), c + Vector2(0, -6), col, 1.6, true)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-4, -3), c + Vector2(4, -3), c + Vector2(0, -8)]), col)
				draw_polyline(PackedVector2Array([c + Vector2(-8, 3), c + Vector2(-8, 8), c + Vector2(8, 8), c + Vector2(8, 3)]), col, 1.4, true)
			"settings":
				draw_arc(c, 6.0, 0, TAU, 20, col, 1.5, true)
				for k in 8:
					var dv := Vector2(0, -1).rotated(TAU * k / 8.0)
					draw_line(c + dv * 7.5, c + dv * 10.0, col, 1.8, true)
		if active:
			var y := size.y - 3.0
			draw_line(Vector2(30, y), Vector2(size.x - 4, y), Color(UIx.FORMALIN, 0.85), 1.4, true)
			var pulse := 0.5 + 0.5 * sin(_t * 5.0)
			draw_circle(Vector2(size.x + 2, 6), 2.5, Color(UIx.CRIMSON, 0.4 + 0.6 * pulse))
		if separator:
			draw_line(Vector2(size.x + 7, size.y / 2.0 - 6), Vector2(size.x + 7, size.y / 2.0 + 6), Color(UIx.GOLD, 0.35), 1.0)
