class_name LivingBackground
extends DialogicBackground
## Background scene used for every `[background arg="res://…"]` (set as Dialogic's
## default in ScreenFX). The picture itself is never altered: it is shown through
## shaders/living_background.gdshader, which only moves the camera and adds the
## room's light on top, plus a few dust motes where there is light to catch them.
##
## Each room's light also tints and rim-lights the characters standing in it
## (read by scenes/portraits/amour_portrait.gd from `current_light`).
## Everything scales with Settings.screen_effects (0 = still picture, light kept).

const SHADER := preload("res://shaders/living_background.gdshader")

## Per picture (file name without extension). Positions in UV (0..1).
const ROOMS := {
	# Room 707: the pale-pink standing lamp, morning light at the window.
	# "#evening", "#night", "#dawn" after the path pick a time of day (see TIMES).
	"bg_lodging": {
		"glow_a": [Vector2(0.38, 0.40), 0.14, Color(1.0, 0.55, 0.72), 0.16, 0.06],   # pos, r, colour, amount, breathing
		"glow_b": [Vector2(0.56, 0.36), 0.22, Color(0.75, 0.85, 1.0), 0.06, 0.0],
		"vignette": 0.25,
		"dust": 0,
		"light": {"tint": Color(1.0, 0.9, 0.93), "tint_amount": 0.18, "rim": Color(1.0, 0.62, 0.78), "rim_amount": 0.30, "rim_dir": Vector2(-0.8, -0.5)},
	},
	# B2 by day: the cell glass lit from inside, fluorescent tubes overhead
	"bg_lab_day": {
		"glow_a": [Vector2(0.5, 0.02), 0.30, Color(0.8, 0.95, 1.0), 0.10, 0.0],
		"glow_b": [Vector2(0.5, 0.45), 0.42, Color(0.7, 0.9, 1.0), 0.05, 0.03],
		"flicker": 0.04,
		"vignette": 0.3,
		"dust": 18,
		"light": {"tint": Color(0.86, 0.95, 1.0), "tint_amount": 0.22, "rim": Color(0.75, 0.95, 1.0), "rim_amount": 0.32, "rim_dir": Vector2(0.0, -1.0)},
	},
	# B2 at night: one pale cone of light in the dark observation room
	"bg_lab_night": {
		"cone": [Vector4(0.48, 0.03, 0.15, 0.83), Color(0.8, 0.92, 1.0), 0.07],
		"flicker": 0.25,
		"vignette": 0.45,
		"dust": 26,
		"dust_cone": true,
		"light": {"tint": Color(0.74, 0.82, 0.95), "tint_amount": 0.35, "rim": Color(0.85, 0.95, 1.0), "rim_amount": 0.55, "rim_dir": Vector2(0.0, -1.0)},
	},
	# The director's study: daylight through the window behind the bench
	"bg_study": {
		"rays": [0.25, 2.2, Vector2(0.95, -0.05), Color(1.0, 0.98, 0.9)],   # amount, angle, from, colour
		"vignette": 0.22,
		"dust": 22,
		"light": {"tint": Color(0.92, 0.97, 1.0), "tint_amount": 0.15, "rim": Color(1.0, 0.98, 0.9), "rim_amount": 0.45, "rim_dir": Vector2(0.8, -0.6)},
	},
	# The lobby: grey daylight through the glass wall
	"bg_lobby": {
		"glow_a": [Vector2(0.75, 0.15), 0.35, Color(0.95, 0.98, 1.0), 0.06, 0.0],
		"vignette": 0.18,
		"dust": 0,
		"light": {"tint": Color(0.9, 0.95, 1.0), "tint_amount": 0.12, "rim": Color(0.92, 0.97, 1.0), "rim_amount": 0.35, "rim_dir": Vector2(0.9, -0.4)},
	},
}
# --- photographs from Pixabay (Pixabay Content License), see CREDITS.md ---
const ROOMS_PHOTO := {
	# the institute lift: warm downlight on brushed steel
	"bg_elevator": {
		"glow_a": [Vector2(0.5, -0.05), 0.45, Color(1.0, 0.85, 0.65), 0.08, 0.0],
		"flicker": 0.03,
		"vignette": 0.35,
		"light": {"tint": Color(1.0, 0.9, 0.78), "tint_amount": 0.2, "rim": Color(1.0, 0.86, 0.66), "rim_amount": 0.35, "rim_dir": Vector2(0.0, -1.0)},
	},
	# B2 corridor: half the tubes dead, a window that shouldn't exist at the end
	"bg_b2_corridor": {
		"glow_a": [Vector2(0.58, 0.61), 0.10, Color(0.85, 0.95, 1.0), 0.10, 0.04],
		"glow_b": [Vector2(0.6, 0.32), 0.30, Color(0.8, 0.92, 1.0), 0.05, 0.0],
		"flicker": 0.3,
		"vignette": 0.4,
		"dust": 16,
		"light": {"tint": Color(0.74, 0.82, 0.95), "tint_amount": 0.38, "rim": Color(0.85, 0.95, 1.0), "rim_amount": 0.5, "rim_dir": Vector2(0.0, -1.0)},
	},
	# the tram stop in Ashford's fog: the fog itself slowly breathes
	"bg_tram_stop": {
		"glow_a": [Vector2(0.62, 0.42), 0.55, Color(1.0, 0.98, 0.95), 0.06, 0.08],
		"vignette": 0.12,
		"light": {"tint": Color(0.95, 0.95, 1.0), "tint_amount": 0.15, "rim": Color(1.0, 1.0, 1.0), "rim_amount": 0.45, "rim_dir": Vector2(0.9, -0.3)},
	},
	# the restaurant at the end of the pier: paper lanterns on the tables
	"bg_pier_restaurant": {
		"glow_a": [Vector2(0.43, 0.6), 0.07, Color(1.0, 0.8, 0.4), 0.14, 0.12],
		"glow_b": [Vector2(0.64, 0.62), 0.07, Color(1.0, 0.8, 0.4), 0.12, 0.0],
		"flicker": 0.08,
		"vignette": 0.35,
		"light": {"tint": Color(1.0, 0.82, 0.62), "tint_amount": 0.3, "rim": Color(1.0, 0.75, 0.4), "rim_amount": 0.5, "rim_dir": Vector2(0.3, 0.9)},
	},
	# the harbour at night: sodium lights on the water
	"bg_harbor_night": {
		"glow_a": [Vector2(0.55, 0.5), 0.35, Color(1.0, 0.7, 0.45), 0.05, 0.05],
		"vignette": 0.3,
		"light": {"tint": Color(0.8, 0.85, 1.0), "tint_amount": 0.3, "rim": Color(1.0, 0.72, 0.48), "rim_amount": 0.45, "rim_dir": Vector2(1.0, 0.0)},
	},
	# the staff canteen: daylight from the tall windows on the left
	"bg_cafeteria": {
		"glow_a": [Vector2(0.43, 0.3), 0.3, Color(0.9, 0.95, 1.0), 0.05, 0.0],
		"vignette": 0.15,
		"dust": 12,
		"light": {"tint": Color(1.0, 0.97, 0.93), "tint_amount": 0.1, "rim": Color(1.0, 1.0, 0.95), "rim_amount": 0.35, "rim_dir": Vector2(-0.8, -0.4)},
	},
}
## Time of day: `[background arg="res://assets/bg/bg_lodging.webp#night"]`.
## Keys override the room's own (lights, character light); "grade" darkens and
## tints the picture, "window" darkens the glass ([rect, colour, amount]).
const TIMES := {
	"bg_lodging": {
		# lights not yet on: the last of the daylight, the room going grey
		"evening": {"grade": [Color(0.55, 0.5, 0.62), 0.85], "window": [Vector4(0.433, 0.2, 0.662, 0.545), Color(0.55, 0.38, 0.45), 0.75],
			"glow_a": [Vector2(0.38, 0.40), 0.14, Color(1.0, 0.55, 0.72), 0.05, 0.0],
			"glow_b": [Vector2(0.56, 0.36), 0.25, Color(1.0, 0.6, 0.5), 0.08, 0.0],
			"vignette": 0.4,
			"light": {"tint": Color(0.72, 0.66, 0.8), "tint_amount": 0.45, "rim": Color(1.0, 0.65, 0.6), "rim_amount": 0.35, "rim_dir": Vector2(0.6, -0.6)}},
		# only the pink lamp is on
		"night": {"grade": [Color(0.26, 0.27, 0.4), 1.0], "window": [Vector4(0.433, 0.2, 0.662, 0.545), Color(0.04, 0.06, 0.14), 0.95],
			"glow_a": [Vector2(0.38, 0.40), 0.26, Color(1.0, 0.5, 0.68), 0.30, 0.05],
			"glow_b": [Vector2(0.56, 0.45), 0.2, Color(1.0, 0.72, 0.45), 0.05, 0.0],   # streetlight through the window
			"vignette": 0.6,
			"light": {"tint": Color(0.55, 0.52, 0.72), "tint_amount": 0.55, "rim": Color(1.0, 0.55, 0.75), "rim_amount": 0.65, "rim_dir": Vector2(-0.9, -0.3)}},
		# grey rainy morning before anyone is up
		"dawn": {"grade": [Color(0.7, 0.75, 0.85), 0.8], "window": [Vector4(0.433, 0.2, 0.662, 0.545), Color(0.6, 0.66, 0.78), 0.6],
			"glow_a": [Vector2(0.38, 0.40), 0.14, Color(1.0, 0.55, 0.72), 0.06, 0.0],
			"glow_b": [Vector2(0.56, 0.36), 0.25, Color(0.75, 0.85, 1.0), 0.06, 0.0],
			"vignette": 0.35,
			"light": {"tint": Color(0.82, 0.86, 0.95), "tint_amount": 0.3, "rim": Color(0.85, 0.9, 1.0), "rim_amount": 0.4, "rim_dir": Vector2(0.4, -0.8)}},
	},
}
const NEUTRAL_LIGHT := {"tint": Color.WHITE, "tint_amount": 0.0, "rim": Color.WHITE, "rim_amount": 0.0, "rim_dir": Vector2(-0.7, -0.7)}

