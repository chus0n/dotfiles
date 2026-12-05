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
-- Vim 風（HHKB だと矢印キーに Fn が要るため）
rex.bind("ctrl+cmd+h", "pane.focus.left")
rex.bind("ctrl+cmd+j", "pane.focus.down")
rex.bind("ctrl+cmd+k", "pane.focus.up")
rex.bind("ctrl+cmd+l", "pane.focus.right")

-- ペイン最大化トグル・分割を均等に
rex.bind("cmd+shift+enter", "pane.zoom")
rex.bind("cmd+shift+b", "pane.balance")

-- 許可待ち・完了したタブ（Claude など）の一覧へ
rex.bind("cmd+shift+a", "pane.view_activity")

-- tmux 風コピーモード
rex.bind("cmd+shift+c", "pane.copy_mode.enter")

-- 開発用レイアウト: 左 60% に Claude、右上にシェル、右下にシェル
local function dev_layout(cwd, label)
  local shell = function(opts)
    opts = opts or {}
    opts.cwd = cwd
    return rex.layout.block{ flavor = "com.superlogical.terminal.shell", options = opts }
  end
  rex.session.new_window{
    window_label = label,
    layout = rex.layout.horizontal(0.6,
      shell({ initial_input = "claude\n" }),
      rex.layout.vertical(0.5, shell(), shell())),
  }
end

rex.action{
  name = "dev_layout",
  title = "Open Dev Layout (Claude + 2 shells)",
  keywords = "claude layout workspace",
  run = function(ctx, args)
    dev_layout(nil, nil)
  end,
}
rex.bind("cmd+shift+l", "dev_layout")

-- プロジェクトを選んで開発用レイアウトを開く
-- 候補: ~/src/<host>/<owner>/<repo> と ~/Documents/sandbox/* （更新が新しい順）
rex.action{
  name = "dev_layout_project",
  title = "Open Dev Layout in Project…",
  keywords = "claude layout workspace project directory repo",
  args = { dir = "string?" },
  run = function(ctx, args)
    local home = os.getenv("HOME")
    local dir = args.dir
    if dir == nil then
      local r = rex.exec({ "sh", "-c",
        'ls -dt "$HOME"/src/*/*/*/ "$HOME"/Documents/sandbox/*/ 2>/dev/null' })
      if r == nil or r.stdout == "" then return end
      local items = {}
      for line in r.stdout:gmatch("[^\n]+") do
        local path = line:gsub("/$", "")
        table.insert(items, {
          id = path,
          title = path:match("([^/]+)$"),
          subtitle = path:gsub("^" .. home:gsub("%p", "%%%0"), "~"),
          icon = "folder",
        })
      end
      local picked = rex.ui.pick{
        title = "Open dev layout in project",
        placeholder = "Filter projects",
        items = items,
        allow_other = true,
      }
      if picked == nil then return end
      if type(picked) == "table" then
        dir = picked.text:gsub("^~", home)
      else
        dir = picked
      end
    end
    dev_layout(dir, dir:match("([^/]+)/?$"))
  end,
}
rex.bind("cmd+shift+o", "dev_layout_project")

-- ペインのサイズ変更モード（Ctrl+Cmd+R で入り、矢印か H/J/K/L で変更、Esc / Enter で抜ける）
-- ※ cmd+r は既定で session.refresh なので避けている
rex.mode("resize", { exclusive = true })
rex.bind("ctrl+cmd+r", "client.mode.enter", { name = "resize" })
rex.bind("resize/left", "pane.resize", { direction = "left" })
rex.bind("resize/right", "pane.resize", { direction = "right" })
rex.bind("resize/up", "pane.resize", { direction = "up" })
rex.bind("resize/down", "pane.resize", { direction = "down" })
rex.bind("resize/shift+left", "pane.resize", { direction = "left", amount = 15 })
rex.bind("resize/shift+right", "pane.resize", { direction = "right", amount = 15 })
rex.bind("resize/shift+up", "pane.resize", { direction = "up", amount = 15 })
rex.bind("resize/shift+down", "pane.resize", { direction = "down", amount = 15 })
-- サイズ変更モードでも H/J/K/L（Shift で大きく）
for key, dir in pairs({ h = "left", j = "down", k = "up", l = "right" }) do
  rex.bind("resize/" .. key, "pane.resize", { direction = dir })
  rex.bind("resize/shift+" .. key, "pane.resize", { direction = dir, amount = 15 })
end
rex.bind("resize/=", "pane.balance")
rex.bind("resize/enter", "client.mode.exit")

-- セッションの前後切り替え（shift+cmd+[ / ] は既定でタブ切り替えなので Ctrl+Cmd にする）
rex.bind("ctrl+cmd+]", "session.next")
rex.bind("ctrl+cmd+[", "session.previous")

-- 再開ルール: 再起動後に復元した Claude Code では権限確認を元に戻す
rex.set("resume.trust.claude.flags.--dangerously-skip-permissions", "drop")
