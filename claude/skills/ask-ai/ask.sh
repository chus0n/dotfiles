#!/usr/bin/env bash
# 他の AI CLI に読み取り専用で質問する。
# 使い方: ask.sh <codex|grok|agy|all> <prompt-file> [cwd]
#   prompt-file: 質問と材料（diff・ファイル内容など）をまとめたテキスト
#   cwd: AI が参照してよい作業ディレクトリ（省略時はカレント）
# 環境変数: ASK_AI_TIMEOUT（1 プロバイダあたりの秒数、既定 600）
# 終了コード: 0 = 全プロバイダ成功、1 = いずれか失敗、2 = 使い方の誤り
# macOS 標準の bash 3.2 で動くように書く（配列や新しい構文は使わない）。
set -euo pipefail

PROVIDERS="codex grok agy"
MAX_ARG_BYTES=900000   # agy はプロンプトを引数でしか受け取れない（ARG_MAX は約 1MB）

usage() { echo "usage: ask.sh <codex|grok|agy|all> <prompt-file> [cwd]" >&2; exit 2; }

[ $# -ge 2 ] && [ $# -le 3 ] || usage
provider=$1
prompt_file=$2
cwd=${3:-$PWD}
limit=${ASK_AI_TIMEOUT:-600}

case "$provider" in codex|grok|agy|all) ;; *) echo "unknown provider: $provider" >&2; usage ;; esac
case "$limit" in ''|*[!0-9]*|0) echo "ASK_AI_TIMEOUT must be a positive integer: $limit" >&2; exit 2 ;; esac
[ -f "$prompt_file" ] && [ -r "$prompt_file" ] || { echo "cannot read prompt file: $prompt_file" >&2; exit 2; }
[ -s "$prompt_file" ] || { echo "prompt file is empty: $prompt_file" >&2; exit 2; }
[ -d "$cwd" ] || { echo "not a directory: $cwd" >&2; exit 2; }

# cd した後でも参照できるよう絶対パスにする
prompt_file=$(cd -- "$(dirname -- "$prompt_file")" && pwd)/$(basename -- "$prompt_file")
cwd=$(cd -- "$cwd" && pwd)

tmp=$(mktemp -d "${TMPDIR:-/tmp}/ask-ai.XXXXXX") || { echo "mktemp failed" >&2; exit 1; }

# 子孫プロセスをまとめて止める（中断時に AI CLI が裏で動き続けないように）
kill_tree() {
  local child
  for child in $(pgrep -P "$1" 2>/dev/null || true); do kill_tree "$child"; done
  kill "$1" 2>/dev/null || true
}
cleanup() {
  local child
  for child in $(pgrep -P $$ 2>/dev/null || true); do kill_tree "$child"; done
  rm -rf -- "$tmp"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# 各 CLI を読み取り専用で実行する。標準出力 = 回答、標準エラー = 診断
run_one() {
  cd -- "$cwd"
  case "$1" in
    codex)
      # プロンプトは stdin（"-"）から渡す。引数長の上限や、先頭 "-" をオプションと取り違えるのを避けるため
      timeout -k 10 "$limit" codex exec --sandbox read-only --skip-git-repo-check - <"$prompt_file"
      ;;
    grok)
      # plan モードだけでは書き込みを止められないので、OS のサンドボックスでも書き込みを止める
      # （macOS では ~/.grok と一時ディレクトリへの書き込みは残る）。
      # サブエージェントは plan の制限を受けないので無効にする
      timeout -k 10 "$limit" grok --sandbox read-only --no-subagents --permission-mode plan \
        --prompt-file "$prompt_file" </dev/null
      ;;
    agy)
      # agy はプロンプトを引数でしか受け取らない。-p= の形にして、先頭 "-" をオプションと取り違えないようにする。
      # plan モードは放っておくと計画ファイルを作って承認待ちになるため、直接回答させる。
      # 既定モードは headless でも確認なしにファイルを書くので使わない。
      local size prompt
      size=$(wc -c <"$prompt_file" | tr -d ' ')
      if [ "$size" -gt "$MAX_ARG_BYTES" ]; then
        echo "prompt too large for agy: ${size} bytes (max ${MAX_ARG_BYTES})" >&2
        return 2
      fi
      prompt="これは相談への回答依頼です。実装計画や計画ファイルは作らず、回答本文だけをこのチャットに直接書いてください。

$(cat -- "$prompt_file")"
      timeout -k 10 "$limit" agy --mode plan --sandbox --disable-slash-commands -p="$prompt" </dev/null
      ;;
  esac
}

# 1 プロバイダを実行し、出力・診断・終了コードを $tmp に残す
run_capture() {
  local p=$1 rc=0
  ( run_one "$p" ) >"$tmp/$p.out" 2>"$tmp/$p.err" || rc=$?
  echo "$rc" >"$tmp/$p.rc"
}

if [ "$provider" = all ]; then
  for p in $PROVIDERS; do
    run_capture "$p" &
  done
  wait || true
  status=0
  for p in $PROVIDERS; do
    rc=$(cat "$tmp/$p.rc" 2>/dev/null || echo missing)
    echo "===== $p (exit $rc) ====="
    cat "$tmp/$p.out" 2>/dev/null || true
    if [ "$rc" != 0 ]; then
      status=1
      echo "--- $p stderr (last 20 lines) ---"
      tail -n 20 "$tmp/$p.err" 2>/dev/null || true
    fi
    echo
  done
  exit "$status"
fi

run_capture "$provider"
rc=$(cat "$tmp/$provider.rc")
cat "$tmp/$provider.out"
if [ "$rc" != 0 ]; then
  echo "--- $provider failed (exit $rc), stderr (last 20 lines) ---" >&2
  tail -n 20 "$tmp/$provider.err" >&2 || true
  exit 1
fi
