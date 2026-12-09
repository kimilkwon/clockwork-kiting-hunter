extends CanvasLayer
## Everything outside a hunt (web: the #menu, #train, #gear, #quest and #lore overlays).
## The screens are rebuilt from Meta.d whenever something changes, the way the web version re-renders its HTML.
## Layout is done in logical pixels on `root`, which is scaled by the integer `ui_scale`, so the pixel font
## and the sprites stay crisp at any window size.

signal start_requested

const Px := preload("res://scripts/ui/px.gd")
const GearTile := preload("res://scripts/ui/gear_tile.gd")
const HeroShow := preload("res://scripts/ui/hero_show.gd")
const LoreData := preload("res://scripts/ui/lore.gd")

const HELP := "공격은 자동, 자동 ON이면 이동도 알아서 합니다.\n붉은 테두리는 공격이니 피하고, 흰 테두리는 주울 것입니다.\n이동: 드래그 / WASD · 구르기: Shift · 전략 스킬: Q·E·R (직접 사용)"
const TRAIN_NOTE := "금화는 쌓아 두면 그대로지만, 쓰면 힘이 된다.\n사냥에서 얻고, 훈련 효과는 다음 사냥부터 계속 남습니다.\nLv.10을 채우면 다음 단계(2, 3 … 20)가 열립니다.\n비용은 올릴수록 점점 더 크게 늘고, 2단계부터는 한 레벨의 효과가 작아집니다."

var screen := "menu"          ## menu | train | gear | quest | lore
var ui_scale := 1             ## integer factor between logical and window pixels
var L := Vector2(390, 844)    ## logical screen size
var wide := false             ## short landscape screen: screens use two columns
var bh := 44                  ## button height (touch sized unless the screen is very short)
var cw := 300.0               ## content width of the current panel
var _pw := 0.0                ## outer width of the current panel

var root: Control
var dim: ColorRect
var panel: Control            ## the current screen (outer frame)
var _scroll: ScrollContainer
var _scroll_body: Control
var _keep_scroll := false
var _title: Label             ## the screen's title in the lit band
var _title_text := ""
var _bob := false             ## the main menu's title hops
var _band: Control            ## what the lit band lies behind
var _lb: Control              ## wide title bar: what stands left / right of the title
var _rb: Control

# gear screen state (web: gearMsg, gearSel, gearAsk, gearList, gDrag)
var gear_msg := ""
var gear_sel = null
var gear_ask := false
var gear_list: Array = []
var _tiles: Array = []
var _drag = null              ## { it, p, ghost, src } while a pointer is down on a tile

func _ready() -> void:
	layer = 10
	visible = false
	root = Control.new()
	root.name = "Root"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	add_child(root)
	dim = ColorRect.new()
	dim.color = Px.C_OVER
	root.add_child(dim)
	get_viewport().size_changed.connect(_relayout)
	_relayout()

# ------------------------------------------------------------------ public API
func open_menu() -> void:
	visible = true
	_show("menu")

func close_menu() -> void:
	_cancel_drag()
	visible = false

func open_training() -> void:
	visible = true
	_show("train")

## Switch screen (tests use this too).
func go(name: String) -> void:
	if name == "gear":
		gear_msg = ""; gear_sel = null
	_show(name)

func back() -> void:
	if screen != "menu": _show("menu")

## Named node of the current screen ("btn_start", "buy_dmg", "tile_3", "slot_helm" ...).
func find(node_name: String) -> Control:
	return panel.find_child(node_name, true, false) as Control if panel else null

func _show(name: String) -> void:
	_cancel_drag()
	screen = name
	_build()

func _unhandled_key_input(e: InputEvent) -> void:
	if not visible or not (e is InputEventKey) or not e.pressed or e.echo: return
	if e.keycode == KEY_ESCAPE and screen != "menu":
		back()
		get_viewport().set_input_as_handled()
	elif (e.keycode == KEY_ENTER or e.keycode == KEY_KP_ENTER) and screen == "menu":
		get_viewport().set_input_as_handled()
		_start()

func _process(_dt: float) -> void:
	if visible and _bob and _title != null and is_instance_valid(_title):      # web h1: bob 1.2s steps(2)
		_title.position.y = -3.0 if int(Time.get_ticks_msec() / 600.0) % 2 == 1 else 0.0

# ------------------------------------------------------------------ layout frame
func _relayout() -> void:
	var vp := Vector2(get_viewport().get_visible_rect().size)
	ui_scale = maxi(1, int(floor(minf(vp.x / 360.0, vp.y / 340.0))))
	L = (vp / ui_scale).floor()
	root.scale = Vector2(ui_scale, ui_scale)
	root.position = Vector2.ZERO
	root.size = L
	dim.position = Vector2.ZERO
	dim.size = L + Vector2.ONE
	wide = L.x >= 560 and L.y < 600
	bh = 44 if L.y >= 420 else 36
	if visible or panel != null:
		_keep_scroll = true
		_build()

