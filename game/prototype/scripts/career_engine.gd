extends RefCounted
## Engine-independent season, training, fatigue, and progression rules for the career layer.

const CareerEvents = preload("res://scripts/career_events.gd")

# Legacy stable IDs and prototype strength ratings; names are replaced by the season roster below.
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
const CUP_DAYS := [8, 52, 96, 140, 184, 228, 272, 316]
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
const STARTER_POSITION_ATTRIBUTES := {
	"Forward": {"pace": 63, "acceleration": 62, "stamina": 64, "dribbling": 61, "ball_control": 60, "short_pass": 59, "finishing": 64, "shot_power": 62},
	"Midfielder": {"pace": 58, "stamina": 62, "agility": 61, "ball_control": 62, "first_touch": 62, "short_pass": 65, "long_pass": 61, "vision": 63, "decisions": 62, "teamwork": 61},
	"Defender": {"pace": 60, "acceleration": 58, "stamina": 62, "strength": 62, "heading": 60, "tackling": 65, "interceptions": 64, "anticipation": 62, "short_pass": 58},
	"Goalkeeper": {"pace": 42, "acceleration": 44, "stamina": 52, "strength": 60, "goalkeeper_reflexes": 62, "goalkeeper_handling": 60, "goalkeeper_positioning": 62, "goalkeeper_diving": 61, "goalkeeper_distribution": 58}
}
const VALID_COUNTRIES := ["ENG", "ESP", "GER", "ITA", "FRA"]
const VALID_POSITIONS := ["Forward", "Midfielder", "Defender", "Goalkeeper"]
const VALID_FEET := ["Right", "Left"]
const VALID_SKIN_TONES := ["#f1c9a5", "#dca879", "#ad7651", "#754a35", "#432b24"]
const VALID_HAIR_COLORS := ["#211b19", "#54372b", "#b99853", "#8f4935", "#c9c3b5"]
const VALID_HAIR_STYLES := ["short", "curly", "long", "buzz"]
const COUNTRY_NAMES := {"ENG": "England", "ESP": "Spain", "GER": "Germany", "ITA": "Italy", "FRA": "France"}
const COUNTRY_WORLD_DATA := {
	"ENG": {"name_zh": "英格蘭", "league_names": ["英格蘭超級聯賽（20 隊）", "英格蘭冠軍聯賽（24 隊）"], "cup_name": "英格蘭足總盃（雙級聯賽 44 隊原型賽）", "youth_league_names": ["英格蘭 U19 頂級青訓聯賽（原型賽制）", "英格蘭 U19 次級青訓聯賽（原型賽制）"], "roster_season": "2026-27", "roster_as_of": "2026-12-17", "club_sources": ["https://en.wikipedia.org/wiki/2026%E2%80%9327_Premier_League", "https://en.wikipedia.org/wiki/2026%E2%80%9327_EFL_Championship"]},
	"ESP": {"name_zh": "西班牙", "league_names": ["西甲（20 隊）", "西乙（22 隊）"], "cup_name": "西班牙國王盃（雙級聯賽 42 隊原型賽）", "youth_league_names": ["西班牙 U19 頂級青訓聯賽（原型賽制）", "西班牙 U19 次級青訓聯賽（原型賽制）"], "roster_season": "2026-27", "roster_as_of": "2026-12-17", "club_sources": ["https://en.wikipedia.org/wiki/2026%E2%80%9327_La_Liga", "https://en.wikipedia.org/wiki/2026%E2%80%9327_Segunda_Divisi%C3%B3n"]},
	"GER": {"name_zh": "德國", "league_names": ["德甲（18 隊）", "德乙（18 隊）"], "cup_name": "德國足協盃（雙級聯賽 36 隊原型賽）", "youth_league_names": ["德國 U19 頂級青訓聯賽（原型賽制）", "德國 U19 次級青訓聯賽（原型賽制）"], "roster_season": "2026-27", "roster_as_of": "2026-12-17", "club_sources": ["https://en.wikipedia.org/wiki/2026%E2%80%9327_Bundesliga", "https://en.wikipedia.org/wiki/2026%E2%80%9327_2._Bundesliga"]},
	"ITA": {"name_zh": "義大利", "league_names": ["義甲（20 隊）", "義乙（20 隊）"], "cup_name": "義大利盃（雙級聯賽 40 隊原型賽）", "youth_league_names": ["義大利 U19 頂級青訓聯賽（原型賽制）", "義大利 U19 次級青訓聯賽（原型賽制）"], "roster_season": "2026-27", "roster_as_of": "2026-12-17", "club_sources": ["https://en.wikipedia.org/wiki/2026%E2%80%9327_Serie_A", "https://en.wikipedia.org/wiki/2026%E2%80%9327_Serie_B"]},
	"FRA": {"name_zh": "法國", "league_names": ["法甲（18 隊）", "法乙（18 隊）"], "cup_name": "法國盃（雙級聯賽 36 隊原型賽）", "youth_league_names": ["法國 U19 頂級青訓聯賽（原型賽制）", "法國 U19 次級青訓聯賽（原型賽制）"], "roster_season": "2026-27", "roster_as_of": "2026-12-17", "club_sources": ["https://en.wikipedia.org/wiki/2026%E2%80%9327_Ligue_1", "https://en.wikipedia.org/wiki/2026%E2%80%9327_Ligue_2"]}
}
const COUNTRY_CLUB_NAMES := {
	"ENG": [
		["Arsenal", "Manchester City", "Brighton & Hove Albion", "Liverpool", "Brentford", "Hull City", "Leeds United", "Chelsea", "Aston Villa", "Newcastle United", "Bournemouth", "Tottenham Hotspur", "Everton", "Nottingham Forest", "Coventry City", "Fulham", "Sunderland", "Ipswich Town", "Manchester United", "Crystal Palace"],
		["Middlesbrough", "Wolverhampton Wanderers", "Stoke City", "West Bromwich Albion", "Birmingham City", "Swansea City", "Southampton", "Sheffield United", "Queens Park Rangers", "West Ham United", "Bolton Wanderers", "Norwich City", "Wrexham", "Portsmouth", "Blackburn Rovers", "Cardiff City", "Charlton Athletic", "Millwall", "Lincoln City", "Bristol City", "Derby County", "Watford", "Burnley", "Preston North End"]
	],
	"ESP": [
		["Barcelona", "Real Madrid", "Atlético Madrid", "Real Betis", "Sevilla", "Real Sociedad", "Athletic Club", "Villarreal", "Deportivo Alavés", "Racing Santander", "Deportivo de La Coruña", "Osasuna", "RCD Espanyol", "Rayo Vallecano", "Valencia CF", "RC Celta de Vigo", "Levante UD", "Getafe CF", "Elche CF", "Málaga CF"],
		["CD Castellón", "UD Almería", "Granada CF", "Girona FC", "RCD Mallorca", "Burgos CF", "SD Eibar", "Córdoba CF", "UD Las Palmas", "Real Valladolid", "Real Oviedo", "Sporting Gijón", "CD Tenerife", "CE Sabadell", "CD Eldense", "FC Andorra", "CD Leganés", "Albacete Balompié", "Celta Fortuna", "Real Sociedad B", "Cádiz CF", "AD Ceuta"]
	],
	"GER": [
		["Borussia Dortmund", "Bayer 04 Leverkusen", "SC Freiburg", "FC Bayern München", "RB Leipzig", "Eintracht Frankfurt", "SV Werder Bremen", "SV Elversberg", "FC Augsburg", "VfB Stuttgart", "1. FC Köln", "1. FSV Mainz 05", "TSG Hoffenheim", "Hamburger SV", "SC Paderborn 07", "FC Schalke 04", "1. FC Union Berlin", "Borussia Mönchengladbach"],
		["Hertha BSC", "1. FC Magdeburg", "VfL Wolfsburg", "1. FC Kaiserslautern", "1. FC Nürnberg", "VfL Bochum", "Arminia Bielefeld", "Dynamo Dresden", "FC St. Pauli", "1. FC Heidenheim", "Hannover 96", "Eintracht Braunschweig", "Holstein Kiel", "SV Darmstadt 98", "Energie Cottbus", "VfL Osnabrück", "SpVgg Greuther Fürth", "Karlsruher SC"]
	],
	"ITA": [
		["SS Lazio", "Inter Milan", "AC Milan", "AS Roma", "Como 1907", "Frosinone Calcio", "Bologna FC 1909", "Atalanta BC", "Juventus FC", "SSC Napoli", "Genoa CFC", "Cagliari Calcio", "Torino FC", "AC Monza", "Venezia FC", "US Lecce", "ACF Fiorentina", "US Sassuolo Calcio", "Parma Calcio 1913", "Udinese Calcio"],
		["Palermo FC", "Modena FC", "Mantova 1911", "Ascoli Calcio 1898", "Carrarese Calcio 1908", "US Avellino", "Pisa SC", "Benevento Calcio", "Cesena FC", "FC Südtirol", "Hellas Verona", "US Cremonese", "UC Sampdoria", "US Catanzaro", "SS Arezzo", "Calcio Padova", "SS Juve Stabia", "Virtus Entella", "L.R. Vicenza", "Empoli FC"]
	],
	"FRA": [
		["Paris Saint-Germain", "Olympique de Marseille", "Paris FC", "Olympique Lyonnais", "AS Monaco", "Stade Rennais", "LOSC Lille", "FC Lorient", "Stade Brestois 29", "RC Lens", "OGC Nice", "Toulouse FC", "Le Mans FC", "ES Troyes AC", "RC Strasbourg Alsace", "AJ Auxerre", "Angers SCO", "Le Havre AC"],
		["AS Saint-Étienne", "AS Nancy Lorraine", "Stade de Reims", "Montpellier HSC", "USL Dunkerque", "FC Metz", "Red Star FC", "Dijon FCO", "Pau FC", "FC Annecy", "US Boulogne", "FC Nantes", "EA Guingamp", "Rodez AF", "FC Sochaux-Montbéliard", "Stade Lavallois", "Clermont Foot 63", "Grenoble Foot 38"]
	]
}

