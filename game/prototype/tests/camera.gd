# godot --headless --path game/prototype --script res://tests/camera.gd
extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func press(scene, key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	scene._input(event)
	scene._update_camera()

func run() -> void:
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene._update_camera()
	var baseline: float = scene.broadcast_camera.fov
	for i in 4:
		press(scene, KEY_BRACKETRIGHT)
	var ok: bool = is_equal_approx(scene.broadcast_camera.fov, baseline - 9)
	press(scene, KEY_C)
	for i in 4:
		press(scene, KEY_BRACKETLEFT)
	ok = ok and scene.follow_camera.current and scene.follow_camera.fov == 71
	press(scene, KEY_BACKSLASH)
	ok = ok and scene.follow_camera.fov == 62
	press(scene, KEY_C)
	ok = ok and scene.broadcast_camera.current and is_equal_approx(scene.broadcast_camera.fov, baseline - 9)
	press(scene, KEY_BACKSLASH)
	ok = ok and is_equal_approx(scene.broadcast_camera.fov, baseline)
	if not ok:
		push_error("Camera zoom, switching or reset failed")
	quit(0 if ok else 1)
