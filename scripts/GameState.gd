extends Node

var party: Array = []
var player_deck: Array = []
var completed_nodes: Array = []
var current_encounter_id: String = ""
var current_chapter: String = ""
var run_started: bool = false


func start_new_run() -> void:
	party.clear()
	player_deck.clear()
	completed_nodes.clear()

	for hero_data in DataManager.characters:
		var hero: Dictionary = hero_data.duplicate(true)
		hero["defeated"] = false
		_reset_hero_battle_temp_states(hero)
		party.append(hero)

	for card_data in DataManager.cards:
		player_deck.append(str(card_data["id"]))

	current_chapter = "starless_road"
	current_encounter_id = "roadside_shades"
	run_started = true

	print("GameState started a new run with %d heroes and %d cards." % [party.size(), player_deck.size()])


func get_living_party_members() -> Array:
	var living_party: Array = []

	for hero in party:
		if int(hero.get("hp", 0)) > 0:
			living_party.append(hero)

	return living_party


func update_party_member(updated_hero: Dictionary) -> void:
	var updated_id: String = str(updated_hero.get("id", ""))

	for index in range(party.size()):
		var hero: Dictionary = party[index]

		if str(hero.get("id", "")) == updated_id:
			party[index] = updated_hero.duplicate(true)
			return

	push_warning("Could not update missing party member: " + updated_id)


func reset_battle_temp_states() -> void:
	for hero in party:
		_reset_hero_battle_temp_states(hero)


func _reset_hero_battle_temp_states(hero: Dictionary) -> void:
	hero["defending"] = false
	hero["shield_amount"] = 0
	hero["next_attack_bonus"] = 0
