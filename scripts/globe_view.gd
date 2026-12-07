class_name GlobeView
extends Control
## Глобус із усіма країнами: крутиться сам, тягнеться пальцем, країну можна тицьнути й обрати.

signal country_picked(iso: String)

const OCEAN := Color("2d5f8a")
const OCEAN_LIGHT := Color("3b76a6")
const BORDER := Color("1d2b36")
const PICKED := Color("f2b632")

## Кілька землистих відтінків, щоб сусідні країни відрізнялися.
const PALETTE := [
	Color("6f9a4e"), Color("8aa85a"), Color("a8a05c"), Color("c0a267"),
	Color("7fa37a"), Color("9d8f5f"), Color("b2b06a"), Color("8f9e5a"),
]

var state: GameState
var spin := 0.0
var tilt := 12.0
var zoom := 1.0
var auto_spin := true
var picked_iso := ""
var _down := false
var _moved := 0.0
var _last := Vector2.ZERO
var _cache: Array = []        # [{iso, name, polys: Array[PackedVector2Array]}]


const ZOOM_MIN := 1.0
const ZOOM_MAX := 4.0

var _touches := {}            # індекс пальця -> позиція (для щипка)
var _pinch_dist := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if auto_spin:
		spin = fmod(spin + delta * 6.0, 360.0)
	queue_redraw()


func radius() -> float:
	return minf(size.x, size.y) * 0.46 * zoom


func set_zoom(z: float) -> void:
	zoom = clampf(z, ZOOM_MIN, ZOOM_MAX)
	queue_redraw()


func center() -> Vector2:
	return size / 2.0


## Ортографічна проекція з нахилом: (lat, lon) -> точка на екрані.
func project(lat: float, lon: float) -> Dictionary:
	var v := _unit(lat, lon)
	return {"pos": _to_screen(v), "front": v.z > 0.0, "z": v.z}


## Точка на сфері з урахуванням обертання й нахилу.
func _unit(lat: float, lon: float) -> Vector3:
	var la := deg_to_rad(lat)
	var lo := deg_to_rad(lon + spin)
	var x := cos(la) * sin(lo)
	var y := sin(la)
	var z := cos(la) * cos(lo)
	var ti := deg_to_rad(tilt)
	return Vector3(x, y * cos(ti) - z * sin(ti), y * sin(ti) + z * cos(ti))


func _to_screen(v: Vector3) -> Vector2:
	return center() + Vector2(v.x, -v.y) * radius()


func _gui_input(event: InputEvent) -> void:
	# Щипок двома пальцями — масштаб.
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
		else:
			_touches.erase(event.index)
			_pinch_dist = 0.0
		if _touches.size() >= 2:
			_down = false
			return
		_press(event.pressed, event.position)
		return
	if event is InputEventScreenDrag:
		_touches[event.index] = event.position
		if _touches.size() >= 2:
			var keys := _touches.keys()
			var d: float = (_touches[keys[0]] as Vector2).distance_to(_touches[keys[1]])
			if _pinch_dist > 0.0 and d > 0.0:
				set_zoom(zoom * (d / _pinch_dist))
			_pinch_dist = d
			auto_spin = false
			return
		_drag(event.position)
		return
	if event is InputEventMagnifyGesture:
		set_zoom(zoom * event.factor)
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			set_zoom(zoom * 1.12)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			set_zoom(zoom / 1.12)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_press(event.pressed, event.position)
		return
	if event is InputEventMouseMotion and _down:
		_drag(event.position)


## Поверхня йде за пальцем: ведеш униз — глобус котиться вниз, угору — вгору.
func _drag(pos: Vector2) -> void:
	var d: Vector2 = pos - _last
	_last = pos
	_moved += d.length()
	spin = fmod(spin + d.x * 0.35 / zoom + 360.0, 360.0)
	tilt = clampf(tilt + d.y * 0.3 / zoom, -85.0, 85.0)


func _press(pressed: bool, pos: Vector2) -> void:
	if pressed:
		_down = true
		_moved = 0.0
		_last = pos
		auto_spin = false
	else:
		_down = false
		auto_spin = true
		if _moved < 10.0:
			_pick(pos)


func _pick(pos: Vector2) -> void:
	if pos.distance_to(center()) > radius():
		return
	for e in _cache:
		for poly in e["polys"]:
			var pts: PackedVector2Array = poly["pts"]
			if pts.size() > 2 and Geometry2D.is_point_in_polygon(pos, pts):
				picked_iso = e["iso"]
				country_picked.emit(e["iso"])
				return


