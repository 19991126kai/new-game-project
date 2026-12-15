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

## 段階ごとの追跡速度（ピクセル/秒）。通常の警備サイボーグは走って追う
const SPEED := { Rank.NORMAL: 240.0, Rank.MID_BOSS: 100.0, Rank.BOSS: 280.0 }
## 通常の警備サイボーグが追跡を始めるときの加速度（ピクセル/秒²）
const ENFORCER_RUN_ACCELERATION: float = 1600.0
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
var facing_left: bool = false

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

# 工場警備サイボーグ（通常の敵）のアニメーション

const ENFORCER_IDLE_RIGHT: Texture2D = preload("res://Assets/Characters/enemy_factory_enforcer_idle_320x256.png")
const ENFORCER_IDLE_LEFT: Texture2D = preload("res://Assets/Characters/enemy_factory_enforcer_idle_left_320x256.png")
const ENFORCER_MOVEMENT_RIGHT: Texture2D = preload("res://Assets/Characters/enemy_factory_enforcer_movement_320x256.png")
const ENFORCER_MOVEMENT_LEFT: Texture2D = preload("res://Assets/Characters/enemy_factory_enforcer_movement_left_320x256.png")
const ENFORCER_RUN_RIGHT: Texture2D = preload("res://Assets/Characters/enemy_factory_enforcer_run_320x256.png")
const ENFORCER_RUN_LEFT: Texture2D = preload("res://Assets/Characters/enemy_factory_enforcer_run_left_320x256.png")
const ENFORCER_APPROACH_RIGHT: Texture2D = preload("res://Assets/Characters/enemy_factory_enforcer_approach_320x256.png")
const ENFORCER_APPROACH_LEFT: Texture2D = preload("res://Assets/Characters/enemy_factory_enforcer_approach_left_320x256.png")
const ENFORCER_ATTACK_RIGHT: Texture2D = preload("res://Assets/Characters/enemy_factory_enforcer_attack_320x256.png")
const ENFORCER_ATTACK_LEFT: Texture2D = preload("res://Assets/Characters/enemy_factory_enforcer_attack_left_320x256.png")
const ENFORCER_RECOVERY_RIGHT: Texture2D = preload("res://Assets/Characters/enemy_factory_enforcer_recovery_320x256.png")
const ENFORCER_RECOVERY_LEFT: Texture2D = preload("res://Assets/Characters/enemy_factory_enforcer_recovery_left_320x256.png")
## 素材を既存の敵の当たり判定に合わせて表示する倍率
const ENFORCER_SCALE: float = 0.75
## 攻撃シートは上段が溜め3コマ、下段が打撃4コマ
const ENFORCER_WINDUP_FRAMES: int = 3
const ENFORCER_ATTACK_FRAMES: int = 4
## 待機は移動シートの上段4コマを使う。画像全体は横6コマ
const ENFORCER_IDLE_FRAMES: int = 4
const ENFORCER_MOVEMENT_COLUMNS: int = 6
## 走行シートは横5コマ×縦2段。各段の最後が着地直前のつなぎ
const ENFORCER_RUN_COLUMNS: int = 5
const ENFORCER_RUN_FRAMES: int = 10
## 踏み込んで減速する3コマの長さ（秒）
const ENFORCER_APPROACH_DURATION: float = 0.2
const ENFORCER_APPROACH_FRAMES: int = 3
## 踏み込みで近づくときに残す、プレイヤーとの横の間隔（ワールドのpx）
const ENFORCER_APPROACH_GAP: float = 46.0
## 待機中の呼吸のコマ送り（コマ/秒）
const ENFORCER_IDLE_FPS: float = 5.0
## 右向きの接地位置と空中の歩幅から決めた、各走行コマの終了位置（素材上のpx）。末尾は先頭コマに戻る
const ENFORCER_RUN_FRAME_ENDS_RIGHT: Array[float] = [27.0, 74.0, 105.0, 118.0, 136.0, 162.0, 212.0, 248.0, 260.0, 275.0, 278.0]
## 左向きは専用の絵なので、接地位置を別に測る
const ENFORCER_RUN_FRAME_ENDS_LEFT: Array[float] = [17.0, 60.0, 100.0, 115.0, 132.0, 154.0, 201.0, 239.0, 251.0, 266.0, 268.0]
## ごく小さい位置補正で走行へ切り替わらないようにする最低速度（ワールドのpx/秒）
const ENFORCER_MIN_RUN_SPEED: float = 1.0
## 予備動作・打撃・立て直しのコマ送り（コマ/秒）
const ENFORCER_FPS: float = 12.0
const ENFORCER_ATTACK_DURATION: float = ENFORCER_ATTACK_FRAMES / ENFORCER_FPS
## 打撃の最後のコマから、ガントレットを引き戻す3コマへつなぐ
const ENFORCER_RECOVERY_FRAMES: int = 3
const ENFORCER_RECOVERY_TAIL_DURATION: float = (ENFORCER_RECOVERY_FRAMES - 1) / ENFORCER_FPS
## 拳が伸びる打撃の2コマ目（先頭は0）
const ENFORCER_CONTACT_FRAME: int = 1
## 拳の当たり判定。中心は足元から前方、胸の高さに置く
const ENFORCER_ATTACK_BOX_SIZE := Vector2(72, 28)
const ENFORCER_ATTACK_BOX_OFFSET := Vector2(50, -80)

