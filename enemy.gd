class_name Enemy
extends CharacterBody2D

signal defeated
## ダメージを受けたとき。[param amount] は受けたダメージ、[param position] は体の中心（ワールド座標）、
## [param is_critical] は会心だったか
signal damaged(amount: int, position: Vector2, is_critical: bool)

# 強さの段階

## 敵の強さの段階。通常・中ボス（強いルートの最後のウェーブ）・仮ボス
enum Rank { NORMAL, MID_BOSS, BOSS }

## 段階ごとの最大 HP
const MAX_HP := { Rank.NORMAL: 300, Rank.MID_BOSS: 900, Rank.BOSS: 1800 }
## 段階ごとの攻撃力。当たったときのダメージは、この前後でばらつく（Damage.roll）
const ATTACK_POWER := { Rank.NORMAL: 100, Rank.MID_BOSS: 150, Rank.BOSS: 200 }
## 段階ごとの防御力。受けるダメージを減らす（Damage.roll）
const DEFENSE := { Rank.NORMAL: 0, Rank.MID_BOSS: 0, Rank.BOSS: 0 }
## 段階ごとに絵へかける色（通常の装甲兵と見分けるため）
const RANK_COLOR := {
	Rank.NORMAL: Color.WHITE,
	Rank.MID_BOSS: Color(1.0, 0.8, 0.35),
	Rank.BOSS: Color(1.0, 0.55, 0.75),
}

var rank: Rank = Rank.NORMAL
var hp: int = MAX_HP[Rank.NORMAL]

@onready var hp_bar: ProgressBar = $HPBar
@onready var enemy_sprite: Sprite2D = $Sprite2D

# 移動設定

## 段階ごとの歩く速さ（ピクセル/秒）。仮ボスは俊敏に動く
const SPEED := { Rank.NORMAL: 100.0, Rank.MID_BOSS: 100.0, Rank.BOSS: 280.0 }
const GRAVITY: float = 980.0
## 段階ごとの、プレイヤーを見つけて追いかけ始める横の距離（ピクセル）。仮ボスは部屋のどこにいても追ってくる
const DETECTION_RANGE := { Rank.NORMAL: 250.0, Rank.MID_BOSS: 250.0, Rank.BOSS: 3000.0 }
## プレイヤーとの横の距離がこれ以下なら、向きを変えず、追いかけもしない（ピクセル）。真上・真下で向きが切り替わり続けないように
const FACING_DEAD_ZONE: float = 16.0
## プレイヤーやほかの敵とこの横の距離より近いと、押し離される（ピクセル）。体の幅くらい
const SEPARATION_DISTANCE: float = 52.0
## 押し離される速さの最大（ピクセル/秒）。ぴったり重なったときにこの速さになり、離れるほど弱くなる
const SEPARATION_SPEED: float = 90.0
## 縦の距離がこれより離れている相手（足場の上と下など）からは押されない（ピクセル）
const SEPARATION_HEIGHT: float = 60.0

var player: CharacterBody2D

# 登場演出

## ワープで現れている途中なら true。この間は動かず、攻撃もせず、攻撃も当たらない
var is_entering: bool = false
## 登場が終わったら戻す、体の当たり判定の層
var body_collision_layer: int = 0

# 撃破演出

## やられの絵を出し終えて割ってから、敵のノードを消すまでの時間（秒）。ヒットストップの待ちが終わるまでは残しておく
const DEATH_DURATION: float = 0.25
var is_dying: bool = false

# 攻撃設定

## 刃の当たり判定の大きさ（ピクセル）。この中にプレイヤーが入ると溜めを始め、振り下ろしで当たる
const ATTACK_BOX_SIZE := Vector2(60, 130)
## 刃の当たり判定の中心の位置（足元から。x は向いている方向へ）
const ATTACK_BOX_OFFSET := Vector2(30, -65)
## 振り下ろしてから当たり判定を出し続ける時間（秒）。この間に 1 回だけ当たる
const ATTACK_ACTIVE_DURATION: float = 0.1
## 段階ごとの、攻撃してから次の攻撃を始められるまでの時間（秒）
const ATTACK_COOLDOWN := { Rank.NORMAL: 1.5, Rank.MID_BOSS: 1.5, Rank.BOSS: 0.8 }
## 段階ごとの、刃を振り下ろす前の溜めの時間（秒）。プレイヤーが避けるための予告になる
const ATTACK_WINDUP := { Rank.NORMAL: 0.5, Rank.MID_BOSS: 0.5, Rank.BOSS: 0.3 }

