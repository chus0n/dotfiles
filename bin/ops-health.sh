#!/bin/bash
# Mac mini（Rex サーバー）の常時接続まわりの設定がずれていないか確認する。
# 各チェックは PASS / FIXED / FAIL / SKIP を出す。sudo が要るものは直さず、実行すべきコマンドを表示する。
# 新しく FAIL が出たときだけ macOS の通知を出す（同じ失敗が続いても毎回は通知しない）。
#
# 使い方: ops-health.sh [--no-fix]
#   launchd からは 30 分ごとに実行（launchd/com.chus0n.ops-health.plist）。

set -u

FIX=1
[ "${1:-}" = "--no-fix" ] && FIX=0

CLAUDE_DIR="${OPS_HEALTH_CLAUDE_DIR:-$HOME/.claude}"
DOTFILES="${OPS_HEALTH_DOTFILES:-$HOME/src/github.com/chus0n/dotfiles}"
STATE_FILE="${OPS_HEALTH_STATE:-$HOME/Library/Caches/ops-health.failures}"
REX="$(command -v rex 2>/dev/null || echo "$HOME/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS/rex")"

failures=()
manual=()

report() { # status name detail
  printf '%-5s %-22s %s\n' "$1" "$2" "${3:-}"
  [ "$1" = "FAIL" ] && failures+=("$2")
}

# --- 電源（sudo が必要なので直さない） ---
pm_value() { pmset -g | awk -v k="$1" '$1==k {print $2; exit}'; }

v=$(pm_value sleep)
if [ "$v" = "0" ]; then report PASS pmset-sleep "sleep=0"
else report FAIL pmset-sleep "sleep=${v:-?}（スリープすると Rex の Tailscale も止まる）"
     manual+=("sudo pmset -c sleep 0        # 電源接続時にスリープしない"); fi

v=$(pm_value autorestart)
if [ "$v" = "1" ]; then report PASS pmset-autorestart "autorestart=1"
else report FAIL pmset-autorestart "autorestart=${v:-?}"
     manual+=("sudo pmset -a autorestart 1  # 停電から復帰したら自動で起動"); fi

# --- Rex ---
if pgrep -xq Rex; then report PASS rex-app "起動中"
elif [ $FIX = 1 ] && open -a Rex && sleep 5 && pgrep -xq Rex; then report FIXED rex-app "Rex を起動した"
else report FAIL rex-app "Rex.app が起動していない"; fi

items=$(osascript -e 'tell application "System Events" to get the name of every login item' 2>/dev/null)
if [ $? -ne 0 ]; then report SKIP rex-login-item "System Events に問い合わせできない（オートメーションの許可がない）"
elif printf '%s' "$items" | tr ',' '\n' | sed 's/^ *//' | grep -qx Rex; then report PASS rex-login-item "ログイン項目にある"
elif [ $FIX = 1 ] && osascript -e 'tell application "System Events" to make login item at end with properties {path:"/Applications/Rex.app", hidden:false}' >/dev/null 2>&1; then
  report FIXED rex-login-item "ログイン項目に追加した"
else report FAIL rex-login-item "ログイン項目にない"; fi

status_json=$("$REX" --autostart=false server status --json 2>/dev/null)
ts_state=$(printf '%s' "$status_json" | jq -r '.tailscale.state // "unknown"' 2>/dev/null)
if [ "$ts_state" = "running" ]; then
  report PASS rex-tailscale "$(printf '%s' "$status_json" | jq -r '.tailscale.dns_name')"
elif [ -z "$status_json" ]; then
  report FAIL rex-tailscale "Rex サーバーに接続できない"
elif [ $FIX = 1 ] && "$REX" --autostart=false server tailscale on >/dev/null 2>&1 && sleep 5 &&
     [ "$("$REX" --autostart=false server status --json 2>/dev/null | jq -r '.tailscale.state')" = "running" ]; then
  report FIXED rex-tailscale "Serve over Tailscale をオンにした"
  status_json=$("$REX" --autostart=false server status --json 2>/dev/null)
else
  report FAIL rex-tailscale "state=${ts_state}"
fi

https_state=$(printf '%s' "$status_json" | jq -r '.tailscale.https.state // "unknown"' 2>/dev/null)
if [ "$https_state" = "available" ]; then report PASS tailnet-https "HTTPS 証明書が使える"
else report FAIL tailnet-https "state=${https_state}（iPhone の QR ペアリングが失敗する原因）"
     manual+=("# https://login.tailscale.com/admin/dns で MagicDNS と HTTPS Certificates をオン → Rex の Settings > Server > Remote Address で Retry"); fi

# --- Claude Code の設定（dotfiles への symlink と、不要な hook の再登録） ---
broken=()
for f in CLAUDE.md settings.json statusline-command.sh agents; do
  target=$(readlink "$CLAUDE_DIR/$f" 2>/dev/null)
  [ "$target" = "$DOTFILES/claude/$f" ] || broken+=("$f")
done
if [ ${#broken[@]} -eq 0 ]; then report PASS claude-symlinks "dotfiles を指している"
else report FAIL claude-symlinks "symlink でなくなった: ${broken[*]}"
     manual+=("# $CLAUDE_DIR の ${broken[*]} が普通のファイルに置き換わった。dotfiles/claude/ 側と diff を取って取り込んでから ln -sf で戻す"); fi

if [ -f "$CLAUDE_DIR/settings.json" ] && jq -e '[.hooks // {} | .. | .command? // empty | tostring | test("ORCA|orca|herdr")] | any' "$CLAUDE_DIR/settings.json" >/dev/null 2>&1; then
  report FAIL claude-stale-hooks "Orca か herdr の hook が settings.json に戻っている"
  manual+=("# Orca / herdr を起動すると hook が再インストールされる。アプリ側の Claude Code 連携を切るかアンインストールしてから settings.json を掃除する")
else report PASS claude-stale-hooks "Orca / herdr の hook はない"; fi

# --- まとめ ---
if [ ${#manual[@]} -gt 0 ]; then
  echo
  echo "手動で対応が必要（sudo はターミナルで実行）:"
  printf '  %s\n' "${manual[@]}"
fi

# 新しく失敗したものだけ通知する
prev=$(cat "$STATE_FILE" 2>/dev/null)
now=$(printf '%s\n' "${failures[@]+"${failures[@]}"}" | sed '/^$/d' | sort)
new=$(comm -13 <(printf '%s\n' "$prev" | sed '/^$/d') <(printf '%s\n' "$now" | sed '/^$/d'))
mkdir -p "$(dirname "$STATE_FILE")"
printf '%s\n' "$now" > "$STATE_FILE"
if [ -n "$new" ] && [ -z "${OPS_HEALTH_NO_NOTIFY:-}" ]; then
  osascript -e "display notification \"$(echo $new)\" with title \"ops-health: FAIL\"" >/dev/null 2>&1 || true
fi

[ ${#failures[@]} -eq 0 ]
