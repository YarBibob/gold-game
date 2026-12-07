class_name MapView
extends Control
## Намальована мапа краю: гори з тінями, річка, ліси, табір, ділянки,
## знаки з путівника, кола старих карт, роботяги й туман.

signal point_selected(p: Vector2)

const INK := Color("2b1f14")
const GOLD := Color("f2b632")

var state: GameState
var selected := Vector2(-1, -1)
var pulse := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	resized.connect(queue_redraw)


func _process(delta: float) -> void:
	pulse += delta
	if is_visible_in_tree():
		queue_redraw()


func set_state(s: GameState) -> void:
	state = s
	selected = Vector2(-1, -1)
	queue_redraw()


func _scale() -> float:
	return minf(size.x / GameState.WORLD.x, size.y / GameState.WORLD.y)


func _offset() -> Vector2:
	return (size - GameState.WORLD * _scale()) / 2.0


func to_screen(p: Vector2) -> Vector2:
	return _offset() + p * _scale()


func to_world(s: Vector2) -> Vector2:
	return (s - _offset()) / _scale()


func _gui_input(event: InputEvent) -> void:
	var pos := Vector2.ZERO
	var hit := false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pos = event.position
		hit = true
	elif event is InputEventScreenTouch and event.pressed:
		pos = event.position
		hit = true
	if not hit or state == null:
		return
	var w := to_world(pos)
	if w.x < 0 or w.y < 0 or w.x > GameState.WORLD.x or w.y > GameState.WORLD.y:
		return
	var si := state.site_at(w, 0.06)
	if si >= 0:
		w = state.sites[si]["pos"]
	selected = w
	point_selected.emit(w)
	accept_event()


# ---------------------------------------------------------------- малювання

