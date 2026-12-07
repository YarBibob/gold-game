extends Control
## Головний екран: верхня панель, навчання, 4 вкладки (Табір, Мапа, Бригада, Путівник), події.

const BG := Color("1d1712")
const PANEL := Color("2e251c")
const ACCENT := Color("f2b632")
const SETTINGS_PATH := "user://settings_gold.txt"
const AUTOSAVE_EVERY := 15.0
const SPEEDS := [0.0, 1.0, 3.0]          # ігрових годин за секунду
const SPEED_NAMES := ["Пауза", "x1", "x3"]

var state: GameState
var speed_i := 1
var refresh_t := 0.0
var page := 1
var sel_point := Vector2(-1, -1)
var sel_site := -1
var chosen_worker := 0
var log_lines: Array[String] = []
var tut_closed := false
var win_shown := false
var save_t := AUTOSAVE_EVERY
var settings := {"hints": true, "speed": 1, "lang": ""}
var menu_layer: Control
var menu_box: VBoxContainer
var btn_relocate: Button

# Верх
var lbl_time: Label
var lbl_money: Label
var lbl_gold: Label
var lbl_price: Label
var btn_speed: Button
var tut_panel: PanelContainer
var lbl_tut: Label
var pages: Array[Control] = []
var nav_buttons: Array[Button] = []
var lbl_log: RichTextLabel

# Мапа
var map_view: MapView
var lbl_sel_title: Label
var lbl_sel_info: Label
var btn_who: Button
var btn_send: Button
var orders_row: HBoxContainer
var btn_routine: CheckButton
var order_buttons := {}

# Табір
var camp_view: CampView
var lbl_camp: Label
var btn_sell: Button
var btn_oldmap: Button
var part_sell_buttons: Array = []
var build_grid: GridContainer
var build_buttons := {}

# Бригада й путівник
var brigade_list: VBoxContainer
var brigade_sig := ""
var worker_labels: Array = []
var guide_list: VBoxContainer
var guide_sig := ""

# Дім
var home_view: HomeView
var globe: GlobeView
var globe_box: Control
var home_box: Control
var btn_tab_home: Button
var btn_tab_globe: Button
var btn_big: Button
var big_layer: Control
var big_view: HomeView
var big_label: Label
var city_btn: Button
var kb_layer: Control
var kb_label: Label
var kb_rows: VBoxContainer
var kb_text := ""
var kb_done: Callable = Callable()
var kb_mode := 0      # 0 кирилиця, 1 латиниця, 2 цифри
var kb_caps := true
var lbl_home: Label
var lbl_globe_hint: Label
var home_list: VBoxContainer
var home_sig := ""
var btn_home_up: Button

# Подія
var event_layer: Control
var lbl_ev_kind: Label
var lbl_ev_title: Label
var lbl_ev_text: Label
var ev_choices: VBoxContainer


func _ready() -> void:
	theme = _make_theme()
	_load_settings()
	# На сайті мову ділять каталог ігор і сама гра (один домен, один localStorage).
	var web_lang := _web_lang_get()
	if web_lang in ["uk", "en"]:
		settings["lang"] = web_lang
	I18n.apply(str(settings["lang"]))
	_build_ui()
	_update_title()
	var saved := GameState.load_from_disk()
	if saved != null:
		_use_state(saved)
		_log("Гру відновлено: день %d." % state.day())
	else:
		new_game()
	_show_menu(true)


func new_game(seed_value: int = -1) -> void:
	_use_state(GameState.new(seed_value))
	_log("Ласкаво просимо до Сухого струмка. Ти — менеджер, а Біллі — твій перший роботяга.")
	state.save_to_disk()


func _load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if f == null:
		return
	var d = str_to_var(f.get_as_text())
	f.close()
	if typeof(d) == TYPE_DICTIONARY:
		for key in settings:
			if d.has(key):
				settings[key] = d[key]
	speed_i = clampi(int(settings["speed"]), 1, SPEEDS.size() - 1)


func _save_settings() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(var_to_str(settings))
	f.close()


func _use_state(s: GameState) -> void:
	state = s
	state.changed.connect(_mark_dirty)
	state.message.connect(_log)
	state.event_started.connect(_show_event)
	map_view.set_state(state)
	camp_view.state = state
	sel_point = Vector2(-1, -1)
	sel_site = -1
	brigade_sig = ""
	guide_sig = ""
	log_lines.clear()
	win_shown = state.won
	tut_closed = false
	save_t = AUTOSAVE_EVERY
	_show_page(1)
	_refresh()


var _dirty := true


func _notification(what: int) -> void:
	if state == null:
		return
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_GO_BACK_REQUEST]:
		state.save_to_disk()


func _mark_dirty() -> void:
	_dirty = true


func _process(delta: float) -> void:
	if state == null:
		return
	var sp: float = SPEEDS[speed_i]
	if sp > 0.0 and state.pending_event.is_empty():
		state.tick(delta * sp)
	save_t -= delta
	if save_t <= 0.0:
		save_t = AUTOSAVE_EVERY
		state.save_to_disk()
	refresh_t -= delta
	if _dirty and refresh_t <= 0.0:
		refresh_t = 0.15
		_dirty = false
		_refresh()


# ================================================================ тема й дрібниці

func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 21
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("5b4228")
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 11
	sb.content_margin_bottom = 11
	var hover := sb.duplicate() as StyleBoxFlat
	hover.bg_color = Color("74552f")
	var pressed := sb.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("8a6534")
	var disabled := sb.duplicate() as StyleBoxFlat
	disabled.bg_color = Color("3a2e22")
	for st in ["normal", "hover", "pressed", "disabled"]:
		t.set_stylebox(st, "Button", {"normal": sb, "hover": hover, "pressed": pressed, "disabled": disabled}[st])
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", Color("f5e6c8"))
	t.set_color("font_hover_color", "Button", Color("fff4dc"))
	t.set_color("font_pressed_color", "Button", Color("fff4dc"))
	t.set_color("font_disabled_color", "Button", Color("8a7a66"))
	t.set_color("font_color", "Label", Color("f5e6c8"))
	t.set_color("font_color", "CheckButton", Color("f5e6c8"))
	t.set_color("default_color", "RichTextLabel", Color("e8d8b8"))
	t.set_font_size("normal_font_size", "RichTextLabel", 17)
	return t


