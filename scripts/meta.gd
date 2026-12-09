extends Node
## Autoload "Meta": everything kept between hunts (web: the META object + `best`, saved in localStorage).
## `d` mirrors the web META object key for key, so web code `META.gold` ports to `Meta.d.gold`.
## Helpers keep the web names in snake_case (te -> te, tl -> tl, eqVal -> eq_val, isOpen -> is_open, saveMeta -> save ...).

const SAVE := "user://save.json"
const T_TIERS := 20
const T_MAX := 200
const TW := { "dmg": .1, "rate": .05, "hp": .5, "spd": .02, "range": .025, "crit": .05 }
const TRAIN_KEYS := ["dmg", "rate", "hp", "spd", "range", "crit"]
const RANKS := [[0, "견습 사수"], [5, "숙련 사수"], [15, "정예 사수"], [30, "명사수"], [45, "전설의 사수"], [120, "신화의 사수"], [300, "변방의 수호자"], [600, "불멸의 사수"]]
const PICKS := 5

var d := {}
var best := 0.0          ## longest hunt in seconds (web: best)
var start_ch := 1        ## chapter the next hunt starts in (web: startCh)
var save_path := SAVE    ## file used by load_save() / save(); tests point it elsewhere

func _ready() -> void:
	load_save()

func _defaults() -> Dictionary:
	return { "gold": 0, "lv": {}, "clear": 0, "un": 0, "cls": 0, "q": [], "a": {}, "day": "", "streak": 0, "inv": [], "eq": {}, "eg": 0,
		"s": { "hunts": 0, "kills": 0, "elite": 0, "boss": 0, "chests": 0, "combo": 0, "ch": 0, "cls": {} } }

func load_save() -> void:
	d = _defaults()
	if FileAccess.file_exists(save_path):
		var j = JSON.parse_string(FileAccess.get_file_as_string(save_path))
		if j is Dictionary:
			best = float(j.get("best", 0))
			var m = j.get("meta", {})
			if m is Dictionary:
				for k in m:
					if k == "s" and m[k] is Dictionary:
						for k2 in m[k]: d.s[k2] = m[k][k2]
					elif d.has(k) and typeof(m[k]) == typeof(d[k]) or (d.has(k) and m[k] is float):
						d[k] = m[k]
	# JSON numbers come back as floats: normalise the ones used as ints
	for k in ["gold", "clear", "un", "cls", "streak", "eg"]: d[k] = int(d[k])
	for k in d.lv: d.lv[k] = int(d.lv[k])
	var inv := []
	for it in d.inv:
		if it is Dictionary and Data.SLOTS.has(it.get("s", "")):
			inv.append({ "s": it.s, "g": clampi(int(it.g), 0, 4), "lv": int(it.lv) })
	d.inv = inv
	for k in d.eq.keys():
		var it = d.eq[k]
		if it is Dictionary and Data.SLOTS.has(k): d.eq[k] = { "s": k, "g": clampi(int(it.g), 0, 4), "lv": int(it.lv) }
		else: d.eq.erase(k)
	norm_quests()

func save() -> void:
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify({ "best": best, "meta": d }))

var cls_index: int:
	get: return int(d.cls)
	set(v): d.cls = posmod(v, Data.CLASSES.size())

func cls() -> Dictionary: return Data.CLASSES[cls_index]

# ---- training ----
func tl(k: String) -> int: return clampi(int(d.lv.get(k, 0)), 0, T_MAX)
func te(k: String, l: int = -1) -> float:               ## effective training steps
	if l < 0: l = tl(k)
	return min(l, 10) + max(0, l - 10) * TW[k]
func t_tier(l: int) -> int: return min(T_TIERS - 1, l / 10)
func t_step(l: int) -> int: return l - t_tier(l) * 10
func t_cost(l: int) -> int:
	var x := l - 10
	return 20 + l * 15 + l * l * 3 if l < 10 else int(round((400 + x * 10 + x * x * .1) / 5.0)) * 5