func _draw() -> void:
	if state == null:
		return
	var k := _scale()
	var o := _offset()
	var font := get_theme_default_font()
	draw_rect(Rect2(Vector2.ZERO, size), Color("1d1712"))

	# Земля: від сіро-кам'яної на півночі до зеленої долини.
	var tl := o
	var br := o + GameState.WORLD * k
	draw_polygon(
		PackedVector2Array([tl, Vector2(br.x, tl.y), br, Vector2(tl.x, br.y)]),
		PackedColorArray([Color("b7a98e"), Color("b7a98e"), Color("8fb36b"), Color("8fb36b")]))
	var mid_y := o.y + 0.55 * k
	draw_polygon(
		PackedVector2Array([Vector2(tl.x, mid_y), Vector2(br.x, mid_y), br, Vector2(tl.x, br.y)]),
		PackedColorArray([Color("a6b57e"), Color("a6b57e"), Color("86ad64"), Color("86ad64")]))

	# Горизонталі.
	for band in 4:
		var pts := PackedVector2Array()
		for i in 21:
			var x := i / 20.0
			var y := 0.36 + band * 0.07 + sin(x * 7.0 + band) * 0.02
			pts.append(to_screen(Vector2(x, y)))
		draw_polyline(pts, Color(0.35, 0.3, 0.24, 0.25), 1.2, true)

	# Пагорби.
	for h in state.hills:
		var c := to_screen(h)
		draw_arc(c, 0.05 * k, PI, TAU, 14, Color(0.35, 0.3, 0.18, 0.45), 2.5, true)
		draw_arc(c + Vector2(0.03 * k, 0.012 * k), 0.035 * k, PI, TAU, 12, Color(0.35, 0.3, 0.18, 0.35), 2.0, true)

	# Гори з тінню й сніговою шапкою.
	var sorted_peaks := state.peaks.duplicate()
	sorted_peaks.sort_custom(func(a, b): return a["pos"].y < b["pos"].y)
	for p in sorted_peaks:
		var c := to_screen(p["pos"])
		var s: float = p["size"] * k
		var top := c + Vector2(0, -s)
		var l := c + Vector2(-s * 0.95, s * 0.35)
		var r := c + Vector2(s * 0.95, s * 0.35)
		draw_colored_polygon(PackedVector2Array([top, l, r]), Color("a29481"))
		draw_colored_polygon(PackedVector2Array([top, c + Vector2(s * 0.15, s * 0.35), r]), Color("7c6f60"))
		draw_colored_polygon(PackedVector2Array([top, top.lerp(l, 0.28), top.lerp(c, 0.32), top.lerp(r, 0.28)]), Color("f5efe4"))

	# Розлом (розділ 6).
	if state.chapters[5]:
		var fp := PackedVector2Array()
		for q in state.fault:
			fp.append(to_screen(q))
		draw_dashed_polyline(fp, Color("a3201a"), 3.0, 8.0)

	# Річка.
	var rp := PackedVector2Array()
	for q in state.river:
		rp.append(to_screen(q))
	draw_polyline(rp, Color("3f7fb6"), 0.045 * k, true)
	draw_polyline(rp, Color("5b98cc"), 0.03 * k, true)
	_draw_flow(rp)

	# Ліси.
	for t in state.trees:
		var c := to_screen(t)
		var s := 0.022 * k
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s * 1.7), c + Vector2(-s, s * 0.3), c + Vector2(s, s * 0.3)]), Color("44703a"))
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s * 1.7), c + Vector2(s * 0.15, s * 0.3), c + Vector2(s, s * 0.3)]), Color("355a2c"))

	# Кола старих карт.
	for m in state.old_maps:
		var c := to_screen(m["center"])
		draw_circle(c, m["radius"] * k, Color(0.95, 0.71, 0.2, 0.12))
		_draw_dashed_circle(c, m["radius"] * k, Color("8a3b12"), 2.0)

	# Знаки з путівника.
	for s in state.visible_signs():
		_draw_sign(to_screen(s["pos"]), s["kind"], k)

	# Стежки роботяг.
	for w in state.workers:
		if w["state"] == "travel":
			draw_dashed_line(to_screen(w["pos"]), to_screen(w["to"]), INK, 2.0, 6.0)

	# Табір.
	_draw_camp(to_screen(GameState.CAMP), k)

	# Чужі заявки.
	for r in state.rivals:
		var rc := to_screen(r["pos"])
		draw_rect(Rect2(rc + Vector2(-1.5, -0.05 * k), Vector2(3, 0.05 * k)), Color("3b3b3b"))
		draw_colored_polygon(PackedVector2Array([rc + Vector2(1.5, -0.05 * k), rc + Vector2(0.035 * k, -0.04 * k), rc + Vector2(1.5, -0.03 * k)]), Color("6f6f6f"))
		draw_arc(rc, 0.03 * k, 0, TAU, 20, Color(0.45, 0.45, 0.45, 0.8), 2.0, true)

	# Ділянки.
	for i in state.sites.size():
		var st: Dictionary = state.sites[i]
		var c := to_screen(st["pos"])
		if st.get("tutorial", false):
			var r := 0.04 * k * (1.0 + 0.12 * sin(pulse * 3.0))
			draw_circle(c, r * 1.6, Color(1.0, 0.82, 0.25, 0.25))
			draw_arc(c, r, 0, TAU, 24, GOLD, 3.0, true)
		draw_rect(Rect2(c + Vector2(-1.5, -0.05 * k), Vector2(3, 0.05 * k)), Color("3b2614"))
		draw_colored_polygon(PackedVector2Array([c + Vector2(1.5, -0.05 * k), c + Vector2(0.035 * k, -0.04 * k), c + Vector2(1.5, -0.03 * k)]), Color("c0392b"))
		if st["sacks"] > 0:
			draw_circle(c + Vector2(-0.012 * k, 0.004 * k), 0.008 * k, Color(0.15, 0.1, 0.07))

	# Роботяги.
	for w in state.workers:
		if w["state"] in ["camp", "wash", "rest_camp"]:
			continue
		_draw_worker(to_screen(w["pos"]), w["color"], k, w["state"] == "action")

	# Туман.
	_draw_fog(k, o)

	# Назви.
	var used: Array[Rect2] = []
	for l in state.landmarks:
		if not state.is_revealed(l["pos"]):
			continue
		var c := to_screen(l["pos"]) + Vector2(0, 0.045 * k)
		var fs := 15
		var tw := font.get_string_size(tr(l["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var box := Rect2(c - Vector2(tw / 2 + 6, 15), Vector2(tw + 12, 21))
		for tries in 4:
			var hit := false
			for u in used:
				if u.intersects(box):
					hit = true
			if not hit:
				break
			box.position.y += 24
		box.position.x = clampf(box.position.x, o.x + 2, o.x + GameState.WORLD.x * k - box.size.x - 2)
		used.append(box)
		draw_rect(box, Color(0.95, 0.9, 0.78, 0.8))
		draw_string(font, box.position + Vector2(6, 15), tr(l["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, INK)
	var tc := to_screen(GameState.CAMP) + Vector2(0, 0.06 * k)
	draw_string(font, tc - Vector2(28, 0), tr("Табір"), HORIZONTAL_ALIGNMENT_CENTER, 56, 16, INK)

	# Вибране місце.
	if selected.x >= 0:
		var c := to_screen(selected)
		var r := 0.03 * k
		draw_arc(c, r, 0, TAU, 24, Color.WHITE, 3.0, true)
		draw_line(c + Vector2(-r * 1.5, 0), c + Vector2(-r * 0.6, 0), Color.WHITE, 2.0)
		draw_line(c + Vector2(r * 0.6, 0), c + Vector2(r * 1.5, 0), Color.WHITE, 2.0)
		draw_line(c + Vector2(0, -r * 1.5), c + Vector2(0, -r * 0.6), Color.WHITE, 2.0)
		draw_line(c + Vector2(0, r * 0.6), c + Vector2(0, r * 1.5), Color.WHITE, 2.0)

	# Компас.
	var cc := o + Vector2(GameState.WORLD.x * k - 34, GameState.WORLD.y * k - 40)
	draw_circle(cc, 22, Color(0.95, 0.9, 0.78, 0.85))
	draw_colored_polygon(PackedVector2Array([cc + Vector2(0, -17), cc + Vector2(5, 0), cc + Vector2(-5, 0)]), Color("c0392b"))
	draw_colored_polygon(PackedVector2Array([cc + Vector2(0, 17), cc + Vector2(5, 0), cc + Vector2(-5, 0)]), INK)
	draw_string(font, cc + Vector2(-8, -24), tr("Пн"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("f3e6cc"))


func _draw_flow(rp: PackedVector2Array) -> void:
	var t := fmod(pulse * 0.6, 1.0)
	for i in range(0, rp.size() - 1, 2):
		var a := rp[i].lerp(rp[i + 1], t)
		var b := rp[i].lerp(rp[i + 1], minf(t + 0.35, 1.0))
		draw_line(a, b, Color(1, 1, 1, 0.45), 2.0)


func _draw_sign(c: Vector2, kind: String, k: float) -> void:
	var s := 0.014 * k
	match kind:
		"quartz":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s, s), c + Vector2(-s * 0.4, -s * 1.3), c + Vector2(0, s)]), Color("f7f7fb"))
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, s), c + Vector2(s * 0.5, -s), c + Vector2(s, s)]), Color("e3e6f0"))
			draw_polyline(PackedVector2Array([c + Vector2(-s, s), c + Vector2(-s * 0.4, -s * 1.3), c + Vector2(0, s), c + Vector2(s * 0.5, -s), c + Vector2(s, s)]), Color("8a93a8"), 1.2)
		"black_sand":
			for d in [Vector2(-0.6, 0), Vector2(0.5, -0.4), Vector2(0.2, 0.6), Vector2(-0.2, -0.7), Vector2(0.9, 0.3)]:
				draw_circle(c + d * s, s * 0.35, Color("231d1a"))
		"rust":
			draw_circle(c, s * 1.1, Color(0.66, 0.29, 0.12, 0.55))
			draw_circle(c + Vector2(s * 0.6, -s * 0.3), s * 0.6, Color(0.66, 0.29, 0.12, 0.6))


