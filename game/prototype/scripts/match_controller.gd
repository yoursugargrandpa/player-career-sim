extends Node3D

const Tuning = preload("res://scripts/match_tuning.gd")
const Attributes = preload("res://scripts/player_attributes.gd")
const PlayerMotor = preload("res://scripts/systems/player_motor.gd")
const BallPhysics = preload("res://scripts/systems/ball_physics.gd")
const TeamTactics = preload("res://scripts/systems/team_tactics.gd")
const GoalkeeperAI = preload("res://scripts/systems/goalkeeper_ai.gd")
const MatchRules = preload("res://scripts/systems/match_rules.gd")
const TeamAI = preload("res://scripts/systems/team_ai.gd")
const BlobShadow = preload("res://scripts/systems/blob_shadow.gd")
const FIELD_WIDTH := Tuning.FIELD_WIDTH
const FIELD_LENGTH := Tuning.FIELD_LENGTH
const FIELD_HALF_WIDTH := Tuning.FIELD_HALF_WIDTH
const FIELD_HALF_LENGTH := Tuning.FIELD_HALF_LENGTH
const BALL_RADIUS := Tuning.BALL_RADIUS
const AI_THINK_INTERVAL_TICKS := 4

var players: Array[CharacterBody3D] = []
var team_players: Array = [[], []]
var ai_physics_frame := 0
var human_player: CharacterBody3D
var ball: RigidBody3D
var ball_step_start := Vector3.ZERO
var holder: CharacterBody3D
var broadcast_camera: Camera3D
var follow_camera: Camera3D
var hud: Label
var ball_indicator: Label
var stamina_bar: ProgressBar
var position_hint: Label
var position_marker: MeshInstance3D
var position_marker_label: Label3D

var match_phase := "pregame"
var phase_before_pause := "first_half"
var half_length_minutes := Tuning.DEFAULT_HALF_MINUTES
var half_elapsed_seconds := 0.0
var restart_countdown := 0.0
var attack_sign := 1
var home_score := 0
var away_score := 0
var message := ""
var message_time := 0.0
var camera_mode := 0
var zoom_steps: Array[int] = [0, 0]
var skill_push := Vector3.ZERO
var skill_time := 0.0
var action_cooldown := 0.0
var dribble_touch_timer := 0.0
const FEINT_SECONDS := 0.083
const CUT_SECONDS := 0.28
var move_remaining := 0.0
var move_direction := Vector3.ZERO
var move_start := Vector3.ZERO
var move_defender: CharacterBody3D
var move_gap := 0.0
var move_started_behind := false
var move_exposure := 0.0
var charge_key := KEY_NONE
var charge_started_msec := 0
var match_rating := 6.0
var career_goals := 0
var career_assists := 0
var career_interceptions := 0
var career_completed_passes := 0
var career_dribble_moves := 0
var sprint_load_seconds := 0.0
var last_pass_assister: CharacterBody3D
var team_trust := 65.0
var difficulty_level := 3
var yellow_cards: Array[int] = [0, 0]
var offside_candidates: Dictionary = {}
var restart_message := ""
var pending_player_request := ""
var pending_request_time := 0.0
var human_recovery_time := 0.0
var slide_recovery_pending := false
var restart_team := 0
var restart_type := "kick_off"
var restart_position := Vector3.ZERO
var penalty_live := false
var last_touch_team := -1
var last_touch_player: CharacterBody3D

func _ready() -> void:
	# Keep Esc and Enter responsive while the physics server is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_create_pitch()
	_create_goals()
	_create_players()
	_create_ball()
	_create_cameras()
	_create_hud()
	_set_message("Press Enter to start · +/- changes half length")

func _process(delta: float) -> void:
	if match_phase == "paused":
		_update_hud()
		return
	if message_time > 0.0:
		message_time = maxf(0.0, message_time - delta)
	if skill_time > 0.0:
		skill_time = maxf(0.0, skill_time - delta)
		if skill_time == 0.0:
			skill_push = Vector3.ZERO
	if action_cooldown > 0.0:
		action_cooldown = maxf(0.0, action_cooldown - delta)
	if pending_request_time > 0.0:
		pending_request_time = maxf(0.0, pending_request_time - delta)
		if pending_request_time == 0.0:
			pending_player_request = ""
	if human_recovery_time > 0.0:
		human_recovery_time = maxf(0.0, human_recovery_time - delta)
	if match_phase == "restart":
		restart_countdown = maxf(0.0, restart_countdown - delta)
		if restart_countdown == 0.0:
			_perform_restart()
	if match_phase == "first_half" or match_phase == "second_half":
		half_elapsed_seconds += delta
		if half_elapsed_seconds >= float(half_length_minutes * 60):
			half_elapsed_seconds = float(half_length_minutes * 60)
			charge_key = KEY_NONE
			ball.freeze = true
			if match_phase == "first_half":
				match_phase = "halftime"
				_set_message("Half-time · Press Enter for the second half")
			else:
				match_phase = "full_time"
				_set_message("Full-time · Press Enter to restart")
	if match_phase == "full_time" and CareerBridge.active_match and not CareerBridge.match_result_recorded:
		CareerBridge.submit_match_result(home_score, away_score, match_rating, 90, {"goals": career_goals, "assists": career_assists, "interceptions": career_interceptions, "successful_passes": career_completed_passes, "dribble_moves": career_dribble_moves, "sprint_load_seconds": sprint_load_seconds})
	_update_camera(delta)
	_update_hud()

func _physics_process(delta: float) -> void:
	if match_phase != "first_half" and match_phase != "second_half":
		return
	# Rule on the previous physics step before a new touch can change attribution.
	if MatchRules.is_out(ball.global_position):
		_check_goal_or_out()
		return
	_update_human(delta)
	_update_ai(delta)
	_resolve_possession()
	if match_phase == "restart":
		return
	_dribble_ball(delta)
	BallPhysics.apply_forces(ball)
	var predicted := ball.global_position + ball.linear_velocity * delta
	if MatchRules.beyond_goal_line(predicted) and not MatchRules.is_out(ball.global_position):
		var crossing := MatchRules.first_exit(ball.global_position, predicted)
		if crossing.end_line and MatchRules.inside_goal_mouth(crossing.point):
			var approaching := int(signf(predicted.z))
			_try_goalkeeper_save(approaching, 0 if approaching == attack_sign else 1)
	ball_step_start = ball.global_position
	_advance_dribble_move(delta)

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or event.echo:
		return
	var key: Key = event.physical_keycode
	if event.pressed and key in [KEY_BRACKETLEFT, KEY_BRACKETRIGHT, KEY_BACKSLASH]:
		var mode := 1 if Input.is_physical_key_pressed(KEY_TAB) else camera_mode
		var step := 1 if key == KEY_BRACKETRIGHT else -1
		zoom_steps[mode] = 0 if key == KEY_BACKSLASH else clampi(zoom_steps[mode] + step, -3, 3)
		return
	if event.pressed and key == KEY_C:
		camera_mode = 1 - camera_mode
		return
	if event.pressed and key == KEY_ESCAPE:
		_toggle_pause()
		return
	if event.pressed and match_phase == "pregame":
		if key == KEY_EQUAL or key == KEY_KP_ADD:
			half_length_minutes = mini(Tuning.MAX_HALF_MINUTES, half_length_minutes + 1)
		elif key == KEY_MINUS or key == KEY_KP_SUBTRACT:
			half_length_minutes = maxi(Tuning.MIN_HALF_MINUTES, half_length_minutes - 1)
		elif key >= KEY_1 and key <= KEY_5:
			difficulty_level = int(key - KEY_0)
		elif key == KEY_ENTER or key == KEY_KP_ENTER:
			_start_match()
		return
	if event.pressed and match_phase == "halftime":
		if key == KEY_ENTER or key == KEY_KP_ENTER:
			_start_second_half()
		return
	if event.pressed and match_phase == "restart":
		if key == KEY_ENTER or key == KEY_KP_ENTER:
			_perform_restart()
		return
	if event.pressed and match_phase == "full_time":
		if key == KEY_ENTER or key == KEY_KP_ENTER:
			if CareerBridge.match_result_recorded:
				CareerBridge.return_to_career()
			else:
				_reset_match()
		return
	if event.pressed and match_phase == "paused":
		if key == KEY_ENTER or key == KEY_KP_ENTER:
			_toggle_pause()
		return
	if match_phase != "first_half" and match_phase != "second_half":
		return
	if key in [KEY_J, KEY_K, KEY_I, KEY_L]:
		if event.pressed:
			if charge_key == KEY_NONE:
				charge_key = key
				charge_started_msec = Time.get_ticks_msec()
		else:
			if key == charge_key:
				var charge := clampf(float(Time.get_ticks_msec() - charge_started_msec) / 850.0, 0.12, 1.0)
				charge_key = KEY_NONE
				_handle_match_action(key, charge)
		return
	if event.pressed:
		_handle_match_action(key)

func _create_pitch() -> void:
	var ground_body := StaticBody3D.new()
	ground_body.name = "Ground"
	add_child(ground_body)
	var ground_shape := CollisionShape3D.new()
	var ground_box := BoxShape3D.new()
	ground_box.size = Vector3(FIELD_WIDTH, 0.5, FIELD_LENGTH)
	ground_shape.shape = ground_box
	ground_body.add_child(ground_shape)
	ground_body.position.y = -0.25
	var ground_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(FIELD_WIDTH, FIELD_LENGTH)
	ground_mesh.mesh = plane
	ground_mesh.material_override = _material(Color(0.12, 0.34, 0.19))
	add_child(ground_mesh)
	var line_material := _material(Color(0.82, 0.9, 0.79))
	_add_line(Vector3(-FIELD_HALF_WIDTH, 0.035, -FIELD_HALF_LENGTH), Vector3(FIELD_HALF_WIDTH, 0.035, -FIELD_HALF_LENGTH), 0.12, line_material)
	_add_line(Vector3(-FIELD_HALF_WIDTH, 0.035, FIELD_HALF_LENGTH), Vector3(FIELD_HALF_WIDTH, 0.035, FIELD_HALF_LENGTH), 0.12, line_material)
	_add_line(Vector3(-FIELD_HALF_WIDTH, 0.035, 0), Vector3(FIELD_HALF_WIDTH, 0.035, 0), 0.10, line_material)
	_add_line(Vector3(-FIELD_HALF_WIDTH, 0.035, -FIELD_HALF_LENGTH), Vector3(-FIELD_HALF_WIDTH, 0.035, FIELD_HALF_LENGTH), 0.12, line_material)
	_add_line(Vector3(FIELD_HALF_WIDTH, 0.035, -FIELD_HALF_LENGTH), Vector3(FIELD_HALF_WIDTH, 0.035, FIELD_HALF_LENGTH), 0.12, line_material)
	_add_circle_outline(Vector3(0, 0.04, 0), 9.15, line_material)
	_add_box(Vector3(0, 0.04, 0), Vector3(0.22, 0.04, 0.22), line_material)
	_add_box(Vector3(0, 0.035, -FIELD_HALF_LENGTH + 16.5), Vector3(40.3, 0.04, 0.14), line_material)
	_add_box(Vector3(0, 0.035, FIELD_HALF_LENGTH - 16.5), Vector3(40.3, 0.04, 0.14), line_material)
	_add_box(Vector3(-20.1, 0.035, -FIELD_HALF_LENGTH + 8.25), Vector3(0.14, 0.04, 16.5), line_material)
	_add_box(Vector3(20.1, 0.035, -FIELD_HALF_LENGTH + 8.25), Vector3(0.14, 0.04, 16.5), line_material)
	_add_box(Vector3(-20.1, 0.035, FIELD_HALF_LENGTH - 8.25), Vector3(0.14, 0.04, 16.5), line_material)
	_add_box(Vector3(20.1, 0.035, FIELD_HALF_LENGTH - 8.25), Vector3(0.14, 0.04, 16.5), line_material)
	for goal_sign in [-1, 1]:
		var goal_line_z := float(goal_sign) * (FIELD_HALF_LENGTH - 5.5)
		var center_z := float(goal_sign) * (FIELD_HALF_LENGTH - 2.75)
		_add_box(Vector3(0, 0.035, goal_line_z), Vector3(18.32, 0.04, 0.12), line_material)
		_add_box(Vector3(-9.16, 0.035, center_z), Vector3(0.12, 0.04, 5.5), line_material)
		_add_box(Vector3(9.16, 0.035, center_z), Vector3(0.12, 0.04, 5.5), line_material)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -24, 0)
	sun.light_energy = 1.0
	add_child(sun)
	var environment := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.035, 0.07, 0.045)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.65, 0.72, 0.68)
	env.ambient_light_energy = 0.55
	environment.environment = env
	add_child(environment)

