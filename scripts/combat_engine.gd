extends Node

const IDLE_SHEET: Texture2D = preload("res://assets/characters/idle_sheet.png")
const HERO_SHEET: CharacterSheet = preload("res://data/characters/hero.tres")
const ENEMY_SHEETS: Dictionary = {
	"goblin": preload("res://data/characters/goblin.tres"),
	"wolf": preload("res://data/characters/wolf.tres"),
	"slime": preload("res://data/characters/slime.tres"),
	"assassin": preload("res://data/characters/assassin.tres"),
	"bruiser": preload("res://data/characters/bruiser.tres"),
	"hero": preload("res://data/characters/hero.tres"),
	"vanguard": preload("res://data/characters/vanguard.tres"),
	"mage": preload("res://data/characters/mage.tres"),
	"scout": preload("res://data/characters/scout.tres"),
}
const LOG_LINE_LIMIT := 8
const MAX_SIDE_SIZE := 4
const WARD_ATTACKER_MOMENTUM_DRAIN := 2
const SHIELD_REGEN_AFTER_HIT := 1
const ALLY_TINTS: Array[Color] = [
	Color.WHITE,
	Color(0.82, 0.92, 1.0),
	Color(0.86, 1.0, 0.86),
	Color(1.0, 0.94, 0.78),
]
const ENEMY_TINTS: Array[Color] = [
	Color(1.0, 0.72, 0.68),
	Color(1.0, 0.8, 0.62),
	Color(0.92, 0.7, 0.78),
	Color(0.86, 0.74, 0.7),
]

var allies: Array = []
var enemies: Array = []
var _player_fallback: Dictionary = {}
var _enemy_fallback: Dictionary = {}
var player: Dictionary:
	get:
		if not allies.is_empty():
			return allies[0]
		return _player_fallback
	set(value):
		_player_fallback = value
		_assign_slot(allies, 0, value, "player")
var enemy: Dictionary:
	get:
		if not enemies.is_empty():
			return enemies[0]
		return _enemy_fallback
	set(value):
		_enemy_fallback = value
		_assign_slot(enemies, 0, value, "enemy")

var hit_feedback_layer: Control
var log_lines: Array[String] = []
var hit_feedback_events: Array[Dictionary] = []
var player_turn := false
var battle_over := false
var combat_log_enabled := true
var hit_feedback_enabled := true
var selected_enemy_slot := 0
var selected_ally_slot := 0
var active_side := "player"
var active_slot := 0
var advancing_turns := false
var targeting_ally := false
var command_group := ""


func _ready() -> void:
	_load_combatants()
	_ensure_valid_targets()
	if GameState.combat_test_mode:
		_add_log("Quick Test: " + _side_names(allies) + " vs " + _side_names(enemies) + ".")
	elif enemies.size() == 1:
		_add_log(enemies[0]["name"] + " appeared from the trees!")
	else:
		_add_log(_side_names(enemies) + " appeared from the trees!")
	_refresh_presentation()
	_advance_until_player_turn()


func _refresh_presentation() -> void:
	pass


func _refresh_commands() -> void:
	pass


func _set_turn_text(_text: String) -> void:
	pass


func _set_preview_text(_text: String) -> void:
	pass


func command_group_for(ability: AbilityDefinition) -> String:
	if ability == null:
		return "skills"
	if ability.shield_amount > 0 or ability.grit_amount > 0 or ability.ward_amount > 0 or ability.cover_amount > 0:
		return "defend"
	if ability.delivery == AbilityDefinition.Delivery.DELAYED:
		return "skills"
	if ability.damage > 0:
		return "attack"
	return "skills"


func abilities_in_command_group(actor: Dictionary, group: String) -> Array[AbilityDefinition]:
	var matched: Array[AbilityDefinition] = []
	for ability in actor.get("abilities", []):
		if command_group_for(ability) == group:
			matched.append(ability)
	return matched


func debug_stat_line(combatant: Dictionary) -> String:
	_normalize_combatant_grit(combatant)
	var grit_text := "Gr%d" % _base_grit(combatant)
	if _round_grit_bonus(combatant) > 0:
		grit_text += "+%d" % _round_grit_bonus(combatant)
	return "Mom%d Sk%d %s Mot%d" % [
		int(combatant.get("momentum", 0)),
		int(combatant.get("skill", 0)),
		grit_text,
		int(combatant.get("motive", 1)),
	]


func turn_order_snapshot() -> Array[Dictionary]:
	var living: Array[Dictionary] = []
	for combatant in allies + enemies:
		if _is_living(combatant):
			living.append(combatant)
	living.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return _is_better_actor(a, b)
	)
	return living


func _load_combatants() -> void:
	allies.clear()
	enemies.clear()
	if GameState.has_combat_test_setup():
		var player_setups: Array = GameState.combat_test_player_setups
		var enemy_setups: Array = GameState.combat_test_enemy_setups
		if player_setups.is_empty() and not GameState.combat_test_player_setup.is_empty():
			player_setups = [GameState.combat_test_player_setup]
		if enemy_setups.is_empty() and not GameState.combat_test_enemy_setup.is_empty():
			enemy_setups = [GameState.combat_test_enemy_setup]
		for index in range(mini(player_setups.size(), MAX_SIDE_SIZE)):
			allies.append(_stamp_combatant(
				_combatant_from_setup(player_setups[index], HERO_SHEET),
				"player",
				index
			))
		for index in range(mini(enemy_setups.size(), MAX_SIDE_SIZE)):
			enemies.append(_stamp_combatant(
				_combatant_from_setup(enemy_setups[index], ENEMY_SHEETS["goblin"]),
				"enemy",
				index
			))
	else:
		var party := GameState.get_party_runtime_combatants()
		for index in range(mini(party.size(), MAX_SIDE_SIZE)):
			allies.append(_stamp_combatant(party[index], "player", index))
		var enemy_names: Array = GameState.current_enemy_names
		if enemy_names.is_empty():
			enemy_names = [GameState.current_enemy_name]
		for index in range(mini(enemy_names.size(), MAX_SIDE_SIZE)):
			var enemy_key := str(enemy_names[index]).to_lower()
			var enemy_sheet: CharacterSheet = ENEMY_SHEETS.get(enemy_key, ENEMY_SHEETS["goblin"])
			enemies.append(_stamp_combatant(enemy_sheet.create_runtime_combatant(), "enemy", index))
	if allies.is_empty():
		allies.append(_stamp_combatant(HERO_SHEET.create_runtime_combatant(), "player", 0))
	if enemies.is_empty():
		enemies.append(_stamp_combatant(ENEMY_SHEETS["goblin"].create_runtime_combatant(), "enemy", 0))
	_disambiguate_names(allies)
	_disambiguate_names(enemies)
	_player_fallback = allies[0]
	_enemy_fallback = enemies[0]
	selected_enemy_slot = 0
	selected_ally_slot = 0
	active_side = "player"
	active_slot = 0


func _combatant_from_setup(setup: Dictionary, fallback_sheet: CharacterSheet) -> Dictionary:
	var sheet: CharacterSheet = fallback_sheet
	var sheet_path := str(setup.get("sheet_path", ""))
	if not sheet_path.is_empty() and ResourceLoader.exists(sheet_path):
		var loaded: Resource = load(sheet_path)
		if loaded is CharacterSheet:
			sheet = loaded
	var combatant := sheet.create_runtime_combatant()
	combatant = GameState.apply_combatant_setup(combatant, setup)
	_normalize_combatant_motive(combatant)
	return combatant