func _build() -> void:
	var keep := 0
	if _keep_scroll and _scroll != null and is_instance_valid(_scroll): keep = _scroll.scroll_vertical
	_keep_scroll = false
	if panel != null and is_instance_valid(panel):
		panel.name = "_old"
		panel.visible = false
		panel.queue_free()
	panel = null; _scroll = null; _scroll_body = null; _title = null; _band = null; _lb = null; _rb = null; _bob = false
	_tiles = []; gear_list = []
	match screen:
		"train": _build_train()
		"gear": _build_gear()
		"quest": _build_quest()
		"lore": _build_lore()
		_: _build_menu()
	if _scroll != null and keep > 0: _scroll.set_deferred("scroll_vertical", keep)

## Opens the brass-rimmed panel of a screen (Kit.panel) and returns the column everything goes into.
func _frame(max_w: float) -> VBoxContainer:
	var px := 14 if L.x >= 420 else 10
	var py := 12 if L.y >= 420 else 8
	var pw: float = minf(max_w, L.x - 16)
	_pw = pw
	cw = pw - 2 * (6 + px)
	var outer := PanelContainer.new()
	var sb := StyleBoxEmpty.new()
	sb.content_margin_left = 6 + px; sb.content_margin_right = 6 + px
	sb.content_margin_top = 6 + (12 if L.y >= 420 else 6); sb.content_margin_bottom = 6 + py
	outer.add_theme_stylebox_override("panel", sb)
	outer.name = "Panel"
	outer.custom_minimum_size.x = pw
	outer.mouse_filter = Control.MOUSE_FILTER_STOP
	outer.draw.connect(_draw_frame.bind(outer))
	root.add_child(outer)
	panel = outer
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	outer.add_child(v)
	return v

## Position and size of a control inside one of its ancestors.
func _rel(c: Control, anc: Control) -> Rect2:
	var pos := Vector2.ZERO
	var n: Control = c
	while n != anc and n != null:
		pos += n.position
		n = n.get_parent() as Control
	return Rect2(pos, c.size)

## The panel's plate, the lit band behind the title and the title's rules and gears.
func _draw_frame(outer: Control) -> void:
	var p := Rect2(6, 6, outer.size.x - 12, outer.size.y - 12)
	var head := 0.0
	if _band != null and is_instance_valid(_band): head = _rel(_band, outer).end.y + 8 - p.position.y
	Kit.panel(outer, p, head)
	if _title == null or not is_instance_valid(_title): return
	var hr := _rel(_title.get_parent(), outer)
	var x0: float = p.position.x + 14
	var x1: float = p.end.x - 14
	if _lb != null and is_instance_valid(_lb):
		x0 = _rel(_lb, outer).end.x + 10
		x1 = _rel(_rb, outer).position.x - 10
	var cx: float = round(hr.position.x + hr.size.x / 2)
	var tw: float = Px.text_w(_title_text, 24)
	var reach: float = minf(cx - x0, x1 - cx)                     # both rules the same length
	Kit.title_rules(outer, cx, hr.position.y + 15, tw, cx - reach, cx + reach)

## Title of a screen, in the panel's lit band. Tall screens: title, then `extra` under it, and the back button goes at the bottom (_back_button).
## Short landscape screens: one bar with the back button, the title and `extra`, to leave the height to the content.
## top = the main menu: no way back, and the title hops.
func _heading(v: Control, text: String, extra: Control = null, top: bool = false) -> void:
	var l := Px.shadowed(Px.label(text, Data.C_GOLD, 24, 0, HORIZONTAL_ALIGNMENT_CENTER), 2)
	var holder := Control.new()                               # the title (which may hop) inside a fixed box
	holder.custom_minimum_size = Vector2(Px.text_w(text, 24), 30)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(l)
	_title = l; _title_text = text; _bob = top
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_bottom", 10)
	m.item_rect_changed.connect(panel.queue_redraw)           # the band and the rules are drawn where the layout puts these
	holder.item_rect_changed.connect(panel.queue_redraw)
	v.add_child(m)
	if not wide or top:
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 2)
		box.add_child(holder)
		if extra != null: box.add_child(extra)
		m.add_child(box)
		_band = box
		return
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var b := _make_back()
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var left := HBoxContainer.new()
	left.add_child(b)
	var right := HBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_END
	if extra != null:
		extra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		right.add_child(extra)
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(left); h.add_child(holder); h.add_child(right)
	m.add_child(h)
	_band = h
	var side: float = maxf(left.get_combined_minimum_size().x, right.get_combined_minimum_size().x)      # equal sides keep the title centred
	left.custom_minimum_size.x = side; right.custom_minimum_size.x = side
	# the rules stop at what really stands beside the title
	_lb = b
	_rb = extra if extra != null else right