func _create_goals() -> void:
	var goal_material := _material(Color(0.9, 0.94, 0.88))
	for sign in [-1, 1]:
		var z := float(sign) * (FIELD_HALF_LENGTH + 0.2)
		_add_box(Vector3(-Tuning.GOAL_WIDTH * 0.5, Tuning.GOAL_HEIGHT * 0.5, z), Vector3(0.16, Tuning.GOAL_HEIGHT, 0.16), goal_material)
		_add_box(Vector3(Tuning.GOAL_WIDTH * 0.5, Tuning.GOAL_HEIGHT * 0.5, z), Vector3(0.16, Tuning.GOAL_HEIGHT, 0.16), goal_material)
		_add_box(Vector3(0, Tuning.GOAL_HEIGHT, z), Vector3(Tuning.GOAL_WIDTH, 0.16, 0.16), goal_material)

func _create_players() -> void:
	var blue := _material(Color(0.12, 0.42, 0.92))
	var red := _material(Color(0.88, 0.2, 0.16))
	var home_positions: Array[Vector2] = TeamTactics.FORMATION_433
	var human_slot := 9
	if CareerBridge.has_career() and str(CareerBridge.state.player.get("position", "Forward")) == "Goalkeeper":
		human_slot = 0
	for i in range(home_positions.size()):
		var p := home_positions[i]
		var is_keeper := i == 0
		var is_human := i == human_slot
		var home_player := _create_player(0, i, Vector3(p.x, 0.92, p.y), blue, is_human, is_keeper)
		team_players[0].append(home_player)
		players.append(home_player)
		var away_player := _create_player(1, i, Vector3(-p.x, 0.92, -p.y), red, false, is_keeper)
		team_players[1].append(away_player)
		players.append(away_player)
		if is_human:
			human_player = home_player

func _create_player(team: int, shirt_number: int, spawn: Vector3, material: Material, is_human: bool, is_keeper: bool) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.name = ("Blue" if team == 0 else "Red") + "Player" + str(shirt_number + 1)
	body.position = spawn
	body.set_meta("start_position", spawn)
	body.set_meta("team", team)
	body.set_meta("shirt_number", shirt_number + 1)
	body.set_meta("is_keeper", is_keeper)
	var career_fitness := 100.0
	if is_human and CareerBridge.has_career():
		career_fitness = float(CareerBridge.state.player.fitness)
	body.set_meta("stamina", career_fitness)
	body.set_meta("initial_stamina", career_fitness)
	body.set_meta("slide_timer", 0.0)
	body.set_meta("action_state", "idle")
	body.set_meta("ai_state", "hold_shape")
	body.set_meta("ai_target", spawn)
	body.set_meta("ai_sprinting", false)
	body.set_meta("ai_think_slot", (shirt_number + team * 11) % AI_THINK_INTERVAL_TICKS)
	var attributes: Resource = Attributes.new()
	if is_human and CareerBridge.has_career():
		var career_attributes: Dictionary = CareerBridge.match_player_attributes()
		for attribute_key in career_attributes:
			if _has_player_property(attributes, str(attribute_key)):
				attributes.set(str(attribute_key), career_attributes[attribute_key])
		attributes.preferred_foot = CareerBridge.match_player_preferred_foot()
	var is_career_goalkeeper := is_human and CareerBridge.has_career() and str(CareerBridge.state.player.get("position", "")) == "Goalkeeper"
	if is_keeper and not is_career_goalkeeper:
		attributes.pace = 42
		attributes.acceleration = 48
		attributes.goalkeeper_reflexes = 68
		attributes.goalkeeper_handling = 66
		attributes.goalkeeper_positioning = 65
		attributes.goalkeeper_diving = 65
		attributes.goalkeeper_distribution = 60
	body.set_meta("attributes", attributes)
	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = Tuning.PLAYER_RADIUS
	shape.height = Tuning.PLAYER_HEIGHT
	collision.shape = shape
	body.add_child(collision)
	var mesh := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = Tuning.PLAYER_RADIUS
	capsule.height = Tuning.PLAYER_HEIGHT
	mesh.mesh = capsule
	mesh.material_override = material
	body.add_child(mesh)
	if is_human and CareerBridge.has_career():
		_add_player_appearance(body, CareerBridge.state.player.get("appearance", {}))
	var marker := MeshInstance3D.new()
	var marker_mesh := CylinderMesh.new()
	marker_mesh.top_radius = 0.58
	marker_mesh.bottom_radius = 0.58
	marker_mesh.height = 0.06
	marker.mesh = marker_mesh
	marker.material_override = _material(Color(0.95, 0.9, 0.28))
	marker.position.y = -0.83
	marker.visible = is_human
	body.add_child(marker)
	add_child(body)
	_attach_blob_shadow(body, 0.92, 0.38)
	return body

func _add_player_appearance(body: CharacterBody3D, appearance: Dictionary) -> void:
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.22
	head_mesh.height = 0.44
	head.mesh = head_mesh
	head.position = Vector3(0.0, 0.66, 0.0)
	head.material_override = _material(Color(str(appearance.get("skin_tone", "#dca879"))))
	body.add_child(head)
	var hair := MeshInstance3D.new()
	var hair_mesh := SphereMesh.new()
	hair_mesh.radius = 0.235
	hair_mesh.height = 0.47
	hair.mesh = hair_mesh
	hair.material_override = _material(Color(str(appearance.get("hair_color", "#211b19"))))
	match str(appearance.get("hair_style", "short")):
		"curly":
			hair.position = Vector3(0.0, 0.84, 0.0)
			hair.scale = Vector3(1.12, 0.7, 1.12)
		"long":
			hair.position = Vector3(0.0, 0.75, 0.0)
			hair.scale = Vector3(1.0, 1.05, 1.0)
		"buzz":
			hair.position = Vector3(0.0, 0.83, 0.0)
			hair.scale = Vector3(1.0, 0.45, 1.0)
		_:
			hair.position = Vector3(0.0, 0.84, 0.0)
			hair.scale = Vector3(1.0, 0.58, 1.0)
	body.add_child(hair)

func _has_player_property(resource: Resource, property_name: String) -> bool:
	for property in resource.get_property_list():
		if str(property.name) == property_name:
			return true
	return false

func _create_ball() -> void:
	ball = RigidBody3D.new()
	ball.name = "Football"
	ball.position = Vector3(0, BALL_RADIUS + 0.02, 0)
	ball.continuous_cd = true
	BallPhysics.configure(ball)
	add_child(ball)
	_attach_blob_shadow(ball, BALL_RADIUS, 0.22)

func _attach_blob_shadow(target: Node3D, ground_offset: float, radius: float) -> void:
	var shadow := MeshInstance3D.new()
	shadow.set_script(BlobShadow)
	shadow.name = target.name + "BlobShadow"
	shadow.set("target", target)
	shadow.set("target_ground_offset", ground_offset)
	shadow.set("base_radius", radius)
	add_child(shadow)

func _create_cameras() -> void:
	broadcast_camera = Camera3D.new()
	broadcast_camera.name = "BroadcastCamera"
	broadcast_camera.position = Vector3(0, 74, -27)
	broadcast_camera.current = true
	broadcast_camera.fov = 48
	add_child(broadcast_camera)
	broadcast_camera.look_at(Vector3.ZERO, Vector3.UP)
	follow_camera = Camera3D.new()
	follow_camera.name = "PlayerFollowCamera"
	follow_camera.fov = 62
	follow_camera.current = false
	add_child(follow_camera)

func _create_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Label.new()
	hud.position = Vector2(20, 14)
	hud.size = Vector2(1240, 200)
	hud.add_theme_font_size_override("font_size", 20)
	hud.add_theme_color_override("font_color", Color(0.96, 0.98, 0.94))
	hud.add_theme_color_override("font_shadow_color", Color(0.02, 0.04, 0.02, 0.9))
	hud.add_theme_constant_override("shadow_offset_x", 2)
	hud.add_theme_constant_override("shadow_offset_y", 2)
	layer.add_child(hud)
	ball_indicator = Label.new()
	ball_indicator.visible = false
	ball_indicator.add_theme_font_size_override("font_size", 22)
	ball_indicator.add_theme_color_override("font_color", Color(1.0, 0.92, 0.34))
	layer.add_child(ball_indicator)
	stamina_bar = ProgressBar.new()
	stamina_bar.position = Vector2(20, 92)
	stamina_bar.size = Vector2(240, 18)
	stamina_bar.min_value = 0.0
	stamina_bar.max_value = 100.0
	stamina_bar.show_percentage = false
	layer.add_child(stamina_bar)
	position_hint = Label.new()
	position_hint.position = Vector2(20, 116)
	position_hint.add_theme_font_size_override("font_size", 16)
	position_hint.add_theme_color_override("font_color", Color(0.9, 0.95, 0.72))
	layer.add_child(position_hint)
	position_marker = MeshInstance3D.new()
	var marker_mesh := CylinderMesh.new()
	marker_mesh.top_radius = 0.9
	marker_mesh.bottom_radius = 0.9
	marker_mesh.height = 0.045
	position_marker.mesh = marker_mesh
	var marker_material := StandardMaterial3D.new()
	marker_material.albedo_color = Color(0.98, 0.82, 0.2, 0.62)
	marker_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	marker_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	position_marker.material_override = marker_material
	position_marker.visible = false
	add_child(position_marker)
	position_marker_label = Label3D.new()
	position_marker_label.text = "POSITION"
	position_marker_label.font_size = 32
	position_marker_label.pixel_size = 0.005
	position_marker_label.modulate = Color(1.0, 0.9, 0.38)
	position_marker_label.visible = false
	add_child(position_marker_label)

