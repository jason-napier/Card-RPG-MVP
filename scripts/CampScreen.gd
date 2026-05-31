extends Control

signal navigation_requested(screen_name: String)

@onready var title_label: Label = $CenterContainer/VBoxContainer/TitleLabel
@onready var description_label: Label = $CenterContainer/VBoxContainer/DescriptionLabel
@onready var party_status_label: Label = $CenterContainer/VBoxContainer/PartyStatusLabel
@onready var action_buttons: VBoxContainer = $CenterContainer/VBoxContainer/ActionButtons
@onready var guardian_button: Button = $CenterContainer/VBoxContainer/ActionButtons/GuardianButton
@onready var striker_button: Button = $CenterContainer/VBoxContainer/ActionButtons/StrikerButton
@onready var mage_button: Button = $CenterContainer/VBoxContainer/ActionButtons/MageButton
@onready var healer_button: Button = $CenterContainer/VBoxContainer/ActionButtons/HealerButton
@onready var rest_button: Button = $CenterContainer/VBoxContainer/ActionButtons/RestButton
@onready var result_label: Label = $CenterContainer/VBoxContainer/ResultLabel
@onready var continue_button: Button = $CenterContainer/VBoxContainer/ContinueButton

var camp_action_chosen: bool = false
var node_advanced: bool = false


func _ready() -> void:
	guardian_button.pressed.connect(_on_speak_button_pressed.bind("guardian"))
	striker_button.pressed.connect(_on_speak_button_pressed.bind("striker"))
	mage_button.pressed.connect(_on_speak_button_pressed.bind("mage"))
	healer_button.pressed.connect(_on_speak_button_pressed.bind("healer"))
	rest_button.pressed.connect(_on_rest_button_pressed)
	continue_button.pressed.connect(_on_continue_button_pressed)

	continue_button.hide()
	_load_current_camp()
	_update_party_status()


func _load_current_camp() -> void:
	var node_data: Dictionary = GameState.get_current_node()

	if not node_data.is_empty():
		title_label.text = str(node_data["display_name"])
	else:
		title_label.text = "A Fire Without Stars"

	description_label.text = _get_camp_description()
	result_label.text = "Choose one camp action."


func _get_camp_description() -> String:
	var base_description: String = "The party makes camp beside an old milestone. The fire burns low, but gives no smoke. Above them, the sky remains empty."
	var cultists_outcome: String = str(GameState.story_flags.get("cultists_outcome", ""))
	var reaction_text: String = ""

	if cultists_outcome == "spared":
		reaction_text = "The spared cultists were left bound but breathing. The Healer seems relieved, though the Striker keeps watching the dark road behind them."
	elif cultists_outcome == "executed":
		reaction_text = "The cultists will not rise again. The Striker says nothing, but cleans their weapon for a long time. The Healer sits apart from the fire."
	elif cultists_outcome == "escaped":
		reaction_text = "The cultists fled into the woods during the argument. No one says it aloud, but everyone wonders whether mercy, hesitation, or fear made the choice for them."
	else:
		reaction_text = "The party sits in uneasy silence, each member listening for the unseen voice."

	return base_description + "\n\n" + reaction_text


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


func _on_speak_button_pressed(hero_id: String) -> void:
	if camp_action_chosen:
		return

	var hero_index: int = _get_party_member_index(hero_id)

	if hero_index == -1:
		return

	var hero: Dictionary = GameState.party[hero_index].duplicate(true)
	var old_trust: int = int(hero.get("trust", 0))
	var new_trust: int = min(100, old_trust + 10)
	hero["trust"] = new_trust
	GameState.party[hero_index] = hero

	print("Camp Trust action: %s old Trust %d new Trust %d" % [hero_id, old_trust, new_trust])

	_finish_camp_action("%s Trust increased by 10." % hero["name"])


func _on_rest_button_pressed() -> void:
	if camp_action_chosen:
		return

	for hero in GameState.party:
		var hero_data: Dictionary = hero as Dictionary

		if int(hero_data.get("hp", 0)) > 0:
			hero_data["hp"] = min(int(hero_data["max_hp"]), int(hero_data["hp"]) + 5)

	_finish_camp_action("The party rests quietly. Living heroes recover 5 HP.")


func _finish_camp_action(message: String) -> void:
	camp_action_chosen = true
	result_label.text = message
	_set_action_buttons_disabled(true)
	_update_party_status()
	continue_button.show()


func _set_action_buttons_disabled(disabled: bool) -> void:
	for child in action_buttons.get_children():
		if child is Button:
			var button: Button = child as Button
			button.disabled = disabled


func _on_continue_button_pressed() -> void:
	if node_advanced:
		return

	node_advanced = true
	GameState.advance_to_next_node()
	navigation_requested.emit("journey_map")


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
