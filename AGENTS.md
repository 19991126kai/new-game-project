# AGENTS.md

AI コーディングアシスタント（Codex、ChatGPT、Claude Code など）向けの共通ルールです。
人間向けの説明は README.md を参照してください。

## プロジェクト概要

- Godot Engine 4.7（GDScript、標準版）の、サイバーパンクなローグライク 2D アクションゲーム（横スクロール）
- 目標は Steam での配信。ゲームの方針は `Docs/concept.md` を参照し、機能を提案・実装するときはそれに沿うこと
- レンダラー：Forward Plus
- メインシーン：`Main.tscn`（`Main` の下に、一時停止で止まる `World` と、止まらない `HUD` がある。プレイヤーと部屋は `World` の下に置く）
- 主なスクリプト
  - `main.gd`：ゲーム全体の進行役。部屋の入れ替えと暗転、HUD、撃破数と経験値、レベルアップ時の強化選択、一時停止、ゲームオーバーとリトライ
  - `Scenes/rooms/room.gd`（`Room`）：1 部屋分の処理。敵はウェーブ（`EnemySpawns/Wave*`）ごとに出す。各ウェーブには始まる地点の目印（`Trigger` という名前の Marker2D）を 1 つと出現位置（それ以外の Marker2D）を置き、前のウェーブを倒しきってからプレイヤーが目印の x を越えると次が出る（出現位置は目印の後ろに置いてもよい）。最後のウェーブを倒したら出口を開く。戦闘部屋のシーンは `Scenes/rooms/room_*.tscn`（`main.gd` の `ROOM_SCENES` からランダムに選ぶ）。ボス戦は必ずボス部屋 `Scenes/rooms/room_boss.tscn` で行い、最初のウェーブの最初の出現位置にボスが出る
  - `Scenes/rooms/room_exit.gd`（`RoomExit`）：部屋の出口。`is_hard_route` で強いルートかどうかを決める
  - `player.gd`（`Player`）：移動、ジャンプ、ダッシュ（残像つき）、斬撃、射撃。攻撃ごとに「出している間も動けるか」を `BASE_MOVABLE_ATTACKS` で決める（スキルの `movable_attacks` でも動けるようにできる）
  - `attack_type.gd`（`AttackType`）：攻撃の種類（斬撃・射撃。打撃などはここに足す）
  - `damage.gd`（`Damage`）：攻撃力と防御力からダメージを決める（`Damage.roll()`）。攻撃力を「× `DEFENSE_SCALE` ÷ (`DEFENSE_SCALE` + 防御力)」で減らし、その ±`VARIANCE` でばらつかせ、会心なら会心ダメージの倍率を掛ける（会心かどうかは攻撃する側が `Damage.roll_critical()` で決める）。ダメージは受ける側が自分の防御力で計算する（敵は `receive_hit()`、プレイヤーは `receive_attack()` に攻撃力を渡す）。プレイヤーは斬撃と射撃の攻撃力を別々に持つ
  - `enemy.gd`（`Enemy`）：HP、プレイヤー追跡、撃破時の演出（`defeated` シグナル）。強さの段階（`Rank`：通常・中ボス・仮ボス）で HP・攻撃・色が変わる
  - `CameraShake.gd`：カメラの揺れ（`shake(strength, duration)`）
  - `Scenes/bullet.gd`、`Scenes/HitEffect.gd`：弾とヒットエフェクト
  - `input_device.gd`（オートロード `InputDevice`）：今使っている入力機器（キーボード / Xbox / PlayStation / Nintendo）を見張り、変わったら `changed` シグナルを出す
  - `Scenes/ui/action_icon.gd`（`ActionIcon`）：操作のアイコン。`action` に入力アクション名を入れて置けば、入力機器に合わせたキーやボタンを描く。操作の案内を出すときはこれを使い、キー名を文字で直接書かない

## コーディング規約

人間・AI 共通のルール。ここにない細かい書き方は [Godot 公式の GDScript スタイルガイド](https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/gdscript_styleguide.html) に従う。既存のコードで守れていないところは、そのファイルを触るついでに直していく。

### 基本

- Godot 4 の書き方を使う（`@onready`、`@export`、`signal`、`create_tween()` など）。Godot 3 の書き方（`onready var`、`yield` など）は使わない
- インデントはタブ。ファイルは UTF-8（BOM なし）、改行は LF
- 入力は `project.godot` の入力アクション名（`move_left`、`move_right`、`jump`、`dash`、`attack`、`shoot`、`retry`）を使い、キーを直接書かない（コントローラー対応のため）
- 動作確認用の `print` はコミット前に消す

### 型を書く

変数・引数・戻り値には型を付ける。書き間違いを Godot が実行前に見つけてくれる。

```gdscript
var hp: int = 5
var direction := 1.0  # 右辺から型が明らかなら := でよい
func take_damage(damage: int) -> void:
```

### 名前の付け方

| 種類 | 書き方 | 例 |
| --- | --- | --- |
| 定数 | 大文字のスネークケース | `DASH_SPEED` |
| 変数・関数・シグナル | 小文字のスネークケース | `max_hp`、`take_damage()`、`defeated` |
| ノード名・クラス名 | パスカルケース | `Player`、`HitEffect` |
| ファイル名・フォルダ名 | 小文字のスネークケース | `camera_shake.gd` |

