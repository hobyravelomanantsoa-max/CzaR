extends Node3D

## Arbres décoratifs dispersés sur les tuiles vides au lancement de la carte.
## Purement cosmétique (aucune incidence sur la simulation) ; rendu via deux
## MultiMeshInstance3D (troncs, feuillages) pour rester performant même avec
## une centaine d'arbres.

const TREE_CHANCE := 0.05 # végétation clairsemée façon hauts plateaux

var _trunks := MultiMeshInstance3D.new()
var _foliage := MultiMeshInstance3D.new()
var _tree_coords: Dictionary = {} # Vector2i -> {jitter: Vector3, tint: float, scale: float}

func _ready() -> void:
	_setup_multimesh()
	_scatter_initial_trees()
	_rebuild_multimesh()
	GameManager.grid.tile_changed.connect(_on_tile_changed)

func _setup_multimesh() -> void:
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.08
	trunk_mesh.bottom_radius = 0.1
	trunk_mesh.height = 0.6

	var trunk_material := StandardMaterial3D.new()
	trunk_material.albedo_color = Color(0.42, 0.26, 0.16)
	trunk_material.roughness = 0.9
	trunk_material.vertex_color_use_as_albedo = true

	var trunk_multimesh := MultiMesh.new()
	trunk_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	trunk_multimesh.use_colors = true
	trunk_multimesh.mesh = trunk_mesh
	_trunks.multimesh = trunk_multimesh
	_trunks.material_override = trunk_material
	add_child(_trunks)

	var foliage_mesh := SphereMesh.new()
	foliage_mesh.radius = 0.5
	foliage_mesh.height = 1.0

	var foliage_material := StandardMaterial3D.new()
	foliage_material.albedo_color = Color(0.48, 0.5, 0.24)
	foliage_material.roughness = 0.9
	foliage_material.vertex_color_use_as_albedo = true

	var foliage_multimesh := MultiMesh.new()
	foliage_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	foliage_multimesh.use_colors = true
	foliage_multimesh.mesh = foliage_mesh
	_foliage.multimesh = foliage_multimesh
	_foliage.material_override = foliage_material
	add_child(_foliage)

func _scatter_initial_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42

	var grid := GameManager.grid
	for x in grid.size.x:
		for y in grid.size.y:
			var coord := Vector2i(x, y)
			var buildable := grid.get_tile(coord) == Grid.TileType.EMPTY and not TerrainManager.is_river(coord)
			if buildable and rng.randf() < TREE_CHANCE:
				var jitter := Vector3(rng.randf_range(-0.5, 0.5), 0.0, rng.randf_range(-0.5, 0.5))
				var tint: float = rng.randf_range(0.8, 1.2)
				var tree_scale: float = rng.randf_range(0.8, 1.3)
				_tree_coords[coord] = {"jitter": jitter, "tint": tint, "scale": tree_scale}

func _on_tile_changed(coord: Vector2i, tile_type: int) -> void:
	if not _tree_coords.has(coord):
		return
	if tile_type != Grid.TileType.EMPTY:
		_tree_coords.erase(coord)
		_rebuild_multimesh()

func _rebuild_multimesh() -> void:
	var count := _tree_coords.size()
	_trunks.multimesh.instance_count = count
	_foliage.multimesh.instance_count = count

	var i := 0
	for coord in _tree_coords.keys():
		var world_pos := Grid.grid_to_world(coord)
		world_pos.y = TerrainManager.get_height(coord)

		var data: Dictionary = _tree_coords[coord]
		var jitter: Vector3 = data["jitter"]
		var tint: float = data["tint"]
		var tree_scale: float = data["scale"]
		var base := world_pos + jitter
		var scale_basis := Basis().scaled(Vector3.ONE * tree_scale)
		var color := Color(tint, tint, tint)

		_trunks.multimesh.set_instance_transform(i, Transform3D(scale_basis, base + Vector3(0, 0.3 * tree_scale, 0)))
		_trunks.multimesh.set_instance_color(i, color)
		_foliage.multimesh.set_instance_transform(i, Transform3D(scale_basis, base + Vector3(0, 0.9 * tree_scale, 0)))
		_foliage.multimesh.set_instance_color(i, color)
		i += 1