static func create_career(player_name: String, profile: Dictionary = {}) -> Dictionary:
	var position := str(profile.get("position", "Forward"))
	if position not in VALID_POSITIONS:
		position = "Forward"
	var nationality := str(profile.get("nationality", "ENG"))
	if nationality not in VALID_COUNTRIES:
		nationality = "ENG"
	var starting_country := str(profile.get("starting_country", "ENG"))
	if starting_country not in VALID_COUNTRIES:
		starting_country = "ENG"
	var preferred_foot := str(profile.get("preferred_foot", "Right"))
	if preferred_foot not in VALID_FEET:
		preferred_foot = "Right"
	var appearance_value: Variant = profile.get("appearance", {})
	var appearance: Dictionary = appearance_value if appearance_value is Dictionary else {}
	var skin_tone := str(appearance.get("skin_tone", VALID_SKIN_TONES[1]))
	if skin_tone not in VALID_SKIN_TONES:
		skin_tone = VALID_SKIN_TONES[1]
	var hair_color := str(appearance.get("hair_color", VALID_HAIR_COLORS[0]))
	if hair_color not in VALID_HAIR_COLORS:
		hair_color = VALID_HAIR_COLORS[0]
	var hair_style := str(appearance.get("hair_style", "short"))
	if hair_style not in VALID_HAIR_STYLES:
		hair_style = "short"
	var attributes: Dictionary = {}
	for key in ATTRIBUTE_KEYS:
		attributes[key] = 42 if position == "Goalkeeper" and key not in ["goalkeeper_reflexes", "goalkeeper_handling", "goalkeeper_positioning", "goalkeeper_diving", "goalkeeper_distribution"] else (35 if key in ["goalkeeper_reflexes", "goalkeeper_handling", "goalkeeper_positioning", "goalkeeper_diving", "goalkeeper_distribution"] else 55)
	for key in STARTER_POSITION_ATTRIBUTES[position]:
		attributes[key] = STARTER_POSITION_ATTRIBUTES[position][key]
	var world: Dictionary = _world_for_country(starting_country)
	var clubs: Array = _clubs_for_country(starting_country)
	var league_teams := {"0": [], "1": []}
	var standings := {}
	for club in clubs:
		league_teams[str(club.league)].append(club.id)
		standings[club.id] = {"played": 0, "won": 0, "drawn": 0, "lost": 0, "gf": 0, "ga": 0, "gd": 0, "points": 0}
	var state := {
		"schema_version": 7,
		"player": {"name": player_name.strip_edges() if not player_name.strip_edges().is_empty() else "Alex Taylor", "age": 17, "position": position, "nationality": nationality, "starting_country": starting_country, "preferred_foot": preferred_foot, "appearance": {"skin_tone": skin_tone, "hair_color": hair_color, "hair_style": hair_style}, "club_id": "harbor", "youth_team_id": "harbor-u19", "attributes": attributes, "potential": 82, "dynamic_potential": 82, "xp": 0, "level": 1, "skill_points": 0, "fitness": 100.0, "sharpness": 60.0, "morale": 65.0, "coach_trust": 35.0, "reputation": 10.0, "poor_form_streak": 0, "long_term_load": 25.0, "next_match_injury_risk_multiplier": 1.0, "personality": {"professionalism": 50.0, "team_orientation": 50.0, "match_mentality": 50.0, "ambition": 50.0}, "relationships": {"leader": 50.0, "partner": 50.0, "rival": 50.0}, "injury_days": 0, "training_focus": "technical", "contract_years": 3},
		"coach_style": "strict",
		"world": world,
		"finances": _default_finances(),
		"season": 2027,
		"day": 0,
		"season_day": 0,
		"clubs": clubs,
		"league_teams": league_teams,
		"standings": standings,
		"head_to_head": {},
		"fixtures": _create_league_fixtures(league_teams),
		"youth_teams": _create_youth_teams(clubs),
		"youth_standings": {},
		"youth_head_to_head": {},
		"youth_fixtures": [],
		"cup_round": 0,
		"cup_teams": _cup_team_order(league_teams),
		"cup_fixtures": [],
		"pending_fixture": {},
		"pending_event": {},
		"event_state": {"cooldown_until_day": {}, "season_counts": {}},
		"career_stats": {"appearances": 0, "starts": 0, "minutes": 0, "goals": 0, "assists": 0, "successful_passes": 0, "interceptions": 0, "dribble_moves": 0, "rating_total": 0.0, "training_sessions": 0, "injuries": 0, "trophies": 0, "youth_trophies": 0, "international_caps": 0},
		"scorers": {},
		"history": [],
		"transfer_log": [],
		"loan": {},
		"seed": 734921
	}
	for league_id in [0, 1]:
		for club_id in league_teams[str(league_id)]:
			state["youth_standings"][str(club_id)] = _empty_standing()
	state["youth_fixtures"] = _create_youth_fixtures(league_teams)
	return state

