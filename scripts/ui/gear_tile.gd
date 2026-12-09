extends Control
## One square of the gear screen: a worn piece, a bag piece, an empty equip slot or an empty bag square.

const Px := preload("res://scripts/ui/px.gd")

var it = null            ## the item Dictionary, or null for an empty square
var slot := ""           ## key of the equip slot this empty square stands for ("" = bag)
var sel := false         ## selected: paper ring
var ok := false          ## valid merge target while dragging: blinking green ring
var from := false        ## the piece being dragged: faded
var handler: Object      ## gets tile_input(tile, event)

func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _process(_dt: float) -> void:
	if ok: queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if it != null and handler != null: handler.tile_input(self, e)

func _draw() -> void:
	var sz := size
	var a := 0.35 if from else 1.0
	var col: Color = Px.C_LINE
	if it != null: col = Color(Data.GRADES[it.g][1])
	draw_rect(Rect2(Vector2.ZERO, sz), Color(col, a))
	draw_rect(Rect2(3, 3, sz.x - 6, sz.y - 6), Color(Data.C_INK, 1.0))
	if from: draw_rect(Rect2(3, 3, sz.x - 6, sz.y - 6), Color(Px.C_OVER, 0.5))
	var key := ""
	if it != null: key = Data.SLOTS[it.s].ic
	elif slot != "": key = Data.SLOTS[slot].ic
	if key != "":
		var tex: Texture2D = Art.tex("icons/" + key)
		var k: int = maxi(1, int(floor(minf(sz.x, sz.y) * 0.8 / tex.get_width())))
		var ts := tex.get_size() * k
		draw_texture_rect(tex, Rect2(((sz - ts) / 2.0).floor(), ts), false, Color(1, 1, 1, (0.3 if it == null else 1.0) * a))
	if it != null and int(it.lv) > 0:
		var tx := "+" + str(int(it.lv))
		var f := Px.font()
		var w := f.get_string_size(tx, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var p := Vector2(sz.x - 5 - w, sz.y - 6)
		draw_string(f, p + Vector2(1, 1), tx, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0, 0, 0, a))
		draw_string(f, p, tx, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(Data.C_PAPER, a))
	if ok: _ring(Data.C_GREEN, 4.0 if int(Time.get_ticks_msec() / 300.0) % 2 == 0 else 2.0)      # web .tile.ok: pulsing green ring
	elif sel: _ring(Data.C_PAPER, 2.0)

func _ring(c: Color, w: float) -> void:
	draw_rect(Rect2(-w, -w, size.x + 2 * w, w), c)
	draw_rect(Rect2(-w, size.y, size.x + 2 * w, w), c)
	draw_rect(Rect2(-w, 0, w, size.y), c)
	draw_rect(Rect2(size.x, 0, w, size.y), c)
