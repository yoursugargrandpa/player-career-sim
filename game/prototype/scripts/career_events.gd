extends RefCounted
## Data-driven career events with calendar phases, priority, cooldown, and season limits.

const CATALOG := [
	{
		"id": "training_late",
		"phase": "weekly_training",
		"priority": 40,
		"cooldown_days": 28,
		"max_per_season": 2,
		"trigger_any": [
			{"path": ["player", "personality", "professionalism"], "operator": "lt", "value": 10},
			{"path": ["player", "fitness"], "operator": "lt", "value": 65}
		],
		"headline": "清晨訓練遲到風波",
		"body": "你抵達訓練基地時，全隊已開始熱身 15 分鐘。主帥正看著手錶，隊長等著你向全隊說明。",
		"choices": [
			{"id": "apologize", "label": "主動認錯並留堂加練", "personality": {"professionalism": 6}, "relationships": {"leader": 4}, "coach_trust": -3, "coach_trust_by_style": {"strict": 5}, "fitness": -8.0},
			{"id": "make_excuse", "label": "找藉口推託交通意外", "personality": {"professionalism": -5}, "relationships": {"rival": -3}, "coach_trust": -10, "coach_trust_by_style": {"strict": -5}},
			{"id": "pay_fine", "label": "繳交隊內罰款並緩和氣氛", "personality": {"professionalism": -2, "team_orientation": 4}, "relationships": {"partner": 5, "leader": -4}, "cash_delta_eur": -50}
		]
	},
	{
		"id": "goal_drought_extra_training",
		"phase": "weekly_training",
		"priority": 30,
		"cooldown_days": 56,
		"max_per_season": 1,
		"trigger_all": [
			{"path": ["player", "poor_form_streak"], "operator": "gte", "value": 3},
			{"path": ["player", "sharpness"], "operator": "lt", "value": 75}
		],
		"headline": "進球荒與魔鬼加練提案",
		"body": "你連續三場評分低於 6.4，比賽敏銳度也偏低。助理教練提議本週取消休息日，追加射門與對抗訓練。",
		"choices": [
			{"id": "accept_intensive", "label": "接受高強度加練", "personality": {"professionalism": 8}, "sharpness": 12.0, "fitness_multiplier": 0.88, "long_term_load": 6.0, "coach_trust_by_style": {"youth": 8}, "low_fitness_injury_multiplier": 2.0},
			{"id": "video_review", "label": "改用錄影復盤", "personality": {"match_mentality": 5}, "attributes": {"vision": 0.15, "decisions": 0.15}, "coach_trust": 5},
			{"id": "take_rest", "label": "堅持休假調整心態", "personality": {"professionalism": -4, "match_mentality": 4}, "fitness": 10.0, "long_term_load": -5.0, "coach_trust": -4}
		]
	}
]

static func try_trigger(state: Dictionary, phase: String) -> Dictionary:
	if not state["pending_fixture"].is_empty() or not state["pending_event"].is_empty():
		return {}
	var event_state: Dictionary = state["event_state"]
	var selected: Dictionary = {}
	for definition in CATALOG:
		if str(definition.phase) != phase:
			continue
		var event_id := str(definition.id)
		if int(state["day"]) < int(event_state["cooldown_until_day"].get(event_id, 0)):
			continue
		if int(event_state["season_counts"].get(event_id, 0)) >= int(definition.max_per_season):
			continue
		if definition.has("trigger_any") and not _conditions_match(state, definition.trigger_any):
			continue
		if definition.has("trigger_all") and not _conditions_all_match(state, definition.trigger_all):
			continue
		if selected.is_empty() or int(definition.priority) > int(selected.priority):
			selected = definition
	if selected.is_empty():
		return {}
	var selected_id := str(selected.id)
	event_state["season_counts"][selected_id] = int(event_state["season_counts"].get(selected_id, 0)) + 1
	event_state["cooldown_until_day"][selected_id] = int(state["day"]) + int(selected.cooldown_days)
	state["event_state"] = event_state
	var pending: Dictionary = selected.duplicate(true)
	pending["type"] = "career_choice"
	pending["date"] = ""
	return pending