func _panel(color: Color = PANEL, pad: int = 10) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(12)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad - 3
	sb.content_margin_bottom = pad - 3
	p.add_theme_stylebox_override("panel", sb)
	return p


func _button(text: String, cb: Callable, expand := true) -> Button:
	var b := Button.new()
	b.text = text
	if expand:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	return b


func _label(text := "", fs := 0, color := Color(0, 0, 0, 0)) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if fs > 0:
		l.add_theme_font_size_override("font_size", fs)
	if color.a > 0:
		l.add_theme_color_override("font_color", color)
	return l


func _gold_button(b: Button) -> Button:
	var sb := StyleBoxFlat.new()
	sb.bg_color = ACCENT
	sb.set_corner_radius_all(10)
	sb.content_margin_top = 11
	sb.content_margin_bottom = 11
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	b.add_theme_stylebox_override("normal", sb)
	var hv := sb.duplicate() as StyleBoxFlat
	hv.bg_color = Color("ffc94d")
	b.add_theme_stylebox_override("hover", hv)
	b.add_theme_stylebox_override("pressed", hv)
	b.add_theme_color_override("font_color", BG)
	b.add_theme_color_override("font_hover_color", BG)
	b.add_theme_color_override("font_pressed_color", BG)
	return b


# ================================================================ побудова

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	add_child(root)

	var margin := MarginContainer.new()
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	margin.add_theme_constant_override("margin_bottom", 8)
	root.add_child(margin)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	margin.add_child(vb)

	# Верхня панель.
	var top := _panel()
	vb.add_child(top)
	var tr := HBoxContainer.new()
	top.add_child(tr)
	lbl_time = Label.new()
	lbl_money = Label.new()
	lbl_gold = Label.new()
	lbl_price = Label.new()
	for l in [lbl_time, lbl_money, lbl_gold, lbl_price]:
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 19)
		tr.add_child(l)
	lbl_gold.add_theme_color_override("font_color", ACCENT)
	btn_speed = _button("x1", _cycle_speed, false)
	btn_speed.custom_minimum_size = Vector2(86, 0)
	tr.add_child(btn_speed)
	var btn_menu := _button("Меню", func(): _show_menu(), false)
	btn_menu.custom_minimum_size = Vector2(96, 0)
	tr.add_child(btn_menu)

	# Навчання.
	tut_panel = _panel(Color("e9d8b4"))
	vb.add_child(tut_panel)
	var th := HBoxContainer.new()
	tut_panel.add_child(th)
	lbl_tut = _label("", 18, Color("2b1f14"))
	lbl_tut.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	th.add_child(lbl_tut)
	var tclose := _button("OK", func():
		tut_closed = true
		tut_panel.visible = false, false)
	tclose.custom_minimum_size = Vector2(64, 0)
	th.add_child(tclose)

	# Сторінки.
	var content := Control.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(content)
	for builder in [_build_camp, _build_map, _build_brigade, _build_guide, _build_home]:
		var p: Control = builder.call()
		p.set_anchors_preset(Control.PRESET_FULL_RECT)
		content.add_child(p)
		pages.append(p)

	# Журнал.
	lbl_log = RichTextLabel.new()
	lbl_log.bbcode_enabled = true
	lbl_log.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	lbl_log.fit_content = true
	lbl_log.scroll_active = false
	lbl_log.custom_minimum_size = Vector2(0, 46)
	vb.add_child(lbl_log)

	# Навігація.
	var nav_bg := PanelContainer.new()
	var nsb := StyleBoxFlat.new()
	nsb.bg_color = Color("2a2119")
	nsb.content_margin_bottom = 10
	nav_bg.add_theme_stylebox_override("panel", nsb)
	root.add_child(nav_bg)
	var nav := HBoxContainer.new()
	nav_bg.add_child(nav)
	var names := ["Табір", "Мапа", "Бригада", "Путівник", "Дім"]
	for i in names.size():
		var b := Button.new()
		b.text = names[i]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.flat = true
		b.custom_minimum_size = Vector2(0, 62)
		b.add_theme_font_size_override("font_size", 18)
		b.pressed.connect(_show_page.bind(i))
		nav.add_child(b)
		nav_buttons.append(b)

	_build_event()
	_build_menu()
	_build_keyboard()


func _build_camp() -> Control:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	var title := _label("Табір «Сухий струмок»", 26, ACCENT)
	vb.add_child(title)
	camp_view = CampView.new()
	camp_view.custom_minimum_size = Vector2(0, 300)
	camp_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(camp_view)
	var info := _panel()
	vb.add_child(info)
	lbl_camp = _label("", 18)
	info.add_child(lbl_camp)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	vb.add_child(g)
	btn_sell = _gold_button(_button("Продати все", func(): state.sell_gold(1.0)))
	btn_oldmap = _button("Стара карта $%d" % GameState.MAP_PRICE, func():
		if state.buy_old_map():
			_show_page(1))
	g.add_child(btn_sell)
	g.add_child(btn_oldmap)
	var part_row := HBoxContainer.new()
	part_row.add_theme_constant_override("separation", 8)
	vb.add_child(part_row)
	for frac in [0.25, 0.5]:
		var b := _button("", func(): state.sell_gold(frac))
		b.add_theme_font_size_override("font_size", 17)
		part_sell_buttons.append([b, frac])
		part_row.add_child(b)
	build_grid = GridContainer.new()
	build_grid.columns = 2
	build_grid.add_theme_constant_override("h_separation", 8)
	build_grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(build_grid)
	for key in GameState.BUILD_ORDER:
		var b := _button("", func(): state.build(key))
		b.add_theme_font_size_override("font_size", 16)
		b.tooltip_text = GameState.BUILDINGS[key]["desc"]
		build_buttons[key] = b
		build_grid.add_child(b)
	btn_relocate = _button("", _ask_relocate)
	btn_relocate.add_theme_font_size_override("font_size", 16)
	vb.add_child(btn_relocate)
	var ng := _button("Почати заново", _ask_new_game)
	ng.add_theme_font_size_override("font_size", 15)
	vb.add_child(ng)
	return vb


