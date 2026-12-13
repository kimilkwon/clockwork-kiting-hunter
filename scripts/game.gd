extends Node2D
## The hunt: everything from pressing start to leaving the result screen.
## Ported from web/index.html (reset / update / cast / gameOver ...); names follow the web source.
## Drawing lives in hunt/view.gd (low-res SubViewport scaled by an integer S), UI in hunt/hud.gd, sound in hunt/sfx.gd.

signal hunt_closed(open_training: bool)

const En := preload("res://scripts/hunt/en.gd")
const Hero := preload("res://scripts/hunt/hero.gd")
const View := preload("res://scripts/hunt/view.gd")
const Hud := preload("res://scripts/hunt/hud.gd")
const Sfx := preload("res://scripts/hunt/sfx.gd")

const A := 840.0
const WALL := 12.0
const ROLL_T := 0.34
const HOP_T := 0.13
const TAU_W := 6.2832

## every enemy keeps its own distance and has its own special move (pat) once it is an elite
const BASE := {
	"cog": { "hp": 3, "spd": 36, "dmg": 1, "r": 5, "xp": 1, "pat": "lane", "dlen": 100, "wind": .6, "rest": .5, "cdA": 2.5, "cdB": 2, "near": 30, "dashT": .26 },
	"tin": { "hp": 2, "spd": 30, "dmg": 1, "r": 4, "xp": 1, "pat": "shoot", "dlen": 110, "wind": .7, "rest": .5, "cdA": 3.5, "cdB": 2.5, "near": 30, "reach": 105, "always": true },
	"drone": { "hp": 2, "spd": 46, "dmg": 2, "r": 5, "xp": 1, "pat": "meteor", "marks": 1, "dlen": 0, "wind": 1.05, "rest": .3, "cdA": 3.5, "cdB": 2, "near": 0, "reach": 95, "always": true },
	"pend": { "hp": 4, "spd": 32, "dmg": 2, "r": 5, "xp": 2, "pat": "lane", "dlen": 70, "wind": .55, "rest": .5, "cdA": 2.2, "cdB": 1.2, "near": 20, "dashT": .13 },
	"loco": { "hp": 10, "spd": 22, "dmg": 2, "r": 7, "xp": 3, "pat": "lane", "dlen": 170, "wind": 1.1, "rest": 1.3, "cdA": 4.5, "cdB": 3, "near": 50, "dashT": .32, "always": true },
	"turret": { "hp": 5, "spd": 22, "dmg": 2, "r": 6, "xp": 3, "pat": "beam", "blen": 140, "dlen": 140, "wind": 1.1, "rest": .5, "cdA": 4, "cdB": 1.5, "near": 0, "reach": 135, "ranged": true },
	"spring": { "hp": 5, "spd": 12, "dmg": 1, "r": 5, "xp": 2, "pat": "leap", "dlen": 52, "wind": .4, "rest": .35, "cdA": .5, "cdB": .5, "near": 0, "lr": 11, "always": true, "reach": 400 },
	"doll": { "hp": 7, "spd": 26, "dmg": 1, "r": 6, "xp": 2, "pat": "lane", "dlen": 70, "wind": .5, "rest": .5, "cdA": 3, "cdB": 2, "near": 25, "dashT": .2 },
	"dollmini": { "hp": 2, "spd": 46, "dmg": 1, "r": 3, "xp": 1, "pat": "lane", "dlen": 40, "wind": .35, "rest": .3, "cdA": 2, "cdB": 1.5, "near": 14, "dashT": .14 },
	"bomb": { "hp": 4, "spd": 42, "dmg": 3, "r": 5, "xp": 2, "pat": "boom", "dlen": 0, "wind": .85, "rest": .3, "cdA": .1, "cdB": .1, "near": 0, "reach": 24, "always": true },
	"magnet": { "hp": 6, "spd": 30, "dmg": 1, "r": 5, "xp": 3, "pat": "pull", "dlen": 0, "wind": .7, "rest": .4, "cdA": 3.5, "cdB": 1.5, "near": 20, "reach": 92, "always": true },
	"cuckoo": { "hp": 5, "spd": 22, "dmg": 2, "r": 6, "xp": 3, "pat": "blink", "dlen": 0, "wind": .7, "rest": .9, "cdA": 4, "cdB": 2, "near": 40, "reach": 170, "novaN": 4, "always": true },
	"drill": { "hp": 10, "spd": 18, "dmg": 3, "r": 6, "xp": 4, "pat": "burrow", "dlen": 0, "wind": 1.2, "rest": 1.2, "cdA": 2.6, "cdB": 1.5, "near": 30, "reach": 180, "always": true },
	"lamp": { "hp": 4, "spd": 30, "dmg": 2, "r": 5, "xp": 3, "pat": "meteor", "dlen": 0, "wind": 1.1, "rest": .5, "cdA": 3.2, "cdB": 1.5, "near": 0, "reach": 135, "always": true },
	"organ": { "hp": 6, "spd": 30, "dmg": 1, "r": 5, "xp": 4, "pat": "lane", "dlen": 60, "wind": .5, "rest": .5, "cdA": 4, "cdB": 2, "near": 20, "dashT": .2 },
	"snip": { "hp": 5, "spd": 30, "dmg": 2, "r": 5, "xp": 2, "pat": "lane", "dlen": 62, "wind": .4, "rest": .5, "cdA": 1.6, "cdB": 1, "near": 12, "dashT": .12, "always": true },
	"claw": { "hp": 2, "spd": 58, "dmg": 1, "r": 4, "xp": 2, "pat": "swoop", "dlen": 120, "wind": .45, "rest": .3, "cdA": 2.5, "cdB": 2, "near": 50, "dashT": .22 },
	"hammer": { "hp": 9, "spd": 26, "dmg": 3, "r": 6, "xp": 3, "pat": "leap", "dlen": 72, "wind": .8, "rest": .9, "cdA": 2.5, "cdB": 1.5, "near": 20, "lr": 22, "always": true },
	"screw": { "hp": 1, "spd": 60, "dmg": 1, "r": 3, "xp": 1, "pat": "lane", "dlen": 55, "wind": .35, "rest": .3, "cdA": 2, "cdB": 1.5, "near": 18, "dashT": .14 },
	"knight": { "hp": 16, "spd": 26, "dmg": 3, "r": 7, "xp": 5, "pat": "lane", "dlen": 160, "wind": .9, "rest": 1, "cdA": 3.5, "cdB": 2, "near": 50, "dashT": .26, "always": true },
	"mine": { "hp": 12, "spd": 11, "dmg": 2, "r": 6, "xp": 3, "pat": "nova", "dlen": 70, "wind": .8, "rest": .6, "cdA": 3, "cdB": 1.5, "near": 0, "reach": 125, "novaN": 6, "always": true },
	"boss": { "hp": 110, "spd": 23, "dmg": 3, "r": 16, "xp": 30, "pat": "lane", "dlen": 145, "wind": 1.05, "rest": .7, "cdA": 2.2, "cdB": 1.2, "near": 30, "dashT": .24, "boss": true },
}
## one boss waits at the end of each chapter; pats = the moves it cycles through, o = what differs from BASE.boss
const BOSSES := [
	{ "name": "태엽 장군", "key": "bossGeneral", "pats": ["volley", "lane", "howl", "leap", "spiral", "blink"], "o": { "pat": "volley", "spd": 28, "dlen": 140, "wind": .9, "r": 14 } },
	{ "name": "용광로 기관", "key": "bossFurnace", "pats": ["meteor", "lane", "nova", "pool", "beam", "leap"], "o": { "pat": "meteor", "spd": 20, "dlen": 190, "wind": 1.1, "r": 18, "dashT": .3 } },
	{ "name": "대시계추", "key": "bossPendulum", "pats": ["lane", "beam", "spiral", "blink", "pool", "nova"], "o": { "pat": "lane", "spd": 26, "dlen": 160, "wind": .75, "r": 14, "dashT": .2 } },
	{ "name": "태엽 왕", "key": "bossKing", "pats": ["volley", "meteor", "leap", "beam", "howl", "spiral"], "o": { "pat": "volley" } },
]
const STAGES := [
	{ "name": "톱니 광장", "voice": "대시계탑이 멈춘 날, 광장의 기계들이 제멋대로 돌기 시작했다.", "mix": [["cog", .6], ["tin", .4]] },
	{ "name": "증기 공장", "voice": "불을 끄는 사람이 없으면 용광로는 식지 않는다.", "mix": [["loco", .3], ["pend", .35], ["tin", .35]] },
	{ "name": "시계탑 내부", "voice": "등불이 닿는 곳까지만 보인다. 추 소리를 따라가라.", "dark": true, "mix": [["drone", .28], ["turret", .27], ["pend", .45]] },
	{ "name": "천문대 옥상", "voice": "태엽을 감은 손이 이 위에 있다.", "mix": [["cog", .2], ["loco", .2], ["turret", .2], ["drone", .2], ["tin", .2]] },
]
const EXTRA := [["claw", "hammer"], ["snip", "knight", "mine"], ["screw", "knight"], ["claw", "hammer", "mine"]]
const ROAM := [["spring", "bomb", "organ", "doll"], ["drill", "magnet", "lamp", "bomb"], ["cuckoo", "magnet", "doll", "lamp"], ["spring", "lamp", "organ", "drill", "cuckoo"]]
const FPS := { "cog": 9, "tin": 6, "drone": 16, "pend": 4, "loco": 8, "turret": 3, "spring": 3, "doll": 5, "dollmini": 8, "bomb": 10, "magnet": 7, "cuckoo": 2, "drill": 12, "lamp": 6, "organ": 6, "snip": 8, "claw": 10, "hammer": 4, "screw": 14, "knight": 6, "mine": 2, "boss": 4 }

const UPG := [
	{ "id": "dmg", "ic": "dmg", "n": "강한 시위", "d": "공격력 +1" },
	{ "id": "rate", "ic": "rate", "n": "속사", "d": "공격 속도 +18%" },
	{ "id": "multi", "ic": "multi", "n": "연발 석궁", "d": "볼트 +1발" },
	{ "id": "pierce", "ic": "pierce", "n": "관통", "d": "볼트가 적 1명 더 관통" },
	{ "id": "range", "ic": "range", "n": "긴 사거리", "d": "사거리 +12%" },
	{ "id": "spd", "ic": "spd", "n": "가벼운 발", "d": "이동 속도 +8%" },
	{ "id": "knock", "ic": "knock", "n": "묵직한 볼트", "d": "볼트 넉백 +40%" },
	{ "id": "xp", "ic": "helm", "n": "숙련", "d": "경험치 획득 +15%" },
]
const RARE_HP := { "id": "hp", "cls": "rare", "tag": "희귀", "ic": "hp", "n": "튼튼한 몸", "d": "최대 HP +3, 체력 3 회복" }
const RARE_ROLL := { "id": "roll", "cls": "rare", "tag": "희귀", "ic": "roll", "n": "앞구르기", "d": "스킬 획득 · 구르는 동안 무적 (Shift / 버튼)" }
const RARE_ROLLUP := { "id": "rollup", "cls": "rare", "tag": "희귀", "ic": "rollup", "n": "구르기 숙련", "d": "구르기 재사용 시간 -20%" }
const PASSIVE_HOP := { "id": "hop", "cls": "passive", "tag": "패시브", "ic": "hop", "n": "도약 사격", "d": "패시브 · 움직이며 쏠 때마다 이동 방향으로 도약" }
const PASSIVE_HOPUP := { "id": "hopup", "cls": "passive", "tag": "패시브", "ic": "hop", "n": "도약 강화", "d": "패시브 · 도약 거리 +25%" }
const PASSIVE_BLADE := { "id": "blade", "cls": "passive", "tag": "패시브", "ic": "blade", "n": "부메랑 칼", "d": "패시브 · 칼이 스스로 날아가 적을 베고 되돌아온다" }
const PASSIVE_BLADEUP := { "id": "bladeup", "cls": "passive", "tag": "패시브", "ic": "blade", "n": "부메랑 칼 강화", "d": "패시브 · 칼 +1자루, 피해 +25%" }
const PASSIVE_ORBIT := { "id": "orbit", "cls": "passive", "tag": "패시브", "ic": "orbit", "n": "도는 불기둥", "d": "패시브 · 불기둥 2개가 주위를 원형으로 돌며 닿는 적을 태운다" }
const PASSIVE_ORBITUP := { "id": "orbitup", "cls": "passive", "tag": "패시브", "ic": "orbit", "n": "도는 불기둥 강화", "d": "패시브 · 불기둥 +1개, 피해 +25%" }

const C_GOLD := Color("ffcd75")
const C_ORANGE := Color("ef7d57")
const C_RED := Color("b13e53")
const C_WHITE := Color("f4f4f4")
const C_DUST := Color("c8d6b9")
const C_CYAN := Color("73eff7")
const C_PURPLE := Color("8a4a8c")
const C_BROWN := Color("6e4a2e")
const C_LIME := Color("a7f070")
const C_STEEL := Color("c0cbdc")
const NO_COL := Color(0, 0, 0, 0)       ## "use the default colour" for damage numbers

