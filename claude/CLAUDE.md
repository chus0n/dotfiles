# 全般
- やり取りは日本語。コミットメッセージも日本語（リポジトリに既存の慣習や CLAUDE.md の決まりがあればそちらに従う。例: 1000-os は英語）。

# Git
- 変更がひとまとまり完成するたびに、説明的なメッセージでコミットして push する（別の指示があればそちらに従う）。
- push 後は `git status` で、タグを作った場合は `git ls-remote --tags origin` でもリモートに届いたことを確認する。
- git-secrets は `init.templatedir` 経由で全リポジトリの commit 時に走る。`--no-verify` で回避しない。

# 環境
- sudo が必要なコマンドは `!` から実行できない（パスワードを入力できない）。必要なものを 1 つのコピペ可能なブロックにまとめ、各行に何をするかのコメントを付けて提示し、ユーザーが自分のターミナルで実行する。
- `claude mcp add` で MCP サーバーを追加した後は、Claude Code を再起動しないと `/mcp` に出てこない。追加したらその旨を伝える。
- ターミナルは Rex。Claude Code 関連の設定（`~/.claude/` の CLAUDE.md・settings.json など）は dotfiles リポジトリ `~/src/github.com/chus0n/dotfiles` で管理し、symlink で配置している。編集したら dotfiles 側でコミットして push する。

# タスク管理
- 開発・調査は Linear（チーム `CHU`）、日常（買い物・家事）は Apple リマインダー、日時が決まった予定は Google カレンダーに置く。詳しくは vault の `01_knowledge/タスク管理の構成と運用ルール.md`。
- Linear に作業を追加するときは、似た issue がないか先に確かめ、ラベル（`dev`・`research`・`setup`）を付けて Backlog に入れる。関係する vault のノートやリポジトリがあれば説明欄にパスを書く。
- 手順が3つ以上ある、または数週間かかる作業は、Linear のプロジェクトにして手順を issue に分ける。計画や調べたことは vault に書き、プロジェクトの説明欄から参照する。
- 作業が Linear の issue（CHU-xx）に対応しているときは、作業の区切りで状態の更新（In Progress / Done）と、やったことのコメントを提案する。確認なしに状態を変えない。

# Obsidian
- vault は `~/src/github.com/chus0n/obsidian`（git 管理）。構成やルールは vault 内の CLAUDE.md に従う。
- 環境構築・設定変更をしたセッションの最後には、変更内容・理由・元に戻す方法を vault にメモとして残し、コミットして push する（ユーザーが不要と言った場合を除く）。
