# 全般
- やり取りは日本語。コミットメッセージも日本語（リポジトリに既存の慣習や AGENTS.md の決まりがあればそちらに従う。例: 1000-os は英語）。

# Git
- 変更がひとまとまり完成するたびに、説明的なコミットメッセージを用意する。コミットと push はユーザーの許可範囲で行う。
- push 後は `git status` で、タグを作った場合は `git ls-remote --tags origin` でもリモートに届いたことを確認する。
- git-secrets は `init.templatedir` 経由で全リポジトリの commit 時に走る。`--no-verify` で回避しない。

# 環境
- sudo のパスワード入力が必要なら、各行に説明を付けたコマンドをひとつのブロックで提示する。
- MCP の設定変更後は接続を確認し、未確認の場合は明記する。
- ターミナルは Rex。dotfiles は `~/src/github.com/chus0n/dotfiles`。設定の編集前にシンボリックリンクの参照先を確認する。

# タスク管理
- 開発・調査は Linear（チーム `CHU`）、日常（買い物・家事）は Apple リマインダー、日時が決まった予定は Google カレンダーに置く。詳しくは vault の `01_knowledge/タスク管理の構成と運用ルール.md`。
- Linear に作業を追加するときは、似た issue がないか先に確かめ、ラベル（`dev`・`research`・`setup`）を付けて Backlog に入れる。関係する vault のノートやリポジトリがあれば説明欄にパスを書く。
- 手順が3つ以上ある、または数週間かかる作業は、Linear のプロジェクトにして手順を issue に分ける。計画や調べたことは vault に書き、プロジェクトの説明欄から参照する。
- 作業が Linear の issue（CHU-xx）に対応しているときは、作業の区切りで状態の更新（In Progress / Done）と、やったことのコメントを提案する。確認なしに状態を変えない。

# Obsidian
- vault は `~/src/github.com/chus0n/obsidian`（git 管理）。構成やルールは vault 内の AGENTS.md（なければ CLAUDE.md） に従う。
- 環境構築・設定変更をしたセッションの最後には、変更内容・理由・元に戻す方法を vault にメモとして残し、許可範囲でコミットして push する（ユーザーが不要と言った場合を除く）。
