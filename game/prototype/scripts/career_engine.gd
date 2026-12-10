extends RefCounted
## Engine-independent season, training, fatigue, and progression rules for the career layer.

const CareerEvents = preload("res://scripts/career_events.gd")

const CLUBS := [
	{"id": "harbor", "name": "Harbor City", "league": 0, "attack": 64, "midfield": 62, "defense": 61},
	{"id": "northbridge", "name": "Northbridge FC", "league": 0, "attack": 68, "midfield": 65, "defense": 66},
	{"id": "redmont", "name": "Redmont Athletic", "league": 0, "attack": 61, "midfield": 64, "defense": 63},
	{"id": "kingsport", "name": "Kingsport United", "league": 0, "attack": 70, "midfield": 68, "defense": 65},
	{"id": "meadow", "name": "Meadow Rovers", "league": 0, "attack": 58, "midfield": 60, "defense": 59},
	{"id": "stonehaven", "name": "Stonehaven FC", "league": 0, "attack": 63, "midfield": 59, "defense": 64},
	{"id": "eastford", "name": "Eastford Town", "league": 0, "attack": 60, "midfield": 61, "defense": 58},
	{"id": "lakeside", "name": "Lakeside FC", "league": 0, "attack": 57, "midfield": 58, "defense": 60},
	{"id": "oldcastle", "name": "Oldcastle United", "league": 1, "attack": 57, "midfield": 57, "defense": 58},
	{"id": "ashford", "name": "Ashford Vale", "league": 1, "attack": 55, "midfield": 59, "defense": 55},
	{"id": "westmoor", "name": "Westmoor FC", "league": 1, "attack": 60, "midfield": 56, "defense": 57},
	{"id": "pinehill", "name": "Pinehill City", "league": 1, "attack": 54, "midfield": 55, "defense": 57},
	{"id": "southport", "name": "Southport Albion", "league": 1, "attack": 59, "midfield": 58, "defense": 54},
	{"id": "highfield", "name": "Highfield Athletic", "league": 1, "attack": 56, "midfield": 54, "defense": 56},
	{"id": "brookside", "name": "Brookside FC", "league": 1, "attack": 53, "midfield": 57, "defense": 54},
	{"id": "fairview", "name": "Fairview Town", "league": 1, "attack": 55, "midfield": 53, "defense": 55}
]
const ATTRIBUTE_KEYS := ["pace", "acceleration", "stamina", "strength", "agility", "ball_control", "dribbling", "first_touch", "short_pass", "long_pass", "crossing", "finishing", "shot_power", "curve", "heading", "tackling", "interceptions", "vision", "decisions", "composure", "anticipation", "teamwork", "work_rate", "goalkeeper_reflexes", "goalkeeper_handling", "goalkeeper_positioning", "goalkeeper_diving", "goalkeeper_distribution"]
const PHYSICAL_KEYS := ["pace", "acceleration", "stamina", "strength", "agility"]
const TECHNICAL_KEYS := ["ball_control", "dribbling", "first_touch", "short_pass", "long_pass", "crossing", "finishing", "shot_power", "curve", "heading"]
const CUP_DAYS := [8, 36, 64, 92]
const PHYSIO_WEEKLY_COSTS := [0, 1200, 4500, 14000, 38000]
const PHYSIO_SETUP_COSTS := [0, 0, 0, 0, 250000]
const PHYSIO_RECOVERY_BONUS := [0.0, 0.10, 0.20, 0.32, 0.45]
const PHYSIO_INJURY_REDUCTION := [0.0, 0.06, 0.14, 0.22, 0.32]
const PHYSIO_REHAB_REDUCTION := [0.0, 0.0, 0.10, 0.20, 0.30]
const COACH_WEEKLY_COSTS := [0, 1500, 5500, 18000, 45000]
const COACH_GROWTH_BONUS := [0.0, 0.15, 0.28, 0.20, 0.55]
const COACH_TRAINING_FITNESS_COST := [0.0, 0.03, 0.05, 0.06, 0.05]
const COACH_DECLINE_REDUCTION := [0.0, 0.0, 0.0, 0.25, 0.45]
const COACH_SHARPNESS_FLOOR := [0.0, 0.0, 65.0, 65.0, 75.0]

static func create_career(player_name: String) -> Dictionary:
	var attributes: Dictionary = {}
	for key in ATTRIBUTE_KEYS:
		attributes[key] = 58 if key not in ["goalkeeper_reflexes", "goalkeeper_handling", "goalkeeper_positioning", "goalkeeper_diving", "goalkeeper_distribution"] else 35
	attributes["pace"] = 63
	attributes["acceleration"] = 62
	attributes["stamina"] = 64
	attributes["dribbling"] = 61
	attributes["ball_control"] = 60
	attributes["short_pass"] = 59
	attributes["finishing"] = 57
	var clubs: Array = CLUBS.duplicate(true)
	var league_teams := {"0": [], "1": []}
	var standings := {}
	for club in clubs:
		league_teams[str(club.league)].append(club.id)
		standings[club.id] = {"played": 0, "won": 0, "drawn": 0, "lost": 0, "gf": 0, "ga": 0, "gd": 0, "points": 0}
	var state := {
		"schema_version": 4,
		"player": {"name": player_name.strip_edges() if not player_name.strip_edges().is_empty() else "Alex Taylor", "age": 17, "position": "Forward", "nationality": "ENG", "club_id": "harbor", "attributes": attributes, "potential": 82, "dynamic_potential": 82, "xp": 0, "level": 1, "skill_points": 0, "fitness": 100.0, "sharpness": 60.0, "morale": 65.0, "coach_trust": 35.0, "reputation": 10.0, "poor_form_streak": 0, "long_term_load": 25.0, "next_match_injury_risk_multiplier": 1.0, "personality": {"professionalism": 50.0, "team_orientation": 50.0, "match_mentality": 50.0, "ambition": 50.0}, "relationships": {"leader": 50.0, "partner": 50.0, "rival": 50.0}, "injury_days": 0, "training_focus": "technical", "contract_years": 3},
		"coach_style": "strict",
		"finances": _default_finances(),
		"season": 2027,
		"day": 0,
		"season_day": 0,
		"clubs": clubs,
		"league_teams": league_teams,
		"standings": standings,
		"head_to_head": {},
		"fixtures": _create_league_fixtures(league_teams),
		"cup_round": 0,
		"cup_teams": clubs.map(func(c): return c.id),
		"cup_fixtures": [],
		"pending_fixture": {},
		"pending_event": {},
		"event_state": {"cooldown_until_day": {}, "season_counts": {}},
		"career_stats": {"appearances": 0, "starts": 0, "minutes": 0, "goals": 0, "assists": 0, "successful_passes": 0, "interceptions": 0, "dribble_moves": 0, "rating_total": 0.0, "training_sessions": 0, "injuries": 0, "trophies": 0, "international_caps": 0},
		"scorers": {},
		"history": [],
		"transfer_log": [],
		"seed": 734921
	}
	return state