func train_total() -> int:
	var t := 0
	for k in TRAIN_KEYS: t += tl(k)
	return t
func rank_idx() -> int:
	var t := train_total(); var i := 0
	for k in RANKS.size():
		if t >= RANKS[k][0]: i = k
	return i
func rank_name() -> String: return RANKS[rank_idx()][1]
func bow_tier() -> int: return 0 if rank_idx() < 2 else (1 if rank_idx() < 4 else 2)

# ---- gear ----
func eq_val(k: String) -> float: return Data.item_val(d.eq[k]) if d.eq.has(k) else 0.0
func roll_item(boss: bool) -> Dictionary:               ## web dropItem(): the roll only
	var ks: Array = Data.SLOTS.keys(); var r := randf()
	var w: Array = [.3, .6, .83, .95] if boss else [.5, .8, .93, .985]
	var g := 0 if r < w[0] else 1 if r < w[1] else 2 if r < w[2] else 3 if r < w[3] else 4
	return { "s": ks[randi() % ks.size()], "g": g, "lv": 0 }
func bag_full() -> bool: return d.inv.size() >= Data.BAG

# ---- unlocks / start ----
func is_open(id: String) -> bool:
	var i := Data.UNLOCK.find(id)
	return i < 0 or i < int(d.un)
func sk_open(k: String) -> bool:
	var i: int = cls().sk.find(k)
	return i == 0 or (i > 0 and is_open("s:%d" % i))
func start_gifts(c: int) -> int: return 4 * c if c <= 3 else 12 + 3 * (c - 3)
func day_key(off: int = 0) -> String:
	var t := Time.get_date_dict_from_unix_time(int(Time.get_unix_time_from_system()) + Time.get_time_zone_from_system().bias * 60 + off * 86400)
	return "%d-%d-%d" % [t.year, t.month, t.day]
static func fmt(t: float) -> String: return "%02d:%02d" % [int(t) / 60, int(t) % 60]

# =====================================================================================
# Menu-side tables and helpers (web: TRAIN, QDEF, ACH, UNAME and the gear functions).
# =====================================================================================

## Training stats in menu order. The effect text is train_desc(k, l) (web: TRAIN[].d(l)).
const TRAIN := [
	{ "k": "dmg", "ic": "dmg", "n": "시위 강화" },
	{ "k": "rate", "ic": "rate", "n": "장전 훈련" },
	{ "k": "hp", "ic": "hp", "n": "체력 단련" },
	{ "k": "spd", "ic": "spd", "n": "각력 단련" },
	{ "k": "range", "ic": "range", "n": "조준경" },
	{ "k": "crit", "ic": "crit", "n": "급소 사격" },
]

## web r1(): one decimal, printed the way JS prints a number (10 -> "10", 10.5 -> "10.5")
static func r1(v: float) -> String:
	var x: float = round(v * 10.0) / 10.0
	return str(int(x)) if is_equal_approx(x, round(x)) else "%.1f" % x

func train_desc(k: String, l: int) -> String:           ## web TRAIN[].d(l)
	match k:
		"dmg": return "공격력 +%s%%" % r1(te("dmg", l) * 10)
		"rate": return "공격 속도 +%s%%" % r1(te("rate", l) * 4)
		"hp": return "최대 HP +%d" % int(round(te("hp", l) * 2))
		"spd": return "이동 속도 +%s%%" % r1(te("spd", l) * 3)
		"range": return "사거리 +%s%%" % r1(te("range", l) * 4)
		"crit": return "치명타 확률 +%s%%" % r1(te("crit", l) * 3)
	return ""

func train_name(k: String, l: int = -1) -> String:      ## "시위 강화 2 Lv.3/10"
	if l < 0: l = tl(k)
	var n := ""
	for t in TRAIN:
		if t.k == k: n = t.n
	var tier := t_tier(l)
	return n + ((" " + str(tier + 1)) if tier > 0 else "") + " Lv.%d/10" % t_step(l)

