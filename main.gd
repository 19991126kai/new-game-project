extends Node2D
## ゲーム全体の進行役。
## 部屋の入れ替えと暗転、HUD、経験値とレベルアップ、プレイ結果とリトライを担当する。
## 一時停止は Godot の一時停止機能（get_tree().paused）を使う。
## World（プレイヤー・部屋・弾）は一時停止で止まり、Main と HUD は止まらない。

# 部屋

## 部屋の候補。部屋を移るたびに、この中からランダムに選ぶ
const ROOM_SCENES := [
	preload("res://Scenes/rooms/room_01.tscn"),
	preload("res://Scenes/rooms/room_02.tscn"),
]

## 仮ボス戦に進むまでにクリアする戦闘部屋の数
const COMBAT_ROOMS_BEFORE_BOSS: int = 3

## 暗転・明転にかける時間（秒）
const FADE_DURATION: float = 0.25
## 暗転用の黒い画面を出すレイヤー。HUD より手前にする
const FADE_LAYER: int = 10

# 経験値

## 敵 1 体で得られる経験値
const EXP_PER_KILL: int = 10
## レベルアップに必要な経験値
const EXP_TO_LEVEL_UP: int = 100

# 強化候補

## レベルアップ時に出す強化候補の数
const UPGRADE_CHOICE_COUNT: int = 3
## レベルアップ画面が出てからボタンを押せるようになるまでの時間（秒）。
## 戦闘中に押していたジャンプなどで、うっかり選ばないようにするため
const LEVEL_UP_INPUT_DELAY: float = 0.4

## スキルのデータ（.tres）を置くフォルダ。ここにあるスキルが全部、強化候補になる
const SKILL_DIR: String = "res://skills/data/"

# HUD

## 経験値表示の文字の大きさ
const EXP_LABEL_FONT_SIZE: int = 18
## 経験値表示を、撃破数の表示からどれだけ下にずらすか
const EXP_LABEL_OFFSET := Vector2(0, 30)

var current_room: Room
var current_room_scene: PackedScene
var is_changing_room: bool = false
var completed_combat_rooms: int = 0

var kill_count: int = 0
var player_level: int = 1
var current_exp: int = 0
var exp_to_next_level: int = EXP_TO_LEVEL_UP
var pending_level_ups: int = 0

var skill_pool: Array[Skill] = []
var current_upgrades: Array[Skill] = []
var is_selecting_upgrade: bool = false
var is_run_over: bool = false

var exp_label: Label
var fade_rect: ColorRect

@onready var world: Node2D = $World
@onready var player: Player = $World/Player
@onready var camera: Camera2D = $World/Player/Camera2D
@onready var hp_bar: ProgressBar = $HUD/HPBar
@onready var kill_label: Label = $HUD/KillLabel
@onready var result_label: Label = $HUD/GameOverLabel
@onready var retry_label: Label = $HUD/RetryLabel
@onready var level_up_panel: PanelContainer = $HUD/LevelUpPanel
@onready var upgrade_buttons: Array[Button] = [
	$HUD/LevelUpPanel/VBoxContainer/UpgradeButton1,
	$HUD/LevelUpPanel/VBoxContainer/UpgradeButton2,
	$HUD/LevelUpPanel/VBoxContainer/UpgradeButton3,
]


func _ready() -> void:
	hp_bar.max_value = Player.BASE_MAX_HP
	hp_bar.value = Player.BASE_MAX_HP
	player.hp_changed.connect(_on_player_hp_changed)
	player.died.connect(game_over)
	skill_pool = load_skills()

	result_label.visible = false
	retry_label.visible = false
	level_up_panel.visible = false

	for i in upgrade_buttons.size():
		upgrade_buttons[i].pressed.connect(select_upgrade_slot.bind(i))

	create_exp_label()
	create_fade_rect()
	update_exp_label()

	# 最初の部屋は真っ暗な状態から明るくして始める
	fade_rect.color.a = 1.0
	change_room(false)


func _unhandled_input(event: InputEvent) -> void:
	if is_run_over and event.is_action_pressed("retry"):
		get_tree().paused = false
		get_tree().reload_current_scene()


# 一時停止

## レベルアップ中・部屋の切り替え中・結果表示中は World を止める
func update_pause() -> void:
	get_tree().paused = is_selecting_upgrade or is_changing_room or is_run_over


# 部屋

## 暗転して部屋を入れ替える。[param is_hard_route] が true なら通常の戦闘部屋の敵を増やす
func change_room(is_hard_route: bool) -> void:
	if is_changing_room or is_run_over:
		return

	is_changing_room = true
	update_pause()

	await fade_to(1.0)

	if current_room != null:
		current_room.queue_free()
	load_room(pick_next_room_scene(), is_hard_route)

	await fade_to(0.0)

	is_changing_room = false
	update_pause()


func load_room(scene: PackedScene, is_hard_route: bool) -> void:
	var is_boss_room := completed_combat_rooms == COMBAT_ROOMS_BEFORE_BOSS
	current_room_scene = scene
	current_room = scene.instantiate()
	world.add_child(current_room)
	# 部屋の地形がプレイヤーより手前に描かれないよう、一番奥に置く
	world.move_child(current_room, 0)

	current_room.enemy_defeated.connect(on_enemy_defeated.bind(is_boss_room))
	current_room.enemy_defeated.connect(player.on_enemy_killed)
	current_room.exit_entered.connect(_on_room_exit_entered)

	player.global_position = current_room.get_player_start_position()
	player.velocity = Vector2.ZERO
	apply_camera_limits(current_room.get_camera_limits())
	current_room.start(player, is_hard_route, is_boss_room)
	update_kill_label()


