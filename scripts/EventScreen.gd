extends Control

signal navigation_requested(screen_name: String)

@onready var title_label: Label = $CenterContainer/VBoxContainer/TitleLabel
@onready var description_label: Label = $CenterContainer/VBoxContainer/DescriptionLabel
@onready var choices_container: VBoxContainer = $CenterContainer/VBoxContainer/ChoicesContainer
@onready var failure_options: HBoxContainer = $CenterContainer/VBoxContainer/FailureOptions
@onready var accept_result_button: Button = $CenterContainer/VBoxContainer/FailureOptions/AcceptResultButton
@onready var reassure_button: Button = $CenterContainer/VBoxContainer/FailureOptions/ReassureButton
@onready var force_action_button: Button = $CenterContainer/VBoxContainer/FailureOptions/ForceActionButton
@onready var message_label: Label = $CenterContainer/VBoxContainer/MessageLabel
@onready var continue_button: Button = $CenterContainer/VBoxContainer/ContinueButton

var event_data: Dictionary = {}
var selected_choice: Dictionary = {}
var protesting_hero: Dictionary = {}
var event_completed: bool = false
var node_advanced: bool = false
var reassure_used: bool = false
var is_moral_trust_event: bool = false


func _ready() -> void:
	randomize()
	accept_result_button.pressed.connect(_on_accept_result_button_pressed)
	reassure_button.pressed.connect(_on_reassure_button_pressed)
	force_action_button.pressed.connect(_on_force_action_button_pressed)
	continue_button.pressed.connect(_on_continue_button_pressed)

	failure_options.hide()
	continue_button.hide()
	_load_current_event()


func _load_current_event() -> void:
	event_data = GameState.get_current_event()
	var current_node: Dictionary = GameState.get_current_node()
	is_moral_trust_event = GameState.current_event_id == "cultist_aftermath" or str(current_node.get("type", "")) == "moral_trust_event"

	if event_data.is_empty():
		title_label.text = "Event"
		description_label.text = "No event data found."
		message_label.text = ""
		continue_button.show()
		return

	title_label.text = str(event_data["name"])
	description_label.text = str(event_data["description"])
	message_label.text = "Choose a response."

	if is_moral_trust_event:
		_show_moral_trust_choices()
	else:
		_show_normal_choices()


func _show_normal_choices() -> void:
	for choice in event_data["choices"]:
		var choice_data: Dictionary = choice as Dictionary
		var button: Button = Button.new()
		button.text = str(choice_data["text"])
		button.pressed.connect(_on_normal_choice_pressed.bind(button.text))
		choices_container.add_child(button)


func _show_moral_trust_choices() -> void:
	for choice in event_data["choices"]:
		var choice_data: Dictionary = choice as Dictionary
		var hero: Dictionary = _get_party_member(str(choice_data["trust_character_id"]))
		var trust_chance: int = _get_trust_chance(hero)
		var button: Button = Button.new()
		button.text = "%s - %s Protests - Trust %d%%" % [
			choice_data["text"],
			choice_data["protester"],
			trust_chance
		]
		button.pressed.connect(_on_moral_choice_pressed.bind(choice_data))
		choices_container.add_child(button)


func _on_normal_choice_pressed(choice_text: String) -> void:
	if event_completed:
		return

	event_completed = true
	message_label.text = "Selected: " + choice_text
	_clear_choices()
	continue_button.show()


func _on_moral_choice_pressed(choice: Dictionary) -> void:
	if event_completed:
		return

	selected_choice = choice
	protesting_hero = _get_party_member(str(selected_choice["trust_character_id"]))
	reassure_used = false
	_clear_choices()
	_attempt_trust_check()


func _attempt_trust_check() -> void:
	var trust_chance: int = _get_trust_chance(protesting_hero)
	var trust_roll: int = randi_range(1, 100)

	message_label.text = "%s rolls Trust: %d vs %d%%." % [
		protesting_hero["name"],
		trust_roll,
		trust_chance
	]

	if trust_roll <= trust_chance:
		_apply_final_outcome(str(selected_choice["success_outcome"]), false, true)
	else:
		_show_failure_options()


func _show_failure_options() -> void:
	message_label.text += "\n%s resists the guidance." % protesting_hero["name"]
	failure_options.show()
	reassure_button.disabled = reassure_used

	if reassure_used:
		message_label.text += "\nThe sign has already been given."


func _on_accept_result_button_pressed() -> void:
	if event_completed:
		return

	_apply_final_outcome(str(selected_choice["accept_result_outcome"]), false, false)


func _on_reassure_button_pressed() -> void:
	if event_completed:
		return

	if reassure_used:
		message_label.text += "\nThe sign has already been given."
		reassure_button.disabled = true
		return

	# Later this should cost a persistent cosmic resource or event Starlight.
	reassure_used = true
	failure_options.hide()
	message_label.text = "You send a quiet sign of reassurance."
	_attempt_trust_check()


func _on_force_action_button_pressed() -> void:
	if event_completed:
		return

	protesting_hero["trust"] = max(0, int(protesting_hero.get("trust", 0)) - 15)
	_apply_final_outcome(str(selected_choice["force_outcome"]), true, false)


func _apply_final_outcome(outcome: String, was_forced: bool, apply_success_bonus: bool) -> void:
	event_completed = true
	failure_options.hide()
	GameState.story_flags["cultists_outcome"] = outcome
	if apply_success_bonus:
		_apply_outcome_trust_bonus(outcome)
	message_label.text = _get_outcome_text(outcome, was_forced)
	continue_button.show()


func _apply_outcome_trust_bonus(outcome: String) -> void:
	if outcome == "spared":
		_change_party_trust("healer", 5)
	elif outcome == "executed":
		_change_party_trust("striker", 5)


func _get_outcome_text(outcome: String, was_forced: bool) -> String:
	var choice_text: String = str(selected_choice.get("text", ""))

	if was_forced and outcome == "spared":
		return "Starlight coils around the Striker's weapon hand. They lower the blade, furious and afraid. \"Don't do that again.\""
	if was_forced and outcome == "executed":
		return "The Healer reaches out to stop it, but the unseen command presses down like a closing hand. When it is over, they will not look toward the sky."
	if outcome == "escaped":
		return "The Striker refuses to fully lower their weapon. In the confusion, the cultists panic and flee into the woods."
	if choice_text == "Execute the Cultists" and outcome == "spared":
		return "The Healer steps between the party and the helpless cultists. Their light shields the wounded from further harm."
	if outcome == "spared":
		return "The cultists are spared. The Healer's trust grows as mercy wins the moment."
	if outcome == "executed":
		return "The cultists are executed. The Striker's trust grows as the threat is ended."

	return "Outcome recorded: " + outcome


func _change_party_trust(hero_id: String, amount: int) -> void:
	var hero: Dictionary = _get_party_member(hero_id)

	if hero.is_empty():
		return

	hero["trust"] = min(100, int(hero.get("trust", 0)) + amount)


func _get_party_member(hero_id: String) -> Dictionary:
	for hero in GameState.party:
		if hero is Dictionary and str(hero.get("id", "")) == hero_id:
			return hero

	return {}


func _get_trust_chance(hero: Dictionary) -> int:
	return int(clamp(int(hero.get("trust", 0)), 5, 95))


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
