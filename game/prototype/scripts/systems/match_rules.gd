extends RefCounted

const Tuning = preload("res://scripts/match_tuning.gd")

static func beyond_goal_line(ball_position: Vector3) -> bool:
	return absf(ball_position.z) > Tuning.FIELD_HALF_LENGTH + Tuning.BALL_RADIUS

static func is_goal(ball_position: Vector3) -> int:
	if absf(ball_position.x) > Tuning.GOAL_WIDTH * 0.5 - Tuning.BALL_RADIUS or ball_position.y > Tuning.GOAL_HEIGHT - Tuning.BALL_RADIUS:
		return 0
	return int(signf(ball_position.z)) if beyond_goal_line(ball_position) else 0

static func is_out(ball_position: Vector3) -> bool:
	return absf(ball_position.x) > Tuning.FIELD_HALF_WIDTH + Tuning.BALL_RADIUS or beyond_goal_line(ball_position)

static func offside_threshold(team: int, attack_sign: int, ball_position: Vector3, defenders: Array) -> float:
	var direction := float(attack_sign if team == 0 else -attack_sign)
	var last := -INF
	var second_last := -INF
	for defender in defenders:
		if int(defender.get_meta("team", -1)) != 1 - team or defender.get_meta("sent_off", false):
			continue
		var depth: float = defender.global_position.z * direction
		if depth > last:
			second_last = last
			last = depth
		elif depth > second_last:
			second_last = depth
	return maxf(0.0, maxf(ball_position.z * direction, second_last))

static func is_in_offside_position(player: CharacterBody3D, threshold: float, team: int, attack_sign: int) -> bool:
	var forward_z := player.global_position.z * float(attack_sign if team == 0 else -attack_sign)
	return forward_z > threshold and forward_z > 0.0

static func penalty_area_contains(position: Vector3, defending_team: int, attack_sign: int) -> bool:
	var defending_goal_sign := -attack_sign if defending_team == 0 else attack_sign
	var forward_depth := position.z * float(defending_goal_sign)
	return forward_depth >= Tuning.FIELD_HALF_LENGTH - 16.5 and absf(position.x) <= 20.16
