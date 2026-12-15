class_name SoftPush
extends RefCounted
## 体ではぶつからないキャラ（プレイヤーと敵、敵どうし）が重なったとき、左右に少しずつ押し離すための計算。
## 壁のように止めはしないので、頭に乗ったり引っかかったりしない


## [param body] がまわりの [param others] と重ならないように、押し離す横の速さを返す（右がプラス）。
## 横の距離が [param distance] より近い相手ほど強く押し、ぴったり重なると [param max_speed] になる。
## 縦に [param height] より離れている相手（足場の上と下など）と、体の当たり判定がない相手（登場中・やられ中の敵）は数えない
static func get_speed(body: Node2D, others: Array[Node], distance: float, height: float, max_speed: float) -> float:
	var push := 0.0
	for other in others:
		if other == body or not other is CollisionObject2D or (other as CollisionObject2D).collision_layer == 0:
			continue
		var other_position: Vector2 = (other as Node2D).global_position
		var dx := body.global_position.x - other_position.x
		if absf(dx) >= distance or absf(body.global_position.y - other_position.y) > height:
			continue
		# ぴったり同じ位置なら、どちらへ動くかを番号で決める（両方が同じ向きに動かないように）
		var direction := signf(dx) if dx != 0.0 else (1.0 if body.get_instance_id() > other.get_instance_id() else -1.0)
		push += direction * (1.0 - absf(dx) / distance)
	return clampf(push, -1.0, 1.0) * max_speed
