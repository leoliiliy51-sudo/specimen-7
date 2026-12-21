extends Control
## Title screen: the B2 observation ward of the Ashford Institute of Life
## Sciences, 2XXX, seen through its camera feed: Specimen No. 7 staring
## out of the dark, crying magenta (author's art).
##
## Motion (staged intro, ~3.6 s; any click/key fast-forwards it):
##   fade from black while the background settles (slow Ken Burns pull-back)
##   → the measuring scales and microscope reticle draw themselves in
##   → the institute kicker tightens its letter-spacing into place
##   → title lines wipe in left→right with a cold edge, a hairline rule draws out
##   → menu entries slide in one by one; a reticle cursor follows focus
## Idle: cold haze drifts over the floor, motes drift in the tank light, the
## overhead fluorescent flickers now and then, a light sweep crosses the logo
## every few seconds, mouse parallax.
## First day: the reticle closes in on the specimen, a cold flash, fade to
## black, then day1 starts.

const UI := preload("res://scenes/ui/common/amour_ui.gd")
const MenuItem := preload("res://scenes/title/title_menu_item.gd")
const LabOverlay := preload("res://scenes/title/lab_overlay.gd")
const LOGO_SHADER := preload("res://shaders/title_logo.gdshader")
const FOG_SHADER := preload("res://shaders/title_fog.gdshader")

const BG_PATH := "res://assets/bg/bg_title.webp"
const EMBLEM_PATH := "res://assets/ui/title_emblem.webp"
## The crest beside the logo is switched off: the title reads cleaner with the
## wordmark alone.
const SHOW_EMBLEM := false
const SAVE_SERVICE_PATH := "res://scenes/ui/menus/save_service.gd"
const FIRST_TIMELINE := "day1"
const VERSION := "v0.3 · vertical slice   ·   music: Kevin MacLeod (incompetech.com), CC BY 4.0"

const STAGE := Vector2(1920, 1080)
const LOGO_X := 150.0
const WORDMARK_PATH := "res://assets/ui/logo/logo_title.png"   ## the author's hand-lettered logo
const WORDMARK_W := 520.0
## A cold wash from above his head, and the magenta glow of his eyes (stage px;
## matches the author's title art, 1920×1080).
const LAMP := Vector2(1420, -60)
const GLASS := Vector2(1425, 560)

## Per-locale logo sizes: [line1, line2, tagline]
const LOGO_SIZES := {"ko": [58, 158, 30], "ja": [52, 96, 29], "en": [58, 132, 32], "zh": [56, 150, 29], "pt": [52, 112, 30]}

var _stage: Control
var _bg_layer: Control
var _fog: ColorRect
var _lab: Control
var _emblem: TextureRect
var _emblem_glow: TextureRect
var _emblem_base := Vector2.ZERO
var _logo: Control
var _wordmark: TextureRect
var _kicker: Label
var _kicker_font: FontVariation
var _line1: Label
var _line2: Label
var _rule: Control
var _tagline: Label
var _menu: VBoxContainer
var _items: Array = []
var _cursor: Control
var _lang_bar: Control
var _lang_caption: Label
var _lang_buttons: Array[Button] = []
var _footer: Label
var _dust: CPUParticles2D
var _black: ColorRect
var _glows: Array[TextureRect] = []

var _intro: Tween
var _intro_done := false
var _busy := false
var _parallax := Vector2.ZERO
var _sweep_wait := 4.0
var _time := 0.0
var _last_focus: Button


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	Sound.bgm("title", 2.0)
	_build()
	_relabel()
	if has_node(^"/root/Locale"):
		Locale.locale_changed.connect(_on_locale_changed)
	if has_node(^"/root/Menus"):
		Menus.menu_opened.connect(_on_menu_opened)
		Menus.menu_closed.connect(_on_menu_closed)
	_play_intro()


#region build