func _build_cache() -> void:
	_cache.clear()
	for c in WorldData.countries():
		var polys: Array = []
		for ring in c["p"]:
			# Спершу — точки на сфері, тоді відрізаємо те, що за обрієм.
			var vs: Array[Vector3] = []
			var i := 0
			while i < ring.size():
				vs.append(_unit(float(ring[i + 1]), float(ring[i])))
				i += 2
			var pts := _clip_to_front(vs)
			if pts.size() > 2 and _poly_area(pts) > 6.0:
				# Якщо після відрізання контур сам себе перетинає, заливка не вийде —
				# тоді малюємо лише обрис.
				var fillable := not Geometry2D.triangulate_polygon(pts).is_empty()
				polys.append({"pts": pts, "fill": fillable})
		if not polys.is_empty():
			_cache.append({"iso": String(c["iso"]), "name": String(c["n"]), "polys": polys})


## Залишає видиму частину кільця, а на межі кулі ставить точку рівно на краю.
func _clip_to_front(vs: Array[Vector3]) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := vs.size()
	if n < 3:
		return out
	for i in n:
		var a: Vector3 = vs[i]
		var b: Vector3 = vs[(i + 1) % n]
		var a_in: bool = a.z > 0.0
		var b_in: bool = b.z > 0.0
		if a_in:
			out.append(_to_screen(a))
		if a_in != b_in:
			var t: float = a.z / (a.z - b.z)
			var m: Vector3 = a.lerp(b, t)
			var len2 := Vector2(m.x, m.y).length()
			if len2 > 0.0001:
				out.append(center() + Vector2(m.x, -m.y) / len2 * radius())
	return out


func _poly_area(p: PackedVector2Array) -> float:
	var s := 0.0
	for i in p.size():
		var a := p[i]
		var b := p[(i + 1) % p.size()]
		s += a.x * b.y - b.x * a.y
	return absf(s) * 0.5


func _draw() -> void:
	var c := center()
	var r := radius()
	draw_circle(c, r, OCEAN)
	draw_circle(c - Vector2(r * 0.22, r * 0.22), r * 0.7, OCEAN_LIGHT)

	# Паралелі та меридіани — тільки на видимому боці.
	for lat in range(-60, 90, 30):
		_draw_grid_line(float(lat), true)
	for lon in range(0, 360, 30):
		_draw_grid_line(float(lon), false)

	_build_cache()
	var sel: String = state.home_country if state != null else ""
	for i in _cache.size():
		var e: Dictionary = _cache[i]
		var col: Color = PALETTE[hash(e["iso"]) % PALETTE.size()]
		if e["iso"] == sel:
			col = PICKED
		for poly in e["polys"]:
			var pts: PackedVector2Array = poly["pts"]
			if poly["fill"]:
				draw_colored_polygon(pts, col)
			draw_polyline(pts, BORDER, 1.0, true)

	# Країна, на яку впав вибір — підпис.
	if sel != "":
		var nm := tr(WorldData.name_of(sel))
		var ctr := WorldData.center_of(sel)
		var pr := project(ctr.x, ctr.y)
		if pr["front"] and nm != "":
			var font := get_theme_default_font()
			var w := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
			var box := Rect2(pr["pos"] + Vector2(-w / 2 - 7, 10), Vector2(w + 14, 24))
			box.position.x = clampf(box.position.x, 2, size.x - box.size.x - 2)
			box.position.y = clampf(box.position.y, 2, size.y - box.size.y - 2)
			draw_circle(pr["pos"], 4.0, Color("1d1712"))
			draw_rect(box, Color(0.11, 0.09, 0.07, 0.88))
			draw_string(font, box.position + Vector2(7, 17), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, PICKED)

	# Край кулі.
	for i in 5:
		draw_arc(c, r - i * 1.1, 0, TAU, 72, Color(0, 0, 0, 0.05 + i * 0.012), 2.0, true)
	draw_arc(c, r, 0, TAU, 72, Color("16110d"), 3.0, true)


func _draw_grid_line(value: float, is_lat: bool) -> void:
	var pts := PackedVector2Array()
	for k in 73:
		var t := -180.0 + k * 5.0
		var pr := project(value if is_lat else t * 0.5, t if is_lat else value)
		if pr["front"]:
			pts.append(pr["pos"])
		else:
			if pts.size() > 1:
				draw_polyline(pts, Color(1, 1, 1, 0.1), 1.0, true)
			pts = PackedVector2Array()
	if pts.size() > 1:
		draw_polyline(pts, Color(1, 1, 1, 0.1), 1.0, true)