func _build_map() -> Control:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	map_view = MapView.new()
	map_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_view.point_selected.connect(_on_point)
	vb.add_child(map_view)
	var sheet := _panel()
	sheet.custom_minimum_size = Vector2(0, 268)
	vb.add_child(sheet)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 6)
	sheet.add_child(sv)
	lbl_sel_title = _label("", 22, ACCENT)
	sv.add_child(lbl_sel_title)
	lbl_sel_info = _label("", 17, Color("c9b48f"))
	sv.add_child(lbl_sel_info)
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 6)
	sv.add_child(r1)
	btn_who = _button("Хто: Біллі", _cycle_worker)
	btn_send = _gold_button(_button("Відправити", _on_send))
	r1.add_child(btn_who)
	r1.add_child(btn_send)
	orders_row = HBoxContainer.new()
	orders_row.add_theme_constant_override("separation", 4)
	sv.add_child(orders_row)
	for pair in [["probe", "Проба"], ["dig", "Копати"], ["deeper", "Глибше"], ["rest", "Спочити"], ["return", "В табір"]]:
		var b := _button(pair[1], _on_order.bind(pair[0]))
		b.add_theme_font_size_override("font_size", 17)
		orders_row.add_child(b)
		order_buttons[pair[0]] = b
	btn_routine = CheckButton.new()
	btn_routine.text = "Розпорядок: працює сам"
	btn_routine.add_theme_font_size_override("font_size", 18)
	btn_routine.toggled.connect(func(on):
		if state.workers.size() > chosen_worker:
			state.set_routine(chosen_worker, on))
	sv.add_child(btn_routine)
	return vb


func _build_brigade() -> Control:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	vb.add_child(_label("Бригада", 26, ACCENT))
	vb.add_child(_label("Список гортається пальцем — тягни будь-де по ньому.", 15, Color("8f7f68")))
	var sc := DragScroll.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(sc)
	brigade_list = VBoxContainer.new()
	brigade_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brigade_list.add_theme_constant_override("separation", 8)
	sc.add_child(brigade_list)
	return vb


func _build_guide() -> Control:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	vb.add_child(_label("Путівник старателя", 26, ACCENT))
	var sc := DragScroll.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(sc)
	guide_list = VBoxContainer.new()
	guide_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	guide_list.add_theme_constant_override("separation", 8)
	sc.add_child(guide_list)
	return vb


const KB_CYR := [
	["й", "ц", "у", "к", "е", "н", "г", "ш", "щ", "з", "х", "ї"],
	["ф", "і", "в", "а", "п", "р", "о", "л", "д", "ж", "є"],
	["я", "ч", "с", "м", "и", "т", "ь", "б", "ю", "'"],
]
const KB_LAT := [
	["q", "w", "e", "r", "t", "y", "u", "i", "o", "p"],
	["a", "s", "d", "f", "g", "h", "j", "k", "l"],
	["z", "x", "c", "v", "b", "n", "m", "-"],
]
const KB_NUM := [
	["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"],
	["-", "'", ".", ",", "!", "?", "«", "»", "№"],
]


func _build_keyboard() -> void:
	kb_layer = Control.new()
	kb_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	kb_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(kb_layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.75)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	kb_layer.add_child(dim)
	var holder := VBoxContainer.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.alignment = BoxContainer.ALIGNMENT_END
	holder.add_theme_constant_override("separation", 10)
	kb_layer.add_child(holder)
	var box := _panel(Color("241d16"), 12)
	holder.add_child(box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	box.add_child(v)
	kb_label = _label("", 26, ACCENT)
	kb_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kb_label.custom_minimum_size = Vector2(0, 46)
	v.add_child(kb_label)
	kb_rows = VBoxContainer.new()
	kb_rows.add_theme_constant_override("separation", 6)
	v.add_child(kb_rows)
	kb_layer.visible = false


func _open_keyboard(start_text: String, on_done: Callable) -> void:
	kb_text = start_text
	kb_done = on_done
	kb_mode = 1 if I18n.lang == "en" else 0
	kb_caps = start_text == ""
	_fill_keyboard()
	kb_layer.visible = true


func _kb_key(label: String, cb: Callable, w := 0.0) -> Button:
	var b := Button.new()
	b.text = label
	b.add_theme_font_size_override("font_size", 24)
	b.custom_minimum_size = Vector2(w, 62)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	return b


func _fill_keyboard() -> void:
	kb_label.text = kb_text if kb_text != "" else "…"
	for c in kb_rows.get_children():
		c.queue_free()
	var layout: Array = [KB_CYR, KB_LAT, KB_NUM][kb_mode]
	for row in layout:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 5)
		kb_rows.add_child(h)
		for key in row:
			var ch: String = String(key).to_upper() if kb_caps else String(key)
			h.add_child(_kb_key(ch, func():
				if kb_text.length() < 24:
					kb_text += ch
					kb_caps = false
					_fill_keyboard()))
	var last := HBoxContainer.new()
	last.add_theme_constant_override("separation", 5)
	kb_rows.add_child(last)
	last.add_child(_kb_key("Аа", func():
		kb_caps = not kb_caps
		_fill_keyboard(), 86.0))
	last.add_child(_kb_key(["ABC", "123", "АБВ"][kb_mode], func():
		kb_mode = (kb_mode + 1) % 3
		_fill_keyboard(), 100.0))
	last.add_child(_kb_key("пробіл", func():
		if kb_text.length() < 24:
			kb_text += " "
			kb_caps = true
			_fill_keyboard(), 150.0))
	last.add_child(_kb_key("⌫", func():
		kb_text = kb_text.substr(0, maxi(kb_text.length() - 1, 0))
		_fill_keyboard(), 86.0))
	var ok := _kb_key("Готово", func():
		kb_layer.visible = false
		if kb_done.is_valid():
			kb_done.call(kb_text), 130.0)
	_gold_button(ok)
	last.add_child(ok)


func _build_menu() -> void:
	menu_layer = Control.new()
	menu_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(menu_layer)
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.05, 0.04, 0.95)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_layer.add_child(center)
	menu_box = VBoxContainer.new()
	menu_box.add_theme_constant_override("separation", 12)
	menu_box.custom_minimum_size = Vector2(540, 0)
	center.add_child(menu_box)
	menu_layer.visible = false


