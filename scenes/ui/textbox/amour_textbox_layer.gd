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
const INK := Color(0.022, 0.034, 0.042, 0.86)   ## terminal glass
const AMBER := Color(0.62, 0.86, 0.93)          ## cold readout cyan (name kept)
const TEAL := Color(0.33, 0.92, 0.74)
const ALARM := Color(0.96, 0.27, 0.32)
const IVORY := Color(0.92, 0.95, 0.97)
const NARRATION := Color(0.80, 0.85, 0.88)
const PEN_INK := Color(0.10, 0.11, 0.13)       ## dialogue on the notebook page
const PENCIL := Color(0.26, 0.28, 0.32)        ## narration on the notebook page
const NVL_LEFT := 210.0
const NVL_TOP := 120.0
## Height the narration page may fill before it turns by itself (stays clear of the quick menu).
const NVL_BUDGET := 600.0

var _band: Control
var _panel: DeckledPanel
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
	dim.color = Color(0.0, 0.008, 0.012, 0.82)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nvl_root.add_child(dim)
	var feed := FeedOverlay.new()
	feed.set_anchors_preset(Control.PRESET_FULL_RECT)
	_nvl_root.add_child(feed)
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
	_name_label.position = Vector2(30, 6)
	_name_label.add_theme_color_override(&"font_color", PEN_INK)
	_name_label.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0))
	_name_label.add_theme_constant_override(&"shadow_offset_y", 2)
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tab.add_child(_name_label)

	_role_label = Label.new()
	_role_label.position = Vector2(PANEL_MARGIN + 524, 40)
	_role_label.add_theme_color_override(&"font_color", Color(PENCIL, 0.9))
	_role_label.add_theme_font_size_override(&"font_size", 22)
	# never run under the quick menu on the right
	_role_label.size = Vector2(700, 32)
	_role_label.clip_text = true
	_role_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_role_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_band.add_child(_role_label)

	_text = DialogicNode_DialogText.new()
	_text.name = "DialogText"
	_text.textbox_root = _band
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_color_override(&"default_color", PEN_INK)
	_text.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0))
	_text.add_theme_constant_override(&"shadow_offset_y", 2)
	_text.add_theme_constant_override(&"line_separation", 12)
	_band.add_child(_text)
	_place_text_adv()

	_next = NextTag.new()
	_next.position = Vector2(1920 - PANEL_MARGIN - 130, PANEL_HEIGHT - 66)
	_next.size = Vector2(110, 40)
	_band.add_child(_next)

	_badge = ModeBadge.new()
	_badge.position = Vector2(36, 30)
	_badge.size = Vector2(160, 96)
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
	_text.position = Vector2(TEXT_LEFT, 80)
	_text.size = Vector2(1920 - TEXT_LEFT * 2, 162)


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
	_name_label.add_theme_font_size_override(&"font_size", 40 if not (locale.code in ["en", "pt"]) else 44)
	_role_label.add_theme_font_override(&"font", locale.body_font)
	_rule_page(locale.body_size())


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
		# turn the page by itself when the next line would run into the quick menu
		if _nvl_lines > 0 and _nvl_history.get_content_height() + 26.0 + _estimate_height(str(info.get("text", ""))) > NVL_BUDGET:
			_nvl_history.text = ""
			_nvl_lines = 0
			_nvl_box.modulate.a = 0.0
			create_tween().tween_property(_nvl_box, "modulate:a", 1.0, 0.6).set_trans(Tween.TRANS_SINE)
	if _nvl:
		_text.add_theme_color_override(&"default_color", IVORY if character else NARRATION)
		_text.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0.55))
	else:
		_text.add_theme_color_override(&"default_color", PEN_INK if character else PENCIL)
		_text.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0))
		_panel.page += 1
	_fit_adv_text(str(info.get("text", "")))
	if id == _speaker_id:
		return
	_speaker_id = id
	if character == null:
		_role_label.text = ""
		_tab.hide_tab()
		return
	_role_label.text = tr("ui/role/" + id).to_upper() if TranslationServer.get_locale() in ["en", "pt"] else tr("ui/role/" + id)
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
		t.tween_property(_nvl_root, "modulate:a", 1.0, 1.0).set_trans(Tween.TRANS_SINE)
		t.tween_property(_band, "modulate:a", 0.0, 0.5)
	else:
		_place_text_adv()
		t.tween_property(_nvl_root, "modulate:a", 0.0, 0.9).set_trans(Tween.TRANS_SINE)
		t.tween_property(_band, "modulate:a", 1.0, 0.6).set_delay(0.3)
		t.chain().tween_callback(func() -> void: _nvl_root.visible = _nvl)


