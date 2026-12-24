extends SceneTree

const Bridge = preload("res://scripts/career_bridge.gd")
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, detail: String) -> void:
	if not condition:
		failed = true
		push_error(detail)

func replace_file(path: String, contents: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(contents)
	file.close()

func run() -> void:
	var bridge := Bridge.new()
	var path := "user://test-save-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	bridge.save_path = path
	bridge.new_career("Save Test")
	check(not bridge.save_failed and bridge.load_career(), "Initial save")
	bridge.state.player.name = "Second"
	check(bridge.save_career(), "First rotation")
	bridge.state.player.name = "Third"
	check(bridge.save_career() and bridge.load_career(), "Replace existing backup")
	check(bridge.state.player.name == "Third", "Reloaded wrong player")
	replace_file(path, "{")
	check(not bridge.save_career(), "Corrupt primary rotated over backup")
	check(bridge.load_career() and bridge.state.player.name == "Second", "Truncated primary recovery")
	check(not bridge.save_notice.is_empty(), "Missing recovery message")
	check(bridge.save_career() and bridge.load_career(), "Restore primary")
	check(DirAccess.remove_absolute(path) == OK and bridge.load_career(), "Interrupted rotation")
	check(bridge.state.player.name == "Second", "Damaged primary replaced backup")
	var legacy: Dictionary = bridge.state.duplicate(true)
	legacy.schema_version = 6
	legacy.player.erase("reputation")
	legacy.finances.erase("sponsor_contract")
	replace_file(path, JSON.stringify(legacy))
	check(bridge.load_career() and bridge.state.player.reputation == 10, "Upgrade legacy save")
	check(bridge.state.finances.sponsor_contract.is_empty(), "Missing sponsorship defaults")
	var original := FileAccess.get_file_as_string(path)
	DirAccess.make_dir_absolute(path + ".tmp")
	bridge.state.player.name = "Unsaved"
	check(not bridge.save_career() and bridge.save_failed, "Unwritable temporary file")
	check(FileAccess.get_file_as_string(path) == original, "Write failure changed primary")
	DirAccess.remove_absolute(path + ".tmp")
	replace_file(path, '{"schema_version":99}')
	check(not bridge.load_career() and not bridge.save_career(), "Future version overwritten")
	check(bridge.state.player.name == "Unsaved", "Failed read discarded memory")
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)
	bridge.free()
	print("Save recovery finished, failed = ", failed)
	quit(1 if failed else 0)
