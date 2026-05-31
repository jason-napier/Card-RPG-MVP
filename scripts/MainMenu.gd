extends Control

signal navigation_requested(screen_name: String)

@onready var journey_map_button: Button = $CenterContainer/VBoxContainer/JourneyMapButton


func _ready() -> void:
	journey_map_button.pressed.connect(_on_journey_map_button_pressed)


func _on_journey_map_button_pressed() -> void:
	GameState.start_new_run()
	# Ask Main.gd to handle the actual screen change.
	navigation_requested.emit("journey_map")