# ---- nodes ----
var view: Node2D
var vp: SubViewport
var screen: Sprite2D
var hud: CanvasLayer
var sfx: Node

# ---- screen ----
var S := 3
var VW := 200
var VH := 200

# ---- flow ----
var state := "idle"                    ## idle / play / levelup / pause / over
var auto := true
var test_steps := 0                    ## tests: run this many fixed 1/60 s steps a frame instead of real time
var CI := 0
var CLS: Dictionary = Data.CLASSES[0]
var choices: Array = []
var lvl_title := ""
var lvl_note := ""
var over_info := {}

# ---- hunt state (web: G) ----
var h: Hero
var t := 0.0
var t0 := 0.0
var pend := 0
var pendN := 0
var zones: Array = []
var stones: Array = []
var bushes: Array = []
var later: Array = []
var pools: Array = []
var decoy = null
var hail = null
var slowT := 0.0
var combo := 0
var comboT := 0.0
var comboMax := 0
var bonus := 0
var rs := { "elite": 0, "boss": 0, "chests": 0, "casts": 0, "gems": 0 }
var blades: Array = []
var t0r := 0.0
var calm := 0.0
var dom := 0.0
var fast := false
var kills := 0
var spawnT := 1.0
var bossT := 45.0
var shake := 0.0
var bannerT := 0.0
var banner_tx := ""
var dashSeen := false
var flash := 0.0
var stage := 0
var fade := 0.0
var voiceT := 0.0
var voice_tx := ""
var since := 0
var stop := 0.0
var stopCd := 0.0
var gold := 0
var shots: Array = []
var waves: Array = []
var en: Array = []
var ar: Array = []
var gems: Array = []
var pt: Array = []
var fx: Array = []
var nums: Array = []
var pickT := 0.0

# ---- difficulty of this moment (web: diff()) ----
var d_hp := 1.0
var d_every := 1.0
var d_count := 1
var d_elite := 0.0
var d_spd := 1.0
var d_dmg := 0

# ---- input ----
var joy = null                         ## { id, ox, oy, dx, dy, kx, ky } in screen pixels
var has_man := false
var man := Vector2.ZERO

# ---- auto pilot scratch ----
var DIRS: Array[Vector2] = []
var ai_min := 1e9
var _ai_c := PackedFloat64Array()
var _ai_t: Array = []
var _tex := {}

func _ready() -> void:
	for i in 20:
		DIRS.append(Vector2(cos(i / 20.0 * TAU_W), sin(i / 20.0 * TAU_W)))
	vp = SubViewport.new()
	vp.disable_3d = true
	vp.transparent_bg = false
	vp.gui_disable_input = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.size = Vector2i(VW, VH)
	add_child(vp)
	view = View.new()
	view.g = self
	vp.add_child(view)
	screen = Sprite2D.new()
	screen.centered = false
	screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	screen.texture = vp.get_texture()
	screen.visible = false
	add_child(screen)
	sfx = Sfx.new()
	sfx.g = self
	add_child(sfx)
	hud = Hud.new()
	hud.g = self
	add_child(hud)
	hud.visible = false
	get_viewport().size_changed.connect(_resize)
	_resize()
	h = Hero.new()
	set_process(false)

func _resize() -> void:
	var sz: Vector2 = get_viewport().get_visible_rect().size
	S = clampi(int(floor(min(sz.x, sz.y) / 150.0)), 2, 4)
	VW = int(ceil(sz.x / S))
	VH = int(ceil(sz.y / S))
	vp.size = Vector2i(VW, VH)
	screen.scale = Vector2(S, S)
	if hud: hud.layout()

# =====================================================================================
# flow
# =====================================================================================
func start_hunt() -> void:
	reset()
	state = "play"
	joy = null
	screen.visible = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	hud.visible = true
	hud.open_overlay("")
	hud.show_strats()
	set_process(true)
	stageIntro()
	hud.refresh()

func _close(open_training: bool) -> void:
	state = "idle"
	joy = null
	screen.visible = false
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	hud.visible = false
	hud.open_overlay("")
	sfx.music_stop()
	set_process(false)
	hunt_closed.emit(open_training)

func quit_to_menu() -> void: _close(false)
func to_training() -> void: _close(true)

func toggleAuto() -> void:
	auto = not auto
	hud.refresh()

func togglePause() -> void:
	if state == "play":
		state = "pause"
		joy = null
		hud.open_overlay("pause")
	elif state == "pause":
		state = "play"
		hud.open_overlay("")

func reset() -> void:
	CI = Meta.cls_index
	CLS = Meta.cls()
	var c0: int = maxi(0, Meta.start_ch - 1)
	t = c0 * 60.0; t0 = c0 * 60.0
	pend = Meta.start_gifts(c0) if c0 > 0 else 0
	pendN = 0
	zones = []; stones = []; bushes = []; later = []; pools = []; decoy = null; hail = null; slowT = 0.0
	combo = 0; comboT = 0.0; comboMax = 0; bonus = 0
	rs = { "elite": 0, "boss": 0, "chests": 0, "casts": 0, "gems": 0 }
	blades = []; t0r = 0.0; calm = 0.0; dom = 0.0; fast = false; kills = 0; spawnT = 1.0; bossT = 45.0; shake = 0.0
	bannerT = 0.0; banner_tx = ""; dashSeen = false; flash = 0.0; stage = c0; fade = 0.0; voiceT = 0.0; voice_tx = ""
	since = 0; stop = 0.0; stopCd = 0.0; gold = 0
	shots = []; waves = []; en = []; ar = []; gems = []; pt = []; fx = []; nums = []; pickT = 0.0
	h = Hero.new()
	h.x = A / 2; h.y = A / 2
	h.hp = 12 + int(round(float(Meta.te("hp")) * 2)); h.mhp = h.hp
	h.spd = 72.0 * (1 + float(Meta.te("spd")) * .03 + float(Meta.eq_val("boots")) / 100.0)
	h.block = minf(.6, float(Meta.eq_val("armor")) / 100.0)
	h.xpB = 1 + float(Meta.eq_val("helm")) / 100.0
	h.rng = 82.0 * (1 + float(Meta.te("range")) * .04)
	h.rate = .42 / (1 + float(Meta.te("rate")) * .04)
	h.dmg = 2.0 * (1 + float(Meta.te("dmg")) * .1 + float(Meta.eq_val("weapon")) / 100.0)
	h.crit = .15 + float(Meta.te("crit")) * .03
	var m: Dictionary = CLS.m
	h.rate *= float(m.get("rate", 1)); h.dmg *= float(m.get("dmg", 1)); h.rng *= float(m.get("range", 1)); h.spd *= float(m.get("spd", 1))
	h.shots += int(m.get("shots", 0)); h.splash = float(m.get("splash", 0))
	h.mhp += int(m.get("hp", 0)); h.hp = h.mhp

func _process(delta: float) -> void:
	if state == "idle": return
	if test_steps > 0:
		for i in test_steps:
			tick(1.0 / 60.0)
			if state == "idle": return
	else:
		tick(minf(.05, delta))
	if state == "idle": return
	sfx.music_update()
	hud.refresh()
	view.queue_redraw()

func tick(dt: float) -> void:
	if state == "play":
		if stop > 0: stop -= dt
		else: update(dt)
	elif state == "levelup":
		if auto:
			pickT -= dt
			if pickT <= 0 and choices.size() > 0: pick(randi() % choices.size())

# =====================================================================================
# input
# =====================================================================================
func _unhandled_key_input(ev: InputEvent) -> void:
	if state == "idle" or not (ev is InputEventKey) or not ev.pressed or ev.echo: return
	var k: int = ev.keycode
	if state == "play":
		if k == KEY_SPACE: toggleAuto()
		elif k == KEY_SHIFT: h.wantRoll = true
		elif k == KEY_Q: h.want = 0
		elif k == KEY_E: h.want = 1
		elif k == KEY_R: h.want = 2
	if k == KEY_P or k == KEY_ESCAPE: togglePause()
	if state == "levelup" and k >= KEY_1 and k <= KEY_4: pick(k - KEY_1)
	if (k == KEY_ENTER or k == KEY_KP_ENTER) and state == "over": start_hunt()
	get_viewport().set_input_as_handled()

func _unhandled_input(ev: InputEvent) -> void:
	if state == "idle": return
	# virtual joystick: touch, or the mouse on a desktop (emulated mouse events are skipped: the touch itself is handled)
	if ev is InputEventScreenTouch:
		if ev.pressed: _joy_down(ev.index, ev.position)
		else: _joy_up(ev.index)
	elif ev is InputEventScreenDrag:
		_joy_move(ev.index, ev.position)
	elif ev is InputEventMouseButton and ev.device != InputEvent.DEVICE_ID_EMULATION and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed: _joy_down(-9, ev.position)
		else: _joy_up(-9)
	elif ev is InputEventMouseMotion and ev.device != InputEvent.DEVICE_ID_EMULATION:
		_joy_move(-9, ev.position)

func _joy_down(id: int, p: Vector2) -> void:
	if state != "play": return
	joy = { "id": id, "ox": p.x, "oy": p.y, "dx": 0.0, "dy": 0.0, "kx": 0.0, "ky": 0.0 }

func _joy_move(id: int, p: Vector2) -> void:
	if joy == null or joy.id != id: return
	var u: float = hud.U
	var jx: float = (p.x - joy.ox) / u
	var jy: float = (p.y - joy.oy) / u
	var d: float = sqrt(jx * jx + jy * jy)
	var M := 36.0
	if d > M:
		jx *= M / d; jy *= M / d
	joy.kx = jx; joy.ky = jy
	if d < 8:
		joy.dx = 0.0; joy.dy = 0.0
	else:
		joy.dx = jx / minf(d, M); joy.dy = jy / minf(d, M)

func _joy_up(id: int) -> void:
	if joy != null and joy.id == id: joy = null

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		joy = null
		if what == NOTIFICATION_APPLICATION_PAUSED and state == "play": togglePause()

func manual() -> void:
	var x := 0.0; var y := 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): x += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): y += 1
	if joy != null and (joy.dx != 0.0 or joy.dy != 0.0):
		x = joy.dx; y = joy.dy
	var d := sqrt(x * x + y * y)
	has_man = d > 0
	man = Vector2(x / d, y / d) if d > 0 else Vector2.ZERO

# =====================================================================================
# level-up cards
# =====================================================================================
func _upg_max(id: String) -> bool:
	match id:
		"multi": return h.shots >= 6
		"pierce": return h.pierce >= 5
		"range": return h.rng > 150
		"spd": return h.spd > 95
		"knock": return h.kb >= 2.6
		"xp": return h.xpN >= 5
	return false

func _apply(c: Dictionary) -> void:
	match String(c.id):
		"dmg": h.dmg += 1
		"rate": h.rate *= .82
		"multi": h.shots += 1
		"pierce": h.pierce += 1
		"range": h.rng *= 1.12
		"spd": h.spd *= 1.08
		"knock": h.kb += .4
		"xp":
			h.xpB += .15; h.xpN += 1
		"hp":
			h.mhp += 3; h.hp = mini(h.mhp, h.hp + 3)
		"roll": h.hasRoll = true
		"rollup": h.rollMax *= .8
		"hop": h.hop = 1
		"hopup": h.hop += 1
		"blade": h.blade = 1
		"bladeup": h.blade += 1
		"orbit": h.orbit = 1
		"orbitup": h.orbit += 1
		"strat":
			h.st.append({ "k": c.k, "lv": 1, "cd": 0.0, "max": float(Data.STRAT[c.k].cd) })
			hud.show_strats()
		"stratup":
			var st: Dictionary = c.st
			st.lv += 1; st.max *= .85

func _upg_pool() -> Array:
	var pool: Array = []
	for u in UPG:
		if not _upg_max(u.id): pool.append(u)
	return pool

func stratCard(k: String) -> Dictionary:
	return { "id": "strat", "k": k, "cls": "strat", "tag": "전략", "ic": k, "n": Data.STRAT[k].n, "d": "전략 스킬 · " + Data.STRAT[k].d + " (직접 사용)" }

func stratUp(st: Dictionary) -> Dictionary:
	return { "id": "stratup", "st": st, "cls": "strat", "tag": "전략", "ic": st.k, "n": Data.STRAT[st.k].n + " 강화", "d": "전략 스킬 · 위력 +50%, 재사용 시간 -15%" }