static func _world_for_country(country_code: String) -> Dictionary:
	var world: Dictionary = COUNTRY_WORLD_DATA.get(country_code, COUNTRY_WORLD_DATA["ENG"]).duplicate(true)
	world["country_code"] = country_code if country_code in VALID_COUNTRIES else "ENG"
	world["country_name"] = COUNTRY_NAMES.get(country_code, "England")
	return world

static func _clubs_for_country(country_code: String) -> Array:
	var code := country_code if country_code in VALID_COUNTRIES else "ENG"
	var clubs: Array = []
	var divisions: Array = COUNTRY_CLUB_NAMES[code]
	var world_data: Dictionary = COUNTRY_WORLD_DATA[code]
	for league_id in [0, 1]:
		var templates: Array = []
		for template in CLUBS:
			if int(template.league) == league_id:
				templates.append(template)
		var names: Array = divisions[league_id]
		for index in range(names.size()):
			var club: Dictionary
			if index < templates.size():
				club = templates[index].duplicate(true)
			else:
				club = {
					"id": "%s-l%d-%02d" % [code.to_lower(), league_id, index + 1],
					"league": league_id,
					"attack": 54 + (index * 7 + league_id * 3) % 17,
					"midfield": 54 + (index * 11 + league_id * 5) % 17,
					"defense": 54 + (index * 13 + league_id * 7) % 17
				}
			club["name"] = str(names[index])
			club["country_code"] = code
			club["roster_season"] = str(world_data.roster_season)
			club["name_source"] = str(world_data.club_sources[league_id])
			club["ratings_source"] = "prototype_simulation"
			club["academy_rating"] = 58 + ((league_id * names.size() + index) * 7 % 23)
			club["youth_team_id"] = "%s-u19" % club.id
			clubs.append(club)
	return clubs

static func _cup_team_order(league_teams: Dictionary) -> Array:
	var teams: Array = []
	for league_id in [0, 1]:
		teams.append_array(league_teams.get(str(league_id), []))
	return teams

static func _create_youth_teams(clubs: Array) -> Array:
	var teams: Array = []
	for club in clubs:
		teams.append({
			"id": str(club.id) + "-u19",
			"name": str(club.name) + " U19",
			"parent_club_id": str(club.id),
			"country_code": str(club.get("country_code", "ENG")),
			"academy_rating": int(club.get("academy_rating", 60)),
			"competition_id": "u19-league-%d" % int(club.league)
		})
	return teams

static func _create_youth_fixtures(league_teams: Dictionary) -> Array:
	var fixtures: Array = []
	for league_id in [0, 1]:
		var rotation: Array = league_teams[str(league_id)].duplicate()
		var team_count := rotation.size()
		if team_count < 2 or team_count % 2 != 0:
			continue
		var first_half: Array = []
		for round_index in range(team_count - 1):
			for pair_index in range(team_count / 2):
				var home_id: String = rotation[pair_index]
				var away_id: String = rotation[team_count - 1 - pair_index]
				if round_index % 2 == 1:
					var swap := home_id
					home_id = away_id
					away_id = swap
				first_half.append({"id": "U19-L%d-R%d-M%d" % [league_id, round_index, pair_index], "competition": "youth_league", "league_id": league_id, "round": round_index, "date_day": 3 + league_id + round_index * 7, "home": home_id, "away": away_id, "played": false, "home_goals": -1, "away_goals": -1})
			var last: String = rotation.pop_back()
			rotation.insert(1, last)
		fixtures.append_array(first_half)
		for fixture in first_half:
			fixtures.append({"id": "%s-return" % fixture.id, "competition": "youth_league", "league_id": league_id, "round": int(fixture.round) + team_count - 1, "date_day": int(fixture.date_day) + (team_count - 1) * 7, "home": fixture.away, "away": fixture.home, "played": false, "home_goals": -1, "away_goals": -1, "source": fixture.id})
	return fixtures

static func _empty_standing() -> Dictionary:
	return {"played": 0, "won": 0, "drawn": 0, "lost": 0, "gf": 0, "ga": 0, "gd": 0, "points": 0}

static func _fixture_result_key(fixture: Dictionary) -> String:
	return "%s|%d|%s|%s" % [str(fixture.get("competition", "")), int(fixture.get("league_id", -1)), str(fixture.get("home", "")), str(fixture.get("away", ""))]

static func _expand_fixture_schedule(state: Dictionary, fixtures: Array, previous_fixtures: Array) -> Array:
	var played_results := {}
	for previous in previous_fixtures:
		if previous.get("played", false):
			played_results[_fixture_result_key(previous)] = previous
	var pending: Dictionary = state.get("pending_fixture", {})
	var season_day := int(state.get("season_day", 0))
	for fixture in fixtures:
		var key := _fixture_result_key(fixture)
		if not pending.is_empty() and _fixture_result_key(pending) == key:
			fixture["id"] = str(pending.get("id", fixture.id))
			fixture["date_day"] = int(pending.get("date_day", fixture.date_day))
			fixture["round"] = int(pending.get("round", fixture.round))
			continue
		if played_results.has(key):
			var previous: Dictionary = played_results[key]
			fixture["played"] = true
			fixture["home_goals"] = int(previous.get("home_goals", -1))
			fixture["away_goals"] = int(previous.get("away_goals", -1))
			fixture["date_day"] = int(previous.get("date_day", fixture.date_day))
		elif int(fixture.date_day) < season_day:
			var result := simulate_fixture(state, fixture)
			_apply_fixture_result(state, fixture, result.home, result.away, result.scorers)
	return fixtures

