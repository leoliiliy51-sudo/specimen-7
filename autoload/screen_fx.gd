extends Node
## Screen effects, night HUD and transitions (autoload: ScreenFX).
##
## Layers (above Dialogic's layout):
##   50  post-process  — Wonderland tint, encroachment vignette/aberration/grain,
##                       05:30 heartbeat pulse, glitch spikes
##   60  HUD           — night clock, "+15 min" floaters, dawn warning
##   70  overlay       — flashes and the midnight clock-hand wipe
##
## Timeline helpers (awaited by Dialogic `do` events):
##   do ScreenFX.bell(3)            midnight bell strikes (flash + shake)
##   do ScreenFX.midnight_begin()   freeze the current frame
##   do ScreenFX.midnight_reveal()  sweep it away like a clock hand
##   do ScreenFX.glitch(0.6)        madness spike
##   do ScreenFX.shake(14, 0.4)
##   do ScreenFX.flash("gold", 0.5)            colour by palette name or "#rrggbb"
##   do ScreenFX.closeup("char_rabbit")         push the camera in on a speaker
##   do ScreenFX.ask_name()                     the heroine signs the staff register ({mc_name})
##   do ScreenFX.closeup_end("char_rabbit")
##   do ScreenFX.rewind(50)                     the Clocktower turning time back

const POST_SHADER := preload("res://shaders/screen_post.gdshader")
const WIPE_SHADER := preload("res://shaders/clock_wipe.gdshader")

var _post_mat: ShaderMaterial
var _wipe_mat: ShaderMaterial
var _wipe: TextureRect
var _flash: ColorRect
var _hud_root: Control
var _clock: NightClock
var _warning: Label
var _danger_tween: Tween
var _sparkles: CPUParticles2D
var _overlay_layer: CanvasLayer

var _glitch := 0.0
var _pulse := 0.0
var _hud_visible := false
var _p := {"vignette": 0.22, "aberration": 0.0, "grain": 0.025, "tint_amount": 0.0, "saturation": 1.0,
	"mood_amount": 0.0, "mood_vignette": 0.0}

## Speaker expression → colour of the scene (held until the next expression or
## picture). After "web-visual-novel / engine: 감정 연출" (kosj/sklls). With
## screen effects off the colour still changes, only more gently.
const MOODS := {
	"eerie": {"tint": Color(0.95, 0.4, 0.85), "amount": 0.16, "vig": Color(0.22, 0.0, 0.16), "vig_amount": 0.16, "sat": 0.88},
	"sad": {"tint": Color(0.55, 0.72, 1.0), "amount": 0.14, "vig": Color(0.0, 0.03, 0.1), "vig_amount": 0.12, "sat": 0.78},
	"blush": {"tint": Color(1.0, 0.72, 0.8), "amount": 0.12, "vig": Color(0.18, 0.02, 0.08), "vig_amount": 0.04, "sat": 1.05},
	"displeased": {"tint": Color(0.72, 0.82, 0.92), "amount": 0.10, "vig": Color(0.0, 0.02, 0.05), "vig_amount": 0.08, "sat": 0.82},
	"sly": {"tint": Color(1.0, 0.85, 0.55), "amount": 0.08, "vig": Color(0.1, 0.05, 0.0), "vig_amount": 0.06, "sat": 0.95},
	"grin": {"tint": Color(1.0, 0.85, 0.55), "amount": 0.06, "vig": Color(0.1, 0.05, 0.0), "vig_amount": 0.04, "sat": 1.0},
}
var _mood: Dictionary = {}
var _mood_tint := Color.WHITE
var _mood_vig_col := Color(0.03, 0.0, 0.05)


func set_mood(expression: String) -> void:
	_mood = MOODS.get(expression, {})


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_post()
	_build_hud()
	_build_overlay()
	_setup_scene_changes()
	var gs := get_node_or_null(^"/root/GameState")
	if gs:
		gs.minute_changed.connect(_on_minute_changed)
		gs.wonderland_changed.connect(_on_wonderland_changed)
		gs.dawn_warning.connect(_on_dawn_warning)
		gs.stat_changed.connect(_on_stat_changed)


#region public API

## Named colours usable from timelines (Dialogic `do` splits on commas, so a
## Color(r, g, b) literal can't be passed there).
const PALETTE := {
	"white": Color(1, 0.98, 0.94), "gold": Color(1.0, 0.82, 0.42), "crimson": Color(0.78, 0.08, 0.2),
	"violet": Color(0.55, 0.3, 0.95), "steel": Color(0.75, 0.82, 0.9), "dawn": Color(1.0, 0.88, 0.75),
	"black": Color(0, 0, 0), "teal": Color(0.2, 0.75, 0.7),
}


