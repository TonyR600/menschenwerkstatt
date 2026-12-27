extends RefCounted
## FBX by way of Blender, which is started in the background when it is installed.

const SETTING := "user://settings.cfg"


static func blender() -> String:
	var c := ConfigFile.new()
	c.load(SETTING)
	var p: String = c.get_value("paths", "blender", "")
	if p != "" and FileAccess.file_exists(p):
		return p
	if OS.has_environment("BLENDER") and FileAccess.file_exists(OS.get_environment("BLENDER")):
		return OS.get_environment("BLENDER")
	var found := []
	for d: String in ["C:/Program Files/Blender Foundation", "/Applications/Blender.app/Contents/MacOS", "/usr/bin", "/snap/bin"]:
		for s in [""] + Array(DirAccess.get_directories_at(d) if DirAccess.dir_exists_absolute(d) else PackedStringArray()):
			for n: String in ["blender.exe", "Blender", "blender"]:
				var f := d.path_join(s).path_join(n)
				if FileAccess.file_exists(f):
					found.append(f)
	found.sort()
	return found[-1] if not found.is_empty() else ""


static func set_blender(p: String) -> void:
	var c := ConfigFile.new()
	c.load(SETTING)
	c.set_value("paths", "blender", p)
	c.save(SETTING)


static func script_path() -> String:
	return OS.get_user_data_dir().path_join("to_fbx.py")


static func fbx(node: Node, glb: String, to: String) -> Error:
	var b := blender()
	if b == "":
		return ERR_FILE_NOT_FOUND
	var f := FileAccess.open(script_path(), FileAccess.WRITE)
	f.store_string(FileAccess.get_file_as_string("res://data/to_fbx.py.txt"))
	f.close()
	var pid := OS.create_process(b, ["--background", "--factory-startup", "--python-exit-code", "3", "--python", script_path(), "--", glb, to])
	if pid <= 0:
		return ERR_CANT_FORK
	while OS.is_process_running(pid):
		await node.get_tree().process_frame
	return OK if FileAccess.file_exists(to) and OS.get_process_exit_code(pid) == 0 else FAILED