var enforcer_idle_time: float = 0.0
var enforcer_run_distance: float = 0.0
var enforcer_approach_time: float = 0.0
var enforcer_approach_speed: float = 0.0
var enforcer_recovery_time: float = 0.0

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

	if rank == Rank.NORMAL:
		var body_collision: CollisionShape2D = $CollisionShape2D
		var body_shape := body_collision.shape as RectangleShape2D
		var ground_y := body_collision.position.y + body_shape.size.y * 0.5
		enemy_sprite.scale = Vector2.ONE * ENFORCER_SCALE
		enemy_sprite.position.y = ground_y - ENFORCER_IDLE_RIGHT.get_height() * ENFORCER_SCALE * 0.5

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
		facing_left = player.global_position.x < global_position.x
	update_animation(0.0)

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
		enforcer_approach_time = 0.0
		enforcer_recovery_time = 0.0
		update_animation(delta)
		update_sprite_color()
		move_and_slide()
		return

	# 通常の敵は踏み込みや構えを始めた向きを、立て直しまで保つ
	var player_offset := player.global_position.x - global_position.x
	var distance := absf(player_offset)
	if (
		rank == Rank.NORMAL
		and distance > FACING_DEAD_ZONE
		and enforcer_approach_time <= 0.0
		and not is_preparing_attack
		and attack_active_time <= 0.0
		and enforcer_recovery_time <= 0.0
	):
		facing_left = player_offset < 0.0

	# 攻撃中：当たり判定が出ている間にプレイヤーに1回だけ当てる
	if attack_active_time > 0.0:
		velocity.x = 0
		attack_active_time = maxf(attack_active_time - delta, 0.0)
		var contact_active := rank != Rank.NORMAL or get_enforcer_attack_frame() == ENFORCER_CONTACT_FRAME
		if contact_active and not attack_hit_done and is_player_in_attack_box():
			attack_hit_done = true
			player.receive_attack(ATTACK_POWER[rank])
		if attack_active_time <= 0.0:
			attack_cooldown_time = ATTACK_COOLDOWN[rank]
			if rank == Rank.NORMAL:
				enforcer_recovery_time = ENFORCER_RECOVERY_TAIL_DURATION

	# 打撃のあと、立て直しが終わるまでその場にとどまる
	elif enforcer_recovery_time > 0.0:
		velocity.x = 0.0
		enforcer_recovery_time = maxf(enforcer_recovery_time - delta, 0.0)

	# 溜め中：終わったら振り下ろす
	elif is_preparing_attack:
		velocity.x = 0
		attack_windup_time -= delta
		if attack_windup_time <= 0:
			is_preparing_attack = false
			attack_active_time = ENFORCER_ATTACK_DURATION if rank == Rank.NORMAL else ATTACK_ACTIVE_DURATION
			attack_hit_done = false
			if rank != Rank.NORMAL:
				attack_anim_time = ATTACK_ANIM_DURATION

	# 振り終わり：攻撃の絵が終わるまでその場で止まる
	elif attack_anim_time > 0.0:
		velocity.x = 0

	# 踏み込み中：前足を着いて減速してから構えに入る
	elif enforcer_approach_time > 0.0:
		enforcer_approach_time = maxf(enforcer_approach_time - delta, 0.0)
		velocity.x = enforcer_approach_speed * enforcer_approach_time / ENFORCER_APPROACH_DURATION
		if is_zero_approx(enforcer_approach_time):
			enforcer_approach_time = 0.0
			velocity.x = 0.0
			start_attack_windup()

	# 攻撃の間合いに入り、走っていたら先に踏み込む
	elif is_player_in_attack_box():
		velocity.x = 0
		if attack_cooldown_time <= 0:
			var direction := signf(player_offset)
			var forward_speed := get_real_velocity().x * direction
			var approach_distance := maxf(absf(player_offset) - ENFORCER_APPROACH_GAP, 0.0)
			var approach_speed := minf(forward_speed, 2.0 * approach_distance / (ENFORCER_APPROACH_DURATION + delta))
			if rank == Rank.NORMAL and is_on_floor() and approach_speed > ENFORCER_MIN_RUN_SPEED:
				enforcer_approach_time = ENFORCER_APPROACH_DURATION
				enforcer_approach_speed = approach_speed * direction
				velocity.x = enforcer_approach_speed
			else:
				start_attack_windup()

	# プレイヤーを追跡

	elif distance > FACING_DEAD_ZONE and distance <= DETECTION_RANGE[rank]:
		var direction := signf(player_offset)
		if rank == Rank.NORMAL:
			var forward_speed := maxf(velocity.x * direction, 0.0)
			velocity.x = direction * move_toward(forward_speed, SPEED[rank], ENFORCER_RUN_ACCELERATION * delta)
		else:
			velocity.x = direction * SPEED[rank]

	else:
		velocity.x = 0

	var travel_direction := signf(velocity.x)
	# プレイヤーやほかの敵と重なっていたら、左右に少しずつ押し離す。
	# 押される向きが進む向きと逆なら（前に仲間やプレイヤーがいる）、進むのをやめて押されるほうに従う。順番待ちのように並ぶ
	var others := get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("player")
	var push := SoftPush.get_speed(self, others, SEPARATION_DISTANCE, SEPARATION_HEIGHT, SEPARATION_SPEED)
	if push != 0.0 and velocity.x != 0.0 and signf(push) != signf(velocity.x):
		velocity.x = push
	else:
		velocity.x += push

	if rank != Rank.NORMAL:
		if distance > FACING_DEAD_ZONE:
			facing_left = player_offset < 0.0
		update_animation(delta)

	move_and_slide()
	if rank == Rank.NORMAL:
		# 壁や段差で止まった分を除き、実際に前進した距離だけコマを進める
		update_enforcer_animation(delta, get_position_delta().x * travel_direction)
	update_sprite_color()


