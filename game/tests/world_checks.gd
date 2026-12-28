extends RefCounted
## World generation and persistence checks, called from run.gd.

const World = preload("../scripts/sim/world.gd")
const Generator = preload("../scripts/sim/population/generator.gd")
const Validator = preload("../scripts/sim/population/validator.gd")
const Registry = preload("../scripts/sim/population/registry.gd")
const SLOT := "user://phase22-test.save"

static func _write(path: String, text: String):
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()

static func _clean():
	var folder := DirAccess.open("user://")
	for name in folder.get_files():
		if name.begins_with(SLOT.get_file()):
			folder.remove(name)

static func run(check: Callable):
	_clean()
	var data := Generator.generate(37)
	check.call(not data.is_empty() and Validator.validate(data).is_empty(), "world: default generation valid")
	check.call(data.meta.population == 24 and data.people.size() == 25 and data.organizations.size() == 1,
		"world: 24 NPCs, player, one corporation")
	check.call(data.departments.size() >= 5 and data.departments.size() <= 7, "world: 5-7 departments")
	var civilians: Array = data.people.values().filter(func(p): return not p.is_player and p.employer_id == "")
	check.call(civilians.size() == 8, "world: independent civilians")
	seed(1)
	var first := JSON.stringify(Generator.generate(37))
	seed(999)
	check.call(first == JSON.stringify(Generator.generate(37)), "world: reproducible despite global RNG")
	var other := Generator.generate(38)
	var names := func(d): return d.people.values().map(func(p): return Registry.full_name(p))
	check.call(names.call(data) != names.call(other), "world: seeds differ")

	var problems := []
	for run_seed in 300:
		var population: int = [10, 11, 12, 13, 24, 35][run_seed % 6]
		var errors := Validator.validate(Generator.generate(run_seed, population))
		if not errors.is_empty():
			problems.append([run_seed, population, errors[0]])
	for case in [[0, 1000], [4294967295, 24], [5, 200]]:
		if not Validator.validate(Generator.generate(case[0], case[1])).is_empty():
			problems.append(case)
	check.call(problems.is_empty(), "world: 303 seed/size combinations valid %s" % [problems.slice(0, 3)])
	check.call(Generator.generate(1, 9).is_empty() and Generator.generate(1, 1001).is_empty(), "world: size limits")

	# Independent spot checks, not relying on the validator.
	var ids := {}
	var total := 0
	for collection in ["organizations","departments","people","properties","devices","accounts","records"]:
		for id in data[collection]:
			ids[id] = true
			total += 1
	check.call(ids.size() == total, "world: ids unique across collections")
	var home: Dictionary = data.properties[data.people[data.meta.player_id].residence_id]
	var world := World.new(37)
	world.ensure_world()
	var laptop: Dictionary = world.registry.devices[world.device.id]
	check.call(home.playable_scene == "residence" and laptop.property_id == home.id
		and laptop.hostname == world.device.hostname, "world: player residence and laptop")
	var hostnames := {}
	for device in data.devices.values():
		hostnames[device.hostname] = true
	check.call(world.device.hostname == "gem-0037" and World.new(37).device.hostname == world.device.hostname
		and Generator.generate(37).devices[world.device.id].hostname == "gem-0037"
		and hostnames.size() == data.devices.size() and hostnames.has("gem-0037"),
		"world: deterministic gem hostname and unique hostnames")
	var matching := true
	for record in data.records.values():
		var text := Registry.render(data, record.id)
		matching = matching and text != ""
		if record.kind == "profile":
			var person: Dictionary = data.people[record.subject_id]
			matching = matching and text.contains(Registry.full_name(person)) and text.contains(person.occupation)
		if record.kind == "employee_directory":
			for person in data.people.values():
				if person.employer_id != "":
					matching = matching and text.contains("%s | %s | %s" % [Registry.full_name(person),
						person.occupation, data.departments[person.department_id].name])
	check.call(matching, "world: records match authoritative data")

	var crossing := {}
	for id in data.schedules:
		for block in data.schedules[id]:
			if block.end <= block.start:
				crossing = {"id": id, "block": block}
	var late: int = crossing.block.start
	var early: int = posmod(crossing.block.end - 1, 1440)
	check.call(not crossing.is_empty()
		and Registry.activity(data, crossing.id, late * 60) == crossing.block
		and Registry.activity(data, crossing.id, 86400 + early * 60) == crossing.block
		and Registry.activity(data, crossing.id, crossing.block.end * 60) != crossing.block,
		"world: schedules across midnight")
	var covered := true
	for id in data.schedules:
		for minute in 1440:
			covered = covered and not Registry.activity(data, id, minute * 60).is_empty()
	check.call(covered, "world: every minute scheduled")

	var secret := world.command("ls") + world.command("cat readme") + world.command("help") + world.command("cat notes/drop")
	check.call(world.registry.people.values().all(func(p): return p.is_player or not secret.contains(p.last + " "))
		and world.command("cat /srv-directory") == "No such path", "world: terminal exposes no hidden data")

	# Persistence: stored data is used as-is, never regenerated.
	var subject: String = world.registry.relationships[0].from_id
	world.registry.relationships[0].trust = 99
	world.registry.people[subject].age = 41
	var copy := World.new(1)
	check.call(world.save_slot(SLOT) and copy.load_slot(SLOT) and copy.registry == world.registry
		and copy.registry.people.keys().size() == 25 and copy.loaded_version == 6, "save: world round trip")
	check.call(copy.registry.people[subject].age is int and copy.registry.people[subject].age == 41,
		"save: changes persist, integers stay integers")
	var good := FileAccess.get_file_as_string(SLOT)

	var damage := {
		"missing world": func(d): d.erase("world"),
		"wrong collection type": func(d): d.world.people = [],
		"entity not a dictionary": func(d): d.world.devices[d.device.id] = 5,
		"missing field": func(d): d.world.people.values()[0].erase("age"),
		"fractional number": func(d): d.world.people.values()[0].age = 30.5,
		"dangling residence": func(d): d.world.people.values()[0].residence_id = "prop-9999",
		"dangling account device": func(d): d.world.accounts.values()[0].device_id = "nope",
		"self relationship": func(d): d.world.relationships[0].to_id = d.world.relationships[0].from_id,
		"schedule gap": func(d): d.world.schedules.values()[0].pop_back(),
		"schedule junk": func(d): d.world.schedules.values()[0][0] = "x",
		"foreign seed": func(d): d.world.meta.seed = 38,
		"future generator": func(d): d.world.meta.generator_version = 3,
		"future save": func(d): d.version = 7}
	for title in damage:
		var broken: Dictionary = JSON.parse_string(good)
		damage[title].call(broken)
		_write(SLOT, JSON.stringify(broken))
		var target := World.new(5)
		check.call(not target.load_slot(SLOT) and target.world_seed == 5 and target.registry.is_empty(),
			"save: rejects " + title)

	# The last damaged file is a "future" save; saving over it must keep it.
	var future := FileAccess.get_file_as_string(SLOT)
	check.call(World.new(9).save_slot(SLOT) and FileAccess.get_file_as_string(SLOT + ".unreadable.bak") == future,
		"save: incompatible file preserved before overwrite")
	_write(SLOT, "{")
	check.call(World.new(9).save_slot(SLOT) and FileAccess.get_file_as_string(SLOT + ".unreadable.bak") == future
		and FileAccess.get_file_as_string(SLOT + ".unreadable2.bak") == "{", "save: earlier copies not overwritten")

	# Migration of a real save written by the Phase 2.1 code.
	_clean()
	var legacy := FileAccess.get_file_as_string("res://tests/fixtures/phase21_v1.json")
	_write(SLOT, legacy)
	var old := World.new(0)
	check.call(old.load_slot(SLOT) and old.loaded_version == 1 and old.world_seed == 37
		and old.seconds == 100000.5 and old.device.cwd == "/home/ash/notes" and old.location == Vector3(1,0,1),
		"migration: player state kept")
	check.call(old.device.hostname == "gem-0037" and old.registry.devices[old.device.id].hostname == "gem-0037"
		and old.command("hostname") == "gem-0037" and old.computer().nodes["/etc/hostname"].text == "gem-0037",
		"migration: legacy hostname updated to gem")
	check.call(JSON.stringify(old.registry) == first, "migration: world built from saved seed")
	check.call(FileAccess.get_file_as_string(SLOT) == legacy, "migration: loading does not write")
	check.call(old.save_slot(SLOT) and old.save_slot(SLOT) and FileAccess.get_file_as_string(SLOT + ".v1.bak") == legacy,
		"migration: original v1 save retained after repeat saves")
	_clean()
