extends CanvasLayer

@onready var build_cursor: BuildCursor = get_node("../BuildCursor")
@onready var camera_rig: Node3D = get_node("../CameraRig")
@onready var minimap: Control = $Control/Minimap
@onready var road_button: Button = $Control/VBoxContainer/RoadButton
@onready var house_button: Button = $Control/VBoxContainer/HouseButton
@onready var farm_button: Button = $Control/VBoxContainer/FarmButton
@onready var well_button: Button = $Control/VBoxContainer/WellButton
@onready var temple_button: Button = $Control/VBoxContainer/TempleButton
@onready var bridge_button: Button = $Control/VBoxContainer/BridgeButton
@onready var market_button: Button = $Control/VBoxContainer/MarketButton
@onready var bulldoze_button: Button = $Control/VBoxContainer/BulldozeButton
@onready var none_button: Button = $Control/VBoxContainer/NoneButton
@onready var save_button: Button = $Control/VBoxContainer/SaveButton
@onready var load_button: Button = $Control/VBoxContainer/LoadButton
@onready var population_label: Label = $Control/VBoxContainer/PopulationLabel
@onready var treasury_label: Label = $Control/VBoxContainer/TreasuryLabel
@onready var jobs_label: Label = $Control/VBoxContainer/JobsLabel
@onready var notification_label: Label = $Control/VBoxContainer/NotificationLabel

func _ready() -> void:
	road_button.pressed.connect(func(): build_cursor.set_build_mode(BuildCursor.BuildMode.ROAD))
	house_button.pressed.connect(func(): build_cursor.set_build_mode(BuildCursor.BuildMode.HOUSE))
	farm_button.pressed.connect(func(): build_cursor.set_build_mode(BuildCursor.BuildMode.FARM))
	well_button.pressed.connect(func(): build_cursor.set_build_mode(BuildCursor.BuildMode.WELL))
	temple_button.pressed.connect(func(): build_cursor.set_build_mode(BuildCursor.BuildMode.TEMPLE))
	bridge_button.pressed.connect(func(): build_cursor.set_build_mode(BuildCursor.BuildMode.BRIDGE))
	market_button.pressed.connect(func(): build_cursor.set_build_mode(BuildCursor.BuildMode.MARKET))
	bulldoze_button.pressed.connect(func(): build_cursor.set_build_mode(BuildCursor.BuildMode.BULLDOZE))
	none_button.pressed.connect(func(): build_cursor.set_build_mode(BuildCursor.BuildMode.NONE))
	save_button.pressed.connect(func(): SaveManager.save_game())
	load_button.pressed.connect(func():
		if SaveManager.load_game():
			_update_population_label()
			_update_treasury_label()
	)

	GameManager.city.house_population_changed.connect(func(_coord, _pop): _update_population_label())
	GameManager.city.treasury_changed.connect(func(_amount): _update_treasury_label())
	GameManager.city.build_failed.connect(_on_build_failed)
	minimap.minimap_clicked.connect(func(coord: Vector2i): camera_rig.call("move_to", Grid.grid_to_world(coord)))

	notification_label.visible = false
	TimeManager.day_tick.connect(func(): _update_jobs_label())
	_update_population_label()
	_update_treasury_label()
	_update_jobs_label()

func _update_population_label() -> void:
	population_label.text = "Population : %d" % GameManager.city.total_population()

func _update_treasury_label() -> void:
	treasury_label.text = "Tresor : %d" % GameManager.city.treasury

func _update_jobs_label() -> void:
	var city := GameManager.city
	jobs_label.text = "Emplois : %d / %d" % [city.filled_jobs(), city.total_jobs()]

func _on_build_failed(_coord: Vector2i) -> void:
	notification_label.text = "Construction impossible (fonds ou emplacement)"
	notification_label.visible = true
	await get_tree().create_timer(1.5).timeout
	notification_label.visible = false