static func resolve(state: Dictionary, event_id: String, choice_id: String) -> bool:
	var definition := _find_definition(event_id)
	if definition.is_empty():
		return false
	var choice: Dictionary = {}
	for candidate in definition.choices:
		if str(candidate.id) == choice_id:
			choice = candidate
			break
	if choice.is_empty():
		return false
	var player: Dictionary = state["player"]
	var fitness_before_choice := float(player["fitness"])
	for key in choice.get("personality", {}):
		player["personality"][key] = clampf(float(player["personality"][key]) + float(choice.personality[key]), 0.0, 100.0)
	for key in choice.get("relationships", {}):
		player["relationships"][key] = clampf(float(player["relationships"][key]) + float(choice.relationships[key]), 0.0, 100.0)
	for key in choice.get("attributes", {}):
		player["attributes"][key] = clampf(float(player["attributes"].get(key, 50.0)) + float(choice.attributes[key]), 1.0, 99.0)
	player["coach_trust"] = clampf(float(player["coach_trust"]) + float(choice.get("coach_trust", 0.0)) + float(choice.get("coach_trust_by_style", {}).get(str(state.get("coach_style", "")), 0.0)), 0.0, 100.0)
	player["fitness"] = clampf(float(player["fitness"]) + float(choice.get("fitness", 0.0)), 0.0, 100.0)
	player["fitness"] = clampf(float(player["fitness"]) * float(choice.get("fitness_multiplier", 1.0)), 0.0, 100.0)
	player["sharpness"] = clampf(float(player["sharpness"]) + float(choice.get("sharpness", 0.0)), 0.0, 100.0)
	player["long_term_load"] = clampf(float(player.get("long_term_load", 25.0)) + float(choice.get("long_term_load", 0.0)), 0.0, 100.0)
	if fitness_before_choice < 65.0 and choice.has("low_fitness_injury_multiplier"):
		player["next_match_injury_risk_multiplier"] = float(choice["low_fitness_injury_multiplier"])
	state["player"] = player
	var cash_delta := int(choice.get("cash_delta_eur", 0))
	if cash_delta != 0:
		state["finances"]["balance_eur"] = int(state["finances"]["balance_eur"]) + cash_delta
		var ledger: Array = state["finances"]["ledger"]
		ledger.append({"date": state["pending_event"].get("date", ""), "type": "career_event", "event_id": event_id, "amount_eur": cash_delta})
		while ledger.size() > 16:
			ledger.pop_front()
		state["finances"]["ledger"] = ledger
	state["history"].append({"date": state["pending_event"].get("date", ""), "event": event_id, "choice": choice_id})
	return true

static func _conditions_match(state: Dictionary, conditions: Array) -> bool:
	for condition in conditions:
		if _condition_matches(state, condition):
			return true
	return false

static func _conditions_all_match(state: Dictionary, conditions: Array) -> bool:
	for condition in conditions:
		if not _condition_matches(state, condition):
			return false
	return true

static func _condition_matches(state: Dictionary, condition: Dictionary) -> bool:
	var value: Variant = state
	for key in condition.get("path", []):
		if not value is Dictionary or not value.has(key):
			return false
		value = value[key]
	if value == null:
		return false
	var operator := str(condition.get("operator", ""))
	var lhs := float(value)
	var rhs := float(condition.get("value", 0.0))
	match operator:
		"lt":
			return lhs < rhs
		"lte":
			return lhs <= rhs
		"gt":
			return lhs > rhs
		"gte":
			return lhs >= rhs
		"eq":
			return is_equal_approx(lhs, rhs)
	return false

static func _find_definition(event_id: String) -> Dictionary:
	for definition in CATALOG:
		if str(definition.id) == event_id:
			return definition
	return {}
