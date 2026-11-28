---
name: ask-ai
description: Codex・Grok・Antigravity（Gemini）など他の AI CLI に読み取り専用で質問し、回答を比較・要約する。「Codex に聞いて」「Grok/Gemini/Antigravity の意見も」「他の AI にレビューさせて」「3つの AI に聞いて比べて」などセカンドオピニオンが欲しいときに使う。
---

# ask-ai

他の AI CLI を headless・読み取り専用で実行し、その回答を Claude が検討してユーザーに返す。

## 使い分け
| 指定 | CLI | 得意なこと |
|---|---|---|
| `codex` | OpenAI Codex | コードレビュー、別視点の実装案 |
| `grok` | Grok Build | X を含む最新の話題、別視点 |
| `agy` | Antigravity（Gemini） | 長いコンテキスト、Google 検索が絡む調査 |
| `all` | 3つを並列 | 比較したいとき |

ユーザーが AI を指定しなければ、内容に合うものを 1 つ選ぶ。「比べて」「みんなに」なら `all`。

## 手順
1. スクラッチパッドにプロンプトファイルを書く。他の AI はこの会話を知らないので、**前提・質問・材料（diff、関連コード、エラーログなど）をすべて埋め込む**。回答形式（箇条書き、根拠付きなど）も指定する。秘密情報（トークン、`.env` の中身など）は入れない。
2. 実行する（長いときは数分かかる。`ASK_AI_TIMEOUT` 秒で打ち切り、既定 600）:
   ```sh
   ~/.claude/skills/ask-ai/ask.sh <codex|grok|agy|all> <prompt-file> [作業ディレクトリ]
   ```
   作業ディレクトリを渡すと、各 AI がそこを読んで調べられる（書き込みはできない）。
   終了コードは 0 = 全部成功、1 = どれかが失敗（失敗した AI の stderr の末尾も出力される）、2 = 使い方の誤り。
   `all` で一部が失敗しても、成功した AI の回答は使ってよい。失敗した AI と理由はユーザーに伝える。
3. 回答をそのまま貼らず、Claude が検証して返す: 一致点・食い違い・Claude 自身の見解を分け、明らかな誤りは指摘する。どの AI の意見かは明記する。

## 注意
- `ask.sh` を通さずに直接 CLI を呼ばない。読み取り専用の設定（codex `--sandbox read-only`、grok `--sandbox read-only --no-subagents --permission-mode plan`、agy `--mode plan --sandbox`）は `ask.sh` にまとめてある。実装を任せたい場合は、Rex のペインで TUI を起動する方法をユーザーに提案する。
- 認証エラーが出たら、ユーザーに再ログインを頼む（`codex login`、`grok login`、`agy` を TTY で起動）。`!` からはブラウザ認証が通らないので、Rex のペインで実行してもらう。
- 材料は必ずプロンプトファイルに含める（agy と grok は stdin を読まない）。agy はプロンプトを引数で渡すため約 900KB が上限。超える場合は材料を絞るか、作業ディレクトリを渡して AI 自身に読ませる。
- agy の既定モードは headless でも確認なしにファイルを書き換えるので、`--mode plan` を外さない。
