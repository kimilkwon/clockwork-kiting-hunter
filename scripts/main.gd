extends Node
## Root of the game: owns the hunt (Game) and the menu screens (Menu) and switches between them.

var game: Node2D
var menu: CanvasLayer

func _ready() -> void:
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
