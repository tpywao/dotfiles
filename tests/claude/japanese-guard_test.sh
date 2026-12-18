#! /bin/sh
# claude/hooks/japanese-guard.py の配線と、取り込んだ hook が手元で動くことを検証する。
#
#   sh tests/claude/japanese-guard_test.sh
#
# 判定の細部は上流のテストが見ている。ここで見るのは、settings.json から呼ばれる形で
# 実行でき、差し戻す・通すの両方が期待どおりに出ること。
# 入力に transcript_path を入れないので、最終回答の書き込みを待つ処理（既定 3 秒）は走らない。

DOTFILES=$(cd "$(dirname "$0")/../.." && pwd -P)
HOOK="$DOTFILES/claude/hooks/japanese-guard.py"
SETTINGS="$DOTFILES/claude/settings.json"
COMMAND='$HOME/.claude/hooks/japanese-guard.py'

ENGLISH='I have finished the refactoring and all of the tests are passing now. Let me know if you need anything else.'
JAPANESE='リファクタリングを終えた。テストはすべて通っている。ほかに必要なものがあれば言ってほしい。'

# テストを流す環境で無効化されていても判定が走るようにする
unset JAPANESE_GUARD_DISABLE

pass_count=0
fail_count=0

fail() {
  fail_count=$((fail_count + 1))
  printf 'FAIL  %s\n' "$1"
}

pass() {
  pass_count=$((pass_count + 1))
}

# stop_payload <最終回答> [<stop_hook_active>]
stop_payload() {
  jq -n --arg msg "$1" --argjson active "${2:-false}" \
    '{hook_event_name: "Stop", last_assistant_message: $msg, stop_hook_active: $active}'
}

# wrap_up_payload <recap>
wrap_up_payload() {
  jq -n --arg recap "$1" \
    '{hook_event_name: "PreToolUse", tool_name: "mcp__desktop__wrap_up", tool_input: {recap: $recap}}'
}

# --- 配線 ---
if [ -x "$HOOK" ]; then pass; else fail "実行権限が無い: $HOOK"; fi

if jq -e --arg cmd "$COMMAND" \
  '[.hooks.Stop[].hooks[].command] | index($cmd) != null' "$SETTINGS" >/dev/null; then
  pass
else
  fail "settings.json の hooks.Stop に $COMMAND が無い"
fi

if jq -e --arg cmd "$COMMAND" \
  '[.hooks.PreToolUse[] | select(.matcher == "mcp__.*__wrap_up") | .hooks[].command] | index($cmd) != null' \
  "$SETTINGS" >/dev/null; then
  pass
else
  fail "settings.json の hooks.PreToolUse に matcher mcp__.*__wrap_up の $COMMAND が無い"
fi

# --- Stop ---
out=$(stop_payload "$ENGLISH" | "$HOOK")
if [ "$(printf '%s' "$out" | jq -r '.decision // empty' 2>/dev/null)" = block ]; then
  pass
else
  fail "英語の最終回答を差し戻さない: out=$out"
fi

out=$(stop_payload "$JAPANESE" | "$HOOK")
if [ -z "$out" ]; then pass; else fail "日本語の最終回答を差し戻した: out=$out"; fi

out=$(stop_payload "$ENGLISH" true | "$HOOK")
if [ -z "$out" ]; then pass; else fail "stop_hook_active のときに差し戻した: out=$out"; fi

out=$(stop_payload "$ENGLISH" | JAPANESE_GUARD_DISABLE=1 "$HOOK")
if [ -z "$out" ]; then pass; else fail "JAPANESE_GUARD_DISABLE=1 で差し戻した: out=$out"; fi

# --- PreToolUse（wrap_up） ---
out=$(wrap_up_payload "$ENGLISH" | "$HOOK")
if [ "$(printf '%s' "$out" | jq -r '.hookSpecificOutput.permissionDecision // empty' 2>/dev/null)" = deny ]; then
  pass
else
  fail "英語の wrap_up を止めない: out=$out"
fi

out=$(wrap_up_payload "$JAPANESE" | "$HOOK")
if [ -z "$out" ]; then pass; else fail "日本語の wrap_up を止めた: out=$out"; fi

printf '\n%s passed, %s failed\n' "$pass_count" "$fail_count"
[ "$fail_count" -eq 0 ]
