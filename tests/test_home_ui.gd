extends SceneTree
## Вкладки «Садиба/Глобус», повний екран і список чужих заявок.
var fails := 0
func check(c: bool, w: String) -> void:
	if not c:
		fails += 1
		push_error("FAIL: " + w)

func _initialize() -> void:
	_run.call_deferred()

func _find(node: Node, prefix: String) -> Button:
	for c in node.get_children():
		if c is Button and String(c.text).begins_with(prefix):
			return c
		var f := _find(c, prefix)
		if f != null:
			return f
	return null

func _run() -> void:
	root.size = Vector2i(720, 1280)
	var main: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.menu_layer.visible = false
	var st: GameState = main.state
	await process_frame
	main._show_page(4)
	await process_frame
	check(main.globe_box.visible, "спершу глобус")
	st.choose_home("UKR")
	main._show_home_tab(false)
	await process_frame
	check(main.home_box.visible and not main.globe_box.visible, "після вибору країни видно садибу")
	main._show_big_home()
	await process_frame
	check(main.big_layer.visible and main.big_view.state == st, "садиба на весь екран")
	check(main.big_label.text.contains("Україна"), "підпис: %s" % main.big_label.text.replace("\n", " / "))
	main.big_layer.visible = false
	main._show_home_tab(true)
	check(main.globe_box.visible, "повернулись на глобус")

	# конкуренти
	st.hours = 24.0 * 14      # день 15: конкурент діє кожен 5-й день
	for i in 4:
		st._rivals_act()
		st.hours += 24.0 * 5
	check(st.rivals.size() > 0, "конкурент з'явився (день %d)" % st.day())
	if st.rivals.is_empty():
		print("ПОМИЛОК: %d" % fails)
		quit(1)
		return
	check(st.is_revealed(st.rivals[0]["pos"]), "його заявку видно на мапі")
	st.money = 99999
	main._show_page(3)
	main.guide_sig = ""
	main._refresh_guide()
	await process_frame
	var btn := _find(main.guide_list, "Перекупити")
	check(btn != null, "у путівнику є кнопка перекупу")
	if btn != null:
		var before: int = st.sites.size()
		btn.emit_signal("pressed")
		await process_frame
		check(st.sites.size() == before + 1, "ділянку перекуплено")
		check(main.page == 1, "перекинуло на мапу")
	print("ПОМИЛОК: %d" % fails)
	quit(1 if fails > 0 else 0)
