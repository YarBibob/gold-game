class_name HomeView
extends Control
## Твій дім: земля за обраним біомом, будинок за рівнем і вся куплена косметика.

var state: GameState
var t := 0.0

const SKY := {
	"tundra": [Color("bcd6ea"), Color("e6f0f6")],
	"hills": [Color("f0c98a"), Color("fbe3a8")],
	"tropic": [Color("8fd3e8"), Color("d9f2f7")],
	"savanna": [Color("f2c470"), Color("fbe6b8")],
	"forest": [Color("9ec8e0"), Color("dceaf2")],
	"desert": [Color("f0b06a"), Color("fadcae")],
	"taiga": [Color("a8c4d8"), Color("dde9f0")],
	"mountain": [Color("a9c6e2"), Color("e2eef6")],
}
const GROUND := {
	"tundra": Color("dfe7ea"), "hills": Color("9fb168"), "tropic": Color("4e9b4a"),
	"savanna": Color("c9a94e"), "forest": Color("6f9a55"), "desert": Color("d99a56"),
	"taiga": Color("7f9b6a"), "mountain": Color("98a98c"),
}


func _process(delta: float) -> void:
	t += delta
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	if state == null:
		return
	var w := size.x
	var h := size.y
	var biome := state.home_biome()
	var sky: Array = SKY.get(biome, SKY["hills"])
	draw_rect(Rect2(0, 0, w, h), sky[1])
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h * 0.45), Vector2(0, h * 0.45)]),
		PackedColorArray([sky[0], sky[0], sky[1], sky[1]]))
	# Сонце або місяць.
	draw_circle(Vector2(w * 0.8, h * 0.16), h * 0.07, Color(1, 1, 1, 0.55))
	_draw_backdrop(w, h, biome)
	draw_rect(Rect2(0, h * 0.45, w, h * 0.55), GROUND.get(biome, GROUND["hills"]))
	# Дорога до дому.
	draw_colored_polygon(PackedVector2Array([Vector2(w * 0.42, h), Vector2(w * 0.58, h), Vector2(w * 0.53, h * 0.62), Vector2(w * 0.47, h * 0.62)]), Color("c2a878"))

	if not state.home_chosen():
		var font := get_theme_default_font()
		draw_string(font, Vector2(w * 0.1, h * 0.55), tr("Обери країну на глобусі"), HORIZONTAL_ALIGNMENT_CENTER, w * 0.8, 22, Color("2b1f14"))
		return

	if state.has_item("pond"):
		_draw_pond(Vector2(w * 0.13, h * 0.76), w * 0.11, h * 0.05)
	if state.has_item("garden"):
		_draw_garden(Vector2(w * 0.85, h * 0.76), w * 0.15, h * 0.09)
	if state.has_item("fence"):
		_draw_fence(h * 0.63, w)
	_draw_house(Vector2(w * 0.5, h * 0.6), minf(w * 0.3, h * 0.32))
	if state.has_item("well"):
		_draw_well(Vector2(w * 0.84, h * 0.6), h * 0.045)
	if state.has_item("statue"):
		_draw_statue(Vector2(w * 0.17, h * 0.58), h * 0.14)
	if state.has_item("lamp"):
		for i in 2:
			_draw_lamp(Vector2(w * (0.42 - i * 0.04), h * (0.76 + i * 0.13)), h * 0.08)
			_draw_lamp(Vector2(w * (0.58 + i * 0.04), h * (0.76 + i * 0.13)), h * 0.08)
	if state.has_item("car"):
		_draw_car(Vector2(w * 0.76, h * 0.93), w * 0.15)
	if state.has_item("bike"):
		_draw_bike(Vector2(w * 0.33, h * 0.95), h * 0.04)
	if state.has_item("dog"):
		_draw_dog(Vector2(w * 0.62 + sin(t * 0.7) * w * 0.03, h * 0.85), h * 0.03)
	if state.has_item("sign"):
		_draw_sign(Vector2(w * 0.18, h * 0.98), w * 0.3)


