extends RefCounted

const Generator = preload("population/generator.gd")
const Validator = preload("population/validator.gd")
const Layout = preload("layout.gd")
const Computer = preload("computer.gd")
const Network = preload("network.gd")
const SAVE_VERSION := 6
var network
## Where the player stands just inside the front door.
const INDOOR_ENTRY := Vector3(1.8, 0, 2.2)
const MAX_SAVE_BYTES := 8 * 1024 * 1024
const SLOT = "user://residence.save"
const HOME_DIR = "/home/ash"
var world_seed: int
var identity: Dictionary
var device: Dictionary
var machines := {}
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
	device = {"id":"machine-%d" % key, "hostname":"gem-%04d" % (key % 10000),
		"tier":1, "cwd":HOME_DIR}
## Generates the world once. Loading a save replaces it and never regenerates.
func ensure_world(population := Generator.DEFAULT_POPULATION) -> bool:
	if registry.is_empty():
		var candidate := Generator.generate(world_seed, population)
		if candidate.is_empty() or not Validator.validate(candidate).is_empty():
			return false
		registry = candidate
	if not network:
		var net := Network.new()
		if not net.generate(registry,seconds):
			return false
		network = net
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
		if network:
			network.advance(seconds)

func clock() -> String:
	var minutes := int(seconds / 60)
	return "Day %d    %02d:%02d" % [1 + int(minutes / 1440), int(minutes / 60) % 24, minutes % 60]

func computer(id := "", fresh := true):
	if id == "":
		id = device.id
	if not ensure_world() or not registry.devices.has(id):
		return null
	if not machines.has(id):
		for user in registry.accounts.values():
			if user.device_id == id:
				machines[id] = Computer.new(registry,id,user,seconds,fresh)
				break
	var pc = machines.get(id)
	if pc:
		pc.now = seconds
		pc.network = network
	return pc

func command(line: String) -> String:
	var pc = computer()
	return pc.shell.run(pc,device,line,clock())

func snapshot() -> Dictionary:
	computer()
	var states := {}
	for id in machines:
		states[id] = machines[id].snapshot()
	return {"version":SAVE_VERSION, "seed":world_seed, "player":identity, "device":device,
		"network":network.snapshot(), "computers":states, "seconds":seconds, "area":area, "position":[location.x, location.y, location.z],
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

## Hostname format used by saves written before the GemOS rename.
func _old_hostname() -> String:
	return "reed-%04d" % (world_seed % 10000)

static func _upgrade_world_hostname(stored: Variant, id: String, old_hostname: String, new_hostname: String) -> bool:
	if not stored is Dictionary or not stored.get("devices") is Dictionary:
		return false
	var laptop = stored.devices.get(id)
	if not laptop is Dictionary:
		return false
	if laptop.get("hostname") == old_hostname:
		laptop.hostname = new_hostname
	return true

static func _upgrade_computer_hostname(states: Dictionary, id: String, old_hostname: String, new_hostname: String):
	var state = states.get(id)
	if not state is Dictionary or not state.get("nodes") is Dictionary:
		return
	var nodes: Dictionary = state.nodes
	var host = nodes.get("/etc/hostname")
	if host is Dictionary and host.get("text") == old_hostname:
		host.text = new_hostname
	var boot = nodes.get("/var/log/boot")
	if boot is Dictionary and boot.get("text") is String:
		boot.text = boot.text.replace("Reed OS 1.0", Computer.OS_NAME).replace(old_hostname, new_hostname)

static func _upgrade_network_hostname(saved: Variant, old_hostname: String, new_hostname: String):
	if not saved is Dictionary:
		return
	var seen = saved.get("seen")
	if seen is Dictionary:
		for entry in seen.values():
			if entry is Dictionary and entry.get("host") == old_hostname:
				entry.host = new_hostname
	var fabric = saved.get("fabric")
	if fabric is Dictionary and fabric.get("names") is Dictionary:
		var names: Dictionary = fabric.names
		for key in names.keys():
			if key is String and key.ends_with("/" + old_hostname):
				names[key.left(key.length() - old_hostname.length()) + new_hostname] = names[key]
				names.erase(key)

func load_slot(path := SLOT) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() > MAX_SAVE_BYTES:
		return false
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		return false
	var data = parser.data
	if not data is Dictionary or not numeric(data.get("version")) or data.version not in [1.0, 2.0, 3.0, 4.0, 5.0, 6.0]:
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
	var where = data.get("area") if data.version >= 3 else "residence"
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
	var candidate = get_script().new(int(key))
	var old_hostname: String = candidate._old_hostname()
	var legacy: bool = laptop.get("hostname") == old_hostname
	if not numeric(laptop.get("tier")) or laptop.tier != 1:
		return false
	laptop.tier = 1
	candidate.device.cwd = laptop.cwd
	if legacy:
		laptop.hostname = candidate.device.hostname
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
		if not stored is Dictionary or not Validator.validate(stored).is_empty():
			return false
		if legacy and not _upgrade_world_hostname(stored, laptop.id, old_hostname, candidate.device.hostname):
			return false
		if not candidate.matches(stored):
			return false
		loaded = stored
	candidate.registry = loaded
	candidate.seconds = elapsed
	if not candidate.ensure_world():
		return false
	candidate.network.now = elapsed
	if data.version>=5:
		var saved_net = _whole(data.get("network"))
		if legacy:
			_upgrade_network_hostname(saved_net, old_hostname, candidate.device.hostname)
		if data.version==5 and saved_net is Dictionary and not saved_net.has("wifi"):
			saved_net.wifi = candidate.network.wifi.snapshot()
		if not candidate.network.restore(saved_net,data.version==5):
			return false
	elif data.has("network"):
		return false
	if data.version >= 4:
		var states = data.get("computers")
		if not states is Dictionary or not states.has(laptop.id):
			return false
		for id in states:
			if id=="" or not loaded.devices.has(id):
				return false
			var pc = candidate.computer(id,false)
			if not pc or not states[id] is Dictionary or not states[id].get("nodes") is Dictionary:
				return false
			_whole(states[id].nodes)
			if legacy and id == laptop.id:
				_upgrade_computer_hostname(states, laptop.id, old_hostname, candidate.device.hostname)
			if not pc.restore(states[id]):
				return false
	elif data.has("computers"):
		return false
	var local = candidate.computer()
	if not local or local.account.username != candidate.identity.name or not local.directory(laptop.cwd) \
			or local.account.user_id != candidate.identity.id or local.account.kind != "personal" \
			or local.account.role != "owner" or local.device.category != "laptop":
		return false
	_init(int(key))
	machines = candidate.machines
	network = candidate.network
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
