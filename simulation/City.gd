class_name City
extends RefCounted

## État économique de la cité : production de grain, population par maison,
## déclenchement des chariots de livraison. Toujours pas de rendu ici.

signal house_population_changed(coord: Vector2i, population: int)
signal house_food_changed(coord: Vector2i, food: int)
signal cart_spawned(cart: CartWalker)
signal treasury_changed(amount: int)
signal build_failed(coord: Vector2i)

const MAX_HOUSE_POPULATION := 8
const FARM_PRODUCTION_PER_TICK := 2
const FARM_STOCK_CAP := 50
const CART_THRESHOLD := 6
const FOOD_PER_GROWTH := 1
const JOBS_PER_FARM := 3
const TAX_PER_CITIZEN := 1
const UPKEEP_FARM := 1
const UPKEEP_WELL := 1
const UPKEEP_TEMPLE := 2
const UPKEEP_MARKET := 2
const STARTING_TREASURY := 1000
const WATER_RADIUS := 4.0
const RELIGION_RADIUS := 5.0
const RELIGION_REQUIRED_POPULATION := 5 # au-delà, il faut un temple pour continuer à grandir
const MARKET_RADIUS := 6.0
const MARKET_CAPACITY := 40
const MARKET_DISPATCH_THRESHOLD := 4
const MARKET_DELIVERY_AMOUNT := 4
const COSTS := {
	Grid.TileType.ROAD: 2,
	Grid.TileType.HOUSE: 10,
	Grid.TileType.FARM: 30,
	Grid.TileType.WELL: 15,
	Grid.TileType.TEMPLE: 40,
	Grid.TileType.BRIDGE: 20,
	Grid.TileType.MARKET: 35,
}

var house_population: Dictionary = {} # Vector2i -> int
var house_food: Dictionary = {}       # Vector2i -> int
var farm_stock: Dictionary = {}       # Vector2i -> int
var market_stock: Dictionary = {}     # Vector2i -> int
var well_coords: Array[Vector2i] = []
var temple_coords: Array[Vector2i] = []
var market_coords: Array[Vector2i] = []

var _watered_tiles: Dictionary = {}     # Vector2i -> true
var _consecrated_tiles: Dictionary = {} # Vector2i -> true

var treasury: int = STARTING_TREASURY:
	set(value):
		treasury = value
		treasury_changed.emit(treasury)

var _grid: Grid
var _roads: RoadNetwork

func _init(grid: Grid, roads: RoadNetwork) -> void:
	_grid = grid
	_roads = roads
	grid.tile_changed.connect(_on_tile_changed)

## Point d'entrée unique pour construire : vérifie la place et les fonds.
## C'est aussi l'endroit où l'hôte validera les actions des clients en multijoueur.
func try_build(coord: Vector2i, tile_type: int) -> bool:
	if not _grid.can_build(coord):
		build_failed.emit(coord)
		return false
	# Le pont se construit uniquement sur la rivière ; tout le reste, uniquement hors de l'eau.
	var on_river := TerrainManager.is_river(coord)
	if (tile_type == Grid.TileType.BRIDGE) != on_river:
		build_failed.emit(coord)
		return false
	var cost: int = COSTS.get(tile_type, 0)
	if treasury < cost:
		build_failed.emit(coord)
		return false
	if not _grid.build(coord, tile_type):
		build_failed.emit(coord)
		return false
	treasury -= cost
	return true

func try_bulldoze(coord: Vector2i) -> void:
	_grid.bulldoze(coord)

## Reconstruit une tuile sans facturer la trésorerie (chargement d'une sauvegarde).
func load_tile(coord: Vector2i, tile_type: int) -> void:
	_grid.build(coord, tile_type)