func _update_human(delta: float) -> void:
	var input_x := 0.0
	var input_forward := 0.0
	if Input.is_physical_key_pressed(KEY_A): input_x -= 1.0
	if Input.is_physical_key_pressed(KEY_D): input_x += 1.0
	if Input.is_physical_key_pressed(KEY_W): input_forward += 1.0
	if Input.is_physical_key_pressed(KEY_S): input_forward -= 1.0
	var direction := _relative_direction(input_x, input_forward, 0)
	var slide_timer := float(human_player.get_meta("slide_timer", 0.0))
	if slide_timer > 0.0:
		slide_timer = maxf(0.0, slide_timer - delta)
		human_player.set_meta("slide_timer", slide_timer)
		direction = human_player.get_meta("slide_direction", human_player.global_transform.basis.z * -1.0)
		if holder != null and int(holder.get_meta("team")) == 1 and human_player.global_position.distance_to(holder.global_position) < 1.25:
			_resolve_slide_contact()
		if slide_timer == 0.0 and slide_recovery_pending:
			human_recovery_time = 0.72
			slide_recovery_pending = false
	if penalty_live or bool(human_player.get_meta("sent_off", false)):
		direction = Vector3.ZERO
		if holder == human_player and bool(human_player.get_meta("sent_off", false)):
			_set_holder(null)
	if human_recovery_time > 0.0:
		direction = Vector3.ZERO
	if skill_time > 0.0:
		direction += skill_push
	if move_remaining > 0.0:
		direction = move_direction
		if move_remaining > CUT_SECONDS:
			direction = -move_direction * 0.5 if move_direction.x != 0.0 else Vector3.ZERO
	var jockeying := Input.is_physical_key_pressed(KEY_V) and holder != human_player
	var close_control := Input.is_physical_key_pressed(KEY_Q) and holder == human_player
	var sprinting := Input.is_physical_key_pressed(KEY_SHIFT) and not jockeying
	if sprinting and not direction.is_zero_approx():
		sprint_load_seconds += delta
	if close_control:
		direction *= 0.65
	if jockeying and holder != null:
		var carrier_offset := human_player.global_position - holder.global_position
		carrier_offset.y = 0.0
		var carrier_distance := carrier_offset.length()
		if carrier_distance < 1.65 and carrier_distance > 0.01:
			direction += carrier_offset.normalized() * ((1.65 - carrier_distance) * 1.8)
		# Bias the defender toward the pitch center so the carrier is shepherded wide.
		var inside := Vector3(-signf(holder.global_position.x), 0.0, 0.0)
		direction += inside * 0.28
	var attributes: Resource = human_player.get_meta("attributes")
	var stamina_ratio := PlayerMotor.update_stamina(human_player, sprinting, not direction.is_zero_approx(), attributes, delta)
	PlayerMotor.move_player(human_player, direction, attributes, stamina_ratio, sprinting and stamina_ratio > 0.03, jockeying, delta)
	if jockeying and holder != null:
		var face_direction := holder.global_position - human_player.global_position
		face_direction.y = 0.0
		if face_direction.length_squared() > 0.01:
			var desired_yaw := atan2(face_direction.x, face_direction.z)
			human_player.rotation.y = rotate_toward(human_player.rotation.y, desired_yaw, attributes.turn_rate() * delta * 1.25)

func _update_ai(delta: float) -> void:
	ai_physics_frame += 1
	var presser_by_team: Array[CharacterBody3D] = [null, null]
	if holder != null:
		var defending_team := 1 - int(holder.get_meta("team"))
		presser_by_team[defending_team] = _nearest_ai_presser(defending_team)
	for p in players:
		if p == human_player:
			continue
		var think_slot := int(p.get_meta("ai_think_slot", 0))
		if ai_physics_frame % AI_THINK_INTERVAL_TICKS == think_slot:
			_think_ai_player(p, delta * float(AI_THINK_INTERVAL_TICKS), presser_by_team)
		var target: Vector3 = p.get_meta("ai_target", p.global_position)
		var sprinting := bool(p.get_meta("ai_sprinting", false))
		var attributes: Resource = p.get_meta("attributes")
		var stamina_ratio := PlayerMotor.update_stamina(p, sprinting, target.distance_to(p.global_position) > 0.5, attributes, delta)
		PlayerMotor.move_player(p, target - p.global_position, attributes, stamina_ratio, sprinting and stamina_ratio > 0.03, false, delta)

func _think_ai_player(p: CharacterBody3D, delta: float, presser_by_team: Array[CharacterBody3D]) -> void:
	var team := int(p.get_meta("team"))
	var dir_sign := _team_attack_sign(team)
	var is_keeper := bool(p.get_meta("is_keeper", false))
	var target := TeamTactics.anchor(team, int(p.get_meta("shirt_number")) - 1, attack_sign, ball.global_position)
	var sprinting := false
	var jockeying := false
	var ai_state := "hold_shape"
	if is_keeper:
		target = GoalkeeperAI.get_target(p, ball.global_position, attack_sign)
		var nearest_attacker := _nearest_opponent_to(ball.global_position, team)
		if holder == null and GoalkeeperAI.should_rush(p, ball, nearest_attacker):
			target = ball.global_position
			sprinting = true
		if holder == null and GoalkeeperAI.should_claim(p, ball):
			_set_holder(p)
			p.set_meta("distribution_timer", 0.72)
			_set_message("Goalkeeper claims the ball")
		if p == holder:
			var distribution_timer := maxf(0.0, float(p.get_meta("distribution_timer", 0.0)) - delta)
			p.set_meta("distribution_timer", distribution_timer)
			if distribution_timer <= 0.0 and action_cooldown <= 0.0:
				_ai_distribute_keeper(p)
	elif penalty_live:
		if p == holder and action_cooldown <= 0.0:
			_shoot_from(p, _team_attack_sign(team), 0.74)
		else:
			target = p.global_position
	elif p == holder:
		ai_state = "carry_or_decide"
		_ai_decide_with_ball(p, delta)
		var toward_goal := Vector3(0.0, 0.92, float(dir_sign) * (FIELD_HALF_LENGTH - 2.0)) - p.global_position
		toward_goal.y = 0.0
		target = p.global_position + toward_goal.normalized() * 10.0
		sprinting = toward_goal.length() > 16.0
	elif holder != null and int(holder.get_meta("team")) != team:
		if p == presser_by_team[team]:
			ai_state = "primary_press"
			var pressure_range: float = Tuning.DIFFICULTY_PRESSURE_RANGE[difficulty_level - 1]
			var press_distance := p.global_position.distance_to(holder.global_position)
			target = holder.global_position if press_distance < 8.0 * pressure_range else TeamTactics.anchor(team, int(p.get_meta("shirt_number")) - 1, attack_sign, ball.global_position).lerp(holder.global_position, 0.45)
			sprinting = press_distance > 6.0 * pressure_range
		else:
			var cover_count: int = Tuning.DIFFICULTY_COVER_COUNT[difficulty_level - 1]
			var coverers := _nearest_coverers(team, holder.global_position, cover_count, presser_by_team[team])
			if p in coverers:
				ai_state = "cover_lane"
				target = TeamTactics.cover_target(p, holder, dir_sign)
				target = _cover_shadow_target(p, holder, target, coverers)
			else:
				ai_state = "recover_shape"
	else:
		var holder_team := int(holder.get_meta("team")) if holder != null else -1
		if holder_team == team:
			ai_state = "support_run"
			target = _support_target(p, holder, dir_sign)
		else:
			var closest := _closest_ai_player_to_ball(team)
			if p == closest and ball.global_position.distance_to(p.global_position) < 22.0:
				ai_state = "contest_ball"
				target = ball.global_position
				sprinting = true
	p.set_meta("ai_state", ai_state)
	var previous_target: Vector3 = p.get_meta("ai_target", target)
	var reaction_delay: float = Tuning.DIFFICULTY_REACTION_SECONDS[difficulty_level - 1]
	var response := clampf(delta / maxf(reaction_delay, delta), 0.2, 1.0)
	p.set_meta("ai_target", previous_target.lerp(target, response))
	p.set_meta("ai_sprinting", sprinting)

func _nearest_ai_presser(team: int) -> CharacterBody3D:
	return TeamAI.primary_presser(team_players[team], human_player, ball.global_position)

func _nearest_coverers(team: int, target_position: Vector3, count: int, presser: CharacterBody3D) -> Array[CharacterBody3D]:
	return TeamAI.nearest_coverers(team_players[team], human_player, target_position, count, presser)

func _closest_ai_player_to_ball(team: int) -> CharacterBody3D:
	return TeamAI.closest_ai_to_ball(team_players[team], human_player, ball.global_position)

func _nearest_opponent_to(position: Vector3, team: int) -> CharacterBody3D:
	var nearest: CharacterBody3D
	var best_distance := INF
	for candidate in players:
		if int(candidate.get_meta("team")) == team or bool(candidate.get_meta("is_keeper", false)):
			continue
		var distance := candidate.global_position.distance_to(position)
		if distance < best_distance:
			best_distance = distance
			nearest = candidate
	return nearest

func _support_target(player: CharacterBody3D, teammate_with_ball: CharacterBody3D, attack_sign: int) -> Vector3:
	var team := int(player.get_meta("team"))
	return TeamAI.support_target(player, teammate_with_ball, attack_sign, team, ball.global_position, team_players[team], team_players[1 - team])

func _cover_shadow_target(player: CharacterBody3D, ball_carrier: CharacterBody3D, cover_target: Vector3, coverers: Array[CharacterBody3D]) -> Vector3:
	var goal_sign := _team_attack_sign(int(player.get_meta("team")))
	var carrier_to_goal := Vector3(0.0, 0.0, float(goal_sign) * 8.0)
	var forward_receiver := _nearest_forward_opponent(ball_carrier, goal_sign)
	if forward_receiver == null:
		return cover_target
	var lane_midpoint := ball_carrier.global_position.lerp(forward_receiver.global_position, 0.52)
	var offset := lane_midpoint - ball_carrier.global_position
	offset.y = 0.0
	if offset.length() > 4.0:
		lane_midpoint = ball_carrier.global_position + offset.normalized() * 4.0
	var count := maxi(coverers.size(), 1)
	var side := -1.0 if int(player.get_meta("shirt_number")) % 2 == 0 else 1.0
	return lane_midpoint + Vector3(side * (1.2 + float(count - 1) * 0.7), 0.0, 0.0) + carrier_to_goal * 0.12

