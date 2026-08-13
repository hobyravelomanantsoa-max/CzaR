extends Node

## Sérialisation JSON de l'état de la cité dans user://.
## Format simple pour l'instant (une seule slot) ; le multi-slot et la
## compression viendront si besoin, pas avant.

const SAVE_PATH := "user://save1.json"

func save_game() -> void:
	var grid := GameManager.grid
	var city := GameManager.city

	var tiles := []
	for x in grid.size.x:
		for y in grid.size.y:
			var coord := Vector2i(x, y)
			var tile_type := grid.get_tile(coord)
			if tile_type != Grid.TileType.EMPTY:
				tiles.append({"x": coord.x, "y": coord.y, "type": tile_type})

	var data := {
		"tiles": tiles,
		"treasury": city.treasury,
		"house_population": _dict_to_array(city.house_population),
		"house_food": _dict_to_array(city.house_food),
		"farm_stock": _dict_to_array(city.farm_stock),
	}

	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()

func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false

	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var text := file.get_as_text()
	file.close()

	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		return false

	GameManager.clear_walkers()
	GameManager.grid.clear()

	var city := GameManager.city

	for entry in data.get("tiles", []):
		var coord := Vector2i(int(entry["x"]), int(entry["y"]))
		city.load_tile(coord, int(entry["type"]))

	for entry in data.get("house_population", []):
		var coord := Vector2i(int(entry["x"]), int(entry["y"]))
		if city.house_population.has(coord):
			city.house_population[coord] = int(entry["value"])
			city.house_population_changed.emit(coord, city.house_population[coord])

	for entry in data.get("house_food", []):
		var coord := Vector2i(int(entry["x"]), int(entry["y"]))
		if city.house_food.has(coord):
			city.house_food[coord] = int(entry["value"])
			city.house_food_changed.emit(coord, city.house_food[coord])

	for entry in data.get("farm_stock", []):
		var coord := Vector2i(int(entry["x"]), int(entry["y"]))
		if city.farm_stock.has(coord):
			city.farm_stock[coord] = int(entry["value"])

	city.treasury = int(data.get("treasury", City.STARTING_TREASURY))
	return true

func _dict_to_array(dict: Dictionary) -> Array:
	var result := []
	for coord in dict.keys():
		result.append({"x": coord.x, "y": coord.y, "value": dict[coord]})
	return result