func _turn_page(fast := false) -> void:
	if not _nvl:
		return
	if fast:
		_nvl_history.text = ""
		_nvl_lines = 0
		_text.text = ""
		return
	var t := create_tween()
	# a slow page turn: the old page fades out, a short pause, then the new one
	t.tween_property(_nvl_box, "modulate:a", 0.0, 0.8).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func() -> void:
		_nvl_history.text = ""
		_nvl_lines = 0
		_text.text = "")
	t.tween_interval(0.25)
	t.tween_property(_nvl_box, "modulate:a", 1.0, 0.5).set_trans(Tween.TRANS_SINE)


func _band_rest_y() -> float:
	return _band.get_parent_area_size().y - PANEL_HEIGHT - 40 if _band.get_parent() else 1080.0 - PANEL_HEIGHT - 40


## Faint camera-feed texture behind NVL narration: scanlines, corner brackets,
## a REC dot and a running timestamp.
class FeedOverlay extends Control:
	var _t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		if is_visible_in_tree():
			queue_redraw()

	func _draw() -> void:
		var y := 0.0
		while y < size.y:
			draw_line(Vector2(0, y), Vector2(size.x, y), Color(AMBER, 0.022), 1.0)
			y += 4.0
		var r := Rect2(Vector2(60, 60), size - Vector2(120, 120))
		var L := 46.0
		var c := Color(AMBER, 0.32)
		for corner in [[r.position, Vector2(1, 1)], [Vector2(r.end.x, r.position.y), Vector2(-1, 1)], [Vector2(r.position.x, r.end.y), Vector2(1, -1)], [r.end, Vector2(-1, -1)]]:
			var p: Vector2 = corner[0]
			var d: Vector2 = corner[1]
			draw_line(p, p + Vector2(L * d.x, 0), c, 1.5)
			draw_line(p, p + Vector2(0, L * d.y), c, 1.5)
		var f := _font()
		var blink := fmod(_t, 1.2) < 0.75
		var by := r.end.y - 18
		if blink:
			draw_circle(Vector2(r.position.x + 22, by - 6), 5, Color(ALARM, 0.8))
		draw_string(f, Vector2(r.position.x + 36, by), "REC   CAM-07   B2 OBSERVATION WARD", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(AMBER, 0.45))
		var secs := int(_t) % 60
		draw_string(f, Vector2(r.end.x - 270, by), "2XXX.10.03  23:4%d:%02d" % [int(_t / 60.0) % 10, secs], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(AMBER, 0.45))

	func _font() -> Font:
		var loc := get_node_or_null(^"/root/Locale")
		return loc.mono_font if loc and loc.get("mono_font") else ThemeDB.fallback_font


