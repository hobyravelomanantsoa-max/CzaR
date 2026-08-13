class_name RoadNetwork
extends RefCounted

## Pathfinding sur le réseau de routes de la grille (A* orthogonal).
## Se met à jour automatiquement à chaque changement de tuile.

var _astar := AStarGrid2D.new()
var _grid: Grid

func _init(grid: Grid) -> void:
	_grid = grid
	_astar.region = Rect2i(Vector2i.ZERO, grid.size)
	_astar.cell_size = Vector2.ONE
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	_astar.update()
	_refresh_all()
	grid.tile_changed.connect(_on_tile_changed)

func _refresh_all() -> void:
	for x in _grid.size.x:
		for y in _grid.size.y:
			var coord := Vector2i(x, y)
			_astar.set_point_solid(coord, not _is_passable(coord))

func _on_tile_changed(coord: Vector2i, _tile_type: int) -> void:
	_astar.set_point_solid(coord, not _is_passable(coord))

func _is_passable(coord: Vector2i) -> bool:
	var tile_type := _grid.get_tile(coord)
	return tile_type == Grid.TileType.ROAD or tile_type == Grid.TileType.BRIDGE

## Chemin entre deux tuiles de route (liste de coordonnées de grille), vide si aucun chemin.
func find_path(from_coord: Vector2i, to_coord: Vector2i) -> Array[Vector2i]:
	if _astar.is_point_solid(from_coord) or _astar.is_point_solid(to_coord):
		return []
	return _astar.get_id_path(from_coord, to_coord)

## Tuile de route (ou pont) adjacente à un bâtiment (son "accès"), ou null si non desservi.
func find_adjacent_road(coord: Vector2i) -> Variant:
	var neighbors := [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]
	for offset in neighbors:
		var neighbor_coord: Vector2i = coord + offset
		if _grid.is_in_bounds(neighbor_coord) and _is_passable(neighbor_coord):
			return neighbor_coord
	return null
