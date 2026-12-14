extends "res://scenes/ui/menus/amour_menu_base.gd"
## 프런트 데스크 — settings. Four sections (text / sound / display / language),
## every control writes through Settings.set_value immediately; the file is
## saved when the desk closes.
##
## Motion: rows cascade in; the tab marker (a lens over a ruled line) glides
## between tabs; switching sections slides the old page out and the new in;
## the text preview types itself at the chosen speed, then a clock arc counts
## down the auto-advance wait; moving the effects slider previews a glitch.

const GoldSlider := preload("res://scenes/ui/common/gold_slider.gd")
const GoldToggle := preload("res://scenes/ui/common/gold_toggle.gd")

const TABS := [
	["text", "ui/menu/fd_tab_text"],
	["sound", "ui/menu/fd_tab_sound"],
	["screen", "ui/menu/fd_tab_screen"],
	["lang", "ui/menu/fd_tab_lang"],
]
const LABEL_W := 380.0
const CONTROL_X := 400.0
const VALUE_X := 750.0
const ROW_H := 92.0
const BASE_LETTER_DELAY := 0.045

var _tab_buttons: Array[Button] = []
var _pages := {}
var _current := ""
var _marker: Control
var _marker_y := 0.0
var _controls := {}       # settings key -> slider/toggle
var _value_labels := {}   # settings key -> Label
var _lang_cards: Array[Control] = []

# text preview state
var _preview_label: Label
var _preview_arc: Control
var _preview_state := 0   # 0 typing, 1 waiting, 2 pause
var _preview_chars := 0.0
var _preview_wait := 0.0
var _effects_debounce := -1.0


func _init() -> void:
	panel_size = Vector2(1300, 820)
	kicker_text = "SYSTEM CONFIG"
	title_key = "ui/menu/fd_title"
	sub_key = "ui/menu/fd_sub"


func _build_content(area: Control) -> void:
	add_footer_button("ui/menu/fd_reset", _on_reset)
	_footer_buttons.move_child(_footer_buttons.get_child(-1), 0)

	# tab column
	var tabs := Control.new()
	tabs.size = Vector2(270, area.size.y)
	tabs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.add_child(tabs)
	_marker = Control.new()
	_marker.size = Vector2(250, 60)
	_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marker.draw.connect(_draw_marker)
	tabs.add_child(_marker)
	for i in TABS.size():
		var b := Button.new()
		UI.flat_button(b)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.position = Vector2(0, i * 74.0)
		b.size = Vector2(250, 60)
		b.add_theme_constant_override(&"h_separation", 0)
		b.add_theme_color_override(&"font_color", UI.MUTED)
		b.add_theme_color_override(&"font_hover_color", UI.IVORY)
		b.add_theme_color_override(&"font_focus_color", UI.IVORY)
		b.add_theme_color_override(&"font_pressed_color", UI.GOLD_BRIGHT)
		var sb := StyleBoxEmpty.new()
		sb.content_margin_left = 34
		for s in [&"normal", &"hover", &"pressed", &"focus", &"hover_pressed"]:
			b.add_theme_stylebox_override(s, sb)
		b.pressed.connect(_select_tab.bind(TABS[i][0]))
		b.focus_entered.connect(_select_tab.bind(TABS[i][0]))
		tabs.add_child(b)
		_tab_buttons.append(b)
		track(b, TABS[i][1], "title", 32)
		stagger(b)
	# vertical gold divider between tabs and pages
	var divider := Control.new()
	divider.position = Vector2(300, 0)
	divider.size = Vector2(2, area.size.y)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	divider.draw.connect(func() -> void:
		divider.draw_line(Vector2.ZERO, Vector2(0, divider.size.y - 20), Color(UI.GOLD, 0.22), 1.0, true)
		for y in range(0, int(divider.size.y - 20), 24):
			divider.draw_line(Vector2(0, y), Vector2(6 if (y / 24) % 5 == 0 else 3, y), Color(UI.GOLD, 0.3), 1.0))
	area.add_child(divider)

	var page_rect := Rect2(Vector2(340, 0), Vector2(area.size.x - 340, area.size.y))
	_pages["text"] = _build_text_page(page_rect)
	_pages["sound"] = _build_sound_page(page_rect)
	_pages["screen"] = _build_screen_page(page_rect)
	_pages["lang"] = _build_lang_page(page_rect)
	for id in _pages:
		area.add_child(_pages[id])
		_pages[id].visible = false
	_current = "text"
	_pages["text"].visible = true
	for row in _pages["text"].get_children():
		stagger(row)
	_sync_from_settings()


