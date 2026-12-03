extends RefCounted

const Tuning = preload("res://scripts/match_tuning.gd")
const TeamTactics = preload("res://scripts/systems/team_tactics.gd")

static func primary_presser(team_players: Array, human_player: CharacterBody3D, ball_position: Vector3) -> CharacterBody3D:
	var best: CharacterBody3D
	var best_distance := INF
	for player in team_players:
		if player == human_player or bool(player.get_meta("is_keeper", false)):
			continue
		var distance: float = player.global_position.distance_squared_to(ball_position)
		if distance < best_distance:
			best = player
			best_distance = distance
	return best

static func nearest_coverers(team_players: Array, human_player: CharacterBody3D, target_position: Vector3, count: int, presser: CharacterBody3D) -> Array[CharacterBody3D]:
	var candidates: Array[CharacterBody3D] = []
	for player in team_players:
		if player == human_player or player == presser or bool(player.get_meta("is_keeper", false)):
			continue
		candidates.append(player)
	candidates.sort_custom(func(a: CharacterBody3D, b: CharacterBody3D) -> bool:
		return a.global_position.distance_squared_to(target_position) < b.global_position.distance_squared_to(target_position)
	)
	var result: Array[CharacterBody3D] = []
	for i in range(mini(count, candidates.size())):
		result.append(candidates[i])
	return result

static func closest_ai_to_ball(team_players: Array, human_player: CharacterBody3D, ball_position: Vector3) -> CharacterBody3D:
	var nearest: CharacterBody3D
	var nearest_distance := INF
	for player in team_players:
		if player == human_player or bool(player.get_meta("is_keeper", false)):
			continue
		var distance: float = player.global_position.distance_squared_to(ball_position)
		if distance < nearest_distance:
			nearest = player
			nearest_distance = distance
	return nearest

static func support_target(player: CharacterBody3D, teammate_with_ball: CharacterBody3D, attack_sign: int, team_index: int, ball_position: Vector3, teammates: Array = [], opponents: Array = []) -> Vector3:
	var shirt := int(player.get_meta("shirt_number"))
	var slot := shirt - 1
	var lane := float((shirt - 1) % 3 - 1) * 9.0
	var target := teammate_with_ball.global_position + Vector3(lane, 0.0, float(attack_sign) * 10.0)
	if slot >= 8:
		var weave := sin(float(Time.get_ticks_msec()) * 0.0011 + float(shirt)) * 5.0
		var diagonal_side := -1.0 if shirt == 9 else (1.0 if shirt == 11 else 0.65)
		var forward_run := 13.0 if shirt == 10 else 18.0
		var run_point := teammate_with_ball.global_position + Vector3(diagonal_side * (7.0 + weave), 0.0, float(attack_sign) * forward_run)
		var defender_projections: Array[float] = []
		for opponent in opponents:
			if bool(opponent.get_meta("is_keeper", false)):
				continue
			defender_projections.append(opponent.global_position.z * float(attack_sign))
		defender_projections.sort()
		if defender_projections.size() >= 2:
			var second_last_projection: float = defender_projections[defender_projections.size() - 2]
			var run_projection := run_point.z * float(attack_sign)
			var ball_projection := teammate_with_ball.global_position.z * float(attack_sign)
			var onside_limit := minf(second_last_projection, ball_projection) - 0.8
			if run_projection > onside_limit:
				run_point.z = onside_limit * float(attack_sign)
		target = run_point
	else:
		target = teammate_with_ball.global_position + Vector3(lane, 0.0, float(attack_sign) * (8.0 + float(slot % 2) * 4.0))
	var anchor := _formation_anchor(team_index, slot, attack_sign, ball_position)
	if slot < 8:
		target = target.lerp(anchor, 0.3)
	# Keep AI support points separated to preserve passing triangles.
	for teammate in teammates:
		if teammate != player and teammate != teammate_with_ball and teammate.global_position.distance_to(target) < 7.0:
			var separation: Vector3 = target - teammate.global_position
			separation.y = 0.0
			if separation.length() > 0.01:
				target += separation.normalized() * 4.0
	target.x = clampf(target.x, -Tuning.FIELD_HALF_WIDTH + 2.0, Tuning.FIELD_HALF_WIDTH - 2.0)
	target.z = clampf(target.z, -Tuning.FIELD_HALF_LENGTH + 2.0, Tuning.FIELD_HALF_LENGTH - 2.0)
	return target

static func choose_receiver(teammates: Array, opponents: Array, passer: CharacterBody3D, pass_type: int, attack_sign: int, ball_position: Vector3, decision_depth: int, aim_direction: Vector3 = Vector3.ZERO) -> CharacterBody3D:
	var best: CharacterBody3D
	var best_score := INF
	for teammate in teammates:
		if teammate == passer or bool(teammate.get_meta("is_keeper", false)):
			continue
		var delta: Vector3 = teammate.global_position - passer.global_position
		var forward: float = delta.z * float(attack_sign)
		if pass_type == 1 and forward < 2.0:
			continue
		var distance: float = delta.length()
		var pressure := _nearest_distance(teammate, opponents)
		var score: float = distance - pressure * 0.25
		if not aim_direction.is_zero_approx():
			var candidate_direction := Vector3(delta.x, 0.0, delta.z).normalized()
			score += (1.0 - clampf(candidate_direction.dot(aim_direction), -1.0, 1.0)) * 8.0
		if not passing_lane_open(passer.global_position, teammate.global_position, opponents):
			score += 18.0
		if pass_type == 0 and distance > 24.0:
			score += 100.0
		elif pass_type == 1:
			score -= minf(forward, 30.0) * (0.2 + float(decision_depth) * 0.06)
		elif pass_type == 2:
			score -= minf(forward, 30.0) * 0.18
		if score < best_score:
			best = teammate
			best_score = score
	return best

static func passing_lane_open(start: Vector3, finish: Vector3, opponents: Array) -> bool:
	var segment := finish - start
	for opponent in opponents:
		var projection: float = (opponent.global_position - start).dot(segment) / maxf(segment.length_squared(), 0.001)
		if projection > 0.08 and projection < 0.92:
			var closest: Vector3 = start + segment * projection
			if opponent.global_position.distance_to(closest) < 1.4:
				return false
	return true

static func _nearest_distance(player: CharacterBody3D, opponents: Array) -> float:
	var best := INF
	for opponent in opponents:
		best = minf(best, player.global_position.distance_to(opponent.global_position))
	return best

static func _formation_anchor(team: int, index: int, attack_sign: int, ball_position: Vector3) -> Vector3:
	return TeamTactics.anchor(team, index, attack_sign, ball_position)
