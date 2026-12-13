@tool
extends DialogicPortrait
## Half-body character portrait.
##
## - Expression changes of the same character cross-fade inside this scene
##   instead of swapping scenes, with an optional reaction move ("hop",
##   "shake", "drop", "flash", "lean").
## - Non-speaking characters are dimmed and pushed back a little.
## - Optional face overlays: `blink_image` (eyes closed) and `talk_image`
##   (mouth open), drawn at the same canvas size as `image`, transparent
##   elsewhere. The portrait blinks on its own and flaps its mouth while its
##   line is being revealed.
## - Reacts on its own to GameState (affection up → small hop + heart cue).
## - Living sprite (shaders/living_portrait.gdshader): the untouched illustration
##   breathes, looks around, nods when it starts to speak and picks up the
##   room's light and rim light. Motion follows each character's temperament
##   (PROFILES) and scales with Settings.screen_effects (0 = still).

@export_group("Main")
@export_file("*.png", "*.webp") var image := ""
@export_file("*.png", "*.webp") var blink_image := ""
@export_file("*.png", "*.webp") var talk_image := ""
## Expression patch drawn over `image` (sprite dicing: only the changed face
## area is stored per expression). Positions are in `image` pixel coordinates.
@export_file("*.png", "*.webp") var patch_image := ""
@export var patch_pos := Vector2.ZERO
## Cropped overlay positions; (-1, -1) = overlay covers the whole canvas.
@export var blink_pos := Vector2(-1, -1)
@export var talk_pos := Vector2(-1, -1)
## Move played when this expression appears: "", "hop", "shake", "drop", "flash", "lean"
@export var reaction := ""

const LIVING_SHADER := preload("res://shaders/living_portrait.gdshader")

## Per character: pivots in sprite pixels (1152×1536 art) and temperament.
## breath: px lift; period: s; look: max head turn (px) / roll (deg);
## look_every: s between new gaze targets; glance: chance of a quick glance;
## follow: spring stiffness of the head (lower = lazier).
const PROFILES := {
	"char_rete": {"neck": Vector2(576, 440), "shoulder_y": 560.0, "waist_y": 1180.0, "head_r": 170.0,
		"breath": 4.0, "period": 4.6, "look_px": 7.0, "roll_deg": 1.6, "look_every": Vector2(3.0, 6.5),
		"glance": 0.12, "follow": 3.2, "tilt_bias": 0.5},   # slow, a little too still; tilts his head
	"char_graves": {"neck": Vector2(588, 390), "shoulder_y": 450.0, "waist_y": 1150.0, "head_r": 150.0,
		"breath": 2.6, "period": 4.2, "look_px": 4.0, "roll_deg": 0.7, "look_every": Vector2(3.5, 7.0),
		"glance": 0.3, "follow": 5.0, "tilt_bias": 0.0},    # contained; quick sideways glances
	"char_seth": {"neck": Vector2(531, 430), "shoulder_y": 470.0, "waist_y": 1150.0, "head_r": 150.0,
		"breath": 3.6, "period": 3.8, "look_px": 9.0, "roll_deg": 2.2, "look_every": Vector2(2.2, 4.5),
		"glance": 0.2, "follow": 4.2, "tilt_bias": -0.6},   # showman: bigger, livelier
}
const DEFAULT_PROFILE := {"neck": Vector2(576, 430), "shoulder_y": 520.0, "waist_y": 1150.0, "head_r": 160.0,
	"breath": 3.0, "period": 4.2, "look_px": 5.0, "roll_deg": 1.0, "look_every": Vector2(3.0, 6.0),
	"glance": 0.15, "follow": 4.0, "tilt_bias": 0.0}

const FADE_TIME := 0.22
const DIM_COLOR := Color(0.52, 0.5, 0.6, 1.0)
const DIM_SCALE := 0.985
const BLINK_TIME := 0.11
const TALK_FLAP := 0.1

## Variables prefixed with `state_` are copied by Dialogic to the next portrait
## of the same scene.
var state_highlighted := true

var _rig: Node2D
var _base: Sprite2D
var _prev: Sprite2D
var _blink: Sprite2D
var _talk: Sprite2D
var _patch: Sprite2D
var _prev_patch: Sprite2D
var _has_shown := false
var _talking := false
var _blink_timer := 0.0
var _talk_timer := 0.0
var _fade_tween: Tween
var _move_tween: Tween
var _dim_tween: Tween