func _draw_backdrop(w: float, h: float, biome: String) -> void:
	match biome:
		"mountain", "tundra", "taiga":
			for i in 4:
				var x := w * (0.1 + i * 0.26)
				var hh := h * (0.14 + 0.05 * sin(i * 2.0))
				draw_colored_polygon(PackedVector2Array([Vector2(x, h * 0.45 - hh), Vector2(x - w * 0.14, h * 0.45), Vector2(x + w * 0.14, h * 0.45)]), Color("8f8a85"))
				draw_colored_polygon(PackedVector2Array([Vector2(x, h * 0.45 - hh), Vector2(x - w * 0.04, h * 0.45 - hh * 0.6), Vector2(x + w * 0.04, h * 0.45 - hh * 0.6)]), Color("f6efe2"))
		"tropic":
			for i in 3:
				var bx := w * (0.08 + i * 0.07)
				draw_line(Vector2(bx, h * 0.45), Vector2(bx + w * 0.01, h * 0.24), Color("8a5a33"), 5.0)
				for k in 5:
					var a := -2.6 + k * 0.65
					draw_line(Vector2(bx + w * 0.01, h * 0.24), Vector2(bx + w * 0.01, h * 0.24) + Vector2.from_angle(a) * h * 0.08, Color("3f7a3a"), 5.0)
		"desert", "savanna":
			for i in 3:
				var cx := w * (0.12 + i * 0.3)
				draw_line(Vector2(cx, h * 0.45), Vector2(cx, h * 0.33), Color("6b4423"), 5.0)
				draw_circle(Vector2(cx, h * 0.31), h * 0.035, Color("4e7a3a"))
		_:
			for i in 7:
				var fx := w * (0.04 + i * 0.15)
				draw_colored_polygon(PackedVector2Array([Vector2(fx, h * 0.3), Vector2(fx - w * 0.04, h * 0.45), Vector2(fx + w * 0.04, h * 0.45)]), Color("3f7a3a"))


func _draw_house(c: Vector2, s: float) -> void:
	var lvl: int = state.home_level
	var ground := c.y + s * 0.5
	draw_circle(Vector2(c.x, ground), s * 0.7, Color(0, 0, 0, 0.08))
	match lvl:
		0:
			draw_colored_polygon(PackedVector2Array([Vector2(c.x, c.y - s * 0.3), Vector2(c.x - s * 0.5, ground), Vector2(c.x + s * 0.5, ground)]), Color("f1e3c6"))
			draw_colored_polygon(PackedVector2Array([Vector2(c.x, c.y), Vector2(c.x - s * 0.12, ground), Vector2(c.x + s * 0.12, ground)]), Color("5a3a22"))
		1:
			draw_rect(Rect2(c.x - s * 0.42, c.y, s * 0.84, s * 0.5), Color("a87a4a"))
			draw_colored_polygon(PackedVector2Array([Vector2(c.x - s * 0.5, c.y), Vector2(c.x, c.y - s * 0.38), Vector2(c.x + s * 0.5, c.y)]), Color("6b4423"))
			draw_rect(Rect2(c.x - s * 0.1, c.y + s * 0.18, s * 0.2, s * 0.32), Color("3b2614"))
			draw_rect(Rect2(c.x + s * 0.16, c.y + s * 0.1, s * 0.16, s * 0.16), Color("f1e3c6"))
		2:
			draw_rect(Rect2(c.x - s * 0.5, c.y - s * 0.05, s * 1.0, s * 0.55), Color("c69a62"))
			draw_colored_polygon(PackedVector2Array([Vector2(c.x - s * 0.6, c.y - s * 0.05), Vector2(c.x, c.y - s * 0.45), Vector2(c.x + s * 0.6, c.y - s * 0.05)]), Color("8a4b2a"))
			draw_rect(Rect2(c.x - s * 0.52, c.y + s * 0.34, s * 1.04, s * 0.06), Color("8a5a33"))
			for i in 3:
				draw_line(Vector2(c.x - s * 0.44 + i * s * 0.44, c.y + s * 0.34), Vector2(c.x - s * 0.44 + i * s * 0.44, c.y + s * 0.5), Color("8a5a33"), 4.0)
			draw_rect(Rect2(c.x - s * 0.09, c.y + s * 0.12, s * 0.18, s * 0.38), Color("3b2614"))
			for i in 2:
				draw_rect(Rect2(c.x + (s * 0.22 if i == 0 else -s * 0.4), c.y + s * 0.08, s * 0.18, s * 0.18), Color("f1e3c6"))
		_:
			var wide: float = s * (1.25 if lvl == 3 else 1.4)
			draw_rect(Rect2(c.x - wide * 0.5, c.y - s * 0.1, wide, s * 0.6), Color("e4d7bd"))
			draw_colored_polygon(PackedVector2Array([Vector2(c.x - wide * 0.56, c.y - s * 0.1), Vector2(c.x, c.y - s * 0.52), Vector2(c.x + wide * 0.56, c.y - s * 0.1)]), Color("6b4423"))
			for i in 4:
				var px := c.x - wide * 0.38 + i * wide * 0.25
				draw_rect(Rect2(px - s * 0.035, c.y + s * 0.12, s * 0.07, s * 0.38), Color("f7f2e6"))
			draw_rect(Rect2(c.x - s * 0.1, c.y + s * 0.16, s * 0.2, s * 0.34), Color("5a3a22"))
			for i in 4:
				draw_rect(Rect2(c.x - wide * 0.44 + i * wide * 0.26, c.y - s * 0.02, s * 0.14, s * 0.12), Color("9ec6dd"))
			if lvl == 4:
				# Вежа з годинником.
				draw_rect(Rect2(c.x + wide * 0.5 - s * 0.22, c.y - s * 0.75, s * 0.22, s * 1.25), Color("e4d7bd"))
				draw_colored_polygon(PackedVector2Array([Vector2(c.x + wide * 0.5 - s * 0.28, c.y - s * 0.75), Vector2(c.x + wide * 0.5 - s * 0.11, c.y - s * 1.0), Vector2(c.x + wide * 0.5 + s * 0.06, c.y - s * 0.75)]), Color("6b4423"))
				draw_circle(Vector2(c.x + wide * 0.5 - s * 0.11, c.y - s * 0.58), s * 0.07, Color("f7f2e6"))
	if state.has_item("flag"):
		var top := Vector2(c.x, c.y - s * (0.45 if lvl >= 2 else 0.4))
		draw_line(top, top - Vector2(0, s * 0.3), Color("6b4423"), 2.5)
		var fl := top - Vector2(0, s * 0.3)
		draw_colored_polygon(PackedVector2Array([fl, fl + Vector2(s * 0.22, s * 0.06), fl + Vector2(0, s * 0.12)]), Color("c0392b"))
	if state.has_item("weather"):
		var wp := Vector2(c.x + s * 0.3, c.y - s * (0.5 if lvl >= 2 else 0.42))
		draw_line(wp, wp - Vector2(0, s * 0.18), Color("5c6166"), 2.0)
		draw_set_transform(wp - Vector2(0, s * 0.2), sin(t * 1.5) * 0.5)
		draw_colored_polygon(PackedVector2Array([Vector2(-s * 0.1, 0), Vector2(s * 0.12, -s * 0.05), Vector2(s * 0.12, s * 0.05)]), Color("3b3b3b"))
		draw_set_transform(Vector2.ZERO)


