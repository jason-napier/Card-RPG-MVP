extends Control

signal navigation_requested(screen_name: String)

@onready var chapter_name_label: Label = $CenterContainer/VBoxContainer/ChapterNameLabel
@onready var chapter_description_label: Label = $CenterContainer/VBoxContainer/ChapterDescriptionLabel
@onready var node_name_label: Label = $CenterContainer/VBoxContainer/NodeNameLabel
@onready var node_type_label: Label = $CenterContainer/VBoxContainer/NodeTypeLabel
@onready var main_action_button: Button = $CenterContainer/VBoxContainer/MainActionButton
@onready var deck_button: Button = $CenterContainer/VBoxContainer/DeckButton

var current_node: Dictionary = {}


func _ready() -> void:
	if not GameState.run_started:
		GameState.start_new_run()

	main_action_button.pressed.connect(_on_main_action_button_pressed)
	deck_button.pressed.connect(_on_deck_button_pressed)
	_update_map_display()


func _update_map_display() -> void:
	var chapter: Dictionary = GameState.get_current_chapter()
	current_node = GameState.get_current_node()

	if chapter.is_empty() or current_node.is_empty():
		chapter_name_label.text = "The Starless Road"
		chapter_description_label.text = "Mission complete."
		node_name_label.text = "No more nodes."
		node_type_label.text = "Complete"
		main_action_button.text = "Return to Main Menu"
		return

	chapter_name_label.text = str(chapter["name"])
	chapter_description_label.text = str(chapter["description"])
	node_name_label.text = "Current Node: " + str(current_node["display_name"])
	node_type_label.text = "Type: " + str(current_node["type"])
	main_action_button.text = _get_action_text(str(current_node["type"]))


func _get_action_text(node_type: String) -> String:
	if node_type == "event":
		return "Begin Event"
	if node_type == "moral_trust_event":
		return "Resolve Conflict"
	if node_type == "battle":
		return "Enter Battle"
	if node_type == "boss":
		return "Face the Boss"
	if node_type == "reward":
		return "Claim Reward"
	if node_type == "camp":
		return "Make Camp"
	if node_type == "complete":
		return "Complete Mission"

	return "Continue"


func _on_main_action_button_pressed() -> void:
	current_node = GameState.get_current_node()

	if current_node.is_empty():
		navigation_requested.emit("main_menu")
		return

	var node_type: String = str(current_node["type"])

	if node_type == "event" or node_type == "moral_trust_event" or node_type == "complete":
		GameState.set_current_event_for_node(current_node)
		navigation_requested.emit("event")
	elif node_type == "battle" or node_type == "boss":
		GameState.set_current_encounter_for_node(current_node)
		navigation_requested.emit("battle")
	elif node_type == "reward":
		navigation_requested.emit("reward")
	elif node_type == "camp":
		navigation_requested.emit("camp")


func _on_deck_button_pressed() -> void:
	navigation_requested.emit("deck")