## gift: 0 = level up, 1 = start bonus, 2 = treasure chest
func openLevel(gift: int = 0) -> void:
	state = "levelup"
	joy = null
	var pool := _upg_pool()
	# attack and attack speed are always easy to find: they are in the draw twice
	var bag: Array = pool.duplicate()
	for u in pool:
		if u.ic == "dmg" or u.ic == "rate": bag.append(u)
	choices = []
	while choices.size() < 3 and bag.size() > 0:
		var u: Dictionary = bag[randi() % bag.size()]
		choices.append(u)
		for i in range(bag.size() - 1, -1, -1):
			if bag[i].id == u.id: bag.remove_at(i)
	# a skill or passive card is a rare extra, a 4th card: it never takes the place of a basic one.
	# Not before level 4; 8% a level-up, +4% for each one that passed without it.
	var sc: Array = []
	for st in h.st:
		if st.lv < 4: sc.append(stratUp(st))
	if h.st.size() < 3:
		for k in CLS.sk:
			if Meta.sk_open(k) and not h.st.any(func(s): return s.k == k): sc.append(stratCard(k))
	var sp: Array = []
	var c1: Array = [RARE_ROLL] if not h.hasRoll else ([RARE_ROLLUP] if h.rollMax > 1.6 else [])
	var c2: Array = [PASSIVE_HOP] if h.hop == 0 else ([PASSIVE_HOPUP] if h.hop < 3 else [])
	var c3: Array = [PASSIVE_BLADE] if h.blade == 0 else ([PASSIVE_BLADEUP] if h.blade < 3 else [])
	var c4: Array = [PASSIVE_ORBIT] if h.orbit == 0 else ([PASSIVE_ORBITUP] if h.orbit < 3 else [])
	for c in [c1, c2, c3, c4, sc, [RARE_HP]]:
		if c.size() > 0: sp.append(c)
	if h.lvl >= 4 and sp.size() > 0 and randf() < .08 + since * .04:
		var c: Array = sp[randi() % sp.size()]
		choices.append(c[randi() % c.size()])
		since = 0
	else:
		since += 1
	pickT = 5.0
	lvl_note = ""
	if gift == 2: lvl_title = "보물 상자의 보상을 고르세요"
	elif gift == 1:
		var total: int = pendN + pend
		lvl_title = "출발 보너스 · 직접 고르기 %d/%d" % [pendN, mini(Meta.PICKS, total)]
		if total > Meta.PICKS: lvl_note = "출발 보너스는 %d개만 직접 고르고, 나머지 %d개는 자동으로 정해집니다" % [Meta.PICKS, total - Meta.PICKS]
		else: lvl_note = "건너뛴 장만큼 출발 보너스(레벨 업)를 받고 시작합니다"
	else: lvl_title = "레벨 업! 능력을 고르세요"
	hud.open_overlay("lvl")

func pick(i: int) -> void:
	if state != "levelup" or i < 0 or i >= choices.size(): return
	_apply(choices[i])
	hud.pick_i = i
	hud.open_overlay("")
	state = "play"
	h.inv = maxf(h.inv, .5)

# =====================================================================================
# auto kiting AI
# =====================================================================================
func clampX(x: float) -> float: return clampf(x, WALL + 6, A - WALL - 6)
func clampY(y: float) -> float: return clampf(y, WALL + 9, A - WALL - 9)

## collect once a frame what danger() looks at: the crowd near the hunter and every enemy about to strike
func _ai_prep() -> void:
	_ai_c.clear(); _ai_t.clear()
	var cut: float = 156.0 + h.spd * 1.25
	for e: En in en:
		var s := e.st
		if s == &"spawn": continue
		if s != &"leap" and absf(e.x - h.x) < cut and absf(e.y - h.y) < cut:
			_ai_c.append(e.x); _ai_c.append(e.y); _ai_c.append(e.r)
			_ai_c.append(0.0 if e.ranged else e.spd); _ai_c.append(4.0 if e.boss else 1.0)
		if s == &"aim" or s == &"dash" or s == &"leap": _ai_t.append(e)

## how dangerous a spot is t seconds from now: crowding, walls, dash lanes, landing zones and shots
func danger(px: float, py: float, tt: float) -> float:
	var sc := 0.0
	var amin := 1e9
	var c := _ai_c
	var n := c.size()
	var i := 0
	while i < n:
		var dx: float = px - c[i]
		var dy: float = py - c[i + 1]
		var d0: float = sqrt(dx * dx + dy * dy)
		if d0 < 150.0:
			if d0 == 0.0: d0 = 1.0
			var d: float = maxf(1.0, d0 - minf(d0, c[i + 3] * tt) - c[i + 2] - 5.0)
			if d < amin: amin = d
			sc += c[i + 4] * (500.0 if d < 5.0 else (120.0 if d < 14.0 else 900.0 / (d * d)))
		i += 5
	for e: En in _ai_t:
		var dx: float = px - e.x
		var dy: float = py - e.y
		var prog: float = 1.0 - e.stT / e.wind if e.st == &"aim" else 1.0
		var p := e.pat
		if p == &"meteor" or p == &"pool":
			if e.has_mt:
				for m: Vector2 in e.mt:
					var qx: float = px - m.x; var qy: float = py - m.y
					if qx * qx + qy * qy < 676.0: sc += 60 + 220 * prog
		elif p == &"spiral" or p == &"volley" or p == &"howl":
			pass
		elif p == &"beam":
			var u: float = clampf(dx * e.dx + dy * e.dy, 0.0, e.blen if e.blen > 0 else 280.0)
			var qx: float = dx - e.dx * u; var qy: float = dy - e.dy * u
			if qx * qx + qy * qy < 324.0: sc += 60 + 220 * prog
		elif p == &"leap" or p == &"blink" or p == &"boom" or p == &"burrow":
			var qx: float = px - e.tx; var qy: float = py - e.ty
			if qx * qx + qy * qy < (e.R + 9) * (e.R + 9): sc += 320.0 if e.st == &"leap" else 60 + 220 * prog
		elif p == &"pull":
			if dx * dx + dy * dy < 10000.0: sc += 30 + 90 * prog
		elif p == &"nova":
			if dx * dx + dy * dy < 4900.0: sc += 40 + 100 * prog
		else:
			var L: float = e.dleft if e.st == &"dash" else e.dlen
			var wd: float = 8.0 if p == &"shoot" else e.r + 9
			var u: float = clampf(dx * e.dx + dy * e.dy, 0.0, L)
			var qx: float = dx - e.dx * u; var qy: float = dy - e.dy * u
			if qx * qx + qy * qy < wd * wd: sc += 320.0 if e.st == &"dash" else (40 + 120 * prog if p == &"shoot" else 60 + 220 * prog)
	for q: Dictionary in pools:
		var qx: float = px - q.x; var qy: float = py - q.y; var rr: float = q.R + 6
		if qx * qx + qy * qy < rr * rr: sc += 240
	for s: Dictionary in shots:
		var qx: float = px - (s.x + s.vx * tt); var qy: float = py - (s.y + s.vy * tt)
		if qx * qx + qy * qy < 100.0: sc += 260
	var wd2: float = minf(minf(px - WALL, A - WALL - px), minf(py - WALL, A - WALL - py))
	if wd2 < 40: sc += (40 - wd2) * .09
	ai_min = amin
	return sc

func ai() -> Vector2:
	var gem = null
	var gd := 170.0
	for g: Dictionary in gems:
		if int(g.kind) == 0: continue                                 # light shards come by themselves
		var d: float = Vector2(g.x - h.x, g.y - h.y).length()
		if d < gd:
			gd = d; gem = g
	var nd := 1e9
	var any := false
	for e: En in en:
		if e.st == &"spawn": continue
		any = true
		var d: float = sqrt((e.x - h.x) * (e.x - h.x) + (e.y - h.y) * (e.y - h.y)) - e.r
		if d < nd: nd = d
	if not any and gem == null:
		var d: float = Vector2(A / 2 - h.x, A / 2 - h.y).length()
		return Vector2((A / 2 - h.x) / d, (A / 2 - h.y) / d) if d > 20 else Vector2.ZERO
	var keep: float = minf(h.rng * .8, 75.0)
	var bestS := 1e18
	var best := Vector2.ZERO
	var gx := 0.0; var gy := 0.0
	if gem != null:
		gx = gem.x - h.x; gy = gem.y - h.y
		if gd == 0.0: gd = 1.0
	for u: Vector2 in DIRS:
		var sc := 0.0
		sc += 1.4 * danger(clampX(h.x + u.x * h.spd * .25), clampY(h.y + u.y * h.spd * .25), .25)
		sc += danger(clampX(h.x + u.x * h.spd * .6), clampY(h.y + u.y * h.spd * .6), .6)
		if ai_min < 1e9 and ai_min > keep: sc += (ai_min - keep) * .02
		sc += .6 * danger(clampX(h.x + u.x * h.spd * 1.2), clampY(h.y + u.y * h.spd * 1.2), 1.2)
		if ai_min < 1e9 and ai_min > keep: sc += .6 * (ai_min - keep) * .02
		var cd: float = Vector2(h.x + u.x * 40 - A / 2, h.y + u.y * 40 - A / 2).length()
		sc += cd * .004 + maxf(0.0, cd - A * .28) * .03
		if gem != null: sc -= (u.x * gx + u.y * gy) / gd * (1.6 if nd > 28 else .4)
		sc -= (u.x * h.ax + u.y * h.ay) * .25
		if sc < bestS:
			bestS = sc; best = u
	return best

## auto mode: roll out when a hit is about to land. Returns ZERO when there is no need.
func aiRoll() -> Vector2:
	var cur := danger(h.x, h.y, 0.0)
	if cur < 200: return Vector2.ZERO
	var dist: float = h.spd * 3 * ROLL_T
	var bestS: float = cur * .5
	var pk := Vector2.ZERO
	for u: Vector2 in DIRS:
		var s := danger(clampX(h.x + u.x * dist), clampY(h.y + u.y * dist), ROLL_T)
		if s < bestS:
			bestS = s; pk = u
	return pk

# =====================================================================================
# spawning
# =====================================================================================
func _frames(key: String, pal: int) -> Array:
	var id := "%s_%d" % [key, pal]
	if not _tex.has(id):
		var a: Array = []
		for f in 2:
			a.append([Art.tex("enemies/%s_%d" % [id, f]), Art.tex("enemies/%s_%d_w" % [id, f])])
		_tex[id] = a
	return _tex[id]

func diff() -> void:
	var s: float = t / 60.0
	d_hp = 1 + .5 * s + .05 * s * s
	d_every = maxf(.3, 1 - .14 * s)
	d_count = 1 + int(s / 4.0)
	d_elite = clampf((s - .55) * .14, 0.0, .5)
	d_spd = 1 + minf(.4, s * .05)
	d_dmg = int(s / 4.0)

func xpNeed(l: int) -> int: return int(round(3 + 2 * l + .4 * l * l))

func spawn(type: String) -> En:
	Trail.mark("등장 " + type)
	var x := 0.0; var y := 0.0
	var i := 0
	while true:
		var a: float = randf() * 6.283
		var d: float = minf(260.0, maxi(VW, VH) / 2.0 + 20) + randf() * 60
		x = clampf(h.x + cos(a) * d, WALL + 10, A - WALL - 10)
		y = clampf(h.y + sin(a) * d, WALL + 10, A - WALL - 10)
		i += 1
		if not (Vector2(x - h.x, y - h.y).length() < 120 and i < 14): break
	diff()
	var BS: Dictionary = BOSSES[stage % 4]
	var b: Dictionary = BASE[type]
	var is_boss: bool = type == "boss"
	if is_boss:
		b = b.duplicate()
		b.merge(BS.o, true)
	# as difficulty rises, more enemies arrive as elites that use their special move
	var dasher: bool = is_boss or randf() < d_elite
	if dasher and not dashSeen:
		dashSeen = true
		banner("! 과열된 기계 출현 !")
	var e := En.new()
	e.x = x; e.y = y; e.an = randf() * 6; e.ph = randf() * 6.28; e.type = StringName(type)
	e.dasher = dasher; e.dcd = 1.5 + randf() * 2.5; e.tx = x; e.ty = y
	e.sg = -1.0 if randf() < .5 else 1.0
	e.diveT = 1.5 + randf() * 3
	e.frames = _frames(BS.key, 0) if is_boss else _frames(type, 1 if dasher else 0)
	e.fps = float(FPS[type])
	if is_boss:
		e.pats = BS.pats
		e.name = BS.name
	e.r = float(b.r); e.xp = int(b.xp); e.pat = StringName(b.pat); e.dlen = float(b.dlen); e.wind = float(b.wind); e.rest = float(b.rest)
	e.cdA = float(b.cdA); e.cdB = float(b.cdB); e.near = float(b.near); e.dashT = float(b.get("dashT", .2))
	e.reach = float(b.get("reach", 0)); e.always = b.get("always", false); e.ranged = b.get("ranged", false); e.marks = int(b.get("marks", 0))
	e.blen = float(b.get("blen", 0)); e.lr = float(b.get("lr", 0)); e.novaN = int(b.get("novaN", 0)); e.boss = is_boss
	e.hp = ceilf(float(b.hp) * (1 + .8 * stage if is_boss else d_hp * (1.3 if dasher else 1.0)))
	e.mhp = e.hp
	e.spd = float(b.spd) * d_spd
	e.dmg = int(b.dmg) + d_dmg
	en.append(e)
	return e

