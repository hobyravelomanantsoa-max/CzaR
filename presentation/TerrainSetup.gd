extends Terrain3D

## Génère la carte de hauteur (via TerrainManager.compute_height, mêmes
## collines + rivière qu'avant) et l'importe dans Terrain3D au lancement.
## Remplace le maillage fait main (Terrain.gd, conservé mais plus utilisé,
## au cas où). Le plan d'eau de la rivière reste géré ici, à l'identique.

var _water_material: StandardMaterial3D

func _ready() -> void:
	_import_heightmap()
	TerrainManager.bind_terrain(self)
	_build_water_plane()

func _process(delta: float) -> void:
	_water_material.uv1_offset += Vector3(0.03, 0.02, 0.0) * delta

func _import_heightmap() -> void:
	var world_size := Vector2(GameManager.GRID_SIZE) * Grid.TILE_SIZE
	var resolution := int(max(world_size.x, world_size.y)) + 1

	var height_image := Image.create(resolution, resolution, false, Image.FORMAT_RF)
	var color_image := Image.create(resolution, resolution, false, Image.FORMAT_RGBA8)

	# Hautes Terres malgaches : herbe dorée sur le plat, latérite rouge qui
	# affleure sur les pentes.
	var grass_color := Color(0.62, 0.52, 0.24)
	var soil_color := Color(0.56, 0.28, 0.16)
	var step := 1.0 # un pixel par mètre, résolution = taille du monde + 1

	for py in resolution:
		for px in resolution:
			var x := float(px) * step
			var z := float(py) * step
			var h := TerrainManager.compute_height(x, z)
			height_image.set_pixel(px, py, Color(h, 0.0, 0.0))

			var h_right := TerrainManager.compute_height(x + step, z)
			var h_up := TerrainManager.compute_height(x, z + step)
			var slope: float = clamp((abs(h_right - h) + abs(h_up - h)) * 0.6, 0.0, 1.0)
			color_image.set_pixel(px, py, grass_color.lerp(soil_color, slope))

	var images: Array[Image] = []
	images.resize(Terrain3DRegion.TYPE_MAX)
	images[Terrain3DRegion.TYPE_HEIGHT] = height_image
	images[Terrain3DRegion.TYPE_COLOR] = color_image

	data.import_images(images, Vector3.ZERO, 0.0, 1.0)

	if material:
		material.show_checkered = false
		material.show_colormap = true

func _build_water_plane() -> void:
	var mesh_instance := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	var world_size := Vector2(GameManager.GRID_SIZE.x, GameManager.GRID_SIZE.y) * Grid.TILE_SIZE
	plane.size = world_size
	mesh_instance.mesh = plane

	var noise := FastNoiseLite.new()
	noise.seed = 99
	noise.frequency = 0.3

	var noise_texture := NoiseTexture2D.new()
	noise_texture.noise = noise
	noise_texture.width = 128
	noise_texture.height = 128
	noise_texture.seamless = true

	_water_material = StandardMaterial3D.new()
	_water_material.albedo_color = Color(0.15, 0.4, 0.65, 0.85)
	_water_material.albedo_texture = noise_texture
	_water_material.uv1_scale = Vector3(world_size.x / 4.0, world_size.y / 4.0, 1.0)
	_water_material.roughness = 0.05
	_water_material.metallic = 0.3
	_water_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh_instance.material_override = _water_material

	mesh_instance.position = Vector3(world_size.x * 0.5, TerrainManager.WATER_LEVEL, world_size.y * 0.5)
	add_child(mesh_instance)
