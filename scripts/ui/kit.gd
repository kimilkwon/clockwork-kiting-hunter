class_name Kit
## The clockwork UI kit shared by the menu screens and the hunt HUD: colours and the drawing of
## panels, title bands, buttons, plates, slots and gauges. Art: assets/ui/ui_*.png
## (tools/make_card_art.py for the panel and the cards, tools/make_ui_art.py for the rest).
## Everything is drawn in UI units (one texel = one unit) on a CanvasItem that is scaled by an integer.

const INK := Color("1a1c2c")
const DEEP := Color("0f101c")        ## outlines of the art, troughs
const PAPER := Color("f4f4f4")
const PALE := Color("d5dcea")        ## long body text
const DIM := Color("b9c4d8")         ## secondary text
const GOLD := Color("ffcd75")
const GOLD_HI := Color("fff1b8")
const BRASS := Color("c8862e")
const BRASS_DK := Color("7a4a1e")
const STEEL := Color("566c86")
const STEEL_HI := Color("8a9cb8")
const LINE := Color("333c57")
const RED := Color("b13e53")
const ORANGE := Color("ef7d57")
const GREEN := Color("38b764")
const GREEN_HI := Color("a7f070")
const BLUE := Color("41a6f6")
const CYAN := Color("73eff7")
const PURPLE := Color("5d275d")
const NAVY := Color("29366f")        ## the lit title band
const PANEL := Color("1b2147")       ## the panel's plate
const PLATE := Color("0f1226")       ## dark plates on the panel
const SHADE := Color(10 / 255.0, 11 / 255.0, 22 / 255.0, .78)    ## what lies under an overlay

## Buttons. Variants: primary (green enamel in brass: the one thing to do), secondary (brass plate),
## neutral (steel plate), danger (red enamel), slot (dark face in brass: holds an icon).
const BTN_FG := {
	"primary": Color("10241a"), "secondary": Color("2b1a0e"), "neutral": Color("f4f4f4"),
	"danger": Color("f4f4f4"), "slot": Color("f4f4f4"), "off": Color("8a9cb8"),
}
const BTN_M := [5, 6, 5, 7]          ## 9-patch margins of ui_btn_*: left, top, right, bottom
const PRESS := 2                     ## a pressed plate sits this much lower
const LIP := 2                       ## the edge under a plate that is up

static var _sb := {}

## Cached 9-patch (or 3-slice with mt = mb = 0) of assets/ui/<key>.png. Shared: draw with it at once, do not keep it.
static func sb(key: String, ml: int, mt: int, mr: int = -1, mb: int = -1) -> StyleBoxTexture:
	if not _sb.has(key):
		var s := StyleBoxTexture.new()
		s.texture = Art.tex("ui/" + key)
		s.texture_margin_left = ml; s.texture_margin_right = ml if mr < 0 else mr
		s.texture_margin_top = mt; s.texture_margin_bottom = mt if mb < 0 else mb
		_sb[key] = s
	return _sb[key]

static func nine(ci: CanvasItem, key: String, r: Rect2, ml: int, mt: int, mod: Color = Color.WHITE, mr: int = -1, mb: int = -1) -> void:
	var s := sb(key, ml, mt, mr, mb)
	s.modulate_color = mod
	s.draw(ci.get_canvas_item(), r)

## A stylebox of its own for a Control (content margins: left/right cx, top ct, bottom cb).
static func box(key: String, m: Array, cx: float, ct: float, cb: float) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = Art.tex("ui/" + key)
	s.texture_margin_left = m[0]; s.texture_margin_top = m[1]
	s.texture_margin_right = m[2]; s.texture_margin_bottom = m[3]
	s.content_margin_left = cx; s.content_margin_right = cx
	s.content_margin_top = ct; s.content_margin_bottom = cb
	return s

# ---- text ----
static func tw(f: Font, s: String, fs: int = 12) -> float:
	return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x

