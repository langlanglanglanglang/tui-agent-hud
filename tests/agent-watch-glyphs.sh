#!/usr/bin/env bash
set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

# 语法检查
bash -n "$ROOT/bin/agent-watch" "$ROOT/bin/agent-hud-title" "$ROOT/bin/stop-agent-watchers" "$ROOT/install.sh" "$ROOT/uninstall.sh"

# 只加载待测函数，避免启动真正的 tmux watcher。
eval "$(sed -n '/^pane_exists()/,/^}/p; /^is_gemini_capture()/,/^}/p; /^pick_agent()/,/^}/p; /^codex_glyph()/,/^}/p; /^is_gemini_prompt_block()/,/^}/p; /^gemini_glyph()/,/^}/p; /^is_cc_pane()/,/^}/p' "$ROOT/bin/agent-watch")"
eval "$(sed -n '/^strip_leading_spinner()/,/^}/p' "$ROOT/bin/agent-hud-title")"

assert_eq() {
  local label="$1"
  local expected="$2"
  local actual="$3"
  if [ "$actual" != "$expected" ]; then
    printf 'FAIL [%s]: expected [%s], got [%s]\n' "$label" "$expected" "$actual" >&2
    return 1
  fi
}

assert_codex() {
  local expected="$1"
  local input="$2"
  local title="${3:-}"
  assert_eq "codex_glyph" "$expected" "$(codex_glyph "$input" "$title")"
}

assert_gemini() {
  local expected="$1"
  local input="$2"
  local title="${3:-}"
  assert_eq "gemini_glyph" "$expected" "$(gemini_glyph "$input" "$title")"
}

# --- codex_glyph ---
assert_codex "🟢" "• Waiting for background terminal"
assert_codex "🟢" "  • WAITING FOR BACKGROUND TERMINALS (2m 10s)"
assert_codex "🟢" $'• Waiting for background terminal\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n'
assert_codex "🟡" "› User mentioned: Waiting for background terminal"
assert_codex "🟢" "• Working (12s • esc to interrupt)"
assert_codex "🔴" "Would you like to continue?"

# 新版 Codex 在执行中可能继续显示输入框；pane_title 的 spinner 才表示在跑。
assert_codex "🟢" $'• I’m tracking some log details…\n\n› Ask Codex to do anything' '⠙ 检查 Codex 执行状态 | tui-agent-hud'
assert_codex "🟡" $'• I’m tracking some log details…\n\n› Ask Codex to do anything' '检查 Codex 执行状态 | tui-agent-hud'

