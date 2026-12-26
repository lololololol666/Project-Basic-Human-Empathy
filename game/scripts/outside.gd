extends Node3D
## Primitive geometry for a layout. Shows nothing but building shapes:
## no owners, occupants or business names.

const WALLS := {"player_residence": "6b5a52", "npc_residence": "77655c",
	"commercial": "4f6b66", "corporate_office": "4a5466"}
var layout: Dictionary
var sun := DirectionalLight3D.new()
var environment := Environment.new()
var doors := {}
var _meshes := {}
var _materials := {}
var _shapes := {}

func _init(plan: Dictionary):
	layout = plan

func _material(tint: String) -> StandardMaterial3D:
	if not _materials.has(tint):
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(tint)
		_materials[tint] = material
	return _materials[tint]

func _mesh(at: Vector3, size: Vector3, tint: String, parent: Node3D = self, roof := false):
	var key := [size, roof]
	if not _meshes.has(key):
		var mesh: PrimitiveMesh = PrismMesh.new() if roof else BoxMesh.new()
		mesh.size = size
		_meshes[key] = mesh
	var item := MeshInstance3D.new()
	item.mesh = _meshes[key]
	item.material_override = _material(tint)
	item.position = at
	parent.add_child(item)

func _solid(at: Vector3, size: Vector3) -> StaticBody3D:
	if not _shapes.has(size):
		var shape := BoxShape3D.new()
		shape.size = size
		_shapes[size] = shape
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	collision.shape = _shapes[size]
	body.add_child(collision)
	body.position = at
	add_child(body)
	return body

func _ready():
	var bounds: Rect2 = layout.bounds
	var middle := bounds.get_center()
	var ground_size := Vector3(bounds.size.x, 1, bounds.size.y)
	_solid(Vector3(middle.x, -0.5, middle.y), ground_size)
	_mesh(Vector3(middle.x, -0.5, middle.y), ground_size, "34432f")
	for road in layout.roads:
		_strip(road, 0.01, "25272b")
	for path in layout.paths:
		_strip(path, 0.02, "6d6b68")
	# Boundary: visible low wall, collision well above head height.
	for side in [
			[Vector2(middle.x, bounds.position.y), Vector2(bounds.size.x, 0.4)],
			[Vector2(middle.x, bounds.end.y), Vector2(bounds.size.x, 0.4)],
			[Vector2(bounds.position.x, middle.y), Vector2(0.4, bounds.size.y)],
			[Vector2(bounds.end.x, middle.y), Vector2(0.4, bounds.size.y)]]:
		var at: Vector2 = side[0]
		var size: Vector2 = side[1]
		_solid(Vector3(at.x, 2, at.y), Vector3(size.x, 4, size.y))
		_mesh(Vector3(at.x, 0.5, at.y), Vector3(size.x, 1, size.y), "3b3d42")
	for id in layout.buildings:
		_building(id, layout.buildings[id])
	var world_environment := WorldEnvironment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world_environment.environment = environment
	add_child(world_environment)
	sun.rotation_degrees = Vector3(-50, -60, 0)
	add_child(sun)

func _strip(area: Rect2, lift: float, tint: String):
	var at := area.get_center()
	_mesh(Vector3(at.x, lift / 2, at.y), Vector3(area.size.x, lift, area.size.y), tint)

## Glows without a real light, so it costs almost nothing.
func _lamp(at: Vector3):
	_mesh(at, Vector3(0.12, 0.18, 0.5), "ffd58a")
	var material := _material("ffd58a")
	material.emission_enabled = true
	material.emission = Color("ffd58a")

func _building(id: String, building: Dictionary):
	var size: Vector3 = building.size
	var center: Vector3 = building.center
	var door: Vector3 = building.door
	var type: String = building.type
	_solid(center, size)
	_mesh(center, size, WALLS[type])
	var face := door.x - 0.03
	match type:
		"player_residence", "npc_residence":
			_mesh(center + Vector3(0, size.y / 2 + 0.75, 0),
				Vector3(size.x + 0.4, 1.5, size.z + 0.4), "3d2f33", self, true)
			for side in [-1, 1]:
				_mesh(Vector3(face, door.y + 1.6, door.z + side * 2.2), Vector3(0.06, 0.9, 1.2), "1c2b45")
		"commercial":
			_mesh(Vector3(face, door.y + 1.4, door.z - 2.8), Vector3(0.06, 1.8, 3.4), "223d52")
			_mesh(Vector3(face, door.y + 1.4, door.z + 2.8), Vector3(0.06, 1.8, 3.4), "223d52")
			_mesh(Vector3(door.x - 0.5, door.y + 2.6, door.z), Vector3(1, 0.15, size.z), "8a5a3c")
		"corporate_office":
			for floor_number in 3:
				for side in [-1, 1]:
					_mesh(Vector3(face, door.y + 1.7 + floor_number * 2.8, door.z + side * 3.4),
						Vector3(0.06, 1.3, 4.6), "1b3550")
			_mesh(center + Vector3(0, size.y / 2 + 0.2, 0),
				Vector3(size.x + 0.3, 0.4, size.z + 0.3), "2b313d")
	# The home door is warm so it can be found again.
	var home := type == "player_residence"
	var entry := _solid(Vector3(door.x - 0.06, door.y + 1.1, door.z), Vector3(0.12, 2.2, 1.2))
	entry.set_meta("property_id", id)
	doors[id] = entry
	_mesh(entry.position, Vector3(0.12, 2.2, 1.2), "c58a4a" if home else "2a2220")
	# Every door has the same lamp, so light says nothing about who is in.
	_lamp(Vector3(door.x - 0.1, door.y + 2.45, door.z))

func illuminate(seconds: float):
	var day := clampf(0.5 - cos(seconds * TAU / 86400), 0, 1)
	sun.light_energy = 0.5 + day * 0.65
	sun.light_color = Color("9fb4e8").lerp(Color("fff1d6"), day)
	environment.background_color = Color("1a2440").lerp(Color("8fa9bd"), day)
	environment.ambient_light_color = Color("aab6e0").lerp(Color("c9ccd1"), day)
	environment.ambient_light_energy = lerpf(1.3, 0.7, day)
