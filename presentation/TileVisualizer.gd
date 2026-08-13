extends Node3D

## Écoute GameManager.grid et matérialise chaque tuile en mesh 3D.
## Formes construites avec les primitives de Godot (pas de modèles Blender
## pour l'instant) : suffisant pour lire la carte, les vrais assets
## arriveront en Phase 3/4 sans toucher à cette logique d'affichage.
##
## Les maisons ont plusieurs paliers visuels (cabane -> maison -> villa)
## pilotés par City.house_population_changed, indépendamment des autres
## tuiles qui ne changent d'apparence qu'à la construction/démolition.

@export var tile_size: float = 2.0

var _road_material := StandardMaterial3D.new()
var _farm_material := StandardMaterial3D.new()
var _well_material := StandardMaterial3D.new()
var _water_material := StandardMaterial3D.new()
var _temple_stone_material := StandardMaterial3D.new()
var _temple_column_material := StandardMaterial3D.new()
var _temple_roof_material := StandardMaterial3D.new()
var _window_material := StandardMaterial3D.new()
var _bridge_material := StandardMaterial3D.new()
var _market_post_material := StandardMaterial3D.new()
var _market_awning_material := StandardMaterial3D.new()

var _house_wall_materials: Array[StandardMaterial3D] = []
var _house_roof_materials: Array[StandardMaterial3D] = []

var _tile_nodes: Dictionary = {} # Vector2i -> Node3D
var _house_tiers: Dictionary = {} # Vector2i -> int (dernier palier affiché)

func _ready() -> void:
	_road_material.albedo_color = Color(0.32, 0.31, 0.3)
	_road_material.roughness = 0.9

	# Rizière : vert vif, légèrement brillant (eau en surface), contraste
	# avec les collines dorées environnantes.
	_farm_material.albedo_color = Color(0.35, 0.55, 0.28)
	_farm_material.roughness = 0.5

	_well_material.albedo_color = Color(0.55, 0.55, 0.58)
	_well_material.roughness = 0.6

	var well_noise := FastNoiseLite.new()
	well_noise.seed = 55
	well_noise.frequency = 0.5
	var well_noise_texture := NoiseTexture2D.new()
	well_noise_texture.noise = well_noise
	well_noise_texture.width = 64
	well_noise_texture.height = 64
	well_noise_texture.seamless = true

	_water_material.albedo_color = Color(0.15, 0.45, 0.75)
	_water_material.albedo_texture = well_noise_texture
	_water_material.roughness = 0.1
	_water_material.metallic = 0.2

	_temple_stone_material.albedo_color = Color(0.85, 0.82, 0.75)
	_temple_stone_material.roughness = 0.8

	_temple_column_material.albedo_color = Color(0.95, 0.93, 0.88)
	_temple_column_material.roughness = 0.4

	_temple_roof_material.albedo_color = Color(0.6, 0.35, 0.25)
	_temple_roof_material.roughness = 0.6

	_window_material.albedo_color = Color(1.0, 0.9, 0.6)
	_window_material.emission_enabled = true
	_window_material.emission = Color(1.0, 0.85, 0.5)
	_window_material.emission_energy_multiplier = 0.0

	_bridge_material.albedo_color = Color(0.42, 0.3, 0.2)
	_bridge_material.roughness = 0.85

	_market_post_material.albedo_color = Color(0.42, 0.3, 0.2)
	_market_post_material.roughness = 0.85

	_market_awning_material.albedo_color = Color(0.75, 0.25, 0.18)
	_market_awning_material.roughness = 0.8

	# Palier 0 : cabane, bois brut + toit de chaume.
	_house_wall_materials.append(_make_material(Color(0.5, 0.35, 0.2), 0.85))
	_house_roof_materials.append(_make_material(Color(0.75, 0.62, 0.3), 0.95))

	# Palier 1 : maison en bois plus soignée, toit en bardeaux.
	_house_wall_materials.append(_make_material(Color(0.45, 0.32, 0.22), 0.75))
	_house_roof_materials.append(_make_material(Color(0.5, 0.3, 0.22), 0.8))

	# Palier 2 : villa en pierre, toit en tuiles.
	_house_wall_materials.append(_make_material(Color(0.72, 0.68, 0.6), 0.7))
	_house_roof_materials.append(_make_material(Color(0.55, 0.25, 0.2), 0.6))

	GameManager.grid.tile_changed.connect(_on_tile_changed)
	GameManager.city.house_population_changed.connect(_on_house_population_changed)

func _process(delta: float) -> void:
	var t := TimeManager.get_time_of_day()
	var sun_height := sin(t * TAU)
	var day_factor: float = clamp(sun_height, 0.0, 1.0)
	_window_material.emission_energy_multiplier = lerp(2.5, 0.0, day_factor)
	_water_material.uv1_offset += Vector3(0.04, 0.025, 0.0) * delta

