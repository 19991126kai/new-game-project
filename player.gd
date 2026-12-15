class_name Player
extends CharacterBody2D

## HP か最大 HP が変わったとき
signal hp_changed(hp: int, max_hp: int)
## HP が 0 になったとき
signal died
## ダメージを受けたとき。[param amount] は受けたダメージ
signal damaged(amount: int)

# 基本移動
## 左右に走る速さ（ピクセル/秒）
const SPEED: float = 530.0
## ジャンプした瞬間の上向きの速さ（ピクセル/秒）。最高で約 160px（5 マス）跳べる
const JUMP_VELOCITY: float = -865.0
## 上っているときの重力（ピクセル/秒²）。約 0.37 秒で最高点に着く
const GRAVITY: float = 2340.0
## 落ちているときの重力（ピクセル/秒²）。上りより強くして、ふわっと浮かずにすっと落ちるようにする
const FALL_GRAVITY: float = 3270.0
## 落ちる速さの上限（ピクセル/秒）。高いところから落ちても速くなりすぎないように
const MAX_FALL_SPEED: float = 1100.0
## ジャンプの絵のコマを切り替える縦の速さの目安（ピクセル/秒）。上昇中・頂点付近・落下中で絵を変える
const JUMP_FRAME_FAST_SPEED: float = 400.0
const JUMP_FRAME_SLOW_SPEED: float = 130.0

var facing_direction = 1

# ダッシュ
const DASH_SPEED = 850.0
## 敵とこの横の距離より近いと、押し離される（ピクセル）
const ENEMY_PUSH_DISTANCE: float = 52.0
## 敵に押し離される速さの最大（ピクセル/秒）。走る速さよりずっと小さいので、歩けば押し分けて進める。ダッシュ中は押されない
const ENEMY_PUSH_SPEED: float = 120.0
## 縦の距離がこれより離れている敵からは押されない（ピクセル）
const ENEMY_PUSH_HEIGHT: float = 60.0
const DASH_DURATION = 0.15
const DASH_COOLDOWN = 0.5
var dash_time = 0.0
var dash_cooldown_time = 0.0
var is_dashing = false

# ダッシュ残像
const AFTERIMAGE_INTERVAL = 0.035
const AFTERIMAGE_LIFETIME = 0.18
var afterimage_timer = 0.0

# 近接攻撃
const ATTACK_COOLDOWN = 0.35
var attack_cooldown_time = 0.0
var is_attacking = false
var attack_hit_done = false
## 近接攻撃の当たり判定の大きさ（ピクセル）。斬撃の絵（青い弧）の前半分に合わせてある
const ATTACK_BOX_SIZE := Vector2(75, 94)
## 近接攻撃の当たり判定の中心の位置（体の中心から。x は向いている方向へ、y はマイナスで上）
const ATTACK_BOX_OFFSET := Vector2(50, -75)
## 近接攻撃で敵を押し返す速さ（ピクセル/秒）と時間（秒）
const MELEE_KNOCKBACK_SPEED: float = 600.0
const MELEE_KNOCKBACK_DURATION: float = 0.18
## 近接攻撃が当たったときのカメラの揺れの強さと時間（秒）
const MELEE_SHAKE_STRENGTH: float = 10.0
const MELEE_SHAKE_DURATION: float = 0.12

# 銃撃
const BULLET_SCENE = preload("res://Scenes/bullet.tscn")
const SHOOT_COOLDOWN = 0.25
## 弾とマズルフラッシュを出す位置（体の中心から。x は向いている方向へ、y はマイナスで上）。手の高さに合わせてある
const MUZZLE_OFFSET := Vector2(30, -68)
## 弾が当たったときのカメラの揺れの強さと時間（秒）
const BULLET_SHAKE_STRENGTH: float = 4.0
const BULLET_SHAKE_DURATION: float = 0.08
var shoot_cooldown_time = 0.0

# 攻撃中の動き

## 攻撃ごとに、出している間も動けるかどうか（スキルなしのとき）。
## false の攻撃を出している間は、左右の移動・ジャンプ・ダッシュ・振り向きができない。空中で出したときは横の勢いのまま落ちる。
## スキルの movable_attacks に入っている攻撃は、ここが false でも動ける
const BASE_MOVABLE_ATTACKS := {
	AttackType.Type.SLASH: false,
	AttackType.Type.SHOOT: false,
}
## 射撃したあと止まる時間（秒）。近接攻撃はアニメーションが終わるまで止まる
const SHOOT_LOCK_DURATION: float = 0.15
var shoot_lock_time: float = 0.0

