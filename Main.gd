extends Control

const SCREENS: Dictionary = {
	"main_menu": preload("res://scenes/MainMenu.tscn"),
	"journey_map": preload("res://scenes/JourneyMap.tscn"),
	"battle": preload("res://scenes/BattleScreen.tscn"),
	"event": preload("res://scenes/EventScreen.tscn"),
	"camp": preload("res://scenes/CampScreen.tscn"),
	"reward": preload("res://scenes/RewardScreen.tscn"),
	"deck": preload("res://scenes/DeckView.tscn"),
}

@onready var screen_container: Control = $ScreenContainer

var current_screen: Control


func _ready() -> void:
	change_screen("main_menu")


func change_screen(screen_name: String) -> void:
	if not SCREENS.has(screen_name):
		push_warning("Unknown screen requested: " + screen_name)
		return

	# Keep only one screen active inside the screen container.
	if current_screen != null:
		screen_container.remove_child(current_screen)
		current_screen.queue_free()

	current_screen = SCREENS[screen_name].instantiate()
	screen_container.add_child(current_screen)

	# Screens ask Main to navigate instead of changing scenes themselves.
	if current_screen.has_signal("navigation_requested"):
		current_screen.connect("navigation_requested", Callable(self, "change_screen"))
