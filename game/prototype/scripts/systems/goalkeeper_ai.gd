extends RefCounted

const Tuning = preload("res://scripts/match_tuning.gd")

static func get_target(keeper: CharacterBody3D, ball_position: Vector3, attack_sign: int) -> Vector3:
	var team := int(keeper.get_meta("team", 0))
	var goal_sign := -attack_sign if team == 0 else attack_sign
	var goal_line_z := float(goal_sign) * (Tuning.FIELD_HALF_LENGTH - 0.8)
	var goal_center_z := float(goal_sign) * Tuning.FIELD_HALF_LENGTH
	var denominator := goal_center_z - ball_position.z
	var intercept_x := 0.0
	if absf(denominator) > 0.01:
		var fraction := (goal_line_z - ball_position.z) / denominator
		intercept_x = lerpf(ball_position.x, 0.0, clampf(fraction, 0.0, 1.0))
	var distance_to_goal := absf(goal_center_z - ball_position.z)
	var step_out := clampf((24.0 - distance_to_goal) * 0.2, 0.0, 3.5)
	return Vector3(clampf(intercept_x, -3.15, 3.15), 0.92, goal_line_z - float(goal_sign) * step_out)

static func should_rush(keeper: CharacterBody3D, ball: RigidBody3D, attacker: CharacterBody3D) -> bool:
	if attacker == null or ball.global_position.y > 1.4 or ball.linear_velocity.length() > 16.0:
		return false
	var team := int(keeper.get_meta("team", 0))
	var goal_sign := -1 if team == 0 else 1
	var own_goal_z := float(goal_sign) * Tuning.FIELD_HALF_LENGTH
	var ball_in_box := absf(ball.global_position.x) < 20.16 and absf(ball.global_position.z - own_goal_z) < 16.5
	if not ball_in_box or ball.global_position.distance_to(keeper.global_position) > 18.0:
		return false
	var keeper_speed := maxf(keeper.get_meta("attributes").sprint_speed(), 5.0)
	var attacker_speed := maxf(attacker.get_meta("attributes").sprint_speed(), 5.0)
	var keeper_eta := keeper.global_position.distance_to(ball.global_position) / keeper_speed
	var attacker_eta := attacker.global_position.distance_to(ball.global_position) / attacker_speed
	return keeper_eta + 0.12 < attacker_eta

static func should_claim(keeper: CharacterBody3D, ball: RigidBody3D) -> bool:
	var to_ball := ball.global_position - keeper.global_position
	return ball.global_position.y < 2.4 and to_ball.length() < 1.35 and ball.linear_velocity.length() < 22.0

static func reaction_delay(attributes: Resource, distance: float, ball_speed: float, difficulty_level: int = 3) -> float:
	var reflexes := float(attributes.goalkeeper_reflexes)
	var difficulty_factor: float = Tuning.DIFFICULTY_GK_REACTION[clampi(difficulty_level - 1, 0, 4)]
	return clampf((0.48 - reflexes * 0.0024 + distance * 0.006 - ball_speed * 0.002) * difficulty_factor, 0.1, 0.58)

static func save_radius(attributes: Resource, distance: float, stamina_ratio: float, ball_speed: float = 18.0, difficulty_level: int = 3) -> float:
	var skill := float(attributes.goalkeeper_reflexes + attributes.goalkeeper_diving) * 0.5
	var reaction := reaction_delay(attributes, distance, ball_speed, difficulty_level)
	var keeper_reach := lerpf(0.8, 2.3, skill / 100.0)
	var travel_time := maxf(0.0, distance / maxf(ball_speed, 8.0) - reaction)
	return (keeper_reach + travel_time * 5.0) * lerpf(0.7, 1.0, stamina_ratio)
