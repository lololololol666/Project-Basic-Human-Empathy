extends RefCounted
## Physical positions for registry properties. Pure data, no nodes.
## Derived from each property's plot and address, so it is never saved.
##
## plot [x, y]: x is the street (the generator gives each x one street name),
## y is the position along that street (house numbers rise with y).
## The 16 streets are arranged as a 4 x 4 grid of street blocks.

const STREETS_PER_ROW := 4
const STREET_ROWS := 4
const BLOCK_WIDTH := 18.0
const ROAD_WIDTH := 4.0
const PATH_WIDTH := 1.5
const LOT_DEPTH := 14.0
const CROSS_ROAD := 6.0
const SETBACK := 1.5
const MARGIN := 3.0
const SIZES := {
	"player_residence": Vector3(8, 3.2, 6.4),
	"npc_residence": Vector3(7, 3, 8),
	"commercial": Vector3(8, 3.6, 10),
	"corporate_office": Vector3(10, 9, 12)}

## Flat for now. Terrain elevation belongs here.
static func height(_x: float, _z: float) -> float:
	return 0.0

static func build(registry: Dictionary) -> Dictionary:
	var rows := 1
	for property in registry.properties.values():
		rows = maxi(rows, property.plot[1] + 1)
	var length := CROSS_ROAD + rows * LOT_DEPTH
	var width := STREETS_PER_ROW * BLOCK_WIDTH
	var depth := STREET_ROWS * length + CROSS_ROAD
	var roads: Array[Rect2] = []
	var paths: Array[Rect2] = []
	for row in STREET_ROWS + 1:
		roads.append(Rect2(0, row * length, width, CROSS_ROAD))
	for street in STREETS_PER_ROW * STREET_ROWS:
		var origin := _origin(street, length)
		roads.append(Rect2(origin.x, origin.y + CROSS_ROAD, ROAD_WIDTH, rows * LOT_DEPTH))
		paths.append(Rect2(origin.x + ROAD_WIDTH, origin.y + CROSS_ROAD, PATH_WIDTH, rows * LOT_DEPTH))
	var buildings := {}
	var home := ""
	var ids: Array = registry.properties.keys()
	ids.sort()
	for id in ids:
		var property: Dictionary = registry.properties[id]
		var size: Vector3 = SIZES[property.type]
		var origin := _origin(property.plot[0], length)
		var front := origin.x + ROAD_WIDTH + PATH_WIDTH
		var lot := Rect2(front, origin.y + CROSS_ROAD + property.plot[1] * LOT_DEPTH,
			BLOCK_WIDTH - ROAD_WIDTH - PATH_WIDTH, LOT_DEPTH)
		var x := front + SETBACK + size.x / 2
		var z := lot.position.y + LOT_DEPTH / 2
		var ground := height(x, z)
		# Every door faces west, toward the street named in the address.
		var door := Vector3(x - size.x / 2, ground, z)
		buildings[id] = {"type": property.type, "address": property.address, "size": size,
			"center": Vector3(x, ground + size.y / 2, z), "lot": lot,
			"footprint": Rect2(x - size.x / 2, z - size.z / 2, size.x, size.z),
			"door": door, "spawn": door + Vector3(-1.2, 0, 0)}
		if property.type == "player_residence":
			home = id
	return {"buildings": buildings, "roads": roads, "paths": paths, "home": home,
		"bounds": Rect2(-MARGIN, -MARGIN, width + MARGIN * 2, depth + MARGIN * 2)}

static func _origin(street: int, length: float) -> Vector2:
	return Vector2((street % STREETS_PER_ROW) * BLOCK_WIDTH, (street / STREETS_PER_ROW) * length)

## True if a standing player fits here: inside the boundary and clear of buildings.
static func walkable(layout: Dictionary, at: Vector3, radius := 0.27) -> bool:
	if absf(at.y - height(at.x, at.z)) > 0.5:
		return false
	if not layout.bounds.grow(-radius).has_point(Vector2(at.x, at.z)):
		return false
	return layout.buildings.values().all(
		func(b): return not b.footprint.grow(radius).has_point(Vector2(at.x, at.z)))
