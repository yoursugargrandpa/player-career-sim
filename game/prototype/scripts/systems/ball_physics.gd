extends RefCounted

const Tuning = preload("res://scripts/match_tuning.gd")

static func configure(ball: RigidBody3D, visual_scale: float = 1.36) -> void:
	ball.mass = Tuning.BALL_MASS
	ball.gravity_scale = Tuning.GRAVITY / 9.8
	ball.linear_damp = 0.0
	ball.angular_damp = 0.0
	var physics_material := PhysicsMaterial.new()
	physics_material.bounce = Tuning.BALL_RESTITUTION
	physics_material.friction = 0.82
	ball.physics_material_override = physics_material
	var collision := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = Tuning.BALL_RADIUS
	collision.shape = sphere
	ball.add_child(collision)
	var mesh_node := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = Tuning.BALL_RADIUS
	mesh.height = Tuning.BALL_RADIUS * 2.0
	mesh_node.mesh = mesh
	mesh_node.scale = Vector3.ONE * visual_scale
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.94, 0.94, 0.86)
	mesh_node.material_override = material
	ball.add_child(mesh_node)

static func apply_forces(ball: RigidBody3D) -> void:
	var velocity := ball.linear_velocity
	var speed := velocity.length()
	if speed > 0.05:
		var area := PI * Tuning.BALL_RADIUS * Tuning.BALL_RADIUS
		var drag := -0.5 * Tuning.AIR_DENSITY * Tuning.BALL_DRAG_COEFFICIENT * area * speed * velocity
		ball.apply_central_force(drag)
		if ball.global_position.y <= Tuning.BALL_RADIUS + 0.04:
			var horizontal := Vector3(velocity.x, 0.0, velocity.z)
			if horizontal.length() > 0.05:
				ball.apply_central_force(-horizontal.normalized() * Tuning.GROUND_ROLL_DECELERATION * ball.mass)
	var spin := ball.angular_velocity
	if speed > 0.1 and spin.length() > 0.1:
		var magnus := spin.cross(velocity) * Tuning.MAGNUS_COEFFICIENT
		ball.apply_central_force(magnus.limit_length(4.0))
