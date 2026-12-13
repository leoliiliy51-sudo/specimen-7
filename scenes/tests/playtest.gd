extends Node
## Dev helper: plays a whole day fast and checks every line.
##   PT_LOCALE=ko|en|ja  PT_CHOICE=0|1  PT_DIR=/tmp/pt  PT_EVERY=25 (also shoot every Nth line)
## Writes PT_DIR/report.tsv (one row per line) and screenshots of every question,
## every background change, every Nth line and every line that looks wrong:
##   overflow  - the text doesn't fit its box (ADV panel) / runs into the quick menu (NVL)
##   noportrait - a character with portraits speaks while not on stage
var _dir := "/tmp/pt"
var _every := 25
var _choice := 0
var _n := 0
var _rows := PackedStringArray()
var _layer: Node
var _bg_changed := false
var _issues := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for pair in [["dch", "res://dialogic/characters"], ["dtl", "res://dialogic/timelines"]]:
		var found := {}
		for file in DirAccess.get_files_at(pair[1]):
			var f := file.trim_suffix(".remap")
			if f.get_extension() == pair[0]:
				found[f.get_basename()] = pair[1].path_join(f)
		DialogicResourceUtil.set_directory(pair[0], found)
	if OS.get_environment("PT_DIR") != "":
		_dir = OS.get_environment("PT_DIR")
	if OS.get_environment("PT_EVERY") != "":
		_every = int(OS.get_environment("PT_EVERY"))
	_choice = int(OS.get_environment("PT_CHOICE")) if OS.get_environment("PT_CHOICE") != "" else 0
	DirAccess.make_dir_recursive_absolute(_dir)
	Locale.set_locale(OS.get_environment("PT_LOCALE") if OS.get_environment("PT_LOCALE") != "" else "ko")
	_rows.append("n\tidx\tmode\tspeaker\tjoined\toverflow\ttext")
	Dialogic.Settings.set(&"text_speed", 0.0)
	# skip mode: text appears whole and the timeline moves on quickly
	await get_tree().create_timer(0.5).timeout
	Dialogic.Inputs.auto_skip.disable_on_unread_text = false
	Dialogic.Inputs.auto_skip.disable_on_user_input = false
	Dialogic.Inputs.auto_skip.time_per_event = 0.12
	Dialogic.Inputs.auto_advance.enabled_forced = true  # lets the name entry fill itself in
	Dialogic.Text.text_finished.connect(_on_text_finished)
	Dialogic.Choices.question_shown.connect(_on_question)
	Dialogic.timeline_ended.connect(_finish)
	Dialogic.Backgrounds.background_changed.connect(func(_i: Dictionary) -> void: _bg_changed = true)
	Dialogic.start(OS.get_environment("PT_TIMELINE") if OS.has_environment("PT_TIMELINE") else "day1")
	Dialogic.Inputs.auto_skip.enabled = true
	get_tree().create_timer(1500.0).timeout.connect(func() -> void:
		print("[pt] TIMEOUT")
		_finish())


func _on_text_finished(info: Dictionary) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if _layer == null:
		_layer = get_tree().root.find_child("AmourTextboxLayer", true, false)
	var chv: Variant = info.get("character")
	var ch: DialogicCharacter = chv if chv is DialogicCharacter else null
	var speaker := ch.get_identifier() if ch else ""
	var nvl: bool = _layer.get("_nvl") if _layer else false
	var overflow := false
	if _layer:
		var t: RichTextLabel = _layer.get("_text")
		if nvl:
			var box: Control = _layer.get("_nvl_box")
			overflow = box.position.y + t.position.y + t.get_content_height() > 760.0
		else:
			overflow = t.get_content_height() > _layer.ADV_TEXT_FIT_HEIGHT + 2.0
	var joined := true
	if ch and not ch.portraits.is_empty():
		joined = Dialogic.Portraits.is_character_joined(ch)
	var text := str(info.get("text", "")).replace("\t", " ").replace("\n", " ")
	_rows.append("%d\t%d\t%s\t%s\t%s\t%s\t%s" % [_n, Dialogic.current_event_idx, "NVL" if nvl else "ADV", speaker, joined, overflow, text])
	var tag := ""
	if overflow:
		tag = "OVERFLOW"
	elif not joined:
		tag = "NOPORTRAIT"
	elif _bg_changed:
		tag = "bg"
	elif _n % _every == 0:
		tag = "line"
	_bg_changed = false
	if tag in ["OVERFLOW", "NOPORTRAIT"]:
		_issues += 1
		print("[pt] ", tag, " #", _n, " ", speaker, " ", text.left(60))
	if tag != "":
		_shot("%04d_%s" % [_n, tag])
	_n += 1


func _on_question(info: Dictionary) -> void:
	await get_tree().create_timer(1.4).timeout
	_shot("%04d_choice" % _n)
	var ch: Array = info.get("choices", []).filter(func(c: Dictionary) -> bool: return c.get("visible", true) and not c.get("disabled", false))
	if not ch.is_empty():
		Dialogic.Choices._on_choice_selected(ch[mini(_choice, ch.size() - 1)])
	await get_tree().create_timer(0.2).timeout
	Dialogic.Inputs.auto_skip.enabled = true


func _shot(name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.resize(960, 540)
	img.save_png("%s/%s.png" % [_dir, name])


func _finish() -> void:
	var f := FileAccess.open(_dir + "/report.tsv", FileAccess.WRITE)
	f.store_string("\n".join(_rows) + "\n")
	f.close()
	print("[pt] END lines=", _n, " issues=", _issues)
	await get_tree().create_timer(0.5).timeout
	get_tree().quit()