func _make_back() -> Button:
	var b := Px.button("돌아가기", "neutral", Vector2(84 if wide else 120, bh), 10 if wide else 22)
	b.name = "btn_back"
	b.pressed.connect(back)
	return b

## A scrolling list inside the frame. Returns the column to fill; its usable width is list_w().
func _list(v: Control, sep: int) -> VBoxContainer:
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var bar := _scroll.get_v_scroll_bar()
	bar.add_theme_stylebox_override("scroll", Px.box(Kit.DEEP, Kit.DEEP, 0, 3, 0))
	for st in ["grabber", "grabber_highlight", "grabber_pressed"]:
		bar.add_theme_stylebox_override(st, Px.box(Kit.BRASS if st == "grabber" else Kit.GOLD, Kit.DEEP, 1, 2, 0))
	v.add_child(_scroll)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 2)
	m.add_theme_constant_override("margin_right", 10)
	m.add_theme_constant_override("margin_top", 2)
	m.add_theme_constant_override("margin_bottom", 5)
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(m)
	_scroll_body = m
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", sep)
	m.add_child(col)
	return col

func list_w() -> float: return cw - 12

func _back_button(v: Control) -> void:
	if wide: return                        # already in the title bar
	var b := _make_back()
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_bottom", 4)
	m.add_theme_constant_override("margin_top", 2)
	m.add_child(b)
	v.add_child(m)

## Sizes the panel to its content (the list scrolls when the screen is too short) and centres it.
func _finish() -> void:
	var avail: float = L.y - 16
	if _scroll != null:
		_scroll.custom_minimum_size.y = 0
		var fixed: float = panel.get_combined_minimum_size().y
		var body: float = _scroll_body.get_combined_minimum_size().y
		_scroll.custom_minimum_size.y = maxf(40.0, minf(body, avail - fixed))
	var sz := Vector2(maxf(_pw, 0.0), panel.get_combined_minimum_size().y)
	if _pw <= 0: sz.x = panel.get_combined_minimum_size().x
	panel.size = sz
	panel.position = ((L - sz) / 2.0).floor()
	panel.queue_redraw()

func _row(sep: int = 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	return h

## A dark plate with a line of the given colour: wrapping text on the left, fixed things on the right (web .qrow).
func _qrow(w: float, text: String, col: Color, rights: Array, border: Color, sub: String = "") -> PanelContainer:
	var p := Px.plate(border, 8, 6)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	p.add_child(h)
	var tw: float = w - 2 * (2 + 8)
	for r in rights: tw -= _min_w(r) + 8
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 3)
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tv.add_child(Px.label(text, col, 12, tw))
	if sub != "": tv.add_child(Px.label(sub, Data.C_DIM, 12, tw))
	h.add_child(tv)
	for r in rights:
		(r as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(r)
	return p

## Width a fixed control will take, worked out from its text (it is not in the tree yet when rows are built).
func _min_w(c: Control) -> float:
	if c is Button: return maxf(c.custom_minimum_size.x, Px.text_w(c.text) + float(c.get_meta("pad_w", 0)))
	if c is Label: return Px.text_w(c.text)
	return c.custom_minimum_size.x

func _head(text: String, w: float) -> Label:      # web .qhead
	return Px.head(text, w)

# ------------------------------------------------------------------ main menu
func _build_menu() -> void:
	Meta.clamp_start_ch()
	var v := _frame(640.0 if wide else 440.0)
	_heading(v, "태엽 헌터", null, true)
	var col := _list(v, 6)
	var w := list_w()
	if wide:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 16)
		var lw: float = floor(w * 0.36)
		var a := VBoxContainer.new(); a.add_theme_constant_override("separation", 6)
		a.custom_minimum_size.x = lw
		a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var b := VBoxContainer.new(); b.add_theme_constant_override("separation", 5)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_menu_hero(a, lw)
		_menu_info(b, w - lw - 16)
		h.add_child(a); h.add_child(b)
		col.add_child(h)
	else:
		_menu_hero(col, w)
		_menu_info(col, w)
	_menu_buttons(col, w)
	_finish()

