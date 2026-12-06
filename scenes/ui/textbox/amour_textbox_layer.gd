@tool
extends DialogicLayoutLayer
## Hotel Amour textbox: a cinematic lower band instead of a boxed panel.
##
## Motion:
## - show: band rises 46 px and fades in (expo out), the gold hairline draws
##   itself from the ornament outward, the ornament spins into place
## - new speaker: name slides in from the left, the accent bar grows, the
##   hairline and ornament shift to the speaker's colour
## - narration: name block folds away, text turns warm grey
## - waiting for input: a clock hand ticks in the corner
## - text messages (`〈Sender〉 …` lines) go to a phone overlay instead of the band

const BAND_HEIGHT := 300.0
const TEXT_LEFT := 236.0
const GOLD := Color(0.86, 0.69, 0.38)
const IVORY := Color(0.96, 0.93, 0.88)
const NARRATION := Color(0.83, 0.79, 0.74)

var _band: Control
var _hairline: ColorRect
var _ornament: Ornament
var _name_block: Control
var _accent: ColorRect
var _name_label: DialogicNode_NameLabel
var _role_label: Label
var _text: DialogicNode_DialogText
var _next: NextHand
var _speaker_id := "__none__"
var _accent_color := GOLD
var _phone: PhoneOverlay
var _phone_mode := false


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	_build()
	var text_system: Node = DialogicUtil.autoload().Text
	text_system.animation_textbox_show.connect(_on_show)
	text_system.animation_textbox_hide.connect(_on_hide)
	text_system.about_to_show_text.connect(_on_about_to_show_text)
	text_system.text_started.connect(func(_i: Dictionary) -> void: _next.hide_hand())
	text_system.text_finished.connect(func(_i: Dictionary) -> void: _next.show_hand())
	# a reply picked from the choice cards is "sent" from the phone
	DialogicUtil.autoload().Choices.choice_selected.connect(func(info: Dictionary) -> void:
		var t := str(info.get("text", ""))
		if _phone_mode and _phone.is_message(t):
			_phone.show_line(t, true))
	DialogicUtil.autoload().timeline_ended.connect(func() -> void: _set_phone_mode(false))
	var locale := get_node_or_null(^"/root/Locale")
	if locale:
		locale.locale_changed.connect(func(_c: String) -> void: _apply_fonts())
	_apply_fonts()