func _build() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = UI.MIDNIGHT
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)

	# 1920×1080 design stage, centred; covers the window with at most ~4% overscan
	_stage = Control.new()
	_stage.name = "Stage"
	_stage.size = STAGE
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	resized.connect(_fit_stage)
	_fit_stage()

	# background + painted light sources that breathe
	_bg_layer = Control.new()
	_bg_layer.size = STAGE
	_bg_layer.pivot_offset = STAGE / 2.0
	_bg_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_bg_layer)
	var bg := TextureRect.new()
	bg.texture = load(BG_PATH)
	bg.size = STAGE
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_layer.add_child(bg)
	_glows.append(_add_glow(_bg_layer, LAMP, 620.0, Color(0.72, 0.9, 1.0, 0.16)))
	_glows.append(_add_glow(_bg_layer, GLASS, 520.0, Color(1.0, 0.3, 0.82, 0.22)))
	_glows[-1].size = Vector2(620, 300)
	_glows[-1].position = GLASS - _glows[-1].size / 2.0
	_glows[-1].pivot_offset = _glows[-1].size / 2.0

	_fog = ColorRect.new()
	_fog.size = STAGE + Vector2(80, 0)
	_fog.position = Vector2(-40, 0)
	_fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fog_mat := ShaderMaterial.new()
	fog_mat.shader = FOG_SHADER
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.008
	noise.fractal_octaves = 4
	var nt := NoiseTexture2D.new()
	nt.width = 512
	nt.height = 512
	nt.seamless = true
	nt.noise = noise
	fog_mat.set_shader_parameter("noise", nt)
	_fog.material = fog_mat
	_stage.add_child(_fog)


	# legibility: darken the left (logo + menu) and the bottom edge
	var left := TextureRect.new()
	left.texture = UI.linear_texture(PackedColorArray([Color(0.012, 0.018, 0.026, 0.86), Color(0.012, 0.018, 0.026, 0.55), Color(0.012, 0.018, 0.026, 0.0)]), PackedFloat32Array([0.0, 0.42, 1.0]))
	left.size = Vector2(1250, STAGE.y)
	left.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	left.stretch_mode = TextureRect.STRETCH_SCALE
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(left)
	var bottom := TextureRect.new()
	bottom.texture = UI.linear_texture(PackedColorArray([Color(0.012, 0.018, 0.026, 0.0), Color(0.012, 0.018, 0.026, 0.7)]), PackedFloat32Array([0.0, 1.0]), false)
	bottom.position = Vector2(0, STAGE.y - 260)
	bottom.size = Vector2(STAGE.x, 260)
	bottom.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bottom.stretch_mode = TextureRect.STRETCH_SCALE
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(bottom)

	_lab = LabOverlay.new()
	_lab.size = STAGE
	_lab.reticle_center = GLASS
	_stage.add_child(_lab)

	if SHOW_EMBLEM and ResourceLoader.exists(EMBLEM_PATH):
		# the crest sits beside the wordmark (placed in _relabel once the title is measured)
		_emblem_glow = _add_glow(_stage, Vector2.ZERO, 520.0, Color(1.0, 0.78, 0.45, 0.0))
		_emblem = TextureRect.new()
		_emblem.texture = load(EMBLEM_PATH)
		_emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_emblem.modulate = Color(1, 1, 1, 0)
		_emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_emblem.material = _logo_material(0.0)
		(_emblem.material as ShaderMaterial).set_shader_parameter("reveal", 1.0)
		(_emblem.material as ShaderMaterial).set_shader_parameter("sweep_width", 0.07)
		_stage.add_child(_emblem)

	_build_logo()
	_build_menu()
	_build_lang_bar()

	var footer_font := UI.spaced(UI.mono_font(), 1)
	_footer = UI.label(VERSION, footer_font, 18, Color(UI.MUTED, 0.75), false)
	_footer.position = Vector2(STAGE.x - 1240, STAGE.y - 46)
	_stage.add_child(_footer)

	_dust = CPUParticles2D.new()
	_dust.amount = 90
	_dust.lifetime = 11.0
	_dust.preprocess = 11.0
	_dust.texture = UI.radial_texture(24)
	_dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_dust.emission_rect_extents = STAGE / 2.0
	_dust.position = STAGE / 2.0 + Vector2(0, 120)
	_dust.direction = Vector2(0.2, -1)
	_dust.spread = 50.0
	_dust.gravity = Vector2(0, -4)
	_dust.initial_velocity_min = 8.0
	_dust.initial_velocity_max = 26.0
	_dust.scale_amount_min = 0.08
	_dust.scale_amount_max = 0.3
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.2, 0.75, 1.0])
	ramp.colors = PackedColorArray([Color(0.8, 0.95, 1.0, 0.0), Color(0.8, 0.95, 1.0, 0.6), Color(0.4, 0.92, 0.76, 0.4), Color(0.4, 0.92, 0.76, 0.0)])
	_dust.color_ramp = ramp
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_dust.material = add
	_stage.add_child(_dust)

	_black = ColorRect.new()
	_black.color = Color(0, 0, 0, 1)
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_black)


