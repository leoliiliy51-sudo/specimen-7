extends Node
## Tofu guard for automated runs: every 0.3 s, walks the whole scene tree and
## checks that each visible text control's font (fallbacks included) has a
## glyph for every character it shows. A missing glyph prints
##     [fontcheck] MISSING U+XXXX 'c' in /root/... (font: ...) text: ...
## once per control+character; CI fails the run when that line appears.
##
## Added by boot.gd under --autoplay and by the save round-trip test.

const INTERVAL := 0.3
const IGNORED := [0x2060, 0x200B, 0xFEFF, 0x00AD]   # invisible joiners / soft hyphen

var _reported := {}
var _enabled := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Sanity check: if the text server cannot answer glyph queries here
	# (no font backend), skip rather than report false positives.
	var probe: Font = ThemeDB.fallback_font
	if probe == null or not probe.has_char("A".unicode_at(0)):
		_enabled = false
		print("[fontcheck] disabled: glyph queries unavailable")
		return
	print("[fontcheck] enabled (fallback font: %s)" % _font_name(probe))
	var timer := Timer.new()
	timer.wait_time = INTERVAL
	timer.autostart = true
	timer.timeout.connect(_scan)
	add_child(timer)


func _scan() -> void:
	if not _enabled:
		return
	_walk(get_tree().root)


func _walk(node: Node) -> void:
	if node is CanvasItem and not (node as CanvasItem).is_visible_in_tree():
		return
	if node is Control:
		_check_control(node as Control)
	for child in node.get_children():
		_walk(child)


func _check_control(c: Control) -> void:
	if c is RichTextLabel:
		var rtl := c as RichTextLabel
		var shown := rtl.get_parsed_text()
		if shown.is_empty():
			return
		var fonts: Array[Font] = [rtl.get_theme_font(&"normal_font")]
		if rtl.text.contains("[i]"):
			fonts.append(rtl.get_theme_font(&"italics_font"))
		if rtl.text.contains("[b]"):
			fonts.append(rtl.get_theme_font(&"bold_font"))
		for f in fonts:
			_check_text(c, f, shown)
	elif c is Label:
		var l := c as Label
		var f: Font = l.label_settings.font if l.label_settings and l.label_settings.font else l.get_theme_font(&"font")
		_check_text(c, f, l.text)
	elif c is Button:
		_check_text(c, c.get_theme_font(&"font"), (c as Button).text)
	elif c is LineEdit:
		var e := c as LineEdit
		_check_text(c, e.get_theme_font(&"font"), e.text if not e.text.is_empty() else e.placeholder_text)


func _check_text(c: Control, font: Font, text: String) -> void:
	if text.is_empty():
		return
	for i in text.length():
		var cp := text.unicode_at(i)
		if cp < 0x20 or cp in IGNORED:
			continue
		if font != null and font.has_char(cp):
			continue
		var key := "%s|%d" % [c.get_path(), cp]
		if _reported.has(key):
			continue
		_reported[key] = true
		print("[fontcheck] MISSING U+%04X '%s' in %s (font: %s) text: %s" % [
			cp, String.chr(cp), c.get_path(), _font_name(font), text.substr(0, 60)])


func _font_name(f: Font) -> String:
	if f == null:
		return "<none>"
	if f is FontVariation and (f as FontVariation).base_font:
		return "%s (variation)" % _font_name((f as FontVariation).base_font)
	if f.resource_path != "":
		return f.resource_path.get_file()
	return f.get_font_name()
