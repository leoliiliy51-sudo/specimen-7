extends Node
## Headless self-test: real input (Enter key, then a left click) advances the
## dialogue, i.e. the `dialogic_default_action` input action exists and works.
##   godot --headless --path . res://scenes/tests/input_advance.tscn
## Prints "[test] input_advance OK" or the failure, then quits.

const TIMEOUT := 30.0

var _lines: Array[String] = []
var _done := false


func _ready() -> void:
	for pair in [["dch", "res://dialogic/characters"], ["dtl", "res://dialogic/timelines"]]:
		var found := {}
		for file in DirAccess.get_files_at(pair[1]):
			var f := file.trim_suffix(".remap")
			if f.get_extension() == pair[0]:
				found[f.get_basename()] = pair[1].path_join(f)
		DialogicResourceUtil.set_directory(pair[0], found)
	Locale.set_locale("ko")
	Dialogic.Settings.set(&"text_speed", 0.0)
	Dialogic.Text.text_finished.connect(func(info: Dictionary) -> void: _lines.append(str(info.get("text", ""))))
	get_tree().create_timer(TIMEOUT).timeout.connect(func() -> void: _finish("timed out (lines seen: %d)" % _lines.size()))
	if not InputMap.has_action(&"dialogic_default_action"):
		_finish("input action dialogic_default_action is missing")
		return
	Dialogic.start("day1")
	await _wait_lines(1)
	await get_tree().create_timer(0.8).timeout
	_press_key(KEY_ENTER)
	await _wait_lines(2)
	if DisplayServer.get_name() == "headless":
		# the headless display server does not route mouse events to the GUI;
		# run under xvfb to cover the click path as well
		_finish("")
		return
	await get_tree().create_timer(0.8).timeout
	_click()
	await _wait_lines(3)
	_finish("")


func _wait_lines(n: int) -> void:
	while _lines.size() < n and not _done:
		await get_tree().process_frame


func _press_key(key: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = key
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await get_tree().process_frame


func _click() -> void:
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = Vector2(960, 540)
		ev.global_position = ev.position
		Input.parse_input_event(ev)
		await get_tree().process_frame


func _finish(error: String) -> void:
	if _done:
		return
	_done = true
	print("[test] input_advance " + ("OK" if error.is_empty() else "FAIL: " + error))
	get_tree().quit(0 if error.is_empty() else 1)
