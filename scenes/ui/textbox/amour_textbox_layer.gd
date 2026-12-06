@tool
extends DialogicLayoutLayer
## The Specimen's Diary textbox. Two modes:
##
## ADV — a dark specimen-label panel across the bottom with deckled (torn
##   paper) edges, a slanted name tab in the speaker's colour that overlaps the
##   top edge, and a small rotated "NEXT" tag that appears while waiting.
## NVL — full-screen narration: the scene is dimmed and the lines pile up from
##   the top-left like a page of a diary, until `do Stage.nvl_page()` turns
##   the page. Switched with `do Stage.nvl(true/false)`.
##
## A round badge in the top-left corner shows AUTO / SKIP while either is on.

const PANEL_HEIGHT := 250.0
const PANEL_MARGIN := 150.0
const TEXT_LEFT := 250.0
const INK := Color(0.05, 0.055, 0.08, 0.88)
const AMBER := Color(0.84, 0.6, 0.25)
const IVORY := Color(0.95, 0.92, 0.86)
const NARRATION := Color(0.82, 0.8, 0.76)
const NVL_LEFT := 210.0
const NVL_TOP := 120.0

var _band: Control
var _panel: Panel
var _tab: NameTab
var _role_label: Label
var _name_label: DialogicNode_NameLabel
var _text: DialogicNode_DialogText
var _next: NextTag
var _speaker_id := "__none__"

var _nvl_root: Control
var _nvl_box: VBoxContainer
var _nvl_history: RichTextLabel
var _nvl := false
var _nvl_lines := 0
var _badge: ModeBadge


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	_build()
	var text_system: Node = DialogicUtil.autoload().Text
	text_system.animation_textbox_show.connect(_on_show)
	text_system.animation_textbox_hide.connect(_on_hide)
	text_system.about_to_show_text.connect(_on_about_to_show_text)
	text_system.text_started.connect(func(_i: Dictionary) -> void: _next.set_waiting(false))
	text_system.text_finished.connect(func(_i: Dictionary) -> void: _next.set_waiting(true))
	var stage := get_node_or_null(^"/root/Stage")
	if stage:
		stage.nvl_changed.connect(_set_nvl)
		stage.nvl_page_turned.connect(_turn_page)
	var locale := get_node_or_null(^"/root/Locale")
	if locale:
		locale.locale_changed.connect(func(_c: String) -> void: _apply_fonts())
	_apply_fonts()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint() or _badge == null:
		return
	var inputs = DialogicUtil.autoload().Inputs
	var mode := ""
	if bool(inputs.auto_skip.enabled):
		mode = "SKIP"
	elif inputs.auto_advance.is_enabled():
		mode = "AUTO"
	_badge.set_mode(mode)


