class_name Enemy
extends CharacterBody2D

signal defeated
## ダメージを受けたとき。[param amount] は受けたダメージ、[param position] は体の中心（ワールド座標）
signal damaged(amount: int, position: Vector2)

# =========================
# HP
# =========================

## 通常の装甲兵の最大 HP
const BASE_MAX_HP: int = 300
## 仮ボスの最大 HP
const BOSS_MAX_HP: int = 1800
## 通常の装甲兵の攻撃ダメージ
const BASE_ATTACK_DAMAGE: int = 100
## 仮ボスの攻撃ダメージ
const BOSS_ATTACK_DAMAGE: int = 200
## 通常の装甲兵と見分けるための仮ボスの色
const BOSS_COLOR: Color = Color(1.0, 0.55, 0.75)

var is_boss: bool = false
var hp: int = BASE_MAX_HP

@onready var hp_bar = $HPBar
@onready var enemy_sprite = $Sprite2D

# =========================
# 移動設定
# =========================

const SPEED = 100.0
const GRAVITY = 980.0
const DETECTION_RANGE = 250.0

var player: CharacterBody2D

# =========================
# 撃破演出
# =========================

const DEATH_DURATION = 0.25
var is_dying = false

# =========================
# 攻撃設定
# =========================

## 刃の当たり判定の大きさ（ピクセル）。この中にプレイヤーが入ると溜めを始め、振り下ろしで当たる
const ATTACK_BOX_SIZE := Vector2(60, 130)
## 刃の当たり判定の中心の位置（足元から。x は向いている方向へ）
const ATTACK_BOX_OFFSET := Vector2(30, -65)
## 振り下ろしてから当たり判定を出し続ける時間（秒）。この間に 1 回だけ当たる
const ATTACK_ACTIVE_DURATION: float = 0.1
const ATTACK_COOLDOWN = 1.5
const ATTACK_WINDUP = 0.5

var attack_cooldown_time = 0.0
var attack_windup_time = 0.0
var is_preparing_attack = false
var attack_active_time: float = 0.0
var attack_hit_done: bool = false

# =========================
# 被弾・攻撃予告演出
# =========================

const HIT_FLASH_DURATION = 0.15
# 被弾したときに白く光らせる色（1 より大きい値で明るくなる）
const HIT_FLASH_COLOR = Color(2.2, 2.2, 2.2)

var hit_flash_time = 0.0
var original_color: Color

# =========================
# ヒットストップ
# =========================

const HITSTOP_DURATION = 0.06
const HIT_EFFECT_SCENE: PackedScene = preload("res://Scenes/HitEffect.tscn")

var hitstop_active = false

# =========================
# アニメーション（enemy_soldier.png のコマ番号）
# =========================

const FRAME_IDLE = 0
const FRAME_WALK_FIRST = 1
const WALK_FRAME_COUNT = 4
const FRAME_WINDUP = 5
const WALK_FPS = 8.0

var walk_time = 0.0

# =========================
# ノックバック
# =========================

var knockback_speed = 0.0
var knockback_direction = 0.0
var knockback_time = 0.0
var knockback_duration = 0.0

# =========================
# 初期化
# =========================

## シーンツリーに追加する前に呼び、装甲兵を仮ボスにする。
func configure_as_boss() -> void:
	is_boss = true


func _ready() -> void:
	add_to_group("enemies")

	player = get_tree().get_first_node_in_group("player")

	hp = BOSS_MAX_HP if is_boss else BASE_MAX_HP
	hp_bar.max_value = hp
	hp_bar.value = hp

	if is_boss:
		enemy_sprite.modulate *= BOSS_COLOR
	original_color = enemy_sprite.modulate

# =========================
# 毎フレームの処理
# =========================

func _physics_process(delta: float) -> void:
	if is_dying:
		return

	# 重力
	if not is_on_floor():
		velocity.y += GRAVITY * delta

	# クールダウン
	attack_cooldown_time = max(
		attack_cooldown_time - delta, 0.0
	)

	hit_flash_time = max(
		hit_flash_time - delta, 0.0
	)

	# =========================
	# ノックバック中
	# =========================

	if knockback_time > 0.0:
		knockback_time = max(
			knockback_time - delta, 0.0
		)

		# 徐々に減速する
		var strength = 0.0

		if knockback_duration > 0.0:
			strength = knockback_time / knockback_duration

		velocity.x = (
			knockback_direction
			* knockback_speed
			* strength
		)

		update_animation(delta)
		update_sprite_color()
		move_and_slide()
		return

	# =========================
	# プレイヤーがいない場合
	# =========================

	if not is_instance_valid(player):
		velocity.x = 0
		update_animation(delta)
		update_sprite_color()
		move_and_slide()
		return

	# プレイヤーとの横の距離
	var distance = abs(
		player.global_position.x - global_position.x
	)

	# 振り下ろし中：判定を出し続け、プレイヤーに 1 回だけ当てる
	if attack_active_time > 0.0:
		velocity.x = 0
		attack_active_time -= delta
		if not attack_hit_done and is_player_in_attack_box():
			attack_hit_done = true
			player.take_damage(BOSS_ATTACK_DAMAGE if is_boss else BASE_ATTACK_DAMAGE)
		if attack_active_time <= 0.0:
			attack_cooldown_time = ATTACK_COOLDOWN

	# 溜め中：終わったら振り下ろす
	elif is_preparing_attack:
		velocity.x = 0
		attack_windup_time -= delta
		if attack_windup_time <= 0:
			is_preparing_attack = false
			attack_active_time = ATTACK_ACTIVE_DURATION
			attack_hit_done = false

	# 刃が届く位置にプレイヤーがいたら、止まって溜めを始める
	elif is_player_in_attack_box():
		velocity.x = 0
		if attack_cooldown_time <= 0:
			is_preparing_attack = true
			attack_windup_time = ATTACK_WINDUP

	# =========================
	# プレイヤーを追跡
	# =========================

	elif distance <= DETECTION_RANGE:
		var direction = sign(
			player.global_position.x - global_position.x
		)

		velocity.x = direction * SPEED

	else:
		velocity.x = 0

	# 絵は右向きに描いてあるので、プレイヤーが左にいれば反転する
	enemy_sprite.flip_h = player.global_position.x < global_position.x

	update_animation(delta)
	update_sprite_color()
	move_and_slide()

