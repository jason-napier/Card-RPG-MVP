extends Control

signal navigation_requested(screen_name: String)

@onready var party_list: VBoxContainer = $MarginContainer/MainLayout/CombatantsLayout/PartyPanel/PartyList
@onready var enemy_list: VBoxContainer = $MarginContainer/MainLayout/CombatantsLayout/EnemyPanel/EnemyList
@onready var encounter_label: Label = $MarginContainer/MainLayout/EncounterLabel
@onready var current_turn_label: Label = $MarginContainer/MainLayout/CurrentTurnLabel
@onready var starlight_label: Label = $MarginContainer/MainLayout/StarlightLabel
@onready var action_buttons: HBoxContainer = $MarginContainer/MainLayout/ActionButtons
@onready var attack_button: Button = $MarginContainer/MainLayout/ActionButtons/AttackButton
@onready var defend_button: Button = $MarginContainer/MainLayout/ActionButtons/DefendButton
@onready var special_guidance_button: Button = $MarginContainer/MainLayout/ActionButtons/SpecialGuidanceButton
@onready var guidance_failure_options: HBoxContainer = $MarginContainer/MainLayout/GuidanceFailureOptions
@onready var accept_result_button: Button = $MarginContainer/MainLayout/GuidanceFailureOptions/AcceptResultButton
@onready var reassure_button: Button = $MarginContainer/MainLayout/GuidanceFailureOptions/ReassureButton
@onready var force_action_button: Button = $MarginContainer/MainLayout/GuidanceFailureOptions/ForceActionButton
@onready var target_buttons: HBoxContainer = $MarginContainer/MainLayout/TargetButtons
@onready var outcome_buttons: HBoxContainer = $MarginContainer/MainLayout/OutcomeButtons
@onready var outcome_button: Button = $MarginContainer/MainLayout/OutcomeButtons/OutcomeButton
@onready var card_hand: HBoxContainer = $MarginContainer/MainLayout/HandScroll/CardHand
@onready var battle_log_scroll: ScrollContainer = $MarginContainer/MainLayout/BattleLogScroll
@onready var battle_log: Label = $MarginContainer/MainLayout/BattleLogScroll/BattleLog

var heroes: Array = []
var enemies: Array = []
var current_encounter: Dictionary = {}
var turn_order: Array = []
var battle_deck: Array = []
var hand: Array = []
var discard_pile: Array = []
var current_starlight: int = 0
var max_starlight: int = 10
var current_turn_index: int = 0
var current_actor: Dictionary = {}
var battle_over: bool = false
var battle_result_saved: bool = false
var battle_node_advanced: bool = false
var boss_action_index: int = 0
var pending_card_index: int = -1
var guidance_failure_pending: bool = false


func _ready() -> void:
	randomize()
	attack_button.pressed.connect(_on_attack_button_pressed)
	defend_button.pressed.connect(_on_defend_button_pressed)
	special_guidance_button.pressed.connect(_on_special_guidance_button_pressed)
	accept_result_button.pressed.connect(_on_accept_result_button_pressed)
	reassure_button.pressed.connect(_on_reassure_button_pressed)
	force_action_button.pressed.connect(_on_force_action_button_pressed)
	outcome_button.pressed.connect(_on_outcome_button_pressed)

	outcome_buttons.hide()
	target_buttons.hide()
	guidance_failure_options.hide()
	_start_battle()


func _start_battle() -> void:
	if not GameState.run_started:
		GameState.start_new_run()

	GameState.reset_battle_temp_states()
	boss_action_index = 0
	heroes = _build_heroes()
	current_encounter = _find_by_id(DataManager.encounters, GameState.current_encounter_id)
	enemies = _build_encounter_enemies(GameState.current_encounter_id)
	_setup_card_resources()
	_update_encounter_display()
	_add_log(str(current_encounter.get("intro_text", "A battle begins.")))
	_apply_boss_start_effects()
	_rebuild_turn_order()
	_start_current_turn()