func _build() -> void:
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_band = Control.new()
	_band.name = "Band"
	_band.anchor_left = 0.0
	_band.anchor_right = 1.0
	_band.anchor_top = 1.0
	_band.anchor_bottom = 1.0
	_band.offset_top = -BAND_HEIGHT
	_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_band)
	_phone = PhoneOverlay.new()
	_phone.name = "Phone"
	root.add_child(_phone)

	var shade := TextureRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.offset_top = -110
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.32, 1.0])
	g.colors = PackedColorArray([Color(0.03, 0.02, 0.08, 0.0), Color(0.03, 0.02, 0.08, 0.74), Color(0.015, 0.01, 0.04, 0.95)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 256
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	_band.add_child(shade)

	_hairline = ColorRect.new()
	_hairline.color = GOLD
	_hairline.position = Vector2(TEXT_LEFT - 40, 72)
	_hairline.size = Vector2(1920 - (TEXT_LEFT - 40) * 2, 2)
	_hairline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_band.add_child(_hairline)

	_ornament = Ornament.new()
	_ornament.position = Vector2(TEXT_LEFT - 72, 73 - 16)
	_ornament.size = Vector2(32, 32)
	_ornament.pivot_offset = Vector2(16, 16)
	_band.add_child(_ornament)

	_name_block = Control.new()
	_name_block.name = "NameBlock"
	_name_block.position = Vector2(TEXT_LEFT, -6)
	_name_block.size = Vector2(1100, 74)
	_name_block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_band.add_child(_name_block)

	_accent = ColorRect.new()
	_accent.color = GOLD
	_accent.position = Vector2(-22, 14)
	_accent.size = Vector2(5, 50)
	_accent.pivot_offset = Vector2(2.5, 50)
	_accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_block.add_child(_accent)

	_role_label = Label.new()
	_role_label.position = Vector2(2, -2)
	_role_label.add_theme_color_override(&"font_color", Color(GOLD, 0.85))
	_role_label.add_theme_font_size_override(&"font_size", 22)
	_role_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_block.add_child(_role_label)

	_name_label = DialogicNode_NameLabel.new()
	_name_label.name_label_root = _name_block
	_name_label.use_character_color = false
	_name_label.position = Vector2(0, 16)
	_name_label.add_theme_color_override(&"font_color", IVORY)
	_name_label.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0.6))
	_name_label.add_theme_constant_override(&"shadow_offset_y", 2)
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_block.add_child(_name_label)

	_text = DialogicNode_DialogText.new()
	_text.name = "DialogText"
	_text.textbox_root = _band
	_text.position = Vector2(TEXT_LEFT, 96)
	_text.size = Vector2(1920 - TEXT_LEFT * 2, 180)
	_text.scroll_active = false
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_color_override(&"default_color", IVORY)
	_text.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0.55))
	_text.add_theme_constant_override(&"shadow_offset_y", 2)
	_text.add_theme_constant_override(&"line_separation", 10)
	_band.add_child(_text)

	_next = NextHand.new()
	_next.position = Vector2(1920 - TEXT_LEFT + 6, 232)
	_next.size = Vector2(48, 48)
	_band.add_child(_next)


func _apply_fonts() -> void:
	var locale := get_node_or_null(^"/root/Locale")
	if locale == null or _text == null:
		return
	locale.apply_rich_fonts(_text, locale.body_size())
	_name_label.add_theme_font_override(&"font", locale.title_font)
	_name_label.add_theme_font_size_override(&"font_size", 50 if locale.code != "en" else 56)
	_role_label.add_theme_font_override(&"font", locale.body_font)


func _on_show() -> void:
	var anim: Node = DialogicUtil.autoload().Animations
	anim.start_animating()
	_band.modulate.a = 0.0
	_band.position.y = _band_rest_y() + 46
	_hairline.scale.x = 0.0
	_ornament.rotation = -PI
	_ornament.scale = Vector2.ZERO
	var t := create_tween().set_parallel(true)
	t.tween_property(_band, "modulate:a", 0.0 if _phone_mode else 1.0, 0.35).set_trans(Tween.TRANS_SINE)
	t.tween_property(_band, "position:y", _band_rest_y(), 0.5).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	t.tween_property(_hairline, "scale:x", 1.0, 0.7).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT).set_delay(0.12)
	t.tween_property(_ornament, "rotation", 0.0, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.05)
	t.tween_property(_ornament, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.05)
	t.chain().tween_callback(anim.animation_finished)