static func to_color(c: Variant) -> Color:
	if c is Color:
		return c
	var key := String(c).strip_edges().to_lower()
	if PALETTE.has(key):
		return PALETTE[key]
	return Color.from_string(key, Color.WHITE)


func flash(color: Variant = Color.WHITE, peak := 0.6, duration := 0.4) -> void:
	color = to_color(color)
	peak *= _strength()
	if peak <= 0.0:
		return
	_flash.color = Color(color, peak)
	var t := create_tween()
	t.tween_property(_flash, "color:a", 0.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func shake(strength := 14.0, duration := 0.4) -> void:
	strength *= _strength()
	var layout := _layout()
	if layout == null or strength <= 0.0:
		return
	var t := create_tween()
	var steps := int(duration / 0.035)
	for i in steps:
		var falloff := 1.0 - float(i) / steps
		t.tween_property(layout, "offset", Vector2(randf_range(-1, 1), randf_range(-1, 1)) * strength * falloff, 0.035)
	t.tween_property(layout, "offset", Vector2.ZERO, 0.05)


func glitch(amount := 0.6, duration := 0.5) -> void:
	if amount >= 0.5:
		Sound.sfx("glitch", -10.0)
	_glitch = amount * _strength()
	var t := create_tween()
	t.tween_property(self, "_glitch", 0.0, duration).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)


## Location changes in dialogue: every faded [background] uses the drift +
## ink-dissolve transition, and a longer change clears the textbox so the new
## place is seen on its own before anyone speaks (timelines add wait="true").
const SCENE_CHANGE_TRANSITION := "res://scenes/fx/scene_change_transition.gd"
const SCENE_CHANGE_HIDES_TEXTBOX := 0.6   # seconds of fade at which the textbox steps aside


func _setup_scene_changes() -> void:
	var bgs = Dialogic.Backgrounds   # untyped: the autoload has no static type during import
	bgs.default_transition = SCENE_CHANGE_TRANSITION
	# every picture is shown through the living background (camera drift, room light)
	bgs.default_background_scene = load("res://scenes/stage/living_background.tscn")
	bgs.background_changed.connect(_on_background_changed)


func _on_background_changed(info: Dictionary) -> void:
	set_mood("")
	if info.get("same_scene", false) or float(info.get("fade_time", 0.0)) < SCENE_CHANGE_HIDES_TEXTBOX:
		return
	if Dialogic.current_timeline != null and Dialogic.has_subsystem("Text"):
		Dialogic.Text.hide_textbox()
		# the box re-opens with the next line: don't let the old line flash in it
		await get_tree().create_timer(0.35).timeout
		# (the subsystem skips hidden boxes, so clear the text nodes directly)
		for node in Dialogic.Text.get_textboxes():
			node.text = ""
		Dialogic.Text.update_name_label(null)


## The heroine writes her name on the staff register (awaited).
## Stores it in the Dialogic variable {mc_name}; automated runs keep the default.
func ask_name() -> void:
	var node := NameEntry.new()
	_overlay_layer.add_child(node)
	var auto := bool(Dialogic.Inputs.auto_advance.enabled_forced)
	var entered: String = await node.run(auto)
	Dialogic.VAR.set_variable("mc_name", entered)


## Camera push-in on a joined character (reference: close-up at the climax).
func closeup(character: String, amount := 1.45, duration := 0.45) -> void:
	var p := _portrait(character)
	if p and p.has_method(&"set_closeup"):
		p.call(&"set_closeup", amount, duration)
		await get_tree().create_timer(duration).timeout


func closeup_end(character: String, duration := 0.4) -> void:
	await closeup(character, 1.0, duration)


## Time turning backwards: violet flash, reverse glitch, "-N min" floater.
func rewind(minutes := 50) -> void:
	Sound.sfx("rewind")
	flash("violet", 0.55, 0.9)
	glitch(0.8, 1.1)
	shake(10.0, 0.6)
	_float_text("« " + tr("ui/time_rewound") % minutes)   # (⟲ is in none of the bundled fonts)
	await get_tree().create_timer(0.9).timeout


func _portrait(character: String) -> Node:
	var res := DialogicResourceUtil.get_character_resource(character)
	if res == null:
		return null
	return Dialogic.Portraits.get_character_portrait(res)


## Midnight bell: `count` strikes of gold light and a low shake.
func bell(count := 3) -> void:
	Sound.sfx("bell")
	# the dawn bells (5 and 6 strikes) are sound only: no flash, no shake
	if count >= 5:
		return
	for i in count:
		flash(Color(1.0, 0.86, 0.55), 0.32, 0.55)
		shake(7.0, 0.35)
		await get_tree().create_timer(0.62).timeout