static func _normalise_loaded_state(state: Dictionary) -> Dictionary:
	var source_schema_version := int(state.get("schema_version", 0))
	if state.has("league_teams"):
		var leagues: Dictionary = state["league_teams"]
		if leagues.has(0): leagues["0"] = leagues[0]
		if leagues.has(1): leagues["1"] = leagues[1]
		leagues.erase(0)
		leagues.erase(1)
		state["league_teams"] = leagues
	for key in ["head_to_head", "pending_fixture", "pending_event", "standings", "career_stats"]:
		if not state.has(key): state[key] = {}
	if not state.has("history"): state["history"] = []
	if not state.has("transfer_log"): state["transfer_log"] = []
	if not state.has("loan"): state["loan"] = {}
	if not state.has("scorers"): state["scorers"] = {}
	if not state.has("youth_head_to_head"): state["youth_head_to_head"] = {}
	if not state.has("fixtures"): state["fixtures"] = []
	if not state.has("youth_fixtures"): state["youth_fixtures"] = []
	var finances: Dictionary = state.get("finances", {})
	var finance_defaults := _default_finances()
	for key in finance_defaults:
		if not finances.has(key): finances[key] = finance_defaults[key]
	state["finances"] = finances
	if not state["career_stats"].has("youth_trophies"):
		state["career_stats"]["youth_trophies"] = 0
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
	if not player.has("contract_years"): player["contract_years"] = 1
	if str(player.get("nationality", "ENG")) not in VALID_COUNTRIES: player["nationality"] = "ENG"
	if str(player.get("starting_country", "ENG")) not in VALID_COUNTRIES: player["starting_country"] = "ENG"
	if str(player.get("position", "Forward")) not in VALID_POSITIONS: player["position"] = "Forward"
	if str(player.get("preferred_foot", "Right")) not in VALID_FEET: player["preferred_foot"] = "Right"
	var appearance_value: Variant = player.get("appearance", {})
	var appearance: Dictionary = appearance_value if appearance_value is Dictionary else {}
	if str(appearance.get("skin_tone", "")) not in VALID_SKIN_TONES: appearance["skin_tone"] = VALID_SKIN_TONES[1]
	if str(appearance.get("hair_color", "")) not in VALID_HAIR_COLORS: appearance["hair_color"] = VALID_HAIR_COLORS[0]
	if str(appearance.get("hair_style", "")) not in VALID_HAIR_STYLES: appearance["hair_style"] = "short"
	player["appearance"] = appearance
	if not finances.has("personal_coach_level"): finances["personal_coach_level"] = 0
	if not finances.has("personal_coach_weekly_eur"): finances["personal_coach_weekly_eur"] = 0
	state["player"] = player
	var country_code := str(player.get("starting_country", "ENG"))
	state["world"] = _world_for_country(country_code)
	var country_clubs := _clubs_for_country(country_code)
	var previous_fixtures: Array = state.get("fixtures", []).duplicate(true)
	var previous_youth_fixtures: Array = state.get("youth_fixtures", []).duplicate(true)
	var saved_clubs: Array = state.get("clubs", CLUBS).duplicate(true)
	var club_indices := {}
	for index in range(saved_clubs.size()):
		club_indices[str(saved_clubs[index].get("id", ""))] = index
	var roster_expanded := false
	for country_club in country_clubs:
		var club_id := str(country_club.id)
		if not club_indices.has(club_id):
			club_indices[club_id] = saved_clubs.size()
			saved_clubs.append(country_club.duplicate(true))
			roster_expanded = true
		var saved_club: Dictionary = saved_clubs[int(club_indices[club_id])]
		saved_club["name"] = country_club.name
		saved_club["country_code"] = country_code
		saved_club["roster_season"] = country_club.roster_season
		saved_club["name_source"] = country_club.name_source
		saved_club["ratings_source"] = country_club.ratings_source
		saved_club["academy_rating"] = country_club.academy_rating
		saved_club["youth_team_id"] = country_club.youth_team_id
	var league_teams: Dictionary = state.get("league_teams", {"0": [], "1": []})
	for league_id in [0, 1]:
		var key := str(league_id)
		if not league_teams.has(key):
			league_teams[key] = []
	for club in saved_clubs:
		var club_id := str(club.id)
		var found := false
		for league_id in [0, 1]:
			if club_id in league_teams[str(league_id)]:
				found = true
		if not found:
			league_teams[str(int(club.get("league", 0)))].append(club_id)
	state["league_teams"] = league_teams
	state["clubs"] = saved_clubs
	for club in saved_clubs:
		if not state["standings"].has(str(club.id)):
			state["standings"][str(club.id)] = _empty_standing()
	if roster_expanded:
		state["fixtures"] = _expand_fixture_schedule(state, _create_league_fixtures(league_teams), previous_fixtures)
		if int(state.get("cup_round", 0)) == 0 and int(state.get("season_day", 0)) < CUP_DAYS[0]:
			state["cup_teams"] = _cup_team_order(league_teams)
	if str(state["pending_event"].get("type", "")) == "transfer_offer":
		_prepare_transfer(state.finances, state.pending_event)
		for saved_club in saved_clubs:
			if str(saved_club.id) == str(state["pending_event"].get("club_id", "")):
				state["pending_event"]["club_name"] = str(saved_club.name)
				break
	elif str(state["pending_event"].get("type", "")) == "international_callup":
		state["pending_event"]["team"] = national_team_name(player)
	player["youth_team_id"] = "%s-u19" % str(player.get("club_id", "harbor"))
	state["player"] = player
	state["youth_teams"] = _create_youth_teams(saved_clubs)
	var youth_standings: Dictionary = state.get("youth_standings", {})
	if source_schema_version < 6 or not state.has("youth_fixtures"):
		state["youth_standings"] = {}
		state["youth_head_to_head"] = {}
		for league_id in [0, 1]:
			for club_id in state["league_teams"][str(league_id)]:
				state["youth_standings"][str(club_id)] = _empty_standing()
		state["youth_fixtures"] = _create_youth_fixtures(state["league_teams"])
		for youth_fixture in state["youth_fixtures"]:
			if int(youth_fixture.date_day) >= int(state.get("season_day", 0)):
				continue
			var youth_result := simulate_fixture(state, youth_fixture)
			_apply_fixture_result(state, youth_fixture, youth_result.home, youth_result.away, youth_result.scorers)
	elif roster_expanded:
		for league_id in [0, 1]:
			for club_id in state["league_teams"][str(league_id)]:
				if not youth_standings.has(str(club_id)):
					youth_standings[str(club_id)] = _empty_standing()
		state["youth_standings"] = youth_standings
		state["youth_fixtures"] = _expand_fixture_schedule(state, _create_youth_fixtures(league_teams), previous_youth_fixtures)
	elif not state.has("youth_standings"):
		state["youth_standings"] = {}
		for league_id in [0, 1]:
			for club_id in state["league_teams"][str(league_id)]:
				state["youth_standings"][str(club_id)] = _empty_standing()
	if not state.has("coach_style"): state["coach_style"] = "strict"
	var event_state: Dictionary = state.get("event_state", {})
	if not event_state.has("cooldown_until_day"): event_state["cooldown_until_day"] = {}
	if not event_state.has("season_counts"): event_state["season_counts"] = {}
	state["event_state"] = event_state
	state["schema_version"] = 7
	_offer_expiring_contract(state)
	return state

static func _default_finances() -> Dictionary:
	return {
		"currency": "EUR",
		"balance_eur": 2500,
		"weekly_gross_wage_eur": 1600,
		"tax_rate": 0.35,
		"sponsor_weekly_eur": 0,
		"sponsor_contract": {},
		"pending_performance_bonus_eur": 0,
		"conservative_principal_eur": 0,
		"aggressive_principal_eur": 0,
		"physio_level": 0,
		"personal_coach_level": 0,
		"personal_coach_weekly_eur": 0,
		"professional_team_weekly_eur": 0,
		"living_cost_weekly_eur": 300,
		"agent_level": 1,
		"agent_until_day": 0,
		"last_net_wage_eur": 1040,
		"last_weekly_expenses_eur": 300,
		"ledger": []
	}

static func _create_league_fixtures(league_teams: Dictionary) -> Array:
	var fixtures: Array = []
	for league_id in [0, 1]:
		var rotation: Array = league_teams[str(league_id)].duplicate()
		var team_count := rotation.size()
		if team_count < 2 or team_count % 2 != 0:
			continue
		var first_half: Array = []
		for round_index in range(team_count - 1):
			for pair_index in range(team_count / 2):
				var home_id: String = rotation[pair_index]
				var away_id: String = rotation[team_count - 1 - pair_index]
				if round_index % 2 == 1:
					var swap := home_id
					home_id = away_id
					away_id = swap
				first_half.append({"id": "L%d-R%d-M%d" % [league_id, round_index, pair_index], "competition": "league", "league_id": league_id, "round": round_index, "date_day": 6 + round_index * 7, "home": home_id, "away": away_id, "played": false, "home_goals": -1, "away_goals": -1})
			var last: String = rotation.pop_back()
			rotation.insert(1, last)
		fixtures.append_array(first_half)
		for fixture in first_half:
			fixtures.append({"id": "%s-return" % fixture.id, "competition": "league", "league_id": league_id, "round": int(fixture.round) + team_count - 1, "date_day": int(fixture.date_day) + (team_count - 1) * 7, "home": fixture.away, "away": fixture.home, "played": false, "home_goals": -1, "away_goals": -1, "source": fixture.id})
	return fixtures

