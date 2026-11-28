-- Rex 設定（dotfiles 管理: ~/.config/rex/init.lua -> dotfiles/rex/init.lua）
-- 変更後は `rex config check` で検証し、`rex config reload` で反映する。

-- ペイン分割
rex.bind("cmd+d", "pane.split", { direction = "right" })
rex.bind("cmd+shift+d", "pane.split", { direction = "down" })

-- ペイン移動
rex.bind("cmd+alt+left", "pane.focus.left")
rex.bind("cmd+alt+right", "pane.focus.right")
rex.bind("cmd+alt+up", "pane.focus.up")
rex.bind("cmd+alt+down", "pane.focus.down")

-- ペイン最大化トグル・分割を均等に
rex.bind("cmd+shift+enter", "pane.zoom")
rex.bind("cmd+shift+b", "pane.balance")

-- 許可待ち・完了したタブ（Claude など）の一覧へ
rex.bind("cmd+shift+a", "pane.view_activity")

-- tmux 風コピーモード
rex.bind("cmd+shift+c", "pane.copy_mode.enter")

-- 開発用レイアウト: 左 60% に Claude、右上にシェル、右下にシェル
rex.action{
  name = "dev_layout",
  title = "Open Dev Layout (Claude + 2 shells)",
  keywords = "claude layout workspace",
  run = function(ctx, args)
    local shell = function(opts)
      return rex.layout.block{ flavor = "com.superlogical.terminal.shell", options = opts }
    end
    rex.session.new_window{
      layout = rex.layout.horizontal(0.6,
        shell({ initial_input = "claude\n" }),
        rex.layout.vertical(0.5, shell(), shell())),
    }
  end,
}
rex.bind("cmd+shift+l", "dev_layout")
