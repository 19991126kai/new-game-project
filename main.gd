extends Node2D
## ゲーム全体の進行役。
## 部屋の入れ替えと暗転、HUD、経験値とレベルアップ、クリア報酬のスキルアイテム、浮かぶ文字（ダメージなど）、プレイ結果とリトライを担当する。
## 一時停止は Godot の一時停止機能（get_tree().paused）を使う。
## World（プレイヤー・部屋・弾）は一時停止で止まり、Main と HUD は止まらない。

# 部屋

## 戦闘部屋の候補。部屋を移るたびに、この中からランダムに選ぶ
const ROOM_SCENES := [
	preload("res://Scenes/rooms/room_01.tscn"),
	preload("res://Scenes/rooms/room_02.tscn"),
]
## ボス戦の部屋。戦闘部屋を [constant COMBAT_ROOMS_BEFORE_BOSS] 個クリアしたら、必ずここに入る
const BOSS_ROOM_SCENE: PackedScene = preload("res://Scenes/rooms/room_boss.tscn")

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
## レベルが 1 上がるたびに自動で入る能力アップ（最大 HP +100）。止まらずにそのまま続く
const LEVEL_UP_BONUS: Skill = preload("res://skills/level_up_bonus.tres")

# クリア報酬

## スキルのデータ（.tres）を置くフォルダ。ここにあるスキルが全部、クリア報酬の候補になる
const SKILL_DIR: String = "res://skills/data/"
## 部屋をクリアしたときに出すスキルアイテムの数。1 つ取ると残りは消える
const REWARD_ITEM_COUNT: int = 3
## スキルアイテムどうしの横の間隔（ピクセル）
const REWARD_ITEM_SPACING: float = 150.0
## スキルアイテムを床からどれだけ上に浮かせるか（ピクセル）
const REWARD_ITEM_HEIGHT: float = 60.0
## 床を探すとき、どこまで下を調べるか（ピクセル）
const REWARD_FLOOR_SEARCH_DEPTH: float = 2000.0
## 床だけに当たる当たり判定のマスク（レイヤー 1。すり抜け床は含めない）
const REWARD_FLOOR_MASK: int = 1
## スキルアイテムを部屋の端からどれだけ離すか（ピクセル）
const REWARD_EDGE_MARGIN: float = 80.0
## スキルアイテムを出口からどれだけ離すか（ピクセル）。取ろうとしてうっかり出口に入らないように
const REWARD_EXIT_CLEARANCE: float = 140.0

# HUD

## 経験値表示の文字の大きさ
const EXP_LABEL_FONT_SIZE: int = 30
## 経験値表示を、撃破数の表示からどれだけ下にずらすか
const EXP_LABEL_OFFSET := Vector2(0, 50)

# 浮かぶ文字（ダメージの数字、レベルアップなど）

