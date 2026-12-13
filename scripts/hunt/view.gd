extends Node2D
## Draws the hunt in logical pixels (web: render()). Lives in a low-res SubViewport that game.gd scales by an integer.

const A := 840.0
const WALL := 12.0
const ROLL_T := 0.34
const HOP_T := 0.13
const INK := Color("1a1c2c")
const GOLD := Color("ffcd75")
const ORANGE := Color("ef7d57")
const RED := Color("b13e53")
const WHITE := Color("f4f4f4")
const DUST := Color("c8d6b9")
const CYAN := Color("73eff7")
const BLUE := Color("41a6f6")
const LIME := Color("a7f070")
const STEEL := Color("94b0c2")
const WOOD := Color("a05b35")
const SH30 := Color(0, 0, 0, .3)
const SH25 := Color(0, 0, 0, .25)
const T_RED25 := Color(177 / 255.0, 62 / 255.0, 83 / 255.0, .25)
const T_HOT := Color(1, 205 / 255.0, 117 / 255.0, .5)
const T_WARM := Color(239 / 255.0, 125 / 255.0, 87 / 255.0, .45)
const DIG := ["111101101101111", "010110010010111", "111001111100111", "111001111001111", "101101111001001",
	"111100111001111", "111100111101111", "111001001001001", "111101111101111", "111101111001111"]
## floor studs and what lies over the picture, per stage (web: STAGES[].fl / stem / tint / dark)
const ST := [
	{ "fl": ["c0cbdc", "e0a458", "94b0c2"], "stem": "465660", "decor": [14, 10, 12, 10] },
	{ "fl": ["ffcd75", "ef7d57", "c9853e"], "stem": "6e4a2e", "decor": [16, 14, 12, 8] },
	{ "fl": ["566c86", "8a4a8c", "5d275d"], "stem": "333c57", "decor": [14, 12, 12], "dark": true },
	{ "fl": ["f4f4f4", "ffcd75", "e0a458"], "stem": "5e6e78", "decor": [12, 12, 10, 10], "tint": Color(1, 205 / 255.0, 117 / 255.0, .10) },
]

var g                                  ## the game (scripts/game.gd)
var bg: Array = []
var sw: Array = []                     ## per stage: PackedInt32Array x,y,colour index
var hero_set: Array = []               ## per class: { idle, run, roll } of [tex, white]
var bows: Array = []                   ## per tier: { c, f } of [tex, white]
var weap: Array = []
var gem_sp: Array = []
var orb_sp: Array = []
var sack: Array
var chest: Array
var heart: Array
var web: Array
var blade: Texture2D
var sheep: Array = []
var cam := Vector2.ZERO
var _fl: Array = []

static func _white(tex: Texture2D) -> Texture2D:
	var img := tex.get_image()
	img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var a := img.get_pixel(x, y).a
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)

static func _pair(path: String, make_white: bool = false) -> Array:
	var tex: Texture2D = Art.tex(path)
	var w: Texture2D = Art.tex(path + "_w") if Art.has(path + "_w") else (_white(tex) if make_white else tex)
	return [tex, w]

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for i in 4:
		bg.append(Art.tex("bg/stage%d" % i))
		sw.append(_make_sw(i))
		var cols: Array = []
		for c in ST[i].fl: cols.append(Color(c))
		_fl.append(cols)
	for c in 3:
		var s := { "idle": [], "run": [], "roll": [] }
		for i in 2: s.idle.append(_pair("hero/c%d_idle%d" % [c, i]))
		for i in 4: s.run.append(_pair("hero/c%d_run%d" % [c, i]))
		for i in 4: s.roll.append(_pair("hero/c%d_roll%d" % [c, i]))
		hero_set.append(s)
	for i in 3: bows.append({ "c": _pair("weapons/bow%d_c" % i, true), "f": _pair("weapons/bow%d_f" % i, true) })
	weap.append(null)
	for i in [1, 2]: weap.append({ "c": _pair("weapons/weap%d_c" % i, true), "f": _pair("weapons/weap%d_f" % i, true) })
	gem_sp = [_pair("items/gem0"), _pair("items/gem1")]
	orb_sp = [_pair("items/orb0"), _pair("items/orb1")]
	sack = _pair("items/sack"); chest = _pair("items/chest"); heart = _pair("items/heart"); web = _pair("items/web")
	blade = Art.tex("items/blade")
	sheep = [_pair("items/decoy0"), _pair("items/decoy1")]