func _add_glow(parent: Control, at: Vector2, diameter: float, color: Color) -> TextureRect:
	var g := TextureRect.new()
	g.texture = UI.radial_texture(128)
	g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	g.stretch_mode = TextureRect.STRETCH_SCALE
	g.size = Vector2(diameter, diameter)
	g.position = at - g.size / 2.0
	g.pivot_offset = g.size / 2.0
	g.modulate = color
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	g.material = add
	parent.add_child(g)
	return g


func _build_logo() -> void:
	_logo = Control.new()
	_logo.name = "Logo"
	_logo.size = Vector2(1100, 460)
	_logo.position = Vector2(LOGO_X, 120)
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_logo)

	_kicker_font = UI.spaced(UI.display_font(), 14)
	_kicker_font.opentype_features = UI.lining_figures()
	_kicker = UI.label("ASHFORD INSTITUTE OF LIFE SCIENCES  ·  2XXX", _kicker_font, 20, UI.GOLD, false)
	_logo.add_child(_kicker)

	_line1 = UI.label("", UI.title_font(), 58, UI.IVORY)
	_line1.material = _logo_material(0.0)
	_logo.add_child(_line1)

	_line2 = UI.label("", UI.title_font(), 158, Color.WHITE)
	_line2.add_theme_color_override(&"font_shadow_color", Color(0.01, 0.02, 0.02, 0.85))
	_line2.add_theme_constant_override(&"shadow_offset_y", 5)
	_line2.add_theme_constant_override(&"shadow_outline_size", 10)
	var m2 := _logo_material(1.0)
	_line2.material = m2
	_logo.add_child(_line2)
	# The title is the author's logo. It shares _line2's material, so every reveal and
	# light-sweep tween written for the old wordmark drives the logo instead.
	_wordmark = TextureRect.new()
	_wordmark.texture = load(WORDMARK_PATH)
	_wordmark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_wordmark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	_wordmark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wordmark.material = m2
	_logo.add_child(_wordmark)
	_line2.visible = false

	_rule = Control.new()
	_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rule.set_meta(&"t", 0.0)
	_rule.draw.connect(func() -> void:
		UI.rule(_rule, Vector2(_rule.size.x / 2.0, 6.0), _rule.size.x / 2.0, Color(UI.GOLD, 0.9), float(_rule.get_meta(&"t"))))
	_logo.add_child(_rule)

	_tagline = UI.label("", UI.body_font(), 30, Color(UI.IVORY_DIM, 0.95))
	_logo.add_child(_tagline)