func start_attack_windup() -> void:
	is_preparing_attack = true
	attack_windup_time = ATTACK_WINDUP[rank]

# アニメーション

func update_animation(delta: float) -> void:
	if rank == Rank.NORMAL:
		update_enforcer_animation(delta)
		return

	enemy_sprite.flip_h = facing_left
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
		walk_time += delta * SPEED[rank] / SPEED[Rank.MID_BOSS]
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


func update_enforcer_animation(delta: float, forward_distance: float = 0.0) -> void:
	var texture: Texture2D = ENFORCER_MOVEMENT_LEFT if facing_left else ENFORCER_MOVEMENT_RIGHT
	var columns: int = ENFORCER_MOVEMENT_COLUMNS
	var rows: int = 2
	var frame: int = 0
	if is_entering:
		# ワープのシェーダーには待機の単体画像を渡す
		texture = ENFORCER_IDLE_LEFT if facing_left else ENFORCER_IDLE_RIGHT
		columns = 1
		rows = 1
	elif enforcer_approach_time > 0.0:
		texture = ENFORCER_APPROACH_LEFT if facing_left else ENFORCER_APPROACH_RIGHT
		columns = ENFORCER_APPROACH_FRAMES
		rows = 1
		enforcer_run_distance = 0.0
		enforcer_idle_time = 0.0
		var progress := 1.0 - enforcer_approach_time / ENFORCER_APPROACH_DURATION
		frame = mini(int(progress * ENFORCER_APPROACH_FRAMES), ENFORCER_APPROACH_FRAMES - 1)
	elif (
		enforcer_recovery_time > 0.0
		or (attack_active_time > 0.0 and get_enforcer_attack_frame() == ENFORCER_ATTACK_FRAMES - 1)
	):
		texture = ENFORCER_RECOVERY_LEFT if facing_left else ENFORCER_RECOVERY_RIGHT
		columns = ENFORCER_RECOVERY_FRAMES
		rows = 1
		if enforcer_recovery_time > 0.0:
			frame = ENFORCER_RECOVERY_FRAMES - ceili(enforcer_recovery_time * ENFORCER_FPS)
	elif is_preparing_attack or attack_active_time > 0.0:
		texture = ENFORCER_ATTACK_LEFT if facing_left else ENFORCER_ATTACK_RIGHT
		columns = ENFORCER_ATTACK_FRAMES
		enforcer_run_distance = 0.0
		enforcer_idle_time = 0.0
		if is_preparing_attack:
			var elapsed: float = ATTACK_WINDUP[rank] - attack_windup_time
			frame = mini(int(elapsed * ENFORCER_FPS), ENFORCER_WINDUP_FRAMES - 1)
		else:
			frame = columns + get_enforcer_attack_frame()
	elif is_on_floor() and forward_distance > ENFORCER_MIN_RUN_SPEED * delta:
		texture = ENFORCER_RUN_LEFT if facing_left else ENFORCER_RUN_RIGHT
		columns = ENFORCER_RUN_COLUMNS
		enforcer_idle_time = 0.0
		var frame_ends := ENFORCER_RUN_FRAME_ENDS_LEFT if facing_left else ENFORCER_RUN_FRAME_ENDS_RIGHT
		enforcer_run_distance = fposmod(enforcer_run_distance + forward_distance / ENFORCER_SCALE, frame_ends[-1])
		for step in frame_ends.size():
			if enforcer_run_distance < frame_ends[step]:
				frame = step % ENFORCER_RUN_FRAMES
				break
	else:
		enforcer_run_distance = 0.0
		enforcer_idle_time = fmod(enforcer_idle_time + delta, ENFORCER_IDLE_FRAMES / ENFORCER_IDLE_FPS)
		frame = int(enforcer_idle_time * ENFORCER_IDLE_FPS)

	if enemy_sprite.texture != texture:
		enemy_sprite.texture = texture
		enemy_sprite.hframes = columns
		enemy_sprite.vframes = rows
	enemy_sprite.frame = frame