static func _normalise_loaded_state(state: Dictionary) -> Dictionary:
	if state.has("league_teams"):
		var leagues: Dictionary = state["league_teams"]
		if leagues.has(0): leagues["0"] = leagues[0]
		if leagues.has(1): leagues["1"] = leagues[1]
		leagues.erase(0)
		leagues.erase(1)
		state["league_teams"] = leagues
	for key in ["head_to_head", "pending_fixture", "pending_event", "standings", "career_stats"]:
		if not state.has(key): state[key] = {}
	var finances: Dictionary = state.get("finances", {})
	var finance_defaults := _default_finances()
	for key in finance_defaults:
		if not finances.has(key): finances[key] = finance_defaults[key]
	state["finances"] = finances
	var player: Dictionary = state.get("player", {})
	var personality_defaults := {"professionalism": 50.0, "team_orientation": 50.0, "match_mentality": 50.0, "ambition": 50.0}
	var personality: Dictionary = player.get("personality", {})
	for key in personality_defaults:
		if not personality.has(key): personality[key] = personality_defaults[key]
	player["personality"] = personality
	var relationship_defaults := {"leader": 50.0, "partner": 50.0, "rival": 50.0}
	var relationships: Dictionary = player.get("relationships", {})
	for key in relationship_defaults:
		if not relationships.has(key): relationships[key] = relationship_defaults[key]
	player["relationships"] = relationships
	if not player.has("poor_form_streak"): player["poor_form_streak"] = 0
	if not player.has("long_term_load"): player["long_term_load"] = 25.0
	if not player.has("next_match_injury_risk_multiplier"): player["next_match_injury_risk_multiplier"] = 1.0
	if not player.has("reputation"): player["reputation"] = 10.0
	if not finances.has("personal_coach_level"): finances["personal_coach_level"] = 0
	if not finances.has("personal_coach_weekly_eur"): finances["personal_coach_weekly_eur"] = 0
	state["player"] = player
	if not state.has("coach_style"): state["coach_style"] = "strict"
	var event_state: Dictionary = state.get("event_state", {})
	if not event_state.has("cooldown_until_day"): event_state["cooldown_until_day"] = {}
	if not event_state.has("season_counts"): event_state["season_counts"] = {}
	state["event_state"] = event_state
	state["schema_version"] = 4
	return state

static func _default_finances() -> Dictionary:
	return {
		"currency": "EUR",
		"balance_eur": 2500,
		"weekly_gross_wage_eur": 1600,
		"tax_rate": 0.35,
		"sponsor_weekly_eur": 0,
		"pending_performance_bonus_eur": 0,
		"conservative_principal_eur": 0,
		"aggressive_principal_eur": 0,
		"physio_level": 0,
		"personal_coach_level": 0,
		"personal_coach_weekly_eur": 0,
		"professional_team_weekly_eur": 0,
		"living_cost_weekly_eur": 300,
		"agent_level": 1,
		"last_net_wage_eur": 1040,
		"last_weekly_expenses_eur": 300,
		"ledger": []
	}

static func _create_league_fixtures(league_teams: Dictionary) -> Array:
	var fixtures: Array = []
	for league_id in [0, 1]:
		var rotation: Array = league_teams[str(league_id)].duplicate()
		var team_count := rotation.size()
		var first_half: Array = []
		for round_index in range(team_count - 1):
			for pair_index in range(team_count / 2):
				var home_id: String = rotation[pair_index]
				var away_id: String = rotation[team_count - 1 - pair_index]
				if round_index % 2 == 1:
					var swap := home_id
					home_id = away_id
					away_id = swap
				first_half.append({"id": "L%d-R%d-M%d" % [league_id, round_index, pair_index], "competition": "league", "round": round_index, "date_day": 6 + round_index * 7, "home": home_id, "away": away_id, "played": false, "home_goals": -1, "away_goals": -1})
			var last: String = rotation.pop_back()
			rotation.insert(1, last)
		fixtures.append_array(first_half)
		for fixture in first_half:
			fixtures.append({"id": "%s-return" % fixture.id, "competition": "league", "round": int(fixture.round) + 7, "date_day": int(fixture.date_day) + 49, "home": fixture.away, "away": fixture.home, "played": false, "home_goals": -1, "away_goals": -1, "source": fixture.id})
	return fixtures