func _clear_menu() -> void:
	for c in menu_box.get_children():
		c.queue_free()


func _menu_title(text: String, sub := "") -> void:
	var t := _label(text, 44, ACCENT)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_box.add_child(t)
	if sub != "":
		var l := _label(sub, 18, Color("c9b48f"))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		menu_box.add_child(l)


func _show_menu(first := false) -> void:
	_clear_menu()
	if first:
		speed_i = 0
	_menu_title("Пошук золота", "Край %d · день %d · $%d" % [state.region, state.day(), state.money])
	menu_box.add_child(_gold_button(_button("Продовжити", func():
		menu_layer.visible = false
		if speed_i == 0:
			speed_i = clampi(int(settings["speed"]), 1, SPEEDS.size() - 1)
			btn_speed.text = SPEED_NAMES[speed_i])))
	menu_box.add_child(_button("Нова гра", _ask_new_game))
	menu_box.add_child(_button("Налаштування", _show_settings))
	menu_box.add_child(_button("Як грати", _show_help))
	if OS.has_feature("web"):
		menu_box.add_child(_button("До всіх ігор", _go_to_games))
	menu_layer.visible = true


## Веб-версія: зберегти гру й повернутись на сторінку з усіма іграми.
func _go_to_games() -> void:
	state.save_to_disk()
	_save_settings()
	# Браузер дописує збереження в IndexedDB між кадрами й не миттєво: чекаємо кілька
	# кадрів (щоб запис точно стартував), а потім ще трохи (щоб закінчився).
	for i in 8:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	JavaScriptBridge.eval("window.location.href = '../';")


func _show_settings() -> void:
	_clear_menu()
	_menu_title("Налаштування")
	var hint := CheckButton.new()
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hint.text = "Підказки навчання"
	hint.button_pressed = bool(settings["hints"])
	hint.toggled.connect(func(on):
		settings["hints"] = on
		tut_closed = not on
		_save_settings()
		_dirty = true)
	menu_box.add_child(hint)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	menu_box.add_child(row)
	var sl := _label("Швидкість на старті", 18, Color("c9b48f"))
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(sl)
	for i in [1, 2]:
		var b := _button(SPEED_NAMES[i], func():
			settings["speed"] = i
			speed_i = i
			btn_speed.text = SPEED_NAMES[i]
			_save_settings()
			_show_settings())
		if int(settings["speed"]) == i:
			_gold_button(b)
		b.size_flags_horizontal = Control.SIZE_FILL
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.custom_minimum_size = Vector2(110, 0)
		row.add_child(b)
	var lrow := HBoxContainer.new()
	lrow.add_theme_constant_override("separation", 8)
	lrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	menu_box.add_child(lrow)
	var ll := _label("Мова", 18, Color("c9b48f"))
	ll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ll.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lrow.add_child(ll)
	for pair in [["uk", "Українська"], ["en", "English"]]:
		var code: String = pair[0]
		var lb := _button(pair[1], func(): _set_lang(code))
		lb.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		if I18n.lang == code:
			_gold_button(lb)
		lb.size_flags_horizontal = Control.SIZE_FILL
		lb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		lb.custom_minimum_size = Vector2(150, 0)
		lrow.add_child(lb)
	var sep := Control.new()
	sep.custom_minimum_size = Vector2(0, 12)
	menu_box.add_child(sep)
	menu_box.add_child(_button("Стерти збереження", func():
		GameState.delete_save()
		new_game()
		_show_menu(true)))
	menu_box.add_child(_button("Назад", func(): _show_menu()))


func _web_lang_get() -> String:
	if not OS.has_feature("web"):
		return ""
	var v = JavaScriptBridge.eval("(function(){try{return localStorage.getItem('mg_lang')||''}catch(e){return ''}})()")
	return str(v) if v != null else ""


func _web_lang_set(code: String) -> void:
	if OS.has_feature("web") and code in ["uk", "en"]:
		JavaScriptBridge.eval("try{localStorage.setItem('mg_lang','%s')}catch(e){}" % code)


func _update_title() -> void:
	DisplayServer.window_set_title(tr("Пошук золота"))


func _set_lang(code: String) -> void:
	settings["lang"] = I18n.apply(code)
	_web_lang_set(str(settings["lang"]))
	_update_title()
	_save_settings()
	brigade_sig = ""
	guide_sig = ""
	home_sig = ""
	_render_log()
	for v in [map_view, camp_view, home_view, globe, big_view]:
		if v != null:
			v.queue_redraw()
	_dirty = true
	_refresh()
	_show_settings()


func _show_help() -> void:
	_clear_menu()
	_menu_title("Як грати")
	var l := _label("""Ти менеджер, а не старатель: копають твої люди.

1. На мапі обери місце й викупи заявку, тоді відправ роботягу.
2. На ділянці накажи «Проба», далі «Копати», а як бідно — «Глибше».
3. Руду несуть у табір, там її промивають. Золото продавай частинами: велика партія збиває ціну.
4. Путівник показує на мапі знаки жил. Старі карти підказують нові місця.
5. Конкуренти теж забивають заявки — встигай першим або перекупай.
6. Сезони міняються кожні 20 днів. Узимку гори закриті, а їжа вдвічі дорожча.

Мета: зібрати капітал і знайти Головну жилу. Далі можна переїхати в новий, багатший край.""", 18)
	menu_box.add_child(l)
	menu_box.add_child(_button("Назад", func(): _show_menu()))


