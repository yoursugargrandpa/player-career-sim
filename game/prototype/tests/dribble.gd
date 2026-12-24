extends SceneTree

var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, detail: String) -> void:
	if not condition:
		failed = true
		push_error(detail)

func prepare():
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	scene._start_match()
	scene.set_physics_process(false)
	scene.set_process(false)
	return scene

func run() -> void:
	for input in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var scene = prepare()
		var attacker: CharacterBody3D = scene.human_player
		var defender: CharacterBody3D = scene.team_players[1][5]
		var origin := attacker.global_position
		var expected := Vector3(input.x, 0, input.y)
		defender.global_position = origin + Vector3(0, 0, 2.3) if input != Vector2.DOWN else origin + Vector3(5, 0, 0)
		scene._do_skill(input.x, input.y)
		check(scene.career_dribble_moves == 0, "Scored before completing move")
		for tick in 24:
			await physics_frame
			scene._update_human(1.0 / 60.0)
			scene._resolve_possession()
			scene._dribble_ball(1.0 / 60.0)
			scene._advance_dribble_move(1.0 / 60.0)
		var progress := (attacker.global_position - origin).dot(expected)
		print(input, " moved ", progress, " held ", scene.holder == attacker, " scored ", scene.career_dribble_moves)
		check(progress > 0.45 and scene.holder == attacker, "Lost control in open lane")
		check(scene.career_dribble_moves == (0 if input == Vector2.DOWN else 1), "Incorrect credit")
		scene.free()
	# Same defender, but entering the cut at speed or reaching for the
	# ball gives the defender enough range to poke it away.
	for entry in [Vector2(0, 0.7), Vector2(7, 0.7), Vector2(0, 1.4)]:
		var duel = prepare()
		var player: CharacterBody3D = duel.human_player
		player.velocity = Vector3(0, 0, entry.x)
		duel.ball.global_position = player.global_position + Vector3(0, -0.79, entry.y)
		var opponent: CharacterBody3D = duel.team_players[1][5]
		opponent.global_position = player.global_position + Vector3(0.78, 0, entry.y)
		player.get_meta("attributes").dribbling = 60
		opponent.get_meta("attributes").tackling = 60
		duel._do_skill(1, 0)
		duel._resolve_possession()
		check(duel.holder == (player if entry.x == 0 and entry.y < 1 else opponent), "Unexpected duel outcome %s" % entry)
		duel.free()
	var blocked = prepare()
	var marker: CharacterBody3D = blocked.team_players[1][5]
	marker.global_position = blocked.ball.global_position + Vector3(0.6, 0.8, 0)
	blocked._do_skill(1, 0)
	blocked._resolve_possession()
	check(blocked.holder == marker and blocked.move_remaining == 0, "Defender missed exposed ball")
	blocked._advance_dribble_move(0.5)
	check(blocked.career_dribble_moves == 0 and blocked.match_rating == 6.0, "Blocked move scored")
	blocked._start_second_half()
	blocked._set_holder(blocked.human_player)
	blocked.ball.global_position = blocked.human_player.global_position + Vector3(0, -0.79, -0.7)
	blocked._do_skill(1, 0)
	check(blocked.move_direction == Vector3.LEFT, "Cut direction did not switch at halftime")
	quit(1 if failed else 0)
