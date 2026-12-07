extends Node
## Headless self-test for SaveService:
##   godot --headless --path . res://scenes/tests/save_roundtrip.tscn
## Plays the first night fast, saves once the Specimen No. 7 speaks, scrambles the
## state, loads, and checks that GameState, the timeline position and the
## backlog all came back. Prints "[test] save_roundtrip OK" or the failure.

const SLOT := "slot_24"
const TIMEOUT := 90.0

var _saved := {}
var _done := false
var _ending := false


func _ready() -> void:
	_register_dialogic_resources()
	Locale.set_locale("ko")
	add_child(load("res://scenes/tests/font_guard.gd").new())
	Dialogic.Inputs.auto_advance.enabled_forced = true
	Dialogic.Inputs.auto_advance.fixed_delay = 0.05
	Dialogic.Inputs.auto_advance.per_character_delay = 0.0
	Dialogic.Inputs.auto_advance.per_word_delay = 0.0
	Dialogic.Settings.set(&"text_speed", 0.0)
	Dialogic.Choices.question_shown.connect(_on_question_shown)
	Dialogic.Text.text_started.connect(_on_text_started)
	Dialogic.timeline_ended.connect(func() -> void:
		if not _ending:
			_fail("timeline ended before the specimen spoke"))
	get_tree().create_timer(TIMEOUT).timeout.connect(func() -> void: _fail("timed out"))
	SaveService.delete_slot(SLOT)
	# start where Specimen No. 7 speaks (Day 1 is long now)
	Dialogic.start("day1", "questions")


func _on_question_shown(info: Dictionary) -> void:
	var choices: Array = info.get("choices", [])
	await get_tree().create_timer(0.6).timeout
	if not choices.is_empty():
		Dialogic.Choices._on_choice_selected(choices[mini(1, choices.size() - 1)])


