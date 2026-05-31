extends Control

signal navigation_requested(screen_name: String)

@onready var title_label: Label = $CenterContainer/VBoxContainer/TitleLabel
@onready var description_label: Label = $CenterContainer/VBoxContainer/DescriptionLabel
@onready var party_status_label: Label = $CenterContainer/VBoxContainer/PartyStatusLabel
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
var is_broken_shrine_event: bool = false
var is_voice_event: bool = false
var trust_context: String = ""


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
	is_broken_shrine_event = GameState.current_event_id == "broken_shrine"
	is_voice_event = GameState.current_event_id == "voice_in_the_dark"

	if event_data.is_empty():
		title_label.text = "Event"
		description_label.text = "No event data found."
		message_label.text = ""
		continue_button.show()
		return

	title_label.text = str(event_data["name"])
	description_label.text = _get_event_description_text()
	message_label.text = "Choose a response."
	_update_party_status()

	if is_voice_event:
		_show_voice_choices()
	elif is_broken_shrine_event:
		_show_broken_shrine_choices()
	elif is_moral_trust_event:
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


func _get_event_description_text() -> String:
	var description: String = str(event_data["description"])

	if not is_voice_event:
		return description

	var reactions: PackedStringArray = PackedStringArray()
	var cultists_outcome: String = str(GameState.story_flags.get("cultists_outcome", ""))
	var shrine_outcome: String = str(GameState.story_flags.get("shrine_outcome", ""))

	if cultists_outcome == "spared":
		reactions.append("The voice curls around the memory of mercy. 'You spared them because it wanted you soft.'")
	elif cultists_outcome == "executed":
		reactions.append("The voice lingers on the memory of blood. 'You killed them because it needed you obedient.'")
	elif cultists_outcome == "escaped":
		reactions.append("The voice laughs softly. 'Even your mercy became uncertainty.'")

	if shrine_outcome == "restored":
		reactions.append("The restored shrine glimmers faintly behind you, as if resisting the voice.")
	elif shrine_outcome == "destroyed":
		reactions.append("The broken shrine is far behind, but its silence seems to follow the party.")
	elif shrine_outcome == "power_drawn":
		reactions.append("The Mage still feels the stolen starlight humming beneath their skin.")

	if reactions.is_empty():
		return description

	return description + "\n\n" + "\n\n".join(reactions)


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


func _show_broken_shrine_choices() -> void:
	var restore_button: Button = Button.new()
	restore_button.text = "Let the Healer restore the shrine."
	restore_button.pressed.connect(_on_shrine_restore_pressed)
	choices_container.add_child(restore_button)

	var mage: Dictionary = _get_party_member("mage")
	var mage_button: Button = Button.new()
	mage_button.text = "Guide the Mage to draw power - Trust %d%%" % _get_trust_chance(mage)
	mage_button.pressed.connect(_on_shrine_power_pressed)
	choices_container.add_child(mage_button)

	var guardian: Dictionary = _get_party_member("guardian")
	var guardian_button: Button = Button.new()
	guardian_button.text = "Tell the Guardian to destroy the altar - Trust %d%%" % _get_trust_chance(guardian)
	guardian_button.pressed.connect(_on_shrine_destroy_pressed)
	choices_container.add_child(guardian_button)

	var leave_button: Button = Button.new()
	leave_button.text = "Leave the shrine untouched."
	leave_button.pressed.connect(_on_shrine_leave_pressed)
	choices_container.add_child(leave_button)


func _show_voice_choices() -> void:
	var silent_button: Button = Button.new()
	silent_button.text = "Remain silent."
	silent_button.pressed.connect(_on_voice_silent_pressed)
	choices_container.add_child(silent_button)

	var gentle_button: Button = Button.new()
	gentle_button.text = "Send a gentle sign."
	gentle_button.pressed.connect(_on_voice_gentle_sign_pressed)
	choices_container.add_child(gentle_button)

	var target: Dictionary = _get_lowest_trust_living_party_member()
	var vision_button: Button = Button.new()
	vision_button.text = "Show a vision of victory - %s Trust %d%%" % [
		target.get("name", "Ally"),
		_get_trust_chance(target)
	]
	vision_button.pressed.connect(_on_voice_vision_pressed)
	choices_container.add_child(vision_button)

	var force_button: Button = Button.new()
	force_button.text = "Force courage into the party."
	force_button.pressed.connect(_on_voice_force_courage_pressed)
	choices_container.add_child(force_button)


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
	trust_context = "cultist"
	reassure_used = false
	_clear_choices()
	_attempt_trust_check()


