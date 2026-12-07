class_name CampView
extends Control
## Картинка табору: намети, багаття, мішки руди, шлюз, люди в таборі.

var state: GameState
var t := 0.0


func _process(delta: float) -> void:
	t += delta
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	if state == null:
		return
	var w := size.x
	var h := size.y
	draw_rect(Rect2(0, 0, w, h), Color("7ea862"))
	draw_rect(Rect2(0, 0, w, h * 0.3), Color("f0c98a"))
	draw_circle(Vector2(w * 0.2, h * 0.28), h * 0.1, Color("fbe3a8"))
	draw_colored_polygon(PackedVector2Array([Vector2(0, h * 0.3), Vector2(w * 0.18, h * 0.12), Vector2(w * 0.36, h * 0.3)]), Color("a08b7c"))
	draw_colored_polygon(PackedVector2Array([Vector2(w * 0.25, h * 0.3), Vector2(w * 0.5, h * 0.06), Vector2(w * 0.76, h * 0.3)]), Color("8f7b6d"))
	draw_colored_polygon(PackedVector2Array([Vector2(w * 0.46, h * 0.1), Vector2(w * 0.5, h * 0.06), Vector2(w * 0.54, h * 0.1)]), Color("f6efe2"))
	draw_colored_polygon(PackedVector2Array([Vector2(w * 0.62, h * 0.3), Vector2(w * 0.85, h * 0.15), Vector2(w, h * 0.27), Vector2(w, h * 0.3)]), Color("a08b7c"))
	# Струмок.
	var rp := PackedVector2Array([Vector2(w * 0.8, h * 0.3), Vector2(w * 0.76, h * 0.5), Vector2(w * 0.86, h * 0.72), Vector2(w * 0.82, h)])
	draw_polyline(rp, Color("4f8fc4"), w * 0.12, true)
	var ft := fmod(t * 0.5, 1.0)
	for i in rp.size() - 1:
		draw_line(rp[i].lerp(rp[i + 1], ft), rp[i].lerp(rp[i + 1], minf(ft + 0.25, 1.0)), Color(1, 1, 1, 0.4), 2.0)

	# Табір росте за рівнями: намет → два намети → зруб → ряд із загорожею → барак.
	var tl: int = state.lvl("tent")
	var base_y := h * 0.68
	var tw := w * 0.15
	var th := h * 0.15
	if tl >= 2 and tl < 4:
		# Загорожа позаду наметів.
		for i in 9:
			var fx := w * 0.08 + i * (w * 0.072)
			draw_line(Vector2(fx, base_y - th * 0.9), Vector2(fx, base_y + th * 0.1), Color("8a6a44"), 3.0)
		draw_line(Vector2(w * 0.08, base_y - th * 0.55), Vector2(w * 0.66, base_y - th * 0.55), Color("8a6a44"), 3.0)
	# На 4-му рівні намети змінює барак — не малюємо їх одне на одному.
	if tl >= 4:
		var bq := Vector2(w * 0.3, base_y + th * 0.15)
		draw_rect(Rect2(bq + Vector2(-w * 0.26, -th * 0.55), Vector2(w * 0.52, th * 0.7)), Color("a87a4a"))
		draw_colored_polygon(PackedVector2Array([bq + Vector2(-w * 0.29, -th * 0.55), bq + Vector2(0, -th * 1.05), bq + Vector2(w * 0.29, -th * 0.55)]), Color("5e3d22"))
		for k in 4:
			draw_rect(Rect2(bq + Vector2(-w * 0.2 + k * w * 0.12, -th * 0.35), Vector2(w * 0.06, th * 0.26)), Color("f1e3c6"))
		draw_rect(Rect2(bq + Vector2(-w * 0.03, -th * 0.2), Vector2(w * 0.06, th * 0.35)), Color("3b2614"))
		draw_line(bq + Vector2(0, -th * 1.05), bq + Vector2(0, -th * 1.35), Color("6b4423"), 2.0)
		draw_colored_polygon(PackedVector2Array([bq + Vector2(0, -th * 1.35), bq + Vector2(w * 0.05, -th * 1.27), bq + Vector2(0, -th * 1.19)]), Color("c0392b"))
	else:
		var n_t: int = clampi(tl + 1, 1, 3)
		var step: float = tw * 1.15
		var start := w * 0.12
		for i in n_t:
			var c := Vector2(start + i * step + tw * 0.5, base_y)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -th), c + Vector2(-tw * 0.5, th * 0.4), c + Vector2(tw * 0.5, th * 0.4)]), Color("f1e3c6"))
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -th), c + Vector2(tw * 0.16, th * 0.4), c + Vector2(tw * 0.5, th * 0.4)]), Color("d9c49c"))
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -th * 0.3), c + Vector2(-tw * 0.13, th * 0.4), c + Vector2(tw * 0.13, th * 0.4)]), Color("5a3a22"))
			draw_line(c + Vector2(0, -th), c + Vector2(0, -th * 1.25), Color("6b4423"), 2.0)
			if i == 0 and tl >= 1:
				var fp := c + Vector2(0, -th * 1.25)
				draw_colored_polygon(PackedVector2Array([fp, fp + Vector2(tw * 0.3, th * 0.08), fp + Vector2(0, th * 0.16)]), Color("c0392b"))
	if tl >= 2:
		# Зруб із трубою.
		var cb := Vector2(w * 0.68, base_y)
		draw_rect(Rect2(cb + Vector2(-w * 0.07, -th * 0.55), Vector2(w * 0.14, th * 0.95)), Color("8a5a33"))
		for k in 3:
			draw_line(cb + Vector2(-w * 0.07, -th * 0.35 + k * th * 0.3), cb + Vector2(w * 0.07, -th * 0.35 + k * th * 0.3), Color("6b4423"), 2.0)
		draw_colored_polygon(PackedVector2Array([cb + Vector2(-w * 0.085, -th * 0.55), cb + Vector2(0, -th * 1.0), cb + Vector2(w * 0.085, -th * 0.55)]), Color("5e3d22"))
		draw_rect(Rect2(cb + Vector2(-w * 0.018, -th * 0.1), Vector2(w * 0.036, th * 0.5)), Color("3b2614"))
	if tl >= 3:
		# Склад із вивіскою.
		var sh := Vector2(w * 0.88, base_y - th * 0.1)
		draw_rect(Rect2(sh + Vector2(-w * 0.08, -th * 0.6), Vector2(w * 0.16, th * 1.0)), Color("9a6a3f"))
		draw_rect(Rect2(sh + Vector2(-w * 0.08, -th * 0.72), Vector2(w * 0.16, th * 0.16)), Color("5e3d22"))
		draw_rect(Rect2(sh + Vector2(-w * 0.04, -th * 0.2), Vector2(w * 0.08, th * 0.6)), Color("3b2614"))

	# Багаття або кухня.
	var f := Vector2(w * 0.5, h * 0.9)
	if state.lvl("kitchen") > 0:
		draw_rect(Rect2(f + Vector2(-26, -30), Vector2(52, 30)), Color("8a5a33"))
		draw_colored_polygon(PackedVector2Array([f + Vector2(-32, -30), f + Vector2(0, -48), f + Vector2(32, -30)]), Color("5e3d22"))
		draw_rect(Rect2(f + Vector2(14, -62), Vector2(8, 16)), Color("6b6b6b"))
		for i in 3:
			draw_circle(f + Vector2(18 + sin(t * 2 + i) * 4, -70 - i * 9 - fmod(t * 14, 12)), 4.0 - i, Color(0.8, 0.8, 0.8, 0.35))
	else:
		draw_rect(Rect2(f + Vector2(-18, 0), Vector2(36, 5)), Color("5a3a22"))
		var fl := 6.0 * sin(t * 8.0)
		draw_colored_polygon(PackedVector2Array([f + Vector2(0, -26 - fl), f + Vector2(-10, 0), f + Vector2(10, 0)]), Color("e8892b"))
		draw_colored_polygon(PackedVector2Array([f + Vector2(0, -15 - fl * 0.5), f + Vector2(-5, 0), f + Vector2(5, 0)]), Color("ffd46b"))

	# Мішки руди.
	var n := mini(state.camp_ore.size(), 12)
	for i in n:
		var p := Vector2(w * 0.08 + (i % 4) * 16, h * 0.94 - int(i / 4) * 11)
		draw_circle(p, 9, Color("b98f5a"))
		draw_arc(p, 9, 0, TAU, 12, Color("7a5a33"), 1.5)
	if state.camp_ore.size() > 12:
		draw_string(get_theme_default_font(), Vector2(w * 0.08, h * 0.99), "+%d" % (state.camp_ore.size() - 12), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("f3e6cc"))

	# Промивка біля струмка: лоток / шлюз / драга.
	var sl: int = state.lvl("sluice")
	var a := Vector2(w * 0.68, h * 0.52)
	if sl == 0:
		draw_set_transform(a, sin(t * 5.0) * 0.12)
		draw_circle(Vector2.ZERO, h * 0.045, Color("8a8f94"))
		draw_circle(Vector2.ZERO, h * 0.03, Color("5c6166"))
		draw_set_transform(Vector2.ZERO)
	else:
		draw_line(a, a + Vector2(w * 0.17, h * 0.1), Color("b07a45"), 12.0)
		draw_line(a + Vector2(2, 6), a + Vector2(2, h * 0.16), Color("6b4423"), 3.0)
		draw_line(a + Vector2(w * 0.17 - 2, h * 0.1 + 6), a + Vector2(w * 0.17 - 2, h * 0.2), Color("6b4423"), 3.0)
		for i in 3:
			var fp: float = fmod(t * 0.7 + i * 0.33, 1.0)
			draw_circle(a.lerp(a + Vector2(w * 0.17, h * 0.1), fp), 3.0, Color(0.7, 0.85, 1.0, 0.8))
		if sl > 1:
			draw_rect(Rect2(a + Vector2(w * 0.12, -h * 0.1), Vector2(w * 0.1, h * 0.12)), Color("6b6b6b"))
			draw_set_transform(a + Vector2(w * 0.17, -h * 0.04), t * 1.5)
			for k in 4:
				draw_line(Vector2.ZERO, Vector2.from_angle(TAU * k / 4) * h * 0.05, Color("3b3b3b"), 4.0)
			draw_set_transform(Vector2.ZERO)

	# Тачки й вози.
	if state.lvl("cart") > 0:
		var cp := Vector2(w * 0.3, h * 0.93)
		draw_rect(Rect2(cp + Vector2(-14, -12), Vector2(28, 10)), Color("8a5a33"))
		draw_circle(cp + Vector2(-8, 0), 5, Color("3b2614"))
		draw_circle(cp + Vector2(8, 0), 5, Color("3b2614"))

	# Люди в таборі.
	var k := 0
	for wk in state.workers:
		if not (wk["state"] in ["camp", "wash", "rest_camp"]):
			continue
		var p := Vector2(w * 0.7, h * 0.62) if wk["state"] == "wash" else Vector2(w * (0.3 + k * 0.08), h * 0.86)
		if wk["state"] == "wash":
			p += Vector2(k * 18, 0)
			draw_set_transform(p + Vector2(14, 14), sin(t * 7.0) * 0.25)
			draw_circle(Vector2.ZERO, 11, Color("8a8f94"))
			draw_circle(Vector2.ZERO, 7, Color("5c6166"))
			draw_set_transform(Vector2.ZERO)
		var s := 12.0
		draw_rect(Rect2(p + Vector2(-s * 0.45, -s * 0.1), Vector2(s * 0.9, s * 1.1)), wk["color"])
		draw_circle(p + Vector2(0, -s * 0.55), s * 0.45, Color("f1c27d"))
		draw_rect(Rect2(p + Vector2(-s * 0.75, -s * 1.05), Vector2(s * 1.5, s * 0.22)), Color("6b4423"))
		draw_rect(Rect2(p + Vector2(-s * 0.4, -s * 1.4), Vector2(s * 0.8, s * 0.4)), Color("6b4423"))
		k += 1
