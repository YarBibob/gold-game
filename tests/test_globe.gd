extends SceneTree
## Зум і напрям обертання глобуса.
var fails := 0
func check(c: bool, w: String) -> void:
	if not c:
		fails += 1
		push_error("FAIL: " + w)

func _drag(g: GlobeView, from: Vector2, to: Vector2) -> void:
	g._press(true, from)
	g._drag(to)
	g._press(false, to)

func _init() -> void:
	var g := GlobeView.new()
	g.size = Vector2(400, 400)
	g.state = GameState.new(1)
	g.auto_spin = false
	# Вертикаль: ведемо вниз — видима точка має поїхати вниз.
	g.tilt = 0.0
	var before: Vector2 = g.project(0.0, 0.0)["pos"]
	_drag(g, Vector2(200, 180), Vector2(200, 240))
	var after: Vector2 = g.project(0.0, 0.0)["pos"]
	check(after.y > before.y, "ведемо вниз — точка їде вниз (%.1f -> %.1f)" % [before.y, after.y])
	check(g.tilt > 0.0, "нахил додатний: %.1f" % g.tilt)
	# І навпаки.
	g.tilt = 0.0
	before = g.project(0.0, 0.0)["pos"]
	_drag(g, Vector2(200, 240), Vector2(200, 180))
	after = g.project(0.0, 0.0)["pos"]
	check(after.y < before.y, "ведемо вгору — точка їде вгору")
	# Горизонталь: ведемо праворуч — точка їде праворуч.
	g.tilt = 0.0
	g.spin = 0.0
	before = g.project(0.0, 0.0)["pos"]
	_drag(g, Vector2(180, 200), Vector2(260, 200))
	after = g.project(0.0, 0.0)["pos"]
	check(after.x > before.x, "ведемо праворуч — точка їде праворуч")
	# Зум
	var r0 := g.radius()
	g.set_zoom(2.0)
	check(is_equal_approx(g.radius(), r0 * 2.0), "зум x2 збільшує кулю")
	g.set_zoom(99.0)
	check(g.zoom == GlobeView.ZOOM_MAX, "зум обмежено зверху")
	g.set_zoom(0.01)
	check(g.zoom == GlobeView.ZOOM_MIN, "зум обмежено знизу")
	# Країна знаходиться й зі збільшенням
	g.set_zoom(2.5)
	g.spin = -WorldData.center_of("UKR").y
	g.tilt = -WorldData.center_of("UKR").x * 0.0
	g._build_cache()
	var pr: Dictionary = g.project(WorldData.center_of("UKR").x, WorldData.center_of("UKR").y)
	g._pick(pr["pos"])
	check(g.picked_iso == "UKR", "зі збільшенням клік теж влучає: «%s»" % WorldData.name_of(g.picked_iso))
	g.free()
	print("ПОМИЛОК: %d" % fails)
	quit(1 if fails > 0 else 0)