func _nearest_forward_opponent(carrier: CharacterBody3D, goal_sign: int) -> CharacterBody3D:
	var nearest: CharacterBody3D
	var best_distance := INF
	var carrier_projection := carrier.global_position.z * float(goal_sign)
	for candidate in players:
		if int(candidate.get_meta("team")) == int(carrier.get_meta("team")) or bool(candidate.get_meta("is_keeper", false)):
			continue
		if candidate.global_position.z * float(goal_sign) < carrier_projection + 2.0:
			continue
		var distance := carrier.global_position.distance_to(candidate.global_position)
		if distance < best_distance:
			best_distance = distance
			nearest = candidate
	return nearest

func _ai_decide_with_ball(player: CharacterBody3D, delta: float) -> void:
	player.set_meta("ai_state", "carry")
	var team := int(player.get_meta("team"))
	var attack := _team_attack_sign(team)
	var goal_position := Vector3(0.0, 1.1, float(attack) * FIELD_HALF_LENGTH)
	var distance_to_goal := player.global_position.distance_to(goal_position)
	var pressure := _nearest_opponent_distance(player)
	if team == 0 and pending_player_request != "" and pending_request_time > 0.0:
		if _respond_to_player_request(player, distance_to_goal, pressure):
			return
	if action_cooldown > 0.0:
		return
	var decision_depth: int = Tuning.DIFFICULTY_DECISION_DEPTH[difficulty_level - 1]
	var in_shooting_range := distance_to_goal < 18.0
	var shot_lane_open := pressure > 2.2 or distance_to_goal < 13.0
	if in_shooting_range and shot_lane_open:
		player.set_meta("ai_state", "shoot")
		_shoot_from(player, attack, 0.62 if pressure < 3.0 else 0.72)
		return
	var forward_receiver := _choose_receiver(1, player) if decision_depth >= 2 else null
	if forward_receiver != null:
		var forward_gain := (forward_receiver.global_position.z - player.global_position.z) * float(attack)
		var lane_open := _passing_lane_open(player.global_position, forward_receiver.global_position)
		if lane_open and forward_gain >= 6.0 and (pressure < 4.5 or distance_to_goal < 30.0):
			player.set_meta("ai_state", "through_ball")
			_pass_from(player, forward_receiver, 1, 0.58)
			return
	# Recycle safely when pressed or when the forward lane is covered.
	var safe_receiver := _choose_receiver(0, player)
	if safe_receiver != null and _passing_lane_open(player.global_position, safe_receiver.global_position):
		var safe_forward_gain := (safe_receiver.global_position.z - player.global_position.z) * float(attack)
		if pressure < 3.4 or (forward_receiver == null and safe_forward_gain < 5.0):
			player.set_meta("ai_state", "recycle")
			_pass_from(player, safe_receiver, 0, 0.42)
			return
	if pressure < 1.4:
		player.set_meta("ai_state", "shield")
		player.set_meta("action_state", "shield")

func _ai_distribute_keeper(keeper: CharacterBody3D) -> void:
	var pressure := _nearest_opponent_distance(keeper)
	var short_receiver := _choose_receiver(0, keeper)
	if pressure > 4.5 and short_receiver != null and keeper.global_position.distance_to(short_receiver.global_position) < 20.0:
		_keeper_hand_throw(keeper, short_receiver)
		return
	if pressure < 8.0 and short_receiver != null:
		_pass_from(keeper, short_receiver, 0, 0.48)
		_set_message("Keeper · Short distribution")
		return
	var long_receiver := _choose_receiver(2, keeper)
	if long_receiver != null:
		_pass_from(keeper, long_receiver, 2, 0.78)
		_set_message("Keeper · Long kick")

func _keeper_hand_throw(keeper: CharacterBody3D, receiver: CharacterBody3D) -> void:
	var direction := receiver.global_position - keeper.global_position
	direction.y = 0.0
	if direction.is_zero_approx():
		return
	var target := receiver.global_position + Vector3(receiver.velocity.x, 0.0, receiver.velocity.z) * 0.35
	var flight := clampf(keeper.global_position.distance_to(target) / 15.0, 0.45, 1.25)
	var velocity := (target - keeper.global_position) / flight + Vector3.UP * 2.6
	_set_holder(null)
	ball.global_position = keeper.global_position + direction.normalized() * 0.45 + Vector3.UP * 1.25
	ball.linear_velocity = velocity.limit_length(19.0)
	ball.angular_velocity = Vector3.ZERO
	last_touch_team = int(keeper.get_meta("team"))
	last_touch_player = keeper
	_mark_offside_candidates(int(keeper.get_meta("team")))
	action_cooldown = 0.65
	_set_message("Keeper · Quick hand throw")

func _request_teammate(request: String) -> void:
	if holder == human_player:
		_set_message("You have the ball")
		return
	pending_player_request = request
	pending_request_time = 4.5
	var label := "short pass" if request == "short" else ("through ball" if request == "through" else "shot")
	_set_message("Requesting " + label)

func _respond_to_player_request(player: CharacterBody3D, distance_to_goal: float, pressure: float) -> bool:
	if team_trust < 35.0:
		return false
	var request := pending_player_request
	if request == "shoot":
		if distance_to_goal > 27.0 or pressure < 1.2:
			return false
		pending_player_request = ""
		pending_request_time = 0.0
		_shoot_from(player, _team_attack_sign(0), 0.72)
		_set_message("Teammate responds · Shot")
		return true
	var pass_type := 1 if request == "through" else 0
	var receiver := human_player
	if not _passing_lane_open(player.global_position, receiver.global_position):
		return false
	if request == "through" and (human_player.global_position.z - player.global_position.z) * float(_team_attack_sign(0)) < 1.5:
		return false
	pending_player_request = ""
	pending_request_time = 0.0
	_pass_from(player, receiver, pass_type, 0.56)
	_set_message("Teammate responds · Pass")
	return true

func _mark_offside_candidates(team: int) -> void:
	var threshold := MatchRules.offside_threshold(team, attack_sign, ball.global_position, players)
	var candidates: Dictionary = {}
	for player in team_players[team]:
		if player == holder or bool(player.get_meta("is_keeper", false)):
			continue
		candidates[player.get_instance_id()] = MatchRules.is_in_offside_position(player, threshold, team, attack_sign)
	offside_candidates[team] = candidates

func _register_offside(team: int, offending_player: CharacterBody3D) -> void:
	var restart_point := ball.global_position
	if offending_player != null:
		restart_point = offending_player.global_position
		restart_point.y = BALL_RADIUS + 0.02
	_set_holder(null)
	offside_candidates.clear()
	match_rating = maxf(4.0, match_rating - 0.08)
	_begin_restart("offside", 1 - team, restart_point)

func _award_foul(fouling_team: int, location: Vector3) -> void:
	var awarded_team := 1 - fouling_team
	var is_penalty := MatchRules.penalty_area_contains(location, fouling_team, attack_sign)
	var restart_kind := "penalty" if is_penalty else "free_kick"
	var restart_point := location
	if is_penalty:
		var goal_sign := -attack_sign if fouling_team == 0 else attack_sign
		restart_point = Vector3(0.0, BALL_RADIUS + 0.02, float(goal_sign) * (FIELD_HALF_LENGTH - 11.0))
	if fouling_team == 0:
		yellow_cards[0] += 1
		var personal_cards := int(human_player.get_meta("yellow_cards", 0)) + 1
		human_player.set_meta("yellow_cards", personal_cards)
		if personal_cards >= 2:
			human_player.set_meta("sent_off", true)
			_set_message("Second yellow · Sent off")
	match_rating = maxf(4.0, match_rating - 0.2)
	_begin_restart(restart_kind, awarded_team, restart_point)

func _begin_restart(kind: String, team: int, location: Vector3) -> void:
	offside_candidates.clear()
	last_pass_assister = null
	restart_type = kind
	restart_team = team
	restart_position = location
	penalty_live = false
	charge_key = KEY_NONE
	phase_before_pause = "second_half" if match_phase == "second_half" else "first_half"
	match_phase = "restart"
	restart_countdown = 1.25 if kind in ["kick_off", "penalty"] else 0.7
	var team_name := "Blue" if team == 0 else "Red"
	restart_message = "%s · %s · Enter to restart now" % [kind.replace("_", " ").capitalize(), team_name]
	_set_message(restart_message)
	_set_holder(null)
	ball.global_position = location
	ball.linear_velocity = Vector3.ZERO
	ball.angular_velocity = Vector3.ZERO
	ball.sleeping = true

func _perform_restart() -> void:
	restart_countdown = 0.0
	var kicker: CharacterBody3D
	if restart_type == "kick_off":
		for player in players:
			player.global_position = _home_position_for(player)
			player.velocity = Vector3.ZERO
		kicker = human_player if restart_team == 0 else team_players[1][9]
		kicker.global_position = Vector3(0.0, 0.92, -float(_team_attack_sign(restart_team)) * 0.75)
		ball.global_position = Vector3(0.0, BALL_RADIUS + 0.02, 0.0)
		_set_holder(kicker)
	else:
		kicker = human_player if restart_team == 0 and human_player.global_position.distance_to(restart_position) < 18.0 else _nearest_restart_player(restart_team, restart_position)
		if kicker == null:
			kicker = human_player if restart_team == 0 else team_players[restart_team][9]
		kicker.global_position = restart_position + Vector3(0.0, 0.9, -float(_team_attack_sign(restart_team)) * 0.8)
		ball.global_position = restart_position
		_set_holder(kicker)
	ball.sleeping = false
	ball_step_start = ball.global_position
	penalty_live = restart_type == "penalty"
	if penalty_live:
		var goal_sign := -_team_attack_sign(restart_team)
		var lane := 0
		for player in players:
			if player == kicker or bool(player.get_meta("is_keeper", false)):
				continue
			var team_offset := -4.0 if int(player.get_meta("team")) == restart_team else 4.0
			player.global_position = Vector3(team_offset + float(lane % 5 - 2) * 2.5, 0.92, float(goal_sign) * (FIELD_HALF_LENGTH - 22.0 - float(lane / 5) * 2.0))
			player.velocity = Vector3.ZERO
			lane += 1
	match_phase = phase_before_pause
	_set_message("Play · " + restart_type.replace("_", " "))

func _nearest_restart_player(team: int, location: Vector3) -> CharacterBody3D:
	var best: CharacterBody3D
	var distance := INF
	for player in team_players[team]:
		if bool(player.get_meta("is_keeper", false)):
			continue
		var current: float = player.global_position.distance_to(location)
		if current < distance:
			distance = current
			best = player
	return best

func _nearest_opponent_distance(player: CharacterBody3D) -> float:
	var opponent_team := 1 - int(player.get_meta("team"))
	var best := INF
	for opponent in team_players[opponent_team]:
		best = minf(best, player.global_position.distance_to(opponent.global_position))
	return best