func train_buy(k: String) -> bool:                      ## web: the buy button of renderTrain(); saves
	var l := tl(k); var c := t_cost(l)
	if int(d.gold) < c or l >= T_MAX: return false
	d.gold = int(d.gold) - c
	d.lv[k] = l + 1
	save()
	return true

# ---- missions: three at a time, progress carries over hunts (max: must be reached within one hunt) ----
const QDEF := {
	"kills200": { "n": "적 200 처치", "s": "kills", "g": 200, "r": 40 }, "kills500": { "n": "적 500 처치", "s": "kills", "g": 500, "r": 90 },
	"elite20": { "n": "정예 20 처치", "s": "elite", "g": 20, "r": 50 }, "boss2": { "n": "보스 2 처치", "s": "boss", "g": 2, "r": 60 },
	"chest3": { "n": "보물 상자 3개 열기", "s": "chests", "g": 3, "r": 50 }, "gems150": { "n": "빛 조각 150개 줍기", "s": "gems", "g": 150, "r": 40 },
	"cast6": { "n": "전략 스킬 6번 사용", "s": "casts", "g": 6, "r": 40 },
	"combo40": { "n": "한 사냥에서 40 콤보", "s": "combo", "g": 40, "r": 50, "max": true }, "combo80": { "n": "한 사냥에서 80 콤보", "s": "combo", "g": 80, "r": 100, "max": true },
	"ch3": { "n": "한 사냥에서 제3장 넘기", "s": "ch", "g": 3, "r": 60, "max": true }, "ch5": { "n": "한 사냥에서 제5장 넘기", "s": "ch", "g": 5, "r": 120, "max": true },
}

func new_quest() -> Dictionary:                         ## a mission not already in d.q
	var free: Array = []
	for id in QDEF:
		var used := false
		for q in d.q:
			if q is Dictionary and q.get("id", "") == id: used = true
		if not used: free.append(id)
	return { "id": free[randi() % free.size()], "p": 0 }

func norm_quests() -> void:                             ## web: keep the first 3 valid missions, fill up to 3
	var q: Array = []
	for x in d.q:
		if x is Dictionary and QDEF.has(x.get("id", "")) and q.size() < 3:
			q.append({ "id": x.id, "p": int(x.get("p", 0)) })
	d.q = q
	while d.q.size() < 3: d.q.append(new_quest())

# ---- achievements: once each, judged on everything done so far (d.s) ----
const ACH := [
	{ "id": "first", "n": "첫 걸음 · 첫 사냥을 마치다", "r": 20 },
	{ "id": "k500", "n": "톱니 사냥꾼 · 기계 500 처치", "r": 50 },
	{ "id": "k3000", "n": "길을 지키는 자 · 적 3000 처치", "r": 150 },
	{ "id": "boss10", "n": "태엽을 멈춘 자 · 보스 10 처치", "r": 100 },
	{ "id": "chest15", "n": "보물을 찾는 이 · 상자 15개", "r": 80 },
	{ "id": "combo100", "n": "끊이지 않는 화살 · 100 콤보", "r": 120 },
	{ "id": "ch4", "n": "새벽을 본 자 · 제4장을 넘다", "r": 80 },
	{ "id": "ch8", "n": "다시 걷는 길 · 제8장을 넘다", "r": 200 },
	{ "id": "three", "n": "만능 사냥꾼 · 세 직업으로 모두 사냥", "r": 100 },
	{ "id": "train20", "n": "단련된 몸 · 훈련 합계 20단계", "r": 100 },
]