func _draw_camp(c: Vector2, k: float) -> void:
	var s := 0.045 * k
	draw_circle(c + Vector2(0, s * 0.45), s * 1.2, Color(0, 0, 0, 0.12))
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s), c + Vector2(-s, s * 0.5), c + Vector2(s, s * 0.5)]), Color("f1e3c6"))
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.3, s * 0.5), c + Vector2(s, s * 0.5)]), Color("d9c49c"))
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s * 0.2), c + Vector2(-s * 0.25, s * 0.5), c + Vector2(s * 0.25, s * 0.5)]), Color("5a3a22"))
	if state.lvl("tent") > 1:
		var c2 := c + Vector2(s * 1.5, s * 0.25)
		draw_colored_polygon(PackedVector2Array([c2 + Vector2(0, -s * 0.7), c2 + Vector2(-s * 0.7, s * 0.4), c2 + Vector2(s * 0.7, s * 0.4)]), Color("e9d2a6"))
	var f := c + Vector2(-s * 1.4, s * 0.4)
	draw_colored_polygon(PackedVector2Array([f + Vector2(0, -s * 0.5 - sin(pulse * 9) * 2), f + Vector2(-s * 0.22, 0), f + Vector2(s * 0.22, 0)]), Color("e8892b"))


func _draw_worker(c: Vector2, col: Color, k: float, busy: bool) -> void:
	var s := 0.018 * k
	draw_circle(c + Vector2(0, s * 1.2), s * 0.9, Color(0, 0, 0, 0.25))
	draw_rect(Rect2(c + Vector2(-s * 0.45, -s * 0.1), Vector2(s * 0.9, s * 1.1)), col)
	draw_circle(c + Vector2(0, -s * 0.55), s * 0.45, Color("f1c27d"))
	draw_rect(Rect2(c + Vector2(-s * 0.75, -s * 1.05), Vector2(s * 1.5, s * 0.22)), Color("6b4423"))
	draw_rect(Rect2(c + Vector2(-s * 0.4, -s * 1.4), Vector2(s * 0.8, s * 0.4)), Color("6b4423"))
	if busy:
		var a := -0.8 + sin(pulse * 10.0) * 0.7
		var hand := c + Vector2(s * 0.5, s * 0.2)
		draw_line(hand, hand + Vector2.from_angle(a - PI / 2) * s * 1.6, Color("8b6b4a"), 2.5)


