#!/usr/bin/env bash
# 他の AI CLI に読み取り専用で質問する。
# 使い方: ask.sh <codex|grok|agy|all|カンマ区切りの組み合わせ> <prompt-file> [cwd]
#   all: codex と agy を並列で実行する。grok は利用ポリシー上グレーなので all に含めない。
#        grok も含めるときは "codex,grok,agy" のように明示する
#   prompt-file: 質問と材料（diff・ファイル内容など）をまとめたテキスト
#   cwd: AI が参照してよい作業ディレクトリ（省略時はカレント）
# 環境変数: ASK_AI_TIMEOUT（1 プロバイダあたりの秒数、既定 600）
# 終了コード: 0 = 全プロバイダ成功、1 = いずれか失敗（回答が空の場合も含む）、2 = 使い方の誤り
# macOS 標準の bash 3.2 で動くように書く（配列や新しい構文は使わない）。
set -euo pipefail
# CDPATH があると cd が別のディレクトリへ移動し、パスを標準出力にも書いてしまう
unset CDPATH

ALL_PROVIDERS="codex agy"
# headless ではシェルコマンドの実行が自動で拒否され、拒否されると agy は何も出力せずに終わる。
# そのため、コマンドを使わずにファイル読み取りか材料だけで答えるよう前置きで頼む
AGY_PREFIX="これは相談への回答依頼です。実装計画や計画ファイルは作らず、回答本文だけをこのチャットに直接書いてください。この環境ではシェルコマンドを実行できません。コマンドは使わず、ファイルの読み取りか、以下に含まれる材料だけで答えてください。"

usage() { echo "usage: ask.sh <codex|grok|agy|all|codex,grok,...> <prompt-file> [cwd]" >&2; exit 2; }

[ $# -ge 2 ] && [ $# -le 3 ] || usage
provider=$1
prompt_file=$2
cwd=${3:-$PWD}
limit=${ASK_AI_TIMEOUT:-600}

# 実行するプロバイダの一覧（空白区切り、重複なし）を作る
if [ "$provider" = all ]; then
  providers=$ALL_PROVIDERS
else
  providers=
  for p in $(printf '%s' "$provider" | tr ',' ' '); do
    case "$p" in codex|grok|agy) ;; *) echo "unknown provider: $p" >&2; usage ;; esac
    case " $providers " in *" $p "*) ;; *) providers="${providers:+$providers }$p" ;; esac
  done
  [ -n "$providers" ] || usage
fi
# 先頭が 0 の値（"00" など）は timeout が 0 秒 = 無制限と解釈するので受け付けない
case "$limit" in ''|*[!0-9]*|0*) echo "ASK_AI_TIMEOUT must be a positive integer without leading zeros: $limit" >&2; exit 2 ;; esac
[ -f "$prompt_file" ] && [ -r "$prompt_file" ] || { echo "cannot read prompt file: $prompt_file" >&2; exit 2; }
[ -s "$prompt_file" ] || { echo "prompt file is empty: $prompt_file" >&2; exit 2; }
[ -d "$cwd" ] || { echo "not a directory: $cwd" >&2; exit 2; }

# cd した後でも参照できるよう絶対パスにする
prompt_file=$(cd -- "$(dirname -- "$prompt_file")" && pwd)/$(basename -- "$prompt_file")
cwd=$(cd -- "$cwd" && pwd) || { echo "cannot cd to ${3:-$PWD}" >&2; exit 2; }

# agy はプロンプトを引数でしか受け取らない。OS の上限（ARG_MAX）は引数と環境変数の合計にかかるので、
# 環境変数の分と余裕（前置き・他の引数・ポインタ）を引いた残りを上限にする
agy_max_bytes() {
  echo $(( $(getconf ARG_MAX) - $(env | wc -c) - 16384 ))
}
agy_check_size() {
  local size max
  size=$(wc -c <"$prompt_file" | tr -d ' ')
  max=$(agy_max_bytes)
  if [ "$size" -gt "$max" ]; then
    echo "prompt too large for agy: ${size} bytes (max ${max} with the current environment)" >&2
    return 2
  fi
  # 引数には NUL バイトを含められない（含むと黙って切り捨てられる）
  if [ "$(tr -d '\000' <"$prompt_file" | wc -c | tr -d ' ')" != "$size" ]; then
    echo "prompt for agy must not contain NUL bytes" >&2
    return 2
  fi
}
if [ "$providers" = agy ]; then
  agy_check_size || exit 2
fi

tmp=$(mktemp -d "${TMPDIR:-/tmp}/ask-ai.XXXXXX") || { echo "mktemp failed" >&2; exit 1; }