static func advance_one_day(state: Dictionary) -> void:
	if not state["pending_event"].is_empty() or not state["pending_fixture"].is_empty():
		return
	state["day"] = int(state["day"]) + 1
	state["season_day"] = int(state["season_day"]) + 1
	var player: Dictionary = state["player"]
	player["injury_days"] = maxi(0, int(player["injury_days"]) - 1)
	var focus: String = player["training_focus"]
	var training_day := int(state["day"]) % 7 == 0
	var physio_level := clampi(int(state["finances"]["physio_level"]), 0, PHYSIO_RECOVERY_BONUS.size() - 1)
	var coach_level := clampi(int(state["finances"]["personal_coach_level"]), 0, COACH_WEEKLY_COSTS.size() - 1)
	var recovery_multiplier := 1.0 + PHYSIO_RECOVERY_BONUS[physio_level]
	if focus == "rest":
		player["fitness"] = minf(100.0, float(player["fitness"]) + 3.8 * recovery_multiplier)
		player["sharpness"] = maxf(35.0, float(player["sharpness"]) - 0.25)
		player["long_term_load"] = maxf(0.0, float(player["long_term_load"]) - 0.6)
	elif training_day:
		player["fitness"] = maxf(0.0, float(player["fitness"]) - (4.5 if focus == "physical" else 2.2))
		player["sharpness"] = minf(100.0, float(player["sharpness"]) + 1.4)
		player["long_term_load"] = minf(100.0, float(player["long_term_load"]) + 2.0)
	else:
		player["fitness"] = minf(100.0, float(player["fitness"]) + recovery_multiplier)
		player["sharpness"] = minf(100.0, float(player["sharpness"]) + 0.22)
	if training_day:
		_apply_training(state, focus)
		_settle_weekly_finances(state)
		if focus != "rest":
			player["fitness"] = maxf(0.0, float(player["fitness"]) * (1.0 - COACH_TRAINING_FITNESS_COST[coach_level]))
	player["sharpness"] = maxf(float(player["sharpness"]), COACH_SHARPNESS_FLOOR[coach_level])
	if int(state["season_day"]) in [90, 180, 270, 360]:
		_settle_quarterly_investments(state)
	_process_birthdays(state)
	_process_league_fixtures(state)
	_process_cup_day(state)
	_process_calendar_events(state)
	if int(state["season_day"]) >= 365 and state["pending_fixture"].is_empty() and state["pending_event"].is_empty():
		_finish_season(state)

static func _settle_weekly_finances(state: Dictionary) -> void:
	var finances: Dictionary = state["finances"]
	var gross_wage := maxi(0, int(finances["weekly_gross_wage_eur"]))
	var tax := roundi(float(gross_wage) * clampf(float(finances["tax_rate"]), 0.0, 0.7))
	var net_wage := gross_wage - tax
	var sponsor := maxi(0, int(finances["sponsor_weekly_eur"]))
	var bonus := maxi(0, int(finances["pending_performance_bonus_eur"]))
	var expenses := maxi(0, int(finances["living_cost_weekly_eur"])) + maxi(0, int(finances["professional_team_weekly_eur"])) + maxi(0, int(finances["personal_coach_weekly_eur"]))
	var total_income := net_wage + sponsor + bonus
	var net_change := total_income - expenses
	finances["balance_eur"] = int(finances["balance_eur"]) + net_change
	finances["last_net_wage_eur"] = net_wage
	finances["last_weekly_expenses_eur"] = expenses
	finances["pending_performance_bonus_eur"] = 0
	var entry := {
		"date": date_label(state),
		"type": "weekly_settlement",
		"amount_eur": net_change,
		"gross_wage_eur": gross_wage,
		"tax_eur": tax,
		"sponsor_eur": sponsor,
		"performance_bonus_eur": bonus,
		"expenses_eur": expenses
	}
	finances["ledger"].append(entry)
	while finances["ledger"].size() > 16:
		finances["ledger"].pop_front()
	state["finances"] = finances

static func invest(state: Dictionary, investment_type: String) -> bool:
	var minimum := 100000 if investment_type == "conservative" else (500000 if investment_type == "aggressive" else 0)
	if minimum <= 0:
		return false
	var finances: Dictionary = state["finances"]
	if int(finances["balance_eur"]) < minimum:
		return false
	var principal_key := "conservative_principal_eur" if investment_type == "conservative" else "aggressive_principal_eur"
	finances[principal_key] = int(finances[principal_key]) + minimum
	finances["balance_eur"] = int(finances["balance_eur"]) - minimum
	_append_finance_entry(finances, {"date": date_label(state), "type": "investment_purchase", "investment": investment_type, "amount_eur": -minimum})
	state["finances"] = finances
	return true

static func divest(state: Dictionary, investment_type: String) -> int:
	var principal_key := "conservative_principal_eur" if investment_type == "conservative" else ("aggressive_principal_eur" if investment_type == "aggressive" else "")
	if principal_key.is_empty():
		return 0
	var finances: Dictionary = state["finances"]
	var principal := maxi(0, int(finances[principal_key]))
	if principal == 0:
		return 0
	finances[principal_key] = 0
	finances["balance_eur"] = int(finances["balance_eur"]) + principal
	_append_finance_entry(finances, {"date": date_label(state), "type": "investment_sale", "investment": investment_type, "amount_eur": principal})
	state["finances"] = finances
	return principal

static func upgrade_physio(state: Dictionary) -> bool:
	var finances: Dictionary = state["finances"]
	var current_level := clampi(int(finances["physio_level"]), 0, PHYSIO_WEEKLY_COSTS.size() - 1)
	if current_level >= PHYSIO_WEEKLY_COSTS.size() - 1:
		return false
	var next_level := current_level + 1
	var setup_cost := PHYSIO_SETUP_COSTS[next_level]
	if int(finances["balance_eur"]) < setup_cost:
		return false
	finances["balance_eur"] = int(finances["balance_eur"]) - setup_cost
	finances["physio_level"] = next_level
	finances["professional_team_weekly_eur"] = PHYSIO_WEEKLY_COSTS[next_level]
	if setup_cost > 0:
		_append_finance_entry(finances, {"date": date_label(state), "type": "team_setup", "team": "physio", "amount_eur": -setup_cost})
	state["finances"] = finances
	return true

static func physio_info(finances: Dictionary) -> Dictionary:
	var level := clampi(int(finances.get("physio_level", 0)), 0, PHYSIO_WEEKLY_COSTS.size() - 1)
	var next_level := mini(level + 1, PHYSIO_WEEKLY_COSTS.size() - 1)
	return {
		"level": level,
		"weekly_cost": PHYSIO_WEEKLY_COSTS[level],
		"recovery_bonus_percent": roundi(PHYSIO_RECOVERY_BONUS[level] * 100.0),
		"injury_reduction_percent": roundi(PHYSIO_INJURY_REDUCTION[level] * 100.0),
		"rehab_reduction_percent": roundi(PHYSIO_REHAB_REDUCTION[level] * 100.0),
		"next_weekly_cost": PHYSIO_WEEKLY_COSTS[next_level],
		"next_setup_cost": PHYSIO_SETUP_COSTS[next_level],
		"is_max_level": level >= PHYSIO_WEEKLY_COSTS.size() - 1
	}

