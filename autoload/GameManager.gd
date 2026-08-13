extends Node

## Autoload. Point d'entrée unique vers l'état de simulation (côté "hôte" en multijoueur plus tard).

const GRID_SIZE := Vector2i(64, 64)

var grid: Grid
var roads: RoadNetwork
var city: City

var _walkers_container: Node

func clear_walkers() -> void:
	for child in _walkers_container.get_children():
		child.queue_free()

func _ready() -> void:
	grid = Grid.new(GRID_SIZE)
	roads = RoadNetwork.new(grid)
	city = City.new(grid, roads)
	city.cart_spawned.connect(_on_cart_spawned)

	_walkers_container = Node.new()
	_walkers_container.name = "Walkers"
	add_child(_walkers_container)

	TimeManager.day_tick.connect(_on_day_tick)

func _on_day_tick() -> void:
	city.process_day()

func _on_cart_spawned(cart: CartWalker) -> void:
	_walkers_container.add_child(cart)