# マズルフラッシュ
const MUZZLE_FLASH_DURATION = 0.08
var muzzle_flash_time = 0.0

# クールダウンの下限（スキルでこれより短くはならない）
const MIN_SHOOT_COOLDOWN = 0.1
const MIN_ATTACK_COOLDOWN = 0.2
const MIN_DASH_COOLDOWN = 0.2

# HP・無敵時間
## スキルなしのときの最大 HP
const BASE_MAX_HP: int = 500
const INVINCIBLE_DURATION = 3.0
## ダメージを受けたときのカメラの揺れの強さと時間（秒）。攻撃を当てたときより少し強く長くして、食らった感じを出す
const DAMAGED_SHAKE_STRENGTH: float = 16.0
const DAMAGED_SHAKE_DURATION: float = 0.2
var invincible_time = 0.0
var original_color: Color

@onready var attack_visual = $AttackArea/Polygon2D
@onready var muzzle_flash = $MuzzleFlash
@onready var player_sprite = $Sprite2D
@onready var run_sprite = $RunSprite
@onready var jump_sprite = $JumpSprite
@onready var dash_sprite = $DashSprite
@onready var attack_sprite = $AttackSprite

# スキル

## スキルなしのときの斬撃と射撃の攻撃力。当たったときのダメージは、この前後でばらつく（Damage.roll）
const BASE_SLASH_ATTACK: int = 100
const BASE_SHOOT_ATTACK: int = 100
## スキルなしのときの防御力。受けるダメージを減らす（Damage.roll）
const BASE_DEFENSE: int = 0
## スキルなしのときの会心率（0〜1）と、会心のときにダメージへ掛ける倍率
const BASE_CRITICAL_RATE: float = 0.05
const BASE_CRITICAL_DAMAGE: float = 1.5

## 取ったスキル。同じスキルを重ねて取ると、同じものが複数入る
var skills: Array[Skill] = []
## 発動中の一時的な能力アップ。1 つが { "modifiers": Array[StatModifier], "time_left": 残り秒数 }
var buffs: Array[Dictionary] = []

# スキルを反映した能力値（recalculate_stats() で計算し直す）
var max_hp: int = BASE_MAX_HP
var hp: int = BASE_MAX_HP
var move_speed: float = SPEED
var slash_attack: int = BASE_SLASH_ATTACK
var shoot_attack: int = BASE_SHOOT_ATTACK
var defense: int = BASE_DEFENSE
var critical_rate: float = BASE_CRITICAL_RATE
var critical_damage: float = BASE_CRITICAL_DAMAGE
var shoot_cooldown: float = SHOOT_COOLDOWN
var attack_cooldown: float = ATTACK_COOLDOWN
var dash_cooldown: float = DASH_COOLDOWN


func _ready():
	add_to_group("player")
	# 敵とは体でぶつからない（すり抜ける）。地形にだけ当たる
	collision_layer = CollisionLayers.PLAYER
	collision_mask = CollisionLayers.SOLID | CollisionLayers.ONE_WAY
	original_color = player_sprite.modulate
	attack_visual.visible = false
	muzzle_flash.visible = false
	player_sprite.visible = true
	for sprite in [run_sprite, jump_sprite, dash_sprite, attack_sprite]:
		sprite.visible = false
		sprite.stop()
	attack_sprite.animation_finished.connect(_on_attack_animation_finished)
