class_name GameState
extends RefCounted
## Уся логіка «Пошуку золота»: ти менеджер, роботяги копають і промивають.
## Час іде в ігрових годинах: tick(години). Інтерфейс лише викликає методи.

signal changed
signal message(text: String)
signal event_started(ev: Dictionary)

const WORLD := Vector2(1.0, 1.4)          # мапа в «світових» одиницях (портрет)
const CAMP := Vector2(0.55, 1.28)
const GOAL_MONEY := 25000
const WALK_SPEED := 0.13                   # одиниць мапи за годину
const DIG_HOURS := 2.5
const PROBE_HOURS := 1.0
const DEEPER_HOURS := 6.0
const WASH_HOURS := 1.5
const BAG_SIZE := 5
const MAX_DEPTH := 5
const FOG_W := 12
const FOG_H := 17
const MAP_PRICE := 50
const TENT_PRICE := 150

## Будівлі й спорядження табору: рівні та ціни.
const BUILDINGS := {
	"tent": {"title": "Табір", "levels": ["Намет", "Два намети й прапор", "Зруб і загорожа", "Склад", "Барак"],
		"prices": [0, 160, 380, 700, 1200], "desc": "+2 місця для людей, табір гарнішає"},
	"sluice": {"title": "Промивка", "levels": ["Лоток", "Шлюз", "Драга"],
		"prices": [0, 300, 950], "desc": "промивають швидше"},
	"tools": {"title": "Інструмент", "levels": ["Лопати", "Кайла", "Відбійні молотки"],
		"prices": [0, 420, 1300], "desc": "копають і заглиблюються швидше"},
	"cart": {"title": "Перевезення", "levels": ["Мішки на плечах", "Тачки", "Вози з мулами"],
		"prices": [0, 380, 1100], "desc": "більше руди за ходку, швидше ходять"},
	"kitchen": {"title": "Кухня", "levels": ["Багаття", "Кухня", "Кухар"],
		"prices": [0, 260, 820], "desc": "люди відновлюють сили швидше, їжа дешевша"},
}
const BUILD_ORDER := ["tent", "sluice", "tools", "cart", "kitchen"]
const FOOD_PER_WORKER := 4

## Скільки золота дає мішок на різній глибині (0..3), залежно від типу жили.
const DEPTH_MULT := {
	"placer": [1.0, 1.15, 0.7, 0.4, 0.2, 0.1],      # розсип: багато зверху, глибше пусто
	"soil": [0.8, 1.3, 1.6, 1.3, 0.9, 0.6],         # жила під іржавим ґрунтом
	"quartz": [0.45, 0.9, 1.6, 2.5, 3.2, 4.0],      # кварц: чим глибше, тим багатше
}
## Глибше за це копати нема сенсу (і гра не дасть).
const DEPTH_LIMIT := {"placer": 2, "soil": 3, "quartz": 5, "": 2}

const CHAPTERS := [
	{"title": "Як брати пробу", "desc": "Проба показує, скільки золота в мішку на цій глибині.", "price": 0},
	{"title": "Кварц не бреше", "desc": "На мапі видно білі кварцові виходи. Кварцові жили багатшають углиб.", "price": 60},
	{"title": "Чорний пісок і коліна річок", "desc": "На мапі видно чорний пісок. Розсип багатий зверху — глибше не копай.", "price": 90},
	{"title": "Колір ґрунту", "desc": "На мапі видно іржаві плями: під ними жила на середній глибині.", "price": 120},
	{"title": "Як читати старі карти", "desc": "Коло на старій карті вдвічі менше — точніше місце.", "price": 150},
	{"title": "Великі жили й розломи", "desc": "На мапі видно розлом, біля якого лежить Головна жила краю.", "price": 400},
]

const SIGN_CHAPTER := {"quartz": 1, "black_sand": 2, "rust": 3}

const TRAITS := {
	"Витривалий": {"energy": 0.7, "desc": "втомлюється на 30% менше"},
	"Промивальник": {"wash": 1.3, "desc": "+30% золота при промиванні"},
	"Носильник": {"speed": 1.3, "bag": 2, "desc": "ходить швидше, носить +2 мішки"},
	"Знає гори": {"quartz": 1.25, "desc": "+25% з кварцових жил"},
	"Новачок": {"desc": "нічого особливого, зате дешевий"},
	"Ледачий": {"dig": 1.3, "desc": "копає на 30% повільніше"},
}

const NAMES := ["Марта", "Старий Сем", "Джо", "Мовчун Ед", "Руда Кейт", "Тарас", "Габріель", "Олекса", "Бетті", "Ірландець Пет", "Мігель", "Тихий Лі"]
const COLORS := [Color("2f6fb0"), Color("2f8f5b"), Color("7d3c98"), Color("d35400"), Color("16a085"), Color("8e44ad"), Color("b03a2e")]

var rng := RandomNumberGenerator.new()

var hours := 8.0
var money := 120
var gold := 0.0
var gold_price := 12.0
var camp_ore: Array = []        # мішки руди в таборі (кожен = грами золота всередині)
var workers: Array = []
var candidates: Array = []
var sites: Array = []
var veins: Array = []
var signs: Array = []
var landmarks: Array = []
var old_maps: Array = []
var chapters := [true, false, false, false, false, false]
var fog := PackedByteArray()
var blds := {"tent": 1, "sluice": 0, "tools": 0, "cart": 0, "kitchen": 0}
var main_vein_worked := false
var claims_bought := 0
var base_price := 12.0
var sold_today := 0.0
var best_sack := 0.0
var tutorial_step := 0
var pending_event: Dictionary = {}
var won := false
var total_gold := 0.0
var sold_once := false
var region := 1
var rivals: Array = []          # ділянки, які викупила чужа компанія
var rival_name := ""
var season_shown := -1

# --- Дім: куди ти врешті переїдеш, коли награєшся золота
var home_country := ""          # ISO-код країни, порожньо = ще не обрано
var city_name := ""
var home_level := 0
var home_items := {}            # ключ предмета -> true

# Географія (для малювання й для золота).
var river := PackedVector2Array()
var peaks: Array = []
var hills: Array = []
var trees: Array = []
var fault := PackedVector2Array()


const SAVE_PATH := "user://save_gold.txt"
const SAVE_VERSION := 4

## Поля, які лягають у збереження (решта рахується наново).
const SAVED := [
	"hours", "money", "gold", "gold_price", "base_price", "sold_today", "camp_ore",
	"workers", "candidates", "sites", "veins", "signs", "landmarks", "chapters",
	"fog", "blds", "main_vein_worked", "claims_bought", "best_sack", "tutorial_step",
	"won", "total_gold", "sold_once", "river", "peaks", "hills", "trees", "fault",
	"region", "rivals", "rival_name", "season_shown",
	"home_country", "city_name", "home_level", "home_items",
]


