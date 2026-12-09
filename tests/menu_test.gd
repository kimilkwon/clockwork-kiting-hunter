extends Node
## Drives scripts/menu.gd on its own (no hunt). Seeds Meta.d in memory and writes to a throw-away save file.
##   godot --headless --path . res://tests/menu_test.tscn                      -> PASS/FAIL lines, exit code = failures
##   godot --path . --resolution 390x844 res://tests/menu_test.tscn -- shots=<dir>   -> one PNG per screen

var menu: CanvasLayer
var fails := 0
var started := 0

func _ready() -> void:
	Meta.save_path = "user://menu_test_save.json"
	seed_meta()
	menu = load("res://scripts/menu.gd").new()
	menu.name = "Menu"
	add_child(menu)
	menu.start_requested.connect(func() -> void: started += 1)
	menu.open_menu()
	var dir := ""
	var want := Vector2i.ZERO
	for a in OS.get_cmdline_user_args():
		if a.begins_with("shots="): dir = a.substr(6)
		if a.begins_with("size="): want = Vector2i(int(a.substr(5).get_slice("x", 0)), int(a.substr(5).get_slice("x", 1)))
	if want == Vector2i.ZERO and DisplayServer.get_name() == "headless": want = Vector2i(1280, 720)
	if want != Vector2i.ZERO: get_window().size = want      # the headless display has no real window size
	await frames(4)
	if dir != "": await shots(dir)
	else: await run()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Meta.save_path))
	get_tree().quit(fails)

func seed_meta() -> void:
	var d: Dictionary = Meta._defaults()
	d.gold = 5000
	d.lv = { "dmg": 12, "rate": 3, "hp": 10, "spd": 0, "range": 25, "crit": 199 }
	d.clear = 6
	d.un = 3
	d.cls = 0
	d.day = ""
	d.streak = 2
	d.a = { "first": 1, "k500": 1 }
	d.s = { "hunts": 9, "kills": 812, "elite": 14, "boss": 4, "chests": 5, "combo": 61, "ch": 6, "cls": { "watch": 1 } }
	d.q = [{ "id": "kills200", "p": 120 }, { "id": "combo40", "p": 33 }, { "id": "boss2", "p": 1 }]
	d.eq = { "weapon": { "s": "weapon", "g": 2, "lv": 3 }, "armor": { "s": "armor", "g": 1, "lv": 0 } }
	d.inv = [
		{ "s": "weapon", "g": 0, "lv": 0 }, { "s": "weapon", "g": 0, "lv": 0 },     # 0,1: mergeable pair
		{ "s": "helm", "g": 3, "lv": 2 },                                           # 2: goes on the empty helm slot
		{ "s": "boots", "g": 4, "lv": 21 }, { "s": "boots", "g": 4, "lv": 21 },     # 3,4: max level, never merge
		{ "s": "armor", "g": 0, "lv": 1 },                                          # 5: lower than the worn armor
		{ "s": "weapon", "g": 1, "lv": 0 },                                         # 6: lower than the worn weapon
		{ "s": "armor", "g": 2, "lv": 0 },                                          # 7: better armor
		{ "s": "helm", "g": 1, "lv": 5 },                                           # 8
	]
	Meta.d = d
	Meta.best = 754.0
	Meta.start_ch = 1

func frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func check(what: String, ok: bool) -> void:
	if not ok: fails += 1
	print(("PASS  " if ok else "FAIL  ") + what)

func center(c: Control) -> Vector2:
	return c.get_global_transform() * (c.size / 2.0)

