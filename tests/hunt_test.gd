extends Node
## Runs the hunt on its own (no menu). Arguments after `--`, all optional, as key=value:
##   size=WxH (headless only, default 1280x720)  cap=real seconds per hunt
##   cls=0..2  ch=1..  steps=N (fixed 1/60 s steps per frame, 0 = real time)  until=game seconds  real=wall seconds
##   god=1 (never dies)  die=game seconds (drop dead then)  unlock=1 (all machines and skills)  skills=1 (cast skills, cycle all six)
##   runs=N (play N hunts, print ABRES [[seconds, kills, level] ...])  again=1 (restart once after the first death)
##   gifts=1 (roll, hop, blade, orbit from the start)  auto=0  shots=<dir> (save screenshots there)  tag=<name>
##   showcase=1 (with shots=: force the level-up overlay through fixed sets of cards, one of every kind, and save each)
## Prints one line starting with HUNT_TEST when it ends. Set XDG_DATA_HOME so the save file of the real game is left alone.

var game: Node2D
var a := {}
var seen := {}
var bosses := {}
var shot_done := {}
var frames := 0
var t_start := 0
var closed := ""
var skill_i := 0
var skill_t := 0.0
var busy := false
var saved := {}
var results: Array = []

func arg(k: String, def: String = "") -> String: return a.get(k, def)

func _ready() -> void:
	for s in OS.get_cmdline_user_args():
		var kv: PackedStringArray = s.split("=")
		if kv.size() == 2: a[kv[0]] = kv[1]
	if DisplayServer.get_name() == "headless":                 # the headless window is 64x64: give the hunt a real screen size
		var wh: PackedStringArray = arg("size", "1280x720").split("x")
		get_window().size = Vector2i(int(wh[0]), int(wh[1]))
	Meta.cls_index = int(arg("cls", "0"))
	Meta.start_ch = int(arg("ch", "1"))
	Meta.d.clear = maxi(int(Meta.d.clear), Meta.start_ch - 1)
	if arg("unlock") == "1": Meta.d.un = 99
	game = load("res://scripts/game.gd").new()
	add_child(game)
	game.hunt_closed.connect(func(tr: bool) -> void: closed = "training" if tr else "menu")
	game.test_steps = int(arg("steps", "0"))
	game.auto = arg("auto", "1") == "1"
	game.start_hunt()
	if arg("gifts") == "1":
		for c in [game.RARE_ROLL, game.PASSIVE_HOP, game.PASSIVE_BLADE, game.PASSIVE_ORBIT]: game._apply(c)
	t_start = Time.get_ticks_msec()
	if arg("ui") == "1": _ui_test()
	if arg("showcase") == "1": _showcase()

