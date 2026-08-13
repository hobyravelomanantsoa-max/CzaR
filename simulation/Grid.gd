class_name Grid
extends RefCounted

## Grille logique de la cité. Aucune référence à du rendu ici :
## la présentation (TileVisualizer) écoute tile_changed et affiche.

signal tile_changed(coord: Vector2i, tile_type: int)

enum TileType { EMPTY, ROAD, HOUSE, FARM, WELL, TEMPLE, BRIDGE, MARKET }

const TILE_SIZE := 2.0

var size: Vector2i
var _tiles: Dictionary = {} # Vector2i -> TileType

func _init(grid_size: Vector2i) -> void:
	size = grid_size
	for x in size.x:
		for y in size.y:
			_tiles[Vector2i(x, y)] = TileType.EMPTY

func is_in_bounds(coord: Vector2i) -> bool:
	return coord.x >= 0 and coord.y >= 0 and coord.x < size.x and coord.y < size.y

func get_tile(coord: Vector2i) -> int:
	return _tiles.get(coord, TileType.EMPTY)

func can_build(coord: Vector2i) -> bool:
	return is_in_bounds(coord) and get_tile(coord) == TileType.EMPTY

func build(coord: Vector2i, tile_type: int) -> bool:
	if not is_in_bounds(coord):
		return false
	if tile_type != TileType.EMPTY and not can_build(coord):
		return false
	_tiles[coord] = tile_type
	tile_changed.emit(coord, tile_type)
	return true

func bulldoze(coord: Vector2i) -> void:
	build(coord, TileType.EMPTY)

## Remet toutes les tuiles à vide (utilisé avant de charger une sauvegarde).
func clear() -> void:
	for coord in _tiles.keys():
		if _tiles[coord] != TileType.EMPTY:
			build(coord, TileType.EMPTY)

static func world_to_grid(world_pos: Vector3) -> Vector2i:
	return Vector2i(floori(world_pos.x / TILE_SIZE), floori(world_pos.z / TILE_SIZE))

static func grid_to_world(coord: Vector2i) -> Vector3:
	return Vector3(coord.x * TILE_SIZE + TILE_SIZE * 0.5, 0.0, coord.y * TILE_SIZE + TILE_SIZE * 0.5)
