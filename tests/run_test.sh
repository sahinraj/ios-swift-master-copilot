#!/usr/bin/env bash
# Tests evals/run.sh and evals/compile.sh with stub agents and a stub compiler.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TEST_ROOT="$(mktemp -d)"
trap 'rm -rf "$TEST_ROOT"' EXIT

fail() {
  printf 'FAIL: %s\n' "$*" >&2
  exit 1
}

export EVAL_RESULTS_DIR="$TEST_ROOT/results"
export HOME="$TEST_ROOT/home"
mkdir -p "$HOME" "$TEST_ROOT/bin"
task_count="$(find "$ROOT/evals/tasks" -mindepth 1 -maxdepth 1 -type d | wc -l | tr -d ' ')"

# Stub Claude Code: logs its arguments and whether the skill is in reach, then answers.
cat >"$TEST_ROOT/bin/claude" <<'STUB'
#!/usr/bin/env bash
log="$EVAL_STUB_LOG"
skill=no; [[ -f .claude/skills/swiftui/SKILL.md && -f .claude/skills/swiftdata/SKILL.md ]] && skill=yes
printf '%s|skill=%s|%s\n' "$(basename "$PWD")" "$skill" "$(printf '%s ' "$@" | tr '\n' ' ')" >>"$log"
printf 'Here you go.\n\n```swift\nlet answer = 42\n```\n'
STUB
chmod +x "$TEST_ROOT/bin/claude"
export EVAL_CLAUDE_BIN="$TEST_ROOT/bin/claude"
export EVAL_STUB_LOG="$TEST_ROOT/claude.log"

# Arguments are checked before anything runs.
"$ROOT/evals/run.sh" r1 --agent claude >/dev/null 2>&1 && fail "a run without --with-skill or --without-skill was accepted"
"$ROOT/evals/run.sh" r1 --with-skill >/dev/null 2>&1 && fail "a run without an agent was accepted"
"$ROOT/evals/run.sh" 'bad/name' --agent claude --with-skill >/dev/null 2>&1 && fail "a run name with a slash was accepted"
"$ROOT/evals/run.sh" r1 --agent gemini --with-skill >/dev/null 2>&1 && fail "an unknown agent was accepted"

# With the skill: every task runs in its own folder that holds the skill.
"$ROOT/evals/run.sh" with --agent claude --with-skill --model test-model >/dev/null
[[ "$(find "$EVAL_RESULTS_DIR/with" -name '*.md' | wc -l | tr -d ' ')" == "$task_count" ]] || fail "not every task was saved"
[[ "$(grep -c 'skill=yes' "$EVAL_STUB_LOG")" == "$task_count" ]] || fail "the skill was not in reach for every with-skill task"
grep -q -- '--model test-model' "$EVAL_STUB_LOG" || fail "the model was not passed on"
grep -q -- '--disable-slash-commands' "$EVAL_STUB_LOG" && fail "skills were turned off in a with-skill run"
grep -q 'Observable' "$EVAL_STUB_LOG" || fail "the prompt text was not passed on"

# Without the skill: nothing in the folder, and skills turned off.
: >"$EVAL_STUB_LOG"
"$ROOT/evals/run.sh" without --agent claude --without-skill --tasks 01,13 >/dev/null
[[ "$(wc -l <"$EVAL_STUB_LOG" | tr -d ' ')" == "2" ]] || fail "--tasks did not limit the run to two tasks"
grep -q 'skill=yes' "$EVAL_STUB_LOG" && fail "the skill was in reach in a baseline run"
[[ "$(grep -c -- '--disable-slash-commands' "$EVAL_STUB_LOG")" == "2" ]] || fail "skills were not turned off in a baseline run"
[[ -s "$EVAL_RESULTS_DIR/without/13-state-init-default.md" ]] || fail "task 13 was not saved"

# Saved answers are skipped, --redo runs them again.
: >"$EVAL_STUB_LOG"
"$ROOT/evals/run.sh" without --agent claude --without-skill --tasks 01 >/dev/null
[[ ! -s "$EVAL_STUB_LOG" ]] || fail "a saved answer was run again without --redo"
"$ROOT/evals/run.sh" without --agent claude --without-skill --tasks 01 --redo >/dev/null
[[ -s "$EVAL_STUB_LOG" ]] || fail "--redo did not run the task again"