func _logo_material(gradient: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = LOGO_SHADER
	m.set_shader_parameter("reveal", 0.0)
	m.set_shader_parameter("gradient", gradient)
	return m


func _build_menu() -> void:
	_menu = VBoxContainer.new()
	_menu.position = Vector2(LOGO_X, 574)
	_menu.add_theme_constant_override(&"separation", 2)
	_stage.add_child(_menu)
	var entries := [
		["ui/menu/new_game", "FIRST DAY", _start_new_game],
		["ui/menu/continue", "CONTINUE", _continue_latest],
		["ui/menu/load", "JOURNALS", _open_menu.bind(&"load")],
		["ui/menu/settings", "STUDY", _open_menu.bind(&"settings")],
		["ui/menu/gallery", "FOOTAGE", _open_menu.bind(&"gallery")],
		["ui/menu/keepsakes", "EVIDENCE", _open_menu.bind(&"keepsakes")],
		["ui/menu/quit", "LEAVE", _quit],
	]
	for e in entries:
		if e[0] == "ui/menu/quit" and OS.has_feature("web"):
			continue
		var item := MenuItem.new(e[0], e[1])
		item.custom_minimum_size = Vector2(620, 62)
		item.pressed.connect(e[2])
		item.highlighted.connect(_on_item_highlighted)
		_menu.add_child(item)
		_items.append(item)
	# wrap keyboard focus top <-> bottom
	_items[0].focus_neighbor_top = _items[0].get_path_to(_items[-1])
	_items[-1].focus_neighbor_bottom = _items[-1].get_path_to(_items[0])

	_cursor = Control.new()
	_cursor.size = Vector2(36, 36)
	_cursor.pivot_offset = Vector2(18, 18)
	_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor.modulate.a = 0.0
	_cursor.set_meta(&"angle", 0.0)
	_cursor.draw.connect(_draw_cursor)
	_stage.add_child(_cursor)


func _draw_cursor() -> void:
	# a small targeting reticle with a caret; it turns a little as it moves
	var c := _cursor.size / 2.0
	var ang: float = _cursor.get_meta(&"angle")
	var col := Color(UI.GOLD, 0.9)
	var r := 10.0
	for i in 4:
		var a0 := ang + PI / 4.0 + i * PI / 2.0
		_cursor.draw_arc(c, r, a0 - 0.45, a0 + 0.45, 8, col, 1.6, true)
	_cursor.draw_circle(c, 2.2, UI.FORMALIN)
	_cursor.draw_colored_polygon(PackedVector2Array([c + Vector2(16, -5), c + Vector2(22, 0), c + Vector2(16, 5)]), Color(UI.GOLD_BRIGHT, 0.9))


func _build_lang_bar() -> void:
	_lang_bar = Control.new()
	_lang_bar.size = Vector2(300, 80)
	_lang_bar.position = Vector2(STAGE.x - 300 - 90, STAGE.y - 112)
	_lang_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_lang_bar)
	_lang_caption = UI.label("", UI.body_font(), 20, Color(UI.MUTED, 0.9), false)
	_lang_caption.size = Vector2(300, 28)
	_lang_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lang_bar.add_child(_lang_caption)
	var x := 300.0
	for i in range(UI.LANGS.size() - 1, -1, -1):
		var lang: Array = UI.LANGS[i]
		var b := Button.new()
		UI.flat_button(b)
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.text = String(lang[0]).to_upper()
		b.add_theme_font_override(&"font", UI.spaced(UI.display_font(), 4))
		b.add_theme_font_size_override(&"font_size", 26)
		b.size = Vector2(70, 44)
		x -= 74.0
		b.position = Vector2(x, 32)
		b.set_meta(&"code", lang[0])
		b.pressed.connect(_set_language.bind(lang[0]))
		b.draw.connect(func() -> void:
			if b.get_meta(&"code") == UI.code():
				b.draw_line(Vector2(b.size.x / 2.0 - 9.0, b.size.y + 2.0), Vector2(b.size.x / 2.0 + 9.0, b.size.y + 2.0), UI.CRIMSON, 2.0, true))
		_lang_bar.add_child(b)
		_lang_buttons.append(b)

#endregion


## Size and place the crest beside the wordmark.
func _place_emblem() -> void:
	if _emblem == null:
		return
	var aspect := 637.0 / 760.0
	var tex := _emblem.texture
	if tex:
		aspect = float(tex.get_width()) / float(tex.get_height())
	var text_right := LOGO_X + maxf(_line1.size.x, _wordmark.size.x)
	var w := clampf(1110.0 - (text_right + 46.0), 220.0, 280.0)
	var h := w / aspect
	_emblem.size = Vector2(w, h)
	_emblem.pivot_offset = _emblem.size / 2.0
	_emblem_base = Vector2(text_right + 46.0, 96.0)
	_emblem.position = _emblem_base
	_emblem_glow.size = Vector2(h, h) * 1.5
	_emblem_glow.pivot_offset = _emblem_glow.size / 2.0
	_emblem_glow.position = _emblem_base + _emblem.size / 2.0 - _emblem_glow.size / 2.0
	var m: ShaderMaterial = _emblem.material
	m.set_shader_parameter("width", w)
	m.set_shader_parameter("height", h)


func _on_locale_changed(_code: String) -> void:
	_relabel()


