class_name RoomExit
extends Area2D
## 部屋の出口。部屋をクリアすると開き、開いた状態でプレイヤーが前に立って interact を押すと entered を出す。
## 前に立っている間は「(操作アイコン) で入る」を出す。
## プレイヤーがスキルアイテムに重なっている間は、スキルを取る操作を優先して反応しない。
## 案内はカメラの倍率がかからない画面の層に、ピクセルの境目にそろえて描く（文字やアイコンがにじまないように）

## 開いた出口にプレイヤーが入ったときに 1 回だけ出す
signal entered

## 閉じているときの色
const CLOSED_COLOR: Color = Color(0.5, 0.5, 0.55, 0.4)
## 開いているときの色（通常ルート）
const OPEN_COLOR: Color = Color(0.2, 1.0, 0.9, 0.7)
## 開いているときの色（強いルート）
const HARD_OPEN_COLOR: Color = Color(1.0, 0.35, 0.2, 0.7)
## 入る操作のアクション名
const ENTER_ACTION: StringName = &"interact"
## 入る操作のアイコンの横に出す文字
const ENTER_HINT: String = "で入る"
## 案内の下端を出口の足元からどれだけ上に出すか（ワールドのピクセル。ルート名より上）
const HINT_MARGIN: float = 200.0
## 案内を描く画面の層。HUD（1）より手前、暗転（10）より奥
const HINT_LAYER: int = 2
## 案内の文字の大きさと、読みやすくするための黒いふちの太さ
const HINT_FONT_SIZE: int = 27
const HINT_OUTLINE_SIZE: int = 10
## 操作アイコンと文字のすき間（ピクセル）
const HINT_SPACING: int = 10

## 強いルート（敵が多い）への出口なら true
@export var is_hard_route: bool = false

var is_open: bool = false
var has_entered: bool = false
## 前に立っているプレイヤー。いなければ null
var near_player: Node2D
var hint_row: HBoxContainer

@onready var visual: Polygon2D = $Visual
@onready var route_label: Label = $RouteLabel


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	route_label.text = "HARD" if is_hard_route else "NORMAL"
	create_hint()
	update_color()


func _process(_delta: float) -> void:
	# スキルアイテムに近づいたり離れたりで入れるかが変わるので、毎フレーム見直す
	hint_row.visible = can_enter()
	if hint_row.visible:
		place_hint()


func _physics_process(_delta: float) -> void:
	if can_enter() and Input.is_action_just_pressed(ENTER_ACTION):
		has_entered = true
		hint_row.visible = false
		entered.emit()


## 出口を開く
func open() -> void:
	is_open = true
	update_color()


## 今 ENTER_ACTION を押せば入れるなら true
func can_enter() -> bool:
	return is_open and not has_entered and near_player != null and not is_player_on_skill_item()


func is_player_on_skill_item() -> bool:
	for item: Area2D in get_tree().get_nodes_in_group(SkillItem.GROUP):
		if item.overlaps_body(near_player):
			return true
	return false


func update_color() -> void:
	if not is_open:
		visual.color = CLOSED_COLOR
	elif is_hard_route:
		visual.color = HARD_OPEN_COLOR
	else:
		visual.color = OPEN_COLOR


## 「(アイコン) で入る」の案内を作る
func create_hint() -> void:
	hint_row = HBoxContainer.new()
	hint_row.add_theme_constant_override("separation", HINT_SPACING)
	hint_row.visible = false

	var icon := ActionIcon.new()
	icon.action = ENTER_ACTION
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hint_row.add_child(icon)

	var label := Label.new()
	label.text = ENTER_HINT
	label.add_theme_font_size_override("font_size", HINT_FONT_SIZE)
	label.add_theme_constant_override("outline_size", HINT_OUTLINE_SIZE)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	hint_row.add_child(label)

	# アイコンの幅は入力機器で変わるので、中身が変わるたびに大きさを合わせる
	hint_row.minimum_size_changed.connect(hint_row.reset_size)
	var hint_layer := CanvasLayer.new()
	hint_layer.layer = HINT_LAYER
	hint_layer.add_child(hint_row)
	add_child(hint_layer)


## 案内の下端が、画面の上で出口の足元の HINT_MARGIN 上にくるように、ピクセルの境目にそろえて置く
func place_hint() -> void:
	var bottom_center := get_global_transform_with_canvas() * Vector2(0, -HINT_MARGIN)
	hint_row.position = (bottom_center - Vector2(hint_row.size.x / 2.0, hint_row.size.y)).round()


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		near_player = body


func _on_body_exited(body: Node2D) -> void:
	if body == near_player:
		near_player = null