## 浮かぶ文字を出す画面の層。HUD と同じ高さ
const POPUP_LAYER: int = 1
## 敵が受けたダメージの数字の色
const ENEMY_DAMAGE_COLOR := Color(1.0, 1.0, 1.0)
## 敵のダメージの数字の大きさ。ダメージが SMALL_DAMAGE 以下なら SMALL_FONT_SIZE、LARGE_DAMAGE 以上なら LARGE_FONT_SIZE。
## その間は桁に合わせてなめらかに大きくなる（100 → 1000 なら、約 316 でちょうど真ん中の大きさ）
const ENEMY_DAMAGE_SMALL_DAMAGE: float = 100.0
const ENEMY_DAMAGE_SMALL_FONT_SIZE: int = 40
const ENEMY_DAMAGE_LARGE_DAMAGE: float = 1000.0
const ENEMY_DAMAGE_LARGE_FONT_SIZE: int = 80
## 会心のときの、敵のダメージの数字の色と、大きさに掛ける倍率（同じダメージの通常の数字に対して）
const ENEMY_CRITICAL_COLOR := Color(1.0, 0.6, 0.1)
const ENEMY_CRITICAL_FONT_SCALE: float = 1.2
## 敵のダメージの数字を、敵の体の中心からどれだけ上に出すか（ワールドのピクセル）
const ENEMY_DAMAGE_OFFSET := Vector2(0, -80)
## 敵のダメージの数字を左右にばらつかせる幅（ワールドのピクセル）。続けて当てたときに重ならないように
const ENEMY_DAMAGE_SPREAD: float = 40.0
## プレイヤーが受けたダメージの数字の色と大きさ
const PLAYER_DAMAGE_COLOR := Color(1.0, 0.3, 0.3)
const PLAYER_DAMAGE_FONT_SIZE: int = 43
## プレイヤーが受けたダメージの数字が動く高さ（画面のピクセル）。マイナスなので、敵の数字とは逆に下がる
const PLAYER_DAMAGE_RISE: float = -67.0
## プレイヤーが受けたダメージの数字を出し始める位置（足元から。ワールドのピクセル）。
## 下がり終わりが頭の上に来るよう、下がる分（カメラ 1 倍なので、画面の 67 ピクセルはワールドでも 67）だけ頭より高いところから出す
const PLAYER_DAMAGE_OFFSET := Vector2(0, -252)
## プレイヤーの頭の上の位置（足元から。ワールドのピクセル）。絵は当たり判定より背が高いので、絵の頭に合わせる
const PLAYER_HEAD_OFFSET := Vector2(0, -185)
## レベルアップの文字の色と大きさ
const LEVEL_UP_COLOR := Color(1.0, 0.85, 0.2)
const LEVEL_UP_FONT_SIZE: int = 50
## スキルを取ったときの文字の色
const SKILL_GOT_COLOR := Color(0.45, 0.9, 1.0)
## 見出し（LEVEL UP! やスキル名）と説明を出している時間（秒）。説明を読めるように長めにする
const HEADLINE_DURATION: float = 2.0
## 見出しの下に出す説明の文字の大きさと、見出しからの間（画面のピクセル）
const POPUP_DETAIL_FONT_SIZE: int = 30
const POPUP_DETAIL_GAP: float = 7.0

# デバッグ

## オンにすると、最初からボス部屋で始める。エディタから実行したときなど、デバッグ版でだけ効く（配る版では効かない）
@export var debug_start_in_boss_room: bool = false

var current_room: Room
var current_room_scene: PackedScene
var is_changing_room: bool = false
var completed_combat_rooms: int = 0

var kill_count: int = 0
var player_level: int = 1
var current_exp: int = 0
var exp_to_next_level: int = EXP_TO_LEVEL_UP

var skill_pool: Array[Skill] = []
var reward_items: Array[SkillItem] = []
var is_run_over: bool = false

var exp_label: Label
var hp_gauge: HPGauge
var popup_layer: CanvasLayer
var fade_rect: ColorRect

@onready var world: Node2D = $World
@onready var player: Player = $World/Player
@onready var camera: Camera2D = $World/Player/Camera2D
## もう使っていない（前の HP バー）。HP は hp_gauge で出す。Godot エディタで Main.tscn から消すまで隠しておく
@onready var hp_bar: ProgressBar = $HUD/HPBar
@onready var kill_label: Label = $HUD/KillLabel
@onready var result_label: Label = $HUD/GameOverLabel
@onready var retry_label: Label = $HUD/RetryLabel
## もう使っていない（レベルアップの選択画面）。Godot エディタで Main.tscn から消すまで隠しておく
@onready var level_up_panel: PanelContainer = $HUD/LevelUpPanel


func _ready() -> void:
	create_hp_gauge()
	_on_player_hp_changed(Player.BASE_MAX_HP, Player.BASE_MAX_HP)
	player.hp_changed.connect(_on_player_hp_changed)
	player.died.connect(game_over)
	player.damaged.connect(_on_player_damaged)
	skill_pool = load_skills()

	result_label.visible = false
	retry_label.visible = false
	level_up_panel.visible = false

	create_exp_label()
	create_popup_layer()
	create_fade_rect()
	update_exp_label()

	if debug_start_in_boss_room and OS.is_debug_build():
		completed_combat_rooms = COMBAT_ROOMS_BEFORE_BOSS

	# 最初の部屋は真っ暗な状態から明るくして始める
	fade_rect.color.a = 1.0
	change_room(false)


func _unhandled_input(event: InputEvent) -> void:
	if is_run_over and event.is_action_pressed("retry"):
		get_tree().paused = false
		get_tree().reload_current_scene()


# 一時停止

## 部屋の切り替え中・結果表示中は World を止める
func update_pause() -> void:
	get_tree().paused = is_changing_room or is_run_over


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
	clear_popups()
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
	current_room.enemy_damaged.connect(_on_enemy_damaged)
	current_room.exit_entered.connect(_on_room_exit_entered)
	# 敵が倒れた物理処理の途中で当たり判定を足さないよう、少し後ろにずらして出す
	current_room.cleared.connect(spawn_reward_items, CONNECT_DEFERRED)
	reward_items.clear()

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