func _build_heroes() -> Array:
	var built_heroes: Array = []

	for hero_data in GameState.party:
		var hero: Dictionary = hero_data.duplicate(true)
		hero["team"] = "hero"
		hero["defending"] = false
		hero["defeated"] = false
		hero["shield_amount"] = 0
		hero["next_attack_bonus"] = 0
		built_heroes.append(hero)

	return built_heroes


func _build_encounter_enemies(encounter_id: String) -> Array:
	var encounter: Dictionary = _find_by_id(DataManager.encounters, encounter_id)
	var built_enemies: Array = []
	var enemy_number: int = 1

	if encounter.is_empty():
		push_warning("Missing encounter: " + encounter_id)
		return built_enemies

	var encounter_enemy_ids: Array = []
	encounter_enemy_ids.assign(encounter["enemies"])

	for enemy_id in encounter_enemy_ids:
		var enemy_data: Dictionary = _find_by_id(DataManager.enemies, enemy_id)

		if enemy_data.is_empty():
			push_warning("Missing enemy: " + str(enemy_id))
			continue

		var enemy: Dictionary = enemy_data.duplicate(true)
		enemy["id"] = "%s_%d" % [enemy_id, enemy_number]
		if encounter_enemy_ids.size() > 1:
			enemy["name"] = "%s %d" % [enemy["name"], enemy_number]
		enemy["team"] = "enemy"
		enemy["defeated"] = false
		built_enemies.append(enemy)
		enemy_number += 1

	return built_enemies


func _update_encounter_display() -> void:
	if current_encounter.is_empty():
		encounter_label.text = "Encounter: Unknown"
		return

	encounter_label.text = "Encounter: " + str(current_encounter["name"])


func _is_doubt_eater_battle() -> bool:
	return str(current_encounter.get("id", "")) == "doubt_eater_encounter"


func _apply_boss_start_effects() -> void:
	if not _is_doubt_eater_battle():
		return

	_add_log("The Doubt-Eater watches the party, not with eyes, but with every fear they have carried down the road.")

	if bool(GameState.story_flags.get("boss_vision_bonus", false)):
		for hero in _get_living_heroes():
			hero["shield_amount"] = int(hero.get("shield_amount", 0)) + 1

		_add_log("The remembered vision steadies the party. Each hero gains a small shield.")

	if bool(GameState.story_flags.get("boss_forced_courage", false)):
		for hero in _get_living_heroes():
			hero["next_attack_bonus"] = int(hero.get("next_attack_bonus", 0)) + 1

		_add_log("Borrowed courage burns in the party's hands. Each hero's next attack gains +1 damage.")


func _setup_card_resources() -> void:
	battle_deck.clear()
	hand.clear()
	discard_pile.clear()

	for card_id in GameState.player_deck:
		var card_data: Dictionary = _find_by_id(DataManager.cards, str(card_id))

		if card_data.is_empty():
			push_warning("Missing player deck card: " + str(card_id))
			continue

		var card: Dictionary = card_data.duplicate(true)
		battle_deck.append(card)

	battle_deck.shuffle()
	current_starlight = 3
	max_starlight = 10
	_draw_until_hand_size(5)
	_update_card_display()
	_add_log("You draw your opening hand.")


func _find_by_id(items: Array, wanted_id: String) -> Dictionary:
	for item in items:
		if item is Dictionary and item.get("id", "") == wanted_id:
			return item

	return {}


func _rebuild_turn_order() -> void:
	turn_order.clear()

	for hero in heroes:
		if _is_alive(hero):
			turn_order.append(hero)

	for enemy in enemies:
		if _is_alive(enemy):
			turn_order.append(enemy)

	turn_order.sort_custom(_sort_by_speed)


func _sort_by_speed(a: Dictionary, b: Dictionary) -> bool:
	return int(a.get("speed", 0)) > int(b.get("speed", 0))


