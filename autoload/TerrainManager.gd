extends Node

## Autoload. Formule mathématique du relief (collines + rivière qui serpente,
## façon Tibre) : sert une fois à générer la carte de hauteur importée dans le
## vrai nœud Terrain3D (voir presentation/Terrain.gd), puis toutes les
## requêtes de hauteur interrogent ensuite CE terrain réel via bind_terrain(),
## pour rester parfaitement cohérentes avec ce qui est affiché/collisionné.
## Tant que le terrain n'est pas encore lié, on retombe sur la formule.

const HILL_AMPLITUDE := 1.0
const HILL_BIAS := 1.2 # les collines restent toujours au-dessus de WATER_LEVEL
const RIVER_BED_HEIGHT := -3.0
const RIVER_WIDTH := 4.5
const WATER_LEVEL := -1.0

## Tracé de la rivière en fractions de la carte (0..1 sur chaque axe), un S qui
## la traverse. Converti en coordonnées monde dans _ready() pour s'adapter
## automatiquement à la taille réelle de la carte.
const RIVER_POINTS_NORMALIZED: PackedVector2Array = [
	Vector2(0.125, 0.0), Vector2(0.28, 0.22), Vector2(0.22, 0.44),
	Vector2(0.41, 0.625), Vector2(0.34, 0.84), Vector2(0.53, 1.0)
]

var _noise := FastNoiseLite.new()
var _river_points := PackedVector2Array()
var _terrain: Terrain3D

func _ready() -> void:
	var world_size := Vector2(GameManager.GRID_SIZE) * Grid.TILE_SIZE
	for p in RIVER_POINTS_NORMALIZED:
		_river_points.append(Vector2(p.x * world_size.x, p.y * world_size.y))

	_noise.seed = 7
	_noise.frequency = 0.04

## Appelé par le nœud Terrain3D une fois son relief importé et prêt.
func bind_terrain(terrain: Terrain3D) -> void:
	_terrain = terrain

## Formule analytique (bruit + rivière) : utilisée pour générer la carte de
## hauteur importée dans Terrain3D, et comme repli avant que celui-ci soit lié.
func compute_height(x: float, z: float) -> float:
	var hill: float = _noise.get_noise_2d(x, z) * HILL_AMPLITUDE + HILL_BIAS
	var dist := _distance_to_river(x, z)
	var river_influence: float = clamp(1.0 - dist / RIVER_WIDTH, 0.0, 1.0)
	return lerp(hill, RIVER_BED_HEIGHT, river_influence)

func _distance_to_river(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var min_dist := INF
	for i in _river_points.size() - 1:
		var dist: float = _distance_to_segment(p, _river_points[i], _river_points[i + 1])
		min_dist = min(min_dist, dist)
	return min_dist

func _distance_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var length_sq := ab.length_squared()
	if length_sq == 0.0:
		return p.distance_to(a)
	var t: float = clamp((p - a).dot(ab) / length_sq, 0.0, 1.0)
	return p.distance_to(a + ab * t)

## Hauteur réelle interrogée sur Terrain3D (une fois lié) ; repli sur la
## formule analytique sinon (ou si le terrain ne couvre pas cette position).
func get_height_world(x: float, z: float) -> float:
	if _terrain and _terrain.data:
		var h: float = _terrain.data.get_height(Vector3(x, 0.0, z))
		if not is_nan(h):
			return h
	return compute_height(x, z)

## Hauteur au centre d'une tuile de grille.
func get_height(coord: Vector2i) -> float:
	var world := Grid.grid_to_world(coord)
	return get_height_world(world.x, world.z)

## Vrai si le centre de cette tuile est sous le niveau de l'eau (rivière).
func is_river(coord: Vector2i) -> bool:
	return get_height(coord) < WATER_LEVEL