func _physics_process(delta):
	# タイマー更新
	dash_cooldown_time = max(dash_cooldown_time - delta, 0.0)
	attack_cooldown_time = max(attack_cooldown_time - delta, 0.0)
	shoot_cooldown_time = max(shoot_cooldown_time - delta, 0.0)
	shoot_lock_time = maxf(shoot_lock_time - delta, 0.0)
	update_buffs(delta)
	muzzle_flash_time = max(muzzle_flash_time - delta, 0.0)
	if muzzle_flash_time <= 0.0:
		muzzle_flash.visible = false

	if invincible_time > 0.0:
		invincible_time = max(invincible_time - delta, 0.0)
		if invincible_time <= 0.0:
			set_character_color(original_color)

	var input_direction := Input.get_axis("move_left", "move_right")
	if input_direction != 0.0 and not is_movement_locked():
		facing_direction = int(sign(input_direction))

	# 攻撃の開始は移動より先に行い、押したそのフレームから動けなくする
	# 近接攻撃（当たり判定はアニメーションの途中で perform_attack() が出す）
	if Input.is_action_just_pressed("attack") and attack_cooldown_time <= 0.0:
		attack_cooldown_time = attack_cooldown
		is_attacking = true
		attack_sprite.frame = 0
		attack_hit_done = false
		attack_sprite.play("attack")

	# 銃撃
	if Input.is_action_just_pressed("shoot") and shoot_cooldown_time <= 0.0:
		shoot_cooldown_time = shoot_cooldown
		shoot_lock_time = SHOOT_LOCK_DURATION
		shoot_bullet()

	# 動けない攻撃を出している間は、移動の入力を受け付けない
	var is_locked := is_movement_locked()
	var direction := 0.0 if is_locked else input_direction

	# ダッシュ開始
	if Input.is_action_just_pressed("dash") and not is_locked and not is_dashing and dash_cooldown_time <= 0.0:
		is_dashing = true
		dash_time = DASH_DURATION
		dash_cooldown_time = dash_cooldown
		afterimage_timer = 0.0
		dash_sprite.frame = 0
		dash_sprite.play("dash")

	# 移動
	if is_dashing:
		dash_time -= delta
		velocity.x = facing_direction * DASH_SPEED
		velocity.y = 0.0
		if dash_time <= 0.0:
			is_dashing = false
	else:
		if not is_on_floor():
			var gravity := GRAVITY if velocity.y < 0.0 else FALL_GRAVITY
			velocity.y = minf(velocity.y + gravity * delta, MAX_FALL_SPEED)
		if Input.is_action_just_pressed("jump") and is_on_floor() and not is_locked:
			velocity.y = JUMP_VELOCITY
		if is_locked:
			# 地上ではその場で止まり、空中では横の勢いのまま落ちる
			if is_on_floor():
				velocity.x = 0.0
		elif direction != 0.0:
			velocity.x = direction * move_speed
		else:
			velocity.x = move_toward(velocity.x, 0.0, move_speed)
		# 敵と重なっていたら、左右に少しずつ押し離す（敵とは体でぶつからないので）
		var enemies := get_tree().get_nodes_in_group("enemies")
		velocity.x += SoftPush.get_speed(self, enemies, ENEMY_PUSH_DISTANCE, ENEMY_PUSH_HEIGHT, ENEMY_PUSH_SPEED)

	move_and_slide()

	# このフレームの状態を反映して表示を切り替える
	update_animation(direction)
	# 6コマ目（インデックス5）で攻撃判定
	if attack_sprite.is_playing():
		if attack_sprite.frame >= 5 and not attack_hit_done:
			perform_attack()
			attack_hit_done = true

	# ダッシュ残像（攻撃アニメーション表示中は生成しない）
	if is_dashing and dash_sprite.visible:
		afterimage_timer -= delta
		if afterimage_timer <= 0.0:
			create_afterimage()
			afterimage_timer = AFTERIMAGE_INTERVAL
	else:
		afterimage_timer = 0.0

## 出している間は動けない攻撃の最中か
func is_movement_locked() -> bool:
	if is_attacking and not can_move_while(AttackType.Type.SLASH):
		return true
	if shoot_lock_time > 0.0 and not can_move_while(AttackType.Type.SHOOT):
		return true
	return false


## [param attack] を出している間も動けるか。攻撃ごとの設定（[constant BASE_MOVABLE_ATTACKS]）か、
## 取ったスキルで動けるようになっていれば true
func can_move_while(attack: AttackType.Type) -> bool:
	if BASE_MOVABLE_ATTACKS[attack]:
		return true
	for skill in skills:
		if attack in skill.movable_attacks:
			return true
	return false


func update_animation(direction):
	var face_left = facing_direction < 0
	player_sprite.flip_h = face_left
	run_sprite.flip_h = face_left
	jump_sprite.flip_h = face_left
	dash_sprite.flip_h = face_left
	attack_sprite.flip_h = face_left

	# 攻撃が終わった場合、必ず通常表示に戻す
	if is_attacking and not attack_sprite.is_playing():
		is_attacking = false

	if is_attacking:
		show_only_sprite(attack_sprite)
		return

	if is_dashing:
		show_only_sprite(dash_sprite)
		return

	if not is_on_floor():
		show_only_sprite(jump_sprite)
		jump_sprite.stop()
		if velocity.y < -JUMP_FRAME_FAST_SPEED:
			jump_sprite.frame = 2
		elif velocity.y < -JUMP_FRAME_SLOW_SPEED:
			jump_sprite.frame = 3
		elif velocity.y < JUMP_FRAME_SLOW_SPEED:
			jump_sprite.frame = 4
		elif velocity.y < JUMP_FRAME_FAST_SPEED:
			jump_sprite.frame = 5
		else:
			jump_sprite.frame = 6
		return

	if direction != 0.0:
		show_only_sprite(run_sprite)
		if not run_sprite.is_playing():
			run_sprite.play("run")
		return

	show_only_sprite(player_sprite)