## leap: pick the landing spot, leading the hunter a little
func aimLeap(e: En) -> void:
	if (e.pat == &"meteor" or e.pat == &"pool") and not e.has_mt:      # marked ground: one mark on the hunter, the rest scattered round
		var n: int = (e.marks if e.marks > 0 else 2) if not e.boss else (6 if e.pat == &"meteor" else 4)
		e.mt = [Vector2(h.x, h.y)]
		e.has_mt = true
		for i in range(1, n):
			var a: float = randf() * 6.28; var rr: float = 26 + randf() * 50
			e.mt.append(Vector2(clampX(h.x + cos(a) * rr), clampY(h.y + sin(a) * rr)))
	if e.pat == &"blink" and not e.has_mt:
		var a: float = randf() * 6.28
		e.has_mt = true; e.mt = []
		e.tx = clampX(h.x + cos(a) * 46); e.ty = clampY(h.y + sin(a) * 46); e.R = 26
	if e.pat == &"boom":
		e.tx = e.x; e.ty = e.y; e.R = 26
		return
	if e.pat == &"burrow":
		e.tx = clampX(h.x + h.ax * h.spd * .1); e.ty = clampY(h.y + h.ay * h.spd * .1); e.R = 19
		return
	if e.pat != &"leap": return
	var tx: float = h.x + h.ax * h.spd * .25 - e.x
	var ty: float = h.y + h.ay * h.spd * .25 - e.y
	var d: float = sqrt(tx * tx + ty * ty)
	if d == 0.0: d = 1.0
	var m: float = minf(d, e.dlen)
	e.tx = clampX(e.x + tx / d * m); e.ty = clampY(e.y + ty / d * m)
	e.R = 30.0 if e.boss else (e.lr if e.lr > 0 else 17.0)

func _shot(x: float, y: float, vx: float, vy: float, l: float, web: bool = false) -> void:
	shots.append({ "x": x, "y": y, "vx": vx, "vy": vy, "l": l, "web": web })

func _fx(k: String, x: float, y: float, tt: float, extra: Dictionary = {}) -> void:
	var f := { "k": k, "x": x, "y": y, "t": tt, "T": tt }
	if not extra.is_empty(): f.merge(extra)
	fx.append(f)

static func _is_mark(p: StringName) -> bool:
	return p == &"meteor" or p == &"burrow" or p == &"blink" or p == &"leap" or p == &"pool"

## machines that are winding up a strike on marked ground right now (bosses not counted)
func _marks_now() -> int:
	var n := 0
	for o: En in en:
		if not o.boss and o.st == &"aim" and _is_mark(o.pat): n += 1
	return n

func _hd(x: float, y: float) -> float:     ## distance from the hunter
	return sqrt((h.x - x) * (h.x - x) + (h.y - y) * (h.y - y))

## the wind-up is over: the enemy does its move
func act(e: En) -> void:
	var p := e.pat
	Trail.mark("행동 %s:%s" % [e.type, p])
	if p == &"leap":
		e.st = &"leap"; e.stT = .38; e.sx0 = e.x; e.sy0 = e.y
		sfx.play("roll")
	elif p == &"boom":                                   # goes off: hurts the hunter and every machine near it
		_fx("land", e.x, e.y, .35, { "R": e.R })
		burst(e.x, e.y, C_GOLD, 22, 90); burst(e.x, e.y, C_ORANGE, 14, 60)
		sfx.play("fire"); shake = .1
		if _hd(e.x, e.y) < e.R - 3: hurt(e.dmg)
		for o: En in en:
			if o != e and not o.boss and o.st != &"spawn" and Vector2(o.x - e.x, o.y - e.y).length() < e.R:
				o.hp -= 6; o.fl = .12
		e.is_self = true; e.hp = 0
		endAct(e)
	elif p == &"pull":                                   # the magnet: everything iron on the hunter is dragged toward it
		_fx("land", e.x, e.y, .3, { "R": 92.0 })
		sfx.play("wave")
		if _hd(e.x, e.y) < 92 and h.rollT <= 0 and h.inv <= 0:
			h.pullT = .8; h.pullE = e; e.hc = 1.1                  # the pull itself is the attack: no bump while it drags
			burst(h.x, h.y, C_CYAN, 8, 40)
		endAct(e); e.rush = 1.6
	elif p == &"web":                                    # a web: no wound, but the feet stick
		_shot(e.x, e.y, e.dx * 115, e.dy * 115, 1.6, true)
		sfx.play("dash"); endAct(e); e.rush = 2.2
	elif p == &"burrow":                                 # up through the ground under the mark
		burst(e.x, e.y, C_BROWN, 12, 50)
		e.x = e.tx; e.y = e.ty; e.hc = .6                    # stepping off the mark is enough: no bump as it surfaces
		burst(e.x, e.y, C_BROWN, 18, 80); sfx.play("kill")
		_fx("land", e.x, e.y, .3, { "R": e.R })
		if _hd(e.x, e.y) < e.R - 3: hurt(e.dmg)
		endAct(e)
	elif p == &"howl":                                   # calls a squad
		for k in 3:
			var w := spawn("tin")
			w.x = clampX(e.x + randf() * 60 - 30); w.y = clampY(e.y + randf() * 60 - 30)
		sfx.play("boss"); endAct(e)
	elif p == &"meteor":                                 # fire falls on every mark
		for m: Vector2 in e.mt:
			_fx("bolt", m.x, m.y, .25); _fx("land", m.x, m.y, .3, { "R": 16.0 })
			burst(m.x, m.y, C_ORANGE, 8, 70)
			if _hd(m.x, m.y) < 13: hurt(e.dmg)
		sfx.play("fire"); endAct(e)
	elif p == &"pool":                                   # the marks stay scalding for a while
		for m: Vector2 in e.mt:
			pools.append({ "x": m.x, "y": m.y, "R": 17.0, "t": 5.0, "hc": 0.0, "steam": false })
		sfx.play("dash"); endAct(e)
	elif p == &"beam":                                   # a long ray along the marked line
		var BL: float = e.blen if e.blen > 0 else 280.0
		var u: float = clampf((h.x - e.x) * e.dx + (h.y - e.y) * e.dy, 0.0, BL)
		var qx: float = h.x - e.x - e.dx * u; var qy: float = h.y - e.y - e.dy * u
		if qx * qx + qy * qy < 49: hurt(e.dmg + 1)
		_fx("beam", e.x, e.y, .3, { "ux": e.dx, "uy": e.dy, "L": BL })
		sfx.play("wave"); endAct(e)
	elif p == &"blink":                                  # gone, and back beside the hunter in a ring of shots
		burst(e.x, e.y, C_PURPLE, 20, 80)
		e.x = e.tx; e.y = e.ty
		burst(e.x, e.y, C_PURPLE, 20, 80)
		var bn: int = 8 if e.boss else (e.novaN if e.novaN > 0 else 4)
		for i in bn:
			var a: float = float(i) / bn * TAU_W + (0.0 if e.boss else .785)
			_shot(e.x, e.y, cos(a) * 80, sin(a) * 80, 3.0 if e.boss else 1.2)
		sfx.play("roll"); endAct(e)
	elif p == &"volley":                                 # three fans, each aimed afresh
		for k in 3: later.append({ "t": k * .38, "e": e, "kind": "volley", "k": k, "a0": 0.0 })
		endAct(e)
	elif p == &"spiral":                                 # a turning stream of shots
		var a0: float = atan2(e.dy, e.dx)
		for k in 26: later.append({ "t": k * .07, "e": e, "kind": "spiral", "k": k, "a0": a0 })
		endAct(e)
	elif p == &"shoot" or p == &"nova":
		var n: int = (e.novaN if e.novaN > 0 else 10) if p == &"nova" else (5 if e.boss else (3 if e.dasher else 1))
		var a0: float = atan2(e.dy, e.dx)
		for i in n:
			var a: float = a0 + float(i) / n * TAU_W if p == &"nova" else a0 + (i - (n - 1) / 2.0) * .3
			_shot(e.x, e.y, cos(a) * 85, sin(a) * 85, 3.0)
		sfx.play("dash"); endAct(e)
	else:
		sfx.play("dash")
		e.st = &"dash"; e.dleft = e.dlen
		burst(e.x, e.y, C_ORANGE, 6, 40)

func _later_fire(l: Dictionary) -> void:
	var e: En = l.e
	var k: int = l.k
	if l.kind == "volley":
		var a0: float = atan2(h.y - e.y, h.x - e.x)
		for i in range(-2, 3):
			_shot(e.x, e.y, cos(a0 + i * .26) * 95, sin(a0 + i * .26) * 95, 3.0)
		sfx.play("dash")
	else:
		for o: float in [0.0, 3.1416]:
			var a: float = float(l.a0) + k * .42 + o
			_shot(e.x, e.y, cos(a) * 75, sin(a) * 75, 3.2)
		if k % 4 == 0: sfx.play("dash")

func endAct(e: En) -> void:
	e.st = &"rest"; e.stT = e.rest; e.dcd = e.cdA + randf() * e.cdB
	if e.type == &"snip" or (e.type == &"pend" and e.dasher):       # turns and strikes again
		if e.combo != 0: e.combo = 0
		else:
			e.combo = 1; e.stT = .25; e.dcd = 0
	if e.type == &"cog":                                            # the gear rolls back the way it came
		if e.combo != 0:
			e.combo = 0; e.has_lock = false
		else:
			e.combo = 1; e.stT = .3; e.dcd = 0; e.has_lock = true; e.lockx = -e.dx; e.locky = -e.dy
	e.mt = []; e.has_mt = false
	if e.boss:                                                      # each boss cycles through its own moves
		e.pk += 1
		e.pat = StringName(e.pats[e.pk % e.pats.size()])

func hurt(dmg: int) -> bool:
	if h.inv > 0 or h.rollT > 0: return false
	if randf() < h.block:                                           # the armour turned it
		sfx.play("hit"); burst(h.x, h.y, C_STEEL, 6, 40)
		_fx("spark", h.x, h.y - 4, .15, { "big": true })
		return true
	calm = 0; dom = 0
	sfx.play("hurt"); h.hp -= dmg; h.hurtT = .15; shake = .15; flash = .15
	burst(h.x, h.y, C_RED, 10)
	nums.append({ "x": h.x, "y": h.y - 16, "v": dmg, "t": .7, "c": C_RED, "big": false })
	hud.hp_hit()
	return true

func stageIntro() -> void:
	var T: Dictionary = STAGES[stage % 4]
	banner("제%d장 · %s" % [stage + 1, T.name])
	voice_tx = "태엽은 다시 감긴다. 이번에는 더 세게." if stage >= 4 and stage % 4 == 0 else String(T.voice)
	voiceT = 5.0

func pickType() -> String:
	if t > 20 and randf() < .3:
		var ro: Array = ROAM[stage % 4]
		return ro[randi() % ro.size()]
	var mix: Array = STAGES[stage % 4].mix
	var r := randf()
	if stage == 0 and t < 15: return "cog"
	var ex: Array = []
	for k in EXTRA[stage % 4]:
		if Meta.is_open("m:" + k): ex.append(k)
	if ex.size() > 0 and randf() < .12 + .1 * ex.size(): return ex[randi() % ex.size()]
	for m in mix:
		r -= float(m[1])
		if r < 0: return m[0]
	return mix[0][0]

func banner(tx: String) -> void:
	banner_tx = tx; bannerT = 2.2

func burst(x: float, y: float, col: Color, n: int, v: float = 50.0) -> void:
	for i in n:
		var a: float = randf() * 6.28; var s: float = 15 + randf() * v
		pt.append({ "x": x, "y": y, "vx": cos(a) * s, "vy": sin(a) * s, "l": .25 + randf() * .3, "c": col })

func _pt(x: float, y: float, vx: float, vy: float, l: float, c: Color) -> void:
	pt.append({ "x": x, "y": y, "vx": vx, "vy": vy, "l": l, "c": c })

func _gem(x: float, y: float, kind: int, v: float = 0.0, ph: float = 0.0, boss: bool = false) -> void:
	## kind: 0 experience shard, 1 heart, 2 chest, 3 item sack
	gems.append({ "x": x, "y": y, "kind": kind, "v": v, "ph": ph, "boss": boss, "pull": false, "done": false, "age": 0.0 })

func enemyFrame(e: En) -> Array:
	return e.frames[int(e.an * e.fps) % 2]

## a treasure chest: nobody knows what is inside until it is opened
func openChest() -> void:
	var r := randf()
	rs.chests += 1; sfx.play("lvl"); burst(h.x, h.y, C_GOLD, 18, 80)
	var tx := ""
	if r < .4:
		var v: int = 15 + int(randf() * 21)
		gold += v; tx = "금화 +%d" % v
	elif r < .6:
		h.xp += float(xpNeed(h.lvl)) * .5
		tx = "경험치 절반 충전"
	elif r < .75:
		h.hp = mini(h.mhp, h.hp + 4); tx = "체력 +4"
	elif r < .9 or h.st.is_empty():
		bonus += 1; tx = "카드 한 장 더"
	else:
		for st: Dictionary in h.st: st.cd = 0.0
		tx = "전략 스킬 재사용 완료"
	banner("보물 상자 · " + tx)