func _draw_fence(y: float, w: float) -> void:
	for i in 16:
		var x := w * 0.04 + i * w * 0.06
		if absf(x - w * 0.5) < w * 0.09:
			continue
		draw_line(Vector2(x, y), Vector2(x, y + 26), Color("d9c49c"), 4.0)
	draw_line(Vector2(w * 0.04, y + 8), Vector2(w * 0.41, y + 8), Color("d9c49c"), 3.0)
	draw_line(Vector2(w * 0.59, y + 8), Vector2(w * 0.96, y + 8), Color("d9c49c"), 3.0)


func _draw_statue(c: Vector2, s: float) -> void:
	draw_rect(Rect2(c.x - s * 0.22, c.y + s * 0.5, s * 0.44, s * 0.3), Color("9a958c"))
	draw_rect(Rect2(c.x - s * 0.1, c.y + s * 0.05, s * 0.2, s * 0.45), Color("c2bdb2"))
	draw_circle(Vector2(c.x, c.y - s * 0.05), s * 0.11, Color("c2bdb2"))
	draw_rect(Rect2(c.x - s * 0.18, c.y - s * 0.14, s * 0.36, s * 0.05), Color("c2bdb2"))
	draw_line(Vector2(c.x + s * 0.1, c.y + s * 0.12), Vector2(c.x + s * 0.3, c.y - s * 0.15), Color("c2bdb2"), 4.0)
	draw_circle(Vector2(c.x + s * 0.32, c.y - s * 0.2), s * 0.07, Color("f2b632"))


func _draw_car(c: Vector2, w: float) -> void:
	draw_rect(Rect2(c.x - w * 0.5, c.y - w * 0.22, w, w * 0.26), Color("8c3b2f"))
	draw_rect(Rect2(c.x - w * 0.26, c.y - w * 0.42, w * 0.5, w * 0.22), Color("a84a3a"))
	draw_rect(Rect2(c.x - w * 0.2, c.y - w * 0.38, w * 0.18, w * 0.14), Color("cfe3ef"))
	draw_circle(Vector2(c.x - w * 0.28, c.y + w * 0.04), w * 0.12, Color("2b2522"))
	draw_circle(Vector2(c.x + w * 0.28, c.y + w * 0.04), w * 0.12, Color("2b2522"))


