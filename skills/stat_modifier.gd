class_name StatModifier
extends Resource
## プレイヤーの能力値を 1 つ変える効果。スキルの中に入れて使う

## 変える能力値の種類
enum Stat {
	MAX_HP,
	SLASH_ATTACK, ## 斬撃（斬撃の攻撃力）
	SHOOT_ATTACK, ## 射撃（射撃の攻撃力）
	MOVE_SPEED,
	ATTACK_COOLDOWN,
	SHOOT_COOLDOWN,
	DASH_COOLDOWN,
	DEFENSE, ## 防御力（受けるダメージを減らす）。.tres には番号で保存されるので、新しい種類は必ず最後に足す
	CRITICAL_RATE, ## 会心率（0〜1。0.05 で 5%）
	CRITICAL_DAMAGE, ## 会心ダメージの倍率（1.5 で 1.5 倍）
}

## 変え方。足し算は先にまとめて足し、そのあと掛け算をまとめて掛ける
enum Operation {
	ADD, ## [member value] を足す（例：+1）
	MULTIPLY, ## [member value] を掛ける（例：1.1 で 10% 増える、0.9 で 10% 減る）
}

## 変える能力値
@export var stat: Stat = Stat.MAX_HP
## 変え方
@export var operation: Operation = Operation.ADD
## 足す量、または掛ける倍率
@export var value: float = 1.0