func _build_home() -> Control:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	var head := HBoxContainer.new()
	vb.add_child(head)
	var title := _label("Мій дім", 26, ACCENT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	btn_tab_home = _button("Садиба", func(): _show_home_tab(false), false)
	btn_tab_globe = _button("Глобус", func(): _show_home_tab(true), false)
	for b in [btn_tab_home, btn_tab_globe]:
		b.add_theme_font_size_override("font_size", 17)
		b.custom_minimum_size = Vector2(130, 0)
		head.add_child(b)

	var stage := Control.new()
	stage.custom_minimum_size = Vector2(0, 330)
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(stage)

	globe_box = Control.new()
	globe_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	stage.add_child(globe_box)
	globe = GlobeView.new()
	globe.set_anchors_preset(Control.PRESET_FULL_RECT)
	var zoom_row := VBoxContainer.new()
	zoom_row.set_anchors_preset(Control.PRESET_TOP_LEFT)
	zoom_row.position = Vector2(10, 10)
	zoom_row.add_theme_constant_override("separation", 6)
	var zin := _button("+", func(): globe.set_zoom(globe.zoom * 1.35), false)
	var zout := _button("–", func(): globe.set_zoom(globe.zoom / 1.35), false)
	var zreset := _button("1:1", func(): globe.set_zoom(1.0), false)
	for b in [zin, zout, zreset]:
		b.custom_minimum_size = Vector2(56, 48)
		b.add_theme_font_size_override("font_size", 20)
		zoom_row.add_child(b)
	globe.country_picked.connect(func(iso):
		state.choose_home(iso)
		home_sig = ""
		_show_home_tab(false))
	globe_box.add_child(globe)
	globe_box.add_child(zoom_row)

	home_box = Control.new()
	home_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	home_box.visible = false
	stage.add_child(home_box)
	home_view = HomeView.new()
	home_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	home_box.add_child(home_view)
	btn_big = _button("На весь екран", _show_big_home, false)
	btn_big.add_theme_font_size_override("font_size", 16)
	btn_big.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	btn_big.position = Vector2(-186, 10)
	btn_big.custom_minimum_size = Vector2(176, 46)
	home_box.add_child(btn_big)

	var info := _panel()
	vb.add_child(info)
	var iv := VBoxContainer.new()
	info.add_child(iv)
	lbl_home = _label("", 17)
	iv.add_child(lbl_home)
	lbl_globe_hint = _label("Крути глобус пальцем, збільшуй щипком або кнопками + і –, тоді тицьни в країну.", 15, Color("8f7f68"))
	iv.add_child(lbl_globe_hint)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	iv.add_child(row)
	var city_lbl := _label("Місто:", 17, Color("c9b48f"))
	city_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	city_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(city_lbl)
	city_btn = _button("", func():
		_open_keyboard(state.city_name, func(txt):
			state.set_city_name(txt)
			home_sig = ""
			_dirty = true))
	city_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	city_btn.custom_minimum_size = Vector2(0, 48)
	row.add_child(city_btn)

	btn_home_up = _gold_button(_button("", func(): state.upgrade_home()))
	vb.add_child(btn_home_up)

	var sc := DragScroll.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.custom_minimum_size = Vector2(0, 170)
	vb.add_child(sc)
	home_list = VBoxContainer.new()
	home_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	home_list.add_theme_constant_override("separation", 6)
	sc.add_child(home_list)
	return vb


## Перемикач: глобус чи вже збудована садиба.
func _show_home_tab(show_globe: bool) -> void:
	globe_box.visible = show_globe
	home_box.visible = not show_globe
	_dirty = true
	_refresh_home()


## Садиба на весь екран, щоб роздивитися все, що накупив.
func _show_big_home() -> void:
	if big_layer == null:
		big_layer = Control.new()
		big_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
		big_layer.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(big_layer)
		var bg := ColorRect.new()
		bg.color = Color("16110d")
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		big_layer.add_child(bg)
		var v := VBoxContainer.new()
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.add_theme_constant_override("separation", 10)
		big_layer.add_child(v)
		big_label = _label("", 20, ACCENT)
		big_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(big_label)
		big_view = HomeView.new()
		big_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(big_view)
		var close := _gold_button(_button("Закрити", func(): big_layer.visible = false))
		close.custom_minimum_size = Vector2(0, 64)
		v.add_child(close)
	big_view.state = state
	var owned: Array[String] = []
	for key in GameState.ITEM_ORDER:
		if state.has_item(key):
			owned.append(str(GameState.HOME_ITEMS[key]["name"]))
	var city: String = state.city_name if state.city_name != "" else "без назви"
	big_label.text = "%s · %s\n%s · вкладено $%d%s" % [
		city, state.home_name(), state.home_level_name(), state.home_spent(),
		("\n" + ", ".join(owned)) if owned.size() > 0 else "\nпоки нічого не прикуплено"]
	big_layer.visible = true


func _refresh_home() -> void:
	globe.state = state
	home_view.state = state
	btn_tab_home.disabled = not globe_box.visible
	btn_tab_globe.disabled = globe_box.visible
	city_btn.text = state.city_name if state.city_name != "" else "Натисни, щоб назвати"
	var place: String = state.home_name()
	var note := state.home_note()
	lbl_home.text = "%s%s\nЖитло: %s · вкладено в дім $%d" % [place, (" — " + note) if note != "" else "", state.home_level_name(), state.home_spent()]
	lbl_globe_hint.visible = globe_box.visible
	var up := state.home_upgrade_price()
	if up < 0:
		btn_home_up.text = "Краще житло вже не збудуєш"
		btn_home_up.disabled = true
	else:
		btn_home_up.text = "Збудувати: %s — $%d" % [GameState.HOME_LEVELS[state.home_level + 1]["name"], up]
		btn_home_up.disabled = state.money < up or not state.home_chosen()
	var sig := "%s|%d|%s|%d" % [state.home_country, state.home_level, str(state.home_items), state.money / 100]
	if sig == home_sig:
		return
	home_sig = sig
	for c in home_list.get_children():
		c.queue_free()
	home_list.add_child(_label("Дрібниці для душі — на гру не впливають, зате приємно.", 15, Color("8f7f68")))
	for key in GameState.ITEM_ORDER:
		var it: Dictionary = GameState.HOME_ITEMS[key]
		var p := _panel(Color("261e17"))
		home_list.add_child(p)
		var h := HBoxContainer.new()
		p.add_child(h)
		var l := _label(str(it["name"]), 18)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		if state.has_item(key):
			h.add_child(_label("Є", 16, Color("6cbf4a")))
		else:
			var b := _button("$%d" % int(it["price"]), func(): state.buy_item(key), false)
			b.custom_minimum_size = Vector2(150, 0)
			b.disabled = state.money < int(it["price"]) or not state.home_chosen()
			if not b.disabled:
				_gold_button(b)
			h.add_child(b)


func _build_event() -> void:
	event_layer = Control.new()
	event_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	event_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(event_layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	event_layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	event_layer.add_child(center)
	var p := _panel(Color("e9d8b4"), 18)
	p.custom_minimum_size = Vector2(640, 0)
	center.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	lbl_ev_kind = _label("Подія в дорозі", 16, Color("6b4a2b"))
	v.add_child(lbl_ev_kind)
	lbl_ev_title = _label("", 28, Color("2b1f14"))
	v.add_child(lbl_ev_title)
	lbl_ev_text = _label("", 20, Color("2b1f14"))
	v.add_child(lbl_ev_text)
	ev_choices = VBoxContainer.new()
	ev_choices.add_theme_constant_override("separation", 8)
	v.add_child(ev_choices)
	event_layer.visible = false


# ================================================================ дії

func _cycle_speed() -> void:
	speed_i = (speed_i + 1) % SPEEDS.size()
	btn_speed.text = SPEED_NAMES[speed_i]


func _show_page(i: int) -> void:
	page = i
	for k in pages.size():
		pages[k].visible = k == i
		nav_buttons[k].add_theme_color_override("font_color", ACCENT if k == i else Color("c9b48f"))
	_dirty = true
	if state != null:
		_refresh()


func _on_point(p: Vector2) -> void:
	sel_point = p
	sel_site = state.site_at(p, 0.06)
	if sel_site >= 0:
		state.tutorial_select(sel_site)
		# Якщо там уже хтось працює — показати його.
		for i in state.workers.size():
			if state.workers[i]["site"] == sel_site and state.workers[i]["state"] != "camp":
				chosen_worker = i
	_dirty = true


func _cycle_worker() -> void:
	chosen_worker = (chosen_worker + 1) % state.workers.size()
	_dirty = true


func _on_send() -> void:
	if sel_point.x < 0:
		return
	var si := sel_site
	if si < 0:
		var ri := state.rival_at(sel_point)
		si = state.buy_out_rival(ri) if ri >= 0 else state.ensure_site(sel_point)
	if si < 0:
		return
	sel_site = si
	state.send_worker(chosen_worker, si)


func _on_order(what: String) -> void:
	state.order(chosen_worker, what)


func _show_event(ev: Dictionary) -> void:
	lbl_ev_kind.text = "Подія в дорозі"
	lbl_ev_title.text = ev["title"]
	lbl_ev_text.text = ev["text"]
	for c in ev_choices.get_children():
		c.queue_free()
	for i in ev["choices"].size():
		var ch: Dictionary = ev["choices"][i]
		var b := _button("%s\n(%s)" % [ch["text"], ch.get("hint", "")], func():
			state.resolve_event(i)
			event_layer.visible = false)
		ev_choices.add_child(b)
	event_layer.visible = true


func _log(text: String) -> void:
	log_lines.push_front(text)
	if log_lines.size() > 2:
		log_lines.resize(2)
	_render_log()


func _render_log() -> void:
	var out := ""
	for i in log_lines.size():
		out += "[color=#%s]• %s[/color]\n" % ["f5e6c8" if i == 0 else "8f7f68", tr(log_lines[i])]
	lbl_log.text = out.strip_edges()


# ================================================================ оновлення

func _refresh() -> void:
	lbl_time.text = "День %d · %s\n%s · %d дн" % [state.day(), state.clock(), state.season_name(), state.season_days_left()]
	lbl_money.text = "$%d" % state.money
	lbl_gold.text = "%.1f г" % state.gold
	lbl_price.text = "$%.1f/г" % state.gold_price
	tut_panel.visible = bool(settings["hints"]) and not tut_closed and not state.tutorial_done()
	lbl_tut.text = state.tutorial_text()
	match page:
		0: _refresh_camp()
		1: _refresh_map()
		2: _refresh_brigade()
		3: _refresh_guide()
		4: _refresh_home()


func _refresh_camp() -> void:
	var washing := []
	for w in state.workers:
		if w["state"] == "wash":
			washing.append(w["name"])
	var txt := "Руда: %d мішків · Золото: %.1f г (≈ $%d)\nЛюди: %d / %d місць · витрати $%d на день\n" % [
		state.camp_ore.size(), state.gold, int(state.gold * state.gold_price),
		state.workers.size(), state.capacity(), state.daily_cost()]
	txt += ("Промивають: " + ", ".join(washing)) if washing.size() > 0 else "Ніхто не промиває. Признач промивальника в «Бригаді»."
	txt += "\nСкупник дає $%.1f/г (ринок $%.1f). Велика партія збиває ціну — продавай частинами." % [state.gold_price, state.base_price]
	txt += "\nКрай %d · мета $%d і Головна жила (%s)." % [state.region, state.goal_money(), "знайдена" if state.main_vein_worked else "ще не знайдена"]
	txt += "\n%s: %s." % [state.season_name(), state.season_note()]
	if state.rivals.size() > 0:
		txt += "\n«%s» тримає %d заявки — шукай сірі прапорці на мапі." % [state.rival_name, state.rivals.size()]
	lbl_camp.text = txt
	btn_sell.disabled = state.gold <= 0.0
	btn_sell.text = "Продати все ($%d)" % state.sale_estimate(1.0) if state.gold > 0 else "Продати все"
	for pair in part_sell_buttons:
		var b: Button = pair[0]
		var frac: float = pair[1]
		b.disabled = state.gold <= 0.5
		b.text = "%d%% · %.1f г ($%d)" % [int(frac * 100), state.gold * frac, state.sale_estimate(frac)]
	btn_oldmap.disabled = state.money < GameState.MAP_PRICE
	for key in build_buttons:
		var b: Button = build_buttons[key]
		var price: int = state.build_price(key)
		if price < 0:
			b.text = "%s ✓" % state.build_name(key)
			b.disabled = true
		else:
			b.text = "%s $%d" % [state.BUILDINGS[key]["levels"][state.lvl(key) + 1], price]
			b.disabled = state.money < price
	btn_relocate.text = "Переїзд у новий край $%d" % state.move_price()
	btn_relocate.disabled = state.money < state.move_price()
	if state.won and not win_shown:
		win_shown = true
		_show_win()


func _show_win() -> void:
	lbl_ev_kind.text = "Кінець сезону"
	lbl_ev_title.text = "Весь край твій!"
	lbl_ev_text.text = "День %d. Капітал $%d, намито %.0f г золота, бригада з %d людей, найбагатший мішок %.1f г.\nМожеш грати далі — качай Головну жилу й став рекорди." % [
		state.day(), state.money, state.total_gold, state.workers.size(), state.best_sack]
	for c in ev_choices.get_children():
		c.queue_free()
	ev_choices.add_child(_button("Грати далі", func(): event_layer.visible = false))
	event_layer.visible = true
	state.save_to_disk()


func _ask_relocate() -> void:
	menu_layer.visible = false
	lbl_ev_kind.text = "Переїзд"
	lbl_ev_title.text = "Рушати в новий край?"
	lbl_ev_text.text = "Коштує $%d. Люди, путівник і табір їдуть з тобою, а ділянки, карти й розвідана земля лишаються тут. Жили на новому місці багатші, і мета більша. Наступний переїзд коштуватиме дорожче." % state.move_price()
	for c in ev_choices.get_children():
		c.queue_free()
	ev_choices.add_child(_button("Так, вантажимо вози", func():
		event_layer.visible = false
		if state.relocate():
			sel_point = Vector2(-1, -1)
			sel_site = -1
			map_view.set_state(state)
			state.save_to_disk()
			_show_page(1)))
	ev_choices.add_child(_button("Ще ні", func(): event_layer.visible = false))
	event_layer.visible = true


func _ask_new_game() -> void:
	menu_layer.visible = false
	lbl_ev_kind.text = "Почати заново"
	lbl_ev_title.text = "Що скидаємо?"
	lbl_ev_text.text = "Ти в краю %d, день %d, капітал $%d.\nМожна перезапустити лише цей край — путівник, дім і номер краю лишаться. Або почати всю кар'єру з нуля." % [state.region, state.day(), state.money]
	for c in ev_choices.get_children():
		c.queue_free()
	if state.region > 1:
		ev_choices.add_child(_gold_button(_button("Цей край заново (край %d)" % state.region, func():
			event_layer.visible = false
			state.restart_region()
			sel_point = Vector2(-1, -1)
			sel_site = -1
			chosen_worker = 0
			brigade_sig = ""
			guide_sig = ""
			map_view.set_state(state)
			state.save_to_disk()
			_show_page(1))))
	ev_choices.add_child(_button("Усю кар'єру з нуля (край 1)", func():
		event_layer.visible = false
		GameState.delete_save()
		new_game()))
	ev_choices.add_child(_button("Передумав", func(): event_layer.visible = false))
	event_layer.visible = true



func _refresh_map() -> void:
	chosen_worker = clampi(chosen_worker, 0, state.workers.size() - 1)
	var w: Dictionary = state.workers[chosen_worker]
	btn_who.text = "Хто: %s" % w["name"]
	if sel_point.x < 0:
		lbl_sel_title.text = "Мапа краю · розвідано %d%%" % state.explored_percent()
		lbl_sel_info.text = "Торкнись місця на мапі, щоб обрати, де копати. %s: %s." % [w["name"], state.worker_status(w)]
		btn_send.disabled = true
		orders_row.visible = false
		btn_routine.visible = false
		return
	var site: Dictionary = state.sites[sel_site] if sel_site >= 0 else {}
	var lm := state.nearest_landmark(sel_point)
	if sel_site >= 0:
		lbl_sel_title.text = site["name"]
	elif state.rival_at(sel_point) >= 0:
		lbl_sel_title.text = "Чужа заявка біля: %s" % lm["name"]
	else:
		lbl_sel_title.text = "Нове місце біля: %s" % lm["name"]
	if sel_site < 0:
		lbl_sel_info.text = ""
	var info := "%s · %.0f год ходу" % [state.terrain_at(sel_point), state.travel_hours(sel_point, w)]
	var rid := state.rival_at(sel_point) if sel_site < 0 else -1
	if rid >= 0:
		info += "\nТут заявка «%s». Перекупити: $%d" % [state.rival_name, state.buyout_price(rid)]
	elif sel_site < 0:
		var why := state.claim_reason(sel_point)
		info += "\nЗаявка на ділянку: $%d%s" % [state.claim_price(sel_point), (" (дорожча: " + why + ")") if why != "" else ""]
	if sel_site >= 0:
		info += " · глибина %d" % site["depth"]
		info += " · залишок жили %d%%" % int(float(site["left"]) * 100)
		if site["probe"] >= 0 and site.get("probe_depth", -1) == site["depth"]:
			info += "\nПроба: %s (~%.1f г/мішок)" % [GameState.grade_name(site["probe"]), site["probe"]]
		else:
			info += "\nПроба ще не бралась на цій глибині."
		if site["sacks"] > 0:
			info += " Викопано мішків: %d." % site["sacks"]
	var near := []
	for s in state.visible_signs():
		if s["pos"].distance_to(sel_point) < 0.08:
			var nm: String = {"quartz": "кварц", "black_sand": "чорний пісок", "rust": "іржавий ґрунт"}[s["kind"]]
			if not near.has(nm):
				near.append(nm)
	if near.size() > 0:
		info += "\nЗнаки поруч: " + ", ".join(near)
	var here: bool = w["site"] == sel_site and sel_site >= 0 and w["state"] in ["site", "action"]
	info += "\n%s: %s · сили %d · мішки %d/%d" % [w["name"], state.worker_status(w), int(w["energy"]), w["bag"].size(), state.bag_size(w)]
	lbl_sel_info.text = info
	if sel_site < 0 and state.rival_at(sel_point) >= 0:
		btn_send.text = "Перекупити $%d" % state.buyout_price(state.rival_at(sel_point))
	elif sel_site < 0:
		btn_send.text = "Заявка $%d і вперед" % state.claim_price(sel_point)
	else:
		btn_send.text = "Відправити %s" % w["name"]
	btn_send.disabled = w["state"] == "travel" or here
	orders_row.visible = here
	btn_routine.visible = sel_site >= 0 and (here or (w["site"] == sel_site and w["task"] == "dig"))
	btn_routine.set_pressed_no_signal(w["routine"])
	for key in order_buttons:
		order_buttons[key].disabled = w["state"] != "site"


func _refresh_brigade() -> void:
	var sig := "%d|%d|%d" % [state.workers.size(), state.candidates.size(), state.capacity()]
	for c in state.candidates:
		sig += c["name"]
	if sig != brigade_sig:
		brigade_sig = sig
		_rebuild_brigade()
	for i in worker_labels.size():
		var w: Dictionary = state.workers[i]
		var where := ""
		if w["task"] == "dig" and w["site"] >= 0:
			where = " → " + state.sites[w["site"]]["name"]
		elif w["task"] == "wash":
			where = " → промивка"
		worker_labels[i].text = "%s%s\nСили %d · мішки %d · %s" % [state.worker_status(w), where, int(w["energy"]), w["bag"].size(), "розпорядок" if w["routine"] else "накази вручну"]


func _rebuild_brigade() -> void:
	for c in brigade_list.get_children():
		c.queue_free()
	worker_labels.clear()
	brigade_list.add_child(_label("Твої люди (%d / %d місць). Платня щодня." % [state.workers.size(), state.capacity()], 18, Color("c9b48f")))
	for i in state.workers.size():
		var w: Dictionary = state.workers[i]
		var p := _panel()
		brigade_list.add_child(p)
		var v := VBoxContainer.new()
		p.add_child(v)
		var head := _label("%s · %s · $%d/день" % [w["name"], w["trait"], w["wage"]], 20, ACCENT)
		v.add_child(head)
		v.add_child(_label(GameState.TRAITS[w["trait"]]["desc"], 15, Color("a8957a")))
		var st := _label("", 17)
		v.add_child(st)
		worker_labels.append(st)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		v.add_child(row)
		var b1 := _button("На мапу", func():
			chosen_worker = i
			_show_page(1))
		var b2 := _button("Промивати", func(): state.set_wash(i))
		var b3 := _button("Розпорядок", func(): state.set_routine(i, not state.workers[i]["routine"]))
		var b4 := _button("Звільнити", func():
			state.fire_worker(i)
			brigade_sig = ""
			_dirty = true)
		for b in [b1, b2, b3, b4]:
			b.add_theme_font_size_override("font_size", 17)
			row.add_child(b)
	brigade_list.add_child(_label("Хочуть до тебе в табір", 20, Color("c9b48f")))
	for ci in state.candidates.size():
		var c: Dictionary = state.candidates[ci]
		var p := _panel(Color("261e17"))
		brigade_list.add_child(p)
		var h := HBoxContainer.new()
		p.add_child(h)
		var l := _label("%s · %s · $%d/день\n%s" % [c["name"], c["trait"], c["wage"], GameState.TRAITS[c["trait"]]["desc"]], 17)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		var hb := _gold_button(_button("Найняти $%d" % c["fee"], func(): state.hire(ci), false))
		hb.custom_minimum_size = Vector2(170, 0)
		h.add_child(hb)
	brigade_list.add_child(_label("Нові люди приходять кожні 3 дні.", 15, Color("8f7f68")))


func _refresh_guide() -> void:
	var sig := str(state.chapters) + str(state.old_maps.size()) + str(state.money >= 60) + str(state.rivals.size()) + str(state.money / 500)
	if sig == guide_sig:
		return
	guide_sig = sig
	for c in guide_list.get_children():
		c.queue_free()
	guide_list.add_child(_label("Кожен розділ показує на мапі нові знаки — так ти вчишся знаходити великі жили.", 17, Color("c9b48f")))
	for i in GameState.CHAPTERS.size():
		var ch: Dictionary = GameState.CHAPTERS[i]
		var owned: bool = state.chapters[i]
		var p := _panel(Color("e9d8b4") if owned else PANEL)
		guide_list.add_child(p)
		var h := HBoxContainer.new()
		p.add_child(h)
		var col := Color("2b1f14") if owned else Color("f5e6c8")
		var l := _label("%d. %s\n%s" % [i + 1, ch["title"], ch["desc"]], 17, col)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		if owned:
			var done := _label("Прочитано", 15, Color("3d6630"))
			done.autowrap_mode = TextServer.AUTOWRAP_OFF
			h.add_child(done)
		else:
			var locked: bool = i > 0 and not state.chapters[i - 1]
			var b := _button("$%d" % ch["price"] if not locked else "спершу %d" % i, func(): state.buy_chapter(i), false)
			b.custom_minimum_size = Vector2(120, 0)
			b.disabled = locked
			if not locked:
				_gold_button(b)
			h.add_child(b)
	guide_list.add_child(_label("Чужі заявки", 20, ACCENT))
	if state.rivals.is_empty():
		guide_list.add_child(_label("«%s» поки нічого не забила." % state.rival_name, 16, Color("a8957a")))
	for ri in state.rivals.size():
		var r: Dictionary = state.rivals[ri]
		var p := _panel(Color("261e17"))
		guide_list.add_child(p)
		var h := HBoxContainer.new()
		p.add_child(h)
		var lm := state.nearest_landmark(r["pos"])
		var l := _label("Біля %s · %s\nКинуть за %d днів, якщо не чіпатимуть" % [lm["name"], state.terrain_at(r["pos"]), maxi(22 - (state.day() - int(r["day"])), 0)], 16)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		var b := _button("Перекупити $%d" % state.buyout_price(ri), func():
			var si := state.buy_out_rival(ri)
			if si >= 0:
				sel_point = state.sites[si]["pos"]
				sel_site = si
				guide_sig = ""
				_show_page(1), false)
		b.custom_minimum_size = Vector2(210, 0)
		b.disabled = state.money < state.buyout_price(ri)
		if not b.disabled:
			_gold_button(b)
		h.add_child(b)
	guide_list.add_child(_label("Старі карти", 20, ACCENT))
	if state.old_maps.is_empty():
		guide_list.add_child(_label("Ще немає. Купи в таборі — на мапі з'явиться коло, де шукати.", 16, Color("a8957a")))
	for m in state.old_maps:
		var p := _panel(Color("e9d8b4"))
		guide_list.add_child(p)
		p.add_child(_label(m["text"], 17, Color("2b1f14")))