func mouse(pos: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = pos
	e.global_position = pos
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	Input.parse_input_event(e)
	await frames(2)

func move(pos: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = pos
	e.global_position = pos
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(e)
	await frames(2)

func click(node_name: String) -> bool:
	var c: Control = menu.find(node_name)
	if c == null:
		print("      (no node " + node_name + ")")
		return false
	if menu._scroll != null and menu._scroll.is_ancestor_of(c):
		menu._scroll.ensure_control_visible(c)
		await frames(2)
	var p := center(c)
	await mouse(p, true)
	await mouse(p, false)
	return true

func drag(from_name: String, to_name: String) -> void:
	var a := center(menu.find(from_name))
	var b := center(menu.find(to_name))
	await mouse(a, true)
	await move(a + (b - a) * 0.3)
	await move(a + (b - a) * 0.7)
	await move(b)
	drag_ok = []
	for t in menu._tiles:
		if is_instance_valid(t) and t.ok: drag_ok.append(String(t.name))
	drag_ghost = menu.root.has_node("ghost")
	if OS.get_environment("DBG") != "": print("  drag ", from_name, "->", to_name, " a=", a, " b=", b, " ghost=", drag_ghost, " ok=", drag_ok, " drag=", menu._drag != null)
	await mouse(b, false)
	await frames(2)
var drag_ok: Array = []
var drag_ghost := false

func key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	Input.parse_input_event(e)
	await frames(2)
	e = InputEventKey.new()
	e.keycode = code
	e.pressed = false
	Input.parse_input_event(e)
	await frames(2)

func text_of(node_name: String) -> String:
	var c = menu.find(node_name)
	return "" if c == null else raw(c)

func raw(c: Control) -> String:      # wrapped labels keep their unwrapped text in meta "raw"
	return String(c.get_meta("raw", c.text))

func row_text(node_name: String) -> String:
	var c = menu.find(node_name)
	if c == null: return ""
	var s := ""
	for l in c.find_children("*", "Label", true, false): s += raw(l) + "|"
	return s

func tile_of(it: Dictionary) -> String:      # the tile showing exactly this piece (identity, not value)
	for i in menu.gear_list.size():
		if is_same(menu.gear_list[i], it): return "tile_%d" % i
	return "tile_none"

func on_screen() -> bool:      # the panel never leaves the logical screen
	var r := Rect2(menu.panel.position, menu.panel.size)
	if OS.get_environment("DBG") != "": dump(menu.panel, 0)
	return r.position.x >= 0 and r.position.y >= 0 and r.end.x <= menu.L.x and r.end.y <= menu.L.y

# ============================================================================
func run() -> void:
	var d: Dictionary = Meta.d
	print("viewport ", get_viewport().get_visible_rect().size, " scale ", menu.ui_scale, " logical ", menu.L, " wide ", menu.wide)

	# ---- meta tables ----
	check("quests normalised to 3 valid", d.q.size() == 3)
	d.q = [{ "id": "nope", "p": 3 }, { "id": "ch5", "p": 2.0 }, null, { "id": "kills200", "p": 7 }, { "id": "cast6", "p": 1 }, { "id": "boss2", "p": 1 }]
	Meta.norm_quests()
	check("norm_quests drops unknown ids, keeps the first three, int progress", d.q.size() == 3 and d.q[0].id == "ch5" and typeof(d.q[0].p) == TYPE_INT and d.q[2].id == "cast6")
	d.q = [{ "id": "kills200", "p": 1 }]
	Meta.norm_quests()
	var ids := {}
	for q in d.q: ids[q.id] = 1
	check("norm_quests fills up with three different missions", d.q.size() == 3 and ids.size() == 3)
	d.q = [{ "id": "kills200", "p": 120 }, { "id": "combo40", "p": 33 }, { "id": "boss2", "p": 1 }]
	check("train_desc matches the web formulas", Meta.train_desc("dmg", 12) == "공격력 +102%" and Meta.train_desc("rate", 11) == "공격 속도 +40.2%" and Meta.train_desc("hp", 11) == "최대 HP +21" and Meta.train_desc("spd", 1) == "이동 속도 +3%" and Meta.train_desc("range", 25) == "사거리 +41.5%" and Meta.train_desc("crit", 200) == "치명타 확률 +58.5%")
	check("train_name: tier number and step", Meta.train_name("dmg", 12) == "시위 강화 2 Lv.2/10" and Meta.train_name("spd", 0) == "각력 단련 Lv.0/10" and Meta.train_name("crit", 200) == "급소 사격 20 Lv.10/10")
	check("t_cost as the web", Meta.t_cost(0) == 20 and Meta.t_cost(9) == 398 and Meta.t_cost(10) == 400 and Meta.t_cost(199) == 5860)
	check("ach_done judges Meta.d.s", Meta.ach_done("first") and Meta.ach_done("k500") and not Meta.ach_done("k3000") and Meta.ach_done("ch4") and not Meta.ach_done("three") and Meta.ach_done("train20"))
	check("un_name", Meta.un_name("s:1") == "전략 스킬 불기둥" and Meta.un_name("m:claw") == "기계 고철 수집기")

	# ---- main menu ----
	check("menu: panel on screen", on_screen())
	check("menu: rank and gold line", text_of("rank") == "신화의 사수 · 금화 5000")
	check("menu: best time", text_of("best") == "최고 기록 12:34")
	check("menu: unlock line", text_of("unl") == "최고 제6장 · 해금 3/11 · 제5장부터 한 장 넘을 때마다 하나")
	check("menu: daily bonus note shown before the first hunt of the day", text_of("bless") == "오늘의 보너스 · 첫 사냥 금화 2배")
	check("menu: start selector visible when clear >= 1", menu.find("st_next") != null and text_of("st_label") == "제1장부터" and menu.find("gift_note") == null)
	await click("cls_next")
	check("class ▶ -> 대장장이", Meta.cls_index == 1 and d.cls == 1 and text_of("cls_name") == "대장장이" and text_of("cls_sub") == Data.CLASSES[1].sub)
	await click("cls_prev"); await click("cls_prev")
	check("class ◀ wraps to 점등원", Meta.cls_index == 2 and text_of("cls_name") == "점등원")
	check("class change was saved to the test save file", FileAccess.file_exists(Meta.save_path) and int(JSON.parse_string(FileAccess.get_file_as_string(Meta.save_path)).meta.cls) == 2)
	await click("cls_next")
	check("class ▶ wraps to 시계공", Meta.cls_index == 0)
	await click("st_next")
	check("chapter ▶ -> 2, 4 gifts, plain note", Meta.start_ch == 2 and text_of("st_label") == "제2장부터 · 출발 보너스 4개" and text_of("gift_note") == "건너뛴 장만큼 출발 보너스(레벨 업)를 받고 시작합니다")
	await click("st_next")
	check("chapter 3: 8 gifts, 5 picked + 3 automatic", Meta.start_ch == 3 and text_of("st_label") == "제3장부터 · 출발 보너스 8개" and text_of("gift_note") == "출발 보너스는 5개만 직접 고르고, 나머지 3개는 자동으로 정해집니다")
	for i in 8: await click("st_next")
	check("chapter stops at clear + 1 = 7 (21 gifts)", Meta.start_ch == 7 and text_of("st_label") == "제7장부터 · 출발 보너스 21개")
	for i in 9: await click("st_prev")
	check("chapter stops at 1", Meta.start_ch == 1)
	await click("st_next")
	await click("btn_start")
	check("사냥 시작 emits start_requested (start_ch 2)", started == 1 and Meta.start_ch == 2)
	await key(KEY_ENTER)
	check("Enter starts a hunt from the menu", started == 2)
	d.clear = 0; Meta.start_ch = 5; menu.open_menu(); await frames(2)
	check("no start selector before the first clear; start_ch clamped to 1", menu.find("st_next") == null and Meta.start_ch == 1 and text_of("unl") == "해금 3/11 · 제5장부터 한 장 넘을 때마다 하나")
	d.clear = 6; d.day = Meta.day_key(0); menu.open_menu(); await frames(2)
	check("daily note hidden once today's bonus is taken", menu.find("bless") == null)
	d.day = ""

	# ---- training ----
	await click("btn_train")
	check("육성 opens training", menu.screen == "train" and on_screen())
	check("training: gold shown", text_of("gold") == "5000")
	var c0: int = Meta.t_cost(12)
	await click("buy_dmg")
	check("buy 시위 강화: level 12 -> 13, gold -%d" % c0, Meta.tl("dmg") == 13 and d.gold == 5000 - c0 and text_of("gold") == str(5000 - c0))
	check("buy button shows the next cost", text_of("buy_dmg") == "금화 " + str(Meta.t_cost(13)))
	d.gold = 10; menu.go("train"); await frames(2)
	var g0: int = d.gold
	check("buy disabled when gold is short", menu.find("buy_spd").disabled)
	await click("buy_spd")
	menu.buy("spd")
	check("cannot buy without gold", Meta.tl("spd") == 0 and d.gold == g0)
	d.gold = 100000; menu.go("train"); await frames(2)
	await click("buy_crit")
	check("buy the last level: 199 -> 200", Meta.tl("crit") == 200 and d.gold == 100000 - Meta.t_cost(199))
	check("max level: button says 최대 and is disabled", text_of("buy_crit") == "최대" and menu.find("buy_crit").disabled)
	g0 = d.gold
	await click("buy_crit"); menu.buy("crit")
	check("cannot buy past T_MAX", Meta.tl("crit") == 200 and d.gold == g0)
	await key(KEY_ESCAPE)
	check("Escape goes back to the menu", menu.screen == "menu")
	menu.open_training(); await frames(2)
	check("open_training() shows the training screen", menu.visible and menu.screen == "train")
	await click("btn_back")
	check("돌아가기 goes back", menu.screen == "menu")

	# ---- gear ----
	d.gold = 1000
	await click("btn_gear")
	check("장비 opens gear", menu.screen == "gear" and on_screen())
	check("gear: 2 worn + 9 bag tiles, 2 empty slots", menu.gear_list.size() == 11 and menu.find("slot_helm") != null and menu.find("slot_boots") != null and menu.find("slot_weapon") == null)
	check("gear: lower-grade line counts 4 (bronze armor, silver weapon, two bronze weapons)", Meta.low_gear().size() == 4 and text_of("btn_low") == "모두 판매 +%d" % Meta.low_gear_sum())
	# tap = select (tiles 0,1 are worn weapon/armor; bag starts at tile_2)
	await click("tile_9")
	check("tap selects the better armor", menu.gear_sel != null and is_same(menu.gear_sel, d.inv[7]) and row_text("gear_sel").begins_with("골드 갑옷|피해 막기 +13%|"))
	var worn_armor: Dictionary = d.eq.armor
	await click("btn_on")
	check("장착: swaps with the worn armor", is_same(d.eq.armor, menu.gear_sel) and d.eq.armor.g == 2 and Meta.inv_find(worn_armor) >= 0 and d.inv.size() == 9)
	check("worn piece offers 해제 and no 판매", menu.find("btn_off") != null and menu.find("btn_sell") == null)
	await click("btn_off")
	check("해제: back to the bag", not d.eq.has("armor") and d.inv.size() == 10)
	await click("btn_on")
	check("장착 on an empty slot", d.eq.has("armor") and d.eq.armor.g == 2 and d.inv.size() == 9)
	# sell one piece: helm g1 +5
	var helm: Dictionary = {}
	for it in d.inv:
		if it.s == "helm" and it.g == 1: helm = it
	await click(tile_of(helm))
	check("tap selects the silver helm +5", is_same(menu.gear_sel, helm) and text_of("btn_sell") == "판매 +60")
	g0 = d.gold
	await click("btn_sell")
	check("판매: gold +60, piece gone, message", d.gold == g0 + 60 and Meta.inv_find(helm) < 0 and menu.gear_sel == null and row_text("gear_msg") == "실버 투구 +5 판매 · 금화 +60|")
	# drag-merge the two bronze weapons
	var a: Dictionary = d.inv[0]; var b: Dictionary = d.inv[1]
	check("seed: bag 0 and 1 can merge", Meta.can_merge(a, b) and a.s == "weapon" and a.g == 0)
	var n0: int = d.inv.size()
	await drag(tile_of(a), tile_of(b))
	check("while dragging: ghost shown, only the twin is highlighted", drag_ghost and drag_ok.size() == 1)
	check("drag-merge: one piece left at +1, selected, message", d.inv.size() == n0 - 1 and Meta.inv_find(a) < 0 and b.lv == 1 and is_same(menu.gear_sel, b) and row_text("gear_msg") == "합쳐졌습니다 · 브론즈 무기 +1|")
	check("ghost removed after the drop", not menu.root.has_node("ghost") or menu.root.get_node("ghost").is_queued_for_deletion())
	# drag onto a piece that does not match
	var boots1: Dictionary = {}; var boots2: Dictionary = {}
	for it in d.inv:
		if it.s == "boots":
			if boots1.is_empty(): boots1 = it
			else: boots2 = it
	n0 = d.inv.size()
	await drag(tile_of(boots1), tile_of(boots2))
	check("max-level pieces do not merge (+21)", d.inv.size() == n0 and boots1.lv == 21 and boots2.lv == 21 and drag_ok.size() == 0 and row_text("gear_msg") == "부위 · 등급 · 레벨이 모두 같아야 합쳐집니다|")
	await drag(tile_of(b), tile_of(boots1))
	check("different slot does not merge", d.inv.size() == n0 and b.lv == 1 and row_text("gear_msg") == "부위 · 등급 · 레벨이 모두 같아야 합쳐집니다|")
	# drag onto its empty slot
	var helm3: Dictionary = {}
	for it in d.inv:
		if it.s == "helm": helm3 = it
	await drag(tile_of(helm3), "slot_boots")
	check("drag onto another slot's empty square does nothing", not d.eq.has("boots") and not d.eq.has("helm") and Meta.inv_find(helm3) >= 0)
	await drag(tile_of(helm3), "slot_helm")
	check("drag onto its empty slot wears it", d.eq.has("helm") and is_same(d.eq.helm, helm3) and Meta.inv_find(helm3) < 0 and is_same(menu.gear_sel, helm3))
	# a tiny movement is still a tap
	var p := center(menu.find(tile_of(boots1)))
	await mouse(p, true); await move(p + Vector2(2, 1)); await mouse(p + Vector2(2, 1), false); await frames(2)
	check("a 2px wobble is a tap (select), not a drag", is_same(menu.gear_sel, boots1))
	# sell lower grades: two presses
	var low: Array = Meta.low_gear()
	var sum: int = Meta.low_gear_sum()
	n0 = d.inv.size(); g0 = d.gold
	check("lower-grade pieces before selling: %d worth %d" % [low.size(), sum], low.size() == 4 and sum == 40 and row_text("gear_sel") != "")
	await click("btn_low")
	check("first press only asks", d.inv.size() == n0 and d.gold == g0 and menu.gear_ask and text_of("btn_low") == "한 번 더 누르면 판매")
	await click("btn_low")
	check("second press sells them all", d.inv.size() == n0 - low.size() and d.gold == g0 + sum and not menu.gear_ask and Meta.low_gear().is_empty() and row_text("gear_msg") == "낮은 등급 %d개 판매 · 금화 +%d|" % [low.size(), sum] and menu.find("btn_low") == null)
	# 해제 with a full bag
	while d.inv.size() < Data.BAG: d.inv.append({ "s": "boots", "g": 4, "lv": 0 })
	menu.gear_sel = d.eq.helm; menu._build(); await frames(2)
	await click("btn_off")
	check("해제 with a full bag is refused", d.eq.has("helm") and d.inv.size() == Data.BAG and row_text("gear_msg") == "가방이 가득 찼습니다|")
	check("gear: still on screen with a full bag", on_screen())
	await key(KEY_ESCAPE)
	check("Escape leaves gear", menu.screen == "menu")

	# ---- quests ----
	await click("btn_quest")
	check("임무 opens quests", menu.screen == "quest" and on_screen())
	check("daily row before today's hunt", row_text("daily") == "오늘 첫 사냥은 금화 2배 (연속 출석마다 +10%, 최대 2.5배)|")
	check("mission rows: name, progress, reward", row_text("quest_0") == "적 200 처치|120/200 · +40|" and row_text("quest_1") == "한 사냥에서 40 콤보|33/40 · +50|" and row_text("quest_2") == "보스 2 처치|1/2 · +60|")
	check("mission bar is 60% of 68px", menu.find("quest_0").find_child("fill", true, false).size.x == 41)
	check("achievements: done and open", row_text("ach_first") == "첫 걸음 · 첫 사냥을 마치다|완료|" and row_text("ach_ch8") == "다시 걷는 길 · 제8장을 넘다|+200|")
	d.day = Meta.day_key(0); menu.go("quest"); await frames(2)
	check("daily row after today's hunt", row_text("daily") == "오늘의 보너스를 받았습니다 · 연속 2일|")
	d.day = ""
	await click("btn_back")

	# ---- lore ----
	await click("btn_lore")
	check("도감 opens the field guide with 36 entries", menu.screen == "lore" and on_screen() and menu._scroll_body.get_child(0).get_child_count() == 36)
	var locked := 0
	for l in menu.panel.find_children("*", "Label", true, false):
		if raw(l) == "???": locked += 1
	check("field guide: 8 entries still locked at un=3 (11 unlocks, 3 open)", locked == 8)
	await key(KEY_ESCAPE)
	menu.close_menu()
	check("close_menu hides everything", not menu.visible)
	print("RESULT: %d failed" % fails)

# ============================================================================
func shot(dir: String, name: String) -> void:
	await frames(3)
	await RenderingServer.frame_post_draw
	var vp := get_viewport().get_visible_rect().size
	var path := "%s/%s_%dx%d.png" % [dir, name, int(vp.x), int(vp.y)]
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)

func shots(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var d: Dictionary = Meta.d
	await shot(dir, "1_menu")
	Meta.cls_index = 1; Meta.start_ch = 7; menu.open_menu()
	await shot(dir, "2_menu_class1_ch7")
	Meta.cls_index = 2; d.clear = 0; d.un = 0; Meta.best = 0; d.lv = {}; menu.open_menu()
	await shot(dir, "3_menu_fresh")
	seed_meta(); d = Meta.d
	menu.open_training()
	await shot(dir, "4_train")
	menu._scroll.scroll_vertical = 100000
	await shot(dir, "4b_train_end")
	menu.go("gear")
	await shot(dir, "5_gear")
	menu.gear_sel = d.inv[7]; menu.gear_msg = "합쳐졌습니다 · 브론즈 무기 +1"; menu.gear_ask = true; menu._build()
	await shot(dir, "6_gear_selected")
	menu.gear_ask = false; menu.gear_msg = ""; menu._build(); await frames(2)
	var a := center(menu.find("tile_2")); var b := center(menu.find("tile_3"))
	await mouse(a, true); await move(a + (b - a) * 0.5); await move(b + Vector2(18, 14) * menu.ui_scale)
	await shot(dir, "7_gear_drag")
	await mouse(b, false)
	while d.inv.size() < Data.BAG: d.inv.append(Meta.roll_item(true))
	menu.gear_sel = d.eq.weapon; menu._build()
	await shot(dir, "8_gear_full")
	menu.go("quest")
	await shot(dir, "9_quest")
	menu.go("lore")
	await shot(dir, "10_lore")
	menu._scroll.scroll_vertical = 1150
	await shot(dir, "11_lore_mid")

func dump(n: Node, depth: int) -> void:
	if depth > 6: return
	if n is Control: print("  ".repeat(depth), n.get_class(), " ", n.name, " min=", n.get_combined_minimum_size(), " size=", n.size)
	for c in n.get_children(): dump(c, depth + 1)