func to_save() -> Dictionary:
	var d := {"v": SAVE_VERSION}
	for key in SAVED:
		d[key] = get(key)
	# Стара карта посилається на жилу — зберігаємо її номер, а не копію.
	var maps: Array = []
	for m in old_maps:
		maps.append({"text": m["text"], "center": m["center"], "radius": m["radius"], "vein": veins.find(m["vein"])})
	d["old_maps"] = maps
	return d


func apply_save(d: Dictionary) -> bool:
	var v := int(d.get("v", 0))
	if v < 3 or v > SAVE_VERSION:
		return false
	for key in SAVED:
		if d.has(key):
			set(key, d[key])
	old_maps = []
	for m in d.get("old_maps", []):
		var vi := int(m.get("vein", -1))
		if vi >= 0 and vi < veins.size():
			old_maps.append({"text": m["text"], "center": m["center"], "radius": m["radius"], "vein": veins[vi]})
	pending_event = {}
	return true


func save_to_disk() -> bool:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(var_to_str(to_save()))
	f.close()
	return true


static func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


static func delete_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH) if false else SAVE_PATH)


## Повертає відновлену гру або null, якщо збереження немає чи воно побите.
static func load_from_disk() -> GameState:
	if not FileAccess.file_exists(SAVE_PATH):
		return null
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return null
	var text := f.get_as_text()
	f.close()
	var data = str_to_var(text)
	if typeof(data) != TYPE_DICTIONARY:
		return null
	var g := GameState.new(0)
	if not g.apply_save(data):
		return null
	return g


func _init(seed_value: int = -1) -> void:
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	rival_name = RIVAL_NAMES[rng.randi_range(0, RIVAL_NAMES.size() - 1)]
	_generate_world()
	workers.append(_make_worker("Біллі", "Новачок", 5))
	_refresh_candidates()


# ================================================================ світ

func _generate_world() -> void:
	# Річка з півночі на південь.
	var x := rng.randf_range(0.35, 0.5)
	var phase := rng.randf() * TAU
	for i in 26:
		var y := 0.16 + (WORLD.y - 0.16) * i / 25.0
		var px := x + sin(phase + i * 0.55) * 0.12 + (0.25 * i / 25.0)
		river.append(Vector2(clampf(px, 0.1, 0.9), y))

	# Гори на півночі.
	for i in 8:
		var px := 0.06 + i * 0.125 + rng.randf_range(-0.03, 0.03)
		var py := rng.randf_range(0.12, 0.3)
		peaks.append({"pos": Vector2(px, py), "size": rng.randf_range(0.09, 0.14)})
	var top: Dictionary = peaks[0]
	for p in peaks:
		if p["size"] > top["size"]:
			top = p
	# Пагорби посередині.
	for i in 9:
		hills.append(Vector2(rng.randf_range(0.05, 0.95), rng.randf_range(0.42, 0.78)))
	# Ліси.
	for c in 6:
		var center := Vector2(rng.randf_range(0.08, 0.92), rng.randf_range(0.55, 1.3))
		for k in 9:
			var tp: Vector2 = center + Vector2(rng.randf_range(-0.09, 0.09), rng.randf_range(-0.07, 0.07))
			if _dist_to_river(tp) > 0.05 and tp.distance_to(CAMP) > 0.12 and tp.y < WORLD.y - 0.02:
				trees.append(tp)

	# Орієнтири.
	landmarks.append({"name": "Сиві Зуби", "pos": top["pos"] + Vector2(0, 0.02)})
	var bend := _river_bend()
	landmarks.append({"name": "Коліно річки", "pos": bend})
	landmarks.append({"name": "Вовчий ліс", "pos": trees[rng.randi_range(0, trees.size() - 1)] if trees.size() > 0 else Vector2(0.2, 0.9)})
	landmarks.append({"name": "Скеля-череп", "pos": hills[0]})
	landmarks.append({"name": "Мертва сосна", "pos": Vector2(rng.randf_range(0.1, 0.9), rng.randf_range(0.8, 1.1))})

	# Жили.
	var tut := CAMP + Vector2(-0.17, -0.07)
	veins.append({"pos": tut, "power": 2.6, "radius": 0.05, "kind": "placer", "name": "Навчальна жила"})
	veins.append({"pos": bend + Vector2(0.02, 0), "power": rng.randf_range(4.0, 5.2), "radius": 0.06, "kind": "placer"})
	var bend2 := river[rng.randi_range(8, 14)]
	veins.append({"pos": bend2, "power": rng.randf_range(3.4, 4.4), "radius": 0.05, "kind": "placer"})
	for i in 2:
		veins.append({"pos": hills[1 + i] + Vector2(rng.randf_range(-0.03, 0.03), 0.02), "power": rng.randf_range(4.2, 5.6), "radius": 0.05, "kind": "soil"})
	for i in 2:
		var pk: Dictionary = peaks[rng.randi_range(0, peaks.size() - 1)]
		veins.append({"pos": pk["pos"] + Vector2(0, 0.08), "power": rng.randf_range(6.0, 8.0), "radius": 0.05, "kind": "quartz"})
	var main_pos := Vector2(0.88 if rng.randf() < 0.5 else 0.12, rng.randf_range(0.2, 0.32))
	veins.append({"pos": main_pos, "power": 11.0, "radius": 0.045, "kind": "quartz", "name": "Головна жила"})
	fault.append(main_pos + Vector2(-0.18, -0.12))
	fault.append(main_pos + Vector2(-0.05, -0.02))
	fault.append(main_pos + Vector2(0.06, 0.1))
	fault.append(main_pos + Vector2(0.1, 0.22))

	# Знаки біля жил (видно лише з розділом путівника) + кілька обманок.
	for v in veins:
		var kind: String = {"placer": "black_sand", "soil": "rust", "quartz": "quartz"}[v["kind"]]
		if v.get("name", "") == "Навчальна жила":
			continue
		for k in rng.randi_range(2, 3):
			var off: Vector2 = Vector2.from_angle(rng.randf() * TAU) * v["radius"] * rng.randf_range(0.3, 1.2)
			signs.append({"pos": v["pos"] + off, "kind": kind})
	for kind in ["quartz", "black_sand", "rust"]:
		signs.append({"pos": Vector2(rng.randf_range(0.1, 0.9), rng.randf_range(0.3, 1.1)), "kind": kind})

	# Навчальна ділянка вже відома.
	sites.append({"name": "Навчальна жила", "pos": tut, "depth": 0, "left": 1.0, "probe": -1, "sacks": 0, "tutorial": true})

	fog.resize(FOG_W * FOG_H)
	fog.fill(0)
	reveal(CAMP, 0.42)


func _dist_to_river(p: Vector2) -> float:
	var best := 99.0
	for i in river.size() - 1:
		var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, river[i], river[i + 1])
		best = minf(best, p.distance_to(q))
	return best


func _river_bend() -> Vector2:
	var best := river[5]
	var best_c := 0.0
	for i in range(4, river.size() - 6):
		var c: float = absf((river[i] - river[i - 1]).angle_to(river[i + 1] - river[i]))
		if c > best_c:
			best_c = c
			best = river[i]
	return best


