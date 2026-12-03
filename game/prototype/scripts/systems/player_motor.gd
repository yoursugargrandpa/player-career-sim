extends RefCounted

const Tuning = preload("res://scripts/match_tuning.gd")

static func move_player(body: CharacterBody3D, direction: Vector3, attributes: Resource, stamina_ratio: float, sprinting: bool, jockeying: bool, delta: float) -> void:
	direction.y = 0.0
	if direction.length_squared() > 1.0:
		direction = direction.normalized()
	var fatigue := lerpf(0.62, 1.0, clampf(stamina_ratio, 0.0, 1.0))
	var base_speed: float = attributes.sprint_speed()
	var max_speed := base_speed * (1.0 if sprinting else 0.67) * fatigue
	var acceleration: float = attributes.acceleration_value() * fatigue
	if float(body.get_meta("slide_timer", 0.0)) > 0.0:
		max_speed = maxf(max_speed, 10.0)
		direction = body.get_meta("slide_direction", direction).normalized()
		acceleration = 42.0
	if jockeying:
		max_speed *= 0.5
	var current := Vector3(body.velocity.x, 0.0, body.velocity.z)
	var target := direction * max_speed
	var accel_scale := 1.0 if direction.dot(current.normalized()) > -0.2 else 0.58
	current = current.move_toward(target, acceleration * accel_scale * delta)
	if direction.is_zero_approx() and current.length() < 0.12:
		current = Vector3.ZERO
	body.velocity.x = current.x
	body.velocity.z = current.z
	body.velocity.y = 0.0
	if direction.length_squared() > 0.01:
		var desired_yaw := atan2(direction.x, direction.z)
		var turn_rate: float = attributes.turn_rate()
		if sprinting:
			turn_rate *= 0.58
		body.rotation.y = rotate_toward(body.rotation.y, desired_yaw, turn_rate * delta)
	body.move_and_slide()

static func update_stamina(body: CharacterBody3D, sprinting: bool, moving: bool, attributes: Resource, delta: float) -> float:
	var stamina := float(body.get_meta("stamina", 100.0))
	var drain := 2.5 if sprinting and moving else (0.35 if moving else -1.1)
	stamina = clampf(stamina - drain * delta, 0.0, 100.0)
	body.set_meta("stamina", stamina)
	return stamina / 100.0
