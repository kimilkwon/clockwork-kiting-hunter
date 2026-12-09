extends RefCounted
## Controls of the menu screens, dressed with the shared clockwork kit (scripts/ui/kit.gd): labels, plate buttons, plates, slots.

const PxButton := preload("res://scripts/ui/px_button.gd")

const C_GREY := Kit.STEEL
const C_CYAN := Kit.CYAN
const C_LINE := Kit.LINE
const C_QUIET := Kit.PALE
const C_OVER := Color(15 / 255.0, 16 / 255.0, 28 / 255.0, 0.72)

static var _font: FontFile

## The project font with every kind of smoothing off, so the pixel glyphs stay crisp at 12 / 24 px.
static func font() -> FontFile:
	if _font == null:
		_font = (load("res://fonts/Galmuri11.ttf") as FontFile).duplicate()
		_font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		_font.hinting = TextServer.HINTING_NONE
		_font.generate_mipmaps = false
	return _font

static func box(bg: Color, border: Color, bw: int, px: int = 0, py: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(0)
	s.anti_aliasing = false
	s.content_margin_left = bw + px
	s.content_margin_right = bw + px
	s.content_margin_top = bw + py
	s.content_margin_bottom = bw + py
	return s

## wrap_w > 0: the label wraps at that width (and reports its real height straight away).
static func label(text: String, col: Color, size: int = 12, wrap_w: float = 0.0, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = align as HorizontalAlignment
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap_w > 0.0:
		l.text = wrap_text(text, wrap_w, size)
		l.set_meta("raw", text)
		l.add_theme_constant_override("line_spacing", 4)
		l.custom_minimum_size.x = wrap_w
	return l

## Breaks lines at spaces only (CSS word-break: keep-all), so a Korean word is never cut in half.
## Doing it here instead of Label autowrap also means the label knows its height at once.
static func wrap_text(text: String, w: float, size: int = 12) -> String:
	var f := font()
	var out: PackedStringArray = []
	for para in text.split("\n"):
		var line := ""
		for word in para.split(" "):
			var t: String = word if line == "" else line + " " + word
			if line != "" and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > w:
				out.append(line)
				line = word
			else:
				line = t
		out.append(line)
	return "\n".join(out)

static func shadowed(l: Label, off: int) -> Label:
	l.add_theme_color_override("font_shadow_color", Color.BLACK)
	l.add_theme_constant_override("shadow_offset_x", off)
	l.add_theme_constant_override("shadow_offset_y", off)
	l.add_theme_constant_override("shadow_outline_size", 0)
	return l

static func text_w(text: String, size: int = 12) -> float:
	return ceil(font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)

## Metal plate button of the kit. variant: primary | secondary | neutral | danger (see Kit).
## Up, lit under the pointer, 2px down while pressed, flat and dull when disabled.
static func button(text: String, variant: String, min_size: Vector2, pad_x: int = 10) -> Button:
	var b: Button = PxButton.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS      # lets a touch drag that starts on a button still scroll the list
	b.custom_minimum_size = min_size
	b.set_meta("pad_w", 2 * (2 + pad_x))
	b.add_theme_font_override("font", font())
	b.add_theme_font_size_override("font_size", 12)
	var cx: float = 2 + pad_x
	var up := [4.0, 4.0 + Kit.LIP]                  # content margins top / bottom: the text sits on the face, not on the lip
	var down := [4.0 + Kit.PRESS, 4.0]
	b.add_theme_stylebox_override("normal", Kit.box("ui_btn_%s_n" % variant, Kit.BTN_M, cx, up[0], up[1]))
	b.add_theme_stylebox_override("hover", Kit.box("ui_btn_%s_h" % variant, Kit.BTN_M, cx, up[0], up[1]))
	var p := Kit.box("ui_btn_%s_p" % variant, Kit.BTN_M, cx, down[0], down[1])
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("hover_pressed", p)
	b.add_theme_stylebox_override("disabled", Kit.box("ui_btn_off", Kit.BTN_M, cx, down[0], down[1]))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var fg: Color = Kit.button_fg(variant)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, fg)
	b.add_theme_color_override("font_disabled_color", Kit.button_fg(variant, "off"))
	return b

## A dark plate with a 1px line of the given colour (rows of a list). Content margins as a 2px border plus the padding.
static func plate(line: Color, px: int = 0, py: int = 0) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kit.box("ui_plate", [5, 5, 5, 5], 2 + px, 2 + py, 2 + py))
	p.draw.connect(func() -> void: Kit.nine(p, "ui_plate_line", Rect2(Vector2.ZERO, p.size), 5, 5, line))
	return p

## A recessed square for an icon.
static func slot(pad: int = 0) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kit.box("ui_slot", [5, 5, 5, 5], 3 + pad, 3 + pad, 3 + pad))
	return p

## The cards' name plate with a centred label on it (selectors).
static func nameplate(l: Label, w: float, h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void: Kit.nameplate(c, Rect2(Vector2.ZERO, c.size)))
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	c.add_child(l)
	return c

## Section heading: the text, then a rule running to the right edge.
static func head(text: String, w: float) -> Label:
	var l := label(text, Kit.CYAN, 12, w)
	l.draw.connect(func() -> void:
		if l.get_line_count() > 1: return
		var x: float = text_w(text) + 8
		if l.size.x - x < 12: return
		Kit.rule(l, x, floor(l.size.y / 2), l.size.x - x - 1))
	return l

## A thin brass rule with studs at its ends, centred in a w wide box.
static func rule(w: float, len: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, 5)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void: Kit.rule(c, floor((c.size.x - len) / 2), 2, len))
	return c

## Sprite drawn at an integer scale inside a fixed box.
static func sprite(tex: Texture2D, scale: int, box_size: Vector2 = Vector2.ZERO) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = tex.get_size() * scale if box_size == Vector2.ZERO else box_size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t
