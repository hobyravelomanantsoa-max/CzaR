class_name CameraRig
extends Node3D

## Caméra orbitale : clic droit + glisser pour tourner, molette pour zoomer,
## WASD pour se déplacer. Purement présentation, aucune logique de jeu ici.

@export var zoom_speed: float = 3.0
@export var min_zoom: float = 8.0
@export var max_zoom: float = 110.0
@export var rotate_speed: float = 0.01
@export var key_rotate_speed: float = 1.5 # radians/s, flèches gauche/droite
@export var pan_speed: float = 18.0
@export var min_pitch: float = deg_to_rad(20.0)
@export var max_pitch: float = deg_to_rad(80.0)

@onready var camera: Camera3D = $Camera3D

var world_min: Vector2 = Vector2.ZERO
var world_max: Vector2 = Vector2.ZERO

var _distance: float = 45.0
var _yaw: float = 0.0
var _pitch: float = deg_to_rad(50.0)
var _dragging: bool = false

func _ready() -> void:
	# Bornes calculées ici (pas en valeur par défaut) pour toujours coller
	# à la taille réelle de la carte, même si GameManager.GRID_SIZE change.
	world_max = Vector2(GameManager.GRID_SIZE) * Grid.TILE_SIZE
	move_to(global_position)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = event.pressed
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_distance = clamp(_distance - zoom_speed, min_zoom, max_zoom)
			_update_camera()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_distance = clamp(_distance + zoom_speed, min_zoom, max_zoom)
			_update_camera()
	elif event is InputEventMouseMotion and _dragging:
		_yaw -= event.relative.x * rotate_speed
		_pitch = clamp(_pitch - event.relative.y * rotate_speed, min_pitch, max_pitch)
		_update_camera()

func _process(delta: float) -> void:
	# Détection par caractère affiché (pas par position physique) : WASD sur
	# QWERTY, ZQSD sur AZERTY reconnus tous les deux via ces alias.
	var pan := Vector3.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_Z):
		pan.z -= 1.0
	if Input.is_key_pressed(KEY_S):
		pan.z += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_Q):
		pan.x -= 1.0
	if Input.is_key_pressed(KEY_D):
		pan.x += 1.0
	if pan != Vector3.ZERO:
		var forward := Vector3(sin(_yaw), 0.0, cos(_yaw))
		var right := Vector3(forward.z, 0.0, -forward.x)
		var moved := global_position + (right * pan.x + forward * pan.z).normalized() * pan_speed * delta
		move_to(moved)

	# Flèches gauche/droite pour la rotation : jamais en conflit avec le
	# déplacement, quel que soit le clavier (contrairement à Q/E vs ZQSD).
	var rotate_input := 0.0
	if Input.is_key_pressed(KEY_LEFT):
		rotate_input += 1.0
	if Input.is_key_pressed(KEY_RIGHT):
		rotate_input -= 1.0
	if rotate_input != 0.0:
		_yaw += rotate_input * key_rotate_speed * delta
		_update_camera()

## Déplace le pivot en le bornant à la carte et en le posant sur le relief
## (utilisé par le pan WASD, le clic minimap, et l'initialisation).
func move_to(target: Vector3) -> void:
	var x: float = clamp(target.x, world_min.x, world_max.x)
	var z: float = clamp(target.z, world_min.y, world_max.y)
	global_position = Vector3(x, TerrainManager.get_height_world(x, z), z)
	_update_camera()

func _update_camera() -> void:
	var offset := Vector3(
		sin(_yaw) * cos(_pitch),
		sin(_pitch),
		cos(_yaw) * cos(_pitch)
	) * _distance
	camera.position = offset
	camera.look_at(global_position, Vector3.UP)