func _on_shrine_restore_pressed() -> void:
	if event_completed:
		return

	for index in range(GameState.party.size()):
		var hero_data: Dictionary = GameState.party[index].duplicate(true)

		if int(hero_data.get("hp", 0)) > 0:
			hero_data["hp"] = min(int(hero_data["max_hp"]), int(hero_data["hp"]) + 2)
			GameState.party[index] = hero_data

	_change_party_trust("healer", 5)
	GameState.story_flags["shrine_outcome"] = "restored"
	_show_final_event_result("The Healer kneels beside the broken altar. Warm light spreads across the stones, and the party breathes easier.")


func _on_shrine_power_pressed() -> void:
	if event_completed:
		return

	trust_context = "shrine_power"
	protesting_hero = _get_party_member("mage")
	reassure_used = false
	_clear_choices()
	_attempt_trust_check()


func _on_shrine_destroy_pressed() -> void:
	if event_completed:
		return

	trust_context = "shrine_destroy"
	protesting_hero = _get_party_member("guardian")
	reassure_used = false
	_clear_choices()
	_attempt_trust_check()


func _on_shrine_leave_pressed() -> void:
	if event_completed:
		return

	GameState.story_flags["shrine_outcome"] = "left_untouched"
	_show_final_event_result("The party leaves the shrine behind. Its broken star watches them vanish into the dark.")


func _on_voice_silent_pressed() -> void:
	if event_completed:
		return

	GameState.story_flags["voice_response"] = "silent"
	_show_final_event_result("The party waits in silence. The dark voice fades, but not before planting its question in each of them.")


func _on_voice_gentle_sign_pressed() -> void:
	if event_completed:
		return

	var target: Dictionary = _get_lowest_trust_living_party_member()
	_change_party_trust(str(target.get("id", "")), 5)
	GameState.story_flags["voice_response"] = "gentle_sign"
	_show_final_event_result("A single warm spark drifts between the party members. The one who doubted most feels, for a moment, that they are not alone.")


func _on_voice_vision_pressed() -> void:
	if event_completed:
		return

	trust_context = "voice_vision"
	protesting_hero = _get_lowest_trust_living_party_member()
	reassure_used = false
	_clear_choices()
	_attempt_trust_check()


func _on_voice_force_courage_pressed() -> void:
	if event_completed:
		return

	var target: Dictionary = _get_lowest_trust_living_party_member()
	_change_party_trust(str(target.get("id", "")), -10)
	GameState.story_flags["voice_response"] = "forced_courage"
	GameState.story_flags["boss_forced_courage"] = true
	_show_final_event_result("The party stands taller, but not by choice. Courage fills them like borrowed fire. The lowest-trust character feels the command most sharply.")


func _attempt_trust_check() -> void:
	var trust_chance: int = _get_trust_chance(protesting_hero)
	var trust_roll: int = randi_range(1, 100)

	message_label.text = "%s rolls Trust: %d vs %d%%." % [
		protesting_hero["name"],
		trust_roll,
		trust_chance
	]

	if trust_roll <= trust_chance:
		if trust_context == "cultist":
			_apply_final_outcome(str(selected_choice["success_outcome"]), false, true)
		elif trust_context == "shrine_power":
			_apply_shrine_power_success(false)
		elif trust_context == "shrine_destroy":
			_apply_shrine_destroy_success(false)
		elif trust_context == "voice_vision":
			_apply_voice_vision_success(false)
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

	if trust_context == "cultist":
		_apply_final_outcome(str(selected_choice["accept_result_outcome"]), false, false)
	elif trust_context == "shrine_power":
		GameState.story_flags["shrine_outcome"] = "left_intact"
		_show_final_event_result("The Mage refuses to damage the shrine without understanding it.")
	elif trust_context == "shrine_destroy":
		GameState.story_flags["shrine_outcome"] = "protected"
		_show_final_event_result("The Guardian refuses to destroy a holy place without certainty.")
	elif trust_context == "voice_vision":
		GameState.story_flags["voice_response"] = "vision_refused"
		GameState.story_flags["boss_vision_bonus"] = false
		_show_final_event_result("The vision breaks apart before it reaches them. The character shakes their head, unable to accept what they cannot understand.")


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

	_change_party_trust(str(protesting_hero.get("id", "")), -15)

	if trust_context == "cultist":
		_apply_final_outcome(str(selected_choice["force_outcome"]), true, false)
	elif trust_context == "shrine_power":
		_apply_shrine_power_success(true)
	elif trust_context == "shrine_destroy":
		_apply_shrine_destroy_success(true)
	elif trust_context == "voice_vision":
		_apply_voice_vision_success(true)