func reveal(p: Vector2, r: float) -> void:
	for fy in FOG_H:
		for fx in FOG_W:
			var c: Vector2 = Vector2((fx + 0.5) / FOG_W * WORLD.x, (fy + 0.5) / FOG_H * WORLD.y)
			if c.distance_to(p) <= r:
				fog[fy * FOG_W + fx] = 1


func is_revealed(p: Vector2) -> bool:
	var fx: int = clampi(int(p.x / WORLD.x * FOG_W), 0, FOG_W - 1)
	var fy: int = clampi(int(p.y / WORLD.y * FOG_H), 0, FOG_H - 1)
	return fog[fy * FOG_W + fx] == 1


func explored_percent() -> int:
	var n := 0
	for b in fog:
		n += b
	return int(100.0 * n / fog.size())


## Скільки грамів золота в мішку з цієї точки на цій глибині.
func gold_at(p: Vector2, depth: int) -> float:
	var g := 0.0
	for v in veins:
		var d: float = p.distance_to(v["pos"])
		var r: float = v["radius"]
		g += v["power"] * exp(-(d * d) / (2.0 * r * r)) * DEPTH_MULT[v["kind"]][clampi(depth, 0, MAX_DEPTH)]
	return g


func vein_kind_at(p: Vector2) -> String:
	var best := ""
	var best_w := 0.05
	for v in veins:
		var d: float = p.distance_to(v["pos"])
		var w: float = v["power"] * exp(-(d * d) / (2.0 * v["radius"] * v["radius"]))
		if w > best_w:
			best_w = w
			best = v["kind"]
	return best


static func grade_name(g: float) -> String:
	if g < 0.3:
		return "порожньо"
	if g < 1.0:
		return "слабко"
	if g < 2.5:
		return "добре"
	return "багата жила!"


func mountain(p: Vector2) -> bool:
	return p.y < 0.34


func terrain_at(p: Vector2) -> String:
	if _dist_to_river(p) < 0.035:
		return "Річка"
	if p.y < 0.34:
		return "Гори"
	for t in trees:
		if p.distance_to(t) < 0.05:
			return "Ліс"
	if p.y < 0.8:
		return "Пагорби"
	return "Долина"


func nearest_landmark(p: Vector2) -> Dictionary:
	var best: Dictionary = landmarks[0]
	for l in landmarks:
		if p.distance_to(l["pos"]) < p.distance_to(best["pos"]):
			best = l
	return best


func travel_hours(p: Vector2, w: Dictionary = {}) -> float:
	var speed: float = WALK_SPEED * _speed_mult() * (float(TRAITS[w["trait"]].get("speed", 1.0)) if not w.is_empty() else 1.0)
	var h: float = CAMP.distance_to(p) / speed
	if p.y < 0.34:
		h *= 1.4     # у горах повільніше
	return snappedf(h, 0.1)


func visible_signs() -> Array:
	var out: Array = []
	for s in signs:
		if chapters[SIGN_CHAPTER[s["kind"]]] and is_revealed(s["pos"]):
			out.append(s)
	return out


# ================================================================ ділянки

func site_at(p: Vector2, r: float = 0.045) -> int:
	for i in sites.size():
		if p.distance_to(sites[i]["pos"]) < r:
			return i
	return -1


## Скільки коштує заявка. Кожна наступна дорожча, а гарне місце — ще дорожче.
func claim_price(p: Vector2 = Vector2(-1, -1)) -> int:
	var base := 140.0 * pow(1.28, claims_bought)
	if p.x >= 0:
		base *= claim_factor(p)
	return int(round(base / 10.0)) * 10


## Чому ця ділянка дорожча: гори, знаки з путівника, коло старої карти.
func claim_factor(p: Vector2) -> float:
	var f := 1.0
	if p.y < 0.34:
		f *= 1.6                      # у горах заявки дорогі
	elif _dist_to_river(p) < 0.04:
		f *= 1.25                     # берег річки теж цінують
	for s in visible_signs():
		if s["pos"].distance_to(p) < 0.06:
			f *= 1.35
			break
	for m in old_maps:
		if m["center"].distance_to(p) < float(m["radius"]):
			f *= 1.2
			break
	return f


func claim_reason(p: Vector2) -> String:
	var parts: Array[String] = []
	if p.y < 0.34:
		parts.append("гори")
	elif _dist_to_river(p) < 0.04:
		parts.append("берег річки")
	for s in visible_signs():
		if s["pos"].distance_to(p) < 0.06:
			parts.append("знаки золота")
			break
	for m in old_maps:
		if m["center"].distance_to(p) < float(m["radius"]):
			parts.append("стара карта")
			break
	return ", ".join(parts)


## Створює (або знаходить) ділянку в точці. Нова коштує грошей.
func ensure_site(p: Vector2) -> int:
	var i: int = site_at(p)
	if i >= 0:
		return i
	var ri := rival_at(p)
	if ri >= 0:
		message.emit("Тут уже заявка «%s». Перекупити коштує $%d." % [rival_name, buyout_price(ri)])
		return -1
	if winter() and mountain(p):
		message.emit("Узимку в горах не копають — перевал замело.")
		return -1
	var price := claim_price(p)
	if money < price:
		message.emit("Заявка на ділянку коштує $%d. Нема грошей." % price)
		return -1
	money -= price
	claims_bought += 1
	message.emit("Викуплено заявку на ділянку за $%d." % price)
	var lm: Dictionary = nearest_landmark(p)
	var n := 1
	for s in sites:
		if not s.get("tutorial", false):
			n += 1
	sites.append({"name": "Ділянка №%d (%s)" % [n, lm["name"]], "pos": p, "depth": 0, "left": 1.0, "probe": -1, "sacks": 0})
	return sites.size() - 1


func site_yield(site: Dictionary) -> float:
	return gold_at(site["pos"], site["depth"]) * float(site["left"])


# ================================================================ роботяги

func _make_worker(n: String, trait_name: String, wage: int) -> Dictionary:
	return {
		"name": n, "trait": trait_name, "wage": wage, "energy": 100.0,
		"state": "camp", "task": "idle", "site": -1, "routine": false,
		"pos": CAMP, "from": CAMP, "to": CAMP, "t": 0.0, "total": 0.0,
		"action": "", "left": 0.0, "bag": [], "evented": false,
		"color": COLORS[workers.size() % COLORS.size()] if n != "Біллі" else Color("c0392b"),
	}


func capacity() -> int:
	return int(blds["tent"]) * 2


func lvl(key: String) -> int:
	return int(blds[key])


func build_price(key: String) -> int:
	var l := lvl(key)
	var prices: Array = BUILDINGS[key]["prices"]
	if l + 1 >= prices.size():
		return -1
	return int(prices[l + 1])


func build_name(key: String) -> String:
	return str(BUILDINGS[key]["levels"][lvl(key)])


