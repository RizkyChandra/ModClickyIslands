extends RefCounted

const FOLDER := "user://mod_backups"
const LIMIT := 10

var count := 0
var error := ""


func _list() -> PackedStringArray:
	var names := PackedStringArray()
	if DirAccess.dir_exists_absolute(FOLDER):
		for name in DirAccess.get_files_at(FOLDER):
			if name.begins_with("island-") and name.ends_with(".bin") and name.length() == 24:
				if name.substr(7, 13).is_valid_int():
					names.append(name)
	names.sort()
	count = names.size()
	return names


func _init() -> void:
	_list()


func capture() -> void:
	error = ""
	# SaveManager.saving fires before the file is written. Run after it closes.
	var source: String = SaveManager.save_path
	if not FileAccess.file_exists(source):
		return
	var data := FileAccess.get_file_as_bytes(source)
	if data.is_empty() or DirAccess.make_dir_recursive_absolute(FOLDER) != OK:
		_fail("Could not read the save or create the backup folder.")
		return
	var names := _list()
	if not names.is_empty() and data == FileAccess.get_file_as_bytes(FOLDER.path_join(names[-1])):
		return

	var timestamp := int(Time.get_unix_time_from_system() * 1000)
	var path := FOLDER.path_join("island-%013d.bin" % timestamp)
	while FileAccess.file_exists(path):
		timestamp += 1
		path = FOLDER.path_join("island-%013d.bin" % timestamp)
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if not file:
		_fail("Could not create a backup.")
		return
	var written := file.store_buffer(data)
	file.close()
	if not written or FileAccess.get_file_as_bytes(temp) != data or DirAccess.rename_absolute(temp, path) != OK:
		DirAccess.remove_absolute(temp)
		_fail("Could not verify the backup.")
		return

	# Retire only our own oldest snapshots and only after verifying the new one.
	count += 1
	for name in names:
		if count <= LIMIT:
			break
		if DirAccess.remove_absolute(FOLDER.path_join(name)) != OK:
			_fail("Backup created. Could not remove the oldest backup.")
			break
		count -= 1


func _fail(message: String) -> void:
	error = message
	push_warning(message)


# Replacement is consumed at the next startup, before the game loads a save.
# Never write to the Steam directory or replace an active island in memory.
const PENDING := "user://mod_pending.bin"
const SUFFIX := "_full_save_game_1_0_0.bin"


func sources() -> Array:
	var entries := []
	var steam := OS.get_user_data_dir().get_base_dir().path_join("Clicky Islands/saves")
	if DirAccess.dir_exists_absolute(steam):
		for file in DirAccess.get_files_at(steam):
			var account := file.trim_suffix(SUFFIX)
			if not file.ends_with(SUFFIX) or account.length() != 17 or not account.is_valid_int():
				continue
			var path := steam.path_join(file)
			entries.append({"path": path, "title": "Steam  •  …" + account.right(4),
				"date": FileAccess.get_modified_time(path)})
	var names := _list()
	names.reverse()
	for name in names:
		entries.append({"path": FOLDER.path_join(name), "title": "Local backup",
			"date": int(name.substr(7, 13)) / 1000})
	return entries


func _valid_save(path: String) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() < 12 or file.get_length() > 64 * 1024 * 1024:
		return false
	if file.get_32() != file.get_length() - 4:
		return false
	file.seek(0)
	var data = file.get_var(false)
	if not data is Dictionary or not data.has_all(["stock_discover", "islands_played", "time_played_in_secs"]):
		return false
	if not data.stock_discover is Dictionary or not data.islands_played is int:
		return false
	var snapshot = data.get("island_snapshot")
	if snapshot == null:
		return true
	if not snapshot is Dictionary or snapshot.get("snapshot_version") != 1:
		return false
	return snapshot.get("level_stats") is Dictionary and snapshot.get("stock") is Dictionary and snapshot.has("structures")


func stage(path: String) -> bool:
	error = ""
	var allowed := false
	for entry in sources():
		if entry.path == path:
			allowed = true
			break
	if not allowed or FileAccess.file_exists(PENDING):
		_fail("The source changed or another import is pending.")
		return false
	if not _valid_save(path):
		_fail("The save is damaged or uses an unsupported format.")
		return false
	var temp := PENDING + ".tmp"
	if DirAccess.copy_absolute(path, temp) != OK:
		_fail("Could not copy the selected save.")
		return false
	if FileAccess.get_file_as_bytes(temp) != FileAccess.get_file_as_bytes(path) or not _valid_save(temp):
		DirAccess.remove_absolute(temp)
		_fail("The save is damaged or uses an unsupported format.")
		return false
	if DirAccess.rename_absolute(temp, PENDING) != OK:
		_fail("Could not prepare the new save.")
		return false
	return true


func install_pending() -> bool:
	if not FileAccess.file_exists(PENDING):
		return true
	if not _valid_save(PENDING):
		_fail("Import canceled. The copy is invalid.")
		return false
	var active: String = SaveManager.save_path
	if not active.begins_with("user://saves/non_steam_") or DirAccess.make_dir_recursive_absolute(active.get_base_dir()) != OK:
		_fail("The local profile is unavailable.")
		return false
	# Always retain the previous local save, even if automatic copies are off.
	capture()
	if not error.is_empty():
		return false
	if DirAccess.rename_absolute(PENDING, active) != OK:
		_fail("Could not install the new save.")
		return false
	return true