# --- gemini_glyph (Antigravity CLI `agy` & Google `gemini` CLI) ---
# agy 运行中（带底部大量空行）
assert_gemini "🟢" $'● Running (ls -la)\n⣾  Running command... 1s\n────────────\n>\n────────────\nesc to cancel                    auto · Gemini 4 Neon · high\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n'
assert_gemini "🟢" $'● Running (workflowctl.py)\n⡿  Reading file...\n────────────\n>\n────────────\nesc to cancel                    auto · Gemini 4 Neon · high'
# agy 运行中即使较早正文提过审批字样，也不误判为 🔴
assert_gemini "🟢" $'Earlier log: Approval Required\nline 2\nline 3\nline 4\nline 5\nline 6\nline 7\n⣾  Thinking...\n────────────\n>\n────────────\nesc to cancel                    auto · Gemini 4 Neon · high'
# agy 运行中带长步骤清单（spinner 距底部超过 10 行）或用户正在预输入下一条消息
assert_gemini "🟢" $'⣷  1/6 steps · Reading file... 1s\n  ⎿  ✓ step 1\n     ● step 2\n     ○ step 3\n     ○ step 4\n     ○ step 5\n     ○ step 6\n────────────\n> 跑完再看下测试\n────────────\nesc to cancel                    auto · Gemini 4 Neon · high'
# agy 派发子代理等待回执：主回合底栏已回到 `? for shortcuts`，但下方托盘与底栏计数显示子代理仍在执行 → 🟢
assert_gemini "🟢" $'  已派发第二轮三方方案评审，等待回执。\n────────────\n>\n────────────\n  ● Agent(research: Delivery Plan R2 Reviewer Correctness) · Gemini 4 Neon  Reading file · 3m25s\n  ● Agent(research: Delivery Plan R2 Reviewer Minimality) · Gemini 4 Neon  Running command · 3m26s\n  ● Agent(research: Delivery Plan R2 Reviewer Scope) · Gemini 4 Neon  Running command · 3m27s\n────────────\n? for shortcuts                  auto · Gemini 4 Neon · high · 3 subagent(s)'
# agy 子代理托盘无底线/无底栏截断场景同样识别为 🟢
assert_gemini "🟢" $'  已派发第二轮三方方案评审，等待回执。\n────────────\n>\n────────────\n  ● Agent(research: Delivery Plan R2 Reviewer Correctness) · Gemini 4 Neon  Reading file · 3m25s\n  ● Agent(research: Delivery Plan R2 Reviewer Minimality) · Gemini 4 Neon  Running command · 3m26s'
# agy 子代理执行中，用户同时正在输入、选中文本或打开 `/` 补全 / `!` bash 模式，仍保持 🟢
assert_gemini "🟢" $'────────────\n> 等评审完再合并\n────────────\n  ● Agent(research: Reviewer) · Gemini 4 Neon  Reading file · 1m10s\n────────────\nHold Shift (or Alt) to select text               auto · Gemini 4 Neon · high · 1 subagent(s)'
assert_gemini "🟢" $'  历史正文提过 Approval Required\n────────────\n! ls -la\n────────────\n  ● Agent(research: Reviewer) · Gemini 4 Neon  Reading file · 1m10s\n────────────\n activated bash mode · esc to cancel'
# agy 子代理与主回合同时执行中
assert_gemini "🟢" $'⢿  3/6 steps · Working...\n────────────\n>\n────────────\n  ● Agent(research: Code Scope Reviewer R1) · Gemini 4 Neon  Generating · 4h32m42s\n────────────\nesc to cancel                    auto · Gemini 4 Neon · high · 1 subagent(s)'
# agy 后台命令任务执行中（主回合已结束等待完成通知）→ 🟢
assert_gemini "🟢" $'  已启动后台测试任务，等待执行完成。\n────────────\n>\n────────────\n  ● [14:40:40] pytest tests/ ... running\n────────────\n? for shortcuts                  auto · Gemini 4 Neon · high · 1 task(s) · /tasks'
# agy 历史正文引用 `● Agent(...)` / `3 subagent(s)` 或上一轮用户消息分隔线，但当前无托盘且底栏空闲 → 🟡
assert_gemini "🟡" $'────────────\n> 合入\n  已修复子代理识别：\n  ● Agent(research: Reviewer) · Gemini 4 Neon  Reading file · 3m25s\n  以及底栏的 auto · Gemini 4 Neon · high · 3 subagent(s)。\n────────────\n>\n────────────\n? for shortcuts                  auto · Gemini 4 Neon · high'
# agy 子代理运行中遇到认证/审批阻断，🔴 依然优先
assert_gemini "🔴" $'────────────\n>\n────────────\n  ● Agent(research: Reviewer) · Gemini 4 Neon  Reading file · 1m10s\n────────────\n[Auth Needed]\n? for shortcuts                  auto · Gemini 4 Neon · high · 1 subagent(s)'
assert_gemini "🔴" $'────────────\n> 帮我执行这个命令\n────────────\nApproval Required\nRun this command?\n> 1. Yes, grant permission\n  2. Reject\n────────────\nesc to cancel                    auto · Gemini 4 Neon · high · 1 subagent(s)'
# agy 空闲态（即使助手回复正文包含 Approval Required / esc to cancel / 1. Yes, grant permission 也不误判）
assert_gemini "🟡" $'  已增加对 Approval Required、Yes, grant permission 和 esc to cancel 的识别。\n  1. Yes, grant permission\n────────────\n> Auto mode: edits & safe commands auto-approved (shift+tab to cycle)\n────────────\n? for shortcuts                  auto · Gemini 4 Neon · high\n\n\n\n'
# agy 输入中：`? for shortcuts` 消失，上方历史正文含审批关键词或 Markdown 分隔线也不得误判为 🔴
assert_gemini "🟡" $'  ──────\n  已增加对 Approval Required、Yes, grant permission 的识别。\n  1. Yes, grant permission\n  Do you want to continue?\n────────────\n> 正在输入新消息\n────────────\n                                 auto · Gemini 4 Neon · high'
# agy 输入中且无 footer（如关闭 statusline 或尚未渲染底栏），及用户输入以 `Yes,` 开头
assert_gemini "🟡" $'  Approval Required\n  1. Yes, grant permission\n────────────\n> Yes, 继续排查这个问题\n────────────'
# agy 鼠标点击/框选触发 `Hold Shift (or Alt) to select text` 不得被 `to select` 误判为 🔴
assert_gemini "🟡" $'────────────\n> 正在输入消息\n────────────\nHold Shift (or Alt) to select text               auto · Gemini 4 Neon · high'
assert_gemini "🟡" $'some output\nHold Shift (or Alt) to select text'
# agy 输入 `/` 补全、`@` 引用、`!` bash 模式或 `?` 快捷键帮助，无运行任务时均应为 🟡
assert_gemini "🟡" $'────────────\n> /status\n────────────\n> /statusline  Toggle the statusline\n  ↑/↓ Navigate · enter Select · tab Complete\nesc to cancel'
assert_gemini "🟢" $'⣾  Running command... 2s\n────────────\n> /status\n────────────\n> /statusline  Toggle the statusline\n  ↑/↓ Navigate · enter Select · tab Complete\nesc to cancel'
assert_gemini "🟡" $'────────────\n> @\n────────────\n> conversation:   Conversation\n  ↑/↓ Navigate · enter Select · tab Complete'
assert_gemini "🟡" $'────────────\n! ls -la\n────────────\n activated bash mode · esc to cancel'
assert_gemini "🟡" $'  enter                           Send message or confirm\n  [1-22 of 27 items]\nKeyboard: ↑/↓ Navigate  ←/→ Switch View  esc Close'
# agy 审批 / 权限 / 信任 / 选择题 / 认证弹窗（即使底栏含 esc to cancel，🔴 优先）
assert_gemini "🔴" $'Approval Required\nRun this command?\n> 1. Yes, grant permission\n  2. Reject\nesc to cancel'
assert_gemini "🔴" $'Accessing workspace:\n/tmp/demo\nDo you trust the contents of this project?\nAntigravity CLI requires permission to read, edit, and execute files here.\n> Yes, I trust this folder\n  No, exit\n  ↑/↓ Navigate · enter Confirm'
assert_gemini "🔴" $'Do you trust the contents of this project?\n1. Yes, grant permission\n2. No\nEnter to confirm'
assert_gemini "🔴" $'Select target environment:\n1. Staging\n2. Production\nSpace to toggle · Enter to submit · esc to cancel'
# agy ask_question 交互式选择题（单题/多题/多选/Write-in/紧接历史用户消息/伴随子代理/长选项）均应为 🔴
assert_gemini "🔴" $'Question 1/4: 1. snail-service 权益卡报表切回 OceanDB 时，如何处理 25 处硬编码的 snail. 库名前缀?\n\n> 1. (Recommended) 去掉 equity_report*.go 全部 25 处 snail. 前缀\n  2. 保留 snail. 显式库名前缀\n  3. Write-in...\n\n  ↑/↓ Navigate · → Next · enter Select · esc Skip\nesc to cancel'
assert_gemini "🔴" $'Question\n────────────\n\nQuestion 2/4: 2. server 与 store-cash 的前置守卫如何处理？\n\n> 1. (Recommended) 保留极简只读前置守卫\n  2. 彻底删除写库前检查\n  3. Write-in...\n\n  ↑/↓ Navigate · ← Back · → Next · enter Select · esc Skip\nesc to cancel                    auto · Gemini 4 Neon · high'
assert_gemini "🔴" $'Question\n────────────\n\n请选择部署环境：\n> 1. Staging\n  2. Production\n  ↑/↓ Navigate · enter Select · esc Skip\nesc to cancel                    auto · Gemini 4 Neon · high'
assert_gemini "🔴" $'Question\n────────────\n\n请选择需要启用的模块：\n> [ ] auth\n  [x] billing\n  ↑/↓ Navigate · space Toggle · enter Submit · esc Skip\nesc to cancel                    auto · Gemini 4 Neon · high'
assert_gemini "🔴" $'Question\n────────────\n\nQuestion 1/4: 请输入自定义说明\n> 自定义方案\n  enter Submit · esc Back\nesc to cancel                    auto · Gemini 4 Neon · high'
assert_gemini "🔴" $'────────────\n> 帮我分析这个需求\n  请确认以下关键点：\nQuestion\n────────────\n\nQuestion 1/4: 如何处理前缀？\n> 1. (Recommended) 去掉前缀\n  2. 保留前缀\n  3. Write-in...\n  ↑/↓ Navigate · → Next · enter Select · esc Skip\nesc to cancel                    auto · Gemini 4 Neon · high'
assert_gemini "🔴" $'────────────\n> 帮我分析这个需求\n────────────\nQuestion 1/4: 如何处理前缀？\n> 1. (Recommended) 去掉前缀\n  2. 保留前缀\n  ↑/↓ Navigate · → Next · enter Select · esc Skip\n────────────\nesc to cancel                    auto · Gemini 4 Neon · high · 1 subagent(s)'
assert_gemini "🔴" $'Question\n────────────\nQuestion 1/4: 长选项问答\n> 1. 选项一第一行\n     选项一第二行\n  2. 选项二第一行\n     选项二第二行\n  3. 选项三第一行\n     选项三第二行\n  4. 选项四第一行\n     选项四第二行\n  5. 选项五第一行\n     选项五第二行\n  6. Write-in...\n  ↑/↓ Navigate · → Next · enter Select · esc Skip\nesc to cancel                    auto · Gemini 4 Neon · high'
# agy 历史正文提及问答提示，或已完成问答恢复执行/空闲，均不得误判为 🔴
assert_gemini "🟡" $'  历史正文提及 Question 1/4: 与 ↑/↓ Navigate · → Next · enter Select · esc Skip\n────────────\n> 正在输入新消息\n────────────\n                                 auto · Gemini 4 Neon · high'
assert_gemini "🟢" $'? 1. 如何处理前缀？\n> 保留 snail. 显式库名前缀\n⢿  Working...\n────────────\n>\n────────────\nesc to cancel                    auto · Gemini 4 Neon · high'
assert_gemini "🔴" $'Status [Auth Needed]\n? for shortcuts                  auto · Gemini 4 Neon · high'
assert_gemini "🔴" $'────────────\n>\n────────────\n[Auth Needed]\n? for shortcuts                  auto · Gemini 4 Neon · high'
# Google gemini CLI 运行 / 审批 / 空闲 / 输入中
assert_gemini "🟢" $'⠙ Responding... (esc to cancel, 4s)'
assert_gemini "🟢" $'⠙ Responding... (esc to cancel, 4s)\n╭────────────────────╮\n│ >                  │\n╰────────────────────╯\n~/project  gemini-2.5-pro'
assert_gemini "🔴" $'Apply this change?\n● 1. Yes, allow once\n  2. Yes, allow always\nesc to cancel'
assert_gemini "🟡" $'Done.\n> Type your message or @path/to/file'
assert_gemini "🟡" $'Previously discussed: Apply this change?\n╭────────────────────╮\n│ > fix the bug      │\n╰────────────────────╯\n~/project  gemini-2.5-pro'