func _draw_fog(k: float, o: Vector2) -> void:
	var cw := GameState.WORLD.x / GameState.FOG_W * k
	var ch := GameState.WORLD.y / GameState.FOG_H * k
	for fy in GameState.FOG_H:
		for fx in GameState.FOG_W:
			if state.fog[fy * GameState.FOG_W + fx] == 1:
				continue
			# Край туману м'якший, якщо поруч розвідане.
			var open := 0
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = fx + d.x
				var ny: int = fy + d.y
				if nx >= 0 and ny >= 0 and nx < GameState.FOG_W and ny < GameState.FOG_H and state.fog[ny * GameState.FOG_W + nx] == 1:
					open += 1
			var a := 0.72 - open * 0.1
			draw_rect(Rect2(o + Vector2(fx * cw, fy * ch), Vector2(cw + 1, ch + 1)), Color(0.11, 0.09, 0.07, a))


func _draw_dashed_circle(c: Vector2, r: float, col: Color, w: float) -> void:
	var n := 28
	for i in n:
		if i % 2 == 0:
			draw_arc(c, r, TAU * i / n, TAU * (i + 1) / n, 4, col, w, true)


func draw_dashed_polyline(pts: PackedVector2Array, col: Color, w: float, dash: float) -> void:
	for i in pts.size() - 1:
		draw_dashed_line(pts[i], pts[i + 1], col, w, dash)