func _start_current_turn() -> void:
	_update_display()
	_clear_target_buttons()
	guidance_failure_pending = false
	guidance_failure_options.hide()

	if battle_over:
		return

	if _check_battle_end():
		return

	if turn_order.is_empty():
		return

	if current_turn_index >= turn_order.size():
		current_turn_index = 0

	current_actor = turn_order[current_turn_index]

	if not _is_alive(current_actor):
		_advance_turn()
		return

	current_turn_label.text = "Current turn: " + str(current_actor["name"])

	if current_actor["team"] == "hero":
		# Defending only lasts until it blocks damage or the hero's next turn begins.
		current_actor["defending"] = false
		special_guidance_button.text = "Special Guidance - Trust %d%%" % _get_trust_chance(current_actor)
		action_buttons.show()
		_update_card_display()
	else:
		action_buttons.hide()
		_update_card_display()
		_enemy_take_turn(current_actor)


func _on_attack_button_pressed() -> void:
	var living_enemies: Array = _get_living_enemies()

	if living_enemies.is_empty():
		_check_battle_end()
		return

	action_buttons.hide()

	if living_enemies.size() == 1:
		_hero_attack(current_actor, living_enemies[0])
	else:
		_show_target_buttons(living_enemies)


func _show_target_buttons(targets: Array) -> void:
	_clear_target_buttons()
	target_buttons.show()

	for target in targets:
		var button: Button = Button.new()
		button.text = "%s (%d/%d HP)" % [target["name"], target["hp"], target["max_hp"]]
		button.pressed.connect(_on_target_button_pressed.bind(target))
		target_buttons.add_child(button)


func _on_target_button_pressed(target: Dictionary) -> void:
	_clear_target_buttons()
	_hero_attack(current_actor, target)


func _hero_attack(hero: Dictionary, enemy: Dictionary) -> void:
	var attack_bonus: int = int(hero.get("next_attack_bonus", 0))
	var damage: int = max(1, int(hero["attack"]) + attack_bonus - int(enemy["defense"]))
	enemy["hp"] = max(0, int(enemy["hp"]) - damage)
	hero["next_attack_bonus"] = 0

	_add_log("%s attacks %s for %d damage." % [hero["name"], enemy["name"], damage])

	if int(enemy["hp"]) <= 0:
		enemy["defeated"] = true
		_add_log("%s is defeated." % enemy["name"])

	_finish_action()


func _on_defend_button_pressed() -> void:
	current_actor["defending"] = true
	_add_log("%s defends." % current_actor["name"])
	action_buttons.hide()
	_finish_action()


func _on_special_guidance_button_pressed() -> void:
	action_buttons.hide()
	_clear_target_buttons()
	_attempt_special_guidance(false)


func _attempt_special_guidance(is_reassure: bool) -> void:
	var trust_chance: int = _get_trust_chance(current_actor)
	var trust_roll: int = randi_range(1, 100)
	var reroll_text: String = ""

	if is_reassure:
		reroll_text = " after reassurance"

	_add_log("%s rolls Trust%s: %d vs %d%%." % [
		current_actor["name"],
		reroll_text,
		trust_roll,
		trust_chance
	])

	if trust_roll <= trust_chance:
		_hide_guidance_failure_options()
		_resolve_special_guidance(current_actor)
		_finish_action()
	else:
		if not is_reassure:
			_feed_on_doubt()
		_show_guidance_failure_options()


func _feed_on_doubt() -> void:
	if not _is_doubt_eater_battle():
		return

	var boss_index: int = _get_doubt_eater_index()

	if boss_index == -1:
		return

	var boss: Dictionary = enemies[boss_index]
	var old_hp: int = int(boss["hp"])
	boss["hp"] = min(int(boss["max_hp"]), old_hp + 2)
	enemies[boss_index] = boss

	if int(boss["hp"]) > old_hp:
		_add_log("The Doubt-Eater feeds on the moment of hesitation and restores 2 HP.")
		_update_display()


func _get_trust_chance(hero: Dictionary) -> int:
	return int(clamp(int(hero.get("trust", 0)), 5, 95))


