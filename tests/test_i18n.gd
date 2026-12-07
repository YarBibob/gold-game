extends SceneTree
## Англійський переклад: прості, шаблонні й складені рядки.

var errors := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		errors += 1
		print("FAIL: ", what)

func _initialize() -> void:
	var t := I18n.new()
	var cases := {
		"Табір": "Camp",
		"Продано 3.0 г по $12.0 = $36": "Sold 3.0 g at $12.0 = $36",
		"Хто: Біллі": "Who: Billy",
		"Відправити Старий Сем": "Send Old Sam",
		"Ділянка №2 (Сиві Зуби)": "Claim #2 (Grey Teeth)",
		"копає (3 год) → Ділянка №1 (Коліно річки)": "digging (3 h) → Claim #1 (River Bend)",
		"Річка · 3 год ходу · глибина 1 · залишок жили 80%": "River · 3 h walk · depth 1 · vein left 80%",
		"Проба ще не бралась на цій глибині. Викопано мішків: 3.": "No sample taken at this depth yet. Sacks dug: 3.",
		"Настала весна: дощі, у дорозі частіше трапляється лихо.": "Season change — spring: rain, more trouble on the road.",
		"«Від Мертва сосна іди на схід, кілька кроків. Шукай там, де вода складає пісок».": "«From Dead Pine go east, a few steps. Look where the water piles up sand».",
		"Україна": "Ukraine",
		"День 3 · 08:00\nВесна · 18 дн": "Day 3 · 08:00\nSpring · 18 d",
		"x1": "x1",
		"«Брати Стоун» забила заявку біля Вовчий ліс. Хто перший, того й жила.": "«Stone Brothers» staked a claim near Wolf Woods. First come, first served.",
	}
	for k in cases:
		var got := t.translate(k)
		check(got == cases[k], "%s -> %s" % [k, got])
	# Кожен ключ перекладу з підставленими значеннями має дати англійський шаблон з тими ж значеннями.
	var cyr := RegEx.new()
	cyr.compile("[А-Яа-яІіЇїЄєҐґ]")
	var ph := RegEx.new()
	ph.compile("%(%|[-0-9.]*[dsf])")
	var f := FileAccess.open("res://data/en.json", FileAccess.READ)
	var data: Dictionary = JSON.parse_string(f.get_as_text())
	f.close()
	var n_keys := 0
	for k in data:
		var samples := {"d": "7", "s": "Біллі", "f": "1.5"}
		var make := func(src: String, sub_ua: bool) -> String:
			var out := ""
			var pos := 0
			for m in ph.search_all(src):
				out += src.substr(pos, m.get_start() - pos)
				var tp := m.get_string(1)
				out += "%" if tp == "%" else (samples[tp.substr(tp.length() - 1)] if sub_ua or not tp.ends_with("s") else "Billy")
				pos = m.get_end()
			return out + src.substr(pos)
		var src_text: String = make.call(k, true)
		var want: String = make.call(data[k], false)
		# Підставлене ім'я Біллі саме перекладається в Billy.
		var got := t.translate(src_text)
		n_keys += 1
		if k in ["Є"] or cyr.search(k) == null:
			continue
		check(got == want and cyr.search(got) == null, "ключ «%s»: %s ≠ %s" % [k, got, want])
	print("перевірено ключів: %d" % n_keys)
	var t0 := Time.get_ticks_msec()
	for i in 300:
		t.cache.clear()
		t.translate("Руда: %d мішків · Золото: %.1f г (≈ $%d)\nЛюди: 3 / 8 місць · витрати $25 на день\nНіхто не промиває. Признач промивальника в «Бригаді»." % [i, i * 0.5, i * 6])
	print("300 складних перекладів: %d мс" % (Time.get_ticks_msec() - t0))
	print("ПОМИЛОК: %d" % errors)
	quit(1 if errors > 0 else 0)
