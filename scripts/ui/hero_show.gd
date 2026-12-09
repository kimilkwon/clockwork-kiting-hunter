extends Control
## The hunter on the title card, breathing and aiming (web: renderShow on the 26x30 #heroShow canvas, shown 4x).

var s := 4

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _ready() -> void:
	custom_minimum_size = Vector2(26, 30) * s

func _process(_dt: float) -> void:
	if is_visible_in_tree(): queue_redraw()

func _draw() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var ci: int = Meta.cls_index
	var o := Vector2(floor((size.x - 26 * s) / 2.0), 0)
	draw_rect(Rect2(o + Vector2(7, 26) * s, Vector2(12, 2) * s), Color(0, 0, 0, 0.35))
	var fr: Texture2D = Art.tex("hero/c%d_idle%d" % [ci, int(t * 2.2) % 2])
	draw_texture_rect(fr, Rect2(o + Vector2(3, 4) * s, fr.get_size() * s), false)
	var w: String = ("weapons/weap%d" % ci) if ci > 0 else ("weapons/bow%d" % Meta.bow_tier())
	var wt: Texture2D = Art.tex(w + ("_f" if int(t * 1.2) % 3 == 2 else "_c"))
	draw_texture_rect(wt, Rect2(o + Vector2(12, 11) * s, wt.get_size() * s), false)
