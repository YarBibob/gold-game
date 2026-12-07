extends SceneTree
## godot --path . -s tests/screenshot.gd  (потрібне вікно або xvfb)
## Проходить навчання через інтерфейс і зберігає скріншоти в user://shots/.

var main: Control


func _initialize() -> void:
	_run.call_deferred()


func _shot(name: String) -> void:
	await process_frame
	await process_frame
	await process_frame
	var img := root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("user://shots")
	img.save_png("user://shots/%s.png" % name)
	print("shot ", name)


func _tap_world(p: Vector2) -> void:
	var mv: MapView = main.map_view
	var pos := mv.get_global_rect().position + mv.to_screen(p)
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = pos
		ev.global_position = pos
		root.push_input(ev)
	await process_frame


func _wait_until(cond: Callable, limit := 600) -> void:
	for i in limit:
		if cond.call():
			return
		await process_frame


func _run() -> void:
	root.size = Vector2i(720, 1280)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.new_game(3)
	main.menu_layer.visible = false
	main.speed_i = 2
	await _shot("01_map_start")
	var st: GameState = main.state
	await _tap_world(st.sites[0]["pos"])
	print("tutorial step after tap: ", st.tutorial_step)
	await _shot("02_selected")
	main._on_send()
	await _wait_until(func(): return st.workers[0]["state"] == "site")
	main._on_order("probe")
	await _wait_until(func(): return st.workers[0]["state"] == "site")
	main._on_order("dig")
	await _shot("03_digging")
	await _wait_until(func(): return st.workers[0]["state"] == "site")
	# Показати подію.
	st._start_event(0)
	await _shot("04_event")
	main.state.resolve_event(0)
	main.event_layer.visible = false
	st.money += 3000
	st.blds["tent"] = 4
	st.blds["sluice"] = 2
	st.blds["cart"] = 1
	st.blds["kitchen"] = 1
	st.hire(0)
	st.hire(0)
	st.gold += 12.0
	st.camp_ore.append_array([1.0, 2.0, 1.5])
	st.buy_chapter(1)
	st.buy_chapter(2)
	st.buy_old_map()
	st.reveal(Vector2(0.5, 0.5), 0.6)
	main._show_page(1)
	await _shot("05_map_signs")
	main._show_page(0)
	await _shot("06_camp")
	main._show_page(2)
	await _shot("07_brigade")
	main._show_page(3)
	await _shot("08_guide")
	# меню й бригада зі звільненням
	main._show_menu()
	await _shot("09_menu")
	main._show_settings()
	await _shot("10_settings")
	main.menu_layer.visible = false
	st.rivals.append({"pos": st.veins[3]["pos"], "day": st.day()})
	st.reveal(st.veins[3]["pos"], 0.2)
	main._show_page(1)
	main._on_point(st.veins[3]["pos"])
	await _shot("11_rival")
	# Дім
	main._show_page(4)
	await _shot("12_globe")
	main.globe.set_zoom(2.4)
	main.globe.spin = -30.0
	main.globe.tilt = -20.0
	await _shot("12b_globe_zoom")
	main.globe._build_cache()
	st.choose_home("UKR")
	st.money = 200000
	st.upgrade_home()
	st.upgrade_home()
	st.upgrade_home()
	st.set_city_name("Золота Балка")
	for k in ["fence", "garden", "dog", "bike", "lamp", "pond", "car", "statue", "sign", "flag", "weather", "well"]:
		st.buy_item(k)
	main._show_home_tab(false)
	main.home_sig = ""
	main._refresh_home()
	await _shot("13_home")
	main.city_btn.emit_signal("pressed")
	await _shot("15_keyboard")
	main.kb_layer.visible = false
	main._show_big_home()
	await _shot("16_big_home")
	main.big_layer.visible = false
	st.hours = 24.0 * 14
	for i in 3:
		st._rivals_act()
		st.hours += 24.0 * 5
	main._show_page(3)
	main.guide_sig = ""
	main._refresh_guide()
	await _shot("17_rivals")
	st.choose_home("FIN")
	st.upgrade_home()
	main._refresh_home()
	await _shot("14_home_north")
	print("tutorial step: ", st.tutorial_step)
	quit()
