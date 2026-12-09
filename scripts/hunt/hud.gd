extends CanvasLayer
## Everything drawn over the hunt (web: #hud and the level-up / pause / result overlays).
## Laid out by hand in UI units; the whole layer is scaled by an integer U so the pixel font stays crisp.

const Btn := preload("res://scripts/hunt/btn.gd")

const INK := Color("1a1c2c")
const PAPER := Color("f4f4f4")
const GOLD := Color("ffcd75")
const RED := Color("b13e53")
const GREEN := Color("38b764")
const BLUE := Color("41a6f6")
const CYAN := Color("73eff7")
const NAVY := Color("29366f")
const GREY := Color("566c86")
const PURPLE := Color("5d275d")
const ORANGE := Color("ef7d57")
const DIM := Color("b9c4d8")
const QUIET := Color("d5dcea")
const DARK := Color(15 / 255.0, 16 / 255.0, 28 / 255.0, .72)
## The four kinds of level-up card. Art: assets/ui/ui_*_<art>.png (tools/make_card_art.py).
## plate = lower half, upper = behind the medallion, band = the name plate, line = its edges, num = figures in the effect text, glow = outline and light.
const CARD_LOOK := {
	"": { "art": "common", "plate": Color("171b33"), "upper": Color("222a52"), "band": Color("0f1226"), "line": Color("566c86"), "name": Color("f4f4f4"), "desc": Color("b9c4d8"), "num": Color("ffcd75"), "glow": Color("ffcd75"), "tagfg": Color("1a1c2c"), "special": false },
	"rare": { "art": "rare", "plate": Color("2a1438"), "upper": Color("4a2262"), "band": Color("1b0c27"), "line": Color("c8862e"), "name": Color("fff1b8"), "desc": Color("ffcd75"), "num": Color("ffffff"), "glow": Color("ffcd75"), "tagfg": Color("3b1d0a"), "special": true },
	"passive": { "art": "passive", "plate": Color("0e2437"), "upper": Color("17425c"), "band": Color("091a29"), "line": Color("3b9ab0"), "name": Color("ffffff"), "desc": Color("a6f3f7"), "num": Color("ffffff"), "glow": Color("73eff7"), "tagfg": Color("0b2a3a"), "special": true },
	"strat": { "art": "strat", "plate": Color("2b1a0e"), "upper": Color("5c3c17"), "band": Color("1d1107"), "line": Color("b0483c"), "name": Color("ffffff"), "desc": Color("ffd9b0"), "num": Color("ffcd75"), "glow": Color("ef7d57"), "tagfg": Color("f4f4f4"), "special": true },
}
const MEDAL := { "l": { "box": 90.0, "tex": 104.0, "gear": 94.0, "isc": 3 }, "s": { "box": 62.0, "tex": 74.0, "gear": 66.0, "isc": 2 } }
const ENTER_MS := 200          ## a card's entrance
const ENTER_GAP := 70          ## between one card's entrance and the next
const GHOST_MS := 320          ## the chosen card lingers this long over the hunt

var g
var U := 1.0
var uw := 1280.0
var uh := 720.0
var font: Font
var base: Control
var ov: Control
var b_mute: Control
var b_pause: Control
var b_auto: Control
var b_roll: Control
var b_st: Array = []
var ov_mode := ""
var ov_btns: Array = []
var panel := Rect2()
var _hp_hit := -10000
var _combo_pop := -10000
var _voice_a := 0.0
var _banner_a := 0.0
var _last_ms := 0
var _cards_y := 0.0
var _card_h := 0.0
var _cl := {}                  ## the skeleton shared by the cards on screen: med (size key), mcy, band_y, name_h
var _ov_t0 := 0                ## when the overlay opened (entrance animation)
var _sb := {}
var _auto_row := false         ## the level-up panel was laid out with the countdown row
var fx: Control                ## the chosen card, for a moment after the overlay closed
var pick_i := -1               ## set by the game just before it closes the level-up overlay: the card that was taken
var _ghost := {}

func _ready() -> void:
	base = Control.new()
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(base)
	font = base.get_theme_default_font()
	base.draw.connect(_paint_hud)
	b_mute = _btn("♪", func() -> void:
		g.sfx.muted = not g.sfx.muted
		refresh())
	b_pause = _btn("II", func() -> void: g.togglePause())
	b_auto = _btn("자동 ON", func() -> void: g.toggleAuto())
	b_roll = _btn("", func() -> void:
		if g.state == "play": g.h.wantRoll = true)
	b_roll.bg = PURPLE; b_roll.border = GOLD; b_roll.icon = Art.tex("icons/roll"); b_roll.sub = "구르기"
	for i in 3:
		var b := _btn("", _want.bind(i))
		b.bg = PAPER; b.fg = INK; b.border = GOLD; b.sub = "QER"[i]
		b_st.append(b)
	fx = Control.new()
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fx.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	fx.draw.connect(_paint_ghost)
	add_child(fx)
	ov = Control.new()
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	ov.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ov.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	ov.visible = false
	ov.draw.connect(_paint_ov)
	add_child(ov)
	layout()