var attack_cooldown_time: float = 0.0
var attack_windup_time: float = 0.0
var is_preparing_attack: bool = false
var attack_active_time: float = 0.0
var attack_hit_done: bool = false

# 被弾・攻撃予告演出

const HIT_FLASH_DURATION: float = 0.15
## 被弾したときに白く光らせる色（1 より大きい値で明るくなる）
const HIT_FLASH_COLOR := Color(2.2, 2.2, 2.2)

var hit_flash_time: float = 0.0
var original_color: Color

# ヒットストップ

const HITSTOP_DURATION: float = 0.06
const HIT_EFFECT_SCENE: PackedScene = preload("res://Scenes/HitEffect.tscn")

var hitstop_active: bool = false

# アニメーション（enemy_soldier_256x256.png。1 行に 1 つの動きを、Docs/art_guidelines.md の「敵の画像」の順に並べてある）

## 動きの種類。値は絵の行の番号
enum Anim { IDLE, MOVE, WINDUP, ATTACK, HIT, DEATH }
## 動きごとのコマ数
const ANIM_FRAME_COUNT := { Anim.IDLE: 4, Anim.MOVE: 6, Anim.WINDUP: 3, Anim.ATTACK: 4, Anim.HIT: 2, Anim.DEATH: 6 }
## 待機の絵の切り替えの速さ（コマ/秒）
const IDLE_FPS: float = 6.0
## 通常の速さで歩くときの、歩く絵の切り替えの速さ（コマ/秒）。足が地面を滑って見えない速さにしてある
const WALK_FPS: float = 10.0
## 攻撃・被弾・やられの絵の切り替えの速さ（コマ/秒）
const ACTION_FPS: float = 12.0
## 攻撃の絵を出している時間（秒）。この間はその場で止まる（振り終わりの隙）
const ATTACK_ANIM_DURATION: float = 4.0 / ACTION_FPS
## 被弾の絵を出している時間（秒）
const HIT_ANIM_DURATION: float = 2.0 / ACTION_FPS

var idle_time: float = 0.0
var walk_time: float = 0.0
var attack_anim_time: float = 0.0
var hit_anim_time: float = 0.0

# ノックバック

var knockback_speed: float = 0.0
var knockback_direction: float = 0.0
var knockback_time: float = 0.0
var knockback_duration: float = 0.0

# 初期化

## シーンツリーに追加する前に呼び、強さの段階を [param new_rank] にする
func configure(new_rank: Rank) -> void:
	rank = new_rank


func _ready() -> void:
	add_to_group("enemies")
	# プレイヤーともほかの敵とも体でぶつからない（すり抜ける。頭に乗らない）。地形にだけ当たる。
	# プレイヤーやほかの敵と重なったときは、SoftPush で左右に少しずつ押し離す
	collision_layer = CollisionLayers.ENEMY
	collision_mask = CollisionLayers.SOLID | CollisionLayers.ONE_WAY

	player = get_tree().get_first_node_in_group("player")

	hp = MAX_HP[rank]
	hp_bar.max_value = hp
	hp_bar.value = hp

	enemy_sprite.modulate *= RANK_COLOR[rank]
	original_color = enemy_sprite.modulate

	warp_in()


## ワープで現れる。演出が終わるまでは動かず、攻撃もせず、体の当たり判定の層を外して攻撃も当たらないようにする
func warp_in() -> void:
	is_entering = true
	body_collision_layer = collision_layer
	collision_layer = 0
	hp_bar.visible = false
	if is_instance_valid(player):
		enemy_sprite.flip_h = player.global_position.x < global_position.x

	var effect := WarpInEffect.new()
	add_child(effect)
	effect.play(enemy_sprite)
	await effect.finished

	if is_dying:
		return
	is_entering = false
	collision_layer = body_collision_layer
	hp_bar.visible = true

# 毎フレームの処理

