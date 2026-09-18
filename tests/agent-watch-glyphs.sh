#!/usr/bin/env bash
set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

# 只加载待测函数，避免启动真正的 tmux watcher。
eval "$(sed -n '/^codex_glyph()/,/^}/p' "$ROOT/bin/agent-watch")"

assert_glyph() {
  local expected="$1"
  local input="$2"
  local actual
  actual=$(codex_glyph "$input")
  if [ "$actual" != "$expected" ]; then
    printf 'expected %s, got %s for: %s\n' "$expected" "$actual" "$input" >&2
    return 1
  fi
}

assert_glyph "🟢" "• Waiting for background terminal"
assert_glyph "🟢" "  • WAITING FOR BACKGROUND TERMINALS (2m 10s)"
assert_glyph "🟡" "› User mentioned: Waiting for background terminal"
assert_glyph "🟢" "• Working (12s • esc to interrupt)"
assert_glyph "🔴" "Would you like to continue?"

# 新版 Codex 在执行中可能继续显示输入框；pane_title 的 spinner 才表示在跑。
[ "$(codex_glyph $'• I’m tracking some log details…\n\n› Ask Codex to do anything' '⠙ 检查 Codex 执行状态 | tui-agent-hud')" = "🟢" ]
[ "$(codex_glyph $'• I’m tracking some log details…\n\n› Ask Codex to do anything' '检查 Codex 执行状态 | tui-agent-hud')" = "🟡" ]

eval "$(sed -n '/^pick_agent()/,/^}/p; /^is_cc_pane()/,/^}/p' "$ROOT/bin/agent-watch")"
PANE=%1
AGENT=auto
pane_cmd() { printf '%s\n' "$HUD_TEST_COMMAND"; }
tmux() { [ "$1" = capture-pane ] && printf '%s\n' "$HUD_TEST_CAPTURE"; }
HUD_TEST_COMMAND=Python
HUD_TEST_CAPTURE='Ask Codex to do anything'
[ "$(pick_agent)" = codex ]
is_cc_pane
HUD_TEST_CAPTURE='ordinary Python output'
if is_cc_pane; then
  echo 'ordinary Python pane was incorrectly recognized as an agent' >&2
  exit 1
fi

echo "agent-watch glyph checks passed"