func open_menu(args: Dictionary) -> void:
	super(args)
	_marker_y = 0.0
	_marker.position.y = 0.0
	_tab_buttons[0].add_theme_color_override(&"font_color", UI.IVORY)
	await get_tree().process_frame
	if is_instance_valid(_tab_buttons[0]):
		_tab_buttons[0].grab_focus()


func close_menu() -> void:
	if has_node(^"/root/Settings"):
		Settings.save_settings()
	await super()


#region pages

func _new_page(r: Rect2) -> Control:
	var p := Control.new()
	p.position = r.position
	p.size = r.size
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	return p


func _row(page: Control, y: float, label_key: String, control: Control, key: StringName, hint_key := "") -> Control:
	var row := Control.new()
	row.position = Vector2(0, y)
	row.size = Vector2(page.size.x, ROW_H)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	page.add_child(row)
	var l := UI.label("", UI.body_font(), 31, UI.IVORY)
	l.position = Vector2(0, 18 if hint_key == "" else 6)
	l.size = Vector2(LABEL_W, 44)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(l)
	track(l, label_key, "body", 31)
	if hint_key != "":
		var h := UI.label("", UI.body_font(), 21, Color(UI.MUTED, 0.95), false)
		h.position = Vector2(0, 52)
		h.size = Vector2(LABEL_W, 30)
		h.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_child(h)
		track(h, hint_key, "body", 21)
	control.position = Vector2(CONTROL_X, (ROW_H - control.custom_minimum_size.y) / 2.0)
	control.size = control.custom_minimum_size
	row.add_child(control)
	var v := UI.label("", UI.display_font(), 28, UI.GOLD, false)
	v.position = Vector2(VALUE_X, 22)
	v.size = Vector2(page.size.x - VALUE_X, 44)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(v)
	_controls[key] = control
	_value_labels[key] = v
	# subtle separator under each row
	row.draw.connect(func() -> void:
		row.draw_line(Vector2(0, ROW_H - 2), Vector2(row.size.x, ROW_H - 2), Color(UI.GOLD, 0.1), 1.0))
	return row


func _slider(lo: float, hi: float, step: float, key: StringName) -> Control:
	var s := GoldSlider.new(lo, hi, step, float(Settings.get_value(key)))
	s.custom_minimum_size = Vector2(330, 44)
	s.value_changed.connect(_on_slider.bind(key))
	return s


func _toggle(key: StringName) -> Control:
	var t := GoldToggle.new(bool(Settings.get_value(key)))
	t.toggled.connect(_on_toggle.bind(key))
	return t


