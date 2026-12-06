@tool
extends DialogicPortrait
## Hotel Amour half-body portrait.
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


func _on_text_finished(_info: Dictionary) -> void:
	_talking = false
	if _talk:
		_talk.visible = false


func _on_affection_changed(character_id: StringName, _value: int, delta: int) -> void:
	if character == null or delta <= 0:
		return
	if character.get_identifier() == String(character_id):
		play_reaction("hop")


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
