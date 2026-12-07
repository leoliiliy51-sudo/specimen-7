extends Node
## Streams the heavy game content on the Web build (autoload: ContentPack).
##
## The Web export is split in two: index.pck holds the engine-side game, UI,
## fonts and the title art so the title appears quickly; content.pck holds the
## character sprites, backgrounds and event CGs. It downloads in the background
## while the player is on the title screen and is cached in the browser
## (IndexedDB via user://), so later visits start instantly.
##
## Anything that needs the content calls `await ContentPack.wait_ready()`;
## if the download is still running a small veil with progress is shown.
## On desktop builds everything is in one pack and this is a no-op.

signal progress(ratio: float)
signal ready_changed(is_ready: bool)

const MANIFEST := "res://content_manifest.cfg"   # written by tools/web_split.py at export
## A file that only exists once the content is available.
const PROBE := "res://assets/bg/bg_lab_day.webp"

var is_ready := false
var _ratio := 0.0
var _http: HTTPRequest
var _file := ""
var _url := ""
var _bytes := 0
var _veil: CanvasLayer
var _veil_label: Label
var _veil_bar: ColorRect
var _failed := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if ResourceLoader.exists(PROBE) or not OS.has_feature("web"):
		_set_ready()
		return
	var cfg := ConfigFile.new()
	if cfg.load(MANIFEST) != OK:
		push_warning("ContentPack: no manifest and content missing")
		_set_ready()
		return
	var name: String = cfg.get_value("content", "file", "content.pck")
	_bytes = int(cfg.get_value("content", "bytes", 0))
	_file = "user://" + name            # versioned name → stale caches are never reused
	# a cached copy from an earlier visit (same build) mounts without downloading
	if FileAccess.file_exists(_file) and FileAccess.open(_file, FileAccess.READ).get_length() == _bytes and _load_pack():
		return
	_start_download(name)


func wait_ready() -> void:
	if is_ready:
		return
	_show_veil()
	while not is_ready:
		await ready_changed
	_hide_veil()


func ratio() -> float:
	return 1.0 if is_ready else _ratio


func _start_download(name: String) -> void:
	var base := "./"
	if Engine.has_singleton("JavaScriptBridge") or OS.has_feature("web"):
		var href = JavaScriptBridge.eval("window.location.href.replace(/[^/]*([?#].*)?$/, '')", true)
		if typeof(href) == TYPE_STRING and not String(href).is_empty():
			base = href
	_url = base + name
	_http = HTTPRequest.new()
	# (download_file is not supported by the Web HTTP client: keep the body in
	# memory and write it to user:// ourselves)
	_http.download_chunk_size = 256 * 1024
	_http.use_threads = false
	# Static hosts (GitHub Pages) gzip .pck on the fly. The browser's fetch already
	# inflates the body but keeps the `Content-Encoding: gzip` header, so letting
	# HTTPRequest inflate again fails with RESULT_BODY_DECOMPRESS_FAILED (8).
	_http.accept_gzip = false
	add_child(_http)
	_http.request_completed.connect(_on_done)
	var err := _http.request(_url)
	if err != OK:
		_fail("request error %d" % err)
	set_process(true)


func _process(_delta: float) -> void:
	if _http == null or is_ready:
		return
	var total := _http.get_body_size()
	if total <= 0:
		total = _bytes
	if total > 0:
		_ratio = clampf(float(_http.get_downloaded_bytes()) / total, 0.0, 1.0)
		progress.emit(_ratio)
		if _veil_label:
			_veil_label.text = "%s  %d%%" % [tr("ui/content_loading"), int(_ratio * 100.0)]
			_veil_bar.size.x = 420.0 * _ratio


func _on_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code >= 400:
		_fail("download failed (%d / HTTP %d) %s" % [result, code, _url])
		return
	# Some browsers (Safari) hand over the still-compressed body: inflate it here.
	if _bytes > 0 and body.size() != _bytes and body.size() > 2 and body[0] == 0x1f and body[1] == 0x8b:
		var inflated := body.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
		if inflated.size() == _bytes:
			body = inflated
	if _bytes > 0 and body.size() != _bytes:
		_fail("incomplete download (%d of %d bytes)" % [body.size(), _bytes])
		return
	var f := FileAccess.open(_file, FileAccess.WRITE)
	if f == null:
		_fail("cannot write " + _file)
		return
	f.store_buffer(body)
	f.close()
	_load_pack()


func _load_pack() -> bool:
	if not ProjectSettings.load_resource_pack(_file, true):
		push_error("ContentPack: mount failed, size %d" % (FileAccess.open(_file, FileAccess.READ).get_length() if FileAccess.file_exists(_file) else -1))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_file))
		_fail("could not mount " + _file)
		return false
	_set_ready()
	return true


func _set_ready() -> void:
	is_ready = true
	_ratio = 1.0
	set_process(false)
	if _http:
		_http.queue_free()
		_http = null
	progress.emit(1.0)
	ready_changed.emit(true)


func _fail(msg: String) -> void:
	push_error("ContentPack: " + msg)
	_failed = true
	if _veil_label:
		_veil_label.text = tr("ui/content_failed")
	# retry once after a pause (flaky mobile connections)
	await get_tree().create_timer(3.0).timeout
	if not is_ready and _http:
		_http.cancel_request()
		_http.request(_url)


func _show_veil() -> void:
	if _veil:
		return
	_veil = CanvasLayer.new()
	_veil.layer = 95
	add_child(_veil)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.031, 0.051, 0.94)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.add_child(bg)
	_veil_label = Label.new()
	_veil_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_veil_label.add_theme_color_override(&"font_color", Color(0.91, 0.95, 0.97))
	_veil_label.add_theme_font_size_override(&"font_size", 30)
	# Controls under a CanvasLayer don't inherit the root theme Locale sets,
	# so without this the label falls back to the engine font (no Hangul/kana).
	var locale := get_node_or_null(^"/root/Locale")
	if locale and locale.body_font:
		_veil_label.add_theme_font_override(&"font", locale.body_font)
	_veil_label.size = Vector2(1920, 60)
	_veil_label.position = Vector2(0, 500)
	_veil_label.text = tr("ui/content_loading")
	_veil.add_child(_veil_label)
	var track := ColorRect.new()
	track.color = Color(0.62, 0.86, 0.93, 0.16)
	track.size = Vector2(420, 3)
	track.position = Vector2(750, 570)
	_veil.add_child(track)
	_veil_bar = ColorRect.new()
	_veil_bar.color = Color(0.33, 0.92, 0.74)
	_veil_bar.size = Vector2(420.0 * _ratio, 3)
	_veil_bar.position = track.position
	_veil.add_child(_veil_bar)


func _hide_veil() -> void:
	if _veil:
		var v := _veil
		_veil = null
		_veil_label = null
		var t := create_tween()
		for c in v.get_children():
			t.parallel().tween_property(c, "modulate:a", 0.0, 0.3)
		t.tween_callback(v.queue_free)
