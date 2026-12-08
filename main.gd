
extends Node2D

# =========================
# ノード参照
# =========================

@onready var player = $Player
@onready var hp_bar = $HUD/HPBar
@onready var kill_label = $HUD/KillLabel
@onready var game_over_label = $HUD/GameOverLabel
@onready var retry_label = $HUD/RetryLabel

@onready var level_up_panel = $HUD/LevelUpPanel
@onready var upgrade_button_1 = $HUD/LevelUpPanel/VBoxContainer/UpgradeButton1
@onready var upgrade_button_2 = $HUD/LevelUpPanel/VBoxContainer/UpgradeButton2
@onready var upgrade_button_3 = $HUD/LevelUpPanel/VBoxContainer/UpgradeButton3

# =========================
# 敵の生成設定
# =========================

const ENEMY_SCENE = preload("res://Enemy.tscn")

const SPAWN_INTERVAL = 3.0
const MAX_ENEMIES = 5
const MIN_PLAYER_DISTANCE = 200.0
const MIN_ENEMY_DISTANCE = 120.0

var spawn_timer = 0.0
var kill_count = 0
var is_game_over = false
var is_selecting_upgrade = false

var spawn_positions = [
	Vector2(200, 414),
	Vector2(350, 414),
	Vector2(500, 414),
	Vector2(650, 414),
	Vector2(800, 414),
	Vector2(950, 414)
]


# =========================
# 強化候補
# =========================

const UPGRADE_CHOICE_COUNT = 3

const UPGRADE_POOL = [
	{"id": 1, "name": "攻撃強化"},
	{"id": 2, "name": "耐久強化"},
	{"id": 3, "name": "機動強化"},
	{"id": 4, "name": "連射強化"},
	{"id": 5, "name": "近接高速化"},
	{"id": 6, "name": "ダッシュ強化"}
]

var current_upgrades: Array = []

# =========================
# 経験値システム
# =========================

const EXP_PER_KILL = 10
const EXP_TO_LEVEL_UP = 100

var player_level = 1
var current_exp = 0
var exp_to_next_level = EXP_TO_LEVEL_UP

var exp_label: Label

# =========================
# 初期化
# =========================

func _ready():
	hp_bar.max_value = player.MAX_HP
	hp_bar.value = player.hp

	game_over_label.visible = false
	retry_label.visible = false
	level_up_panel.visible = false

	# 強化ボタンの接続
	upgrade_button_1.pressed.connect(
		func(): select_upgrade_slot(0)
	)

	upgrade_button_2.pressed.connect(
		func(): select_upgrade_slot(1)
	)

	upgrade_button_3.pressed.connect(
		func(): select_upgrade_slot(2)
	)

	create_exp_label()
	update_kill_label()
	update_exp_label()

	spawn_enemy()

# =========================
# 経験値表示
# =========================

func create_exp_label():
	exp_label = Label.new()
	exp_label.name = "ExpLabel"

	kill_label.add_sibling(exp_label)
	exp_label.position = kill_label.position + Vector2(0, 30)

	exp_label.add_theme_font_size_override(
		"font_size", 18
	)


func update_exp_label():
	exp_label.text = (
		"LV." + str(player_level)
		+ "  EXP: "
		+ str(current_exp)
		+ " / "
		+ str(exp_to_next_level)
	)

# =========================
# 毎フレームの処理
# =========================

func _process(delta):
	hp_bar.value = player.hp

	if is_game_over or is_selecting_upgrade:
		return

	if player.hp <= 0:
		game_over()
		return

	spawn_timer += delta

	if spawn_timer >= SPAWN_INTERVAL:
		spawn_timer = 0.0
		spawn_enemy()

# =========================
# 経験値獲得
# =========================

func gain_exp(amount):
	if is_game_over:
		return

	current_exp += amount

	while current_exp >= exp_to_next_level:
		current_exp -= exp_to_next_level
		player_level += 1

		print("レベルアップ！ LV.", player_level)
		show_level_up_panel()

	update_exp_label()

	print(
		"経験値獲得：+", amount,
		"  現在EXP：", current_exp
	)

# =========================
# レベルアップ画面
# =========================

