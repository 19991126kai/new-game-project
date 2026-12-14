class_name Damage
extends RefCounted
## ダメージの計算。攻撃が当たるたびに、攻撃力の前後でランダムにダメージを決める

## ダメージのばらつきの幅（割合）。0.1 なら攻撃力の ±10%（攻撃力 100 で 90〜110）
const VARIANCE: float = 0.1


## [param attack_power] をもとに、ばらつきを付けたダメージを返す。最低でも 1
static func roll(attack_power: int) -> int:
	return maxi(roundi(attack_power * randf_range(1.0 - VARIANCE, 1.0 + VARIANCE)), 1)
