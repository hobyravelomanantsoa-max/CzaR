extends Node3D

## Construit le maillage du relief (à partir de TerrainManager) et le plan
## d'eau de la rivière. Remplace l'ancien sol plat (GroundVisual.gd).

var _water_material: StandardMaterial3D

func _ready() -> void:
	_build_ground_mesh()
	_build_water_plane()

func _process(delta: float) -> void:
	_water_material.uv1_offset += Vector3(0.03, 0.02, 0.0) * delta

func _build_ground_mesh() -> void:
	var vcount := TerrainManager.vertex_count
	var tile_size := Grid.TILE_SIZE
	var vertex_total := vcount.x * vcount.y

	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	vertices.resize(vertex_total)
	normals.resize(vertex_total)
	uvs.resize(vertex_total)
	colors.resize(vertex_total)

	# Hautes Terres malgaches : herbe dorée sur le plat, latérite rouge qui
	# affleure sur les pentes.
	var grass_color := Color(0.62, 0.52, 0.24)
	var soil_color := Color(0.56, 0.28, 0.16)

	for j in vcount.y:
		for i in vcount.x:
			var x := i * tile_size
			var z := j * tile_size
			var y := TerrainManager.get_vertex_height(i, j)
			var idx := j * vcount.x + i
			var normal := TerrainManager.get_vertex_normal(i, j)

			vertices[idx] = Vector3(x, y, z)
			normals[idx] = normal
			uvs[idx] = Vector2(x, z) / 8.0

			var slope: float = clamp((1.0 - normal.y) * 2.2, 0.0, 1.0)
			colors[idx] = grass_color.lerp(soil_color, slope)

	var indices := PackedInt32Array()
	for j in vcount.y - 1:
		for i in vcount.x - 1:
			var a := j * vcount.x + i
			var b := a + 1
			var c := a + vcount.x
			var d := c + 1
			indices.append(a)
			indices.append(c)
			indices.append(b)
			indices.append(b)
			indices.append(c)
			indices.append(d)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = mesh

	var noise := FastNoiseLite.new()
	noise.seed = 1337
	noise.frequency = 0.15

	var noise_texture := NoiseTexture2D.new()
	noise_texture.noise = noise
	noise_texture.width = 256
	noise_texture.height = 256
	noise_texture.seamless = true

	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.9, 0.88, 0.8)
	material.albedo_texture = noise_texture
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.95
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh_instance.material_override = material

	add_child(mesh_instance)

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