func _ready() -> void:
	_ready_nodes()
	if Engine.is_editor_hint():
		return
	_rig.modulate = Color.WHITE if state_highlighted else DIM_COLOR
	_blink_timer = randf_range(1.5, 4.0)
	var dialogic := get_node_or_null(^"/root/Dialogic")
	if dialogic:
		dialogic.Text.text_started.connect(_on_text_started)
		dialogic.Text.text_finished.connect(_on_text_finished)
	var gs := get_node_or_null(^"/root/GameState")
	if gs:
		gs.affection_changed.connect(_on_affection_changed)


func _should_do_portrait_update(passed_character: DialogicCharacter, _portrait: String) -> bool:
	# Same character → stay in this scene and cross-fade the expression.
	return character != null and passed_character == character


func _update_portrait(passed_character: DialogicCharacter, passed_portrait: String) -> void:
	var changed := _has_shown and passed_portrait != portrait
	apply_character_and_portrait(passed_character, passed_portrait)
	if _base == null:
		_ready_nodes()
	_setup_living()
	_apply_profile()
	var new_tex: Texture2D = _load_tex(image)
	var new_patch: Texture2D = _load_tex(patch_image)
	if changed and _base.texture != null and not Engine.is_editor_hint() \
			and (new_tex != _base.texture or new_patch != _patch.texture):
		_crossfade_to(new_tex, new_patch)
	else:
		_set_tex(_base, new_tex)
		_base.modulate.a = 1.0
		_place(_patch, new_patch, patch_pos)
		_patch.modulate.a = 1.0
	_place(_blink, _load_tex(blink_image), blink_pos)
	_place(_talk, _load_tex(talk_image), talk_pos)
	_blink.visible = false
	_talk.visible = false
	set_meta("texture_holder_node", _base)
	if _has_shown and not Engine.is_editor_hint():
		play_reaction(reaction)
	_has_shown = true


func _get_covered_rect() -> Rect2:
	if _base == null or _base.texture == null:
		return Rect2()
	return Rect2(_base.position, _base.texture.get_size())


func _highlight() -> void:
	state_highlighted = true
	_tween_dim(Color.WHITE, Vector2.ONE)


func _unhighlight() -> void:
	state_highlighted = false
	_tween_dim(DIM_COLOR, Vector2.ONE * DIM_SCALE)


func _set_mirror(is_mirrored: bool) -> void:
	for s in [_base, _prev, _blink, _talk, _patch, _prev_patch]:
		if s:
			s.flip_h = is_mirrored


## Camera push-in: scale the rig about the face so it fills more of the frame.
## amount 1.0 = normal framing.
var _closeup_tween: Tween
func set_closeup(amount: float, time := 0.45) -> void:
	if _rig == null or _base == null or _base.texture == null:
		return
	if _closeup_tween:
		_closeup_tween.kill()
	_closeup_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_closeup_tween.tween_property(self, "closeup_amount", amount, time)


## Zoom factor about the face (rig-local pivot), plus a small drop so the eyes
## settle on the upper third instead of staying at the same height.
var closeup_amount := 1.0:
	set(k):
		closeup_amount = k
		if _rig == null or _base == null or _base.texture == null:
			return
		var r := _base.transform * _base.get_rect()
		var face := Vector2(r.position.x + r.size.x * 0.5, r.position.y + r.size.y * 0.2)
		_closeup_offset = face * (1.0 - k) + Vector2(0.0, r.size.y * 0.1 * (k - 1.0))
		_apply_rig_scale()
		_rig.position = _closeup_offset
var _closeup_offset := Vector2.ZERO
## Speaker highlight scale (1.0 or DIM_SCALE); combined with the close-up.
var _dim_scale := 1.0:
	set(v):
		_dim_scale = v
		_apply_rig_scale()


func _apply_rig_scale() -> void:
	if _rig:
		_rig.scale = Vector2.ONE * closeup_amount * _dim_scale


