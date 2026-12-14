class_name PopupText
extends Label
## 世界の中のある位置にぽんと出て、少し浮かび上がりながら消える文字（ダメージの数字、レベルアップなど）。
## カメラの倍率で文字がにじまないよう、画面の層（CanvasLayer）に置き、
## 毎フレーム世界の位置から画面の位置を計算して、整数のピクセルにそろえて描く。
## 使う側は [method setup] で中身と位置を決めてから、画面の層に add_child する

## 浮かび上がる高さ（画面のピクセル）。[method setup] で変えられ、マイナスにすると下がる
const DEFAULT_RISE_HEIGHT: float = 75.0
## 出てから消えるまでの時間（秒）。[method setup] で変えられる
const DEFAULT_LIFETIME: float = 0.8
## 浮かび上がるのにかける時間（秒）。そのあとはその場にとどまる
const RISE_DURATION: float = 0.8
## 消える前に薄くなっていく時間（秒）
const FADE_DURATION: float = 0.35
## 出た瞬間の大きさの倍率と、1 倍に戻るまでの時間（秒）。ぽんと弾けるように見せる
const POP_SCALE: float = 1.5
const POP_DURATION: float = 0.12
## 文字のふちの太さと色。明るい背景の上でも読めるように
const OUTLINE_SIZE: int = 10
const OUTLINE_COLOR := Color(0.0, 0.0, 0.0, 0.9)
## 画面の端からこれ以上は外に出さない（ピクセル）。長い説明が画面の外で切れないように
const SCREEN_MARGIN: float = 13.0

var world_position: Vector2
var follow_target: Node2D
var follow_offset: Vector2
var screen_offset: Vector2
var current_rise: float = 0.0
var lifetime: float = DEFAULT_LIFETIME
var rise_height: float = DEFAULT_RISE_HEIGHT
var world: CanvasItem


## 出す文字と位置を決める。[param at] は世界の位置（文字の下の真ん中がここに来る）。
## [param target] を渡すと、その位置から [param at] だけずらした所についていく。
## [param offset] は画面のピクセルで、2 行目を下にずらすときなどに使う。[param duration] は出ている時間（秒）。
## [param rise] は浮かび上がる高さ（画面のピクセル）で、マイナスにすると下がる
func setup(text_to_show: String, color: Color, font_size: int, world_node: CanvasItem, at: Vector2,
		target: Node2D = null, offset: Vector2 = Vector2.ZERO, duration: float = DEFAULT_LIFETIME,
		rise: float = DEFAULT_RISE_HEIGHT) -> void:
	text = text_to_show
	lifetime = duration
	rise_height = rise
	world = world_node
	world_position = at
	follow_target = target
	follow_offset = at
	screen_offset = offset
	add_theme_font_size_override("font_size", font_size)
	add_theme_color_override("font_color", color)
	add_theme_constant_override("outline_size", OUTLINE_SIZE)
	add_theme_color_override("font_outline_color", OUTLINE_COLOR)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	reset_size()
	pivot_offset = Vector2(size.x / 2.0, size.y)
	place()

	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "current_rise", rise_height, RISE_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	scale = Vector2.ONE * POP_SCALE
	tween.tween_property(self, "scale", Vector2.ONE, POP_DURATION).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate:a", 0.0, FADE_DURATION).set_delay(maxf(lifetime - FADE_DURATION, 0.0))
	tween.chain().tween_callback(queue_free)


func _process(_delta: float) -> void:
	place()


func place() -> void:
	# ついていく相手が消えたら、最後にいた所に残る
	if is_instance_valid(follow_target):
		world_position = follow_target.global_position + follow_offset
	var screen := world.get_viewport().get_canvas_transform() * world_position
	var top_left := screen + screen_offset - Vector2(size.x / 2.0, size.y + current_rise)
	var screen_size := get_viewport_rect().size
	top_left.x = clampf(top_left.x, SCREEN_MARGIN, screen_size.x - size.x - SCREEN_MARGIN)
	position = top_left.round()
