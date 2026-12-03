extends RefCounted

const Tuning = preload("res://scripts/match_tuning.gd")

const FORMATION_433: Array[Vector2] = [
	Vector2(0, -49),
	Vector2(-22, -34), Vector2(-7, -37), Vector2(7, -37), Vector2(22, -34),
	Vector2(0, -20), Vector2(-13, -12), Vector2(13, -12),
	Vector2(-24, 2), Vector2(0, 7), Vector2(24, 2)
]

static func anchor(team: int, index: int, attack_sign: int, ball_position: Vector3) -> Vector3:
	var slot: Vector2 = FORMATION_433[index]
	var forward_sign := attack_sign if team == 0 else -attack_sign
	var ball_forward := ball_position.z * float(forward_sign)
	var defensive_line_shift := clampf(ball_forward * 0.1, -8.0, 7.0)
	var line_z := -35.5 * float(forward_sign) + defensive_line_shift
	var shift := clampf(ball_forward * 0.12, -9.0, 10.0)
	var lateral := clampf(ball_position.x * 0.2, -8.0, 8.0)
	var x := slot.x + lateral * _role_width_factor(index)
	var z := line_z if index >= 1 and index <= 4 else slot.y * float(forward_sign) + shift
	if index == 0:
		z = -49.0 * float(forward_sign) + clampf(ball_forward * 0.035, -2.0, 2.0)
	return Vector3(clampf(x, -Tuning.FIELD_HALF_WIDTH + 3.0, Tuning.FIELD_HALF_WIDTH - 3.0), 0.92, clampf(z, -Tuning.FIELD_HALF_LENGTH + 3.0, Tuning.FIELD_HALF_LENGTH - 3.0))

static func _role_width_factor(index: int) -> float:
	return 0.45 if index == 0 else (0.7 if index in [2, 3, 5, 6, 7] else 1.0)

static func primary_presser(players: Array, team: int, ball_position: Vector3) -> CharacterBody3D:
	var best: CharacterBody3D
	var best_distance := INF
	for player in players:
		if int(player.get_meta("team", -1)) != team or bool(player.get_meta("is_keeper", false)):
			continue
		var distance: float = player.global_position.distance_squared_to(ball_position)
		if distance < best_distance:
			best_distance = distance
			best = player
	return best

static func cover_target(player: CharacterBody3D, holder: CharacterBody3D, goal_sign: int) -> Vector3:
	var side := float(int(player.get_meta("shirt_number", 1)) % 2 * 2 - 1)
	var target := holder.global_position + Vector3(side * 5.0, 0.0, -float(goal_sign) * 5.0)
	target.y = 0.92
	return target