func _menu_hero(v: Control, w: float) -> void:
	var hero := HeroShow.new()
	hero.name = "hero"
	hero.s = 4 if L.y >= 480 or wide else 3
	v.add_child(hero)
	var r := _row()
	var dn := Px.button("◀", "neutral", Vector2(bh, bh))
	dn.name = "cls_prev"; dn.pressed.connect(_set_class.bind(-1))
	var up := Px.button("▶", "neutral", Vector2(bh, bh))
	up.name = "cls_next"; up.pressed.connect(_set_class.bind(1))
	var nm := Px.label(Meta.cls().n, Data.C_GOLD, 12, 0, HORIZONTAL_ALIGNMENT_CENTER)
	nm.name = "cls_name"
	var np := Px.nameplate(nm, 96, 24)
	np.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(dn); r.add_child(np); r.add_child(up)
	v.add_child(r)
	var sub := Px.label(Meta.cls().sub, Data.C_DIM, 12, w, HORIZONTAL_ALIGNMENT_CENTER)
	sub.name = "cls_sub"
	sub.custom_minimum_size.y = 2 * 12 + 8                    # room for two lines, so switching class does not jump
	v.add_child(sub)

func _menu_info(v: Control, w: float) -> void:
	var C := HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(Px.label(HELP, Data.C_DIM, 12, w, C))
	v.add_child(Px.rule(w, minf(w - 24, 240.0)))
	var rank := Px.label(Meta.rank_name() + " · 금화 " + str(int(Meta.d.gold)), Data.C_GOLD, 12, w, C)
	rank.name = "rank"
	v.add_child(rank)
	if Meta.best > 0:
		var best := Px.label("최고 기록 " + Meta.fmt(Meta.best), Data.C_DIM, 12, w, C)
		best.name = "best"
		v.add_child(best)
	var n_un: int = mini(int(Meta.d.un), Data.UNLOCK.size())
	var unl := Px.label((("최고 제%d장 · " % int(Meta.d.clear)) if int(Meta.d.clear) > 0 else "") + "해금 %d/%d · 제5장부터 한 장 넘을 때마다 하나" % [n_un, Data.UNLOCK.size()], Data.C_DIM, 12, w, C)
	unl.name = "unl"
	v.add_child(unl)
	if Meta.d.day != Meta.day_key(0):
		var bless := Px.label("오늘의 보너스 · 첫 사냥 금화 2배", Data.C_GOLD, 12, w, C)
		bless.name = "bless"
		v.add_child(bless)
	var c: int = Meta.start_ch
	if int(Meta.d.clear) + 1 > 1:
		var r := _row()
		var dn := Px.button("◀", "neutral", Vector2(bh, bh))
		dn.name = "st_prev"; dn.pressed.connect(_set_start.bind(-1))
		var up := Px.button("▶", "neutral", Vector2(bh, bh))
		up.name = "st_next"; up.pressed.connect(_set_start.bind(1))
		var tx := "제%d장부터" % c + ((" · 출발 보너스 %d개" % Meta.start_gifts(c - 1)) if c > 1 else "")
		var lw: float = minf(190.0, w - 2 * bh - 26)
		var lb := Px.label(tx, Data.C_GOLD, 12, lw - 20, C)
		lb.name = "st_label"
		lb.custom_minimum_size.x = 0
		var np := Px.nameplate(lb, lw, maxf(24.0, lb.get_minimum_size().y + 9))
		np.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(dn); r.add_child(np); r.add_child(up)
		var m := MarginContainer.new()
		m.add_theme_constant_override("margin_top", 2); m.add_theme_constant_override("margin_bottom", 4)
		m.add_child(r)
		v.add_child(m)
	var note := gift_note()
	if note != "":
		var g := Px.label(note, Data.C_DIM, 12, w, C)
		g.name = "gift_note"
		v.add_child(g)

## web showStart(): the line under the start-chapter selector
func gift_note() -> String:
	var n: int = Meta.start_gifts(Meta.start_ch - 1) if Meta.start_ch > 1 else 0
	if n > Meta.PICKS: return "출발 보너스는 %d개만 직접 고르고, 나머지 %d개는 자동으로 정해집니다" % [Meta.PICKS, n - Meta.PICKS]
	return "건너뛴 장만큼 출발 보너스(레벨 업)를 받고 시작합니다" if n > 0 else ""

func _menu_buttons(v: Control, w: float) -> void:
	var defs := [["btn_train", "육성", "train"], ["btn_gear", "장비", "gear"], ["btn_quest", "임무", "quest"], ["btn_lore", "도감", "lore"]]
	var start := Px.button("사냥 시작", "primary", Vector2(110, bh + 4), 16)
	start.name = "btn_start"
	start.pressed.connect(_start)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 9)
	var r := _row(9)
	if wide: r.add_child(start)
	else:
		start.custom_minimum_size.x = w - 3
		start.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(start)
	var bw: float = 76.0 if wide else floor((w - 3 - 9 * 3) / 4.0)
	for d in defs:
		var b := Px.button(d[1], "secondary", Vector2(bw, bh + 4 if wide else bh), 4)
		b.name = d[0]
		b.pressed.connect(go.bind(d[2]))
		r.add_child(b)
	box.add_child(r)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_top", 6)
	m.add_child(box)
	v.add_child(m)