## The studs set in the floor are not part of the exported background: replay the web's seeded generator to find them.
func _make_sw(ti: int) -> PackedInt32Array:
	var seed_ := [11 + ti * 97]
	var rnd := func() -> float:
		seed_[0] = (seed_[0] * 16807) % 2147483647
		return seed_[0] / 2147483647.0
	var AK: float = (A * A) / (520.0 * 520.0)
	for i in int(ceil(1100 * AK)):
		for k in 4: rnd.call()
	for i in int(ceil(9 * AK)):
		rnd.call(); rnd.call()
		for k in 120: rnd.call()
	for i in int(ceil(520 * AK)):
		rnd.call(); rnd.call()
	for n in ST[ti].decor:
		for i in int(ceil(n * AK)):
			rnd.call(); rnd.call()
	var out := PackedInt32Array()
	for i in int(ceil(90 * AK)):
		var x := int(WALL + 6 + rnd.call() * (A - 2 * WALL - 12))
		var y := int(WALL + 6 + rnd.call() * (A - 2 * WALL - 12))
		var c := int(rnd.call() * 3)
		rnd.call()
		out.append(x); out.append(y); out.append(c)
	return out

func roll_frame(i: int) -> Array:
	return hero_set[g.CI].roll[i]

# ---- primitives ----
func R(x: float, y: float, w: float, hh: float, c: Color) -> void:
	draw_rect(Rect2(x, y, w, hh), c)

## draw centred; with sx/sy the sprite is squashed around its feet (web: spr)
func spr(sp: Array, x: float, y: float, flip: bool, flash_: bool, sx: float = 1.0, sy: float = 1.0, alpha: float = 1.0) -> void:
	var tex: Texture2D = sp[1] if flash_ else sp[0]
	var tw: float = tex.get_width(); var th: float = tex.get_height()
	var w: float = tw; var hh: float = th
	var px: float; var py: float
	if sx == 1.0 and sy == 1.0:
		px = round(x - tw / 2); py = round(y - th / 2)
	else:
		w = maxf(1, round(tw * sx)); hh = maxf(1, round(th * sy))
		px = round(x - w / 2); py = round(y + th / 2 - hh)
	# a negative width mirrors the texture in place: the position stays the top-left corner
	var rect := Rect2(px, py, -w, hh) if flip else Rect2(px, py, w, hh)
	draw_texture_rect(tex, rect, false, Color(1, 1, 1, alpha))

func num(v: int, x: float, y: float, col: Color) -> void:
	var s := str(v)
	x = round(x - s.length() * 2); y = round(y)
	for pass_ in 2:
		var c := INK if pass_ == 0 else col
		var o := 1 if pass_ == 0 else 0
		for i in s.length():
			var d: String = DIG[s.unicode_at(i) - 48]
			for k in 15:
				if d.unicode_at(k) == 49: draw_rect(Rect2(x + i * 4 + k % 3 + o, y + (k * 11 >> 5) + o, 1, 1), c)

func ring(x: float, y: float, r: float, n: int, c: Color, w: float = 2, hh: float = 1, a0: float = 0.0, ky: float = 1.0) -> void:
	for i in n:
		var a: float = float(i) / n * 6.2832 + a0
		draw_rect(Rect2(round(x + cos(a) * r), round(y + sin(a) * r * ky), w, hh), c)

func fill_disc(x: float, y: float, r: float, c: Color, step: int = 2) -> void:
	var dy := -r
	while dy <= r:
		var w: float = round(sqrt(r * r - dy * dy))
		draw_rect(Rect2(round(x - w), round(y + dy), w * 2, step), c)
		dy += step

func disc(x: float, y: float, r: float, p: float, hot: bool) -> void:
	x = round(x); y = round(y)
	var r2: float = r * p
	var dy := -r
	while dy <= r:
		var w: float = round(sqrt(r * r - dy * dy))
		draw_rect(Rect2(x - w, y + dy, w * 2, 1), T_RED25)
		if absf(dy) <= r2:
			var w2: float = round(sqrt(r2 * r2 - dy * dy))
			draw_rect(Rect2(x - w2, y + dy, w2 * 2, 1), T_HOT if hot else T_WARM)
		dy += 1
	var c: Color = WHITE if hot and int(g.t * 16) % 2 == 1 else RED
	var n: int = int(round(r * 1.4))
	ring(x, y, r, n, c, 2, 1, g.t * 1.5)
	R(x - 2, y, 5, 1, c); R(x, y - 2, 1, 5, c)

func _rot(x: float, y: float, a: float) -> void:
	draw_set_transform(Vector2(round(x), round(y)) - cam, a)

func _unrot() -> void:
	draw_set_transform(-cam)

