extends SceneTree
## Меню має бути видимим на старті, «Продовжити» ховає його, «Налаштування» відкриває розділ.
func _initialize() -> void:
	_run.call_deferred()

func _press(b: Button) -> void:
	b.emit_signal("pressed")

func _find(box: Node, text: String) -> Button:
	for c in box.get_children():
		if c is Button and String(c.text).begins_with(text):
			return c
		if c is HBoxContainer:
			var f := _find(c, text)
			if f != null:
				return f
	return null

func _run() -> void:
	root.size = Vector2i(720, 1280)
	var main: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var ok: bool = main.menu_layer.visible
	print("menu_on_start=", ok, " speed=", main.speed_i)
	_press(_find(main.menu_box, "Налаштування"))
	await process_frame
	var has_speed := _find(main.menu_box, "x3") != null
	print("settings_opened=", has_speed)
	_press(_find(main.menu_box, "Назад"))
	await process_frame
	_press(_find(main.menu_box, "Як грати"))
	await process_frame
	var help_ok: bool = main.menu_box.get_child_count() > 2
	_press(_find(main.menu_box, "Назад"))
	await process_frame
	_press(_find(main.menu_box, "Продовжити"))
	await process_frame
	var closed: bool = not main.menu_layer.visible
	print("help=", help_ok, " continue_closes=", closed, " speed_after=", main.speed_i)
	var all_ok: bool = ok and has_speed and help_ok and closed and main.speed_i > 0
	print("MENU_OK=", all_ok)
	quit(0 if all_ok else 1)