func _show_guidance_failure_options() -> void:
	guidance_failure_pending = true
	action_buttons.hide()
	target_buttons.hide()
	guidance_failure_options.show()
	_add_log("%s hesitates. Choose how to respond." % current_actor["name"])
	_update_card_display()


func _hide_guidance_failure_options() -> void:
	guidance_failure_pending = false
	guidance_failure_options.hide()
	_update_card_display()


func _on_accept_result_button_pressed() -> void:
	_hide_guidance_failure_options()
	_resolve_instinct_action(current_actor)
	_finish_action()


func _on_reassure_button_pressed() -> void:
	if current_starlight < 2:
		_add_log("Not enough Starlight to reassure.")
		return

	current_starlight -= 2
	_add_log("You spend 2 Starlight to reassure %s." % current_actor["name"])
	_update_card_display()
	_attempt_special_guidance(true)


func _on_force_action_button_pressed() -> void:
	_hide_guidance_failure_options()
	current_actor["trust"] = max(0, int(current_actor.get("trust", 0)) - 15)
	_add_log("You force %s to act. Trust decreases by 15." % current_actor["name"])
	_resolve_special_guidance(current_actor)
	_finish_action()


func _resolve_special_guidance(hero: Dictionary) -> void:
	var hero_id: String = str(hero.get("id", ""))

	if hero_id == "guardian":
		hero["shield_amount"] = int(hero.get("shield_amount", 0)) + 4

		for ally in _get_living_heroes():
			if ally != hero:
				ally["shield_amount"] = int(ally.get("shield_amount", 0)) + 2

		_add_log("Impossible Stand: Guardian shields the party.")
	elif hero_id == "striker":
		var target: Dictionary = _get_lowest_hp_living_enemy()

		if not target.is_empty():
			var damage: int = max(1, int(hero["attack"]) + 3 - int(target["defense"]))
			_deal_damage_to_enemy("Perfect Opening: Striker", target, damage)
	elif hero_id == "mage":
		var living_enemies: Array = _get_living_enemies()

		for enemy in living_enemies:
			_deal_damage_to_enemy("Starfire Vision: Mage", enemy, 3)

		if living_enemies.is_empty():
			_add_log("Starfire Vision has no targets.")
	elif hero_id == "healer":
		for ally in _get_living_heroes():
			_heal_hero(ally, 2, "Rewriting Mercy")
	else:
		_add_log("%s has no Special Guidance effect yet." % hero["name"])


func _resolve_instinct_action(hero: Dictionary) -> void:
	var hero_id: String = str(hero.get("id", ""))

	if hero_id == "guardian":
		var ally: Dictionary = _get_most_wounded_living_hero()

		if not ally.is_empty():
			ally["shield_amount"] = int(ally.get("shield_amount", 0)) + 3
			_add_log("Guardian follows instinct and protects %s with a 3 point shield." % ally["name"])
	elif hero_id == "striker":
		var target: Dictionary = _get_lowest_hp_living_enemy()

		if not target.is_empty():
			var damage: int = max(1, int(hero["attack"]) - int(target["defense"]))
			_deal_damage_to_enemy("Striker follows instinct and attacks", target, damage)
	elif hero_id == "mage":
		var target: Dictionary = _get_highest_attack_living_enemy()

		if not target.is_empty():
			var damage: int = max(1, int(hero["magic"]) - int(target["defense"]))
			_deal_damage_to_enemy("Mage follows instinct and casts at", target, damage)
	elif hero_id == "healer":
		var ally: Dictionary = _get_lowest_hp_living_hero()

		if not ally.is_empty():
			_heal_hero(ally, 3, "Healer follows instinct")
	else:
		_add_log("%s has no Instinct action yet." % hero["name"])


func _deal_damage_to_enemy(source_text: String, enemy: Dictionary, damage: int) -> void:
	enemy["hp"] = max(0, int(enemy["hp"]) - damage)
	_add_log("%s hits %s for %d damage." % [source_text, enemy["name"], damage])

	if int(enemy["hp"]) <= 0:
		enemy["defeated"] = true
		_add_log("%s is defeated." % enemy["name"])