func _on_hide() -> void:
	var anim: Node = DialogicUtil.autoload().Animations
	anim.start_animating()
	var t := create_tween().set_parallel(true)
	t.tween_property(_band, "modulate:a", 0.0, 0.28)
	t.tween_property(_band, "position:y", _band_rest_y() + 36, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_property(_hairline, "scale:x", 0.0, 0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(func() -> void:
		_band.position.y = _band_rest_y()
		anim.animation_finished())


func _on_about_to_show_text(info: Dictionary) -> void:
	var line := str(info.get("text", ""))
	if _phone.is_message(line):
		_set_phone_mode(true)
		var fast := bool(DialogicUtil.autoload().Inputs.auto_skip.enabled)
		_phone.show_line(line, fast)
		return
	_set_phone_mode(false)
	var character: DialogicCharacter = info.get("character")
	var id := character.get_identifier() if character else ""
	_text.add_theme_color_override(&"default_color", IVORY if character else NARRATION)
	if id == _speaker_id:
		return
	_speaker_id = id
	if character == null:
		_accent_color = GOLD
		_role_label.text = ""
	else:
		_accent_color = character.color
		_role_label.text = tr("ui/role/" + id).to_upper() if TranslationServer.get_locale() == "en" else tr("ui/role/" + id)
	# speaker change motion
	_name_block.modulate.a = 0.0
	_name_block.position.x = TEXT_LEFT - 34
	_accent.scale.y = 0.0
	var t := create_tween().set_parallel(true)
	t.tween_property(_name_block, "modulate:a", 1.0, 0.3)
	t.tween_property(_name_block, "position:x", TEXT_LEFT, 0.42).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	t.tween_property(_accent, "scale:y", 1.0, 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.08)
	t.tween_property(_accent, "color", _accent_color, 0.3)
	t.tween_property(_hairline, "color", _accent_color.lerp(GOLD, 0.45), 0.4)
	t.tween_property(_ornament, "tint", _accent_color.lerp(GOLD, 0.3), 0.4)
	t.tween_property(_ornament, "rotation", _ornament.rotation + TAU / 4.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _band_rest_y() -> float:
	return _band.get_parent_area_size().y - BAND_HEIGHT if _band.get_parent() else 1080.0 - BAND_HEIGHT


## Diamond + clock-hand ornament at the left end of the hairline.
class Ornament extends Control:
	var tint := Color(0.86, 0.69, 0.38):
		set(v):
			tint = v
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size / 2.0
		var r := size.x * 0.5
		var outer := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
		draw_colored_polygon(outer, Color(0.04, 0.03, 0.09, 0.9))
		outer.append(outer[0])
		draw_polyline(outer, tint, 2.0, true)
		var inner_r := r * 0.45
		var inner := PackedVector2Array([c + Vector2(0, -inner_r), c + Vector2(inner_r, 0), c + Vector2(0, inner_r), c + Vector2(-inner_r, 0)])
		draw_colored_polygon(inner, tint)
		draw_line(c, c + Vector2(0, -r * 0.95), Color(tint, 0.9), 1.5, true)


## Ticking clock hand shown while the game waits for input.
class NextHand extends Control:
	var _visible_t := 0.0
	var _shown := false
	var _angle := 0.0
	var _tick_timer := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_hand() -> void:
		_shown = true

	func hide_hand() -> void:
		_shown = false

	func _process(delta: float) -> void:
		_visible_t = move_toward(_visible_t, 1.0 if _shown else 0.0, delta * 5.0)
		if _visible_t > 0.0:
			_tick_timer -= delta
			if _tick_timer <= 0.0:
				_tick_timer = 0.5
				var tw := create_tween()
				tw.tween_property(self, "_angle", _angle + TAU / 12.0, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		queue_redraw()

	func _draw() -> void:
		if _visible_t <= 0.0:
			return
		var c := size / 2.0
		var a := _visible_t
		draw_arc(c, 19.0, 0, TAU, 40, Color(0.86, 0.69, 0.38, 0.6 * a), 2.0, true)
		for i in 4:
			var d := Vector2(0, -1).rotated(i * PI / 2.0)
			draw_line(c + d * 15.0, c + d * 19.0, Color(0.86, 0.69, 0.38, 0.8 * a), 2.0, true)
		var tip := c + Vector2(0, -15).rotated(_angle)
		var tail := c + Vector2(0, 6).rotated(_angle)
		draw_line(tail, tip, Color(0.96, 0.9, 0.78, a), 3.0, true)
		draw_circle(c, 3.0, Color(0.86, 0.69, 0.38, a))


## Text messages: hide the band (the phone shows the line), bring it back after.
func _set_phone_mode(on: bool) -> void:
	if on == _phone_mode:
		return
	_phone_mode = on
	var t := create_tween()
	t.tween_property(_band, "modulate:a", 0.0 if on else 1.0, 0.25)
	if not on:
		_phone.close()