func _build_text_page(r: Rect2) -> Control:
	var p := _new_page(r)
	_row(p, 0, "ui/menu/fd_text_speed", _slider(0.25, 3.0, 0.05, &"text_speed"), &"text_speed")
	_row(p, ROW_H, "ui/menu/fd_auto_delay", _slider(0.3, 4.0, 0.1, &"auto_delay"), &"auto_delay")
	_row(p, ROW_H * 2, "ui/menu/fd_skip_unread", _toggle(&"skip_unread"), &"skip_unread")
	# live preview box
	var box := Control.new()
	box.position = Vector2(0, ROW_H * 3 + 26)
	box.size = Vector2(p.size.x, 176)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(box)
	box.draw.connect(func() -> void:
		var rr := Rect2(Vector2.ZERO, box.size)
		UI.frame(box, rr, Color(UI.GOLD, 0.45), 12.0, Color(0.02, 0.012, 0.05, 0.55)))
	var cap := UI.label("", UI.spaced(UI.display_font(), 5), 16, Color(UI.GOLD, 0.7), false)
	cap.position = Vector2(26, 14)
	cap.text = "PREVIEW"
	box.add_child(cap)
	_preview_label = UI.label("", UI.body_font(), 30, UI.IVORY)
	_preview_label.position = Vector2(26, 44)
	_preview_label.size = Vector2(box.size.x - 120, 120)
	_preview_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preview_label.add_theme_constant_override(&"line_spacing", 6)
	box.add_child(_preview_label)
	track(_preview_label, "ui/menu/fd_preview_line", "body", 29)
	_preview_arc = Control.new()
	_preview_arc.position = Vector2(box.size.x - 74, box.size.y - 74)
	_preview_arc.size = Vector2(52, 52)
	_preview_arc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview_arc.draw.connect(_draw_preview_arc)
	box.add_child(_preview_arc)
	return p


func _build_sound_page(r: Rect2) -> Control:
	var p := _new_page(r)
	var rows := [["ui/menu/fd_master", &"master_volume"], ["ui/menu/fd_bgm", &"bgm_volume"], ["ui/menu/fd_sfx", &"sfx_volume"], ["ui/menu/fd_voice", &"voice_volume"]]
	for i in rows.size():
		_row(p, ROW_H * i, rows[i][0], _slider(0.0, 1.0, 0.01, rows[i][1]), rows[i][1])
	return p


func _build_screen_page(r: Rect2) -> Control:
	var p := _new_page(r)
	_row(p, 0, "ui/menu/fd_fullscreen", _toggle(&"fullscreen"), &"fullscreen")
	_row(p, ROW_H, "ui/menu/fd_effects", _slider(0.0, 1.0, 0.05, &"screen_effects"), &"screen_effects", "ui/menu/fd_effects_hint")
	return p


func _build_lang_page(r: Rect2) -> Control:
	var p := _new_page(r)
	var head := Control.new()
	head.size = Vector2(p.size.x, ROW_H)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(head)
	var l := UI.label("", UI.body_font(), 31, UI.IVORY)
	l.position = Vector2(0, 6)
	head.add_child(l)
	track(l, "ui/menu/fd_language", "body", 31)
	var h := UI.label("", UI.body_font(), 21, Color(UI.MUTED, 0.95), false)
	h.position = Vector2(0, 52)
	head.add_child(h)
	track(h, "ui/menu/fd_language_hint", "body", 21)
	var card_w := 250.0
	var gap := (p.size.x - card_w * 3) / 2.0
	for i in UI.LANGS.size():
		var lang: Array = UI.LANGS[i]
		var card := Button.new()
		UI.flat_button(card)
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.position = Vector2(i * (card_w + gap), ROW_H + 30)
		card.size = Vector2(card_w, 190)
		card.pivot_offset = card.size / 2.0
		card.set_meta(&"code", lang[0])
		card.pressed.connect(_set_language.bind(lang[0]))
		var native := UI.label(lang[1], UI.title_font(), 44, UI.IVORY)
		native.size = Vector2(card_w, 70)
		native.position = Vector2(0, 46)
		native.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(native)
		var latin := UI.label(lang[2], UI.spaced(UI.display_font(), 6), 18, Color(UI.GOLD, 0.8), false)
		latin.size = Vector2(card_w, 30)
		latin.position = Vector2(0, 122)
		latin.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(latin)
		card.draw.connect(_draw_lang_card.bind(card))
		for sig in [card.mouse_entered, card.mouse_exited, card.focus_entered, card.focus_exited]:
			sig.connect(card.queue_redraw)
		p.add_child(card)
		_lang_cards.append(card)
	return p

#endregion


#region behaviour