## align: 0 = starts at x, 1 = centred on x, 2 = ends at x. shadow: hard drop shadow of that many units.
static func tx(ci: CanvasItem, f: Font, s: String, x: float, y: float, col: Color, fs: int = 12, align: int = 0, shadow: int = 1) -> void:
	var w := tw(f, s, fs)
	var px: float = round(x - (w / 2 if align == 1 else (w if align == 2 else 0.0)))
	var py: float = round(y) + f.get_ascent(fs)
	if shadow > 0: ci.draw_string(f, Vector2(px + shadow, py + shadow), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, col.a))
	ci.draw_string(f, Vector2(px, py), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

## Label text made to carry at 12px (the cards' tags): glyphs set `gap` apart, bright on a dark plate, hard shadow. Centred on x.
static func label_w(f: Font, s: String, gap: int = 2) -> float:
	var w := 0.0
	for i in s.length(): w += ceil(tw(f, s[i])) + (gap if i > 0 else 0)
	return w

static func label(ci: CanvasItem, f: Font, s: String, x: float, y: float, col: Color, gap: int = 2) -> void:
	var px: float = round(x - label_w(f, s, gap) / 2)
	var py: float = round(y) + f.get_ascent(12)
	for i in s.length():
		var ch := s[i]
		ci.draw_string(f, Vector2(px + 1, py + 1), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.BLACK)
		ci.draw_string(f, Vector2(px, py), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, col)
		px += ceil(tw(f, ch)) + gap

# ---- panel and title band ----
## The brass-rimmed plate every screen and overlay sits on. p = the plate inside the rim, head = height of the lit title band.
static func panel(ci: CanvasItem, p: Rect2, head: float = 50.0) -> void:
	ci.draw_rect(Rect2(p.position + Vector2(1, 2), p.size + Vector2(10, 12)), Color(0, 0, 0, .5))
	nine(ci, "ui_panel", p.grow(6), 16, 16)
	if head > 0:
		ci.draw_rect(Rect2(p.position, Vector2(p.size.x, head)), NAVY)
		ci.draw_texture_rect(Art.tex("ui/ui_dither"), Rect2(p.position.x, p.position.y + head, p.size.x, 2), true, NAVY)
	ci.draw_rect(Rect2(p.position, Vector2(p.size.x, 1)), Color(0, 0, 0, .35))      # the rim's shadow on the plate
	ci.draw_rect(Rect2(p.position, Vector2(1, p.size.y)), Color(0, 0, 0, .25))

## The furniture of a title: a small gear and a rule on either side of a text of width w centred on cx.
## The rules run out to x0 on the left and x1 on the right. my = the text's middle line.
static func title_rules(ci: CanvasItem, cx: float, my: float, w: float, x0: float, x1: float) -> void:
	var half: float = ceil(w / 2)
	if cx - half - 20 - 8 < x0: return                               # not even room for the gears
	for sd in [-1.0, 1.0]:
		var gx: float = cx + sd * (half + 20)
		ci.draw_texture(Art.tex("ui/ui_title_gear"), Vector2(gx - 8, my - 8))
		var a: float = x0 if sd < 0 else cx + half + 30
		var b: float = cx - half - 30 if sd < 0 else x1
		if b - a < 6: continue
		ci.draw_rect(Rect2(a, my, b - a, 1), BRASS)
		ci.draw_rect(Rect2(a, my + 1, b - a, 1), Color(0, 0, 0, .4))
		ci.draw_rect(Rect2((a - 1) if sd < 0 else (b - 2), my - 1, 3, 3), GOLD)

## Title in gold with its gears and rules. y = top of the text.
static func title(ci: CanvasItem, f: Font, s: String, cx: float, y: float, fs: int, x0: float, x1: float) -> void:
	tx(ci, f, s, cx, y, GOLD, fs, 1, 2 if fs == 24 else 1)
	title_rules(ci, round(cx), y + (15.0 if fs == 24 else 8.0), tw(f, s, fs), x0, x1)

## A thin brass rule with a stud at either end (separates groups inside a panel).
static func rule(ci: CanvasItem, x: float, y: float, w: float) -> void:
	ci.draw_rect(Rect2(x, y, w, 1), BRASS)
	ci.draw_rect(Rect2(x, y + 1, w, 1), Color(0, 0, 0, .4))
	ci.draw_rect(Rect2(x - 1, y - 1, 3, 3), GOLD)
	ci.draw_rect(Rect2(x + w - 2, y - 1, 3, 3), GOLD)

# ---- buttons ----
## state: "n" up, "h" hover, "p" pressed, "off" disabled.
static func button(ci: CanvasItem, r: Rect2, variant: String, state: String = "n") -> void:
	var key: String = "ui_btn_off" if state == "off" else "ui_btn_%s_%s" % [variant, state]
	nine(ci, key, r, BTN_M[0], BTN_M[1], Color.WHITE, BTN_M[2], BTN_M[3])

## Where the face of a button r lies in that state (what is drawn on it is centred here).
static func button_face(r: Rect2, state: String = "n") -> Rect2:
	if state == "p" or state == "off": return Rect2(r.position.x, r.position.y + PRESS, r.size.x, r.size.y - PRESS)
	return Rect2(r.position, Vector2(r.size.x, r.size.y - LIP))

static func button_fg(variant: String, state: String = "n") -> Color:
	return BTN_FG["off" if state == "off" else variant]

# ---- plates, slots, gauges ----
## A dark plate with a 1px line of the given colour inside its outline (rows of a list, blocks of figures).
static func plate(ci: CanvasItem, r: Rect2, line: Color = STEEL) -> void:
	nine(ci, "ui_plate", r, 5, 5)
	nine(ci, "ui_plate_line", r, 5, 5, line)

## A recessed square (icon boxes, gear tiles); rim = the colour of its 2px rim.
static func slot(ci: CanvasItem, r: Rect2, rim: Color = LINE, a: float = 1.0) -> void:
	nine(ci, "ui_slot", r, 5, 5, Color(1, 1, 1, a))
	if rim != LINE: nine(ci, "ui_slot_line", r, 5, 5, Color(rim, a))

## The cards' name plate: dark band, brass lines, a rivet at either end. Carries its 2px shadow below r.
static func nameplate(ci: CanvasItem, r: Rect2) -> void:
	nine(ci, "ui_nameplate", Rect2(r.position, r.size + Vector2(0, 2)), 6, 2, Color.WHITE, 6, 4)

## A brass tube with a fill: r = the whole gauge (3 units of tube all round), frac 0..1, fill / lit = the fill and its top rows.
static func gauge(ci: CanvasItem, r: Rect2, frac: float, fill: Color, lit: Color) -> void:
	nine(ci, "ui_gauge", r, 4, 4)
	var w: float = round((r.size.x - 6) * clampf(frac, 0.0, 1.0))
	if w <= 0: return
	ci.draw_rect(Rect2(r.position.x + 3, r.position.y + 3, w, r.size.y - 6), fill)
	ci.draw_rect(Rect2(r.position.x + 3, r.position.y + 3, w, maxf(1.0, floor((r.size.y - 6) / 4))), lit)

## The outline that marks a thing as chosen / ready: 2 units, hugging r from outside.
static func ring(ci: CanvasItem, r: Rect2, col: Color) -> void:
	nine(ci, "ui_card_sel", r.grow(2), 14, 14, col)
