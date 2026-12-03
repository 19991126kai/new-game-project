
extends Area2D

var shooter_rid: RID

# =========================
# 弾丸の設定
# =========================

const SPEED = 700.0
const MAX_DISTANCE = 700.0

# ダメージを変更可能にする
var damage = 1

# ヒットエフェクト
const HIT_EFFECT_SCENE = preload("res://Scenes/HitEffect.tscn")

var direction = 1
var traveled_distance = 0.0


# =========================
# 初期化
# =========================

func _ready():
	collision_layer = 0
	collision_mask = 0

	$CollisionShape2D.set_deferred("disabled", true)


# =========================
# 弾丸の移動
# =========================

func _physics_process(delta):

	var move_distance = SPEED * delta

	var remaining_distance = MAX_DISTANCE - traveled_distance
	move_distance = min(move_distance, remaining_distance)

	if move_distance <= 0:
		queue_free()
		return

	var movement = Vector2(direction * move_distance, 0)

	var start_position = global_position
	var end_position = start_position + movement

	# =========================
	# 移動経路の当たり判定
	# =========================

	var query = PhysicsRayQueryParameters2D.create(
		start_position,
		end_position
	)

	query.collision_mask = 1
	query.exclude = [shooter_rid]
	query.collide_with_areas = false
	query.collide_with_bodies = true

	var space = get_world_2d().direct_space_state
	var result = space.intersect_ray(query)

	# =========================
	# 命中処理
	# =========================

	if not result.is_empty():

		var body = result.collider

		print("弾丸が衝突：", body.name)
		print("敵グループ：", body.is_in_group("enemies"))
		print("衝突位置：", result.position)

		if body.is_in_group("enemies"):
			if body.has_method("take_damage"):

				var hit_position = result.position

				# ヒットストップ
				if body.has_method("apply_hitstop"):
					body.apply_hitstop()

				# ノックバック
				if body.has_method("apply_knockback"):
					body.apply_knockback(
						global_position,
						250.0,
						0.12
					)

				# 強化後のダメージを与える
				body.take_damage(damage)

				print("銃撃ダメージ：", damage)

				# カメラシェイク
				var player = get_tree().get_first_node_in_group("player")

				if is_instance_valid(player):
					var camera = player.get_node_or_null("Camera2D")

					if camera != null and camera.has_method("shake"):
						camera.shake(2.0, 0.08)

				# ヒットエフェクト
				var effect = HIT_EFFECT_SCENE.instantiate()

				print("銃撃ヒットエフェクト生成成功")

				effect.position = get_parent().to_local(hit_position)
				get_parent().add_child(effect)

		queue_free()
		return

	# =========================
	# 通常移動
	# =========================

	global_position = end_position
	traveled_distance += move_distance

	if traveled_distance >= MAX_DISTANCE:
		queue_free()