func build(key: String) -> bool:
	var price := build_price(key)
	if price < 0:
		message.emit("%s: краще вже нема." % BUILDINGS[key]["title"])
		return false
	if money < price:
		message.emit("Треба $%d." % price)
		return false
	money -= price
	blds[key] = lvl(key) + 1
	message.emit("Збудовано: %s." % build_name(key))
	changed.emit()
	return true


func max_depth_at(p: Vector2) -> int:
	return int(DEPTH_LIMIT.get(vein_kind_at(p), 2))


## На якій глибині жила цього типу найбагатша (туди й веде розпорядок).
func best_depth_at(p: Vector2) -> int:
	var kind := vein_kind_at(p)
	if kind == "":
		return 0
	var arr: Array = DEPTH_MULT[kind]
	var limit := int(DEPTH_LIMIT.get(kind, 2))
	var best := 0
	for d in range(0, mini(limit, arr.size() - 1) + 1):
		if float(arr[d]) > float(arr[best]):
			best = d
	return best


func _refresh_candidates() -> void:
	candidates.clear()
	var keys := TRAITS.keys()
	for i in 3:
		var t: String = keys[rng.randi_range(0, keys.size() - 1)]
		var wage := 6
		match t:
			"Новачок": wage = 4
			"Ледачий": wage = 3
			"Промивальник", "Знає гори": wage = 8
			"Носильник", "Витривалий": wage = 7
		var nm: String = NAMES[rng.randi_range(0, NAMES.size() - 1)]
		candidates.append({"name": nm, "trait": t, "wage": wage, "fee": wage * 10 + workers.size() * 30})


func hire(ci: int) -> bool:
	if ci < 0 or ci >= candidates.size():
		return false
	if workers.size() >= capacity():
		message.emit("Немає місця в наметах. Став новий намет у таборі.")
		return false
	var c: Dictionary = candidates[ci]
	if money < c["fee"]:
		message.emit("Щоб найняти, треба $%d наперед." % c["fee"])
		return false
	money -= c["fee"]
	workers.append(_make_worker(c["name"], c["trait"], c["wage"]))
	candidates.remove_at(ci)
	message.emit("%s приєднується до табору." % c["name"])
	changed.emit()
	return true


## Звільнити — узимку або в скруту це рятує від платні.
func fire_worker(i: int) -> bool:
	if i < 0 or i >= workers.size():
		return false
	if workers.size() <= 1:
		message.emit("Останнього роботягу не звільниш — без нього роботи нема.")
		return false
	var w: Dictionary = workers[i]
	if w["bag"].size() > 0:
		camp_ore.append_array(w["bag"])
		message.emit("%s лишив %d мішків руди в таборі й поїхав." % [w["name"], w["bag"].size()])
	else:
		message.emit("%s попрощався й поїхав." % w["name"])
	workers.remove_at(i)
	changed.emit()
	return true


func worker_status(w: Dictionary) -> String:
	match w["state"]:
		"camp":
			return "у таборі, без діла"
		"travel":
			return "іде в табір з рудою" if w["to"] == CAMP else "іде на ділянку"
		"site":
			return "на ділянці, чекає наказу"
		"action":
			return {"dig": "копає", "probe": "бере пробу", "deeper": "копає глибше", "rest": "відпочиває"}.get(w["action"], w["action"]) + " (%.0f год)" % ceilf(w["left"])
		"wash":
			return "промиває руду"
		"rest_camp":
			return "відпочиває в таборі"
	return w["state"]


func bag_size(w: Dictionary) -> int:
	return BAG_SIZE + int(TRAITS[w["trait"]].get("bag", 0)) + lvl("cart") * 3


func _tool_mult() -> float:
	return [1.0, 0.7, 0.5][lvl("tools")]


func _speed_mult() -> float:
	return [1.0, 1.25, 1.6][lvl("cart")]


## Наказ: іди копати на ділянку.
func send_worker(wi: int, si: int) -> bool:
	var w: Dictionary = workers[wi]
	if winter() and mountain(sites[si]["pos"]):
		message.emit("Узимку в гори дороги нема. Чекай весни.")
		return false
	if w["state"] == "travel":
		message.emit("%s ще в дорозі." % w["name"])
		return false
	if w["energy"] < 15:
		message.emit("%s надто втомлений. Дай йому відпочити." % w["name"])
		return false
	w["task"] = "dig"
	w["site"] = si
	_start_travel(w, sites[si]["pos"])
	message.emit("%s вирушає: %s." % [w["name"], sites[si]["name"]])
	changed.emit()
	return true


func set_wash(wi: int) -> void:
	var w: Dictionary = workers[wi]
	w["task"] = "wash"
	if w["state"] == "camp" or w["state"] == "rest_camp":
		w["state"] = "camp"
	elif w["state"] != "travel":
		_start_travel(w, CAMP)
	message.emit("%s тепер промиває руду в таборі." % w["name"])
	changed.emit()


func set_routine(wi: int, on: bool) -> void:
	workers[wi]["routine"] = on
	changed.emit()


## Ручний наказ роботязі на ділянці: dig / probe / deeper / rest / return.
func order(wi: int, what: String) -> bool:
	var w: Dictionary = workers[wi]
	if w["state"] != "site":
		message.emit("%s зараз не може (%s)." % [w["name"], worker_status(w)])
		return false
	var site: Dictionary = sites[w["site"]]
	match what:
		"dig":
			if w["bag"].size() >= bag_size(w):
				message.emit("Мішки повні. Неси руду в табір.")
				return false
			if w["energy"] < 8:
				message.emit("%s без сил." % w["name"])
				return false
			_start_action(w, "dig", DIG_HOURS * float(TRAITS[w["trait"]].get("dig", 1.0)) * _tool_mult())
		"probe":
			_start_action(w, "probe", PROBE_HOURS)
		"deeper":
			if site["depth"] >= max_depth_at(site["pos"]):
				message.emit("Глибше тут порожня порода. Шукай інше місце.")
				return false
			_start_action(w, "deeper", DEEPER_HOURS * (1.0 + 0.4 * site["depth"]) * _tool_mult())
		"rest":
			_start_action(w, "rest", 6.0)
		"return":
			_start_travel(w, CAMP)
	changed.emit()
	return true


func _start_action(w: Dictionary, a: String, h: float) -> void:
	w["state"] = "action"
	w["action"] = a
	w["left"] = h


func _start_travel(w: Dictionary, to: Vector2) -> void:
	w["state"] = "travel"
	w["from"] = w["pos"]
	w["to"] = to
	w["t"] = 0.0
	var speed: float = WALK_SPEED * _speed_mult() * float(TRAITS[w["trait"]].get("speed", 1.0))
	var h: float = w["pos"].distance_to(to) / speed
	if to.y < 0.34 or w["pos"].y < 0.34:
		h *= 1.4
	w["total"] = maxf(h, 0.3)
	w["evented"] = false


# ================================================================ час

