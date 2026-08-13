extends Node3D

## Fait tourner le soleil et ajuste l'ambiance sur un cycle jour/nuit,
## piloté par TimeManager.get_time_of_day() (horloge visuelle indépendante
## du rythme économique).

@onready var sun: DirectionalLight3D = $"../DirectionalLight3D"
@onready var world_environment: WorldEnvironment = $"../WorldEnvironment"

const NIGHT_COLOR := Color(0.6, 0.65, 0.85)
const DAY_COLOR := Color(1.0, 0.95, 0.85)
const HORIZON_COLOR := Color(1.0, 0.6, 0.35)

func _process(_delta: float) -> void:
	var t := TimeManager.get_time_of_day()
	var sun_height := sin(t * TAU) # -1 (minuit) .. 1 (midi) .. -1 (minuit)
	var day_factor: float = clamp(sun_height, 0.0, 1.0)
	var horizon_factor: float = clamp(1.0 - abs(sun_height), 0.0, 1.0)

	sun.rotation_degrees = Vector3(-10.0 - day_factor * 70.0, -35.0, 0.0)
	sun.light_energy = lerp(0.05, 1.2, day_factor)

	var color := DAY_COLOR.lerp(HORIZON_COLOR, horizon_factor * 0.6)
	if sun_height < 0.0:
		color = color.lerp(NIGHT_COLOR, clamp(-sun_height, 0.0, 1.0))
	sun.light_color = color

	var environment: Environment = world_environment.environment
	environment.background_energy_multiplier = lerp(0.1, 1.0, day_factor)
	environment.ambient_light_energy = lerp(0.15, 1.0, day_factor)