static var current_light: Dictionary = NEUTRAL_LIGHT
## Leaning towards the speaker: -1 (left) .. 1 (right), set by ScreenFX.
static var focus_x := 0.0

var _rect: TextureRect
var _mat: ShaderMaterial
var _room: Dictionary = {}
var _t := 0.0
var _is_cg := false
var _seed := 0.0
var _focus := 0.0
var _flick := 1.0
var _flick_timer := 0.0
var _dust: CPUParticles2D


func _ready() -> void:
	_rect = TextureRect.new()
	_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_rect.material = _mat
	add_child(_rect)
	_seed = randf() * 100.0


func _update_background(argument: String, _time: float) -> void:
	var time_of_day := ""
	if argument.contains("#"):
		time_of_day = argument.get_slice("#", 1)
		argument = argument.get_slice("#", 0)
	if not argument.begins_with("res://") or not ResourceLoader.exists(argument):
		_rect.texture = null
		_rect.visible = false
		current_light = NEUTRAL_LIGHT
		return
	_rect.visible = true
	_rect.texture = load(argument)
	var key := argument.get_file().get_basename()
	_room = ROOMS.get(key, ROOMS_PHOTO.get(key, {})).duplicate()
	_is_cg = key.begins_with("cg_")   # event CGs keep their framing: no lean toward a speaker
	var times: Dictionary = TIMES.get(key, {})
	if times.has(time_of_day):
		_room.merge(times[time_of_day], true)
	current_light = _room.get("light", NEUTRAL_LIGHT)
	_apply_room()