func _want(i: int) -> void:
	if g.state == "play": g.h.want = i

func _btn(text: String, cb: Callable, parent: Control = null) -> Control:
	var b: Control = Btn.new()
	b.text = text
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.hit.connect(cb)
	(parent if parent != null else base).add_child(b)
	return b

func _place(c: Control, x: float, y: float, w: float, h: float) -> void:
	c.position = Vector2(round(x), round(y))
	c.size = Vector2(round(w), round(h))

var over_lines: Array = []

func layout() -> void:
	if base == null: return
	var sz: Vector2 = get_viewport().get_visible_rect().size
	U = clampf(floor(min(sz.x, sz.y) / 360.0), 1.0, 4.0)
	scale = Vector2(U, U)
	uw = floor(sz.x / U); uh = floor(sz.y / U)
	_place(base, 0, 0, uw, uh)
	_place(ov, 0, 0, uw, uh)
	_place(fx, 0, 0, uw, uh)
	_place(b_pause, uw - 10 - 34, 18, 34, 34)
	_place(b_mute, uw - 10 - 34 - 8 - 34, 18, 34, 34)
	_place(b_auto, uw - 12 - 84, uh - 16 - 38, 84, 38)
	_place(b_roll, uw - 12 - 64, uh - 16 - 38 - 12 - 64, 64, 64)
	_layout_strats()
	if ov_mode != "": _layout_ov()

func _layout_strats() -> void:
	if g == null or g.h == null: return
	var y: float = uh - 16 - 38 - 12 - 56 - (64 + 12 if g.h.hasRoll else 0)
	for i in 3:                                                  # Q is the rightmost, as on the web
		_place(b_st[i], uw - 12 - 56 - i * 64, y, 56, 56)

func show_strats() -> void:
	for i in 3:
		var on: bool = i < g.h.st.size()
		b_st[i].visible = on
		if on: b_st[i].icon = Art.tex("icons/" + String(g.h.st[i].k))
	_layout_strats()

func hp_hit() -> void: _hp_hit = Time.get_ticks_msec()
func combo_pop() -> void: _combo_pop = Time.get_ticks_msec()

# ---- text helpers ----
func tw(s: String, fs: int = 12) -> float:
	return font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x

