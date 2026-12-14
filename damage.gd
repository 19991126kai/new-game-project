class_name Damage
extends RefCounted
## ダメージの計算。攻撃が当たるたびに、攻撃力を受ける側の防御力で減らし、その前後でランダムにダメージを決める

## ダメージのばらつきの幅（割合）。0.1 なら ±10%（防御で減らしたあとの値が 100 なら 90〜110）
const VARIANCE: float = 0.1
## 防御力がこの値のとき、受けるダメージが半分になる。防御力 × 2 で 1/3、× 3 で 1/4（0 にはならない）
const DEFENSE_SCALE: float = 100.0


## [param attack_power] を [param defense] で減らし、ばらつきを付け、[param critical_multiplier]（会心でなければ 1.0）を掛けたダメージを返す。
## 減らし方は「攻撃力 × DEFENSE_SCALE ÷ (DEFENSE_SCALE + 防御力)」。途中は小数のまま計算し、最後に四捨五入する。最低でも 1
static func roll(attack_power: int, defense: int = 0, critical_multiplier: float = 1.0) -> int:
	var reduced := attack_power * DEFENSE_SCALE / (DEFENSE_SCALE + maxi(defense, 0))
	return maxi(roundi(reduced * randf_range(1.0 - VARIANCE, 1.0 + VARIANCE) * critical_multiplier), 1)


## [param rate]（0〜1）の確率で会心にする。会心なら [param critical_damage] を、そうでなければ 1.0 を返す（ダメージに掛ける倍率）
static func roll_critical(rate: float, critical_damage: float) -> float:
	return critical_damage if randf() < rate else 1.0
