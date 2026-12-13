class_name Room
extends Node2D
## 1 部屋分のシーンに付けるスクリプト。
## 敵を出現位置（EnemySpawns の Marker2D）から出し、全滅させたら出口（Exits の RoomExit）を開く。

## 部屋の敵を 1 体倒すたびに出す。[param position] は倒れた敵の体の中心
signal enemy_defeated(position: Vector2)
## 部屋の敵がダメージを受けるたびに出す。[param amount] は受けたダメージ、[param position] は敵の体の中心
signal enemy_damaged(amount: int, position: Vector2)
## プレイヤーが開いた出口に入ったときに出す。[param exit] は入った出口
signal exit_entered(exit: RoomExit)
## 通常の戦闘部屋の敵を全滅させたときに出す（仮ボスの部屋では出さない）。
## [param drop_position] は最後に倒れた敵の足元。クリア報酬を出す位置に使う
signal cleared(drop_position: Vector2)

const ENEMY_SCENE: PackedScene = preload("res://Enemy.tscn")

## 強いルートから入ったときの、敵の数の倍率
const HARD_ROUTE_ENEMY_MULTIPLIER: float = 1.5

## この部屋で出す敵の合計数
@export var enemy_count: int = 5
## 同時に出ている敵の上限
@export var max_alive_enemies: int = 3
## 敵を出す間隔（秒）
@export var spawn_interval: float = 2.0
## プレイヤーからこの距離より近い出現位置は使わない
@export var min_player_distance: float = 200.0
## 他の敵からこの距離より近い出現位置は使わない
@export var min_enemy_distance: float = 120.0

var player: Node2D
var enemies_to_spawn: int = 0
var alive_enemies: Array[Enemy] = []
var spawn_timer: float = 0.0
var is_cleared: bool = false
var is_boss_room: bool = false
var last_defeated_position: Vector2

@onready var player_start: Marker2D = $PlayerStart
@onready var enemy_spawns: Node2D = $EnemySpawns
@onready var exits: Node2D = $Exits
@onready var tiles: TileMapLayer = $Tiles


func _ready() -> void:
	for exit: RoomExit in exits.get_children():
		exit.entered.connect(_on_exit_entered.bind(exit))


func _physics_process(delta: float) -> void:
	if is_cleared or player == null or enemies_to_spawn <= 0:
		return

	spawn_timer -= delta
	if spawn_timer <= 0.0:
		spawn_timer = spawn_interval
		try_spawn_enemy()


## 部屋を始める。[param target_player] は敵が狙うプレイヤー。
## [param boss_encounter] が true なら仮ボス 1 体を出す。通常の戦闘部屋では
## [param is_hard_route] が true のときに敵を増やす。
func start(target_player: Node2D, is_hard_route: bool, boss_encounter: bool) -> void:
	player = target_player
	is_boss_room = boss_encounter
	enemies_to_spawn = enemy_count
	if is_boss_room:
		enemies_to_spawn = 1
		exits.hide()
	elif is_hard_route:
		enemies_to_spawn = ceili(enemy_count * HARD_ROUTE_ENEMY_MULTIPLIER)
	spawn_timer = 0.0

	if enemies_to_spawn <= 0:
		clear()


## プレイヤーを置く位置
func get_player_start_position() -> Vector2:
	return player_start.global_position


## 出口の位置（ワールド座標）
func get_exit_positions() -> Array[Vector2]:
	var result: Array[Vector2] = []
	for exit: RoomExit in exits.get_children():
		result.append(exit.global_position)
	return result


## カメラが映してよい範囲（タイルを塗ってある範囲。ワールド座標）
func get_camera_limits() -> Rect2:
	var used := tiles.get_used_rect()
	var tile_size := Vector2(tiles.tile_set.tile_size)
	var top_left := tiles.to_global(Vector2(used.position) * tile_size)
	return Rect2(top_left, Vector2(used.size) * tile_size)


func try_spawn_enemy() -> void:
	if alive_enemies.size() >= max_alive_enemies:
		return

	var safe_positions: Array[Vector2] = []
	for spawn_point: Marker2D in enemy_spawns.get_children():
		if is_safe_spawn_position(spawn_point.global_position):
			safe_positions.append(spawn_point.global_position)

	if safe_positions.is_empty():
		return

	var enemy: Enemy = ENEMY_SCENE.instantiate()
	if is_boss_room:
		enemy.configure_as_boss()
	enemy.defeated.connect(_on_enemy_defeated.bind(enemy))
	enemy.damaged.connect(enemy_damaged.emit)
	add_child(enemy)
	enemy.global_position = safe_positions.pick_random()

	alive_enemies.append(enemy)
	enemies_to_spawn -= 1


func is_safe_spawn_position(spawn_position: Vector2) -> bool:
	if spawn_position.distance_to(player.global_position) < min_player_distance:
		return false

	for enemy in alive_enemies:
		if spawn_position.distance_to(enemy.global_position) < min_enemy_distance:
			return false

	return true


func clear() -> void:
	is_cleared = true
	if is_boss_room:
		return
	cleared.emit(last_defeated_position)
	for exit: RoomExit in exits.get_children():
		exit.open()


func _on_enemy_defeated(enemy: Enemy) -> void:
	alive_enemies.erase(enemy)
	last_defeated_position = enemy.global_position
	enemy_defeated.emit(enemy.get_body_center())

	if enemies_to_spawn <= 0 and alive_enemies.is_empty():
		clear()


func _on_exit_entered(exit: RoomExit) -> void:
	exit_entered.emit(exit)