func _should_do_background_update(_argument: String) -> bool:
	return false   # a new picture gets its own node, so the cross-fade keeps working


func _apply_room() -> void:
	for key in ["glow_a", "glow_b"]:
		var g: Array = _room.get(key, [])
		_mat.set_shader_parameter(key + "_amount", 0.0 if g.is_empty() else g[3])
		if not g.is_empty():
			_mat.set_shader_parameter(key + "_pos", g[0])
			_mat.set_shader_parameter(key + "_r", g[1])
			_mat.set_shader_parameter(key + "_col", g[2])
	var c: Array = _room.get("cone", [])
	_mat.set_shader_parameter("cone_amount", 0.0 if c.is_empty() else c[2])
	if not c.is_empty():
		_mat.set_shader_parameter("cone", c[0])
		_mat.set_shader_parameter("cone_col", c[1])
	var r: Array = _room.get("rays", [])
	_mat.set_shader_parameter("rays_amount", 0.0 if r.is_empty() else r[0])
	if not r.is_empty():
		_mat.set_shader_parameter("rays_angle", r[1])
		_mat.set_shader_parameter("rays_from", r[2])
		_mat.set_shader_parameter("rays_col", r[3])
	_mat.set_shader_parameter("vignette", _room.get("vignette", 0.0))
	var gr: Array = _room.get("grade", [])
	_mat.set_shader_parameter("grade_amount", 0.0 if gr.is_empty() else gr[1])
	if not gr.is_empty():
		_mat.set_shader_parameter("grade", gr[0])
	var w: Array = _room.get("window", [])
	_mat.set_shader_parameter("window_amount", 0.0 if w.is_empty() else w[2])
	if not w.is_empty():
		_mat.set_shader_parameter("window_rect", w[0])
		_mat.set_shader_parameter("window_col", w[1])
	_make_dust(int(_room.get("dust", 0)), bool(_room.get("dust_cone", false)))


