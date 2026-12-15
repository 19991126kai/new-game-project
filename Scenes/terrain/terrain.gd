@tool
class_name Terrain
extends Polygon2D
## 地形 1 つ分。Polygon2D の形（polygon）から、中身の模様・縁の絵・当たり判定を作る。
## 形はエディタで点を動かして描く。点の並びは時計回りでも反時計回りでもよい。
## 中身の模様は Polygon2D の texture に、つなぎ目の出ない絵を入れる。

## 上を向いた縁に貼る絵（横につながる帯。上半分が地形の外、下半分が地形の中）
@export var top_edge_texture: Texture2D:
	set(value):
		top_edge_texture = value
		queue_rebuild()
## 横や下を向いた縁に貼る絵（top_edge_texture と同じ向きで描く）
@export var side_edge_texture: Texture2D:
	set(value):
		side_edge_texture = value
		queue_rebuild()
## 縁の帯の太さ（ピクセル）
@export var edge_width: float = 48.0:
	set(value):
		edge_width = value
		queue_rebuild()
## オンにすると、上から乗れて下からはすり抜けられる足場になる
@export var one_way: bool = false:
	set(value):
		one_way = value
		queue_rebuild()
## オンにすると、形のいちばん外側の辺（部屋の外枠。画面の端に来る辺）には縁を貼らない
@export var skip_outer_edges: bool = false:
	set(value):
		skip_outer_edges = value
		queue_rebuild()

## 辺の外向きの向きがこれより上を向いていたら、上の縁の絵を貼る（-1 が真上）
const TOP_FACING_LIMIT: float = -0.5
## 当たり判定のレイヤー。地面は 1、すり抜け床は 2
const SOLID_LAYER: int = 1
const ONE_WAY_LAYER: int = 2

var built_polygon := PackedVector2Array()
var is_rebuild_queued: bool = false


func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	set_process(Engine.is_editor_hint())
	rebuild()


func _process(_delta: float) -> void:
	# エディタで点を動かしたら作り直す
	if Engine.is_editor_hint() and polygon != built_polygon:
		rebuild()


func queue_rebuild() -> void:
	if is_rebuild_queued or not is_inside_tree():
		return
	is_rebuild_queued = true
	rebuild.call_deferred()


## 形から、縁の絵と当たり判定を作り直す
func rebuild() -> void:
	is_rebuild_queued = false
	built_polygon = polygon
	for child in get_children(true):
		if child.has_meta(&"terrain_generated"):
			child.free()
	if polygon.size() < 3:
		return

	var points := polygon
	# 画面で見て時計回り（上の辺を左から右へ進む向き）にそろえる
	if Geometry2D.is_polygon_clockwise(points):
		points.reverse()

	add_collision(points)
	var runs := split_edges(points)
	for run: Dictionary in runs:
		if not run.is_top:
			add_edge_line(run.points, side_edge_texture)
	for run: Dictionary in runs:
		if run.is_top:
			add_edge_line(run.points, top_edge_texture)


func add_collision(points: PackedVector2Array) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = ONE_WAY_LAYER if one_way else SOLID_LAYER
	body.collision_mask = 0
	var shape := CollisionPolygon2D.new()
	shape.polygon = points
	shape.one_way_collision = one_way
	body.add_child(shape)
	add_generated(body)


## 辺を「上を向いた辺」と「それ以外」に分け、同じ種類が続くところを 1 本の線にまとめる
func split_edges(points: PackedVector2Array) -> Array[Dictionary]:
	var count := points.size()
	var kinds: Array[int] = []  # 0: 貼らない、1: 上、2: 横・下
	for i in count:
		kinds.append(edge_kind(points, i))

	# 種類が変わるところから数え始める（ぐるっと一周した線が途中で切れないように）
	var start := 0
	for i in count:
		if kinds[i] != kinds[(i - 1 + count) % count]:
			start = i
			break

	var runs: Array[Dictionary] = []
	var current := PackedVector2Array()
	var current_kind := -1
	for step in count:
		var i := (start + step) % count
		if kinds[i] != current_kind:
			if current_kind > 0:
				runs.append({ "points": current, "is_top": current_kind == 1 })
			current = PackedVector2Array([points[i]])
			current_kind = kinds[i]
		current.append(points[(i + 1) % count])
	if current_kind > 0:
		runs.append({ "points": current, "is_top": current_kind == 1 })
	return runs


func edge_kind(points: PackedVector2Array, index: int) -> int:
	var a := points[index]
	var b := points[(index + 1) % points.size()]
	var direction := (b - a).normalized()
	var outward := Vector2(direction.y, -direction.x)
	if skip_outer_edges and is_outer_edge(a, b, outward):
		return 0
	return 1 if outward.y < TOP_FACING_LIMIT else 2


func is_outer_edge(a: Vector2, b: Vector2, outward: Vector2) -> bool:
	var bounds := get_bounds()
	if is_equal_approx(a.x, b.x):
		return (outward.x < 0 and is_equal_approx(a.x, bounds.position.x)) or (outward.x > 0 and is_equal_approx(a.x, bounds.end.x))
	if is_equal_approx(a.y, b.y):
		return (outward.y < 0 and is_equal_approx(a.y, bounds.position.y)) or (outward.y > 0 and is_equal_approx(a.y, bounds.end.y))
	return false


func add_edge_line(points: PackedVector2Array, edge_texture: Texture2D) -> void:
	if edge_texture == null:
		return
	var line := Line2D.new()
	line.points = points
	line.width = edge_width
	line.texture = edge_texture
	line.texture_mode = Line2D.LINE_TEXTURE_TILE
	line.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	add_generated(line)


func add_generated(node: Node) -> void:
	node.set_meta(&"terrain_generated", true)
	add_child(node, false, Node.INTERNAL_MODE_BACK)


## 形の範囲（この地形の座標）
func get_bounds() -> Rect2:
	var bounds := Rect2(polygon[0], Vector2.ZERO)
	for point in polygon:
		bounds = bounds.expand(point)
	return bounds


## 形の範囲（ワールド座標）
func get_global_bounds() -> Rect2:
	return global_transform * get_bounds()
