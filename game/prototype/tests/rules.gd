extends SceneTree

const Rules = preload("res://scripts/systems/match_rules.gd")
const Tuning = preload("res://scripts/match_tuning.gd")
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, detail: String) -> void:
	if not condition:
		failed = true
		push_error(detail)

func run() -> void:
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	var end := Tuning.FIELD_HALF_LENGTH + Tuning.BALL_RADIUS
	var side := Tuning.FIELD_HALF_WIDTH + Tuning.BALL_RADIUS
	for direction in [-1, 1]:
		var on_line := Vector3(0, 1, direction * (end - 0.001))
		var across := Vector3(0, 1, direction * (end + 0.001))
		check(Rules.is_goal(on_line) == 0 and not Rules.is_out(on_line), "Goal line still covered")
		check(Rules.is_goal(across) == direction and Rules.is_out(across), "Whole ball crossed")
		check(Rules.is_goal(across + Vector3.UP * 2) == 0, "Over the bar")
		check(not Rules.is_out(Vector3(direction * (side - 0.001), 1, 0)), "Touchline still covered")
		# Both endpoints finish outside both lines. The first exit differs.
		for side_first in [true, false]:
			scene._start_match()
			scene.attack_sign = direction
			var dx := 0.05 if side_first else 0.3
			var dz := 0.3 if side_first else 0.05
			scene.ball_step_start = Vector3(side - dx, 1, (end - dz) * direction)
			scene.ball.global_position = Vector3(side + 0.2, 1, (end + 0.2) * direction)
			scene._physics_process(1.0 / 60)
			check(scene.restart_type == ("throw_in" if side_first else "goal_kick"), scene.restart_type)
		# A shot may pass inside the post but finish the step outside it, or vice versa.
		for outward in [true, false]:
			scene._start_match()
			scene.attack_sign = direction
			var dx := 0.2 if outward else -0.2
			var post := Tuning.GOAL_WIDTH / 2 - Tuning.BALL_RADIUS
			scene.ball_step_start = Vector3(post - dx, 1, (end - 0.1) * direction)
			scene.ball.global_position = Vector3(post + dx, 1, (end + 0.3) * direction)
			scene._physics_process(1.0 / 60)
			check(scene.home_score == int(outward), "Goal judged at endpoint instead of crossing")
		scene._start_match()
		scene.attack_sign = direction
		scene.ball.global_position = Vector3(side + 0.001, 1, on_line.z)
		scene._physics_process(1.0 / 60)
		check(scene.restart_type == "throw_in", "Premature corner or goal kick")
		scene._perform_restart()
		scene.ball.global_position = across
		scene.team_players[1][0].global_position = across
		scene._physics_process(1.0 / 60)
		check(scene.home_score == 1 and scene.restart_type == "kick_off", "Keeper cannot undo a goal")
		for team in [0, 1]:
			var sign_z: int = direction if team == 0 else -direction
			var defenders: Array = scene.team_players[1 - team]
			for player in defenders:
				player.global_position.z = 0.0
			defenders[0].global_position.z = 45 * sign_z
			defenders[1].global_position.z = 25 * sign_z
			var receiver: CharacterBody3D = scene.team_players[team][3]
			var line := Rules.offside_threshold(team, direction, Vector3(0, 0, -10 * sign_z), defenders)
			receiver.global_position.z = 25 * sign_z
			check(not Rules.is_in_offside_position(receiver, line, team, direction), "Level receiver")
			receiver.global_position.z = 26 * sign_z
			check(Rules.is_in_offside_position(receiver, line, team, direction), "Pass from own half")
			line = Rules.offside_threshold(team, direction, Vector3(0, 0, 27 * sign_z), defenders)
			check(not Rules.is_in_offside_position(receiver, line, team, direction), "Behind ball")
	print("Rules finished, failed = ", failed)
	quit(1 if failed else 0)
