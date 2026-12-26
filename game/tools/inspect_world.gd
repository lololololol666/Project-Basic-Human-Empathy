extends SceneTree
## Developer-only. Prints hidden world data; never wire this into the game UI.
## godot --headless --path game --script res://tools/inspect_world.gd -- --seed=37 --population=24

const Generator = preload("../scripts/sim/population/generator.gd")
const Validator = preload("../scripts/sim/population/validator.gd")
const Registry = preload("../scripts/sim/population/registry.gd")

func _initialize():
	var options := {"seed": "37", "population": "24"}
	for arg in OS.get_cmdline_user_args():
		var pair := arg.trim_prefix("--").split("=")
		if pair.size() == 2 and options.has(pair[0]) and pair[1].is_valid_int():
			options[pair[0]] = pair[1]
		else:
			print("Unknown option: ", arg)
			quit(2)
			return
	var data := Generator.generate(options.seed.to_int(), options.population.to_int())
	if data.is_empty():
		print("Population must be %d-%d" % [Generator.MIN_POPULATION, Generator.MAX_POPULATION])
		quit(2)
		return
	var org: Dictionary = data.organizations[data.meta.corporation_id]
	print("Seed %d  generator v%d" % [data.meta.seed, data.meta.generator_version])
	print("Population %d (+player)  organizations %d" % [data.meta.population, data.organizations.size()])
	print("%s (%s)" % [org.name, org.industry])
	for collection in ["departments","properties","devices","accounts","relationships","records"]:
		print("  %s: %d" % [collection, data[collection].size()])
	for id in data.departments:
		var department: Dictionary = data.departments[id]
		print("\n[%s] %s" % [id, department.name])
		for person in Registry.members(data, id):
			var hosts := Registry.devices_of(data, person.id).map(func(d): return d.hostname)
			var users := Registry.accounts_of(data, person.id).map(func(a): return a.username)
			print("  %s, %s | devices %s | accounts %s" % [Registry.full_name(person),
				person.occupation, ", ".join(hosts), ", ".join(users)])
	print("\nProperties")
	for id in data.properties:
		var property: Dictionary = data.properties[id]
		print("  %s %s, %s | residents %d | workers %d | devices %d" % [property.type, property.label,
			property.address, Registry.residents(data, id).size(), Registry.workers(data, id).size(),
			Registry.devices_at(data, id).size()])
	var errors := Validator.validate(data)
	print("\nValidation (relationships, accounts, references): ",
		"OK" if errors.is_empty() else "\n".join(errors))
	quit(0 if errors.is_empty() else 1)