func _apply_voice_vision_success(was_forced: bool) -> void:
	GameState.story_flags["boss_vision_bonus"] = true

	if was_forced:
		GameState.story_flags["voice_response"] = "vision_forced"
		_change_party_trust(str(protesting_hero.get("id", "")), -15)
		message_label.text = "The vision is forced into their mind like a door thrown open. They see victory - and flinch from the hand that showed it."
	else:
		GameState.story_flags["voice_response"] = "vision_success"
		_change_party_trust(str(protesting_hero.get("id", "")), 5)
		message_label.text = "The vision arrives as a flash of impossible certainty: the black milestone split, the darkness recoiling, one star returning to the sky."

	event_completed = true
	failure_options.hide()
	_update_party_status()
	continue_button.show()


func _apply_shrine_power_success(was_forced: bool) -> void:
	GameState.story_flags["shrine_outcome"] = "power_drawn"

	if was_forced:
		message_label.text = "The Mage is forced to draw power from beneath the altar. A thread of starlight rises, but their trust is wounded."
	else:
		_change_party_trust("mage", 5)
		message_label.text = "The Mage follows the unseen pattern beneath the altar. A thread of starlight rises from the stone and coils into a new sign."

	if _card_id_exists("clear_sign"):
		GameState.player_deck.append("clear_sign")

	event_completed = true
	failure_options.hide()
	_update_party_status()
	continue_button.show()


func _apply_shrine_destroy_success(was_forced: bool) -> void:
	GameState.story_flags["shrine_outcome"] = "destroyed"

	if was_forced:
		message_label.text = "The Guardian's weapon rises against their will. The altar breaks, but the silence afterward feels heavier than victory."
	else:
		_change_party_trust("striker", 3)
		message_label.text = "The Guardian brings their weapon down. The altar cracks, and the crawling dark beneath it goes silent."

	event_completed = true
	failure_options.hide()
	_update_party_status()
	continue_button.show()


func _show_final_event_result(result_text: String) -> void:
	event_completed = true
	failure_options.hide()
	_clear_choices()
	message_label.text = result_text
	_update_party_status()
	continue_button.show()


func _apply_final_outcome(outcome: String, was_forced: bool, apply_success_bonus: bool) -> void:
	event_completed = true
	failure_options.hide()
	GameState.story_flags["cultists_outcome"] = outcome
	if apply_success_bonus:
		_apply_outcome_trust_bonus(outcome)
	message_label.text = _get_outcome_text(outcome, was_forced)
	_update_party_status()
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
	var hero_index: int = _get_party_member_index(hero_id)

	if hero_index == -1:
		return

	var hero: Dictionary = GameState.party[hero_index].duplicate(true)
	hero["trust"] = clamp(int(hero.get("trust", 0)) + amount, 0, 100)
	GameState.party[hero_index] = hero


func _get_party_member(hero_id: String) -> Dictionary:
	for hero in GameState.party:
		if hero is Dictionary and str(hero.get("id", "")) == hero_id:
			return hero

	return {}


func _get_party_member_index(hero_id: String) -> int:
	for index in range(GameState.party.size()):
		var hero: Dictionary = GameState.party[index] as Dictionary

		if str(hero.get("id", "")) == hero_id:
			return index

	return -1


func _get_lowest_trust_living_party_member() -> Dictionary:
	var living_party: Array = GameState.get_living_party_members()

	if living_party.is_empty():
		return {}

	var lowest_trust_hero: Dictionary = living_party[0] as Dictionary

	for hero in living_party:
		var hero_data: Dictionary = hero as Dictionary

		if int(hero_data.get("trust", 0)) < int(lowest_trust_hero.get("trust", 0)):
			lowest_trust_hero = hero_data

	return lowest_trust_hero


func _update_party_status() -> void:
	var lines: PackedStringArray = PackedStringArray()
	lines.append("Party")

	for hero in GameState.party:
		var hero_data: Dictionary = hero as Dictionary
		lines.append("%s - HP %d/%d - Trust %d" % [
			hero_data["name"],
			hero_data["hp"],
			hero_data["max_hp"],
			hero_data["trust"]
		])

	party_status_label.text = "\n".join(lines)


func _card_id_exists(card_id: String) -> bool:
	for card in DataManager.cards:
		if card is Dictionary and str(card.get("id", "")) == card_id:
			return true

	return false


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
