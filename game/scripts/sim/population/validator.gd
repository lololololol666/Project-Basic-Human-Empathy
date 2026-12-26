extends RefCounted
## Checks a world dictionary. Returns a list of problems; empty means valid.
## Shape is checked first so that damaged data cannot crash the reference checks.

const Generator = preload("generator.gd")
const Pools = preload("pools.gd")

const S := TYPE_STRING
const I := TYPE_INT
const SHAPES := {
	"organizations": {"id":S,"name":S,"kind":S,"industry":S,"description":S,"director_id":S},
	"departments": {"id":S,"name":S,"organization_id":S,"manager_id":S},
	"people": {"id":S,"first":S,"last":S,"age":I,"is_player":TYPE_BOOL,"occupation":S,"status":S,
		"employer_id":S,"department_id":S,"manager_id":S,"residence_id":S,"workplace_id":S,
		"traits":TYPE_DICTIONARY},
	"properties": {"id":S,"type":S,"label":S,"owner_id":S,"address":S,"plot":TYPE_ARRAY,"playable_scene":S},
	"devices": {"id":S,"hostname":S,"category":S,"owner_id":S,"user_id":S,"property_id":S,"hardware":S,"status":S},
	"accounts": {"id":S,"username":S,"kind":S,"owner_id":S,"user_id":S,"device_id":S,"organization_id":S,"role":S},
	"records": {"id":S,"kind":S,"subject_id":S,"device_id":S}}
const RELATIONSHIP := {"kind":S,"from_id":S,"to_id":S,"familiarity":I,"trust":I,"suspicion":I}
const BLOCK := {"activity":S,"start":I,"end":I,"property_id":S}
const META := {"seed":I,"generator_version":I,"population":I,"player_id":S,"corporation_id":S}

static func validate(data: Variant) -> PackedStringArray:
	var errors := _shape(data)
	if errors.is_empty():
		_references(data, errors)
	return errors

static func _fits(value: Variant, shape: Dictionary) -> bool:
	if not value is Dictionary or value.size() != shape.size():
		return false
	for key in shape:
		if not value.has(key) or typeof(value[key]) != shape[key]:
			return false
	return true

static func _shape(data: Variant) -> PackedStringArray:
	var bad := PackedStringArray()
	if not data is Dictionary or data.size() != SHAPES.size() + 3:
		bad.append("world: wrong top-level structure")
		return bad
	if not _fits(data.get("meta"), META):
		bad.append("meta: malformed")
	var ids := {}
	for collection in SHAPES:
		if not data.get(collection) is Dictionary:
			bad.append(collection + ": not a dictionary")
			continue
		for id in data[collection]:
			var entity = data[collection][id]
			if not id is String or not _fits(entity, SHAPES[collection]) or entity.id != id:
				bad.append("%s: malformed entity %s" % [collection, id])
			elif ids.has(id):
				bad.append("duplicate id " + id)
			ids[id] = true
	if not data.get("relationships") is Array:
		bad.append("relationships: not an array")
	else:
		for link in data.relationships:
			if not _fits(link, RELATIONSHIP):
				bad.append("relationships: malformed entry")
	if not data.get("schedules") is Dictionary:
		bad.append("schedules: not a dictionary")
	else:
		for id in data.schedules:
			var blocks = data.schedules[id]
			if not blocks is Array or not blocks.all(func(b): return _fits(b, BLOCK)):
				bad.append("schedules: malformed schedule for %s" % id)
	return bad

static func _need(errors: PackedStringArray, ok: bool, message: String):
	if not ok:
		errors.append(message)

