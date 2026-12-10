class_name Enemy
extends CharacterBody2D

signal defeated

# =========================
# HP
# =========================

## 通常の装甲兵の最大 HP
const BASE_MAX_HP: int = 3
## 仮ボスの最大 HP
const BOSS_MAX_HP: int = 18
## 通常の装甲兵の攻撃ダメージ
const BASE_ATTACK_DAMAGE: int = 1
## 仮ボスの攻撃ダメージ
const BOSS_ATTACK_DAMAGE: int = 2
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

const ATTACK_RANGE = 75.0 # 体の幅（52px）と腕の刃の長さに合わせた距離
const ATTACK_COOLDOWN = 1.5
const ATTACK_WINDUP = 0.5

var attack_cooldown_time = 0.0
var attack_windup_time = 0.0
var is_preparing_attack = false

# =========================
# 被弾・攻撃予告演出
# =========================

const HIT_FLASH_DURATION = 0.15
const WARNING_COLOR = Color(1.0, 0.85, 0.2)
# 被弾したときに白く光らせる色（1 より大きい値で明るくなる）
const HIT_FLASH_COLOR = Color(2.2, 2.2, 2.2)

var hit_flash_time = 0.0
var original_color: Color

# =========================
# ヒットストップ
# =========================

const HITSTOP_DURATION = 0.06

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

	# プレイヤーとの距離
	var distance = abs(
		player.global_position.x - global_position.x
	)

	# =========================
	# 攻撃準備中
	# =========================

	if is_preparing_attack:
		velocity.x = 0
		attack_windup_time -= delta

		if attack_windup_time <= 0:
			is_preparing_attack = false

			if distance <= ATTACK_RANGE:
				if player.has_method("take_damage"):
					player.take_damage(BOSS_ATTACK_DAMAGE if is_boss else BASE_ATTACK_DAMAGE)

			attack_cooldown_time = ATTACK_COOLDOWN

	# =========================
	# 攻撃準備を開始
	# =========================

	elif distance <= ATTACK_RANGE:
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

	elif is_preparing_attack:
		enemy_sprite.modulate = WARNING_COLOR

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

	# 攻撃準備を中断
	is_preparing_attack = false
	attack_windup_time = 0.0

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