func _make_material(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material

func _on_tile_changed(coord: Vector2i, tile_type: int) -> void:
	# Les maisons sont construites/mises à jour via _on_house_population_changed
	# (paliers) ; on ne s'en occupe ici que pour le nettoyage (démolition).
	if tile_type == Grid.TileType.HOUSE:
		return

	_clear_tile_visual(coord)
	_house_tiers.erase(coord)

	if tile_type == Grid.TileType.EMPTY:
		return

	var world_pos := Grid.grid_to_world(coord)
	var visual := _build_visual(tile_type)
	visual.position = Vector3(world_pos.x, _visual_height(coord, tile_type), world_pos.z)
	add_child(visual)
	_tile_nodes[coord] = visual

## Hauteur d'affichage d'une tuile : suit le relief, sauf le pont qui reste
## fixe juste au-dessus de l'eau (le lit de la rivière est plus bas).
func _visual_height(coord: Vector2i, tile_type: int) -> float:
	if tile_type == Grid.TileType.BRIDGE:
		return TerrainManager.WATER_LEVEL + 0.3
	return TerrainManager.get_height(coord)

func _on_house_population_changed(coord: Vector2i, population: int) -> void:
	if GameManager.grid.get_tile(coord) != Grid.TileType.HOUSE:
		return

	var tier := _house_tier(population)
	if _house_tiers.get(coord, -1) == tier:
		return
	_house_tiers[coord] = tier

	_clear_tile_visual(coord)
	var world_pos := Grid.grid_to_world(coord)
	var visual := _make_house(tier)
	visual.position = Vector3(world_pos.x, TerrainManager.get_height(coord), world_pos.z)
	add_child(visual)
	_tile_nodes[coord] = visual

func _house_tier(population: int) -> int:
	if population >= 6:
		return 2
	elif population >= 3:
		return 1
	return 0

func _clear_tile_visual(coord: Vector2i) -> void:
	if _tile_nodes.has(coord):
		_tile_nodes[coord].queue_free()
		_tile_nodes.erase(coord)

func _build_visual(tile_type: int) -> Node3D:
	match tile_type:
		Grid.TileType.ROAD:
			return _make_box(Vector3(tile_size * 0.98, 0.15, tile_size * 0.98), 0.075, _road_material)
		Grid.TileType.FARM:
			return _make_box(Vector3(tile_size * 0.85, 0.9, tile_size * 0.85), 0.45, _farm_material)
		Grid.TileType.WELL:
			return _make_well()
		Grid.TileType.TEMPLE:
			return _make_temple()
		Grid.TileType.BRIDGE:
			return _make_bridge()
		Grid.TileType.MARKET:
			return _make_market()
		_:
			return _make_house(0)

func _make_box(size: Vector3, height_offset: float, material: StandardMaterial3D) -> Node3D:
	var mesh_instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh_instance.mesh = box
	mesh_instance.material_override = material
	mesh_instance.position = Vector3(0, height_offset, 0)
	return mesh_instance

func _make_house(tier: int) -> Node3D:
	var root := Node3D.new()

	var wall_height := 1.2 + tier * 0.4
	var body_ratio := 0.7 + tier * 0.075
	var roof_ratio := 0.8 + tier * 0.075

	var body := MeshInstance3D.new()
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(tile_size * body_ratio, wall_height, tile_size * body_ratio)
	body.mesh = body_mesh
	body.material_override = _house_wall_materials[tier]
	body.position = Vector3(0, wall_height * 0.5, 0)
	root.add_child(body)

	var roof_height := 0.7 + tier * 0.15
	var roof := MeshInstance3D.new()
	var roof_mesh := PrismMesh.new()
	roof_mesh.size = Vector3(tile_size * roof_ratio, roof_height, tile_size * roof_ratio)
	roof.mesh = roof_mesh
	roof.material_override = _house_roof_materials[tier]
	roof.position = Vector3(0, wall_height + roof_height * 0.5, 0)
	root.add_child(roof)

	var window := MeshInstance3D.new()
	var window_mesh := BoxMesh.new()
	window_mesh.size = Vector3(0.25, 0.25, 0.05)
	window.mesh = window_mesh
	window.material_override = _window_material
	window.position = Vector3(0, wall_height * 0.55, tile_size * body_ratio * 0.5 + 0.03)
	root.add_child(window)

	return root

func _make_temple() -> Node3D:
	var root := Node3D.new()

	var platform := MeshInstance3D.new()
	var platform_mesh := BoxMesh.new()
	platform_mesh.size = Vector3(tile_size * 0.9, 0.3, tile_size * 0.9)
	platform.mesh = platform_mesh
	platform.material_override = _temple_stone_material
	platform.position = Vector3(0, 0.15, 0)
	root.add_child(platform)

	var column_height := 1.2
	var column_offset := tile_size * 0.32
	var column_positions := [
		Vector2(-column_offset, -column_offset),
		Vector2(column_offset, -column_offset),
		Vector2(-column_offset, column_offset),
		Vector2(column_offset, column_offset),
	]
	for column_pos in column_positions:
		var column := MeshInstance3D.new()
		var column_mesh := CylinderMesh.new()
		column_mesh.top_radius = 0.1
		column_mesh.bottom_radius = 0.1
		column_mesh.height = column_height
		column.mesh = column_mesh
		column.material_override = _temple_column_material
		column.position = Vector3(column_pos.x, 0.3 + column_height * 0.5, column_pos.y)
		root.add_child(column)

	var roof := MeshInstance3D.new()
	var roof_mesh := PrismMesh.new()
	roof_mesh.size = Vector3(tile_size * 0.95, 0.5, tile_size * 0.95)
	roof.mesh = roof_mesh
	roof.material_override = _temple_roof_material
	roof.position = Vector3(0, 0.3 + column_height + 0.25, 0)
	root.add_child(roof)

	return root

func _make_bridge() -> Node3D:
	var root := Node3D.new()

	var deck := MeshInstance3D.new()
	var deck_mesh := BoxMesh.new()
	deck_mesh.size = Vector3(tile_size * 1.02, 0.2, tile_size * 1.02)
	deck.mesh = deck_mesh
	deck.material_override = _bridge_material
	root.add_child(deck)

	var post_offset := tile_size * 0.45
	var post_positions := [
		Vector2(-post_offset, -post_offset), Vector2(post_offset, -post_offset),
		Vector2(-post_offset, post_offset), Vector2(post_offset, post_offset),
	]
	for post_pos in post_positions:
		var post := MeshInstance3D.new()
		var post_mesh := BoxMesh.new()
		post_mesh.size = Vector3(0.12, 0.5, 0.12)
		post.mesh = post_mesh
		post.material_override = _bridge_material
		post.position = Vector3(post_pos.x, 0.35, post_pos.y)
		root.add_child(post)

	return root

func _make_market() -> Node3D:
	var root := Node3D.new()

	var platform := MeshInstance3D.new()
	var platform_mesh := BoxMesh.new()
	platform_mesh.size = Vector3(tile_size * 0.9, 0.15, tile_size * 0.9)
	platform.mesh = platform_mesh
	platform.material_override = _market_post_material
	platform.position = Vector3(0, 0.075, 0)
	root.add_child(platform)

	var post_offset := tile_size * 0.4
	var post_height := 1.1
	var post_positions := [
		Vector2(-post_offset, -post_offset), Vector2(post_offset, -post_offset),
		Vector2(-post_offset, post_offset), Vector2(post_offset, post_offset),
	]
	for post_pos in post_positions:
		var post := MeshInstance3D.new()
		var post_mesh := BoxMesh.new()
		post_mesh.size = Vector3(0.1, post_height, 0.1)
		post.mesh = post_mesh
		post.material_override = _market_post_material
		post.position = Vector3(post_pos.x, 0.15 + post_height * 0.5, post_pos.y)
		root.add_child(post)

	var awning := MeshInstance3D.new()
	var awning_mesh := PrismMesh.new()
	awning_mesh.size = Vector3(tile_size * 0.95, 0.5, tile_size * 0.95)
	awning.mesh = awning_mesh
	awning.material_override = _market_awning_material
	awning.position = Vector3(0, 0.15 + post_height + 0.25, 0)
	root.add_child(awning)

	var crate := MeshInstance3D.new()
	var crate_mesh := BoxMesh.new()
	crate_mesh.size = Vector3(0.3, 0.3, 0.3)
	crate.mesh = crate_mesh
	crate.material_override = _bridge_material
	crate.position = Vector3(post_offset * 0.6, 0.15 + 0.15, post_offset * 0.6)
	root.add_child(crate)

	return root

func _make_well() -> Node3D:
	var root := Node3D.new()

	var base := MeshInstance3D.new()
	var base_mesh := CylinderMesh.new()
	base_mesh.top_radius = tile_size * 0.32
	base_mesh.bottom_radius = tile_size * 0.34
	base_mesh.height = 0.8
	base.mesh = base_mesh
	base.material_override = _well_material
	base.position = Vector3(0, 0.4, 0)
	root.add_child(base)

	var water := MeshInstance3D.new()
	var water_mesh := CylinderMesh.new()
	water_mesh.top_radius = tile_size * 0.26
	water_mesh.bottom_radius = tile_size * 0.26
	water_mesh.height = 0.05
	water.mesh = water_mesh
	water.material_override = _water_material
	water.position = Vector3(0, 0.65, 0)
	root.add_child(water)

	return root