static func _references(data: Dictionary, errors: PackedStringArray):
	var meta: Dictionary = data.meta
	var people: Dictionary = data.people
	var orgs: Dictionary = data.organizations
	var departments: Dictionary = data.departments
	var properties: Dictionary = data.properties
	var devices: Dictionary = data.devices
	var npcs := people.values().filter(func(p): return not p.is_player)

	_need(errors, meta.generator_version >= 1 and meta.generator_version <= Generator.VERSION,
		"meta: unsupported generator version")
	_need(errors, meta.population == npcs.size() and npcs.size() >= Generator.MIN_POPULATION
		and npcs.size() <= Generator.MAX_POPULATION, "meta: population mismatch")
	_need(errors, orgs.size() == 1 and orgs.has(meta.corporation_id), "meta: need exactly one corporation")
	_need(errors, people.size() == npcs.size() + 1 and people.has(meta.player_id)
		and people[meta.player_id].is_player, "meta: need exactly one player")
	if not errors.is_empty():
		return
	var org: Dictionary = orgs[meta.corporation_id]
	_need(errors, people.has(org.director_id) and people[org.director_id].employer_id == org.id,
		"organization: invalid director")

	var names := {}
	for department in departments.values():
		_need(errors, department.organization_id == org.id, department.id + ": unknown organization")
		_need(errors, people.has(department.manager_id)
			and people[department.manager_id].department_id == department.id,
			department.id + ": manager is not a member")

	for person in people.values():
		var id: String = person.id
		var full: String = person.first + " " + person.last
		_need(errors, not names.has(full), id + ": duplicate name")
		names[full] = true
		_need(errors, person.first != "" and person.age >= 18 and person.age <= 100, id + ": bad name or age")
		_need(errors, person.status in ["employed","self_employed","unemployed","retired","student"], id + ": bad status")
		_need(errors, person.traits.size() == Pools.TRAITS.size() and Pools.TRAITS.all(
			func(t): return person.traits.get(t) is int and person.traits[t] >= 0 and person.traits[t] <= 100),
			id + ": bad traits")
		_need(errors, properties.has(person.residence_id) and properties[person.residence_id].type
			== ("player_residence" if person.is_player else "npc_residence"), id + ": bad residence")
		_need(errors, person.workplace_id == "" or properties.has(person.workplace_id), id + ": bad workplace")
		if person.status == "employed":
			_need(errors, person.employer_id == org.id and departments.has(person.department_id),
				id + ": bad employment")
			_need(errors, properties.has(person.workplace_id)
				and properties[person.workplace_id].type == "corporate_office", id + ": no office")
			if departments.has(person.department_id):
				var manager: String = departments[person.department_id].manager_id
				var expected: String = "" if id == org.director_id else (org.director_id if id == manager else manager)
				_need(errors, person.manager_id == expected, id + ": manager disagrees with department")
		else:
			_need(errors, person.employer_id == "" and person.department_id == ""
				and person.manager_id == "", id + ": job fields on a non-employee")

	var plots := {}
	var addresses := {}
	var player_homes := 0
	for property in properties.values():
		var id: String = property.id
		_need(errors, property.type in ["player_residence","npc_residence","corporate_office","commercial"], id + ": bad type")
		if property.type == "corporate_office":
			_need(errors, property.owner_id == org.id, id + ": office not owned by corporation")
		else:
			_need(errors, people.has(property.owner_id), id + ": bad owner")
			if property.type != "commercial" and people.has(property.owner_id):
				_need(errors, people[property.owner_id].residence_id == id, id + ": owner lives elsewhere")
		_need(errors, property.plot.size() == 2 and property.plot.all(func(v): return v is int and v >= 0)
			and property.plot[0] < 16 and property.plot[1] < 1024,
			id + ": bad plot")
		_need(errors, not plots.has(str(property.plot)) and not addresses.has(property.address), id + ": duplicate location")
		plots[str(property.plot)] = true
		addresses[property.address] = true
		if property.type == "player_residence":
			player_homes += 1
			_need(errors, property.owner_id == meta.player_id and property.playable_scene == "residence",
				id + ": bad player residence")
	_need(errors, player_homes == 1, "properties: need exactly one player residence")

	var hostnames := {}
	var has_device := {}
	for device in devices.values():
		var id: String = device.id
		_need(errors, not hostnames.has(device.hostname), id + ": duplicate hostname")
		hostnames[device.hostname] = true
		_need(errors, device.category in ["laptop","desktop","workstation","server"]
			and device.hardware in ["basic","standard","advanced"]
			and device.status in ["online","offline"], id + ": bad classification")
		_need(errors, properties.has(device.property_id), id + ": bad location")
		var user: String = device.user_id
		if device.category == "server":
			_need(errors, device.owner_id == org.id and user == "", id + ": bad server ownership")
		elif not people.has(user):
			errors.append(id + ": bad user")
		elif device.category == "workstation":
			_need(errors, device.owner_id == org.id and people[user].employer_id == org.id
				and device.property_id == people[user].workplace_id, id + ": bad workstation assignment")
		else:
			_need(errors, device.owner_id == user and device.property_id == people[user].residence_id,
				id + ": bad personal device")
			has_device[user] = true
	for id in people:
		_need(errors, has_device.has(id), id + ": no personal device")

	var usernames := {}
	for account in data.accounts.values():
		var id: String = account.id
		_need(errors, account.username != "" and not usernames.has(account.username), id + ": duplicate username")
		usernames[account.username] = true
		if not people.has(account.user_id) or not devices.has(account.device_id):
			errors.append(id + ": bad user or device")
			continue
		var device: Dictionary = devices[account.device_id]
		if account.kind == "personal":
			_need(errors, account.owner_id == account.user_id and account.organization_id == ""
				and device.user_id == account.user_id, id + ": bad personal account")
		elif account.kind in ["employee","admin"]:
			_need(errors, account.owner_id == org.id and account.organization_id == org.id
				and people[account.user_id].employer_id == org.id, id + ": bad corporate account")
			_need(errors, device.category == "server" if account.kind == "admin"
				else device.user_id == account.user_id, id + ": account on wrong device")
		else:
			errors.append(id + ": bad kind")

	var links := {}
	for link in data.relationships:
		var key: String = link.kind + ":" + link.from_id + ":" + link.to_id
		_need(errors, link.kind in ["family","friendship","coworker","acquaintance","manager","subordinate"], key + ": bad kind")
		_need(errors, people.has(link.from_id) and people.has(link.to_id) and link.from_id != link.to_id, key + ": bad endpoints")
		_need(errors, not links.has(key), key + ": duplicate")
		_need(errors, [link.familiarity, link.trust, link.suspicion].all(func(v): return v >= 0 and v <= 100), key + ": out of range")
		links[key] = true
	for link in data.relationships:
		var inverse: String = {"manager":"subordinate","subordinate":"manager"}.get(link.kind, link.kind)
		_need(errors, links.has(inverse + ":" + link.to_id + ":" + link.from_id), link.kind + ": missing inverse")
		if link.kind == "manager" and people.has(link.to_id):
			_need(errors, people[link.to_id].manager_id == link.from_id, "relationship disagrees with manager of " + link.to_id)
	for person in people.values():
		if person.manager_id != "":
			_need(errors, links.has("manager:" + person.manager_id + ":" + person.id), person.id + ": missing manager link")

	_need(errors, data.schedules.size() == npcs.size(), "schedules: one per NPC required")
	for person in npcs:
		var blocks: Array = data.schedules.get(person.id, [])
		var total := 0
		for i in blocks.size():
			var block: Dictionary = blocks[i]
			var in_range: bool = block.start >= 0 and block.start < 1440 and block.end >= 0 and block.end < 1440
			_need(errors, in_range and block.activity in ["sleep","home","work","personal"]
				and properties.has(block.property_id), person.id + ": bad schedule block")
			_need(errors, block.end == blocks[(i + 1) % blocks.size()].start, person.id + ": gap or overlap")
			total += posmod(block.end - block.start, 1440)
			if block.activity == "work":
				_need(errors, block.property_id == person.workplace_id, person.id + ": works elsewhere")
			elif block.activity in ["sleep","home"]:
				_need(errors, block.property_id == person.residence_id, person.id + ": home elsewhere")
		_need(errors, total == 1440, person.id + ": schedule does not cover one day")

	for record in data.records.values():
		var subjects: Dictionary = {"employee_directory":orgs, "device_inventory":orgs, "occupancy":orgs,
			"department_roster":departments, "profile":people}.get(record.kind, {})
		_need(errors, subjects.has(record.subject_id) and devices.has(record.device_id), record.id + ": bad reference")
