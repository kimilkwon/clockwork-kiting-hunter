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
const CARD_LOOK := {
	"": { "border": Color("f4f4f4"), "bw": 2, "ring": Color(0, 0, 0, 0), "bg": Color("1a1c2c"), "shine": Color("2a3166"), "icbg": Color("29366f"), "icbd": Color("566c86"), "name": Color("ffcd75"), "desc": Color("b9c4d8"), "tag": Color("ffcd75") },
	"rare": { "border": Color("ffcd75"), "bw": 3, "ring": Color("5d275d"), "bg": Color("3b1d4a"), "shine": Color("7a3a8c"), "icbg": Color("5d275d"), "icbd": Color("ffcd75"), "name": Color("ffffff"), "desc": Color("ffcd75"), "tag": Color("ffcd75") },
	"passive": { "border": Color("73eff7"), "bw": 3, "ring": Color("257179"), "bg": Color("12324a"), "shine": Color("257179"), "icbg": Color("257179"), "icbd": Color("73eff7"), "name": Color("ffffff"), "desc": Color("73eff7"), "tag": Color("73eff7") },
	"strat": { "border": Color("f4f4f4"), "bw": 3, "ring": Color("ffcd75"), "bg": Color("6e4a1e"), "shine": Color("b98a45"), "icbg": Color("6e4a1e"), "icbd": Color("f4f4f4"), "name": Color("ffffff"), "desc": Color("fff5d6"), "tag": Color("f4f4f4") },
}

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
	ov = Control.new()
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	ov.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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
	if ov.visible:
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
	for b in ov_btns: b.queue_free()
	ov_btns = []
	ov_mode = mode
	ov.visible = mode != ""
	if mode == "": return
	if mode == "lvl":
		for i in g.choices.size():
			var b := _btn("", g.pick.bind(i), ov)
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
	var pad: float = 10.0 if narrow else 20.0
	var gap: float = 6.0 if narrow else 10.0
	var pw: float = minf(760.0, uw - (16 if narrow else 32))
	var cw: float = minf(176.0, floor((pw - 2 * pad - gap * (cols - 1)) / cols))
	var isc: int = 2 if narrow else 3
	var ib: float = 18 * isc + 8
	var top: float = 16.0 if narrow else 20.0
	var ch: float = 158.0 if narrow else 184.0
	for c in g.choices:
		var hh: float = top + ib + 8 + mh(c.n, cw - 12) + 5 + mh(c.d, cw - 12) + 8 + 16 + 10
		ch = maxf(ch, hh)
	return { "cols": cols, "pad": pad, "gap": gap, "pw": pw, "cw": cw, "isc": isc, "ib": ib, "top": top, "ch": ceil(ch), "rows": int(ceil(n / float(cols))) }

func _lvl_title_fs() -> int:
	return 24 if tw(g.lvl_title, 24) <= panel.size.x - 20 else 12

func _layout_ov() -> void:
	if ov_mode == "lvl":
		var m := _card_metrics()
		var note_h: float = (mh(g.lvl_note, m.pw - 2 * m.pad) + 6) if g.lvl_note != "" else 0.0
		var cards_h: float = m.rows * m.ch + (m.rows - 1) * (m.gap + 10)
		var ph: float = 22 + 30 + note_h + 18 + cards_h + 12 + 16 + 18
		panel = Rect2(round(uw / 2 - m.pw / 2), maxf(8.0, round(uh / 2 - ph / 2)), m.pw, ph)
		_cards_y = panel.position.y + 22 + 30 + note_h + 18
		_card_h = m.ch
		for i in ov_btns.size():
			var row: int = i / int(m.cols)
			var in_row: int = mini(int(m.cols), ov_btns.size() - row * int(m.cols))
			var roww: float = in_row * m.cw + (in_row - 1) * m.gap
			var x: float = uw / 2 - roww / 2 + (i % int(m.cols)) * (m.cw + m.gap)
			_place(ov_btns[i], x, _cards_y + row * (m.ch + m.gap + 10), m.cw, m.ch)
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

func _paint_panel(c: Control) -> void:
	var p := panel
	c.draw_rect(Rect2(p.position + Vector2(9, 9), p.size), Color(0, 0, 0, .45))
	c.draw_rect(p.grow(6), PAPER)
	c.draw_rect(p.grow(3), INK)
	c.draw_rect(p, NAVY)

func _paint_ov() -> void:
	if ov_mode == "" or g == null: return
	var c := ov
	c.draw_rect(Rect2(0, 0, uw, uh), DARK)
	_paint_panel(c)
	var cx: float = uw / 2
	var y: float = panel.position.y + 22
	if ov_mode == "lvl":
		tx(c, g.lvl_title, cx, y, GOLD, _lvl_title_fs(), 1, 2)
		if g.lvl_note != "": mtx(c, g.lvl_note, panel.position.x + 10, y + 32, panel.size.x - 20, DIM)
		if g.auto: tx(c, "자동 선택까지 %d초" % int(ceil(maxf(0.0, g.pickT))), cx, panel.end.y - 18 - 14, DIM, 12, 1, 0)
	elif ov_mode == "pause":
		tx(c, "일시정지", cx, y, GOLD, 24, 1, 2)
	elif ov_mode == "over":
		var o: Dictionary = g.over_info
		tx(c, "사냥 종료", cx, y, GOLD, 24, 1, 2)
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