func _heal_hero(hero: Dictionary, amount: int, source_text: String) -> void:
	var old_hp: int = int(hero["hp"])
	hero["hp"] = min(int(hero["max_hp"]), old_hp + amount)
	var healed_amount: int = int(hero["hp"]) - old_hp
	_add_log("%s heals %s for %d HP." % [source_text, hero["name"], healed_amount])


func _enemy_take_turn(enemy: Dictionary) -> void:
	if _is_doubt_eater_battle() and str(enemy.get("id", "")).begins_with("doubt_eater"):
		_doubt_eater_take_turn(enemy)
		return

	var target: Dictionary = _get_lowest_hp_living_hero()

	if target.is_empty():
		_check_battle_end()
		return

	var damage: int = max(1, int(enemy["attack"]) - int(target["defense"]))

	if bool(target.get("defending", false)):
		damage = max(1, int(ceil(float(damage) * 0.5)))
		target["defending"] = false

	var shield_amount: int = int(target.get("shield_amount", 0))

	if shield_amount > 0:
		var blocked_damage: int = min(damage, shield_amount)
		damage = max(0, damage - blocked_damage)
		target["shield_amount"] = max(0, shield_amount - blocked_damage)
		_add_log("%s's shield blocks %d damage." % [target["name"], blocked_damage])

	target["hp"] = max(0, int(target["hp"]) - damage)
	_add_log("%s attacks %s for %d damage." % [enemy["name"], target["name"], damage])

	if int(target["hp"]) <= 0:
		target["defeated"] = true
		_add_log("%s is defeated." % target["name"])

	_finish_action()


func _doubt_eater_take_turn(enemy: Dictionary) -> void:
	if not _is_alive(enemy):
		_finish_action()
		return

	var action_step: int = boss_action_index % 3
	boss_action_index += 1

	if action_step == 0:
		_add_log("Claw of Doubt.")
		_enemy_attack_target(enemy, _get_lowest_hp_living_hero())
	elif action_step == 1:
		_add_log("The Doubt-Eater reaches for the one whose faith wavers most.")
		_enemy_attack_target(enemy, _get_lowest_trust_living_hero())
	else:
		_add_log("The Doubt-Eater exhales a pulse of starless cold.")
		for hero in _get_living_heroes():
			var pulse_damage: int = _apply_damage_to_hero(hero, 2)
			_add_log("%s takes %d damage from Dark Pulse." % [hero["name"], pulse_damage])
			_log_hero_defeat_if_needed(hero)

	_finish_action()


func _enemy_attack_target(enemy: Dictionary, target: Dictionary) -> void:
	if target.is_empty():
		_check_battle_end()
		return

	var damage: int = max(1, int(enemy["attack"]) - int(target["defense"]))
	var final_damage: int = _apply_damage_to_hero(target, damage)
	_add_log("%s attacks %s for %d damage." % [enemy["name"], target["name"], final_damage])
	_log_hero_defeat_if_needed(target)


func _apply_damage_to_hero(hero: Dictionary, damage: int) -> int:
	if hero.is_empty() or not _is_alive(hero):
		return 0

	if bool(hero.get("defending", false)):
		damage = max(1, int(ceil(float(damage) * 0.5)))
		hero["defending"] = false

	var shield_amount: int = int(hero.get("shield_amount", 0))

	if shield_amount > 0:
		var blocked_damage: int = min(damage, shield_amount)
		damage = max(0, damage - blocked_damage)
		hero["shield_amount"] = max(0, shield_amount - blocked_damage)
		_add_log("%s's shield blocks %d damage." % [hero["name"], blocked_damage])

	hero["hp"] = max(0, int(hero["hp"]) - damage)
	return damage


func _log_hero_defeat_if_needed(hero: Dictionary) -> void:
	if int(hero.get("hp", 0)) <= 0 and not bool(hero.get("defeated", false)):
		hero["defeated"] = true
		_add_log("%s is defeated." % hero["name"])


