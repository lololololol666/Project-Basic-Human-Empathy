extends RefCounted
## Deterministic world generation. Same seed + population + VERSION = same data.
## All numbers are ints so that data survives a JSON round trip unchanged.

const Pools = preload("pools.gd")
const VERSION := 2
const DEFAULT_POPULATION := 24
const MIN_POPULATION := 10
const MAX_POPULATION := 1000

var _rng := RandomNumberGenerator.new()
var _seed: int
var _data: Dictionary
var _npcs: Array[String] = []
var _employees: Array[String] = []
var _names := {}
var _plots := 0

## Returns {} if the population is out of range.
static func generate(world_seed: int, population := DEFAULT_POPULATION) -> Dictionary:
	if population < MIN_POPULATION or population > MAX_POPULATION:
		return {}
	return new()._build(world_seed, population)

func _build(world_seed: int, population: int) -> Dictionary:
	_seed = world_seed
	_data = {"meta": {}, "organizations": {}, "departments": {}, "people": {},
		"properties": {}, "devices": {}, "accounts": {}, "relationships": [],
		"schedules": {}, "records": {}}
	_stage("identity"); _identity(population)
	_stage("organization"); _organization(population)
	_stage("people"); var households := _people(population)
	_stage("employment"); _employment()
	_stage("properties"); _properties(households)
	_stage("relationships"); _relationships(households)
	_stage("devices"); _devices()
	_stage("accounts"); _accounts()
	_stage("records"); _records()
	_stage("schedules"); _schedules()
	return _data

## Each stage has its own stream, so changing one stage does not reshuffle
## the random draws of every stage after it.
func _stage(title: String):
	_rng.seed = ("%d:%d:%s" % [VERSION, _seed, title]).sha256_text().left(15).hex_to_int()

func _int(low: int, high: int) -> int:
	return _rng.randi_range(low, high)

func _pick(list: Array) -> Variant:
	return list[_int(0, list.size() - 1)]

func _shuffled(list: Array) -> Array:
	var out := list.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := _int(0, i)
		var held = out[i]
		out[i] = out[j]
		out[j] = held
	return out

func _add(collection: String, prefix: String, fields: Dictionary) -> String:
	var id := "%s-%04d" % [prefix, _data[collection].size() + 1]
	fields["id"] = id
	_data[collection][id] = fields
	return id

# --- 1. identity ---
func _identity(population: int):
	_data.meta = {"seed": _seed, "generator_version": VERSION, "population": population,
		"player_id": "operator-%d" % _seed, "corporation_id": "org-0001"}

# --- 2. organization and departments ---
func _organization(population: int):
	var head: String = _pick(Pools.COMPANY_HEAD)
	var tail: String = _pick(Pools.COMPANY_TAIL)
	var industry: String = _pick(Pools.INDUSTRIES.keys())
	_add("organizations", "org", {"name": head + " " + tail, "kind": "corporation",
		"industry": industry, "description": Pools.INDUSTRIES[industry], "director_id": ""})
	var staff := roundi(population * 2.0 / 3.0)
	var most := mini(7, staff / 2)
	var count := _int(mini(5, most), most)
	var optional: Array = Pools.DEPARTMENTS.keys().filter(
		func(d): return d not in Pools.REQUIRED_DEPARTMENTS)
	var chosen: Array = Pools.REQUIRED_DEPARTMENTS.duplicate()
	chosen.append_array(_shuffled(optional).slice(0, count - chosen.size()))
	for title in chosen:
		_add("departments", "dept", {"name": title, "organization_id": "org-0001", "manager_id": ""})

# --- 3. people and households ---
func _person(first: String, last: String, fields: Dictionary) -> String:
	var person := {"first": first, "last": last, "age": 0, "is_player": false,
		"occupation": "", "status": "", "employer_id": "", "department_id": "",
		"manager_id": "", "residence_id": "", "workplace_id": "", "traits": {}}
	person.merge(fields, true)
	for trait_name in Pools.TRAITS:
		person.traits[trait_name] = _int(0, 100)
	return _add("people", "person", person)

