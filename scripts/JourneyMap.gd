extends Control

signal navigation_requested(screen_name: String)

@onready var battle_button: Button = $CenterContainer/VBoxContainer/BattleButton
@onready var event_button: Button = $CenterContainer/VBoxContainer/EventButton
@onready var camp_button: Button = $CenterContainer/VBoxContainer/CampButton
@onready var reward_button: Button = $CenterContainer/VBoxContainer/RewardButton
@onready var deck_button: Button = $CenterContainer/VBoxContainer/DeckButton


func _ready() -> void:
	battle_button.pressed.connect(_on_battle_button_pressed)
	event_button.pressed.connect(_on_event_button_pressed)
	camp_button.pressed.connect(_on_camp_button_pressed)
	reward_button.pressed.connect(_on_reward_button_pressed)
	deck_button.pressed.connect(_on_deck_button_pressed)


func _on_battle_button_pressed() -> void:
	# Ask Main.gd to handle the actual screen change.
	navigation_requested.emit("battle")


func _on_event_button_pressed() -> void:
	navigation_requested.emit("event")


func _on_camp_button_pressed() -> void:
	navigation_requested.emit("camp")


func _on_reward_button_pressed() -> void:
	navigation_requested.emit("reward")


func _on_deck_button_pressed() -> void:
	navigation_requested.emit("deck")