static func upgrade_personal_coach(state: Dictionary) -> bool:
	var finances: Dictionary = state["finances"]
	var current_level := clampi(int(finances["personal_coach_level"]), 0, COACH_WEEKLY_COSTS.size() - 1)
	if current_level >= COACH_WEEKLY_COSTS.size() - 1:
		return false
	var next_level := current_level + 1
	var required_reputation := 50.0 if next_level == 3 else (80.0 if next_level == 4 else 0.0)
	if float(state["player"].get("reputation", 0.0)) < required_reputation:
		return false
	finances["personal_coach_level"] = next_level
	finances["personal_coach_weekly_eur"] = COACH_WEEKLY_COSTS[next_level]
	state["finances"] = finances
	return true

static func personal_coach_info(finances: Dictionary, player: Dictionary) -> Dictionary:
	var level := clampi(int(finances.get("personal_coach_level", 0)), 0, COACH_WEEKLY_COSTS.size() - 1)
	var next_level := mini(level + 1, COACH_WEEKLY_COSTS.size() - 1)
	var required_reputation := 50 if next_level == 3 else (80 if next_level == 4 else 0)
	var bonus := COACH_GROWTH_BONUS[level]
	return {
		"level": level,
		"weekly_cost": COACH_WEEKLY_COSTS[level],
		"growth_bonus_percent": roundi(bonus * 100.0),
		"fitness_cost_percent": roundi(COACH_TRAINING_FITNESS_COST[level] * 100.0),
		"sharpness_floor": int(COACH_SHARPNESS_FLOOR[level]),
		"next_weekly_cost": COACH_WEEKLY_COSTS[next_level],
		"required_reputation": required_reputation,
		"has_reputation": float(player.get("reputation", 0.0)) >= float(required_reputation),
		"is_max_level": level >= COACH_WEEKLY_COSTS.size() - 1
	}

static func _settle_quarterly_investments(state: Dictionary) -> void:
	var finances: Dictionary = state["finances"]
	if int(finances["conservative_principal_eur"]) <= 0 and int(finances["aggressive_principal_eur"]) <= 0:
		return
	var rng := _rng(state)
	for investment_type in ["conservative", "aggressive"]:
		var principal_key := "conservative_principal_eur" if investment_type == "conservative" else "aggressive_principal_eur"
		var principal := maxi(0, int(finances[principal_key]))
		if principal == 0:
			continue
		var annual_rate := rng.randf_range(0.05, 0.08) if investment_type == "conservative" else rng.randf_range(-0.15, 0.35)
		var result := roundi(float(principal) * annual_rate / 4.0)
		var cash_result := result
		if investment_type == "aggressive" and result < 0:
			finances[principal_key] = maxi(0, principal + result)
			cash_result = 0
		else:
			finances["balance_eur"] = int(finances["balance_eur"]) + result
		_append_finance_entry(finances, {"date": date_label(state), "type": "investment_return", "investment": investment_type, "annual_rate": annual_rate, "return_eur": result, "amount_eur": cash_result})
	state["seed"] = rng.state
	state["finances"] = finances

static func _append_finance_entry(finances: Dictionary, entry: Dictionary) -> void:
	finances["ledger"].append(entry)
	while finances["ledger"].size() > 16:
		finances["ledger"].pop_front()

static func advance_to_next_event(state: Dictionary, max_days: int = 14) -> int:
	var elapsed := 0
	while elapsed < max_days and state["pending_fixture"].is_empty() and state["pending_event"].is_empty():
		advance_one_day(state)
		elapsed += 1
	return elapsed

static func _apply_training(state: Dictionary, focus: String) -> void:
	if focus == "rest":
		return
	var player: Dictionary = state["player"]
	var target_keys: Array = PHYSICAL_KEYS if focus == "physical" else (TECHNICAL_KEYS if focus == "technical" else ["vision", "decisions", "composure", "teamwork"])
	var key: String = target_keys[int(state["day"]) % target_keys.size()]
	var age := int(player["age"])
	var age_factor := 1.35 if age <= 20 else (1.0 if age <= 27 else 0.65)
	var fitness_factor := lerpf(0.45, 1.0, float(player["fitness"]) / 100.0)
	var coach_level := clampi(int(state["finances"]["personal_coach_level"]), 0, COACH_GROWTH_BONUS.size() - 1)
	var growth_bonus := COACH_GROWTH_BONUS[coach_level]
	var delta := 0.12 * age_factor * fitness_factor * (1.0 + growth_bonus)
	var attributes: Dictionary = player["attributes"]
	attributes[key] = minf(99.0, float(attributes[key]) + delta)
	state["career_stats"]["training_sessions"] = int(state["career_stats"]["training_sessions"]) + 1
	state["player"] = player

static func _process_birthdays(state: Dictionary) -> void:
	if int(state["season_day"]) % 365 != 0:
		return
	var player: Dictionary = state["player"]
	player["age"] = int(player["age"]) + 1
	var attrs: Dictionary = player["attributes"]
	var dynamic_potential := int(player["dynamic_potential"])
	if int(player["age"]) <= 23:
		for key in ["acceleration", "stamina", "ball_control", "decisions"]:
			attrs[key] = minf(99.0, float(attrs[key]) + 0.4)
		dynamic_potential = clampi(dynamic_potential + (2 if float(player["morale"]) > 72.0 and float(player["coach_trust"]) > 60.0 else 0), 70, 95)
	elif int(player["age"]) <= 30:
		for key in ["vision", "decisions", "composure", "short_pass"]:
			attrs[key] = minf(99.0, float(attrs[key]) + 0.25)
	else:
		var coach_level := clampi(int(state["finances"].get("personal_coach_level", 0)), 0, COACH_DECLINE_REDUCTION.size() - 1)
		var decline := (0.2 + float(int(player["age"]) - 30) * 0.045) * (1.0 - COACH_DECLINE_REDUCTION[coach_level])
		for key in PHYSICAL_KEYS:
			attrs[key] = maxf(25.0, float(attrs[key]) - decline)
		for key in TECHNICAL_KEYS:
			attrs[key] = maxf(30.0, float(attrs[key]) - decline * 0.28)
	player["dynamic_potential"] = dynamic_potential
	player["potential"] = maxi(int(player["potential"]), dynamic_potential)
	state["player"] = player

