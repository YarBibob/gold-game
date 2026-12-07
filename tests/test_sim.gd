extends SceneTree
## godot --headless --path . -s tests/test_sim.gd
## 1) проходить навчання через API; 2) грає ботом-менеджером багато днів; 3) перевіряє, що стан не ламається.

var fails := 0


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		push_error("FAIL: " + what)


func run_until(g: GameState, cond: Callable, max_hours := 200.0) -> bool:
	var t := 0.0
	while t < max_hours:
		if not g.pending_event.is_empty():
			g.resolve_event(0)
		g.tick(0.25)
		t += 0.25
		if cond.call():
			return true
	return false


func _init() -> void:
	# --- навчання
	var g := GameState.new(3)
	check(g.tutorial_step == 0, "tutorial starts at 0")
	g.tutorial_select(0)
	check(g.tutorial_step == 1, "select tutorial site")
	check(g.send_worker(0, 0), "send Billy")
	check(run_until(g, func(): return g.workers[0]["state"] == "site"), "Billy arrives")
	check(g.tutorial_step == 3, "step 3 at site, got %d" % g.tutorial_step)
	g.order(0, "probe")
	check(run_until(g, func(): return g.workers[0]["state"] == "site"), "probe done")
	check(g.sites[0]["probe"] > 0.5, "tutorial vein has gold: %.2f" % g.sites[0]["probe"])
	for k in 2:
		g.order(0, "dig")
		run_until(g, func(): return g.workers[0]["state"] == "site")
	check(g.workers[0]["bag"].size() == 2, "two sacks")
	check(g.tutorial_step == 5, "step 5, got %d" % g.tutorial_step)
	g.order(0, "return")
	check(run_until(g, func(): return g.workers[0]["state"] == "camp"), "back to camp")
	g.set_wash(0)
	check(run_until(g, func(): return g.camp_ore.is_empty() and g.gold > 0.0), "washed")
	g.sell_gold()
	g.tick(0.1)
	check(g.tutorial_step == 8, "tutorial done, got %d" % g.tutorial_step)
	print("Навчання: OK, гроші після першого продажу $%d" % g.money)

	# --- бот-менеджер
	var results := []
	for s in 10:
		var b := GameState.new(100 + s)
		var hours := 0.0
		var day_won := -1
		while hours < 24.0 * 70:
			_bot(b)
			if not b.pending_event.is_empty():
				b.resolve_event(b.rng.randi_range(0, b.pending_event["choices"].size() - 1))
			b.tick(0.5)
			hours += 0.5
			if b.money < 0 or b.gold < 0.0:
				check(false, "negative money/gold seed %d" % s)
				break
			for w in b.workers:
				if w["energy"] < 0.0 or w["energy"] > 100.0:
					check(false, "energy out of range")
			if b.won and day_won < 0:
				day_won = b.day()
		results.append([b.money + int(b.gold * b.gold_price), b.workers.size(), int(b.total_gold), day_won, b.chapters.count(true), b.main_vein_worked, b.claims_bought, b.sites.size()])
	var avg := 0
	var wins := 0
	for r in results:
		avg += r[0]
		if r[3] > 0:
			wins += 1
	print("Бот за 70 днів: сер. капітал $%d | перемог %d/10 | приклад: %s" % [avg / results.size(), wins, str(results[0])])
	print("ПОМИЛОК: %d" % fails)
	quit(1 if fails > 0 else 0)


## Простий менеджер: продає, читає путівник, наймає, ставить людей на найкращі відомі місця з розпорядком.
func _bot(b: GameState) -> void:
	if b.gold > 5.0:
		b.sell_gold()
	for i in b.CHAPTERS.size():
		if not b.chapters[i] and b.money > b.CHAPTERS[i]["price"] + 200:
			b.buy_chapter(i)
	if b.old_maps.size() < 3 and b.money > 250:
		b.buy_old_map()
	for key in ["sluice", "tent", "cart", "tools", "kitchen"]:
		var pr: int = b.build_price(key)
		if pr > 0 and b.money > pr + 900:
			b.build(key)
			break
	if b.candidates.size() > 0 and b.workers.size() < b.capacity() and b.money > 120:
		b.hire(0)
	# Перший найнятий після Біллі — промивальник.
	var washers := 0
	for w in b.workers:
		if w["task"] == "wash":
			washers += 1
	if b.camp_ore.size() > 8 * (washers + 1) and b.workers.size() >= 2:
		for i in range(1, b.workers.size()):
			if b.workers[i]["task"] != "wash" and b.workers[i]["state"] == "camp":
				b.set_wash(i)
				break
	# Менеджер: працює по вже викуплених ділянках, нову заявку бере рідко й обдумано.
	var good_sites: Array = []
	for i in b.sites.size():
		if float(b.sites[i]["left"]) > 0.25:
			good_sites.append(i)
	# Перекупити чужу заявку, якщо вже є зайві гроші.
	if b.rivals.size() > 0 and b.money > b.buyout_price(0) * 2:
		b.buy_out_rival(0)
	var want_new: bool = good_sites.size() < 5 and b.money > b.claim_price() * 1.8
	for i in b.workers.size():
		var w: Dictionary = b.workers[i]
		if w["task"] == "wash" or w["state"] != "camp" or w["energy"] < 40:
			continue
		var si := -1
		var best_v := 0.0
		for k in good_sites:
			var st: Dictionary = b.sites[k]
			var v: float = b.gold_at(st["pos"], b.max_depth_at(st["pos"])) * float(st["left"]) / maxf(b.travel_hours(st["pos"]), 1.0)
			if v > best_v:
				best_v = v
				si = k
		if want_new:
			var targets: Array = []
			for m in b.old_maps:
				targets.append(m["center"])
			for sg in b.visible_signs():
				targets.append(sg["pos"])
			if b.chapters[5]:
				for v2 in b.veins:
					if v2.get("name", "") == "Головна жила":
						targets.append(v2["pos"])
			var bt := Vector2(-1, -1)
			var bv := best_v * 0.85
			for t in targets:
				var v3: float = b.gold_at(t, b.max_depth_at(t)) / maxf(b.travel_hours(t), 1.0)
				if v3 > bv:
					bv = v3
					bt = t
			if bt.x >= 0:
				var ns := b.ensure_site(bt)
				if ns >= 0:
					si = ns
					want_new = false
		if si >= 0:
			w["routine"] = true
			b.send_worker(i, si)
