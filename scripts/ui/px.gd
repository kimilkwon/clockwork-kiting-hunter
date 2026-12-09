extends RefCounted
## Small pixel-art UI kit shared by the menu screens: colours from the web CSS, flat boxes, labels and chunky buttons.

const PxButton := preload("res://scripts/ui/px_button.gd")

const C_GREY := Color("#566c86")
const C_CYAN := Color("#73eff7")
const C_PINK := Color("#d77bba")
const C_DARK := Color("#0f101c")
const C_LINE := Color("#333c57")
const C_QUIET := Color("#d5dcea")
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

static func panel(bg: Color, border: Color, bw: int, px: int = 0, py: int = 0) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(bg, border, bw, px, py))
	return p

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

## Chunky button: 2px paper border, hard 3px drop shadow, text shifts when pressed.
static func button(text: String, bg: Color, fg: Color, min_size: Vector2, pad_x: int = 10) -> Button:
	var b: Button = PxButton.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS      # lets a touch drag that starts on a button still scroll the list
	b.custom_minimum_size = min_size
	b.set_meta("pad_w", 2 * (2 + pad_x))
	b.add_theme_font_override("font", font())
	b.add_theme_font_size_override("font_size", 12)
	var n := box(bg, Data.C_PAPER, 2, pad_x, 4)
	var h := box(bg.lightened(0.12), Data.C_PAPER, 2, pad_x, 4)
	var p := box(bg.darkened(0.15), Data.C_PAPER, 2, pad_x, 4)
	p.content_margin_left += 2; p.content_margin_right -= 2
	p.content_margin_top += 2; p.content_margin_bottom -= 2
	var d := box(C_GREY, Data.C_DIM, 2, pad_x, 4)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("hover_pressed", p)
	b.add_theme_stylebox_override("disabled", d)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, fg)
	b.add_theme_color_override("font_disabled_color", Data.C_DIM)
	return b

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
