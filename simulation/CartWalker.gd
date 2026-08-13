class_name CartWalker
extends Node

## Agent qui transporte du grain le long des routes (ferme -> marché, ou
## marché -> maison). Extend Node (pas RefCounted) uniquement pour bénéficier
## de _process ; il n'a aucune représentation visuelle propre, c'est
## WalkerVisualizer qui l'affiche.

signal position_changed(world_pos: Vector3)
signal delivered(target_coord: Vector2i, cargo: int)

const SPEED := 3.0 # tuiles par seconde

var path: Array[Vector2i] = []
var target_coord: Vector2i
var cargo: int

var _path_index: int = 0
var _world_pos: Vector3

func setup(build_path: Array[Vector2i], destination: Vector2i, grain_amount: int) -> void:
	path = build_path
	target_coord = destination
	cargo = grain_amount
	_world_pos = _world_with_height(path[0]) if not path.is_empty() else Vector3.ZERO

func world_position() -> Vector3:
	return _world_pos

func _world_with_height(coord: Vector2i) -> Vector3:
	var world := Grid.grid_to_world(coord)
	if GameManager.grid.get_tile(coord) == Grid.TileType.BRIDGE:
		world.y = TerrainManager.WATER_LEVEL + 0.3
	else:
		world.y = TerrainManager.get_height(coord)
	return world

func _process(delta: float) -> void:
	if path.is_empty() or _path_index >= path.size() - 1:
		delivered.emit(target_coord, cargo)
		queue_free()
		return

	var target := _world_with_height(path[_path_index + 1])
	var to_target := target - _world_pos
	var distance := to_target.length()
	var step := SPEED * delta

	if step >= distance:
		_world_pos = target
		_path_index += 1
	else:
		_world_pos += to_target.normalized() * step

	position_changed.emit(_world_pos)