## Freeze the current frame under the wipe overlay.
func midnight_begin() -> void:
	Sound.sfx("midnight_shift")
	if DisplayServer.get_name() == "headless":
		return  # no framebuffer to capture (CI smoke test)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		return
	_wipe.texture = ImageTexture.create_from_image(img)
	_wipe_mat.set_shader_parameter("old_frame", _wipe.texture)
	_wipe_mat.set_shader_parameter("progress", 0.0)
	_wipe.visible = true


## Sweep the frozen frame away like a clock hand, revealing Wonderland.
func midnight_reveal(duration := 1.9) -> void:
	if not _wipe.visible:
		return
	_sparkles.position = get_viewport().get_visible_rect().size / 2.0
	_sparkles.restart()
	_sparkles.emitting = true
	shake(9.0, 0.6)
	var t := create_tween()
	t.tween_method(_set_wipe, 0.0, 1.0, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await t.finished
	_wipe.visible = false
	flash(Color(0.72, 0.5, 1.0), 0.5, 0.7)
	glitch(0.35, 0.6)


func show_hud(on := true) -> void:
	if on == _hud_visible:
		return
	_hud_visible = on
	var t := create_tween().set_parallel(true)
	t.tween_property(_hud_root, "modulate:a", 1.0 if on else 0.0, 0.6)
	t.tween_property(_clock, "position:y", 34.0 if on else -40.0, 0.7).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)

#endregion


## Player's "screen effects" preference (front desk), 0..1. Transitions such
## as the midnight wipe are not scaled; shakes, flashes and glitches are.
func _strength() -> float:
	var settings := get_node_or_null(^"/root/Settings")
	return clampf(float(settings.get(&"screen_effects")), 0.0, 1.0) if settings else 1.0


func _process(delta: float) -> void:
	var gs := get_node_or_null(^"/root/GameState")
	if gs == null:
		return
	var enc: float = gs.encroachment
	var target := {
		"vignette": 0.2 + (0.14 if gs.is_wonderland else 0.0) + enc * 0.005,
		"aberration": enc * 0.07,
		"grain": 0.022 + enc * 0.0007,
		"tint_amount": 0.14 if gs.is_wonderland else 0.0,
		"saturation": (1.0 - enc * 0.0025) * float(_mood.get("sat", 1.0)),
		"mood_amount": float(_mood.get("amount", 0.0)),
		"mood_vignette": float(_mood.get("vig_amount", 0.0)),
	}
	var a := clampf(delta * 1.6, 0.0, 1.0)
	_mood_tint = _mood_tint.lerp(_mood.get("tint", Color.WHITE), a)
	_mood_vig_col = _mood_vig_col.lerp(_mood.get("vig", Color(0.03, 0.0, 0.05)), a)
	_post_mat.set_shader_parameter("mood_tint", _mood_tint)
	_post_mat.set_shader_parameter("mood_vignette_color", _mood_vig_col)
	for k in target:
		_p[k] = lerpf(_p[k], target[k], clampf(delta * (1.6 if k.begins_with("mood") else 2.5), 0.0, 1.0))
		_post_mat.set_shader_parameter(k, _p[k])
	var danger: float = _clock.danger
	_pulse = _clock._heartbeat() * danger * 0.55 if danger > 0.0 else 0.0
	_post_mat.set_shader_parameter("pulse", _pulse)
	_post_mat.set_shader_parameter("glitch", _glitch)


func _set_wipe(v: float) -> void:
	_wipe_mat.set_shader_parameter("progress", v)


func _layout() -> CanvasLayer:
	var dialogic := get_node_or_null(^"/root/Dialogic")
	if dialogic and dialogic.Styles.has_active_layout_node():
		var n: Node = dialogic.Styles.get_layout_node()
		return n as CanvasLayer
	return null


## A jump back this large is a new night (GameState.start_night / reset_night),
## not the clock tower's rewind: the clock snaps to 00:00 instead of unwinding.
const NEW_NIGHT_JUMP := -120


func _on_minute_changed(minute: int, delta: int) -> void:
	var new_night := delta <= NEW_NIGHT_JUMP
	_clock.set_minute(minute, _hud_visible and not new_night)
	# every night starts calm: the crimson 05:30 state belongs to one night only
	if minute < GameState.WARNING_MINUTE and _clock.danger > 0.0:
		if _danger_tween:
			_danger_tween.kill()
		_clock.reset_danger()
		_warning.modulate.a = 0.0
	if delta > 0 and _hud_visible:  # negative deltas are announced by rewind()
		_float_text(tr("ui/time_passed") % delta)


func _on_wonderland_changed(active: bool) -> void:
	show_hud(active)


