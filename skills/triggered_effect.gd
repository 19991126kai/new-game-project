class_name TriggeredEffect
extends Resource
## 「〇〇したとき△△する」効果の元になるデータ。
## [member trigger] のきっかけが起きると、プレイヤーが [method activate] を呼ぶ。
## 効果の中身（爆発、一時的な能力アップなど）は、このクラスを継承して作る

## 効果が発動するきっかけ
enum Trigger {
	ENEMY_KILLED, ## 敵を倒したとき（位置は倒れた敵の体の中心）
	PLAYER_DAMAGED, ## プレイヤーが被弾したとき（位置はプレイヤー）
}

## この効果が発動するきっかけ
@export var trigger: Trigger = Trigger.ENEMY_KILLED


## 効果を発動する。[param player] は持ち主のプレイヤー、[param position] はきっかけが起きた位置
func activate(_player: Player, _position: Vector2) -> void:
	pass
