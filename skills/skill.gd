class_name Skill
extends Resource
## パッシブスキル 1 つ分のデータ。
## res://skills/data/ に .tres を 1 つ置くと、レベルアップの候補に自動で加わる

## 選択画面に出す名前
@export var display_name: String = ""
## 選択画面に出す説明
@export_multiline var description: String = ""
## 能力値を変える効果
@export var modifiers: Array[StatModifier] = []
## 「〇〇したとき△△する」効果
@export var triggered_effects: Array[TriggeredEffect] = []
## 出している間も動けるようになる攻撃。ふつうは動けない攻撃（近接攻撃など）を、このスキルで動けるようにする
@export var movable_attacks: Array[AttackType.Type] = []
