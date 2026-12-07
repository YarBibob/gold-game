extends SceneTree
## Англійська: на жодній вкладці не лишається українських літер у видимому тексті.

var errors := 0
var seen := {}
var cyr := RegEx.new()

func _initialize() -> void:
	_run.call_deferred()

func _scan(n: Node, where: String) -> void:
	if n is CanvasItem and not (n as CanvasItem).is_visible_in_tree():
		return
	var txt := ""
	if n is RichTextLabel:
		txt = tr((n as RichTextLabel).text) if (n as RichTextLabel).auto_translate_mode == Node.AUTO_TRANSLATE_MODE_DISABLED else (n as RichTextLabel).text
	elif n is Label:
		txt = (n as Label).get_translated_text() if n.has_method("get_translated_text") else tr((n as Label).text)
	elif n is Button and (n as Button).auto_translate_mode != Node.AUTO_TRANSLATE_MODE_DISABLED:
		txt = tr((n as Button).text)
	if txt != "" and cyr.search(txt) != null and not seen.has(txt):
		seen[txt] = true
		errors += 1
		print("UA LEFT [%s]: %s" % [where, txt.replace("\n", " | ")])
	for c in n.get_children():
		_scan(c, where)

func _run() -> void:
	cyr.compile("[А-Яа-яІіЇїЄєҐґ]")
	I18n.apply("en")
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var s: GameState = main.state
	s.money = 90000
	s.gold = 40.0
	s.camp_ore = [1.0, 2.0]
	for i in 5:
		s.hours += 24 * 10
		s.tick(0.5)
	s.rivals.append({"pos": s.veins[2]["pos"], "day": s.day()})
	s.choose_home("UKR")
	s.city_name = ""
	s.home_level = 2
	s.old_maps.append({"text": "«Від Сиві Зуби іди на північ, кілька кроків. Шукай де біла жила ріже скелю».", "center": Vector2(0.5, 0.5), "radius": 0.1, "vein": s.veins[1]})
	s.chapters = [true, true, true, true, true, false]
	s.hire(0)
	s.sell_gold(0.5)
	s.buy_item("dog")
	for p in 5:
		main._show_page(p)
		main.brigade_sig = ""
		main.guide_sig = ""
		main.home_sig = ""
		main._refresh()
		if p == 1:
			main.sel_point = s.sites[0]["pos"]
			main.sel_site = 0
			main._refresh()
			main.sel_point = Vector2(0.3, 0.5)
			main.sel_site = -1
			main._refresh()
		if p == 4:
			main._show_home_tab(true)
		await process_frame
		_scan(main, "page %d" % p)
	main._show_menu()
	_scan(main, "menu")
	main._show_settings()
	_scan(main, "settings")
	main._show_help()
	_scan(main, "help")
	main._ask_new_game()
	_scan(main, "new game")
	main._ask_relocate()
	_scan(main, "relocate")
	s.workers[0]["energy"] = 100.0
	s.pending_event = {}
	for ev in GameState.EVENTS:
		s.pending_event = {"worker": 0, "title": ev["title"], "text": ev["text"] % "Billy", "choices": ev["choices"]}
		main._show_event(s.pending_event)
		_scan(main, "event " + ev["title"])
	# усі повідомлення гри
	for ch in GameState.CHAPTERS:
		print_rich("")
	print("ПОМИЛОК: %d" % errors)
	quit(1 if errors > 0 else 0)
