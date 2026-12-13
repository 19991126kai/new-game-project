extends Camera2D
## カメラを揺らす。[method shake] を呼ぶと、ランダムな向きに 1 回だけぐっとずれて、すっと元の位置に戻る

var shake_tween: Tween


## ランダムな向きに [param strength] ピクセルずらし、[param duration] 秒かけて元に戻す。
## 戻っている途中でまた呼ばれたら、そこから揺れ直す
func shake(strength: float, duration: float) -> void:
	if shake_tween != null:
		shake_tween.kill()
	offset = Vector2.RIGHT.rotated(randf() * TAU) * strength
	shake_tween = create_tween()
	shake_tween.tween_property(self, "offset", Vector2.ZERO, duration) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
