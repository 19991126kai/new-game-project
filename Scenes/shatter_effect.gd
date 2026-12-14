class_name ShatterEffect
extends Node2D
## 撃破したキャラクターの絵を小さなかけらに割って、飛び散らせる演出。
## かけらは一瞬光ってから、重力で落ちながら回り、縮んで消える。全部消えたら自分も消える。
## 割る絵は [method setup] で Sprite2D から受け取る

## かけら 1 つの大きさ（絵のピクセル）
const PIECE_SIZE: int = 8
## 中心から外へ飛ぶ速さの範囲（ピクセル/秒）
const BURST_SPEED_MIN: float = 120.0
const BURST_SPEED_MAX: float = 420.0
## 全体を上へ跳ね上げる速さ（ピクセル/秒）
const UPWARD_SPEED: float = 220.0
## かけらにかかる重力（ピクセル/秒²）
const GRAVITY: float = 1400.0
## 回る速さの最大（ラジアン/秒）
const MAX_SPIN: float = 12.0
## かけらが消えるまでの時間の範囲（秒）
const LIFETIME_MIN: float = 0.5
const LIFETIME_MAX: float = 0.9
## 寿命の最後のこの割合の間に、かけらが縮んで消える
const SHRINK_RATIO: float = 0.4
## 割れた瞬間の光る色と、元の色に戻るまでの時間（秒）
const FLASH_COLOR := Color(2.2, 2.2, 2.2)
const FLASH_DURATION: float = 0.08
## この透明さ未満のところにはかけらを作らない
const MIN_ALPHA: float = 0.1

## 絵ごとの画像。透明かどうかを調べるのに使う（毎回読み出さないように取っておく）
static var image_cache: Dictionary = {}

var texture: Texture2D
var base_color: Color
var pieces: Array[Piece] = []
var time: float = 0.0


class Piece:
	var source: Rect2
	var position: Vector2
	var velocity: Vector2
	var rotation: float
	var spin: float
	var lifetime: float


## [param sprite] の今のコマを割ってかけらを作る。ツリーに入れる前に呼ぶ
func setup(sprite: Sprite2D) -> void:
	texture = sprite.texture
	base_color = sprite.modulate
	global_position = sprite.global_position
	scale = sprite.global_scale
	if sprite.flip_h:
		scale.x = -scale.x

	var image := get_image(texture)
	var frame_size := texture.get_size() / Vector2(sprite.hframes, sprite.vframes)
	var frame_origin := Vector2(sprite.frame % sprite.hframes, sprite.frame / sprite.hframes) * frame_size
	var center := frame_size / 2.0 - sprite.offset

	for y in range(0, int(frame_size.y), PIECE_SIZE):
		for x in range(0, int(frame_size.x), PIECE_SIZE):
			var source := Rect2(frame_origin + Vector2(x, y), Vector2(PIECE_SIZE, PIECE_SIZE))
			if is_empty(image, source):
				continue
			var piece := Piece.new()
			piece.source = source
			piece.position = Vector2(x, y) + Vector2(PIECE_SIZE, PIECE_SIZE) / 2.0 - center
			var direction := (piece.position.normalized() + Vector2(randf_range(-0.5, 0.5), randf_range(-0.5, 0.5))).normalized()
			piece.velocity = direction * randf_range(BURST_SPEED_MIN, BURST_SPEED_MAX) + Vector2.UP * UPWARD_SPEED
			piece.spin = randf_range(-MAX_SPIN, MAX_SPIN)
			piece.lifetime = randf_range(LIFETIME_MIN, LIFETIME_MAX)
			pieces.append(piece)


func _process(delta: float) -> void:
	time += delta
	for piece in pieces:
		piece.velocity.y += GRAVITY * delta
		piece.position += piece.velocity * delta
		piece.rotation += piece.spin * delta
	if time >= LIFETIME_MAX:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var color := base_color
	if time < FLASH_DURATION:
		color = FLASH_COLOR
	var half := Vector2(PIECE_SIZE, PIECE_SIZE) / 2.0
	for piece in pieces:
		var remaining := 1.0 - time / piece.lifetime
		if remaining <= 0.0:
			continue
		var piece_scale := clampf(remaining / SHRINK_RATIO, 0.0, 1.0)
		draw_set_transform(piece.position, piece.rotation, Vector2.ONE * piece_scale)
		draw_texture_rect_region(texture, Rect2(-half, half * 2.0), piece.source, color)
	draw_set_transform(Vector2.ZERO)


func get_image(source_texture: Texture2D) -> Image:
	if not image_cache.has(source_texture):
		image_cache[source_texture] = source_texture.get_image()
	return image_cache[source_texture]


## かけらの範囲が透明か。真ん中と四隅のピクセルだけを見る
func is_empty(image: Image, source: Rect2) -> bool:
	var last := source.size - Vector2.ONE
	for point in [source.size / 2.0, Vector2.ZERO, Vector2(last.x, 0), Vector2(0, last.y), last]:
		if image.get_pixelv(Vector2i(source.position + point)).a >= MIN_ALPHA:
			return false
	return true
