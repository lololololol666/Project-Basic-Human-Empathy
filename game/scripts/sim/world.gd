extends RefCounted

const Generator = preload("population/generator.gd")
const Validator = preload("population/validator.gd")
const Layout = preload("layout.gd")
const SAVE_VERSION := 3
## Where the player stands just inside the front door.
const INDOOR_ENTRY := Vector3(1.8, 0, 2.2)
const MAX_SAVE_BYTES := 8 * 1024 * 1024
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
## "residence" or "outside". location is relative to that space.
var area := "residence"
var _layout: Dictionary = {}
## Authoritative hidden world (see population/). Never show it to the player directly.
var registry: Dictionary = {}
## Save format of the last successful load; 0 if this world was not loaded.
var loaded_version := 0

func _init(key: int):
	world_seed = key
	identity = {"id":"operator-%d" % key, "name":"ash"}
	device = {"id":"machine-%d" % key, "hostname":"reed-%04d" % (key % 10000),
		"tier":1, "cwd":HOME_DIR}
	files = {"/":null, "/home":null, HOME_DIR:null, HOME_DIR + "/notes":null,
		HOME_DIR + "/readme":"No handler. No salary. Pick your own jobs.\nSee notes/drop.",
		HOME_DIR + "/notes/drop":"Someone left a second key under the mat. I live alone."}

## Generates the world once. Loading a save replaces it and never regenerates.
func ensure_world(population := Generator.DEFAULT_POPULATION) -> bool:
	if registry.is_empty():
		var candidate := Generator.generate(world_seed, population)
		if candidate.is_empty() or not Validator.validate(candidate).is_empty():
			return false
		registry = candidate
	return true

## Physical positions of the registry's properties (derived, cached, not saved).
func layout() -> Dictionary:
	if _layout.is_empty() and ensure_world():
		_layout = Layout.build(registry)
	return _layout

func go_outside():
	var plan := layout()
	area = "outside"
	location = plan.buildings[plan.home].spawn

func go_home():
	area = "residence"
	location = INDOOR_ENTRY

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
	ensure_world()
	return {"version":SAVE_VERSION, "seed":world_seed, "player":identity, "device":device,
		"files":files, "seconds":seconds, "area":area, "position":[location.x, location.y, location.z],
		"world":registry}

func save_slot(path := SLOT) -> bool:
	if not ensure_world() or not Validator.validate(registry).is_empty():
		return false
	if FileAccess.file_exists(path) and not _protect(path):
		return false
	var text := JSON.stringify(snapshot(), "", true, true)
	if text.to_utf8_buffer().size() > MAX_SAVE_BYTES:
		return false
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if not file:
		return false
	file.store_string(text)
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	return ok and DirAccess.rename_absolute(path + ".tmp", path) == OK

## Copies the existing slot aside before it is replaced.
func _protect(path: String) -> bool:
	var old = get_script().new(0)
	if old.load_slot(path):
		# An older-format save is also kept permanently, apart from the rolling backup.
		var keep := "%s.v%d.bak" % [path, old.loaded_version]
		if old.loaded_version < SAVE_VERSION and not FileAccess.file_exists(keep) \
				and DirAccess.copy_absolute(path, keep) != OK:
			return false
		return DirAccess.copy_absolute(path, path + ".bak") == OK
	# Damaged or newer-format file: never destroy it, keep a numbered copy.
	var copy := path + ".unreadable.bak"
	var number := 2
	while FileAccess.file_exists(copy):
		copy = "%s.unreadable%d.bak" % [path, number]
		number += 1
	return DirAccess.copy_absolute(path, copy) == OK

## JSON reads every number as float; restore whole numbers in world data.
static func _whole(value: Variant, depth := 0) -> Variant:
	if depth > 6:
		return value
	if value is float and is_finite(value) and floor(value) == value and abs(value) < 1e15:
		return int(value)
	if value is Dictionary:
		for key in value:
			value[key] = _whole(value[key], depth + 1)
	elif value is Array:
		for i in value.size():
			value[i] = _whole(value[i], depth + 1)
	return value

static func numeric(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(value)

## True if a stored world belongs to this save's operator and laptop.
func matches(stored: Dictionary) -> bool:
	if stored.meta.seed != world_seed or stored.meta.player_id != identity.id:
		return false
	var laptop: Dictionary = stored.devices.get(device.id, {})
	return laptop.get("hostname") == device.hostname and laptop.get("user_id") == identity.id

func load_slot(path := SLOT) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() > MAX_SAVE_BYTES:
		return false
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		return false
	var data = parser.data
	if not data is Dictionary or not numeric(data.get("version")) or data.version not in [1.0, 2.0, 3.0]:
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
	# Versions 1 and 2 could only be saved indoors.
	var where = data.get("area") if data.version == 3 else "residence"
	if not where is String or where not in ["residence", "outside"]:
		return false
	if where == "residence":
		if abs(pos[0]) > 3.8 or abs(pos[2]) > 2.8 or abs(pos[1]) > 0.1:
			return false
	elif pos.any(func(v): return abs(v) > 1e5):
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
	var loaded: Dictionary
	if data.version == 1:
		# Phase 2.1 saves have no world: build it once from the saved seed.
		if not candidate.ensure_world():
			return false
		loaded = candidate.registry
	else:
		var stored = _whole(data.get("world"))
		if not Validator.validate(stored).is_empty() or not candidate.matches(stored):
			return false
		loaded = stored
	_init(int(key))
	_layout = {}
	registry = loaded
	loaded_version = int(data.version)
	device.cwd = laptop.cwd
	seconds = elapsed
	area = where
	location = Vector3(pos[0], pos[1], pos[2])
	# If the spot is no longer clear (layout changes), start at the front door.
	if area == "outside" and not Layout.walkable(layout(), location):
		go_outside()
	return true
