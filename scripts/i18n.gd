class_name I18n
extends Translation
## Англійська мова для гри. Тексти в коді лишаються українськими, а цей переклад
## підміняє їх на льоту — і прості рядки, і складені («Продано 3.0 г по $12…»).
## Шаблони з %d/%s/%.1f розпізнаються в готовому тексті, а шматки, складені
## докупи, перекладаються по черзі.

const DATA_PATH := "res://data/en.json"
const LETTERS := "A-Za-zА-Яа-яІіЇїЄєҐґ'’"

static var _instance: I18n
static var lang := "uk"

var exact := {}
var by_char := {}      # перша літера шаблону -> [шаблони]
var wild: Array = []   # шаблони, що починаються з %
var cache := {}
var _cyr := RegEx.new()
var _ph := RegEx.new()


## Увімкнути мову: "uk" або "en". Порожньо — за мовою браузера/системи.
static func apply(code: String) -> String:
	if code == "":
		code = "uk" if OS.get_locale_language() in ["uk", "ru", "be"] else "en"
	lang = code
	if _instance == null:
		_instance = I18n.new()
	TranslationServer.remove_translation(_instance)
	if code == "en":
		TranslationServer.add_translation(_instance)
	TranslationServer.set_locale(code)
	return code


func _init() -> void:
	locale = "en"
	_cyr.compile("[А-Яа-яІіЇїЄєҐґ]")
	_ph.compile("%(%|[-0-9.]*[dsf])")
	var f := FileAccess.open(DATA_PATH, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_DICTIONARY:
		return
	for k in data:
		exact[k] = str(data[k])
		_add_template(k, str(data[k]))


func _get_message(src_message: StringName, _context: StringName) -> StringName:
	return StringName(translate(String(src_message)))


func translate(s: String) -> String:
	if cache.has(s):
		return cache[s]
	var r := s
	if _cyr.search(s) != null:
		if exact.has(s):
			r = exact[s]
		else:
			var lines := s.split("\n")
			for i in lines.size():
				lines[i] = _line(lines[i])
			r = "\n".join(lines)
	if cache.size() > 4000:
		cache.clear()
	cache[s] = r
	return r


func _esc(t: String) -> String:
	var out := ""
	for ch in t:
		if "\\.^$|?*+()[]{}/-".contains(ch):
			out += "\\"
		out += ch
	return out


func _add_template(src: String, dst: String) -> void:
	# Шаблон без жодного українського слова (типу «%s%s») ловив би все підряд.
	if _cyr.search(_ph.sub(src, "", true)) == null:
		return
	var pat := "\\G"
	var kinds: Array = []
	var pos := 0
	var matches := _ph.search_all(src)
	for mi in matches.size():
		var m: RegExMatch = matches[mi]
		pat += _esc(src.substr(pos, m.get_start() - pos))
		var t := m.get_string(1)
		if t == "%":
			pat += "%"
		elif t.ends_with("s"):
			var last := mi == matches.size() - 1 and m.get_end() == src.length()
			pat += "(.+)" if last else "(.+?)"
			kinds.append("s")
		elif t.ends_with("d"):
			pat += "(-?\\d+)"
			kinds.append("n")
		else:
			pat += "(-?\\d+(?:\\.\\d+)?)"
			kinds.append("n")
		pos = m.get_end()
	pat += _esc(src.substr(pos))
	var last_ch := src.substr(src.length() - 1)
	if _is_letter(last_ch):
		pat += "(?![" + LETTERS + "])"
	var re := RegEx.new()
	if re.compile(pat) != OK:
		return
	var tpl := {"re": re, "dst": dst, "kinds": kinds, "starts_letter": _is_letter(src.substr(0, 1))}
	if src.begins_with("%") and not src.begins_with("%%"):
		wild.append(tpl)
	else:
		var k := src.substr(0, 1)
		if not by_char.has(k):
			by_char[k] = []
		by_char[k].append(tpl)


func _is_letter(ch: String) -> bool:
	if ch == "":
		return false
	var c := ch.unicode_at(0)
	return (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or (c >= 0x400 and c <= 0x4FF)


## Розбирає рядок на відомі шматки зліва направо, беручи найдовший збіг.
func _line(s: String) -> String:
	if s == "" or _cyr.search(s) == null:
		return s
	if exact.has(s):
		return exact[s]
	var out := ""
	var pos := 0
	var n := s.length()
	while pos < n:
		var best: RegExMatch = null
		var best_tpl: Dictionary = {}
		var mid_word := pos > 0 and _is_letter(s.substr(pos - 1, 1))
		var cands: Array = by_char.get(s.substr(pos, 1), [])
		for gi in 2:
			var group: Array = cands if gi == 0 else wild
			for tpl in group:
				if mid_word and (gi == 1 or tpl["starts_letter"]):
					continue
				var m: RegExMatch = tpl["re"].search(s, pos)
				if m != null and m.get_start() == pos and m.get_end() > pos:
					if best == null or m.get_end() > best.get_end():
						best = m
						best_tpl = tpl
		if best == null:
			out += s.substr(pos, 1)
			pos += 1
			continue
		out += _render(best_tpl, best)
		pos = best.get_end()
	return out


func _render(tpl: Dictionary, m: RegExMatch) -> String:
	var dst: String = tpl["dst"]
	var kinds: Array = tpl["kinds"]
	var out := ""
	var pos := 0
	var gi := 1
	for pm in _ph.search_all(dst):
		out += dst.substr(pos, pm.get_start() - pos)
		var t := pm.get_string(1)
		if t == "%":
			out += "%"
		else:
			var v := m.get_string(gi)
			out += _line(v) if gi - 1 < kinds.size() and kinds[gi - 1] == "s" else v
			gi += 1
		pos = pm.get_end()
	return out + dst.substr(pos)