func _build() -> void:
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# --- NVL page (under the band, above the portraits)
	_nvl_root = Control.new()
	_nvl_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_nvl_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nvl_root.modulate.a = 0.0
	_nvl_root.visible = false
	root.add_child(_nvl_root)
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.01, 0.8)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nvl_root.add_child(dim)
	_nvl_box = VBoxContainer.new()
	_nvl_box.position = Vector2(NVL_LEFT, NVL_TOP)
	_nvl_box.size = Vector2(1920 - NVL_LEFT * 2, 880)
	_nvl_box.add_theme_constant_override(&"separation", 26)
	_nvl_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nvl_root.add_child(_nvl_box)
	_nvl_history = RichTextLabel.new()
	_nvl_history.bbcode_enabled = true
	_nvl_history.fit_content = true
	_nvl_history.scroll_active = false
	_nvl_history.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_nvl_history.custom_minimum_size = Vector2(1920 - NVL_LEFT * 2, 0)
	_nvl_history.add_theme_color_override(&"default_color", Color(NARRATION, 0.78))
	_nvl_history.add_theme_constant_override(&"line_separation", 14)
	_nvl_history.add_theme_constant_override(&"paragraph_separation", 26)
	_nvl_history.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nvl_box.add_child(_nvl_history)

	# --- ADV band
	_band = Control.new()
	_band.name = "Band"
	_band.anchor_left = 0.0
	_band.anchor_right = 1.0
	_band.anchor_top = 1.0
	_band.anchor_bottom = 1.0
	_band.offset_top = -PANEL_HEIGHT - 40
	_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_band)

	_panel = DeckledPanel.new()
	_panel.position = Vector2(PANEL_MARGIN, 30)
	_panel.size = Vector2(1920 - PANEL_MARGIN * 2, PANEL_HEIGHT - 30)
	_band.add_child(_panel)

	_tab = NameTab.new()
	_tab.position = Vector2(PANEL_MARGIN + 60, 0)
	_tab.size = Vector2(440, 62)
	_band.add_child(_tab)

	_name_label = DialogicNode_NameLabel.new()
	_name_label.name_label_root = _tab
	_name_label.use_character_color = false
	_name_label.position = Vector2(46, 4)
	_name_label.add_theme_color_override(&"font_color", IVORY)
	_name_label.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0.6))
	_name_label.add_theme_constant_override(&"shadow_offset_y", 2)
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tab.add_child(_name_label)

	_role_label = Label.new()
	_role_label.position = Vector2(PANEL_MARGIN + 520, 22)
	_role_label.add_theme_color_override(&"font_color", Color(AMBER, 0.85))
	_role_label.add_theme_font_size_override(&"font_size", 22)
	_role_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_band.add_child(_role_label)

	_text = DialogicNode_DialogText.new()
	_text.name = "DialogText"
	_text.textbox_root = _band
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_color_override(&"default_color", IVORY)
	_text.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0.55))
	_text.add_theme_constant_override(&"shadow_offset_y", 2)
	_text.add_theme_constant_override(&"line_separation", 12)
	_band.add_child(_text)
	_place_text_adv()

	_next = NextTag.new()
	_next.position = Vector2(1920 - PANEL_MARGIN - 120, PANEL_HEIGHT - 66)
	_next.size = Vector2(96, 40)
	_band.add_child(_next)

	_badge = ModeBadge.new()
	_badge.position = Vector2(36, 30)
	_badge.size = Vector2(96, 96)
	root.add_child(_badge)


func _place_text_adv() -> void:
	if _text.get_parent() != _band:
		_text.get_parent().remove_child(_text)
		_band.add_child(_text)
		_band.move_child(_text, _next.get_index() if _next else -1)
	_text.textbox_root = _band
	_text.fit_content = false
	_text.scroll_active = false
	_text.custom_minimum_size = Vector2.ZERO
	_text.position = Vector2(TEXT_LEFT, 96)
	_text.size = Vector2(1920 - TEXT_LEFT * 2, 150)


func _place_text_nvl() -> void:
	if _text.get_parent() != _nvl_box:
		_text.get_parent().remove_child(_text)
		_nvl_box.add_child(_text)
	_text.textbox_root = _nvl_box
	_text.fit_content = true
	_text.scroll_active = false
	_text.custom_minimum_size = Vector2(1920 - NVL_LEFT * 2, 0)


func _apply_fonts() -> void:
	var locale := get_node_or_null(^"/root/Locale")
	if locale == null or _text == null:
		return
	locale.apply_rich_fonts(_text, locale.body_size())
	locale.apply_rich_fonts(_nvl_history, locale.body_size())
	_name_label.add_theme_font_override(&"font", locale.title_font)
	_name_label.add_theme_font_size_override(&"font_size", 40 if locale.code != "en" else 44)
	_role_label.add_theme_font_override(&"font", locale.body_font)