## 次の部屋を選ぶ。ボス戦ならボス部屋、それ以外は今と違う戦闘部屋をランダムに選ぶ（候補が 1 つならそれを選ぶ）
func pick_next_room_scene() -> PackedScene:
	if completed_combat_rooms == COMBAT_ROOMS_BEFORE_BOSS:
		return BOSS_ROOM_SCENE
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
	var levels_gained := 0
	while current_exp >= exp_to_next_level:
		current_exp -= exp_to_next_level
		player_level += 1
		levels_gained += 1
		player.add_skill(LEVEL_UP_BONUS)

	update_exp_label()
	if levels_gained > 0:
		show_level_up(levels_gained)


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


# クリア報酬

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


## 部屋をクリアしたとき、[param drop_position]（最後に倒れた敵の足元）の上に、
## 違うスキルのアイテムを横に並べて出す。出口に近いときや部屋の外にはみ出すときは、並びごと内側へずらす
func spawn_reward_items(drop_position: Vector2) -> void:
	var pool := skill_pool.duplicate()
	pool.shuffle()
	var skills: Array = pool.slice(0, REWARD_ITEM_COUNT)
	if skills.is_empty():
		return

	var row_width := REWARD_ITEM_SPACING * (skills.size() - 1)
	var limits := current_room.get_camera_limits()
	var left_x := drop_position.x - row_width / 2.0
	var exit_positions := current_room.get_exit_positions()
	# 出口が並んでいると、1 つ避けた先で別の出口に重なることがあるので、出口の数だけ見直す
	for _pass in exit_positions.size():
		for exit_position in exit_positions:
			var near_exit := exit_position.x > left_x - REWARD_EXIT_CLEARANCE \
					and exit_position.x < left_x + row_width + REWARD_EXIT_CLEARANCE
			if not near_exit:
				continue
			# 出口が部屋の左半分にあれば右へ、右半分にあれば左へずらす
			if exit_position.x < limits.get_center().x:
				left_x = exit_position.x + REWARD_EXIT_CLEARANCE
			else:
				left_x = exit_position.x - REWARD_EXIT_CLEARANCE - row_width
	left_x = clampf(left_x, limits.position.x + REWARD_EDGE_MARGIN, limits.end.x - REWARD_EDGE_MARGIN - row_width)

	for i in skills.size():
		var item := SkillItem.new()
		item.skill = skills[i]
		item.picked.connect(_on_reward_item_picked)
		current_room.add_child(item)
		var x := left_x + REWARD_ITEM_SPACING * i
		item.global_position = Vector2(x, find_floor_y(x, drop_position.y) - REWARD_ITEM_HEIGHT)
		reward_items.append(item)


## [param x] の真下にある床（すり抜け床を除く）の高さを返す。足場の上で敵が倒れても、地上から取れるようにするため。
## 床が見つからなければ [param from_y] を返す
func find_floor_y(x: float, from_y: float) -> float:
	# 敵の足元がちょうど床の表面なので、少し上から調べる
	var start := Vector2(x, from_y - REWARD_ITEM_HEIGHT)
	var query := PhysicsRayQueryParameters2D.create(
		start, start + Vector2(0, REWARD_FLOOR_SEARCH_DEPTH), REWARD_FLOOR_MASK, [player.get_rid()]
	)
	var hit := world.get_world_2d().direct_space_state.intersect_ray(query)
	return hit.position.y if not hit.is_empty() else from_y


## スキルアイテムが取られたとき。スキルをプレイヤーに渡し、残りのアイテムは消す
func _on_reward_item_picked(item: SkillItem) -> void:
	player.add_skill(item.skill)
	show_headline(item.skill.display_name, item.skill.description, SKILL_GOT_COLOR)
	for reward in reward_items:
		reward.queue_free()
	reward_items.clear()


# HP

## 枠つきの HP バーを、前の HP バーと同じ場所・同じ高さで作る（長さは HPGauge が決める）
func create_hp_gauge() -> void:
	hp_bar.visible = false
	hp_gauge = HPGauge.new()
	hp_gauge.name = "HPGauge"
	hp_gauge.position = hp_bar.position
	hp_gauge.size = hp_bar.size
	hp_bar.add_sibling(hp_gauge)