# --- pane_exists (tmux 3.7c 死 pane 返回空字符串且 exit 0 回归) ---
PANE=%740
tmux() {
  if [ "$1" = display-message ]; then
    printf '%s' "$HUD_TEST_DISPLAY"
    return "$HUD_TEST_DISPLAY_RC"
  fi
  [ "$1" = capture-pane ] && printf '%s\n' "$HUD_TEST_CAPTURE"
}
HUD_TEST_DISPLAY=%740
HUD_TEST_DISPLAY_RC=0
pane_exists
HUD_TEST_DISPLAY=""
HUD_TEST_DISPLAY_RC=0
if pane_exists; then
  echo 'dead pane returning empty stdout with rc=0 was incorrectly treated as alive' >&2
  exit 1
fi
HUD_TEST_DISPLAY=%999
HUD_TEST_DISPLAY_RC=0
if pane_exists; then
  echo 'mismatched pane_id was incorrectly treated as alive' >&2
  exit 1
fi

# --- pick_agent & is_cc_pane ---
PANE=%1
AGENT=auto
pane_cmd() { printf '%s\n' "$HUD_TEST_COMMAND"; }

HUD_TEST_COMMAND=Python
HUD_TEST_CAPTURE='Ask Codex to do anything'
assert_eq "pick python codex" "codex" "$(pick_agent)"
is_cc_pane

