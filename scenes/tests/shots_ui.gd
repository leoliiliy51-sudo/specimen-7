extends Node
## Dev helper: screenshots the title and every menu.
##   SHOT_DIR=/tmp/ui (default)   SHOT_ONLY=title,save,...   SHOT_LOCALE=ko|en|ja
##   SHOT_CHOICE=1  also shows a sample three-way choice over a lab background
var _dir := "/tmp/ui"


func _snap(n: String, wait := 1.2) -> void:
	await get_tree().create_timer(wait).timeout
	var img := get_viewport().get_texture().get_image()
	img.resize(960, 540)
	img.save_png("%s/%s.png" % [_dir, n])
	print("[ui] ", n)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.get_environment("SHOT_DIR") != "":
		_dir = OS.get_environment("SHOT_DIR")
	DirAccess.make_dir_recursive_absolute(_dir)
	var only: Array = Array(OS.get_environment("SHOT_ONLY").split(",", false))
	Locale.set_locale(OS.get_environment("SHOT_LOCALE") if OS.get_environment("SHOT_LOCALE") != "" else "ko")
	if only.is_empty() or "title" in only or only.any(func(o): return Menus.MENUS.has(StringName(o))):
		var t: Node = load("res://scenes/title/title_screen.tscn").instantiate()
		add_child(t)
		await get_tree().create_timer(5.0).timeout
		if t.has_method("skip_intro"):
			t.skip_intro()
		if only.is_empty() or "title" in only:
			await _snap("title")
		for id in Menus.MENUS.keys():
			if not only.is_empty() and not String(id) in only:
				continue
			Menus.open(id)
			await _snap(String(id))
			Menus.close_all()
			await get_tree().create_timer(1.5).timeout
		t.queue_free()
	if OS.get_environment("SHOT_CHOICE") == "1" or "choice" in only:
		await _choice_shot()
	get_tree().quit()


func _choice_shot() -> void:
	for pair in [["dch", "res://dialogic/characters"], ["dtl", "res://dialogic/timelines"]]:
		var found := {}
		for file in DirAccess.get_files_at(pair[1]):
			var f := file.trim_suffix(".remap")
			if f.get_extension() == pair[0]:
				found[f.get_basename()] = pair[1].path_join(f)
		DialogicResourceUtil.set_directory(pair[0], found)
	Dialogic.Inputs.auto_advance.enabled_forced = true
	Dialogic.Inputs.auto_advance.fixed_delay = 0.2
	Dialogic.Choices.question_shown.connect(func(_info: Dictionary) -> void:
		Dialogic.Inputs.auto_advance.enabled_forced = false)
	Dialogic.start("day1", "questions")
	await Dialogic.Choices.question_shown
	await _snap("choice", 1.6)
	# hover the second option
	var btns := get_tree().get_nodes_in_group(&"dialogic_choice_button")
	var vis := btns.filter(func(b): return b.visible)
	if vis.size() > 1:
		(vis[1] as Control).grab_focus()
	await _snap("choice_hover", 0.8)
