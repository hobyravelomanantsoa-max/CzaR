extends Control

## Minimap dessinée à la main (Control._draw), une couleur par type de
## tuile. Un clic recentre la caméra (voir HUD.gd, qui relie ce signal
## au CameraRig).

signal minimap_clicked(coord: Vector2i)

const PIXEL_SIZE := 2.5

var _colors := {
	Grid.TileType.ROAD: Color(0.5, 0.5, 0.48),
	Grid.TileType.HOUSE: Color(0.8, 0.55, 0.3),
	Grid.TileType.FARM: Color(0.85, 0.7, 0.25),
	Grid.TileType.WELL: Color(0.25, 0.55, 0.85),
	Grid.TileType.TEMPLE: Color(0.9, 0.9, 0.85),
	Grid.TileType.BRIDGE: Color(0.42, 0.3, 0.2),
	Grid.TileType.MARKET: Color(0.75, 0.25, 0.18),
}

func _ready() -> void:
	var grid_size := GameManager.grid.size
	custom_minimum_size = Vector2(grid_size.x, grid_size.y) * PIXEL_SIZE
	GameManager.grid.tile_changed.connect(func(_coord, _tile_type): queue_redraw())
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.15, 0.25, 0.12), true)

	var grid := GameManager.grid
	for x in grid.size.x:
		for y in grid.size.y:
			var coord := Vector2i(x, y)
			var rect := Rect2(Vector2(x, y) * PIXEL_SIZE, Vector2.ONE * PIXEL_SIZE)
			var tile_type := grid.get_tile(coord)

			if TerrainManager.is_river(coord) and tile_type != Grid.TileType.BRIDGE:
				draw_rect(rect, Color(0.2, 0.4, 0.65), true)
				continue

			if tile_type == Grid.TileType.EMPTY:
				continue
			var color: Color = _colors.get(tile_type, Color.WHITE)
			draw_rect(rect, color, true)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var grid_pos: Vector2 = event.position / PIXEL_SIZE
		var coord := Vector2i(int(grid_pos.x), int(grid_pos.y))
		minimap_clicked.emit(coord)
