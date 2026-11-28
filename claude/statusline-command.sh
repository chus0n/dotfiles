#!/bin/sh
# Claude Code Status Line: token usage display

input=$(cat)

# --- Context window usage ---
ctx_used=$(echo "$input" | jq -r '.context_window.used_percentage // empty')

# --- Subscription rate limits ---
five_h=$(echo "$input" | jq -r '.rate_limits.five_hour.used_percentage // empty')
seven_d=$(echo "$input" | jq -r '.rate_limits.seven_day.used_percentage // empty')

# --- Model ---
model=$(echo "$input" | jq -r '.model.display_name // empty')

# --- Build output ---
out=""

if [ -n "$model" ]; then
  out="$model"
fi

if [ -n "$ctx_used" ]; then
  ctx_int=$(printf '%.0f' "$ctx_used")
  if [ "$ctx_int" -ge 80 ]; then
    ctx_color="\033[0;31m"   # red
  elif [ "$ctx_int" -ge 50 ]; then
    ctx_color="\033[0;33m"   # yellow
  else
    ctx_color="\033[0;32m"   # green
  fi
  reset="\033[0m"
  ctx_str=$(printf "${ctx_color}ctx:${ctx_int}%%${reset}")
  if [ -n "$out" ]; then
    out="$out | $ctx_str"
  else
    out="$ctx_str"
  fi
fi

if [ -n "$five_h" ]; then
  five_int=$(printf '%.0f' "$five_h")
  if [ "$five_int" -ge 80 ]; then
    color="\033[0;31m"
  elif [ "$five_int" -ge 50 ]; then
    color="\033[0;33m"
  else
    color="\033[0;32m"
  fi
  reset="\033[0m"
  five_str=$(printf "${color}5h:${five_int}%%${reset}")
  if [ -n "$out" ]; then
    out="$out | $five_str"
  else
    out="$five_str"
  fi
fi

if [ -n "$seven_d" ]; then
  week_int=$(printf '%.0f' "$seven_d")
  if [ "$week_int" -ge 80 ]; then
    color="\033[0;31m"
  elif [ "$week_int" -ge 50 ]; then
    color="\033[0;33m"
  else
    color="\033[0;32m"
  fi
  reset="\033[0m"
  week_str=$(printf "${color}7d:${week_int}%%${reset}")
  if [ -n "$out" ]; then
    out="$out | $week_str"
  else
    out="$week_str"
  fi
fi

printf '%s' "$out"