static func _process_league_fixtures(state: Dictionary) -> void:
	for fixture in state["fixtures"]:
		if fixture.played or int(fixture.date_day) != int(state["season_day"]):
			continue
		if _contains_player(fixture, state):
			state["pending_fixture"] = fixture.duplicate(true)
		else:
			var result := simulate_fixture(state, fixture)
			_apply_fixture_result(state, fixture, result.home, result.away, result.scorers)

static func _process_cup_day(state: Dictionary) -> void:
	var round_index := int(state["cup_round"])
	if round_index >= CUP_DAYS.size() or int(state["season_day"]) != CUP_DAYS[round_index]:
		return
	var teams: Array = state["cup_teams"]
	if teams.size() < 2:
		return
	var next_round: Array = []
	var cup_fixtures: Array = []
	for index in range(0, teams.size(), 2):
		var fixture := {"id": "C%d-M%d" % [round_index, index / 2], "competition": "cup", "round": round_index, "date_day": int(state["season_day"]), "home": teams[index], "away": teams[index + 1], "played": false}
		if _contains_player(fixture, state):
			state["pending_fixture"] = fixture.duplicate(true)
		else:
			var result := simulate_fixture(state, fixture)
			fixture["played"] = true
			fixture["home_goals"] = result.home
			fixture["away_goals"] = result.away
			var winner: String = fixture.home if result.home > result.away else fixture.away
			if result.home == result.away:
				winner = fixture.home if int(state["seed"]) % 2 == 0 else fixture.away
			next_round.append(winner)
			_add_scorers(state, result.scorers)
			state["history"].append({"date": date_label(state), "competition": "National Cup", "home": fixture.home, "away": fixture.away, "score": "%d-%d" % [result.home, result.away]})
		cup_fixtures.append(fixture)
	state["cup_fixtures"] = cup_fixtures
	state["cup_next_teams"] = next_round
	if state["pending_fixture"].is_empty():
		_finish_cup_round(state)

static func _finish_cup_round(state: Dictionary) -> void:
	var next_round: Array = state.get("cup_next_teams", [])
	if next_round.size() == 1:
		state["history"].append({"date": date_label(state), "event": "cup_winner", "club": next_round[0]})
		if str(state["player"]["club_id"]) == str(next_round[0]):
			state["career_stats"]["trophies"] = int(state["career_stats"]["trophies"]) + 1
		state["cup_round"] = CUP_DAYS.size()
	else:
		state["cup_teams"] = next_round
		state["cup_round"] = int(state["cup_round"]) + 1
		state["cup_fixtures"] = []

static func _process_calendar_events(state: Dictionary) -> void:
	if not state["pending_event"].is_empty():
		return
	var day := int(state["season_day"])
	if int(state["day"]) % 7 == 0:
		var career_event := CareerEvents.try_trigger(state, "weekly_training")
		if not career_event.is_empty():
			career_event["date"] = date_label(state)
			state["pending_event"] = career_event
			return
	if day in [150, 180] and int(state["player"]["dynamic_potential"]) >= 78 and state["pending_fixture"].is_empty():
		var rng := _rng(state)
		if rng.randf() < 0.28:
			var target_club := _club_by_id(state, "kingsport" if str(state["player"]["club_id"]) != "kingsport" else "northbridge")
			state["pending_event"] = {"type": "transfer_offer", "club_id": target_club.id, "club_name": target_club.name, "wage": 1200 + int(state["player"]["age"]) * 100, "date": date_label(state)}
			state["seed"] = rng.state
			return
	if day % 56 == 40 and day > 40 and float(state["player"]["coach_trust"]) > 55.0:
		state["pending_event"] = {"type": "international_callup", "team": "England U19", "date": date_label(state)}
		return
	if day % 28 == 13 and float(state["player"]["morale"]) < 55.0:
		state["pending_event"] = {"type": "media", "headline": "Young prospect questioned after recent form", "date": date_label(state)}

static func resolve_event(state: Dictionary, choice: String) -> void:
	var event: Dictionary = state["pending_event"]
	if event.is_empty():
		return
	if str(event.get("type", "")) == "career_choice":
		if not CareerEvents.resolve(state, str(event.get("id", "")), choice):
			return
		state["pending_event"] = {}
		return
	var player: Dictionary = state["player"]
	match str(event.type):
		"transfer_offer":
			if choice == "accept":
				var old_club := str(player.club_id)
				player.club_id = str(event.club_id)
				player.coach_trust = 40.0
				state["finances"]["weekly_gross_wage_eur"] = maxi(0, int(event.wage))
				state["transfer_log"].append({"date": date_label(state), "from": old_club, "to": str(event.club_id), "fee": 250000, "wage": int(event.wage)})
				state["history"].append({"date": date_label(state), "event": "transfer", "club": str(event.club_name)})
			elif choice == "negotiate":
				event["wage"] = roundi(float(event.wage) * 1.2)
				event["negotiated"] = true
				event["date"] = date_label(state)
				state["pending_event"] = event
				return
			else:
				player.morale = minf(100.0, float(player.morale) + 4.0)
		"international_callup":
			if choice == "accept":
				state["career_stats"]["international_caps"] = int(state["career_stats"]["international_caps"]) + 1
				player.morale = minf(100.0, float(player.morale) + 7.0)
				state["history"].append({"date": date_label(state), "event": "international_callup", "team": str(event.team)})
		"media":
			if choice == "calm":
				player.morale = minf(100.0, float(player.morale) + 5.0)
				player.coach_trust = minf(100.0, float(player.coach_trust) + 2.0)
			else:
				player.morale = maxf(0.0, float(player.morale) - 6.0)
	state["player"] = player
	state["pending_event"] = {}