func _set_class(dir: int) -> void:      # web clDown / clUp
	Meta.cls_index = Meta.cls_index + dir
	Meta.save()
	_keep_scroll = true
	_build()

func _set_start(dir: int) -> void:      # web stDown / stUp
	Meta.start_ch += dir
	Meta.clamp_start_ch()
	_keep_scroll = true
	_build()

func _start() -> void:
	Meta.clamp_start_ch()
	start_requested.emit()

# ------------------------------------------------------------------ training
func _build_train() -> void:
	var v := _frame(440.0 if not wide else 640.0)
	var top := _row(0)
	top.add_child(Px.label(Meta.rank_name(), Data.C_GOLD))
	top.add_child(Px.label(" · 보유 금화 ", Data.C_PAPER))
	var g := Px.label(str(int(Meta.d.gold)), Data.C_GOLD)
	g.name = "gold"
	top.add_child(g)
	_heading(v, "석궁 사수 육성", top)
	var col := _list(v, 8)
	var w := list_w()
	if wide:                               # short landscape screen: the six stats in two columns
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 8); grid.add_theme_constant_override("v_separation", 6)
		var rw: float = floor((w - 8) / 2.0)
		for t in Meta.TRAIN: grid.add_child(_train_row(t, rw))
		col.add_child(grid)
	else:
		for t in Meta.TRAIN: col.add_child(_train_row(t, w))
	col.add_child(Px.label(TRAIN_NOTE, Data.C_DIM, 12, w, HORIZONTAL_ALIGNMENT_CENTER))
	_back_button(v)
	_finish()

func _train_row(t: Dictionary, w: float) -> Control:
	var k: String = t.k
	var l: int = Meta.tl(k)
	var c: int = Meta.t_cost(l)
	var p := Px.plate(Px.C_GREY, 8, 4 if wide else 7)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	p.add_child(h)
	var ic := Px.slot(1)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.add_child(Px.sprite(Art.tex("icons/" + t.ic), 2))
	h.add_child(ic)
	var bw := 76.0
	var tw: float = w - 2 * (2 + 8) - 44 - bw - 2 * 8 - 3
	var mid := VBoxContainer.new()
	mid.add_theme_constant_override("separation", 3)
	mid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mid.add_child(Px.label(Meta.train_name(k, l), Data.C_GOLD, 12, tw))
	var eff: String = (Meta.train_desc(k, l) if l > 0 else "훈련 전") + ((" → " + Meta.train_desc(k, l + 1)) if l < Meta.T_MAX else "")
	mid.add_child(Px.label(eff, Data.C_DIM, 12, tw))
	var pips := Control.new()                                 # ten steps to the next stage
	pips.custom_minimum_size = Vector2(10 * 8 - 1, 6)
	pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var step: int = Meta.t_step(l)
	pips.draw.connect(func() -> void:
		for i in 10: pips.draw_texture(Art.tex("ui/ui_pip_on" if i < step else "ui/ui_pip_off"), Vector2(i * 8, 0)))
	mid.add_child(pips)
	h.add_child(mid)
	var b := Px.button("최대" if l >= Meta.T_MAX else "금화 " + str(c), "secondary", Vector2(bw, bh), 4)
	b.name = "buy_" + k
	b.disabled = l >= Meta.T_MAX or int(Meta.d.gold) < c
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(buy.bind(k))
	h.add_child(b)
	return p

func buy(k: String) -> void:
	if Meta.train_buy(k):
		_keep_scroll = true
		_build()

# ------------------------------------------------------------------ gear
func _build_gear() -> void:
	var t: float = 0.0
	for pass_i in 3:                       # shrink the tiles until the whole screen fits without scrolling
		if pass_i > 0:
			var over: float = panel.get_combined_minimum_size().y - (L.y - 16)
			if over <= 0: break
			t = maxf(28.0, t - ceil(over / (4.0 if wide else 5.0)))
			panel.name = "_old"; panel.visible = false; panel.queue_free()
		t = _gear_layout(t)
	_finish()