func tick(dt: float) -> void:
	if not pending_event.is_empty():
		return
	var day_before: int = day()
	hours += dt
	for i in workers.size():
		_update_worker(i, dt)
		if not pending_event.is_empty():
			break
	if day() != day_before:
		_new_day()
	_check_tutorial()
	changed.emit()


func day() -> int:
	return int(hours / 24.0) + 1


## Скільки коштує переїзд: перший край дешевший, далі дорожчає.
const MOVE_PRICES := [25000, 45000, 80000, 120000]
## Рівні житла: кожен наступний дорожчий.
const HOME_LEVELS := [
	{"name": "Намет на ділянці", "price": 0},
	{"name": "Дерев'яна хатина", "price": 2000},
	{"name": "Будинок із ґанком", "price": 8000},
	{"name": "Маєток із колонами", "price": 25000},
	{"name": "Садиба з вежею", "price": 60000},
]

## Косметика. Чисто для душі.
const HOME_ITEMS := {
	"fence": {"name": "Паркан", "price": 600},
	"garden": {"name": "Сад і грядки", "price": 1200},
	"dog": {"name": "Пес Самородок", "price": 900},
	"bike": {"name": "Велосипед", "price": 1500},
	"well": {"name": "Криниця", "price": 1800},
	"lamp": {"name": "Ліхтарі вздовж дороги", "price": 2500},
	"pond": {"name": "Ставок із качками", "price": 3500},
	"car": {"name": "Автомобіль", "price": 9000},
	"statue": {"name": "Статуя себе", "price": 15000},
	"sign": {"name": "Вивіска з назвою міста", "price": 2200},
	"flag": {"name": "Прапор на даху", "price": 700},
	"weather": {"name": "Флюгер-півник", "price": 500},
}
const ITEM_ORDER := ["weather", "flag", "fence", "dog", "garden", "bike", "sign", "well", "lamp", "pond", "car", "statue"]

const RIVAL_NAMES := ["Компанія Голдмена", "Брати Стоун", "Пацифік Майнінг", "Контора Вілсона", "Синдикат «Орел»"]

const SEASON_DAYS := 20
const SEASONS := ["Весна", "Літо", "Осінь", "Зима"]

## 0 Весна, 1 Літо, 2 Осінь, 3 Зима — міняються кожні 20 днів.
func season() -> int:
	return int((day() - 1) / SEASON_DAYS) % SEASONS.size()


func season_name() -> String:
	return SEASONS[season()]


func season_note() -> String:
	match season():
		0: return "дощі, у дорозі частіше трапляється лихо"
		1: return "сухо й тепло, люди менше втомлюються"
		2: return "скупники дають більше, але темніє рано"
		3: return "їжа вдвічі дорожча, у горах не копають"
	return ""


func season_days_left() -> int:
	return SEASON_DAYS - ((day() - 1) % SEASON_DAYS)


func winter() -> bool:
	return season() == 3


## Чужа заявка поблизу точки (або -1).
func rival_at(p: Vector2, r: float = 0.055) -> int:
	for i in rivals.size():
		if rivals[i]["pos"].distance_to(p) < r:
			return i
	return -1


func buyout_price(i: int) -> int:
	return int(claim_price(rivals[i]["pos"]) * 2.5)


## Перекупити ділянку в конкурента — дорого, зате місце вже розвідане.
func buy_out_rival(i: int) -> int:
	if i < 0 or i >= rivals.size():
		return -1
	var price := buyout_price(i)
	if money < price:
		message.emit("Перекупити заявку коштує $%d." % price)
		return -1
	var pos: Vector2 = rivals[i]["pos"]
	money -= price
	claims_bought += 1
	rivals.remove_at(i)
	var lm := nearest_landmark(pos)
	var n := 1
	for st in sites:
		if not st.get("tutorial", false):
			n += 1
	sites.append({"name": "Ділянка №%d (%s)" % [n, lm["name"]], "pos": pos, "depth": 0, "left": 1.0, "probe": -1, "sacks": 0})
	reveal(pos, 0.12)
	message.emit("Перекуплено заявку в «%s» за $%d." % [rival_name, price])
	changed.emit()
	return sites.size() - 1


## Час від часу конкурент забиває собі одну з добрих жил, а старі заявки кидає.
func _rivals_act() -> void:
	# Кинуті заявки звільняються — конкурент теж не всесильний.
	for i in range(rivals.size() - 1, -1, -1):
		if day() - int(rivals[i]["day"]) > 22:
			var lm0 := nearest_landmark(rivals[i]["pos"])
			rivals.remove_at(i)
			message.emit("«%s» згорнула роботи біля %s. Місце вільне." % [rival_name, lm0["name"]])
	if day() < 10 or day() % 5 != 0:
		return
	if rivals.size() >= 2 + region:
		return
	# Кандидати: добрі вільні жили. Вибір випадковий серед кращих, тож шанс є і в тебе.
	var free: Array = []
	for v in veins:
		if v.get("name", "") == "Навчальна жила":
			continue
		var pos: Vector2 = v["pos"]
		if site_at(pos, 0.06) >= 0 or rival_at(pos) >= 0:
			continue
		free.append(v)
	if free.is_empty():
		return
	free.sort_custom(func(a, b): return float(a["power"]) > float(b["power"]))
	var pick: Dictionary = free[rng.randi_range(0, mini(2, free.size() - 1))]
	rivals.append({"pos": pick["pos"], "day": day()})
	reveal(pick["pos"], 0.1)
	var lm := nearest_landmark(pick["pos"])
	message.emit("«%s» забила заявку біля %s. Хто перший, того й жила." % [rival_name, lm["name"]])


func clock() -> String:
	return "%02d:00" % (int(hours) % 24)


func _new_day() -> void:
	var bill := daily_cost()
	if money >= bill:
		money -= bill
	else:
		money = 0
		message.emit("Не вистачило на платню й харчі! Люди незадоволені.")
		for w in workers:
			w["energy"] = maxf(w["energy"] - 20.0, 0.0)
	var season_pull: float = 1.02 if season() == 2 else (0.99 if winter() else 1.0)
	base_price = clampf(base_price * rng.randf_range(0.94, 1.07) * season_pull, 9.0, 20.0)
	# Ціна поволі вертається до ринкової після великих продажів.
	gold_price = snappedf(clampf(lerpf(gold_price, base_price, 0.45), 5.0, 22.0), 0.1)
	sold_today = 0.0
	if day() % 3 == 0:
		_refresh_candidates()
	if season() != season_shown:
		season_shown = season()
		message.emit("Настала %s: %s." % [season_name().to_lower(), season_note()])
	_rivals_act()


# ---------------------------------------------------------------- дім

func home_chosen() -> bool:
	return home_country != ""


func home_name() -> String:
	if not home_chosen():
		return "Країна ще не обрана"
	var n := WorldData.name_of(home_country)
	return n if n != "" else home_country


func home_lat() -> float:
	return WorldData.center_of(home_country).x if home_chosen() else 45.0