# The saved answers score.
"$ROOT/evals/score.sh" "$EVAL_RESULTS_DIR/with" | grep -q '| \*\*Total\*\*' || fail "score.sh could not read run.sh output"

# --cmd gets the prompt on stdin and the variables.
"$ROOT/evals/run.sh" cmd --cmd 'printf "%s %s %s\n" "$EVAL_TASK" "$EVAL_CONDITION" "$(head -c 5 "$EVAL_PROMPT_FILE")"; cat >/dev/null' --without-skill --tasks 02 >/dev/null
grep -q '^02-[a-z-]* without ' "$EVAL_RESULTS_DIR"/cmd/02-*.md || fail "--cmd did not get EVAL_TASK and EVAL_CONDITION"

# An empty or failed answer is not saved, and the run exits non-zero.
if "$ROOT/evals/run.sh" empty --cmd 'true' --without-skill --tasks 03 >/dev/null 2>&1; then fail "an empty answer counted as saved"; fi
compgen -G "$EVAL_RESULTS_DIR/empty/03-*.md" >/dev/null && fail "an empty answer was saved"
if "$ROOT/evals/run.sh" broken --cmd 'echo partial; exit 3' --without-skill --tasks 03 >/dev/null 2>&1; then fail "a failed command counted as saved"; fi
compgen -G "$EVAL_RESULTS_DIR/broken/03-*.md" >/dev/null && fail "a failed answer was saved"

# Copilot baseline refuses to run while the skill is installed for the user.
cat >"$TEST_ROOT/bin/copilot" <<'STUB'
#!/usr/bin/env bash
printf '```swift\nlet x = 1\n```\n'
STUB
chmod +x "$TEST_ROOT/bin/copilot"
export EVAL_COPILOT_BIN="$TEST_ROOT/bin/copilot"
mkdir -p "$HOME/.copilot/skills/swiftdata"
if "$ROOT/evals/run.sh" cop --agent copilot --without-skill --tasks 01 >/dev/null 2>&1; then fail "a Copilot baseline ran with the skill installed"; fi
rm -rf "$HOME/.copilot/skills/swiftdata"
mkdir -p "$HOME/.copilot/skills/ios-swift-master"
if "$ROOT/evals/run.sh" cop --agent copilot --without-skill --tasks 01 >/dev/null 2>&1; then fail "a Copilot baseline ran with the old single skill installed"; fi
rm -rf "$HOME/.copilot/skills/ios-swift-master"
"$ROOT/evals/run.sh" cop --agent copilot --without-skill --tasks 01 >/dev/null || fail "a Copilot baseline failed without the skill installed"

# compile.sh: skips without Xcode, reports per answer with a compiler.
answers="$TEST_ROOT/answers"
mkdir -p "$answers"
printf '```swift\nlet good = 1\n```\n' >"$answers/01-good.md"
printf 'Text\n```swift\nlet bad = BROKEN\n```\n```bash\necho not swift\n```\n' >"$answers/02-bad.md"
printf 'No code here.\n' >"$answers/03-prose.md"
cat >"$TEST_ROOT/bin/swiftc" <<'STUB'
#!/usr/bin/env bash
file="${@: -1}"
grep -q 'echo not swift' "$file" && { echo "error: shell code was passed to swiftc" >&2; exit 1; }
grep -q BROKEN "$file" && { echo "$file:1:11: error: cannot find 'BROKEN' in scope" >&2; exit 1; }
exit 0
STUB
chmod +x "$TEST_ROOT/bin/swiftc"
report="$(EVAL_SWIFTC="$TEST_ROOT/bin/swiftc" "$ROOT/evals/compile.sh" "$answers")"
grep -q '| 01-good | 1 | yes |' <<<"$report" || fail "a good answer did not type-check"
grep -q '| 02-bad | 1 | no |' <<<"$report" || fail "a broken answer type-checked"
grep -q '| 03-prose | 0 | n/a |' <<<"$report" || fail "an answer with no Swift was not marked n/a"
grep -q '\*\*1/2\*\*' <<<"$report" || fail "the compile total is wrong"
if ! command -v xcrun >/dev/null 2>&1; then
  "$ROOT/evals/compile.sh" "$answers" | grep -q '^Skipped' || fail "compile.sh did not skip without Xcode"
fi

printf 'All eval runner tests passed.\n'
