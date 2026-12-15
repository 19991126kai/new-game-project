# 2D_Game_Cy

Godot 4 で作っている、サイバーパンクな世界のローグライク 2D アクションゲームです。
横スクロールで敵を近接攻撃と射撃で倒しながら、ランダムなステージを攻略してボスを目指します。
Steam での配信を目標にしています。

ゲームの方針とイメージ画像は [Docs/concept.md](Docs/concept.md) にまとめています。
画像素材を作るときの決まり（画面サイズ、キャラの大きさなど）は [Docs/art_guidelines.md](Docs/art_guidelines.md) にまとめています。
部屋の地形（床・壁・足場）と飾りの作り方は [Docs/terrain.md](Docs/terrain.md) にまとめています。

## 必要なもの

- [Godot Engine](https://godotengine.org/) 4.7（標準版。.NET 版でなくてよい）
- [Git](https://git-scm.com/) と [Git LFS](https://git-lfs.com/)（Git for Windows には LFS が同梱されています）

## はじめかた

```powershell
git lfs install
git clone https://github.com/19991126kai/new-game-project.git
```

1. Godot を起動し、「インポート」からクローンしたフォルダの `project.godot` を開く
2. 初回は `.godot/` フォルダ（キャッシュ）が自動で作られるので、少し待つ
3. F5 で実行

画像がピンクや真っ白で表示される、または読み込みエラーが出る場合は、LFS のファイルが取得できていません。
フォルダ内で `git lfs pull` を実行してください。

## 操作方法

| 操作 | キー | コントローラー |
|---|---|---|
| 移動 | A / D | 左スティック / 十字キー左右 |
| ジャンプ | Space | A |
| ダッシュ | Shift | RB |
| 近接攻撃 | J | X |
| 射撃 | K | Y |
| リトライ（ゲームオーバー時） | R | Start |

コントローラーのボタン名は Xbox 配置です（PlayStation なら A=×、B=○、X=□、Y=△、RB=R1、Start=OPTIONS）。
レベルアップ画面の強化は、十字キーで選んで A で決定します。

## フォルダ構成

```
project.godot        プロジェクト設定（入力割り当てもここ）
Main.tscn / main.gd  メインシーン。敵の出現、HUD、レベルアップ、ゲームオーバー
Player.tscn / player.gd  プレイヤー。移動、ダッシュ、近接攻撃、射撃
Enemy.tscn / enemy.gd    敵。HP、プレイヤー追跡、撃破演出
CameraShake.gd       カメラの揺れ
Scenes/              弾（bullet）とヒットエフェクト（HitEffect）
Assets/Characters/   キャラクターのスプライト画像
Docs/                企画・設計の資料（Godot には読み込まれない）
```

## Git の運用ルール

ブランチ名・コミットメッセージ・プルリクエストの書き方は、[AGENTS.md の「Git」](AGENTS.md#git) にまとめています（人間・AI 共通）。

- 画像（png / jpg / webp など）、音声（wav / ogg / mp3）、動画（ogv / mp4 / webm）は **Git LFS** で管理しています。
  設定は `.gitattributes` にあり、`git add` するだけで自動的に LFS に入ります。
- `.godot/` はエディタのキャッシュなのでコミットしません（`.gitignore` で除外済み）。
- `*.import` と `*.uid` は**必ずコミット**してください。消すと素材の設定やシーン間の参照が壊れます。
- 改行コードは LF に統一しています（`.gitattributes` で設定済み）。
- 同じ `.tscn`（シーン）を複数人で同時に編集すると衝突しやすいので、作業前に声をかけてください。

## AI アシスタントを使う人へ

- ChatGPT / Codex などを使う人：[AGENTS.md](AGENTS.md) を読み込ませてください（Codex は自動で読みます）
- Claude / Claude Code を使う人：[CLAUDE.md](CLAUDE.md) が自動で読まれます

ルールの本体は `AGENTS.md` にまとめてあり、`CLAUDE.md` はそれを読み込むだけです。
ルールを変えるときは `AGENTS.md` を編集してください。