static func simulate_fixture(state: Dictionary, fixture: Dictionary) -> Dictionary:
	var home: Dictionary = _club_by_id(state, str(fixture.home))
	var away: Dictionary = _club_by_id(state, str(fixture.away))
	var home_lambda := clampf(1.22 + (float(home.attack) - float(away.defense)) * 0.035 + 0.18, 0.2, 3.4)
	var away_lambda := clampf(1.02 + (float(away.attack) - float(home.defense)) * 0.035, 0.2, 3.2)
	var rng := _rng(state)
	var home_goals := _poisson(rng, home_lambda)
	var away_goals := _poisson(rng, away_lambda)
	var scorer_lines := {"home": _make_scorer_lines(rng, str(home.id), home_goals), "away": _make_scorer_lines(rng, str(away.id), away_goals)}
	state["seed"] = rng.state
	return {"home": home_goals, "away": away_goals, "scorers": scorer_lines}

static func apply_player_match(state: Dictionary, fixture: Dictionary, goals_for: int, goals_against: int, rating: float, minutes: int, events: Dictionary = {}) -> void:
	if str(fixture.competition) == "league":
		for scheduled_fixture in state["fixtures"]:
			if str(scheduled_fixture.id) == str(fixture.id):
				fixture = scheduled_fixture
				break
	elif str(fixture.competition) == "cup":
		for scheduled_cup_fixture in state["cup_fixtures"]:
			if str(scheduled_cup_fixture.id) == str(fixture.id):
				fixture = scheduled_cup_fixture
				break
	var club_id := str(state["player"]["club_id"])
	var is_home := str(fixture.home) == club_id
	var home_goals := goals_for if is_home else goals_against
	var away_goals := goals_against if is_home else goals_for
	fixture["played"] = true
	fixture["home_goals"] = home_goals
	fixture["away_goals"] = away_goals
	_apply_fixture_result(state, fixture, home_goals, away_goals, {})
	var player: Dictionary = state["player"]
	var stats: Dictionary = state["career_stats"]
	if minutes > 0:
		player["poor_form_streak"] = int(player["poor_form_streak"]) + 1 if rating < 6.4 else 0
		player["long_term_load"] = minf(100.0, float(player["long_term_load"]) + float(minutes) * 0.035)
	stats["appearances"] = int(stats.appearances) + (1 if minutes > 0 else 0)
	stats["starts"] = int(stats.starts) + (1 if minutes >= 60 else 0)
	stats["minutes"] = int(stats.minutes) + minutes
	var player_goals := int(events.get("goals", goals_for if minutes > 0 else 0))
	stats["goals"] = int(stats.goals) + player_goals
	stats["assists"] = int(stats.assists) + int(events.get("assists", 0))
	stats["successful_passes"] = int(stats.successful_passes) + int(events.get("successful_passes", 0))
	stats["interceptions"] = int(stats.interceptions) + int(events.get("interceptions", 0))
	stats["dribble_moves"] = int(stats.dribble_moves) + int(events.get("dribble_moves", 0))
	if minutes > 0:
		var performance_bonus := 200 + player_goals * 250 + int(events.get("assists", 0)) * 125
		state["finances"]["pending_performance_bonus_eur"] = int(state["finances"]["pending_performance_bonus_eur"]) + performance_bonus
	_add_scorers(state, events.get("background_scorers", {}))
	stats["rating_total"] = float(stats.rating_total) + rating * (1.0 if minutes > 0 else 0.0)
	if player_goals > 0:
		if not state["scorers"].has("career_player"):
			state["scorers"]["career_player"] = {"name": str(player.name), "club": club_id, "goals": 0, "assists": 0}
		state["scorers"]["career_player"]["goals"] = int(state["scorers"]["career_player"].goals) + player_goals
	if int(events.get("assists", 0)) > 0:
		if not state["scorers"].has("career_player"):
			state["scorers"]["career_player"] = {"name": str(player.name), "club": club_id, "goals": 0, "assists": 0}
		state["scorers"]["career_player"]["assists"] = int(state["scorers"]["career_player"].assists) + int(events.assists)
	var stamina_loss := float(minutes) * 0.22 + float(events.get("sprint_load_seconds", 0.0)) * 0.012
	player["fitness"] = maxf(8.0, float(player.fitness) - stamina_loss)
	var injury_risk := 0.006 + maxf(0.0, 55.0 - float(player.fitness)) * 0.0015 + maxf(0, minutes - 75) * 0.00025
	var load_excess := maxf(0.0, (float(player["long_term_load"]) - 50.0) / 40.0)
	injury_risk *= 1.0 + load_excess * load_excess
	var physio_level := clampi(int(state["finances"]["physio_level"]), 0, PHYSIO_INJURY_REDUCTION.size() - 1)
	injury_risk *= 1.0 - PHYSIO_INJURY_REDUCTION[physio_level]
	injury_risk *= float(player.get("next_match_injury_risk_multiplier", 1.0))
	var rng := _rng(state)
	if minutes > 0 and rng.randf() < injury_risk:
		var base_injury_days := rng.randi_range(7, 70 if float(player.fitness) < 35.0 else 28)
		player["injury_days"] = maxi(1, ceili(float(base_injury_days) * (1.0 - PHYSIO_REHAB_REDUCTION[physio_level])))
		stats["injuries"] = int(stats.injuries) + 1
		state["history"].append({"date": date_label(state), "event": "injury", "days": int(player.injury_days)})
	if minutes > 0:
		player["next_match_injury_risk_multiplier"] = 1.0
	player["sharpness"] = minf(100.0, float(player.sharpness) + (8.0 if minutes > 0 else -2.0))
	player["morale"] = clampf(float(player.morale) + (rating - 6.0) * 2.2, 0.0, 100.0)
	player["coach_trust"] = clampf(float(player.coach_trust) + (rating - 6.0) * 1.5 + (1.5 if minutes >= 60 else -0.6), 0.0, 100.0)
	var club_side := "away" if is_home else "home"
	var opponent := _club_by_id(state, str(fixture[club_side]))
	var opponent_strength := (float(opponent.attack) + float(opponent.midfield) + float(opponent.defense)) / 3.0
	var opposition_bonus := clampf((opponent_strength - 58.0) * 0.12, -2.0, 5.0)
	var xp := 0 if minutes <= 0 else int(maxf(5.0, (rating - 4.0) * 12.0 + float(player_goals) * 14.0 + float(events.get("assists", 0)) * 9.0 + float(events.get("interceptions", 0)) * 2.0 + float(events.get("successful_passes", 0)) * 0.3 + float(events.get("dribble_moves", 0)) * 1.2 + opposition_bonus))
	player["xp"] = int(player.xp) + xp
	while int(player.xp) >= int(player.level) * 100:
		player["xp"] = int(player.xp) - int(player.level) * 100
		player["level"] = int(player.level) + 1
		player["skill_points"] = int(player.skill_points) + 1
	var potential_change := 1 if rating >= 7.4 and minutes >= 45 else (-1 if rating < 5.0 else 0)
	player["dynamic_potential"] = clampi(int(player.dynamic_potential) + potential_change, 65, 95)
	var reputation_change := (0.5 if rating >= 7.4 and minutes >= 45 else (-0.5 if rating < 5.0 and minutes >= 45 else 0.0))
	reputation_change += float(player_goals) * 0.5 + float(events.get("assists", 0)) * 0.35
	player["reputation"] = clampf(float(player.get("reputation", 10.0)) + reputation_change, 0.0, 100.0)
	state["player"] = player
	state["career_stats"] = stats
	state["seed"] = rng.state
	state["pending_fixture"] = {}
	state["history"].append({"date": date_label(state), "competition": _competition_name(str(fixture.competition)), "score": "%d-%d" % [goals_for, goals_against], "rating": snappedf(rating, 0.1), "minutes": minutes})
	if str(fixture.competition) == "cup":
		var winner := str(fixture.home) if home_goals > away_goals else str(fixture.away)
		if home_goals == away_goals:
			winner = str(fixture.home) if int(state.seed) % 2 == 0 else str(fixture.away)
		state["cup_next_teams"].append(winner)
		for cup_game in state["cup_fixtures"]:
			if str(cup_game.id) == str(fixture.id):
				cup_game.played = true
				cup_game.home_goals = home_goals
				cup_game.away_goals = away_goals
				break
		var all_round_played := true
		for cup_game in state["cup_fixtures"]:
			if not cup_game.played:
				all_round_played = false
		if all_round_played:
			_finish_cup_round(state)
	_process_remaining_cup_games(state, int(fixture.date_day))
	_process_calendar_events(state)

