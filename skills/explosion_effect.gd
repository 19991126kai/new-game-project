class_name ExplosionEffect
extends TriggeredEffect
## きっかけが起きた位置で爆発し、範囲内の敵にダメージを与える効果

## 爆発で敵を押し返す速さ（ピクセル/秒）と時間（秒）
const KNOCKBACK_SPEED: float = 400.0
const KNOCKBACK_DURATION: float = 0.15

## 範囲内の敵に与えるダメージ（当たるたびにこの前後でばらつく）
@export var damage: int = 200
## 爆発の半径（ピクセル）
@export var radius: float = 120.0


func activate(player: Player, position: Vector2) -> void:
	var explosion := Explosion.new()
	explosion.radius = radius
	player.get_parent().add_child(explosion)
	explosion.global_position = position

	var circle := CircleShape2D.new()
	circle.radius = radius
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = circle
	query.transform = Transform2D(0.0, position)

	for result in player.get_world_2d().direct_space_state.intersect_shape(query):
		var body: Object = result.collider
		if body is Enemy:
			body.receive_hit(Damage.roll(damage), position, body.get_body_center(), KNOCKBACK_SPEED, KNOCKBACK_DURATION)