func home_biome() -> String:
	return WorldData.biome_for(home_lat()) if home_chosen() else "forest"


func home_note() -> String:
	return WorldData.note_for(home_lat()) if home_chosen() else ""


func choose_home(iso: String) -> void:
	if WorldData.name_of(iso) == "":
		return
	home_country = iso
	if city_name == "":
		city_name = "Нове Ельдорадо"
	message.emit("Ти вибрав землю: %s." % home_name())
	changed.emit()


func set_city_name(n: String) -> void:
	city_name = n.strip_edges().substr(0, 24)
	changed.emit()


func home_level_name() -> String:
	return str(HOME_LEVELS[home_level]["name"])


func home_upgrade_price() -> int:
	if home_level + 1 >= HOME_LEVELS.size():
		return -1
	return int(HOME_LEVELS[home_level + 1]["price"])


func upgrade_home() -> bool:
	if not home_chosen():
		message.emit("Спершу обери країну на глобусі.")
		return false
	var price := home_upgrade_price()
	if price < 0:
		message.emit("Більшого дому вже не збудуєш.")
		return false
	if money < price:
		message.emit("Треба $%d." % price)
		return false
	money -= price
	home_level += 1
	message.emit("Збудовано: %s." % home_level_name())
	changed.emit()
	return true


func has_item(key: String) -> bool:
	return bool(home_items.get(key, false))


func buy_item(key: String) -> bool:
	if not home_chosen():
		message.emit("Спершу обери країну на глобусі.")
		return false
	if has_item(key):
		return false
	var price: int = int(HOME_ITEMS[key]["price"])
	if money < price:
		message.emit("Треба $%d." % price)
		return false
	money -= price
	home_items[key] = true
	message.emit("Куплено: %s." % HOME_ITEMS[key]["name"])
	changed.emit()
	return true


func home_spent() -> int:
	var sum := 0
	for i in range(1, home_level + 1):
		sum += int(HOME_LEVELS[i]["price"])
	for key in home_items:
		if bool(home_items[key]):
			sum += int(HOME_ITEMS[key]["price"])
	return sum


func move_price() -> int:
	var i := mini(region - 1, MOVE_PRICES.size() - 1)
	var base := int(MOVE_PRICES[i])
	# За межами таблиці кожен наступний край на $40 000 дорожчий.
	return base + maxi(region - MOVE_PRICES.size(), 0) * 40000


func goal_money() -> int:
	return GOAL_MONEY * region


## Переїзд: нова земля, ті самі люди, путівник і табір. Ділянки лишаються позаду.
func relocate() -> bool:
	var price := move_price()
	if money < price:
		message.emit("Переїзд коштує $%d." % price)
		return false
	money -= price
	region += 1
	_fresh_land()
	for w in workers:
		_send_worker_home(w)
	tutorial_step = TUTORIAL.size() - 1
	message.emit("Новий край! Жили тут на %d%% багатші, а мета — $%d." % [int(richness() * 100 - 100), goal_money()])
	changed.emit()
	return true


## Почати цей самий край наново: нова земля, стартовий табір, але номер краю лишається.
## Путівник і дім нікуди не діваються — знання й садиба твої назавжди.
func restart_region() -> bool:
	hours = 8.0
	money = 200 + (region - 1) * 150
	gold = 0.0
	gold_price = 12.0
	base_price = 12.0
	sold_today = 0.0
	blds = {"tent": 1, "sluice": 0, "tools": 0, "cart": 0, "kitchen": 0}
	workers = [_make_worker("Біллі", "Новачок", 5)]
	season_shown = -1
	_fresh_land()
	_refresh_candidates()
	tutorial_step = TUTORIAL.size() - 1
	message.emit("Край %d — спроба з початку. Табір новий, путівник і дім лишаються з тобою." % region)
	changed.emit()
	return true


func richness() -> float:
	return 1.0 + 0.3 * (region - 1)


## Нова земля для поточного краю: мапа, жили, конкурент, чистий аркуш по ділянках.
func _fresh_land() -> void:
	rng.randomize()
	river = PackedVector2Array()
	fault = PackedVector2Array()
	peaks = []
	hills = []
	trees = []
	landmarks = []
	veins = []
	signs = []
	sites = []
	old_maps = []
	rivals = []
	camp_ore = []
	fog = PackedByteArray()
	claims_bought = 0
	main_vein_worked = false
	won = false
	rival_name = RIVAL_NAMES[rng.randi_range(0, RIVAL_NAMES.size() - 1)]
	_generate_world()
	var richer := richness()
	for v in veins:
		if v.get("name", "") != "Навчальна жила":
			v["power"] = v["power"] * richer


func _send_worker_home(w: Dictionary) -> void:
	w["pos"] = CAMP
	w["from"] = CAMP
	w["to"] = CAMP
	w["state"] = "camp"
	w["task"] = "idle"
	w["site"] = -1
	w["routine"] = false
	w["bag"] = []
	w["energy"] = 100.0


func food_per_worker() -> int:
	var base := maxi(FOOD_PER_WORKER - lvl("kitchen"), 1)
	return base * 2 if winter() else base


func daily_cost() -> int:
	var bill := 0
	for w in workers:
		bill += int(w["wage"]) + food_per_worker()
	return bill


func _energy_mult(w: Dictionary) -> float:
	var m := float(TRAITS[w["trait"]].get("energy", 1.0))
	if season() == 1:
		m *= 0.85      # літо
	elif winter():
		m *= 1.25
	return m


func _update_worker(i: int, dt: float) -> void:
	var w: Dictionary = workers[i]
	match w["state"]:
		"travel":
			w["t"] += dt
			var k: float = clampf(w["t"] / w["total"], 0.0, 1.0)
			w["pos"] = w["from"].lerp(w["to"], k)
			w["energy"] = maxf(w["energy"] - 0.9 * dt * _energy_mult(w), 0.0)
			reveal(w["pos"], 0.12)
			if not w["evented"] and k > 0.5 and w["total"] > 2.0:
				w["evented"] = true
				if rng.randf() < (0.42 if season() == 0 else 0.3):
					_start_event(i)
			if k >= 1.0:
				_arrive(i)
		"site":
			if w["routine"]:
				_routine_step(i)
		"action":
			if w["action"] == "rest":
				w["energy"] = minf(w["energy"] + 10.0 * dt, 100.0)
			w["left"] -= dt
			if w["left"] <= 0.0:
				_finish_action(i)
		"camp":
			if w["task"] == "wash" and camp_ore.size() > 0:
				w["state"] = "wash"
				w["left"] = _wash_time()
			elif w["task"] == "dig" and w["routine"] and w["site"] >= 0 and float(sites[w["site"]]["left"]) <= 0.15:
				# Жила вичерпалась — роботяга чекає нового наказу.
				w["routine"] = false
				w["task"] = "idle"
				message.emit("%s: жила на %s вичерпана. Шукай нове місце." % [w["name"], sites[w["site"]]["name"]])
			elif w["task"] == "dig" and w["routine"] and w["site"] >= 0:
				if camp_ore.size() > 0 and not _has_washer():
					w["state"] = "wash"
					w["left"] = _wash_time()
				elif w["energy"] < 30:
					w["state"] = "rest_camp"
				else:
					send_worker(i, w["site"])
			elif w["energy"] < 100:
				w["energy"] = minf(w["energy"] + (4.0 + 3.0 * lvl("kitchen")) * dt, 100.0)
		"wash":
			w["left"] -= dt
			if w["left"] <= 0.0:
				if camp_ore.size() > 0:
					var g: float = camp_ore.pop_back() * float(TRAITS[w["trait"]].get("wash", 1.0))
					gold += g
					total_gold += g
					w["energy"] = maxf(w["energy"] - 2.0, 0.0)
				if camp_ore.size() > 0:
					w["left"] = _wash_time()
				else:
					w["state"] = "camp"
		"rest_camp":
			w["energy"] = minf(w["energy"] + (12.0 + 6.0 * lvl("kitchen")) * dt, 100.0)
			if w["energy"] >= 100.0:
				w["state"] = "camp"


