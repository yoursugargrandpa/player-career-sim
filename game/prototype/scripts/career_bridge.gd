extends Node
## The only interface the match scene needs to know about the career layer.

const CareerEngine = preload("res://scripts/career_engine.gd")
const SAVE_PATH := "user://career_save.json"
const CAREER_SCENE := "res://scenes/career.tscn"

var state: Dictionary = {}
var active_fixture: Dictionary = {}
var active_match := false
var match_result_recorded := false
var save_path := SAVE_PATH
var save_notice := ""
var save_failed := false
var _primary_valid := false
var _write_blocked := false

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

func _read_snapshot(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		return {}
	var data: Dictionary = json.data
	var version: Variant = data.get("schema_version")
	if not (version is float or version is int):
		return {}
	if version != int(version) or int(version) not in [1, 2, 3, 4, 5, 6, 7]:
		_write_blocked = true
		return {}
	if not data.get("player") is Dictionary or not data.player.get("attributes") is Dictionary:
		return {}
	if not data.player.has_all(["name", "age", "club_id"]) or not data.has_all(["season", "day", "season_day"]):
		return {}
	for key in ["league_teams", "standings", "finances", "career_stats", "pending_fixture", "pending_event"]:
		if data.has(key) and not data[key] is Dictionary:
			return {}
	for key in ["clubs", "fixtures", "youth_fixtures", "history"]:
		if data.has(key) and not data[key] is Array:
			return {}
	return data

func load_career() -> bool:
	_primary_valid = false
	_write_blocked = false
	save_notice = ""
	save_failed = false
	for path in [save_path, save_path + ".bak"]:
		if not FileAccess.file_exists(path):
			continue
		var snapshot := _read_snapshot(path)
		if _write_blocked:
			save_notice = "存檔版本不相容，已停止寫入以保留原檔。"
			save_failed = true
			return false
		if snapshot.is_empty():
			continue
		state = CareerEngine._normalise_loaded_state(snapshot)
		_primary_valid = path == save_path
		if not _primary_valid:
			save_notice = "已從上次成功儲存的備份恢復，請確認生涯進度。"
		return true
	if FileAccess.file_exists(save_path) or FileAccess.file_exists(save_path + ".bak"):
		_write_blocked = true
		save_failed = true
		save_notice = "無法讀取生涯，已保留原檔。請檢查存檔後重試。"
	return false

func save_career() -> bool:
	if state.is_empty() or _write_blocked:
		return false
	save_failed = true
	save_notice = "儲存失敗，最新進度仍在記憶體中。請檢查磁碟空間和寫入權限後重試。"
	var pending := save_path + ".tmp"
	var backup := save_path + ".bak"
	var file := FileAccess.open(pending, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(state, "\t"))
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK or _read_snapshot(pending).is_empty():
		return false
	# Never rotate a damaged primary over a known good recovery copy.
	if _primary_valid and FileAccess.file_exists(save_path):
		if _read_snapshot(save_path).is_empty():
			save_notice = "目前存檔已變更且無法讀取，已保留原檔和備份。"
			return false
		if DirAccess.rename_absolute(save_path, backup) != OK:
			return false
		_primary_valid = false
	if DirAccess.rename_absolute(pending, save_path) != OK:
		return false
	_primary_valid = true
	save_failed = false
	save_notice = ""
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

func hire_professional_agent() -> void:
	if has_career() and CareerEngine.hire_professional_agent(state):
		save_career()

func sign_sponsor(id: String) -> void:
	if has_career() and CareerEngine.sign_sponsor(state, id):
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

func simulate_manager_selected_match() -> void:
	if state.is_empty() or state.pending_fixture.is_empty():
		return
	var fixture: Dictionary = state.pending_fixture
	var result := CareerEngine.simulate_fixture(state, fixture)
	var selection := CareerEngine.apply_manager_simulation(state, fixture, result.home, result.away, result.scorers)
	state.history.back()["manager_selection"] = str(selection.role)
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
