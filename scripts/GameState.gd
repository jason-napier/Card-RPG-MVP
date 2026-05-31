extends Node

var party: Array = []
var player_deck: Array = []
var completed_nodes: Array = []
var current_chapter_id: String = ""
var current_chapter: String = ""
var current_node_index: int = 0
var current_node_id: String = ""
var current_node_data: Dictionary = {}
var current_encounter_id: String = ""
var current_event_id: String = ""
var story_flags: Dictionary = {}
var run_started: bool = false


func start_new_run() -> void:
	party.clear()
	player_deck.clear()
	completed_nodes.clear()
	story_flags.clear()

	for hero_data in DataManager.characters:
		var hero: Dictionary = hero_data.duplicate(true)
		hero["defeated"] = false
		_reset_hero_battle_temp_states(hero)
		party.append(hero)

	for card_data in DataManager.cards:
		player_deck.append(str(card_data["id"]))

	current_chapter_id = "starless_road"
	current_chapter = current_chapter_id
	current_node_index = 0
	current_encounter_id = "roadside_shades"
	current_event_id = ""
	run_started = true
	_refresh_current_node()

	print("GameState started a new run with %d heroes and %d cards." % [party.size(), player_deck.size()])


func get_current_chapter() -> Dictionary:
	for chapter in DataManager.chapters:
		if chapter is Dictionary and str(chapter.get("id", "")) == current_chapter_id:
			return chapter

	return {}


func get_current_node() -> Dictionary:
	_refresh_current_node()
	return current_node_data


func advance_to_next_node() -> void:
	var current_node: Dictionary = get_current_node()

	if not current_node.is_empty():
		var completed_node_id: String = str(current_node["id"])

		if not completed_nodes.has(completed_node_id):
			completed_nodes.append(completed_node_id)

	current_node_index += 1
	_refresh_current_node()


func set_current_encounter_for_node(node_data: Dictionary) -> void:
	current_encounter_id = str(node_data.get("target_id", ""))


func set_current_event_for_node(node_data: Dictionary) -> void:
	current_event_id = str(node_data.get("target_id", ""))


func get_current_event() -> Dictionary:
	for event_data in DataManager.events:
		if event_data is Dictionary and str(event_data.get("id", "")) == current_event_id:
			return event_data

	return {}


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


func _refresh_current_node() -> void:
	var chapter: Dictionary = get_current_chapter()

	if chapter.is_empty():
		current_node_id = ""
		current_node_data = {}
		return

	var nodes: Array = []

	if chapter.has("nodes"):
		nodes.assign(chapter["nodes"])

	if current_node_index < 0 or current_node_index >= nodes.size():
		current_node_id = ""
		current_node_data = {}
		return

	var node_data: Dictionary = nodes[current_node_index] as Dictionary
	current_node_data = node_data.duplicate(true)
	current_node_id = str(current_node_data["id"])


func _reset_hero_battle_temp_states(hero: Dictionary) -> void:
	hero["defending"] = false
	hero["shield_amount"] = 0
	hero["next_attack_bonus"] = 0