static func advance_one_day(state: Dictionary) -> void:
	_offer_expiring_contract(state)
	if not state["pending_event"].is_empty() or not state["pending_fixture"].is_empty():
		return
	state["day"] = int(state["day"]) + 1
	var finances: Dictionary = state.finances
	if int(finances.agent_level) == 2 and int(finances.agent_until_day) > 0 and int(state.day) >= int(finances.agent_until_day):
		finances.agent_level = 1
		finances.agent_until_day = 0
	state["season_day"] = int(state["season_day"]) + 1
	var player: Dictionary = state["player"]
	player["injury_days"] = maxi(0, int(player["injury_days"]) - 1)
	var focus: String = player["training_focus"]
	var training_day := int(state["day"]) % 7 == 0
	var physio_level := clampi(int(state["finances"]["physio_level"]), 0, PHYSIO_RECOVERY_BONUS.size() - 1)
	var coach_level := clampi(int(state["finances"]["personal_coach_level"]), 0, COACH_WEEKLY_COSTS.size() - 1)
	var recovery_multiplier: float = 1.0 + float(PHYSIO_RECOVERY_BONUS[physio_level])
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
	# Reserve the playable fixture for knockout games, then senior league, then U19.
	_process_cup_day(state)
	_process_league_fixtures(state)
	_process_youth_fixtures(state)
	_process_calendar_events(state)
	if int(state["season_day"]) >= 365 and state["pending_fixture"].is_empty() and state["pending_event"].is_empty():
		_finish_season(state)

const AGENT_ANNUAL_FEE := 20000
const AGENT_REPUTATION := 25

static func hire_professional_agent(state: Dictionary) -> bool:
	var finances: Dictionary = state.finances
	if int(finances.agent_level) != 1 or float(state.player.reputation) < AGENT_REPUTATION:
		return false
	if int(finances.balance_eur) < AGENT_ANNUAL_FEE:
		return false
	finances.balance_eur = int(finances.balance_eur) - AGENT_ANNUAL_FEE
	finances.agent_level = 2
	finances.agent_until_day = int(state.day) + 365
	_append_finance_entry(finances, {"date": date_label(state), "type": "agent_fee", "amount_eur": -AGENT_ANNUAL_FEE})
	return true

const SPONSORS := {
	"local": {"title": "社區體育用品店", "reputation": 10, "weekly": 200, "target": 4, "bonus": 500, "weeks": 13},
	"kit": {"title": "全國球鞋品牌", "reputation": 25, "weekly": 450, "target": 8, "bonus": 2400, "weeks": 26}
}

static func sponsor_offers(state: Dictionary) -> Array:
	var finances: Dictionary = state.finances
	var level := clampi(int(finances.agent_level), 0, 3)
	if level == 0 or not finances.sponsor_contract.is_empty() or int(finances.sponsor_weekly_eur) > 0:
		return []
	var multiplier: float = [0.0, 1.0, 1.25, 1.65][level]
	var commission: int = [0, 8, 12, 18][level]
	var offers := []
	for id in SPONSORS:
		var terms: Dictionary = SPONSORS[id].duplicate()
		terms["id"] = id
		terms["eligible"] = float(state.player.reputation) >= int(terms.reputation)
		terms["commission"] = commission
		terms["weekly"] = roundi(terms.weekly * multiplier * (1.0 - commission / 100.0))
		terms["bonus"] = roundi(terms.bonus * multiplier * (1.0 - commission / 100.0))
		offers.append(terms)
	return offers

static func sign_sponsor(state: Dictionary, id: String) -> bool:
	for terms in sponsor_offers(state):
		if terms.id == id and terms.eligible:
			terms["appearances"] = 0
			state.finances.sponsor_contract = terms
			state.finances.sponsor_weekly_eur = terms.weekly
			return true
	return false

static func weekly_forecast(finances: Dictionary, setup_cost: int = 0, added_weekly_cost: int = 0) -> Dictionary:
	var gross_wage := maxi(0, int(finances["weekly_gross_wage_eur"]))
	var tax := roundi(float(gross_wage) * clampf(float(finances["tax_rate"]), 0.0, 0.7))
	var net_wage := gross_wage - tax
	var sponsor := maxi(0, int(finances["sponsor_weekly_eur"]))
	var contract: Dictionary = finances.sponsor_contract
	var weeks_left := int(contract.get("weeks", 0))
	var sponsor_bonus := 0
	if weeks_left % 13 == 1 and int(contract.appearances) >= int(contract.target):
		sponsor_bonus = int(contract.bonus)
	var bonus := maxi(0, int(finances["pending_performance_bonus_eur"]))
	var expenses := maxi(0, int(finances["living_cost_weekly_eur"])) + maxi(0, int(finances["professional_team_weekly_eur"])) + maxi(0, int(finances["personal_coach_weekly_eur"]))
	expenses += added_weekly_cost
	var recurring := net_wage + sponsor - expenses
	var cash := int(finances.balance_eur) - setup_cost
	var next_balance := cash + recurring + bonus + sponsor_bonus
	var weeks := -1
	if cash < 0 or next_balance < 0:
		weeks = 0
	elif recurring < 0:
		weeks = floori(float(cash + bonus + sponsor_bonus) / -recurring)
	if weeks_left > 0 and (weeks == -1 or weeks >= weeks_left) and recurring < sponsor:
		var at_expiry := next_balance + (weeks_left - 1) * recurring
		weeks = weeks_left + floori(float(at_expiry) / (sponsor - recurring))
	return {
		"recurring_eur": recurring,
		"next_balance_eur": next_balance,
		"covered_weeks": weeks,
		"amount_eur": recurring + bonus + sponsor_bonus,
		"sponsor_bonus_eur": sponsor_bonus,
		"gross_wage_eur": gross_wage,
		"tax_eur": tax,
		"sponsor_eur": sponsor,
		"performance_bonus_eur": bonus,
		"expenses_eur": expenses
	}

