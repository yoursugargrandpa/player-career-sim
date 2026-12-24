extends SceneTree

const Career = preload("res://scripts/career_engine.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var passed := true
	for country in Career.VALID_COUNTRIES:
		if not simulate(country):
			passed = false
	quit(0 if passed else 1)

func simulate(country: String) -> bool:
	var state := Career.create_career("Two Seasons", {"starting_country": country})
	var first_season: int = state.season
	var parent: String = state.player.club_id
	var host: Dictionary = state.clubs[1]
	state.pending_event = {"type": "transfer_offer", "club_id": host.id, "club_name": host.name, "wage": 3000}
	Career.resolve_event(state, "loan")
	if state.player.club_id != host.id:
		return false
	var games := 0
	var renewals := 0
	var next_reload := 60
	var missed := 0
	var titles := 0
	for step in 1000:
		if int(state.season) == first_season + 2:
			break
		if state.finances.sponsor_contract.is_empty():
			if Career.sign_sponsor(state, "local"):
				renewals += 1
		Career.advance_to_next_event(state, mini(14, 365 - int(state.season_day)))
		if int(state.day) >= next_reload:
			state = Career._normalise_loaded_state(JSON.parse_string(JSON.stringify(state)))
			next_reload += 60
		if not state.pending_fixture.is_empty():
			Career.apply_player_match(state, state.pending_fixture, 1, 0, 7.5, 90, {"goals": 1})
			games += 1
		if not state.pending_event.is_empty():
			var event: Dictionary = state.pending_event
			var choice := str(event.choices[0].id) if event.type == "career_choice" else "calm"
			Career.resolve_event(state, choice)
		for schedule in [state.fixtures, state.youth_fixtures]:
			for fixture in schedule:
				if not fixture.played and int(fixture.date_day) <= int(state.season_day):
					if missed < 3:
						print("Missed ", state.day, " ", fixture)
					missed += 1
		if state.season_day >= 365:
			break
	for item in state.history:
		if item.get("event") == "cup_winner":
			titles += 1
	if not state.loan.is_empty() or state.player.club_id != parent:
		return false
	print(country, " day ", state.day, " games ", games, " appearances ", state.career_stats.appearances, " contracts ", renewals, " missed ", missed, " cup winners ", titles)
	return int(state.season) == first_season + 2 and games > 0 and games == state.career_stats.appearances and renewals == 8 and missed == 0 and titles == 2 and state.scorers.is_empty()
