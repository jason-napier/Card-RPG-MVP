extends Control

signal navigation_requested(screen_name: String)

@onready var data_preview_label: Label = $CenterContainer/VBoxContainer/DataPreviewLabel
@onready var show_data_button: Button = $CenterContainer/VBoxContainer/ShowDataButton
@onready var journey_map_button: Button = $CenterContainer/VBoxContainer/JourneyMapButton


func _ready() -> void:
	show_data_button.pressed.connect(_on_show_data_button_pressed)
	journey_map_button.pressed.connect(_on_journey_map_button_pressed)


func _on_show_data_button_pressed() -> void:
	# This is only a debug preview so we can confirm JSON data is loading.
	var lines := PackedStringArray()
	lines.append("Heroes: " + ", ".join(DataManager.get_names(DataManager.characters)))
	lines.append("Cards: " + ", ".join(DataManager.get_names(DataManager.cards)))
	lines.append("Enemies: " + ", ".join(DataManager.get_names(DataManager.enemies)))
	lines.append("Encounters: " + ", ".join(DataManager.get_names(DataManager.encounters)))

	data_preview_label.text = "\n".join(lines)


func _on_journey_map_button_pressed() -> void:
	# Ask Main.gd to handle the actual screen change.
	navigation_requested.emit("journey_map")
