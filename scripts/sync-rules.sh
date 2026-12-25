#!/usr/bin/env bash
# Copies the shared text in rules/ into the skills, the agent and the instructions file.
#   scripts/sync-rules.sh           rewrite the generated sections
#   scripts/sync-rules.sh --check   exit 1 if any generated section differs from rules/
# Only the text between the BEGIN and END markers in each target is touched.
#
#   skills/*/SKILL.md                    rules/workflow.md, with the RULES line replaced by
#                                        "Every task" plus the sections named on the skill's
#                                        "<!-- rules: ... -->" line ("all" for every section)
#   agents/ios-swift-master.agent.md     every rule
#   instructions/swift.instructions.md   rules marked core

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SOURCE="${RULES_SOURCE:-$ROOT/rules/rules.md}"
WORKFLOW="${RULES_WORKFLOW:-$ROOT/rules/workflow.md}"
TARGET_ROOT="${RULES_TARGET_ROOT:-$ROOT}"
BEGIN="<!-- BEGIN GENERATED RULES: edit rules/rules.md, then run scripts/sync-rules.sh -->"
END="<!-- END GENERATED RULES -->"
SKILL_BEGIN="<!-- BEGIN GENERATED: edit rules/rules.md or rules/workflow.md, then run scripts/sync-rules.sh -->"
SKILL_END="<!-- END GENERATED -->"
ALWAYS_SECTION="Every task"

FULL_TARGETS=(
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
  -h|--help) sed -n '2,11p' "$0"; exit 0 ;;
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

# render_sections <names>: rules from the "## " sections named in <names> ("A|B", or "all"),
# rendered as "### " sections in rules.md order. Prints nothing for an unknown name.
render_sections() {
  awk -v want="$1" '
    BEGIN { n = split(want, parts, /[[:space:]]*\|[[:space:]]*/); for (i = 1; i <= n; i++) { gsub(/^[[:space:]]+|[[:space:]]+$/, "", parts[i]); keep[parts[i]] = 1 } }
    /^## / { started = 1; name = substr($0, 4); on = (want == "all" || (name in keep)); if (on) { if (printed) print ""; print "#" $0; print ""; printed = 1 } next }
    !started || !on { next }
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

section_names() { awk '/^## / { print substr($0, 4) }' "$SOURCE"; }

# render_skill <skill-name> <rules-file>: rules/workflow.md for one skill.
render_skill() {
  local skill="$1" rules="$2"
  awk -v skill="$skill" -v r="$rules" '
    /^## / { started = 1 }
    !started { next }
    $0 == "RULES" { print "## Rules"; print ""; while ((getline line < r) > 0) print line; next }
    index($0, "- `" skill "`: ") == 1 { next }
    { print }
  ' "$WORKFLOW"
}

# splice <target> <rendered-file> <begin> <end>: prints target with the marked section replaced.
splice() {
  local target="$1" rendered="$2" b="$3" e="$4"
  local begins ends
  begins="$(grep -cxF "$b" "$target" || true)"
  ends="$(grep -cxF "$e" "$target" || true)"
  [[ "$begins" == 1 && "$ends" == 1 ]] || fail "$target needs exactly one BEGIN and one END generated marker (found $begins and $ends)"
  awk -v b="$b" -v e="$e" -v r="$rendered" '
    $0 == b { print; while ((getline line < r) > 0) print line; close(r); skip = 1; next }
    $0 == e { skip = 0; print; next }
    !skip { print }
  ' "$target"
}

validate_source
[[ -f "$WORKFLOW" ]] || fail "Missing $WORKFLOW"
[[ "$(grep -cx 'RULES' "$WORKFLOW" || true)" == 1 ]] || fail "$WORKFLOW needs exactly one RULES line"
grep -qxF "$ALWAYS_SECTION" < <(section_names) || fail "$SOURCE has no \"## $ALWAYS_SECTION\" section"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
render_sections all > "$tmp/full.md"
render_core > "$tmp/core.md"
[[ -s "$tmp/core.md" ]] || fail "No rules are marked core in $SOURCE"
section_names > "$tmp/names"

drift=0
process() {
  local rel="$1" rendered="$2" b="${3:-$BEGIN}" e="${4:-$END}"
  local target="$TARGET_ROOT/$rel"
  [[ -f "$target" ]] || fail "Missing $target"
  splice "$target" "$rendered" "$b" "$e" > "$tmp/out"
  if cmp -s "$target" "$tmp/out"; then
    printf '  [ok] %s matches rules/\n' "$rel"
  elif [[ "$mode" == "check" ]]; then
    printf '  [drift] %s differs from rules/:\n' "$rel" >&2
    diff -u "$target" "$tmp/out" | sed 's/^/    /' >&2 || true
    drift=1
  else
    cat "$tmp/out" > "$target"
    printf '  [updated] %s\n' "$rel"
  fi
}

skills=0
for skill_md in "$TARGET_ROOT"/skills/*/SKILL.md; do
  [[ -f "$skill_md" ]] || continue
  skills=$((skills + 1))
  dir="$(dirname "$skill_md")"; name="$(basename "$dir")"
  rel="skills/$name/SKILL.md"
  lines="$(grep -c '^<!-- rules: .* -->$' "$skill_md" || true)"
  [[ "$lines" == 1 ]] || fail "$rel needs exactly one \"<!-- rules: ... -->\" line (found $lines)"
  want="$(sed -n 's/^<!-- rules: \(.*\) -->$/\1/p' "$skill_md")"
  if [[ "$want" != "all" ]]; then
    old_ifs="$IFS"; IFS='|'
    for part in $want; do
      part="$(printf '%s' "$part" | sed 's/^ *//; s/ *$//')"
      grep -qxF "$part" "$tmp/names" || { IFS="$old_ifs"; fail "$rel names a rules section that rules/rules.md doesn't have: $part"; }
    done
    IFS="$old_ifs"
    want="$ALWAYS_SECTION|$want"
  fi
  render_sections "$want" > "$tmp/rules-$name.md"
  grep -qF -- "- \`$name\`: " "$WORKFLOW" || fail "$WORKFLOW doesn't list the skill $name"
  render_skill "$name" "$tmp/rules-$name.md" > "$tmp/skill-$name.md"
  process "$rel" "$tmp/skill-$name.md" "$SKILL_BEGIN" "$SKILL_END"
done
[[ "$skills" -gt 0 ]] || fail "No skills/*/SKILL.md found under $TARGET_ROOT"

for rel in "${FULL_TARGETS[@]}"; do process "$rel" "$tmp/full.md"; done
for rel in "${CORE_TARGETS[@]}"; do process "$rel" "$tmp/core.md"; done

if [[ "$drift" == 1 ]]; then
  printf '  [error] Generated text is out of sync. Edit rules/rules.md or rules/workflow.md, then run scripts/sync-rules.sh and commit the result.\n' >&2
  exit 1
fi
