#!/usr/bin/env bash
# Checks that scripts/sync-rules.sh keeps the skills, agent and instructions in step with rules/.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SYNC="$ROOT/scripts/sync-rules.sh"
TEST_ROOT="$(mktemp -d)"
trap 'rm -rf "$TEST_ROOT"' EXIT

fail() {
  printf 'FAIL: %s\n' "$*" >&2
  exit 1
}

copy_targets() {
  local dest="$1" d
  mkdir -p "$dest/agents" "$dest/instructions"
  for d in "$ROOT"/skills/*/; do
    mkdir -p "$dest/skills/$(basename "$d")"
    cp "$d/SKILL.md" "$dest/skills/$(basename "$d")/"
  done
  cp "$ROOT/agents/ios-swift-master.agent.md" "$dest/agents/"
  cp "$ROOT/instructions/swift.instructions.md" "$dest/instructions/"
}

# The committed files must match the source.
"$SYNC" --check >/dev/null || fail "committed files drift from rules/rules.md"

# Every skill has the "Every task" rules, the shared text, and the list of the other skills only.
for f in "$ROOT"/skills/*/SKILL.md; do
  name="$(basename "$(dirname "$f")")"
  grep -qx '### Every task' "$f" || fail "$name is missing the Every task rules"
  grep -q '^- Never silence a diagnostic' "$f" || fail "$name is missing the silencer rule"
  grep -qx '## Before you hand back' "$f" || fail "$name is missing the shared workflow"
  if grep -qF -- "- \`$name\`: " "$f"; then fail "$name lists itself as another skill"; fi
  [[ "$(grep -c '^- `[a-z0-9-]*`: ' "$f")" -eq 8 ]] || fail "$name should list the other 8 skills"
done
# A skill gets only the sections it names; "all" gets every section, like the agent.
grep -qx '### SwiftData' "$ROOT/skills/swiftdata/SKILL.md" || fail "swiftdata is missing its SwiftData rules"
if grep -qx '### SwiftData' "$ROOT/skills/swiftui/SKILL.md"; then fail "swiftui got the SwiftData rules it doesn't name"; fi
agent_sections="$(grep -c '^### ' "$ROOT/agents/ios-swift-master.agent.md")"
[[ "$(sed -n '/BEGIN GENERATED/,/END GENERATED/p' "$ROOT/skills/ios-testing-debugging/SKILL.md" | grep -c '^### ')" -eq "$agent_sections" ]] \
  || fail "a skill with rules: all should have every section the agent has"

# A hand edit to one copy is caught, and a sync repairs it.
work="$TEST_ROOT/edited"
copy_targets "$work"
sed -i.bak 's/^- List and lazy stack rows have a single root view\.$/- Rows can have any root view./' "$work/agents/ios-swift-master.agent.md"
rm -f "$work/agents/ios-swift-master.agent.md.bak"
grep -q 'Rows can have any root view' "$work/agents/ios-swift-master.agent.md" || fail "test edit did not apply"
if RULES_TARGET_ROOT="$work" "$SYNC" --check >/dev/null 2>&1; then
  fail "--check passed on an edited copy"
fi
RULES_TARGET_ROOT="$work" "$SYNC" >/dev/null
RULES_TARGET_ROOT="$work" "$SYNC" --check >/dev/null || fail "sync did not repair the edited copy"
cmp -s "$work/agents/ios-swift-master.agent.md" "$ROOT/agents/ios-swift-master.agent.md" || fail "repaired agent differs from committed agent"

# A rule added to the Testing section shows up in the agent and the skills that take Testing,
# not in skills that don't, and in the instructions only when marked core.
work="$TEST_ROOT/added"
copy_targets "$work"
cp "$ROOT/rules/rules.md" "$TEST_ROOT/rules.md"
printf -- '- Test-only full rule.\n- Test-only core rule. <!-- core -->\n' >> "$TEST_ROOT/rules.md"
if RULES_SOURCE="$TEST_ROOT/rules.md" RULES_TARGET_ROOT="$work" "$SYNC" --check >/dev/null 2>&1; then
  fail "--check passed after the source changed"
fi
RULES_SOURCE="$TEST_ROOT/rules.md" RULES_TARGET_ROOT="$work" "$SYNC" >/dev/null
for f in skills/swiftdata/SKILL.md skills/ios-testing-debugging/SKILL.md agents/ios-swift-master.agent.md; do
  grep -qx -- '- Test-only full rule.' "$work/$f" || fail "full rule missing from $f"
  grep -qx -- '- Test-only core rule.' "$work/$f" || fail "core rule missing from $f"
done
if grep -q 'Test-only full rule' "$work/skills/swiftui/SKILL.md"; then
  fail "a Testing rule reached swiftui, which doesn't take Testing"
fi
grep -qx -- '- Test-only core rule.' "$work/instructions/swift.instructions.md" || fail "core rule missing from instructions"
if grep -q 'Test-only full rule' "$work/instructions/swift.instructions.md"; then
  fail "non-core rule leaked into instructions"
fi
if grep -rq 'core -->' "$work"; then
  fail "core marker leaked into a generated file"
fi

# A target without its markers is refused rather than silently skipped.
work="$TEST_ROOT/no-markers"
copy_targets "$work"
grep -v 'GENERATED RULES' "$ROOT/instructions/swift.instructions.md" > "$work/instructions/swift.instructions.md"
if RULES_TARGET_ROOT="$work" "$SYNC" --check >/dev/null 2>&1; then
  fail "--check passed on a file without markers"
fi

# A skill that names a rules section that doesn't exist is refused.
work="$TEST_ROOT/bad-section"
copy_targets "$work"
sed -i.bak 's/^<!-- rules: .* -->$/<!-- rules: No such section -->/' "$work/skills/swiftui/SKILL.md"
if RULES_TARGET_ROOT="$work" "$SYNC" >/dev/null 2>&1; then
  fail "an unknown rules section was accepted"
fi

# An edit to the shared workflow reaches every skill.
work="$TEST_ROOT/workflow"
copy_targets "$work"
sed 's/^## How to respond$/## How to respond\n\n- Test-only workflow line./' "$ROOT/rules/workflow.md" > "$TEST_ROOT/workflow.md"
RULES_WORKFLOW="$TEST_ROOT/workflow.md" RULES_TARGET_ROOT="$work" "$SYNC" >/dev/null
for f in "$work"/skills/*/SKILL.md; do
  grep -qx -- '- Test-only workflow line.' "$f" || fail "workflow change missing from $f"
done

# A rule that wraps onto a second line is refused.
printf '  continued line\n' >> "$TEST_ROOT/rules.md"
if RULES_SOURCE="$TEST_ROOT/rules.md" RULES_TARGET_ROOT="$ROOT" "$SYNC" --check >/dev/null 2>&1; then
  fail "a wrapped rule was accepted"
fi

printf 'rules sync tests passed\n'