# ---- showcase=1: the level-up cards, one of every kind, in fixed sets (art review) ----
func _snap(name_: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var sz := get_viewport().get_visible_rect().size
	var p := "%s/%s_%dx%d_%s.png" % [arg("shots", "."), arg("tag", "show"), int(sz.x), int(sz.y), name_]
	img.save_png(p)
	print("SHOT ", p)

func _hold(ms: int) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < ms:
		game.pickT = 4.2
		await get_tree().process_frame

func _show_cards(cards: Array, title: String, note: String = "") -> void:
	var g := game
	g.state = "levelup"
	g.choices = cards
	g.lvl_title = title
	g.lvl_note = note
	g.pickT = 4.2
	g.hud.open_overlay("lvl")

func _hover(p: Vector2) -> void:
	var mo := InputEventMouseMotion.new()
	mo.position = p; mo.global_position = p
	Input.parse_input_event(mo)

func _showcase() -> void:
	set_process(false)
	var g := game
	g.test_steps = 0
	g.auto = true
	for i in 40: await get_tree().process_frame
	var lv := "레벨 업! 능력을 고르세요"
	var st: Dictionary = g.stratCard(g.CLS.sk[1])
	_show_cards([g.UPG[0], g.RARE_ROLL, g.PASSIVE_ORBIT, st], lv)
	await _hold(int(arg("mid", "130")))
	await _snap("kinds_enter")
	await _hold(1500)
	await _snap("kinds")
	_hover(_mid(g.hud.ov_btns[1]))
	await _hold(400)
	await _snap("kinds_hover")
	_hover(Vector2(2, 2))
	_show_cards([g.UPG[0], g.UPG[1], g.UPG[5]], lv)
	await _hold(1500)
	await _snap("common3")
	_hover(_mid(g.hud.ov_btns[0]))
	await _hold(400)
	await _snap("common3_hover")
	_hover(Vector2(2, 2))
	_show_cards([g.UPG[3], g.PASSIVE_BLADE, g.stratCard(g.CLS.sk[0])], lv)
	await _hold(1500)
	await _snap("long3")
	_show_cards([g.UPG[2], g.UPG[6], g.UPG[7]], "출발 보너스 · 직접 고르기 2/5", "출발 보너스는 5개만 직접 고르고, 나머지 3개는 자동으로 정해집니다")
	await _hold(1500)
	await _snap("bonus")
	_show_cards([g.UPG[4], g.UPG[1], g.UPG[3], g.RARE_HP], "보물 상자의 보상을 고르세요")
	await _hold(1500)
	await _snap("chest")
	g.auto = false
	_show_cards([g.stratUp({ "k": g.CLS.sk[3], "lv": 1, "max": 20.0 }), g.PASSIVE_HOPUP, g.RARE_ROLLUP], lv)
	await _hold(1500)
	await _snap("special3")
	g.pick(1)                                                    # the chosen card lingers over the hunt for a blink
	for i in 3: await get_tree().process_frame
	await _snap("picked")
	await _hold(500)
	g.togglePause()
	await _hold(200)
	await _snap("pause")
	g.togglePause()
	g.h.hp = 0
	await _hold(400)
	await _snap("over")
	get_tree().quit()

# ---- ui=1: drive the hunt with synthetic mouse and key events and check what happens ----
func _click(p: Vector2) -> void:
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT; ev.pressed = down; ev.position = p; ev.global_position = p
		Input.parse_input_event(ev)
		await get_tree().process_frame
		await get_tree().process_frame

func _key(k: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = k; ev.physical_keycode = k; ev.pressed = down
		Input.parse_input_event(ev)
		await get_tree().process_frame
		await get_tree().process_frame

func _mid(c: Control) -> Vector2:
	return (c.position + c.size / 2) * game.hud.U

func _check(name_: String, ok: bool) -> void:
	print("UI %s %s" % ["PASS" if ok else "FAIL", name_])

func _ui_test() -> void:
	set_process(false)
	var g := game
	var hud = g.hud
	for i in 10: await get_tree().process_frame
	await _click(_mid(hud.b_pause)); _check("pause button", g.state == "pause")
	await _click(_mid(hud.ov_btns[0])); _check("resume button", g.state == "play")
	await _key(KEY_ESCAPE); _check("escape pauses", g.state == "pause")
	await _key(KEY_P); _check("p resumes", g.state == "play")
	await _click(_mid(hud.b_auto)); _check("auto button off", g.auto == false)
	await _key(KEY_SPACE); _check("space auto on", g.auto == true)
	await _key(KEY_SPACE)
	await _click(_mid(hud.b_mute)); _check("mute", g.sfx.muted == true)
	await _click(_mid(hud.b_mute))
	# virtual stick: press on free ground, drag right
	var x0: float = g.h.x
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT; ev.pressed = true; ev.position = Vector2(200, 400); ev.global_position = ev.position
	Input.parse_input_event(ev)
	await get_tree().process_frame
	var mo := InputEventMouseMotion.new()
	mo.position = Vector2(260, 400); mo.global_position = mo.position
	Input.parse_input_event(mo)
	for i in 30: await get_tree().process_frame
	_check("stick moves the hunter right (%.1f px)" % (g.h.x - x0), g.joy != null and g.h.x - x0 > 5)
	ev = InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT; ev.pressed = false; ev.position = Vector2(260, 400)
	Input.parse_input_event(ev)
	await get_tree().process_frame
	await get_tree().process_frame
	_check("stick released", g.joy == null)
	# touch on a second finger still reaches a button
	var tev := InputEventScreenTouch.new()
	tev.index = 1; tev.pressed = true; tev.position = _mid(hud.b_auto)
	Input.parse_input_event(tev)
	await get_tree().process_frame
	await get_tree().process_frame
	_check("touch on auto button", g.auto == true)
	# keyboard movement + roll + skill
	g._apply(g.RARE_ROLL)
	g._apply(g.stratCard(g.CLS.sk[0]))
	g.auto = false
	Input.action_release("ui_left")
	var kd := InputEventKey.new()
	kd.keycode = KEY_A; kd.physical_keycode = KEY_A; kd.pressed = true
	Input.parse_input_event(kd)
	x0 = g.h.x
	for i in 20: await get_tree().process_frame
	_check("A walks left (%.1f px)" % (g.h.x - x0), g.h.x - x0 < -3)
	await _key(KEY_SHIFT)
	_check("shift rolls", g.h.rollT > 0 or g.h.rollCd > 0)
	var casts: int = g.rs.casts
	await _key(KEY_Q)
	await get_tree().process_frame
	_check("Q casts", int(g.rs.casts) == casts + 1)
	await _click(_mid(hud.b_st[0])); _check("skill button on cooldown does nothing", int(g.rs.casts) == casts + 1)
	kd = InputEventKey.new()
	kd.keycode = KEY_A; kd.physical_keycode = KEY_A; kd.pressed = false
	Input.parse_input_event(kd)
	# level-up cards
	g.h.xp = g.h.need
	for i in 6: await get_tree().process_frame
	_check("level-up opens", g.state == "levelup" and hud.ov_btns.size() >= 3)
	var lv: int = g.h.lvl
	await _click(_mid(hud.ov_btns[1])); _check("card click picks", g.state == "play")
	g.h.xp = g.h.need
	for i in 6: await get_tree().process_frame
	await _key(KEY_1); _check("key 1 picks", g.state == "play" and g.h.lvl == lv + 1)
	# result screen
	g.h.hp = 0
	for i in 6: await get_tree().process_frame
	_check("game over", g.state == "over" and hud.ov_btns.size() == 3)
	await _click(_mid(hud.ov_btns[0])); _check("again restarts", g.state == "play" and g.kills == 0)
	g.h.hp = 0
	for i in 6: await get_tree().process_frame
	await _click(_mid(hud.ov_btns[1])); _check("training button closes with true", g.state == "idle" and closed == "training" and not g.hud.visible)
	g.start_hunt()
	await _key(KEY_ESCAPE)
	await _click(_mid(hud.ov_btns[1])); _check("pause > quit closes with false", g.state == "idle" and closed == "menu")
	await _key(KEY_Q)
	_check("idle ignores keys", g.state == "idle")
	get_tree().quit()

func _process(_dt: float) -> void:
	frames += 1
	var g := game
	if g.state == "idle":
		_finish("closed:" + closed)
		return
	for e in g.en:
		if e.st == &"aim" or e.st == &"dash" or e.st == &"leap": seen["%s:%s" % [e.type, e.pat]] = true
		if e.boss: bosses[e.name] = true
	if arg("god") == "1" and g.state != "over": g.h.hp = g.h.mhp
	if arg("skills") == "1" and g.state == "play":
		skill_t -= 1.0 / 60.0 * maxi(1, g.test_steps)
		if skill_t <= 0:
			skill_t = 12.0
			var sk: Array = g.CLS.sk
			g.h.st = []
			for i in 3:
				var k: String = sk[(skill_i + i) % sk.size()]
				g.h.st.append({ "k": k, "lv": 1 + (skill_i % 3), "cd": 0.0, "max": 3.0 })
			skill_i += 3
			g.hud.show_strats()
		g.h.want = frames % 3
	if a.has("die") and g.t >= float(arg("die")) and g.state == "play": g.h.hp = 0
	if a.has("shots") and not busy: _shots()
	if a.has("cap") and g.state == "play" and g.t0r >= float(arg("cap")): g.h.hp = -99
	if g.state == "over":
		if a.has("shots") and not saved.has("over"): return
		if a.has("runs"):
			results.append([int(round(g.t)), g.kills, g.h.lvl])
			if results.size() < int(arg("runs")):
				g.start_hunt()
				return
			print("ABRES ", JSON.stringify(results))
		if arg("again") == "1" and not seen.has("again"):
			seen["again"] = true
			a.erase("die")
			g.start_hunt()
			return
		_finish("over")
	elif a.has("until") and g.t >= float(arg("until")): _finish("until")
	elif a.has("real") and Time.get_ticks_msec() - t_start > float(arg("real")) * 1000: _finish("real")

func _shots() -> void:
	var g := game
	var want := ""
	if g.state == "levelup" and not shot_done.has("cards") and (g.choices.size() == 4 or g.h.lvl > 6): want = "cards"
	elif g.state == "levelup" and not shot_done.has("cards3"): want = "cards3"
	elif g.state == "over" and not shot_done.has("over"): want = "over"
	elif g.state == "play":
		var boss := false
		for e in g.en:
			if e.boss and e.st != &"spawn" and absf(e.x - g.h.x) < 90 and absf(e.y - g.h.y) < 70: boss = true
		if boss and not shot_done.has("boss"): want = "boss"
		elif g.stage % 4 == 2 and g.en.size() > 6 and fmod(g.t, 60.0) > 12 and not shot_done.has("dark"): want = "dark"
		elif g.t - g.t0 > float(arg("combat_t", "28")) and g.en.size() > 8 and not shot_done.has("combat"): want = "combat"
		elif g.h.st.size() > 0 and (g.zones.size() > 0 or g.waves.size() > 0) and not shot_done.has("skill"): want = "skill"
	if want == "": return
	shot_done[want] = true
	busy = true
	var keep: int = g.test_steps
	g.test_steps = 1 if keep > 0 else 0
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var sz := get_viewport().get_visible_rect().size
	var p := "%s/%s_%dx%d_%s.png" % [arg("shots"), arg("tag", "c%d" % Meta.cls_index), int(sz.x), int(sz.y), want]
	img.save_png(p)
	print("SHOT ", p)
	g.test_steps = keep
	saved[want] = true
	busy = false

func _finish(why: String) -> void:
	var g := game
	var pats: Array = seen.keys()
	pats.sort()
	print("HUNT_TEST end=%s cls=%d time=%s kills=%d level=%d chapter=%d gold=%d frames=%d ms/frame=%.2f bosses=%s moves=%s" % [why, Meta.cls_index, Meta.fmt(g.t), g.kills, g.h.lvl, g.stage + 1, g.gold, frames, float(Time.get_ticks_msec() - t_start) / maxi(1, frames), ",".join(bosses.keys()), ",".join(pats)])
	set_process(false)
	get_tree().quit()