static func _process_remaining_cup_games(state: Dictionary, day: int) -> void:
	for fixture in state["cup_fixtures"]:
		if fixture.played:
			continue
		var result := simulate_fixture(state, fixture)
		fixture.played = true
		fixture.home_goals = result.home
		fixture.away_goals = result.away
		var winner: String = fixture.home if result.home > result.away else fixture.away
		if result.home == result.away:
			winner = fixture.home if int(state["seed"]) % 2 == 0 else fixture.away
		state["cup_next_teams"].append(winner)
		_add_scorers(state, result.scorers)
		state["history"].append({"date": date_label(state), "competition": "National Cup", "home": fixture.home, "away": fixture.away, "score": "%d-%d" % [result.home, result.away]})
	var all_played := true
	for cup_game in state["cup_fixtures"]:
		if not cup_game.played:
			all_played = false
	if all_played and not state["cup_fixtures"].is_empty():
		_finish_cup_round(state)

static func _apply_fixture_result(state: Dictionary, fixture: Dictionary, home_goals: int, away_goals: int, scorer_lines: Dictionary) -> void:
	fixture["played"] = true
	fixture["home_goals"] = home_goals
	fixture["away_goals"] = away_goals
	if str(fixture.competition) == "league":
		var home_table: Dictionary = state["standings"][str(fixture.home)]
		var away_table: Dictionary = state["standings"][str(fixture.away)]
		for row in [home_table, away_table]:
			row.played = int(row.played) + 1
		home_table.gf = int(home_table.gf) + home_goals
		home_table.ga = int(home_table.ga) + away_goals
		away_table.gf = int(away_table.gf) + away_goals
		away_table.ga = int(away_table.ga) + home_goals
		if home_goals > away_goals:
			home_table.won = int(home_table.won) + 1
			home_table.points = int(home_table.points) + 3
			away_table.lost = int(away_table.lost) + 1
		elif away_goals > home_goals:
			away_table.won = int(away_table.won) + 1
			away_table.points = int(away_table.points) + 3
			home_table.lost = int(home_table.lost) + 1
		else:
			home_table.drawn = int(home_table.drawn) + 1
			away_table.drawn = int(away_table.drawn) + 1
			home_table.points = int(home_table.points) + 1
			away_table.points = int(away_table.points) + 1
		home_table.gd = int(home_table.gf) - int(home_table.ga)
		away_table.gd = int(away_table.gf) - int(away_table.ga)
	var home_h2h_key := "%s|%s" % [fixture.home, fixture.away]
	var away_h2h_key := "%s|%s" % [fixture.away, fixture.home]
	state["head_to_head"][home_h2h_key] = int(state["head_to_head"].get(home_h2h_key, 0)) + (3 if home_goals > away_goals else (1 if home_goals == away_goals else 0))
	state["head_to_head"][away_h2h_key] = int(state["head_to_head"].get(away_h2h_key, 0)) + (3 if away_goals > home_goals else (1 if home_goals == away_goals else 0))
	if str(fixture.competition) == "league":
		_add_scorers(state, scorer_lines)
		state["history"].append({"date": date_label(state), "competition": "League", "home": fixture.home, "away": fixture.away, "score": "%d-%d" % [home_goals, away_goals]})

static func _add_scorers(state: Dictionary, lines: Dictionary) -> void:
	for side in ["home", "away"]:
		for line in lines.get(side, []):
			var player_id: String = line.id
			if not state["scorers"].has(player_id):
				state["scorers"][player_id] = {"name": line.name, "club": line.club, "goals": 0, "assists": 0}
			state["scorers"][player_id].goals += int(line.goals)
			state["scorers"][player_id].assists += int(line.assists)

