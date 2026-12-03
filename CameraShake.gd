
extends Camera2D

var shake_strength = 0.0
var shake_time = 0.0

func _process(delta):
	if shake_time > 0.0:
		shake_time -= delta

		offset = Vector2(
			randf_range(-shake_strength, shake_strength),
			randf_range(-shake_strength, shake_strength)
		)
	else:
		shake_time = 0.0
		offset = Vector2.ZERO

func shake(strength: float, duration: float):
	shake_strength = strength
	shake_time = duration
