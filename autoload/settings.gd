extends Node
## Player preferences ("프런트 데스크"). Persisted to user://settings.cfg and
## applied to Locale, Dialogic text/auto speed, audio buses and the window.
##
## UI code reads/writes the properties and calls save_settings(); every
## setter applies immediately and emits `changed(key, value)`.

signal changed(key: StringName, value: Variant)

const PATH := "user://settings.cfg"
const SECTION := "prefs"

## Bus names the volume settings drive. Missing buses are skipped.
const BUSES := {&"master_volume": "Master", &"bgm_volume": "BGM", &"sfx_volume": "SFX", &"voice_volume": "Voice"}

const DEFAULTS := {
	&"locale": "",              # "" = follow the OS on first boot
	&"text_speed": 1.0,         # 0.25 (slow) .. 3.0 (fast); 3.0 shows text instantly
	&"auto_delay": 1.2,         # seconds to wait after a line in auto mode
	&"master_volume": 0.9,
	&"bgm_volume": 0.75,
	&"sfx_volume": 0.85,
	&"voice_volume": 0.9,
	&"fullscreen": false,
	&"skip_unread": false,
	&"screen_effects": 1.0,     # 0..1 scales shake/glitch/flash strength (accessibility)
}

var _values := DEFAULTS.duplicate()


func _ready() -> void:
	_ensure_input_actions()
	load_settings()


## Dialogic's editor plugin normally writes `dialogic_default_action` into
## project.godot, but the plugin never runs in our headless/CI pipeline, so the
## action is registered here at startup (same events as the plugin's default).
func _ensure_input_actions() -> void:
	const ACTION := &"dialogic_default_action"
	if InputMap.has_action(ACTION):
		return
	InputMap.add_action(ACTION, 0.5)
	for key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_X]:
		var ev := InputEventKey.new()
		ev.keycode = key
		InputMap.action_add_event(ACTION, ev)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.device = -1
	InputMap.action_add_event(ACTION, click)
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	InputMap.action_add_event(ACTION, pad)


func get_value(key: StringName) -> Variant:
	return _values.get(key, DEFAULTS.get(key))


func set_value(key: StringName, value: Variant) -> void:
	if not DEFAULTS.has(key):
		push_warning("Settings: unknown key %s" % key)
		return
	if _values.get(key) == value:
		return
	_values[key] = value
	_apply(key)
	changed.emit(key, value)


func reset_to_defaults() -> void:
	for key in DEFAULTS:
		set_value(key, DEFAULTS[key])


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		for key in DEFAULTS:
			_values[key] = cfg.get_value(SECTION, String(key), DEFAULTS[key])
	apply_all()


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for key in _values:
		cfg.set_value(SECTION, String(key), _values[key])
	cfg.save(PATH)


func apply_all() -> void:
	for key in DEFAULTS:
		_apply(key)


func _apply(key: StringName) -> void:
	var v: Variant = _values[key]
	match key:
		&"locale":
			if String(v) != "":
				Locale.set_locale(String(v))
		&"text_speed":
			# Dialogic multiplies letter delays by this setting (smaller = faster).
			var speed := float(v)
			Dialogic.Settings.set(&"text_speed", 0.0 if speed >= 2.99 else 1.0 / maxf(speed, 0.05))
		&"auto_delay":
			Dialogic.Inputs.auto_advance.fixed_delay = float(v)
		&"skip_unread":
			# "skip unread" off = auto-skip stops at text not seen before
			Dialogic.History.visited_event_history_enabled = true
			Dialogic.Inputs.auto_skip.disable_on_unread_text = not bool(v)
		&"fullscreen":
			if DisplayServer.get_name() != "headless":
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if v else DisplayServer.WINDOW_MODE_WINDOWED)
		_:
			if BUSES.has(key):
				var bus := AudioServer.get_bus_index(BUSES[key])
				if bus >= 0:
					AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(float(v), 0.0001)))
					AudioServer.set_bus_mute(bus, float(v) <= 0.001)


## Convenience accessors for code that only reads.
var screen_effects: float:
	get: return float(get_value(&"screen_effects"))
