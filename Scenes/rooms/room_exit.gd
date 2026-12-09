class_name RoomExit
extends Area2D
## 部屋の出口。部屋をクリアすると開き、開いた状態でプレイヤーが触れると entered を出す。

## 開いた出口にプレイヤーが入ったときに 1 回だけ出す
signal entered

## 閉じているときの色
const CLOSED_COLOR: Color = Color(0.5, 0.5, 0.55, 0.4)
## 開いているときの色（通常ルート）
const OPEN_COLOR: Color = Color(0.2, 1.0, 0.9, 0.7)
## 開いているときの色（強いルート）
const HARD_OPEN_COLOR: Color = Color(1.0, 0.35, 0.2, 0.7)

## 強いルート（敵が多い）への出口なら true
@export var is_hard_route: bool = false

var is_open: bool = false
var has_entered: bool = false

@onready var visual: Polygon2D = $Visual
@onready var route_label: Label = $RouteLabel


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	route_label.text = "HARD" if is_hard_route else "NORMAL"
	update_color()


## 出口を開く。すでにプレイヤーが中にいれば、そのまま入ったことにする
func open() -> void:
	is_open = true
	update_color()

	for body in get_overlapping_bodies():
		if body.is_in_group("player"):
			enter()
			return


func enter() -> void:
	if not is_open or has_entered:
		return
	has_entered = true
	entered.emit()


func update_color() -> void:
	if not is_open:
		visual.color = CLOSED_COLOR
	elif is_hard_route:
		visual.color = HARD_OPEN_COLOR
	else:
		visual.color = OPEN_COLOR


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		enter()
