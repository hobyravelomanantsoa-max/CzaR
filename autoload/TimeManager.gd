extends Node

## Autoload. Horloge de simulation à ticks (économie) + horloge visuelle
## continue (cycle jour/nuit), volontairement découplées : le rythme de jeu
## reste rapide pour tester, l'ambiance visuelle reste lente et lisible.

signal day_tick

@export var seconds_per_day: float = 2.0
@export var visual_day_length: float = 90.0

var paused: bool = false

var _accumulator: float = 0.0
var _visual_time: float = 0.0

func _process(delta: float) -> void:
	if paused:
		return

	_visual_time = fmod(_visual_time + delta, visual_day_length)

	_accumulator += delta
	if _accumulator >= seconds_per_day:
		_accumulator -= seconds_per_day
		day_tick.emit()

## Position dans le cycle jour/nuit visuel : 0.0 = aube, 0.25 = midi,
## 0.5 = crépuscule, 0.75 = minuit.
func get_time_of_day() -> float:
	return _visual_time / visual_day_length
