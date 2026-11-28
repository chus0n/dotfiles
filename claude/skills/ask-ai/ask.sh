#!/usr/bin/env bash
# 他の AI CLI に読み取り専用で質問する。
# 使い方: ask.sh <codex|grok|agy|all> <prompt-file> [cwd]
#   prompt-file: 質問と材料（diff・ファイル内容など）をまとめたテキスト
#   cwd: AI が参照してよい作業ディレクトリ（省略時はカレント）
set -u
provider=${1:?provider (codex|grok|agy|all)}
prompt_file=${2:?prompt file}
cwd=${3:-$PWD}
limit=${ASK_AI_TIMEOUT:-600}
prompt=$(cat "$prompt_file")

run_one() {
  case "$1" in
    codex) (cd "$cwd" && timeout "$limit" codex exec --sandbox read-only --skip-git-repo-check "$prompt" 2>/dev/null) ;;
    grok)  (cd "$cwd" && timeout "$limit" grok -p "$prompt" --permission-mode plan </dev/null) ;;
    # agy の plan モードは放っておくと計画ファイルを作って承認待ちになるため、直接回答させる。
    # 既定モードは headless でも確認なしにファイルを書くので使わない。
    agy)   (cd "$cwd" && timeout "$limit" agy --mode plan -p "これは相談への回答依頼です。実装計画や計画ファイルは作らず、回答本文だけをこのチャットに直接書いてください。

$prompt" </dev/null) ;;
    *) echo "unknown provider: $1" >&2; return 2 ;;
  esac
}

if [ "$provider" = all ]; then
  tmp=$(mktemp -d)
  for p in codex grok agy; do
    ( run_one "$p" >"$tmp/$p" 2>&1; echo $? >"$tmp/$p.rc" ) &
  done
  wait
  for p in codex grok agy; do
    echo "===== $p (exit $(cat "$tmp/$p.rc")) ====="
    cat "$tmp/$p"; echo
  done
  rm -rf "$tmp"
else
  run_one "$provider"
fi