func _finish_action() -> void:
	_rebuild_turn_order()

	if _check_battle_end():
		_update_display()
		return

	_advance_turn()


func _advance_turn() -> void:
	if turn_order.is_empty():
		return

	var next_index: int = 0

	if not current_actor.is_empty():
		var actor_index: int = turn_order.find(current_actor)
		if actor_index != -1:
			next_index = actor_index + 1
		else:
			next_index = current_turn_index

	if next_index >= turn_order.size():
		_start_new_round()
		next_index = 0

	current_turn_index = next_index % turn_order.size()
	_start_current_turn()


func _start_new_round() -> void:
	current_starlight = min(max_starlight, current_starlight + 3)
	_draw_cards(1)
	_add_log("A new round begins. You gain 3 Starlight and draw 1 card.")
	_update_card_display()


func _draw_until_hand_size(target_hand_size: int) -> void:
	while hand.size() < target_hand_size:
		if not _draw_one_card():
			return


func _draw_cards(card_count: int) -> void:
	for card_number in range(card_count):
		if not _draw_one_card():
			return


func _draw_one_card() -> bool:
	if battle_deck.is_empty():
		_shuffle_discard_into_deck()

	if battle_deck.is_empty():
		return false

	var drawn_card: Dictionary = battle_deck.pop_back()
	hand.append(drawn_card)
	return true


func _shuffle_discard_into_deck() -> void:
	if discard_pile.is_empty():
		return

	for card in discard_pile:
		battle_deck.append(card)

	discard_pile.clear()
	battle_deck.shuffle()
	_add_log("The discard pile is shuffled back into the deck.")


func _update_card_display() -> void:
	_clear_children(card_hand)
	starlight_label.text = "Starlight: %d / %d" % [current_starlight, max_starlight]

	for card_index in range(hand.size()):
		var card: Dictionary = hand[card_index]
		var button: Button = Button.new()
		button.custom_minimum_size = Vector2(170, 110)
		button.text = "%s\nCost: %d\n%s" % [
			card["name"],
			card["cost"],
			card["description"]
		]
		button.disabled = not _can_play_card(card)
		button.pressed.connect(_on_card_button_pressed.bind(card_index))
		card_hand.add_child(button)


func _can_play_card(card: Dictionary) -> bool:
	if battle_over:
		return false

	if guidance_failure_pending:
		return false

	if not _is_hero_turn():
		return false

	if current_starlight < int(card["cost"]):
		return false

	if _card_needs_hero_target(card) and _get_living_heroes().is_empty():
		return false

	return true


func _is_hero_turn() -> bool:
	return not current_actor.is_empty() and current_actor.get("team", "") == "hero"


func _on_card_button_pressed(card_index: int) -> void:
	if card_index < 0 or card_index >= hand.size():
		return

	var card: Dictionary = hand[card_index]

	if not _can_play_card(card):
		_add_log("Not enough Starlight or no valid target for %s." % card["name"])
		return

	_clear_target_buttons()

	if _card_needs_hero_target(card):
		pending_card_index = card_index
		_show_hero_card_targets()
	else:
		_play_card(card_index, {})


func _card_needs_hero_target(card: Dictionary) -> bool:
	var effect_id: String = str(card.get("effect_id", ""))
	return effect_id == "heal_small" or effect_id == "gain_block" or effect_id == "next_attack_bonus"


func _show_hero_card_targets() -> void:
	_clear_target_buttons()
	target_buttons.show()

	for hero in _get_living_heroes():
		var button: Button = Button.new()
		button.text = "%s (%d/%d HP)" % [hero["name"], hero["hp"], hero["max_hp"]]
		button.pressed.connect(_on_card_target_pressed.bind(hero))
		target_buttons.add_child(button)


func _on_card_target_pressed(target: Dictionary) -> void:
	var card_index: int = pending_card_index
	pending_card_index = -1
	_clear_target_buttons()
	_play_card(card_index, target)