func _stamp_combatant(combatant: Dictionary, side_name: String, slot: int) -> Dictionary:
	combatant["side"] = side_name
	combatant["slot"] = slot
	_normalize_combatant_motive(combatant)
	_normalize_combatant_ward(combatant)
	_normalize_combatant_grit(combatant)
	_normalize_combatant_cover(combatant)
	if not combatant.has("pending_spells"):
		combatant["pending_spells"] = []
	if not combatant.has("abilities"):
		combatant["abilities"] = []
	return combatant


func _assign_slot(side_list: Array, slot: int, combatant: Dictionary, side_name: String) -> void:
	if combatant.is_empty():
		return
	_stamp_combatant(combatant, side_name, slot)
	while side_list.size() <= slot:
		side_list.append({})
	side_list[slot] = combatant


func _disambiguate_names(side_list: Array) -> void:
	var seen: Dictionary = {}
	for combatant in side_list:
		var base_name := str(combatant.get("name", "Fighter"))
		var count := int(seen.get(base_name, 0)) + 1
		seen[base_name] = count
		if count > 1:
			combatant["name"] = "%s %d" % [base_name, count]


func _side_names(side_list: Array) -> String:
	var names: PackedStringArray = []
	for combatant in side_list:
		names.append(str(combatant.get("name", "Fighter")))
	return ", ".join(names)


func select_enemy_target(slot: int) -> bool:
	if slot < 0 or slot >= enemies.size():
		return false
	if not _is_living(enemies[slot]):
		return false
	selected_enemy_slot = slot
	targeting_ally = false
	_refresh_presentation()
	return true


func select_ally_target(slot: int) -> bool:
	if slot < 0 or slot >= allies.size():
		return false
	if not _is_living(allies[slot]):
		return false
	selected_ally_slot = slot
	targeting_ally = true
	_refresh_presentation()
	return true


func cycle_enemy_target(direction: int = 1) -> void:
	selected_enemy_slot = _next_living_slot(enemies, selected_enemy_slot, direction)
	targeting_ally = false
	_refresh_presentation()


func cycle_ally_target(direction: int = 1) -> void:
	selected_ally_slot = _next_living_slot(allies, selected_ally_slot, direction)
	targeting_ally = true
	_refresh_presentation()


func _next_living_slot(side_list: Array, current_slot: int, direction: int) -> int:
	if side_list.is_empty():
		return 0
	var step := 1 if direction >= 0 else -1
	var slot := current_slot
	for _i in range(side_list.size()):
		slot = (slot + step + side_list.size()) % side_list.size()
		if _is_living(side_list[slot]):
			return slot
	return current_slot


func _ensure_valid_targets() -> void:
	if selected_enemy_slot < 0 or selected_enemy_slot >= enemies.size() \
			or not _is_living(enemies[selected_enemy_slot]):
		selected_enemy_slot = _first_living_slot(enemies)
	if selected_ally_slot < 0 or selected_ally_slot >= allies.size() \
			or not _is_living(allies[selected_ally_slot]):
		selected_ally_slot = active_slot if active_side == "player" and active_slot < allies.size() \
			and _is_living(allies[active_slot]) else _first_living_slot(allies)


func _first_living_slot(side_list: Array) -> int:
	for index in range(side_list.size()):
		if _is_living(side_list[index]):
			return index
	return 0


func _is_living(combatant: Dictionary) -> bool:
	return not combatant.is_empty() and int(combatant.get("health", 0)) > 0


func _living_count(side_list: Array) -> int:
	var count := 0
	for combatant in side_list:
		if _is_living(combatant):
			count += 1
	return count


func _active_combatant() -> Dictionary:
	if active_side == "enemy":
		if active_slot >= 0 and active_slot < enemies.size():
			return enemies[active_slot]
		return enemy
	if active_slot >= 0 and active_slot < allies.size():
		return allies[active_slot]
	return player


func _selected_enemy() -> Dictionary:
	_ensure_valid_targets()
	if selected_enemy_slot >= 0 and selected_enemy_slot < enemies.size():
		return enemies[selected_enemy_slot]
	return enemy


func _selected_ally() -> Dictionary:
	_ensure_valid_targets()
	if selected_ally_slot >= 0 and selected_ally_slot < allies.size():
		return allies[selected_ally_slot]
	return player


func _select_pass() -> void:
	if not player_turn or battle_over:
		return
	player_turn = false
	_apply_pass(_active_combatant())
	_finish_action()
	if not _check_battle_end():
		_advance_until_player_turn()


func _select_ability(ability: AbilityDefinition) -> void:
	if not player_turn or battle_over:
		return
	if _ward_already_active_for(ability):
		_set_preview_text("Already warded")
		return
	if _cover_needs_ally_for(ability):
		_set_preview_text("Pick another ally")
		return
	player_turn = false
	var actor := _active_combatant()
	var target := _target_for_ability(actor, ability)
	var target_is_enemy_side := str(target.get("side", "")) == "enemy"
	if ability.delivery == AbilityDefinition.Delivery.DELAYED:
		_cast_spell(actor, target_is_enemy_side, ability, int(target.get("slot", 0)))
	else:
		_execute_ability(actor, target, ability)
	_finish_action()
	if not _check_battle_end():
		_advance_until_player_turn()


func _target_for_ability(user: Dictionary, ability: AbilityDefinition) -> Dictionary:
	_ensure_valid_targets()
	if ability.category == AbilityDefinition.Category.OFFENSIVE:
		if str(user.get("side", "player")) == "player":
			return _selected_enemy()
		return _choose_enemy_ai_target()
	if str(user.get("side", "player")) == "player":
		return _selected_ally()
	return _choose_enemy_support_target(user, ability)


func _choose_enemy_ai_target() -> Dictionary:
	var best: Dictionary = {}
	for combatant in allies:
		if not _is_living(combatant):
			continue
		if best.is_empty() \
				or int(combatant["health"]) < int(best["health"]) \
				or (int(combatant["health"]) == int(best["health"]) and int(combatant["slot"]) < int(best["slot"])):
			best = combatant
	return best if not best.is_empty() else player


func _advance_until_player_turn() -> void:
	if advancing_turns:
		return
	advancing_turns = true
	while not battle_over:
		if _check_battle_end():
			advancing_turns = false
			return
		_ensure_valid_targets()
		var actor := select_next_actor(allies, enemies)
		if actor.is_empty():
			advancing_turns = false
			return
		active_side = str(actor.get("side", "player"))
		active_slot = int(actor.get("slot", 0))
		player_turn = active_side == "player"
		_expire_covers_for_actor(actor)
		_expire_stale_covers()
		if player_turn:
			if _resolve_pending_spell(actor):
				_finish_action()
				if _check_battle_end():
					advancing_turns = false
					return
				continue
			selected_ally_slot = active_slot
			command_group = ""
			targeting_ally = false
			_set_turn_text(str(actor["name"]) + "'s turn" if allies.size() > 1 else "Your turn")
			_refresh_commands()
			_refresh_presentation()
			advancing_turns = false
			return

		_set_turn_text(str(actor["name"]) + " is acting...")
		_refresh_commands()
		_refresh_presentation()
		if is_inside_tree():
			await get_tree().create_timer(0.45).timeout
		if _resolve_pending_spell(actor):
			_finish_action()
			if _check_battle_end():
				advancing_turns = false
				return
			continue
		var ability: AbilityDefinition = _choose_enemy_ability(actor)
		if ability == null:
			_apply_pass(actor)
			_finish_action()
			continue
		var target := _target_for_ability(actor, ability)
		var target_is_enemy_side := str(target.get("side", "")) == "enemy"
		if ability.delivery == AbilityDefinition.Delivery.DELAYED:
			_cast_spell(actor, target_is_enemy_side, ability, int(target.get("slot", 0)))
			_finish_action()
			continue
		_execute_ability(actor, target, ability)
		_finish_action()
	advancing_turns = false