func _shooting_pressure_penalty(shooter: CharacterBody3D, aim_direction: Vector3) -> float:
	var opponents: Array = team_players[1 - int(shooter.get_meta("team"))]
	var penalty := 0.0
	var cone_cosine := cos(deg_to_rad(62.0))
	for opponent in opponents:
		var to_opponent: Vector3 = opponent.global_position - shooter.global_position
		to_opponent.y = 0.0
		var distance: float = to_opponent.length()
		if distance >= 5.5 or distance < 0.01:
			continue
		var alignment: float = aim_direction.dot(to_opponent.normalized())
		var in_shot_cone := maxf(0.0, (alignment - cone_cosine) / (1.0 - cone_cosine))
		var closeness := 1.0 - distance / 5.5
		penalty = maxf(penalty, in_shot_cone * closeness * 8.0)
	return penalty

func _manual_aim_direction(passer: CharacterBody3D) -> Vector3:
	if passer != human_player:
		return Vector3.ZERO
	var side := 0.0
	var forward := 0.0
	if Input.is_physical_key_pressed(KEY_A): side -= 1.0
	if Input.is_physical_key_pressed(KEY_D): side += 1.0
	if Input.is_physical_key_pressed(KEY_W): forward += 1.0
	if Input.is_physical_key_pressed(KEY_S): forward -= 1.0
	if side == 0.0 and forward == 0.0:
		return Vector3.ZERO
	return _relative_direction(side, forward, int(passer.get_meta("team"))).normalized()

func _passing_lane_open(start: Vector3, finish: Vector3) -> bool:
	var team := int(holder.get_meta("team")) if holder != null else 0
	return TeamAI.passing_lane_open(start, finish, team_players[1 - team])

func _handle_match_action(key: Key, charge: float = 0.45) -> void:
	if penalty_live and key != KEY_L:
		return
	if key == KEY_J:
		_pass_ball(0, charge)
	elif key == KEY_K:
		_pass_ball(1, charge)
	elif key == KEY_I:
		_pass_ball(2, charge)
	elif key == KEY_L:
		if Input.is_physical_key_pressed(KEY_F):
			_fake_shot()
		else:
			_shoot_from(human_player, _team_attack_sign(0), charge)
	elif key == KEY_E:
		_tackle(false)
	elif key == KEY_R:
		_start_slide_tackle()
	elif key == KEY_T:
		_request_teammate("short")
	elif key == KEY_Y:
		_request_teammate("through")
	elif key == KEY_U:
		_request_teammate("shoot")
	elif key == KEY_SPACE:
		_head_ball()
	elif key == KEY_A and Input.is_physical_key_pressed(KEY_F):
		_do_skill(-1.0, 0.0)
	elif key == KEY_D and Input.is_physical_key_pressed(KEY_F):
		_do_skill(1.0, 0.0)
	elif key == KEY_W and Input.is_physical_key_pressed(KEY_F):
		_do_skill(0.0, 1.0)
	elif key == KEY_S and Input.is_physical_key_pressed(KEY_F):
		_do_skill(0.0, -1.0)

func _pass_ball(pass_type: int, charge: float = 0.45) -> void:
	if holder != human_player or action_cooldown > 0.0:
		return
	var target := _choose_receiver(pass_type, human_player)
	if target == null:
		return
	_pass_from(human_player, target, pass_type, charge)

func _pass_from(passer: CharacterBody3D, receiver: CharacterBody3D, pass_type: int, charge: float) -> void:
	var team := int(passer.get_meta("team"))
	var attack := _team_attack_sign(team)
	var attributes: Resource = passer.get_meta("attributes")
	var aim := receiver.global_position - ball.global_position
	var distance := maxf(aim.length(), 1.0)
	var speed := lerpf(8.0, 18.0, charge) if pass_type == 0 else (lerpf(12.0, 23.0, charge) if pass_type == 1 else lerpf(15.0, 26.0, charge))
	if pass_type == 1:
		var flight_time := distance / maxf(speed, 1.0)
		aim += receiver.velocity * flight_time + Vector3(0, 0, float(attack) * 4.5)
	elif pass_type == 2:
		aim += Vector3(0, 0, float(attack) * 2.5)
	var manual_aim := _manual_aim_direction(passer)
	if not manual_aim.is_zero_approx():
		aim = manual_aim.lerp(aim.normalized(), 0.16).normalized() * distance
	var skill := float(attributes.short_pass if pass_type == 0 else (attributes.long_pass if pass_type == 1 else attributes.crossing))
	var pressure := _nearest_opponent_distance(passer)
	var difficulty_assist: float = Tuning.DIFFICULTY_ASSIST[difficulty_level - 1] if passer == human_player else 1.0
	var error_angle := deg_to_rad((lerpf(15.0, 2.0, skill / 100.0) + (5.0 if pressure < 2.0 else 0.0)) * (1.35 - difficulty_assist * 0.55))
	error_angle += deg_to_rad(_preferred_foot_error_degrees(passer, aim, 2.0))
	if passer != human_player and randf() < Tuning.DIFFICULTY_ERROR_CHANCE[difficulty_level - 1]:
		error_angle += deg_to_rad(randf_range(2.0, 9.0))
	var deviation := randf_range(-error_angle, error_angle)
	var launch := aim.normalized().rotated(Vector3.UP, deviation) * speed
	if pass_type == 2:
		launch.y += lerpf(4.0, 10.0, charge)
	else:
		launch.y += 0.25
	_mark_offside_candidates(team)
	_release_ball(launch, passer)
	ball.set_meta("last_pass_type", pass_type)
	ball.set_meta("last_pass_player", passer.get_instance_id())
	var curve_strength := lerpf(2.0, 12.0, float(attributes.curve) / 100.0)
	ball.angular_velocity = Vector3(randf_range(-3.0, 3.0), curve_strength * signf(aim.x), randf_range(-3.0, 3.0))
	_set_message("Through ball" if pass_type == 1 else ("Lofted pass" if pass_type == 2 else "Pass"))
	action_cooldown = 0.32
	if passer == human_player:
		match_rating = minf(10.0, match_rating + 0.01)
	last_pass_assister = passer

func _preferred_foot_error_degrees(kicker: CharacterBody3D, aim: Vector3, penalty: float) -> float:
	if kicker != human_player or aim.is_zero_approx():
		return 0.0
	var attributes: Resource = kicker.get_meta("attributes")
	var local_aim := (kicker.global_transform.basis.inverse() * aim).normalized()
	var preferred_foot := str(attributes.preferred_foot)
	var crosses_body := (preferred_foot == "Right" and local_aim.x < -0.2) or (preferred_foot == "Left" and local_aim.x > 0.2)
	return penalty if crosses_body else 0.0

func _choose_receiver(pass_type: int, passer: CharacterBody3D = null) -> CharacterBody3D:
	if passer == null:
		passer = human_player
	var team := int(passer.get_meta("team"))
	var decision_depth: int = Tuning.DIFFICULTY_DECISION_DEPTH[difficulty_level - 1]
	return TeamAI.choose_receiver(team_players[team], team_players[1 - team], passer, pass_type, _team_attack_sign(team), ball.global_position, decision_depth, _manual_aim_direction(passer))

func _shoot_from(shooter: CharacterBody3D, direction_sign: int, charge: float = 0.6) -> void:
	if holder != shooter or action_cooldown > 0.0:
		return
	var goal := Vector3(0, 1.05, float(direction_sign) * FIELD_HALF_LENGTH)
	if shooter == human_player:
		var manual_aim := _manual_aim_direction(shooter)
		goal.x = clampf(manual_aim.x * 3.2, -3.0, 3.0)
		if Input.is_physical_key_pressed(KEY_W):
			goal.y = 1.85
		elif Input.is_physical_key_pressed(KEY_S):
			goal.y = 0.42
	var aim := goal - ball.global_position
	var attributes: Resource = shooter.get_meta("attributes")
	var pressure := _nearest_opponent_distance(shooter)
	var stamina_ratio := float(shooter.get_meta("stamina", 100.0)) / 100.0
	var skill := float(attributes.finishing + attributes.composure + attributes.balance) / 3.0 * lerpf(0.68, 1.0, stamina_ratio)
	var difficulty_assist: float = Tuning.DIFFICULTY_ASSIST[difficulty_level - 1] if shooter == human_player else 1.0
	var error_degrees := lerpf(19.0, 2.2, skill / 100.0) + (7.0 if pressure < 2.0 else 0.0)
	var body_forward := shooter.global_transform.basis.z * -1.0
	var aim_flat := Vector3(aim.x, 0.0, aim.z).normalized()
	var alignment_dot := clampf(body_forward.dot(aim_flat), -1.0, 1.0)
	error_degrees += rad_to_deg(acos(alignment_dot)) * 0.08
	error_degrees += _shooting_pressure_penalty(shooter, aim_flat)
	error_degrees += _preferred_foot_error_degrees(shooter, aim, 2.5)
	var error := deg_to_rad(error_degrees * (1.35 - difficulty_assist * 0.55))
	if shooter != human_player and randf() < Tuning.DIFFICULTY_ERROR_CHANCE[difficulty_level - 1]:
		error += deg_to_rad(randf_range(2.0, 8.0))
	var direction := aim.normalized().rotated(Vector3.UP, randf_range(-error, error))
	var power := lerpf(14.0, 29.0, charge) * lerpf(0.78, 1.08, float(attributes.shot_power) / 100.0)
	var lift := 0.04 + charge * charge * 0.16 + (1.0 - float(attributes.finishing) / 100.0) * 0.2
	var overcharge_ratio := clampf((charge - 0.8) / 0.2, 0.0, 1.0)
	var overhit := overcharge_ratio > 0.0 and randf() < overcharge_ratio * 0.72
	if overhit:
		lift += randf_range(0.14, 0.42) * overcharge_ratio
	direction.y += lift
	direction = direction.normalized()
	_mark_offside_candidates(int(shooter.get_meta("team")))
	_release_ball(direction * power, shooter)
	ball.set_meta("last_pass_player", -1)
	var shot_curve := lerpf(2.0, 14.0, float(attributes.curve) / 100.0)
	ball.angular_velocity = Vector3(randf_range(-2.0, 2.0), shot_curve * signf(goal.x - shooter.global_position.x), randf_range(-2.0, 2.0))
	_set_message("Overhit · High" if overhit else "Shot")
	action_cooldown = 0.45
	if shooter == human_player:
		match_rating = minf(10.0, match_rating + 0.04)

func _fake_shot() -> void:
	if holder != human_player or action_cooldown > 0.0:
		return
	var side := _relative_direction(1.0, 0.0, 0)
	var push := side * 2.0 + Vector3(0, 0, float(_team_attack_sign(0)) * 1.0)
	ball.apply_central_impulse((push - ball.linear_velocity) * ball.mass)
	human_player.set_meta("action_state", "fake_shot")
	_set_message("Fake shot")
	action_cooldown = 0.55

