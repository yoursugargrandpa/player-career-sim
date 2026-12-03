extends RefCounted

const Tuning = preload("res://scripts/match_tuning.gd")

static func is_goal(ball_position: Vector3) -> int:
	if absf(ball_position.x) > Tuning.GOAL_WIDTH * 0.5 - Tuning.BALL_RADIUS or ball_position.y > Tuning.GOAL_HEIGHT - Tuning.BALL_RADIUS:
		return 0
	if ball_position.z > Tuning.FIELD_HALF_LENGTH:
		return 1
	if ball_position.z < -Tuning.FIELD_HALF_LENGTH:
		return -1
	return 0

static func is_out(ball_position: Vector3) -> bool:
	return absf(ball_position.x) > Tuning.FIELD_HALF_WIDTH or absf(ball_position.z) > Tuning.FIELD_HALF_LENGTH

static func offside_threshold(team: int, attack_sign: int, ball_position: Vector3, defenders: Array) -> float:
	var forward_ball := ball_position.z * float(attack_sign if team == 0 else -attack_sign)
	if forward_ball <= 0.0:
		return INF
	var defender_positions: Array[float] = []
	for defender in defenders:
		if int(defender.get_meta("team", -1)) != 1 - team:
			continue
		defender_positions.append(defender.global_position.z * float(attack_sign if team == 0 else -attack_sign))
	defender_positions.sort()
	defender_positions.reverse()
	if defender_positions.size() < 2:
		return maxf(forward_ball, Tuning.FIELD_HALF_LENGTH)
	return maxf(forward_ball, defender_positions[1])

static func is_in_offside_position(player: CharacterBody3D, threshold: float, team: int, attack_sign: int) -> bool:
	var forward_z := player.global_position.z * float(attack_sign if team == 0 else -attack_sign)
	return forward_z > threshold and forward_z > 0.0

static func penalty_area_contains(position: Vector3, defending_team: int, attack_sign: int) -> bool:
	var defending_goal_sign := -attack_sign if defending_team == 0 else attack_sign
	var forward_depth := position.z * float(defending_goal_sign)
	return forward_depth >= Tuning.FIELD_HALF_LENGTH - 16.5 and absf(position.x) <= 20.16