static func _settle_weekly_finances(state: Dictionary) -> void:
	var finances: Dictionary = state["finances"]
	var entry := weekly_forecast(finances)
	finances["balance_eur"] = entry.next_balance_eur
	finances["last_net_wage_eur"] = entry.gross_wage_eur - entry.tax_eur
	finances["last_weekly_expenses_eur"] = entry.expenses_eur
	finances["pending_performance_bonus_eur"] = 0
	var contract: Dictionary = finances.sponsor_contract
	if not contract.is_empty():
		contract.weeks = int(contract.weeks) - 1
		if int(contract.weeks) % 13 == 0:
			contract.appearances = 0
		if contract.weeks == 0:
			finances.sponsor_contract = {}
			finances.sponsor_weekly_eur = 0
	entry["date"] = date_label(state)
	entry["type"] = "weekly_settlement"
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
	var setup_cost: int = int(PHYSIO_SETUP_COSTS[next_level])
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
	var bonus: float = float(COACH_GROWTH_BONUS[level])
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
	var growth_bonus: float = float(COACH_GROWTH_BONUS[coach_level])
	var delta: float = 0.12 * age_factor * fitness_factor * (1.0 + growth_bonus)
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
		var decline: float = (0.2 + float(int(player["age"]) - 30) * 0.045) * (1.0 - float(COACH_DECLINE_REDUCTION[coach_level]))
		for key in PHYSICAL_KEYS:
			attrs[key] = maxf(25.0, float(attrs[key]) - decline)
		for key in TECHNICAL_KEYS:
			attrs[key] = maxf(30.0, float(attrs[key]) - decline * 0.28)
	player["dynamic_potential"] = dynamic_potential
	player["potential"] = maxi(int(player["potential"]), dynamic_potential)
	state["player"] = player

static func _process_league_fixtures(state: Dictionary) -> void:
	_process_fixture_list(state, state.fixtures)

static func _process_youth_fixtures(state: Dictionary) -> void:
	_process_fixture_list(state, state.youth_fixtures)

static func _process_fixture_list(state: Dictionary, fixtures: Array) -> void:
	for fixture in fixtures:
		if fixture.played or int(fixture.date_day) != int(state["season_day"]):
			continue
		if state.pending_fixture.is_empty() and _contains_player(fixture, state):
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
	var bye_count := _cup_bye_count(teams.size())
	var next_round: Array = []
	var match_teams: Array = []
	for index in range(teams.size()):
		if index < bye_count:
			next_round.append(teams[index])
		else:
			match_teams.append(teams[index])
	var cup_fixtures: Array = []
	for index in range(0, match_teams.size(), 2):
		var fixture := {"id": "C%d-M%d" % [round_index, index / 2], "competition": "cup", "round": round_index, "date_day": int(state["season_day"]), "home": match_teams[index], "away": match_teams[index + 1], "played": false}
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
			state["history"].append({"date": date_label(state), "competition": competition_name(state, "cup"), "home": fixture.home, "away": fixture.away, "score": "%d-%d" % [result.home, result.away]})
		cup_fixtures.append(fixture)
	state["cup_fixtures"] = cup_fixtures
	state["cup_next_teams"] = next_round
	if state["pending_fixture"].is_empty():
		_finish_cup_round(state)

static func _cup_bye_count(team_count: int) -> int:
	var target_size := 1
	while target_size * 2 < team_count:
		target_size *= 2
	if team_count == target_size:
		return 0
	return 2 * target_size - team_count

static func _finish_cup_round(state: Dictionary) -> void:
	if int(state.cup_round) >= CUP_DAYS.size():
		return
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
	if day in [150, 180] and state.loan.is_empty() and int(state["player"]["dynamic_potential"]) >= 78 and state["pending_fixture"].is_empty():
		var rng := _rng(state)
		if rng.randf() < 0.28:
			var candidate_clubs: Array = []
			for club in state["clubs"]:
				if int(club.league) == 0 and str(club.id) != str(state["player"]["club_id"]):
					candidate_clubs.append(club)
			if not candidate_clubs.is_empty():
				var target_club: Dictionary = candidate_clubs[rng.randi_range(0, candidate_clubs.size() - 1)]
				state["pending_event"] = {"type": "transfer_offer", "club_id": target_club.id, "club_name": target_club.name, "wage": 1200 + int(state["player"]["age"]) * 100, "date": date_label(state)}
				_prepare_transfer(state.finances, state.pending_event)
				state["seed"] = rng.state
				return
	if day % 56 == 40 and day > 40 and float(state["player"]["coach_trust"]) > 55.0:
		state["pending_event"] = {"type": "international_callup", "team": national_team_name(state["player"]), "date": date_label(state)}
		return
	if day % 28 == 13 and float(state["player"]["morale"]) < 55.0:
		state["pending_event"] = {"type": "media", "headline": "Young prospect questioned after recent form", "date": date_label(state)}

const COUNTER_COST := 20

static func _offer_expiring_contract(state: Dictionary) -> void:
	if int(state.player.contract_years) > 0 or not state.pending_event.is_empty() or not state.pending_fixture.is_empty():
		return
	var current := _club_by_id(state, str(state.player.club_id))
	var peers: Array = state.league_teams[str(int(current.league))]
	var index := peers.find(current.id)
	var market := 1200 + int(state.player.age) * 100 + roundi(float(state.player.reputation) * 20.0)
	var renewal := {"type": "contract_expiry", "renewal": true, "club_id": current.id, "club_name": current.name,
		"wage": maxi(market, int(state.finances.weekly_gross_wage_eur)), "date": date_label(state)}
	_prepare_transfer(state.finances, renewal)
	if index >= 0 and peers.size() > 1:
		var rival := _club_by_id(state, str(peers[(index + 1) % peers.size()]))
		var alternative := {"type": "contract_expiry", "renewal": false, "club_id": rival.id, "club_name": rival.name,
			"wage": roundi(market * 1.1), "date": date_label(state)}
		_prepare_transfer(state.finances, alternative)
		renewal["alternative"] = alternative
	state.pending_event = renewal

static func _prepare_transfer(finances: Dictionary, offer: Dictionary) -> void:
	if offer.has("base_wage"):
		return
	var level := clampi(int(finances.agent_level), 0, 3)
	var base := int(offer.wage)
	var patience := int(offer.get("club_patience", 50)) + int([-15, 0, 10, -10][level])
	patience += roundi((float(offer.get("board_satisfaction", 50)) - 50.0) / 5.0)
	offer.base_wage = base
	offer.patience = 0 if offer.get("negotiated", false) else maxi(0, patience)
	offer.ceiling = roundi(base * 1.2 * (1.18 if level == 3 else 1.0))
	offer.commission = [0, 5, 9, 15][level]
	offer.signing_bonus = 0 if level == 0 else base * 2
	offer.years = 3

static func transfer_terms(offer: Dictionary) -> Dictionary:
	var bonus := int(offer.signing_bonus)
	var fee := roundi(bonus * float(offer.commission) / 100.0)
	return {
		"net_bonus": bonus - fee,
		"agent_fee": fee,
		"next_wage": mini(int(offer.ceiling), int(offer.wage) + roundi((float(offer.ceiling) - float(offer.base_wage)) / 2.0)),
		"bonus_raise": int(offer.base_wage) * 6 if bonus > 0 else 0,
		"rounds": floori(float(offer.patience) / COUNTER_COST)
	}

static func can_take_loan(state: Dictionary) -> bool:
	var event: Dictionary = state.pending_event
	return event.get("type") == "transfer_offer" and state.loan.is_empty() and state.pending_fixture.is_empty() \
		and int(state.player.contract_years) > 0 and str(event.club_id) != str(state.player.club_id)