func dropItem(boss: bool) -> void:
	var it: Dictionary = Meta.roll_item(boss)
	if Meta.bag_full():
		gold += Data.item_sell(it)
		banner("가방이 가득 · %s → 금화 +%d" % [Data.item_name(it), Data.item_sell(it)])
	else:
		Meta.d.inv.append(it)
		banner("아이템 · " + Data.item_name(it))
	Meta.save(); sfx.play("lvl")

## a strategy skill's hit on one enemy
func zap(e: En, dmg: float, col: Color, big: bool = false) -> void:
	e.hp -= dmg; e.fl = .06
	nums.append({ "x": e.x, "y": e.y - e.r - 6, "v": maxi(1, int(round(dmg))), "t": .7 if big else .4, "c": col, "big": big })

func _strong(e: En) -> float: return (1e6 if e.boss else 0.0) + e.hp

## use a strategy skill toward d. Returns false when there is nothing to use it on (no cooldown is spent).
func cast(st: Dictionary, d: Vector2) -> bool:
	var pw: float = 1 + (int(st.lv) - 1) * .5
	var lvx: int = int(st.lv) - 1
	var k: String = st.k
	match k:
		"wave":
			h.waveN = 3; h.waveGap = 0; h.wux = d.x; h.wuy = d.y; h.wpow = pw
		"pillar":
			zones.append({ "k": k, "x": clampX(h.x + d.x * 42), "y": clampY(h.y + d.y * 42), "R": 24.0, "t": 6.0, "tick": 0.0, "pow": pw, "first": false })
			sfx.play("fire")
		"part":
			zones.append({ "k": k, "x": h.x, "y": h.y, "ux": d.x, "uy": d.y, "L": 210.0, "W": 24.0, "t": 3.0, "tick": 0.0, "pow": pw, "first": true })
			sfx.play("wave")
		"trumpet":
			for e: En in en:
				if e.st == &"spawn" or _hd(e.x, e.y) > 170: continue
				e.st = &"rest"; e.stT = (1.5 if e.boss else 3.0) * (1 + lvx * .2); e.z = 0
				zap(e, h.dmg * 2 * pw, C_GOLD)
			shots = []
			_fx("blast", h.x, h.y, .7, { "R": 170.0 }); sfx.play("horn")
		"sling":
			var tg: En = null
			var best := -1.0
			for e: En in en:
				if e.st == &"spawn" or _hd(e.x, e.y) > 260: continue
				var v := _strong(e)
				if v > best:
					best = v; tg = e
			if tg == null: return false
			stones.append({ "x": h.x, "y": h.y - 4, "tg": tg, "pow": pw, "dead": false })
			sfx.play("shoot")
		"wings":
			h.shade = 4 * (1 + lvx * .15); h.shadeT = 0; h.spow = pw
			sfx.play("lvl")
		"rod", "jar":                                                # a blow all round: the rod throws them back, the jar burns
			var R: float = 75.0 if k == "rod" else 70.0
			for e: En in en:
				var dx: float = e.x - h.x; var dy: float = e.y - h.y
				var dd: float = sqrt(dx * dx + dy * dy)
				if dd == 0.0: dd = 1.0
				if e.st == &"spawn" or dd > R + e.r: continue
				zap(e, h.dmg * (4 if k == "rod" else 8) * pw, C_WHITE if k == "rod" else C_ORANGE, true)
				if k == "rod" and not e.boss:
					e.kx += dx / dd * 430; e.ky += dy / dd * 430
					if e.st != &"leap":
						e.st = &"rest"; e.stT = .6
			_fx("blast", h.x, h.y, .45, { "R": R, "c": C_WHITE if k == "rod" else C_ORANGE })
			sfx.play("kill" if k == "rod" else "fire")
			if k == "jar":
				for i in 26:
					var a: float = randf() * 6.28; var r: float = randf() * R
					_pt(h.x + cos(a) * r, h.y + sin(a) * r, 0, -25, .3 + randf() * .4, C_GOLD if randf() < .5 else C_ORANGE)
		"pasture":
			zones.append({ "k": k, "x": h.x, "y": h.y, "R": 46.0, "t": 6.0, "tick": 0.0, "heal": 0.0, "pow": pw, "first": false })
			sfx.play("lvl")
		"flock":
			decoy = { "x": clampX(h.x + d.x * 34), "y": clampY(h.y + d.y * 34), "t": 5 * (1 + lvx * .15), "tick": 0.0, "pow": pw }
			sfx.play("hop")
		"five":
			var c: Array = en.filter(func(e: En) -> bool: return e.st != &"spawn" and _hd(e.x, e.y) < 260)
			c.sort_custom(func(a: En, b: En) -> bool: return _strong(a) > _strong(b))
			if c.is_empty(): return false
			for tg: En in c.slice(0, 5): stones.append({ "x": h.x, "y": h.y - 4, "tg": tg, "pow": pw * .35, "dead": false })
			sfx.play("shoot")
		"anoint":
			h.buffT = 6 * (1 + lvx * .15); sfx.play("lvl")
		"waters":
			slowT = 5 * (1 + lvx * .15); shots = []
			_fx("blast", h.x, h.y, .7, { "R": 170.0, "c": C_CYAN }); sfx.play("wave")
		"hail":
			hail = { "n": 10, "gap": 0.0, "pow": pw }; sfx.play("fire")
		"bush":
			bushes.append({ "x": clampX(h.x + d.x * 30), "y": clampY(h.y + d.y * 30), "t": 8.0, "cd": 0.0, "pow": pw })
			sfx.play("fire")
		"chariot":
			h.chr = { "ux": d.x, "uy": d.y, "left": 140.0, "x0": h.x, "y0": h.y, "hit": {}, "pow": pw }
			h.drawT = 0; sfx.play("dash")
		"coal":
			h.coal = int(round(12 * pw)); sfx.play("fire")
		"whirl":
			zones.append({ "k": k, "x": clampX(h.x + d.x * 55), "y": clampY(h.y + d.y * 55), "R": 62.0, "t": 4.0, "tick": 0.0, "pow": pw, "first": false })
			sfx.play("fire")
	burst(h.x, h.y, C_GOLD, 14, 70)
	rs.casts += 1
	return true

# =====================================================================================
# update
# =====================================================================================
func update(dt: float) -> void:
	if bonus > 0:                                                   # a gift from a chest: time to choose
		bonus -= 1; h.lvl += 1; h.need = xpNeed(h.lvl)
		openLevel(2)
		return
	# start bonus for the chapters skipped: the first PICKS are chosen by hand, the rest are dealt at random at once
	if pend > 0 and pendN < Meta.PICKS:
		pend -= 1; pendN += 1; h.lvl += 1; h.need = xpNeed(h.lvl)
		openLevel(1)
		return
	if pend > 0:
		var n := pend
		while pend > 0:
			h.lvl += 1
			var pool := _upg_pool()
			_apply(pool[randi() % pool.size()])
			pend -= 1
		h.need = xpNeed(h.lvl)
		banner("출발 보너스 %d개 자동 적용" % n); sfx.play("lvl")
	# fast forward: when the hunter is clearly on top (unhurt for a while, healthy, almost nothing near, no boss alive)
	# the chapter runs three times as fast, so waves and the boss arrive sooner. Any wound ends it at once.
	calm += dt
	var near := 0
	var boss_alive := false
	for e: En in en:
		if e.boss: boss_alive = true
		if e.st != &"spawn" and _hd(e.x, e.y) < 80: near += 1
	var top: bool = calm > 5 and h.lvl >= 3 and h.hp >= h.mhp * .7 and not boss_alive and near < 4 and en.size() < 30 and pend <= 0
	dom = clampf(dom + (dt if top else -2 * dt), 0.0, 3.0)
	var was := fast
	fast = dom >= (1 if was else 2)
	if fast and not was: sfx.play("lvl")
	t0r += dt                                                       # real seconds, untouched by fast forward
	var dt0 := dt
	if fast: dt *= 3
	t += dt
	spawnT -= dt
	if spawnT <= 0 and en.size() < 140:
		diff()
		spawnT = d_every
		var n := d_count
		for i in n:
			var ty := pickType()
			var a := spawn(ty)
			var pack: int = 2 if ty == "tin" else (3 if ty == "screw" else 0)
			for k in pack:                                          # soldiers and screws never come alone
				var b := spawn(ty)
				b.x = clampX(a.x + randf() * 28 - 14); b.y = clampY(a.y + randf() * 28 - 14)
	bossT -= dt
	dt = dt0
	if bossT <= 0:
		bossT = 60
		spawn("boss")
		banner("! %s !" % BOSSES[stage % 4].name); sfx.play("boss")
	if bannerT > 0: bannerT -= dt
	if voiceT > 0: voiceT -= dt
	if int(t / 60.0) != stage:
		stage = int(t / 60.0); fade = .5
		stageIntro(); sfx.play("lvl")
		Meta.d.clear = maxi(int(Meta.d.clear), stage)               # `stage` chapters are now behind the hunter
		if stage >= 5 and int(Meta.d.un) < Data.UNLOCK.size():
			voice_tx = "새로 열림 · " + Meta.un_name(Data.UNLOCK[int(Meta.d.un)])
			Meta.d.un = int(Meta.d.un) + 1
		Meta.save()                                                 # the road goes on
	fade -= dt
	if not later.is_empty():
		var keep: Array = []
		for l: Dictionary in later:
			l.t -= dt
			var le: En = l.e
			if l.t <= 0 and le.hp > 0: _later_fire(l)
			if l.t > 0 and le.hp > 0: keep.append(l)
		later = keep
	if not pools.is_empty():
		for q: Dictionary in pools:
			q.t -= dt; q.hc -= dt
			if q.hc <= 0 and _hd(q.x, q.y) < q.R and hurt(1): q.hc = .5
		pools = pools.filter(func(q: Dictionary) -> bool: return q.t > 0)
	if combo > 0:                                                   # the combo falls when no kill follows in time
		comboT -= dt
		if comboT <= 0: combo = 0
	slowT -= dt; h.buffT -= dt

	_hero(dt)
	_attacks(dt)
	_skills(dt)
	_enemies(dt)
	_after(dt)

	if h.hp <= 0:
		gameOver()
		return
	if h.xp >= h.need:
		h.xp -= h.need; h.lvl += 1; h.need = xpNeed(h.lvl)
		_fx("ring", h.x, h.y, .5); sfx.play("lvl")
		openLevel()

