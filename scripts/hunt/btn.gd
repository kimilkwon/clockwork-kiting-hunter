extends Control
## A flat pixel button for the hunt UI (web: .btn). Takes mouse clicks and touches, any finger.

signal hit

var text := ""
var sub := ""                          ## small second line (key hint)
var bg := Color("29366f")
var fg := Color("f4f4f4")
var border := Color("f4f4f4")
var icon: Texture2D
var icon_scale := 2
var cd := 0.0                          ## 0..1: dark cover growing from the bottom (cooldown)
var pulse := false                     ## ready: blinking gold frame
var dim := false
var hover := false
var painter := Callable()              ## custom look: painter.call(self)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_entered.connect(func() -> void:
		hover = true
		queue_redraw())
	mouse_exited.connect(func() -> void:
		hover = false
		queue_redraw())

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		if ev.pressed: hit.emit()
		accept_event()
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed and ev.device != InputEvent.DEVICE_ID_EMULATION: hit.emit()
		accept_event()

func _draw() -> void:
	if painter.is_valid():
		painter.call(self)
		return
	var w := size.x; var h := size.y
	var f := get_theme_default_font()
	draw_rect(Rect2(3, 3, w, h), Color.BLACK)
	if pulse and Time.get_ticks_msec() % 1000 < 500: draw_rect(Rect2(-3, -3, w + 6, h + 6), Color("ffcd75"))
	draw_rect(Rect2(0, 0, w, h), border)
	draw_rect(Rect2(2, 2, w - 4, h - 4), bg)
	var ty := 0.0
	if icon != null:
		var iw: float = icon.get_width() * icon_scale
		draw_texture_rect(icon, Rect2(round((w - iw) / 2), 4, iw, iw), false)
		ty = iw + 3
	if sub != "":
		draw_string(f, Vector2(0, h - 6), sub, HORIZONTAL_ALIGNMENT_CENTER, w, 12, fg)
	elif text != "":
		var th: float = f.get_height(12)
		draw_string(f, Vector2(0, round((h - ty - th) / 2 + ty) + f.get_ascent(12)), text, HORIZONTAL_ALIGNMENT_CENTER, w, 12, fg)
	if cd > 0:
		var ch: float = round((h - 4) * minf(1.0, cd))
		draw_rect(Rect2(2, h - 2 - ch, w - 4, ch), Color(15 / 255.0, 16 / 255.0, 28 / 255.0, .78))
	if dim: draw_rect(Rect2(0, 0, w, h), Color(15 / 255.0, 16 / 255.0, 28 / 255.0, .55))
