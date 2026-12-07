extends SceneTree
## Екранна клавіатура: набір тексту, регістр, пробіл, стирання, «Готово».
var fails := 0
func check(c: bool, w: String) -> void:
	if not c:
		fails += 1
		push_error("FAIL: " + w)

func _initialize() -> void:
	_run.call_deferred()

func _key(main: Control, label: String) -> Button:
	for row in main.kb_rows.get_children():
		for b in row.get_children():
			if b is Button and b.text == label:
				return b
	return null

func _tap(main: Control, label: String) -> void:
	var b := _key(main, label)
	if b == null:
		check(false, "немає клавіші «%s»" % label)
		return
	b.emit_signal("pressed")
	await process_frame

func _run() -> void:
	root.size = Vector2i(720, 1280)
	var main: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.menu_layer.visible = false
	I18n.apply("uk")
	await process_frame
	await process_frame
	main._show_page(4)
	await process_frame
	check(not main.kb_layer.visible, "клавіатура схована")
	main.city_btn.emit_signal("pressed")
	await process_frame
	check(main.kb_layer.visible, "клавіатура відкрилась")
	# Перша літера велика
	await _tap(main, "К")
	await _tap(main, "и")
	await _tap(main, "ї")
	await _tap(main, "в")
	check(main.kb_text == "Київ", "набрано «%s»" % main.kb_text)
	await _tap(main, "пробіл")
	await _tap(main, "ABC")    # кирилиця -> латиниця
	check(_key(main, "Q") != null, "латиниця з'явилась")
	await _tap(main, "123")    # латиниця -> цифри
	await _tap(main, "2")
	check(main.kb_text == "Київ 2", "пробіл і цифра: «%s»" % main.kb_text)
	await _tap(main, "⌫")
	check(main.kb_text == "Київ ", "стирання: «%s»" % main.kb_text)
	await _tap(main, "Готово")
	await process_frame
	check(not main.kb_layer.visible, "клавіатура закрилась")
	check(main.state.city_name == "Київ", "назву збережено: «%s»" % main.state.city_name)
	check(main.city_btn.text == "Київ", "кнопка показує назву")
	# Англійська: клавіатура відкривається одразу латиницею.
	I18n.apply("en")
	main.city_btn.emit_signal("pressed")
	await process_frame
	check(_key(main, "q") != null, "англ.: клавіатура одразу латиницею")
	await _tap(main, "Готово")
	print("ПОМИЛОК: %d" % fails)
	quit(1 if fails > 0 else 0)