func _hero(dt: float) -> void:
	manual()
	_ai_prep()
	stopCd -= dt
	h.rollCd -= dt; h.inv -= dt; h.slowT -= dt; h.cd -= dt; h.shotT -= dt; h.hurtT -= dt
	if h.chr != null:                                              # the fire charge: a straight charge nothing can stop
		var c: Dictionary = h.chr
		var step: float = minf(c.left, 430 * dt)
		h.x = clampX(h.x + c.ux * step); h.y = clampY(h.y + c.uy * step); c.left -= step
		h.inv = maxf(h.inv, .2)
		for e: En in en:
			if e.st == &"spawn" or c.hit.has(e) or _hd(e.x, e.y) > 18 + e.r: continue
			c.hit[e] = true
			zap(e, h.dmg * 5 * c.pow, C_ORANGE, true)
		_pt(h.x, h.y + 4, -c.ux * 30, -20, .35, C_GOLD if randf() < .5 else C_ORANGE)
		if c.left <= 0:
			zones.append({ "k": "trail", "x": c.x0, "y": c.y0, "ux": c.ux, "uy": c.uy, "L": Vector2(h.x - c.x0, h.y - c.y0).length(), "t": 3.0, "tick": 0.0, "pow": c.pow, "first": false })
			h.chr = null
	if h.rollT > 0:
		h.rollT -= dt
		h.x = clampX(h.x + h.rdx * h.spd * 3 * dt); h.y = clampY(h.y + h.rdy * h.spd * 3 * dt)
		h.ax = h.rdx; h.ay = h.rdy; h.moving = true
		h.dustT -= dt
		if h.dustT <= 0:
			h.dustT = .05
			_fx("ghost", h.x, h.y + 3, .22, { "sp": view.roll_frame(int((1 - h.rollT / ROLL_T) * 8) % 4), "flip": h.rdx < 0 })
			_pt(h.x, h.y + 8, -h.rdx * 20, -8, .3, C_DUST)
	else:
		var mv: Vector2 = man if has_man else (ai() if auto else Vector2.ZERO)
		h.wx = mv.x; h.wy = mv.y                                    # where the hunter wants to go
		if h.drawT > 0:                                             # drawing the string: feet planted
			h.ax = 0; h.ay = 0
		else:
			var sm: float = 1.0 if has_man else 1 - exp(-12 * dt)
			h.ax += (mv.x - h.ax) * sm; h.ay += (mv.y - h.ay) * sm
		h.moving = sqrt(h.ax * h.ax + h.ay * h.ay) > .15
		var sp: float = h.spd * (.55 if h.slowT > 0 else 1.0)
		h.x = clampX(h.x + h.ax * sp * dt); h.y = clampY(h.y + h.ay * sp * dt)
		if h.pullT > 0:                                             # dragged by a magnet
			h.pullT -= dt
			var q: En = h.pullE
			if q != null and q.hp > 0:
				var qx: float = q.x - h.x; var qy: float = q.y - h.y
				var qd: float = sqrt(qx * qx + qy * qy)
				if qd > 12:
					h.x = clampX(h.x + qx / qd * 80 * dt); h.y = clampY(h.y + qy / qd * 80 * dt)
			else:
				h.pullT = 0; h.pullE = null
		if h.hopT > 0:
			h.hopT -= dt
			h.x = clampX(h.x + h.hdx * h.hopV * dt); h.y = clampY(h.y + h.hdy * h.hopV * dt)
		if h.moving:
			h.walk += dt * 10
			h.dustT -= dt
			if h.dustT <= 0:
				h.dustT = .2
				_pt(h.x - h.ax * 3, h.y + 9, -h.ax * 10, -6, .28, C_DUST)
		# roll: by hand, or by the auto pilot when a hit is about to land
		if h.hasRoll and h.rollCd <= 0:
			var dir := Vector2.ZERO
			if h.wantRoll: dir = man if has_man else (Vector2(h.ax, h.ay) if h.moving else Vector2(-1.0 if h.flip else 1.0, 0))
			elif auto and not has_man: dir = aiRoll()
			if dir != Vector2.ZERO:
				dir = dir.normalized()
				h.rdx = dir.x; h.rdy = dir.y; h.rollT = ROLL_T; h.rollCd = h.rollMax; h.dustT = 0; h.hopT = 0
				sfx.play("roll")
				burst(h.x, h.y + 8, C_DUST, 6, 30)
	h.wantRoll = false
	# strategy skill: only ever by hand. It goes where the player is steering, or where the crossbow points.
	for st: Dictionary in h.st: st.cd -= dt
	if h.want >= 0 and h.want < h.st.size() and h.st[h.want].cd <= 0:
		var st: Dictionary = h.st[h.want]
		if cast(st, man if has_man else Vector2(cos(h.aim), sin(h.aim))): st.cd = st.max
	h.want = -1
	if h.waveN > 0:                                                 # three waves, one after another, the same way
		h.waveGap -= dt
		if h.waveGap <= 0:
			h.waveN -= 1; h.waveGap = .3
			waves.append({ "x": h.x + h.wux * 8, "y": h.y + h.wuy * 8, "ux": h.wux, "uy": h.wuy, "tick": 0.0, "pow": h.wpow, "dead": false })
			sfx.play("wave"); burst(h.x, h.y, C_GOLD, 14, 70)
	if h.shade > 0:                                                 # behind the wind: nothing touches the hunter
		h.shade -= dt; h.inv = maxf(h.inv, .1)
		h.shadeT -= dt
		var tick: bool = h.shadeT <= 0
		if tick: h.shadeT = .3
		for e: En in en:
			if e.st == &"spawn" or e.st == &"leap": continue
			var dx: float = e.x - h.x; var dy: float = e.y - h.y
			var d: float = sqrt(dx * dx + dy * dy)
			if d == 0.0: d = 1.0
			var lim: float = 22 + e.r
			if d >= lim: continue
			if not e.boss:
				e.x = h.x + dx / d * lim; e.y = h.y + dy / d * lim
			if tick: zap(e, h.dmg * h.spow, C_WHITE)

func _attacks(dt: float) -> void:
	# aim + auto attack
	var tg: En = null
	var td: float = h.rng
	for e: En in en:
		if e.st == &"spawn": continue
		var d: float = sqrt((e.x - h.x) * (e.x - h.x) + (e.y - h.y) * (e.y - h.y)) - e.r
		if d < td:
			td = d; tg = e
	if tg != null:
		h.aim = atan2(tg.y - h.y, tg.x - h.x); h.flip = tg.x < h.x
	elif h.moving:
		h.aim = atan2(h.ay, h.ax)
		if absf(h.ax) > .2: h.flip = h.ax < 0
	var fire := false
	if h.drawT > 0:
		if h.rollT > 0 or tg == null: h.drawT = 0                   # a roll, or no target left, cancels the draw
		else:
			h.drawT -= dt
			if h.drawT <= 0: fire = true
	elif h.cd <= 0 and tg != null and h.rollT <= 0 and not (auto and not has_man and h.cd > -1 and danger(h.x, h.y, .15) > 200):   # the auto pilot does not plant its feet when a hit is close
		h.drawMax = clampf(h.rate * .28, .07, .13); h.drawT = h.drawMax
		sfx.play("draw")
	if fire:                                                        # the string is let go: free to move again at once
		h.drawT = 0; h.cd = maxf(.02, h.rate * (.625 if h.buffT > 0 else 1.0) - h.drawMax); h.shotT = .1
		sfx.play("shoot")
		h.ax = h.wx; h.ay = h.wy; h.moving = sqrt(h.ax * h.ax + h.ay * h.ay) > .15
		if h.moving and h.hop > 0:                                  # shot hop (passive card): every shot carries the hunter a short leap along the move direction
			var d: float = sqrt(h.ax * h.ax + h.ay * h.ay)
			var dist: float = minf(15.0, 34 * h.rate) * (1 + (h.hop - 1) * .25)
			h.hopT = HOP_T; h.hdx = h.ax / d; h.hdy = h.ay / d; h.hopV = dist / HOP_T
			sfx.play("hop")
			_pt(h.x - h.hdx * 3, h.y + 9, -h.hdx * 25, -4, .25, C_DUST)
			_pt(h.x + h.hdy * 3, h.y + 9, -h.hdx * 15, 4, .22, C_DUST)
		var mx: float = h.x + cos(h.aim) * 8; var my: float = h.y + 2 + sin(h.aim) * 8
		burst(mx, my, C_GOLD, 3, 25)
		for i in h.shots:
			var a: float = h.aim + (i - (h.shots - 1) / 2.0) * .16
			ar.append({ "x": mx, "y": my, "ux": cos(a), "uy": sin(a), "l": (h.rng + 30) / 230.0, "p": h.pierce, "hit": {}, "ex": h.coal > 0, "fire": false })
		if h.coal > 0: h.coal -= 1
	# bolts
	for a: Dictionary in ar:
		var ax: float = a.x + a.ux * 230 * dt
		var ay: float = a.y + a.uy * 230 * dt
		a.x = ax; a.y = ay; a.l -= dt
		var hitd: Dictionary = a.hit
		for e: En in en:
			if e.hp <= 0 or e.st == &"spawn": continue
			if absf(e.x - ax) < e.r + 2 and absf(e.y - ay) < e.r + 3:
				if hitd.has(e): continue
				var crit: bool = randf() < h.crit
				var dmg: float = h.dmg * (2 if crit else 1) * (2 if h.buffT > 0 else 1)
				hitd[e] = true; e.hp -= dmg; e.fl = .12
				if not e.boss and e.st != &"dash" and e.st != &"leap":
					var k: float = (150 if crit else 95) * h.kb
					e.kx += a.ux * k; e.ky += a.uy * k
				e.wob = .3; e.wdx = a.ux; e.wdy = a.uy              # the body shudders from the impact
				var sR: float = 22.0 if a.ex else (0.0 if a.fire else h.splash)   # a sling stone or a live coal also hurts what stands close by
				if sR > 0:
					for o: En in en:
						if o != e and o.hp > 0 and o.st != &"spawn" and Vector2(o.x - e.x, o.y - e.y).length() < sR + o.r:
							o.hp -= dmg * (.75 if a.ex else .5); o.fl = .1
					if a.ex:
						burst(e.x, e.y, C_ORANGE, 10, 80); _fx("land", e.x, e.y, .2, { "R": 22.0 })
				burst(ax, ay, C_GOLD if crit else C_WHITE, 7 if crit else 4, 70 if crit else 45)
				_fx("spark", ax, ay, .12, { "big": crit })
				nums.append({ "x": e.x, "y": e.y - e.r - 6, "v": maxi(1, int(round(dmg))), "t": .7 if crit else .5, "c": C_ORANGE if crit else NO_COL, "big": crit })
				var dead: bool = e.hp <= 0
				sfx.play("kill" if dead else ("crit" if crit else "hit"))
				if stopCd <= 0 and (crit or (e.boss and dead)):     # a short hit stop, on critical hits only
					stop = .12 if e.boss and dead else .03; stopCd = .3
				if e.boss and dead: shake = .2                      # the screen only shakes when a boss falls or the hunter is hurt
				var left: int = a.p
				a.p = left - 1
				if left <= 0:                                       # the bolt that stops here stays stuck for a moment
					if CI != 1:
						e.stuck.append({ "ox": (ax - e.x) * .5, "oy": (ay - e.y) * .5, "ux": a.ux, "uy": a.uy, "t": .7 })
						if e.stuck.size() > 3: e.stuck.pop_front()
					a.l = 0
					break
	if not ar.is_empty(): ar = ar.filter(func(a: Dictionary) -> bool: return a.l > 0)
	# boomerang blade: thrown at the nearest enemy, slows, turns and flies back to the hunter's hand
	if h.blade > 0:
		h.bladeT -= dt
		if h.bladeT <= 0:
			var bt: En = null
			var bd := 150.0
			for e: En in en:
				if e.st == &"spawn" or e.hp <= 0: continue
				var d: float = _hd(e.x, e.y)
				if d < bd:
					bd = d; bt = e
			if bt != null:
				h.bladeT = 2.4
				var a0: float = atan2(bt.y - h.y, bt.x - h.x)
				sfx.play("roll")
				for i in h.blade:
					var a: float = a0 + (i - (h.blade - 1) / 2.0) * .5
					blades.append({ "x": h.x, "y": h.y, "ux": cos(a), "uy": sin(a), "t": 0.0, "back": false, "hit": {}, "done": false })
			else: h.bladeT = .3
		var bdmg: float = h.dmg * 1.5 * (1 + (h.blade - 1) * .25)
		for b: Dictionary in blades:
			b.t += dt
			if not b.back:
				var v: float = 230 * maxf(0.0, 1 - b.t / .55)
				b.x += b.ux * v * dt; b.y += b.uy * v * dt
				if b.t >= .55:
					b.back = true; b.hit.clear()
			else:
				var dx: float = h.x - b.x; var dy: float = h.y - b.y
				var d: float = sqrt(dx * dx + dy * dy)
				if d == 0.0: d = 1.0
				var v: float = minf(300.0, 90 + (b.t - .55) * 420)
				b.x += dx / d * v * dt; b.y += dy / d * v * dt
				if d < 8: b.done = true
			var bh: Dictionary = b.hit
			for e: En in en:
				if e.st == &"spawn" or e.hp <= 0 or bh.has(e) or Vector2(e.x - b.x, e.y - b.y).length() > e.r + 7: continue
				bh[e] = true
				zap(e, bdmg, C_WHITE); burst(e.x, e.y, C_WHITE, 3, 30); sfx.play("hit")
		blades = blades.filter(func(b: Dictionary) -> bool: return not b.done and b.t < 4)
	# pillars of fire that circle the hunter
	if h.orbit > 0:
		h.orbA += dt * 2.4
		var n: int = h.orbit + 1
		var odmg: float = h.dmg * .8 * (1 + (h.orbit - 1) * .25)
		for i in n:
			var a: float = h.orbA + float(i) / n * TAU_W
			var px: float = h.x + cos(a) * 36; var py: float = h.y + sin(a) * 30
			for e: En in en:
				if e.st == &"spawn" or e.hp <= 0 or e.ob > t0r or absf(e.x - px) > e.r + 8: continue
				if Vector2(e.x - px, e.y - py).length() > e.r + 8: continue
				e.ob = t0r + .45
				zap(e, odmg, C_ORANGE); burst(e.x, e.y, C_ORANGE, 3, 30)

