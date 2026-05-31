extends Control

signal navigation_requested(screen_name: String)

@onready var title_label: Label = $CenterContainer/VBoxContainer/TitleLabel
@onready var description_label: Label = $CenterContainer/VBoxContainer/DescriptionLabel
@onready var break_camp_button: Button = $CenterContainer/VBoxContainer/BreakCampButton

var camp_completed: bool = false


func _ready() -> void:
	break_camp_button.pressed.connect(_on_break_camp_button_pressed)
	_load_current_camp()


func _load_current_camp() -> void:
	var node_data: Dictionary = GameState.get_current_node()

	if not node_data.is_empty():
		title_label.text = str(node_data["display_name"])
	else:
		title_label.text = "A Fire Without Stars"

	description_label.text = "The party pauses beside a small fire. Real camp choices will arrive later."


func _on_break_camp_button_pressed() -> void:
	if camp_completed:
		return

	camp_completed = true
	GameState.advance_to_next_node()
	navigation_requested.emit("journey_map")