func _on_dawn_warning(minutes_left: int) -> void:
	var t := create_tween().set_parallel(true)
	_danger_tween = t
	t.tween_property(_clock, "danger", 1.0, 1.2)
	_warning.text = tr("ui/dawn_warning") % minutes_left
	_warning.modulate.a = 0.0
	t.tween_property(_warning, "modulate:a", 1.0, 0.5)
	t.chain().tween_interval(2.6)
	t.chain().tween_property(_warning, "modulate:a", 0.0, 0.8)


func _on_stat_changed(stat: StringName, _value: int, delta: int) -> void:
	if stat == &"encroachment" and delta > 0:
		glitch(0.25 + delta * 0.08, 0.45)


func _float_text(s: String) -> void:
	var l := Label.new()
	l.text = s
	l.add_theme_color_override(&"font_color", Color(1.0, 0.86, 0.55))
	l.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override(&"shadow_offset_y", 2)
	l.add_theme_font_size_override(&"font_size", 26)
	var locale := get_node_or_null(^"/root/Locale")
	if locale:
		l.add_theme_font_override(&"font", locale.body_font)
	l.position = _clock.position + Vector2(-150, 96)
	_hud_root.add_child(l)
	var t := create_tween().set_parallel(true)
	t.tween_property(l, "position:y", l.position.y - 46, 1.4).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	t.tween_property(l, "modulate:a", 0.0, 0.6).set_delay(0.9)
	t.chain().tween_callback(l.queue_free)


func _build_post() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	layer.name = "Post"
	add_child(layer)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_post_mat = ShaderMaterial.new()
	_post_mat.shader = POST_SHADER
	rect.material = _post_mat
	layer.add_child(rect)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 60
	layer.name = "HUD"
	add_child(layer)
	_hud_root = Control.new()
	_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.modulate.a = 0.0
	layer.add_child(_hud_root)
	_clock = NightClock.new()
	_clock.position = Vector2(1920 - 220 - 40, -40)   # re-anchored to the right edge in _place_hud()
	_hud_root.add_child(_clock)
	_warning = Label.new()
	_warning.position = Vector2(1920 - 760, 214)
	_warning.size = Vector2(700, 40)
	_warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_warning.add_theme_color_override(&"font_color", Color(1.0, 0.55, 0.55))
	_warning.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0.85))
	_warning.add_theme_constant_override(&"shadow_offset_y", 2)
	_warning.add_theme_font_size_override(&"font_size", 28)
	var locale := get_node_or_null(^"/root/Locale")
	if locale:
		_warning.add_theme_font_override(&"font", locale.body_font)
		locale.locale_changed.connect(func(_c: String) -> void: _warning.add_theme_font_override(&"font", locale.body_font))
	_warning.modulate.a = 0.0
	_hud_root.add_child(_warning)
	_hud_root.resized.connect(_place_hud)
	_place_hud.call_deferred()


func _build_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 70
	layer.name = "Overlay"
	add_child(layer)
	_overlay_layer = layer
	_wipe = TextureRect.new()
	_wipe.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wipe.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_wipe.stretch_mode = TextureRect.STRETCH_SCALE
	_wipe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wipe_mat = ShaderMaterial.new()
	_wipe_mat.shader = WIPE_SHADER
	_wipe.material = _wipe_mat
	_wipe.visible = false
	layer.add_child(_wipe)
	_flash = ColorRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.color = Color(1, 1, 1, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_flash)
	_sparkles = CPUParticles2D.new()
	_sparkles.emitting = false
	_sparkles.one_shot = true
	_sparkles.amount = 90
	_sparkles.lifetime = 1.8
	_sparkles.explosiveness = 0.75
	_sparkles.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_sparkles.emission_sphere_radius = 60.0
	_sparkles.direction = Vector2(0, -1)
	_sparkles.spread = 180.0
	_sparkles.initial_velocity_min = 160.0
	_sparkles.initial_velocity_max = 520.0
	_sparkles.gravity = Vector2(0, 120)
	_sparkles.damping_min = 40.0
	_sparkles.damping_max = 90.0
	_sparkles.scale_amount_min = 2.0
	_sparkles.scale_amount_max = 6.0
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	ramp.colors = PackedColorArray([Color(1.0, 0.92, 0.7, 1.0), Color(0.86, 0.6, 1.0, 0.8), Color(0.6, 0.4, 1.0, 0.0)])
	_sparkles.color_ramp = ramp
	layer.add_child(_sparkles)


## Keep the clock in the top-right corner of the (possibly widened) stage and the
## dawn warning right under it, clear of the choice cards below (choice ROW_Y).
func _place_hud() -> void:
	var w := _hud_root.size.x if _hud_root.size.x > 0.0 else 1920.0
	_clock.position = Vector2(w - _clock.size.x - 40.0, -40.0)
	_warning.position = Vector2(w - 760.0, 214.0)
