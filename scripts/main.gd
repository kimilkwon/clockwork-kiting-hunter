extends Node
## Root of the game: owns the hunt (Game) and the menu screens (Menu) and switches between them.

var game: Node2D
var menu: CanvasLayer

func _ready() -> void:
	get_tree().quit_on_go_back = false      # the phone's back button is handled below
	game = load("res://scripts/game.gd").new()
	game.name = "Game"
	add_child(game)
	menu = load("res://scripts/menu.gd").new()
	menu.name = "Menu"
	add_child(menu)
	menu.start_requested.connect(_on_start)
	game.hunt_closed.connect(_on_closed)
	menu.open_menu()
	_trail_check()

func _on_start() -> void:
	Trail.begin()
	menu.close_menu()
	game.start_hunt()

func _on_closed(open_training: bool) -> void:
	menu.open_menu()
	if open_training:
		menu.open_training()

## Android back button / gesture: step back one screen; leave the game only from the main menu.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		_trail_write("")                                  # put away or closed by the player: not a crash
		_trail_t = 0.0
	if what != NOTIFICATION_WM_GO_BACK_REQUEST or game == null: return
	var st: String = game.state
	if st == "play" or st == "pause": game.togglePause()
	elif st == "over": game.quit_to_menu()
	elif st != "idle": pass                                  # choosing a card: nothing to go back to
	elif menu.screen != "menu": menu.back()
	else: get_tree().quit()

# ---- crash trail: a line about the hunt is saved every few seconds, so that if the app dies mid-hunt
# ---- the next launch can say where it was. Cleared whenever the hunt is left or the app is put away normally.
const TRAIL := "user://trail.txt"
var _trail_t := -1.0
var _trail_note: Button

func _trail_write(s: String) -> void:
	var f := FileAccess.open(TRAIL, FileAccess.WRITE)
	if f: f.store_string(s)

func _trail_check() -> void:
	if not FileAccess.file_exists(TRAIL): return
	var s := FileAccess.get_file_as_string(TRAIL)
	_trail_write("")
	if not s.begins_with("HUNT"): return
	var layer := CanvasLayer.new()
	layer.layer = 60
	add_child(layer)
	_trail_note = Button.new()
	_trail_note.text = "지난 실행이 사냥 도중 끊겼습니다 (눌러서 닫기)\n" + s.substr(5) + "\n— 끊기기 직전 처음 일어난 일 —\n" + Trail.last(14)
	_trail_note.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var k: int = maxi(1, int(floor(minf(vs.x / 360.0, vs.y / 340.0))))
	_trail_note.add_theme_font_size_override("font_size", 12 * k)
	_trail_note.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_trail_note.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_trail_note.offset_top = -300 * k
	_trail_note.pressed.connect(layer.queue_free)
	layer.add_child(_trail_note)

func _process(dt: float) -> void:
	if game == null: return
	var st: String = game.state
	if st == "idle" or st == "over":
		if _trail_t >= 0.0:
			_trail_t = -1.0
			_trail_write("")
			Trail.end()
		return
	if _trail_t < 0.0 and Trail._f == null: Trail.begin()
	Trail.clock = "제%d장 %s" % [int(game.stage) + 1, Meta.fmt(game.t)]
	_trail_t = maxf(_trail_t, 0.0) + dt
	if _trail_t < 2.0: return
	_trail_t = 0.0
	_trail_write("HUNT 제%d장 %s · 상태 %s · 적 %d · 그리기 %d · fps %d · 메모리 %dMB(최대 %dMB) · 화면 %s · %s · %s" % [
		int(game.stage) + 1, Meta.fmt(game.t), st, game.en.size(),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), int(Engine.get_frames_per_second()),
		int(OS.get_static_memory_usage() / 1048576.0), int(OS.get_static_memory_peak_usage() / 1048576.0),
		str(DisplayServer.window_get_size()), OS.get_model_name(), RenderingServer.get_video_adapter_name()])
