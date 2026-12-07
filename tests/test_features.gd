extends SceneTree
## Сезони, конкуренти, переїзд, збереження нових полів.
var fails := 0
func check(c: bool, w: String) -> void:
	if not c:
		fails += 1
		push_error("FAIL: " + w)

func _init() -> void:
	var g := GameState.new(11)
	check(g.season() == 0 and g.season_name() == "Весна", "починаємо навесні")
	g.hours = 24.0 * 61 + 8.0
	check(g.winter(), "61-й день — зима, got %s" % g.season_name())
	var mnt := Vector2(0.5, 0.2)
	check(g.mountain(mnt), "точка в горах")
	g.money = 99999
	check(g.ensure_site(mnt) == -1, "взимку гори закриті")
	var food_winter := g.food_per_worker()
	g.hours = 24.0 * 5
	check(g.food_per_worker() * 2 == food_winter, "взимку їжа вдвічі дорожча")

	# конкуренти
	g.hours = 24.0 * 8
	for i in 12:
		g._rivals_act()
		g.hours += 24.0 * 3
	check(g.rivals.size() > 0, "конкурент забив заявку")
	var rp: Vector2 = g.rivals[0]["pos"]
	check(g.ensure_site(rp) == -1, "на чужу заявку не стати")
	var before := g.money
	var si := g.buy_out_rival(0)
	check(si > 0, "перекупили заявку")
	check(g.money < before, "перекуп коштує грошей")
	check(g.site_at(rp) >= 0, "ділянка з'явилась")

	# переїзд
	var people := g.workers.size()
	g.chapters[1] = true
	check(g.move_price() == 25000, "перший переїзд $25к, got $%d" % g.move_price())
	g.money = g.move_price() + 500
	var veins_before: Array = g.veins.duplicate()
	check(g.relocate(), "переїхали")
	check(g.region == 2, "новий край")
	check(g.workers.size() == people, "люди лишились")
	check(g.chapters[1], "путівник лишився")
	check(g.sites.size() == 1 and g.sites[0].get("tutorial", false), "ділянки скинуто")
	check(g.rivals.is_empty() and g.old_maps.is_empty(), "карти й конкуренти скинуті")
	check(g.veins != veins_before, "жили нові")
	check(g.goal_money() == GameState.GOAL_MONEY * 2, "мета виросла")
	check(g.money < 600, "гроші витрачено")
	check(g.move_price() == 45000, "другий переїзд $45к, got $%d" % g.move_price())

	# перезапуск краю: номер лишається, знання й дім теж
	g.choose_home("UKR")
	g.city_name = "Золотоград"
	g.buy_item("fence") if g.money > 600 else null
	g.money = 5000
	g.build("sluice")
	g.hire(0) if g.candidates.size() > 0 and g.workers.size() < g.capacity() else null
	var veins2: Array = g.veins.duplicate()
	var people2: int = g.workers.size()
	g.hours = 24.0 * 30
	check(g.restart_region(), "перезапустили край")
	check(g.region == 2, "номер краю лишився")
	check(g.day() == 1, "день знову перший")
	check(g.chapters[1], "путівник лишився")
	check(g.home_country == "UKR" and g.city_name == "Золотоград", "дім і місто лишились")
	check(g.workers.size() == 1 and g.workers[0]["name"] == "Біллі", "бригада з одного Біллі, got %d" % g.workers.size())
	check(g.lvl("sluice") == 0 and g.lvl("tent") == 1, "табір скинуто")
	check(g.veins != veins2, "земля нова")
	check(g.money < 1000 and g.money > 0, "стартовий капітал $%d" % g.money)
	check(g.claims_bought == 0 and g.rivals.is_empty() and g.sites.size() == 1, "ділянки й конкуренти чисті")
	check(g.move_price() == 45000, "ціна переїзду за краєм, а не за спробою")

	# збереження нового стану
	g.save_to_disk()
	var l := GameState.load_from_disk()
	check(l != null and l.region == 2, "регіон у збереженні")
	if l != null:
		check(l.rival_name == g.rival_name, "ім'я конкурента")
		check(l.season() == g.season(), "сезон")
	GameState.delete_save()
	print("ПОМИЛОК: %d" % fails)
	quit(1 if fails > 0 else 0)