## where an enemy is about to strike, drawn before it moves: a lane, a landing zone or a firing line
func telegraph(e) -> void:
	Trail.mark("예고선 %s:%s" % [e.type, e.pat])
	var p: float = 1.0 if e.st == &"leap" else 1 - e.stT / e.wind
	var locked: bool = e.st == &"leap" or e.stT <= .3
	var pat: StringName = e.pat
	var blink_c: Color = WHITE if locked and int(g.t * 16) % 2 == 1 else RED
	if pat == &"meteor" or pat == &"pool":
		for m in e.mt: disc(m.x, m.y, 16, p, locked)
		return
	if pat == &"blink" or pat == &"boom" or pat == &"burrow":
		disc(e.tx, e.ty, e.R, p, locked)
		return
	if pat == &"beam":
		_rot(e.x, e.y, atan2(e.dy, e.dx))
		var BL: float = e.blen if e.blen > 0 else 280.0
		R(0, -8, BL, 16, Color(177 / 255.0, 62 / 255.0, 83 / 255.0, .22))
		R(0, -1 - round(7 * p), BL, 2 + round(14 * p), Color(1, 205 / 255.0, 117 / 255.0, .6) if locked else T_WARM)
		_unrot()
		return
	if pat == &"pull":                                           # rings closing in on the magnet
		for rr in [92.0, 92 - fmod(p * 3, 1.0) * 70]: ring(e.x, e.y, rr, 40, blink_c)
		return
	if pat == &"howl" or pat == &"spiral":
		var c: Color = WHITE if int(g.t * 12) % 2 == 1 else (RED if pat == &"howl" else LIME)
		ring(e.x, e.y, 10 + p * 26, 30, c, 2, 1, 0.0, .7)
		return
	if pat == &"leap":
		disc(e.tx, e.ty, e.R, p, locked)
		if e.st == &"aim":
			var d: float = Vector2(e.tx - e.x, e.ty - e.y).length()
			if d == 0.0: d = 1.0
			var i := 6.0
			while i < d - e.R:
				R(round(e.x + (e.tx - e.x) / d * i), round(e.y + (e.ty - e.y) / d * i - sin(i / d * PI) * 10), 1, 1, RED)
				i += 5
		return
	if pat == &"shoot" or pat == &"nova" or pat == &"volley" or pat == &"web":
		var n: int = 1 if pat == &"web" else ((e.novaN if e.novaN > 0 else 10) if pat == &"nova" else (5 if e.boss else (3 if e.dasher else 1)))
		var a0: float = atan2(e.dy, e.dx)
		var L: float = (70.0 if pat == &"nova" else e.dlen) * minf(1.0, p * 1.6)
		for k in n:
			var a: float = a0 + float(k) / n * 6.2832 if pat == &"nova" else a0 + (k - (n - 1) / 2.0) * .3
			var i := 8.0
			while i < L:
				R(round(e.x + cos(a) * i), round(e.y + sin(a) * i), 2, 2, blink_c)
				i += 5
		return
	var w: float = e.r * 2 + 2
	var L2: float = e.dlen
	_rot(e.x, e.y, atan2(e.dy, e.dx))
	R(0, -w / 2, L2, w, T_RED25)
	R(0, -w / 2, L2 * p, w, T_HOT if locked else T_WARM)
	var off: int = int(g.t * 30) % 6
	var i2: float = off - 6
	while i2 < L2:
		var a: float = maxf(0, i2); var b: float = minf(L2, i2 + 3)
		if b > a:
			R(a, -w / 2, b - a, 1, blink_c); R(a, w / 2 - 1, b - a, 1, blink_c)
		i2 += 6
	i2 = 10 + off * 2
	while i2 < L2 - 4:
		R(i2, -2, 1, 1, blink_c); R(i2 + 1, -1, 1, 1, blink_c); R(i2 + 2, 0, 1, 1, blink_c); R(i2 + 1, 1, 1, 1, blink_c); R(i2, 2, 1, 1, blink_c)
		i2 += 12
	var k2 := 0.0
	while k2 <= w / 2 + 1:
		R(L2 + k2, -(w / 2 + 1 - k2), 1, 2 * (w / 2 + 1 - k2), blink_c)
		k2 += 1
	_unrot()

## the clock tower: everything is dark except what the hunter's lamp reaches.
## The lamp's stepped circle is one cached texture per radius (drawn once) plus four rects around it,
## instead of several rects per screen row every frame.
var _lamp := {}