func select_next_actor(sim_allies: Array, sim_enemies: Array) -> Dictionary:
	var best: Dictionary = {}
	for combatant in sim_allies:
		if _is_living(combatant) and _is_better_actor(combatant, best):
			best = combatant
	for combatant in sim_enemies:
		if _is_living(combatant) and _is_better_actor(combatant, best):
			best = combatant
	return best


func _is_better_actor(candidate: Dictionary, current: Dictionary) -> bool:
	if current.is_empty():
		return true
	var candidate_momentum := int(candidate.get("momentum", 0))
	var current_momentum := int(current.get("momentum", 0))
	if candidate_momentum != current_momentum:
		return candidate_momentum > current_momentum
	var candidate_side := str(candidate.get("side", ""))
	var current_side := str(current.get("side", ""))
	if candidate_side != current_side:
		return candidate_side == "player"
	return int(candidate.get("slot", 0)) < int(current.get("slot", 0))


func _choose_enemy_ability(actor: Dictionary) -> AbilityDefinition:
	var options := enemy_ability_options(actor)
	if options.is_empty():
		return null
	return options.pick_random()


func pass_momentum_after(actor: Dictionary, sim_allies: Array, sim_enemies: Array) -> int:
	var current := int(actor.get("momentum", 0))
	var next_highest := _highest_other_living_momentum(actor, sim_allies, sim_enemies)
	if next_highest == -9999:
		return current
	return mini(current, next_highest - 1)


func _highest_other_living_momentum(actor: Dictionary, sim_allies: Array, sim_enemies: Array) -> int:
	var best := -9999
	for combatant in sim_allies:
		if not _is_living(combatant) or _is_same_fighter(combatant, actor):
			continue
		best = maxi(best, int(combatant.get("momentum", 0)))
	for combatant in sim_enemies:
		if not _is_living(combatant) or _is_same_fighter(combatant, actor):
			continue
		best = maxi(best, int(combatant.get("momentum", 0)))
	return best


func _is_same_fighter(left: Dictionary, right: Dictionary) -> bool:
	return str(left.get("side", "")) == str(right.get("side", "")) \
		and int(left.get("slot", -1)) == int(right.get("slot", -2))


func _apply_pass(actor: Dictionary) -> void:
	var before := int(actor.get("momentum", 0))
	actor["momentum"] = pass_momentum_after(actor, allies, enemies)
	_add_log("%s passes (Mom %d -> %d)" % [
		str(actor.get("name", "Fighter")),
		before,
		int(actor["momentum"]),
	])


func _preview_pass() -> void:
	_set_preview_text(format_pass_preview(preview_player_pass()))


func preview_player_pass() -> Dictionary:
	var actor := _active_combatant() if player_turn or active_side == "player" else player
	if not _is_living(actor):
		actor = player
	var sim_allies := _clone_side(allies)
	var sim_enemies := _clone_side(enemies)
	var sim_actor := _find_clone(sim_allies, actor)
	var before := int(sim_actor.get("momentum", 0))
	sim_actor["momentum"] = pass_momentum_after(sim_actor, sim_allies, sim_enemies)
	var after := int(sim_actor["momentum"])
	var round_reset := _refresh_round_for_sides(sim_allies, sim_enemies)
	var preview := {
		"momentum_before": before,
		"momentum_after": after,
		"round_reset": round_reset,
		"next_action": _preview_next_action(sim_allies, sim_enemies, sim_actor, round_reset, false),
	}
	preview["summary"] = format_pass_preview(preview)
	return preview


func format_pass_preview(preview: Dictionary) -> String:
	return "Pass: Mom %d -> %d  ·  %s" % [
		int(preview.get("momentum_before", 0)),
		int(preview.get("momentum_after", 0)),
		str(preview.get("next_action", "")),
	]


func enemy_ability_options(actor: Dictionary) -> Array[AbilityDefinition]:
	var save_ability := _enemy_save_ability(actor)
	if save_ability != null:
		return [save_ability]
	var options: Array[AbilityDefinition] = []
	for ability in actor["abilities"]:
		if ability.category == AbilityDefinition.Category.OFFENSIVE:
			options.append(ability)
	if int(actor["health"]) < 45:
		for ability in actor["abilities"]:
			if ability.category == AbilityDefinition.Category.DEFENSIVE:
				if not _enemy_can_use_support_ability(actor, ability):
					continue
				options.append(ability)
	if options.is_empty():
		for ability in actor["abilities"]:
			if not _enemy_can_use_support_ability(actor, ability):
				continue
			options.append(ability)
	else:
		var filtered: Array[AbilityDefinition] = []
		for ability in options:
			if not _enemy_can_use_support_ability(actor, ability):
				continue
			filtered.append(ability)
		options = filtered
	return options


func _cast_spell(
	user: Dictionary,
	target_is_enemy: bool,
	ability: AbilityDefinition,
	target_slot: int = -1
) -> void:
	var cast_momentum: int = user["momentum"]
	user["momentum"] = int(user["momentum"]) - ability.momentum_cost
	var resolved_slot := target_slot
	if resolved_slot < 0:
		resolved_slot = selected_enemy_slot if target_is_enemy else selected_ally_slot
	user["pending_spells"].append({
		"ability": ability,
		"target_is_enemy": target_is_enemy,
		"target_slot": resolved_slot,
		"momentum_at_cast": cast_momentum,
	})
	var cast_target := _resolve_spell_target({
		"target_is_enemy": target_is_enemy,
		"target_slot": resolved_slot,
	})
	_add_log(user["name"] + " begins casting " + ability.ability_name
		+ " at " + str(cast_target.get("name", "the target"))
		+ " (" + str(cast_momentum) + " Momentum).")
	_refresh_presentation()


func _resolve_pending_spell(user: Dictionary) -> bool:
	if user["pending_spells"].is_empty():
		return false
	var pending: Dictionary = user["pending_spells"].pop_front()
	var target := _resolve_spell_target(pending)
	_add_log(user["name"] + " unleashes " + pending["ability"].ability_name + "!")
	_execute_ability(
		user,
		target,
		pending["ability"],
		pending["momentum_at_cast"],
		false
	)
	return true


func _resolve_spell_target(pending: Dictionary) -> Dictionary:
	var target_is_enemy := bool(pending.get("target_is_enemy", true))
	var side_list: Array = enemies if target_is_enemy else allies
	var slot := int(pending.get("target_slot", 0))
	if slot >= 0 and slot < side_list.size() and _is_living(side_list[slot]):
		return side_list[slot]
	var fallback_slot := _first_living_slot(side_list)
	if fallback_slot >= 0 and fallback_slot < side_list.size():
		return side_list[fallback_slot]
	return enemy if target_is_enemy else player