static func _change_club(player: Dictionary, club_id: String, trust: float) -> void:
	player.club_id = club_id
	player.youth_team_id = club_id + "-u19"
	player.coach_trust = trust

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
		"transfer_offer", "contract_expiry":
			if choice == "loan":
				if not can_take_loan(state):
					return
				state.loan = {"parent_id": player.club_id, "parent_trust": player.coach_trust, "start_day": state.day}
				_change_club(player, str(event.club_id), 40.0)
				state.history.append({"date": date_label(state), "event": "loan_start", "from": state.loan.parent_id, "to": player.club_id})
				state.pending_event = {}
				return
			var expired := str(event.type) == "contract_expiry"
			var renewing := expired and bool(event.renewal)
			if expired and choice == "compare" and event.has("alternative"):
				var other: Dictionary = event.alternative
				event.erase("alternative")
				other["alternative"] = event
				state.pending_event = other
				return
			if expired and choice not in ["accept", "negotiate", "bonus", "short"]:
				return
			if choice == "short":
				if not renewing:
					return
				event.wage = state.finances.weekly_gross_wage_eur
				event.signing_bonus = 0
				event.years = 1
			_prepare_transfer(state.finances, event)
			var terms := transfer_terms(event)
			if choice in ["accept", "short"]:
				var old_club := str(player.club_id)
				if not renewing:
					_change_club(player, str(event.club_id), 40.0)
				player.contract_years = int(event.years)
				state.finances.balance_eur = int(state.finances.balance_eur) + int(terms.net_bonus)
				if terms.net_bonus > 0:
					_append_finance_entry(state.finances, {"date": date_label(state), "type": "signing_bonus", "amount_eur": terms.net_bonus, "agent_fee_eur": terms.agent_fee})
				state["finances"]["weekly_gross_wage_eur"] = maxi(0, int(event.wage))
				if not renewing:
					state["transfer_log"].append({"date": date_label(state), "from": old_club, "to": str(event.club_id), "fee": 0 if expired else 250000, "wage": int(event.wage), "years": event.years, "net_bonus": terms.net_bonus, "agent_fee": terms.agent_fee})
				state["history"].append({"date": date_label(state), "event": "renewal" if renewing else "transfer", "club": str(event.club_name), "years": event.years, "wage": event.wage, "net_bonus": terms.net_bonus})
			elif choice in ["negotiate", "bonus"]:
				if terms.rounds <= 0:
					return
				if choice == "negotiate" and terms.next_wage > event.wage:
					event.wage = terms.next_wage
				elif choice == "bonus" and terms.bonus_raise > 0:
					event.signing_bonus = int(event.signing_bonus) + int(terms.bonus_raise)
				else:
					return
				event.patience = int(event.patience) - COUNTER_COST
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
	var home_attack := float(home.attack)
	var away_attack := float(away.attack)
	var home_defense := float(home.defense)
	var away_defense := float(away.defense)
	if str(fixture.get("competition", "")) == "youth_league":
		home_attack = lerpf(home_attack, float(home.get("academy_rating", 60)), 0.65)
		away_attack = lerpf(away_attack, float(away.get("academy_rating", 60)), 0.65)
		home_defense = lerpf(home_defense, float(home.get("academy_rating", 60)), 0.45)
		away_defense = lerpf(away_defense, float(away.get("academy_rating", 60)), 0.45)
	var home_lambda := clampf(1.22 + (home_attack - away_defense) * 0.035 + 0.18, 0.2, 3.4)
	var away_lambda := clampf(1.02 + (away_attack - home_defense) * 0.035, 0.2, 3.2)
	var rng := _rng(state)
	var home_goals := _poisson(rng, home_lambda)
	var away_goals := _poisson(rng, away_lambda)
	var scorer_lines := {"home": _make_scorer_lines(rng, str(home.id), home_goals), "away": _make_scorer_lines(rng, str(away.id), away_goals)}
	state["seed"] = rng.state
	return {"home": home_goals, "away": away_goals, "scorers": scorer_lines}

static func selection_forecast(state: Dictionary, fixture: Dictionary) -> Dictionary:
	if int(state.player.injury_days) > 0:
		return {"role": "injured", "minutes": 0, "score": -INF}
	if str(fixture.get("competition", "")) == "youth_league" and int(state.player.age) >= 19:
		return {"role": "ineligible", "minutes": 0, "score": -INF}
	var club := _club_by_id(state, str(state.player.club_id))
	var position := str(state.player.position)
	var strength: float = float(club.attack) if position == "Forward" else (float(club.midfield) if position == "Midfielder" else float(club.defense))
	if str(fixture.get("competition", "")) == "youth_league":
		strength -= 8.0
	var trust: float = float(state.player.coach_trust)
	var fitness: float = float(state.player.fitness)
	var sharpness: float = float(state.player.sharpness)
	var score := (trust - 50.0) * 0.12 + (float(player_overall(state)) - strength) * 0.65
	score += (fitness - 70.0) * 0.05 + (sharpness - 60.0) * 0.04
	var coach_style := str(state.get("coach_style", "strict"))
	if coach_style == "strict" and trust < 50.0:
		score -= 2.0
	elif coach_style == "attacking":
		score += 1.5 if position == "Forward" else (0.75 if position == "Midfielder" else -0.5)
	if coach_style == "youth" and int(state.player.age) < 20:
		score += 3.0
	var role := "starter" if score >= 3.5 else ("substitute" if score >= -4.0 else "unused")
	var minutes := clampi(roundi(75.0 + score * 2.0), 60, 90) if role == "starter" else (clampi(roundi(22.0 + score * 1.5), 10, 35) if role == "substitute" else 0)
	return {"role": role, "minutes": minutes, "score": snappedf(score, 0.1), "position_strength": snappedf(strength, 0.1), "coach_style": coach_style}

static func apply_manager_simulation(state: Dictionary, fixture: Dictionary, home_goals: int, away_goals: int, scorer_lines: Dictionary) -> Dictionary:
	var selection := selection_forecast(state, fixture)
	var club_id := str(state.player.club_id)
	var is_home := str(fixture.home) == club_id
	var goals_for := home_goals if is_home else away_goals
	var goals_against := away_goals if is_home else home_goals
	var minutes := int(selection.minutes)
	var rating := 6.0
	if minutes > 0:
		rating = clampf(6.1 + clampf(float(goals_for - goals_against), -3.0, 3.0) * 0.18 + (float(state.player.coach_trust) - 50.0) * 0.006 + (float(player_overall(state)) - float(selection.position_strength)) * 0.018, 4.0, 9.0)
	apply_player_match(state, fixture, goals_for, goals_against, rating, minutes, {"goals": 0, "assists": 0, "background_scorers": scorer_lines, "selection_role": str(selection.role)})
	return selection

static func apply_player_match(state: Dictionary, fixture: Dictionary, goals_for: int, goals_against: int, rating: float, minutes: int, events: Dictionary = {}) -> void:
	if str(fixture.competition) == "league":
		for scheduled_fixture in state["fixtures"]:
			if str(scheduled_fixture.id) == str(fixture.id):
				fixture = scheduled_fixture
				break
	elif str(fixture.competition) == "youth_league":
		for scheduled_youth_fixture in state["youth_fixtures"]:
			if str(scheduled_youth_fixture.id) == str(fixture.id):
				fixture = scheduled_youth_fixture
				break
	elif str(fixture.competition) == "cup":
		for scheduled_cup_fixture in state["cup_fixtures"]:
			if str(scheduled_cup_fixture.id) == str(fixture.id):
				fixture = scheduled_cup_fixture
				break
	if fixture.get("played", false):
		return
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
		var contract: Dictionary = state.finances.sponsor_contract
		if not contract.is_empty():
			contract.appearances = int(contract.appearances) + 1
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
	var fixture_league_id := int(fixture.get("league_id", _club_by_id(state, str(fixture.home)).league))
	state["history"].append({"date": date_label(state), "competition": competition_name(state, str(fixture.competition), fixture_league_id), "score": "%d-%d" % [goals_for, goals_against], "rating": snappedf(rating, 0.1), "minutes": minutes, "selection_role": str(events.get("selection_role", "manual"))})
	if str(fixture.competition) == "cup":
		var winner := str(fixture.home) if home_goals > away_goals else str(fixture.away)
		if home_goals == away_goals:
			winner = str(fixture.home) if int(state.seed) % 2 == 0 else str(fixture.away)
		state["cup_next_teams"].append(winner)
		_process_remaining_cup_games(state)
	_process_calendar_events(state)

