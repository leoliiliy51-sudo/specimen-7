extends Node
## Dev helper: plays day1 with auto-advance and saves a screenshot every few seconds to /tmp/shots.
var _n := 0
func _ready() -> void:
	for pair in [["dch", "res://dialogic/characters"], ["dtl", "res://dialogic/timelines"]]:
		var found := {}
		for file in DirAccess.get_files_at(pair[1]):
			var f := file.trim_suffix(".remap")
			if f.get_extension() == pair[0]:
				found[f.get_basename()] = pair[1].path_join(f)
		DialogicResourceUtil.set_directory(pair[0], found)
	Locale.set_locale(OS.get_environment("SHOT_LOCALE") if OS.get_environment("SHOT_LOCALE") != "" else "ko")
	Dialogic.Inputs.auto_advance.enabled_forced = true
	Dialogic.Inputs.auto_advance.fixed_delay = 0.6
	Dialogic.Choices.question_shown.connect(func(info: Dictionary) -> void:
		await get_tree().create_timer(1.6).timeout
		var ch: Array = info.get("choices", []).filter(func(c: Dictionary) -> bool: return c.get("visible", true) and not c.get("disabled", false))
		if not ch.is_empty(): Dialogic.Choices._on_choice_selected(ch[0]))
	Dialogic.start("day1")
	while true:
		await get_tree().create_timer(float(OS.get_environment("SHOT_EVERY")) if OS.get_environment("SHOT_EVERY") != "" else 2.0).timeout
		var img := get_viewport().get_texture().get_image()
		img.resize(960, 540)
		img.save_png("/tmp/shots/s%03d.png" % _n)
		print("[shot] ", _n, " idx=", Dialogic.current_event_idx, " state=", Dialogic.current_state, " nvl=", Stage.nvl_on)
		_n += 1
		if _n > 70: get_tree().quit()