func _on_tile_changed(coord: Vector2i, tile_type: int) -> void:
	house_population.erase(coord)
	house_food.erase(coord)
	farm_stock.erase(coord)
	market_stock.erase(coord)

	if tile_type == Grid.TileType.HOUSE:
		house_population[coord] = 1
		house_food[coord] = 0
		house_population_changed.emit(coord, 1)
	elif tile_type == Grid.TileType.FARM:
		farm_stock[coord] = 0
	elif tile_type == Grid.TileType.MARKET:
		market_stock[coord] = 0

	var was_market := market_coords.has(coord)
	if tile_type == Grid.TileType.MARKET:
		if not was_market:
			market_coords.append(coord)
	elif was_market:
		market_coords.erase(coord)

	var was_well := well_coords.has(coord)
	if tile_type == Grid.TileType.WELL:
		if not was_well:
			well_coords.append(coord)
			_recompute_coverage(well_coords, WATER_RADIUS, _watered_tiles)
	elif was_well:
		well_coords.erase(coord)
		_recompute_coverage(well_coords, WATER_RADIUS, _watered_tiles)

	var was_temple := temple_coords.has(coord)
	if tile_type == Grid.TileType.TEMPLE:
		if not was_temple:
			temple_coords.append(coord)
			_recompute_coverage(temple_coords, RELIGION_RADIUS, _consecrated_tiles)
	elif was_temple:
		temple_coords.erase(coord)
		_recompute_coverage(temple_coords, RELIGION_RADIUS, _consecrated_tiles)

func _recompute_coverage(sources: Array[Vector2i], radius: float, out_tiles: Dictionary) -> void:
	out_tiles.clear()
	for source_coord in sources:
		var min_x := int(source_coord.x - radius)
		var max_x := int(source_coord.x + radius)
		var min_y := int(source_coord.y - radius)
		var max_y := int(source_coord.y + radius)
		for x in range(min_x, max_x + 1):
			for y in range(min_y, max_y + 1):
				var coord := Vector2i(x, y)
				if Vector2(source_coord).distance_to(Vector2(coord)) <= radius:
					out_tiles[coord] = true

func has_water(coord: Vector2i) -> bool:
	return _watered_tiles.has(coord)

func has_religion(coord: Vector2i) -> bool:
	return _consecrated_tiles.has(coord)

func total_population() -> int:
	var total := 0
	for pop in house_population.values():
		total += pop
	return total

func total_jobs() -> int:
	return farm_stock.size() * JOBS_PER_FARM

func filled_jobs() -> int:
	return min(total_population(), total_jobs())

## Ratio de main-d'œuvre disponible par rapport aux emplois à pourvoir.
## En dessous de 1.0, les fermes produisent moins (mais jamais zéro tant
## qu'il y a de la population, pour éviter un blocage total au démarrage).
func employment_ratio() -> float:
	var jobs := total_jobs()
	if jobs <= 0:
		return 1.0
	return clamp(float(total_population()) / float(jobs), 0.0, 1.0)

func process_day() -> void:
	_produce_and_dispatch()
	_update_population()
	_collect_taxes()

## Revenus (impôts par habitant) moins entretien (fermes, puits, temples).
## Peut faire passer la trésorerie en négatif : pas de mécanique de faillite
## pour l'instant, juste un signal que la ville est en déficit.
func _collect_taxes() -> void:
	var income := total_population() * TAX_PER_CITIZEN
	var upkeep := farm_stock.size() * UPKEEP_FARM \
		+ well_coords.size() * UPKEEP_WELL \
		+ temple_coords.size() * UPKEEP_TEMPLE \
		+ market_coords.size() * UPKEEP_MARKET
	treasury += income - upkeep

## Ferme -> marché le plus proche (par route). Sans marché accessible, le
## grain s'accumule dans la ferme sans jamais être distribué : il faut
## construire un marché pour que la chaîne alimentaire fonctionne.
func _produce_and_dispatch() -> void:
	var ratio := employment_ratio()
	var production: int = int(ceil(FARM_PRODUCTION_PER_TICK * ratio)) if ratio > 0.0 else 0

	for farm_coord in farm_stock.keys():
		farm_stock[farm_coord] = min(farm_stock[farm_coord] + production, FARM_STOCK_CAP)
		if farm_stock[farm_coord] >= CART_THRESHOLD:
			if _try_spawn_farm_cart(farm_coord, farm_stock[farm_coord]):
				farm_stock[farm_coord] = 0

	_dispatch_market_deliveries()

