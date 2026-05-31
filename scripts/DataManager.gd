extends Node

var characters: Array = []
var cards: Array = []
var enemies: Array = []
var encounters: Array = []
var chapters: Array = []
var events: Array = []


func _ready() -> void:
	load_all_data()


func load_all_data() -> void:
	characters = _load_json_array("res://data/characters.json")
	cards = _load_json_array("res://data/cards.json")
	enemies = _load_json_array("res://data/enemies.json")
	encounters = _load_json_array("res://data/encounters.json")
	chapters = _load_json_array("res://data/chapters.json")
	events = _load_json_array("res://data/events.json")

	print("DataManager loaded %d characters." % characters.size())
	print("DataManager loaded %d cards." % cards.size())
	print("DataManager loaded %d enemies." % enemies.size())
	print("DataManager loaded %d encounters." % encounters.size())
	print("DataManager loaded %d chapters." % chapters.size())
	print("DataManager loaded %d events." % events.size())


func _load_json_array(file_path: String) -> Array:
	if not FileAccess.file_exists(file_path):
		push_warning("Missing data file: " + file_path)
		return []

	var file_text: String = FileAccess.get_file_as_string(file_path)
	var parsed_data = JSON.parse_string(file_text)

	if typeof(parsed_data) != TYPE_ARRAY:
		push_warning("Data file must contain a JSON array: " + file_path)
		return []

	return parsed_data


func get_names(items: Array) -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()

	for item in items:
		if item is Dictionary and item.has("name"):
			names.append(str(item["name"]))

	return names