func _skills(dt: float) -> void:
	# the shock wave does not pass through: it carries everything in its way to the wall, hurting as it goes
	if not waves.is_empty():
		for w: Dictionary in waves:
			var step: float = 150 * dt
			var pw: float = w.pow
			var wux: float = w.ux; var wuy: float = w.uy
			w.x += wux * step; w.y += wuy * step
			var wx: float = w.x; var wy: float = w.y
			w.tick -= dt
			var tick: bool = w.tick <= 0
			if tick: w.tick = .15
			var end: bool = wx < WALL + 8 or wx > A - WALL - 8 or wy < WALL + 8 or wy > A - WALL - 8
			for e: En in en:
				if e.st == &"spawn" or e.hp <= 0: continue
				var dx: float = e.x - wx; var dy: float = e.y - wy
				var along: float = dx * wux + dy * wuy
				var perp: float = absf(dy * wux - dx * wuy)
				if perp > 28 + e.r or along < -10 or along > 14 + e.r: continue
				var push: float = maxf(step, 5 - along) * (.45 if e.boss else 1.0)
				e.x += wux * push; e.y += wuy * push; e.fl = .06
				if not e.boss:                                      # swept off its feet: any move is cancelled
					e.st = &"rest"; e.stT = .35; e.z = 0; e.kx = 0; e.ky = 0
				if tick or end:
					var dmg: float = h.dmg * (2.5 if end else .9) * pw
					e.hp -= dmg
					nums.append({ "x": e.x, "y": e.y - e.r - 6, "v": maxi(1, int(round(dmg))), "t": .7 if end else .4, "c": C_ORANGE if end else C_GOLD, "big": end })
					if end:
						burst(e.x, e.y, C_GOLD, 8, 70); e.wob = .3; e.wdx = wux; e.wdy = wuy
			if randf() < .6:
				_pt(wx - wuy * (randf() * 56 - 28), wy + wux * (randf() * 56 - 28), -wux * 30, -wuy * 30, .3, C_GOLD)
			if end:
				w.dead = true; sfx.play("kill"); shake = .12
				for i in range(-24, 25, 8): burst(wx - wuy * i, wy + wux * i, C_WHITE, 3, 60)
		waves = waves.filter(func(w: Dictionary) -> bool: return not w.dead)
	for z: Dictionary in zones:
		z.t -= dt
		z.tick -= dt
		var tick: bool = z.tick <= 0
		if tick: z.tick = .25
		var zk: String = z.k
		var zx: float = z.x; var zy: float = z.y; var zp: float = z.pow
		for e: En in en:
			if e.st == &"spawn" or e.hp <= 0: continue
			var dx: float = e.x - zx; var dy: float = e.y - zy
			if zk == "part":                                        # the parted road: thrown to either side, and kept there
				var along: float = dx * z.ux + dy * z.uy
				var side: float = dy * z.ux - dx * z.uy
				if along < -6 or along > z.L or absf(side) > z.W + e.r: continue
				var sg: float = 1.0 if side >= 0 else -1.0
				var push: float = (z.W + e.r - absf(side)) * (.3 if e.boss else 1.0)
				if e.st != &"leap":
					e.x -= z.uy * sg * push; e.y += z.ux * sg * push
					if e.st == &"dash" and not e.boss: endAct(e)
				if z.first:
					zap(e, h.dmg * 3 * zp, C_CYAN, true)
					if not e.boss:
						e.st = &"rest"; e.stT = .8
				elif tick: zap(e, h.dmg * .8 * zp, C_CYAN)
				continue
			if zk == "trail":                                       # the burning road the charge left
				var u: float = clampf(dx * z.ux + dy * z.uy, 0.0, z.L)
				var qx: float = dx - z.ux * u; var qy: float = dy - z.uy * u
				if tick and qx * qx + qy * qy < (12 + e.r) * (12 + e.r): zap(e, h.dmg * zp, C_ORANGE)
				continue
			var d: float = sqrt(dx * dx + dy * dy)
			if d == 0.0: d = 1.0
			var lim: float = z.R + e.r
			if d >= lim: continue
			if zk == "pillar":                                      # nothing walks through the pillar of fire
				if not e.boss and e.st != &"leap":
					e.x = zx + dx / d * lim; e.y = zy + dy / d * lim
					if e.st == &"dash": endAct(e)
				if tick: zap(e, h.dmg * 1.5 * zp, C_ORANGE)
			elif zk == "pasture":
				e.sl = .2
				if tick: zap(e, h.dmg * .6 * zp, C_LIME)
			elif zk == "whirl":                                     # drawn in to the middle and burned
				if not e.boss and e.st != &"leap" and d > 6:
					e.x -= dx / d * 75 * dt; e.y -= dy / d * 75 * dt
					if e.st == &"dash": endAct(e)
				if tick: zap(e, h.dmg * 1.2 * zp, C_ORANGE)
		z.first = false
		if zk == "pillar":
			for q: Dictionary in shots:
				if Vector2(q.x - zx, q.y - zy).length() < z.R:
					q.l = 0; burst(q.x, q.y, C_ORANGE, 3, 25)
			if randf() < .5: _pt(zx + randf() * 16 - 8, zy - randf() * 30, randf() * 10 - 5, -30, .35, C_GOLD if randf() < .5 else C_ORANGE)
		if zk == "pasture" and _hd(zx, zy) < z.R:
			z.heal -= dt
			if z.heal <= 0:
				z.heal = 1.0
				if h.hp < h.mhp:
					h.hp += 1
					nums.append({ "x": h.x, "y": h.y - 16, "v": 1, "t": .6, "c": C_LIME, "big": false })
	if decoy != null:                                               # the decoy doll: the enemies turn on it
		var dc: Dictionary = decoy
		dc.tick -= dt
		if dc.tick <= 0:
			dc.tick = .3
			for e: En in en:
				if e.st != &"spawn" and Vector2(e.x - dc.x, e.y - dc.y).length() < 20 + e.r: zap(e, h.dmg * .7 * dc.pow, C_WHITE)
		dc.t -= dt
		if dc.t <= 0:
			burst(dc.x, dc.y, C_WHITE, 10, 40); decoy = null
	if not bushes.is_empty():
		for b: Dictionary in bushes:                                # the fire turret shoots by itself
			b.t -= dt
			b.cd -= dt
			if b.cd > 0: continue
			var tg: En = null
			var bd := 115.0
			for e: En in en:
				if e.st == &"spawn": continue
				var q: float = Vector2(e.x - b.x, e.y - b.y).length()
				if q < bd:
					bd = q; tg = e
			if tg == null: continue
			if bd == 0.0: bd = 1.0
			b.cd = .35 / b.pow
			ar.append({ "x": b.x, "y": b.y - 6, "ux": (tg.x - b.x) / bd, "uy": (tg.y - b.y + 6) / bd, "l": .6, "p": 0, "hit": {}, "ex": false, "fire": true })
		bushes = bushes.filter(func(b: Dictionary) -> bool: return b.t > 0)
	if hail != null:                                                # fire from the sky, ten times
		var hl: Dictionary = hail
		hl.gap -= dt
		if hl.gap <= 0:
			var c: Array = en.filter(func(e: En) -> bool: return e.st != &"spawn" and _hd(e.x, e.y) < 230)
			hl.gap = .22
			if not c.is_empty():
				var tg: En = c[randi() % c.size()]
				zap(tg, h.dmg * 6 * hl.pow, C_ORANGE, true)
				for o: En in c:
					if o != tg and Vector2(o.x - tg.x, o.y - tg.y).length() < 20 + o.r: zap(o, h.dmg * 3 * hl.pow, C_GOLD)
				_fx("bolt", tg.x, tg.y, .2); burst(tg.x, tg.y, C_ORANGE, 8, 70); sfx.play("fire")
			hl.n -= 1
			if hl.n <= 0: hail = null
	if not zones.is_empty(): zones = zones.filter(func(z: Dictionary) -> bool: return z.t > 0)
	if not stones.is_empty():
		for q: Dictionary in stones:                                # the steel shot: one stone, one mark
			var e: En = q.tg
			if e.hp <= 0 or not en.has(e):
				q.dead = true
				continue
			var dx: float = e.x - q.x; var dy: float = e.y - q.y
			var d: float = sqrt(dx * dx + dy * dy)
			if d == 0.0: d = 1.0
			var step: float = 320 * dt
			if d > step + e.r:
				q.x += dx / d * step; q.y += dy / d * step
				_pt(q.x, q.y, 0, 0, .15, C_WHITE)
				continue
			q.dead = true
			zap(e, h.dmg * 30 * q.pow, C_ORANGE, true)
			e.st = &"rest"; e.stT = 1.0 if e.boss else 1.8; e.z = 0; e.wob = .3; e.wdx = dx / d; e.wdy = dy / d
			for o: En in en:
				if o != e and o.st != &"spawn" and Vector2(o.x - e.x, o.y - e.y).length() < 24 + o.r: zap(o, h.dmg * 6 * q.pow, C_GOLD)
			burst(e.x, e.y, C_WHITE, 16, 90); _fx("spark", e.x, e.y, .25, { "big": true })
			sfx.play("crit"); sfx.play("kill")
		stones = stones.filter(func(q: Dictionary) -> bool: return not q.dead)

func _enemies(dt: float) -> void:
	var damp: float = pow(.002, dt)
	var dc = decoy
	var slow_all: bool = slowT > 0
	var count := en.size()
	for idx in count:
		var e: En = en[idx]
		e.fl -= dt; e.an += dt; e.wob -= dt
		if not e.stuck.is_empty():
			for b: Dictionary in e.stuck: b.t -= dt
			if e.stuck[0].t <= 0: e.stuck.pop_front()
		var st := e.st
		if st == &"spawn":
			e.stT -= dt
			if e.stT <= 0: e.st = &"chase"
			continue
		var Tx: float = h.x; var Ty: float = h.y                    # the decoy draws them off
		if dc != null and not e.boss and Vector2(dc.x - e.x, dc.y - e.y).length() < 190:
			Tx = dc.x; Ty = dc.y
		var dx: float = Tx - e.x; var dy: float = Ty - e.y
		var d: float = sqrt(dx * dx + dy * dy)
		if d == 0.0: d = 1.0
		var nx: float = dx / d; var ny: float = dy / d
		if e.sl > 0: e.sl -= dt
		if st == &"chase":
			var vx: float = nx; var vy: float = ny
			var f: float = .4 if e.sl > 0 or slow_all else 1.0
			var ty := e.type
			if ty == &"drone":                                      # circles at mid range; plain ones dive in now and then
				if not e.dasher:
					e.diveT -= dt
					if e.diveT <= 0:
						e.dive = not e.dive; e.diveT = 1.1 if e.dive else 2.5 + randf() * 2
				var pull: float = 1.0 if e.dive else clampf((d - 58) / 25.0, -1.0, 1.0)
				var side: float = .2 if e.dive else .9
				vx = nx * pull - ny * e.sg * side; vy = ny * pull + nx * e.sg * side
			elif ty == &"turret" or ty == &"lamp" or ty == &"organ":   # keeps its distance and strafes
				var p: float = 1.0 if d > 105 else (-.8 if d < 80 else 0.0)
				var side: float = .3 if p != 0.0 else .6
				vx = nx * p - ny * e.sg * side; vy = ny * p + nx * e.sg * side
			elif ty == &"snip":                                     # sidles left and right
				var w: float = .8 if sin(e.an * 3) > 0 else -.8
				vx = nx * .7 - ny * w; vy = ny * .7 + nx * w
			elif ty == &"screw":                                    # spirals in
				if d > 26:
					vx = nx * .55 - ny * e.sg * 1.2; vy = ny * .55 + nx * e.sg * 1.2
			elif ty == &"knight":                                   # prowls
				var pull: float = clampf((d - 105) / 25.0, -1.0, 1.0)
				vx = nx * pull - ny * e.sg * .8; vy = ny * pull + nx * e.sg * .8
			elif ty == &"claw":                                     # goes for the shards on the ground, not for the hunter
				e.gT -= dt
				if e.gT <= 0:
					e.gT = .4; e.tg = null
					var bd := 170.0
					for g: Dictionary in gems:
						if g.kind != 0 or g.pull or g.done: continue
						var q: float = Vector2(g.x - e.x, g.y - e.y).length()
						if q < bd:
							bd = q; e.tg = g
				if e.tg != null and not e.tg.done and not e.tg.pull:
					var gx: float = e.tg.x - e.x; var gy: float = e.tg.y - e.y
					var q: float = sqrt(gx * gx + gy * gy)
					if q == 0.0: q = 1.0
					vx = gx / q; vy = gy / q
					if q < 5:
						e.tg.done = true; e.loot += float(e.tg.v); e.tg = null
				else:
					var pull: float = clampf((d - 70) / 25.0, -1.0, 1.0)
					vx = nx * pull - ny * e.sg * .9; vy = ny * pull + nx * e.sg * .9
			elif ty == &"pend":                                     # weaves, slow then quick
				var w: float = sin(e.an * 4) * .9
				vx += -ny * w; vy += nx * w
				f *= .6 + .7 * absf(sin(e.an * 2))
			if e.buf > 0:                                           # a barrel organ is playing nearby
				e.buf -= dt; f *= 1.45
			if e.rush > 0:                                          # runs at a hunter who is caught
				e.rush -= dt
				if h.slowT > 0 or h.pullT > 0: f *= 2
			if ty == &"organ":
				e.gT -= dt
				if e.gT <= 0:
					e.gT = .25
					for o: En in en:
						if o != e and o.type != &"organ" and absf(o.x - e.x) < 62 and Vector2(o.x - e.x, o.y - e.y).length() < 62: o.buf = .4
			e.x += vx * e.spd * f * dt; e.y += vy * e.spd * f * dt
			if e.dasher or e.ranged or e.always:
				e.dcd -= dt
				if e.dcd <= 0:
					var p := e.pat
					var reach: float = e.reach
					if reach <= 0: reach = 240.0 if (p != &"lane" and p != &"leap" and p != &"shoot" and p != &"swoop") else (e.dlen * 1.1 if p == &"leap" else e.dlen * .85)
					if not e.boss and _is_mark(p) and _marks_now() >= (2 if stage < 4 else 3):
						e.dcd = .35 + randf() * .3              # wait for a turn
					elif e.has_lock or (d > e.near and d < reach):
						e.st = &"aim"; e.stT = e.wind; e.dx = nx; e.dy = ny
						if e.has_lock:
							e.dx = e.lockx; e.dy = e.locky; e.stT = .45
						aimLeap(e); sfx.play("warn")
		elif st == &"aim":
			e.stT -= dt
			if e.stT > .3 and not e.has_lock:                       # the path locks for the last 0.3 s
				e.dx = nx; e.dy = ny; aimLeap(e)
			if e.stT <= 0: act(e)
		elif st == &"dash":
			var step: float = minf(e.dleft, e.dlen / e.dashT * dt)
			e.x += e.dx * step; e.y += e.dy * step; e.dleft -= step
			if e.type == &"loco":
				e.pd += step
				if e.pd > 30:
					e.pd = 0
					pools.append({ "x": e.x - e.dx * 8, "y": e.y - e.dy * 8, "R": 10.0, "t": 2.2, "hc": .35, "steam": true })
			e.gT -= dt
			if e.gT <= 0:
				e.gT = .03
				_fx("ghost", e.x, e.y, .2, { "sp": enemyFrame(e), "flip": e.dx < 0 })
			var out: bool = e.x < WALL + 4 or e.x > A - WALL - 4 or e.y < WALL + 4 or e.y > A - WALL - 4
			if e.dleft <= 0 or out: endAct(e)
		elif st == &"leap":
			e.stT -= dt
			var p: float = minf(1.0, 1 - e.stT / .38)
			e.x = e.sx0 + (e.tx - e.sx0) * p; e.y = e.sy0 + (e.ty - e.sy0) * p
			e.z = sin(p * PI) * (26 if e.boss else 16)
			if e.stT <= 0:
				e.z = 0
				burst(e.x, e.y + 4, C_DUST, 24 if e.boss else 10, 60); sfx.play("kill")
				if e.boss: shake = .15
				_fx("land", e.x, e.y, .25, { "R": e.R })
				if _hd(e.x, e.y) < e.R - 3: hurt(e.dmg)
				if e.type == &"spring" and e.dasher:
					for i in 4:
						var a: float = i * 1.5708 + .785
						_shot(e.x, e.y, cos(a) * 80, sin(a) * 80, 1.0)
				if e.type == &"hammer":                             # the slam: feet freeze nearby
					_fx("land", e.x, e.y, .4, { "R": e.R + 30 }); sfx.play("boss")
					if _hd(e.x, e.y) < e.R + 45 and h.inv <= 0 and h.rollT <= 0: h.slowT = 1.5
				endAct(e)
		else:
			e.stT -= dt
			if e.stT <= 0: e.st = &"chase"
		if e.st != &"dash" and e.st != &"leap":
			e.x += e.kx * dt; e.y += e.ky * dt
		e.kx *= damp; e.ky *= damp
		e.x = clampf(e.x, WALL + 3, A - WALL - 3); e.y = clampf(e.y, WALL + 3, A - WALL - 3)
		e.hc -= dt
		if e.st != &"leap" and e.hc <= 0 and absf(h.x - e.x) < e.r + 4 and _hd(e.x, e.y) < e.r + 4 and hurt(e.dmg): e.hc = .6
	for s: Dictionary in shots:
		s.x += s.vx * dt; s.y += s.vy * dt; s.l -= dt
		var sx: float = s.x; var sy: float = s.y
		var near: bool = absf(h.x - sx) < 8 and absf(h.y - sy - 2) < 8
		if s.web:
			if near and Vector2(h.x - sx, h.y - sy - 2).length() < 7 and h.inv <= 0 and h.rollT <= 0:
				s.l = 0; h.slowT = maxf(h.slowT, 2.0); sfx.play("hit"); burst(h.x, h.y, C_WHITE, 8, 40)
		elif near and Vector2(h.x - sx, h.y - sy - 2).length() < 6 and hurt(1): s.l = 0
		if sx < WALL or sx > A - WALL or sy < WALL or sy > A - WALL:
			s.l = 0; burst(sx, sy, C_ORANGE, 3, 25)
	if not shots.is_empty(): shots = shots.filter(func(s: Dictionary) -> bool: return s.l > 0)
	_separate()

