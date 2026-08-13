class_name BuildCursor
extends Node3D

## Traduit un clic souris en action de construction sur la grille.
## Vise le relief par ray-marching contre TerrainManager (fonction de
## hauteur analytique) plutôt qu'une vraie collision physique : évite les
## soucis d'alignement entre un HeightMapShape3D et le maillage visuel.

enum BuildMode { NONE, ROAD, HOUSE, FARM, WELL, TEMPLE, BRIDGE, MARKET, BULLDOZE }

@export var camera_path: NodePath

@onready var camera: Camera3D = get_node(camera_path)

var build_mode: BuildMode = BuildMode.NONE

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_try_build_at_mouse(event.position)

const MAX_RAY_DISTANCE := 200.0
const RAY_STEP := 1.0
const REFINE_STEPS := 8

func _try_build_at_mouse(mouse_pos: Vector2) -> void:
	if build_mode == BuildMode.NONE:
		return

	var hit: Variant = _raycast_terrain(mouse_pos)
	if hit == null:
		return

	var coord := Grid.world_to_grid(hit)

	match build_mode:
		BuildMode.ROAD:
			GameManager.city.try_build(coord, Grid.TileType.ROAD)
		BuildMode.HOUSE:
			GameManager.city.try_build(coord, Grid.TileType.HOUSE)
		BuildMode.FARM:
			GameManager.city.try_build(coord, Grid.TileType.FARM)
		BuildMode.WELL:
			GameManager.city.try_build(coord, Grid.TileType.WELL)
		BuildMode.TEMPLE:
			GameManager.city.try_build(coord, Grid.TileType.TEMPLE)
		BuildMode.BRIDGE:
			GameManager.city.try_build(coord, Grid.TileType.BRIDGE)
		BuildMode.MARKET:
			GameManager.city.try_build(coord, Grid.TileType.MARKET)
		BuildMode.BULLDOZE:
			GameManager.city.try_bulldoze(coord)

func set_build_mode(mode: BuildMode) -> void:
	build_mode = mode

## Avance le long du rayon caméra->souris par petits pas jusqu'à croiser le
## relief (comparé à TerrainManager.get_height_world), puis affine par
## dichotomie. Renvoie null si le rayon ne touche rien avant MAX_RAY_DISTANCE.
func _raycast_terrain(mouse_pos: Vector2) -> Variant:
	var from := camera.project_ray_origin(mouse_pos)
	var dir := camera.project_ray_normal(mouse_pos)

	var t := 0.0
	var prev_t := 0.0
	while t < MAX_RAY_DISTANCE:
		var pos := from + dir * t
		var ground_y := TerrainManager.get_height_world(pos.x, pos.z)
		if pos.y <= ground_y:
			var lo := prev_t
			var hi := t
			for i in REFINE_STEPS:
				var mid := (lo + hi) * 0.5
				var mid_pos := from + dir * mid
				if mid_pos.y <= TerrainManager.get_height_world(mid_pos.x, mid_pos.z):
					hi = mid
				else:
					lo = mid
			return from + dir * hi
		prev_t = t
		t += RAY_STEP

	return null
