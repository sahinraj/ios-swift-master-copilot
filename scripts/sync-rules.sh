#!/usr/bin/env bash
# Copies the rules in rules/rules.md into the skill, the agent and the instructions file.
#   scripts/sync-rules.sh           rewrite the generated sections
#   scripts/sync-rules.sh --check   exit 1 if any generated section differs from rules/rules.md
# Only the text between the BEGIN and END markers in each target is touched.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SOURCE="${RULES_SOURCE:-$ROOT/rules/rules.md}"
TARGET_ROOT="${RULES_TARGET_ROOT:-$ROOT}"
BEGIN="<!-- BEGIN GENERATED RULES: edit rules/rules.md, then run scripts/sync-rules.sh -->"
END="<!-- END GENERATED RULES -->"

FULL_TARGETS=(
  "skills/ios-swift-master/SKILL.md"
  "agents/ios-swift-master.agent.md"
)
CORE_TARGETS=(
  "instructions/swift.instructions.md"
)

fail() { printf '  [error] %s\n' "$*" >&2; exit 1; }

mode="write"
case "${1:-}" in
  "") ;;
  --check) mode="check" ;;
  -h|--help) sed -n '2,5p' "$0"; exit 0 ;;
  *) fail "Unknown option: $1" ;;
esac

[[ -f "$SOURCE" ]] || fail "Missing $SOURCE"

# Every line after the first "## " heading must be blank, a "## " heading or a one-line "- " rule.
validate_source() {
  awk '
    /^## / { started = 1; next }
    !started { next }
    /^[[:space:]]*$/ { next }
    /^- [^[:space:]]/ { rules++; next }
    { printf "  [error] %s line %d is not a heading or a one-line rule: %s\n", FILENAME, NR, $0 > "/dev/stderr"; bad = 1 }
    END { if (!started || rules == 0) { print "  [error] no rules found in " FILENAME > "/dev/stderr"; bad = 1 } exit bad }
  ' "$SOURCE"
}

# Every rule, with "## " sections rendered as "### ".
render_full() {
  awk '
    /^## / { started = 1; if (printed) print ""; print "#" $0; print ""; printed = 1; next }
    !started { next }
    /^- / { sub(/[[:space:]]*<!-- core -->[[:space:]]*$/, ""); print }
  ' "$SOURCE"
}

# Only rules marked core, as one flat list.
render_core() {
  awk '
    /^## / { started = 1; next }
    !started { next }
    /^- .*<!-- core -->[[:space:]]*$/ { sub(/[[:space:]]*<!-- core -->[[:space:]]*$/, ""); print }
  ' "$SOURCE"
}

# splice <target> <rendered-file>: prints target with the marked section replaced.
splice() {
  local target="$1" rendered="$2"
  local begins ends
  begins="$(grep -cxF "$BEGIN" "$target" || true)"
  ends="$(grep -cxF "$END" "$target" || true)"
  [[ "$begins" == 1 && "$ends" == 1 ]] || fail "$target needs exactly one BEGIN and one END rules marker (found $begins and $ends)"
  awk -v b="$BEGIN" -v e="$END" -v r="$rendered" '
    $0 == b { print; while ((getline line < r) > 0) print line; skip = 1; next }
    $0 == e { skip = 0; print; next }
    !skip { print }
  ' "$target"
}

validate_source

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
render_full > "$tmp/full.md"
render_core > "$tmp/core.md"
[[ -s "$tmp/core.md" ]] || fail "No rules are marked core in $SOURCE"

drift=0
process() {
  local rel="$1" rendered="$2"
  local target="$TARGET_ROOT/$rel"
  [[ -f "$target" ]] || fail "Missing $target"
  splice "$target" "$rendered" > "$tmp/out"
  if cmp -s "$target" "$tmp/out"; then
    printf '  [ok] %s matches rules/rules.md\n' "$rel"
  elif [[ "$mode" == "check" ]]; then
    printf '  [drift] %s differs from rules/rules.md:\n' "$rel" >&2
    diff -u "$target" "$tmp/out" | sed 's/^/    /' >&2 || true
    drift=1
  else
    cat "$tmp/out" > "$target"
    printf '  [updated] %s\n' "$rel"
  fi
}

for rel in "${FULL_TARGETS[@]}"; do process "$rel" "$tmp/full.md"; done
for rel in "${CORE_TARGETS[@]}"; do process "$rel" "$tmp/core.md"; done

if [[ "$drift" == 1 ]]; then
  printf '  [error] Rules are out of sync. Edit rules/rules.md, then run scripts/sync-rules.sh and commit the result.\n' >&2
  exit 1
fi