## Returns households as {"members": [ids], "family": bool}.
func _people(population: int) -> Array:
	var households := []
	while _npcs.size() < population:
		var roll := _int(1, 100)
		var size := 1 if roll <= 50 else (2 if roll <= 85 else 3)
		size = mini(size, population - _npcs.size())
		var family := size > 1 and _int(1, 100) <= 60
		var shared := ""
		var members := []
		for i in size:
			var first: String = _pick(Pools.FIRST)
			var last: String = shared if family and shared != "" else _pick(Pools.LAST)
			while _names.has(first + " " + last):
				first = _pick(Pools.FIRST)
				# A full surname can run out in huge worlds; a new one is fine.
				last = _pick(Pools.LAST) if not family or _int(1, 10) == 1 else last
			if i == 0:
				shared = last
			_names[first + " " + last] = true
			var id := _person(first, last, {})
			_npcs.append(id)
			members.append(id)
		households.append({"members": members, "family": family})
	var player: String = _data.meta.player_id
	_data.people[player] = {"id": player, "first": "ash", "last": "", "age": 27,
		"is_player": true, "occupation": "Independent operator", "status": "self_employed",
		"employer_id": "", "department_id": "", "manager_id": "", "residence_id": "",
		"workplace_id": "", "traits": {}}
	for trait_name in Pools.TRAITS:
		_data.people[player].traits[trait_name] = 50
	return households

# --- 4. employment and management ---
func _employment():
	var order := _shuffled(_npcs)
	var staff := roundi(_npcs.size() * 2.0 / 3.0)
	_employees.assign(order.slice(0, staff))
	var departments: Array = _data.departments.keys()
	var org: Dictionary = _data.organizations["org-0001"]
	for i in staff:
		var id := _employees[i]
		var person: Dictionary = _data.people[id]
		var department: Dictionary = _data.departments[departments[i % departments.size()]]
		person.status = "employed"
		person.employer_id = org.id
		person.department_id = department.id
		person.age = _int(22, 65)
		if i == 0:
			# The first department is Administration; its manager runs the company.
			org.director_id = id
			department.manager_id = id
			person.occupation = "Managing Director"
		elif i < departments.size():
			department.manager_id = id
			person.manager_id = org.director_id
			person.occupation = department.name + " Manager"
		else:
			person.manager_id = department.manager_id
			person.occupation = _pick(Pools.DEPARTMENTS[department.name])
	var civilians := order.slice(staff)
	for i in civilians.size():
		var person: Dictionary = _data.people[civilians[i]]
		# At least two civilians are self-employed; the first one found runs the market.
		var status: String = "self_employed" if i < 2 else _pick(
			["self_employed","unemployed","retired","student"])
		person.status = status
		match status:
			"self_employed":
				person.occupation = _pick(Pools.SELF_EMPLOYED)
				person.age = _int(24, 70)
			"unemployed":
				person.occupation = "Between jobs"
				person.age = _int(19, 64)
			"retired":
				person.occupation = "Retired"
				person.age = _int(62, 85)
			"student":
				person.occupation = "Student"
				person.age = _int(18, 30)

# --- 5 and 6. properties, residences and workplaces ---
func _property(type: String, owner: String, label: String) -> String:
	var street: String = Pools.STREETS[_plots % Pools.STREETS.size()]
	var number := 10 + 2 * (_plots / Pools.STREETS.size())
	var fields := {"type": type, "label": label, "owner_id": owner,
		"address": "%d %s Street" % [number, street], "plot": [_plots % 16, _plots / 16],
		"playable_scene": ""}
	_plots += 1
	return _add("properties", "prop", fields)

