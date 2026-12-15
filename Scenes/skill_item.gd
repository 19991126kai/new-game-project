class_name SkillItem
extends Area2D
## 部屋をクリアしたときに出るスキルアイテム。
## プレイヤーが近づくと説明と操作アイコンを出し、interact を押すと [signal picked] を出す。
## スキルを渡す処理や、ほかのアイテムを消す処理は持たない（main が行う）。
## 説明はカメラの倍率がかからない画面の層に、ピクセルの境目にそろえて描く（文字やアイコンがにじまないように）

## プレイヤーが取ったとき。[param item] は取られたアイテム
signal picked(item: SkillItem)

## スキルアイテムが入るグループ。出口は、プレイヤーがこれに重なっている間は反応しない
const GROUP: StringName = &"skill_items"
## プレイヤーが近づいたとみなす距離（ピクセル）
const PICKUP_RADIUS: float = 50.0
## ひし形の大きさ（中心から角までのピクセル）
const GEM_SIZE: float = 16.0
## ひし形の色と、外側の光の色
const GEM_COLOR := Color(0.3, 0.95, 1.0)
const GLOW_COLOR := Color(0.3, 0.95, 1.0, 0.25)
## ふわふわ上下する幅（ピクセル）と速さ（1 秒に何回）
const BOB_HEIGHT: float = 5.0
const BOB_SPEED: float = 1.2
## 出てくるときに大きくなるまでの時間（秒）
const APPEAR_DURATION: float = 0.25
## 説明の幅（画面のピクセル）と、説明の下端をアイテムからどれだけ上に出すか（ワールドのピクセル。近づいたプレイヤーの頭より上）
const INFO_WIDTH: float = 667.0
const INFO_MARGIN: float = 120.0
## 説明を描く画面の層。HUD（1）より手前、暗転（10）より奥
const INFO_LAYER: int = 2
## 説明の文字の大きさと、読みやすくするための黒いふちの太さ
const INFO_FONT_SIZE: int = 27
const INFO_OUTLINE_SIZE: int = 10
## 取る操作のアイコンの横に出す文字
const PICKUP_HINT: String = "で取得"
## 取る操作のアクション名
const PICKUP_ACTION: StringName = &"interact"
## 操作アイコンと文字のすき間（ピクセル）
const HINT_SPACING: int = 10

## このアイテムで取れるスキル
var skill: Skill

var is_player_near: bool = false
var bob_time: float = 0.0
var info_panel: VBoxContainer
var info_layer: CanvasLayer


func _ready() -> void:
	add_to_group(GROUP)
	collision_layer = 0
	collision_mask = CollisionLayers.PLAYER
	var circle := CircleShape2D.new()
	circle.radius = PICKUP_RADIUS
	var shape := CollisionShape2D.new()
	shape.shape = circle
	add_child(shape)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	create_info_panel()

	scale = Vector2.ZERO
	create_tween().tween_property(self, "scale", Vector2.ONE, APPEAR_DURATION).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	bob_time += delta
	queue_redraw()
	if info_panel.visible:
		place_info_panel()


func _physics_process(_delta: float) -> void:
	if is_player_near and Input.is_action_just_pressed("interact"):
		picked.emit(self)


func _draw() -> void:
	var offset := Vector2(0, sin(bob_time * TAU * BOB_SPEED) * BOB_HEIGHT)
	draw_circle(offset, GEM_SIZE * 1.8, GLOW_COLOR)
	var gem := PackedVector2Array([
		offset + Vector2(0, -GEM_SIZE * 1.3),
		offset + Vector2(GEM_SIZE, 0),
		offset + Vector2(0, GEM_SIZE * 1.3),
		offset + Vector2(-GEM_SIZE, 0),
	])
	draw_colored_polygon(gem, GEM_COLOR)


## スキル名と説明、その下に「(アイコン) で取得」を並べた説明を作る
func create_info_panel() -> void:
	info_panel = VBoxContainer.new()
	info_panel.custom_minimum_size = Vector2(INFO_WIDTH, 0)
	info_panel.visible = false

	var description := make_label("%s\n%s" % [skill.display_name, skill.description])
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_panel.add_child(description)

	var hint_row := HBoxContainer.new()
	hint_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hint_row.add_theme_constant_override("separation", HINT_SPACING)
	var icon := ActionIcon.new()
	icon.action = PICKUP_ACTION
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hint_row.add_child(icon)
	hint_row.add_child(make_label(PICKUP_HINT))
	info_panel.add_child(hint_row)

	# 文字の量やアイコンの幅で高さが決まるので、中身が変わるたびに大きさを合わせる
	info_panel.minimum_size_changed.connect(info_panel.reset_size)
	info_layer = CanvasLayer.new()
	info_layer.layer = INFO_LAYER
	info_layer.add_child(info_panel)
	add_child(info_layer)


## 説明の下端が、画面の上でアイテムの INFO_MARGIN 上にくるように置く。
## 位置は画面のピクセルの境目にそろえる（半端な位置だと、ふちや文字がにじんでずれて見える）
func place_info_panel() -> void:
	var canvas := get_global_transform_with_canvas()
	var bottom_center := canvas * Vector2(0, -INFO_MARGIN)
	info_panel.position = (bottom_center - Vector2(INFO_WIDTH / 2.0, info_panel.size.y)).round()


func make_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", INFO_FONT_SIZE)
	label.add_theme_constant_override("outline_size", INFO_OUTLINE_SIZE)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	return label


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		is_player_near = true
		info_panel.visible = true
		place_info_panel()


func _on_body_exited(body: Node2D) -> void:
	if body is Player:
		is_player_near = false
		info_panel.visible = false