## Notebook page: cream paper with a spiral binding down the left edge, blue
## rules that follow the text's line height, a red margin line, a small printed
## header, a red-pen pulse in the footer and a folded bottom-right corner.
class DeckledPanel extends Panel:
	const PAPER := Color(0.93, 0.91, 0.85)
	const PAPER_SHADE := Color(0.86, 0.83, 0.75)
	const RULE := Color(0.42, 0.56, 0.70, 0.38)
	const MARGIN_RED := Color(0.78, 0.26, 0.28, 0.55)
	const PEN := Color(0.12, 0.13, 0.15)
	var rule_top := 50.0
	var rule_pitch := 52.0
	var rule_first := 40.0
	var page := 1
	var _t := 0.0
	var _specks := PackedVector3Array()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
		var rng := RandomNumberGenerator.new()
		rng.seed = 707
		for i in 420:
			_specks.append(Vector3(rng.randf(), rng.randf(), rng.randf()))

	func _process(delta: float) -> void:
		_t += delta
		if is_visible_in_tree():
			queue_redraw()

	func _font() -> Font:
		var loc := get_node_or_null(^"/root/Locale")
		return loc.body_font if loc and loc.get("body_font") else ThemeDB.fallback_font

	func _mono() -> Font:
		var loc := get_node_or_null(^"/root/Locale")
		return loc.mono_font if loc and loc.get("mono_font") else ThemeDB.fallback_font

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var fold := 34.0
		# soft drop shadow under the page
		for i in 4:
			var o := 3.0 + i * 3.0
			draw_rect(Rect2(Vector2(o, o + 4), size), Color(0, 0, 0, 0.10))
		# paper, the folded corner cut off; slightly darker toward the bottom
		var page_poly := PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h - fold), Vector2(w - fold, h), Vector2(0, h)])
		draw_polygon(page_poly, PackedColorArray([PAPER, PAPER, PAPER.lerp(PAPER_SHADE, 0.5), PAPER_SHADE, PAPER_SHADE]))
		# paper fibres
		for s in _specks:
			var p := Vector2(s.x * w, s.y * h)
			if p.x > w - fold and p.y > h - fold + (w - p.x):
				continue
			draw_rect(Rect2(p, Vector2(1.5, 1.0)), Color(0.45, 0.40, 0.30, 0.05 + 0.07 * s.z))
		# printed header line and rules
		draw_line(Vector2(66, rule_first - 12), Vector2(w - 24, rule_first - 12), Color(RULE, 0.8), 2.0)
		var y := rule_top
		while y < h - 18.0:
			draw_line(Vector2(48, y), Vector2(w - (fold + 4 if y > h - fold else 18.0), y), RULE, 1.0)
			y += rule_pitch
		# red margin (double)
		draw_line(Vector2(78, 0), Vector2(78, h), MARGIN_RED, 1.2)
		draw_line(Vector2(83, 0), Vector2(83, h), Color(MARGIN_RED, 0.3), 1.0)
		# footer: printed title and a small red-pen pulse
		var by := h - 12.0
		draw_string(_mono(), Vector2(100, by), "OBSERVATION LOG  ·  SUBJECT 07", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(PEN, 0.32))
		var trace := PackedVector2Array()
		var tx := 390.0
		for i in 41:
			var u := i / 40.0
			var ph := fmod(u * 2.0 + _t * 0.6, 1.0)
			var v := 0.0
			if ph > 0.42 and ph < 0.46:
				v = -14.0
			elif ph > 0.46 and ph < 0.5:
				v = 9.0
			elif ph > 0.5 and ph < 0.53:
				v = -4.0
			trace.append(Vector2(tx + u * 110.0, by - 5 + v * 0.7))
		draw_polyline(trace, Color(0.78, 0.18, 0.22, 0.6), 1.4, true)
		# page number, as if numbered by hand
		var f := _font()
		draw_string(f, Vector2(560, by), "p.", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(PEN, 0.38))
		draw_line(Vector2(582, by + 3), Vector2(640, by + 3), Color(PEN, 0.2), 1.0)
		draw_string(f, Vector2(588, by), str(page), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.16, 0.22, 0.42, 0.75))
		# folded corner (the underside of the page)
		draw_colored_polygon(PackedVector2Array([Vector2(w, h - fold), Vector2(w - fold, h - fold), Vector2(w - fold, h)]), PAPER_SHADE.darkened(0.08))
		draw_line(Vector2(w, h - fold), Vector2(w - fold, h), Color(0, 0, 0, 0.12), 1.0)
		# spiral binding: punched holes with wire coils over the left edge
		var hy := 22.0
		while hy < h - 10.0:
			draw_circle(Vector2(26, hy), 6.0, Color(0.05, 0.05, 0.06, 0.85))
			draw_arc(Vector2(12, hy - 3), 16.0, deg_to_rad(150), deg_to_rad(400), 18, Color(0.16, 0.17, 0.19), 3.4, true)
			draw_arc(Vector2(12, hy - 4), 16.0, deg_to_rad(200), deg_to_rad(330), 12, Color(0.80, 0.82, 0.85, 0.9), 1.2, true)
			hy += 30.0