func _execute_ability(
	user: Dictionary,
	target: Dictionary,
	ability: AbilityDefinition,
	momentum_snapshot: int = -1,
	pay_momentum: bool = true
) -> void:
	if ability.momentum_bonus > 0:
		user["momentum"] = int(user["momentum"]) + ability.momentum_bonus
		_add_log(user["name"] + " builds " + str(ability.momentum_bonus) + " Momentum.")

	if ability.damage > 0:
		var intended_target := target
		target = _redirect_cover(target)
		if not _is_same_fighter(intended_target, target):
			_add_log(str(target.get("name", "A defender")) + " covers "
				+ str(intended_target.get("name", "an ally")) + " and takes the hit.")
			_clear_cover_on(intended_target)
		for hit in range(ability.hits):
			if int(target["health"]) <= 0:
				break
			var attack_momentum := int(user["momentum"]) if momentum_snapshot < 0 else momentum_snapshot
			var overwhelming := _is_overwhelming(user, target, attack_momentum)
			if overwhelming:
				_add_log("Overwhelming! " + user["name"] + "'s hit breaks through.")
			var damage := ability.damage * (2 if overwhelming else 1)
			var wards_before := int(target["wards"])
			var health_before := int(target["health"])
			var hit_outcome := _apply_damage(target, damage, user)
			_play_hit_feedback(
				target,
				hit,
				overwhelming,
				damage,
				health_before - int(target["health"]),
				wards_before > 0
			)
			if bool(hit_outcome.get("warded", false)):
				_play_ward_drain_feedback(user)
			if int(hit_outcome.get("shield_regen", 0)) > 0:
				_play_shield_regen_feedback(target, int(hit_outcome["shield_regen"]))
			_add_log(user["name"] + " hits " + str(target.get("name", "the target"))
				+ " with " + ability.ability_name + " for " + str(damage) + " damage.")
			if pay_momentum and ability.momentum_cost_per_hit:
				user["momentum"] = int(user["momentum"]) - ability.momentum_cost

	if ability.shield_amount > 0:
		target["shield"] = int(target["shield"]) + ability.shield_amount
		if target == user or str(target.get("name", "")) == str(user.get("name", "")):
			_add_log(user["name"] + " gains " + str(ability.shield_amount) + " Shield.")
		else:
			_add_log(user["name"] + " shields " + str(target["name"]) + " for "
				+ str(ability.shield_amount) + " Shield.")
	if ability.grit_amount > 0:
		var before_bonus := _round_grit_bonus(target)
		_apply_grit_bonus(target, ability.grit_amount)
		var raised := _round_grit_bonus(target) > before_bonus
		if target == user or str(target.get("name", "")) == str(user.get("name", "")):
			if raised:
				_add_log(user["name"] + " braces with Grit +" + str(_round_grit_bonus(target)) + ".")
			else:
				_add_log(user["name"] + " braces with Grit +" + str(ability.grit_amount)
					+ " (no change).")
		elif raised:
			_add_log(user["name"] + " braces " + str(target["name"]) + " with Grit +"
				+ str(_round_grit_bonus(target)) + ".")
		else:
			_add_log(user["name"] + " braces " + str(target["name"]) + " with Grit +"
				+ str(ability.grit_amount) + " (no change).")
	var ward_blocked := false
	if ability.ward_amount > 0:
		_normalize_combatant_ward(target)
		if _has_ward(target):
			ward_blocked = true
			_add_log(str(target.get("name", "The target")) + " is already warded.")
		else:
			target["wards"] = 1
			if target == user or str(target.get("name", "")) == str(user.get("name", "")):
				_add_log(user["name"] + " prepares a Ward.")
			else:
				_add_log(user["name"] + " wards " + str(target["name"]) + ".")
	var cover_blocked := false
	if ability.cover_amount > 0:
		if _is_same_fighter(user, target) or not _is_living(target):
			cover_blocked = true
			_add_log(user["name"] + " needs another ally to Cover.")
		else:
			_apply_cover(user, target)
			_add_log(user["name"] + " covers " + str(target["name"]) + ".")

	if pay_momentum and not ability.momentum_cost_per_hit and not ward_blocked and not cover_blocked:
		user["momentum"] = int(user["momentum"]) - ability.momentum_cost
	_expire_stale_covers()
	_ensure_valid_targets()
	_refresh_presentation()


func _is_overwhelming(user: Dictionary, target: Dictionary, momentum_value: int) -> bool:
	return momentum_value + int(user["skill"]) \
		>= int(target["momentum"]) + int(target["skill"]) + effective_grit(target)


func overwhelm_threshold(attacker: Dictionary, defender: Dictionary) -> int:
	return int(defender["momentum"]) + int(defender["skill"]) + effective_grit(defender) \
		- int(attacker["skill"])


func effective_grit(combatant: Dictionary) -> int:
	_normalize_combatant_grit(combatant)
	return _base_grit(combatant) + _round_grit_bonus(combatant)


func _apply_damage(target: Dictionary, incoming_damage: int, attacker: Dictionary = {}) -> Dictionary:
	var outcome := {
		"warded": false,
		"shield_absorbed": 0,
		"shield_regen": 0,
		"hp_lost": 0,
		"attacker_drain": 0,
	}
	_normalize_combatant_ward(target)
	if _has_ward(target):
		target["wards"] = 0
		outcome["warded"] = true
		_add_log(target["name"] + "'s Ward cancels a hit.")
		if not attacker.is_empty():
			var before := int(attacker.get("momentum", 0))
			attacker["momentum"] = before - WARD_ATTACKER_MOMENTUM_DRAIN
			outcome["attacker_drain"] = WARD_ATTACKER_MOMENTUM_DRAIN
			_add_log("%s loses %d Momentum to the Ward." % [
				str(attacker.get("name", "The attacker")),
				WARD_ATTACKER_MOMENTUM_DRAIN,
			])
		return outcome

	var damage := incoming_damage
	var health_before := int(target["health"])
	if int(target["shield"]) > 0:
		var shield_before := int(target["shield"])
		var absorbed := mini(shield_before, damage)
		target["shield"] = shield_before - absorbed
		damage -= absorbed
		outcome["shield_absorbed"] = absorbed
		# Recover after each damaging hit that leaves the Shield standing.
		# Multi-hit moves apply this after every surviving hit, never above
		# the Shield value from before that hit.
		if absorbed > 0 and int(target["shield"]) > 0:
			var regenerated := mini(shield_before, int(target["shield"]) + SHIELD_REGEN_AFTER_HIT)
			outcome["shield_regen"] = regenerated - int(target["shield"])
			target["shield"] = regenerated
			if int(outcome["shield_regen"]) > 0:
				_add_log("%s's Shield recovers %d (%d left)." % [
					str(target.get("name", "The defender")),
					int(outcome["shield_regen"]),
					int(target["shield"]),
				])
	target["health"] = maxi(0, int(target["health"]) - damage)
	outcome["hp_lost"] = health_before - int(target["health"])
	return outcome


func _finish_action() -> void:
	if _refresh_round_for_sides(allies, enemies):
		_add_log("New round: Momentum restored.")
	_expire_stale_covers()
	_ensure_valid_targets()
	_refresh_presentation()


func _refresh_round_if_needed(sim_player: Dictionary, sim_enemy: Dictionary) -> bool:
	return _refresh_round_for_sides([sim_player], [sim_enemy])


func _refresh_round_for_sides(sim_allies: Array, sim_enemies: Array) -> bool:
	if _living_count(sim_allies) <= 0 or _living_count(sim_enemies) <= 0:
		return false
	if not _any_living_momentum_depleted(sim_allies, sim_enemies):
		return false

	var before: Array[int] = []
	for combatant in sim_allies:
		_normalize_combatant_motive(combatant)
		before.append(int(combatant.get("momentum", 0)))
	for combatant in sim_enemies:
		_normalize_combatant_motive(combatant)
		before.append(int(combatant.get("momentum", 0)))

	var safety := 0
	while _any_living_momentum_depleted(sim_allies, sim_enemies) and safety < 64:
		for combatant in sim_allies:
			if _is_living(combatant):
				combatant["momentum"] = int(combatant["momentum"]) + int(combatant["motive"])
		for combatant in sim_enemies:
			if _is_living(combatant):
				combatant["momentum"] = int(combatant["momentum"]) + int(combatant["motive"])
		safety += 1

	for combatant in sim_allies:
		if _is_living(combatant):
			combatant["round_grit_bonus"] = 0
	for combatant in sim_enemies:
		if _is_living(combatant):
			combatant["round_grit_bonus"] = 0

	var index := 0
	for combatant in sim_allies:
		if int(combatant.get("momentum", 0)) != before[index]:
			return true
		index += 1
	for combatant in sim_enemies:
		if int(combatant.get("momentum", 0)) != before[index]:
			return true
		index += 1
	return false