func _do_skill(side_input: float, forward_input: float) -> void:
	if holder != human_player or action_cooldown > 0.0 or human_recovery_time > 0.0 or move_remaining > 0.0:
		return
	var offset := ball.global_position - human_player.global_position
	offset.y = 0.0
	if offset.length() > 1.55 or ball.global_position.y > 0.7:
		return
	move_start = human_player.global_position
	move_direction = _relative_direction(side_input, forward_input, 0).normalized()
	move_remaining = FEINT_SECONDS + CUT_SECONDS
	move_defender = _nearest_opponent_to(move_start, 0)
	move_gap = move_start.distance_to(move_defender.global_position) if move_defender else INF
	move_started_behind = move_defender != null and (move_start - move_defender.global_position).dot(move_direction) < 0.0
	# A stretched touch or a fast change of direction exposes the ball for longer.
	var speed := human_player.velocity.length()
	var turn := 1.0 - maxf(0.0, human_player.velocity.normalized().dot(move_direction))
	move_exposure = clampf((offset.length() - 0.7) * 0.65 + speed * turn * 0.075, 0.0, 1.0)
	dribble_touch_timer = move_remaining
	action_cooldown = move_remaining + 0.16
	human_player.velocity *= 0.12 if forward_input < 0.0 else 0.55
	ball.linear_velocity *= 0.25
	_set_message("Cut" if side_input != 0 else ("Burst" if forward_input > 0 else "Drag back"))

func _advance_dribble_move(delta: float) -> void:
	if move_remaining <= 0.0:
		return
	var winding_up := move_remaining > CUT_SECONDS
	move_remaining = maxf(0.0, move_remaining - delta)
	if winding_up and move_remaining <= CUT_SECONDS:
		var forward := move_direction.z * attack_sign
		var pace := 5.5 if forward > 0.0 else (2.8 if forward < 0.0 else 4.0)
		human_player.velocity = move_direction * pace
		ball.apply_central_impulse((move_direction * (pace + 0.9 + move_exposure) - ball.linear_velocity) * ball.mass)
	if move_remaining == 0.0 and move_gap < 3.2 and move_defender != null:
		var progress := (human_player.global_position - move_start).dot(move_direction)
		var gap := human_player.global_position.distance_to(move_defender.global_position)
		var finished_ahead := (human_player.global_position - move_defender.global_position).dot(move_direction) > 0.0
		if progress > 0.45 and (gap > move_gap + 0.2 or (move_started_behind and finished_ahead)):
			match_rating = minf(10.0, match_rating + 0.08)
			career_dribble_moves += 1
			_set_message("Dribble successful")

func _tackle(sliding: bool) -> void:
	if (action_cooldown > 0.0 and not sliding) or (holder != null and int(holder.get_meta("team")) == 0):
		return
	var distance := human_player.global_position.distance_to(ball.global_position)
	var range_limit := 3.15 if sliding else 1.55
	var attributes: Resource = human_player.get_meta("attributes")
	if holder == null:
		if distance <= (range_limit if sliding else 1.2):
			var poke_direction := Vector3(ball.global_position.x - human_player.global_position.x, 0.0, ball.global_position.z - human_player.global_position.z).normalized()
			ball.apply_central_impulse(poke_direction * ball.mass * (5.0 if sliding else 2.4))
			_set_message("Ball challenged")
		else:
			human_recovery_time = 0.65 if sliding else 0.35
			action_cooldown = 0.7 if sliding else 0.52
		if distance <= (range_limit if sliding else 1.2):
			action_cooldown = 0.7 if sliding else 0.52
		return
	var challenged_player := holder
	var target_attributes: Resource = challenged_player.get_meta("attributes")
	var advantage := float(attributes.tackling - target_attributes.dribbling)
	var facing := human_player.global_transform.basis.z * -1.0
	var to_target := (challenged_player.global_position - human_player.global_position).normalized()
	var facing_bonus := clampf(facing.dot(to_target), -1.0, 1.0) * 0.12
	var success_chance := clampf(0.52 + advantage * 0.004 - distance * 0.12 + facing_bonus, 0.12, 0.82)
	if distance <= range_limit and randf() <= success_chance:
		ball.apply_central_impulse(Vector3(0.0, 0.0, float(_team_attack_sign(0)) * 1.2) * ball.mass)
		_set_holder(human_player)
		_set_message("Tackle won")
		match_rating = minf(10.0, match_rating + 0.18)
	else:
		human_recovery_time = 0.72 if sliding else 0.42
		_set_message("Tackle missed · Recovering")
	if sliding:
		var approach := Vector3(challenged_player.global_position.x - human_player.global_position.x, 0.0, challenged_player.global_position.z - human_player.global_position.z).normalized()
		var collision_angle := facing.dot(approach)
		var body_before_ball := human_player.global_position.distance_to(challenged_player.global_position) + 0.2 < distance
		if distance < 2.3 and body_before_ball and (randf() < 0.3 or collision_angle < 0.0):
			_award_foul(0, challenged_player.global_position)
			human_recovery_time = 1.0
	action_cooldown = 0.7 if sliding else 0.52
	if not sliding and distance > 0.85:
		var lunge := ball.global_position - human_player.global_position
		lunge.y = 0.0
		skill_push = lunge.normalized() * 5.0
		skill_time = 0.12

func _resolve_slide_contact() -> void:
	if holder == null or float(human_player.get_meta("slide_timer", 0.0)) <= 0.0:
		return
	var target := holder
	var ball_distance := human_player.global_position.distance_to(ball.global_position)
	var body_distance := human_player.global_position.distance_to(target.global_position)
	if ball_distance < 1.35 and ball_distance <= body_distance + 0.25:
		_tackle(true)
	elif body_distance < 1.05 and body_distance + 0.2 < ball_distance:
		var approach := (target.global_position - human_player.global_position).normalized()
		var facing := human_player.global_transform.basis.z * -1.0
		if facing.dot(approach) < 0.35 or randf() < 0.12:
			_award_foul(0, target.global_position)
			human_player.set_meta("slide_timer", 0.0)
			human_recovery_time = 1.0
			slide_recovery_pending = false

func _start_slide_tackle() -> void:
	if (holder != null and int(holder.get_meta("team")) == 0) or action_cooldown > 0.0 or human_recovery_time > 0.0:
		return
	var slide_x := 0.0
	var slide_forward := 0.0
	if Input.is_physical_key_pressed(KEY_A): slide_x -= 1.0
	if Input.is_physical_key_pressed(KEY_D): slide_x += 1.0
	if Input.is_physical_key_pressed(KEY_W): slide_forward += 1.0
	if Input.is_physical_key_pressed(KEY_S): slide_forward -= 1.0
	var slide_direction := _relative_direction(slide_x, slide_forward, 0)
	if slide_direction.is_zero_approx():
		slide_direction = human_player.global_transform.basis.z * -1.0
	slide_direction.y = 0.0
	slide_direction = slide_direction.normalized()
	human_player.set_meta("slide_direction", slide_direction)
	human_player.set_meta("slide_timer", 0.42)
	human_player.velocity = slide_direction * 10.0
	slide_recovery_pending = true
	action_cooldown = 0.88

func _head_ball() -> void:
	if ball.global_position.y < 0.85 or human_player.global_position.distance_to(ball.global_position) > 2.7:
		return
	var goal := Vector3(0, 1.8, float(_team_attack_sign(0)) * (FIELD_HALF_LENGTH + 2.0))
	var aim := goal - ball.global_position
	_set_holder(null)
	ball.linear_velocity = aim.normalized() * 16.0 + Vector3.UP * 2.0
	_set_message("Header")

func _release_ball(velocity: Vector3, kicker: CharacterBody3D = null) -> void:
	_set_holder(null)
	ball.global_position.y = maxf(ball.global_position.y, BALL_RADIUS + 0.12)
	ball.linear_velocity = velocity
	ball.angular_velocity = Vector3.ZERO
	if kicker != null:
		last_touch_team = int(kicker.get_meta("team"))
		last_touch_player = kicker
		var body_forward := kicker.global_transform.basis.z * -1.0
		ball.global_position = kicker.global_position + body_forward * 0.72 + Vector3.UP * 0.18
		ball.linear_velocity = velocity + Vector3(kicker.velocity.x, 0.0, kicker.velocity.z) * 0.18
	ball_step_start = ball.global_position

func _set_holder(new_holder) -> void:
	if new_holder != human_player:
		move_remaining = 0.0
		move_defender = null
	var previous_holder := holder
	var previous_touch_team := last_touch_team
	holder = new_holder
	ball.freeze = false
	if previous_holder != null and previous_holder != new_holder:
		previous_holder.set_meta("action_state", "idle")
	if holder != null:
		if previous_touch_team >= 0 and int(holder.get_meta("team")) != previous_touch_team:
			offside_candidates.clear()
		if int(holder.get_meta("team")) != 0:
			last_pass_assister = null
		last_touch_team = int(holder.get_meta("team"))
		last_touch_player = holder
		dribble_touch_timer = 0.0
		holder.set_meta("action_state", "controlling")

func _dribble_ball(delta: float) -> void:
	if holder == null:
		return
	dribble_touch_timer -= delta
	var player_velocity := Vector3(holder.velocity.x, 0.0, holder.velocity.z)
	var sprinting := holder == human_player and Input.is_physical_key_pressed(KEY_SHIFT)
	var close_control := holder == human_player and Input.is_physical_key_pressed(KEY_Q)
	var desired_distance := 0.62 if close_control else (1.28 if sprinting else 0.82)
	var forward := player_velocity.normalized() if player_velocity.length() > 0.3 else holder.global_transform.basis.z * -1.0
	var desired := holder.global_position + forward * desired_distance + Vector3.UP * BALL_RADIUS
	var separation := ball.global_position.distance_to(holder.global_position)
	if separation > 2.0:
		_set_holder(null)
		return
	if dribble_touch_timer <= 0.0 and ball.global_position.y < 0.7:
		var desired_velocity := player_velocity + forward * (2.2 if sprinting else 1.1)
		var correction := (desired - ball.global_position) * 2.8 + (desired_velocity - ball.linear_velocity) * 0.55
		ball.apply_central_impulse(correction.limit_length(4.0) * ball.mass)
		dribble_touch_timer = 0.18 if sprinting else (0.25 if close_control else 0.22)

