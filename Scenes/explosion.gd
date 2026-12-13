class_name Explosion
extends Node2D
## 爆発の見た目。円が広がりながら消える。ダメージの処理は持たない

## 広がりきるまでの時間（秒）
const DURATION: float = 0.3
## 広がり始めの大きさ（最終的な大きさに対する割合）
const START_SCALE: float = 0.3
## 円の中の色
const FILL_COLOR := Color(1.0, 0.45, 0.15, 0.35)
## 円のふちの色と太さ（ピクセル）
const RING_COLOR := Color(1.0, 0.8, 0.3, 0.9)
const RING_WIDTH: float = 4.0

## 爆発の半径（ピクセル）。広がりきったときの大きさ
var radius: float = 100.0


func _ready() -> void:
	scale = Vector2.ONE * START_SCALE
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "scale", Vector2.ONE, DURATION).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(self, "modulate:a", 0.0, DURATION).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(queue_free)


func _draw() -> void:
	draw_circle(Vector2.ZERO, radius, FILL_COLOR)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, RING_COLOR, RING_WIDTH)