func _any_living_momentum_depleted(sim_allies: Array, sim_enemies: Array) -> bool:
	for combatant in sim_allies:
		if _is_living(combatant) and int(combatant.get("momentum", 0)) <= 0:
			return true
	for combatant in sim_enemies:
		if _is_living(combatant) and int(combatant.get("momentum", 0)) <= 0:
			return true
	return false


func _check_battle_end() -> bool:
	if battle_over:
		return true
	if _living_count(enemies) <= 0:
		battle_over = true
		player_turn = false
		_set_turn_text("Victory!")
		_add_log(_side_names(enemies) + " defeated.")
		_refresh_commands()
		_refresh_presentation()
		return true
	if _living_count(allies) <= 0:
		battle_over = true
		player_turn = false
		_set_turn_text("Defeat")
		if GameState.combat_test_mode:
			_add_log("The party is down. Rematch or edit the starting values.")
		else:
			_add_log("The party is down. Return to the forest to regroup.")
		_refresh_commands()
		_refresh_presentation()
		return true
	return false


func _return_to_forest() -> void:
	GameState.finish_battle(_living_count(enemies) <= 0)


func _rematch_same_values() -> void:
	GameState.rematch_combat_test()


func _edit_test_values() -> void:
	GameState.return_to_combat_test()


func _status_text(combatant: Dictionary) -> String:
	return debug_stat_line(combatant)


func _preview_ability(ability: AbilityDefinition) -> void:
	_set_preview_text(format_ability_preview(preview_player_ability(ability)))


func preview_player_ability(ability: AbilityDefinition) -> Dictionary:
	var actor := _active_combatant() if player_turn or active_side == "player" else player
	if not _is_living(actor):
		actor = player
	var sim_allies := _clone_side(allies)
	var sim_enemies := _clone_side(enemies)
	var sim_actor := _find_clone(sim_allies, actor)
	var preview_target := _preview_target_for(ability, sim_actor, sim_allies, sim_enemies)
	_normalize_combatant_ward(preview_target)
	var intended_target := preview_target
	# Immediate attacks redirect Cover now. Delayed spells keep the original
	# target until resolve, because Cover can expire on the coverer's next turn.
	if ability.damage > 0 and ability.delivery != AbilityDefinition.Delivery.DELAYED:
		preview_target = _redirect_cover_in_sides(preview_target, sim_allies, sim_enemies)
	var preview := {
		"ability_name": ability.ability_name,
		"damage_total": 0,
		"hp_lost": 0,
		"overwhelming_hits": 0,
		"normal_hits": 0,
		"warded_hits": 0,
		"hit_damages": [],
		"hit_results": [],
		"shield_absorbed": 0,
		"shield_regen": 0,
		"grit_reduced": 0,
		"damage_after_defenses": 0,
		"attacker_drain": 0,
		"cast_only": false,
		"cast_momentum": int(sim_actor["momentum"]),
		"player_momentum_before": int(sim_actor["momentum"]),
		"enemy_momentum_before": int(preview_target.get("momentum", 0)),
		"effect_text": "",
		"target_name": str(intended_target.get("name", "")),
		"redirected_to": "",
		"intended_target_name": str(intended_target.get("name", "")),
	}
	if not _is_same_fighter(intended_target, preview_target):
		preview["redirected_to"] = str(preview_target.get("name", ""))
		preview["target_name"] = str(preview_target.get("name", ""))

	var previous_log := combat_log_enabled
	var previous_feedback := hit_feedback_enabled
	combat_log_enabled = false
	hit_feedback_enabled = false
	var round_reset := false
	if ability.ward_amount > 0 and _has_ward(preview_target):
		preview["effect_text"] = "Already warded"
		preview["already_warded"] = true
	elif ability.cover_amount > 0 and (_is_same_fighter(sim_actor, preview_target) or not _has_other_living_ally(sim_actor, sim_allies)):
		preview["effect_text"] = "Pick another ally"
		preview["cover_blocked"] = true
	elif ability.delivery == AbilityDefinition.Delivery.DELAYED:
		preview["cast_only"] = true
		preview["cast_momentum"] = int(sim_actor["momentum"])
		sim_actor["momentum"] = int(sim_actor["momentum"]) - ability.momentum_cost
		sim_actor["pending_spells"].append({
			"ability": ability,
			"target_is_enemy": ability.category == AbilityDefinition.Category.OFFENSIVE,
			"target_slot": int(intended_target.get("slot", 0)),
			"momentum_at_cast": preview["cast_momentum"],
		})
		round_reset = _refresh_round_for_sides(sim_allies, sim_enemies)
		# Resolve damage is preview-only. The live board stays at post-cast state
		# because the spell does not hit until the caster's next turn.
		var resolve_live_target := intended_target
		if ability.damage > 0:
			var covered_resolve := _redirect_cover_in_sides(intended_target, sim_allies, sim_enemies)
			if not _is_same_fighter(intended_target, covered_resolve) \
					and _cover_still_active_at_spell_resolve(sim_actor, covered_resolve):
				resolve_live_target = covered_resolve
				preview["redirected_to"] = str(covered_resolve.get("name", ""))
				preview["target_name"] = str(covered_resolve.get("name", ""))
				preview_target = covered_resolve
		var resolve_target := _clone_combatant(resolve_live_target)
		var momentum_after_cast := int(sim_actor["momentum"])
		_accumulate_hit_preview(preview, sim_actor, resolve_target, ability, int(preview["cast_momentum"]))
		# Cast previews keep post-cast Momentum. Ward drain happens when the spell resolves.
		sim_actor["momentum"] = momentum_after_cast
		preview["attacker_drain"] = int(preview.get("attacker_drain", 0))
	else:
		_simulate_execute_ability(sim_actor, preview_target, ability, preview, sim_allies, sim_enemies)
		round_reset = _refresh_round_for_sides(sim_allies, sim_enemies)
	combat_log_enabled = previous_log
	hit_feedback_enabled = previous_feedback

	preview["player_momentum_after"] = int(sim_actor["momentum"])
	preview["enemy_momentum_after"] = int(preview_target.get("momentum", 0))
	preview["round_reset"] = round_reset
	preview["next_action"] = _preview_next_action(sim_allies, sim_enemies, sim_actor, round_reset, bool(preview["cast_only"]))
	preview["summary"] = format_ability_preview(preview)
	return preview


func _preview_target_for(
	ability: AbilityDefinition,
	sim_actor: Dictionary,
	sim_allies: Array,
	sim_enemies: Array
) -> Dictionary:
	if ability.category == AbilityDefinition.Category.OFFENSIVE:
		var slot := selected_enemy_slot
		if slot < 0 or slot >= sim_enemies.size() or not _is_living(sim_enemies[slot]):
			slot = _first_living_slot(sim_enemies)
		return sim_enemies[slot]
	var ally_slot := selected_ally_slot
	if ally_slot < 0 or ally_slot >= sim_allies.size() or not _is_living(sim_allies[ally_slot]):
		ally_slot = int(sim_actor.get("slot", 0))
	return sim_allies[ally_slot]


func _preview_next_action(
	sim_allies: Array,
	sim_enemies: Array,
	sim_actor: Dictionary,
	round_reset: bool,
	cast_only: bool
) -> String:
	if _living_count(sim_enemies) <= 0:
		return "Victory"
	if _living_count(sim_allies) <= 0:
		return "Defeat"
	var next_actor := select_next_actor(sim_allies, sim_enemies)
	var actor_still_next := str(next_actor.get("side", "")) == str(sim_actor.get("side", "")) \
		and int(next_actor.get("slot", -1)) == int(sim_actor.get("slot", -2))
	if cast_only and actor_still_next:
		return "Spell resolves"
	if round_reset:
		return "New Round (+Motive)"
	if actor_still_next:
		return "Act again"
	if str(next_actor.get("side", "")) == "enemy":
		if allies.size() == 1 and enemies.size() == 1:
			return "Enemy acts"
		return str(next_actor.get("name", "Enemy")) + " acts"
	return str(next_actor.get("name", "Ally")) + " acts"