static func _process_remaining_cup_games(state: Dictionary) -> void:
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
		state["history"].append({"date": date_label(state), "competition": competition_name(state, "cup"), "home": fixture.home, "away": fixture.away, "score": "%d-%d" % [result.home, result.away]})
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
	var competition := str(fixture.competition)
	if competition in ["league", "youth_league"]:
		var table_key := "standings" if competition == "league" else "youth_standings"
		var home_table: Dictionary = state[table_key][str(fixture.home)]
		var away_table: Dictionary = state[table_key][str(fixture.away)]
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
	var h2h_key := "head_to_head" if competition == "league" else "youth_head_to_head"
	if not state.has(h2h_key): state[h2h_key] = {}
	var home_h2h_key := "%s|%s" % [fixture.home, fixture.away]
	var away_h2h_key := "%s|%s" % [fixture.away, fixture.home]
	state[h2h_key][home_h2h_key] = int(state[h2h_key].get(home_h2h_key, 0)) + (3 if home_goals > away_goals else (1 if home_goals == away_goals else 0))
	state[h2h_key][away_h2h_key] = int(state[h2h_key].get(away_h2h_key, 0)) + (3 if away_goals > home_goals else (1 if home_goals == away_goals else 0))
	if competition in ["league", "youth_league"]:
		_add_scorers(state, scorer_lines)
		var fixture_league_id := int(fixture.get("league_id", _club_by_id(state, str(fixture.home)).league))
		state["history"].append({"date": date_label(state), "competition": competition_name(state, competition, fixture_league_id), "home": fixture.home, "away": fixture.away, "score": "%d-%d" % [home_goals, away_goals]})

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

static func sorted_youth_table(state: Dictionary, league_id: int) -> Array:
	var rows: Array = []
	for club_id in state["league_teams"][str(league_id)]:
		rows.append({"club": _club_by_id(state, str(club_id)), "stats": state["youth_standings"].get(str(club_id), _empty_standing())})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var x: Dictionary = a.stats
		var y: Dictionary = b.stats
		if int(x.points) != int(y.points): return int(x.points) > int(y.points)
		if int(x.gd) != int(y.gd): return int(x.gd) > int(y.gd)
		if int(x.gf) != int(y.gf): return int(x.gf) > int(y.gf)
		var ab := int(state["youth_head_to_head"].get("%s|%s" % [a.club.id, b.club.id], 0))
		var ba := int(state["youth_head_to_head"].get("%s|%s" % [b.club.id, a.club.id], 0))
		return ab > ba
	)
	return rows

static func league_name(state: Dictionary, league_id: int) -> String:
	var names: Array = state.get("world", {}).get("league_names", ["頂級聯賽", "次級聯賽"])
	return str(names[clampi(league_id, 0, names.size() - 1)]) if not names.is_empty() else "聯賽"

static func youth_league_name(state: Dictionary, league_id: int) -> String:
	var names: Array = state.get("world", {}).get("youth_league_names", ["U19 頂級青訓聯賽", "U19 次級青訓聯賽"])
	return str(names[clampi(league_id, 0, names.size() - 1)]) if not names.is_empty() else "U19 青訓聯賽"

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
	var home_name := fixture_team_name(state, fixture, str(fixture.home))
	var away_name := fixture_team_name(state, fixture, str(fixture.away))
	var league_id := int(fixture.get("league_id", _club_by_id(state, str(fixture.home)).league))
	return "%s  %s%s  ·  %s vs %s" % [competition_name(state, str(fixture.competition), league_id), date_label(state, day_offset), round_text, home_name, away_name]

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
	for league_id in [0, 1]:
		var youth_table := sorted_youth_table(state, league_id)
		if not youth_table.is_empty():
			var champion_id := str(youth_table[0].club.id)
			state["history"].append({"date": date_label(state), "event": "youth_league_final", "competition": youth_league_name(state, league_id), "champion": champion_id})
			if champion_id == str(state["player"]["club_id"]) and int(state["player"].get("age", 17)) < 19:
				state["career_stats"]["youth_trophies"] = int(state["career_stats"].get("youth_trophies", 0)) + 1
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
	# Award honours to the playing club, then negotiate with the parent club.
	if not state.loan.is_empty():
		state.history.append({"date": date_label(state), "event": "loan_return", "from": state.player.club_id, "to": state.loan.parent_id})
		_change_club(state.player, str(state.loan.parent_id), float(state.loan.parent_trust))
		state.loan = {}
	state["season"] = int(state["season"]) + 1
	state["season_day"] = 0
	state["event_state"]["season_counts"] = {}
	state["cup_round"] = 0
	state["cup_fixtures"] = []
	state["cup_next_teams"] = []
	state["scorers"] = {}
	state["cup_teams"] = _cup_team_order(state["league_teams"])
	state["fixtures"] = _create_league_fixtures(state["league_teams"])
	state["youth_teams"] = _create_youth_teams(state["clubs"])
	state["youth_fixtures"] = _create_youth_fixtures(state["league_teams"])
	state["youth_standings"] = {}
	state["youth_head_to_head"] = {}
	for league_id in [0, 1]:
		for youth_club_id in state["league_teams"][str(league_id)]:
			state["youth_standings"][str(youth_club_id)] = _empty_standing()
	state["player"]["contract_years"] = maxi(0, int(state["player"]["contract_years"]) - 1)
	_offer_expiring_contract(state)
	state["standings"] = {}
	state["head_to_head"] = {}
	for club in state["clubs"]:
		state["standings"][club.id] = {"played": 0, "won": 0, "drawn": 0, "lost": 0, "gf": 0, "ga": 0, "gd": 0, "points": 0}

static func _contains_player(fixture: Dictionary, state: Dictionary) -> bool:
	if str(fixture.get("competition", "")) == "youth_league" and int(state["player"].get("age", 17)) >= 19:
		return false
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

static func national_team_name(player: Dictionary) -> String:
	var age := int(player.get("age", 17))
	var age_group := "U19" if age < 19 else ("U21" if age < 21 else "Senior")
	var country := str(COUNTRY_NAMES.get(str(player.get("nationality", "ENG")), "England"))
	return "%s %s" % [country, age_group] if age_group != "Senior" else country

static func fixture_team_name(state: Dictionary, fixture: Dictionary, club_id: String) -> String:
	var club_name := str(_club_by_id(state, club_id).name)
	if str(fixture.competition) == "youth_league":
		return club_name + " U19"
	return club_name

static func competition_name(state: Dictionary, competition: String, league_id: int = 0) -> String:
	match competition:
		"league": return league_name(state, league_id)
		"youth_league": return youth_league_name(state, league_id)
		"cup": return str(state.get("world", {}).get("cup_name", "National Cup"))
	return competition