func _play_card(card_index: int, target: Dictionary) -> void:
	if card_index < 0 or card_index >= hand.size():
		return

	var card: Dictionary = hand[card_index]

	if not _can_play_card(card):
		return

	current_starlight -= int(card["cost"])
	_apply_card_effect(card, target)
	discard_pile.append(card)
	hand.remove_at(card_index)
	_update_display()
	_update_card_display()


func _apply_card_effect(card: Dictionary, target: Dictionary) -> void:
	var effect_id: String = str(card.get("effect_id", ""))

	if effect_id == "heal_small":
		var old_hp: int = int(target["hp"])
		target["hp"] = min(int(target["max_hp"]), old_hp + 3)
		var healed_amount: int = int(target["hp"]) - old_hp
		_add_log("%s heals %s for %d HP." % [card["name"], target["name"], healed_amount])
	elif effect_id == "gain_block":
		target["shield_amount"] = int(target.get("shield_amount", 0)) + 2
		_add_log("%s gives %s a 2 point shield." % [card["name"], target["name"]])
	elif effect_id == "next_attack_bonus":
		target["next_attack_bonus"] = int(target.get("next_attack_bonus", 0)) + 2
		_add_log("%s gives %s +2 damage on their next Attack." % [card["name"], target["name"]])
	elif effect_id == "peek_intent":
		_add_log("Clear Sign will affect Trust checks later.")
	elif effect_id == "party_focus":
		_add_log("Thread Unbroken will prevent defeat later.")
	else:
		_add_log("%s has no effect yet." % card["name"])


func _check_battle_end() -> bool:
	if _get_living_enemies().is_empty():
		battle_over = true
		_save_party_to_game_state()
		action_buttons.hide()
		target_buttons.hide()
		guidance_failure_pending = false
		guidance_failure_options.hide()
		outcome_button.text = "Continue"
		outcome_buttons.show()
		current_turn_label.text = "Victory!"
		_add_log("Victory!")
		_update_card_display()
		return true

	if _get_living_heroes().is_empty():
		battle_over = true
		_save_party_to_game_state()
		action_buttons.hide()
		target_buttons.hide()
		guidance_failure_pending = false
		guidance_failure_options.hide()
		outcome_button.text = "Return to Journey Map"
		outcome_buttons.show()
		current_turn_label.text = "Defeat..."
		_add_log("Defeat...")
		_update_card_display()
		return true

	return false


func _save_party_to_game_state() -> void:
	if battle_result_saved:
		return

	for hero in heroes:
		var saved_hero: Dictionary = hero.duplicate(true)
		GameState.update_party_member(saved_hero)

	GameState.reset_battle_temp_states()
	battle_result_saved = true
	_add_log("Party state saved to GameState.")


func _on_outcome_button_pressed() -> void:
	if _get_living_enemies().is_empty():
		if battle_node_advanced:
			return

		battle_node_advanced = true
		GameState.advance_to_next_node()
		navigation_requested.emit("journey_map")
	else:
		navigation_requested.emit("journey_map")


func _get_living_heroes() -> Array:
	var living: Array = []

	for hero in heroes:
		if _is_alive(hero):
			living.append(hero)

	return living


func _get_living_enemies() -> Array:
	var living: Array = []

	for enemy in enemies:
		if _is_alive(enemy):
			living.append(enemy)

	return living


func _get_lowest_hp_living_hero() -> Dictionary:
	var living_heroes: Array = _get_living_heroes()

	if living_heroes.is_empty():
		return {}

	var lowest_hp_hero: Dictionary = living_heroes[0]

	for hero in living_heroes:
		if int(hero["hp"]) < int(lowest_hp_hero["hp"]):
			lowest_hp_hero = hero

	return lowest_hp_hero


