extends RefCounted
## Layout, transition, collision and outdoor persistence checks, called from run.gd.

const World = preload("../scripts/sim/world.gd")
const Layout = preload("../scripts/sim/layout.gd")
const Validator = preload("../scripts/sim/population/validator.gd")
const SLOT := "user://phase22d-test.save"

static func _clean():
	var folder := DirAccess.open("user://")
	for name in folder.get_files():
		if name.begins_with(SLOT.get_file()):
			folder.remove(name)

static func _write(text: String):
	var file := FileAccess.open(SLOT, FileAccess.WRITE)
	file.store_string(text)
	file.close()

static func _press(game: Node, key: Key, down: bool):
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

static func _frames(tree: SceneTree, count: int):
	for i in count:
		await tree.physics_frame

static func run(check: Callable, tree: SceneTree, game: Node):
	_clean()
	# --- layout ---
	var problems := []
	for case in [[37, 24], [38, 24], [1, 10], [2, 35], [3, 200], [4, 1000]]:
		var world := World.new(case[0])
		world.ensure_world(case[1])
		var plan := world.layout()
		if plan.buildings.keys().size() != world.registry.properties.size():
			problems.append([case, "count"])
		var streets := {}
		var list: Array = plan.buildings.keys()
		for id in list:
			var b: Dictionary = plan.buildings[id]
			var property: Dictionary = world.registry.properties.get(id, {})
			if property.is_empty() or b.address != property.address or b.type != property.type:
				problems.append([case, id, "mismatch"])
			if not b.lot.encloses(b.footprint) or not plan.bounds.encloses(b.lot):
				problems.append([case, id, "outside lot"])
			if plan.roads.any(func(r): return r.intersects(b.lot)):
				problems.append([case, id, "on road"])
			if not Layout.walkable(plan, b.spawn):
				problems.append([case, id, "blocked entrance"])
			var street: String = property.address.substr(property.address.find(" ") + 1)
			if streets.get_or_add(street, b.door.x) != b.door.x:
				problems.append([case, id, "street split"])
		# Lots never overlap, so buildings cannot either.
		var lots: Array = plan.buildings.values().map(func(b): return b.lot)
		for i in lots.size():
			for j in range(i + 1, lots.size()):
				if lots[i].intersects(lots[j]):
					problems.append([case, "overlap"])
	check.call(problems.is_empty(), "layout: properties, lots, roads, entrances and addresses %s" % [problems.slice(0, 3)])
	var a := World.new(37)
	var b := World.new(37)
	check.call(a.layout() == b.layout(), "layout: deterministic")
	var far := World.new(38)
	check.call(a.layout() != far.layout(), "layout: differs between seeds")
	var bad: Dictionary = a.registry.duplicate(true)
	bad.properties.values()[0].plot = [99, 0]
	check.call(not Validator.validate(bad).is_empty(), "layout: out-of-grid plot rejected")

	# --- real physics in the running game ---
	game.start(false)
	await _frames(tree, 3)
	var plan: Dictionary = game.sim.layout()
	var registry_before := JSON.stringify(game.sim.registry)
	game.actor.position = Vector3(1.8, 0, 1.6)
	game.actor.rotation.y = PI
	game.eye.rotation.x = -0.2
	await _frames(tree, 3)
	check.call(game.focus() == "exit" and game.prompt.text.contains("Go outside"), "door: exit in reach")
	_press(game, KEY_E, true)
	_press(game, KEY_E, false)
	await _frames(tree, 5)
	var spawn: Vector3 = plan.buildings[plan.home].spawn
	check.call(game.sim.area == "outside" and not game.room.is_inside_tree() and game.outside.is_inside_tree(),
		"transition: outside")
	check.call(game.actor.position.distance_to(spawn) < 0.2 and absf(game.actor.position.y) < 0.05,
		"transition: stands on ground at the front door")
	var clock: float = game.sim.seconds
	game.actor.rotation.y = PI / 2
	_press(game, KEY_W, true)
	await _frames(tree, 60)
	_press(game, KEY_W, false)
	check.call(game.actor.position.x < spawn.x - 2 and absf(game.actor.position.y) < 0.05
		and game.sim.seconds > clock, "outdoors: walking and clock")
	game.face(-PI / 2, 0.0)
	game.actor.position = spawn
	_press(game, KEY_W, true)
	await _frames(tree, 90)
	_press(game, KEY_W, false)
	await _frames(tree, 2)
	check.call(game.actor.position.x < plan.buildings[plan.home].door.x - 0.2, "collision: cannot walk into home")
	check.call(game.focus() == "home", "door: home in reach")
	var held := []
	for id in plan.buildings:
		var building: Dictionary = plan.buildings[id]
		game.actor.position = building.spawn
		game.actor.velocity = Vector3.ZERO
		game.actor.rotation.y = -PI / 2
		game.eye.rotation.x = -0.2
		await _frames(tree, 3)
		var wanted: String = "home" if id == plan.home else "locked"
		if game.focus() != wanted or game.actor.position.distance_to(building.spawn) > 0.1:
			held.append(id)
		if id != plan.home and game.prompt.text != building.address + "   -   Locked":
			held.append(id + " prompt")
	check.call(held.is_empty(), "door: every building entrance clear, prompt is address only %s" % [held.slice(0, 3)])
	var secrets := []
	for person in game.sim.registry.people.values():
		if not person.is_player:
			secrets.append(person.last)
	check.call(game.outside.find_children("*", "Label3D", true, false).is_empty()
		and plan.buildings.values().all(func(x): return secrets.all(func(s): return not x.address.contains(s + " "))),
		"privacy: no names on buildings")
	var edge: Rect2 = plan.bounds
	game.actor.position = Vector3(edge.position.x + 1.2, 0, edge.position.y + 1.2)
	game.actor.rotation.y = PI / 2
	_press(game, KEY_W, true)
	await _frames(tree, 90)
	_press(game, KEY_W, false)
	check.call(game.actor.position.x > edge.position.x and absf(game.actor.position.y) < 0.05, "collision: boundary holds")
	game.menu(true)
	var paused_at: float = game.sim.seconds
	await _frames(tree, 3)
	check.call(game.sim.seconds == paused_at, "outdoors: pause")
	game.walk()

	# --- persistence outdoors ---
	game.actor.position = spawn + Vector3(-1, 0, 2)
	await _frames(tree, 3)
	check.call(game.sim.save_slot(SLOT), "save: outdoors")
	var saved: Vector3 = game.sim.location
	var copy := World.new(0)
	check.call(copy.load_slot(SLOT) and copy.area == "outside" and copy.location.distance_to(saved) < 0.001
		and copy.layout() == plan, "save: outdoor position and layout restored")
	var good := FileAccess.get_file_as_string(SLOT)
	var stuck: Dictionary = JSON.parse_string(good)
	var home_center: Vector3 = plan.buildings[plan.home].center
	stuck.position = [home_center.x, 0, home_center.z]
	_write(JSON.stringify(stuck))
	check.call(copy.load_slot(SLOT) and copy.location == spawn, "save: position inside a wall moves to front door")
	for change in [["area", "moon"], ["area", 4], ["position", [1e9, 0, 0]]]:
		var edited: Dictionary = JSON.parse_string(good)
		edited[change[0]] = change[1]
		_write(JSON.stringify(edited))
		check.call(not World.new(0).load_slot(SLOT), "save: rejects bad %s %s" % change)
	# Loading an outdoor world into a running game shows the outdoor scene.
	_write(good)
	var restored := World.new(0)
	restored.load_slot(SLOT)
	game.sim = restored
	game.reset_pose()
	game.walk()
	await _frames(tree, 3)
	check.call(game.outside.is_inside_tree() and not game.room.is_inside_tree()
		and game.actor.position.distance_to(saved) < 0.1, "load: resumes outdoors")

	# --- return home ---
	game.actor.position = spawn
	game.actor.rotation.y = -PI / 2
	await _frames(tree, 3)
	_press(game, KEY_E, true)
	_press(game, KEY_E, false)
	await _frames(tree, 5)
	check.call(game.sim.area == "residence" and game.room.is_inside_tree() and not game.outside.is_inside_tree()
		and game.actor.position.distance_to(World.INDOOR_ENTRY) < 0.1, "transition: back home")
	game.actor.position = Vector3(0, 0, -1.25)
	game.actor.rotation.y = 0
	game.eye.rotation.x = -0.34
	await _frames(tree, 3)
	check.call(game.focus() == "laptop", "home: laptop still works")
	check.call(JSON.stringify(restored.registry) == registry_before, "registry: unchanged by exploring")
	game.start(false)
	await _frames(tree, 2)
	check.call(game.sim.area == "residence" and game.outside == null, "new game: old outdoor scene discarded")

	# --- real Phase 2.2 (version 2) save ---
	_clean()
	var legacy := FileAccess.get_file_as_string("res://tests/fixtures/phase22_v2.json")
	_write(legacy)
	var old := World.new(0)
	check.call(old.load_slot(SLOT) and old.loaded_version == 2 and old.area == "residence"
		and old.location == Vector3(1, 0, 1) and old.device.cwd == "/home/ash/notes"
		and old.registry.relationships[0].trust == 99, "migration: version 2 state and world kept")
	check.call(old.device.hostname == "gem-0037" and old.registry.devices[old.device.id].hostname == "gem-0037"
		and old.command("hostname") == "gem-0037", "migration: version 2 legacy hostname updated to gem")
	check.call(old.save_slot(SLOT) and old.save_slot(SLOT)
		and FileAccess.get_file_as_string(SLOT + ".v2.bak") == legacy, "migration: original v2 save retained")
	_clean()
