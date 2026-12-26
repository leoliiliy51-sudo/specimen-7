extends Node
## Dev helper: plays part of a timeline at reading pace for recording.
##   SM_TIMELINE=day1  SM_LABEL=after_questions  SM_SECONDS=20  SM_LOCALE=ko  SM_CHOICE=0
##   SM_BG=res://assets/bg/bg_lodging.webp (a label skips the timeline's own background command)
##   SM_JOIN=char_rete:smile (and its join)
## Record with Godot's movie maker, e.g.
##   godot --path . --rendering-driver opengl3 --resolution 1280x720 --fixed-fps 24 \
##     --write-movie /tmp/mv/f.png res://scenes/tests/stage_movie.tscn
## (frames → contact sheets / clips: see the godot-movie-review skill, kosj/sklls)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for pair in [["dch", "res://dialogic/characters"], ["dtl", "res://dialogic/timelines"]]:
		var found := {}
		for file in DirAccess.get_files_at(pair[1]):
			var f := file.trim_suffix(".remap")
			if f.get_extension() == pair[0]:
				found[f.get_basename()] = pair[1].path_join(f)
		DialogicResourceUtil.set_directory(pair[0], found)
	var env := func(k: String, d: String) -> String:
		return OS.get_environment(k) if OS.get_environment(k) != "" else d
	Locale.set_locale(env.call("SM_LOCALE", "ko"))
	var choice := int(env.call("SM_CHOICE", "0"))
	Dialogic.Inputs.auto_advance.enabled_forced = true
	Dialogic.Inputs.auto_advance.fixed_delay = float(env.call("SM_DELAY", "1.2"))
	Dialogic.Inputs.auto_advance.per_character_delay = 0.0
	Dialogic.Inputs.auto_advance.per_word_delay = 0.0
	Dialogic.Choices.question_shown.connect(func(info: Dictionary) -> void:
		await get_tree().create_timer(1.2).timeout
		var ch: Array = info.get("choices", []).filter(func(c: Dictionary) -> bool: return c.get("visible", true) and not c.get("disabled", false))
		if not ch.is_empty():
			Dialogic.Choices._on_choice_selected(ch[mini(choice, ch.size() - 1)]))
	Dialogic.start(env.call("SM_TIMELINE", "day1"), env.call("SM_LABEL", ""))
	if env.call("SM_BG", "") != "":
		await get_tree().process_frame
		await get_tree().process_frame
		Dialogic.Backgrounds.update_background("", env.call("SM_BG", ""), 0.0)
	# SM_JOIN=char_rete:smile — a label skips the timeline's own join too
	if env.call("SM_JOIN", "") != "":
		var parts: PackedStringArray = env.call("SM_JOIN", "").split(":")
		await get_tree().process_frame
		Dialogic.Portraits.join_character(load("res://dialogic/characters/%s.dch" % parts[0]), parts[1] if parts.size() > 1 else "", "center")
	get_tree().create_timer(float(env.call("SM_SECONDS", "20"))).timeout.connect(get_tree().quit)