func _fit_stage() -> void:
	if _stage == null:
		return
	# Cover the window, but never crop more than a few percent: on a window narrower
	# than 16:9 (a 4:3 browser, a portrait tablet) full cover would cut off the logo
	# and the menu on the left, so the stage fits instead and the backdrop fills the rest.
	var cover := maxf(size.x / STAGE.x, size.y / STAGE.y)
	var contain := minf(size.x / STAGE.x, size.y / STAGE.y)
	# a little overscan only on narrow windows (it trims the sides); on wide windows the
	# menu sits near the bottom edge, so the stage fits and the backdrop fills the sides
	var s := minf(cover, contain * 1.04) if size.x / size.y < STAGE.x / STAGE.y else contain
	if s <= 0.0:
		s = 1.0
	_stage.scale = Vector2(s, s)
	_stage.position = (size - STAGE * s) / 2.0


func _relabel() -> void:
	var code := UI.code()
	var sizes: Array = LOGO_SIZES.get(code, LOGO_SIZES["en"])
	UI.set_font(_line1, UI.title_font() if not (code in ["en", "pt"]) else UI.body_font(), sizes[0])
	UI.set_font(_line2, UI.title_font(), sizes[1])
	UI.set_font(_tagline, UI.body_font(), sizes[2])
	# Under the logo: the title in the player's language (not needed in English).
	var sep := "" if code in ["ja", "zh"] else " "   # no space between CJK title halves
	_line1.text = "" if code == "en" else tr("ui/menu/title_line1") + sep + tr("ui/menu/title_line2")
	UI.set_font(_line1, UI.title_font() if not (code in ["en", "pt"]) else UI.body_font(), 30)
	_line2.text = tr("ui/menu/title_line2")
	_tagline.text = ""   # no tagline on the title: it gave away the twist before the game began
	_tagline.visible = false
	for l in [_kicker, _line1, _line2, _tagline]:
		l.reset_size()
	# stack: kicker, logo, rule, title in the player's language
	var y := 0.0
	_kicker.position = Vector2(4, y)
	y += _kicker.size.y + 14.0
	var tex_size: Vector2 = _wordmark.texture.get_size()
	_wordmark.size = Vector2(WORDMARK_W, WORDMARK_W * tex_size.y / tex_size.x)
	_wordmark.position = Vector2(-6, y)
	y += _wordmark.size.y + 4.0
	_rule.size = Vector2(WORDMARK_W * 0.92, 12)
	_rule.position = Vector2(0, y)
	_rule.queue_redraw()
	y += 22.0
	_line1.position = Vector2(2, y)
	_line1.visible = _line1.text != ""
	_tagline.position = Vector2(2, y + 50.0)
	var m1: ShaderMaterial = _line1.material
	m1.set_shader_parameter("width", _line1.size.x)
	m1.set_shader_parameter("height", _line1.size.y)
	var m2: ShaderMaterial = _wordmark.material
	m2.set_shader_parameter("width", _wordmark.size.x)
	m2.set_shader_parameter("height", _wordmark.size.y)
	_place_emblem()
	for item in _items:
		item.call(&"relabel")
	UI.set_font(_lang_caption, UI.body_font(), 20)
	_lang_caption.text = tr("ui/menu/language")
	for b in _lang_buttons:
		var active: bool = b.get_meta(&"code") == code
		b.add_theme_color_override(&"font_color", UI.IVORY if active else Color(UI.MUTED, 0.85))
		b.add_theme_color_override(&"font_hover_color", UI.GOLD_BRIGHT)
		b.add_theme_color_override(&"font_pressed_color", UI.GOLD_BRIGHT)
		b.queue_redraw()
	_refresh_continue()
	if _last_focus:
		_move_cursor(_last_focus, false)


#region motion