func _get_lowest_trust_living_hero() -> Dictionary:
	var living_heroes: Array = _get_living_heroes()

	if living_heroes.is_empty():
		return {}

	var lowest_trust_hero: Dictionary = living_heroes[0]

	for hero in living_heroes:
		if int(hero.get("trust", 0)) < int(lowest_trust_hero.get("trust", 0)):
			lowest_trust_hero = hero

	return lowest_trust_hero


func _get_most_wounded_living_hero() -> Dictionary:
	var living_heroes: Array = _get_living_heroes()

	if living_heroes.is_empty():
		return {}

	var most_wounded_hero: Dictionary = living_heroes[0]

	for hero in living_heroes:
		var missing_hp: int = int(hero["max_hp"]) - int(hero["hp"])
		var most_missing_hp: int = int(most_wounded_hero["max_hp"]) - int(most_wounded_hero["hp"])

		if missing_hp > most_missing_hp:
			most_wounded_hero = hero

	return most_wounded_hero


func _get_lowest_hp_living_enemy() -> Dictionary:
	var living_enemies: Array = _get_living_enemies()

	if living_enemies.is_empty():
		return {}

	var lowest_hp_enemy: Dictionary = living_enemies[0]

	for enemy in living_enemies:
		if int(enemy["hp"]) < int(lowest_hp_enemy["hp"]):
			lowest_hp_enemy = enemy

	return lowest_hp_enemy


func _get_highest_attack_living_enemy() -> Dictionary:
	var living_enemies: Array = _get_living_enemies()

	if living_enemies.is_empty():
		return {}

	var highest_attack_enemy: Dictionary = living_enemies[0]

	for enemy in living_enemies:
		if int(enemy["attack"]) > int(highest_attack_enemy["attack"]):
			highest_attack_enemy = enemy

	return highest_attack_enemy


func _get_doubt_eater_index() -> int:
	for enemy_index in range(enemies.size()):
		var enemy: Dictionary = enemies[enemy_index]

		if str(enemy.get("id", "")).begins_with("doubt_eater") and _is_alive(enemy):
			return enemy_index

	return -1


func _is_alive(unit: Dictionary) -> bool:
	return int(unit.get("hp", 0)) > 0 and not bool(unit.get("defeated", false))


func _update_display() -> void:
	_clear_children(party_list)
	_clear_children(enemy_list)

	for hero in heroes:
		var label: Label = Label.new()
		var status: String = ""

		if not _is_alive(hero):
			status = " - defeated"
		elif bool(hero.get("defending", false)):
			status = " - defending"

		var card_state: String = ""
		var shield_amount: int = int(hero.get("shield_amount", 0))
		var next_attack_bonus: int = int(hero.get("next_attack_bonus", 0))

		if shield_amount > 0:
			card_state += " | Shield %d" % shield_amount

		if next_attack_bonus > 0:
			card_state += " | Next Attack +%d" % next_attack_bonus

		label.text = "%s | HP %d/%d | Trust %d | %s%s%s" % [
			hero["name"],
			hero["hp"],
			hero["max_hp"],
			hero["trust"],
			hero["role"],
			status,
			card_state
		]
		party_list.add_child(label)

	for enemy in enemies:
		var label: Label = Label.new()
		var status: String = ""

		if not _is_alive(enemy):
			status = " - defeated"

		label.text = "%s | HP %d/%d | Intent: %s%s" % [
			enemy["name"],
			enemy["hp"],
			enemy["max_hp"],
			enemy["intent"],
			status
		]
		enemy_list.add_child(label)


func _add_log(message: String) -> void:
	if battle_log.text.is_empty():
		battle_log.text = message
	else:
		battle_log.text += "\n" + message

	# Keep new entries visible without letting the log resize the battle UI.
	call_deferred("_scroll_battle_log_to_bottom")


func _scroll_battle_log_to_bottom() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var scroll_bar: VScrollBar = battle_log_scroll.get_v_scroll_bar()
	battle_log_scroll.scroll_vertical = int(scroll_bar.max_value)


func _clear_target_buttons() -> void:
	_clear_children(target_buttons)
	target_buttons.hide()


func _clear_children(container: Node) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()