func _on_player_hp_changed(hp: int, max_hp: int) -> void:
	hp_gauge.set_hp(hp, max_hp)


# 浮かぶ文字

func create_popup_layer() -> void:
	popup_layer = CanvasLayer.new()
	popup_layer.name = "PopupLayer"
	popup_layer.layer = POPUP_LAYER
	add_child(popup_layer)


## 世界の [param at] に、浮かび上がって消える文字を出す。
## [param target] を渡すと、その位置から [param at] だけずらした所についていく。[param duration] は出ている時間（秒）。
## [param rise] は浮かび上がる高さ（画面のピクセル）で、マイナスにすると下がる
func show_popup(text: String, color: Color, font_size: int, at: Vector2,
		target: Node2D = null, screen_offset: Vector2 = Vector2.ZERO, duration: float = PopupText.DEFAULT_LIFETIME,
		rise: float = PopupText.DEFAULT_RISE_HEIGHT) -> void:
	var popup := PopupText.new()
	popup.setup(text, color, font_size, world, at, target, screen_offset, duration, rise)
	popup_layer.add_child(popup)


## プレイヤーの頭の上に、見出しとその下の説明を [constant HEADLINE_DURATION] 秒出す（レベルアップ、スキル取得など）
func show_headline(headline: String, detail: String, color: Color) -> void:
	show_popup(headline, color, LEVEL_UP_FONT_SIZE, PLAYER_HEAD_OFFSET, player, Vector2.ZERO, HEADLINE_DURATION)
	# 説明は見出しのすぐ下。文字の下の端を見出しの下の端より、説明 1 行分下げる
	var detail_offset := Vector2(0, POPUP_DETAIL_FONT_SIZE + POPUP_DETAIL_GAP)
	show_popup(detail, Color.WHITE, POPUP_DETAIL_FONT_SIZE, PLAYER_HEAD_OFFSET, player, detail_offset, HEADLINE_DURATION)


func show_level_up(levels_gained: int) -> void:
	var detail := LEVEL_UP_BONUS.description
	if levels_gained > 1:
		detail += " ×%d" % levels_gained
	show_headline("LEVEL UP!  LV.%d" % player_level, detail, LEVEL_UP_COLOR)


## 部屋を入れ替えるとき、前の部屋の位置に出ていた文字を消す
func clear_popups() -> void:
	for popup in popup_layer.get_children():
		popup.queue_free()


func _on_enemy_damaged(amount: int, enemy_position: Vector2, is_critical: bool) -> void:
	var spread := randf_range(-ENEMY_DAMAGE_SPREAD, ENEMY_DAMAGE_SPREAD)
	var at := enemy_position + ENEMY_DAMAGE_OFFSET + Vector2(spread, 0)
	var font_size := get_enemy_damage_font_size(amount)
	if is_critical:
		show_popup(str(amount), ENEMY_CRITICAL_COLOR, roundi(font_size * ENEMY_CRITICAL_FONT_SCALE), at)
	else:
		show_popup(str(amount), ENEMY_DAMAGE_COLOR, font_size, at)


## 敵のダメージの数字の大きさ。ダメージの桁（対数）で、SMALL と LARGE の間をなめらかに変える
func get_enemy_damage_font_size(amount: int) -> int:
	var ratio := inverse_lerp(log(ENEMY_DAMAGE_SMALL_DAMAGE), log(ENEMY_DAMAGE_LARGE_DAMAGE), log(maxf(amount, 1.0)))
	return roundi(lerpf(ENEMY_DAMAGE_SMALL_FONT_SIZE, ENEMY_DAMAGE_LARGE_FONT_SIZE, clampf(ratio, 0.0, 1.0)))


func _on_player_damaged(amount: int) -> void:
	show_popup(str(amount), PLAYER_DAMAGE_COLOR, PLAYER_DAMAGE_FONT_SIZE, PLAYER_DAMAGE_OFFSET, player,
			Vector2.ZERO, PopupText.DEFAULT_LIFETIME, PLAYER_DAMAGE_RISE)


# プレイ結果

func game_over() -> void:
	show_run_result("GAME OVER")


func show_run_result(result_text: String) -> void:
	if is_run_over:
		return
	is_run_over = true
	result_label.text = result_text
	result_label.visible = true
	retry_label.visible = true
	update_pause()
