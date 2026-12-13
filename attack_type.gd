class_name AttackType
extends RefCounted
## プレイヤーの攻撃の種類。攻撃ごとの設定（出している間も動けるかなど）を引くのに使う

enum Type {
	MELEE, ## 近接攻撃
	SHOOT, ## 射撃
}
