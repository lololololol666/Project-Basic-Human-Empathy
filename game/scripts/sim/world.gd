extends RefCounted

const SLOT = "user://residence.save"
const HOME_DIR = "/home/ash"
var world_seed: int
var identity: Dictionary
var device: Dictionary
var files: Dictionary
var seconds := 22.0 * 3600
var rate := 60.0
var paused := false
var location := Vector3(0, 0, -1.25)

func _init(key: int):
	world_seed = key
	identity = {"id":"operator-%d" % key, "name":"ash"}
	device = {"id":"machine-%d" % key, "hostname":"reed-%04d" % (key % 10000),
		"tier":1, "cwd":HOME_DIR}
	files = {"/":null, "/home":null, HOME_DIR:null, HOME_DIR + "/notes":null,
		HOME_DIR + "/readme":"No handler. No salary. Pick your own jobs.\nSee notes/drop.",
		HOME_DIR + "/notes/drop":"Someone left a second key under the mat. I live alone."}

func advance(delta: float):
	if not paused and delta > 0:
		seconds += delta * rate

func clock() -> String:
	var minutes := int(seconds / 60)
	return "Day %d    %02d:%02d" % [1 + int(minutes / 1440), int(minutes / 60) % 24, minutes % 60]

func resolve(path: String) -> String:
	var current: String = "/" if path.begins_with("/") else device.cwd
	for part in path.split("/", false):
		if files[current] != null:
			return ""
		if part == "..":
			current = "/" if current == "/" else current.get_base_dir()
		elif part != ".":
			current = current.path_join(part)
			if not files.has(current):
				return ""
	return current

func entries(directory: String) -> PackedStringArray:
	var result := PackedStringArray()
	for path in files:
		if path != "/" and path.get_base_dir() == directory:
			result.append(path.get_file() + ("/" if files[path] == null else ""))
	return result

func command(line: String) -> String:
	if line.length() > 256:
		return "Input too long"
	var words := line.strip_edges().split(" ", false)
	if words.is_empty():
		return ""
	var op := words[0]
	if words.size() > 2 or (words.size() == 2 and op not in ["ls","cd","cat"]):
		return "Unexpected arguments"
	match op:
		"help": return "help  clear  whoami  hostname  date  ls [dir]  pwd  cd [dir]  cat file  exit"
		"whoami": return identity.name
		"hostname": return device.hostname
		"date": return clock()
		"pwd": return device.cwd
		"clear", "exit": return ""
		"ls", "cd", "cat":
			var arg := words[1] if words.size() == 2 else (HOME_DIR if op == "cd" else ".")
			var path := resolve(arg)
			if path == "":
				return "No such path"
			if op == "cat":
				return "Expected file" if files[path] == null else files[path]
			if files[path] != null:
				return "Expected directory"
			if op == "ls":
				return "    ".join(entries(path))
			device.cwd = path
			return ""
	return "Unknown command. Type help."

func snapshot() -> Dictionary:
	return {"version":1, "seed":world_seed, "player":identity, "device":device,
		"files":files, "seconds":seconds, "position":[location.x, location.y, location.z]}

func save_slot(path := SLOT) -> bool:
	# Keep the last readable save as a backup.
	if get_script().new(0).load_slot(path) and DirAccess.copy_absolute(path, path + ".bak") != OK:
		return false
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if not file:
		return false
	file.store_string(JSON.stringify(snapshot(), "", true, true))
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	return ok and DirAccess.rename_absolute(path + ".tmp", path) == OK

static func numeric(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(value)

func load_slot(path := SLOT) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() > 65536:
		return false
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		return false
	var data = parser.data
	if not data is Dictionary or not numeric(data.get("version")) or data.version != 1:
		return false
	var key = data.get("seed")
	var elapsed = data.get("seconds")
	var pos = data.get("position")
	if not numeric(key) or key < 0 or key > 4294967295 or floor(key) != key:
		return false
	if not numeric(elapsed) or elapsed < 0 or elapsed > 1e12:
		return false
	if not pos is Array or pos.size() != 3 or not pos.all(numeric):
		return false
	if abs(pos[0]) > 3.8 or abs(pos[2]) > 2.8 or abs(pos[1]) > 0.1:
		return false
	var laptop = data.get("device")
	if not laptop is Dictionary or not laptop.get("cwd") is String:
		return false
	# Files are read-only, so they are rebuilt from the seed, not read back.
	var candidate = get_script().new(int(key))
	if not candidate.files.has(laptop.cwd) or candidate.files[laptop.cwd] != null:
		return false
	if not numeric(laptop.get("tier")) or laptop.tier != 1:
		return false
	laptop.tier = 1
	candidate.device.cwd = laptop.cwd
	var player = data.get("player")
	if laptop != candidate.device or not player is Dictionary or player != candidate.identity:
		return false
	_init(int(key))
	device.cwd = laptop.cwd
	seconds = elapsed
	location = Vector3(pos[0], pos[1], pos[2])
	return true
