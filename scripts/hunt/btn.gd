extends Control
## A button of the hunt UI, drawn with the shared kit (scripts/ui/kit.gd). Takes mouse clicks and touches, any finger.

signal hit

const PRESS_MS := 110                  ## how long the plate stays down after a hit

var text := ""
var sub := ""                          ## small second line under the icon
var key := ""                          ## key hint, in a cap let into the bottom edge
var variant := "neutral"               ## Kit button variant
var icon: Texture2D
var icon_scale := 2
var cd := 0.0                          ## 0..1: dark cover growing from the bottom (cooldown)
var pulse := false                     ## ready: blinking gold outline
var dim := false
var hover := false
var painter := Callable()              ## custom look: painter.call(self)
var _down := -10000

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process(false)
	mouse_entered.connect(func() -> void:
		hover = true
		queue_redraw())
	mouse_exited.connect(func() -> void:
		hover = false
		queue_redraw())

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		if ev.pressed: _hit()
		accept_event()
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed and ev.device != InputEvent.DEVICE_ID_EMULATION: _hit()
		accept_event()

func _hit() -> void:
	_down = Time.get_ticks_msec()
	set_process(true)
	queue_redraw()
	hit.emit()

func _process(_dt: float) -> void:     # only runs until the plate is up again
	if Time.get_ticks_msec() - _down >= PRESS_MS:
		set_process(false)
		queue_redraw()

func _draw() -> void:
	if painter.is_valid():
		painter.call(self)
		return
	var w := size.x; var h := size.y
	var f := get_theme_default_font()
	var st: String = "p" if Time.get_ticks_msec() - _down < PRESS_MS else ("h" if hover else "n")
	var r := Rect2(0, 0, w, h)
	if pulse and st != "p" and Time.get_ticks_msec() % 1000 < 500: Kit.ring(self, Rect2(0, 0, w, h - Kit.LIP), Kit.GOLD)
	Kit.button(self, r, variant, st)
	var face := Kit.button_face(r, st)
	var fg: Color = Kit.button_fg(variant)
	var fy: float = face.position.y
	var fh: float = face.size.y
	if key != "": fh -= 9                                           # the key cap takes the bottom of the face
	if icon != null:
		var iw: float = icon.get_width() * icon_scale
		var iy: float = fy + (5.0 if sub != "" else round((fh - iw) / 2))
		draw_texture_rect(icon, Rect2(round((w - iw) / 2), iy, iw, iw), false)
		if sub != "": Kit.tx(self, f, sub, w / 2, fy + fh - 19, fg, 12, 1, 1)
	elif text != "":
		Kit.tx(self, f, text, w / 2, fy + round((fh - 15) / 2), fg, 12, 1, 1 if fg.get_luminance() > .5 else 0)
	if cd > 0:
		var ch: float = round((face.size.y - 6) * minf(1.0, cd))
		draw_rect(Rect2(3, face.end.y - 3 - ch, w - 6, ch), Color(15 / 255.0, 16 / 255.0, 28 / 255.0, .6))
	if key != "":
		draw_texture(Art.tex("ui/ui_key_common"), Vector2(round(w / 2) - 9, face.end.y - 13))
		Kit.tx(self, f, key, round(w / 2), face.end.y - 13, Kit.PAPER if cd <= 0 else Kit.DIM, 12, 1, 0)
	if dim: draw_rect(Rect2(1, face.position.y + 1, w - 2, face.size.y - 2), Color(15 / 255.0, 16 / 255.0, 28 / 255.0, .55))