func _paint_card(b: Control, i: int) -> void:
	if i >= g.choices.size(): return
	var card: Dictionary = g.choices[i]
	var L: Dictionary = CARD_LOOK[card.get("cls", "")]
	var w := b.size.x; var h := b.size.y
	var narrow: bool = uw < 560
	var bw: int = L.bw
	var lift: float = -4.0 if b.hover else 0.0
	b.draw_set_transform(Vector2(0, lift))
	var isc0: int = 2 if narrow else 3
	var head: float = (16.0 if narrow else 20.0) + 18 * isc0 + 8 + 6      # the lit band behind the icon
	b.draw_rect(Rect2(4, 5, w, h), Color(0, 0, 0, .55))
	if L.ring.a > 0: b.draw_rect(Rect2(-2, -2, w + 4, h + 4), L.ring)
	b.draw_rect(Rect2(0, 0, w, h), GOLD if b.hover and bw == 2 else L.border)
	var inner := Rect2(bw, bw, w - 2 * bw, h - 2 * bw)
	b.draw_rect(inner, L.bg)
	b.draw_rect(Rect2(bw, bw, w - 2 * bw, head - bw), Color(L.shine.r, L.shine.g, L.shine.b, .55))
	b.draw_rect(Rect2(bw, head, w - 2 * bw, 1), Color(L.tag.r, L.tag.g, L.tag.b, .45))
	b.draw_rect(Rect2(bw, head + 1, w - 2 * bw, 2), Color(0, 0, 0, .25))
	if bw > 2:                                                   # special card: a thin band of light sweeps across
		var p: float = fmod(Time.get_ticks_msec() / 2200.0 + i * .13, 1.0)
		var cxp: float = -w * .3 + p * w * 1.6
		for k in 3:
			var x0: float = cxp + (k - 1) * 5.0
			var xa: float = clampf(x0, bw, w - bw); var xb: float = clampf(x0 + 5.0, bw, w - bw)
			if xb > xa: b.draw_rect(Rect2(xa, bw, xb - xa, h - 2 * bw), Color(1, 1, 1, .16 if k == 1 else .07))
	# bevel: light from the top left
	b.draw_rect(Rect2(bw, bw, w - 2 * bw, 1), Color(1, 1, 1, .22))
	b.draw_rect(Rect2(bw, bw, 1, h - 2 * bw), Color(1, 1, 1, .12))
	b.draw_rect(Rect2(bw, h - bw - 3, w - 2 * bw, 3), Color(0, 0, 0, .35))
	b.draw_rect(Rect2(w - bw - 1, bw, 1, h - 2 * bw), Color(0, 0, 0, .3))
	# corner marks in the card's own colour
	var ac := Color(L.tag.r, L.tag.g, L.tag.b, .9)
	var o: float = bw + 3
	for cxy in [Vector2(o, o), Vector2(w - o, o), Vector2(o, h - o), Vector2(w - o, h - o)]:
		var dx: float = 1.0 if cxy.x < w / 2 else -1.0
		var dy: float = 1.0 if cxy.y < h / 2 else -1.0
		b.draw_rect(Rect2(minf(cxy.x, cxy.x + dx * 5), cxy.y - (0 if dy > 0 else 1), 5, 1), ac)
		b.draw_rect(Rect2(cxy.x - (0 if dx > 0 else 1), minf(cxy.y, cxy.y + dy * 5), 1, 5), ac)
	if card.has("tag"):
		var tg: String = card.tag
		var tgw: float = tw(tg) + 14
		b.draw_rect(Rect2(round(w / 2 - tgw / 2) + 2, -8, tgw, 16), Color.BLACK)
		b.draw_rect(Rect2(round(w / 2 - tgw / 2), -10, tgw, 16), L.tag)
		tx(b, tg, w / 2, -10, INK, 12, 1, 0)
	var isc: int = 2 if narrow else 3
	var ib: float = 18 * isc + 8
	var y: float = 16.0 if narrow else 20.0
	var ix: float = round(w / 2 - ib / 2)
	b.draw_rect(Rect2(ix + 2, y + 2, ib, ib), Color.BLACK)
	b.draw_rect(Rect2(ix, y, ib, ib), L.icbd)
	b.draw_rect(Rect2(ix + 2, y + 2, ib - 4, ib - 4), L.icbg)
	b.draw_texture_rect(Art.tex("icons/" + String(card.ic)), Rect2(ix + 4, y + 4, 18 * isc, 18 * isc), false)
	y += ib + 8
	y = head + 9
	mtx(b, card.n, 6, y, w - 12, L.name)
	y += mh(card.n, w - 12) + 4
	b.draw_rect(Rect2(round(w / 2 - 14), y, 28, 1), Color(L.tag.r, L.tag.g, L.tag.b, .6))   # a short rule between name and effect
	b.draw_rect(Rect2(round(w / 2 - 1), y - 1, 3, 3), ac)
	y += 7
	mtx(b, card.d, 8, y, w - 16, L.desc)
	var kx: float = round(w / 2 - 11)
	b.draw_rect(Rect2(kx, h - 9 - 16, 22, 16), Color(L.tag.r, L.tag.g, L.tag.b, .7))
	b.draw_rect(Rect2(kx + 1, h - 9 - 15, 20, 14), Color("12142a"))
	tx(b, str(i + 1), w / 2, h - 9 - 16, PAPER, 12, 1, 0)
	b.draw_set_transform(Vector2.ZERO)
