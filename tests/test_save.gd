extends SceneTree
## Збереження: стан після завантаження має збігатися з тим, що зберегли.

var fails := 0

func check(c: bool, what: String) -> void:
	if not c:
		fails += 1
		push_error("FAIL: " + what)

func _init() -> void:
	GameState.delete_save()
	var g := GameState.new(7)
	# Пограємо трохи: похід, покупки, карта.
	g.money = 4000
	g.send_worker(0, 0)
	var t := 0.0
	while t < 60.0:
		if not g.pending_event.is_empty():
			g.resolve_event(0)
		g.tick(0.5)
		t += 0.5
	g.buy_chapter(1)
	g.buy_old_map()
	g.build("tent")
	g.hire(0)
	var si := g.ensure_site(g.veins[2]["pos"])
	check(si > 0, "claim bought")
	g.send_worker(1, si)
	for i in 40:
		if not g.pending_event.is_empty():
			g.resolve_event(0)
		g.tick(0.5)
	check(g.save_to_disk(), "saved to disk")
	check(GameState.has_save(), "save file exists")

	var l := GameState.load_from_disk()
	check(l != null, "loaded")
	if l == null:
		print("ПОМИЛОК: %d" % fails)
		quit(1)
		return
	check(is_equal_approx(l.hours, g.hours), "hours %f vs %f" % [l.hours, g.hours])
	check(l.money == g.money, "money")
	check(is_equal_approx(l.gold, g.gold), "gold")
	check(l.workers.size() == g.workers.size(), "workers count")
	check(l.workers[0]["name"] == g.workers[0]["name"], "worker name")
	check(l.workers[0]["pos"].is_equal_approx(g.workers[0]["pos"]), "worker pos")
	check(l.workers[1]["bag"].size() == g.workers[1]["bag"].size(), "bag")
	check(l.sites.size() == g.sites.size(), "sites")
	check(is_equal_approx(float(l.sites[0]["left"]), float(g.sites[0]["left"])), "site left")
	check(l.camp_ore.size() == g.camp_ore.size(), "ore")
	check(l.chapters == g.chapters, "chapters")
	check(l.blds == g.blds, "buildings")
	check(l.claims_bought == g.claims_bought, "claims")
	check(l.fog == g.fog, "fog")
	check(l.old_maps.size() == g.old_maps.size(), "maps")
	if l.old_maps.size() > 0:
		check(l.old_maps[0]["text"] == g.old_maps[0]["text"], "map text")
		check(l.veins.has(l.old_maps[0]["vein"]), "map points at a real vein")
	check(l.river.size() == g.river.size(), "river")
	check(l.trees.size() == g.trees.size(), "trees")
	check(is_equal_approx(l.gold_at(l.sites[0]["pos"], 0), g.gold_at(g.sites[0]["pos"], 0)), "gold map identical")
	# Гра після завантаження має йти далі без помилок.
	for i in 100:
		if not l.pending_event.is_empty():
			l.resolve_event(0)
		l.tick(0.5)
	check(l.day() >= g.day(), "time moves on")
	GameState.delete_save()
	check(not GameState.has_save(), "save deleted")
	print("ПОМИЛОК: %d" % fails)
	quit(1 if fails > 0 else 0)
