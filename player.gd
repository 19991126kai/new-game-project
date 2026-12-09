class_name Player
extends CharacterBody2D

# 基本移動
const SPEED = 300.0
const JUMP_VELOCITY = -400.0
const GRAVITY = 980.0
const MOVE_SPEED_UPGRADE_MULTIPLIER = 1.1

var move_speed = SPEED
var facing_direction = 1

# ダッシュ
const DASH_SPEED = 850.0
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
const ATTACK_DURATION = 0.15
const ATTACK_COOLDOWN = 0.35
var attack_time = 0.0
var attack_cooldown_time = 0.0
var is_attacking = false
var attack_hit_done = false
const HIT_EFFECT_SCENE = preload("res://Scenes/HitEffect.tscn")

# 銃撃
const BULLET_SCENE = preload("res://Scenes/bullet.tscn")
const SHOOT_COOLDOWN = 0.25
var shoot_cooldown_time = 0.0

# マズルフラッシュ
const MUZZLE_FLASH_DURATION = 0.08
var muzzle_flash_time = 0.0

# クールダウン強化設定
const COOLDOWN_UPGRADE_MULTIPLIER = 0.9

# クールダウンの下限
const MIN_SHOOT_COOLDOWN = 0.1
const MIN_ATTACK_COOLDOWN = 0.2
const MIN_DASH_COOLDOWN = 0.2

# HP・無敵時間
var MAX_HP = 5
const INVINCIBLE_DURATION = 3.0
var hp = MAX_HP
var invincible_time = 0.0
var original_color: Color

@onready var attack_area = $AttackArea
@onready var attack_visual = $AttackArea/Polygon2D
@onready var muzzle_flash = $MuzzleFlash
@onready var player_sprite = $Sprite2D
@onready var run_sprite = $RunSprite
@onready var jump_sprite = $JumpSprite
@onready var dash_sprite = $DashSprite
@onready var attack_sprite = $AttackSprite
@onready var animation_player = $AnimationPlayer

# 強化によって変化するクールダウン
var shoot_cooldown = SHOOT_COOLDOWN
var attack_cooldown = ATTACK_COOLDOWN
var dash_cooldown = DASH_COOLDOWN

func _ready():
	add_to_group("player")
	original_color = player_sprite.modulate
	attack_visual.visible = false
	muzzle_flash.visible = false
	player_sprite.visible = true
	for sprite in [run_sprite, jump_sprite, dash_sprite, attack_sprite]:
		sprite.visible = false
		sprite.stop()
	attack_sprite.animation_finished.connect(_on_attack_animation_finished)
	animation_player.play("idle")

func _physics_process(delta):
	# タイマー更新
	dash_cooldown_time = max(dash_cooldown_time - delta, 0.0)
	attack_cooldown_time = max(attack_cooldown_time - delta, 0.0)
	shoot_cooldown_time = max(shoot_cooldown_time - delta, 0.0)
	muzzle_flash_time = max(muzzle_flash_time - delta, 0.0)
	if muzzle_flash_time <= 0.0:
		muzzle_flash.visible = false

	if invincible_time > 0.0:
		invincible_time = max(invincible_time - delta, 0.0)
		if invincible_time <= 0.0:
			set_character_color(original_color)

	var direction = Input.get_axis("move_left", "move_right")
	if direction != 0.0:
		facing_direction = int(sign(direction))

	# ダッシュ開始
	if Input.is_action_just_pressed("dash") and not is_dashing and dash_cooldown_time <= 0.0:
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
			velocity.y += GRAVITY * delta
		if Input.is_action_just_pressed("jump") and is_on_floor():
			velocity.y = JUMP_VELOCITY
		if direction != 0.0:
			velocity.x = direction * move_speed
		else:
			velocity.x = move_toward(velocity.x, 0.0, move_speed)

	move_and_slide()

	# 近接攻撃（判定は従来通り開始時に実行）
	attack_area.position.x = facing_direction * 40
	if Input.is_action_just_pressed("attack") and attack_cooldown_time <= 0.0:
		attack_time = ATTACK_DURATION
		attack_cooldown_time = attack_cooldown
		attack_visual.visible = true

		is_attacking = true
		attack_sprite.frame = 0
		attack_hit_done = false
		attack_sprite.play("attack")

	if attack_time > 0.0:
		attack_time = max(attack_time - delta, 0.0)
		if attack_time <= 0.0:
			attack_visual.visible = false

	# 銃撃
	if Input.is_action_just_pressed("shoot") and shoot_cooldown_time <= 0.0:
		shoot_cooldown_time = shoot_cooldown
		shoot_bullet()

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
		if animation_player.is_playing():
			animation_player.stop()
		return

	if is_dashing:
		show_only_sprite(dash_sprite)
		if animation_player.is_playing():
			animation_player.stop()
		return

	if not is_on_floor():
		show_only_sprite(jump_sprite)
		jump_sprite.stop()
		if velocity.y < -250.0:
			jump_sprite.frame = 2
		elif velocity.y < -80.0:
			jump_sprite.frame = 3
		elif velocity.y < 80.0:
			jump_sprite.frame = 4
		elif velocity.y < 250.0:
			jump_sprite.frame = 5
		else:
			jump_sprite.frame = 6
		if animation_player.is_playing():
			animation_player.stop()
		return

	if direction != 0.0:
		show_only_sprite(run_sprite)
		if not run_sprite.is_playing():
			run_sprite.play("run")
		if animation_player.is_playing():
			animation_player.stop()
		return

	show_only_sprite(player_sprite)
	if not animation_player.is_playing():
		animation_player.play("idle")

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
var melee_damage = 1
var bullet_damage = 1

