class_name WarpInEffect
extends Node2D
## 敵がワープで現れる演出。敵の子として足元（敵の原点）に置き、[method play] で始める。
## まず予告として足元に輪が広がり、光の線が上へ伸びる（この間、敵の絵は見えない）。
## 次に光の柱の中で、敵の絵がホログラムのように下から組み上がる（warp_in.gdshader）。
## 終わったら [signal finished] を出して消える

## 演出が終わったときに 1 回だけ出す
signal finished

const SHADER: Shader = preload("res://Scenes/warp_in.gdshader")

## 予告の時間（秒）。この間、敵の絵は見えない
const TELEGRAPH_DURATION: float = 0.45
## 敵の絵が組み上がる時間（秒）
const MATERIALIZE_DURATION: float = 0.5
## 演出の色
const GLOW_COLOR := Color(0.3, 0.95, 1.0)
## 足元の輪の横の半径（ピクセル）と、縦のつぶれ具合（横に対する割合）、線の太さ（ピクセル）
const RING_RADIUS: float = 60.0
const RING_FLATTEN: float = 0.25
const RING_WIDTH: float = 3.0
const RING_POINT_COUNT: int = 40
## 光の柱の高さと幅（ピクセル）。高さは足元から
const BEAM_HEIGHT: float = 200.0
const BEAM_WIDTH: float = 80.0
## 光の柱の明るさ（不透明度）
const BEAM_ALPHA: float = 0.25
## 組み上がりの最初のこの割合の間に、光の線が柱の幅まで広がる
const BEAM_OPEN_RATIO: float = 0.3
## 予告で上へ伸びる光の線の太さと、そのまわりのぼんやりした光の太さ（ピクセル）
const LINE_WIDTH: float = 3.0
const LINE_GLOW_WIDTH: float = 14.0
## 組み上がっている境目に引く横線の太さ（ピクセル）と、柱の幅に対する長さの割合
const SCAN_LINE_WIDTH: float = 3.0
const SCAN_LINE_LENGTH: float = 1.3
## 立ちのぼる光の粒の数と大きさ（ピクセル）、上る速さ（ピクセル/秒）
const PARTICLE_COUNT: int = 14
const PARTICLE_SIZE: float = 4.0
const PARTICLE_SPEED: float = 260.0
## 走査線のちらつきを変える間隔（秒）
const FLICKER_INTERVAL: float = 0.05

var sprite: Sprite2D
var sprite_material: ShaderMaterial
var elapsed: float = 0.0
var flicker_time: float = 0.0
## 絵の下端と上端の高さ（足元から。組み上がっている境目の横線を引くのに使う）
var sprite_bottom: float = 0.0
var sprite_top: float = 0.0
## 光の粒ごとの、横の位置（-1〜1）と、上り始めのずれ（0〜1）
var particles: Array[Vector2] = []


func _ready() -> void:
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = additive
	for i in PARTICLE_COUNT:
		particles.append(Vector2(randf_range(-1.0, 1.0), randf()))


## 演出を始める。[param target] は組み上げる敵の絵
func play(target: Sprite2D) -> void:
	sprite = target
	var rect := sprite.get_rect()
	sprite_bottom = sprite.position.y + rect.end.y * sprite.scale.y
	sprite_top = sprite.position.y + rect.position.y * sprite.scale.y
	sprite_material = ShaderMaterial.new()
	sprite_material.shader = SHADER
	sprite_material.set_shader_parameter("glow_color", GLOW_COLOR)
	sprite_material.set_shader_parameter("progress", 0.0)
	sprite.material = sprite_material


func _process(delta: float) -> void:
	if sprite == null:
		return
	elapsed += delta
	flicker_time += delta
	if flicker_time >= FLICKER_INTERVAL:
		flicker_time = 0.0
		sprite_material.set_shader_parameter("seed", randf())
	sprite_material.set_shader_parameter("progress", get_materialize_progress())
	queue_redraw()

	if elapsed >= TELEGRAPH_DURATION + MATERIALIZE_DURATION:
		sprite.material = null
		finished.emit()
		queue_free()


func _draw() -> void:
	var telegraph := minf(elapsed / TELEGRAPH_DURATION, 1.0)
	var materialize := get_materialize_progress()
	var fade := 1.0 - materialize

	# 足元の輪：予告の間に広がり、組み上がるにつれて消える
	var radius := RING_RADIUS * ease(telegraph, 0.4)
	var ring := PackedVector2Array()
	for i in RING_POINT_COUNT + 1:
		var angle := TAU * i / RING_POINT_COUNT
		ring.append(Vector2(cos(angle) * radius, sin(angle) * radius * RING_FLATTEN))
	draw_polyline(ring, Color(GLOW_COLOR, fade), RING_WIDTH, true)

	if materialize <= 0.0:
		# 予告：光の線が足元から上へ伸びる
		var top := -BEAM_HEIGHT * ease(telegraph, 0.5)
		draw_rect(Rect2(-LINE_GLOW_WIDTH / 2.0, top, LINE_GLOW_WIDTH, -top), Color(GLOW_COLOR, BEAM_ALPHA))
		draw_rect(Rect2(-LINE_WIDTH / 2.0, top, LINE_WIDTH, -top), GLOW_COLOR)
	else:
		# 組み上がり：光の柱が広がって消え、境目に横線を引く
		var opened := ease(minf(materialize / BEAM_OPEN_RATIO, 1.0), 0.4)
		var beam_width := lerpf(LINE_GLOW_WIDTH, BEAM_WIDTH, opened)
		draw_rect(Rect2(-beam_width / 2.0, -BEAM_HEIGHT, beam_width, BEAM_HEIGHT), Color(GLOW_COLOR, BEAM_ALPHA * fade))
		var scan_y := lerpf(sprite_bottom, sprite_top, materialize)
		var half := BEAM_WIDTH * SCAN_LINE_LENGTH / 2.0
		draw_line(Vector2(-half, scan_y), Vector2(half, scan_y), Color(GLOW_COLOR, fade), SCAN_LINE_WIDTH)

	# 立ちのぼる光の粒
	for particle in particles:
		var rise := fmod(elapsed * PARTICLE_SPEED + particle.y * BEAM_HEIGHT, BEAM_HEIGHT)
		var alpha := telegraph * fade * (1.0 - rise / BEAM_HEIGHT)
		var at := Vector2(particle.x * BEAM_WIDTH / 2.0, -rise)
		draw_rect(Rect2(at - Vector2.ONE * PARTICLE_SIZE / 2.0, Vector2.ONE * PARTICLE_SIZE), Color(GLOW_COLOR, alpha))


## 絵が組み上がった割合（0〜1）。予告の間は 0
func get_materialize_progress() -> float:
	return clampf((elapsed - TELEGRAPH_DURATION) / MATERIALIZE_DURATION, 0.0, 1.0)