func _make_dust(count: int, in_cone: bool) -> void:
	if _dust:
		_dust.queue_free()
		_dust = null
	if count <= 0:
		return
	var size := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1920, 1080)
	_dust = CPUParticles2D.new()
	_dust.amount = count
	_dust.lifetime = 14.0
	_dust.preprocess = 14.0
	_dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	if in_cone:
		_dust.position = Vector2(size.x * 0.49, size.y * 0.55)
		_dust.emission_rect_extents = Vector2(size.x * 0.17, size.y * 0.42)
	else:
		_dust.position = size * 0.5
		_dust.emission_rect_extents = size * 0.5
	_dust.direction = Vector2(0.3, -1.0)
	_dust.spread = 60.0
	_dust.gravity = Vector2.ZERO
	_dust.initial_velocity_min = 3.0
	_dust.initial_velocity_max = 10.0
	_dust.scale_amount_min = 1.2
	_dust.scale_amount_max = 3.0
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.0))
	grad.set_color(1, Color(1, 1, 1, 0.0))
	grad.add_point(0.25, Color(0.95, 0.98, 1.0, 0.35))
	grad.add_point(0.75, Color(0.95, 0.98, 1.0, 0.25))
	_dust.color_ramp = grad
	add_child(_dust)


func _motion_scale() -> float:
	var settings := get_node_or_null(^"/root/Settings")
	return clampf(float(settings.get(&"screen_effects")), 0.0, 1.0) if settings else 1.0


func _process(delta: float) -> void:
	if _mat == null:
		return
	var k := _motion_scale()
	_t += delta
	var t := _t + _seed
	# held camera: two slow, unrelated sways
	var drift := Vector2(sin(t * 0.21) * 0.6 + sin(t * 0.083 + 1.7) * 0.4,
			cos(t * 0.17) * 0.5 + sin(t * 0.061 + 0.4) * 0.5) * 0.0045 * k
	_focus = lerpf(_focus, focus_x, clampf(delta * 1.2, 0.0, 1.0))
	_mat.set_shader_parameter("drift", drift)
	_mat.set_shader_parameter("focus", Vector2(0.0 if _is_cg else _focus * 0.008 * k, 0.0))
	if _dust:
		_dust.visible = k > 0.0
	# light breathing and fluorescent flicker
	var g: Array = _room.get("glow_a", [])
	if not g.is_empty() and float(g[4]) > 0.0:
		_mat.set_shader_parameter("glow_a_amount", float(g[3]) * (1.0 + float(g[4]) * sin(t * 1.3) * 3.0 * k))
	var fl: float = _room.get("flicker", 0.0)
	if fl > 0.0:
		_flick_timer -= delta
		if _flick_timer <= 0.0:
			# mostly steady; now and then a stutter of 2-4 quick dips
			_flick = 1.0 - fl * randf_range(0.5, 1.0) * k if randf() < 0.3 else 1.0
			_flick_timer = randf_range(0.04, 0.09) if _flick < 1.0 else randf_range(1.5, 6.0)
		var c: Array = _room.get("cone", [])
		if not c.is_empty():
			_mat.set_shader_parameter("cone_amount", float(c[2]) * _flick)
		var gb: Array = _room.get("glow_b", [])
		if not gb.is_empty():
			_mat.set_shader_parameter("glow_b_amount", float(gb[3]) * _flick)
		_rect.self_modulate = Color(_flick * 0.04 + 0.96, _flick * 0.04 + 0.96, _flick * 0.04 + 0.96)
