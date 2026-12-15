extends Area2D
## プレイヤーの弾。まっすぐ飛び、最初に当たった物で消える

## 敵に当たったとき
signal hit_landed

const SPEED = 700.0
const MAX_DISTANCE = 700.0
## 敵を押し返す速さ（ピクセル/秒）と時間（秒）
const KNOCKBACK_SPEED: float = 250.0
const KNOCKBACK_DURATION: float = 0.12
## 弾が当たる衝突レイヤー。地面・壁と敵。
## すり抜け床は含めないので、弾は通り抜ける
const HIT_COLLISION_MASK: int = CollisionLayers.SOLID | CollisionLayers.ENEMY

## 撃った本人。自分には当たらないようにする
var shooter_rid: RID
## 撃った人の射撃の攻撃力。当たったときのダメージは、この前後でばらつく
var attack_power: int = 100
## 会心ならダメージに掛ける倍率。会心でなければ 1.0
var critical_multiplier: float = 1.0
## 飛ぶ向き（1 で右、-1 で左）
var direction: int = 1
var traveled_distance: float = 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 0

	$CollisionShape2D.set_deferred("disabled", true)


func _physics_process(delta: float) -> void:
	var move_distance := minf(SPEED * delta, MAX_DISTANCE - traveled_distance)
	if move_distance <= 0:
		queue_free()
		return

	var start_position := global_position
	var end_position := start_position + Vector2(direction * move_distance, 0)

	# 移動経路の当たり判定
	var query := PhysicsRayQueryParameters2D.create(start_position, end_position)
	query.collision_mask = HIT_COLLISION_MASK
	query.exclude = [shooter_rid]
	query.collide_with_areas = false
	query.collide_with_bodies = true
	# 線の始まりがすでに敵の体の中でも当てる（近づいてくる敵や密着撃ちですり抜けないように）
	query.hit_from_inside = true

	var result := get_world_2d().direct_space_state.intersect_ray(query)

	# 命中
	if not result.is_empty():
		var body: Object = result.collider
		if body is Enemy:
			body.receive_hit(attack_power, global_position, result.position, KNOCKBACK_SPEED, KNOCKBACK_DURATION, critical_multiplier)
			hit_landed.emit()
		queue_free()
		return

	# 通常移動
	global_position = end_position
	traveled_distance += move_distance
	if traveled_distance >= MAX_DISTANCE:
		queue_free()
