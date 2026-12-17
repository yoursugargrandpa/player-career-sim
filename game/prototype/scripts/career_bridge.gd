extends Node
## The only interface the match scene needs to know about the career layer.

const CareerEngine = preload("res://scripts/career_engine.gd")
const SAVE_PATH := "user://career_save.json"
const CAREER_SCENE := "res://scenes/career.tscn"

var state: Dictionary = {}
var active_fixture: Dictionary = {}
var active_match := false
var match_result_recorded := false

func _ready() -> void:
	load_career()

func has_career() -> bool:
	return not state.is_empty()

func new_career(player_name: String, profile: Dictionary = {}) -> void:
	state = CareerEngine.create_career(player_name, profile)
	active_fixture = {}
	active_match = false
	match_result_recorded = false
	save_career()

func load_career() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		state = {}
		return false
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		state = {}
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary or int(parsed.get("schema_version", 0)) not in [1, 2, 3, 4, 5, 6, 7]:
		state = {}
		return false
	state = CareerEngine._normalise_loaded_state(parsed)
	return true

func save_career() -> bool:
	if state.is_empty():
		return false
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("Career save could not be opened: " + str(FileAccess.get_open_error()))
		return false
	file.store_string(JSON.stringify(state, "\t"))
	file.flush()
	return true

func advance_to_event() -> int:
	if state.is_empty():
		return 0
	var days := CareerEngine.advance_to_next_event(state, 14)
	save_career()
	return days

func advance_day() -> void:
	if state.is_empty():
		return
	CareerEngine.advance_one_day(state)
	save_career()

func set_training_focus(focus: String) -> void:
	if state.is_empty() or focus not in ["technical", "physical", "rest", "mental"]:
		return
	state["player"]["training_focus"] = focus
	save_career()

func invest(investment_type: String) -> bool:
	if state.is_empty() or not CareerEngine.invest(state, investment_type):
		return false
	save_career()
	return true

func divest(investment_type: String) -> int:
	if state.is_empty():
		return 0
	var proceeds := CareerEngine.divest(state, investment_type)
	if proceeds > 0:
		save_career()
	return proceeds

func upgrade_physio() -> bool:
	if state.is_empty() or not CareerEngine.upgrade_physio(state):
		return false
	save_career()
	return true

func upgrade_personal_coach() -> bool:
	if state.is_empty() or not CareerEngine.upgrade_personal_coach(state):
		return false
	save_career()
	return true

func spend_skill_point(attribute: String) -> bool:
	if state.is_empty() or attribute not in CareerEngine.ATTRIBUTE_KEYS:
		return false
	var player: Dictionary = state["player"]
	if int(player.skill_points) <= 0:
		return false
	var attributes: Dictionary = player["attributes"]
	if int(attributes.get(attribute, 99)) >= 99:
		return false
	attributes[attribute] = int(attributes[attribute]) + 1
	player["skill_points"] = int(player.skill_points) - 1
	state["player"] = player
	save_career()
	return true

func resolve_event(choice: String) -> void:
	if state.is_empty():
		return
	CareerEngine.resolve_event(state, choice)
	save_career()

func prepare_match() -> Dictionary:
	if state.is_empty() or state["pending_fixture"].is_empty():
		return {}
	active_fixture = state["pending_fixture"].duplicate(true)
	active_match = true
	match_result_recorded = false
	return {"fixture": active_fixture.duplicate(true), "player": state["player"].duplicate(true), "season": int(state["season"]), "date": CareerEngine.date_label(state)}

func match_title() -> String:
	if state.is_empty() or active_fixture.is_empty():
		return "BLUE vs RED"
	var player_club := str(state["player"]["club_id"])
	var home := str(active_fixture.home)
	var away := str(active_fixture.away)
	var first := CareerEngine.fixture_team_name(state, active_fixture, player_club)
	var second := CareerEngine.fixture_team_name(state, active_fixture, away if home == player_club else home)
	var league_id := int(active_fixture.get("league_id", CareerEngine._club_by_id(state, home).league))
	return "%s · %s vs %s" % [CareerEngine.competition_name(state, str(active_fixture.get("competition", "league")), league_id), first, second]

func submit_match_result(goals_for: int, goals_against: int, rating: float, minutes: int, events: Dictionary = {}) -> void:
	if not active_match or match_result_recorded or state.is_empty():
		return
	CareerEngine.apply_player_match(state, active_fixture, goals_for, goals_against, rating, minutes, events)
	active_match = false
	match_result_recorded = true
	save_career()

func simulate_unused_substitute() -> void:
	if state.is_empty() or state["pending_fixture"].is_empty():
		return
	var fixture: Dictionary = state["pending_fixture"]
	var result := CareerEngine.simulate_fixture(state, fixture)
	var club_id := str(state["player"]["club_id"])
	var for_goals: int = result.home if str(fixture.home) == club_id else result.away
	var against_goals: int = result.away if str(fixture.home) == club_id else result.home
	CareerEngine.apply_player_match(state, fixture, for_goals, against_goals, 6.0, 0, {"background_scorers": result.scorers})
	save_career()

func match_player_attributes() -> Dictionary:
	if state.is_empty():
		return {}
	return state["player"]["attributes"].duplicate(true)

func match_player_preferred_foot() -> String:
	if state.is_empty():
		return "Right"
	return str(state["player"].get("preferred_foot", "Right"))

func return_to_career() -> void:
	active_match = false
	get_tree().change_scene_to_file(CAREER_SCENE)

func _club_name(club_id: String) -> String:
	for club in state.get("clubs", []):
		if str(club.id) == club_id:
			return str(club.name)
	return club_id