func _lamp_tex(r1: int) -> Texture2D:
	if _lamp.has(r1): return _lamp[r1]
	if _lamp.size() > 24: _lamp.clear()
	var n: int = 2 * r1 + 1
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var base := Color(6 / 255.0, 6 / 255.0, 20 / 255.0, 1)
	for dy in range(-r1, r1 + 1):
		var w1: int = int(sqrt(float(r1 * r1 - dy * dy)))
		for dx in range(-r1, r1 + 1):
			var a: float = 0.0
			if dx < -w1 or dx >= w1: a = .68
			else:
				var k: int = -dx if dx < 0 else dx + 1                 # how far from the middle column, as the row spans were cut
				var rr2: int = _lamp_r2; var rr3: int = _lamp_r3
				var w2: int = int(sqrt(float(rr2 * rr2 - dy * dy))) if absi(dy) <= rr2 else 0
				var w3: int = int(sqrt(float(rr3 * rr3 - dy * dy))) if absi(dy) <= rr3 else 0
				if k > w2: a = .68 * .65
				elif k > w3: a = .68 * .65 * .5
			img.set_pixel(dx + r1, dy + r1, Color(base.r, base.g, base.b, a))
	var t := ImageTexture.create_from_image(img)
	_lamp[r1] = t
	return t

var _lamp_r2 := 0
var _lamp_r3 := 0

func darkness(sx: float, sy: float, rad: float) -> void:
	sx = round(sx); sy = round(sy)
	var VW: float = g.VW; var VH: float = g.VH
	var c0 := Color(6 / 255.0, 6 / 255.0, 20 / 255.0, .68)
	var r1: int = int(rad)
	_lamp_r2 = int(rad * .84); _lamp_r3 = int(rad * .66)
	var key: int = r1 * 1000000 + _lamp_r2 * 1000 + _lamp_r3
	if not _lamp.has(key):
		_lamp[key] = _lamp_tex(r1)
		_lamp.erase(r1)
	if sy - r1 > 0: R(0, 0, VW, sy - r1, c0)
	if sy + r1 + 1 < VH: R(0, sy + r1 + 1, VW, VH - (sy + r1 + 1), c0)
	var y0: float = maxf(0, sy - r1); var y1: float = minf(VH, sy + r1 + 1)
	if sx - r1 > 0: R(0, y0, sx - r1, y1 - y0, c0)
	if sx + r1 + 1 < VW: R(sx + r1 + 1, y0, VW - (sx + r1 + 1), y1 - y0, c0)
	draw_texture(_lamp[key], Vector2(sx - r1, sy - r1))

func drawBow(h, hop: float) -> void:
	var B: Dictionary = weap[g.CI] if weap[g.CI] != null else bows[Meta.bow_tier()]
	var img: Array = (B.f if h.drawT > h.drawMax * .5 else B.c) if h.drawT > 0 else (B.f if h.cd > 0 else B.c)
	var pull: float = -round(2 * (1 - h.drawT / h.drawMax)) if h.drawT > 0 else 0.0
	_rot(h.x + (-1 if h.flip else 1), h.y + 2 - hop, h.aim)
	var tex: Texture2D = img[1] if h.hurtT > 0 else img[0]
	draw_texture(tex, Vector2(-3 + pull + (2 if h.shotT > 0 else 0), -(tex.get_height() >> 1)))
	if h.drawT > 0 and h.drawT < h.drawMax * .4: R(9 + pull, -1, 2, 2, WHITE)    # glint on the bolt tip just before release
	_unrot()

func drawHero(h) -> void:
	var hs: Dictionary = hero_set[g.CI]
	var hop: float = sin((1 - h.hopT / HOP_T) * PI) * 4 if h.hopT > 0 else 0.0
	R(round(h.x - 5 + hop / 2), round(h.y + 10), round(10 - hop), 2, SH30)
	if h.rollT > 0:
		spr(hs.roll[int((1 - h.rollT / ROLL_T) * 8) % 4], h.x, h.y + 3, h.rdx < 0, false)
		return
	if h.inv > 0 and h.hurtT <= 0 and int(g.t * 20) % 2 == 1: return
	var fr: Array = hs.run[0] if hop > 0 else (hs.idle[0] if h.drawT > 0 else (hs.run[int(h.walk) % 4] if h.moving else hs.idle[int(g.t * 2.2) % 2]))
	var behind: bool = sin(h.aim) < -.35
	if behind: drawBow(h, hop)
	spr(fr, h.x, h.y - hop, h.flip, h.hurtT > 0, 1.0, 1.08 if hop > 0 else 1.0)
	if not behind: drawBow(h, hop)