func _try_spawn_farm_cart(farm_coord: Vector2i, cargo: int) -> bool:
	var farm_road: Variant = _roads.find_adjacent_road(farm_coord)
	if farm_road == null:
		return false

	var best_market: Variant = null
	var best_path: Array[Vector2i] = []

	for market_coord in market_coords:
		var market_road: Variant = _roads.find_adjacent_road(market_coord)
		if market_road == null:
			continue
		var path := _roads.find_path(farm_road, market_road)
		if path.is_empty():
			continue
		if best_market == null or path.size() < best_path.size():
			best_market = market_coord
			best_path = path

	if best_market == null:
		return false

	var cart := CartWalker.new()
	cart.setup(best_path, best_market, cargo)
	cart.delivered.connect(_on_farm_cart_delivered)
	cart_spawned.emit(cart)
	return true

func _on_farm_cart_delivered(market_coord: Vector2i, amount: int) -> void:
	if market_stock.has(market_coord):
		market_stock[market_coord] = min(market_stock[market_coord] + amount, MARKET_CAPACITY)

## Marché -> maison la plus proche (par route) dans son rayon de service.
func _dispatch_market_deliveries() -> void:
	for market_coord in market_coords:
		var stock: int = market_stock.get(market_coord, 0)
		if stock < MARKET_DISPATCH_THRESHOLD:
			continue
		var delivered_amount := _try_spawn_market_cart(market_coord, stock)
		if delivered_amount > 0:
			market_stock[market_coord] = stock - delivered_amount

func _try_spawn_market_cart(market_coord: Vector2i, available: int) -> int:
	var market_road: Variant = _roads.find_adjacent_road(market_coord)
	if market_road == null:
		return 0

	var best_house: Variant = null
	var best_path: Array[Vector2i] = []

	for house_coord in house_population.keys():
		if Vector2(market_coord).distance_to(Vector2(house_coord)) > MARKET_RADIUS:
			continue
		var house_road: Variant = _roads.find_adjacent_road(house_coord)
		if house_road == null:
			continue
		var path := _roads.find_path(market_road, house_road)
		if path.is_empty():
			continue
		if best_house == null or path.size() < best_path.size():
			best_house = house_coord
			best_path = path

	if best_house == null:
		return 0

	var amount: int = min(available, MARKET_DELIVERY_AMOUNT)
	var cart := CartWalker.new()
	cart.setup(best_path, best_house, amount)
	cart.delivered.connect(_on_house_cart_delivered)
	cart_spawned.emit(cart)
	return amount

func _on_house_cart_delivered(house_coord: Vector2i, amount: int) -> void:
	if house_food.has(house_coord):
		house_food[house_coord] += amount
		house_food_changed.emit(house_coord, house_food[house_coord])

func _update_population() -> void:
	for coord in house_population.keys():
		var pop: int = house_population[coord]
		var lacks_water := not has_water(coord)
		# Au-dessus du seuil (6+) : redescend si le temple disparaît.
		var above_threshold_without_temple := pop > RELIGION_REQUIRED_POPULATION and not has_religion(coord)

		if lacks_water or above_threshold_without_temple:
			if pop > 1:
				house_population[coord] = pop - 1
				house_population_changed.emit(coord, pop - 1)
			continue

		# Pour franchir le seuil (5 -> 6) : il faut déjà un temple.
		var blocked_by_religion := pop >= RELIGION_REQUIRED_POPULATION and not has_religion(coord)
		var food: int = house_food.get(coord, 0)
		if pop < MAX_HOUSE_POPULATION and food >= FOOD_PER_GROWTH and not blocked_by_religion:
			house_food[coord] = food - FOOD_PER_GROWTH
			house_population[coord] = pop + 1
			house_population_changed.emit(coord, house_population[coord])
			house_food_changed.emit(coord, house_food[coord])