func _properties(households: Array):
	var player: String = _data.meta.player_id
	var home := _property("player_residence", player, "Residence")
	_data.properties[home].playable_scene = "residence"
	_data.people[player].residence_id = home
	for household in households:
		var residence := _property("npc_residence", household.members[0], "Residence")
		for id in household.members:
			_data.people[id].residence_id = residence
	var org: Dictionary = _data.organizations["org-0001"]
	var offices := [_property("corporate_office", org.id, org.name + " Headquarters")]
	if _employees.size() > 20:
		offices.append(_property("corporate_office", org.id, org.name + " Annex"))
	var department_offices := {}
	var departments: Array = _data.departments.keys()
	for i in departments.size():
		department_offices[departments[i]] = offices[i % offices.size()]
	for id in _employees:
		_data.people[id].workplace_id = department_offices[_data.people[id].department_id]
	var market := ""
	for id in _npcs:
		var person: Dictionary = _data.people[id]
		if person.status != "self_employed":
			continue
		if market == "":
			market = _property("commercial", id, person.last + " Market")
			person.workplace_id = market
			person.occupation = "Shopkeeper"
		else:
			# One market per world; everyone else self-employed works from home.
			person.workplace_id = person.residence_id
			if person.occupation == "Shopkeeper":
				person.occupation = "Repair Technician"

# --- 4 (continued). relationships, once homes and jobs are known ---
func _link(seen: Dictionary, kind: String, from: String, to: String):
	var key := kind + ":" + from + ":" + to
	if from == to or seen.has(key):
		return
	seen[key] = true
	_data.relationships.append({"kind": kind, "from_id": from, "to_id": to,
		"familiarity": _int(20, 90), "trust": _int(20, 80), "suspicion": _int(0, 20)})

func _mutual(seen: Dictionary, kind: String, a: String, b: String):
	_link(seen, kind, a, b)
	_link(seen, kind, b, a)

func _relationships(households: Array):
	var seen := {}
	for household in households:
		var members: Array = household.members
		for i in members.size():
			for j in range(i + 1, members.size()):
				_mutual(seen, "family" if household.family else "friendship", members[i], members[j])
	var teams := {}
	for id in _employees:
		var person: Dictionary = _data.people[id]
		if person.manager_id != "":
			_link(seen, "manager", person.manager_id, id)
			_link(seen, "subordinate", id, person.manager_id)
		teams.get_or_add(person.department_id, []).append(id)
	# Each person knows up to 3 neighbours, so links grow linearly, not quadratically.
	for team in teams.values():
		for i in team.size():
			for step in range(1, 4):
				_mutual(seen, "coworker", team[i], team[(i + step) % team.size()])
	for id in _npcs:
		var other: String = _pick(_npcs)
		var kind := "friendship" if _int(1, 100) <= 35 else "acquaintance"
		var linked := ["family","friendship","coworker","acquaintance","manager","subordinate"].any(
			func(k): return seen.has(k + ":" + id + ":" + other))
		if not linked:
			_mutual(seen, kind, id, other)

# --- 7. devices and accounts ---
func _device(hostname: String, category: String, owner: String, user: String,
		property: String, hardware: String, status := "online") -> String:
	return _add("devices", "device", {"hostname": hostname, "category": category,
		"owner_id": owner, "user_id": user, "property_id": property,
		"hardware": hardware, "status": status})

func _devices():
	var player: String = _data.meta.player_id
	var laptop := "machine-%d" % _seed
	_data.devices[laptop] = {"id": laptop, "hostname": "reed-%04d" % (_seed % 10000),
		"category": "laptop", "owner_id": player, "user_id": player,
		"property_id": _data.people[player].residence_id, "hardware": "basic", "status": "online"}
	var number := 0
	for id in _npcs:
		number += 1
		var category: String = _pick(["laptop","laptop","desktop"])
		_device("home-%04d" % number, category, id, id, _data.people[id].residence_id,
			_pick(["basic","basic","standard","advanced"]), _pick(["online","online","offline"]))
	var org: String = _data.meta.corporation_id
	for i in _employees.size():
		var person: Dictionary = _data.people[_employees[i]]
		_device("ws-%04d" % (i + 1), "workstation", org, person.id, person.workplace_id, "standard")
	var headquarters: String = _data.people[_data.organizations[org].director_id].workplace_id
	for role in ["files","mail","directory"]:
		_device("srv-" + role, "server", org, "", headquarters, "advanced")