func show_only_sprite(selected):
	player_sprite.visible = selected == player_sprite
	run_sprite.visible = selected == run_sprite
	jump_sprite.visible = selected == jump_sprite
	dash_sprite.visible = selected == dash_sprite
	attack_sprite.visible = selected == attack_sprite
	if selected != run_sprite:
		run_sprite.stop()
	if selected != jump_sprite:
		jump_sprite.stop()

func _on_attack_animation_finished():
	is_attacking = false
	attack_sprite.visible = false
	attack_sprite.stop()

func perform_attack():
	var attack_box = RectangleShape2D.new()
	attack_box.size = ATTACK_BOX_SIZE

	var attack_position = global_position + Vector2(facing_direction * ATTACK_BOX_OFFSET.x, ATTACK_BOX_OFFSET.y)

	var query = PhysicsShapeQueryParameters2D.new()
	query.shape = attack_box
	query.transform = Transform2D(0.0, attack_position)
	query.exclude = [get_rid()]

	var space = get_world_2d().direct_space_state
	var results = space.intersect_shape(query)

	for result in results:
		var body: Object = result.collider
		if body is Enemy:
			var critical_multiplier := Damage.roll_critical(critical_rate, critical_damage)
			body.receive_hit(slash_attack, global_position, body.global_position, MELEE_KNOCKBACK_SPEED, MELEE_KNOCKBACK_DURATION, critical_multiplier)
			$Camera2D.shake(MELEE_SHAKE_STRENGTH, MELEE_SHAKE_DURATION)

func shoot_bullet():
	var bullet = BULLET_SCENE.instantiate()

	bullet.direction = facing_direction
	bullet.shooter_rid = get_rid()
	bullet.hit_landed.connect(_on_bullet_hit_landed)

	# 射撃の攻撃力と、会心かどうか（撃った時点で決める）を弾に渡す
	bullet.attack_power = shoot_attack
	bullet.critical_multiplier = Damage.roll_critical(critical_rate, critical_damage)

	get_parent().add_child(bullet)

	var muzzle_position := Vector2(facing_direction * MUZZLE_OFFSET.x, MUZZLE_OFFSET.y)
	bullet.global_position = global_position + muzzle_position
	muzzle_flash.position = muzzle_position

	muzzle_flash.scale.x = facing_direction
	muzzle_flash.visible = true
	muzzle_flash_time = MUZZLE_FLASH_DURATION

func _on_bullet_hit_landed() -> void:
	$Camera2D.shake(BULLET_SHAKE_STRENGTH, BULLET_SHAKE_DURATION)

func set_character_color(color: Color):
	player_sprite.modulate = color
	run_sprite.modulate = color
	jump_sprite.modulate = color
	dash_sprite.modulate = color
	attack_sprite.modulate = color

## 敵の攻撃が当たったときに呼ぶ。[param attack_power] は敵の攻撃力で、自分の防御力で減らしてからダメージを受ける
func receive_attack(attack_power: int) -> void:
	take_damage(Damage.roll(attack_power, defense))


## [param damage] だけ HP を減らす。無敵時間中は何もしない
func take_damage(damage: int) -> void:
	if invincible_time > 0.0:
		return
	hp = max(hp - damage, 0)
	invincible_time = INVINCIBLE_DURATION
	set_character_color(Color.RED)
	$Camera2D.shake(DAMAGED_SHAKE_STRENGTH, DAMAGED_SHAKE_DURATION)
	damaged.emit(damage)
	hp_changed.emit(hp, max_hp)
	if hp <= 0:
		die()
		return
	activate_triggered_effects(TriggeredEffect.Trigger.PLAYER_DAMAGED, global_position)

func die():
	set_physics_process(false)
	died.emit()