HUD_TEST_COMMAND=agy
HUD_TEST_CAPTURE='anything'
assert_eq "pick agy" "gemini" "$(pick_agent)"
is_cc_pane

HUD_TEST_COMMAND=gemini
HUD_TEST_CAPTURE='anything'
assert_eq "pick gemini" "gemini" "$(pick_agent)"
is_cc_pane

HUD_TEST_COMMAND=Python
HUD_TEST_CAPTURE=$'      ▄▀▀▄        Antigravity CLI 1.5.20\n? for shortcuts   auto · Gemini 4 Neon · high'
assert_eq "pick python agy banner" "gemini" "$(pick_agent)"
is_cc_pane

HUD_TEST_COMMAND=Python
HUD_TEST_CAPTURE=$'some reply\n> Auto mode: edits & safe commands auto-approved (shift+tab to cycle)\n? for shortcuts   auto · Gemini 4 Neon · high'
assert_eq "pick python agy scrolled" "gemini" "$(pick_agent)"
is_cc_pane

HUD_TEST_COMMAND=Python
HUD_TEST_CAPTURE=$'some reply\n────────────\n> 正在输入中\n────────────\n                                 auto · Gemini 4 Neon · high'
assert_eq "pick python agy typing" "gemini" "$(pick_agent)"
is_cc_pane