func format_ability_preview(preview: Dictionary) -> String:
	var parts: Array[String] = [str(preview["ability_name"])]
	if not str(preview.get("redirected_to", "")).is_empty():
		parts.append("Cover redirects to " + str(preview["redirected_to"]))
	elif not str(preview.get("target_name", "")).is_empty() and (allies.size() > 1 or enemies.size() > 1):
		parts.append("vs " + str(preview["target_name"]))
	if bool(preview.get("cast_only", false)):
		parts.append("Cast now")
		if int(preview.get("damage_total", 0)) > 0 or int(preview.get("overwhelming_hits", 0)) > 0:
			parts.append(_damage_preview_text(preview) + " on resolve")
		parts.append("resolves at %d Mom" % int(preview["cast_momentum"]))
	elif int(preview.get("damage_total", 0)) > 0 or not preview.get("hit_damages", []).is_empty():
		parts.append(_damage_preview_text(preview))
	elif not str(preview.get("effect_text", "")).is_empty():
		parts.append(str(preview["effect_text"]))
	parts.append("Mom %d→%d" % [
		int(preview["player_momentum_before"]),
		int(preview["player_momentum_after"]),
	])
	parts.append(str(preview["next_action"]))
	return "  ·  ".join(parts)


func _damage_preview_text(preview: Dictionary) -> String:
	var hit_damages: Array = preview.get("hit_damages", [])
	var hit_results: Array = preview.get("hit_results", [])
	var damage_text := ""
	var incoming_text := _join_preview_values(hit_damages) if hit_damages.size() > 1 \
		else str(preview["damage_total"])
	var after_total := int(preview.get("damage_after_defenses", preview.get("hp_lost", 0)))
	var all_warded := hit_damages.size() > 0 \
		and int(preview.get("warded_hits", 0)) == hit_damages.size()
	if all_warded:
		damage_text = "Blocked by WARD"
		if int(preview.get("attacker_drain", 0)) > 0:
			damage_text += " · attacker -%d Mom" % int(preview["attacker_drain"])
	elif _preview_used_defenses(preview):
		var after_text := incoming_text
		if hit_results.size() > 1:
			var after_bits: PackedStringArray = []
			for result in hit_results:
				after_bits.append(str(int(result.get("remaining", 0))))
			after_text = "+".join(after_bits)
		else:
			after_text = str(after_total)
		damage_text = incoming_text + " dmg -> " + after_text + " after " + _preview_defense_reason(preview)
	else:
		damage_text = incoming_text + " dmg"
	if not all_warded and int(preview.get("hp_lost", 0)) != after_total:
		damage_text += " (%d HP)" % int(preview["hp_lost"])
	var overwhelming_hits := int(preview.get("overwhelming_hits", 0))
	var total_hits := hit_damages.size()
	if overwhelming_hits > 0 and overwhelming_hits == total_hits:
		damage_text += "  OVERWHELM (2×)"
	elif overwhelming_hits > 0:
		damage_text += "  OVERWHELM on %d/%d hits" % [overwhelming_hits, total_hits]
	if int(preview.get("warded_hits", 0)) > 0 and not all_warded:
		damage_text += "  WARD blocks %d" % int(preview["warded_hits"])
		if int(preview.get("attacker_drain", 0)) > 0:
			damage_text += " · attacker -%d Mom" % int(preview["attacker_drain"])
	if int(preview.get("shield_regen", 0)) > 0:
		damage_text += "  Shield +%d" % int(preview["shield_regen"])
	return damage_text


func _join_preview_values(values: Array) -> String:
	var bits: PackedStringArray = []
	for value in values:
		bits.append(str(value))
	return "+".join(bits)


func _preview_used_defenses(preview: Dictionary) -> bool:
	return int(preview.get("warded_hits", 0)) > 0 \
		or int(preview.get("shield_absorbed", 0)) > 0 \
		or int(preview.get("grit_reduced", 0)) > 0


func _preview_defense_reason(preview: Dictionary) -> String:
	var reasons: PackedStringArray = []
	if int(preview.get("warded_hits", 0)) > 0:
		reasons.append("WARD")
	if int(preview.get("shield_absorbed", 0)) > 0:
		reasons.append("Shield")
	if int(preview.get("grit_reduced", 0)) > 0:
		reasons.append("Grit")
	return "+".join(reasons)


func _simulate_execute_ability(
	user: Dictionary,
	target: Dictionary,
	ability: AbilityDefinition,
	preview: Dictionary,
	sim_allies: Array = [],
	sim_enemies: Array = []
) -> void:
	if ability.momentum_bonus > 0:
		user["momentum"] = int(user["momentum"]) + ability.momentum_bonus

	if ability.damage > 0:
		_accumulate_hit_preview(preview, user, target, ability, -1, true)
	else:
		var effects: Array[String] = []
		if ability.shield_amount > 0:
			target["shield"] = int(target["shield"]) + ability.shield_amount
			effects.append("+%d Shield" % ability.shield_amount)
		if ability.grit_amount > 0:
			var before_bonus := _round_grit_bonus(target)
			_apply_grit_bonus(target, ability.grit_amount)
			if int(ability.grit_amount) > before_bonus:
				effects.append("Grit +%d" % ability.grit_amount)
			else:
				effects.append("Grit +%d (no change)" % ability.grit_amount)
		if ability.ward_amount > 0:
			_normalize_combatant_ward(target)
			if _has_ward(target):
				preview["effect_text"] = "Already warded"
				preview["already_warded"] = true
				return
			target["wards"] = 1
			effects.append("Ward")
		if ability.cover_amount > 0:
			if _is_same_fighter(user, target):
				preview["effect_text"] = "Pick another ally"
				preview["cover_blocked"] = true
				return
			_apply_cover_in_sides(user, target, sim_allies, sim_enemies)
			effects.append("Cover " + str(target.get("name", "ally")))
		preview["effect_text"] = ", ".join(effects)
		user["momentum"] = int(user["momentum"]) - ability.momentum_cost


func _accumulate_hit_preview(
	preview: Dictionary,
	user: Dictionary,
	target: Dictionary,
	ability: AbilityDefinition,
	momentum_snapshot: int,
	pay_momentum: bool = false
) -> void:
	for hit in range(ability.hits):
		if int(target["health"]) <= 0:
			break
		var attack_momentum := int(user["momentum"]) if momentum_snapshot < 0 else momentum_snapshot
		var overwhelming := _is_overwhelming(user, target, attack_momentum)
		var damage := ability.damage * (2 if overwhelming else 1)
		preview["hit_damages"].append(damage)
		preview["damage_total"] = int(preview["damage_total"]) + damage
		if overwhelming:
			preview["overwhelming_hits"] = int(preview["overwhelming_hits"]) + 1
		else:
			preview["normal_hits"] = int(preview["normal_hits"]) + 1
		var wards_before := int(target["wards"])
		var shield_before := int(target["shield"])
		var health_before := int(target["health"])
		var hit_outcome := _apply_damage(target, damage, user)
		var hp_lost := health_before - int(target["health"])
		preview["hp_lost"] = int(preview["hp_lost"]) + hp_lost
		var hit_result := {
			"incoming": damage,
			"warded": bool(hit_outcome.get("warded", false)),
			"shield_absorbed": int(hit_outcome.get("shield_absorbed", 0)),
			"shield_regen": int(hit_outcome.get("shield_regen", 0)),
			"grit_reduced": 0,
			"remaining": 0 if bool(hit_outcome.get("warded", false)) else maxi(0, damage - int(hit_outcome.get("shield_absorbed", 0))),
			"hp_lost": hp_lost,
		}
		preview["hit_results"].append(hit_result)
		preview["shield_absorbed"] = int(preview["shield_absorbed"]) + int(hit_result["shield_absorbed"])
		preview["shield_regen"] = int(preview.get("shield_regen", 0)) + int(hit_result["shield_regen"])
		preview["damage_after_defenses"] = int(preview["damage_after_defenses"]) + int(hit_result["remaining"])
		if wards_before > 0 or bool(hit_outcome.get("warded", false)):
			preview["warded_hits"] = int(preview["warded_hits"]) + 1
			preview["attacker_drain"] = int(preview.get("attacker_drain", 0)) + int(hit_outcome.get("attacker_drain", 0))
		if pay_momentum and ability.momentum_cost_per_hit:
			user["momentum"] = int(user["momentum"]) - ability.momentum_cost
	if pay_momentum and not ability.momentum_cost_per_hit:
		user["momentum"] = int(user["momentum"]) - ability.momentum_cost