## Masking-tape name label in the speaker's colour, unrolling as it appears.
class NameTab extends Control:
	var _color := Color(0.93, 0.89, 0.78)
	var _shown := 0.0:
		set(v):
			_shown = v
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		rotation = deg_to_rad(-1.6)

	func show_tab(c: Color) -> void:
		_color = Color(0.94, 0.90, 0.80).lerp(Color(c, 1.0), 0.32)
		modulate.a = 1.0
		_shown = 0.0
		create_tween().tween_property(self, "_shown", 1.0, 0.32).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		for ch in get_children():
			ch.modulate.a = 0.0
			create_tween().tween_property(ch, "modulate:a", 1.0, 0.25).set_delay(0.08)

	func hide_tab() -> void:
		create_tween().tween_property(self, "modulate:a", 0.0, 0.18)

	func _draw() -> void:
		var w := (size.x - 20.0) * _shown
		if w < 4.0:
			return
		var top := 6.0
		var bot := size.y - 4.0
		var pts := PackedVector2Array()
		# torn (zigzag) ends
		var n := 6
		for i in n + 1:
			pts.append(Vector2(-4.0 if i % 2 == 0 else 3.0, top + (bot - top) * i / n))
		for i in n + 1:
			pts.append(Vector2(w + (4.0 if i % 2 == 0 else -3.0), bot - (bot - top) * i / n))
		var shadow := PackedVector2Array()
		for p in pts:
			shadow.append(p + Vector2(3, 4))
		draw_colored_polygon(shadow, Color(0, 0, 0, 0.18))
		draw_colored_polygon(pts, Color(_color, 0.94))
		# faint tape texture: lengthwise streaks
		for k in 5:
			var yy := top + 8.0 + k * (bot - top - 16.0) / 4.0
			draw_line(Vector2(6, yy), Vector2(w - 6, yy), Color(1, 1, 1, 0.12), 1.0)
		draw_line(Vector2(0, top), Vector2(w, top), Color(1, 1, 1, 0.25), 1.0)


## A pen-drawn arrow while the game waits for input.
class NextTag extends Control:
	var _waiting := false
	var _t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_waiting(on: bool) -> void:
		_waiting = on

	func _process(delta: float) -> void:
		_t += delta
		modulate.a = move_toward(modulate.a, (1.0 if fmod(_t, 1.0) < 0.6 else 0.3) if _waiting else 0.0, delta * 8.0)
		queue_redraw()

	func _draw() -> void:
		var loc := get_node_or_null(^"/root/Locale")
		var f: Font = loc.mono_font if loc and loc.get("mono_font") else ThemeDB.fallback_font
		var cy := size.y / 2.0
		var nudge := 3.0 * sin(_t * 4.0) if _waiting else 0.0
		var pen := Color(0.16, 0.22, 0.42, 0.9)
		draw_string(f, Vector2(4, cy + 7), "next", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.12, 0.13, 0.15, 0.7))
		var x0 := 60.0 + nudge
		draw_line(Vector2(x0, cy + 1), Vector2(x0 + 30, cy), pen, 2.2, true)
		draw_polyline(PackedVector2Array([Vector2(x0 + 21, cy - 8), Vector2(x0 + 31, cy), Vector2(x0 + 20, cy + 8)]), pen, 2.2, true)


