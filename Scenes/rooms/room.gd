class_name Room
extends Node2D
## 1 部屋分のシーンに付けるスクリプト。
## 敵はウェーブ（EnemySpawns の下の Node2D。スタートから奥へ順に並べる）ごとに出す。
## ウェーブの中には、始まる地点の目印（[constant TRIGGER_NAME] という名前の Marker2D）を 1 つと、
## 出現位置（それ以外の Marker2D）を置く。1 つ前のウェーブを倒しきったあと、
## プレイヤーが目印の x を越えると、そのウェーブの敵が一度に出る。
## 出現位置は目印より後ろに置いてもよい（前後から出て囲まれる）。敵は画面の中に現れてもよい。
## 出現位置は 1 回きりで、その場に立ち止まっていても新しい敵は出ない。
## 最後のウェーブを倒しきったら出口（Exits の RoomExit）を開く。

## 部屋の敵を 1 体倒すたびに出す。[param position] は倒れた敵の体の中心
signal enemy_defeated(position: Vector2)
## 部屋の敵がダメージを受けるたびに出す。[param amount] は受けたダメージ、[param position] は敵の体の中心、
## [param is_critical] は会心だったか
signal enemy_damaged(amount: int, position: Vector2, is_critical: bool)
## プレイヤーが開いた出口に入ったときに出す。[param exit] は入った出口
signal exit_entered(exit: RoomExit)
## 通常の戦闘部屋の敵を全滅させたときに出す（仮ボスの部屋では出さない）。
## [param drop_position] は最後に倒れた敵の足元。クリア報酬を出す位置に使う
signal cleared(drop_position: Vector2)

const ENEMY_SCENE: PackedScene = preload("res://Enemy.tscn")

## 強いルートから入ったときの、ウェーブごとの敵の数の倍率
const HARD_ROUTE_ENEMY_MULTIPLIER: float = 1.5
## 1 つの出現位置から 2 体以上出すときに、横にずらす間隔（ピクセル）
const EXTRA_ENEMY_SPACING: float = 70.0
## ウェーブが始まる地点の目印にする Marker2D の名前。ウェーブごとに 1 つ置く
const TRIGGER_NAME: StringName = &"Trigger"

var player: Node2D
var is_hard_route: bool = false
var alive_enemies: Array[Enemy] = []
## 次に始めるウェーブの番号。全部終わったらウェーブの数と同じになる
var next_wave_index: int = 0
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


func _physics_process(_delta: float) -> void:
	if is_cleared or is_boss_room or player == null or not alive_enemies.is_empty():
		return
	if next_wave_index >= enemy_spawns.get_child_count():
		return
	if has_player_reached_wave(enemy_spawns.get_child(next_wave_index)):
		start_next_wave()


## 部屋を始める。[param target_player] は敵が狙うプレイヤー。
## [param boss_encounter] が true なら（ボス部屋 room_boss.tscn）、最初のウェーブの最初の出現位置に仮ボス 1 体だけを出す。
## 通常の戦闘部屋では、[param hard_route] が true のときに敵を増やし、最後のウェーブに中ボスを入れる。
func start(target_player: Node2D, hard_route: bool, boss_encounter: bool) -> void:
	player = target_player
	is_hard_route = hard_route
	is_boss_room = boss_encounter
	next_wave_index = 0

	if is_boss_room:
		exits.hide()
		var first_spawn: Marker2D = get_spawn_points(enemy_spawns.get_child(0))[0]
		spawn_enemy(first_spawn.global_position, Enemy.Rank.BOSS)
	elif enemy_spawns.get_child_count() == 0:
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


func has_player_reached_wave(wave: Node) -> bool:
	var trigger: Marker2D = wave.get_node(NodePath(TRIGGER_NAME))
	return player.global_position.x >= trigger.global_position.x


## ウェーブの出現位置（始まる地点の目印を除いた Marker2D）
func get_spawn_points(wave: Node) -> Array[Marker2D]:
	var result: Array[Marker2D] = []
	for child in wave.get_children():
		if child is Marker2D and child.name != TRIGGER_NAME:
			result.append(child)
	return result


## 次のウェーブの敵を出す。強いルートでは数を増やし、最後のウェーブには中ボスを入れる
func start_next_wave() -> void:
	var spawn_points := get_spawn_points(enemy_spawns.get_child(next_wave_index))
	var is_last_wave := next_wave_index == enemy_spawns.get_child_count() - 1
	next_wave_index += 1

	var count := spawn_points.size()
	if is_hard_route:
		count = ceili(count * HARD_ROUTE_ENEMY_MULTIPLIER)
	for i in count:
		var spawn_point: Marker2D = spawn_points[i % spawn_points.size()]
		var offset := Vector2(EXTRA_ENEMY_SPACING * (i / spawn_points.size()), 0)
		spawn_enemy(spawn_point.global_position + offset, Enemy.Rank.NORMAL)

	if is_hard_route and is_last_wave:
		var boss_point: Marker2D = spawn_points[-1]
		spawn_enemy(boss_point.global_position - Vector2(EXTRA_ENEMY_SPACING, 0), Enemy.Rank.MID_BOSS)


func spawn_enemy(at: Vector2, rank: Enemy.Rank) -> void:
	var enemy: Enemy = ENEMY_SCENE.instantiate()
	enemy.configure(rank)
	enemy.defeated.connect(_on_enemy_defeated.bind(enemy))
	enemy.damaged.connect(enemy_damaged.emit)
	add_child(enemy)
	enemy.global_position = at
	alive_enemies.append(enemy)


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

	if alive_enemies.is_empty() and (is_boss_room or next_wave_index >= enemy_spawns.get_child_count()):
		clear()


func _on_exit_entered(exit: RoomExit) -> void:
	exit_entered.emit(exit)