func _hit_defense_result(
	incoming_damage: int,
	wards_before: int,
	shield_before: int,
	grit_before: int,
	shield_after: int,
	hp_lost: int
) -> Dictionary:
	var result := {
		"incoming": incoming_damage,
		"warded": wards_before > 0,
		"shield_absorbed": 0,
		"grit_reduced": 0,
		"remaining": 0,
		"hp_lost": hp_lost,
	}
	if wards_before > 0:
		return result
	var absorbed := maxi(0, shield_before - shield_after)
	var after_shield := incoming_damage - absorbed
	var remaining := after_shield
	var grit_cut := 0
	if after_shield > 0 and grit_before > 0:
		remaining = maxi(1, after_shield - grit_before)
		grit_cut = after_shield - remaining
	result["shield_absorbed"] = absorbed
	result["grit_reduced"] = grit_cut
	result["remaining"] = remaining
	return result


func _casting_marker_text(combatant: Dictionary) -> String:
	var pending_spells: Array = combatant.get("pending_spells", [])
	if pending_spells.is_empty():
		return ""
	var pending: Dictionary = pending_spells[0]
	var ability: AbilityDefinition = pending.get("ability")
	var spell_name := ability.ability_name if ability != null else "Spell"
	var target := _resolve_spell_target(pending)
	return "Casting %s -> %s" % [spell_name, str(target.get("name", "target"))]


func _targeted_marker_text(combatant: Dictionary) -> String:
	for caster in allies + enemies:
		if not _is_living(caster):
			continue
		for pending in caster.get("pending_spells", []):
			var target := _resolve_spell_target(pending)
			if _is_same_fighter(target, combatant):
				var ability: AbilityDefinition = pending.get("ability")
				var spell_name := ability.ability_name if ability != null else "Spell"
				return "Targeted by %s" % spell_name
	return ""


func _normalize_combatant_cover(combatant: Dictionary) -> void:
	if not combatant.has("covered_by_side"):
		combatant["covered_by_side"] = ""
	if not combatant.has("covered_by_slot"):
		combatant["covered_by_slot"] = -1
	if str(combatant.get("covered_by_side", "")).is_empty():
		combatant["covered_by_slot"] = -1


func _is_covered(combatant: Dictionary) -> bool:
	_normalize_combatant_cover(combatant)
	return not str(combatant.get("covered_by_side", "")).is_empty() \
		and int(combatant.get("covered_by_slot", -1)) >= 0


func _side_fighters(side_name: String) -> Array:
	return allies if side_name == "player" else enemies


func _fighter_on_side(side_name: String, slot: int) -> Dictionary:
	var side_list := _side_fighters(side_name)
	if slot < 0 or slot >= side_list.size():
		return {}
	return side_list[slot]


func _coverer_of(combatant: Dictionary) -> Dictionary:
	if not _is_covered(combatant):
		return {}
	return _fighter_on_side(str(combatant.get("covered_by_side", "")), int(combatant.get("covered_by_slot", -1)))


func _effective_defender(target: Dictionary) -> Dictionary:
	return _redirect_cover(target)


func _redirect_cover(target: Dictionary) -> Dictionary:
	return _redirect_cover_in_sides(target, allies, enemies)


func _cover_still_active_at_spell_resolve(caster: Dictionary, coverer: Dictionary) -> bool:
	if not _is_living(caster) or not _is_living(coverer):
		return false
	# Cover ends at the start of the coverer's next turn. If that turn comes
	# before the caster resolves, the spell hits the original target.
	return not _is_better_actor(coverer, caster)


func _redirect_cover_in_sides(target: Dictionary, sim_allies: Array, sim_enemies: Array) -> Dictionary:
	if target.is_empty() or not _is_covered(target):
		return target
	var cover_side := str(target.get("covered_by_side", ""))
	var cover_slot := int(target.get("covered_by_slot", -1))
	var side_list: Array = sim_allies if cover_side == "player" else sim_enemies
	if cover_slot < 0 or cover_slot >= side_list.size():
		return target
	var coverer: Dictionary = side_list[cover_slot]
	if not _is_living(coverer) or _is_same_fighter(coverer, target):
		return target
	return coverer


func _clear_cover_on(combatant: Dictionary) -> void:
	combatant["covered_by_side"] = ""
	combatant["covered_by_slot"] = -1


func _clear_covers_provided_by(coverer: Dictionary) -> void:
	var cover_side := str(coverer.get("side", ""))
	var cover_slot := int(coverer.get("slot", -1))
	for combatant in allies + enemies:
		if str(combatant.get("covered_by_side", "")) == cover_side \
				and int(combatant.get("covered_by_slot", -1)) == cover_slot:
			_clear_cover_on(combatant)


func _apply_cover(coverer: Dictionary, ally: Dictionary) -> void:
	_apply_cover_in_sides(coverer, ally, allies, enemies)


func _apply_cover_in_sides(coverer: Dictionary, ally: Dictionary, sim_allies: Array, sim_enemies: Array) -> void:
	_clear_covers_provided_by_in_sides(coverer, sim_allies, sim_enemies)
	_clear_cover_on(ally)
	ally["covered_by_side"] = str(coverer.get("side", ""))
	ally["covered_by_slot"] = int(coverer.get("slot", -1))


func _clear_covers_provided_by_in_sides(coverer: Dictionary, sim_allies: Array, sim_enemies: Array) -> void:
	var cover_side := str(coverer.get("side", ""))
	var cover_slot := int(coverer.get("slot", -1))
	for combatant in sim_allies + sim_enemies:
		if str(combatant.get("covered_by_side", "")) == cover_side \
				and int(combatant.get("covered_by_slot", -1)) == cover_slot:
			_clear_cover_on(combatant)


func _expire_covers_for_actor(actor: Dictionary) -> void:
	_clear_covers_provided_by(actor)


func _expire_stale_covers() -> void:
	for combatant in allies + enemies:
		if not _is_covered(combatant):
			continue
		var coverer := _coverer_of(combatant)
		if coverer.is_empty() or not _is_living(coverer) or not _is_living(combatant):
			_clear_cover_on(combatant)


func _has_other_living_ally(actor: Dictionary, side_list: Array) -> bool:
	for combatant in side_list:
		if _is_living(combatant) and not _is_same_fighter(combatant, actor):
			return true
	return false


func _cover_needs_ally_for(ability: AbilityDefinition) -> bool:
	if ability == null or ability.cover_amount <= 0:
		return false
	var actor := _active_combatant()
	var target := _target_for_ability(actor, ability)
	return _is_same_fighter(actor, target) or not _has_other_living_ally(actor, allies if str(actor.get("side", "")) == "player" else enemies)


