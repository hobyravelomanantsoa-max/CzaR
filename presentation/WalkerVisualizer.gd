extends Node3D

## Affiche un petit cube pour chaque CartWalker et le fait suivre sa position
## de simulation, jusqu'à sa livraison.

var _material := StandardMaterial3D.new()

func _ready() -> void:
	_material.albedo_color = Color(0.85, 0.2, 0.2)
	GameManager.city.cart_spawned.connect(_on_cart_spawned)

func _on_cart_spawned(cart: CartWalker) -> void:
	var mesh_instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.6, 0.6, 0.6)
	mesh_instance.mesh = box
	mesh_instance.material_override = _material
	mesh_instance.position = cart.world_position() + Vector3(0, 0.4, 0)
	add_child(mesh_instance)

	cart.position_changed.connect(func(world_pos: Vector3) -> void:
		mesh_instance.position = world_pos + Vector3(0, 0.4, 0)
	)
	cart.delivered.connect(func(_house_coord: Vector2i, _cargo: int) -> void:
		mesh_instance.queue_free()
	)
