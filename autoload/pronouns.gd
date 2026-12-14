extends Node
## The researcher's pronouns and the terms others use for them.
##
## Chosen once at the start of Day 1 (WARDEN's staff registration) and kept in the
## Dialogic variable {mc_gender}: 0 = 그녀 / she, 1 = 그 / he, 2 = 그것 / it.
## Story text uses tokens that are swapped in before Dialogic's own variables:
##   {mc_ad}  {mc_Ad}    Specimen No. 7's address      아가씨 / 도련님 / 당신 · my lady / young master / dear
##   {mc_seth} {mc_Seth} Seth's address                연구원 양 / 연구원 군 / 연구원님
##   {mc_she} {mc_She}   subject pronoun               그녀 / 그 / 그것 · she / he / it
##   {mc_her} {mc_Her}   object pronoun (en)           her / him / it
##   {mc_his} {mc_His}   possessive (en)               her / his / its
##   {mc_self}           reflexive (en)                herself / himself / itself
##   {mc_child}          a child of that gender        여자아이 / 남자아이 / 아이 · girl / boy / child
##   {mc_g:A/B/C}        any word in three forms (she/he/it), e.g. Portuguese
##                       agreement: "{mc_g:cansada/cansado/cansado}"
## Korean particles after a token are written with both forms and fixed up here:
##   (이)가 (은)는 (을)를 (과)와 (으)로 (아)야, and a bare (이) before 라/여/며/고/나…

const TERMS := {
	"ko": {
		"ad": ["아가씨", "도련님", "당신"],
		"seth": ["연구원 양", "연구원 군", "연구원님"],
		"she": ["그녀", "그", "그것"],
		"her": ["그녀", "그", "그것"],
		"his": ["그녀의", "그의", "그것의"],
		"self": ["그녀 자신", "그 자신", "그것 자신"],
		"child": ["여자아이", "남자아이", "아이"],
	},
	"en": {
		"ad": ["my lady", "young master", "dear"],
		"seth": ["Miss Researcher", "Mister Researcher", "Researcher"],
		"she": ["she", "he", "it"],
		"her": ["her", "him", "it"],
		"his": ["her", "his", "its"],
		"self": ["herself", "himself", "itself"],
		"child": ["girl", "boy", "child"],
	},
	"ja": {
		"ad": ["お嬢様", "坊ちゃま", "あなた"],
		"seth": ["研究員のお嬢さん", "研究員の坊ちゃん", "研究員さん"],
		"she": ["彼女", "彼", "それ"],
		"her": ["彼女", "彼", "それ"],
		"his": ["彼女の", "彼の", "それの"],
		"self": ["彼女自身", "彼自身", "それ自身"],
		"child": ["女の子", "男の子", "子ども"],
	},
	"zh": {
		"ad": ["小姐", "少爷", "您"],
		"seth": ["研究员小姐", "研究员先生", "研究员"],
		"she": ["她", "他", "它"],
		"her": ["她", "他", "它"],
		"his": ["她的", "他的", "它的"],
		"self": ["她自己", "他自己", "它自己"],
		"child": ["女孩", "男孩", "孩子"],
	},
	"pt": {
		"ad": ["minha senhora", "jovem senhor", "você"],
		"seth": ["senhorita pesquisadora", "senhor pesquisador", "pesquisador"],
		"she": ["ela", "ele", "isso"],
		"her": ["ela", "ele", "isso"],
		"his": ["dela", "dele", "disso"],
		"self": ["ela mesma", "ele mesmo", "isso mesmo"],
		"child": ["menina", "menino", "criança"],
	},
}

var _token_re := RegEx.create_from_string("\\{mc_(ad|Ad|seth|Seth|she|She|her|Her|his|His|self|Self|child|Child)\\}")
var _g_re := RegEx.create_from_string("\\{mc_g:([^/}]*)/([^/}]*)/([^}]*)\\}")
var _josa_re := RegEx.create_from_string("(.)\\((이|은|을|과|으|아)\\)(가|는|를|와|로|야)?")
var _hooked := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Dialogic builds its text parse stack lazily; add our step once it exists.
	_hook.call_deferred()


func gender() -> int:
	var dialogic := get_node_or_null(^"/root/Dialogic")
	if dialogic == null:
		return 0
	return clampi(int(dialogic.VAR.get_variable("{mc_gender}", 0)), 0, 2)


## A term for the current locale and gender (e.g. term("ad")).
func term(key: String) -> String:
	var locale := get_node_or_null(^"/root/Locale")
	var code: String = locale.code if locale else "ko"
	var table: Dictionary = TERMS.get(code, TERMS["en"])
	return table[key][gender()]


func _hook() -> void:
	if _hooked:
		return
	var dialogic := get_node_or_null(^"/root/Dialogic")
	if dialogic == null or not dialogic.has_subsystem("Text"):
		return
	var text_system: Node = dialogic.Text
	if text_system.parse_stack.is_empty():
		text_system.load_parse_stack()
	# order 29: before Dialogic's own {variables} (30), for dialogue and choices alike
	text_system.parse_stack.append({"method": parse, "type": -1, "order": 29})
	text_system.parse_stack.sort_custom(func(a, b): return a["order"] < b["order"])
	_hooked = true


## Swap the pronoun tokens, then settle Korean particles.
func parse(text: String) -> String:
	if not "{mc_" in text and not "(" in text:
		return text
	if "{mc_g:" in text:
		var g := gender()
		var picked := ""
		var at := 0
		for m in _g_re.search_all(text):
			picked += text.substr(at, m.get_start() - at) + m.get_string(g + 1)
			at = m.get_end()
		text = picked + text.substr(at)
	var out := ""
	var last := 0
	for m in _token_re.search_all(text):
		out += text.substr(last, m.get_start() - last)
		var key := m.get_string(1)
		var value := term(key.to_lower())
		if key[0] == key[0].to_upper():
			value = value.left(1).to_upper() + value.substr(1)
		out += value
		last = m.get_end()
	out += text.substr(last)
	var locale := get_node_or_null(^"/root/Locale")
	if locale == null or locale.code == "ko":
		out = fix_josa(out)
	return out


## (이)가 → 이/가 by whether the syllable before has a final consonant, etc.
func fix_josa(text: String) -> String:
	if not "(" in text:
		return text
	var out := ""
	var last := 0
	for m in _josa_re.search_all(text):
		var prev := m.get_string(1)
		var code := prev.unicode_at(0)
		if code < 0xAC00 or code > 0xD7A3:
			continue  # not after a Hangul syllable: leave it alone
		var jong := (code - 0xAC00) % 28
		var a := m.get_string(2)
		var b := m.get_string(3)
		var pick := ""
		if a == "으" and b == "로":
			pick = "로" if jong == 0 or jong == 8 else "으로"  # ㄹ takes 로
		elif a == "이" and b == "":
			pick = "이" if jong != 0 else ""
		elif a == "아" and b == "야":
			pick = "아" if jong != 0 else "야"
		else:
			pick = a if jong != 0 else b
		out += text.substr(last, m.get_start() - last) + prev + pick
		last = m.get_end()
	out += text.substr(last)
	return out
