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

func _on_start() -> void:
	menu.close_menu()
	game.start_hunt()

func _on_closed(open_training: bool) -> void:
	menu.open_menu()
	if open_training:
		menu.open_training()

## Android back button / gesture: step back one screen; leave the game only from the main menu.
func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST or game == null: return
	var st: String = game.state
	if st == "play" or st == "pause": game.togglePause()
	elif st == "over": game.quit_to_menu()
	elif st != "idle": pass                                  # choosing a card: nothing to go back to
	elif menu.screen != "menu": menu.back()
	else: get_tree().quit()