func _play_intro() -> void:
	_logo_param(0.0, _line1, "reveal")
	_logo_param(0.0, _line2, "reveal")
	_kicker.modulate.a = 0.0
	_set_kicker_spacing(34.0)
	_tagline.modulate.a = 0.0
	_lang_bar.modulate.a = 0.0
	_footer.modulate.a = 0.0
	_bg_layer.scale = Vector2(1.14, 1.14)
	for item in _items:
		item.modulate.a = 0.0
		item.position.x = -40.0

	_intro = create_tween().set_parallel(true)
	_intro.tween_property(_black, "color:a", 0.0, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_intro.tween_property(_bg_layer, "scale", Vector2(1.05, 1.05), 3.4).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_intro.tween_property(_lab, "reveal", 1.0, 2.0).set_delay(0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if _emblem:
		_emblem.scale = Vector2(0.86, 0.86)
		_emblem.rotation = -0.06
		_intro.tween_property(_emblem, "modulate:a", 0.92, 1.4).set_delay(0.6).set_trans(Tween.TRANS_SINE)
		_intro.tween_property(_emblem, "scale", Vector2.ONE, 2.2).set_delay(0.6).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		_intro.tween_property(_emblem, "rotation", 0.0, 2.2).set_delay(0.6).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		_intro.tween_property(_emblem_glow, "modulate:a", 0.35, 1.6).set_delay(0.8)
		_intro.tween_method(_logo_param_rect.bind(_emblem, "sweep"), -0.2, 1.25, 1.2).set_delay(3.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_intro.tween_property(_kicker, "modulate:a", 1.0, 0.9).set_delay(1.0)
	_intro.tween_method(_set_kicker_spacing, 34.0, 10.0, 1.3).set_delay(1.0).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_intro.tween_method(_logo_param.bind(_line1, "reveal"), 0.0, 1.0, 0.9).set_delay(1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_intro.tween_method(_logo_param.bind(_line2, "reveal"), 0.0, 1.0, 1.25).set_delay(1.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var l2y := _wordmark.position.y
	_wordmark.position.y = l2y + 22.0
	_intro.tween_property(_wordmark, "position:y", l2y, 1.4).set_delay(1.65).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_intro.tween_method(_set_rule, 0.0, 1.0, 0.8).set_delay(2.55).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_intro.tween_property(_tagline, "modulate:a", 1.0, 0.8).set_delay(2.8)
	_intro.tween_method(_logo_param.bind(_line2, "sweep"), -0.2, 1.25, 1.2).set_delay(2.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for i in _items.size():
		var d := 2.95 + i * 0.085
		_intro.tween_property(_items[i], "modulate:a", 1.0, 0.45).set_delay(d)
		_intro.tween_property(_items[i], "position:x", 0.0, 0.6).from(-40.0).set_delay(d).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_intro.tween_property(_lang_bar, "modulate:a", 1.0, 0.6).set_delay(3.5)
	_intro.tween_property(_footer, "modulate:a", 1.0, 0.6).set_delay(3.5)
	_intro.chain().tween_callback(_on_intro_done)


func skip_intro() -> void:
	if _intro and _intro.is_running():
		_intro.custom_step(30.0)


func _on_intro_done() -> void:
	_intro_done = true
	_logo_param(-1.0, _line2, "sweep")
	if _last_focus == null:
		var first := _first_enabled()
		if first:
			first.grab_focus()


func _logo_param(value: float, label: Label, param: String) -> void:
	(label.material as ShaderMaterial).set_shader_parameter(param, value)


func _logo_param_rect(value: float, rect: CanvasItem, param: String) -> void:
	(rect.material as ShaderMaterial).set_shader_parameter(param, value)


func _set_kicker_spacing(v: float) -> void:
	_kicker_font.spacing_glyph = int(round(v))
	_kicker.add_theme_font_override(&"font", _kicker_font)


func _set_rule(t: float) -> void:
	_rule.set_meta(&"t", t)
	_rule.queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	# leave as soon as any timeline is running (new game, or a save loaded from the ledger)
	if has_node(^"/root/Dialogic") and Dialogic.current_timeline != null and not is_queued_for_deletion():
		queue_free()
		return
	# parallax toward the mouse
	var vp := get_viewport_rect().size
	var m := get_viewport().get_mouse_position()
	var target := Vector2.ZERO
	if vp.x > 0 and DisplayServer.get_name() != "headless":
		target = ((m / vp) - Vector2(0.5, 0.5)) * 2.0
		target = target.clamp(Vector2(-1, -1), Vector2(1, 1))
	_parallax = _parallax.lerp(target, clampf(delta * 2.0, 0.0, 1.0))
	_bg_layer.position = -_parallax * 14.0
	_fog.position = Vector2(-40, 0) - _parallax * 22.0
	_lab.position = _parallax * 8.0
	_dust.position = STAGE / 2.0 + Vector2(0, 120) + _parallax * 34.0
	# breathing light sources
	# the fluorescent tube steadies, with a rare stutter; the glass glows slowly
	var stutter := 0.0 if fmod(_time, 9.0) > 0.35 else (0.2 if fmod(_time * 30.0, 2.0) < 1.0 else 0.0)
	_glows[0].modulate.a = 0.16 - stutter * 0.6 + 0.02 * sin(_time * 1.3)
	# his eyes glow in a slow beat, like a pulse (two quick swells, then rest)
	var beat := fmod(_time, 1.6)
	var pulse := exp(-pow((beat - 0.15) / 0.09, 2.0)) + 0.6 * exp(-pow((beat - 0.42) / 0.09, 2.0))
	_glows[1].modulate.a = 0.14 + 0.12 * pulse
	_glows[1].scale = Vector2.ONE * (1.0 + 0.05 * pulse)
	if _emblem and _intro_done and not _busy:
		_emblem.position = _emblem_base + Vector2(0, sin(_time * 0.8) * 4.0) + _parallax * 9.0
		_emblem.rotation = sin(_time * 0.35) * 0.012
		_emblem_glow.position = _emblem_base + _emblem.size / 2.0 - _emblem_glow.size / 2.0 + _parallax * 9.0
		_emblem_glow.modulate.a = 0.28 + 0.1 * sin(_time * 1.3)
	# a light sweep crosses the title every few seconds
	if _intro_done and not _busy:
		_sweep_wait -= delta
		if _sweep_wait <= 0.0:
			_sweep_wait = 7.5
			var t := create_tween()
			t.tween_method(_logo_param.bind(_line2, "sweep"), -0.2, 1.25, 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			t.parallel().tween_method(_logo_param.bind(_line1, "sweep"), -0.2, 1.25, 1.1).set_delay(0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			if _emblem:
				t.parallel().tween_method(_logo_param_rect.bind(_emblem, "sweep"), -0.2, 1.25, 1.3).set_delay(0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _input(event: InputEvent) -> void:
	if _intro_done or _busy:
		return
	var pressed: bool = (event is InputEventMouseButton and event.pressed) or (event is InputEventKey and event.pressed and not event.echo)
	if pressed:
		skip_intro()
		get_viewport().set_input_as_handled()


func _on_item_highlighted(item: Button) -> void:
	_move_cursor(item, _last_focus != null)
	_last_focus = item


func _move_cursor(item: Button, animate: bool) -> void:
	if not is_instance_valid(item):
		return
	var target := Vector2(_menu.position.x - 50.0, _menu.position.y + item.position.y + item.size.y / 2.0 - _cursor.size.y / 2.0 - 2.0)
	var ang: float = _cursor.get_meta(&"angle")
	if not animate:
		_cursor.position = target
		_cursor.modulate.a = 1.0
		return
	var t := create_tween().set_parallel(true)
	t.tween_property(_cursor, "position", target, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(_cursor, "modulate:a", 1.0, 0.2)
	t.tween_method(func(a: float) -> void:
		_cursor.set_meta(&"angle", a)
		_cursor.queue_redraw(), ang, ang + TAU / 12.0 * (1.0 if target.y >= _cursor.position.y else -1.0), 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

#endregion


#region actions

func _start_new_game() -> void:
	if _busy:
		return
	_busy = true
	get_viewport().gui_release_focus()
	var t := create_tween().set_parallel(true)
	for i in _items.size():
		t.tween_property(_items[i], "modulate:a", 0.0, 0.3).set_delay(i * 0.04)
		t.tween_property(_items[i], "position:x", -30.0, 0.35).set_delay(i * 0.04).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_property(_cursor, "modulate:a", 0.0, 0.25)
	t.tween_property(_lang_bar, "modulate:a", 0.0, 0.3)
	t.tween_property(_footer, "modulate:a", 0.0, 0.3)
	t.tween_property(_tagline, "modulate:a", 0.0, 0.4)
	if _emblem:
		var e := create_tween().set_parallel(true)
		e.tween_property(_emblem, "scale", Vector2(1.08, 1.08), 1.1).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN_OUT)
		e.tween_property(_emblem_glow, "modulate:a", 0.9, 1.0).set_trans(Tween.TRANS_SINE)
		e.tween_property(_emblem_glow, "scale", Vector2(1.25, 1.25), 1.1).set_trans(Tween.TRANS_SINE)
		e.tween_method(_logo_param_rect.bind(_emblem, "sweep"), -0.2, 1.25, 1.0).set_trans(Tween.TRANS_SINE)
	await _lab.focus_in(1.15).finished
	# the reticle locks on the specimen
	if has_node(^"/root/ScreenFX"):
		ScreenFX.flash(Color(0.82, 0.95, 1.0), 0.4, 0.9)
	var out := create_tween().set_parallel(true)
	out.tween_property(_logo, "modulate:a", 0.0, 0.9).set_trans(Tween.TRANS_SINE)
	out.tween_property(_lab, "modulate:a", 0.0, 1.0).set_delay(0.2)
	if _emblem:
		out.tween_property(_emblem, "modulate:a", 0.0, 1.0).set_delay(0.1)
		out.tween_property(_emblem_glow, "modulate:a", 0.0, 1.0).set_delay(0.1)
	out.tween_property(_logo, "position:y", _logo.position.y - 24.0, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	out.tween_property(_bg_layer, "scale", Vector2(1.11, 1.11), 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	out.tween_property(_black, "color:a", 1.0, 1.1).set_delay(0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await out.finished
	await get_tree().create_timer(0.25).timeout
	if has_node(^"/root/ContentPack"):
		await ContentPack.wait_ready()
	Dialogic.start(FIRST_TIMELINE)


func _continue_latest() -> void:
	if _busy:
		return
	var svc := _save_service()
	if svc and _script_has(svc, &"latest_slot") and _script_has(svc, &"load_slot"):
		var slot: String = svc.call(&"latest_slot")
		if slot != "":
			_busy = true
			var t := create_tween()
			t.tween_property(_black, "color:a", 1.0, 0.6).set_trans(Tween.TRANS_SINE)
			await t.finished
			svc.call(&"load_slot", slot)
			return
	_open_menu(&"load")


func _open_menu(id: StringName) -> void:
	if _busy or not has_node(^"/root/Menus"):
		return
	Menus.open(id)


func _quit() -> void:
	if _busy:
		return
	_busy = true
	var t := create_tween()
	t.tween_property(_black, "color:a", 1.0, 0.5)
	await t.finished
	get_tree().quit()


func _set_language(code: String) -> void:
	if code == UI.code():
		return
	if has_node(^"/root/Settings"):
		Settings.set_value(&"locale", code)
		Settings.save_settings()
	else:
		Locale.set_locale(code)
	# a quick re-reveal so the new script draws itself in
	_logo_param(0.0, _line1, "reveal")
	_logo_param(0.0, _line2, "reveal")
	var t := create_tween().set_parallel(true)
	t.tween_method(_logo_param.bind(_line1, "reveal"), 0.0, 1.0, 0.6).set_trans(Tween.TRANS_SINE)
	t.tween_method(_logo_param.bind(_line2, "reveal"), 0.0, 1.0, 0.8).set_delay(0.12).set_trans(Tween.TRANS_SINE)

#endregion


#region saves / menus

func _save_service() -> Script:
	if ResourceLoader.exists(SAVE_SERVICE_PATH):
		return load(SAVE_SERVICE_PATH) as Script
	return null


func _script_has(s: Script, method: StringName) -> bool:
	for m in s.get_script_method_list():
		if m.name == method:
			return true
	return false


func _has_save() -> bool:
	var svc := _save_service()
	if svc and _script_has(svc, &"has_any_save"):
		return bool(svc.call(&"has_any_save"))
	if has_node(^"/root/Dialogic"):
		return not Dialogic.Save.get_slot_names().is_empty()
	return false


func _refresh_continue() -> void:
	if _items.size() > 1:
		_items[1].call(&"set_enabled", _has_save())


func _first_enabled() -> Button:
	for item in _items:
		if not item.disabled:
			return item
	return null


func _on_menu_opened(_id: StringName) -> void:
	var owner_node := get_viewport().gui_get_focus_owner()
	if owner_node and is_ancestor_of(owner_node):
		owner_node.release_focus()


func _on_menu_closed(_id: StringName) -> void:
	if is_queued_for_deletion() or _busy:
		return
	_refresh_continue()
	if not Menus.is_open():
		var target := _last_focus if _last_focus and not _last_focus.disabled else _first_enabled()
		if target:
			target.grab_focus()

#endregion
