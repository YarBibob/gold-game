extends SceneTree
## Дім: вибір місця, назва міста, рівні житла й косметика.
var fails := 0
func check(c: bool, w: String) -> void:
	if not c:
		fails += 1
		push_error("FAIL: " + w)

func _init() -> void:
	var g := GameState.new(5)
	check(WorldData.count() > 150, "країни завантажились: %d" % WorldData.count())
	check(not g.home_chosen(), "спершу країни немає")
	check(not g.upgrade_home(), "без місця не будуємо")
	var ua := ""
	for c in WorldData.countries():
		if String(c["n"]) == "Україна":
			ua = String(c["iso"])
	check(ua != "", "Україна є в списку")
	g.choose_home(ua)
	check(g.home_chosen() and g.home_name() == "Україна", "обрали Україну, got %s" % g.home_name())
	check(g.home_biome() == "forest", "біом за широтою: %s" % g.home_biome())
	check(g.city_name != "", "місто отримало назву")
	g.set_city_name("  Золотоград  ")
	check(g.city_name == "Золотоград", "назву обрізано")
	g.money = 100
	check(not g.upgrade_home(), "бракує грошей")
	g.money = 3000
	check(g.upgrade_home() and g.home_level == 1, "хатина")
	check(g.money == 1000, "ціну знято")
	check(not g.buy_item("car"), "авто задороге")
	check(g.buy_item("fence") and g.has_item("fence"), "паркан куплено")
	check(not g.buy_item("fence"), "двічі не купиш")
	check(g.home_spent() == 2000 + 600, "вкладено рахується")
	# усе проходить через збереження
	g.save_to_disk()
	var l := GameState.load_from_disk()
	check(l != null, "завантажено")
	if l != null:
		check(l.home_country == ua and l.city_name == "Золотоград", "країна й місто збереглися")
		check(l.home_level == 1 and l.has_item("fence"), "житло й косметика збереглися")
	GameState.delete_save()
	# глобус: проекція в межах кулі, видима приблизно половина країн
	var gv := GlobeView.new()
	gv.size = Vector2(300, 300)
	gv.state = g
	var front := 0
	for c in WorldData.countries():
		var pr := gv.project(float(c["c"][0]), float(c["c"][1]))
		check(pr["pos"].distance_to(Vector2(150, 150)) <= gv.radius() + 1.0, "точка в межах кулі")
		if pr["front"]:
			front += 1
	check(front > 40 and front < WorldData.count(), "видима частина світу: %d зі %d" % [front, WorldData.count()])
	# клік по центру України має обрати Україну
	gv.spin = -WorldData.center_of(ua).y
	gv.tilt = 0.0
	gv._build_cache()
	var pr2 := gv.project(WorldData.center_of(ua).x, WorldData.center_of(ua).y)
	gv._pick(pr2["pos"])
	check(gv.picked_iso == ua, "тицьнули в Україну, влучили в «%s»" % WorldData.name_of(gv.picked_iso))
	gv.free()
	print("ПОМИЛОК: %d" % fails)
	quit(1 if fails > 0 else 0)