HUD_TEST_COMMAND=Python
HUD_TEST_CAPTURE=$'some reply\n────────────\n>\n────────────\n  ● Agent(research: Reviewer) · Gemini 4 Neon  Reading file · 3m25s'
assert_eq "pick python agy subagents" "gemini" "$(pick_agent)"
is_cc_pane

HUD_TEST_COMMAND=Python
HUD_TEST_CAPTURE=$'Question 1/4: 如何处理前缀？\n> 1. 去掉前缀\n  ↑/↓ Navigate · → Next · enter Select · esc Skip\nesc to cancel'
assert_eq "pick python agy question" "gemini" "$(pick_agent)"
is_cc_pane

HUD_TEST_COMMAND=node
HUD_TEST_CAPTURE=$'Using: 1 GEMINI.md\n> Type your message or @path/to/file'
assert_eq "pick node gemini-cli" "gemini" "$(pick_agent)"
is_cc_pane

HUD_TEST_COMMAND=node
HUD_TEST_CAPTURE='OpenAI Codex'
assert_eq "pick node codex" "codex" "$(pick_agent)"
is_cc_pane

AGENT=agy
HUD_TEST_COMMAND=zsh
HUD_TEST_CAPTURE=''
assert_eq "explicit AGENT=agy" "gemini" "$(pick_agent)"
AGENT=auto

HUD_TEST_COMMAND=Python
HUD_TEST_CAPTURE='ordinary Python output'
if is_cc_pane; then
  echo 'ordinary Python pane was incorrectly recognized as an agent' >&2
  exit 1
fi

# --- agent-hud-title strip_leading_spinner ---
assert_eq "strip codex spinner" "梳理开发自测与提测流程 | lang" "$(strip_leading_spinner '⠇ 梳理开发自测与提测流程 | lang')"
assert_eq "keep codex idle title" "查看模拟器资源使用状态 | lang" "$(strip_leading_spinner '查看模拟器资源使用状态 | lang')"
assert_eq "keep agy title" "agy --dangerously-skip-permissions" "$(strip_leading_spinner 'agy --dangerously-skip-permissions')"
assert_eq "strip claude glyph" "Fix OAuth loop" "$(strip_leading_spinner '✳ Fix OAuth loop')"
assert_eq "keep hostname" "wangliangdeMacBook-Pro.local" "$(strip_leading_spinner 'wangliangdeMacBook-Pro.local')"

echo "agent-watch glyph checks passed"