func show_level_up_panel():
	is_selecting_upgrade = true

	# 強化候補をランダム抽選
	generate_upgrade_choices()

	level_up_panel.visible = true

	# プレイヤーを停止
	player.set_physics_process(false)
	player.velocity = Vector2.ZERO

	# 敵を停止
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(enemy):
			enemy.set_physics_process(false)
			enemy.velocity = Vector2.ZERO

	print("強化選択画面を表示")

# =========================
# ゲームオーバー
# =========================

func game_over():
	if is_game_over:
		return

	is_game_over = true

	game_over_label.visible = true
	retry_label.visible = true

	for enemy in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(enemy):
			enemy.set_physics_process(false)
			enemy.velocity = Vector2.ZERO

	player.set_physics_process(false)
	player.velocity = Vector2.ZERO

	print("ゲームオーバー")

# =========================
# リトライ
# =========================

func _unhandled_key_input(event):
	if not is_game_over:
		return

	if event is InputEventKey:
		if event.pressed and not event.echo:
			if event.keycode == KEY_R:
				get_tree().reload_current_scene()

# =========================
# HUD更新
# =========================

func update_kill_label():
	kill_label.text = "撃破数：" + str(kill_count)


func on_enemy_defeated():
	kill_count += 1
	update_kill_label()

	gain_exp(EXP_PER_KILL)

# =========================
# 敵の生成
# =========================

func spawn_enemy():
	var enemies = get_tree().get_nodes_in_group("enemies")

	if enemies.size() >= MAX_ENEMIES:
		return

	var safe_positions = []

	for spawn_pos in spawn_positions:
		var player_distance = spawn_pos.distance_to(
			player.global_position
		)

		if player_distance < MIN_PLAYER_DISTANCE:
			continue

		var is_safe = true

		for enemy in enemies:
			if not is_instance_valid(enemy):
				continue

			var enemy_distance = spawn_pos.distance_to(
				enemy.global_position
			)

			if enemy_distance < MIN_ENEMY_DISTANCE:
				is_safe = false
				break

		if is_safe:
			safe_positions.append(spawn_pos)

	if safe_positions.is_empty():
		return

	var spawn_pos = safe_positions.pick_random()

	var enemy = ENEMY_SCENE.instantiate()
	enemy.defeated.connect(on_enemy_defeated)

	add_child(enemy)
	enemy.global_position = spawn_pos
	

func select_upgrade(upgrade_id: int):
	if not is_selecting_upgrade:
		return

	match upgrade_id:
		1:
			player.upgrade_attack()
			print("攻撃強化を選択")

		2:
			player.upgrade_max_hp()
			hp_bar.max_value = player.MAX_HP
			hp_bar.value = player.hp
			print("耐久強化を選択")

		3:
			player.upgrade_move_speed()
			print("機動強化を選択")

		4:
			player.upgrade_shoot_speed()

		5:
			player.upgrade_attack_speed()

		6:
			player.upgrade_dash_speed()

		_:
			return

	resume_game()



func resume_game():
	is_selecting_upgrade = false
	level_up_panel.visible = false

	if is_game_over:
		return

	player.set_physics_process(true)

	for enemy in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(enemy) and not enemy.is_dying:
			enemy.set_physics_process(true)

	print("ゲーム再開")

# =========================
# 強化候補のランダム抽選
# =========================

func generate_upgrade_choices():
	var pool = UPGRADE_POOL.duplicate()

	# 候補の順番をランダムにする
	pool.shuffle()

	# 先頭から3種類を取得
	current_upgrades = pool.slice(0, UPGRADE_CHOICE_COUNT)

	# ボタンの表示を更新
	upgrade_button_1.text = current_upgrades[0]["name"]
	upgrade_button_2.text = current_upgrades[1]["name"]
	upgrade_button_3.text = current_upgrades[2]["name"]


# 選択されたボタンから強化IDを取得
func select_upgrade_slot(slot_index: int):
	if not is_selecting_upgrade:
		return

	if slot_index < 0 or slot_index >= current_upgrades.size():
		return

	var upgrade_id = current_upgrades[slot_index]["id"]

	select_upgrade(upgrade_id)