func _physics_process(delta: float) -> void:
	if is_dying:
		return

	# 重力
	if not is_on_floor():
		velocity.y += GRAVITY * delta

	# 登場中はその場で待つ
	if is_entering:
		velocity.x = 0.0
		move_and_slide()
		return

	# クールダウン
	attack_cooldown_time = maxf(attack_cooldown_time - delta, 0.0)
	hit_flash_time = maxf(hit_flash_time - delta, 0.0)
	attack_anim_time = maxf(attack_anim_time - delta, 0.0)
	hit_anim_time = maxf(hit_anim_time - delta, 0.0)

	# ノックバック中

	if knockback_time > 0.0:
		knockback_time = maxf(knockback_time - delta, 0.0)

		# 徐々に減速する
		var strength := 0.0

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

	# プレイヤーがいない場合

	if not is_instance_valid(player):
		velocity.x = 0
		update_animation(delta)
		update_sprite_color()
		move_and_slide()
		return

	# プレイヤーとの横の距離
	var distance := absf(player.global_position.x - global_position.x)

	# 振り下ろし中：判定を出し続け、プレイヤーに 1 回だけ当てる
	if attack_active_time > 0.0:
		velocity.x = 0
		attack_active_time -= delta
		if not attack_hit_done and is_player_in_attack_box():
			attack_hit_done = true
			player.receive_attack(ATTACK_POWER[rank])
		if attack_active_time <= 0.0:
			attack_cooldown_time = ATTACK_COOLDOWN[rank]

	# 溜め中：終わったら振り下ろす
	elif is_preparing_attack:
		velocity.x = 0
		attack_windup_time -= delta
		if attack_windup_time <= 0:
			is_preparing_attack = false
			attack_active_time = ATTACK_ACTIVE_DURATION
			attack_hit_done = false
			attack_anim_time = ATTACK_ANIM_DURATION

	# 振り終わり：攻撃の絵が終わるまでその場で止まる
	elif attack_anim_time > 0.0:
		velocity.x = 0

	# 刃が届く位置にプレイヤーがいたら、止まって溜めを始める
	elif is_player_in_attack_box():
		velocity.x = 0
		if attack_cooldown_time <= 0:
			is_preparing_attack = true
			attack_windup_time = ATTACK_WINDUP[rank]

	# プレイヤーを追跡

	elif distance <= DETECTION_RANGE[rank]:
		# 真上や真下にいるときは追わない（左右が細かく入れ替わって、行ったり来たりしないように）
		if distance > FACING_DEAD_ZONE:
			velocity.x = signf(player.global_position.x - global_position.x) * SPEED[rank]
		else:
			velocity.x = 0

	else:
		velocity.x = 0

	# プレイヤーやほかの敵と重なっていたら、左右に少しずつ押し離す。
	# 押される向きが進む向きと逆なら（前に仲間やプレイヤーがいる）、進むのをやめて押されるほうに従う。順番待ちのように並ぶ
	var others := get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("player")
	var push := SoftPush.get_speed(self, others, SEPARATION_DISTANCE, SEPARATION_HEIGHT, SEPARATION_SPEED)
	if push != 0.0 and velocity.x != 0.0 and signf(push) != signf(velocity.x):
		velocity.x = push
	else:
		velocity.x += push

	# 絵は右向きに描いてあるので、プレイヤーが左にいれば反転する。真上や真下にいるときは向きを変えない
	if distance > FACING_DEAD_ZONE:
		enemy_sprite.flip_h = player.global_position.x < global_position.x

	update_animation(delta)
	update_sprite_color()
	move_and_slide()

# アニメーション

func update_animation(delta: float) -> void:
	if hit_anim_time > 0.0 or knockback_time > 0.0:
		# 被弾：1 コマ目でのけぞり、2 コマ目で戻りかけたまま、ノックバックが終わるまで待つ
		var hit_step := int((HIT_ANIM_DURATION - hit_anim_time) * ACTION_FPS)
		show_frame(Anim.HIT, hit_step)
	elif attack_anim_time > 0.0:
		show_frame(Anim.ATTACK, int((ATTACK_ANIM_DURATION - attack_anim_time) * ACTION_FPS))
	elif is_preparing_attack:
		# 溜めの長さに合わせて 3 コマを進め、最後のコマで振り下ろしを待つ
		var progress: float = 1.0 - attack_windup_time / ATTACK_WINDUP[rank]
		show_frame(Anim.WINDUP, int(progress * ANIM_FRAME_COUNT[Anim.WINDUP]))
	elif absf(velocity.x) > 1.0 and is_on_floor():
		# 足が滑って見えないよう、歩く速さに合わせて絵の切り替えも速くする
		walk_time += delta * SPEED[rank] / SPEED[Rank.NORMAL]
		show_frame(Anim.MOVE, int(walk_time * WALK_FPS) % ANIM_FRAME_COUNT[Anim.MOVE])
		return
	else:
		idle_time += delta
		show_frame(Anim.IDLE, int(idle_time * IDLE_FPS) % ANIM_FRAME_COUNT[Anim.IDLE])
		walk_time = 0.0
		return
	walk_time = 0.0


