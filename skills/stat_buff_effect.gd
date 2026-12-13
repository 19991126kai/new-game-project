class_name StatBuffEffect
extends TriggeredEffect
## きっかけが起きてから一定時間だけ、能力値を変える効果

## 一定時間だけ足される能力値の変化
@export var modifiers: Array[StatModifier] = []
## 効果が続く時間（秒）
@export var duration: float = 4.0


func activate(player: Player, _position: Vector2) -> void:
	player.add_buff(modifiers, duration)