func _resolve_possession() -> void:
	if holder != null:
		var opponents: Array = team_players[1] if int(holder.get_meta("team")) == 0 else team_players[0]
		if holder != human_player and int(holder.get_meta("team")) == 1 and Input.is_physical_key_pressed(KEY_V) and action_cooldown <= 0.0:
			var offset := human_player.global_position - ball.global_position
			var facing := human_player.global_transform.basis.z * -1.0
			var facing_ball := facing.dot((ball.global_position - human_player.global_position).normalized())
			var jockey_range := 1.15 + float(human_player.get_meta("attributes").tackling) * 0.004
			if offset.length() <= jockey_range and facing_ball > 0.45:
				var attack_attributes: Resource = holder.get_meta("attributes")
				var tackle_attributes: Resource = human_player.get_meta("attributes")
				var chance := clampf(0.06 + float(tackle_attributes.tackling - attack_attributes.dribbling) * 0.002, 0.025, 0.18)
				if randf() < chance:
					_set_holder(human_player)
					_set_message("Jockey · Ball won")
					match_rating = minf(10.0, match_rating + 0.1)
					action_cooldown = 0.28
					return
		for opponent in opponents:
			if move_remaining > 0.0 and ball.global_position.y < 0.7:
				var to_ball: Vector3 = ball.global_position - opponent.global_position
				to_ball.y = 0.0
				var defending: Resource = opponent.get_meta("attributes")
				var control: Resource = human_player.get_meta("attributes")
				var reach := clampf(0.68 + move_exposure * 0.35 + (defending.tackling - control.dribbling) * 0.003, 0.52, 1.15)
				if to_ball.length_squared() <= reach * reach:
					_set_holder(opponent)
					_set_message("Dribble blocked")
					return
			if opponent.global_position.distance_to(ball.global_position) < 0.78:
				_set_holder(opponent)
				return
		return
	if _try_pass_interception():
		return
	if ball.global_position.y > 1.5 or ball.linear_velocity.length() > 24.0:
		return
	var nearest: CharacterBody3D
	var nearest_distance := 1.0
	for p in players:
		if ball.global_position.y > 0.85 and bool(p.get_meta("is_keeper", false)):
			continue
		var distance := p.global_position.distance_to(ball.global_position)
		if distance < nearest_distance:
			nearest = p
			nearest_distance = distance
	if nearest != null:
		var team := int(nearest.get_meta("team"))
		if bool(offside_candidates.get(team, {}).get(nearest.get_instance_id(), false)):
			_register_offside(team, nearest)
			return
		_apply_first_touch(nearest)
		_set_holder(nearest)

func _apply_first_touch(player: CharacterBody3D) -> void:
	if last_touch_player == human_player and last_touch_team == 0 and player != human_player and int(ball.get_meta("last_pass_player", -1)) == human_player.get_instance_id():
		career_completed_passes += 1
		var completed_type := int(ball.get_meta("last_pass_type", 0))
		match_rating = minf(10.0, match_rating + (0.16 if completed_type == 1 else 0.1))
	var attributes: Resource = player.get_meta("attributes")
	var control := float(attributes.first_touch + attributes.ball_control) * 0.005
	var sprinting := player == human_player and Input.is_physical_key_pressed(KEY_SHIFT)
	if sprinting:
		control *= 0.68
	var incoming := ball.linear_velocity
	var preferred := Vector3(player.velocity.x, 0.0, player.velocity.z)
	if preferred.length() < 0.4:
		preferred = player.global_transform.basis.z * -1.0
	ball.linear_velocity = incoming.lerp(preferred * minf(incoming.length() * 0.55, 6.0), clampf(control, 0.0, 0.9))
	if control < 0.3:
		ball.linear_velocity += Vector3(randf_range(-1.5, 1.5), 0.0, randf_range(-1.5, 1.5))
	if player == human_player:
		if last_touch_player != human_player or last_touch_team != 0:
			match_rating = minf(10.0, match_rating + 0.02)
		if last_touch_team == 0:
			team_trust = minf(100.0, team_trust + 0.35)

func _try_pass_interception() -> bool:
	var velocity := ball.linear_velocity
	var horizontal_velocity := Vector3(velocity.x, 0.0, velocity.z)
	if horizontal_velocity.length() < 3.0:
		return false
	if ball.global_position.y > 2.15:
		return false
	var start := ball.global_position
	var finish := start + horizontal_velocity.normalized() * minf(horizontal_velocity.length() * 0.22, 6.0)
	for player in players:
		if player == last_touch_player and player.global_position.distance_to(start) < 1.8:
			continue
		var segment := finish - start
		var projection := clampf((player.global_position - start).dot(segment) / maxf(segment.length_squared(), 0.001), 0.0, 1.0)
		var closest_point := start + segment * projection
		var reach := 0.38 + float(player.get_meta("attributes").interceptions) * 0.0045
		if player.global_position.distance_to(closest_point) > reach:
			continue
		var travel_direction := horizontal_velocity.normalized()
		var player_forward := player.global_transform.basis.z * -1.0
		if player_forward.dot(travel_direction) < -0.25:
			continue
		var attributes: Resource = player.get_meta("attributes")
		var intercept_chance := clampf(0.42 + float(attributes.interceptions) * 0.004, 0.45, 0.86)
		if randf() > intercept_chance:
			continue
		var team := int(player.get_meta("team"))
		if bool(offside_candidates.get(team, {}).get(player.get_instance_id(), false)):
			_register_offside(team, player)
			return true
		ball.linear_velocity *= 0.48
		_set_holder(player)
		if player == human_player:
			career_interceptions += 1
			match_rating = minf(10.0, match_rating + 0.12)
		_set_message("Pass intercepted")
		return true
	return false

func _check_goal_or_out() -> void:
	if not MatchRules.is_out(ball.global_position):
		return
	var crossing := MatchRules.first_exit(ball_step_start, ball.global_position)
	var location: Vector3 = crossing.point
	if crossing.end_line and MatchRules.inside_goal_mouth(location):
		_register_goal(0 if signf(location.z) == attack_sign else 1)
		return
	location.y = BALL_RADIUS + 0.02
	var restart_kind := "throw_in"
	var team := 1 - last_touch_team if last_touch_team >= 0 else 1
	if crossing.end_line:
		var end_attack_team := 0 if signf(location.z) == float(attack_sign) else 1
		if last_touch_team == end_attack_team:
			restart_kind = "goal_kick"
			team = 1 - end_attack_team
			location.x = 0.0
			location.z = signf(location.z) * (FIELD_HALF_LENGTH - 5.5)
		else:
			restart_kind = "corner"
			team = end_attack_team
			location.x = signf(location.x) * (FIELD_HALF_WIDTH - 0.5)
			location.z = signf(location.z) * (FIELD_HALF_LENGTH - 0.5)
	else:
		location.x = signf(location.x) * (FIELD_HALF_WIDTH - 0.12)
		location.z = clampf(location.z, -FIELD_HALF_LENGTH, FIELD_HALF_LENGTH)
	_begin_restart(restart_kind, team, location)

func _try_goalkeeper_save(goal_side: int, scoring_team: int) -> bool:
	var defending_team := 1 - scoring_team
	var keeper: CharacterBody3D = team_players[defending_team][0]
	var distance := keeper.global_position.distance_to(ball.global_position)
	var attributes: Resource = keeper.get_meta("attributes")
	var stamina_ratio := float(keeper.get_meta("stamina", 100.0)) / 100.0
	var incoming_speed := ball.linear_velocity.length()
	var reach := GoalkeeperAI.save_radius(attributes, distance, stamina_ratio, incoming_speed, difficulty_level)
	if distance > reach:
		return false
	var skill := float(attributes.goalkeeper_reflexes + attributes.goalkeeper_positioning) * 0.5
	var reaction := GoalkeeperAI.reaction_delay(attributes, distance, incoming_speed, difficulty_level)
	var save_chance := clampf(0.86 + skill * 0.0015 - reaction * 0.28 - incoming_speed * 0.006, 0.2, 0.95)
	if randf() > save_chance:
		return false
	var offset_from_keeper := ball.global_position - keeper.global_position
	var can_catch := incoming_speed < 12.0 and absf(offset_from_keeper.x) < 1.15 and ball.global_position.y < 1.6
	if can_catch:
		ball.linear_velocity = Vector3.ZERO
		ball.angular_velocity = Vector3.ZERO
		ball.global_position = keeper.global_position + Vector3(0.0, 1.1, -float(goal_side) * 0.8)
		_set_holder(keeper)
		keeper.set_meta("distribution_timer", 0.9)
		_set_message("Keeper · Catch")
		if defending_team == 0:
			match_rating = minf(10.0, match_rating + 0.06)
		return true
	var side := -signf(ball.global_position.x - keeper.global_position.x)
	if is_zero_approx(side):
		side = 1.0 if randf() > 0.5 else -1.0
	var away_from_goal := Vector3(side, 0.0, -float(goal_side) * 0.35).normalized()
	ball.linear_velocity = away_from_goal * maxf(8.0, incoming_speed * 0.5) + Vector3.UP * 3.2
	ball.angular_velocity = Vector3(4.0, 5.0, -3.0)
	_set_holder(null)
	last_touch_team = defending_team
	last_touch_player = keeper
	_set_message("Keeper · Parried wide")
	if defending_team == 0:
		match_rating = minf(10.0, match_rating + 0.05)
	return true

func _register_goal(scoring_team: int) -> void:
	if scoring_team == 0:
		home_score += 1
		if last_touch_player == human_player:
			career_goals += 1
			match_rating = minf(10.0, match_rating + 0.12)
		elif last_pass_assister == human_player:
			career_assists += 1
			match_rating = minf(10.0, match_rating + 0.16)
	else:
		away_score += 1
	last_pass_assister = null
	match_rating = minf(10.0, match_rating + (0.8 if scoring_team == 0 else 0.0))
	_set_message("GOAL · Blue" if scoring_team == 0 else "GOAL · Red")
	_begin_restart("kick_off", 1 - scoring_team, Vector3(0.0, BALL_RADIUS + 0.02, 0.0))

func _reset_ball_to_center() -> void:
	offside_candidates.clear()
	charge_key = KEY_NONE
	skill_time = 0.0
	skill_push = Vector3.ZERO
	action_cooldown = 0.0
	human_recovery_time = 0.0
	slide_recovery_pending = false
	human_player.set_meta("slide_timer", 0.0)
	pending_player_request = ""
	pending_request_time = 0.0
	last_pass_assister = null
	_set_holder(null)
	ball.global_position = Vector3(0, BALL_RADIUS + 0.05, 0)
	ball.linear_velocity = Vector3.ZERO
	ball.angular_velocity = Vector3.ZERO
	ball.sleeping = false

func _start_match() -> void:
	home_score = 0
	away_score = 0
	attack_sign = 1
	phase_before_pause = "first_half"
	half_elapsed_seconds = 0.0
	match_rating = 6.0
	career_goals = 0
	career_assists = 0
	career_interceptions = 0
	career_completed_passes = 0
	career_dribble_moves = 0
	sprint_load_seconds = 0.0
	last_pass_assister = null
	yellow_cards = [0, 0]
	team_trust = 65.0
	pending_player_request = ""
	pending_request_time = 0.0
	for player in players:
		player.global_position = _home_position_for(player)
		player.velocity = Vector3.ZERO
		player.set_meta("stamina", player.get_meta("initial_stamina"))
		player.set_meta("yellow_cards", 0)
		player.set_meta("sent_off", false)
	_reset_ball_to_center()
	match_phase = "first_half"
	restart_type = "kick_off"
	restart_team = 0
	restart_position = Vector3(0.0, BALL_RADIUS + 0.02, 0.0)
	_perform_restart()
	_set_message("Kick-off")

