# AGENTS.md

AI コーディングアシスタント（Codex、ChatGPT、Claude Code など）向けの共通ルールです。
人間向けの説明は README.md を参照してください。

## プロジェクト概要

- Godot Engine 4.7（GDScript、標準版）の、サイバーパンクなローグライク 2D アクションゲーム（横スクロール）
- 目標は Steam での配信。ゲームの方針は `Docs/concept.md` を参照し、機能を提案・実装するときはそれに沿うこと
- レンダラー：Forward Plus
- メインシーン：`Main.tscn`
- 主なスクリプト
  - `main.gd`：敵の出現管理、HUD、撃破数、レベルアップ時の強化選択、ゲームオーバーとリトライ
  - `player.gd`：移動、ジャンプ、ダッシュ（残像つき）、近接攻撃、射撃
  - `enemy.gd`：HP、プレイヤー追跡、撃破時の演出（`defeated` シグナル）
  - `CameraShake.gd`：カメラの揺れ（`shake(strength, duration)`）
  - `Scenes/bullet.gd`、`Scenes/HitEffect.gd`：弾とヒットエフェクト

## コーディング規約

- GDScript は Godot 4 の書き方を使う（`@onready`、`@export`、`signal`、`create_tween()` など）。Godot 3 の書き方（`onready var`、`yield` など）は使わない
- インデントはタブ
- 調整用の数値はスクリプト先頭に `const` で定義する（既存コードに合わせる）
- コメントは日本語でよい
- スクリプトのファイルは UTF-8（BOM なし）、改行は LF で保存する
- 入力は `project.godot` の入力アクション名（`move_left`、`move_right`、`jump`、`dash`、`attack`、`shoot`）を使い、キーを直接書かない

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

- コミットメッセージは日本語でも英語でもよい。何を変えたかが分かるように書く
- 人間に頼まれない限り、コミット・push はしない