func _select_tab(id: String) -> void:
	var idx := -1
	for i in TABS.size():
		if TABS[i][0] == id:
			idx = i
	for i in _tab_buttons.size():
		_tab_buttons[i].add_theme_color_override(&"font_color", UI.IVORY if i == idx else UI.MUTED)
	var mt := create_tween()
	mt.tween_method(_set_marker_y, _marker_y, idx * 74.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if id == _current:
		return
	var old: Control = _pages[_current]
	var new: Control = _pages[id]
	_current = id
	var t := create_tween().set_parallel(true)
	t.tween_property(old, "modulate:a", 0.0, 0.14)
	t.tween_property(old, "position:x", 340.0 - 18.0, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(func() -> void:
		old.visible = false
		old.position.x = 340.0)
	new.visible = true
	new.modulate.a = 1.0
	new.position.x = 340.0
	var rows := new.get_children()
	for i in rows.size():
		var row: Control = rows[i]
		row.modulate.a = 0.0
		var rt := create_tween().set_parallel(true)
		rt.tween_property(row, "modulate:a", 1.0, 0.28).set_delay(0.12 + i * 0.05)
		rt.tween_property(row, "position:x", row.position.x, 0.42).from(row.position.x + 24.0).set_delay(0.12 + i * 0.05).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	if id == "text":
		_restart_preview()


func _set_marker_y(y: float) -> void:
	_marker_y = y
	_marker.position.y = y


func _draw_marker() -> void:
	var cy := 30.0
	# a selection bar with a ▶ caret, like the highlighted row of a terminal list
	_marker.draw_rect(Rect2(Vector2(0, 2), Vector2(260, 56)), Color(UI.FORMALIN, 0.07))
	_marker.draw_rect(Rect2(Vector2(0, 2), Vector2(4, 56)), Color(UI.FORMALIN, 0.9))
	_marker.draw_colored_polygon(PackedVector2Array([Vector2(12, cy - 7), Vector2(22, cy), Vector2(12, cy + 7)]), UI.FORMALIN)
	_marker.draw_line(Vector2(22, cy + 22), Vector2(240, cy + 22), Color(UI.GOLD, 0.35), 1.0, true)


func _on_slider(v: float, key: StringName) -> void:
	Settings.set_value(key, v)
	_update_value_label(key)
	if key == &"text_speed" or key == &"auto_delay":
		_restart_preview()
	elif key == &"screen_effects":
		_effects_debounce = 0.3


func _on_toggle(on: bool, key: StringName) -> void:
	Settings.set_value(key, on)
	_update_value_label(key)


func _update_value_label(key: StringName) -> void:
	var l: Label = _value_labels.get(key)
	if l == null:
		return
	var v: Variant = Settings.get_value(key)
	match key:
		&"text_speed":
			l.text = tr("ui/menu/instant") if float(v) >= 2.99 else "×%.2f" % float(v)
		&"auto_delay":
			l.text = tr("ui/menu/seconds") % float(v)
		&"skip_unread", &"fullscreen":
			l.text = tr("ui/menu/on") if bool(v) else tr("ui/menu/off")
		_:
			l.text = "%d%%" % int(round(float(v) * 100.0))
	var numeric := key != &"skip_unread" and key != &"fullscreen" and key != &"auto_delay" and not (key == &"text_speed" and float(v) >= 2.99)
	if numeric:
		UI.set_font(l, UI.figures_font(1), 32)
	else:
		UI.set_font(l, UI.body_font(), 28 if not (UI.code() in ["en", "pt"]) else 31)


func _sync_from_settings() -> void:
	for key in _controls:
		var c: Control = _controls[key]
		var v: Variant = Settings.get_value(key)
		if c.has_method(&"set_value_no_signal"):
			c.call(&"set_value_no_signal", float(v))
		elif c.has_method(&"set_on_no_signal"):
			c.call(&"set_on_no_signal", bool(v))
		_update_value_label(key)


func _on_reset() -> void:
	var keep_locale: String = UI.code()
	Settings.reset_to_defaults()
	Settings.set_value(&"locale", keep_locale)
	_sync_from_settings()
	_restart_preview()
	if has_node(^"/root/ScreenFX"):
		ScreenFX.flash(Color(1.0, 0.86, 0.55), 0.18, 0.35)


func _set_language(code: String) -> void:
	if code == UI.code():
		return
	Settings.set_value(&"locale", code)
	Settings.save_settings()
	for c in _lang_cards:
		var t := create_tween()
		t.tween_property(c, "scale", Vector2(0.96, 0.96) if c.get_meta(&"code") == code else Vector2.ONE, 0.08)
		t.tween_property(c, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _relabel_content() -> void:
	for key in _value_labels:
		_update_value_label(key)
	for c in _lang_cards:
		c.queue_redraw()
	if _preview_label:
		_restart_preview()


func _draw_lang_card(card: Button) -> void:
	var active: bool = card.get_meta(&"code") == UI.code()
	var hot := card.is_hovered() or card.has_focus()
	var r := Rect2(Vector2(4, 4), card.size - Vector2(8, 8))
	var fill := Color(UI.FORMALIN, 0.12) if active else Color(0.015, 0.025, 0.03, 0.5 if not hot else 0.7)
	UI.frame(card, r, Color(UI.GOLD, 1.0 if active else (0.7 if hot else 0.35)), 16.0, fill)
	if active:
		card.draw_rect(Rect2(r.position, Vector2(4, r.size.y)), UI.FORMALIN)
	(card.get_child(0) as Label).add_theme_color_override(&"font_color", UI.IVORY if active or hot else UI.IVORY_DIM)


func _restart_preview() -> void:
	_preview_state = 0
	_preview_chars = 0.0
	_preview_wait = 0.0
	if _preview_label:
		_preview_label.visible_characters = 0


func _process(delta: float) -> void:
	if _effects_debounce >= 0.0:
		_effects_debounce -= delta
		if _effects_debounce < 0.0 and has_node(^"/root/ScreenFX"):
			ScreenFX.glitch(0.6, 0.45)
	if _current != "text" or _preview_label == null or _closing:
		return
	var speed := float(Settings.get_value(&"text_speed"))
	var total := _preview_label.get_total_character_count()
	match _preview_state:
		0:
			if speed >= 2.99:
				_preview_chars = total
			else:
				_preview_chars += delta / (BASE_LETTER_DELAY / maxf(speed, 0.05))
			_preview_label.visible_characters = int(_preview_chars)
			if _preview_chars >= total:
				_preview_label.visible_characters = -1
				_preview_state = 1
				_preview_wait = 0.0
		1:
			_preview_wait += delta
			if _preview_wait >= float(Settings.get_value(&"auto_delay")):
				_preview_state = 2
				_preview_wait = 0.0
		2:
			_preview_wait += delta
			if _preview_wait >= 0.5:
				_restart_preview()
	_preview_arc.queue_redraw()


func _draw_preview_arc() -> void:
	var c := _preview_arc.size / 2.0
	var p := 0.0
	if _preview_state == 1:
		p = clampf(_preview_wait / maxf(float(Settings.get_value(&"auto_delay")), 0.01), 0.0, 1.0)
	elif _preview_state == 2:
		p = 1.0
	_preview_arc.draw_arc(c, 18.0, 0, TAU, 40, Color(UI.GOLD, 0.25), 1.5, true)
	if p > 0.0:
		_preview_arc.draw_arc(c, 18.0, -PI / 2.0, -PI / 2.0 + TAU * p, 40, UI.GOLD_BRIGHT, 2.5, true)
	var ang := TAU * p
	_preview_arc.draw_line(c, c + Vector2(0, -13).rotated(ang), UI.IVORY, 2.0, true)
	_preview_arc.draw_circle(c, 2.5, UI.GOLD)

#endregion