## 部屋の外（何もない灰色の部分）がカメラに映らないようにする。上は空が続くので制限しない
func apply_camera_limits(limits: Rect2) -> void:
	camera.limit_left = floori(limits.position.x)
	camera.limit_right = ceili(limits.end.x)
	camera.limit_bottom = ceili(limits.end.y)
	camera.reset_smoothing()


## 今と違う部屋をランダムに選ぶ（候補が 1 つならそれを選ぶ）
func pick_next_room_scene() -> PackedScene:
	var candidates := ROOM_SCENES.filter(
		func(scene: PackedScene) -> bool: return scene != current_room_scene
	)
	if candidates.is_empty():
		candidates = ROOM_SCENES
	return candidates.pick_random()


func create_fade_rect() -> void:
	var fade_layer := CanvasLayer.new()
	fade_layer.layer = FADE_LAYER
	add_child(fade_layer)

	fade_rect = ColorRect.new()
	fade_rect.color = Color(0, 0, 0, 0)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_layer.add_child(fade_rect)


## 黒い画面の濃さを [param alpha] まで変える（1.0 で真っ暗、0.0 で透明）
func fade_to(alpha: float) -> void:
	var tween := create_tween()
	tween.tween_property(fade_rect, "color:a", alpha, FADE_DURATION)
	await tween.finished


func _on_room_exit_entered(exit: RoomExit) -> void:
	if is_changing_room or is_run_over:
		return
	completed_combat_rooms += 1
	change_room(exit.is_hard_route)


# 撃破数と経験値

func on_enemy_defeated(_position: Vector2, is_boss_room: bool) -> void:
	kill_count += 1
	update_kill_label()
	if is_boss_room:
		show_run_result("GAME CLEAR")
		return
	gain_exp(EXP_PER_KILL)


func gain_exp(amount: int) -> void:
	if is_run_over:
		return

	current_exp += amount
	while current_exp >= exp_to_next_level:
		current_exp -= exp_to_next_level
		player_level += 1
		pending_level_ups += 1

	update_exp_label()

	if pending_level_ups > 0 and not is_selecting_upgrade:
		show_level_up_panel()


func create_exp_label() -> void:
	exp_label = Label.new()
	exp_label.name = "ExpLabel"
	kill_label.add_sibling(exp_label)
	exp_label.position = kill_label.position + EXP_LABEL_OFFSET
	exp_label.add_theme_font_size_override("font_size", EXP_LABEL_FONT_SIZE)


func update_kill_label() -> void:
	var encounter_text := "ボス戦"
	if completed_combat_rooms < COMBAT_ROOMS_BEFORE_BOSS:
		encounter_text = "戦闘部屋 %d / %d" % [completed_combat_rooms + 1, COMBAT_ROOMS_BEFORE_BOSS]
	kill_label.text = "%s   撃破数：%d" % [encounter_text, kill_count]


func update_exp_label() -> void:
	exp_label.text = "LV.%d  EXP: %d / %d" % [player_level, current_exp, exp_to_next_level]


# レベルアップ

func show_level_up_panel() -> void:
	pending_level_ups -= 1
	is_selecting_upgrade = true
	generate_upgrade_choices()
	level_up_panel.visible = true
	update_pause()

	set_upgrade_buttons_disabled(true)
	await get_tree().create_timer(LEVEL_UP_INPUT_DELAY).timeout
	set_upgrade_buttons_disabled(false)
	# コントローラーでも選べるよう、最初のボタンにフォーカスを当てる
	upgrade_buttons[0].grab_focus()


func set_upgrade_buttons_disabled(disabled: bool) -> void:
	for button in upgrade_buttons:
		button.disabled = disabled


## [constant SKILL_DIR] にあるスキルを全部読み込む
func load_skills() -> Array[Skill]:
	var result: Array[Skill] = []
	for file_name in ResourceLoader.list_directory(SKILL_DIR):
		if not file_name.ends_with(".tres"):
			continue
		var skill := load(SKILL_DIR.path_join(file_name)) as Skill
		if skill != null:
			result.append(skill)
	return result


## 強化候補をランダムに選び、ボタンの表示を更新する
func generate_upgrade_choices() -> void:
	var pool := skill_pool.duplicate()
	pool.shuffle()
	current_upgrades = pool.slice(0, UPGRADE_CHOICE_COUNT)

	for i in upgrade_buttons.size():
		var skill := current_upgrades[i]
		upgrade_buttons[i].text = "%s：%s" % [skill.display_name, skill.description]

## [param slot_index] 番目のボタンが押されたときの処理
func select_upgrade_slot(slot_index: int) -> void:
	if not is_selecting_upgrade:
		return
	if slot_index < 0 or slot_index >= current_upgrades.size():
		return

	player.add_skill(current_upgrades[slot_index])
	finish_level_up()


func finish_level_up() -> void:
	level_up_panel.visible = false
	is_selecting_upgrade = false

	# 一度に複数レベル上がっていたら、続けて選ばせる
	if pending_level_ups > 0:
		show_level_up_panel()
		return

	update_pause()


# HP

func _on_player_hp_changed(hp: int, max_hp: int) -> void:
	hp_bar.max_value = max_hp
	hp_bar.value = hp


# プレイ結果

func game_over() -> void:
	show_run_result("GAME OVER")


func show_run_result(result_text: String) -> void:
	if is_run_over:
		return
	is_run_over = true
	level_up_panel.visible = false
	result_label.text = result_text
	result_label.visible = true
	retry_label.visible = true
	update_pause()