func drawEnemy(o, h) -> void:
	var sp: Array = o.frames[int(o.an * o.fps) % 2]
	var sx := 1.0; var sy := 1.0; var ox := 0.0; var oy := 0.0
	var ty: StringName = o.type
	var st: StringName = o.st
	Trail.mark("그림 %s:%s" % [ty, st])
	if ty == &"drone": oy = -6 + sin(o.an * 5) * 1.5
	elif ty == &"screw": oy = -3 + sin(o.an * 14)
	elif ty == &"organ":
		if st != &"spawn": ring(o.x, o.y, 8 + fmod(o.an * 30, 54.0), 24, Color(1, 205 / 255.0, 117 / 255.0, .5), 1, 1, 0.0, .8)
	elif ty == &"tin" or ty == &"doll" or ty == &"dollmini" or ty == &"bomb" or ty == &"magnet" or ty == &"lamp" or ty == &"hammer" or ty == &"knight" or ty == &"claw":
		oy = -absf(sin(o.an * 9))
	elif o.boss: sy = 1 + .03 * sin(o.an * 4)
	if st == &"aim":
		ox = 1.0 if int(g.t * 40) % 2 == 1 else -1.0
		sx *= 1.12; sy *= .84
	elif st == &"dash":
		sx *= 1.22; sy *= .82
	elif st == &"leap":
		sx *= .9; sy *= 1.15; oy -= o.z
	elif st == &"rest":
		sy *= .88; sx *= 1.06
	if o.fl > 0:
		sx *= 1.18; sy *= .82
	var sph: float = sp[0].get_height()
	var base: float = o.y + sph / 2
	if st == &"spawn":
		var p: float = 1 - o.stT / .45
		R(round(o.x - o.r - 2), round(base - 2), o.r * 2 + 4, 3, Color("5d275d"))
		R(round(o.x - o.r), round(base - 1), o.r * 2, 1, INK)
		spr(sp, o.x, o.y, o.x > h.x, true, 1.0, maxf(.1, p))
		return
	if o.wob > 0:                                                # recoil from a bolt
		var w: float = sin(o.wob * 75) * 2.4 * (o.wob / .3)
		ox += o.wdx * w; oy += o.wdy * w
	var sh: float = maxf(2, o.r - o.z / 4) if st == &"leap" else o.r
	R(round(o.x - sh), round(base - 1), round(sh * 2), 2, SH30)
	var flip: bool = (o.tx < o.sx0) if st == &"leap" else ((o.dx < 0) if (st == &"aim" or st == &"dash") else (o.x > h.x))
	spr(sp, o.x + ox, o.y + oy, flip, o.fl > 0, sx, sy)
	if o.loot > 0:
		R(round(o.x - 1), round(o.y + oy - sph / 2 - 4), 3, 3, CYAN)
		R(round(o.x), round(o.y + oy - sph / 2 - 3), 1, 1, WHITE)
	for b in o.stuck:                                            # bolts stuck in the body, quivering
		var q: float = sin(b.t * 60) * (b.t / .7) * 1.2
		var bx: float = o.x + ox + b.ox - b.uy * q; var by: float = o.y + oy + b.oy + b.ux * q
		for i in 6: R(round(bx - b.ux * i), round(by - b.uy * i), 1, 1, WOOD if i < 4 else GOLD)