static func sorted_table(state: Dictionary, league_id: int) -> Array:
	var rows: Array = []
	for club_id in state["league_teams"][str(league_id)]:
		rows.append({"club": _club_by_id(state, str(club_id)), "stats": state["standings"][str(club_id)]})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var x: Dictionary = a.stats
		var y: Dictionary = b.stats
		if int(x.points) != int(y.points): return int(x.points) > int(y.points)
		if int(x.gd) != int(y.gd): return int(x.gd) > int(y.gd)
		if int(x.gf) != int(y.gf): return int(x.gf) > int(y.gf)
		var ab := int(state["head_to_head"].get("%s|%s" % [a.club.id, b.club.id], 0))
		var ba := int(state["head_to_head"].get("%s|%s" % [b.club.id, a.club.id], 0))
		return ab > ba
	)
	return rows

static func sorted_scorers(state: Dictionary) -> Array:
	var rows: Array = []
	for player_id in state["scorers"]:
		rows.append(state["scorers"][player_id])
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.goals) != int(b.goals): return int(a.goals) > int(b.goals)
		return int(a.assists) > int(b.assists)
	)
	return rows

static func player_overall(state: Dictionary) -> int:
	var attrs: Dictionary = state["player"]["attributes"]
	var position := str(state["player"]["position"])
	var keys: Array = TECHNICAL_KEYS
	if position == "Midfielder": keys = ["short_pass", "long_pass", "vision", "ball_control", "stamina", "decisions", "agility"]
	elif position == "Defender": keys = ["tackling", "interceptions", "strength", "pace", "anticipation", "heading", "short_pass"]
	elif position == "Goalkeeper": keys = ["goalkeeper_reflexes", "goalkeeper_handling", "goalkeeper_positioning", "goalkeeper_diving", "goalkeeper_distribution"]
	var total := 0.0
	for key in keys:
		total += float(attrs.get(key, 50.0))
	return roundi(total / float(keys.size()))

static func date_label(state: Dictionary, day_offset: int = 0) -> String:
	var year := int(state["season"])
	var month := 7
	var day := 1 + int(state["season_day"]) + day_offset
	var month_days := [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	while true:
		var days_in_month: int = int(month_days[month - 1])
		if month == 2 and (year % 400 == 0 or (year % 4 == 0 and year % 100 != 0)):
			days_in_month = 29
		if day <= days_in_month:
			break
		day -= days_in_month
		month += 1
		if month > 12:
			month = 1
			year += 1
	return "%04d-%02d-%02d" % [year, month, day]

static func fixture_label(state: Dictionary, fixture: Dictionary) -> String:
	var day_offset := int(fixture.date_day) - int(state["season_day"])
	var round_text := " · R%d" % (int(fixture.round) + 1) if fixture.has("round") else ""
	return "%s  %s%s  ·  %s vs %s" % [_competition_name(str(fixture.competition)), date_label(state, day_offset), round_text, _club_by_id(state, str(fixture.home)).name, _club_by_id(state, str(fixture.away)).name]

static func next_user_fixture(state: Dictionary) -> Dictionary:
	if not state["pending_fixture"].is_empty():
		return state["pending_fixture"]
	return {}

static func _finish_season(state: Dictionary) -> void:
	for league_id in [0, 1]:
		var table := sorted_table(state, league_id)
		state["history"].append({"date": date_label(state), "event": "league_final", "league": league_id, "champion": table[0].club.id})
		if str(table[0].club.id) == str(state["player"]["club_id"]):
			state["career_stats"]["trophies"] = int(state["career_stats"]["trophies"]) + 1
	if not state["league_teams"]["0"].is_empty() and not state["league_teams"]["1"].is_empty():
		var top_table := sorted_table(state, 0)
		var lower_table := sorted_table(state, 1)
		for index in range(2):
			var promoted: String = lower_table[index].club.id
			var relegated: String = top_table[top_table.size() - 1 - index].club.id
			state["league_teams"]["0"].erase(relegated)
			state["league_teams"]["1"].erase(promoted)
			state["league_teams"]["0"].append(promoted)
			state["league_teams"]["1"].append(relegated)
			_club_by_id(state, promoted).league = 0
			_club_by_id(state, relegated).league = 1
	state["season"] = int(state["season"]) + 1
	state["season_day"] = 0
	state["event_state"]["season_counts"] = {}
	state["cup_round"] = 0
	state["cup_teams"] = state["clubs"].map(func(c): return c.id)
	state["fixtures"] = _create_league_fixtures(state["league_teams"])
	state["player"]["contract_years"] = maxi(0, int(state["player"]["contract_years"]) - 1)
	state["standings"] = {}
	state["head_to_head"] = {}
	for club in state["clubs"]:
		state["standings"][club.id] = {"played": 0, "won": 0, "drawn": 0, "lost": 0, "gf": 0, "ga": 0, "gd": 0, "points": 0}

static func _contains_player(fixture: Dictionary, state: Dictionary) -> bool:
	var player_club := str(state["player"]["club_id"])
	return str(fixture.home) == player_club or str(fixture.away) == player_club

static func _make_scorer_lines(rng: RandomNumberGenerator, club_id: String, goals: int) -> Array:
	var names := ["J. Carter", "M. Reed", "T. Walsh", "E. Brooks", "A. Price", "D. Cole"]
	var lines: Array = []
	for index in range(goals):
		var scorer_index := rng.randi_range(0, names.size() - 1)
		var player_id := "%s-p%d" % [club_id, scorer_index]
		var assists := 1 if rng.randf() < 0.66 else 0
		lines.append({"id": player_id, "name": names[scorer_index], "club": club_id, "goals": 1, "assists": assists})
	return lines

static func _poisson(rng: RandomNumberGenerator, mean: float) -> int:
	var threshold := exp(-mean)
	var product := 1.0
	var count := 0
	while product > threshold and count < 12:
		count += 1
		product *= rng.randf()
	return count - 1

static func _rng(state: Dictionary) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(state["seed"])
	return rng

static func _club_by_id(state: Dictionary, club_id: String) -> Dictionary:
	for club in state["clubs"]:
		if str(club.id) == club_id:
			return club
	return state["clubs"][0]

static func _competition_name(competition: String) -> String:
	return "National Cup" if competition == "cup" else "League"
