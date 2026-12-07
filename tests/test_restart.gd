extends SceneTree
## У вікні «Почати заново» мають бути обидва варіанти, коли край не перший.
var fails := 0
func check(c: bool, w: String) -> void:
	if not c:
		fails += 1
		push_error("FAIL: " + w)
func _initialize() -> void:
	_run.call_deferred()
func _labels(main: Control) -> Array:
	var out: Array = []
	for b in main.ev_choices.get_children():
		if b is Button:
			out.append(b.text)
	return out
func _run() -> void:
	root.size = Vector2i(720, 1280)
	var main: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.menu_layer.visible = false
	await process_frame
	main._ask_new_game()
	await process_frame
	check(_labels(main).size() == 2, "у першому краю лише повний скид: %s" % str(_labels(main)))
	main.event_layer.visible = false
	main.state.region = 3
	main.state.money = 500
	main._ask_new_game()
	await process_frame
	var l := _labels(main)
	check(l.size() == 3 and String(l[0]).contains("край 3"), "є перезапуск краю: %s" % str(l))
	# натискаємо «цей край заново»
	main.ev_choices.get_child(0).emit_signal("pressed")
	await process_frame
	check(main.state.region == 3, "лишились у краю 3")
	check(main.state.day() == 1, "день перший")
	check(main.page == 1, "відкрилась мапа")
	check(not main.event_layer.visible, "вікно закрилось")
	print("ПОМИЛОК: %d" % fails)
	quit(1 if fails > 0 else 0)
