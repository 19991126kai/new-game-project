extends Node2D

const EFFECT_DURATION = 0.2

func _ready():
	scale = Vector2(0.5, 0.5)

	var tween = create_tween()
	tween.set_parallel(true)

	tween.tween_property(
		self,
		"scale",
		Vector2(1.5, 1.5),
		EFFECT_DURATION
	)

	tween.tween_property(
		self,
		"modulate:a",
		0.0,
		EFFECT_DURATION
	)

	tween.chain().tween_callback(queue_free)