# =========================
# アニメーション
# =========================

func update_animation(delta):
	if is_preparing_attack:
		enemy_sprite.frame = FRAME_WINDUP
		walk_time = 0.0
	elif abs(velocity.x) > 1.0 and is_on_floor():
		walk_time += delta
		var step = int(walk_time * WALK_FPS) % WALK_FRAME_COUNT
		enemy_sprite.frame = FRAME_WALK_FIRST + step
	else:
		enemy_sprite.frame = FRAME_IDLE
		walk_time = 0.0

# =========================
# 色の管理
# =========================

func update_sprite_color():
	if hit_flash_time > 0:
		enemy_sprite.modulate = HIT_FLASH_COLOR

	else:
		enemy_sprite.modulate = original_color

# =========================
# ダメージ処理
# =========================

## [param damage] だけ HP を減らし、HP がなくなったら撃破処理を始める。
func take_damage(damage: int) -> void:
	if is_dying:
		return

	hp = maxi(hp - damage, 0)
	hp_bar.value = hp
	damaged.emit(damage, get_body_center())

	if hp <= 0:
		die()
	else:
		hit_flash_time = HIT_FLASH_DURATION
		update_sprite_color()

# =========================
# ノックバック開始
# =========================

func apply_knockback(
	source_position: Vector2,
	strength: float,
	duration: float
):
	if is_dying:
		return

	# 攻撃元から遠ざかる方向
	knockback_direction = sign(
		global_position.x - source_position.x
	)

	if knockback_direction == 0:
		knockback_direction = 1.0

	knockback_speed = strength
	knockback_duration = duration
	knockback_time = duration

	# 溜めと振り下ろしを中断
	is_preparing_attack = false
	attack_windup_time = 0.0
	attack_active_time = 0.0

# =========================
# ヒットストップ
# =========================

func apply_hitstop():
	if hitstop_active or is_dying:
		return

	hitstop_active = true
	set_physics_process(false)

	await get_tree().create_timer(
		HITSTOP_DURATION
	).timeout

	if not is_inside_tree():
		return

	if not is_dying:
		set_physics_process(true)

	hitstop_active = false

# =========================
# 撃破演出
# =========================

func die() -> void:
	if is_dying:
		return

	is_dying = true
	velocity = Vector2.ZERO

	knockback_time = 0.0
	is_preparing_attack = false

	defeated.emit()

	collision_layer = 0
	collision_mask = 0

	hp_bar.visible = false
	enemy_sprite.modulate = Color.WHITE

	var tween = create_tween()
	if is_boss:
		# クリア表示で World が一時停止しても、仮ボスの撃破演出は再生する。
		tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.set_parallel(true)

	tween.tween_property(
		enemy_sprite,
		"scale",
		Vector2.ZERO,
		DEATH_DURATION
	)

	tween.tween_property(
		enemy_sprite,
		"modulate:a",
		0.0,
		DEATH_DURATION
	)

	await tween.finished
	queue_free()


# 攻撃を受ける

## プレイヤーの攻撃が当たったときに呼ぶ。ヒットストップ・ノックバック・ダメージ・ヒットエフェクトをまとめて行う。
## [param source_position] は攻撃した側の位置（ノックバックの向きに使う）、[param hit_position] はエフェクトを出す位置
func receive_hit(damage: int, source_position: Vector2, hit_position: Vector2, knockback_strength: float, knockback_duration: float) -> void:
	if is_dying:
		return
	apply_hitstop()
	apply_knockback(source_position, knockback_strength, knockback_duration)
	take_damage(damage)

	var effect: Node2D = HIT_EFFECT_SCENE.instantiate()
	get_parent().add_child(effect)
	effect.global_position = hit_position


## 体の中心の位置（ワールド座標）。足元ではなく、体の当たり判定の真ん中
func get_body_center() -> Vector2:
	return $CollisionShape2D.global_position


## 向いている方向の刃の当たり判定（[constant ATTACK_BOX_SIZE]）に、プレイヤーの体が重なっているか
func is_player_in_attack_box() -> bool:
	var facing := -1.0 if enemy_sprite.flip_h else 1.0
	var box := RectangleShape2D.new()
	box.size = ATTACK_BOX_SIZE

	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = box
	query.transform = Transform2D(0.0, global_position + Vector2(ATTACK_BOX_OFFSET.x * facing, ATTACK_BOX_OFFSET.y))
	query.exclude = [get_rid()]

	for result in get_world_2d().direct_space_state.intersect_shape(query):
		if result.collider is Player:
			return true
	return false