func _on_show() -> void:
	var anim: Node = DialogicUtil.autoload().Animations
	anim.start_animating()
	if _nvl:
		# finish on the next frame: Dialogic only starts awaiting after this handler returns
		_band.modulate.a = 0.0
		_nvl_box.visible = true
		create_tween().tween_callback(anim.animation_finished).set_delay(0.05)
		return
	_band.modulate.a = 0.0
	_band.position.y = _band_rest_y() + 40
	var t := create_tween().set_parallel(true)
	t.tween_property(_band, "modulate:a", 1.0, 0.3).set_trans(Tween.TRANS_SINE)
	t.tween_property(_band, "position:y", _band_rest_y(), 0.45).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	t.chain().tween_callback(anim.animation_finished)


func _on_hide() -> void:
	var anim: Node = DialogicUtil.autoload().Animations
	anim.start_animating()
	var t := create_tween().set_parallel(true)
	t.tween_property(_band, "modulate:a", 0.0, 0.25)
	t.tween_property(_band, "position:y", _band_rest_y() + 30, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(func() -> void:
		_band.position.y = _band_rest_y()
		anim.animation_finished())


func _on_about_to_show_text(info: Dictionary) -> void:
	var character: DialogicCharacter = info.get("character")
	var id := character.get_identifier() if character else ""
	if _nvl:
		# the line on screen joins the page above; the new one is written under it
		var prev := _text.text.strip_edges()
		if prev != "":
			_nvl_history.append_text(("\n" if _nvl_lines > 0 else "") + prev)
			_nvl_lines += 1
		_text.text = ""
	_text.add_theme_color_override(&"default_color", IVORY if character else NARRATION)
	if id == _speaker_id:
		return
	_speaker_id = id
	if character == null:
		_role_label.text = ""
		_tab.hide_tab()
		return
	_role_label.text = tr("ui/role/" + id).to_upper() if TranslationServer.get_locale() == "en" else tr("ui/role/" + id)
	_tab.show_tab(character.color)
	_role_label.modulate.a = 0.0
	create_tween().tween_property(_role_label, "modulate:a", 1.0, 0.35).set_delay(0.12)


func _set_nvl(on: bool) -> void:
	if on == _nvl:
		return
	_nvl = on
	_nvl_history.text = ""
	_nvl_lines = 0
	_text.text = ""
	var t := create_tween().set_parallel(true)
	if on:
		_place_text_nvl()
		_nvl_root.visible = true
		t.tween_property(_nvl_root, "modulate:a", 1.0, 0.5)
		t.tween_property(_band, "modulate:a", 0.0, 0.3)
	else:
		_place_text_adv()
		t.tween_property(_nvl_root, "modulate:a", 0.0, 0.4)
		t.tween_property(_band, "modulate:a", 1.0, 0.35)
		t.chain().tween_callback(func() -> void: _nvl_root.visible = _nvl)


func _turn_page() -> void:
	if not _nvl:
		return
	var t := create_tween()
	t.tween_property(_nvl_box, "modulate:a", 0.0, 0.25)
	t.tween_callback(func() -> void:
		_nvl_history.text = ""
		_nvl_lines = 0
		_text.text = "")
	t.tween_property(_nvl_box, "modulate:a", 1.0, 0.2)


func _band_rest_y() -> float:
	return _band.get_parent_area_size().y - PANEL_HEIGHT - 40 if _band.get_parent() else 1080.0 - PANEL_HEIGHT - 40


## Dark panel with torn-paper (deckled) top and bottom edges and an amber rule.
class DeckledPanel extends Panel:
	var _top := PackedFloat32Array()
	var _bottom := PackedFloat32Array()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for i in 81:
			_top.append(rng.randf_range(0.0, 7.0))
			_bottom.append(rng.randf_range(0.0, 7.0))

	func _draw() -> void:
		var pts := PackedVector2Array()
		var n := _top.size() - 1
		for i in n + 1:
			pts.append(Vector2(size.x * i / n, _top[i]))
		for i in range(n, -1, -1):
			pts.append(Vector2(size.x * i / n, size.y - _bottom[i]))
		draw_colored_polygon(pts, INK)
		draw_line(Vector2(36, 20), Vector2(size.x - 36, 20), Color(AMBER, 0.45), 1.5)
		# faint index-card ruling
		for k in 3:
			var y := 92.0 + k * 52.0
			draw_line(Vector2(80, y), Vector2(size.x - 80, y), Color(1, 1, 1, 0.035), 1.0)


## Slanted name tab that slides in over the panel's top edge.
class NameTab extends Control:
	var _color := AMBER
	var _shown := 0.0:
		set(v):
			_shown = v
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_tab(c: Color) -> void:
		_color = c.lerp(Color(0.1, 0.08, 0.1), 0.35)
		modulate.a = 1.0
		_shown = 0.0
		create_tween().tween_property(self, "_shown", 1.0, 0.38).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		for ch in get_children():
			ch.modulate.a = 0.0
			create_tween().tween_property(ch, "modulate:a", 1.0, 0.3).set_delay(0.1)

	func hide_tab() -> void:
		create_tween().tween_property(self, "modulate:a", 0.0, 0.18)

	func _draw() -> void:
		var w := size.x * _shown
		var h := size.y
		var poly := PackedVector2Array([Vector2(18, 0), Vector2(18 + w, 0), Vector2(w, h), Vector2(0, h)])
		draw_colored_polygon(poly, Color(_color, 0.95))
		poly.append(poly[0])
		draw_polyline(poly, Color(1, 1, 1, 0.25), 1.5, true)
		draw_line(Vector2(26, h - 8), Vector2(w - 6, h - 8), Color(0, 0, 0, 0.25), 2.0)


## Small rotated "NEXT" tag that blinks while the game waits for input.
class NextTag extends Control:
	var _waiting := false
	var _t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		rotation = deg_to_rad(-8)

	func set_waiting(on: bool) -> void:
		_waiting = on

	func _process(delta: float) -> void:
		_t += delta
		modulate.a = move_toward(modulate.a, (0.65 + 0.35 * sin(_t * 4.0)) if _waiting else 0.0, delta * 6.0)
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(AMBER, 0.9), false, 2.0)
		draw_rect(r.grow(-4), Color(AMBER, 0.15))
		var f := ThemeDB.fallback_font
		var loc := get_node_or_null(^"/root/Locale")
		if loc and loc.display_font:
			f = loc.display_font
		draw_string(f, Vector2(14, 29), "NEXT", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, IVORY)