func _gear_layout(t: float) -> float:
	_tiles = []; gear_list = []
	var v := _frame(640.0 if wide else 380.0)
	_heading(v, "장비")
	var gap := 5
	var info_w: float = cw
	var eq_box: Control
	var bag_box: Control
	var hint := "같은 부위 · 같은 등급 · 같은 레벨의 장비를 끌어다 겹치면 레벨이 오릅니다 (최대 +%d)" % Data.EMAX
	var bag_head := "가방 %d/%d · 과열된 기계와 보스가 떨어뜨립니다" % [Meta.d.inv.size(), Data.BAG]
	if t <= 0: t = clampf(floor((cw - 44 - 236) / 6.0), 40.0, 64.0) if wide else minf(68.0, floor((cw - 4 * gap) / 5.0))
	var grid_w: float = 5 * t + 4 * gap
	var eq := GridContainer.new()
	eq.columns = 1 if wide else 5
	eq.add_theme_constant_override("h_separation", gap); eq.add_theme_constant_override("v_separation", gap)
	for k in Data.SLOTS:
		if Meta.d.eq.has(k): eq.add_child(_tile(Meta.d.eq[k], "", t))
		else: eq.add_child(_tile(null, k, t))
	var bag := GridContainer.new()
	bag.columns = 5
	bag.add_theme_constant_override("h_separation", gap); bag.add_theme_constant_override("v_separation", gap)
	for it in Meta.d.inv: bag.add_child(_tile(it, "", t))
	for n in range(Meta.d.inv.size(), Data.BAG): bag.add_child(_tile(null, "", t))
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 6)
	if wide:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		var a := VBoxContainer.new(); a.add_theme_constant_override("separation", 6)
		a.add_child(Px.label("장착 중", Px.C_CYAN))
		a.add_child(eq)
		var b := VBoxContainer.new(); b.add_theme_constant_override("separation", 6)
		b.add_child(Px.label("가방 %d/%d" % [Meta.d.inv.size(), Data.BAG], Px.C_CYAN))
		b.add_child(bag)
		h.add_child(a); h.add_child(b)
		info_w = cw - 24 - grid_w - maxf(t, Px.text_w("장착 중"))
		info.custom_minimum_size.x = info_w
		info.add_child(Px.label(hint, Px.C_QUIET, 12, info_w))
		info.add_child(Px.label("과열된 기계와 보스가 떨어뜨립니다", Data.C_DIM, 12, info_w))
		h.add_child(info)
		v.add_child(h)
	else:
		var c := VBoxContainer.new()
		c.add_theme_constant_override("separation", 6)
		c.add_child(Px.label(hint, Px.C_QUIET, 12, cw))
		v.add_child(c)
		info = c
	if gear_msg != "":
		var mrow := _qrow(info_w, gear_msg, Data.C_GOLD, [], Data.C_GOLD)
		mrow.name = "gear_msg"
		info.add_child(mrow)
	if not wide:
		info.add_child(_head("장착 중", cw))
		var eqw := HBoxContainer.new()                       # the worn row lines up with the first four bag columns
		eqw.alignment = BoxContainer.ALIGNMENT_CENTER
		var pad := Control.new(); pad.custom_minimum_size.x = t + gap
		eqw.add_child(eq); eqw.add_child(pad)
		info.add_child(eqw)
		info.add_child(_head(bag_head, cw))
		var bc := CenterContainer.new(); bc.add_child(bag)
		info.add_child(bc)
	# pieces of a lower grade than the one worn: sold together after a second press
	var low: Array = Meta.low_gear()
	var rights: Array = []
	if low.size() > 0:
		var lb := Px.button("한 번 더 누르면 판매" if gear_ask else "모두 판매 +%d" % Meta.low_gear_sum(),
			"danger" if gear_ask else "neutral", Vector2(0, bh), 6)
		lb.name = "btn_low"
		lb.pressed.connect(gear_act.bind("low"))
		rights.append(lb)
	info.add_child(_pad_shadow(_qrow(info_w, ("장착한 것보다 등급이 낮은 장비 %d개" % low.size()) if low.size() > 0 else "장착한 것보다 등급이 낮은 장비가 없습니다", Data.C_DIM, rights, Px.C_GREY)))
	var it = gear_sel
	if it != null and _in_list(it):
		var worn: bool = Meta.is_worn(it)
		var gc := Color(Data.GRADES[it.g][1])
		var rs: Array = []
		var b1 := Px.button("해제" if worn else "장착", "neutral" if worn else "secondary", Vector2(48, bh), 6)
		b1.name = "btn_off" if worn else "btn_on"
		b1.pressed.connect(gear_act.bind("off" if worn else "on"))
		rs.append(b1)
		if not worn:
			var b2 := Px.button("판매 +%d" % Data.item_sell(it), "neutral", Vector2(48, bh), 6)
			b2.name = "btn_sell"
			b2.pressed.connect(gear_act.bind("sell"))
			rs.append(b2)
		var srow := _qrow(info_w, Data.item_name(it), gc, rs, gc, "%s +%d%%" % [Data.SLOTS[it.s].st, Data.item_val(it)])
		srow.name = "gear_sel"
		info.add_child(_pad_shadow(srow))
	else:
		gear_sel = null if it != null and not _in_list(it) else gear_sel
		var hrow := _qrow(info_w, "장비를 누르면 장착하거나 팔 수 있습니다", Px.C_GREY, [], Px.C_GREY)
		hrow.custom_minimum_size.y = bh + 16
		info.add_child(hrow)
	_back_button(v)
	return t

