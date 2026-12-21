extends Node
## Language switching + per-language font chains (autoload: Locale).
##
## Korean, Japanese and Latin glyphs each come from their own serif, and the
## primary font changes with the language so Han characters use the right
## regional forms (Nanum Myeongjo for ko, Shippori Mincho for ja).

signal locale_changed(code: String)

const SUPPORTED := ["ko", "en", "ja", "zh", "pt"]
## Languages set in Latin script (larger body size, English-style layout).
const LATIN := ["en", "pt"]

const NANUM := "res://assets/fonts/NanumMyeongjo-Regular.ttf"
const NANUM_XB := "res://assets/fonts/NanumMyeongjo-ExtraBold.ttf"
const SHIPPORI := "res://assets/fonts/ShipporiMincho-Regular-subset.ttf"
const CORMORANT := "res://assets/fonts/CormorantGaramond-Variable.ttf"
const DMSANS := "res://assets/fonts/DMSans-Variable.ttf"
const MONO := "res://assets/fonts/AnonymousPro-Regular.ttf"
## Simplified Chinese (subset of Noto Serif SC: see tools/asset_pipeline/subset_cjk.py).
const NOTO_SC := "res://assets/fonts/NotoSerifSC-Regular-subset.otf"

const BODY_CHAIN := {
	"ko": [NANUM, SHIPPORI, CORMORANT],
	"ja": [SHIPPORI, NANUM, CORMORANT],
	"en": [CORMORANT, NANUM, SHIPPORI],
	"pt": [CORMORANT, NANUM, SHIPPORI],
	"zh": [NOTO_SC, CORMORANT, NANUM],
}
const TITLE_CHAIN := {
	"ko": [NANUM_XB, SHIPPORI, CORMORANT],
	"ja": [SHIPPORI, NANUM_XB, CORMORANT],
	"en": [CORMORANT, NANUM_XB, SHIPPORI],
	"pt": [CORMORANT, NANUM_XB, SHIPPORI],
	"zh": [NOTO_SC, CORMORANT, NANUM_XB],
}
## Body text size per language (Cormorant runs small, so English is larger).
const BODY_SIZE := {"ko": 37, "ja": 36, "en": 42, "pt": 40, "zh": 35}

var code := "ko"
var body_font: Font
var title_font: Font
## Slanted body font for [i] in dialogue (the serif chains have no italic cut).
var italic_font: Font
## Heavier body text for [b] (and slanted for [b][i]).
var bold_font: Font
var bold_italic_font: Font
## Latin display face for headings, numerals and labels (clean near-future sans).
var display_font: Font
## Monospaced face for terminal readouts (codes, timestamps, vitals).
var mono_font: Font


func _ready() -> void:
	display_font = _make([DMSANS, NANUM], 500)
	mono_font = _make([MONO, NANUM], 400)
	set_locale(TranslationServer.get_locale().substr(0, 2))


func set_locale(new_code: String) -> void:
	if not new_code in SUPPORTED:
		new_code = "en"
	code = new_code
	TranslationServer.set_locale(code)
	body_font = _make(BODY_CHAIN[code], 500)
	title_font = _make(TITLE_CHAIN[code], 700)
	italic_font = _slanted(_make(BODY_CHAIN[code], 500))
	bold_font = _make(TITLE_CHAIN[code], 700)
	bold_italic_font = _slanted(_make(TITLE_CHAIN[code], 700))
	var theme := Theme.new()
	theme.default_font = body_font
	theme.default_font_size = BODY_SIZE[code]
	get_tree().root.theme = theme
	# Last line of defence against tofu: controls under a CanvasLayer (Dialogic
	# layers, HUD, overlays, menus) don't inherit the root theme and would fall
	# back to the engine font, which has no Hangul or kana. Make the engine-wide
	# fallback the same serif chain, so any control without an explicit font
	# still gets every glyph the game ships.
	ThemeDB.fallback_font = body_font
	locale_changed.emit(code)


func is_latin() -> bool:
	return code in LATIN


func body_size() -> int:
	return BODY_SIZE[code]


## Korean wraps between any two syllables by default (UAX #14). For short UI
## text (choices, names) keep each word on one line, like CSS `word-break: keep-all`.
func keep_words(text: String) -> String:
	if code != "ko":
		return text
	var out := PackedStringArray()
	for word in text.split(" "):
		var joined := ""
		for i in word.length():
			joined += word[i]
			if i < word.length() - 1:
				joined += "\u2060"
		out.append(joined)
	return " ".join(out)


func _make(paths: Array, weight: int) -> FontVariation:
	var fv := FontVariation.new()
	fv.base_font = load(paths[0])
	var fallbacks: Array[Font] = []
	for p in paths.slice(1):
		fallbacks.append(load(p))
	fv.fallbacks = fallbacks
	# Japanese and Chinese ship one weight (smaller web download): headings embolden it
	if weight >= 700 and (String(paths[0]).contains("Shippori") or String(paths[0]).contains("NotoSerifSC")):
		fv.variation_embolden = 0.75
	if String(paths[0]).contains("Cormorant") or String(paths[0]).contains("DMSans"):
		var ts := TextServerManager.get_primary_interface()
		fv.variation_opentype = {ts.name_to_tag("wght"): weight}
	return fv


## Synthetic italic: slant the glyph outlines, exactly as the FontVariation docs
## give it: Transform2D(1.0, slant, 0.0, 1.0, 0.0, 0.0). (Swapping the axes
## shears glyphs vertically instead, which clips their tops.)
const ITALIC_SLANT := 0.2

func _slanted(fv: FontVariation) -> FontVariation:
	# same matrix, written as axes (GDScript has no 6-float constructor):
	# x_axis = (1, slant), y_axis = (0, 1)
	fv.variation_transform = Transform2D(Vector2(1.0, ITALIC_SLANT), Vector2(0.0, 1.0), Vector2.ZERO)
	return fv


## Give a RichTextLabel the locale fonts for plain, [i], [b] and [b][i] text, at one size.
## (Controls under a CanvasLayer don't inherit the root theme, so set them explicitly.)
func apply_rich_fonts(label: RichTextLabel, size: int) -> void:
	for pair in [[&"normal_font", body_font], [&"italics_font", italic_font],
			[&"bold_font", bold_font], [&"bold_italics_font", bold_italic_font]]:
		label.add_theme_font_override(pair[0], pair[1])
	for item in [&"normal_font_size", &"italics_font_size", &"bold_font_size", &"bold_italics_font_size"]:
		label.add_theme_font_size_override(item, size)