## A sticky note in the corner while AUTO or SKIP is on.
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
		var loc := get_node_or_null(^"/root/Locale")
		var f: Font = loc.mono_font if loc and loc.get("mono_font") else ThemeDB.fallback_font
		draw_set_transform(Vector2(0, 20), deg_to_rad(-3.0))
		var r := Rect2(Vector2.ZERO, Vector2(150, 56))
		draw_rect(Rect2(r.position + Vector2(3, 5), r.size), Color(0, 0, 0, 0.25 * _a))
		draw_rect(r, Color(0.98, 0.90, 0.55, 0.96 * _a))
		draw_rect(Rect2(r.position, Vector2(r.size.x, 10)), Color(0.93, 0.82, 0.42, 0.9 * _a))
		var t := Time.get_ticks_msec() / 1000.0
		var speed := 3.0 if _mode == "SKIP" else 0.8
		var ink := Color(0.12, 0.13, 0.15, _a)
		draw_string(f, Vector2(18, 36), _mode, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, ink)
		draw_string(f, Vector2(76, 36), ">>" if _mode == "SKIP" else ">", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.78, 0.18, 0.22, _a * (0.5 + 0.5 * sin(t * 6.0))))
		var bar := Rect2(Vector2(18, 44), Vector2(114, 2))
		draw_rect(bar, Color(ink, 0.15 * _a))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * fmod(t * speed, 1.0), 2)), Color(0.16, 0.22, 0.42, 0.85 * _a))
		draw_set_transform(Vector2.ZERO)


func _estimate_height(t: String) -> float:
	var plain := RegEx.create_from_string("\\[[^\\]]*\\]").sub(t, "", true)
	var font: Font = _text.get_theme_font(&"normal_font")
	var fs: int = _text.get_theme_font_size(&"normal_font_size")
	if font == null:
		return 120.0
	var sz := font.get_multiline_string_size(plain, HORIZONTAL_ALIGNMENT_LEFT, 1920.0 - NVL_LEFT * 2.0, fs)
	var lines := maxf(1.0, round(sz.y / font.get_height(fs)))
	return sz.y + (lines - 1.0) * 14.0


## Height the dialogue text may use: three rows end above the footer readout
## (SUBJECT-07 · B2 WARD / NEXT) instead of running over it.
const ADV_TEXT_FIT_HEIGHT := 128.0

## In the dialogue box, a line too long for the box is set a little smaller
## (down to 62 %) instead of running out of the panel. The estimate is then
## checked against the real layout one frame later.
func _fit_adv_text(t: String) -> void:
	var locale := get_node_or_null(^"/root/Locale")
	if locale == null:
		return
	var base: int = locale.body_size()
	var size := base
	if not _nvl:
		var plain := RegEx.create_from_string("\\[[^\\]]*\\]").sub(t, "", true)
		var font: Font = locale.body_font
		var width := _text.size.x - 40.0   # a little narrower than the box: real wrapping breaks earlier
		while size > int(base * 0.62):
			var sz := font.get_multiline_string_size(plain, HORIZONTAL_ALIGNMENT_LEFT, width, size)
			var lines: float = round(sz.y / font.get_height(size))
			if (sz.y + (lines - 1.0) * 12.0) * 1.04 <= ADV_TEXT_FIT_HEIGHT:
				break
			size -= 1
	_set_text_size(size)
	if not _nvl:
		_verify_fit.call_deferred(base)


func _set_text_size(size: int) -> void:
	for item in [&"normal_font_size", &"italics_font_size", &"bold_font_size", &"bold_italics_font_size"]:
		_text.add_theme_font_size_override(item, size)
	_rule_page(size)


## Lines on the notebook page sit just under each row of text at its current size.
func _rule_page(size: int) -> void:
	var locale := get_node_or_null(^"/root/Locale")
	if locale == null or _panel == null:
		return
	var font: Font = locale.body_font
	var h: float = font.get_height(size)
	var top: float = _text.position.y - _panel.position.y
	_panel.rule_first = top
	_panel.rule_pitch = h + 12.0
	_panel.rule_top = top + h + 2.0


## The real layout can wrap differently from the estimate (italics, quotes):
## shrink a step at a time until the laid-out text fits.
func _verify_fit(base: int) -> void:
	for i in 12:
		await get_tree().process_frame
		if _nvl or not is_instance_valid(_text):
			return
		var size: int = _text.get_theme_font_size(&"normal_font_size")
		if _text.get_content_height() <= ADV_TEXT_FIT_HEIGHT + 2.0 or size <= int(base * 0.62):
			return
		_set_text_size(size - 1)