## [param anim] の [param step] コマ目を出す。コマ数を超えたら最後のコマで止める
func show_frame(anim: Anim, step: int) -> void:
	var last: int = ANIM_FRAME_COUNT[anim] - 1
	enemy_sprite.frame = anim * enemy_sprite.hframes + clampi(step, 0, last)

# 色の管理

func update_sprite_color() -> void:
	if hit_flash_time > 0:
		enemy_sprite.modulate = HIT_FLASH_COLOR

	else:
		enemy_sprite.modulate = original_color

# ダメージ処理

## [param damage] だけ HP を減らし、HP がなくなったら撃破処理を始める。[param is_critical] は会心だったか（表示に使う）
func take_damage(damage: int, is_critical: bool = false) -> void:
	if is_dying:
		return

	hp = maxi(hp - damage, 0)
	hp_bar.value = hp
	damaged.emit(damage, get_body_center(), is_critical)

	if hp <= 0:
		die()
	else:
		hit_flash_time = HIT_FLASH_DURATION
		hit_anim_time = HIT_ANIM_DURATION
		update_sprite_color()
		update_animation(0.0)

# ノックバック開始

func apply_knockback(source_position: Vector2, strength: float, duration: float) -> void:
	if is_dying:
		return

	# 攻撃元から遠ざかる方向
	knockback_direction = signf(global_position.x - source_position.x)

	if knockback_direction == 0:
		knockback_direction = 1.0

	knockback_speed = strength
	knockback_duration = duration
	knockback_time = duration

	# 溜めと振り下ろしを中断
	is_preparing_attack = false
	attack_windup_time = 0.0
	attack_active_time = 0.0
	attack_anim_time = 0.0

# ヒットストップ

func apply_hitstop() -> void:
	if hitstop_active or is_dying:
		return

	hitstop_active = true
	set_physics_process(false)

	await get_tree().create_timer(HITSTOP_DURATION).timeout

	if not is_inside_tree():
		return

	if not is_dying:
		set_physics_process(true)

	hitstop_active = false

# 撃破演出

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

	# やられの絵を最後まで出してから、そのコマを割って飛び散らせ、敵の絵は隠す。
	# クリア表示で World が一時停止しても止まらないよう、タイマーは一時停止中も進むもの（create_timer の既定）を使う
	enemy_sprite.modulate = original_color
	for step in ANIM_FRAME_COUNT[Anim.DEATH]:
		show_frame(Anim.DEATH, step)
		await get_tree().create_timer(1.0 / ACTION_FPS).timeout
		if not is_inside_tree():
			return
	var shatter := ShatterEffect.new()
	shatter.setup(enemy_sprite)
	if rank == Rank.BOSS:
		# クリア表示で World が一時停止しても、仮ボスの撃破演出は再生する
		shatter.process_mode = Node.PROCESS_MODE_ALWAYS
	get_parent().add_child(shatter)
	enemy_sprite.visible = false

	await get_tree().create_timer(DEATH_DURATION).timeout
	queue_free()


# 攻撃を受ける

## プレイヤーの攻撃が当たったときに呼ぶ。ヒットストップ・ノックバック・ダメージ・ヒットエフェクトをまとめて行う。
## [param attack_power] は攻撃した側の攻撃力（ダメージは自分の防御力で減らしてから決める）、
## [param source_position] は攻撃した側の位置（ノックバックの向きに使う）、[param hit_position] はエフェクトを出す位置、
## [param critical_multiplier] は会心のときにダメージへ掛ける倍率（会心でなければ 1.0）
func receive_hit(attack_power: int, source_position: Vector2, hit_position: Vector2, knockback_strength: float, knockback_duration: float, critical_multiplier: float = 1.0) -> void:
	if is_dying or is_entering:
		return
	apply_hitstop()
	apply_knockback(source_position, knockback_strength, knockback_duration)
	take_damage(Damage.roll(attack_power, DEFENSE[rank], critical_multiplier), critical_multiplier > 1.0)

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