func _account(username: String, kind: String, owner: String, user: String,
		device: String, organization: String, role: String):
	_add("accounts", "account", {"username": username, "kind": kind, "owner_id": owner,
		"user_id": user, "device_id": device, "organization_id": organization, "role": role})

func _accounts():
	var personal := {}
	var workstations := {}
	var servers := []
	for device in _data.devices.values():
		if device.category == "server":
			servers.append(device.id)
		elif device.category == "workstation":
			workstations[device.user_id] = device.id
		else:
			personal[device.user_id] = device.id
	var player: String = _data.meta.player_id
	_account("ash", "personal", player, player, personal[player], "", "owner")
	var taken := {"ash": true}
	var org: String = _data.meta.corporation_id
	for id in _npcs:
		var person: Dictionary = _data.people[id]
		var username: String = (person.first + "." + person.last).to_lower()
		taken[username] = true
		_account(username, "personal", id, id, personal[id], "", "owner")
	for id in _employees:
		var person: Dictionary = _data.people[id]
		var base: String = (person.first.left(1) + person.last).to_lower()
		var username := base
		var suffix := 2
		while taken.has(username):
			username = base + str(suffix)
			suffix += 1
		taken[username] = true
		_account(username, "employee", org, id, workstations[id], org, "staff")
	var it_staff := _employees.filter(func(id):
		return _data.departments[_data.people[id].department_id].name == "Information Technology")
	for i in servers.size():
		var admin: String = it_staff[i % it_staff.size()]
		var hostname: String = _data.devices[servers[i]].hostname
		_account("admin-" + hostname.trim_prefix("srv-"), "admin", org, admin,
			servers[i], org, "administrator")

# --- 8. information records ---
## Records hold references only. registry.gd renders their text from the
## authoritative entities, so a record can never disagree with the world.
func _records():
	var servers := {}
	for device in _data.devices.values():
		if device.category == "server":
			servers[device.hostname] = device.id
	var org: String = _data.meta.corporation_id
	_add("records", "record", {"kind": "employee_directory", "subject_id": org, "device_id": servers["srv-directory"]})
	_add("records", "record", {"kind": "device_inventory", "subject_id": org, "device_id": servers["srv-files"]})
	_add("records", "record", {"kind": "occupancy", "subject_id": org, "device_id": servers["srv-files"]})
	for id in _data.departments:
		_add("records", "record", {"kind": "department_roster", "subject_id": id, "device_id": servers["srv-files"]})
	var personal := {}
	for device in _data.devices.values():
		if device.category in ["laptop","desktop"]:
			personal[device.user_id] = device.id
	for id in _npcs:
		_add("records", "record", {"kind": "profile", "subject_id": id, "device_id": personal[id]})

# --- 9. schedules (minutes after midnight; end <= start crosses midnight) ---
func _schedules():
	var shops: Array = _data.properties.values().filter(func(p): return p.type == "commercial")
	for id in _npcs:
		var person: Dictionary = _data.people[id]
		var home: String = person.residence_id
		var outing: String = home if _int(1, 2) == 1 else _pick(shops).id
		var blocks := []
		if person.workplace_id != "":
			var night: bool = person.status == "employed" and _int(1, 6) == 1 \
				and _data.departments[person.department_id].name == "Security"
			var start := 22 * 60 if night else _int(16, 20) * 30
			# work 8h, then home, sleep 8h and free time: always totals 24h
			if night:
				blocks = _blocks(start, [["work",480,person.workplace_id],["home",120,home],
					["sleep",480,home],["personal",360,outing]])
			else:
				blocks = _blocks(start, [["work",480,person.workplace_id],["personal",300,outing],
					["home",60,home],["sleep",480,home],["home",120,home]])
		else:
			blocks = _blocks(_int(14, 20) * 30, [["home",240,home],["personal",360,outing],
				["home",360,home],["sleep",480,home]])
		_data.schedules[id] = blocks

func _blocks(start: int, parts: Array) -> Array:
	var out := []
	for part in parts:
		var end: int = (start + part[1]) % 1440
		out.append({"activity": part[0], "start": start, "end": end, "property_id": part[2]})
		start = end
	return out