## enemies do not stand inside each other (bosses do not give way)
func _separate() -> void:
	var live: Array[En] = []
	var px := PackedFloat64Array(); var py := PackedFloat64Array(); var pr := PackedFloat64Array(); var pb := PackedByteArray()
	for e: En in en:
		if e.st == &"spawn" or e.st == &"dash" or e.st == &"leap": continue
		live.append(e); px.append(e.x); py.append(e.y); pr.append(e.r); pb.append(1 if e.boss else 0)
	var n := live.size()
	var moved := false
	for i in n:
		var ar_: float = pr[i]
		for j in range(i + 1, n):
			var dx: float = px[j] - px[i]
			var rr: float = ar_ + pr[j]
			if dx >= rr or dx <= -rr: continue
			var dy: float = py[j] - py[i]
			if dy >= rr or dy <= -rr: continue
			var d: float = sqrt(dx * dx + dy * dy)
			if d == 0.0: d = .01
			if d >= rr: continue
			var p: float = (rr - d) / 2
			var ux: float = dx / d; var uy: float = dy / d
			var wa: float = 0.0 if pb[i] == 1 else (2.0 if pb[j] == 1 else 1.0)
			var wb: float = 0.0 if pb[j] == 1 else (2.0 if pb[i] == 1 else 1.0)
			px[i] -= ux * p * wa; py[i] -= uy * p * wa
			px[j] += ux * p * wb; py[j] += uy * p * wb
			moved = true
	if moved:
		for i in n:
			var e := live[i]
			e.x = px[i]; e.y = py[i]

func _after(dt: float) -> void:
	var any_dead := false
	var count := en.size()
	for idx in count:
		var e: En = en[idx]
		if e.hp > 0: continue
		any_dead = true
		kills += 1; gold += 25 if e.boss else (2 if e.dasher else 1)
		if e.boss: rs.boss += 1
		elif e.dasher: rs.elite += 1
		combo += 1; comboT = 3.0
		if combo > comboMax: comboMax = combo
		if combo % 25 == 0:
			gold += 5; sfx.play("lvl")
			nums.append({ "x": h.x, "y": h.y - 22, "v": 5, "t": .8, "c": C_GOLD, "big": true })
			hud.combo_pop()
		if e.boss or (e.dasher and randf() < .1): _gem(e.x - 6, e.y + 4, 2)
		var col: Color = C_ORANGE if e.dasher and not e.boss else (C_GOLD if e.boss else [Color("e0a458"), Color("94b0c2"), C_STEEL][int(e.ph * 3) % 3])   # brass and iron scrap
		burst(e.x, e.y, col, 46 if e.boss else 9)
		_fx("die", e.x, e.y, .22, { "sp": enemyFrame(e), "flip": e.x > h.x })
		if e.boss:
			for i in 12: _gem(e.x + (randf() - .5) * 40, e.y + (randf() - .5) * 40, 0, 3, randf() * 6)
			_gem(e.x - 10, e.y - 6, 3, 0, 0, true)
		else:
			if not e.is_self: _gem(e.x, e.y, 0, (e.xp + 1 if e.dasher else e.xp) + e.loot, randf() * 6)
			if e.type == &"doll":
				for o: float in [-5.0, 5.0]:
					var b := spawn("dollmini")
					b.x = clampX(e.x + o); b.y = clampY(e.y + 2); b.st = &"rest"; b.stT = .25; b.kx = o * 14
			if randf() < .007: _gem(e.x + 5, e.y, 1)
			if randf() < (.07 if e.dasher else .006): _gem(e.x - 5, e.y + 3, 3)
	if any_dead: en = en.filter(func(e: En) -> bool: return e.hp > 0)

	var any_done := false
	for g: Dictionary in gems:
		if g.done:
			any_done = true
			continue
		var dx: float = h.x - g.x; var dy: float = h.y - g.y
		var d: float = sqrt(dx * dx + dy * dy)
		if d == 0.0: d = 1.0
		g.age += dt
		if d < h.magnet or g.pull or (int(g.kind) == 0 and g.age > .35):   # light shards come by themselves, from any distance
			g.pull = true
			var gs: float = minf(520.0, 170.0 + maxf(0.0, g.age - .35) * 260.0) if int(g.kind) == 0 else 170.0
			var stp: float = minf(d, gs * dt)
			g.x += dx / d * stp; g.y += dy / d * stp
		if d < 7:
			g.done = true; any_done = true
			match int(g.kind):
				1:
					h.hp = mini(h.mhp, h.hp + 2); burst(h.x, h.y, C_RED, 5, 30)
				2: openChest()
				3: dropItem(g.boss)
				_:
					rs.gems += 1; sfx.play("gem"); h.xp += float(g.v) * h.xpB
					_pt(h.x, h.y - 8, 0, -30, .25, C_CYAN)
	if any_done: gems = gems.filter(func(g: Dictionary) -> bool: return not g.done)
	if gems.size() > 400: gems = gems.slice(gems.size() - 400)

	if not pt.is_empty():
		var dead := false
		for p: Dictionary in pt:
			p.x += p.vx * dt; p.y += p.vy * dt; p.vx *= .92; p.vy *= .92; p.l -= dt
			if p.l <= 0: dead = true
		if dead: pt = pt.filter(func(p: Dictionary) -> bool: return p.l > 0)
	if not fx.is_empty():
		for f: Dictionary in fx: f.t -= dt
		fx = fx.filter(func(f: Dictionary) -> bool: return f.t > 0)
	if not nums.is_empty():
		for n: Dictionary in nums:
			n.t -= dt; n.y -= 18 * dt
		nums = nums.filter(func(n: Dictionary) -> bool: return n.t > 0)
	shake -= dt; flash -= dt

# =====================================================================================
# the end of a hunt (web: gameOver)
# =====================================================================================
func gameOver() -> void:
	state = "over"
	joy = null
	if t > Meta.best: Meta.best = t
	var earned: int = gold + int(floor((t - t0) / 5.0))
	var lines: Array[String] = []
	var ms: Dictionary = Meta.d.s
	ms.hunts = int(ms.get("hunts", 0)) + 1
	ms.kills = int(ms.get("kills", 0)) + kills
	ms.elite = int(ms.get("elite", 0)) + int(rs.elite)
	ms.boss = int(ms.get("boss", 0)) + int(rs.boss)
	ms.chests = int(ms.get("chests", 0)) + int(rs.chests)
	ms.combo = maxi(int(ms.get("combo", 0)), comboMax)
	ms.ch = maxi(int(ms.get("ch", 0)), stage)
	if not (ms.get("cls") is Dictionary): ms.cls = {}
	ms.cls[CLS.k] = 1
	if Meta.d.day != Meta.day_key(0):                               # the first hunt of the day pays double
		Meta.d.streak = int(Meta.d.streak) + 1 if Meta.d.day == Meta.day_key(-1) else 1
		Meta.d.day = Meta.day_key(0)
		var m: float = 2 + minf(.5, (int(Meta.d.streak) - 1) * .1)
		earned = int(round(earned * m))
		lines.append("오늘의 보너스 · 금화 %s배 (연속 %d일)" % [("%d" % int(m)) if is_equal_approx(m, round(m)) else ("%.1f" % m), int(Meta.d.streak)])
	var run := { "kills": kills, "elite": int(rs.elite), "boss": int(rs.boss), "chests": int(rs.chests), "combo": comboMax, "casts": int(rs.casts), "gems": int(rs.gems), "ch": stage }
	Meta.norm_quests()
	for i in Meta.d.q.size():
		var q: Dictionary = Meta.d.q[i]
		var d: Dictionary = Meta.QDEF[q.id]
		q.p = maxi(int(q.p), int(run[d.s])) if d.get("max", false) else int(q.p) + int(run[d.s])
		if int(q.p) >= int(d.g):
			earned += int(d.r)
			lines.append("임무 완료 · %s +%d" % [d.n, int(d.r)])
			Meta.d.q[i] = Meta.new_quest()
	for a: Dictionary in Meta.ACH:
		if not Meta.ach_got(a.id) and Meta.ach_done(a.id):
			Meta.d.a[a.id] = 1
			earned += int(a.r)
			lines.append("업적 · %s +%d" % [a.n, int(a.r)])
	Meta.d.gold = int(Meta.d.gold) + earned
	Meta.save()
	over_info = { "time": Meta.fmt(t), "kills": kills, "lvl": h.lvl, "best": Meta.fmt(Meta.best), "combo": comboMax, "gold": earned, "lines": lines }
	hud.refresh()
	hud.open_overlay("over")