## Short body-language move. Also callable from timelines through
## `do Portraits.react("char_rabbit", "hop")` style helpers.
func play_reaction(kind: String) -> void:
	if kind.is_empty() or _rig == null:
		return
	if _move_tween:
		_move_tween.kill()
	_rig.position = _closeup_offset
	_rig.rotation = 0.0
	_move_tween = create_tween()
	match kind:
		"hop":
			_move_tween.tween_property(_rig, "position:y", _closeup_offset.y + -26.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_move_tween.tween_property(_rig, "position:y", _closeup_offset.y + 0.0, 0.22).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		"shake":
			for i in 6:
				_move_tween.tween_property(_rig, "position:x", _closeup_offset.x + (12.0 if i % 2 == 0 else -12.0) * (1.0 - i / 6.0), 0.04)
			_move_tween.tween_property(_rig, "position:x", _closeup_offset.x + 0.0, 0.05)
		"drop":
			_move_tween.tween_property(_rig, "position:y", _closeup_offset.y + 14.0, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			_move_tween.tween_property(_rig, "position:y", _closeup_offset.y + 0.0, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		"lean":
			_move_tween.tween_property(_rig, "position:x", _closeup_offset.x + 22.0, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			_move_tween.parallel().tween_property(_rig, "rotation", deg_to_rad(1.2), 0.25)
			_move_tween.tween_property(_rig, "position:x", _closeup_offset.x + 0.0, 0.5).set_trans(Tween.TRANS_SINE)
			_move_tween.parallel().tween_property(_rig, "rotation", 0.0, 0.5)
		"flash":
			var fx := get_node_or_null(^"/root/ScreenFX")
			if fx:
				fx.glitch(0.7, 0.55)
				fx.flash(Color(0.75, 0.05, 0.15), 0.3, 0.45)
			_move_tween.tween_property(_rig, "modulate", Color(1.6, 0.55, 0.6), 0.05)
			_move_tween.tween_property(_rig, "modulate", Color.WHITE if state_highlighted else DIM_COLOR, 0.45)
			_move_tween.parallel().tween_property(_rig, "scale", Vector2.ONE * 1.02 * closeup_amount * _dim_scale, 0.05)
			_move_tween.tween_property(_rig, "scale", Vector2.ONE * closeup_amount * _dim_scale, 0.3)


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _blink == null:
		return
	_live(delta)
	if _blink.texture:
		_blink_timer -= delta
		if _blink_timer <= 0.0:
			if _blink.visible:
				_blink.visible = false
				# occasional double blink
				_blink_timer = 0.12 if randf() < 0.15 else randf_range(2.4, 5.5)
			else:
				_blink.visible = true
				_blink_timer = BLINK_TIME
	if _talk.texture and _talking:
		_talk_timer -= delta
		if _talk_timer <= 0.0:
			_talk.visible = not _talk.visible
			_talk_timer = TALK_FLAP * randf_range(0.8, 1.3)


func _crossfade_to(new_tex: Texture2D, new_patch: Texture2D = null) -> void:
	if _fade_tween:
		_fade_tween.kill()
	var old_patch := _patch.texture
	var old_patch_pos := _patch.position
	_fade_tween = create_tween().set_parallel(true)
	if new_tex != _base.texture:
		# different body: fade the whole old figure (body + its patch) out
		_set_tex(_prev, _base.texture)
		_prev.modulate.a = 1.0
		_prev.visible = true
		_set_tex(_base, new_tex)
		_base.modulate.a = 0.0
		_fade_tween.tween_property(_base, "modulate:a", 1.0, FADE_TIME).set_trans(Tween.TRANS_SINE)
		_fade_tween.tween_property(_prev, "modulate:a", 0.0, FADE_TIME * 1.2).set_trans(Tween.TRANS_SINE)
	# same body: only the face patch changes; the old one stays underneath the
	# fading-in new one so the default face never flashes through
	_prev_patch.texture = old_patch
	_prev_patch.centered = false
	_prev_patch.position = old_patch_pos
	_prev_patch.modulate.a = 1.0
	_prev_patch.visible = old_patch != null
	_place(_patch, new_patch, patch_pos)
	_patch.modulate.a = 0.0
	_fade_tween.tween_property(_patch, "modulate:a", 1.0, FADE_TIME).set_trans(Tween.TRANS_SINE)
	_fade_tween.tween_property(_prev_patch, "modulate:a", 0.0, FADE_TIME * 1.3).set_trans(Tween.TRANS_SINE)
	_fade_tween.chain().tween_callback(func():
		_prev.visible = false
		_prev_patch.visible = false)


func _tween_dim(color: Color, scale_to: Vector2) -> void:
	if _rig == null or Engine.is_editor_hint():
		return
	if _dim_tween:
		_dim_tween.kill()
	_dim_tween = create_tween().set_parallel(true)
	_dim_tween.tween_property(_rig, "modulate", color, 0.18)
	_dim_tween.tween_property(self, "_dim_scale", scale_to.x, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _on_text_started(info: Dictionary) -> void:
	_talking = info.get("character") == character and character != null
	_talk_timer = 0.0
	if _talking:
		_nod = 1.0                       # small nod as the line begins
		_beat_timer = randf_range(0.35, 0.75)
		var fx := get_node_or_null(^"/root/ScreenFX")
		if fx and fx.has_method(&"set_mood"):
			fx.set_mood(portrait)
		# the camera leans a little towards whoever speaks
		var vw: float = get_viewport().get_visible_rect().size.x
		if vw > 0.0 and _rig:
			LivingBackground.focus_x = clampf((_rig.global_position.x - vw * 0.5) / (vw * 0.5), -1.0, 1.0)


func _on_text_finished(_info: Dictionary) -> void:
	_talking = false
	if _talk:
		_talk.visible = false


func _on_affection_changed(character_id: StringName, _value: int, delta: int) -> void:
	if character == null or delta <= 0:
		return
	if character.get_identifier() == String(character_id):
		play_reaction("hop")


#region living sprite
var _mat: ShaderMaterial
var _prof: Dictionary = DEFAULT_PROFILE
var _t := 0.0
var _phase := 0.0
var _look := Vector2.ZERO          # current (x: turn px, y: roll deg)
var _look_v := Vector2.ZERO
var _look_target := Vector2.ZERO
var _look_timer := 0.0
var _nod := 0.0                     # 1 → 0 decaying nod impulse
var _nod_y := 0.0
var _nod_v := 0.0
var _beat_timer := 0.0
var _light := {"tint": Color.WHITE, "tint_amount": 0.0, "rim": Color.WHITE, "rim_amount": 0.0, "rim_dir": Vector2(-0.7, -0.7)}


func _setup_living() -> void:
	if _mat != null:
		return
	_mat = ShaderMaterial.new()
	_mat.shader = LIVING_SHADER
	for sp in [_base, _prev]:
		sp.material = _mat
	_phase = randf() * TAU
	_look_timer = randf_range(0.5, 2.0)


func _apply_profile() -> void:
	var id := character.get_identifier() if character else ""
	_prof = PROFILES.get(id, DEFAULT_PROFILE)
	if _mat:
		_mat.set_shader_parameter("neck", _prof.neck)
		_mat.set_shader_parameter("shoulder_y", _prof.shoulder_y)
		_mat.set_shader_parameter("waist_y", _prof.waist_y)
		_mat.set_shader_parameter("head_r", _prof.head_r)


func _motion_scale() -> float:
	var settings := get_node_or_null(^"/root/Settings")
	return clampf(float(settings.get(&"screen_effects")), 0.0, 1.0) if settings else 1.0


func _live(delta: float) -> void:
	if _mat == null:
		return
	var k := _motion_scale()
	_t += delta
	# breathing: in 40 % of the period, out 60 %, smooth
	var period: float = _prof.period
	var ph := fmod(_t + _phase, period) / period
	var b := sin(ph / 0.4 * PI * 0.5) if ph < 0.4 else cos((ph - 0.4) / 0.6 * PI * 0.5)
	b = b * b
	# looking around: new targets now and then, sometimes a quick glance; the
	# head follows on a spring so it never moves in lockstep with the body
	_look_timer -= delta
	if _look_timer <= 0.0:
		var glance: bool = randf() < float(_prof.glance)
		var lx: float = _prof.look_px * randf_range(-1.0, 1.0)
		var roll: float = _prof.roll_deg * (randf_range(-1.0, 1.0) * 0.6 + float(_prof.tilt_bias) * 0.4)
		_look_target = Vector2(lx, roll)
		var every: Vector2 = _prof.look_every
		_look_timer = randf_range(0.5, 1.0) if glance else randf_range(every.x, every.y)
		if glance:
			_look_target.x = signf(lx) * float(_prof.look_px)
	var stiff: float = _prof.follow
	_look_v += (_look_target - _look) * stiff * stiff * delta
	_look_v *= exp(-2.0 * stiff * delta)
	_look += _look_v * delta
	# nod: when speaking starts, then small beats while the line is revealed
	if _talking:
		_beat_timer -= delta
		if _beat_timer <= 0.0:
			_nod = maxf(_nod, 0.35)
			_beat_timer = randf_range(0.35, 0.75)
	var nod_target := _nod * 5.0
	_nod = move_toward(_nod, 0.0, delta * 5.0)
	_nod_v += (nod_target - _nod_y) * 180.0 * delta
	_nod_v *= exp(-16.0 * delta)
	_nod_y += _nod_v * delta
	_mat.set_shader_parameter("breath", b * float(_prof.breath) * k)
	_mat.set_shader_parameter("head_roll", deg_to_rad(_look.y) * k)
	_mat.set_shader_parameter("head_shift", Vector2(_look.x, _nod_y + b * float(_prof.breath) * 0.15) * k)
	# the room's light (set by the living background)
	var bg_light: Dictionary = LivingBackground.current_light if LivingBackground.current_light else {}
	for key in _light:
		if bg_light.has(key):
			var want = bg_light[key]
			var cur = _light[key]
			var a := clampf(delta * 2.0, 0.0, 1.0)
			_light[key] = lerp(cur, want, a)
	_mat.set_shader_parameter("light_tint", _light.tint)
	_mat.set_shader_parameter("light_tint_amount", _light.tint_amount)
	_mat.set_shader_parameter("rim_color", _light.rim)
	_mat.set_shader_parameter("rim_amount", _light.rim_amount)
	_mat.set_shader_parameter("rim_dir", _light.rim_dir)
#endregion


func _ready_nodes() -> void:
	_rig = $Rig
	_base = $Rig/Base
	_prev = $Rig/Prev
	_blink = $Rig/Blink
	_talk = $Rig/Talk
	if _patch == null:
		# draw order: Prev, PrevPatch, Base, Patch, Blink, Talk
		_prev_patch = Sprite2D.new()
		_prev_patch.name = "PrevPatch"
		_prev_patch.visible = false
		_rig.add_child(_prev_patch)
		_rig.move_child(_prev_patch, _prev.get_index() + 1)
		_patch = Sprite2D.new()
		_patch.name = "Patch"
		_rig.add_child(_patch)
		_rig.move_child(_patch, _base.get_index() + 1)


func _load_tex(path: String) -> Texture2D:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	return load(path)


## Place a cropped layer at `pos` (pixels of the full canvas). pos (-1, -1)
## means the layer is a full-canvas image like the base.
func _place(sprite: Sprite2D, tex: Texture2D, pos: Vector2) -> void:
	sprite.texture = tex
	sprite.centered = false
	if tex == null:
		return
	if pos.x < 0.0 or _base.texture == null:
		sprite.position = tex.get_size() * Vector2(-0.5, -1.0)
	else:
		sprite.position = _base.texture.get_size() * Vector2(-0.5, -1.0) + pos


## Full expression image (body + patch) for effects such as the cut-in.
static func compose_expression(base: Texture2D, patch: Texture2D, pos: Vector2) -> Texture2D:
	if patch == null:
		return base
	var img := base.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var p := patch.get_image()
	if p.is_compressed():
		p.decompress()
	p.convert(Image.FORMAT_RGBA8)
	img.blend_rect(p, Rect2i(Vector2i.ZERO, p.get_size()), Vector2i(pos))
	return ImageTexture.create_from_image(img)


## Sprites are anchored bottom-center at the portrait root (Dialogic pivot).
func _set_tex(sprite: Sprite2D, tex: Texture2D) -> void:
	sprite.texture = tex
	sprite.centered = false
	if tex:
		sprite.position = tex.get_size() * Vector2(-0.5, -1.0)
