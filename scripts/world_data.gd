class_name WorldData
extends RefCounted
## Контури країн (Natural Earth, 1:110m, спрощені) для глобуса.
## Кожна країна: назва, код, центр [lat, lon] і кільця — пласкі масиви lon,lat.

const PATH := "res://data/countries.json"

static var _list: Array = []


static func countries() -> Array:
	if not _list.is_empty():
		return _list
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		push_error("Немає файлу країн")
		return _list
	var raw := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		return _list
	_list = parsed.get("countries", [])
	return _list


static func count() -> int:
	return countries().size()


static func get_by_iso(iso: String) -> Dictionary:
	for c in countries():
		if String(c["iso"]) == iso:
			return c
	return {}


static func name_of(iso: String) -> String:
	var c := get_by_iso(iso)
	return String(c["n"]) if not c.is_empty() else ""


static func center_of(iso: String) -> Vector2:
	var c := get_by_iso(iso)
	if c.is_empty():
		return Vector2.ZERO
	return Vector2(float(c["c"][0]), float(c["c"][1]))   # (lat, lon)


## Природа місця за широтою — щоб краєвид удома пасував до країни.
static func biome_for(lat: float) -> String:
	var a := absf(lat)
	if a >= 60.0:
		return "tundra"
	if a >= 50.0:
		return "taiga"
	if a >= 35.0:
		return "forest"
	if a >= 23.0:
		return "desert"
	return "tropic"


static func note_for(lat: float) -> String:
	match biome_for(lat):
		"tundra": return "сніг, сяйво й довга зима"
		"taiga": return "тайга, озера й гриби"
		"forest": return "ліси, поля й чотири пори року"
		"desert": return "суха земля й гаряче сонце"
		_: return "спека, пальми й зливи"