## Round pocket-watch badge in the corner while AUTO or SKIP is on.
class ModeBadge extends Control:
	var _mode := ""
	var _a := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_mode(m: String) -> void:
		if m != "":
			_mode = m

		_a = move_toward(_a, 1.0 if m != "" else 0.0, 0.08)
		queue_redraw()

	func _draw() -> void:
		if _a <= 0.0:
			return
		var c := size / 2.0
		draw_circle(c, 44, Color(0.04, 0.04, 0.06, 0.8 * _a))
		draw_arc(c, 44, 0, TAU, 48, Color(AMBER, _a), 2.5, true)
		draw_arc(c, 36, 0, TAU, 48, Color(AMBER, 0.4 * _a), 1.0, true)
		var ang := Time.get_ticks_msec() / 1000.0 * (6.0 if _mode == "SKIP" else 1.5)
		draw_line(c, c + Vector2(0, -26).rotated(ang), Color(IVORY, _a), 2.5, true)
		draw_circle(c, 3, Color(AMBER, _a))
		var f := ThemeDB.fallback_font
		var loc := get_node_or_null(^"/root/Locale")
		if loc and loc.display_font:
			f = loc.display_font
		var w := f.get_string_size(_mode, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		draw_string(f, Vector2(c.x - w / 2, c.y + 30), _mode, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(IVORY, _a))
