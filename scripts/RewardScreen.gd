extends Control

signal navigation_requested(screen_name: String)

@onready var message_label: Label = $CenterContainer/VBoxContainer/MessageLabel
@onready var add_card_button: Button = $CenterContainer/VBoxContainer/RewardButtons/AddCardButton
@onready var restore_party_button: Button = $CenterContainer/VBoxContainer/RewardButtons/RestorePartyButton
@onready var build_trust_button: Button = $CenterContainer/VBoxContainer/RewardButtons/BuildTrustButton
@onready var choices_container: VBoxContainer = $CenterContainer/VBoxContainer/ChoicesContainer
@onready var continue_button: Button = $CenterContainer/VBoxContainer/ContinueButton

var reward_chosen: bool = false
var node_advanced: bool = false


func _ready() -> void:
	add_card_button.pressed.connect(_on_add_card_button_pressed)
	restore_party_button.pressed.connect(_on_restore_party_button_pressed)
	build_trust_button.pressed.connect(_on_build_trust_button_pressed)
	continue_button.pressed.connect(_on_continue_button_pressed)

	continue_button.hide()
	message_label.text = "Choose one reward."


func _on_add_card_button_pressed() -> void:
	if reward_chosen:
		return

	_clear_choices()
	message_label.text = "Choose a card to add to your deck."

	var cards_to_show: int = min(3, DataManager.cards.size())

	for index in range(cards_to_show):
		var card: Dictionary = DataManager.cards[index]
		var button: Button = Button.new()
		button.text = "%s\nCost: %d\n%s" % [
			card["name"],
			card["cost"],
			card["description"]
		]
		button.pressed.connect(_on_card_reward_selected.bind(card))
		choices_container.add_child(button)


func _on_card_reward_selected(card: Dictionary) -> void:
	if reward_chosen:
		return

	GameState.player_deck.append(str(card["id"]))
	_finish_reward("Added %s to your deck." % card["name"])


func _on_restore_party_button_pressed() -> void:
	if reward_chosen:
		return

	for hero in GameState.party:
		if int(hero.get("hp", 0)) > 0:
			hero["hp"] = min(int(hero["max_hp"]), int(hero["hp"]) + 5)

	_finish_reward("Living party members restored 5 HP.")


func _on_build_trust_button_pressed() -> void:
	if reward_chosen:
		return

	_clear_choices()
	message_label.text = "Choose a party member to gain 10 Trust."

	for hero in GameState.party:
		var button: Button = Button.new()
		button.text = "%s - Trust %d" % [hero["name"], hero["trust"]]
		button.pressed.connect(_on_trust_reward_selected.bind(hero))
		choices_container.add_child(button)


func _on_trust_reward_selected(hero: Dictionary) -> void:
	if reward_chosen:
		return

	hero["trust"] = min(100, int(hero.get("trust", 0)) + 10)
	_finish_reward("%s gained 10 Trust." % hero["name"])


func _finish_reward(message: String) -> void:
	reward_chosen = true
	message_label.text = message
	_clear_choices()
	add_card_button.disabled = true
	restore_party_button.disabled = true
	build_trust_button.disabled = true
	continue_button.show()


func _on_continue_button_pressed() -> void:
	if node_advanced:
		return

	node_advanced = true
	GameState.advance_to_next_node()
	navigation_requested.emit("journey_map")


func _clear_choices() -> void:
	for child in choices_container.get_children():
		choices_container.remove_child(child)
		child.queue_free()
