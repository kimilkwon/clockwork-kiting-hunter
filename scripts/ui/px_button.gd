extends Button
## Button with the hard pixel drop shadow of the web `.btn` (3px, black, gone while pressed or disabled).

var shadow := 3

func _draw() -> void:
	if disabled or get_draw_mode() == DRAW_PRESSED or get_draw_mode() == DRAW_HOVER_PRESSED: return
	draw_rect(Rect2(size.x, shadow, shadow, size.y), Color.BLACK)
	draw_rect(Rect2(shadow, size.y, size.x - shadow, shadow), Color.BLACK)