func _allies_of(actor: Dictionary) -> Array:
	return allies if str(actor.get("side", "player")) == "player" else enemies


func _threatened_allies(actor: Dictionary) -> Array:
	var threatened: Array = []
	var seen: Dictionary = {}
	for caster in allies + enemies:
		if not _is_living(caster):
			continue
		if str(caster.get("side", "")) == str(actor.get("side", "")):
			continue
		for pending in caster.get("pending_spells", []):
			var target := _resolve_spell_target(pending)
			if str(target.get("side", "")) != str(actor.get("side", "")):
				continue
			if not _is_living(target):
				continue
			var key := "%s_%d" % [str(target.get("side", "")), int(target.get("slot", 0))]
			if seen.has(key):
				continue
			seen[key] = true
			threatened.append(target)
	return threatened


func _choose_enemy_support_target(user: Dictionary, ability: AbilityDefinition) -> Dictionary:
	var threatened := _threatened_allies(user)
	if ability.ward_amount > 0:
		for ally in threatened:
			if not _has_ward(ally):
				return ally
		return user
	if ability.cover_amount > 0:
		for ally in threatened:
			if not _is_same_fighter(ally, user):
				return ally
		var best: Dictionary = {}
		for ally in _allies_of(user):
			if not _is_living(ally) or _is_same_fighter(ally, user):
				continue
			if best.is_empty() or int(ally["health"]) < int(best["health"]):
				best = ally
		return best if not best.is_empty() else user
	if ability.shield_amount > 0:
		for ally in threatened:
			return ally
		return user
	return user


func _enemy_can_use_support_ability(actor: Dictionary, ability: AbilityDefinition) -> bool:
	if int(actor.get("momentum", 0)) < int(ability.momentum_cost) and ability.category != AbilityDefinition.Category.OFFENSIVE:
		return false
	if ability.ward_amount > 0:
		var target := _choose_enemy_support_target(actor, ability)
		return not _has_ward(target)
	if ability.cover_amount > 0:
		var cover_target := _choose_enemy_support_target(actor, ability)
		return not cover_target.is_empty() and not _is_same_fighter(actor, cover_target)
	if ability.grit_amount > 0:
		var grit_target := _choose_enemy_support_target(actor, ability)
		return int(ability.grit_amount) > _round_grit_bonus(grit_target)
	return true


func _enemy_save_ability(actor: Dictionary) -> AbilityDefinition:
	var threatened := _threatened_allies(actor)
	if threatened.is_empty():
		return null
	for ability in actor["abilities"]:
		if ability.ward_amount > 0 and int(actor.get("momentum", 0)) >= ability.momentum_cost:
			var ward_target := _choose_enemy_support_target(actor, ability)
			if not _has_ward(ward_target):
				return ability
	for ability in actor["abilities"]:
		if ability.cover_amount > 0 and int(actor.get("momentum", 0)) >= ability.momentum_cost:
			var cover_target := _choose_enemy_support_target(actor, ability)
			if not cover_target.is_empty() and not _is_same_fighter(actor, cover_target):
				return ability
	return null


func _play_ward_drain_feedback(attacker: Dictionary) -> void:
	if attacker.is_empty():
		return
	var event := {
		"target_side": str(attacker.get("side", "")),
		"target_slot": int(attacker.get("slot", 0)),
		"text": "-%d" % WARD_ATTACKER_MOMENTUM_DRAIN,
		"overwhelming": false,
		"hit_index": 0,
		"incoming_damage": 0,
		"hp_lost": 0,
		"warded": true,
		"flash": "regular",
		"ward_drain": true,
	}
	hit_feedback_events.append(event)
	_present_hit_feedback(event)


func _play_shield_regen_feedback(target: Dictionary, amount: int) -> void:
	if target.is_empty() or amount <= 0:
		return
	var event := {
		"target_side": str(target.get("side", "")),
		"target_slot": int(target.get("slot", 0)),
		"text": "+%d" % amount,
		"overwhelming": false,
		"hit_index": 0,
		"incoming_damage": 0,
		"hp_lost": 0,
		"warded": false,
		"flash": "regular",
		"shield_regen": true,
	}
	hit_feedback_events.append(event)
	_present_hit_feedback(event)


func _normalize_combatant_grit(combatant: Dictionary) -> void:
	if not combatant.has("grit"):
		combatant["grit"] = maxi(0, int(combatant.get("skill", 0)))
	combatant["grit"] = maxi(0, int(combatant.get("grit", 0)))
	combatant["round_grit_bonus"] = maxi(0, int(combatant.get("round_grit_bonus", 0)))


func _base_grit(combatant: Dictionary) -> int:
	return maxi(0, int(combatant.get("grit", 0)))


func _round_grit_bonus(combatant: Dictionary) -> int:
	return maxi(0, int(combatant.get("round_grit_bonus", 0)))


func _apply_grit_bonus(target: Dictionary, amount: int) -> void:
	_normalize_combatant_grit(target)
	target["round_grit_bonus"] = maxi(_round_grit_bonus(target), maxi(0, amount))


func _normalize_combatant_motive(combatant: Dictionary) -> void:
	combatant["motive"] = maxi(1, int(combatant.get("motive", 1)))


func _normalize_combatant_ward(combatant: Dictionary) -> void:
	combatant["wards"] = 1 if int(combatant.get("wards", 0)) > 0 else 0


func _has_ward(combatant: Dictionary) -> bool:
	return int(combatant.get("wards", 0)) > 0


func _ward_already_active_for(ability: AbilityDefinition) -> bool:
	if ability == null or ability.ward_amount <= 0:
		return false
	var actor := _active_combatant()
	var target := _target_for_ability(actor, ability)
	return _has_ward(target)


func _clone_combatant(combatant: Dictionary) -> Dictionary:
	var clone := combatant.duplicate(true)
	clone["abilities"] = combatant["abilities"]
	clone["pending_spells"] = combatant["pending_spells"].duplicate(true)
	return clone


func _clone_side(side_list: Array) -> Array:
	var clones: Array = []
	for combatant in side_list:
		clones.append(_clone_combatant(combatant))
	return clones


func _find_clone(side_list: Array, original: Dictionary) -> Dictionary:
	var slot := int(original.get("slot", 0))
	if slot >= 0 and slot < side_list.size():
		return side_list[slot]
	return side_list[0] if not side_list.is_empty() else original


func _play_hit_feedback(
	target: Dictionary,
	hit_index: int,
	overwhelming: bool,
	incoming_damage: int,
	hp_lost: int,
	warded: bool
) -> void:
	var popup_text := str(hp_lost)
	if warded:
		popup_text = "WARD"
	elif hp_lost <= 0:
		popup_text = "0"

	var event := {
		"target_side": str(target.get("side", "")),
		"target_slot": int(target.get("slot", 0)),
		"text": popup_text,
		"overwhelming": overwhelming,
		"hit_index": hit_index,
		"incoming_damage": incoming_damage,
		"hp_lost": hp_lost,
		"warded": warded,
		"flash": "overwhelm" if overwhelming else "regular",
	}
	hit_feedback_events.append(event)
	_present_hit_feedback(event)


func _present_hit_feedback(_event: Dictionary) -> void:
	pass


func _present_log() -> void:
	pass


func _feedback_key(target: Dictionary) -> String:
	return "%s_%d" % [str(target.get("side", "unknown")), int(target.get("slot", 0))]


func _add_log(message: String) -> void:
	if not combat_log_enabled:
		return
	log_lines.append(message)
	while log_lines.size() > LOG_LINE_LIMIT:
		log_lines.pop_front()
	_present_log()




func _update_combatant_cards() -> void:
	_refresh_presentation()