func _start_second_half() -> void:
	attack_sign = -1
	phase_before_pause = "second_half"
	half_elapsed_seconds = 0.0
	for p in players:
		p.global_position = _home_position_for(p)
		p.velocity = Vector3.ZERO
		p.set_meta("stamina", minf(100.0, float(p.get_meta("stamina", 100.0)) + 24.0))
	_reset_ball_to_center()
	match_phase = "second_half"
	restart_type = "kick_off"
	restart_team = 1
	restart_position = Vector3(0.0, BALL_RADIUS + 0.02, 0.0)
	_perform_restart()
	_set_message("Second half · Kick-off")

func _reset_match() -> void:
	for i in range(team_players[0].size()):
		var p: CharacterBody3D = team_players[0][i]
		var a: Vector3 = p.get_meta("start_position")
		p.global_position = a
		var opponent: CharacterBody3D = team_players[1][i]
		opponent.global_position = opponent.get_meta("start_position")
	_start_match()
	_set_message("Kick-off")

func _toggle_pause() -> void:
	if match_phase == "first_half" or match_phase == "second_half":
		phase_before_pause = match_phase
		match_phase = "paused"
		get_tree().paused = true
		charge_key = KEY_NONE
	elif match_phase == "paused":
		get_tree().paused = false
		match_phase = phase_before_pause
		_set_message("Play")

func _exit_tree() -> void:
	if match_phase == "paused":
		get_tree().paused = false

func _relative_direction(side_input: float, forward_input: float, team: int) -> Vector3:
	var sign := _team_attack_sign(team)
	var right := Vector3(float(sign), 0, 0)
	var forward := Vector3(0, 0, float(sign))
	return right * side_input + forward * forward_input

func _team_attack_sign(team: int) -> int:
	return attack_sign if team == 0 else -attack_sign

func _home_position_for(p: CharacterBody3D) -> Vector3:
	var initial: Vector3 = p.get_meta("start_position")
	return Vector3(initial.x * float(attack_sign), 0.92, initial.z * float(attack_sign))

func _update_camera(delta: float) -> void:
	var focus_ball := Input.is_physical_key_pressed(KEY_TAB)
	var active_mode := 1 if focus_ball else camera_mode
	broadcast_camera.current = active_mode == 0
	follow_camera.current = active_mode == 1
	if ball == null or human_player == null:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var velocity_lookahead := ball.linear_velocity * 0.32
	var broadcast_target := ball.global_position * 0.7 + human_player.global_position * 0.3 + velocity_lookahead
	broadcast_target.x = clampf(broadcast_target.x, -24.0, 24.0)
	broadcast_target.z = clampf(broadcast_target.z, -39.0, 39.0)
	var desired_broadcast_position := broadcast_target + Vector3(0.0, 72.0, -25.0)
	var distance_to_goal := minf(absf(FIELD_HALF_LENGTH - absf(ball.global_position.z)), 30.0)
	follow_camera.fov = 62.0 - zoom_steps[1] * 3.0
	broadcast_camera.fov = -zoom_steps[0] * 3.0 + lerpf(45.0, 53.0, clampf((distance_to_goal - 5.0) / 25.0, 0.0, 1.0))
	broadcast_camera.global_position = broadcast_camera.global_position.lerp(desired_broadcast_position, 1.0 - pow(0.965, delta * 60.0))
	broadcast_camera.look_at(broadcast_target, Vector3.UP)
	var attack := _team_attack_sign(0)
	var follow_offset := Vector3(0.0, 6.5, -float(attack) * 8.0)
	var follow_target := human_player.global_position + Vector3.UP * 1.2 + Vector3(0.0, 0.0, float(attack) * 5.0)
	var camera_anchor := human_player.global_position
	if Input.is_physical_key_pressed(KEY_TAB):
		follow_target = ball.global_position + Vector3(0.0, 0.3, 0.0)
		follow_offset = Vector3(0.0, 8.0, -float(attack) * 11.0)
		camera_anchor = ball.global_position
	follow_camera.global_position = follow_camera.global_position.lerp(camera_anchor + follow_offset, 1.0 - pow(0.84, delta * 60.0))
	follow_camera.look_at(follow_target, Vector3.UP)
	_update_ball_indicator(viewport_size, active_mode)
	_update_position_hint()

func _update_position_hint() -> void:
	var target: Vector3
	var hint := ""
	if holder == human_player:
		var attack := _team_attack_sign(0)
		target = human_player.global_position + Vector3(0.0, 0.0, float(attack) * 8.0)
		hint = "CARRY: find space ahead"
	elif holder != null and int(holder.get_meta("team")) == 0:
		target = _support_target(human_player, holder, _team_attack_sign(0))
		hint = "ATTACK: move into support space"
	else:
		target = TeamTactics.anchor(0, 9, attack_sign, ball.global_position)
		if holder != null:
			var nearest_distance := INF
			var closest_opponent: CharacterBody3D
			for opponent in team_players[1]:
				var distance := human_player.global_position.distance_to(opponent.global_position)
				if distance < nearest_distance:
					nearest_distance = distance
					closest_opponent = opponent
			if closest_opponent != null and nearest_distance < 7.0:
				target = closest_opponent.global_position
				hint = "DEFEND: close down the ball carrier"
			else:
				hint = "DEFEND: recover your 4-3-3 position"
		else:
			hint = "TRANSITION: recover your 4-3-3 position"
	position_hint.text = "POSITION  ·  " + hint
	position_marker.visible = match_phase == "first_half" or match_phase == "second_half"
	position_marker_label.visible = position_marker.visible
	position_marker.global_position = Vector3(target.x, 0.065, target.z)
	position_marker_label.global_position = Vector3(target.x, 1.0, target.z)

func _update_ball_indicator(viewport_size: Vector2, active_mode: int) -> void:
	var active_camera := follow_camera if active_mode == 1 else broadcast_camera
	var screen_point := active_camera.unproject_position(ball.global_position)
	var inside := not active_camera.is_position_behind(ball.global_position) and screen_point.x >= 0.0 and screen_point.x <= viewport_size.x and screen_point.y >= 0.0 and screen_point.y <= viewport_size.y
	ball_indicator.visible = not inside
	if inside:
		return
	var direction := screen_point - viewport_size * 0.5
	if active_camera.is_position_behind(ball.global_position):
		direction = -direction
	if direction.length_squared() < 0.01:
		direction = Vector2.UP
	direction = direction.normalized()
	var arrow_chars := ["→", "↘", "↓", "↙", "←", "↖", "↑", "↗"]
	var angle := atan2(direction.y, direction.x)
	var arrow_index := posmod(roundi(angle / (PI * 0.25)), 8)
	var margin := Vector2(90.0, 40.0)
	ball_indicator.position = Vector2(clampf(viewport_size.x * 0.5 + direction.x * viewport_size.x * 0.42, margin.x, viewport_size.x - margin.x), clampf(viewport_size.y * 0.5 + direction.y * viewport_size.y * 0.4, margin.y, viewport_size.y - margin.y))
	ball_indicator.text = "%s BALL · %.0f m" % [arrow_chars[arrow_index], human_player.global_position.distance_to(ball.global_position)]

func _update_hud() -> void:
	var phase_label := "PRE-MATCH"
	var clock := "00:00"
	if match_phase in ["first_half", "second_half", "paused", "restart"]:
		var current_half := phase_before_pause if match_phase in ["paused", "restart"] else match_phase
		phase_label = "1ST HALF" if current_half == "first_half" else "2ND HALF"
		var seconds := int(clampf(half_elapsed_seconds / (half_length_minutes * 60.0), 0.0, 1.0) * 2700.0)
		if current_half == "second_half":
			seconds += 2700
		clock = "%02d:%02d" % [floori(seconds / 60.0), seconds % 60]
	elif match_phase == "halftime":
		phase_label = "HALF-TIME"
		clock = "45:00"
	elif match_phase == "full_time":
		phase_label = "FULL-TIME"
		clock = "90:00"
	elif match_phase == "pregame":
		phase_label = "PRE-MATCH · %d MIN / HALF" % half_length_minutes
	var controls := "WASD Move · Shift Sprint · Q Close Control · V Jockey · E Tackle · R Slide · J/K/I/L Pass/Shoot · C Camera · Tab Focus Ball"
	if match_phase == "pregame":
		controls += "\n+/- Match length 6–20 min · 1–5 Difficulty · Enter Kick-off"
	elif match_phase == "halftime":
		controls = "Enter to start second half"
	elif match_phase == "full_time":
		controls = "Enter to return to career" if CareerBridge.match_result_recorded else "Enter to play again"
	elif match_phase == "paused":
		controls = "Paused · Enter or Esc to continue"
	elif match_phase == "restart":
		controls = restart_message
	else:
		controls += "\nF + WASD Dribble move · F+L Fake shot · Space Header · T Short / Y Through / U Shoot request"
	var status := message if message_time > 0.0 and match_phase not in ["paused", "full_time", "halftime"] else controls
	var grade := "%.1f" % match_rating
	var difficulty_name: String = Tuning.DIFFICULTY_NAMES[difficulty_level - 1]
	var scoreboard := "BLUE  %d  -  %d  RED" % [home_score, away_score]
	if CareerBridge.active_match or CareerBridge.match_result_recorded:
		scoreboard = "%s  %d  -  %d  %s" % [CareerBridge.match_title(), home_score, away_score, "FT" if match_phase == "full_time" else ""]
	hud.text = "%s     %s     %s     RATING %s     %s\n%s" % [phase_label, scoreboard, clock, grade, difficulty_name, status]
	if stamina_bar != null and human_player != null:
		stamina_bar.value = float(human_player.get_meta("stamina", 100.0))

func _set_message(text: String) -> void:
	message = text
	message_time = 2.6

func _add_line(start: Vector3, finish: Vector3, thickness: float, material: Material) -> void:
	var middle := (start + finish) * 0.5
	var size := finish - start
	var box_size := Vector3(maxf(absf(size.x), thickness), 0.035, maxf(absf(size.z), thickness))
	_add_box(middle, box_size, material)

func _add_circle_outline(center: Vector3, radius: float, material: Material) -> void:
	var segments := 64
	for i in range(segments):
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var start := center + Vector3(cos(a0) * radius, 0.0, sin(a0) * radius)
		var finish := center + Vector3(cos(a1) * radius, 0.0, sin(a1) * radius)
		_add_line(start, finish, 0.11, material)

func _add_box(at: Vector3, dimensions: Vector3, material: Material) -> void:
	var mesh_instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = dimensions
	mesh_instance.mesh = box
	mesh_instance.material_override = material
	mesh_instance.position = at
	add_child(mesh_instance)

func _material(color: Color) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.roughness = 0.9
	return result