func create_afterimage():
	var texture = dash_sprite.sprite_frames.get_frame_texture("dash", dash_sprite.frame)
	if texture == null:
		return
	var ghost = Sprite2D.new()
	get_parent().add_child(ghost)
	ghost.texture = texture
	ghost.global_transform = dash_sprite.global_transform
	ghost.flip_h = dash_sprite.flip_h
	ghost.centered = dash_sprite.centered
	ghost.offset = dash_sprite.offset
	ghost.modulate = Color(0.3, 0.8, 1.0, 0.45)
	ghost.z_index = -1
	var tween = get_tree().create_tween()
	tween.tween_property(ghost, "modulate:a", 0.0, AFTERIMAGE_LIFETIME)
	tween.tween_callback(ghost.queue_free)

# スキル

## スキルを 1 つ取る。能力値を計算し直し、最大 HP が増えたぶんは HP も回復する
func add_skill(skill: Skill) -> void:
	skills.append(skill)
	var old_max_hp := max_hp
	recalculate_stats()
	if max_hp > old_max_hp:
		hp += max_hp - old_max_hp
	hp = mini(hp, max_hp)
	hp_changed.emit(hp, max_hp)


## 敵が倒れたときに呼ぶ。[param position] は倒れた敵の体の中心
func on_enemy_killed(position: Vector2) -> void:
	activate_triggered_effects(TriggeredEffect.Trigger.ENEMY_KILLED, position)


## 取ったスキルのうち、きっかけが [param trigger] の効果を全部発動する
func activate_triggered_effects(trigger: TriggeredEffect.Trigger, position: Vector2) -> void:
	for skill in skills:
		for effect in skill.triggered_effects:
			if effect.trigger == trigger:
				effect.activate(self, position)


## 一時的な能力アップを足す。[param duration] 秒たつと消える
func add_buff(modifiers: Array[StatModifier], duration: float) -> void:
	buffs.append({"modifiers": modifiers, "time_left": duration})
	recalculate_stats()


func update_buffs(delta: float) -> void:
	if buffs.is_empty():
		return
	var expired := false
	for i in range(buffs.size() - 1, -1, -1):
		buffs[i].time_left -= delta
		if buffs[i].time_left <= 0.0:
			buffs.remove_at(i)
			expired = true
	if expired:
		recalculate_stats()


func recalculate_stats() -> void:
	max_hp = roundi(calc_stat(StatModifier.Stat.MAX_HP, BASE_MAX_HP))
	slash_attack = roundi(calc_stat(StatModifier.Stat.SLASH_ATTACK, BASE_SLASH_ATTACK))
	shoot_attack = roundi(calc_stat(StatModifier.Stat.SHOOT_ATTACK, BASE_SHOOT_ATTACK))
	defense = roundi(calc_stat(StatModifier.Stat.DEFENSE, BASE_DEFENSE))
	critical_rate = clampf(calc_stat(StatModifier.Stat.CRITICAL_RATE, BASE_CRITICAL_RATE), 0.0, 1.0)
	critical_damage = calc_stat(StatModifier.Stat.CRITICAL_DAMAGE, BASE_CRITICAL_DAMAGE)
	move_speed = calc_stat(StatModifier.Stat.MOVE_SPEED, SPEED)
	attack_cooldown = maxf(calc_stat(StatModifier.Stat.ATTACK_COOLDOWN, ATTACK_COOLDOWN), MIN_ATTACK_COOLDOWN)
	shoot_cooldown = maxf(calc_stat(StatModifier.Stat.SHOOT_COOLDOWN, SHOOT_COOLDOWN), MIN_SHOOT_COOLDOWN)
	dash_cooldown = maxf(calc_stat(StatModifier.Stat.DASH_COOLDOWN, DASH_COOLDOWN), MIN_DASH_COOLDOWN)


## 元の値 [param base] に、取ったスキルと発動中の能力アップの効果をかけた値。足し算を先に、掛け算をあとにする
func calc_stat(target: StatModifier.Stat, base: float) -> float:
	var added := 0.0
	var multiplier := 1.0
	for modifier in get_active_modifiers():
		if modifier.stat != target:
			continue
		match modifier.operation:
			StatModifier.Operation.ADD:
				added += modifier.value
			StatModifier.Operation.MULTIPLY:
				multiplier *= modifier.value
	return (base + added) * multiplier


## 今効いている能力値の変化を全部集める（スキルのぶんと、発動中の能力アップのぶん）
func get_active_modifiers() -> Array[StatModifier]:
	var result: Array[StatModifier] = []
	for skill in skills:
		result.append_array(skill.modifiers)
	for buff in buffs:
		result.append_array(buff.modifiers)
	return result