## align: 0 = starts at x, 1 = centred on x, 2 = ends at x
func tx(ci: CanvasItem, s: String, x: float, y: float, col: Color, fs: int = 12, align: int = 0, shadow: int = 1) -> void:
	var w := tw(s, fs)
	var px: float = round(x - (w / 2 if align == 1 else (w if align == 2 else 0.0)))
	var py: float = round(y) + font.get_ascent(fs)
	if shadow > 0: ci.draw_string(font, Vector2(px + shadow, py + shadow), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, col.a))
	ci.draw_string(font, Vector2(px, py), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

## Korean text wraps between words only (web: word-break: keep-all)
func kwrap(s: String, w: float, fs: int = 12) -> PackedStringArray:
	var out := PackedStringArray()
	var line := ""
	for word in s.split(" "):
		var t: String = word if line == "" else line + " " + word
		if line != "" and tw(t, fs) > w:
			out.append(line)
			line = word
		else:
			line = t
	if line != "": out.append(line)
	return out

func mh(s: String, w: float, fs: int = 12) -> float:
	return kwrap(s, w, fs).size() * (fs + 5.0)

func mtx(ci: CanvasItem, s: String, x: float, y: float, w: float, col: Color, fs: int = 12, shadow: int = 0) -> void:
	for l in kwrap(s, w, fs):
		tx(ci, l, x + w / 2, y, col, fs, 1, shadow)
		y += fs + 5.0

# =====================================================================================
# HUD
# =====================================================================================
func refresh() -> void:
	if g == null or g.h == null or not visible: return
	var now := Time.get_ticks_msec()
	var dt: float = clampf((now - _last_ms) / 1000.0, 0.0, .1)
	_last_ms = now
	_voice_a = move_toward(_voice_a, 1.0 if g.voiceT > 0 else 0.0, dt / .8)
	_banner_a = move_toward(_banner_a, 1.0 if g.bannerT > 0 else 0.0, dt / .15)
	var h = g.h
	b_auto.text = "자동 ON" if g.auto else "자동 OFF"
	b_auto.bg = GREEN if g.auto else NAVY
	b_auto.fg = INK if g.auto else PAPER
	b_mute.dim = g.sfx.muted
	if b_roll.visible != h.hasRoll:
		b_roll.visible = h.hasRoll
		_layout_strats()
	if h.hasRoll:
		b_roll.cd = maxf(0.0, h.rollCd / h.rollMax)
		b_roll.pulse = b_roll.cd == 0.0
	for i in 3:
		if i < h.st.size():
			var st: Dictionary = h.st[i]
			b_st[i].cd = maxf(0.0, float(st.cd) / float(st.max))
			b_st[i].pulse = b_st[i].cd == 0.0
	for b in [b_mute, b_pause, b_auto, b_roll, b_st[0], b_st[1], b_st[2]]: b.queue_redraw()
	base.queue_redraw()
	if not _ghost.is_empty():
		if now - int(_ghost.t0) >= GHOST_MS: _ghost = {}
		fx.queue_redraw()
	if ov.visible:
		if ov_mode == "lvl" and g.auto != _auto_row:               # the countdown row comes and goes with auto
			_layout_ov()
		ov.queue_redraw()
		for b in ov_btns: b.queue_redraw()

func _paint_hud() -> void:
	if g == null or g.h == null or g.state == "idle": return
	var c := base
	var h = g.h
	var now := Time.get_ticks_msec()
	# experience
	c.draw_rect(Rect2(0, 0, uw, 10), INK)
	var xw: float = round(uw * clampf(h.xp / float(h.need), 0.0, 1.0))
	c.draw_rect(Rect2(0, 0, xw, 10), BLUE)
	var sx := 6.0
	while sx < xw:
		c.draw_rect(Rect2(sx, 0, minf(2, xw - sx), 10), CYAN)
		sx += 8
	c.draw_rect(Rect2(0, 10, uw, 2), Color.BLACK)
	# health
	var ox := 0.0; var oy := 0.0
	var ht: int = now - _hp_hit
	if ht < 250:
		var k: int = ht * 4 / 250
		ox = [0.0, -3.0, 3.0, -2.0][k]; oy = [0.0, 1.0, -1.0, 0.0][k]
	c.draw_rect(Rect2(10 + ox, 18 + oy, 132, 16), PAPER)
	c.draw_rect(Rect2(12 + ox, 20 + oy, 128, 12), INK)
	var hw: float = round(128 * clampf(h.hp / float(h.mhp), 0.0, 1.0))
	c.draw_rect(Rect2(12 + ox, 20 + oy, hw, 12), RED)
	c.draw_rect(Rect2(12 + ox, 20 + oy, hw, 3), ORANGE)
	tx(c, "HP %d/%d" % [maxi(0, h.hp), h.mhp], 76 + ox, 19 + oy, PAPER, 12, 1)
	tx(c, "LV %d" % h.lvl, 10, 40, PAPER)
	tx(c, "금화 %d" % g.gold, 10, 58, GOLD)
	# time, fast forward, boss
	tx(c, Meta.fmt(g.t), uw / 2, 16, PAPER, 24, 1, 2)
	var boss = null
	for e in g.en:
		if e.boss:
			boss = e
			break
	if boss != null:
		var bw: float = minf(.62 * uw, 260.0)
		tx(c, boss.name, uw / 2, 44, GOLD, 12, 1)
		c.draw_rect(Rect2(round(uw / 2 - bw / 2), 60, bw, 12), PAPER)
		c.draw_rect(Rect2(round(uw / 2 - bw / 2) + 2, 62, bw - 4, 8), INK)
		c.draw_rect(Rect2(round(uw / 2 - bw / 2) + 2, 62, round((bw - 4) * clampf(boss.hp / boss.mhp, 0.0, 1.0)), 8), PURPLE)
	elif g.fast:
		tx(c, "▶▶ 빨리 감기 ×3", uw / 2, 44, GOLD, 12, 1)
	tx(c, "처치 %d" % g.kills, b_mute.position.x - 12, 28, PAPER, 12, 2)
	if g.combo >= 5:
		var pop: bool = now - _combo_pop < 250 and (now - _combo_pop) % 120 < 60
		var cy: float = 78.0 if boss != null and uw < 560 else 60.0
		tx(c, "%d COMBO" % g.combo, uw - 12, cy, PAPER if pop else GOLD, 12, 2)
		tx(c, "25마다 금화 +5", uw - 12, cy + 16, PAPER, 12, 2)
	# banner and voice
	var by: float = round(uh * .26)
	if _banner_a > 0 and g.banner_tx != "":
		var fs: int = 24 if tw(g.banner_tx, 24) <= uw - 16 else 12
		tx(c, g.banner_tx, uw / 2, by, Color(GOLD.r, GOLD.g, GOLD.b, _banner_a), fs, 1, 2)
	if _voice_a > 0 and g.voice_tx != "":
		mtx(c, g.voice_tx, round(uw * .08), by + 36, round(uw * .84), Color(PAPER.r, PAPER.g, PAPER.b, _voice_a), 12, 1)
	# the stick under the thumb
	if g.joy != null and g.state == "play":
		var jx: float = round(g.joy.ox / U); var jy: float = round(g.joy.oy / U)
		c.draw_rect(Rect2(jx - 42, jy - 42, 84, 84), Color(244 / 255.0, 244 / 255.0, 244 / 255.0, .5))
		c.draw_rect(Rect2(jx - 39, jy - 39, 78, 78), Color(26 / 255.0, 28 / 255.0, 44 / 255.0, .6))
		var kx: float = jx + round(g.joy.kx); var ky: float = jy + round(g.joy.ky)
		c.draw_rect(Rect2(kx - 15, ky - 15, 30, 30), INK)
		c.draw_rect(Rect2(kx - 12, ky - 12, 24, 24), Color(244 / 255.0, 244 / 255.0, 244 / 255.0, .8))

# =====================================================================================
# overlays: level up, pause, result
# =====================================================================================
func open_overlay(mode: String) -> void:
	if ov_mode == "lvl" and mode == "" and pick_i >= 0 and pick_i < ov_btns.size() and pick_i < g.choices.size():
		var pb: Control = ov_btns[pick_i]
		_ghost = { "card": g.choices[pick_i], "i": pick_i, "pos": pb.position, "size": pb.size, "cl": _cl, "t0": Time.get_ticks_msec() }
	pick_i = -1
	_ov_t0 = Time.get_ticks_msec()
	for b in ov_btns: b.queue_free()
	ov_btns = []
	ov_mode = mode
	ov.visible = mode != ""
	if mode == "": return
	if mode == "lvl":
		for i in g.choices.size():
			var b := _btn("", g.pick.bind(i), ov)
			b.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
			b.painter = _paint_card.bind(i)
			ov_btns.append(b)
	elif mode == "pause":
		ov_btns.append(_big("계속하기", GREEN, INK, func() -> void: g.togglePause()))
		ov_btns.append(_big("처음으로", RED, PAPER, func() -> void: g.quit_to_menu()))
	elif mode == "over":
		ov_btns.append(_big("다시 도전", GREEN, INK, func() -> void: g.start_hunt()))
		ov_btns.append(_big("육성", GOLD, INK, func() -> void: g.to_training()))
		ov_btns.append(_big("메뉴", NAVY, PAPER, func() -> void: g.quit_to_menu()))
	_layout_ov()
	ov.queue_redraw()

func _big(text: String, bg: Color, fg: Color, cb: Callable) -> Control:
	var b := _btn(text, cb, ov)
	b.bg = bg; b.fg = fg
	b.size = Vector2(round(tw(text) + 44), 40)
	return b

func _row(btns: Array, y: float) -> void:                        # a centred row of buttons
	var total := 10.0 * (btns.size() - 1)
	for b in btns: total += b.size.x
	var x: float = round(uw / 2 - total / 2)
	for b in btns:
		b.position = Vector2(x, round(y))
		x += b.size.x + 10

func _card_metrics() -> Dictionary:
	var narrow: bool = uw < 560
	var n: int = g.choices.size()
	var cols: int = 2 if narrow and n == 4 else maxi(1, n)
	var rows: int = int(ceil(n / float(cols)))
	var pad: float = 10.0 if narrow else 16.0
	var gap: float = 8.0 if narrow else 10.0
	var rgap: float = gap + 12                                   # between two rows: room for the tag and the key cap
	var pw: float = minf(760.0, uw - (16 if narrow else 24))
	var cw: float = minf(216.0 if rows > 1 else 176.0, floor((pw - 2 * pad - gap * (cols - 1)) / cols))
	var fs: int = 24 if tw(g.lvl_title, 24) <= pw - 96 else 12
	var head: float = 14 + (28 if fs == 24 else 16) + 12
	var note_h: float = (mh(g.lvl_note, pw - 2 * pad - 8) + 5) if g.lvl_note != "" else 0.0
	var chrome: float = head + note_h + 20 + 14 + (22 if g.auto else 0) + 10   # everything of the panel that is not a card
	var room: float = uh - 8 - chrome - (rows - 1) * rgap
	# every card of a hand shares one skeleton, so medallions and name plates line up
	var name_h := 0.0
	var desc_h := 0.0
	for c in g.choices:
		name_h = maxf(name_h, mh(c.n, cw - 22) + 7)
		desc_h = maxf(desc_h, mh(c.d, cw - 22) - 5)
	var med := "l"
	var need := 0.0
	for mk in ["l", "s"]:
		med = mk
		need = 13 + float(MEDAL[mk].box) + 6 + name_h + 6 + desc_h + 8 + 15       # rim, medallion, name plate, effect, key cap
		if cw >= 124 and rows * need <= room: break
	# portrait screens have height to spare: taller cards
	var want: float = (round(cw * 1.36) if rows == 1 else round(cw * 1.1)) if narrow else 196.0
	var ch: float = ceil(maxf(need, minf(want, floor(room / rows))))
	var mex: float = floor((ch - need) * .45)                         # spare height: part of it around the medallion
	var cl := { "med": med, "mcy": 13 + floor(mex / 2) + float(MEDAL[med].box) / 2, "band_y": 13 + float(MEDAL[med].box) + mex + 6, "name_h": name_h }
	return { "cols": cols, "rows": rows, "pad": pad, "gap": gap, "rgap": rgap, "pw": pw, "cw": cw, "ch": ch, "cl": cl, "fs": fs, "head": head, "note_h": note_h, "chrome": chrome }

func _lvl_title_fs() -> int:
	return 24 if tw(g.lvl_title, 24) <= panel.size.x - 96 else 12

func _layout_ov() -> void:
	if ov_mode == "lvl":
		var m := _card_metrics()
		var cards_h: float = m.rows * m.ch + (m.rows - 1) * m.rgap
		var ph: float = m.chrome + cards_h
		panel = Rect2(round(uw / 2 - m.pw / 2), maxf(4.0, round(uh / 2 - ph / 2)), m.pw, ph)
		_cards_y = panel.position.y + m.head + m.note_h + 20
		_card_h = m.ch
		_cl = m.cl
		_auto_row = g.auto
		for i in ov_btns.size():
			var row: int = i / int(m.cols)
			var in_row: int = mini(int(m.cols), ov_btns.size() - row * int(m.cols))
			var roww: float = in_row * m.cw + (in_row - 1) * m.gap
			var x: float = uw / 2 - roww / 2 + (i % int(m.cols)) * (m.cw + m.gap)
			_place(ov_btns[i], x, _cards_y + row * (m.ch + m.rgap), m.cw, m.ch)
	elif ov_mode == "pause":
		var pw: float = minf(440.0, uw - 32)
		var ph := 22 + 30 + 14 + 40 + 24.0
		panel = Rect2(round(uw / 2 - pw / 2), round(uh / 2 - ph / 2), pw, ph)
		_row(ov_btns, panel.position.y + 22 + 30 + 14)
	elif ov_mode == "over":
		var pw: float = minf(440.0, uw - 32)
		var lines: Array = g.over_info.get("lines", []).duplicate()
		var lh := 0.0
		var room: float = uh - 16 - (22 + 30 + 8 + 40 + 10 + 6 * 22 + 8 + 14 + 40 + 24)   # reward lines that do not fit are folded into one
		var all_n: int = lines.size()
		for i in all_n:
			var hh: float = mh(lines[i], pw - 40) + 4
			if lh + hh > room and i > 0:
				lines.resize(i - 1 if i > 1 else 1)
				lines.append("그 밖의 보상 %d개" % (all_n - lines.size()))
				lh = 0.0
				for l in lines: lh += mh(l, pw - 40) + 4
				break
			lh += hh
		over_lines = lines
		var ph: float = 22 + 30 + 8 + 40 + 10 + 6 * 22 + 8 + lh + 14 + 40 + 24
		panel = Rect2(round(uw / 2 - pw / 2), maxf(8.0, round(uh / 2 - ph / 2)), pw, ph)
		_row(ov_btns, panel.end.y - 24 - 40)

# ---- pixel-art pieces (assets/ui) ----
## A 9-patch (or, with my = 0, a 3-slice) of assets/ui/<key>.png, cached.
func _box(key: String, mx: int, my: int) -> StyleBoxTexture:
	if not _sb.has(key):
		var sb := StyleBoxTexture.new()
		sb.texture = Art.tex("ui/" + key)
		sb.texture_margin_left = mx; sb.texture_margin_right = mx
		sb.texture_margin_top = my; sb.texture_margin_bottom = my
		_sb[key] = sb
	return _sb[key]

func _nine(ci: CanvasItem, key: String, r: Rect2, mx: int, my: int, mod: Color = Color.WHITE) -> void:
	var sb := _box(key, mx, my)
	sb.modulate_color = mod
	sb.draw(ci.get_canvas_item(), r)

## The brass-rimmed plate all overlays sit on. head = height of the lit title band.
func _paint_panel(c: Control, head: float = 50.0) -> void:
	var p := panel
	c.draw_rect(Rect2(p.position + Vector2(1, 2), p.size + Vector2(10, 12)), Color(0, 0, 0, .5))
	_nine(c, "ui_panel", p.grow(6), 16, 16)
	c.draw_rect(Rect2(p.position, Vector2(p.size.x, head)), Color("29366f"))
	c.draw_texture_rect(Art.tex("ui/ui_dither"), Rect2(p.position.x, p.position.y + head, p.size.x, 2), true, Color("29366f"))
	c.draw_rect(Rect2(p.position, Vector2(p.size.x, 1)), Color(0, 0, 0, .35))      # the rim's shadow on the plate
	c.draw_rect(Rect2(p.position, Vector2(1, p.size.y)), Color(0, 0, 0, .25))

## Title with a rule and a small gear on either side.
func _paint_title(c: Control, s: String, y: float, fs: int) -> void:
	var cx: float = round(uw / 2)
	tx(c, s, cx, y, GOLD, fs, 1, 2 if fs == 24 else 1)
	var half: float = ceil(tw(s, fs) / 2)
	var my: float = y + (15.0 if fs == 24 else 8.0)
	var x0: float = panel.position.x + 14
	var x1: float = cx - half - 30
	if x1 - x0 < 6: return
	for sd in [-1.0, 1.0]:
		var gx: float = cx + sd * (half + 20)
		c.draw_texture(Art.tex("ui/ui_title_gear"), Vector2(gx - 8, my - 8))
		var lx: float = x0 if sd < 0 else uw - x1
		c.draw_rect(Rect2(lx, my, x1 - x0, 1), Color("c8862e"))
		c.draw_rect(Rect2(lx, my + 1, x1 - x0, 1), Color(0, 0, 0, .4))
		c.draw_rect(Rect2((x0 - 1) if sd < 0 else (uw - x0 - 2), my - 1, 3, 3), GOLD)

func _paint_ov() -> void:
	if ov_mode == "" or g == null: return
	var c := ov
	var age: int = Time.get_ticks_msec() - _ov_t0
	c.draw_rect(Rect2(0, 0, uw, uh), Color(10 / 255.0, 11 / 255.0, 22 / 255.0, .78 if age >= 90 or ov_mode != "lvl" else .45))
	var cx: float = uw / 2
	var y: float = panel.position.y + 22
	if ov_mode == "lvl":
		var fs := _lvl_title_fs()
		var head: float = 14 + (28 if fs == 24 else 16) + 12
		_paint_panel(c, head)
		_paint_title(c, g.lvl_title, panel.position.y + 14, fs)
		if g.lvl_note != "": mtx(c, g.lvl_note, panel.position.x + 14, panel.position.y + head + 8, panel.size.x - 28, DIM)
		if g.auto:
			var ay: float = panel.end.y - 10 - 20
			tx(c, "자동 선택까지 %d초" % int(ceil(maxf(0.0, g.pickT))), cx, ay, DIM, 12, 1, 0)
			var bx: float = round(cx - 48)                           # the time left, draining
			c.draw_rect(Rect2(bx - 1, ay + 17, 98, 5), Color("0f101c"))
			c.draw_rect(Rect2(bx, ay + 18, 96, 3), Color("333c57"))
			var fw: float = round(96 * clampf(g.pickT / 5.0, 0.0, 1.0) / 2) * 2
			c.draw_rect(Rect2(bx, ay + 18, fw, 3), Color("c8862e"))
			c.draw_rect(Rect2(bx, ay + 18, fw, 1), GOLD)
	elif ov_mode == "pause":
		_paint_panel(c)
		_paint_title(c, "일시정지", y - 10, 24)
	elif ov_mode == "over":
		_paint_panel(c)
		var o: Dictionary = g.over_info
		_paint_title(c, "사냥 종료", y - 10, 24)
		y += 38
		tx(c, "쓰러져도 끝은 아니다.", cx, y, QUIET, 12, 1, 0)
		tx(c, "모은 것은 남는다.", cx, y + 20, QUIET, 12, 1, 0)
		y += 50
		var rows := [["생존 시간", str(o.time)], ["처치 수", str(o.kills)], ["도달 레벨", str(o.lvl)], ["최고 기록", str(o.best)], ["최고 콤보", str(o.combo)], ["받은 금화", "+" + str(o.gold)]]
		for r in rows:
			tx(c, r[0], cx - 80, y, PAPER, 12, 0, 0)
			tx(c, r[1], cx + 80, y, GOLD, 12, 2, 0)
			y += 22
		y += 8
		for l in over_lines:
			mtx(c, l, panel.position.x + 20, y, panel.size.x - 40, GOLD)
			y += mh(l, panel.size.x - 40) + 4

# =====================================================================================
# level-up cards
# =====================================================================================
## Entrance: card i waits its turn, then rises into place with a small overshoot. Returns its y offset, or -1000 while unseen.
func _enter_off(i: int) -> float:
	var t: float = (Time.get_ticks_msec() - _ov_t0 - i * ENTER_GAP) / float(ENTER_MS)
	if t < 0: return -1000.0
	if t >= 1: return 0.0
	var e: float = 1.0 - pow(1.0 - t, 3.0) + sin(t * PI) * .18       # ease out, 3 px past, back
	return round(18.0 * (1.0 - e))

func _paint_card(b: Control, i: int) -> void:
	if i >= g.choices.size(): return
	var off := _enter_off(i)
	if off < -999: return
	var t: float = (Time.get_ticks_msec() - _ov_t0 - i * ENTER_GAP) / float(ENTER_MS)
	_draw_card(b, g.choices[i], i, b.size, Vector2(0, off), b.hover, _cl, 1.0 if t < .3 else 0.0)

## The chosen card stays for a blink over the hunt: flashes, drifts up, thins out.
func _paint_ghost() -> void:
	if _ghost.is_empty(): return
	var t: float = (Time.get_ticks_msec() - int(_ghost.t0)) / float(GHOST_MS)
	if t >= 1: return
	fx.modulate.a = 1.0 if t < .5 else (.66 if t < .75 else .33)
	var p: Vector2 = _ghost.pos
	_draw_card(fx, _ghost.card, _ghost.i, _ghost.size, p + Vector2(0, -round(t * 12.0) - 3), true, _ghost.cl, 1.0 if t < .2 else (.4 if t < .4 else 0.0))

## Effect text, centred line by line; the figures ("+1", "-20%", "6초간") stand out in their own colour.
func _effect(ci: CanvasItem, s: String, x: float, y: float, w: float, col: Color, num: Color) -> void:
	var sp := tw(" ")
	for l in kwrap(s, w):
		var words: PackedStringArray = l.split(" ")
		var total: float = sp * (words.size() - 1)
		for wd in words: total += tw(wd)
		var px: float = round(x + w / 2 - total / 2)
		for wd in words:
			var c0: int = wd.unicode_at(0) if wd != "" else 0
			var c1: int = wd.unicode_at(1) if wd.length() > 1 else 0
			var fig: bool = (c0 >= 48 and c0 <= 57) or ((c0 == 43 or c0 == 45) and c1 >= 48 and c1 <= 57)
			tx(ci, wd, px, y, num if fig else col, 12, 0, 0)
			px += tw(wd) + sp
		y += 17.0

## One card, drawn on ci at pos. flash 0..1 = white light over it (entrance, pick).
func _draw_card(ci: CanvasItem, card: Dictionary, i: int, sz: Vector2, pos: Vector2, hover: bool, cl: Dictionary, flash: float) -> void:
	var L: Dictionary = CARD_LOOK[card.get("cls", "")]
	var art: String = L.art
	var med: String = cl.med
	var M: Dictionary = MEDAL[med]
	var w := sz.x; var h := sz.y
	var now := Time.get_ticks_msec()
	var special: bool = L.special
	var glow: Color = L.glow
	if hover: pos.y -= 3
	ci.draw_set_transform(pos)
	# shadow: further away while lifted
	var so: float = 6.0 if hover else 3.0
	ci.draw_rect(Rect2(so, so + 1, w, h), Color(0, 0, 0, .5))
	# light around the rim
	var full := Rect2(-2, -2, w + 4, h + 4)
	if hover:
		_nine(ci, "ui_card_sel", full.grow(1), 14, 14, Color(glow.r, glow.g, glow.b, .5))
		_nine(ci, "ui_card_sel", full, 14, 14, PAPER)
	elif special:
		if art == "rare":                                           # the gold breathes
			_nine(ci, "ui_card_sel", full, 14, 14, [Color("a86a22"), Color("e0a850"), Color("fff1b8"), Color("e0a850")][(now / 240 + i) % 4])
		else:
			_nine(ci, "ui_card_sel", full, 14, 14, Color(glow.r, glow.g, glow.b, .6))
	# the plate: lit upper half for the medallion, dark lower half for the text; stepped with a dither row
	var band_y: float = cl.band_y
	var name_h: float = cl.name_h
	var dit := Art.tex("ui/ui_dither")
	var upper: Color = L.upper
	if hover: upper = upper.lightened(.1)
	ci.draw_rect(Rect2(4, 4, w - 8, h - 8), L.plate)
	ci.draw_rect(Rect2(4, 4, w - 8, band_y - 4), upper)
	ci.draw_texture_rect(dit, Rect2(7, band_y - 10, w - 14, 10), true, Color(L.plate.r, L.plate.g, L.plate.b, .55))
	ci.draw_texture_rect(dit, Rect2(7, h - 17, w - 14, 10), true, Color(0, 0, 0, .3))
	ci.draw_rect(Rect2(7, 7, w - 14, 2), Color(0, 0, 0, .3))                       # the rim's shadow
	ci.draw_rect(Rect2(7, 9, 1, h - 16), Color(0, 0, 0, .2))
	# medallion: halo, clock face and ring; the gear's teeth turn around it
	var mcx: float = round(w / 2)
	var mcy: float = cl.mcy
	var mt: float = M.tex
	ci.draw_texture(Art.tex("ui/ui_medal_%s_%s" % [art, med]), Vector2(mcx - mt / 2, mcy - mt / 2))
	var gs: float = M.gear
	var gf: int = (now / (40 if hover else 110) + i * 3) % 8
	ci.draw_texture_rect_region(Art.tex("ui/ui_gear_%s_%s" % [art, med]), Rect2(mcx - gs / 2, mcy - gs / 2, gs, gs), Rect2(gf * gs, 0, gs, gs))
	var isz: float = 18.0 * int(M.isc)
	ci.draw_texture_rect(Art.tex("icons/" + String(card.ic)), Rect2(mcx - isz / 2, mcy - isz / 2, isz, isz), false)
	# name plate
	var line: Color = L.line
	ci.draw_rect(Rect2(7, band_y, w - 14, name_h), L.band)
	ci.draw_rect(Rect2(7, band_y, w - 14, 1), line)
	ci.draw_rect(Rect2(7, band_y + name_h - 1, w - 14, 1), line)
	ci.draw_rect(Rect2(7, band_y + name_h, w - 14, 2), Color(0, 0, 0, .3))
	for rx in [10.0, w - 12.0]:
		ci.draw_rect(Rect2(rx, round(band_y + name_h / 2) - 1, 2, 2), line)
	var nh: float = mh(card.n, w - 22) - 5
	mtx(ci, card.n, 11, band_y + round((name_h - nh) / 2) - 1, w - 22, L.name, 12, 1)
	# effect, centred in what is left
	var dh: float = mh(card.d, w - 22) - 5
	var d0: float = band_y + name_h + 4
	var d1: float = h - 21
	_effect(ci, card.d, 11, round((d0 + d1 - dh) / 2), w - 22, L.desc, L.num)
	# special cards: a band of light crosses the plate now and then
	if special:
		var ph: float = fmod(now / 3400.0 + i * .23, 1.0) * 4.0             # 0..1 = crossing, then rest
		if ph < 1.0:
			var sx: float = -h * .5 - 20 + ph * (w + h * .5 + 40)
			var yy := 7.0
			while yy < h - 7:
				var x0: float = round(sx + (h - yy) * .5)
				var xa: float = clampf(x0, 7, w - 7); var xb: float = clampf(x0 + 14, 7, w - 7)
				if xb > xa: ci.draw_rect(Rect2(xa, yy, xb - xa, minf(4, h - 7 - yy)), Color(1, 1, 1, .1))
				xa = clampf(x0 + 4, 7, w - 7); xb = clampf(x0 + 9, 7, w - 7)
				if xb > xa: ci.draw_rect(Rect2(xa, yy, xb - xa, minf(4, h - 7 - yy)), Color(1, 1, 1, .12))
				yy += 4
	# the rim
	_nine(ci, "ui_card_" + art, full, 14, 14)
	if art == "strat":                                           # boiler plate: rivets along the top and bottom
		var nr: int = maxi(2, int(round((w - 40) / 22.0)))
		for k in nr + 1:
			var rx: float = round(20 + (w - 43) * k / float(nr))
			for ry in [1.0, h - 5.0]:
				ci.draw_rect(Rect2(rx, ry, 4, 4), Color("3a141c"))
				ci.draw_rect(Rect2(rx + 1, ry + 1, 2, 2), GOLD)
				ci.draw_rect(Rect2(rx + 1, ry + 1, 1, 1), Color("fff1b8"))
	if art == "rare":                                            # glints on the gold
		var pts := [Vector2(13, 3), Vector2(w - 5, round(h * .3)), Vector2(4, round(h * .68)), Vector2(w - 16, h - 4)]
		for k in pts.size():
			var sp: int = (now / 90 + k * 9) % 36
			if sp < 5:
				var q: Vector2 = pts[k]
				var arm: float = [0.0, 1.0, 2.0, 1.0, 0.0][sp]
				ci.draw_rect(Rect2(q.x - arm, q.y, 2 * arm + 1, 1), Color.WHITE)
				ci.draw_rect(Rect2(q.x, q.y - arm, 1, 2 * arm + 1), Color.WHITE)
	# tag: a ribbon / plate over the top edge
	if card.has("tag") and art != "common":
		var tg: String = card.tag
		var tgw: float = round(tw(tg)) + (26 if art == "rare" else 20)
		_nine(ci, "ui_tag_" + art, Rect2(round(w / 2 - tgw / 2), -8, tgw, 18), 11, 0)
		tx(ci, tg, round(w / 2), -7 if art == "rare" else -6, L.tagfg, 12, 1, 0)
	# key hint: a small cap let into the bottom edge
	ci.draw_texture(Art.tex("ui/ui_key_" + art), Vector2(round(w / 2) - 9, h - 12))
	tx(ci, str(i + 1), round(w / 2), h - 12, DIM if not hover else PAPER, 12, 1, 0)
	if flash > 0:
		ci.draw_rect(Rect2(1, 1, w - 2, h - 2), Color(1, 1, 1, .55 * flash))
	ci.draw_set_transform(Vector2.ZERO)
