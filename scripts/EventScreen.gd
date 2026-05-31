extends Control

signal navigation_requested(screen_name: String)

@onready var title_label: Label = $CenterContainer/VBoxContainer/TitleLabel
@onready var description_label: Label = $CenterContainer/VBoxContainer/DescriptionLabel
@onready var choices_container: VBoxContainer = $CenterContainer/VBoxContainer/ChoicesContainer
@onready var message_label: Label = $CenterContainer/VBoxContainer/MessageLabel
@onready var continue_button: Button = $CenterContainer/VBoxContainer/ContinueButton

var event_completed: bool = false
var node_advanced: bool = false


func _ready() -> void:
	continue_button.pressed.connect(_on_continue_button_pressed)
	continue_button.hide()
	_load_current_event()


func _load_current_event() -> void:
	var event_data: Dictionary = GameState.get_current_event()

	if event_data.is_empty():
		title_label.text = "Event"
		description_label.text = "No event data found."
		message_label.text = ""
		continue_button.show()
		return

	title_label.text = str(event_data["name"])
	description_label.text = str(event_data["description"])
	message_label.text = "Choose a response."

	for choice in event_data["choices"]:
		var choice_data: Dictionary = choice as Dictionary
		var button: Button = Button.new()
		button.text = str(choice_data["text"])
		button.pressed.connect(_on_choice_pressed.bind(button.text))
		choices_container.add_child(button)


func _on_choice_pressed(choice_text: String) -> void:
	if event_completed:
		return

	event_completed = true
	message_label.text = "Selected: " + choice_text
	_clear_choices()
	continue_button.show()


func _on_continue_button_pressed() -> void:
	if node_advanced:
		return

	event_completed = true
	node_advanced = true
	GameState.advance_to_next_node()
	navigation_requested.emit("journey_map")


func _clear_choices() -> void:
	for child in choices_container.get_children():
		choices_container.remove_child(child)
		child.queue_free()