func _draw() -> void:
	if g == null or g.state == "idle" or g.h == null: return
	Trail.frame()
	var h = g.h
	var VW: float = g.VW; var VH: float = g.VH
	var gt: float = g.t
	var camX: float = h.x - VW / 2; var camY: float = h.y - VH / 2
	camX = (A - VW) / 2 if VW >= A else clampf(camX, 0, A - VW)
	camY = (A - VH) / 2 if VH >= A else clampf(camY, 0, A - VH)
	if g.shake > 0:
		camX += (randf() - .5) * 2.5; camY += (randf() - .5) * 2.5
	cam = Vector2(round(camX), round(camY))
	camX = cam.x; camY = cam.y
	draw_set_transform(Vector2.ZERO)
	R(0, 0, VW, VH, Color("0f101c"))
	var si: int = g.stage % 4
	var T: Dictionary = ST[si]
	draw_set_transform(-cam)
	draw_texture(bg[si], Vector2.ZERO)

	var stem := Color(String(T.stem))
	var studs: PackedInt32Array = sw[si]
	var fl: Array = _fl[si]
	var i := 0
	while i < studs.size():                                      # rivets and studs set in the floor: dull, never bright
		var x: int = studs[i]; var y: int = studs[i + 1]
		if not (x < camX - 4 or x > camX + VW + 4 or y < camY - 4 or y > camY + VH + 4):
			R(x, y, 3, 3, stem)
			var c: Color = fl[studs[i + 2]]
			R(x, y, 2, 2, Color(c.r, c.g, c.b, .55))
		i += 3
	for q in g.pools:                                            # scalding ground
		if q.t < .6 and int(gt * 14) % 2 == 1: continue
		fill_disc(q.x, q.y, q.R, Color(244 / 255.0, 244 / 255.0, 244 / 255.0, .4) if q.steam else Color(138 / 255.0, 74 / 255.0, 140 / 255.0, .45))
		var pc: Color = WHITE if q.steam else LIME
		for k in 5:
			var a: float = k * 1.26 + q.x
			var r: float = (q.R - 4) * fmod(k * .37 + gt * .5, 1.0)
			R(round(q.x + cos(a) * r), round(q.y + sin(a) * r - fmod(gt * 6 + k * 3, 5.0)), 2, 2, pc)
	for e in g.en:
		if e.st == &"aim" or e.st == &"leap": telegraph(e)
	for z in g.zones:                                            # ground marks of the strategy skills
		if z.t < .6 and int(gt * 14) % 2 == 1: continue
		var zk: String = z.k
		Trail.mark("장판 " + zk)
		if zk == "pasture" or zk == "whirl":
			var gr: bool = zk == "pasture"
			fill_disc(z.x, z.y, z.R, Color(167 / 255.0, 240 / 255.0, 112 / 255.0, .22) if gr else Color(239 / 255.0, 125 / 255.0, 87 / 255.0, .16))
			if gr: ring(z.x, z.y, z.R, 30, LIME, 1, 3, gt * .6)
			else:
				for k in 60:
					var a: float = k * .5 - gt * 7; var r: float = z.R * (k / 60.0)
					R(round(z.x + cos(a) * r), round(z.y + sin(a) * r), 2, 2, ORANGE if k % 3 != 0 else GOLD)
		elif zk == "trail":
			var k := 0.0
			while k < z.L:
				var hh: float = 3 + (int(k / 5) + int(gt * 12)) % 4
				R(round(z.x + z.ux * k - 2), round(z.y + z.uy * k + 6 - hh), 4, hh, ORANGE)
				R(round(z.x + z.ux * k - 1), round(z.y + z.uy * k + 7 - hh), 2, hh - 2, GOLD)
				k += 5
		elif zk == "pillar":
			fill_disc(z.x, z.y, z.R, Color(239 / 255.0, 125 / 255.0, 87 / 255.0, .22))
			ring(z.x, z.y, z.R, 26, ORANGE, 2, 1, gt * 2)
		elif zk == "part":
			var f: int = int(gt * 10)
			var k := 0
			while k < z.L:
				for sg in [-1.0, 1.0]:
					var x: float = z.x + z.ux * k - z.uy * sg * z.W; var y: float = z.y + z.uy * k + z.ux * sg * z.W
					var hh: float = 3 + ((k >> 2) + f) % 3
					R(round(x), round(y - hh), 3, hh + 1, BLUE)
					R(round(x), round(y - hh), 3, 1, WHITE if ((k >> 2) + f) % 3 == 0 else CYAN)
				k += 4

	var N: int = int(round(h.rng * .45))                         # range ring
	ring(h.x, h.y, h.rng, N, Color(244 / 255.0, 244 / 255.0, 244 / 255.0, .28), 1, 1, gt * .25)
	for gm in g.gems:
		var kind: int = gm.kind
		var gx: float = gm.x; var gy: float = gm.y
		if gx < camX - 12 or gx > camX + VW + 12 or gy < camY - 12 or gy > camY + VH + 12: continue
		if kind == 0:
			spr(gem_sp[0 if int(gt * 1.5 + gm.ph) % 6 != 0 else 1], gx, gy, false, false)
			continue
		var b: float = sin(gt * 4 + gm.ph) * 1.2
		R(round(gx - 2), round(gy + 4), 4, 1, SH25)
		if kind == 3: spr(sack, gx, gy + b - 2, false, int(gt * 4) % 4 == 0)
		elif kind == 2: spr(chest, gx, gy + b - 2, false, int(gt * 4) % 4 == 0)
		else: spr(heart, gx, gy + b, false, false, 1 + .1 * sin(gt * 8), 1.0)
	for f in g.fx:
		if f.k == "ghost": spr(f.sp, f.x, f.y, f.flip, true, 1.0, 1.0, .45 * f.t / f.T)
	var list: Array = []
	for e in g.en:
		if e.x < camX - 60 or e.x > camX + VW + 60 or e.y < camY - 70 or e.y > camY + VH + 60: continue
		list.append(e)
	list.append(h)
	list.sort_custom(func(a, b) -> bool: return a.y < b.y)
	for o in list:
		if o == h: drawHero(h)
		else: drawEnemy(o, h)
	if h.orbit > 0:                                              # circling pillars of fire
		var n: int = h.orbit + 1
		for k in n:
			var a: float = h.orbA + float(k) / n * 6.2832
			var px: float = round(h.x + cos(a) * 36); var py: float = round(h.y + sin(a) * 30)
			var f: int = int(g.t0r * 12 + k) % 2
			R(px - 4, py + 5, 8, 2, SH25)
			R(px - 4, py - 6, 8, 12, RED); R(px - 3, py - 10 - f, 6, 4, RED)
			R(px - 3, py - 5, 6, 10, ORANGE); R(px - 2 + f, py - 12, 3, 7, ORANGE)
			R(px - 1, py - 3, 3, 8, GOLD); R(px - 1 + f, py - 8, 1, 5, GOLD)
	for b in g.blades:                                           # the spinning blade
		_rot(b.x, b.y, b.t * 22)
		draw_texture(blade, Vector2(-blade.get_width() / 2.0, -blade.get_height() / 2.0))
		_unrot()
		R(round(b.x - b.ux * 5), round(b.y - b.uy * 5), 1, 1, Color(244 / 255.0, 244 / 255.0, 244 / 255.0, .5))

	for f in g.fx:
		var p: float = 1 - f.t / f.T
		var fk: String = f.k
		Trail.mark("효과 " + fk)
		if fk == "die": spr(f.sp, f.x, f.y, f.flip, true, 1 + p * .7, maxf(.08, 1 - p))
		elif fk == "spark":
			var big: bool = f.big
			var r: float = (3 if big else 2) + round(p * (5 if big else 3))
			var c: Color = WHITE if p < .5 else GOLD
			R(round(f.x - r), round(f.y), r * 2 + 1, 1, c); R(round(f.x), round(f.y - r), 1, r * 2 + 1, c)
			if big:
				for q in [[-1, -1], [1, -1], [-1, 1], [1, 1]]: R(round(f.x + q[0] * (r - 1)), round(f.y + q[1] * (r - 1)), 1, 1, c)
		elif fk == "land":
			ring(f.x, f.y, f.R * (.5 + p * .8), 22, WHITE if p < .5 else DUST, 2, 1, 0.0, .7)
		elif fk == "beam":
			var BL: float = f.L
			_rot(f.x, f.y, atan2(f.uy, f.ux))
			var w: float = maxf(1, round(8 * (1 - p)))
			R(0, -w, BL, w * 2, ORANGE); R(0, -ceil(w * .6), BL, ceil(w * 1.2), GOLD); R(0, -1, BL, 2, WHITE)
			_unrot()
		elif fk == "bolt":
			R(round(f.x - 2), round(f.y - 130), 5, 130, ORANGE); R(round(f.x - 1), round(f.y - 130), 3, 130, GOLD); R(round(f.x), round(f.y - 130), 1, 130, WHITE)
		elif fk == "blast":                                      # rings of sound
			var bc: Color = (f.c if f.has("c") else GOLD) if p < .6 else WHITE
			for m in [1.0, .72, .45]:
				var r: float = f.R * p * m
				ring(f.x, f.y, r, maxi(12, int(round(r * .5))), bc, 2, 2)
		elif fk == "ring":
			ring(f.x, f.y, 6 + p * 34, 28, GOLD if p < .5 else WHITE, 2, 2)
	var ci: int = g.CI
	for a in g.ar:                                               # bolts with a fading trail
		var ax: float = a.x; var ay: float = a.y
		if ci == 1 and not a.fire:
			R(round(ax - 2), round(ay - 2), 5, 5, INK); R(round(ax - 1), round(ay - 1), 3, 3, STEEL); R(round(ax - 1), round(ay - 1), 1, 1, WHITE)
			continue
		var fire: bool = ci == 2 or a.fire or a.ex
		for k in 8:
			var c: Color
			if fire: c = WHITE if k == 0 else (GOLD if k < 3 else (ORANGE if k < 6 else Color(239 / 255.0, 125 / 255.0, 87 / 255.0, .4)))
			else: c = WHITE if k == 0 else (STEEL if k == 1 else (WOOD if k < 4 else (GOLD if k == 4 else Color(244 / 255.0, 244 / 255.0, 244 / 255.0, .3))))
			R(round(ax - a.ux * k), round(ay - a.uy * k), 1, 1, c)
	if g.decoy != null:
		var dc: Dictionary = g.decoy
		R(round(dc.x - 5), round(dc.y + 3), 10, 2, SH30)
		if not (dc.t < .8 and int(gt * 14) % 2 == 1): spr(sheep[int(gt * 5) % 2], dc.x, dc.y - absf(sin(gt * 9)) * 2, h.x < dc.x, false)
	for b in g.bushes:                                           # the fire turret
		if b.t < .8 and int(gt * 14) % 2 == 1: continue
		R(round(b.x - 7), round(b.y - 5), 14, 10, INK); R(round(b.x - 6), round(b.y - 4), 12, 8, Color("38b764"))
		R(round(b.x - 4), round(b.y), 3, 3, Color("257179")); R(round(b.x + 2), round(b.y - 2), 2, 2, Color("257179"))
		for y in 12:
			var w: float = maxf(1, round(5 - y * .4 + sin(gt * 14 + y) * 1.2))
			R(round(b.x - w), round(b.y - 5 - y), w * 2, 1, GOLD if y < 7 else ORANGE)
	if h.buffT > 0:
		for k in 8:
			var a: float = k / 8.0 * 6.283 + gt * 3
			R(round(h.x + cos(a) * 12), round(h.y - 2 + sin(a) * 12 - fmod(gt * 20 + k * 5, 8.0)), 2, 2, GOLD if k % 2 == 1 else WHITE)
	for z in g.zones:                                            # the pillar of fire itself
		if z.k != "pillar" or (z.t < .6 and int(gt * 14) % 2 == 1): continue
		for y in 40:
			var w: float = maxf(1, round((5 + y * .6 if y < 6 else 8.6 - (y - 6) * .22) + sin(gt * 14 + y * .7) * 1.4))
			var x: float = z.x + sin(gt * 9 + y * .35) * (y / 16.0)
			R(round(x - w), round(z.y + 4 - y), w * 2, 1, ORANGE)
			var w2: float = round(w * .55)
			R(round(x - w2), round(z.y + 4 - y), w2 * 2, 1, GOLD)
			if y < 24:
				var w3: float = maxf(1, round(w * .22))
				R(round(x - w3), round(z.y + 4 - y), w3 * 2, 1, WHITE)
	for q in g.stones:
		R(round(q.x - 2), round(q.y - 2), 5, 5, INK); R(round(q.x - 1), round(q.y - 1), 3, 3, STEEL); R(round(q.x - 1), round(q.y - 1), 1, 1, WHITE)
	if h.shade > 0 and not (h.shade < .8 and int(gt * 14) % 2 == 1):   # the wind screen: two white wings folded round the hunter
		for sg in [-1.0, 1.0]:
			for k in 9:
				var a: float = -1.57 + sg * (.35 + k * .3) + sin(gt * 5) * .08 * sg
				var r: float = 22 - absf(k - 4) * .6
				var x: float = h.x + cos(a) * r; var y: float = h.y + sin(a) * r * .85
				R(round(x - 1), round(y - 2), 3, 5, WHITE if k % 2 == 1 else Color("c0cbdc"))
				R(round(x), round(y - 3), 1, 1, GOLD)
	for w in g.waves:                                            # the shock wave
		_rot(w.x, w.y, atan2(w.uy, w.ux))
		var f: int = int(gt * 30)
		for y in range(-28, 29):
			var c: float = round(6 - y * y / 130.0)
			if posmod(y + f, 3) == 0: R(c - 12, y, 8, 2, Color(1, 205 / 255.0, 117 / 255.0, .4))
			R(c - 4, y, 4, 2, GOLD)
			R(c, y, 2, 2, WHITE)
		_unrot()
	var trail := Color(239 / 255.0, 125 / 255.0, 87 / 255.0, .6)
	var orb: Array = orb_sp[int(gt * 10) % 2]
	for s in g.shots:                                            # enemy shots
		var sx: float = s.x; var sy: float = s.y
		R(round(sx - s.vx * .04), round(sy - s.vy * .04), 2, 2, trail)
		R(round(sx - s.vx * .08), round(sy - s.vy * .08), 1, 1, trail)
		spr(web if s.web else orb, sx, sy, false, false)
	for p in g.pt:
		var s: float = 2.0 if p.l > .2 else 1.0
		draw_rect(Rect2(round(p.x), round(p.y), s, s), p.c)
	for n in g.nums:
		var c: Color = n.c
		num(n.v, n.x, n.y - (sin(minf(1.0, (.7 - n.t) * 6) * PI) * 4 if n.big else 0.0), GOLD if c.a == 0 else c)
	draw_set_transform(Vector2.ZERO)
	if T.has("tint"): R(0, 0, VW, VH, T.tint)
	if g.slowT > 0: R(0, 0, VW, VH, Color(65 / 255.0, 166 / 255.0, 246 / 255.0, .14))
	if T.get("dark", false): Trail.mark("어둠 r%d" % int(h.rng + 28))
	if T.get("dark", false): darkness(h.x - camX, h.y - camY, h.rng + 28 + int(gt * 9) % 2)
	if g.fade > 0: R(0, 0, VW, VH, Color(244 / 255.0, 244 / 255.0, 244 / 255.0, minf(.85, g.fade * 1.7)))
	if g.flash > 0: R(0, 0, VW, VH, Color(177 / 255.0, 62 / 255.0, 83 / 255.0, minf(1.0, g.flash * 2)))
