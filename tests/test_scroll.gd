extends SceneTree
## DragScroll: гортання пальцем по вмісту + кнопка під пальцем не спрацьовує.

var fired := 0

func _initialize() -> void:
	_run.call_deferred()

func _touch(pos: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = pos
	e.global_position = pos
	root.push_input(e)

func _move(pos: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = pos
	e.global_position = pos
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(e)

func _run() -> void:
	var sc := DragScroll.new()
	sc.position = Vector2(40, 40)
	sc.size = Vector2(400, 300)
	root.add_child(sc)
	var vb := VBoxContainer.new()
	vb.custom_minimum_size = Vector2(400, 0)
	sc.add_child(vb)
	for i in 20:
		var b := Button.new()
		b.text = "рядок %d" % i
		b.custom_minimum_size = Vector2(0, 60)
		b.pressed.connect(func(): fired += 1)
		vb.add_child(b)
	await process_frame
	await process_frame
	var start := Vector2(240, 300)
	_touch(start, true)
	for i in 12:
		_move(start - Vector2(0, (i + 1) * 20))
		await process_frame
	_touch(start - Vector2(0, 240), false)
	await process_frame
	var scrolled: int = sc.scroll_vertical
	# Проста кнопка без гортання має натискатись.
	var tap := Vector2(240, 120)
	_touch(tap, true)
	await process_frame
	_touch(tap, false)
	await process_frame
	print("dbg down=", sc._down, " dragging=", sc._dragging, " maxv=", sc.get_v_scroll_bar().max_value, " page=", sc.get_v_scroll_bar().page, " rect=", sc.get_global_rect())
	print("scrolled=", scrolled, " fired_after_drag_and_tap=", fired)
	var ok: bool = scrolled > 80 and fired == 1
	print("DRAG_OK=", ok)
	quit(0 if ok else 1)