func _draw_bike(c: Vector2, s: float) -> void:
	draw_arc(Vector2(c.x - s, c.y), s, 0, TAU, 16, Color("2b2522"), 2.5)
	draw_arc(Vector2(c.x + s, c.y), s, 0, TAU, 16, Color("2b2522"), 2.5)
	draw_line(Vector2(c.x - s, c.y), Vector2(c.x, c.y - s), Color("2f6fb0"), 2.5)
	draw_line(Vector2(c.x + s, c.y), Vector2(c.x, c.y - s), Color("2f6fb0"), 2.5)
	draw_line(Vector2(c.x - s, c.y), Vector2(c.x + s, c.y), Color("2f6fb0"), 2.5)


func _draw_dog(c: Vector2, s: float) -> void:
	draw_rect(Rect2(c.x - s, c.y - s * 0.5, s * 2.0, s), Color("b5793c"))
	draw_circle(Vector2(c.x + s, c.y - s * 0.6), s * 0.55, Color("b5793c"))
	draw_line(Vector2(c.x - s, c.y - s * 0.4), Vector2(c.x - s * 1.6, c.y - s * (0.9 + 0.2 * sin(t * 8.0))), Color("b5793c"), 3.0)
	for i in 4:
		draw_line(Vector2(c.x - s * 0.8 + i * s * 0.5, c.y + s * 0.5), Vector2(c.x - s * 0.8 + i * s * 0.5, c.y + s), Color("8a5a2a"), 3.0)


func _draw_well(c: Vector2, s: float) -> void:
	draw_rect(Rect2(c.x - s, c.y, s * 2, s), Color("9a958c"))
	draw_line(Vector2(c.x - s, c.y), Vector2(c.x - s, c.y - s * 1.2), Color("6b4423"), 3.0)
	draw_line(Vector2(c.x + s, c.y), Vector2(c.x + s, c.y - s * 1.2), Color("6b4423"), 3.0)
	draw_colored_polygon(PackedVector2Array([Vector2(c.x - s * 1.3, c.y - s * 1.2), Vector2(c.x, c.y - s * 1.9), Vector2(c.x + s * 1.3, c.y - s * 1.2)]), Color("8a4b2a"))


func _draw_lamp(c: Vector2, s: float) -> void:
	draw_line(c, c - Vector2(0, s), Color("3b3b3b"), 3.0)
	draw_circle(c - Vector2(0, s * 1.1), s * 0.16, Color("ffe08a"))


func _draw_pond(c: Vector2, rw: float, rh: float) -> void:
	draw_set_transform(c, 0.0, Vector2(1.0, rh / rw))
	draw_circle(Vector2.ZERO, rw, Color("4f8fc4"))
	draw_set_transform(Vector2.ZERO)
	for i in 2:
		var d := Vector2(sin(t * 0.6 + i * 2.0) * rw * 0.4, cos(t * 0.5 + i) * rh * 0.3)
		draw_circle(c + d, rh * 0.2, Color("f3e6cc"))
		draw_circle(c + d + Vector2(rh * 0.2, -rh * 0.12), rh * 0.1, Color("f3e6cc"))


func _draw_garden(c: Vector2, gw: float, gh: float) -> void:
	draw_rect(Rect2(c.x - gw * 0.5, c.y - gh * 0.5, gw, gh), Color("6b4a2b"))
	for i in 4:
		for k in 2:
			var p := Vector2(c.x - gw * 0.35 + i * gw * 0.23, c.y - gh * 0.2 + k * gh * 0.45)
			draw_circle(p, gh * 0.12, Color("4e9b4a"))
			draw_circle(p + Vector2(0, -gh * 0.1), gh * 0.07, Color("c0392b"))


func _draw_sign(c: Vector2, w: float) -> void:
	var font := get_theme_default_font()
	var text: String = state.city_name if state.city_name != "" else tr("Моє місто")
	var box := Rect2(c.x - w * 0.5, c.y - 46, w, 34)
	draw_rect(box, Color("6b4423"))
	draw_rect(box.grow(-4), Color("8a5a33"))
	draw_line(Vector2(c.x - w * 0.4, c.y - 12), Vector2(c.x - w * 0.4, c.y), Color("5a3a22"), 4.0)
	draw_line(Vector2(c.x + w * 0.4, c.y - 12), Vector2(c.x + w * 0.4, c.y), Color("5a3a22"), 4.0)
	draw_string(font, Vector2(box.position.x, box.position.y + 25), text, HORIZONTAL_ALIGNMENT_CENTER, w, 20, Color("f3e6cc"))