func _on_text_started(info: Dictionary) -> void:
	if _saved or _done:
		return
	var ch: DialogicCharacter = info.get("character")
	if ch == null or ch.get_identifier() != "char_rete":
		return
	# Freeze the timeline on this line, then save.
	Dialogic.Inputs.auto_advance.enabled_forced = false
	await get_tree().process_frame
	_saved = {
		"state": GameState.snapshot(),
		"timeline": Dialogic.current_timeline.resource_path,
		"event": Dialogic.current_event_idx,
		"history": LogBook.entries().size(),
	}
	var err := SaveService.save_slot(SLOT)
	if err != OK:
		_fail("save_slot returned %s" % error_string(err))
		return
	_check(SaveService.has_slot(SLOT), "slot missing after save")
	_check(SaveService.latest_slot() == SLOT or SaveService.get_info(SaveService.latest_slot()).time >= SaveService.get_info(SLOT).time, "latest_slot wrong")
	var slot_info := SaveService.get_info(SLOT)
	_check(slot_info.get("speaker_id") == "char_rete", "info.speaker_id = %s" % slot_info.get("speaker_id"))
	_check(str(slot_info.get("tr_key", "")).begins_with("Text/"), "info.tr_key = %s" % slot_info.get("tr_key"))
	_check(slot_info.get("clock") == GameState.clock_text(), "info.clock mismatch")
	_check(slot_info.get("timeline") == "day1", "info.timeline = %s" % slot_info.get("timeline"))
	if _done:
		return

	# Scramble everything, then load.
	GameState.advance_time(120)
	GameState.affection_rete += 7
	GameState.encroachment += 9
	GameState.is_wonderland = false
	Dialogic.Inputs.auto_advance.enabled_forced = true
	await get_tree().create_timer(0.5).timeout
	Dialogic.Inputs.auto_advance.enabled_forced = false
	Dialogic.History.simple_history_content.append({"event_type": "Text", "text": "noise"})

	err = await SaveService.load_slot(SLOT, false)
	if err != OK:
		_fail("load_slot returned %s" % error_string(err))
		return
	await get_tree().process_frame

	_check(GameState.snapshot() == _saved.state, "GameState %s != %s" % [GameState.snapshot(), _saved.state])
	_check(Dialogic.current_timeline != null and Dialogic.current_timeline.resource_path == _saved.timeline, "timeline not restored")
	_check(Dialogic.current_event_idx == _saved.event, "event idx %d != %d" % [Dialogic.current_event_idx, _saved.event])
	_check(LogBook.entries().size() == _saved.history, "history %d != %d" % [LogBook.entries().size(), _saved.history])
	var ex := SaveService.excerpt(slot_info)
	_check(not str(ex.text).is_empty() and not str(ex.speaker).is_empty(), "empty excerpt %s" % ex)
	# The same slot read in English must come back translated.
	Locale.set_locale("en")
	var ex_en := SaveService.excerpt(slot_info)
	_check(ex_en.text != ex.text, "excerpt not re-translated: %s" % ex_en.text)
	Locale.set_locale("ko")
	if _done:
		return
	print("[test] excerpt ko: %s: %s" % [ex.speaker, ex.text])
	print("[test] excerpt en: %s: %s" % [ex_en.speaker, ex_en.text])
	print("[test] backlog entries: %d (last: %s)" % [LogBook.entries().size(), LogBook.entry_text(LogBook.entries().back())])
	print("[test] phase 1 (save -> scramble -> load) OK")

	# Phase 2: load with no timeline running (the title screen path).
	_ending = true
	Dialogic.end_timeline()
	for i in 30:
		if Dialogic.current_timeline == null:
			break
		await get_tree().create_timer(0.1).timeout
	_ending = false
	GameState.reset_night()
	_check(Dialogic.current_timeline == null, "timeline still running after end")
	_check(SaveService.latest_slot() != "", "latest_slot empty")
	var loaded := [""]
	LogBook.game_loaded.connect(func(s: String) -> void: loaded[0] = s, CONNECT_ONE_SHOT)
	err = await SaveService.load_slot(SLOT)
	_check(err == OK, "title load failed %s" % error_string(err))
	_check(loaded[0] == SLOT, "game_loaded not emitted")
	_check(Dialogic.current_timeline != null, "no timeline after title load")
	_check(GameState.snapshot() == _saved.state, "title load state %s" % GameState.snapshot())
	if _done:
		return
	print("[test] phase 2 (load from title) OK")

	# Phase 3: wheel-up opens the backlog; the ledger saves and loads via UI.
	await get_tree().create_timer(0.3).timeout
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	wheel.position = Vector2(960, 400)
	Input.parse_input_event(wheel)
	await get_tree().create_timer(0.2).timeout
	_check(Menus.is_open(&"backlog"), "wheel-up did not open the backlog")
	await Menus.close_all()
	var ledger: Control = Menus.open(&"save")
	await get_tree().create_timer(2.5).timeout
	var vacant := -1
	for i in 6:
		if ledger._cards[i].visible and ledger._cards[i].info.is_empty():
			vacant = i
			break
	_check(vacant >= 0, "no vacant card on the save spread")
	var ui_slot: String = ledger._cards[vacant].slot
	ledger._on_card_activated(vacant)
	await get_tree().create_timer(0.3).timeout
	_check(SaveService.has_slot(ui_slot), "ledger did not save to %s" % ui_slot)
	await Menus.close_all()
	GameState.advance_time(30)
	ledger = Menus.open(&"load")
	await get_tree().create_timer(2.5).timeout
	var idx := -1
	for i in 6:
		if ledger._cards[i].slot == ui_slot:
			idx = i
	_check(idx >= 0, "saved card not on the load spread")
	if _done:
		return
	ledger._on_card_activated(idx)
	await get_tree().create_timer(0.4).timeout
	_check(ledger._slip != null, "no confirm slip when loading mid-game")
	if _done:
		return
	ledger._slip.finish(true)
	var got: String = await LogBook.game_loaded
	_check(got == ui_slot, "ledger loaded %s" % got)
	await get_tree().create_timer(1.0).timeout
	_check(not Menus.is_open(), "menu still open after load")
	_check(GameState.snapshot() == _saved.state, "ledger load state %s" % GameState.snapshot())
	_check(not Dialogic.paused, "Dialogic still paused after load")
	SaveService.delete_slot(ui_slot)
	if _done:
		return
	print("[test] phase 3 (wheel backlog, ledger save + load) OK")

	SaveService.delete_slot(SLOT)
	_done = true
	print("[test] save_roundtrip OK")
	get_tree().quit(0)


func _check(ok: bool, why: String) -> void:
	if not ok and not _done:
		_fail(why)


func _fail(why: String) -> void:
	if _done:
		return
	_done = true
	print("[test] save_roundtrip FAILED: ", why)
	SaveService.delete_slot(SLOT)
	get_tree().quit(1)


func _register_dialogic_resources() -> void:
	for pair in [["dch", "res://dialogic/characters"], ["dtl", "res://dialogic/timelines"]]:
		var found := {}
		for file in DirAccess.get_files_at(pair[1]):
			var f := file.trim_suffix(".remap")
			if f.get_extension() == pair[0]:
				found[f.get_basename()] = pair[1].path_join(f)
		DialogicResourceUtil.set_directory(pair[0], found)