# 子孫プロセスをまとめて止める（中断時に AI CLI が裏で動き続けないように）
kill_tree() {
  local child
  for child in $(pgrep -P "$1" 2>/dev/null || true); do kill_tree "$child"; done
  kill "$1" 2>/dev/null || true
}
cleanup() {
  local child f
  for child in $(pgrep -P $$ 2>/dev/null || true); do kill_tree "$child"; done
  # 親が先に終わって付け替えられた子孫も、timeout が作ったプロセスグループごと止める
  for f in "$tmp"/*.pgid; do
    [ -f "$f" ] && kill -TERM -- "-$(cat "$f")" 2>/dev/null || true
  done
  rm -rf -- "$tmp"
}
trap cleanup EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

# timeout 付きでコマンドを実行する。使い方: run_timed <name> <stdin-file> <command> [args...]
# timeout は自分をリーダーとするプロセスグループを作り、CLI とその子孫をそこに入れる。
# CLI が終わった後にそのグループへ TERM を送り、CLI が残した子プロセスも止める
# （setsid などで別のグループに移ったものは対象外）。
run_timed() {
  local name=$1 input=$2 tpid rc=0
  shift 2
  timeout -k 10 "$limit" "$@" <"$input" &
  tpid=$!
  echo "$tpid" >"$tmp/$name.pgid"
  wait "$tpid" || rc=$?
  kill -TERM -- "-$tpid" 2>/dev/null || true
  rm -f -- "$tmp/$name.pgid"
  return "$rc"
}

# 各 CLI を読み取り専用で実行する。標準出力 = 回答、標準エラー = 診断。
# `|| rc=$?` の左側から呼ばれるので set -e は効かない。失敗は明示的に return する。
run_one() {
  cd -- "$cwd" || { echo "cannot cd to $cwd" >&2; return 2; }
  case "$1" in
    codex)
      # プロンプトは stdin（"-"）から渡す。引数長の上限や、先頭 "-" をオプションと取り違えるのを避けるため
      run_timed codex "$prompt_file" codex exec --sandbox read-only --skip-git-repo-check -
      ;;
    grok)
      # plan モードだけでは書き込みを止められないので、OS のサンドボックスでも書き込みを止める
      # （macOS では ~/.grok と一時ディレクトリへの書き込みは残る）。
      # サブエージェントは plan の制限を受けないので無効にする
      run_timed grok /dev/null grok --sandbox read-only --no-subagents --permission-mode plan \
        --prompt-file "$prompt_file"
      ;;
    agy)
      # -p= の形にして、先頭 "-" をオプションと取り違えないようにする。
      # --disable-slash-commands は付けない。付けると --mode plan が無効になる（agy が警告を出す）。
      # プロンプトは必ず日本語の前置きで始まるので、スラッシュコマンドと解釈されることはない。
      # plan モードは放っておくと計画ファイルを作って承認待ちになるため、前置きで直接回答させる。
      # 既定モードは headless でも確認なしにファイルを書くので使わない。
      local prompt
      agy_check_size || return 2
      # $(...) は末尾の改行を削るので、番兵の x を付けてから外す
      prompt="$(printf '%s\n\n' "$AGY_PREFIX"; cat -- "$prompt_file"; printf x)"
      prompt=${prompt%x}
      run_timed agy /dev/null agy --mode plan --sandbox -p="$prompt"
      ;;
  esac
}

# 1 プロバイダを実行し、出力・診断・終了コードを $tmp に残す。
# 正常終了でも回答が空（空白だけ）なら失敗として扱う
run_capture() {
  local p=$1 rc=0
  ( run_one "$p" ) >"$tmp/$p.out" 2>"$tmp/$p.err" || rc=$?
  if [ "$rc" = 0 ] && ! grep -q '[^[:space:]]' "$tmp/$p.out"; then
    echo "empty answer from $p" >>"$tmp/$p.err"
    rc=3
  fi
  echo "$rc" >"$tmp/$p.rc"
}

case "$providers" in *" "*) multi=1 ;; *) multi=0 ;; esac
if [ "$multi" = 1 ]; then
  for p in $providers; do
    run_capture "$p" &
  done
  wait || true
  status=0
  for p in $providers; do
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

run_capture "$providers"
rc=$(cat "$tmp/$providers.rc")
cat "$tmp/$providers.out"
if [ "$rc" != 0 ]; then
  echo "--- $providers failed (exit $rc), stderr (last 20 lines) ---" >&2
  tail -n 20 "$tmp/$providers.err" >&2 || true
  exit 1
fi