func _wash_time() -> float:
	return WASH_HOURS * [1.0, 0.55, 0.3][lvl("sluice")]


func _has_washer() -> bool:
	for w in workers:
		if w["task"] == "wash":
			return true
	return false


func _arrive(i: int) -> void:
	var w: Dictionary = workers[i]
	w["pos"] = w["to"]
	if w["to"] == CAMP:
		w["state"] = "camp"
		if w["bag"].size() > 0:
			message.emit("%s приніс %d мішків руди." % [w["name"], w["bag"].size()])
			camp_ore.append_array(w["bag"])
			w["bag"] = []
	else:
		w["state"] = "site"
		reveal(w["pos"], 0.15)
		message.emit("%s на місці: %s." % [w["name"], sites[w["site"]]["name"]])


func _finish_action(i: int) -> void:
	var w: Dictionary = workers[i]
	var site: Dictionary = sites[w["site"]]
	var em: float = _energy_mult(w)
	match w["action"]:
		"dig":
			var g: float = site_yield(site) * rng.randf_range(0.75, 1.25)
			if vein_kind_at(site["pos"]) == "quartz":
				g *= float(TRAITS[w["trait"]].get("quartz", 1.0))
			w["bag"].append(snappedf(g, 0.01))
			best_sack = maxf(best_sack, g)
			for v in veins:
				if v.get("name", "") == "Головна жила" and site["pos"].distance_to(v["pos"]) < 0.06:
					if not main_vein_worked:
						main_vein_worked = true
						message.emit("Це вона — Головна жила краю! Тепер качай її до кінця.")
			site["left"] = maxf(float(site["left"]) - 0.013, 0.1)
			site["sacks"] += 1
			w["energy"] = maxf(w["energy"] - 5.5 * em, 0.0)
		"probe":
			site["probe"] = site_yield(site)
			site["probe_depth"] = site["depth"]
			w["energy"] = maxf(w["energy"] - 2.0 * em, 0.0)
			message.emit("Проба (%s, глибина %d): %s — ~%.1f г у мішку." % [site["name"], site["depth"], grade_name(site["probe"]), site["probe"]])
		"deeper":
			site["depth"] = mini(int(site["depth"]) + 1, mini(max_depth_at(site["pos"]), MAX_DEPTH))
			site["probe"] = -1
			w["energy"] = maxf(w["energy"] - 15.0 * em, 0.0)
			message.emit("%s прокопав глибше (глибина %d)." % [w["name"], site["depth"]])
	w["state"] = "site"


## Розпорядок: роботяга сам вирішує, що робити на ділянці.
func _routine_step(i: int) -> void:
	var w: Dictionary = workers[i]
	var site: Dictionary = sites[w["site"]]
	if w["bag"].size() >= bag_size(w) or w["energy"] < 12:
		_start_travel(w, CAMP)
		return
	if site["probe"] < 0 or site.get("probe_depth", -1) != site["depth"]:
		_start_action(w, "probe", PROBE_HOURS)
		return
	# Роботяга знає ремесло: доводить яму до найбагатшої глибини для цієї породи.
	if site["depth"] < best_depth_at(site["pos"]) and float(site["probe"]) > 0.15:
		_start_action(w, "deeper", DEEPER_HOURS * (1.0 + 0.4 * site["depth"]) * _tool_mult())
		return
	_start_action(w, "dig", DIG_HOURS * float(TRAITS[w["trait"]].get("dig", 1.0)) * _tool_mult())


# ================================================================ табір і крамниця

## frac — яку частку золота нести скупнику (1.0 = все).
func sell_gold(frac: float = 1.0) -> void:
	if gold <= 0.0:
		message.emit("Немає золота на продаж.")
		return
	# Містечко маленьке: чим більше несеш за раз, тим гірша ціна.
	var amount := snappedf(gold * clampf(frac, 0.05, 1.0), 0.1)
	if amount <= 0.0:
		return
	var drop: float = clampf(amount / 160.0, 0.0, 0.55)
	var avg: float = gold_price * (1.0 - drop * 0.5)
	var earned := int(amount * avg)
	money += earned
	gold_price = snappedf(maxf(gold_price * (1.0 - drop), 5.0), 0.1)
	sold_today += amount
	if drop > 0.12:
		message.emit("Продано %.1f г по сер. $%.1f = $%d. Скупник збив ціну до $%.1f/г." % [amount, avg, earned, gold_price])
	else:
		message.emit("Продано %.1f г по $%.1f = $%d" % [amount, avg, earned])
	gold = maxf(snappedf(gold - amount, 0.1), 0.0)
	sold_once = true
	if money >= goal_money() and main_vein_worked and not won:
		won = true
		message.emit("$%d і Головна жила — цей край твій! Збери $%d і переїзди в новий." % [money, move_price()])
	changed.emit()


## Скільки грошей вийде, якщо продати цю частку просто зараз.
func sale_estimate(frac: float) -> int:
	var amount: float = gold * clampf(frac, 0.0, 1.0)
	if amount <= 0.0:
		return 0
	var drop: float = clampf(amount / 160.0, 0.0, 0.55)
	return int(amount * gold_price * (1.0 - drop * 0.5))


func buy_chapter(ci: int) -> bool:
	if chapters[ci]:
		return false
	if ci > 0 and not chapters[ci - 1]:
		message.emit("Спершу прочитай попередній розділ.")
		return false
	var price: int = CHAPTERS[ci]["price"]
	if money < price:
		message.emit("Розділ коштує $%d." % price)
		return false
	money -= price
	chapters[ci] = true
	message.emit("Путівник: «%s». %s" % [CHAPTERS[ci]["title"], CHAPTERS[ci]["desc"]])
	changed.emit()
	return true