func get_enforcer_attack_frame() -> int:
	var elapsed := ENFORCER_ATTACK_DURATION - attack_active_time
	return mini(int(elapsed * ENFORCER_FPS), ENFORCER_ATTACK_FRAMES - 1)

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

	# 踏み込みから立て直しまでの動作を中断
	enforcer_approach_time = 0.0
	enforcer_recovery_time = 0.0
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

	# やられの絵がある装甲兵は最後まで再生し、通常の警備サイボーグは今のコマを割る
	enemy_sprite.modulate = original_color
	if rank != Rank.NORMAL:
		# クリア表示で World が一時停止しても、タイマーは進める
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


## 向いている方向の攻撃の当たり判定に、プレイヤーの体が重なっているか
func is_player_in_attack_box() -> bool:
	var facing := -1.0 if facing_left else 1.0
	var offset := ENFORCER_ATTACK_BOX_OFFSET if rank == Rank.NORMAL else ATTACK_BOX_OFFSET
	var box := RectangleShape2D.new()
	box.size = ENFORCER_ATTACK_BOX_SIZE if rank == Rank.NORMAL else ATTACK_BOX_SIZE

	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = box
	query.collision_mask = CollisionLayers.PLAYER
	query.transform = Transform2D(0.0, global_position + Vector2(offset.x * facing, offset.y))
	query.exclude = [get_rid()]

	for result in get_world_2d().direct_space_state.intersect_shape(query):
		if result.collider is Player:
			return true
	return false
