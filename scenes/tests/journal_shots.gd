extends Node
## Visual check of the private journal: starts Day 1 at "journal_night", clicks
## through at normal speed picking JS_CHOICE (index) each time, and saves a
## screenshot every 0.5 s to JS_DIR. Then opens the journal viewer and shoots it.

var _dir := OS.get_environment("JS_DIR") if OS.has_environment("JS_DIR") else "/tmp/js"
var _pick := int(OS.get_environment("JS_CHOICE")) if OS.has_environment("JS_CHOICE") else 0
var _n := 0
var _asking := [false]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(_dir)
	if OS.has_environment("JS_LOCALE"):
		Locale.set_locale(OS.get_environment("JS_LOCALE"))
	Dialogic.VAR.set_variable("mc_gender", 0)
	Dialogic.start("day1", OS.get_environment("JS_LABEL") if OS.has_environment("JS_LABEL") else "journal_night")
	Dialogic.Choices.question_shown.connect(func(_i: Dictionary) -> void:
		_asking[0] = true
		await get_tree().create_timer(1.2).timeout
		_shot("choice")
		var vis: Array = Dialogic.Choices.get_current_question_info().get("choices", []).filter(func(c): return c.get("visible", true))
		Dialogic.Choices.select_choice(vis[mini(_pick, vis.size() - 1)]["button_index"])
		_asking[0] = false)
	while true:
		await get_tree().create_timer(0.5).timeout
		_shot("t")
		if Dialogic.current_timeline == null:
			break
		if not _asking[0] and Dialogic.Text.is_textbox_visible() and not Dialogic.Choices.is_question(Dialogic.current_event_idx):
			Dialogic.Inputs.handle_input()
		if _n > 160:
			break
	Menus.open(&"journal")
	await get_tree().create_timer(1.5).timeout
	_shot("viewer")
	get_tree().quit()


func _shot(tag: String) -> void:
	_n += 1
	get_viewport().get_texture().get_image().save_png("%s/%03d_%s.png" % [_dir, _n, tag])