func _pad_shadow(c: Control) -> Control:
	c.custom_minimum_size.y = bh + 16
	return c

func _in_list(it) -> bool:
	for x in gear_list:
		if is_same(x, it): return true
	return false

func _tile(it, slot: String, t: float) -> Control:
	var tile := GearTile.new()
	tile.custom_minimum_size = Vector2(t, t)
	tile.it = it
	tile.slot = slot
	tile.handler = self
	if it != null:
		gear_list.append(it)
		tile.name = "tile_%d" % (gear_list.size() - 1)
		tile.sel = gear_sel != null and is_same(gear_sel, it)
	elif slot != "":
		tile.name = "slot_" + slot
	tile.mouse_filter = Control.MOUSE_FILTER_STOP if it != null else Control.MOUSE_FILTER_IGNORE
	_tiles.append(tile)
	return tile

## web gearAct(a, gearSel)
func gear_act(a: String) -> void:
	var it = gear_sel
	gear_msg = ""
	if a == "low":
		if not gear_ask:
			gear_ask = true
			_build(); return
		var low: Array = Meta.low_gear()
		var res: Array = Meta.gear_sell_low()
		for x in low:
			if gear_sel != null and is_same(x, gear_sel): gear_sel = null
		gear_msg = "낮은 등급 %d개 판매 · 금화 +%d" % [res[0], res[1]]
		gear_ask = false
		Meta.save(); _build(); return
	gear_ask = false
	if it == null: return
	if a == "on": Meta.gear_wear(it)
	elif a == "off":
		if not Meta.gear_take_off(it): gear_msg = "가방이 가득 찼습니다"
	elif a == "sell":
		var g: int = Meta.gear_sell(it)
		gear_msg = "%s 판매 · 금화 +%d" % [Data.item_name(it), g]
		gear_sel = null
	Meta.save()
	_build()