func buy_old_map() -> bool:
	if money < MAP_PRICE:
		message.emit("Стара карта коштує $%d." % MAP_PRICE)
		return false
	var pool: Array = []
	for v in veins:
		if v.get("name", "") == "Навчальна жила":
			continue
		var used := false
		for m in old_maps:
			if m["vein"] == v:
				used = true
		if not used:
			pool.append(v)
	if pool.is_empty():
		message.emit("Більше старих карт у містечку немає.")
		return false
	money -= MAP_PRICE
	var v: Dictionary = pool[rng.randi_range(0, pool.size() - 1)]
	var lm: Dictionary = nearest_landmark(v["pos"])
	var d: Vector2 = v["pos"] - lm["pos"]
	var dir := ""
	if absf(d.y) > absf(d.x):
		dir = "на південь" if d.y > 0 else "на північ"
	else:
		dir = "на схід" if d.x > 0 else "на захід"
	var far: String = "кілька кроків" if d.length() < 0.06 else ("пів години ходу" if d.length() < 0.15 else "добрий шмат дороги")
	var kind_hint: String = {"placer": "там, де вода складає пісок", "soil": "де земля руда, мов іржа", "quartz": "де біла жила ріже скелю"}[v["kind"]]
	var text: String = "«Від %s іди %s, %s. Шукай %s»." % [lm["name"], dir, far, kind_hint]
	var r: float = 0.07 if chapters[4] else 0.14
	var center: Vector2 = v["pos"] + Vector2.from_angle(rng.randf() * TAU) * r * rng.randf_range(0.0, 0.6)
	old_maps.append({"text": text, "center": center, "radius": r, "vein": v})
	message.emit("Куплено стару карту: " + text)
	changed.emit()
	return true


# ================================================================ події в дорозі

const EVENTS := [
	{"title": "Вовки біля стежки", "text": "%s чує виття. У кущах світяться очі — щонайменше три пари.",
	 "choices": [
		{"text": "Розпалити вогонь і перечекати", "hint": "−4 год, безпечно", "hours": 4.0},
		{"text": "Йти далі швидким кроком", "hint": "−20 сил", "energy": -20.0},
		{"text": "Кинути їм солонину", "hint": "−$10", "money": -10}]},
	{"title": "Злива", "text": "Небо чорніє, і за хвилину стежку заливає водою. %s мокрий до нитки.",
	 "choices": [
		{"text": "Сховатися під скелею", "hint": "−3 год", "hours": 3.0},
		{"text": "Йти крізь дощ", "hint": "−15 сил", "energy": -15.0}]},
	{"title": "Незнайомець біля багаття", "text": "Старий старатель кличе %s до вогню й пропонує обміняти байки на тютюн.",
	 "choices": [
		{"text": "Посидіти й послухати", "hint": "−2 год, відкриє частину мапи", "hours": 2.0, "reveal": true},
		{"text": "Чемно відмовитись", "hint": "нічого не станеться"}]},
	{"title": "Блиск у струмку", "text": "%s помічає щось жовте у воді біля стежки.",
	 "choices": [
		{"text": "Зупинитись і пошукати", "hint": "−2 год, може бути самородок", "hours": 2.0, "nugget": true},
		{"text": "Не відволікатись", "hint": "нічого"}]},
	{"title": "Обвал на стежці", "text": "Попереду зсунулось каміння, і %s бачить: стежки далі нема. Обхід — через густий ліс.",
	 "choices": [
		{"text": "Розбирати завал", "hint": "−25 сил", "energy": -25.0},
		{"text": "Йти в обхід", "hint": "−5 год", "hours": 5.0}]},
]


func _start_event(wi: int) -> void:
	var e: Dictionary = EVENTS[rng.randi_range(0, EVENTS.size() - 1)]
	pending_event = {"worker": wi, "title": e["title"], "text": e["text"] % workers[wi]["name"], "choices": e["choices"]}
	event_started.emit(pending_event)


func resolve_event(ci: int) -> void:
	if pending_event.is_empty():
		return
	var w: Dictionary = workers[pending_event["worker"]]
	var c: Dictionary = pending_event["choices"][ci]
	if c.has("hours"):
		w["total"] += c["hours"]
	if c.has("energy"):
		w["energy"] = maxf(w["energy"] + c["energy"], 0.0)
	if c.has("money"):
		money = maxi(money + int(c["money"]), 0)
	if c.has("reveal"):
		var lm: Dictionary = landmarks[rng.randi_range(0, landmarks.size() - 1)]
		reveal(lm["pos"], 0.2)
		message.emit("Старий розповів про %s." % lm["name"])
	if c.has("nugget"):
		if rng.randf() < 0.5:
			var g: float = snappedf(rng.randf_range(1.0, 4.0), 0.1)
			w["bag"].append(g)
			message.emit("Самородок! У мішок додано %.1f г." % g)
		else:
			message.emit("Лише слюда. Нічого.")
	pending_event = {}
	changed.emit()


# ================================================================ навчання

const TUTORIAL := [
	"Навчання: торкнись Навчальної жили на мапі (золоте коло зліва від табору).",
	"Натисни «Відправити Біллі». Ти менеджер — копає він.",
	"Біллі в дорозі. Зачекай, поки дійде.",
	"Біллі на місці. Накажи «Проба» — дізнаєшся, скільки тут золота.",
	"Проба добра! Накажи «Копати» двічі.",
	"Мішки є. Накажи «Нести в табір».",
	"Руда в таборі. У вкладці «Бригада» натисни в Біллі «Промивати».",
	"Золото є! Продай його у вкладці «Табір».",
	"Навчання пройдено. Купи розділи путівника — на мапі з'являться знаки великих жил. І вмикай «Розпорядок», щоб люди працювали самі.",
]


func tutorial_done() -> bool:
	return tutorial_step >= TUTORIAL.size() - 1


func _check_tutorial() -> void:
	if tutorial_done():
		return
	# Якщо гравець і так усе зрозумів — не морочимо голову.
	if sold_once or day() > 4 or workers.size() > 1:
		tutorial_step = TUTORIAL.size() - 1
		changed.emit()
		return
	var b: Dictionary = workers[0]
	var before: int = tutorial_step
	match tutorial_step:
		1, 2:
			if b["state"] == "travel" and b["site"] == 0:
				tutorial_step = 2
			if b["state"] == "site" and b["site"] == 0:
				tutorial_step = 3
		3:
			if sites[0]["probe"] >= 0:
				tutorial_step = 4
		4:
			if b["bag"].size() >= 2:
				tutorial_step = 5
		5:
			if camp_ore.size() > 0 or gold > 0.0:
				tutorial_step = 6
		6:
			if gold > 0.0:
				tutorial_step = 7
		7:
			if sold_once:
				tutorial_step = 8
	if tutorial_step != before:
		changed.emit()


func tutorial_select(si: int) -> void:
	if tutorial_step == 0 and si == 0:
		tutorial_step = 1
		changed.emit()


func tutorial_text() -> String:
	return TUTORIAL[tutorial_step]