## web ACH[].t(META.s): is the condition of this achievement met right now?
func ach_done(id: String) -> bool:
	var s: Dictionary = d.s
	match id:
		"first": return int(s.get("hunts", 0)) >= 1
		"k500": return int(s.get("kills", 0)) >= 500
		"k3000": return int(s.get("kills", 0)) >= 3000
		"boss10": return int(s.get("boss", 0)) >= 10
		"chest15": return int(s.get("chests", 0)) >= 15
		"combo100": return int(s.get("combo", 0)) >= 100
		"ch4": return int(s.get("ch", 0)) >= 4
		"ch8": return int(s.get("ch", 0)) >= 8
		"three":
			var c = s.get("cls", {})
			for cl in Data.CLASSES:
				if not (c is Dictionary and c.get(cl.k, 0)): return false
			return true
		"train20": return train_total() >= 20
	return false

## web META.a[id]: has its reward already been paid out?
func ach_got(id: String) -> bool:
	return d.a.has(id) and bool(d.a[id])
func ach_count() -> int:
	var n := 0
	for a in ACH:
		if ach_got(a.id): n += 1
	return n

# ---- unlock names ----
const UNAME := { "m:snip": "기계 가위 인형", "m:claw": "기계 고철 수집기", "m:hammer": "기계 망치 인형", "m:screw": "기계 나사 떼", "m:knight": "기계 황동 기사", "m:mine": "기계 태엽 지뢰" }
func un_name(id: String) -> String:
	if id.begins_with("s"): return "전략 스킬 " + Data.STRAT[cls().sk[int(id.substr(2))]].n
	return UNAME.get(id, "")

# ---- start chapter ----
func clamp_start_ch() -> int:                           ## web showStart(): 1 .. clear + 1
	start_ch = clampi(start_ch, 1, int(d.clear) + 1)
	return start_ch

# ---- gear (items are compared by identity, like the web's object references) ----
func is_worn(it: Dictionary) -> bool:
	return d.eq.has(it.s) and is_same(d.eq[it.s], it)
func inv_find(it: Dictionary) -> int:
	for i in d.inv.size():
		if is_same(d.inv[i], it): return i
	return -1
func can_merge(a, b) -> bool:
	return a is Dictionary and b is Dictionary and not is_same(a, b) and a.s == b.s and int(a.g) == int(b.g) and int(a.lv) == int(b.lv) and int(a.lv) < Data.EMAX
func gear_out(it: Dictionary) -> void:                  ## take a piece out of wherever it is
	if is_worn(it): d.eq.erase(it.s)
	else:
		var i := inv_find(it)
		if i >= 0: d.inv.remove_at(i)
func low_gear() -> Array:                               ## bag pieces of a lower grade than the piece worn in the same slot
	var r: Array = []
	for it in d.inv:
		if d.eq.has(it.s) and int(it.g) < int(d.eq[it.s].g): r.append(it)
	return r
func low_gear_sum() -> int:
	var s := 0
	for it in low_gear(): s += Data.item_sell(it)
	return s
func gear_wear(it: Dictionary) -> void:                 ## web gearAct('on'): swap with what is worn
	gear_out(it)
	if d.eq.has(it.s): d.inv.append(d.eq[it.s])
	d.eq[it.s] = it
func gear_take_off(it: Dictionary) -> bool:             ## web gearAct('off'): false when the bag is full
	if bag_full(): return false
	gear_out(it); d.inv.append(it)
	return true
func gear_sell(it: Dictionary) -> int:                  ## web gearAct('sell'): returns the gold paid
	var g := Data.item_sell(it)
	gear_out(it); d.gold = int(d.gold) + g
	return g
func gear_sell_low() -> Array:                          ## web gearAct('low') second press: [count, gold]
	var low := low_gear(); var sum := low_gear_sum()
	for it in low: gear_out(it)
	d.gold = int(d.gold) + sum
	return [low.size(), sum]
func gear_merge(a: Dictionary, b: Dictionary) -> bool:  ## a is used up, b gains a level
	if not can_merge(a, b): return false
	gear_out(a); b.lv = int(b.lv) + 1
	return true
