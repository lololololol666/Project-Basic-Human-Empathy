extends RefCounted
## Read-only questions about a validated world dictionary.
## This is the hidden truth: player-facing UI must not call it directly.
## Back-references (members, occupants, a person's devices) are derived here
## rather than stored twice.

static func _where(collection: Dictionary, field: String, value: Variant) -> Array:
	var ids := collection.keys().filter(func(id): return collection[id][field] == value)
	ids.sort()
	return ids.map(func(id): return collection[id])

static func members(data: Dictionary, department_id: String) -> Array:
	return _where(data.people, "department_id", department_id)

static func residents(data: Dictionary, property_id: String) -> Array:
	return _where(data.people, "residence_id", property_id)

static func workers(data: Dictionary, property_id: String) -> Array:
	return _where(data.people, "workplace_id", property_id)

## Personal devices plus any assigned workstation.
static func devices_of(data: Dictionary, person_id: String) -> Array:
	return _where(data.devices, "user_id", person_id)

static func devices_at(data: Dictionary, property_id: String) -> Array:
	return _where(data.devices, "property_id", property_id)

static func accounts_of(data: Dictionary, person_id: String) -> Array:
	return _where(data.accounts, "user_id", person_id)

## The schedule block in force at a game-clock time. Empty for the player.
static func activity(data: Dictionary, person_id: String, seconds: float) -> Dictionary:
	var minute := int(seconds / 60) % 1440
	for block in data.schedules.get(person_id, []):
		if posmod(minute - block.start, 1440) < posmod(block.end - block.start, 1440):
			return block
	return {}

static func full_name(person: Dictionary) -> String:
	return (person.first + " " + person.last).strip_edges()

## Text of an information record, built from the entities at the time of reading.
static func render(data: Dictionary, record_id: String) -> String:
	if not data.records.has(record_id):
		return ""
	var record: Dictionary = data.records[record_id]
	var lines := PackedStringArray()
	match record.kind:
		"employee_directory":
			for person in _where(data.people, "employer_id", record.subject_id):
				lines.append("%s | %s | %s" % [full_name(person), person.occupation,
					data.departments[person.department_id].name])
		"department_roster":
			lines.append(data.departments[record.subject_id].name)
			for person in members(data, record.subject_id):
				lines.append("%s | %s" % [full_name(person), person.occupation])
		"device_inventory":
			for device in _where(data.devices, "owner_id", record.subject_id):
				var user := "" if device.user_id == "" else full_name(data.people[device.user_id])
				lines.append("%s | %s | %s" % [device.hostname, device.category, user])
		"occupancy":
			for property in _where(data.properties, "owner_id", record.subject_id):
				lines.append("%s | %s | %d assigned" % [property.label, property.address,
					workers(data, property.id).size()])
		"profile":
			var person: Dictionary = data.people[record.subject_id]
			lines.append("%s | %d | %s | %s" % [full_name(person), person.age, person.occupation,
				data.properties[person.residence_id].address])
	return "\n".join(lines)
