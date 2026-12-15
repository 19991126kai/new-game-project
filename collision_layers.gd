class_name CollisionLayers
extends RefCounted
## 当たり判定のレイヤーの割り当て。値はビット（レイヤー 1 が 1、レイヤー 2 が 2、レイヤー 3 が 4 …）。
## プレイヤーと敵、敵どうしは体ではぶつからない（重なってすり抜ける。重なると SoftPush で軽く押し離す）。
## 攻撃は形の重なりで当てるので、この影響は受けない

## 地面・壁・足場（レイヤー 1）
const SOLID: int = 1
## すり抜け床（レイヤー 2）
const ONE_WAY: int = 2
## プレイヤーの体（レイヤー 3）
const PLAYER: int = 4
## 敵の体（レイヤー 4）
const ENEMY: int = 8
