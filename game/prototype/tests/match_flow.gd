extends SceneTree

var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, detail: String) -> void:
	if not condition:
		failed = true
		push_error(detail)

func press(scene, key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	scene._input(event)

func run() -> void:
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	press(scene, KEY_ENTER)
	var duration: float = scene.half_length_minutes * 60.0
	scene._process(duration / 4)
	check("11:15" in scene.hud.text, scene.hud.text)
	scene.ball.linear_velocity = Vector3(3, 2, 1)
	scene.action_cooldown = 0.5
	press(scene, KEY_J)
	press(scene, KEY_ESCAPE)
	var position: Vector3 = scene.ball.global_position
	for frame in 5:
		await physics_frame
	check(paused and scene.ball.global_position == position, "Ball moved while paused")
	check(scene.action_cooldown == 0.5 and scene.half_elapsed_seconds == duration / 4, "Timers ran while paused")
	check(scene.charge_key == KEY_NONE and "Paused" in scene.hud.text, scene.hud.text)
	press(scene, KEY_ENTER)
	check(not paused and scene.ball.linear_velocity == Vector3(3, 2, 1), "Resume lost momentum")
	scene._register_goal(0)
	scene._update_hud()
	check("11:15" in scene.hud.text and "1ST HALF" in scene.hud.text, scene.hud.text)
	press(scene, KEY_ENTER)
	scene._process(duration)
	check(scene.match_phase == "halftime" and "45:00" in scene.hud.text, scene.hud.text)
	press(scene, KEY_ENTER)
	scene._process(duration / 2)
	check(not scene.ball.freeze and "67:30" in scene.hud.text, scene.hud.text)
	press(scene, KEY_ESCAPE)
	press(scene, KEY_ESCAPE)
	scene._process(duration / 2)
	check(scene.ball.freeze and "90:00" in scene.hud.text and "1  -  0" in scene.hud.text, scene.hud.text)
	scene.human_player.set_meta("sent_off", true)
	scene.human_player.set_meta("stamina", 5.0)
	press(scene, KEY_ENTER)
	check(scene.home_score == 0 and scene.match_phase == "first_half", "Rematch failed")
	check(not scene.human_player.get_meta("sent_off") and scene.human_player.get_meta("stamina") == 100.0, "Stale player state")
	print("Match flow finished, failed = ", failed)
	quit(1 if failed else 0)