## Pointer handling for the tiles (web: pointerdown / pointermove / pointerup on #gearList). Mouse and emulated touch alike.
func tile_input(tile: Control, e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		var p := _to_root(tile, e.position)
		if e.pressed:
			_cancel_drag()
			_drag = { "it": tile.it, "p": p, "ghost": null, "src": tile }
		elif _drag != null:
			_drop(p)
		tile.accept_event()
	elif e is InputEventMouseMotion and _drag != null:
		_drag_move(_to_root(tile, e.position))
		tile.accept_event()

func _to_root(c: Control, local: Vector2) -> Vector2:
	return root.get_global_transform().affine_inverse() * (c.get_global_transform() * local)

func _tile_rect(c: Control) -> Rect2:
	return Rect2(_to_root(c, Vector2.ZERO), c.size)

func _drag_move(p: Vector2) -> void:
	var d: Dictionary = _drag
	if d.ghost == null:
		if (p - d.p).length() < 6: return
		var g := GearTile.new()
		g.it = d.it
		g.size = Vector2(48, 48)
		g.modulate.a = 0.9
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g.name = "ghost"
		root.add_child(g)
		d.ghost = g
		d.src.from = true; d.src.queue_redraw()
		for t in _tiles:
			if is_instance_valid(t) and Meta.can_merge(d.it, t.it):
				t.ok = true; t.queue_redraw()
	d.ghost.position = (p - Vector2(24, 24)).floor()

func _drop(p: Vector2) -> void:
	var d: Dictionary = _drag
	_drag = null
	if d.ghost == null:                                    # a tap: select it
		gear_sel = d.it; gear_msg = ""
		_build.call_deferred(); return
	d.ghost.queue_free()
	var hit = null
	for t in _tiles:
		if is_instance_valid(t) and _tile_rect(t).has_point(p): hit = t
	var to = hit.it if hit != null else null
	if Meta.can_merge(d.it, to):
		Meta.gear_merge(d.it, to)
		gear_sel = to; gear_msg = "합쳐졌습니다 · " + Data.item_name(to)
	elif hit != null and to == null and hit.slot == d.it.s:      # dropped on its empty slot: worn
		Meta.gear_out(d.it); Meta.d.eq[d.it.s] = d.it
		gear_sel = d.it; gear_msg = ""
	elif to != null and not is_same(to, d.it):
		gear_msg = "부위 · 등급 · 레벨이 모두 같아야 합쳐집니다"
	Meta.save()
	_build.call_deferred()

func _cancel_drag() -> void:
	if _drag != null and _drag.ghost != null and is_instance_valid(_drag.ghost): _drag.ghost.queue_free()
	_drag = null

# ------------------------------------------------------------------ missions and achievements
func _build_quest() -> void:
	var v := _frame(440.0 if not wide else 520.0)
	_heading(v, "임무와 업적")
	var col := _list(v, 6)
	var w := list_w()
	col.add_child(_head("오늘의 보너스", w))
	var got: bool = Meta.d.day == Meta.day_key(0)
	var day := _qrow(w, ("오늘의 보너스를 받았습니다 · 연속 %d일" % int(Meta.d.streak)) if got else "오늘 첫 사냥은 금화 2배 (연속 출석마다 +10%, 최대 2.5배)", Data.C_PAPER, [], Px.C_GREY)
	day.name = "daily"
	col.add_child(day)
	col.add_child(_head("임무 · 끝내면 새 임무가 옵니다", w))
	var qi := 0
	for q in Meta.d.q:
		var def: Dictionary = Meta.QDEF[q.id]
		var p: int = int(q.p); var goal: int = int(def.g)
		var bar := ColorRect.new()
		bar.color = Kit.BRASS                                   # a thin brass tube
		bar.custom_minimum_size = Vector2(70, 8)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var back := ColorRect.new()
		back.color = Kit.DEEP
		back.position = Vector2(1, 1); back.size = Vector2(68, 6)
		bar.add_child(back)
		var fill := ColorRect.new()
		fill.name = "fill"
		fill.color = Data.C_GREEN
		fill.position = Vector2(1, 1); fill.size = Vector2(round(68.0 * minf(1.0, float(p) / goal)), 6)
		bar.add_child(fill)
		var lit := ColorRect.new()
		lit.color = Kit.GREEN_HI
		lit.position = Vector2(1, 1); lit.size = Vector2(fill.size.x, 1)
		bar.add_child(lit)
		var em := Px.label("%d/%d · +%d" % [mini(p, goal), goal, int(def.r)], Data.C_GOLD)
		var row := _qrow(w, def.n, Data.C_PAPER, [bar, em], Px.C_GREY)
		row.name = "quest_%d" % qi
		qi += 1
		col.add_child(row)
	col.add_child(_head("업적 %d/%d" % [Meta.ach_count(), Meta.ACH.size()], w))
	for a in Meta.ACH:
		var done: bool = Meta.ach_got(a.id)
		var em := Px.label("완료" if done else "+%d" % int(a.r), Data.C_GOLD)
		var row := _qrow(w, a.n, Data.C_GOLD if done else Data.C_PAPER, [em], Data.C_GOLD if done else Px.C_GREY)
		row.name = "ach_" + a.id
		col.add_child(row)
	_back_button(v)
	_finish()

# ------------------------------------------------------------------ field guide
func _build_lore() -> void:
	var v := _frame(440.0 if not wide else 560.0)
	_heading(v, "태엽 왕국 도감")
	var col := _list(v, 8)
	var w := list_w()
	var B := 56.0
	for e in LoreData.LORE:
		var lock: bool = e[3] != "" and not Meta.is_open(e[3])
		var p := Px.plate(Px.C_GREY, 8, 7)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		p.add_child(h)
		var tex: Texture2D = Art.tex(e[0])
		var k: int = maxi(1, int(floor((B - 6) / maxf(tex.get_width(), tex.get_height()))))
		var ic := Px.slot(-1)
		ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var cc := CenterContainer.new()
		cc.custom_minimum_size = Vector2(B - 4, B - 4)
		var sp := Px.sprite(tex, k)
		if lock: sp.modulate = Color(0, 0, 0, 1)      # web: filter brightness(0)
		cc.add_child(sp)
		ic.add_child(cc)
		h.add_child(ic)
		var tw: float = w - 2 * (2 + 8) - B - 10
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 4)
		tv.add_child(Px.label(LoreData.LOCKED_NAME if lock else e[1], Data.C_GOLD, 12, tw))
		tv.add_child(Px.label(LoreData.LOCKED_TEXT if lock else e[2], Px.C_QUIET, 12, tw))
		h.add_child(tv)
		col.add_child(p)
	_back_button(v)
	_finish()