func perform_attack():
	var attack_box = RectangleShape2D.new()
	attack_box.size = Vector2(50, 40)

	var attack_position = global_position + Vector2(
		facing_direction * 40, 0
	)

	var query = PhysicsShapeQueryParameters2D.new()
	query.shape = attack_box
	query.transform = Transform2D(0.0, attack_position)
	query.exclude = [get_rid()]

	var space = get_world_2d().direct_space_state
	var results = space.intersect_shape(query)

	for result in results:
		var body = result.collider

		if body.is_in_group("enemies"):
			if body.has_method("take_damage"):

				# ダメージを与える前に位置を保存
				var hit_position = body.global_position
				
				if body.has_method("apply_hitstop"):
					body.apply_hitstop()
					# 近接攻撃のノックバック
				if body.has_method("apply_knockback"):
					body.apply_knockback(
		global_position,
		600.0,
		0.18
	)
				# 敵にダメージ
				body.take_damage(melee_damage)
				# 近接攻撃のカメラシェイク
				$Camera2D.shake(5.0, 0.12)

				# ヒットエフェクトを生成
				var effect = HIT_EFFECT_SCENE.instantiate()
				effect.position = get_parent().to_local(hit_position)
				get_parent().add_child(effect)

func shoot_bullet():
	var bullet = BULLET_SCENE.instantiate()

	bullet.direction = facing_direction
	bullet.shooter_rid = get_rid()

	# プレイヤーの銃撃攻撃力を弾丸に引き継ぐ
	bullet.damage = bullet_damage

	get_parent().add_child(bullet)

	bullet.global_position = global_position + Vector2(
		facing_direction * 30, 12
	)

	muzzle_flash.position = Vector2(
		facing_direction * 30, 12
	)

	muzzle_flash.scale.x = facing_direction
	muzzle_flash.visible = true
	muzzle_flash_time = MUZZLE_FLASH_DURATION

func set_character_color(color: Color):
	player_sprite.modulate = color
	run_sprite.modulate = color
	jump_sprite.modulate = color
	dash_sprite.modulate = color
	attack_sprite.modulate = color

func take_damage(damage):
	if invincible_time > 0.0:
		return
	hp = max(hp - damage, 0)
	invincible_time = INVINCIBLE_DURATION
	set_character_color(Color.RED)
	print("プレイヤーの残りHP: ", hp)
	if hp <= 0:
		die()

func die():
	print("ゲームオーバー")
	set_physics_process(false)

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

func upgrade_max_hp():
	MAX_HP += 1
	hp = min(hp + 1, MAX_HP)

	print("耐久強化！ 最大HP：", MAX_HP, " 現在HP：", hp)
func upgrade_attack():
	melee_damage += 1
	bullet_damage += 1

	print("攻撃強化！")
	print("近接攻撃力：", melee_damage)
	print("銃撃攻撃力：", bullet_damage)

func upgrade_move_speed():
	move_speed *= MOVE_SPEED_UPGRADE_MULTIPLIER

	print("機動強化！")
	print("移動速度：", move_speed)


# 連射強化
func upgrade_shoot_speed():
	shoot_cooldown = max(
		shoot_cooldown * COOLDOWN_UPGRADE_MULTIPLIER,
		MIN_SHOOT_COOLDOWN
	)

# 近接高速化
func upgrade_attack_speed():
	attack_cooldown = max(
		attack_cooldown * COOLDOWN_UPGRADE_MULTIPLIER,
		MIN_ATTACK_COOLDOWN
	)

# ダッシュ強化
func upgrade_dash_speed():
	dash_cooldown = max(
		dash_cooldown * COOLDOWN_UPGRADE_MULTIPLIER,
		MIN_DASH_COOLDOWN
	)
