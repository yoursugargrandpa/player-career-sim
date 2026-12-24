extends SceneTree

const Career = preload("res://scripts/career_engine.gd")

var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, detail: String) -> void:
	if not condition:
		failed = true
		push_error(detail)

func set_overall(player: Dictionary, value: int) -> void:
	for key in Career.TECHNICAL_KEYS:
		player.attributes[key] = value
	player.position = "Forward"

func fixture_for(state: Dictionary, competition := "league") -> Dictionary:
	for fixture in state.fixtures:
		if state.player.club_id in [fixture.home, fixture.away] and not fixture.played:
			return fixture
	return {}

func run() -> void:
	var state := Career.create_career("Selection")
	var fixture := fixture_for(state)
	check(not fixture.is_empty(), "No club fixture")
	var low := state.duplicate(true)
	set_overall(low.player, 20)
	low.player.coach_trust = 5
	low.player.fitness = 30
	low.player.sharpness = 10
	check(Career.selection_forecast(low, fixture).role == "unused", "Low form selection")
	var regular := state.duplicate(true)
	set_overall(regular.player, 60)
	regular.player.coach_trust = 50
	regular.player.fitness = 70
	regular.player.sharpness = 60
	check(Career.selection_forecast(regular, fixture).role == "substitute", "Squad player role")
	var star := state.duplicate(true)
	set_overall(star.player, 90)
	star.player.coach_trust = 95
	star.player.fitness = 100
	star.player.sharpness = 100
	check(Career.selection_forecast(star, fixture).role == "starter", "High trust starter")
	var position_club: Dictionary = Career._club_by_id(star, str(star.player.club_id))
	var forward_strength: float = Career.selection_forecast(star, fixture).position_strength
	check(forward_strength == position_club.attack, "Wrong forward baseline")
	star.player.position = "Midfielder"
	check(Career.selection_forecast(star, fixture).position_strength == position_club.midfield, "Wrong midfield baseline")
	star.player.position = "Defender"
	check(Career.selection_forecast(star, fixture).position_strength == position_club.defense, "Wrong defensive baseline")
	star.player.position = "Goalkeeper"
	check(Career.selection_forecast(star, fixture).position_strength == position_club.defense, "Wrong goalkeeper baseline")
	var trusted_score: float = Career.selection_forecast(star, fixture).score
	star.player.coach_trust = 10
	check(Career.selection_forecast(star, fixture).score < trusted_score, "Trust ignored")
	star.player.coach_trust = 95
	trusted_score = Career.selection_forecast(star, fixture).score
	star.player.fitness = 0
	check(Career.selection_forecast(star, fixture).score < trusted_score, "Fitness ignored")
	star.player.injury_days = 3
	check(Career.selection_forecast(star, fixture).role == "injured", "Injury ignored")
	var youth := fixture.duplicate(true)
	youth.competition = "youth_league"
	star.player.injury_days = 0
	star.player.age = 19
	check(Career.selection_forecast(star, youth).role == "ineligible", "Age group ignored")
	star.player.age = 17
	star.player.position = "Forward"
	star.coach_style = "strict"
	var strict_score: float = Career.selection_forecast(star, fixture).score
	star.coach_style = "youth"
	var youth_score: float = Career.selection_forecast(star, fixture).score
	check(youth_score > strict_score, "Coach style did not affect prospects")
	star.coach_style = "attacking"
	var attacking_forward: float = Career.selection_forecast(star, fixture).score
	star.coach_style = "strict"
	var strict_forward: float = Career.selection_forecast(star, fixture).score
	star.player.position = "Defender"
	star.coach_style = "attacking"
	var attacking_defender: float = Career.selection_forecast(star, fixture).score
	star.coach_style = "strict"
	var strict_defender: float = Career.selection_forecast(star, fixture).score
	check(attacking_forward - strict_forward > attacking_defender - strict_defender, "Attacking selection did not favour forward positions")
	regular.pending_fixture = fixture.duplicate(true)
	var result := Career.simulate_fixture(regular, fixture)
	var selection := Career.apply_manager_simulation(regular, fixture, result.home, result.away, result.scorers)
	check(selection.role == "substitute" and selection.minutes in range(10, 36), "Wrong simulated minutes")
	check(regular.career_stats.appearances == 1 and regular.career_stats.starts == 0, "Substitution stats")
	check(regular.career_stats.goals == 0 and regular.career_stats.minutes == selection.minutes, "Team score counted as player goals")
	check(regular.history.back().selection_role == "substitute", "Selection missing from history")
	var unused := low.duplicate(true)
	var unused_fixture := fixture.duplicate(true)
	unused.pending_fixture = unused_fixture
	var unused_result := Career.simulate_fixture(unused, unused_fixture)
	Career.apply_manager_simulation(unused, unused_fixture, unused_result.home, unused_result.away, unused_result.scorers)
	check(unused.career_stats.appearances == 0 and unused.career_stats.minutes == 0, "Unused player received minutes")
	print("Selection finished, failed = ", failed)
	quit(1 if failed else 0)