- 値が変わるものは定数にしない。例：強化で増える最大 HP は `MAX_HP` ではなく `max_hp`
- ファイル名のルールは新しく作るファイルから適用する。既存ファイルの名前を変えるときは、参照が壊れないよう Godot エディタ上で行う

### 数値の直書きをしない

調整用の数値（速さ、時間、ダメージ、範囲など）は、スクリプト先頭に `const` で名前を付けて定義する。エディタから調整したい値は `@export` でよい。

### 作りの方針

- スクリプトの間のやりとりはシグナルで行い、他のスクリプトの変数を直接読み書きしない
- スキル・アイテムの中身はデータ（Resource など）として定義し、1 つごとに関数を作らない。追加が「データを 1 つ足すだけ」になるようにする
- YAGNI の原則に従う。頼まれたことに今必要な分だけを作り、「後で使いそう」な機能や設定項目を先回りして作らない。必要になったときに足す

### コメント

- 処理のまとまりの見出しは `# ダッシュ` のように `#` 1 つで書き、前に空行を入れる。`# =====` の飾りや `#region` は使わない
- 外から呼ばれる関数と、調整用の定数・変数には、すぐ上に `##`（ドキュメントコメント）で説明を書く。エディタでマウスを乗せると説明が出る。中だけで使う小さな関数は省いてよい

```gdscript
## ダッシュ中の移動速度（ピクセル/秒）
const DASH_SPEED: float = 850.0

## ダメージを受ける。無敵時間中は何もしない。[param damage] は受けるダメージ量
func take_damage(damage: int) -> void:
```

## 触ってはいけないもの・注意点

- `.godot/` はキャッシュ。読まない・編集しない・コミットしない
- `Docs/` は企画資料で、`.gdignore` により Godot からは無視される。ゲームで使う素材は `Docs/` ではなく `Assets/` に置く
- `*.uid` と `*.import` は Godot が管理するファイル。手で編集せず、削除もしない
- `.tscn` を直接編集するときは、`ext_resource` の `uid` やノードのパスを壊さないよう最小限の変更にする。大きな変更はエディタで行うよう人間に提案する
- `project.godot` の入力設定やシーン構造を変える場合は、変更前に人間に確認する
- 画像・音声・動画は Git LFS 管理（`.gitattributes` 参照）。バイナリファイルを生成・置換する場合はその旨を伝える

## 動作確認

- 自動テストはない。変更後は Godot エディタで実行（F5）して確認するよう人間に伝える
- Godot をコマンドラインから使える環境なら、`godot --headless --path . --quit` でスクリプトの読み込みエラーを確認できる

## Git

人間・AI 共通のルール。

### タグ（Conventional Commits）

ブランチ名・コミットメッセージ・PR タイトルには、次のタグのどれかを使う。

| タグ | 使うとき | 例 |
| --- | --- | --- |
| `feat` | 新しい機能を追加する | `feat: 二段ジャンプを実装` |
| `fix` | バグを直す | `fix: 壁際でダッシュすると埋まる不具合を修正` |
| `docs` | 資料・ドキュメントだけを変える | `docs: 要件定義に敵の種類を追記` |
| `refactor` | 動きを変えずにコードを整理する | `refactor: 射撃処理を関数に分割` |
| `chore` | 設定・ツール・素材の追加など、ゲームの中身以外の作業 | `chore: .gitignore にビルド出力を追加` |
| `style` | 動きを変えない見た目の整形（インデント、空行など） | `style: player.gd のインデントをタブに統一` |
| `perf` | 処理を速く・軽くする | `perf: 敵の索敵処理を軽量化` |

### pull

- コミット・push・ブランチ作成・マージなどの Git 操作をする前に、必ず pull して最新の状態にする
- **コミットと push の直前には毎回**、GitHub に新しい変更が入っていないか確認する（`git fetch` してから `git log HEAD..origin/main` などで、誰が何を変えたかを見る）
  - 新しい変更が入っていたら、自分の作業とぶつかっていないか確かめてから Git 操作を続ける
  - AI は、新しい変更があったかどうかと、あった場合はその内容を人間に伝えてから続ける

### ブランチ

- 原則すべての作業で、最新の `main` からブランチを切る
- ブランチ名は `タグ/やることを英語のケバブケースで`（すべて小文字）
  - 例：`feat/player-mobility-boost`、`fix/dash-wall-clip`、`docs/requirements-enemies`

### コミットメッセージ

- `タグ: 変更内容を簡潔に日本語で` の形にする
  - 例：`feat: プレイヤー機動強化を実装`

### プルリクエスト

- タイトルはコミットメッセージと同じ形にする（例：`feat: プレイヤー機動強化を実装`）
- 本文には最低でも次の見出しを入れる

  ```markdown
  ## 概要
  ## 変更内容
  ```

- Issue を起点に始めた作業なら、本文に `Closes #番号` を書く（マージすると Issue が自動で閉じる）
- 自分の PR は自分でマージしてよい
- マージは「Squash and merge」で行う
- マージしたら、そのブランチは削除する

### 衝突を避けるために

- 同じシーン（`.tscn`）や、画像・音声などの素材を 2 人が同時に編集しない。触るときは事前に声をかける
  - `.tscn` は Git の上では衝突なくマージできても、Godot で開けなくなることがある。LFS の素材はそもそもマージできない

### AI への注意

- 人間に頼まれない限り、コミット・push はしない
