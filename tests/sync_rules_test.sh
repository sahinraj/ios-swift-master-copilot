#!/usr/bin/env bash
# Checks that scripts/sync-rules.sh keeps the skill, agent and instructions in step with rules/rules.md.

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
  local dest="$1"
  mkdir -p "$dest/skills/ios-swift-master" "$dest/agents" "$dest/instructions"
  cp "$ROOT/skills/ios-swift-master/SKILL.md" "$dest/skills/ios-swift-master/"
  cp "$ROOT/agents/ios-swift-master.agent.md" "$dest/agents/"
  cp "$ROOT/instructions/swift.instructions.md" "$dest/instructions/"
}

# The committed files must match the source.
"$SYNC" --check >/dev/null || fail "committed files drift from rules/rules.md"

# The skill and the agent carry the same rules.
section() { sed -n '/BEGIN GENERATED RULES/,/END GENERATED RULES/p' "$1"; }
[[ "$(section "$ROOT/skills/ios-swift-master/SKILL.md")" == "$(section "$ROOT/agents/ios-swift-master.agent.md")" ]] \
  || fail "skill and agent rules differ"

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

# A rule added to the source shows up in every full copy, and in the instructions only when marked core.
work="$TEST_ROOT/added"
copy_targets "$work"
cp "$ROOT/rules/rules.md" "$TEST_ROOT/rules.md"
printf -- '- Test-only full rule.\n- Test-only core rule. <!-- core -->\n' >> "$TEST_ROOT/rules.md"
if RULES_SOURCE="$TEST_ROOT/rules.md" RULES_TARGET_ROOT="$work" "$SYNC" --check >/dev/null 2>&1; then
  fail "--check passed after the source changed"
fi
RULES_SOURCE="$TEST_ROOT/rules.md" RULES_TARGET_ROOT="$work" "$SYNC" >/dev/null
for f in skills/ios-swift-master/SKILL.md agents/ios-swift-master.agent.md; do
  grep -qx -- '- Test-only full rule.' "$work/$f" || fail "full rule missing from $f"
  grep -qx -- '- Test-only core rule.' "$work/$f" || fail "core rule missing from $f"
done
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

# A rule that wraps onto a second line is refused.
printf '  continued line\n' >> "$TEST_ROOT/rules.md"
if RULES_SOURCE="$TEST_ROOT/rules.md" RULES_TARGET_ROOT="$ROOT" "$SYNC" --check >/dev/null 2>&1; then
  fail "a wrapped rule was accepted"
fi

printf 'rules sync tests passed\n'
